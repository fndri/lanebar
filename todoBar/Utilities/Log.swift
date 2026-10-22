import Foundation
import os

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "io.github.jinyoo1021.todoBar"

    static let input = Logger(subsystem: subsystem, category: "input")
    static let focus = Logger(subsystem: subsystem, category: "focus")
    static let store = Logger(subsystem: subsystem, category: "store")

    /// Logs a failure. Debug builds log the whole error; Release builds only its domain and code,
    /// because the whole error can carry the user's home path (NSFilePath) into the system log.
    func failure(_ what: String, _ error: Error) {
        #if DEBUG
        self.error("\(what, privacy: .public): \(error, privacy: .public)")
        #else
        self.error("\(what, privacy: .public): \(Self.releaseDescription(of: error), privacy: .public)")
        #endif
    }

    /// Domain and code only: never a path, file contents or todo text.
    static func releaseDescription(of error: Error) -> String {
        let nsError = error as NSError
        return "\(nsError.domain) \(nsError.code)"
    }
}
