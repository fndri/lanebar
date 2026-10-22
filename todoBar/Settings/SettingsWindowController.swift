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

    /// Shows Settings, on the General tab unless it's already on screen. When it isn't on screen and the
    /// panel is open, it's placed beside the panel so the two don't overlap (the panel stays open).
    func show(besidePanel panelFrame: NSRect?) {
        guard let window else { return }
        // Every opening starts on General; the last tab isn't remembered.
        if !window.isVisible {
            (window.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex = 0
        }
        // The tab's content size is applied lazily; settle it so the size used below is the real one.
        window.layoutIfNeeded()
        // The panel's screen, not wherever Settings was last: with two displays they can differ.
        if !window.isVisible, let panelFrame,
           let screen = NSScreen.screens.first(where: { $0.frame.intersects(panelFrame) }) ?? NSScreen.main,
           let origin = Self.origin(for: window.frame.size, besidePanel: panelFrame, in: screen.visibleFrame) {
            window.setFrameOrigin(origin)
        }
        showWindow(nil)
        window.makeKeyAndOrderFront(nil)
    }

    /// Left of the panel if it fits, else right of it; top-aligned with it and kept on screen.
    /// Nil when neither side has room (the window stays where it was).
    static func origin(for size: NSSize, besidePanel panel: NSRect, in screen: NSRect) -> NSPoint? {
        let gap = Theme.settingsPanelGap
        let y = max(min(panel.maxY, screen.maxY) - size.height, screen.minY)
        if panel.minX - gap - size.width >= screen.minX {
            return NSPoint(x: panel.minX - gap - size.width, y: y)
        }
        if panel.maxX + gap + size.width <= screen.maxX {
            return NSPoint(x: panel.maxX + gap, y: y)
        }
        return nil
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
