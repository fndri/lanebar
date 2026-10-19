import AppKit
import SwiftUI

extension Notification.Name {
    static let todoPanelDidOpen = Notification.Name("todoPanelDidOpen")
}

final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class TodoPanelController: NSObject {
    private let store: TodoStore
    private lazy var panel: KeyablePanel = makePanel()
    private var outsideClickMonitor: Any?
    private weak var statusButton: NSStatusBarButton?

    init(store: TodoStore) {
        self.store = store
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
        panel.orderOut(nil)
    }

    private func show(relativeTo button: NSStatusBarButton) {
        statusButton = button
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
        let rootView = TodoPanelView(store: store)
        let hosting = NSHostingController(rootView: rootView)
        let panel = KeyablePanel(contentViewController: hosting)
        panel.styleMask = [.nonactivatingPanel, .borderless]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.setContentSize(NSSize(width: 320, height: 440))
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
