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
    private let shortcutStore: ShortcutStore
    private lazy var panel: KeyablePanel = makePanel()
    private var outsideClickMonitor: Any?
    private var keyDownMonitor: Any?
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

    /// Actions that must still fire while a text field is being edited, regardless of
    /// what key they're bound to: list navigation out of the add-item field, switching
    /// which field is focused, submitting the add-item field, and the cancel/close gesture.
    private static let alwaysActiveWhileEditingText: Set<ShortcutAction> = [
        .moveSelectionUp, .moveSelectionDown, .switchLaneFocus, .addItem, .closePanel
    ]

    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        guard event.window === panel else { return event }
        guard let action = shortcutStore.action(matching: event) else { return event }

        // A binding with no Cmd/Ctrl/Option can type a character (or, for Shift+key,
        // an uppercase one), so — unless the action is one of the exceptions above —
        // it must not fire while a text field is actively being edited. A binding that
        // includes Cmd/Ctrl/Option never conflicts with typing, so it always fires.
        let hasSafeModifier = !event.modifierFlags.intersection([.command, .control, .option]).isEmpty
        if !hasSafeModifier, isEditingText(), !Self.alwaysActiveWhileEditingText.contains(action) {
            return event
        }

        let lane = store.focusedLane
        let tabIndex = store.activeTabIndex

        switch action {
        case .closePanel:
            // Always active, even while editing/renaming, since it's also the cancel gesture.
            if store.editingItemID != nil {
                store.editingItemID = nil
            } else if store.renamingTabID != nil {
                store.cancelRenameTab()
            } else {
                close()
            }
            return nil
        case .addItem:
            // Only the add-item field (not an item edit or tab rename) owns this action.
            guard isEditingText(), store.editingItemID == nil, store.renamingTabID == nil else { return event }
            store.submitCurrentInput(tabIndex: tabIndex)
            return nil
        case .moveSelectionDown:
            store.moveSelection(in: lane, tabIndex: tabIndex, delta: 1)
            panel.makeFirstResponder(nil)
            return nil
        case .moveSelectionUp:
            store.moveSelection(in: lane, tabIndex: tabIndex, delta: -1)
            panel.makeFirstResponder(nil)
            return nil
        case .switchLaneFocus:
            store.focusedLane = (lane == .now) ? .ltr : .now
            return nil
        case .moveToOtherLane:
            store.moveSelectedToOtherLane(from: lane, tabIndex: tabIndex)
            return nil
        case .toggleComplete:
            store.toggleCompleteSelected(in: lane, tabIndex: tabIndex)
            return nil
        case .edit:
            store.startEditingSelected(in: lane)
            return nil
        case .delete:
            store.deleteSelected(in: lane, tabIndex: tabIndex)
            return nil
        case .reorderUp:
            store.moveSelectedItem(in: lane, tabIndex: tabIndex, direction: -1)
            panel.makeFirstResponder(nil)
            return nil
        case .reorderDown:
            store.moveSelectedItem(in: lane, tabIndex: tabIndex, direction: 1)
            panel.makeFirstResponder(nil)
            return nil
        case .switchTab1:
            store.setActiveTab(index: 0)
            return nil
        case .switchTab2:
            store.setActiveTab(index: 1)
            return nil
        case .switchTab3:
            store.setActiveTab(index: 2)
            return nil
        case .switchTab4:
            store.setActiveTab(index: 3)
            return nil
        case .previousTab:
            store.activatePreviousTab()
            return nil
        case .nextTab:
            store.activateNextTab()
            return nil
        case .copyMarkdown:
            copyCurrentTabAsMarkdown(tabIndex: tabIndex)
            return nil
        }
    }

    private func copyCurrentTabAsMarkdown(tabIndex: Int) {
        guard store.data.tabs.indices.contains(tabIndex) else { return }
        let markdown = MarkdownExporter.markdown(for: store.data.tabs[tabIndex])
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(markdown, forType: .string)
    }
}
