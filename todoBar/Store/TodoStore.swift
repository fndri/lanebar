import Combine
import Foundation

// Explicit, so it stays main-actor even if the target's default actor isolation changes.
@MainActor
final class TodoStore: ObservableObject {
    @Published private(set) var data: AppData

    /// Only one item is selected in the whole panel: the lane being left loses its selection.
    @Published var focusedLane: Lane = .now {
        didSet { if focusedLane != oldValue { setSelectedID(nil, in: oldValue) } }
    }
    @Published var selectedNowID: UUID?
    @Published var selectedNextID: UUID?
    @Published var editingItemID: UUID?
    @Published var renamingTabID: UUID?
    /// A tab with items waiting for the delete confirmation alert.
    @Published var tabPendingDeleteID: UUID?
    @Published var newRowLane: Lane?
    @Published var newRowInsertAfterID: UUID?
    @Published var newRowText: String = ""
    /// Held here (like newRowText) so the rename field is created already showing the name —
    /// set any later and select-all would run on an empty or stale field.
    @Published var renameText: String = ""
    /// Held here so the store can save an open item edit when something else (⌘T) ends it.
    @Published var editText: String = ""
    /// Fresh per new-row session (stable across continuous-entry commits), so the List
    /// doesn't revive the previous session's row view with its stale focus state.
    private(set) var newRowSessionID = UUID()

    static let maxTabCount = 4
    static let maxUndoCount = 50

    private let save: @MainActor (AppData) throws -> Void
    /// The data as last saved: the snapshot an undoable change pushes before it lands.
    private var lastSaved: AppData
    private var undoStack: [AppData] = []
    private var redoStack: [AppData] = []

    /// data.json is there but couldn't be read: nothing changes or saves until a retry loads it.
    private(set) var isReadOnly = false
    /// A corrupt data.json was set aside for a new list; the right-click menu says so once.
    var startedFreshFromCorrupt = false
    /// The last save failed; the right-click menu offers Retry. Cleared by the next save that works.
    private(set) var saveFailed = false

    // Injectable so tests never touch the real data.json.
    convenience init() {
        self.init(data: .defaultData, save: { try PersistenceManager.save($0) })
        apply(PersistenceManager.load())
    }

    init(data: AppData, save: @escaping @MainActor (AppData) throws -> Void) {
        self.data = data
        self.lastSaved = data
        self.save = save
    }

    /// Takes a load's outcome, at launch and on Retry after a failed read.
    func apply(_ result: PersistenceManager.LoadResult) {
        switch result {
        case .loaded(let loaded):
            data = loaded
        case .startedFresh(let fresh):
            data = fresh
            startedFreshFromCorrupt = true
        case .unreadable:
            break
        }
        isReadOnly = result == .unreadable
        lastSaved = data
        undoStack.removeAll()
        redoStack.removeAll()
        resetEntryState()
    }

    var activeTabIndex: Int {
        data.tabs.indices.contains(data.activeTabIndex) ? data.activeTabIndex : 0
    }

    func items(in lane: Lane, tabIndex: Int) -> [TodoItem] {
        guard data.tabs.indices.contains(tabIndex) else { return [] }
        switch lane {
        case .now: return data.tabs[tabIndex].nowItems
        case .next: return data.tabs[tabIndex].nextItems
        }
    }

    func selectedID(in lane: Lane) -> UUID? {
        switch lane {
        case .now: return selectedNowID
        case .next: return selectedNextID
        }
    }

    func setSelectedID(_ id: UUID?, in lane: Lane) {
        switch lane {
        case .now: selectedNowID = id
        case .next: selectedNextID = id
        }
    }

    /// The lane's List changed its selection (a click on a row).
    func selectFromList(_ id: UUID?, in lane: Lane) {
        guard id != selectedID(in: lane) else { return }
        setSelectedID(id, in: lane)
        if id != nil { focusedLane = lane }
    }

    func clearSelection() {
        selectedNowID = nil
        selectedNextID = nil
    }

    // MARK: - New-row entry (replaces the always-visible input field)

    func startNewRow(in lane: Lane, afterID: UUID?) {
        guard !isReadOnly else { return }
        // One text entry at a time: a lingering rename would also make Return skip this row.
        renamingTabID = nil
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

    /// Focus left the new row (a click elsewhere): saved if it has text, discarded if empty.
    /// `session` stops a row view that was just replaced from finishing its replacement.
    func finishNewRow(session: UUID? = nil, tabIndex: Int) {
        guard let lane = newRowLane, session == nil || session == newRowSessionID else { return }
        let trimmed = newRowText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            insertItem(TodoItem(text: trimmed), in: lane, tabIndex: tabIndex, afterID: newRowInsertAfterID)
        }
        discardNewRow()
    }

    /// A click on "Add to …" or a lane's empty space. Buttons don't take focus, so the open
    /// new row is finished here rather than by its focus loss.
    func startNewRowFromClick(in lane: Lane, tabIndex: Int) {
        finishNewRow(tabIndex: tabIndex)
        focusedLane = lane
        startNewRow(in: lane, afterID: nil)
    }

    /// Closing the panel (outside click, hotkey, icon) ends entries like a click elsewhere: a new
    /// row with text is saved (empty: discarded), an item edit is saved, a rename keeps the old name.
    func resetForPanelClose() {
        finishNewRow(tabIndex: activeTabIndex)
        finishItemEdit(tabIndex: activeTabIndex)
        resetEntryState()
    }

    /// Drops any entry in progress unsaved — after a load, they belong to the data that was replaced.
    /// An open delete-tab dialog counts as Cancel, so it can't come back on the next open.
    private func resetEntryState() {
        tabPendingDeleteID = nil
        clearSelection()
        editingItemID = nil
        discardNewRow()
        renamingTabID = nil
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
        case .next:
            if let afterID, let idx = data.tabs[tabIndex].nextItems.firstIndex(where: { $0.id == afterID }) {
                data.tabs[tabIndex].nextItems.insert(item, at: idx + 1)
            } else {
                data.tabs[tabIndex].nextItems.append(item)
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
        case .next:
            if let i = data.tabs[tabIndex].nextItems.firstIndex(where: { $0.id == itemID }) {
                data.tabs[tabIndex].nextItems[i].isDone.toggle()
            }
        }
        persist()
    }

    func deleteItem(itemID: UUID, lane: Lane, tabIndex: Int) {
        guard data.tabs.indices.contains(tabIndex) else { return }
        switch lane {
        case .now:
            data.tabs[tabIndex].nowItems.removeAll { $0.id == itemID }
        case .next:
            data.tabs[tabIndex].nextItems.removeAll { $0.id == itemID }
        }
        persist()
    }

    func hasCompletedItems(tabIndex: Int) -> Bool {
        guard data.tabs.indices.contains(tabIndex) else { return false }
        return data.tabs[tabIndex].nowItems.contains { $0.isDone } || data.tabs[tabIndex].nextItems.contains { $0.isDone }
    }

    func clearCompleted(tabIndex: Int) {
        guard data.tabs.indices.contains(tabIndex) else { return }
        data.tabs[tabIndex].nowItems.removeAll { $0.isDone }
        data.tabs[tabIndex].nextItems.removeAll { $0.isDone }

        if let id = selectedNowID, !data.tabs[tabIndex].nowItems.contains(where: { $0.id == id }) {
            selectedNowID = nil
        }
        if let id = selectedNextID, !data.tabs[tabIndex].nextItems.contains(where: { $0.id == id }) {
            selectedNextID = nil
        }
        if let id = editingItemID,
           !data.tabs[tabIndex].nowItems.contains(where: { $0.id == id }),
           !data.tabs[tabIndex].nextItems.contains(where: { $0.id == id }) {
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
        case .next:
            if let i = data.tabs[tabIndex].nextItems.firstIndex(where: { $0.id == itemID }) {
                data.tabs[tabIndex].nextItems[i].text = trimmed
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
        guard let id = selectedID(in: lane), !isReadOnly else { return }
        editText = items(in: lane, tabIndex: activeTabIndex).first { $0.id == id }?.text ?? ""
        editingItemID = id
    }

    /// Return or focus loss on an item edit: it's saved, and an empty edit deletes the item
    /// (one undo step, so ⌘Z brings it back with its old text).
    func finishItemEdit(tabIndex: Int) {
        guard let id = editingItemID else { return }
        let lane: Lane = items(in: .now, tabIndex: tabIndex).contains { $0.id == id } ? .now : .next
        if editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            deleteItem(itemID: id, lane: lane, tabIndex: tabIndex)
            if selectedID(in: lane) == id { setSelectedID(nil, in: lane) }
        } else {
            updateItemText(itemID: id, newText: editText, lane: lane, tabIndex: tabIndex)
        }
        editingItemID = nil
    }

    func moveSelectedItem(in lane: Lane, tabIndex: Int, direction: Int) {
        guard let id = selectedID(in: lane), data.tabs.indices.contains(tabIndex) else { return }
        switch lane {
        case .now:
            guard let idx = data.tabs[tabIndex].nowItems.firstIndex(where: { $0.id == id }) else { return }
            let newIndex = idx + direction
            guard data.tabs[tabIndex].nowItems.indices.contains(newIndex) else { return }
            data.tabs[tabIndex].nowItems.swapAt(idx, newIndex)
        case .next:
            guard let idx = data.tabs[tabIndex].nextItems.firstIndex(where: { $0.id == id }) else { return }
            let newIndex = idx + direction
            guard data.tabs[tabIndex].nextItems.indices.contains(newIndex) else { return }
            data.tabs[tabIndex].nextItems.swapAt(idx, newIndex)
        }
        persist()
    }

    func moveSelectedToOtherLane(from lane: Lane, tabIndex: Int) {
        guard let id = selectedID(in: lane), data.tabs.indices.contains(tabIndex) else { return }
        let otherLane: Lane = lane == .now ? .next : .now

        switch lane {
        case .now:
            guard let idx = data.tabs[tabIndex].nowItems.firstIndex(where: { $0.id == id }) else { return }
            let item = data.tabs[tabIndex].nowItems.remove(at: idx)
            data.tabs[tabIndex].nextItems.append(item)
        case .next:
            guard let idx = data.tabs[tabIndex].nextItems.firstIndex(where: { $0.id == id }) else { return }
            let item = data.tabs[tabIndex].nextItems.remove(at: idx)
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
        // Same as clicking elsewhere: an open new row with text or item edit is saved first.
        finishNewRow(tabIndex: activeTabIndex)
        finishItemEdit(tabIndex: activeTabIndex)
        let newTab = TodoTab(name: "Untitled")
        data.tabs.append(newTab)
        data.activeTabIndex = data.tabs.count - 1
        clearSelection()
        startRenamingTab(id: newTab.id)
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

    func startRenamingTab(id: UUID) {
        guard let tab = data.tabs.first(where: { $0.id == id }), !isReadOnly else { return }
        renameText = tab.name
        renamingTabID = id
    }

    func cancelRenameTab() {
        renamingTabID = nil
    }

    /// Context menu Delete and ⌘W: an empty tab goes at once, one with items waits for the
    /// confirmation alert, and the last tab stays.
    func requestDeleteTab(id: UUID) {
        guard data.tabs.count > 1, let tab = data.tabs.first(where: { $0.id == id }) else { return }
        if tab.nowItems.isEmpty && tab.nextItems.isEmpty {
            deleteTab(id: id)
        } else {
            tabPendingDeleteID = id
        }
    }

    /// ⌘W: like clicking elsewhere first (a new row with text or an item edit is saved, a
    /// rename keeps the old name), then Delete on the current tab. Nothing at all on the last tab.
    func deleteCurrentTab() {
        guard data.tabs.count > 1 else { return }
        let tabIndex = activeTabIndex
        finishNewRow(tabIndex: tabIndex)
        finishItemEdit(tabIndex: tabIndex)
        cancelRenameTab()
        requestDeleteTab(id: data.tabs[tabIndex].id)
    }

    func deleteTab(id: UUID) {
        guard data.tabs.count > 1, let idx = data.tabs.firstIndex(where: { $0.id == id }) else { return }
        data.tabs.remove(at: idx)
        if renamingTabID == id { renamingTabID = nil }
        // A tab to the left going away shifts the open tab one place left; follow it.
        if idx < data.activeTabIndex { data.activeTabIndex -= 1 }
        data.activeTabIndex = min(data.activeTabIndex, data.tabs.count - 1)
        resetUIStateForTabSwitch()
        persist()
    }

    func setActiveTab(index: Int) {
        guard data.tabs.indices.contains(index), index != data.activeTabIndex else { return }
        data.activeTabIndex = index
        resetUIStateForTabSwitch()
        persist(undoable: false)
    }

    // MARK: - Undo / Redo

    func undo() {
        guard let snapshot = undoStack.popLast() else { return }
        redoStack.append(data)
        restore(snapshot)
    }

    func redo() {
        guard let snapshot = redoStack.popLast() else { return }
        undoStack.append(data)
        restore(snapshot)
    }

    /// Puts a snapshot back and shows what changed: its tab, and the changed item selected.
    private func restore(_ snapshot: AppData) {
        let selected = selectedNowID ?? selectedNextID
        let before = data
        data = snapshot
        editingItemID = nil
        renamingTabID = nil
        discardNewRow()
        clearSelection()
        if let affected = Self.affected(from: before, to: snapshot, selected: selected) {
            data.activeTabIndex = affected.tab
            if let (lane, id) = affected.item {
                focusedLane = lane
                setSelectedID(id, in: lane)
            }
        }
        persist(undoable: false)
    }

    /// The first tab that's new or changed and, in it, an item that's new or changed — else one
    /// that moved within its lane (`selected` if it's among them). Nil when only a tab went away.
    static func affected(from old: AppData, to new: AppData, selected: UUID?) -> (tab: Int, item: (Lane, UUID)?)? {
        guard let tabIndex = new.tabs.firstIndex(where: { tab in old.tabs.first { $0.id == tab.id } != tab }) else { return nil }
        let newTab = new.tabs[tabIndex]
        // A tab that came back as a whole (undone delete) is shown without picking an item.
        guard let oldTab = old.tabs.first(where: { $0.id == newTab.id }) else { return (tabIndex, nil) }
        let lanes: [(Lane, [TodoItem], [TodoItem])] = [(.now, newTab.nowItems, oldTab.nowItems), (.next, newTab.nextItems, oldTab.nextItems)]
        for (lane, newItems, oldItems) in lanes {
            if let item = newItems.first(where: { !oldItems.contains($0) }) { return (tabIndex, (lane, item.id)) }
        }
        for (lane, newItems, oldItems) in lanes {
            let moved = zip(newItems, oldItems).filter { $0.id != $1.id }.map(\.0.id)
            if let id = moved.first(where: { $0 == selected }) ?? moved.first { return (tabIndex, (lane, id)) }
        }
        return (tabIndex, nil)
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
        // Reordering never fires while typing, so its keys (default ⌥↑/⌥↓) keep their text-cursor meaning.
        if isEditingText && (action == .reorderUp || action == .reorderDown) { return false }
        // ⌘Z / ⇧⌘Z in a text field is that field's own text undo.
        if isEditingText && (action == .undo || action == .redo) { return false }
        return hasCommandModifier || !isEditingText || alwaysActiveWhileEditingText.contains(action)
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
            // Leaving the lane ends its new row: saved if it has text, discarded if empty.
            finishNewRow(tabIndex: tabIndex)
            focusedLane = lane == .now ? .next : .now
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
        case .newTab:
            addTab()
        case .deleteTab:
            deleteCurrentTab()
        case .undo:
            undo()
        case .redo:
            redo()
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

    /// Every change is saved through here, so an undoable one pushes the snapshot from before it.
    private func persist(undoable: Bool = true) {
        // Read-only: every change is put back here, the one place they all pass through.
        guard !isReadOnly else {
            data = lastSaved
            return
        }
        if undoable && data != lastSaved {
            undoStack.append(lastSaved)
            if undoStack.count > Self.maxUndoCount { undoStack.removeFirst() }
            redoStack.removeAll()
        }
        lastSaved = data
        do {
            try save(data)
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }

    /// Right-click "Couldn't save — Retry": writes the current data again.
    func retrySave() {
        persist(undoable: false)
    }
}
