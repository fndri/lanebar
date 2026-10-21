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
        var savedCount = 0
        if let data = defaults.data(forKey: Self.defaultsKey),
           let decoded = try? JSONDecoder().decode([String: KeyCombo?].self, from: data) {
            savedCount = decoded.count
            for (key, combo) in decoded {
                if let action = ShortcutAction(rawValue: key), action.isCustomizable { overrides[action] = combo }
            }
        }
        dropCollidingOverrides()
        // Overrides for actions that are now fixed, gone, or colliding are removed from disk too.
        if overrides.count != savedCount { persist() }
    }

    /// A saved combo can collide with another binding once defaults change (e.g. an action became
    /// fixed and went back to its default). Colliding overrides fall back to their defaults;
    /// repeated because a restored default can itself collide with another override.
    private func dropCollidingOverrides() {
        while true {
            applyOverrides()
            let colliding = overrides.compactMap { action, combo in
                combo.flatMap { conflictingAction(for: $0, excluding: action) } == nil ? nil : action
            }
            if colliding.isEmpty { return }
            colliding.forEach { overrides.removeValue(forKey: $0) }
        }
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
