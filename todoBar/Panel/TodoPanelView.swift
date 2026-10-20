import SwiftUI

struct TodoPanelView: View {
    @ObservedObject var store: TodoStore
    @FocusState private var fieldFocus: Lane?

    private let tabIndex = 0

    var body: some View {
        VStack(spacing: 0) {
            LaneView(title: "Now", lane: .now, tabIndex: tabIndex, store: store, fieldFocus: $fieldFocus)

            Divider()

            LaneView(title: "Ltr", lane: .ltr, tabIndex: tabIndex, store: store, fieldFocus: $fieldFocus)
        }
        .frame(width: 320, height: 440)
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
