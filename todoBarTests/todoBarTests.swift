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

    @Test func mutationsPersist() {
        var saves = 0
        let store = TodoStore(data: AppData(tabs: [TodoTab(name: "Main", nowItems: [a])]), save: { _ in saves += 1 })
        store.toggleComplete(itemID: a.id, lane: .now, tabIndex: 0)
        #expect(saves == 1)
    }
}
