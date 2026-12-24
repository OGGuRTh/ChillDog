import SwiftUI

// MARK: - Storage

/// Lock Screen Footnote storage, Erosion-style.
///
/// Primary route: worse_query → SystemGroup ConfigurationProfiles
///   /private/var/containers/Shared/SystemGroup/systemgroup.com.apple.configurationprofiles/
///       Library/ConfigurationProfiles/SharedDeviceConfiguration.plist  (key: LockScreenFootnote)
///
/// Fallback route (older iOS / when worse_query is patched): hotd0g →
/// /private/var/mobile/Library/Preferences/com.apple.springboard.plist
enum CDFootnoteStore {
    static let sharedDevConfigURL = URL(fileURLWithPath: "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.configurationprofiles/Library/ConfigurationProfiles/SharedDeviceConfiguration.plist")

    static var usesWorseQuery: Bool { CDDevice.wqSupported }

    static func read() throws -> String {
        if usesWorseQuery {
            do { return try readSystemConfig() } catch { /* fall through to hotd0g */ }
        }
        return try readSpringBoardPrefs()
    }

    static func write(_ text: String) throws {
        if usesWorseQuery {
            do { try writeSystemConfig(text); return } catch { /* fall through */ }
        }
        try writeSpringBoardPrefs(text)
    }

    private static func withConfigAccess<T>(_ body: (URL) throws -> T) throws -> T {
        let parent = sharedDevConfigURL.deletingLastPathComponent()
        if !FileManager.default.isWritableFile(atPath: parent.path) {
            _ = try WorseQueryEngine.shared.grantAccess(to: parent.path)
        }
        // Ensure the file exists with the footnote key when it is absent.
        if !FileManager.default.fileExists(atPath: sharedDevConfigURL.path) {
            let dict = ["LockScreenFootnote": ""]
            let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
            try data.write(to: sharedDevConfigURL)
        }
        return try body(sharedDevConfigURL)
    }

    private static func readSystemConfig() throws -> String {
        try withConfigAccess { url in
            guard let dict = NSMutableDictionary(contentsOf: url) else { return "" }
            return dict["LockScreenFootnote"] as? String ?? ""
        }
    }

    private static func writeSystemConfig(_ text: String) throws {
        try withConfigAccess { url in
            var dict = [String: Any]()
            if let existing = NSMutableDictionary(contentsOf: url) {
                for (key, value) in existing { dict[key as? String ?? ""] = value }
            }
            dict["LockScreenFootnote"] = text
            let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
            _ = try CDSystemWrite.atomic(data, to: url)
        }
    }

    // hotd0g fallback (SpringBoard preferences)
    private static func readSpringBoardPrefs() throws -> String {
        let plist = "/private/var/mobile/Library/Preferences/com.apple.springboard.plist"
        return try Hotd0gEngine.shared.withAccess(path: plist, requireWritable: false) { accessible in
            guard let dict = NSMutableDictionary(contentsOf: URL(fileURLWithPath: accessible)) else { return "" }
            return dict["SBCustomLockScreenFootnote"] as? String ?? ""
        }
    }

    private static func writeSpringBoardPrefs(_ text: String) throws {
        let plist = "/private/var/mobile/Library/Preferences/com.apple.springboard.plist"
        try Hotd0gEngine.shared.withAccess(path: plist, requireWritable: true) { accessible in
            guard let dict = NSMutableDictionary(contentsOf: URL(fileURLWithPath: accessible)) else {
                throw CDLocalizedError("Не удалось открыть com.apple.springboard.plist")
            }
            dict["SBCustomLockScreenFootnote"] = text
            dict["SBDidSetCustomLockScreenFootnote"] = true
            dict["LockScreenFootnote"] = text
            dict["SBFootnoteText"] = text
            let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
            _ = try CDSystemWrite.atomic(data, to: URL(fileURLWithPath: accessible))
        }
    }
}

// MARK: - Editor

struct FootnoteEditorView: View {
    @AppStorage("lockscreenFootnoteCustomText") private var footnoteText = ""

    @State private var isApplying = false
    @State private var alert: CDAlert?
    @State private var lastAppliedText = ""
    @State private var loadedOnce = false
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
                                .frame(minHeight: 100)
                                .onChange(of: footnoteText) { newValue in
                                    if newValue.count > characterLimit {
                                        footnoteText = String(newValue.prefix(characterLimit))
                                    }
                                }

                            HStack {
                                Label(CDFootnoteStore.usesWorseQuery ? "worse_query · SystemGroup" : "hotd0g · SpringBoard",
                                      systemImage: "externaldrive.fill.badge.checkmark")
                                    .foregroundStyle(.green.opacity(0.9))
                                Spacer()
                                Text("\(footnoteText.count)/\(characterLimit)")
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .font(.system(size: 11.5))
                        }
                    }

                    Text("PREVIEW · LIQUID GLASS")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.55))

                    // Erosion-style preview: solarium wallpaper, glass quick-action
                    // buttons (real Liquid Glass on iOS 26+), footnote + home bar.
                    CDFootnoteLockScreenPreview(footnoteText: footnoteText)

                    Button {
                        editorFocused = false
                        apply()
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

                    Text("Футноут пишется в SharedDeviceConfiguration.plist через worse_query (SystemGroup); на старых/закрытых сборках — в com.apple.springboard.plist через hotd0g.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.5))
                        .fixedSize(horizontal: false, vertical: true)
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
        .onAppear {
            guard !loadedOnce else { return }
            loadedOnce = true
            loadSaved()
        }
        .cdAlert($alert)
    }

    private func loadSaved() {
        do {
            let value = try CDFootnoteStore.read()
            if !value.isEmpty { footnoteText = value }
            lastAppliedText = value
        } catch {
            // First launch: the file may simply not exist yet — ignore quietly.
        }
    }

    private func apply() {
        isApplying = true
        defer { isApplying = false }
        do {
            try CDFootnoteStore.write(footnoteText)
            lastAppliedText = footnoteText
            CDHaptics.soft()
            alert = CDAlert(
                title: "Футноут применён",
                message: "Перезапустите SpringBoard, чтобы увидеть изменение на экране блокировки.",
                confirmLabel: "Respring",
                onConfirm: { RespringController.shared.request() }
            )
        } catch {
            alert = CDAlert(title: "Не удалось применить футноут", message: error.localizedDescription)
        }
    }

    private func clearFootnote() {
        do {
            try CDFootnoteStore.write("")
            footnoteText = ""
            CDHaptics.soft()
            alert = CDAlert(title: "Футноут очищен", message: "Сделайте respring.", confirmLabel: "Respring", onConfirm: { RespringController.shared.request() })
        } catch {
            alert = CDAlert(title: "Не удалось очистить футноут", message: error.localizedDescription)
        }
    }
}

// MARK: - Liquid Glass preview (ported look from Erosion)

struct CDFootnoteLockScreenPreview: View {
    let footnoteText: String

    @State private var torchOn = false
    @State private var cameraTap = false

    var body: some View {
        GeometryReader { _ in
            ZStack {
                wallpaper
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    HStack {
                        quickAction("flashlight.off.fill", accent: torchOn ? .yellow : .white) {
                            torchOn.toggle()
                        }
                        Spacer()
                        quickAction("camera.fill") {
                            cameraTap.toggle()
                        }
                    }
                    .padding(.horizontal, 40)
                    .padding(.top, 56)

                    Spacer()

                    VStack(spacing: 54) {
                        Text(footnoteText.isEmpty ? "Your footnote will appear here" : footnoteText)
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(footnoteText.isEmpty ? 0.45 : 0.96))
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .frame(height: 10, alignment: .center)

                        Capsule()
                            .fill(.white.opacity(0.9))
                            .frame(width: 145, height: 4)
                    }
                    .padding(.bottom, 24)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.30), Color.white.opacity(0.04)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.4), radius: 18, x: 0, y: 12)
        }
        .frame(height: 470)
    }

    private var wallpaper: some View {
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        return Group {
            if major == 27 {
                Image("Solarium").resizable().scaledToFill()
            } else {
                Image("Solarium26").resizable().scaledToFill()
            }
        }
        .brightness(-0.12)
        .clipped()
    }

    private func quickAction(_ symbol: String, accent: Color = .white, action: @escaping () -> Void) -> some View {
        Button(action: {
            CDHaptics.light()
            action()
        }) {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .frame(width: 26, height: 26)
                .padding(16)
                .foregroundStyle(accent)
                .modifier(CDQuickActionBackground())
                .scaleEffect(torchOn && symbol.hasPrefix("flashlight") ? 1.06 : 1.0)
                .animation(.spring(response: 0.32, dampingFraction: 0.6), value: torchOn)
        }
        .buttonStyle(.plain)
        .opacity(cameraTap ? 0.86 : 1.0)
    }
}

struct CDQuickActionBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.clear.interactive(), in: .circle)
        } else {
            content.background(.ultraThinMaterial, in: .circle)
        }
    }
}

extension CDHaptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
