import Foundation

final class Hotd0gEngine {
    static let shared = Hotd0gEngine()

    func run() throws {
        var error: NSError?
        if !ExploitBridge.runHotd0g(with: &error) {
            throw error ?? NSError(domain: "hotd0g", code: -1,
                userInfo: [NSLocalizedDescriptionKey: "hotd0g failed"])
        }
    }
}