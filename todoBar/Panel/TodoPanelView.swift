import AppKit
import os
import SwiftUI

struct TodoPanelView: View {
    @ObservedObject var store: TodoStore
    let shortcutStore: ShortcutStore
    let onClose: () -> Void

    @FocusState private var focusedList: Lane?

    var body: some View {
        VStack(spacing: 0) {
            TabBarView(store: store)

            LaneView(title: "Now", lane: .now, tabIndex: store.activeTabIndex, store: store, focus: $focusedList)

            Divider()

            LaneView(title: "Ltr", lane: .ltr, tabIndex: store.activeTabIndex, store: store, focus: $focusedList)
        }
        .frame(width: Theme.panelWidth, height: Theme.panelHeight)
        .background(VisualEffectBackground(material: .popover))
        .clipShape(RoundedRectangle(cornerRadius: Theme.panelCornerRadius, style: .continuous))
        .onKeyPress(phases: [.down, .repeat]) { _ in handleKeyPress() }
        .onReceive(NotificationCenter.default.publisher(for: .todoPanelDidOpen)) { _ in
            store.clearSelection()
            store.focusedLane = .now
            focusedList = .now
        }
        // The focused List owns native click-to-focus; store.focusedLane drives Tab/⌘M/tab switches.
        .onChange(of: focusedList) { _, lane in
            if let lane { store.focusedLane = lane }
        }
        .onChange(of: store.focusedLane) { _, lane in
            if !store.isEditingText { focusedList = lane }
        }
        // Once a text field closes, hand keyboard focus back to the lane's List.
        .onChange(of: store.isEditingText) { _, editing in
            if !editing { focusedList = store.focusedLane }
        }
    }

    /// Runs before the List / text field sees the key, so returning .handled overrides native behavior.
    private func handleKeyPress() -> KeyPress.Result {
        // Bindings are stored as key codes, so match against the underlying NSEvent.
        guard let event = NSApp.currentEvent, event.type == .keyDown,
              let action = shortcutStore.action(matching: event) else { return .ignored }
        let textView = event.window?.firstResponder as? NSTextView
        Logger.input.debug("[key] action=\(String(describing: action), privacy: .public) inTextField=\(textView != nil, privacy: .public) \(store.debugSnapshot(), privacy: .public)")

        // Never act mid-IME-composition (e.g. Korean) — the key belongs to the input method.
        if textView?.hasMarkedText() == true { return .ignored }
        let hasCommandModifier = !event.modifierFlags.intersection([.command, .control, .option]).isEmpty
        guard TodoStore.shortcutFires(action, hasCommandModifier: hasCommandModifier, isEditingText: textView != nil) else {
            return .ignored
        }

        switch action {
        case .closePanel:
            if !store.cancelCurrentEntry() { onClose() }
            return .handled
        case .copyMarkdown:
            copyCurrentTabAsMarkdown()
            return .handled
        default:
            return store.perform(action) ? .handled : .ignored
        }
    }

    private func copyCurrentTabAsMarkdown() {
        guard store.data.tabs.indices.contains(store.activeTabIndex) else { return }
        let markdown = MarkdownExporter.markdown(for: store.data.tabs[store.activeTabIndex])
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(markdown, forType: .string)
    }
}
