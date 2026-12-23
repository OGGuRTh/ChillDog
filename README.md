# ChillDog 1.3

iOS-приложение для твиков и работы с sandbox-эксплойтами **hotd0g** и **worse_query**, с файловым менеджером и рабочим Respring через **NeoSpring**.

> Это не джейлбрейк. hotd0g и worse_query — публичные PoC sandbox escape; они работают только на уязвимых версиях iOS и только на реальном устройстве. Успех в приложении засчитывается только после фактически выданного ядром доступа.

## Что изменено относительно архивов

- **Собран цельный Xcode-проект.** В GitHub-архиве не было `TweaksView`, `Hotd0gShim.m` не компилировался, `Hotd0gEngine.swift` был заглушкой, `ExploitBridge` возвращал `NO` для обоих эксплойтов, а workflow брал несуществующий `project.pbxproj`.
- **hotd0g**: вместо старой сборки `Hotd0gShim` подключён актуальный upstream (`lostfnm/hotd0g`, main `7419636`) с настоящими `hd_connect` / `hd_photos_grant` / `hd_fid_grant`. Новый `Hotd0gEngine` сериализует вызовы, проверяет реальный доступ к пути после каждого grant, поддерживает Containers, Media и Library.
- **worse_query**: `worse_query.m` и `pathleak.m` реально включены в target. `WorseQueryEngine` запускает PoC, хранит handle до освобождения, сам подбирает `alt_flags` для iOS 26.x и объясняет коды ошибок. Entitlement `group.com.chilldog.tweaks` прописан в проекте.
- **Файловый менеджер `File Manager`** работает через hotd0g: просмотр каталогов и файлов, определение bundle ID контейнеров, поиск по списку, просмотр текста/изображений/HEX, редактирование UTF-8 текста, создание папок, переименование, удаление, импорт из «Файлов», экспорт через Share Sheet.
- **Respring** в главном меню теперь настоящий: подтверждение → полноэкранный `WKWebView` с payload NeoSpring. Если система пропатчена и respring не случился, оверлей сам закроется через 20 секунд.
- **Сборка**: актуальные `project.yml`, `.github/workflows/build.yml` и `codemagic.yaml`; GitHub Actions собирает неподписанный IPA и загружает артефакт `ChillDog-unsigned-ipa`, который ожидает встроенный Build IPA.

## Структура

```
ChillDog-1.3/
├── ChillDog/                  # SwiftUI-приложение и Swift-адаптеры
│   ├── Hotd0gEngine.swift     # запуск hotd0g + файловые операции
│   ├── WorseQueryEngine.swift # жизненный цикл sandbox extension
│   ├── NeoSpringRespring.swift# WKWebView payload NeoSpring
│   ├── Hotd0gFilesHomeView.swift / Hotd0gFileBrowserView.swift
│   ├── Hotd0gFileViewer.swift / Hotd0gBrowserModel.swift
│   └── ... существующие экраны ChillDog
├── Hotd0g/                    # upstream Hotd0gShim.{h,m}, GPL-3.0, NOTICE
├── WorseQuery/                # worse_query/pathleak .{h,m}, GPL-3.0
├── NeoSpring/                 # upstream README/NOTICE и исходник для сверки
├── Supporting/                # bridging header, entitlements
├── .github/workflows/build.yml
├── codemagic.yaml
└── project.yml                # XcodeGen
```

## Сборка

### GitHub Actions / встроенный Build IPA

1. Запушьте содержимое папки `ChillDog-1.3` в корень ветки `main` репозитория `OGGuRTh/ChillDog` (заменив сломанные файлы).
2. Откройте **Actions → Build ChillDog IPA → Run workflow** либо нажмите **Build IPA** в приложении, вставив fine-grained token с правами Actions: Read and write и Contents: Read.
3. Готовый артефакт — `ChillDog-unsigned-ipa` (ZIP с `ChillDog-unsigned.ipa`).

### Локально на macOS

```bash
brew install xcodegen
cd ChillDog-1.3
xcodegen generate --spec project.yml
open ChillDog.xcodeproj
```

Для сборки без подписи:

```bash
xcodebuild -project ChillDog.xcodeproj -scheme ChillDog -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO build
```

Минимальная версия в проекте — iOS 16.0 (Swift 5 language mode). Заявленный upstream hotd0g диапазон — iOS 15.0–27.3 RC; для iOS 15 измените deployment target при необходимости.

## Как пользоваться

### hotd0g

1. **Exploits → Запустить hotd0g**. Движок подключается к `com.apple.siri.VoiceShortcuts.xpc` и проверяет маршруты:
   - `PhotosFileProvider` traversal → `/private/var/mobile/Containers/...` и `/private/var/mobile/Media/...`;
   - `LocalStorage fid=<inode>` → `/private/var/mobile/Library/...` (первый вызов может занять до ~10 секунд).
2. Для маршрута Photos нужен рабочая служба «Быстрые команды» и исходный bookmark iCloud Drive. Войдите в iCloud и хотя бы раз откройте «Файлы». Если каталог iCloud недоступен, upstream вернёт `no carrier`.
3. После успеха откройте **File Manager** или пункт «Открыть файловый менеджер» прямо с экрана Exploits.

Файловый менеджер:
- **Контейнеры приложений** — UUID-папки; для известных контейнеров строка показывает bundle ID из metadata, оригинальное имя UUID остаётся подписью.
- **Общие App Group**, **Медиа**, **Library** — остальные поддерживаемые корни.
- Нажмите на папку/файл для перехода/просмотра. Меню `⋯` у строки: переименовать, удалить, скопировать путь.
- Вверху: ⟳ обновить, `+` — новая папка / импорт файлов из системного пикера / копировать путь.
- В просмотре файла: ✎ — редактировать UTF-8 текст (до 2 МБ), ⬆︎ — экспортировать полную копию во временную папку и открыть Share Sheet (работает и для бинарных файлов).
- Символьные ссылки показываются, но не открываются. Удаление/переименование корневых каталогов запрещено. Удаление папки рекурсивно и необратимо.

### worse_query

1. Нажмите **Exploits → Запустить worse_query**.
2. Движок вызывает `worse_query("/private/var/mobile/Containers/Shared/AppGroup", "group.com.chilldog.tweaks", alt_flags, false)`. Для iOS 26.x сначала пробуется `alt_flags=true`, затем `false`; для остальных — наоборот.
3. При успехе UI показывает handle, цель и открывается ли каталог. Кнопка ✕ освобождает extension через `worse_query_release`.

**Важно про подпись worse_query.** PoC требует App Group, реально выданный приложению. Entitlement в `Supporting/ChillDog.entitlements` и код уже согласованы, но неподписанный IPA не содержит подписи. При установке SideStore/AltStore переподписывает IPA профилем: в этом профиле App Group `group.com.chilldog.tweaks` должна быть зарегистрирована и разрешена. Если группа не входит в профиль (типично для бесплатной подписи или отключённых App Groups), `containerURLForSecurityApplicationGroupIdentifier` вернёт `nil`, и worse_query сообщит код `-1`/`-2` с точной причиной. Никакой код внутри IPA не может обойти это требование подписи.

### NeoSpring / Respring

1. Нажмите **Respring** внизу главного экрана и подтвердите.
2. Откроется чёрный полноэкранный `WKWebView`; NeoSpring создаёт 500 слоёв с `backdrop-filter` и нагрузкой на render-сервер, из-за чего SpringBoard перезапускается.
3. Если respring не произошёл (система не уязвима или WebKit изменился), через 20 секунд оверлей закроется сам. Отсутствие перезагрузки SpringBoard на исправленной системе — ожидаемое поведение.

## Ограничения и честность проверки

- В этой среде (Windows) нет Xcode/iOS SDK и физического устройства с iOS 27, поэтому **бинарник не компилировался и не запускался на устройстве**. Исходники были проверены статически; финальную сборку выполнит GitHub Actions/Codemagic на macOS.
- Успешность эксплойта зависит от версии iOS и состояния служб. hotd0g upstream разделяет маршруты: Containers/Media через PhotosFileProvider, Library через LocalStorage fid или старый bookmark. Некоторые сборки могут закрывать отдельные маршруты.
- Файловый менеджер работает только в пределах трёх корней mobile, документированных hotd0g, и не претендует на Keychain, TCC или живые данные Health.
- worse_query не может работать без App Group в подписи (см. выше).
- Редактирование и удаление системных файлов может привести к неработоспособности приложения или системы; перед изменениями используйте экспорт копии.

## Благодарности и лицензии

- [hotd0g](https://github.com/lostfnm/hotd0g) © Simon Münch (lostfnm), GPL-3.0-or-later. Файлы shim сохранены с оригинальными заголовками; см. `Hotd0g/LICENSE` и `Hotd0g/NOTICE`.
- [worse_query](https://github.com/forcequitOS/worse_query) © Taj C (forcequit), GPL-3.0; pathleak — часть того же проекта. См. `WorseQuery/LICENSE`.
- [NeoSpring](https://github.com/rooootdev/neospring) © rooootdev; техника @neonmodder123, Swift-порт @skadz108. См. `NeoSpring/NOTICE`.

ChillDog не связан с авторами этих проектов и не претендует на их код.
