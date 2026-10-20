import AppKit
import os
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
    /// what key they're bound to: list navigation out of a row, switching which lane is
    /// focused, saving/continuing a new row, and the cancel/close gesture.
    private static let alwaysActiveWhileEditingText: Set<ShortcutAction> = [
        .moveSelectionUp, .moveSelectionDown, .switchLaneFocus, .newItem, .closePanel
    ]

    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        guard event.window === panel else {
            Logger.input.debug("[keyDown] ignored, event.window=\(String(describing: event.window), privacy: .public) != panel")
            return event
        }
        let action = shortcutStore.action(matching: event)
        Logger.input.debug("[keyDown] keyCode=\(event.keyCode, privacy: .public) mods=\(event.modifierFlags.rawValue, privacy: .public) matchedAction=\(String(describing: action), privacy: .public) firstResponder=\(String(describing: self.panel.firstResponder), privacy: .public) \(self.store.debugSnapshot(), privacy: .public)")
        guard let action else { return event }

        // A binding with no Cmd/Ctrl/Option can type a character (or, for Shift+key,
        // an uppercase one), so — unless the action is one of the exceptions above —
        // it must not fire while a text field is actively being edited. A binding that
        // includes Cmd/Ctrl/Option never conflicts with typing, so it always fires.
        let hasSafeModifier = !event.modifierFlags.intersection([.command, .control, .option]).isEmpty
        if !hasSafeModifier, isEditingText(), !Self.alwaysActiveWhileEditingText.contains(action) {
            Logger.input.debug("[keyDown] suppressed: isEditingText=true, action \(String(describing: action), privacy: .public) not in alwaysActiveWhileEditingText")
            return event
        }

        let lane = store.focusedLane
        let tabIndex = store.activeTabIndex

        switch action {
        case .closePanel:
            // Always active, even while editing/renaming, since it's also the cancel gesture.
            if store.newRowLane != nil {
                store.discardNewRow()
            } else if store.editingItemID != nil {
                store.editingItemID = nil
            } else if store.renamingTabID != nil {
                store.cancelRenameTab()
            } else {
                close()
            }
            return nil
        case .newItem:
            // An existing item's edit field or a tab-rename field owns Enter natively.
            guard store.editingItemID == nil, store.renamingTabID == nil else {
                Logger.input.debug("[keyDown] newItem passthrough: editing or renaming in progress")
                return event
            }
            // Never swallow Enter mid-IME-composition — let it confirm the composition.
            if let textView = panel.firstResponder as? NSTextView, textView.hasMarkedText() {
                Logger.input.debug("[keyDown] newItem passthrough: hasMarkedText (IME composing)")
                return event
            }
            if store.newRowLane != nil {
                Logger.input.debug("[keyDown] newItem -> commitNewRow lane=\(String(describing: lane), privacy: .public) \(self.store.debugSnapshot(), privacy: .public)")
                store.commitNewRow(tabIndex: tabIndex)
            } else {
                let afterID = store.selectedID(in: lane)
                Logger.input.debug("[keyDown] newItem -> startNewRow lane=\(String(describing: lane), privacy: .public) afterID=\(String(describing: afterID), privacy: .public)")
                store.startNewRow(in: lane, afterID: afterID)
            }
            return nil
        case .moveSelectionDown:
            Logger.input.debug("[keyDown] moveSelectionDown lane=\(String(describing: lane), privacy: .public) before=\(String(describing: self.store.selectedID(in: lane)), privacy: .public)")
            store.moveSelection(in: lane, tabIndex: tabIndex, delta: 1)
            panel.makeFirstResponder(nil)
            Logger.input.debug("[keyDown] moveSelectionDown after=\(String(describing: self.store.selectedID(in: lane)), privacy: .public)")
            return nil
        case .moveSelectionUp:
            Logger.input.debug("[keyDown] moveSelectionUp lane=\(String(describing: lane), privacy: .public) before=\(String(describing: self.store.selectedID(in: lane)), privacy: .public)")
            store.moveSelection(in: lane, tabIndex: tabIndex, delta: -1)
            panel.makeFirstResponder(nil)
            Logger.input.debug("[keyDown] moveSelectionUp after=\(String(describing: self.store.selectedID(in: lane)), privacy: .public)")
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
