import SwiftUI
import UIKit

struct SettingsView: View {
    @AppStorage("showBuildLabel") private var showBuildLabel = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("compactRows") private var compactRows = false
    @State private var showResetAlert = false
    @State private var probes: [CDAccessProbe] = []
    @State private var probeRunning = false

    var body: some View {
        ZStack {
            BackgroundView()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 23) {
                    Text("Settings")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .padding(.top, 22)
                    GlassPanel {
                        VStack(spacing: 0) {
                            settingToggle("Show iOS version", detail: "Display the installed iOS version on the home screen", value: $showBuildLabel)
                            divider
                            settingToggle("Haptic feedback", detail: "Vibration feedback when tapping menu items", value: $hapticsEnabled)
                            divider
                            settingToggle("Compact menu", detail: "Use tighter spacing in the main menu", value: $compactRows)
                        }
                    }
                    diagnosticsPanel
                    GlassPanel {
                        Button(role: .destructive) { showResetAlert = true } label: {
                            HStack {
                                Image(systemName: "arrow.counterclockwise")
                                Text("Reset app preferences")
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.5))
                            }
                            .foregroundStyle(.white)
                            .padding(.vertical, 13)
                        }
                    }
                    Text("These settings only affect ChillDog. They do not modify iOS, MobileGestalt or SpringBoard.")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.62))
                    Spacer(minLength: 30)
                }
                .padding(.horizontal, 26)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: runProbe)
        .alert("Reset preferences?", isPresented: $showResetAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                showBuildLabel = true
                hapticsEnabled = true
                compactRows = false
            }
        } message: { Text("All ChillDog settings will return to their defaults.") }
    }

    // MARK: Diagnostics

    private var diagnosticsPanel: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 12) {
                    Image(systemName: "stethoscope")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.cyan)
                        .frame(width: 38, height: 38)
                        .background(Color.cyan.opacity(0.15), in: RoundedRectangle(cornerRadius: 11))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Диагностика / Эксплойты")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                        Text("Живой статус доступа к системе")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.58))
                    }
                    Spacer()
                    if probeRunning {
                        ProgressView().tint(.white)
                    } else {
                        Button {
                            runProbe()
                        } label: {
                            Label("Проверить", systemImage: "arrow.clockwise")
                                .font(.system(size: 13, weight: .semibold))
                        }
                    }
                }

                infoRow("iOS", "\(CDDevice.systemVersion) · \(ProcessInfo.processInfo.operatingSystemVersionString)")
                infoRow("Модель", CDDevice.machineName)
                infoRow("hotd0g", Hotd0gEngine.shared.isStarted ? "активен" : "не запущен")
                infoRow("App Group", WorseQueryEngine.shared.isAppGroupAvailable
                        ? "\(WorseQueryEngine.shared.activeGroupIdentifier)"
                        : "недоступна (профиль без App Group)")
                if let handle = WorseQueryEngine.shared.activeHandleValue {
                    infoRow("worse_query extension", "handle #\(handle) · \(WorseQueryEngine.shared.activeTargetPath ?? "—")")
                }

                if !probes.isEmpty {
                    Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
                    ForEach(probes) { probe in
                        HStack(alignment: .top, spacing: 9) {
                            Circle()
                                .fill(probe.ok ? Color.green : Color.red)
                                .frame(width: 9, height: 9)
                                .padding(.top, 4)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 8) {
                                    Text(probe.method.title)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white)
                                    if probe.method != .direct {
                                        Text(String(format: "%.1f мс", probe.milliseconds))
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(probe.ok ? .white.opacity(0.55) : .red.opacity(0.85))
                                    }
                                }
                                Text(probeDetail(probe))
                                    .font(.system(size: 12))
                                    .foregroundStyle(probe.ok ? Color.white.opacity(0.62) : Color.red.opacity(0.9))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private func probeDetail(_ probe: CDAccessProbe) -> String {
        if probe.method == .direct {
            return probe.ok ? "Sandbox: readable" : "Sandbox: unreadable"
        }
        return probe.detail
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .frame(width: 86, alignment: .leading)
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func runProbe() {
        guard !probeRunning else { return }
        probeRunning = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = ExploitAccessProvider.shared.probe()
            DispatchQueue.main.async {
                probes = result
                probeRunning = false
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
    }

    private func settingToggle(_ title: String, detail: String, value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 17, weight: .medium))
                Text(detail).font(.system(size: 12)).foregroundStyle(.white.opacity(0.58))
            }
            .foregroundStyle(.white)
        }
        .tint(.mint)
        .padding(.vertical, 15)
    }
}
