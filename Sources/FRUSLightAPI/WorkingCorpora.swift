// /api/v1/me/working-corpora (PLAN's S17e): the user's working corpora, each a fixed set of documents
// captured from the rows a search shows, as the Mac's Save as Working Corpus captures one
// (`SaveWorkingCorpusSheet` over `ResultSetScope`'s capture, app code mirrored in `CorpusCapture`);
// listed and opened as Browse's Working Corpora axis lists and opens them (`CorporaIndexView`,
// `CorpusDocumentsView`, with `CorporaAxis`' grouping and order, app code mirrored), each with what the
// served index reaches of it, by the kit's resolver (`WorkingCorpusResolver`), and its capture's
// truncation in the kit's words (`CorpusCaptureTruncation`); renamed and deleted. A search runs inside
// one (`SearchUsers.inside`). A row is written as the import writes a Mac's (`MacImport.corpus`) and
// read as the export reads one (`ResearchExport.corpus`).
//
// Since PLAN's S34a a corpus is also made from others, as the app's lists and a corpus's screen make one
// (`WorkingCorpusActions`, L66, and L94's narrower rules): combined, taken in common, one subtracted from
// another, or a part chosen by hand saved, or the rest of it. The kit's `WorkingCorpusDerivation` makes it,
// with its refusals and the words it is named and described in; the question the app asks before the save
// is `WorkingCorpusCapture.statement`, with this server as the place of its volumes. The sources stay as they were.
//   POST /api/v1/me/working-corpora/derivation   what it would make, or why it makes nothing
//   POST /api/v1/me/working-corpora/derived      the corpus made, saved under the name given or the kit's
//
// Since PLAN's S34c a screen's capture is asked about and saved as the app's `View.workingCorpusSave(_:outcome:)` asks and
// saves one, Chronology's range and the cross-reference graph's documents (FRUS-Explorer#2051 and #2037): the question
// is the same answer as a corpus made from others (`question(_:notes:served:)`), and the record the one the app's
// `WorkingCorpusCapture.save(in:indexedVolumeCount:name:)` writes (`record(_:at:served:)`). Their routes are their
// screens' own, in Chronology.swift and CrossReferenceGraph.swift.

import FRUSCoreKit
import FRUSLightCore
import FTS5Store
import Foundation
import Hummingbird

/// One of the user's working corpora.
public struct WorkingCorpus: Codable, Equatable, Sendable, ResponseEncodable {
    public var id: String
    /// May be empty, as an import can leave one: a list names it Untitled Corpus.
    public var name: String
    /// How many documents it names (`WorkingCorpus.documentCount`).
    public var documentCount: Int
    public var capturedAt: String?
    /// The words it was captured from, and where it came from, as the capture recorded them.
    public var sourceQuery: String?
    /// Those words as a list quotes them, the kit's `QueryQuoting.quotable`: a query that is one
    /// phrase once, without its own marks, as `CorporaAxis.rowCaption` prints it.
    public var quotableSourceQuery: String?
    public var sourceDescription: String?
    public var indexedVolumeCountAtCapture: Int?
    public var wasTruncatedAtCapture: Bool?
    public var totalMatchCountAtCapture: Int?
    public var createdAt: String?
    public var lastModified: String?
    /// Whether its provenance says it is a Meaning search's closest matches
    /// (`WorkingCorpusProvenance.isMeaningCapture`).
    public var isMeaningCapture: Bool
    /// The kit's line for what is known of its capture's completeness
    /// (`CorpusCaptureTruncation.line(documentCount:isMeaningCapture:locale:)`), in US English; absent
    /// for a capture that was every match.
    public var truncationLine: String?
    /// Whether that line warns, as the Mac draws it in amber (`CorporaAxis.drawsTruncationLineInAmber`):
    /// a capture cut short of what its query matched, and not a Meaning search's.
    public var truncationWarns: Bool
    /// What the served index reaches of it; absent while no index is served.
    public var coverage: CorpusCoverage?
    /// The corpus's version, which a rename or a deletion names, and who made it and changed it last (S38d).
    public var version: RecordStamp

    init(_ corpus: WorkingCorpusExport, served: ServedIndex?, version: RecordVersion) {
        self.version = RecordStamp(version)
        id = corpus.id.uuidString
        name = corpus.name
        documentCount = corpus.documentKeys.count
        capturedAt = corpus.capturedAt.map(UserStoreDate.text)
        sourceQuery = corpus.sourceQuery
        quotableSourceQuery = corpus.sourceQuery.map(QueryQuoting.quotable)
        sourceDescription = corpus.sourceDescription
        indexedVolumeCountAtCapture = corpus.indexedVolumeCountAtCapture
        wasTruncatedAtCapture = corpus.wasTruncatedAtCapture
        totalMatchCountAtCapture = corpus.totalMatchCountAtCapture
        createdAt = corpus.createdAt.map(UserStoreDate.text)
        lastModified = corpus.lastModified.map(UserStoreDate.text)
        isMeaningCapture = WorkingCorpusProvenance.isMeaningCapture(corpus.sourceDescription)
        let truncation = CorpusCaptureTruncation(wasTruncated: corpus.wasTruncatedAtCapture,
                                                 totalMatchCount: corpus.totalMatchCountAtCapture)
        // A corpus made from others says what it was made from (L94), as the app's list reads `corpus.isDerived`.
        truncationLine = truncation.line(documentCount: corpus.documentKeys.count, isMeaningCapture: isMeaningCapture,
                                         isDerived: WorkingCorpusDerivation.isDerivation(corpus.sourceDescription),
                                         locale: SearchItem.locale)
        if case .truncated = truncation { truncationWarns = !isMeaningCapture } else { truncationWarns = false }
        coverage = served.map {
            CorpusCoverage(WorkingCorpusResolver(indexedVolumeIds: $0.indexedVolumeIds).resolve(documentKeys: corpus.documentKeys))
        }
    }
}

/// What the served index reaches of a working corpus, the kit's `WorkingCorpusResolution`: the
/// documents of its volumes the index holds, of all it names, which the browser app says as "142 of 267
/// documents indexed on this server", the kit's sentence for a server (`coverageDescription(for:)`),
/// which `SearchSetParityTests` holds it to.
public struct CorpusCoverage: Codable, Equatable, Sendable {
    public var indexedCount: Int
    public var totalCount: Int
    /// The volumes it names that the index holds no documents of, by id.
    public var missingVolumeIds: [String]
    public var isComplete: Bool

    init(_ resolution: WorkingCorpusResolution) {
        indexedCount = resolution.indexedCount
        totalCount = resolution.totalCount
        missingVolumeIds = resolution.missingVolumeIds
        isComplete = resolution.isComplete
    }
}

/// The user's working corpora, the most recently captured first, as Browse lists them.
public struct WorkingCorpusList: Codable, Equatable, Sendable, ResponseEncodable {
    public var total: Int
    public var items: [WorkingCorpus]
}

/// A working corpus opened, as Browse's drill shows it (`CorpusDocumentsView`): its documents in one
/// section a volume, the volumes by id, and each section's documents by date.
public struct WorkingCorpusDetail: Codable, Equatable, Sendable, ResponseEncodable {
    public struct Section: Codable, Equatable, Sendable {
        public var volumeId: String
        /// The volume's title in the catalogue, absent for a volume outside it.
        public var title: String?
        /// Whether the served index holds the volume's documents, which then open in the reader.
        public var indexed: Bool
        public var documents: [Document]
    }

    public struct Document: Codable, Equatable, Sendable {
        public var volumeId: String
        public var documentId: String
        /// What a list calls it, from the index; absent for a document of a volume it does not hold.
        public var displayTitle: String?
        /// The day the index dates it by, `yyyy-MM-dd`, or absent.
        public var dateISO: String?
    }

    public var corpus: WorkingCorpus
    public var sections: [Section]
    public var coverage: Coverage
}

/// What a capture of a search's rows would save, as the Save Working Corpus sheet shows it before
/// Save: the documents, the words, what narrowed them, the volumes indexed now, and its warnings.
public struct CorpusCapturePreview: Codable, Equatable, Sendable, ResponseEncodable {
    public var documentCount: Int
    public var sourceQuery: String?
    /// What narrowed the search beyond its words, as phrases (`ResultSetScope.narrowing`).
    public var narrowing: [String]
    public var indexedVolumeCount: Int
    /// Why the set may not be the whole answer (`ResultSetScope.captureTruncationWarning`).
    public var truncationWarning: String?
    /// What Checklist Mode keeps out of it (`ResultSetScope.captureChecklistWarning`).
    public var checklistWarning: String?
    /// The sentence the corpus records of where it came from (`ResultSetScope.captureProvenanceDescription`).
    public var sourceDescription: String
    public var wasTruncated: Bool
    /// The search's exact count, which the corpus records as the total it was captured from; absent for a search by
    /// meaning's (PLAN's S27d), whose list is the shape of its answer and no count of a match, as the app records none.
    public var totalMatchCount: Int?
}

/// What a corpus made from others would be (PLAN's S34a), as the app asks before it saves one (`WorkingCorpusActions`'
/// `derive`, then the save's question, `WorkingCorpusSaveModifier`): the kit's refusal of it, or the name by rule the
/// question's field holds, how many documents it holds and what the question says of it. Since S34c, the same of a
/// screen's capture, Chronology's range and the cross-reference graph's documents, whose question has no field, and
/// whose refusal is the screen's sentence where it saves nothing.
public struct CorpusDerivation: Codable, Equatable, Sendable, ResponseEncodable {
    /// Why the kit makes nothing, in its words (`WorkingCorpusDerivation.Outcome.refusal(locale:)`): the toast the app
    /// shows in place of the question. Absent when it makes a corpus.
    public var refusal: String?
    /// The name by rule, stamped at the reader's time (`WorkingCorpusCapture.name(subject:stamp:)`).
    public var name: String?
    public var documentCount: Int?
    /// How it was made, which the corpus records as where it came from.
    public var sourceDescription: String?
    /// The question's message, one sentence a line (`WorkingCorpusCapture.statement(coverage:notes:place:locale:)`): the
    /// description, what the served index holds of it, and the kit's notes, such as that it holds a source's documents.
    public var statement: [String]?
}

/// A capture of the rows a search shows, as the Mac's Save as Working Corpus makes one: the whole
/// retained set of a keyword search, never the page, less the results Checklist Mode hides, with what
/// `ResultSetScope` says of it, app code mirrored here for the keyword route and, since PLAN's S27d, for
/// the Meaning route, a search by meaning's list, its hundred closest matches (`SearchSetParityTests`
/// holds the words to the app's source).
struct CorpusCapture {
    /// The documents, `volumeId/documentId`, each once, in order, as `WorkingCorpus.init` keeps them.
    let keys: [String]
    /// `ResultSetScope.loaded`: the results the search kept.
    let loaded: Int
    /// `ResultSetScope.shown`: those Checklist Mode leaves.
    let shown: Int
    /// The search's exact count.
    let total: Int
    let sourceQuery: String?
    let narrowing: [String]
    /// Whether the search ran inside a corpus whose own capture was cut short.
    let insideTruncatedCorpus: Bool
    /// Whether the rows are a search by meaning's (`ResultSetScope.isMeaningSearch`), whose count is its list's own:
    /// no fetch of it stops short, and its capture is never the whole answer to its question.
    let isMeaning: Bool
    /// For a layer's rows (PLAN's S27e), `ResultSetScope` for the two layered routes, which says what the capture records.
    var layer: LayerScope?

    /// The ceiling the search's results were fetched under.
    static let fetchLimit = SearchRequest.retainedLimit

    init(results: [SearchResult], total: Int, reviewed: Set<String>, sourceQuery: String?, narrowing: [String],
         insideTruncatedCorpus: Bool, isMeaning: Bool = false) {
        let shown = results.filter { !reviewed.contains("\($0.volumeId)/\($0.documentId)") }
        keys = Array(Set(shown.map { "\($0.volumeId)/\($0.documentId)" })).sorted()
        loaded = results.count
        self.shown = shown.count
        self.total = total
        self.sourceQuery = sourceQuery
        self.narrowing = narrowing
        self.insideTruncatedCorpus = insideTruncatedCorpus
        self.isMeaning = isMeaning
    }

    /// A capture of a layer's rows (PLAN's S27e), as the Mac's sheet saves what Search Within These Results shows: its rows
    /// less those Checklist Mode hides, its words the corpus's query, what narrowed the list it ran inside, and the app's
    /// account of the two layered routes (`LayerScope`): words found in a Meaning list, always partial and with no total,
    /// and a ranking, as whole as its list's fetch, with its list's total.
    init(layer run: LayerRun, reviewed: Set<String>, narrowing: [String], insideTruncatedCorpus: Bool) {
        self.init(results: run.rows, total: run.totalMatchCount ?? run.rows.count, reviewed: reviewed, sourceQuery: run.query,
                  narrowing: narrowing, insideTruncatedCorpus: insideTruncatedCorpus)
        var scope = LayerScope(run, loaded: loaded, shown: shown, sort: .relevance)
        scope.narrowing = narrowing
        scope.insideTruncatedCorpus = insideTruncatedCorpus
        layer = scope
    }

    /// A capture of a search by meaning's list (PLAN's S27d): its rows less those Checklist Mode hides, counted as its
    /// own length, since a list of the nearest documents is the whole of its ranking.
    init(meaning results: [SearchResult], reviewed: Set<String>, sourceQuery: String?, narrowing: [String]) {
        self.init(results: results, total: results.count, reviewed: reviewed, sourceQuery: sourceQuery, narrowing: narrowing,
                  insideTruncatedCorpus: false, isMeaning: true)
    }

    /// The kit's `ResultSetScope` over the capture's values (FRUS-Explorer#2202, Copy-6m), as the Mac's sheet reads it: a
    /// layer's, or a keyword search's or a search by meaning's, whose sentences the capture records.
    var scope: ResultSetScope {
        if let layer { return layer.kit }
        return ResultSetScope(loaded: loaded, shown: shown, fetchLimit: Self.fetchLimit, totalMatchCount: isMeaning ? nil : total,
                              documentsOnPage: shown, pageCount: 1,
                              appliedCorpusTruncation: insideTruncatedCorpus ? .truncated(total: nil) : nil,
                              route: isMeaning ? .meaning : .keywords, narrowing: narrowing, locale: SearchItem.locale)
    }

    /// `isCapturePartial`, which the corpus records: a search by meaning's list, which is never every matching
    /// document, or a fetch that stopped short, or the corpus it ran inside was itself a capture cut short.
    var isCapturePartial: Bool { scope.isCapturePartial }

    /// What the corpus records as the total it was captured from: the search's count, or none for a search by meaning's.
    var totalMatchCount: Int? { scope.totalMatchCount }

    /// `captureTruncationWarning`: never none for a search by meaning's list, which is not every document on its
    /// subject.
    var truncationWarning: String? { scope.captureTruncationWarning }

    /// `captureChecklistWarning`.
    var checklistWarning: String? { scope.captureChecklistWarning }

    /// `captureProvenanceDescription`: a search by meaning's names its engine and its count
    /// (`WorkingCorpusProvenance.meaningSearch`), by which a corpus is read back as a Meaning search's; a keyword
    /// search's is "Search results".
    var provenance: String { scope.captureProvenanceDescription }

    var preview: CorpusCapturePreview {
        CorpusCapturePreview(documentCount: keys.count, sourceQuery: sourceQuery, narrowing: narrowing,
                             indexedVolumeCount: 0, truncationWarning: truncationWarning, checklistWarning: checklistWarning,
                             sourceDescription: provenance, wasTruncated: isCapturePartial, totalMatchCount: totalMatchCount)
    }

    /// What narrowed a list beyond its words, from the scope signature of the filters its rows were found under
    /// (`SearchScopeSignature.signature(for:)`), which signs them one way whatever the engine: the kit's
    /// (`ResultSetScope.narrowing(ofRowsSignedBy:route:askedOf:resources:locale:)`). By `route`, the engine that produced the
    /// rows, a search by meaning's list is described by its filters alone, never by the fields a keyword search looks in, and
    /// with how many of its closest matches they were `askedOf`; any other list, a layer's among them, in a keyword search's
    /// words.
    static func narrowing(ofRowsSignedBy signature: String, route: ExecutedSearchRoute, askedOf: Int?,
                          resources: IndexingResources) -> [String] {
        ResultSetScope.narrowing(ofRowsSignedBy: signature, route: route, askedOf: askedOf, resources: resources,
                                 locale: SearchItem.locale)
    }

    /// A count grouped as the browser app's words group one.
    static func grouped(_ count: Int) -> String { count.formatted(.number.locale(SearchItem.locale)) }
}

enum WorkingCorpusRoutes {
    struct Capture: Decodable {
        /// The search, as the query string `GET /api/v1/search` reads.
        let search: String
        /// The results Checklist Mode hides, which the capture leaves out.
        let reviewed: [String]?
        /// The engine the search runs through, the app's `SearchMode`: `keywords`, as when it is left out, or `meaning`,
        /// whose list a capture saves (PLAN's S27d).
        let mode: String?
        /// The list a layer of Search Within These Results ran inside (PLAN's S27e), whose rows a capture then saves.
        let within: String?
    }

    struct Save: Decodable {
        let name: String
        let search: String
        let reviewed: [String]?
        let mode: String?
        let within: String?
    }

    struct Rename: Decodable { let name: String }

    /// A corpus made from others (PLAN's S34a), as the app's lists and a corpus's screen ask for one
    /// (`WorkingCorpusListRequest.Action`).
    struct Derive: Decodable {
        /// `combine`, `inCommon`, `subtract` or `part`: *Combine…*, *Documents in Common…*, *Subtract…*, or *Save the
        /// Chosen as a Corpus…* and *Save the Rest as a Corpus…*.
        let action: String
        /// The corpora it is made from, by id: two or more to combine or take in common, in any order; to subtract, the
        /// one whose documents are kept, then the one whose documents are taken away; for a part, the one corpus.
        let corpora: [String]
        /// A part's documents chosen, `volumeId/documentId`.
        let chosen: [String]?
        /// A part's side kept: `chosen` or `rest`.
        let kept: String?
        /// The reader's time zone, an IANA name, in which the name says when it was made and a source's description
        /// says the day it was captured.
        let timeZone: String?
        /// The save's name, the question's field: empty or absent, the name by rule.
        let name: String?
    }

    /// The fields the question takes, and the save's.
    static let deriveFields: Set<String> = ["action", "corpora", "chosen", "kept", "timeZone"]

    /// The largest body a capture may carry: room for every result a search keeps, as `reviewed`, and for every document
    /// of a corpus chosen on its screen.
    static let bodyLimit = 1_024 * 1_024

    static func add(to me: RouterGroup<APIRequestContext>, captures: RouterGroup<APIRequestContext>, services: UserDataServices,
                    provider: ServedIndexProvider, resources: ServerResources, meaning: MeaningSearchRoutes.MeaningEngine) {
        let store = services.store
        let now = services.now

        me.get("working-corpora") { request, context -> WorkingCorpusList in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let served = try await provider.servedIfReady()
            let corpora = try await heldCorpora(of: access.space, in: store)
            return WorkingCorpusList(total: corpora.count, items: corpora.map { WorkingCorpus($0.corpus, served: served, version: $0.version) })
        }
        me.get("working-corpora/:corpusId") { request, context -> WorkingCorpusDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let held = try await heldCorpus(try context.parameters.require("corpusId"), of: access.space, in: store)
            let served = try await provider.served()
            return try await detail(held.corpus, version: held.version, served: served, resources: resources)
        }
        me.patch("working-corpora/:corpusId") { request, context -> WorkingCorpus in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("corpusId")
            let body = try await JSONBody.decode(Rename.self, from: request, fields: ["name"])
            let name = try savedName(body.name)
            let time = now()
            let edit = try access.edit(request, at: time)
            var corpus = try await corpus(id, of: access.space, in: store)
            // `WorkingCorpus.rename(to:)`: the name, and the time it changed.
            corpus.name = name
            corpus.lastModified = UserStoreDate.rounded(time)
            let values = MacImport.corpus(corpus).values.filter { ["name", "last_modified"].contains($0.key) }
            guard let row = try await Blocking.run({
                try store.updateSearchSet(.workingCorpora, id: id, values, for: access.space.id, by: edit)
            }) else {
                throw notFound(id)
            }
            // What is written is answered as written, though an index is being put in place (`ArchiveVisitRoutes.answer(changed:)`).
            return WorkingCorpus(try read(row), served: try? await provider.servedIfReady(), version: row.version)
        }
        me.delete("working-corpora/:corpusId") { request, context -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("corpusId")
            let edit = try access.edit(request, at: now())
            guard try await Blocking.run({ try store.deleteSearchSet(.workingCorpora, id: id, for: access.space.id, by: edit) }) else {
                throw notFound(id)
            }
            return Response(status: .noContent)
        }

        // What Save would capture, for the sheet, and the capture saved: both carry the results
        // Checklist Mode hides, so their group takes a larger body.
        captures.post("working-corpora/capture") { request, context -> CorpusCapturePreview in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Capture.self, from: request, fields: ["search", "reviewed", "mode", "within"], limit: bodyLimit)
            let (capture, served) = try await capture(body.search, reviewed: body.reviewed, mode: body.mode, within: body.within,
                                                      for: access, services: services,
                                                      provider: provider, resources: resources, meaning: meaning, context: context)
            var preview = capture.preview
            preview.indexedVolumeCount = served.indexedVolumeIds.count
            return preview
        }
        captures.post("working-corpora") { request, context -> EditedResponse<WorkingCorpus> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Save.self, from: request, fields: ["name", "search", "reviewed", "mode", "within"], limit: bodyLimit)
            let name = try savedName(body.name)
            let (capture, served) = try await capture(body.search, reviewed: body.reviewed, mode: body.mode, within: body.within,
                                                      for: access, services: services,
                                                      provider: provider, resources: resources, meaning: meaning, context: context)
            guard !capture.keys.isEmpty else {
                throw APIProblem(.badRequest, code: "NOTHING_TO_CAPTURE",
                                 detail: "The search shows no documents to save as a working corpus.")
            }
            // `WorkingCorpus.init`, as the sheet's Save makes it.
            let now = now()
            let time = UserStoreDate.rounded(now)
            let corpus = WorkingCorpusExport(
                id: UUID(), name: name, documentKeys: capture.keys, capturedAt: time, sourceQuery: capture.sourceQuery,
                sourceDescription: capture.provenance, indexedVolumeCountAtCapture: served.indexedVolumeIds.count,
                wasTruncatedAtCapture: capture.isCapturePartial, totalMatchCountAtCapture: capture.totalMatchCount,
                createdAt: time, lastModified: time)
            let version = try await Blocking.run {
                try store.addSearchSet(.workingCorpora, MacImport.corpus(corpus).values, for: access.space.id, by: access.making(at: now))
            }
            let location = access.location("working-corpora/\(corpus.id.uuidString)", context)
            return EditedResponse(status: .created, headers: [.location: location],
                                  response: WorkingCorpus(corpus, served: served, version: version))
        }

        // A corpus made from others (PLAN's S34a): the question the app asks before the save, or the kit's refusal in
        // its place, and the save. A part names the documents chosen, as many as a corpus holds, so both take the
        // captures' larger body.
        captures.post("working-corpora/derivation") { request, context -> CorpusDerivation in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Derive.self, from: request, fields: deriveFields, limit: bodyLimit)
            let outcome = try await derivation(body, for: access.space, in: store, resources: resources, at: UserStoreDate.rounded(now()))
            guard case .saves(let capture, let notes) = outcome else {
                return CorpusDerivation(refusal: outcome.refusal(locale: SearchItem.locale))
            }
            let served = try await provider.servedIfReady()
            return CorpusDerivation(name: capture.name, documentCount: capture.documentKeys.count,
                                    sourceDescription: capture.sourceDescription,
                                    statement: statement(capture, notes: notes, served: served))
        }
        captures.post("working-corpora/derived") { request, context -> EditedResponse<WorkingCorpus> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Derive.self, from: request, fields: deriveFields.union(["name"]), limit: bodyLimit)
            let typed = try CollectionRoutes.checked(body.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "", "name")
            let now = now()
            let time = UserStoreDate.rounded(now)
            let outcome = try await derivation(body, for: access.space, in: store, resources: resources, at: time)
            guard case .saves(let capture, _) = outcome else {
                throw APIProblem(.badRequest, code: "DERIVATION_REFUSED", detail: outcome.refusal(locale: SearchItem.locale) ?? "")
            }
            let served = try await provider.servedIfReady()
            // `WorkingCorpusCapture.save(in:indexedVolumeCount:name:)`: the name typed, or the capture's own where the
            // field was left empty; no query, since no words produced the set; and the two truncation fields as the kit
            // records them of a corpus made from others.
            let corpus = WorkingCorpusExport(
                id: UUID(), name: typed.isEmpty ? capture.name : typed, documentKeys: capture.documentKeys, capturedAt: time,
                sourceQuery: nil, sourceDescription: capture.sourceDescription,
                indexedVolumeCountAtCapture: served?.indexedVolumeIds.count ?? 0,
                wasTruncatedAtCapture: capture.recordedWasTruncated, totalMatchCountAtCapture: capture.recordedTotalMatchCount,
                createdAt: time, lastModified: time)
            let version = try await Blocking.run {
                try store.addSearchSet(.workingCorpora, MacImport.corpus(corpus).values, for: access.space.id, by: access.making(at: now))
            }
            let location = access.location("working-corpora/\(corpus.id.uuidString)", context)
            return EditedResponse(status: .created, headers: [.location: location],
                                  response: WorkingCorpus(corpus, served: served, version: version))
        }
    }

    // MARK: Made from others (PLAN's S34a)

    /// The kit's corpus made as `body` asks, from `user`'s corpora, at `time` in the reader's time zone, as the app's
    /// `WorkingCorpusActionsModifier.act()` asks the kit for one: each source as the app reads its record
    /// (`source(_:)`), the stamp of every capture's name (`WorkingCorpusCapture.stamp(for:locale:timeZone:)`), and for a
    /// part the volumes its choice falls in named as a reader cites them (`volumeNames(ofKeys:resources:)`). A corpus
    /// that is not the user's is not found; a subtraction names two and a part one, as the app's actions are offered
    /// only then; any other count is the kit's to refuse.
    static func derivation(_ body: Derive, for space: SpaceID, in store: any UserDataStore, resources: ServerResources,
                           at time: Date) async throws -> WorkingCorpusDerivation.Outcome {
        let timeZone = try CollectionExportRoutes.zone(body.timeZone, field: "timeZone")
        let isPart = body.action == "part"
        guard ["combine", "inCommon", "subtract", "part"].contains(body.action) else {
            throw CollectionRoutes.invalidField("action", "combine, inCommon, subtract or part, not \(body.action).")
        }
        if !isPart, body.chosen != nil || body.kept != nil {
            throw CollectionRoutes.invalidField(body.chosen != nil ? "chosen" : "kept", "only a part of a corpus takes the documents chosen and the side kept.")
        }
        if body.action == "subtract", body.corpora.count != 2 {
            throw CollectionRoutes.invalidField("corpora", "a subtraction names two working corpora: the one whose documents are kept, then the one whose documents are taken away.")
        }
        if isPart, body.corpora.count != 1 {
            throw CollectionRoutes.invalidField("corpora", "a part names the one working corpus its documents are chosen in.")
        }
        var sources: [WorkingCorpusSource] = []
        for id in body.corpora {
            let source = source(try await corpus(id, of: space, in: store))
            guard !sources.contains(where: { $0.id == source.id }) else {
                throw CollectionRoutes.invalidField("corpora", "names each working corpus once.")
            }
            sources.append(source)
        }
        let stamp = WorkingCorpusCapture.stamp(for: time, locale: SearchItem.locale, timeZone: timeZone)
        let locale = SearchItem.locale
        switch body.action {
        case "combine":
            return WorkingCorpusDerivation.combine(sources, stamp: stamp, locale: locale, timeZone: timeZone)
        case "inCommon":
            return WorkingCorpusDerivation.inCommon(sources, stamp: stamp, locale: locale, timeZone: timeZone)
        case "subtract":
            return WorkingCorpusDerivation.subtract(sources[1], from: sources[0], stamp: stamp, locale: locale, timeZone: timeZone)
        default:
            let kept: WorkingCorpusDerivation.PartKept
            switch body.kept {
            case "chosen": kept = .chosen
            case "rest": kept = .rest
            default: throw CollectionRoutes.invalidField("kept", "a part keeps the documents chosen or the rest: chosen or rest.")
            }
            guard let chosen = body.chosen else {
                throw CollectionRoutes.invalidField("chosen", "a part names the documents chosen.")
            }
            // L94 (D9): the volumes chosen whole are named as a reader cites them, not by their ids.
            return WorkingCorpusDerivation.part(of: sources[0], chosenKeys: Set(chosen), kept: kept, stamp: stamp,
                                                volumeNames: volumeNames(ofKeys: chosen, resources: resources),
                                                locale: locale, timeZone: timeZone)
        }
    }

    /// A corpus as the kit's rule reads it, as the app's `WorkingCorpusSource.init(_:)` reads a record (app code
    /// mirrored): its record's fields, and its name as the lists show it, an unnamed corpus's placeholder included.
    static func source(_ corpus: WorkingCorpusExport) -> WorkingCorpusSource {
        WorkingCorpusSource(id: corpus.id, name: displayName(corpus), documentKeys: corpus.documentKeys,
                            capturedAt: corpus.capturedAt, sourceQuery: corpus.sourceQuery,
                            sourceDescription: corpus.sourceDescription,
                            truncation: CorpusCaptureTruncation(wasTruncated: corpus.wasTruncatedAtCapture,
                                                                totalMatchCount: corpus.totalMatchCountAtCapture))
    }

    /// `CorporaAxis.displayName(_:)` (app code mirrored): a corpus's name, or Untitled Corpus for one with none, as its
    /// rows, its screen and the word cloud's scope name it.
    static func displayName(_ corpus: WorkingCorpusExport) -> String {
        corpus.name.isEmpty ? appWords("browser.corpora.untitled", "Untitled Corpus") : corpus.name
    }

    /// `WorkingCorpusDerivation.volumeNames(ofKeys:in:)` (app code mirrored, L94): the names a part's description gives
    /// the volumes `keys` fall in, each the catalogue holds by its short citation (`volumeName(_:)`). A volume it does
    /// not hold is left out, and the description names it by its id.
    static func volumeNames(ofKeys keys: [String], resources: ServerResources) -> [String: String] {
        var names: [String: String] = [:]
        for key in keys {
            guard let volumeId = key.split(separator: "/", maxSplits: 1).first.map(String.init),
                  names[volumeId] == nil, let entry = resources.volume(volumeId) else { continue }
            names[volumeId] = WorkingCorpusDerivation.volumeName(entry)
        }
        return names
    }

    /// The save's question, `WorkingCorpusCapture.statement(coverage:notes:place:locale:)` over what the served index holds
    /// of the corpus, a sentence a line, with this server as the place of its volumes: its documents indexed on this server.
    static func statement(_ capture: WorkingCorpusCapture, notes: [String], served: ServedIndex?) -> [String] {
        let coverage = WorkingCorpusResolver(indexedVolumeIds: served?.indexedVolumeIds ?? []).resolve(documentKeys: capture.documentKeys)
        return capture.statement(coverage: coverage, notes: notes, place: .server, locale: SearchItem.locale)
            .components(separatedBy: "\n")
    }

    // MARK: A screen's capture (PLAN's S34c)

    /// A screen's save's body: the reader's time zone, an IANA name, in which the corpus's name says when it was saved.
    struct CaptureSave: Decodable {
        let timeZone: String?
    }

    /// The save's question over a screen's capture, as the app's `WorkingCorpusSaveModifier` asks it with no field: its
    /// name by rule, how many documents it keeps, where it came from, and the message, the description, what the served
    /// index holds of it and the screen's notes, in this server's words (`statement(_:notes:served:)`).
    static func question(_ capture: WorkingCorpusCapture, notes: [String], served: ServedIndex?) -> CorpusDerivation {
        CorpusDerivation(name: capture.name, documentCount: capture.documentKeys.count,
                         sourceDescription: capture.sourceDescription,
                         statement: statement(capture, notes: notes, served: served))
    }

    /// A screen's capture as the app's `WorkingCorpusCapture.save(in:indexedVolumeCount:name:)` writes it at `time`: its
    /// name by rule, its kept keys, each once and sorted, as the app's `WorkingCorpus.init` keeps them whatever order the
    /// screen read them in (a range's by date, a graph's by node), no query, since no words produced the set, its
    /// description, the volumes the served index holds, and the capture's two truncation fields, whole where the budget
    /// did not cut it.
    static func record(_ capture: WorkingCorpusCapture, at time: Date, served: ServedIndex?) -> WorkingCorpusExport {
        WorkingCorpusExport(
            id: UUID(), name: capture.name, documentKeys: Array(Set(capture.documentKeys)).sorted(), capturedAt: time, sourceQuery: nil,
            sourceDescription: capture.sourceDescription, indexedVolumeCountAtCapture: served?.indexedVolumeIds.count ?? 0,
            wasTruncatedAtCapture: capture.recordedWasTruncated, totalMatchCountAtCapture: capture.recordedTotalMatchCount,
            createdAt: time, lastModified: time)
    }

    /// A save its screen's rule refuses at the moment of the save, with the screen's sentence: what the question would
    /// have said in its place, which an index changed since the question can leave.
    static func refused(_ sentence: String) -> APIProblem {
        APIProblem(.badRequest, code: "CAPTURE_REFUSED", detail: sentence)
    }

    /// The name a corpus is saved or renamed with: the sheet's, without the spaces and new lines
    /// around it, and never empty.
    static func savedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "name: a working corpus's name, trimmed of spaces and new lines, cannot be empty.")
        }
        return trimmed
    }

    /// The capture of the search `query` says, for `user`, less `reviewed`: the search's results kept,
    /// run as the user's search, inside the corpus it names, with its count and what narrowed it; or with
    /// `mode` `meaning`, a search by meaning's list (PLAN's S27d); or with `within`, a layer's rows inside the list it
    /// names (PLAN's S27e).
    static func capture(_ query: String, reviewed: [String]?, mode: String? = nil, within: String? = nil, for access: SpaceAccess,
                        services: UserDataServices, provider: ServedIndexProvider, resources: ServerResources,
                        meaning: MeaningSearchRoutes.MeaningEngine,
                        context: APIRequestContext) async throws -> (CorpusCapture, ServedIndex) {
        var search = try SearchRequest(formEncoded: query)
        let hidden = try SearchRequest.reviewed(reviewed ?? [])
        if let within {
            return try await layerCapture(search, within: try HeldListRequest(within), hidden: hidden, for: access,
                                          services: services, provider: provider, resources: resources, meaning: meaning,
                                          context: context)
        }
        if try HistoryRoutes.isMeaning(mode) {
            return try await meaningCapture(search, hidden: hidden, for: access, services: services, provider: provider,
                                            resources: resources, meaning: meaning, context: context)
        }
        let searcher = try await SearchUsers.user(access.space, searching: search.parameters, in: services.store)
        let served = try await provider.served()
        var truncatedCorpus = false
        if let corpusId = search.workingCorpusId {
            let corpus = try await corpus(corpusId, of: access.space, in: services.store)
            if case .truncated = CorpusCaptureTruncation(wasTruncated: corpus.wasTruncatedAtCapture,
                                                          totalMatchCount: corpus.totalMatchCountAtCapture) {
                truncatedCorpus = true
            }
        }
        let insideTruncated = truncatedCorpus
        search.parameters = try await SearchUsers.inside(search.workingCorpusId, search.parameters, for: access.space,
                                                         in: services.store, served: served)
        let scoped = try served.search(for: searcher)
        let parameters = search.parameters
        let words = (parameters.keywords ?? "").trimmingCharacters(in: .whitespaces)
        let narrowing = CorpusCapture.narrowing(ofRowsSignedBy: SearchScopeSignature.signature(for: parameters), route: .keywords,
                                                askedOf: nil, resources: resources.indexing)
        do {
            // What a capture saves is kept, so the search's person is looked for again once it has run.
            let capture = try await context.whileClientConnected {
                try await SearchPerson.running(parameters, among: served.persons) { person in
                    async let results = served.retained.results(of: person.parameters, in: scoped)
                    let total = try await served.recent.count(of: person.parameters, in: scoped)
                    return CorpusCapture(results: try await results, total: total, reviewed: hidden,
                                         sourceQuery: words.isEmpty ? nil : words, narrowing: narrowing,
                                         insideTruncatedCorpus: insideTruncated)
                }
            }
            return (capture, served)
        } catch let error as FTS5Error {
            throw SearchRoutes.refusal(error, for: parameters)
        }
    }

    /// The capture of a layer's rows (PLAN's S27e), as the Mac's sheet saves the rows Search Within These Results shows: the
    /// layer, as the served index keeps it or as it is made now for `user`, inside the list `within` names and the corpus
    /// applied now, its rows less those Checklist Mode hides, with what narrowed the list it ran inside, as the app records
    /// the filters its rows were found under, by the layer's own route.
    static func layerCapture(_ search: SearchRequest, within: HeldListRequest, hidden: Set<String>, for access: SpaceAccess,
                             services: UserDataServices, provider: ServedIndexProvider, resources: ServerResources,
                             meaning: MeaningSearchRoutes.MeaningEngine,
                             context: APIRequestContext) async throws -> (CorpusCapture, ServedIndex) {
        let store = services.store
        let run = try await context.whileClientConnected {
            try await SearchWithinRoutes.run(search, within: within, searcher: .of(access.space, in: store), provider: provider,
                                             resources: resources, engine: meaning)
        }
        let served = try await provider.served()
        var truncatedCorpus = false
        if let corpusId = search.workingCorpusId {
            let corpus = try await corpus(corpusId, of: access.space, in: store)
            if case .truncated = CorpusCaptureTruncation(wasTruncated: corpus.wasTruncatedAtCapture,
                                                          totalMatchCount: corpus.totalMatchCountAtCapture) {
                truncatedCorpus = true
            }
        }
        let narrowing = CorpusCapture.narrowing(ofRowsSignedBy: run.base.filterSignature, route: run.route,
                                                askedOf: run.disclosure?.filtersAskedOf, resources: resources.indexing)
        return (CorpusCapture(layer: run, reviewed: hidden, narrowing: narrowing, insideTruncatedCorpus: truncatedCorpus), served)
    }

    /// The capture of a search by meaning's list (PLAN's S27d), as the Mac's sheet saves the rows a Meaning run listed:
    /// the run, as the served index keeps it or as it is made now for `user`, inside the corpus it names, its rows less
    /// those Checklist Mode hides, with the filters that narrowed them and how many of the closest matches they were asked of.
    static func meaningCapture(_ search: SearchRequest, hidden: Set<String>, for access: SpaceAccess, services: UserDataServices,
                               provider: ServedIndexProvider, resources: ServerResources,
                               meaning: MeaningSearchRoutes.MeaningEngine,
                               context: APIRequestContext) async throws -> (CorpusCapture, ServedIndex) {
        let run = try await context.whileClientConnected {
            try await MeaningSearchRoutes.run(search, for: access.space, in: services.store, provider: provider, resources: resources,
                                              engine: meaning)
        }
        let served = try await provider.served()
        let narrowing = CorpusCapture.narrowing(ofRowsSignedBy: SearchScopeSignature.signature(for: run.parameters), route: .meaning,
                                                askedOf: run.outcome.disclosure.filtersAskedOf, resources: resources.indexing)
        return (CorpusCapture(meaning: run.outcome.results, reviewed: hidden, sourceQuery: run.question, narrowing: narrowing), served)
    }

    /// The user's corpora, the most recently captured first, as `CorporaIndexView` sorts them, one
    /// never captured last; a tie in the store's order.
    static func corpora(of space: SpaceID, in store: any UserDataStore) async throws -> [WorkingCorpusExport] {
        try await heldCorpora(of: space, in: store).map(\.corpus)
    }

    /// A corpus with its version, read with it.
    typealias Held = (corpus: WorkingCorpusExport, version: RecordVersion)

    /// The same, each with its version.
    static func heldCorpora(of space: SpaceID, in store: any UserDataStore) async throws -> [Held] {
        let rows = try await Blocking.run { try store.searchSets(.workingCorpora, of: space.id) }
        let corpora = try rows.map { (corpus: try read($0), version: $0.version) }
        return corpora.enumerated().sorted { a, b in
            let (x, y) = (a.element.corpus.capturedAt ?? .distantPast, b.element.corpus.capturedAt ?? .distantPast)
            return x != y ? x > y : a.offset < b.offset
        }.map(\.element)
    }

    /// The user's corpus `id`, or `CORPUS_NOT_FOUND`.
    static func corpus(_ id: String, of space: SpaceID, in store: any UserDataStore) async throws -> WorkingCorpusExport {
        try await heldCorpus(id, of: space, in: store).corpus
    }

    static func heldCorpus(_ id: String, of space: SpaceID, in store: any UserDataStore) async throws -> Held {
        guard let row = try await Blocking.run({ try store.searchSet(.workingCorpora, id: id, of: space.id) }) else { throw notFound(id) }
        return (try read(row), row.version)
    }

    static func read(_ row: ExportRow) throws -> WorkingCorpusExport {
        do {
            return try ResearchExport.corpus(ResearchExport.Fields("working_corpora", row))
        } catch let error as ResearchExportError {
            throw APIProblem(.internalServerError, code: "STORE_DAMAGED", detail: "The working corpus could not be read: \(error.description)")
        }
    }

    static func notFound(_ id: String) -> APIProblem {
        APIProblem(.notFound, code: "CORPUS_NOT_FOUND", detail: "You have no working corpus with the id \(id).")
    }

    /// The drill: `CorporaAxis.volumeSections(from:)`, a section a volume by id and a key that is no
    /// `volumeId/documentId` passed over, each section's documents by `CorporaAxis.ordered`, the day the
    /// index dates each by, then its volume's first day of coverage, then none last, and the documents of
    /// one day by number, 9 before 10 (the kit's `DocumentPlace`).
    static func detail(_ corpus: WorkingCorpusExport, version: RecordVersion, served: ServedIndex,
                       resources: ServerResources) async throws -> WorkingCorpusDetail {
        var byVolume: [String: [String]] = [:]
        for key in corpus.documentKeys {
            let parts = key.split(separator: "/", maxSplits: 1)
            guard parts.count == 2 else { continue }
            byVolume[String(parts[0]), default: []].append(String(parts[1]))
        }
        var sections: [WorkingCorpusDetail.Section] = []
        for volumeId in byVolume.keys.sorted() {
            let documentIds = byVolume[volumeId] ?? []
            let entry = resources.volume(volumeId)
            let indexed = served.indexedVolumeIds.contains(volumeId)
            var titles: [String: String] = [:]
            var dates: [String: String] = [:]
            if indexed {
                let wanted = Set(documentIds)
                for document in try await served.pipeline.documents(forVolume: volumeId) where wanted.contains(document.documentId) {
                    titles[document.documentId] = DocumentEntry(document, inIndex: true, dateISO: nil).displayTitle
                }
                dates = try await served.pipeline.datesByDocumentKey(documentIds.map { (volumeId: volumeId, documentId: $0) })
            }
            let earliest = entry?.dateRange.earliest
            func sortKey(_ id: String) -> String { dates["\(volumeId)/\(id)"] ?? earliest ?? "9999" }
            // Each document's day and place read once, before the sort: a section can hold thousands.
            typealias Placed = (id: String, date: String, place: DocumentPlace)
            let placed: [Placed] = documentIds.map { id in
                (id, sortKey(id), DocumentPlace(volumeId: volumeId, documentId: id))
            }
            let ordered = placed.sorted { (a: Placed, b: Placed) -> Bool in
                a.date == b.date ? a.place < b.place : a.date < b.date
            }
            sections.append(.init(volumeId: volumeId, title: entry?.displayTitle, indexed: indexed, documents: ordered.map {
                .init(volumeId: volumeId, documentId: $0.id, displayTitle: titles[$0.id], dateISO: dates["\(volumeId)/\($0.id)"])
            }))
        }
        return WorkingCorpusDetail(corpus: WorkingCorpus(corpus, served: served, version: version), sections: sections,
                                   coverage: Coverage(index: served.corpus, resources: resources))
    }
}
