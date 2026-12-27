// The semantic map's tools (PLAN's S28e): the lasso, a region's save, the two-pole axis and the slice it lays out,
// Nearest in meaning and the export, each by the kit's rules (FRUSCoreKit's `Semantic/`, S28a) over the map S28c
// reads (`SemanticMapReading`), the bundled vectors S26c reads, the catalogue and the served index.
//   POST /api/v1/semantic/map/lasso?…                 what a lasso drawn in the map's own coordinates encloses under the
//                                                     scope (`SemanticMapPicking.rows(insideGrid:…)`, at the capture's
//                                                     15,000 with the whole count beside them, `SemanticMapCapture.lasso`):
//                                                     its count, the three regions it caught most of, the volume a capture
//                                                     cut short stops in, and what the served index holds of it
//   POST /api/v1/me/working-corpora/lasso?…           the lasso saved as a working corpus as the app saves it: named by those
//                                                     regions and the moment (`corpusName`, `stamp`) and described as a
//                                                     Semantic map selection, from a scope's documents where one is on
//                                                     (`sourceDescription(scope:locale:)`)
//   POST /api/v1/me/working-corpora/region?…          a region's card saved the same way (`SemanticMapCapture.region`)
//   GET  /api/v1/semantic/map/slice?from=&to=         two volumes as the axis's poles (`SemanticAxis.centroid`,
//                                                     `SemanticMapPoles.resolve`): the app's refusals, or the slice's
//                                                     scale, ticks, strip and caveat (`SemanticMapSlice`), with each volume
//                                                     named by its short citation
//   GET  /api/v1/semantic/map/slice/points?from=&to=  the slice's points, six bytes a point as the map's are, each at its
//                                                     projection and its own date (`SemanticMapSlice.layout`, S42b), with
//                                                     its region from the map
//   GET  /api/v1/semantic/map/slice/pick?…            the point nearest a point of the slice's grid, as the map's pick is
//   GET  /api/v1/semantic/map/nearest?document=       Nearest in meaning, a point's card's ten: the semantic source S26d
//                                                     ranks Related Documents' axis with (`SemanticVectorsSimilaritySource.
//                                                     candidates`), which needs the anchor's match file
//   GET  /api/v1/semantic/map/export?…                the regions' CSV with the kit's method block (`regionsTable`,
//                                                     `provenance`), as the app's Export writes it: every region with a
//                                                     document in the scope
//   GET  /api/v1/semantic/map/plate?…                 the figure's caption band and its names, laid out for its plate
//                                                     (`provenance(…frame:)`, `FigureFrame`), for the PNG the browser draws
//   GET  /api/v1/semantic/map/frame?…                 the camera that frames a scope's documents in the layout drawn
//                                                     (`SemanticMapFraming.camera`, L80), or none, for the frame a reader's
//                                                     set is owed when it is chosen (S34b)
// Each takes a scope as the reading does, one of the reader's own sets among them (`SemanticMapSets.swift`).
// A slice is the map laid out again, so whatever is drawn on it is asked of it: the lasso and a pick take its poles, and
// scan its positions, as the app's scan the positions on screen. Its height is each document's own date, which the series
// maps' files hold (FRUS-Explorer#2343, PLAN's S42b). Where those files are refused it is the middle year the document's
// volume covers, as every slice's was before, and each sentence says which. A slice whose volumes have no coverage year
// is laid out then too, every document in its gutter, as the kit lays it out since FRUS-Explorer#2030 (#1986).

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import NIOCore
import SemanticVectorsKit

// MARK: - The answers

/// `POST /api/v1/semantic/map/lasso`: what a lasso encloses, as the app's lasso card shows it (`lassoCard`).
public struct SemanticMapLassoAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// What the lasso caught (`SemanticMapPicking.LassoResult`), and what the served index holds of it.
    public struct Capture: Codable, Equatable, Sendable {
        /// Every document of the scope inside the lasso, and those of them a corpus keeps, 15,000 at most.
        public var total: Int
        public var kept: Int
        /// Where a corpus would leave some out, the volume it would stop in, by its short citation.
        public var stopsIn: String?
        /// The regions it caught most of, most first, two terms each (`SemanticMapCapture.lasso`).
        public var regionNames: [String]
        /// What the served index holds of the kept documents, by volume, as the app's card says it
        /// (`WorkingCorpusResolver`); absent while no index is served.
        public var coverage: CorpusCoverage?
    }

    /// The capture, or none: an unscoped lasso that caught nothing, or a path of fewer than three points, has no card.
    public var capture: Capture?
    /// Whether a scope gated it: a scoped lasso that caught nothing says so.
    public var scoped: Bool
}

/// `GET /api/v1/semantic/map/frame`: the camera that frames a scope's documents (L80, FRUS-Explorer#2128).
public struct SemanticMapFrameAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// A camera in the map's own coordinates: its centre and the half-extent of the shorter side.
    public struct Camera: Codable, Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var halfExtent: Double
    }

    /// The kit's camera (`SemanticMapFraming.camera(positions:scopeFlags:wholeExtent:)`): every document of the scope in
    /// view, no closer than a reveal and no wider than the whole layout; none for no scope, or for a scope none of whose
    /// documents has a place in the layout drawn, and then the camera stays where it is.
    public var camera: Camera?
}

/// `GET /api/v1/semantic/map/slice`: two poles' slice, or why they draw none.
public struct SemanticMapSliceAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// Why the poles draw no slice (`SemanticMapPoles.Refusal`).
    public struct Refusal: Codable, Equatable, Sendable {
        /// The kit's case: `sameVolume`, `noSummary` or `tooAlike`.
        public var reason: String
        /// What the reader is told (`notice`).
        public var notice: String
    }

    /// The years the slice's height spans, and the documents with no date, their own or their volume's
    /// (`SemanticMapSlice.Scale`).
    public struct Scale: Codable, Equatable, Sendable {
        public var minYear: Int
        public var maxYear: Int
        public var undatedCount: Int
        /// Whether anything on the slice has a year: without one every document is in the gutter, the years are 0
        /// and 0, which name none, and the side names no year (FRUS-Explorer#1986, #2030).
        public var hasDatedYears: Bool
        /// What up and down is: each document's own date, whose years `position` names, or the middle year its volume covers,
        /// whose years only this names.
        public var height: Height

        /// The kit's two (`SemanticMapSlice.Scale.Height`).
        public enum Height: String, Codable, Sendable {
            case documentDates, volumeYears

            init(_ height: SemanticMapSlice.Scale.Height) {
                switch height {
                case .documentDates: self = .documentDates
                case .volumeYears: self = .volumeYears
                }
            }
        }
    }

    /// What the strip under a slice of the documents' own dates holds: those dated before its first year, and any with none.
    public struct Strip: Codable, Equatable, Sendable {
        /// The strip's label, "455 dated before 1860" (`SemanticMapSlice.stripContents(_:locale:)`).
        public var label: String
        /// The same in a sentence, for a reader the picture is hidden from (`SemanticMapExport.sliceStrip(_:locale:)`).
        public var sentence: String
    }

    /// A year the slice's side names (`tickYears`), at its place on the slice's grid (`y(forYear:scale:)`).
    public struct Tick: Codable, Equatable, Sendable {
        public var year: Int
        public var y: Float
    }

    /// The low end's volume and the high end's, by id (`negativeLabel`, `positiveLabel`), and each by its short citation,
    /// as the axis's card and the slice's two ends name them (`ReaderCopy.volumeName(_:entry:)`).
    public var from: String
    public var to: String
    public var fromName: String
    public var toName: String
    public var refusal: Refusal?
    /// Half the slice's grid: every point lies within it of zero (`SemanticAxis.sliceExtent`).
    public var gridExtent: Int?
    public var scale: Scale?
    public var ticks: [Tick]?
    /// The row under every dated one on the slice's grid (`gutterY`), when any document is in it.
    public var gutterY: Float?
    /// What that row holds on a slice of the documents' own dates; absent where it holds nothing, and on a slice of the
    /// volumes' years, whose row holds the `undatedCount` of the scale.
    public var strip: Strip?
    /// What a place on the slice means and what it does not (`SemanticMapSlice.caveat(from:to:height:)`), under the map.
    public var caveat: String?
    /// The same in the opening line of the regions' list, for a reader the picture is hidden from
    /// (`semanticMap.a11y.summary.position.slice.dates`, or `….slice` for the volumes' years).
    public var position: String?
}

/// `GET /api/v1/semantic/map/nearest`: a point's ten nearest in meaning (`nearestSection`).
public struct SemanticMapNearestAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    public struct Neighbour: Codable, Equatable, Sendable {
        public var volumeId: String
        public var documentId: String
        /// Its heading in the served index (`record.header`), as the app's row names it.
        public var title: String
        /// The calibrated cosine (`strength`), and the percentage the app's row prints of it.
        public var score: Double
        public var percent: Int
    }

    /// The anchor, `volumeId/documentId`.
    public var document: String
    public var neighbours: [Neighbour]
    /// Why there are none, the first of the app's reasons that holds (`SemanticMapNearest.absence`): `noIndex`, the server
    /// having no volume indexed; `noShard`, its lacking a match file the list needed. Absent where every file was here,
    /// and the card then draws no list, as the app's draws none.
    public var empty: String?
}

/// `GET /api/v1/semantic/map/plate`: an exported figure's caption band, and the names it draws over its plate.
public struct SemanticMapFigure: Codable, Equatable, Sendable, ResponseEncodable {
    /// The kit's lines (`plateLines(for:)`) and the file's name.
    public var plate: AnalyticsPlate
    /// The plate's rectangle in points, which the browser draws the map into at twice its size.
    public var width: Int
    public var height: Int
    /// The names over the plate, laid out for it (`SemanticMapLabelLayout.labels`): none on a slice.
    public var labels: [SemanticMapLabelsAnswer.Label]
}

// MARK: - The tools

/// The map's tools, over the map's reading, with the last few slices kept, laid out one at a time.
actor SemanticMapTools {
    /// Two poles' slice: its layout, and its points as the answer sends them.
    struct Slice: Sendable {
        let from: String
        let to: String
        let layout: SemanticMapSlice.Layout
        let points: SemanticMapReading.Bytes
    }

    /// What two poles come to.
    enum Poles: Sendable {
        case refused(SemanticMapPoles.Refusal)
        case slice(Slice)
    }

    let reading: SemanticMapReading
    let vectors: SemanticVectors
    let provider: ServedIndexProvider
    let resources: ServerResources
    private var slices: [(key: String, task: Task<Result<Poles, APIProblem>, Never>)] = []
    /// The last layout begun, which the next waits for, so that asks of many pairs, which no sign-in bounds, lay them out
    /// one after another.
    private var lastLayout: Task<Result<Poles, APIProblem>, Never>?
    /// How many layouts were begun, for the tests.
    private(set) var layoutsBegun = 0

    init(reading: SemanticMapReading, vectors: SemanticVectors, provider: ServedIndexProvider, resources: ServerResources) {
        self.reading = reading
        self.vectors = vectors
        self.provider = provider
        self.resources = resources
    }

    // MARK: The slice

    /// The slice two poles draw, laid out on the first ask and kept for the last few pairs asked. The layout's task is
    /// kept before anything is awaited, so that a second first ask of a pair waits for it, and it waits for the layout
    /// begun before it.
    func poles(from: String, to: String) async throws -> Poles {
        let key = "\(from)|\(to)"
        if let at = slices.firstIndex(where: { $0.key == key }) {
            let kept = slices.remove(at: at)
            slices.insert(kept, at: 0)
            return try await kept.task.value.get()
        }
        let (reading, vectors, resources, previous) = (reading, vectors, resources, lastLayout)
        let task = Task<Result<Poles, APIProblem>, Never> {
            _ = await previous?.value
            let plane: SemanticMapReading.Plane
            do {
                plane = try await reading.plane()
            } catch {
                return .failure(error as? APIProblem ?? SemanticMapFiles.malformed("\(error)"))
            }
            guard case .success(let tiers) = await vectors.tiers() else {
                return .failure(SemanticMapFiles.malformed("the bundled vectors are refused"))
            }
            // The documents' dates are the series maps', which are refused apart from the map: a slice is drawn without them.
            let dates = try? await reading.series.loaded().get().maps.dates
            do {
                return try await Blocking.run {
                    Self.laidOut(from: from, to: to, plane: plane, corpus: tiers.corpus, dates: dates,
                                 yearForVolume: { SemanticMapVolumes.coverageYear(of: resources.volume($0)) })
                }
            } catch {
                return .failure(SemanticMapFiles.malformed("\(error)"))
            }
        }
        lastLayout = task
        layoutsBegun += 1
        slices.insert((key, task), at: 0)
        if slices.count > Self.keptSlices { slices.removeLast() }
        return try await task.value.get()
    }

    /// The slices kept: each 1.9 MB of points beside its 1.3 MB of positions.
    static let keptSlices = 4

    /// The kit's rule for two poles, as the app's `setPole` applies it, and the slice it lays out, as the app's `setSlice`
    /// lays it: each point by its sign bits' projection onto the axis and its own date; or, with no dates to read, its
    /// volume's year, the coverage midpoint the catalogue gives it.
    static func laidOut(from: String, to: String, plane: SemanticMapReading.Plane, corpus: SemanticCorpusVectors,
                        dates: SeriesDates?, yearForVolume: (String) -> Int?) -> Result<Poles, APIProblem> {
        let index = plane.index
        // The server's plane is read before it is asked, so the pair is never deferred for a load.
        let resolution = SemanticMapPoles.resolve(negative: from, positive: to, isReady: true) { volume in
            SemanticAxis.centroid(forVolume: volume, index: index, corpus: corpus)
        }
        let axis: SemanticAxis
        switch resolution {
        case .refused(let refusal):
            return .success(.refused(refusal))
        case .axis(let found):
            axis = found
        case .incomplete, .deferred:
            return .failure(SemanticMapFiles.malformed("the poles \(from) and \(to) were neither refused nor resolved"))
        }
        let layout = if let dates {
            SemanticMapSlice.layout(along: axis, map: plane.map.vectors, corpus: corpus, dates: dates)
        } else {
            // With no volume dated either, every document is in the gutter, as the kit lays it out since FRUS-Explorer#2030
            // (#1986).
            SemanticMapSlice.layout(along: axis, map: plane.map.vectors, index: index, corpus: corpus, yearForVolume: yearForVolume)
        }
        var points = ByteBufferAllocator().buffer(capacity: layout.positions.count * SemanticMapArtifacts.bytesPerDocument)
        for (row, position) in layout.positions.enumerated() {
            points.writeInteger(UInt16(bitPattern: position.x), endianness: .little)
            points.writeInteger(UInt16(bitPattern: position.y), endianness: .little)
            points.writeInteger(plane.map.vectors.placement(at: row)?.cluster ?? SemanticMapArtifacts.unclustered, endianness: .little)
        }
        return .success(.slice(Slice(from: from, to: to, layout: layout,
                                     points: SemanticMapReading.Bytes(body: points, tag: SemanticMapFiles.entityTag(points)))))
    }

    /// A slice's two volumes as a sentence names them, the second without the names the first has given ("FRUS, 1961–1963,
    /// vol. V" and "vol. XIV"), as the app's caveat, its list and its figure name them (`sliceVolumeNames(negative:positive:)`).
    nonisolated func sliceNames(from: String, to: String) -> (from: String, to: String) {
        SemanticMapExport.sliceVolumeNames(negative: (from, resources.volume(from)), positive: (to, resources.volume(to)))
    }

    func slice(from: String, to: String) async throws -> SemanticMapSliceAnswer {
        let (fromName, toName) = (reading.volumeName(from), reading.volumeName(to))
        switch try await poles(from: from, to: to) {
        case .refused(let refusal):
            return SemanticMapSliceAnswer(from: from, to: to, fromName: fromName, toName: toName,
                                          refusal: .init(reason: refusal.rawValue, notice: refusal.notice))
        case .slice(let slice):
            let scale = slice.layout.scale
            let extent = Float(SemanticAxis.sliceExtent)
            let ends = sliceNames(from: from, to: to)
            let strip = SemanticMapSlice.stripContents(scale, locale: SearchItem.locale)
            return SemanticMapSliceAnswer(
                from: from, to: to, fromName: fromName, toName: toName, gridExtent: SemanticAxis.sliceExtent,
                scale: .init(minYear: scale.minYear, maxYear: scale.maxYear, undatedCount: scale.undatedCount,
                             hasDatedYears: scale.hasDatedYears, height: .init(scale.height)),
                ticks: SemanticMapSlice.tickYears(for: scale).map {
                    .init(year: $0, y: SemanticMapSlice.y(forYear: $0, scale: scale) * extent)
                },
                gutterY: strip != nil || scale.undatedCount > 0 ? SemanticMapSlice.gutterY * extent : nil,
                strip: strip.map { .init(label: $0, sentence: SemanticMapExport.sliceStrip(scale, locale: SearchItem.locale) ?? $0) },
                caveat: SemanticMapSlice.caveat(from: ends.from, to: ends.to, height: scale.height),
                position: Self.position(ends, scale: scale))
        }
    }

    /// What a point's place on a slice means, the last of what the app says before its list of regions (`spokenSummary`): on
    /// one of the documents' own dates, with the years its ticks give a reader who sees them, and what its strip holds.
    static func position(_ ends: (from: String, to: String), scale: SemanticMapSlice.Scale) -> String {
        guard case .documentDates = scale.height else {
            return appWords("semanticMap.a11y.summary.position.slice", "On this slice, left to right is how far each document leans from \(SemanticMapExport.closed(ends.from)) toward \(ends.to). Up and down is the middle year each document’s volume covers, with later years higher, not the document’s own date.")
        }
        let (first, last) = (String(scale.minYear), String(scale.maxYear))
        return [
            appWords("semanticMap.a11y.summary.position.slice.dates", "On this slice, left to right is how far each document leans from \(SemanticMapExport.closed(ends.from)) toward \(ends.to). Up and down is each document’s date, from \(first) to \(last), with later dates higher."),
            SemanticMapExport.sliceStrip(scale, locale: SearchItem.locale),
        ].compactMap { $0 }.joined(separator: " ")
    }

    /// The slice a request's `from` and `to` name, which must draw one; none for a request that names neither.
    func drawnSlice(_ query: FormQuery) async throws -> Slice? {
        let from = try Self.pole(query, "from")
        let to = try Self.pole(query, "to")
        guard from != nil || to != nil else { return nil }
        guard let from, let to else {
            throw APIProblem.invalidParameter(from == nil ? "from" : "to", "a slice is named by both of its poles")
        }
        switch try await poles(from: from, to: to) {
        case .slice(let slice): return slice
        case .refused(let refusal):
            throw APIProblem.invalidParameter("to", "\(from) and \(to) draw no slice: \(refusal.notice)")
        }
    }

    /// A pole: a volume's id, as the map's index names it.
    static func pole(_ query: FormQuery, _ name: String) throws -> String? {
        guard let raw = try query.single(name) else { return nil }
        guard !raw.isEmpty, raw.count <= 64,
              raw.unicodeScalars.allSatisfy({ $0.isASCII && (CharacterSet.alphanumerics.contains($0) || "._-".unicodeScalars.contains($0)) })
        else {
            throw APIProblem.invalidParameter(name, "names a volume by its id, not \(raw)")
        }
        return raw
    }

    /// The positions drawn under a request: its slice's, or the map's own.
    func positions(_ query: FormQuery, plane: SemanticMapReading.Plane) async throws -> [SIMD2<Int16>] {
        try await drawnSlice(query)?.layout.positions ?? plane.positions
    }

    /// The point nearest a point of the slice's grid, under the scope: the map's pick, among the slice's positions, as
    /// the app's hit test scans the positions on screen; the point at its place on the slice.
    func slicePick(_ query: FormQuery, for reader: SemanticMapSets.Reader = .none) async throws -> SemanticMapPickAnswer {
        guard let slice = try await drawnSlice(query) else {
            throw APIProblem.invalidParameter("from", "a slice's pick names the slice's poles")
        }
        let target = SIMD2<Float>(Float(try SemanticMapReading.number(query, "x")), Float(try SemanticMapReading.number(query, "y")))
        let tolerance = Float(try SemanticMapReading.number(query, "tolerance", positive: true))
        let mask = try await reading.mask(query, for: reader)
        let plane = try await reading.plane()
        let positions = slice.layout.positions
        let hit = try await Blocking.run {
            SemanticMapPicking.hit(nearGrid: target, tolerance: tolerance, positions: positions, scopeMask: mask.mask?.flags)
        }
        guard let hit else { return SemanticMapPickAnswer(point: nil) }
        guard let document = plane.index.document(at: hit.row) else {
            throw SemanticMapFiles.malformed("row \(hit.row) has a placement but no document id")
        }
        let selection = SemanticMapPicking.Selection(
            row: hit.row, volumeID: document.volumeID, documentID: document.documentID, position: hit.position,
            regionName: SemanticMapPicking.regionName(ofRow: hit.row, map: plane.map.vectors, clusters: plane.clusters),
            isDownloaded: await reading.served().contains(document.volumeID))
        return SemanticMapPickAnswer(point: try await reading.point(selection, plane: plane))
    }

    // MARK: The frame

    /// The camera that frames a scope's documents in the layout drawn, as the app's `payOwedScopeFrame` makes it: the
    /// kit's (`SemanticMapFraming.camera`) over the slice's positions or the map's, with that layout's half-extent as its
    /// widest (`layoutExtent`), or none.
    func frame(_ query: FormQuery, for reader: SemanticMapSets.Reader = .none) async throws -> SemanticMapFrameAnswer {
        let mask = try await reading.mask(query, for: reader)
        let plane = try await reading.plane()
        let slice = try await drawnSlice(query)
        guard let flags = mask.mask?.flags else { return SemanticMapFrameAnswer(camera: nil) }
        let positions = slice?.layout.positions ?? plane.positions
        let whole = Float(slice == nil ? plane.map.vectors.gridExtent : SemanticAxis.sliceExtent)
        let camera = try await Blocking.run {
            SemanticMapFraming.camera(positions: positions, scopeFlags: flags, wholeExtent: whole)
        }
        return SemanticMapFrameAnswer(camera: camera.map {
            .init(x: Double($0.centre.x), y: Double($0.centre.y), halfExtent: Double($0.halfExtent))
        })
    }

    // MARK: The lasso and the region

    /// What a lasso encloses, as the app's `finishLasso` resolves it: the rows inside the path, in the map's own
    /// coordinates, among the positions drawn and under the scope, at the capture's 15,000 with every one counted; then the
    /// kit's capture of them. A path of fewer than three points draws no card, as the app's lasso closes none.
    func lasso(_ polygon: [SIMD2<Float>], query: FormQuery, for reader: SemanticMapSets.Reader = .none) async throws
        -> (capture: SemanticMapPicking.LassoResult?, scope: SemanticMapReading.Mask) {
        let mask = try await reading.mask(query, for: reader)
        let plane = try await reading.plane()
        let positions = try await positions(query, plane: plane)
        guard polygon.count >= 3 else { return (nil, mask) }
        let capture = try await Blocking.run { () -> SemanticMapPicking.LassoResult? in
            let found = SemanticMapPicking.rows(insideGrid: polygon, positions: positions,
                                                limit: SemanticMapPicking.corpusCaptureLimit, scopeMask: mask.mask?.flags)
            return SemanticMapCapture.lasso(rows: found.rows, total: found.total, isScoped: mask.mask != nil,
                                            map: plane.map.vectors, index: plane.index, clusters: plane.clusters)
        }
        return (capture, mask)
    }

    func lassoAnswer(_ polygon: [SIMD2<Float>], query: FormQuery, for reader: SemanticMapSets.Reader = .none) async throws
        -> SemanticMapLassoAnswer {
        let (capture, scope) = try await lasso(polygon, query: query, for: reader)
        let served = try await provider.servedIfReady()
        defer { withExtendedLifetime(served) {} }
        return SemanticMapLassoAnswer(
            capture: capture.map { capture in
                .init(total: capture.total, kept: capture.documentKeys.count, stopsIn: reading.stopsIn(capture),
                      regionNames: capture.regionNames,
                      coverage: served.map {
                          CorpusCoverage(WorkingCorpusResolver(indexedVolumeIds: $0.indexedVolumeIds).resolve(documentKeys: capture.documentKeys))
                      })
            },
            scoped: scope.mask != nil)
    }

    /// A region's capture under the scope, as the app's card saves it (`regionCapture()`).
    func region(_ id: Int, layout: String?, query: FormQuery, for reader: SemanticMapSets.Reader = .none) async throws
        -> (capture: SemanticMapPicking.LassoResult, scope: SemanticMapReading.Mask) {
        let plane = try await reading.plane()
        if let layout, layout != plane.map.index.layoutIdentity {
            throw APIProblem(.conflict, code: "LAYOUT_CHANGED",
                             detail: "Region \(id) was named in another layout of the map; this server's is \(plane.map.index.layoutIdentity).")
        }
        guard let cluster = plane.clusters.first(where: { $0.id == id }) else {
            throw APIProblem(.notFound, code: "REGION_NOT_FOUND", detail: "The map has no region \(id).")
        }
        let mask = try await reading.mask(query, for: reader)
        let capture = try await Blocking.run {
            SemanticMapCapture.region(cluster, map: plane.map.vectors, index: plane.index, scopeMask: mask.mask?.flags)
        }
        return (capture, mask)
    }

    /// A capture saved as the app's `saveWorkingCorpus` saves it: named by its regions at `time` in `timeZone`
    /// (`corpusName`, `stamp`), with no query, described by its scope, "from the documents tagged “Berlin crisis”"
    /// (`sourceDescription(scope:locale:)`), for the served index as it is now. One that holds nothing is refused, as the
    /// app's card offers no Save for it.
    func corpus(_ capture: SemanticMapPicking.LassoResult?, scope: SemanticMapReading.Mask, at time: Date, in timeZone: TimeZone)
        async throws -> (corpus: WorkingCorpusExport, served: ServedIndex?) {
        guard let capture, !capture.documentKeys.isEmpty else {
            throw APIProblem(.badRequest, code: "NOTHING_TO_CAPTURE", detail: "The selection holds no documents to save as a working corpus.")
        }
        let name = SemanticMapCapture.corpusName(
            regionNames: capture.regionNames,
            stamp: SemanticMapCapture.stamp(for: time, locale: SearchItem.locale, timeZone: timeZone))
        let served = try await provider.servedIfReady()
        // No query produced the set, and none could make it again, so it records none (`sourceQuery: nil`).
        let corpus = WorkingCorpusExport(
            id: UUID(), name: name, documentKeys: capture.documentKeys, capturedAt: time, sourceQuery: nil,
            sourceDescription: SemanticMapCapture.sourceDescription(scope: scope.plateScope, locale: SearchItem.locale),
            indexedVolumeCountAtCapture: served?.indexedVolumeIds.count ?? 0,
            wasTruncatedAtCapture: capture.isTruncated, totalMatchCountAtCapture: capture.total,
            createdAt: time, lastModified: time)
        return (corpus, served)
    }

    // MARK: Nearest in meaning

    /// The ten documents nearest in meaning to a document of the map, as the app's point card asks the related documents'
    /// semantic generator for them (`findNeighbours`): unscoped, with no year, from the volumes the server serves, scored
    /// against their match files; and where there are none, why (`SemanticMapNearest.absence`).
    func nearest(_ key: String) async throws -> SemanticMapNearestAnswer {
        guard let parts = SemanticMapReveal.documentKey(key) else {
            throw APIProblem.invalidParameter("document", "names a document as volumeId/documentId, not \(key)")
        }
        let plane = try await reading.plane()
        guard plane.index.row(documentID: parts.documentID, volumeID: parts.volumeID) != nil else {
            throw APIProblem(.notFound, code: "NOT_ON_MAP", detail: "\(key) has no place on the map.")
        }
        let anchor = DocumentKey(volumeId: parts.volumeID, documentId: parts.documentID)
        guard let served = try await provider.servedIfReady() else {
            return SemanticMapNearestAnswer(document: key, neighbours: [], empty: "noIndex")
        }
        defer { withExtendedLifetime(served) {} }
        guard case .success(let bundle) = await vectors.bundle() else {
            throw APIProblem(.serviceUnavailable, code: "SEMANTIC_UNAVAILABLE",
                             detail: serverCouldNotRead("its match files", so: "it can’t find the nearest documents"))
        }
        let (pool, missing) = try await Self.candidates(anchor, bundle: bundle, shards: vectors, served: served)
        let neighbours = pool.candidates.map { candidate in
            SemanticMapNearestAnswer.Neighbour(
                volumeId: candidate.key.volumeId, documentId: candidate.key.documentId,
                title: candidate.record.header.isEmpty
                    ? reading.headline(volumeId: candidate.key.volumeId, documentId: candidate.key.documentId)
                    : candidate.record.header,
                score: candidate.strength, percent: Int((candidate.strength * 100).rounded()))
        }
        let empty: String? = !neighbours.isEmpty ? nil
            : served.indexedVolumeIds.isEmpty ? "noIndex"
            : missing.isEmpty ? nil : "noShard"
        return SemanticMapNearestAnswer(document: key, neighbours: neighbours, empty: empty)
    }

    /// How many neighbours the card lists (`nearestCount`).
    static let nearestCount = 10

    /// The semantic source's candidates over the server's vectors (`ServedSemantics`), and the volumes whose shard it
    /// asked for and the server did not hold.
    @MainActor
    static func candidates(_ anchor: DocumentKey, bundle: SemanticBundle, shards: any SemanticShardSource, served: ServedIndex)
        async throws -> (pool: GeneratedPool, missing: [String]) {
        let semantic = ServedSemantics(bundle: bundle, shards: shards, served: served)
        // Unscoped, as the app's card asks: a map's scope narrows what is drawn, not what a document is nearest to.
        let pool = try await semantic.source.candidates(for: anchor, anchorYear: nil, limit: nearestCount, scopeVolumeIds: nil)
        return (pool, semantic.missingShards)
    }

    // MARK: The export

    /// A lens a request names to state in the method block: the drawn one, Regions by default.
    func lens(_ query: FormQuery) throws -> SemanticMapLens {
        let lens = try query.choice("lens", among: SemanticMapLens.allCases) ?? .cluster
        guard reading.availableLenses.contains(lens) else {
            throw APIProblem(.notFound, code: "LENS_UNAVAILABLE",
                             detail: "This server's source-provenance aggregate has no table by volume, so the \(lens.displayName(for: .server)) lens cannot be drawn.")
        }
        return lens
    }

    /// The regions' table under the scope and its method block, as the app's `exportRegionsCSV` writes them: every region
    /// with a document in the scope, counted in it, its eras too (`listedClusters`), and the statement over the volumes
    /// the server serves, which ends with a set's own line where the scope is one (L77).
    func regions(_ query: FormQuery, lens: SemanticMapLens, for reader: SemanticMapSets.Reader = .none) async throws
        -> (table: ChartInspectorData, provenance: AnalyticsProvenance) {
        let mask = try await reading.mask(query, for: reader)
        let plane = try await reading.plane()
        let served = await reading.served()
        let table = SemanticMapExport.regionsTable(clusters: SemanticMapLabelLayout.listedClusters(plane.clusters, scope: mask.mask))
        let provenance = SemanticMapExport.provenance(
            index: plane.map.index, scopeLabel: mask.mask == nil ? nil : mask.label,
            scopedDocumentCount: mask.mask?.documentCount, lens: lens, indexedVolumeCount: served.count,
            // L77: a set's scope says in the file what its caption says on screen; L97: and so does a term's.
            scopeDescription: mask.exportSentence, place: .server, locale: SearchItem.locale)
        return (table, provenance)
    }

    /// The figure's caption band and names, as the app's `exportMapFigure` makes them: the plate's rectangle, the names
    /// laid out for it from the camera on screen, none on a slice, and the kit's short plate (row Copy-3), a slice's own
    /// (row Copy-5), with the scope's sentence, the plate's sentence that a small scope's documents are drawn as markers
    /// (L81), and its pointer to the method, which the CSV and the image's metadata hold (decision 633): the figure's
    /// title, the frame (`FigureFrame`), which says how much of the map and of the scope the figure shows, a set's own
    /// line (L77), the slice's sentence and the markers' caveat, where the figure shows any marker. The band
    /// printed the method block from S32a until S37a, when the web's figures came to write the method into their files
    /// (FRUS-Explorer#2191).
    func figure(_ query: FormQuery, lens: SemanticMapLens, camera: SemanticMapCamera, timeZone: TimeZone,
                for reader: SemanticMapSets.Reader = .none) async throws -> SemanticMapFigure {
        let mask = try await reading.mask(query, for: reader)
        let plane = try await reading.plane()
        let slice = try await drawnSlice(query)
        let served = await reading.served()
        // What the figure shows, counted over the layout it draws: the slice's, or the map's own.
        let positions = slice?.layout.positions ?? plane.positions
        let flags = mask.mask?.flags
        let size = CGSize(width: Self.plateWidth, height: Self.plateHeight)
        let labels = slice == nil
            ? SemanticMapLabelLayout.labels(for: SemanticMapLabelLayout.labelledClusters(plane.clusters, scope: mask.mask),
                                            camera: camera, size: size)
            : []
        let named = labels.count
        let frame = try await Blocking.run {
            SemanticMapExport.FigureFrame(camera: camera, size: size, labelledRegionCount: named, positions: positions, scopeFlags: flags)
        }
        let now = Date()
        var provenance = SemanticMapExport.provenance(
            index: plane.map.index, scopeLabel: mask.mask == nil ? nil : mask.label,
            scopedDocumentCount: mask.mask?.documentCount, lens: lens, indexedVolumeCount: served.count,
            figureTitle: Self.figureTitle,
            // Row Copy-5: the slice's two volumes, each by its short citation as the catalogue gives it (row 1.1's copy
            // pass, answer 382), as `exportMapFigure` names them; the kit writes the slice's plate and its method's lead.
            slice: slice.map { sliceNames(from: $0.from, to: $0.to) },
            sliceScale: slice?.layout.scale,
            frame: frame,
            scopeDescription: mask.exportSentence, plateScope: mask.plateScope, place: .server, locale: SearchItem.locale)
        // L81: a small scope's markers are drawn larger than the map's points, and the figure says so, in the method and on
        // its short plate, after the scope's sentence (row Copy-3), where the figure shows any of them (row L126). The
        // browser draws the rows the scope's answer gave it, the kit's rule over the same mask, so the count is the figure's.
        let marked = SemanticMapMarkers.explainedCount(SemanticMapMarkers.rows(scopeFlags: flags ?? []).count, in: frame)
        if let markers = SemanticMapMarkers.figureCaveat(markedDocumentCount: marked, locale: SearchItem.locale) {
            provenance.extraCaveats.append(markers)
        }
        if let markers = SemanticMapMarkers.plateSentence(markedDocumentCount: marked) {
            provenance.plate?.scope.append(markers)
        }
        return SemanticMapFigure(
            plate: AnalyticsPlate(provenance, host: CorpusAnalyticsRoutes.host(timeZone: timeZone), date: now),
            width: Int(Self.plateWidth), height: Int(Self.plateHeight),
            labels: labels.map {
                .init(id: $0.id, text: $0.text, x: Double($0.position.x), y: Double($0.position.y), documentCount: $0.documentCount)
            })
    }

    /// The plate's rectangle (`exportMapFigure`'s `mapPoints`): the figure's width, 1,200 points, less its margins, by 900.
    static let plateWidth: CGFloat = 1_200 - 56
    static let plateHeight: CGFloat = 900
    /// The figure's title (`semanticMap.export.figureTitle`).
    static let figureTitle = "Semantic map"
}

// MARK: - The routes

enum SemanticMapToolsRoutes {
    /// A scope as the reading takes one (`SemanticMapReadingRoutes.scopeParameters`), one of the reader's sets among them.
    static let scopeParameters = SemanticMapReadingRoutes.scopeParameters
    static let sliceParameters: Set<String> = ["from", "to"]
    /// The most points a lasso's path may hold: a stroke thinned at the app's four points, twice around a wide window.
    static let polygonLimit = 2_000
    /// The largest lasso's body, in bytes.
    static let bodyLimit = 64 * 1_024

    struct Lasso: Decodable {
        let polygon: [[Double]]
    }

    struct LassoSave: Decodable {
        let polygon: [[Double]]
        /// The reader's time zone, an IANA name, in which the corpus's name says when it was saved.
        let timeZone: String?
    }

    struct RegionSave: Decodable {
        let region: Int
        let layout: String?
        let timeZone: String?
    }

    /// The tools over the map's reading, and the two saves where the server keeps user data; a scope that is one of the
    /// reader's sets is read for the user a request acts for (`users`).
    static func add(to router: Router<APIRequestContext>, reading: SemanticMapReading, vectors: SemanticVectors,
                    provider: ServedIndexProvider, resources: ServerResources, userData: UserDataServices?,
                    users: SearchUsers) {
        let tools = SemanticMapTools(reading: reading, vectors: vectors, provider: provider, resources: resources)
        /// Whom a request reads a set it names for, or no one for one that names none.
        @Sendable func reader(_ request: Request, _ context: APIRequestContext, _ query: FormQuery) async throws -> SemanticMapSets.Reader {
            try await SemanticMapSets.reader(for: request, context: context, users: users, naming: query)
        }
        router.post("/api/v1/semantic/map/lasso") { request, context -> SemanticMapLassoAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters.union(sliceParameters))
            let body = try await JSONBody.decode(Lasso.self, from: request, fields: ["polygon"], limit: bodyLimit)
            return try await tools.lassoAnswer(try polygon(body.polygon), query: query, for: try await reader(request, context, query))
        }
        router.get("/api/v1/semantic/map/slice") { request, _ -> SemanticMapSliceAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(sliceParameters)
            let (from, to) = try poles(query)
            return try await tools.slice(from: from, to: to)
        }
        router.get("/api/v1/semantic/map/slice/points") { request, _ -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(sliceParameters)
            let (from, to) = try poles(query)
            guard case .slice(let slice) = try await tools.poles(from: from, to: to) else {
                throw APIProblem(.notFound, code: "NO_SLICE", detail: "\(from) and \(to) draw no slice.")
            }
            return SemanticMapRoutes.answer(request, slice.points.body, tag: slice.points.tag, type: "application/octet-stream")
        }
        router.get("/api/v1/semantic/map/slice/pick") { request, context -> SemanticMapPickAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters.union(sliceParameters).union(["x", "y", "tolerance"]))
            return try await tools.slicePick(query, for: try await reader(request, context, query))
        }
        router.get("/api/v1/semantic/map/frame") { request, context -> SemanticMapFrameAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters.union(sliceParameters))
            return try await tools.frame(query, for: try await reader(request, context, query))
        }
        router.get("/api/v1/semantic/map/nearest") { request, _ -> SemanticMapNearestAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(["document"])
            guard let key = try query.single("document") else {
                throw APIProblem.invalidParameter("document", "names the document whose neighbours are asked for")
            }
            return try await tools.nearest(key)
        }
        router.get("/api/v1/semantic/map/export") { request, context -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters.union(["lens", "timeZone"]))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let (table, provenance) = try await tools.regions(query, lens: try await tools.lens(query),
                                                              for: try await reader(request, context, query))
            let csv = table.provenancedCSV(provenance, for: CorpusAnalyticsRoutes.host(timeZone: timeZone))
            return AnalyticsFigures.csv(csv, name: CorpusAnalyticsRoutes.filenameStem(title: provenance.figureTitle, date: provenance.exportDate, timeZone: timeZone))
        }
        router.get("/api/v1/semantic/map/plate") { request, context -> SemanticMapFigure in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters.union(sliceParameters).union(["lens", "x", "y", "halfExtent", "timeZone"]))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let camera = SemanticMapCamera(
                centre: SIMD2<Float>(Float(try SemanticMapReading.number(query, "x")), Float(try SemanticMapReading.number(query, "y"))),
                halfExtent: Float(try SemanticMapReading.number(query, "halfExtent", positive: true)))
            return try await tools.figure(query, lens: try await tools.lens(query), camera: camera, timeZone: timeZone,
                                          for: try await reader(request, context, query))
        }

        guard let services = userData else { return }
        // Under the person's own space and a team's (PLAN's S38c).
        for me in SpaceGroups.groups(router, services: services) {
            me.post("working-corpora/lasso") { request, context -> EditedResponse<WorkingCorpus> in
                let query = try FormQuery(request.uri.query)
                try query.refuseUnknown(scopeParameters.union(sliceParameters))
                let access = try context.requireAccess()
                let body = try await JSONBody.decode(LassoSave.self, from: request, fields: ["polygon", "timeZone"], limit: bodyLimit)
                let timeZone = try CollectionExportRoutes.zone(body.timeZone, field: "timeZone")
                let (capture, scope) = try await tools.lasso(try polygon(body.polygon), query: query,
                                                             for: SemanticMapSets.Reader(space: access.space, services: services))
                let (corpus, served) = try await tools.corpus(capture, scope: scope, at: UserStoreDate.rounded(services.now()), in: timeZone)
                return try await saved(corpus, served: served, for: access, services: services, context: context)
            }
            me.post("working-corpora/region") { request, context -> EditedResponse<WorkingCorpus> in
                let query = try FormQuery(request.uri.query)
                try query.refuseUnknown(scopeParameters)
                let access = try context.requireAccess()
                let body = try await JSONBody.decode(RegionSave.self, from: request, fields: ["region", "layout", "timeZone"])
                let timeZone = try CollectionExportRoutes.zone(body.timeZone, field: "timeZone")
                let (capture, scope) = try await tools.region(body.region, layout: body.layout, query: query,
                                                              for: SemanticMapSets.Reader(space: access.space, services: services))
                let (corpus, served) = try await tools.corpus(capture, scope: scope, at: UserStoreDate.rounded(services.now()), in: timeZone)
                return try await saved(corpus, served: served, for: access, services: services, context: context)
            }
        }
    }

    /// A corpus written as the import writes a Mac's (`MacImport.corpus`), as Browse's clusters save one, and answered
    /// with 201 and its address.
    static func saved(_ corpus: WorkingCorpusExport, served: ServedIndex?, for access: SpaceAccess, services: UserDataServices,
                      context: APIRequestContext) async throws -> EditedResponse<WorkingCorpus> {
        defer { withExtendedLifetime(served) {} }
        let edit = access.making(at: services.now())
        let version = try await Blocking.run {
            try services.store.addSearchSet(.workingCorpora, MacImport.corpus(corpus).values, for: access.space.id, by: edit)
        }
        let location = access.location("working-corpora/\(corpus.id.uuidString)", context)
        return EditedResponse(status: .created, headers: [.location: location],
                              response: WorkingCorpus(corpus, served: served, version: version))
    }

    /// A slice's two poles, both named.
    static func poles(_ query: FormQuery) throws -> (from: String, to: String) {
        guard let from = try SemanticMapTools.pole(query, "from") else { throw APIProblem.invalidParameter("from", "names the slice's low end") }
        guard let to = try SemanticMapTools.pole(query, "to") else { throw APIProblem.invalidParameter("to", "names the slice's high end") }
        return (from, to)
    }

    /// A lasso's path in the map's own coordinates, each point two finite numbers, at most `polygonLimit` of them.
    static func polygon(_ raw: [[Double]]) throws -> [SIMD2<Float>] {
        guard raw.count <= polygonLimit else {
            throw APIProblem.invalidParameter("polygon", "a lasso's path holds at most \(polygonLimit) points, not \(raw.count)")
        }
        return try raw.map { pair in
            guard pair.count == 2, pair.allSatisfy({ $0.isFinite && abs($0) <= 1e7 }) else {
                throw APIProblem.invalidParameter("polygon", "each point is two finite numbers on the map's grid")
            }
            return SIMD2<Float>(Float(pair[0]), Float(pair[1]))
        }
    }
}
