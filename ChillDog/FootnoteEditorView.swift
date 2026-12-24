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

                    LiquidGlassCard(cornerRadius: 24) {
                        VStack(alignment: .leading, spacing: 12) {
                            TextEditor(text: $footnoteText)
                                .focused($editorFocused)
                                .scrollContentBackground(.hidden)
                                .foregroundStyle(.white)
                                .font(.system(size: 16))
                                .frame(minHeight: 115)
                                .onChange(of: footnoteText) { newValue in
                                    if newValue.count > characterLimit {
                                        footnoteText = String(newValue.prefix(characterLimit))
                                    }
                                }

                            HStack {
                                Label("Saved locally", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(.green.opacity(0.85))

                                Spacer()

                                Text("\(footnoteText.count)/\(characterLimit)")
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .font(.system(size: 12))
                        }
                    }

                    Text("PREVIEW · LIQUID GLASS")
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
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "checkmark")
                            }
                            Text(isApplying ? "Applying…" : "Apply to Lock Screen")
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.teal, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                            .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                Button("Done") { editorFocused = false }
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

// MARK: - Lock Screen Preview (Liquid Glass)

struct LockScreenPreview: View {
    let footnoteText: String

    @State private var torchOn = false
    @State private var cameraPulse = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                wallpaper

                VStack(spacing: 0) {
                    statusRow
                        .padding(.horizontal, 24)
                        .padding(.top, 20)

                    Spacer(minLength: 8)

                    clock
                        .padding(.bottom, 6)

                    Spacer(minLength: 8)

                    footnotePanel
                        .padding(.horizontal, 34)

                    buttonsRow
                        .padding(.top, 20)
                        .padding(.horizontal, 34)

                    Capsule()
                        .fill(.white.opacity(0.9))
                        .frame(width: 112, height: 4)
                        .padding(.top, 14)
                        .padding(.bottom, 12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.30), Color.white.opacity(0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.4), radius: 18, x: 0, y: 12)
        }
        .frame(height: 480)
    }

    // MARK: Wallpaper

    private var wallpaper: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.13, blue: 0.32),
                    Color(red: 0.02, green: 0.05, blue: 0.16),
                    Color.black
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Soft aurora glow behind the clock.
            Circle()
                .fill(Color(red: 0.55, green: 0.75, blue: 0.95).opacity(0.28))
                .frame(width: 250, height: 250)
                .blur(radius: 70)
                .offset(x: 0, y: -60)

            Circle()
                .fill(Color(red: 0.35, green: 0.62, blue: 0.78).opacity(0.22))
                .frame(width: 200, height: 200)
                .blur(radius: 60)
                .offset(x: 150, y: 40)

            // Horizon glow at the bottom.
            Ellipse()
                .fill(Color(red: 0.30, green: 0.55, blue: 0.72).opacity(0.30))
                .frame(width: 560, height: 260)
                .blur(radius: 46)
                .offset(y: 200)
        }
    }

    private var statusRow: some View {
        HStack {
            Text("9:41")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.96))

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "wifi")
                Image(systemName: "cellularbars")
                Image(systemName: "battery.100")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white.opacity(0.96))
        }
        .foregroundStyle(.white)
    }

    private var clock: some View {
        VStack(spacing: 6) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.88))

            Text(Date.now.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 76, weight: .ultraLight, design: .rounded))
                .tracking(-4)
                .foregroundStyle(.white)
        }
    }

    // MARK: Footnote panel

    private var footnotePanel: some View {
        Text(footnoteText.isEmpty ? "Your footnote will appear here" : footnoteText)
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(footnoteText.isEmpty ? 0.5 : 0.96))
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .liquidGlass(cornerRadius: 20)
    }

    // MARK: Buttons

    private var buttonsRow: some View {
        HStack {
            previewButton(
                icon: torchOn ? "flashlight.fill" : "flashlight.off.fill",
                label: "Flashlight",
                accent: torchOn ? .yellow : nil
            ) {
                torchOn.toggle()
            }

            Spacer()

            previewButton(
                icon: "camera.fill",
                label: "Camera",
                accent: nil,
                pulse: true
            ) {
                cameraPulse.toggle()
            }
        }
    }

    private func previewButton(
        icon: String,
        label: String,
        accent: Color? = nil,
        pulse: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        }) {
            VStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.30), Color.white.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .blendMode(.plusLighter)

                    Image(systemName: icon)
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(accent ?? .white)
                }
                .frame(width: 54, height: 54)
                .overlay {
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.55), Color.white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: .black.opacity(0.3), radius: 10, y: 6)

                Text(label)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .scaleEffect(effectiveScale(pulse: pulse))
            .animation(.spring(response: 0.32, dampingFraction: 0.6), value: pulse ? cameraPulse : torchOn)
        }
        .buttonStyle(.plain)
    }

    private func effectiveScale(pulse: Bool) -> CGFloat {
        if pulse { return cameraPulse ? 0.94 : 1.0 }
        return torchOn ? 1.05 : 1.0
    }
}
