import Combine
import Foundation

final class TodoStore: ObservableObject {
    @Published private(set) var data: AppData

    @Published var focusedLane: Lane = .now
    @Published var selectedNowID: UUID?
    @Published var selectedLtrID: UUID?
    @Published var editingItemID: UUID?
    @Published var renamingTabID: UUID?
    @Published var newRowLane: Lane?
    @Published var newRowInsertAfterID: UUID?
    @Published var newRowText: String = ""
    /// Fresh per new-row session (stable across continuous-entry commits), so the List
    /// doesn't revive the previous session's row view with its stale focus state.
    private(set) var newRowSessionID = UUID()

    static let maxTabCount = 4

    private let save: @MainActor (AppData) -> Void

    // Injectable so tests never touch the real data.json.
    convenience init() {
        self.init(data: PersistenceManager.load(), save: { PersistenceManager.save($0) })
    }

    init(data: AppData, save: @escaping @MainActor (AppData) -> Void) {
        self.data = data
        self.save = save
    }

    // Temporary diagnostic helper; remove once the click/keyboard bugs are confirmed fixed.
    func debugSnapshot() -> String {
        func short(_ id: UUID?) -> String { id.map { String($0.uuidString.prefix(8)) } ?? "nil" }
        return "focusedLane=\(focusedLane) selectedNow=\(short(selectedNowID)) selectedLtr=\(short(selectedLtrID)) " +
            "editing=\(short(editingItemID)) renaming=\(short(renamingTabID)) " +
            "newRowLane=\(newRowLane.map { "\($0)" } ?? "nil") newRowAfter=\(short(newRowInsertAfterID))"
    }

    var activeTabIndex: Int {
        data.tabs.indices.contains(data.activeTabIndex) ? data.activeTabIndex : 0
    }

    func items(in lane: Lane, tabIndex: Int) -> [TodoItem] {
        guard data.tabs.indices.contains(tabIndex) else { return [] }
        switch lane {
        case .now: return data.tabs[tabIndex].nowItems
        case .ltr: return data.tabs[tabIndex].ltrItems
        }
    }

    func selectedID(in lane: Lane) -> UUID? {
        switch lane {
        case .now: return selectedNowID
        case .ltr: return selectedLtrID
        }
    }

    func setSelectedID(_ id: UUID?, in lane: Lane) {
        switch lane {
        case .now: selectedNowID = id
        case .ltr: selectedLtrID = id
        }
    }

    func clearSelection() {
        selectedNowID = nil
        selectedLtrID = nil
    }

    // MARK: - New-row entry (replaces the always-visible input field)

    func startNewRow(in lane: Lane, afterID: UUID?) {
        newRowSessionID = UUID()
        newRowLane = lane
        newRowInsertAfterID = afterID
        newRowText = ""
        setSelectedID(nil, in: lane)
    }

    func commitNewRow(tabIndex: Int) {
        guard let lane = newRowLane else { return }
        let trimmed = newRowText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            endNewRowEntry()
            return
        }
        let newItem = TodoItem(text: trimmed)
        insertItem(newItem, in: lane, tabIndex: tabIndex, afterID: newRowInsertAfterID)
        newRowInsertAfterID = newItem.id
        newRowText = ""
    }

    func endNewRowEntry() {
        if let lane = newRowLane, let lastSavedID = newRowInsertAfterID {
            setSelectedID(lastSavedID, in: lane)
        }
        newRowLane = nil
        newRowInsertAfterID = nil
        newRowText = ""
    }

    func discardNewRow() {
        newRowLane = nil
        newRowInsertAfterID = nil
        newRowText = ""
    }

    private func insertItem(_ item: TodoItem, in lane: Lane, tabIndex: Int, afterID: UUID?) {
        guard data.tabs.indices.contains(tabIndex) else { return }
        switch lane {
        case .now:
            if let afterID, let idx = data.tabs[tabIndex].nowItems.firstIndex(where: { $0.id == afterID }) {
                data.tabs[tabIndex].nowItems.insert(item, at: idx + 1)
            } else {
                data.tabs[tabIndex].nowItems.append(item)
            }
        case .ltr:
            if let afterID, let idx = data.tabs[tabIndex].ltrItems.firstIndex(where: { $0.id == afterID }) {
                data.tabs[tabIndex].ltrItems.insert(item, at: idx + 1)
            } else {
                data.tabs[tabIndex].ltrItems.append(item)
            }
        }
        persist()
    }

    func toggleComplete(itemID: UUID, lane: Lane, tabIndex: Int) {
        guard data.tabs.indices.contains(tabIndex) else { return }
        switch lane {
        case .now:
            if let i = data.tabs[tabIndex].nowItems.firstIndex(where: { $0.id == itemID }) {
                data.tabs[tabIndex].nowItems[i].isDone.toggle()
            }
        case .ltr:
            if let i = data.tabs[tabIndex].ltrItems.firstIndex(where: { $0.id == itemID }) {
                data.tabs[tabIndex].ltrItems[i].isDone.toggle()
            }
        }
        persist()
    }

    func deleteItem(itemID: UUID, lane: Lane, tabIndex: Int) {
        guard data.tabs.indices.contains(tabIndex) else { return }
        switch lane {
        case .now:
            data.tabs[tabIndex].nowItems.removeAll { $0.id == itemID }
        case .ltr:
            data.tabs[tabIndex].ltrItems.removeAll { $0.id == itemID }
        }
        persist()
    }

    func hasCompletedItems(tabIndex: Int) -> Bool {
        guard data.tabs.indices.contains(tabIndex) else { return false }
        return data.tabs[tabIndex].nowItems.contains { $0.isDone } || data.tabs[tabIndex].ltrItems.contains { $0.isDone }
    }

    func clearCompleted(tabIndex: Int) {
        guard data.tabs.indices.contains(tabIndex) else { return }
        data.tabs[tabIndex].nowItems.removeAll { $0.isDone }
        data.tabs[tabIndex].ltrItems.removeAll { $0.isDone }

        if let id = selectedNowID, !data.tabs[tabIndex].nowItems.contains(where: { $0.id == id }) {
            selectedNowID = nil
        }
        if let id = selectedLtrID, !data.tabs[tabIndex].ltrItems.contains(where: { $0.id == id }) {
            selectedLtrID = nil
        }
        if let id = editingItemID,
           !data.tabs[tabIndex].nowItems.contains(where: { $0.id == id }),
           !data.tabs[tabIndex].ltrItems.contains(where: { $0.id == id }) {
            editingItemID = nil
        }

        persist()
    }

    func updateItemText(itemID: UUID, newText: String, lane: Lane, tabIndex: Int) {
        let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, data.tabs.indices.contains(tabIndex) else { return }
        switch lane {
        case .now:
            if let i = data.tabs[tabIndex].nowItems.firstIndex(where: { $0.id == itemID }) {
                data.tabs[tabIndex].nowItems[i].text = trimmed
            }
        case .ltr:
            if let i = data.tabs[tabIndex].ltrItems.firstIndex(where: { $0.id == itemID }) {
                data.tabs[tabIndex].ltrItems[i].text = trimmed
            }
        }
        persist()
    }

    // MARK: - Keyboard-driven selection

    func moveSelection(in lane: Lane, tabIndex: Int, delta: Int) {
        let list = items(in: lane, tabIndex: tabIndex)
        guard !list.isEmpty else {
            setSelectedID(nil, in: lane)
            return
        }
        let currentIndex = selectedID(in: lane).flatMap { id in list.firstIndex { $0.id == id } }
        let newIndex: Int
        if let currentIndex {
            newIndex = min(max(currentIndex + delta, 0), list.count - 1)
        } else {
            newIndex = delta > 0 ? 0 : list.count - 1
        }
        setSelectedID(list[newIndex].id, in: lane)
    }

    func toggleCompleteSelected(in lane: Lane, tabIndex: Int) {
        guard let id = selectedID(in: lane) else { return }
        toggleComplete(itemID: id, lane: lane, tabIndex: tabIndex)
    }

    func deleteSelected(in lane: Lane, tabIndex: Int) {
        guard let id = selectedID(in: lane) else { return }
        deleteItem(itemID: id, lane: lane, tabIndex: tabIndex)
        if editingItemID == id { editingItemID = nil }
        setSelectedID(nil, in: lane)
    }

    func startEditingSelected(in lane: Lane) {
        guard let id = selectedID(in: lane) else { return }
        editingItemID = id
    }

    func moveSelectedItem(in lane: Lane, tabIndex: Int, direction: Int) {
        guard let id = selectedID(in: lane), data.tabs.indices.contains(tabIndex) else { return }
        switch lane {
        case .now:
            guard let idx = data.tabs[tabIndex].nowItems.firstIndex(where: { $0.id == id }) else { return }
            let newIndex = idx + direction
            guard data.tabs[tabIndex].nowItems.indices.contains(newIndex) else { return }
            data.tabs[tabIndex].nowItems.swapAt(idx, newIndex)
        case .ltr:
            guard let idx = data.tabs[tabIndex].ltrItems.firstIndex(where: { $0.id == id }) else { return }
            let newIndex = idx + direction
            guard data.tabs[tabIndex].ltrItems.indices.contains(newIndex) else { return }
            data.tabs[tabIndex].ltrItems.swapAt(idx, newIndex)
        }
        persist()
    }

    func moveSelectedToOtherLane(from lane: Lane, tabIndex: Int) {
        guard let id = selectedID(in: lane), data.tabs.indices.contains(tabIndex) else { return }
        let otherLane: Lane = lane == .now ? .ltr : .now

        switch lane {
        case .now:
            guard let idx = data.tabs[tabIndex].nowItems.firstIndex(where: { $0.id == id }) else { return }
            let item = data.tabs[tabIndex].nowItems.remove(at: idx)
            data.tabs[tabIndex].ltrItems.append(item)
        case .ltr:
            guard let idx = data.tabs[tabIndex].ltrItems.firstIndex(where: { $0.id == id }) else { return }
            let item = data.tabs[tabIndex].ltrItems.remove(at: idx)
            data.tabs[tabIndex].nowItems.append(item)
        }
        persist()

        setSelectedID(nil, in: lane)
        setSelectedID(id, in: otherLane)
        focusedLane = otherLane
    }

    // MARK: - Tabs

    func addTab() {
        guard data.tabs.count < Self.maxTabCount else { return }
        let newTab = TodoTab(name: "Untitled")
        data.tabs.append(newTab)
        data.activeTabIndex = data.tabs.count - 1
        clearSelection()
        editingItemID = nil
        discardNewRow()
        renamingTabID = newTab.id
        persist()
    }

    func renameTab(id: UUID, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        if let idx = data.tabs.firstIndex(where: { $0.id == id }), !trimmed.isEmpty {
            data.tabs[idx].name = trimmed
            persist()
        }
        renamingTabID = nil
    }

    func cancelRenameTab() {
        renamingTabID = nil
    }

    func deleteTab(id: UUID) {
        guard data.tabs.count > 1, let idx = data.tabs.firstIndex(where: { $0.id == id }) else { return }
        data.tabs.remove(at: idx)
        if renamingTabID == id { renamingTabID = nil }
        data.activeTabIndex = min(data.activeTabIndex, data.tabs.count - 1)
        resetUIStateForTabSwitch()
        persist()
    }

    func setActiveTab(index: Int) {
        guard data.tabs.indices.contains(index), index != data.activeTabIndex else { return }
        data.activeTabIndex = index
        resetUIStateForTabSwitch()
        persist()
    }

    func activatePreviousTab() {
        guard !data.tabs.isEmpty else { return }
        setActiveTab(index: (activeTabIndex - 1 + data.tabs.count) % data.tabs.count)
    }

    func activateNextTab() {
        guard !data.tabs.isEmpty else { return }
        setActiveTab(index: (activeTabIndex + 1) % data.tabs.count)
    }

    // MARK: - Lane rows

    /// The lane's items, with the in-progress new row placed after its anchor (or at the bottom).
    func rows(in lane: Lane, tabIndex: Int) -> [LaneRow] {
        var rows = items(in: lane, tabIndex: tabIndex).map(LaneRow.item)
        guard newRowLane == lane else { return rows }
        let anchorIndex = newRowInsertAfterID.flatMap { id in rows.firstIndex { $0.id == id } }
        rows.insert(.newRow, at: anchorIndex.map { $0 + 1 } ?? rows.endIndex)
        return rows
    }

    // MARK: - Shortcut actions

    var isEditingText: Bool {
        newRowLane != nil || editingItemID != nil || renamingTabID != nil
    }

    /// Actions that must still fire while a text field is being edited, regardless of
    /// what key they're bound to: list navigation out of a row, switching which lane is
    /// focused, saving/continuing a new row, and the cancel/close gesture.
    private static let alwaysActiveWhileEditingText: Set<ShortcutAction> = [
        .moveSelectionUp, .moveSelectionDown, .switchLaneFocus, .newItem, .closePanel
    ]

    /// A binding with no Cmd/Ctrl/Option can type a character, so — unless the action is
    /// one of the exceptions above — it must not fire while a text field is being edited.
    static func shortcutFires(_ action: ShortcutAction, hasCommandModifier: Bool, isEditingText: Bool) -> Bool {
        hasCommandModifier || !isEditingText || alwaysActiveWhileEditingText.contains(action)
    }

    /// Runs an in-panel shortcut against the focused lane. Returns false when the key should
    /// pass through instead: an item edit or tab rename field owns Enter, and closePanel /
    /// copyMarkdown are handled by the panel.
    func perform(_ action: ShortcutAction) -> Bool {
        let lane = focusedLane
        let tabIndex = activeTabIndex
        switch action {
        case .newItem:
            guard editingItemID == nil, renamingTabID == nil else { return false }
            if newRowLane != nil {
                commitNewRow(tabIndex: tabIndex)
            } else {
                startNewRow(in: lane, afterID: selectedID(in: lane))
            }
        case .moveSelectionUp, .moveSelectionDown:
            // ↑/↓ always leave a text field: an open new row is discarded, an item edit cancelled.
            discardNewRow()
            editingItemID = nil
            moveSelection(in: lane, tabIndex: tabIndex, delta: action == .moveSelectionDown ? 1 : -1)
        case .switchLaneFocus:
            focusedLane = lane == .now ? .ltr : .now
        case .moveToOtherLane:
            moveSelectedToOtherLane(from: lane, tabIndex: tabIndex)
        case .toggleComplete:
            toggleCompleteSelected(in: lane, tabIndex: tabIndex)
        case .edit:
            startEditingSelected(in: lane)
        case .delete:
            deleteSelected(in: lane, tabIndex: tabIndex)
        case .reorderUp:
            moveSelectedItem(in: lane, tabIndex: tabIndex, direction: -1)
        case .reorderDown:
            moveSelectedItem(in: lane, tabIndex: tabIndex, direction: 1)
        case .switchTab1:
            setActiveTab(index: 0)
        case .switchTab2:
            setActiveTab(index: 1)
        case .switchTab3:
            setActiveTab(index: 2)
        case .switchTab4:
            setActiveTab(index: 3)
        case .previousTab:
            activatePreviousTab()
        case .nextTab:
            activateNextTab()
        case .closePanel, .copyMarkdown:
            return false
        }
        return true
    }

    /// Esc: cancels the innermost entry in progress. Returns false when there was nothing
    /// to cancel, meaning the panel should close.
    func cancelCurrentEntry() -> Bool {
        if newRowLane != nil {
            discardNewRow()
        } else if editingItemID != nil {
            editingItemID = nil
        } else if renamingTabID != nil {
            cancelRenameTab()
        } else {
            return false
        }
        return true
    }

    private func resetUIStateForTabSwitch() {
        clearSelection()
        editingItemID = nil
        discardNewRow()
        focusedLane = .now
    }

    private func persist() {
        save(data)
    }
}
