import SwiftUI

struct GestaltView: View {
    @StateObject private var store = GestaltStore.shared
    @AppStorage("mgOverrideGates") private var mgOverrideGates = false
    @State private var alert: CDAlert?

    @State private var mgSubtype = 0
    @State private var mgOgSubtype = 0
    @State private var mgOgDeviceName = ""
    @State private var mgEnableDeviceName = false
    @AppStorage("mgDeviceName") private var mgDeviceName = ""
    @AppStorage("ogMachineName") private var ogMachineName = ""
    @State private var showRegionTweak = false
    @State private var mgProductType = ""
    @State private var isSaving = false

    private let subtypeEntries: [(String, Int)] = [
        ("iPhone 14 Pro", 2436),
        ("iPhone 14 Pro Max", 2796),
        ("iPhone 15 Pro Max", 2976),
        ("iPhone 16 Pro", 2622),
        ("iPhone 16 Pro Max", 2868),
        ("iPhone Air", 2736),
        ("iPhone 18 Pro Max", 2670),
    ]

    var body: some View {
        ZStack {
            BackgroundView()
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Picker("Subtype", selection: $mgSubtype) {
                            Text("Original (\(mgOgSubtype))").tag(mgOgSubtype)
                            ForEach(subtypeEntries, id: \.1) { name, value in
                                Text(name).tag(value)
                            }
                        }
                        Toggle("Custom Device Name", isOn: $mgEnableDeviceName)
                        if mgEnableDeviceName {
                            TextField("Device Name", text: $mgDeviceName)
                        }
                    }
                    .foregroundStyle(.white)
                } header: {
                    CDHeaderLabel("Artwork", symbol: "paintbrush.pointed")
                }

                Section {
                    CDToggleRow("Enable Dynamic Island", isOn: store.mgKeyBinding([MGKey.island]))
                    CDToggleRow("Enable AOD", subtitle: "Always-On Display", isOn: store.mgKeyBinding([MGKey.AOD, MGKey.AOTime]))
                    if store.isEnabled([MGKey.AOD]) {
                        CDToggleRow("Enable AOD Vibrancy", isOn: store.mgKeyBinding([MGKey.AODVibrancy]))
                    }
                    CDToggleRow("Enable Charge Limit", subtitle: "80% limit", isOn: store.mgKeyBinding([MGKey.chargeLim]))
                    CDToggleRow("Enable Boot Chime", isOn: store.mgKeyBinding([MGKey.bootChime]))
                } header: {
                    CDHeaderLabel("Hardware Features", symbol: "gearshape")
                }

                Section {
                    CDToggleRow("Enable Internal Install", isOn: store.mgKeyBinding([MGKey.intInstall]))
                    CDToggleRow("Enable Internal Storage", isOn: store.mgKeyBinding([MGKey.intStorage]))
                } header: {
                    CDHeaderLabel("Internal", symbol: "ant")
                }
                .disabled(store.isEnabled([MGKey.appIntell]))

                Section {
                    CDToggleRow("Enable SRD UI", isOn: store.mgKeyBinding([MGKey.srd]))
                    if showRegionTweak {
                        CDToggleRow("Disable Region Restrictions", isOn: store.mgRegionRestrictionsBinding())
                    }
                    CDToggleRow("Enable Apple Intelligence", isOn: store.mgKeyBinding([MGKey.appIntell]))
                    HStack(spacing: 8) {
                        Picker("Spoofing", selection: $mgProductType) {
                            Text("Default").tag(ogMachineName.isEmpty ? "iPhone" : ogMachineName)
                            Text("iPhone 15 Pro").tag("iPhone16,1")
                            Text("iPhone 15 Pro Max").tag("iPhone16,2")
                            Text("iPhone 16 Pro").tag("iPhone17,1")
                            Text("iPhone 16 Pro Max").tag("iPhone17,2")
                            if CDDevice.systemVersion >= 19.0 {
                                Text("iPhone 17 Pro").tag("iPhone18,1")
                                Text("iPhone 17 Pro Max").tag("iPhone18,2")
                            }
                            if CDDevice.systemVersion >= 27.0 {
                                Text("iPhone 18 Pro").tag("iPhone19,2")
                                Text("iPhone 18 Pro Max").tag("iPhone19,3")
                                Text("iPhone Duo").tag("iPhone19,4")
                            }
                        }
                        .foregroundStyle(.white)
                    }
                } header: {
                    CDHeaderLabel("Eligibility", symbol: "flag")
                }

                Section {
                    NavigationLink {
                        CacheExtraBrowser()
                    } label: {
                        HStack {
                            Label("Browse CacheExtra Keys", systemImage: "list.bullet.rectangle")
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.35))
                        }
                    }
                    CDToggleRow("Crash Detection", isOn: store.mgKeyBinding([MGKey.crashDet]))
                    CDToggleRow("Pulse Width Modulation", isOn: store.mgKeyBinding([MGKey.pwm]))
                    CDToggleRow("Apple Pencil", isOn: store.mgKeyBinding([MGKey.appPencil]))
                    CDToggleRow("Camera Control", isOn: store.mgKeyBinding([MGKey.camButton, MGKey.grapPefr]))
                    CDToggleRow("Action Button", isOn: store.mgKeyBinding([MGKey.actButton]))
                    CDToggleRow("Tap to Wake", isOn: store.mgKeyBinding([MGKey.tapToWake]))
                } header: {
                    CDHeaderLabel("Preference Bundles", symbol: "button.programmable")
                }

                Section {
                    CDToggleRow("Enable Stage Manager", isOn: store.mgKeyBinding([MGKey.stageMgr]))
                    if store.strVal(forKey: MGKey.deviceClass) == "iPhone" {
                        CDToggleRow(
                            "Enable iPadOS UI",
                            subtitle: "warning: may break device",
                            isOn: store.mgTrollPadBinding(),
                            tint: .orange
                        )
                    }
                } header: {
                    CDHeaderLabel("iPadOS", symbol: "ipad")
                } footer: {
                    Text("Твики MobileGestalt работают через worse_query (iOS 26/27). После Apply — respring, некоторые — полная перезагрузка.")
                }

                Section {
                    Toggle("Show Hidden Tweaks", isOn: $mgOverrideGates)
                        .tint(.mint)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("MobileGestalt")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if isSaving {
                    ProgressView().tint(.white)
                } else {
                    Button("Apply") { apply() }
                        .font(.system(size: 15, weight: .semibold))
                    Menu {
                        Button("Revert Tweaks", role: .destructive) { confirmRevert() }
                        Button("Reset Gestalt", role: .destructive) { confirmReset() }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .onAppear {
            if store.mgCurrentDict.count == 0 {
                prepare()
            } else {
                syncArtwork()
            }
        }
        .cdAlert($alert)
    }

    // MARK: load

    private func prepare() {
        do {
            _ = try store.load()
            syncArtwork()
        } catch {
            alert = CDAlert(title: "Не удалось подготовить MobileGestalt", message: error.localizedDescription,
                            confirmLabel: "Понятно", onConfirm: nil)
        }
    }

    private func syncArtwork() {
        guard let cacheExtra = store.mgCurrentDict["CacheExtra"] as? NSDictionary,
              let artwork = cacheExtra[MGKey.artwork] as? NSDictionary else { return }
        mgSubtype = artwork["ArtworkDeviceSubType"] as? Int ?? 0
        mgOgSubtype = mgSubtype
        mgDeviceName = artwork["ArtworkDeviceProductDescription"] as? String ?? ""
        mgOgDeviceName = mgDeviceName
        mgEnableDeviceName = !mgDeviceName.isEmpty && mgDeviceName != mgOgDeviceName
        mgProductType = cacheExtra[MGKey.prodType] as? String ?? ogMachineName
        if let region = Locale.current.region?.identifier { showRegionTweak = region != "US" }
    }

    // MARK: apply

    private func apply() {
        isSaving = true
        defer { isSaving = false }

        do {
            if let cacheExtra = store.mgCurrentDict["CacheExtra"] as? NSMutableDictionary,
               let artwork = cacheExtra[MGKey.artwork] as? NSMutableDictionary {
                artwork["ArtworkDeviceSubType"] = mgSubtype
                if mgEnableDeviceName {
                    artwork["ArtworkDeviceProductDescription"] = mgDeviceName
                }
                cacheExtra[MGKey.prodType] = mgProductType
            } else {
                throw CDLocalizedError("Не удалось изменить ключи MobileGestalt.")
            }
            try store.save()
            CDHaptics.soft()
            alert = CDAlert(
                title: "Твики применены",
                message: "Сделайте respring, чтобы изменения вступили в силу. Для Apple Intelligence может понадобиться перезагрузка.",
                confirmLabel: "Respring",
                onConfirm: { RespringController.shared.request() }
            )
        } catch {
            alert = CDAlert(title: "Не удалось применить твики", message: error.localizedDescription)
        }
    }

    private func confirmRevert() {
        alert = CDAlert(
            title: "Откатить твики?",
            message: "Будут восстановлены оригинальные значения MobileGestalt из сохранённой копии.",
            confirmLabel: "Revert",
            onConfirm: {
                do {
                    try store.revert()
                    CDHaptics.soft()
                    alert = CDAlert(title: "Откачено", message: "Сделайте respring или перезагрузку.", confirmLabel: "Respring", onConfirm: { RespringController.shared.request() })
                } catch {
                    alert = CDAlert(title: "Не удалось откатить", message: error.localizedDescription)
                }
            }
        )
    }

    private func confirmReset() {
        alert = CDAlert(
            title: "Сбросить MobileGestalt?",
            message: "Будет удалён кеш MobileGestalt. Редкий шанс софтбрика устройства. Рекомендуется перезагрузка.",
            confirmLabel: "Сбросить",
            onConfirm: {
                do {
                    try store.resetFileSystem()
                    store.mgCurrentDict = NSMutableDictionary()
                    alert = CDAlert(title: "Сброшено", message: "Перезагрузите iPhone.", confirmLabel: "OK", onConfirm: nil)
                } catch {
                    alert = CDAlert(title: "Ошибка сброса", message: error.localizedDescription)
                }
            },
            showCancel: true
        )
    }
}
