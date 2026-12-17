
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
                                title: "Respring",
                                compact: compactRows
                            ) {
                                tap()
                                alert = .info(
                                    "Respring unavailable",
                                    "A privileged SpringBoard restart helper is not integrated in this build."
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
    @State private var lastCheck = Date()
    @State private var appContainerAvailable: Bool? = nil
    @State private var showFootnoteInfo = false

    private var containerStatus: String {
        guard let available = appContainerAvailable else {
            return "Not checked"
        }
        return available ? "Available" : "Unavailable"
    }

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Tweaks")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("COMPONENT STATUS")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.55))

                    GlassPanel {
                        VStack(spacing: 0) {
                            ExploitStatusRow(
                                name: "hotd0g",
                                detail: "Integration status",
                                status: "Not integrated",
                                symbol: "xmark.circle.fill",
                                active: false
                            )

                            separator

                            ExploitStatusRow(
                                name: "App container",
                                detail: "Own app storage",
                                status: containerStatus,
                                symbol: appContainerAvailable == true
                                    ? "checkmark.circle.fill"
                                    : "lock.fill",
                                active: appContainerAvailable == true
                            )
                        }
                    }

                    Button(action: refreshStatus) {
                        Label("Refresh status", systemImage: "arrow.clockwise")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)

                    Text("Last check: \(lastCheck.formatted(date: .omitted, time: .standard))")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.5))

                    Text("AVAILABLE TWEAKS")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.top, 8)

                    GlassPanel {
                        Button {
                            showFootnoteInfo = true
                        } label: {
                            HStack(spacing: 13) {
                                Image(systemName: "text.alignleft")
                                    .font(.system(size: 20))
                                    .frame(width: 25)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Lock Screen Footnote")
                                        .font(.system(size: 16, weight: .semibold))

                                    Text("Not implemented yet")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.white.opacity(0.58))
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                            .foregroundStyle(.white)
                            .padding(17)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 25)
                .padding(.bottom, 35)
            }
        }
        .onAppear(perform: refreshStatus)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Lock Screen Footnote", isPresented: $showFootnoteInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The editor is not implemented yet.")
        }
    }

    private func refreshStatus() {
        let result = ComponentDiagnostics.checkAppContainer()
        appContainerAvailable = result.available
        lastCheck = Date()
    }

    private var separator: some View {
        Rectangle()
            .fill(.white.opacity(0.13))
            .frame(height: 1)
            .padding(.leading, 38)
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
                .foregroundStyle(active ? .green : .white.opacity(0.55))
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
