import Combine
import Foundation
import SwiftUI

// SpringBoard Global Preferences engine — ported from Erosion's GPStore.
//
// Lives at /private/var/mobile/Library/Preferences/.GlobalPreferences.plist.
// The file is inside hotd0g's Library root, so Hotd0gEngine grants access and
// then the plist is read/written through the app's own file layer.
// A pristine backup is preserved next to ChillDog's backups on first read.

enum GPURL {
    static let prefs = URL(fileURLWithPath: "/private/var/mobile/Library/Preferences/.GlobalPreferences.plist")
    static let prefsBackup = URL.documentsDirectory.appendingPathComponent("GlobalPreferences_Backup.plist")
}

enum GPKey {
    // liquid glass (26)
    static let lgFallback = "SolariumForceFallback"
    static let lgDisable = "com.apple.SwiftUI.DisableSolarium"
    static let lgSpecMot = "SBDisableSpecularEverywhereUsingLSSAssertion"
    static let lgOutRefr = "SolariumDisableOuterRefraction"
    static let lgHDR = "SolariumAllowHDR"
    static let lgClock = "SBDisallowGlassTime"
    static let lgDock = "SBDisableGlassDock"

    // time format
    static let timeFormat = "AppleICUTimeFormatStrings"

    // home screen
    static let iconFlyIn = "SBDisableIconFlyInAnimation"
    static let iconParallax = "SBDisableParallax"
    static let sbClockSec = "SBDisableClockIconSecondsHand"
    static let sbHiddenIcons = "SBIconVisibility"

    // lock screen & layout
    static let glassButtons = "SBDisallowGlassButtons"
    static let notifs = "SBHideNotifications"
    static let authLine = "SBShowAuthenticationEngineeringUI"
    static let rtl = "NSForceRightToLeftWritingDirection"

    // status bar
    static let uiBuildNum = "UIStatusBarShowBuildVersion"
    static let overrides = "SBShowStatusBarOverridesForRecording"
    static let rsrp = "SBShowRSSI"
    static let islandDisable = "SBSuppressDynamicIslandCompletely"
    static let breadcrumb = "SBNeverBreadcrumb"

    // overlays
    static let droplets = "SBHardwareButtonHintDropletsAlwaysVisibleInSnapshots"
    static let metalHud = "MetalForceHudEnabled"
    static let keyFlick = "GesturesEnabled"

    // locking behavior
    static let autoDim = "SBDisableAutoDim"
    static let autoDimAC = "SBDontDimOrLockOnAC"
    static let autoLockRespring = "SBDontLockAfterCrash"
    static let dontLockEver = "SBDontLockEver"

    // system behavior
    static let lpAlerts = "SBHideLowPowerAlerts"
    static let actionButtonCapture = "SBSimulateCaptureButtonUsingActionButton"
}

final class GPSStore: ObservableObject {
    static let shared = GPSStore()

    @Published var currentDict = [String: Any]()

    private init() {}

    // MARK: Access

    private func withPrefs<T>(_ body: (URL) throws -> T) throws -> T {
        try Hotd0gEngine.shared.withAccess(path: GPURL.prefs.path, requireWritable: true) { accessible in
            try body(URL(fileURLWithPath: accessible))
        }
    }

    // MARK: Read / write

    func load() throws {
        try withPrefs { url in
            let data = try Data(contentsOf: url)
            let object = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            guard let dict = object as? [String: Any] else { throw CDLocalizedError("Файл префсов повреждён.") }
            currentDict = dict
            if !FileManager.default.fileExists(atPath: GPURL.prefsBackup.path) {
                try data.write(to: GPURL.prefsBackup)
            }
        }
    }

    func apply() throws {
        try withPrefs { url in
            let data = try PropertyListSerialization.data(fromPropertyList: currentDict, format: .xml, options: 0)
            _ = try CDSystemWrite.atomic(data, to: url)
        }
    }

    func revert() throws {
        let backupData = try Data(contentsOf: GPURL.prefsBackup)
        try withPrefs { url in
            _ = try CDSystemWrite.atomic(backupData, to: url)
        }
        if let object = try? PropertyListSerialization.propertyList(from: backupData, options: [], format: nil),
           let dict = object as? [String: Any] { currentDict = dict }
    }

    // MARK: Bindings

    var timeFormat: String {
        get { (currentDict[GPKey.timeFormat] as? [String: Any])?["1"] as? String ?? "" }
        set {
            if dateFormatEnabled { currentDict[GPKey.timeFormat] = ["1": newValue] }
            else { currentDict.removeValue(forKey: GPKey.timeFormat) }
        }
    }

    var dateFormatEnabled: Bool {
        currentDict.keys.contains(GPKey.timeFormat)
    }

    func dateFormatBinding() -> Binding<Bool> {
        Binding(get: { [self] in self.dateFormatEnabled },
                set: { [self] enabled in
                    if enabled { self.currentDict[GPKey.timeFormat] = ["1": self.timeFormat] }
                    else { self.currentDict.removeValue(forKey: GPKey.timeFormat) }
                })
    }

    func keyBinding(_ key: String, shouldInvert: Bool = false) -> Binding<Bool> {
        Binding(get: { [self] in
            (self.currentDict[key] as? Bool ?? false) != shouldInvert
        }, set: { [self] enabled in
            let value = enabled != shouldInvert
            self.currentDict[key] = value ? true : nil
        })
    }
}
