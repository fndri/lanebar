import Foundation
import Testing
@testable import todoBar

@MainActor
struct TodoStoreTests {
    let a = TodoItem(text: "a")
    let b = TodoItem(text: "b")
    let c = TodoItem(text: "c")

    func makeStore(now: [TodoItem] = [], ltr: [TodoItem] = []) -> TodoStore {
        TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: now, ltrItems: ltr)]), save: { _ in })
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
        store.selectedLtrID = a.id
        store.moveSelection(in: .ltr, tabIndex: 0, delta: 1)
        #expect(store.selectedLtrID == nil)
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
        store.startNewRow(in: .ltr, afterID: nil)
        store.newRowText = "x"
        store.commitNewRow(tabIndex: 0)
        let saved = store.items(in: .ltr, tabIndex: 0)
        store.newRowText = "   "
        store.commitNewRow(tabIndex: 0)

        #expect(saved.map(\.text) == ["x"])
        #expect(store.newRowLane == nil)
        #expect(store.selectedLtrID == saved.first?.id)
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
        let store = makeStore(now: [a, b], ltr: [c])
        store.selectedNowID = a.id
        store.moveSelectedToOtherLane(from: .now, tabIndex: 0)
        #expect(store.items(in: .now, tabIndex: 0) == [b])
        #expect(store.items(in: .ltr, tabIndex: 0) == [c, a])
        #expect(store.selectedNowID == nil)
        #expect(store.selectedLtrID == a.id)
        #expect(store.focusedLane == .ltr)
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
        #expect(store.rows(in: .ltr, tabIndex: 0) == [])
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
        let store = makeStore(now: [a, b], ltr: [c])
        store.selectedNowID = a.id
        #expect(store.perform(.newItem))
        #expect(store.newRowLane == .now)
        #expect(store.newRowInsertAfterID == a.id)

        store.discardNewRow()
        store.clearSelection()
        store.focusedLane = .ltr
        #expect(store.perform(.newItem))
        #expect(store.rows(in: .ltr, tabIndex: 0) == [.item(c), .newRow])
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
        #expect(store.focusedLane == .ltr)
        #expect(store.perform(.switchLaneFocus))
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
        let store = makeStore(now: [a, b], ltr: [c])
        store.selectedNowID = a.id
        store.focusedLane = .ltr
        store.selectedLtrID = c.id
        #expect(store.perform(.toggleComplete))
        #expect(store.items(in: .ltr, tabIndex: 0).first?.isDone == true)
        #expect(store.items(in: .now, tabIndex: 0).first?.isDone == false)

        store.focusedLane = .now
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
        store.focusedLane = .ltr
        #expect(store.perform(.switchTab1))
        #expect(store.activeTabIndex == 0)
        #expect(store.focusedLane == .now)
        #expect(store.perform(.nextTab))
        #expect(store.activeTabIndex == 1)
        #expect(store.perform(.nextTab))
        #expect(store.activeTabIndex == 0)
        #expect(store.perform(.previousTab))
        #expect(store.activeTabIndex == 1)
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
        #expect(TodoStore.shortcutFires(.delete, hasCommandModifier: true, isEditingText: true))
        for action in [ShortcutAction.moveSelectionUp, .moveSelectionDown, .switchLaneFocus, .newItem, .closePanel] {
            #expect(TodoStore.shortcutFires(action, hasCommandModifier: false, isEditingText: true))
        }
    }

    @Test func mutationsPersist() {
        var saves = 0
        let store = TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: [a])]), save: { _ in saves += 1 })
        store.toggleComplete(itemID: a.id, lane: .now, tabIndex: 0)
        #expect(saves == 1)
    }
}
