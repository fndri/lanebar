import AppKit
import Carbon.HIToolbox

struct KeyCombo: Codable, Equatable {
    /// Where the key is on a US keyboard; see `usKeyCode`.
    var keyCode: UInt16
    var modifierFlags: UInt
    var displaySymbol: String

    init(keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags, displaySymbol: String) {
        self.keyCode = keyCode
        self.modifierFlags = modifierFlags.intersection(.deviceIndependentFlagsMask).rawValue
        self.displaySymbol = displaySymbol
    }

    init(_ event: NSEvent) {
        self.init(
            keyCode: Self.usKeyCode(for: event.keyCode, modifiers: event.modifierFlags),
            modifierFlags: event.modifierFlags, displaySymbol: Self.symbol(for: event)
        )
    }

    /// Letters are where a US keyboard has them, so ⌘Z is the key that types Z on every layout.
    private static let letterKeyCodes: [String: UInt16] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13,
        "e": 14, "r": 15, "y": 16, "t": 17, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46
    ]
    private static let letterPositions = Set(letterKeyCodes.values)

    static func usKeyCode(for keyCode: UInt16, modifiers: NSEvent.ModifierFlags, layout: Data? = currentLayout) -> UInt16 {
        guard let layout, let typed = character(for: keyCode, command: modifiers.contains(.command), layout: layout) else { return keyCode }
        if let letter = letterKeyCodes[typed] { return letter }
        // Another key where the US has a letter (the French comma at M) must not pass for that letter.
        return letterPositions.contains(keyCode) ? keyCode | 0x100 : keyCode
    }

    /// The Latin layout in use, also while typing Korean or another non-Latin script.
    private static var currentLayout: Data? {
        layoutData(of: TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue())
    }

    static func layoutData(of source: TISInputSource) -> Data? {
        TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
            .map { Unmanaged<CFData>.fromOpaque($0).takeUnretainedValue() as Data }
    }

    /// `command` matters: some layouts, such as Dvorak – QWERTY ⌘, move their letters while it's held.
    private static func character(for keyCode: UInt16, command: Bool, layout: Data) -> String? {
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = layout.withUnsafeBytes { bytes in
            UCKeyTranslate(
                bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self), keyCode, UInt16(kUCKeyActionDown),
                command ? UInt32(cmdKey >> 8) : 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                &deadKeys, characters.count, &length, &characters
            )
        }
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length).lowercased()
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
