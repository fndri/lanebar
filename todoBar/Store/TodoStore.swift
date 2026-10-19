import Combine
import Foundation

final class TodoStore: ObservableObject {
    @Published private(set) var data: AppData

    init() {
        self.data = PersistenceManager.load()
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

    private func persist() {
        PersistenceManager.save(data)
    }
}
