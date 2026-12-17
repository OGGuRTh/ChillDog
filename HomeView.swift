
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

    @State private var showTweaks = false
    @State private var showDeviceInfo = false
    @State private var showCredits = false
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
                            MenuRow(
                                icon: "slider.horizontal.3",
                                title: "Tweaks",
                                accessory: true,
                                compact: compactRows
                            ) {
                                tap()
                                showTweaks = true
                            }

                            separator

                            MenuRow(
                                icon: "iphone.gen3",
                                title: "Device information",
                                accessory: true,
                                compact: compactRows
                            ) {
                                tap()
                                showDeviceInfo = true
                            }

                            separator

                            MenuRow(
                                icon: "arrow.clockwise",
                                title: "Restart SpringBoard",
                                compact: compactRows
                            ) {
                                tap()
                                alert = .info(
                                    "Unavailable",
                                    "Requires jailbreak-level privileges."
                                )
                            }

                            separator

                            MenuRow(
                                icon: "arrow.counterclockwise.circle",
                                title: "Reboot Userspace",
                                compact: compactRows
                            ) {
                                tap()
                                alert = .info(
                                    "Unavailable",
                                    "Not available in this build."
                                )
                            }

                            separator

                            MenuRow(
                                icon: "info.circle",
                                title: "Credits",
                                accessory: true,
                                compact: compactRows
                            ) {
                                tap()
                                showCredits = true
                            }
                        }
                    }
                    .padding(.horizontal, 28)

                    Spacer(minLength: 50)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showTweaks) {
                TweaksView()
            }
            .navigationDestination(isPresented: $showDeviceInfo) {
                DeviceInfoView()
            }
            .navigationDestination(isPresented: $showCredits) {
                CreditsView()
            }
            .alert(item: $alert) { item in
                Alert(
                    title: Text(item.title),
                    message: Text(item.message),
                    dismissButton: .default(Text("OK"))
                )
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
        Rectangle()
            .fill(.white.opacity(0.13))
            .frame(height: 1)
            .padding(.leading, 38)
    }

    private func tap() {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

// MARK: - Tweaks

struct TweaksView: View {
    @State private var checkCompleted = false

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Tweaks")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("EXPLOIT STATUS")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.55))

                    GlassPanel {
                        VStack(spacing: 0) {
                            ExploitStatusRow(
                                name: "hotd0g",
                                detail: "Sandbox escape",
                                status: "Not integrated",
                                symbol: "xmark.circle.fill",
                                active: false
                            )

                            separator

                            ExploitStatusRow(
                                name: "Sandbox access",
                                detail: "External file access",
                                status: "Not available",
                                symbol: "lock.fill",
                                active: false
                            )
                        }
                    }

                    Text(
                        checkCompleted
                        ? "Startup check completed. Exploit payload is not bundled."
                        : "Checking components..."
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.58))

                    Text("More tweaks coming soon.")
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.65))
                        .padding(.top, 10)
                }
                .padding(.horizontal, 26)
                .padding(.top, 25)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            checkCompleted = false
            checkExploitComponents()
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(.white.opacity(0.13))
            .frame(height: 1)
            .padding(.leading, 38)
    }

    private func checkExploitComponents() {
        // Проверка наличия интеграции.
        // Настоящий hotd0g пока не подключён.
        let hasHotdogPayload = Bundle.main.url(
            forResource: "hotd0g",
            withExtension: "framework"
        ) != nil

        checkCompleted = true

        // Наличие framework само по себе ещё не доказывает
        // успешный выход из sandbox.
        _ = hasHotdogPayload
    }
}

private struct ExploitStatusRow: View {
    let name: String
    let detail: String
    let status: String
    let symbol: String
    let active: Bool

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(
                    active ? .green : .white.opacity(0.55)
                )
                .frame(width: 25)

            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)

                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.58))
            }

            Spacer()

            Text(status)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.68))
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 18)
    }
}

// MARK: - Menu row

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
