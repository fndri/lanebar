import SwiftUI
import os

struct TabBarView: View {
    @ObservedObject var store: TodoStore

    @State private var tabPendingDelete: TodoTab?
    @FocusState private var renameFieldFocused: Bool

    var body: some View {
        HStack(spacing: Theme.tabSpacing) {
            ForEach(store.data.tabs) { tab in
                tabSegment(for: tab)
                    .frame(maxWidth: .infinity)
            }

            if store.data.tabs.count < TodoStore.maxTabCount {
                Button(action: {
                    Logger.input.debug("[click] addTab")
                    store.addTab()
                }) {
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
            "Delete \"\(tabPendingDelete?.name ?? "")\"?",
            isPresented: Binding(
                get: { tabPendingDelete != nil },
                set: { if !$0 { tabPendingDelete = nil } }
            )
        ) {
            Button("Delete", role: .destructive) {
                if let tab = tabPendingDelete {
                    store.deleteTab(id: tab.id)
                }
                tabPendingDelete = nil
            }
            Button("Cancel", role: .cancel) {
                tabPendingDelete = nil
            }
        } message: {
            Text("This tab has items. Deleting it cannot be undone.")
        }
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
                    Logger.input.debug("[click] tab select tab=\(tab.name, privacy: .public)")
                    if let idx = store.data.tabs.firstIndex(where: { $0.id == tab.id }) {
                        store.setActiveTab(index: idx)
                    }
                }
                .contextMenu {
                    Button("Rename") {
                        store.startRenamingTab(id: tab.id)
                    }
                    Button("Delete") {
                        requestDelete(tab)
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

    private func requestDelete(_ tab: TodoTab) {
        let hasItems = !tab.nowItems.isEmpty || !tab.nextItems.isEmpty
        if hasItems {
            tabPendingDelete = tab
        } else {
            store.deleteTab(id: tab.id)
        }
    }
}
