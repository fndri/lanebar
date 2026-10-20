import Combine
import Foundation
import SwiftUI

final class TodoStore: ObservableObject {
    @Published private(set) var data: AppData

    @Published var focusedLane: Lane = .now
    @Published var selectedNowID: UUID?
    @Published var selectedLtrID: UUID?
    @Published var editingItemID: UUID?
    @Published var renamingTabID: UUID?
    @Published var nowInputText: String = ""
    @Published var ltrInputText: String = ""

    static let maxTabCount = 4

    init() {
        self.data = PersistenceManager.load()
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

    func inputTextBinding(for lane: Lane) -> Binding<String> {
        Binding(
            get: { lane == .now ? self.nowInputText : self.ltrInputText },
            set: { newValue in
                switch lane {
                case .now: self.nowInputText = newValue
                case .ltr: self.ltrInputText = newValue
                }
            }
        )
    }

    func submitCurrentInput(tabIndex: Int) {
        switch focusedLane {
        case .now:
            addItem(text: nowInputText, lane: .now, tabIndex: tabIndex)
            nowInputText = ""
        case .ltr:
            addItem(text: ltrInputText, lane: .ltr, tabIndex: tabIndex)
            ltrInputText = ""
        }
    }

    func addItem(text: String, lane: Lane, tabIndex: Int) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, data.tabs.indices.contains(tabIndex) else { return }
        let item = TodoItem(text: trimmed)
        switch lane {
        case .now:
            data.tabs[tabIndex].nowItems.append(item)
        case .ltr:
            data.tabs[tabIndex].ltrItems.append(item)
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

    private func resetUIStateForTabSwitch() {
        clearSelection()
        editingItemID = nil
        focusedLane = .now
    }

    private func persist() {
        PersistenceManager.save(data)
    }
}
