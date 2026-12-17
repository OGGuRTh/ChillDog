
import SwiftUI

struct HotdogView: View {
    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("hotd0g")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    GlassPanel {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("hotd0g")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)

                            Text("Native component integration")
                                .font(.system(size: 13))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 25)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}
