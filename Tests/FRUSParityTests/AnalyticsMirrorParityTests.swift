// Corpus Analytics' and Chronology's mirrors (PLAN's S24f): what the app's views decide between the kit and the
// screen, which the server's CorpusAnalytics.swift and Chronology.swift and the browser app's analyticsRules.ts and
// screens mirror, held line by line to the app's source, and the app's words, each where the app's source writes it
// under its key, and where the server or copy.ts writes it. A change upstream to one of these lines fails here, and
// says which mirror to bring to it.

import FRUSCoreKit
import FRUSParity
import Foundation
import Testing

@testable import FRUSLightAPI

@Suite struct AnalyticsMirrorParityTests {
    private static let corpusView = "Analytics/AnalyticsView.swift"
    /// The app's sentences with a term, a year or a count.
    private static let corpusCopy = "Analytics/CorpusAnalyticsCopy.swift"
    private static let corpusServer = "Sources/FRUSLightAPI/CorpusAnalytics.swift"
    private static let corpusScreen = "web:analytics/CorpusAnalyticsScreen.tsx"
    private static let chrome = "Analytics/AnalyticsChartChrome.swift"
    private static let rules = "web:analytics/analyticsRules.ts"
    private static let chronologyModel = "Chronology/ChronologyViewModel.swift"
    private static let chronologyView = "Chronology/ChronologyView.swift"
    private static let chronologyCopy = "Chronology/ChronologyCopy.swift"
    private static let chronologyServer = "Sources/FRUSLightAPI/Chronology.swift"
    private static let chronologyScreen = "web:analytics/ChronologyScreen.tsx"
    private static let boot = "App/BootPlaceholderView.swift"
    private static let copy = "web:copy.ts"

    static func app(_ path: String) throws -> String { try ProjectHistoryParityTests.app(path) }
    static func kit(_ path: String) throws -> String { try ProjectHistoryParityTests.kit(path) }
    static func server(_ path: String) throws -> String { try ProjectHistoryParityTests.server(path) }
    static func web(_ path: String) throws -> String { try ProjectHistoryParityTests.web(path) }

    /// The view's rules the server mirrors, the app's line beside the server's.
    @Test func corpusAnalyticsRulesAreTheApps() throws {
        let view = try Self.app("Analytics/AnalyticsView.swift")
        let server = try Self.server("Sources/FRUSLightAPI/CorpusAnalytics.swift")
        let pairs: [(app: String, server: String)] = [
            ("yearRangeStart != 1861 || yearRangeEnd != corpusMaxYear", "start != 1861 || end != corpusMaxYear"),
            // The server calls the kit's `CorpusAnalyticsExport` rules and builders where the view does, since FRUS-Explorer#2181.
            ("private var normalizationApplies: Bool { CorpusAnalyticsExport.normalizationApplies(to: chartAxis) }",
             "static func normalizationApplies(_ chartAxis: AnalyticsChartAxis) -> Bool { CorpusAnalyticsExport.normalizationApplies(to: chartAxis) }"),
            ("private var measureApplies: Bool { chartAxis == .byYear || chartAxis == .byDecade }",
             "static func measureApplies(_ chartAxis: AnalyticsChartAxis) -> Bool { chartAxis == .byYear || chartAxis == .byDecade }"),
            ("guard storedValueUnit == .occurrences, measureApplies, occurrenceAvailability.isAvailable else { return .documents } return .occurrences",
             "guard ask.unit == .occurrences, Self.measureApplies(axis), loaded.availability.isAvailable else { return .documents } return .occurrences"),
            // The browser draws the chart and its table at once, so its mode is the chart's.
            ("CorpusAnalyticsExport.isNormalized(axis: chartAxis, showsChart: viewMode == .chart, unit: valueUnit, mode: effectiveNormalizationMode)",
             "CorpusAnalyticsExport.isNormalized(axis: axis, showsChart: true, unit: valueUnit, mode: ask.normalization)"),
            ("guard isNormalized else { return Double(count) } guard let total = totals[period], total > 0 else { return nil } return Double(count) / Double(total) * 100.0",
             "guard isNormalized else { return Double(count) } guard let total = totals[period], total > 0 else { return nil } return Double(count) / Double(total) * 100.0"),
            ("valueUnit == .occurrences ? (occurrenceYearDataByTerm[term] ?? []) : (yearDataByTerm[term] ?? [])",
             "valueUnit == .occurrences ? (loaded.occurrenceYears ?? []) : loaded.years"),
            ("guard valueUnit == .occurrences else { return decadeDataByTerm[term] ?? [] }",
             "guard valueUnit == .occurrences else { return loaded.decades }"),
            ("for entry in occurrenceYearDataByTerm[term] ?? [] { byDecade[(entry.year / 10) * 10, default: 0] += entry.count }",
             "for entry in loaded.occurrenceYears ?? [] { byDecade[(entry.year / 10) * 10, default: 0] += entry.count }"),
            // The kit's type, whose initialiser is public since FRUS-Explorer#1928.
            ("return byDecade .map { DecadeFrequency(decadeStart: $0.key, count: $0.value) } .sorted { $0.decadeStart < $1.decadeStart }",
             "return byDecade .map { DecadeFrequency(decadeStart: $0.key, count: $0.value) } .sorted { $0.decadeStart < $1.decadeStart }"),
            ("return yearData.filter { $0.year >= yearRangeStart && $0.year <= yearRangeEnd }",
             "return yearData.filter { $0.year >= yearRangeStart && $0.year <= yearRangeEnd }"),
            ("let bucketEnd = d.decadeStart + 9 return bucketEnd >= yearRangeStart && d.decadeStart <= yearRangeEnd",
             "let bucketEnd = d.decadeStart + 9 return bucketEnd >= yearRangeStart && d.decadeStart <= yearRangeEnd"),
            ("let y = cal.component(.year, from: m.date) return y >= yearRangeStart && y <= yearRangeEnd",
             "let y = cal.component(.year, from: m.date) return y >= yearRangeStart && y <= yearRangeEnd"),
            ("guard let y = d.year else { return false } return y >= yearRangeStart && y <= yearRangeEnd",
             "guard let y = d.year else { return false } return y >= yearRangeStart && y <= yearRangeEnd"),
            // The bars are the kit's rule for one term (FRUS-Explorer#2335), over the series in the unit counted, in the years
            // chosen or the whole decades that meet them.
            ("AnalyticsSourceColoring.termSegments( documents: yearVolumeData, occurrences: occurrenceYearVolumeData, unit: valueUnit, axis: chartAxis, years: yearRangeStart...yearRangeEnd, seriesCount: seriesCount)",
             "AnalyticsSourceColoring.termSegments( documents: loaded.yearVolumes, occurrences: loaded.occurrenceYearVolumes, unit: valueUnit, axis: axis, years: chosenYears, seriesCount: ask.colors)"),
            ("return yearData.isEmpty && decadeData.isEmpty && monthData.isEmpty && dayData.isEmpty && subseriesData.isEmpty && volumeData.isEmpty",
             "yearData.isEmpty && decadeData.isEmpty && loaded.months.isEmpty && loaded.days.isEmpty && loaded.subseries.isEmpty && loaded.volumes.isEmpty"),
            ("case .byMonth: return filteredMonthData.reduce(0) { $0 + $1.count } case .byDay: return filteredDayData.reduce(0) { $0 + $1.count } case .bySubseries: return subseriesData.reduce(0) { $0 + $1.count } case .byVolume: return volumeData.reduce(0) { $0 + $1.count }",
             "case .byMonth: return filteredMonthData.reduce(0) { $0 + $1.count } case .byDay: return filteredDayData.reduce(0) { $0 + $1.count } case .bySubseries: return loaded.subseries.reduce(0) { $0 + $1.count } case .byVolume: return loaded.volumes.reduce(0) { $0 + $1.count }"),
            // The heading over the chart is the title of what it saves, the kit's.
            ("private var exportFigureTitle: String { CorpusAnalyticsExport.figureTitle(terms: committedTerms, axis: chartAxis) }",
             "var exportFigureTitle: String { CorpusAnalyticsExport.figureTitle(terms: [committedTerm], axis: axis, locale: SearchItem.locale) }"),
            ("case .byYear: points = filteredYearData(for: term).map { CorpusSeriesPoint(periodLabel: \"\\($0.year)\", denominatorKey: $0.year, count: $0.count) }",
             "case .byYear: points = filteredYearData.map { CorpusSeriesPoint(periodLabel: \"\\($0.year)\", denominatorKey: $0.year, count: $0.count) }"),
            ("CorpusSeriesPoint(periodLabel: \"\\($0.decadeStart)s\", denominatorKey: $0.decadeStart, count: $0.count)",
             "CorpusSeriesPoint(periodLabel: \"\\($0.decadeStart)s\", denominatorKey: $0.decadeStart, count: $0.count)"),
            ("CorpusSeriesPoint(periodLabel: volumeTitle($0.volumeId), denominatorKey: nil, count: $0.count)",
             "CorpusSeriesPoint(periodLabel: volumeTitle($0.volumeId), denominatorKey: nil, count: $0.count)"),
            ("id: \"corpus.\\(chartAxis.rawValue)\", title: exportFigureTitle, periodColumn: exportPeriodColumn,",
             "id: \"corpus.\\(axis.rawValue)\", title: exportFigureTitle, periodColumn: exportPeriodColumn,"),
            // The statement is the kit's builder over what the screen holds, which leaves out the years of a breakdown, and
            // names the values and the unit counted (FRUS-Explorer#2181), with the indexed volumes' share of the series
            // (FRUS-Explorer#2186).
            ("CorpusAnalyticsExport.provenance( terms: committedTerms, axis: chartAxis, scopeLabel: scopeLabel,",
             "CorpusAnalyticsExport.provenance( terms: [ask.term], axis: ask.axis,"),
            // The figure's plate says whether it draws the curve (FRUS-Explorer#2201, decision 633), and a chart by decade
            // whose years cut one names the whole decades it counts (FRUS-Explorer#2338).
            ("indexedVolumes: appState.indexedVolumes, yearRange: yearRangeStart...yearRangeEnd, isNormalized: isNormalized, normalizationMode: effectiveNormalizationMode, unit: valueUnit, showsFitLine: showFitLine, decadesAreCut: decadesAreCut)",
             "indexedVolumes: indexedVolumes, yearRange: ask.start...ask.end, isNormalized: answer.values.isNormalized, normalizationMode: ask.normalization, unit: AnalyticsValueUnit(rawValue: answer.measure.effective) ?? .documents, showsFitLine: showsFitLine, decadesAreCut: answer.wholeDecades != nil,"),
            // A volume named by its citation's title (`displayTitle`), since FRUS-Explorer#2188.
            (#"let subseries = CorpusAnalyticsService.subseries(fromVolumeId: key) ?? "" let title = appState.manifestStore.entry(forVolumeId: key)?.displayTitle ?? "" return ChronologyViewModel.distilledVolumeLabel(volumeId: key, subseries: subseries, title: title)"#,
             #"let subseries = CorpusAnalyticsService.subseries(fromVolumeId: key) ?? "" let title = resources.volume(key)?.displayTitle ?? "" return VolumeLabels.distilledVolumeLabel(volumeId: key, subseries: subseries, title: title)"#),
            ("appState.manifestStore.entry(forVolumeId: volumeId)?.displayTitle ?? volumeId", "resources.volume(volumeId)?.displayTitle ?? volumeId"),
            // The scope with nothing narrowed is the volumes indexed, "All indexed volumes", since FRUS-Explorer#2187.
            ("wholeScope: .indexed,", #"? appWords("analytics.scope.indexed", "All indexed volumes")"#),
            ("AnalyticsSearchHandoff.parameters(term: committedTerm, axis: chartAxis, startYear: yearRangeStart, endYear: yearRangeEnd, yearsNarrowed: yearRangeIsCustom, scopeVolumeIds: scopeVolumeIds)",
             "AnalyticsSearchHandoff.parameters( term: ask.term, axis: ask.axis, startYear: ask.start, endYear: ask.end,"),
            // Out of the volumes the search looked in: a scope's, where one narrows them.
            ("let searched = scopeVolumeIds.map { appState.indexedVolumeIds.intersection($0) } ?? appState.indexedVolumeIds return CorpusDispersion.make(volumeCounts: match.volumeCounts, indexedVolumeCount: searched.count)",
             "let searched = ask.scope.volumeIds.map { served.indexedVolumeIds.intersection($0) } ?? served.indexedVolumeIds let dispersion = CorpusDispersion.make(volumeCounts: match.volumeCounts, indexedVolumeCount: searched.count)"),
            ("String(format: String(localized: \"analytics.handoff.viewDocuments %@\", defaultValue: \"View %@\"), CountCopy.documents(match.count))",
             "String(format: appWords(\"analytics.handoff.viewDocuments %@\", \"View %@\"), CountCopy.documents(count, locale: SearchItem.locale))"),
            ("if yearRangeIsCustom && total != filtered {", "if yearRangeIsCustom && total != filtered {"),
            ("\\(unsupportedExactTerms.map { \"=\\($0)\" }.formatted(.list(type: .and))) can’t be charted: Analytics counts by word stem in the search index, so it cannot tell “containment” from “container.” Remove the = to chart the stem, or use Search, whose exact-word filter re-reads the stored document text to keep only the exact word.",
             "\\(unsupportedExactTerms.map { \"=\\($0)\" }.formatted(.list(type: .and).locale(SearchItem.locale))) can’t be charted: Analytics counts by word stem in the search index, so it cannot tell “containment” from “container.” Remove the = to chart the stem, or use Search, whose exact-word filter re-reads the stored document text to keep only the exact word."),
        ]
        for (app, mirror) in pairs {
            #expect(view.contains(NoteViewParityTests.flattened(app)), "AnalyticsView.swift holds \(app)")
            #expect(server.contains(NoteViewParityTests.flattened(mirror)), "CorpusAnalytics.swift holds \(mirror)")
        }
        // `reloadData()`'s series, each for the one committed term, in the scope.
        NoteViewParityTests.expect(view, holds: [
            "async let totalsYear = service.documentTotalsByYear(volumeIds: scope) async let totalsDecade = service.documentTotalsByDecade(volumeIds: scope)",
            // The months and days with any document, from which the curve knows a zero from a gap.
            "async let periods = service.datedPeriods(volumeIds: scope)",
            "? try await service.termFrequencyByYearAndVolume(term: terms[0], volumeIds: scope)",
            "? await service.occurrenceAvailability(for: terms[0])",
            "if singleTerm, unit == .occurrences, availability.isAvailable {",
            "occurrenceYearVolumes = try await service.termOccurrencesByYearAndVolume( term: terms[0], volumeIds: scope)",
            "occurrenceYears[terms[0]] = try await service.termOccurrencesByYear( term: terms[0], volumeIds: scope)",
            "async let y = service.termFrequencyByYear(term: term, volumeIds: scope)",
            "async let v = service.termFrequencyByVolume(term: term, volumeIds: scope)",
        ], file: "AnalyticsView.swift")
        NoteViewParityTests.expect(server, holds: [
            "async let totalsYear = service.documentTotalsByYear(volumeIds: scope) async let totalsDecade = service.documentTotalsByDecade(volumeIds: scope)",
            "async let periods = service.datedPeriods(volumeIds: scope)",
            "let yearVolumes = try await service.termFrequencyByYearAndVolume(term: term, volumeIds: scope)",
            "let availability = await service.occurrenceAvailability(for: term)",
            "if ask.unit == .occurrences, availability.isAvailable {",
            // From the one service, whose occurrence series have a cache of their own (FRUS-Explorer#1913).
            "occurrenceYearVolumes = try await service.termOccurrencesByYearAndVolume(term: term, volumeIds: scope)",
            "occurrenceYears = try await service.termOccurrencesByYear(term: term, volumeIds: scope)",
            "async let years = service.termFrequencyByYear(term: term, volumeIds: scope)",
            "async let volumes = service.termFrequencyByVolume(term: term, volumeIds: scope)",
        ], file: "CorpusAnalytics.swift")
    }

    /// The curve of a chart over time, which is at zero where the documents held none of the term and breaks where there were
    /// no documents, and the whole decades a chart by decade counts (FRUS-Explorer#2338). Both are the kit's (`ChartLine`,
    /// `WholeDecades`): held here is what the view gives them, which the server mirrors, and how it draws them, which the
    /// browser does.
    @Test func theCurveAndTheWholeDecadesAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.corpusView, #"private var chosenYears: ClosedRange<Int> { yearRangeStart...yearRangeEnd }"#,
             Self.corpusServer, #"private var chosenYears: ClosedRange<Int> { yearRangeStart...yearRangeEnd }"#),
            (Self.corpusView, #"private var decadesAreCut: Bool { chartAxis == .byDecade && yearRangeIsCustom && WholeDecades.areCut(by: chosenYears) }"#,
             Self.corpusServer, #"var decadesAreCut: Bool { axis == .byDecade && yearRangeIsCustom && WholeDecades.areCut(by: chosenYears) }"#),
            // By year and by decade.
            (Self.corpusView, #"let years = byDecade ? WholeDecades.covering(chosenYears) : chosenYears let counted = byDecade ? filteredDecadeData(for: term).map { ($0.decadeStart, $0.count) } : filteredYearData(for: term).map { ($0.year, $0.count) } let totals = byDecade ? documentTotalsByDecade : documentTotalsByYear return ChartLine.points(counted: Dictionary(counted, uniquingKeysWith: +), held: totals.filter { $0.value > 0 && years.contains($0.key) }.keys, step: byDecade ? 10 : 1)"#,
             Self.corpusServer, #"let years = byDecade ? WholeDecades.covering(chosenYears) : chosenYears let counted = byDecade ? filteredDecadeData.map { ($0.decadeStart, $0.count) } : filteredYearData.map { ($0.year, $0.count) } let totals = byDecade ? loaded.totalsByDecade : loaded.totalsByYear return ChartLine.points(counted: Dictionary(counted, uniquingKeysWith: +), held: totals.filter { $0.value > 0 && years.contains($0.key) }.keys, step: byDecade ? 10 : 1)"#),
            // A share's curve leaves out a year or a decade with no documents to divide by, as its bars do.
            (Self.corpusView, #"if let y = normalizedValue(count: point.value, period: point.period, totals: totals) { LineMark(x: .value(xLabel, point.period), y: .value(valueAxisLabel, y),"#,
             Self.corpusServer, #"answer.curve = periodLine.compactMap { point in normalizedValue(count: point.value, period: point.period, totals: totals) .map { .init(period: point.period, value: $0, run: point.run) } }"#),
            // By month and by day.
            (Self.corpusView, #"let rows = filteredMonthData(for: term).compactMap { row in PeriodNumber.month(of: row.label).map { ($0, row) } }"#,
             Self.corpusServer, #"let rows = filteredMonthData.compactMap { row in PeriodNumber.month(of: row.label).map { ($0, row) } }"#),
            (Self.corpusView, #"ChartLine.points(counted: Dictionary(rows.map { ($0.0, $0.1.count) }, uniquingKeysWith: +), held: datedPeriods.months.filter((yearRangeStart * 12...yearRangeEnd * 12 + 11).contains))"#,
             Self.corpusServer, #"ChartLine.points(counted: Dictionary(rows.map { ($0.0, $0.1.count) }, uniquingKeysWith: +), held: loaded.datedPeriods.months.filter((yearRangeStart * 12...yearRangeEnd * 12 + 11).contains))"#),
            (Self.corpusView, #"let rows = filteredDayData(for: term).compactMap { row in PeriodNumber.day(of: row.label).map { ($0, row) } }"#,
             Self.corpusServer, #"let rows = filteredDayData.compactMap { row in PeriodNumber.day(of: row.label).map { ($0, row) } }"#),
            (Self.corpusView, #"let days = (PeriodNumber.day(of: "\(yearRangeStart)-01-01") ?? 0)...(PeriodNumber.day(of: "\(yearRangeEnd)-12-31") ?? 0)"#,
             Self.corpusServer, #"let days = (PeriodNumber.day(of: "\(yearRangeStart)-01-01") ?? 0)...(PeriodNumber.day(of: "\(yearRangeEnd)-12-31") ?? 0)"#),
            (Self.corpusView, #"ChartLine.points(counted: Dictionary(rows.map { ($0.0, $0.1.count) }, uniquingKeysWith: +), held: datedPeriods.days.filter(days.contains), bridging: ChartLine.bridgedDays(across: days))"#,
             Self.corpusServer, #"ChartLine.points(counted: Dictionary(rows.map { ($0.0, $0.1.count) }, uniquingKeysWith: +), held: loaded.datedPeriods.days.filter(days.contains), bridging: ChartLine.bridgedDays(across: days))"#),
            // The app places a month by its first day; the server names it by the label the index stores one with a match under,
            // and the browser places that.
            (Self.corpusView, #"calendar.date(from: PeriodNumber.components(ofMonth: $0.period))"#,
             Self.corpusServer, #"let parts = PeriodNumber.components(ofMonth: month) return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)"#),

            // The curve is broken from one run to the next, and never rises past a bar or dips below zero between two points.
            (Self.corpusView, #"LineMark(x: .value(xLabel, point.period), y: .value(valueAxisLabel, y), series: .value(Self.stretchLabel, point.run))"#,
             Self.rules, #"data: { values: answer.curve.map((point) => ({ x: point.period + (decades ? 0 : 0.5), y: point.value, run: point.run })) },"#),
            (Self.corpusView, #".interpolationMethod(.monotone) .foregroundStyle(Color.primary.opacity(0.5))"#,
             Self.rules, #"mark: { type: 'line', interpolate: 'monotone', color: options.dark ? '#bbbbbb' : '#6e6e73', strokeWidth: 2 }, encoding: { x: { field: 'x', type: 'quantitative' }, y: { field: 'y', type: 'quantitative' }, detail: { field: 'run', type: 'nominal' } },"#),
            (Self.corpusView, #"LineMark(x: .value(xLabel, pt.date), y: .value(valueAxisLabel, pt.point.value), series: .value(Self.stretchLabel, pt.point.run)) .interpolationMethod(.monotone) .foregroundStyle(color)"#,
             Self.rules, #"mark: { type: 'line', interpolate: 'monotone', color: ink, opacity: month ? 1 : 0.8 }, encoding: { x: { field: 'date', type: 'temporal', timeUnit: unit }, y: { field: 'count', type: 'quantitative' }, detail: { field: 'run', type: 'nominal' }, },"#),
            (Self.corpusView, #"datedCurve(xLabel: String(localized: "analytics.axis.month", defaultValue: "Month"), color: Color.accentColor)"#,
             Self.rules, #"opacity: month ? 1 : 0.8"#),
            (Self.corpusView, #"datedCurve(xLabel: String(localized: "analytics.axis.date", defaultValue: "Date"), color: Color.accentColor.opacity(0.8))"#,
             Self.rules, #"opacity: month ? 1 : 0.8"#),
            // A bar or a dot for each month or day with a match, and none at the curve's zeros, which the browser's points hold too.
            (Self.corpusView, #"let data = filteredMonthData let totalAll"#,
             Self.rules, #"transform: [{ filter: 'datum.count > 0' }], mark: month ? { type: 'bar', color: ink, opacity: 0.65, tooltip: true }"#),
            (Self.corpusView, #"let data = filteredDayData let totalAll"#,
             Self.rules, #": { type: 'point', filled: true, size: 20, color: ink, opacity: 0.55, tooltip: true },"#),

            // A chart by decade runs its axis over whole decades, with each decade's bar and label about its first year, and a
            // label with no room left out rather than cut short.
            (Self.corpusView, #".chartXScale(domain: decadeStride ? WholeDecades.axis(for: chosenYears) : chosenYears)"#,
             Self.corpusServer, #"answer.decadeAxis = decadeStride ? CorpusAnalyticsAnswer.DecadeAxis(chosenYears) : nil"#),
            // A year's bar here runs from the year to the next, so the last year's needs its room.
            (Self.corpusView, #".chartXScale(domain: decadeStride ? WholeDecades.axis(for: chosenYears) : chosenYears)"#,
             Self.rules, #"const domain = decades ? [decades.start, decades.end] : [answer.years.start, answer.years.end + 1];"#),
            (Self.corpusView, #"AxisMarks(values: WholeDecades.firstYears(in: chosenYears)) { _ in"#,
             Self.corpusServer, #"let axis = WholeDecades.axis(for: years) start = axis.lowerBound end = axis.upperBound decades = WholeDecades.firstYears(in: years)"#),
            (Self.corpusView, #"AxisValueLabel(format: integerNoGroupingFormat, collisionResolution: .greedy)"#,
             Self.rules, #"...(decades ? { values: decades.decades, labelOverlap: 'greedy' } : { labelFlush: true, tickMinStep: 1 }),"#),
            // The bar's width is the kit's, `decadeBar`, which `ArchivalAndSeriesMirrorParityTests` holds.
            (Self.corpusView, #"if byDecade { BarMark(x: .value(xLabel, WholeDecades.bar(period)), y: .value(valueAxisLabel, value)) } else { BarMark(x: .value(xLabel, period), y: .value(valueAxisLabel, value)) }"#,
             Self.rules, #"const [start, end] = decades ? decadeBar(segment.period) : [segment.period, segment.period + 1];"#),
            // The note that it counts them, when the years chosen cut one. The app has a second text for its table, which it shows
            // in the chart's place; here the two stand together, under the chart's.
            (Self.corpusView, #"if decadesAreCut { Text(CorpusAnalyticsCopy.wholeDecades(outside: chosenYears, inTable: inTable))"#,
             Self.corpusServer, #"guard decadesAreCut else { return nil } return String(format: appWords("analytics.wholeDecades.chart", "By Decade counts whole decades, so this chart includes years outside %@."), WholeDecades.text(chosenYears))"#),
            (Self.corpusCopy, #": String(localized: "analytics.wholeDecades.chart", defaultValue: "By Decade counts whole decades, so this chart includes years outside %@."), WholeDecades.text(years))"#,
             Self.corpusServer, #"appWords("analytics.wholeDecades.chart", "By Decade counts whole decades, so this chart includes years outside %@."), WholeDecades.text(chosenYears))"#),
            (Self.corpusView, #"totalsFootnote(filtered: totalFiltered, total: totalAll) .padding(.horizontal) wholeDecadesNote(inTable: false) .padding(.horizontal)"#,
             Self.corpusScreen, #"{answer.allYearsTotal && <span className="analytics-total"> · {answer.allYearsTotal}</span>} </p> )} {answer.wholeDecades && <p className="analytics-caption">{answer.wholeDecades}</p>}"#),
        ])
    }

    /// What Corpus Analytics says beside a chart and in place of one, by the app's rules (`CorpusAnalyticsCopy`), and how it
    /// writes a number. The words themselves are in the tables below.
    @Test func whatACorpusChartSaysIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // The heading over the chart is the title of what it saves.
            (Self.corpusView, #"private var chartHeading: some View { Text(exportFigureTitle)"#,
             Self.corpusScreen, #"<h2 id={headingId}>{answer.figureTitle}</h2>"#),
            // No Results, which in a scope says that it's the scope's.
            (Self.corpusView, #"private var isScoped: Bool { scopeVolumeIds != nil }"#,
             Self.corpusServer, #"private var isScoped: Bool { ask.scope.volumeIds != nil }"#),
            (Self.corpusView, #"else if isAllResultDataEmpty { let message = CorpusAnalyticsCopy.noResults(terms: committedTerms, scoped: isScoped)"#,
             Self.corpusServer, #"if isAllResultDataEmpty { answer.state = "empty" answer.stateTitle = empty.title answer.stateDetail = empty.detail"#),
            (Self.corpusCopy, #"SemanticMapPlateScope.insideQuotes(scoped ? String(localized: "analytics.empty.detail.scope","#,
             Self.corpusServer, #"insideQuotes(isScoped ? appWords("analytics.empty.detail.scope","#),
            (Self.corpusCopy, #"PinnedResultBase.quotable(terms.first ?? "")"#,
             Self.corpusServer, #"var quotedTerm: String { PinnedResultBase.quotable(committedTerm) }"#),
            // By Month and By Day with nothing in the years chosen say so in the chart's place or, where no document that matches
            // has a date, that neither chart has a place for one, with no count under it.
            (Self.corpusView, #"if data.isEmpty { nothingInYearsNotice(anyDated: totalAll > 0)"#,
             Self.corpusServer, #"if filtered == 0 { answer.notice = nothingInYears(anyDated: all > 0)"#),
            (Self.corpusView, #"if totalAll > 0 { totalsFootnote(filtered: totalFiltered, total: totalAll)"#,
             Self.corpusServer, #"if all > 0 { footnotes(&answer, filtered: filtered, total: all) }"#),
            (Self.corpusCopy, #"guard anyDated else { return Message( title: String(localized: "analytics.undated.title","#,
             Self.corpusServer, #"guard anyDated else { return CorpusAnalyticsAnswer.Notice( title: appWords("analytics.undated.title","#),
            (Self.corpusCopy, #"let first = String(years.lowerBound), last = String(years.upperBound) let detail: String = switch (comparing, first == last) {"#,
             Self.corpusServer, #"let first = String(yearRangeStart), last = String(yearRangeEnd)"#),
            (Self.corpusCopy, #"case (false, false): SemanticMapPlateScope.insideQuotes(String( format: String(localized: "analytics.years.empty.detail", defaultValue: "No document dated from %1$@ to %2$@ matches “%3$@”. Choose other years above the chart."), first, last, quoted(terms)))"#,
             Self.corpusServer, #": String(format: appWords("analytics.years.empty.detail", "No document dated from %1$@ to %2$@ matches “%3$@”. Choose other years above the chart."), first, last, quotedTerm)))"#),
            (Self.corpusCopy, #"case (false, true): SemanticMapPlateScope.insideQuotes(String( format: String(localized: "analytics.years.empty.detail.oneYear", defaultValue: "No document dated in %1$@ matches “%2$@”. Choose other years above the chart."), first, quoted(terms)))"#,
             Self.corpusServer, #"insideQuotes(first == last ? String(format: appWords("analytics.years.empty.detail.oneYear", "No document dated in %1$@ matches “%2$@”. Choose other years above the chart."), first, quotedTerm)"#),
            // The volumes the link's documents are in: none said of a scope of one volume, and the top three's share where it's
            // a concentration.
            (Self.corpusView, #"if let d = volumeDispersion, let line = CorpusAnalyticsCopy.volumesLine(d, scoped: isScoped) {"#,
             Self.corpusServer, #"dispersion: dispersion.flatMap { CorpusAnalyticsView.volumesLine($0, scoped: ask.scope.volumeIds != nil) },"#),
            (Self.corpusCopy, #"let searched = dispersion.indexedVolumeCount if scoped, searched <= 1 { return nil } let found = dispersion.volumes.formatted() let volumes = scoped"#,
             Self.corpusServer, #"let searched = dispersion.indexedVolumeCount if scoped, searched <= 1 { return nil } let found = grouped(dispersion.volumes) let volumes = scoped"#),
            (Self.corpusCopy, #"defaultValue: "Found in %1$@ of the %2$@ indexed volumes in this scope."), found, searched.formatted()) : CountCopy.phrase(searched,"#,
             Self.corpusServer, #""Found in %1$@ of the %2$@ indexed volumes in this scope."), found, grouped(searched)) : CountCopy.phrase(searched,"#),
            (Self.corpusCopy, #"defaultValue: "Found in %2$@ of %1$@ indexed volumes."), then: [found]) guard dispersion.showsConcentration else { return volumes } return volumes + " " + String(localized: "analytics.dispersion.concentration","#,
             Self.corpusServer, #""Found in %2$@ of %1$@ indexed volumes."), then: [found], locale: SearchItem.locale) guard dispersion.showsConcentration else { return volumes } return volumes + " " + appWords("analytics.dispersion.concentration","#),
            // The caption under a chart of shares, by its periods and its scope.
            (Self.corpusView, #"if isNormalized { Text(CorpusAnalyticsCopy.shareCaption(byDecade: chartAxis == .byDecade, scoped: isScoped))"#,
             Self.corpusServer, #"guard isNormalized else { return nil } switch (axis == .byDecade, isScoped) {"#),
            (Self.corpusCopy, #"case (false, true): String(localized: "analytics.normalize.caption.scope","#,
             Self.corpusServer, #"case (false, true): return appWords("analytics.normalize.caption.scope","#),
            (Self.corpusCopy, #"case (true, false): String(localized: "analytics.normalize.caption.decade","#,
             Self.corpusServer, #"case (true, false): return appWords("analytics.normalize.caption.decade","#),
            // A volume's count in the legend, in the unit its bars count.
            (Self.corpusView, #"Text(CorpusAnalyticsCopy.legendCount(s.total, unit: valueUnit))"#,
             Self.corpusServer, #"totalLabel: Self.legendCount($0.total, unit: valueUnit),"#),
            (Self.corpusCopy, #"switch unit { case .occurrences: CountCopy.phrase(total, one: String(localized: "analytics.figure.legend.occurrences.one","#,
             Self.corpusServer, #"switch unit { case .occurrences: CountCopy.phrase(total, one: appWords("analytics.figure.legend.occurrences.one","#),
            (Self.corpusView, #"Text(CorpusAnalyticsCopy.legendCount(s.total, unit: valueUnit))"#,
             Self.corpusScreen, #"<span className="total">{series.totalLabel}</span>"#),
            // The count of every year beside the years', the kit's words.
            (Self.corpusView, #"Text(AnalyticsValueUnit.allYearsTotal(total))"#,
             Self.corpusServer, #"answer.allYearsTotal = AnalyticsValueUnit.allYearsTotal(total)"#),
            // The curve joins By Day's points, and the bars' tops on the other charts over time.
            (Self.corpusView, #".help(CorpusAnalyticsCopy.curveHelp(chartAxis))"#,
             Self.corpusScreen, #"title={ask.axis === 'byDay' ? words.fitLineHelpPoints : words.fitLineHelp}"#),
            (Self.corpusCopy, #"axis == .byDay ? String(localized: "analytics.fitLine.help.points","#,
             Self.corpusScreen, #"title={ask.axis === 'byDay' ? words.fitLineHelpPoints : words.fitLineHelp}"#),
            // Reset says what it shows again: the volumes too, on a page whose Reset clears its scope. Corpus Analytics' doesn't.
            (Self.chrome, #".help(resetsVolumes ? String(localized: "analytics.yearRange.reset.help.volumes","#,
             Self.corpusScreen, #"title={resetsVolumes ? words.resetHelpVolumes : words.resetHelp}"#),
            (Self.chrome, #"var resetsVolumes = false"#,
             Self.corpusScreen, #"resetsVolumes = false,"#),
            // One text says what the scope menu offers, on every page that has it; a team's says whose the corpora are (S39c).
            (Self.chrome, #"detail: Self.menuHelp,"#,
             Self.corpusScreen, #"hint={whose(words.scopeHelp, copy.spaces.teams.countScopeHelp)}"#),
            // With no index to read the app waits for one, or says that it wouldn't open. The server answers why it has none, in its
            // own sentence, which stands under the app's title.
            (Self.corpusView, #"if appState.analyticsService == nil { BootPlaceholderView().givesWayToIndexFailure(in: appState)"#,
             Self.corpusScreen, #"<Empty failed title={noIndexTitle(context.error, words.preparing) ?? words.errorTitle} detail={errorMessage(context.error)} />"#),
            // A chart that didn't load has the app's title. Under it the app says to close the window; here the server's own sentence
            // is, or the browser's where the server didn't answer.
            (Self.corpusCopy, #"title: String(localized: "analytics.error.title", defaultValue: "This Chart Didn’t Load"),"#,
             Self.corpusScreen, #"<Empty failed title={words.errorTitle} detail={errorMessage(chart.error)} />"#),
            // A number beside a bar, and one read out as it's pointed at, has its thousands parted.
            (Self.corpusView, #"Text(verbatim: point.count.formatted())"#,
             Self.rules, #"encoding: { text: { field: 'count', type: 'quantitative', format: ',d' } },"#),
            // An axis of shares writes them in full, which `PersonAndCrossReferenceMirrorParityTests` holds to the kit's
            // `axisShare`; beside a bar a share is the table's.
            (Self.corpusView, #"Text(verbatim: "\(AnalyticsChartTables.axisShare(percent))%")"#,
             Self.rules, #"axis: percent ? shareAxis : {} },"#),
            (Self.corpusView, #"AnalyticsChartTables.formatShare(plotted))"#,
             Self.rules, #"value: percent ? shareText(plotted) : plotted.toLocaleString('en-US'),"#),
            ("kit:FRUSCoreKit/Analytics/Export/AnalyticsChartTables.swift",
             #"share.formatted(.number.precision(share < 1 ? .significantDigits(1...2) : .fractionLength(0...1)).locale(locale))"#,
             Self.rules, #"...(share < 1 ? { maximumSignificantDigits: 2 } : { maximumFractionDigits: 1 }), roundingMode: 'halfEven',"#),
        ])
        // By Month and By Day each follow both rules of a chart with nothing in its years.
        let view = try Self.app(Self.corpusView)
        for line in ["if data.isEmpty { nothingInYearsNotice(anyDated: totalAll > 0)", "if totalAll > 0 { totalsFootnote(filtered: totalFiltered, total: totalAll)"] {
            #expect(view.components(separatedBy: line).count == 3, "AnalyticsView.swift holds \(line) for each of its two charts")
        }
        // The browser's shares, as analyticsRules.test.ts expects them, are the kit's.
        let shares = [12.5, 12.25, 100, 2, 0.1449, 0.00713].map { AnalyticsChartTables.formatShare($0, locale: SearchItem.locale) }
        #expect(try Self.web("analytics/analyticsRules.test.ts").contains(
            "expect([12.5, 12.25, 100, 2, 0.1449, 0.00713].map(value)).toEqual([\(shares.map { "'\($0)'" }.joined(separator: ", "))]);"),
                "the kit writes them \(shares)")
    }

    /// The scope bar's menu, the presets, the corpus's years, the export's name and the palette's counts.
    @Test func theOtherFilesRulesAreTheApps() throws {
        let server = try Self.server("Sources/FRUSLightAPI/CorpusAnalytics.swift")
        let chrome = try Self.app("Analytics/AnalyticsChartChrome.swift")
        NoteViewParityTests.expect(chrome, holds: [
            "Set(indexedVolumeIds.compactMap { CorpusAnalyticsService.subseries(fromVolumeId: $0) }) .sorted()",
            "indexedVolumeIds .filter { CorpusAnalyticsService.subseries(fromVolumeId: $0) == subseries } .sorted()",
            "if let resolved = DocumentSubjectStore.shared?.subjectsByVolume ?? VolumeSubjectProfilesStore.shared?.resolvedByVolume,",
            "ForEach(ScopeFacets.narrowingCategories(resolvedByVolume: resolved)) { category in",
            "ForEach(ScopeFacets.subCategoryCatalog(forCategory: category.label, resolvedByVolume: resolved)) { sub in",
            "scopeLabel: \"\\(sub.category) · \\(sub.subcategory)\",",
            "profileVolumeIds: ScopeFacets.volumeIds(forCategory: sub.category, subcategory: sub.subcategory, resolvedByVolume: resolved))",
            "let indexed = profileVolumeIds.intersection(indexedVolumeIds)",
            "setScope(indexed.sorted(), label: scopeLabel)",
            "setScope(volumes(inSubseries: sub), label: sub)",
            "setScope([volumeId], label: volumeTitle(volumeId))",
            "setScope(ids.sorted(), label: scope.name)",
            "defaultValue: \"%@ (%lld of %lld indexed)\"), scope.name, Int64(ids.count), Int64(scope.volumeIds.count)))",
            "defaultValue: \"%@ — none indexed yet\"), scope.name))",
            "bounds: 1776...end,",
            "bounds: start...corpusMaxYear,",
            "@Query(sort: \\CustomVolumeScope.name) private var customScopes: [CustomVolumeScope]",
        ], file: "AnalyticsChartChrome.swift")
        NoteViewParityTests.expect(server, holds: [
            "Set(indexed.compactMap { CorpusAnalyticsService.subseries(fromVolumeId: $0) }).sorted()",
            "indexed.filter { CorpusAnalyticsService.subseries(fromVolumeId: $0) == subseries }.sorted()",
            "resources.documentSubjectIndex?.subjectsByVolume ?? resources.subjectProfiles.profiles?.resolvedByVolume",
            "topics = ScopeFacets.narrowingCategories(resolvedByVolume: resolved).map { category in",
            "items: ScopeFacets.subCategoryCatalog(forCategory: category.label, resolvedByVolume: resolved).map { sub in",
            "let profile = ScopeFacets.volumeIds(forCategory: sub.category, subcategory: sub.subcategory, resolvedByVolume: resolved)",
            "let count = profile.intersection(indexed).count",
            "let ids = ScopeFacets.volumeIds(forCategory: category, subcategory: subcategory, resolvedByVolume: resolved) .intersection(indexed)",
            "return .volumes(ids.sorted(), label: \"\\(category) · \\(subcategory)\")",
            "return .volumes(ids, label: subseries)",
            "return .volumes([volume], label: volumeTitle(volume, resources: resources))",
            "static let earliestYear = 1776",
            "static let colorCounts = 6...12 static let defaultColors = 8",
        ], file: "CorpusAnalytics.swift")
        // The menu's long lists folded in the scope picker, as the bar's submenus are (S38f): By Subseries; By Volume, a list
        // for each subseries; and By Subject, a list for each category, under its section's title.
        try ArchivalAndSeriesMirrorParityTests.expect([
            ("Analytics/AnalyticsChartChrome.swift", #"Menu(String(localized: "analytics.scope.bySubseries", defaultValue: "By Subseries")) { ForEach(subseries, id: \.self) { sub in Button(sub) {"#,
             "web:analytics/analyticsRules.ts", #"groups.push({ label: words.bySubseries, fold: words.bySubseries,"#),
            ("Analytics/AnalyticsChartChrome.swift", #"Menu(String(localized: "analytics.scope.byVolume", defaultValue: "By Volume")) { ForEach(subseries, id: \.self) { sub in Menu(sub) {"#,
             "web:analytics/analyticsRules.ts", #"groups.push({ label: sub.name, fold: words.byVolume,"#),
            ("Analytics/AnalyticsChartChrome.swift", #"Menu(String(localized: "analytics.scope.bySubject", defaultValue: "By Subject")) { Section(String(localized: "analytics.scope.subject.experimental", defaultValue: "Subjects — experimental")) {"#,
             "web:analytics/analyticsRules.ts", #"groups.push({ label: category.label, fold: words.bySubject, foldNote: words.topicsNote,"#),
        ])
        // The user's scopes, resolved by the kit on the server, sorted by name and labelled in the browser.
        NoteViewParityTests.expect(try Self.web("analytics/analyticsRules.ts"), holds: [
            "const sorted = [...scopes].sort((a, b) => a.name.localeCompare(b.name, 'en', { numeric: true }));",
            "return Math.min(Math.max(value, earliest), end);",
            "return Math.min(Math.max(value, start), corpusMaxYear);",
            "const all: AnalyticsAxis[] = ['byDecade', 'byYear', 'byMonth', 'byDay', 'bySubseries', 'byVolume'];",
            "{ label: words.overTime, axes: all.filter(isDateBased) }, { label: words.brokenDown, axes: all.filter((axis) => !isDateBased(axis)) },",
            "'#007AFF', '#FF9500', '#34C759', '#AF52DE', '#FF2D55', '#30B0C7', '#5856D6', '#FF3B30', '#00C7BE', '#32ADE6', '#A2845E', '#FFCC00',",
        ], file: "analyticsRules.ts")
        NoteViewParityTests.expect(try Self.web("copy.ts"), holds: [
            "customScope: (name: string, indexed: number, total: number) => `${name} (${indexed} of ${total} indexed)`,",
            "customScopeNone: (name: string) => `${name} — none indexed yet`,",
        ], file: "copy.ts")
        let axes = try Self.kit("FRUSCoreKit/Analytics/AnalyticsChartAxis.swift")
        NoteViewParityTests.expect(axes, holds: [
            "case byDecade, byYear, byMonth, byDay, bySubseries, byVolume",
            "self != .bySubseries && self != .byVolume",
        ], file: "AnalyticsChartAxis.swift")
        NoteViewParityTests.expect(try Self.app("Analytics/AnalyticsView.swift"), holds: [
            "ForEach(AnalyticsChartAxis.allCases.filter { $0.isDateBased }, id: \\.self) { axis in",
            "ForEach(AnalyticsChartAxis.allCases.filter { $0.isCategorical }, id: \\.self) { axis in",
        ], file: "AnalyticsView.swift")
        // The palette's colours, counts and default.
        NoteViewParityTests.expect(try Self.app("Theme/FRUSTheme.swift"), holds: [
            "static let colors: [Color] = [ .blue, .orange, .green, .purple, .pink, .teal, .indigo, .red, .mint, .cyan, .brown, .yellow, ]",
            "static let range: ClosedRange<Int> = 6...12",
            "static let defaultCount = 8",
            "static let storageKey = \"frus.display.chartSeriesCount\"",
        ], file: "FRUSTheme.swift")
        NoteViewParityTests.expect(try Self.kit("FRUSCoreKit/Analytics/AnalyticsValueUnit.swift"), holds: ["static let storageKey = \"frus.analytics.valueUnit\""],
                                   file: "AnalyticsValueUnit.swift")
        NoteViewParityTests.expect(try Self.kit("FRUSCoreKit/Analytics/AnalyticsChartAxis.swift"), holds: ["static let storageKey = \"frus.analytics.normalizationMode\""],
                                   file: "AnalyticsChartAxis.swift")
        NoteViewParityTests.expect(try Self.web("analytics/analyticsRules.ts"), holds: [
            "measure: 'frus.analytics.valueUnit', values: 'frus.analytics.normalizationMode', colors: 'frus.display.chartSeriesCount',",
        ], file: "analyticsRules.ts")
        // The presets, the app's rule over the kit's profiles, line for line.
        let presets = try Self.app("Analytics/AdministrationPresetMenu.swift")
        for line in [
            "nonisolated static let floorYear = 1861",
            "guard let start = Int(profile.start.prefix(4)) else { return nil }",
            "let end = max(start, profile.end.flatMap { Int($0.prefix(4)) } ?? currentYear)",
            "guard start <= corpusMaxYear && end >= floorYear else { return nil }",
            "let clampedStart = min(max(start, floorYear), corpusMaxYear)",
            "let clampedEnd = max(clampedStart, min(end, corpusMaxYear))",
            "return (profile, clampedStart, clampedEnd) } .sorted { $0.0.number < $1.0.number }",
            "Calendar(identifier: .gregorian).component(.year, from: Date())",
        ] {
            #expect(presets.contains(NoteViewParityTests.flattened(line)), "AdministrationPresetMenu.swift holds \(line)")
            #expect(server.contains(NoteViewParityTests.flattened(line.replacingOccurrences(of: "nonisolated static let floorYear", with: "static let floorYear"))),
                    "CorpusAnalytics.swift holds \(line)")
        }
        #expect(presets.contains("defaultValue: \"%@ (%lld–%lld)\"), item.profile.president, Int64(item.start), Int64(item.end)))"))
        #expect(server.contains("String(format: appWords(\"analytics.adminPreset.item %@ %lld %lld\", \"%@ (%lld–%lld)\"), president, Int64(start), Int64(end))"))
        // The corpus's years.
        let manifest = try Self.app("Models/Manifest/ManifestStore.swift")
        for line in [
            "let minYear = source.compactMap { Int($0.subseries.prefix(4)) }.min() ?? 1861",
            "let maxYear = source.compactMap { Self.subseriesEndYear($0.subseries) }.max() ?? 1992",
            "let parts = subseries.split(separator: \"-\", maxSplits: 1) guard let startPart = parts.first, startPart.count == 4, let start = Int(startPart) else { return nil }",
            "if endPart.count == 2, let twoDigit = Int(endPart) { var end = (start / 100) * 100 + twoDigit if end < start { end += 100 }",
        ] {
            #expect(manifest.contains(NoteViewParityTests.flattened(line)), "ManifestStore.swift holds \(line)")
        }
        NoteViewParityTests.expect(server, holds: [
            "entries.compactMap { Int($0.subseries.prefix(4)) }.min() ?? 1861",
            "entries.compactMap { subseriesEndYear($0.subseries) }.max() ?? 1992",
            "let parts = subseries.split(separator: \"-\", maxSplits: 1) guard let startPart = parts.first, startPart.count == 4, let start = Int(startPart) else { return nil }",
            "if endPart.count == 2, let twoDigit = Int(endPart) { var end = (start / 100) * 100 + twoDigit if end < start { end += 100 }",
        ], file: "CorpusAnalytics.swift")
        // The export's name.
        let delivery = try Self.app("Analytics/Export/AnalyticsExportDelivery.swift")
        for line in [
            "let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: \"-_ \"))",
            "let cleaned = title.unicodeScalars.map { allowed.contains($0) ? Character($0) : \" \" }",
            ".replacingOccurrences(of: \" +\", with: \" \", options: .regularExpression) .replacingOccurrences(of: \" \", with: \"-\")",
            "let stamp = date.formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day().dateSeparator(.dash))",
            "let extensionAllowance = 8",
            "if stem.isEmpty { stem = \"chart\" } return \"\\(prefix)-\\(stem)-\\(stamp)\"",
        ] {
            #expect(delivery.contains(NoteViewParityTests.flattened(line)), "AnalyticsExportDelivery.swift holds \(line)")
            #expect(server.contains(NoteViewParityTests.flattened(line)), "CorpusAnalytics.swift holds \(line)")
        }
        #expect(delivery.contains("prefix: String = \"FRUS-Analytics\","))
        // The day it's named for is the reader's own. The app's default is its device's zone; the server's would be its own, so
        // it has no default, and each route gives its reader's.
        #expect(delivery.contains("timeZone: TimeZone = .current) -> String {"))
        #expect(server.contains("static func filenameStem(title: String, prefix: String = \"FRUS-Analytics\", date: Date, timeZone: TimeZone) -> String {"))
    }

    /// Chronology's `reload()` and the view's rules, the app's beside the server's and the browser's.
    @Test func chronologyRulesAreTheApps() throws {
        let model = try Self.app("Chronology/ChronologyViewModel.swift")
        let view = try Self.app("Chronology/ChronologyView.swift")
        let server = try Self.server("Sources/FRUSLightAPI/Chronology.swift")
        // Since FRUS-Explorer#2169 the range is two days, each at its first moment in the device's zone, and since
        // FRUS-Explorer#2174 the chart's domain and the sections' dates are made in that zone. The server's request names
        // two days, each at its first moment in the server's calendar (`isoDayDate`), and its answer gives days, so its
        // lines below stand, in the server's zone, the kit's default.
        let shared = [
            "let startISO = min(rangeStartDay, rangeEndDay) let endISO = max(rangeStartDay, rangeEndDay) let startDay = Self.pickerDate(ofDay: startISO, in: rangeTimeZone) let endDay = Self.pickerDate(ofDay: endISO, in: rangeTimeZone)",
            "let range = DateRange(earliest: startISO, latest: endISO)",
            "let (placed, spanning) = Self.partition(rows)",
            "let (inRange, overflow) = Self.splitOverflow(placed, startISO: startISO, endISO: endISO)",
            "let viewBucket = Self.bucket(forDaysBetween: startDay, and: endDay, calendar: cal)",
            "let domain = Self.chartDomain(startISO: startISO, endISO: endISO, bucket: viewBucket, in: rangeTimeZone) chartDomainStart = domain.start",
            "groups = Self.group(inRange, viewBucket: viewBucket, ascending: ascending, timeZone: rangeTimeZone)",
            "range, bucket: viewBucket, scopeVolumeIds: nil)) ?? []",
            "totalShown = counts.reduce(0) { $0 + $1.count }",
            "let chart = Self.makeChart(from: groups, maxSeries: seriesCount)",
        ]
        NoteViewParityTests.expect(model, holds: shared + [
            "isCapped = rows.count >= Self.loadLimit",
            "} else { spanningRows = spanning.sorted { $0.dateISO < $1.dateISO } overflowRows = overflow.sorted { $0.dateISO < $1.dateISO } }",
        ], file: "ChronologyViewModel.swift")
        NoteViewParityTests.expect(server, holds: [
            "let startDay = cal.startOfDay(for: min(ask.start, ask.end)) let endDay = cal.startOfDay(for: max(ask.start, ask.end))",
            "let range = DateRange(earliest: startISO, latest: endISO)",
            "let (placed, spanning) = ChronologyGrouping.partition(rows)",
            "let (inRange, overflow) = ChronologyGrouping.splitOverflow(placed, startISO: startISO, endISO: endISO)",
            "let viewBucket = ChronologyGrouping.bucket(forDaysBetween: startDay, and: endDay, calendar: cal)",
            "let domainStart = ChronologyGrouping.startOfBucket(startDay, bucket: viewBucket, calendar: cal)",
            // The app's labels are in the reader's locale, the server's in its readers' (FRUS-Explorer#1912).
            "let groups = ChronologyGrouping.group(inRange, viewBucket: viewBucket, ascending: ask.ascending, locale: SearchItem.locale)",
            "guard rows.count >= ChronologyGrouping.loadLimit else { return assemble(ask, rows: rows, counts: [], startDay: startDay, endDay: endDay, resources: resources) }",
            "let counts = (try? await pipeline.dateBucketVolumeCounts(range, bucket: viewBucket, scopeVolumeIds: nil)) ?? [] return assemble(ask, rows: rows, whole: (spanning, overflow), counts: counts, startDay: startDay, endDay: endDay, resources: resources)",
            "totalShown = counts.reduce(0) { $0 + $1.count }",
            "chart = ChronologyGrouping.makeChart(from: groups, maxSeries: ask.colors)",
            "let isCapped = rows.count >= ChronologyGrouping.loadLimit",
            "let spanningRows = whole?.spanning ?? spanning.sorted { $0.dateISO < $1.dateISO }",
            "let overflowRows = whole?.overflow ?? overflow.sorted { $0.dateISO < $1.dateISO }",
        ], file: "Chronology.swift")
        try ArchivalAndSeriesMirrorParityTests.expect([
            // Over the cap the two sections set apart are read whole, each by a read of its own (FRUS-Explorer#2292).
            (Self.chronologyModel, #"spanningRows = try await pipeline.documentsInDateRange(range, scopeVolumeIds: nil, ascending: true, limit: .max, kind: .spansMoreThanAYear)"#,
             Self.chronologyServer, #"let spanning = try await pipeline.documentsInDateRange(range, scopeVolumeIds: nil, ascending: true, limit: .max, userSource: summaries, kind: .spansMoreThanAYear)"#),
            (Self.chronologyModel, #"overflowRows = try await pipeline.documentsInDateRange(range, scopeVolumeIds: nil, ascending: true, limit: .max, kind: .extendsBeyond) } else {"#,
             Self.chronologyServer, #"let overflow = try await pipeline.documentsInDateRange(range, scopeVolumeIds: nil, ascending: true, limit: .max, userSource: summaries, kind: .extendsBeyond)"#),
            // The line over the chart, and over the cap what the chart and the list show of the range.
            (Self.chronologyView, #"ChronologyCopy.summary(vm.totalShown, chartShowsAll: vm.chartShowsFullDistribution, isCapped: vm.isCapped)"#,
             Self.chronologyServer, #"summary: ChronologyViewRules.summaryLine(totalShown: totalShown, isCapped: isCapped, chartShowsFullDistribution: full),"#),
            (Self.chronologyCopy, #"let count = CountCopy.documents(documents, locale: locale) guard chartShowsAll || isCapped else { return count } let limit = ChronologyGrouping.loadLimit.formatted(.number.locale(locale)) return String(format: chartShowsAll ? String(localized: "chronology.summary.chartFull.v2 %@ %@", defaultValue: "%1$@. The chart shows them all, and the list the first %2$@. Choose fewer days to see the rest.") : String(localized: "chronology.summary.capped.v2 %@ %@", defaultValue: "%1$@. The list shows the first %2$@. Choose fewer days to see the rest."), count, limit)"#,
             Self.chronologyServer, #"let count = CountCopy.documents(totalShown, locale: SearchItem.locale) guard chartShowsFullDistribution || isCapped else { return count } let limit = grouped(ChronologyGrouping.loadLimit) return String(format: chartShowsFullDistribution ? appWords("chronology.summary.chartFull.v2 %@ %@", "%1$@. The chart shows them all, and the list the first %2$@. Choose fewer days to see the rest.") : appWords("chronology.summary.capped.v2 %@ %@", "%1$@. The list shows the first %2$@. Choose fewer days to see the rest."), count, limit)"#),
            // A count in the legend, beside a section's date and over a bar has its thousands parted.
            (Self.chronologyView, #"Text(verbatim: series.total.formatted())"#,
             Self.chronologyScreen, #"<span className="total" aria-hidden="true">{series.total.toLocaleString('en-US')}</span>"#),
            (Self.chronologyView, #"Text(verbatim: group.count.formatted())"#,
             Self.chronologyScreen, #"{group.label} <span className="count">{group.count.toLocaleString('en-US')}</span>"#),
            (Self.chronologyView, #"Text(verbatim: bar.count.formatted())"#,
             Self.rules, #"{ field: 'count', type: 'quantitative', title: copy.chronology.chartY, format: ',d' },"#),
        ])
        let viewRules = [
            "guard let selected = selectedSeries else { return true } if selected == chronologyOtherSeriesKey { return !topSeriesKeys.contains(row.volumeId) } return row.volumeId == selected",
            "let rows = group.rows.filter(rowMatchesFilter) guard !rows.isEmpty else { return nil }",
            "let subseries = Set(rows.compactMap { CorpusAnalyticsService.subseries(fromVolumeId: $0.volumeId) })",
            "volumeCount: Set(rows.map(\\.volumeId)).count, subseriesCount: subseries.count, editorialNoteCount: rows.filter(\\.isEditorialNote).count",
            "let start = String(row.dateISO.prefix(4)) let end = row.dateISOMax.map { String($0.prefix(4)) } ?? start return start == end ? start : \"\\(start)\\u{2013}\\(end)\"",
            "let end = row.dateISOMax.map { String($0.prefix(4)) } ?? String(row.dateISO.prefix(4))",
            "return parts.joined(separator: \" \\u{00b7} \")",
            "if let summary = row.summary, !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return summary } return row.header.isEmpty ? row.documentId : row.header",
            "private static let denseThreshold = 25",
            // The default range, the corpus's last year, set as two days since FRUS-Explorer#2169.
            "vm.setRange(start: cal.date(byAdding: .year, value: -1, to: corpus.upperBound) ?? corpus.lowerBound, end: corpus.upperBound)",
        ]
        NoteViewParityTests.expect(view, holds: viewRules + [
            "Set(vm.chartSeries.map(\\.key).filter { $0 != chronologyOtherSeriesKey })",
            // A series named by its volume's citation title, since FRUS-Explorer#2188.
            #"volumeId: volumeId, subseries: entry?.subseries ?? "", title: entry?.displayTitle ?? volumeId"#,
            // A row's line to three lines, which a reader's own summary can pass since FRUS-Explorer#1927.
            "Text(snippet) .font(.body) .foregroundStyle(.primary) .lineLimit(3)",
        ], file: "ChronologyView.swift")
        NoteViewParityTests.expect(try Self.web("analytics/ChronologyScreen.tsx"), holds: [
            "<span className=\"chronology-snippet\">{row.snippet}</span>",
        ], file: "ChronologyScreen.tsx")
        NoteViewParityTests.expect(try Self.web("styles/app.css"), holds: [
            ".chronology-snippet { display: -webkit-box; overflow: hidden; -webkit-box-orient: vertical; -webkit-line-clamp: 3; line-clamp: 3; }",
        ], file: "app.css")
        NoteViewParityTests.expect(server, holds: [
            "guard let selected else { return true } if selected == chronologyOtherSeriesKey { return !topSeriesKeys.contains(row.volumeId) } return row.volumeId == selected",
            "let rows = group.rows.filter(rowMatchesFilter) guard !rows.isEmpty else { return nil }",
            "let subseries = Set(rows.compactMap { CorpusAnalyticsService.subseries(fromVolumeId: $0.volumeId) })",
            "volumeCount: Set(rows.map(\\.volumeId)).count, subseriesCount: subseries.count, editorialNoteCount: rows.filter(\\.isEditorialNote).count",
            "let start = String(row.dateISO.prefix(4)) let end = row.dateISOMax.map { String($0.prefix(4)) } ?? start return start == end ? start : \"\\(start)\\u{2013}\\(end)\"",
            "let end = row.dateISOMax.map { String($0.prefix(4)) } ?? String(row.dateISO.prefix(4))",
            "return parts.joined(separator: \" \\u{00b7} \")",
            "if let summary = row.summary, !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return summary } return row.header.isEmpty ? row.documentId : row.header",
            "static let denseThreshold = 25",
            "let start = cal.date(byAdding: .year, value: -1, to: upper) ?? lower",
            "Set(seriesKeys.filter { $0 != chronologyOtherSeriesKey })",
            #"return VolumeLabels.distilledVolumeLabel(volumeId: key, subseries: entry?.subseries ?? "", title: entry?.displayTitle ?? key)"#,
        ], file: "Chronology.swift")
        NoteViewParityTests.expect(try Self.web("analytics/ChronologyScreen.tsx"), holds: ["const denseThreshold = 25;"], file: "ChronologyScreen.tsx")
        // The section's aggregate line (`ChronologyAggregateText`), its counts grouped as `String(localized:)` groups them.
        NoteViewParityTests.expect(view, holds: [
            "parts.append(String(localized: \"chronology.agg.volumes.v2\", defaultValue: \"\\(volumes) volume\\(volumes == 1 ? \"\" : \"s\")\"))",
            "parts.append(CountCopy.phrase(subseries, one: String(localized: \"chronology.agg.subseries.one\", defaultValue: \"%@ subseries\"), many: String(localized: \"chronology.agg.subseries.many\", defaultValue: \"%@ subseries\")))",
            "if editorialNotes > 0 { parts.append(String(localized: \"chronology.agg.editorial.v2\", defaultValue: \"\\(editorialNotes) editorial note\\(editorialNotes == 1 ? \"\" : \"s\")\")) } return parts.joined(separator: \" · \")",
        ], file: "ChronologyView.swift")
        NoteViewParityTests.expect(server, holds: [
            "parts.append(appWords(\"chronology.agg.volumes.v2\", \"\\(grouped(volumes)) volume\\(volumes == 1 ? \"\" : \"s\")\"))",
            "parts.append(CountCopy.phrase(subseries, one: appWords(\"chronology.agg.subseries.one\", \"%@ subseries\"), many: appWords(\"chronology.agg.subseries.many\", \"%@ subseries\"), locale: SearchItem.locale))",
            "if editorialNotes > 0 { parts.append(appWords(\"chronology.agg.editorial.v2\", \"\\(grouped(editorialNotes)) editorial note\\(editorialNotes == 1 ? \"\" : \"s\")\")) } return parts.joined(separator: \" · \")",
        ], file: "Chronology.swift")
        #expect(ChronologyViewRules.aggregateLine(volumes: 1, subseries: 1, editorialNotes: 0) == "1 volume · 1 subseries")
        #expect(ChronologyViewRules.aggregateLine(volumes: 1_204, subseries: 2, editorialNotes: 3) == "1,204 volumes · 2 subseries · 3 editorial notes")
        #expect(ChronologyViewRules.summaryLine(totalShown: 7_000, isCapped: true, chartShowsFullDistribution: true)
                == "7,000 documents. The chart shows them all, and the list the first 5,000. Choose fewer days to see the rest.")
        #expect(ChronologyViewRules.summaryLine(totalShown: 5_000, isCapped: true, chartShowsFullDistribution: false)
                == "5,000 documents. The list shows the first 5,000. Choose fewer days to see the rest.")
        #expect(ChronologyViewRules.summaryLine(totalShown: 1, isCapped: false, chartShowsFullDistribution: false) == "1 document")
    }

    /// The app's words the server writes, each under its key where the app's source writes it.
    @Test func theAppsWordsAreTheServers() throws {
        let words: [(file: String, key: String, value: String, server: String, mirror: String)] = [
            ("Analytics/AnalyticsView.swift", "analytics.axis.year", "Year", "CorpusAnalytics.swift", "Year"),
            ("Analytics/AnalyticsView.swift", "analytics.axis.decade", "Decade", "CorpusAnalytics.swift", "Decade"),
            ("Analytics/AnalyticsView.swift", "analytics.axis.month", "Month", "CorpusAnalytics.swift", "Month"),
            ("Analytics/AnalyticsView.swift", "analytics.axis.date", "Date", "CorpusAnalytics.swift", "Date"),
            ("Analytics/AnalyticsView.swift", "analytics.axis.subseries", "Subseries", "CorpusAnalytics.swift", "Subseries"),
            ("Analytics/AnalyticsView.swift", "analytics.axis.volume", "Volume", "CorpusAnalytics.swift", "Volume"),
            (Self.corpusCopy, "analytics.figure.legend.occurrences.one", "%@ occurrence", "CorpusAnalytics.swift", "%@ occurrence"),
            (Self.corpusCopy, "analytics.figure.legend.occurrences.many", "%@ occurrences", "CorpusAnalytics.swift", "%@ occurrences"),
            (Self.corpusCopy, "analytics.figure.legend.docs.one", "%@ doc", "CorpusAnalytics.swift", "%@ doc"),
            (Self.corpusCopy, "analytics.figure.legend.docs.many", "%@ docs", "CorpusAnalytics.swift", "%@ docs"),
            // The volumes with no scope are the ones "you’ve indexed" in the app. A reader here indexes none, and Settings may be
            // closed to them, so the server says whose index it is. A scope's captions are the app's own.
            (Self.corpusCopy, "analytics.normalize.caption", "The chart divides each year’s matches by all of that year’s documents in the volumes you’ve indexed.",
             "CorpusAnalytics.swift", "The chart divides each year’s matches by all of that year’s documents in the volumes this server has indexed."),
            (Self.corpusCopy, "analytics.normalize.caption.scope", "The chart divides each year’s matches by all of that year’s documents in this scope’s indexed volumes.",
             "CorpusAnalytics.swift", "The chart divides each year’s matches by all of that year’s documents in this scope’s indexed volumes."),
            (Self.corpusCopy, "analytics.normalize.caption.decade", "The chart divides each decade’s matches by all of that decade’s documents in the volumes you’ve indexed.",
             "CorpusAnalytics.swift", "The chart divides each decade’s matches by all of that decade’s documents in the volumes this server has indexed."),
            (Self.corpusCopy, "analytics.normalize.caption.decade.scope", "The chart divides each decade’s matches by all of that decade’s documents in this scope’s indexed volumes.",
             "CorpusAnalytics.swift", "The chart divides each decade’s matches by all of that decade’s documents in this scope’s indexed volumes."),
            ("Analytics/AnalyticsView.swift", "analytics.exactUnsupported.title", "Exact-Word Charting Isn’t Available", "CorpusAnalytics.swift", "Exact-Word Charting Isn’t Available"),
            (Self.corpusCopy, "analytics.empty.title", "No Results", "CorpusAnalytics.swift", "No Results"),
            (Self.corpusCopy, "analytics.empty.detail", "No indexed documents match “\\(quoted(terms))”.", "CorpusAnalytics.swift", "No indexed documents match “\\(quotedTerm)”."),
            (Self.corpusCopy, "analytics.empty.detail.scope", "No indexed document in this scope matches “\\(quoted(terms))”. Choose another scope above the chart.",
             "CorpusAnalytics.swift", "No indexed document in this scope matches “\\(quotedTerm)”. Choose another scope above the chart."),
            (Self.corpusCopy, "analytics.undated.title", "No Dates to Chart", "CorpusAnalytics.swift", "No Dates to Chart"),
            (Self.corpusCopy, "analytics.undated.detail",
             "None of the documents that match this term has a date. By Year and By Decade count each one in the first year its volume covers.",
             "CorpusAnalytics.swift", "None of the documents that match this term has a date. By Year and By Decade count each one in the first year its volume covers."),
            (Self.corpusCopy, "analytics.years.empty.title", "No Matches in These Years", "CorpusAnalytics.swift", "No Matches in These Years"),
            (Self.corpusCopy, "analytics.dispersion.volumes.one", "Found in %2$@ of %1$@ indexed volume.", "CorpusAnalytics.swift", "Found in %2$@ of %1$@ indexed volume."),
            (Self.corpusCopy, "analytics.dispersion.volumes.many", "Found in %2$@ of %1$@ indexed volumes.", "CorpusAnalytics.swift", "Found in %2$@ of %1$@ indexed volumes."),
            (Self.corpusCopy, "analytics.dispersion.concentration", "Three of them hold \\(dispersion.topThreePercent)% of these documents.",
             "CorpusAnalytics.swift", "Three of them hold \\(dispersion.topThreePercent)% of these documents."),
            ("Analytics/AnalyticsView.swift", "analytics.chart.source.other", "Other volumes", "CorpusAnalytics.swift", "Other volumes"),
            // The scope with nothing narrowed, over the volumes indexed (`wholeScope: .indexed`, FRUS-Explorer#2187).
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.indexed", "All indexed volumes", "CorpusAnalytics.swift", "All indexed volumes"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.custom", "Selected volumes", "CorpusAnalytics.swift", "Selected volumes"),
            ("Chronology/ChronologyView.swift", "chronology.overflow.header", "Extends beyond this range", "Chronology.swift", "Extends beyond this range"),
            ("Chronology/ChronologyView.swift", "chronology.overflow.footer",
             "These documents are dated to a span that starts before your range or ends after it, so they’re listed here, not on the chart.", "Chronology.swift",
             "These documents are dated to a span that starts before your range or ends after it, so they’re listed here, not on the chart."),
            ("Chronology/ChronologyView.swift", "chronology.chart.other", "Other volumes", "Chronology.swift", "Other volumes"),
            ("Chronology/ChronologyView.swift", "chronology.chart.x", "Date", "Chronology.swift", "Date"),
            ("Chronology/ChronologyView.swift", "chronology.chart.y", "Documents", "Chronology.swift", "Documents"),
            ("Chronology/ChronologyView.swift", "chronology.chart.series", "Volume", "Chronology.swift", "Volume"),
        ]
        var read: [String: String] = [:]
        for word in words {
            let app = try read[word.file] ?? Self.app(word.file)
            read[word.file] = app
            let server = try read[word.server] ?? Self.server("Sources/FRUSLightAPI/\(word.server)")
            read[word.server] = server
            #expect(app.contains("String(localized: \"\(word.key)\", defaultValue: \"\(word.value)\")"), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(server.contains("appWords(\"\(word.key)\", \"\(word.mirror)\")"), "\(word.server) writes \(word.key) as \(word.mirror)")
        }
        // The words a format string carries, written through `String(format:)`.
        let chrome = try Self.app("Analytics/AnalyticsChartChrome.swift")
        #expect(chrome.contains("localized: \"analytics.scope.subject.none %@\", defaultValue: \"%@ — none indexed yet\"), baseLabel))"))
        #expect(chrome.contains("localized: \"analytics.scope.subject.indexed %@ %lld %lld\", defaultValue: \"%@ (%lld of %lld indexed)\"), baseLabel, Int64(indexed.count), Int64(profileVolumeIds.count)))"))
        let chronology = try Self.app("Chronology/ChronologyView.swift")
        for (key, value) in [("chronology.overflow.begins %@", "begins %@ · before range"), ("chronology.overflow.ends %@", "ends %@ · after range"),
                             ("chronology.showAll %@", "Show all %@ on this date"), ("chronology.filter.active %@", "Showing %@ only")] {
            #expect(chronology.contains("localized: \"\(key)\", defaultValue: \"\(value)\")"), "ChronologyView.swift writes \(key)")
            #expect(try Self.server("Sources/FRUSLightAPI/Chronology.swift").contains("appWords(\"\(key)\", \"\(value)\")"), "Chronology.swift writes \(key)")
        }
    }

    /// The app's words the browser app takes, each where the app's source writes it, and in copy.ts's block.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            ("Analytics/AnalyticsView.swift", "analytics.title", "Corpus Analytics", "corpusAnalytics", "title"),
            ("Analytics/AnalyticsView.swift", "analytics.term.placeholder", "Term…", "corpusAnalytics", "termPlaceholder"),
            ("Analytics/AnalyticsView.swift", "analytics.search.button", "Search", "corpusAnalytics", "search"),
            ("Analytics/AnalyticsView.swift", "analytics.prompt.title", "Enter a Term", "corpusAnalytics", "promptTitle"),
            // With no index to read, the app's index waits to open; here the server's own sentence, under it, says why it has none.
            (Self.boot, "boot.preparingIndex", "Preparing your index…", "corpusAnalytics", "preparing"),
            (Self.corpusCopy, "analytics.error.title", "This Chart Didn’t Load", "corpusAnalytics", "errorTitle"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.menu.a11y", "Analysis scope", "corpusAnalytics", "scope"),
            // The menu's help, one text on every page that has the menu, and the scope with nothing narrowed: over the volumes
            // indexed on Corpus, Person and Cross-Reference Analytics, and over the series on Archival Analytics and the semantic
            // map (FRUS-Explorer#2187).
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.menu.help",
             "Count only the volumes you choose: a subseries, a volume, a subject, or one of your volume scopes.", "corpusAnalytics", "scopeHelp"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.indexed", "All indexed volumes", "corpusAnalytics", "allIndexed"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.wholeCorpus", "Whole corpus", "corpusAnalytics", "wholeCorpus"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.bySubseries", "By Subseries", "corpusAnalytics", "bySubseries"),
            // The menu's other folded lists (S38f).
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.byVolume", "By Volume", "corpusAnalytics", "byVolume"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.bySubject", "By Subject", "corpusAnalytics", "bySubject"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.customScopes", "My Volume Scopes", "corpusAnalytics", "customScopes"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.scope.subject.experimental", "Subjects — experimental", "corpusAnalytics", "topicsNote"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.yearRange.chip.a11y", "Year range", "corpusAnalytics", "yearRange"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.yearRange.start.a11y", "Start year", "corpusAnalytics", "startYear"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.yearRange.end.a11y", "End year", "corpusAnalytics", "endYear"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.yearRange.reset", "Reset", "corpusAnalytics", "reset"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.yearRange.reset.help", "Show every year again.", "corpusAnalytics", "resetHelp"),
            ("Analytics/AnalyticsChartChrome.swift", "analytics.yearRange.reset.help.volumes", "Show every year and every volume again.", "corpusAnalytics", "resetHelpVolumes"),
            ("Analytics/AnalyticsView.swift", "analytics.yearRange.categoricalNote",
             "By Subseries and By Volume count every year, whatever years you’ve chosen.", "corpusAnalytics", "categoricalNote"),
            ("Analytics/AnalyticsView.swift", "analytics.axis.help", "Group the chart", "corpusAnalytics", "groupByHelp"),
            ("Analytics/AnalyticsView.swift", "analytics.axis.section.overTime", "Over time", "corpusAnalytics", "overTime"),
            ("Analytics/AnalyticsView.swift", "analytics.axis.section.brokenDown", "Broken down by", "corpusAnalytics", "brokenDown"),
            ("Analytics/AdministrationPresetMenu.swift", "analytics.adminPreset.label", "Administration", "corpusAnalytics", "administration"),
            ("Analytics/AdministrationPresetMenu.swift", "analytics.adminPreset.help",
             "Set the year range to a presidential administration’s years in office", "corpusAnalytics", "administrationHelp"),
            ("Analytics/AnalyticsView.swift", "analytics.measure.picker", "Measure", "corpusAnalytics", "measure"),
            ("Analytics/AnalyticsView.swift", "analytics.measure.help",
             "Count matching documents, or every occurrence of the word. A term mentioned fifty times in one document is one document and fifty occurrences, so the two can move in opposite directions.",
             "corpusAnalytics", "measureHelp"),
            ("Analytics/AnalyticsView.swift", "analytics.normalize.picker", "Values", "corpusAnalytics", "values"),
            ("Analytics/AnalyticsView.swift", "analytics.normalize.help",
             "Plot raw matching-document counts, or each period’s matches as a share of the indexed documents in that period so a rising corpus size doesn’t masquerade as a rising term.",
             "corpusAnalytics", "valuesHelp"),
            ("Analytics/AnalyticsView.swift", "analytics.fitLine.toggle", "Curve", "corpusAnalytics", "fitLine"),
            (Self.corpusCopy, "analytics.fitLine.help", "Draw a curve that joins the bars’ tops. It isn’t a trend line.", "corpusAnalytics", "fitLineHelp"),
            (Self.corpusCopy, "analytics.fitLine.help.points", "Draw a curve that joins the points. It isn’t a trend line.", "corpusAnalytics", "fitLineHelpPoints"),
            ("Analytics/AnalyticsView.swift", "analytics.colors.count.v2", "Colors per chart", "corpusAnalytics", "colors"),
            ("Analytics/AnalyticsView.swift", "analytics.colors.help.v2",
             "How many colors the bars use; with more volumes, the last is a gray “Other volumes”", "corpusAnalytics", "colorsHelp"),
            ("Analytics/AnalyticsView.swift", "analytics.export.menu", "Export", "corpusAnalytics", "export"),
            ("Analytics/AnalyticsView.swift", "analytics.export.menu.help", "Save this chart or its numbers, with how they were counted.", "corpusAnalytics", "exportHelp"),
            ("Analytics/AnalyticsView.swift", "analytics.export.csv", "Chart data (CSV)…", "corpusAnalytics", "exportCSV"),
            ("Analytics/AnalyticsView.swift", "analytics.export.png", "Figure (PNG)…", "corpusAnalytics", "exportPNG"),
            ("Analytics/AnalyticsView.swift", "analytics.export.error.title", "Export Failed", "corpusAnalytics", "exportFailed"),
            ("Analytics/AnalyticsView.swift", "analytics.export.error.render", "The app couldn’t draw the figure. Try again.", "corpusAnalytics", "renderError"),
            ("Analytics/AnalyticsView.swift", "analytics.handoff.viewDocuments.counting", "View documents", "corpusAnalytics", "viewDocuments"),
            ("Analytics/AnalyticsView.swift", "analytics.drillIn.hint", "Select a bar to open the matching documents in Search.", "corpusAnalytics", "drillHint"),
            ("Analytics/AnalyticsView.swift", "analytics.chart.source.series", "Volume", "corpusAnalytics", "volume"),
            ("Chronology/ChronologyView.swift", "chronology.title", "Chronology", "chronology", "title"),
            ("Chronology/ChronologyView.swift", "chronology.range.from", "From", "chronology", "from"),
            ("Chronology/ChronologyView.swift", "chronology.range.to", "To", "chronology", "to"),
            ("Chronology/ChronologyView.swift", "chronology.show", "Show", "chronology", "show"),
            ("Chronology/ChronologyView.swift", "chronology.searchRange", "Search in this range", "chronology", "searchRange"),
            ("Chronology/ChronologyView.swift", "chronology.prompt.title", "Choose a Date Range", "chronology", "promptTitle"),
            // The prompt names what the list holds, the documents indexed, since FRUS-Explorer#2187.
            ("Chronology/ChronologyView.swift", "chronology.prompt.detail.mac.v2",
             "Pick a start and end date, then click Show to browse every indexed document from that period.", "chronology", "promptDetail"),
            ("Chronology/ChronologyView.swift", "chronology.empty.title", "No Documents", "chronology", "emptyTitle"),
            // With no index to read, as in Corpus Analytics.
            (Self.boot, "boot.preparingIndex", "Preparing your index…", "chronology", "preparing"),
            (Self.chronologyCopy, "chronology.error.title", "These Dates Didn’t Load", "chronology", "errorTitle"),
            ("Chronology/ChronologyView.swift", "chronology.chart.hide", "Hide chart", "chronology", "hideChart"),
            ("Chronology/ChronologyView.swift", "chronology.chart.show", "Show chart", "chronology", "showChart"),
            ("Chronology/ChronologyView.swift", "chronology.chart.toggle.help", "Show or hide the document distribution chart", "chronology", "chartToggleHelp"),
            ("Chronology/ChronologyView.swift", "chronology.sort.oldest", "Oldest first", "chronology", "oldestFirst"),
            ("Chronology/ChronologyView.swift", "chronology.sort.newest", "Newest first", "chronology", "newestFirst"),
            ("Chronology/ChronologyView.swift", "chronology.sort.help", "Toggle chronological order", "chronology", "sortHelp"),
            ("Chronology/ChronologyView.swift", "chronology.colors.count.v2", "Colors per chart", "chronology", "colors"),
            ("Chronology/ChronologyView.swift", "chronology.colors.help.v2",
             "How many colors the chart uses; with more volumes, the last is a gray “Other volumes”", "chronology", "colorsHelp"),
            ("Chronology/ChronologyView.swift", "chronology.chart.x", "Date", "chronology", "chartX"),
            ("Chronology/ChronologyView.swift", "chronology.chart.y", "Documents", "chronology", "chartY"),
            ("Chronology/ChronologyView.swift", "chronology.chart.series", "Volume", "chronology", "chartSeries"),
            ("Chronology/ChronologyView.swift", "chronology.chart.legend.hint", "Filters the list to this volume", "chronology", "legendHint"),
            ("Chronology/ChronologyView.swift", "chronology.filter.clear", "Show all", "chronology", "showAll"),
            ("Chronology/ChronologyView.swift", "chronology.badge.approx", "~ approximate", "chronology", "approximate"),
            ("Chronology/ChronologyView.swift", "chronology.badge.editorial", "Editorial note", "chronology", "editorialNote"),
            ("Chronology/ChronologyView.swift", "chronology.badge.frontMatter", "Front matter", "chronology", "frontMatter"),
            ("Chronology/ChronologyView.swift", "chronology.undated.note", "Documents with no date aren’t shown.", "chronology", "undatedNote"),
            ("App/MainWindowView.swift", "mainwindow.tools.analytics", "Analytics", "app", "analytics"),
            ("App/MainWindowView.swift", "mainwindow.tools.corpusAnalytics", "Corpus Analytics", "app", "corpusAnalytics"),
            ("App/MainWindowView.swift", "mainwindow.tools.chronology", "Chronology", "app", "chronology"),
        ]
        var read: [String: String] = [:]
        for word in words {
            let app = try read[word.file] ?? Self.app(word.file)
            read[word.file] = app
            #expect(NoteViewParityTests.writes(app, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            let block = try NoteViewParityTests.block(word.block, of: copy)
            #expect(block.contains("\(word.web): '\(word.value)'"), "copy.ts's \(word.block) block has \(word.web): \(word.value)")
        }
        // The kit's axis names, which the menu shows before a chart is drawn.
        let axes = try Self.kit("FRUSCoreKit/Analytics/AnalyticsChartAxis.swift")
        let block = try NoteViewParityTests.block("corpusAnalytics", of: copy)
        for (key, value, web) in [("analytics.axis.byDecade", "By Decade", "byDecade"), ("analytics.axis.byYear", "By Year", "byYear"),
                                  ("analytics.axis.byMonth", "By Month", "byMonth"), ("analytics.axis.byDay", "By Day", "byDay"),
                                  ("analytics.axis.bySubseries", "By Subseries", "bySubseries"), ("analytics.axis.byVolume", "By Volume", "byVolume"),
                                  ("analytics.measure.documents", "Documents", "documents"), ("analytics.measure.occurrences", "Occurrences", "occurrences"),
                                  ("analytics.normalize.raw", "Raw count", "raw"), ("analytics.normalize.percent", "% of documents", "percent")] {
            let source = key.hasPrefix("analytics.measure") ? try Self.kit("FRUSCoreKit/Analytics/AnalyticsValueUnit.swift") : axes
            #expect(NoteViewParityTests.writes(source, key, value), "the kit writes \(key) as \(value)")
            #expect(block.contains("\(web): '\(value)'"), "copy.ts's corpusAnalytics block has \(web): \(value)")
        }
        // The chart's description, which the app gives its chart for VoiceOver.
        let chronology = try Self.app("Chronology/ChronologyView.swift")
        #expect(NoteViewParityTests.writes(chronology, "chronology.chart.a11y",
                                           "Document distribution over the selected dates, stacked by volume. Counts are listed in the legend and in each date section below."))
        #expect(try NoteViewParityTests.block("chronology", of: copy).contains(
            "chartDescription: 'Document distribution over the selected dates, stacked by volume. Counts are listed in the legend and in each date section below.'"))

        // The web's own words, each beside the app's it stands for, so that a change to the app's is read.
        try ArchivalAndSeriesMirrorParityTests.expect([
            // The app's reader can index more volumes too, which a server's can't.
            ("Chronology/ChronologyView.swift", #""chronology.empty.detail", defaultValue: "No indexed documents fall within this date range. Try widening it or indexing more volumes.")"#,
             Self.copy, "emptyDetail: 'No indexed documents fall within this date range. Try widening it.',"),
            // The prompt names what the chart counts, the volumes indexed (FRUS-Explorer#2187). Here the server indexed them.
            (Self.corpusView, #"String(localized: "analytics.prompt.detail.mac.v2", defaultValue: "Type a keyword and click Search to chart its frequency across the volumes you’ve indexed.")"#,
             Self.copy, #"promptDetail: 'Type a keyword and click Search to chart its frequency across the volumes this server has indexed.',"#),
            // The app's tooltip sends the reader to the ⓘ for why Search's count can differ. The web has no ⓘ, so the tooltip says
            // what the ⓘ says of the search that View documents opens.
            (Self.corpusView, #"localized: "analytics.handoff.help.v3", defaultValue: "Open these documents in Search. Search’s count can differ from the chart’s, and the ⓘ says why.""#,
             Self.copy, #"handoffHelp: 'Open these documents in Search. Search’s count can differ from the chart’s. When you’ve narrowed the years, Search counts every document whose dates overlap them."#),
            ("Theme/FRUSTheme.swift", #"defaultValue: "When you’ve narrowed the years, Search counts every document whose dates overlap them. So it includes a document that starts earlier, and it leaves out a page with no date. Search can also read your notes and summaries and use your filters. The chart counts document text only, so View documents opens Search with notes and summaries off.""#,
             Self.copy, #"So it includes a document that starts earlier, and it leaves out a page with no date. The chart counts document text only, so Search opens with notes and summaries off.',"#),
            // Why a chart or a range didn't load. The app says that its index didn't answer, and to close the window and open it
            // again. The web has no window to close, and the server says what went wrong in its own sentence.
            (Self.corpusCopy, #"String(localized: "analytics.error.detail", defaultValue: "The app couldn’t count this term, because the search index didn’t answer. Close Corpus Analytics and open it again.")"#,
             Self.corpusScreen, #"<Empty failed title={words.errorTitle} detail={errorMessage(chart.error)} />"#),
            (Self.chronologyCopy, #"String(localized: "chronology.error.detail", defaultValue: "The app couldn’t read these dates, because the search index didn’t answer. Close Chronology and open it again.")"#,
             Self.chronologyScreen, #"<Empty failed title={words.errorTitle} detail={errorMessage(loaded.error)} />"#),
            (Self.chronologyView, #"if appState.indexingPipeline == nil { BootPlaceholderView().givesWayToIndexFailure(in: appState)"#,
             Self.chronologyScreen, #"<Empty failed title={noIndexTitle(context.error, words.preparing) ?? words.errorTitle} detail={errorMessage(context.error)} />"#),
        ])
    }
}
