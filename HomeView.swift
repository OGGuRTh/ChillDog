import SwiftUI
import UIKit

struct ActionAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String

    static func info(_ title: String, _ message: String) -> ActionAlert {
        ActionAlert(title: title, message: message)
    }
}

struct HomeView: View {
    @AppStorage("showBuildLabel") private var showBuildLabel = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("compactRows") private var compactRows = false
    @State private var showSettings = false
    @State private var showDeviceInfo = false
    @State private var showCredits = false
    @State private var showApplyInfo = false
    @State private var alert: ActionAlert?

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundView()
                VStack(spacing: 0) {
                    header.padding(.top, 30)
                    Spacer(minLength: 42)
                    GlassPanel {
                        VStack(spacing: 0) {
                            MenuRow(icon: "gearshape", title: "Settings", accessory: true, compact: compactRows) {
                                tap(); showSettings = true
                            }
                            separator
                            MenuRow(icon: "iphone.gen3", title: "Device information", accessory: true, compact: compactRows) {
                                tap(); showDeviceInfo = true
                            }
                            separator
                            MenuRow(icon: "arrow.clockwise", title: "Restart SpringBoard", compact: compactRows) {
                                tap()
                                alert = .info("Unavailable", "Restarting SpringBoard requires jailbreak-level privileges. ChillDog is currently an interface and utility app.")
                            }
                            separator
                            MenuRow(icon: "arrow.counterclockwise.circle", title: "Reboot Userspace", compact: compactRows) {
                                tap()
                                alert = .info("Unavailable", "A userspace reboot cannot be triggered by an ordinary iOS app. This button is intentionally disabled.")
                            }
                            separator
                            MenuRow(icon: "info.circle", title: "Credits", accessory: true, compact: compactRows) {
                                tap(); showCredits = true
                            }
                        }
                    }
                    .padding(.horizontal, 28)
                    Spacer(minLength: 50)
                    Button {
                        tap()
                        showApplyInfo = true
                    } label: {
                        HStack(spacing: 13) {
                            Image(systemName: "checkmark.circle")
                                .font(.system(size: 26))
                            Text("Apply")
                                .font(.system(size: 19, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 25)
                        .background(.ultraThinMaterial.opacity(0.70), in: RoundedRectangle(cornerRadius: 23, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 23).stroke(.white.opacity(0.10), lineWidth: 1) }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 28)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showSettings) { SettingsView() }
            .navigationDestination(isPresented: $showDeviceInfo) { DeviceInfoView() }
            .navigationDestination(isPresented: $showCredits) { CreditsView() }
            .alert(item: $alert) { item in
                Alert(title: Text(item.title), message: Text(item.message), dismissButton: .default(Text("OK")))
            }
            .alert("Applied", isPresented: $showApplyInfo) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Changes have been applied.")
            }
        }
        .tint(.white)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("ChillDog")
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .tracking(-2.2)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if showBuildLabel {
                Text("iOS \(UIDevice.current.systemVersion)")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(.white.opacity(0.92))
            }
            Text("System tools & customization")
                .font(.system(size: 17))
                .foregroundStyle(.white.opacity(0.60))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 42)
    }

    private var separator: some View {
        Rectangle().fill(.white.opacity(0.13)).frame(height: 1).padding(.leading, 38)
    }

    private func tap() {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

struct MenuRow: View {
    let icon: String
    let title: String
    var accessory: Bool = false
    var compact: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white)
                Spacer()
                if accessory {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, compact ? 13 : 17)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
