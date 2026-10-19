import SwiftUI

struct TodoPanelView: View {
    @ObservedObject var store: TodoStore
    @FocusState private var focusedLane: Lane?

    private let tabIndex = 0

    var body: some View {
        VStack(spacing: 0) {
            LaneView(
                title: "Now",
                lane: .now,
                items: store.data.tabs[tabIndex].nowItems,
                focusedLane: $focusedLane,
                onAdd: { text in store.addItem(text: text, lane: .now, tabIndex: tabIndex) },
                onToggle: { id in store.toggleComplete(itemID: id, lane: .now, tabIndex: tabIndex) },
                onDelete: { id in store.deleteItem(itemID: id, lane: .now, tabIndex: tabIndex) }
            )

            Divider()

            LaneView(
                title: "Ltr",
                lane: .ltr,
                items: store.data.tabs[tabIndex].ltrItems,
                focusedLane: $focusedLane,
                onAdd: { text in store.addItem(text: text, lane: .ltr, tabIndex: tabIndex) },
                onToggle: { id in store.toggleComplete(itemID: id, lane: .ltr, tabIndex: tabIndex) },
                onDelete: { id in store.deleteItem(itemID: id, lane: .ltr, tabIndex: tabIndex) }
            )
        }
        .frame(width: 320, height: 440)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onReceive(NotificationCenter.default.publisher(for: .todoPanelDidOpen)) { _ in
            focusedLane = .now
        }
    }
}
