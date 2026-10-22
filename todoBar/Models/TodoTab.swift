import Foundation

struct TodoTab: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var nowItems: [TodoItem]
    var nextItems: [TodoItem]

    init(id: UUID = UUID(), name: String, nowItems: [TodoItem] = [], nextItems: [TodoItem] = []) {
        self.id = id
        self.name = name
        self.nowItems = nowItems
        self.nextItems = nextItems
    }

    /// One lane's items, so code that works on either lane is written once.
    subscript(lane: Lane) -> [TodoItem] {
        get {
            switch lane {
            case .now: return nowItems
            case .next: return nextItems
            }
        }
        set {
            switch lane {
            case .now: nowItems = newValue
            case .next: nextItems = newValue
            }
        }
    }
}
