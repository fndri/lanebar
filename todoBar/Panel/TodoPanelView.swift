import SwiftUI

struct TodoPanelView: View {
    @ObservedObject var store: TodoStore

    @FocusState private var focusedList: Lane?

    var body: some View {
        VStack(spacing: 0) {
            TabBarView(store: store)

            LaneView(title: "Now", lane: .now, tabIndex: store.activeTabIndex, store: store, focus: $focusedList)

            Divider()

            LaneView(title: "Next", lane: .next, tabIndex: store.activeTabIndex, store: store, focus: $focusedList)
        }
        .frame(width: Theme.panelWidth, height: Theme.panelHeight)
        .background(VisualEffectBackground(material: .popover))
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
        .onChange(of: store.isEditingText) { _, editing in
            if !editing {
                focusedList = store.focusedLane
            } else if store.renamingTabID != nil {
                focusedList = nil
            }
        }
    }
}
