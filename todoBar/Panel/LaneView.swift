import SwiftUI

struct LaneView: View {
    let title: String
    let lane: Lane
    let items: [TodoItem]
    var focusedLane: FocusState<Lane?>.Binding
    let onAdd: (String) -> Void
    let onToggle: (UUID) -> Void
    let onDelete: (UUID) -> Void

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
                .focused(focusedLane, equals: lane)
                .onSubmit {
                    onAdd(newItemText)
                    newItemText = ""
                }

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(items) { item in
                        TodoRowView(item: item, onToggle: { onToggle(item.id) }, onDelete: { onDelete(item.id) })
                    }
                }
                .padding(.horizontal, 8)
            }
        }
        .padding(.bottom, 8)
        .frame(maxHeight: .infinity)
    }
}
