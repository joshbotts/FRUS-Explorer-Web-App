// The user half of a search (PLAN's S17d): the notes and summaries its words match, and the tags its
// filter, its rows and its counts read, are those of the space the request acts in, from the user
// store's search database, which the served index attaches (FRUSCoreKit's
// `SearchUserSource.attachedStore(userId:)`, upstream #1806): the team's that `X-FRUS-Space` names,
// which only its members may name (PLAN's S38c, `SpaceHeaderGuard`), or else the person's own. A request
// that acts for no one searches the corpus alone. And what an address says of a search made ready to run
// over the served index, for every route that reads one: its person found as the index numbers people now
// (`SearchPerson`), and the documents of the corpus it runs inside. And GET /api/v1/me/search/tags, and a
// team's: the space's tags, each counted over a search's results, as the Mac's My Tags toggles count them.

import FRUSCoreKit
import FRUSLightCore
import FTS5Store
import Foundation
import Hummingbird

/// The space a search reads beside the corpus, and how far its store had moved when it was asked.
struct SearchUser: Sendable, Equatable {
    let space: SpaceID
    /// The store's `searchMark()` as the search began.
    let mark: Int

    /// What begins the key each answer of the search is kept by: the mark and the space's id, ended by a
    /// line break, which no id holds, so the rest of the key cannot run into it.
    var key: String { "\(mark) \(space.id)\n" }
}

/// Whose notes, summaries and tags a search reads beside the corpus: the space a request under
/// /api/v1/me or /api/v1/spaces/{spaceId} would act in, on the same terms. The server keeps user data,
/// and the request is sent to the address `FRUS_PUBLIC_URL` names, as a read under /me must be, since a
/// page under another name pointed at this server could otherwise read a user's writing through their
/// searches. A request that names a team in `X-FRUS-Space` reads the team's, once the guard before the
/// routes has found its person a member (`SpaceHeaderGuard`); one that names none, the person's own.
/// Behind a proxy that signs people in, a request that names no one, as a script may send, searches as
/// no one. A search that acts for no one is the corpus's alone, as before S17d: its user half is the
/// index's own, which an import leaves empty (`IndexImporter.checkWriting`, and S16e's strip).
struct SearchUsers: Sendable {
    /// Nil for a server built with no user store, as some tests build it.
    let services: UserDataServices?

    /// The space `request` searches in, or nil for no one, once each tag `parameters` filter by is
    /// found among the space's own tags: one it has not, or any for no one, is refused as
    /// `TAG_NOT_FOUND`, so one space's search can never name another's tag.
    func user(searching parameters: SearchParameters, for request: Request, context: APIRequestContext) async throws -> SearchUser? {
        guard let services, let access = try await access(for: request, context: context) else {
            if let tag = parameters.userTagIds.first {
                throw APIProblem(.notFound, code: "TAG_NOT_FOUND",
                                 detail: "No tag with the id \(tag) is yours to search by: this request acts for no one, and a search filters by the tags of the space a request acts in.")
            }
            return nil
        }
        return try await Self.user(access.space, searching: parameters, in: services.store)
    }

    /// `space` as a search's, its tags checked against `parameters` and its store's mark taken.
    static func user(_ space: SpaceID, searching parameters: SearchParameters, in store: any UserDataStore) async throws -> SearchUser {
        let asked = parameters.userTagIds
        let (mark, held) = try await Blocking.run {
            (try store.searchMark(), asked.isEmpty ? [] : try store.tags(of: space.id).map(\.id))
        }
        let known = Set(held.map(caseFolded))
        if let missing = asked.first(where: { !known.contains(caseFolded($0)) }) {
            throw APIProblem(.notFound, code: "TAG_NOT_FOUND", detail: "You have no tag with the id \(missing).")
        }
        return SearchUser(space: space, mark: mark)
    }

    /// Where a row's line reads its reader's summaries for `request`: the rows of the space it searches in,
    /// on the same terms, in the store `served` attaches; or the index's own, which an import leaves empty,
    /// for a request that acts for no one. Related Documents' rows (FRUS-Explorer#1907) and Chronology's
    /// (#1927) read them so, as the app's read its reader's from its own index.
    func summarySource(for request: Request, context: APIRequestContext, served: ServedIndex) async throws -> SearchUserSource {
        guard let access = try await access(for: request, context: context) else { return .index }
        return Self.summarySource(of: access.space, served: served)
    }

    /// `space`'s summaries: their rows of the store `served` attaches, or the index's own where it attaches
    /// none, of which the kit would refuse an attached store.
    static func summarySource(of space: SpaceID, served: ServedIndex) -> SearchUserSource {
        served.attachesUserStore ? .attachedStore(userId: space.id) : .index
    }

    /// The person `request` acts for and the space they act in, or nil for no one: the team `X-FRUS-Space`
    /// named, which the guard before the routes has checked, or else the person's own (PLAN's S38c).
    func access(for request: Request, context: APIRequestContext) async throws -> SpaceAccess? {
        if let access = context.access { return access }
        guard let services, let person = try await requestUser(request, context: context, services: services) else { return nil }
        return SpaceAccess(own: person)
    }

    /// The person `request` acts for under /me's guard's first two steps, or nil: none while the server
    /// keeps no user data, for a request sent to another address, or for one that, behind a proxy, names
    /// no one signed in.
    func requestUser(_ request: Request, context: APIRequestContext, services: UserDataServices) async throws -> RequestUser? {
        if let person = context.access?.person { return person }
        guard services.enabled, let host = request.head.authority, services.address.allows(host: host) else { return nil }
        do {
            return try await services.resolver.user(for: request, context: context)
        } catch let problem as APIProblem where problem.code == "NOT_SIGNED_IN" {
            return nil
        }
    }

    /// `parameters`, a search's as an address says it, as the search runs over `served`: for its person as the index
    /// numbers people now, since the address, kept as a bookmark or sent to a colleague, has the number they had then
    /// (`SearchPerson.find(_:among:)`); and inside the working corpus `corpusId` (PLAN's S17e), one of the space's: the
    /// corpus's documents the served index holds, as the kit's resolver finds them by volume
    /// (`WorkingCorpusResolver.resolve(documentKeys:)`), as the search's only document gate
    /// (`SearchParameters.runningInside(workingCorpus:)`), as the Mac runs a search inside the corpus
    /// its window has applied. A corpus none of whose documents the index holds gates the search to
    /// nothing, the kit's empty gate. No corpus gates nothing; one that is not the
    /// space's, or any for no one, is refused as `CORPUS_NOT_FOUND`. With no index served the corpus is
    /// only found, and the person not looked for, for a request that reads none, such as the Query Inspector's compile.
    func inside(_ corpusId: String?, _ parameters: SearchParameters, for user: SearchUser?,
                served: ServedIndex?) async throws -> SearchParameters {
        guard let corpusId else { return try await Self.found(parameters, served: served) }
        guard let services, let user else {
            throw APIProblem(.notFound, code: "CORPUS_NOT_FOUND",
                             detail: "No working corpus with the id \(corpusId) is yours to search inside: this request acts for no one, and a search runs inside the corpora of the space a request acts in.")
        }
        return try await Self.inside(corpusId, parameters, for: user.space, in: services.store, served: served)
    }

    /// The name of the working corpus a search ran inside, one ``inside(_:_:for:served:)`` has found, which the line
    /// under a search that found nothing names (`ZeroResultScope`); nil for a search inside none.
    func corpusName(_ corpusId: String?, for user: SearchUser?) async throws -> String? {
        guard let corpusId, let services, let user else { return nil }
        return try await WorkingCorpusRoutes.corpus(corpusId, of: user.space, in: services.store).name
    }

    /// `parameters` as the search runs over `served`, inside the working corpus `corpusId` of `space`, as
    /// ``inside(_:_:for:served:)``.
    static func inside(_ corpusId: String?, _ parameters: SearchParameters, for space: SpaceID, in store: any UserDataStore,
                       served: ServedIndex?) async throws -> SearchParameters {
        try await gated(by: corpusId, try await found(parameters, served: served), for: space, in: store, served: served)
    }

    /// `parameters` with their person found in `served`, or as they are with none served.
    private static func found(_ parameters: SearchParameters, served: ServedIndex?) async throws -> SearchParameters {
        guard let served else { return parameters }
        return try await SearchPerson.find(parameters, among: served.persons).parameters
    }

    /// `parameters` with the documents of the working corpus `corpusId` of `space` as their gate, and their person as they
    /// are: what a search saved inside a corpus keeps.
    static func gated(by corpusId: String?, _ parameters: SearchParameters, for space: SpaceID, in store: any UserDataStore,
                      served: ServedIndex?) async throws -> SearchParameters {
        guard let corpusId else { return parameters }
        let corpus = try await WorkingCorpusRoutes.corpus(corpusId, of: space, in: store)
        guard let served else { return parameters }
        let resolution = WorkingCorpusResolver(indexedVolumeIds: served.indexedVolumeIds).resolve(documentKeys: corpus.documentKeys)
        return parameters.runningInside(workingCorpus: resolution.indexedKeys)
    }

    /// A tag's id with its ASCII letters in upper case: the kit matches a tag's id as SQLite's
    /// `COLLATE NOCASE` does, so a filter by an id in any case finds the space's tag.
    static func caseFolded(_ id: String) -> String {
        String(decoding: id.utf8.map { (0x61...0x7A).contains($0) ? $0 - 0x20 : $0 }, as: UTF8.self)
    }
}

/// `GET /api/v1/me/search/tags`: the user's tags, in the order `GET /me/tags` lists them, each with how
/// many documents of a search's results carry it, as the Mac's My Tags toggles count them, over the
/// search that ran, its tag filter included (`SearchService.userTagCounts(parameters:tagIds:documentKeys:)`,
/// the keyword route); with `mode=meaning`, over the rows a search by meaning listed, the run the served
/// index keeps, as the Mac counts them over a Meaning list's keys (`UserTagCountScope.resultKeys`, PLAN's
/// S27d); and with `within`, over the rows of a layer of Search Within These Results, inside the list it names (PLAN's
/// S27e). A tag none of them carries counts 0, which is an answer worth showing, as the Mac's says.
public struct SearchTagCounts: Codable, Equatable, Sendable {
    public struct Tag: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        public var count: Int
    }

    public var items: [Tag]
    public var coverage: Coverage
}

extension SearchTagCounts: ResponseEncodable {}

enum SearchTagRoutes {
    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, provider: ServedIndexProvider,
                    resources: ServerResources, meaning: MeaningSearchRoutes.MeaningEngine) {
        // A search's fields, and its page and order, which change nothing it counts, so a search's
        // address can be read as it stands, as /search/inspect reads it; and the engine it ran through.
        me.get("/search/tags") { request, context -> SearchTagCounts in
            let form = try FormQuery(request.uri.query)
            let request = try SearchRequest(form: form, alsoTaking: ["mode", "within"])
            let byMeaning = try HistoryRoutes.isMeaning(try form.single("mode"))
            let within = try form.single("within").map { try HeldListRequest($0) }
            let access = try context.requireAccess()
            let search = try await SearchUsers.user(access.space, searching: request.parameters, in: services.store)
            let store = services.store
            let tags = try await Blocking.run { try store.tags(of: access.space.id) }
            let served = try await provider.served()
            let counts: [String: Int]
            do {
                if let within {
                    // A layer's rows, as the Mac counts a held list's layer: words found over the match gated to the list,
                    // which is their rows, and a ranking over its rows' keys.
                    let run = try await context.whileClientConnected {
                        try await SearchWithinRoutes.run(request, within: within, searcher: .of(access.space, in: store),
                                                         provider: provider, resources: resources, engine: meaning)
                    }
                    counts = try await served.search(for: search).service.userTagCounts(
                        parameters: run.gated, tagIds: tags.map(\.id),
                        documentKeys: run.rows.map { (volumeId: $0.volumeId, documentId: $0.documentId) })
                } else if byMeaning {
                    let run = try await context.whileClientConnected {
                        try await MeaningSearchRoutes.run(request, for: access.space, in: store, provider: provider, resources: resources,
                                                          engine: meaning)
                    }
                    counts = try await served.search(for: search).service.userTagCounts(
                        parameters: run.parameters, tagIds: tags.map(\.id),
                        documentKeys: run.outcome.results.map { (volumeId: $0.volumeId, documentId: $0.documentId) })
                } else {
                    let parameters = try await SearchUsers.inside(request.workingCorpusId, request.parameters, for: access.space, in: store,
                                                                 served: served)
                    counts = try await served.search(for: search).service.userTagCounts(parameters: parameters, tagIds: tags.map(\.id))
                }
            } catch let error as FTS5Error {
                throw SearchRoutes.refusal(error, for: request.parameters)
            }
            return SearchTagCounts(items: tags.map { .init(id: $0.id, name: $0.name, count: counts[$0.id] ?? 0) },
                                   coverage: Coverage(index: served.corpus, resources: resources))
        }
    }
}
