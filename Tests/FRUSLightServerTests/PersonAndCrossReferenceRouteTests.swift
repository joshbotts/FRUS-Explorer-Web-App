// Person and Cross-Reference Analytics' routes (PLAN's S24g), over the synthetic export: what a request may ask and what
// is refused, the exports' attachments and the figures' plates, the references that name no one document, and the answers
// while no index is served; and, over values, the rules the fixtures cannot reach: a person's line at zero and broken, a
// decade counted whole, one document in the singular, the captions of the references left out at any count, the series
// kept once per index, and the heat matrix's column codes. The series themselves are held to the kit's over the fixture
// index in `PersonAndCrossReferenceParityTests`.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Logging
import Testing

@testable import FRUSLightAPI

@Suite struct PersonAndCrossReferenceRouteTests {
    @Test func theRequestsAndRefusals() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let people = try decode(PersonAnalyticsAnswer.self, try await client.execute(uri: "/api/v1/analytics/people", method: .get))
            #expect(people.years.start == 1861 && !people.years.isCustom && people.scope.label == "All indexed volumes")
            #expect(people.ranking.heading == "Most-Mentioned People" && people.comparison.people.isEmpty && people.relationship == nil)
            #expect(people.ranking.subtitle.contains("1861–\(people.years.end)."), "\(people.ranking.subtitle)")
            #expect(people.chartYears == .init(start: 1861, end: people.years.end) && people.comparison.lines.isEmpty)
            #expect(people.comparison.prompt.hasPrefix("Add up to 5 people") && people.comparison.table.rows.isEmpty)
            if let first = people.ranking.rows.first {
                let one = try decode(PersonAnalyticsAnswer.self, try await client.execute(
                    uri: "/api/v1/analytics/people?people=\(first.rollupId)&decade=true&values=percentOfDocuments", method: .get))
                #expect(one.comparison.people.map(\.rollupId) == [first.rollupId] && one.comparison.periodLabel == "Decade"
                        && one.comparison.valueAxisLabel == "% of documents")
                let network = try decode(PersonNetworkAnswer.self, try await client.execute(
                    uri: "/api/v1/analytics/people/network?focus=\(first.rollupId)", method: .get))
                #expect(network.focus.rollupId == first.rollupId && network.nodes.first?.isFocus == true)
                let csv = try await client.execute(uri: "/api/v1/analytics/people/export?chart=ranking&timeZone=UTC", method: .get)
                #expect(csv.status == .ok && String(buffer: csv.body).hasPrefix(
                    "#,\"FRUS Explorer — analytics export\"\n#\n#,\"Figure: Most-Mentioned People\"\n"))
                let plate = try decode(AnalyticsPlate.self, try await client.execute(uri: "/api/v1/analytics/people/plate?chart=ranking", method: .get))
                #expect(plate.lines.first?.role == "title" && plate.lines.first?.text == "Most-Mentioned People")
                // Shares by decade in years that cut one: the CSV gives the decades counted, and the figure says it counts them
                // whole, as the page does. With every year asked, and by year, none of the three says so.
                let base = "people=\(first.rollupId)&values=percentOfDocuments&timeZone=UTC"
                for (query, isCut) in [("decade=true&from=1955&to=1961", true), ("decade=true", false), ("decade=false&from=1955&to=1961", false)] {
                    let shares = "\(base)&\(query)"
                    let page = try decode(PersonAnalyticsAnswer.self, try await client.execute(
                        uri: "/api/v1/analytics/people?people=\(first.rollupId)&values=percentOfDocuments&\(query)", method: .get))
                    #expect(page.comparison.notes.contains(Self.wholeDecades("1955–1961")) == isCut && !page.comparison.points.isEmpty, "\(query)")
                    let sharesCSV = String(buffer: try await client.execute(uri: "/api/v1/analytics/people/export?chart=trajectories&\(shares)", method: .get).body)
                    #expect(sharesCSV.contains("Year range: 1955–1961, counted in whole decades (1950–1969)\"\n") == isCut
                            && sharesCSV.contains("whole decades") == isCut, "\(query): \(sharesCSV)")
                    let sharesPlate = try decode(AnalyticsPlate.self, try await client.execute(uri: "/api/v1/analytics/people/plate?chart=trajectories&\(shares)", method: .get))
                    #expect(sharesPlate.lines.first?.text == "Mention Trajectories")
                    #expect(sharesPlate.lines.contains { $0.text.contains("The figure counts whole decades, so it includes years outside 1955–1961.") } == isCut,
                            "\(query): \(sharesPlate.lines)")
                    // The ranking counts the years asked, by decade as by year.
                    let ranking = String(buffer: try await client.execute(uri: "/api/v1/analytics/people/export?chart=ranking&\(shares)", method: .get).body)
                    #expect(ranking.contains("Year range: ") && !ranking.contains("whole decades"), "\(query): \(ranking)")
                }
                let matches = try decode(PersonAnalyticsMatches.self, try await client.execute(
                    uri: "/api/v1/analytics/people/search?q=\(String(first.name.prefix(3)).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")",
                    method: .get))
                #expect(matches.people.count <= 20)
            }
            // A person the index no longer holds, as after a correction renumbers the rollup, is left out and named.
            let gone = try decode(PersonAnalyticsAnswer.self, try await client.execute(uri: "/api/v1/analytics/people?people=999999999", method: .get))
            #expect(gone.comparison.people.isEmpty && gone.comparison.missing == [999999999] && gone.relationship == nil)
            #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/people/export?chart=trajectories&people=999999999", method: .get)) == "NOTHING_TO_EXPORT")
            let blank = try decode(PersonAnalyticsMatches.self, try await client.execute(uri: "/api/v1/analytics/people/search?q=%20", method: .get))
            #expect(blank.people.isEmpty)
            for (path, code) in [
                ("people?people=abc", "INVALID_PARAMETER"), ("people?people=999999999&people=0999999999", "INVALID_PARAMETER"),
                ("people?people=1&people=1", "INVALID_PARAMETER"), ("people?people=1&people=01", "INVALID_PARAMETER"),
                ("people/export?chart=ranking&people=1&people=01", "INVALID_PARAMETER"), ("people/network?focus=01", "INVALID_PARAMETER"),
                ("people?people=1&people=2&people=3&people=4&people=5&people=6", "INVALID_PARAMETER"),
                ("people?values=percent", "INVALID_PARAMETER"), ("people?decade=yes", "INVALID_PARAMETER"),
                ("people?from=1950&to=1900", "INVALID_PARAMETER"), ("people?to=2999", "INVALID_PARAMETER"),
                ("people?volume=frus1800nowhere", "VOLUME_NOT_FOUND"), ("people?term=x", "UNKNOWN_PARAMETER"),
                ("people/search?q=\(String(repeating: "a", count: 201))", "INVALID_PARAMETER"),
                ("people/network", "INVALID_PARAMETER"), ("people/network?focus=999999999", "PERSON_NOT_FOUND"),
                ("people/network?focus=1&from=1900", "UNKNOWN_PARAMETER"),
                ("people/export?chart=pie", "INVALID_PARAMETER"), ("people/export?chart=trajectories", "NOTHING_TO_EXPORT"),
                ("people/export?chart=relationship", "NOTHING_TO_EXPORT"), ("people/plate?chart=relationship", "NOTHING_TO_EXPORT"),
                ("people/export?timeZone=Mars/Olympus", "INVALID_PARAMETER"),
                ("cross-references?outDegree=maybe", "INVALID_PARAMETER"), ("cross-references?from=1950&to=1900", "INVALID_PARAMETER"),
                ("cross-references?people=1", "UNKNOWN_PARAMETER"), ("cross-references/plate?chart=landmarks", "NOTHING_TO_EXPORT"),
                ("cross-references/export?chart=pie", "INVALID_PARAMETER"),
            ] {
                #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/\(path)", method: .get)) == code, "\(path)")
            }

            let references = try decode(CrossReferenceAnalyticsAnswer.self, try await client.execute(
                uri: "/api/v1/analytics/cross-references?outDegree=true", method: .get))
            #expect(references.scope.label == "All indexed volumes" && !references.years.isCustom && references.emptyTitle == "No Data")
            #expect(references.distribution.showsOutDegree && references.resolvedCaption.hasPrefix(
                "Most-Referenced Documents, References per Document, and Landmark Documents count references from one document to another"))
            #expect((references.excludedBrokenCaption != nil) == (references.excludedBrokenCount > 0))
            #expect(references.matrix.subtitle.hasPrefix("Citations between the 15 volumes"))
            if !references.ranking.rows.isEmpty {
                let csv = try await client.execute(uri: "/api/v1/analytics/cross-references/export?chart=ranking&timeZone=UTC", method: .get)
                #expect(csv.status == .ok && csv.headers[.contentDisposition]?.contains("FRUS-Analytics-Most-Referenced-Documents-") == true)
                #expect(String(buffer: csv.body).contains("cross-reference"), "the method block says the exclusion")
            }
        }
        // No index served yet: each route says so, as the other analytics routes do.
        let waiting = try await UserDataFixture()
        defer { withExtendedLifetime(waiting) {} }
        try await waiting.app.test(.router) { client in
            for uri in ["/api/v1/analytics/people", "/api/v1/analytics/people/network?focus=1", "/api/v1/analytics/people/search?q=a",
                        "/api/v1/analytics/cross-references"] {
                let response = try await client.execute(uri: uri, method: .get)
                #expect(response.status == .serviceUnavailable && problemCode(response) == "INDEX_NOT_READY", "\(uri)")
            }
        }
    }

    /// The note under a chart by decade whose years cut one.
    static func wholeDecades(_ years: String) -> String {
        "By decade, this chart counts whole decades, so it includes years outside \(years)."
    }
    /// The note under a chart of people whose years start before 1952.
    static let sparseTagging = "The editors tagged people in few volumes for the years before 1952, so people from those years are missing or undercounted."

    /// Person Analytics over values: the people ranked, the documents that name each person compared, by year, all the dated
    /// documents, and the years with one in a volume that tags people.
    static func people(_ years: ClosedRange<Int>, byDecade: Bool = false, share: Bool = false,
                       ranking: [PersonMentionRanking] = [], documents: [Int: [Int: Int]] = [:], dated: [Int: Int] = [:],
                       tagged: Set<Int> = [], together: [Int: Int] = [:]) -> PersonAnalyticsAnswer {
        let ask = PersonAnalyticsAsk(
            start: years.lowerBound, end: years.upperBound, scope: .wholeCorpus,
            people: documents.keys.sorted().map { .init(rollupId: $0, name: "Person \($0)") },
            byDecade: byDecade, normalization: share ? .percentOfDocuments : .raw)
        return PersonAnalyticsView(ask: ask, corpusMaxYear: 1992, ranking: ranking, mentioningDocs: documents, datedTotals: dated,
                                   taggedYears: tagged, relationshipTimeline: together).answer()
    }

    /// A person's line comes down to zero in a year whose documents name someone else, and breaks over the years no volume
    /// that tags people has a document of; its marks stand only where a document names the person.
    @Test func aPersonsLineComesToZeroAndBreaks() {
        let answer = Self.people(1955...1980, documents: [7: [1960: 3, 1963: 1, 1975: 2, 1985: 9], 8: [1974: 4]],
                                 dated: [1960: 4, 1961: 5, 1962: 5, 1963: 2, 1968: 6, 1973: 6, 1974: 8, 1975: 8, 1985: 9],
                                 tagged: [1960, 1961, 1962, 1963, 1973, 1974, 1975, 1985])
        #expect(answer.comparison.points.map { "\($0.rollupId) \($0.period) \($0.value)" } == ["7 1960 3.0", "7 1963 1.0", "7 1975 2.0", "8 1974 4.0"])
        #expect(answer.comparison.lines.map { "\($0.stretch) \($0.period) \($0.value)" } == [
            "7/0 1960 3.0", "7/0 1961 0.0", "7/0 1962 0.0", "7/0 1963 1.0", "7/1 1973 0.0", "7/1 1974 0.0", "7/1 1975 2.0",
            // The other's line stands at zero from end to end of the first stretch, and 1968, whose documents no one tagged,
            // is in neither.
            "8/0 1960 0.0", "8/0 1963 0.0", "8/1 1973 0.0", "8/1 1974 4.0", "8/1 1975 0.0",
        ])
        #expect(answer.comparison.lines.allSatisfy { $0.name == "Person \($0.rollupId)" })
        #expect(answer.chartYears == .init(start: 1955, end: 1980) && answer.comparison.notes.isEmpty && answer.comparison.empty == nil)
        // A share is of all of a year's dated documents, those no one tagged too, and its zeros and breaks are the counts'.
        let shares = Self.people(1955...1980, share: true, documents: [7: [1960: 3, 1975: 2]],
                                 dated: [1960: 4, 1961: 5, 1975: 8], tagged: [1960, 1961, 1975])
        #expect(shares.comparison.lines.map { "\($0.stretch) \($0.period) \($0.value)" } == ["7/0 1960 0.75", "7/0 1961 0.0", "7/1 1975 0.25"])
        // No one named in the years asked: no marks, the empty state's words, and nothing said under them.
        let none = Self.people(1945...1958, byDecade: true, documents: [7: [1960: 3]], dated: [1956: 1], tagged: [1956, 1960])
        #expect(none.comparison.points.isEmpty && none.comparison.empty != nil && none.comparison.notes.isEmpty)
    }

    /// By decade every count is of the whole decade, both sides of a share too, where the years asked start or end partway
    /// through one; and the charts then say so, over an axis with room for the first and the last mark.
    @Test func aDecadeCountsWhole() {
        let documents = [7: [1951: 1, 1958: 1, 1960: 3, 1968: 1, 1972: 5]]
        let dated = [1951: 1, 1958: 99, 1960: 6, 1968: 2, 1972: 5]
        let counts = Self.people(1955...1961, byDecade: true, documents: documents, dated: dated, tagged: Set(dated.keys))
        #expect(counts.comparison.points.map { "\($0.period) \($0.value)" } == ["1950 2.0", "1960 4.0"])
        #expect(counts.chartYears == .init(start: 1945, end: 1965))
        #expect(counts.comparison.notes == [Self.wholeDecades("1955–1961")])
        #expect(counts.comparison.table.columns.dropFirst(2).first == "Decade")
        #expect(counts.comparison.table.rows.map { Array($0.dropFirst(2)) } == [["1950", "2", "100", "2"], ["1960", "4", "8", "4"]],
                "\(counts.comparison.table)")
        // The decade's documents that name the person over the decade's dated documents, not the average of its years' shares,
        // which 1951's one document would bring past a half.
        let shares = Self.people(1955...1961, byDecade: true, share: true, documents: documents, dated: dated, tagged: Set(dated.keys))
        #expect(shares.comparison.points.map { "\($0.period) \($0.value)" } == ["1950 0.02", "1960 0.5"])
        // By year the years asked are the years counted; and whole decades, and every year, need no note.
        let byYear = Self.people(1955...1961, documents: documents, dated: dated, tagged: Set(dated.keys))
        #expect(byYear.comparison.points.map(\.period) == [1958, 1960] && byYear.comparison.notes.isEmpty)
        #expect(byYear.chartYears == .init(start: 1955, end: 1961))
        #expect(Self.people(1960...1969, byDecade: true, documents: documents, dated: dated, tagged: Set(dated.keys)).comparison.notes.isEmpty)
        #expect(Self.people(1861...1992, byDecade: true, documents: documents, dated: dated, tagged: Set(dated.keys)).comparison.notes == [Self.sparseTagging])
        // The two of a relationship are counted in the same decades, and its chart says the same.
        let pair = Self.people(1955...1961, byDecade: true, documents: documents.merging([8: [1951: 1]]) { first, _ in first }, dated: dated,
                               tagged: Set(dated.keys), together: [1951: 1, 1958: 2, 1960: 1, 1972: 4])
        #expect(pair.relationship?.points.map { "\($0.period) \($0.coMentions)" } == ["1950 3", "1960 1"])
        #expect(pair.relationship?.notes == [Self.wholeDecades("1955–1961")])
        let apart = Self.people(1955...1961, byDecade: true, documents: [7: [1958: 1], 8: [1958: 1]], dated: dated, tagged: [1958])
        #expect(apart.relationship?.notes == [] && apart.relationship?.empty != nil)
    }

    /// The ranking counts documents, one in the singular and more grouped; and it says that few volumes tag people wherever
    /// the years start before 1952, but not over its empty state, whose words say it.
    @Test func theRankingCountsDocuments() {
        let ranking = [PersonMentionRanking(rollupId: 7, canonicalName: "Person 7", mentionCount: 1_234),
                       PersonMentionRanking(rollupId: 8, canonicalName: "Person 8", mentionCount: 1)]
        let answer = Self.people(1951...1961, ranking: ranking)
        #expect(answer.ranking.rows.map(\.documents) == [1_234, 1])
        #expect(answer.ranking.rows.map(\.documentsLabel) == ["1,234 documents", "1 document"])
        #expect(answer.ranking.table.columns.last == "Dated documents that name the person" && answer.ranking.table.rows.map(\.last) == ["1234", "1"],
                "\(answer.ranking.table)")
        #expect(answer.ranking.notes == [Self.sparseTagging])
        #expect(Self.people(1952...1961, ranking: ranking).ranking.notes.isEmpty)
        // A decade is no part of the ranking: it counts the years asked, and says nothing of whole decades.
        #expect(Self.people(1955...1961, byDecade: true, ranking: ranking).ranking.notes.isEmpty)
        let empty = Self.people(1861...1870)
        #expect(empty.ranking.notes.isEmpty && empty.ranking.empty?.detail.contains("The editors tagged people in few volumes for the years before 1952.") == true,
                "\(String(describing: empty.ranking.empty))")
    }

    /// References of every kind over the synthetic export: two from one document to another, three that name no one
    /// document, a page's, a chapter's and a whole volume's, and one to a document its volume doesn't hold.
    static let references = """
        INSERT INTO cross_references (source_volume_id, source_document_id, target_volume_id, target_document_id, is_broken)
        VALUES ('frus1961-63v06', 'd1', 'frus1961-63v06', 'd2', 0), ('frus1961-63v06', 'd1', 'frus1961-63v06', 'pg_5', 0),
               ('frus1961-63v06', 'd2', 'frus1961-63v06', 'ch3', 0), ('frus1961-63v06', 'd2', 'frus1955-57v24', '', 0),
               ('frus1961-63v06', 'd2', 'frus1955-57v24', 'd9999', 1), ('frus1894Nicaragua', 'd1', 'frus1961-63v06', 'd1', 0);
        """

    /// The charts of documents leave out the references that name no one document, and the page, the CSV and the figure each
    /// say how many of the years and the scope; the matrix counts those from one volume to another. A row says where its
    /// document is.
    @Test func theReferencesToNoOneDocumentAreSaid() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.references)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let base = "/api/v1/analytics/cross-references"
            let every = try decode(CrossReferenceAnalyticsAnswer.self, try await client.execute(uri: base, method: .get))
            #expect(every.unmatchedCount == 3 && every.excludedBrokenCount == 1)
            #expect(every.resolvedCaption.contains("in the same volume or a different one. They leave out 3 that point to a page, a chapter, or a whole volume, which the app can’t match to one document. The heat matrix counts every reference from one volume to another."),
                    "\(every.resolvedCaption)")
            #expect(every.ranking.rows.map { "\($0.document.place): \($0.valueLabel)" } == [
                "FRUS, 1961–1963, vol. VI · Document 1: 1 reference", "FRUS, 1961–1963, vol. VI · Document 2: 1 reference",
            ])
            #expect(every.landmarks.rows.allSatisfy { $0.document.place.hasPrefix("FRUS, ") && $0.scoreLabel.hasPrefix("influence score 0.") },
                    "\(every.landmarks.rows)")
            #expect(every.matrix.table.rows.count == 2, "\(every.matrix.table)")
            // 1894's one reference is to a document, so nothing is said.
            let one = try decode(CrossReferenceAnalyticsAnswer.self, try await client.execute(uri: "\(base)?from=1890&to=1900", method: .get))
            #expect(one.unmatchedCount == 0 && one.excludedBrokenCaption == nil && !one.resolvedCaption.contains("They leave out"), "\(one.resolvedCaption)")
            // And a scope's are those its volumes make.
            let scoped = try decode(CrossReferenceAnalyticsAnswer.self, try await client.execute(uri: "\(base)?volume=frus1894Nicaragua", method: .get))
            #expect(scoped.unmatchedCount == 0 && scoped.ranking.rows.map(\.document.documentId) == ["d1"], "\(scoped.ranking.rows)")

            func csv(_ query: String) async throws -> String {
                String(buffer: try await client.execute(uri: "\(base)/export?timeZone=UTC&\(query)", method: .get).body)
            }
            let leftOut = "It leaves out 3 that point to a page, a chapter, or a whole volume, which FRUS Explorer could not match to one document."
            for chart in ["ranking", "distribution", "landmarks"] {
                let text = try await csv("chart=\(chart)")
                #expect(text.contains("Population: this table counts references from one document to another, in the same volume or a different one. \(leftOut)\"\n"),
                        "\(chart): \(text)")
                // Until the years are narrowed the counts take in every document, so the file names no years.
                #expect(text.contains("Year range: every year, and documents with no date\"\n"), "\(chart): \(text)")
            }
            let matrix = try await csv("chart=matrix")
            #expect(matrix.contains("Population: this table counts every reference from one volume to another, and leaves out references within a volume.\"\n")
                    && !matrix.contains("It leaves out"), "\(matrix)")
            let narrowed = try await csv("chart=ranking&from=1960&to=1961")
            #expect(narrowed.contains("Year range: 1960–1961\"\n") && narrowed.contains(leftOut), "\(narrowed)")

            func plate(_ query: String) async throws -> String {
                try decode(AnalyticsPlate.self, try await client.execute(uri: "\(base)/plate?timeZone=UTC&\(query)", method: .get))
                    .lines.map(\.text).joined(separator: "\n")
            }
            let dated = "A reference counts when the document that makes it is dated within the years shown."
            let figure = try await plate("chart=ranking")
            #expect(figure.contains("The figure leaves out 1 reference that points to a document, page, or volume these volumes do not hold. It also leaves out 3 that point to a page, a chapter, or a whole volume, not to one document."),
                    "\(figure)")
            #expect(!figure.contains(dated) && !figure.contains("1861–"), "\(figure)")
            let narrowedFigure = try await plate("chart=ranking&from=1960&to=1961")
            #expect(narrowedFigure.contains(dated) && narrowedFigure.contains("1960–1961"), "\(narrowedFigure)")
        }
    }

    /// A chart whose read of the index fails says so in its own place, and its files say why there are none; the others are
    /// drawn (PLAN's S42b). Here the rows' titles can't be read, which the ranking and the landmarks have and the others don't.
    /// Such an answer isn't kept, so the next request reads the index again.
    @Test func eachChartSaysItsOwnError() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.references
                                                + " ALTER TABLE document_cache RENAME COLUMN is_editorial_note TO is_editorial_note_away;")
        defer { withExtendedLifetime(fixture) {} }
        let words = "The app couldn’t count these references, because the search index didn’t answer. Try again in a moment. If this keeps happening, tell the person who runs this server."
        try await fixture.app.test(.router) { client in
            let base = "/api/v1/analytics/cross-references"
            let answer = try decode(CrossReferenceAnalyticsAnswer.self, try await client.execute(uri: "\(base)?outDegree=true", method: .get))
            #expect(answer.ranking.failed && answer.ranking.empty == words && answer.ranking.rows.isEmpty)
            #expect(answer.landmarks.failed && answer.landmarks.empty == words && answer.landmarks.rows.isEmpty)
            #expect(!answer.distribution.failed && answer.distribution.empty == nil && !answer.distribution.outDegree.isEmpty)
            #expect(!answer.matrix.failed && answer.matrix.empty == nil && answer.matrix.table.rows.count == 2)
            #expect(answer.unmatchedCount == 3 && answer.excludedBrokenCount == 1, "what the charts leave out is said all the same")
            for (chart, file) in [("ranking", "export"), ("landmarks", "export"), ("ranking", "plate")] {
                let refused = try problem(try await client.execute(uri: "\(base)/\(file)?chart=\(chart)&timeZone=UTC", method: .get), .internalServerError)
                #expect(refused.code == "REFERENCES_UNREAD" && refused.detail == words, "\(chart) \(file)")
            }
            for chart in ["distribution", "matrix"] {
                #expect(try await client.execute(uri: "\(base)/export?chart=\(chart)&timeZone=UTC", method: .get).status == .ok, "\(chart)")
            }
        }
        let server = fixture.server
        let served = try await ServedIndexProvider(state: server.state, resources: server.resources,
                                                   volumesDirectory: server.reader.volumesDirectory).served()
        let read = try await CrossReferenceAnalyticsRoutes.series(CrossReferenceSeriesKey(), served: served, resources: server.resources,
                                                                  logger: Logger(label: "test"))
        #expect(read.failed == [.ranking, .landmarks])
        #expect(await served.crossReferenceAnalytics.count == 0)
    }

    /// Every chart has words of its own for a read that failed, before those for a chart with nothing to draw, and only it.
    @Test(arguments: CrossReferenceAnalyticsChart.allCases) func aFailedChartIsNotAnEmptyOne(_ chart: CrossReferenceAnalyticsChart) throws {
        let series = CrossReferenceSeries(excludedBrokenCount: 0, unmatchedCount: 0, ranking: [], distribution: [], outDistribution: [],
                                          matrixVolumes: [], matrixCells: [], matrixMaxCount: 0, landmarks: [], failed: [chart])
        let answer = CrossReferenceAnalyticsView(ask: CrossReferenceAnalyticsAsk(start: 1861, end: 1992, scope: .wholeCorpus, showOutDegree: false),
                                                 series: series, resources: try TestResources.value()).answer(corpusMaxYear: 1992)
        let said: [CrossReferenceAnalyticsChart: (failed: Bool, words: String?)] = [
            .ranking: (answer.ranking.failed, answer.ranking.empty), .distribution: (answer.distribution.failed, answer.distribution.empty),
            .matrix: (answer.matrix.failed, answer.matrix.empty), .landmarks: (answer.landmarks.failed, answer.landmarks.empty),
        ]
        for (each, (failed, words)) in said {
            #expect(failed == (each == chart), "\(each)")
            let text = try #require(words)
            #expect((text == CrossReferenceAnalyticsView.failedReadText) == (each == chart), "\(each): \(text)")
        }
    }

    /// The references left out are said on the page when there are any, the broken ones and those that name no one document,
    /// one in the singular and more grouped; the export's statement always counts the broken ones, "none" being a fact a
    /// reader needs, and those that name no one document when there are any.
    @Test func theExcludedReferencesAreSaid() throws {
        let resources = try TestResources.value()
        let ask = CrossReferenceAnalyticsAsk(start: 1861, end: 1992, scope: .wholeCorpus, showOutDegree: false)
        func answer(_ excluded: Int, unmatched: Int = 0) -> CrossReferenceAnalyticsAnswer {
            let series = CrossReferenceSeries(excludedBrokenCount: excluded, unmatchedCount: unmatched, ranking: [], distribution: [],
                                              outDistribution: [], matrixVolumes: [], matrixCells: [], matrixMaxCount: 0, landmarks: [])
            return CrossReferenceAnalyticsView(ask: ask, series: series, resources: resources).answer(corpusMaxYear: 1992)
        }
        func statement(excluded: Int, unmatched: Int) -> AnalyticsProvenance {
            CrossReferenceAnalyticsView.crossRefProvenance(
                figureTitle: "Most-Referenced Documents", axisLabel: "Ranked by references received", counting: .documents(unmatched: unmatched),
                extra: [], figure: nil, excludedBrokenCount: excluded, scopeLabel: nil,
                indexedVolumes: resources.indexedVolumes(["frus1894Nicaragua", "frus1961-63v06", "frus1969-76ve09p1"]),
                yearRange: nil, timeZone: TimeZone(secondsFromGMT: 0)!, date: Date())
        }
        #expect(answer(0).excludedBrokenCaption == nil)
        #expect(answer(1).excludedBrokenCaption == "The app also leaves out 1 reference that points to a document, page, or volume it doesn’t have.")
        #expect(answer(1_234).excludedBrokenCaption == "The app also leaves out 1,234 references that point to a document, page, or volume it doesn’t have.")
        let counted = "Most-Referenced Documents, References per Document, and Landmark Documents count references from one document to another, in the same volume or a different one."
        let rest = "The heat matrix counts every reference from one volume to another. If you choose years or a scope, each chart counts only the references made by documents in those years and volumes."
        #expect(answer(0).resolvedCaption == "\(counted) \(rest)")
        #expect(answer(1).resolvedCaption == answer(0).resolvedCaption, "the broken ones are said in their own line")
        #expect(answer(0, unmatched: 1).resolvedCaption
                == "\(counted) They leave out 1 that points to a page, a chapter, or a whole volume, which the app can’t match to one document. \(rest)")
        #expect(answer(0, unmatched: 1_234).resolvedCaption
                == "\(counted) They leave out 1,234 that point to a page, a chapter, or a whole volume, which the app can’t match to one document. \(rest)")
        #expect(answer(0, unmatched: 1_234).unmatchedCount == 1_234 && answer(0, unmatched: 1_234).excludedBrokenCaption == nil)
        let empty = answer(0)
        let nothing = "The app found no references from one document to another for these years and volumes. Choose other years or another scope."
        #expect(empty.ranking.empty == nothing && empty.distribution.empty == nothing && empty.landmarks.empty == nothing && empty.matrix.empty != nil)
        for (excluded, sentence) in [
            // The kit's sentences since 1.1's copy pass (FRUS-Explorer#2205).
            (0, "Unresolvable references: 0 cross-references in the printed volumes are left out, because they point to a document, page, or volume these volumes do not hold."),
            (1, "Unresolvable references: 1 cross-reference in the printed volumes is left out, because it points to a document, page, or volume these volumes do not hold."),
            (1_234, "Unresolvable references: 1,234 cross-references in the printed volumes are left out, because they point to a document, page, or volume these volumes do not hold."),
        ] {
            #expect(statement(excluded: excluded, unmatched: 0).extraCaveats.first == sentence)
        }
        let population = "Population: this table counts references from one document to another, in the same volume or a different one."
        for (unmatched, sentence) in [
            (0, population),
            (1, "\(population) It leaves out 1 that points to a page, a chapter, or a whole volume, which FRUS Explorer could not match to one document."),
            (1_234, "\(population) It leaves out 1,234 that point to a page, a chapter, or a whole volume, which FRUS Explorer could not match to one document."),
        ] {
            #expect(statement(excluded: 0, unmatched: unmatched).extraCaveats.dropFirst().first == sentence)
        }
    }

    /// A landmark's score as a screen reader says it, in two figures however small it is.
    @Test func aScoreIsSaidInTwoFigures() {
        #expect([0.0042, 0.004249, 0.25, 0.5, 1].map(CrossReferenceAnalyticsView.spokenScore) == [
            "influence score 0.0042", "influence score 0.0042", "influence score 0.25", "influence score 0.50", "influence score 1.0",
        ])
    }

    /// A series is computed once for its key, however many ask for it at once, and the least recently asked is let go past
    /// the capacity; a computation that fails keeps nothing.
    @Test func theSeriesAreKeptOnce() async throws {
        actor Counter {
            var count = 0
            func next() -> Int { count += 1; return count }
        }
        let counter = Counter()
        let kept = KeptSeries<Int, Int>(capacity: 2)
        let values = try await withThrowingTaskGroup(of: Int.self) { group in
            for _ in 0..<8 {
                group.addTask {
                    try await kept.value(for: 1) {
                        try await Task.sleep(for: .milliseconds(50))
                        return await counter.next()
                    }
                }
            }
            return try await group.reduce(into: [Int]()) { $0.append($1) }
        }
        let computed = await counter.count
        #expect(values == Array(repeating: 1, count: 8) && computed == 1)
        _ = try await kept.value(for: 2) { await counter.next() }
        _ = try await kept.value(for: 1) { await counter.next() }
        _ = try await kept.value(for: 3) { await counter.next() }
        // 2 was the least recently asked, so it went; 1 is still kept.
        let held = await kept.count
        let one = try await kept.value(for: 1) { -1 }
        let two = try await kept.value(for: 2) { -2 }
        #expect(held == 2 && one == 1 && two == -2)
        struct Failed: Error {}
        await #expect(throws: Failed.self) { try await kept.value(for: 9) { throw Failed() } }
        let nine = try await kept.value(for: 9) { 9 }
        #expect(nine == 9)
        // One that says what it couldn't read answers those who asked, and is computed again for the next.
        let partial = KeptSeries<Int, Int>()
        let first = try await partial.value(for: 1, keeping: { $0 > 0 }) { -1 }
        let second = try await partial.value(for: 1, keeping: { $0 > 0 }) { 1 }
        let third = try await partial.value(for: 1, keeping: { $0 > 0 }) { 2 }
        #expect(first == -1 && second == 1 && third == 1)
    }

    /// The heat matrix's column codes, as the app's `matrixColumnCodes` writes them: a number, a topic word, and escalated
    /// where two would read alike.
    @Test func theMatrixColumnCodes() {
        let codes = matrixColumnCodes([
            (id: "frus1955-57v02", subseries: "1955-57", title: "Foreign Relations of the United States, 1955–1957, Volume II, China", topic: "China"),
            (id: "frus1969-76ve13", subseries: "1969-76", title: "Foreign Relations of the United States, 1969–1976, Volume E–13, Documents on China and India", topic: "Documents on China and India"),
            (id: "frus1861", subseries: "1861", title: "Papers Relating to Foreign Affairs", topic: ""),
            (id: "frus1945Malta", subseries: "1945", title: "The Conferences at Malta and Yalta, 1945", topic: "The Conferences at Malta and Yalta"),
            (id: "frus1945Berlinv01", subseries: "1945", title: "The Conference of Berlin (The Potsdam Conference), 1945, Volume I", topic: "The Conference of Berlin"),
            (id: "frus1945Berlinv02", subseries: "1945", title: "The Conference of Berlin (The Potsdam Conference), 1945, Volume I", topic: "The Conference of Berlin"),
        ])
        #expect(codes["frus1955-57v02"] == "\u{2019}55–57 II")
        #expect(codes["frus1969-76ve13"] == "\u{2019}69–76 E–13")
        #expect(codes["frus1861"] == "\u{2019}61")
        #expect(codes["frus1945Malta"] == "\u{2019}45 Confer")
        // Two that read alike even escalated fall back to their ids' suffixes.
        #expect(codes["frus1945Berlinv01"] == "\u{2019}45 Berlinv01" && codes["frus1945Berlinv02"] == "\u{2019}45 Berlinv02")
        #expect(matrixTopicWords("Documents on the United Nations") == ["United", "Nations"])
    }
}
