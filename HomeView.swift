
import SwiftUI
import UIKit

struct ActionAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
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
        return "ChillDog \(version) (\(build))"
    }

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
                                icon: "arrow.clockwise",
                                title: "Respring",
                                compact: compactRows
                            ) {
                                tap()
                                alert = ActionAlert(
                                    title: "Unavailable",
                                    message: "This feature is not available in this build."
                                )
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

                Text(appVersion)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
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

struct TweaksView: View {
    @State private var showFootnoteEditor = false
    @State private var showHotdog = false

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Tweaks")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    GlassPanel {
                        VStack(spacing: 0) {
                            tweakRow(
                                icon: "pawprint.fill",
                                title: "hotd0g",
                                subtitle: "System component"
                            ) {
                                showHotdog = true
                            }

                            Rectangle()
                                .fill(.white.opacity(0.13))
                                .frame(height: 1)
                                .padding(.leading, 38)

                            tweakRow(
                                icon: "text.alignleft",
                                title: "Lock Screen Footnote",
                                subtitle: "Customize Lock Screen text"
                            ) {
                                showFootnoteEditor = true
                            }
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
        .navigationDestination(isPresented: $showHotdog) {
            HotdogView()
        }
    }

    private func tweakRow(
        icon: String,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .frame(width: 25)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))

                    Text(subtitle)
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
