import SwiftUI
import UIKit

struct GitHubBuildView: View {
    @State private var token = GitHubTokenStore.load() ?? ""
    @State private var status = "Готово к сборке"
    @State private var isBuilding = false
    @State private var artifactURL: URL?
    @State private var showShare = false
    @State private var showTokenHelp = false
    @State private var errorText: String?

    private let service = GitHubBuildService()

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Build IPA")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    GlassPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("GitHub access token", systemImage: "key.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)

                            SecureField("github_pat_…", text: $token)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .textFieldStyle(.roundedBorder)
                                .disabled(isBuilding)

                            Button("Как создать токен?") { showTokenHelp = true }
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.mint)

                            Text("Токен хранится в Keychain этого устройства. Не вставляй его в сообщения или GitHub Issues.")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.58))

                            HStack {
                                Button("Сохранить токен") {
                                    do {
                                        try GitHubTokenStore.save(token.trimmingCharacters(in: .whitespacesAndNewlines))
                                        status = "Токен сохранён в Keychain"
                                        errorText = nil
                                    } catch {
                                        errorText = error.localizedDescription
                                    }
                                }
                                .disabled(token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isBuilding)

                                Spacer()

                                Button("Удалить", role: .destructive) {
                                    GitHubTokenStore.delete()
                                    token = ""
                                    status = "Токен удалён"
                                }
                                .disabled(isBuilding)
                            }
                            .font(.system(size: 14, weight: .semibold))
                        }
                        .padding(18)
                    }

                    GlassPanel {
                        VStack(alignment: .leading, spacing: 14) {
                            Label("GitHub Actions", systemImage: "hammer.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)

                            Text(status)
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.78))
                                .fixedSize(horizontal: false, vertical: true)

                            if isBuilding {
                                ProgressView()
                                    .progressViewStyle(.linear)
                                    .tint(.mint)
                            }

                            Button {
                                startBuild()
                            } label: {
                                HStack {
                                    if isBuilding {
                                        ProgressView().tint(.white)
                                    } else {
                                        Image(systemName: "hammer")
                                    }
                                    Text(isBuilding ? "Сборка…" : "Build IPA")
                                }
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(token.isEmpty ? Color.gray : Color.mint.opacity(0.85))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .disabled(isBuilding || token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                            if artifactURL != nil {
                                Button {
                                    showShare = true
                                } label: {
                                    Label("Сохранить / поделиться ZIP с IPA", systemImage: "square.and.arrow.down")
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(.white.opacity(0.10))
                                        .clipShape(RoundedRectangle(cornerRadius: 14))
                                }
                                .foregroundStyle(.white)
                            }

                            if let errorText {
                                Text(errorText)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.red)
                            }
                        }
                        .padding(18)
                    }

                    Text("Репозиторий: OGGuRTh/ChillDog · ветка main · workflow build.yml. GitHub Actions отдаёт ZIP-архив артефакта; внутри находится ChillDog-unsigned.ipa. Установи IPA через SideStore.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .padding(22)
            }
        }
        .navigationTitle("Build IPA")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showShare) {
            if let artifactURL {
                ActivityShareView(items: [artifactURL])
            }
        }
        .alert("Создание GitHub token", isPresented: $showTokenHelp) {
            Button("Открыть GitHub") {
                UIApplication.shared.open(URL(string: "https://github.com/settings/personal-access-tokens/new")!)
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Создай Fine-grained token для OGGuRTh/ChillDog. Repository permissions: Actions — Read and write; Contents — Read-only. Скопируй токен сюда и сохрани.")
        }
    }

    private func startBuild() {
        let cleanToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanToken.isEmpty else { return }
        isBuilding = true
        artifactURL = nil
        errorText = nil
        status = "Подготовка…"

        Task {
            do {
                let url = try await service.build(token: cleanToken) { message in
                    Task { @MainActor in status = message }
                }
                await MainActor.run {
                    artifactURL = url
                    isBuilding = false
                }
            } catch {
                await MainActor.run {
                    errorText = error.localizedDescription
                    status = "Сборка не завершена"
                    isBuilding = false
                }
            }
        }
    }
}

private struct ActivityShareView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
