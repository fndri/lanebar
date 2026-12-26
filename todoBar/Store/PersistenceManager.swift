import Foundation
import os

enum PersistenceManager {
    // From the build configuration, not the bundle id, so a Debug build can't reach the real
    // data even before its per-configuration bundle id is set.
    #if DEBUG
    private static let folderName = "Lanebar Dev"
    private static let previousFolderName = "todoBar Dev"
    #else
    private static let folderName = "Lanebar"
    private static let previousFolderName = "todoBar"
    #endif

    /// Tests pass a temporary folder instead, so they never touch real data.
    static let defaultDirectory = appSupportFolder(folderName)

    private static func appSupportFolder(_ name: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(name, isDirectory: true)
    }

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

    static func load() -> LoadResult {
        load(from: defaultDirectory, previous: appSupportFolder(previousFolderName))
    }

    /// `previous` is the folder from when the app was called todoBar.
    static func load(from directory: URL, previous: URL? = nil) -> LoadResult {
        ensureDirectoryExists(directory)
        // Starting an empty list here would hide the old one for good.
        if let previous, !importData(from: previous, to: directory) { return .unreadable }
        // Files saved by older versions were readable by other accounts.
        removeGroupAndOtherAccess(fileURL(in: directory))
        let raw: Data
        do {
            raw = try read(fileURL(in: directory))
        } catch CocoaError.fileReadNoSuchFile {
            let fresh = AppData.defaultData
            try? save(fresh, to: directory)  // if this fails, the next change's save reports it
            return .loaded(fresh)
        } catch {
            Logger.store.failure("failed to read data.json; read-only until a retry succeeds", error)
            return .unreadable
        }

        do {
            return .loaded(try JSONDecoder().decode(AppData.self, from: raw))
        } catch {
            Logger.store.failure("failed to decode data.json; quarantining corrupt file and starting fresh", error)
            // Saving fresh data over a file we couldn't move aside would destroy it.
            guard quarantineCorruptFile(in: directory) else { return .unreadable }
            let fresh = AppData.defaultData
            try? save(fresh, to: directory)  // if this fails, the next change's save reports it
            return .startedFresh(fresh)
        }
    }

    /// Copies the old data.json unless the new folder already has one. The old file is left as it
    /// was. False when there is one but it couldn't be copied.
    private static func importData(from previous: URL, to directory: URL) -> Bool {
        guard !FileManager.default.fileExists(atPath: fileURL(in: directory).path) else { return true }
        do {
            try read(fileURL(in: previous)).write(to: fileURL(in: directory), options: .atomic)
            return true
        } catch CocoaError.fileReadNoSuchFile {
            return true
        } catch {
            Logger.store.failure("failed to import data.json from the previous folder", error)
            return false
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
            // An atomic write is a new file each time, created with the default (world-readable) mode.
            removeGroupAndOtherAccess(fileURL(in: directory))
        } catch {
            Logger.store.failure("failed to save data.json", error)
            throw error
        }
    }

    private static func ensureDirectoryExists(_ directory: URL) {
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        removeGroupAndOtherAccess(directory)
    }

    /// Owner-only, so other accounts on the Mac can't read the list: the folder ends up 0700 and
    /// data.json 0600. Only group/other bits are removed — the owner's own bits are left as they are.
    private static func removeGroupAndOtherAccess(_ url: URL) {
        let fileManager = FileManager.default
        guard let mode = (try? fileManager.attributesOfItem(atPath: url.path))?[.posixPermissions] as? Int,
              mode & 0o077 != 0 else { return }
        try? fileManager.setAttributes([.posixPermissions: mode & 0o700], ofItemAtPath: url.path)
    }

    private static func quarantineCorruptFile(in directory: URL) -> Bool {
        let timestamp = Int(Date().timeIntervalSince1970)
        let quarantineURL = directory.appendingPathComponent("data.json.corrupt-\(timestamp)")
        do {
            try FileManager.default.moveItem(at: fileURL(in: directory), to: quarantineURL)
            return true
        } catch {
            Logger.store.failure("failed to quarantine corrupt data.json", error)
            return false
        }
    }
}
