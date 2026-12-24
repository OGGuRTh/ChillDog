import SwiftUI

// Plist browser/editor screen. Ported from Swiss Knife's PlistViewer and
// restyled for ChillDog; reads and writes through Hotd0gEngine so it works
// inside the hotd0g sandbox volume.

struct PlistEditorView: View {
    @StateObject private var pmgr = PlistEditorManager()
    @Environment(\.dismiss) var dismiss

    let path: String

    @State private var showErrorView = false
    @State private var alert: CDAlert?
    @State private var isSharing = false
    @State private var shareURL: URL?

    init(path: String) {
        self.path = path
    }

    var body: some View {
        ZStack {
            BackgroundView()
            List {
                if showErrorView {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                        Text("Не удалось открыть plist. Возможно, это не словарь/массив или файл повреждён.")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .padding(.vertical, 6)
                } else {
                    ForEach($pmgr.plistArray) { $item in
                        PlistItemRow(item: $item, hierarchy: 0)
                            .environmentObject(pmgr)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(pmgr.fileName.isEmpty ? (path as NSString).lastPathComponent : pmgr.fileName)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if !pmgr.isWritable {
                HStack {
                    Spacer()
                    Button {
                        alert = CDAlert(
                            title: "Файл только для чтения",
                            message: "Вы можете просматривать plist, но запись в этот файл сейчас недоступна."
                        )
                    } label: {
                        Image(systemName: "lock")
                            .padding(10)
                    }
                    .foregroundStyle(.mint)
                    .padding(.trailing)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Menu {
                    Button {
                        prepareShare()
                    } label: {
                        Label("Поделиться", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        export(as: .xml)
                    } label: {
                        Label("Экспорт как XML", systemImage: "doc.text")
                    }
                    Button {
                        export(as: .binary)
                    } label: {
                        Label("Экспорт как Binary", systemImage: "doc.zipper")
                    }
                    if pmgr.isWritable {
                        Divider()
                        Button {
                            convert(to: .xml)
                        } label: {
                            Label("Конвертировать в XML", systemImage: "arrow.triangle.2.circlepath")
                        }
                        Button {
                            convert(to: .binary)
                        } label: {
                            Label("Конвертировать в Binary", systemImage: "arrow.triangle.2.circlepath")
                        }
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
            }

            if pmgr.isWritable {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        addKeyPrompt()
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
            }
        }
        .onAppear {
            let ok = pmgr.loadPlistItems(from: path)
            if !ok {
                showErrorView = true
            }
        }
        .sheet(isPresented: $isSharing, onDismiss: {
            shareURL = nil
        }) {
            if let shareURL {
                SystemShareSheet(items: [shareURL])
            }
        }
        .cdAlert($alert)
    }

    // MARK: Helpers

    private func addKeyPrompt() {
        // Simple two-step approach matching the iOS alert API style used by
        // the rest of ChillDog: plain alert with a text field.
        alert = CDAlert(title: "Новый ключ", message: "Введите имя ключа (тип — String, число — вручную через редактирование).")
    }

    private func export(as format: PropertyListSerialization.PropertyListFormat) {
        guard let data = pmgr.exportedData(as: format) else {
            alert = CDAlert(title: "Экспорт не удался", message: "Этот plist не сериализуется.")
            return
        }
        let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        let suffix = format == .xml ? "xml" : "binary"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name)-\(suffix).plist")
        do {
            try data.write(to: url)
            shareURL = url
            isSharing = true
        } catch {
            alert = CDAlert(title: "Экспорт не удался", message: error.localizedDescription)
        }
    }

    private func convert(to format: PropertyListSerialization.PropertyListFormat) {
        if pmgr.setFormat(format) {
            CDHaptics.soft()
            alert = CDAlert(
                title: "Формат обновлён",
                message: format == .xml ? "Файл теперь XML plist." : "Файл теперь binary plist."
            )
        } else {
            alert = CDAlert(title: "Ошибка записи", message: "Не удалось перезаписать plist. Проверьте доступ в Diagnostics.")
        }
    }

    private func prepareShare() {
        let name = (path as NSString).lastPathComponent
        guard let data = pmgr.exportedData(as: .binary) else {
            alert = CDAlert(title: "Экспорт не удался", message: "Этот plist не сериализуется.")
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name.isEmpty ? "export.plist" : name)
        do {
            try data.write(to: url)
            shareURL = url
            isSharing = true
        } catch {
            alert = CDAlert(title: "Экспорт не удался", message: error.localizedDescription)
        }
    }
}
