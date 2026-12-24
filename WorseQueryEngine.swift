import Darwin
import Foundation
import Security

struct WorseQuerySession {
    let handle: Int64
    let target: String
    let usedAlternateFlags: Bool
    let targetIsListable: Bool
}

enum WorseQueryError: LocalizedError {
    case appGroupMissing(String)
    case extensionFailed(code: Int64)

    var errorDescription: String? {
        switch self {
        case .appGroupMissing(let group):
            return "App Group \(group) недоступна приложению. worse_query выдаёт sandbox-расширение только через контейнер App Group, который реально присутствует в подписи IPA. Проверьте, что provisioning profile содержит App Group (и что при переподписи через SideStore/AltStore она не была удалена)."
        case .extensionFailed(let code):
            switch code {
            case -1:
                return "worse_query: приложению не доступен контейнер App Group."
            case -2:
                return "worse_query: не удалось найти функции libsystem_containermanager (iOS не поддерживается или изменился API)."
            case -3:
                return "worse_query: containermanagerd не создал объект запроса."
            case -4:
                return "worse_query: не удалось подготовить symlink Library/Caches в контейнере App Group."
            case -5:
                return "worse_query: containermanagerd отклонил запрос. Вероятно, уязвимость закрыта в этой версии iOS или App Group не соответствует подписи."
            case -6:
                return "worse_query: ядро отказалось выдавать sandbox extension."
            case -255:
                return "worse_query: целевой каталог не существует."
            default:
                return "worse_query: неизвестная ошибка (\(code))."
            }
        }
    }
}

/// Lifecycle manager for the vendored forcequitOS/worse_query PoC.
///
/// The PoC swaps `<AppGroup>/Library/Caches` for a symlink to the target,
/// asks containermanagerd for an extension and restores the original directory.
/// The consumed extension stays valid until `worse_query_release(handle)`.
///
/// The App Group is read dynamically from the running process entitlements
/// (multi-group fallback, as in WorkTweaks) so signer-rewritten bundle ids and
/// team-suffixed groups work automatically.
final class WorseQueryEngine {
    static let shared = WorseQueryEngine()

    static let fallbackAppGroup = "group.com.chilldog.tweaks"
    static let appContainersRoot = "/private/var/mobile/Containers/Data/Application"
    static let appGroupsRoot = "/private/var/mobile/Containers/Shared/AppGroup"
    static let systemGroupRoot = "/private/var/containers/Shared/SystemGroup"

    private let lock = NSLock()
    private var activeHandle: Int64?
    private var activeTarget: String?

    private init() {}

    // MARK: App Group

    /// The app group actually granted to this process: every value from the
    /// running profile's entitlement (team-prefixed on signed installs), with
    /// the plain project group as a fallback. Returns the first candidate whose
    /// container is really accessible.
    static var activeGroupIdentifier: String {
        let entitlementGroups = entitlementGroups()
        var candidates = entitlementGroups
        if !candidates.contains(where: { $0.hasSuffix(fallbackAppGroup) }) {
            candidates.append(fallbackAppGroup)
        }
        for candidate in candidates {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: candidate) != nil {
                return candidate
            }
        }
        return candidates.first ?? fallbackAppGroup
    }

    private static func entitlementGroups() -> [String] {
        guard let task = SecTaskCreateFromSelf(nil) else { return [] }
        guard let value = SecTaskCopyValueForEntitlement(task, "com.apple.security.application-groups" as CFString, nil),
              let groups = value as? [String] else { return [] }
        return groups
    }

    var isAppGroupAvailable: Bool {
        !Self.entitlementGroups().isEmpty &&
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.activeGroupIdentifier) != nil
    }

    var activeHandleValue: Int64? {
        lock.lock(); defer { lock.unlock() }
        return activeHandle
    }

    var activeTargetPath: String? {
        lock.lock(); defer { lock.unlock() }
        return activeTarget
    }

    // MARK: Grants

    /// The classic entry point: grant the Shared/AppGroup root (the README's
    /// primary target on iOS 26/27). Kept for backward compatibility and
    /// as the "Exploits → worse_query" action.
    func run() throws -> WorseQuerySession {
        try grantAccess(to: Self.appGroupsRoot)
    }

    /// Grants a sandbox extension for an arbitrary path supported by
    /// worse_query (App Group / SystemGroup / System roots and their children).
    /// Replaces any previously active grant.
    @discardableResult
    func grantAccess(to path: String) throws -> WorseQuerySession {
        lock.lock(); defer { lock.unlock() }

        if let existing = activeHandle {
            worse_query_release(existing)
            activeHandle = nil
            activeTarget = nil
        }

        guard !Self.entitlementGroups().isEmpty else {
            throw WorseQueryError.appGroupMissing(Self.activeGroupIdentifier)
        }

        let target = path.hasPrefix("/var/") ? "/private" + path : path
        let group = Self.activeGroupIdentifier
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        // alt_flags=true is the iOS 26.x variant. Try the recommended value
        // first and the other one only if the query itself was rejected.
        let variants: [Bool] = major == 26 ? [true, false] : [false, true]
        var lastCode: Int64 = -255

        for alternate in variants {
            let handle = worse_query(target, group, alternate, false)
            if handle >= 0 {
                activeHandle = handle
                activeTarget = target
                let fd = open(target, O_RDONLY | O_DIRECTORY)
                let listable = fd >= 0
                if fd >= 0 { close(fd) }
                NSLog("[ChillDog][worse_query] extension handle=%lld target=%@ group=%@ altFlags=%@ listable=%@",
                      handle, target, group, alternate ? "true" : "false", listable ? "true" : "false")
                return WorseQuerySession(handle: handle, target: target, usedAlternateFlags: alternate, targetIsListable: listable)
            }
            lastCode = handle
            NSLog("[ChillDog][worse_query] attempt altFlags=%@ failed with %lld", alternate ? "true" : "false", handle)
            if handle == -1 || handle == -2 || handle == -255 { break }
        }

        throw WorseQueryError.extensionFailed(code: lastCode)
    }

    func release() {
        lock.lock(); defer { lock.unlock() }
        if let existing = activeHandle {
            worse_query_release(existing)
            NSLog("[ChillDog][worse_query] released extension handle=%lld", existing)
        }
        activeHandle = nil
        activeTarget = nil
    }

    deinit {
        if let existing = activeHandle { worse_query_release(existing) }
    }
}
