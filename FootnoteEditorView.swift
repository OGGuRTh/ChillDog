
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

                    LockScreenPreview(footnoteText: footnoteText)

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

// MARK: - Lock Screen Preview

struct LockScreenPreview: View {
    let footnoteText: String

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.12, green: 0.19, blue: 0.34),
                        Color(red: 0.27, green: 0.36, blue: 0.49),
                        Color(red: 0.08, green: 0.12, blue: 0.22)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Circle()
                    .fill(.white.opacity(0.10))
                    .frame(width: 210, height: 210)
                    .blur(radius: 35)
                    .offset(x: 85, y: -75)

                VStack(spacing: 0) {
                    HStack {
                        Text("9:41")
                            .font(.system(size: 12, weight: .semibold))

                        Spacer()

                        Image(systemName: "wifi")
                        Image(systemName: "battery.100")
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.top, 16)

                    Spacer()

                    Text(Date.now.formatted(
                        .dateTime.weekday(.wide).month(.wide).day()
                    ))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))

                    Text(Date.now.formatted(
                        date: .omitted,
                        time: .shortened
                    ))
                    .font(.system(size: 66, weight: .light))
                    .tracking(-3)
                    .foregroundStyle(.white)

                    Spacer()

                    Text(
                        footnoteText.isEmpty
                        ? "Your footnote will appear here"
                        : footnoteText
                    )
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(
                        footnoteText.isEmpty ? 0.45 : 0.95
                    ))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 13)

                    HStack {
                        lockButton("flashlight.off.fill")
                        Spacer()
                        lockButton("camera.fill")
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 15)

                    Capsule()
                        .fill(.white)
                        .frame(width: 105, height: 4)
                        .padding(.bottom, 9)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 25))
            .overlay {
                RoundedRectangle(cornerRadius: 25)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            }
        }
        .frame(height: 440)
    }

    private func lockButton(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(.ultraThinMaterial, in: Circle())
    }
}
