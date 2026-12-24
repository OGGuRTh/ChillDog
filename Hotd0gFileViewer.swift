import Combine
import Foundation
import SwiftUI
import UIKit

// MARK: - Share sheet

struct SystemShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

// MARK: - Viewer model

final class Hotd0gFileViewModel: ObservableObject {
    enum LoadState {
        case loading
        case text(String, editable: Bool)
        case image(UIImage)
        case plist([PlistItem])
        case binary(size: Int, truncated: Bool, hex: String)
        case failed(String)
    }

    let entry: Hotd0gDirectoryEntry

    @Published var state: LoadState = .loading
    @Published var isExporting = false
    @Published var exportError: String?
    @Published var shareURL: URL?
    @Published var isSharing = false

    /// Text larger than this is shown read-only to keep TextEditor responsive.
    static let editableTextLimit = 2 * 1_048_576
    static let previewLimit = 24 * 1_048_576

    init(entry: Hotd0gDirectoryEntry) {
        self.entry = entry
    }

    var editableText: String? {
        if case .text(let content, let editable) = state, editable { return content }
        return nil
    }

    var isEditable: Bool { editableText != nil }

    func load() {
        state = .loading
        let target = entry
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result<LoadState, Error> {
                let data = try Hotd0gEngine.shared.readFile(at: target.path, maxBytes: Self.previewLimit)
                let truncated = target.size > UInt64(data.count)
                let ext = (target.name as NSString).pathExtension.lowercased()
                let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "heic", "heif", "webp", "bmp", "tiff", "tif", "ico"]
                if !truncated, imageExtensions.contains(ext), let image = UIImage(data: data) {
                    return .image(image)
                }
                if !truncated, ["plist", "mobileconfig", "nsuserdefaults", "prefs"].contains(ext),
                   let parsed = Self.parsePlist(data) {
                    return .plist(parsed)
                }
                if !truncated, !data.contains(0), let text = String(data: data, encoding: .utf8) {
                    return .text(text, editable: data.count <= Self.editableTextLimit)
                }
                return .binary(size: Int(target.size), truncated: truncated, hex: Self.hexDump(Data(data.prefix(512))))
            }
            DispatchQueue.main.async {
                switch result {
                case .success(let newState):
                    self.state = newState
                case .failure(let error):
                    self.state = .failed(error.localizedDescription)
                }
            }
        }
    }

    func prepareShare() {
        guard !isExporting else { return }
        exportError = nil
        isExporting = true
        let target = entry
        DispatchQueue.global(qos: .userInitiated).async {
            let result: Result<URL, Error> = Result { try Hotd0gEngine.shared.exportCopyToTemporary(at: target.path) }
            DispatchQueue.main.async {
                self.isExporting = false
                switch result {
                case .success(let url):
                    self.shareURL = url
                    self.isSharing = true
                case .failure(let error):
                    self.exportError = error.localizedDescription
                }
            }
        }
    }

    func finishSharing() {
        if let url = shareURL {
            // The export created a unique ChillDogShare-* folder in tmp.
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
        shareURL = nil
        isSharing = false
    }

    /// Parses binary/XML plist data into editor items. Returns nil when the
    /// root is not a dictionary or array.
    static func parsePlist(_ data: Data) -> [PlistItem]? {
        var format: PropertyListSerialization.PropertyListFormat = .binary
        guard let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: &format) else {
            return nil
        }
        if let dict = object as? [String: Any] {
            return dict.map { PlistItem(key: $0.key, value: $0.value) }
                .sorted { $0.key < $1.key }
        }
        if let array = object as? [Any] {
            return array.enumerated().map { index, value in
                var item = PlistItem(key: "Item \(index)", value: value)
                item.index = index
                return item
            }
        }
        return nil
    }

    private static func hexDump(_ data: Data) -> String {
        let bytes = [UInt8](data)
        var lines: [String] = []
        var offset = 0
        while offset < bytes.count {
            let end = min(offset + 16, bytes.count)
            let slice = bytes[offset..<end]
            let hex = slice.map { String(format: "%02x", $0) }.joined(separator: " ")
            let ascii = slice.map { byte -> String in
                if byte >= 0x20 && byte < 0x7f, let scalar = Unicode.Scalar(UInt32(byte)) {
                    return String(scalar)
                }
                return "."
            }.joined()
            lines.append(String(format: "%08x  ", UInt32(offset)) + hex.padding(toLength: 47, withPad: " ", startingAt: 0) + "  " + ascii)
            offset = end
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Viewer

struct Hotd0gFileViewer: View {
    @StateObject private var model: Hotd0gFileViewModel
    @State private var showEditor = false

    init(entry: Hotd0gDirectoryEntry) {
        _model = StateObject(wrappedValue: Hotd0gFileViewModel(entry: entry))
    }

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    metadataCard

                    if let exportError = model.exportError {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                            Text(exportError)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.white.opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    content
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle(model.entry.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if model.isEditable {
                    Button {
                        showEditor = true
                    } label: {
                        Label("Редактировать", systemImage: "pencil")
                    }
                }
                Button {
                    model.prepareShare()
                } label: {
                    if model.isExporting {
                        ProgressView().tint(.white)
                    } else {
                        Label("Поделиться", systemImage: "square.and.arrow.up")
                    }
                }
                .disabled(model.isExporting)
            }
        }
        .task {
            model.load()
        }
        .sheet(isPresented: $model.isSharing, onDismiss: {
            model.finishSharing()
        }) {
            if let url = model.shareURL {
                SystemShareSheet(items: [url])
            }
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                Hotd0gTextEditorView(entry: model.entry, initialText: model.editableText ?? "") {
                    model.load()
                }
            }
            .preferredColorScheme(.dark)
        }
    }

    private var metadataCard: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "doc.fill").foregroundStyle(.mint)
                    Text(model.entry.modeString)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.88))
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: Int64(model.entry.size), countStyle: .file))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.70))
                }
                Text(model.entry.path)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.48))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .loading:
            VStack(spacing: 12) {
                ProgressView().tint(.white).scaleEffect(1.1)
                Text("Чтение файла через hotd0g…")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.70))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 70)

        case .text(let text, let editable):
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text(editable ? "ТЕКСТ · UTF-8 · ДОСТУПНО РЕДАКТИРОВАНИЕ" : "ТЕКСТ · UTF-8 · ТОЛЬКО ПРОСМОТР (> 2 МБ)")
                        .font(.system(size: 10.5, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(.white.opacity(0.50))
                    Spacer()
                    if editable {
                        Button {
                            showEditor = true
                        } label: {
                            Label("Изменить", systemImage: "pencil")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.mint)
                        }
                        .buttonStyle(.plain)
                    }
                }

                ScrollView(.horizontal, showsIndicators: true) {
                    Text(text.isEmpty ? " " : text)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.92))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: true)
                        .padding(15)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(.white.opacity(0.08), lineWidth: 1)
                }
            }

        case .image(let image):
            VStack(spacing: 10) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.12), lineWidth: 1)
                    }
                Text("\(Int(image.size.width)) × \(Int(image.size.height)) px")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.54))
            }
            .padding(12)
            .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

        case .plist(let items):
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("PLIST · \(items.count) корневых ключей", systemImage: "list.bullet.rectangle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                }
                NavigationLink {
                    PlistEditorView(path: model.entry.path)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Открыть plist-редактор")
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    }
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 13)
                    .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 13))
                }
                .buttonStyle(.plain)
                if items.isEmpty {
                    Text("Пустой словарь.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial.opacity(0.75), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

        case .binary(let size, let truncated, let hex):
            VStack(alignment: .leading, spacing: 10) {
                Label(truncated ? "Бинарный файл или предпросмотр обрезан" : "Бинарный файл", systemImage: "shippingbox.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.86))
                Text("Размер: \(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)). Полное содержимое можно сохранить кнопкой «Поделиться». Ниже — начало файла в HEX.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white.opacity(0.58))
                    .fixedSize(horizontal: false, vertical: true)
                if !hex.isEmpty {
                    ScrollView(.horizontal, showsIndicators: true) {
                        Text(hex)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.80))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: true, vertical: true)
                            .padding(14)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial.opacity(0.75), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

        case .failed(let message):
            VStack(alignment: .leading, spacing: 12) {
                Label("Не удалось прочитать файл", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.red)
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    model.load()
                } label: {
                    Label("Повторить", systemImage: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial.opacity(0.78), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
}

// MARK: - Text editor

struct Hotd0gTextEditorView: View {
    let entry: Hotd0gDirectoryEntry
    let initialText: String
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var isSaving = false
    @State private var errorMessage: String?
    @FocusState private var editorFocused: Bool

    init(entry: Hotd0gDirectoryEntry, initialText: String, onSaved: @escaping () -> Void) {
        self.entry = entry
        self.initialText = initialText
        self.onSaved = onSaved
        _text = State(initialValue: initialText)
    }

    private var hasChanges: Bool { text != initialText }

    var body: some View {
        ZStack {
            BackgroundView()

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "pencil.line").foregroundStyle(.mint)
                    Text(entry.path)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.58))
                        .lineLimit(2)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 4)

                if let errorMessage {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        Text(errorMessage)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.white.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                TextEditor(text: $text)
                    .focused($editorFocused)
                    .scrollContentBackground(.hidden)
                    .font(.system(size: 13.5, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.94))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(10)
                    .background(.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(.white.opacity(0.10), lineWidth: 1)
                    }
                    .disabled(isSaving)

                HStack {
                    Text("UTF-8 · \(text.utf8.count) байт")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.50))
                    Spacer()
                    if hasChanges {
                        Text("Есть несохранённые изменения")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.yellow.opacity(0.86))
                    }
                }
                .padding(.horizontal, 4)

                Text("Файл записывается напрямую через hotd0g. Для системных файлов сохраняйте копию через «Поделиться» до редактирования: некорректное содержимое может повредить данные приложения или iOS.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.50))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)
        }
        .navigationTitle("Редактор")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if isSaving {
                    ProgressView().tint(.white)
                } else {
                    Button("Сохранить") {
                        save()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .disabled(!hasChanges)
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Готово") { editorFocused = false }
            }
        }
    }

    private func save() {
        guard !isSaving else { return }
        editorFocused = false
        isSaving = true
        errorMessage = nil
        let data = Data(text.utf8)
        let path = entry.path
        DispatchQueue.global(qos: .userInitiated).async {
            let result: Result<Void, Error> = Result { try Hotd0gEngine.shared.writeFile(at: path, data: data) }
            DispatchQueue.main.async {
                isSaving = false
                switch result {
                case .success:
                    onSaved()
                    dismiss()
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
