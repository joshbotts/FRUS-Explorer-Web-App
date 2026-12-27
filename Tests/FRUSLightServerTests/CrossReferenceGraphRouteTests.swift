// The cross-reference graph's route (PLAN's S23e), over the synthetic export: what a request may ask and
// what is refused, the canvas a timeline is laid out on, at any width since the kit lays one out at any
// (FRUS-Explorer#1893, fixed by #1934), a gathered volume by its name, and the answer while no index is served. The graph
// itself is held to the kit's over the fixture index in `CrossReferenceGraphParityTests`.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CrossReferenceGraphRouteTests {
    static let volume = UserHalfSearchTests.volume

    @Test func theGraphsRequestsAndRefusals() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let base = "/api/v1/volumes/\(Self.volume)/documents/d1/graph"
            let graph = try decode(DocumentGraph.self, try await client.execute(uri: base, method: .get))
            #expect(graph.centralKey == "\(Self.volume)/d1" && graph.chosenDegree == nil && graph.chosenLayout == nil)
            // What the page's title names it by, and its volume as a reader knows it (PLAN's S42d).
            #expect(graph.subtitle == "1961-63 v6 · Doc 1" && graph.nodes.first?.volumeName == "FRUS, 1961–1963, vol. VI")
            #expect(graph.nodes.first?.id == graph.centralKey && graph.nodes.first?.kind == "central" && graph.nodes.first?.degree == 0)
            #expect(graph.degree == (graph.widened ? 2 : 1))
            #expect(graph.layout == (graph.timelineEligible ? "timeline" : "network") && (graph.timeline != nil) == graph.timelineEligible)
            // The degree and layout chosen are kept, and answered as chosen.
            let deep = try decode(DocumentGraph.self, try await client.execute(uri: "\(base)?degree=3&layout=network", method: .get))
            #expect(deep.chosenDegree == 3 && deep.degree == 3 && !deep.widened && deep.chosenLayout == "network")
            #expect(deep.layout == "network" && deep.timeline == nil)
            for (query, code) in [
                ("degree=0", "INVALID_PARAMETER"), ("degree=4", "INVALID_PARAMETER"), ("degree=two", "INVALID_PARAMETER"),
                ("layout=circle", "INVALID_PARAMETER"), ("width=0", "INVALID_PARAMETER"), ("height=4097", "INVALID_PARAMETER"),
                ("expand=everything", "INVALID_PARAMETER"), ("expand=cluster/inbound/", "INVALID_PARAMETER"),
                ("expandDates=cluster/inbound/frus1961-63v06", "INVALID_PARAMETER"), ("from=1", "INVALID_PARAMETER"),
                ("from=5&to=5", "INVALID_PARAMETER"), ("from=-1e12&to=1", "INVALID_PARAMETER"), ("from=1&to=1e300", "INVALID_PARAMETER"), ("from=a&to=b", "INVALID_PARAMETER"), ("from=nan&to=1", "INVALID_PARAMETER"),
                ("degree=1&degree=2", "INVALID_PARAMETER"), ("scope=all", "UNKNOWN_PARAMETER"),
            ] {
                #expect(problemCode(try await client.execute(uri: "\(base)?\(query)", method: .get)) == code, "\(query)")
            }
            let many = (0...CrossReferenceGraphRoutes.maximumExpanded).map { "expand=cluster/inbound/v\($0)" }.joined(separator: "&")
            #expect(problemCode(try await client.execute(uri: "\(base)?\(many)", method: .get)) == "INVALID_PARAMETER")
            #expect(problemCode(try await client.execute(uri: "/api/v1/volumes/frus1800nowhere/documents/d1/graph", method: .get)) == "VOLUME_NOT_FOUND")
            let long = String(repeating: "d", count: 257)
            #expect(problemCode(try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/documents/\(long)/graph", method: .get))
                    == "INVALID_PARAMETER")
            // A document the index does not hold is still drawn, with what the bundled index says cites it.
            let unheld = try decode(DocumentGraph.self, try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/documents/d999/graph", method: .get))
            #expect(unheld.nodes.first?.kind == "central" && unheld.nodes.first?.opens == false)
        }
        let waiting = try await UserDataFixture()
        defer { withExtendedLifetime(waiting) {} }
        try await waiting.app.test(.router) { client in
            let response = try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/documents/d1/graph", method: .get)
            #expect(response.status == .serviceUnavailable && problemCode(response) == "INDEX_NOT_READY")
        }
    }

    /// References gathered by volume, over 30 of them: the export's d1 cited by 31 documents of one volume and by one of a
    /// volume no catalogue lists, and citing one of another.
    static let gathered = """
        WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 31)
            INSERT INTO cross_references (source_volume_id, source_document_id, target_volume_id, target_document_id)
            SELECT 'frus1952-54v02p1', 'd' || i, 'frus1961-63v06', 'd1' FROM n;
        INSERT INTO cross_references (source_volume_id, source_document_id, target_volume_id, target_document_id)
            VALUES ('frus1800nowhere', 'd1', 'frus1961-63v06', 'd1'), ('frus1961-63v06', 'd1', 'frus1955-57v24', 'd12');
        """

    /// A gathered volume's documents are said to be from the volume by the name a reader knows it by, by the short form of its
    /// id where the catalogue doesn't list it (PLAN's S42d), and one of them as one (the app's row L176); opened, the volume's
    /// documents stand in its place, each named by its volume and its number, since the index has no head for it.
    @Test func aGatheredVolumeIsNamed() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.gathered)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let base = "/api/v1/volumes/\(Self.volume)/documents/d1/graph?degree=1&layout=network"
            let graph = try decode(DocumentGraph.self, try await client.execute(uri: base, method: .get))
            let clusters = Dictionary(uniqueKeysWithValues: graph.nodes.filter { $0.kind.hasPrefix("cluster") }.map { ($0.id, $0) })
            for (key, volume, label, title) in [
                ("cluster/inbound/frus1952-54v02p1", "frus1952-54v02p1", "31 inbound documents from FRUS, 1952–1954, vol. II, pt. 1", "31 docs"),
                ("cluster/inbound/frus1800nowhere", "frus1800nowhere", "1 inbound document from 1800 nowhere", "1 doc"),
                ("cluster/outbound/frus1955-57v24", "frus1955-57v24", "1 outbound document to FRUS, 1955–1957, vol. XXIV", "1 doc"),
            ] {
                let cluster = try #require(clusters[key], "\(clusters.keys.sorted())")
                #expect(cluster.label == label && cluster.title == title && cluster.volumeId == volume, "\(cluster)")
            }
            let opened = try decode(DocumentGraph.self, try await client.execute(
                uri: "\(base)&expand=cluster/inbound/frus1952-54v02p1", method: .get))
            #expect(opened.nodes.count { $0.kind == "inbound" && $0.volumeId == "frus1952-54v02p1" } == 31)
            #expect(!opened.nodes.contains { $0.id == "cluster/inbound/frus1952-54v02p1" })
            let seventh = try #require(opened.nodes.first { $0.id == "frus1952-54v02p1/d7" })
            #expect(seventh.rowTitle == "FRUS, 1952–1954, vol. II, pt. 1, Doc. 7" && seventh.label == "Inbound: \(seventh.rowTitle)" && seventh.header == nil)
        }
    }

    /// The request's state as the route reads it: the canvas, the clusters and the brushed window.
    @Test func aRequestsStateIsReadAsTheViewModelHoldsIt() throws {
        let plain = try CrossReferenceGraphRoutes.graphRequest(try FormQuery(nil))
        #expect(plain == GraphRequest())
        #expect(plain.width == 960 && plain.height == 560 && plain.chosenDegree == nil && plain.chosenLayout == nil && plain.domain == nil)
        let asked = try CrossReferenceGraphRoutes.graphRequest(try FormQuery(
            "degree=2&layout=timeline&width=50&height=300&expand=cluster/outbound/frus1952-54v02p1&expandDates=datecluster/frus1961-63v06/d4&from=-1.5&to=2e3"))
        #expect(asked.chosenDegree == 2 && asked.chosenLayout == .timeline && asked.width == 50 && asked.height == 300)
        #expect(asked.expandedClusters == ["cluster/outbound/frus1952-54v02p1"] && asked.expandedDateClusters == ["datecluster/frus1961-63v06/d4"])
        #expect(asked.domain == -1.5...2_000)
    }

    /// A timeline is laid out at the width asked, a canvas narrower than 116 pt too, where the kit's layout trapped
    /// until FRUS-Explorer#1934 kept its tick range's ends in order (#1893): every node placed, and from 116 pt
    /// every node within the canvas.
    @Test func aTimelineIsLaidOutAtTheWidthAsked() throws {
        let nodes = [
            DisplayNode(id: "v/d1", kind: .central, metadata: nil, isDownloaded: true, degree: 0),
            DisplayNode(id: "v/d2", kind: .inbound, metadata: nil, isDownloaded: true),
            DisplayNode(id: "v/d3", kind: .outbound, metadata: nil, isDownloaded: true),
        ]
        let edges = [DisplayEdge(source: "v/d2", target: "v/d1", referenceType: .footnote, context: nil),
                     DisplayEdge(source: "v/d1", target: "v/d3", referenceType: .footnote, context: nil)]
        let dates: [String: TimeInterval] = ["v/d1": 0, "v/d2": 86_400, "v/d3": -86_400]
        for asked in [1.0, 50, 115, 116, 117, 900] {
            var request = GraphRequest()
            request.width = asked
            let timeline = CrossReferenceGraphRoutes.laidOutTimeline(nodes: nodes, edges: edges, dateValues: dates, centralKey: "v/d1",
                                                                     request: request, counts: [:], metadata: [:])
            #expect(timeline.width == asked && timeline.positions.count == 3, "\(asked)")
            if asked >= 116 {
                #expect(timeline.positions.values.allSatisfy { $0.x >= 0 && $0.x <= asked }, "\(asked): \(timeline.positions)")
            }
        }
    }

    /// A node's first label line and whether it opens, as the app's view and view model decide them.
    @Test func aNodesLabelAndWhetherItOpens() {
        func node(_ kind: DisplayNode.Kind, _ meta: CrossReferenceNodeMetadata?) -> DisplayNode {
            DisplayNode(id: meta?.nodeKey ?? "x", kind: kind, metadata: meta, isDownloaded: true)
        }
        let numbered = CrossReferenceNodeMetadata(documentId: "d4", volumeId: "v", documentNumber: "4", header: "4. Telegram", dateline: nil)
        let headed = CrossReferenceNodeMetadata(documentId: "d5", volumeId: "v", documentNumber: nil,
                                                header: " Memorandum From the Secretary of State to the President ", dateline: nil)
        let page = CrossReferenceNodeMetadata(documentId: "pg_531", volumeId: "frus1943v03", documentNumber: nil,
                                              header: "1943, vol. III, p. 531", dateline: nil, citedPage: 531)
        let bare = CrossReferenceNodeMetadata(documentId: "d6", volumeId: "v", documentNumber: nil, header: nil, dateline: nil)
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.inbound, numbered)) == "Doc. 4")
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.outbound, headed)) == "Memorandum From the…")
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.extended, page)) == "p. 531")
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.inbound, bare)) == nil)
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.clusterInbound(volumeId: "v", count: 31), nil)) == "31 docs")
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.dateCluster(label: "Jun 1967", count: 5, memberKeys: []), nil)) == "5 docs · Jun 1967")
        // One document as one, and thousands grouped.
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.clusterOutbound(volumeId: "v", count: 1), nil)) == "1 doc")
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.dateCluster(label: "Jun 1967", count: 1, memberKeys: []), nil)) == "1 doc · Jun 1967")
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.clusterInbound(volumeId: "v", count: 1_234), nil)) == "1,234 docs")
        #expect(CrossReferenceGraphRoutes.labelText(for: node(.unit(collectionId: "c1", name: "Lot 59 D 95"), nil)) == nil)
        #expect(CrossReferenceGraphRoutes.opensEntry(numbered) && CrossReferenceGraphRoutes.opensEntry(headed))
        #expect(!CrossReferenceGraphRoutes.opensEntry(page) && !CrossReferenceGraphRoutes.opensEntry(bare) && !CrossReferenceGraphRoutes.opensEntry(nil))
    }

    /// Where the kit's words hold the name of a volume's file, the node's hold the volume's own (PLAN's S42d;
    /// FRUS-Explorer#2384): in its row, in its detail and in what a screen reader says of it.
    @Test func noNodeIsNamedByItsVolumesFile() {
        func encoded(_ volumeId: String, _ documentId: String, header: String? = nil, page: Int? = nil,
                     volume: String) -> DocumentGraph.Node {
            let meta = CrossReferenceNodeMetadata(documentId: documentId, volumeId: volumeId, documentNumber: nil, header: header,
                                                  dateline: nil, citedPage: page)
            return CrossReferenceGraphRoutes.node(
                DisplayNode(id: meta.nodeKey, kind: .inbound, metadata: meta, isDownloaded: false),
                dateLabel: nil, dateValue: nil, connectionCount: nil, metadata: meta, volumeName: { $0 == volumeId ? volume : nil })
        }
        // A document with no head here, as every document of a volume this server doesn't hold, numbered or not.
        let document = encoded("frus1961-63v05", "d134", volume: "FRUS, 1961–1963, vol. V")
        #expect(document.rowTitle == "FRUS, 1961–1963, vol. V, Doc. 134" && document.label == "Inbound: FRUS, 1961–1963, vol. V, Doc. 134")
        #expect(document.header == nil && document.volumeName == "FRUS, 1961–1963, vol. V" && document.id == "frus1961-63v05/d134")
        #expect(encoded("frus1961-63v05", "persons", volume: "FRUS, 1961–1963, vol. V").rowTitle == "FRUS, 1961–1963, vol. V, persons")
        // A page of a volume the catalogue doesn't list, which the kit's title names by its id, and one with no title at all.
        let page = encoded("frus1977-80v05", "pg_531", header: "frus1977-80v05, p. 531", page: 531, volume: "1977-80 v5")
        #expect(page.rowTitle == "1977-80 v5, p. 531" && page.header == page.rowTitle && page.label == "Inbound: 1977-80 v5, p. 531")
        #expect(encoded("frus1977-80v05", "pg_III", volume: "1977-80 v5").rowTitle == "1977-80 v5, p. III")
        // Words that name no file stay the kit's: a page of a volume the catalogue lists, and a document's head.
        #expect(encoded("frus1943v03", "pg_531", header: "1943, vol. III, p. 531", page: 531, volume: "FRUS, 1943, vol. III").rowTitle
                == "1943, vol. III, p. 531")
        let headed = encoded("frus1943v03", "d5", header: "Memorandum of Conversation", volume: "FRUS, 1943, vol. III")
        #expect(headed.rowTitle == "Memorandum of Conversation" && headed.header == headed.rowTitle)
    }
}
