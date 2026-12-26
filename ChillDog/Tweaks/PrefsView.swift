import SwiftUI

struct PrefsView: View {
    @StateObject private var gp = GPSStore.shared
    @State private var alert: CDAlert?
    @State private var loaded = false
    @State private var isSaving = false

    var body: some View {
        ZStack {
            BackgroundView()

            if !loaded {
                VStack(spacing: 12) {
                    ProgressView().tint(.white)
                    Text("Открываю .GlobalPreferences через hotd0g…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                }
            } else {
                List {
                    Section {
                        Toggle("Set Time Format", isOn: gp.dateFormatBinding())
                            .tint(.mint)
                        if gp.dateFormatEnabled {
                            TextField("h:mm a", text: Binding(get: { gp.timeFormat }, set: { gp.timeFormat = $0 }))
                        }
                    } header: {
                        CDHeaderLabel("Time Format", symbol: "clock")
                    } footer: {
                        Text("Custom format does not apply to the status bar.")
                    }

                    Section {
                        CDToggleRow("Disable Icon Fly-In", isOn: gp.keyBinding(GPKey.iconFlyIn))
                        CDToggleRow("Disable Icon Parallax", isOn: gp.keyBinding(GPKey.iconParallax))
                        CDToggleRow("Disable Seconds on Clock Icon", isOn: gp.keyBinding(GPKey.sbClockSec))
                        CDToggleRow("Show Hidden Applications", isOn: gp.keyBinding(GPKey.sbHiddenIcons))
                    } header: {
                        CDHeaderLabel("Home Screen", symbol: "house")
                    }

                    Section {
                        CDToggleRow("Disable Notifications", isOn: gp.keyBinding(GPKey.notifs))
                        CDToggleRow("Show Authentication Line", isOn: gp.keyBinding(GPKey.authLine))
                        CDToggleRow("Right-To-Left Layout", isOn: gp.keyBinding(GPKey.rtl))
                    } header: {
                        CDHeaderLabel("Lock Screen & Layout", symbol: "lock.iphone")
                    }

                    Section {
                        CDToggleRow("Show Build Number in Status Bar", isOn: gp.keyBinding(GPKey.uiBuildNum))
                        CDToggleRow("Show Wi-Fi RSRP", isOn: gp.keyBinding(GPKey.rsrp))
                        CDToggleRow("Hide Breadcrumbs", isOn: gp.keyBinding(GPKey.breadcrumb))
                        CDToggleRow("Hide Dynamic Island", isOn: gp.keyBinding(GPKey.islandDisable))
                        CDToggleRow("Show Recording Overrides", isOn: gp.keyBinding(GPKey.overrides))
                    } header: {
                        CDHeaderLabel("Status Bar", symbol: "wifi")
                    }

                    Section {
                        CDToggleRow("Show Button Droplets in Screenshots", isOn: gp.keyBinding(GPKey.droplets))
                        CDToggleRow("Metal HUD Debugging", isOn: gp.keyBinding(GPKey.metalHud))
                    } header: {
                        CDHeaderLabel("Overlays", symbol: "square.on.square.intersection.dashed")
                    }

                    Section {
                        CDToggleRow("Disable Auto-Dim", isOn: gp.keyBinding(GPKey.autoDim))
                        CDToggleRow("Disable Auto-Dim on AC", isOn: gp.keyBinding(GPKey.autoDimAC))
                        CDToggleRow("Don't Lock after Respring", isOn: gp.keyBinding(GPKey.autoLockRespring))
                        CDToggleRow("Disable Locking Permanently", isOn: gp.keyBinding(GPKey.dontLockEver))
                    } header: {
                        CDHeaderLabel("Locking Behavior", symbol: "lock")
                    }

                    Section {
                        CDToggleRow("Disable LPM Alerts", isOn: gp.keyBinding(GPKey.lpAlerts))
                        CDToggleRow("Action Button behaves as Camera Control", isOn: gp.keyBinding(GPKey.actionButtonCapture))
                    } header: {
                        CDHeaderLabel("System Behavior", symbol: "cpu")
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("Preferences")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if isSaving {
                    ProgressView().tint(.white)
                } else {
                    Button("Apply") { apply() }
                        .font(.system(size: 15, weight: .semibold))
                    Menu {
                        Button("Revert", role: .destructive) { confirmRevert() }
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                }
            }
        }
        .onAppear {
            if !loaded {
                prepare()
            }
        }
        .cdAlert($alert)
    }

    private func prepare() {
        do {
            try gp.load()
            loaded = true
        } catch {
            loaded = false
            alert = CDAlert(title: "Не удалось открыть префсы", message: error.localizedDescription)
        }
    }

    private func apply() {
        isSaving = true
        defer { isSaving = false }
        do {
            try gp.apply()
            CDHaptics.soft()
            alert = CDAlert(title: "Твики применены", message: "Сделайте respring, чтобы изменения вступили в силу.", confirmLabel: "Respring", onConfirm: { RespringController.shared.request() })
        } catch {
            alert = CDAlert(title: "Не удалось применить твики", message: error.localizedDescription)
        }
    }

    private func confirmRevert() {
        alert = CDAlert(title: "Откатить префсы?", message: "Будут восстановлены значения из резервной копии.", confirmLabel: "Revert", onConfirm: {
            do {
                try gp.revert()
                CDHaptics.soft()
                alert = CDAlert(title: "Откачено", message: "Сделайте respring.", confirmLabel: "Respring", onConfirm: { RespringController.shared.request() })
            } catch {
                alert = CDAlert(title: "Не удалось откатить", message: error.localizedDescription)
            }
        })
    }
}
