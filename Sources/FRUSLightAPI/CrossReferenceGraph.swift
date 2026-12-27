// The cross-reference graph (PLAN's S23e): a document's graph as the app's graph view draws it, built by
// the kit's store and display half (FRUS-Explorer#1891) over the served index and the server's data
// files, in the order the app's `CrossReferenceGraphViewModel` calls them:
// - `loadGraph`: the store's `expandedGraph` at the degree the reader chose, or, while they have chosen
//   none, at one hop, widened to two when that graph is sparse and the wider one adds edges
//   (`widensSparseGraph`, `keepsWidenedGraph`); then the corpus-wide connection counts the app sizes its
//   nodes by (`connectionCounts`) and the unprinted units and central-file classes the graph's documents
//   point at (`loadUnprintedUnits`: the pipeline's `externalCitations`, the kit's `unitNodes` over the
//   bundled collection authority);
// - `rebuildDisplay`: the display build with its volume clusters, each volume named as the reader names one
//   ("FRUS, 1969–1976, vol. I"), the units attached to the documents it kept, the date labels and values, and
//   the default layout, the timeline whenever the graph can be drawn as one;
// - `rerunLayout`: the timeline's date clusters and layout, at the canvas size the browser names.
// Every computation is the kit's, compiled from the submodule; that order, and the view's few rules the
// answer carries (a node's label, `makeEntry`'s test of what opens), are mirrored and held to the app's
// source by `CrossReferenceGraphParityTests`. The network layout is the browser's, as it is the app's
// view's, and the reference list's sections are in the kit's order (`precedesInReferenceList`).
//
// Since S12d's pin move, to `1.0-release`, the kit's own graph serves where S23e worked around two of its
// behaviours (FRUS-Explorer#1934): a graph at two or three hops names the undownloaded volumes that cite the
// document (#1892), and the timeline lays out at any width the request asks (#1893).
//
// Since PLAN's S34c the graph is saved as the app's Save As menu saves it (FRUS-Explorer#2037, L42): every document it
// holds as drawn, by the kit's rule (`CrossReferenceGraphDisplay.capture(nodes:edges:graph:dateValues:dateWindow:)`)
// over the graph as built for the same request, its pages left out and counted, and a range brushed on the timeline
// honoured; as a working corpus, with the question before it, or as the seeds of an Archives Visit, through the plan
// picker, whose basis says first how much a visit of them lists on this server (`CrossReferenceGraphVisitPreview`). The
// kit writes a brushed range's two days in the process's locale, World English on Linux, and the server writes them
// again in US English (`relabelled(_:_:)`). Where the server keeps user data, each taking the graph's own query:
//   GET  /api/v1/me/volumes/{v}/documents/{d}/graph/working-corpus    the question, or the kit's sentence in its place
//   POST /api/v1/me/volumes/{v}/documents/{d}/graph/working-corpus    the save
//   GET  /api/v1/me/volumes/{v}/documents/{d}/graph/visit-documents   the visit's seeds, the picker's basis and name

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

/// A document's cross-reference graph, as the app's graph view draws it.
public struct DocumentGraph: Codable, Equatable, Sendable, ResponseEncodable {
    public var volumeId: String
    public var documentId: String
    /// The central node's key, `volumeId/documentId`.
    public var centralKey: String
    /// The document as the page's title names it beside *Cross-References*, "1961-63 v5 · Doc 10" (PLAN's S42d).
    public var subtitle: String
    /// The hops the reader chose, or nil while they have chosen none.
    public var chosenDegree: Int?
    /// The hops the graph was loaded at: the reader's choice, else one, or two when a sparse graph was widened.
    public var degree: Int
    /// Whether a sparse graph was widened to two hops, the app's "Few direct references, so this shows 2 hops".
    public var widened: Bool
    /// The layout the reader chose, `timeline` or `network`, or nil while they have chosen none.
    public var chosenLayout: String?
    /// The layout drawn: the timeline when it is chosen, or chosen by default, and the graph can be drawn as one.
    public var layout: String
    /// Whether the graph can be drawn as a timeline (`isTimelineEligible`), which the layout picker needs.
    public var timelineEligible: Bool
    /// Whether a volume this server does not serve cites the document.
    public var hasUndownloadedSources: Bool
    /// Those volumes, sorted: the loaded graph's, as the app's banner reads them, at any degree.
    public var undownloadedCitingVolumeIds: [String]
    /// How many of the document's citing documents are in those volumes: the app's banner's first figure.
    public var undownloadedCitingCount: Int
    /// The volume clusters the reader expanded, as asked.
    public var expandedClusters: [String]
    /// The display build's nodes with the archival nodes after them (`attachingUnits`), in its order: what
    /// the network draws and the reference list lists.
    public var nodes: [Node]
    /// Their edges, one for each pair of documents, aggregated as the kit aggregates them.
    public var edges: [Edge]
    /// The reference list's sections, each in the kit's order (`precedesInReferenceList`).
    public var referenceList: ReferenceList
    /// The timeline, when it is the layout drawn, laid out at the canvas size the request named.
    public var timeline: Timeline?

    /// A node of the graph (`DisplayNode`).
    public struct Node: Codable, Equatable, Sendable {
        /// Its key: `volumeId/documentId` for a document or a page, else the cluster's, unit's or class's own.
        public var id: String
        /// `central`, `inbound`, `outbound`, `extended`, `clusterInbound`, `clusterOutbound`, `dateCluster`,
        /// `unit` or `centralFileClass`.
        public var kind: String
        /// Its hops from the central document: 0 for it, 1 for its direct references, 2 or 3 for further ones.
        public var degree: Int
        /// Whether this server serves its volume; true for an archival node, which has none.
        public var isDownloaded: Bool
        /// What a screen reader hears for it, the kit's `accessibilityLabel`.
        public var label: String
        /// Its first label line on the canvas, as the app's view writes it, or nil for none.
        public var title: String?
        /// Its row in the reference list, the kit's `DocumentHeaderDisplay.numberedRow` of its header, or its
        /// key for none, and its number: the title less the number it prints, and the number beside it.
        public var rowTitle: String
        public var rowNumber: String?
        /// Its date as the canvas labels it (`buildDateLabels`), or nil.
        public var dateLabel: String?
        /// Its date as the timeline places it (`buildDateValues`): seconds since 2001, or nil.
        public var dateValue: Double?
        /// Its volume: the document's, the cluster's, or nil for an archival node; and the volume's name, "FRUS, 1961–1963,
        /// vol. V", which the page shows in place of its file's (FRUS-Explorer#2384; PLAN's S42d).
        public var volumeId: String?
        public var volumeName: String?
        /// The document or page it stands for, or nil for a cluster or an archival node.
        public var documentId: String?
        /// Whether it is a page of a volume rather than a document (`isPageNode`), which opens nothing.
        public var isPageNode: Bool
        /// Whether the reader can open its document, the app's `makeEntry` (a header and no cited page) and
        /// its volume served.
        public var opens: Bool
        public var header: String?
        public var dateline: String?
        public var documentNumber: String?
        /// The page it names, for a page node.
        public var citedPage: Int?
        /// How a node the index holds no row for is dated: `pageIndex`, `pageMap` or `volume`.
        public var dating: String?
        /// The documents a volume or date cluster stands for.
        public var count: Int?
        /// A date cluster's period, "Jun 1967".
        public var period: String?
        /// The keys of the documents a date cluster stands for.
        public var members: [String]?
        /// A unit's collection record and its name.
        public var collectionId: String?
        public var name: String?
        /// A central-file class's number, and its gloss, which the kit leaves out (`classGloss`).
        public var classKey: String?
        public var gloss: String?
        /// Its references across the corpus's index (`connectionCounts`), which the app sizes it by.
        public var connectionCount: Int?
    }

    /// An edge (`DisplayEdge`): every reference from one node to another, aggregated.
    public struct Edge: Codable, Equatable, Sendable {
        /// `source->target`.
        public var id: String
        public var source: String
        public var target: String
        /// `editorialNote` when every reference it aggregates is one, else `footnote`.
        public var referenceType: String
        /// The text of each note that held a reference, in order.
        public var contexts: [String]
        public var referenceCount: Int
        public var degree: Int
    }

    /// The reference list's sections, by node key: the documents and volume clusters citing the document,
    /// those it cites, and those further hops out.
    public struct ReferenceList: Codable, Equatable, Sendable {
        public var inbound: [String]
        public var outbound: [String]
        public var extended: [String]
    }

    /// The timeline the kit lays out (`dateClusteredDisplay`, `timelineLayout`).
    public struct Timeline: Codable, Equatable, Sendable {
        /// The canvas it was laid out on, in points, as asked.
        public var width: Double
        public var height: Double
        /// The nodes drawn, in the clustered display's order: the nodes of `nodes` no date cluster holds,
        /// then the date clusters.
        public var visible: [String]
        /// The date clusters, whose members are left out of `visible`.
        public var dateClusters: [Node]
        /// The clustered display's edges, an edge to a member of a date cluster drawn to the cluster; nil when no
        /// date cluster formed, and the display's own `edges` are drawn.
        public var edges: [Edge]?
        /// Each node's place on the canvas; a dated node outside the brushed window has none.
        public var positions: [String: Point]
        /// The date axis's ticks, its height, where its line ends, short of the Undated band however many columns
        /// it takes (`axisEndX`, FRUS-Explorer#2182), and whether the band holds any node.
        public var ticks: [Tick]
        public var axisY: Double
        public var axisEndX: Double
        public var hasParkedNodes: Bool
        /// The dates of the graph's dated nodes, the earliest and the latest (`timelineFullDateRange`), or nil
        /// when they span no time.
        public var fullRange: Span?
        /// The window the request brushed, or nil for the whole range.
        public var domain: Span?
        /// The date clusters the reader expanded, as asked.
        public var expandedDateClusters: [String]
    }

    public struct Point: Codable, Equatable, Sendable {
        public var x: Double
        public var y: Double
    }

    public struct Tick: Codable, Equatable, Sendable {
        public var x: Double
        public var label: String
    }

    /// A span of dates, in seconds since 2001.
    public struct Span: Codable, Equatable, Sendable {
        public var from: Double
        public var to: Double
    }
}

/// What the graph's Archives Visit… adds (PLAN's S34c), as the app's `addToArchivesVisit()` opens the plan picker over it:
/// every document the graph holds as drawn, the seeds, whose two halves the picker turns on; the line that says first how
/// much a visit of them lists, the picker's basis; and the name a plan made from them takes. Or, where the graph holds no
/// document to add, the kit's sentence in their place.
public struct GraphVisitDocuments: Codable, Equatable, Sendable, ResponseEncodable {
    /// The kit's sentence where the brushed range leaves no document (`CrossReferenceGraphCapture.nothingToSave`).
    public var refusal: String?
    public var documents: [VisitSeedDocuments.Document] = []
    /// From where the documents come, and what a visit of them lists on this server (`visitBasis(documentLabel:preview:locale:)`).
    public var basis: String?
    /// The name a plan made from them takes (`visitName(documentLabel:)`).
    public var suggestedName: String?
}

/// What a request asks of a graph, as the app's view model holds it as state: the degree and layout the
/// reader picked, the clusters they expanded, the canvas's size and the brushed window.
struct GraphRequest: Sendable, Equatable {
    var chosenDegree: Int?
    var chosenLayout: GraphLayoutMode?
    var expandedClusters: [String] = []
    var expandedDateClusters: [String] = []
    var width: Double = Double(CrossReferenceGraphRoutes.defaultWidth)
    var height: Double = Double(CrossReferenceGraphRoutes.defaultHeight)
    var domain: ClosedRange<TimeInterval>?
}

enum CrossReferenceGraphRoutes {
    /// The canvas a request that names none is laid out on, in points.
    static let defaultWidth = 960
    static let defaultHeight = 560
    /// The widest and tallest canvas laid out: the timeline's lanes grow with the height.
    static let maximumSide = 4_096
    /// The most expanded clusters, of either kind, a request names, and the longest key.
    static let maximumExpanded = 512
    static let maximumKeyLength = 1_024
    /// The furthest a brushed window may reach from 2001, in seconds: about 3,170 years either way, past every date
    /// the corpus prints. The app's brush lies inside the graph's own dates; a window far outside the calendar's
    /// range would have the kit's ticks walk it day by day.
    static let farthestWindow = 1e11
    /// What a graph's request may ask, which the graph's saves take too.
    static let parameters: Set<String> = ["degree", "layout", "expand", "expandDates", "width", "height", "from", "to"]

    static func add(to router: Router<APIRequestContext>, provider: ServedIndexProvider, resources: ServerResources,
                    userData: UserDataServices? = nil) {
        router.get("/api/v1/volumes/:volumeId/documents/:documentId/graph") { request, context -> DocumentGraph in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters)
            let volumeId = try context.parameters.require("volumeId")
            let documentId = try context.parameters.require("documentId")
            guard resources.volume(volumeId) != nil else { throw APIProblem.volumeNotFound(volumeId) }
            guard documentId.utf8.count <= 256, FRUSURLScheme.isSafeComponent(documentId) else {
                throw APIProblem.invalidParameter("documentId", "\(documentId) is not a document's id.")
            }
            let asked = try graphRequest(query)
            let served = try await provider.served()
            let authority = try await Blocking.run { resources.collectionAuthority }
            // The stack is held until the graph is built, so that a job waits for it before it writes (PLAN's S21d).
            let graph = try await graph(volumeId: volumeId, documentId: documentId, request: asked, store: served.crossReferences,
                                        pipeline: served.pipeline, downloaded: served.indexedVolumeIds, authority: authority,
                                        volumeName: { GraphNames.volume($0, resources: resources) },
                                        subtitle: { number in
                                            GraphNames.document(volumeId: volumeId, documentId: documentId, number: number,
                                                                resources: resources)
                                        })
            withExtendedLifetime(served) {}
            return graph
        }

        // The graph's two saves (PLAN's S34c, FRUS-Explorer#2037), where the server keeps user data: every document the
        // graph holds as the same query draws it, as a working corpus, with the question before it, or as the seeds of an
        // Archives Visit, which the browser adds through the plan picker's routes.
        guard let services = userData else { return }
        // Under the person's own space and a team's (PLAN's S38c).
        for me in SpaceGroups.groups(router, services: services) {
            me.get("volumes/:volumeId/documents/:documentId/graph/working-corpus") { request, context -> CorpusDerivation in
                let query = try FormQuery(request.uri.query)
                try query.refuseUnknown(parameters.union(["timeZone"]))
                _ = try context.requireAccess()
                let timeZone = try AnalyticsFigures.timeZone(query)
                let (saved, served) = try await savable(context, query, provider: provider, resources: resources)
                defer { withExtendedLifetime(served) {} }
                guard let saved else { return CorpusDerivation(refusal: CrossReferenceGraphCapture.nothingToSave) }
                // The pages left out are said before the save (`saveAsWorkingCorpus()`).
                return WorkingCorpusRoutes.question(
                    corpus(saved.capture, label: saved.label, at: UserStoreDate.rounded(services.now()), in: timeZone),
                    notes: saved.capture.pagesNote(locale: SearchItem.locale).map { [$0] } ?? [], served: served)
            }
            me.post("volumes/:volumeId/documents/:documentId/graph/working-corpus") { request, context -> EditedResponse<WorkingCorpus> in
                let query = try FormQuery(request.uri.query)
                try query.refuseUnknown(parameters)
                let access = try context.requireAccess()
                let body = try await JSONBody.decode(WorkingCorpusRoutes.CaptureSave.self, from: request, fields: ["timeZone"])
                let timeZone = try CollectionExportRoutes.zone(body.timeZone, field: "timeZone")
                let (saved, served) = try await savable(context, query, provider: provider, resources: resources)
                guard let saved else { throw WorkingCorpusRoutes.refused(CrossReferenceGraphCapture.nothingToSave) }
                let time = UserStoreDate.rounded(services.now())
                let record = WorkingCorpusRoutes.record(corpus(saved.capture, label: saved.label, at: time, in: timeZone),
                                                        at: time, served: served)
                return try await SemanticMapToolsRoutes.saved(record, served: served, for: access, services: services, context: context)
            }
            me.get("volumes/:volumeId/documents/:documentId/graph/visit-documents") { request, context -> GraphVisitDocuments in
                let query = try FormQuery(request.uri.query)
                try query.refuseUnknown(parameters)
                _ = try context.requireAccess()
                let (saved, served) = try await savable(context, query, provider: provider, resources: resources)
                defer { withExtendedLifetime(served) {} }
                guard let saved else { return GraphVisitDocuments(refusal: CrossReferenceGraphCapture.nothingToSave) }
                // Decoded off the main actor, where the packet's build runs, as a plan's derivation reads them.
                let (indexes, manifest) = try await Blocking.run {
                    (ArchiveVisitRoutes.packetIndexes(resources), ArchiveVisitRoutes.manifestMap(resources))
                }
                let preview = await visitPreview(of: saved.capture, served: served, indexes: indexes, manifest: manifest)
                return GraphVisitDocuments(
                    documents: saved.capture.seeds.map { .init(volumeId: $0.volumeId, documentId: $0.documentId) },
                    basis: basis(saved.capture, label: saved.label, preview: preview),
                    suggestedName: CrossReferenceGraphCapture.visitName(documentLabel: saved.label))
            }
        }
    }

    // MARK: Saving the graph (PLAN's S34c)

    /// The capture the graph's saves take, of the document a route names and the graph its query asks for, over the
    /// served index, with the index it was read from, which the caller holds until it is done; nil for a capture that
    /// holds no document, which only a brushed range or a graph of pages alone leaves (`savableCapture()`), and whose
    /// sentence the route says in its place. A document the served index lacks is `DOCUMENT_NOT_FOUND`; a graph with no
    /// node, which the kit never lays out for one it holds, offers no save, as the app's menu is not offered then.
    static func savable(_ context: APIRequestContext, _ query: FormQuery, provider: ServedIndexProvider,
                        resources: ServerResources) async throws -> (saved: (capture: CrossReferenceGraphCapture, label: String)?,
                                                                      served: ServedIndex) {
        let document = try UserDataRoutes.document(context, resources: resources)
        let asked = try graphRequest(query)
        let served = try await provider.served()
        // A graph is saved only of a document the served index holds, as the app opens a graph only of one it holds: the
        // graph's own path draws one of any catalogued document, its central node alone where the index lacks it.
        guard try await served.pipeline.document(forDocumentId: document.documentId, inVolume: document.volumeId) != nil else {
            throw APIProblem(.notFound, code: "DOCUMENT_NOT_FOUND",
                             detail: "The index holds no document \(document.documentId) in \(document.volumeId).")
        }
        let authority = try await Blocking.run { resources.collectionAuthority }
        guard let saved = try await capture(volumeId: document.volumeId, documentId: document.documentId, request: asked,
                                            store: served.crossReferences, pipeline: served.pipeline,
                                            downloaded: served.indexedVolumeIds, authority: authority,
                                            volumeName: { GraphNames.volume($0, resources: resources) }) else {
            throw APIProblem(.badRequest, code: "NOTHING_TO_CAPTURE", detail: "The graph holds no document to save.")
        }
        return (saved.capture.documentCount > 0 ? saved : nil, served)
    }

    /// The working corpus the graph's save writes, as the app's `saveAsWorkingCorpus()` makes it at `time`
    /// (`workingCorpus(documentLabel:stamp:)`): named for the central document with the stamp of `time` in the reader's
    /// `timeZone`, and described with the brushed range's two days in US English (`relabelled(_:_:)`).
    static func corpus(_ capture: CrossReferenceGraphCapture, label: String, at time: Date,
                       in timeZone: TimeZone) -> WorkingCorpusCapture {
        let kit = capture.workingCorpus(documentLabel: label, stamp: WorkingCorpusCapture.stamp(
            for: time, locale: SearchItem.locale, timeZone: timeZone))
        return WorkingCorpusCapture(name: kit.name, keys: capture.documentKeys,
                                    sourceDescription: relabelled(kit.sourceDescription, capture))
    }

    /// The picker's basis (`visitBasis(documentLabel:preview:locale:)`), in this server's words: the line says what a visit
    /// lists on this server where the app's says this device, and the brushed range's two days are in US English.
    static func basis(_ capture: CrossReferenceGraphCapture, label: String, preview: CrossReferenceGraphVisitPreview) -> String {
        relabelled(capture.visitBasis(documentLabel: label, preview: preview, locale: SearchItem.locale), capture)
            .replacingOccurrences(of: "On this device ", with: "On this server ")
    }

    /// What a visit of the capture's documents lists on this server, as the app's `visitPreview(of:)` reads it: the packet
    /// the plan editor would derive from them, both halves on, through the data source and the bundled indexes a plan's
    /// derivation reads (`ArchiveVisitRoutes.derive`).
    @MainActor
    static func visitPreview(of capture: CrossReferenceGraphCapture, served: ServedIndex, indexes: TripPacketIndexes,
                             manifest: [String: VolumeManifestEntry]) async -> CrossReferenceGraphVisitPreview {
        let model = await TripPacketBuilder.build(
            sourceDocuments: capture.seeds, referenceDocuments: capture.seeds, researchQuestion: nil,
            dataSource: TripPacketDataSource(pipeline: served.pipeline, manifestMap: manifest), indexes: indexes)
        return CrossReferenceGraphVisitPreview(model: model, capture: capture, indexedVolumeIds: served.indexedVolumeIds)
    }

    /// `text` with the brushed range's two days as the app writes them in US English: the kit writes them in the process's
    /// locale (`dateWindowPhrase`), World English on Linux, and the server writes them again with the kit's formatter in
    /// `SearchItem.locale`, in the server's own time zone, in which the graph's date values and its timeline's axis are
    /// made, as the app's are in the device's.
    static func relabelled(_ text: String, _ capture: CrossReferenceGraphCapture) -> String {
        guard let window = capture.dateWindow, let written = capture.dateWindowPhrase else { return text }
        return text.replacingOccurrences(of: written, with: dateWindowPhrase(window))
    }

    /// `CrossReferenceGraphCapture.dateWindowPhrase` in US English: "Oct 1 – Nov 5, 1962".
    static func dateWindowPhrase(_ window: ClosedRange<TimeInterval>) -> String {
        let formatter = DateIntervalFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = SearchItem.locale
        formatter.dateTemplate = "MMM d y"
        return formatter.string(from: Date(timeIntervalSinceReferenceDate: window.lowerBound),
                                to: Date(timeIntervalSinceReferenceDate: window.upperBound))
    }

    /// The request's state, each value checked: a degree of 1 to 3, a layout, expanded keys of the kinds the
    /// kit makes, a canvas of 1 to 4,096 points a side, and a brushed window whose start is before its end.
    static func graphRequest(_ query: FormQuery) throws -> GraphRequest {
        var asked = GraphRequest()
        asked.chosenDegree = try query.optionalInteger("degree", in: 1...3)
        asked.chosenLayout = try query.choice("layout", among: GraphLayoutMode.allCases)
        asked.expandedClusters = try keys(query, "expand", prefixes: ["cluster/inbound/", "cluster/outbound/"])
        asked.expandedDateClusters = try keys(query, "expandDates", prefixes: ["datecluster/"])
        asked.width = Double(try query.integer("width", in: 1...maximumSide, default: defaultWidth))
        asked.height = Double(try query.integer("height", in: 1...maximumSide, default: defaultHeight))
        switch (try query.single("from"), try query.single("to")) {
        case (nil, nil):
            break
        case let (from?, to?):
            guard let lower = Double(from), let upper = Double(to), lower.isFinite, upper.isFinite else {
                throw APIProblem.invalidParameter("from", "from and to must be numbers of seconds since 2001, not \(from) and \(to)")
            }
            guard lower < upper else { throw APIProblem.invalidParameter("from", "the window must start before it ends") }
            guard abs(lower) <= farthestWindow, abs(upper) <= farthestWindow else {
                throw APIProblem.invalidParameter("from", "the window must lie within \(Int(farthestWindow)) seconds of 2001")
            }
            asked.domain = lower...upper
        default:
            throw APIProblem.invalidParameter("from", "a window needs both from and to")
        }
        return asked
    }

    /// A list of keys, each starting with one of `prefixes`, none empty past it and none too long.
    static func keys(_ query: FormQuery, _ name: String, prefixes: [String]) throws -> [String] {
        let keys = try query.list(name) ?? []
        guard keys.count <= maximumExpanded else {
            throw APIProblem.invalidParameter(name, "names \(keys.count) clusters, more than \(maximumExpanded)")
        }
        for key in keys {
            guard key.utf8.count <= maximumKeyLength,
                  prefixes.contains(where: { key.hasPrefix($0) && key.count > $0.count }) else {
                throw APIProblem.invalidParameter(name, "\(key) is not a cluster's key")
            }
        }
        return keys
    }

    /// The graph of one document, as the app's view model loads, builds and lays it out, over the served index's
    /// cross-reference store and pipeline, the volumes it serves standing for the downloaded ones and each named by
    /// `volumeName`; and the document as its page's title names it, by the number the index stores for it (`subtitle`).
    static func graph(volumeId: String, documentId: String, request: GraphRequest, store: CrossReferenceStore,
                      pipeline: IndexingPipeline, downloaded: Set<String>, authority: CollectionAuthorityIndex?,
                      volumeName: (String) -> String?, subtitle: (String?) -> String) async throws -> DocumentGraph {
        let centralKey = "\(volumeId)/\(documentId)"
        let (loaded, widened) = try await loadGraph(volumeId: volumeId, documentId: documentId, request: request,
                                                    store: store, downloaded: downloaded)
        // The banner's volumes, the loaded graph's at any degree (the app's `undownloadedCitingVolumeIds`).
        let undownloaded = loaded.undownloadedCitingVolumeIds
        let missing = Set(undownloaded)

        // Then the connection counts and the unprinted units, over every node the graph holds metadata for.
        let keys = loaded.nodeMetadata.values.map { (volumeId: $0.volumeId, documentId: $0.documentId) }
        let counts = (try? await store.connectionCounts(forKeys: keys)) ?? [:]
        let (nodes, edges) = await displayed(loaded, centralKey: centralKey, request: request, pipeline: pipeline,
                                             downloaded: downloaded, authority: authority, volumeName: volumeName)
        let dateLabels = CrossReferenceGraphDisplay.buildDateLabels(for: nodes)
        let dateValues = CrossReferenceGraphDisplay.buildDateValues(for: nodes)
        // Over the display build's nodes, before the timeline folds any into date clusters, as the app's view model asks
        // it since FRUS-Explorer#1914 (`baseDisplayNodes`), for a graph loaded and for each later layout alike.
        let eligible = CrossReferenceGraphDisplay.isTimelineEligible(centralKey: centralKey, dateValues: dateValues,
                                                                     nodes: nodes)
        let layout = request.chosenLayout ?? (eligible ? .timeline : .network)

        // `rerunLayout`: the timeline, when it is drawn.
        var timeline: DocumentGraph.Timeline?
        if layout == .timeline && eligible {
            timeline = laidOutTimeline(nodes: nodes, edges: edges, dateValues: dateValues, centralKey: centralKey,
                                       request: request, counts: counts, metadata: loaded.nodeMetadata)
        }

        func encoded(_ node: DisplayNode) -> DocumentGraph.Node {
            Self.node(node, dateLabel: dateLabels[node.id], dateValue: dateValues[node.id],
                      connectionCount: counts[node.id], metadata: loaded.nodeMetadata[node.id], volumeName: volumeName)
        }
        func section(_ belongs: (DisplayNode) -> Bool) -> [String] {
            nodes.filter { !$0.isCentral && belongs($0) }.sorted(by: CrossReferenceGraphDisplay.precedesInReferenceList).map(\.id)
        }
        return DocumentGraph(
            volumeId: volumeId, documentId: documentId, centralKey: centralKey,
            subtitle: subtitle(loaded.nodeMetadata[centralKey]?.documentNumber),
            chosenDegree: request.chosenDegree, degree: loaded.fetchedDegree, widened: widened,
            chosenLayout: request.chosenLayout?.rawValue,
            layout: timeline == nil ? GraphLayoutMode.network.rawValue : GraphLayoutMode.timeline.rawValue,
            timelineEligible: eligible,
            hasUndownloadedSources: loaded.hasUndownloadedSources,
            undownloadedCitingVolumeIds: undownloaded,
            // The app's `undownloadedCitingCount`: the inbound edges from those volumes.
            undownloadedCitingCount: loaded.inboundEdges.count { missing.contains($0.sourceVolumeId) },
            expandedClusters: request.expandedClusters,
            nodes: nodes.map(encoded),
            edges: edges.map(Self.edge),
            referenceList: .init(
                inbound: section { if case .inbound = $0.kind { true } else if case .clusterInbound = $0.kind { true } else { false } },
                outbound: section { if case .outbound = $0.kind { true } else if case .clusterOutbound = $0.kind { true } else { false } },
                extended: section { if case .extended = $0.kind { true } else { false } }),
            timeline: timeline)
    }

    /// `loadGraph`: the store's graph at the reader's degree, or at one hop widened to two while they have chosen none,
    /// when that graph is sparse and the wider one adds edges; and whether it was widened.
    static func loadGraph(volumeId: String, documentId: String, request: GraphRequest, store: CrossReferenceStore,
                          downloaded: Set<String>) async throws -> (graph: CrossReferenceGraph, widened: Bool) {
        let degree = request.chosenDegree ?? 1
        let loaded = try await store.expandedGraph(forDocumentId: documentId, volumeId: volumeId, degree: degree,
                                                   downloadedVolumeIds: downloaded)
        if request.chosenDegree == nil,
           CrossReferenceGraphDisplay.widensSparseGraph(loadedAtDegree: degree, edgeCount: loaded.edgeCount) {
            let wider = try await store.expandedGraph(forDocumentId: documentId, volumeId: volumeId, degree: 2,
                                                      downloadedVolumeIds: downloaded)
            if CrossReferenceGraphDisplay.keepsWidenedGraph(wider, over: loaded) { return (wider, true) }
        }
        return (loaded, false)
    }

    /// `rebuildDisplay`'s nodes and edges, the view model's `baseDisplayNodes` and `baseDisplayEdges`: the display build
    /// with its volume clusters, each volume by its name and opened as the request asks, and the unprinted units and
    /// central-file classes the graph's documents point at attached to the documents it kept.
    static func displayed(_ loaded: CrossReferenceGraph, centralKey: String, request: GraphRequest, pipeline: IndexingPipeline,
                          downloaded: Set<String>, authority: CollectionAuthorityIndex?,
                          volumeName: (String) -> String?) async -> (nodes: [DisplayNode], edges: [DisplayEdge]) {
        let keys = loaded.nodeMetadata.values.map { (volumeId: $0.volumeId, documentId: $0.documentId) }
        let units = await unitNodes(keys: keys, pipeline: pipeline, authority: authority)
        let built = CrossReferenceGraphDisplay.buildDisplayNodesAndEdges(
            graph: loaded, centralKey: centralKey, expandedClusterKeys: Set(request.expandedClusters),
            downloadedVolumeIds: downloaded, volumeName: volumeName)
        let (nodes, edges) = CrossReferenceGraphDisplay.attachingUnits(units, to: built.nodes, edges: built.edges)
        return (nodes, edges)
    }

    /// What the graph's two saves take as `request` draws it (PLAN's S34c, FRUS-Explorer#2037), as the app's view model's
    /// `saveCapture()` reads it: the kit's `CrossReferenceGraphDisplay.capture(nodes:edges:graph:dateValues:dateWindow:)`
    /// over the graph as built, with the dates the layout places its nodes by and the range the timeline draws within
    /// (`drawnDateWindow`: the brushed range while the timeline is drawn, none on the network); and the central document
    /// as both saves name it, "FRUS, 1952–1954, vol. II, pt. 1, Doc. 16" (`saveDocumentLabel`). Nil before a graph has a
    /// node to save, as the app offers no save then.
    static func capture(volumeId: String, documentId: String, request: GraphRequest, store: CrossReferenceStore,
                        pipeline: IndexingPipeline, downloaded: Set<String>, authority: CollectionAuthorityIndex?,
                        volumeName: (String) -> String?) async throws -> (capture: CrossReferenceGraphCapture, label: String)? {
        let centralKey = "\(volumeId)/\(documentId)"
        let (loaded, _) = try await loadGraph(volumeId: volumeId, documentId: documentId, request: request, store: store,
                                              downloaded: downloaded)
        let (nodes, edges) = await displayed(loaded, centralKey: centralKey, request: request, pipeline: pipeline,
                                             downloaded: downloaded, authority: authority, volumeName: volumeName)
        guard !nodes.isEmpty else { return nil }
        let dateValues = CrossReferenceGraphDisplay.buildDateValues(for: nodes)
        let eligible = CrossReferenceGraphDisplay.isTimelineEligible(centralKey: centralKey, dateValues: dateValues,
                                                                     nodes: nodes)
        let layout = request.chosenLayout ?? (eligible ? .timeline : .network)
        let window = layout == .timeline && eligible ? request.domain : nil
        let capture = CrossReferenceGraphDisplay.capture(nodes: nodes, edges: edges, graph: loaded, dateValues: dateValues,
                                                         dateWindow: window)
        let label = CrossReferenceGraphCapture.documentLabel(volumeId: volumeId, volumeName: volumeName(volumeId),
                                                             documentId: documentId,
                                                             documentNumber: loaded.nodeMetadata[centralKey]?.documentNumber)
        return (capture, label)
    }

    /// The archival nodes of every graph document's unprinted pointers (`loadUnprintedUnits`): the pipeline's
    /// citations for each document, by key, and the kit's nodes for them over the collection authority, none
    /// without it, as the app has none when its store cannot load.
    static func unitNodes(keys: [(volumeId: String, documentId: String)], pipeline: IndexingPipeline,
                          authority: CollectionAuthorityIndex?) async -> [String: [DisplayNode]] {
        var rowsByDocument: [String: [ExternalCitation]] = [:]
        for key in keys {
            let rows = (try? await pipeline.externalCitations(volumeId: key.volumeId, documentId: key.documentId)) ?? []
            guard !rows.isEmpty else { continue }
            rowsByDocument["\(key.volumeId)/\(key.documentId)"] = rows
        }
        guard !rowsByDocument.isEmpty, let authority else { return [:] }
        return CrossReferenceGraphDisplay.unitNodes(rowsByDocument: rowsByDocument, authority: authority)
    }

    /// The timeline at the request's canvas, at any width the request asks: the kit's date
    /// clusters, then its layout over the clustered display with the clusters' dates merged.
    static func laidOutTimeline(nodes: [DisplayNode], edges: [DisplayEdge], dateValues: [String: TimeInterval],
                                centralKey: String, request: GraphRequest, counts: [String: Int],
                                metadata: [String: CrossReferenceNodeMetadata]) -> DocumentGraph.Timeline {
        let width = request.width
        // The canvas's height and the clustered display's edges since FRUS-Explorer#2182: the Undated band takes as many
        // columns as it holds nodes, an archival node among them only while the node it hangs off is drawn.
        let clustered = CrossReferenceGraphDisplay.dateClusteredDisplay(
            nodes: nodes, edges: edges, dateValues: dateValues, canvasWidth: width, canvasHeight: request.height,
            expandedKeys: Set(request.expandedDateClusters), domain: request.domain)
        let layoutDates = dateValues.merging(clustered.clusterDateValues) { base, _ in base }
        let result = CrossReferenceGraphDisplay.timelineLayout(
            nodes: clustered.nodes, edges: clustered.edges, dateValues: layoutDates, centralKey: centralKey,
            canvasWidth: width, canvasHeight: request.height, domain: request.domain)
        // The app's `timelineFullDateRange`: every dated node's, before any brush.
        let values = dateValues.values
        let full = values.min().flatMap { lower in values.max().flatMap { upper in upper > lower ? (lower, upper) : nil } }
        let clusters = clustered.nodes.filter(\.isDateCluster)
        return DocumentGraph.Timeline(
            width: width, height: request.height,
            visible: clustered.nodes.map(\.id),
            dateClusters: clusters.map {
                node($0, dateLabel: nil, dateValue: clustered.clusterDateValues[$0.id], connectionCount: counts[$0.id],
                     metadata: metadata[$0.id])
            },
            // The display's own edges when no date cluster formed, which the kit then gives back unchanged.
            edges: clusters.isEmpty ? nil : clustered.edges.map(edge),
            positions: result.positions.mapValues { .init(x: $0.x, y: $0.y) },
            ticks: result.ticks.map { .init(x: $0.x, label: $0.label) },
            axisY: result.axisY, axisEndX: result.axisEndX, hasParkedNodes: result.hasParkedNodes,
            fullRange: full.map { .init(from: $0.0, to: $0.1) },
            domain: request.domain.map { .init(from: $0.lowerBound, to: $0.upperBound) },
            expandedDateClusters: request.expandedDateClusters)
    }

    static func node(_ node: DisplayNode, dateLabel: String?, dateValue: TimeInterval?, connectionCount: Int?,
                     metadata: CrossReferenceNodeMetadata?, volumeName: (String) -> String? = { _ in nil }) -> DocumentGraph.Node {
        // The reference list's row (`ReferenceListPanel.rowContent`, #1391), so that a head printing its own
        // number does not read "256. 256. …".
        let row = DocumentHeaderDisplay.numberedRow(header: node.metadata?.header ?? node.id, number: node.metadata?.documentNumber)
        // The kit's best-effort volume reads a key's first part, which an archival node's and a date
        // cluster's name no volume.
        let volumeId = node.terminatesWalk || node.isDateCluster ? nil : node.volumeId
        let volume = volumeId.flatMap(volumeName)
        let header = node.metadata?.header
        // Where the kit's words hold the name of the volume's file, the volume's own.
        let named = volume.flatMap { nameByVolume(node, volume: $0) }
        var encoded = DocumentGraph.Node(
            id: node.id, kind: kindName(node.kind), degree: node.degree, isDownloaded: node.isDownloaded,
            label: named.map { node.accessibilityLabel.replacingOccurrences(of: header ?? node.id, with: $0) } ?? node.accessibilityLabel,
            title: labelText(for: node), rowTitle: named ?? row.title, rowNumber: row.number,
            dateLabel: dateLabel, dateValue: dateValue, volumeId: volumeId, volumeName: volume,
            documentId: node.documentId, isPageNode: node.isPageNode,
            opens: node.isDownloaded && opensEntry(metadata),
            header: header.map { named ?? $0 }, dateline: node.metadata?.dateline, documentNumber: node.metadata?.documentNumber,
            citedPage: node.metadata?.citedPage, dating: node.metadata?.dating.map(datingName),
            connectionCount: connectionCount)
        switch node.kind {
        case .clusterInbound(_, let count), .clusterOutbound(_, let count):
            encoded.count = count
        case .dateCluster(let label, let count, let members):
            encoded.count = count
            encoded.period = label
            encoded.members = members
        case .unit(let collectionId, let name):
            encoded.collectionId = collectionId
            encoded.name = name
        case .centralFileClass(let key, let gloss):
            encoded.classKey = key
            encoded.gloss = gloss
        case .central, .inbound, .outbound, .extended:
            break
        }
        return encoded
    }

    /// What a document or a page is called where the kit has the name of its volume's file for it: "FRUS, 1961–1963, vol. V,
    /// Doc. 10", as the graph's saves name a document, for one with no head to show, as those of a volume this server doesn't
    /// hold are; "…, p. III" for such a page; and a page's own title, "1977-80 v5, p. 531", with the volume named in it, where
    /// the catalogue doesn't list the volume (PLAN's S42d). Nil for any other node, whose words name no file.
    static func nameByVolume(_ node: DisplayNode, volume: String) -> String? {
        guard let volumeId = node.volumeId, let documentId = node.documentId else { return nil }
        if let header = node.metadata?.header {
            guard node.metadata?.citedPage != nil, header.hasPrefix(volumeId) else { return nil }
            return volume + header.dropFirst(volumeId.count)
        }
        if node.isPageNode { return "\(volume), p. \(documentId.dropFirst(3))" }
        return CrossReferenceGraphCapture.documentLabel(
            volumeId: volumeId, volumeName: volume, documentId: documentId,
            documentNumber: node.metadata?.documentNumber ?? CitableDocumentNumber.fromDocumentId(documentId))
    }

    static func edge(_ edge: DisplayEdge) -> DocumentGraph.Edge {
        DocumentGraph.Edge(id: edge.id, source: edge.source, target: edge.target, referenceType: edge.referenceType.rawValue,
                           contexts: edge.contexts, referenceCount: edge.referenceCount, degree: edge.degree)
    }

    static func kindName(_ kind: DisplayNode.Kind) -> String {
        switch kind {
        case .central: "central"
        case .inbound: "inbound"
        case .outbound: "outbound"
        case .extended: "extended"
        case .clusterInbound: "clusterInbound"
        case .clusterOutbound: "clusterOutbound"
        case .dateCluster: "dateCluster"
        case .unit: "unit"
        case .centralFileClass: "centralFileClass"
        }
    }

    static func datingName(_ dating: CrossReferenceNodeMetadata.Dating) -> String {
        switch dating {
        case .pageIndex: "pageIndex"
        case .pageMap: "pageMap"
        case .volume: "volume"
        }
    }

    /// Whether a node's document can be opened, the app's `makeEntry(for:)`: its graph's metadata, with a
    /// header and no cited page, since a page node's id names a page (#1799).
    static func opensEntry(_ metadata: CrossReferenceNodeMetadata?) -> Bool {
        guard let meta = metadata, meta.citedPage == nil, meta.header != nil else { return false }
        return true
    }

    /// The first line of a node's label on the canvas, the app's `labelText(for:)`: a cluster's count, a
    /// page's number (#1799), a document's number, or its title cut by the kit's
    /// `GraphNodeLabels.shortLabel(_:limit:)`; nil for an archival node, whose name is in its spoken label.
    static func labelText(for node: DisplayNode) -> String? {
        let text: String
        switch node.kind {
        case .clusterInbound(_, let count), .clusterOutbound(_, let count):
            text = CountCopy.phrase(count,
                                    one: appWords("graph.node.cluster.docsLabel.one", "%@ doc"),
                                    many: appWords("graph.node.cluster.docsLabel.many", "%@ docs"),
                                    locale: SearchItem.locale)
        case .dateCluster(let periodLabel, let count, _):
            text = CountCopy.phrase(count,
                                    one: appWords("graph.node.dateCluster.label.one", "%1$@ doc · %2$@"),
                                    many: appWords("graph.node.dateCluster.label.many", "%1$@ docs · %2$@"),
                                    then: [periodLabel], locale: SearchItem.locale)
        default:
            if let page = node.metadata?.citedPage {
                text = "p. \(page)"
            } else if let num = node.metadata?.documentNumber {
                text = "Doc. \(num)"
            } else if let header = node.metadata?.header {
                let trimmed = header.trimmingCharacters(in: .whitespaces)
                text = GraphNodeLabels.shortLabel(trimmed, limit: 20)
            } else {
                text = ""
            }
        }
        return text.isEmpty ? nil : text
    }
}
