import SwiftUI
import UIKit

struct DeviceInfoView: View {
    private var deviceName: String { UIDevice.current.name }
    private var model: String { UIDevice.current.model }
    private var system: String { "iOS \(UIDevice.current.systemVersion)" }
    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
    private var info: String {
        """
        ChillDog diagnostics
        Device name: \(deviceName)
        Device type: \(model)
        System: \(system)
        App version: \(appVersion)
        Jailbreak status: Not detected by this app
        """
    }

    var body: some View {
        ZStack {
            BackgroundView()
            VStack(alignment: .leading, spacing: 22) {
                Text("Device information")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .padding(.top, 22)
                GlassPanel {
                    VStack(spacing: 0) {
                        infoRow("Device name", deviceName)
                        divider
                        infoRow("Device type", model)
                        divider
                        infoRow("System version", system)
                        divider
                        infoRow("ChillDog version", appVersion)
                        divider
                        infoRow("Jailbreak status", "Not detected")
                    }
                }
                Button {
                    UIPasteboard.general.string = info
                } label: {
                    Label("Copy diagnostics", systemImage: "doc.on.doc")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
                }
                .foregroundStyle(.white)
                Text("The app reports standard device metadata only. It does not inspect protected system areas.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
            }
            .padding(.horizontal, 26)
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var divider: some View {
        Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.white.opacity(0.68))
            Spacer(minLength: 12)
            Text(value).foregroundStyle(.white).multilineTextAlignment(.trailing)
        }
        .font(.system(size: 15))
        .padding(.vertical, 16)
    }
}
