import AppKit
import SwiftUI

extension Notification.Name {
    static let todoPanelDidOpen = Notification.Name("todoPanelDidOpen")
}

final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Wraps the SwiftUI hosting view so the panel's very first click (right after it
/// opens) is delivered to the control under the cursor instead of being consumed
/// just to make the panel key.
final class FirstMouseContainerView: NSView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class TodoPanelController: NSObject {
    private let store: TodoStore
    private let shortcutStore: ShortcutStore
    private lazy var panel: KeyablePanel = makePanel()
    private var outsideClickMonitor: Any?
    private weak var statusButton: NSStatusBarButton?

    init(store: TodoStore, shortcutStore: ShortcutStore) {
        self.store = store
        self.shortcutStore = shortcutStore
        super.init()
    }

    func toggle(relativeTo button: NSStatusBarButton) {
        if panel.isVisible {
            close()
        } else {
            show(relativeTo: button)
        }
    }

    func close() {
        removeOutsideClickMonitor()
        store.clearSelection()
        store.editingItemID = nil
        store.discardNewRow()
        panel.orderOut(nil)
    }

    private func show(relativeTo button: NSStatusBarButton) {
        statusButton = button
        store.clearSelection()
        positionPanel(relativeTo: button)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .todoPanelDidOpen, object: nil)
        installOutsideClickMonitor()
    }

    private func positionPanel(relativeTo button: NSStatusBarButton) {
        guard let buttonWindow = button.window else { return }
        let buttonFrame = buttonWindow.convertToScreen(button.frame)
        let panelSize = panel.frame.size
        let x = buttonFrame.midX - panelSize.width / 2
        let y = buttonFrame.minY - panelSize.height
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func makePanel() -> KeyablePanel {
        let rootView = TodoPanelView(store: store, shortcutStore: shortcutStore) { [weak self] in self?.close() }
        let hosting = NSHostingController(rootView: rootView)
        let panel = KeyablePanel(contentViewController: hosting)

        let container = FirstMouseContainerView(frame: hosting.view.bounds)
        container.autoresizingMask = [.width, .height]
        hosting.view.frame = container.bounds
        hosting.view.autoresizingMask = [.width, .height]
        container.addSubview(hosting.view)
        panel.contentView = container

        panel.styleMask = [.nonactivatingPanel, .borderless]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.setContentSize(NSSize(width: Theme.panelWidth, height: Theme.panelHeight))
        return panel
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, !self.isClickOnStatusButton() else { return }
            self.close()
        }
    }

    private func removeOutsideClickMonitor() {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
    }

    private func isClickOnStatusButton() -> Bool {
        guard let button = statusButton, let buttonWindow = button.window else { return false }
        let buttonFrameOnScreen = buttonWindow.convertToScreen(button.frame)
        return buttonFrameOnScreen.contains(NSEvent.mouseLocation)
    }
}
