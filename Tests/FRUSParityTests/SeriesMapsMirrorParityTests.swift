// What Series Maps mirrors of the app's window of the series' three maps (PLAN's S34d), held to the app's source at the
// pin, line beside line: the Show picker and Meaning's header (`SeriesMapsHeader`, L93); the Timeline's raster
// (`SeriesChronologyRaster`), its rows (`SeriesChronologyRows`) and the figure's rectangle (`exportChronologyFigure`); a
// click's day and a step from it (`SeriesViewsModel`); the day's card (`SeriesDayCard`) and Chronology around its day
// (`openChronology(around:)`); and every word the server writes and copy.ts holds, under the app's key, a server's where
// the app's names a device or a build. That the counts, the rows and the cards are the kit's over the bundled files is
// `SeriesMapsParityTests`'.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct SeriesMapsMirrorParityTests {
    static let raster = "Semantic/Series/SeriesChronologyRaster.swift"
    static let rows = "Semantic/Series/SeriesChronologyView.swift"
    static let model = "Semantic/Series/SeriesViewsModel.swift"
    static let cards = "Semantic/Series/SeriesSelectionCards.swift"
    static let graph = "Semantic/Series/SeriesGraphView.swift"
    static let header = "Semantic/SemanticAnalyticsView.swift"
    static let window = "Semantic/Map/SemanticMapSpikeView.swift"
    static let exporter = "Analytics/Export/AnalyticsFigureExport.swift"
    static let server = "Sources/FRUSLightAPI/SeriesMaps.swift"
    static let rules = "web:analytics/seriesTimelineRules.ts"
    static let timeline = "web:analytics/SeriesTimeline.tsx"
    static let figure = "web:analytics/seriesTimelineFigure.ts"
    static let headerWeb = "web:analytics/SeriesMapsHeader.tsx"
    static let screen = "web:analytics/SemanticAnalyticsScreen.tsx"

    @Test func theTimelinesStripsAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.raster, #"static let ground = SIMD3<Float>(0.06, 0.07, 0.09)"#,
             Self.rules, #"export const ground: readonly [number, number, number] = [0.06, 0.07, 0.09];"#),
            (Self.raster, #"static let stripWidth = 3_653"#, Self.rules, #"export const stripWidth = 3_653;"#),
            (Self.raster, #"static let stripHeight = 96"#, Self.rules, #"export const stripHeight = 96;"#),
            (Self.raster, #"static let stripWidth = 3_653"#, Self.server, #"static let stripWidth = 3_653"#),
            (Self.raster, #"static let stripHeight = 96"#, Self.server, #"static let stripHeight = 96"#),
            // The lens's colours, opaque over the ground with a floor to their alpha, and light grey past the palette;
            // a colour packed as the raster packs it, in single precision.
            (Self.raster, #"guard slot < palette.count else { return SIMD3<Float>(0.8, 0.8, 0.8) }"#,
             Self.rules, #"if (!colour) return pack([0.8, 0.8, 0.8]);"#),
            (Self.raster, #"let alpha = max(colour.w, 0.55)"#, Self.rules, #"const alpha = float(Math.max(float(colour[3]), 0.55));"#),
            (Self.raster, #"return ground * (1 - alpha) + SIMD3(colour.x, colour.y, colour.z) * alpha"#,
             Self.rules, #"float(float(float(ground[index]) * float(1 - alpha)) + float(float(colour[index]) * alpha));"#),
            (Self.raster, #"func byte(_ value: Float) -> UInt32 { UInt32((min(max(value, 0), 1) * 255).rounded()) }"#,
             Self.rules, #"const byte = (value: number) => Math.round(float(Math.min(Math.max(float(value), 0), 1) * 255));"#),
            // The densest month's band, the shown chronology's, from its first day to the next month's.
            (Self.raster, #"let band = pack(ground + 0.045)"#, Self.rules, #"const band = pack(lifted(0.045));"#),
            (Self.raster, #"for x in start..<Int(next - whole.firstDay) { column(x, from: 0, to: height, band) }"#,
             Self.rules, #"for (let x = start - row.firstDay; x < next - row.firstDay; x += 1) column(x, 0, height, band);"#),
            // The band is the shown chronology's, the scope's under a scope: the answer's rows are the chronology counted
            // under the request's scope, and each row's band its own densest month.
            (Self.raster, #"let shown = scoped ?? whole"#,
             Self.server, #"let (shown, _) = try await shown(lens: lens, mask: mask) let chronology = shown.chronology"#),
            (Self.raster, #"if let month = shown.densestMonth {"#, Self.server, #"let band = row.densestMonth.map { month -> [Int] in"#),
            (Self.raster, #"""
             let next = month.month == 12
                 ? SeriesMapArtifacts.day(year: month.year + 1, month: 1, day: 1)
                 : SeriesMapArtifacts.day(year: month.year, month: month.month + 1, day: 1)
             """#,
             Self.server, #"""
             let next = month.month == 12
                 ? SeriesMapArtifacts.day(year: month.year + 1, month: 1, day: 1)
                 : SeriesMapArtifacts.day(year: month.year, month: month.month + 1, day: 1)
             """#),
            // A faint line at each new year, short of the baseline.
            (Self.raster, #"let yearLine = pack(ground + 0.022)"#, Self.rules, #"const yearLine = pack(lifted(0.022));"#),
            (Self.raster, #"for year in (whole.decade + 1)..<(whole.decade + 10) {"#,
             Self.server, #"years: ((row.decade + 1)..<(row.decade + 10)).map { Int(SeriesMapArtifacts.day(year: $0, month: 1, day: 1)) })"#),
            (Self.raster, #"from: 0, to: height - 1, yearLine)"#,
             Self.rules, #"for (const year of row.years) column(year - row.firstDay, 0, height - 1, yearLine);"#),
            // A day's column on the series' square-root scale against its busiest day, as the server counts it: under a
            // scope the series' column is grey ground, and the scope's stands on it, a pixel at the least.
            (Self.raster, #"peak: whole.peakDayDocuments, colours: colours)"#, Self.server, #"let peak = whole.peakDayDocuments"#),
            (Self.raster, #"let barHeight = Int((SeriesChronology.barFraction(documents: total, peak: peak) * Double(height - 1)).rounded())"#,
             Self.server, #"UInt8(clamping: Int((SeriesChronology.barFraction(documents: documents, peak: peak) * scale).rounded()))"#),
            (Self.raster, #"let ghost = pack(SIMD3<Float>(repeating: 0.24))"#, Self.rules, #"const ghost = pack([0.24, 0.24, 0.24]);"#),
            (Self.raster, #"column(day, from: height - 1 - barHeight, to: height - 1, ghost)"#,
             Self.rules, #"column(day.offset, height - 1 - day.whole, height - 1, ghost);"#),
            (Self.raster, #"stack(scoped, day: day, total: inScope, height: max(1, scopedHeight), x: day, colours: packed,"#,
             Self.rules, #"if (total > 0) stack(pixels, day.counts, total, Math.max(1, day.scoped), day.offset, colours);"#),
            // Each slot's share of the column, the first at the bottom.
            (Self.raster, #"let top = Int((Double(below) / Double(total) * Double(height)).rounded())"#,
             Self.rules, #"const top = Math.round((below / total) * height);"#),
            (Self.raster, #"for y in (base - top)..<(base - drawn) where y >= 0 { pixels[y * width + x] = colours[slot] }"#,
             Self.rules, #"for (let y = base - top; y < base - drawn; y += 1) { if (y < 0) continue;"#),
            // The baseline, as long as the decade.
            (Self.raster, #"let base = pack(ground + 0.10)"#, Self.rules, #"const baseline = pack(lifted(0.1));"#),
            (Self.raster, #"for x in 0..<whole.dayCount { pixels[(height - 1) * width + x] = base }"#,
             Self.rules, #"for (let x = 0; x < row.dayCount; x += 1) set(x, height - 1, baseline);"#),
        ])
    }

    @Test func theTimelinesRowsAndFigureAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.rows, #"nonisolated static let labelColumn: CGFloat = 52"#, Self.rules, #"export const labelColumn = 52;"#),
            (Self.rows, #"nonisolated static let spacing: CGFloat = 8"#, Self.rules, #"export const spacing = 8;"#),
            (Self.rows, #"nonisolated static let stripHeight: CGFloat = 48"#, Self.rules, #"export const rowStripHeight = 48;"#),
            (Self.rows, #"nonisolated static let labelSpacing: CGFloat = 10"#, Self.rules, #"export const labelSpacing = 10;"#),
            (Self.rows, #"nonisolated static let markerLift: CGFloat = 5"#, Self.rules, #"export const markerLift = 5;"#),
            (Self.rows, #"nonisolated static let markerSize: CGFloat = 6"#, Self.rules, #"export const markerSize = 6;"#),
            (Self.rows, #"max(0, width - labelColumn - spacing)"#, Self.rules, #"return Math.max(0, width - labelColumn - spacing);"#),
            (Self.rows, #"CGFloat(rows) * (stripHeight + labelSpacing + 30) + 8"#,
             Self.rules, #"return rows * (rowStripHeight + labelSpacing + 30) + 8;"#),
            (Self.rows, #"CGFloat(rows) * (stripHeight + labelSpacing + 30) + 8"#, Self.server, #"Double(rows) * (48 + 10 + 30) + 8"#),
            // A decade's labels on one line, its busiest days' marks at the middle of their columns, and what it says
            // to a screen reader, its way to the busiest day among it.
            (Self.rows, #"Text(verbatim: labels(row).joined(separator: "  ·  "))"#, Self.timeline, #"{row.labels.join('  ·  ')}"#),
            (Self.rows, #"Text(verbatim: labels(row).joined(separator: "  ·  "))"#, Self.figure, #"context.fillText(row.labels.join('  ·  '), left, top + 10, width);"#),
            (Self.rows, #"let offset = CGFloat(day - row.firstDay) + 0.5"#, Self.rules, #"return (day - row.firstDay + 0.5) / stripWidth;"#),
            (Self.rows, #"([SeriesMapsExport.decadeName(row.decade) + ": " + CountCopy.documents(row.documents)] + labels(row)).joined(separator: ". ")"#,
             Self.server, #"accessibilityLabel: ([SeriesMapsExport.decadeName(row.decade) + ": " + CountCopy.documents(row.documents, locale: SearchItem.locale)] + labels).joined(separator: ". "),"#),
            (Self.rows, #"if let onSelectDay, let day = row.busiestDays.first {"#, Self.timeline, #"const day = row.busiestDays[0];"#),
            // The figure: the exporter's width less its margins, the rows' height and its padding, inset twelve points.
            (Self.exporter, #"static let defaultWidth: CGFloat = 1200"#, Self.server, #"static let figureWidth: Double = 1_200 - 56"#),
            (Self.window, #"let width = AnalyticsFigureExporter.defaultWidth - 56"#, Self.server, #"static let figureWidth: Double = 1_200 - 56"#),
            (Self.window, #"let height = SeriesChronologyRows.height(rows: chronology.rows.count) + 24"#,
             Self.server, #"width: Int(Self.figureWidth), height: Int(Self.rowsHeight(rows: chronology.rows.count) + 24))"#),
            (Self.window, #"stripWidth: SeriesChronologyRows.stripWidth(forRowsWidth: width - 24)) .padding(12)"#,
             Self.figure, #"const width = stripWidthForRows(figure.width - 2 * inset);"#),
            (Self.window, #".padding(12)"#, Self.figure, #"const inset = 12;"#),
        ])
    }

    @Test func aDaysCardIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // A click: its column, and the map's reach for a pointer in days, over the whole series' decade; none found
            // within it clears the card.
            (Self.model, #"static let tapRadius = SemanticMapPicking.tapRadius"#, Self.rules, #"import { type Rgba, tapRadius } from './semanticMapRules';"#),
            (Self.model, #"let columnsPerPoint = CGFloat(SeriesChronologyRaster.stripWidth) / stripWidth"#,
             Self.rules, #"const columnsPerPoint = stripWidth / width;"#),
            (Self.model, #"let day = SeriesSelection.day(atColumn: Int((x * columnsPerPoint).rounded(.down)), of: row)"#,
             Self.rules, #"const column = Math.floor(x * columnsPerPoint);"#),
            (Self.model, #"let reach = Int((Self.tapRadius * columnsPerPoint).rounded(.up))"#,
             Self.rules, #"const reach = Math.ceil(tapRadius * columnsPerPoint);"#),
            (Self.model, #"if let picked = SeriesSelection.nearestDay(to: day, within: reach, in: row) {"#,
             Self.server, #"picked = SeriesSelection.nearestDay(to: SeriesSelection.day(atColumn: column, of: row), within: reach, in: row)"#),
            (Self.model, #"guard stripWidth > 0, let chronology = wholeChronology ?? chronology,"#,
             Self.server, #"guard let row = whole.rows.first(where: { $0.decade == decade }) else {"#),
            (Self.model, #"} else { clearDay() }"#, Self.timeline, #"if (found.iso === undefined) { setSelected(undefined); return; }"#),
            // A step to the day before or after with documents, in or out of the scope; none, and the card stays. The
            // server takes a browser's quick presses together, each the app's one step.
            (Self.model, #"let next = SeriesSelection.step(from: day, forward: forward, in: chronology) else { return }"#,
             Self.server, #"guard let next = SeriesSelection.step(from: at, forward: step == "next", in: whole) else { break }"#),
            // The card's count, its documents in the scope first, and a document by its volume's topic and tag apart.
            (Self.cards, #"let total = String(format: String(localized: "seriesMaps.card.day.count %@", defaultValue: "%@ dated to this day"), CountCopy.documents(documents.all.count))"#,
             Self.server, #"let total = String(format: appWords("seriesMaps.card.day.count %@", "%@ dated to this day"), CountCopy.documents(documents.all.count, locale: SearchItem.locale))"#),
            (Self.cards, #"guard model.scopeFlags != nil else { return total }"#, Self.server, #"guard isScoped else { return total }"#),
            (Self.cards, #"return total + " · " + String(format: String(localized: "seriesMaps.card.day.inScope %@", defaultValue: "%@ in scope"), documents.inScope.count.formatted())"#,
             Self.server, #"return total + " · " + String(format: appWords("seriesMaps.card.day.inScope %@", "%@ in scope"), grouped(documents.inScope.count))"#),
            (Self.window, #"topic: parts?.topic ?? "", tag: parts?.tag ?? key.volumeID,"#, Self.server, #"guard let entry else { return ("", volumeId) }"#),
            (Self.window, #"headline: SeriesMapsExport.documentName(volumeTitle: title, volumeID: key.volumeID, documentID: key.documentID),"#,
             Self.server, #"headline: SeriesMapsExport.documentName(volumeTitle: entry?.displayTitle, volumeID: key.volumeID, documentID: key.documentID),"#),
            (Self.graph, #"title.split(whereSeparator: \.isWhitespace).joined(separator: " ")"#,
             Self.server, #"return (parts.topic.split(whereSeparator: \.isWhitespace).joined(separator: " "), parts.tag)"#),
            // Chronology around the day: the whole window, narrowed over the documents the index holds that overlap it.
            (Self.window, #"let whole = SeriesSelection.wholeChronologyWindow(around: day)"#,
             Self.server, #"let whole = SeriesSelection.wholeChronologyWindow(around: day)"#),
            // The dates read as the app reads them, `try?`: where they cannot be, the whole window stands.
            (Self.window, #"var window = whole"#, Self.server, #"var window = whole"#),
            (Self.window, #"if let entries = try? await pipeline.documentDatesInDateRange("#,
             Self.server, #"if let entries = try? await served.pipeline.documentDatesInDateRange("#),
            (Self.window, #"""
             DateRange(earliest: iso.start, latest: iso.end)) {
                 let rows = entries.compactMap { entry -> (first: Int32, last: Int32)? in
                     guard let first = SeriesSelection.dayNumber(fromISO: entry.dateISO) else { return nil }
                     return (first, entry.dateISOMax.flatMap(SeriesSelection.dayNumber(fromISO:)) ?? first)
                 }
                 window = SeriesSelection.chronologyRange(around: day, overlapping: rows)
             """#,
             Self.server, #"""
             DateRange(earliest: iso.start, latest: iso.end)) {
                 let rows = entries.compactMap { entry -> (first: Int32, last: Int32)? in
                     guard let first = SeriesSelection.dayNumber(fromISO: entry.dateISO) else { return nil }
                     return (first, entry.dateISOMax.flatMap(SeriesSelection.dayNumber(fromISO:)) ?? first)
                 }
                 window = SeriesSelection.chronologyRange(around: day, overlapping: rows)
             """#),
        ])
    }

    @Test func thePickerAndHeaderAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.window, #"Picker(String(localized: "seriesMaps.kind.picker", defaultValue: "Show"), selection: $shownView) {"#,
             Self.screen, #"<fieldset className="segmented series-maps-show"> <legend>{series.show}</legend>"#),
            // Meaning's header shows whole at first, and the reader's choice is kept under the app's key.
            (Self.header, #"@AppStorage("semanticAnalytics.showsAbout") private var showsAbout = true"#,
             Self.headerWeb, #"export const showsAboutKey = 'semanticAnalytics.showsAbout';"#),
            (Self.header, #"@AppStorage("semanticAnalytics.showsAbout") private var showsAbout = true"#,
             Self.headerWeb, #"const [showsAbout, setShowsAbout] = useState(() => stored(showsAboutKey) !== 'false');"#),
            (Self.header, #"if showsAbout { language } else { collapsedLanguage }"#, Self.headerWeb, #"if (!showsAbout) {"#),
            // The Timeline's and the Cross-References' lines, the kit's over the bundled index.
            (Self.header, #"source: SeriesMapsExport.chronologySource(index: index))"#,
             Self.server, #"SeriesMapsAnswer(chronologySource: SeriesMapsExport.chronologySource(index: index, locale: SearchItem.locale),"#),
            (Self.header, #"source: SeriesMapsExport.graphSource(index: index))"#,
             Self.server, #"graphSource: SeriesMapsExport.graphSource(index: index, locale: SearchItem.locale))"#),
        ])
    }

    /// The default value the app's source writes for `key` as a multi-line literal, its lines joined as Swift joins
    /// them: a line ending in a backslash runs on into the next.
    static func multiline(_ source: String, _ key: String) throws -> String {
        let start = try #require(source.range(of: "localized: \"\(key)\""), "the app writes \(key)")
        let open = try #require(source.range(of: "defaultValue: \"\"\"", range: start.upperBound..<source.endIndex))
        let close = try #require(source.range(of: "\"\"\"", range: open.upperBound..<source.endIndex))
        let lines = source[open.upperBound..<close.lowerBound].split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return lines.map { $0.hasSuffix("\\") ? String($0.dropLast()) : $0 + "\n" }.joined().trimmingCharacters(in: .newlines)
    }

    @Test func theWordsAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let window = try sources.app(Self.window)
        let header = try sources.app(Self.header)
        let model = try sources.app(Self.model)
        let cards = try sources.app(Self.cards)
        let rows = try sources.app(Self.rows)
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let block = try NoteViewParityTests.block("seriesMaps", of: copy)
        let server = try SearchSetParityTests.server(Self.server)

        // The words copy.ts holds as the app writes them.
        for (source, key, words, line) in [
            (window, "seriesMaps.kind.picker", "Show", "show: 'Show',"),
            (model, "seriesMaps.kind.language", "Meaning", "map: 'Meaning',"),
            (model, "seriesMaps.kind.chronology", "Timeline", "chronology: 'Timeline',"),
            (model, "seriesMaps.kind.crossReferences", "Cross-References", "crossReferences: 'Cross-References' },"),
            (header, "seriesMaps.header.language.title", "A model’s reading of the series", "title: 'A model’s reading of the series',"),
            (header, "seriesMaps.header.language.experimental",
             "Experimental: a model’s reading, not an editorial fact; editorial annotations sufficient to corroborate similarity measurements absent before 1900.",
             "experimental: 'Experimental: a model’s reading, not an editorial fact; editorial annotations sufficient to corroborate similarity measurements absent before 1900.',"),
            (header, "semanticAnalytics.about.dismiss", "Hide this explanation", "dismiss: 'Hide this explanation',"),
            (header, "semanticAnalytics.about.collapsed", "Experimental — a model’s reading of the language",
             "collapsed: 'Experimental — a model’s reading of the language',"),
            (header, "seriesMaps.header.language.restore", "Experimental. Show what this map measures",
             "restore: 'Experimental. Show what this map measures',"),
            (header, "seriesMaps.header.chronology.title", "A timeline of the entire series", "chronology: 'A timeline of the entire series',"),
            (header, "seriesMaps.header.graph.title", "The entire series’ cross-references", "graph: 'The entire series’ cross-references',"),
            (rows, "seriesMaps.unavailable", "Series maps unavailable", "unavailable: 'Series maps unavailable',"),
            (rows, "seriesMaps.pending", "Loading the series maps…", "pending: 'Loading the series maps…',"),
            (cards, "seriesMaps.card.day.previous", "Previous day with documents", "previous: 'Previous day with documents',"),
            (cards, "seriesMaps.card.day.next", "Next day with documents", "next: 'Next day with documents',"),
            (cards, "semanticMap.selection.dismiss", "Dismiss", "dismiss: 'Dismiss',"),
            (cards, "seriesMaps.card.day.outside", "Outside the scope", "outside: 'Outside the scope',"),
            (cards, "seriesMaps.card.row.open", "Open", "open: 'Open',"),
            (cards, "seriesMaps.card.day.openChronology", "Open in Chronology", "openChronology: 'Open in Chronology',"),
        ] {
            #expect(NoteViewParityTests.writes(source, key, words), "the app writes \(key)")
            #expect(block.contains(line), "copy.ts holds \(line)")
        }
        // Meaning's line, a literal of three lines in the app's source.
        let source = try Self.multiline(try NoteViewParityTests.read(NoteViewParityTests.app, Self.header), "seriesMaps.header.language.source")
        #expect(source.hasPrefix("Every document placed by an AI model’s measurement of its meaning."))
        #expect(block.contains("source: '\(source)',"), "copy.ts holds Meaning's line: \(source)")

        // A server's where the app's name a device.
        for (key, app, web) in [
            ("seriesMaps.card.row.notOnDevice", "Not on this device", "notServed: 'Not on this server',"),
            ("seriesMaps.card.day.chronologyNote", "Chronology lists the documents in the volumes on this device, by day, around this one.",
             "chronologyNote: 'Chronology lists the documents in the volumes on this server, by day, around this one.',"),
        ] {
            #expect(NoteViewParityTests.writes(cards, key, app), "the app writes \(key)")
            #expect(block.contains(web), "copy.ts holds \(web)")
        }

        // The server's words: the series maps' refusals, a server's where the app's names a build, a decade with none
        // and the figure's title.
        #expect(NoteViewParityTests.writes(model, "seriesMaps.noArtifact", "This build does not carry the series maps."))
        #expect(server.contains(#"static let noArtifactWords = "This server does not carry the series maps.""#))
        for (source, key, words) in [
            (model, "seriesMaps.mismatch", "The series maps were made for another semantic map, so they are not being drawn."),
            (model, "seriesMaps.malformed", "The series maps could not be read."),
            (rows, "seriesMaps.chronology.emptyDecade", "No document placed in this decade"),
            (window, "seriesMaps.chronology.export.title", "The series’ chronology"),
        ] {
            #expect(NoteViewParityTests.writes(source, key, words), "the app writes \(key)")
            #expect(server.contains("appWords(\"\(key)\", \"\(words)\")"), "the server writes \(key) as the app does")
        }
    }
}
