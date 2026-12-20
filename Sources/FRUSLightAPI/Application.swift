// The Hummingbird application: the routes, the app's data files, the reader, the import watcher, and
// the user store's daily backup.

import FRUSLightCore
import Foundation
import Hummingbird
import Logging
import ServiceLifecycle

/// Everything a running server holds, built from its configuration.
struct ServerComponents: Sendable {
    let files: DataDirectory
    let state: ServerState
    let resources: ServerResources
    let reader: ReaderService
    let webClient: WebClient?
    let userStore: RelationalUserStore
    /// For app.db, held shared while the server runs, so a restore never replaces the store it has
    /// open, and the store's daily backups (S14b); neither for a PostgreSQL store, whose backups are
    /// its database service's.
    let serverLock: FileLock?
    let backups: UserStoreBackups?
    /// The stored API keys, over the key file this start read or made (PLAN's S20c).
    let secrets: SecretVault
    /// The server's jobs, each a row of the user store (PLAN's S20d), opened once the store is: the jobs
    /// a server stopped before they finished are marked failed before any other is queued.
    let jobs: InProcessJobQueue
    let indexWriter: LocalIndexWriter
    let imports: ImportCoordinator
    /// The stacks over the served index, which every route reads it through.
    let provider: ServedIndexProvider
    /// Suggested Next's computations (PLAN's S23d), which an export made the served index queues for every project.
    let leads: ProjectLeadsQueue
    /// The library (PLAN's S21c): a Standalone server's own folder of volumes and its downloads, jobs of
    /// the queue, those a stopped server left resumed once the queue is open; in Import mode the TEI
    /// folder it reads.
    let library: VolumeLibrary
    /// The library's indexing (PLAN's S21d): a Standalone server's one writer of its index, jobs of the
    /// queue, one after each download that fetched volumes, and one for what waits at a start.
    let indexer: LibraryIndexer
    /// Import mode's step 5 (PLAN's S21f): the served export compared with the mounted TEI, beside the queue.
    let teiCheck: TEIChangeCheck
    /// Search by meaning's encoder (PLAN's S27b): llama-server over the model in the image, a child it starts
    /// at the first query and stops when idle, unless `FRUS_ENCODER` is off.
    let encoder: QueryEncoder
    /// The semantic vectors (PLAN's S26c): the bundled tier, read on its first use, and every shard in the image.
    let vectors: SemanticVectors

    /// `encoder`, when a test gives it, runs the encoder over a stand-in in place of the image's (PLAN's S27d): the bundled
    /// vectors stay the app's, which a model of the stand-in's own digest would otherwise unpair.
    static func make(configuration: ServerConfiguration, encoder settings: EncoderSettings? = nil,
                     logger: Logger) async throws -> ServerComponents {
        // Before anything is written: a server without its data files cannot serve the reader.
        let resources = try await Blocking.run {
            try ServerResources.load(from: configuration.resourcesDirectory, language: configuration.languageDirectory)
        }
        let webClient = try WebClient.load(configuration)
        let files = DataDirectory(root: configuration.dataDirectory)
        do {
            try files.prepare()
        } catch {
            throw DataDirectoryError(path: files.root.path, underlying: error)
        }
        let state = ServerState(configuration: configuration) { logger.info("\($0)") }
        // The watcher opens it once the server is listening, so /healthz answers at once.
        await state.prepareToOpenExistingIndex(files: files)
        let writer = LocalIndexWriter(files: files)
        let (userStore, serverLock, backups) = try await openUserStore(configuration, files: files, logger: logger)
        let secrets = try await openSecrets(configuration, files: files, store: userStore, logger: logger)
        let jobs = try await InProcessJobQueue.open(store: userStore, log: { logger.info("\($0)") })
        // With user data on, each stack attaches the user store's search database, for each user's half of a search (S17d).
        let provider = ServedIndexProvider(state: state, resources: resources, volumesDirectory: files.volumesDirectory,
                                           userStore: configuration.userData ? userStore.searchDatabase : nil)
        // The semantic vectors (PLAN's S26c), which Suggested Next's rankings read too (S26d).
        let vectors = SemanticVectors(configuration: configuration)
        let leads = ProjectLeadsQueue(store: userStore, jobs: jobs, provider: provider, resources: resources, vectors: vectors)
        let library = VolumeLibrary.make(configuration: configuration, files: files, store: userStore, jobs: jobs,
                                         catalogue: resources.manifest, log: { logger.info("\($0)") })
        try library.prepare()
        // What an analytics export's claim of the series is checked against: the listing as the library last read it (S32a).
        resources.readSeriesListing { library.seriesListing }
        // The volumes side-loaded under an id the catalogue lacks, which the catalogue overlay lists (PLAN's S21e).
        if configuration.mode == .standalone { await resources.refreshLocalVolumes(in: files.volumesDirectory) }
        // The corrections curators make (PLAN's S21g), kept in the store, which every writer and every export installed is given.
        let corrections = IndexCorrections(store: userStore, volumesDirectory: files.volumesDirectory, log: { logger.info("\($0)") })
        let indexer = LibraryIndexer(liveIndex: files.liveIndex, volumesDirectory: files.volumesDirectory, mode: configuration.mode,
                                     resources: resources.indexing, jobs: jobs, state: state,
                                     observer: ServedIndexWriting(state: state, provider: provider, log: { logger.info("\($0)") }),
                                     capacity: { try files.availableCapacity() }, corrections: corrections, log: { logger.info("\($0)") })
        library.whenDownloadsEnd { fetched in
            do {
                try await indexer.index(.afterDownload(fetched), requestedBy: nil)
            } catch LibraryIndexingRefusal.importMode {
            } catch {
                logger.warning("The indexing of \(fetched.count) downloaded volumes could not be queued: \(error)")
            }
        }
        // A corrected file, as Update downloads one, owes its volume a pass of `indexVolume` (PLAN's S21f).
        library.whenFileWillBeReplaced { volumeId in indexer.oweReindex(volumeId) }
        let teiCheck = TEIChangeCheck(liveIndex: files.liveIndex, volumesDirectory: files.volumesDirectory,
                                      folder: files.root.appendingPathComponent("tei-check", isDirectory: true),
                                      resources: resources.indexing, state: state, jobs: jobs, log: { logger.info("\($0)") })
        await library.resumeUnfinished()
        let encoder = QueryEncoder(settings: settings ?? EncoderSettings(configuration: configuration), log: { logger.info("\($0)") })
        return ServerComponents(
            files: files,
            state: state,
            resources: resources,
            reader: ReaderService(volumesDirectory: files.volumesDirectory, resources: resources),
            webClient: webClient,
            userStore: userStore,
            serverLock: serverLock,
            backups: backups,
            secrets: secrets,
            jobs: jobs,
            indexWriter: writer,
            // An export made with the owner's writing has it kept in the user store (S16e); a server
            // that keeps no user data refuses one.
            imports: ImportCoordinator(
                files: files,
                importer: IndexImporter(files: files, writer: writer,
                                        writing: configuration.userData ? ResearchDatabaseImport.move(into: userStore) : nil,
                                        liveReads: configuration.mode == .standalone,
                                        corrections: IndexCorrectionReplay(corrections: corrections, resources: resources.indexing)),
                state: state, jobs: jobs,
                alsoNotify: ImportObservers(observers: (configuration.userData ? [LeadsAfterIndexImport(leads: leads)] : [])
                    + (configuration.mode == .standalone ? [IndexerAfterIndexImport(indexer: indexer)] : []))),
            provider: provider,
            leads: leads,
            library: library,
            indexer: indexer,
            teiCheck: teiCheck,
            encoder: encoder,
            vectors: vectors)
    }

    /// The user store `FRUS_USER_STORE` names, migrated to this build's schema: app.db in the data
    /// directory, under the server's lock and with its daily backups; or the PostgreSQL store, with
    /// its local copy for search beside app.db's place, and neither.
    private static func openUserStore(_ configuration: ServerConfiguration, files: DataDirectory, logger: Logger)
        async throws -> (RelationalUserStore, FileLock?, UserStoreBackups?) {
        switch configuration.userStore {
        case .sqlite:
            // Before the store is opened: a restore under way finishes first.
            let serverLock = try FileLock(files.serverLock)
            if try !serverLock.lock(.shared, wait: false) {
                logger.info("A restore of app.db is under way: waiting for it to finish")
                try await serverLock.lock(.shared)
            }
            let userStore = try await SQLiteUserStore(url: files.userStore, backupsDirectory: files.backupsDirectory)
            // As the app's launch sync: a row written before a summary was searched by its fields (the pin
            // move to `fe9325b2`) takes them. The PostgreSQL store's copy is made again at each start. As
            // the app's, it is no reason not to start: a search over the user's writing is all it serves.
            do {
                let synced = try userStore.syncSummarySearchText()
                if synced > 0 { logger.info("app.db's search text of \(synced) documents' summaries was rewritten as their fields") }
            } catch {
                logger.warning("app.db's search text of the users' summaries could not be brought up to date: \(error)")
            }
            let copies = configuration.backupCopyDirectory
            let problem = copies.flatMap(UserStoreBackups.problem(writing:))
            if let migration = userStore.migration {
                let copy = migration.backup.map { ", after a copy of the store at \(migration.from) in \($0.path)" } ?? ""
                logger.info("app.db migrated from \(migration.from) to \(migration.to)\(copy)")
                if let backup = migration.backup, let copies, problem == nil,
                   !FileManager.default.fileExists(atPath: copies.appendingPathComponent(backup.lastPathComponent).path) {
                    do {
                        _ = try UserStoreBackup.copyFile(backup, into: copies)
                    } catch {
                        logger.warning("The copy from before the migration could not be copied to \(copies.path): \(error)")
                    }
                }
            }
            let schedule = BackupSchedule(hour: configuration.backupHour)
            let remote = configuration.rcloneRemote
            let backups = UserStoreBackups(files: files, copyDirectory: copies, remote: remote, schedule: schedule,
                                           changeMarker: { [userStore] in try userStore.changeMarker() })
            let hour = String(format: "%02d:00", schedule.hour)
            logger.info("app.db is backed up daily at \(hour) \(schedule.timeZone.identifier), and whenever the newest backup is a day old, into \(files.backupsDirectory.path), which keeps the newest \(UserStoreBackups.kept)\(copies.map { ", each also copied to \($0.path)" } ?? "")\(remote.map { ", and sent to \($0.name)" } ?? "")")
            if let copies, let problem {
                logger.warning("Backups cannot be copied to \(copies.path), so they stay in the volume alone: \(problem). On Linux, the host folder must be writable by UID \(getuid()): chown \(getuid()):\(getgid()) <folder>")
            }
            if let remote, !FileManager.default.isExecutableFile(atPath: remote.binary.path) {
                logger.warning("FRUS_BACKUP_REMOTE names \(remote.name), and there is no rclone at \(remote.binary.path) to send backups there: they stay on this server")
            }
            return (userStore, serverLock, backups)
        case .postgreSQL(let postgres):
            let store: PostgreSQLUserStore
            do {
                store = try await PostgreSQLUserStore(configuration: postgres, searchCopy: files.userSearchCopy,
                                                      logger: logger)
            } catch let error as PostgreSQLError {
                throw UserStoreUnreachable(configuration: postgres, underlying: error)
            }
            let migrated = store.migration.map { ", migrated from \($0.from) to \($0.to)" } ?? ""
            logger.info("User store: PostgreSQL at \(postgres)\(migrated), searched through \(files.userSearchCopy.path). The server takes no backups of it: they are its database service's")
            return (store, nil, nil)
        }
    }

    /// The stored API keys' vault (PLAN's S20c), over the key file `FRUS_SECRET_KEY_FILE` names or the
    /// server's own beside app.db, which this start makes when there is none and the store holds no
    /// stored key. A store whose stored keys the key file does not open, or whose key file is gone,
    /// keeps the server from starting, with `SecretKeyProblem`'s sentence, which the install guide
    /// gives: a new key file would leave every stored key unreadable, and say nothing. So does a
    /// PostgreSQL store with no key file named, since every server that shares it would make its own.
    /// The log names the file and its id, never the key.
    private static func openSecrets(_ configuration: ServerConfiguration, files: DataDirectory, store: RelationalUserStore,
                                    logger: Logger) async throws -> SecretVault {
        let keyFile = configuration.secretKeyFile ?? files.secretKey
        let named = configuration.secretKeyFile != nil
        let shared = configuration.userStore != .sqlite
        let (vault, origin, held) = try await Blocking.run {
            let (vault, origin) = try SecretVault.open(store: store, keyFile: keyFile, named: named, shared: shared)
            return (vault, origin, try store.secretCounts().values.reduce(0, +))
        }
        switch origin {
        case .made:
            logger.info("Made the key file \(keyFile.path) (id \(vault.key.id)), which stored API keys are sealed under. No backup holds it: keep a copy of it somewhere safe, apart from the backups, since no stored key can be read without it")
        case .found:
            let keys = held == 0 ? "the store holds none yet" : held == 1 ? "it opens the 1 the store holds" : "it opens the \(held) the store holds"
            logger.info("Stored API keys are sealed under the key file \(keyFile.path) (id \(vault.key.id)): \(keys)")
        }
        return vault
    }
}

/// The PostgreSQL user store could not be reached, or refused a statement, at start: named by its
/// URL without the password.
struct UserStoreUnreachable: Error, CustomStringConvertible {
    let configuration: PostgreSQLConfiguration
    let underlying: PostgreSQLError

    var description: String { "the user store at \(configuration) could not be opened: \(underlying)" }
}

/// The server for `configuration`, with its import watcher as a service. Throws
/// `ServerResourcesError` when the app's data files are missing, `WebClientError` when
/// `FRUS_WEB_DIR` names a folder without the browser app, and `DataDirectoryError` when the data
/// directory cannot be written.
public func buildApplication(configuration: ServerConfiguration) async throws -> some ApplicationProtocol {
    try await buildApplication(configuration: configuration, encoder: nil)
}

/// The application, with the encoder's settings a test gives, the stand-in's (PLAN's S27d), or the configuration's; and the
/// ceiling a keyword list held for a layer is fetched under, which a test lowers to cut the fixtures (PLAN's S27e).
func buildApplication(configuration: ServerConfiguration, encoder: EncoderSettings?,
                      searchCeiling: Int = SearchRequest.retainedLimit) async throws -> some ApplicationProtocol {
    var logger = Logger(label: "frus-teams")
    logger.logLevel = ProcessInfo.processInfo.environment["LOG_LEVEL"].flatMap(Logger.Level.init(rawValue:)) ?? .info
    let components = try await ServerComponents.make(configuration: configuration, encoder: encoder, logger: logger)
    logger.info("frus-teams \(FRUSLightVersion.string): \(configuration.mode.rawValue) mode, data in \(configuration.dataDirectory.path), \(components.resources.manifest.count) volumes in the manifest from \(configuration.resourcesDirectory.path)")
    if let webClient = components.webClient {
        logger.info("Serving the browser app from \(webClient.directory.path)")
    } else {
        logger.info("No browser app at \(configuration.webDirectory.path): serving the API alone")
    }
    if !configuration.basePath.isRoot {
        logger.info("Serving under \(configuration.basePath), with /healthz and /readyz at the root too")
    }
    logger.info(configuration.userData
        ? "User data on: changes are taken from pages of \(configuration.publicAddress), with its token"
        : "User data off (FRUS_USER_DATA=off): this server is read-only")
    if configuration.auth == .header {
        let proxies = configuration.trustedProxies.map(\.description).joined(separator: ", ")
        let admins = configuration.adminUsers.isEmpty ? "no admins" : "admins \(configuration.adminUsers.sorted().joined(separator: ", "))"
        logger.info("Sign-in through a proxy (FRUS_AUTH=header): the user is \(configuration.authHeader) on requests from \(proxies), and every other request but /healthz and /readyz is refused; \(admins)")
    }
    if configuration.auth == .local {
        try await logAccounts(components.userStore, configuration: configuration, logger: logger)
    }
    if configuration.mode == .standalone {
        let library = components.library
        let source = library.sources.isGitHub ? "GitHub and history.state.gov" : "the mirror at \(configuration.libraryMirror?.absoluteString ?? "")"
        logger.info(configuration.offline
            ? "Standalone mode with FRUS_OFFLINE=true: the library in \(library.volumesDirectory.path) is read, and nothing is downloaded"
            : "Standalone mode: the library downloads volumes into \(library.volumesDirectory.path) from \(source)\(configuration.githubToken != nil && library.sources.isGitHub ? ", its listing with a GitHub token" : "")")
        if !configuration.userData {
            logger.warning("FRUS_USER_DATA is off, so Administration and its Library are too: the server serves the volumes it keeps, and downloads none")
        }
    }
    logEncoder(components.encoder.settings, logger: logger)
    if let folder = getenv("SQLITE_TMPDIR") {
        logger.info("SQLite's temporary files go to \(String(cString: folder))")
    }
    var app = apiApplication(
        router: buildRouter(state: components.state, resources: components.resources, reader: components.reader,
                            provider: components.provider, webClient: components.webClient,
                            userData: UserDataServices(store: components.userStore, configuration: configuration,
                                                       secrets: components.secrets, jobs: components.jobs),
                            leads: components.leads,
                            library: components.library, indexer: components.indexer, teiCheck: components.teiCheck,
                            encoder: components.encoder, vectors: components.vectors, base: configuration.basePath,
                            searchCeiling: searchCeiling, logger: logger),
        base: configuration.basePath,
        configuration: .init(address: .hostname(configuration.host, port: configuration.port), serverName: "frus-teams"),
        logger: logger)
    app.addServices(ImportWatcher(files: components.files, state: components.state,
                                  coordinator: components.imports, interval: configuration.importPollInterval,
                                  beforeOpening: { [indexer = components.indexer, library = components.library, resources = components.resources] in
                                      // The index brought to this build, and an upgrade begun or resumed (PLAN's S21e).
                                      await indexer.prepareAtStart(removingFiles: { volumeId in
                                          do { try await library.remove(volumeId) } catch LibraryRefusal.notDownloaded, LibraryRefusal.unknownVolume {}
                                          await resources.refreshLocalVolumes(in: library.volumesDirectory)
                                      })
                                  },
                                  // And the corrections a stop left waiting (PLAN's S21g).
                                  afterOpening: { [indexer = components.indexer] in
                                      await indexer.resumeAtStart()
                                      await indexer.resumeCorrectionsAtStart()
                                  },
                                  // Import mode's step 5, a job of the queue for the index found at the start and each an import
                                  // serves, and for each volume whose TEI file changes afterwards (PLAN's S21f).
                                  eachScan: { [teiCheck = components.teiCheck] in await teiCheck.ensureCurrent() }))
    if let backups = components.backups, let serverLock = components.serverLock {
        app.addServices(BackupService(backups: backups, serverLock: serverLock, logger: logger))
    }
    // The encoder's child stops with the server (PLAN's S27b).
    app.addServices(EncoderService(encoder: components.encoder))
    return app
}

/// Says whether the server searches by meaning (PLAN's S27b), and why not when it cannot.
private func logEncoder(_ settings: EncoderSettings, logger: Logger) {
    guard settings.enabled else {
        logger.info("Search by meaning's encoder is off (FRUS_ENCODER=off): it never starts, and the server offers no search by meaning")
        return
    }
    let missing = [(settings.binary, "encoder"), (settings.model, "search model")].filter { !FileManager.default.fileExists(atPath: $0.0.path) }
    if let (file, what) = missing.first {
        logger.warning("FRUS_ENCODER is on, and there is no \(what) at \(file.path), as an image holds it: the server cannot search by meaning")
    } else if let problem = settings.bundledProblem {
        logger.warning("FRUS_ENCODER is on, and \(problem): the server cannot search by meaning")
    } else {
        logger.info("Search by meaning's encoder is on: llama-server starts at the first query, over \(settings.model.path), and stops after \(settings.idleTimeout.components.seconds) seconds without one")
    }
}

/// Says how local accounts sign in (PLAN's S20b), and how to make the first when no account can.
private func logAccounts(_ store: RelationalUserStore, configuration: ServerConfiguration, logger: Logger) async throws {
    let accounts = try await Blocking.run { try store.accounts() }.filter(\.canSignIn)
    let proxies = configuration.trustedProxies.isEmpty
        ? "" : ", each browser's address read from X-Forwarded-For behind \(configuration.trustedProxies.map(\.description).joined(separator: ", "))"
    logger.info("Local accounts (FRUS_AUTH=local): people sign in at \(configuration.publicAddress) with a name and a password\(proxies); \(accounts.count) can sign in, \(accounts.filter { $0.role == .admin }.count) of them admins")
    if accounts.isEmpty {
        logger.warning("No account can sign in yet: make the first admin with docker compose exec frus frus-teams user add <name> --role admin")
    }
    if configuration.publicAddress.scheme == "https", configuration.trustedProxies.isEmpty {
        logger.warning("FRUS_PUBLIC_URL is https, so a proxy forwards to this server, and FRUS_TRUSTED_PROXIES names none: failed sign-ins are counted by the proxy's address, which everyone behind it shares, so a few failures slow everyone's. Name the proxy there")
    }
}

/// The application around `router`, under `base`, on the server's HTTP/1.1 channel, which watches
/// each connection for its client closing it (`APIServer.http1`). The server and the tests of that
/// watch both build it here.
func apiApplication(router: Router<APIRequestContext>, base: BasePath = .root, configuration: ApplicationConfiguration,
                    logger: Logger) -> Application<ServedRouter.Responder> {
    Application(router: ServedRouter(base: base, router: router), server: APIServer.http1,
                configuration: configuration, logger: logger)
}

/// The data directory exists but the server cannot write to it, as with a bind mount owned by
/// another user.
struct DataDirectoryError: Error, CustomStringConvertible {
    let path: String
    let underlying: any Error

    var description: String {
        "cannot write to \(path) (\(underlying.localizedDescription)). It must be writable by the server's user, UID \(getuid()). A named Docker volume is; for a host folder, run: chown -R \(getuid()):\(getgid()) <folder>"
    }
}

/// The user store's daily backup (S14b): a look at the start, then every few minutes and when the
/// hour begins, until the server shuts down. It holds the server's lock, so a restore cannot start
/// until it has stopped.
struct BackupService: Service, CustomStringConvertible {
    /// Its name in the service lifecycle's debug lines, which would otherwise describe its fields, with their modules (S38h).
    var description: String { "BackupService" }
    let backups: UserStoreBackups
    let serverLock: FileLock
    let logger: Logger

    func run() async throws {
        // Shutdown cancels the loop; that is the normal way out, not an error.
        try? await cancelWhenGracefulShutdown {
            var said: String?
            while !Task.isCancelled {
                let now = Date()
                do {
                    switch try await backups.check(at: now) {
                    case .notDue:
                        break
                    case .empty:
                        let line = "app.db holds no research yet, so no backup was taken"
                        if line != said { logger.info("\(line)") }
                        said = line
                    case .unchanged(let newest):
                        // Once for each newest, not at each look while one is due.
                        let line = "app.db has not changed since \(newest.name), the newest backup, so no other was taken"
                        if line != said { logger.info("\(line)") }
                        said = line
                    case .taken(let backup, let copy):
                        said = nil
                        switch copy {
                        case .none: logger.info("Backed up app.db to \(backup.url.path)")
                        case .copied: logger.info("Backed up app.db to \(backup.url.path), and copied it to \(backups.copyDirectory?.path ?? "")")
                        case .failed(let reason):
                            logger.warning("Backed up app.db to \(backup.url.path), but could not copy it to \(backups.copyDirectory?.path ?? ""): \(reason)")
                        }
                    }
                } catch {
                    said = nil
                    logger.error("The backup of app.db failed, and is tried again in five minutes: \(error)")
                }
                // Once the backup is taken and copied, the remote's (PLAN's S36a): what it has not taken yet.
                if let remote = backups.remote {
                    do {
                        for send in try await backups.send(at: Date(), asked: false) {
                            switch send {
                            case .sent(let backup):
                                logger.info("Sent \(backup.name) to \(remote.name)")
                            case .failed(let backup, let reason):
                                logger.warning("\(backup.name) could not be sent to \(remote.name), and is sent again in an hour: \(reason)")
                            }
                        }
                    } catch {
                        logger.error("What \(remote.name) has taken of the backups could not be recorded, and is sent again in five minutes: \(error)")
                    }
                }
                let untilHour = backups.schedule.nextHour(after: now).timeIntervalSince(Date())
                try await Task.sleep(for: min(BackupSchedule.checkInterval, .milliseconds(Int64(max(1, untilHour) * 1_000))))
            }
        }
        withExtendedLifetime(serverLock) {}
    }
}

/// Stops the encoder's child at the server's end (PLAN's S27b): it waits for the graceful shutdown, then
/// asks the child to end, and ends it if it does not.
struct EncoderService: Service, CustomStringConvertible {
    var description: String { "EncoderService" }
    let encoder: QueryEncoder

    func run() async throws {
        // Shutdown, or the cancellation of this task, ends the wait; either way the child stops.
        try? await gracefulShutdown()
        await encoder.shutdown()
    }
}

/// Opens the index found at start, then looks for a new export in /data/import every
/// `interval`, until the server shuts down.
struct ImportWatcher: Service, CustomStringConvertible {
    var description: String { "ImportWatcher" }
    let files: DataDirectory
    let state: ServerState
    let coordinator: ImportCoordinator
    let interval: Duration
    /// Before the index found at start is opened: a Standalone server folds the log a stop left (S21d).
    var beforeOpening: (@Sendable () async -> Void)? = nil
    /// Once the index found at start is open: a Standalone server's library indexes what waits (S21d).
    var afterOpening: (@Sendable () async -> Void)? = nil
    /// Once the index found at start is open, and after each look in /data/import: Import mode's step 5 begins
    /// for the index served, once for each (PLAN's S21f).
    var eachScan: (@Sendable () async -> Void)? = nil

    func run() async throws {
        await beforeOpening?()
        await state.openExistingIndex(files: files)
        await afterOpening?()
        await eachScan?()
        // Shutdown cancels the loop; that is the normal way out, not an error.
        try? await cancelWhenGracefulShutdown {
            while !Task.isCancelled {
                await coordinator.scan()
                await eachScan?()
                try await Task.sleep(for: interval)
            }
        }
    }
}
