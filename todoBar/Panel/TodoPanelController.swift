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
    private var keyMonitor: Any?
    /// Held directly: replacing the panel's contentView (for first-mouse) sets its
    /// contentViewController to nil, so it can't be reached through the panel.
    private var hosting: NSHostingController<TodoPanelView>?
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
        removeKeyMonitor()
        store.resetForPanelClose()
        panel.orderOut(nil)
    }

    private func show(relativeTo button: NSStatusBarButton) {
        statusButton = button
        store.clearSelection()
        fitHeightToContent()
        positionPanel(relativeTo: button)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .todoPanelDidOpen, object: nil)
        installOutsideClickMonitor()
        installKeyMonitor()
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
        let rootView = TodoPanelView(store: store) { [weak self] in self?.fitHeightToContent() }
        let hosting = NSHostingController(rootView: rootView)
        // No sizingOptions: with .preferredContentSize the hosting controller resizes the window
        // itself, bottom edge fixed, fighting the top-anchored fit below.
        self.hosting = hosting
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
        panel.setContentSize(NSSize(width: Theme.panelWidth, height: hosting.view.fittingSize.height))
        return panel
    }

    /// Fits the panel's height to its content, capped at a share of the screen (the lanes scroll
    /// past that). Only the bottom edge moves; the top stays under the menu bar icon.
    private func fitHeightToContent() {
        // fittingSize is the SwiftUI ideal size: tab bar + headers + each lane's measured rows.
        guard let content = hosting?.view.fittingSize,
              let screen = panel.screen ?? statusButton?.window?.screen ?? NSScreen.main else { return }
        let height = min(content.height, screen.visibleFrame.height * Theme.panelMaxScreenFraction).rounded()
        let frame = panel.frame
        guard height > 0, abs(frame.height - height) >= 1 else { return }
        panel.setFrame(NSRect(x: frame.minX, y: frame.maxY - height, width: frame.width, height: height), display: true)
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

    // MARK: - Keyboard

    /// Panel shortcuts are handled here, during AppKit event dispatch, rather than in SwiftUI's
    /// .onKeyPress — that runs inside a view update, so every store change it made warned
    /// "Publishing changes from within view updates". Runs before the List / text field sees
    /// the key; returning nil swallows it so the List doesn't also act on it.
    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            return self.handleKeyDown(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    /// Returns true when the key was handled and must not reach the List / text field.
    private func handleKeyDown(_ event: NSEvent) -> Bool {
        guard let action = shortcutStore.action(matching: event) else { return false }
        let textView = panel.firstResponder as? NSTextView
        Logger.input.debug("[key] action=\(String(describing: action), privacy: .public) inTextField=\(textView != nil, privacy: .public) \(self.store.debugSnapshot(), privacy: .public)")

        // Never act mid-IME-composition (e.g. Korean) — the key belongs to the input method.
        if textView?.hasMarkedText() == true { return false }
        let hasCommandModifier = !event.modifierFlags.intersection([.command, .control, .option]).isEmpty
        guard TodoStore.shortcutFires(action, hasCommandModifier: hasCommandModifier, isEditingText: textView != nil) else {
            return false
        }

        switch action {
        case .closePanel:
            if !store.cancelCurrentEntry() { close() }
            return true
        case .copyMarkdown:
            copyCurrentTabAsMarkdown()
            return true
        default:
            return store.perform(action)
        }
    }

    private func copyCurrentTabAsMarkdown() {
        guard store.data.tabs.indices.contains(store.activeTabIndex) else { return }
        let markdown = MarkdownExporter.markdown(for: store.data.tabs[store.activeTabIndex])
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(markdown, forType: .string)
    }
}
