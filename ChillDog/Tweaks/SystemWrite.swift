import Darwin
import Foundation

// In-place, crash-safe system file writer (ported from Erosion's WriteHelpers).
// MobileGestalt cache and prefs plists must keep their inode — plain renames
// can break persisted caches — so we truncate, write, fsync and verify on the
// original file descriptor, rolling back to a preserved copy on failure.

enum CDFileWriteError: Error, LocalizedError {
    case open(errno: Int32)
    case truncate(errno: Int32)
    case write(errno: Int32)
    case sync(errno: Int32)
    case verificationFailed

    var errorDescription: String? {
        switch self {
        case .open(let code): return "Не удалось открыть файл (errno \(code))."
        case .truncate(let code): return "Не удалось очистить файл (errno \(code))."
        case .write(let code): return "Не удалось записать данные (errno \(code))."
        case .sync(let code): return "Сбой синхронизации (errno \(code))."
        case .verificationFailed: return "Проверка записанных данных не прошла."
        }
    }

    static func posixText(_ code: Int32) -> String {
        guard let message = strerror(code) else { return "неизвестная ошибка" }
        return String(cString: message)
    }
}

enum CDSystemWrite {
    /// Atomically (in place) replaces `url` content with `data`.
    @discardableResult
    static func atomic(_ data: Data, to url: URL) throws -> Data {
        guard let original = try? Data(contentsOf: url) else {
            throw CDFileWriteError.verificationFailed
        }

        let fd = url.path.withCString { open($0, O_RDWR | O_CLOEXEC | O_NOFOLLOW) }
        guard fd >= 0 else {
            throw CDFileWriteError.open(errno: errno)
        }
        defer { close(fd) }

        do {
            guard ftruncate(fd, 0) == 0 else {
                throw CDFileWriteError.truncate(errno: errno)
            }
            try writeAll(fd, data)
            guard fsync(fd) == 0 else {
                throw CDFileWriteError.sync(errno: errno)
            }
            guard lseek(fd, 0, SEEK_SET) >= 0 else {
                throw CDFileWriteError.verificationFailed
            }
            let verify = try readAll(fd)
            guard verify == data else {
                throw CDFileWriteError.verificationFailed
            }
            return data
        } catch {
            // Roll back to the preserved original so the file is never left
            // half-written.
            if ftruncate(fd, 0) == 0, lseek(fd, 0, SEEK_SET) >= 0 {
                _ = try? writeAll(fd, original)
                _ = fsync(fd)
            }
            throw error
        }
    }

    private static func readAll(_ fd: Int32) throws -> Data {
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let count = buffer.withUnsafeMutableBytes { raw in
                read(fd, raw.baseAddress, raw.count)
            }
            if count > 0 {
                result.append(buffer, count: count)
                continue
            }
            if count == 0 { return result }
            if errno == EINTR { continue }
            throw CDFileWriteError.verificationFailed
        }
    }

    private static func writeAll(_ fd: Int32, _ data: Data) throws {
        guard !data.isEmpty else { return }
        try data.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress else {
                throw CDFileWriteError.write(errno: EFAULT)
            }
            var offset = 0
            while offset < data.count {
                let written = write(fd, base.advanced(by: offset), data.count - offset)
                if written > 0 { offset += written; continue }
                if written < 0 && errno == EINTR { continue }
                throw CDFileWriteError.write(errno: errno)
            }
        }
    }
}

// MARK: plist helpers

extension NSMutableDictionary {
    /// Reads a plist file into an NSMutableDictionary, or nil.
    convenience init?(orNil url: URL) {
        if let dict = NSMutableDictionary(contentsOf: url) {
            self.init(dictionary: dict)
        } else if FileManager.default.fileExists(atPath: url.path),
                  let data = try? Data(contentsOf: url),
                  let object = try? PropertyListSerialization.propertyList(from: data, options: .mutableContainersAndLeaves, format: nil),
                  let dict = object as? NSMutableDictionary {
            self.init(dictionary: dict)
        } else {
            return nil
        }
    }
}
