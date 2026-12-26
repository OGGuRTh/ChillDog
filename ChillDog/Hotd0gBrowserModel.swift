import Combine
import Foundation

/// Loads and mutates one directory through Hotd0gEngine. All blocking work is
/// dispatched off the main thread; @Published properties are only changed on
/// the main queue.
final class Hotd0gBrowserModel: ObservableObject {
    let path: String
    let title: String

    @Published var entries: [Hotd0gDirectoryEntry] = []
    @Published var isLoading = false
    @Published var busyMessage: String?
    @Published var errorMessage: String?

    init(path: String, title: String) {
        self.path = path
        self.title = title
    }

    var isBusy: Bool { busyMessage != nil }

    func load() {
        guard !isLoading else { return }
        isLoading = true
        let directory = path
        DispatchQueue.global(qos: .userInitiated).async {
            let result: Result<[Hotd0gDirectoryEntry], Error> = Result { try Hotd0gEngine.shared.listDirectory(directory) }
            DispatchQueue.main.async {
                self.isLoading = false
                switch result {
                case .success(let items):
                    self.entries = items
                    self.errorMessage = nil
                case .failure(let error):
                    self.entries = []
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }

    func clearError() {
        errorMessage = nil
    }

    func createFolder(named name: String) {
        let directory = path
        runOperation("Создание папки…") {
            let target = (directory as NSString).appendingPathComponent(name.trimmingCharacters(in: .whitespacesAndNewlines))
            try Hotd0gEngine.shared.createDirectory(at: target)
        }
    }

    func rename(_ entry: Hotd0gDirectoryEntry, to newName: String) {
        runOperation("Переименование…") {
            _ = try Hotd0gEngine.shared.renameItem(at: entry.path, to: newName)
        }
    }

    func delete(_ entry: Hotd0gDirectoryEntry) {
        runOperation("Удаление…") {
            try Hotd0gEngine.shared.deleteItem(at: entry.path)
        }
    }

    func importItems(from urls: [URL]) {
        guard !urls.isEmpty else { return }
        let directory = path
        runOperation("Импорт файлов…") {
            for url in urls {
                _ = try Hotd0gEngine.shared.importItem(from: url, toDirectory: directory)
            }
        }
    }

    private func runOperation(_ message: String, _ work: @escaping () throws -> Void) {
        guard busyMessage == nil else { return }
        busyMessage = message
        errorMessage = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let result: Result<Void, Error> = Result { try work() }
            DispatchQueue.main.async {
                self.busyMessage = nil
                switch result {
                case .success:
                    self.load()
                case .failure(let error):
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }
}
