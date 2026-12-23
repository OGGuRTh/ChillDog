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

// MARK: - Liquid Glass (iOS 26 style)

/// Applies the iOS 26 "Liquid Glass" look: a thin translucent material base,
/// a bright top-edge specular highlight and a hairline glass border.
struct LiquidGlassBackground: ViewModifier {
    var cornerRadius: CGFloat = 28

    func body(content: Content) -> some View {
        content
            .background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.34), Color.white.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .blendMode(.plusLighter)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.55), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.28), radius: 16, x: 0, y: 10)
    }
}

extension View {
    /// iOS 26-style liquid glass background.
    func liquidGlass(cornerRadius: CGFloat = 28) -> some View {
        modifier(LiquidGlassBackground(cornerRadius: cornerRadius))
    }
}

/// Container that applies liquid glass chrome with a convenient padding.
struct LiquidGlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 28
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .liquidGlass(cornerRadius: cornerRadius)
    }
}
