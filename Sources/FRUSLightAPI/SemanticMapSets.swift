// The reader's own sets on the semantic map (PLAN's S34b; L77, FRUS-Explorer#2123): a tag, a collection, a working
// corpus or a saved search as the map's scope, read for the reader a request acts for as the app's
// `SemanticMapScopeReader` reads one, then masked, counted and said by the kit
// (`scopeMask(documentKeys:map:index:eraForVolume:)`, `scopeSummary(reading:mask:indexedVolumeIDs:locale:)`).
//   GET /api/v1/semantic/map/sets        the reader's sets, by kind, each list named and ordered as the app's Your
//                                        Research menu names and orders it (`SemanticMapReaderSetsMenu`); none for a
//                                        request that acts for no one
// Every route that takes a scope takes a set too, as `scopeRecord=<kind>:<id>`: the kit's kind
// (`SemanticMapScopeRecord.Kind`, one of tag, collection, workingCorpus or savedSearch) and the record's id, with the name
// the address carried as `scopeLabel`, which a record that has gone is still called by, as the app's continuation keeps
// the name a request was sent under. The map reads no text and draws the whole series, so a set keeps every document its
// record names, as the app's reader keeps them: a tag's assignments, a collection's document and excerpt entries
// (`ResearchDocumentAggregation.distinctDocumentKeys`) or its saved search's results, a corpus's keys, and a saved search
// run as the reader's search over the volumes this server serves, its first 1,000 results (the kit's `SavedSearchCut.limit`).
// A record the reader does not have, deleted or another reader's, and any for a request that acts for no one, reads as
// gone, in the kit's words: nothing is in scope, and the map is never the whole series. The line under the controls says
// nothing of the volumes a word cloud counts, the plan's settled point, so the kit is given no indexed volumes; the
// sentences that speak of a device speak of this server.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

// MARK: - The answers

/// `GET /api/v1/semantic/map/sets`: the reader's sets the map's Your Research menu lists, by kind.
public struct SemanticMapSetsAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// One set: its record's id, and its name as its item reads it.
    public struct Item: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
    }

    /// By name (`@Query(sort: \UserTag.name)`, as the tags' list reads it here).
    public var tags: [Item]
    /// By the name each row prints, then by id (`CollectionEditorNaming.sortedByListName`).
    public var collections: [Item]
    /// By name (`@Query(sort: \WorkingCorpus.name)`), each named as its rows name it (`CorporaAxis.displayName`).
    public var workingCorpora: [Item]
    /// The most recently made first (`@Query(sort: \SavedSearch.createdAt, order: .reverse)`), "Untitled" for one with
    /// no name.
    public var savedSearches: [Item]

    static let empty = SemanticMapSetsAnswer(tags: [], collections: [], workingCorpora: [], savedSearches: [])
}

// MARK: - The sets

enum SemanticMapSets {
    /// The parameter a set is named by: `<kind>:<id>`.
    static let parameter = "scopeRecord"

    /// The parameters the scope bar and the administration menu name a scope by, which a set is never named beside.
    static let volumeParameters = ["subseries", "volume", "topic", "subtopic", "volumes", "administration"]

    /// The most of a saved search's results its set keeps, as the app's reader keeps them: 1,000, which is fewer than Search
    /// lists, there and here (FRUS-Explorer#2339).
    static let searchLimit = SavedSearchCut.limit

    /// Whose sets a request reads: the space it acts in, the team `X-FRUS-Space` names or the person's own, with its store,
    /// or no one's.
    struct Reader: Sendable {
        let space: SpaceID?
        let services: UserDataServices?

        /// No one: every set reads as gone, and the menu lists none.
        static let none = Reader(space: nil, services: nil)
    }

    /// The reader a request acts for, as the Word Cloud reads theirs; no one for a request that names no set and asks
    /// for no menu, which then reads no session.
    static func reader(for request: Request, context: APIRequestContext, users: SearchUsers,
                       naming query: FormQuery? = nil) async throws -> Reader {
        if let query, query.values(parameter).isEmpty { return .none }
        guard let services = users.services, let access = try await users.access(for: request, context: context) else { return .none }
        return Reader(space: access.space, services: services)
    }

    /// The set `query` names, or nil. A set is a scope of its own, so it is refused beside a scope of volumes, a
    /// subject or an administration; and a kind this server does not have, or an id that is no UUID, is refused, where
    /// the app's map keeps the scope it has.
    static func record(_ query: FormQuery) throws -> SemanticMapScopeRecord? {
        guard let raw = try query.single(parameter) else { return nil }
        if let other = volumeParameters.first(where: { !query.values($0).isEmpty }) {
            throw APIProblem.invalidParameter(parameter, "a set is a scope of its own, never named beside \(other)")
        }
        let parts = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, let kind = SemanticMapScopeRecord.Kind(rawValue: parts[0]), let id = UUID(uuidString: parts[1]) else {
            throw APIProblem.invalidParameter(parameter, "names a set as <kind>:<id>, its kind one of tag, collection, workingCorpus or savedSearch, not \(raw)")
        }
        return SemanticMapScopeRecord(kind: kind, id: id)
    }

    /// A set as the app's `SemanticMapScopeReader.read(_:id:)` reads it for `reader`, with its name as the menu names
    /// it now, or nil where its record has gone; a saved search is run through `reading`, which keeps its run.
    static func read(_ kind: SemanticMapScopeRecord.Kind, id: UUID, for reader: Reader, provider: ServedIndexProvider,
                     reading: SemanticMapReading) async throws -> (reading: SemanticMapScopeReading, name: String?) {
        let gone = (SemanticMapScopeReading(kind: kind, documentKeys: [], source: .gone), nil as String?)
        guard let space = reader.space, let store = reader.services?.store else { return gone }
        let recordId = id.uuidString
        switch kind {
        case .tag:
            // Its assignments, each document once, by the tag's id in any case, as a search reads a tag's.
            let wanted = SearchUsers.caseFolded(recordId)
            let (tags, assignments) = try await Blocking.run { (try store.tags(of: space.id), try store.tagAssignments(of: space.id)) }
            guard let tag = tags.first(where: { SearchUsers.caseFolded($0.id) == wanted }) else { return gone }
            let keys = Set(assignments.filter { SearchUsers.caseFolded($0.tagId) == wanted }.map { "\($0.volumeId)/\($0.documentId)" })
            return (SemanticMapScopeReading(kind: kind, documentKeys: keys.sorted(), source: .record), tag.name)
        case .collection:
            guard let rows = try await Blocking.run({ try store.collectionRows(recordId, of: space.id) }) else { return gone }
            let collection = try CollectionRoutes.values(rows)
            let name = CollectionEditorNaming.listName(savedName: collection.name)
            guard let searchId = collection.savedSearchId else {
                // Its document and excerpt entries' documents, never a heading's, a note block's or a generated block's;
                // an entry written before entries had kinds is a document's.
                let keys = ResearchDocumentAggregation.distinctDocumentKeys(among: collection.entries.map {
                    ResearchDocumentAggregation.Entry(kind: $0.kind ?? CollectionEntryKind.document.rawValue,
                                                      volumeId: $0.volumeId, documentId: $0.documentId)
                })
                return (SemanticMapScopeReading(kind: kind, documentKeys: keys.sorted(), source: .record), name)
            }
            // Linked to a saved search, it is that search's results, which are what it prints (`SmartCollectionRule`).
            let saved = try await Blocking.run { try store.searchSet(.savedSearches, id: searchId.uuidString, of: space.id) }
                .map(SavedSearchRoutes.read)
            return (await searched(saved, kind: kind, in: space, store: store, provider: provider, reading: reading), name)
        case .workingCorpus:
            guard let row = try await Blocking.run({ try store.searchSet(.workingCorpora, id: recordId, of: space.id) }) else { return gone }
            let corpus = try WorkingCorpusRoutes.read(row)
            return (SemanticMapScopeReading(kind: kind, documentKeys: corpus.documentKeys, source: .record),
                    WorkingCorpusRoutes.displayName(corpus))
        case .savedSearch:
            guard let row = try await Blocking.run({ try store.searchSet(.savedSearches, id: recordId, of: space.id) }) else { return gone }
            let saved = try SavedSearchRoutes.read(row)
            return (await searched(saved, kind: kind, in: space, store: store, provider: provider, reading: reading), name(of: saved))
        }
    }

    /// A set read by its saved search, as the app's reader runs one: none left for a collection's link is the link's
    /// own sentence, none served, or a search that cannot run, is the sentence that it could not; and the search's
    /// results otherwise, with the volumes it ran over and whether it stopped at the limit. A search for a person runs for
    /// them as the index numbers people now (`SearchPerson`).
    static func searched(_ saved: SavedSearchExport?, kind: SemanticMapScopeRecord.Kind, in space: SpaceID, store: any UserDataStore,
                         provider: ServedIndexProvider, reading: SemanticMapReading) async -> SemanticMapScopeReading {
        guard let saved else {
            return SemanticMapScopeReading(kind: kind, documentKeys: [], source: kind == .collection ? .linkedSearchGone : .gone)
        }
        let failed = SemanticMapScopeReading(kind: kind, documentKeys: [], source: .searchFailed)
        guard let served = try? await provider.servedIfReady() else { return failed }
        defer { withExtendedLifetime(served) {} }
        do {
            let keys = try await SearchPerson.running(saved.parameters, among: served.persons) { person in
                try await reading.searched(person.parameters, for: space, in: store, served: served)
            }
            return SemanticMapScopeReading(
                kind: kind, documentKeys: keys,
                source: .search(searchedVolumes: served.indexedVolumeIds.count, keptFirst: keys.count >= searchLimit ? searchLimit : nil))
        } catch {
            return failed
        }
    }

    // MARK: The words

    /// A set's kind as the word cloud's scope menu names it (`SemanticMapScopeReader.kindName(_:)`): its list's title in
    /// Your Research, and the name of a set whose record has gone and whose address carried none.
    static func kindName(_ kind: SemanticMapScopeRecord.Kind) -> String {
        switch kind {
        case .tag: appWords("semanticMap.scope.set.kind.tag", "Tag")
        case .collection: appWords("semanticMap.scope.set.kind.collection", "Collection")
        case .workingCorpus: appWords("semanticMap.scope.set.kind.workingCorpus", "Working Corpus")
        case .savedSearch: appWords("semanticMap.scope.set.kind.savedSearch", "Saved Search")
        }
    }

    /// A saved search's name in the menu, "Untitled" for one with none (`SemanticMapScopeReader.name(of:)`).
    static func name(of saved: SavedSearchExport) -> String {
        saved.name.isEmpty ? appWords("semanticMap.scope.research.untitled", "Untitled") : saved.name
    }

    /// The kit's line for a set in this server's words: a saved search runs over the volumes this server serves, where
    /// the kit's ran over those indexed on a device. The kit's line for a record that has gone, deleted "here or on
    /// another device", is the reader's case here too, who may read the map in one browser and delete a tag in another.
    static func server(_ sentence: String) -> String {
        sentence.replacingOccurrences(of: "on this device", with: "on this server")
    }

    /// The line under the controls for a set (`readerSetScopeSentence`): the kit's, given no indexed volumes, since the
    /// line says nothing of a word cloud's count until the kit has a host's words for it (PLAN, phase 5's settled points).
    static func summary(_ reading: SemanticMapScopeReading, mask: SemanticMapColouring.ScopeMask) -> String {
        server(SemanticMapColouring.scopeSummary(reading: reading, mask: mask, indexedVolumeIDs: nil, locale: SearchItem.locale))
    }

    // MARK: The menu

    /// The sets of the space the reader acts in, each list named and ordered as the app's menu names and orders it; none for
    /// no one.
    static func sets(for reader: Reader) async throws -> SemanticMapSetsAnswer {
        guard let space = reader.space, let store = reader.services?.store else { return .empty }
        let (tags, collections, corpora) = try await Blocking.run {
            (try store.tags(of: space.id), try store.collectionRows(of: space.id).collections,
             try store.searchSets(.workingCorpora, of: space.id))
        }
        let savedSearches = try await SavedSearchRoutes.savedSearches(of: space, in: store)
        let named = try collections.map { row -> SemanticMapSetsAnswer.Item in
            let fields = ResearchExport.Fields("collections", row)
            return .init(id: try fields.uuid("id").uuidString, name: try fields.text("name"))
        }.sorted {
            let order = CollectionEditorNaming.listOrder($0.name, $1.name)
            return order != .orderedSame ? order == .orderedAscending : $0.id < $1.id
        }
        let read = try corpora.map(WorkingCorpusRoutes.read).sorted {
            switch $0.name.localizedStandardCompare($1.name) {
            case .orderedAscending: true
            case .orderedDescending: false
            case .orderedSame: $0.id.uuidString < $1.id.uuidString
            }
        }
        return SemanticMapSetsAnswer(
            // A set is named by its record's UUID, as the kit's record holds it: a tag kept under another form of id,
            // which no address could name, is not listed.
            tags: tags.filter { UUID(uuidString: $0.id) != nil }.map { .init(id: $0.id, name: $0.name) },
            collections: named.map { .init(id: $0.id, name: CollectionEditorNaming.listName(savedName: $0.name)) },
            workingCorpora: read.map { .init(id: $0.id.uuidString, name: WorkingCorpusRoutes.displayName($0)) },
            savedSearches: savedSearches.map { .init(id: $0.id.uuidString, name: name(of: $0)) })
    }
}

enum SemanticMapSetsRoutes {
    static func add(to router: Router<APIRequestContext>, users: SearchUsers) {
        router.get("/api/v1/semantic/map/sets") { request, context -> SemanticMapSetsAnswer in
            try FormQuery(request.uri.query).refuseUnknown([])
            return try await SemanticMapSets.sets(for: try await SemanticMapSets.reader(for: request, context: context, users: users))
        }
    }
}
