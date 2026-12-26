// Person and Cross-Reference Analytics (PLAN's S24g), over the kit's fixture index imported as an export. Every
// series the API gives is held to the kit's own over the same index, computed here by a host's own
// `PersonMentionStore` and `CrossReferenceStore`, opened as a host opens them, apart from the server: the ranking
// (`topPeopleByMentions(inYearRange:)`), the trajectories, their lines and the relationship (`PersonAnalyticsMath`,
// `PersonRelationshipMath` over the store's trajectories, totals, tagged years and timeline), the years they are drawn
// over and what is said under them (`WholeDecades`, `PersonTagging`), the co-mention network (`PersonCoMentionNetwork`),
// the most-referenced documents, the degree distributions (`CrossReferenceStats`), the heat matrix's volumes and cells,
// the PageRank landmarks (`PageRank`), and the references left out, those that name no one document and the broken ones,
// with each table the kit's `AnalyticsChartTables` builds; and each CSV's method block, line for line, is the kit's
// `AnalyticsProvenance.csvPreambleLines(for:)` for the statement the app's views write.

import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import FTS5Store
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSCoreKit
@testable import FRUSLightAPI

@Suite struct PersonAndCrossReferenceParityTests {
    /// What a host has at this pin, apart from the server: the fixture index's copy opened read-only and immutable by
    /// the person and cross-reference stores, with a host's own copies of the bundled files, and the catalogue.
    struct Host: @unchecked Sendable {
        let persons: PersonMentionStore
        let crossReferences: CrossReferenceStore
        let catalogue: [VolumeManifestEntry]

        static func open() async throws -> Host {
            let built = try await FixtureIndex.value()
            let resources = ServedFixture.resources
            let catalogue = try FixedVolumeCatalogue(contentsOf: resources.appendingPathComponent("manifest.json")).citableEntries
            let crossReferences = try CrossReferenceStore(
                readingDatabaseAt: built.copy, volumes: catalogue,
                resolvedEdgeIndex: try ResolvedEdgeIndex(contentsOf: resources.appendingPathComponent("resolved-edge-index.json")),
                citedPageMap: try JSONDecoder().decode(CitedPageMap.self,
                                                       from: Data(contentsOf: resources.appendingPathComponent("cited-page-map.json"))))
            return Host(persons: try PersonMentionStore(readingDatabaseAt: built.copy), crossReferences: crossReferences,
                        catalogue: catalogue)
        }

        func entry(_ volumeId: String) -> VolumeManifestEntry? { catalogue.first { $0.volumeId == volumeId } }

        /// A volume's title as a screen shows it, the one its citation names (`VolumeManifestEntry.displayTitle`).
        func title(_ volumeId: String) -> String { entry(volumeId)?.displayTitle ?? volumeId }

        var corpusMaxYear: Int { CorpusAnalyticsRoutes.corpusMaxYear(catalogue) }
    }

    static let english = Locale(identifier: "en_US")

    static func number(_ value: Double) -> String { String(format: "%.12f", value) }

    /// The first line two lists differ at, for a failure's message.
    static func difference(_ api: [String], _ kit: [String]) -> String {
        for (index, pair) in zip(api, kit).enumerated() where pair.0 != pair.1 {
            return "line \(index): api \(pair.0) | kit \(pair.1)"
        }
        return "api \(api.count) lines, kit \(kit.count)"
    }

    static func lines(_ table: ChartInspectorData) -> [String] {
        ["table \(table.title)", "columns \(table.columns.joined(separator: " | "))"] + table.rows.map { "row \($0.cells.joined(separator: " | "))" }
    }

    static func lines(_ table: CorpusAnalyticsAnswer.Table) -> [String] {
        ["table \(table.title)", "columns \(table.columns.joined(separator: " | "))"] + table.rows.map { "row \($0.joined(separator: " | "))" }
    }

    // MARK: - Person Analytics

    /// One request: the years, the scope's volumes, the people compared, and the decade switch and values.
    struct PersonAsk: CustomStringConvertible, Sendable {
        var start = 1861
        var end: Int
        var volumes: [String]?
        var people: [(id: Int, name: String)] = []
        var decade = false
        var share = false

        var query: String {
            var parts = ["from=\(start)", "to=\(end)", "decade=\(decade)", "values=\(share ? "percentOfDocuments" : "raw")"]
            for person in people { parts.append("people=\(person.id)") }
            for volume in volumes ?? [] { parts.append("volumes=\(volume)") }
            return parts.joined(separator: "&")
        }

        var description: String { query }
    }

    /// What the kit gives for an ask, in the order the app's view loads it, put in the API's shape here apart from the
    /// server's mirror: the lines an answer must equal.
    static func kit(_ host: Host, _ ask: PersonAsk) async throws -> [String] {
        let range = min(ask.start, ask.end)...max(ask.start, ask.end)
        let store = host.persons
        // The years both charts over time are drawn over, and what is said under them.
        let axis = ask.decade ? WholeDecades.axis(for: range) : range
        let isCustom = ask.start != 1861 || ask.end != host.corpusMaxYear
        let wholeDecades = ask.decade && isCustom && WholeDecades.areCut(by: range)
            ? ["note By decade, this chart counts whole decades, so it includes years outside \(WholeDecades.text(range))."] : []
        let sparseTagging = PersonTagging.isSparse(in: range)
            ? ["note The editors tagged people in few volumes for the years before 1952, so people from those years are missing or undercounted."] : []
        var lines = ["axis \(axis.lowerBound)–\(axis.upperBound)"]
        let ranking = try await store.topPeopleByMentions(inYearRange: range, limit: 15, volumeIds: ask.volumes)
        let labels = disambiguatedRankingLabels(ranking.map { (id: String($0.rollupId), name: $0.canonicalName, shortSuffix: String($0.rollupId)) })
        lines += ranking.map {
            "rank \($0.rollupId) \($0.canonicalName) \(labels[String($0.rollupId)] ?? "?") \($0.mentionCount) \(CountCopy.documents($0.mentionCount, locale: english))"
        }
        if !ranking.isEmpty { lines += sparseTagging }
        lines += Self.lines(AnalyticsChartTables.personRankingTable(
            title: "Most-Mentioned People",
            rows: ranking.map { (rollupId: $0.rollupId, name: $0.canonicalName, axisLabel: labels[String($0.rollupId)] ?? $0.canonicalName,
                                 documents: $0.mentionCount) }))
        let period = ask.decade ? "Decade" : "Year"
        if !ask.people.isEmpty {
            let ids = ask.people.map(\.id)
            let documents = try await store.mentioningDocumentTrajectories(rollupIds: ids, volumeIds: ask.volumes)
            let totals = try await store.datedDocumentTotalsByYear(volumeIds: ask.volumes)
            let taggedYears = try await store.datedYearsInTaggedVolumes(volumeIds: ask.volumes)
            let names = Dictionary(uniqueKeysWithValues: ask.people.map { ($0.id, $0.name) })
            let points = PersonAnalyticsMath.points(documents: documents, datedTotals: totals, names: names, range: range,
                                                    byDecade: ask.decade, isShare: ask.share)
            lines += points.map { "point \($0.rollupId) \($0.name) \($0.year) \(number($0.value))" }
            // Everyone's line, in the order the people were added, with its zeros and its breaks.
            let byPerson = Dictionary(grouping: points, by: \.rollupId)
            for person in ask.people {
                lines += PersonAnalyticsMath.line(through: byPerson[person.id] ?? [], taggedYears: taggedYears, range: range, byDecade: ask.decade)
                    .map { "line \(person.id) \(person.name) \($0.period) \(number($0.value)) \(person.id)/\($0.run)" }
            }
            if !points.isEmpty { lines += wholeDecades + sparseTagging }
            // The export's series, each person's plotted periods with the counts behind them, as the view's
            // `trajectoryExportSeries()` builds them, in the order the people were added.
            let series = ask.people.map { person in
                (rollupId: person.id, name: person.name,
                 points: (byPerson[person.id] ?? []).sorted { $0.year < $1.year }.map { point in
                     let years = PersonAnalyticsMath.sourceYears(forPeriod: point.year, byDecade: ask.decade)
                     let dated = years.compactMap { totals[$0] }
                     return (period: point.year, documents: years.reduce(0) { $0 + (documents[person.id]?[$1] ?? 0) },
                             datedTotal: dated.isEmpty ? nil : dated.reduce(0, +), plotted: point.value)
                 })
            }
            lines += Self.lines(AnalyticsChartTables.personTrajectoryTable(
                title: "Mention Trajectories", periodColumn: period, series: series, isNormalized: ask.share, locale: english))
        }
        if ask.people.count == 2 {
            let timeline = try await store.coMentionTimeline(rollupA: ask.people[0].id, rollupB: ask.people[1].id, volumeIds: ask.volumes)
            let points = PersonRelationshipMath.points(timeline: timeline, range: range, byDecade: ask.decade)
            lines += points.map { "together \($0.year) \($0.coMentions)" }
            if !points.isEmpty { lines += wholeDecades }
            lines += Self.lines(AnalyticsChartTables.personRelationshipTable(
                title: "Relationship Dynamics", periodColumn: period, personA: ask.people[0].name, personB: ask.people[1].name,
                points: points.map { (period: $0.year, coMentions: $0.coMentions) }))
        }
        return lines
    }

    /// The same lines, of the API's answer.
    static func api(_ answer: PersonAnalyticsAnswer) -> [String] {
        var lines = ["axis \(answer.chartYears.start)–\(answer.chartYears.end)"]
        lines += answer.ranking.rows.map { "rank \($0.rollupId) \($0.name) \($0.axisLabel) \($0.documents) \($0.documentsLabel)" }
        lines += answer.ranking.notes.map { "note \($0)" }
        lines += Self.lines(answer.ranking.table)
        if !answer.comparison.people.isEmpty {
            lines += answer.comparison.points.map { "point \($0.rollupId) \($0.name) \($0.period) \(number($0.value))" }
            lines += answer.comparison.lines.map { "line \($0.rollupId) \($0.name) \($0.period) \(number($0.value)) \($0.stretch)" }
            lines += answer.comparison.notes.map { "note \($0)" }
            lines += Self.lines(answer.comparison.table)
        }
        if let relationship = answer.relationship {
            lines += relationship.points.map { "together \($0.period) \($0.coMentions)" }
            lines += relationship.notes.map { "note \($0)" }
            lines += Self.lines(relationship.table)
        }
        return lines
    }

    /// The asks: each range and scope with no one compared, one, two and five people of the host's own ranking, by
    /// year and by decade, raw and as shares; and, by decade, years that reach back before 1952 and cut the decades of both
    /// volumes that tag people.
    static func personAsks(_ host: Host) async throws -> [PersonAsk] {
        let maxYear = host.corpusMaxYear
        let top = try await host.persons.topPeopleByMentions(inYearRange: 1861...maxYear, limit: 15, volumeIds: nil)
        let people = top.map { (id: $0.rollupId, name: $0.canonicalName) }
        let comparisons: [[(id: Int, name: String)]] = [[], Array(people.prefix(1)), Array(people.prefix(2)), Array(people.prefix(5)),
                                                        // The last ranked two, whose mentions may fall outside a narrowed range.
                                                        Array(people.suffix(2))]
        var asks: [PersonAsk] = []
        for (start, end) in [(1861, maxYear), (1960, 1963), (1890, 1899)] {
            for volumes in [nil, ["frus1961-63v06"], ["frus1961-63v06", "frus1894Nicaragua"]] as [[String]?] {
                for compared in comparisons {
                    for (decade, share) in compared.isEmpty ? [(false, false)] : [(false, false), (false, true), (true, false), (true, true)] {
                        asks.append(PersonAsk(start: start, end: end, volumes: volumes, people: compared, decade: decade, share: share))
                    }
                }
            }
        }
        for compared in comparisons where !compared.isEmpty {
            for share in [false, true] { asks.append(PersonAsk(start: 1945, end: 1975, people: compared, decade: true, share: share)) }
        }
        return asks
    }

    /// Every Trends answer the API gives for the fixtures is the kit's series, with its lines, the years it is drawn over and
    /// what is said under it.
    @Test func everyPersonSeriesIsTheKits() async throws {
        let host = try await Host.open()
        let asks = try await Self.personAsks(host)
        let read = try await ServedFixture.run { client, _ in
            var read: [PersonAnalyticsAnswer] = []
            for ask in asks {
                let response = try await client.execute(uri: "/api/v1/analytics/people?\(ask.query)", method: .get)
                guard response.status == .ok else { throw APIParityError("\(ask): \(response.status.code) \(String(buffer: response.body))") }
                read.append(try ServedFixture.decode(PersonAnalyticsAnswer.self, response))
            }
            return read
        }
        var tally = (ranked: 0, points: 0, shares: 0, decades: 0, relationships: 0, together: 0, empty: 0)
        var drawn = (zeros: 0, breaks: 0, wholeDecades: 0, sparseTagging: 0)
        for (ask, answer) in zip(asks, read) {
            let api = Self.api(answer)
            let kit = try await Self.kit(host, ask)
            #expect(api == kit, "\(ask): \(Self.difference(api, kit))")
            #expect(answer.comparison.people.map(\.rollupId) == ask.people.map(\.id), "\(ask)")
            #expect(answer.comparison.atCap == (ask.people.count >= 5), "\(ask)")
            #expect(answer.scope.volumeIds == ask.volumes.map { Array(Set($0)).sorted() }, "\(ask)")
            if !answer.ranking.rows.isEmpty { tally.ranked += 1 }
            if !answer.comparison.points.isEmpty {
                tally.points += 1
                if ask.share { tally.shares += 1 }
                if ask.decade { tally.decades += 1 }
            }
            if !ask.people.isEmpty, answer.comparison.points.isEmpty { tally.empty += 1 }
            if answer.comparison.lines.contains(where: { $0.value == 0 }) { drawn.zeros += 1 }
            if Dictionary(grouping: answer.comparison.lines, by: \.rollupId).values.contains(where: { Set($0.map(\.stretch)).count > 1 }) {
                drawn.breaks += 1
            }
            if answer.comparison.notes.contains(where: { $0.hasPrefix("By decade") }) { drawn.wholeDecades += 1 }
            if answer.comparison.notes.contains(where: { $0.hasPrefix("The editors tagged people in few volumes") }) { drawn.sparseTagging += 1 }
            if let relationship = answer.relationship {
                tally.relationships += 1
                if !relationship.points.isEmpty { tally.together += 1 }
            }
            #expect((answer.relationship != nil) == (ask.people.count == 2), "\(ask)")
        }
        // The comparison reached every kind of answer the fixtures give.
        #expect(tally.ranked > 20 && tally.points > 20 && tally.shares > 0 && tally.decades > 0 && tally.relationships > 0
                && tally.together > 0 && tally.empty > 0, "\(tally)")
        // And every kind of line: down to zero in a year whose documents name someone else, broken over the years between the
        // two volumes that tag people, by whole decades that hold years outside those asked, and before 1952.
        #expect(drawn.zeros > 0 && drawn.breaks > 0 && drawn.wholeDecades > 0 && drawn.sparseTagging > 0, "\(drawn)")
    }

    /// Every network the API gives is the kit's choice of nodes and edges around the person asked for, the focus first.
    @Test func everyNetworkIsTheKits() async throws {
        let host = try await Host.open()
        var asks: [(person: PersonMentionRanking, volumes: [String]?)] = []
        for volumes in [nil, ["frus1961-63v06"]] as [[String]?] {
            let top = try await host.persons.topPeopleByMentions(inYearRange: 1861...host.corpusMaxYear, limit: 15, volumeIds: volumes)
            for person in top.prefix(6) + top.suffix(2) { asks.append((person, volumes)) }
        }
        let asked = asks
        let read = try await ServedFixture.run { client, _ in
            var read: [PersonNetworkAnswer] = []
            for ask in asked {
                let scope = (ask.volumes ?? []).map { "&volumes=\($0)" }.joined()
                let response = try await client.execute(uri: "/api/v1/analytics/people/network?focus=\(ask.person.rollupId)\(scope)", method: .get)
                guard response.status == .ok else { throw APIParityError("\(ask.person.rollupId): \(response.status.code) \(String(buffer: response.body))") }
                read.append(try ServedFixture.decode(PersonNetworkAnswer.self, response))
            }
            return read
        }
        var graphs = 0
        for (ask, answer) in zip(asks, read) {
            let ego = try await PersonCoMentionNetwork.nodes(focusRollupId: ask.person.rollupId, focusName: ask.person.canonicalName,
                                                             store: host.persons, volumeIds: ask.volumes)
            let edges = try await PersonCoMentionNetwork.edges(among: ego.nodes, store: host.persons, volumeIds: ask.volumes)
            let partners = PersonCoMentionNetwork.partners(of: ego.nodes, focusRollupId: ask.person.rollupId)
            let kitNodes = [("\(ask.person.rollupId) \(ask.person.canonicalName) 0")] + partners.map { "\($0.rollupId) \($0.name) \($0.sharedWithFocus)" }
            #expect(answer.nodes.map { "\($0.rollupId) \($0.name) \($0.sharedWithFocus)" } == kitNodes, "\(ask.person.rollupId)")
            #expect(answer.nodes.map(\.label) == [ask.person.canonicalName] .map { GraphNodeLabels.shortLabel($0, limit: 16) }
                    + partners.map { GraphNodeLabels.shortLabel($0.name, limit: 16) })
            #expect(answer.edges.map { "\($0.a) \($0.b) \($0.sharedDocuments)" } == edges.map { "\($0.a) \($0.b) \($0.sharedDocuments)" })
            let capApplied = PersonCoMentionNetwork.capApplied(partnerCount: partners.count, totalPartnerCount: ego.totalPartnerCount)
            #expect(answer.capApplied == capApplied && answer.totalPartnerCount == ego.totalPartnerCount)
            if capApplied {
                #expect(answer.footer == PersonCoMentionNetwork.capDisclosure(partnerCount: partners.count))
            } else if partners.count > 1 {
                #expect(answer.footer == "These are all \(partners.count) people who share a document with the focus person. A thicker line means more documents that name both people.")
            }
            #expect(answer.state == (partners.isEmpty ? "empty" : "graph"))
            if !partners.isEmpty { graphs += 1 }
        }
        #expect(graphs > 4, "the fixtures draw \(graphs) networks")
    }

    // MARK: - Cross-Reference Analytics

    struct CrossReferenceAsk: CustomStringConvertible, Sendable {
        var start = 1861
        var end: Int
        var volumes: [String]?
        var outDegree = false

        var query: String {
            var parts = ["from=\(start)", "to=\(end)", "outDegree=\(outDegree)"]
            for volume in volumes ?? [] { parts.append("volumes=\(volume)") }
            return parts.joined(separator: "&")
        }

        var description: String { query }
    }

    /// A row's label as the app's `CrossReferenceTargetLabel` names it, written here apart from the server.
    static func label(_ host: Host, volumeId: String, documentId: String,
                      facts: [String: CrossReferenceStore.DocumentTitleFacts]) -> (String, Bool) {
        if let found = facts["\(volumeId)/\(documentId)"] { return (DocumentDisplayTitle.text(found, documentId: documentId), true) }
        guard let number = CitableDocumentNumber.fromDocumentId(documentId) else { return ("\(documentId) — \(host.title(volumeId))", false) }
        return ("Document \(number) — \(host.title(volumeId))", false)
    }

    /// The line under a row's title: its volume as a citation of it says, and its number.
    static func place(_ host: Host, volumeId: String, documentId: String,
                      facts: [String: CrossReferenceStore.DocumentTitleFacts]) -> String {
        let number = CitableDocumentNumber.rowLabel(printed: facts["\(volumeId)/\(documentId)"]?.documentNumber, documentId: documentId)
        return "\(ReaderCopy.volumeName(volumeId, entry: host.entry(volumeId))) · \(number)"
    }

    static func kit(_ host: Host, _ ask: CrossReferenceAsk) async throws -> [String] {
        let store = host.crossReferences
        let range: ClosedRange<Int>? = ask.start != 1861 || ask.end != host.corpusMaxYear ? ask.start...ask.end : nil
        var lines = ["excluded \(try await store.excludedBrokenCount(yearRange: range, volumeIds: ask.volumes))",
                     "unmatched \(try await store.referencesToNoDocumentCount(yearRange: range, volumeIds: ask.volumes))"]
        let top = try await store.topDocumentsByInDegree(limit: 15, yearRange: range, volumeIds: ask.volumes)
        let facts = try await store.documentTitleFacts(for: top.map { (volumeId: $0.volumeId, documentId: $0.documentId) })
        let rows = top.map { row -> (volumeId: String, documentId: String, label: String, inDegree: Int) in
            let (label, indexed) = Self.label(host, volumeId: row.volumeId, documentId: row.documentId, facts: facts)
            let place = Self.place(host, volumeId: row.volumeId, documentId: row.documentId, facts: facts)
            lines.append("ranked \(row.volumeId) \(row.documentId) \(label) \(place) \(indexed) \(row.inDegree)")
            return (row.volumeId, row.documentId, label, row.inDegree)
        }
        lines += Self.lines(AnalyticsChartTables.crossRefRankingTable(title: "Most-Referenced Documents", rows: rows))
        let inDistribution = CrossReferenceStats.degreeDistribution(try await store.resolvedInDegrees(yearRange: range, volumeIds: ask.volumes))
        let outDistribution = CrossReferenceStats.degreeDistribution(try await store.resolvedOutDegrees(yearRange: range, volumeIds: ask.volumes))
        lines += inDistribution.map { "in \($0.degree) \($0.label) \($0.documentCount)" }
        lines += outDistribution.map { "out \($0.degree) \($0.label) \($0.documentCount)" }
        let outByLabel = Dictionary(outDistribution.map { ($0.label, $0.documentCount) }, uniquingKeysWith: { first, _ in first })
        lines += Self.lines(AnalyticsChartTables.crossRefDistributionTable(
            title: "References per Document",
            rows: inDistribution.map { (bucket: $0.label, inDegreeDocuments: $0.documentCount,
                                        outDegreeDocuments: ask.outDegree ? outByLabel[$0.label] : nil) }))
        let edges = try await store.volumeLevelConnections(limitToVolumeIds: ask.volumes, yearRange: range)
        let volumes = CrossReferenceStats.topVolumesByTotalDegree(edges, limit: 15)
        let cells = edges.filter { volumes.contains($0.sourceVolumeId) && volumes.contains($0.targetVolumeId) }
        for volume in volumes {
            let entry = host.entry(volume)
            let parts = VolumeLabels.distilledVolumeLabelParts(volumeId: volume, subseries: entry?.subseries ?? "", title: entry?.displayTitle ?? "")
            lines.append("volume \(volume) \(parts.topic) | \(parts.tag)")
        }
        for source in volumes {
            lines.append("cells \(source) " + volumes.map { target in
                String(cells.first { $0.sourceVolumeId == source && $0.targetVolumeId == target }?.count ?? 0)
            }.joined(separator: " "))
        }
        lines.append("max \(cells.map(\.count).max() ?? 0)")
        lines += Self.lines(AnalyticsChartTables.crossRefMatrixTable(
            title: "Volume Citation Heat Matrix",
            rows: cells.map { (sourceId: $0.sourceVolumeId, sourceTitle: host.title($0.sourceVolumeId),
                               targetId: $0.targetVolumeId, targetTitle: host.title($0.targetVolumeId), count: $0.count) }))
        let scored = Array(PageRank.compute(edges: try await store.resolvedCitationEdges(yearRange: range, volumeIds: ask.volumes)).prefix(15))
        let landmarkFacts = try await store.documentTitleFacts(for: scored.map { (volumeId: $0.key.volumeId, documentId: $0.key.documentId) })
        let landmarks = scored.map { node -> (volumeId: String, documentId: String, label: String, score: Double) in
            let (label, indexed) = Self.label(host, volumeId: node.key.volumeId, documentId: node.key.documentId, facts: landmarkFacts)
            let place = Self.place(host, volumeId: node.key.volumeId, documentId: node.key.documentId, facts: landmarkFacts)
            let spoken = "influence score " + node.score.formatted(.number.precision(.significantDigits(2)).locale(english))
            lines.append("landmark \(node.key.volumeId) \(node.key.documentId) \(label) \(place) \(indexed) \(number(node.score)) \(spoken)")
            return (node.key.volumeId, node.key.documentId, label, node.score)
        }
        lines += Self.lines(AnalyticsChartTables.crossRefLandmarkTable(title: "Landmark Documents (Influence)", rows: landmarks, locale: english))
        return lines
    }

    static func api(_ answer: CrossReferenceAnalyticsAnswer) -> [String] {
        var lines = ["excluded \(answer.excludedBrokenCount)", "unmatched \(answer.unmatchedCount)"]
        lines += answer.ranking.rows.map {
            "ranked \($0.document.volumeId) \($0.document.documentId) \($0.document.label) \($0.document.place) \($0.document.isIndexed) \($0.inDegree)"
        }
        lines += Self.lines(answer.ranking.table)
        lines += answer.distribution.inDegree.map { "in \($0.degree) \($0.label) \($0.documentCount)" }
        lines += answer.distribution.outDegree.map { "out \($0.degree) \($0.label) \($0.documentCount)" }
        lines += Self.lines(answer.distribution.table)
        lines += answer.matrix.volumes.map { "volume \($0.id) \($0.topic) | \($0.tag)" }
        for (volume, row) in zip(answer.matrix.volumes, answer.matrix.rows) {
            lines.append("cells \(volume.id) " + row.map { String($0.count) }.joined(separator: " "))
        }
        lines.append("max \(answer.matrix.maxCount)")
        lines += Self.lines(answer.matrix.table)
        lines += answer.landmarks.rows.map {
            "landmark \($0.document.volumeId) \($0.document.documentId) \($0.document.label) \($0.document.place) \($0.document.isIndexed) \(number($0.score)) \($0.scoreLabel)"
        }
        lines += Self.lines(answer.landmarks.table)
        return lines
    }

    /// Every Cross-Reference Analytics answer the API gives for the fixtures is the kit's series, the references that name no
    /// one document and the broken ones counted as the kit counts them, and each said when there are any.
    @Test func everyCrossReferenceSeriesIsTheKits() async throws {
        let host = try await Host.open()
        var asks: [CrossReferenceAsk] = []
        for (start, end) in [(1861, host.corpusMaxYear), (1961, 1963), (1890, 1900), (1955, 1970)] {
            for volumes in [nil, ["frus1961-63v06"], ["frus1961-63v06", "frus1894Nicaragua"]] as [[String]?] {
                for outDegree in [false, true] {
                    asks.append(CrossReferenceAsk(start: start, end: end, volumes: volumes, outDegree: outDegree))
                }
            }
        }
        let asked = asks
        let read = try await ServedFixture.run { client, _ in
            var read: [CrossReferenceAnalyticsAnswer] = []
            for ask in asked {
                let response = try await client.execute(uri: "/api/v1/analytics/cross-references?\(ask.query)", method: .get)
                guard response.status == .ok else { throw APIParityError("\(ask): \(response.status.code) \(String(buffer: response.body))") }
                read.append(try ServedFixture.decode(CrossReferenceAnalyticsAnswer.self, response))
            }
            return read
        }
        var tally = (ranked: 0, notIndexed: 0, excluded: 0, unmatched: 0, allMatched: 0, matrices: 0, landmarks: 0, out: 0)
        for (ask, answer) in zip(asks, read) {
            let api = Self.api(answer)
            let kit = try await Self.kit(host, ask)
            #expect(api == kit, "\(ask): \(Self.difference(api, kit))")
            // The broken references excluded are said when there are any, in the kit's count phrase.
            #expect((answer.excludedBrokenCaption != nil) == (answer.excludedBrokenCount > 0), "\(ask)")
            if let caption = answer.excludedBrokenCaption {
                let count = answer.excludedBrokenCount.formatted(.number.locale(Self.english))
                #expect(caption.hasPrefix("The app also leaves out \(count) reference"), "\(caption)")
                tally.excluded += 1
            }
            // So are those that name no one document, between what the documents' charts count and what the matrix does.
            let unmatched = answer.unmatchedCount.formatted(.number.locale(Self.english))
            #expect(answer.resolvedCaption.contains("in the same volume or a different one. They leave out \(unmatched) that point")
                    == (answer.unmatchedCount > 0), "\(ask): \(answer.resolvedCaption)")
            #expect(answer.resolvedCaption.contains("They leave out") == (answer.unmatchedCount > 0), "\(ask): \(answer.resolvedCaption)")
            if answer.unmatchedCount > 0 { tally.unmatched += 1 } else { tally.allMatched += 1 }
            if !answer.ranking.rows.isEmpty { tally.ranked += 1 }
            if answer.ranking.rows.contains(where: { !$0.document.isIndexed }) || answer.landmarks.rows.contains(where: { !$0.document.isIndexed }) {
                tally.notIndexed += 1
            }
            if answer.matrix.volumes.count >= 2 { tally.matrices += 1 }
            if !answer.landmarks.rows.isEmpty { tally.landmarks += 1 }
            if answer.distribution.table.columns.count == 3 { tally.out += 1 }
            #expect((answer.distribution.table.columns.count == 3) == (ask.outDegree && !answer.distribution.inDegree.isEmpty), "\(ask)")
        }
        // Whether the fixtures hold a broken reference or cite a volume they lack is theirs; the captions' rule over any
        // count is `PersonAndCrossReferenceRouteTests`'.
        #expect(tally.ranked > 4 && tally.landmarks > 4 && tally.out > 0 && tally.matrices > 0 && tally.unmatched > 0 && tally.allMatched > 0,
                "\(tally)")
    }

    // MARK: - The method blocks

    /// Each CSV's method block is the kit's, for the statement the app's view writes, and its table the kit's
    /// `ChartInspectorData.csv`.
    @Test func everyCSVsPreambleIsTheKits() async throws {
        let host = try await Host.open()
        let maxYear = host.corpusMaxYear
        let top = try await host.persons.topPeopleByMentions(inYearRange: 1861...maxYear, limit: 15, volumeIds: nil)
        let two = top.prefix(2).map { "&people=\($0.rollupId)" }.joined()
        let zone = "America/New_York"
        let timeZone = try #require(TimeZone(identifier: zone))
        // The volumes the fixture index holds, set against the volumes the server offers, with no listing read (row L118), and
        // indexed on the server.
        let indexed = AnalyticsProvenance.IndexedVolumes(
            indexedVolumeIds: Set(ParityFixtures.volumes),
            catalog: AnalyticsProvenance.SeriesCatalog(offeredVolumeIds: Set(host.catalogue.map(\.volumeId)), listing: nil),
            place: .server)
        /// What an answer gives its chart's statement: the references left out, and the volumes the matrix draws.
        struct Counts: Sendable {
            var excluded = 0
            var unmatched = 0
            var matrixVolumes = 0
        }
        // Each export: its route and request, and the statement the app's view writes for it, by the kit's builders. A
        // figure's statement carries its short plate (FRUS-Explorer#2201, decision 633); a chart the app exports as a CSV
        // alone has no figure.
        struct Export: Sendable {
            var path: String
            var query: String
            var statement: @Sendable (_ counts: Counts, _ date: Date, _ figure: Bool) -> AnalyticsProvenance
            var hasFigure = true
        }
        /// A chart by decade whose years cut one says so; the ranking has no periods and counts the years asked.
        func person(_ title: String, axis: String?, value: String?, decadesAreCut: Bool = false, scope: String? = nil,
                    years: ClosedRange<Int>, figure: PersonAnalyticsExport.Figure?)
            -> @Sendable (Counts, Date, Bool) -> AnalyticsProvenance {
            { _, date, plated in
                var statement = PersonAnalyticsExport.provenance(
                    figureTitle: title, periodGrain: axis, valueMode: value, scopeLabel: scope, indexedVolumes: indexed,
                    yearRange: years, decadesAreCut: decadesAreCut, figure: plated ? figure : nil, locale: Self.english,
                    timeZone: timeZone)
                statement.exportDate = date
                return statement
            }
        }
        /// The matrix counts every reference between two volumes, and the other charts those from one document to another. Its
        /// figure is of the volumes its answer draws, whose count the statement is given. The years are those the counts were
        /// read with, none where the request narrows none.
        func crossReference(_ title: String, axis: String, volumes: Bool = false, extra: [String] = [], scope: String? = nil,
                            years: ClosedRange<Int>?,
                            figure: @escaping @Sendable (_ matrixVolumes: Int) -> CrossReferenceAnalyticsExport.Figure?)
            -> @Sendable (Counts, Date, Bool) -> AnalyticsProvenance {
            { counts, date, plated in
                var statement = CrossReferenceAnalyticsExport.provenance(
                    figureTitle: title, axisLabel: axis, counting: volumes ? .volumes : .documents(unmatched: counts.unmatched),
                    excludedCount: counts.excluded, scopeLabel: scope, indexedVolumes: indexed, yearRange: years, extra: extra,
                    locale: Self.english, figure: plated ? figure(counts.matrixVolumes) : nil, timeZone: timeZone)
                statement.exportDate = date
                return statement
            }
        }
        let exports = [
            Export(path: "people", query: "chart=ranking",
                   statement: person("Most-Mentioned People", axis: nil, value: nil, years: 1861...maxYear, figure: .ranking)),
            Export(path: "people", query: "chart=ranking&from=1960&to=1963&volume=frus1961-63v06",
                   statement: person("Most-Mentioned People", axis: nil, value: nil, scope: host.title("frus1961-63v06"), years: 1960...1963,
                                     figure: .ranking)),
            Export(path: "people", query: "chart=trajectories\(two)",
                   statement: person("Mention Trajectories", axis: "Year", value: "Raw count", years: 1861...maxYear,
                                     figure: .trajectories(byDecade: false, isNormalized: false))),
            Export(path: "people", query: "chart=trajectories\(two)&decade=true&values=percentOfDocuments",
                   statement: person("Mention Trajectories", axis: "Decade", value: "% of documents", years: 1861...maxYear,
                                     figure: .trajectories(byDecade: true, isNormalized: true))),
            // Years that cut a decade: the charts by decade count it whole and say so, and the ranking does neither.
            Export(path: "people", query: "chart=trajectories\(two)&decade=true&from=1945&to=1975",
                   statement: person("Mention Trajectories", axis: "Decade", value: "Raw count", decadesAreCut: true, years: 1945...1975,
                                     figure: .trajectories(byDecade: true, isNormalized: false))),
            Export(path: "people", query: "chart=ranking&decade=true&from=1945&to=1975",
                   statement: person("Most-Mentioned People", axis: nil, value: nil, years: 1945...1975, figure: .ranking)),
            Export(path: "people", query: "chart=relationship\(two)&decade=true",
                   statement: person("Relationship Dynamics", axis: "Decade", value: nil, years: 1861...maxYear, figure: nil),
                   hasFigure: false),
            Export(path: "people", query: "chart=relationship\(two)&decade=true&from=1945&to=1975",
                   statement: person("Relationship Dynamics", axis: "Decade", value: nil, decadesAreCut: true, years: 1945...1975, figure: nil),
                   hasFigure: false),
            Export(path: "cross-references", query: "chart=ranking",
                   statement: crossReference("Most-Referenced Documents", axis: "Ranked by references received", years: nil,
                                             figure: { _ in .ranking })),
            Export(path: "cross-references", query: "chart=distribution&outDegree=true&from=1955&to=1970",
                   statement: crossReference("References per Document", axis: "Grouped by references received", years: 1955...1970,
                                             figure: { _ in .distribution(showsOutbound: true) })),
            // The matrix of the whole corpus: its volumes are those the fixtures cite, which no scope of theirs holds both
            // ends of.
            Export(path: "cross-references", query: "chart=matrix",
                   statement: crossReference("Volume Citation Heat Matrix", axis: "Cross-volume citation counts", volumes: true,
                                             extra: CrossReferenceAnalyticsExport.matrixCaveats(volumeLimit: 15),
                                             years: nil, figure: { .matrix(volumes: $0) })),
            Export(path: "cross-references", query: "chart=landmarks&volumes=frus1961-63v06&scopeLabel=Mine",
                   statement: crossReference("Landmark Documents (Influence)", axis: "Ranked by PageRank influence score",
                                             extra: [CrossReferenceAnalyticsExport.pageRankCaveat],
                                             scope: "Mine", years: nil, figure: { _ in nil }),
                   hasFigure: false),
        ]
        let read = try await ServedFixture.run { client, _ in
            var read: [(csv: String, counts: Counts, moments: ClosedRange<Date>, disposition: String?,
                        table: CorpusAnalyticsAnswer.Table, plate: (lines: [AnalyticsPlate.Line], moments: ClosedRange<Date>)?)] = []
            for export in exports {
                // The chart's own answer, whose table the CSV writes.
                let answer = try await client.execute(uri: "/api/v1/analytics/\(export.path)?\(export.query.replacingOccurrences(of: #"chart=[a-z]+&?"#, with: "", options: .regularExpression))", method: .get)
                guard answer.status == .ok else { throw APIParityError("\(export.query): \(answer.status.code) \(String(buffer: answer.body))") }
                var table: CorpusAnalyticsAnswer.Table
                var counts = Counts()
                if export.path == "people" {
                    let decoded = try ServedFixture.decode(PersonAnalyticsAnswer.self, answer)
                    table = export.query.hasPrefix("chart=ranking") ? decoded.ranking.table
                        : export.query.hasPrefix("chart=trajectories") ? decoded.comparison.table : try #require(decoded.relationship).table
                } else {
                    let decoded = try ServedFixture.decode(CrossReferenceAnalyticsAnswer.self, answer)
                    counts = Counts(excluded: decoded.excludedBrokenCount, unmatched: decoded.unmatchedCount,
                                    matrixVolumes: decoded.matrix.volumes.count)
                    table = export.query.hasPrefix("chart=ranking") ? decoded.ranking.table
                        : export.query.hasPrefix("chart=distribution") ? decoded.distribution.table
                        : export.query.hasPrefix("chart=matrix") ? decoded.matrix.table : decoded.landmarks.table
                }
                let before = Date()
                let response = try await client.execute(uri: "/api/v1/analytics/\(export.path)/export?\(export.query)&timeZone=\(zone)", method: .get)
                let after = Date()
                #expect(response.status == .ok && response.headers[.contentType] == "text/csv; charset=utf-8", "\(export.query)")
                // The figure's caption band, or the refusal of a chart the app exports as a CSV alone.
                let figureBefore = Date()
                let plated = try await client.execute(uri: "/api/v1/analytics/\(export.path)/plate?\(export.query)&timeZone=\(zone)", method: .get)
                let figureAfter = Date()
                var plate: (lines: [AnalyticsPlate.Line], moments: ClosedRange<Date>)?
                if !export.hasFigure {
                    #expect(plated.status == .notFound, "\(export.query) has no figure")
                } else {
                    plate = (try ServedFixture.decode(AnalyticsPlate.self, plated).lines, figureBefore...figureAfter)
                }
                read.append((String(buffer: response.body), counts, before...after, response.headers[.contentDisposition], table, plate))
            }
            return read
        }
        let english = AnalyticsProvenance.Host(appVersion: "for Teams \(FRUSLightVersion.string)", place: .server,
                                               locale: Locale(identifier: "en_US"), calendar: Calendar(identifier: .gregorian),
                                               timeZone: timeZone)
        for (export, (csv, counts, moments, disposition, table, plate)) in zip(exports, read) {
            // The figure's band is the kit's for the statement the app's figure writes.
            if let plate {
                let expected = [plate.moments.lowerBound, plate.moments.upperBound].map {
                    export.statement(counts, $0, true).plateLines(for: english).map(\.text)
                }
                #expect(expected.contains(plate.lines.map(\.text)), "\(export.query): \(plate.lines.map(\.text))")
            }
            let lines = csv.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            let written = Array(lines.prefix { $0.hasPrefix("#") })
            // The moment is the export's, between the request's start and end: either minute's rendering.
            let expected = [moments.lowerBound, moments.upperBound].map {
                export.statement(counts, $0, false).csvPreambleLines(for: english)
            }
            #expect(expected.contains(written), "\(export.query): \(written)")
            // What it says of the volumes, of a decade counted whole and of a reference that names no one document, in the words
            // a reader of the file meets.
            let method = written.joined(separator: "\n")
            #expect(method.contains("the 3 volumes indexed on this server") && !csv.contains("on this device"), "\(export.query): \(written)")
            let periods = export.query.hasPrefix("chart=trajectories") || export.query.hasPrefix("chart=relationship")
            #expect(method.contains("counted in whole decades (1940–1979)") == (periods && export.query.contains("from=1945")),
                    "\(export.query): \(written)")
            if export.path == "cross-references" {
                #expect(method.contains("every year, and documents with no date") == !export.query.contains("from="), "\(export.query): \(written)")
                #expect(method.contains("It leaves out") == (counts.unmatched > 0 && !export.query.hasPrefix("chart=matrix")), "\(export.query): \(written)")
            }
            let data = ChartInspectorData(id: "chart", title: table.title, columns: table.columns, rowCells: table.rows)
            #expect(Array(lines.dropFirst(written.count)).joined(separator: "\n") == data.csv + "\n", "\(export.query)")
            #expect(!table.rows.isEmpty, "\(export.query) exports a table with rows")
            #expect(disposition?.hasPrefix("attachment; filename=\"FRUS-Analytics-") == true && disposition?.contains(".csv") == true,
                    "\(export.query): \(disposition ?? "")")
        }
    }
}
