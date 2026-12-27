// The semantic map's reading through the API (PLAN's S28c), held to the kit's own rules over the same files, computed
// here apart from the server: the bundled map and vectors through SemanticVectorsKit's loaders, the catalogue, the
// bundled source-provenance aggregate and the administrations through FRUSCoreKit's, and the three fixture volumes as
// the server's, whose index the server imports and serves. Each lens's slots, under each scope its mask, its sentence
// and its regions, the names for several views, the picks at many points of the grid, a link's request, revealing or
// focusing, and a region's card with its documents are the kit's, byte for byte and field for field: every region with a
// document in the scope, with its count and the era most of them share counted there, and what the regions hold of it.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import SemanticVectorsKit
import Testing

@testable import FRUSLightAPI

@Suite struct SemanticMapReadingParityTests {
    /// The bundled files as a host decodes them with the kits' loaders, apart from the server's.
    struct Kit: Sendable {
        let tiers: SemanticBundledTiers
        let map: SemanticBundledMap
        let catalogue: [String: VolumeManifestEntry]
        let byVolume: [VolumeProvenance]?
        let administrations: [AdministrationProfile]
        let positions: [SIMD2<Int16>]
        /// The bundled series maps (PLAN's S34d), whose dates a president's term is read by (L97).
        let series: SeriesBundledMaps
        /// Who was in office when each document of a day two presidents held was written, by which a term takes it (L168).
        let handovers: PresidentialHandovers

        var index: SemanticVectorIndex { tiers.index }
        var clusters: [SemanticMapArtifacts.Cluster] { map.index.clusters }
        var mapped: Set<String> { Set(index.volumes.map(\.volumeID)) }

        /// A volume's era, by which a scope counts its regions' documents (L126).
        func era(_ volume: String) -> CoverageEra? { SemanticMapVolumes.era(of: catalogue[volume]) }

        /// A volume as the map's sentences name it: its short citation, or its id.
        func volumeName(_ volume: String) -> String { ReaderCopy.volumeName(volume, entry: catalogue[volume]) }

        /// The mask of whole volumes, of a set's documents, or of a president's term.
        func mask(volumes: Set<String>?) -> SemanticMapColouring.ScopeMask? {
            SemanticMapColouring.scopeMask(volumeIDs: volumes, map: map.vectors, index: index, eraForVolume: era)
        }

        func mask(documents keys: [String]) -> SemanticMapColouring.ScopeMask {
            SemanticMapColouring.scopeMask(documentKeys: keys, map: map.vectors, index: index, eraForVolume: era)
        }

        func mask(term: SemanticMapTerm, handovers: PresidentialHandovers?) -> SemanticMapColouring.ScopeMask {
            SemanticMapColouring.scopeMask(term: term, dates: series.dates, map: map.vectors, index: index,
                                           handovers: handovers, eraForVolume: era)
        }

        static func open() throws -> Kit {
            let directory = ServedFixture.resources
            func at(_ name: String) -> URL { directory.appendingPathComponent(name) }
            let tiers = try SemanticBundledTiers(indexAt: at("semantic-vectors-index.json"), binaryAt: at("semantic-vectors-binary.bin"))
            let map = try SemanticBundledMap(indexAt: at("semantic-map-index.json"), binaryAt: at("semantic-map.bin"), vectorIndex: tiers.index)
            let catalogue = try FixedVolumeCatalogue(contentsOf: at("manifest.json")).citableEntries
            let series = try SeriesBundledMaps(
                indexAt: at(SeriesMapArtifacts.Resource.index + ".json"), datesAt: at(SeriesMapArtifacts.Resource.dates + ".bin"),
                linksAt: at(SeriesMapArtifacts.Resource.links + ".bin"), layoutAt: at(SeriesMapArtifacts.Resource.layout + ".bin"),
                mapIndex: map.index)
            return Kit(
                tiers: tiers, map: map,
                catalogue: Dictionary(uniqueKeysWithValues: catalogue.map { ($0.volumeId, $0) }),
                byVolume: try SourceProvenanceIndex(contentsOf: at("source-provenance-index.json")).byVolume,
                administrations: try AdministrationProfilesIndex(contentsOf: at("administration-profiles-index.json")).administrations,
                positions: SemanticMapPicking.positions(of: map.vectors), series: series,
                handovers: try PresidentialHandovers(contentsOf: at("presidential-handovers.json")))
        }

        /// The app's headline for a point: the volume's title and the document's id, the ids where the catalogue has none.
        /// The title is the one the volume's citation names (`displayTitle`), as every screen's is since FRUS-Explorer#2188.
        func headline(_ volume: String, _ document: String) -> String {
            guard let title = catalogue[volume]?.displayTitle, !title.isEmpty else { return "\(volume) · \(document)" }
            return "\(title) · \(document)"
        }
    }

    /// The volumes the server serves: the three fixture volumes, whose index it imports.
    static let served = Set(ParityFixtures.volumes)

    /// A scope as an address names it, and its volumes as the scope bar resolves them over the series; for a president's
    /// term since S34d, the administration's volumes on the map, which the server's answer names, and the term, whose
    /// documents the series' dates put in it make the mask (L97).
    struct Scope: Sendable {
        let query: String
        let volumes: Set<String>?
        var term: SemanticMapTerm? = nil
    }

    /// The kit's mask for a scope: its volumes', or a term's by the series' dates and the bundled list of the documents of
    /// days two presidents held (`scopeMask(term:dates:map:index:handovers:eraForVolume:)`).
    static func mask(_ kit: Kit, _ scope: Scope) -> SemanticMapColouring.ScopeMask? {
        scope.term.map { kit.mask(term: $0, handovers: kit.handovers) } ?? kit.mask(volumes: scope.volumes)
    }

    /// The regions the kit lists of a scope, in the order the app's accessibility list reads them.
    static func listed(_ kit: Kit, _ mask: SemanticMapColouring.ScopeMask?) -> [SemanticMapArtifacts.Cluster] {
        SemanticMapLabelLayout.listedClusters(kit.clusters, scope: mask).sorted {
            $0.documentCount == $1.documentCount ? $0.id < $1.id : $0.documentCount > $1.documentCount
        }
    }

    /// What a region says of itself to a screen reader: its documents, and the era more than half of them share, if any.
    static func spoken(_ cluster: SemanticMapArtifacts.Cluster) -> String {
        let count = CountCopy.documents(cluster.documentCount, locale: SearchItem.locale)
        return SemanticMapRegionRows.eraOfMost(cluster).map { "\(count), mostly \($0.label)" } ?? count
    }

    static func scopes(_ kit: Kit) throws -> [Scope] {
        let nixon = try #require(kit.administrations.first { $0.id == "nixon" } ?? kit.administrations.first { !$0.volumes.isEmpty })
        // Bound first: passed straight to the optional parameter, `#require` would take the overload a nil passes.
        let term = try #require(SemanticMapTerm(profile: nixon))
        let subseries = "1961-63"
        return [
            Scope(query: "", volumes: nil),
            Scope(query: "subseries=\(subseries)",
                  volumes: kit.mapped.filter { CorpusAnalyticsService.subseries(fromVolumeId: $0) == subseries }),
            Scope(query: "volume=frus1961-63v06", volumes: ["frus1961-63v06"]),
            Scope(query: "administration=\(nixon.id)", volumes: Set(nixon.volumes.map(\.volumeId)).intersection(kit.mapped), term: term),
            Scope(query: "volumes=frus1894Nicaragua&volumes=frus1969-76ve09p1&scopeLabel=Mine",
                  volumes: ["frus1894Nicaragua", "frus1969-76ve09p1"]),
        ]
    }

    static func get(_ client: any TestClientProtocol, _ path: String, _ query: String = "") async throws -> TestResponse {
        let response = try await client.execute(uri: query.isEmpty ? path : "\(path)?\(query)", method: .get)
        guard response.status == .ok else {
            throw APIParityError("\(path)?\(query) answered \(response.status.code): \(String(buffer: response.body))")
        }
        return response
    }

    static func json<T: Decodable>(_ type: T.Type, _ client: any TestClientProtocol, _ path: String, _ query: String = "") async throws -> T {
        try ServedFixture.decode(type, try await get(client, path, query))
    }

    static func joined(_ scope: Scope, _ more: String) -> String {
        [scope.query, more].filter { !$0.isEmpty }.joined(separator: "&")
    }

    @Test func theReadingIsTheKits() async throws {
        let kit = try Kit.open()
        let scopes = try Self.scopes(kit)
        #expect(kit.mapped == Set(kit.catalogue.keys), "the series the scope bar offers is the series the map places")
        #expect(kit.mapped.isSuperset(of: Self.served))
        try await ServedFixture.run { client, _ in
            try await Self.lenses(kit, client)
            for scope in scopes {
                let mask = Self.mask(kit, scope)
                try await Self.scope(kit, scope, mask: mask, client)
                try await Self.labels(kit, scope, mask: mask, client)
                try await Self.picks(kit, scope, mask: mask, client)
                try await Self.regionCards(kit, scope, mask: mask, client)
            }
            try await Self.requests(kit, client)
        }
    }

    /// The lenses the picker offers and their slots: the kit's colouring, each volume's era from the catalogue, the served
    /// volumes for On This Server and each volume's plurality provenance from the bundled aggregate.
    static func lenses(_ kit: Kit, _ client: any TestClientProtocol) async throws {
        let reading = try await json(SemanticMapReadingContext.self, client, "/api/v1/semantic/map/reading")
        let available = SemanticMapLens.allCases.filter { $0.isAvailable(volumeProvenance: kit.byVolume) }
        #expect(available == SemanticMapLens.allCases, "the bundled aggregate has its table by volume")
        #expect(reading.lenses.map(\.id) == available.map(\.rawValue))
        #expect(reading.layoutIdentity == kit.map.index.layoutIdentity && reading.mappedVolumes == 553)
        for (answer, lens) in zip(reading.lenses, available) {
            // The kit's words for a server, which holds every volume it serves (#2197).
            #expect(answer.name == lens.displayName(for: .server) && answer.legend == lens.legend(for: .server))
            #expect(answer.namesEveryColour == lens.namesEveryColour)
            // What the colors mean where the regions are named, and where they are not (L176).
            #expect(answer.caption == lens.caption(namesRegions: true) && answer.captionWithoutNames == lens.caption(namesRegions: false))
            #expect(answer.palette == SemanticMapColouring.palette(for: lens).map { [$0.x, $0.y, $0.z, $0.w] }, "\(lens)'s palette")
        }
        #expect(reading.lenses.map(\.name) == ["Regions", "Era", "On This Server", "Provenance"])
        #expect(reading.lenses.first { $0.id == "availability" }?.legend == ["Not on this server", "On this server"])
        let regions = try #require(reading.lenses.first)
        #expect(regions.caption == "Each color marks several regions, so go by the names on the map.")
        #expect(regions.captionWithoutNames == "Each color marks several of the semantic map’s regions, so a color alone does not say which.")
        // The administration menu: each presidency with its volumes the map places; some none, which disables them.
        #expect(reading.administrations.map(\.id) == kit.administrations.map(\.id))
        for (answer, profile) in zip(reading.administrations, kit.administrations) {
            #expect(answer.mappedVolumes == Set(profile.volumes.map(\.volumeId)).intersection(kit.mapped).count, "\(profile.president)")
        }
        #expect(reading.administrations.contains { $0.mappedVolumes == 0 } && reading.administrations.contains { $0.mappedVolumes > 0 })

        let dominant = SemanticMapVolumes.dominantProvenance(byVolume: kit.byVolume ?? [])
        for lens in available {
            let expected = SemanticMapColouring.indices(
                for: lens, map: kit.map.vectors, index: kit.index,
                eraForVolume: { SemanticMapVolumes.era(of: kit.catalogue[$0]) },
                isDownloaded: { served.contains($0) },
                provenanceForVolume: { dominant[$0] })
            let response = try await get(client, "/api/v1/semantic/map/lens", "lens=\(lens.rawValue)")
            #expect(response.headers[.contentType] == "application/octet-stream")
            let slots = Array(response.body.readableBytesView)
            #expect(slots.count == 314_616 && slots == expected, "\(lens)'s slots are the kit's")
            // Each lens draws more than one colour: the regions' sixteen, the eras the catalogue's volumes fall in, both
            // of On This Server's, and the categories.
            let drawn = Set(slots)
            #expect(drawn.count >= (lens == .availability ? 2 : 3), "\(lens) draws \(drawn.sorted())")
            if lens.namesEveryColour { #expect(drawn.allSatisfy { Int($0) < (lens == .availability ? 2 : lens.legend.count) }, "\(lens)'s key names each") }
        }
        // On This Server colours the fixture volumes' documents alone.
        let onServer = Array(try await get(client, "/api/v1/semantic/map/lens", "lens=availability").body.readableBytesView)
        let servedRows = Self.served.compactMap { kit.index.rows(forVolume: $0) }.reduce(0) { $0 + $1.count }
        #expect(onServer.filter { $0 == 1 }.count == servedRows && servedRows > 0)
    }

    /// A scope's facts, its regions for the keyboard's list and its mask: the kit's.
    static func scope(_ kit: Kit, _ scope: Scope, mask: SemanticMapColouring.ScopeMask?, _ client: any TestClientProtocol) async throws {
        let answer = try await json(SemanticMapScopeAnswer.self, client, "/api/v1/semantic/map/scope", scope.query)
        // Every region with a document in the scope, counted there, with the era of most of them (L126).
        let listed = listed(kit, mask)
        #expect(answer.regions.map(\.id) == listed.map(\.id), "the regions under \(scope.query)")
        #expect(answer.regions.map(\.documentCount) == listed.map(\.documentCount))
        #expect(answer.regions.map(\.name) == listed.map { $0.terms.prefix(3).joined(separator: " ") })
        #expect(answer.regions.allSatisfy { $0.accessibilityLabel == "\($0.name), region" })
        #expect(answer.regions.map(\.accessibilityValue) == listed.map(spoken), "the regions' values under \(scope.query)")
        // What they hold of the scope, and what is between them: the counts of the list's opening line.
        let coverage = SemanticMapLabelLayout.coverage(of: listed, documentCount: mask?.documentCount ?? kit.map.vectors.documentCount)
        #expect(answer.inRegions == coverage.inRegions && answer.betweenRegions == coverage.between, "\(scope.query)")
        #expect(answer.inRegions + answer.betweenRegions == answer.documentCount)
        guard let mask else {
            #expect(answer.inRegions == 226_557 && answer.betweenRegions == 88_059)
            #expect(answer.summary == nil && answer.regionCounts == nil && answer.label == nil && answer.volumeIds == nil)
            #expect(answer.documentCount == 314_616 && answer.volumeCount == 553 && answer.regions.count == 140)
            let refused = try await client.execute(uri: "/api/v1/semantic/map/scope/flags", method: .get)
            #expect(refused.status == .badRequest, "the whole series ghosts nothing")
            return
        }
        #expect(answer.documentCount == mask.documentCount && answer.volumeCount == mask.volumeCount && mask.documentCount > 0)
        // A term's line names its documents and days (L97); a scope of volumes keeps the volumes' sentence.
        #expect(answer.summary == (scope.term.map { SemanticMapColouring.scopeSummary(term: $0, mask: mask, locale: SearchItem.locale) }
            ?? SemanticMapColouring.scopeSummary(documents: mask.documentCount, volumes: mask.volumeCount, ofVolumes: 553,
                                                 locale: SearchItem.locale)))
        #expect(answer.regionCounts == Dictionary(uniqueKeysWithValues: mask.regionCounts.map { (String($0.key), $0.value) }))
        #expect(answer.volumeIds.map(Set.init) == scope.volumes)
        let flags = try await get(client, "/api/v1/semantic/map/scope/flags", scope.query)
        #expect(Array(flags.body.readableBytesView) == mask.flags, "the mask under \(scope.query) is the kit's")
    }

    /// The views the names are laid out for: the whole map in three sizes, and two closer views, each about a region.
    static func views(_ kit: Kit) -> [(camera: SemanticMapCamera, size: CGSize)] {
        let largest = kit.clusters.max { $0.documentCount < $1.documentCount }!
        let other = kit.clusters.first { $0.id == 17 } ?? kit.clusters[0]
        return [
            (SemanticMapCamera(centre: SIMD2(0, 0), halfExtent: 30_000), CGSize(width: 900, height: 600)),
            (SemanticMapCamera(centre: SIMD2(0, 0), halfExtent: 30_000), CGSize(width: 1_280, height: 853.5)),
            (SemanticMapCamera(centre: SIMD2(0, 0), halfExtent: 30_000), CGSize(width: 343, height: 300)),
            (SemanticMapCamera(centre: SIMD2(Float(largest.centreX), Float(largest.centreY)), halfExtent: 3_600), CGSize(width: 900, height: 600)),
            (SemanticMapCamera(centre: SIMD2(Float(other.centreX) + 777.5, Float(other.centreY) - 1_234.25), halfExtent: 9_876.5),
             CGSize(width: 700, height: 900)),
        ]
    }

    /// The names for each view: the kit's layout of the regions the scope labels.
    static func labels(_ kit: Kit, _ scope: Scope, mask: SemanticMapColouring.ScopeMask?, _ client: any TestClientProtocol) async throws {
        for view in views(kit) {
            let query = joined(scope, "x=\(view.camera.centre.x)&y=\(view.camera.centre.y)&halfExtent=\(view.camera.halfExtent)"
                + "&width=\(view.size.width)&height=\(view.size.height)")
            let answer = try await json(SemanticMapLabelsAnswer.self, client, "/api/v1/semantic/map/labels", query)
            let expected = SemanticMapLabelLayout.labels(
                for: SemanticMapLabelLayout.labelledClusters(kit.clusters, scope: mask), camera: view.camera, size: view.size)
            #expect(answer.labels == expected.map {
                .init(id: $0.id, text: $0.text, x: Double($0.position.x), y: Double($0.position.y), documentCount: $0.documentCount)
            }, "the names for \(query)")
            #expect(answer.labels.count <= SemanticMapLabelLayout.defaultLimit)
        }
        let whole = try await json(SemanticMapLabelsAnswer.self, client, "/api/v1/semantic/map/labels",
                                   joined(scope, "x=0&y=0&halfExtent=30000&width=900&height=600"))
        #expect(scope.volumes != nil || whole.labels.count > 10, "the whole map names many of its regions")
    }

    /// The picks at the places of documents, between them and far from any, at several tolerances: the kit's hit test.
    static func picks(_ kit: Kit, _ scope: Scope, mask: SemanticMapColouring.ScopeMask?, _ client: any TestClientProtocol) async throws {
        var targets: [(x: Float, y: Float, tolerance: Float)] = []
        // At the fixture volumes' documents and a stride through the corpus, and beside them.
        let rows = Self.served.flatMap { volume in kit.index.rows(forVolume: volume).map { [$0.lowerBound, $0.lowerBound + 7] } ?? [] }
            + Array(stride(from: 13, to: 314_616, by: 52_437))
        for row in rows {
            let place = kit.positions[row]
            targets.append((Float(place.x), Float(place.y), 1))
            targets.append((Float(place.x) + 37.5, Float(place.y) - 21.25, 220))
        }
        // At regions' centres, at a whole map's reach and a closer one's, and far from everything.
        for cluster in kit.clusters.prefix(6) {
            targets.append((Float(cluster.centreX), Float(cluster.centreY), 2_200))
            targets.append((Float(cluster.centreX) - 300, Float(cluster.centreY) + 300, 55))
        }
        targets.append((40_000, -40_000, 100))
        var found = 0
        for target in targets {
            let answer = try await json(SemanticMapPickAnswer.self, client, "/api/v1/semantic/map/pick",
                                        joined(scope, "x=\(target.x)&y=\(target.y)&tolerance=\(target.tolerance)"))
            let hit = SemanticMapPicking.hit(nearGrid: SIMD2(target.x, target.y), tolerance: target.tolerance,
                                            positions: kit.positions, scopeMask: mask?.flags)
            #expect(answer.point?.row == hit?.row, "the pick at \(target) under \(scope.query)")
            guard let hit, let point = answer.point else { continue }
            found += 1
            let document = try #require(kit.index.document(at: hit.row))
            let cluster = kit.map.vectors.placement(at: hit.row)?.cluster ?? SemanticMapArtifacts.unclustered
            #expect(point.volumeId == document.volumeID && point.documentId == document.documentID)
            #expect(point.x == Int(hit.position.x) && point.y == Int(hit.position.y))
            #expect(point.regionName == SemanticMapPicking.regionName(ofRow: hit.row, map: kit.map.vectors, clusters: kit.clusters))
            #expect(point.regionId == (cluster == SemanticMapArtifacts.unclustered ? nil : Int(cluster)))
            #expect(point.headline == kit.headline(document.volumeID, document.documentID))
            #expect(point.ids == "\(document.volumeID) · \(document.documentID)")
            #expect(point.volumeName == kit.volumeName(document.volumeID))
            #expect(point.served == served.contains(document.volumeID))
            #expect(point.served == (point.title != nil), "a served document is titled from the index, another is not")
            #expect(mask.map { $0.flags[hit.row] == 0 } ?? true, "a pick never lands outside the scope")
            if let scoped = scope.volumes, scope.term == nil { #expect(scoped.contains(document.volumeID), "nor outside its volumes") }
        }
        if scope.volumes == nil { #expect(found > targets.count / 3, "most picks find a point") }
        if scope.volumes?.isDisjoint(with: served) == false { #expect(found > 0, "a pick finds a point of the scope") }
    }

    /// A region's card under the scope: the kit's headline and era rows, and its documents, the kit's capture, a page at a time.
    static func regionCards(_ kit: Kit, _ scope: Scope, mask: SemanticMapColouring.ScopeMask?, _ client: any TestClientProtocol) async throws {
        let inScope = mask.map { mask in kit.clusters.filter { mask.regionCounts[UInt16($0.id)] != nil } } ?? kit.clusters
        let largest = inScope.max { $0.documentCount < $1.documentCount }
        for cluster in [largest, inScope.first, kit.clusters.last].compactMap({ $0 }) {
            let capture = SemanticMapCapture.region(cluster, map: kit.map.vectors, index: kit.index, scopeMask: mask?.flags)
            for (offset, limit) in [(0, 25), (25, 10), (capture.documentKeys.count, 5)] {
                let card = try await json(SemanticMapRegionCard.self, client, "/api/v1/semantic/map/regions/\(cluster.id)",
                                          joined(scope, "offset=\(offset)&limit=\(limit)&layout=\(kit.map.index.layoutIdentity)"))
                #expect(card.id == cluster.id && card.name == cluster.terms.prefix(3).joined(separator: " "))
                #expect(card.countSummary == SemanticMapRegionRows.countSummary(
                    documentCount: cluster.documentCount, inScope: mask?.regionCounts[UInt16(cluster.id)]))
                #expect(card.eraRows.map(\.label) == SemanticMapRegionRows.eraRows(cluster, locale: Locale(identifier: "en_US")).map(\.label))
                #expect(card.eraRows.map(\.count) == SemanticMapRegionRows.eraRows(cluster, locale: Locale(identifier: "en_US")).map(\.count))
                #expect(card.total == capture.total && card.kept == capture.documentKeys.count && card.offset == offset)
                // One cut short names the volume its last document is in, as the app's sentence does.
                let last = capture.documentKeys.last.flatMap(SemanticMapReveal.documentKey)
                #expect(card.stopsIn == (capture.isTruncated ? last.map { kit.volumeName($0.volumeID) } : nil), "region \(cluster.id)")
                let page = Array(capture.documentKeys.dropFirst(offset).prefix(limit))
                #expect(card.documents.map { "\($0.volumeId)/\($0.documentId)" } == page, "region \(cluster.id) from \(offset)")
                for document in card.documents {
                    #expect(document.headline == kit.headline(document.volumeId, document.documentId))
                    #expect(document.served == served.contains(document.volumeId))
                    #expect(document.served || document.title == nil)
                }
            }
        }
    }

    /// A link's request: its lens, where the server draws it; the document it reveals, or that it has no place; and the
    /// region it focuses, against the layout it was named in: the kit's `SemanticMapReveal`.
    static func requests(_ kit: Kit, _ client: any TestClientProtocol) async throws {
        let path = "/api/v1/semantic/map/request"
        #expect(try await json(SemanticMapRequestAnswer.self, client, path) == SemanticMapRequestAnswer(lens: "cluster"))
        #expect(try await json(SemanticMapRequestAnswer.self, client, path, "lens=era").lens == "era")
        #expect(try await json(SemanticMapRequestAnswer.self, client, path, "lens=availability").lens == "availability")
        #expect(try await json(SemanticMapRequestAnswer.self, client, path, "lens=administration").lens == "cluster",
                "a lens this build does not have is ignored")
        let presidency = try #require(kit.administrations.first { $0.id == "nixon" })
        #expect(try await json(SemanticMapRequestAnswer.self, client, path, "administration=nixon").scopeLabel == presidency.president)

        // A served document with a point, and one of a volume the server does not serve: each revealed where the kit puts it,
        // with its day on the Timeline where the series dates it to a single one (S42b), as d1's telegram of November 9, 1960,
        // and none for a document dated to a span, as frus1961-63v06/d20 is.
        for (key, day) in [("frus1961-63v06/d1", "1960-11-09"), ("frus1969-76ve09p1/d12", "1973-04-12"), ("frus1969-76v12/d45", "1969-05-08"),
                           ("frus1961-63v06/d20", nil)] as [(String, String?)] {
            let answer = try await json(SemanticMapRequestAnswer.self, client, path, "document=\(key)&lens=era")
            let parts = try #require(SemanticMapReveal.documentKey(key))
            let revealed = try #require(SemanticMapReveal.reveal(
                volumeID: parts.volumeID, documentID: parts.documentID, index: kit.index, map: kit.map.vectors,
                clusters: kit.clusters, isReadable: { served.contains($0) }))
            let reveal = try #require(answer.reveal)
            #expect(answer.lens == "era" && answer.focus == nil && reveal.key == key && reveal.revealed)
            #expect(reveal.point?.row == revealed.selection.row && reveal.point?.regionName == revealed.selection.regionName)
            #expect(reveal.point?.served == revealed.selection.isDownloaded && revealed.selection.isDownloaded == served.contains(parts.volumeID))
            #expect(reveal.camera == .init(x: revealed.camera.centre.x, y: revealed.camera.centre.y, halfExtent: revealed.camera.halfExtent))
            #expect(reveal.camera?.halfExtent == SemanticMapReveal.documentHalfExtent)
            let days = try #require(kit.series.dates.range(at: revealed.selection.row))
            #expect(days.isDated && reveal.day == day && day == (days.isSingleDay ? SeriesMapArtifacts.isoDay(days.first) : nil), "\(key)")
            #expect(reveal.detail == nil, "a document revealed needs no notice")
        }
        // A document the map has no point for, a chapter's opening, and a key with no document: no place on the map, and
        // the notice says which documents have one, by the day the map was made, and which pages never do.
        let made = try #require(AnalyticsProvenance.dayText(ofStamp: kit.map.index.generated, locale: SearchItem.locale))
        for key in ["frus1961-63v06/ch1", "frus1961-63v06/d999999", "nothing"] {
            let answer = try await json(SemanticMapRequestAnswer.self, client, path, "document=\(key)")
            #expect(answer.reveal == .init(
                key: key, revealed: false,
                detail: "The map has a point for each document in the series as of \(made). Front matter, chapter openings, and other pages that aren’t documents have none."), "\(key)")
        }
        // A region focused in its layout; in another, or one the layout has not, the map opens unfocused.
        let region = kit.clusters[42]
        let focused = try await json(SemanticMapRequestAnswer.self, client, path, "region=42&layout=\(kit.map.index.layoutIdentity)")
        let expected = try #require(SemanticMapReveal.focus(regionID: 42, digest: kit.map.index.layoutIdentity,
                                                            artifactDigest: kit.map.index.layoutIdentity, clusters: kit.clusters))
        #expect(expected.region.id == region.id)
        #expect(focused.focus == .init(region: 42, focused: true,
                                       camera: .init(x: expected.camera.centre.x, y: expected.camera.centre.y, halfExtent: SemanticMapReveal.regionHalfExtent)))
        for query in ["region=42&layout=00000000:2026-01-01:1", "region=42", "region=999&layout=\(kit.map.index.layoutIdentity)"] {
            let answer = try await json(SemanticMapRequestAnswer.self, client, path, query)
            #expect(answer.focus?.focused == false && answer.focus?.camera == nil, "\(query) opens the map unfocused")
        }
        // A document and a region both named: the document's reveal is the finer ask, as the app takes it.
        let both = try await json(SemanticMapRequestAnswer.self, client, path, "document=frus1961-63v06/d1&region=42&layout=\(kit.map.index.layoutIdentity)")
        #expect(both.reveal?.revealed == true && both.focus == nil)
    }

    /// A scope's list names the regions the map draws no name for: each with fewer than five of the scope's documents, one
    /// included. The eras are the scope's own, so a region most of whose documents in the whole series are of another era
    /// says the volume's, and a region of one document says none (L126).
    @Test func aScopesListNamesEveryRegionAndCountsItsErasThere() async throws {
        let kit = try Kit.open()
        try await ServedFixture.run { client, _ in
            var small = 0, singles = 0, otherEra = 0
            // The fixture volumes, and one of 1906, most of whose largest region is of the years before 1900.
            for volume in Self.served.sorted() + ["frus1906p2"] {
                let mask = try #require(kit.mask(volumes: [volume]))
                let named = Set(SemanticMapLabelLayout.labelledClusters(kit.clusters, scope: mask).map(\.id))
                let answer = try await Self.json(SemanticMapScopeAnswer.self, client, "/api/v1/semantic/map/scope", "volume=\(volume)")
                #expect(Set(answer.regions.map(\.id)) == Set(mask.regionCounts.keys.map(Int.init)), "\(volume)'s regions")
                let era = try #require(kit.era(volume))
                for region in answer.regions {
                    if !named.contains(region.id) {
                        small += 1
                        #expect(region.documentCount < SemanticMapLabelLayout.minimumLabelledInScope)
                    }
                    if region.documentCount == 1 {
                        singles += 1
                        #expect(region.accessibilityValue == "1 document", "one document has no era of most")
                        continue
                    }
                    #expect(region.accessibilityValue.hasSuffix(" documents, mostly \(era.label)"), "\(volume): \(region.accessibilityValue)")
                    let whole = try #require(kit.clusters.first { $0.id == region.id })
                    if SemanticMapRegionRows.eraOfMost(whole) != era { otherEra += 1 }
                }
            }
            #expect(small > 0 && singles > 0, "the fixture volumes have regions the map names nowhere under them")
            #expect(otherEra > 0, "and one whose era in the whole series is another")
        }
    }

    /// "Mostly" is more than half: a region whose documents in the scope are evenly of two eras says its count alone. Here
    /// two volumes of two eras with as many documents in one region each.
    @Test func aRegionEvenlyOfTwoErasSaysItsCountAlone() async throws {
        let kit = try Kit.open()
        var seen: [String: (volume: String, era: CoverageEra)] = [:]
        var even: (volumes: [String], region: Int)?
        for volume in kit.mapped.sorted() where even == nil {
            guard let era = kit.era(volume), let mask = kit.mask(volumes: [volume]) else { continue }
            for (region, count) in mask.regionCounts.sorted(by: { $0.key < $1.key }) {
                if let other = seen["\(region) \(count)"], other.era != era {
                    even = ([other.volume, volume], Int(region))
                    break
                }
                seen["\(region) \(count)"] = (volume, era)
            }
        }
        let (volumes, region) = try #require(even, "two volumes of two eras share a region evenly")
        try await ServedFixture.run { client, _ in
            let answer = try await Self.json(SemanticMapScopeAnswer.self, client, "/api/v1/semantic/map/scope",
                                             "volumes=\(volumes[0])&volumes=\(volumes[1])&scopeLabel=Two")
            let shared = try #require(answer.regions.first { $0.id == region })
            #expect(shared.accessibilityValue == CountCopy.documents(shared.documentCount, locale: SearchItem.locale), "\(volumes)")
        }
    }

    /// A document written on a day two presidents held is in the term of whoever was in office when it was written, by the
    /// bundled list: Kennedy's term holds two more of the map's documents than its days alone would give it.
    @Test func aTermTakesTheDocumentsOfAHandoverByWhoWasInOffice() async throws {
        let kit = try Kit.open()
        try await ServedFixture.run { client, _ in
            var moved: [String: Int] = [:]
            for id in ["eisenhower", "kennedy", "l-johnson"] {
                let profile = try #require(kit.administrations.first { $0.id == id })
                let term = try #require(SemanticMapTerm(profile: profile))
                let mask = kit.mask(term: term, handovers: kit.handovers)
                let byDays = kit.mask(term: term, handovers: nil)
                moved[id] = mask.documentCount - byDays.documentCount
                let answer = try await Self.json(SemanticMapScopeAnswer.self, client, "/api/v1/semantic/map/scope", "administration=\(id)")
                #expect(answer.documentCount == mask.documentCount, "\(profile.president)'s documents")
                #expect(answer.summary == SemanticMapColouring.scopeSummary(term: term, mask: mask, locale: SearchItem.locale))
                let flags = try await Self.get(client, "/api/v1/semantic/map/scope/flags", "administration=\(id)")
                #expect(Array(flags.body.readableBytesView) == mask.flags && mask.flags != byDays.flags, "\(profile.president)'s mask")
            }
            #expect(moved["kennedy"] == 2, "\(moved)")
        }
    }
}
