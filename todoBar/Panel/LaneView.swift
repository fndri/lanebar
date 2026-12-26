import SwiftUI

struct LaneView: View {
    let title: String
    let lane: Lane
    let tabIndex: Int
    @ObservedObject var store: TodoStore
    var focus: FocusState<Lane?>.Binding
    let onContentHeightChange: () -> Void

    private var isFocused: Bool { store.focusedLane == lane }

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
        let rows = CGFloat(max(rowCount, 1)) * Theme.rowMinHeight
        return rowCount == 0 ? rows : rows + Theme.laneTrailingTapMinHeight
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            header

            ScrollViewReader { proxy in
                List(selection: $listSelection) {
                    Group {
                        rows
                        // An empty lane has its "Add to …" row instead, so the panel's minimum
                        // is just the counts and those rows.
                        if !store.rows(in: lane, tabIndex: tabIndex).isEmpty {
                            trailingTapTarget
                                .selectionDisabled()
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                }
                .listStyle(.plain)
                .environment(\.defaultMinListRowHeight, 1)
                .scrollContentBackground(.hidden)
                .background(ListTableWatcher { measuredContentHeight = $0 })
                // Sized to its rows (the panel follows this ideal height); squeezed down to one row
                // when the panel hits its maximum, and then the List scrolls.
                .frame(
                    minHeight: min(contentHeight, Theme.rowMinHeight),
                    idealHeight: contentHeight,
                    maxHeight: contentHeight
                )
                // Runs after the update, so the panel's ideal size already includes the new height.
                .onChange(of: contentHeight) { _, _ in onContentHeightChange() }
                .focused(focus, equals: lane)
                .onChange(of: listSelection) { _, id in store.selectFromList(id, in: lane) }
                .onChange(of: store.selectedID(in: lane), initial: true) { _, id in
                    listSelection = id
                    if let id { proxy.scrollTo(id) }
                }
            }
        }
    }

    private var header: some View {
        let unfinishedCount = store.items(in: lane, tabIndex: tabIndex).filter { !$0.isDone }.count
        return VStack(spacing: Theme.laneNameSpacing) {
            Text("\(unfinishedCount)")
                .font(.system(size: Theme.laneCountFontSize, weight: .medium))
                .monospacedDigit()
                // Three digits or more shrink to fit the column.
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .frame(height: Theme.laneCountHeight)
            Text(title)
                .font(.system(size: Theme.laneNameFontSize, weight: .semibold))
                .fixedSize()
        }
        // Only the focused lane is in the accent color (its lines too): it shows which lane Enter adds to.
        .foregroundStyle(isFocused ? Theme.accent : Theme.muted)
        .animation(Theme.focusChange, value: isFocused)
        // The count changes at once, also while a deleted row animates away.
        .transaction { $0.animation = nil }
        .frame(width: Theme.laneCountWidth)
        .padding(.leading, Theme.panelPadding - Theme.laneCountOutset)
        .padding(.bottom, Theme.sectionSpacing)
        .accessibilityElement(children: .combine)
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
                    isLaneFocused: isFocused,
                    isSelected: store.selectedID(in: lane) == item.id,
                    isEditing: store.editingItemID == item.id,
                    editingText: $store.editText,
                    onToggle: {
                        store.toggleComplete(itemID: item.id, lane: lane, tabIndex: tabIndex)
                    },
                    onDelete: {
                        withAnimation(Theme.removal) { store.deleteItem(itemID: item.id, lane: lane, tabIndex: tabIndex) }
                    },
                    onCommitEdit: { store.finishItemEdit(tabIndex: tabIndex) }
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
            HStack(spacing: 0) {
                Image(systemName: "plus")
                    .font(.system(size: Theme.addRowIconSize, weight: .semibold))
                    .foregroundStyle(isFocused ? Theme.accent : Theme.quietLine)
                    .frame(width: Theme.lineLength, alignment: .leading)
                Text("Add to \(title)")
                    .foregroundStyle(Theme.muted)
            }
            .font(.system(size: Theme.itemFontSize))
            .padding(.leading, Theme.rowPadding)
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
