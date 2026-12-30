import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    static let identifier = NSUserInterfaceItemIdentifier("roundtrip-settings")

    init() {
        super.init(window: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("SettingsWindowController must be created in code")
    }

    func showSettings(for state: AppState) {
        if window == nil {
            window = makeWindow(state: state)
        }

        if #available(macOS 14, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        window?.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(state: AppState) -> NSWindow {
        let size = NSSize(width: 500, height: 650)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Roundtrip Settings"
        window.identifier = Self.identifier
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: SettingsView(state: state))
        window.contentMinSize = NSSize(width: 452, height: 360)
        window.setContentSize(size)
        window.setFrameAutosaveName("RoundtripSettings")
        window.center()
        return window
    }
}
