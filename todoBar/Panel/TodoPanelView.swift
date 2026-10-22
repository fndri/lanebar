import SwiftUI

struct TodoPanelView: View {
    @ObservedObject var store: TodoStore
    /// A lane's content height changed (rows added/removed/wrapped, tab switched): refit the panel.
    let onContentHeightChange: () -> Void

    @FocusState private var focusedList: Lane?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            TabBarView(store: store)

            LaneView(title: "Now", lane: .now, tabIndex: store.activeTabIndex, store: store, focus: $focusedList,
                     onContentHeightChange: onContentHeightChange)

            LaneView(title: "Next", lane: .next, tabIndex: store.activeTabIndex, store: store, focus: $focusedList,
                     onContentHeightChange: onContentHeightChange)
        }
        .padding(.bottom, Theme.panelBottomPadding)
        .frame(width: Theme.panelWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background {
            VisualEffectBackground(material: .popover)
            if colorScheme == .light {
                Theme.lightPanelTint.opacity(Theme.lightPanelTintOpacity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.panelCornerRadius, style: .continuous))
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
        // Once a text field closes, hand keyboard focus back to the lane's List. While a tab is
        // renamed the Lists must let go of focus, or the List rebuilt by the new tab re-takes it.
        // (Releasing it for new rows / item edits too made their own focus flaky.)
        .onChange(of: store.isEditingText) { _, editing in
            if !editing {
                focusedList = store.focusedLane
            } else if store.renamingTabID != nil {
                focusedList = nil
            }
        }
    }
}
