import SwiftUI

struct CreditsView: View {
    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 22) {
                Text("Credits")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .padding(.top, 24)

                GlassPanel {
                    VStack(alignment: .leading, spacing: 18) {
                        CreditLine(name: "Dopamine", detail: "Original concept and visual inspiration")
                        Divider().overlay(.white.opacity(0.12))
                        CreditLine(name: "ElleKit", detail: "Referenced in the original Dopamine project")
                        Divider().overlay(.white.opacity(0.12))
                        CreditLine(name: "OpenAI", detail: "Assistance with this interface prototype")
                    }
                }

                Text("Unofficial visual prototype. Not affiliated with or endorsed by the Dopamine developers.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.62))
                Spacer()
            }
            .padding(.horizontal, 26)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

private struct CreditLine: View {
    let name: String
    let detail: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
            Text(detail).font(.system(size: 13)).foregroundStyle(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7)
    }
}
