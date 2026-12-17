import SwiftUI

struct SettingsView: View {
    @AppStorage("showBuildLabel") private var showBuildLabel = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 24) {
                Text("Settings")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .padding(.top, 24)

                GlassPanel {
                    VStack(spacing: 0) {
                        ToggleRow(title: "Show build label", subtitle: "Display the iOS version on the home screen", isOn: $showBuildLabel)
                        Divider().overlay(.white.opacity(0.12))
                        ToggleRow(title: "Haptic feedback", subtitle: "Interface feedback where supported", isOn: $hapticsEnabled)
                    }
                }

                Text("This is an interface-only app. These preferences affect only this app and do not modify iOS or SpringBoard.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.horizontal, 4)

                Spacer()
            }
            .padding(.horizontal, 26)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

private struct ToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 17, weight: .medium))
                Text(subtitle).font(.system(size: 12)).foregroundStyle(.white.opacity(0.58))
            }
            .foregroundStyle(.white)
        }
        .tint(AppTheme.mint)
        .padding(.vertical, 17)
    }
}
