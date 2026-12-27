import os
import AppKit
import Carbon.HIToolbox
import Testing
@testable import todoBar

@MainActor
struct TodoStoreTests {
    let a = TodoItem(text: "a")
    let b = TodoItem(text: "b")
    let c = TodoItem(text: "c")

    func makeStore(now: [TodoItem] = [], next: [TodoItem] = []) -> TodoStore {
        TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: now, nextItems: next)]), save: { _ in })
    }

    // MARK: - Selection

    @Test func moveSelectionFromNothingPicksEnds() {
        let store = makeStore(now: [a, b, c])
        store.moveSelection(in: .now, tabIndex: 0, delta: 1)
        #expect(store.selectedNowID == a.id)

        store.selectedNowID = nil
        store.moveSelection(in: .now, tabIndex: 0, delta: -1)
        #expect(store.selectedNowID == c.id)
    }

    @Test func moveSelectionClampsAtEdges() {
        let store = makeStore(now: [a, b])
        store.selectedNowID = b.id
        store.moveSelection(in: .now, tabIndex: 0, delta: 1)
        #expect(store.selectedNowID == b.id)
        store.moveSelection(in: .now, tabIndex: 0, delta: -1)
        store.moveSelection(in: .now, tabIndex: 0, delta: -1)
        #expect(store.selectedNowID == a.id)
    }

    @Test func moveSelectionInEmptyLaneClears() {
        let store = makeStore(now: [a])
        store.selectedNextID = a.id
        store.moveSelection(in: .next, tabIndex: 0, delta: 1)
        #expect(store.selectedNextID == nil)
    }

    // MARK: - New row

    @Test func commitNewRowInsertsAfterAnchorAndChains() {
        let store = makeStore(now: [a, b])
        store.selectedNowID = a.id
        store.startNewRow(in: .now, afterID: a.id)
        #expect(store.selectedNowID == nil)

        store.newRowText = "  x  "
        store.commitNewRow(tabIndex: 0)
        store.newRowText = "y"
        store.commitNewRow(tabIndex: 0)

        let texts = store.items(in: .now, tabIndex: 0).map(\.text)
        #expect(texts == ["a", "x", "y", "b"])
        #expect(store.newRowLane == .now)
        #expect(store.newRowText == "")
    }

    @Test func newRowSessionIsStableAcrossCommitsAndFreshPerEntry() {
        let store = makeStore()
        store.startNewRow(in: .now, afterID: nil)
        let session = store.newRowSessionID
        store.newRowText = "x"
        store.commitNewRow(tabIndex: 0)
        #expect(store.newRowSessionID == session)
        store.endNewRowEntry()
        store.startNewRow(in: .now, afterID: nil)
        #expect(store.newRowSessionID != session)
    }

    @Test func committingEmptyNewRowEndsEntryAndSelectsLastSaved() {
        let store = makeStore()
        store.startNewRow(in: .next, afterID: nil)
        store.newRowText = "x"
        store.commitNewRow(tabIndex: 0)
        let saved = store.items(in: .next, tabIndex: 0)
        store.newRowText = "   "
        store.commitNewRow(tabIndex: 0)

        #expect(saved.map(\.text) == ["x"])
        #expect(store.newRowLane == nil)
        #expect(store.selectedNextID == saved.first?.id)
    }

    @Test func discardNewRowSavesNothing() {
        let store = makeStore(now: [a])
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "x"
        store.discardNewRow()
        #expect(store.items(in: .now, tabIndex: 0) == [a])
        #expect(store.newRowLane == nil)
        #expect(store.selectedNowID == nil)
    }

    // MARK: - Selected-item actions

    @Test func moveSelectedToOtherLaneFollowsItem() {
        let store = makeStore(now: [a, b], next: [c])
        store.selectedNowID = a.id
        store.moveSelectedToOtherLane(from: .now, tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0) == [b])
        #expect(store.items(in: .next, tabIndex: 0) == [c, a])
        #expect(store.selectedNowID == nil)
        #expect(store.selectedNextID == a.id)
        #expect(store.focusedLane == .next)
    }

    @Test func deleteSelectedClearsSelectionAndEditing() {
        let store = makeStore(now: [a, b])
        store.selectedNowID = a.id
        store.editingItemID = a.id
        store.deleteSelected(in: .now, tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0) == [b])
        #expect(store.selectedNowID == nil)
        #expect(store.editingItemID == nil)
    }

    @Test func clearCompletedDropsStaleSelection() {
        var done = b
        done.isDone = true
        let store = makeStore(now: [a, done])
        store.selectedNowID = done.id
        store.clearCompleted(tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0) == [a])
        #expect(store.selectedNowID == nil)
    }

    // MARK: - Lane rows

    @Test func rowsPlaceNewRowAfterAnchor() {
        let store = makeStore(now: [a, b])
        store.startNewRow(in: .now, afterID: a.id)
        #expect(store.rows(in: .now, tabIndex: 0) == [.item(a), .newRow, .item(b)])
        #expect(store.rows(in: .next, tabIndex: 0) == [])
    }

    @Test func rowsPlaceNewRowAtBottomWithoutAnchor() {
        let store = makeStore(now: [a, b])
        store.startNewRow(in: .now, afterID: nil)
        #expect(store.rows(in: .now, tabIndex: 0) == [.item(a), .item(b), .newRow])

        store.startNewRow(in: .now, afterID: UUID())
        #expect(store.rows(in: .now, tabIndex: 0) == [.item(a), .item(b), .newRow])
    }

    // MARK: - Shortcut actions

    @Test func newItemInsertsBelowSelectionOrAtBottomOfFocusedLane() {
        let store = makeStore(now: [a, b], next: [c])
        store.selectedNowID = a.id
        #expect(store.perform(.newItem))
        #expect(store.newRowLane == .now)
        #expect(store.newRowInsertAfterID == a.id)

        store.discardNewRow()
        store.clearSelection()
        store.focusedLane = .next
        #expect(store.perform(.newItem))
        #expect(store.rows(in: .next, tabIndex: 0) == [.item(c), .newRow])
    }

    @Test func newItemContinuesThenEndsEntry() {
        let store = makeStore()
        #expect(store.perform(.newItem))
        store.newRowText = "x"
        #expect(store.perform(.newItem))
        #expect(store.newRowLane == .now)
        #expect(store.perform(.newItem))
        #expect(store.newRowLane == nil)
        #expect(store.selectedNowID == store.items(in: .now, tabIndex: 0).first?.id)
    }

    @Test func newItemPassesThroughWhileEditingOrRenaming() {
        let store = makeStore(now: [a])
        store.editingItemID = a.id
        #expect(!store.perform(.newItem))
        store.editingItemID = nil
        store.renamingTabID = store.data.tabs[0].id
        #expect(!store.perform(.newItem))
        #expect(store.newRowLane == nil)
    }

    @Test func switchLaneFocusToggles() {
        let store = makeStore()
        #expect(store.perform(.switchLaneFocus))
        #expect(store.focusedLane == .next)
        #expect(store.perform(.switchLaneFocus))
        #expect(store.focusedLane == .now)
    }

    // MARK: - One selection in the whole panel

    @Test func tabClearsSelectionInLaneLeft() {
        let store = makeStore(now: [a], next: [b])
        store.selectFromList(a.id, in: .now)
        #expect(store.perform(.switchLaneFocus))
        #expect(store.selectedNowID == nil)
        #expect(store.focusedLane == .next)
    }

    @Test func clickingItemInOtherLaneClearsLaneLeft() {
        let store = makeStore(now: [a], next: [b])
        store.selectFromList(a.id, in: .now)
        store.selectFromList(b.id, in: .next)
        #expect(store.selectedNowID == nil)
        #expect(store.selectedNextID == b.id)
        #expect(store.focusedLane == .next)
    }

    @Test func openingNewRowInOtherLaneClearsLaneLeft() {
        let store = makeStore(now: [a], next: [b])
        store.selectFromList(a.id, in: .now)
        store.startNewRowFromClick(in: .next, tabIndex: 0)
        #expect(store.selectedNowID == nil)
        #expect(store.newRowLane == .next)
        #expect(store.focusedLane == .next)
    }

    @Test func moveToOtherLaneLeavesOnlyTheMovedItemSelected() {
        let store = makeStore(now: [a], next: [b])
        store.selectFromList(a.id, in: .now)
        #expect(store.perform(.moveToOtherLane))
        #expect(store.selectedNowID == nil)
        #expect(store.selectedNextID == a.id)
        #expect(store.focusedLane == .next)
    }

    @Test func switchLaneFocusSavesOrDiscardsNewRow() {
        let store = makeStore(now: [a])
        store.startNewRow(in: .now, afterID: nil)
        #expect(store.perform(.switchLaneFocus))
        #expect(store.newRowLane == nil)
        #expect(store.items(in: .now, tabIndex: 0) == [a])
        #expect(store.focusedLane == .next)

        store.startNewRow(in: .next, afterID: nil)
        store.newRowText = "x"
        #expect(store.perform(.switchLaneFocus))
        #expect(store.newRowLane == nil)
        #expect(store.items(in: .next, tabIndex: 0).map(\.text) == ["x"])
        #expect(store.focusedLane == .now)
    }

    @Test func arrowsLeaveTextEntry() {
        let store = makeStore(now: [a, b])
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "x"
        #expect(store.perform(.moveSelectionDown))
        #expect(store.newRowLane == nil)
        #expect(store.items(in: .now, tabIndex: 0) == [a, b])
        #expect(store.selectedNowID == a.id)

        store.editingItemID = a.id
        #expect(store.perform(.moveSelectionDown))
        #expect(store.editingItemID == nil)
        #expect(store.selectedNowID == b.id)
    }

    @Test func itemActionsUseFocusedLaneSelection() {
        let store = makeStore(now: [a, b], next: [c])
        store.selectedNowID = a.id
        store.focusedLane = .next
        store.selectedNextID = c.id
        #expect(store.perform(.toggleComplete))
        #expect(store.items(in: .next, tabIndex: 0).first?.isDone == true)
        #expect(store.items(in: .now, tabIndex: 0).first?.isDone == false)

        store.focusedLane = .now
        // Leaving Now cleared its selection; only one item is selected in the panel.
        #expect(store.selectedNowID == nil)
        store.selectedNowID = a.id
        #expect(store.perform(.reorderDown))
        #expect(store.items(in: .now, tabIndex: 0) == [b, a])
        #expect(store.perform(.edit))
        #expect(store.editingItemID == a.id)
        #expect(store.perform(.delete))
        #expect(store.items(in: .now, tabIndex: 0) == [b])
        #expect(store.editingItemID == nil)
    }

    @Test func tabShortcutsSwitchAndResetState() {
        let store = makeStore(now: [a])
        store.addTab()
        store.cancelRenameTab()
        #expect(store.activeTabIndex == 1)
        store.focusedLane = .next
        #expect(store.perform(.switchTab1))
        #expect(store.activeTabIndex == 0)
        #expect(store.focusedLane == .now)
    }

    @Test func leavingTabSavesOpenEntries() {
        let store = TodoStore(
            data: AppData(tabs: [TodoTab(name: "A", nowItems: [a]), TodoTab(name: "B"), TodoTab(name: "C")]), save: { _ in }
        )
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "typed"
        #expect(store.perform(.switchTab2))
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["a", "typed"])
        #expect(store.items(in: .now, tabIndex: 1).isEmpty)
        #expect(store.newRowLane == nil)

        store.setActiveTab(index: 0)
        store.selectFromList(a.id, in: .now)
        store.startEditingSelected(in: .now)
        store.editText = "a2"
        store.setActiveTab(index: 1)
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["a2", "typed"])
        #expect(store.editingItemID == nil)

        // Deleting another tab from its context menu.
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "kept"
        store.requestDeleteTab(id: store.data.tabs[2].id)
        #expect(store.data.tabs.count == 2)
        #expect(store.items(in: .now, tabIndex: 1).map(\.text) == ["kept"])
    }

    @Test func deletingEmptyTabWhileTypingInItAsksFirst() {
        let store = TodoStore(data: AppData(tabs: [TodoTab(name: "A"), TodoTab(name: "B")]), save: { _ in })
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "typed"
        store.requestDeleteTab(id: store.data.tabs[0].id)
        #expect(store.tabPendingDeleteID == store.data.tabs[0].id)
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["typed"])
    }

    @Test func panelLevelActionsAreNotPerformedByStore() {
        let store = makeStore()
        #expect(!store.perform(.closePanel))
        #expect(!store.perform(.copyMarkdown))
    }

    @Test func escCancelsInnermostEntryThenAllowsClose() {
        let store = makeStore(now: [a])
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "x"
        store.editingItemID = a.id
        store.renamingTabID = store.data.tabs[0].id

        #expect(store.cancelCurrentEntry())
        #expect(store.newRowLane == nil)
        #expect(store.items(in: .now, tabIndex: 0) == [a])
        #expect(store.cancelCurrentEntry())
        #expect(store.editingItemID == nil)
        #expect(store.cancelCurrentEntry())
        #expect(store.renamingTabID == nil)
        #expect(!store.cancelCurrentEntry())
    }

    @Test func isEditingTextTracksAnyTextEntry() {
        let store = makeStore(now: [a])
        #expect(!store.isEditingText)
        store.startNewRow(in: .now, afterID: nil)
        #expect(store.isEditingText)
        store.discardNewRow()
        store.editingItemID = a.id
        #expect(store.isEditingText)
        store.editingItemID = nil
        store.renamingTabID = store.data.tabs[0].id
        #expect(store.isEditingText)
    }

    @Test func plainKeyBindingsAreSuppressedWhileTyping() {
        #expect(TodoStore.shortcutFires(.edit, hasCommandModifier: false, isEditingText: false))
        #expect(!TodoStore.shortcutFires(.edit, hasCommandModifier: false, isEditingText: true))
        #expect(!TodoStore.shortcutFires(.toggleComplete, hasCommandModifier: false, isEditingText: true))
        #expect(TodoStore.shortcutFires(.newTab, hasCommandModifier: true, isEditingText: true))
        // ⌘⌫ in a text field deletes text, never the item.
        #expect(!TodoStore.shortcutFires(.delete, hasCommandModifier: true, isEditingText: true))
        for action in [ShortcutAction.moveSelectionUp, .moveSelectionDown, .switchLaneFocus, .newItem, .closePanel] {
            #expect(TodoStore.shortcutFires(action, hasCommandModifier: false, isEditingText: true))
        }
        // Reorder (⌥↑/⌥↓ or a ⌘ rebinding) leaves the keys to the text field while typing.
        #expect(!TodoStore.shortcutFires(.reorderDown, hasCommandModifier: true, isEditingText: true))
        #expect(TodoStore.shortcutFires(.reorderDown, hasCommandModifier: true, isEditingText: false))
    }

    // MARK: - Clicking elsewhere / focus loss

    @Test func newRowFocusLossSavesTextOrDiscardsEmpty() {
        let store = makeStore(now: [a])
        store.startNewRow(in: .now, afterID: a.id)
        store.newRowText = "  typed  "
        store.finishNewRow(session: store.newRowSessionID, tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["a", "typed"])
        #expect(store.newRowLane == nil)

        store.startNewRow(in: .now, afterID: nil)
        store.finishNewRow(session: store.newRowSessionID, tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0).count == 2)
        #expect(store.newRowLane == nil)
    }

    @Test func staleNewRowViewCannotFinishItsReplacement() {
        let store = makeStore()
        store.startNewRow(in: .now, afterID: nil)
        let oldSession = store.newRowSessionID
        store.startNewRowFromClick(in: .next, tabIndex: 0)
        store.finishNewRow(session: oldSession, tabIndex: 0)
        #expect(store.newRowLane == .next)
    }

    @Test func clickingAddInOtherLaneSavesOpenRowAndOpensThere() {
        let store = makeStore()
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "a"
        store.startNewRowFromClick(in: .next, tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["a"])
        #expect(store.newRowLane == .next)
        #expect(store.focusedLane == .next)
        #expect(store.newRowText == "")
    }

    // MARK: - Tab rename routing / new tab

    @Test func returnAndEscGoToRenameFieldFirst() {
        let store = makeStore()
        store.addTab()
        #expect(store.renamingTabID != nil)
        // Return passes through to the rename field, whose onSubmit commits.
        #expect(!store.perform(.newItem))
        // Esc ends the rename instead of closing the panel...
        #expect(store.cancelCurrentEntry())
        #expect(store.renamingTabID == nil)
        // ...and only with nothing left being edited does it close.
        #expect(!store.cancelCurrentEntry())
    }

    @Test func newTabFlowKeepsUntitledUnlessNamed() {
        let store = makeStore()
        store.addTab()
        #expect(store.data.tabs[1].name == "Untitled")
        #expect(store.renamingTabID == store.data.tabs[1].id)
        // The field must be created already showing the name, so select-all covers it.
        #expect(store.renameText == "Untitled")
        store.renameTab(id: store.data.tabs[1].id, newName: "   ")
        #expect(store.data.tabs[1].name == "Untitled")
        #expect(store.renamingTabID == nil)

        store.addTab()
        store.renameTab(id: store.data.tabs[2].id, newName: " Work ")
        #expect(store.data.tabs[2].name == "Work")

        store.addTab()
        store.resetForPanelClose()
        #expect(store.data.tabs[3].name == "Untitled")
        #expect(store.renamingTabID == nil)
    }

    @Test func closingPanelAppliesClickElsewhereRule() {
        let store = makeStore(now: [a])
        // A new row with text is saved.
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "typed"
        store.resetForPanelClose()
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["a", "typed"])
        #expect(store.newRowLane == nil)

        // An empty new row is discarded.
        store.startNewRow(in: .now, afterID: nil)
        store.resetForPanelClose()
        #expect(store.items(in: .now, tabIndex: 0).count == 2)

        // An item edit is saved.
        store.selectFromList(a.id, in: .now)
        store.startEditingSelected(in: .now)
        store.editText = "a2"
        store.resetForPanelClose()
        #expect(store.items(in: .now, tabIndex: 0)[0].text == "a2")
        #expect(store.editingItemID == nil && store.selectedNowID == nil)

        // A rename keeps the old name.
        store.startRenamingTab(id: store.data.tabs[0].id)
        store.renameText = "Renamed"
        store.resetForPanelClose()
        #expect(store.data.tabs[0].name == "Main")
        #expect(store.renamingTabID == nil)
    }

    @Test func closingPanelCancelsDeleteTabDialog() {
        let store = makeStore(now: [a])
        store.addTab()
        store.cancelRenameTab()
        store.setActiveTab(index: 0)
        #expect(store.perform(.deleteTab))
        #expect(store.tabPendingDeleteID != nil)
        store.resetForPanelClose()
        #expect(store.tabPendingDeleteID == nil)
        #expect(store.data.tabs.count == 2)
    }

    @Test func loadDropsOpenEntriesUnsaved() {
        let store = makeStore(now: [a])
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "typed"
        let loaded = AppData(tabs: [TodoTab(name: "Main")])
        store.apply(.loaded(loaded))
        #expect(store.data == loaded)
        #expect(store.newRowLane == nil)
    }

    @Test func contextMenuRenameStartsWithCurrentName() {
        let store = makeStore()
        store.addTab()
        store.renameTab(id: store.data.tabs[1].id, newName: "Work")
        store.startRenamingTab(id: store.data.tabs[1].id)
        #expect(store.renameText == "Work")
        #expect(store.renamingTabID == store.data.tabs[1].id)
    }

    @Test func clickingAnyTabEndsRenameKeepingName() {
        let store = makeStore()
        store.addTab()
        store.renameText = "half typed"
        store.setActiveTab(index: 1) // the tab that's already open
        #expect(store.renamingTabID == nil)
        store.startRenamingTab(id: store.data.tabs[1].id)
        store.renameText = "half typed"
        store.setActiveTab(index: 0)
        #expect(store.renamingTabID == nil)
        #expect(store.data.tabs[1].name == "Untitled")
    }

    @Test func startingNewRowEndsLingeringRename() {
        let store = makeStore()
        store.addTab()
        store.startNewRowFromClick(in: .now, tabIndex: 1)
        #expect(store.renamingTabID == nil)
        store.newRowText = "a"
        #expect(store.perform(.newItem))
        #expect(store.items(in: .now, tabIndex: 1).map(\.text) == ["a"])
    }

    @Test func newTabShortcutSavesOpenEntriesAndStartsRename() {
        let store = makeStore(now: [a])
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "x"
        #expect(store.perform(.newTab))
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["a", "x"])
        #expect(store.newRowLane == nil)
        #expect(store.data.tabs.count == 2)
        #expect(store.activeTabIndex == 1)
        #expect(store.renamingTabID == store.data.tabs[1].id)
        #expect(store.renameText == "Untitled")

        store.setActiveTab(index: 0)
        store.selectedNowID = a.id
        store.startEditingSelected(in: .now)
        #expect(store.editText == "a")
        store.editText = "a2"
        #expect(store.perform(.newTab))
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["a2", "x"])
        #expect(store.editingItemID == nil)

        // An empty new row is discarded, not saved.
        store.setActiveTab(index: 0)
        store.startNewRow(in: .now, afterID: nil)
        #expect(store.perform(.newTab))
        #expect(store.items(in: .now, tabIndex: 0).count == 2)
    }

    @Test func newTabShortcutDoesNothingAtFourTabs() {
        let store = makeStore()
        store.addTab()
        store.addTab()
        store.addTab()
        store.cancelRenameTab()
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "x"
        #expect(store.perform(.newTab))
        #expect(store.data.tabs.count == 4)
        #expect(store.activeTabIndex == 3)
        #expect(store.renamingTabID == nil)
        // The open new row is left alone.
        #expect(store.newRowLane == .now)
        #expect(store.newRowText == "x")
    }

    @Test func mutationsPersist() {
        var saves = 0
        let store = TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: [a])]), save: { _ in saves += 1 })
        store.toggleComplete(itemID: a.id, lane: .now, tabIndex: 0)
        #expect(saves == 1)
    }

    // MARK: - Undo / Redo

    /// Undo restores the data from before the change, redo puts the change back.
    func expectUndoRedo(_ store: TodoStore, _ change: () -> Void) {
        let before = store.data.tabs
        change()
        let after = store.data.tabs
        #expect(after != before)
        store.undo()
        #expect(store.data.tabs == before)
        store.redo()
        #expect(store.data.tabs == after)
    }

    @Test func everyUndoableChangeUndoesAndRedoes() {
        let done = TodoItem(text: "done", isDone: true)
        let store = makeStore(now: [a, b, done], next: [c])
        expectUndoRedo(store) {
            store.startNewRow(in: .now, afterID: nil)
            store.newRowText = "new"
            store.commitNewRow(tabIndex: 0)
            store.endNewRowEntry()
        }
        expectUndoRedo(store) { store.deleteItem(itemID: a.id, lane: .now, tabIndex: 0) }
        expectUndoRedo(store) { store.updateItemText(itemID: b.id, newText: "bb", lane: .now, tabIndex: 0) }
        expectUndoRedo(store) { store.toggleComplete(itemID: c.id, lane: .next, tabIndex: 0) }
        expectUndoRedo(store) {
            store.selectFromList(b.id, in: .now)
            store.moveSelectedToOtherLane(from: .now, tabIndex: 0)
        }
        expectUndoRedo(store) {
            store.selectFromList(c.id, in: .next)
            store.moveSelectedItem(in: .next, tabIndex: 0, direction: 1)
        }
        expectUndoRedo(store) { store.clearCompleted(tabIndex: 0) }
        expectUndoRedo(store) { store.addTab() }
        expectUndoRedo(store) { store.renameTab(id: store.data.tabs[1].id, newName: "Work") }
        expectUndoRedo(store) { store.deleteTab(id: store.data.tabs[1].id) }
    }

    @Test func undoSelectsTheAffectedItem() {
        let store = makeStore(now: [a, b], next: [c])
        store.selectFromList(a.id, in: .now)
        store.deleteSelected(in: .now, tabIndex: 0)
        store.undo()
        #expect(store.selectedNowID == a.id)

        store.selectFromList(c.id, in: .next)
        store.moveSelectedToOtherLane(from: .next, tabIndex: 0)
        store.clearSelection()
        store.undo()
        #expect(store.focusedLane == .next)
        #expect(store.selectedNextID == c.id)
        store.redo()
        #expect(store.focusedLane == .now)
        #expect(store.selectedNowID == c.id)
        #expect(store.selectedNextID == nil)
    }

    @Test func undoOfReorderSelectsTheMovedItem() {
        let store = makeStore(now: [a, b, c])
        store.selectFromList(c.id, in: .now)
        store.moveSelectedItem(in: .now, tabIndex: 0, direction: -1)
        store.undo()
        #expect(store.items(in: .now, tabIndex: 0) == [a, b, c])
        #expect(store.selectedNowID == c.id)
    }

    @Test func undoSwitchesToTheAffectedTab() {
        let store = makeStore(now: [a])
        store.addTab()
        store.renameTab(id: store.data.tabs[1].id, newName: "Work")
        store.setActiveTab(index: 0)
        store.undo()
        #expect(store.activeTabIndex == 1)
        #expect(store.data.tabs[1].name == "Untitled")

        store.deleteTab(id: store.data.tabs[1].id)
        #expect(store.activeTabIndex == 0)
        store.undo()
        #expect(store.activeTabIndex == 1)
        #expect(store.data.tabs.count == 2)
    }

    @Test func tabSwitchAndUnchangedEditAreNotUndoable() {
        let store = makeStore(now: [a])
        store.addTab()
        store.setActiveTab(index: 0)
        store.updateItemText(itemID: a.id, newText: "a", lane: .now, tabIndex: 0)
        store.undo()
        // The one undo took back the new tab, not the switch or the no-op edit.
        #expect(store.data.tabs.count == 1)
    }

    @Test func newChangeClearsRedo() {
        let store = makeStore(now: [a, b])
        store.deleteItem(itemID: a.id, lane: .now, tabIndex: 0)
        store.undo()
        store.deleteItem(itemID: b.id, lane: .now, tabIndex: 0)
        store.redo()
        #expect(store.items(in: .now, tabIndex: 0) == [a])
    }

    @Test func undoKeepsTheLastFiftyChanges() {
        let store = makeStore()
        let id = store.data.tabs[0].id
        for i in 0..<60 { store.renameTab(id: id, newName: "\(i)") }
        for _ in 0..<60 { store.undo() }
        // 50 undos from "59" land on "9"; older ones were dropped.
        #expect(store.data.tabs[0].name == "9")
        for _ in 0..<60 { store.redo() }
        #expect(store.data.tabs[0].name == "59")
    }

    @Test func undoAndRedoSave() {
        var saved: [AppData] = []
        let store = TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: [a])]), save: { saved.append($0) })
        store.deleteItem(itemID: a.id, lane: .now, tabIndex: 0)
        store.undo()
        #expect(saved.count == 2)
        #expect(saved.last?.tabs[0].nowItems == [a])
        store.redo()
        #expect(saved.count == 3)
        #expect(saved.last?.tabs[0].nowItems == [])
    }

    @Test func committingEmptyItemEditDeletesItemAsOneUndoStep() {
        var saves = 0
        let store = TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: [a, b])]), save: { _ in saves += 1 })
        store.selectFromList(a.id, in: .now)
        store.startEditingSelected(in: .now)
        store.editText = "  "
        store.finishItemEdit(tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0) == [b])
        #expect(store.editingItemID == nil)
        #expect(store.selectedNowID == nil)
        #expect(saves == 1)

        store.undo()
        #expect(store.items(in: .now, tabIndex: 0) == [a, b])
        #expect(store.selectedNowID == a.id)
    }

    @Test func cancellingItemEditKeepsOriginalText() {
        let store = makeStore(now: [a])
        store.selectFromList(a.id, in: .now)

        // Esc
        store.startEditingSelected(in: .now)
        store.editText = ""
        #expect(store.cancelCurrentEntry())
        store.finishItemEdit(tabIndex: 0)  // the focus loss that follows does nothing
        #expect(store.items(in: .now, tabIndex: 0) == [a])

        // ↓
        store.startEditingSelected(in: .now)
        store.editText = ""
        #expect(store.perform(.moveSelectionDown))
        store.finishItemEdit(tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0) == [a])
    }

    @Test func blankTabRenameStillKeepsName() {
        let store = makeStore()
        store.addTab()
        store.renameTab(id: store.data.tabs[1].id, newName: "  ")
        #expect(store.data.tabs.map(\.name) == ["Main", "Untitled"])
    }

    // MARK: - Delete tab (⌘W)

    @Test func deleteTabShortcutDeletesEmptyTabAtOnceAndUndoes() {
        let store = makeStore(now: [a])
        store.addTab()
        store.cancelRenameTab()
        #expect(store.perform(.deleteTab))
        #expect(store.data.tabs.count == 1)
        #expect(store.tabPendingDeleteID == nil)
        store.undo()
        #expect(store.data.tabs.count == 2)
        #expect(store.activeTabIndex == 1)
    }

    @Test func deleteTabShortcutAsksFirstForTabWithItems() {
        let store = makeStore(now: [a], next: [b])
        store.addTab()
        store.cancelRenameTab()
        store.setActiveTab(index: 0)
        let main = store.data.tabs[0]
        #expect(store.perform(.deleteTab))
        #expect(store.tabPendingDeleteID == main.id)
        #expect(store.data.tabs.count == 2)

        // The alert's Delete:
        store.deleteTab(id: main.id)
        #expect(store.data.tabs.map(\.name) == ["Untitled"])
        // One undo step brings the tab back with its items.
        store.undo()
        #expect(store.data.tabs[0] == main)
    }

    @Test func deleteTabShortcutDoesNothingOnLastTab() {
        var saves = 0
        let store = TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: [a])]), save: { _ in saves += 1 })
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "x"
        // Swallowed (panel stays open), and the open row is left alone.
        #expect(store.perform(.deleteTab))
        #expect(store.data.tabs.count == 1)
        #expect(store.tabPendingDeleteID == nil)
        #expect(store.newRowLane == .now)
        #expect(saves == 0)
    }

    @Test func deleteTabShortcutEndsOpenEntriesFirst() {
        let store = makeStore(now: [a])
        store.addTab()
        store.cancelRenameTab()
        store.setActiveTab(index: 0)

        // A new row with text is saved, so the tab now has items and asks first.
        store.startNewRow(in: .now, afterID: nil)
        store.newRowText = "typed"
        #expect(store.perform(.deleteTab))
        #expect(store.newRowLane == nil)
        #expect(store.items(in: .now, tabIndex: 0).map(\.text) == ["a", "typed"])
        #expect(store.tabPendingDeleteID == store.data.tabs[0].id)
        store.tabPendingDeleteID = nil

        // An item edit is saved.
        store.selectFromList(a.id, in: .now)
        store.startEditingSelected(in: .now)
        store.editText = "a2"
        #expect(store.perform(.deleteTab))
        #expect(store.editingItemID == nil)
        #expect(store.items(in: .now, tabIndex: 0)[0].text == "a2")
        store.tabPendingDeleteID = nil

        // A rename keeps the old name, then the (empty) tab is deleted.
        store.setActiveTab(index: 1)
        store.startRenamingTab(id: store.data.tabs[1].id)
        store.renameText = "Renamed"
        #expect(store.perform(.deleteTab))
        #expect(store.renamingTabID == nil)
        #expect(store.data.tabs.map(\.name) == ["Main"])
    }

    @Test func deleteTabMessageCountsItemsAndOffersUndo() {
        #expect(TabBarView.deleteMessage(itemCount: 3) == "This tab has 3 items. You can undo with ⌘Z.")
        #expect(TabBarView.deleteMessage(itemCount: 1) == "This tab has 1 item. You can undo with ⌘Z.")
    }

    @Test func deletingTabLeftOfOpenTabKeepsOpenTab() {
        let store = makeStore()
        store.addTab()
        store.renameTab(id: store.data.tabs[1].id, newName: "B")
        store.addTab()
        store.renameTab(id: store.data.tabs[2].id, newName: "C")
        store.setActiveTab(index: 1)

        store.requestDeleteTab(id: store.data.tabs[0].id)
        #expect(store.data.tabs[store.activeTabIndex].name == "B")
        // Deleting one to the right leaves it alone too.
        store.requestDeleteTab(id: store.data.tabs[1].id)
        #expect(store.data.tabs[store.activeTabIndex].name == "B")
    }

    @Test func contextMenuDeleteFollowsSameRules() {
        let store = makeStore(now: [a])
        let main = store.data.tabs[0].id
        store.requestDeleteTab(id: main)
        #expect(store.tabPendingDeleteID == nil)
        #expect(store.data.tabs.count == 1)

        store.addTab()
        store.cancelRenameTab()
        store.requestDeleteTab(id: main)
        #expect(store.tabPendingDeleteID == main)
        store.requestDeleteTab(id: store.data.tabs[1].id)
        #expect(store.data.tabs.count == 1)
    }

    @Test func undoShortcutsLeaveTextFieldsAlone() {
        #expect(!TodoStore.shortcutFires(.undo, hasCommandModifier: true, isEditingText: true))
        #expect(!TodoStore.shortcutFires(.redo, hasCommandModifier: true, isEditingText: true))
        #expect(TodoStore.shortcutFires(.undo, hasCommandModifier: true, isEditingText: false))
        let store = makeStore(now: [a])
        store.deleteItem(itemID: a.id, lane: .now, tabIndex: 0)
        #expect(store.perform(.undo))
        #expect(store.items(in: .now, tabIndex: 0) == [a])
        #expect(store.perform(.redo))
        #expect(store.items(in: .now, tabIndex: 0) == [])
    }
}

@MainActor
struct ShortcutMatchingTests {
    /// A fresh store backed by a throwaway defaults suite, so tests never touch real bindings.
    func makeStore() -> (ShortcutStore, UserDefaults) {
        let defaults = UserDefaults(suiteName: "todoBarTests.\(UUID().uuidString)")!
        return (ShortcutStore(defaults: defaults), defaults)
    }

    /// Arrow keys arrive with .numericPad and .function set, as real keyboard events do.
    func arrowEvent(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers.union([.numericPad, .function]),
            timestamp: 0, windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "",
            isARepeat: false, keyCode: keyCode
        )!
    }

    @Test func defaultArrowBindingsMatchRealArrowEvents() {
        let (store, _) = makeStore()
        #expect(store.action(matching: arrowEvent(keyCode: 125, modifiers: [.option])) == .reorderDown)
        #expect(store.action(matching: arrowEvent(keyCode: 126, modifiers: [.option])) == .reorderUp)
        #expect(store.action(matching: arrowEvent(keyCode: 125, modifiers: [])) == .moveSelectionDown)
        #expect(store.action(matching: arrowEvent(keyCode: 126, modifiers: [.command])) == nil)
    }

    @Test func lettersFollowTheKeyboardLayout() throws {
        func usKeyCode(_ keyCode: UInt16, _ modifiers: NSEvent.ModifierFlags, on layout: String) throws -> UInt16 {
            let filter = [kTISPropertyInputSourceID as String: "com.apple.keylayout.\(layout)"] as CFDictionary
            let sources = try #require(TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource])
            let source = try #require(sources.first)
            let data = try #require(KeyCombo.layoutData(of: source))
            return KeyCombo.usKeyCode(for: keyCode, modifiers: modifiers, layout: data)
        }
        let z = ShortcutAction.undo.defaultCombo.keyCode, w = ShortcutAction.deleteTab.defaultCombo.keyCode
        let e = ShortcutAction.edit.defaultCombo.keyCode, m = ShortcutAction.moveToOtherLane.defaultCombo.keyCode

        for combo in ShortcutAction.allCases.map(\.defaultCombo) {
            #expect(try usKeyCode(combo.keyCode, NSEvent.ModifierFlags(rawValue: combo.modifierFlags), on: "US") == combo.keyCode)
        }
        // On a French keyboard Z and W trade places, M is right of L, and a comma is where M was.
        #expect(try usKeyCode(13, .command, on: "French") == z)
        #expect(try usKeyCode(6, .command, on: "French") == w)
        #expect(try usKeyCode(41, .command, on: "French") == m)
        #expect(try usKeyCode(46, .command, on: "French") != m)
        #expect(try usKeyCode(18, .command, on: "French") == 18) // ⌘1 stays the first key of the top row
        #expect(try usKeyCode(16, .command, on: "German") == z)
        #expect(try usKeyCode(2, [], on: "Dvorak") == e)
        #expect(try usKeyCode(14, [], on: "Dvorak") != e)
        // This one is Dvorak until ⌘ is held.
        #expect(try usKeyCode(6, .command, on: "DVORAK-QWERTYCMD") == z)
        #expect(try usKeyCode(2, [], on: "DVORAK-QWERTYCMD") == e)
    }

    @Test func recordedArrowComboMatchesWithoutExtraFlags() {
        let recorded = KeyCombo(keyCode: 125, modifierFlags: [.command, .numericPad, .function], displaySymbol: "↓")
        #expect(recorded.matches(KeyCombo(keyCode: 125, modifierFlags: [.command], displaySymbol: "↓")))
        #expect(!recorded.matches(KeyCombo(keyCode: 125, modifierFlags: [.option], displaySymbol: "↓")))
    }

    @Test func reboundToCommandArrowMatches() {
        let (store, _) = makeStore()
        store.setCombo(KeyCombo(keyCode: 125, modifierFlags: [.command, .numericPad, .function], displaySymbol: "↓"), for: .reorderDown)
        #expect(store.action(matching: arrowEvent(keyCode: 125, modifiers: [.command])) == .reorderDown)
        #expect(store.action(matching: arrowEvent(keyCode: 125, modifiers: [.option])) == nil)
    }

    @Test func onlyCustomizedActionsArePersisted() {
        let (store, defaults) = makeStore()
        let custom = KeyCombo(keyCode: 46, modifierFlags: [.command, .shift], displaySymbol: "M")
        store.setCombo(custom, for: .moveToOtherLane)
        store.setCombo(nil, for: .delete)
        store.setCombo(ShortcutAction.toggleComplete.defaultCombo, for: .toggleComplete)

        let reloaded = ShortcutStore(defaults: defaults)
        #expect(reloaded.combo(for: .moveToOtherLane) == custom)
        #expect(reloaded.combo(for: .delete) == nil)
        // Untouched actions aren't saved, so they follow whatever defaultCombo currently is.
        #expect(reloaded.combo(for: .reorderDown) == ShortcutAction.reorderDown.defaultCombo)
        #expect(reloaded.combo(for: .toggleComplete) == ShortcutAction.toggleComplete.defaultCombo)

        reloaded.restoreDefaults()
        #expect(ShortcutStore(defaults: defaults).combo(for: .delete) == ShortcutAction.delete.defaultCombo)
    }

    @Test func savedOverridesForFixedActionsAreDropped() throws {
        let defaults = UserDefaults(suiteName: "todoBarTests.\(UUID().uuidString)")!
        let custom = KeyCombo(keyCode: 2, modifierFlags: [.command], displaySymbol: "D")
        let saved: [String: KeyCombo?] = ["edit": custom, "closePanel": nil, "delete": custom]
        defaults.set(try JSONEncoder().encode(saved), forKey: "shortcutBindings")

        let store = ShortcutStore(defaults: defaults)
        #expect(store.combo(for: .edit) == ShortcutAction.edit.defaultCombo)
        #expect(store.combo(for: .closePanel) == ShortcutAction.closePanel.defaultCombo)
        #expect(store.combo(for: .delete) == custom)

        // Removed from disk, not just ignored.
        let onDisk = try JSONDecoder().decode([String: KeyCombo?].self, from: defaults.data(forKey: "shortcutBindings")!)
        #expect(Array(onDisk.keys) == ["delete"])

        // Fixed actions can't be rebound.
        store.setCombo(custom, for: .moveToOtherLane)
        #expect(store.combo(for: .edit) == ShortcutAction.edit.defaultCombo)
    }

    @Test func savedOverridesThatCollideFallBackToDefaults() throws {
        let defaults = UserDefaults(suiteName: "todoBarTests.\(UUID().uuidString)")!
        let e = ShortcutAction.edit.defaultCombo
        let free = KeyCombo(keyCode: 2, modifierFlags: [.command], displaySymbol: "D")
        // Saved back when Edit was customizable and rebound away from E: Delete took E.
        // Toggle Complete took Delete's default ⌘⌫, which collides once Delete falls back to it.
        let saved: [String: KeyCombo?] = [
            "edit": free, "delete": e, "toggleComplete": ShortcutAction.delete.defaultCombo, "newTab": free
        ]
        defaults.set(try JSONEncoder().encode(saved), forKey: "shortcutBindings")

        let store = ShortcutStore(defaults: defaults)
        #expect(store.combo(for: .edit) == e)
        #expect(store.combo(for: .delete) == ShortcutAction.delete.defaultCombo)
        #expect(store.combo(for: .toggleComplete) == ShortcutAction.toggleComplete.defaultCombo)
        // No longer clashes with Edit (which is back on E), so it's kept.
        #expect(store.combo(for: .newTab) == free)

        let onDisk = try JSONDecoder().decode([String: KeyCombo?].self, from: defaults.data(forKey: "shortcutBindings")!)
        #expect(Array(onDisk.keys) == ["newTab"])
    }

    @Test func deleteTabDefaultsToCommandWAndIsCustomizable() {
        let (store, _) = makeStore()
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.command], timestamp: 0, windowNumber: 0,
            context: nil, characters: "w", charactersIgnoringModifiers: "w", isARepeat: false, keyCode: 13
        )!
        #expect(store.action(matching: event) == .deleteTab)
        #expect(ShortcutAction.deleteTab.isCustomizable)
        #expect(ShortcutAction.deleteTab.group == .tabs)
        // Listed right after New Tab in Settings.
        let tabs = ShortcutAction.allCases.filter { $0.group == .tabs }
        #expect(tabs.firstIndex(of: .deleteTab) == tabs.firstIndex(of: .newTab)! + 1)
        #expect(TodoStore.shortcutFires(.deleteTab, hasCommandModifier: true, isEditingText: true))
    }

    @Test func newTabDefaultsToCommandT() {
        let (store, _) = makeStore()
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.command], timestamp: 0, windowNumber: 0,
            context: nil, characters: "t", charactersIgnoringModifiers: "t", isARepeat: false, keyCode: 17
        )!
        #expect(store.action(matching: event) == .newTab)
    }
}

@MainActor
struct ShortcutConflictTests {
    let globalToggle = KeyCombo(keyCode: 49, modifierFlags: [.control, .option], displaySymbol: "Space")

    func makeRecorder() -> (ShortcutRecorder, ShortcutStore) {
        let store = ShortcutStore(defaults: UserDefaults(suiteName: "todoBarTests.\(UUID().uuidString)")!)
        return (ShortcutRecorder(store: store, globalToggleCombo: { globalToggle }), store)
    }

    @Test func rejectsComboOfCustomizableShortcut() {
        let (recorder, store) = makeRecorder()
        recorder.record(ShortcutAction.moveToOtherLane.defaultCombo, for: .delete)
        #expect(store.combo(for: .delete) == ShortcutAction.delete.defaultCombo)
        #expect(recorder.flashingRow == .action(.moveToOtherLane))
    }

    @Test func rejectsComboOfFixedShortcuts() {
        let (recorder, store) = makeRecorder()
        let fixed: [ShortcutAction] = [.newItem, .closePanel, .switchLaneFocus, .edit, .moveSelectionUp, .switchTab3, .copyMarkdown, .undo, .redo]
        for action in fixed {
            recorder.record(action.defaultCombo, for: .newTab)
            #expect(store.combo(for: .newTab) == ShortcutAction.newTab.defaultCombo)
            #expect(recorder.flashingRow == .action(action))
        }
    }

    @Test func rejectsComboOfGlobalToggle() {
        let (recorder, store) = makeRecorder()
        recorder.record(globalToggle, for: .toggleComplete)
        #expect(store.combo(for: .toggleComplete) == ShortcutAction.toggleComplete.defaultCombo)
        #expect(recorder.flashingRow == .globalToggle)

        // And the global toggle can't take an in-app combo.
        #expect(recorder.rejectsConflict(ShortcutAction.delete.defaultCombo, for: .globalToggle))
        #expect(recorder.flashingRow == .action(.delete))
    }

    @Test func deleteTabTakesPartInConflicts() {
        let (recorder, store) = makeRecorder()
        recorder.record(ShortcutAction.deleteTab.defaultCombo, for: .newTab)
        #expect(store.combo(for: .newTab) == ShortcutAction.newTab.defaultCombo)
        #expect(recorder.flashingRow == .action(.deleteTab))
        recorder.record(ShortcutAction.edit.defaultCombo, for: .deleteTab)
        #expect(store.combo(for: .deleteTab) == ShortcutAction.deleteTab.defaultCombo)
        #expect(recorder.flashingRow == .action(.edit))
    }

    @Test func acceptsFreeComboAndOwnCombo() {
        let (recorder, store) = makeRecorder()
        let free = KeyCombo(keyCode: 2, modifierFlags: [.command], displaySymbol: "D")
        recorder.record(free, for: .delete)
        #expect(store.combo(for: .delete) == free)
        #expect(recorder.flashingRow == nil)
        // Re-recording an action's own combo isn't a conflict.
        #expect(!recorder.rejectsConflict(free, for: .action(.delete)))
        #expect(!recorder.rejectsConflict(globalToggle, for: .globalToggle))
    }
}

struct TabRowTests {
    @Test func tabsAreEquallyWideWhileNamesFit() {
        #expect(TabRow.widths(needed: [40, 60], available: 270) == [96, 96])
        #expect(TabRow.widths(needed: [40, 60, 50, 70], available: 296) == [74, 74, 74, 74])
    }

    @Test func longNameTakesRoomFromShortOnes() {
        #expect(TabRow.widths(needed: [40, 116, 50, 60], available: 296) == [60, 116, 60, 60])
        #expect(TabRow.widths(needed: [150], available: 270) == [150])
    }

    @Test func onlyTheLongestAreCutWhenNothingFits() {
        #expect(TabRow.widths(needed: [40, 200, 56, 150], available: 296) == [40, 100, 56, 100])
    }
}

@MainActor
struct PersistenceTests {
    /// A fresh temporary folder per test, so nothing touches the real data folder.
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("todoBarTests-\(UUID().uuidString)", isDirectory: true)
    var dataFile: URL { directory.appendingPathComponent("data.json") }

    func contents() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    }

    /// Makes data.json (or the folder) unreadable / unwritable for one test, then puts it back.
    func withPermissions(_ mode: Int, on url: URL, _ body: () throws -> Void) throws {
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path) }
        try body()
    }

    @Test func saveThenLoadRoundTrips() throws {
        let item = TodoItem(text: "a", isDone: true)
        let data = AppData(tabs: [TodoTab(name: "Main", nowItems: [item]), TodoTab(name: "Work", nextItems: [TodoItem(text: "b")])],
                           activeTabIndex: 1)
        try PersistenceManager.save(data, to: directory)
        #expect(PersistenceManager.load(from: directory) == .loaded(data))
    }

    @Test func missingFileGivesDefaultDataAndSavesIt() throws {
        guard case .loaded(let loaded) = PersistenceManager.load(from: directory) else {
            Issue.record("expected .loaded")
            return
        }
        #expect(loaded.tabs.map(\.name) == ["Main"])
        #expect(loaded.tabs[0].nowItems.isEmpty && loaded.tabs[0].nextItems.isEmpty)
        #expect(try contents() == ["data.json"])
    }

    @Test func corruptFileIsQuarantinedAndStartsFresh() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: dataFile)

        guard case .startedFresh(let fresh) = PersistenceManager.load(from: directory) else {
            Issue.record("expected .startedFresh")
            return
        }
        #expect(fresh.tabs.map(\.name) == ["Main"])

        let files = try contents()
        #expect(files.count == 2)
        #expect(files.contains("data.json"))
        let quarantined = try #require(files.first { $0.hasPrefix("data.json.corrupt-") })
        // The corrupt bytes are kept, not deleted.
        #expect(try Data(contentsOf: directory.appendingPathComponent(quarantined)) == Data("not json".utf8))
        // And the fresh list was saved.
        #expect(PersistenceManager.load(from: directory) == .loaded(fresh))
    }

    @Test func unreadableFileIsLeftAloneAndNothingIsWritten() throws {
        let data = AppData(tabs: [TodoTab(name: "Mine", nowItems: [TodoItem(text: "keep")])])
        try PersistenceManager.save(data, to: directory)
        let bytes = try Data(contentsOf: dataFile)

        try withPermissions(0o000, on: dataFile) {
            #expect(PersistenceManager.load(from: directory) == .unreadable)
        }
        #expect(try contents() == ["data.json"])
        #expect(try Data(contentsOf: dataFile) == bytes)
        // Retry once it's readable again.
        #expect(PersistenceManager.load(from: directory) == .loaded(data))
    }

    @Test func corruptFileThatCantBeMovedAsideIsNotOverwritten() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: dataFile)

        try withPermissions(0o555, on: directory) {
            #expect(PersistenceManager.load(from: directory) == .unreadable)
        }
        #expect(try contents() == ["data.json"])
        #expect(try Data(contentsOf: dataFile) == Data("not json".utf8))
    }

    @Test func outOfRangeActiveTabFallsBackToFirstTab() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let json = #"{"version": 1, "activeTabIndex": 7, "tabs": [{"id": "\#(UUID().uuidString)", "name": "Main", "nowItems": [], "nextItems": []}]}"#
        try Data(json.utf8).write(to: dataFile)

        guard case .loaded(let loaded) = PersistenceManager.load(from: directory) else {
            Issue.record("expected .loaded")
            return
        }
        #expect(loaded.activeTabIndex == 7)
        let store = TodoStore(data: loaded, save: { _ in })
        #expect(store.activeTabIndex == 0)
    }

    func mode(_ url: URL) throws -> Int {
        try #require(FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int)
    }

    @Test func dataIsOwnerOnly() throws {
        try PersistenceManager.save(.defaultData, to: directory)
        #expect(try mode(directory) == 0o700)
        #expect(try mode(dataFile) == 0o600)
        // Every save writes a new file; it's owner-only too.
        try PersistenceManager.save(.defaultData, to: directory)
        #expect(try mode(dataFile) == 0o600)
        // A fresh start (missing file) as well.
        try FileManager.default.removeItem(at: dataFile)
        _ = PersistenceManager.load(from: directory)
        #expect(try mode(dataFile) == 0o600)
    }

    @Test func loadTightensFilesFromOlderVersions() throws {
        try PersistenceManager.save(.defaultData, to: directory)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: dataFile.path)
        _ = PersistenceManager.load(from: directory)
        #expect(try mode(directory) == 0o700)
        #expect(try mode(dataFile) == 0o600)
    }

    @Test func failedSaveIsReportedAndRetryWritesTheData() throws {
        let item = TodoItem(text: "a")
        let data = AppData(tabs: [TodoTab(name: "Main", nowItems: [item])])
        try PersistenceManager.save(data, to: directory)
        let store = TodoStore(data: data, save: { [directory] in try PersistenceManager.save($0, to: directory) })

        try withPermissions(0o555, on: directory) {
            store.toggleComplete(itemID: item.id, lane: .now, tabIndex: 0)
            #expect(store.saveFailed)
            // The file still has the old data; the change is only in memory.
            #expect(PersistenceManager.load(from: directory) == .loaded(data))
        }

        store.retrySave()
        #expect(!store.saveFailed)
        guard case .loaded(let onDisk) = PersistenceManager.load(from: directory) else {
            Issue.record("expected .loaded")
            return
        }
        #expect(onDisk.tabs[0].nowItems[0].isDone)
    }

    @Test func nextWorkingSaveClearsTheFailure() {
        struct DiskFull: Error {}
        let item = TodoItem(text: "a")
        // Fails while the item is done: the first toggle's save fails, the second's works.
        let store = TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: [item])]),
                              save: { if $0.tabs[0].nowItems[0].isDone { throw DiskFull() } })
        store.toggleComplete(itemID: item.id, lane: .now, tabIndex: 0)
        #expect(store.saveFailed)
        store.toggleComplete(itemID: item.id, lane: .now, tabIndex: 0)
        #expect(!store.saveFailed)
    }

    // MARK: - Store after a load

    @Test func unreadableLoadMakesStoreReadOnlyUntilRetrySucceeds() {
        var saves = 0
        let item = TodoItem(text: "a")
        let store = TodoStore(data: .defaultData, save: { _ in saves += 1 })
        store.apply(.unreadable)
        let shown = store.data
        #expect(store.isReadOnly)

        store.addTab()
        store.deleteTab(id: shown.tabs[0].id)
        store.startNewRow(in: .now, afterID: nil)
        store.renameTab(id: shown.tabs[0].id, newName: "x")
        store.undo()
        #expect(store.data == shown)
        #expect(store.newRowLane == nil && store.renamingTabID == nil)
        #expect(saves == 0)

        let real = AppData(tabs: [TodoTab(name: "Main", nowItems: [item])])
        store.apply(.loaded(real))
        #expect(!store.isReadOnly)
        #expect(store.data == real)
        store.toggleComplete(itemID: item.id, lane: .now, tabIndex: 0)
        #expect(saves == 1)
    }

    @Test func startedFreshIsReportedOnce() {
        let store = TodoStore(data: .defaultData, save: { _ in })
        #expect(!store.startedFreshFromCorrupt)
        store.apply(.startedFresh(.defaultData))
        #expect(store.startedFreshFromCorrupt)
        #expect(!store.isReadOnly)
    }

    @Test func loadClearsUndoHistory() {
        let store = TodoStore(data: .defaultData, save: { _ in })
        store.addTab()
        let loaded = AppData.defaultData
        store.apply(.loaded(loaded))
        store.undo()
        #expect(store.data == loaded)
    }
}

@MainActor
struct AppearanceTests {
    @Test func savedChoiceDefaultsToSystem() {
        let defaults = UserDefaults(suiteName: "todoBarTests.\(UUID().uuidString)")!
        #expect(Appearance.saved(in: defaults) == .system)
        defaults.set("dark", forKey: Appearance.defaultsKey)
        #expect(Appearance.saved(in: defaults) == .dark)
        defaults.set("sepia", forKey: Appearance.defaultsKey)
        #expect(Appearance.saved(in: defaults) == .system)
    }

    @Test func choicesMapToAppKitAppearances() {
        #expect(Appearance.system.nsAppearance == nil)
        #expect(Appearance.light.nsAppearance?.name == .aqua)
        #expect(Appearance.dark.nsAppearance?.name == .darkAqua)
    }
}

@MainActor
struct SettingsPlacementTests {
    let screen = NSRect(x: 0, y: 0, width: 1440, height: 875)
    let size = NSSize(width: 440, height: 300)

    @Test func goesLeftOfPanelTopAligned() throws {
        let panel = NSRect(x: 1000, y: 500, width: 320, height: 375)
        let origin = try #require(SettingsWindowController.origin(for: size, besidePanel: panel, in: screen))
        let frame = NSRect(origin: origin, size: size)
        #expect(!frame.intersects(panel))
        #expect(frame.maxX == panel.minX - Theme.settingsPanelGap)
        #expect(frame.maxY == panel.maxY)
    }

    @Test func goesRightWhenNoRoomOnTheLeft() throws {
        let panel = NSRect(x: 100, y: 500, width: 320, height: 375)
        let origin = try #require(SettingsWindowController.origin(for: size, besidePanel: panel, in: screen))
        #expect(origin.x == panel.maxX + Theme.settingsPanelGap)
        #expect(!NSRect(origin: origin, size: size).intersects(panel))
    }

    @Test func staysOnScreenAndGivesUpWithoutRoom() {
        // A short screen: the window is pushed up to stay on it, still beside the panel.
        let short = NSRect(x: 0, y: 0, width: 1440, height: 400)
        let panel = NSRect(x: 1000, y: 0, width: 320, height: 200)
        let origin = SettingsWindowController.origin(for: size, besidePanel: panel, in: short)
        #expect(origin?.y == 0)
        // Neither side fits: no placement (Settings stays where it was).
        let narrow = NSRect(x: 0, y: 0, width: 800, height: 875)
        #expect(SettingsWindowController.origin(for: size, besidePanel: NSRect(x: 240, y: 500, width: 320, height: 375), in: narrow) == nil)
    }
}

@MainActor
struct SettingsTabTests {
    @Test func everyOpeningStartsOnGeneral() throws {
        let controller = SettingsWindowController(shortcutStore: ShortcutStore(defaults: UserDefaults(suiteName: "todoBarTests.\(UUID().uuidString)")!))
        let window = try #require(controller.window)
        let tabs = try #require(window.contentViewController as? NSTabViewController)
        defer { window.close() }

        tabs.selectedTabViewItemIndex = 1
        controller.show(besidePanel: nil)
        #expect(tabs.selectedTabViewItemIndex == 0)

        // Already open: choosing Settings… again doesn't yank it off the tab in use.
        tabs.selectedTabViewItemIndex = 1
        controller.show(besidePanel: nil)
        #expect(tabs.selectedTabViewItemIndex == 1)

        // Closed and reopened: back to General.
        window.close()
        controller.show(besidePanel: nil)
        #expect(tabs.selectedTabViewItemIndex == 0)
    }
}

@MainActor
struct MarkdownExportTests {
    @Test func tabExportsNowThenNextAsChecklists() {
        let tab = TodoTab(name: "Main",
                          nowItems: [TodoItem(text: "Write notes"), TodoItem(text: "Reply to Sam", isDone: true)],
                          nextItems: [TodoItem(text: "Plan week")])
        #expect(MarkdownExporter.markdown(for: tab) == """
            ## Now
            - [ ] Write notes
            - [x] Reply to Sam

            ## Next
            - [ ] Plan week
            """)
    }

    @Test func emptyLanesKeepTheirHeadings() {
        #expect(MarkdownExporter.markdown(for: TodoTab(name: "Empty")) == "## Now\n\n## Next")
    }
}

@MainActor
struct LogPrivacyTests {
    @Test func releaseErrorTextHasNoPathOrContents() throws {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let missing = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/todoBarTests-missing-\(UUID().uuidString)/data.json")
        let readError = try #require(throws: (any Error).self) { try Data(contentsOf: missing) }
        // The full error does carry the path — which is why Release doesn't log it.
        #expect("\(readError)".contains(home))
        #expect(Logger.releaseDescription(of: readError) == "NSCocoaErrorDomain 260")

        struct T: Decodable { let text: Int }
        let decodeError = try #require(throws: (any Error).self) {
            try JSONDecoder().decode(T.self, from: Data(#"{"text": "Buy ring for Sam"}"#.utf8))
        }
        #expect(!Logger.releaseDescription(of: decodeError).contains("Sam"))
    }
}

struct PanelFocusRestoreTests {
    @Test func restoresWhenClosedFromTodoBar() {
        #expect(TodoPanelController.shouldRestoreFocus(restoreFocus: true, todoBarIsActive: true, settingsVisible: false, previousAppRunning: true))
    }

    @Test func leavesFocusAloneWhenAnotherAppWasClicked() {
        #expect(!TodoPanelController.shouldRestoreFocus(restoreFocus: false, todoBarIsActive: true, settingsVisible: false, previousAppRunning: true))
    }

    @Test func leavesFocusAloneWhenTodoBarIsNoLongerActive() {
        #expect(!TodoPanelController.shouldRestoreFocus(restoreFocus: true, todoBarIsActive: false, settingsVisible: false, previousAppRunning: true))
    }

    @Test func staysOnTodoBarWhileSettingsIsOpen() {
        #expect(!TodoPanelController.shouldRestoreFocus(restoreFocus: true, todoBarIsActive: true, settingsVisible: true, previousAppRunning: true))
    }

    @Test func doesNothingWhenThePreviousAppQuit() {
        #expect(!TodoPanelController.shouldRestoreFocus(restoreFocus: true, todoBarIsActive: true, settingsVisible: false, previousAppRunning: false))
    }
}
