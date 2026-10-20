import SwiftUI

struct LaneView: View {
    let title: String
    let lane: Lane
    let tabIndex: Int
    @ObservedObject var store: TodoStore
    var focus: FocusState<Lane?>.Binding
    @Environment(\.colorScheme) private var colorScheme

    private var laneColor: Color { Theme.color(for: lane, colorScheme: colorScheme) }
    private var isFocused: Bool { store.focusedLane == lane }
    private let rowInset = Theme.laneRowHorizontalInset - Theme.listBuiltInRowInset

    /// The List writes its selection while SwiftUI is mid-update, so it goes into view state
    /// and reaches the store via onChange — writing the store directly warned
    /// "Publishing changes from within view updates".
    @State private var listSelection: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.laneHeaderSpacing) {
            header
                .padding(.horizontal, Theme.panelPadding)
                .padding(.top, Theme.laneHeaderTopPadding)

            ScrollViewReader { proxy in
                List(selection: $listSelection) {
                    Group {
                        rows
                        trailingTapTarget
                            .selectionDisabled()
                    }
                    .listRowInsets(EdgeInsets(
                        top: Theme.rowSpacing / 2, leading: rowInset,
                        bottom: Theme.rowSpacing / 2, trailing: rowInset
                    ))
                    .listRowSeparator(.hidden)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .focused(focus, equals: lane)
                .onChange(of: listSelection) { _, id in
                    guard id != store.selectedID(in: lane) else { return }
                    store.setSelectedID(id, in: lane)
                    if id != nil { store.focusedLane = lane }
                }
                .onChange(of: store.selectedID(in: lane), initial: true) { _, id in
                    listSelection = id
                    if let id { proxy.scrollTo(id) }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(maxHeight: .infinity)
        .padding(.bottom, Theme.laneBottomPadding)
    }

    private var header: some View {
        let items = store.items(in: lane, tabIndex: tabIndex)
        let unfinishedCount = items.filter { !$0.isDone }.count
        return HStack(spacing: Theme.laneHeaderSpacing) {
            Text(title.uppercased())
                .font(.system(size: Theme.laneHeaderFontSize, weight: .semibold))
                .foregroundStyle(laneColor)
            Text("\(unfinishedCount)")
                .font(.system(size: Theme.laneHeaderFontSize))
                .foregroundStyle(laneColor.opacity(Theme.laneHeaderCountOpacity))
            Rectangle()
                .fill(laneColor)
                .frame(height: 1)
        }
        .opacity(isFocused ? 1.0 : Theme.unfocusedLaneOpacity)
    }

    @ViewBuilder
    private var rows: some View {
        let rows = store.rows(in: lane, tabIndex: tabIndex)
        if rows.isEmpty {
            addRowButton
                .selectionDisabled()
        }
        ForEach(rows) { row in
            switch row {
            case .item(let item):
                TodoRowView(
                    item: item,
                    isSelected: store.selectedID(in: lane) == item.id,
                    isEditing: store.editingItemID == item.id,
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
            case .newRow:
                NewRowView(store: store, session: store.newRowSessionID)
                    .id(store.newRowSessionID)
                    .selectionDisabled()
            }
        }
    }

    private var addRowButton: some View {
        Button {
            store.startNewRowFromClick(in: lane, tabIndex: tabIndex)
        } label: {
            HStack(spacing: Theme.rowContentSpacing) {
                Image(systemName: "plus")
                    .foregroundStyle(laneColor)
                Text("Add to \(title)")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .font(.system(size: Theme.itemFontSize))
            .frame(minHeight: Theme.rowMinHeight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The last List row: clicking the empty space below the items starts a new row at the bottom.
    private var trailingTapTarget: some View {
        Button {
            store.startNewRowFromClick(in: lane, tabIndex: tabIndex)
        } label: {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(minHeight: Theme.laneTrailingTapMinHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
