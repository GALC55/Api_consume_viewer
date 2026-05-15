import SwiftUI

struct PopoverView: View {
    @ObservedObject var store: UsageStore
    @State private var now = Date()

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Divider()
            blockSection
            weeklySection
            if let err = store.lastError {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            actions
        }
        .padding(14)
        .frame(width: 320)
        .onReceive(ticker) { now = $0 }
    }

    private var header: some View {
        HStack {
            Image(systemName: "gauge.with.dots.needle.50percent")
            Text("Claude Code Usage").font(.headline)
            Spacer()
            if store.usingSnapshot {
                Label("en vivo", systemImage: "checkmark.seal.fill")
                    .font(.caption2)
                    .labelStyle(.titleAndIcon)
                    .foregroundStyle(.green)
            } else {
                Text("estimado")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
            Text(store.limits.tier.rawValue)
                .font(.caption)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color.secondary.opacity(0.15), in: Capsule())
        }
    }

    private var blockSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Bloque 5h").font(.subheadline.weight(.semibold))
                Spacer()
                Text(pctString(store.blockPct))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(color(for: store.blockPct))
            }
            ProgressView(value: min(store.blockPct, 1.0))
                .tint(color(for: store.blockPct))
            HStack {
                Text(String(format: "$%.2f / $%.0f", store.blockCost, store.limits.blockLimit))
                Spacer()
                if let end = store.effectiveBlockEndsAt {
                    HStack(spacing: 3) {
                        Text("reset en \(remaining(until: end))")
                        if store.blockEndsAtOverride != nil {
                            Image(systemName: "pin.fill")
                                .imageScale(.small)
                                .foregroundStyle(.blue)
                                .help("Reset calibrado manualmente")
                        }
                    }
                } else {
                    Text("sin bloque activo").foregroundStyle(.secondary)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var weeklySection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Semanal").font(.subheadline.weight(.semibold))
                Spacer()
                Text(pctString(store.weeklyPct))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(color(for: store.weeklyPct))
            }
            ProgressView(value: min(store.weeklyPct, 1.0))
                .tint(color(for: store.weeklyPct))
            HStack {
                Text(String(format: "$%.2f / $%.0f", store.weeklyCost, store.limits.weeklyLimit))
                Spacer()
                Text("reset \(remaining(until: store.weeklyResetsAt))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var actions: some View {
        HStack {
            Button("Preferencias…") {
                PreferencesWindow.shared.show(store: store)
            }
            Spacer()
            Button("Refrescar") { Task { await store.refresh() } }
            Button("Salir") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        .font(.caption)
    }

    private func pctString(_ v: Double) -> String {
        String(format: "%.0f%%", v * 100)
    }

    private func color(for pct: Double) -> Color {
        switch pct {
        case ..<0.8: return .accentColor
        case ..<0.95: return .orange
        default: return .red
        }
    }

    private func remaining(until date: Date) -> String {
        let s = max(0, Int(date.timeIntervalSince(now)))
        let d = s / 86400
        let h = (s % 86400) / 3600
        let m = (s % 3600) / 60
        if d > 0 { return "\(d)d \(h)h" }
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }
}
