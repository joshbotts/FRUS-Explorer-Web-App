// What the kit's assembly reads of a collection on this server (PLAN's S18e): the user's store and the
// served index, behind the kit's `CollectionContentDataSource` (upstream #1809), as the app's
// `CollectionContentResolver` reads SwiftData and `AppState`. The store's half is read once, before a
// resolve, as the export's records (`ResearchExport`), since the data source answers it on the main
// actor and at once; the index's half is the served stack's, read as the assembly asks, and none of
// it while no index is served, when the kit resolves bodies from the TEI and citations from the
// manifest alone. A document is taken from one pass of its volume, the reader's, which builds it as the
// app's parse of it alone does, and a section is parsed alone, as the app parses one, each kept for the
// next resolve (`CollectionDocumentParses`). What only an export does on the app, download its
// volumes, fetch its figures and generate its summaries, a server does not: its volumes and figures
// are the folder an administrator mounts, and it has no summarizer, so a summary only an export would
// generate is refused, as the app refuses one where Apple Intelligence is not, naming the documents
// that have none, with the app's reason (PLAN's S18f). A smart collection's documents are its saved
// search's results, run before the resolve as the app's preview runs them (`CollectionSmartSearch`).
// The export sheet's count of what an export prints reads the research alone, no document's text
// (`CollectionContentSource.readsText`), as the app's reads its store alone.
//
// A document's cross-references, for its "See also" line, are the kit's `CrossReferenceStore.outboundEdges`
// over the served index (upstream #1891, since S23c's pin move), which the app's resolver asks of its store.
// Since PLAN's S33b the resolve reads what step 2's blocks print as the app's resolver reads it (FRUS-Explorer#2059 to
// #2066): the references each document's notes make, with the page a page pass chose and what an open page names
// (`CrossReferenceStore.citedReferences(forDocuments:)`), which *Documents Cited, Not Included*, the See also line by
// page and a printed document's links read; the pages each document is printed on, which the Bibliography prints
// under its volume (`PageRangeStore.printedPages(forDocuments:inVolume:)`); the administrations' terms, which head the
// Chronology's documents; the editors' annotations, which the blocks' line of coverage reads; and the archival indexes
// a collection alone reads, the label tables and the scans with the three (`ArchivalIndexes.bundledForCollections`).
//
// App code mirrored here, held to its source by CollectionExportParityTests and CollectionFileParityTests:
// - `ZoteroJSONExporter.fetchTagsAndNotes`'s tags: the names of the document's own tags and of its
//   notes' tags, sorted;
// - `CollectionContentResolver.smartRefs(for:)`: the saved search run as it is stored, at the kit's
//   `SmartCollectionSnapshot.resultLimit`, with the kit's sentence when no index is open, the search is gone, or a tag
//   it filters by has been deleted and it finds nothing (`AppState.filtersByDeletedTag(_:in:)`);
// - `CollectionContentResolver`'s `TallySource`, what the export sheet's count reads (`readsText`);
// - the resolver's `citedReferences(for:)`, `printedPages(for:)`, `volumeAnnotations`, `administrationProfiles` and
//   `archivalIndexes`, and `ArchivalIndexes.bundledForCollections` (`ArchivalResolver+App.swift`), from PLAN's S33b, and
//   its `presidentialHandovers`, by which a document of a day the presidency changed is headed (PLAN's S38a);
// - `CollectionSelectedPassages.resolution(of:appState:in:)` (`CollectionSelectedPassages+App.swift`, L46): what a
//   document at Selected passages prints, for a row's chip and a document's settings, from PLAN's S33d.

import FRUSCoreKit
import FRUSLightCore
import FTS5Store
import Foundation

/// What a resolve reads of one user's store, read at one moment before it starts: the notes every
/// entry's note links resolve against, newest first, as the editor's `@Query(sort: \ResearchNote.lastModified,
/// order: .reverse)` lists them; and their highlights, summaries, tags and the tags' assignments, as
/// the export's records, in the order the store took them, which stands for SwiftData's unsorted
/// fetch, a document's summaries by `SummaryOrder.ranksAbove`.
struct CollectionResearch: Sendable {
    /// Every note, newest first: the fields the assembly reads, as the app's resolver gives them.
    var notes: [ResearchNoteExport]
    /// Each document's highlights, by `volumeId/documentId`.
    var highlights: [String: [DocumentHighlightExport]]
    /// Each document's summaries, headnote drafts among them, newest first, by `volumeId/documentId`.
    var summaries: [String: [GeneratedSummaryExport]]
    /// Every summary, by id: a headnote's chosen one, wherever it is.
    var summariesById: [UUID: GeneratedSummaryExport]
    var tags: [UserTagExport]
    var assignments: [DocumentTagAssignmentExport]
    /// The project the person works in, in the space, which an export's title page names where the
    /// collection asks and whose searches its method appendix lists in their own space: none in Global
    /// Context, or for an id that names no project, as the app's `activeProject` is none then.
    var activeProject: ProjectExport?

    /// What a resolve reads in `access`'s space, with the project its person works in there.
    static func read(for access: SpaceAccess, in store: any UserDataStore) async throws -> CollectionResearch {
        try await Blocking.run { try read(for: access.space, in: store, activeProject: try access.activeProjectId(in: store)) }
    }

    static func read(for space: SpaceID, in store: any UserDataStore, activeProject active: String?) throws -> CollectionResearch {
        let (notes, rows) = try (
            store.notes(for: space.id),
            store.researchRows(for: space.id, tables: ["highlights", "summaries", "tags", "tag_assignments", "projects"]))
        do {
            var research = CollectionResearch(
                notes: notes.compactMap { note in
                    // `noteValues(_:)`: its identity, its document, its text and its tags; the rest left empty.
                    UUID(uuidString: note.id).map {
                        ResearchNoteExport(id: $0, documentId: note.documentId, volumeId: note.volumeId, bodyText: note.bodyText,
                                           projectIds: [], userTagIds: note.userTagIds.compactMap(UUID.init(uuidString:)),
                                           selectedSummaryIds: [], linkedHighlightIds: [])
                    }
                },
                highlights: [:], summaries: [:], summariesById: [:],
                tags: try ResearchExport.records(rows, "tags", ResearchExport.tag),
                assignments: try ResearchExport.records(rows, "tag_assignments", ResearchExport.assignment),
                activeProject: try active.flatMap { id in
                    try ResearchExport.records(rows, "projects", ResearchExport.project).first { $0.id.uuidString == UserSearchText.uuidString(id) }
                })
            for highlight in try ResearchExport.records(rows, "highlights", ResearchExport.highlight) {
                research.highlights["\(highlight.volumeId)/\(highlight.documentId)", default: []].append(highlight)
            }
            for summary in try ResearchExport.records(rows, "summaries", ResearchExport.summary) {
                research.summaries["\(summary.volumeId)/\(summary.documentId)", default: []].append(summary)
                if research.summariesById[summary.id] == nil { research.summariesById[summary.id] = summary }
            }
            for key in research.summaries.keys { research.summaries[key]?.sort(by: Self.ranksAbove) }
            return research
        } catch let error as ResearchExportError {
            throw APIProblem(.internalServerError, code: "STORE_DAMAGED", detail: "The collection's research could not be read: \(error.description)")
        }
    }

    /// `SummaryOrder.ranksAbove` over the export's records.
    static func ranksAbove(_ a: GeneratedSummaryExport, _ b: GeneratedSummaryExport) -> Bool {
        SummaryOrder.ranksAbove(createdAt: (a.createdAt, b.createdAt), lastModified: (a.lastModified, b.lastModified),
                                ids: (a.id.uuidString, b.id.uuidString))
    }

    /// The names a document's Zotero item lists as its tags: `ZoteroJSONExporter.fetchTagsAndNotes`'s,
    /// the names of the tags assigned to it and of its notes' tags, each once, sorted.
    func zoteroTags(volumeId: String, documentId: String) -> [String] {
        let names = Dictionary(tags.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        var tagNames = Set<String>()
        for assignment in assignments where assignment.volumeId == volumeId && assignment.documentId == documentId {
            if let name = names[assignment.tagId] { tagNames.insert(name) }
        }
        for note in notes where note.volumeId == volumeId && note.documentId == documentId {
            for tagId in note.userTagIds {
                if let name = names[tagId] { tagNames.insert(name) }
            }
        }
        return tagNames.sorted()
    }
}

/// The kit's data source for one resolve of one user's collection: the user's research as read before
/// it, and the library: the manifest, the served index when there is one, the TEI folder's documents,
/// its figures' folders and the app's archival indexes.
///
/// `holdsSummaryPrompt(_:)` is left at the kit's default, that every prompt is held. The store has the reader's own
/// prompts alone, from an import, since a research export leaves the app's standard ones out; so a prompt it lacks is
/// most often a standard one, and "The app can’t find … which may have been deleted" would be untrue of it. An export
/// stops where a summary is missing all the same, naming its document (`SummariesNotStored`).
@MainActor
struct CollectionContentSource: CollectionContentDataSource {
    let research: CollectionResearch
    /// The served index, or nil while none is.
    let served: ServedIndex?
    let resources: ServerResources
    let parses: CollectionDocumentParses
    /// The resolve's documents, by volume, each volume's read in one pass when the first is asked for.
    let batch: CollectionDocumentBatch
    /// A smart collection's results, its saved search run before the resolve; none for another.
    var smartRefs: [SmartCollectionDocumentRef]?
    /// Whether a document's text is read. The export sheet's count (`CollectionExportRoutes.sentences(for:…)`) reads none:
    /// how each document prints is in the collection and the research, so no volume is parsed to say it, as the app's
    /// `TallySource` parses none.
    var readsText = true

    var manifestEntries: [VolumeManifestEntry] { resources.manifest }

    var indexingPipeline: IndexingPipeline? { served?.pipeline }

    func documentAST(volumeId: String, documentId: String) async -> FRUSDocumentAST? {
        guard readsText else { return nil }
        return await batch.document(volumeId: volumeId, documentId: documentId, from: parses)
    }

    func crossReferenceTargets(volumeId: String, documentId: String) async -> [(volumeId: String, documentId: String)]? {
        guard let served else { return nil }
        // As the app's resolver asks its store, the kit's since S23c's pin move: an edge that cannot be read
        // is none.
        let edges = (try? await served.crossReferences.outboundEdges(forDocumentId: documentId, volumeId: volumeId)) ?? []
        return edges.map { (volumeId: $0.targetVolumeId, documentId: $0.targetDocumentId) }
    }

    /// The references the documents' notes make, as the app's resolver reads them (L51, L68): none without a served
    /// index, as the app's are none without a store, and none read after a refusal, where the store throws.
    func citedReferences(for documents: [(volumeId: String, documentId: String)]) async -> [CitedReference]? {
        guard let served else { return nil }
        return (try? await served.crossReferences.citedReferences(forDocuments: documents)) ?? []
    }

    var personMentionStore: PersonMentionStore? { served?.persons }

    /// `ArchivalIndexes.bundledForCollections` (L54): the three with the label tables and the scans.
    var archivalIndexes: ArchivalIndexes { resources.collectionArchivalIndexes }

    /// `VolumeAnnotationsStore.shared` (L50): the editors' annotations, which the blocks' line of coverage reads.
    var volumeAnnotations: VolumeAnnotationsIndex? { resources.volumeAnnotations?.index }

    /// The pages each document is printed on (L54), keyed `volumeId/documentId`, read a volume at a time from the served
    /// index, as the app's resolver reads its `PageRangeStore`; none without a served index.
    func printedPages(for documents: [(volumeId: String, documentId: String)]) async -> [String: ClosedRange<Int>] {
        guard let served else { return [:] }
        var pages: [String: ClosedRange<Int>] = [:]
        for (volumeId, members) in Dictionary(grouping: documents, by: \.volumeId) {
            let found = await served.pages.printedPages(forDocuments: members.map(\.documentId), inVolume: volumeId)
            for (documentId, range) in found { pages["\(volumeId)/\(documentId)"] = range }
        }
        return pages
    }

    /// `AdministrationProfilesStore`'s index (L54), whose terms head the Chronology's documents.
    var administrationProfiles: AdministrationProfilesIndex? { resources.administrationProfiles }

    /// `PresidentialHandoversStore`'s index (L168), which puts a document of a day the presidency changed under the
    /// president in office when it was written.
    var presidentialHandovers: PresidentialHandovers? { resources.presidentialHandovers }

    func highlights(volumeId: String, documentId: String) -> [DocumentHighlightExport] {
        research.highlights["\(volumeId)/\(documentId)"] ?? []
    }

    func summary(id: UUID) -> GeneratedSummaryExport? { research.summariesById[id] }

    func headnoteSummaries(volumeId: String, documentId: String) -> [GeneratedSummaryExport] {
        // A record with no flag, from a file before format 7, is the model's default: no draft.
        (research.summaries["\(volumeId)/\(documentId)"] ?? []).filter { $0.isHeadnoteDraft != true }
    }

    func summary(volumeId: String, documentId: String, promptId: UUID) -> GeneratedSummaryExport? {
        research.summaries["\(volumeId)/\(documentId)"]?.first { $0.promptId == promptId }
    }

    func zoteroTags(volumeId: String, documentId: String) -> [String] {
        research.zoteroTags(volumeId: volumeId, documentId: documentId)
    }

    func userTags() -> [UserTagExport] { research.tags }

    func tagAssignments() -> [DocumentTagAssignmentExport] { research.assignments }

    /// The saved search's results the route ran before the resolve, so that the batch reads each of their
    /// volumes once; a smart collection resolved without them has lost its search.
    func smartDocumentRefs() async throws -> [SmartCollectionDocumentRef] {
        guard let smartRefs else { throw CollectionResolveError.savedSearchMissing }
        return smartRefs
    }

    /// Nothing to download: the server's volumes are the folder it is given.
    func prepareVolumesForExport(_ volumeIds: Set<String>) async {}

    /// Nothing to fetch: a figure the folder lacks prints its placeholder.
    func fetchAbsentFigureImages(_ images: [FigureImageName]) async {}

    /// The summaries the app's `resolveSummaries` takes: each document once, its summary stored under the
    /// prompt read first, which prints on any device since FRUS-Explorer#2049 (L35); and, since this server
    /// writes none, the documents with none refused together (`SummariesNotStored`) with the app's reason,
    /// where the app would write them with Apple Intelligence, which it asks for, and the prompt's record,
    /// only then. Each answer is the summary's record, whose format the document prints, a structured
    /// summary as its fields, as the kit asks since #1824.
    func generateSummaries(for documents: [CollectionExportDocument], promptId: UUID,
                           bodyTexts: [String: String]) async throws -> [String: GeneratedSummaryExport] {
        var result: [String: GeneratedSummaryExport] = [:]
        var missing: [CollectionExportDocument] = []
        var seen = Set<String>()
        for document in documents {
            let key = "\(document.volumeId)/\(document.documentId)"
            guard seen.insert(key).inserted else { continue }
            if let stored = summary(volumeId: document.volumeId, documentId: document.documentId, promptId: promptId),
               !stored.responseText.isEmpty {
                result[key] = stored
            } else {
                missing.append(document)
            }
        }
        guard missing.isEmpty else { throw SummariesNotStored(documents: missing) }
        return result
    }
}

extension ServerResources {
    /// `ArchivalIndexes.bundledForCollections`, app code (L54): `archivalIndexes` with the four files a collection's
    /// Sources & Archives block reads besides, the two class label tables, which say a central file's class in words,
    /// and the digitized ranges and roll scans, which give a document's row its scan. Only a collection's resolve asks
    /// for them, so the Archives Visit packet and Source Explorer, which read the three, decode none of them. Each is
    /// decoded once, by the store that holds it, and none for a file missing or malformed.
    var collectionArchivalIndexes: ArchivalIndexes {
        var indexes = archivalIndexes
        indexes.decimalClassLabels = bundledAnalytics.decimalLabels.value(in: directory)
        indexes.subjectNumericLabels = bundledAnalytics.subjectNumericLabels.value(in: directory)
        indexes.digitizedRanges = sourceExplorer(\.digitizedRanges)
        indexes.rollScans = sourceExplorer(\.rollScans)
        return indexes
    }
}

/// Summary only's refusal (PLAN's S18f): documents at that depth with no summary stored under their
/// prompt, which the app generates on demand with Apple Intelligence and this server cannot, in the
/// order the kit asked for them.
struct SummariesNotStored: Error {
    let documents: [CollectionExportDocument]

    /// `composition.summaryPrompt.hint`, the app's reason a summary must be generated, which it says
    /// beside the Summary prompt picker.
    static let appsReason = "Summaries are generated on demand for documents that don’t already have one for this prompt. Requires Apple Intelligence."

    /// The refusal: the documents by their titles, then the app's reason.
    var detail: String {
        "\(Self.naming(documents.map(\.title))) \(documents.count == 1 ? "has" : "have") no summary stored for this prompt. \(Self.appsReason)"
    }

    /// Documents by their names, three at most, and how many others there are, as a list (the kit's
    /// `SemanticMapPlateScope.quotedList(_:locale:)`).
    static func naming(_ names: [String]) -> String {
        let quoted = names.prefix(3).map { "“\($0)”" }
        let others = names.count - quoted.count
        return SemanticMapPlateScope.quotedList(
            others == 0 ? quoted : quoted + ["\(grouped(others)) other \(others == 1 ? "document" : "documents")"],
            locale: SearchItem.locale)
    }
}

/// A smart collection's saved search, run as the app's resolver runs it for the preview, an export and
/// a snapshot (`CollectionContentResolver.smartRefs(for:)`, `snapshotSmartCollection(_:)`): its
/// parameters as they are stored, with the gates they carry and their person as the index numbers people
/// now (`SearchPerson`), through the user's search over the served index, at the kit's
/// `SmartCollectionSnapshot.resultLimit`, 1,000, which is a smart collection's own since the app's Search
/// lists 15,000.
enum CollectionSmartSearch {
    /// The results in relevance order, each its place among them; none for a collection with no saved
    /// search. The kit's sentences while no index is served, which the app says before its search
    /// service opens, for a saved search the user no longer has, and for one that finds nothing because
    /// a tag it filters by has been deleted; an index being installed is the 503 a search answers then.
    static func refs(of collection: CollectionExport, for space: SpaceID, in store: any UserDataStore,
                     provider: ServedIndexProvider) async throws -> [SmartCollectionDocumentRef] {
        guard let searchId = collection.savedSearchId else { return [] }
        guard let served = try await provider.servedIfReady() else { throw CollectionResolveError.searchServiceUnavailable }
        let saved: SavedSearchExport
        do {
            saved = try await SavedSearchRoutes.savedSearch(searchId.uuidString, of: space, in: store)
        } catch let problem as APIProblem where problem.code == "SAVED_SEARCH_NOT_FOUND" {
            throw CollectionResolveError.savedSearchMissing
        }
        let mark = try await Blocking.run { try store.searchMark() }
        let search = try served.search(for: SearchUser(space: space, mark: mark))
        do {
            let refs = try await SearchPerson.running(saved.parameters, among: served.persons) { person in
                try await SmartCollectionSnapshot.documentRefs(parameters: person.parameters, searchService: search.service)
            }
            if refs.isEmpty, try await filtersByDeletedTag(saved.parameters.userTagIds, of: space, in: store) {
                throw CollectionResolveError.savedSearchTagDeleted
            }
            return refs
        } catch let error as FTS5Error {
            // A saved search that cannot run, as one left with no terms, is the collection's conflict, in the search's words.
            let refusal = SearchRoutes.refusal(error, for: saved.parameters)
            guard let problem = refusal as? APIProblem else { throw refusal }
            throw APIProblem(.conflict, code: problem.code, detail: problem.detail, searchError: problem.searchError)
        }
    }

    /// `AppState.filtersByDeletedTag(_:in:)` (L174): whether a search filters by a tag `space` no longer has, which every
    /// document would have to carry. The app asks once iCloud has brought every tag; a server's store always holds them
    /// all.
    static func filtersByDeletedTag(_ tagIds: [String], of space: SpaceID, in store: any UserDataStore) async throws -> Bool {
        let asked = Set(tagIds.compactMap(UUID.init(uuidString:)))
        guard !asked.isEmpty else { return false }
        let held = try await Blocking.run { try store.tags(of: space.id).compactMap { UUID(uuidString: $0.id) } }
        return !asked.subtracting(held).isEmpty
    }
}

/// The documents of one resolve: those its document entries name, by volume, and the parses of each
/// volume's, asked of `CollectionDocumentParses` all at once when the assembly first asks for one of
/// them, and kept for the rest of the resolve.
@MainActor
final class CollectionDocumentBatch {
    /// Each volume's documents the resolve's document entries name.
    let wanted: [String: Set<String>]
    private var parsed: [String: [String: FRUSDocumentAST]] = [:]

    init(_ entries: [CollectionContentAssembly.Entry]) {
        var wanted: [String: Set<String>] = [:]
        for entry in entries where entry.kind == .document && !entry.volumeId.isEmpty && !entry.documentId.isEmpty {
            wanted[entry.volumeId, default: []].insert(entry.documentId)
        }
        self.wanted = wanted
    }

    func document(volumeId: String, documentId: String, from parses: CollectionDocumentParses) async -> FRUSDocumentAST? {
        if let held = parsed[volumeId], wanted[volumeId]?.contains(documentId) == true { return held[documentId] }
        let documents = await parses.documents(volumeId: volumeId, documentIds: (wanted[volumeId] ?? []).union([documentId]))
        parsed[volumeId, default: [:]].merge(documents) { _, new in new }
        return documents[documentId]
    }
}

/// What a document entry prints at Selected passages (L46), read as the app's editor reads it for a row's chip and a
/// document's settings (`CollectionSelectedPassages.resolution(of:appState:in:)`), which say what an export of it prints
/// and leaves out (the owner's answers 3 and 4).
enum CollectionPassagesRead {
    /// What `entry`, a document at Selected passages, prints, as its export resolves it.
    ///
    /// A document whose passages were all made against the text the served index holds now (its revision row's
    /// `bodyHash`, which is its `renderingVersion`) prints each where it was, so nothing is parsed to say so. One with a
    /// passage made against another text, or brought by a collection file, is read through the document's parse, as its
    /// export reads it (`CollectionDocumentParses`), with the indexed text the excerpt check reads for a file's. A
    /// document whose volume the server does not hold is placed nowhere, as the app's is when its volume is not on the
    /// device, and its export prints its citation.
    ///
    /// - Parameters:
    ///   - entry: A document entry.
    ///   - highlights: Its document's highlights.
    ///   - served: The served index, or nil while none is.
    ///   - parses: The parses an export reads.
    /// - Returns: The resolution.
    static func resolution(of entry: CollectionEntryExport, highlights: [DocumentHighlightExport], served: ServedIndex?,
                           parses: CollectionDocumentParses) async -> CollectionSelectedPassages.Resolution {
        let (vid, did) = (entry.volumeId, entry.documentId)
        let selected = entry.selectedHighlightIds ?? []
        let imported = CollectionSelectedPassages.importedPassages(inEntryText: entry.text)
        let (passages, origin) = CollectionSelectedPassages.candidates(highlights: highlights, selectedHighlightIds: selected,
                                                                       imported: imported)
        guard !passages.isEmpty else {
            return CollectionSelectedPassages.Resolution(origin: origin, offered: 0, printed: 0, notFound: 0, placed: true)
        }
        if origin != .collectionFile, let pipeline = served?.pipeline,
           let revision = try? await pipeline.documentRevision(volumeId: vid, documentId: did),
           !revision.bodyHash.isEmpty, passages.allSatisfy({ $0.renderingVersion == revision.bodyHash }) {
            return CollectionSelectedPassages.Resolution(origin: origin, offered: passages.count, printed: passages.count,
                                                         notFound: 0, placed: true)
        }
        var model: FRUSDocumentRenderModel?
        if let ast = await parses.documents(volumeId: vid, documentIds: [did])[did] {
            var converter = ASTToRenderNodeConverter(volumeId: vid)
            model = converter.convert(ast)
        }
        var body: String?
        if origin == .collectionFile, let pipeline = served?.pipeline {
            body = try? await pipeline.fetchDocumentBodyText(volumeId: vid, documentId: did)
        }
        return CollectionSelectedPassages.resolve(highlights: highlights, selectedHighlightIds: selected, imported: imported,
                                                  model: model, bodyText: body).resolution
    }
}

/// The documents collections resolve, parsed as the app's resolver has them parsed, and the most
/// recent kept, as its `DocumentASTCache` keeps them, so a preview resolved again after an edit parses
/// nothing again. A `<div type="document">` is taken from one pass of its volume, the reader's own
/// (`ReaderService`), which builds each document as the parser builds one asked for alone, since the
/// page breaks a container leaves go to the next section, never to a document (`finishParse()`), and
/// which the app's reader caches for its exports to read too (`parseDocumentWindow`); anything else, a
/// section or a division of front matter, which that pass gives the breaks it carries, is parsed alone,
/// as the app parses one its cache misses (`FRUSDocumentParser.parseDocument`). So the cost of a
/// collection is a pass of each of its volumes, never one for each document. A volume whose file
/// changes, by size or modification time, is read again. Only a manifest volume's file is opened, so
/// nothing a store holds is joined into a path.
actor CollectionDocumentParses {
    let reader: ReaderService
    let resources: ServerResources
    /// How many documents are kept: more than the preview's 20, as the app keeps its cap under its
    /// cache's 24, and more than most collections hold, so one resolved again finds its documents here.
    let capacity: Int
    private var held: [String: (signature: ReaderService.FileSignature, ast: FRUSDocumentAST?)] = [:]
    /// Keys of `held`, least recently used first.
    private var recency: [String] = []
    /// How many divisions have been parsed alone, and how many volumes asked of the reader, for the tests.
    private(set) var parseCount = 0
    private(set) var volumeCount = 0

    init(reader: ReaderService, resources: ServerResources, capacity: Int = 256) {
        self.reader = reader
        self.resources = resources
        self.capacity = max(1, capacity)
    }

    /// The parses of a volume's `documentIds` that are there: none when the volume is not in the
    /// manifest or the folder, or holds no such division, or will not parse, which the preview shows as
    /// its citation card, as the app's shows a volume not downloaded.
    func documents(volumeId: String, documentIds: Set<String>) async -> [String: FRUSDocumentAST] {
        guard resources.volume(volumeId) != nil, let url = ReaderService.teiFile(for: volumeId, in: reader.volumesDirectory) else {
            return [:]
        }
        let signature = ReaderService.signature(of: url)
        var found: [String: FRUSDocumentAST] = [:]
        var missing: [String] = []
        for id in documentIds.sorted() {
            if let kept = held[Self.key(volumeId, id)], kept.signature == signature {
                touch(Self.key(volumeId, id))
                if let ast = kept.ast { found[id] = ast }
            } else {
                missing.append(id)
            }
        }
        guard !missing.isEmpty else { return found }
        volumeCount += 1
        let pass = try? await reader.volume(volumeId)
        let divisions = pass.map { Set($0.structure.flatMap(Self.documentIds)) } ?? []
        for id in missing {
            let ast: FRUSDocumentAST?
            if let pass, pass.signature == signature, divisions.contains(id) {
                ast = pass.documents[id]
            } else {
                parseCount += 1
                ast = try? await FRUSDocumentParser().parseDocument(documentId: id, volumeURL: url)
            }
            held[Self.key(volumeId, id)] = (signature, ast)
            touch(Self.key(volumeId, id))
            if let ast { found[id] = ast }
        }
        while recency.count > capacity { held[recency.removeFirst()] = nil }
        return found
    }

    /// The ids of the `<div type="document">`s a section holds, and those of its sections.
    private static func documentIds(_ section: VolumeSection) -> [String] {
        section.documentIds + section.subsections.flatMap(documentIds)
    }

    private static func key(_ volumeId: String, _ documentId: String) -> String { "\(volumeId)/\(documentId)" }

    private func touch(_ key: String) {
        recency.removeAll { $0 == key }
        recency.append(key)
    }
}

/// The figure images an export embeds, from the TEI folder's `<volumeId>.figures/`, where the reader
/// serves them from and FRUS Explorer keeps them: the app's `FigureImageStore`, for a manifest volume's
/// images only. One the folder lacks prints its placeholder.
struct ServedFigureImages: FigureImageSource {
    let volumesDirectory: URL
    let resources: ServerResources

    func data(for image: FigureImageName) -> Data? {
        guard let volumeId = image.volumeId, resources.volume(volumeId) != nil, let file = image.fileName,
              FRUSURLScheme.isSafeComponent(volumeId), FRUSURLScheme.isSafeComponent(file),
              let url = ReaderRoutes.figureFile(volumeId: volumeId, file: file, in: volumesDirectory) else { return nil }
        return try? Data(contentsOf: url, options: .mappedIfSafe)
    }
}
