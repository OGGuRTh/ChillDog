import SwiftUI

enum AppTheme {
    static let mint = Color(red: 0.02, green: 0.78, blue: 0.62)
    static let teal = Color(red: 0.00, green: 0.40, blue: 0.45)
    static let deepTeal = Color(red: 0.00, green: 0.27, blue: 0.34)

    static let background = LinearGradient(
        colors: [
            Color(red: 0.00, green: 0.34, blue: 0.37),
            Color(red: 0.00, green: 0.48, blue: 0.46),
            Color(red: 0.00, green: 0.29, blue: 0.39),
            Color(red: 0.00, green: 0.43, blue: 0.43)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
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
                    .stroke(.white.opacity(0.08), lineWidth: 1)
            }
    }
}
