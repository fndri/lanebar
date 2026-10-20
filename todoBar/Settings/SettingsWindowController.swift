import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController {
    convenience init(shortcutStore: ShortcutStore) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 520),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "todoBar Settings"
        window.isReleasedWhenClosed = false
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView(shortcutStore: shortcutStore))
        self.init(window: window)
    }
}
