import AppKit

struct KeyCombo: Codable, Equatable {
    var keyCode: UInt16
    var modifierFlags: UInt
    var displaySymbol: String

    init(keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags, displaySymbol: String) {
        self.keyCode = keyCode
        self.modifierFlags = modifierFlags.intersection(.deviceIndependentFlagsMask).rawValue
        self.displaySymbol = displaySymbol
    }

    /// Only ⌘⌃⌥⇧ count: AppKit adds .numericPad/.function to arrow-key events (so recorded
    /// arrow combos carry them) while hardcoded defaults don't.
    private static let comparedModifiers = NSEvent.ModifierFlags([.command, .control, .option, .shift]).rawValue

    func matches(_ other: KeyCombo) -> Bool {
        keyCode == other.keyCode
            && modifierFlags & Self.comparedModifiers == other.modifierFlags & Self.comparedModifiers
    }

    var displayString: String {
        let flags = NSEvent.ModifierFlags(rawValue: modifierFlags)
        var parts: [String] = []
        if flags.contains(.control) { parts.append("⌃") }
        if flags.contains(.option) { parts.append("⌥") }
        if flags.contains(.shift) { parts.append("⇧") }
        if flags.contains(.command) { parts.append("⌘") }
        parts.append(displaySymbol)
        return parts.joined()
    }

    static func symbol(for event: NSEvent) -> String {
        switch event.keyCode {
        case 36: return "↩"
        case 48: return "⇥"
        case 49: return "Space"
        case 51: return "⌫"
        case 53: return "⎋"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        default:
            if let chars = event.charactersIgnoringModifiers, !chars.isEmpty {
                return chars.uppercased()
            }
            return "Key\(event.keyCode)"
        }
    }
}
