// Corpus Analytics and Chronology (PLAN's S24f), over the kit's fixture index imported as an export. Every chart the
// API draws is held to the kit's own series over the same index, computed here by a host's own
// `CorpusAnalyticsService` and pipeline, apart from the server: By Year's and By Decade's stacked segments and their
// legend (`AnalyticsSourceColoring` over `termFrequencyByYearAndVolume`, or the occurrences'), the plotted shares
// over the kit's document totals, the curve with its zeros and its breaks (`ChartLine`), By Decade's axis and its note
// on whole decades, By Month's and By Day's points, By Subseries' and By Volume's bars, the footnote, the words in place
// of a chart with nothing in it, the table (`AnalyticsChartTables.corpusSeriesTable`) and the hand-off's count and
// dispersion (`AnalyticsSearchHandoff`, `CorpusDispersion`); and each CSV's method block and the words under each figure,
// line for line, are the kit's (`AnalyticsProvenance.csvPreambleLines(for:)`, `plateLines(for:)`) for the statement the
// app's view writes, over volumes on a server. Chronology's sections,
// rows, chart, chips and summary are the kit's `ChronologyGrouping` over the pipeline's rows. And the server's and
// the browser app's mirrors of the views' own rules and words, held to the app's source.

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

@Suite struct CorpusAnalyticsParityTests {
    /// What a host has at this pin, apart from the server: the fixture index's copy opened read-only, as a host
    /// opens it, with a `CorpusAnalyticsService` and a `SearchService` over it, and the catalogue.
    struct Host: @unchecked Sendable {
        let service: CorpusAnalyticsService
        let pipeline: IndexingPipeline
        let search: SearchService
        let catalogue: [VolumeManifestEntry]
        let indexed: Set<String>

        static func open() async throws -> Host {
            let built = try await FixtureIndex.value()
            let resources = try IndexingResources.loading(fromDirectory: ServedFixture.resources)
            let store = try FTS5Store(readingDatabaseAt: built.copy)
            let pipeline = try IndexingPipeline(readingIndexAt: built.copy, fts5Store: store, resources: resources,
                                                volumesDirectory: Repository.layout.tei)
            let catalogue = try FixedVolumeCatalogue(contentsOf: ServedFixture.resources.appendingPathComponent("manifest.json")).citableEntries
            // A page with no date counts in the first year its volume covers, which the catalogue gives.
            let service = CorpusAnalyticsService(fts5Store: store, pipeline: pipeline,
                                                 firstYears: { CorpusAnalyticsService.firstYears(of: catalogue) })
            return Host(service: service, pipeline: pipeline, search: SearchService(fts5Store: store, pipeline: pipeline),
                        catalogue: catalogue, indexed: Set(ParityFixtures.volumes))
        }

        func title(_ volumeId: String) -> String {
            catalogue.first { $0.volumeId == volumeId }?.title ?? volumeId
        }
    }

    /// The terms the charts are asked for: words of each fixture volume, a phrase, an `OR`, an exclusion, an
    /// exact word the service refuses, a prefix, a word no volume holds, and one only two prefaces do, which have no date.
    static let terms = ["Soviet", "Nicaragua", "Khrushchev", "treaty", "\"Soviet Union\"", "Cuba OR Berlin",
                        "president -Nicaragua", "=Soviet", "negotiat*", "zyzzyva", "declassification"]

    /// One request's state: the axis, the measure and values chosen, the years and the scope.
    struct Ask: CustomStringConvertible, Sendable {
        var term: String
        var axis: AnalyticsChartAxis
        var unit: AnalyticsValueUnit = .documents
        var normalization: AnalyticsNormalizationMode = .raw
        var start = 1861
        var end: Int
        var volumes: [String]?
        var colors = 8
        /// A subject the request names, whose indexed volumes `volumes` holds, resolved here by the kit.
        var topic: (category: String, subcategory: String)?

        var query: String {
            var parts = ["term=\(Self.encoded(term))", "axis=\(axis.rawValue)", "measure=\(unit.rawValue)",
                         "values=\(normalization.rawValue)", "from=\(start)", "to=\(end)", "colors=\(colors)"]
            if let topic {
                parts += ["topic=\(Self.encoded(topic.category))", "subtopic=\(Self.encoded(topic.subcategory))"]
            } else {
                for volume in volumes ?? [] { parts.append("volumes=\(volume)") }
            }
            return parts.joined(separator: "&")
        }

        var description: String { query }

        static func encoded(_ text: String) -> String {
            var allowed = CharacterSet.alphanumerics
            allowed.insert(charactersIn: "-._~")
            return text.addingPercentEncoding(withAllowedCharacters: allowed) ?? text
        }
    }

    /// The requests: every term on every axis; By Year and By Decade with each measure and values, narrowed and
    /// not, scoped and not, and with the colours at their fewest.
    static func asks(corpusMaxYear: Int, topic: (category: String, subcategory: String, volumes: [String])? = nil) -> [Ask] {
        var asks: [Ask] = []
        // By Subject: the scope menu's first item with indexed volumes, on the time views and a breakdown.
        if let topic {
            for term in ["Soviet", "treaty", "president -Nicaragua"] {
                for axis in [AnalyticsChartAxis.byYear, .byDecade, .byVolume] {
                    asks.append(Ask(term: term, axis: axis, end: corpusMaxYear, volumes: topic.volumes, topic: (topic.category, topic.subcategory)))
                }
                asks.append(Ask(term: term, axis: .byYear, normalization: .percentOfDocuments, start: 1950, end: 1975, volumes: topic.volumes,
                                colors: 6, topic: (topic.category, topic.subcategory)))
            }
        }
        for term in terms {
            for axis in AnalyticsChartAxis.allCases {
                asks.append(Ask(term: term, axis: axis, end: corpusMaxYear))
                asks.append(Ask(term: term, axis: axis, start: 1960, end: 1970))
            }
            for axis in [AnalyticsChartAxis.byYear, .byDecade] {
                for unit in AnalyticsValueUnit.allCases {
                    for normalization in AnalyticsNormalizationMode.allCases {
                        asks.append(Ask(term: term, axis: axis, unit: unit, normalization: normalization, end: corpusMaxYear))
                        asks.append(Ask(term: term, axis: axis, unit: unit, normalization: normalization, start: 1890, end: 1965,
                                        volumes: ["frus1961-63v06", "frus1894Nicaragua"], colors: 6))
                    }
                }
            }
        }
        return asks
    }

    /// What the kit's service gives for an ask, put in the API's shape by the view's rules, written here apart
    /// from the server's mirror: the lines a chart's answer must equal.
    static func kit(_ host: Host, _ ask: Ask, corpusMaxYear: Int) async throws -> [String] {
        let scope = ask.volumes.map(Set.init)
        let service = host.service
        let availability = await service.occurrenceAvailability(for: ask.term)
        let measured = ask.axis == .byYear || ask.axis == .byDecade
        let occurrences = ask.unit == .occurrences && measured && availability.isAvailable
        let normalized = measured && !occurrences && ask.normalization == .percentOfDocuments
        let years = occurrences
            ? try await service.termOccurrencesByYear(term: ask.term, volumeIds: scope)
            : try await service.termFrequencyByYear(term: ask.term, volumeIds: scope)
        var decades: [(decadeStart: Int, count: Int)] = []
        if occurrences {
            var byDecade: [Int: Int] = [:]
            for year in years { byDecade[year.year / 10 * 10, default: 0] += year.count }
            decades = byDecade.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        } else {
            decades = try await service.termFrequencyByDecade(term: ask.term, volumeIds: scope).map { ($0.decadeStart, $0.count) }
        }
        let segmentsByVolume = occurrences
            ? try await service.termOccurrencesByYearAndVolume(term: ask.term, volumeIds: scope)
            : try await service.termFrequencyByYearAndVolume(term: ask.term, volumeIds: scope)
        let allMonths = try await service.termFrequencyByMonth(term: ask.term, volumeIds: scope)
        let allDays = try await service.termFrequencyByDay(term: ask.term, volumeIds: scope)
        let months = allMonths.filter { (ask.start...ask.end).contains(Int($0.label.prefix(4)) ?? 0) }
        let days = allDays.filter { (ask.start...ask.end).contains(Int($0.label.prefix(4)) ?? 0) }
        let subseries = try await service.termFrequencyBySubseries(term: ask.term, volumeIds: scope)
        let volumes = try await service.termFrequencyByVolume(term: ask.term, volumeIds: scope)
        let totals = ask.axis == .byDecade
            ? try await service.documentTotalsByDecade(volumeIds: scope)
            : try await service.documentTotalsByYear(volumeIds: scope)
        let unit: AnalyticsValueUnit = occurrences ? .occurrences : .documents
        func plotted(_ count: Int, _ period: Int) -> Double? {
            guard normalized else { return Double(count) }
            guard let total = totals[period], total > 0 else { return nil }
            return Double(count) / Double(total) * 100
        }

        var lines: [String] = []
        let quoted = QueryQuoting.quotable(ask.term)
        if !CorpusAnalyticsService.unsupportedExactTerms(in: ask.term).isEmpty {
            return ["state exactUnsupported", "Exact-Word Charting Isn’t Available"]
        }
        let inYears = years.filter { $0.year >= ask.start && $0.year <= ask.end }
        let inDecades = decades.filter { $0.decadeStart + 9 >= ask.start && $0.decadeStart <= ask.end }
        // No Results: every series of the unit counted empty, the time views' before their years. In a scope it says so.
        if years.isEmpty && decades.isEmpty && allMonths.isEmpty && allDays.isEmpty && subseries.isEmpty && volumes.isEmpty {
            return ["state empty", "No Results",
                    scope == nil ? "No indexed documents match “\(quoted).”"
                        : "No indexed document in this scope matches “\(quoted).” Choose another scope above the chart."]
        }
        lines.append("unit \(unit.rawValue) normalized \(normalized)")
        let names: [AnalyticsChartAxis: String] = [.byYear: "Year", .byDecade: "Decade", .byMonth: "Month", .byDay: "Day",
                                                   .bySubseries: "Subseries", .byVolume: "Volume"]
        lines.append("title “\(quoted)” — by \(names[ask.axis] ?? "")")
        lines.append("value axis \(AnalyticsValueUnit.axisLabel(unit: unit, isNormalized: normalized))")
        let narrowed = ask.start != 1861 || ask.end != corpusMaxYear
        func allYears(_ filtered: Int, _ all: Int) -> String {
            narrowed && all != filtered ? AnalyticsValueUnit.allYearsTotal(all) : "none"
        }
        let points: [CorpusSeriesPoint]
        switch ask.axis {
        case .byYear, .byDecade:
            let byDecade = ask.axis == .byDecade
            let raw: [(period: Int, volumeId: String, count: Int)] = byDecade
                ? segmentsByVolume.compactMap {
                    let decade = $0.year / 10 * 10
                    return decade + 9 >= ask.start && decade <= ask.end ? (decade, $0.volumeId, $0.count) : nil
                }
                : segmentsByVolume.filter { $0.year >= ask.start && $0.year <= ask.end }.map { ($0.year, $0.volumeId, $0.count) }
            let coloring = AnalyticsSourceColoring.sourceColoring(raw, seriesCount: ask.colors)
            for segment in coloring.segments {
                lines.append("segment \(segment.period) \(segment.seriesKey) \(segment.count) \(plotted(segment.count, segment.period).map(number) ?? "none")")
            }
            for series in coloring.series {
                let counted = (occurrences ? "occurrence" : "doc") + (series.total == 1 ? "" : "s")
                lines.append("series \(series.key) \(series.total) \(series.total) \(counted)")
            }
            // The curve is at zero in a period that held documents of which none matched, and breaks where none was held.
            let counted: [(Int, Int)] = byDecade ? inDecades.map { ($0.decadeStart, $0.count) } : inYears.map { ($0.year, $0.count) }
            let first = byDecade ? ask.start / 10 * 10 : ask.start
            let last = byDecade ? ask.end / 10 * 10 + 9 : ask.end
            let held = totals.filter { $0.value > 0 && $0.key >= first && $0.key <= last }.keys
            for point in ChartLine.points(counted: Dictionary(uniqueKeysWithValues: counted), held: held, step: byDecade ? 10 : 1) {
                if let value = plotted(point.value, point.period) { lines.append("curve \(point.period) \(number(value)) \(point.run)") }
            }
            if byDecade {
                // Whole decades: each with its first year's label, and room at both ends for the bars that stand on them.
                let starts = Array(stride(from: first, through: ask.end, by: 10))
                lines.append("decades \(first - 5)–\(ask.end / 10 * 10 + 5) \(starts)")
                if narrowed, ask.start % 10 != 0 || ask.end % 10 != 9 {
                    lines.append("note By Decade counts whole decades, so this chart includes years outside \(ask.start)–\(ask.end).")
                }
            }
            if normalized {
                let period = byDecade ? "decade" : "year"
                let counting = scope == nil ? "the volumes this server has indexed" : "this scope’s indexed volumes"
                lines.append("caption The chart divides each \(period)’s matches by all of that \(period)’s documents in \(counting).")
            }
            let filtered = counted.reduce(0) { $0 + $1.1 }
            lines.append("footnote \(unit.matchedPhrase(count: filtered))")
            let all = byDecade ? decades.reduce(0) { $0 + $1.count } : years.reduce(0) { $0 + $1.count }
            lines.append("all years \(allYears(filtered, all))")
            points = byDecade
                ? inDecades.map { CorpusSeriesPoint(periodLabel: "\($0.decadeStart)s", denominatorKey: $0.decadeStart, count: $0.count) }
                : inYears.map { CorpusSeriesPoint(periodLabel: "\($0.year)", denominatorKey: $0.year, count: $0.count) }
        case .byMonth, .byDay:
            let labelled = ask.axis == .byMonth ? months.map { ($0.label, $0.count) } : days.map { ($0.label, $0.count) }
            let filtered = labelled.reduce(0) { $0 + $1.1 }
            let all = ask.axis == .byMonth ? allMonths.reduce(0) { $0 + $1.count } : allDays.reduce(0) { $0 + $1.count }
            if labelled.isEmpty {
                // Nothing to draw, and nothing counted under it where no document that matches has a date.
                lines.append(all == 0
                    ? "notice No Dates to Chart | None of the documents that match this term has a date. By Year and By Decade count each one in the first year its volume covers."
                    : "notice No Matches in These Years | No document dated from \(ask.start) to \(ask.end) matches “\(quoted).” Choose other years above the chart.")
            } else {
                let periods = try await service.datedPeriods(volumeIds: scope)
                for point in try dated(labelled, held: periods, ask) {
                    lines.append("point \(point.label) \(point.count) \(point.run)")
                }
            }
            lines.append("footnote \(all == 0 ? "none" : unit.matchedPhrase(count: filtered))")
            lines.append("all years \(allYears(filtered, all))")
            points = labelled.map { CorpusSeriesPoint(periodLabel: $0.0, denominatorKey: nil, count: $0.1) }
        case .bySubseries:
            for row in subseries {
                let ids = host.indexed.filter { CorpusAnalyticsService.subseries(fromVolumeId: $0) == row.subseries }.sorted()
                lines.append("bar \(row.subseries) \(row.count) \(ids.joined(separator: ","))")
            }
            lines.append("footnote \(unit.matchedPhrase(count: subseries.reduce(0) { $0 + $1.count }))")
            lines.append("all years none")
            points = subseries.map { CorpusSeriesPoint(periodLabel: $0.subseries, denominatorKey: nil, count: $0.count) }
        case .byVolume:
            for row in volumes { lines.append("bar \(host.title(row.volumeId)) \(row.count) \(row.volumeId)") }
            lines.append("footnote \(unit.matchedPhrase(count: volumes.reduce(0) { $0 + $1.count }))")
            lines.append("all years none")
            points = volumes.map { CorpusSeriesPoint(periodLabel: host.title($0.volumeId), denominatorKey: nil, count: $0.count) }
        }
        let table = AnalyticsChartTables.corpusSeriesTable(
            id: "corpus", title: "", periodColumn: "", seriesByTerm: [(term: ask.term, points: points)],
            totals: ask.axis == .byYear || ask.axis == .byDecade ? totals : [:], isNormalized: normalized, unit: unit,
            locale: Locale(identifier: "en_US"))
        lines.append("columns \(table.columns.dropFirst(2).joined(separator: " | "))")
        for row in table.rows { lines.append("row \(row.cells.joined(separator: " | "))") }
        return lines
    }

    /// By Month's and By Day's points, the kit's line through the months or days with a match, with the zeros of those in
    /// which only other documents are dated and the breaks where none is, each under its label. The calendar here is
    /// Foundation's, in Greenwich, apart from the server's reading of a period's number.
    static func dated(_ labelled: [(String, Int)], held periods: CorpusAnalyticsService.DatedPeriods,
                      _ ask: Ask) throws -> [(label: String, count: Int, run: Int)] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let byMonth = ask.axis == .byMonth
        func label(_ period: Int) -> String {
            if byMonth { return String(format: "%04d-%02d", period / 12, period % 12 + 1) }
            let day = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(period) * 86_400))
            return String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
        }
        func day(_ year: Int, _ month: Int, _ day: Int) throws -> Int {
            let date = try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
            return Int(date.timeIntervalSince1970 / 86_400)
        }
        let held = (byMonth ? periods.months : periods.days).filter { (ask.start...ask.end).contains(Int(label($0).prefix(4)) ?? 0) }
        let numbers = Dictionary(uniqueKeysWithValues: held.map { (label($0), $0) })
        var counted: [Int: Int] = [:]
        for (name, count) in labelled {
            let period = try #require(numbers[name], "\(name) has a match, so some document is dated in it")
            counted[period] = count
        }
        // By day a chart of many years crosses the gaps too short to show.
        let days = try day(ask.start, 1, 1)...day(ask.end, 12, 31)
        let bridging = byMonth ? 0 : ChartLine.bridgedDays(across: days)
        return ChartLine.points(counted: counted, held: held, bridging: bridging).map { (label($0.period), $0.value, $0.run) }
    }

    /// The same lines, of the API's answer.
    static func api(_ answer: CorpusAnalyticsAnswer) -> [String] {
        guard answer.state == "chart" else {
            // The words for an exact word are held to the app's by `AnalyticsMirrorParityTests`.
            return ["state \(answer.state)", answer.stateTitle ?? "none"] + (answer.state == "empty" ? [answer.stateDetail ?? "none"] : [])
        }
        var lines = ["unit \(answer.measure.effective) normalized \(answer.values.isNormalized)", "title \(answer.figureTitle)",
                     "value axis \(answer.valueAxisLabel)"]
        for segment in answer.segments {
            lines.append("segment \(segment.period) \(segment.seriesKey) \(segment.count) \(segment.plotted.map(number) ?? "none")")
        }
        for series in answer.series { lines.append("series \(series.key) \(series.total) \(series.totalLabel)") }
        for point in answer.curve { lines.append("curve \(point.period) \(number(point.value)) \(point.run)") }
        if let axis = answer.decadeAxis { lines.append("decades \(axis.start)–\(axis.end) \(axis.decades)") }
        if let note = answer.wholeDecades { lines.append("note \(note)") }
        if let caption = answer.normalizationCaption { lines.append("caption \(caption)") }
        if let notice = answer.notice { lines.append("notice \(notice.title) | \(notice.detail)") }
        for point in answer.points { lines.append("point \(point.label) \(point.count) \(point.run)") }
        for bar in answer.bars { lines.append("bar \(bar.label) \(bar.count) \(bar.volumeIds.joined(separator: ","))") }
        lines.append("footnote \(answer.footnote ?? "none")")
        lines.append("all years \(answer.allYearsTotal ?? "none")")
        lines.append("columns \(answer.table.columns.dropFirst(2).joined(separator: " | "))")
        for row in answer.table.rows { lines.append("row \(row.joined(separator: " | "))") }
        return lines
    }

    static func number(_ value: Double) -> String { String(format: "%.9f", value) }

    /// The first line two lists differ at, for a failure's message.
    static func difference(_ api: [String], _ kit: [String]) -> String {
        for (index, pair) in zip(api, kit).enumerated() where pair.0 != pair.1 {
            return "line \(index): api \(pair.0) | kit \(pair.1)"
        }
        return "api \(api.count) lines, kit \(kit.count)"
    }

    /// Every chart the API draws for the fixtures is the kit's series, and its hand-off's count is Search's.
    @Test func everySeriesIsTheKits() async throws {
        let host = try await Host.open()
        let corpusMaxYear = CorpusAnalyticsRoutes.corpusMaxYear(host.catalogue)
        // The scope menu's first subject with a fixture volume, resolved by the kit's `ScopeFacets` over a host's
        // own copy of the document subject index, apart from the server's.
        let subjects = try #require(try IndexingResources.loading(fromDirectory: ServedFixture.resources).documentSubjects())
        let resolved = subjects.subjectsByVolume
        var topic: (category: String, subcategory: String, volumes: [String])?
        search: for category in ScopeFacets.narrowingCategories(resolvedByVolume: resolved) {
            for sub in ScopeFacets.subCategoryCatalog(forCategory: category.label, resolvedByVolume: resolved) {
                let ids = ScopeFacets.volumeIds(forCategory: sub.category, subcategory: sub.subcategory, resolvedByVolume: resolved)
                    .intersection(host.indexed)
                if !ids.isEmpty {
                    topic = (category.label, sub.subcategory, ids.sorted())
                    break search
                }
            }
        }
        let found = try #require(topic, "no subject holds a fixture volume")
        let asks = Self.asks(corpusMaxYear: corpusMaxYear, topic: found)
        let read = try await ServedFixture.run { client, _ in
            var read: [(CorpusAnalyticsAnswer, CorpusAnalyticsDocuments?)] = []
            for ask in asks {
                let response = try await client.execute(uri: "/api/v1/analytics/corpus?\(ask.query)", method: .get)
                guard response.status == .ok else { throw APIParityError("\(ask): \(response.status.code) \(String(buffer: response.body))") }
                let answer = try ServedFixture.decode(CorpusAnalyticsAnswer.self, response)
                let counted = try await client.execute(uri: "/api/v1/analytics/corpus/documents?\(ask.query)", method: .get)
                read.append((answer, counted.status == .ok ? try ServedFixture.decode(CorpusAnalyticsDocuments.self, counted) : nil))
            }
            return read
        }
        var tally = (charts: 0, shares: 0, occurrences: 0, folded: 0, exact: 0, empty: 0, notices: 0, topics: 0, totals: 0)
        // What a line and a chart by decade show since the app's 1.1.1: zeros and breaks by year, by decade, by month and by
        // day; the note on whole decades; nothing in the years chosen; no date to chart; and the line beside the link.
        var line: [String: (zeros: Int, breaks: Int)] = [:]
        var said = (wholeDecades: 0, noMatches: 0, undated: 0, whole: 0, scoped: 0)
        for (ask, (answer, documents)) in zip(asks, read) {
            let kit = try await Self.kit(host, ask, corpusMaxYear: corpusMaxYear)
            let api = Self.api(answer)
            #expect(api == kit, "\(ask): \(Self.difference(api, kit))")
            switch answer.state {
            case "chart": tally.charts += 1
            case "exactUnsupported": tally.exact += 1
            default: tally.empty += 1
            }
            if answer.values.isNormalized { tally.shares += 1 }
            if answer.measure.effective == "occurrences" { tally.occurrences += 1 }
            if answer.series.contains(where: \.isOther) { tally.folded += 1 }
            if answer.measure.notice != nil { tally.notices += 1 }
            if answer.allYearsTotal != nil { tally.totals += 1 }
            let zeros = answer.curve.filter { $0.value == 0 }.count + answer.points.filter { $0.count == 0 }.count
            let breaks = max(answer.curve.last?.run ?? 0, answer.points.last?.run ?? 0)
            line[answer.axis, default: (0, 0)].zeros += zeros
            line[answer.axis, default: (0, 0)].breaks += breaks
            if answer.wholeDecades != nil { said.wholeDecades += 1 }
            if answer.notice?.title == "No Matches in These Years" { said.noMatches += 1 }
            if answer.notice?.title == "No Dates to Chart" { said.undated += 1 }
            if let named = ask.topic {
                #expect(answer.scope.label == "\(named.category) · \(named.subcategory)" && answer.scope.volumeIds == ask.volumes, "\(ask)")
                if answer.state == "chart" { tally.topics += 1 }
            }
            // The hand-off's count and dispersion are the kit's over a search the kit's hand-off makes.
            let parameters = AnalyticsSearchHandoff.parameters(
                term: ask.term, axis: ask.axis, startYear: ask.start, endYear: ask.end,
                yearsNarrowed: ask.start != 1861 || ask.end != corpusMaxYear, scopeVolumeIds: ask.volumes.map { Array(Set($0)).sorted() })
            if CorpusAnalyticsService.unsupportedExactTerms(in: ask.term).isEmpty {
                let match = try await AnalyticsSearchHandoff.match(for: parameters, in: host.search)
                // Out of the volumes the search looked in: those indexed, or a scope's among them.
                let searched = ask.volumes.map { host.indexed.intersection($0) } ?? host.indexed
                let dispersion = CorpusDispersion.make(volumeCounts: match.volumeCounts, indexedVolumeCount: searched.count)
                #expect(documents?.count == match.count, "\(ask)")
                #expect(documents?.linkTitle == "View \(CountCopy.documents(match.count, locale: Locale(identifier: "en_US")))", "\(ask)")
                #expect(documents?.dispersion == dispersion.flatMap { Self.volumesLine($0, scoped: ask.volumes != nil) }, "\(ask)")
                if documents?.dispersion != nil {
                    if ask.volumes == nil { said.whole += 1 } else { said.scoped += 1 }
                }
                #expect(documents?.search.keywords == ask.term && documents?.search.includeNotes == false
                        && documents?.search.includeSummaries == false
                        && documents?.search.dateRangeEarliest == parameters.dateRange?.earliest
                        && documents?.search.volumeIds == parameters.volumeIds, "\(ask)")
            } else {
                #expect(documents == nil, "no search is counted for \(ask.term)")
            }
        }
        // The comparison reached every kind of chart the fixtures give.
        #expect(tally.charts > 100 && tally.shares > 0 && tally.occurrences > 0 && tally.exact > 0 && tally.empty > 0, "\(tally)")
        // The fixtures hold three volumes, fewer than the fewest colours, so no chart folds a volume into Other volumes:
        // the folding is the kit's `AnalyticsSourceColoring`, which its own suites hold.
        #expect(tally.folded == 0 && tally.notices > 0 && tally.topics > 0 && tally.totals > 0, "\(tally)")
        for axis in ["byYear", "byDecade", "byMonth", "byDay"] {
            let drawn = line[axis] ?? (0, 0)
            #expect(drawn.zeros > 0 && drawn.breaks > 0, "\(axis): \(drawn)")
        }
        #expect(said.wholeDecades > 0 && said.noMatches > 0 && said.undated > 0 && said.whole > 0 && said.scoped > 0, "\(said)")
    }

    /// The line beside the link, how many volumes its documents are in, written here apart from the server's. A scope of one
    /// volume has none, since the volume is the scope.
    static func volumesLine(_ dispersion: CorpusDispersion, scoped: Bool) -> String? {
        let searched = dispersion.indexedVolumeCount
        if scoped && searched == 1 { return nil }
        let found = scoped ? "Found in \(dispersion.volumes) of the \(searched) indexed volumes in this scope."
            : "Found in \(dispersion.volumes) of \(searched) indexed volume\(searched == 1 ? "" : "s")."
        return dispersion.showsConcentration ? found + " Three of them hold \(dispersion.topThreePercent)% of these documents." : found
    }

    /// A page with no date counts in the first year its volume covers, which the server's catalogue gives the kit's service:
    /// the two prefaces that hold the word are in 1961 and in 1973, the first year of frus1969-76ve09p1's documents and its
    /// title, where that volume's id begins with 1969, a year none of its documents is from.
    @Test func aPageWithNoDateCountsInTheFirstYearItsVolumeCovers() async throws {
        let read = try await ServedFixture.run { client, _ in
            try ServedFixture.decode(CorpusAnalyticsAnswer.self,
                                     try await client.execute(uri: "/api/v1/analytics/corpus?term=declassification", method: .get))
        }
        #expect(read.segments.map(\.period) == [1961, 1973] && read.segments.map(\.count) == [1, 1])
        #expect(read.segments.map(\.seriesKey) == ["frus1961-63v06", "frus1969-76ve09p1"])
        #expect(read.table.rows.map { $0[1] } == ["1961", "1973"])
        // And so do the documents a share divides by: the curve has no period of 1969's.
        #expect(!read.curve.contains(where: { $0.period == 1969 }))
        #expect(read.curve.contains(where: { $0.period == 1973 && $0.value == 1 }))
    }

    /// A documents term spelt "occ:" and a word gets its own series from the one service the server keeps for a served
    /// index, which caches the word's occurrences apart since FRUS-Explorer#1913, where they shared a cache under that
    /// spelling: asked after the word's occurrences over the whole corpus, and before them in a scope. Each chart is the
    /// kit's from a host's own service that has cached nothing, and the two series differ, so a crossing would show.
    @Test func aTermSpeltOccAndAWordGetsItsOwnSeries() async throws {
        let corpusMaxYear = CorpusAnalyticsRoutes.corpusMaxYear(try await Host.open().catalogue)
        let scope = ["frus1961-63v06", "frus1894Nicaragua"]
        let asks = [Ask(term: "treaty", axis: .byYear, unit: .occurrences, end: corpusMaxYear),
                    Ask(term: "occ:treaty", axis: .byYear, end: corpusMaxYear),
                    Ask(term: "occ:treaty", axis: .byYear, end: corpusMaxYear, volumes: scope),
                    Ask(term: "treaty", axis: .byYear, unit: .occurrences, end: corpusMaxYear, volumes: scope)]
        let read = try await ServedFixture.run { client, _ in
            var read: [CorpusAnalyticsAnswer] = []
            for ask in asks {
                let response = try await client.execute(uri: "/api/v1/analytics/corpus?\(ask.query)", method: .get)
                guard response.status == .ok else { throw APIParityError("\(ask): \(response.status.code) \(String(buffer: response.body))") }
                read.append(try ServedFixture.decode(CorpusAnalyticsAnswer.self, response))
            }
            return read
        }
        for (ask, answer) in zip(asks, read) {
            let kit = try await Self.kit(try await Host.open(), ask, corpusMaxYear: corpusMaxYear)
            let api = Self.api(answer)
            #expect(api == kit, "\(ask): \(Self.difference(api, kit))")
        }
        #expect(read.map(\.measure.effective) == ["occurrences", "documents", "documents", "occurrences"])
        #expect(!read[0].segments.isEmpty && !read[3].segments.isEmpty, "the word's occurrences, whole and scoped")
        #expect(read[0].segments != read[1].segments && read[3].segments != read[2].segments, "the two series differ")
    }

    /// Each CSV's method block is the kit's, for the statement the app's view writes (`exportProvenance`), and its
    /// table the kit's `ChartInspectorData.csv`. So are the words under the figure of a chart over time, drawn with its curve
    /// or without, and the whole method its file carries.
    @Test func everyCSVsPreambleIsTheKits() async throws {
        let host = try await Host.open()
        let corpusMaxYear = CorpusAnalyticsRoutes.corpusMaxYear(host.catalogue)
        let asks = [
            Ask(term: "Soviet", axis: .byYear, end: corpusMaxYear),
            Ask(term: "Soviet", axis: .byDecade, normalization: .percentOfDocuments, start: 1890, end: 1965,
                volumes: ["frus1961-63v06", "frus1894Nicaragua"]),
            Ask(term: "treaty", axis: .byYear, unit: .occurrences, end: corpusMaxYear),
            Ask(term: "\"Soviet Union\"", axis: .byYear, unit: .occurrences, end: corpusMaxYear),
            Ask(term: "Khrushchev", axis: .byMonth, start: 1961, end: 1963),
            Ask(term: "Nicaragua", axis: .bySubseries, end: corpusMaxYear),
            Ask(term: "Nicaragua", axis: .byVolume, start: 1900, end: 1950),
        ]
        let zone = "America/New_York"
        let timeZone = try #require(TimeZone(identifier: zone))
        let read = try await ServedFixture.run { client, _ in
            var read: [(csv: String, answer: CorpusAnalyticsAnswer, moments: ClosedRange<Date>, disposition: String?,
                        figure: (plate: AnalyticsPlate, moments: ClosedRange<Date>)?)] = []
            for (index, ask) in asks.enumerated() {
                let answer = try ServedFixture.decode(CorpusAnalyticsAnswer.self,
                                                      try await client.execute(uri: "/api/v1/analytics/corpus?\(ask.query)", method: .get))
                let before = Date()
                let response = try await client.execute(uri: "/api/v1/analytics/corpus/export?\(ask.query)&timeZone=\(zone)", method: .get)
                let after = Date()
                #expect(response.status == .ok && response.headers[.contentType] == "text/csv; charset=utf-8", "\(ask)")
                // Every other figure with its curve. A breakdown has no figure.
                let figureBefore = Date()
                let drawn = try await client.execute(
                    uri: "/api/v1/analytics/corpus/plate?\(ask.query)&timeZone=\(zone)&fitLine=\(index.isMultiple(of: 2))", method: .get)
                let figureAfter = Date()
                var figure: (plate: AnalyticsPlate, moments: ClosedRange<Date>)?
                if ask.axis.isDateBased {
                    figure = (try ServedFixture.decode(AnalyticsPlate.self, drawn), figureBefore...figureAfter)
                } else {
                    #expect(drawn.status == .notFound, "\(ask) has no figure")
                }
                read.append((String(buffer: response.body), answer, before...after, response.headers[.contentDisposition], figure))
            }
            return read
        }
        // The statement is the kit's builder's since Copy-1b (`CorpusAnalyticsExport.provenance`), over the volumes the
        // fixture index holds, indexed on a server and set against the catalogue the server reads (L118): no listing read, so
        // the three volumes claim nothing of the series.
        let indexed = AnalyticsProvenance.IndexedVolumes(
            indexedVolumeIds: Set(ParityFixtures.volumes),
            catalog: AnalyticsProvenance.SeriesCatalog(offeredVolumeIds: Set(host.catalogue.map(\.volumeId)), listing: nil),
            place: .server)
        #expect(indexed.count == ParityFixtures.volumes.count && indexed.coverage == nil)
        // The volumes are this server's, not a device's, and the day and the hour are the reader's.
        let locale = Locale(identifier: "en_US")
        let server = AnalyticsProvenance.Host(appVersion: "for Teams \(FRUSLightVersion.string)", place: .server, locale: locale,
                                              calendar: Calendar(identifier: .gregorian), timeZone: timeZone)
        for (index, (ask, (csv, answer, moments, disposition, figure))) in zip(asks, read).enumerated() {
            let unit: AnalyticsValueUnit = AnalyticsValueUnit(rawValue: answer.measure.effective) ?? .documents
            let scopeLabel = ask.volumes == nil ? nil : "Selected volumes"
            #expect(answer.figureTitle == CorpusAnalyticsExport.figureTitle(terms: [ask.term], axis: ask.axis, locale: locale), "\(ask)")
            // The years chosen cut a decade of a chart by decade, which then counts it whole.
            let cut = ask.axis == .byDecade && (ask.start % 10 != 0 || ask.end % 10 != 9)
            func statement(_ date: Date, showsFitLine: Bool) -> AnalyticsProvenance {
                var statement = CorpusAnalyticsExport.provenance(
                    terms: [ask.term], axis: ask.axis, scopeLabel: scopeLabel, indexedVolumes: indexed,
                    yearRange: ask.start...ask.end, isNormalized: answer.values.isNormalized,
                    normalizationMode: ask.normalization, unit: unit, showsFitLine: showsFitLine, decadesAreCut: cut,
                    locale: locale, timeZone: timeZone)
                statement.exportDate = date
                return statement
            }
            // The figure's words, each line under its role, and the method in its file, at either minute's rendering.
            if let figure {
                let words = figure.plate.lines.map { "\($0.role): \($0.text)" }
                let kits = [figure.moments.lowerBound, figure.moments.upperBound].map {
                    statement($0, showsFitLine: index.isMultiple(of: 2))
                }
                let isTheKits = kits.contains { kit in
                    kit.plateLines(for: server).map { "\($0.role): \($0.text)" } == words && kit.methodText(for: server) == figure.plate.method
                }
                #expect(isTheKits, "\(ask): \(words)")
                #expect(words.contains { $0.contains("in the 3 volumes this server has indexed") }, "\(ask): \(words)")
            }
            let lines = csv.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            let written = Array(lines.prefix { $0.hasPrefix("#") })
            // The moment is the export's, between the request's start and end: either minute's rendering.
            let preambles = [moments.lowerBound, moments.upperBound].map { statement($0, showsFitLine: true).csvPreambleLines(for: server) }
            #expect(preambles.contains(written), "\(ask): \(written)")
            // Each line of it a quoted cell, so a comma in one makes no column; and what the statement says of its years, its
            // volumes and what it counts, in the words a reader of the file meets.
            #expect(written.allSatisfy { $0 == "#" || ($0.hasPrefix("#,\"") && $0.hasSuffix("\"")) }, "\(ask): \(written)")
            let method = written.joined(separator: "\n")
            #expect(method.contains("the 3 volumes indexed on this server") && !csv.contains("on this device"), "\(ask): \(written)")
            #expect(method.contains("counted in whole decades (1890–1969)") == (ask.axis == .byDecade), "\(ask): \(written)")
            let table = ChartInspectorData(id: "corpus", title: answer.table.title, columns: answer.table.columns,
                                           rowCells: answer.table.rows)
            #expect(Array(lines.dropFirst(written.count)).joined(separator: "\n") == table.csv + "\n", "\(ask)")
            #expect(disposition?.hasPrefix("attachment; filename=\"FRUS-Analytics-") == true && disposition?.contains(".csv") == true,
                    "\(ask): \(disposition ?? "")")
        }
    }
}
