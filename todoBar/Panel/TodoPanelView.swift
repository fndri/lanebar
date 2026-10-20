import SwiftUI

struct TodoPanelView: View {
    @ObservedObject var store: TodoStore

    var body: some View {
        VStack(spacing: 0) {
            TabBarView(store: store)

            LaneView(title: "Now", lane: .now, tabIndex: store.activeTabIndex, store: store)

            Divider()

            LaneView(title: "Ltr", lane: .ltr, tabIndex: store.activeTabIndex, store: store)
        }
        .frame(width: Theme.panelWidth, height: Theme.panelHeight)
        .background(VisualEffectBackground(material: .popover))
        .clipShape(RoundedRectangle(cornerRadius: Theme.panelCornerRadius, style: .continuous))
        .onReceive(NotificationCenter.default.publisher(for: .todoPanelDidOpen)) { _ in
            store.clearSelection()
            store.focusedLane = .now
        }
    }
}
