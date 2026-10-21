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

    /// Tests pass a temporary folder instead, so they never touch real data.
    static let defaultDirectory: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupport.appendingPathComponent(folderName, isDirectory: true)
    }()

    private static func fileURL(in directory: URL) -> URL {
        directory.appendingPathComponent("data.json")
    }

    static func load(from directory: URL = defaultDirectory) -> AppData {
        ensureDirectoryExists(directory)
        let file = fileURL(in: directory)

        guard FileManager.default.fileExists(atPath: file.path) else {
            let fresh = AppData.defaultData
            save(fresh, to: directory)
            return fresh
        }

        do {
            let raw = try Data(contentsOf: file)
            return try JSONDecoder().decode(AppData.self, from: raw)
        } catch {
            Logger.store.error("failed to decode data.json (\(error, privacy: .public)). Quarantining corrupt file and starting fresh.")
            quarantineCorruptFile(in: directory)
            let fresh = AppData.defaultData
            save(fresh, to: directory)
            return fresh
        }
    }

    static func save(_ data: AppData, to directory: URL = defaultDirectory) {
        ensureDirectoryExists(directory)
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let encoded = try encoder.encode(data)
            try encoded.write(to: fileURL(in: directory), options: .atomic)
        } catch {
            Logger.store.error("failed to save data.json: \(error, privacy: .public)")
        }
    }

    private static func ensureDirectoryExists(_ directory: URL) {
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    private static func quarantineCorruptFile(in directory: URL) {
        let timestamp = Int(Date().timeIntervalSince1970)
        let quarantineURL = directory.appendingPathComponent("data.json.corrupt-\(timestamp)")
        do {
            try FileManager.default.moveItem(at: fileURL(in: directory), to: quarantineURL)
        } catch {
            Logger.store.error("failed to quarantine corrupt data.json: \(error, privacy: .public)")
        }
    }
}
