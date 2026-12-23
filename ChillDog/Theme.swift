import SwiftUI

enum AppTheme {
    static let background = LinearGradient(
        colors: [
            Color.black.opacity(0.24),
            Color(red: 0.00, green: 0.29, blue: 0.32).opacity(0.62),
            Color.black.opacity(0.38)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
}

struct GlassPanel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial.opacity(0.72), in: RoundedRectangle(cornerRadius: 25, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 25, style: .continuous)
                    .stroke(.white.opacity(0.10), lineWidth: 1)
            }
    }
}

struct BackgroundView: View {
    var body: some View {
        GeometryReader { proxy in
            Image("ChillDogBackground")
                .resizable()
                .scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                .overlay(AppTheme.background)
                .ignoresSafeArea()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
