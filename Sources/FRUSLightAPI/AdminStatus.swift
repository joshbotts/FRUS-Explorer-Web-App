// /api/v1/admin/status, /api/v1/admin/backups and /api/v1/admin/index/reset (PLAN's S20d): what the
// admin's Status shows, the mode, the index and the volumes it serves, the user store and its
// migration, the backups, the stored keys' key file and the server's version, with the job running;
// the backups the server keeps, for its Backups list beside S14b's archive; and the recovery action
// that removes the served index in Import mode, a job of the queue, so that it waits for any import
// before it and the server then waits for an export, as at its first start; in Standalone mode, from PLAN's
// S21e, the indexer's job that empties the index and indexes the library again (IndexUpkeep.swift). An
// admin's, behind `AdminRoutes`' guard.
//   GET  /api/v1/admin/status
//   GET  /api/v1/admin/backups
//   POST /api/v1/admin/index/reset   202, with the job

import FRUSLightCore
import Foundation
import Hummingbird

/// `GET /api/v1/admin/status`.
public struct AdminStatus: Codable, Equatable, Sendable, ResponseEncodable {
    public var version: String
    /// `import` or `standalone`.
    public var mode: String
    public var auth: String
    public var userData: Bool
    public var startedAt: String
    public var supportedIndexVersion: Int
    public var readiness: Readiness
    /// The index served, as `/api/v1/status` gives it; absent while none is.
    public var index: IndexSummary?
    /// The volumes the published catalogue lists.
    public var catalogueVolumes: Int
    public var store: Store
    /// The daily backups; absent for a PostgreSQL store, whose backups are its database service's.
    public var backups: Backups?
    public var keys: Keys
    public var jobs: Jobs

    public struct Store: Codable, Equatable, Sendable {
        /// `sqlite`, app.db, or `postgreSQL`.
        public var kind: String
        /// The newest migration applied, and this build's.
        public var migration: Int
        public var latestMigration: Int
    }

    public struct Backups: Codable, Equatable, Sendable {
        /// The daily backups kept, at most `kept`.
        public var daily: Int
        public var kept: Int
        /// The newest daily backup; absent before the first.
        public var newest: BackupManifest.Version?
        /// When a backup is due each day, as `03:00`, in `timeZone`.
        public var hour: String
        public var timeZone: String
        /// Whether each is also copied to a folder on the host, `FRUS_BACKUP_COPY_DIR`.
        public var copiedToHost: Bool
        /// The remote each is also sent to, `FRUS_BACKUP_REMOTE` (PLAN's S36a); absent where there is none.
        public var remote: BackupRemoteStatus?
    }

    public struct Keys: Codable, Equatable, Sendable {
        /// The id of the key file the stored keys are sealed under, which says nothing of the key.
        public var keyFileId: String
        /// How many keys the store holds, every owner's.
        public var stored: Int
    }

    public struct Jobs: Codable, Equatable, Sendable {
        public var queued: Int
        /// The job running, if one is.
        public var running: AdminJob?
    }
}

/// `GET /api/v1/admin/backups`.
public struct AdminBackups: Codable, Equatable, Sendable, ResponseEncodable {
    /// Every backup and copy the server keeps, newest first, as the archive's manifest lists them;
    /// none for a PostgreSQL store.
    public var backups: [BackupManifest.Version]
    /// Whether the store is app.db, which the server backs up; false for a PostgreSQL store.
    public var backedUp: Bool
    public var copiedToHost: Bool
    /// The remote each daily backup is also sent to (PLAN's S36a); absent where there is none.
    public var remote: BackupRemoteStatus?
}

/// The remote each daily backup is also sent to (PLAN's S36a), `FRUS_BACKUP_REMOTE`, and what it has taken, as
/// the server recorded its sends.
public struct BackupRemoteStatus: Codable, Equatable, Sendable {
    /// The remote, as `FRUS_BACKUP_REMOTE` names it.
    public var name: String
    /// The newest backup it took; absent before the first.
    public var newest: BackupRemoteRecord.Sent?
    /// The newest send that failed, until a send succeeds.
    public var failure: BackupRemoteRecord.Failure?

    init(_ record: BackupRemoteRecord) {
        name = record.remote
        newest = record.sent.first
        failure = record.failure
    }
}

enum AdminStatusRoutes {
    static func add(to admin: RouterGroup<APIRequestContext>, services: UserDataServices, state: ServerState,
                    resources: ServerResources, indexer: LibraryIndexer? = nil) {
        let store = services.store
        let files = DataDirectory(root: state.configuration.dataDirectory)

        admin.get("status") { request, _ -> EditedResponse<AdminStatus> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let served = await state.status()
            let configuration = state.configuration
            let (directory, copies) = (services.backupsDirectory, services.backupCopyDirectory)
            let (remote, record) = (services.backupRemote, services.backupRemoteRecord)
            // Off the cooperative pool: the store's reads, and the backups' folder with the newest's migration, and
            // the remote's record.
            let (migration, stored, kept, sent) = try await Blocking.run {
                (try store.schemaVersion(), try store.secretCounts().values.reduce(0, +),
                 directory.map { (UserStoreBackup.files(in: $0).filter { $0.kind == .daily }.count,
                                  BackupManifest.newestDaily(in: $0, copyDirectory: copies)) },
                 remote.map { BackupRemoteRecord.read(record, remote: $0) })
            }
            var backups: AdminStatus.Backups?
            if let kept {
                let schedule = BackupSchedule(hour: configuration.backupHour)
                backups = .init(daily: kept.0, kept: UserStoreBackups.kept, newest: kept.1,
                                hour: String(format: "%02d:00", schedule.hour), timeZone: schedule.timeZone.identifier,
                                copiedToHost: copies != nil, remote: sent.map(BackupRemoteStatus.init))
            }
            let jobs = await services.jobs.jobs()
            let status = AdminStatus(
                version: served.version, mode: served.mode.rawValue, auth: served.auth.rawValue, userData: services.enabled,
                startedAt: served.startedAt, supportedIndexVersion: served.supportedIndexVersion, readiness: served.readiness,
                index: served.index, catalogueVolumes: resources.manifest.count,
                store: .init(kind: configuration.userStore == .sqlite ? "sqlite" : "postgreSQL", migration: migration,
                             latestMigration: UserStoreMigrations.all.count),
                backups: backups, keys: .init(keyFileId: services.secrets.key.id, stored: stored),
                jobs: .init(queued: jobs.filter { $0.state == .queued }.count,
                            running: jobs.first { $0.state == .running }.map(AdminJob.init)))
            return EditedResponse(headers: [.cacheControl: "no-store"], response: status)
        }

        admin.get("backups") { request, _ -> EditedResponse<AdminBackups> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let copies = services.backupCopyDirectory
            let (remote, record) = (services.backupRemote, services.backupRemoteRecord)
            var backups: [BackupManifest.Version] = []
            var sent: BackupRemoteRecord?
            if let directory = services.backupsDirectory {
                (backups, sent) = try await Blocking.run {
                    let sent = remote.map { BackupRemoteRecord.read(record, remote: $0) }
                    return (BackupManifest.versions(in: directory, copyDirectory: copies, remote: sent), sent)
                }
            }
            return EditedResponse(headers: [.cacheControl: "no-store"],
                                  response: AdminBackups(backups: backups, backedUp: services.backupsDirectory != nil,
                                                         copiedToHost: copies != nil, remote: sent.map(BackupRemoteStatus.init)))
        }

        admin.post("index/reset") { request, context -> EditedResponse<AdminJob> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let user = try context.requireUser()
            // An index import before it would make an index live that the reset then removed, with its
            // file gone from the drop zone: the reset waits for none, and one queued after it runs after it.
            if await services.jobs.jobs().contains(where: { $0.kind == .indexImport && !$0.state.isFinished }) {
                throw APIProblem(.conflict, code: "IMPORT_IN_PROGRESS",
                                 detail: "An index import is queued or running: reset the index once it has ended, or cancel it first.")
            }
            // Standalone's reset (PLAN's S21e): the index emptied, and the library's volumes indexed into it again.
            if state.configuration.mode == .standalone || indexer?.mode == .standalone {
                guard let indexer else {
                    throw APIProblem(.conflict, code: "RESET_NOT_AVAILABLE", detail: "This server holds no indexer to index its volumes again.")
                }
                let job: Job
                do {
                    job = try await indexer.reset(requestedBy: user.id)
                } catch {
                    throw APIProblem(.serviceUnavailable, code: "JOB_NOT_QUEUED",
                                     detail: "The reset could not be queued, since the server could not keep its job: try again in a moment.")
                }
                context.logger.info("\(user.id) asked for the index to be emptied and indexed again, as job \(job.id)")
                let location = context.basePath.prefixing("/api/v1/admin/jobs/\(job.id)")
                return EditedResponse(status: .accepted, headers: [.location: location, .cacheControl: "no-store"], response: AdminJob(job))
            }
            let generation = await state.indexGeneration
            let job: Job
            do {
                job = try await services.jobs.submit(.indexReset, subject: nil, requestedBy: user.id, id: nil) { job in
                    try await job.step("Removing the served index")
                    try await job.commit()
                    let removed = try await state.resetIndex(files: files, askedAt: generation)
                    return removed.map {
                        "Removed the index of \($0.documents) documents from \($0.volumes) volumes: the server waits for an export in /data/import"
                    } ?? "No index was served: the server waits for an export in /data/import"
                }
            } catch {
                throw APIProblem(.serviceUnavailable, code: "JOB_NOT_QUEUED",
                                 detail: "The reset could not be queued, since the server could not keep its job: try again in a moment.")
            }
            context.logger.info("\(user.id) asked for the served index to be removed, as job \(job.id)")
            let location = context.basePath.prefixing("/api/v1/admin/jobs/\(job.id)")
            return EditedResponse(status: .accepted, headers: [.location: location, .cacheControl: "no-store"], response: AdminJob(job))
        }
    }
}
