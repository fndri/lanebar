import SwiftUI

struct LaneView: View {
    let title: String
    let lane: Lane
    let tabIndex: Int
    @ObservedObject var store: TodoStore
    var fieldFocus: FocusState<Lane?>.Binding

    @State private var newItemText: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 10)

            TextField("Add to \(title)…", text: $newItemText)
                .textFieldStyle(.plain)
                .padding(8)
                .background(Color.primary.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .padding(.horizontal, 12)
                .focused(fieldFocus, equals: lane)
                .onSubmit {
                    store.addItem(text: newItemText, lane: lane, tabIndex: tabIndex)
                    newItemText = ""
                }

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(store.items(in: lane, tabIndex: tabIndex)) { item in
                        TodoRowView(
                            item: item,
                            isSelected: store.selectedID(in: lane) == item.id,
                            isEditing: store.editingItemID == item.id,
                            onSelect: {
                                store.focusedLane = lane
                                store.setSelectedID(item.id, in: lane)
                                fieldFocus.wrappedValue = nil
                            },
                            onToggle: {
                                store.toggleComplete(itemID: item.id, lane: lane, tabIndex: tabIndex)
                            },
                            onDelete: {
                                store.deleteItem(itemID: item.id, lane: lane, tabIndex: tabIndex)
                            },
                            onCommitEdit: { newText in
                                store.updateItemText(itemID: item.id, newText: newText, lane: lane, tabIndex: tabIndex)
                                store.editingItemID = nil
                            }
                        )
                        .id(item.id)
                    }
                }
                .padding(.horizontal, 8)
            }
        }
        .padding(.bottom, 8)
        .frame(maxHeight: .infinity)
    }
}
