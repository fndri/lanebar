import SwiftUI
import os

struct LaneView: View {
    let title: String
    let lane: Lane
    let tabIndex: Int
    @ObservedObject var store: TodoStore
    @Environment(\.colorScheme) private var colorScheme

    private var laneColor: Color { Theme.color(for: lane, colorScheme: colorScheme) }
    private var isFocused: Bool { store.focusedLane == lane }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.laneHeaderSpacing) {
            header
                .padding(.horizontal, Theme.panelPadding)
                .padding(.top, Theme.laneHeaderTopPadding)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.rowSpacing) {
                    rows
                    trailingTapTarget
                }
                .padding(.horizontal, Theme.laneRowHorizontalInset)
                .frame(maxWidth: .infinity, alignment: .leading)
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
        let items = store.items(in: lane, tabIndex: tabIndex)
        let isNewRowHere = store.newRowLane == lane

        if items.isEmpty {
            if isNewRowHere {
                NewRowView(store: store)
            } else {
                addRowButton
            }
        } else {
            ForEach(items) { item in
                TodoRowView(
                    item: item,
                    isSelected: store.selectedID(in: lane) == item.id,
                    isEditing: store.editingItemID == item.id,
                    onSelect: {
                        Logger.input.debug("[click] onSelect lane=\(String(describing: lane), privacy: .public) item=\(item.id, privacy: .public)")
                        store.focusedLane = lane
                        store.setSelectedID(item.id, in: lane)
                    },
                    onToggle: {
                        Logger.input.debug("[click] onToggle lane=\(String(describing: lane), privacy: .public) item=\(item.id, privacy: .public)")
                        store.toggleComplete(itemID: item.id, lane: lane, tabIndex: tabIndex)
                    },
                    onDelete: {
                        Logger.input.debug("[click] onDelete lane=\(String(describing: lane), privacy: .public) item=\(item.id, privacy: .public)")
                        store.deleteItem(itemID: item.id, lane: lane, tabIndex: tabIndex)
                    },
                    onCommitEdit: { newText in
                        store.updateItemText(itemID: item.id, newText: newText, lane: lane, tabIndex: tabIndex)
                        store.editingItemID = nil
                    }
                )
                .id(item.id)

                if isNewRowHere, store.newRowInsertAfterID == item.id {
                    NewRowView(store: store)
                }
            }

            if isNewRowHere, store.newRowInsertAfterID == nil {
                NewRowView(store: store)
            }
        }
    }

    private var addRowButton: some View {
        Button {
            Logger.input.debug("[click] addRowButton lane=\(String(describing: lane), privacy: .public)")
            store.focusedLane = lane
            store.startNewRow(in: lane, afterID: nil)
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
        }
        .buttonStyle(.plain)
    }

    /// A non-overlapping sibling at the END of the list (not a background behind the
    /// rows), so it never competes with a row's own Buttons for the same tap.
    private var trailingTapTarget: some View {
        Button {
            guard store.newRowLane == nil else { return }
            Logger.input.debug("[click] trailingTapTarget lane=\(String(describing: lane), privacy: .public)")
            store.focusedLane = lane
            store.startNewRow(in: lane, afterID: nil)
        } label: {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(minHeight: Theme.laneTrailingTapMinHeight)
        }
        .buttonStyle(.plain)
    }
}
