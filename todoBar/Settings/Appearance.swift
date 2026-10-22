import AppKit

/// Settings → General → Appearance, stored in UserDefaults and applied to the whole app.
enum Appearance: String, CaseIterable {
    case system, light, dark

    static let defaultsKey = "appearance"

    static func saved(in defaults: UserDefaults = .standard) -> Appearance {
        defaults.string(forKey: defaultsKey).flatMap(Appearance.init(rawValue:)) ?? .system
    }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    /// Nil follows the system.
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    /// App-wide, so the panel and the Settings window both change right away.
    func apply() {
        NSApp.appearance = nsAppearance
    }
}
