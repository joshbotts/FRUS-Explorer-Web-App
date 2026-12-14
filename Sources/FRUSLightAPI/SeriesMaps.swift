// Series Maps (PLAN's S34d): the series' three maps in one page, as the app's window shows them since its row L93
// (FRUS-Explorer#2152): Meaning, the semantic map, whose routes are the map's; the Timeline, the series' chronology; and
// the Cross-References, the editors' citations, which S34e draws. The bundled series maps' four files (row L76,
// FRUS-Explorer#2126) are read once, beside the map and held to it, through SemanticVectorsKit's `SeriesBundledMaps`, as
// the app's `BundledSeriesMaps` reads them; the counts are FRUSCoreKit's `SeriesChronology`, under the map's lens and
// scope, and the words the kit's `SeriesMapsExport`, in US English as every count the server writes.
//   GET /api/v1/semantic/series                    what the Timeline's and the Cross-References' headers say they are
//                                                  drawn from (`chronologySource`, `graphSource`), with the index's
//                                                  counts once the files are read, and without them where they are not
//   GET /api/v1/semantic/series/timeline           the Timeline under a scope and a lens: each decade's labels, marks
//                                                  and line for a screen reader, the line under the view and the table
//                                                  that holds what the strips draw (`chronologyTable`)
//   GET /api/v1/semantic/series/timeline/counts    the days the strips draw, as one binary answer, application/octet-
//                                                  stream: for each decade, a little-endian uint32 of its days that hold
//                                                  a document of the series, then each of them: uint16 its offset in the
//                                                  decade, uint8 the series' column's height and uint8 the scope's, in
//                                                  the strip's pixels on the kit's square-root scale (`barFraction`),
//                                                  uint16 the slots with documents shown, and a uint16 count a slot set
//   GET /api/v1/semantic/series/timeline/day       a day's card: by `day=` (yyyy-MM-dd), stepped with `step=next` or
//                                                  `step=previous` to the next day with documents, `steps=` days on
//                                                  where a browser sends the presses made while one was on its way,
//                                                  or picked by a click on a decade's strip (`decade=`, `column=`,
//                                                  `reach=`), the kit's `SeriesSelection` over the whole series' days
//   GET /api/v1/semantic/series/timeline/export    the table as CSV, under the chronology's methods statement
//   GET /api/v1/semantic/series/timeline/plate     the figure's short plate and its rectangle
// Each Timeline route takes the map's lens (`lens=`) and its scope: a scope of volumes, a president's term
// (`administration=`), which since S34d holds the documents its dates put in it as the app's map does since L97
// (FRUS-Explorer#2163), or one of the reader's own sets (`scopeRecord=`). The files are refused whole, as the app
// refuses them, when one is missing, when they were made for another map, or when they cannot be read.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import NIOCore
import SemanticVectorsKit

// MARK: - The answers

/// `GET /api/v1/semantic/series`: the lines under the Timeline's and the Cross-References' titles.
public struct SeriesMapsAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// The Timeline's (`SeriesMapsExport.chronologySource(index:locale:)`).
    public var chronologySource: String
    /// The Cross-References' (`SeriesMapsExport.graphSource(index:locale:)`).
    public var graphSource: String
}

/// `GET /api/v1/semantic/series/timeline`: the Timeline as the app's `SeriesChronologyView` draws it, apart from the
/// strips' counts, which the counts' answer sends.
public struct SeriesTimelineAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// A decade, as `SeriesChronologyRows` draws one. Days are counted as the series counts them, from 1970-01-01.
    public struct Row: Codable, Equatable, Sendable {
        public var decade: Int
        /// Its name, "1960s" (`SeriesMapsExport.decadeName`).
        public var name: String
        /// Its first day, and its days, a column each.
        public var firstDay: Int
        public var dayCount: Int
        /// The documents it places, in the scope under one.
        public var documents: Int
        /// The line over its strip: its densest month and its busiest day, or that it places none.
        public var labels: [String]
        /// What it says to a screen reader: its decade, its documents and its labels.
        public var accessibilityLabel: String
        /// Its busiest days, each marked above the strip.
        public var busiestDays: [Int]
        /// Its densest month, shaded behind the bars: its first day and the next month's; nil where it places none.
        public var densestMonth: [Int]?
        /// The first day of each of its years after the first, a faint line on the strip.
        public var years: [Int]
    }

    /// The lens the counts are coloured by, and whether a scope is drawn over the series.
    public var lens: String
    public var isScoped: Bool
    /// The line under the view (`SeriesMapsExport.chronologySummary`), and the documents it places, which none of says
    /// it in orange.
    public var summary: String
    public var placed: Int
    /// The kit's slots a day's documents are counted in, and the strip's columns and pixels a column.
    public var slots: Int
    public var stripWidth: Int
    public var stripHeight: Int
    public var rows: [Row]
    /// The table that holds what the strips draw (`SeriesMapsExport.chronologyTable`).
    public var table: CorpusAnalyticsAnswer.Table
    /// The counts' answer's entity tag: the counts a browser draws are this answer's.
    public var countsTag: String
}

/// `GET /api/v1/semantic/series/timeline/day`: the day a click, a step or an address names, and its card
/// (`SeriesDayCard`); or none, where a click found no day with documents within its reach.
public struct SeriesDayAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// One of the day's documents, as the card's row names it (`SeriesCardDocumentRow`).
    public struct Document: Codable, Equatable, Sendable {
        public var volumeId: String
        public var documentId: String
        /// Its volume's topic, uncut, or "", and its tag, or its id where the catalogue has no entry
        /// (`SeriesGraphLabels.volumeLabelParts`).
        public var topic: String
        public var tag: String
        /// The card's headline for it (`SeriesMapsExport.documentName`).
        public var headline: String
        /// Whether the server serves its volume, so that it opens.
        public var served: Bool
    }

    /// The day, from 1970-01-01, and as `yyyy-MM-dd`; nil where a click found none.
    public var day: Int?
    public var iso: String?
    /// Its name (`SeriesMapsExport.dayName`).
    public var name: String?
    /// How many documents it holds, and under a scope how many of them the scope does (`countLine`).
    public var count: String?
    public var isScoped: Bool
    /// The scope's documents first, then the others (`SeriesSelection.documents(onDay:dates:scope:)`).
    public var inScope: [Document]
    public var others: [Document]
    /// Analytics' Chronology around the day (`openChronology(around:)`): the widest window it groups by day and lists
    /// whole over the served index, as ISO days.
    public var chronologyFrom: String?
    public var chronologyTo: String?
}

/// `GET /api/v1/semantic/series/timeline/plate`: the figure's short plate and its rectangle, as the app's
/// `exportChronologyFigure` makes them.
public struct SeriesTimelineFigure: Codable, Equatable, Sendable, ResponseEncodable {
    public var plate: AnalyticsPlate
    /// The rows' rectangle in points, their padding included, on the map's dark ground.
    public var width: Int
    public var height: Int
}

// MARK: - The files

/// The bundled series maps, read once on first use, after the map and held to it; or why they are refused.
actor SeriesMapFiles {
    /// The four files, in the server's data files beside the map's (`SeriesMapArtifacts.Resource`).
    static let indexFile = SeriesMapArtifacts.Resource.index + ".json"
    static let datesFile = SeriesMapArtifacts.Resource.dates + ".bin"
    static let linksFile = SeriesMapArtifacts.Resource.links + ".bin"
    static let layoutFile = SeriesMapArtifacts.Resource.layout + ".bin"
    static let files = [indexFile, datesFile, linksFile, layoutFile]

    /// The set, and the whole series' chronology, counted once with no scope and no lens: the strips' scale, and under a
    /// scope their ground, as the app's `SeriesViewsModel` keeps it.
    struct Loaded: Sendable {
        let maps: SeriesBundledMaps
        let whole: SeriesChronology
    }

    /// The map, whose index the set is held to, and whose folder, the server's data files, holds the four files.
    let map: SemanticMapFiles
    private var loading: Task<Result<Loaded, APIProblem>, Never>?

    init(map: SemanticMapFiles) {
        self.map = map
    }

    /// The set, read on the first call and kept, refusal and all. Without the map no row has a document, so the map's
    /// refusal stands for the set's, as the app's `BundledSeriesMaps` reports the map's reason.
    func loaded() async -> Result<Loaded, APIProblem> {
        if let loading { return await loading.value }
        let map = map
        let task = Task<Result<Loaded, APIProblem>, Never> {
            let read: SemanticMapFiles.Map
            switch await map.map() {
            case .success(let found): read = found
            case .failure(let refused): return .failure(refused)
            }
            return await Self.read(from: map.vectors.resources, mapIndex: read.index)
        }
        loading = task
        return await task.value
    }

    /// The index, once the set is read; nil before and where it is refused.
    func index() async -> SeriesMapArtifacts.Index? {
        guard let loading else { return nil }
        return try? await loading.value.get().maps.index
    }

    /// Reads the set from `directory` through the kit, off the request's task, and counts the whole series' chronology.
    static func read(from directory: URL, mapIndex: SemanticMapArtifacts.MapIndex) async -> Result<Loaded, APIProblem> {
        for name in files where !FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path) {
            return .failure(refusal(.noArtifact, file: name))
        }
        func at(_ name: String) -> URL { directory.appendingPathComponent(name) }
        let (index, dates, links, layout) = (at(indexFile), at(datesFile), at(linksFile), at(layoutFile))
        do {
            return try await Blocking.run { () -> Result<Loaded, APIProblem> in
                // `throws(_)` on the `do`, as the app's loader has it: a plain `do` would catch `any Error`.
                do throws(SemanticUnavailable) {
                    let maps = try SeriesBundledMaps(indexAt: index, datesAt: dates, linksAt: links, layoutAt: layout,
                                                     mapIndex: mapIndex)
                    return .success(Loaded(maps: maps, whole: SeriesChronology(dates: maps.dates, colours: nil, scope: nil)))
                } catch {
                    return .failure(refusal(error, file: indexFile))
                }
            }
        } catch {
            return .failure(malformed("\(error)"))
        }
    }

    /// A refusal in the app's words (`SeriesViewsModel.describe()`), in a server's where the app's name a build, with
    /// the file and the reason after them.
    static func refusal(_ reason: SemanticUnavailable, file: String) -> APIProblem {
        switch reason {
        case .noArtifact:
            return APIProblem(.serviceUnavailable, code: code, detail: "\(noArtifactWords) \(file) is not among its data files.")
        case let .provenanceMismatch(expected, found):
            return APIProblem(.serviceUnavailable, code: code,
                              detail: "\(mismatchWords) \(file) was made for the map \(found.prefix(8)), this server's is \(expected.prefix(8)).")
        case let .malformedArtifact(why):
            return malformed(why)
        default:
            return malformed("\(file): \(reason)")
        }
    }

    static func malformed(_ why: String) -> APIProblem {
        APIProblem(.serviceUnavailable, code: code, detail: "\(malformedWords) \(why).")
    }

    static let code = "SERIES_MAPS_UNAVAILABLE"
    /// The app's `seriesMaps.noArtifact`, a server's: "This build does not carry the series maps."
    static let noArtifactWords = "This server does not carry the series maps."
    /// The app's `seriesMaps.mismatch`.
    static let mismatchWords = appWords("seriesMaps.mismatch", "The series maps were made for another semantic map, so they are not being drawn.")
    /// The app's `seriesMaps.malformed`.
    static let malformedWords = appWords("seriesMaps.malformed", "The series maps could not be read.")
}

// MARK: - The Timeline

/// The Timeline's reading: the chronology under each lens and scope asked, counted by the kit off the actor and kept
/// for the last few, with the strips' counts encoded once for each.
actor SeriesTimeline {
    /// A chronology as the view draws it, and its counts as the answer sends them.
    struct Shown: Sendable {
        let chronology: SeriesChronology
        let counts: SemanticMapReading.Bytes
    }

    let reading: SemanticMapReading
    private var kept: [(key: String, task: Task<Result<Shown, APIProblem>, Never>)] = []

    init(reading: SemanticMapReading) {
        self.reading = reading
    }

    /// The chronology under `lens` and `mask`, with the set it was counted from: `SeriesChronology(dates:colours:scope:)`
    /// over the lens's slots and the scope's flags, as the app's `recountChronology()` counts it.
    func shown(lens: SemanticMapLens, mask: SemanticMapReading.Mask) async throws -> (shown: Shown, loaded: SeriesMapFiles.Loaded) {
        let loaded = try await reading.series.loaded().get()
        let slots = try await reading.slots(lens)
        let flags = mask.mask?.flags
        // The slots' tag names the lens's colours, which for On This Server change with the volumes served.
        let key = slots.tag + "|" + mask.key
        if let found = kept.first(where: { $0.key == key }) { return (try await found.task.value.get(), loaded) }
        let task = Task<Result<Shown, APIProblem>, Never> {
            do {
                return .success(try await Blocking.run {
                    let colours = Array(slots.body.readableBytesView)
                    let chronology = SeriesChronology(dates: loaded.maps.dates,
                                                      colours: colours.count == loaded.maps.index.rowCount ? colours : nil,
                                                      scope: flags)
                    let counts = SeriesTimelineCounts.encode(shown: chronology, whole: loaded.whole, isScoped: flags != nil)
                    return Shown(chronology: chronology, counts: .init(body: counts, tag: SemanticMapFiles.entityTag(counts)))
                })
            } catch {
                return .failure(SeriesMapFiles.malformed("\(error)"))
            }
        }
        kept.removeAll { $0.key == key }
        kept.insert((key, task), at: 0)
        if kept.count > 6 { kept.removeLast() }
        return (try await task.value.get(), loaded)
    }

    /// The Timeline's answer under `lens` and the request's scope.
    func answer(lens: SemanticMapLens, mask: SemanticMapReading.Mask) async throws -> SeriesTimelineAnswer {
        let (shown, _) = try await shown(lens: lens, mask: mask)
        let chronology = shown.chronology
        let table = SeriesMapsExport.chronologyTable(chronology, locale: SearchItem.locale)
        return SeriesTimelineAnswer(
            lens: lens.rawValue, isScoped: mask.mask != nil,
            summary: SeriesMapsExport.chronologySummary(chronology, isScoped: mask.mask != nil, locale: SearchItem.locale),
            placed: chronology.placed, slots: SeriesChronology.slots,
            stripWidth: SeriesTimelineCounts.stripWidth, stripHeight: SeriesTimelineCounts.stripHeight,
            rows: chronology.rows.map(Self.row),
            table: .init(title: table.title, columns: table.columns, rows: table.rows.map(\.cells)),
            countsTag: shown.counts.tag)
    }

    /// A decade as `SeriesChronologyRows` draws it: its name, its line of labels, its marks and its band.
    static func row(_ row: SeriesChronology.DecadeRow) -> SeriesTimelineAnswer.Row {
        let labels = labels(row)
        // The densest month's band, as `SeriesChronologyRaster.strip` shades it: from its first day to the next month's.
        let band = row.densestMonth.map { month -> [Int] in
            let start = SeriesMapArtifacts.day(year: month.year, month: month.month, day: 1)
            let next = month.month == 12
                ? SeriesMapArtifacts.day(year: month.year + 1, month: 1, day: 1)
                : SeriesMapArtifacts.day(year: month.year, month: month.month + 1, day: 1)
            return [Int(start), Int(next)]
        }
        return SeriesTimelineAnswer.Row(
            decade: row.decade, name: SeriesMapsExport.decadeName(row.decade), firstDay: Int(row.firstDay),
            dayCount: row.dayCount, documents: row.documents, labels: labels,
            // `accessibilityLabel(_:)`: the decade, its documents and its labels, joined.
            accessibilityLabel: ([SeriesMapsExport.decadeName(row.decade) + ": " + CountCopy.documents(row.documents, locale: SearchItem.locale)]
                + labels).joined(separator: ". "),
            busiestDays: row.busiestDays.map(Int.init), densestMonth: band,
            // A faint line at each new year (`SeriesChronologyRaster.strip`).
            years: ((row.decade + 1)..<(row.decade + 10)).map { Int(SeriesMapArtifacts.day(year: $0, month: 1, day: 1)) })
    }

    /// The row's labels: its densest month and its busiest day, or that it has none (`SeriesChronologyRows.labels`).
    static func labels(_ row: SeriesChronology.DecadeRow) -> [String] {
        var labels: [String] = []
        if let month = row.densestMonth { labels.append(SeriesMapsExport.densestMonthLabel(month, locale: SearchItem.locale)) }
        if let day = SeriesMapsExport.busiestDayLabel(days: row.busiestDays, documents: row.busiestDayDocuments,
                                                      locale: SearchItem.locale) {
            labels.append(day)
        }
        if labels.isEmpty {
            labels.append(appWords("seriesMaps.chronology.emptyDecade", "No document placed in this decade"))
        }
        return labels
    }

    // MARK: The day's card

    /// The day a request names: by its day, stepped where it asks, or by a click on a decade's strip, the kit's
    /// `SeriesSelection.day(atColumn:of:)` and `nearestDay(to:within:in:)` over the whole series' row, in or out of the
    /// scope, since the strip draws both (`SeriesViewsModel.selectDay(decade:x:stripWidth:)`).
    func day(_ query: FormQuery, mask: SemanticMapReading.Mask) async throws -> SeriesDayAnswer {
        let loaded = try await reading.series.loaded().get()
        let whole = loaded.whole
        var picked: Int32?
        if let iso = try query.single("day") {
            guard let day = SeriesSelection.dayNumber(fromISO: iso) else {
                throw APIProblem.invalidParameter("day", "must be a day, yyyy-MM-dd, not \(iso)")
            }
            // A step's presses, each the app's one step: quick presses add up as the app's do, one day a press.
            let steps = try query.optionalInteger("steps", in: 1...1_000)
            switch try query.single("step") {
            case nil:
                if steps != nil { throw APIProblem.invalidParameter("steps", "counts the days of a step, and the request asks for none") }
                picked = day
            case let step? where step == "next" || step == "previous":
                // A step that finds no day with documents stays on the day, as the app's buttons do nothing then.
                var at = day
                for _ in 0..<(steps ?? 1) {
                    guard let next = SeriesSelection.step(from: at, forward: step == "next", in: whole) else { break }
                    at = next
                }
                picked = at
            case let other?: throw APIProblem.invalidParameter("step", "is next or previous, not \(other)")
            }
        } else {
            guard let decade = try query.optionalInteger("decade", in: SeriesChronology.firstDecade...9_990) else {
                throw APIProblem.invalidParameter("day", "names the day, or a click on a strip its decade, column and reach")
            }
            guard let row = whole.rows.first(where: { $0.decade == decade }) else {
                throw APIProblem.invalidParameter("decade", "\(decade) is no decade of the series")
            }
            let column = try query.integer("column", in: 0...(SeriesTimelineCounts.stripWidth - 1), default: 0)
            let reach = try query.integer("reach", in: 0...SeriesTimelineCounts.stripWidth, default: 0)
            picked = SeriesSelection.nearestDay(to: SeriesSelection.day(atColumn: column, of: row), within: reach, in: row)
        }
        let isScoped = mask.mask != nil
        guard let day = picked else {
            return SeriesDayAnswer(isScoped: isScoped, inScope: [], others: [])
        }
        let documents = SeriesSelection.documents(onDay: day, dates: loaded.maps.dates, scope: mask.mask?.flags)
        let plane = try await reading.plane()
        let served = await reading.served()
        func document(_ row: Int) -> SeriesDayAnswer.Document? {
            guard let key = plane.index.document(at: row) else { return nil }
            let entry = reading.resources.volume(key.volumeID)
            let parts = Self.volumeLabel(key.volumeID, entry: entry)
            return SeriesDayAnswer.Document(
                volumeId: key.volumeID, documentId: key.documentID, topic: parts.topic, tag: parts.tag,
                headline: SeriesMapsExport.documentName(volumeTitle: entry?.displayTitle, volumeID: key.volumeID,
                                                        documentID: key.documentID),
                served: served.contains(key.volumeID))
        }
        let window = await chronologyWindow(around: day)
        return SeriesDayAnswer(
            day: Int(day), iso: SeriesMapArtifacts.isoDay(day),
            name: SeriesMapsExport.dayName(day, locale: SearchItem.locale),
            count: Self.countLine(documents, isScoped: isScoped), isScoped: isScoped,
            inScope: documents.inScope.compactMap(document), others: documents.others.compactMap(document),
            chronologyFrom: window.start, chronologyTo: window.end)
    }

    /// How many documents the day holds, and how many of them the scope does (`SeriesDayCard.countLine`).
    static func countLine(_ documents: SeriesSelection.DayDocuments, isScoped: Bool) -> String {
        let total = String(format: appWords("seriesMaps.card.day.count %@", "%@ dated to this day"),
                           CountCopy.documents(documents.all.count, locale: SearchItem.locale))
        guard isScoped else { return total }
        return total + " · " + String(format: appWords("seriesMaps.card.day.inScope %@", "%@ in scope"),
                                      grouped(documents.inScope.count))
    }

    /// A volume's label for a card's row, apart (`SeriesGraphLabels.volumeLabelParts(for:)`): its topic uncut, its runs
    /// of white space single spaces, and its tag; a volume the catalogue does not describe is its id, as the app's
    /// `seriesCardDocument(row:)` names it.
    static func volumeLabel(_ volumeId: String, entry: VolumeManifestEntry?) -> (topic: String, tag: String) {
        guard let entry else { return ("", volumeId) }
        let parts = VolumeLabels.distilledVolumeLabelParts(volumeId: entry.volumeId, subseries: entry.subseries,
                                                           title: entry.displayTitle)
        return (parts.topic.split(whereSeparator: \.isWhitespace).joined(separator: " "), parts.tag)
    }

    /// Analytics' Chronology around a day, as the app's `openChronology(around:)` opens it: the whole window, narrowed
    /// by the kit (`chronologyRange(around:overlapping:)`) over every document the served index holds whose dates
    /// overlap it; the whole window while no index is served, or where its dates cannot be read, as the app's `try?`
    /// keeps it, so that the card is shown whatever the index says.
    func chronologyWindow(around day: Int32) async -> (start: String, end: String) {
        let whole = SeriesSelection.wholeChronologyWindow(around: day)
        var window = whole
        if let served = try? await reading.provider.servedIfReady() {
            let iso = SeriesSelection.isoDays(whole)
            if let entries = try? await served.pipeline.documentDatesInDateRange(
                DateRange(earliest: iso.start, latest: iso.end)) {
                let rows = entries.compactMap { entry -> (first: Int32, last: Int32)? in
                    guard let first = SeriesSelection.dayNumber(fromISO: entry.dateISO) else { return nil }
                    return (first, entry.dateISOMax.flatMap(SeriesSelection.dayNumber(fromISO:)) ?? first)
                }
                window = SeriesSelection.chronologyRange(around: day, overlapping: rows)
            }
            withExtendedLifetime(served) {}
        }
        return SeriesSelection.isoDays(window)
    }

    // MARK: The exports

    /// The chronology's methods statement, for its table or its figure, as the app's `chronologyProvenance` states it:
    /// the map's scope, named and counted as the map's own exports name it, a set's or a term's line after the count,
    /// and the lens it is coloured by.
    func provenance(lens: SemanticMapLens, mask: SemanticMapReading.Mask, figureTitle: String? = nil) async throws
        -> (provenance: AnalyticsProvenance, chronology: SeriesChronology) {
        let (shown, loaded) = try await shown(lens: lens, mask: mask)
        let provenance = SeriesMapsExport.chronologyProvenance(
            index: loaded.maps.index, chronology: shown.chronology, scopeLabel: mask.mask == nil ? nil : mask.label,
            scopedDocumentCount: mask.mask?.documentCount, lens: SemanticMapReading.lens(lens).name,
            scopeDescription: mask.exportSentence, figureTitle: figureTitle, coloringLens: lens,
            plateScope: mask.plateScope, locale: SearchItem.locale)
        return (provenance, shown.chronology)
    }

    /// The table, a row a decade, with its methods statement (`exportChronologyCSV`).
    func export(lens: SemanticMapLens, mask: SemanticMapReading.Mask) async throws -> (table: ChartInspectorData, provenance: AnalyticsProvenance) {
        let (provenance, chronology) = try await provenance(lens: lens, mask: mask)
        return (SeriesMapsExport.chronologyTable(chronology, locale: SearchItem.locale), provenance)
    }

    /// The figure's plate and rectangle (`exportChronologyFigure`): the rows' height and their padding, at the figure's
    /// width, 1,200 points, less its margins.
    func figure(lens: SemanticMapLens, mask: SemanticMapReading.Mask, timeZone: TimeZone) async throws -> SeriesTimelineFigure {
        let (provenance, chronology) = try await provenance(lens: lens, mask: mask, figureTitle: Self.figureTitle)
        return SeriesTimelineFigure(
            plate: AnalyticsPlate(provenance, host: CorpusAnalyticsRoutes.host(timeZone: timeZone), date: Date()),
            width: Int(Self.figureWidth), height: Int(Self.rowsHeight(rows: chronology.rows.count) + 24))
    }

    /// The figure's title (`seriesMaps.chronology.export.title`).
    static let figureTitle = appWords("seriesMaps.chronology.export.title", "The series’ chronology")
    /// The figure's width (`AnalyticsFigureExporter.defaultWidth - 56`).
    static let figureWidth: Double = 1_200 - 56

    /// The rows' height for a figure (`SeriesChronologyRows.height(rows:)`): a strip, its labels' lane and its line a
    /// decade.
    static func rowsHeight(rows: Int) -> Double {
        Double(rows) * (48 + 10 + 30) + 8
    }
}

/// The strips' counts as the counts' answer sends them, laid out for the browser's raster (`SeriesChronologyRaster`).
enum SeriesTimelineCounts {
    /// A strip's columns, the longest decade's days, and its pixels a column (`SeriesChronologyRaster.stripWidth`,
    /// `stripHeight`); a column's height is drawn on all but the last, the baseline.
    static let stripWidth = 3_653
    static let stripHeight = 96

    /// Every day of `whole` with a document, decade by decade: the series' column's height and, under a scope, the
    /// scope's, each `barFraction(documents:peak:)` of the strip's height less its baseline at the series' busiest day,
    /// rounded as the raster rounds them, and the shown chronology's counts by slot.
    static func encode(shown: SeriesChronology, whole: SeriesChronology, isScoped: Bool) -> ByteBuffer {
        let peak = whole.peakDayDocuments
        let scale = Double(stripHeight - 1)
        func height(_ documents: Int) -> UInt8 {
            UInt8(clamping: Int((SeriesChronology.barFraction(documents: documents, peak: peak) * scale).rounded()))
        }
        var buffer = ByteBufferAllocator().buffer(capacity: 1 << 19)
        for (index, row) in whole.rows.enumerated() {
            let shownRow = index < shown.rows.count ? shown.rows[index] : nil
            let header = buffer.writerIndex
            buffer.writeInteger(UInt32(0), endianness: .little)
            var days: UInt32 = 0
            for day in 0..<row.dayCount {
                let total = row.documents(onDay: day)
                guard total > 0 else { continue }
                var slots: UInt16 = 0
                var counts: [UInt16] = []
                var documents = 0
                if let shownRow {
                    for slot in 0..<SeriesChronology.slots {
                        let count = shownRow.counts[day * SeriesChronology.slots + slot]
                        guard count > 0 else { continue }
                        slots |= 1 << slot
                        counts.append(count)
                        documents += Int(count)
                    }
                }
                buffer.writeInteger(UInt16(day), endianness: .little)
                buffer.writeInteger(height(total))
                buffer.writeInteger(isScoped ? height(documents) : 0)
                buffer.writeInteger(slots, endianness: .little)
                for count in counts { buffer.writeInteger(count, endianness: .little) }
                days += 1
            }
            buffer.setInteger(days, at: header, endianness: .little)
        }
        return buffer
    }
}

// MARK: - The routes

enum SeriesMapsRoutes {
    /// The map's scope and its lens: the Timeline is drawn under both.
    static let parameters = SemanticMapReadingRoutes.scopeParameters.union(["lens"])

    static func add(to router: Router<APIRequestContext>, reading: SemanticMapReading, users: SearchUsers) {
        let timeline = SeriesTimeline(reading: reading)
        /// Whom a request reads a set it names for, or no one for one that names none.
        @Sendable func reader(_ request: Request, _ context: APIRequestContext, _ query: FormQuery) async throws -> SemanticMapSets.Reader {
            try await SemanticMapSets.reader(for: request, context: context, users: users, naming: query)
        }
        /// The lens a request names, Regions by default, refused where the server cannot draw it.
        @Sendable func lens(_ query: FormQuery) throws -> SemanticMapLens {
            let lens = try query.choice("lens", among: SemanticMapLens.allCases) ?? .cluster
            guard reading.availableLenses.contains(lens) else {
                throw APIProblem(.notFound, code: "LENS_UNAVAILABLE",
                                 detail: "This server's source-provenance aggregate has no table by volume, so the \(lens.displayName) lens cannot be drawn.")
            }
            return lens
        }
        router.get("/api/v1/semantic/series") { request, _ -> SeriesMapsAnswer in
            try FormQuery(request.uri.query).refuseUnknown([])
            // The headers' lines need no more than the index, and say less without it, as the app's do before it is read.
            _ = await reading.series.loaded()
            let index = await reading.series.index()
            return SeriesMapsAnswer(chronologySource: SeriesMapsExport.chronologySource(index: index, locale: SearchItem.locale),
                                    graphSource: SeriesMapsExport.graphSource(index: index, locale: SearchItem.locale))
        }
        router.get("/api/v1/semantic/series/timeline") { request, context -> SeriesTimelineAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters)
            let lens = try lens(query)
            return try await timeline.answer(lens: lens, mask: try await reading.mask(query, for: try await reader(request, context, query)))
        }
        router.get("/api/v1/semantic/series/timeline/counts") { request, context -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters)
            let lens = try lens(query)
            let mask = try await reading.mask(query, for: try await reader(request, context, query))
            let counts = try await timeline.shown(lens: lens, mask: mask).shown.counts
            return SemanticMapRoutes.answer(request, counts.body, tag: counts.tag, type: "application/octet-stream")
        }
        router.get("/api/v1/semantic/series/timeline/day") { request, context -> SeriesDayAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(SemanticMapReadingRoutes.scopeParameters.union(["day", "step", "steps", "decade", "column", "reach"]))
            return try await timeline.day(query, mask: try await reading.mask(query, for: try await reader(request, context, query)))
        }
        router.get("/api/v1/semantic/series/timeline/export") { request, context -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters.union(["timeZone"]))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let lens = try lens(query)
            let (table, provenance) = try await timeline.export(
                lens: lens, mask: try await reading.mask(query, for: try await reader(request, context, query)))
            let csv = table.provenancedCSV(provenance, for: CorpusAnalyticsRoutes.host(timeZone: timeZone))
            return AnalyticsFigures.csv(csv, name: CorpusAnalyticsRoutes.filenameStem(title: provenance.figureTitle, date: provenance.exportDate))
        }
        router.get("/api/v1/semantic/series/timeline/plate") { request, context -> SeriesTimelineFigure in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters.union(["timeZone"]))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let lens = try lens(query)
            return try await timeline.figure(
                lens: lens, mask: try await reading.mask(query, for: try await reader(request, context, query)), timeZone: timeZone)
        }
    }
}
