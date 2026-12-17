import SwiftUI

struct CreditsView: View {
    var body: some View {
        ZStack {
            BackgroundView()
            VStack(alignment: .leading, spacing: 22) {
                Text("Credits")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .padding(.top, 22)
                GlassPanel {
                    VStack(alignment: .leading, spacing: 18) {
                        credit("ChillDog", "Independent iOS interface and utility prototype")
                        Divider().overlay(.white.opacity(0.12))
                        credit("SwiftUI", "Apple framework used to build the interface")
                        Divider().overlay(.white.opacity(0.12))
                        credit("Design", "Glass-style interface inspired by the supplied reference")
                    }
                }
                Text("ChillDog is not a jailbreak and does not claim to modify protected iOS components.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.62))
                Spacer()
            }
            .padding(.horizontal, 26)
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func credit(_ name: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
            Text(detail).font(.system(size: 13)).foregroundStyle(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7)
    }
}
