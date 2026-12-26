// Series Maps' Cross-References (PLAN's S34e) through the API, held to the kits' own reading of the same files apart from
// the server, as `SeriesMapsParityTests` holds the Timeline: under each scope, a president's term among them, the graph's
// counts, the line under it, its most cited with their names, its table and its markers; the points', the links' and a
// scope's bytes, each link's state the kit's; the labels for views of several sizes, a narrow window's among them, placed
// by the kit's `SeriesGraph.LabelLayout` from measured lines as the app's `SeriesGraphLabels` measures them, and clear of
// the key (L100); a click's document and a row's card, with the documents it cites and those that cite it; the frame a
// set's scope is owed (L80); and the graph's CSV and its figure's plate, over the whole graph and over parts of it, a
// small scope's markers among them.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import SemanticVectorsKit
import Testing

@testable import FRUSLightAPI

extension SeriesMapsParityTests {
    /// The graph as the app's `loadGraph` reads it, through the readers' own accessors rather than the server's copies.
    struct Graph {
        let positions: [SIMD2<Int16>]
        let citedBy: [UInt32]
        let groups: SeriesGraph.Groups

        init(_ kit: Kit) {
            let layout = kit.series.layout
            positions = (0..<layout.rowCount).compactMap { row in layout.position(at: row).map { SIMD2($0.x, $0.y) } }
            citedBy = SeriesGraph.citedBy(links: kit.series.links)
            groups = SeriesGraph.groups(links: kit.series.links)
        }
    }

    /// A scope small enough that the graph marks each of its documents: *Foreign Relations*, 1969–1976, volume XXXVIII,
    /// Part 1, 84 documents of which every one lies above the graph's middle.
    static var small: Scope { Scope(query: "volume=frus1969-76v38p1", volumes: ["frus1969-76v38p1"]) }

    /// A request's status and the API's code for it, as the route tests read a refusal.
    static func refusal(_ client: any TestClientProtocol, _ uri: String) async throws -> (Int, String) {
        let response = try await client.execute(uri: uri, method: .get)
        let code = (try? JSONDecoder().decode(APIProblem.Body.self, from: Data(buffer: response.body)))?.code ?? ""
        return (Int(response.status.code), code)
    }

    /// A volume's label apart, as the graph's labels and cards name it: its topic uncut, its runs of white space single
    /// spaces, and its tag, or its id where the catalogue does not describe it.
    static func volumeParts(_ kit: Kit, _ volume: String) -> (topic: String, tag: String) {
        let parts = kit.catalogue[volume].map {
            VolumeLabels.distilledVolumeLabelParts(volumeId: $0.volumeId, subseries: $0.subseries, title: $0.displayTitle)
        }
        return (parts.map { $0.topic.split(whereSeparator: \.isWhitespace).joined(separator: " ") } ?? "", parts?.tag ?? volume)
    }

    /// The scope's most cited as the graph names them (`SeriesGraphLabels.named`).
    static func named(_ kit: Kit, _ rows: [Int], _ graph: Graph) -> [SeriesGraphAnswer.Named] {
        rows.enumerated().compactMap { offset, row in
            guard let key = kit.index.document(at: row) else { return nil }
            let (topic, tag) = volumeParts(kit, key.volumeID)
            let citedBy = "Cited by " + CountCopy.documents(Int(graph.citedBy[row]), locale: SearchItem.locale)
            let position = row < graph.positions.count ? graph.positions[row] : nil
            return SeriesGraphAnswer.Named(
                row: row, rank: offset + 1, volumeId: key.volumeID, documentId: key.documentID, topic: topic, tag: tag,
                name: SeriesMapsExport.documentName(volumeTitle: topic.isEmpty ? tag : topic + " · " + tag,
                                                    volumeID: key.volumeID, documentID: key.documentID),
                citedBy: citedBy, detail: key.documentID + " · " + citedBy,
                x: position.map { Int($0.x) }, y: position.map { Int($0.y) })
        }
    }

    @Test func theGraphIsTheKits() async throws {
        let kit = try Kit.open()
        let graph = Graph(kit)
        let links = kit.series.links
        #expect(graph.positions.count == kit.series.layout.rowCount && graph.positions.count == kit.series.index.rowCount)
        // The points as the map's are sent, six bytes a row; the links as the file holds them, footnotes first.
        let points: [UInt8] = graph.positions.flatMap { position in
            [UInt16(bitPattern: position.x), UInt16(bitPattern: position.y), SemanticMapArtifacts.unclustered]
                .flatMap { value in [UInt8(value & 0xFF), UInt8(value >> 8)] }
        }
        var pairBytes: [UInt8] = []
        var kinds: [SeriesMapArtifacts.LinkKind] = []
        links.forEachLink { _, source, target, kind in
            for value in [UInt32(source), UInt32(target)] { pairBytes += withUnsafeBytes(of: value.littleEndian, Array.init) }
            kinds.append(kind)
        }
        let pairs = pairBytes
        #expect(kinds.firstIndex(of: .text) == links.footnoteCount, "the footnotes' links come first")
        try await ServedFixture.run { client, _ in
            let sent = try await SemanticMapReadingParityTests.get(client, "/api/v1/semantic/series/graph/points")
            #expect(Array(sent.body.readableBytesView) == points, "the graph's points are the layout's")
            #expect(sent.headers[.contentType] == "application/octet-stream")
            let linked = try await SemanticMapReadingParityTests.get(client, "/api/v1/semantic/series/graph/links")
            #expect(Array(linked.body.readableBytesView) == pairs, "the graph's links are the file's")
            for scope in try Self.scopes(kit) + [Self.small] {
                let mask = SemanticMapReadingParityTests.mask(kit, scope)
                let context = "the graph under '\(scope.query)'"
                let answer = try await SemanticMapReadingParityTests.json(
                    SeriesGraphAnswer.self, client, "/api/v1/semantic/series/graph", scope.query)
                let linkMask = SeriesGraph.linkMask(links: links, scope: mask?.flags)
                #expect(answer.isScoped == (mask != nil) && answer.rowCount == graph.positions.count, "\(context)")
                #expect(answer.linkCount == links.linkCount && answer.footnoteCount == links.footnoteCount)
                #expect(answer.gridExtent == kit.series.layout.gridExtent)
                #expect(answer.summary == SeriesMapsExport.graphSummary(
                    links: links, linkedDocuments: graph.groups.linkedDocuments, mask: linkMask, locale: SearchItem.locale), "\(context)")
                // Its most cited at the app's ten (`labelledDocumentLimit`), named as the graph names them.
                let rows = SeriesGraph.mostCited(citedBy: graph.citedBy, scope: mask?.flags, limit: 10)
                #expect(answer.mostCited == Self.named(kit, rows, graph), "\(context)'s most cited")
                let table = SeriesMapsExport.mostCitedTable(
                    rows: rows, citedBy: graph.citedBy,
                    document: { row in kit.index.document(at: row).map { (volumeID: $0.volumeID, documentID: $0.documentID) } },
                    volumeTitle: { kit.catalogue[$0]?.displayTitle })
                #expect(answer.table.title == "The series’ most-cited documents" && answer.table.title == table.title)
                #expect(answer.table.columns == ["Rank", "Volume", "Document", "Name", "Cited by"] && answer.table.columns == table.columns)
                #expect(answer.table.rows == table.rows.map(\.cells), "\(context)'s table")
                // A small scope's documents ringed as the map's are, in the graph's own layout (L81).
                #expect(answer.markers == SemanticMapMarkers.rows(scopeFlags: mask?.flags ?? []).map(Int.init), "\(context)'s markers")
                #expect(answer.markers.count == (scope.query == Self.small.query ? 84 : 0), "\(context)'s markers")
                guard let mask, let linkMask else {
                    #expect(answer.scopeTag == nil)
                    let (status, code) = try await Self.refusal(client, "/api/v1/semantic/series/graph/scope")
                    #expect(status == 400 && code == "INVALID_PARAMETER", "the whole series ghosts nothing")
                    continue
                }
                // The scope's bytes: the rows and the links, then the flags, then each link's state, the kit's, which
                // follows each link's ends in and out of the scope.
                let scoped = try await SemanticMapReadingParityTests.get(client, "/api/v1/semantic/series/graph/scope", scope.query)
                #expect(scoped.headers[.eTag] == answer.scopeTag, "\(context)'s ghost is its answer's")
                var expected = withUnsafeBytes(of: UInt32(mask.flags.count).littleEndian, Array.init)
                expected += withUnsafeBytes(of: UInt32(links.linkCount).littleEndian, Array.init)
                expected += mask.flags + linkMask.states
                #expect(Array(scoped.body.readableBytesView) == expected, "\(context)'s ghost and links' states")
                var states: [UInt8] = []
                links.forEachLink { _, source, target, _ in
                    let (citing, cited) = (mask.flags[source] == 0, mask.flags[target] == 0)
                    states.append(citing ? (cited ? 0 : 1) : (cited ? 2 : 3))
                }
                #expect(linkMask.states == states, "\(context): in scope, leaving, entering and out of scope")
            }
        }
    }

    /// Lines as a browser might measure them, unrounded: each named document's name and detail, by their characters.
    static func lines(_ named: [SeriesGraphAnswer.Named]) -> [Double] {
        named.flatMap { document -> [Double] in
            let name = document.topic.isEmpty ? document.tag : document.topic + " · " + document.tag
            return [Double(name.count) * 5.83 + 0.37, 13.2, Double(document.detail.count) * 5.41 + 0.18, 13.2]
        }
    }

    /// The key's two lines as a browser might measure them.
    static let keyLines: [Double] = [71.4, 13.2, 178.9, 13.2]

    /// The labels the app places for a view (`SeriesGraphLabels.labels`), from `lines`, and the key's box
    /// (`SeriesGraphKey.box`): the app's measures, restated here from its source, over the kit's placement, clear of the
    /// marker around each document where the scope's are drawn, `markerDiameter` points across in this frame.
    static func placements(_ named: [SeriesGraphAnswer.Named], lines: [Double], _ graph: Graph, camera: SemanticMapCamera,
                           size: CGSize, markerDiameter: CGFloat = 0) -> (placements: [SeriesGraph.LabelLayout.Placement], key: CGRect) {
        func measured(_ at: Int) -> CGSize { CGSize(width: lines[at].rounded(.up), height: lines[at + 1].rounded(.up)) }
        let key = [CGSize(width: keyLines[0].rounded(.up), height: keyLines[1].rounded(.up)),
                   CGSize(width: keyLines[2].rounded(.up), height: keyLines[3].rounded(.up))]
        let words = (key.map(\.width).max() ?? 0) + 8
        let box = CGRect(x: 12, y: 12, width: 8 + 18 + 6 + words + 8, height: 8 + key[0].height + key[1].height + 4 + 8)
        let widest = min(260, (size.width * 0.4).rounded(.down))
        let candidates = named.enumerated().compactMap { index, document -> SeriesGraph.LabelLayout.Candidate? in
            guard document.row < graph.positions.count else { return nil }
            let (name, detail) = (measured(index * 4), measured(index * 4 + 2))
            let fits = max(widest, detail.width + 8)
            let grid = graph.positions[document.row]
            return SeriesGraph.LabelLayout.Candidate(
                rank: document.rank,
                anchor: SemanticMapLabelLayout.project(SIMD2(Float(grid.x), Float(grid.y)), camera: camera, size: size),
                size: CGSize(width: min(fits, max(name.width, detail.width) + 8), height: name.height + detail.height))
        }
        return (SeriesGraph.LabelLayout.place(candidates, in: size, avoiding: [box], markerDiameter: markerDiameter), box)
    }

    /// Whether two numbers that went through JSON are the same: Linux's coder may move a double's last bit.
    static func same(_ a: Double, _ b: CGFloat) -> Bool {
        abs(a - Double(b)) <= 1e-9 * max(1, abs(Double(b)))
    }

    /// Whether a label the server placed is the kit's placement.
    static func same(_ label: SeriesGraphLabelsAnswer.Label, _ placement: SeriesGraph.LabelLayout.Placement,
                     rows: [Int: Int]) -> Bool {
        label.ranks == placement.ranks && label.rows == placement.ranks.compactMap { rows[$0] }
            && label.anchors.count == placement.anchors.count
            && zip(label.anchors, placement.anchors).allSatisfy { $0.count == 2 && same($0[0], $1.x) && same($0[1], $1.y) }
            && same(label.frame.x, placement.frame.minX) && same(label.frame.y, placement.frame.minY)
            && same(label.frame.width, placement.frame.width) && same(label.frame.height, placement.frame.height)
            && (label.leaderEnd == nil) == (placement.leaderEnd == nil)
            && placement.leaderEnd.map { end in label.leaderEnd.map { $0.count == 2 && same($0[0], end.x) && same($0[1], end.y) } ?? false } ?? true
    }

    /// A list as the labels' parameters give it.
    static func listed(_ values: [Double]) -> String {
        values.map { String($0) }.joined(separator: ",")
    }

    @Test func theLabelsAreTheKits() async throws {
        let kit = try Kit.open()
        let graph = Graph(kit)
        let extent = Float(kit.series.layout.gridExtent)
        let scopes = try Self.scopes(kit)
        try await ServedFixture.run { client, _ in
            var placedAny = 0
            for scope in [scopes[0], scopes[1], try #require(scopes.last), Self.small] {
                let mask = SemanticMapReadingParityTests.mask(kit, scope)
                // The marker's own size on screen, whatever the view's.
                let marker: CGFloat = SemanticMapMarkers.rows(scopeFlags: mask?.flags ?? []).isEmpty ? 0 : 12
                let named = Self.named(kit, SeriesGraph.mostCited(citedBy: graph.citedBy, scope: mask?.flags, limit: 10), graph)
                let lines = Self.lines(named)
                let first = try #require(named.first, "the graph under '\(scope.query)' names a document")
                let centre = graph.positions[first.row]
                // The whole graph in the map's frame, the plate's rectangle, a narrow window's and a phone's; and the most
                // cited document close up, which puts its neighbours' anchors outside the view.
                let views: [(SemanticMapCamera, CGSize)] = [
                    (SemanticMapCamera(centre: .zero, halfExtent: extent), CGSize(width: 960, height: 640)),
                    (SemanticMapCamera(centre: .zero, halfExtent: extent), CGSize(width: 1_144, height: 900)),
                    (SemanticMapCamera(centre: .zero, halfExtent: extent), CGSize(width: 520, height: 420)),
                    (SemanticMapCamera(centre: .zero, halfExtent: extent * 0.8), CGSize(width: 343, height: 300)),
                    (SemanticMapCamera(centre: SIMD2(Float(centre.x), Float(centre.y)), halfExtent: extent / 6), CGSize(width: 960, height: 640)),
                ]
                let rows = Dictionary(uniqueKeysWithValues: named.map { ($0.rank, $0.row) })
                for (camera, size) in views {
                    let context = "the labels under '\(scope.query)' at \(size.width)×\(size.height), \(camera)"
                    let query = SemanticMapReadingParityTests.joined(scope, [
                        "x=\(camera.centre.x)", "y=\(camera.centre.y)", "halfExtent=\(camera.halfExtent)",
                        "width=\(Int(size.width))", "height=\(Int(size.height))",
                        "rows=\(named.map { String($0.row) }.joined(separator: ","))", "lines=\(Self.listed(lines))",
                        "key=\(Self.listed(Self.keyLines))",
                    ].joined(separator: "&"))
                    let answer = try await SemanticMapReadingParityTests.json(
                        SeriesGraphLabelsAnswer.self, client, "/api/v1/semantic/series/graph/labels", query)
                    let expected = Self.placements(named, lines: lines, graph, camera: camera, size: size, markerDiameter: marker)
                    #expect(Self.same(answer.key.x, expected.key.minX) && Self.same(answer.key.y, expected.key.minY)
                            && Self.same(answer.key.width, expected.key.width) && Self.same(answer.key.height, expected.key.height),
                            "\(context): the key's box")
                    #expect(answer.labels.count == expected.placements.count, "\(context)")
                    for (label, placement) in zip(answer.labels, expected.placements) {
                        #expect(Self.same(label, placement, rows: rows), "\(context): \(label) against \(placement)")
                    }
                    placedAny += answer.labels.count
                    // L100: no label on the key, each inside the view, and none wider than 40% of it beyond what its
                    // count's line needs.
                    let key = CGRect(x: answer.key.x, y: answer.key.y, width: answer.key.width, height: answer.key.height)
                    for label in answer.labels {
                        let frame = CGRect(x: label.frame.x, y: label.frame.y, width: label.frame.width, height: label.frame.height)
                        #expect(!frame.intersects(key) && CGRect(origin: .zero, size: size).contains(frame), "\(context): \(frame)")
                    }
                }
                // Lines measured for other documents than the scope's most cited place none, and the key's box stands.
                let stale = SemanticMapReadingParityTests.joined(scope, [
                    "x=0", "y=0", "halfExtent=\(extent)", "width=960", "height=640",
                    "rows=\(named.reversed().map { String($0.row) }.joined(separator: ","))", "lines=\(Self.listed(lines))",
                    "key=\(Self.listed(Self.keyLines))",
                ].joined(separator: "&"))
                let missed = try await SemanticMapReadingParityTests.json(
                    SeriesGraphLabelsAnswer.self, client, "/api/v1/semantic/series/graph/labels", stale)
                #expect(named.count < 2 || (missed.labels.isEmpty && missed.key.width > 0), "the labels for another list under '\(scope.query)'")
            }
            #expect(placedAny > 20, "the views place labels")
        }
    }

    /// A document's card as the app's `SeriesDocumentCard` shows it, with its first hop.
    static func card(_ kit: Kit, row: Int, _ graph: Graph) -> SeriesGraphCard? {
        guard let key = kit.index.document(at: row), row < graph.positions.count else { return nil }
        let hop = SeriesSelection.firstHop(of: row, links: kit.series.links)
        func neighbour(_ found: SeriesSelection.Neighbour) -> SeriesGraphCard.Neighbour? {
            guard let other = kit.index.document(at: found.row) else { return nil }
            let (topic, tag) = volumeParts(kit, other.volumeID)
            return SeriesGraphCard.Neighbour(row: found.row, kind: found.kind == .footnote ? "footnote" : "text",
                                             volumeId: other.volumeID, documentId: other.documentID, topic: topic, tag: tag)
        }
        let (topic, tag) = volumeParts(kit, key.volumeID)
        return SeriesGraphCard(
            row: row, volumeId: key.volumeID, documentId: key.documentID, topic: topic, tag: tag,
            headline: SeriesMapsExport.documentName(volumeTitle: kit.catalogue[key.volumeID]?.displayTitle,
                                                    volumeID: key.volumeID, documentID: key.documentID),
            served: served.contains(key.volumeID), x: Int(graph.positions[row].x), y: Int(graph.positions[row].y),
            citesLine: "Cites " + CountCopy.documents(hop.cites.count, locale: SearchItem.locale),
            cites: hop.cites.compactMap(neighbour),
            citedByLine: "Cited by " + CountCopy.documents(hop.citedBy.count, locale: SearchItem.locale),
            citedBy: hop.citedBy.compactMap(neighbour))
    }

    @Test func aPickAndACardAreTheKits() async throws {
        let kit = try Kit.open()
        let graph = Graph(kit)
        let scopes = try Self.scopes(kit)
        try await ServedFixture.run { client, _ in
            var found = 0
            for scope in [scopes[0], scopes[2], try #require(scopes.last)] {
                let mask = SemanticMapReadingParityTests.mask(kit, scope)
                // At the most cited documents and beside them, at the fixture volumes' first documents, and far from all.
                var targets: [(x: Float, y: Float, tolerance: Float)] = []
                let rows = SeriesGraph.mostCited(citedBy: graph.citedBy, scope: nil, limit: 4)
                    + Self.served.compactMap { kit.index.rows(forVolume: $0)?.lowerBound }
                for row in rows {
                    let place = graph.positions[row]
                    targets.append((Float(place.x), Float(place.y), 1))
                    targets.append((Float(place.x) + 37.5, Float(place.y) - 21.25, 220))
                }
                targets.append((40_000, -40_000, 100))
                for target in targets {
                    let answer = try await SemanticMapReadingParityTests.json(
                        SeriesGraphPickAnswer.self, client, "/api/v1/semantic/series/graph/pick",
                        SemanticMapReadingParityTests.joined(scope, "x=\(target.x)&y=\(target.y)&tolerance=\(target.tolerance)"))
                    let hit = SemanticMapPicking.hit(nearGrid: SIMD2(target.x, target.y), tolerance: target.tolerance,
                                                    positions: graph.positions, scopeMask: mask?.flags)
                    let context = "the pick at \(target) under '\(scope.query)'"
                    #expect(answer.card?.row == hit?.row, "\(context)")
                    guard let hit else { continue }
                    found += 1
                    #expect(answer.card == Self.card(kit, row: hit.row, graph), "\(context)'s card")
                    #expect(mask.map { $0.flags[hit.row] == 0 } ?? true, "a pick never lands outside the scope")
                }
            }
            #expect(found > 6, "the picks find documents")
            // A row of a card's lists selects its document in or out of the scope, as `selectGraphRow` does.
            let most = try #require(SeriesGraph.mostCited(citedBy: graph.citedBy, scope: nil, limit: 1).first)
            let card = try await SemanticMapReadingParityTests.json(SeriesGraphCard.self, client, "/api/v1/semantic/series/graph/card",
                                                                    "row=\(most)")
            #expect(card == Self.card(kit, row: most, graph))
            #expect(card.citedBy.count == Int(graph.citedBy[most]) && card.citedByLine.hasPrefix("Cited by "))
            #expect(Set(card.citedBy.map(\.kind)).isSubset(of: ["footnote", "text"]))
            for uri in ["/api/v1/semantic/series/graph/card?row=\(graph.positions.count)", "/api/v1/semantic/series/graph/card?row=-1",
                        "/api/v1/semantic/series/graph/card?row=1e3", "/api/v1/semantic/series/graph/card"] {
                let (status, code) = try await Self.refusal(client, uri)
                #expect(status == 400 && code == "INVALID_PARAMETER", "\(uri) answered \(status) \(code)")
            }
        }
    }

    @Test func theFrameOwedAScopeIsTheKits() async throws {
        let kit = try Kit.open()
        let graph = Graph(kit)
        try await ServedFixture.run { client, _ in
            for scope in try Self.scopes(kit) {
                let mask = SemanticMapReadingParityTests.mask(kit, scope)
                let answer = try await SemanticMapReadingParityTests.json(
                    SemanticMapFrameAnswer.self, client, "/api/v1/semantic/series/graph/frame", scope.query)
                let expected = mask.flatMap {
                    SemanticMapFraming.camera(positions: graph.positions, scopeFlags: $0.flags,
                                              wholeExtent: Float(kit.series.layout.gridExtent))
                }
                let context = "the graph's frame under '\(scope.query)'"
                #expect((answer.camera == nil) == (expected == nil), "\(context)")
                if let camera = answer.camera, let expected {
                    #expect(Self.same(camera.x, CGFloat(expected.centre.x)) && Self.same(camera.y, CGFloat(expected.centre.y))
                            && Self.same(camera.halfExtent, CGFloat(expected.halfExtent)), "\(context): \(camera) against \(expected)")
                }
            }
        }
    }

    @Test func theGraphsCSVAndFigureAreTheKits() async throws {
        let kit = try Kit.open()
        let graph = Graph(kit)
        let zone = "America/New_York"
        let timeZone = try #require(TimeZone(identifier: zone))
        let host = SemanticMapToolsParityTests.host(timeZone)
        let scopes = try Self.scopes(kit)
        let extent = Float(kit.series.layout.gridExtent)
        let plate = CGSize(width: 1_144, height: 900)
        // The whole graph, and parts of it: most of it, a small scope's most cited close up, and a part below the graph's
        // middle that holds none of its documents. The graph's height on screen is a window's, a phone's, or one not given,
        // which is taken for the plate's.
        let whole = SemanticMapCamera(centre: .zero, halfExtent: extent)
        let most = SemanticMapCamera(centre: SIMD2(1_250, -830), halfExtent: extent * 0.9)
        let near = SemanticMapCamera(centre: SIMD2(2_900, 11_900), halfExtent: 2_500)
        let elsewhere = SemanticMapCamera(centre: SIMD2(0, -20_000), halfExtent: 5_000)
        let cases: [(scope: Scope, lens: SemanticMapLens, camera: SemanticMapCamera, viewHeight: Double?)] = [
            (scopes[0], .era, most, nil), (scopes[0], .cluster, whole, 640), (scopes[2], .provenance, most, 640),
            (try #require(scopes.last), .availability, whole, 640), (Self.small, .era, whole, 378), (Self.small, .availability, near, 640),
            (Self.small, .provenance, elsewhere, nil),
        ]
        try await ServedFixture.run { client, _ in
            for (scope, lens, camera, viewHeight) in cases {
                let mask = SemanticMapReadingParityTests.mask(kit, scope)
                let linkMask = SeriesGraph.linkMask(links: kit.series.links, scope: mask?.flags)
                let label = try await SemanticMapReadingParityTests.json(
                    SemanticMapScopeAnswer.self, client, "/api/v1/semantic/map/scope", scope.query).label
                let named = Self.named(kit, SeriesGraph.mostCited(citedBy: graph.citedBy, scope: mask?.flags, limit: 10), graph)
                let lines = Self.lines(named)
                let markers = SemanticMapMarkers.rows(scopeFlags: mask?.flags ?? []).count
                // A marker keeps on the plate the share of its height that it is of the graph's on screen, as the browser
                // draws it, and the labels keep clear of it.
                let marker = markers > 0 ? CGFloat(12 * 900 / (viewHeight ?? 900)) : 0
                let placed = Self.placements(named, lines: lines, graph, camera: camera, size: plate, markerDiameter: marker)
                let frame = SemanticMapExport.FigureFrame(camera: camera, size: plate, positions: graph.positions, scopeFlags: mask?.flags)
                let explained = frame.inView.scopedDocumentCount == 0 ? 0 : markers
                let profiles = kit.administrations
                func provenance(_ moment: Date, figure: Bool = false) -> AnalyticsProvenance {
                    var provenance = SeriesMapsExport.graphProvenance(
                        index: kit.series.index, mask: linkMask, linkedDocuments: graph.groups.linkedDocuments,
                        links: kit.series.links, scopeLabel: mask == nil ? nil : label, scopedDocumentCount: mask?.documentCount,
                        lens: SemanticMapReading.lens(lens).name,
                        scopeDescription: scope.term.flatMap { term in
                            mask.map { SemanticMapColouring.scopeSummary(term: term, mask: $0, locale: SearchItem.locale) }
                        },
                        figureTitle: figure ? "The series’ cross-references" : nil,
                        labelledRanks: figure ? SeriesGraph.LabelLayout.ranks(placed.placements) : nil, coloringLens: lens,
                        plateScope: mask.map { mask in
                            scope.term.map { .term($0, successor: SemanticMapPlateScope.successor(of: $0.administrationID, in: profiles)) }
                                ?? .volumes(name: label, volumeCount: mask.volumeCount)
                        },
                        frame: figure ? frame : nil, place: .server, locale: SearchItem.locale)
                    if figure {
                        if let caveat = SemanticMapMarkers.figureCaveat(markedDocumentCount: explained, on: .graph, locale: SearchItem.locale) {
                            provenance.extraCaveats.append(caveat)
                        }
                        if let sentence = SemanticMapMarkers.plateSentence(markedDocumentCount: explained) {
                            provenance.plate?.scope.append(sentence)
                        }
                    }
                    provenance.exportDate = moment
                    return provenance
                }
                let query = SemanticMapReadingParityTests.joined(scope, "lens=\(lens.rawValue)&timeZone=\(zone)")
                let ask = ([
                    query, "x=\(camera.centre.x)", "y=\(camera.centre.y)", "halfExtent=\(camera.halfExtent)",
                    "rows=\(named.map { String($0.row) }.joined(separator: ","))", "lines=\(Self.listed(lines))",
                    "key=\(Self.listed(Self.keyLines))",
                ] + (viewHeight.map { ["viewHeight=\($0)"] } ?? [])).joined(separator: "&")
                let before = Date()
                let response = try await SemanticMapReadingParityTests.get(client, "/api/v1/semantic/series/graph/export", query)
                let figure = try await SemanticMapReadingParityTests.json(SeriesGraphFigure.self, client, "/api/v1/semantic/series/graph/plate", ask)
                let after = Date()
                let context = "the graph's exports under '\(scope.query)' by \(lens.rawValue), through \(camera)"
                // The CSV: the scope's most cited, a hundred at most (`exportGraphCSV`), under the graph's statement.
                let table = SeriesMapsExport.mostCitedTable(
                    rows: SeriesGraph.mostCited(citedBy: graph.citedBy, scope: mask?.flags, limit: 100), citedBy: graph.citedBy,
                    document: { row in kit.index.document(at: row).map { (volumeID: $0.volumeID, documentID: $0.documentID) } },
                    volumeTitle: { kit.catalogue[$0]?.displayTitle })
                let written = String(buffer: response.body)
                #expect([before, after].contains { written == table.provenancedCSV(provenance($0), for: host) }, "\(context): the CSV")
                #expect(response.headers[.contentType] == "text/csv; charset=utf-8")
                #expect((response.headers[.contentDisposition] ?? "").hasPrefix("attachment; filename=\"FRUS-Analytics-The-series-cross-references-"),
                        "\(context): \(response.headers[.contentDisposition] ?? "")")
                // A table is of the whole graph or a scope, whatever the screen shows of it, and marks nothing.
                #expect(!written.contains("Frame: the figure") && !written.contains("ringed marker"), "\(context): the CSV")
                #expect(written.contains("They are drawn whether or not a volume is on this server."), "\(context): the CSV")
                // The figure (`exportGraphFigure`): the plate's rectangle, its labels through the screen's camera, clear of
                // the markers as the figure draws them, and the kit's short plate naming the ranks they draw, with how much
                // of the graph it shows, and a small scope's markers said where it shows any.
                #expect(figure.width == 1_144 && figure.height == 900)
                #expect(figure.labels.count == placed.placements.count, "\(context): the figure's labels")
                let rows = Dictionary(uniqueKeysWithValues: named.map { ($0.rank, $0.row) })
                for (label, placement) in zip(figure.labels, placed.placements) {
                    #expect(Self.same(label, placement, rows: rows), "\(context): \(label) against \(placement)")
                }
                let made = [before, after].first { figure.plate == AnalyticsPlate(provenance($0, figure: true), host: host, date: $0) }
                #expect(made != nil, "\(context): the figure's plate")
                #expect(figure.plate.lines.first?.text == "The series’ cross-references")
                #expect(figure.plate.fileName.hasPrefix("FRUS-Analytics-The-series-cross-references-"))
                func says(_ words: String) -> Bool { figure.plate.lines.contains { $0.text.contains(words) } }
                #expect(says("The figure covers all 314,616 documents") == (camera == whole), "\(context): the whole graph")
                #expect(says("The figure shows part of the graph, with ") == (camera != whole), "\(context): a part of the graph")
                #expect(says("ringed marker") == (markers > 0 && camera != elsewhere), "\(context): the markers' sentence")
                #expect(says("This figure does not show the ") == (camera == elsewhere), "\(context): none of the scope's documents")
                if marker > 12, camera != elsewhere {
                    // On the plate the markers are larger than on screen, and a label moves off them.
                    let unmarked = Self.placements(named, lines: lines, graph, camera: camera, size: plate).placements
                    #expect(!placed.placements.isEmpty && placed.placements != unmarked, "\(context): the labels keep clear of the markers")
                }
            }
            // The graph's height on screen is a view's side, as the labels' route takes one.
            for height in ["0", "-3", "tall", "16385", "640&viewHeight=640"] {
                let (status, code) = try await Self.refusal(client, "/api/v1/semantic/series/graph/plate?x=0&y=0&halfExtent=30000&rows=&lines="
                    + "&key=\(Self.listed(Self.keyLines))&timeZone=\(zone)&viewHeight=\(height)")
                #expect(status == 400 && code == "INVALID_PARAMETER", "viewHeight=\(height) answered \(status) \(code)")
            }
        }
    }
}
