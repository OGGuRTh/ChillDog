
import SwiftUI
import UIKit

struct ActionAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    var showsRespring: Bool = false
}

struct HomeView: View {
    @AppStorage("showBuildLabel") private var showBuildLabel = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("compactRows") private var compactRows = false

    @State private var showTweaks = false
    @State private var alert: ActionAlert?

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "v\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundView()

                VStack(spacing: 0) {
                    header
                        .padding(.top, 30)

                    Spacer()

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
                                icon: "arrow.clockwise",
                                title: "Respring",
                                compact: compactRows
                            ) {
                                tap()
                                showRespringConfirmation()
                            }
                        }
                    }
                    .padding(.horizontal, 28)

                    Spacer()

                    Button {
                        tap()
                        alert = ActionAlert(
                            title: "Apply",
                            message: "Чтобы применить твики, понадобится respring",
                            showsRespring: true
                        )
                    } label: {
                        Text("Apply")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 17)
                            .background(.ultraThinMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 24)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showTweaks) {
                TweaksView()
            }
            .alert(item: $alert) { item in
                if item.showsRespring {
                    return Alert(
                        title: Text(item.title),
                        message: Text(item.message),
                        primaryButton: .cancel(Text("Отмена")),
                        secondaryButton: .default(Text("Respring")) {
                            performRespring()
                        }
                    )
                } else {
                    return Alert(
                        title: Text(item.title),
                        message: Text(item.message),
                        dismissButton: .default(Text("OK"))
                    )
                }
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

            if showBuildLabel {
                Text("iOS \(UIDevice.current.systemVersion)")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(.white.opacity(0.92))

                Text(appVersion)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
            }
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

    private func showRespringConfirmation() {
        alert = ActionAlert(
            title: "Respring",
            message: "Перезапуск SpringBoard требует специальных системных привилегий.",
            showsRespring: true
        )
    }

    private func performRespring() {
        alert = ActionAlert(
            title: "Respring недоступен",
            message: "В этой сборке ChillDog нет подключённого системного механизма respring."
        )
    }

    private func tap() {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

struct TweaksView: View {
    @State private var showFootnoteEditor = false

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Tweaks")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    ExploitLauncherView()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Tweaks")
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        GlassPanel {
                            Button {
                                showFootnoteEditor = true
                            } label: {
                                HStack {
                                    Text("Lock Screen Footnote")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.white)

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.45))
                                }
                                .padding(17)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 25)
                .padding(.bottom, 35)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showFootnoteEditor) {
            FootnoteEditorView()
        }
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
