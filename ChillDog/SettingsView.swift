import SwiftUI
import UIKit

struct SettingsView: View {
    @AppStorage("showBuildLabel") private var showBuildLabel = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("compactRows") private var compactRows = false
    @State private var showResetAlert = false

    var body: some View {
        ZStack {
            BackgroundView()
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
                Spacer()
            }
            .padding(.horizontal, 26)
        }
        .navigationBarTitleDisplayMode(.inline)
        .alert("Reset preferences?", isPresented: $showResetAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                showBuildLabel = true
                hapticsEnabled = true
                compactRows = false
            }
        } message: { Text("All ChillDog settings will return to their defaults.") }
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
