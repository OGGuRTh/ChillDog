import Combine
import Darwin
import SwiftUI
import UIKit

// Shared UI helpers for the tweak screens.

// MARK: Alerts

struct CDLocalizedError: LocalizedError {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}

struct CDAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    var confirmLabel: String? = nil
    var onConfirm: (() -> Void)? = nil
    var showCancel = true
}

extension View {
    /// Small presenter for the tweak screens; attaches a single `.alert(item:)`.
    func cdAlert(_ alertBinding: Binding<CDAlert?>) -> some View {
    self.alert(item: alertBinding) { item in
            if let onConfirm = item.onConfirm {
                return Alert(
                    title: Text(item.title),
                    message: Text(item.message),
                    primaryButton: .default(Text(item.confirmLabel ?? "OK"), action: onConfirm),
                    secondaryButton: .cancel()
                )
            }
            if item.showCancel {
                return Alert(title: Text(item.title), message: Text(item.message), dismissButton: .cancel(Text("OK")))
            }
            return Alert(title: Text(item.title), message: Text(item.message), dismissButton: .default(Text("OK")))
        }
    }
}

// MARK: Haptics

enum CDHaptics {
    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
}

// MARK: List helpers (Liquid Glass flavoured)

struct CDHeaderLabel: View {
    let title: String
    let symbol: String

    init(_ title: String, symbol: String = "chevron.right") {
        self.title = title
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
            Text(title).font(.system(size: 13, weight: .bold)).tracking(0.4)
        }
        .foregroundStyle(.white.opacity(0.6))
        .textCase(nil)
    }
}

struct CDToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var tint: Color = .mint

    init(_ title: String, subtitle: String? = nil, isOn: Binding<Bool>, tint: Color = .mint) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
        self.tint = tint
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 16, weight: .medium))
                if let subtitle {
                    Text(subtitle).font(.system(size: 11.5)).foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.white)
        }
        .tint(tint)
    }
}

// MARK: Version / device helpers (ported logic from Erosion)

enum CDDevice {
    static var systemVersion: Double {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return Double(v.majorVersion) + Double(v.minorVersion) / 10
    }

    static var machineName: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        let identifier = mirror.children.reduce("") { partial, element in
            guard let value = element.value as? Int8, value != 0 else { return partial }
            return partial + String(UnicodeScalar(UInt8(value)))
        }
        return identifier.isEmpty ? "iPhone" : identifier
    }

    static var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    /// worse_query escape is available on iOS 26.0 – 26.7.2 and 27.0 – 27.3 beta 1.
    static var wqSupported: Bool {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        if v.majorVersion == 26 { return v.minorVersion <= 7 }
        if v.majorVersion == 27 { return v.minorVersion < 3 }
        return v.majorVersion == 18 && v.minorVersion <= 7
    }

    /// hotd0g covers iOS 15.0 – 27.3 (RC) for Containers / Media / Library.
    static var librarySupported: Bool {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return (15...27).contains(v.majorVersion)
    }
}
