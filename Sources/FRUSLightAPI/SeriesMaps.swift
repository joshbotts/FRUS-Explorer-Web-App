// Series Maps (PLAN's S34d): the series' three maps in one page, as the app's window shows them since its row L93
// (FRUS-Explorer#2152): Meaning, the semantic map, whose routes are the map's; the Timeline, the series' chronology; and
// the Cross-References, the editors' citations, since S34e. The bundled series maps' four files (row L76,
// FRUS-Explorer#2126) are read once, beside the map and held to it, through SemanticVectorsKit's `SeriesBundledMaps`, as
// the app's `BundledSeriesMaps` reads them; the counts are FRUSCoreKit's `SeriesChronology`, under the map's lens and
// scope, and the words the kit's `SeriesMapsExport`, in US English as every count the server writes.
//   GET /api/v1/semantic/series                    what the Timeline's and the Cross-References' headers say they are
//                                                  drawn from (`chronologySource`, `graphSource`); the counts are in the
//                                                  line under each map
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
//   GET /api/v1/semantic/series/graph              the Cross-References under a scope (S34e): the line under the graph
//                                                  (`graphSummary`), its most cited at the app's ten with their names
//                                                  and the kit's table of them, a small scope's markers, and its counts
//   GET /api/v1/semantic/series/graph/points       the layout's places, six bytes a row as the map's points are sent
//                                                  (int16 x, int16 y, then uint16 0xFFFF, no region), octet-stream
//   GET /api/v1/semantic/series/graph/links        the links as the file holds them, footnotes first: eight bytes a
//                                                  link, the citing row and the cited, little-endian uint32
//   GET /api/v1/semantic/series/graph/scope        under a scope only: a uint32 of the rows and one of the links, then
//                                                  the scope's flags, a byte a row, 0 in scope, then a byte a link, its
//                                                  state, the kit's `SeriesGraph.LinkState` (`linkMask(links:scope:)`)
//   GET /api/v1/semantic/series/graph/labels       the labels for a view (`x=`, `y=`, `halfExtent=`, `width=`,
//                                                  `height=`), placed by the kit's `SeriesGraph.LabelLayout` clear of
//                                                  the key, from the lines the browser measured: `rows=`, `lines=`,
//                                                  four numbers a row, and `key=`, four for the key's two lines
//   GET /api/v1/semantic/series/graph/pick         the card of the document nearest `x=`, `y=` within `tolerance=`, in
//                                                  grid units, under the scope (`SemanticMapPicking.hit(nearGrid:…)`)
//   GET /api/v1/semantic/series/graph/card         a document's card by `row=`, with the documents it cites and those
//                                                  that cite it (`SeriesSelection.firstHop(of:links:)`)
//   GET /api/v1/semantic/series/graph/frame        the kit's frame of the scope's documents in the graph's layout
//   GET /api/v1/semantic/series/graph/export       the scope's most cited, a hundred at most, as CSV under the graph's
//                                                  methods statement (`mostCitedTable`, `graphProvenance`)
//   GET /api/v1/semantic/series/graph/plate        the figure's short plate, its rectangle, and its labels laid out for
//                                                  it through the screen's camera, clear of the markers around a small
//                                                  scope's documents as the figure draws them: `viewHeight=`, the
//                                                  graph's height on screen, whose share a marker keeps on the plate
// Each route takes the map's scope: a scope of volumes, a president's term (`administration=`), which since S34d holds
// the documents its dates put in it as the app's map does since L97 (FRUS-Explorer#2163), or one of the reader's own
// sets (`scopeRecord=`). The Timeline's routes and the graph's exports take its lens (`lens=`) too. The files are
// refused whole, as the app refuses them, when one is missing, when they were made for another map, or when they
// cannot be read, and each refusal says what a reader can do, then the file and the reason.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import NIOCore
import SemanticVectorsKit

// MARK: - The answers

/// `GET /api/v1/semantic/series`: the lines under the Timeline's and the Cross-References' titles.
public struct SeriesMapsAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// The Timeline's (`SeriesMapsExport.chronologySource`).
    public var chronologySource: String
    /// The Cross-References' (`SeriesMapsExport.graphSource`).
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
        /// The line under its strip: its densest month and its busiest day, or that it places none, or under a scope none
        /// of the scope's.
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

/// `GET /api/v1/semantic/series/graph`: the Cross-References as the app's `SeriesGraphView` draws them under the map's
/// scope, apart from the bytes the browser draws, the points', the links' and a scope's, which answers of their own send.
public struct SeriesGraphAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// One of the scope's most cited, as the graph names it (`SeriesGraphLabels.Named`).
    public struct Named: Codable, Equatable, Sendable {
        public var row: Int
        /// Its rank among the scope's most cited, from 1.
        public var rank: Int
        public var volumeId: String
        public var documentId: String
        /// Its volume's topic, uncut, or "", and its tag, or its volume's id where the catalogue has no entry
        /// (`SeriesGraphLabels.volumeLabelParts`).
        public var topic: String
        public var tag: String
        /// "Volume topic · tag · d45", whole, as a screen reader is told it.
        public var name: String
        /// "Cited by 312 documents".
        public var citedBy: String
        /// Its label's second line: its id and `citedBy`.
        public var detail: String
        /// Where the graph draws it, on its layout's grid; none for a row the layout does not place.
        public var x: Int?
        public var y: Int?
    }

    public var isScoped: Bool
    /// The rows the layout places, the links drawn between them, and of those the footnotes', which come first.
    public var rowCount: Int
    public var linkCount: Int
    public var footnoteCount: Int
    /// The layout's half-extent, which frames the whole graph (`frameAll(extent:)`).
    public var gridExtent: Int
    /// The line under the graph (`SeriesMapsExport.graphSummary`).
    public var summary: String
    /// The scope's most cited, the most cited first, at the app's ten (`labelledDocumentLimit`).
    public var mostCited: [Named]
    /// The same documents as the kit's table of them (`mostCitedTable`), which the CSV lists at a hundred.
    public var table: CorpusAnalyticsAnswer.Table
    /// A small scope's documents, ringed as the map's are (L81, `SemanticMapMarkers.rows`), or none.
    public var markers: [Int]
    /// The scope's answer's entity tag, under a scope: the ghost and the links' states drawn must be this answer's.
    public var scopeTag: String?
}

/// `GET /api/v1/semantic/series/graph/labels`: the graph's labels for a view, as the app's `SeriesGraphLabels.labels`
/// places them, by the kit's `SeriesGraph.LabelLayout` and clear of the key, from the lines the browser measured.
public struct SeriesGraphLabelsAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// A box in the view's points.
    public struct Box: Codable, Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
    }

    /// A label: the documents it names, where each is drawn, its box, and where the lines from them meet it.
    public struct Label: Codable, Equatable, Sendable {
        /// The ranks it names, the most cited first, and their rows.
        public var ranks: [Int]
        public var rows: [Int]
        /// Where each is drawn, as x and y, in the ranks' order.
        public var anchors: [[Double]]
        public var frame: Box
        /// Where the lines from its documents meet its box, as x and y; none for a label above its document.
        public var leaderEnd: [Double]?
    }

    public var labels: [Label]
    /// The key's box (`SeriesGraphKey.box`), drawn over the graph's top leading corner.
    public var key: Box
}

/// `GET /api/v1/semantic/series/graph/card`: a document's card on the graph (`SeriesDocumentCard`), with its first hop.
public struct SeriesGraphCard: Codable, Equatable, Sendable, ResponseEncodable {
    /// A document it cites or that cites it (`SeriesSelection.Neighbour`), as the card's list names it.
    public struct Neighbour: Codable, Equatable, Sendable {
        public var row: Int
        /// Where the reference stands: "footnote", or "text" for an editorial note or other text.
        public var kind: String
        public var volumeId: String
        public var documentId: String
        public var topic: String
        public var tag: String
    }

    public var row: Int
    public var volumeId: String
    public var documentId: String
    /// Its volume's topic, uncut, or "", and its tag.
    public var topic: String
    public var tag: String
    /// The card's headline: its volume's title and its id (`SeriesCardDocument.headline`).
    public var headline: String
    /// Whether the server serves its volume, so that it opens.
    public var served: Bool
    /// Where the graph draws it, for the ring on it.
    public var x: Int
    public var y: Int
    /// "Cites 3 documents", and the documents it cites.
    public var citesLine: String
    public var cites: [Neighbour]
    /// "Cited by 161 documents", and the documents that cite it.
    public var citedByLine: String
    public var citedBy: [Neighbour]
}

/// `GET /api/v1/semantic/series/graph/pick`: the card of the document a click picked, or none.
public struct SeriesGraphPickAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    public var card: SeriesGraphCard?
}

/// `GET /api/v1/semantic/series/graph/plate`: the figure's short plate, its rectangle and the labels placed in it, as the
/// app's `exportGraphFigure` makes them.
public struct SeriesGraphFigure: Codable, Equatable, Sendable, ResponseEncodable {
    public var plate: AnalyticsPlate
    /// The plate's rectangle in points.
    public var width: Int
    public var height: Int
    public var labels: [SeriesGraphLabelsAnswer.Label]
    public var key: SeriesGraphLabelsAnswer.Box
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

    /// A refusal: whichever way the files can't be read, what a reader can do is the same (`SeriesViewsModel.describe()`),
    /// and after it comes what the person who runs the server needs, the file and the reason.
    static func refusal(_ reason: SemanticUnavailable, file: String) -> APIProblem {
        switch reason {
        case .noArtifact:
            return malformed("\(file) is not among its data files")
        case let .provenanceMismatch(expected, found):
            return malformed("\(file) was made for the map \(found.prefix(8)), and this server’s is \(expected.prefix(8))")
        case let .malformedArtifact(why):
            return malformed(why)
        default:
            return malformed("\(file): \(reason)")
        }
    }

    static func malformed(_ why: String) -> APIProblem {
        APIProblem(.serviceUnavailable, code: code, detail: "\(unreadableWords) \(why).")
    }

    static let code = "SERIES_MAPS_UNAVAILABLE"
    /// The app's `semanticMap.unreadable`, a server's.
    static let unreadableWords = serverCouldNotRead("its data for this map")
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
            rows: chronology.rows.map { Self.row($0, isScoped: mask.mask != nil) },
            table: .init(title: table.title, columns: table.columns, rows: table.rows.map(\.cells)),
            countsTag: shown.counts.tag)
    }

    /// A decade as `SeriesChronologyRows` draws it: its name, its line of labels, its marks and its band.
    static func row(_ row: SeriesChronology.DecadeRow, isScoped: Bool) -> SeriesTimelineAnswer.Row {
        let labels = labels(row, isScoped: isScoped)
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

    /// The row's labels: its densest month and its busiest day, or that it has none (`SeriesChronologyRows.labels`): under
    /// a scope, none of the scope's documents, since the strip still draws the series' in gray.
    static func labels(_ row: SeriesChronology.DecadeRow, isScoped: Bool) -> [String] {
        var labels: [String] = []
        if let month = row.densestMonth { labels.append(SeriesMapsExport.densestMonthLabel(month, locale: SearchItem.locale)) }
        if let day = SeriesMapsExport.busiestDayLabel(days: row.busiestDays, documents: row.busiestDayDocuments,
                                                      locale: SearchItem.locale) {
            labels.append(day)
        }
        if labels.isEmpty, isScoped {
            labels.append(appWords("seriesMaps.chronology.emptyDecade.scoped", "No document in scope placed in this decade"))
        } else if labels.isEmpty {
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
            plateScope: mask.plateScope, place: .server, locale: SearchItem.locale)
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

    /// The rows' height for a figure (`SeriesChronologyRows.height(rows:)`): the busiest day's mark's lane, the strip, and
    /// the line under it with the space before the next, a decade.
    static func rowsHeight(rows: Int) -> Double {
        Double(rows) * (10 + 48 + 30) + 8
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

// MARK: - The Cross-References

/// The Cross-References' reading, as the app's `SeriesViewsModel` reads its graph: what it reads once from the files
/// (`loadGraph`), and under each scope asked the kit's link mask, most cited and markers (`applyToGraph`), kept for the
/// last few scopes.
actor SeriesGraphReading {
    /// What the graph reads once: each row's place in the layout, how many documents cite each row, the groups its links
    /// make, and the bytes the browser draws: six a point, the map's layout of them (x and y as int16, then the region,
    /// none here), and the links as the file holds them, eight a link (the citing row and the cited, uint32, footnotes
    /// first).
    struct Graph: Sendable {
        let loaded: SeriesMapFiles.Loaded
        let positions: [SIMD2<Int16>]
        let citedBy: [UInt32]
        let groups: SeriesGraph.Groups
        let points: SemanticMapReading.Bytes
        let links: SemanticMapReading.Bytes
    }

    /// The graph under a scope: the kit's mask, or none for the whole series; its most cited; the documents it rings;
    /// and under a scope the bytes that ghost it: a little-endian uint32 of the rows and one of the links, then the
    /// scope's flags, a byte a row, 0 in scope, then each link's state, the kit's `SeriesGraph.LinkState`.
    struct Scoped: Sendable {
        let mask: SeriesGraph.LinkMask?
        let mostCited: [Int]
        let markers: [Int]
        let scope: SemanticMapReading.Bytes?
    }

    /// The documents the graph names, the kit's, whose method says how many there were (`SeriesGraph.labelledDocumentLimit`),
    /// and the CSV lists (`exportGraphCSV`).
    static let labelledDocumentLimit = SeriesGraph.labelledDocumentLimit
    static let exportedDocumentLimit = 100

    let reading: SemanticMapReading
    private var reads: Task<Result<Graph, APIProblem>, Never>?
    private var kept: [(key: String, task: Task<Result<Scoped, APIProblem>, Never>)] = []

    init(reading: SemanticMapReading) {
        self.reading = reading
    }

    /// The graph, read on the first call and kept, refusal and all, as the files are.
    func graph() async throws -> Graph {
        if let reads { return try await reads.value.get() }
        let files = reading.series
        let task = Task<Result<Graph, APIProblem>, Never> {
            switch await files.loaded() {
            case .failure(let refused): return .failure(refused)
            case .success(let loaded):
                do {
                    return .success(try await Blocking.run { Self.read(loaded) })
                } catch {
                    return .failure(SeriesMapFiles.malformed("\(error)"))
                }
            }
        }
        reads = task
        return try await task.value.get()
    }

    /// The graph's places and links as `loadGraph` reads them, its counts the kit's.
    static func read(_ loaded: SeriesMapFiles.Loaded) -> Graph {
        let layout = loaded.maps.layout
        let links = loaded.maps.links
        var positions = [SIMD2<Int16>]()
        positions.reserveCapacity(layout.rowCount)
        var points = ByteBufferAllocator().buffer(capacity: layout.rowCount * SemanticMapArtifacts.bytesPerDocument)
        layout.withPositions { base, count in
            for row in 0..<count {
                let offset = row * SeriesMapArtifacts.bytesPerPosition
                let position = SIMD2<Int16>(
                    Int16(bitPattern: base.loadUnaligned(fromByteOffset: offset, as: UInt16.self).littleEndian),
                    Int16(bitPattern: base.loadUnaligned(fromByteOffset: offset + 2, as: UInt16.self).littleEndian))
                positions.append(position)
                points.writeInteger(position.x, endianness: .little)
                points.writeInteger(position.y, endianness: .little)
                points.writeInteger(SemanticMapArtifacts.unclustered, endianness: .little)
            }
        }
        var pairs = ByteBufferAllocator().buffer(capacity: links.linkCount * SeriesMapArtifacts.bytesPerLink)
        links.withPairs { base, count in
            _ = pairs.writeBytes(UnsafeRawBufferPointer(start: base, count: count * SeriesMapArtifacts.bytesPerLink))
        }
        return Graph(loaded: loaded, positions: positions, citedBy: SeriesGraph.citedBy(links: links),
                     groups: SeriesGraph.groups(links: links),
                     points: .init(body: points, tag: SemanticMapFiles.entityTag(points)),
                     links: .init(body: pairs, tag: SemanticMapFiles.entityTag(pairs)))
    }

    /// The graph under `mask`, as `applyToGraph` counts it: the kit's link mask and most cited over the scope's flags,
    /// and the documents a small scope rings by the map's rule over the same flags.
    func scoped(_ mask: SemanticMapReading.Mask) async throws -> (scoped: Scoped, graph: Graph) {
        let graph = try await graph()
        let key = mask.key
        if let found = kept.first(where: { $0.key == key }) { return (try await found.task.value.get(), graph) }
        let flags = mask.mask?.flags
        let task = Task<Result<Scoped, APIProblem>, Never> {
            do {
                return .success(try await Blocking.run {
                    let links = graph.loaded.maps.links
                    let linkMask = SeriesGraph.linkMask(links: links, scope: flags)
                    let mostCited = SeriesGraph.mostCited(citedBy: graph.citedBy, scope: flags, limit: Self.labelledDocumentLimit)
                    var scope: SemanticMapReading.Bytes?
                    if let flags, let linkMask {
                        var bytes = ByteBufferAllocator().buffer(capacity: 8 + flags.count + linkMask.states.count)
                        bytes.writeInteger(UInt32(flags.count), endianness: .little)
                        bytes.writeInteger(UInt32(linkMask.states.count), endianness: .little)
                        bytes.writeBytes(flags)
                        bytes.writeBytes(linkMask.states)
                        scope = .init(body: bytes, tag: SemanticMapFiles.entityTag(bytes))
                    }
                    // The graph's own flags, as `applyToGraph` gives its renderer them: a mask of another length is none.
                    let drawn = flags?.count == graph.positions.count ? flags ?? [] : []
                    return Scoped(mask: linkMask, mostCited: mostCited,
                                  markers: SemanticMapMarkers.rows(scopeFlags: drawn).map(Int.init), scope: scope)
                })
            } catch {
                return .failure(SeriesMapFiles.malformed("\(error)"))
            }
        }
        kept.removeAll { $0.key == key }
        kept.insert((key, task), at: 0)
        if kept.count > 6 { kept.removeLast() }
        return (try await task.value.get(), graph)
    }

    /// The graph's answer under the request's scope.
    func answer(mask: SemanticMapReading.Mask) async throws -> SeriesGraphAnswer {
        let (scoped, graph) = try await scoped(mask)
        let named = try await named(scoped.mostCited, graph: graph)
        let table = try await mostCitedTable(scoped.mostCited, graph: graph)
        let links = graph.loaded.maps.links
        return SeriesGraphAnswer(
            isScoped: mask.mask != nil, rowCount: graph.positions.count, linkCount: links.linkCount,
            footnoteCount: links.footnoteCount, gridExtent: graph.loaded.maps.layout.gridExtent,
            // The line under the graph, as `SeriesGraphView` writes it.
            summary: SeriesMapsExport.graphSummary(links: links, linkedDocuments: graph.groups.linkedDocuments,
                                                   mask: scoped.mask, locale: SearchItem.locale),
            mostCited: named, table: .init(title: table.title, columns: table.columns, rows: table.rows.map(\.cells)),
            markers: scoped.markers, scopeTag: scoped.scope?.tag)
    }

    /// The documents the graph names, most cited first, with their names (`SeriesGraphLabels.named`): a row the vectors'
    /// index cannot name is passed over, its rank kept by the others.
    func named(_ mostCited: [Int], graph: Graph) async throws -> [SeriesGraphAnswer.Named] {
        let plane = try await reading.plane()
        let resources = reading.resources
        return mostCited.enumerated().compactMap { offset, row -> SeriesGraphAnswer.Named? in
            guard let document = plane.index.document(at: row), row < graph.citedBy.count else { return nil }
            let parts = SeriesTimeline.volumeLabel(document.volumeID, entry: resources.volume(document.volumeID))
            let topic = parts.topic
            let tag = parts.tag
            let citedBy = String(format: appWords("seriesMaps.graph.citedBy %@", "Cited by %@"),
                                 CountCopy.documents(Int(graph.citedBy[row]), locale: SearchItem.locale))
            let position = row < graph.positions.count ? graph.positions[row] : nil
            return SeriesGraphAnswer.Named(
                row: row, rank: offset + 1, volumeId: document.volumeID, documentId: document.documentID,
                topic: topic, tag: tag,
                name: SeriesMapsExport.documentName(volumeTitle: topic.isEmpty ? tag : topic + " · " + tag,
                                                    volumeID: document.volumeID, documentID: document.documentID),
                citedBy: citedBy, detail: document.documentID + " · " + citedBy,
                x: position.map { Int($0.x) }, y: position.map { Int($0.y) })
        }
    }

    /// The kit's table of `rows` (`mostCitedTable`), each named by its volume's title, as `exportGraphCSV` names it.
    func mostCitedTable(_ rows: [Int], graph: Graph) async throws -> ChartInspectorData {
        let plane = try await reading.plane()
        let resources = reading.resources
        return SeriesMapsExport.mostCitedTable(
            rows: rows, citedBy: graph.citedBy,
            document: { row in plane.index.document(at: row).map { (volumeID: $0.volumeID, documentID: $0.documentID) } },
            volumeTitle: { resources.volume($0)?.displayTitle })
    }

    // MARK: The labels

    /// What a browser measured for a view's labels: the rows it names, in the order the graph's answer gave them; each
    /// one's two lines, its name's width and height, then its detail's; and the key's two lines alike; in its points,
    /// before the rounding the app's `textSize` applies.
    struct Measured: Sendable {
        let rows: [Int]
        let lines: [Double]
        let key: [Double]

        /// Read from `rows=`, `lines=` and `key=`, each a list with commas.
        static func read(_ query: FormQuery) throws -> Measured {
            let tooManyRows = "lists at most \(labelledDocumentLimit) rows, the documents the graph names"
            let rows = try list("rows", in: query, atMost: labelledDocumentLimit, else: tooManyRows).map { raw -> Int in
                guard let row = Int(raw), row >= 0, String(row) == raw else {
                    throw APIProblem.invalidParameter("rows", "lists the rows measured, not \(raw)")
                }
                return row
            }
            let fourEach = "gives four numbers for each row: its name's width and height, then its detail's"
            let lines = try sizes("lines", in: query, atMost: labelledDocumentLimit * 4, else: fourEach)
            guard lines.count == rows.count * 4 else { throw APIProblem.invalidParameter("lines", fourEach) }
            let four = "gives four numbers: each of the key's two lines' width and height"
            let key = try sizes("key", in: query, atMost: 4, else: four)
            guard key.count == 4 else { throw APIProblem.invalidParameter("key", four) }
            return Measured(rows: rows, lines: lines, key: key)
        }

        /// A list with commas, refused as `tooMany` says once it runs past `limit` values: it is split no further than
        /// that, so that a list too long costs no more to refuse than one that fits.
        static func list(_ name: String, in query: FormQuery, atMost limit: Int, else tooMany: String) throws -> [String] {
            guard let raw = try query.single(name) else { throw APIProblem.invalidParameter(name, "is needed here") }
            guard !raw.isEmpty else { return [] }
            let values = raw.split(separator: ",", maxSplits: limit, omittingEmptySubsequences: false)
            guard values.count <= limit else { throw APIProblem.invalidParameter(name, tooMany) }
            return values.map(String.init)
        }

        static func sizes(_ name: String, in query: FormQuery, atMost limit: Int, else tooMany: String) throws -> [Double] {
            try list(name, in: query, atMost: limit, else: tooMany).map { raw -> Double in
                guard let value = Double(raw), value.isFinite, value >= 0, value <= 16_384 else {
                    throw APIProblem.invalidParameter(name, "lists sizes in points, from 0 to 16384, not \(raw)")
                }
                return value
            }
        }
    }

    /// The labels for a frame (`SeriesGraphLabels.labels(model:size:camera:maximumLabelWidth:volumeLabel:)`): each named
    /// document projected through the camera, its label measured from the browser's lines as the app's `measure` sizes
    /// it, and the labels placed by the kit, none on the key, nor on the marker around a small scope's documents, drawn
    /// `markerDiameter` points across in this frame. Lines measured for other rows than the scope's most cited, whose
    /// documents changed between the two requests, place none.
    static func labels(named: [SeriesGraphAnswer.Named], graph: Graph, measured: Measured, camera: SemanticMapCamera,
                       width: Double, height: Double, markerDiameter: CGFloat) -> Placed {
        let size = CGSize(width: width, height: height)
        let keyLines = [SeriesGraphLabels.textSize(width: measured.key[0], height: measured.key[1]),
                        SeriesGraphLabels.textSize(width: measured.key[2], height: measured.key[3])]
        let key = SeriesGraphKey.box(lines: keyLines)
        let keyBox = SeriesGraphLabelsAnswer.Box(x: Double(key.minX), y: Double(key.minY), width: Double(key.width),
                                                 height: Double(key.height))
        guard size.width > 0, size.height > 0, measured.rows == named.map(\.row) else {
            return Placed(placements: [], labels: [], key: keyBox)
        }
        var lines: [Int: (name: CGSize, detail: CGSize)] = [:]
        for (index, row) in measured.rows.enumerated() {
            let at = index * 4
            lines[row] = (SeriesGraphLabels.textSize(width: measured.lines[at], height: measured.lines[at + 1]),
                          SeriesGraphLabels.textSize(width: measured.lines[at + 2], height: measured.lines[at + 3]))
        }
        let shown = named.filter { $0.row < graph.positions.count }
        var rows: [Int: Int] = [:]
        let widest = SeriesGraphLabels.maximumWidth(for: size)
        let candidates = shown.compactMap { document -> SeriesGraph.LabelLayout.Candidate? in
            guard let measured = lines[document.row] else { return nil }
            let grid = graph.positions[document.row]
            let anchor = SemanticMapLabelLayout.project(SIMD2<Float>(Float(grid.x), Float(grid.y)),
                                                        camera: camera, size: size)
            rows[document.rank] = document.row
            return SeriesGraph.LabelLayout.Candidate(
                rank: document.rank, anchor: anchor,
                size: SeriesGraphLabels.measure(name: measured.name, detail: measured.detail, maximumWidth: widest))
        }
        let placements = SeriesGraph.LabelLayout.place(candidates, in: size, avoiding: [key], markerDiameter: markerDiameter)
        let placed = placements.map { placement in
            SeriesGraphLabelsAnswer.Label(
                ranks: placement.ranks, rows: placement.ranks.compactMap { rows[$0] },
                anchors: placement.anchors.map { [Double($0.x), Double($0.y)] },
                frame: .init(x: Double(placement.frame.minX), y: Double(placement.frame.minY),
                             width: Double(placement.frame.width), height: Double(placement.frame.height)),
                leaderEnd: placement.leaderEnd.map { [Double($0.x), Double($0.y)] })
        }
        return Placed(placements: placements, labels: placed, key: keyBox)
    }

    /// How wide the marker around each of a small scope's documents is drawn in a frame `height` points high that shows
    /// what a view `viewHeight` points high shows, or 0 where the scope is too large to mark
    /// (`SemanticMapRenderer.markerDiameter(inFrameOfHeight:)`): the marker's own twelve points in the view, and on a
    /// figure's plate the share of the plate's height that they are of the view's, as the figure draws it.
    static func markerDiameter(marked: Int, inFrameOfHeight height: Double, viewHeight: Double) -> CGFloat {
        guard marked > 0 else { return 0 }
        return CGFloat(Double(SemanticMapMarkers.diameter) * height / max(1, viewHeight))
    }

    /// The labels placed: the kit's placements, as the answer gives them, and the key's box.
    struct Placed {
        let placements: [SeriesGraph.LabelLayout.Placement]
        let labels: [SeriesGraphLabelsAnswer.Label]
        let key: SeriesGraphLabelsAnswer.Box
    }

    /// The labels for the request's view, under its scope.
    func labels(_ query: FormQuery, mask: SemanticMapReading.Mask) async throws -> SeriesGraphLabelsAnswer {
        let camera = try Self.camera(query)
        let (width, height) = (try SemanticMapReading.size(query, "width"), try SemanticMapReading.size(query, "height"))
        let measured = try Measured.read(query)
        let (scoped, graph) = try await scoped(mask)
        let named = try await named(scoped.mostCited, graph: graph)
        let placed = Self.labels(
            named: named, graph: graph, measured: measured, camera: camera, width: width, height: height,
            markerDiameter: Self.markerDiameter(marked: scoped.markers.count, inFrameOfHeight: height, viewHeight: height))
        return SeriesGraphLabelsAnswer(labels: placed.labels, key: placed.key)
    }

    /// A camera on the graph's grid from `x=`, `y=` and `halfExtent=`, as the map's views give theirs.
    static func camera(_ query: FormQuery) throws -> SemanticMapCamera {
        SemanticMapCamera(centre: SIMD2<Float>(Float(try SemanticMapReading.number(query, "x")),
                                               Float(try SemanticMapReading.number(query, "y"))),
                          halfExtent: Float(try SemanticMapReading.number(query, "halfExtent", positive: true)))
    }

    // MARK: The picks and the card

    /// The document nearest a point of the graph's grid, within `tolerance=` grid units, among the scope's documents
    /// under a scope, as the app's `selectGraphDocument(at:size:)` finds it; its card, or none for a click on empty ground.
    func pick(_ query: FormQuery, mask: SemanticMapReading.Mask) async throws -> SeriesGraphPickAnswer {
        let target = SIMD2<Float>(Float(try SemanticMapReading.number(query, "x")), Float(try SemanticMapReading.number(query, "y")))
        let tolerance = Float(try SemanticMapReading.number(query, "tolerance", positive: true))
        let graph = try await graph()
        let flags = mask.mask?.flags
        let hit = try await Blocking.run {
            SemanticMapPicking.hit(nearGrid: target, tolerance: tolerance, positions: graph.positions, scopeMask: flags)
        }
        guard let hit else { return SeriesGraphPickAnswer(card: nil) }
        return SeriesGraphPickAnswer(card: try await card(row: hit.row))
    }

    /// A document's card by its row, as a row of the card's lists selects it (`selectGraphRow`), in or out of the scope:
    /// its first hop (`SeriesSelection.firstHop(of:links:)`), each document named as `seriesCardDocument(row:)` names it.
    func card(row: Int) async throws -> SeriesGraphCard {
        let graph = try await graph()
        let plane = try await reading.plane()
        guard row < graph.positions.count, let key = plane.index.document(at: row) else {
            throw APIProblem.invalidParameter("row", "\(row) is no document the graph draws")
        }
        let resources = reading.resources
        let served = await reading.served()
        let hop = SeriesSelection.firstHop(of: row, links: graph.loaded.maps.links)
        func neighbour(_ found: SeriesSelection.Neighbour) -> SeriesGraphCard.Neighbour? {
            guard let key = plane.index.document(at: found.row) else { return nil }
            let parts = SeriesTimeline.volumeLabel(key.volumeID, entry: resources.volume(key.volumeID))
            return SeriesGraphCard.Neighbour(row: found.row, kind: found.kind == .footnote ? "footnote" : "text",
                                             volumeId: key.volumeID, documentId: key.documentID,
                                             topic: parts.topic, tag: parts.tag)
        }
        let entry = resources.volume(key.volumeID)
        let parts = SeriesTimeline.volumeLabel(key.volumeID, entry: entry)
        let position = graph.positions[row]
        return SeriesGraphCard(
            row: row, volumeId: key.volumeID, documentId: key.documentID, topic: parts.topic, tag: parts.tag,
            headline: SeriesMapsExport.documentName(volumeTitle: entry?.displayTitle,
                                                    volumeID: key.volumeID, documentID: key.documentID),
            served: served.contains(key.volumeID), x: Int(position.x), y: Int(position.y),
            citesLine: String(format: appWords("seriesMaps.card.graph.cites %@", "Cites %@"),
                              CountCopy.documents(hop.cites.count, locale: SearchItem.locale)),
            cites: hop.cites.compactMap(neighbour),
            citedByLine: String(format: appWords("seriesMaps.card.graph.citedBy %@", "Cited by %@"),
                                CountCopy.documents(hop.citedBy.count, locale: SearchItem.locale)),
            citedBy: hop.citedBy.compactMap(neighbour))
    }

    /// The kit's frame of the scope's documents in the graph's own layout (`payOwedScopeFrame`), or none.
    func frame(mask: SemanticMapReading.Mask) async throws -> SemanticMapFrameAnswer {
        let graph = try await graph()
        guard let flags = mask.mask?.flags else { return SemanticMapFrameAnswer(camera: nil) }
        let whole = Float(graph.loaded.maps.layout.gridExtent)
        let camera = try await Blocking.run {
            SemanticMapFraming.camera(positions: graph.positions, scopeFlags: flags, wholeExtent: whole)
        }
        return SemanticMapFrameAnswer(camera: camera.map {
            .init(x: Double($0.centre.x), y: Double($0.centre.y), halfExtent: Double($0.halfExtent))
        })
    }

    // MARK: The exports

    /// The graph's methods statement, for its table or its figure, as the app's `graphProvenance` states it: the scope
    /// named and counted as the map's own exports name it, a set's or a term's line, and the lens; and for a figure the
    /// ranks its labels name and, by its frame, how much of the graph it shows. A table has no frame.
    func provenance(lens: SemanticMapLens, mask: SemanticMapReading.Mask, figureTitle: String? = nil,
                    labelledRanks: [Int]? = nil, frame: SemanticMapExport.FigureFrame? = nil) async throws -> AnalyticsProvenance {
        let (scoped, graph) = try await scoped(mask)
        return SeriesMapsExport.graphProvenance(
            index: graph.loaded.maps.index, mask: scoped.mask, linkedDocuments: graph.groups.linkedDocuments,
            links: graph.loaded.maps.links, scopeLabel: mask.mask == nil ? nil : mask.label,
            scopedDocumentCount: mask.mask?.documentCount, lens: SemanticMapReading.lens(lens).name,
            scopeDescription: mask.exportSentence, figureTitle: figureTitle, labelledRanks: labelledRanks,
            coloringLens: lens, plateScope: mask.plateScope, frame: frame, place: .server, locale: SearchItem.locale)
    }

    /// The scope's most cited, a hundred at most, with the graph's methods statement (`exportGraphCSV`).
    func export(lens: SemanticMapLens, mask: SemanticMapReading.Mask) async throws
        -> (table: ChartInspectorData, provenance: AnalyticsProvenance) {
        let graph = try await graph()
        let flags = mask.mask?.flags
        let rows = try await Blocking.run {
            SeriesGraph.mostCited(citedBy: graph.citedBy, scope: flags, limit: Self.exportedDocumentLimit)
        }
        return (try await mostCitedTable(rows, graph: graph), try await provenance(lens: lens, mask: mask))
    }

    /// The figure's plate, its rectangle and its labels (`exportGraphFigure`): the labels laid out for the plate through
    /// the screen's camera, clear of a small scope's markers as wide as the figure draws them; the ranks they name in the
    /// statement, with how much of the graph the figure shows; and the markers said, as the map's figure says its own,
    /// where the figure shows any of them.
    func figure(_ query: FormQuery, lens: SemanticMapLens, mask: SemanticMapReading.Mask, timeZone: TimeZone) async throws
        -> SeriesGraphFigure {
        let camera = try Self.camera(query)
        let measured = try Measured.read(query)
        // A graph on screen as high as the plate, for a caller that gives no height of its own.
        let viewHeight = try query.single("viewHeight") == nil ? Self.plateHeight : SemanticMapReading.size(query, "viewHeight")
        let (scoped, graph) = try await scoped(mask)
        let named = try await named(scoped.mostCited, graph: graph)
        let placed = Self.labels(
            named: named, graph: graph, measured: measured, camera: camera, width: Self.plateWidth, height: Self.plateHeight,
            markerDiameter: Self.markerDiameter(marked: scoped.markers.count, inFrameOfHeight: Self.plateHeight, viewHeight: viewHeight))
        // What the figure shows, counted over every document the graph places.
        let flags = mask.mask?.flags
        let frame = try await Blocking.run {
            SemanticMapExport.FigureFrame(camera: camera, size: CGSize(width: Self.plateWidth, height: Self.plateHeight),
                                          positions: graph.positions, scopeFlags: flags)
        }
        var provenance = try await provenance(lens: lens, mask: mask, figureTitle: Self.figureTitle,
                                              labelledRanks: SeriesGraph.LabelLayout.ranks(placed.placements), frame: frame)
        let marked = SemanticMapMarkers.explainedCount(scoped.markers.count, in: frame)
        if let markers = SemanticMapMarkers.figureCaveat(markedDocumentCount: marked, on: .graph, locale: SearchItem.locale) {
            provenance.extraCaveats.append(markers)
        }
        if let markers = SemanticMapMarkers.plateSentence(markedDocumentCount: marked) {
            provenance.plate?.scope.append(markers)
        }
        return SeriesGraphFigure(
            plate: AnalyticsPlate(provenance, host: CorpusAnalyticsRoutes.host(timeZone: timeZone), date: Date()),
            width: Int(Self.plateWidth), height: Int(Self.plateHeight), labels: placed.labels, key: placed.key)
    }

    /// The figure's title (`seriesMaps.graph.export.title`).
    static let figureTitle = appWords("seriesMaps.graph.export.title", "The series’ cross-references")
    /// The plate's rectangle (`exportGraphFigure`): the figure's width, 1,200 points, less its margins, by 900.
    static let plateWidth: Double = 1_200 - 56
    static let plateHeight: Double = 900
}

/// The graph's labels' measures, as the app's `SeriesGraphLabels` takes them, over the lines the browser measured.
enum SeriesGraphLabels {
    /// A document's name on a label, at its widest, in points, and the share of a frame's width a label takes at most.
    static let maximumWidth: CGFloat = 260
    static let maximumShareOfWidth: CGFloat = 0.4
    /// The room a label keeps beyond its lines' measured width, in points.
    static let widthSlack: CGFloat = 8

    /// A label's widest in a frame (`maximumWidth(for:)`).
    static func maximumWidth(for size: CGSize) -> CGFloat {
        min(maximumWidth, (size.width * maximumShareOfWidth).rounded(.down))
    }

    /// A line's size as the browser measured it, rounded up as `textSize` rounds the platform's measure.
    static func textSize(width: Double, height: Double) -> CGSize {
        let size = CGSize(width: width, height: height)
        return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
    }

    /// A document's label's size (`measure(_:maximumWidth:)`): its name's line, no wider than `widest`, over its
    /// count's, which is never cut, with the slack beside.
    static func measure(name nameLine: CGSize, detail detailLine: CGSize, maximumWidth widest: CGFloat) -> CGSize {
        let widest = max(widest, detailLine.width + widthSlack)
        return CGSize(width: min(widest, max(nameLine.width, detailLine.width) + widthSlack),
                      height: nameLine.height + detailLine.height)
    }
}

/// The graph's key's box, as the app's `SeriesGraphKey.box` measures it: two lines with their swatches, in the frame's
/// top leading corner, which the labels keep clear of (L100).
enum SeriesGraphKey {
    static let margin: CGFloat = 12
    static let inset: CGFloat = 8
    static let lineSpacing: CGFloat = 4
    static let swatchWidth: CGFloat = 18
    static let swatchSpacing: CGFloat = 6

    /// The box, from its two lines' sizes.
    static func box(lines: [CGSize]) -> CGRect {
        let words = (lines.map(\.width).max() ?? 0) + SeriesGraphLabels.widthSlack
        return CGRect(x: margin, y: margin, width: inset + swatchWidth + swatchSpacing + words + inset,
                      height: inset + lines.map(\.height).reduce(0, +) + lineSpacing + inset)
    }
}

// MARK: - The routes

enum SeriesMapsRoutes {
    /// The map's scope and its lens: the Timeline is drawn under both.
    static let parameters = SemanticMapReadingRoutes.scopeParameters.union(["lens"])

    /// The graph's views: a camera on its grid and the view's size in points.
    static let viewParameters: Set<String> = ["x", "y", "halfExtent", "width", "height"]
    /// What the browser measured for the labels: the rows, their lines and the key's lines.
    static let measuredParameters: Set<String> = ["rows", "lines", "key"]

    static func add(to router: Router<APIRequestContext>, reading: SemanticMapReading, users: SearchUsers) {
        let timeline = SeriesTimeline(reading: reading)
        let graph = SeriesGraphReading(reading: reading)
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
            return SeriesMapsAnswer(chronologySource: SeriesMapsExport.chronologySource, graphSource: SeriesMapsExport.graphSource)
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
            return AnalyticsFigures.csv(csv, name: CorpusAnalyticsRoutes.filenameStem(title: provenance.figureTitle, date: provenance.exportDate, timeZone: timeZone))
        }
        router.get("/api/v1/semantic/series/timeline/plate") { request, context -> SeriesTimelineFigure in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters.union(["timeZone"]))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let lens = try lens(query)
            return try await timeline.figure(
                lens: lens, mask: try await reading.mask(query, for: try await reader(request, context, query)), timeZone: timeZone)
        }

        // The Cross-References, under the map's scope; their lens colours nothing the server computes but the export's
        // statement, so only the exports take one.
        let scopeParameters = SemanticMapReadingRoutes.scopeParameters
        router.get("/api/v1/semantic/series/graph") { request, context -> SeriesGraphAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters)
            return try await graph.answer(mask: try await reading.mask(query, for: try await reader(request, context, query)))
        }
        router.get("/api/v1/semantic/series/graph/points") { request, _ -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let points = try await graph.graph().points
            return SemanticMapRoutes.answer(request, points.body, tag: points.tag, type: "application/octet-stream")
        }
        router.get("/api/v1/semantic/series/graph/links") { request, _ -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let links = try await graph.graph().links
            return SemanticMapRoutes.answer(request, links.body, tag: links.tag, type: "application/octet-stream")
        }
        router.get("/api/v1/semantic/series/graph/scope") { request, context -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters)
            let mask = try await reading.mask(query, for: try await reader(request, context, query))
            guard mask.mask != nil, let scope = try await graph.scoped(mask).scoped.scope else {
                throw APIProblem.invalidParameter("scope", "the whole series ghosts nothing: name a scope")
            }
            return SemanticMapRoutes.answer(request, scope.body, tag: scope.tag, type: "application/octet-stream")
        }
        router.get("/api/v1/semantic/series/graph/labels") { request, context -> SeriesGraphLabelsAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters.union(viewParameters).union(measuredParameters))
            return try await graph.labels(query, mask: try await reading.mask(query, for: try await reader(request, context, query)))
        }
        router.get("/api/v1/semantic/series/graph/pick") { request, context -> SeriesGraphPickAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters.union(["x", "y", "tolerance"]))
            return try await graph.pick(query, mask: try await reading.mask(query, for: try await reader(request, context, query)))
        }
        router.get("/api/v1/semantic/series/graph/card") { request, _ -> SeriesGraphCard in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(["row"])
            guard let raw = try query.single("row") else { throw APIProblem.invalidParameter("row", "is needed here") }
            guard let row = Int(raw), row >= 0, String(row) == raw else {
                throw APIProblem.invalidParameter("row", "names a document by its row on the graph, not \(raw)")
            }
            return try await graph.card(row: row)
        }
        router.get("/api/v1/semantic/series/graph/frame") { request, context -> SemanticMapFrameAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters)
            return try await graph.frame(mask: try await reading.mask(query, for: try await reader(request, context, query)))
        }
        router.get("/api/v1/semantic/series/graph/export") { request, context -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters.union(["timeZone"]))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let lens = try lens(query)
            let (table, provenance) = try await graph.export(
                lens: lens, mask: try await reading.mask(query, for: try await reader(request, context, query)))
            let csv = table.provenancedCSV(provenance, for: CorpusAnalyticsRoutes.host(timeZone: timeZone))
            return AnalyticsFigures.csv(csv, name: CorpusAnalyticsRoutes.filenameStem(title: provenance.figureTitle, date: provenance.exportDate, timeZone: timeZone))
        }
        router.get("/api/v1/semantic/series/graph/plate") { request, context -> SeriesGraphFigure in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters.union(["timeZone", "x", "y", "halfExtent", "viewHeight"]).union(measuredParameters))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let lens = try lens(query)
            return try await graph.figure(
                query, lens: lens, mask: try await reading.mask(query, for: try await reader(request, context, query)), timeZone: timeZone)
        }
    }
}
