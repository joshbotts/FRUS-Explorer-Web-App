// The backups' remote (PLAN's S36a): each daily backup sent once it is taken and copied, newest first, with a record
// beside the store of what the remote took; a send that fails leaves every backup as it was and is tried again an
// hour later, at once by `frus-light backup` and by a start; nothing sent, and nothing recorded, where no remote is
// named; and rclone started with the remote's settings and none of the server's own, its answers and its failures
// read as it gives them.

@testable import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct BackupRemoteTests {
    static let hour = UserStoreBackupTests.hour
    static let day = UserStoreBackupTests.day
    static let minute = UserStoreBackupTests.minute

    /// The server's backups of `fixture`'s store, sent to `remote`.
    static func backups(_ fixture: UserStoreBackupTests.Fixture, remote: (any BackupRemote)?, copies: URL? = nil,
                        keep: Int = UserStoreBackups.kept) -> UserStoreBackups {
        let store = fixture.store
        return UserStoreBackups(files: fixture.files, copyDirectory: copies, remote: remote,
                                schedule: BackupSchedule(hour: 3, timeZone: UserStoreBackupTests.utc), keep: keep,
                                changeMarker: { @Sendable in try store.changeMarker() })
    }

    static func record(_ fixture: UserStoreBackupTests.Fixture, _ remote: any BackupRemote) -> BackupRemoteRecord {
        BackupRemoteRecord.read(fixture.files.backupRemoteRecord, remote: remote.name)
    }

    /// The done-when's success path: the remote takes each backup once, after the copy to the host's folder, byte for
    /// byte, and the record names each with when it was sent.
    @Test func eachBackupIsSentOnceItIsTakenAndCopied() async throws {
        let fixture = try await UserStoreBackupTests.Fixture()
        let remote = FolderRemote(folder: fixture.directory.url.appendingPathComponent("remote"))
        let backups = Self.backups(fixture, remote: remote, copies: fixture.copies)
        try fixture.change()
        guard case .taken(let first, .copied) = try await backups.check(at: Self.hour) else {
            Issue.record("no backup was taken and copied")
            return
        }
        #expect(try await backups.send(at: Self.hour, asked: false) == [.sent(first)])
        #expect(FileManager.default.contentsEqual(atPath: first.url.path, andPath: remote.folder.appendingPathComponent(first.name).path))
        #expect(try await backups.send(at: Self.hour.addingTimeInterval(5 * Self.minute), asked: false) == [], "once")
        #expect(try await backups.send(at: Self.hour.addingTimeInterval(5 * Self.minute), asked: true) == [], "once, asked or not")
        #expect(remote.sent == [first.name])
        let record = Self.record(fixture, remote)
        #expect(record.sent == [.init(name: first.name, bytes: Int64(try Data(contentsOf: first.url).count), sentAt: Self.hour.formatted(.iso8601))])
        #expect(record.failure == nil)

        try fixture.change()
        let nextDay = Self.hour.addingTimeInterval(Self.day)
        guard case .taken(let second, .copied) = try await backups.check(at: nextDay) else {
            Issue.record("no backup was taken the next day")
            return
        }
        #expect(try await backups.send(at: nextDay, asked: false) == [.sent(second)])
        #expect(Self.record(fixture, remote).sent.map(\.name) == [second.name, first.name], "newest first")
    }

    /// The done-when's failure path: a send that fails leaves the backup and its copy as they were, says why in the
    /// record, and is tried again an hour later by the server's looks, at once by `frus-light backup`'s and by the
    /// look at a start; the next that succeeds clears it.
    @Test func aSendThatFailsKeepsTheBackupAndIsTriedAgainAnHourLater() async throws {
        let fixture = try await UserStoreBackupTests.Fixture()
        let remote = FolderRemote(folder: fixture.directory.url.appendingPathComponent("remote"))
        let backups = Self.backups(fixture, remote: remote, copies: fixture.copies)
        remote.fail("rclone: couldn't connect: connection refused")
        try fixture.change()
        guard case .taken(let backup, .copied) = try await backups.check(at: Self.hour) else {
            Issue.record("no backup was taken and copied")
            return
        }
        let bytes = try Data(contentsOf: backup.url)
        let failed = UserStoreBackups.Send.failed(backup, "rclone: couldn't connect: connection refused")
        #expect(try await backups.send(at: Self.hour, asked: false) == [failed])
        #expect(try Data(contentsOf: backup.url) == bytes, "the backup stands")
        #expect(try Data(contentsOf: fixture.copies.appendingPathComponent(backup.name)) == bytes, "and so does its copy")
        #expect(fixture.daily() == [backup.name])
        var record = Self.record(fixture, remote)
        #expect(record.sent.isEmpty)
        #expect(record.failure == .init(name: backup.name, at: Self.hour.formatted(.iso8601), reason: "rclone: couldn't connect: connection refused"))

        let fiveMinutes = Self.hour.addingTimeInterval(5 * Self.minute)
        #expect(try await backups.send(at: fiveMinutes, asked: false) == [], "the look five minutes later sends none")
        #expect(try await backups.send(at: fiveMinutes, asked: true) == [failed], "frus-light backup's sends at once")
        #expect(try await Self.backups(fixture, remote: remote).send(at: fiveMinutes, asked: false) == [failed],
                "and so does a start's")
        remote.fail(nil)
        #expect(try await backups.send(at: fiveMinutes.addingTimeInterval(30 * Self.minute), asked: false) == [],
                "within the hour of the last that failed")
        #expect(try await backups.send(at: fiveMinutes.addingTimeInterval(60 * Self.minute), asked: false) == [.sent(backup)])
        record = Self.record(fixture, remote)
        #expect(record.failure == nil && record.sent.map(\.name) == [backup.name])
        #expect(remote.sent == [backup.name])
    }

    /// With an install's defaults nothing changes: no remote, no send and no record. A remote named later is sent
    /// every daily backup the volume keeps, newest first, and stops at the first it cannot take.
    @Test func theBackupsTakenBeforeARemoteWasNamedAreSentNewestFirst() async throws {
        let fixture = try await UserStoreBackupTests.Fixture()
        let plain = fixture.backups()
        for day in 0..<3 {
            try fixture.change()
            guard case .taken = try await plain.check(at: Self.hour.addingTimeInterval(Double(day) * Self.day)) else {
                Issue.record("no backup was taken on day \(day)")
                return
            }
        }
        #expect(try await plain.send(at: Self.hour.addingTimeInterval(3 * Self.day), asked: true) == [])
        #expect(!FileManager.default.fileExists(atPath: fixture.files.backupRemoteRecord.path))

        let names = fixture.daily()
        let remote = FolderRemote(folder: fixture.directory.url.appendingPathComponent("remote"))
        let later = Self.hour.addingTimeInterval(3 * Self.day)
        let sends = try await Self.backups(fixture, remote: remote).send(at: later, asked: false)
        let files = names.compactMap { UserStoreBackupFile(fixture.files.backupsDirectory.appendingPathComponent($0)) }
        #expect(files.count == 3 && sends == files.map { .sent($0) })
        #expect(remote.sent == names && Self.record(fixture, remote).sent.map(\.name) == names)

        // A record of another remote describes none of a new one's sends.
        let other = FolderRemote(folder: fixture.directory.url.appendingPathComponent("other"), name: "other:frus-backups")
        other.fail("rclone: AccessDenied: Access Denied")
        let refused = try await Self.backups(fixture, remote: other).send(at: later, asked: false)
        #expect(refused.count == 1, "stopped at the first it could not take")
        #expect(Self.record(fixture, other).failure?.name == names.first)
        #expect(Self.record(fixture, remote).sent.isEmpty, "the record is the newest remote's")
    }

    /// The record keeps the backups the volume keeps, and a failure whose backup has gone from the volume is cleared.
    @Test func theRecordKeepsWhatTheVolumeKeeps() async throws {
        let fixture = try await UserStoreBackupTests.Fixture()
        let remote = FolderRemote(folder: fixture.directory.url.appendingPathComponent("remote"))
        let backups = Self.backups(fixture, remote: remote, keep: 1)
        remote.fail("rclone: quota exceeded")
        try fixture.change()
        guard case .taken(let first, _) = try await backups.check(at: Self.hour) else {
            Issue.record("no backup was taken")
            return
        }
        #expect(try await backups.send(at: Self.hour, asked: false) == [.failed(first, "rclone: quota exceeded")])
        remote.fail(nil)
        try fixture.change()
        let nextDay = Self.hour.addingTimeInterval(Self.day)
        guard case .taken(let second, _) = try await backups.check(at: nextDay) else {
            Issue.record("no backup was taken the next day")
            return
        }
        #expect(fixture.daily() == [second.name], "the first is gone from the volume")
        #expect(try await backups.send(at: nextDay, asked: false) == [.sent(second)])
        let record = Self.record(fixture, remote)
        #expect(record.sent.map(\.name) == [second.name] && record.failure == nil)
    }

    /// rclone starts with the paths, the remote's settings and the providers' environment authentication, never the
    /// server's own settings; with no config file and its errors alone, as JSON, unless the admin sets otherwise.
    @Test func rcloneIsGivenTheRemotesSettingsAndNoneOfTheServers() {
        let environment = RcloneRemote.environment(from: [
            "PATH": "/usr/bin:/bin", "HOME": "/data", "TZ": "America/New_York",
            "FRUS_NARA_API_KEY": "P9NiFoyLeZu2bZNvvuQPDWsd", "FRUS_POSTGRES_PASSWORD_FILE": "/run/secrets/postgres",
            "FRUS_BACKUP_REMOTE": "minio:frus-backups", "UNRELATED": "x",
            "RCLONE_CONFIG_MINIO_TYPE": "s3", "RCLONE_CONFIG_MINIO_SECRET_ACCESS_KEY": "secret",
            "AWS_ROLE_ARN": "arn:aws:iam::123456789012:role/frus", "AWS_WEB_IDENTITY_TOKEN_FILE": "/var/run/token",
            "AZURE_CLIENT_ID": "client", "GOOGLE_APPLICATION_CREDENTIALS": "/run/secrets/gcs.json",
            "IDENTITY_ENDPOINT": "http://localhost:42356/msi/token", "MSI_SECRET": "msi",
            "HTTPS_PROXY": "http://proxy:3128", "SSL_CERT_FILE": "/etc/ssl/certs/ca.pem",
        ])
        #expect(Set(environment.keys) == [
            "PATH", "HOME", "TZ", "RCLONE_CONFIG_MINIO_TYPE", "RCLONE_CONFIG_MINIO_SECRET_ACCESS_KEY", "AWS_ROLE_ARN",
            "AWS_WEB_IDENTITY_TOKEN_FILE", "AZURE_CLIENT_ID", "GOOGLE_APPLICATION_CREDENTIALS", "IDENTITY_ENDPOINT",
            "MSI_SECRET", "HTTPS_PROXY", "SSL_CERT_FILE", "RCLONE_CONFIG", "RCLONE_LOG_LEVEL", "RCLONE_USE_JSON_LOG",
        ])
        #expect(environment["RCLONE_CONFIG"] == "/dev/null" && environment["RCLONE_LOG_LEVEL"] == "ERROR")
        #expect(environment["RCLONE_USE_JSON_LOG"] == "true" && environment["PATH"] == "/usr/bin:/bin")
        let own = RcloneRemote.environment(from: ["RCLONE_CONFIG": "/run/secrets/rclone.conf", "RCLONE_LOG_LEVEL": "DEBUG"])
        #expect(own["RCLONE_CONFIG"] == "/run/secrets/rclone.conf" && own["RCLONE_LOG_LEVEL"] == "DEBUG")
        #expect(own["PATH"] == "/usr/local/bin:/usr/bin:/bin")
    }

    /// Through rclone, as its stand-in answers: a send is a `copyto` that replaces nothing, a listing is the remote's
    /// backups newest first, and a fetch gives the file back, or says the remote has no such backup.
    @Test func rcloneSendsListsAndFetches() async throws {
        let directory = try TemporaryDirectory()
        let standIn = try StandInRclone(in: directory.url.appendingPathComponent("rclone"))
        let remote = RcloneRemote(name: "standin:frus-backups/server", binary: standIn.binary,
                                  environment: standIn.environment(["FRUS_NARA_API_KEY": "P9NiFoyLeZu2bZNvvuQPDWsd"]))
        #expect(try await remote.backups() == [], "before the first, there is no folder")

        let local = directory.url.appendingPathComponent("backups")
        try FileManager.default.createDirectory(at: local, withIntermediateDirectories: true)
        let older = local.appendingPathComponent("app-20261027T030000Z.db")
        let newer = local.appendingPathComponent("app-20261028T030000Z.db")
        let stray = local.appendingPathComponent("notes.txt")
        for (file, text) in [(older, "older"), (newer, "newer"), (stray, "not a backup")] {
            try Data(text.utf8).write(to: file)
            try await remote.send(file)
        }
        #expect(standIn.calls().first == "lsjson --files-only --no-mimetype --no-modtime standin:frus-backups/server")
        #expect(standIn.calls().dropFirst().first == "copyto --immutable \(older.path) standin:frus-backups/server/\(older.lastPathComponent)")
        #expect(try await remote.backups() == [try #require(RemoteBackup(name: newer.lastPathComponent, bytes: 5)),
                                                try #require(RemoteBackup(name: older.lastPathComponent, bytes: 5))])
        try await remote.send(newer)  // the same file again is no change

        let fetched = directory.url.appendingPathComponent("fetched.db")
        try await remote.fetch(newer.lastPathComponent, to: fetched)
        #expect(try Data(contentsOf: fetched) == Data("newer".utf8))
        await #expect(throws: BackupRemoteError.missing("app-20261029T030000Z.db")) {
            try await remote.fetch("app-20261029T030000Z.db", to: directory.url.appendingPathComponent("missing.db"))
        }
        #expect(!FileManager.default.fileExists(atPath: directory.url.appendingPathComponent("missing.db").path))

        // A different file under a name the remote holds is refused, in rclone's own words.
        try Data("changed".utf8).write(to: newer)
        await #expect(throws: BackupRemoteError.failed(
            "rclone: \(newer.lastPathComponent): Source and destination exist but do not match: immutable file modified")) {
            try await remote.send(newer)
        }
        let environment = standIn.lastEnvironment()
        #expect(environment["FRUS_NARA_API_KEY"] == nil && environment["RCLONE_CONFIG"] == "/dev/null")
    }

    /// rclone's failures: its own last error, a binary that is not there, and a command stopped by its limit or by
    /// the server's shutdown.
    @Test func rclonesFailuresAreSaidAsTheyCame() async throws {
        let directory = try TemporaryDirectory()
        let standIn = try StandInRclone(in: directory.url.appendingPathComponent("rclone"))
        let file = directory.url.appendingPathComponent("app-20261027T030000Z.db")
        try Data("backup".utf8).write(to: file)

        let refusing = RcloneRemote(name: "standin:frus-backups", binary: standIn.binary,
                                    environment: standIn.environment(["RCLONE_STANDIN_FAIL": "couldn't connect: connection refused"]))
        await #expect(throws: BackupRemoteError.failed("rclone: couldn't connect: connection refused")) { try await refusing.send(file) }
        await #expect(throws: BackupRemoteError.failed("rclone: couldn't connect: connection refused")) { _ = try await refusing.backups() }

        let missing = RcloneRemote(name: "standin:frus-backups", binary: directory.url.appendingPathComponent("no-rclone"))
        do {
            try await missing.send(file)
            Issue.record("a send through no binary succeeded")
        } catch let error as BackupRemoteError {
            guard case .unavailable = error else { throw error }
        }

        let slow = RcloneRemote(name: "standin:frus-backups", binary: standIn.binary,
                                environment: standIn.environment(["RCLONE_STANDIN_SLEEP": "30"]), limit: .seconds(1))
        let started = ContinuousClock.now
        await #expect(throws: BackupRemoteError.stopped("rclone was stopped after a second, before it was through")) {
            try await slow.send(file)
        }
        #expect(ContinuousClock.now - started < .seconds(20), "stopped, not waited out")

        let stopping = RcloneRemote(name: "standin:frus-backups", binary: standIn.binary,
                                    environment: standIn.environment(["RCLONE_STANDIN_SLEEP": "30"]))
        let send = Task { try await stopping.send(file) }
        try await Task.sleep(for: .milliseconds(300))
        send.cancel()
        await #expect(throws: BackupRemoteError.stopped("rclone was stopped as the server stopped, before it was through")) {
            try await send.value
        }
    }

    /// rclone's last error as it wrote it: a line of JSON's message, or else its last line.
    @Test func theReasonIsRclonesLastError() {
        let lines = """
        {"time":"2026-12-08T03:00:00Z","level":"notice","msg":"Config file not found","source":"config"}
        {"time":"2026-12-08T03:00:01Z","level":"error","msg":"app-x.db: Failed to copy: AccessDenied","source":"operations"}
        {"time":"2026-12-08T03:00:02Z","level":"critical","msg":"Failed to copyto: AccessDenied","source":"cmd"}
        """
        #expect(RcloneRemote.reason(in: Data(lines.utf8), status: 1) == "rclone: Failed to copyto: AccessDenied")
        #expect(RcloneRemote.reason(in: Data("2026/12/08 03:00:00 ERROR : Failed\n\n".utf8), status: 1)
                == "rclone: 2026/12/08 03:00:00 ERROR : Failed")
        #expect(RcloneRemote.reason(in: Data(), status: 7) == "rclone ended with status 7, and said nothing of why")
    }

    /// A backup's place in the remote, which rclone is given and a restore takes: under the remote's path, after a
    /// slash, or with none after a remote's root, `sftp:`, or a path that ends in one; and no other argument.
    @Test func aBackupsPlaceInTheRemote() async throws {
        let name = "app-20261027T030000Z.db"
        for (remote, place) in [("s3:frus-backups", "s3:frus-backups/\(name)"), ("sftp:", "sftp:\(name)"),
                                ("nas:/srv/backups/", "nas:/srv/backups/\(name)")] {
            let folder = FolderRemote(folder: URL(fileURLWithPath: "/nonexistent"), name: remote)
            #expect(folder.place(of: name) == place && folder.backup(at: place) == name, "\(remote)")
        }
        let remote = FolderRemote(folder: URL(fileURLWithPath: "/nonexistent"), name: "s3:frus-backups")
        for argument in [name, "s3:frus-backups\(name)", "s3:frus-backups/notes.txt", "s3:frus-backups/old/\(name)",
                         "s3:other/\(name)", "/backups/\(name)", "s3:frus-backups/"] {
            #expect(remote.backup(at: argument) == nil, "\(argument)")
        }

        // rclone is given the place, at a remote's root too.
        let directory = try TemporaryDirectory()
        let standIn = try StandInRclone(in: directory.url.appendingPathComponent("rclone"))
        let root = RcloneRemote(name: "standin:", binary: standIn.binary, environment: standIn.environment([:]))
        let file = directory.url.appendingPathComponent(name)
        try Data("taken".utf8).write(to: file)
        try await root.send(file)
        #expect(standIn.calls().last == "copyto --immutable \(file.path) standin:\(name)")
        #expect(try await root.backups() == [try #require(RemoteBackup(name: name, bytes: 5))])
    }
}
