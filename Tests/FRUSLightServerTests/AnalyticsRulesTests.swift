// Corpus Analytics' and Chronology's rules (PLAN's S24f) over values the fixtures cannot give: a chart of more
// volumes than colours, whose rest fold into Other volumes; the curve's zeros and breaks beside chosen gaps; the years
// that cut a decade; the words for years, scopes and volumes; the legend's filter to Other volumes; and a range of more
// documents than Chronology's cap, whose chart is drawn from the aggregate counts with the true total, or from the rows
// when the counts give nothing.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@testable import FRUSCoreKit
@testable import FRUSLightAPI

@Suite struct AnalyticsRulesTests {
    /// Eight volumes' matches in 1962, the first the most, at six colours: five volumes and Other volumes.
    @Test func moreVolumesThanColoursFoldIntoOtherVolumes() throws {
        let resources = try TestResources.value()
        let volumes = (1...8).map { "frus1961-63v0\($0)" }
        let yearVolumes = volumes.enumerated().map { YearVolumeFrequency(year: 1962, volumeId: $0.element, count: 10 - $0.offset) }
        let total = yearVolumes.reduce(0) { $0 + $1.count }
        let loaded = CorpusAnalyticsView.Loaded(
            years: [YearFrequency(year: 1962, count: total)], decades: [DecadeFrequency(decadeStart: 1960, count: total)],
            months: [], days: [], subseries: [SubseriesFrequency(subseries: "1961-63", count: total)],
            volumes: volumes.map { VolumeFrequency(volumeId: $0, count: 1) }, yearVolumes: yearVolumes,
            occurrenceYears: nil, occurrenceYearVolumes: [], totalsByYear: [1962: 100], totalsByDecade: [1960: 100],
            availability: .available(stem: "treati"))
        let ask = CorpusAnalyticsAsk(term: "treaties", axis: .byYear, start: 1861, end: 1992, colors: 6)
        let view = CorpusAnalyticsView(ask: ask, loaded: loaded, corpusMaxYear: 1992, indexedVolumeIds: Set(volumes),
                                       volumeTitle: { CorpusAnalyticsRoutes.volumeTitle($0, resources: resources) },
                                       sourceTitle: { CorpusAnalyticsRoutes.sourceTitle($0, resources: resources) })
        let answer = view.answer()
        #expect(answer.series.map(\.key) == Array(volumes.prefix(5)) + ["__other__"])
        let other = try #require(answer.series.last)
        #expect(other.isOther && other.title == "Other volumes" && other.total == 5 + 4 + 3 && other.totalLabel == "12 docs")
        #expect(answer.series.dropLast().allSatisfy { !$0.isOther && $0.title.contains("1961-63") })
        #expect(answer.segments.first { $0.seriesKey == "__other__" }?.count == 12)
        #expect(answer.segments.reduce(0) { $0 + $1.count } == total && answer.footnote == "52 documents matched")
        // Seven colours fold two volumes; twelve fold none.
        let seven = CorpusAnalyticsView(ask: CorpusAnalyticsAsk(term: "treaties", start: 1861, end: 1992, colors: 7), loaded: loaded,
                                        corpusMaxYear: 1992, indexedVolumeIds: Set(volumes), volumeTitle: { $0 }, sourceTitle: { $0 }).answer()
        #expect(seven.series.count == 7 && seven.series.last?.total == 4 + 3)
        let twelve = CorpusAnalyticsView(ask: CorpusAnalyticsAsk(term: "treaties", start: 1861, end: 1992, colors: 12), loaded: loaded,
                                         corpusMaxYear: 1992, indexedVolumeIds: Set(volumes), volumeTitle: { $0 }, sourceTitle: { $0 }).answer()
        #expect(twelve.series.count == 8 && !twelve.series.contains(where: \.isOther))
        // The legend's counts are singular at one, and grouped.
        #expect([1, 12_067].map { CorpusAnalyticsView.legendCount($0, unit: .documents) } == ["1 doc", "12,067 docs"])
        #expect([1, 12_067].map { CorpusAnalyticsView.legendCount($0, unit: .occurrences) } == ["1 occurrence", "12,067 occurrences"])
    }

    // MARK: The curve, the decades and the words

    /// A term's chart by `axis` over the years `start` to `end`, from its documents in one volume by year, by month and by
    /// day, and what the scope holds: the documents of each year, and the months and days with any.
    static func answer(_ axis: AnalyticsChartAxis, _ start: Int = 1861, _ end: Int = 1992, term: String = "sputnik",
                       years: [Int: Int] = [:], held: [Int: Int] = [:], months: [(String, Int)] = [], heldMonths: [String] = [],
                       days: [(String, Int)] = [], heldDays: [String] = [], values: AnalyticsNormalizationMode = .raw,
                       scope: CorpusAnalyticsAsk.ResolvedScope = .wholeCorpus) -> CorpusAnalyticsAnswer {
        func decades(_ counts: [Int: Int]) -> [Int: Int] {
            Dictionary(counts.map { ($0.key / 10 * 10, $0.value) }, uniquingKeysWith: +)
        }
        let calendar = Calendar(identifier: .gregorian)
        func date(_ label: String) -> Date {
            let parts = label.split(separator: "-").compactMap { Int($0) }
            return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts.count > 2 ? parts[2] : 1)) ?? .distantPast
        }
        let loaded = CorpusAnalyticsView.Loaded(
            years: years.sorted { $0.key < $1.key }.map { YearFrequency(year: $0.key, count: $0.value) },
            decades: decades(years).sorted { $0.key < $1.key }.map { DecadeFrequency(decadeStart: $0.key, count: $0.value) },
            months: months.map { MonthFrequency(date: date($0.0), label: $0.0, count: $0.1) },
            days: days.map { DayFrequency(date: date($0.0), label: $0.0, count: $0.1) },
            subseries: [], volumes: [],
            yearVolumes: years.sorted { $0.key < $1.key }.map { YearVolumeFrequency(year: $0.key, volumeId: "frus1955-57v11", count: $0.value) },
            occurrenceYears: nil, occurrenceYearVolumes: [], totalsByYear: held, totalsByDecade: decades(held),
            datedPeriods: .init(months: heldMonths.compactMap { PeriodNumber.month(of: $0) }, days: heldDays.compactMap { PeriodNumber.day(of: $0) }),
            availability: .available(stem: term))
        let ask = CorpusAnalyticsAsk(term: term, axis: axis, normalization: values, start: start, end: end, scope: scope)
        return CorpusAnalyticsView(ask: ask, loaded: loaded, corpusMaxYear: 1992, indexedVolumeIds: ["frus1955-57v11", "frus1955-57v24"],
                                   volumeTitle: { $0 }, sourceTitle: { $0 }).answer()
    }

    /// Between its matches the curve stands at zero in a year that held documents, and breaks at one that held none; a
    /// stretch of zeros is its two ends; and by month and by day alike, within the years chosen.
    @Test func theCurveStandsAtZeroAndBreaksWhereNothingCouldMatch() throws {
        let years = [1950: 2, 1953: 1], held = [1950: 5, 1951: 3, 1952: 4, 1953: 2, 1955: 6]
        let byYear = Self.answer(.byYear, years: years, held: held)
        #expect(byYear.curve == [.init(period: 1950, value: 2, run: 0), .init(period: 1951, value: 0, run: 0), .init(period: 1952, value: 0, run: 0),
                                 .init(period: 1953, value: 1, run: 0), .init(period: 1955, value: 0, run: 1)])
        // The bars, the table and the count are the matches' alone.
        #expect(byYear.segments.map(\.period) == [1950, 1953] && byYear.table.rows.count == 2 && byYear.footnote == "3 documents matched")
        let share = Self.answer(.byYear, years: years, held: held, values: .percentOfDocuments)
        #expect(share.curve.map(\.value) == [40, 0, 0, 50, 0] && share.curve.map(\.run) == [0, 0, 0, 0, 1])
        let long = Self.answer(.byYear, years: [1950: 1, 1960: 2], held: Dictionary(uniqueKeysWithValues: (1950...1960).map { ($0, 9) }))
        #expect(long.curve.map(\.period) == [1950, 1951, 1959, 1960] && Set(long.curve.map(\.run)) == [0])
        // By decade, whole decades: a decade with documents and no match between two with matches is a zero, not a gap.
        let byDecade = Self.answer(.byDecade, years: [1941: 3, 1962: 4], held: [1941: 5, 1955: 5, 1962: 5, 1983: 5])
        #expect(byDecade.curve == [.init(period: 1940, value: 3, run: 0), .init(period: 1950, value: 0, run: 0), .init(period: 1960, value: 4, run: 0),
                                   .init(period: 1980, value: 0, run: 1)])

        let months = [("1954-10", 4), ("1955-01", 1)], heldMonths = ["1954-10", "1954-11", "1954-12", "1955-01", "1955-03"]
        let byMonth = Self.answer(.byMonth, months: months, heldMonths: heldMonths)
        #expect(byMonth.points == [.init(label: "1954-10", count: 4, run: 0), .init(label: "1954-11", count: 0, run: 0),
                                   .init(label: "1954-12", count: 0, run: 0), .init(label: "1955-01", count: 1, run: 0),
                                   .init(label: "1955-03", count: 0, run: 1)])
        let later = Self.answer(.byMonth, 1955, 1955, months: months, heldMonths: heldMonths)
        #expect(later.points == [.init(label: "1955-01", count: 1, run: 0), .init(label: "1955-03", count: 0, run: 1)])
        #expect(later.footnote == "1 document matched" && later.allYearsTotal == "5 in all years" && later.notice == nil)

        let days = [("1954-12-30", 2), ("1955-01-02", 1)], heldDays = ["1954-12-30", "1954-12-31", "1955-01-01", "1955-01-02", "1955-01-04"]
        let labels = ["1954-12-30", "1954-12-31", "1955-01-01", "1955-01-02", "1955-01-04"]
        let byDay = Self.answer(.byDay, 1954, 1956, days: days, heldDays: heldDays)
        #expect(byDay.points.map(\.label) == labels && byDay.points.map(\.count) == [2, 0, 0, 1, 0] && byDay.points.map(\.run) == [0, 0, 0, 0, 1])
        // Over the whole series a day is a fortieth of a point, so a gap of two is not one the curve breaks at.
        let series = Self.answer(.byDay, days: days, heldDays: heldDays)
        #expect(series.points.map(\.label) == labels && Set(series.points.map(\.run)) == [0])
        // A month and a day with no match are named as the index names one with a match, before 1970 as after it.
        for day in ["1861-01-01", "1900-02-28", "1952-02-29", "1969-12-31", "1970-01-01", "1992-12-31"] {
            let number = try #require(PeriodNumber.day(of: day)), month = try #require(PeriodNumber.month(of: day))
            #expect(CorpusAnalyticsView.label(ofDay: number) == day && CorpusAnalyticsView.label(ofMonth: month) == String(day.prefix(7)))
        }
    }

    /// A chart by decade counts whole decades, on an axis with room for the first bar and the last, and says so where the
    /// years chosen cut one; the years a chart starts with are no one's choice.
    @Test func aChartByDecadeSaysWhereTheYearsCutOne() throws {
        let years = [1951: 2, 1954: 1, 1962: 4], held = [1951: 9, 1954: 9, 1962: 9]
        for (start, end, named) in [(1953, 1961, "1953–1961"), (1950, 1961, "1950–1961"), (1953, 1969, "1953–1969"), (1955, 1955, "1955"),
                                    (1950, 1969, nil), (1950, 1959, nil), (1861, 1992, nil)] as [(Int, Int, String?)] {
            let answer = Self.answer(.byDecade, start, end, years: years, held: held)
            #expect(answer.wholeDecades == named.map { "By Decade counts whole decades, so this chart includes years outside \($0)." }, "\(start)–\(end)")
            #expect(Self.answer(.byYear, start, end, years: years, held: held).wholeDecades == nil, "\(start)–\(end)")
        }
        let cut = Self.answer(.byDecade, 1953, 1961, years: years, held: held)
        #expect(cut.decadeAxis?.start == 1945 && cut.decadeAxis?.end == 1965 && cut.decadeAxis?.decades == [1950, 1960])
        #expect(cut.segments.map { [$0.period, $0.count] } == [[1950, 3], [1960, 4]] && cut.curve.map(\.value) == [3, 4])
        #expect(cut.table.rows.map { Array($0.dropFirst().prefix(2)) } == [["1950s", "3"], ["1960s", "4"]] && cut.footnote == "7 documents matched")
        #expect(Self.answer(.byYear, 1953, 1961, years: years, held: held).decadeAxis == nil)
    }

    /// What stands in place of an empty chart, and what a chart of shares divides by.
    @Test func theWordsForYearsScopesAndShares() throws {
        let days = [("1954-12-30", 2)], months = [("1954-12", 2)]
        for axis in [AnalyticsChartAxis.byMonth, .byDay] {
            let years = Self.answer(axis, 1960, 1969, term: "\"cold war\"", years: [1954: 2], months: months, days: days)
            #expect(years.points.isEmpty && years.notice?.title == "No Matches in These Years")
            #expect(years.notice?.detail == "No document dated from 1960 to 1969 matches “cold war.” Choose other years above the chart.")
            #expect(years.footnote == "0 documents matched" && years.allYearsTotal == "2 in all years")
            let year = Self.answer(axis, 1960, 1960, years: [1954: 2], months: months, days: days)
            #expect(year.notice?.detail == "No document dated in 1960 matches “sputnik.” Choose other years above the chart.")
            // Its only documents have no date: a year is no answer, and there is no count to give.
            let undated = Self.answer(axis, 1960, 1969, years: [1954: 2])
            #expect(undated.notice?.title == "No Dates to Chart" && undated.footnote == nil && undated.allYearsTotal == nil)
            #expect(Self.answer(axis, years: [1954: 2], months: months, days: days).notice == nil)
        }
        let scope = CorpusAnalyticsAsk.ResolvedScope.volumes(["frus1955-57v24"], label: "1955–1957, Volume XXIV")
        for (term, whole, scoped) in [
            ("sputnik", "No indexed documents match “sputnik.”", "No indexed document in this scope matches “sputnik.” Choose another scope above the chart."),
            ("\"cold war\"", "No indexed documents match “cold war.”", "No indexed document in this scope matches “cold war.” Choose another scope above the chart."),
        ] {
            #expect(Self.answer(.byYear, term: term).stateDetail == whole && Self.answer(.byYear, term: term, scope: scope).stateDetail == scoped)
            #expect(Self.answer(.byYear, term: term).stateTitle == "No Results" && Self.answer(.byYear, term: term).state == "empty")
        }
        for (axis, scope, caption) in [
            (.byYear, .wholeCorpus, "The chart divides each year’s matches by all of that year’s documents in the volumes this server has indexed."),
            (.byYear, scope, "The chart divides each year’s matches by all of that year’s documents in this scope’s indexed volumes."),
            (.byDecade, .wholeCorpus, "The chart divides each decade’s matches by all of that decade’s documents in the volumes this server has indexed."),
            (.byDecade, scope, "The chart divides each decade’s matches by all of that decade’s documents in this scope’s indexed volumes."),
        ] as [(AnalyticsChartAxis, CorpusAnalyticsAsk.ResolvedScope, String)] {
            #expect(Self.answer(axis, years: [1954: 2], held: [1954: 4], values: .percentOfDocuments, scope: scope).normalizationCaption == caption)
            #expect(Self.answer(axis, years: [1954: 2], held: [1954: 4], scope: scope).normalizationCaption == nil)
        }
    }

    /// How many of the volumes searched the documents are in, and how many the top three hold, where that says something.
    @Test func theVolumesTheDocumentsAreIn() throws {
        for (counts, searched, scoped, line) in [
            ([2], 1, true, nil), ([2], 1, false, "Found in 1 of 1 indexed volume."), ([5, 1], 3, false, "Found in 2 of 3 indexed volumes."),
            ([5, 1], 2, true, "Found in 2 of the 2 indexed volumes in this scope."),
            // Three volumes hold every document of three, which is no news; three of five hold 75% of these.
            ([10, 10, 10], 1_200, false, "Found in 3 of 1,200 indexed volumes."),
            ([10, 10, 10, 5, 5], 1_200, false, "Found in 5 of 1,200 indexed volumes. Three of them hold 75% of these documents."),
            ([10, 10, 10, 5, 5], 9, true, "Found in 5 of the 9 indexed volumes in this scope. Three of them hold 75% of these documents."),
            (Array(repeating: 1, count: 20), 1_200, false, "Found in 20 of 1,200 indexed volumes."),
        ] as [([Int], Int, Bool, String?)] {
            let dispersion = try #require(CorpusDispersion.make(volumeCounts: counts, indexedVolumeCount: searched))
            #expect(CorpusAnalyticsView.volumesLine(dispersion, scoped: scoped) == line, "\(counts) of \(searched)")
        }
    }

    // MARK: Chronology

    static func row(_ volume: String, _ document: String, _ date: String, max: String? = nil, editorial: Bool = false) -> ChronologyRow {
        ChronologyRow(volumeId: volume, documentId: document, header: "\(document). Telegram", dateline: nil, summary: nil,
                      dateISO: date, dateISOMax: max, precision: .day, certainty: .exact, isEditorialNote: editorial,
                      isFrontMatter: false, documentNumber: nil)
    }

    /// The legend's Other volumes keeps the rows of every volume without a colour of its own (`rowMatchesFilter`).
    @Test func theOtherVolumesFilterKeepsTheFoldedVolumes() throws {
        let resources = try TestResources.value()
        let rules = ChronologyViewRules(seriesKeys: ["frus1961-63v06", "frus1894Nicaragua", chronologyOtherSeriesKey],
                                        selected: chronologyOtherSeriesKey, resources: resources)
        #expect(!rules.rowMatchesFilter(Self.row("frus1961-63v06", "d1", "1962-10-22")))
        #expect(rules.rowMatchesFilter(Self.row("frus1969-76v01", "d1", "1969-01-20")))
        #expect(rules.seriesTitle(chronologyOtherSeriesKey) == "Other volumes")
        #expect(ChronologyViewRules.banner(rules.seriesTitle(chronologyOtherSeriesKey)) == "Showing Other volumes only")
        // A section left with no row is dropped, and the others' counts are of the rows that stay.
        let groups = ChronologyGrouping.group([Self.row("frus1961-63v06", "d1", "1962-10-22"), Self.row("frus1969-76v01", "d2", "1962-10-22"),
                                               Self.row("frus1961-63v06", "d3", "1962-10-23")], viewBucket: .day, ascending: true)
        let shown = rules.displayedGroups(groups)
        #expect(shown.map(\.bucketKey) == ["1962-10-22"] && shown.first?.count == 1 && shown.first?.volumeCount == 1)
    }

    /// A range of more documents than the cap: the list holds the first 5,000, and the chart and the total come from
    /// the aggregate counts, as `reload()` takes them; with no counts, the chart is the rows'.
    @Test func aCappedRangesChartIsTheAggregateCounts() throws {
        let resources = try TestResources.value()
        let calendar = Calendar(identifier: .gregorian)
        let start = try #require(ChronologyRoutes.isoDayDate("1962-10-01"))
        let end = try #require(ChronologyRoutes.isoDayDate("1962-10-31"))
        let rows = (0..<ChronologyGrouping.loadLimit).map { index in
            Self.row(index % 3 == 0 ? "frus1961-63v06" : "frus1961-63v11", "d\(index)", String(format: "1962-10-%02d", 1 + index % 31))
        }
        let counts: [(bucketKey: String, volumeId: String, count: Int)] = (1...31).flatMap { day in
            [(String(format: "1962-10-%02d", day), "frus1961-63v06", 100), (String(format: "1962-10-%02d", day), "frus1961-63v11", 150)]
        }
        let ask = ChronologyAsk(start: start, end: end)
        let capped = ChronologyRoutes.assemble(ask, rows: rows, counts: counts, startDay: calendar.startOfDay(for: start),
                                               endDay: calendar.startOfDay(for: end), resources: resources)
        #expect(capped.isCapped && capped.chartShowsFullDistribution && capped.granularity == "day")
        #expect(capped.totalShown == 31 * 250)
        #expect(capped.summary == "7,750 documents. The chart shows them all, and the list the first 5,000. Choose fewer days to see the rest.")
        #expect(capped.buckets.count == 31 && capped.buckets.first?.key == "1962-10-01" && capped.buckets.first?.total == 250)
        #expect(capped.buckets.first?.label == "October 1, 1962" && capped.buckets.first?.date == "1962-10-01")
        #expect(capped.series.map(\.key) == ["frus1961-63v11", "frus1961-63v06"] && capped.series.map(\.total) == [31 * 150, 31 * 100])
        // The list is the rows', capped, in their sections.
        #expect(capped.groups.reduce(0) { $0 + $1.count } == ChronologyGrouping.loadLimit && capped.groups.count == 31)
        #expect(capped.groups.first?.showAll == "Show all \(capped.groups.first?.count ?? 0) documents on this date")
        // No counts: the chart is the rows', and the summary says the list is cut short.
        let fallback = ChronologyRoutes.assemble(ask, rows: rows, counts: [], startDay: calendar.startOfDay(for: start),
                                                 endDay: calendar.startOfDay(for: end), resources: resources)
        #expect(fallback.isCapped && !fallback.chartShowsFullDistribution && fallback.totalShown == ChronologyGrouping.loadLimit)
        #expect(fallback.summary == "5,000 documents. The list shows the first 5,000. Choose fewer days to see the rest.")
        #expect(fallback.buckets.reduce(0) { $0 + $1.total } == ChronologyGrouping.loadLimit)
        // A range the list holds whole has its count alone.
        let small = ChronologyRoutes.assemble(ask, rows: Array(rows.prefix(1)), counts: [], startDay: calendar.startOfDay(for: start),
                                              endDay: calendar.startOfDay(for: end), resources: resources)
        #expect(small.summary == "1 document" && !small.isCapped)
        // The exported statement says what the chart leaves out, and, where the whole range's counts could not be read, that
        // it counts the listed documents alone.
        let indexed = resources.indexedVolumes(["frus1961-63v06", "frus1961-63v11"])
        #expect(ChronologyRoutes.provenance(capped, indexedVolumes: indexed, exportDate: start).extraCaveats == ChronologyViewRules.leftOut)
        #expect(ChronologyRoutes.provenance(small, indexedVolumes: indexed, exportDate: start).extraCaveats == ChronologyViewRules.leftOut)
        #expect(ChronologyRoutes.provenance(fallback, indexedVolumes: indexed, exportDate: start).extraCaveats
                == ChronologyViewRules.leftOut + ["The chart counts only the first 5,000 documents listed for the range."])
    }

    /// The two kinds a list sets apart, read whole when it is capped, are what the sections show, whatever the capped rows
    /// hold of them; with none given, the rows' own are, since the rows are then all of the range's.
    @Test func aCappedListsSectionsAreTheWholeRangesDocuments() throws {
        let resources = try TestResources.value()
        let calendar = Calendar(identifier: .gregorian)
        let start = try #require(ChronologyRoutes.isoDayDate("1962-10-01"))
        let end = try #require(ChronologyRoutes.isoDayDate("1962-10-31"))
        let before = Self.row("frus1961-63v06", "before", "1962-09-25", max: "1962-10-05")
        let after = Self.row("frus1961-63v11", "after", "1962-10-30", max: "1962-11-05")
        let long = Self.row("frus1961-63v11", "long", "1962-10-20", max: "1964-01-01", editorial: true)
        let placed = (1..<ChronologyGrouping.loadLimit).map { Self.row("frus1961-63v06", "d\($0)", "1962-10-01") }
        func assemble(_ rows: [ChronologyRow], whole: (spanning: [ChronologyRow], overflow: [ChronologyRow])? = nil,
                      series: String? = nil) -> ChronologyAnswer {
            ChronologyRoutes.assemble(ChronologyAsk(start: start, end: end, series: series), rows: rows, whole: whole, counts: [],
                                      startDay: calendar.startOfDay(for: start), endDay: calendar.startOfDay(for: end), resources: resources)
        }
        let capped = assemble([before] + placed, whole: ([long], [before, after]))
        #expect(capped.isCapped && capped.spanning?.rows.map(\.documentId) == ["long"] && capped.overflow?.rows.map(\.documentId) == ["before", "after"])
        #expect(capped.spanning?.rows.first?.spanLabel == "1962–1964")
        #expect(capped.overflow?.rows.map(\.spanLabel) == ["begins 1962 · before range", "ends 1962 · after range"])
        #expect(capped.overflow?.footer == "These documents are dated to a span that starts before your range or ends after it, so they’re listed here, not on the chart.")
        let filtered = assemble([before] + placed, whole: ([long], [before, after]), series: "frus1961-63v06")
        #expect(filtered.spanning == nil && filtered.overflow?.rows.map(\.documentId) == ["before"])
        let whole = assemble([after, before, long])
        #expect(!whole.isCapped && whole.spanning?.rows.count == 1 && whole.overflow?.rows.map(\.documentId) == ["before", "after"])
    }
}
