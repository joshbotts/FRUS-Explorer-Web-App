// Import mode: a synthetic export, built from a real export's schema, through every step and every refusal.

import CSQLite
@testable import FRUSLightCore
import FRUSLightTestSupport
import Foundation
#if canImport(Glibc)
import Glibc
#endif
import Testing

/// Records each step an import reaches, once per step.
actor StepRecorder: ImportObserver {
    private(set) var steps: [ReadinessStep] = []
    private(set) var progress: [Double] = []

    func importDidReach(_ step: ReadinessStep, detail: String, progress: Double?) {
        if steps.last != step { steps.append(step) }
        if let progress { self.progress.append(progress) }
    }
}

/// A data directory with an importer, and a place to drop exports.
struct ImportFixture {
    let directory: TemporaryDirectory
    let files: DataDirectory
    let importer: IndexImporter

    init() throws {
        directory = try TemporaryDirectory()
        files = DataDirectory(root: directory.url.appendingPathComponent("data"))
        try files.prepare()
        importer = IndexImporter(files: files, writer: LocalIndexWriter(files: files))
    }

    func drop(_ export: SyntheticExport, as name: String = "export.sqlite") throws -> URL {
        let url = files.importDirectory.appendingPathComponent(name)
        try export.write(to: url)
        return url
    }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }
}

@Suite struct ImportTests {
    @Test func validExportGoesThroughEveryStep() async throws {
        let fixture = try ImportFixture()
        let source = try fixture.drop(SyntheticExport())
        let recorder = StepRecorder()

        let index = try await fixture.importer.importExport(at: source, observer: recorder).index

        #expect(await recorder.steps == ReadinessStep.importSteps)
        #expect(await recorder.progress.last == 1)
        #expect(index.summary == IndexSummary(documents: 3, volumes: 2, indexVersion: IndexCompatibility.supportedIndexVersion, ftsSchemaVersion: 4,
                                              exportedAt: "2026-10-03T15:14:19Z", appVersion: "0.2", appBuild: "49"))
        #expect(fixture.exists(fixture.files.liveIndex))
        #expect(!fixture.exists(fixture.files.candidateIndex))
        #expect(fixture.exists(source), "the importer leaves the source to its caller")
    }

    /// How many an index holds, as a server says it where it reports one: one of each in the singular, and thousands with
    /// commas (PLAN's S42b).
    @Test func whatAnIndexHoldsIsCounted() {
        func holds(_ documents: Int, _ volumes: Int) -> String {
            IndexSummary(documents: documents, volumes: volumes, indexVersion: 81, ftsSchemaVersion: 4,
                         exportedAt: nil, appVersion: nil, appBuild: nil).counts
        }
        #expect(holds(1, 1) == "1 document from 1 volume" && holds(3, 1) == "3 documents from 1 volume")
        #expect(holds(0, 0) == "0 documents from 0 volumes" && holds(316_472, 553) == "316,472 documents from 553 volumes")
    }

    @Test func liveIndexIsServedWithoutSideFiles() async throws {
        let fixture = try ImportFixture()
        let index = try await fixture.importer.importExport(at: try fixture.drop(SyntheticExport()), observer: StepRecorder()).index
        _ = index.summary
        let directory = fixture.files.liveIndex.deletingLastPathComponent().path
        let names = try FileManager.default.contentsOfDirectory(atPath: directory)
        #expect(names == ["frus.db"], "immutable=1 creates no journal, -wal or -shm")
        // Rollback-journal mode: header bytes 18 and 19 are 1, not WAL's 2.
        let header = try Data(contentsOf: fixture.files.liveIndex).prefix(20)
        #expect(header[18] == 1 && header[19] == 1)
    }

    @Test func secondImportKeepsThePreviousIndex() async throws {
        let fixture = try ImportFixture()
        _ = try await fixture.importer.importExport(at: try fixture.drop(SyntheticExport(), as: "first.sqlite"), observer: StepRecorder())
        _ = try await fixture.importer.importExport(at: try fixture.drop(SyntheticExport(), as: "second.sqlite"), observer: StepRecorder())
        #expect(fixture.exists(fixture.files.liveIndex))
        #expect(fixture.exists(fixture.files.previousIndex))
    }

    @Test func acceptsAnUnstampedCopyAtTheSupportedVersion() async throws {
        let fixture = try ImportFixture()
        var export = SyntheticExport()
        export.stamped = false
        let index = try await fixture.importer.importExport(at: try fixture.drop(export), observer: StepRecorder()).index
        #expect(index.summary.indexVersion == IndexCompatibility.supportedIndexVersion)
        #expect(index.summary.exportedAt == nil)
    }

    @Test func acceptsACopyLeftInWALMode() async throws {
        let fixture = try ImportFixture()
        var export = SyntheticExport()
        export.walMode = true
        let index = try await fixture.importer.importExport(at: try fixture.drop(export), observer: StepRecorder()).index
        #expect(index.summary.documents == 3)
        let header = try Data(contentsOf: fixture.files.liveIndex).prefix(20)
        #expect(header[18] == 1, "the installed copy is switched to rollback-journal mode")
    }

    struct Refusal: Sendable, CustomTestStringConvertible {
        let name: String
        let export: SyntheticExport
        let step: ReadinessStep
        let reason: String
        var testDescription: String { name }
    }

    static let refusals: [Refusal] = {
        func export(_ change: (inout SyntheticExport) -> Void) -> SyntheticExport {
            var e = SyntheticExport()
            change(&e)
            return e
        }
        return [
            Refusal(name: "an older index version", export: export { $0.indexVersion = 64 },
                    step: .checkingVersions, reason: "index version 64; this server serves index version \(IndexCompatibility.supportedIndexVersion)"),
            Refusal(name: "a library still re-indexing", export: export { $0.installedIndexVersion = 64 },
                    step: .checkingVersions, reason: "finish re-indexing"),
            Refusal(name: "another FTS schema generation", export: export { $0.ftsSchemaVersion = 3 },
                    step: .checkingFormat, reason: "generation 3"),
            Refusal(name: "an unstamped copy at another version", export: export { $0.stamped = false; $0.indexVersion = 64 },
                    step: .checkingVersions, reason: "no export stamp"),
            Refusal(name: "writing, on a server that keeps no user data", export: export { $0.includesWriting = true },
                    step: .checkingWriting, reason: "includes your notes, summaries and tags, and this server keeps no research data"),
            Refusal(name: "writing behind a stamp that denies it", export: export { $0.containsWriting = true },
                    step: .checkingWriting, reason: "says it excludes your writing"),
            Refusal(name: "an unstamped copy with writing", export: export { $0.stamped = false; $0.containsWriting = true },
                    step: .checkingWriting, reason: "no export stamp"),
            Refusal(name: "a full-text index out of step", export: export { $0.corruptFullTextIndex = true },
                    step: .checkingIntegrity, reason: "frus_documents"),
            Refusal(name: "a stamp missing a version", export: export { $0.omittedStampKeys = ["current_index_version"] },
                    step: .checkingVersions, reason: "stamp has no current_index_version"),
            Refusal(name: "a stamped FTS version unlike the file's", export: export { $0.stampedFTSSchemaVersion = 3 },
                    step: .checkingVersions, reason: "installed_fts_schema_version is 3"),
            Refusal(name: "a user tag", export: export { $0.containsUserTag = true },
                    step: .checkingWriting, reason: "says it excludes your writing"),
            Refusal(name: "a damaged page", export: export { $0.damagedPage = true },
                    step: .checkingIntegrity, reason: "integrity check"),
        ]
    }()

    @Test(arguments: refusals)
    func refusesAndChangesNothing(_ refusal: Refusal) async throws {
        let fixture = try ImportFixture()
        let source = try fixture.drop(refusal.export)
        await #expect {
            _ = try await fixture.importer.importExport(at: source, observer: StepRecorder())
        } throws: { error in
            guard let error = error as? ImportRefusal else { return false }
            return error.step == refusal.step && error.reason.contains(refusal.reason)
        }
        #expect(!fixture.exists(fixture.files.liveIndex))
        #expect(!fixture.exists(fixture.files.candidateIndex))
        #expect(fixture.exists(source))
    }

    /// A server that keeps the writing refuses an export whose stamp says it holds some but not when
    /// it was made, before the writing is read: the strip and the store are never reached.
    @Test func refusesWritingWhoseStampGivesNoTime() async throws {
        let fixture = try ImportFixture()
        let importer = IndexImporter(files: fixture.files, writer: LocalIndexWriter(files: fixture.files),
                                     writing: WritingMove(strip: [StripStep(action: "never", sql: "SELECT 1")]) { _ in
                                         Issue.record("the writing was kept")
                                         throw CancellationError()
                                     })
        var export = SyntheticExport()
        export.includesWriting = true
        export.omittedStampKeys = ["exported_at"]
        await #expect {
            _ = try await importer.importExport(at: try fixture.drop(export), observer: StepRecorder())
        } throws: { error in
            guard let refusal = error as? ImportRefusal else { return false }
            return refusal.step == .checkingWriting && refusal.reason.contains("but not when it was made")
        }
        #expect(!fixture.exists(fixture.files.liveIndex) && !fixture.exists(fixture.files.candidateIndex))
    }

    @Test func refusalLeavesTheLiveIndexServing() async throws {
        let fixture = try ImportFixture()
        _ = try await fixture.importer.importExport(at: try fixture.drop(SyntheticExport(), as: "good.sqlite"), observer: StepRecorder())
        var bad = SyntheticExport()
        bad.indexVersion = 64
        await #expect(throws: ImportRefusal.self) {
            _ = try await fixture.importer.importExport(at: try fixture.drop(bad, as: "bad.sqlite"), observer: StepRecorder())
        }
        #expect(try CorpusIndex.open(fixture.files.liveIndex).summary.documents == 3)
        #expect(!fixture.exists(fixture.files.previousIndex))
    }

    @Test func thirdImportKeepsTheSecondAsPrevious() async throws {
        let fixture = try ImportFixture()
        for (name, time) in [("a.sqlite", "2026-09-01T00:00:00Z"), ("b.sqlite", "2026-09-15T00:00:00Z"), ("c.sqlite", "2026-10-01T00:00:00Z")] {
            var export = SyntheticExport()
            export.exportedAt = time
            _ = try await fixture.importer.importExport(at: try fixture.drop(export, as: name), observer: StepRecorder())
        }
        #expect(try CorpusIndex.open(fixture.files.liveIndex).summary.exportedAt == "2026-10-01T00:00:00Z")
        #expect(try CorpusIndex.open(fixture.files.previousIndex).summary.exportedAt == "2026-09-15T00:00:00Z")
    }

    @Test func refusesACopyThatArrivedWithAWriteAheadLog() async throws {
        let fixture = try ImportFixture()
        let source = try fixture.drop(SyntheticExport())
        try Data(repeating: 1, count: 4_096).write(to: URL(fileURLWithPath: source.path + "-wal"))
        await #expect {
            _ = try await fixture.importer.importExport(at: source, observer: StepRecorder())
        } throws: { error in
            guard let refusal = error as? ImportRefusal else { return false }
            return refusal.step == .copyingExport && refusal.reason.contains("copy of a database in use")
        }
    }

    /// A journal whose first byte is not zero holds a transaction to roll back, which
    /// `immutable=1` would never do. Its first bytes here are a rollback journal's magic number.
    @Test func refusesACopyThatArrivedWithAnUnfinishedJournal() async throws {
        let fixture = try ImportFixture()
        let source = try fixture.drop(SyntheticExport())
        var journal = Data([0xd9, 0xd5, 0x05, 0xf9, 0x20, 0xa1, 0x63, 0xd7])
        journal.append(Data(repeating: 1, count: 504))
        try journal.write(to: URL(fileURLWithPath: source.path + "-journal"))
        await #expect {
            _ = try await fixture.importer.importExport(at: source, observer: StepRecorder())
        } throws: { error in
            guard let refusal = error as? ImportRefusal else { return false }
            return refusal.step == .copyingExport && refusal.reason.contains("unfinished transaction")
                && refusal.reason.contains("Remove export.sqlite-journal from /data/import")
        }
        #expect(!fixture.exists(fixture.files.liveIndex))
    }

    /// A journal that cannot be judged counts as hot, as SQLite assumes: a link in its place, to
    /// nowhere or to a zeroed journal, a FIFO, which is never opened, and one that cannot be read.
    @Test(arguments: ["link to nowhere", "link to a zeroed journal", "fifo", "unreadable"])
    func aJournalThatCannotBeJudgedCountsAsHot(_ kind: String) throws {
        let fixture = try ImportFixture()
        let source = try fixture.drop(SyntheticExport())
        let journal = URL(fileURLWithPath: source.path + "-journal")
        let elsewhere = fixture.directory.url.appendingPathComponent("elsewhere-journal")
        var open: (String) -> FileHandle? = { FileHandle(forReadingAtPath: $0) }
        switch kind {
        case "link to nowhere":
            try FileManager.default.createSymbolicLink(at: journal, withDestinationURL: elsewhere)
        case "link to a zeroed journal":
            try Data(repeating: 0, count: 512).write(to: elsewhere)
            try FileManager.default.createSymbolicLink(at: journal, withDestinationURL: elsewhere)
        case "fifo":
            #expect(mkfifo(journal.path, 0o600) == 0)
        default:
            try Data([0xd9, 0xd5, 0x05, 0xf9]).write(to: journal)
            open = { _ in nil }  // as for the server's user when the journal is another's 0600 file
        }
        #expect(ExportChecks.hasHotJournal(beside: source, open: open))
    }

    /// An empty journal, or one whose header was zeroed, holds nothing to roll back.
    @Test(arguments: [0, 512])
    func acceptsAJournalWithNothingToRollBack(_ bytes: Int) async throws {
        let fixture = try ImportFixture()
        let source = try fixture.drop(SyntheticExport())
        try Data(repeating: 0, count: bytes).write(to: URL(fileURLWithPath: source.path + "-journal"))
        let index = try await fixture.importer.importExport(at: source, observer: StepRecorder()).index
        #expect(index.summary.documents == SyntheticExport.documents.count)
    }

    /// A link is refused without being followed, whether it points at an export or at nothing.
    @Test(arguments: [true, false])
    func refusesASymbolicLink(toAnExport: Bool) async throws {
        let fixture = try ImportFixture()
        let target = fixture.directory.url.appendingPathComponent("elsewhere.sqlite")
        if toAnExport { try SyntheticExport().write(to: target) }
        let link = fixture.files.importDirectory.appendingPathComponent("export.sqlite")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        await #expect {
            _ = try await fixture.importer.importExport(at: link, observer: StepRecorder())
        } throws: { error in
            guard let refusal = error as? ImportRefusal else { return false }
            return refusal.step == .copyingExport && refusal.reason.contains("is a symbolic link")
                && refusal.reason.contains("docker compose cp -L")
        }
        #expect(!fixture.exists(fixture.files.liveIndex))
    }

    @Test func tooLittleDiskSpaceIsTheServersProblem() async throws {
        let fixture = try ImportFixture()
        let tight = TightFileStore(base: fixture.files, free: 1_000)
        let importer = IndexImporter(files: tight, writer: LocalIndexWriter(files: tight))
        await #expect {
            _ = try await importer.importExport(at: try fixture.drop(SyntheticExport()), observer: StepRecorder())
        } throws: { ($0 as? ImportProblem)?.reason.contains("free beside the index") == true }
        #expect(!fixture.exists(fixture.files.candidateIndex))
    }

    @Test func sqliteFailuresAreSortedByFault() {
        let full = ExportChecks.classify(SQLiteError(code: SQLITE_FULL, message: "database or disk is full"), at: .copyingExport, file: "x")
        #expect(full is ImportProblem)
        let ioError = ExportChecks.classify(SQLiteError(code: SQLITE_IOERR | (4 << 8), message: "disk I/O error"), at: .copyingExport, file: "x")
        #expect(ioError is ImportProblem)
        let corrupt = ExportChecks.classify(SQLiteError(code: SQLITE_CORRUPT, message: "malformed"), at: .checkingFormat, file: "x")
        #expect((corrupt as? ImportRefusal)?.step == .checkingFormat)
    }

    @Test func refusesAFileThatIsNotSQLite() async throws {
        let fixture = try ImportFixture()
        let source = fixture.files.importDirectory.appendingPathComponent("notes.txt")
        try Data("Not a database.".utf8).write(to: source)
        await #expect {
            _ = try await fixture.importer.importExport(at: source, observer: StepRecorder())
        } throws: { ($0 as? ImportRefusal)?.step == .copyingExport }
    }

    @Test func refusesADatabaseThatIsNotAnExport() async throws {
        let fixture = try ImportFixture()
        let source = fixture.files.importDirectory.appendingPathComponent("other.sqlite")
        let db = try SQLiteConnection(source.path, readOnly: false, create: true)
        try db.execute("CREATE TABLE things (name TEXT)")
        db.close()
        await #expect {
            _ = try await fixture.importer.importExport(at: source, observer: StepRecorder())
        } throws: { error in
            guard let refusal = error as? ImportRefusal else { return false }
            return refusal.step == .checkingFormat && refusal.reason.contains("document_cache")
        }
    }

    @Test func openingAnIndexFromAnotherVersionReportsAMismatch() async throws {
        let fixture = try ImportFixture()
        var old = SyntheticExport()
        old.indexVersion = 64
        try old.write(to: fixture.files.liveIndex)
        #expect {
            _ = try CorpusIndex.open(fixture.files.liveIndex)
        } throws: { ($0 as? ImportRefusal)?.step == .indexVersionMismatch }
    }
}

/// A data directory that reports how much disk is free as the test says.
final class TightFileStore: FileStore, @unchecked Sendable {
    private let base: DataDirectory
    private let lock = NSLock()
    private var freeBytes: Int64

    init(base: DataDirectory, free: Int64) {
        self.base = base
        self.freeBytes = free
    }

    var free: Int64 {
        get { lock.withLock { freeBytes } }
        set { lock.withLock { freeBytes = newValue } }
    }

    var importDirectory: URL { base.importDirectory }
    var liveIndex: URL { base.liveIndex }
    var candidateIndex: URL { base.candidateIndex }
    var previousIndex: URL { base.previousIndex }
    var userStore: URL { base.userStore }
    var userSearchCopy: URL { base.userSearchCopy }
    var volumesDirectory: URL { base.volumesDirectory }
    var exportsDirectory: URL { base.exportsDirectory }
    var backupsDirectory: URL { base.backupsDirectory }
    func prepare() throws { try base.prepare() }
    func availableCapacity() throws -> Int64 { free }
}
