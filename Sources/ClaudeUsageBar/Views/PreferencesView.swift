import SwiftUI

struct PreferencesView: View {
    @ObservedObject var store: UsageStore
    @Binding var isPresented: Bool

    @State private var tier: PlanTier = .pro
    @State private var blockOverride: String = ""
    @State private var weeklyOverride: String = ""
    @State private var notificationsEnabled: Bool = true
    @State private var launchAtLogin: Bool = false
    @State private var loginError: String?

    @State private var resetWeekday: Int = 2
    @State private var resetHour: Int = 19

    @State private var calibBlockPct: String = ""
    @State private var calibWeeklyPct: String = ""
    @State private var calibResetH: String = ""
    @State private var calibResetM: String = ""
    @State private var calibInfo: String?
    @State private var integrationError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Preferencias").font(.title3.weight(.semibold))

                Picker("Plan", selection: $tier) {
                    ForEach(PlanTier.allCases) { t in Text(t.rawValue).tag(t) }
                }
                .pickerStyle(.segmented)

                GroupBox("Integración con Claude Code") {
                    VStack(alignment: .leading, spacing: 6) {
                        if StatuslineInstaller.isInstalled {
                            Label("Instalado. Datos en vivo desde Claude Code.", systemImage: "checkmark.seal.fill")
                                .foregroundStyle(.green).font(.caption)
                            Button("Desinstalar statusline") {
                                do { try StatuslineInstaller.uninstall() } catch {
                                    integrationError = error.localizedDescription
                                }
                            }
                        } else {
                            Text("Instala el statusline helper para que la app lea los % reales (igual a claude.ai) sin calibración.")
                                .font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Button("Instalar statusline") { installStatusline() }
                        }
                        if let e = integrationError {
                            Text(e).font(.caption).foregroundStyle(.red)
                        }
                    }
                    .padding(.vertical, 4)
                }

                GroupBox("Sistema") {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle("Notificarme al 80% y 95%", isOn: $notificationsEnabled)
                        Toggle("Abrir al iniciar sesión", isOn: $launchAtLogin)
                            .onChange(of: launchAtLogin) { newValue in
                                do { try LoginItem.setEnabled(newValue); loginError = nil }
                                catch { loginError = error.localizedDescription }
                            }
                        if let err = loginError {
                            Text(err).font(.caption).foregroundStyle(.red)
                        }
                    }
                    .padding(.vertical, 4)
                }

                GroupBox("Reset semanal") {
                    HStack {
                        Picker("Día", selection: $resetWeekday) {
                            ForEach(weekdayNamesES, id: \.0) { day in
                                Text(day.1).tag(day.0)
                            }
                        }
                        Picker("Hora", selection: $resetHour) {
                            ForEach(0..<24, id: \.self) { h in
                                Text(String(format: "%02d:00", h)).tag(h)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                GroupBox("Calibración con claude.ai") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Mira tu página de claude.ai y pega los porcentajes y el tiempo restante que ves ahora.")
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack {
                            Text("Bloque %").frame(width: 90, alignment: .leading)
                            TextField("ej: 20", text: $calibBlockPct)
                        }
                        HStack {
                            Text("Semanal %").frame(width: 90, alignment: .leading)
                            TextField("ej: 26", text: $calibWeeklyPct)
                        }
                        HStack {
                            Text("Reset bloque").frame(width: 90, alignment: .leading)
                            TextField("h", text: $calibResetH).frame(width: 50)
                            Text("h")
                            TextField("min", text: $calibResetM).frame(width: 50)
                            Text("min")
                            Spacer()
                        }
                        Text("Ej: claude.ai dice \"Resets in 4 hr 26 min\" → 4 / 26.")
                            .font(.caption2).foregroundStyle(.secondary)
                        HStack {
                            if store.blockEndsAtOverride != nil {
                                Button("Quitar reset fijado") {
                                    store.clearBlockResetOverride()
                                    calibResetH = ""; calibResetM = ""
                                }
                            }
                            Spacer()
                            Button("Calibrar ahora") { calibrate() }
                        }
                        if let info = calibInfo {
                            Text(info).font(.caption).foregroundStyle(.green)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 4)
                }

                GroupBox("Límites manuales (USD)") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Bloque 5h").frame(width: 90, alignment: .leading)
                            TextField(String(format: "%.0f (default)", tier.blockCostLimitUSD),
                                      text: $blockOverride)
                        }
                        HStack {
                            Text("Semanal").frame(width: 90, alignment: .leading)
                            TextField(String(format: "%.0f (default)", tier.weeklyCostLimitUSD),
                                      text: $weeklyOverride)
                        }
                        Text("Vacío = default del tier. La calibración los sobrescribe.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                HStack {
                    Spacer()
                    Button("Cancelar") { isPresented = false }
                    Button("Guardar") { save() }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(18)
        }
        .frame(width: 380, height: 580)
        .onAppear { loadFromStore() }
    }

    private func loadFromStore() {
        tier = store.limits.tier
        blockOverride = store.limits.blockOverrideUSD.map { String(format: "%.2f", $0) } ?? ""
        weeklyOverride = store.limits.weeklyOverrideUSD.map { String(format: "%.2f", $0) } ?? ""
        notificationsEnabled = Notifier.shared.enabled
        launchAtLogin = LoginItem.isEnabled
        resetWeekday = store.schedule.weekday
        resetHour = store.schedule.hour
        calibInfo = nil
    }

    private func calibrate() {
        var msgs: [String] = []
        if let pct = Double(calibBlockPct.trimmingCharacters(in: .whitespaces)), pct > 0 {
            if store.blockCost > 0 {
                store.calibrateBlock(percentShownOnClaudeAI: pct)
                msgs.append(String(format: "bloque → $%.2f", store.limits.blockLimit))
            } else {
                msgs.append("bloque: sin coste actual")
            }
        }
        if let pct = Double(calibWeeklyPct.trimmingCharacters(in: .whitespaces)), pct > 0 {
            if store.weeklyCost > 0 {
                store.calibrateWeekly(percentShownOnClaudeAI: pct)
                msgs.append(String(format: "semanal → $%.2f", store.limits.weeklyLimit))
            } else {
                msgs.append("semanal: sin coste actual")
            }
        }
        let h = Int(calibResetH.trimmingCharacters(in: .whitespaces)) ?? 0
        let m = Int(calibResetM.trimmingCharacters(in: .whitespaces)) ?? 0
        if h > 0 || m > 0 {
            store.calibrateBlockReset(hours: h, minutes: m)
            msgs.append("reset bloque → \(h)h \(m)m")
        }
        calibInfo = msgs.isEmpty ? "Introduce algún valor válido." : "Calibrado: " + msgs.joined(separator: ", ")
        blockOverride = store.limits.blockOverrideUSD.map { String(format: "%.2f", $0) } ?? blockOverride
        weeklyOverride = store.limits.weeklyOverrideUSD.map { String(format: "%.2f", $0) } ?? weeklyOverride
    }

    private func installStatusline() {
        integrationError = nil
        // The helper lives next to the app binary in Release builds.
        let candidates: [URL] = [
            Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/usage-statusline.sh"),
            Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("scripts/usage-statusline.sh"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("scripts/usage-statusline.sh"),
        ]
        guard let src = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }) else {
            integrationError = "No encuentro usage-statusline.sh. Reinstala la app."
            return
        }
        do { try StatuslineInstaller.install(helperSource: src) }
        catch { integrationError = error.localizedDescription }
    }

    private func save() {
        let block = Double(blockOverride.trimmingCharacters(in: .whitespaces))
        let weekly = Double(weeklyOverride.trimmingCharacters(in: .whitespaces))
        store.updateLimits(PlanLimits(tier: tier, blockOverrideUSD: block, weeklyOverrideUSD: weekly))
        store.updateSchedule(ResetSchedule(weekday: resetWeekday, hour: resetHour))
        Notifier.shared.enabled = notificationsEnabled
        if notificationsEnabled {
            Task { await Notifier.shared.requestAuthorizationIfNeeded() }
        }
        Task { await store.refresh() }
        isPresented = false
    }
}
