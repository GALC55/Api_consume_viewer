import SwiftUI

@main
struct ClaudeUsageBarApp: App {
    @StateObject private var store = UsageStore()

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: store)
        } label: {
            MenuBarLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarLabel: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: iconName)
            Text(label)
                .font(.system(size: 11, weight: .medium).monospacedDigit())
        }
        .help("Bloque: \(pct(store.blockPct)) · Semana: \(pct(store.weeklyPct))")
    }

    private var pctMax: Double { max(store.blockPct, store.weeklyPct) }

    private var iconName: String {
        switch pctMax {
        case ..<0.5: return "gauge.with.dots.needle.33percent"
        case ..<0.8: return "gauge.with.dots.needle.50percent"
        case ..<0.95: return "gauge.with.dots.needle.67percent"
        default: return "gauge.with.dots.needle.100percent"
        }
    }

    private var label: String {
        "\(pct(store.blockPct))"
    }

    private func pct(_ v: Double) -> String {
        String(format: "%.0f%%", v * 100)
    }
}
