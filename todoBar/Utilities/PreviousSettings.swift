import Foundation

/// The app used to be called todoBar. Its settings live under the old bundle id, so the first
/// launch as Lanebar copies them over. (PersistenceManager does the same for the list itself.)
enum PreviousSettings {
    static let importedKey = "importedPreviousSettings"

    static func importOnce() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let previousID = bundleID.replacingOccurrences(of: "Lanebar", with: "todoBar")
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
