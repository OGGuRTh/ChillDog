import SwiftUI

struct HomeView: View {
    @State private var showSettings = false
    @State private var showCredits = false
    @State private var activeAlert: HomeAlert?

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ambientGlow

                VStack(spacing: 0) {
                    header
                        .padding(.top, 30)

                    Spacer(minLength: 42)

                    GlassPanel {
                        VStack(spacing: 0) {
                            MenuRow(icon: "gearshape", title: "Settings", accessory: .chevron) {
                                showSettings = true
                            }
                            rowDivider
                            MenuRow(icon: "arrow.clockwise", title: "Restart SpringBoard") {
                                activeAlert = .unavailable("Restart SpringBoard requires jailbreak privileges. This interface-only build cannot restart system processes.")
                            }
                            rowDivider
                            MenuRow(icon: "clock.arrow.circlepath", title: "Reboot Userspace") {
                                activeAlert = .unavailable("Userspace reboot requires jailbreak privileges. This interface-only build cannot reboot iOS.")
                            }
                            rowDivider
                            MenuRow(icon: "info.circle", title: "Credits", accessory: .chevron) {
                                showCredits = true
                            }
                        }
                    }
                    .padding(.horizontal, 28)

                    Spacer(minLength: 58)

                    statusPill
                        .padding(.horizontal, 28)
                        .padding(.bottom, 28)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showSettings) {
                SettingsView()
            }
            .navigationDestination(isPresented: $showCredits) {
                CreditsView()
            }
            .alert(item: $activeAlert) { item in
                switch item {
                case .unavailable(let message):
                    return Alert(title: Text("Unavailable"), message: Text(message), dismissButton: .default(Text("OK")))
                }
            }
        }
        .tint(.white)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Dopamine")
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .tracking(-2.2)
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text("iOS 27.0.1")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))

            Text("A Dopamine-inspired interface")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(.white.opacity(0.58))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 42)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(.white.opacity(0.13))
            .frame(height: 1)
            .padding(.leading, 38)
    }

    private var statusPill: some View {
        HStack(spacing: 13) {
            Image(systemName: "lock.open")
                .font(.system(size: 27, weight: .regular))
            Text("Not Jailbroken")
                .font(.system(size: 19, weight: .medium))
        }
        .foregroundStyle(.white.opacity(0.72))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 25)
        .background(.ultraThinMaterial.opacity(0.65), in: RoundedRectangle(cornerRadius: 23, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 23, style: .continuous)
                .stroke(.white.opacity(0.06), lineWidth: 1)
        }
    }

    private var ambientGlow: some View {
        GeometryReader { proxy in
            ZStack {
                Circle()
                    .fill(AppTheme.mint.opacity(0.24))
                    .frame(width: 260, height: 260)
                    .blur(radius: 90)
                    .position(x: proxy.size.width * 0.12, y: proxy.size.height * 0.53)
                Circle()
                    .fill(Color.cyan.opacity(0.18))
                    .frame(width: 300, height: 300)
                    .blur(radius: 100)
                    .position(x: proxy.size.width * 0.9, y: proxy.size.height * 0.88)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private enum HomeAlert: Identifiable {
    case unavailable(String)
    var id: String {
        switch self {
        case .unavailable(let message): return message
        }
    }
}

struct MenuRow: View {
    enum Accessory { case none, chevron }

    let icon: String
    let title: String
    var accessory: Accessory = .none
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 19) {
                Image(systemName: icon)
                    .font(.system(size: 25, weight: .regular))
                    .frame(width: 34)
                Text(title)
                    .font(.system(size: 18, weight: .regular))
                Spacer()
                if accessory == .chevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 19, weight: .regular))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .foregroundStyle(.white.opacity(0.94))
            .contentShape(Rectangle())
            .padding(.vertical, 22)
        }
        .buttonStyle(.plain)
    }
}
