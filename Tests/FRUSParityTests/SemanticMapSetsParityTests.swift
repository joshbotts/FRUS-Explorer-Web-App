// The map's own sets through the API (PLAN's S34b; L77, L80 and L81, FRUS-Explorer#2123, #2128 and #2129), held to the
// kit's rules over the same files, computed here apart from the server: a set of each kind, made through the API by the
// server's single reader over the fixture index, masked by the kit (`scopeMask(documentKeys:map:index:eraForVolume:)`) and said by it
// (`scopeSummary(reading:mask:indexedVolumeIDs:locale:)`) in a server's words, with its regions, its flags and its
// markers (`SemanticMapMarkers.rows`); its frame the kit's camera (`SemanticMapFraming`) on the map and on a slice; and the
// CSV's and the figure's statements, each ending with the set's line, and the figure's sentence of its markers. With them
// the sentences a server says in place of a device's, the menu's order and the menu's and the line's words, held to the
// app's source.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import NIOCore
import SemanticVectorsKit
import Testing

@testable import FRUSLightAPI

@Suite struct SemanticMapSetsParityTests {
    typealias Kit = SemanticMapReadingParityTests.Kit

    static func send(_ client: any TestClientProtocol, _ method: HTTPRequest.Method, _ path: String, _ json: String) async throws -> TestResponse {
        let response = try await WordCloudLiveParityTests.send(client, method, path, json)
        guard response.status.code < 300 else {
            throw APIParityError("\(method) \(path) answered \(response.status.code): \(String(buffer: response.body))")
        }
        return response
    }

    /// The documents a search finds, page by page, as many as a set keeps.
    static func searched(_ client: any TestClientProtocol, _ search: String) async throws -> [String] {
        var keys: [String] = []
        while true {
            let page = try await SemanticMapReadingParityTests.json(SearchResultList.self, client, "/api/v1/search",
                                                                   "\(search)&limit=50&offset=\(keys.count)")
            keys += page.items.map { "\($0.volumeId)/\($0.documentId)" }
            if page.items.isEmpty || keys.count >= min(page.total, SavedSearchCut.limit) { return keys }
        }
    }

    /// A set the reader made: its address, its name, and what the kit reads it as.
    struct Made: Sendable {
        let query: String
        let name: String
        let reading: SemanticMapScopeReading
    }

    /// One set of each kind, made through the API over the three fixture volumes: a tag on documents of two volumes, a
    /// collection of documents of two, a working corpus saved from a search, a saved search, and a collection that
    /// follows it, whose documents are the search's.
    static func make(_ client: any TestClientProtocol) async throws -> [Made] {
        let tagged = [("frus1961-63v06", "d1"), ("frus1961-63v06", "d5"), ("frus1894Nicaragua", "d10")]
        let tag = try ServedFixture.decode(UserTag.self, try await send(client, .post, "/api/v1/me/tags", #"{"name": "Kennedy and the canal"}"#))
        for (volume, document) in tagged {
            _ = try await send(client, .put, "/api/v1/me/volumes/\(volume)/documents/\(document)/tags", #"{"tagIds": ["\#(tag.id)"]}"#)
        }
        let collected = [("frus1969-76ve09p1", "d2"), ("frus1969-76ve09p1", "d3"), ("frus1894Nicaragua", "d1")]
        let collection = try ServedFixture.decode(CollectionDetail.self, try await send(client, .post, "/api/v1/me/collections", #"{"name": "Treaty talks"}"#)).id
        let entries = collected.map { #"{"volumeId": "\#($0.0)", "documentId": "\#($0.1)"}"# }.joined(separator: ", ")
        _ = try await send(client, .post, "/api/v1/me/collections/\(collection)/documents", #"{"documents": [\#(entries)]}"#)
        let corpus = try ServedFixture.decode(WorkingCorpus.self, try await send(
            client, .post, "/api/v1/me/working-corpora", #"{"name": "Canal corpus", "search": "keywords=canal"}"#)).id
        let detail = try await SemanticMapReadingParityTests.json(WorkingCorpusDetail.self, client, "/api/v1/me/working-corpora/\(corpus)")
        let corpusKeys = detail.sections.flatMap { $0.documents.map { "\($0.volumeId)/\($0.documentId)" } }
        let search = try ServedFixture.decode(SavedSearch.self, try await send(
            client, .post, "/api/v1/me/saved-searches", #"{"name": "Khrushchev", "search": "keywords=Khrushchev"}"#)).id
        let found = try await searched(client, "keywords=Khrushchev")
        let smart = try ServedFixture.decode(CollectionDetail.self, try await send(client, .post, "/api/v1/me/collections", #"{"name": "Smart"}"#)).id
        _ = try await send(client, .patch, "/api/v1/me/collections/\(smart)", #"{"savedSearchId": "\#(search)"}"#)
        let ran = SemanticMapScopeReading.Source.search(
            searchedVolumes: served.count, keptFirst: found.count >= SavedSearchCut.limit ? SavedSearchCut.limit : nil)
        #expect(!corpusKeys.isEmpty && !found.isEmpty && found.count < SavedSearchCut.limit)
        return [
            Made(query: "scopeRecord=tag:\(tag.id)", name: "Kennedy and the canal",
                 reading: SemanticMapScopeReading(kind: .tag, documentKeys: tagged.map { "\($0.0)/\($0.1)" }, source: .record)),
            Made(query: "scopeRecord=collection:\(collection)&scopeLabel=Old", name: "Treaty talks",
                 reading: SemanticMapScopeReading(kind: .collection, documentKeys: collected.map { "\($0.0)/\($0.1)" }, source: .record)),
            Made(query: "scopeRecord=workingCorpus:\(corpus)", name: "Canal corpus",
                 reading: SemanticMapScopeReading(kind: .workingCorpus, documentKeys: corpusKeys, source: .record)),
            Made(query: "scopeRecord=savedSearch:\(search)", name: "Khrushchev",
                 reading: SemanticMapScopeReading(kind: .savedSearch, documentKeys: found, source: ran)),
            Made(query: "scopeRecord=collection:\(smart)", name: "Smart",
                 reading: SemanticMapScopeReading(kind: .collection, documentKeys: found, source: ran)),
        ]
    }

    /// The volumes the server serves.
    static let served = SemanticMapReadingParityTests.served

    /// The kit's line for a reading under its mask, in a server's words: "on this server" where the kit says "on this
    /// device" of what its host has indexed; its sentences of a record deleted "here or on another device" as it says them.
    static func line(_ reading: SemanticMapScopeReading, _ mask: SemanticMapColouring.ScopeMask) -> String {
        SemanticMapColouring.scopeSummary(reading: reading, mask: mask, indexedVolumeIDs: nil, locale: SearchItem.locale)
            .replacingOccurrences(of: "on this device", with: "on this server")
    }

    static func camera(_ camera: SemanticMapCamera?) -> SemanticMapFrameAnswer.Camera? {
        camera.map { .init(x: Double($0.centre.x), y: Double($0.centre.y), halfExtent: Double($0.halfExtent)) }
    }

    @Test func eachKindsScopeAndFrameAreTheKits() async throws {
        let kit = try Kit.open()
        let slice = try SemanticMapToolsParityTests.slice(kit, from: "frus1961-63v06", to: "frus1969-76ve09p1")
        try await ServedFixture.run { client, _ in
            for made in try await Self.make(client) {
                let mask = kit.mask(documents: made.reading.documentKeys)
                let answer = try await SemanticMapReadingParityTests.json(SemanticMapScopeAnswer.self, client, "/api/v1/semantic/map/scope", made.query)
                #expect(answer.label == made.name && answer.volumeIds == nil, "\(made.name): \(answer.label ?? "")")
                #expect(answer.documentCount == mask.documentCount && answer.volumeCount == mask.volumeCount && mask.documentCount > 0, "\(made.name)")
                #expect(answer.summary == Self.line(made.reading, mask), "\(made.name): \(answer.summary ?? "")")
                #expect(answer.regionCounts == Dictionary(uniqueKeysWithValues: mask.regionCounts.map { (String($0.key), $0.value) }))
                // Every region that holds one of the set's documents, so that a set of three has its regions listed, where the
                // map names none of so few (L126).
                let listed = SemanticMapReadingParityTests.listed(kit, mask)
                #expect(answer.regions.map(\.id) == listed.map(\.id) && answer.regions.map(\.documentCount) == listed.map(\.documentCount))
                #expect(answer.regions.map(\.accessibilityValue) == listed.map(SemanticMapReadingParityTests.spoken), "\(made.name)")
                #expect(answer.inRegions == listed.reduce(0) { $0 + $1.documentCount } && answer.inRegions + answer.betweenRegions == mask.documentCount)
                if made.reading.documentKeys.count == 3 {
                    #expect(SemanticMapLabelLayout.labelledClusters(kit.clusters, scope: mask).isEmpty && !listed.isEmpty, "\(made.name)")
                }
                #expect(answer.markers == SemanticMapMarkers.rows(scopeFlags: mask.flags).map(Int.init), "\(made.name)'s markers")
                let flags = try await SemanticMapReadingParityTests.get(client, "/api/v1/semantic/map/scope/flags", made.query)
                #expect(Array(flags.body.readableBytesView) == mask.flags, "\(made.name)'s mask is the kit's")
                // The frame: the kit's camera over the set's documents, on the map and on a slice.
                let whole = SemanticMapFraming.camera(positions: kit.positions, scopeFlags: mask.flags, wholeExtent: Float(kit.map.index.gridExtent))
                let framed = try await SemanticMapReadingParityTests.json(SemanticMapFrameAnswer.self, client, "/api/v1/semantic/map/frame", made.query)
                #expect(framed.camera == Self.camera(whole) && whole != nil, "\(made.name)'s frame")
                let onSlice = SemanticMapFraming.camera(positions: slice.positions, scopeFlags: mask.flags, wholeExtent: Float(SemanticAxis.sliceExtent))
                let sliced = try await SemanticMapReadingParityTests.json(
                    SemanticMapFrameAnswer.self, client, "/api/v1/semantic/map/frame", "\(made.query)&from=frus1961-63v06&to=frus1969-76ve09p1")
                #expect(sliced.camera == Self.camera(onSlice) && onSlice != nil, "\(made.name)'s frame on the slice")
            }
        }
    }

    @Test func theExportsStatementsUnderASetAreTheKits() async throws {
        let kit = try Kit.open()
        let zone = "UTC"
        let timeZone = try #require(TimeZone(identifier: zone))
        let size = CGSize(width: 1_144, height: 900)
        try await ServedFixture.run { client, _ in
            let made = try await Self.make(client)
            for (each, lens) in zip(made, [SemanticMapLens.cluster, .era, .availability, .provenance, .cluster]) {
                let mask = kit.mask(documents: each.reading.documentKeys)
                let line = Self.line(each.reading, mask)
                // The regions' CSV: its statement ends with the set's line.
                let before = Date()
                let response = try await SemanticMapReadingParityTests.get(
                    client, "/api/v1/semantic/map/export", "\(each.query)&lens=\(lens.rawValue)&timeZone=\(zone)")
                let after = Date()
                let table = SemanticMapExport.regionsTable(clusters: SemanticMapLabelLayout.listedClusters(kit.clusters, scope: mask))
                func csv(_ moment: Date) -> String {
                    var provenance = SemanticMapExport.provenance(
                        index: kit.map.index, scopeLabel: each.name, scopedDocumentCount: mask.documentCount, lens: lens,
                        indexedVolumeCount: Self.served.count, scopeDescription: line, place: .server, locale: SearchItem.locale)
                    provenance.exportDate = moment
                    return table.provenancedCSV(provenance, for: SemanticMapToolsParityTests.host(timeZone))
                }
                let written = String(buffer: response.body)
                #expect(written == csv(before) || written == csv(after), "the regions' CSV under \(each.name)")
                #expect(written.contains(line))
                // The figure at the set's frame: its band ends the statement with the set's line, and says its markers.
                let camera = try #require(SemanticMapFraming.camera(positions: kit.positions, scopeFlags: mask.flags,
                                                                    wholeExtent: Float(kit.map.index.gridExtent)))
                let start = Date()
                let figure = try await SemanticMapReadingParityTests.json(
                    SemanticMapFigure.self, client, "/api/v1/semantic/map/plate",
                    "\(each.query)&lens=era&x=\(camera.centre.x)&y=\(camera.centre.y)&halfExtent=\(camera.halfExtent)&timeZone=\(zone)")
                let end = Date()
                let labels = SemanticMapLabelLayout.labels(for: SemanticMapLabelLayout.labelledClusters(kit.clusters, scope: mask), camera: camera, size: size)
                let ringed = SemanticMapMarkers.rows(scopeFlags: mask.flags).count
                // What the figure shows of the map and of the set, and the markers it says it draws: none where none of the set
                // is in it (L126), as all of it is at the set's own frame.
                let frame = SemanticMapExport.FigureFrame(camera: camera, size: size, labelledRegionCount: labels.count,
                                                          positions: kit.positions, scopeFlags: mask.flags)
                let marked = SemanticMapMarkers.explainedCount(ringed, in: frame)
                // The app's `exportMapFigure` under a set: the kit's short plate calls the scope by the set's kind and name, and
                // says its markers after the scope's sentence (L81); the method ends with the set's line and the markers'.
                func lines(_ moment: Date) -> [AnalyticsPlate.Line] {
                    var provenance = SemanticMapExport.provenance(
                        index: kit.map.index, scopeLabel: each.name, scopedDocumentCount: mask.documentCount, lens: .era,
                        indexedVolumeCount: Self.served.count, figureTitle: "Semantic map",
                        frame: frame, scopeDescription: line, plateScope: .set(each.reading.kind, name: each.name),
                        place: .server, locale: SearchItem.locale)
                    if let markers = SemanticMapMarkers.figureCaveat(markedDocumentCount: marked, locale: SearchItem.locale) {
                        provenance.extraCaveats.append(markers)
                    }
                    if let markers = SemanticMapMarkers.plateSentence(markedDocumentCount: marked) {
                        provenance.plate?.scope.append(markers)
                    }
                    provenance.exportDate = moment
                    let plate = AnalyticsPlate(provenance, host: SemanticMapToolsParityTests.host(timeZone), date: moment)
                    #expect(plate.method.contains(line), "the method ends the statement with \(each.name)'s line")
                    return plate.lines
                }
                #expect(figure.plate.lines == lines(start) || figure.plate.lines == lines(end), "the figure's band under \(each.name)")
                #expect(figure.plate.method.contains(line), "the figure's file says the set's line")
                #expect(figure.labels.map(\.id) == labels.map(\.id))
                // Its documents ringed while it has the kit's 100 at most: the tag, the collection and the corpus, but not the
                // search for Khrushchev, nor the collection that follows it.
                #expect(marked == ringed && ringed == (mask.documentCount <= SemanticMapMarkers.documentLimit ? mask.documentCount : 0), "\(each.name)'s rings")
                #expect((marked > 0) == ["Kennedy and the canal", "Treaty talks", "Canal corpus"].contains(each.name), "\(each.name)")
            }
        }
    }

    /// The sentences the kit says of what its host has indexed say "this server" here, and nothing else of a device but
    /// a record's deletion "here or on another device", which a reader can make on another browser or the app, as the
    /// kit says it.
    @Test func aServersWordsStandForADevicesAndAGoneRecordIsTheKits() throws {
        let kit = try Kit.open()
        let some = kit.mask(documents: ["frus1961-63v06/d1", "frus1894Nicaragua/d1"])
        let none = kit.mask(documents: [])
        func said(_ kind: SemanticMapScopeRecord.Kind, _ source: SemanticMapScopeReading.Source, _ mask: SemanticMapColouring.ScopeMask) -> String {
            SemanticMapSets.summary(SemanticMapScopeReading(kind: kind, documentKeys: [], source: source), mask: mask)
        }
        #expect(said(.savedSearch, .searchFailed, none) == "The saved search could not run on this server, so nothing is in scope.")
        #expect(said(.savedSearch, .search(searchedVolumes: 0, keptFirst: nil), none)
                == "No mapped documents in this scope. No volume is indexed on this server, so the search found nothing.")
        #expect(said(.collection, .search(searchedVolumes: 3, keptFirst: 1_000), some)
                == "In scope: the collection’s 2 documents on the map, in 2 volumes. The search ran over the 3 volumes indexed on this server. Only its first 1,000 results are in scope.")
        #expect(said(.collection, .linkedSearchGone, none) == "The saved search this collection follows has been deleted, so nothing is in scope.")
        for kind in SemanticMapScopeRecord.Kind.allCases {
            let gone = SemanticMapColouring.scopeSummary(reading: SemanticMapScopeReading(kind: kind, documentKeys: [], source: .gone),
                                                         mask: none, indexedVolumeIDs: nil, locale: SearchItem.locale)
            #expect(said(kind, .gone, none) == gone && gone.contains("here or on another device"), "\(kind)")
            for source: SemanticMapScopeReading.Source in [.record, .search(searchedVolumes: 3, keptFirst: nil), .searchFailed, .linkedSearchGone] {
                for mask in [some, none] {
                    let line = said(kind, source, mask)
                    #expect(!line.contains("device") && line == Self.line(SemanticMapScopeReading(kind: kind, documentKeys: [], source: source), mask))
                }
            }
        }
    }

    /// The menu's lists in the app's order (`SemanticMapReaderSetsMenu`), each set named as its item names it, and the
    /// words of the menu, the line and the point's card the app's, each where the app's source writes it.
    @Test func theMenuAndItsWordsAreTheApps() throws {
        let resolver = "Analytics/WordCloud/WordCloudScopeResolver.swift"
        let view = "Semantic/Map/SemanticMapSpikeView.swift"
        let sets = "Sources/FRUSLightAPI/SemanticMapSets.swift"
        try ArchivalAndSeriesMirrorParityTests.expect([
            (view, #"@Query(sort: \UserTag.name) private var tags: [UserTag]"#,
             "Sources/FRUSLightCore/UserTags.swift", #"switch a.name.localizedStandardCompare(b.name) {"#),
            (view, #"ForEach(CollectionEditorNaming.sortedByListName(collections)) { collection in"#,
             sets, #"let order = CollectionEditorNaming.listOrder($0.name, $1.name) return order != .orderedSame ? order == .orderedAscending : $0.id < $1.id"#),
            ("Models/Collection.swift", #"return order != .orderedSame ? order == .orderedAscending : $0.id.uuidString < $1.id.uuidString"#,
             sets, #"return .init(id: try fields.uuid("id").uuidString, name: try fields.text("name"))"#),
            (view, #"@Query(sort: \WorkingCorpus.name) private var corpora: [WorkingCorpus]"#,
             sets, #"let read = try corpora.map(WorkingCorpusRoutes.read).sorted { switch $0.name.localizedStandardCompare($1.name) {"#),
            (view, #"@Query(sort: \SavedSearch.createdAt, order: .reverse) private var savedSearchCopies: [SavedSearch]"#,
             "Sources/FRUSLightAPI/SavedSearches.swift", #"return x != y ? x > y : a.offset < b.offset"#),
            // Each set named as its item names it: a collection by the name its row prints, a corpus as its rows name it,
            // a saved search with none "Untitled".
            (view, #"name: SemanticMapScopeReader.name(of: collection))"#,
             sets, #"collections: named.map { .init(id: $0.id, name: CollectionEditorNaming.listName(savedName: $0.name)) },"#),
            (resolver, #"static func name(of corpus: WorkingCorpus) -> String { CorporaAxis.displayName(corpus) }"#,
             sets, #"workingCorpora: read.map { .init(id: $0.id.uuidString, name: WorkingCorpusRoutes.displayName($0)) },"#),
            (resolver, #"search.name.isEmpty ? String(localized: "semanticMap.scope.research.untitled", defaultValue: "Untitled") : search.name"#,
             sets, #"saved.name.isEmpty ? appWords("semanticMap.scope.research.untitled", "Untitled") : saved.name"#),
            // A saved search's set keeps as many of its results as the app's, which is fewer than Search lists, and says where
            // it stopped. Each finds the search's person again among its index's people first (FRUS-Explorer#2269).
            (resolver, #"let limit = SavedSearchCut.limit do {"#, sets, #"static let searchLimit = SavedSearchCut.limit"#),
            (resolver, #"parameters: saved.searchParameters.findingPerson(using: personMentionStore), limit: limit)"#,
             sets, #"""
             let keys = try await SearchPerson.running(saved.parameters, among: served.persons) { person in
                 try await reading.searched(person.parameters, for: space, in: store, served: served)
             }
             """#),
            (resolver, #"""
             let results = try await searchService.search(
                 parameters: saved.searchParameters.findingPerson(using: personMentionStore), limit: limit)
             """#,
             "Sources/FRUSLightAPI/SemanticMapReading.swift",
             #"return .success(try await search.service.search(parameters: parameters, limit: SemanticMapSets.searchLimit)"#),
            (resolver, #"keptFirst: results.count >= limit ? limit : nil))"#,
             sets, #"keptFirst: keys.count >= searchLimit ? searchLimit : nil))"#),
            // The point's card opens its region in Browse, under the map's layout (L79).
            (view, #"Button(String(localized: "semanticMap.selection.showInBrowse", defaultValue: "Show Cluster in Browse")) { openBrowseCluster(cluster) }"#,
             "web:analytics/SemanticMapCards.tsx", #"to="/browse/clusters/$clusterId" params={{ clusterId: String(point.regionId) }}"#),
        ])

        let sources = NoteViewParityTests.Sources()
        let resolverSource = try sources.app(resolver)
        let viewSource = try sources.app(view)
        let server = try SearchSetParityTests.server(sets)
        let block = try NoteViewParityTests.block("semanticAnalytics", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        for (key, words, web) in [
            ("semanticMap.scope.set.kind.tag", "Tag", "tag: 'Tag',"),
            ("semanticMap.scope.set.kind.collection", "Collection", "collection: 'Collection',"),
            ("semanticMap.scope.set.kind.workingCorpus", "Working Corpus", "workingCorpus: 'Working Corpus',"),
            ("semanticMap.scope.set.kind.savedSearch", "Saved Search", "savedSearch: 'Saved Search',"),
        ] {
            #expect(NoteViewParityTests.writes(resolverSource, key, words), "the app writes \(key)")
            #expect(server.contains(#"appWords("\#(key)", "\#(words)")"#), "the server writes \(key)")
            #expect(block.contains(web), "copy.ts holds \(web)")
        }
        #expect(NoteViewParityTests.writes(resolverSource, "semanticMap.scope.research.untitled", "Untitled"))
        #expect(NoteViewParityTests.writes(viewSource, "semanticMap.scope.research", "Your Research"))
        #expect(block.contains("group: (kind: string) => `Your Research: ${kind}`,"))
        #expect(NoteViewParityTests.writes(viewSource, "semanticMap.scope.set.searching", "Running the saved search…"))
        #expect(block.contains("searching: 'Running the saved search…',"))
        #expect(NoteViewParityTests.writes(viewSource, "semanticMap.selection.showInBrowse", "Show Cluster in Browse"))
        #expect(block.contains("showInBrowse: 'Show Cluster in Browse',"))
    }
}
