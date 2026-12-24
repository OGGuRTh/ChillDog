import SwiftUI

struct Hotd0gRootLocation: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let path: String
    let icon: String
    let accent: Color
}

enum Hotd0gRoots {
    static let all: [Hotd0gRootLocation] = [
        Hotd0gRootLocation(
            id: "apps",
            title: "Контейнеры приложений",
            subtitle: "Данные установленных приложений. UUID подписан именем bundle ID.",
            path: Hotd0gEngine.applicationContainersRoot,
            icon: "square.stack.3d.up.fill",
            accent: .red
        ),
        Hotd0gRootLocation(
            id: "groups",
            title: "Общие App Group",
            subtitle: "Контейнеры, общие для приложений и расширений.",
            path: Hotd0gEngine.appGroupsRoot,
            icon: "square.stack.3d.down.right.fill",
            accent: .orange
        ),
        Hotd0gRootLocation(
            id: "media",
            title: "Медиа",
            subtitle: "DCIM, фотографии, загрузки и пользовательские файлы.",
            path: Hotd0gEngine.mediaRoot,
            icon: "photo.on.rectangle.angled",
            accent: .pink
        ),
        Hotd0gRootLocation(
            id: "library",
            title: "Library",
            subtitle: "Настройки и данные пользователя. На iOS 27 доступ идёт через LocalStorage fid.",
            path: Hotd0gEngine.libraryRoot,
            icon: "books.vertical.fill",
            accent: .mint
        )
    ]
}

struct Hotd0gFilesHomeView: View {
    @State private var engineActive = Hotd0gEngine.shared.isStarted

    var body: some View {
        ZStack {
            BackgroundView()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("File Manager")
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("hotd0g · файлы за пределами песочницы")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.58))
                    }

                    GlassPanel {
                        HStack(alignment: .top, spacing: 13) {
                            Image(systemName: engineActive ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                                .font(.system(size: 22))
                                .foregroundStyle(engineActive ? .green : .red)
                                .frame(width: 30)

                            VStack(alignment: .leading, spacing: 5) {
                                Text(engineActive ? "hotd0g активен" : "hotd0g подключается при открытии раздела")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text(engineActive
                                     ? "Расширения доступа уже выданы. Можно просматривать и изменять файлы."
                                     : "При первом открытии каталога ChillDog запросит sandbox extension. Если доступ не выдаётся, откройте Exploits → hotd0g и посмотрите точную причину.")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(.white.opacity(0.64))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(17)
                    }

                    Text("РАЗДЕЛЫ")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.50))
                        .padding(.top, 4)

                    ForEach(Hotd0gRoots.all) { root in
                        NavigationLink {
                            Hotd0gFileBrowserView(path: root.path, title: root.title)
                        } label: {
                            rootCard(root)
                        }
                        .buttonStyle(.plain)
                    }

                    Text("Файловый менеджер работает только с тремя корнями, которые поддерживает hotd0g: /private/var/mobile/Containers, /private/var/mobile/Media и /private/var/mobile/Library. Символьные ссылки не открываются. Удаление и переименование корневых каталогов заблокированы.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.50))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 22)
                .padding(.top, 22)
                .padding(.bottom, 38)
            }
        }
        .navigationTitle("File Manager")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            engineActive = Hotd0gEngine.shared.isStarted
        }
    }

    private func rootCard(_ root: Hotd0gRootLocation) -> some View {
        HStack(spacing: 15) {
            Image(systemName: root.icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(root.accent)
                .frame(width: 46, height: 46)
                .background(root.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(root.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                Text(root.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.56))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.42))
        }
        .padding(16)
        .background(.ultraThinMaterial.opacity(0.80), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(root.accent.opacity(0.24), lineWidth: 1)
        }
    }
}
