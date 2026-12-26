import Combine
import Foundation
import SwiftUI

// MobileGestalt tweak engine — ported from Erosion's GestaltStore.
//
// Toggles live in the `CacheExtra` dictionary of the MobileGestalt cache:
//   /private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/
//       Library/Caches/com.apple.MobileGestalt.plist
// That path sits in a process sandbox, so it must first be opened with a
// worse_query sandbox extension (granted via WorseQueryEngine). The write is
// done in place (CDSystemWrite.atomic) so the cache survives a reboot.

enum MGURL {
    static let fsGestaltURL = URL(fileURLWithPath: "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist")
    static let savedGestaltURL = URL.documentsDirectory.appendingPathComponent("OriginalGestalt.plist")
}

enum MGKey {
    // hardware features
    static let island = "YlEtTtHlNesRBMal1CqRaA"        // DeviceSupportsDynamicIsland
    static let AOTime = "j8/Omm6s1lsmTDFsXjsBfA"        // DeviceSupportsAlwaysOnTime
    static let AOD = "2OOJf1VhaM7NxfRok3HbWQ"           // DeviceSupportsAlwaysOnDisplay
    static let AODVibrancy = "ykpu7qyhqFweVMKtxNylWA"   // DeviceSupportsAODVibrancy
    static let chargeLim = "37NVydb//GP/GrhuTN+exg"     // DeviceSupports80ChargeLimit
    static let bootChime = "QHxt+hGLaBPbQJbXiUJX3w"     // DeviceSupportsBootChime

    // internal
    static let intInstall = "EqrsVvjcYDdxHBiQmGhAWw"    // apple-internal-install
    static let intStorage = "LBJfwOEzExRxzlAnSuI7eg"    // InternalBuild

    // eligibility
    static let srd = "XYlJKKkj2hztRP1NWWnhlw"           // ResearchFuse
    static let appIntell = "A62OafQ85EJAiiqKn4agtg"     // DeviceSupportsGenerativeModelSystems
    static let regionCode = "h63QSdBCiT/z0WU6rdQv6Q"    // RegionCode
    static let regionSysconfig = "yK+xavymRGZ3xWc1tb8XDg" // RegionInfoFromSysconfig

    // preference bundles
    static let crashDet = "HCzWusHQwZDea6nNhaKndw"      // DeviceSupportsCollisionSOS
    static let pwm = "6IejgN+1Fmu5/QrZFOIeNw"           // DeviceSupportsPulseWidthMaximization
    static let appPencil = "yhHcB0iH0d1XzPO/CFd3ow"     // DeviceSupportsApplePencil
    static let camButton = "CwvKxM2cEogD3p+HYgaW0Q"     // CameraButtonCapability
    static let grapPefr = "oOV1jhJbdV3AddkcCg0AEA"      // apple-graphics-performance-tier
    static let actButton = "cT44WE1EohiwRzhsZ8xEsw"     // RingerButtonCapability
    static let tapToWake = "yZf3GTRMGTuwSV/lD7Cagw"     // DeviceSupportsTapToWake

    // ipados
    static let stageMgr = "qeaj75wk3HF4DwQ8qbIi7g"      // DeviceSupportsEnhancedMultitasking
    static let ipadosCacheEx = [
        "uKc7FPnEO++lVhHWHFlGbQ",   // ipad
        "mG0AnH/Vy1veoqoLRAIgTA",   // MedusaFloatingLiveAppCapability
        "UCG5MkVahJxG1YULbbd5Bg",   // MedusaOverlayAppCapability
        "ZYqko/XM5zD3XBfN5RmaXA",   // MedusaPinnedAppCapability
        "nVh/gwNpy7Jv1NOk00CMrw",   // MedusaPIPCapability
        "qeaj75wk3HF4DwQ8qbIi7g",   // DeviceSupportsEnhancedMultitasking
    ]

    // lookup
    static let deviceClass = "+3Uf0Pm5F8Xy7Onyvko0vA"   // DeviceClass
    static let artwork = "oPeik/9e8lQWMszEjbPzng"       // ArtworkTraits
    static let prodType = "h9jDsbgj7xIVeIQ8S3/X3Q"      // ProductType
}

final class GestaltStore: ObservableObject {
    static let shared = GestaltStore()

    @Published var mgCurrentDict = NSMutableDictionary()

    var cacheExtra: NSMutableDictionary {
        mgCurrentDict["CacheExtra"] as? NSMutableDictionary ?? NSMutableDictionary()
    }

    private init() {}

    // MARK: Access

    /// Opens the MobileGestalt cache with a worse_query sandbox extension.
    func ensureAccess() throws {
        let cacheParent = MGURL.fsGestaltURL.deletingLastPathComponent().path
        guard FileManager.default.isWritableFile(atPath: cacheParent) == false else { return }
        try WorseQueryEngine.shared.grantAccess(to: cacheParent)
    }

    // MARK: Load / save

    func load(shouldResetSaved: Bool = false) throws -> NSMutableDictionary {
        try ensureAccess()

        let mgData: Data
        do {
            mgData = try Data(contentsOf: MGURL.fsGestaltURL)
        } catch {
            throw "Не удалось прочитать MobileGestalt: \(error.localizedDescription)"
        }

        if !FileManager.default.fileExists(atPath: MGURL.savedGestaltURL.path) {
            try mgData.write(to: MGURL.savedGestaltURL)
        } else if shouldResetSaved {
            try mgData.write(to: MGURL.savedGestaltURL)
        }

        guard let dict = NSMutableDictionary(contentsOf: MGURL.fsGestaltURL) else {
            throw "Не удалось открыть MobileGestalt.plist как словарь."
        }
        mgCurrentDict = dict
        return dict
    }

    /// Serializes the current dictionary (CacheExtra changes included) and
    /// writes it back in place.
    func save() throws {
        try ensureAccess()
        let data = try PropertyListSerialization.data(fromPropertyList: mgCurrentDict, format: .binary, options: 0)
        _ = try CDSystemWrite.atomic(data, to: MGURL.fsGestaltURL)
    }

    // MARK: Bindings for toggles

    func isEnabled(_ key: String, enableValue: Int = 1) -> Bool {
        (cacheExtra[key] as? Int) == enableValue
    }

    func isEnabled(_ keys: [String], enableValue: Int = 1) -> Bool {
        let values = keys.compactMap { cacheExtra[$0] as? Int }
        guard !values.isEmpty, let first = values.first else { return false }
        return values.allSatisfy { $0 == first } && first == enableValue
    }

    func strVal(forKey key: String) -> String {
        cacheExtra[key] as? String ?? ""
    }

    func mgKeyBinding(_ keys: [String], defaultValue: Int = 0, enableValue: Int = 1) -> Binding<Bool> {
        Binding(get: { [self] in
            (self.cacheExtra[keys.first!] as? Int) == enableValue
        }, set: { [self] enabled in
            self.objectWillChange.send()
            for key in keys {
                if enabled { self.cacheExtra[key] = enableValue } else { self.cacheExtra.removeObject(forKey: key) }
            }
        })
    }

    func mgRegionRestrictionsBinding() -> Binding<Bool> {
        Binding(get: { [self] in
            self.cacheExtra[MGKey.regionCode] as? String == "LL" &&
            self.cacheExtra[MGKey.regionSysconfig] as? String == "LL/A"
        }, set: { [self] enabled in
            self.objectWillChange.send()
            if enabled {
                self.cacheExtra[MGKey.regionCode] = "LL"
                self.cacheExtra[MGKey.regionSysconfig] = "LL/A"
            } else {
                self.cacheExtra.removeObject(forKey: MGKey.regionCode)
                self.cacheExtra.removeObject(forKey: MGKey.regionSysconfig)
            }
        })
    }

    func mgTrollPadBinding() -> Binding<Bool> {
        Binding(get: { [self] in
            (self.cacheExtra[MGKey.ipadosCacheEx.first!] as? Int) == 1
        }, set: { [self] enabled in
            self.objectWillChange.send()
            if self.mgSetiPadOS(enable: enabled) {
                for key in MGKey.ipadosCacheEx {
                    if enabled { self.cacheExtra[key] = 1 } else { self.cacheExtra.removeObject(forKey: key) }
                }
            }
        })
    }

    // MARK: iPadOS UI (CacheData slice patch)

    /// Flips the iPadOS-mode flag inside the binary CacheData record — the
    /// file-based method Erosion/Nugget use. Returns false if the pattern is
    /// not found on this build.
    func mgSetiPadOS(enable: Bool) -> Bool {
        guard let cacheData = mgCurrentDict["CacheData"] as? Data else { return false }
        let hexString = cacheData.map { String(format: "%02x", $0) }.joined()
        var hex = Array(hexString)
        let sliceStart = 1616
        let sliceLength = 200
        guard hex.count > sliceStart else { return false }

        let end = min(hex.count, sliceStart + sliceLength)
        let slice = String(hex[sliceStart..<end])
        guard let regex = try? NSRegularExpression(pattern: "0+(?:5555)*([0-9a-f]{4})") else { return false }
        let nsRange = NSRange(slice.startIndex..<slice.endIndex, in: slice)

        var matchedOffset: Int?
        regex.enumerateMatches(in: slice, range: nsRange) { match, _, stop in
            guard let match, let range = Range(match.range(at: 1), in: slice) else { return }
            let value = slice[range]
            if value.filter({ $0 != "0" }).count >= 3 {
                matchedOffset = sliceStart + slice.distance(from: slice.startIndex, to: range.lowerBound)
                stop.pointee = true
            }
        }

        guard let offset = matchedOffset else { return false }
        let rightOffset = offset + 13
        let leftOffset = offset - 67
        guard leftOffset > 0, rightOffset < hex.count - 1 else { return false }

        for position in [leftOffset, rightOffset] {
            guard ["1", "3"].contains(String(hex[position])),
                  hex[position - 1] == "0", hex[position + 1] == "0" else { return false }
        }

        hex[leftOffset] = enable ? "3" : "1"

        var updatedData = Data(capacity: hex.count / 2)
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard next <= hex.endIndex, let byte = UInt8(String(hex[index..<next]), radix: 16) else { return false }
            updatedData.append(byte)
            index = next
        }

        mgCurrentDict["CacheData"] = updatedData
        return true
    }

    // MARK: Revert / reset

    func revert() throws {
        guard let saved = NSMutableDictionary(contentsOf: MGURL.savedGestaltURL) else {
            throw "Резервная копия OriginalGestalt.plist не найдена."
        }
        try ensureAccess()
        mgCurrentDict = saved
        let data = try PropertyListSerialization.data(fromPropertyList: saved, format: .binary, options: 0)
        _ = try CDSystemWrite.atomic(data, to: MGURL.fsGestaltURL)
    }

    func resetFileSystem() throws {
        try ensureAccess()
        if FileManager.default.fileExists(atPath: MGURL.fsGestaltURL.path) {
            try FileManager.default.removeItem(at: MGURL.fsGestaltURL)
        }
        if FileManager.default.fileExists(atPath: MGURL.savedGestaltURL.path) {
            try FileManager.default.removeItem(at: MGURL.savedGestaltURL)
        }
    }
}

extension String: LocalizedError {
    public var errorDescription: String? { self }
}
