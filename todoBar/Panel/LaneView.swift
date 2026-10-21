import SwiftUI

struct LaneView: View {
    let title: String
    let lane: Lane
    let tabIndex: Int
    @ObservedObject var store: TodoStore
    var focus: FocusState<Lane?>.Binding
    let onContentHeightChange: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var laneColor: Color { Theme.color(for: lane, colorScheme: colorScheme) }
    private var isFocused: Bool { store.focusedLane == lane }
    private let rowInset = Theme.laneRowHorizontalInset - Theme.listBuiltInRowInset

    /// The List writes its selection while SwiftUI is mid-update, so it goes into view state
    /// and reaches the store via onChange — writing the store directly warned
    /// "Publishing changes from within view updates".
    @State private var listSelection: UUID?

    /// The List's row height as measured from its table. A List has no intrinsic height, so the
    /// lane sizes it from this.
    @State private var measuredContentHeight: CGFloat?

    /// Until the table has been measured: one minimum-height row each, plus the trailing tap target.
    private var contentHeight: CGFloat {
        if let measuredContentHeight { return measuredContentHeight }
        let rowCount = store.rows(in: lane, tabIndex: tabIndex).count
        let rows = CGFloat(max(rowCount, 1)) * (Theme.rowMinHeight + Theme.rowSpacing)
        return rowCount == 0 ? rows : rows + Theme.laneTrailingTapMinHeight + Theme.rowSpacing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.laneHeaderSpacing) {
            header
                .padding(.horizontal, Theme.panelPadding)
                .padding(.top, Theme.laneHeaderTopPadding)

            ScrollViewReader { proxy in
                List(selection: $listSelection) {
                    Group {
                        rows
                        // An empty lane has its "Add to …" row instead, so the panel's minimum
                        // is just the headers and those rows.
                        if !store.rows(in: lane, tabIndex: tabIndex).isEmpty {
                            trailingTapTarget
                                .selectionDisabled()
                        }
                    }
                    .listRowInsets(EdgeInsets(
                        top: Theme.rowSpacing / 2, leading: rowInset,
                        bottom: Theme.rowSpacing / 2, trailing: rowInset
                    ))
                    .listRowSeparator(.hidden)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(TableContentHeightReader { measuredContentHeight = $0 })
                // Sized to its rows (the panel follows this ideal height); squeezed down to one row
                // when the panel hits its maximum, and then the List scrolls.
                .frame(
                    minHeight: min(contentHeight, Theme.rowMinHeight + Theme.rowSpacing),
                    idealHeight: contentHeight,
                    maxHeight: contentHeight
                )
                // Runs after the update, so the panel's ideal size already includes the new height.
                .onChange(of: contentHeight) { _, _ in onContentHeightChange() }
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
        }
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
                    editingText: $store.editText,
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
