import Foundation
import ServiceManagement

/// Toggle "open at login" using SMAppService (macOS 13+).
enum LoginItem {
    /// SMAppService.mainApp requires a real .app bundle. Disable cleanly during `swift run`.
    static var isAvailable: Bool { Bundle.main.bundleIdentifier != nil }

    static var isEnabled: Bool {
        guard isAvailable else { return false }
        return SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ on: Bool) throws {
        guard isAvailable else {
            throw NSError(domain: "LoginItem", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "Solo disponible en la app empaquetada (.app)."
            ])
        }
        let svc = SMAppService.mainApp
        if on {
            if svc.status != .enabled { try svc.register() }
        } else {
            if svc.status == .enabled { try svc.unregister() }
        }
    }
}
