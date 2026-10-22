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

    enum LoadResult: Equatable {
        /// Read and decoded — or the file was missing and default data was saved.
        case loaded(AppData)
        /// The file was corrupt: it was kept as data.json.corrupt-<time> and this fresh data saved.
        case startedFresh(AppData)
        /// The file is there but couldn't be read. Nothing was written.
        case unreadable
    }

    private static let readAttempts = 3

    static func load(from directory: URL = defaultDirectory) -> LoadResult {
        ensureDirectoryExists(directory)
        let raw: Data
        do {
            raw = try read(fileURL(in: directory))
        } catch CocoaError.fileReadNoSuchFile {
            let fresh = AppData.defaultData
            try? save(fresh, to: directory)  // if this fails, the next change's save reports it
            return .loaded(fresh)
        } catch {
            Logger.store.error("failed to read data.json (\(error, privacy: .public)). Read-only until a retry succeeds.")
            return .unreadable
        }

        do {
            return .loaded(try JSONDecoder().decode(AppData.self, from: raw))
        } catch {
            Logger.store.error("failed to decode data.json (\(error, privacy: .public)). Quarantining corrupt file and starting fresh.")
            // Saving fresh data over a file we couldn't move aside would destroy it.
            guard quarantineCorruptFile(in: directory) else { return .unreadable }
            let fresh = AppData.defaultData
            try? save(fresh, to: directory)  // if this fails, the next change's save reports it
            return .startedFresh(fresh)
        }
    }

    /// A file that's there but can't be read gets a few quick retries (a lock or I/O hiccup).
    private static func read(_ file: URL) throws -> Data {
        for _ in 1..<readAttempts {
            do {
                return try Data(contentsOf: file)
            } catch CocoaError.fileReadNoSuchFile {
                break
            } catch {
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
        return try Data(contentsOf: file)
    }

    /// Throws when data.json couldn't be written, so the store can say so.
    static func save(_ data: AppData, to directory: URL = defaultDirectory) throws {
        ensureDirectoryExists(directory)
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let encoded = try encoder.encode(data)
            try encoded.write(to: fileURL(in: directory), options: .atomic)
        } catch {
            Logger.store.error("failed to save data.json: \(error, privacy: .public)")
            throw error
        }
    }

    private static func ensureDirectoryExists(_ directory: URL) {
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    private static func quarantineCorruptFile(in directory: URL) -> Bool {
        let timestamp = Int(Date().timeIntervalSince1970)
        let quarantineURL = directory.appendingPathComponent("data.json.corrupt-\(timestamp)")
        do {
            try FileManager.default.moveItem(at: fileURL(in: directory), to: quarantineURL)
            return true
        } catch {
            Logger.store.error("failed to quarantine corrupt data.json: \(error, privacy: .public)")
            return false
        }
    }
}
