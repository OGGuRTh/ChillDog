import SwiftUI

struct TweaksView: View {
    @State private var showFootnoteEditor = false

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Tweaks")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Lock Screen")
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        GlassPanel {
                            Button {
                                showFootnoteEditor = true
                            } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: "textformat")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(.mint)
                                        .frame(width: 26)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Lock Screen Footnote")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(.white)
                                        Text("Текст и предпросмотр · запись в SpringBoard preferences")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.white.opacity(0.58))
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.45))
                                }
                                .padding(17)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    GlassPanel {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(.mint)
                            Text("Эксплойты запускаются в разделе Exploits. Файловый менеджер использует доступ, который выдаёт hotd0g.")
                                .font(.system(size: 13))
                                .foregroundStyle(.white.opacity(0.68))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(17)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 25)
                .padding(.bottom, 35)
            }
        }
        .navigationTitle("Tweaks")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showFootnoteEditor) {
            FootnoteEditorView()
        }
    }
}
