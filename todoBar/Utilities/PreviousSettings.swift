import Foundation

/// Until 1.0.0 the bundle id started with io.github.jinyoo1021. Settings live under the bundle id,
/// so the first launch with the new one copies them over.
enum PreviousSettings {
    static let importedKey = "importedPreviousSettings"

    static func importOnce() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let previousID = bundleID.replacingOccurrences(of: "fndri", with: "jinyoo1021")
        guard previousID != bundleID else { return }
        importOnce(UserDefaults.standard.persistentDomain(forName: previousID) ?? [:], into: .standard)
    }

    /// Only once: a setting the user later resets must not come back.
    static func importOnce(_ previous: [String: Any], into defaults: UserDefaults) {
        guard !defaults.bool(forKey: importedKey) else { return }
        for (key, value) in previous where defaults.object(forKey: key) == nil {
            defaults.set(value, forKey: key)
        }
        defaults.set(true, forKey: importedKey)
    }
}
