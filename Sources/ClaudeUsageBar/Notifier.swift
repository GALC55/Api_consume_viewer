import Foundation
import UserNotifications

/// Fires a local notification when usage crosses 80% or 95% on either bucket.
/// Tracks the last threshold sent per bucket so we don't spam on every refresh,
/// and resets when usage drops back below the lower threshold.
@MainActor
final class Notifier {
    static let shared = Notifier()

    enum Threshold: Int, Comparable {
        case none = 0, warn = 80, critical = 95
        static func < (a: Threshold, b: Threshold) -> Bool { a.rawValue < b.rawValue }
        static func from(pct: Double) -> Threshold {
            switch pct {
            case ..<0.8: return .none
            case ..<0.95: return .warn
            default: return .critical
            }
        }
    }

    private var lastBlock: Threshold = .none
    private var lastWeekly: Threshold = .none
    private var authorized = false

    private static let enabledKey = "notifications.enabled"

    var enabled: Bool {
        get { (UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool) ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.enabledKey) }
    }

    /// True only when running inside a proper .app bundle. UNUserNotificationCenter
    /// asserts otherwise, so we silently no-op during `swift run`.
    private var hasBundle: Bool { Bundle.main.bundleIdentifier != nil }

    func requestAuthorizationIfNeeded() async {
        guard enabled, !authorized, hasBundle else { return }
        do {
            authorized = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
        } catch {
            authorized = false
        }
    }

    func evaluate(blockPct: Double, weeklyPct: Double) {
        guard enabled, hasBundle else {
            // Still track thresholds so transitions are correct if we re-enable later.
            lastBlock = Threshold.from(pct: blockPct)
            lastWeekly = Threshold.from(pct: weeklyPct)
            return
        }
        let newBlock = Threshold.from(pct: blockPct)
        if newBlock > lastBlock {
            send(title: "Claude Code · Bloque 5h", body: "Has alcanzado el \(newBlock.rawValue)% del límite del bloque.")
        }
        lastBlock = newBlock

        let newWeekly = Threshold.from(pct: weeklyPct)
        if newWeekly > lastWeekly {
            send(title: "Claude Code · Semanal", body: "Has alcanzado el \(newWeekly.rawValue)% del límite semanal.")
        }
        lastWeekly = newWeekly
    }

    private func send(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }
}
