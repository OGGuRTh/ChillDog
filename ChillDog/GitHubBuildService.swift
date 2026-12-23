import Foundation
import Security

enum GitHubTokenStore {
    private static let service = "com.chilldog.github"
    private static let account = "actions-token"

    static func save(_ token: String) throws {
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw GitHubBuildError.message("Не удалось сохранить токен в Keychain (\(status)).")
        }
    }

    static func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

enum GitHubBuildError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        if case .message(let value) = self { return value }
        return "Неизвестная ошибка GitHub."
    }
}

final class GitHubBuildService {
    private let owner = "OGGuRTh"
    private let repository = "ChillDog"
    private let workflow = "build.yml"
    private let branch = "main"

    private struct RunsResponse: Decodable { let workflow_runs: [WorkflowRun] }
    private struct WorkflowRun: Decodable {
        let id: Int
        let status: String
        let conclusion: String?
        let html_url: String?
        let artifacts_url: String
    }
    private struct ArtifactsResponse: Decodable { let artifacts: [Artifact] }
    private struct Artifact: Decodable {
        let name: String
        let archive_download_url: String
        let expired: Bool
    }

    func build(token: String, progress: @escaping (String) -> Void) async throws -> URL {
        let previousRunID = try await latestRunID(token: token)
        progress("Запускаю GitHub Actions…")
        try await request(
            path: "/repos/\(owner)/\(repository)/actions/workflows/\(workflow)/dispatches",
            token: token,
            method: "POST",
            body: ["ref": branch]
        )

        progress("Ожидаю запуск сборки…")
        let run = try await waitForRun(token: token, previousRunID: previousRunID, progress: progress)

        progress("Сборка выполняется…")
        let completed = try await waitForCompletion(token: token, runID: run.id, progress: progress)
        guard completed.conclusion == "success" else {
            throw GitHubBuildError.message("GitHub Actions завершился: \(completed.conclusion ?? "unknown"). Откройте лог сборки в GitHub.")
        }

        progress("Получаю IPA-артефакт…")
        let artifacts: ArtifactsResponse = try await getJSON(url: completed.artifacts_url, token: token)
        guard let artifact = artifacts.artifacts.first(where: { $0.name == "ChillDog-unsigned-ipa" && !$0.expired }) else {
            throw GitHubBuildError.message("Сборка прошла, но IPA-артефакт не найден.")
        }

        let (data, _) = try await authorizedData(url: artifact.archive_download_url, token: token)
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChillDog-build-\(Int(Date().timeIntervalSince1970)).zip")
        try data.write(to: destination, options: .atomic)
        progress("Готово. ZIP с IPA сохранён.")
        return destination
    }

    private func latestRunID(token: String) async throws -> Int? {
        let response: RunsResponse = try await getJSON(
            url: "https://api.github.com/repos/\(owner)/\(repository)/actions/runs?branch=\(branch)&event=workflow_dispatch&per_page=1",
            token: token
        )
        return response.workflow_runs.first?.id
    }

    private func waitForRun(token: String, previousRunID: Int?, progress: @escaping (String) -> Void) async throws -> WorkflowRun {
        for attempt in 0..<40 {
            try Task.checkCancellation()
            let response: RunsResponse = try await getJSON(
                url: "https://api.github.com/repos/\(owner)/\(repository)/actions/runs?branch=\(branch)&event=workflow_dispatch&per_page=1",
                token: token
            )
            if let run = response.workflow_runs.first, run.id != previousRunID {
                return run
            }
            progress("Ожидаю регистрацию задачи… (\(attempt + 1)/40)")
            try await Task.sleep(nanoseconds: 3_000_000_000)
        }
        throw GitHubBuildError.message("GitHub не зарегистрировал запуск. Проверьте права токена.")
    }

    private func waitForCompletion(token: String, runID: Int, progress: @escaping (String) -> Void) async throws -> WorkflowRun {
        for attempt in 0..<100 {
            try Task.checkCancellation()
            let run: WorkflowRun = try await getJSON(
                url: "https://api.github.com/repos/\(owner)/\(repository)/actions/runs/\(runID)",
                token: token
            )
            if run.status == "completed" { return run }
            progress("Сборка в процессе… \(attempt + 1)/100")
            try await Task.sleep(nanoseconds: 6_000_000_000)
        }
        throw GitHubBuildError.message("Сборка выполняется слишком долго. Проверьте GitHub Actions.")
    }

    private func getJSON<T: Decodable>(url: String, token: String) async throws -> T {
        let (data, _) = try await authorizedData(url: url, token: token)
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw GitHubBuildError.message("Не удалось прочитать ответ GitHub: \(error.localizedDescription)") }
    }

    private func request(path: String, token: String, method: String, body: [String: String]) async throws {
        guard let url = URL(string: "https://api.github.com\(path)") else {
            throw GitHubBuildError.message("Некорректный адрес GitHub API.")
        }
        var request = makeRequest(url: url, token: token)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw GitHubBuildError.message("GitHub API вернул HTTP \(code). Нужны Actions: Read and write и Contents: Read.")
        }
    }

    private func authorizedData(url: String, token: String) async throws -> (Data, URLResponse) {
        guard let url = URL(string: url) else { throw GitHubBuildError.message("Некорректный URL артефакта.") }
        let request = makeRequest(url: url, token: token)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw GitHubBuildError.message("Не удалось скачать артефакт (HTTP \(code)).")
        }
        return (data, response)
    }

    private func makeRequest(url: URL, token: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.timeoutInterval = 60
        return request
    }
}
