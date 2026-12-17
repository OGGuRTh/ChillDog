
import SwiftUI

struct FootnoteEditorView: View {
    @AppStorage("lockscreenFootnoteCustomText")
    private var footnoteText = ""

    @State private var showResetConfirmation = false
    @FocusState private var editorFocused: Bool

    private let characterLimit = 120

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Lock Screen Footnote")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("CUSTOM TEXT")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.55))

                    GlassPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            ZStack(alignment: .topLeading) {
                                if footnoteText.isEmpty {
                                    Text("Enter your custom text...")
                                        .foregroundStyle(.white.opacity(0.35))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 8)
                                        .allowsHitTesting(false)
                                }

                                TextEditor(text: $footnoteText)
                                    .focused($editorFocused)
                                    .scrollContentBackground(.hidden)
                                    .foregroundStyle(.white)
                                    .font(.system(size: 16))
                                    .frame(minHeight: 115)
                                    .onChange(of: footnoteText) { newValue in
                                        if newValue.count > characterLimit {
                                            footnoteText = String(
                                                newValue.prefix(characterLimit)
                                            )
                                        }
                                    }
                            }

                            HStack {
                                Label(
                                    "Saved on this device",
                                    systemImage: "checkmark.circle.fill"
                                )
                                .foregroundStyle(.green.opacity(0.85))

                                Spacer()

                                Text("\(footnoteText.count)/\(characterLimit)")
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .font(.system(size: 12))
                        }
                    }

                    Text("PREVIEW")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.55))

                    ZStack {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(.ultraThinMaterial)

                        VStack(spacing: 12) {
                            Text("9:41")
                                .font(.system(size: 54, weight: .light))
                                .foregroundStyle(.white)

                            Text("Friday, December 18")
                                .font(.system(size: 16))
                                .foregroundStyle(.white.opacity(0.85))

                            Spacer()

                            Text(
                                footnoteText.isEmpty
                                ? "Your footnote will appear here"
                                : footnoteText
                            )
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(
                                footnoteText.isEmpty ? 0.4 : 0.9
                            ))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 20)
                        }
                        .padding(.vertical, 24)
                    }
                    .frame(height: 230)

                    Button {
                        editorFocused = false
                        showResetConfirmation = true
                    } label: {
                        Label(
                            "Reset text",
                            systemImage: "arrow.counterclockwise"
                        )
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)

                    Text(
                        "Your text is stored locally. This preview does not modify the actual iOS Lock Screen."
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.horizontal, 24)
                .padding(.top, 25)
                .padding(.bottom, 35)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    editorFocused = false
                }
            }
        }
        .alert("Reset footnote?", isPresented: $showResetConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                footnoteText = ""
            }
        } message: {
            Text("Your saved text will be cleared.")
        }
    }
}
