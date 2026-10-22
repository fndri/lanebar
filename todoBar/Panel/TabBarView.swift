import SwiftUI

struct TabBarView: View {
    @ObservedObject var store: TodoStore

    @FocusState private var renameFieldFocused: Bool

    var body: some View {
        HStack(spacing: Theme.tabSpacing) {
            ForEach(store.data.tabs) { tab in
                tabSegment(for: tab)
                    .frame(maxWidth: .infinity)
            }

            if store.data.tabs.count < TodoStore.maxTabCount {
                Button(action: store.addTab) {
                    Image(systemName: "plus")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, Theme.rowHorizontalPadding)
            }
        }
        .padding(.horizontal, Theme.panelPadding)
        .padding(.top, Theme.panelPadding)
        .alert(
            "Delete \"\(store.data.tabs.first { $0.id == store.tabPendingDeleteID }?.name ?? "")\"?",
            isPresented: Binding(
                get: { store.tabPendingDeleteID != nil },
                // SwiftUI calls this during the view update that dismisses the alert, after Delete,
                // Cancel or closing the panel already cleared it; writing nil again would still publish
                // (@Published fires on every set) and warn "Publishing changes from within view updates".
                set: { if !$0, store.tabPendingDeleteID != nil { store.tabPendingDeleteID = nil } }
            )
        ) {
            Button("Delete", role: .destructive) {
                if let id = store.tabPendingDeleteID {
                    store.deleteTab(id: id)
                }
                store.tabPendingDeleteID = nil
            }
            // A destructive button isn't the default on its own; Return should confirm.
            // The alert is a sheet with its own window, so the panel's key monitor never sees these keys.
            .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {
                store.tabPendingDeleteID = nil
            }
        } message: {
            let tab = store.data.tabs.first { $0.id == store.tabPendingDeleteID }
            Text(Self.deleteMessage(itemCount: tab.map { $0.nowItems.count + $0.nextItems.count } ?? 0))
        }
    }

    static func deleteMessage(itemCount: Int) -> String {
        "This tab has \(itemCount) \(itemCount == 1 ? "item" : "items"). You can undo with \(ShortcutAction.undo.defaultCombo.displayString)."
    }

    @ViewBuilder
    private func tabSegment(for tab: TodoTab) -> some View {
        let isActive = store.data.tabs.firstIndex(where: { $0.id == tab.id }) == store.activeTabIndex
        let isRenaming = store.renamingTabID == tab.id
        let unfinishedCount = tab.nowItems.filter { !$0.isDone }.count + tab.nextItems.filter { !$0.isDone }.count

        Group {
            if isRenaming {
                TextField("", text: $store.renameText)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, Theme.tabVerticalPadding)
                    .focused($renameFieldFocused)
                    .background(FocusAndSelectAll())
                    .onSubmit {
                        store.renameTab(id: tab.id, newName: store.renameText)
                    }
                    .onChange(of: renameFieldFocused) { _, focused in
                        if !focused && store.renamingTabID == tab.id {
                            // Clicking elsewhere ends rename and keeps the old name.
                            store.cancelRenameTab()
                        }
                    }
            } else {
                HStack(spacing: Theme.tabSpacing) {
                    Text(tab.name)
                        .lineLimit(1)
                    if unfinishedCount > 0 {
                        Text("\(unfinishedCount)")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, Theme.tabVerticalPadding)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    if let idx = store.data.tabs.firstIndex(where: { $0.id == tab.id }) {
                        store.setActiveTab(index: idx)
                    }
                }
                .contextMenu {
                    Button("Rename") {
                        store.startRenamingTab(id: tab.id)
                    }
                    Button("Delete") {
                        store.requestDeleteTab(id: tab.id)
                    }
                    .disabled(store.data.tabs.count <= 1)
                }
            }
        }
        .font(.system(size: Theme.tabFontSize, weight: isActive ? .semibold : .regular))
        .foregroundStyle(isActive ? Color.primary : Color.secondary)
        .frame(maxWidth: .infinity)
        .background(isActive ? Color.primary.opacity(Theme.tabActiveFillOpacity) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: Theme.selectionCornerRadius, style: .continuous))
    }
}
