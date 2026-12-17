
import Foundation

enum ComponentDiagnostics {

    struct Result {
        let available: Bool
        let message: String
    }

    static func checkAppContainer() -> Result {
        let manager = FileManager.default

        guard let cacheURL = manager.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first else {
            return Result(
                available: false,
                message: "Container unavailable"
            )
        }

        let testURL = cacheURL.appendingPathComponent(
            "chilldog_check_\(UUID().uuidString).tmp"
        )

        let testData = Data("ChillDog diagnostic".utf8)

        do {
            try testData.write(to: testURL, options: .atomic)

            let readData = try Data(contentsOf: testURL)
            try? manager.removeItem(at: testURL)

            guard readData == testData else {
                return Result(
                    available: false,
                    message: "Read verification failed"
                )
            }

            return Result(
                available: true,
                message: "Read/write verified"
            )
        } catch {
            try? manager.removeItem(at: testURL)

            return Result(
                available: false,
                message: error.localizedDescription
            )
        }
    }
}
