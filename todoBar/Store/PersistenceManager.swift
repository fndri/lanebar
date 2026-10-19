import Foundation

enum PersistenceManager {
    private static let directoryURL: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupport.appendingPathComponent("todoBar", isDirectory: true)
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
            NSLog("todoBar: failed to decode data.json (\(error)). Quarantining corrupt file and starting fresh.")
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
            NSLog("todoBar: failed to save data.json: \(error)")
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
            NSLog("todoBar: failed to quarantine corrupt data.json: \(error)")
        }
    }
}
