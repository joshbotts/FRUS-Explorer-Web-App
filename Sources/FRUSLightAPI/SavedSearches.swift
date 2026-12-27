// /api/v1/me/saved-searches (PLAN's S17e): the space's saved searches, each keeping its search's
// `SearchParameters` whole, as the Mac's `SavedSearch` archives them in `parametersData`, beside the
// columns its `init(name:parameters:)` writes from them (`MacImport.savedSearch`, which ImportParityTests
// holds to the app's source), and read back as `SavedSearch.searchParameters` reads them
// (`ResearchExport.savedSearch`). Listed newest first, as the Saved Searches sheet lists them; renamed
// and deleted as the sheet does; recalled, which stamps the watermark from the saved search's own
// count, as `SavedSearchFreshnessEvaluator.recordRun(of:service:people:indexedVolumeCount:context:device:)` does;
// and each evaluated for "+N since last run" by the kit's rules (`SavedSearchFreshness`), writing the
// backfill an evaluation may give, as `newResultCount(for:service:people:context:device:)` writes it. A search
// for a person is recalled and counted for that person, found as the index numbers people now (`SearchPerson`).

import FRUSCoreKit
import FRUSLightCore
import FTS5Store
import Foundation
import Hummingbird

/// One of the user's saved searches.
public struct SavedSearch: Codable, Equatable, Sendable, ResponseEncodable {
    public var id: String
    /// As it was saved or renamed: the sheet saves a name trimmed and never empty, and its Rename takes
    /// the text as given.
    public var name: String
    /// The search box's words, which the sheet shows under the name (`SavedSearch.queryText`).
    public var queryText: String
    /// The search a recall runs, as the query fields `GET /api/v1/search` reads them: the saved
    /// parameters with none of their own document gates (`SearchParameters.runningInside(workingCorpus:)`),
    /// as the Mac's window recalls one inside the corpus it has applied and under no other gate. A
    /// browser that has a corpus applied adds its `workingCorpusId`. Its person is the one it was saved
    /// for, by the number the index gives them now (`SearchPerson.recalling(_:among:)`).
    public var search: [String: [String]]
    /// What the saved search sets that the API does not take, so that a recall here runs without it,
    /// by the parameters' names: `booleanMode`, `personRef`, `projectId` and `subjectRef`, which a
    /// Mac's saved search can carry; `personRef` only where it doesn't stand for one person here, since
    /// where it does the recall is for them. Its count, and so its badge, is of the whole search.
    public var notRecalled: [String]
    /// The watermark (`SavedSearch.freshness`): when it was last run, what it matched then, and how
    /// many volumes the index that ran it held. Absent for one never run.
    public var lastRunAt: String?
    public var matchCountAtLastRun: Int?
    public var indexedVolumeCountAtLastRun: Int?
    public var createdAt: String?
    public var lastModified: String?
    /// The saved search's version, which a rename or a deletion names, and who made it and changed it last (S38d). A
    /// run's stamp moves it on no more than it changes the search.
    public var version: RecordStamp

    /// `held`, whose recall runs `parameters`: its own, with their person as the index has them now.
    init(_ held: SavedSearchRoutes.Held, recalling parameters: SearchParameters) {
        version = RecordStamp(held.version)
        id = held.search.id.uuidString
        name = held.search.name
        queryText = held.search.parameters.keywords ?? ""
        search = SearchRequest.formFields(parameters.runningInside(workingCorpus: nil))
        notRecalled = Self.notRecalled(parameters)
        lastRunAt = held.run?.lastRunAt.map(UserStoreDate.text)
        matchCountAtLastRun = held.run?.matchCountAtLastRun
        indexedVolumeCountAtLastRun = held.run?.indexedVolumeCountAtLastRun
        createdAt = held.search.createdAt.map(UserStoreDate.text)
        lastModified = held.search.lastModified.map(UserStoreDate.text)
    }

    /// The fields of `parameters` a recall through the API leaves out.
    static func notRecalled(_ parameters: SearchParameters) -> [String] {
        var names: [String] = []
        if parameters.booleanMode == .or { names.append("booleanMode") }
        if !(parameters.personRef ?? "").isEmpty { names.append("personRef") }
        if parameters.projectId != nil { names.append("projectId") }
        if parameters.subjectRef != nil { names.append("subjectRef") }
        return names
    }
}

/// The user's saved searches, the most recently made first.
public struct SavedSearchList: Codable, Equatable, Sendable, ResponseEncodable {
    public var total: Int
    public var items: [SavedSearch]
}

/// What one evaluation of a saved search's watermark shows (`SavedSearchFreshness.Evaluation`).
public struct SavedSearchFreshnessResult: Codable, Equatable, Sendable, ResponseEncodable {
    /// "+N since last run": how many results it has gained, absent for no badge (never run, no count,
    /// nothing new, fewer than before, or a baseline backfilled by this evaluation).
    public var newResults: Int?
    /// The saved search as it stands after the evaluation, its backfilled baseline included.
    public var savedSearch: SavedSearch
}

enum SavedSearchRoutes {
    struct Save: Decodable {
        let name: String
        /// The search, as the query string `GET /api/v1/search` reads.
        let search: String
    }

    struct Rename: Decodable { let name: String }

    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, provider: ServedIndexProvider) {
        let store = services.store
        let now = services.now

        me.get("saved-searches") { request, context -> SavedSearchList in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let held = try await withRuns(try await heldSavedSearches(of: access.space, in: store), for: access, in: store)
            return SavedSearchList(total: held.count, items: await recalled(held, provider: provider))
        }
        // Save this search: `SavedSearch.init(name:parameters:)` of the search as it runs, its working
        // corpus's documents in its gate, as the Mac's window saves its parameters with the corpus it
        // has applied composed into them, and its person's entry with their number and name, as the Mac's
        // Person filter holds one (`SearchPerson.saving(_:among:)`).
        me.post("saved-searches") { request, context -> EditedResponse<SavedSearch> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Save.self, from: request, fields: ["name", "search"])
            let name = try savedName(body.name)
            let search = try SearchRequest(formEncoded: body.search)
            _ = try await SearchUsers.user(access.space, searching: search.parameters, in: store)
            // A search inside a corpus needs an index to say its documents; one for a person is saved as it is without one.
            let served = search.workingCorpusId != nil ? try await provider.served()
                : SearchPerson.isNamed(in: search.parameters) ? try? await provider.servedIfReady() : nil
            let gated = try await SearchUsers.gated(by: search.workingCorpusId, search.parameters, for: access.space, in: store,
                                                    served: served)
            let parameters = await SearchPerson.saving(gated, among: served?.persons)
            let time = now()
            let made = UserStoreDate.rounded(time)
            let saved = SavedSearchExport(id: UUID(), name: name, parameters: parameters, createdAt: made, lastModified: made)
            let version = try await Blocking.run {
                try store.addSearchSet(.savedSearches, MacImport.savedSearch(saved).values, for: access.space.id, by: access.making(at: time))
            }
            let location = access.location("saved-searches/\(saved.id.uuidString)", context)
            return EditedResponse(status: .created, headers: [.location: location],
                                  response: await recalled(Held(search: saved, version: version), served: served))
        }
        me.get("saved-searches/:searchId") { request, context -> SavedSearch in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let held = try await heldSavedSearch(try context.parameters.require("searchId"), of: access.space, in: store)
            return await recalled(try await withRun(held, for: access, in: store), provider: provider)
        }
        // Rename, as the sheet's alert renames one: the name as given.
        me.patch("saved-searches/:searchId") { request, context -> SavedSearch in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("searchId")
            let body = try await JSONBody.decode(Rename.self, from: request, fields: ["name"])
            let time = now()
            let edit = try access.edit(request, at: time)
            var saved = try await savedSearch(id, of: access.space, in: store)
            saved.name = body.name
            saved.lastModified = UserStoreDate.rounded(time)
            let written = try await write(saved, columns: ["name", "last_modified"], for: access.space, in: store, by: edit)
            return await recalled(try await withRun(written, for: access, in: store), provider: provider)
        }
        me.delete("saved-searches/:searchId") { request, context -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("searchId")
            let edit = try access.edit(request, at: now())
            guard try await Blocking.run({ try store.deleteSearchSet(.savedSearches, id: id, for: access.space.id, by: edit) }) else {
                throw notFound(id)
            }
            return Response(status: .noContent)
        }
        // A recall's stamp: now, the saved search's own count, whether that counts a person found here, and
        // the volumes the index holds, `SavedSearchFreshness.run(at:matchCount:indexedVolumeCount:byPerson:device:)`.
        // A count that fails, or that this index cannot take yet (`badgeCount`), stamps the time with no
        // baseline, which the next evaluation backfills. In a team's space the stamp is the member's own
        // (PLAN's S38c), and the search's own is left as it was.
        me.post("saved-searches/:searchId/run") { request, context -> SavedSearch in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("searchId")
            var held = try await heldSavedSearch(id, of: access.space, in: store)
            let served = try await provider.served()
            // Counted to its end, as the stamp is the recall's and the browser goes on to the search.
            let current = await badgeCount(held.search.parameters, for: access.space, in: store, served: served, context: nil)
            let time = now()
            held.run = SavedSearchFreshness.run(at: UserStoreDate.rounded(time), matchCount: current.matches,
                                                indexedVolumeCount: served.indexedVolumeIds.count, byPerson: current.byPerson)
            return await recalled(try await keepRun(held, for: access, in: store), served: served)
        }
        // "+N since last run": the watermark against the saved search's count now, which the sheet
        // asks for each of its rows in turn. A change, since the baseline it backfills is written. In a
        // team's space the watermark is the member's own.
        me.post("saved-searches/:searchId/freshness") { request, context -> SavedSearchFreshnessResult in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("searchId")
            var held = try await withRun(try await heldSavedSearch(id, of: access.space, in: store), for: access, in: store)
            // A baseline that never existed cannot have grown, so nothing is counted for one never run.
            guard let mark = held.run, mark.hasRun else {
                return SavedSearchFreshnessResult(newResults: nil, savedSearch: await recalled(held, provider: provider))
            }
            let served = try await provider.served()
            let current = await badgeCount(held.search.parameters, for: access.space, in: store, served: served, context: context)
            var newResults: Int?
            switch mark.evaluation(currentCount: current.matches, byPerson: current.byPerson) {
            case .noBadge:
                break
            case .newResults(let count):
                newResults = count
            case .backfill(let backfilled):
                held.run = backfilled
                held = try await keepRun(held, for: access, in: store)
            }
            return SavedSearchFreshnessResult(newResults: newResults, savedSearch: await recalled(held, served: served))
        }
    }

    /// `held` as the API gives each, its person looked for in the index `provider` serves, if any: the list is the user's
    /// own and is given whatever is served, so an index that can't be opened leaves each search as it was saved.
    static func recalled(_ held: [Held], provider: ServedIndexProvider) async -> [SavedSearch] {
        let served = held.contains { SearchPerson.isNamed(in: $0.search.parameters) } ? try? await provider.servedIfReady() : nil
        var searches: [SavedSearch] = []
        for one in held { searches.append(await recalled(one, served: served)) }
        return searches
    }

    static func recalled(_ held: Held, provider: ServedIndexProvider) async -> SavedSearch {
        await recalled([held], provider: provider)[0]
    }

    /// `served` whole, not its people alone, so that a job that needs the index to itself waits until they are read.
    static func recalled(_ held: Held, served: ServedIndex?) async -> SavedSearch {
        defer { withExtendedLifetime(served) {} }
        return SavedSearch(held, recalling: await SearchPerson.recalling(held.search.parameters, among: served?.persons))
    }

    /// The name a search is saved under: `SaveSearchRequest.savedName(from:)`, the text without the
    /// spaces around it, and never empty.
    static func savedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "name: a saved search's name, trimmed of spaces, cannot be empty.")
        }
        return trimmed
    }

    /// Whether an index at `indexVersion` counts `parameters`' search as this build's will go on counting it: the app's
    /// `SavedSearchFreshnessEvaluator.canCount(_:indexVersion:)`, mirrored. *Documents only* leaves out front matter that
    /// the volumes' editors wrote and keeps the historical texts printed there, which an index tells apart from version 81
    /// on (FRUS-Explorer#2321). A Standalone server's upgrade makes its index again volume by volume while it is served
    /// (PLAN's S21e); a count taken meanwhile would leave out both, and each such text would read as new after it.
    static func canCount(_ parameters: SearchParameters, indexVersion: Int) -> Bool {
        parameters.documentTypeFilter != .documentsOnly || !parameters.includeFrontMatter
            || indexVersion >= IndexingPipeline.historicalFrontMatterIndexVersion
    }

    /// The count a run stamps and "+N since last run" compares, and whether it is of a person found in the index: the app's
    /// `SavedSearchFreshnessEvaluator.count(of:service:people:)`, mirrored. No count where the search cannot be counted, or
    /// not by this index yet (`canCount`); and none of a person whom no volume here names, or whom the index hasn't gathered
    /// yet. That would be a zero, against which every document that names them would read as new once a volume did.
    static func badgeCount(_ parameters: SearchParameters, for space: SpaceID, in store: any UserDataStore, served: ServedIndex,
                           context: APIRequestContext?) async -> (matches: Int?, byPerson: Bool) {
        guard canCount(parameters, indexVersion: served.corpus.summary.indexVersion) else { return (nil, false) }
        let counted = try? await SearchPerson.running(parameters, among: served.persons) { person -> (matches: Int?, byPerson: Bool) in
            switch person.standing {
            case .notHere, .notGathered: return (nil, false)
            case .noPerson, .found:
                return (try await count(person.parameters, for: space, in: store, served: served, context: context),
                        person.standing == .found)
            }
        }
        return counted ?? (nil, false)
    }

    /// The exact count of `parameters` as the user's search, `SearchService.searchCount`, kept as a
    /// search's count is kept. A tag of theirs the parameters name that they no longer have matches
    /// nothing, as the Mac's re-resolution of a stale id matches nothing, where a search through the
    /// API refuses it.
    /// With `context`, the count stops when its client goes, as a search's does: the sheet's pass over
    /// its rows stops when it closes, as the Mac's task is cancelled.
    static func count(_ parameters: SearchParameters, for space: SpaceID, in store: any UserDataStore, served: ServedIndex,
                      context: APIRequestContext?) async throws -> Int {
        let mark = try await Blocking.run { try store.searchMark() }
        let scoped = try served.search(for: SearchUser(space: space, mark: mark))
        do {
            guard let context else { return try await served.recent.count(of: parameters, in: scoped) }
            return try await context.whileClientConnected { try await served.recent.count(of: parameters, in: scoped) }
        } catch let error as FTS5Error {
            throw SearchRoutes.refusal(error, for: parameters)
        }
    }

    /// A saved search with its version and its last run, read with it.
    struct Held: Sendable {
        var search: SavedSearchExport
        var version: RecordVersion
        /// The watermark whole (`SavedSearch.freshness`): the three values the research export has fields for, and whether
        /// its count is of a person found in the index, which it has none for. In a team's space it is the reader's own
        /// (``withRuns(_:for:in:)``). Nil for a search never run.
        var run: SavedSearchFreshness?
        /// The search's `parameters_data` as the store gave it, by which a run of this counts, and which its mark is kept
        /// against (``keepRun(_:for:in:)``).
        var parameters: String?
    }

    /// Writes the columns `columns` of `saved`, as the import writes them, and gives it as stored, with its version.
    static func write(_ saved: SavedSearchExport, columns: Set<String>, for space: SpaceID, in store: any UserDataStore,
                      by edit: RecordEdit) async throws -> Held {
        let id = saved.id.uuidString
        let values = MacImport.savedSearch(saved).values.filter { columns.contains($0.key) }
        guard let row = try await Blocking.run({ try store.updateSearchSet(.savedSearches, id: id, values, for: space.id, by: edit) }) else {
            throw notFound(id)
        }
        return try held(row)
    }

    /// `held` with the last run `access`'s person made of it: in their own space the search's own, and in a team's
    /// their own there (`member_search_runs`, PLAN's S38c), none until they run it, so that no member sees when another
    /// last ran a search or what it matched then.
    static func withRun(_ held: Held, for access: SpaceAccess, in store: any UserDataStore) async throws -> Held {
        try await withRuns([held], for: access, in: store)[0]
    }

    static func withRuns(_ searches: [Held], for access: SpaceAccess, in store: any UserDataStore) async throws -> [Held] {
        guard !access.isOwn, !searches.isEmpty else { return searches }
        let (person, space) = (access.person.id, access.space.id)
        let runs = try await Blocking.run {
            try searches.map { try store.memberSearchRun(of: $0.search.id.uuidString, by: person, in: space) }
        }
        return zip(searches, runs).map { held, run in
            var held = held
            held.run = SavedSearchFreshness.decoded(from: run.map { Data($0.utf8) })
            return held
        }
    }

    /// Keeps `held`'s last run as `access`'s person's, in their own space on the search, and in a team's as theirs alone
    /// there, and gives the search as it then stands. Two tags can be merged while a run counts, and the search then filters
    /// by the tag that stays: the run is kept without its count, which was of the other's documents, for the next look to
    /// count afresh.
    static func keepRun(_ held: Held, for access: SpaceAccess, in store: any UserDataStore) async throws -> Held {
        guard case .text(let run)? = held.run.map(SavedSearchColumns.freshness) else { return held }
        let id = held.search.id.uuidString
        let (person, space, counted) = (access.person.id, access.space.id, held.parameters)
        guard !access.isOwn else {
            guard let row = try await Blocking.run({ try store.keepSearchRun(run, of: id, counting: counted, for: space) }) else {
                throw notFound(id)
            }
            return try Self.held(row)
        }
        guard try await Blocking.run({ try store.keepMemberSearchRun(run, of: id, counting: counted, by: person, in: space) }) else {
            throw notFound(id)
        }
        return try await withRun(try await heldSavedSearch(id, of: access.space, in: store), for: access, in: store)
    }

    /// The user's saved searches, the most recently made first, as `@Query(sort: \SavedSearch.createdAt,
    /// order: .reverse)` lists them, one with no time last; a tie in the store's order.
    static func savedSearches(of space: SpaceID, in store: any UserDataStore) async throws -> [SavedSearchExport] {
        try await heldSavedSearches(of: space, in: store).map(\.search)
    }

    /// The same, each with its version.
    static func heldSavedSearches(of space: SpaceID, in store: any UserDataStore) async throws -> [Held] {
        let rows = try await Blocking.run { try store.searchSets(.savedSearches, of: space.id) }
        let searches = try rows.map(held)
        return searches.enumerated().sorted { a, b in
            let (x, y) = (a.element.search.createdAt ?? .distantPast, b.element.search.createdAt ?? .distantPast)
            return x != y ? x > y : a.offset < b.offset
        }.map(\.element)
    }

    static func savedSearch(_ id: String, of space: SpaceID, in store: any UserDataStore) async throws -> SavedSearchExport {
        try await heldSavedSearch(id, of: space, in: store).search
    }

    static func heldSavedSearch(_ id: String, of space: SpaceID, in store: any UserDataStore) async throws -> Held {
        guard let row = try await Blocking.run({ try store.searchSet(.savedSearches, id: id, of: space.id) }) else { throw notFound(id) }
        return try held(row)
    }

    static func held(_ row: ExportRow) throws -> Held {
        Held(search: try read(row), version: row.version,
             run: SavedSearchFreshness.decoded(from: row.values["freshness_data"]?.text.map { Data($0.utf8) }),
             parameters: row.values["parameters_data"]?.text)
    }

    static func read(_ row: ExportRow) throws -> SavedSearchExport {
        do {
            return try ResearchExport.savedSearch(ResearchExport.Fields("saved_searches", row))
        } catch let error as ResearchExportError {
            throw APIProblem(.internalServerError, code: "STORE_DAMAGED", detail: "The saved search could not be read: \(error.description)")
        }
    }

    static func notFound(_ id: String) -> APIProblem {
        APIProblem(.notFound, code: "SAVED_SEARCH_NOT_FOUND", detail: "You have no saved search with the id \(id).")
    }
}
