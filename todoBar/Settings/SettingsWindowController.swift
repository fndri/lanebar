import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController {
    convenience init(shortcutStore: ShortcutStore) {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        // Otherwise the window takes the (empty) tab title and shows "Untitled".
        tabs.canPropagateSelectedChildViewControllerTitle = false
        tabs.addTabViewItem(Self.tab("General", symbol: "gearshape", GeneralSettingsView()))
        tabs.addTabViewItem(Self.tab("Shortcuts", symbol: "keyboard", ShortcutsSettingsView(shortcutStore: shortcutStore)))

        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.title = "todoBar Settings"
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.center()
        self.init(window: window)
    }

    private static func tab(_ label: String, symbol: String, _ view: some View) -> NSTabViewItem {
        let hosting = NSHostingController(rootView: view)
        // Lets the window resize to each tab's size when switching tabs.
        hosting.sizingOptions = .preferredContentSize
        let item = NSTabViewItem(viewController: hosting)
        item.label = label
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        return item
    }
}
