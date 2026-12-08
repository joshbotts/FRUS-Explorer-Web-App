// The remote each backup of the user store is also sent to (PLAN's S36a), `FRUS_BACKUP_REMOTE`: an rclone remote,
// such as `s3:frus-backups`, which rclone's own `RCLONE_CONFIG_<NAME>_*` variables set up, or a config file that
// `RCLONE_CONFIG` names, and which the server reaches through the image's rclone. Each daily backup is sent there
// once it is taken and copied, and a restore lists and fetches the remote's backups as it takes the volume's. The
// server never removes a backup from the remote: how long the remote keeps one is its own retention rule's.

import Dispatch
import Foundation
import Synchronization
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// Where backups are sent, and fetched back from for a restore: `RcloneRemote`, or a test's stand-in.
public protocol BackupRemote: Sendable {
    /// The remote as `FRUS_BACKUP_REMOTE` names it, such as `s3:frus-backups/app`.
    var name: String { get }
    /// Sends the finished backup at `file` to the remote, under the file's own name.
    func send(_ file: URL) async throws
    /// The backups the remote keeps under the names the server gives them, newest first.
    func backups() async throws -> [RemoteBackup]
    /// Fetches the backup the remote keeps as `name` into `destination`, where there is no file yet.
    func fetch(_ name: String, to destination: URL) async throws
}

extension BackupRemote {
    /// Where the remote keeps the backup named `backup`: under the remote's path, after a slash, or with none where
    /// the name ends in one or in the colon of a remote's root, as `sftp:` does.
    public func place(of backup: String) -> String {
        name.hasSuffix(":") || name.hasSuffix("/") ? name + backup : name + "/" + backup
    }

    /// The backup `argument` names by its place in this remote, as `frus-light restore` takes the remote's copy of
    /// one this machine also keeps, such as `offsite:frus-backups/app-20261027T070000Z.db`; nil for any other.
    public func backup(at argument: String) -> String? {
        let root = place(of: "")
        guard argument.hasPrefix(root) else { return nil }
        let backup = String(argument.dropFirst(root.count))
        return RemoteBackup(name: backup, bytes: 0) == nil ? nil : backup
    }
}

/// A backup a remote keeps, by its name, with its size there.
public struct RemoteBackup: Sendable, Equatable {
    public let name: String
    public let bytes: Int64
    public let kind: UserStoreBackupKind
    /// When it was taken, read from its name.
    public let takenAt: Date
    let sequence: Int

    /// The backup named `name`, when it is a name the server gives; nil for any other.
    public init?(name: String, bytes: Int64) {
        guard let parsed = UserStoreBackupFile.parse(name) else { return nil }
        self.name = name
        self.bytes = bytes
        kind = parsed.kind
        takenAt = parsed.takenAt
        sequence = parsed.sequence
    }

    /// Whether this was taken after `other`.
    public func isNewer(than other: RemoteBackup) -> Bool {
        (takenAt, sequence) > (other.takenAt, other.sequence)
    }
}

/// Why a remote did not do what it was asked.
public enum BackupRemoteError: Error, CustomStringConvertible, Equatable {
    /// rclone could not be started.
    case unavailable(String)
    /// The remote keeps no backup of this name.
    case missing(String)
    /// rclone failed, and these are its own words.
    case failed(String)
    /// It was stopped before it was through, for this reason.
    case stopped(String)

    public var description: String {
        switch self {
        case .unavailable(let reason): "rclone could not be started: \(reason)"
        case .missing(let name): "the remote keeps no backup named \(name)"
        case .failed(let words): words
        case .stopped(let reason): reason
        }
    }
}

/// An rclone remote, reached through the rclone binary at `binary`, the image's.
public struct RcloneRemote: BackupRemote {
    public let name: String
    public let binary: URL
    /// The environment rclone starts with: what `environment(from:)` keeps of the server's.
    let environment: [String: String]
    /// How long one of rclone's commands may run before it is stopped.
    let limit: Duration

    public init(name: String, binary: URL, environment: [String: String] = ProcessInfo.processInfo.environment,
                limit: Duration = .seconds(3_600)) {
        self.name = name
        self.binary = binary
        self.environment = Self.environment(from: environment)
        self.limit = limit
    }

    /// rclone's `copyto`, which writes nothing where the remote already holds the file and refuses, through
    /// `--immutable`, to replace a different file of the same name.
    public func send(_ file: URL) async throws {
        let ran = try await run(["copyto", "--immutable", file.path, place(of: file.lastPathComponent)])
        guard ran.status == 0 else { throw BackupRemoteError.failed(ran.reason) }
    }

    public func backups() async throws -> [RemoteBackup] {
        // Without each file's time, which some remotes read one file at a time: the name gives it.
        let ran = try await run(["lsjson", "--files-only", "--no-mimetype", "--no-modtime", name])
        // 3: the folder is not there, as before the first backup reaches it.
        if ran.status == 3 { return [] }
        guard ran.status == 0 else { throw BackupRemoteError.failed(ran.reason) }
        struct Entry: Decodable {
            let Name: String
            let Size: Int64
        }
        guard let entries = try? JSONDecoder().decode([Entry].self, from: ran.output) else {
            throw BackupRemoteError.failed("rclone listed \(name) in words this server cannot read: \(String(decoding: ran.output.prefix(200), as: UTF8.self))")
        }
        return entries.compactMap { RemoteBackup(name: $0.Name, bytes: $0.Size) }.sorted { $0.isNewer(than: $1) }
    }

    /// The file's own listing first, since rclone takes a name the remote does not hold for a folder, and copies
    /// nothing from it, without a word; then its `copyto`, held to the size the listing gave.
    public func fetch(_ name: String, to destination: URL) async throws {
        let listed = try await run(["lsjson", "--stat", "--no-mimetype", "--no-modtime", place(of: name)])
        // 3 and 4: no folder or no file of that name.
        if listed.status == 3 || listed.status == 4 { throw BackupRemoteError.missing(name) }
        guard listed.status == 0 else { throw BackupRemoteError.failed(listed.reason) }
        struct Entry: Decodable {
            let Size: Int64
            let IsDir: Bool
        }
        guard let entry = try? JSONDecoder().decode(Entry.self, from: listed.output), !entry.IsDir else {
            throw BackupRemoteError.missing(name)
        }
        let ran = try await run(["copyto", place(of: name), destination.path])
        if ran.status == 3 || ran.status == 4 { throw BackupRemoteError.missing(name) }
        guard ran.status == 0 else { throw BackupRemoteError.failed(ran.reason) }
        let bytes = ((try? FileManager.default.attributesOfItem(atPath: destination.path))?[.size] as? NSNumber)?.int64Value
        guard bytes == entry.Size else {
            try? FileManager.default.removeItem(at: destination)
            throw BackupRemoteError.failed("rclone fetched \(bytes.map { "\($0) bytes" } ?? "nothing") of \(name), which the remote lists at \(entry.Size)")
        }
    }

    /// The names of the server's environment rclone is given as they are: the paths, the locale and the time
    /// zone; a proxy's, and the certificates', for a remote reached through them.
    static let passedOn: Set<String> = [
        "PATH", "HOME", "TZ", "LANG", "LC_ALL", "LC_CTYPE", "TMPDIR",
        "HTTP_PROXY", "HTTPS_PROXY", "NO_PROXY", "http_proxy", "https_proxy", "no_proxy", "SSL_CERT_FILE", "SSL_CERT_DIR",
    ]
    /// And every variable that starts so: rclone's own settings and remotes, `RCLONE_CONFIG_<NAME>_*` among them;
    /// and the providers' environment authentication, an IAM role's, a managed identity's or a service account's,
    /// which rclone reads where a remote's `env_auth` asks it to.
    static let passedOnPrefixes = ["RCLONE_", "AWS_", "AZURE_", "GOOGLE_", "IDENTITY_", "MSI_"]
    /// What rclone is given where the server's environment sets none of it: no config file, so that it reads and
    /// writes none in the volume, which `/dev/null` keeps in memory; and its errors alone, each a line of JSON.
    static let defaults = ["RCLONE_CONFIG": "/dev/null", "RCLONE_LOG_LEVEL": "ERROR", "RCLONE_USE_JSON_LOG": "true"]

    /// rclone's environment, from the server's: what `passedOn` and `passedOnPrefixes` name, and `defaults` where
    /// it sets none of them. None of the server's own `FRUS_*` settings, a password among them, reaches it.
    static func environment(from parent: [String: String]) -> [String: String] {
        var environment = parent.filter { variable in
            passedOn.contains(variable.key) || passedOnPrefixes.contains { variable.key.hasPrefix($0) }
        }
        if environment["PATH"] == nil { environment["PATH"] = "/usr/local/bin:/usr/bin:/bin" }
        for (key, value) in defaults where environment[key] == nil { environment[key] = value }
        return environment
    }

    /// What one of rclone's commands ended with: its status, its output, and its last error in its own words.
    struct Ran: Sendable {
        let status: Int32
        let output: Data
        let reason: String
    }

    /// Runs rclone with `arguments` and waits for it, reading its output and its errors as they come; stopped once
    /// it has run for `limit`, or once the task that waits is cancelled, as the server's shutdown cancels it.
    func run(_ arguments: [String]) async throws -> Ran {
        let output = Pipe()
        let errors = Pipe()
        let process: SpawnedProcess
        do {
            process = try SpawnedProcess.run(binary, arguments: arguments, environment: environment,
                                             output: output.fileHandleForWriting.fileDescriptor,
                                             errors: errors.fileHandleForWriting.fileDescriptor)
        } catch {
            try? output.fileHandleForWriting.close()
            try? errors.fileHandleForWriting.close()
            throw BackupRemoteError.unavailable("\(error)")
        }
        try? output.fileHandleForWriting.close()
        try? errors.fileHandleForWriting.close()
        let (outputReader, errorsReader) = (output.fileHandleForReading, errors.fileHandleForReading)
        let stopped = Stopped()
        let seconds = Double(limit.components.seconds) + Double(limit.components.attoseconds) / 1e18
        let timer = DispatchWorkItem {
            stopped.stop(process, "rclone was stopped after \(Self.minutes(seconds)), before it was through")
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: timer)
        defer { timer.cancel() }
        let (data, said) = try await withTaskCancellationHandler {
            try await Blocking.run {
                // Its errors on a thread of their own, so that neither pipe fills while the other is read.
                let errorData = ReadToEnd(errorsReader)
                let data = (try? outputReader.readToEnd()) ?? Data()
                let said = errorData.wait()
                process.waitUntilExit()
                return (data, said)
            }
        } onCancel: {
            stopped.stop(process, "rclone was stopped as the server stopped, before it was through")
        }
        let signalled = process.terminationReason == .uncaughtSignal
        let status = signalled ? 128 + process.terminationStatus : process.terminationStatus
        if status != 0, let reason = stopped.reason { throw BackupRemoteError.stopped(reason) }
        return Ran(status: status, output: data, reason: Self.reason(in: said, status: status))
    }

    /// Why a command was stopped, once it has been.
    private final class Stopped: Sendable {
        private let why = Mutex<String?>(nil)

        var reason: String? { why.withLock { $0 } }

        /// Stops `process`, for the first reason given.
        func stop(_ process: SpawnedProcess, _ reason: String) {
            why.withLock { $0 = $0 ?? reason }
            process.terminate()
        }
    }

    /// A file handle read to its end on a thread of its own.
    private final class ReadToEnd: Sendable {
        private let read = Mutex(Data())
        private let done = DispatchSemaphore(value: 0)

        init(_ handle: FileHandle) {
            Thread.detachNewThread { [self] in
                let data = (try? handle.readToEnd()) ?? Data()
                read.withLock { $0 = data }
                done.signal()
            }
        }

        /// What it read, once it has read to the end.
        func wait() -> Data {
            done.wait()
            return read.withLock { $0 }
        }
    }

    /// The last error rclone wrote, in its own words: the message of its last line of JSON at the level `error` or
    /// `critical`, or else its last line as it is; with none, its status.
    static func reason(in errors: Data, status: Int32) -> String {
        struct Line: Decodable {
            let level: String?
            let msg: String?
        }
        let lines = String(decoding: errors, as: UTF8.self).split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let messages = lines.compactMap { line -> String? in
            guard let read = try? JSONDecoder().decode(Line.self, from: Data(line.utf8)),
                  let level = read.level?.lowercased(), level == "error" || level == "critical",
                  let message = read.msg?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty else { return nil }
            return message
        }
        if let last = messages.last { return "rclone: \(last)" }
        if let last = lines.last { return "rclone: \(last)" }
        return "rclone ended with status \(status), and said nothing of why"
    }

    private static func minutes(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded())
        if minutes > 1 { return "\(minutes.formatted()) minutes" }
        if minutes == 1 { return "a minute" }
        return Int(seconds) == 1 ? "a second" : "\(Int(seconds)) seconds"
    }
}

/// What the remote has taken, kept beside the store as `backup-remote.json` (PLAN's S36a): the daily backups sent to
/// it, and the last that could not be sent, with why, until one is sent. Written whole under another name and then
/// renamed, under the backups' lock, so that a reader always finds the whole of one; read by the admin's Status and
/// Backups. It is the server's account of its sends: the remote's own listing is what a restore reads.
public struct BackupRemoteRecord: Codable, Equatable, Sendable {
    /// The remote it describes, `FRUS_BACKUP_REMOTE`: a record of another describes none of this one's sends.
    public var remote: String
    /// Each backup sent, newest first, while the volume keeps it.
    public var sent: [Sent]
    /// The newest send that failed, until a send succeeds.
    public var failure: Failure?

    public struct Sent: Codable, Equatable, Sendable {
        public var name: String
        public var bytes: Int64
        /// When the remote took it, ISO 8601 in UTC.
        public var sentAt: String

        public init(name: String, bytes: Int64, sentAt: String) {
            self.name = name
            self.bytes = bytes
            self.sentAt = sentAt
        }
    }

    public struct Failure: Codable, Equatable, Sendable {
        /// The backup that could not be sent.
        public var name: String
        /// When, ISO 8601 in UTC.
        public var at: String
        public var reason: String

        public init(name: String, at: String, reason: String) {
            self.name = name
            self.at = at
            self.reason = reason
        }
    }

    public init(remote: String, sent: [Sent] = [], failure: Failure? = nil) {
        self.remote = remote
        self.sent = sent
        self.failure = failure
    }

    /// The record at `url` of `remote`'s sends; an empty one where there is none, it cannot be read, or it is of
    /// another remote.
    public static func read(_ url: URL, remote: String) -> BackupRemoteRecord {
        guard let data = FileManager.default.contents(atPath: url.path),
              let record = try? JSONDecoder().decode(BackupRemoteRecord.self, from: data), record.remote == remote
        else { return BackupRemoteRecord(remote: remote) }
        return record
    }

    /// Writes the record to `url`, through a name of its own and then a rename.
    public func write(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let partial = url.deletingLastPathComponent().appendingPathComponent("\(url.lastPathComponent).\(UUID().uuidString).partial")
        do {
            try encoder.encode(self).write(to: partial)
            // One rename, which replaces the record at once.
            guard rename(partial.path, url.path) == 0 else {
                throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path,
                                                               NSLocalizedDescriptionKey: String(cString: strerror(errno))])
            }
        } catch {
            try? FileManager.default.removeItem(at: partial)
            throw error
        }
    }

    /// Whether the remote took the backup `name`.
    public func holds(_ name: String) -> Bool {
        sent.contains { $0.name == name }
    }
}
