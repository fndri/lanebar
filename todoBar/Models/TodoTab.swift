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
}
