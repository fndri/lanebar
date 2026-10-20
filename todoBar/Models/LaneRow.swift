import Foundation

/// One row of a lane's List: an item, or the in-progress new row.
enum LaneRow: Identifiable, Equatable {
    case item(TodoItem)
    case newRow

    static let newRowID = UUID()

    var id: UUID {
        switch self {
        case .item(let item): return item.id
        case .newRow: return Self.newRowID
        }
    }
}
