import SwiftUI

struct TabBarView: View {
    @ObservedObject var store: TodoStore

    @FocusState private var renameFieldFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            TabRow {
                ForEach(store.data.tabs) { tab in
                    tabSegment(for: tab)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if store.data.tabs.count < TodoStore.maxTabCount {
                Button(action: store.addTab) {
                    Image(systemName: "plus")
                        .font(.system(size: Theme.tabAddFontSize))
                        .foregroundStyle(Theme.muted)
                        .frame(width: Theme.tabAddWidth, alignment: .trailing)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New Tab")
            }
        }
        .frame(height: Theme.tabBarHeight)
        .overlayPreferenceValue(ActiveTabBounds.self) { bounds in
            GeometryReader { geometry in
                if let bounds { activeLine(under: geometry[bounds]) }
            }
        }
        .padding(.horizontal, Theme.panelPadding)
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

    private func tabSegment(for tab: TodoTab) -> some View {
        let isActive = store.data.tabs.firstIndex(where: { $0.id == tab.id }) == store.activeTabIndex
        let isRenaming = store.renamingTabID == tab.id
        let unfinishedCount = tab.nowItems.filter { !$0.isDone }.count + tab.nextItems.filter { !$0.isDone }.count

        // Sets the tab's width. Always semibold, so switching never moves the tabs beside it.
        return label(isRenaming ? store.renameText : tab.name, count: isRenaming ? 0 : unfinishedCount, isActive: true)
            .padding(.horizontal, Theme.tabPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .hidden()
            .overlay {
                if isRenaming {
                    TextField("", text: $store.renameText)
                        .textFieldStyle(.plain)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.ink)
                        .padding(.vertical, Theme.tabRenameVerticalPadding)
                        .padding(.horizontal, Theme.tabPadding)
                        .background(Theme.selection, in: RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous))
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
                    label(tab.name, count: unfinishedCount, isActive: isActive)
                        .foregroundStyle(isActive ? Theme.ink : Theme.muted)
                        // The count changes at once, also while a deleted row animates away.
                        .transaction { $0.animation = nil }
                        .padding(.horizontal, Theme.tabPadding)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
            .font(.system(size: Theme.tabFontSize))
            .anchorPreference(key: ActiveTabBounds.self, value: .bounds) { isActive ? $0 : nil }
    }

    private func label(_ name: String, count: Int, isActive: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.tabCountSpacing) {
            Text(name)
                .fontWeight(isActive ? .semibold : .medium)
                .lineLimit(1)
            if count > 0 {
                Text("\(count)")
                    .font(.system(size: Theme.tabCountFontSize, weight: .medium))
                    .fixedSize()
            }
        }
    }

    /// One line for all tabs, so it slides from tab to tab.
    private func activeLine(under tab: CGRect) -> some View {
        Capsule()
            .fill(Theme.accent)
            .frame(width: tab.width, height: Theme.tabLineThickness)
            .offset(x: tab.minX, y: Theme.tabBarHeight - Theme.tabLineThickness / 2)
            .animation(reduceMotion ? nil : Theme.focusChange, value: store.activeTabIndex)
            .allowsHitTesting(false)
    }
}

private struct ActiveTabBounds: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}
