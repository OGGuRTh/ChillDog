import SwiftUI
import UIKit

struct HomeView: View {
    @AppStorage("showBuildLabel") private var showBuildLabel = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("compactRows") private var compactRows = false

    @State private var showTweaks = false
    @State private var showExploits = false
    @State private var showFileManager = false
    @State private var showBuilder = false
    @State private var showSettings = false
    @State private var showDeviceInfo = false
    @State private var showRespringConfirmation = false
    @State private var showNeoSpring = false

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "v\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundView()

                VStack(spacing: 0) {
                    header.padding(.top, 30)
                    Spacer(minLength: 14)

                    GlassPanel {
                        VStack(spacing: 0) {
                            MenuRow(icon: "slider.horizontal.3", title: "Tweaks", accessory: true, compact: compactRows) {
                                tap(); showTweaks = true
                            }
                            separator
                            MenuRow(icon: "terminal.fill", title: "Exploits", accessory: true, compact: compactRows) {
                                tap(); showExploits = true
                            }
                            separator
                            MenuRow(icon: "folder.fill", title: "File Manager", accessory: true, compact: compactRows) {
                                tap(); showFileManager = true
                            }
                            separator
                            MenuRow(icon: "hammer.fill", title: "Build IPA", accessory: true, compact: compactRows) {
                                tap(); showBuilder = true
                            }
                            separator
                            MenuRow(icon: "gearshape.fill", title: "Settings", accessory: true, compact: compactRows) {
                                tap(); showSettings = true
                            }
                            separator
                            MenuRow(icon: "iphone", title: "Device Info", accessory: true, compact: compactRows) {
                                tap(); showDeviceInfo = true
                            }
                        }
                    }
                    .padding(.horizontal, 28)

                    Spacer(minLength: 14)

                    Button {
                        tap()
                        showRespringConfirmation = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Respring")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(.white.opacity(0.10), lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 24)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showTweaks) { TweaksView() }
            .navigationDestination(isPresented: $showExploits) { ExploitsView() }
            .navigationDestination(isPresented: $showFileManager) { Hotd0gFilesHomeView() }
            .navigationDestination(isPresented: $showBuilder) { GitHubBuildView() }
            .navigationDestination(isPresented: $showSettings) { SettingsView() }
            .navigationDestination(isPresented: $showDeviceInfo) { DeviceInfoView() }
            .alert("Перезагрузить SpringBoard?", isPresented: $showRespringConfirmation) {
                Button("Отмена", role: .cancel) {}
                Button("Respring", role: .destructive) {
                    // Let the alert finish dismissing before presenting the payload.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        showNeoSpring = true
                    }
                }
            } message: {
                Text("NeoSpring вызовет перезагрузку интерфейса SpringBoard через WebKit. Экран на несколько секунд станет чёрным, приложение может уйти в фон. Несохранённые данные в других приложениях могут быть потеряны.")
            }
            .fullScreenCover(isPresented: $showNeoSpring) {
                NeoSpringOverlay()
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
                Image(systemName: icon).font(.system(size: 20, weight: .medium)).foregroundStyle(.white.opacity(0.9)).frame(width: 24)
                Text(title).font(.system(size: 17, weight: .medium)).foregroundStyle(.white)
                Spacer()
                if accessory {
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.45))
                }
            }
            .padding(.horizontal, 20).padding(.vertical, compact ? 13 : 17).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
