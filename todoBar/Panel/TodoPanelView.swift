import SwiftUI

struct TodoPanelView: View {
    @ObservedObject var store: TodoStore
    @FocusState private var fieldFocus: Lane?

    var body: some View {
        VStack(spacing: 0) {
            TabBarView(store: store)

            LaneView(title: "Now", lane: .now, tabIndex: store.activeTabIndex, store: store, fieldFocus: $fieldFocus)

            Divider()

            LaneView(title: "Ltr", lane: .ltr, tabIndex: store.activeTabIndex, store: store, fieldFocus: $fieldFocus)
        }
        .frame(width: 320, height: 472)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onReceive(NotificationCenter.default.publisher(for: .todoPanelDidOpen)) { _ in
            fieldFocus = .now
        }
        .onChange(of: fieldFocus) { newValue in
            if let newValue {
                store.focusedLane = newValue
                store.clearSelection()
            }
        }
        .onChange(of: store.focusedLane) { newValue in
            fieldFocus = newValue
        }
    }
}
