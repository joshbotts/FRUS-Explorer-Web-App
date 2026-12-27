// The cross-reference graph (PLAN's S23e), over the kit's fixture index imported as an export. Every
// fixture document's graph through the API is the kit's, as the app's `CrossReferenceGraphViewModel`
// loads, builds and lays it out, computed here with a host's own store and data files, apart from the
// server: the store's graph at each degree and, while no degree is chosen, widened as the app widens it;
// the display build with its volume clusters, expanded and not; the unprinted units and central-file
// classes; the date labels and values; the reference list's order; the connection counts; and the
// timeline's date clusters, expanded and not, and its layout, at several canvas sizes and over a brushed
// window. The two upstream fixes that ended S23e's workarounds (FRUS-Explorer#1934, for #1892 and #1893) are
// held as the kit gives them at this pin. And the server's and the browser app's mirrors of the app's view
// and words, held to the app's source. Where the kit's words hold the name of a volume's file (FRUS-Explorer#2384),
// the web's hold the volume's own, which is put into the kit's here as the server puts it there (PLAN's S42d).

import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSCoreKit
@testable import FRUSLightAPI

@Suite struct CrossReferenceGraphParityTests {
    /// What a host has at this pin, read here apart from the server: the fixture index's pipeline and its
    /// cross-reference store, opened as a host opens it with its own copies of the bundled files, and the
    /// collection authority.
    struct Host: @unchecked Sendable {
        let pipeline: IndexingPipeline
        let store: CrossReferenceStore
        let authority: CollectionAuthorityIndex
        let downloaded: Set<String>
        /// The catalogue's entries by volume, for the name a cluster and a save give one.
        let entries: [String: VolumeManifestEntry]

        /// A volume as the reader names one (the view model's `volumeName(of:)`), and where the catalogue doesn't list it, by
        /// the short form the kit reads out of its id, "1977-80 v5", where the view model has no name (PLAN's S42d).
        func volumeName(_ volumeId: String) -> String? {
            if let entry = entries[volumeId] { return ReaderCopy.volumeName(volumeId, entry: entry) }
            let years = volumeId.dropFirst("frus".count).prefix { $0.isNumber || $0 == "-" }
            return VolumeLabels.distilledVolumeLabelParts(volumeId: volumeId, subseries: String(years), title: "").tag
        }

        /// What a document or a page is called where the kit's words for it hold its volume's file's name: its volume and its
        /// number for a document whose head isn't known, its volume and page for such a page, and a page's own title with the
        /// volume named in it where the catalogue doesn't list that. Nil for every other node (PLAN's S42d).
        func nameByVolume(_ node: DisplayNode) -> String? {
            guard let volumeId = node.volumeId, let documentId = node.documentId, let volume = volumeName(volumeId) else { return nil }
            if let header = node.metadata?.header {
                return node.isPageNode && header.hasPrefix("frus") ? header.replacingOccurrences(of: volumeId, with: volume) : nil
            }
            if documentId.hasPrefix("pg_") { return "\(volume), p. \(documentId.replacingOccurrences(of: "pg_", with: ""))" }
            let number = node.metadata?.documentNumber ?? CitableDocumentNumber.fromDocumentId(documentId)
            return "\(volume), \(number.map { "Doc. \($0)" } ?? documentId)"
        }

        /// A document as the app titles its window, and its graph's beside *Cross-References* (`MacDocumentTitle`,
        /// FRUS-Explorer#2267): the volume's tag and the document's number, the stored one or the one its id spells.
        func windowTitle(_ key: DocumentKey, stored: String?) -> String {
            guard let entry = entries[key.volumeId] else { return key.documentId }
            let tag = VolumeLabels.distilledVolumeLabelParts(volumeId: entry.volumeId, subseries: entry.subseries, title: entry.displayTitle).tag
            let isChapter = key.documentId.range(of: "^ch[0-9]", options: .regularExpression) != nil
            guard !isChapter, let number = stored.flatMap({ $0.isEmpty ? nil : $0 }) ?? CitableDocumentNumber.fromDocumentId(key.documentId) else {
                return "\(tag) · \(key.documentId)"
            }
            return CitableDocumentNumber.isUnnumbered(printed: number) ? "\(tag) · Unnumbered (\(key.documentId))" : "\(tag) · Doc \(number)"
        }

        static func open() async throws -> Host {
            let built = try await FixtureIndex.value()
            let resources = ServedFixture.resources
            let catalogue = try FixedVolumeCatalogue(contentsOf: resources.appendingPathComponent("manifest.json")).citableEntries
            let store = try CrossReferenceStore(
                readingDatabaseAt: built.copy, volumes: catalogue,
                resolvedEdgeIndex: try ResolvedEdgeIndex(contentsOf: resources.appendingPathComponent("resolved-edge-index.json")),
                citedPageMap: try JSONDecoder().decode(CitedPageMap.self,
                                                       from: Data(contentsOf: resources.appendingPathComponent("cited-page-map.json"))))
            let authority = try CollectionAuthorityIndex(contentsOf: resources.appendingPathComponent("collection-authority.json"))
            return Host(pipeline: built.index.pipeline, store: store, authority: authority, downloaded: Set(ParityFixtures.volumes),
                        entries: Dictionary(catalogue.map { ($0.volumeId, $0) }, uniquingKeysWith: { first, _ in first }))
        }

        /// The graph the app's view model shows for `key` with the reader's `degree`, or none chosen
        /// (`loadGraph`).
        func loaded(_ key: DocumentKey, degree chosen: Int?) async throws -> (graph: CrossReferenceGraph, widened: Bool) {
            let degree = chosen ?? 1
            var graph = try await store.expandedGraph(forDocumentId: key.documentId, volumeId: key.volumeId, degree: degree,
                                                      downloadedVolumeIds: downloaded)
            var widened = false
            if chosen == nil, CrossReferenceGraphDisplay.widensSparseGraph(loadedAtDegree: degree, edgeCount: graph.edgeCount) {
                let wider = try await store.expandedGraph(forDocumentId: key.documentId, volumeId: key.volumeId, degree: 2,
                                                          downloadedVolumeIds: downloaded)
                if CrossReferenceGraphDisplay.keepsWidenedGraph(wider, over: graph) {
                    graph = wider
                    widened = true
                }
            }
            return (graph, widened)
        }

        /// The display the view model builds for a loaded graph (`loadUnprintedUnits`, `rebuildDisplay`).
        func display(_ key: DocumentKey, graph: CrossReferenceGraph, expanded: Set<String>) async throws
            -> (nodes: [DisplayNode], edges: [DisplayEdge], counts: [String: Int]) {
            let keys = graph.nodeMetadata.values.map { (volumeId: $0.volumeId, documentId: $0.documentId) }
            let counts = try await store.connectionCounts(forKeys: keys)
            var rows: [String: [ExternalCitation]] = [:]
            for each in keys {
                let found = try await pipeline.externalCitations(volumeId: each.volumeId, documentId: each.documentId)
                if !found.isEmpty { rows["\(each.volumeId)/\(each.documentId)"] = found }
            }
            let units = CrossReferenceGraphDisplay.unitNodes(rowsByDocument: rows, authority: authority)
            let built = CrossReferenceGraphDisplay.buildDisplayNodesAndEdges(graph: graph, centralKey: key.compositeString,
                                                                             expandedClusterKeys: expanded, downloadedVolumeIds: downloaded,
                                                                             volumeName: volumeName)
            let attached = CrossReferenceGraphDisplay.attachingUnits(units, to: built.nodes, edges: built.edges)
            return (attached.nodes, attached.edges, counts)
        }
    }

    /// What one request asks, as the query string the browser sends.
    struct Ask: Sendable, CustomStringConvertible {
        var degree: Int?
        var layout: GraphLayoutMode?
        var width = 960.0
        var height = 560.0
        var expanded: [String] = []
        var expandedDates: [String] = []
        var domain: ClosedRange<TimeInterval>?

        var query: String {
            var items: [String] = []
            if let degree { items.append("degree=\(degree)") }
            if let layout { items.append("layout=\(layout.rawValue)") }
            items.append("width=\(Int(width))")
            items.append("height=\(Int(height))")
            for key in expanded { items.append("expand=\(Self.encoded(key))") }
            for key in expandedDates { items.append("expandDates=\(Self.encoded(key))") }
            if let domain { items.append("from=\(domain.lowerBound)&to=\(domain.upperBound)") }
            return items.joined(separator: "&")
        }

        var description: String { query }

        static func encoded(_ text: String) -> String {
            text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? text
        }
    }

    /// A coordinate or a date to nine significant places past the point: a value read back from JSON on
    /// Linux can differ from the kit's in its last bit.
    static func number(_ value: Double) -> String { String(format: "%.6f", value) }

    /// The kit's answer for one request, as lines: what the app's view model holds once it has loaded,
    /// built and laid out the graph.
    static func kit(_ host: Host, _ key: DocumentKey, _ ask: Ask) async throws -> [String] {
        let (graph, widened) = try await host.loaded(key, degree: ask.degree)
        let (nodes, edges, counts) = try await host.display(key, graph: graph, expanded: Set(ask.expanded))
        let labels = CrossReferenceGraphDisplay.buildDateLabels(for: nodes)
        let values = CrossReferenceGraphDisplay.buildDateValues(for: nodes)
        let central = key.compositeString
        let eligible = CrossReferenceGraphDisplay.isTimelineEligible(centralKey: central, dateValues: values, nodes: nodes)
        let layout = ask.layout ?? (eligible ? .timeline : .network)
        let missing = Set(graph.undownloadedCitingVolumeIds)
        var lines = [
            "degree \(graph.fetchedDegree) widened \(widened) eligible \(eligible) drawn \(layout == .timeline && eligible ? "timeline" : "network")",
            "undownloaded \(graph.hasUndownloadedSources) \(graph.undownloadedCitingVolumeIds) \(graph.inboundEdges.count { missing.contains($0.sourceVolumeId) })",
            "titled \(host.windowTitle(key, stored: graph.nodeMetadata[central]?.documentNumber))",
        ]
        lines += nodes.map { node in
            nodeLine(host, node, label: labels[node.id], value: values[node.id], count: counts[node.id],
                     opens: node.isDownloaded && opensEntry(graph.nodeMetadata[node.id]))
        }
        lines += edges.map(edgeLine)
        func section(_ belongs: (DisplayNode) -> Bool) -> String {
            nodes.filter { !$0.isCentral && belongs($0) }.sorted(by: CrossReferenceGraphDisplay.precedesInReferenceList).map(\.id)
                .joined(separator: " ")
        }
        lines.append("inbound " + section { if case .inbound = $0.kind { true } else if case .clusterInbound = $0.kind { true } else { false } })
        lines.append("outbound " + section { if case .outbound = $0.kind { true } else if case .clusterOutbound = $0.kind { true } else { false } })
        lines.append("extended " + section { if case .extended = $0.kind { true } else { false } })
        if layout == .timeline && eligible {
            let width = ask.width
            // The canvas's height and the clustered edges since FRUS-Explorer#2182, and where the axis ends.
            let clustered = CrossReferenceGraphDisplay.dateClusteredDisplay(
                nodes: nodes, edges: edges, dateValues: values, canvasWidth: width, canvasHeight: ask.height,
                expandedKeys: Set(ask.expandedDates), domain: ask.domain)
            let merged = values.merging(clustered.clusterDateValues) { base, _ in base }
            let laid = CrossReferenceGraphDisplay.timelineLayout(nodes: clustered.nodes, edges: clustered.edges, dateValues: merged,
                                                                 centralKey: central, canvasWidth: width, canvasHeight: ask.height,
                                                                 domain: ask.domain)
            lines.append("timeline \(number(width)) \(number(ask.height)) axis \(number(laid.axisY)) to \(number(laid.axisEndX)) parked \(laid.hasParkedNodes)")
            lines.append("visible " + clustered.nodes.map(\.id).joined(separator: " "))
            lines += clustered.nodes.filter(\.isDateCluster).map { node in
                "cluster " + nodeLine(host, node, label: nil, value: clustered.clusterDateValues[node.id], count: nil, opens: false)
            }
            if clustered.nodes.contains(where: \.isDateCluster) { lines += clustered.edges.map { "timeline " + edgeLine($0) } }
            let all = values.values
            let spans = (all.min() ?? 0) < (all.max() ?? 0)
            lines.append("range \(spans ? number(all.min() ?? 0) : "-") \(spans ? number(all.max() ?? 0) : "-") \(spans ? "" : "none") domain \(ask.domain.map { "\(number($0.lowerBound)) \(number($0.upperBound))" } ?? "-") dates \(ask.expandedDates)")
            lines += laid.positions.sorted { $0.key < $1.key }.map { "at \($0.key) \(number($0.value.x)) \(number($0.value.y))" }
            lines += laid.ticks.map { "tick \(number($0.x)) \($0.label)" }
        }
        return lines
    }

    static func edgeLine(_ edge: DisplayEdge) -> String {
        "edge \(edge.id) \(edge.source) \(edge.target) \(edge.referenceType.rawValue) \(edge.referenceCount) \(edge.degree) \(edge.contexts)"
    }

    /// A kit node as a line: its kind with what the kind carries, its place, its words, with its volume's name where they hold
    /// its file's, and its numbers.
    static func nodeLine(_ host: Host, _ node: DisplayNode, label: String?, value: TimeInterval?, count: Int?, opens: Bool) -> String {
        var kind: String
        switch node.kind {
        case .central: kind = "central"
        case .inbound: kind = "inbound"
        case .outbound: kind = "outbound"
        case .extended: kind = "extended"
        case .clusterInbound(let volume, let count): kind = "clusterInbound \(volume) \(count)"
        case .clusterOutbound(let volume, let count): kind = "clusterOutbound \(volume) \(count)"
        case .dateCluster(let period, let count, let members): kind = "dateCluster \(period) \(count) \(members)"
        case .unit(let id, let name): kind = "unit \(id) \(name)"
        case .centralFileClass(let key, let gloss): kind = "centralFileClass \(key) \(gloss ?? "-")"
        }
        let volume = node.terminatesWalk || node.isDateCluster ? nil : node.volumeId
        let meta = node.metadata
        let row = DocumentHeaderDisplay.numberedRow(header: meta?.header ?? node.id, number: meta?.documentNumber)
        let named = host.nameByVolume(node)
        let spoken = named.map { node.accessibilityLabel.replacingOccurrences(of: meta?.header ?? node.id, with: $0) } ?? node.accessibilityLabel
        let fields: [String?] = [
            node.id, kind, "\(node.degree)", "\(node.isDownloaded)", spoken, title(for: node), named ?? row.title, row.number, label,
            value.map(number), volume, volume.flatMap(host.volumeName), node.documentId, "\(node.isPageNode)", "\(opens)",
            meta?.header.map { named ?? $0 }, meta?.dateline,
            meta?.documentNumber, meta?.citedPage.map(String.init), meta?.dating.map { "\($0)" }, count.map(String.init),
        ]
        return "node " + fields.map { $0 ?? "-" }.joined(separator: " | ")
    }

    /// The same line from the API's fields.
    static func nodeLine(_ node: DocumentGraph.Node) -> String {
        var kind = node.kind
        switch node.kind {
        case "clusterInbound", "clusterOutbound": kind += " \(node.volumeId ?? "-") \(node.count ?? -1)"
        case "dateCluster": kind += " \(node.period ?? "-") \(node.count ?? -1) \(node.members ?? [])"
        case "unit": kind += " \(node.collectionId ?? "-") \(node.name ?? "-")"
        case "centralFileClass": kind += " \(node.classKey ?? "-") \(node.gloss ?? "-")"
        default: break
        }
        let fields: [String?] = [
            node.id, kind, "\(node.degree)", "\(node.isDownloaded)", node.label, node.title, node.rowTitle, node.rowNumber, node.dateLabel,
            node.dateValue.map(number), node.volumeId, node.volumeName, node.documentId, "\(node.isPageNode)", "\(node.opens)", node.header,
            node.dateline, node.documentNumber, node.citedPage.map(String.init), node.dating, node.connectionCount.map(String.init),
        ]
        return "node " + fields.map { $0 ?? "-" }.joined(separator: " | ")
    }

    /// A node's first label line, as the app's view writes it (`labelText(for:)`), with the kit's cut.
    static func title(for node: DisplayNode) -> String? {
        switch node.kind {
        case .clusterInbound(_, let count), .clusterOutbound(_, let count): return docs(count)
        case .dateCluster(let period, let count, _): return "\(docs(count)) · \(period)"
        default:
            if let page = node.metadata?.citedPage { return "p. \(page)" }
            if let number = node.metadata?.documentNumber { return "Doc. \(number)" }
            if let header = node.metadata?.header {
                let cut = GraphNodeLabels.shortLabel(header.trimmingCharacters(in: .whitespaces), limit: 20)
                return cut.isEmpty ? nil : cut
            }
            return nil
        }
    }

    /// "1 doc", "31 docs": how many documents a cluster stands for, as its label counts them.
    static func docs(_ count: Int) -> String {
        count == 1 ? "1 doc" : "\(count.formatted(.number.locale(SearchItem.locale))) docs"
    }

    /// The app's `makeEntry(for:)`: a node opens when its metadata has a header and names no page.
    static func opensEntry(_ meta: CrossReferenceNodeMetadata?) -> Bool {
        guard let meta, meta.citedPage == nil, meta.header != nil else { return false }
        return true
    }

    /// The API's answer as the same lines.
    static func api(_ graph: DocumentGraph) -> [String] {
        var lines = [
            "degree \(graph.degree) widened \(graph.widened) eligible \(graph.timelineEligible) drawn \(graph.layout)",
            "undownloaded \(graph.hasUndownloadedSources) \(graph.undownloadedCitingVolumeIds) \(graph.undownloadedCitingCount)",
            "titled \(graph.subtitle)",
        ]
        lines += graph.nodes.map(nodeLine)
        lines += graph.edges.map(edgeLine)
        lines.append("inbound " + graph.referenceList.inbound.joined(separator: " "))
        lines.append("outbound " + graph.referenceList.outbound.joined(separator: " "))
        lines.append("extended " + graph.referenceList.extended.joined(separator: " "))
        if let timeline = graph.timeline {
            lines.append("timeline \(number(timeline.width)) \(number(timeline.height)) axis \(number(timeline.axisY)) to \(number(timeline.axisEndX)) parked \(timeline.hasParkedNodes)")
            lines.append("visible " + timeline.visible.joined(separator: " "))
            lines += timeline.dateClusters.map { "cluster " + nodeLine($0) }
            lines += (timeline.edges ?? []).map { "timeline " + edgeLine($0) }
            let range = timeline.fullRange
            lines.append("range \(range.map { number($0.from) } ?? "-") \(range.map { number($0.to) } ?? "-") \(range == nil ? "none" : "") domain \(timeline.domain.map { "\(number($0.from)) \(number($0.to))" } ?? "-") dates \(timeline.expandedDateClusters)")
            lines += timeline.positions.sorted { $0.key < $1.key }.map { "at \($0.key) \(number($0.value.x)) \(number($0.value.y))" }
            lines += timeline.ticks.map { "tick \(number($0.x)) \($0.label)" }
        }
        return lines
    }

    static func edgeLine(_ edge: DocumentGraph.Edge) -> String {
        "edge \(edge.id) \(edge.source) \(edge.target) \(edge.referenceType) \(edge.referenceCount) \(edge.degree) \(edge.contexts)"
    }

    /// Every document the fixture index holds.
    static func documents() async throws -> [DocumentKey] {
        try await RelatedDocumentsParityTests.documents()
    }

    /// Every fixture document's graph through the API is the kit's: as it opens, with no degree or layout
    /// chosen, so a sparse graph is widened and the timeline drawn where it can be; at each degree chosen;
    /// and, for a seventh of them, in the network layout, at canvases narrow and wide, with a volume or
    /// date cluster expanded and over a brushed window.
    @Test func everyFixtureDocumentsGraphIsTheKits() async throws {
        let host = try await Host.open()
        let documents = try await Self.documents()
        #expect(documents.count > 100, "the three fixture volumes' documents")
        var asks: [(DocumentKey, Ask)] = []
        for (index, document) in documents.enumerated() {
            asks.append((document, Ask()))
            for degree in 1...3 { asks.append((document, Ask(degree: degree))) }
            guard index.isMultiple(of: 7) else { continue }
            asks.append((document, Ask(layout: .network)))
            asks.append((document, Ask(degree: 3, layout: .timeline, width: 400, height: 300)))
            asks.append((document, Ask(degree: 2, width: 1_800, height: 1_100)))
        }
        // A volume cluster, a date cluster and a brushed window, wherever the fixtures have them.
        asks += try await Self.expansions(host, documents)
        let asked = asks
        let read = try await ServedFixture.run { client, _ in
            var read: [DocumentGraph] = []
            for (document, ask) in asked {
                let response = try await client.execute(
                    uri: "/api/v1/volumes/\(document.volumeId)/documents/\(document.documentId)/graph?\(ask.query)", method: .get)
                guard response.status == .ok else {
                    throw APIParityError("\(document.compositeString) \(ask): \(response.status.code) \(String(buffer: response.body))")
                }
                read.append(try ServedFixture.decode(DocumentGraph.self, response))
            }
            return read
        }

        var tally = (widened: 0, timelines: 0, units: 0, classes: 0, clusters: 0, dateClusters: 0, extended: 0, undownloaded: 0)
        var headless = 0
        for ((document, ask), graph) in zip(asks, read) {
            let kit = try await Self.kit(host, document, ask)
            let api = Self.api(graph)
            #expect(api == kit, "\(document.compositeString) \(ask): \(Self.difference(api, kit))")
            #expect(graph.centralKey == document.compositeString && graph.chosenDegree == ask.degree
                    && graph.chosenLayout == ask.layout?.rawValue && graph.expandedClusters == ask.expanded)
            if graph.widened { tally.widened += 1 }
            if let timeline = graph.timeline {
                tally.timelines += 1
                if !timeline.dateClusters.isEmpty { tally.dateClusters += 1 }
            }
            if graph.nodes.contains(where: { $0.kind == "unit" }) { tally.units += 1 }
            if graph.nodes.contains(where: { $0.kind == "centralFileClass" }) { tally.classes += 1 }
            if graph.nodes.contains(where: { $0.kind.hasPrefix("cluster") }) { tally.clusters += 1 }
            if graph.nodes.contains(where: { $0.kind == "extended" }) { tally.extended += 1 }
            if !graph.undownloadedCitingVolumeIds.isEmpty { tally.undownloaded += 1 }
            // No node is named by its volume's file, in any of the words a reader meets (FRUS-Explorer#2384). A row's title is
            // one for a document or a page alone: any other node's is its id, which no page shows.
            for node in graph.nodes + (graph.timeline?.dateClusters ?? []) {
                let hasRow = ["central", "inbound", "outbound", "extended"].contains(node.kind)
                let words = [node.label, node.title, hasRow ? node.rowTitle : nil, node.header, node.volumeName].compactMap { $0 }
                #expect(!words.contains { $0.range(of: "frus[0-9]", options: .regularExpression) != nil }, "\(document.compositeString) \(ask): \(words)")
                if node.documentId != nil, node.header == nil { headless += 1 }
            }
        }
        #expect(headless > 0, "the fixtures' documents cite and are cited by documents whose heads aren't known here")
        // What a graph's page is titled with, of a document of each fixture volume.
        for (volume, title) in ["frus1894Nicaragua": "1894 Nicaragua · Doc 1", "frus1961-63v06": "1961-63 v6 · Doc 1",
                                "frus1969-76ve09p1": "1969-76 vE-9 pt.1 · Doc 1"] {
            #expect(read.first { $0.centralKey == "\(volume)/d1" }?.subtitle == title, "\(volume)")
        }
        // The comparison reached every part of the display the fixtures have.
        #expect(tally.widened > 0 && tally.timelines > 0 && tally.extended > 0 && tally.undownloaded > 0, "\(tally)")
        #expect(tally.units > 0 && tally.classes > 0, "the fixtures' footnotes cite lot files and central files: \(tally)")
        #expect(tally.dateClusters > 0, "a timeline gathers four or more nearby documents: \(tally)")
    }

    /// Requests that expand a volume cluster and a date cluster, and brush a window, of the first
    /// documents whose graphs have them.
    static func expansions(_ host: Host, _ documents: [DocumentKey]) async throws -> [(DocumentKey, Ask)] {
        var asks: [(DocumentKey, Ask)] = []
        var foundCluster = false, foundDateCluster = false, foundRange = false
        for document in documents where !(foundCluster && foundDateCluster && foundRange) {
            for degree in [1, 3] {
                let (graph, _) = try await host.loaded(document, degree: degree)
                let (nodes, edges, _) = try await host.display(document, graph: graph, expanded: [])
                if !foundCluster, let cluster = nodes.first(where: \.isCluster) {
                    asks.append((document, Ask(degree: degree, expanded: [cluster.id])))
                    foundCluster = true
                }
                let values = CrossReferenceGraphDisplay.buildDateValues(for: nodes)
                guard CrossReferenceGraphDisplay.isTimelineEligible(centralKey: document.compositeString, dateValues: values,
                                                                    nodes: nodes) else { continue }
                let clustered = CrossReferenceGraphDisplay.dateClusteredDisplay(nodes: nodes, edges: edges, dateValues: values,
                                                                               canvasWidth: 960, canvasHeight: 560, expandedKeys: [])
                if !foundDateCluster, let dated = clustered.nodes.first(where: \.isDateCluster) {
                    asks.append((document, Ask(degree: degree, expandedDates: [dated.id])))
                    foundDateCluster = true
                }
                if !foundRange, let lower = values.values.min(), let upper = values.values.max(), upper > lower {
                    let quarter = (upper - lower) / 4
                    asks.append((document, Ask(degree: degree, domain: (lower + quarter)...(upper - quarter))))
                    foundRange = true
                }
            }
        }
        #expect(foundDateCluster && foundRange, "the fixtures have a date cluster and a dated span to brush")
        return asks
    }

    /// The first lines at which two answers part, for a failure's message.
    static func difference(_ api: [String], _ kit: [String]) -> String {
        let first = api.indices.first { $0 >= kit.count || api[$0] != kit[$0] }
        guard let index = first ?? (api.count == kit.count ? nil : min(api.count, kit.count)) else { return "the same" }
        return "line \(index): API \(index < api.count ? api[index] : "(none)") — kit \(index < kit.count ? kit[index] : "(none)")"
    }

    /// The two upstream fixes that ended S23e's workarounds, as the kit gives them at this pin (FRUS-Explorer#1934):
    /// a graph at two or three hops names the undownloaded volumes that cite the document, as at one hop (#1892), and
    /// the API lays a timeline out at the width asked, 50 pt among them, as the kit does at that width (#1893).
    @Test func theTwoUpstreamFixesHoldAtThisPin() async throws {
        let host = try await Host.open()
        let documents = try await Self.documents()
        // FRUS-Explorer#1892: the degree-1 graph's volumes, at two and three hops too.
        var citedFromElsewhere = 0
        for document in documents {
            let one = try await host.store.graph(forDocumentId: document.documentId, volumeId: document.volumeId,
                                                 downloadedVolumeIds: host.downloaded)
            guard !one.undownloadedCitingVolumeIds.isEmpty else { continue }
            citedFromElsewhere += 1
            for degree in 2...3 {
                let wider = try await host.store.expandedGraph(forDocumentId: document.documentId, volumeId: document.volumeId,
                                                               degree: degree, downloadedVolumeIds: host.downloaded)
                #expect(wider.hasUndownloadedSources && wider.inboundEdges.count == one.inboundEdges.count)
                #expect(wider.undownloadedCitingVolumeIds == one.undownloadedCitingVolumeIds, "\(document.compositeString) at \(degree)")
            }
        }
        #expect(citedFromElsewhere > 0, "the fixtures have documents cited from volumes not served")
        // FRUS-Explorer#1893: a timeline asked at 50 pt is laid out at 50, the kit's at that width.
        let narrow = Ask(degree: 3, layout: .timeline, width: 50, height: 300)
        let asked = Array(documents.prefix(60))
        let read = try await ServedFixture.run { client, _ in
            var read: [DocumentGraph] = []
            for document in asked {
                let response = try await client.execute(
                    uri: "/api/v1/volumes/\(document.volumeId)/documents/\(document.documentId)/graph?\(narrow.query)", method: .get)
                guard response.status == .ok else {
                    throw APIParityError("\(document.compositeString) \(narrow): \(response.status.code) \(String(buffer: response.body))")
                }
                read.append(try ServedFixture.decode(DocumentGraph.self, response))
            }
            return read
        }
        var timelines = 0
        for (document, graph) in zip(asked, read) {
            let api = Self.api(graph)
            let kit = try await Self.kit(host, document, narrow)
            #expect(api == kit, "\(document.compositeString) \(narrow): \(Self.difference(api, kit))")
            if let timeline = graph.timeline {
                timelines += 1
                #expect(timeline.width == 50)
            }
        }
        #expect(timelines > 0, "some of the first 60 documents draw a timeline")
    }

    /// The server's mirror of the app's view model, the order it calls the kit in and the view's few rules
    /// the answer carries, as the app's source writes them; and the browser app's network layout and timeline axis,
    /// as the view model chooses the one and the view draws the other.
    @Test func theMirrorsAreTheApps() throws {
        let model = try ProjectHistoryParityTests.app("CrossReference/CrossReferenceGraphViewModel.swift")
        NoteViewParityTests.expect(model, holds: [
            "let degree = graphDegree",
            "if !userAdjustedDegree, CrossReferenceGraphDisplay.widensSparseGraph(loadedAtDegree: degree, edgeCount: loaded.edgeCount) {",
            "degree: 2, downloadedVolumeIds: downloadedVolumeIds ) if CrossReferenceGraphDisplay.keepsWidenedGraph(widened, over: loaded) {",
            "let keys = graph.nodeMetadata.values.map { (volumeId: $0.volumeId, documentId: $0.documentId) }",
            "nodeConnectionCounts = (try? await store.connectionCounts(forKeys: keys)) ?? [:] await loadUnprintedUnits(keys: keys)",
            "let rows = (try? await pipeline.externalCitations(volumeId: key.volumeId, documentId: key.documentId)) ?? []",
            "guard let authority = CollectionAuthorityStore.shared else { return [:] }",
            "return CrossReferenceGraphDisplay.unitNodes(rowsByDocument: snapshot, authority: authority)",
            "let (nodes, edges) = CrossReferenceGraphDisplay.attachingUnits(unitsByDocument, to: built.nodes, edges: built.edges)",
            "nodeDateLabels = CrossReferenceGraphDisplay.buildDateLabels(for: nodes) nodeDateValues = CrossReferenceGraphDisplay.buildDateValues(for: nodes)",
            "if !userPickedLayoutMode { layoutMode = timelineEligible ? .timeline : .network }",
            "if layoutMode == .timeline && timelineEligible {",
            "let layoutDates = nodeDateValues.merging(clustered.clusterDateValues) { base, _ in base }",
            "return graph.inboundEdges.count { missing.contains($0.sourceVolumeId) }",
            // FRUS-Explorer#2182: the date clusters asked at the canvas's height and the layout given the clustered
            // display's edges, so the Undated band takes as many columns as it holds nodes; and the axis ends where
            // the layout ends it.
            "let clustered = CrossReferenceGraphDisplay.dateClusteredDisplay( nodes: sourceNodes, edges: sourceEdges, dateValues: nodeDateValues, canvasWidth: Double(canvasSize.width), canvasHeight: Double(canvasSize.height), expandedKeys: expandedDateClusterKeys, domain: timelineBrushRange )",
            "nodes: displayNodes, edges: displayEdges, dateValues: layoutDates, centralKey: centralKey, canvasWidth: Double(canvasSize.width), canvasHeight: Double(canvasSize.height), domain: timelineBrushRange )",
            "timelineAxisEndX = CGFloat(result.axisEndX)",
            // The network's layout: by force for more than 21 nodes, a node further out or, since FRUS-Explorer#2182,
            // an archival node, which the three columns place none of.
            "let hasExtended = displayNodes.contains { if case .extended = $0.kind { true } else { false } }",
            #"let hasArchival = displayNodes.contains(where: \.terminatesWalk) let useForce = displayNodes.count > 21 || hasExtended || hasArchival"#,
            "let values = nodeDateValues.values guard let lower = values.min(), let upper = values.max(), upper > lower else { return nil }",
            // FRUS-Explorer#1914: asked of the nodes the graph is built of, as the server asks it of `nodes`.
            "CrossReferenceGraphDisplay.isTimelineEligible(centralKey: centralKey, dateValues: nodeDateValues, nodes: baseDisplayNodes.isEmpty ? displayNodes : baseDisplayNodes)",
            "guard let meta = graph?.nodeMetadata[nodeKey], meta.citedPage == nil, let header = meta.header else { return nil }",
            // A cluster's volume by the name a reader knows it by, the catalogue's, and by its id where it lists none.
            "catalogEntry(volumeId).map { ReaderCopy.volumeName(volumeId, entry: $0) }",
            "expandedClusterKeys: expandedClusterKeys, downloadedVolumeIds: downloadedVolumeIds, volumeName: volumeName(of:) )",
        ], file: "CrossReferenceGraphViewModel.swift")
        // The reference list's sections, a row's title and whether its document opens, the panel's and the server's.
        NoteViewParityTests.expect(try ProjectHistoryParityTests.app("CrossReference/ReferenceListPanel.swift"), holds: [
            "vm.baseDisplayNodes .filter { !$0.isCentral && predicate($0) } .sorted(by: CrossReferenceGraphViewModel.precedesInReferenceList)",
            "let opens = node.isDownloaded && vm.makeEntry(for: node.id) != nil",
            "let row = DocumentHeaderDisplay.numberedRow(header: node.metadata?.header ?? node.id, number: node.metadata?.documentNumber)",
        ], file: "ReferenceListPanel.swift")
        let server = try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/CrossReferenceGraph.swift")
        NoteViewParityTests.expect(server, holds: [
            "let degree = request.chosenDegree ?? 1",
            "if request.chosenDegree == nil, CrossReferenceGraphDisplay.widensSparseGraph(loadedAtDegree: degree, edgeCount: loaded.edgeCount) {",
            "if CrossReferenceGraphDisplay.keepsWidenedGraph(wider, over: loaded) {",
            "let keys = loaded.nodeMetadata.values.map { (volumeId: $0.volumeId, documentId: $0.documentId) }",
            "let counts = (try? await store.connectionCounts(forKeys: keys)) ?? [:]",
            "let rows = (try? await pipeline.externalCitations(volumeId: key.volumeId, documentId: key.documentId)) ?? []",
            "return CrossReferenceGraphDisplay.unitNodes(rowsByDocument: rowsByDocument, authority: authority)",
            "let (nodes, edges) = CrossReferenceGraphDisplay.attachingUnits(units, to: built.nodes, edges: built.edges)",
            "let layout = request.chosenLayout ?? (eligible ? .timeline : .network)",
            "if layout == .timeline && eligible {",
            "let clustered = CrossReferenceGraphDisplay.dateClusteredDisplay( nodes: nodes, edges: edges, dateValues: dateValues, canvasWidth: width, canvasHeight: request.height, expandedKeys: Set(request.expandedDateClusters), domain: request.domain)",
            "let layoutDates = dateValues.merging(clustered.clusterDateValues) { base, _ in base }",
            "let result = CrossReferenceGraphDisplay.timelineLayout( nodes: clustered.nodes, edges: clustered.edges, dateValues: layoutDates, centralKey: centralKey, canvasWidth: width, canvasHeight: request.height, domain: request.domain)",
            "axisY: result.axisY, axisEndX: result.axisEndX, hasParkedNodes: result.hasParkedNodes,",
            "undownloadedCitingCount: loaded.inboundEdges.count { missing.contains($0.sourceVolumeId) }",
            "guard let meta = metadata, meta.citedPage == nil, meta.header != nil else { return false }",
            "nodes.filter { !$0.isCentral && belongs($0) }.sorted(by: CrossReferenceGraphDisplay.precedesInReferenceList).map(\\.id)",
            "opens: node.isDownloaded && opensEntry(metadata),",
            "let row = DocumentHeaderDisplay.numberedRow(header: node.metadata?.header ?? node.id, number: node.metadata?.documentNumber)",
            "volumeName: { GraphNames.volume($0, resources: resources) },",
            "expandedClusterKeys: Set(request.expandedClusters), downloadedVolumeIds: downloaded, volumeName: volumeName)",
        ], file: "CrossReferenceGraph.swift")
        // A node's first label line, the view's `labelText(for:)`, and the server's.
        let view = try ProjectHistoryParityTests.app("CrossReference/CrossReferenceGraphView.swift")
        NoteViewParityTests.expect(view, holds: [
            #"return CountCopy.phrase(count, one: String(localized: "graph.node.cluster.docsLabel.one", defaultValue: "%@ doc"), many: String(localized: "graph.node.cluster.docsLabel.many", defaultValue: "%@ docs"))"#,
            #"return CountCopy.phrase(count, one: String(localized: "graph.node.dateCluster.label.one", defaultValue: "%1$@ doc · %2$@"), many: String(localized: "graph.node.dateCluster.label.many", defaultValue: "%1$@ docs · %2$@"), then: [periodLabel])"#,
            #"if let page = node.metadata?.citedPage {"#,
            #"String(localized: "graph.node.page %lld", defaultValue: "p. %lld"), Int64(page)"#,
            #"} else if let num = node.metadata?.documentNumber {"#,
            #"String(localized: "graph.node.docNumber %@", defaultValue: "Doc. %@"), num"#,
            "} else if let header = node.metadata?.header { let trimmed = header.trimmingCharacters(in: .whitespaces) return GraphNodeLabels.shortLabel(trimmed, limit: 20) } return \"\"",
        ], file: "CrossReferenceGraphView.swift")
        // The browser app's network layout, the view model's choice of it (FRUS-Explorer#2182), and the timeline's axis
        // line, the view's, from 40 points in to where the layout ends it.
        NoteViewParityTests.expect(try ProjectHistoryParityTests.web("graph/graphRules.ts"), holds: [
            "const hasExtended = nodes.some((node) => node.kind === 'extended');",
            "const hasArchival = nodes.some(terminatesWalk); return nodes.length > 21 || hasExtended || hasArchival;",
        ], file: "graphRules.ts")
        NoteViewParityTests.expect(view, holds: [
            "axis.move(to: CGPoint(x: 40, y: axisY)) axis.addLine(to: CGPoint(x: max(snapshot.axisEndX, 40), y: axisY))",
        ], file: "CrossReferenceGraphView.swift")
        NoteViewParityTests.expect(try ProjectHistoryParityTests.web("graph/GraphCanvas.tsx"), holds: [
            "decor('decor:axis-start', 40, timeline.axisY, 'axis-end'); decor('decor:axis-end', Math.max(timeline.axisEndX, 40), timeline.axisY, 'axis-end');",
        ], file: "GraphCanvas.tsx")
        NoteViewParityTests.expect(server, holds: [
            #"text = CountCopy.phrase(count, one: appWords("graph.node.cluster.docsLabel.one", "%@ doc"), many: appWords("graph.node.cluster.docsLabel.many", "%@ docs"), locale: SearchItem.locale)"#,
            #"text = CountCopy.phrase(count, one: appWords("graph.node.dateCluster.label.one", "%1$@ doc · %2$@"), many: appWords("graph.node.dateCluster.label.many", "%1$@ docs · %2$@"), then: [periodLabel], locale: SearchItem.locale)"#,
            "if let page = node.metadata?.citedPage {", #"text = "p. \(page)""#,
            "} else if let num = node.metadata?.documentNumber {", #"text = "Doc. \(num)""#,
            "} else if let header = node.metadata?.header { let trimmed = header.trimmingCharacters(in: .whitespaces) text = GraphNodeLabels.shortLabel(trimmed, limit: 20)",
        ], file: "CrossReferenceGraph.swift")
    }

    /// The browser app's words for the graph, `copy.ts`'s `graph` block, beside the app's, each where the app's source writes
    /// it under its key.
    @Test func theBrowsersWordsAreTheApps() throws {
        let view = try ProjectHistoryParityTests.app("CrossReference/CrossReferenceGraphView.swift")
        let panel = try ProjectHistoryParityTests.app("CrossReference/ReferenceListPanel.swift")
        let block = try NoteViewParityTests.block("graph", of: NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let words: [(app: String, key: String, text: String, web: String)] = [
            (view, "graph.title", "Cross-References", "title: 'Cross-References',"),
            (view, "graph.error.title", "The Graph Didn’t Load", "error: 'The Graph Didn’t Load',"),
            (view, "graph.empty.title", "No References", "empty: 'No References',"),
            (view, "graph.empty.detail", "This document has no recorded cross-references.", "emptyDetail: 'This document has no recorded cross-references.',"),
            (view, "graph.layout.a11y", "Graph layout", "layout: 'Graph layout',"),
            (view, "graph.layout.timeline", "Timeline", "layouts: { timeline: 'Timeline',"),
            (view, "graph.layout.network", "Network", "network: 'Network' },"),
            (view, "graph.layout.help", "Timeline places each document at its date. Network places documents by their connections. Timeline is dimmed when too few documents have dates.", "layoutHelp: 'Timeline places each document at its date. Network places documents by their connections. Timeline is dimmed when too few documents have dates.',"),
            (view, "graph.degree.depthLabel", "Depth:", "depthLabel: 'Depth:',"),
            (view, "graph.degree.a11y", "Reference depth", "depth: 'Reference depth',"),
            (view, "graph.degree.oneHop", "1 hop", "degrees: { 1: '1 hop',"),
            (view, "graph.degree.twoHops", "2 hops", "2: '2 hops',"),
            (view, "graph.degree.threeHops", "3 hops", "3: '3 hops' } as Record<number, string>,"),
            (view, "graph.degree.1.help", "Direct inbound and outbound references only", "degreeHelp: { 1: 'Direct inbound and outbound references only',"),
            (view, "graph.degree.2.help", "Add references to and from each direct neighbor", "2: 'Add references to and from each direct neighbor',"),
            (view, "graph.degree.3.help", "Extend one further hop from each 2nd-degree node", "3: 'Extend one further hop from each 2nd-degree node', } as Record<number, string>,"),
            (view, "graph.autoExpanded.note", "Few direct references, so this shows 2 hops", "widened: 'Few direct references, so this shows 2 hops',"),
            (view, "graph.resetView.a11y", "Reset view", "resetView: 'Reset view',"),
            (view, "graph.resetView.help", "Restore the graph’s pan and zoom to their original position", "resetViewHelp: 'Restore the graph’s pan and zoom to their original position',"),
            (view, "graph.timeline.undated", "Undated", "undated: 'Undated',"),
            (view, "graph.legend.a11y", "Graph legend", "legend: 'Graph legend',"),
            (view, "graph.legend.inbound", "Cites this document", "legendInbound: 'Cites this document',"),
            (view, "graph.legend.outbound", "Cited by this document", "legendOutbound: 'Cited by this document',"),
            (view, "graph.legend.extended", "Further hops", "legendExtended: 'Further hops',"),
            (view, "graph.legend.arrow.short", "Points to the cited document", "legendArrow: 'Points to the cited document',"),
            (view, "graph.legend.size", "Size = connection count", "legendSize: 'Size = connection count',"),
            (view, "graph.legend.unit.short", "Not printed", "legendUnit: 'Not printed',"),
            (view, "graph.a11y.section.inbound", "Inbound References", "sections: { inbound: 'Inbound References',"),
            (view, "graph.a11y.section.outbound", "Outbound References", "outbound: 'Outbound References',"),
            (view, "graph.a11y.section.extended", "Further hops", "extended: 'Further hops' },"),
            (panel, "graph.list.inbound", "Cites This Document", "list: { inbound: 'Cites This Document',"),
            (panel, "graph.list.outbound", "Cited By This Document", "outbound: 'Cited By This Document',"),
            (panel, "graph.list.extended", "Further Hops", "extended: 'Further Hops' },"),
            (panel, "graph.list.row.hint", "Highlights this document in the graph", "listRowHint: 'Highlights this document in the graph',"),
            (panel, "graph.list.cluster.hint", "Expands this volume’s documents", "listClusterHint: 'Expands this volume’s documents',"),
            (panel, "graph.list.open.a11y", "Open document", "open: 'Open document',"),
            (panel, "graph.detail.placeholder", "Select a document in the graph or the list below to see its details.", "detailPlaceholder: 'Select a document in the graph or the list below to see its details.',"),
            (view, "graph.context.referencedIn", "Referenced in", "referencedIn: 'Referenced in',"),
            (view, "graph.context.referencesFrom", "References from", "referencesFrom: 'References from',"),
            (view, "graph.context.extendedRef", "Extended reference", "extendedReference: 'Extended reference',"),
            (view, "graph.context.context", "Context", "context: 'Context',"),
            (view, "graph.context.unprinted", "Not printed", "unprinted: 'Not printed',"),
            (view, "graph.context.centralFile", "Central file, not printed", "centralFile: 'Central file, not printed',"),
            (view, "graph.context.showMore", "Show more", "showMore: 'Show more',"),
            (view, "graph.context.showLess", "Show less", "showLess: 'Show less',"),
            (view, "graph.cluster.expand", "Expand Cluster", "expandCluster: 'Expand Cluster',"),
            (view, "graph.dateCluster.expand", "Expand Date Group", "expandDateGroup: 'Expand Date Group',"),
            (view, "graph.node.recenter", "Recenter", "recenter: 'Recenter',"),
            (view, "graph.node.viewDocument", "View Document", "viewDocument: 'View Document',"),
            (view, "graph.info.a11y", "About this graph", "about: 'About this graph',"),
            (view, "graph.info.heading", "About the Cross-Reference Graph", "aboutHeading: 'About the Cross-Reference Graph',"),
            (view, "graph.info.what.title", "What the graph shows", "[ 'What the graph shows',"),
            (view, "graph.info.edges.title", "Edge context", "[ 'Edge context',"),
            (view, "graph.info.timeline.title", "Timeline and Network layouts", "[ 'Timeline and Network layouts',"),
            (view, "graph.info.degree.title", "Depth", "[ 'Depth',"),
            (view, "graph.info.degree.body.phone", "1 hop shows only direct references to and from the central document. 2 hops adds the neighbors of those documents. 3 hops extends one hop further.", "'1 hop shows only direct references to and from the central document. 2 hops adds the neighbors of those documents. 3 hops extends one hop further.', ],"),
            (view, "graph.info.interact.title", "Navigating the graph", "[ 'Navigating the graph',"),
        ]
        for word in words {
            #expect(NoteViewParityTests.writes(word.app, word.key, word.text), "the app writes \(word.key) as \(word.text)")
            #expect(block.contains(NoteViewParityTests.flattened(word.web)), "copy.ts's graph block holds \(word.web)")
        }
        // An edge's references by their count, through the app's two forms.
        #expect(NoteViewParityTests.writes(view, "graph.edge.refCount.one", "%@ separate reference"))
        #expect(NoteViewParityTests.writes(view, "graph.edge.refCount.many", "%@ separate references"))
        #expect(block.contains("separateReferences: (count: number) => `${count.toLocaleString('en-US')} separate ${count === 1 ? 'reference' : 'references'}`,"))
        // Where the web's words are its own: a server holds volumes, and none is there to download; the canvas draws no icon in
        // a node; a line is read by a click on it or by the keyboard, from the document's details; and a page has neither a
        // main window nor a menu on a right-click.
        let counted = "`${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'} in ${volumes.toLocaleString('en-US')} ${volumes === 1 ? 'volume' : 'volumes'} this server does not hold also ${ count === 1 ? 'cites this one. It is shown without a title.' : 'cite this one. They are shown without titles.' }`,"
        let own: [(key: String, text: String, web: String)] = [
            ("graph.info.what.body", #"Nodes are either FRUS documents or archival locations of documents referenced in FRUS documents. Light blue nodes represent incoming cross-references from other FRUS documents. Orange nodes represent outgoing cross-references to other FRUS documents. Teal nodes with the building icon represent outgoing archival references. Gray nodes are 2nd- or 3rd-degree neighbors. Larger nodes have more connections in the volumes you’ve indexed. Each arrow points at the document being cited."#,
             #"'Nodes are either FRUS documents or archival locations of documents referenced in FRUS documents. Light blue nodes represent incoming cross-references from other FRUS documents. Orange nodes represent outgoing cross-references to other FRUS documents. Teal nodes represent outgoing archival references. Gray nodes are 2nd- or 3rd-degree neighbors. Larger nodes have more connections in the volumes this server has indexed. Each arrow points at the document being cited.',"#),
            ("graph.info.edges.body", #"Wherever feasible, lines between nodes carry the original footnote or editorial-note text that contains the reference that connects them. Hover over or tap the middle of a line to read it. A thicker line means the two documents are linked by several separate references."#,
             #"'Wherever feasible, lines between nodes carry the original footnote or editorial-note text that contains the reference that connects them. Select a line, or a document, to read it. A thicker line means the two documents are linked by several separate references.',"#),
            ("graph.info.timeline.body", #"Timeline mode places each document at its date along a horizontal time axis. Outgoing references usually sit to the left, since they are earlier. Incoming references usually sit to the right, since they are later. A cited page number sits at the dates of the documents printed on it. The app places and labels a document or page in a volume you have not downloaded at the dates it can access from its existing data, often only its enclosing volume’s span. Documents with no recorded date go in the Undated column. Network mode arranges nodes by their connections alone."#,
             #"'Timeline mode places each document at its date along a horizontal time axis. Outgoing references usually sit to the left, since they are earlier. Incoming references usually sit to the right, since they are later. A cited page sits at the dates of the documents printed on it. A document or page in a volume this server does not hold sits at the dates the server has for it, often only its volume’s span, which its label then shows. Documents with no recorded date go in the Undated column. Network mode arranges nodes by their connections alone.',"#),
            ("graph.info.interact.body.v2", #"Click a node to see its details. Right-click to recenter the graph on that document or open it in the main window. Use drag to pan.\n\nTeal nodes are archival material the editors pointed to in a footnote but did not print. There is no document behind one, so the walk ends there (unless you track the cited record down yourself in the archives).\n\nThis graph draws three kinds of archival citation: State Department lot files, collections in the presidential libraries, and the central files cited by decimal number, such as 681.8229/8–2950 — the usual practice in the earlier volumes, and still most archival footnotes in the volumes covering the 1950s — or, from February 1963, by Subject-Numeric file, such as POL 27 VIET S. Opening a lot-file or library node shows the collection’s record. A central-file node is labeled by the number or code alone, with no subject beside it. A citation that was read but could not be matched is left off rather than drawn as a guess."#,
             #"'Click a node to see its details; Recenter redraws the graph around that document, and Back returns to the one before. Drag to pan and scroll to zoom. From the keyboard, the arrow keys move from node to node, and Enter shows a document’s details or expands a cluster. The reference list beside the graph lists every document it draws.\n\nTeal nodes are archival material the editors pointed to in a footnote but did not print. There is no document behind one, so the walk ends there (unless you track the cited record down yourself in the archives).\n\nThis graph draws three kinds of archival citation: State Department lot files, collections in the presidential libraries, and the central files cited by decimal number, such as 681.8229/8–2950 — the usual practice in the earlier volumes, and still most archival footnotes in the volumes covering the 1950s — or, from February 1963, by Subject-Numeric file, such as POL 27 VIET S. A central-file node is labeled by the number or code alone, with no subject beside it. A citation that was read but could not be matched is left off rather than drawn as a guess.',"#),
            ("graph.info.undownloaded.title", #"Undownloaded volumes"#, #"'Volumes this server does not hold',"#),
            ("graph.info.undownloaded.body", #"A reference can point to a document in a volume you have not downloaded. The graph still shows it, because the connection was recorded when the citing volume was indexed. Those nodes have a dashed border and a struck-through cloud icon. Select one to download its volume from the info panel.\n\nUsing bundled series-wide cross-reference data, the app displays documents that cite this one even when their volumes are not on your device. They carry a dashed border and appear without titles or footnote text until you download their volumes; an orange banner at the top of the graph counts them. The 2nd- and 3rd-degree neighbors come only from volumes you have indexed, so download and index more volumes to fill in those links."#,
             #"'A reference can point to a document in a volume this server does not hold. The graph still shows it, because the connection was recorded when the citing volume was indexed. Those nodes have a dashed border.\n\nUsing bundled series-wide cross-reference data, the graph displays documents that cite this one even when this server does not hold their volumes. They carry a dashed border and appear without titles or footnote text; an orange banner at the top of the graph counts them. The 2nd- and 3rd-degree neighbors come only from volumes this server holds.',"#),
            ("graph.banner.undownloaded", #"Some volumes that may reference this document have not been downloaded."#,
             #"undownloaded: 'Some volumes that may reference this document are not on this server.',"#),
            ("graph.banner.undownloaded.oneVolume.one %@", #"%@ document in a volume you have not downloaded also cites this one. It is shown without its title until you download the volume."#, counted),
            ("graph.banner.undownloaded.oneVolume.many %@", #"%@ documents in a volume you have not downloaded also cite this one. They are shown without titles until you download the volume."#, counted),
            ("graph.banner.undownloaded.volumes %@ %@", #"%1$@ documents in %2$@ volumes you have not downloaded also cite this one. They are shown without titles until you download them."#, counted),
        ]
        for word in own {
            #expect(NoteViewParityTests.writes(view, word.key, word.text), "the app writes \(word.key) as \(word.text)")
            #expect(block.contains(NoteViewParityTests.flattened(word.web)), "copy.ts's graph block holds \(word.web)")
        }
    }
}
