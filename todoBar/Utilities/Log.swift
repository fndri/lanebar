import Foundation
import os

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.todo.todoBar"

    static let input = Logger(subsystem: subsystem, category: "input")
    static let focus = Logger(subsystem: subsystem, category: "focus")
    static let store = Logger(subsystem: subsystem, category: "store")
}
