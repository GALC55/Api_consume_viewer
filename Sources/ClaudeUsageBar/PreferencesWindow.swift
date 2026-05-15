import AppKit
import SwiftUI

/// Hosts the PreferencesView in a standalone NSWindow. We use AppKit directly
/// because MenuBarExtra forces NSApplication into .accessory policy, where
/// SwiftUI's openWindow won't bring a window to the front reliably.
@MainActor
final class PreferencesWindow {
    static let shared = PreferencesWindow()
    private var window: NSWindow?

    func show(store: UsageStore) {
        if let w = window {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            w.makeKeyAndOrderFront(nil)
            return
        }
        let isPresented = Binding<Bool>(
            get: { true },
            set: { [weak self] open in if !open { self?.close() } }
        )
        let view = PreferencesView(store: store, isPresented: isPresented)
        let host = NSHostingController(rootView: view)
        let w = NSWindow(contentViewController: host)
        w.title = "Preferencias"
        w.styleMask = [.titled, .closable]
        w.isReleasedWhenClosed = false
        w.center()
        window = w

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.orderOut(nil)
        // Return to menu-bar-only policy so the Dock icon disappears again.
        NSApp.setActivationPolicy(.accessory)
    }
}
