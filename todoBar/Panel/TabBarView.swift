import SwiftUI

struct TabBarView: View {
    @ObservedObject var store: TodoStore

    @State private var renameText: String = ""
    @State private var tabPendingDelete: TodoTab?
    @FocusState private var renameFieldFocused: Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(store.data.tabs) { tab in
                tabButton(for: tab)
            }

            if store.data.tabs.count < TodoStore.maxTabCount {
                Button(action: { store.addTab() }) {
                    Image(systemName: "plus")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 6)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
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
    private func tabButton(for tab: TodoTab) -> some View {
        let isActive = store.data.tabs.firstIndex(where: { $0.id == tab.id }) == store.activeTabIndex
        let isRenaming = store.renamingTabID == tab.id

        Group {
            if isRenaming {
                TextField("", text: $renameText)
                    .textFieldStyle(.plain)
                    .focused($renameFieldFocused)
                    .onAppear {
                        renameText = tab.name
                        renameFieldFocused = true
                    }
                    .onSubmit {
                        store.renameTab(id: tab.id, newName: renameText)
                    }
                    .frame(minWidth: 50)
            } else {
                Text(tab.name)
                    .lineLimit(1)
                    .onTapGesture(count: 2) {
                        store.renamingTabID = tab.id
                    }
                    .onTapGesture {
                        if let idx = store.data.tabs.firstIndex(where: { $0.id == tab.id }) {
                            store.setActiveTab(index: idx)
                        }
                    }
                    .contextMenu {
                        Button("Rename") {
                            store.renamingTabID = tab.id
                        }
                        Button("Delete") {
                            requestDelete(tab)
                        }
                        .disabled(store.data.tabs.count <= 1)
                    }
            }
        }
        .font(.subheadline)
        .fontWeight(isActive ? .semibold : .regular)
        .foregroundStyle(isActive ? Color.primary : Color.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(isActive ? Color.primary.opacity(0.08) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func requestDelete(_ tab: TodoTab) {
        let hasItems = !tab.nowItems.isEmpty || !tab.ltrItems.isEmpty
        if hasItems {
            tabPendingDelete = tab
        } else {
            store.deleteTab(id: tab.id)
        }
    }
}
