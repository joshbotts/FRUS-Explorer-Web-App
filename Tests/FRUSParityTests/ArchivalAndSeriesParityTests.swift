// Archival Analytics and About the Series (PLAN's S24h), over the kit's fixture index imported as an export. Every
// series the API gives is held to the kit's own, computed here apart from the server by a host that decodes the
// bundled files with the kit's loaders and builds what the app's views build: the Collections ranking with its caption,
// reach, notes, table and groups (`ArchivalCollectionsData`, `ArchivalCounts`), the full list, the co-citation network
// with its layout, its placed labels and its dock's sentences (`ArchivalNetworkBuilder`, `GraphNodeLabels`,
// `ArchivalCounts`) at the server's estimate of the canvas's font, the flows on both layers with what is said of them
// (`ArchivalFlowsData`, `ArchivalFlowsCopy`), Your Library over a host's own pipeline
// (`ArchivalLibraryProfile`), and About the Series' four dashboards (`SeriesProductionData`, `SeriesGeographyData`,
// `SourceProvenanceData`, `AdministrationProfilesData`, the top collections) with each chart's years cut by the kit's
// `effectiveDomain`, its axis and the lines under it, by decade, the kit's `SeriesDecades` and `LastDecade`, and its
// table the kit's `ChartInspectorAdapters`; and each CSV's method block, line for line, is
// the kit's `AnalyticsProvenance.csvPreambleLines(for:)` for the statement the app's view writes, and each figure's band
// the kit's `plateLines(for:)`.

import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import FTS5Store
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import SourceNoteKit
import Testing

@testable import FRUSCoreKit
@testable import FRUSLightAPI

@Suite struct ArchivalAndSeriesParityTests {
    /// The bundled files as a host decodes them with the kit's loaders, apart from the server's.
    struct Host: @unchecked Sendable {
        let catalogue: [VolumeManifestEntry]
        let authority: CollectionAuthorityIndex
        let usage: CollectionUsageIndex
        let external: ExternalCitationIndex
        let decimal: DecimalClassLabelTable
        let subjectNumeric: SubjectNumericLabelTable
        let flows: ProvenanceFlowIndex
        let sourceProvenance: SourceProvenanceIndex
        let administrations: AdministrationProfilesIndex
        let taxonomy: [TagTaxonomyEntry]

        static func open() throws -> Host {
            let directory = ServedFixture.resources
            func at(_ name: String) -> URL { directory.appendingPathComponent(name) }
            return Host(
                catalogue: try FixedVolumeCatalogue(contentsOf: at("manifest.json")).citableEntries,
                authority: try CollectionAuthorityIndex(contentsOf: at("collection-authority.json")),
                usage: try CollectionUsageIndex(contentsOf: at("collection-usage-index.json")),
                external: try ExternalCitationIndex(contentsOf: at("external-citation-index.json")),
                decimal: try DecimalClassLabelTable(contentsOf: at("decimal-class-labels.json")),
                subjectNumeric: try SubjectNumericLabelTable(contentsOf: at("subject-numeric-labels.json")),
                flows: try ProvenanceFlowIndex(contentsOf: at("provenance-flow-index.json")),
                sourceProvenance: try SourceProvenanceIndex(contentsOf: at("source-provenance-index.json")),
                administrations: try AdministrationProfilesIndex(contentsOf: at("administration-profiles-index.json")),
                taxonomy: try JSONDecoder().decode([TagTaxonomyEntry].self, from: Data(contentsOf: at("volume-tag-taxonomy.json"))))
        }

        func collections(_ scope: Set<String>?) -> ArchivalCollectionsData {
            ArchivalCollectionsData.make(
                authority: authority.collections, usage: usage,
                coverage: ArchivalVolumeCoverage.map(from: catalogue, limitedTo: scope),
                external: external, labels: decimal, subjectNumericLabels: subjectNumeric,
                authorityCount: seriesCount)
        }

        /// The authority's count and day, as the app's `CollectionAuthorityStore.seriesCount` reads it (row L118).
        var seriesCount: AnalyticsProvenance.SeriesCount? { authority.seriesCount(countedWith: usage.seriesCount) }

        /// The volumes this version offers, with no listing read, as the server's catalogue is in a test (row L118).
        var catalog: AnalyticsProvenance.SeriesCatalog {
            AnalyticsProvenance.SeriesCatalog(offeredVolumeIds: Set(catalogue.map(\.volumeId)), listing: nil)
        }

        var placeRegions: [String: GeographicRegion] {
            var map: [String: GeographicRegion] = [:]
            for tag in taxonomy where TagCategory(rawValue: tag.category) == .places {
                map[tag.slug] = GeographicRegion.from(subcategory: tag.subcategory)
            }
            return map
        }

        func tagName(_ slug: String) -> String { taxonomy.first { $0.slug == slug }?.displayName ?? slug }

        func entries(_ scope: Set<String>?) -> [VolumeManifestEntry] {
            scope.map { ids in catalogue.filter { ids.contains($0.volumeId) } } ?? catalogue
        }
    }

    static func number(_ value: Double) -> String { String(format: "%.12f", value) }

    static func lines(_ table: ChartInspectorData) -> [String] {
        ["table \(table.title)", "columns \(table.columns.joined(separator: " | "))"] + table.rows.map { "row \($0.cells.joined(separator: " | "))" }
    }

    static func lines(_ table: CorpusAnalyticsAnswer.Table?) -> [String] {
        guard let table else { return ["no table"] }
        return ["table \(table.title)", "columns \(table.columns.joined(separator: " | "))"] + table.rows.map { "row \($0.joined(separator: " | "))" }
    }

    /// The first line two lists differ at, for a failure's message.
    static func difference(_ api: [String], _ kit: [String]) -> String {
        PersonAndCrossReferenceParityTests.difference(api, kit)
    }

    /// A value as a query's part.
    static func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~")))!
    }

    /// Asks the fixture server each path in turn and decodes each answer.
    static func read<T: Decodable & Sendable>(_ type: T.Type, _ paths: [String]) async throws -> [T] {
        try await ServedFixture.run { client, _ in
            var answers: [T] = []
            for path in paths {
                let response = try await client.execute(uri: path, method: .get)
                guard response.status == .ok else { throw APIParityError("\(path): \(response.status.code) \(String(buffer: response.body))") }
                answers.append(try ServedFixture.decode(T.self, response))
            }
            return answers
        }
    }

    // MARK: - Collections

    struct CollectionsAsk: CustomStringConvertible, Sendable {
        var band: Int
        var lens: ArchivalUnitLens
        var weight: ArchivalWeight
        var umbrella: Bool
        /// The scope's query and the volumes it holds, as the test resolves them, and its label.
        var scopeQuery = ""
        var scope: Set<String>?
        var label: String?

        var query: String {
            "band=\(band)&lens=\(lens.rawValue)&weight=\(weight.rawValue)&umbrella=\(umbrella)" + (scopeQuery.isEmpty ? "" : "&\(scopeQuery)")
        }

        var description: String { query }
    }

    /// The weight the app's view draws a stored one in: volumes where the bundle cannot draw it.
    static func weight(_ stored: ArchivalWeight, lens: ArchivalUnitLens, data: ArchivalCollectionsData) -> ArchivalWeight {
        switch stored {
        case .volumes: .volumes
        case .documents: data.supportsDocumentWeight ? .documents : .volumes
        case .unprintedPointers: data.supportsPointerWeight ? .unprintedPointers : .volumes
        }
    }

    static func kit(_ data: ArchivalCollectionsData, _ ask: CollectionsAsk) -> [String] {
        let english = PersonAndCrossReferenceParityTests.english
        let band = ArchivalEraBand.all[ask.band]
        let weight = Self.weight(ask.weight, lens: ask.lens, data: data)
        let ranking = data.ranking(band: band, lens: ask.lens, weight: weight, hidingUmbrella: !ask.umbrella)
        var lines = ["weight \(weight.rawValue)"]
        lines += ranking.rows.map {
            "row \($0.id) \($0.label) \($0.category.rawValue) \($0.value) \($0.gloss ?? "-") \($0.glossAlternates.joined(separator: "/"))"
        }
        lines.append("caption " + ArchivalCounts.rankingCaption(band: band, bandVolumeCount: ranking.bandVolumeCount,
                                                                 unitsReached: ranking.unitsReached, lens: ask.lens,
                                                                 measuresPrintedMaterial: weight.measuresPrintedMaterial, locale: english))
        if !ranking.rows.isEmpty {
            lines += Self.lines(ChartInspectorData(
                id: "archival.ranking", title: ask.lens == .namedCollections ? "Top collections by era" : "Top central-file classes by era",
                columns: ["Archival unit", "Custodian", weight.title],
                rowCells: ranking.rows.map { [$0.label, $0.category.displayName, "\($0.value)"] }))
            // The full list is offered under every chart with a bar, one shorter than the chart's twelve too.
            lines.append("all " + ArchivalCounts.showAll(ranking.unitsReached, lens: ask.lens, locale: english))
        }
        // The files of each group the class lens draws as one bar, in the ranking's order and by the weight ranked.
        for group in ranking.rows.filter(\.isFamily) where ask.lens == .centralFileClasses {
            lines.append("group \(group.name) \(ArchivalCounts.files(group.leaves.count, locale: english))")
            lines += group.leaves.map { "file \($0.key) \($0.gloss ?? "-") \($0.value(weight: weight))" }
        }
        if let notes = data.noteCount(band: band) {
            lines.append("denominator " + ArchivalCounts.sourceNoteLine(
                band: band, volumeCount: ranking.bandVolumeCount, noteCount: notes, barCount: ranking.rows.count,
                share: ranking.shownShare(weight: weight), scopeLabel: ask.label, locale: english))
            // The other lens, where its units carry more than twice as much of the era.
            let other: ArchivalUnitLens = ask.lens == .namedCollections ? .centralFileClasses : .namedCollections
            if data.reach(band: band, lens: other) > data.reach(band: band, lens: ask.lens) * 2 {
                lines.append("pointer " + ArchivalCounts.switchLens(to: other))
            }
        }
        if let leftOut = ArchivalCounts.umbrellaCaveat(ranking, weight: weight, locale: english) {
            lines.append("umbrella " + leftOut)
        }
        return lines
    }

    static func api(_ answer: ArchivalCollectionsAnswer) -> [String] {
        var lines = ["weight \(answer.weight)"]
        lines += answer.ranking.rows.map {
            "row \($0.id) \($0.label) \($0.category) \($0.value) \($0.gloss ?? "-") \($0.glossAlternates.joined(separator: "/"))"
        }
        lines.append("caption " + answer.ranking.caption)
        if answer.ranking.table != nil { lines += Self.lines(answer.ranking.table) }
        if let all = answer.showAllUnits { lines.append("all \(all)") }
        for group in answer.families?.items ?? [] {
            lines.append("group \(group.name) \(group.count)")
            lines += group.leaves.map { "file \($0.key) \($0.gloss ?? "-") \($0.value)" }
        }
        if let denominator = answer.denominator {
            lines.append("denominator \(denominator.sentence)")
            if let pointer = denominator.pointer { lines.append("pointer \(pointer)") }
        }
        if let umbrella = answer.caveats.first(where: { $0.hasPrefix(Self.leftOut) }) { lines.append("umbrella \(umbrella)") }
        return lines
    }

    /// How the kit's sentence on the Central Files a ranking leaves out begins, whatever it goes on to say of them.
    static let leftOut = "The ranking leaves out the Central Files cited without years, "

    @Test func everyCollectionsRankingIsTheKits() async throws {
        let host = try Host.open()
        let subseries = Set(host.catalogue.filter { $0.subseries == "1961-63" }.map(\.volumeId))
        let kennedy = Set(host.administrations.administrations.first { $0.id == "kennedy" }!.volumes.map(\.volumeId))
            .intersection(Set(host.catalogue.map(\.volumeId)))
        let scopes: [(query: String, ids: Set<String>?, label: String?)] = [
            ("", nil, nil),
            ("subseries=1961-63", subseries, "1961-63"),
            ("administration=kennedy", kennedy, "John F. Kennedy"),
            ("volumes=frus1961-63v06&volumes=frus1969-76ve09p1&scopeLabel=Mine", ["frus1961-63v06", "frus1969-76ve09p1"], "Mine"),
        ]
        var asks: [CollectionsAsk] = []
        for scope in scopes {
            for band in ArchivalEraBand.all.map(\.index) {
                for lens in ArchivalUnitLens.allCases {
                    for weight in ArchivalWeight.allCases {
                        // Every weight and lens over the whole series; over a scope, each lens's default weight and the
                        // umbrella shown, which the scope narrows alike.
                        if !scope.query.isEmpty, weight == .unprintedPointers { continue }
                        for umbrella in [false, true] where scope.query.isEmpty || !umbrella || lens == .namedCollections {
                            asks.append(CollectionsAsk(band: band, lens: lens, weight: weight, umbrella: umbrella,
                                                       scopeQuery: scope.query, scope: scope.ids, label: scope.label))
                        }
                    }
                }
            }
        }
        let answers = try await Self.read(ArchivalCollectionsAnswer.self, asks.map { "/api/v1/analytics/archives?\($0.query)" })
        var built: [String: ArchivalCollectionsData] = [:]
        for (ask, answer) in zip(asks, answers) {
            let data = built[ask.scopeQuery] ?? host.collections(ask.scope)
            built[ask.scopeQuery] = data
            let kit = Self.kit(data, ask)
            #expect(Self.api(answer) == kit, "\(ask): \(Self.difference(Self.api(answer), kit))")
            // The weights the menu offers are the kit's support, a class's volumes being the usage index's too, and the scope
            // chip names the scope.
            #expect(answer.weights.map(\.enabled) == [data.supportsDocumentWeight, ask.lens == .namedCollections || data.supportsDocumentWeight,
                                                      data.supportsPointerWeight], "\(ask)")
            #expect(answer.scope.label == (ask.label ?? "Whole corpus"), "\(ask)")
            #expect(answer.ranking.rows.isEmpty == (answer.ranking.empty != nil) && answer.ranking.rows.isEmpty == (answer.showAllUnits == nil), "\(ask)")
        }
        #expect(answers.count == asks.count && asks.count >= 150)
        // At least one ask exercises each kind of answer the fixtures give: rows, fewer than the chart's twelve, a group, a
        // pointer to the other lens, and a withheld umbrella, with the reason where its bar would flatten the others' and
        // its count alone where it wouldn't.
        #expect(answers.contains { !$0.ranking.rows.isEmpty })
        #expect(answers.contains { !$0.ranking.rows.isEmpty && $0.ranking.rows.count < ArchivalCollectionsData.rowCap && $0.showAllUnits != nil })
        #expect(answers.contains { $0.families != nil } && answers.contains { $0.denominator?.pointer != nil })
        let leftOut = answers.flatMap(\.caveats).filter { $0.hasPrefix(Self.leftOut) }
        #expect(leftOut.contains { $0.contains("since a bar of ") } && leftOut.contains { !$0.contains("since a bar of ") })
        #expect(leftOut.allSatisfy { $0.hasSuffix(" To include them, set **Central Files** to **Shown**.") })
        // A group's files count what its bar counts, so the same era's differ by the weight.
        func files(_ weight: ArchivalWeight) -> [Int] {
            zip(asks, answers).flatMap { ask, answer -> [Int] in
                guard ask.scope == nil, ask.band == 2, ask.lens == .centralFileClasses, ask.weight == weight else { return [] }
                return (answer.families?.items ?? []).flatMap(\.leaves).map(\.value)
            }
        }
        #expect(!files(.volumes).isEmpty && files(.volumes) != files(.documents))
    }

    @Test func everyUnitIsTheKitsUncappedRanking() async throws {
        let host = try Host.open()
        let data = host.collections(nil)
        let asks = [(0, ArchivalUnitLens.namedCollections, ArchivalWeight.documents), (1, .centralFileClasses, .volumes),
                    (2, .namedCollections, .unprintedPointers), (4, .centralFileClasses, .documents),
                    // The era whose source notes name the Central Files without years, which the list leaves out as the chart does.
                    (2, .namedCollections, .documents)]
        let answers = try await Self.read(ArchivalUnitsAnswer.self, asks.map {
            "/api/v1/analytics/archives/units?band=\($0.0)&lens=\($0.1.rawValue)&weight=\($0.2.rawValue)"
        })
        for (ask, answer) in zip(asks, answers) {
            let weight = Self.weight(ask.2, lens: ask.1, data: data)
            let ranking = data.ranking(band: ArchivalEraBand.all[ask.0], lens: ask.1, weight: weight, hidingUmbrella: true, limit: .max)
            // Named for what it lists, All Collections or All Classes, with the kit's count and its line on what it leaves out.
            #expect(answer.title == ArchivalCounts.fullListTitle(lens: ask.1), "\(ask)")
            #expect(answer.header == ArchivalCounts.units(ranking.rows.count, lens: ask.1, locale: PersonAndCrossReferenceParityTests.english)
                    + " · " + ArchivalEraBand.all[ask.0].title, "\(ask)")
            #expect(answer.footer == ArchivalCounts.fullListFooter(weight: weight, leavesOutUmbrella: ranking.hiddenUmbrellaValue != nil), "\(ask)")
            #expect(answer.rows.map { "\($0.rank) \($0.id) \($0.label) \($0.value)" }
                    == ranking.rows.enumerated().map { "\($0.offset + 1). \($0.element.id) \($0.element.label) \($0.element.value)" },
                    "\(ask)")
        }
        #expect(answers.contains { $0.rows.count > ArchivalCollectionsData.rowCap }, "an uncapped list lists more than the chart's cap")
        #expect(Set(answers.map(\.title)).count == 2 && answers.contains { $0.footer.contains("leaves out the Central Files") })
    }

    // MARK: - Network

    struct NetworkAsk: CustomStringConvertible, Sendable {
        var focus: String
        var measure: ArchivalEdgeMeasure = .sharedVolumes
        var threshold = 0.25
        var expansion: ArchivalUmbrellaExpansion = .collapsed
        var selected: String?
        var group: ArchivalRepositoryCategory?
        var only = false

        var query: String {
            var parts = ["focus=\(ArchivalAndSeriesParityTests.encode(focus))", "measure=\(measure.rawValue)",
                         "threshold=\(String(format: "%.2f", threshold))", "expansion=\(expansion.rawValue)", "width=720", "height=420"]
            if let selected { parts.append("selected=\(ArchivalAndSeriesParityTests.encode(selected))") }
            if let group { parts.append("group=\(group.rawValue)") }
            if only { parts.append("only=true") }
            return parts.joined(separator: "&")
        }

        var description: String { query }
    }

    static func size(_ text: String, _ fontSize: Double) -> CGSize {
        CGSize(width: CGFloat(Double(text.count) * fontSize * 0.55), height: CGFloat(fontSize * 1.25))
    }

    static func point(_ value: CGPoint) -> String { String(format: "%.6f,%.6f", Double(value.x), Double(value.y)) }

    static func rect(_ value: CGRect) -> String {
        String(format: "%.6f,%.6f,%.6f,%.6f", Double(value.origin.x), Double(value.origin.y), Double(value.size.width), Double(value.size.height))
    }

    static func kit(_ host: Host, _ ask: NetworkAsk) -> [String] {
        let english = PersonAndCrossReferenceParityTests.english
        let focus = host.authority.collections.first { $0.id == ask.focus }!
        let graph = ArchivalNetworkBuilder.graph(focus: focus, in: host.authority.collections, usage: host.usage, measure: ask.measure,
                                                 minimumRelativeStrength: ask.threshold, expansion: ask.expansion)
        var drawn = graph
        if ask.only, let group = ask.group {
            let kept = graph.nodes.filter { $0.category == group }
            if !kept.isEmpty {
                drawn = ArchivalNetworkGraph(focus: graph.focus, focusCategory: graph.focusCategory, nodes: kept,
                                             nodesAboveThreshold: graph.nodesAboveThreshold, partnersTotal: graph.partnersTotal,
                                             strongestMeasureValue: kept.map(\.measureValue).max() ?? graph.strongestMeasureValue,
                                             expandedUmbrella: graph.expandedUmbrella, expansion: graph.expansion,
                                             expansionNotDrawn: graph.expansionNotDrawn, measure: graph.measure,
                                             minimumRelativeStrength: graph.minimumRelativeStrength)
            }
        }
        var lines = graph.nodes.isEmpty ? [] : drawn.nodes.map {
            "node \($0.id) \($0.label) \($0.kind == .collection ? "collection" : "centralFileClass") \($0.category.rawValue) \($0.sharedVolumeCount) \($0.sharedDocumentCount.map(String.init) ?? "-") \(number($0.relativeStrength))"
        }
        guard !graph.nodes.isEmpty else {
            return lines + ["empty " + ArchivalCounts.networkNothingToDraw(
                graph.focus, partners: graph.partnersTotal, isMatched: host.usage.hasRow(forCollectionId: graph.focus.id), locale: english)]
        }
        let layout = ArchivalNetworkBuilder.layout(drawn, in: CGSize(width: 720, height: 420), captionSize: { text in
            let size = Self.size(text, 9)
            return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
        })
        lines += layout.positions.sorted { $0.key < $1.key }.map { "at \($0.key) \(point($0.value))" }
        lines += layout.ringRadii.map { String(format: "ring %.6f", Double($0)) }
        lines += ArchivalRepositoryCategory.allCases.compactMap { category in
            layout.captions[category].map { "caption \(category.rawValue) \($0.text) \(rect($0.rect))" }
        }
        let selected = drawn.nodes.contains { $0.id == ask.selected } ? ask.selected : nil
        let texts = ArchivalNetworkBuilder.drawnLabels(in: drawn)
        var sizes: [String: CGSize] = [:]
        for id in ArchivalNetworkBuilder.labelPriority(drawn, selectedNodeId: selected) {
            sizes[id] = Self.size(texts[id] ?? "", id == drawn.focus.id ? 9 : 8)
        }
        let requests = ArchivalNetworkBuilder.labelRequests(drawn, layout: layout, selectedNodeId: selected, sizes: sizes)
        let placed = GraphNodeLabels.place(requests, avoiding: ArchivalNetworkBuilder.labelObstacles(layout))
        lines += requests.compactMap { request in placed[request.id].map { "label \(request.id) \(texts[request.id] ?? "") \(rect($0))" } }
        if let node = graph.nodes.first(where: { $0.id == ask.selected }) {
            lines.append("card " + ArchivalNetworkBuilder.cardDetail(for: node, in: graph, usage: host.usage, locale: english))
        } else if let group = ask.group {
            // A group's card is of the whole graph, whatever the canvas draws, and offers a lower threshold where there is one.
            lines.append("group " + ArchivalCounts.networkGroup(group, in: graph, canLowerThreshold: ask.threshold > 0.05, locale: english))
        }
        lines.append("dock " + ArchivalCounts.networkSummary(graph, locale: english))
        lines += Self.lines(ChartInspectorData(
            id: "archival.network", title: "Collections cited in the same volumes as \(graph.focusLabel)",
            columns: ["Archival unit", "Kind", "Custodian", "Shared volumes", "Shared documents", "Share of strongest link"],
            rowCells: graph.nodes.map(ArchivalNetworkBuilder.exportCells(for:))))
        return lines
    }

    static func api(_ answer: ArchivalNetworkAnswer) -> [String] {
        var lines = answer.nodes.map {
            "node \($0.id) \($0.label) \($0.kind) \($0.category) \($0.sharedVolumes) \($0.sharedDocuments.map(String.init) ?? "-") \(number($0.relativeStrength))"
        }
        guard let layout = answer.layout else { return lines + ["empty \(answer.empty?.detail ?? "")"] }
        lines += layout.positions.sorted { $0.key < $1.key }.map { "at \($0.key) " + String(format: "%.6f,%.6f", $0.value.x, $0.value.y) }
        lines += layout.ringRadii.map { String(format: "ring %.6f", $0) }
        lines += ArchivalRepositoryCategory.allCases.compactMap { category in
            layout.captions[category.rawValue].map {
                "caption \(category.rawValue) \($0.text) " + String(format: "%.6f,%.6f,%.6f,%.6f", $0.rect.x, $0.rect.y, $0.rect.width, $0.rect.height)
            }
        }
        lines += answer.labels.map {
            "label \($0.id) \($0.text) " + String(format: "%.6f,%.6f,%.6f,%.6f", $0.rect.x, $0.rect.y, $0.rect.width, $0.rect.height)
        }
        if let card = answer.dock.node { lines.append("card \(card.detail)") }
        if let group = answer.dock.group { lines.append("group \(group.detail)") }
        lines.append("dock \(answer.dock.summary)")
        lines += Self.lines(answer.table)
        return lines
    }

    @Test func everyNetworkIsTheKits() async throws {
        let host = try Host.open()
        let candidates = ArchivalNetworkView.focusCandidates(host.authority.collections, searchText: "")
        let seed = try #require(ArchivalNetworkView.seedFocus(host.authority.collections))
        let foci = [seed.id] + candidates.prefix(4).map(\.id).filter { $0 != seed.id } + [candidates[40].id, candidates[150].id]
        var asks: [NetworkAsk] = []
        for focus in foci {
            for measure in ArchivalEdgeMeasure.allCases {
                for threshold in [0.05, 0.25, 0.6] {
                    asks.append(NetworkAsk(focus: focus, measure: measure, threshold: threshold))
                }
            }
            for expansion in [ArchivalUmbrellaExpansion.decimalClasses, .subjectNumeric] {
                asks.append(NetworkAsk(focus: focus, threshold: 0.1, expansion: expansion))
            }
        }
        // A partner shown, a group, and the group alone, around the first focus.
        let first = host.authority.collections.first { $0.id == seed.id }!
        let graph = ArchivalNetworkBuilder.graph(focus: first, in: host.authority.collections, usage: host.usage, measure: .sharedVolumes,
                                                 minimumRelativeStrength: 0.25, expansion: .collapsed)
        for node in graph.nodes.prefix(3) {
            asks.append(NetworkAsk(focus: seed.id, selected: node.id))
        }
        for category in ArchivalRepositoryCategory.allCases {
            asks.append(NetworkAsk(focus: seed.id, group: category))
            asks.append(NetworkAsk(focus: seed.id, group: category, only: true))
            // At the lowest threshold a group's card offers no lower one.
            asks.append(NetworkAsk(focus: seed.id, threshold: 0.05, group: category))
        }
        // Where no class of a schedule has a link strong enough, the Central Files keep their circle.
        asks.append(NetworkAsk(focus: "lot:66D110", expansion: .decimalClasses))
        asks.append(NetworkAsk(focus: "lot:62D1", expansion: .subjectNumeric))
        // Nothing to draw: no other collection in two of its volumes; no document matched to it; and none shared.
        asks.append(NetworkAsk(focus: "lot:66D199"))
        asks.append(NetworkAsk(focus: "txt:department of state|inr-nie file", measure: .sharedDocuments))
        asks.append(NetworkAsk(focus: "lot:72D406", measure: .sharedDocuments))
        let answers = try await Self.read(ArchivalNetworkAnswer.self, asks.map { "/api/v1/analytics/archives/network?\($0.query)" })
        for (ask, answer) in zip(asks, answers) {
            let kit = Self.kit(host, ask)
            #expect(Self.api(answer) == kit, "\(ask): \(Self.difference(Self.api(answer), kit))")
        }
        #expect(answers.contains { !$0.nodes.isEmpty && $0.nodes.contains { $0.kind == "centralFileClass" } }, "an expansion draws classes")
        // Each of the dock's sentences that a graph may or may not have, and each reason for nothing drawn, is met.
        for sentence in ["six circles at most for each custodian.", "The graph draws the ", "of all the volumes that cite either collection",
                         "the smaller of their two document counts", " drawn in place of their circle", "No decimal class has a link strong enough to show.",
                         "No subject-numeric class has a link strong enough to show."] {
            #expect(answers.contains { $0.dock.summary.contains(sentence) }, "\(sentence)")
        }
        #expect(answers.suffix(3).allSatisfy { $0.nodes.isEmpty && $0.empty?.title == "No Links to Show" })
        #expect(Set(answers.compactMap(\.empty?.detail)).count >= 3, "\(answers.compactMap(\.empty?.detail))")
        // The first focus is the seed, as the view seeds it, when none is named.
        let seeded = try await Self.read(ArchivalNetworkAnswer.self, ["/api/v1/analytics/archives/network"])
        #expect(seeded.first?.focus?.id == seed.id)
    }

    /// The rows of the bundled usage index, read here apart from the kit: the ids it lists, and the place in that list of
    /// each row's collection.
    struct UsageRows: Decodable {
        let collectionIds: [String]
        let collections: [Row]

        struct Row: Decodable {
            let key: Int

            enum CodingKeys: String, CodingKey { case key = "k" }
        }

        var ids: Set<String> { Set(collections.map { collectionIds[$0.key] }) }
    }

    /// Which collections the app matched a document to, which an empty network says of its focus. The app asks the usage
    /// index's `hasRow(forCollectionId:)`, which the kit keeps to itself, so the server reads them from the documents that
    /// every era ranks: they're the ones the index has a row for, each of them and no other. That takes every volume of the
    /// series to be in some era, which this says first.
    @Test func theMatchedCollectionsAreTheUsageIndexs() async throws {
        let host = try Host.open()
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let placed = try await ArchivalAnalyticsRoutes.collections(.whole, resources: resources).volumesPlaced
        #expect(placed == host.catalogue.count, "a volume in no era has its documents in no ranking")
        let rows = try JSONDecoder().decode(UsageRows.self, from: Data(contentsOf: ServedFixture.resources.appendingPathComponent("collection-usage-index.json"))).ids
        let matched = try await ArchivalNetworkRoutes.matchedCollectionIds(resources)
        #expect(matched.subtracting(rows).sorted() == [])
        #expect(rows.subtracting(matched).sorted() == [])
        // For each collection of the authority, what the app's own question answers; some have a document and some have none.
        let apart = host.authority.collections.map(\.id).filter { matched.contains($0) != host.usage.hasRow(forCollectionId: $0) }
        #expect(apart == [])
        let known = host.authority.collections.count { matched.contains($0.id) }
        #expect(known > 1_000 && known < host.authority.collections.count, "\(known) of \(host.authority.collections.count)")
    }

    // MARK: - Flows

    struct FlowsAsk: CustomStringConvertible, Sendable {
        var layer: ArchivalFlowLayer
        var focus: String?
        var direction: ArchivalFlowDirection = .outgoing
        /// The flow selected, whose card the answer has.
        var selected: String?

        var query: String {
            var parts = ["layer=\(layer.rawValue)", "direction=\(direction.rawValue)"]
            if let focus { parts.append("focus=\(ArchivalAndSeriesParityTests.encode(focus))") }
            if let selected { parts.append("selected=\(ArchivalAndSeriesParityTests.encode(selected))") }
            return parts.joined(separator: "&")
        }

        var description: String { query }
    }

    static func endpoint(_ endpoint: ArchivalFlowEndpoint) -> String {
        "\(endpoint.id) \(endpoint.label) \(endpoint.repository ?? "-") \(endpoint.category.rawValue) \(endpoint.count) \(endpoint.isRemainder)"
    }

    static func endpoint(_ endpoint: ArchivalFlowsAnswer.Endpoint) -> String {
        "\(endpoint.id) \(endpoint.label) \(endpoint.repository ?? "-") \(endpoint.category) \(endpoint.count) \(endpoint.isRemainder)"
    }

    static func percent(_ share: Double) -> String {
        share.formatted(.percent.precision(.fractionLength(1)).locale(PersonAndCrossReferenceParityTests.english))
    }

    /// The kit's flows for an ask: a layer's, over the series or around a focus.
    static func flows(_ host: Host, _ ask: FlowsAsk) -> ArchivalFlowsData {
        let entries = Dictionary(host.catalogue.map { ($0.volumeId, $0) }, uniquingKeysWith: { first, _ in first })
        return switch (ask.layer, ask.focus.flatMap { host.authority.record(id: $0) }) {
        case (.toUnprinted, nil): .corpusWideExternal(index: host.external, authority: host.authority, entriesById: entries)
        case (.toUnprinted, let focus?): .focusedExternal(on: focus, direction: ask.direction, index: host.external, authority: host.authority, entriesById: entries)
        case (_, nil): .corpusWide(index: host.flows, authority: host.authority)
        case (_, let focus?): .focused(on: focus, direction: ask.direction, index: host.flows, authority: host.authority)
        }
    }

    /// "1 reference", "1,774 references": a count in the app's words for one and for more.
    static func counted(_ count: Int, _ one: String, _ many: String) -> String { count == 1 ? "1 \(one)" : "\(english(count)) \(many)" }

    /// The kit's flows for an ask, in the API's shape: the pairs, each with what a screen reader hears, or the endpoints and
    /// the remainder, the diagram's caption and total, the selected flow's card, and the caveats, each sentence the kit's,
    /// or the app's with the kit's numbers.
    static func kit(_ host: Host, _ ask: FlowsAsk) -> [String] {
        let english = PersonAndCrossReferenceParityTests.english
        let data = flows(host, ask)
        var lines: [String] = []
        if data.focus == nil {
            lines += data.topPairs.map { "pair \(endpoint($0.source)) → \(endpoint($0.target))" }
            lines += data.topPairs.map { "says \($0.source.label) to \($0.target.label), \(counted($0.source.count, "reference", "references"))" }
        } else if data.endpoints.isEmpty {
            // Which way nothing runs, in the layer's words, with the focus's name free of a mark the sentence would double.
            let focus = data.focus?.name ?? ""
            let name = CollectionNameMarks.inSentence(focus), last = CollectionNameMarks.inSentence(focus, endsSentence: true)
            let sentence = switch (ask.layer, ask.direction) {
            case (.betweenPrinted, .outgoing): "No reference runs from \(name) to another collection."
            case (.betweenPrinted, .incoming): "No reference runs from another collection to \(last)."
            case (.toUnprinted, .outgoing): "No footnote on a document from \(name) names unprinted material in another collection."
            case (.toUnprinted, .incoming): "No footnote on a document from another collection names unprinted material in \(last)."
            }
            lines.append("none \(sentence)")
        } else {
            lines += data.endpoints.map { "end \(endpoint($0))" }
            lines += data.endpoints.map { "says \(counted($0.count, "reference", "references"))" }
            lines += data.allEndpoints.dropFirst(ArchivalFlowsData.endpointCap).map { "rest \(endpoint($0))" }
            lines.append("caption " + ArchivalFlowsCopy.caption(data, direction: ask.direction, locale: english))
            lines.append("total " + counted(data.totalReferences, "reference", "references"))
            if let selected = data.endpoints.first(where: { $0.id == ask.selected && !$0.isRemainder }) {
                lines.append("card " + ArchivalFlowsCopy.card(selected.count, of: data.totalReferences, layer: ask.layer,
                                                              direction: ask.direction, locale: english))
            }
        }
        if let facts = data.externalFacts {
            lines.append("caveat " + ArchivalFlowsCopy.unprintedScope(facts, volumesScanned: data.volumesScanned, locale: english))
            lines.append("caveat Of these citations, \(percent(facts.inheritedShare)) come from an “Ibid.” that the app follows back. That’s a reading, not a quotation, as the ⓘ explains.")
        } else {
            lines.append("caveat Of these references, \(percent(data.footnoteShare)) are footnotes. While annotating material from one collection, the editors pointed the reader to material from another. It is not necessarily a relationship between the archives themselves.")
            // The volumes the diagrams draw from, where the data counts them.
            if let volumes = data.volumesBetweenCollections {
                let series = counted(data.volumesScanned, "volume", "volumes")
                let references = counted(data.classBetweenReferences, "reference", "references")
                let pairs = counted(data.classBetweenPairs, "pair", "pairs")
                lines.append("caveat Across the series, \(Self.english(volumes)) of the \(series) \(volumes == 1 ? "has" : "have") a reference from one collection to another. The central-file classes left out of the diagrams carry \(references) over \(pairs). These figures cover the whole series whatever this server has indexed, and carry no dates, so this mode cannot be narrowed to a period.")
            }
        }
        return lines
    }

    static func api(_ answer: ArchivalFlowsAnswer) -> [String] {
        var lines: [String] = []
        if let pairs = answer.corpusWide?.pairs {
            lines += pairs.map { "pair \(endpoint($0.source)) → \(endpoint($0.target))" }
            lines += pairs.map { "says \($0.accessibilityLabel)" }
        }
        if let none = answer.none { lines.append("none \(none.detail)") }
        if let diagram = answer.diagram {
            lines += diagram.endpoints.map { "end \(endpoint($0))" }
            lines += diagram.endpoints.map { "says \($0.accessibilityValue)" }
            lines += diagram.remainder.map { "rest \(endpoint($0))" }
            lines.append("caption \(diagram.caption)")
            lines.append("total \(diagram.focusTotal)")
        }
        if let card = answer.card { lines.append("card \(card.detail)") }
        return lines + answer.caveats.lines.map { "caveat \($0)" }
    }

    @Test func everyFlowIsTheKits() async throws {
        let host = try Host.open()
        var asks = [FlowsAsk(layer: .betweenPrinted), FlowsAsk(layer: .toUnprinted)]
        let printed = ArchivalFlowsData.focusCandidates(index: host.flows, authority: host.authority).map(\.record.id)
        let unprinted = ArchivalFlowsData.externalFocusCandidates(index: host.external, authority: host.authority).map(\.record.id)
        for (layer, foci) in [(ArchivalFlowLayer.betweenPrinted, printed), (.toUnprinted, unprinted)] {
            for focus in [foci[0], foci[1], foci[min(25, foci.count - 1)], foci[foci.count - 1]] {
                for direction in ArchivalFlowDirection.allCases {
                    let ask = FlowsAsk(layer: layer, focus: focus, direction: direction)
                    asks.append(ask)
                    // The same with its first flow selected, whose card says what share it is of the diagram's references.
                    if focus == foci[0] || focus == foci[foci.count - 1], let first = Self.flows(host, ask).endpoints.first {
                        asks.append(FlowsAsk(layer: layer, focus: focus, direction: direction, selected: first.id))
                    }
                }
            }
        }
        let answers = try await Self.read(ArchivalFlowsAnswer.self, asks.map { "/api/v1/analytics/archives/flows?\($0.query)" })
        for (ask, answer) in zip(asks, answers) {
            let kit = Self.kit(host, ask)
            let api = Self.api(answer)
            #expect(api == kit, "\(ask): \(Self.difference(api, kit))")
        }
        #expect(answers.contains { $0.diagram.map { !$0.remainder.isEmpty } ?? false }, "a focus folds a remainder")
        // A focus draws its diagram or says it has none, never both; the series' pairs stand alone.
        for (ask, answer) in zip(asks, answers) {
            #expect(ask.focus == nil ? answer.diagram == nil && answer.none == nil && answer.corpusWide != nil
                    : (answer.diagram == nil) != (answer.none == nil), "\(ask)")
        }
        #expect(answers.contains { $0.focus != nil && $0.diagram != nil }, "a focus draws its diagram")
        // A flow's card, and the one that is a diagram's only reference; and a focus with nothing to draw on each layer.
        #expect(answers.contains { $0.card?.detail.contains(" of the ") == true } && answers.contains { $0.card?.detail.contains(", the only one that ") == true })
        #expect(Set(answers.filter { $0.none != nil }.map(\.layer)).count == 2, "\(answers.compactMap(\.none?.detail))")
    }

    // MARK: - Your Library

    @Test func yourLibraryIsTheKitsProfileOfTheServedIndex() async throws {
        let host = try Host.open()
        let built = try await FixtureIndex.value()
        let resources = try IndexingResources.loading(fromDirectory: ServedFixture.resources)
        let store = try FTS5Store(readingDatabaseAt: built.copy)
        let pipeline = try IndexingPipeline(readingIndexAt: built.copy, fts5Store: store, resources: resources,
                                            volumesDirectory: Repository.layout.tei)
        let profile = ArchivalLibraryProfile.make(
            groups: try await pipeline.archivalLibraryGroups(),
            collectionGroups: try await pipeline.archivalLibraryCollectionGroups(),
            coverage: ArchivalVolumeCoverage.map(from: host.catalogue, limitedTo: nil),
            authority: host.authority)
        #expect(!profile.isEmpty, "the fixtures carry source notes")
        let answer = try #require(try await Self.read(ArchivalLibraryAnswer.self, ["/api/v1/analytics/archives/library"]).first)
        #expect(answer.empty == nil)
        #expect(answer.composition.items.map { "\($0.category) \($0.documents)" }
                == profile.composition.map { "\($0.category.rawValue) \($0.documentCount)" })
        #expect(answer.bands.items.map { "\($0.band) \($0.category) \($0.documents)" }
                == profile.bands.flatMap { band in band.categories.map { "\(band.band.title) \($0.category.rawValue) \($0.documentCount)" } })
        #expect(answer.collections.rows.map { "\($0.id) \($0.name)" } == profile.collections.map { "\($0.record.id) \($0.record.name)" })
        // What the charts count: the three volumes' source notes, and how many more volumes the series has.
        let english = PersonAndCrossReferenceParityTests.english
        #expect(answer.intro == ArchivalCounts.libraryIntro(notes: profile.noteCount, volumes: profile.volumeCount, indexed: 3,
                                                            others: host.catalogue.count - 3, locale: english)
                    .replacingOccurrences(of: "you’ve indexed", with: "this server has indexed"))
        #expect(answer.intro.hasSuffix(" The series has \(Self.english(host.catalogue.count - 3)) more volumes."), "\(answer.intro)")
        // How many of how many collections are listed, and the source notes that name none.
        #expect(answer.collections.caption == ArchivalCounts.libraryCollections(profile, locale: english))
        #expect(answer.collections.rows.map(\.count) == profile.collections.map { Self.counted($0.documentCount, "doc", "docs") })
        #expect(answer.composition.items.map(\.accessibilityValue) == profile.composition.map {
            "\(Self.counted($0.documentCount, "document", "documents")), \(ArchivalLibraryView.percentString($0.documentCount, of: profile.noteCount, locale: english))"
        })
        #expect(Self.lines(answer.collections.table) == Self.lines(ChartInspectorData(
            id: "c", title: "Your most-cited collections", columns: ["Archival unit", "Custodian", "Documents"],
            rowCells: profile.collections.map { [$0.record.name, $0.record.repository ?? ArchivalRepositoryCategory.from($0.record).displayName, "\($0.documentCount)"] })))
    }

    // MARK: - About the Series

    struct SeriesAsk: CustomStringConvertible, Sendable {
        var dashboard: String
        var from: Int?
        var to: Int?
        var scopeQuery = ""
        var scope: Set<String>?
        var label: String?
        var extra = ""

        var query: String {
            var parts: [String] = []
            if let from { parts.append("from=\(from)") }
            if let to { parts.append("to=\(to)") }
            if !scopeQuery.isEmpty { parts.append(scopeQuery) }
            if !extra.isEmpty { parts.append(extra) }
            return parts.joined(separator: "&")
        }

        var description: String { "\(dashboard)?\(query)" }
    }

    static func marks(_ chart: SeriesChart) -> [String] {
        var read = ["chart \(chart.id) \(chart.title)"] + chart.marks.map { "\($0.x) \(number($0.y)) \($0.series ?? "-")" }
        read += (chart.steps ?? []).map { "step \($0.x) \(number($0.y))" }
        read += Self.lines(chart.table)
        read += Self.frame(chart.notes, axis: chart.domain.map { $0[0]...$0[1] }, only: chart.onlyDecade)
        return read
    }

    /// What a chart has besides its marks and its table: the lines under it, its axis, where it is fixed, and the one decade
    /// it draws, where it draws no other.
    static func frame(_ notes: [String?] = [], axis: ClosedRange<Int>? = nil, only: Int? = nil) -> [String] {
        notes.compactMap { $0 }.map { "note \($0)" }
            + ["axis \(axis.map { "\($0.lowerBound) to \($0.upperBound)" } ?? "of its marks") \(only.map { "one decade, \($0)" } ?? "")"]
    }

    /// The frame of a chart by decade, from the kit's rules (row L176): the decades drawn, whole, and where they hold years
    /// outside those chosen, the app's line that says so; then the kit's line on the last one, for a chart of shares.
    static func frame(_ drawn: [Int], for domain: ClosedRange<Int>, bars: Bool = false, last: LastDecade? = nil, isScoped: Bool) -> [String] {
        let decades = SeriesDecades(drawn, for: domain)
        let years = domain.lowerBound == domain.upperBound ? "\(domain.lowerBound)" : "\(domain.lowerBound)–\(domain.upperBound)"
        return frame([decades.holdYearsOutside ? "By decade, this chart counts whole decades, so it includes years outside \(years)." : nil,
                      last?.note(isScoped: isScoped, locale: SearchItem.locale)],
                     axis: bars ? decades.barAxis : decades.axis, only: decades.isOne ? decades.drawn[0] : nil)
    }

    /// What the page says at its foot of a scope, by its name.
    static func scopeLines(_ ask: SeriesAsk) -> [String] {
        ask.label.map { ["These charts count only the volumes in your scope, “\($0).” To see the rest, choose Whole series above."] } ?? []
    }

    static func english(_ count: Int) -> String { count.formatted(.number.locale(PersonAndCrossReferenceParityTests.english)) }

    static func seriesAsks(_ host: Host, dashboard: String, defaultEnd: Int) -> [SeriesAsk] {
        let subseries = Set(host.catalogue.filter { $0.subseries == "1969-76" }.map(\.volumeId))
        return [
            SeriesAsk(dashboard: dashboard),
            SeriesAsk(dashboard: dashboard, from: 1945, to: min(1975, defaultEnd)),
            SeriesAsk(dashboard: dashboard, from: 1990, to: defaultEnd),
            // Years that cut a decade, and one decade alone.
            SeriesAsk(dashboard: dashboard, from: 1933, to: 1945),
            SeriesAsk(dashboard: dashboard, from: 1950, to: 1959),
            SeriesAsk(dashboard: dashboard, scopeQuery: "subseries=1969-76", scope: subseries, label: "1969-76"),
            SeriesAsk(dashboard: dashboard, scopeQuery: "volumes=frus1961-63v06&volumes=frus1894Nicaragua&volumes=notInTheSeries&scopeLabel=Mine",
                      scope: ["frus1961-63v06", "frus1894Nicaragua"], label: "Mine"),
        ]
    }

    @Test func productionAndGeographyAreTheKits() async throws {
        let host = try Host.open()
        let production = Self.seriesAsks(host, dashboard: "production", defaultEnd: 2026)
        let geography = Self.seriesAsks(host, dashboard: "geography", defaultEnd: 1993)
        let producedAnswers = try await Self.read(SeriesProductionAnswer.self, production.map { "/api/v1/about/production?\($0.query)" })
        for (ask, answer) in zip(production, producedAnswers) {
            let data = SeriesProductionData(entries: host.entries(ask.scope))
            let domain = effectiveDomain(userStart: ask.from ?? 1861, userEnd: ask.to ?? 2026, kind: .production)
            let points = data.lagPoints(in: domain)
            let buckets = data.volumesPerPrintYearByEra(in: domain)
            let cumulative = data.cumulativeByPrintYear(in: domain)
            var kit = ["chart lag Publication lag over time"] + points.map { "\($0.printYear) \(Self.number(Double($0.lagYears))) \($0.coverageEra.label)" }
            kit += PublicationLagTarget.stepPoints(in: domain).map { "step \($0.year) \(Self.number(Double($0.targetYears)))" }
            kit += Self.lines(ChartInspectorAdapters.lagTable(points)) + Self.frame(axis: domain)
            kit += ["chart perYear Volumes published per year"] + buckets.map { "\($0.printYear) \(Self.number(Double($0.count))) \($0.pubEra.label)" }
            kit += Self.lines(ChartInspectorAdapters.perYearTable(buckets)) + Self.frame(axis: domain)
            kit += ["chart cumulative Cumulative volumes published"] + cumulative.map { "\($0.printYear) \(Self.number(Double($0.cumulativeCount))) -" }
            kit += Self.lines(ChartInspectorAdapters.cumulativeTable(cumulative)) + Self.frame(axis: domain)
            let api = answer.charts.flatMap(Self.marks)
            #expect(api == kit, "\(ask): \(Self.difference(api, kit))")
            // The running total is the scope's; the count at the foot is the catalogue's, whatever the scope.
            #expect(answer.charts[2].caption == (ask.scope == nil
                ? "The series has grown to the \(data.total) volumes in the app’s catalog. Each is counted from the year it was printed."
                : "The \(data.total) volumes in this scope, each counted from the year it was printed."), "\(ask)")
            #expect(answer.caveats.lines.last?.contains("cover the \(host.entries(nil).count) volumes the app") == true, "\(ask)")
            #expect(Array(answer.caveats.lines.dropLast()) == Self.scopeLines(ask), "\(ask)")
            #expect(answer.frame.scopeLabel == "Scope: \(ask.label ?? "Whole series")", "\(ask)")
        }
        let geographyAnswers = try await Self.read(SeriesGeographyAnswer.self, geography.map { "/api/v1/about/geography?\($0.query)" })
        let catalogue = SeriesGeographyData(entries: host.entries(nil), placeRegions: host.placeRegions)
        for (ask, answer) in zip(geography, geographyAnswers) {
            let data = SeriesGeographyData(entries: host.entries(ask.scope), placeRegions: host.placeRegions)
            let domain = effectiveDomain(userStart: ask.from ?? 1861, userEnd: ask.to ?? 1993, kind: .coverage)
            let shares = data.regionShareByDecade(in: domain)
            // The chart draws the kit's zeros, which the table leaves out.
            var kit = ["chart trend Regional emphasis over time"]
            kit += SeriesGeographyData.stacked(shares).map { "\($0.decade) \(Self.number($0.share)) \($0.region.displayName)" }
            kit += Self.lines(ChartInspectorAdapters.regionTrendTable(shares))
            kit += Self.frame(shares.map(\.decade), for: domain, last: data.lastDecade(in: domain), isScoped: ask.scope != nil)
            kit += ["chart totals Overall regional emphasis"]
            kit += data.regionTotals.map { "\($0.region.displayName) \(Self.number(Double($0.volumeCount))) \($0.region.displayName)" }
            kit += Self.lines(ChartInspectorAdapters.regionTotalsTable(data.regionTotals)) + Self.frame()
            kit += ["chart countries Most-covered countries"]
            kit += data.topCountries.map { "\(host.tagName($0.slug)) \(Self.number(Double($0.volumeCount))) -" }
            kit += Self.lines(ChartInspectorAdapters.topCountriesTable(data.topCountries, displayName: host.tagName)) + Self.frame()
            let api = answer.charts.flatMap(Self.marks)
            #expect(api == kit, "\(ask): \(Self.difference(api, kit))")
            #expect(answer.caveats.lines.last?.contains(
                " \(catalogue.volumesWithAnyRegion) of the \(catalogue.totalVolumes) cataloged volumes carry a place tag that maps to a region.") == true, "\(ask)")
            #expect(Array(answer.caveats.lines.dropLast()) == Self.scopeLines(ask), "\(ask)")
        }
        #expect(geographyAnswers.contains { $0.charts[0].onlyDecade != nil } && geographyAnswers.contains { $0.charts[0].notes.count == 1 })
    }

    @Test func sourcingAndItsTopCollectionsAreTheKits() async throws {
        let host = try Host.open()
        var asks = Self.seriesAsks(host, dashboard: "sourcing", defaultEnd: 1993)
        asks.append(SeriesAsk(dashboard: "sourcing", extra: "hidden=centralDecimalFile&hidden=unrecognized"))
        asks.append(SeriesAsk(dashboard: "sourcing", from: 1930, to: 1950, extra: "hidden=lotFile"))
        // Volumes that print no source notes, as none for 1906 and earlier does.
        asks.append(SeriesAsk(dashboard: "sourcing", scopeQuery: "subseries=1861",
                              scope: Set(host.catalogue.filter { $0.subseries == "1861" }.map(\.volumeId)), label: "1861"))
        let answers = try await Self.read(SeriesSourcingAnswer.self, asks.map { "/api/v1/about/sourcing?\($0.query)" })
        for (ask, answer) in zip(asks, answers) {
            let data = SourceProvenanceData(index: host.sourceProvenance, scopeVolumeIds: ask.scope)
            let hidden = Set(ask.extra.components(separatedBy: "&").compactMap { $0.hasPrefix("hidden=") ? SourceProvenanceCategory(rawValue: String($0.dropFirst(7))) : nil })
            let start = ask.from ?? 1861
            let end = ask.to ?? 1993
            let domain = effectiveDomain(userStart: start, userEnd: end, kind: .coverage)
            let shares = data.shareByDecade(in: domain, excluding: hidden)
            let composition = data.overallComposition(excluding: hidden)
            let density = data.notesByDecade(in: domain)
            #expect(answer.empty == nil && (answer.scopeEmpty != nil) == data.shareByDecade.isEmpty, "\(ask)")
            if data.shareByDecade.isEmpty {
                #expect(answer.charts.isEmpty && answer.supportsScope && answer.scopeEmpty?.title == "No Source Notes in This Scope", "\(ask)")
                continue
            }
            var kit = ["chart mix Archival provenance over time"] + shares.map { "\($0.decade) \(Self.number($0.share)) \($0.category.displayName)" }
            kit += Self.lines(ChartInspectorAdapters.provenanceMixTable(shares))
            kit += Self.frame(shares.map(\.decade), for: domain, last: data.lastDecade(in: domain), isScoped: ask.scope != nil)
            kit += ["chart composition Overall provenance composition"]
            kit += composition.map { "\($0.category.shortName) \(Self.number(Double($0.noteCount))) \($0.category.displayName)" }
            kit += Self.lines(ChartInspectorAdapters.compositionTable(composition)) + Self.frame()
            kit += ["chart density The documentary base by decade"] + density.map { "\($0.decade) \(Self.number(Double($0.totalNotes))) -" }
            kit += Self.lines(ChartInspectorAdapters.densityTable(density))
            kit += Self.frame(density.map(\.decade), for: domain, bars: true, isScoped: ask.scope != nil)
            let api = answer.charts.flatMap(Self.marks)
            #expect(api == kit, "\(ask): \(Self.difference(api, kit))")
            #expect(answer.supportsScope == data.supportsVolumeScope)
            // The top collections: the kit's ranking over the bands the years overlap, the named collections, the
            // umbrella withheld, the documents where the usage index gives them.
            let collections = host.collections(ask.scope)
            let bands = ArchivalEraBand.bands(overlapping: start, through: end)
            let ranking = collections.ranking(bands: bands, lens: .namedCollections,
                                              weight: collections.supportsDocumentWeight ? .documents : .volumes,
                                              hidingUmbrella: true, limit: ArchivalCollectionsData.rowCap)
            #expect(answer.topCollections.rows.map { "\($0.id) \($0.label) \($0.value) \($0.category)" }
                    == ranking.rows.map { "\($0.id) \($0.label) \($0.value) \($0.category.rawValue)" }, "\(ask)")
            #expect(answer.topCollections.footnotes == Self.footnotes(ranking, collections, ask), "\(ask): \(answer.topCollections.footnotes)")
        }
        #expect(answers.contains { !$0.topCollections.rows.isEmpty } && answers.last?.scopeEmpty != nil)
        #expect(answers.contains { $0.charts.first?.onlyDecade != nil } && answers.contains { $0.charts.last?.notes.isEmpty == false })
    }

    /// The lines under the list of collections: how many of how many, whose, and what share of those volumes' source notes;
    /// the Central Files it leaves out, against its largest; and that its bars count volumes, where they do.
    static func footnotes(_ ranking: ArchivalRanking, _ collections: ArchivalCollectionsData, _ ask: SeriesAsk) -> [String] {
        guard !ranking.rows.isEmpty else { return [] }
        let weight: ArchivalWeight = collections.supportsDocumentWeight ? .documents : .volumes
        // The eras the years meet, by the asks above, where they aren't all five.
        let eras: String? = switch (ask.from, ask.to) {
        case (1945?, 1975?): "1976 or earlier"
        case (1990?, _): "1977–1992"
        case (1933?, 1945?): "1947 or earlier"
        case (1950?, 1959?): "1948–1960"
        case (1930?, 1950?): "1960 or earlier"
        default: nil
        }
        let isScoped = ask.scope != nil
        let whose = if let eras {
            isScoped ? "this scope’s volumes for \(eras) draw on" : "the volumes for \(eras) draw on"
        } else {
            isScoped ? "the volumes in this scope draw on" : "the whole series draws on"
        }
        let notes = eras == nil && !isScoped ? "its source notes" : "those volumes’ source notes"
        let (shown, all) = (ranking.rows.count, ranking.unitsReached)
        var first = shown < all ? "The list shows \(english(shown)) of the \(english(all)) collections that \(whose)."
            : all == 1 ? "The list shows the 1 collection that \(whose)." : "The list shows all \(english(all)) collections that \(whose)."
        if let share = ranking.shownShare(weight: weight) {
            first += " \(shown == 1 ? "It accounts" : "Together they account") for \(ArchivalCounts.shareText(share, locale: SearchItem.locale)) of \(notes)."
        }
        let hidden = ranking.hiddenUmbrellaValue.map {
            ArchivalCounts.umbrellaLeftOut($0, weight: weight, flattensScale: false, locale: SearchItem.locale)
                + " The largest collection here has \(english(ranking.rows[0].value)). To see both, open Archival Analytics."
        }
        return [first] + [hidden].compactMap { $0 }
            + (weight == .documents ? [] : ["This server couldn’t read its document counts, so these bars count volumes. Ask the person who runs it to restart or update it."])
    }

    /// The same lines at the sizes no scope of the series reaches: one collection, one volume, and no share for a list that
    /// counts volumes; and the counts of an administration's documents.
    @Test func theSeriesSentencesHaveTheirForms() {
        func ranking(_ rows: Int, of all: Int, volumes: Int, hidden: Int? = nil) -> ArchivalRanking {
            ArchivalRanking(rows: (0..<rows).map {
                ArchivalRankingRow(id: "\($0)", label: "\($0)", name: "\($0)", category: .presidentialLibrary, value: 1_640 - $0)
            }, hiddenUmbrellaValue: hidden, unitsReached: all, bandVolumeCount: volumes)
        }
        func line(_ ranking: ArchivalRanking, _ share: Double?, _ eras: [ArchivalEraBand] = [], scoped: Bool = false) -> String {
            TopCollectionsCopy.howMany(ranking, share: share, of: .init(count: ranking.bandVolumeCount, eras: eras, isScoped: scoped))
        }
        let eras = ArchivalEraBand.all
        #expect(line(ranking(12, of: 753, volumes: 122), 0.3, [eras[1]])
                == "The list shows 12 of the 753 collections that the volumes for 1948–1960 draw on. Together they account for 30% of those volumes’ source notes.")
        #expect(line(ranking(12, of: 1_833, volumes: 553), 0.108)
                == "The list shows 12 of the 1,833 collections that the whole series draws on. Together they account for 11% of its source notes.")
        #expect(line(ranking(9, of: 9, volumes: 122), nil, Array(eras[0...1])) == "The list shows all 9 collections that the volumes for 1960 or earlier draw on.")
        #expect(line(ranking(1, of: 1, volumes: 122), 0.002, Array(eras[1...2]))
                == "The list shows the 1 collection that the volumes for 1948–1968 draw on. It accounts for under 1% of those volumes’ source notes.")
        #expect(line(ranking(5, of: 5, volumes: 1), 0.4, scoped: true)
                == "The list shows all 5 collections that the volume in this scope draws on. Together they account for 40% of that volume’s source notes.")
        #expect(line(ranking(5, of: 6, volumes: 1), nil, [eras[0]], scoped: true)
                == "The list shows 5 of the 6 collections that this scope’s volume for 1947 or earlier draws on.")
        #expect(line(ranking(5, of: 5, volumes: 1), nil, [eras[1]]) == "The list shows all 5 collections that the volume for 1948–1960 draws on.")
        #expect(TopCollectionsCopy.centralFiles(ranking(12, of: 753, volumes: 122, hidden: 12_076), weight: .documents)
                == "The ranking leaves out the Central Files cited without years, which 12,076 documents name. The largest collection here has 1,640. To see both, open Archival Analytics.")
        #expect(TopCollectionsCopy.centralFiles(ranking(12, of: 753, volumes: 122), weight: .documents) == nil)
        #expect(SeriesAnalyticsCopy.cumulativeCaption(1, isScoped: true) == "The 1 volume in this scope, counted from the year it was printed.")
        #expect(SeriesAnalyticsCopy.documents(10_376, oneDay: 9_431, span: 945) == "10,376 (9,431 dated to one day, and 945 to a span)")
        #expect(SeriesAnalyticsCopy.wholeDecadesNote(outside: 1953...1953)
                == "By decade, this chart counts whole decades, so it includes years outside 1953.")
    }

    @Test func administrationsAreTheKits() async throws {
        let host = try Host.open()
        var asks = Self.seriesAsks(host, dashboard: "administrations", defaultEnd: 2026)
        asks.append(SeriesAsk(dashboard: "administrations", extra: "editorialNotes=true"))
        asks.append(SeriesAsk(dashboard: "administrations", from: 1900, to: 1930, extra: "editorialNotes=true&administration=wilson"))
        asks.append(SeriesAsk(dashboard: "administrations", from: 1900, to: 1930, extra: "administration=kennedy"))
        // Kennedy's documents in these volumes are all dated to a span, so with those left out his list has none.
        let fifties = Set(host.catalogue.filter { $0.subseries == "1952-54" }.map(\.volumeId))
        for extra in ["administration=kennedy", "administration=kennedy&editorialNotes=true"] {
            asks.append(SeriesAsk(dashboard: "administrations", scopeQuery: "subseries=1952-54", scope: fifties, label: "1952-54", extra: extra))
        }
        let answers = try await Self.read(SeriesAdministrationsAnswer.self, asks.map { "/api/v1/about/administrations?\($0.query)" })
        for (ask, answer) in zip(asks, answers) {
            let notes = ask.extra.contains("editorialNotes=true")
            let data = AdministrationProfilesData(index: host.administrations, includeEditorialNotes: notes, scopeVolumeIds: ask.scope)
            let start = ask.from ?? 1861
            let end = ask.to ?? 2026
            // The administrations whose terms the years overlap, an open term running to the production ceiling.
            let visible = data.profiles.filter { profile in
                guard let termStart = Int(profile.start.prefix(4)) else { return true }
                let termEnd = profile.end.flatMap { Int($0.prefix(4)) } ?? 2026
                return termStart <= end && termEnd >= start
            }
            let perYear = visible.filter { $0.termYears > 0 }
            let kitDocuments = visible.map { "\(Int($0.documentCount)) \($0.party.displayName)" }
            let kitPerYear = perYear.map { "\(Self.number($0.volumesPerAdministrationYear)) \($0.party.displayName)" }
            if visible.isEmpty {
                #expect(answer.narrowedEmpty != nil && answer.charts.isEmpty, "\(ask)")
                continue
            }
            #expect(answer.charts.map(\.title) == ["Documents per administration", "Volumes per Year in Office"], "\(ask)")
            #expect(answer.charts[0].marks.map { "\(Int($0.y)) \($0.series ?? "-")" } == kitDocuments, "\(ask)")
            #expect(answer.charts[1].marks.map { "\(Self.number($0.y)) \($0.series ?? "-")" } == kitPerYear, "\(ask)")
            #expect(Self.lines(answer.charts[0].table) == Self.lines(ChartInspectorAdapters.administrationDocumentsTable(visible)), "\(ask)")
            #expect(Self.lines(answer.charts[1].table) == Self.lines(ChartInspectorAdapters.administrationVolumesPerYearTable(perYear)), "\(ask)")
            // The detail: the administration picked if in view, else the most documented in view, with the kit's shares.
            let picked = ask.extra.components(separatedBy: "&").first { $0.hasPrefix("administration=") }.map { String($0.dropFirst(15)) }
            let focus = visible.first { $0.id == picked } ?? visible.max { $0.documentCount < $1.documentCount }
            let detail = try #require(answer.detail)
            #expect(detail.focus == focus?.id, "\(ask)")
            #expect(detail.volumes.map(\.id) == data.volumeShares(for: detail.focus).map(\.id), "\(ask)")
            #expect(detail.volumes.map(\.documents) == data.volumeShares(for: detail.focus).map {
                $0.documentCount == 1 ? "1 document" : "\(Self.english($0.documentCount)) documents"
            }, "\(ask)")
            #expect((detail.volumesEmpty != nil) == detail.volumes.isEmpty, "\(ask)")
            let shown = try #require(focus)
            #expect(detail.stats.first { $0.label == "Documents" }?.value == (notes
                ? "\(Self.english(shown.documentCount)) (\(Self.english(shown.pointDocCount)) dated to one day, and \(Self.english(shown.rangeDocCount)) to a span)"
                : Self.english(shown.pointDocCount)), "\(ask)")
            #expect(answer.caveats.lines.last?.contains("the series’ \(data.volumesCovered) volumes.") == true, "\(ask)")
            #expect(detail.volumes.map(\.proportion) == data.volumeShares(for: detail.focus).map {
                $0.proportion.formatted(.percent.precision(.fractionLength(0)).locale(PersonAndCrossReferenceParityTests.english))
            }, "\(ask)")
        }
        #expect(answers.dropLast().last?.detail?.volumesEmpty != nil && answers.last?.detail?.volumes.count == 1)
    }

    // MARK: - The exports

    /// One export: its path and query, the statement the app's view writes for it at a moment, and its table, the
    /// kit's rows under the app's columns.
    struct Export: Sendable {
        var path: String
        var query: String
        var statement: @Sendable (Date) -> AnalyticsProvenance
        var table: ChartInspectorData
        var figure: Bool
    }

    /// A table under its columns, which a CSV writes after its method block (`ChartInspectorData.csv`).
    static func table(_ columns: [String], _ rows: [[String]]) -> ChartInspectorData {
        ChartInspectorData(id: "export", title: "", columns: columns, rowCells: rows)
    }

    /// The ranking's table as `rankingInspector` writes it: each unit, its custodian and its value.
    static func rankingTable(_ ranking: ArchivalRanking, weight: ArchivalWeight) -> ChartInspectorData {
        table(["Archival unit", "Custodian", weight.title], ranking.rows.map { [$0.label, $0.category.displayName, "\($0.value)"] })
    }

    /// The ranking's statement as `rankingProvenance` writes it, over a scope or the series.
    static func rankingStatement(_ ranking: ArchivalRanking, band: ArchivalEraBand, weight: ArchivalWeight,
                                 scopeLabel: String?) -> AnalyticsProvenance {
        // Since L118 the statement names the file its ranking was read from, with the day it counted (`counted:`).
        ArchivalAnalyticsExport.ranking(
            band: band, lens: .namedCollections, weight: weight, hiddenUmbrella: ranking.hiddenUmbrellaValue,
            unitsReached: ranking.unitsReached, bandVolumeCount: ranking.bandVolumeCount,
            noteCount: ranking.bandNoteCount, shownValue: ranking.shownValue, scopeLabel: scopeLabel,
            counted: ranking.seriesCount, umbrellaFlattensScale: ranking.hiddenUmbrellaFlattensScale, place: .server, locale: SearchItem.locale)
    }

    @Test func everyCSVsPreambleIsTheKits() async throws {
        let host = try Host.open()
        let zone = "America/New_York"
        let timeZone = try #require(TimeZone(identifier: zone))
        let dated = { (statement: AnalyticsProvenance) in { @Sendable (date: Date) -> AnalyticsProvenance in
            var copy = statement
            copy.exportDate = date
            return copy
        } }
        // The served index holds the three fixture volumes, which the library's statements count, set against the
        // volumes the server's catalogue offers (L118).
        let indexed = AnalyticsProvenance.IndexedVolumes(indexedVolumeIds: Set(ParityFixtures.volumes), catalog: host.catalog, place: .server)
        #expect(indexed.count == 3 && indexed.coverage == nil)
        let data = host.collections(nil)
        let band = ArchivalEraBand.all[1]
        let ranking = data.ranking(band: band, lens: .namedCollections, weight: .documents, hidingUmbrella: true)
        let classes = data.ranking(band: ArchivalEraBand.all[0], lens: .centralFileClasses, weight: .volumes, hidingUmbrella: true, limit: .max)
        // Two scopes of volumes, one named and one not: the statement names the first, and the second by the chip's
        // words, never as the whole series.
        let sixties = ArchivalEraBand.all[2]
        let mineData = host.collections(["frus1961-63v06", "frus1969-76ve09p1"])
        let mineWeight = Self.weight(.documents, lens: .namedCollections, data: mineData)
        let mine = mineData.ranking(band: sixties, lens: .namedCollections, weight: mineWeight, hidingUmbrella: true)
        let selectedData = host.collections(["frus1961-63v06"])
        let selectedWeight = Self.weight(.documents, lens: .namedCollections, data: selectedData)
        let selected = selectedData.ranking(band: sixties, lens: .namedCollections, weight: selectedWeight, hidingUmbrella: true)
        #expect(!mine.rows.isEmpty && !selected.rows.isEmpty, "the scopes' rankings have rows to export")
        let seed = try #require(ArchivalNetworkView.seedFocus(host.authority.collections))
        let graph = ArchivalNetworkBuilder.graph(focus: seed, in: host.authority.collections, usage: host.usage, measure: .sharedVolumes,
                                                 minimumRelativeStrength: 0.25, expansion: .collapsed)
        let flows = ArchivalFlowsData.corpusWide(index: host.flows, authority: host.authority)
        let focus = try #require(ArchivalFlowsData.focusCandidates(index: host.flows, authority: host.authority).first?.record)
        let focused = ArchivalFlowsData.focused(on: focus, direction: .outgoing, index: host.flows, authority: host.authority)
        let built = try await FixtureIndex.value()
        let resources = try IndexingResources.loading(fromDirectory: ServedFixture.resources)
        let pipeline = try IndexingPipeline(readingIndexAt: built.copy, fts5Store: try FTS5Store(readingDatabaseAt: built.copy),
                                            resources: resources, volumesDirectory: Repository.layout.tei)
        let profile = ArchivalLibraryProfile.make(groups: try await pipeline.archivalLibraryGroups(),
                                                  collectionGroups: try await pipeline.archivalLibraryCollectionGroups(),
                                                  coverage: ArchivalVolumeCoverage.map(from: host.catalogue, limitedTo: nil), authority: host.authority)
        let library = { (title: String, axis: String) in
            dated(ArchivalAnalyticsExport.library(title: title, axisLabel: axis, profile: profile, indexedVolumes: indexed,
                                                  locale: SearchItem.locale))
        }
        let production = { (scope: Set<String>?) in SeriesProductionData(entries: host.entries(scope)) }
        let geography = SeriesGeographyData(entries: host.entries(nil), placeRegions: host.placeRegions)
        let provenance = SourceProvenanceData(index: host.sourceProvenance)
        let administrations = AdministrationProfilesData(index: host.administrations, includeEditorialNotes: true, scopeVolumeIds: nil)
        // The administrations whose terms the dashboard's years overlap, an open term running to the production ceiling.
        let visible = administrations.profiles.filter { profile in
            guard let termStart = Int(profile.start.prefix(4)) else { return true }
            return termStart <= 2026 && (profile.end.flatMap { Int($0.prefix(4)) } ?? 2026) >= 1861
        }
        let exports: [Export] = [
            Export(path: "analytics/archives", query: "chart=ranking&band=1",
                   statement: dated(Self.rankingStatement(ranking, band: band, weight: .documents, scopeLabel: nil)),
                   table: Self.rankingTable(ranking, weight: .documents), figure: true),
            Export(path: "analytics/archives",
                   query: "chart=ranking&band=2&volumes=frus1961-63v06&volumes=frus1969-76ve09p1&scopeLabel=Mine",
                   statement: dated(Self.rankingStatement(mine, band: sixties, weight: mineWeight, scopeLabel: "Mine")),
                   table: Self.rankingTable(mine, weight: mineWeight), figure: true),
            Export(path: "analytics/archives", query: "chart=ranking&band=2&volumes=frus1961-63v06",
                   statement: dated(Self.rankingStatement(selected, band: sixties, weight: selectedWeight,
                                                          scopeLabel: "Selected volumes")),
                   table: Self.rankingTable(selected, weight: selectedWeight), figure: true),
            Export(path: "analytics/archives", query: "chart=units&band=0&lens=centralFileClasses&weight=volumes",
                   statement: dated(ArchivalAnalyticsExport.ranking(
                       band: ArchivalEraBand.all[0], lens: .centralFileClasses, weight: .volumes, hiddenUmbrella: classes.hiddenUmbrellaValue,
                       unitsReached: classes.unitsReached, bandVolumeCount: classes.bandVolumeCount,
                       noteCount: classes.bandNoteCount, shownValue: classes.shownValue, rowCapApplied: false, scopeLabel: nil,
                       glossesWritten: classes.rows.contains { $0.gloss != nil }, counted: classes.seriesCount,
                       umbrellaFlattensScale: classes.hiddenUmbrellaFlattensScale, place: .server, locale: SearchItem.locale)),
                   // Each class with its gloss as the export reads it, "and N others" where it has more than one.
                   table: Self.table(["Archival unit", "Custodian", ArchivalWeight.volumes.title], classes.rows.map { row in
                       [[row.label, row.gloss.map { ArchivalCounts.exportReading(gloss: $0, alternates: row.glossAlternates.count) }]
                           .compactMap { $0 }.joined(separator: " — "), row.category.displayName, "\(row.value)"]
                   }), figure: false),
            Export(path: "analytics/archives", query: "chart=network",
                   statement: dated(ArchivalAnalyticsExport.network(graph, counted: host.seriesCount, place: .server, locale: SearchItem.locale)),
                   table: Self.table(["Archival unit", "Kind", "Custodian", "Shared volumes", "Shared documents", "Share of strongest link"],
                                     graph.nodes.map(ArchivalNetworkBuilder.exportCells(for:))), figure: false),
            Export(path: "analytics/archives", query: "chart=flows",
                   statement: dated(ArchivalAnalyticsExport.flows(
                       title: "The pairs with the most references", axisLabel: "Pair of collections",
                       data: flows, place: .server, locale: SearchItem.locale)),
                   table: Self.table(["From", "To", "References"], flows.topPairs.map { [$0.source.label, $0.target.label, "\($0.source.count)"] }),
                   figure: false),
            Export(path: "analytics/archives", query: "chart=flows&layer=betweenPrinted&direction=outgoing&focus=\(Self.encode(focus.id))",
                   statement: dated(ArchivalAnalyticsExport.flows(
                       title: "\(focus.name) — Outgoing", axisLabel: "Collection",
                       data: focused, place: .server, locale: SearchItem.locale)),
                   // Every endpoint, the ten the diagram draws and those it folds into its remainder.
                   table: Self.table(["Archival unit", "Custodian", "References"],
                                     focused.allEndpoints.map { [$0.label, $0.category.displayName, "\($0.count)"] }),
                   figure: false),
            Export(path: "analytics/archives", query: "chart=composition",
                   statement: library("Where your documents come from", "Kind of source"),
                   table: Self.table(["Provenance", "Documents", "Share"], profile.composition.map {
                       [$0.category.displayName, "\($0.documentCount)",
                        ArchivalLibraryView.percentString($0.documentCount, of: profile.noteCount, locale: ChartInspectorData.csvLocale)]
                   }), figure: false),
            Export(path: "analytics/archives", query: "chart=bands",
                   statement: library("Citation forms across your volumes", "Era and kind of source"),
                   table: Self.table(["Era", "Provenance", "Documents"], profile.bands.flatMap { band in
                       band.categories.map { [band.band.title, $0.category.displayName, "\($0.documentCount)"] }
                   }), figure: false),
            Export(path: "analytics/archives", query: "chart=collections",
                   statement: library("Your most-cited collections", "Collection"),
                   table: Self.table(["Archival unit", "Custodian", "Documents"], profile.collections.map {
                       [$0.record.name, $0.record.repository ?? ArchivalRepositoryCategory.from($0.record).displayName, "\($0.documentCount)"]
                   }), figure: false),
            Export(path: "about", query: "dashboard=production&chart=lag&from=1945&to=2026&subseries=1969-76",
                   statement: dated(SeriesAnalyticsExport.production(
                       figureTitle: "Publication lag over time", axisLabel: "By print year, lag in years",
                       scopeLabel: "1969-76", yearRange: 1945...2026,
                       catalog: host.catalog, figure: .lag, place: .server, locale: SearchItem.locale, timeZone: timeZone)),
                   table: ChartInspectorAdapters.lagTable(production(Set(host.catalogue.filter { $0.subseries == "1969-76" }.map(\.volumeId)))
                       .lagPoints(in: effectiveDomain(userStart: 1945, userEnd: 2026, kind: .production))), figure: true),
            Export(path: "about", query: "dashboard=production&chart=cumulative",
                   statement: dated(SeriesAnalyticsExport.production(
                       figureTitle: "Cumulative volumes published", axisLabel: "By print year, running total",
                       scopeLabel: nil, yearRange: 1861...2026,
                       catalog: host.catalog, figure: .cumulative, place: .server, locale: SearchItem.locale, timeZone: timeZone)),
                   table: ChartInspectorAdapters.cumulativeTable(production(nil)
                       .cumulativeByPrintYear(in: effectiveDomain(userStart: 1861, userEnd: 2026, kind: .production))), figure: true),
            Export(path: "about", query: "dashboard=production&chart=perYear&volumes=frus1961-63v06&volumes=frus1894Nicaragua",
                   statement: dated(SeriesAnalyticsExport.production(
                       figureTitle: "Volumes published per year", axisLabel: "By print year",
                       scopeLabel: "Selected volumes", yearRange: 1861...2026,
                       catalog: host.catalog, figure: .perYear, place: .server, locale: SearchItem.locale, timeZone: timeZone)),
                   table: ChartInspectorAdapters.perYearTable(production(["frus1961-63v06", "frus1894Nicaragua"])
                       .volumesPerPrintYearByEra(in: effectiveDomain(userStart: 1861, userEnd: 2026, kind: .production))), figure: true),
            Export(path: "about", query: "dashboard=geography&chart=trend&from=1900&to=1960",
                   statement: dated(SeriesAnalyticsExport.geography(
                       figureTitle: "Regional emphasis over time", axisLabel: "By coverage decade, share of volumes",
                       scopeLabel: nil, yearRange: 1900...1960,
                       catalog: host.catalog, figure: .regionTrend, place: .server, lastDecade: geography.lastDecade(in: 1900...1960),
                       decadesAreCut: true, locale: SearchItem.locale, timeZone: timeZone)),
                   table: ChartInspectorAdapters.regionTrendTable(
                       geography.regionShareByDecade(in: effectiveDomain(userStart: 1900, userEnd: 1960, kind: .coverage))), figure: true),
            // The whole span, whose last decade has one volume, which the dating line says.
            Export(path: "about", query: "dashboard=geography&chart=trend",
                   statement: dated(SeriesAnalyticsExport.geography(
                       figureTitle: "Regional emphasis over time", axisLabel: "By coverage decade, share of volumes",
                       scopeLabel: nil, yearRange: 1861...1993,
                       catalog: host.catalog, figure: .regionTrend, place: .server, lastDecade: geography.lastDecade(in: 1861...1993),
                       decadesAreCut: false, locale: SearchItem.locale, timeZone: timeZone)),
                   table: ChartInspectorAdapters.regionTrendTable(geography.regionShareByDecade(in: 1861...1993)), figure: true),
            Export(path: "about", query: "dashboard=geography&chart=countries",
                   statement: dated(SeriesAnalyticsExport.geography(
                       figureTitle: "Most-covered countries", axisLabel: "By country, volumes tagged",
                       scopeLabel: nil, yearRange: nil,
                       catalog: host.catalog, figure: .topCountries, place: .server, locale: SearchItem.locale, timeZone: timeZone)),
                   table: ChartInspectorAdapters.topCountriesTable(geography.topCountries, displayName: host.tagName), figure: true),
            Export(path: "about", query: "dashboard=sourcing&chart=mix&from=1900&to=1990&hidden=lotFile",
                   statement: dated(SeriesAnalyticsExport.provenance(
                       figureTitle: "Archival provenance over time", axisLabel: "By coverage decade, share of source notes",
                       scopeLabel: nil, yearRange: 1900...1990,
                       counted: provenance.seriesCount, noteCount: provenance.totalSourceNotes,
                       hiddenCategories: [SourceProvenanceCategory.lotFile.displayName], figure: .provenanceTrend, place: .server,
                       lastDecade: provenance.lastDecade(in: 1900...1990), decadesAreCut: true, locale: SearchItem.locale)),
                   table: ChartInspectorAdapters.provenanceMixTable(
                       provenance.shareByDecade(in: effectiveDomain(userStart: 1900, userEnd: 1990, kind: .coverage), excluding: [.lotFile])),
                   figure: true),
            Export(path: "about", query: "dashboard=sourcing&chart=composition",
                   statement: dated(SeriesAnalyticsExport.provenance(
                       figureTitle: "Overall provenance composition", axisLabel: "By provenance, across the whole span",
                       scopeLabel: nil, yearRange: nil,
                       counted: provenance.seriesCount, noteCount: provenance.totalSourceNotes,
                       hiddenCategories: [], figure: .composition, place: .server, locale: SearchItem.locale)),
                   table: ChartInspectorAdapters.compositionTable(provenance.overallComposition(excluding: [])), figure: true),
            Export(path: "about", query: "dashboard=sourcing&chart=density&from=1933&to=1945",
                   statement: dated(SeriesAnalyticsExport.provenance(
                       figureTitle: "The documentary base by decade", axisLabel: "By coverage decade, source notes",
                       scopeLabel: nil, yearRange: 1933...1945,
                       counted: provenance.seriesCount, noteCount: provenance.totalSourceNotes,
                       hiddenCategories: [], figure: .density, place: .server, decadesAreCut: true, locale: SearchItem.locale)),
                   table: ChartInspectorAdapters.densityTable(provenance.notesByDecade(in: 1933...1945)), figure: true),
            // Three categories hidden, which the caveat lists with the serial comma of the US English the server writes
            // in, on Linux too, by the kit's `locale:` (FRUS-Explorer#1973).
            Export(path: "about", query: "dashboard=sourcing&chart=composition&hidden=lotFile&hidden=presidentialLibrary&hidden=intelligence",
                   statement: dated(SeriesAnalyticsExport.provenance(
                       figureTitle: "Overall provenance composition", axisLabel: "By provenance, across the whole span",
                       scopeLabel: nil, yearRange: nil,
                       counted: provenance.seriesCount, noteCount: provenance.totalSourceNotes,
                       hiddenCategories: [SourceProvenanceCategory.lotFile, .presidentialLibrary, .intelligence].map(\.displayName),
                       figure: .composition, place: .server, locale: SearchItem.locale)),
                   table: ChartInspectorAdapters.compositionTable(
                       provenance.overallComposition(excluding: [.lotFile, .presidentialLibrary, .intelligence])), figure: true),
            Export(path: "about", query: "dashboard=administrations&chart=documents&editorialNotes=true",
                   statement: dated(SeriesAnalyticsExport.administration(
                       figureTitle: "Documents per administration", axisLabel: "By administration, documents",
                       scopeLabel: nil, yearRange: 1861...2026, counted: administrations.seriesCount,
                       includesEditorialNotes: true, figure: .adminDocuments, place: .server, locale: SearchItem.locale)),
                   table: ChartInspectorAdapters.administrationDocumentsTable(visible), figure: true),
            Export(path: "about", query: "dashboard=administrations&chart=perYear&editorialNotes=true",
                   statement: dated(SeriesAnalyticsExport.administration(
                       figureTitle: "Volumes per Year in Office", axisLabel: "By administration, volumes per year in office",
                       scopeLabel: nil, yearRange: 1861...2026, counted: administrations.seriesCount,
                       includesEditorialNotes: true, figure: .adminPerYear, place: .server, locale: SearchItem.locale)),
                   table: ChartInspectorAdapters.administrationVolumesPerYearTable(visible.filter { $0.termYears > 0 }), figure: true),
        ]
        let read = try await ServedFixture.run { client, _ in
            var read: [(csv: String, moments: ClosedRange<Date>, disposition: String?,
                        plate: (lines: [AnalyticsPlate.Line], moments: ClosedRange<Date>)?)] = []
            for export in exports {
                let before = Date()
                let response = try await client.execute(uri: "/api/v1/\(export.path)/export?\(export.query)&timeZone=\(zone)", method: .get)
                let after = Date()
                guard response.status == .ok else { throw APIParityError("\(export.query): \(response.status.code) \(String(buffer: response.body))") }
                #expect(response.headers[.contentType] == "text/csv; charset=utf-8", "\(export.query)")
                let figureBefore = Date()
                let plated = try await client.execute(uri: "/api/v1/\(export.path)/plate?\(export.query)&timeZone=\(zone)", method: .get)
                let figureAfter = Date()
                var plate: (lines: [AnalyticsPlate.Line], moments: ClosedRange<Date>)?
                if export.figure {
                    plate = (try ServedFixture.decode(AnalyticsPlate.self, plated).lines, figureBefore...figureAfter)
                } else {
                    #expect(plated.status == .notFound, "\(export.query) has no figure")
                }
                read.append((String(buffer: response.body), before...after, response.headers[.contentDisposition], plate))
            }
            return read
        }
        let english = AnalyticsProvenance.Host(appVersion: "for Teams \(FRUSLightVersion.string)", place: .server, locale: Locale(identifier: "en_US"),
                                               calendar: Calendar(identifier: .gregorian), timeZone: timeZone)
        for (export, (csv, moments, disposition, plate)) in zip(exports, read) {
            if let plate {
                let expected = [plate.moments.lowerBound, plate.moments.upperBound].map { export.statement($0).plateLines(for: english).map(\.text) }
                #expect(expected.contains(plate.lines.map(\.text)), "\(export.query): \(plate.lines.map(\.text))")
            }
            let lines = csv.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            let written = Array(lines.prefix { $0.hasPrefix("#") })
            let expected = [moments.lowerBound, moments.upperBound].map { export.statement($0).csvPreambleLines(for: english) }
            #expect(expected.contains(written), "\(export.query): \(written)")
            // The table after it, the kit's rows under the app's columns, as `provenancedCSV` writes them.
            #expect(!export.table.rows.isEmpty, "\(export.query) exports a table with rows")
            #expect(Array(lines.dropFirst(written.count)).joined(separator: "\n") == export.table.csv + "\n", "\(export.query)")
            #expect(disposition?.hasPrefix("attachment; filename=\"FRUS-Analytics-") == true, "\(export.query): \(disposition ?? "")")
        }
    }
}
