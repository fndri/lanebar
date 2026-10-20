import AppKit
import Combine

final class ShortcutStore: ObservableObject {
    @Published private(set) var bindings: [ShortcutAction: KeyCombo]

    private static let defaultsKey = "shortcutBindings"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
           let decoded = try? JSONDecoder().decode([ShortcutAction: KeyCombo].self, from: data) {
            bindings = decoded
        } else {
            bindings = Self.defaultBindings()
        }
    }

    static func defaultBindings() -> [ShortcutAction: KeyCombo] {
        Dictionary(uniqueKeysWithValues: ShortcutAction.allCases.map { ($0, $0.defaultCombo) })
    }

    func combo(for action: ShortcutAction) -> KeyCombo? {
        bindings[action]
    }

    func action(matching event: NSEvent) -> ShortcutAction? {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let combo = KeyCombo(keyCode: event.keyCode, modifierFlags: modifiers, displaySymbol: "")
        return bindings.first(where: { $0.value.matches(combo) })?.key
    }

    func conflictingAction(for combo: KeyCombo, excluding action: ShortcutAction) -> ShortcutAction? {
        bindings.first(where: { $0.key != action && $0.value.matches(combo) })?.key
    }

    func setCombo(_ combo: KeyCombo?, for action: ShortcutAction) {
        if let combo {
            bindings[action] = combo
        } else {
            bindings.removeValue(forKey: action)
        }
        persist()
    }

    func restoreDefaults() {
        bindings = Self.defaultBindings()
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(bindings) else { return }
        UserDefaults.standard.set(data, forKey: Self.defaultsKey)
    }
}
