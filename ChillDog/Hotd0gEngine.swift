import Darwin
import Foundation

// MARK: - Errors

enum Hotd0gError: LocalizedError {
    case unsupportedPath(String)
    case connectionFailed(String)
    case notReadable(String)
    case notWritable(String)
    case grantFailed(path: String, reason: String)
    case notStarted(String)
    case cannotList(path: String, code: Int32)
    case isDirectory(String)
    case protectedPath(String)
    case invalidName(String)
    case alreadyExists(String)
    case io(operation: String, path: String, reason: String)

    var errorDescription: String? {
        switch self {
        case .unsupportedPath(let path):
            return "hotd0g не работает с путём \(path). Разрешены только каталоги mobile: Containers, Media и Library."
        case .connectionFailed(let detail):
            return "hotd0g не смог подключиться к системной службе «Быстрые команды» (\(detail)). Проверьте, что Siri/Быстрые команды включены, и повторите попытку."
        case .notReadable(let path):
            return "hotd0g не получил доступ на чтение к \(path)."
        case .notWritable(let path):
            return "hotd0g не получил доступ на запись к \(path). Операция отменена."
        case .grantFailed(let path, let reason):
            return "hotd0g не смог открыть \(path): \(reason)"
        case .notStarted(let detail):
            return "hotd0g не смог получить доступ ни по одному маршруту. \(detail)"
        case .cannotList(let path, let code):
            return "Не удалось прочитать каталог \(path) (errno \(code): \(Self.posixText(code)))."
        case .isDirectory(let path):
            return "\(path) — это каталог, а не файл."
        case .protectedPath(let path):
            return "\(path) — корневой системный каталог. Изменять его через файловый менеджер запрещено."
        case .invalidName(let name):
            return "Недопустимое имя «\(name)». Имя не может быть пустым, содержать «/» или быть «.» / «..»."
        case .alreadyExists(let path):
            return "Элемент с именем \(path) уже существует."
        case .io(let operation, let path, let reason):
            return "\(operation) \(path): \(reason)"
        }
    }

    static func posixText(_ code: Int32) -> String {
        guard let message = strerror(code) else { return "неизвестная ошибка" }
        return String(cString: message)
    }
}

// MARK: - Models

struct Hotd0gDirectoryEntry: Identifiable, Hashable {
    let name: String
    let path: String
    let isDirectory: Bool
    let isSymbolicLink: Bool
    let linkTarget: String
    let linkIsDirectory: Bool
    let size: UInt64
    let modified: Date?
    let modeString: String
    let readable: Bool
    let writable: Bool
    var bundleIdentifier: String?

    var id: String { path }

    /// Real directories only. Symlinks are never followed by the browser:
    /// the granted extension belongs to the path the user explicitly opened.
    var canOpenAsDirectory: Bool { isDirectory && !isSymbolicLink }

    var displayName: String {
        if let bundleIdentifier, !bundleIdentifier.isEmpty { return bundleIdentifier }
        return name
    }
}

// MARK: - Engine

/// Serialized Swift adapter around the upstream hotd0g shim.
///
/// hotd0g is only a sandbox-extension issuer. After a grant has been consumed
/// by the shim, ordinary Foundation / POSIX calls work on that path because the
/// kernel attached the extension to this process. All privileged operations
/// are serialized and every path is validated against the roots documented by
/// upstream before it reaches the shim.
final class Hotd0gEngine {
    static let shared = Hotd0gEngine()

    static let containersRoot = "/private/var/mobile/Containers"
    static let applicationContainersRoot = "/private/var/mobile/Containers/Data/Application"
    static let appGroupsRoot = "/private/var/mobile/Containers/Shared/AppGroup"
    static let pluginContainersRoot = "/private/var/mobile/Containers/Data/PluginKitPlugin"
    static let mediaRoot = "/private/var/mobile/Media"
    static let libraryRoot = "/private/var/mobile/Library"

    private let lock = NSRecursiveLock()
    private var connected = false
    private var started = false
    private var grantedPaths = Set<String>()

    private let containerMetadataName = ".com.apple.mobile_container_manager.metadata.plist"
    private let readChunk: UInt64 = 1_048_576

    private init() {}

    // MARK: Status

    var isConnected: Bool {
        lock.lock(); defer { lock.unlock() }
        return connected
    }

    /// True only after the shim confirmed a real grant in this process.
    var isStarted: Bool {
        lock.lock(); defer { lock.unlock() }
        return started
    }

    /// Upstream hotd0g documents iOS 15.0 – 27.3 (RC). A failed probe is still
    /// reported from the actual runtime result rather than from this check.
    static var isSupportedOS: Bool {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        if (15...26).contains(version.majorVersion) { return true }
        return version.majorVersion == 27 && version.minorVersion <= 3
    }

    // MARK: Path validation

    private func isAllowed(_ canonical: String) -> Bool {
        [Self.containersRoot, Self.mediaRoot, Self.libraryRoot].contains { root in
            canonical == root || canonical.hasPrefix(root + "/")
        }
    }

    private func isUnder(_ path: String, _ root: String) -> Bool {
        path == root || path.hasPrefix(root + "/")
    }

    func normalizedPath(_ rawPath: String) throws -> String {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.hasPrefix("/"), !trimmed.contains("\0") else {
            throw Hotd0gError.unsupportedPath(rawPath)
        }
        var canonical = URL(fileURLWithPath: trimmed).standardizedFileURL.path
        if canonical.hasPrefix("/var/") {
            canonical = "/private" + canonical
        }
        guard isAllowed(canonical) else {
            throw Hotd0gError.unsupportedPath(rawPath)
        }
        return canonical
    }

    private func parentAndName(of canonical: String) -> (parent: String, name: String) {
        let parent = (canonical as NSString).deletingLastPathComponent
        let name = (canonical as NSString).lastPathComponent
        return (parent, name)
    }

    private func protectedPaths() -> Set<String> {
        [
            Self.containersRoot,
            Self.applicationContainersRoot,
            Self.appGroupsRoot,
            Self.pluginContainersRoot,
            Self.mediaRoot,
            Self.libraryRoot
        ]
    }

    // MARK: Bridge helpers

    private func asDictionary(_ value: Any?) -> [String: Any] {
        if let dictionary = value as? [String: Any] { return dictionary }
        guard let raw = value as? [AnyHashable: Any] else { return [:] }
        var output: [String: Any] = [:]
        for (key, item) in raw {
            if let key = key as? String { output[key] = item }
        }
        return output
    }

    private func boolValue(_ dictionary: [String: Any], _ key: String) -> Bool {
        if let number = dictionary[key] as? NSNumber { return number.boolValue }
        return (dictionary[key] as? Bool) ?? false
    }

    private func stringValue(_ dictionary: [String: Any], _ key: String) -> String {
        (dictionary[key] as? String) ?? ""
    }

    private func intValue(_ dictionary: [String: Any], _ key: String) -> Int {
        (dictionary[key] as? NSNumber)?.intValue ?? 0
    }

    private func int32Value(_ dictionary: [String: Any], _ key: String) -> Int32 {
        (dictionary[key] as? NSNumber)?.int32Value ?? 0
    }

    private func doubleValue(_ dictionary: [String: Any], _ key: String) -> Double {
        (dictionary[key] as? NSNumber)?.doubleValue ?? 0
    }

    private func uint64Value(_ dictionary: [String: Any], _ key: String) -> UInt64 {
        (dictionary[key] as? NSNumber)?.uint64Value ?? 0
    }

    private func log(_ message: String) {
        NSLog("[ChillDog][hotd0g] %@", message)
    }

    // MARK: Access negotiation

    /// Explicitly starts hotd0g and proves the escape by opening real protected
    /// paths. Returns a short success summary for the UI.
    @discardableResult
    func prepare() throws -> String {
        lock.lock(); defer { lock.unlock() }

        if started {
            return "hotd0g уже активен — расширение доступа подтверждено в этом процессе."
        }

        try connectIfNeeded()

        var failures: [String] = []
        let probes = [Self.applicationContainersRoot, Self.mediaRoot, Self.libraryRoot]
        for (index, probe) in probes.enumerated() {
            do {
                // PhotosFileProvider needs a carrier; it is the primary route
                // for containers and Media. Library is reached by LocalStorage
                // fid= (slow inode sweep) or by the legacy bookmark route.
                try ensureAccess(to: probe, createDir: false, requireWritable: false, forceGrant: true)
                let message: String
                if index == 0 {
                    message = "hotd0g запущен: доступ к контейнерам приложений подтверждён."
                } else if index == 1 {
                    message = "hotd0g запущен: доступ к Media подтверждён."
                } else {
                    message = "hotd0g запущен: доступ к Library подтверждён."
                }
                log(message)
                return message
            } catch {
                failures.append("\(probe): \(error.localizedDescription)")
            }
        }

        let version = ProcessInfo.processInfo.operatingSystemVersionString
        var detail = failures.joined(separator: " ")
        if !Self.isSupportedOS {
            detail += " Эта версия iOS (\(version)) вне заявленного hotd0g диапазона 15.0–27.3 RC."
        }
        throw Hotd0gError.notStarted(detail)
    }

    /// Runs `body` while the engine holds its recursive lock and confirmed
    /// usable access to `path`.
    func withAccess<T>(
        path: String,
        createDir: Bool = false,
        requireWritable: Bool = true,
        body: (String) throws -> T
    ) throws -> T {
        lock.lock(); defer { lock.unlock() }
        let canonical = try normalizedPath(path)
        try ensureAccess(to: canonical, createDir: createDir, requireWritable: requireWritable)
        return try body(canonical)
    }

    private func connectIfNeeded() throws {
        guard !connected else { return }
        let result = asDictionary(hd_connect())
        guard boolValue(result, "ok") else {
            let detail = stringValue(result, "error")
            throw Hotd0gError.connectionFailed(detail.isEmpty ? "нет ответа" : detail)
        }
        connected = true
        log("Соединение с com.apple.siri.VoiceShortcuts.xpc установлено.")
    }

    private func status(_ path: String) -> [String: Any] {
        asDictionary(hd_status(path))
    }

    private func hasUsableAccess(_ path: String, requireWritable: Bool) -> Bool {
        let state = status(path)
        guard boolValue(state, "exists") else { return false }
        let isDirectory = boolValue(state, "isDir")
        // For directories hd_status.listable is backed by a real opendir(),
        // whereas access(R_OK) alone may report POSIX bits without sandbox
        // permission. Require an actually enumerable directory before deciding
        // that a grant is unnecessary.
        let readable = isDirectory ? boolValue(state, "listable") : boolValue(state, "readable")
        guard readable else { return false }
        return !requireWritable || boolValue(state, "writable")
    }

    private func hasCachedGrant(for path: String) -> Bool {
        grantedPaths.contains { granted in
            path == granted || path.hasPrefix(granted + "/")
        }
    }

    private func grantCandidates(for canonical: String) -> [String] {
        var result: [String] = []
        var current = canonical
        while isAllowed(current), !result.contains(current) {
            result.append(current)
            let parent = (current as NSString).deletingLastPathComponent
            guard parent != current, isAllowed(parent) else { break }
            current = parent
        }
        return result
    }

    private func grantSucceeded(_ result: [String: Any], candidate: String, requireWritable: Bool) -> Bool {
        guard boolValue(result, "ok") else { return false }
        // Never trust a boolean from the shim alone. The kernel-visible state
        // of the path is the source of truth.
        return hasUsableAccess(candidate, requireWritable: requireWritable)
    }

    private func finishGrant(candidate: String, canonical: String, requireWritable: Bool) -> Bool {
        let state = status(canonical)
        if boolValue(state, "exists"), !hasUsableAccess(canonical, requireWritable: requireWritable) {
            return false
        }
        grantedPaths.insert(candidate)
        started = true
        log("Доступ hotd0g подтверждён: \(canonical) (выдан для \(candidate)).")
        return true
    }

    private func ensureAccess(
        to canonical: String,
        createDir: Bool,
        requireWritable: Bool,
        forceGrant: Bool = false
    ) throws {
        if !forceGrant {
            if hasUsableAccess(canonical, requireWritable: requireWritable) {
                // Native access to our own container is usable without a grant;
                // it does not mark the exploit as started.
                return
            }
            if hasCachedGrant(for: canonical) {
                if !boolValue(status(canonical), "exists") || hasUsableAccess(canonical, requireWritable: requireWritable) {
                    return
                }
            }
        }

        try connectIfNeeded()

        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        let photosCapable = isUnder(canonical, Self.containersRoot) || isUnder(canonical, Self.mediaRoot)
        var lastReason = "системная служба не выдала расширение доступа"

        for candidate in grantCandidates(for: canonical) {
            if !forceGrant,
               hasUsableAccess(candidate, requireWritable: requireWritable),
               finishGrant(candidate: candidate, canonical: canonical, requireWritable: requireWritable) {
                return
            }

            // 1. PhotosFileProvider relative traversal. Upstream hotd0g reaches
            // Containers and Media through this route on iOS 15–27.3.
            if photosCapable {
                let photosResult = asDictionary(hd_photos_grant(candidate))
                if grantSucceeded(photosResult, candidate: candidate, requireWritable: requireWritable) {
                    if finishGrant(candidate: candidate, canonical: canonical, requireWritable: requireWritable) {
                        return
                    }
                } else {
                    lastReason = localizedFailure(photosResult)
                }
            }

            // 2. Plain bookmark resolution through VoiceShortcuts. Works on
            // older systems (15–17), newer ones refuse it for most paths.
            if major < 18 || !photosCapable {
                let bookmarkResult = asDictionary(hd_grant(candidate))
                if grantSucceeded(bookmarkResult, candidate: candidate, requireWritable: requireWritable) {
                    if finishGrant(candidate: candidate, canonical: canonical, requireWritable: requireWritable) {
                        return
                    }
                } else {
                    lastReason = localizedFailure(bookmarkResult)
                }
            }

            // 3. LocalStorage fid=<inode>. This is the Library route and a
            // fallback for the other roots. It is slower on first use because
            // upstream enumerates inodes.
            let fidResult = asDictionary(hd_fid_grant(candidate))
            if grantSucceeded(fidResult, candidate: candidate, requireWritable: requireWritable) {
                if finishGrant(candidate: candidate, canonical: canonical, requireWritable: requireWritable) {
                    return
                }
            } else {
                lastReason = localizedFailure(fidResult)
            }
        }

        let targetState = status(canonical)
        if boolValue(targetState, "exists") {
            let isDirectory = boolValue(targetState, "isDir")
            let readable = isDirectory ? boolValue(targetState, "listable") : boolValue(targetState, "readable")
            if !readable { throw Hotd0gError.notReadable(canonical) }
            if requireWritable && !boolValue(targetState, "writable") {
                throw Hotd0gError.notWritable(canonical)
            }
        }
        throw Hotd0gError.grantFailed(path: canonical, reason: lastReason)
    }

    private func localizedFailure(_ result: [String: Any]) -> String {
        let stage = stringValue(result, "stage")
        let state = stringValue(result, "state")
        let raw = stringValue(result, "error").isEmpty ? stringValue(result, "detail") : stringValue(result, "error")
        let detail = raw.lowercased()

        if stage == "carrier" || detail.contains("no carrier") || detail.contains("carrier bookmark") {
            return "не найден исходный bookmark iCloud Drive/Файлов. Войдите в iCloud, откройте приложение «Файлы» и повторите попытку."
        }
        if stage == "connect" || detail.contains("harness control") || detail.contains("could not create nsxpc") {
            return "нет соединения с VoiceShortcuts.xpc (\(raw.isEmpty ? "служба не ответила" : raw))."
        }
        if stage == "timeout" || detail.contains("no reply") || detail.contains("timeout") {
            return "системная служба не ответила вовремя. Повторите попытку, не сворачивая ChillDog."
        }
        if stage == "no-inode" || detail.contains("inode") {
            return "система не смогла сопоставить путь с inode."
        }
        if stage == "lstat" || stage == "bookmark" || detail.contains("no such file") {
            return "путь не найден или скрыт песочницей (\(raw))."
        }
        if stage == "refused" || state == "refused" || detail.contains("denied") || detail.contains("not permitted") || detail.contains("refused") || detail.contains("-2014") || detail.contains("-2001") {
            return "системная служба отклонила запрос. Возможно, эта версия iOS уже закрывает уязвимость."
        }
        if detail.contains("path must be under") {
            return "маршрут PhotosFileProvider не поддерживает этот путь."
        }
        if !raw.isEmpty { return raw }
        return "системная служба не подтвердила доступ. Проверьте версию iOS и повторите попытку."
    }

    // MARK: Container metadata

    private func containerIdentifier(at container: String) -> String? {
        var buffer = [CChar](repeating: 0, count: 512)
        let length = getxattr(container, "com.apple.containermanager.identifier", &buffer, 511, 0, 0)
        if length > 0 {
            buffer[min(Int(length), 511)] = 0
            if let identifier = String(validatingUTF8: buffer), !identifier.isEmpty {
                return identifier
            }
        }

        let metadataURL = URL(fileURLWithPath: container).appendingPathComponent(containerMetadataName)
        guard let data = try? Data(contentsOf: metadataURL),
              let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let metadata = object as? [String: Any] else { return nil }
        return metadata["MCMMetadataIdentifier"] as? String
    }

    // MARK: File operations

    func listDirectory(_ rawPath: String) throws -> [Hotd0gDirectoryEntry] {
        let canonical = try normalizedPath(rawPath)
        return try withAccess(path: canonical, requireWritable: false) { accessible in
            let result = asDictionary(hd_list(accessible))
            guard boolValue(result, "ok") else {
                throw Hotd0gError.cannotList(path: accessible, code: int32Value(result, "errnoValue"))
            }
            let rawEntries = (result["entries"] as? [[AnyHashable: Any]]) ?? []
            var entries: [Hotd0gDirectoryEntry] = rawEntries.compactMap { raw in
                let item = asDictionary(raw)
                let name = stringValue(item, "name")
                guard !name.isEmpty else { return nil }
                let modifiedRaw = doubleValue(item, "mtime")
                return Hotd0gDirectoryEntry(
                    name: name,
                    path: stringValue(item, "path"),
                    isDirectory: boolValue(item, "isDir"),
                    isSymbolicLink: boolValue(item, "isLink"),
                    linkTarget: stringValue(item, "linkTarget"),
                    linkIsDirectory: boolValue(item, "linkIsDir"),
                    size: uint64Value(item, "size"),
                    modified: modifiedRaw > 0 ? Date(timeIntervalSince1970: modifiedRaw) : nil,
                    modeString: stringValue(item, "modeString"),
                    readable: boolValue(item, "readable"),
                    writable: boolValue(item, "writable"),
                    bundleIdentifier: nil
                )
            }

            let metadataParents: Set<String> = [
                Self.applicationContainersRoot,
                Self.appGroupsRoot,
                Self.pluginContainersRoot,
                Self.containersRoot + "/Data/InternalDaemon",
                Self.containersRoot + "/Shared/SystemGroup"
            ]
            if metadataParents.contains(accessible) {
                for index in entries.indices where entries[index].isDirectory && !entries[index].isSymbolicLink {
                    entries[index].bundleIdentifier = containerIdentifier(at: entries[index].path)
                }
            }
            return entries
        }
    }

    /// Reads up to `maxBytes` of a regular file using the shim's read primitive.
    func readFile(at rawPath: String, maxBytes: Int = 32 * 1_048_576) throws -> Data {
        let canonical = try normalizedPath(rawPath)
        guard maxBytes > 0 else { return Data() }
        return try withAccess(path: canonical, requireWritable: false) { accessible in
            let state = status(accessible)
            guard boolValue(state, "exists") else {
                throw Hotd0gError.io(operation: "Чтение", path: accessible, reason: "файл не существует")
            }
            guard !boolValue(state, "isDir") else { throw Hotd0gError.isDirectory(accessible) }

            var output = Data()
            var offset: UInt64 = 0
            let limit = UInt64(maxBytes)
            while offset < limit {
                let wanted = min(readChunk, limit - offset)
                let result = asDictionary(hd_read(accessible, offset, wanted))
                guard boolValue(result, "ok") else {
                    let code = int32Value(result, "errnoValue")
                    throw Hotd0gError.io(operation: "Чтение", path: accessible, reason: "errno \(code): \(Hotd0gError.posixText(code))")
                }
                guard let chunk = result["data"] as? Data else {
                    throw Hotd0gError.io(operation: "Чтение", path: accessible, reason: "шим не вернул данные")
                }
                if chunk.isEmpty { break }
                output.append(chunk)
                offset += UInt64(chunk.count)
                if UInt64(chunk.count) < wanted { break }
            }
            return output
        }
    }

    /// Writes a file. The parent directory is the path that receives the
    /// writable extension, so both overwriting existing files and creating new
    /// siblings work with the same grant.
    func writeFile(at rawPath: String, data: Data) throws {
        let canonical = try normalizedPath(rawPath)
        let (parent, name) = parentAndName(of: canonical)
        guard !name.isEmpty, name != "/" else { throw Hotd0gError.invalidName(name) }
        try withAccess(path: parent, requireWritable: true) { accessibleParent in
            let target = (accessibleParent as NSString).appendingPathComponent(name)
            do {
                try data.write(to: URL(fileURLWithPath: target), options: [])
            } catch {
                throw Hotd0gError.io(operation: "Запись", path: target, reason: error.localizedDescription)
            }
            let check = asDictionary(hd_status(target))
            guard boolValue(check, "exists"), uint64Value(check, "size") == UInt64(data.count) else {
                throw Hotd0gError.io(operation: "Проверка записи", path: target, reason: "размер файла после записи не совпал")
            }
        }
    }

    func createDirectory(at rawPath: String) throws {
        let canonical = try normalizedPath(rawPath)
        let (parent, name) = parentAndName(of: canonical)
        guard !name.isEmpty, name != "/" else { throw Hotd0gError.invalidName(name) }
        try withAccess(path: parent, requireWritable: true) { accessibleParent in
            let target = (accessibleParent as NSString).appendingPathComponent(name)
            let manager = FileManager.default
            if manager.fileExists(atPath: target) { throw Hotd0gError.alreadyExists(target) }
            do {
                try manager.createDirectory(atPath: target, withIntermediateDirectories: false, attributes: nil)
            } catch {
                throw Hotd0gError.io(operation: "Создание каталога", path: target, reason: error.localizedDescription)
            }
        }
    }

    private func validateNewName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != ".", trimmed != "..", !trimmed.contains("/"), !trimmed.contains("\0") else {
            throw Hotd0gError.invalidName(name)
        }
        return trimmed
    }

    @discardableResult
    func renameItem(at rawPath: String, to newName: String) throws -> String {
        let canonical = try normalizedPath(rawPath)
        guard !protectedPaths().contains(canonical) else { throw Hotd0gError.protectedPath(canonical) }
        let validName = try validateNewName(newName)
        let (parent, _) = parentAndName(of: canonical)
        return try withAccess(path: parent, requireWritable: true) { accessibleParent in
            let source = (accessibleParent as NSString).appendingPathComponent((canonical as NSString).lastPathComponent)
            let target = (accessibleParent as NSString).appendingPathComponent(validName)
            let manager = FileManager.default
            guard !manager.fileExists(atPath: target) else { throw Hotd0gError.alreadyExists(target) }
            do {
                try manager.moveItem(atPath: source, toPath: target)
                return target
            } catch {
                throw Hotd0gError.io(operation: "Переименование", path: source, reason: error.localizedDescription)
            }
        }
    }

    func deleteItem(at rawPath: String) throws {
        let canonical = try normalizedPath(rawPath)
        guard !protectedPaths().contains(canonical) else { throw Hotd0gError.protectedPath(canonical) }
        let (parent, _) = parentAndName(of: canonical)
        try withAccess(path: parent, requireWritable: true) { accessibleParent in
            let target = (accessibleParent as NSString).appendingPathComponent((canonical as NSString).lastPathComponent)
            do {
                try FileManager.default.removeItem(atPath: target)
            } catch {
                throw Hotd0gError.io(operation: "Удаление", path: target, reason: error.localizedDescription)
            }
        }
    }

    private func uniqueDestination(in directory: String, preferredName: String) -> String {
        let manager = FileManager.default
        let candidate = (directory as NSString).appendingPathComponent(preferredName)
        if !manager.fileExists(atPath: candidate) { return candidate }

        let nsName = preferredName as NSString
        let ext = nsName.pathExtension
        let base = nsName.deletingPathExtension
        var index = 1
        while true {
            let suffix = ext.isEmpty ? "" : ".\(ext)"
            let name = "\(base) (\(index))\(suffix)"
            let path = (directory as NSString).appendingPathComponent(name)
            if !manager.fileExists(atPath: path) { return path }
            index += 1
        }
    }

    /// Copies an item chosen with UIDocumentPicker into a hotd0g directory.
    /// Returns the final name (a numeric suffix is added on collisions).
    @discardableResult
    func importItem(from sourceURL: URL, toDirectory rawDirectory: String) throws -> String {
        let canonicalDirectory = try normalizedPath(rawDirectory)
        return try withAccess(path: canonicalDirectory, requireWritable: true) { accessibleDirectory in
            let scoped = sourceURL.startAccessingSecurityScopedResource()
            defer { if scoped { sourceURL.stopAccessingSecurityScopedResource() } }

            let manager = FileManager.default
            var preferred = sourceURL.lastPathComponent
            if preferred.isEmpty || preferred == "/" { preferred = "Imported" }
            let destination = uniqueDestination(in: accessibleDirectory, preferredName: preferred)
            do {
                if manager.fileExists(atPath: destination) { try manager.removeItem(atPath: destination) }
                try manager.copyItem(at: sourceURL, to: URL(fileURLWithPath: destination))
            } catch {
                throw Hotd0gError.io(operation: "Импорт", path: destination, reason: error.localizedDescription)
            }
            return (destination as NSString).lastPathComponent
        }
    }

    /// Copies a file to ChillDog's private temporary directory for sharing.
    /// The returned URL is safe to hand to UIActivityViewController.
    func exportCopyToTemporary(at rawPath: String) throws -> URL {
        let canonical = try normalizedPath(rawPath)
        return try withAccess(path: canonical, requireWritable: false) { accessible in
            let state = status(accessible)
            guard boolValue(state, "exists") else {
                throw Hotd0gError.io(operation: "Экспорт", path: accessible, reason: "файл не существует")
            }
            guard !boolValue(state, "isDir") else { throw Hotd0gError.isDirectory(accessible) }

            let manager = FileManager.default
            let folder = manager.temporaryDirectory.appendingPathComponent("ChillDogShare-\(UUID().uuidString)", isDirectory: true)
            let name = (accessible as NSString).lastPathComponent
            let destination = folder.appendingPathComponent(name.isEmpty ? "File" : name)
            do {
                try manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: nil)
                try manager.copyItem(at: URL(fileURLWithPath: accessible), to: destination)
                return destination
            } catch {
                throw Hotd0gError.io(operation: "Экспорт", path: accessible, reason: error.localizedDescription)
            }
        }
    }
}
