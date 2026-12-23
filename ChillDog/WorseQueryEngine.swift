import Darwin
import Foundation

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
            return "App Group \(group) недоступна приложению. worse_query выдаёт sandbox-расширение только через контейнер App Group, который реально присутствует в подписи IPA. Проверьте, что provisioning profile содержит этот App Group (и что при переподписи через SideStore/AltStore она не была удалена)."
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

/// Swift lifecycle manager for the vendored forcequitOS/worse_query PoC.
///
/// The PoC swaps `<AppGroup>/Library/Caches` for a symlink to the target,
/// asks containermanagerd for an extension and restores the original directory.
/// The consumed extension stays valid until `worse_query_release(handle)`.
final class WorseQueryEngine {
    static let shared = WorseQueryEngine()
    static let appGroupIdentifier = "group.com.chilldog.tweaks"

    /// Upstream's PoC targets the Shared/AppGroup root first on all supported
    /// systems. iOS 26.x needs the alternate container query flags for it.
    static let defaultTarget = "/private/var/mobile/Containers/Shared/AppGroup"

    private let lock = NSLock()
    private var activeHandle: Int64?
    private var activeTarget: String?

    private init() {}

    var isAppGroupAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupIdentifier) != nil
    }

    var activeHandleValue: Int64? {
        lock.lock(); defer { lock.unlock() }
        return activeHandle
    }

    var activeTargetPath: String? {
        lock.lock(); defer { lock.unlock() }
        return activeTarget
    }

    /// Keeps one extension alive at a time. Calling again releases the old one.
    func run() throws -> WorseQuerySession {
        lock.lock(); defer { lock.unlock() }

        if let existing = activeHandle {
            worse_query_release(existing)
            activeHandle = nil
            activeTarget = nil
        }

        guard isAppGroupAvailable else {
            throw WorseQueryError.appGroupMissing(Self.appGroupIdentifier)
        }

        let target = Self.defaultTarget
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        // alt_flags=true is the iOS 26.x variant. Try the recommended value
        // first and the other one only if the query itself was rejected.
        let variants: [Bool] = major == 26 ? [true, false] : [false, true]
        var lastCode: Int64 = -255

        for alternate in variants {
            let handle = worse_query(target, Self.appGroupIdentifier, alternate, false)
            if handle >= 0 {
                activeHandle = handle
                activeTarget = target
                let fd = open(target, O_RDONLY | O_DIRECTORY)
                let listable = fd >= 0
                if fd >= 0 { close(fd) }
                NSLog("[ChillDog][worse_query] extension handle=%lld target=%@ altFlags=%@ listable=%@",
                      handle, target, alternate ? "true" : "false", listable ? "true" : "false")
                return WorseQuerySession(handle: handle, target: target, usedAlternateFlags: alternate, targetIsListable: listable)
            }
            lastCode = handle
            NSLog("[ChillDog][worse_query] attempt altFlags=%@ failed with %lld", alternate ? "true" : "false", handle)
            // Missing App Group / unsupported OS / missing target cannot be
            // fixed by changing flags.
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
