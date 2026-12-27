// Send to Zotero Library (PLAN's S22e, S35b): a document, from Cite, as the app's Share menu and the Mac's Share
// popover send one, and a collection, from its export sheet, as the app's sheet sends one, each through the kit's
// `ZoteroAPIClient` with the user's own Zotero key, which the server keeps (`SecretVault`, PLAN's S20c) and hands to the
// client for the send alone. The items are the kit's exporter's: a document's `ZoteroJSONExporter.makeItem` over Cite's
// metadata with the user's tags and notes, a collection's those its resolve gives each document, as its RIS file takes
// them, both made while the request is answered. A collection's send is kept in its history as the app keeps it,
// `zotero-api` with the documents it sent.
//
// From S35b every send runs as a job on the server's queue (S20d), its own kind, which the page follows by its id: its
// line is what the kit's send last said through its `status`, each step and each wait on Zotero's word with its seconds,
// in the kit's words. A send that stops part-way is finished as the app's since FRUS-Explorer#2056: its progress is kept
// as it goes, in the user store (`ZoteroSendStore`, migration 11), and given back to the kit (`resuming:`), so that a
// finish makes no second Zotero collection and writes nothing twice; a progress outlives its job until its
// `expiresAt`, 12 hours after the write it holds in flight was first sent. A user has one send of a subject at a time:
// asked again while it waits or runs, the route gives that job.
//
// App code mirrored here, held to its source by `LookUpParityTests` and `ZoteroSendParityTests`:
// `ZoteroJSONExporter.fetchTagsAndNotes` (the names of the document's tags and its notes' tags, sorted, and its notes'
// bodies that are not empty), the document's send with no collection, and the collection's, its documents in their
// order, its name the kit's `zoteroCollectionName`, and its history rows; and the sends' `sendToZoteroLibrary()`, the
// stopped send read before the send and given back to the kit, kept as the send goes, dropped when it finishes, and kept
// with its sentence when it stops.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import Logging
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// What a send added (`ZoteroSendResult`): the items and notes Zotero took, those it refused, the documents a finish
/// left in the library because they had left the collection since its send stopped, and the address of the collection
/// or library on zotero.org, the app's View in Zotero.
public struct ZoteroSent: Codable, Equatable, Sendable {
    public var addedItems: Int
    public var failedItems: Int
    public var addedNotes: Int
    public var itemsLeftInLibrary: Int
    public var webURL: String?
}

extension ZoteroSent {
    init(_ result: ZoteroSendResult) {
        self.init(addedItems: result.addedItems, failedItems: result.failedItems, addedNotes: result.addedNotes,
                  itemsLeftInLibrary: result.itemsLeftInLibrary, webURL: result.webURL?.absoluteString)
    }
}

/// A send's job, which the page follows: its id, where it stands and what the send last said.
public struct ZoteroJob: Codable, Equatable, Sendable {
    public var id: String
    /// `queued`, `running`, `succeeded`, `failed` or `cancelled`.
    public var state: String
    /// What the send last said: its step, or how long Zotero asked it to wait, in the kit's words.
    public var progress: String?
    /// Why it failed, in the server's words.
    public var error: String?

    init(_ job: Job) {
        id = job.id
        state = job.state.rawValue
        progress = job.progress
        error = job.state == .failed ? job.error : nil
    }
}

/// Why a send ended without its result: a problem's code and its sentence, the kit's with the web's place for keys.
public struct ZoteroFailure: Codable, Equatable, Sendable {
    public var code: String
    public var detail: String

    init(code: String, detail: String) {
        self.code = code
        self.detail = detail
    }

    init(_ problem: APIProblem) {
        self.init(code: problem.code, detail: problem.detail)
    }
}

/// A send of the subject that stopped part-way, which Finish Sending finishes (`StoppedZoteroSend`): how far it got,
/// when it last changed, why it stopped, and until when it can be finished.
public struct ZoteroStopped: Codable, Equatable, Sendable {
    /// The documents Zotero took.
    public var writtenItemCount: Int
    /// The notes Zotero took.
    public var writtenNoteCount: Int
    /// What the write Zotero may have taken without the send knowing carries, its answer lost or a 5xx: `collection`,
    /// `items` or `notes`, or nil.
    public var writeInFlight: String?
    /// When the send last changed its progress, as the store writes dates.
    public var updatedAt: String
    /// From when no finish may start.
    public var expiresAt: String
    /// The sentence the send stopped with, or nil when the server ended before the send did.
    public var reason: String?

    init(_ record: StoppedZoteroSend) {
        writtenItemCount = record.progress.writtenItemCount
        writtenNoteCount = record.progress.writtenNoteCount
        writeInFlight = record.progress.writeInFlight?.rawValue
        updatedAt = UserStoreDate.text(record.progress.updatedAt)
        expiresAt = UserStoreDate.text(record.progress.expiresAt)
        reason = record.reason
    }
}

/// A subject's send, as the page reads it: its job, while it waits or runs, or, from the job's own route, once it has
/// ended, with what it added or why it did not; and the send of the subject that stopped part-way, if the user's
/// stored Zotero key has one to finish.
public struct ZoteroSendState: Codable, Equatable, Sendable, ResponseEncodable {
    public var job: ZoteroJob?
    public var sent: ZoteroSent?
    public var failure: ZoteroFailure?
    public var stopped: ZoteroStopped?
}

/// The sends' jobs this server holds (PLAN's S35b): each one's subject, and, once it has ended, what it added or why it
/// did not, which the page reads by its id. A person's request for a subject of a space whose send waits or runs is that
/// send, and two requests at once queue one. One holds the sends of every space, the person's own and a team's
/// (PLAN's S38c), so that a send asked for in one is followed under its own space's address alone.
actor ZoteroSendJobs {
    /// How a send ended.
    enum Outcome: Sendable, Equatable {
        case sent(ZoteroSent)
        case failed(ZoteroFailure)
    }

    struct Entry: Sendable {
        let subject: ZoteroSendSubject
        var outcome: Outcome?
    }

    private var entries: [String: Entry] = [:]
    /// The jobs' ids, oldest first, so that the oldest are forgotten past `kept`.
    private var order: [String] = []
    private var submitting: [String: Task<Job, any Error>] = [:]

    /// How many sends are remembered, the oldest forgotten first: as many as the queue keeps finished jobs.
    static let kept = InProcessJobQueue.kept

    /// The send of `subject` that `access`'s person asked for in its space and that has not ended, the one being queued
    /// meanwhile, or the one `submit` queues now.
    func job(of access: SpaceAccess, subject: ZoteroSendSubject, in queue: any JobQueue,
             submit: @escaping @Sendable () async throws -> Job) async throws -> Job {
        let key = access.person.id + "\n" + ZoteroRoutes.jobSubject(subject, in: access)
        if let pending = submitting[key] { return try await pending.value }
        if let job = await unfinished(of: access, subject: subject, in: queue) { return job }
        // Asked again while the queue answered: that request's job is this one.
        if let pending = submitting[key] { return try await pending.value }
        let task = Task { try await submit() }
        submitting[key] = task
        defer { submitting[key] = nil }
        let job = try await task.value
        remember(job.id, subject: subject)
        return job
    }

    /// The send of `subject` that `access`'s person asked for in its space and that waits or runs, or nil: read from the
    /// queue, which holds each job until it ends, by the person and the subject its row names, with its space, however
    /// many sends the server has remembered since.
    nonisolated func unfinished(of access: SpaceAccess, subject: ZoteroSendSubject, in queue: any JobQueue) async -> Job? {
        let named = ZoteroRoutes.jobSubject(subject, in: access)
        return await queue.jobs().first {
            $0.kind == .zoteroSend && $0.requestedBy == access.person.id && $0.subject == named && !$0.state.isFinished
        }
    }

    /// The send of this id, if it is one this server remembers.
    func entry(_ id: String) -> Entry? { entries[id] }

    /// Keeps how the send of `subject` under the job `id` ended.
    func keep(_ outcome: Outcome, for id: String, subject: ZoteroSendSubject) {
        remember(id, subject: subject)
        entries[id]?.outcome = outcome
    }

    private func remember(_ id: String, subject: ZoteroSendSubject) {
        guard entries[id] == nil else { return }
        entries[id] = Entry(subject: subject)
        order.append(id)
        while order.count > Self.kept { entries[order.removeFirst()] = nil }
    }
}

/// What a send's job sends: its subject, the items made while the request was answered, the Zotero collection's name
/// for a collection's, and the collection whose history keeps it.
struct ZoteroSendWork: Sendable {
    let subject: ZoteroSendSubject
    let items: [ZoteroJSONExporter.Item]
    let collectionName: String?
    let collection: CollectionExport?
}

enum ZoteroRoutes {
    /// `sends`, the router's memory of its sends, one for the routes of every space.
    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources,
                    reader: ReaderService, provider: ServedIndexProvider, sends: ZoteroSendJobs) {
        let store = services.store
        let parses = CollectionDocumentParses(reader: reader, resources: resources)

        // Cite's: the document, with no collection, into the person's library.
        me.post("volumes/:volumeId/documents/:documentId/zotero") { request, context -> EditedResponse<ZoteroSendState> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            _ = try await zoteroKey(of: access.personID, services: services)
            let subject = ZoteroSendSubject.document(volumeId: try context.parameters.require("volumeId"),
                                                     documentId: try context.parameters.require("documentId"))
            if let pending = try await pending(subject, for: access, services: services, sends: sends) { return pending }
            let cited = try await CitationRoutes.cite(context: context, reader: reader, provider: provider, resources: resources)
            let document = DocumentKey(volumeId: cited.volumeId, documentId: cited.documentId)
            let (tags, notes) = try await tagsAndNotes(of: document, for: access.space, in: store)
            let item = ZoteroJSONExporter.makeItem(document: cited.document, volume: cited.volume, year: cited.year,
                                                   url: cited.canonicalURL, isEditorialNote: cited.isEditorialNote,
                                                   tags: tags, notes: notes)
            let work = ZoteroSendWork(subject: subject, items: [item], collectionName: nil, collection: nil)
            return try await queued(work, for: access, services: services, sends: sends, logger: context.logger)
        }
        me.get("volumes/:volumeId/documents/:documentId/zotero") { request, context -> EditedResponse<ZoteroSendState> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let subject = ZoteroSendSubject.document(volumeId: try context.parameters.require("volumeId"),
                                                     documentId: try context.parameters.require("documentId"))
            return try await standing(subject, for: access, services: services, sends: sends)
        }

        // The export sheet's: the collection's documents, in their order, into a new Zotero collection of its name.
        me.post("collections/:collectionId/zotero") { request, context -> EditedResponse<ZoteroSendState> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            _ = try await zoteroKey(of: access.personID, services: services)
            if let pending = try await pending(.collection(collection.id), for: access, services: services, sends: sends) { return pending }
            let research = try await CollectionResearch.read(for: access, in: store)
            let served = try await provider.servedIfReady()
            try await CollectionExportRoutes.warm(collection, resources: resources)
            // As the RIS file's: the documents alone, with no summary phase (`resolvedZoteroDocuments()`).
            let documents = try await context.whileClientConnected {
                let refs = collection.savedSearchId == nil ? nil
                    : try await CollectionExportRoutes.smartRefs(of: collection, for: access.space, in: store, provider: provider)
                return try await CollectionExportRoutes.resolveDocuments(collection, smartRefs: refs, research: research, served: served,
                                                                         resources: resources, parses: parses)
            }
            // The records the RIS file prints, under the options it is written with: each document's research notes go
            // only where they print (`ZoteroCollectionExporter.records(for:options:)`, FRUS-Explorer#2029).
            let items = ZoteroCollectionExporter.records(for: documents.map { .document($0) },
                                                         options: CollectionExportFormat.zoteroJSON.exportOptions(for: collection))
            guard !items.isEmpty else {
                throw APIProblem(.conflict, code: "NOTHING_TO_EXPORT", detail: "This collection has no documents to send.")
            }
            let work = ZoteroSendWork(subject: .collection(collection.id), items: items,
                                      collectionName: CollectionExportNaming.zoteroCollectionName(savedName: collection.name),
                                      collection: collection)
            return try await queued(work, for: access, services: services, sends: sends, logger: context.logger)
        }
        me.get("collections/:collectionId/zotero") { request, context -> EditedResponse<ZoteroSendState> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            return try await standing(.collection(collection.id), for: access, services: services, sends: sends)
        }

        // A send's job, which the page follows until it ends: the person's own alone, by its id, under the space it was
        // asked for in.
        me.get("zotero/sends/:jobId") { request, context -> EditedResponse<ZoteroSendState> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("jobId")
            guard let job = await services.jobs.job(id), job.kind == .zoteroSend, job.requestedBy == access.person.id,
                  space(ofJob: job.subject) == (access.isOwn ? nil : access.space.id) else {
                throw APIProblem(.notFound, code: "JOB_NOT_FOUND", detail: "No send to Zotero of yours is a job with the id \(id).")
            }
            let entry = await sends.entry(id)
            var state = ZoteroSendState(job: ZoteroJob(job))
            if job.state.isFinished {
                switch entry?.outcome {
                case .sent(let sent): state.sent = sent
                case .failed(let failure): state.failure = failure
                case nil: break
                }
            }
            // Once the job has ended, the subject's stopped send, unless another send of the subject waits or runs. What
            // the server remembers of its sends does not outlive a restart, and the job's row does: its subject read
            // back, so that a send a restart stopped is still offered to finish.
            if job.state.isFinished, let subject = entry?.subject ?? ZoteroRoutes.subject(ofJob: job.subject),
               await sends.unfinished(of: access, subject: subject, in: services.jobs) == nil {
                state.stopped = try await stopped(subject, for: access, services: services)
            }
            return EditedResponse(headers: [.cacheControl: "no-store"], response: state)
        }
    }

    // MARK: The routes' answers

    /// Queues `work` as the send of `access`'s person from its space, or gives their send of its subject there that waits
    /// or runs: 202, with the job. A send a cancel stops, before it began or between its steps, ends with the sentence
    /// that says why: an admin's cancel in Jobs, or the person's Zotero key taken away.
    private static func queued(_ work: ZoteroSendWork, for access: SpaceAccess, services: UserDataServices, sends: ZoteroSendJobs,
                               logger: Logger) async throws -> EditedResponse<ZoteroSendState> {
        let person = access.personID
        let job = try await sends.job(of: access, subject: work.subject, in: services.jobs) {
            let id = UUID().uuidString
            let subject = work.subject
            return try await services.jobs.submit(.zoteroSend, subject: jobSubject(subject, in: access), requestedBy: person.id, id: id,
                                                  onCancel: {
                let failure = await cancelFailure(of: person, services: services)
                await sends.keep(.failed(failure), for: id, subject: subject)
            }) { job in
                do {
                    return try await send(work, job: job, access: access, services: services, sends: sends, logger: logger)
                } catch let stop as JobCancelled {
                    let failure = await cancelFailure(of: person, services: services)
                    await sends.keep(.failed(failure), for: job.id, subject: subject)
                    throw stop
                }
            }
        }
        return try await answer(job, of: work.subject, for: access, services: services)
    }

    /// The send of `subject` that `access`'s person asked for in its space and that waits or runs, as a request for another
    /// gives it, or nil.
    private static func pending(_ subject: ZoteroSendSubject, for access: SpaceAccess, services: UserDataServices,
                                sends: ZoteroSendJobs) async throws -> EditedResponse<ZoteroSendState>? {
        guard let job = await sends.unfinished(of: access, subject: subject, in: services.jobs) else { return nil }
        return try await answer(job, of: subject, for: access, services: services)
    }

    /// 202, naming the send's job. No stopped send is given while it waits or runs: what a send keeps as it goes is its own
    /// progress, which is no send that stopped, and the page keeps until the job ends the stopped send it set out to
    /// finish, as the app's sheet keeps it.
    private static func answer(_ job: Job, of subject: ZoteroSendSubject, for access: SpaceAccess,
                               services: UserDataServices) async throws -> EditedResponse<ZoteroSendState> {
        let kept = job.state.isFinished ? try await stopped(subject, for: access, services: services) : nil
        let state = ZoteroSendState(job: ZoteroJob(job), stopped: kept)
        return EditedResponse(status: .accepted, headers: [.cacheControl: "no-store"], response: state)
    }

    /// The subject's send as it stands: its job while it waits or runs, or else its stopped send.
    private static func standing(_ subject: ZoteroSendSubject, for access: SpaceAccess, services: UserDataServices,
                                 sends: ZoteroSendJobs) async throws -> EditedResponse<ZoteroSendState> {
        let job = await sends.unfinished(of: access, subject: subject, in: services.jobs)
        let kept = job == nil ? try await stopped(subject, for: access, services: services) : nil
        let state = ZoteroSendState(job: job.map(ZoteroJob.init), stopped: kept)
        return EditedResponse(headers: [.cacheControl: "no-store"], response: state)
    }

    /// The send of `subject` of `access`'s space that its person keeps for their stored Zotero key, which a finish may
    /// start from now; none while they keep no key, as the app's row offers none while no account is connected
    /// (`finishableZoteroSend`).
    private static func stopped(_ subject: ZoteroSendSubject, for access: SpaceAccess,
                                services: UserDataServices) async throws -> ZoteroStopped? {
        let store = services.store
        let vault = services.secrets
        let now = services.now()
        let (person, space) = (access.person.id, access.space.id)
        return try await Blocking.run {
            guard let keyUpdatedAt = try vault.entries(for: .user(person))[.zotero] else { return nil }
            return try store.stoppedZoteroSend(of: subject, in: space, sentWithKeyOf: keyUpdatedAt, for: person, at: now)
                .map(ZoteroStopped.init)
        }
    }

    // MARK: The send's job

    /// What a send's row in the admin's Jobs list says it sends, holding nothing of a reader's research, as a job's subject
    /// never does: a collection by its id, as Suggested Next's job names its project, and a document by its own; and from
    /// a team's space, the team's id after it (PLAN's S38c), since an import keeps each record's id, so that one
    /// collection's id can be in two spaces, and a team is not deleted while a send from it waits or runs.
    static func jobSubject(_ subject: ZoteroSendSubject, in access: SpaceAccess) -> String {
        let named = switch subject {
        case .collection(let id): "Collection \(id.uuidString)"
        case .document(let volumeId, let documentId): "\(volumeId)/\(documentId)"
        }
        return access.isOwn ? named : named + teamPart + access.space.id
    }

    /// What separates a send's subject from the team it was sent from.
    static let teamPart = " from "

    /// The team a send's job was sent from, read back from its row (`jobSubject(_:in:)`), or nil for one of a person's own.
    static func space(ofJob text: String?) -> String? {
        guard let text, let range = text.range(of: teamPart, options: .backwards) else { return nil }
        let space = String(text[range.upperBound...])
        return SpaceIDs.isSpace(space) ? space : nil
    }

    /// The subject a send's job names, read back from its row (`jobSubject(_:in:)`), or nil for a row that names none.
    static func subject(ofJob named: String?) -> ZoteroSendSubject? {
        guard var text = named else { return nil }
        if let space = space(ofJob: text) { text = String(text.dropLast(teamPart.count + space.count)) }
        let collection = "Collection "
        if text.hasPrefix(collection) { return UUID(uuidString: String(text.dropFirst(collection.count))).map { .collection($0) } }
        let parts = text.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
        return .document(volumeId: String(parts[0]), documentId: String(parts[1]))
    }

    /// The job's first line, the web's own, while the key's account is read: the app reads it as an account is connected.
    static let checkingKey = "Checking your Zotero key…"

    /// The sentence of a send an admin cancelled in Jobs.
    static let cancelled = ZoteroFailure(code: "ZOTERO_SEND_CANCELLED", detail: "The send was cancelled in Jobs before it finished.")

    /// The sentence of a send a cancel stopped: the key's, as for a send asked for with none, once the person's Zotero key
    /// has been taken away, by them or with their research, which cancels their sends; and otherwise the cancel in Jobs.
    static func cancelFailure(of person: PersonID, services: UserDataServices) async -> ZoteroFailure {
        await keyTakenAway(of: person, services: services) ? ZoteroFailure(problem(.missingCredentials)) : cancelled
    }

    /// Whether `person` keeps no Zotero key now; false while the store cannot say.
    static func keyTakenAway(of person: PersonID, services: UserDataServices) async -> Bool {
        guard let keys = try? await Blocking.run({ try services.secrets.entries(for: .user(person.id)) }) else { return false }
        return keys[.zotero] == nil
    }

    /// Stops each send of `person`'s that waits or runs, from any space, as `by` asked, once the key it sends with is taken
    /// away, by its removal or with the person's research: one that waits ends at once, and one that runs before its next
    /// write. The store keeps nothing of either after, as it keeps no stopped send for a person who keeps no key.
    static func stopSends(of person: PersonID, by: String?, in queue: any JobQueue) async {
        for job in await queue.jobs() where job.kind == .zoteroSend && job.requestedBy == person.id && !job.state.isFinished {
            _ = try? await queue.cancel(job.id, by: by)
        }
    }

    /// The send, as the app's `sendToZoteroLibrary()` makes it, a collection's and a document's: the user's stopped send of
    /// the subject to the key's account read first and given back to the kit, kept as the send goes, dropped when it
    /// finishes, and kept with its sentence when it stops; a collection's documents counted in the history as the app's
    /// sheet counts them. Each line of the send is the job's, and an admin's cancel stops the send, which keeps how far
    /// it got; the key's removal stops it too, and then it keeps nothing. The job's own lines and its error hold no key
    /// and nothing of the user's research.
    private static func send(_ work: ZoteroSendWork, job: JobContext, access: SpaceAccess, services: UserDataServices,
                             sends: ZoteroSendJobs, logger: Logger) async throws -> String? {
        let store = services.store
        // The person's key and their kept sends; the space's collection or document.
        let (person, space) = (access.personID, access.space.id)
        func failed(_ failure: ZoteroFailure) async -> JobFailed {
            await sends.keep(.failed(failure), for: job.id, subject: work.subject)
            return JobFailed(failure.detail)
        }
        try await job.step(checkingKey)
        // Someone taken out of the team, or who left it, while the send's documents were being gathered, which can take a
        // while, is sent none of its records (PLAN's S39c): `stopSends(of:from:)` found no send of theirs to stop then, and
        // finds each one queued before it looked.
        guard await SpaceGuard.stillMember(access, store: store) else { throw JobCancelled() }
        // The key as it is when the send runs: one removed since the send was asked for sends nothing.
        let key: String
        let keyUpdatedAt: Date
        do {
            key = try await zoteroKey(of: person, services: services)
            guard let stamp = try await Blocking.run({ try services.secrets.entries(for: .user(person.id))[.zotero] }) else {
                throw problem(.missingCredentials)
            }
            keyUpdatedAt = stamp
        } catch let problem as APIProblem {
            throw await failed(ZoteroFailure(problem))
        }
        let now = services.now()
        // A stopped send past its time is dropped, every user's, so that none outlives its 12 hours by long.
        _ = try? await Blocking.run { try store.pruneZoteroSends(at: now) }
        let client = ZoteroAPIClient(session: services.outside.zoteroSession)
        let account: ZoteroKeyInfo
        do {
            account = try await client.resolveAccount(key: key)
        } catch {
            throw await failed(failure(error))
        }
        // The key's account now known, the stopped sends to it are offered for this key, and this subject's is finished.
        let earlier = try await Blocking.run {
            try store.markZoteroSends(to: account.userID, keyUpdatedAt: keyUpdatedAt, for: person.id)
            return try store.stoppedZoteroSend(of: work.subject, in: space, to: account.userID, for: person.id, at: now)
        }
        // How many of the documents sent before the history counts already: a finish records the rest. A document's
        // send records no history.
        let recorded = work.collection == nil ? 0 : earlier?.recordedItemCount ?? 0
        // A cancel asked for while the key's account was read, in Jobs or by the key's removal, stops the send before its
        // first write.
        try await job.checkpoint()
        let (lines, said) = AsyncStream.makeStream(of: String.self)
        let reporter = Task {
            for await line in lines { await job.progress(line) }
        }
        let subject = work.subject
        let sending = Task {
            // On a queue of its own, as Collocates' scan runs (S29f), off Swift's cooperative pool: the kit calls `progress:`
            // as it sends, and the store's write there would hold one of the pool's threads while the store makes it wait.
            try await CollocationExecutor.run(label: "frus-light.zotero-send") {
                try await client.send(
                    items: work.items,
                    collectionName: work.collectionName,
                    apiKey: key,
                    userID: account.userID,
                    username: account.username,
                    resuming: earlier?.progress,
                    status: { message in said.yield(message) },
                    progress: { progress in
                        // Kept before each write leaves and after each answer, so that a send the server does not live to
                        // see end can be finished too; and only while the user keeps a Zotero key.
                        _ = try? store.keepZoteroSend(StoppedZoteroSend(progress: progress, reason: nil, recordedItemCount: recorded),
                                                      of: subject, in: space, keyUpdatedAt: keyUpdatedAt, for: person.id)
                    }
                )
            }
        }
        // The watcher: a cancel asked for in Jobs, or by the key's removal, stops the send, which keeps how far it got.
        let watcher = Task {
            while !Task.isCancelled {
                if await job.cancelRequested {
                    sending.cancel()
                    return
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        // A server that stops stops the send too, which keeps how far it got.
        let outcome = await withTaskCancellationHandler {
            await sending.result
        } onCancel: {
            sending.cancel()
        }
        watcher.cancel()
        said.finish()
        await reporter.value
        let cancelledInJobs = await job.cancelRequested
        // A key taken away while the send ran, by its user or with their research, cancelled it: nothing more is recorded
        // (the store keeps no stopped send for a user who keeps no key), and it ends cancelled, in the key's sentence.
        let keyGone = await keyTakenAway(of: person, services: services)
        switch outcome {
        case .success(let result):
            try? await Blocking.run { try store.removeZoteroSend(of: subject, in: space, to: account.userID, for: person.id) }
            if let collection = work.collection, !keyGone {
                // The app's only memory that the send happened: its history row. A finish records what the stopped send's
                // rows did not count.
                await recordKept(StoppedZoteroSend.historyCount(finishing: earlier, addedItems: result.addedItems), of: collection,
                                 for: access, services: services, logger: logger)
            }
            let sent = ZoteroSent(result)
            await sends.keep(.sent(sent), for: job.id, subject: subject)
            return resultLine(sent, collection: work.collection != nil)
        case .failure where keyGone:
            throw JobCancelled()
        case .failure(let stopped as ZoteroSendStopped):
            // Part of the send is in Zotero. The history records the documents that reached it, the record keeps how far
            // the send got, with its sentence, and the row offers to finish it.
            let failure = cancelledInJobs ? cancelled : failure(stopped.cause)
            let reason = cancelledInJobs || stopped.cause is CancellationError ? nil : failure.detail
            let record: StoppedZoteroSend
            if let collection = work.collection {
                let (count, kept) = StoppedZoteroSend.afterStop(stopped, reason: reason, earlier: earlier)
                if count > 0 { await recordKept(count, of: collection, for: access, services: services, logger: logger) }
                record = kept
            } else {
                record = StoppedZoteroSend(progress: stopped.progress, reason: reason, recordedItemCount: 0)
            }
            _ = try? await Blocking.run { try store.keepZoteroSend(record, of: subject, in: space, keyUpdatedAt: keyUpdatedAt, for: person.id) }
            if cancelledInJobs { throw JobCancelled() }
            throw await failed(failure)
        case .failure(let error):
            if cancelledInJobs { throw JobCancelled() }
            throw await failed(failure(error))
        }
    }

    /// Stops each send from the team `space` that waits or runs, as `by` asked, once the team is deleted (PLAN's S38c).
    static func stopSends(from space: String, by: String?, in queue: any JobQueue) async {
        for job in await queue.jobs() where job.kind == .zoteroSend && !job.state.isFinished && self.space(ofJob: job.subject) == space {
            _ = try? await queue.cancel(job.id, by: by)
        }
    }

    /// Stops each send of `person`'s from the team `space` that waits or runs, as `by` asked, once they are no longer in the
    /// team (PLAN's S39c): it takes the team's records to their own library, and the store keeps nothing of it after.
    static func stopSends(of person: PersonID, from space: String, by: String?, in queue: any JobQueue) async {
        for job in await queue.jobs() where job.kind == .zoteroSend && !job.state.isFinished && job.requestedBy == person.id
            && self.space(ofJob: job.subject) == space {
            _ = try? await queue.cancel(job.id, by: by)
        }
    }

    /// Whether a send from the team `space` waits or runs, which its deletion waits for (PLAN's S38c).
    static func sending(from space: String, in queue: any JobQueue) async -> Bool {
        await queue.jobs().contains { $0.kind == .zoteroSend && !$0.state.isFinished && self.space(ofJob: $0.subject) == space }
    }

    /// Keeps a collection's send in its history, `zotero-api` with `count` documents, as the app's sheet records it; a
    /// row that cannot be written is said in the log, as the send is in Zotero.
    private static func recordKept(_ count: Int, of collection: CollectionExport, for access: SpaceAccess, services: UserDataServices,
                                   logger: Logger) async {
        do {
            try await CollectionExportRoutes.record(format: "zotero-api", documents: count, of: collection, for: access,
                                                    in: services.store, at: services.now())
        } catch {
            logger.error("A collection's send to Zotero could not be kept in the history: \(error)")
        }
    }

    /// The line a send's job ends with, the app's sentence of what it added (`zoteroResultMessage`): a collection's with
    /// what failed and, for a finish, the documents it left in the library, and a document's, or, for a finish that added
    /// its notes alone, `StoppedZoteroSend.notesOnlyMessage`'s.
    static func resultLine(_ sent: ZoteroSent, collection: Bool) -> String {
        if collection {
            var line = CountCopy.phrase(sent.addedNotes, one: appWords("export.zotero.result.one", "Added %2$@ and %1$@ note to Zotero."),
                                        many: appWords("export.zotero.result.many", "Added %2$@ and %1$@ notes to Zotero."),
                                        then: [CountCopy.documents(sent.addedItems, locale: SearchItem.locale)], locale: SearchItem.locale)
            if sent.failedItems > 0 { line += " \(sent.failedItems) failed." }
            if sent.itemsLeftInLibrary > 0 {
                line += " " + CountCopy.phrase(
                    sent.itemsLeftInLibrary,
                    one: "%@ document removed from this collection since the send stopped stays in your Zotero library.",
                    many: "%@ documents removed from this collection since the send stopped stay in your Zotero library.",
                    locale: SearchItem.locale)
            }
            return line
        }
        if sent.addedItems == 0, sent.failedItems == 0, sent.addedNotes > 0 {
            return CountCopy.phrase(sent.addedNotes, one: "Added %@ note to Zotero.", many: "Added %@ notes to Zotero.",
                                    locale: SearchItem.locale)
        }
        return CountCopy.phrase(sent.addedNotes, one: appWords("document.share.zotero.result.one", "Added %2$@ and %1$@ note to Zotero."),
                                many: appWords("document.share.zotero.result.many", "Added %2$@ and %1$@ notes to Zotero."),
                                then: [CountCopy.documents(sent.addedItems, locale: SearchItem.locale)], locale: SearchItem.locale)
    }

    /// Why a send ended, in the server's words: a Zotero error's, as `problem(_:)` gives them, a problem's own, and for
    /// any other error, which may carry the key in an address, the network's sentence and nothing of the error.
    static func failure(_ error: any Error) -> ZoteroFailure {
        switch error {
        case let error as ZoteroAPIError: ZoteroFailure(problem(error))
        case let stopped as ZoteroSendStopped: failure(stopped.cause)
        case let problem as APIProblem: ZoteroFailure(problem)
        default: ZoteroFailure(problem(.network("")))
        }
    }

    // MARK: The key, the items and Zotero's errors

    /// The person's own Zotero key, the only one a send takes, from whichever space they send; `ZoteroAPIError.missingCredentials`,
    /// in the web's words, for none. Refused first under `FRUS_OFFLINE`.
    static func zoteroKey(of person: PersonID, services: UserDataServices) async throws -> String {
        if services.outside.offline { throw OutsideServices.offlineProblem("Zotero") }
        guard let key = try await OutsideServices.storedKey(
            .zotero, of: .user(person.id), in: services.secrets,
            unreadable: "Your stored Zotero key cannot be opened with this server’s key file. Add it again in \(OutsideServices.keysPlace).")
        else { throw problem(.missingCredentials) }
        return key
    }

    /// `ZoteroJSONExporter.fetchTagsAndNotes`: the names of the tags the document carries and of its notes' tags,
    /// each once, sorted; and its notes' bodies that are not empty.
    static func tagsAndNotes(of document: DocumentKey, for space: SpaceID,
                             in store: any UserDataStore) async throws -> (tags: [String], notes: [String]) {
        let (notes, assigned, tags) = try await Blocking.run {
            (try store.notes(of: document, for: space.id), try store.tags(of: document, for: space.id), try store.tags(of: space.id))
        }
        let names = Dictionary(tags.map { (UserSearchText.uuidString($0.id), $0.name) }, uniquingKeysWith: { first, _ in first })
        var tagNames = Set(assigned.map(\.name))
        for note in notes {
            for id in note.userTagIds { if let name = names[UserSearchText.uuidString(id)] { tagNames.insert(name) } }
        }
        return (tagNames.sorted(), notes.map(\.bodyText).filter { !$0.isEmpty })
    }

    /// A Zotero error, in the kit's sentence, which names the web's place for keys where the app's names its own;
    /// never the error's cause.
    static func problem(_ error: ZoteroAPIError) -> APIProblem {
        let detail = OutsideServices.webPlace(error.errorDescription ?? "")
        switch error {
        case .missingCredentials: return APIProblem(.conflict, code: "ZOTERO_KEY_REQUIRED", detail: detail)
        case .invalidKey: return APIProblem(.conflict, code: "ZOTERO_KEY_REJECTED", detail: detail)
        case .insufficientPermissions: return APIProblem(.conflict, code: "ZOTERO_KEY_CANNOT_WRITE", detail: detail)
        case .rateLimited: return APIProblem(.serviceUnavailable, code: "ZOTERO_RATE_LIMITED", detail: detail)
        // A 503 with a `Retry-After`, Zotero's maintenance (#2044), which the kit retries as a 429.
        case .unavailable: return APIProblem(.serviceUnavailable, code: "ZOTERO_UNAVAILABLE", detail: detail)
        case .network: return APIProblem(.badGateway, code: "ZOTERO_UNREACHABLE", detail: detail)
        case .http, .decoding: return APIProblem(.badGateway, code: "ZOTERO_UNEXPECTED_ANSWER", detail: detail)
        }
    }
}
