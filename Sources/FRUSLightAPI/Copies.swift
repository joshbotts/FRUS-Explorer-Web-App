// Copies and the inbox (PLAN's S39b): *Copy to…*, which puts a record in another of a person's spaces, and *Send a Copy
// to…*, which puts one in a teammate's inbox, where it waits until they keep it, as a record of their own, or dismiss it.
// What goes with a record, and what a copy becomes where it goes, are CopyPlan.swift's. Both are routes of the space the
// record is in, whose guard finds the person's role there as for any other, and a viewer's, since they take from a team
// only what a viewer reads. Where the copy goes is in the body, which no guard reads: the store finds the person's role
// there, and again in the space the record is in, inside the transaction that writes the copy (`CopyStore`). The inbox is
// the person's own, whichever space they read in, and holds a row for each thing that waits, of which a copy is the one
// kind so far.
//   POST   {root}/copies                    {"kind", "id", "space", "notes"?}: a copy in another space, `me` or a team's id
//   POST   {root}/sent-copies               {"kind", "id", "person", "notes"?}: a copy in a teammate's inbox
//   GET    /api/v1/me/teammates             whom the person may send one to: everyone in a team with them
//   GET    /api/v1/me/inbox                 what waits for the person, the newest first
//   POST   /api/v1/me/inbox/{itemId}/keep   makes a copy that waits a record of their own
//   DELETE /api/v1/me/inbox/{itemId}        takes one away, kept nowhere

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

/// The records of one kind that go with a copy.
public struct CopyCount: Codable, Equatable, Sendable {
    public enum What: String, Codable, Sendable { case document, note, highlight, summary, savedSearch, prompt }

    public var what: What
    public var count: Int
    /// How many of them the space had already, which the copy uses as they are.
    public var found: Int
}

/// `POST {root}/copies` and `POST /api/v1/me/inbox/{itemId}/keep`: the copy made, and what became of everything its
/// original held or named.
public struct CopyOutcome: Codable, Equatable, Sendable, ResponseEncodable {
    public var kind: RecordKind
    /// The new record's id; for a copied tag whose name the space had, that tag's.
    public var id: String
    /// Its name, for a kind with one.
    public var name: String?
    /// The document it's on, for a note, a highlight or a summary.
    public var volumeId: String?
    public var documentId: String?
    /// Whether it's a tag the space had already, which the original's documents were added to.
    public var joined = false
    /// What went with it.
    public var with: [CopyCount] = []
    /// The space's own tags that it took by name, and those made there for it.
    public var tagsFound: [String] = []
    public var tagsMade: [String] = []
    /// The original's projects that the space has none of by name, so that the copy is filed under none of them.
    public var projectsLeft: [String] = []
    /// How many of the notes it prints, or is linked to, stayed where they are.
    public var notesLeft = 0
}

/// What the inbox shows of a copy, kept beside it when it's sent, so that the list opens none of them.
public struct CopySummary: Codable, Equatable, Sendable {
    public var kind: RecordKind
    /// The record's name, for a kind with one.
    public var name: String?
    /// How a note, a highlight or a summary begins, with an ellipsis where it goes on, and the document it's on.
    public var opening: String?
    public var volumeId: String?
    public var documentId: String?
    /// How many documents a tag is on, or a collection, a working corpus or a visit holds, and volumes a scope does. Nil for
    /// a smart collection, whose documents are its search's results where it is.
    public var documents: Int?
    public var volumes: Int?
    /// What comes with it.
    public var with: [CopyCount]
    /// The names of the tags it carries.
    public var tags: [String]

    /// How much of a record's words the list shows.
    static let openingLength = 240

    init(_ pack: RecordPack) {
        let envelope = pack.envelope
        kind = pack.kind
        name = pack.name
        opening = pack.words.map { $0.text.count > Self.openingLength ? "\($0.text.prefix(Self.openingLength))…" : $0.text }
        volumeId = pack.words?.document.volumeId
        documentId = pack.words?.document.documentId
        switch pack.kind {
        case .tag: documents = Set(envelope.tagAssignments.map { [$0.volumeId, $0.documentId] }).count
        case .collection:
            documents = envelope.collections.first.flatMap { collection in
                collection.savedSearchId == nil ? collection.entries.filter { $0.entryKind == .document }.count : nil
            }
        case .workingCorpus: documents = envelope.workingCorpora.first?.documentKeys.count
        case .visitPlan: documents = envelope.archiveVisits.first?.documents.count
        case .volumeScope: volumes = envelope.customVolumeScopes.first?.volumeIds.count
        default: break
        }
        let counts: [(what: CopyCount.What, count: Int)] = [
            (.note, envelope.notes.count), (.highlight, envelope.highlights.count),
            (.summary, envelope.summaries.filter { $0.isHeadnoteDraft != true }.count),
            (.savedSearch, envelope.savedSearches.count), (.prompt, envelope.prompts.count),
        ]
        with = counts.filter { $0.count > 0 && $0.what.rawValue != pack.kind.rawValue }.map { CopyCount(what: $0.what, count: $0.count, found: 0) }
        tags = pack.kind == .tag ? [] : envelope.tags.map(\.name)
    }
}

/// `POST {root}/sent-copies`: what was sent, and how many of the notes it prints, or is linked to, stayed.
public struct CopySent: Codable, Equatable, Sendable, ResponseEncodable {
    public var record: CopySummary
    public var notesLeft: Int
}

/// `GET /api/v1/me/teammates`: everyone in a team with the person, but themself, by name.
public struct Teammates: Codable, Equatable, Sendable, ResponseEncodable {
    public var people: [RecordAuthor]
}

/// `GET /api/v1/me/inbox`: what waits for the person, the newest first.
public struct Inbox: Codable, Equatable, Sendable, ResponseEncodable {
    public struct Item: Codable, Equatable, Sendable {
        public var id: String
        /// `copy`, a copy that a teammate sent.
        public var kind: InboxItem.Kind
        /// Who sent it, by the name they show now; absent for someone the server no longer knows.
        public var from: RecordAuthor?
        /// The team it was taken from, for someone in that team.
        public var team: String?
        /// As the store keeps dates.
        public var sentAt: String?
        /// The copy, for one; absent for one whose summary can't be read, which can still be dismissed.
        public var copy: CopySummary?
        /// What the document it's on is called, and its volume.
        public var documentTitle: String?
        public var volumeTitle: String?
    }

    public var items: [Item]
}

enum CopyRoutes {
    /// The largest a copy may be as the inbox keeps it.
    static let payloadLimit = 16 * 1_024 * 1_024
    /// What a request calls the person's own space, which has no address but /api/v1/me.
    static let ownSpace = "me"

    /// A record to copy, and the space, `me` or a team's id, or the person it goes to.
    private struct Asked: Decodable {
        let kind: String
        let id: String
        let space: String?
        let person: String?
        let notes: Bool?

        /// The record, of a kind that can be copied, and whether a collection's notes go with it.
        func record() throws -> (kind: RecordKind, id: UUID, withNotes: Bool) {
            guard let kind = RecordPack.kinds.first(where: { $0.rawValue == kind }) else {
                throw invalid("kind", "one of \(RecordPack.kinds.map(\.rawValue).joined(separator: ", ")).")
            }
            guard let id = UUID(uuidString: id) else { throw invalid("id", "a record's id is a UUID.") }
            guard notes == nil || kind == .collection else { throw invalid("notes", "only a collection has notes to ask about.") }
            return (kind, id, notes == true)
        }
    }

    /// Under a space's root.
    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices) {
        let (store, now, auth) = (services.store, services.now, services.auth)
        me.post("copies") { request, context -> EditedResponse<CopyOutcome> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let asked = try await JSONBody.decode(Asked.self, from: request, fields: ["kind", "id", "space", "notes"])
            let record = try asked.record()
            guard let space = asked.space else { throw invalid("space", "required.") }
            // A name of no team's form is no team's, and might be a person's.
            guard space == ownSpace || SpaceIDs.isSpace(space) else { throw problem(.notInSpace(space)) }
            let (person, source, time) = (access.person.id, access.space.id, UserStoreDate.rounded(now()))
            let target = space == ownSpace ? person : space
            guard target != source else {
                throw APIProblem(.badRequest, code: "SAME_SPACE", detail: "The \(record.kind.noun) is in that space already.")
            }
            let copy = try await answer {
                try store.copyRecord(from: source, to: target, by: person, at: time) { from, to in
                    try CopyPlan.writes(RecordPack(record.kind, record.id, withNotes: record.withNotes, from: from, at: time),
                                        into: to, at: time)
                }
            }
            return made(copy, under: space == ownSpace ? "/api/v1/me" : "/api/v1/spaces/\(space)", context)
        }
        me.post("sent-copies") { request, context -> EditedResponse<CopySent> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let asked = try await JSONBody.decode(Asked.self, from: request, fields: ["kind", "id", "person", "notes"])
            let record = try asked.record()
            guard let recipient = asked.person else { throw invalid("person", "required.") }
            let (person, source, time) = (access.person.id, access.space.id, UserStoreDate.rounded(now()))
            let sent = try await answer {
                try store.sendCopy(from: source, to: recipient, by: person, signingInBy: auth, at: time) { from in
                    let pack = try RecordPack(record.kind, record.id, withNotes: record.withNotes, from: from, at: time)
                    let summary = CopySummary(pack)
                    return (try pack.sent(summary), CopySent(record: summary, notesLeft: pack.notesLeft))
                }
            }
            return EditedResponse(status: .created, response: sent)
        }
    }

    /// Under /api/v1/me alone, whichever space the person reads in.
    static func addInbox(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources,
                         provider: ServedIndexProvider) {
        let (store, now, auth) = (services.store, services.now, services.auth)
        me.get("teammates") { request, context -> Teammates in
            try FormQuery(request.uri.query).refuseUnknown([])
            let person = try context.requireUser().id
            return Teammates(people: try await Blocking.run { try store.teammates(of: person, signingInBy: auth) })
        }
        me.get("inbox") { request, context -> Inbox in
            try FormQuery(request.uri.query).refuseUnknown([])
            let person = try context.requireUser().id
            var items = try await Blocking.run { try store.inbox(of: person) }.map { item in
                Inbox.Item(id: item.id, kind: item.kind, from: item.sender, team: item.team, sentAt: item.sentAt.map(UserStoreDate.text),
                           copy: try? JSONDecoder().decode(CopySummary.self, from: Data(item.about.utf8)))
            }
            let documents = items.compactMap { item in item.copy.flatMap { copy in copy.volumeId.flatMap { volume in copy.documentId.map { (volume, $0) } } } }
            let facts = await ResearchRoutes.titleFacts(documents.map { (volumeId: $0.0, documentId: $0.1) }, provider: provider)
            for index in items.indices {
                guard let volume = items[index].copy?.volumeId, let document = items[index].copy?.documentId else { continue }
                items[index].documentTitle = DocumentDisplayTitle.text(facts["\(volume)/\(document)"], documentId: document)
                items[index].volumeTitle = resources.volume(volume)?.displayTitle ?? volume
            }
            return Inbox(items: items)
        }
        me.post("inbox/:itemId/keep") { request, context -> EditedResponse<CopyOutcome> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let person = try context.requireUser().id
            let (id, time) = (try context.parameters.require("itemId"), UserStoreDate.rounded(now()))
            let copy = try await answer {
                try store.keepCopy(id, for: person, at: time) { copy, to in try CopyPlan.writes(RecordPack(copy), into: to, at: time) }
            }
            return made(copy, under: "/api/v1/me", context)
        }
        me.delete("inbox/:itemId") { request, context -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let person = try context.requireUser().id
            let id = try context.parameters.require("itemId")
            guard try await Blocking.run({ try store.dismissInboxItem(id, for: person) }) else { throw problem(.notWaiting(id)) }
            return Response(status: .noContent)
        }
    }

    /// A copy made, with its address under `root`, its space's.
    private static func made(_ copy: CopyOutcome, under root: String, _ context: APIRequestContext) -> EditedResponse<CopyOutcome> {
        let place = switch copy.kind {
        case .note: "notes"
        case .highlight: "highlights"
        case .tag: "tags"
        case .collection: "collections"
        case .collectionTemplate: "collection-templates"
        case .project: "projects"
        case .savedSearch: "saved-searches"
        case .workingCorpus: "working-corpora"
        case .volumeScope: "volume-scopes"
        case .visitPlan: "visits"
        case .summary: "summaries"
        case .documentTags, .review: "research"
        }
        return EditedResponse(status: .created, headers: [.location: context.basePath.prefixing("\(root)/\(place)/\(copy.id)")], response: copy)
    }

    /// What `work` gives, off the request's thread, and a refusal of the store's as the answer to it.
    private static func answer<Answer: Sendable>(_ work: @escaping @Sendable () throws -> Answer) async throws -> Answer {
        do {
            return try await Blocking.run(work)
        } catch let error as CopyStoreError {
            throw problem(error)
        }
    }

    private static func invalid(_ field: String, _ detail: String) -> APIProblem {
        APIProblem(.badRequest, code: "INVALID_FIELD", detail: "\(field): \(detail)")
    }

    /// The other space's refusals have codes of their own, since a page takes `SPACE_NOT_FOUND` and `ROLE_REQUIRED` as said
    /// of the space it stands in.
    private static func problem(_ error: CopyStoreError) -> APIProblem {
        switch error {
        case .cannotRead(let space): SpaceGuard.notFound(space)
        case .notInSpace(let space):
            APIProblem(.notFound, code: "OTHER_SPACE_NOT_FOUND", detail: "You are a member of no space with the id \(space), so nothing was copied to it.")
        case .cannotAdd(_, let name):
            APIProblem(.forbidden, code: "OTHER_ROLE_REQUIRED", detail: "You are a viewer in \(name), and only its editors and managers add to it.")
        case .notATeammate(let person):
            APIProblem(.notFound, code: "NOT_A_TEAMMATE", detail: "\(person) is in no team with you, so nothing was sent.")
        case .inboxFull(let person, let limit):
            APIProblem(.conflict, code: "INBOX_FULL",
                       detail: "The inbox of \(person) holds as many copies as it takes, \(limit), so this one was not sent.")
        case .notWaiting(let id):
            APIProblem(.notFound, code: "INBOX_ITEM_NOT_FOUND", detail: "Nothing waits in your inbox under the id \(id).")
        }
    }
}

extension RecordPack {
    /// The pack as the inbox keeps it, its records as an export writes them, with what the list shows of it.
    func sent(_ summary: CopySummary) throws -> SentCopy {
        let encoder = ResearchDataEnvelope.makeEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(envelope)
        guard payload.count <= CopyRoutes.payloadLimit else {
            throw APIProblem(.contentTooLarge, code: "COPY_TOO_LARGE",
                             detail: "A copy sent to someone may be at most \(CopyRoutes.payloadLimit / (1_024 * 1_024)) MiB, and this \(kind.noun) is larger.")
        }
        return SentCopy(recordKind: kind, recordID: id.uuidString, about: String(decoding: try encoder.encode(summary), as: UTF8.self),
                        payload: String(decoding: payload, as: UTF8.self))
    }
}
