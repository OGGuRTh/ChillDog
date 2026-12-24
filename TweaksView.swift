import SwiftUI

struct TweaksView: View {
    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Tweaks")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("движки на MobileGestalt и SpringBoard")
                        .font(.system(size: 13, weight: .semibold))
                        .tracking(1.0)
                        .foregroundStyle(.white.opacity(0.55))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("MOBILEGESTALT · ЧЕРЕЗ WORSE_QUERY")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.3)
                            .foregroundStyle(.white.opacity(0.5))

                        GlassPanel {
                            VStack(spacing: 0) {
                                tweakRow(
                                    icon: "dynamic.island",
                                    tint: .teal,
                                    title: "MobileGestalt",
                                    subtitle: "Dynamic Island, AOD, Charging limit, Apple Intelligence, iPadOS UI и ещё ~20 твиков",
                                    glyph: "chevron.right",
                                    destination: GestaltView()
                                )
                                separator
                                tweakRow(
                                    icon: "gearshape.2.fill",
                                    tint: .mint,
                                    title: "Preferences",
                                    subtitle: "SpringBoard: status bar, lock screen, liquid glass, time format, auto-lock",
                                    glyph: "chevron.right",
                                    destination: PrefsView()
                                )
                            }
                        }
                        .disabled(!CDDevice.wqSupported && !CDDevice.librarySupported)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("LOCK SCREEN")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.3)
                            .foregroundStyle(.white.opacity(0.5))

                        GlassPanel {
                            tweakRow(
                                icon: "textformat",
                                tint: .pink,
                                title: "Lock Screen Footnote",
                                subtitle: "Liquid Glass футноут · preview как у Erosion",
                                glyph: "chevron.right",
                                destination: FootnoteEditorView()
                            )
                        }
                    }

                    GlassPanel {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(.mint)
                            Text("Твики пишутся в системные файлы: MobileGestalt и .GlobalPreferences — через worse_query/hotd0g. Перед первым Apply делается резервная копия. Respring доступен из главного меню и после каждого Apply.")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.white.opacity(0.7))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(16)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 25)
                .padding(.bottom, 38)
            }
        }
        .navigationTitle("Tweaks")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var separator: some View {
        Rectangle().fill(.white.opacity(0.12)).frame(height: 1).padding(.leading, 44)
    }

    private func tweakRow<Destination: View>(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String,
        glyph: String,
        destination: Destination
    ) -> some View {
        NavigationLink {
            destination
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 42, height: 42)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.58))
                        .multilineTextAlignment(.leading)
                }

                Spacer()
                Image(systemName: glyph)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
