import AppKit
import Combine

final class ShortcutStore: ObservableObject {
    @Published private(set) var bindings: [ShortcutAction: KeyCombo] = [:]

    /// Only what the user changed (nil = deliberately unbound). Every other action follows its
    /// current defaultCombo, so a changed default reaches users who never customized that action.
    private var overrides: [ShortcutAction: KeyCombo?] = [:]
    private let defaults: UserDefaults

    private static let defaultsKey = "shortcutBindings"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.defaultsKey),
           let decoded = try? JSONDecoder().decode([String: KeyCombo?].self, from: data) {
            for (key, combo) in decoded {
                if let action = ShortcutAction(rawValue: key), action.isCustomizable { overrides[action] = combo }
            }
            // Overrides for actions that are now fixed (or gone) are removed from disk too.
            if overrides.count != decoded.count { persist() }
        }
        applyOverrides()
    }

    func combo(for action: ShortcutAction) -> KeyCombo? {
        bindings[action]
    }

    func action(matching event: NSEvent) -> ShortcutAction? {
        let combo = KeyCombo(keyCode: event.keyCode, modifierFlags: event.modifierFlags, displaySymbol: "")
        return bindings.first(where: { $0.value.matches(combo) })?.key
    }

    func conflictingAction(for combo: KeyCombo, excluding action: ShortcutAction?) -> ShortcutAction? {
        bindings.first(where: { $0.key != action && $0.value.matches(combo) })?.key
    }

    func setCombo(_ combo: KeyCombo?, for action: ShortcutAction) {
        guard action.isCustomizable else { return }
        if let combo, combo.matches(action.defaultCombo) {
            overrides.removeValue(forKey: action)
        } else {
            overrides[action] = .some(combo)
        }
        applyOverrides()
        persist()
    }

    func restoreDefaults() {
        overrides = [:]
        applyOverrides()
        persist()
    }

    private func applyOverrides() {
        var result = Dictionary(uniqueKeysWithValues: ShortcutAction.allCases.map { ($0, $0.defaultCombo) })
        for (action, combo) in overrides { result[action] = combo }
        bindings = result
    }

    private func persist() {
        let byName = Dictionary(uniqueKeysWithValues: overrides.map { ($0.key.rawValue, $0.value) })
        guard let data = try? JSONEncoder().encode(byName) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}
