import AppKit

enum ShortcutGroup: String, CaseIterable {
    case global = "Global"
    case items = "Items"
    case tabs = "Tabs"
    case other = "Other"
}

enum ShortcutAction: String, CaseIterable, Codable, Hashable {
    case newItem
    case moveSelectionUp
    case moveSelectionDown
    case switchLaneFocus
    case moveToOtherLane
    case toggleComplete
    case edit
    case delete
    case reorderUp
    case reorderDown
    case switchTab1
    case switchTab2
    case switchTab3
    case switchTab4
    case newTab
    case deleteTab
    case undo
    case redo
    case copyMarkdown
    case closePanel

    var group: ShortcutGroup {
        switch self {
        case .newItem, .moveSelectionUp, .moveSelectionDown, .switchLaneFocus, .moveToOtherLane,
             .toggleComplete, .edit, .delete, .reorderUp, .reorderDown:
            return .items
        case .switchTab1, .switchTab2, .switchTab3, .switchTab4, .newTab, .deleteTab:
            return .tabs
        case .undo, .redo, .copyMarkdown, .closePanel:
            return .other
        }
    }

    var displayName: String {
        switch self {
        case .newItem: return "New Item"
        case .moveSelectionUp: return "Move Selection Up"
        case .moveSelectionDown: return "Move Selection Down"
        case .switchLaneFocus: return "Switch Lane Focus"
        case .moveToOtherLane: return "Move to Other Lane"
        case .toggleComplete: return "Toggle Complete"
        case .edit: return "Edit"
        case .delete: return "Delete"
        case .reorderUp: return "Move Item Up"
        case .reorderDown: return "Move Item Down"
        case .switchTab1: return "Switch to Tab 1"
        case .switchTab2: return "Switch to Tab 2"
        case .switchTab3: return "Switch to Tab 3"
        case .switchTab4: return "Switch to Tab 4"
        case .newTab: return "New Tab"
        case .deleteTab: return "Delete Tab"
        case .undo: return "Undo"
        case .redo: return "Redo"
        case .copyMarkdown: return "Copy as Markdown"
        case .closePanel: return "Close Panel"
        }
    }

    var defaultCombo: KeyCombo {
        switch self {
        case .newItem: return KeyCombo(keyCode: 36, modifierFlags: [], displaySymbol: "↩")
        case .moveSelectionUp: return KeyCombo(keyCode: 126, modifierFlags: [], displaySymbol: "↑")
        case .moveSelectionDown: return KeyCombo(keyCode: 125, modifierFlags: [], displaySymbol: "↓")
        case .switchLaneFocus: return KeyCombo(keyCode: 48, modifierFlags: [], displaySymbol: "⇥")
        case .moveToOtherLane: return KeyCombo(keyCode: 46, modifierFlags: [.command], displaySymbol: "M")
        case .toggleComplete: return KeyCombo(keyCode: 49, modifierFlags: [], displaySymbol: "Space")
        case .edit: return KeyCombo(keyCode: 14, modifierFlags: [], displaySymbol: "E")
        case .delete: return KeyCombo(keyCode: 51, modifierFlags: [.command], displaySymbol: "⌫")
        case .reorderUp: return KeyCombo(keyCode: 126, modifierFlags: [.option], displaySymbol: "↑")
        case .reorderDown: return KeyCombo(keyCode: 125, modifierFlags: [.option], displaySymbol: "↓")
        case .switchTab1: return KeyCombo(keyCode: 18, modifierFlags: [.command], displaySymbol: "1")
        case .switchTab2: return KeyCombo(keyCode: 19, modifierFlags: [.command], displaySymbol: "2")
        case .switchTab3: return KeyCombo(keyCode: 20, modifierFlags: [.command], displaySymbol: "3")
        case .switchTab4: return KeyCombo(keyCode: 21, modifierFlags: [.command], displaySymbol: "4")
        case .newTab: return KeyCombo(keyCode: 17, modifierFlags: [.command], displaySymbol: "T")
        case .deleteTab: return KeyCombo(keyCode: 13, modifierFlags: [.command], displaySymbol: "W")
        case .undo: return KeyCombo(keyCode: 6, modifierFlags: [.command], displaySymbol: "Z")
        case .redo: return KeyCombo(keyCode: 6, modifierFlags: [.command, .shift], displaySymbol: "Z")
        case .copyMarkdown: return KeyCombo(keyCode: 8, modifierFlags: [.command, .shift], displaySymbol: "C")
        case .closePanel: return KeyCombo(keyCode: 53, modifierFlags: [], displaySymbol: "⎋")
        }
    }

    /// Only these can be rebound in Settings; every other action always uses its default.
    var isCustomizable: Bool {
        switch self {
        case .moveToOtherLane, .toggleComplete, .delete, .reorderUp, .reorderDown, .newTab, .deleteTab:
            return true
        default:
            return false
        }
    }
}
