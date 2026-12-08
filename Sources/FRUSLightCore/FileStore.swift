// v1 interface 4, generated files: the server reaches /data through this, never by bare paths.

import Foundation

/// Where the server keeps its files (docs/SPEC.md, Disk layout). Code asks this interface for
/// locations, so a later variant can put generated files somewhere other than a local disk.
public protocol FileStore: Sendable {
    /// Drop zone for Mac exports.
    var importDirectory: URL { get }
    /// The live corpus index.
    var liveIndex: URL { get }
    /// An import's verified copy before it becomes live.
    var candidateIndex: URL { get }
    /// The index an import replaced, kept for rollback.
    var previousIndex: URL { get }
    /// Users and their data.
    var userStore: URL { get }
    /// The PostgreSQL user store's local copy of what search reads (S14d), made again at each start.
    var userSearchCopy: URL { get }
    /// TEI volumes, mounted read-only from the Mac or fetched.
    var volumesDirectory: URL { get }
    var exportsDirectory: URL { get }
    var backupsDirectory: URL { get }
    /// Creates the directories the server writes to.
    func prepare() throws
    /// Free bytes on the volume that holds the index.
    func availableCapacity() throws -> Int64
}

/// The layout under one data directory, `/data` by default.
public struct DataDirectory: FileStore {
    public let root: URL

    public init(root: URL) { self.root = root.standardizedFileURL }

    public var importDirectory: URL { root.appendingPathComponent("import", isDirectory: true) }
    var indexDirectory: URL { root.appendingPathComponent("index", isDirectory: true) }
    public var liveIndex: URL { indexDirectory.appendingPathComponent("frus.db") }
    public var candidateIndex: URL { indexDirectory.appendingPathComponent("frus.db.new") }
    public var previousIndex: URL { indexDirectory.appendingPathComponent("frus.db.prev") }
    public var userStore: URL { root.appendingPathComponent("app/app.db") }
    public var userSearchCopy: URL { root.appendingPathComponent("app/user-search.db") }
    public var volumesDirectory: URL { root.appendingPathComponent("volumes", isDirectory: true) }
    public var exportsDirectory: URL { root.appendingPathComponent("exports", isDirectory: true) }
    public var backupsDirectory: URL { root.appendingPathComponent("backups", isDirectory: true) }
    /// Held shared by each server while it runs, and exclusively by a restore (S14b).
    public var serverLock: URL { root.appendingPathComponent("app/server.lock") }
    /// Held by a backup while it runs, so two never run at once (S14b).
    public var backupLock: URL { root.appendingPathComponent("app/backup.lock") }
    /// What `FRUS_BACKUP_REMOTE`'s remote has taken of the backups (PLAN's S36a), written under the backup's lock.
    public var backupRemoteRecord: URL { root.appendingPathComponent("app/backup-remote.json") }
    /// The key file the stored API keys are sealed under (PLAN's S20c), which the server makes at its
    /// first start unless `FRUS_SECRET_KEY_FILE` names another. It is beside the store and in no backup.
    public var secretKey: URL { root.appendingPathComponent("app/secret.key") }
    /// SQLite's temporary files, on the index's volume: the copy `VACUUM` writes when an import strips
    /// the owner's writing from an export (S16e) is as large as the index, where `/tmp` is a tmpfs in
    /// `compose.yaml`, held in memory. `FRUSLightServer` names it in `SQLITE_TMPDIR`.
    public var temporaryDirectory: URL { root.appendingPathComponent("tmp", isDirectory: true) }

    public func prepare() throws {
        // volumes/ is not created here: it is Import mode's read-only mount, or in Standalone mode the
        // library's own folder, which the library makes and checks (`VolumeLibrary.prepare()`, S21c).
        for directory in [importDirectory, indexDirectory, userStore.deletingLastPathComponent(),
                          exportsDirectory, backupsDirectory, temporaryDirectory] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    public func availableCapacity() throws -> Int64 {
        let attributes = try FileManager.default.attributesOfFileSystem(forPath: indexDirectory.path)
        return (attributes[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
    }
}
