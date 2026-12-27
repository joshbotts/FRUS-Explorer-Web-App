// What the server and the browser app mirror of Person and Cross-Reference Analytics' views (PLAN's S24g), held to the
// app's source at the pin, line beside line: `PersonAnalyticsView`'s caps, years, trajectory and relationship rules and
// its call to the kit's export statement (FRUS-Explorer#2181), `PersonAnalyticsCopy`, the co-mention graph's label
// limit, spokes and legend, and `CrossReferenceAnalyticsView`'s limits, years, sequence, row labels and its call to the
// kit's statement, with `RankingChartLabels.swift`'s matrix labels; and every word the server writes and copy.ts holds,
// under the app's key.

import FRUSLightCore
import Foundation
import Testing

@Suite struct PersonAndCrossReferenceMirrorParityTests {
    static func app(_ path: String) throws -> String { try SearchSetParityTests.app(path) }
    static func server(_ path: String) throws -> String { try SearchSetParityTests.server(path) }
    static func kit(_ path: String) throws -> String { try SearchSetParityTests.kit(path) }
    static func web(_ path: String) throws -> String { try SearchSetParityTests.web(path) }

    static let person = "Analytics/PersonAnalyticsView.swift"
    static let personCopy = "Analytics/PersonAnalyticsCopy.swift"
    static let graph = "Analytics/PersonCoMentionGraphView.swift"
    static let references = "Analytics/CrossReferenceAnalyticsView.swift"
    static let labels = "Analytics/RankingChartLabels.swift"
    static let personServer = "Sources/FRUSLightAPI/PersonAnalytics.swift"
    static let referencesServer = "Sources/FRUSLightAPI/CrossReferenceAnalytics.swift"

    /// Each pair: the app's file and line, and the server's file and line.
    static func expect(_ pairs: [(app: String, appLine: String, server: String, serverLine: String)]) throws {
        var read: [String: String] = [:]
        for pair in pairs {
            let app = try read[pair.app] ?? Self.app(pair.app)
            read[pair.app] = app
            let server = try read[pair.server] ?? Self.server(pair.server)
            read[pair.server] = server
            #expect(app.contains(NoteViewParityTests.flattened(pair.appLine)), "\(pair.app) holds \(pair.appLine)")
            #expect(server.contains(NoteViewParityTests.flattened(pair.serverLine)), "\(pair.server) holds \(pair.serverLine)")
        }
    }

    @Test func personAnalyticsRulesAreTheApps() throws {
        let (p, s, g, c) = (Self.person, Self.personServer, Self.graph, Self.personCopy)
        try Self.expect([
            (p, "private static let maxComparisonPeople = 5", s, "static let maxComparisonPeople = 5"),
            (p, "private static let rankingLimit = 15", s, "static let rankingLimit = 15"),
            (p, "let lo = min(yearRangeStart, yearRangeEnd) let hi = max(yearRangeStart, yearRangeEnd) return lo...hi",
             s, "let lo = min(start, end) let hi = max(start, end) return lo...hi"),
            (p, "yearRangeStart != 1861 || yearRangeEnd != corpusMaxYear", s, "start != 1861 || end != corpusMaxYear"),
            (p, "private var atComparisonCap: Bool { selectedPeople.count >= Self.maxComparisonPeople }",
             s, "var atComparisonCap: Bool { selectedPeople.count >= Self.maxComparisonPeople }"),
            (p, "private var isTwoPersonComparison: Bool { selectedPeople.count == 2 }", s, "var isTwoPersonComparison: Bool { selectedPeople.count == 2 }"),
            (p, "Dictionary(uniqueKeysWithValues: selectedPeople.map { ($0.rollupId, $0.canonicalName) })",
             s, "Dictionary(uniqueKeysWithValues: selectedPeople.map { ($0.rollupId, $0.name) })"),
            // The marks, and everyone's line with its zeros and its breaks: the kit's counts over the documents that name a
            // person, each decade whole (FRUS-Explorer#2338).
            (p, """
                PersonAnalyticsMath.points(documents: mentioningDocs, datedTotals: datedTotals, names: selectedNames,
                                           range: yearRange, byDecade: byDecade, isShare: isNormalized)
                """, s, """
                PersonAnalyticsMath.points(documents: mentioningDocs, datedTotals: datedTotals, names: selectedNames,
                                           range: yearRange, byDecade: byDecade, isShare: isNormalized)
                """),
            (p, """
                let byPerson = Dictionary(grouping: trajectoryPoints, by: \\.rollupId)
                return selectedPeople.flatMap { person in
                    PersonAnalyticsMath.line(through: byPerson[person.rollupId] ?? [], taggedYears: taggedYears, range: yearRange,
                                             byDecade: byDecade)
                """, s, """
                let byPerson = Dictionary(grouping: trajectoryPoints, by: \\.rollupId)
                return selectedPeople.flatMap { person in
                    PersonAnalyticsMath.line(through: byPerson[person.rollupId] ?? [], taggedYears: taggedYears, range: yearRange,
                                             byDecade: byDecade)
                """),
            (p, "TrajectoryLinePoint(rollupId: person.rollupId, name: person.canonicalName, point: $0)",
             s, "PersonAnalyticsAnswer.Comparison.LinePoint( rollupId: person.rollupId, name: person.name, period: point.period, value: point.value,"),
            (p, #"var stretch: String { "\(rollupId)/\(point.run)" }"#, s, #"stretch: "\(person.rollupId)/\(point.run)")"#),
            // Whether the years asked cut a decade, and the years both charts are drawn over.
            (p, "byDecade && yearRangeIsCustom && WholeDecades.areCut(by: yearRange)", s, "byDecade && isCustom && WholeDecades.areCut(by: years)"),
            (p, "private var chartYears: ClosedRange<Int> { byDecade ? WholeDecades.axis(for: yearRange) : yearRange }",
             s, "var chartYears: ClosedRange<Int> { byDecade ? WholeDecades.axis(for: yearRange) : yearRange }"),
            (p, "let plottedByPerson = Dictionary(grouping: trajectoryPoints, by: { $0.rollupId })",
             s, "let plottedByPerson = Dictionary(grouping: trajectoryPoints, by: { $0.rollupId })"),
            (p, """
                let points = (plottedByPerson[person.rollupId] ?? []).sorted { $0.year < $1.year }.map { point in
                    let years = PersonAnalyticsMath.sourceYears(forPeriod: point.year, byDecade: byDecade)
                """, s, """
                let points = (plottedByPerson[person.rollupId] ?? []).sorted { $0.year < $1.year }.map { point in
                    let years = PersonAnalyticsMath.sourceYears(forPeriod: point.year, byDecade: byDecade)
                """),
            (p, """
                let documents = years.reduce(0) { $0 + (mentioningDocs[person.rollupId]?[$1] ?? 0) }
                let totals = years.compactMap { datedTotals[$0] }
                return (period: point.year,
                        documents: documents,
                        datedTotal: totals.isEmpty ? nil : totals.reduce(0, +),
                        plotted: point.value)
                """, s, """
                let documents = years.reduce(0) { $0 + (mentioningDocs[person.rollupId]?[$1] ?? 0) }
                let totals = years.compactMap { datedTotals[$0] }
                return (period: point.year,
                        documents: documents,
                        datedTotal: totals.isEmpty ? nil : totals.reduce(0, +),
                        plotted: point.value)
                """),
            (p, "return (rollupId: person.rollupId, name: person.canonicalName, points: points)",
             s, "return (rollupId: person.rollupId, name: person.name, points: points)"),
            (p, "PersonRelationshipMath.points(timeline: relationshipTimeline, range: yearRange, byDecade: byDecade)",
             s, "PersonRelationshipMath.points(timeline: relationshipTimeline, range: yearRange, byDecade: byDecade)"),
            // The statement, which says that decades were counted whole where the years cut one, and never of the ranking: the
            // server calls the kit's `PersonAnalyticsExport` since FRUS-Explorer#2181, over the volumes indexed set against the
            // series (#2186).
            (p, "let cut = periodGrain != nil && decadesAreCut return PersonAnalyticsExport.provenance( figureTitle: figureTitle, periodGrain: periodGrain, valueMode: valueMode, scopeLabel: scopeLabel, indexedVolumes: appState.indexedVolumes, yearRange: yearRangeStart...yearRangeEnd, decadesAreCut: cut, figure: figure)",
             s, "let cut = periodGrain != nil && decadesAreCut var provenance = PersonAnalyticsExport.provenance( figureTitle: figureTitle, periodGrain: periodGrain, valueMode: valueMode, scopeLabel: scopeLabel, indexedVolumes: indexedVolumes, yearRange: start...end, decadesAreCut: cut, figure: figure, locale: SearchItem.locale, timeZone: timeZone)"),
            (p, "indexedVolumes: appState.indexedVolumes,", s, "indexedVolumes: resources.indexedVolumes(served.indexedVolumeIds),"),
            // The scope with nothing narrowed, named for the volumes indexed (FRUS-Explorer#2187).
            (p, "wholeScope: .indexed,", s, #"? appWords("analytics.scope.indexed", "All indexed volumes")"#),
            // The statements each export writes: the ranking's, the trajectories' and the relationship's; a figure's with its
            // short plate (FRUS-Explorer#2201, decision 633), a CSV's none.
            (p, "personProvenance(figureTitle: title, periodGrain: nil, valueMode: nil)", s, "statement(answer.ranking.heading, nil, nil, .ranking))"),
            (p, "personProvenance(figureTitle: title, periodGrain: nil, valueMode: nil, figure: .ranking)", s, "figure: figure ? shown : nil,"),
            (p, "personProvenance(figureTitle: title, periodGrain: periodGrainLabel, valueMode: normalization.pickerLabel))",
             s, "statement(answer.comparison.heading, periodGrain, ask.normalization.pickerLabel,"),
            (p, "personProvenance(figureTitle: title, periodGrain: periodGrainLabel, valueMode: normalization.pickerLabel, figure: .trajectories(byDecade: byDecade, isNormalized: isNormalized)), chartHeight: 420)",
             s, "statement(answer.comparison.heading, periodGrain, ask.normalization.pickerLabel, .trajectories(byDecade: ask.byDecade, isNormalized: ask.normalization == .percentOfDocuments)))"),
            (p, "deliver(table, personProvenance(figureTitle: title, periodGrain: periodGrainLabel, valueMode: nil))",
             s, "statement(relationship.heading, periodGrain, nil, nil))"),
            // The queries, in the view's order.
            (p, "store.topPeopleByMentions(inYearRange: range, limit: Self.rankingLimit, volumeIds: scopeVolumeIds)",
             s, "store.topPeopleByMentions(inYearRange: range, limit: PersonAnalyticsView.rankingLimit, volumeIds: scope)"),
            (p, "async let docs = store.mentioningDocumentTrajectories(rollupIds: ids, volumeIds: scopeVolumeIds)",
             s, ".trajectories(try await store.mentioningDocumentTrajectories(rollupIds: ids, volumeIds: scope))"),
            (p, "async let totals = store.datedDocumentTotalsByYear(volumeIds: scopeVolumeIds)",
             s, ".totals(try await store.datedDocumentTotalsByYear(volumeIds: scope))"),
            (p, "async let tagged = store.datedYearsInTaggedVolumes(volumeIds: scopeVolumeIds)",
             s, ".taggedYears(try await store.datedYearsInTaggedVolumes(volumeIds: scope))"),
            (p, "let a = selectedPeople[0].rollupId let b = selectedPeople[1].rollupId",
             s, "ask.people.count == 2 ? try await relationship(ask.people[0], ask.people[1],"),
            (p, "store.coMentionTimeline(rollupA: a, rollupB: b, volumeIds: scopeVolumeIds)",
             s, "store.coMentionTimeline(rollupA: a.rollupId, rollupB: b.rollupId, volumeIds: scope)"),
            (p, """
                ranking.map { (id: String($0.rollupId), name: $0.canonicalName, shortSuffix: String($0.rollupId)) })
                """, s, """
                ranking.map { (id: String($0.rollupId), name: $0.canonicalName, shortSuffix: String($0.rollupId)) })
                """),
            // What is said under the charts: that few volumes tag people before 1952 under the ranking and the lines, and that
            // each decade counts whole under the lines and the bars where the years asked cut one (FRUS-Explorer#2338).
            (c, "guard PersonTagging.isSparse(in: years) else { return nil }", s, "guard PersonTagging.isSparse(in: years) else { return nil }"),
            (p, "if let note = PersonAnalyticsCopy.sparseTaggingNote(yearRange) {", s, "let sparseTagging = Self.sparseTaggingNote(yearRange)"),
            (p, "if decadesAreCut { Text(PersonAnalyticsCopy.wholeDecadesNote(outside: yearRange))",
             s, "let wholeDecades = decadesAreCut ? SeriesAnalyticsCopy.wholeDecadesNote(outside: yearRange) : nil"),
            (p, "rankingChart sparseTaggingNote } else { rankingTable sparseTaggingNote }",
             s, "notes: ranking.isEmpty ? [] : [sparseTagging].compactMap { $0 },"),
            (p, "trajectoryChart trajectoryCaption wholeDecadesNote sparseTaggingNote",
             s, "notes: points.isEmpty ? [] : [wholeDecades, sparseTagging].compactMap { $0 },"),
            (p, ".padding(.horizontal) wholeDecadesNote } } }", s, "notes: shown.isEmpty ? [] : [wholeDecades].compactMap { $0 },"),
            // The network: the kit's two halves, the label limit, the spokes and the legend's sentence.
            (g, "let ego = try await PersonCoMentionNetwork.nodes( focusRollupId: focusRollupId, focusName: focusName, store: store, volumeIds: volumeIds)",
             s, "let ego = try await PersonCoMentionNetwork.nodes( focusRollupId: focus.rollupId, focusName: focus.name, store: store, volumeIds: volumeIds)"),
            (g, "edges = try await PersonCoMentionNetwork.edges(among: ego.nodes, store: store, volumeIds: volumeIds)",
             s, "let edges = try await PersonCoMentionNetwork.edges(among: ego.nodes, store: store, volumeIds: volumeIds)"),
            (g, "static let labelLimit = 16", s, "static let labelLimit = 16"),
            (g, "GraphNodeLabels.shortLabel(name(for: rollupId), limit: Self.labelLimit)", s, "GraphNodeLabels.shortLabel(node.name, limit: labelLimit)"),
            (g, "let isSpoke = edge.a == focusId || edge.b == focusId", s, "isSpoke: $0.a == focus.rollupId || $0.b == focus.rollupId"),
            (g, "if vm.capApplied { Text(vm.capDisclosure)", s, "footer: capApplied ? PersonCoMentionNetwork.capDisclosure("),
            (g, "var capDisclosure: String { PersonCoMentionNetwork.capDisclosure(partnerCount: partners.count) }",
             s, "footer: capApplied ? PersonCoMentionNetwork.capDisclosure(partnerCount: partners.count)"),
            (g, "} else if vm.partners.isEmpty {", s, "state: partners.isEmpty ? \"empty\" : \"graph\","),
        ])
    }

    /// The add field and the focus search find a person by any spelling a volume prints, with the kit's finder, which the
    /// app's Search has; the app's Person Analytics still asks by the person's own name alone (FRUS-Explorer#2350). The web
    /// goes ahead of it here by the owner's word of 27 December 2026 (PLAN's S42a). This fails at the pin that mends #2350,
    /// for its lines to be held beside the server's again.
    @Test func personAnalyticsFindsPeopleByAnySpellingAheadOfTheApp() throws {
        let app = try Self.app(Self.person)
        #expect(app.contains("let q = searchText.trimmingCharacters(in: .whitespaces)"))
        #expect(app.contains("searchResults = (try? await store.rollupsMatchingName(q, limit: 20)) ?? []"))
        #expect(!app.contains("peopleMatchingName"), "the app finds them so too: hold its lines beside the server's")
        let server = try Self.server(Self.personServer)
        #expect(server.contains("let found = try await PersonNames.matching(name, among: served.persons)") && !server.contains("store.rollupsMatchingName")
                && !server.contains("persons.rollupsMatchingName"))
        #expect(try Self.server("Sources/FRUSLightAPI/PersonNames.swift").contains(
            "let found = try await people.peopleMatchingName(name, limit: limit)"))
    }

    @Test func crossReferenceAnalyticsRulesAreTheApps() throws {
        let (x, s, l) = (Self.references, Self.referencesServer, Self.labels)
        try Self.expect([
            (x, "private static let rankingLimit = 15", s, "static let rankingLimit = 15"),
            (x, "private static let landmarkLimit = 15", s, "static let landmarkLimit = 15"),
            (x, "private static let matrixVolumeLimit = 15", s, "static let matrixVolumeLimit = 15"),
            (x, "yearRangeStart != 1861 || yearRangeEnd != corpusMaxYear", s, "start != 1861 || end != corpusMaxYear"),
            (x, "yearRangeIsCustom ? yearRange : nil",
             s, "yearRangeIsCustom(start: start, end: end, corpusMaxYear: corpusMaxYear) ? PersonAnalyticsView.yearRange(start: start, end: end) : nil"),
            // `loadAll()`, in its order.
            (x, "store.excludedBrokenCount(yearRange: range, volumeIds: scope)", s, "store.excludedBrokenCount(yearRange: range, volumeIds: scope)"),
            // And the references that name no one document, which the documents' charts leave out (FRUS-Explorer#2338).
            (x, "unmatchedCount = (try? await store.referencesToNoDocumentCount(yearRange: range, volumeIds: scope)) ?? 0",
             s, "let unmatchedCount = try await store.referencesToNoDocumentCount(yearRange: range, volumeIds: scope)"),
            (x, "store.topDocumentsByInDegree(limit: Self.rankingLimit, yearRange: range, volumeIds: scope)",
             s, "store.topDocumentsByInDegree(limit: CrossReferenceAnalyticsView.rankingLimit, yearRange: range, volumeIds: scope)"),
            (x, "store.documentTitleFacts( for: topDocs.map { (volumeId: $0.volumeId, documentId: $0.documentId) })",
             s, "store.documentTitleFacts( for: topDocs.map { (volumeId: $0.volumeId, documentId: $0.documentId) })"),
            (x, "CrossReferenceTargetLabel.resolve( volumeId: $0.volumeId, documentId: $0.documentId, in: rankingFacts, volumeTitle: volumeTitle($0.volumeId))",
             s, "CrossReferenceTargetLabel.resolve( volumeId: $0.volumeId, documentId: $0.documentId, in: rankingFacts, volumeTitle: volumeTitle($0.volumeId))"),
            (x, "store.resolvedInDegrees(yearRange: range, volumeIds: scope)", s, "store.resolvedInDegrees(yearRange: range, volumeIds: scope)"),
            (x, "store.resolvedOutDegrees(yearRange: range, volumeIds: scope)", s, "store.resolvedOutDegrees(yearRange: range, volumeIds: scope)"),
            (x, "distribution = CrossReferenceStats.degreeDistribution(inDeg) outDistribution = CrossReferenceStats.degreeDistribution(outDeg)",
             s, "let distribution = CrossReferenceStats.degreeDistribution(inDeg) let outDistribution = CrossReferenceStats.degreeDistribution(outDeg)"),
            (x, "store.volumeLevelConnections(limitToVolumeIds: scope, yearRange: range)", s, "store.volumeLevelConnections(limitToVolumeIds: scope, yearRange: range)"),
            (x, "let topVolumes = CrossReferenceStats.topVolumesByTotalDegree(edges, limit: Self.matrixVolumeLimit) let volumeSet = Set(topVolumes)",
             s, "let topVolumes = CrossReferenceStats.topVolumesByTotalDegree(edges, limit: CrossReferenceAnalyticsView.matrixVolumeLimit) let volumeSet = Set(topVolumes)"),
            (x, ".filter { volumeSet.contains($0.sourceVolumeId) && volumeSet.contains($0.targetVolumeId) }",
             s, ".filter { volumeSet.contains($0.sourceVolumeId) && volumeSet.contains($0.targetVolumeId) }"),
            (x, "matrixMaxCount = cells.map(\\.count).max() ?? 0", s, "matrixMaxCount: cells.map(\\.count).max() ?? 0"),
            (x, "store.resolvedCitationEdges(yearRange: range, volumeIds: scope)", s, "store.resolvedCitationEdges(yearRange: range, volumeIds: scope)"),
            (x, "PageRank.compute(edges: citationEdges)", s, "PageRank.compute(edges: citationEdges)"),
            (x, "let topScored = Array(scored.prefix(Self.landmarkLimit))", s, "let topScored = Array(scored.prefix(CrossReferenceAnalyticsView.landmarkLimit))"),
            (x, "let landmarkKeys = topScored.map { (volumeId: $0.key.volumeId, documentId: $0.key.documentId) }",
             s, "let landmarkKeys = topScored.map { (volumeId: $0.key.volumeId, documentId: $0.key.documentId) }"),
            // A row's label (`CrossReferenceTargetLabel`).
            (x, "if let facts { return DocumentDisplayTitle.text(facts, documentId: documentId) }",
             s, "if let facts { return DocumentDisplayTitle.text(facts, documentId: documentId) }"),
            (x, #"guard let number = CitableDocumentNumber.fromDocumentId(documentId) else { return "\(documentId) — \(volumeTitle)" }"#,
             s, #"guard let number = CitableDocumentNumber.fromDocumentId(documentId) else { return "\(documentId) — \(volumeTitle)" }"#),
            (x, #"return "\(prefix) \(number) — \(volumeTitle)""#, s, #"return "\(prefix) \(number) — \(volumeTitle)""#),
            (x, #"let found = facts["\(volumeId)/\(documentId)"] return (text(facts: found, documentId: documentId, volumeTitle: volumeTitle), found != nil)"#,
             s, #"let found = facts["\(volumeId)/\(documentId)"] return (text(facts: found, documentId: documentId, volumeTitle: volumeTitle), found != nil)"#),
            // The line under a row's title: its volume and its number, for the ranking and the landmarks alike (#2338).
            (x, #"let document = CitableDocumentNumber.rowLabel(printed: facts?.documentNumber, documentId: documentId) return "\(ReaderCopy.volumeName(volumeId, entry: entry)) · \(document)""#,
             s, #"let document = CitableDocumentNumber.rowLabel(printed: facts?.documentNumber, documentId: documentId) return "\(ReaderCopy.volumeName(volumeId, entry: entry)) · \(document)""#),
            (x, #"CrossReferenceTargetLabel.place(volumeId: volumeId, documentId: documentId, facts: facts["\(volumeId)/\(documentId)"], entry: appState.manifestStore.entry(forVolumeId: volumeId))"#,
             s, #"CrossReferenceTargetLabel.place(volumeId: volumeId, documentId: documentId, facts: facts["\(volumeId)/\(documentId)"], entry: resources.volume(volumeId))"#),
            (x, "place: place($0.volumeId, $0.documentId, in: rankingFacts),", s, "place: place($0.volumeId, $0.documentId, rankingFacts),"),
            (x, "place: place($0.key.volumeId, $0.key.documentId, in: landmarkFacts),", s, "place: place($0.key.volumeId, $0.key.documentId, landmarkFacts),"),
            // The tables and the chart's labels.
            (x, "Dictionary(outDistribution.map { ($0.label, $0.documentCount) }, uniquingKeysWith: { first, _ in first })",
             s, "Dictionary(series.outDistribution.map { ($0.label, $0.documentCount) }, uniquingKeysWith: { first, _ in first })"),
            (x, "outDegreeDocuments: showOutDegree ? outByLabel[$0.label] : nil) })", s, "outDegreeDocuments: showOutDegree ? outByLabel[$0.label] : nil) })"),
            (x, "(id: row.id, name: row.label, shortSuffix: row.documentId)",
             s, "(id: \"\\(row.document.volumeId)/\\(row.document.documentId)\", name: row.document.label, shortSuffix: row.document.documentId)"),
            (x, "var id: String { \"\\(volumeId)/\\(documentId)\" }", s, "let id = \"\\(row.document.volumeId)/\\(row.document.documentId)\""),
            (x, "(sourceId: cell.sourceVolumeId, sourceTitle: volumeTitle(cell.sourceVolumeId), targetId: cell.targetVolumeId, targetTitle: volumeTitle(cell.targetVolumeId), count: cell.count)",
             s, "(sourceId: cell.sourceVolumeId, sourceTitle: volumeTitle(cell.sourceVolumeId), targetId: cell.targetVolumeId, targetTitle: volumeTitle(cell.targetVolumeId), count: cell.count)"),
            (x, "private var maxLandmarkScore: Double { landmarks.map(\\.score).max() ?? 1 }", s, "let maxLandmarkScore = series.landmarks.map(\\.score).max() ?? 1"),
            (x, "influenceBar(fraction: maxLandmarkScore > 0 ? row.score / maxLandmarkScore : 0)", s, "fraction: maxLandmarkScore > 0 ? row.score / maxLandmarkScore : 0)"),
            (x, ".accessibilityValue(Text(Self.spokenScore(row.score)))", s, "scoreLabel: Self.spokenScore(row.score),"),
            (x, "score.formatted(.number.precision(.significantDigits(2))))", s, "score.formatted(.number.precision(.significantDigits(2)).locale(SearchItem.locale)))"),
            (x, "volumeId.hasPrefix(\"frus\") ? String(volumeId.dropFirst(4)) : volumeId", s, "volumeId.hasPrefix(\"frus\") ? String(volumeId.dropFirst(4)) : volumeId"),
            // A volume by the title its citation names (FRUS-Explorer#2188).
            (x, "appState.manifestStore.entry(forVolumeId: volumeId)?.displayTitle ?? volumeId", s, "CorpusAnalyticsRoutes.volumeTitle(volumeId, resources: resources)"),
            (x, "} else if failedCharts.contains(.matrix) { emptyRow(Self.failedReadText) } else if matrixVolumes.count < 2 {",
             s, "empty: series.failed.contains(.matrix) ? Self.failedReadText : volumes.count < 2"),
            (x, "labels.codes[target] ?? shortVolumeLabel(target)", s, "codes[id] ?? shortVolumeLabel(id)"),
            (x, "labels.rows[source] ?? HeatMatrixRowAxis.label(volumeId: source, entry: nil)", s, "rows[id] ?? HeatMatrixRowAxis.label(volumeId: id, entry: nil)"),
            (x, "let columns = entries.map { HeatMatrixColumnAxis.column(volumeId: $0.id, entry: $0.entry) }",
             s, "matrixColumnCodes(entries.map { HeatMatrixColumnAxis.column(volumeId: $0.id, entry: $0.entry) })"),
            (x, "if excludedBrokenCount > 0 {", s, "excludedBrokenCaption: excluded > 0"),
            // What the four charts count, the references that name no one document said between them where there are some.
            (x, "let unmatched = unmatchedCount == 0 ? [] : [CountCopy.phrase( unmatchedCount,", s, "let unmatched = unmatchedCount == 0 ? [] : [CountCopy.phrase( unmatchedCount,"),
            (x, #"return ([counted] + unmatched + [rest]).joined(separator: " ")"#, s, #"return ([counted] + unmatched + [rest]).joined(separator: " ")"#),
            (x, "Text(documentsCaption)", s, "resolvedCaption: Self.documentsCaption(unmatchedCount: series.unmatchedCount),"),
            // A chart whose read failed says that before it says it has nothing to draw (PLAN's S42b).
            (x, "failed.insert(chart)", s, "failed.insert(chart)"),
            (x, "} else if failedCharts.contains(.ranking) { emptyRow(Self.failedReadText) } else if ranking.isEmpty { emptyRow(Self.noReferencesText) }",
             s, "empty: series.failed.contains(.ranking) ? Self.failedReadText : ranking.isEmpty ? Self.noReferencesText : nil,"),
            (x, "} else if failedCharts.contains(.distribution) { emptyRow(Self.failedReadText) } else if distribution.isEmpty { emptyRow(Self.noReferencesText) }",
             s, "empty: series.failed.contains(.distribution) ? Self.failedReadText : series.distribution.isEmpty ? Self.noReferencesText : nil,"),
            (x, "} else if failedCharts.contains(.landmarks) { emptyRow(Self.failedReadText) } else if landmarks.isEmpty { emptyRow(Self.noReferencesText) }",
             s, "empty: series.failed.contains(.landmarks) ? Self.failedReadText : series.landmarks.isEmpty ? Self.noReferencesText : nil,"),
            // The statement every export carries, the matrix's caveats and the landmarks' score caveat: the server calls the
            // kit's `CrossReferenceAnalyticsExport` since FRUS-Explorer#2181, over the volumes indexed (#2186). It says what its
            // chart counts, the documents' charts with the references they leave out and the matrix every one between two
            // volumes, and names the years the counts were read with, none until they are narrowed (#2338).
            (x, "CrossReferenceAnalyticsExport.provenance( figureTitle: figureTitle, axisLabel: axisLabel, counting: population ?? .documents(unmatched: unmatchedCount), excludedCount: excludedBrokenCount, scopeLabel: scopeLabel, indexedVolumes: appState.indexedVolumes, yearRange: effectiveYearRange, extra: extra, figure: figure)",
             s, "CrossReferenceAnalyticsExport.provenance( figureTitle: figureTitle, axisLabel: axisLabel, counting: population, excludedCount: excludedBrokenCount, scopeLabel: scopeLabel, indexedVolumes: indexedVolumes, yearRange: yearRange, extra: extra, locale: SearchItem.locale, figure: figure, timeZone: timeZone)"),
            (x, "counting: population ?? .documents(unmatched: unmatchedCount),", s, "let documents = CrossReferenceAnalyticsExport.Population.documents(unmatched: answer.unmatchedCount)"),
            (x, "yearRange: effectiveYearRange,", s, "yearRange: answer.years.isCustom ? PersonAnalyticsView.yearRange(start: ask.start, end: ask.end) : nil,"),
            (x, "indexedVolumes: appState.indexedVolumes,", s, "indexedVolumes: resources.indexedVolumes(served.indexedVolumeIds), figure: false, timeZone: timeZone, date: now)"),
            // Each figure's short plate (FRUS-Explorer#2201, decision 633), and a CSV's none.
            (x, "figure: .ranking),", s, "documents, [], .ranking))"),
            (x, "figure: .distribution(showsOutbound: showOutDegree)),", s, "documents, [], .distribution(showsOutbound: ask.showOutDegree)))"),
            (x, "counting: .volumes, extra: matrixCaveats, figure: .matrix(volumes: matrixVolumes.count)),",
             s, ".volumes, CrossReferenceAnalyticsView.matrixCaveats, .matrix(volumes: answer.matrix.volumes.count)))"),
            (x, "CrossReferenceAnalyticsExport.matrixCaveats(volumeLimit: Self.matrixVolumeLimit)",
             s, "CrossReferenceAnalyticsExport.matrixCaveats(volumeLimit: Self.matrixVolumeLimit)"),
            (x, "extra: [CrossReferenceAnalyticsExport.pageRankCaveat]))", s, "documents, [CrossReferenceAnalyticsExport.pageRankCaveat], nil))"),
            (x, "axisLabel: String(localized: \"crossRefAnalytics.export.axis.matrix\", defaultValue: \"Cross-volume citation counts\"), counting: .volumes, extra: matrixCaveats))",
             s, "appWords(\"crossRefAnalytics.export.axis.matrix\", \"Cross-volume citation counts\"), .volumes, CrossReferenceAnalyticsView.matrixCaveats,"),
            // The scope with nothing narrowed, named for the volumes indexed (FRUS-Explorer#2187).
            (x, "wholeScope: .indexed,", s, #"? appWords("analytics.scope.indexed", "All indexed volumes")"#),
            // The heat matrix's labels (`RankingChartLabels.swift`).
            (l, #"if let numeral = firstVolumeNumeral(in: c.title) { return "\(years) \(numeral)" }"#, s, #"if let numeral = firstVolumeNumeral(in: c.title) { return "\(years) \(numeral)" }"#),
            (l, #"if let word = matrixTopicWords(c.topic).first { return "\(years) \(String(word.prefix(6)))" }"#,
             s, #"if let word = matrixTopicWords(c.topic).first { return "\(years) \(String(word.prefix(6)))" }"#),
            (l, #"guard let first = words.first else { return "\(years) \(numeral)" } return "\(years) \(numeral) \(String(first.prefix(6)))""#,
             s, #"guard let first = words.first else { return "\(years) \(numeral)" } return "\(years) \(numeral) \(String(first.prefix(6)))""#),
            (l, #"if let first = words.first { s += " \(String(first.prefix(6)))" } if let second = words.dropFirst().first { s += " \(String(second.prefix(6)))" }"#,
             s, #"if let first = words.first { s += " \(String(first.prefix(6)))" } if let second = words.dropFirst().first { s += " \(String(second.prefix(6)))" }"#),
            (l, "let code = (baseCounts[b.code] ?? 0) > 1 ? expanded(c) : b.code", s, "let code = (baseCounts[b.code] ?? 0) > 1 ? expanded(c) : b.code"),
            (l, #"if (provisionalCounts[code] ?? 0) > 1 { var suffix = c.id if suffix.hasPrefix("frus") { suffix = String(suffix.dropFirst(4)) } if suffix.hasPrefix(c.subseries) { suffix = String(suffix.dropFirst(c.subseries.count)) } suffix = suffix.trimmingCharacters(in: CharacterSet(charactersIn: "-_ ")) let years = matrixYearCode(c.subseries) result[c.id] = suffix.isEmpty ? years : "\(years) \(suffix)""#,
             s, #"if (provisionalCounts[code] ?? 0) > 1 { var suffix = c.id if suffix.hasPrefix("frus") { suffix = String(suffix.dropFirst(4)) } if suffix.hasPrefix(c.subseries) { suffix = String(suffix.dropFirst(c.subseries.count)) } suffix = suffix.trimmingCharacters(in: CharacterSet(charactersIn: "-_ ")) let years = matrixYearCode(c.subseries) result[c.id] = suffix.isEmpty ? years : "\(years) \(suffix)""#),
            (l, #"let parts = subseries.split(separator: "-", maxSplits: 1) if parts.count == 2 { return "\u{2019}\(parts[0].suffix(2))–\(parts[1].suffix(2))" } return "\u{2019}\(subseries.suffix(2))""#,
             s, #"let parts = subseries.split(separator: "-", maxSplits: 1) if parts.count == 2 { return "\u{2019}\(parts[0].suffix(2))–\(parts[1].suffix(2))" } return "\u{2019}\(subseries.suffix(2))""#),
            (l, #"guard let regex = try? NSRegularExpression(pattern: "Volumes?\\s+(E[–-][0-9]+|[IVXLCDM]+)\\b") else { return nil }"#,
             s, #"guard let regex = try? NSRegularExpression(pattern: "Volumes?\\s+(E[–-][0-9]+|[IVXLCDM]+)\\b") else { return nil }"#),
            (l, "guard let m = regex.firstMatch(in: title, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges > 1 else { return nil } return ns.substring(with: m.range(at: 1))",
             s, "guard let m = regex.firstMatch(in: title, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges > 1 else { return nil } return ns.substring(with: m.range(at: 1))"),
            (l, #"let stop: Set<String> = ["the", "of", "and", "to", "a", "an", "in", "on", "for"]"#, s, #"let stop: Set<String> = ["the", "of", "and", "to", "a", "an", "in", "on", "for"]"#),
            (l, #"let tokens = topic .replacingOccurrences(of: "…", with: " ") .components(separatedBy: CharacterSet.alphanumerics.inverted) .filter { $0.count >= 2 } let words = Array(tokens.drop { stop.contains($0.lowercased()) }) guard words.count >= 2, words[0].lowercased() == "documents", words[1].lowercased() == "on" else { return words }"#,
             s, #"let tokens = topic .replacingOccurrences(of: "…", with: " ") .components(separatedBy: CharacterSet.alphanumerics.inverted) .filter { $0.count >= 2 } let words = Array(tokens.drop { stop.contains($0.lowercased()) }) guard words.count >= 2, words[0].lowercased() == "documents", words[1].lowercased() == "on" else { return words }"#),
            (l, "let rest = Array(words.dropFirst(2).drop { stop.contains($0.lowercased()) }) return rest.isEmpty ? words : rest",
             s, "let rest = Array(words.dropFirst(2).drop { stop.contains($0.lowercased()) }) return rest.isEmpty ? words : rest"),
            // A column's and a row's title, the one its citation names (FRUS-Explorer#2188).
            (l, "let subseries = entry?.subseries ?? \"\" let title = entry?.displayTitle ?? volumeId let distilled = ChronologyViewModel.distilledVolumeLabel(volumeId: volumeId, subseries: subseries, title: title)",
             s, "let subseries = entry?.subseries ?? \"\" let title = entry?.displayTitle ?? volumeId let distilled = VolumeLabels.distilledVolumeLabel(volumeId: volumeId, subseries: subseries, title: title)"),
            (l, #"let topic = distilled.contains(" · ") ? String(distilled.components(separatedBy: " · ").first ?? "") : """#,
             s, #"let topic = distilled.contains(" · ") ? String(distilled.components(separatedBy: " · ").first ?? "") : """#),
            (l, #"ChronologyViewModel.distilledVolumeLabelParts(volumeId: volumeId, subseries: entry?.subseries ?? "", title: entry?.displayTitle ?? "")"#,
             s, #"VolumeLabels.distilledVolumeLabelParts(volumeId: volumeId, subseries: entry?.subseries ?? "", title: entry?.displayTitle ?? "")"#),
        ])
    }

    /// Every word the two servers' files write through `appWords`, each where the app's source writes it under its key.
    @Test func theAppsWordsAreTheServers() throws {
        let (p, c, g, x, v) = (Self.person, "Analytics/PersonAnalyticsCopy.swift", Self.graph, Self.references, "Analytics/AnalyticsView.swift")
        let chrome = "Analytics/AnalyticsChartChrome.swift"
        // The app's file, the key, the app's default value, and the server's where it differs. The statements' words and
        // caveats are the kit's, which the server calls since FRUS-Explorer#2181 (`PersonAnalyticsExport`,
        // `CrossReferenceAnalyticsExport`), and are not here. The note that a decade counts whole is
        // `SeriesAnalyticsCopy`'s, and About the Series' suite holds it.
        let words: [(file: String, key: String, value: String, mirror: String?)] = [
            (v, "analytics.axis.decade", "Decade", nil),
            (v, "analytics.axis.year", "Year", nil),
            (c, "personAnalytics.ranking.subtitle", "The people tagged in the most dated documents, \\(String(years.lowerBound))–\\(String(years.upperBound)). Select a person to compare them below.", nil),
            (c, "personAnalytics.sparseTagging", "The editors tagged people in few volumes for the years before 1952, so people from those years are missing or undercounted.", nil),
            // The scope with nothing narrowed, over the volumes indexed (FRUS-Explorer#2187).
            (chrome, "analytics.scope.indexed", "All indexed volumes", nil),
            (chrome, "analytics.scope.custom", "Selected volumes", nil),
            (p, "personAnalytics.ranking.heading", "Most-Mentioned People", nil),
            (p, "personAnalytics.comparison.heading", "Mention Trajectories", nil),
            (p, "personAnalytics.relationship.heading", "Relationship Dynamics", nil),
            (p, "personAnalytics.relationship.subtitle",
             "How often \\(selectedPeople[0].canonicalName) and \\(selectedPeople[1].canonicalName) are tagged together over time.",
             "How often \\(a) and \\(b) are tagged together over time."),
            (p, "personAnalytics.axis.year", "Year", nil),
            (p, "personAnalytics.axis.coMentions", "Shared documents", nil),
            (p, "personAnalytics.relationship.empty.title", "No Shared Documents", nil),
            (p, "personAnalytics.relationship.empty.detail", "These two people are never co-mentioned in a dated document within this year range.", nil),
            (p, "personAnalytics.relationship.caption", "Co-occurrences in dated documents only; documents tagging mentions of both people. Undated documents cannot be placed on the year axis.", nil),
            (p, "personAnalytics.ranking.empty.title", "No People in These Years", nil),
            // The volumes a reader has indexed are the server's here.
            (p, "personAnalytics.ranking.empty.detail",
             "No document from these years has a person tagged in the volumes you’ve indexed. The editors tagged people in few volumes for the years before 1952. Choose other years above the chart.",
             "No document from these years has a person tagged in the volumes this server has indexed. The editors tagged people in few volumes for the years before 1952. Choose other years above the chart."),
            (p, "personAnalytics.search.cap.one", "Comparison is limited to %@ person. Remove one to add another.", nil),
            (p, "personAnalytics.search.cap.many", "Comparison is limited to %@ people. Remove one to add another.", nil),
            (p, "personAnalytics.comparison.empty.one", "Add up to %@ person — from the ranking above or the search field — to compare how often each is tagged over time.", nil),
            (p, "personAnalytics.comparison.empty.many", "Add up to %@ people — from the ranking above or the search field — to compare how often each is tagged over time.", nil),
            (p, "personAnalytics.axis.share", "% of documents", nil),
            (p, "personAnalytics.axis.mentions", "Documents", nil),
            (p, "personAnalytics.comparison.noData.title", "No Dated Mentions", nil),
            (p, "personAnalytics.comparison.noData.detail", "The selected people have no mentions in dated documents within this year range.", nil),
            (p, "personAnalytics.comparison.caption", "Counts the dated documents in which each person is tagged. A document counts once, however often it names them. Undated documents cannot be placed on the year axis.", nil),
            (g, "personCoMention.node.a11yValue.one", "%1$@ shared document with %2$@", nil),
            (g, "personCoMention.node.a11yValue.many", "%1$@ shared documents with %2$@", nil),
            (g, "personCoMention.info.shared", "\\(shared) shared document\\(shared == 1 ? \"\" : \"s\") with \\(vm.focusName)",
             "\\(grouped(shared)) shared document\\(shared == 1 ? \"\" : \"s\") with \\(focusName)"),
            (g, "personCoMention.empty.title", "No Co-Mentions", nil),
            // The app's reader can index more volumes, which a server's can't.
            (g, "personCoMention.empty.detail",
             "\\(vm.focusName) is not co-mentioned with any other indexed person. Index more volumes, or pick a more frequently tagged focus person.",
             "\\(focusName) is not co-mentioned with any other indexed person. Pick a more frequently tagged focus person."),
            (g, "personCoMention.cap.all.one", "One person shares a document with the focus person. A thicker line means more documents that name both people.", nil),
            (g, "personCoMention.cap.all.many", "These are all %@ people who share a document with the focus person. A thicker line means more documents that name both people.", nil),
            (x, "crossRefAnalytics.export.axis.inDegree", "Ranked by references received", nil),
            (x, "crossRefAnalytics.export.axis.degree", "Grouped by references received", nil),
            (x, "crossRefAnalytics.export.axis.matrix", "Cross-volume citation counts", nil),
            (x, "crossRefAnalytics.export.axis.pageRank", "Ranked by PageRank influence score", nil),
            (x, "crossRefAnalytics.resolvedCaption", "Most-Referenced Documents, References per Document, and Landmark Documents count references from one document to another, in the same volume or a different one.", nil),
            (x, "crossRefAnalytics.unmatchedCaption.one", "They leave out %@ that points to a page, a chapter, or a whole volume, which the app can’t match to one document.", nil),
            (x, "crossRefAnalytics.unmatchedCaption.many", "They leave out %@ that point to a page, a chapter, or a whole volume, which the app can’t match to one document.", nil),
            (x, "crossRefAnalytics.resolvedCaption.matrix", "The heat matrix counts every reference from one volume to another. If you choose years or a scope, each chart counts only the references made by documents in those years and volumes.", nil),
            // The app's reader closes the window and opens it again; the web's page has a button that asks again.
            (x, "crossRefAnalytics.failed",
             "The app couldn’t count these references, because the search index didn’t answer. Close Cross-Reference Analytics and open it again.",
             "The app couldn’t count these references, because the search index didn’t answer. Try again in a moment. If this keeps happening, tell the person who runs this server."),
            (x, "crossRefAnalytics.empty.documents", "The app found no references from one document to another for these years and volumes. Choose other years or another scope.", nil),
            (x, "crossRefAnalytics.landmarks.score.a11y %@", "influence score %@", nil),
            (x, "crossRefAnalytics.ranking.heading", "Most-Referenced Documents", nil),
            (x, "crossRefAnalytics.distribution.heading", "References per Document", nil),
            (x, "crossRefAnalytics.matrix.heading", "Volume Citation Heat Matrix", nil),
            (x, "crossRefAnalytics.landmarks.heading", "Landmark Documents (Influence)", nil),
            (x, "crossRefAnalytics.excludedBrokenCaption.one", "The app also leaves out %@ reference that points to a document, page, or volume it doesn’t have.", nil),
            (x, "crossRefAnalytics.excludedBrokenCaption.many", "The app also leaves out %@ references that point to a document, page, or volume it doesn’t have.", nil),
            (x, "crossRefAnalytics.section.empty.title", "No Data", nil),
            (x, "crossRefAnalytics.ranking.subtitle", "The documents that the editors’ cross-references point to most often. Select one to open it.", nil),
            (x, "crossRefAnalytics.axis.inDegreeValue.one", "%@ reference", nil),
            (x, "crossRefAnalytics.axis.inDegreeValue.many", "%@ references", nil),
            (x, "crossRefAnalytics.distribution.subtitle", "Each bar counts the documents that receive that many references. Documents that receive none aren’t shown. Turn on References made to compare how many references documents make.", nil),
            // The score is computed on the server, not on the reader's device.
            (x, "crossRefAnalytics.landmarks.subtitle",
             "Ranked by a PageRank score computed on this device over the citations the app resolved. These are the documents a reader who follows citations would keep returning to. The score measures position in the citation network, not historical importance. Select one to open it.",
             "Ranked by a PageRank score computed on this server over the citations the app resolved. These are the documents a reader who follows citations would keep returning to. The score measures position in the citation network, not historical importance. Select one to open it."),
            (x, "crossRefAnalytics.matrix.subtitle.one", "Citations between the %@ volume with the most references in and out. Rows cite columns. Darker cells mean more references. Select a volume label to open it.", nil),
            (x, "crossRefAnalytics.matrix.subtitle.many", "Citations between the %@ volumes with the most references in and out. Rows cite columns. Darker cells mean more references. Select a volume label to open it.", nil),
            (x, "crossRefAnalytics.matrix.cell.help.one", "%2$@ → %3$@: %1$@ reference", nil),
            (x, "crossRefAnalytics.matrix.cell.help.many", "%2$@ → %3$@: %1$@ references", nil),
            (x, "crossRefAnalytics.matrix.cell.none", "\\(shortVolumeLabel(source)) → \\(shortVolumeLabel(target)): no references", nil),
            (x, "crossRefAnalytics.matrix.cell.axLabel.one", "%2$@ cites %3$@: %1$@ reference", nil),
            (x, "crossRefAnalytics.matrix.cell.axLabel.many", "%2$@ cites %3$@: %1$@ references", nil),
            (x, "crossRefAnalytics.matrix.cell.axLabel.none",
             "\\(labels.titles[source] ?? source) cites \\(labels.titles[target] ?? target): no references",
             "\\(volumeTitle(source)) cites \\(volumeTitle(target)): no references"),
            (x, "crossRefAnalytics.matrix.empty", "The app found too few references between volumes to draw this. Choose other years or another scope.", nil),
            (x, "crossRefAnalytics.matrix.legend.low", "Fewer", nil),
            (x, "crossRefAnalytics.matrix.legend.high", "More", nil),
            (x, "crossRefAnalytics.matrix.legend.max", "(max \\(matrixMaxCount))", "(max \\(grouped(series.matrixMaxCount)))"),
            (x, "crossRefAnalytics.row.documentPrefix", "Document", nil),
        ]
        var read: [String: String] = [:]
        let servers = try [Self.server(Self.personServer), Self.server(Self.referencesServer)].joined(separator: " ")
        for word in words {
            let app = try read[word.file] ?? Self.app(word.file)
            read[word.file] = app
            #expect(NoteViewParityTests.writes(app, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(servers.contains("appWords(\"\(word.key)\", \"\(word.mirror ?? word.value)\")"), "the server writes \(word.key)")
        }
        // Every word the two files write is one of these.
        let keys = Set(words.map(\.key))
        let written = servers.components(separatedBy: "appWords(\"").dropFirst().compactMap { $0.split(separator: "\"", maxSplits: 1).first.map(String.init) }
        #expect(!written.isEmpty && written.allSatisfy(keys.contains), "\(written.filter { !keys.contains($0) })")
    }

    /// What the browser app mirrors of the app's canvases, line beside line: the co-mention network's layout, discs and
    /// edges, the comparison's cap and matches, its lines, their breaks and their marks, both charts' years, a share's axis,
    /// Values' key, and the heat matrix's shading and legend.
    @Test func theBrowsersRulesAreTheApps() throws {
        let rules = try Self.web("analytics/personReferenceRules.ts")
        let screen = try Self.web("analytics/PersonAnalyticsScreen.tsx")
        let graph = try Self.app(Self.graph)
        let person = try Self.app(Self.person)
        let references = try Self.app(Self.references)
        let pairs: [(app: String, appLine: String, web: String, webLine: String)] = [
            (graph, "let k_s: CGFloat = 0.008 let L0: CGFloat = 150 let k_r: CGFloat = 6_000 let damping: CGFloat = 0.82 let pad: CGFloat = 48",
             rules, "const kS = 0.008; const restLength = 150; const kR = 6_000; const damping = 0.82; const pad = 48;"),
            (graph, "let f = k_s * (d - L0)", rules, "const f = kS * (d - restLength);"),
            (graph, "let f = k_r / (d * d)", rules, "const f = kR / (d * d);"),
            (graph, "v.dx = (v.dx + f.dx) * damping v.dy = (v.dy + f.dy) * damping p.x = max(pad, min(size.width - pad, p.x + v.dx)) p.y = max(pad, min(size.height - pad, p.y + v.dy))",
             rules, "v.dx = (v.dx + f.dx) * damping; v.dy = (v.dy + f.dy) * damping; p.x = Math.max(pad, Math.min(size.width - pad, p.x + v.dx)); p.y = Math.max(pad, Math.min(size.height - pad, p.y + v.dy));"),
            (graph, "let r = min(size.width, size.height) * 0.35", rules, "const r = Math.min(size.width, size.height) * 0.35;"),
            (graph, "let angle = 2 * Double.pi * Double(i) / Double(partnerIds.count)", rules, "const angle = (2 * Math.PI * i) / partners.length;"),
            (graph, "if reduceMotion || ids.count <= 3 {", rules, "if (reducedMotion || ids.length <= 3) return runPhysics(ids, focus, answer.edges, current, size, 300);"),
            (graph, "positions: initial, size: size, iterations: 300)", rules, "current, size, 300)"),
            (graph, "static let layoutSteps = 15", rules, "export const layoutSteps = 15;"),
            (graph, "positions: current, size: size, iterations: 20)", rules, "current = runPhysics(ids, focus, answer.edges, current, size, 20);"),
            (graph, "static let focusRadius: CGFloat = 26", rules, "export const focusRadius = 26;"),
            (graph, "let base = 12 + 10 * (CGFloat(sharedWithFocus(for: rollupId)) / CGFloat(maxSharedWithFocus)) return displayedPartnerId == rollupId ? base + 3 : base",
             rules, "const base = 12 + 10 * (shared / maxShared); return displayed === rollupId ? base + 3 : base;"),
            (graph, "var maxSharedWithFocus: Int { max(1, partners.map(\\.sharedWithFocus).max() ?? 1) }",
             rules, "const maxShared = Math.max(1, ...partners.map((node) => node.sharedWithFocus));"),
            (graph, "with: .color(color.opacity(0.2 + weight * 0.5)), lineWidth: 0.5 + weight * 3.5)", rules, "return { width: 0.5 + weight * 3.5, opacity: 0.2 + weight * 0.5 };"),
            (graph, "weight: CGFloat(edge.sharedDocuments) / maxWeight)", rules, "const weight = sharedDocuments / maxWeight;"),
            (person, "private static let maxComparisonPeople = 5", rules, "export const maxComparisonPeople = 5;"),
            (person, "ForEach(searchResults.prefix(6))", rules, "export const shownMatches = 6;"),
            (person, "let idx = selectedPeople.firstIndex { $0.rollupId == rollupId } ?? 0 return ChartSeriesPalette.color(at: idx)",
             rules, "const index = Math.max(0, people.findIndex((person) => person.rollupId === rollupId));"),
            // The lines: everyone's by its stretches, the marks a shape each, both charts over the server's years, and a share's
            // axis, which writes its numbers in full (`AnalyticsChartTables.axisShare`, FRUS-Explorer#2338).
            (person, "private static let symbols: [BasicChartSymbolShape] = [.circle, .square, .triangle, .diamond, .pentagon]",
             rules, "export const personShapes = ['circle', 'square', 'triangle-up', 'diamond', 'M0,-1L0.951,-0.309L0.588,0.809L-0.588,0.809L-0.951,-0.309Z'];"),
            (person, "range: selectedPeople.indices.map { Self.symbols[$0 % Self.symbols.count] })",
             rules, "scale: { domain: names, range: names.map((_, index) => personShapes[index % personShapes.length]) },"),
            (person, "ForEach(trajectoryLines) { entry in LineMark(", rules, "data: { values: comparison.lines.map(plotted) }, mark: { type: 'line' },"),
            (person, "series: .value(String(localized: \"analytics.chart.line.stretch\", defaultValue: \"Stretch\"), entry.stretch)",
             rules, "encoding: { detail: { field: 'stretch', type: 'nominal' } },"),
            (person, "ForEach(trajectoryPoints) { point in PointMark(", rules, "data: { values: comparison.points.map(plotted) }, mark: { type: 'point',"),
            (person, ".chartXScale(domain: chartYears)", rules, "scale: { domain: [answer.chartYears.start, answer.chartYears.end], nice: false },"),
            (person, #"if isNormalized, let share = value.as(Double.self) { Text(verbatim: "\(AnalyticsChartTables.axisShare(share * 100))%")"#,
             rules, "axis: percent ? shareAxis : { format: ',d', tickMinStep: 1 },"),
            (references, "let opacity = 0.15 + 0.80 * ratio", rules, "return 0.15 + 0.8 * (count / maxCount);"),
            (references, "guard count > 0, matrixMaxCount > 0 else { return Color.secondary.opacity(0.06) }", rules, "shade: shaded ? heatOpacity(count, matrix.maxCount) : diagonal ? 0.18 : 0.06,"),
            (references, "ForEach([0.15, 0.35, 0.55, 0.75, 0.95], id: \\.self)", rules, "export const heatLegendSteps = [0.15, 0.35, 0.55, 0.75, 0.95];"),
            (references, "private static let matrixCellSize: CGFloat = 34", rules, "const size = counts ? 44 : 34;"),
            (references, "let cellSize: CGFloat = 44", rules, "const size = counts ? 44 : 34;"),
        ]
        for pair in pairs {
            #expect(pair.app.contains(NoteViewParityTests.flattened(pair.appLine)), "the app holds \(pair.appLine)")
            #expect(pair.web.contains(NoteViewParityTests.flattened(pair.webLine)), "the web holds \(pair.webLine)")
        }
        #expect(try Self.kit("FRUSCoreKit/Analytics/PersonAnalyticsMath.swift").contains("public static let storageKey = \"frus.personAnalytics.normalizationMode\""))
        #expect(screen.contains("const valuesKey = 'frus.personAnalytics.normalizationMode';"))
        // A share's axis, which Corpus Analytics' chart takes too: one to three figures, with no zeros after the last.
        #expect(try Self.kit("FRUSCoreKit/Analytics/Export/AnalyticsChartTables.swift").contains(
            "public static func axisShare(_ share: Double, locale: Locale = .autoupdatingCurrent) -> String { share.formatted(.number.precision(.significantDigits(1...3)).locale(locale)) }"))
        #expect(try Self.web("analytics/analyticsRules.ts").contains("export const shareAxis = { labelExpr: \"format(datum.value, '.3~r') + '%'\" };"))
    }

    /// The app's words the browser app takes, each where the app's source writes it, and in copy.ts's block.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let (p, g, x) = (Self.person, Self.graph, Self.references)
        let math = "../FRUSCoreKit/Analytics/PersonAnalyticsMath.swift"
        let tables = "../FRUSCoreKit/Analytics/Export/AnalyticsChartTables.swift"
        let boot = "App/BootPlaceholderView.swift"
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            (p, "personAnalytics.title", "Person Analytics", "personAnalytics", "title"),
            // With no index to read, the app's words while it prepares one; the server's own sentence, which says why, is under
            // them here.
            (boot, "boot.preparingIndex", "Preparing your index…", "personAnalytics", "preparing"),
            (p, "personAnalytics.mode.picker", "Mode", "personAnalytics", "mode"),
            (p, "personAnalytics.mode.help", "Show charts of people over time, or a network of people named in the same documents.", "personAnalytics", "modeHelp"),
            (p, "personAnalytics.mode.trends", "Trends", "personAnalytics", "trends"),
            (p, "personAnalytics.mode.network", "Network", "personAnalytics", "network"),
            (p, "personAnalytics.axis.person", "Person", "personAnalytics", "person"),
            (p, "personAnalytics.axis.mentions", "Documents", "personAnalytics", "documents"),
            (p, "personAnalytics.row.findMentions", "Find all mentions", "personAnalytics", "findMentions"),
            (p, "personAnalytics.search.placeholder", "Add a person to compare…", "personAnalytics", "addPlaceholder"),
            (p, "personAnalytics.decade.toggle", "By decade", "personAnalytics", "byDecade"),
            (p, "personAnalytics.decade.help", "Show decades instead of years.", "personAnalytics", "byDecadeHelp"),
            (p, "personAnalytics.normalize.picker", "Values", "personAnalytics", "values"),
            (p, "personAnalytics.normalize.help", "Plot how many dated documents tag each person, or each person’s share of all dated documents in that period — so a growing corpus doesn’t masquerade as a rising person.", "personAnalytics", "valuesHelp"),
            (math, "personAnalytics.normalize.raw", "Raw count", "personAnalytics", "raw"),
            (math, "personAnalytics.normalize.percent", "% of documents", "personAnalytics", "percent"),
            (p, "personAnalytics.export.relationship", "Export relationship CSV", "personAnalytics", "exportRelationship"),
            (p, "personAnalytics.export.relationship.help", "Save the number of documents that name both people, with how they were counted.", "personAnalytics", "exportRelationshipHelp"),
            (p, "personAnalytics.network.focusLabel", "Focus:", "personAnalytics", "focusLabel"),
            (p, "personAnalytics.network.focusNone", "None", "personAnalytics", "focusNone"),
            (p, "personAnalytics.network.searchPlaceholder", "Set focus person…", "personAnalytics", "focusPlaceholder"),
            (p, "personAnalytics.network.noFocus.title", "Pick a Focus Person", "personAnalytics", "noFocusTitle"),
            (p, "personAnalytics.network.noFocus.detail", "Search for a person above to center the network on them.", "personAnalytics", "noFocusDetail"),
            (p, "personAnalytics.axis.coMentions", "Shared documents", "personAnalytics", "sharedDocuments"),
            (g, "personCoMention.loading", "Loading co-mention network…", "personAnalytics", "loadingNetwork"),
            (g, "personCoMention.error.title", "The Graph Didn’t Load", "personAnalytics", "graphError"),
            (g, "personCoMention.resetView", "Reset View", "personAnalytics", "resetView"),
            (g, "personCoMention.back", "Back", "personAnalytics", "back"),
            (g, "personCoMention.info.explore", "Explore connections", "personAnalytics", "explore"),
            (g, "personCoMention.info.openSearch", "Open in Search", "personAnalytics", "openInSearch"),
            (g, "personCoMention.dock.empty", "Select a person to see their shared documents and connections.", "personAnalytics", "dockEmpty"),
            (g, "personCoMention.legend.focus", "Focus person", "personAnalytics", "legendFocus"),
            (g, "personCoMention.legend.partner", "Co-mentioned (size = shared documents)", "personAnalytics", "legendPartner"),
            (x, "crossRefAnalytics.title", "Cross-Reference Analytics", "crossReferenceAnalytics", "title"),
            (boot, "boot.preparingIndex", "Preparing your index…", "crossReferenceAnalytics", "preparing"),
            (x, "crossRefAnalytics.outDegree.toggle", "References made", "crossReferenceAnalytics", "outDegree"),
            (x, "crossRefAnalytics.outDegree.help", "Show how many references documents make, beside how many they receive.", "crossReferenceAnalytics", "outDegreeHelp"),
            (x, "crossRefAnalytics.axis.degree", "References", "crossReferenceAnalytics", "degree"),
            (x, "crossRefAnalytics.axis.documentCount", "Documents", "crossReferenceAnalytics", "documents"),
            (x, "crossRefAnalytics.axis.series", "Direction", "crossReferenceAnalytics", "direction"),
            (x, "crossRefAnalytics.series.inDegree", "References received", "crossReferenceAnalytics", "inDegreeSeries"),
            (x, "crossRefAnalytics.series.outDegree", "References made", "crossReferenceAnalytics", "outDegreeSeries"),
            (x, "crossRefAnalytics.axis.document", "Document", "crossReferenceAnalytics", "document"),
            (x, "crossRefAnalytics.axis.inDegree", "References received", "crossReferenceAnalytics", "referencesReceived"),
            (x, "crossRefAnalytics.matrix.table", "View as table", "crossReferenceAnalytics", "viewAsTable"),
            (tables, "analytics.export.column.citingVolume", "Citing volume", "crossReferenceAnalytics", "citing"),
            (tables, "analytics.export.column.citedVolume", "Cited volume", "crossReferenceAnalytics", "cited"),
            (tables, "analytics.export.column.references", "References", "crossReferenceAnalytics", "references"),
            ("App/MainWindowView.swift", "mainwindow.tools.personAnalytics", "Person Analytics", "app", "personAnalytics"),
            ("App/MainWindowView.swift", "mainwindow.tools.crossRefAnalytics", "Cross-Reference Analytics", "app", "crossReferenceAnalytics"),
        ]
        var read: [String: String] = [:]
        for word in words {
            let app = try read[word.file] ?? Self.app(word.file)
            read[word.file] = app
            #expect(NoteViewParityTests.writes(app, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            let block = try NoteViewParityTests.block(word.block, of: copy)
            #expect(block.contains("\(word.web): '\(word.value)'"), "copy.ts's \(word.block) block has \(word.web): \(word.value)")
        }
        // The chip's remove button, whose words name the person.
        #expect(NoteViewParityTests.writes(try Self.app(p), "personAnalytics.chip.remove.a11y", "Remove \\(person.canonicalName) from comparison"))
        #expect(try NoteViewParityTests.block("personAnalytics", of: copy).contains("removeFromComparison: (name: string) => `Remove ${name} from comparison`"))
    }
}
