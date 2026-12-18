
import SwiftUI

struct FootnoteEditorView: View {
    @AppStorage("lockscreenFootnoteCustomText")
    private var footnoteText = ""

    @State private var showResetConfirmation = false
    @State private var showResult = false
    @State private var resultMessage = ""
    @State private var isApplying = false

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

                            HStack {
                                Label(
                                    "Saved locally",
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
                            Text(Date.now.formatted(
                                date: .omitted,
                                time: .shortened
                            ))
                            .font(.system(size: 54, weight: .light))
                            .foregroundStyle(.white)

                            Text(Date.now.formatted(
                                .dateTime.weekday(.wide).month(.wide).day()
                            ))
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
                        applyFootnote()
                    } label: {
                        HStack {
                            if isApplying {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "checkmark")
                            }

                            Text(isApplying ? "Applying..." : "Apply to Lock Screen")
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.teal.opacity(0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .disabled(isApplying || footnoteText.isEmpty)

                    Button {
                        editorFocused = false
                        clearFootnote()
                    } label: {
                        Label("Clear system footnote", systemImage: "trash")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .disabled(isApplying)

                    Button {
                        editorFocused = false
                        showResetConfirmation = true
                    } label: {
                        Label("Reset editor text", systemImage: "arrow.counterclockwise")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)

                    Text(
                        "System changes require write access to SpringBoard preferences. If iOS blocks access, the app will show an error."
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
        .alert("Footnote", isPresented: $showResult) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(resultMessage)
        }
        .alert("Reset editor text?", isPresented: $showResetConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                footnoteText = ""
            }
        } message: {
            Text("This clears the text saved inside ChillDog.")
        }
    }

    private func applyFootnote() {
        isApplying = true
        defer { isApplying = false }

        do {
            try FootnoteSystemAccess.apply(footnoteText)
            resultMessage = "The system preference was written and verified."
        } catch {
            resultMessage = error.localizedDescription
        }

        showResult = true
    }

    private func clearFootnote() {
        do {
            try FootnoteSystemAccess.clear()
            resultMessage = "The system footnote keys were removed."
        } catch {
            resultMessage = error.localizedDescription
        }

        showResult = true
    }
}
