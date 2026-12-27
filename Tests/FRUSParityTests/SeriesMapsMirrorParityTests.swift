// What Series Maps mirrors of the app's window of the series' three maps (PLAN's S34d, S34e), held to the app's source
// at the pin, line beside line: the Show picker and Meaning's header (`SeriesMapsHeader`, L93); the Timeline's raster
// (`SeriesChronologyRaster`), its rows (`SeriesChronologyRows`), a decade's line under its own strip, and the figure's
// rectangle (`exportChronologyFigure`); a click's day, a step from it (`SeriesViewsModel`) and its decade scrolled into
// view (`SeriesChronologyView`); the day's card (`SeriesDayCard`) and Chronology around its day
// (`openChronology(around:)`); the Cross-References' links as the renderer draws them (`seriesLinkVertex`, L76, L97),
// its key and labels (`SeriesGraphKey`, `SeriesGraphLabels`, `SeriesGraphLabelLayer`, L93, L100), a document's card
// (`SeriesDocumentCard`), a set's frame and the exports (`exportGraphCSV`, `exportGraphFigure`); and every word the
// server writes and copy.ts holds, under the app's key, a server's where the app's names a device or a build. That the
// counts, the rows, the link states, the labels' places and the cards are the kit's over the bundled files is
// `SeriesMapsParityTests`' and `SeriesMapsGraphParityTests`'.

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
    static let renderer = "Semantic/Map/SemanticMapRenderer.swift"
    static let mapCopy = "Semantic/Map/SemanticMapCopy.swift"
    static let kit = "kit:FRUSCoreKit/Semantic/SeriesGraph.swift"
    static let graphRules = "web:analytics/seriesGraphRules.ts"
    static let graphView = "web:analytics/SeriesGraph.tsx"
    static let graphFigure = "web:analytics/seriesGraphFigure.ts"
    static let graphApi = "web:api/seriesMaps.ts"
    static let webRenderer = "web:analytics/semanticMapRenderer.ts"
    static let styles = "web:styles/app.css"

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
            (Self.rows, #"nonisolated static let markerLane: CGFloat = 10"#, Self.rules, #"export const markerLane = 10;"#),
            (Self.rows, #"nonisolated static let lineGap: CGFloat = 4"#, Self.rules, #"export const lineGap = 4;"#),
            (Self.rows, #"nonisolated static let rowSpacing: CGFloat = 10"#, Self.rules, #"export const rowSpacing = 10;"#),
            (Self.rows, #"nonisolated static let markerLift: CGFloat = 5"#, Self.rules, #"export const markerLift = 5;"#),
            (Self.rows, #"nonisolated static let markerSize: CGFloat = 6"#, Self.rules, #"export const markerSize = 6;"#),
            (Self.rows, #"max(0, width - labelColumn - spacing)"#, Self.rules, #"return Math.max(0, width - labelColumn - spacing);"#),
            (Self.rows, #"CGFloat(rows) * (markerLane + stripHeight + 30) + 8"#,
             Self.rules, #"return rows * (markerLane + rowStripHeight + 30) + 8;"#),
            (Self.rows, #"CGFloat(rows) * (markerLane + stripHeight + 30) + 8"#, Self.server, #"Double(rows) * (10 + 48 + 30) + 8"#),
            // A decade's row: the marks' lane over its strip, and its line under the strip, as the strip's caption, nearer
            // it than the next decade's; on screen a grid whose second column the strip and the line share, and in the
            // figure each at its place.
            (Self.rows, #"VStack(alignment: .leading, spacing: Self.rowSpacing) {"#, Self.styles, #".series-timeline-rows { display: grid; gap: 10px;"#),
            (Self.rows, #"return VStack(alignment: .leading, spacing: Self.lineGap) { HStack(alignment: .bottom, spacing: Self.spacing) {"#,
             Self.styles, #".series-timeline-row { display: grid; grid-template-columns: 52px minmax(0, 1fr); align-items: end; gap: 4px 8px; padding-top: 10px; }"#),
            (Self.rows, #".padding(.top, Self.markerLane)"#,
             Self.styles, #"grid-template-columns: 52px minmax(0, 1fr); align-items: end; gap: 4px 8px; padding-top: 10px; }"#),
            (Self.rows, #".padding(.leading, Self.labelColumn + Self.spacing)"#, Self.styles, #".series-timeline-labels { grid-column: 2;"#),
            (Self.rows, #"return VStack(alignment: .leading, spacing: Self.lineGap) {"#,
             Self.figure, #"const top = inset + index * (markerLane + rowStripHeight + lineGap + labelLine + rowSpacing); const stripTop = top + markerLane;"#),
            (Self.rows, #"return VStack(alignment: .leading, spacing: Self.lineGap) {"#,
             Self.figure, #"return { stripTop, baseline: stripTop + rowStripHeight + lineGap + 10 };"#),
            // A decade's labels on one line, its busiest days' marks at the middle of their columns, and what it says
            // to a screen reader, its way to the busiest day among it.
            (Self.rows, #"Text(verbatim: labels.joined(separator: "  ·  "))"#,
             Self.timeline, #"</button> {/* Under its own strip, as its caption: over it, the line read as the strip above's. */} <p className="series-timeline-labels" aria-hidden="true"> {row.labels.join('  ·  ')} </p>"#),
            (Self.rows, #"Text(verbatim: labels.joined(separator: "  ·  "))"#, Self.figure, #"context.fillText(row.labels.join('  ·  '), left, baseline, width);"#),
            (Self.rows, #"let offset = CGFloat(day - row.firstDay) + 0.5"#, Self.rules, #"return (day - row.firstDay + 0.5) / stripWidth;"#),
            (Self.rows, #"([SeriesMapsExport.decadeName(row.decade) + ": " + CountCopy.documents(row.documents)] + Self.labels(row, isScoped: strips.isScoped)).joined(separator: ". ")"#,
             Self.server, #"accessibilityLabel: ([SeriesMapsExport.decadeName(row.decade) + ": " + CountCopy.documents(row.documents, locale: SearchItem.locale)] + labels).joined(separator: ". "),"#),
            (Self.rows, #"if let onSelectDay, let day = row.busiestDays.first {"#, Self.timeline, #"const day = row.busiestDays[0];"#),
            // Under a scope a strip still draws the series' documents, in gray, so a decade with none of the scope's says
            // that, and not that it has none.
            (Self.raster, #"return Strips(images: images, isScoped: scoped != nil)"#,
             Self.server, #"rows: chronology.rows.map { Self.row($0, isScoped: mask.mask != nil) },"#),
            (Self.rows, #"let labels = Self.labels(row, isScoped: strips.isScoped)"#, Self.server, #"let labels = labels(row, isScoped: isScoped)"#),
            (Self.rows, #"""
             if labels.isEmpty, isScoped {
                 labels.append(String(localized: "seriesMaps.chronology.emptyDecade.scoped",
                                      defaultValue: "No document in scope placed in this decade"))
             } else if labels.isEmpty {
             """#,
             Self.server, #"""
             if labels.isEmpty, isScoped {
                 labels.append(appWords("seriesMaps.chronology.emptyDecade.scoped", "No document in scope placed in this decade"))
             } else if labels.isEmpty {
             """#),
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
            (Self.model, #"} else { clearDay() }"#,
             Self.timeline, #"if (found.iso !== undefined) client.setQueryData(seriesDayQuery(scope, found.iso).queryKey, found); onSelect(found.iso);"#),
            // A step to the day before or after with documents, in or out of the scope; none, and the card stays. The
            // server takes a browser's quick presses together, each the app's one step.
            (Self.model, #"let next = SeriesSelection.step(from: day, forward: forward, in: chronology) else { return }"#,
             Self.server, #"guard let next = SeriesSelection.step(from: at, forward: step == "next", in: whole) else { break }"#),
            // Each new day's decade into view, the rows moved as little as shows it whole, and not at all where it is in
            // view, with no movement drawn where the reader's system asks for less, nor as the strips are first drawn with a
            // day chosen before, a link's or the reader's own, whose decade they open on (S42b).
            (Self.rows, #"return chronology.rows.first { holds($0, day: day) }?.decade"#,
             Self.timeline, #"const at = answer?.rows.findIndex((row) => inDecade(day, row)) ?? -1;"#),
            (Self.rows, #"day >= row.firstDay && Int(day - row.firstDay) < row.dayCount"#,
             Self.rules, #"return day >= row.firstDay && day - row.firstDay < row.dayCount;"#),
            (Self.rows, #".onChange(of: model.selectedDay, initial: true) { previous, day in"#,
             Self.timeline, #"if (selectedDay !== undefined) showDecade(selectedDay, !opened.current); opened.current = true; }, [drawn, selectedDay]);"#),
            (Self.rows, #"withAnimation(animation) { scroller.scrollTo(decade, anchor: nil) }"#,
             Self.timeline, #"const top = scrollToShow(row.getBoundingClientRect(), frame.getBoundingClientRect());"#),
            (Self.rows, #"let animation: Animation? = previous == day || reduceMotion ? nil : .default"#,
             Self.timeline, #"if (top !== 0) frame.scrollBy({ top, behavior: atOnce || reducedMotion ? 'instant' : 'smooth' });"#),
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

    @Test func theGraphsLinksAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // Every link in one call under the points, two vertices a link, each end its document's place; a link's
            // kind by its place, the footnotes first, in the website's two colours.
            (Self.renderer, #"if let pointBuffer, pointCount > 0, let linkBuffer, let linkPipeline, linkCount > 0 {"#,
             Self.webRenderer, #"this.drawLinks(scaleX, scaleY, camera, pixelsPerUnit(width, height, camera.halfExtent)); // Points are drawn once each has its slot: never with a lens of another count."#),
            (Self.renderer, #"encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: linkCount * 2)"#,
             Self.webRenderer, #"gl.drawArrays(gl.LINES, 0, this.linkCount * 2);"#),
            (Self.renderer, #"MapPoint citing = points[links[link * 2u]]; MapPoint cited = points[links[link * 2u + 1u]];"#,
             Self.graphRules, #"const citing = ends[2 * link] ?? rows; const cited = ends[2 * link + 1] ?? rows;"#),
            (Self.renderer, #"bool footnote = link < linkUniforms.footnoteCount;"#, Self.webRenderer, #"bool footnote = gl_VertexID / 2 < footnoteCount;"#),
            (Self.renderer, #"float3 rgb = footnote ? float3(0.55, 0.62, 0.78) : float3(1.00, 0.74, 0.30);"#,
             Self.webRenderer, #"vec3 rgb = footnote ? ${vec3(footnoteColour)} : ${vec3(textColour)};"#),
            (Self.graph, #"static let footnoteColour = Color(red: 0.55, green: 0.62, blue: 0.78)"#,
             Self.graphRules, #"export const footnoteColour: readonly [number, number, number] = [0.55, 0.62, 0.78];"#),
            (Self.graph, #"static let textColour = Color(red: 1.00, green: 0.74, blue: 0.30)"#,
             Self.graphRules, #"export const textColour: readonly [number, number, number] = [1.0, 0.74, 0.3];"#),
            // Each line its kind's weight, a footnote's rising with the square root of the view's magnification, no
            // brighter than the text's: on screen at the drawing buffer's density, and in a figure at its raster's, where
            // the app's pass at twice the raster doubles the weights its halving dims (`linkScale`).
            (Self.renderer, #"float weight = footnote ? linkUniforms.footnoteWeight : linkUniforms.textWeight;"#,
             Self.webRenderer, #"float weight = footnote ? footnoteWeight : textWeight;"#),
            (Self.renderer, #"static let footnoteLinkBaseWeight: Float = 0.35"#, Self.graphRules, #"export const footnoteLinkBaseWeight = 0.35;"#),
            (Self.renderer, #"static let footnoteLinkReferenceDensity: Float = 1_000 / 60_000"#,
             Self.graphRules, #"export const footnoteLinkReferenceDensity = 1_000 / 60_000;"#),
            (Self.renderer, #"static let textLinkWeight: Float = 0.55"#, Self.graphRules, #"export const textLinkWeight = 0.55;"#),
            (Self.renderer, #"guard pixelsPerUnit.isFinite, pixelsPerUnit > 0 else { return footnoteLinkBaseWeight }"#,
             Self.graphRules, #"if (!Number.isFinite(pixelsPerUnit) || pixelsPerUnit <= 0) return footnoteLinkBaseWeight;"#),
            (Self.renderer, #"let magnification = max(1, pixelsPerUnit / footnoteLinkReferenceDensity)"#,
             Self.graphRules, #"const magnification = Math.max(1, pixelsPerUnit / footnoteLinkReferenceDensity);"#),
            (Self.renderer, #"return min(textLinkWeight, footnoteLinkBaseWeight * magnification.squareRoot())"#,
             Self.graphRules, #"return Math.min(textLinkWeight, footnoteLinkBaseWeight * Math.sqrt(magnification));"#),
            (Self.renderer, #"Float(min(plate.width, plate.height)) / (2 * max(camera.halfExtent, .leastNormalMagnitude))"#,
             Self.graphRules, #"return Math.min(width, height) / (2 * Math.max(halfExtent, leastNormalMagnitude));"#),
            (Self.renderer, #"footnoteWeight: Self.footnoteLinkWeight(pixelsPerUnit: pixelsPerUnit) * linkScale"#,
             Self.webRenderer, #"gl.uniform1f(layer.uniforms.footnoteWeight, footnoteLinkWeight(pixelsPerUnit));"#),
            (Self.renderer, #"textWeight: Self.textLinkWeight * linkScale * uniforms.alpha)"#,
             Self.webRenderer, #"gl.uniform1f(layer.uniforms.textWeight, textLinkWeight);"#),
            // Under a scope, each link's state the kit's, which the server sends: leaving the scope or entering it,
            // dimmer, never faded away; outside it, the grey of a point outside it.
            (Self.renderer, #"if (linkUniforms.scopeActive > 0.5) {"#, Self.webRenderer, #"if (scopeActive > 0.5) {"#),
            (Self.renderer, #"if (citingIn != citedIn) {"#, Self.webRenderer, #"if (state == 1u || state == 2u) {"#),
            (Self.kit, #"case leaving = 1"#, Self.webRenderer, #"if (state == 1u || state == 2u) {"#),
            (Self.kit, #"case entering = 2"#, Self.webRenderer, #"if (state == 1u || state == 2u) {"#),
            (Self.renderer, #"weight *= 0.4;"#, Self.webRenderer, #"weight *= 0.4;"#),
            (Self.renderer, #"} else if (!citingIn) {"#, Self.webRenderer, #"} else if (state == 3u) {"#),
            (Self.kit, #"case outOfScope = 3"#, Self.webRenderer, #"} else if (state == 3u) {"#),
            (Self.renderer, #"float grey = dot(rgb, float3(0.2126, 0.7152, 0.0722)) * 0.55; rgb = float3(grey); weight *= 0.3;"#,
             Self.webRenderer, #"float grey = dot(rgb, vec3(0.2126, 0.7152, 0.0722)) * 0.55; rgb = vec3(grey); weight *= 0.3;"#),
            (Self.model, #"linkMask = SeriesGraph.linkMask(links: maps.links, scope: scopeFlags)"#,
             Self.server, #"let linkMask = SeriesGraph.linkMask(links: links, scope: flags)"#),
            // Each line its colour times its weight, screened over the ground (L97).
            (Self.renderer, #"out.colour = half4(half3(rgb * weight), 1.0h);"#, Self.webRenderer, #"colour = rgb * weight;"#),
            (Self.renderer, #"""
             descriptor.colorAttachments[0].sourceRGBBlendFactor = .oneMinusDestinationColor
             descriptor.colorAttachments[0].destinationRGBBlendFactor = .one
             descriptor.colorAttachments[0].sourceAlphaBlendFactor = .zero
             descriptor.colorAttachments[0].destinationAlphaBlendFactor = .one
             """#,
             Self.webRenderer, #"gl.blendFuncSeparate(gl.ONE_MINUS_DST_COLOR, gl.ONE, gl.ZERO, gl.ONE);"#),
            // A small scope's markers over the graph's own flags, as the map's; none for flags of another length.
            (Self.model, #"let flags = scopeFlags?.count == graphPositions.count ? scopeFlags ?? [] : []"#,
             Self.server, #"let drawn = flags?.count == graph.positions.count ? flags ?? [] : []"#),
            (Self.model, #"graphRenderer.setMarkers(rows: SemanticMapMarkers.rows(scopeFlags: flags))"#,
             Self.server, #"markers: SemanticMapMarkers.rows(scopeFlags: drawn).map(Int.init), scope: scope)"#),
        ])
    }

    @Test func theGraphsKeyAndLabelsAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // The key in the top leading corner: its measures, drawn and boxed alike, its box the labels keep clear of.
            (Self.graph, #"static let margin: CGFloat = 12"#, Self.graphRules, #"export const keyMargin = 12;"#),
            (Self.graph, #"static let margin: CGFloat = 12"#, Self.server, #"static let margin: CGFloat = 12"#),
            (Self.graph, #"private static let inset: CGFloat = 8"#, Self.graphRules, #"export const keyInset = 8;"#),
            (Self.graph, #"private static let inset: CGFloat = 8"#, Self.server, #"static let inset: CGFloat = 8"#),
            (Self.graph, #"private static let lineSpacing: CGFloat = 4"#, Self.graphRules, #"export const keyLineSpacing = 4;"#),
            (Self.graph, #"private static let lineSpacing: CGFloat = 4"#, Self.server, #"static let lineSpacing: CGFloat = 4"#),
            (Self.graph, #"private static let swatchWidth: CGFloat = 18"#, Self.graphRules, #"export const swatchWidth = 18;"#),
            (Self.graph, #"private static let swatchWidth: CGFloat = 18"#, Self.server, #"static let swatchWidth: CGFloat = 18"#),
            (Self.graph, #"private static let swatchSpacing: CGFloat = 6"#, Self.graphRules, #"export const swatchSpacing = 6;"#),
            (Self.graph, #"private static let swatchSpacing: CGFloat = 6"#, Self.server, #"static let swatchSpacing: CGFloat = 6"#),
            (Self.graph, #"let lines = [footnoteText, textText].map { SeriesGraphLabels.textSize($0, weight: .regular) }"#,
             Self.server, #"let keyLines = [SeriesGraphLabels.textSize(width: measured.key[0], height: measured.key[1]),"#),
            (Self.graph, #"let words = (lines.map(\.width).max() ?? 0) + SeriesGraphLabels.widthSlack"#,
             Self.server, #"let words = (lines.map(\.width).max() ?? 0) + SeriesGraphLabels.widthSlack"#),
            (Self.graph, #"""
             return CGRect(x: margin, y: margin, width: inset + swatchWidth + swatchSpacing + words + inset,
                           height: inset + lines.map(\.height).reduce(0, +) + lineSpacing + inset)
             """#,
             Self.server, #"""
             return CGRect(x: margin, y: margin, width: inset + swatchWidth + swatchSpacing + words + inset,
                           height: inset + lines.map(\.height).reduce(0, +) + lineSpacing + inset)
             """#),
            (Self.graph, #"""
             VStack(alignment: .leading, spacing: Self.lineSpacing) {
                 entry(colour: Self.footnoteColour, text: Self.footnoteText)
                 entry(colour: Self.textColour, text: Self.textText)
             }
             .padding(Self.inset)
             .background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
             """#,
             Self.styles, #"""
             .series-graph-key {
               position: absolute;
               top: 12px;
               left: 12px;
               display: flex;
               flex-direction: column;
               gap: 4px;
               padding: 8px;
               border-radius: 8px;
               background: rgba(0, 0, 0, 0.45);
               color: rgb(217, 217, 217);
             """#),
            (Self.graph, #".background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))"#,
             Self.graphFigure, #"context.fillStyle = 'rgba(0, 0, 0, 0.45)';"#),
            (Self.graph, #"HStack(spacing: Self.swatchSpacing) { Rectangle().fill(colour).frame(width: Self.swatchWidth, height: 2)"#,
             Self.styles, #".series-graph-key-entry { display: flex; align-items: center; gap: 6px; }"#),
            (Self.graph, #"Rectangle().fill(colour).frame(width: Self.swatchWidth, height: 2)"#,
             Self.styles, #".series-graph-swatch { flex: none; display: inline-block; width: 18px; height: 2px; }"#),
            (Self.graph, #".foregroundStyle(Color(white: 0.85))"#, Self.graphFigure, #"context.fillStyle = 'rgb(217, 217, 217)';"#),
            // A label's widest: 260 points, or two fifths of a narrow frame (L100); its lines as the browser measured them,
            // the name whole in the caption's medium weight and the detail in its regular, rounded up as the platform's
            // measure is, with the slack beside, the detail never cut.
            (Self.graph, #"nonisolated static let maximumWidth: CGFloat = 260"#, Self.server, #"static let maximumWidth: CGFloat = 260"#),
            (Self.graph, #"nonisolated static let maximumShareOfWidth: CGFloat = 0.4"#, Self.server, #"static let maximumShareOfWidth: CGFloat = 0.4"#),
            (Self.graph, #"min(maximumWidth, (size.width * maximumShareOfWidth).rounded(.down))"#,
             Self.server, #"min(maximumWidth, (size.width * maximumShareOfWidth).rounded(.down))"#),
            (Self.graph, #"nonisolated static let widthSlack: CGFloat = 8"#, Self.server, #"static let widthSlack: CGFloat = 8"#),
            (Self.graph, #"let name = entry.topic.isEmpty ? entry.tag : entry.topic + " · " + entry.tag"#,
             Self.graphView, #"<span data-line="name" className="series-graph-name-measure"> {nameLabel(each.topic, each.tag)}"#),
            (Self.graph, #"let nameLine = textSize(name, weight: .medium)"#, Self.styles, #".series-graph-name-measure { font-weight: 500; }"#),
            (Self.graph, #"return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))"#,
             Self.server, #"return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))"#),
            (Self.graph, #"let widest = max(widest, detailLine.width + widthSlack)"#, Self.server, #"let widest = max(widest, detailLine.width + widthSlack)"#),
            (Self.graph, #"""
             return CGSize(width: min(widest, max(nameLine.width, detailLine.width) + widthSlack),
                           height: nameLine.height + detailLine.height)
             """#,
             Self.server, #"""
             return CGSize(width: min(widest, max(nameLine.width, detailLine.width) + widthSlack),
                           height: nameLine.height + detailLine.height)
             """#),
            // The ten most cited, the kit's number, each projected through the camera and placed by the kit, none on the
            // key; a figure names the ranks its labels name.
            (Self.model, #"static let labelledDocumentLimit = SeriesGraph.labelledDocumentLimit"#,
             Self.server, #"static let labelledDocumentLimit = SeriesGraph.labelledDocumentLimit"#),
            (Self.kit, #"public static let labelledDocumentLimit = 10"#,
             Self.server, #"static let labelledDocumentLimit = SeriesGraph.labelledDocumentLimit"#),
            (Self.model, #"mostCited = SeriesGraph.mostCited(citedBy: citedBy, scope: scopeFlags, limit: Self.labelledDocumentLimit)"#,
             Self.server, #"let mostCited = SeriesGraph.mostCited(citedBy: graph.citedBy, scope: flags, limit: Self.labelledDocumentLimit)"#),
            (Self.model, #"citedBy = SeriesGraph.citedBy(links: maps.links)"#, Self.server, #"citedBy: SeriesGraph.citedBy(links: links),"#),
            (Self.model, #"groups = SeriesGraph.groups(links: maps.links)"#, Self.server, #"groups: SeriesGraph.groups(links: links),"#),
            (Self.graph, #"guard let document = index.document(at: row), row < model.citedBy.count else { return nil }"#,
             Self.server, #"guard let document = plane.index.document(at: row), row < graph.citedBy.count else { return nil }"#),
            (Self.graph, #"row: row, rank: offset + 1,"#, Self.server, #"row: row, rank: offset + 1, volumeId: document.volumeID, documentId: document.documentID,"#),
            (Self.graph, #"name: SeriesMapsExport.documentName(volumeTitle: topic.isEmpty ? tag : topic + " · " + tag,"#,
             Self.server, #"name: SeriesMapsExport.documentName(volumeTitle: topic.isEmpty ? tag : topic + " · " + tag,"#),
            (Self.graph, #"CountCopy.documents(Int(model.citedBy[row]))))"#,
             Self.server, #"CountCopy.documents(Int(graph.citedBy[row]), locale: SearchItem.locale)"#),
            (Self.graph, #"tag: document.tag, detail: document.documentID + " · " + document.citedBy)"#,
             Self.server, #"citedBy: citedBy, detail: document.documentID + " · " + citedBy,"#),
            (Self.graph, #"guard size.width > 0, size.height > 0 else { return [] }"#,
             Self.server, #"guard size.width > 0, size.height > 0, measured.rows == named.map(\.row) else {"#),
            (Self.graph, #"let named = named(model: model, volumeLabel: volumeLabel).filter { $0.row < model.graphPositions.count }"#,
             Self.server, #"let shown = named.filter { $0.row < graph.positions.count }"#),
            (Self.graph, #"let widest = maximumLabelWidth ?? maximumWidth(for: size)"#, Self.server, #"let widest = SeriesGraphLabels.maximumWidth(for: size)"#),
            (Self.graph, #"let anchor = SemanticMapLabelLayout.project(SIMD2<Float>(Float(grid.x), Float(grid.y)),"#,
             Self.server, #"let anchor = SemanticMapLabelLayout.project(SIMD2<Float>(Float(grid.x), Float(grid.y)),"#),
            // Where a small scope's documents are marked, no label lies on a marker or its ring as the frame draws them:
            // twelve points in a view, and on a figure's plate the share of its height that they are of the view's, which
            // the browser sends with the figure.
            (Self.graph, #"""
             return SeriesGraph.LabelLayout.place(candidates, in: size, avoiding: [SeriesGraphKey.box],
                                                  markerDiameter: markerDiameter).map { placement in
             """#,
             Self.server, #"let placements = SeriesGraph.LabelLayout.place(candidates, in: size, avoiding: [key], markerDiameter: markerDiameter)"#),
            (Self.graph, #"""
             let markerDiameter = model.markedDocumentCount > 0
                 ? model.graphRenderer?.markerDiameter(inFrameOfHeight: size.height) ?? 0
             """#,
             Self.server, #"guard marked > 0 else { return 0 }"#),
            (Self.renderer, #"CGFloat(markerDiameter) * height / max(1, viewportPoints.height)"#,
             Self.server, #"return CGFloat(Double(SemanticMapMarkers.diameter) * height / max(1, viewHeight))"#),
            (Self.renderer, #"CGFloat(markerDiameter) * height / max(1, viewportPoints.height)"#,
             Self.graphApi, #"params.set('viewHeight', String(view.height));"#),
            (Self.renderer, #"CGFloat(markerDiameter) * height / max(1, viewportPoints.height)"#,
             Self.screen, #"halfExtent: camera.halfExtent, height: view.cssHeight }, measured,"#),
            (Self.graph, #"labels.flatMap { $0.entries.map(\.rank) }.sorted()"#, Self.kit, #"placements.flatMap(\.ranks).sorted()"#),
            (Self.window, #"labelledRanks: SeriesGraphLabels.ranks(labels), frame: frame)"#,
             Self.server, #"labelledRanks: SeriesGraph.LabelLayout.ranks(placed.placements), frame: frame)"#),
            // A label drawn: against the side its lines meet, or centred above its document; each document's name, its
            // topic cut at its end and its tag never, over its id and count, in white over two shadows.
            (Self.graph, #"guard let leaderEnd else { return .center }"#, Self.graphRules, #"if (!label.leaderEnd) return 'center';"#),
            (Self.graph, #"return leaderEnd.x <= frame.minX + 0.5 ? .leading : .trailing"#,
             Self.graphRules, #"return label.leaderEnd[0] <= label.frame.x + 0.5 ? 'leading' : 'trailing';"#),
            (Self.graph, #"VStack(alignment: label.alignment, spacing: SeriesGraph.LabelLayout.entrySpacing) {"#,
             Self.graphRules, #"export const entrySpacing = 2;"#),
            (Self.kit, #"public static let entrySpacing: CGFloat = 2"#, Self.graphRules, #"export const entrySpacing = 2;"#),
            (Self.kit, #"public static let entrySpacing: CGFloat = 2"#,
             Self.styles, #".series-graph-label { position: absolute; display: flex; flex-direction: column; gap: 2px; color: #fff;"#),
            (Self.graph, #".shadow(color: .black.opacity(0.9), radius: 2) .shadow(color: .black.opacity(0.6), radius: 5)"#,
             Self.styles, #"text-shadow: 0 0 2px rgba(0, 0, 0, 0.9), 0 0 5px rgba(0, 0, 0, 0.6);"#),
            (Self.graph, #".shadow(color: .black.opacity(0.9), radius: 2) .shadow(color: .black.opacity(0.6), radius: 5)"#,
             Self.graphFigure, #"[5, 'rgba(0, 0, 0, 0.6)'], [2, 'rgba(0, 0, 0, 0.9)'],"#),
            (Self.graph, #"SeriesDocumentNameLine(topic: entry.topic, tail: entry.tag) .font(.caption2.weight(.medium))"#,
             Self.graphView, #"<span className="series-graph-tail">{nameTail(document.topic, document.tag)}</span>"#),
            (Self.graph, #".font(.caption2.weight(.medium))"#,
             Self.styles, #".series-graph-name { display: flex; max-width: 100%; min-width: 0; font-weight: 500; white-space: nowrap; }"#),
            (Self.graph, #"Text(verbatim: topic) .lineLimit(1) .truncationMode(.tail)"#,
             Self.styles, #".series-graph-topic { min-width: 0; overflow: hidden; text-overflow: ellipsis; }"#),
            (Self.graph, #"Text(verbatim: topic.isEmpty ? tail : " · " + tail) .lineLimit(1) .fixedSize() .layoutPriority(1)"#,
             Self.styles, #".series-graph-tail { flex: none; }"#),
            (Self.graph, #"Text(verbatim: topic.isEmpty ? tail : " · " + tail)"#, Self.graphRules, #"return topic === '' ? tail : ' · ' + tail;"#),
            (Self.graph, #".accessibilityLabel(topic.isEmpty ? tail : topic + " · " + tail)"#,
             Self.graphRules, #"return topic === '' ? tail : topic + ' · ' + tail;"#),
            // The lines from a label's documents to it where it is set beside them, and a ring on each.
            (Self.graph, #"guard let end = label.leaderEnd else { continue }"#, Self.graphView, #"label.leaderEnd ? label.anchors.map((anchor, at) => ("#),
            (Self.graph, #".stroke(Color.white.opacity(0.8), lineWidth: 1) .shadow(color: .black.opacity(0.9), radius: 1.5)"#,
             Self.styles, #".series-graph-leaders line { stroke: rgba(255, 255, 255, 0.8); stroke-width: 1; }"#),
            (Self.graph, #".stroke(Color.white.opacity(0.8), lineWidth: 1) .shadow(color: .black.opacity(0.9), radius: 1.5)"#,
             Self.graphFigure, #"context.lineWidth = 1; context.strokeStyle = 'rgba(255, 255, 255, 0.8)'; context.shadowColor = 'rgba(0, 0, 0, 0.9)';"#),
            (Self.graph, #".strokeBorder(Color.white.opacity(0.9), lineWidth: 1.2)"#,
             Self.styles, #".series-graph-leaders circle { fill: none; stroke: rgba(255, 255, 255, 0.9); stroke-width: 1.2; }"#),
            (Self.graph, #".strokeBorder(Color.white.opacity(0.9), lineWidth: 1.2)"#,
             Self.graphFigure, #"context.lineWidth = 1.2; context.strokeStyle = 'rgba(255, 255, 255, 0.9)'; context.shadowColor = 'rgba(0, 0, 0, 0.8)';"#),
            (Self.graph, #"static let ringDiameter: CGFloat = 7"#, Self.graphRules, #"export const ringDiameter = 7;"#),
            (Self.graph, #".frame(width: Self.ringDiameter, height: Self.ringDiameter)"#, Self.graphView, #"r={ringDiameter / 2 - 0.6}"#),
            // The selected document's ring, the map's.
            (Self.graph, #"Circle() .strokeBorder(.white, lineWidth: 2) .frame(width: 18, height: 18) .shadow(color: .black.opacity(0.8), radius: 3)"#,
             Self.styles, #".semantic-map-marker, .semantic-map-ring { position: absolute; width: 18px; height: 18px; transform: translate(-50%, -50%); border: 2px solid #fff; border-radius: 50%; box-shadow: 0 0 3px rgba(0, 0, 0, 0.8);"#),
            // The figure: the plate, the labels over it at its geometry, and the key in its corner.
            (Self.graph, #"SeriesGraphLabelLayer(labels: labels) .frame(width: size.width, height: size.height) SeriesGraphKey() .padding(SeriesGraphKey.margin)"#,
             Self.graphFigure, #"context.roundRect(keyMargin, keyMargin, boxWidth, boxHeight, 8);"#),
            // To a screen reader: the line under the graph, and each document it names with its count.
            (Self.graph, #"Text(verbatim: named.name + ". " + named.citedBy)"#, Self.graphView, #"{each.name}. {each.citedBy}"#),
            (Self.graph, #"""
             Text(verbatim: SeriesMapsExport.graphSummary(
                 links: maps.links, linkedDocuments: model.groups?.linkedDocuments ?? 0, mask: model.linkMask))
             """#,
             Self.server, #"""
             summary: SeriesMapsExport.graphSummary(links: links, linkedDocuments: graph.groups.linkedDocuments,
                                                    mask: scoped.mask, locale: SearchItem.locale),
             """#),
        ])
    }

    /// A link's document on all three maps (S42b; the app's L147, FRUS-Explorer#2272): its day on the Timeline where the series
    /// dates it to a single one, and none otherwise; on the graph the document chosen, the camera brought to it, and a frame
    /// owed to a set let go; once a request, whichever map is shown; and Show's three maps, by the app's values.
    @Test func aLinksDocumentIsHeldOnEveryMapAsTheApps() throws {
        let reading = "Sources/FRUSLightAPI/SemanticMapReading.swift"
        let maps = "web:analytics/semanticMapRules.ts"
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.model, #"guard request != lastHeldRequest, let parts = SemanticMapReveal.documentKey(key) else { return }"#,
             Self.screen, #"if (asked && link.key !== requestKey) { setLink({ key: requestKey });"#),
            (Self.model, #"lastHeldRequest = request"#, Self.screen, #"setLink({ ...link, answer: data, failure: undefined });"#),
            (Self.model, #"guard let row = index.row(documentID: held.documentID, volumeID: held.volumeID) else { return }"#,
             Self.screen, #"if (!reveal.point || !reveal.camera) { setUnshown({ why: 'noPoint', detail: reveal.detail ?? '' }); return; }"#),
            (Self.model, #"if let days = maps.dates.range(at: row), days.isSingleDay { selectDay(days.first) } else { clearDay() }"#,
             reading, #"let days = maps.dates.range(at: revealed.selection.row), days.isSingleDay { reveal.day = SeriesMapArtifacts.isoDay(days.first) }"#),
            (Self.model, #"if let days = maps.dates.range(at: row), days.isSingleDay { selectDay(days.first) } else { clearDay() }"#,
             Self.screen, #"setDay(reveal.day);"#),
            (Self.model, #"selectGraphRow(row) dropScopeFrame()"#, Self.screen, #"setGraphCard(card); setGraphOwed(undefined);"#),
            (Self.model, #"""
             moveCamera(to: SemanticMapCamera(centre: SIMD2<Float>(Float(place.x), Float(place.y)),
                                              halfExtent: SemanticMapReveal.documentHalfExtent))
             """#,
             Self.screen, #"camera: cameraFrom({ x: card.x, y: card.y, halfExtent: graphHeld.halfExtent }, graphExtent),"#),
            (Self.model, #"halfExtent: SemanticMapReveal.documentHalfExtent))"#,
             Self.screen, #"setGraphHeld({ row: reveal.point.row, halfExtent: reveal.camera.halfExtent });"#),
            (Self.model, #"enum Kind: String, CaseIterable, Identifiable {"#,
             maps, #"export const seriesMaps = [undefined, ...seriesMapKinds] as const;"#),
            (Self.model, #"case chronology"#, maps, #"export const seriesMapKinds = ['chronology', 'crossReferences'] as const;"#),
            (Self.model, #"case crossReferences"#, maps, #"export const seriesMapKinds = ['chronology', 'crossReferences'] as const;"#),
        ])
    }

    @Test func aDocumentsCardAndTheGraphsExportsAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // A click: the nearest document within the map's reach, among the scope's under a scope; none clears the
            // card. A row of a card's lists, in or out of the scope, and its first hop.
            (Self.model, #"""
             guard let hit = SemanticMapPicking.hit(at: point, positions: graphPositions, camera: graphCamera,
                                                    size: size, scopeMask: scopeFlags) else {
                 clearGraphSelection()
                 return
             }
             """#,
             Self.server, #"SemanticMapPicking.hit(nearGrid: target, tolerance: tolerance, positions: graph.positions, scopeMask: flags)"#),
            // No document within reach clears the card: the server answers none, and the page draws none.
            (Self.model, #"clearGraphSelection() return"#, Self.server, #"guard let hit else { return SeriesGraphPickAnswer(card: nil) }"#),
            (Self.model, #"clearGraphSelection() return"#,
             Self.graphApi, #"return (await getJSON<{ card?: SeriesGraphCard | null }>('/api/v1/semantic/series/graph/pick', params, signal)).card ?? undefined;"#),
            (Self.model, #"clearGraphSelection() return"#, Self.graphView, #"setFailure(undefined); onCard(found); } catch (error) {"#),
            (Self.model, #"guard let maps, row >= 0, row < graphPositions.count else { return }"#,
             Self.server, #"guard row < graph.positions.count, let key = plane.index.document(at: row) else {"#),
            (Self.model, #"firstHop = SeriesSelection.firstHop(of: row, links: maps.links)"#,
             Self.server, #"let hop = SeriesSelection.firstHop(of: row, links: graph.loaded.maps.links)"#),
            // The card: its headline, Dismiss, its volume and id, Open Document where its volume is served, its own
            // graph, the note where it is not, and the two directions of its first hop.
            (Self.cards, #"Button { model.clearGraphSelection() } label: {"#, Self.graphView, #"aria-label={cardWords.dismiss} onClick={onDismiss}>"#),
            (Self.cards, #"Text(verbatim: "\(document.volumeID) · \(document.documentID)")"#, Self.graphView, #"{card.volumeId} · {card.documentId}"#),
            (Self.cards, #"if document.isOnDevice { Button(String(localized: "semanticMap.selection.open", defaultValue: "Open Document")) {"#,
             Self.graphView, #"{card.served && ( <Link to="/doc/$volumeId/$documentId""#),
            (Self.cards, #"Button(String(localized: "seriesMaps.card.graph.open", defaultValue: "Cross-Reference Graph")) { actions.openGraph(document) }"#,
             Self.graphView, #"<Link to="/graph/$volumeId/$documentId" params={{ volumeId: card.volumeId, documentId: card.documentId }} className="button"> {cardWords.graph}"#),
            (Self.cards, #"if !document.isOnDevice {"#, Self.graphView, #"{!card.served && <p className="semantic-card-absent">{cardWords.notServed}</p>}"#),
            (Self.cards, #"""
             hopSection(title: String(format: String(localized: "seriesMaps.card.graph.cites %@",
                                                     defaultValue: "Cites %@"),
                                      CountCopy.documents(hop.cites.count)),
                        neighbours: hop.cites)
             """#,
             Self.server, #"""
             citesLine: String(format: appWords("seriesMaps.card.graph.cites %@", "Cites %@"),
                               CountCopy.documents(hop.cites.count, locale: SearchItem.locale)),
             cites: hop.cites.compactMap(neighbour),
             """#),
            (Self.cards, #"""
             hopSection(title: String(format: String(localized: "seriesMaps.card.graph.citedBy %@",
                                                     defaultValue: "Cited by %@"),
                                      CountCopy.documents(hop.citedBy.count)),
                        neighbours: hop.citedBy)
             """#,
             Self.server, #"""
             citedByLine: String(format: appWords("seriesMaps.card.graph.citedBy %@", "Cited by %@"),
                                 CountCopy.documents(hop.citedBy.count, locale: SearchItem.locale)),
             citedBy: hop.citedBy.compactMap(neighbour))
             """#),
            (Self.cards, #"neighbours: hop.cites)"#,
             Self.graphView, #"<Hop title={card.citesLine} neighbours={card.cites} onSelect={onSelect} /> <Hop title={card.citedByLine} neighbours={card.citedBy} onSelect={onSelect} />"#),
            // Each of its documents a click away from its own card, marked with its link's colour, named by its
            // volume's topic, cut, and its tag and id, never, and told to a screen reader with its link's kind.
            (Self.cards, #"model.selectGraphRow(neighbour.row)"#, Self.graphView, #"onClick={() => onSelect(neighbour.row)}"#),
            (Self.cards, #".fill(neighbour.kind == .footnote ? SeriesGraphKey.footnoteColour : SeriesGraphKey.textColour) .frame(width: 10, height: 2)"#,
             Self.graphView, #"style={{ background: cssColour(neighbour.kind === 'footnote' ? footnoteColour : textColour) }}"#),
            (Self.cards, #".frame(width: 10, height: 2)"#, Self.styles, #".series-graph-neighbour .series-graph-swatch { width: 10px; }"#),
            (Self.cards, #"SeriesDocumentNameLine(topic: document.topic, tail: document.labelTail)"#,
             Self.graphView, #"const tail = labelTail(neighbour.tag, neighbour.documentId);"#),
            (Self.cards, #"var labelTail: String { tag + " · " + documentID }"#, Self.graphRules, #"return tag + ' · ' + documentId;"#),
            (Self.cards, #".accessibilityValue(neighbour.kind == .footnote ? SeriesGraphKey.footnoteText : SeriesGraphKey.textText)"#,
             Self.graphView, #"const kind = neighbour.kind === 'footnote' ? series.graph.key.footnote : series.graph.key.text;"#),
            (Self.cards, #".fill(neighbour.kind == .footnote ? SeriesGraphKey.footnoteColour : SeriesGraphKey.textColour)"#,
             Self.server, #"return SeriesGraphCard.Neighbour(row: found.row, kind: found.kind == .footnote ? "footnote" : "text","#),
            // No wider than 340 points, its lists no taller than 240.
            (Self.cards, #".frame(maxWidth: 340)"#, Self.styles, #".series-graph-card { max-width: 340px; }"#),
            (Self.cards, #"static let firstHop: CGFloat = 240"#, Self.styles, #".series-graph-hops { max-height: 240px; overflow-y: auto; }"#),
            // A set's frame on the graph, in its own layout, owed until the graph is given the set's scope, and let go
            // by a move of the graph or another scope; a set the graph places none of leaves the frame owed.
            (Self.window, #"model.requestScopeFrame() seriesModel.requestScopeFrame()"#,
             Self.screen, #"setGraphOwed(chosen.startsWith(setValue) ? chosen : undefined);"#),
            (Self.model, #"""
             let framed = SemanticMapFraming.camera(positions: graphPositions, scopeFlags: scopeFlags,
                                                    wholeExtent: Float(maps.layout.gridExtent)) else { return }
             owesScopeFrame = false
             """#,
             Self.screen, #"if (graphOwed !== key || !answer.camera) return; setGraphOwed(undefined);"#),
            (Self.model, #"let framed = SemanticMapFraming.camera(positions: graphPositions, scopeFlags: scopeFlags,"#,
             Self.server, #"SemanticMapFraming.camera(positions: graph.positions, scopeFlags: flags, wholeExtent: whole)"#),
            (Self.model, #"wholeExtent: Float(maps.layout.gridExtent)) else { return }"#,
             Self.server, #"let whole = Float(graph.loaded.maps.layout.gridExtent)"#),
            (Self.model, #"transitTask = nil owesScopeFrame = false"#,
             Self.screen, #"function dropGraphFrame() { setGraphOwed(undefined); setGraphFocus(undefined); }"#),
            (Self.model, #"transitTask = nil owesScopeFrame = false"#, Self.screen, #"onMove={dropGraphFrame}"#),
            // The CSV: the scope's hundred most cited, named by their volumes' titles, under the graph's statement.
            (Self.window, #"let rows = SeriesGraph.mostCited(citedBy: seriesModel.citedBy, scope: seriesModel.scopeFlags, limit: 100)"#,
             Self.server, #"static let exportedDocumentLimit = 100"#),
            (Self.window, #"let rows = SeriesGraph.mostCited(citedBy: seriesModel.citedBy, scope: seriesModel.scopeFlags, limit: 100)"#,
             Self.server, #"SeriesGraph.mostCited(citedBy: graph.citedBy, scope: flags, limit: Self.exportedDocumentLimit)"#),
            (Self.window, #"""
             let table = SeriesMapsExport.mostCitedTable(
                 rows: rows, citedBy: seriesModel.citedBy,
                 document: { row in index.document(at: row).map { (volumeID: $0.volumeID, documentID: $0.documentID) } },
                 volumeTitle: { appState.manifestStore.entry(forVolumeId: $0)?.displayTitle })
             """#,
             Self.server, #"""
             return SeriesMapsExport.mostCitedTable(
                 rows: rows, citedBy: graph.citedBy,
                 document: { row in plane.index.document(at: row).map { (volumeID: $0.volumeID, documentID: $0.documentID) } },
                 volumeTitle: { resources.volume($0)?.displayTitle })
             """#),
            (Self.window, #"""
             SeriesMapsExport.graphProvenance(
                 index: maps.index, mask: seriesModel.linkMask,
                 linkedDocuments: seriesModel.groups?.linkedDocuments ?? 0, links: maps.links,
             """#,
             Self.server, #"""
             return SeriesMapsExport.graphProvenance(
                 index: graph.loaded.maps.index, mask: scoped.mask, linkedDocuments: graph.groups.linkedDocuments,
                 links: graph.loaded.maps.links,
             """#),
            (Self.window, #"figureTitle: figureTitle, labelledRanks: labelledRanks, coloringLens: lens, plateScope: plateScope, frame: frame)"#,
             Self.server, #"figureTitle: figureTitle, labelledRanks: labelledRanks, coloringLens: lens, plateScope: mask.plateScope, frame: frame, place: .server, locale: SearchItem.locale)"#),
            // The figure: a plate of the exporter's width less its margins by 900, its markers said as the map's are.
            (Self.window, #"let plateSize = CGSize(width: AnalyticsFigureExporter.defaultWidth - 56, height: 900)"#,
             Self.server, #"static let plateWidth: Double = 1_200 - 56 static let plateHeight: Double = 900"#),
            (Self.exporter, #"static let defaultWidth: CGFloat = 1200"#, Self.server, #"static let plateWidth: Double = 1_200 - 56"#),
            // How much of the graph the figure shows, counted over the places it is drawn from; the markers are explained
            // where it shows any of them.
            (Self.window, #"""
             let frame = SemanticMapExport.FigureFrame(
                 camera: seriesModel.graphCamera, size: plateSize, positions: seriesModel.graphPositions,
                 scopeFlags: seriesModel.scopeFlags)
             """#,
             Self.server, #"""
             SemanticMapExport.FigureFrame(camera: camera, size: CGSize(width: Self.plateWidth, height: Self.plateHeight),
                                           positions: graph.positions, scopeFlags: flags)
             """#),
            (Self.window, #"let marked = SemanticMapMarkers.explainedCount(seriesModel.markedDocumentCount, in: frame)"#,
             Self.server, #"let marked = SemanticMapMarkers.explainedCount(scoped.markers.count, in: frame)"#),
            (Self.window, #"""
             if let markers = SemanticMapMarkers.figureCaveat(markedDocumentCount: marked, on: .graph) {
                 provenance.extraCaveats.append(markers)
             }
             if let markers = SemanticMapMarkers.plateSentence(markedDocumentCount: marked) {
                 provenance.plate?.scope.append(markers)
             }
             """#,
             Self.server, #"""
             if let markers = SemanticMapMarkers.figureCaveat(markedDocumentCount: marked, on: .graph, locale: SearchItem.locale) {
                 provenance.extraCaveats.append(markers)
             }
             if let markers = SemanticMapMarkers.plateSentence(markedDocumentCount: marked) {
                 provenance.plate?.scope.append(markers)
             }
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
            (Self.header, #"} else if showsAbout { language } else { collapsedLanguage { showsAbout = true } }"#, Self.headerWeb, #"if (!showsAbout) {"#),
            (Self.header, #"collapsedLanguage { showsAbout = true }"#, Self.headerWeb, #"onClick={() => choose(true)}>"#),
            // The Timeline's and the Cross-References' lines, the kit's: what is drawn, with no count.
            (Self.header, #"Text(verbatim: kind == .chronology ? SeriesMapsExport.chronologySource : SeriesMapsExport.graphSource)"#,
             Self.server, #"SeriesMapsAnswer(chronologySource: SeriesMapsExport.chronologySource, graphSource: SeriesMapsExport.graphSource)"#),
            (Self.header, #"Text(verbatim: kind == .chronology ? SeriesMapsExport.chronologySource : SeriesMapsExport.graphSource)"#,
             Self.headerWeb, #"(kind === 'chronology' ? lines.data.chronologySource : lines.data.graphSource)"#),
            // Where the maps' data can't be read, one title for the three, over the server's own words.
            (Self.rows, #"SemanticMapCopy.unavailableTitle,"#, Self.timeline, #"<Empty failed title={words.unavailable} detail={errorMessage(timeline.error)} />"#),
            (Self.graph, #"SemanticMapCopy.unavailableTitle,"#, Self.graphView, #"title={series.unavailable}"#),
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
        let graph = try sources.app(Self.graph)
        let mapCopy = try sources.app(Self.mapCopy)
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
            (mapCopy, "semanticMap.unavailable", "Map Unavailable", "unavailable: 'Map Unavailable',"),
            (rows, "seriesMaps.pending", "Loading the series maps…", "pending: 'Loading the series maps…',"),
            (cards, "seriesMaps.card.day.previous", "Previous day with documents", "previous: 'Previous day with documents',"),
            (cards, "seriesMaps.card.day.next", "Next day with documents", "next: 'Next day with documents',"),
            (cards, "semanticMap.selection.dismiss", "Dismiss", "dismiss: 'Dismiss',"),
            (cards, "seriesMaps.card.day.outside", "Outside the scope", "outside: 'Outside the scope',"),
            (cards, "seriesMaps.card.row.open", "Open", "open: 'Open',"),
            (cards, "seriesMaps.card.day.openChronology", "Open in Chronology", "openChronology: 'Open in Chronology',"),
            // The Cross-References' key and a document's card (S34e).
            (graph, "seriesMaps.graph.key.footnote", "In a footnote",
             "key: { footnote: 'In a footnote', text: 'In an editorial note or other text' },"),
            (graph, "seriesMaps.graph.key.text", "In an editorial note or other text",
             "key: { footnote: 'In a footnote', text: 'In an editorial note or other text' },"),
            (cards, "semanticMap.selection.dismiss", "Dismiss", "card: { dismiss: 'Dismiss', open: 'Open Document', graph: 'Cross-Reference Graph',"),
            (cards, "semanticMap.selection.open", "Open Document", "card: { dismiss: 'Dismiss', open: 'Open Document', graph: 'Cross-Reference Graph',"),
            (cards, "seriesMaps.card.graph.open", "Cross-Reference Graph", "card: { dismiss: 'Dismiss', open: 'Open Document', graph: 'Cross-Reference Graph',"),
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
            ("seriesMaps.card.graph.notOnDevice",
             "This volume is not on this device, so its cross-reference graph shows only the documents in other volumes that cite it.",
             "notServed: 'This volume is not on this server, so its cross-reference graph shows only the documents in other volumes that cite it.',"),
        ] {
            #expect(NoteViewParityTests.writes(cards, key, app), "the app writes \(key)")
            #expect(block.contains(web), "copy.ts holds \(web)")
        }

        // The server's words: a decade with none and the figures' titles. The maps' one refusal is `ServerWordsParityTests`',
        // beside the app's `semanticMap.unreadable`, whatever keeps them from being read.
        #expect(model.contains("what a reader can do is the same (row L176). return SemanticMapCopy.unreadable }"),
                "the app says one thing of a map whose data it can't read")
        #expect(server.contains(NoteViewParityTests.flattened(#"APIProblem(.serviceUnavailable, code: code, detail: "\(unreadableWords) \(why).")"#)))
        for (source, key, words) in [
            (rows, "seriesMaps.chronology.emptyDecade", "No document placed in this decade"),
            (rows, "seriesMaps.chronology.emptyDecade.scoped", "No document in scope placed in this decade"),
            (window, "seriesMaps.chronology.export.title", "The series’ chronology"),
            // The Cross-References' counts, a card's two lists' titles and the figure's title (S34e).
            (graph, "seriesMaps.graph.citedBy %@", "Cited by %@"),
            (cards, "seriesMaps.card.graph.cites %@", "Cites %@"),
            (cards, "seriesMaps.card.graph.citedBy %@", "Cited by %@"),
            (window, "seriesMaps.graph.export.title", "The series’ cross-references"),
        ] {
            #expect(NoteViewParityTests.writes(source, key, words), "the app writes \(key)")
            #expect(server.contains("appWords(\"\(key)\", \"\(words)\")"), "the server writes \(key) as the app does")
        }
    }
}
