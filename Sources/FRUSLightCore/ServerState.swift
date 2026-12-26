// The server's state as /readyz and /api/v1/status report it.

import Foundation

/// How an import ended.
public struct ImportReport: Sendable, Equatable, Codable {
    /// `cancelled` when an admin stopped it between two of its steps (PLAN's S20d).
    public enum Outcome: String, Sendable, Codable { case installed, refused, failed, cancelled }

    public var file: String
    public var outcome: Outcome
    /// The step that refused or failed; nil when installed.
    public var step: ReadinessStep?
    public var message: String
    public var finishedAt: String
    /// For an export made with the owner's writing, what the user's store made of it (S16e), which
    /// the message says in words; nil for one without it.
    public var writing: MovedWriting?
}

/// An import under way.
public struct ImportProgress: Sendable, Equatable, Codable {
    public var file: String
    public var step: ReadinessStep
    public var detail: String
    public var progress: Double?
}

/// The body of `/api/v1/status`.
public struct ServerStatus: Sendable, Equatable, Codable {
    public var version: String
    public var mode: ServerConfiguration.Mode
    public var auth: ServerConfiguration.Auth
    public var supportedIndexVersion: Int
    public var ftsSchemaVersion: Int
    public var sqliteVersion: String
    public var startedAt: String
    public var readiness: Readiness
    public var index: IndexSummary?
    public var importInProgress: ImportProgress?
    public var lastImport: ImportReport?
    /// Which of the semantic features the server serves (PLAN's S26c), which the route adds.
    public var semantic: SemanticFeatures? = nil
}

public actor ServerState: ImportObserver {
    public nonisolated let configuration: ServerConfiguration
    /// The PDF service `FRUS_PDF_URL` names (PLAN's S25a), none when it is unset, which hides PDF.
    public nonisolated let pdf: PDFService?
    private let startedAt = Date()
    public private(set) var index: CorpusIndex?
    private var importing: ImportProgress?
    private var lastImport: ImportReport?
    /// Why the index found at start cannot be served, such as a version from before an upgrade.
    private var startupProblem: ImportRefusal?
    /// Set while the index found at start is opened and counted.
    private var openingAtStart = false
    /// Files in the drop zone still being copied.
    private var stillCopying: [String] = []
    /// Moved each time an import makes a new index live, and by each reset (PLAN's S20d): a reset asked
    /// for at one removes nothing an import installed after it, and an index the start was opening when
    /// a reset removed it is not served.
    public private(set) var indexGeneration = 0
    /// The resets under way, each from the moment it moves the generation until it has removed the files
    /// (PLAN's S20d): an open the start begins meanwhile reads nothing, since the reset wins.
    private var resetsUnderWay = 0
    /// Whether a job of the library's holds the index to itself now (PLAN's S21d, S21e): from before its
    /// first write until it has closed the file, nothing reads the index, search answers 503 and `/readyz`
    /// says so. A Standalone server's indexing serves the index while it writes it, through the kit's live
    /// read-only opens (S21e); only a compaction, and a reset while it empties the index, hold it so.
    public var indexBeingWritten: Bool { indexHold != nil }
    /// What holds the index to itself, in a sentence, while one does.
    public private(set) var indexHold: String?
    /// The upgrade a start began (PLAN's S21e): the index's version, the kit's it is re-indexed for, and
    /// the volumes still to be re-indexed, which `/readyz` names while search answers.
    public private(set) var upgrade: IndexUpgradeStatus?
    /// A test's hold on the start's open and the reset, at the moments each reaches the index's file; the
    /// server's own has none.
    private let indexFileObserver: (any IndexFileObserver)?
    private let log: @Sendable (String) -> Void

    /// `pdfCheckWithin` bounds the PDF service's health check: the server's three seconds, or longer for
    /// a test whose stand-in answers beside the test target's other work. `indexFileObserver` holds the
    /// start's open or the reset where a test orders the two.
    public init(configuration: ServerConfiguration, pdfCheckWithin: Duration = PDFService.checkTimeout,
                indexFileObserver: (any IndexFileObserver)? = nil,
                log: @escaping @Sendable (String) -> Void = { _ in }) {
        self.configuration = configuration
        pdf = configuration.pdfURL.flatMap { PDFService(url: $0, checkWithin: pdfCheckWithin, log: log) }
        self.indexFileObserver = indexFileObserver
        self.log = log
    }

    /// Marks that an index found at start is about to be opened, so `/readyz` says so meanwhile.
    public func prepareToOpenExistingIndex(files: any FileStore) {
        openingAtStart = FileManager.default.fileExists(atPath: files.liveIndex.path)
    }

    /// Whether the index found at start is being opened still: the library's indexing waits for it (S21d).
    public var isOpeningIndexAtStart: Bool { openingAtStart }

    /// Whether a job of the library's is writing the index, from before its first write until it has closed the file.
    private var indexingUnderWay = false

    /// Whether an index is on its way: one is being imported, the one found at start is being opened, or a Standalone
    /// server's first is being written, which is served once its first volume is stored. A server that waits for an export,
    /// or that refused the index it found, has none coming.
    public var isPreparingIndex: Bool { importing != nil || openingAtStart || (indexingUnderWay && index == nil) }

    /// Why a request found no index to read, in one step: what `/readyz` says, and whether an index is on its way.
    public func whyNoIndex() -> (readiness: Readiness, preparing: Bool) { (readiness(), isPreparingIndex) }

    /// Told as each job of the library's begins to write the index and once it has closed it (`isPreparingIndex`).
    public func setIndexingUnderWay(_ underWay: Bool) { indexingUnderWay = underWay }

    /// Opens the live index if there is one, off the cooperative pool. A restart copies nothing.
    public func openExistingIndex(files: any FileStore) async {
        defer { openingAtStart = false }
        let live = files.liveIndex
        guard FileManager.default.fileExists(atPath: live.path) else { return }
        // A reset under way when the open begins has moved the generation the open would take, and is
        // removing the file it would read: it wins, as one that comes while the open reads does (S20d).
        guard resetsUnderWay == 0 else {
            log("Not serving \(live.path): the index is being reset")
            return
        }
        openingAtStart = true
        let generation = indexGeneration
        await indexFileObserver?.reached(.openWillRead)
        let outcome: Result<CorpusIndex, any Error>
        // A Standalone server serves its own index read-only without `immutable` (PLAN's S21e).
        let reading = configuration.mode == .standalone
        do {
            outcome = .success(try await Blocking.run { try CorpusIndex.open(live, live: reading) })
        } catch {
            outcome = .failure(error)
        }
        await indexFileObserver?.reached(.openDidRead)
        // A reset that removed the file while it opened wins, whether the open finished or failed for
        // it: the server waits for an export (S20d).
        guard indexGeneration == generation else {
            log("Not serving \(live.path): the index was reset while it was opened")
            return
        }
        switch outcome {
        case .success(let opened):
            if index == nil { index = opened }
            startupProblem = nil
            log("Serving \(opened.summary.documents) documents from \(opened.summary.volumes) volumes, index version \(opened.summary.indexVersion)")
        case .failure(let refusal as ImportRefusal):
            startupProblem = refusal
            log("Not serving \(live.path): \(refusal.reason)")
        case .failure(let error):
            startupProblem = ImportRefusal(.openingIndex, "The index could not be opened: \(error)")
            log("Not serving \(live.path): \(error)")
        }
    }

    /// Records the drop-zone files that are still arriving.
    func setStillCopying(_ files: [String]) { stillCopying = files }

    public func readiness() -> Readiness {
        if let indexHold {
            return Readiness(step: .indexingLibrary, detail: indexHold)
        }
        if let index {
            let s = index.summary
            var detail = "Serving \(s.documents) documents from \(s.volumes) volumes, index version \(s.indexVersion)"
            if let upgrade, !upgrade.volumes.isEmpty { detail += ". \(upgrade.sentence)" }
            return Readiness(step: .ready, detail: detail)
        }
        if let importing {
            return Readiness(step: importing.step, detail: importing.detail, progress: importing.progress)
        }
        if openingAtStart {
            return Readiness(step: .openingIndex, detail: "Opening the index found at start")
        }
        if let startupProblem {
            return Readiness(step: startupProblem.step, detail: startupProblem.reason)
        }
        // A Standalone server's first index (S38a): its volumes are downloaded, so nobody is told to download any.
        if indexingUnderWay {
            return Readiness(step: .waitingForExport,
                             detail: "The library's first volume is being indexed, and search answers once it is stored")
        }
        // A Standalone server may be seeded from an export at its version (PLAN's S21c), and its reader reads
        // the volumes its library downloads meanwhile.
        var detail = configuration.mode == .standalone
            ? "Download volumes in Administration ▸ Library, which this Standalone server indexes as they arrive, or copy a FRUS Explorer research export into /data/import to seed its index, for example with: docker compose cp <export file> frus:/data/import/. The reader reads the volumes the library downloads meanwhile"
            : "Copy a FRUS Explorer research export into /data/import, for example with: docker compose cp <export file> frus:/data/import/"
        if !stillCopying.isEmpty {
            detail = "Waiting for \(stillCopying.joined(separator: ", ")) to finish copying into /data/import"
        } else if let lastImport {
            switch lastImport.outcome {
            case .refused: detail += ". The last file, \(lastImport.file), was refused: \(lastImport.message)"
            case .failed: detail += ". The last file, \(lastImport.file), could not be imported and will be tried again: \(lastImport.message)"
            case .cancelled: detail += ". The import of the last file, \(lastImport.file), was stopped by an admin"
            case .installed: break
            }
        }
        return Readiness(step: .waitingForExport, detail: detail)
    }

    public func status() -> ServerStatus {
        ServerStatus(
            version: FRUSLightVersion.string,
            mode: configuration.mode,
            auth: configuration.auth,
            supportedIndexVersion: IndexCompatibility.supportedIndexVersion,
            ftsSchemaVersion: IndexCompatibility.ftsSchemaVersion,
            sqliteVersion: SQLiteConnection.libraryVersion,
            startedAt: Self.timestamp(startedAt),
            readiness: readiness(),
            index: index?.summary,
            importInProgress: importing,
            lastImport: lastImport)
    }

    // MARK: Import progress

    func importStarted(file: String) {
        importing = ImportProgress(file: file, step: .copyingExport, detail: "Copying \(file)", progress: 0)
        log("Importing \(file)")
    }

    public func importDidReach(_ step: ReadinessStep, detail: String, progress: Double?) {
        let isNewStep = importing?.step != step
        importing?.step = step
        importing?.detail = detail
        importing?.progress = progress
        if isNewStep { log("Import: \(step.rawValue)") }
    }

    /// `writing` is what the user's store made of the owner's writing an export held, and `note`
    /// reports a loose end, such as a drop file that could not be removed. Gives the report's message.
    @discardableResult
    func importFinished(file: String, index newIndex: CorpusIndex, writing: MovedWriting? = nil, note: String? = nil) -> String {
        index = newIndex
        indexGeneration += 1
        importing = nil
        startupProblem = nil
        let s = newIndex.summary
        var message = "Installed \(s.documents) documents from \(s.volumes) volumes, index version \(s.indexVersion)"
        if let writing { message += ". \(writing.report)" }
        if let note { message += "\(writing == nil ? "." : "") \(note)" }
        lastImport = ImportReport(file: file, outcome: .installed, step: nil, message: message,
                                  finishedAt: Self.timestamp(Date()), writing: writing)
        log(message)
        return message
    }

    /// A job of the library's is about to hold the index to itself (PLAN's S21d, S21e): it is read no more
    /// until the job has closed it, and `reason` says why meanwhile, in `/readyz` and search's 503.
    public func beginIndexWrite(_ reason: String = ServerState.defaultHold) {
        indexHold = reason
    }

    /// What `/readyz` says while the library's indexing holds the index, when nothing else is said.
    public static let defaultHold = "The library's indexing is writing the index: search answers again once its job ends, and the reader opens documents meanwhile"

    /// The job that held the index has closed it without one to serve, as when it could not open it.
    public func endIndexWrite() {
        indexHold = nil
    }

    /// The library's indexing has written the index: `newIndex`, opened again over the file, is served,
    /// with what it holds now. A Standalone server's job does so after each volume it indexes, and once it
    /// has closed the index (PLAN's S21e), so that the counts, the stack and its caches follow each volume.
    public func indexWritten(_ newIndex: CorpusIndex, quietly: Bool = false) {
        index = newIndex
        indexGeneration += 1
        startupProblem = nil
        indexHold = nil
        let s = newIndex.summary
        if !quietly {
            log("Serving \(s.documents) documents from \(s.volumes) volumes, index version \(s.indexVersion), as the library's indexing left them")
        }
    }

    /// Where the upgrade a start began stands, or nil once none is under way (PLAN's S21e).
    public func setUpgrade(_ status: IndexUpgradeStatus?) {
        upgrade = status.flatMap { $0.volumes.isEmpty ? nil : $0 }
    }

    /// An admin stopped the import between two of its steps (PLAN's S20d): nothing changed.
    func importCancelled(file: String) {
        let message = "An admin stopped the import of \(file) before it changed anything. It is tried again once the file in /data/import changes, or the server restarts"
        lastImport = ImportReport(file: file, outcome: .cancelled, step: importing?.step, message: message,
                                  finishedAt: Self.timestamp(Date()))
        importing = nil
        log(message)
    }

    func importFailed(file: String, error: any Error) {
        let outcome: ImportReport.Outcome
        let step: ReadinessStep?
        let message: String
        switch error {
        case let refusal as ImportRefusal:
            (outcome, step, message) = (.refused, refusal.step, refusal.reason)
        case let problem as ImportProblem:
            (outcome, step, message) = (.failed, problem.step, problem.reason)
            if let logged = problem.logged { log("Import of \(file): \(logged)") }
        default:
            (outcome, step, message) = (.failed, importing?.step, error.localizedDescription)
        }
        lastImport = ImportReport(file: file, outcome: outcome, step: step, message: message,
                                  finishedAt: Self.timestamp(Date()))
        importing = nil
        log("Import of \(file) \(outcome.rawValue): \(message)")
    }

    /// The recovery action that resets the index in Import mode (PLAN's S20d): the server stops serving
    /// its index and removes it, with the index an import kept before it and any copy one left, and then
    /// waits for an export in /data/import, as at its first start. A request that holds the index
    /// finishes on it, as on an index an import replaced. `generation` is `indexGeneration` when the
    /// reset was asked for: an import that made a new index live since is not undone, and the reset is
    /// refused. An import queued meanwhile keeps its line in `/readyz`. Gives what the index held, or nil
    /// when none was served.
    public func resetIndex(files: any FileStore, askedAt generation: Int) async throws -> IndexSummary? {
        guard indexGeneration == generation else {
            throw IndexResetRefusal()
        }
        indexGeneration += 1
        resetsUnderWay += 1
        defer { resetsUnderWay -= 1 }
        let removed = index?.summary
        index = nil
        lastImport = nil
        startupProblem = nil
        let paths = [files.liveIndex, files.previousIndex, files.candidateIndex].flatMap { url in
            ["", "-wal", "-shm", "-journal"].map { url.path + $0 }
        }
        await indexFileObserver?.reached(.resetWillRemove)
        try await Blocking.run {
            for path in paths where FileManager.default.fileExists(atPath: path) {
                try FileManager.default.removeItem(atPath: path)
            }
        }
        log(removed.map { "Removed the served index of \($0.documents) documents from \($0.volumes) volumes: waiting for an export" }
            ?? "No index was served; any left on disk was removed: waiting for an export")
        return removed
    }

    /// An export already live was found in the drop zone again, for example after a restart
    /// that came between installing it and removing it.
    func importSkipped(file: String, note: String) {
        importing = nil
        log("\(file) is the index already being served; \(note)")
    }

    static func timestamp(_ date: Date) -> String {
        date.formatted(.iso8601)
    }
}

/// The upgrade of a Standalone server's index a start began (PLAN's S21e): the date-index version it was
/// at, the kit's it is re-indexed for, from the cached XML, volume by volume, and the volumes still to go.
public struct IndexUpgradeStatus: Sendable, Equatable, Codable {
    public var from: Int
    public var to: Int
    public var volumes: [String]

    public init(from: Int, to: Int, volumes: [String]) {
        self.from = from
        self.to = to
        self.volumes = volumes
    }

    /// The volumes still to go, in words: the first ten named, then how many more.
    public var sentence: String {
        let named = volumes.prefix(10).joined(separator: ", ")
        let more = volumes.count > 10 ? ", and \(volumes.count - 10) more" : ""
        return "The index is being re-indexed from the volumes' files for index version \(to), from \(from), while search answers: \(volumes.count) \(volumes.count == 1 ? "volume is" : "volumes are") still to go (\(named)\(more))"
    }
}

/// A moment at which the start's open of the index found there, or the index's reset, reaches the index's
/// file (PLAN's S20d): a test holds one or the other there, through an `IndexFileObserver`, to order the two.
public enum IndexFileMoment: Sendable, Hashable {
    /// The start's open has taken the generation it holds to, and is about to read the file.
    case openWillRead
    /// The start's open has read the file, or failed to, and is about to say what it found.
    case openDidRead
    /// The reset has moved the generation, and is about to remove the files.
    case resetWillRemove
}

/// Hears each `IndexFileMoment` the start's open or the reset reaches, which waits there until it returns.
public protocol IndexFileObserver: Sendable {
    func reached(_ moment: IndexFileMoment) async
}

/// A reset refused because an import made a new index live after it was asked for (PLAN's S20d).
public struct IndexResetRefusal: JobFailure, Equatable {
    public init() {}
    public var jobMessage: String {
        "An import made a new index live after the reset was asked for, so nothing was removed: ask for the reset again to remove that index."
    }
}
