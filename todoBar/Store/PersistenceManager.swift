import Foundation
import os

enum PersistenceManager {
    // From the build configuration, not the bundle id, so a Debug build can't reach the real
    // data even before its per-configuration bundle id is set.
    #if DEBUG
    private static let folderName = "todoBar Dev"
    #else
    private static let folderName = "todoBar"
    #endif

    private static let directoryURL: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupport.appendingPathComponent(folderName, isDirectory: true)
    }()

    private static let fileURL: URL = directoryURL.appendingPathComponent("data.json")

    static func load() -> AppData {
        ensureDirectoryExists()

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            let fresh = AppData.defaultData
            save(fresh)
            return fresh
        }

        do {
            let raw = try Data(contentsOf: fileURL)
            return try JSONDecoder().decode(AppData.self, from: raw)
        } catch {
            Logger.store.error("failed to decode data.json (\(error, privacy: .public)). Quarantining corrupt file and starting fresh.")
            quarantineCorruptFile()
            let fresh = AppData.defaultData
            save(fresh)
            return fresh
        }
    }

    static func save(_ data: AppData) {
        ensureDirectoryExists()
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let encoded = try encoder.encode(data)
            try encoded.write(to: fileURL, options: .atomic)
        } catch {
            Logger.store.error("failed to save data.json: \(error, privacy: .public)")
        }
    }

    private static func ensureDirectoryExists() {
        if !FileManager.default.fileExists(atPath: directoryURL.path) {
            try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
    }

    private static func quarantineCorruptFile() {
        let timestamp = Int(Date().timeIntervalSince1970)
        let quarantineURL = directoryURL.appendingPathComponent("data.json.corrupt-\(timestamp)")
        do {
            try FileManager.default.moveItem(at: fileURL, to: quarantineURL)
        } catch {
            Logger.store.error("failed to quarantine corrupt data.json: \(error, privacy: .public)")
        }
    }
}
