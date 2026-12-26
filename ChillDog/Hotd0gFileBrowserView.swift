import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct Hotd0gFileBrowserView: View {
    @StateObject private var model: Hotd0gBrowserModel
    @State private var searchText = ""
    @State private var showNewFolder = false
    @State private var newFolderName = ""
    @State private var renameTarget: Hotd0gDirectoryEntry?
    @State private var renameText = ""
    @State private var showRename = false
    @State private var deleteTarget: Hotd0gDirectoryEntry?
    @State private var showDelete = false
    @State private var showImporter = false

    init(path: String, title: String) {
        _model = StateObject(wrappedValue: Hotd0gBrowserModel(path: path, title: title))
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    private var filteredEntries: [Hotd0gDirectoryEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return model.entries }
        return model.entries.filter { entry in
            entry.name.localizedCaseInsensitiveContains(query)
                || entry.displayName.localizedCaseInsensitiveContains(query)
                || entry.linkTarget.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ZStack {
            BackgroundView()

            VStack(spacing: 0) {
                header

                if let error = model.errorMessage {
                    errorBanner(error)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }

                if let busy = model.busyMessage {
                    HStack(spacing: 9) {
                        ProgressView().tint(.white)
                        Text(busy).font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(.black.opacity(0.38), in: Capsule())
                    .padding(.bottom, 8)
                }

                content
            }
        }
        .navigationTitle(model.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    model.load()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(model.isLoading || model.isBusy)

                Menu {
                    Button {
                        newFolderName = ""
                        showNewFolder = true
                    } label: {
                        Label("Новая папка", systemImage: "folder.badge.plus")
                    }
                    Button {
                        showImporter = true
                    } label: {
                        Label("Импортировать файлы…", systemImage: "square.and.arrow.down")
                    }
                    Divider()
                    Button {
                        UIPasteboard.general.string = model.path
                    } label: {
                        Label("Скопировать путь", systemImage: "doc.on.doc")
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
                .disabled(model.isBusy)
            }
        }
        .alert("Новая папка", isPresented: $showNewFolder) {
            TextField("Имя папки", text: $newFolderName)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Отмена", role: .cancel) { newFolderName = "" }
            Button("Создать") {
                let name = newFolderName
                newFolderName = ""
                model.createFolder(named: name)
            }
        } message: {
            Text("Папка будет создана в \(model.path)")
        }
        .alert("Переименовать", isPresented: $showRename) {
            TextField("Новое имя", text: $renameText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Отмена", role: .cancel) { renameTarget = nil }
            Button("Переименовать") {
                if let target = renameTarget {
                    let name = renameText
                    renameTarget = nil
                    model.rename(target, to: name)
                }
            }
        } message: {
            Text(renameTarget.map { "Текущее имя: \($0.name)" } ?? "")
        }
        .alert("Удалить элемент?", isPresented: $showDelete) {
            Button("Отмена", role: .cancel) { deleteTarget = nil }
            Button("Удалить", role: .destructive) {
                if let target = deleteTarget {
                    deleteTarget = nil
                    model.delete(target)
                }
            }
        } message: {
            if let target = deleteTarget {
                Text("«\(target.displayName)» будет удалён без возможности восстановления.\(target.isDirectory ? " Вместе со всем содержимым папки." : "")")
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                model.importItems(from: urls)
            case .failure(let error):
                model.errorMessage = "Импорт не выбран: \(error.localizedDescription)"
            }
        }
        .onAppear {
            // Refresh on every appearance so renames, imports and edits made
            // in child screens are reflected when navigating back.
            model.load()
        }
    }

    // MARK: Header & banners

    private var header: some View {
        VStack(spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "externaldrive.fill.badge.person.crop")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.mint)
                Text(model.path)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
                if model.isLoading {
                    ProgressView().scaleEffect(0.72).tint(.white)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.50))
                TextField("Фильтр: имя, bundle ID или ссылка", text: $searchText)
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.50))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 11)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundStyle(.red)
                .padding(.top, 1)
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(.white.opacity(0.90))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button {
                model.clearError()
            } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white.opacity(0.65))
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(Color.red.opacity(0.20), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.red.opacity(0.35), lineWidth: 1)
        }
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        if model.isLoading && model.entries.isEmpty {
            VStack(spacing: 13) {
                ProgressView().tint(.white).scaleEffect(1.1)
                Text("Получение доступа через hotd0g…")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                Text("Первый запрос к каталогу может занять несколько секунд.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.46))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 30)
        } else if model.entries.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: model.errorMessage == nil ? "folder" : "lock.trianglebadge.exclamationmark")
                    .font(.system(size: 38, weight: .light))
                    .foregroundStyle(.white.opacity(0.44))
                Text(model.errorMessage == nil ? "Папка пуста" : "Каталог не открыт")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.82))
                if model.errorMessage != nil {
                    Button {
                        model.load()
                    } label: {
                        Label("Повторить", systemImage: "arrow.clockwise")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 30)
        } else if filteredEntries.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(.white.opacity(0.44))
                Text("Ничего не найдено")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.80))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    HStack {
                        Text("\(filteredEntries.count) из \(model.entries.count)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.45))
                        Spacer()
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 2)

                    ForEach(filteredEntries) { entry in
                        entryRow(entry)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)
                .padding(.bottom, 36)
            }
        }
    }

    private func entryRow(_ entry: Hotd0gDirectoryEntry) -> some View {
        HStack(spacing: 4) {
            if entry.canOpenAsDirectory {
                NavigationLink {
                    Hotd0gFileBrowserView(path: entry.path, title: entry.displayName)
                } label: {
                    rowCore(entry)
                }
                .buttonStyle(.plain)
            } else if entry.isSymbolicLink {
                rowCore(entry)
            } else {
                NavigationLink {
                    Hotd0gFileViewer(entry: entry)
                } label: {
                    rowCore(entry)
                }
                .buttonStyle(.plain)
            }

            Menu {
                Button {
                    renameTarget = entry
                    renameText = entry.name
                    showRename = true
                } label: {
                    Label("Переименовать", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    deleteTarget = entry
                    showDelete = true
                } label: {
                    Label("Удалить", systemImage: "trash")
                }
                Divider()
                Button {
                    UIPasteboard.general.string = entry.path
                } label: {
                    Label("Скопировать путь", systemImage: "doc.on.doc")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.62))
                    .frame(width: 35, height: 48)
                    .contentShape(Rectangle())
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 4)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial.opacity(0.78), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(.white.opacity(entry.isSymbolicLink ? 0.06 : 0.11), lineWidth: 1)
        }
        .opacity(entry.isSymbolicLink ? 0.72 : 1.0)
    }

    private func rowCore(_ entry: Hotd0gDirectoryEntry) -> some View {
        HStack(spacing: 12) {
            let style = iconStyle(for: entry)
            Image(systemName: style.symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(style.color)
                .frame(width: 40, height: 40)
                .background(style.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(subtitle(for: entry))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.52))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: 2)

            if entry.canOpenAsDirectory {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.32))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func subtitle(for entry: Hotd0gDirectoryEntry) -> String {
        if entry.isSymbolicLink {
            let kind = entry.linkIsDirectory ? "папка" : "файл"
            return "Ссылка → \(entry.linkTarget.isEmpty ? "?" : entry.linkTarget) (\(kind))"
        }
        if entry.isDirectory {
            if entry.bundleIdentifier != nil { return entry.name }
            return entry.writable ? "Папка · чтение и запись" : "Папка · только чтение"
        }
        let size = ByteCountFormatter.string(fromByteCount: Int64(entry.size), countStyle: .file)
        var parts = [size]
        if let modified = entry.modified {
            parts.append(Self.dateFormatter.string(from: modified))
        }
        if !entry.writable { parts.append("только чтение") }
        return parts.joined(separator: " · ")
    }

    private func iconStyle(for entry: Hotd0gDirectoryEntry) -> (symbol: String, color: Color) {
        if entry.isSymbolicLink {
            return ("link", .gray)
        }
        if entry.isDirectory {
            if entry.bundleIdentifier != nil {
                let lower = entry.bundleIdentifier?.lowercased() ?? ""
                if lower.contains("photos") || lower.contains("camera") || lower.contains("mediaremote") { return ("photo.on.rectangle", .pink) }
                if lower.contains("mobilemail") || lower.contains("mobilesms") || lower.contains("mobilesafari") { return ("app.fill", .cyan) }
            }
            return ("folder.fill", .yellow)
        }
        let ext = (entry.name as NSString).pathExtension.lowercased()
        switch ext {
        case "png", "jpg", "jpeg", "gif", "heic", "heif", "webp", "bmp", "tiff":
            return ("photo.fill", .pink)
        case "mov", "mp4", "m4v", "mkv", "avi", "webm":
            return ("film.fill", .purple)
        case "mp3", "m4a", "wav", "aac", "flac", "ogg", "caf":
            return ("music.note", .orange)
        case "plist", "xml", "json", "strings":
            return ("doc.text.fill", .teal)
        case "zip", "gz", "tar", "7z", "rar", "deb", "ipa", "xz", "bz2", "lz4":
            return ("shippingbox.fill", .brown)
        case "db", "sqlite", "sqlite3", "wal", "shm":
            return ("cylinder.split.1x2.fill", .indigo)
        case "dylib", "so", "bin":
            return ("gearshape.fill", .gray)
        case "swift", "m", "h", "c", "cpp", "py", "js", "ts", "html", "css", "sh":
            return ("chevron.left.forwardslash.chevron.right", .mint)
        default:
            return ("doc.fill", .white.opacity(0.72))
        }
    }
}
