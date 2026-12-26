// Corpus Analytics' and Chronology's routes (PLAN's S24f), over the synthetic export: what a request may ask and
// what is refused, the context both screens read, the export's attachment and the figure's plate, and the
// answer while no index is served; a time chart's curve, its whole decades and its empty years; and a range of more
// documents than Chronology's list holds, over seeded ones. The charts themselves are held to the kit's over the fixture
// index in `CorpusAnalyticsParityTests` and `ChronologyParityTests`.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct AnalyticsRouteTests {
    @Test func theRequestsAndRefusals() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let context = try decode(AnalyticsContext.self, try await client.execute(uri: "/api/v1/analytics/context", method: .get))
            #expect(context.floorYear == 1861 && context.earliestYear == 1776 && context.corpusMaxYear >= 1992)
            #expect(context.colorCounts == Array(6...12) && context.defaultColors == 8 && context.indexedVolumeCount > 0)
            #expect(context.chronologyTo == "\(context.corpusMaxYear)-12-31" && context.chronologyFrom == "\(context.corpusMaxYear - 1)-12-31")
            #expect(!context.presets.isEmpty && context.presets.allSatisfy { $0.start <= $0.end && $0.end <= context.corpusMaxYear })
            #expect(context.presets.contains { $0.label.hasPrefix("Abraham Lincoln (1861–") }, "\(context.presets.prefix(2))")
            #expect(!context.subseries.isEmpty && context.subseries.allSatisfy { !$0.volumes.isEmpty })
            #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/context?term=x", method: .get)) == "UNKNOWN_PARAMETER")

            let volume = try #require(context.subseries.first?.volumes.first)
            let chart = try decode(CorpusAnalyticsAnswer.self, try await client.execute(uri: "/api/v1/analytics/corpus?term=the", method: .get))
            #expect(chart.axis == "byYear" && chart.years.start == 1861 && chart.years.end == context.corpusMaxYear && !chart.years.isCustom)
            #expect(chart.scope.label == "All indexed volumes" && chart.scope.volumeIds == nil && chart.colors == 8)
            let scoped = try decode(CorpusAnalyticsAnswer.self, try await client.execute(
                uri: "/api/v1/analytics/corpus?term=the&volume=\(volume.id)&from=1900&to=1950", method: .get))
            #expect(scoped.scope.label == volume.title && scoped.scope.volumeIds == [volume.id] && scoped.years.isCustom)
            let subseries = try #require(context.subseries.first)
            let bySubseries = try decode(CorpusAnalyticsAnswer.self, try await client.execute(
                uri: "/api/v1/analytics/corpus?term=the&subseries=\(subseries.name)", method: .get))
            #expect(bySubseries.scope.label == subseries.name && bySubseries.scope.volumeIds == subseries.volumes.map(\.id))
            let labelled = try decode(CorpusAnalyticsAnswer.self, try await client.execute(
                uri: "/api/v1/analytics/corpus?term=the&volumes=\(volume.id)&scopeLabel=Mine", method: .get))
            #expect(labelled.scope.label == "Mine")

            for (query, code) in [
                ("", "INVALID_PARAMETER"), ("term=%20", "INVALID_PARAMETER"), ("term=a%01b", "INVALID_PARAMETER"),
                ("term=\(String(repeating: "a", count: 1_001))", "INVALID_PARAMETER"),
                ("term=x&axis=byWeek", "INVALID_PARAMETER"), ("term=x&measure=words", "INVALID_PARAMETER"),
                ("term=x&values=percent", "INVALID_PARAMETER"), ("term=x&from=1700", "INVALID_PARAMETER"),
                ("term=x&to=2999", "INVALID_PARAMETER"), ("term=x&from=1950&to=1900", "INVALID_PARAMETER"),
                ("term=x&colors=5", "INVALID_PARAMETER"), ("term=x&colors=13", "INVALID_PARAMETER"),
                ("term=x&subseries=1700", "INVALID_PARAMETER"), ("term=x&volume=frus1800nowhere", "VOLUME_NOT_FOUND"),
                ("term=x&volumes=frus1800nowhere", "VOLUME_NOT_FOUND"), ("term=x&volumes=", "INVALID_PARAMETER"),
                ("term=x&topic=Nowhere", "INVALID_PARAMETER"), ("term=x&subtopic=Nowhere", "INVALID_PARAMETER"),
                ("term=x&scopeLabel=Mine", "INVALID_PARAMETER"),
                ("term=x&volume=\(volume.id)&subseries=\(subseries.name)", "INVALID_PARAMETER"),
                ("term=x&term=y", "INVALID_PARAMETER"), ("term=x&scope=all", "UNKNOWN_PARAMETER"),
            ] {
                #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/corpus?\(query)", method: .get)) == code, "\(query)")
            }
            // By Subject: an item with indexed volumes scopes the chart to them, under the menu's label; one with
            // none, a sub-category the menu does not offer, and a category alone are refused.
            let topic = try #require(context.topics.first { $0.items.contains { $0.indexed > 0 } }, "the synthetic export's volumes have subjects")
            let item = try #require(topic.items.first { $0.indexed > 0 })
            let query = "term=the&topic=\(Self.encoded(topic.label))&subtopic=\(Self.encoded(item.subcategory))"
            let byTopic = try decode(CorpusAnalyticsAnswer.self, try await client.execute(uri: "/api/v1/analytics/corpus?\(query)", method: .get))
            let indexed = Set(context.subseries.flatMap { $0.volumes.map(\.id) })
            #expect(byTopic.scope.label == "\(topic.label) · \(item.subcategory)" && byTopic.scope.volumeIds?.count == item.indexed)
            #expect(Set(byTopic.scope.volumeIds ?? []).isSubset(of: indexed) && item.label.hasSuffix("(\(item.indexed) of \(item.total) indexed)"))
            if let none = context.topics.flatMap({ category in category.items.map { (category.label, $0) } }).first(where: { $0.1.indexed == 0 }) {
                #expect(none.1.label == "\(none.1.subcategory) — none indexed yet")
                #expect(problemCode(try await client.execute(
                    uri: "/api/v1/analytics/corpus?term=the&topic=\(Self.encoded(none.0))&subtopic=\(Self.encoded(none.1.subcategory))",
                    method: .get)) == "INVALID_PARAMETER")
            }
            for refused in ["term=the&topic=\(Self.encoded(topic.label))&subtopic=Nowhere", "term=the&topic=\(Self.encoded(topic.label))",
                            "term=the&topic=Nowhere&subtopic=\(Self.encoded(item.subcategory))"] {
                #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/corpus?\(refused)", method: .get)) == "INVALID_PARAMETER", "\(refused)")
            }
            // A volume the index does not hold is no scope the menu offers; a sub-category or a label without its scope is
            // refused, not dropped.
            for refused in ["term=x&volume=frus1964-68v01", "term=x&subseries=\(subseries.name)&subtopic=x",
                            "term=x&volume=\(volume.id)&scopeLabel=Mine", "term=x&topic=\(Self.encoded(topic.label))&scopeLabel=Mine"] {
                #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/corpus?\(refused)", method: .get)) == "INVALID_PARAMETER", "\(refused)")
            }
            // A query with nothing left to search charts nothing, and Search refuses to count it, as its own route does.
            let excluded = try decode(CorpusAnalyticsAnswer.self, try await client.execute(uri: "/api/v1/analytics/corpus?term=-war", method: .get))
            #expect(excluded.state == "empty")
            #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/corpus/documents?term=-war", method: .get)) == "EMPTY_QUERY")
            // A figure is a chart's on a time view alone.
            for refused in ["term=zyzzyvaqq", "term=the&axis=bySubseries", "term=%3Dthe"] {
                #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/corpus/plate?\(refused)", method: .get)) == "NOTHING_TO_EXPORT", "\(refused)")
            }

            // An exact word is refused by the chart, so its documents are not counted.
            let exact = try decode(CorpusAnalyticsAnswer.self, try await client.execute(uri: "/api/v1/analytics/corpus?term=%3Dthe", method: .get))
            #expect(exact.state == "exactUnsupported" && exact.stateDetail?.hasPrefix("=the can’t be charted") == true)
            #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/corpus/documents?term=%3Dthe", method: .get)) == "NOTHING_TO_COUNT")
            let none = try decode(CorpusAnalyticsAnswer.self, try await client.execute(uri: "/api/v1/analytics/corpus?term=zyzzyvaqq", method: .get))
            #expect(none.state == "empty" && none.stateDetail == "No indexed documents match “zyzzyvaqq.”")
            #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/corpus/export?term=zyzzyvaqq", method: .get)) == "NOTHING_TO_EXPORT")

            // The export is an attachment, its name the app's, and the plate the kit's lines.
            let export = try await client.execute(uri: "/api/v1/analytics/corpus/export?term=the&timeZone=Europe/Paris", method: .get)
            #expect(export.status == .ok && export.headers[.contentType] == "text/csv; charset=utf-8")
            #expect(export.headers[.contentDisposition]?.hasPrefix("attachment; filename=\"FRUS-Analytics-the-by-Year-") == true)
            #expect(String(buffer: export.body).hasPrefix("#,\"FRUS Explorer — analytics export\"\n#\n#,\"Figure: “the” — by Year\"\n"))
            #expect(problemCode(try await client.execute(uri: "/api/v1/analytics/corpus/export?term=the&timeZone=Mars/Olympus", method: .get))
                    == "INVALID_PARAMETER")
            let plate = try decode(AnalyticsPlate.self, try await client.execute(uri: "/api/v1/analytics/corpus/plate?term=the", method: .get))
            #expect(plate.lines.first?.role == "title" && plate.lines.first?.text == "“the” — by Year")
            #expect(plate.lines.map(\.role).suffix(2) == ["attribution", "dataPointer"] && plate.fileName.hasPrefix("FRUS-Analytics-the-by-Year-"))

            // Chronology.
            let range = "from=\(context.chronologyFrom)&to=\(context.chronologyTo)"
            let chronology = try decode(ChronologyAnswer.self, try await client.execute(uri: "/api/v1/chronology?\(range)", method: .get))
            #expect(chronology.from == context.chronologyFrom && chronology.to == context.chronologyTo && chronology.ascending)
            #expect(chronology.granularity == "day" && chronology.colors == 8 && chronology.filter == nil)
            for (query, code) in [
                ("", "INVALID_PARAMETER"), ("from=1969-01-01", "INVALID_PARAMETER"), ("from=1969-1-1&to=1969-12-31", "INVALID_PARAMETER"),
                ("from=1969-02-30&to=1969-12-31", "INVALID_PARAMETER"), ("from=0000-01-01&to=1969-12-31", "INVALID_PARAMETER"),
                ("\(range)&order=sideways", "INVALID_PARAMETER"), ("\(range)&colors=20", "INVALID_PARAMETER"),
                ("\(range)&series=frus1800nowhere", "INVALID_PARAMETER"), ("\(range)&term=x", "UNKNOWN_PARAMETER"),
            ] {
                #expect(problemCode(try await client.execute(uri: "/api/v1/chronology?\(query)", method: .get)) == code, "\(query)")
            }
            let dated = "from=1960-11-01&to=1960-11-30"
            let plateOfRange = try decode(AnalyticsPlate.self, try await client.execute(uri: "/api/v1/chronology/plate?\(dated)", method: .get))
            #expect(plateOfRange.lines.first?.text == "Chronology, 1960-11-01 to 1960-11-30")
            // A range with nothing on its chart has no figure, as it has no CSV.
            #expect(problemCode(try await client.execute(uri: "/api/v1/chronology/plate?from=1800-01-01&to=1800-12-31", method: .get))
                    == "NOTHING_TO_EXPORT")
            #expect(problemCode(try await client.execute(uri: "/api/v1/chronology/export?from=1800-01-01&to=1800-12-31", method: .get))
                    == "NOTHING_TO_EXPORT")
        }
        let waiting = try await UserDataFixture()
        defer { withExtendedLifetime(waiting) {} }
        try await waiting.app.test(.router) { client in
            for uri in ["/api/v1/analytics/context", "/api/v1/analytics/corpus?term=x", "/api/v1/chronology?from=1969-01-01&to=1969-12-31"] {
                let response = try await client.execute(uri: uri, method: .get)
                #expect(response.status == .serviceUnavailable && problemCode(response) == "INDEX_NOT_READY", "\(uri)")
            }
        }
    }

    /// A preface with no date in a volume of 1974 to 1980 whose id begins with 1969, as an indexed page with no date is
    /// stored: a word of its own, `halcyon`, which no document of the export holds.
    static let undatedPreface = """
        INSERT INTO document_cache (volume_id, document_id, header, body_text)
        VALUES ('frus1969-76v37', 'preface', 'Preface', 'A halcyon preface.');
        INSERT INTO document_dates (volume_id, document_id) VALUES ('frus1969-76v37', 'preface');
        """

    static func chart(_ client: any TestClientProtocol, _ query: String) async throws -> CorpusAnalyticsAnswer {
        try decode(CorpusAnalyticsAnswer.self, try await client.execute(uri: "/api/v1/analytics/corpus?\(query)", method: .get))
    }

    /// The curve comes down to zero in a period that held documents of which none matched, and breaks where there was none
    /// to match, by year, by month and by day; a page with no date counts in the first year its volume covers, by year and by
    /// decade alone.
    @Test func aTimeChartsCurveComesDownToZeroAndBreaks() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.undatedPreface)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            // Two documents of November 1960 match, on two days running; the document of January 1894 and the preface don't.
            let byYear = try await Self.chart(client, "term=treaties")
            #expect(byYear.curve == [.init(period: 1894, value: 0, run: 0), .init(period: 1960, value: 2, run: 1), .init(period: 1974, value: 0, run: 2)])
            #expect(byYear.figureTitle == "“treaties” — by Year" && byYear.footnote == "2 documents matched" && byYear.allYearsTotal == nil)
            #expect(byYear.decadeAxis == nil && byYear.wholeDecades == nil && byYear.notice == nil && byYear.normalizationCaption == nil)
            let byMonth = try await Self.chart(client, "term=treaties&axis=byMonth")
            #expect(byMonth.points == [.init(label: "1894-01", count: 0, run: 0), .init(label: "1960-11", count: 2, run: 1)])
            let byDay = try await Self.chart(client, "term=treaties&axis=byDay")
            #expect(byDay.points == [.init(label: "1894-01-25", count: 0, run: 0), .init(label: "1960-11-09", count: 1, run: 1),
                                     .init(label: "1960-11-10", count: 1, run: 1)])
            // A share's curve is at zero where the count is, and one of 1960's two documents is half of them.
            let share = try await Self.chart(client, "term=ambassador&values=percentOfDocuments")
            #expect(share.curve.map(\.value) == [0, 50, 0] && share.curve.map(\.run) == [0, 1, 2])
            #expect(share.normalizationCaption
                    == "The chart divides each year’s matches by all of that year’s documents in the volumes this server has indexed.")

            let preface = try await Self.chart(client, "term=halcyon")
            #expect(preface.curve == [.init(period: 1894, value: 0, run: 0), .init(period: 1960, value: 0, run: 1), .init(period: 1974, value: 1, run: 2)])
            #expect(try await Self.chart(client, "term=halcyon&axis=byDecade").segments.map(\.period) == [1970])
            for axis in ["byMonth", "byDay"] {
                let undated = try await Self.chart(client, "term=halcyon&axis=\(axis)")
                #expect(undated.state == "chart" && undated.points.isEmpty && undated.notice?.title == "No Dates to Chart", "\(axis)")
                #expect(undated.notice?.detail == "None of the documents that match this term has a date. By Year and By Decade count each one in the first year its volume covers.")
                #expect(undated.footnote == nil && undated.allYearsTotal == nil, "nothing is counted under a sentence that says why")
            }
        }
    }

    /// By Decade counts whole decades, and says so, on the screen, in the file and under the figure, where the years chosen cut
    /// one; By Month and By Day say that the years hold nothing in place of an empty chart; a scope with nothing in it says
    /// that it is the scope that has none; and the documents a chart counts are in so many of the volumes searched.
    @Test func whatAChartSaysOfItsYearsAndItsVolumes() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.undatedPreface)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let decades = "term=treaties&axis=byDecade&from=1955&to=1965"
            let cut = try await Self.chart(client, decades)
            #expect(cut.wholeDecades == "By Decade counts whole decades, so this chart includes years outside 1955–1965.")
            #expect(cut.decadeAxis?.start == 1945 && cut.decadeAxis?.end == 1965 && cut.decadeAxis?.decades == [1950, 1960])
            #expect(cut.curve == [.init(period: 1960, value: 2, run: 0)] && cut.segments.map(\.count) == [2])
            #expect(cut.footnote == "2 documents matched" && cut.allYearsTotal == nil)
            let whole = try await Self.chart(client, "term=treaties&axis=byDecade&from=1950&to=1969")
            #expect(whole.wholeDecades == nil && whole.decadeAxis?.decades == [1950, 1960])
            // The years a chart starts with cut two decades, and no one chose them.
            let first = try await Self.chart(client, "term=treaties&axis=byDecade")
            #expect(first.wholeDecades == nil && !first.years.isCustom && first.decadeAxis?.start == 1855)
            let file = try await client.execute(uri: "/api/v1/analytics/corpus/export?\(decades)&timeZone=America/New_York", method: .get)
            let lines = String(buffer: file.body).split(separator: "\n").map(String.init)
            #expect(lines.contains("#,\"Year range: 1955–1965, counted in whole decades (1950–1969)\""), "\(lines)")
            #expect(lines.contains("#,\"Corpus: counts cover only the 3 volumes indexed on this server, not the entire FRUS series.\""), "\(lines)")
            let plate = try decode(AnalyticsPlate.self, try await client.execute(uri: "/api/v1/analytics/corpus/plate?\(decades)", method: .get))
            #expect(plate.lines.contains { $0.text.contains("The figure counts whole decades, so it includes years outside 1955–1965.") }, "\(plate.lines)")

            for axis in ["byMonth", "byDay"] {
                let none = try await Self.chart(client, "term=treaties&axis=\(axis)&from=1950&to=1955")
                #expect(none.state == "chart" && none.points.isEmpty, "\(axis)")
                #expect(none.notice == .init(title: "No Matches in These Years",
                                             detail: "No document dated from 1950 to 1955 matches “treaties.” Choose other years above the chart."), "\(axis)")
                #expect(none.footnote == "0 documents matched" && none.allYearsTotal == "2 in all years", "\(axis)")
                let oneYear = try await Self.chart(client, "term=treaties&axis=\(axis)&from=1950&to=1950")
                #expect(oneYear.notice?.detail == "No document dated in 1950 matches “treaties.” Choose other years above the chart.", "\(axis)")
            }

            let scoped = try await Self.chart(client, "term=canal&volume=frus1961-63v06")
            #expect(scoped.state == "empty" && scoped.stateTitle == "No Results")
            #expect(scoped.stateDetail == "No indexed document in this scope matches “canal.” Choose another scope above the chart.")

            // Of the volumes the search looked in: every one indexed, or a scope's, less any this server doesn't hold.
            let two = "volumes=frus1961-63v06&volumes=frus1894Nicaragua"
            for (scope, dispersion) in [("", "Found in 1 of 3 indexed volumes."), ("&\(two)", "Found in 1 of the 2 indexed volumes in this scope."),
                                        ("&\(two)&volumes=frus1964-68v01", "Found in 1 of the 2 indexed volumes in this scope."),
                                        ("&volume=frus1961-63v06", nil)] as [(String, String?)] {
                let documents = try decode(CorpusAnalyticsDocuments.self, try await client.execute(
                    uri: "/api/v1/analytics/corpus/documents?term=treaties\(scope)", method: .get))
                #expect(documents.count == 2 && documents.linkTitle == "View 2 documents" && documents.dispersion == dispersion, "\(scope)")
            }
        }
    }

    /// October 1962 seeded past the 5,000 documents Chronology's list holds: 5,000 on the 1st and 200 on the 2nd, one that
    /// spans more than a year, and one that reaches past each end of the month.
    static let october = """
        WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 5200)
        INSERT INTO document_cache (volume_id, document_id, header, body_text)
            SELECT 'frus1961-63v06', 'oct' || i, 'Telegram', 'October.' FROM n;
        WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 5200)
        INSERT INTO document_dates (volume_id, document_id, date_iso, date_iso_max, date_precision)
            SELECT 'frus1961-63v06', 'oct' || i, day, day, 'day'
            FROM (SELECT i, CASE WHEN i <= 5000 THEN '1962-10-01' ELSE '1962-10-02' END AS day FROM n);
        INSERT INTO document_cache (volume_id, document_id, header, body_text)
        VALUES ('frus1894Nicaragua', 'long', 'Editorial Note', 'A long note.'),
               ('frus1961-63v06', 'before', 'Letters', 'Letters.'), ('frus1961-63v06', 'after', 'Letters', 'Letters.');
        INSERT INTO document_dates (volume_id, document_id, date_iso, date_iso_max, date_precision)
        VALUES ('frus1894Nicaragua', 'long', '1962-10-20', '1964-01-01', 'day'),
               ('frus1961-63v06', 'before', '1962-09-25', '1962-10-05', 'day'),
               ('frus1961-63v06', 'after', '1962-10-30', '1962-11-05', 'day');
        """

    /// A range of more documents than the list holds: the chart counts them all, and the two kinds the list sets apart are
    /// read whole, though its own 5,000 rows, from either end of the range, hold only some of them, each with its reader's
    /// summary, and narrowed by the legend's filter.
    @Test func aRangePastTheListsLimitSetsApartEveryDocumentItShould() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.october)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let reader = Browser(client: client)
            let summary = try await reader.send(.post, "/api/v1/me/volumes/frus1894Nicaragua/documents/long/summaries",
                                                #"{"responseText": "Fifteen months of letters."}"#)
            #expect(summary.status == .ok || summary.status == .created, "\(String(buffer: summary.body))")
            let range = "from=1962-10-01&to=1962-10-31"
            func chronology(_ query: String = "") async throws -> ChronologyAnswer {
                try decode(ChronologyAnswer.self, try await reader.get("/api/v1/chronology?\(range)\(query)"))
            }
            for (order, listed) in [("oldest", 4_999), ("newest", 4_998)] {
                let answer = try await chronology("&order=\(order)")
                #expect(answer.isCapped && answer.chartShowsFullDistribution && answer.totalShown == 5_200, "\(order)")
                #expect(answer.summary == "5,200 documents. The chart shows them all, and the list the first 5,000. Choose fewer days to see the rest.", "\(order)")
                #expect(answer.table.rows.map(\.last) == ["5000", "200"], "\(order)")
                // Of the first 5,000 from the oldest, one begins before the month; from the newest, one ends after it, and one
                // spans more than a year.
                #expect(answer.groups.reduce(0) { $0 + $1.count } == listed, "\(order)")
                #expect(answer.spanning?.rows.map(\.documentId) == ["long"] && answer.spanning?.chipTitle == "1 document spans more than a year", "\(order)")
                #expect(answer.spanning?.rows.first?.snippet == "Fifteen months of letters.", "\(order)")
                #expect(answer.overflow?.rows.map(\.documentId) == ["before", "after"], "\(order)")
                #expect(answer.overflow?.chipTitle == "2 documents extend beyond this range", "\(order)")
            }
            let nicaragua = try await chronology("&series=frus1894Nicaragua")
            #expect(nicaragua.spanning?.rows.count == 1 && nicaragua.overflow == nil && nicaragua.totalShown == 5_200)
            let kennedy = try await chronology("&series=frus1961-63v06")
            #expect(kennedy.spanning == nil && kennedy.overflow?.rows.count == 2)
            // The file says what its chart leaves out, and it leaves out nothing for the list's sake.
            let file = try await client.execute(uri: "/api/v1/chronology/export?\(range)", method: .get)
            let lines = String(buffer: file.body).split(separator: "\n").map(String.init)
            for line in ["The chart leaves out documents whose dates span more than a year, most of them editorial notes.",
                         "The chart leaves out documents dated to a span that starts before the range or ends after it.",
                         "The chart leaves out documents with no date."] {
                #expect(lines.contains("#,\"\(line)\""), "\(line)")
            }
            #expect(!lines.contains { $0.contains("5,000") }, "\(lines.prefix(20))")
        }
    }

    /// A query value, percent-encoded.
    static func encoded(_ text: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return text.addingPercentEncoding(withAllowedCharacters: allowed) ?? text
    }

    /// The export's file name is the app's `AnalyticsExportDelivery.filenameStem`: the title's letters, digits,
    /// hyphens and underscores, spaces as hyphens, beside the prefix and the reader's own day.
    @Test func theExportsNameIsTheApps() throws {
        let greenwich = try #require(TimeZone(identifier: "UTC"))
        let washington = try #require(TimeZone(identifier: "America/New_York"))
        let day = try #require(ISO8601DateFormatter().date(from: "2026-11-14T12:00:00Z"))
        #expect(CorpusAnalyticsRoutes.filenameStem(title: "“cold war” — by Year", date: day, timeZone: greenwich)
                == "FRUS-Analytics-cold-war-by-Year-2026-11-14")
        #expect(CorpusAnalyticsRoutes.filenameStem(title: "—", date: day, timeZone: greenwich) == "FRUS-Analytics-chart-2026-11-14")
        let long = CorpusAnalyticsRoutes.filenameStem(title: String(repeating: "a", count: 400), date: day, timeZone: greenwich)
        #expect(ExportFileName.length(of: long) + 8 <= ExportFileName.maxLength && long.hasSuffix("-2026-11-14"))
        // Half past nine in the evening in Washington is the next day in Greenwich.
        let evening = try #require(ISO8601DateFormatter().date(from: "2026-11-15T02:30:00Z"))
        #expect(CorpusAnalyticsRoutes.filenameStem(title: "“canal” — by Year", date: evening, timeZone: washington)
                == "FRUS-Analytics-canal-by-Year-2026-11-14")
        #expect(CorpusAnalyticsRoutes.filenameStem(title: "“canal” — by Year", date: evening, timeZone: greenwich)
                == "FRUS-Analytics-canal-by-Year-2026-11-15")
    }
}
