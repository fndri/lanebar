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
    private var keyDownMonitor: Any?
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
        removeKeyDownMonitor()
        store.clearSelection()
        store.editingItemID = nil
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
        installKeyDownMonitor()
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
        panel.setContentSize(NSSize(width: 320, height: 472))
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

    private func installKeyDownMonitor() {
        removeKeyDownMonitor()
        keyDownMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyDown(event) ?? event
        }
    }

    private func removeKeyDownMonitor() {
        if let monitor = keyDownMonitor {
            NSEvent.removeMonitor(monitor)
            keyDownMonitor = nil
        }
    }

    private func isEditingText() -> Bool {
        panel.firstResponder is NSTextView
    }

    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        guard event.window === panel else { return event }

        let isCommand = event.modifierFlags.contains(.command)
        let lane = store.focusedLane
        let tabIndex = store.activeTabIndex
        let character = event.charactersIgnoringModifiers?.lowercased()

        switch event.keyCode {
        case 53: // Esc
            if store.editingItemID != nil {
                store.editingItemID = nil
            } else if store.renamingTabID != nil {
                store.cancelRenameTab()
            } else {
                close()
            }
            return nil
        case 18 where isCommand: // Cmd+1
            store.setActiveTab(index: 0)
            return nil
        case 19 where isCommand: // Cmd+2
            store.setActiveTab(index: 1)
            return nil
        case 20 where isCommand: // Cmd+3
            store.setActiveTab(index: 2)
            return nil
        case 21 where isCommand: // Cmd+4
            store.setActiveTab(index: 3)
            return nil
        case 33 where isCommand: // Cmd+[
            store.activatePreviousTab()
            return nil
        case 30 where isCommand: // Cmd+]
            store.activateNextTab()
            return nil
        case 125: // Down arrow
            if isCommand {
                store.moveSelectedItem(in: lane, tabIndex: tabIndex, direction: 1)
            } else {
                store.moveSelection(in: lane, tabIndex: tabIndex, delta: 1)
            }
            panel.makeFirstResponder(nil)
            return nil
        case 126: // Up arrow
            if isCommand {
                store.moveSelectedItem(in: lane, tabIndex: tabIndex, direction: -1)
            } else {
                store.moveSelection(in: lane, tabIndex: tabIndex, delta: -1)
            }
            panel.makeFirstResponder(nil)
            return nil
        case 48: // Tab
            store.focusedLane = (lane == .now) ? .ltr : .now
            return nil
        case 51 where isCommand: // Cmd+Delete
            store.deleteSelected(in: lane, tabIndex: tabIndex)
            return nil
        case 49 where !isCommand: // Space
            guard !isEditingText() else { return event }
            store.toggleCompleteSelected(in: lane, tabIndex: tabIndex)
            return nil
        default:
            break
        }

        if isCommand, character == "m" {
            store.moveSelectedToOtherLane(from: lane, tabIndex: tabIndex)
            return nil
        }

        if isCommand, event.modifierFlags.contains(.shift), character == "c" {
            copyCurrentTabAsMarkdown(tabIndex: tabIndex)
            return nil
        }

        if !isCommand, character == "e" {
            guard !isEditingText() else { return event }
            store.startEditingSelected(in: lane)
            return nil
        }

        return event
    }

    private func copyCurrentTabAsMarkdown(tabIndex: Int) {
        guard store.data.tabs.indices.contains(tabIndex) else { return }
        let markdown = MarkdownExporter.markdown(for: store.data.tabs[tabIndex])
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(markdown, forType: .string)
    }
}
