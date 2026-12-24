
import Foundation

enum FootnoteSystemAccess {
    private static let plistPath =
        "/var/mobile/Library/Preferences/com.apple.springboard.plist"

    private static let keys = [
        "SBCustomLockScreenFootnote",
        "SBDidSetCustomLockScreenFootnote",
        "LockScreenFootnote",
        "SBFootnoteText"
    ]

    enum AccessError: LocalizedError {
        case fileMissing
        case backupFailed
        case writeFailed
        case verificationFailed

        var errorDescription: String? {
            switch self {
            case .fileMissing:
                return "SpringBoard preferences file was not found."
            case .backupFailed:
                return "Could not create a backup."
            case .writeFailed:
                return "iOS denied access to the SpringBoard preferences file."
            case .verificationFailed:
                return "The written value could not be verified."
            }
        }
    }

    static func apply(_ text: String) throws {
        let url = URL(fileURLWithPath: plistPath)
        let manager = FileManager.default

        guard manager.fileExists(atPath: plistPath) else {
            throw AccessError.fileMissing
        }

        let originalData: Data
        do {
            originalData = try Data(contentsOf: url)
        } catch {
            throw AccessError.writeFailed
        }

        // Save an app-owned backup before attempting the change.
        let documents = manager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        let backupURL = documents.appendingPathComponent(
            "SpringBoard-backup-\(Int(Date().timeIntervalSince1970)).plist"
        )

        do {
            try originalData.write(to: backupURL, options: .atomic)
        } catch {
            throw AccessError.backupFailed
        }

        var plist: [String: Any]
        do {
            let object = try PropertyListSerialization.propertyList(
                from: originalData,
                options: [],
                format: nil
            )

            guard let dictionary = object as? [String: Any] else {
                throw AccessError.writeFailed
            }

            plist = dictionary
        } catch {
            throw AccessError.writeFailed
        }

        plist["SBCustomLockScreenFootnote"] = text
        plist["SBDidSetCustomLockScreenFootnote"] = true
        plist["LockScreenFootnote"] = text
        plist["SBFootnoteText"] = text

        let updatedData: Data
        do {
            updatedData = try PropertyListSerialization.data(
                fromPropertyList: plist,
                format: .binary,
                options: 0
            )
        } catch {
            throw AccessError.writeFailed
        }

        do {
            try updatedData.write(to: url, options: .atomic)
        } catch {
            throw AccessError.writeFailed
        }

        // Read back and verify.
        do {
            let checkData = try Data(contentsOf: url)
            let object = try PropertyListSerialization.propertyList(
                from: checkData,
                options: [],
                format: nil
            )

            guard
                let check = object as? [String: Any],
                check["SBCustomLockScreenFootnote"] as? String == text,
                check["LockScreenFootnote"] as? String == text
            else {
                throw AccessError.verificationFailed
            }
        } catch {
            throw AccessError.verificationFailed
        }
    }

    static func clear() throws {
        let url = URL(fileURLWithPath: plistPath)

        guard FileManager.default.fileExists(atPath: plistPath) else {
            throw AccessError.fileMissing
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw AccessError.writeFailed
        }

        var plist: [String: Any]
        do {
            let object = try PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
            )

            guard let dictionary = object as? [String: Any] else {
                throw AccessError.writeFailed
            }

            plist = dictionary
        } catch {
            throw AccessError.writeFailed
        }

        keys.forEach { plist.removeValue(forKey: $0) }

        do {
            let updated = try PropertyListSerialization.data(
                fromPropertyList: plist,
                format: .binary,
                options: 0
            )
            try updated.write(to: url, options: .atomic)
        } catch {
            throw AccessError.writeFailed
        }
    }
}
