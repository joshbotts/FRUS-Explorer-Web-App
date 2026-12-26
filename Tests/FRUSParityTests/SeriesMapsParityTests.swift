// Series Maps (PLAN's S34d) through the API, held to the kits' own reading of the same files, apart from the server: the
// bundled series maps through SemanticVectorsKit's `SeriesBundledMaps`, the map, its lenses and its scopes as
// `SemanticMapReadingParityTests` reads them, and the three fixture volumes as the server's, whose index it imports. The
// headers' lines; under each scope, a president's term among them, and two lenses each, the Timeline's rows, their
// labels, marks, band and years, the line under it and its table, and the strips' counts, each column's height the
// raster's; a day by its name, a step either way from it and a click's day by its column and reach, each with its card;
// the Timeline's CSV and its figure's plate; and Kennedy's term, which holds 10,376 documents in 31 volumes.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import SemanticVectorsKit
import Testing

@testable import FRUSLightAPI

@Suite struct SeriesMapsParityTests {
    typealias Kit = SemanticMapReadingParityTests.Kit
    typealias Scope = SemanticMapReadingParityTests.Scope

    static let served = SemanticMapReadingParityTests.served

    /// Each row's slot under `lens`, as the map colours its points: the kit's colouring over the same files.
    static func colours(_ kit: Kit, _ lens: SemanticMapLens) -> [UInt8] {
        let dominant = SemanticMapVolumes.dominantProvenance(byVolume: kit.byVolume ?? [])
        return SemanticMapColouring.indices(
            for: lens, map: kit.map.vectors, index: kit.index,
            eraForVolume: { SemanticMapVolumes.era(of: kit.catalogue[$0]) },
            isDownloaded: { served.contains($0) },
            provenanceForVolume: { dominant[$0] })
    }

    /// The chronology the app counts under a lens and a scope (`recountChronology()`).
    static func shown(_ kit: Kit, lens: SemanticMapLens, mask: SemanticMapColouring.ScopeMask?) -> SeriesChronology {
        let colours = colours(kit, lens)
        return SeriesChronology(dates: kit.series.dates, colours: colours.count == kit.series.index.rowCount ? colours : nil,
                                scope: mask?.flags)
    }

    /// The scopes the map's tests read, and Kennedy's term.
    static func scopes(_ kit: Kit) throws -> [Scope] {
        let kennedy = try #require(kit.administrations.first { $0.id == "kennedy" })
        // Bound first: passed straight to the optional parameter, `#require` would take the overload a nil passes.
        let term = try #require(SemanticMapTerm(profile: kennedy))
        return try SemanticMapReadingParityTests.scopes(kit) + [
            Scope(query: "administration=kennedy", volumes: Set(kennedy.volumes.map(\.volumeId)).intersection(kit.mapped), term: term),
        ]
    }

    @Test func kennedysTermHoldsItsDocumentsByTheirDates() async throws {
        let kit = try Kit.open()
        let kennedy = try #require(try Self.scopes(kit).last)
        let term = try #require(kennedy.term)
        #expect(SeriesMapArtifacts.isoDay(term.firstDay) == "1961-01-20" && term.endDay.map(SeriesMapArtifacts.isoDay) == "1963-11-22")
        let mask = try #require(SemanticMapReadingParityTests.mask(kit, kennedy))
        #expect(mask.documentCount == 10_376 && mask.volumeCount == 31, "\(mask.documentCount) documents in \(mask.volumeCount) volumes")
        try await ServedFixture.run { client, _ in
            let answer = try await SemanticMapReadingParityTests.json(SemanticMapScopeAnswer.self, client, "/api/v1/semantic/map/scope",
                                                                      kennedy.query)
            #expect(answer.label == "John F. Kennedy" && answer.documentCount == 10_376 && answer.volumeCount == 31)
            let summary = try #require(answer.summary)
            #expect(summary == SemanticMapColouring.scopeSummary(term: term, mask: mask, locale: SearchItem.locale))
            #expect(summary.hasPrefix(
                "In scope: the 10,376 documents on the map dated in the term, January 20, 1961, to November 22, 1963, in 31 volumes."),
                "\(summary)")
            // Its volumes are the administration's on the map, which the app's request carries beside the term.
            #expect(answer.volumeIds.map(Set.init) == kennedy.volumes)
            let flags = try await SemanticMapReadingParityTests.get(client, "/api/v1/semantic/map/scope/flags", kennedy.query)
            #expect(Array(flags.body.readableBytesView) == mask.flags)
        }
    }

    @Test func theHeadersLinesAreTheKits() async throws {
        try await ServedFixture.run { client, _ in
            let lines = try await SemanticMapReadingParityTests.json(SeriesMapsAnswer.self, client, "/api/v1/semantic/series")
            #expect(lines.chronologySource == SeriesMapsExport.chronologySource && lines.graphSource == SeriesMapsExport.graphSource)
            #expect(lines.chronologySource == "Each document is on the day the editors dated it, if that’s a single day from 1860 on.")
            #expect(lines.graphSource == "Each line joins a document to another that it cites, where the citation is a link in the published "
                + "volume. A citation printed without a link isn’t drawn.")
        }
    }

    @Test func theTimelineIsTheKits() async throws {
        let kit = try Kit.open()
        let whole = SeriesChronology(dates: kit.series.dates, colours: nil, scope: nil)
        #expect(whole.rows.map(\.decade) == Array(stride(from: 1860, through: 1990, by: 10)))
        // The owner's plate's count (copy.md): of the series, the 303,056 dated to a single day from 1860 on are drawn, on
        // a scale whose busiest day holds 81.
        #expect(whole.placed == 303_056 && whole.beforeFirstDecade == 420 && whole.span == 11_140 && whole.peakDayDocuments == 81)
        #expect(SeriesMapsExport.chronologySummary(whole, isScoped: false, locale: SearchItem.locale)
            == "The timeline draws 303,056 documents, each on the day it is dated. It leaves out 420 dated before 1860 and 11,140 dated to "
                + "a span of days, months, or years.")
        let lenses: [SemanticMapLens] = [.era, .availability, .provenance, .era, .availability, .provenance]
        try await ServedFixture.run { client, _ in
            for (scope, other) in zip(try Self.scopes(kit), lenses) {
                let mask = SemanticMapReadingParityTests.mask(kit, scope)
                for lens in [SemanticMapLens.cluster, other] {
                    let shown = Self.shown(kit, lens: lens, mask: mask)
                    let query = SemanticMapReadingParityTests.joined(scope, "lens=\(lens.rawValue)")
                    let context = "the Timeline under '\(scope.query)' by \(lens.rawValue)"
                    let answer = try await SemanticMapReadingParityTests.json(
                        SeriesTimelineAnswer.self, client, "/api/v1/semantic/series/timeline", query)
                    #expect(answer.lens == lens.rawValue && answer.isScoped == (mask != nil), "\(context)")
                    #expect(answer.summary == SeriesMapsExport.chronologySummary(shown, isScoped: mask != nil, locale: SearchItem.locale),
                            "\(context)")
                    #expect(answer.placed == shown.placed && answer.slots == 16 && answer.stripWidth == 3_653 && answer.stripHeight == 96)
                    try Self.rows(answer.rows, shown, isScoped: mask != nil, context)
                    let table = SeriesMapsExport.chronologyTable(shown, locale: SearchItem.locale)
                    #expect(answer.table.title == "The series’ chronology, by decade" && answer.table.title == table.title)
                    #expect(answer.table.columns == table.columns && answer.table.rows == table.rows.map(\.cells), "\(context)'s table")
                    let counts = try await SemanticMapReadingParityTests.get(client, "/api/v1/semantic/series/timeline/counts", query)
                    #expect(counts.headers[.eTag] == answer.countsTag, "\(context)'s counts are its answer's")
                    let expected = Self.counts(shown: shown, whole: whole, isScoped: mask != nil)
                    #expect(Array(counts.body.readableBytesView) == expected, "\(context)'s strips' counts are the kit's")
                }
            }
        }
    }

    /// The decades as the app's rows draw them (`SeriesChronologyRows`, `SeriesChronologyRaster.strip`). A decade that
    /// places none of a scope's documents says so of the scope, since its strip still draws the series' in gray.
    static func rows(_ rows: [SeriesTimelineAnswer.Row], _ shown: SeriesChronology, isScoped: Bool, _ context: String) throws {
        #expect(rows.count == shown.rows.count, "\(context)")
        #expect(!isScoped || shown.rows.contains { $0.documents == 0 }, "\(context) leaves a decade empty")
        for (row, expected) in zip(rows, shown.rows) {
            let name = SeriesMapsExport.decadeName(expected.decade)
            var labels: [String] = []
            if let month = expected.densestMonth { labels.append(SeriesMapsExport.densestMonthLabel(month, locale: SearchItem.locale)) }
            if let day = SeriesMapsExport.busiestDayLabel(days: expected.busiestDays, documents: expected.busiestDayDocuments,
                                                          locale: SearchItem.locale) {
                labels.append(day)
            }
            if labels.isEmpty { labels.append(isScoped ? "No document in scope placed in this decade" : "No document placed in this decade") }
            #expect(row.decade == expected.decade && row.name == name && row.name == "\(expected.decade)s", "\(context)")
            #expect(row.firstDay == Int(expected.firstDay) && row.dayCount == expected.dayCount && row.documents == expected.documents)
            #expect(row.labels == labels, "\(context), \(name)")
            #expect(row.accessibilityLabel == ([name + ": " + CountCopy.documents(expected.documents, locale: SearchItem.locale)] + labels)
                .joined(separator: ". "), "\(context), \(name)")
            #expect(row.busiestDays == expected.busiestDays.map(Int.init), "\(context), \(name)")
            let band = expected.densestMonth.map { month in
                [SeriesMapArtifacts.day(year: month.year, month: month.month, day: 1),
                 month.month == 12 ? SeriesMapArtifacts.day(year: month.year + 1, month: 1, day: 1)
                     : SeriesMapArtifacts.day(year: month.year, month: month.month + 1, day: 1)].map(Int.init)
            }
            #expect(row.densestMonth == band, "\(context), \(name)'s band")
            #expect(row.years == ((expected.decade + 1)..<(expected.decade + 10)).map { Int(SeriesMapArtifacts.day(year: $0, month: 1, day: 1)) })
        }
    }

    /// The strips' counts as the raster reads them: every day of the series with a document, decade by decade, its
    /// column's height and the scope's on the series' square-root scale, `barFraction(documents:peak:)` of the strip's 95
    /// pixels above its baseline at the series' busiest day, and the shown chronology's documents by slot.
    static func counts(shown: SeriesChronology, whole: SeriesChronology, isScoped: Bool) -> [UInt8] {
        let peak = whole.peakDayDocuments
        func height(_ documents: Int) -> UInt8 {
            UInt8(Int((SeriesChronology.barFraction(documents: documents, peak: peak) * 95).rounded()))
        }
        var bytes: [UInt8] = []
        func u16(_ value: Int) { bytes += [UInt8(value & 0xFF), UInt8(value >> 8)] }
        for (index, row) in whole.rows.enumerated() {
            let days = (0..<row.dayCount).filter { row.documents(onDay: $0) > 0 }
            bytes += [0, 8, 16, 24].map { UInt8((days.count >> $0) & 0xFF) }
            let shownRow = shown.rows[index]
            for day in days {
                let slots = (0..<SeriesChronology.slots).map { Int(shownRow.counts[day * SeriesChronology.slots + $0]) }
                u16(day)
                bytes.append(height(row.documents(onDay: day)))
                bytes.append(isScoped ? height(slots.reduce(0, +)) : 0)
                u16(slots.enumerated().reduce(0) { mask, slot in slot.element > 0 ? mask | (1 << slot.offset) : mask })
                for count in slots where count > 0 { u16(count) }
            }
        }
        return bytes
    }

    @Test func aDaysCardIsTheKits() async throws {
        let kit = try Kit.open()
        let whole = SeriesChronology(dates: kit.series.dates, colours: nil, scope: nil)
        let sixties = try #require(whole.rows.first { $0.decade == 1960 })
        let busiest = try #require(sixties.busiestDays.first)
        let first = Self.first(whole)
        let scopes = try Self.scopes(kit)
        try await ServedFixture.run { client, _ in
            for scope in [scopes[0], scopes[2], try #require(scopes.last)] {
                let mask = SemanticMapReadingParityTests.mask(kit, scope)
                // A day by its name; a step either way from it, over the whole series in or out of the scope; and a click
                // on the 1960s' strip at three places, the map's reach about it, and one with none.
                var asks: [(String, Int32?)] = [
                    ("day=\(SeriesMapArtifacts.isoDay(busiest))", busiest),
                    ("day=1961-01-20", SeriesSelection.dayNumber(fromISO: "1961-01-20")),
                    ("day=\(SeriesMapArtifacts.isoDay(busiest))&step=next", SeriesSelection.step(from: busiest, forward: true, in: whole)),
                    ("day=\(SeriesMapArtifacts.isoDay(busiest))&step=previous", SeriesSelection.step(from: busiest, forward: false, in: whole)),
                    // No day after the series' last: the step stays where it is.
                    ("day=1999-12-31&step=next", SeriesSelection.dayNumber(fromISO: "1999-12-31")),
                    // Three presses sent together, each the app's one step; and more presses back from the series' third
                    // day with documents than there are days before it, which stop on its first.
                    ("day=\(SeriesMapArtifacts.isoDay(busiest))&step=next&steps=3", Self.stepped(busiest, 3, forward: true, whole)),
                    ("day=\(SeriesMapArtifacts.isoDay(busiest))&step=previous&steps=3", Self.stepped(busiest, 3, forward: false, whole)),
                    ("day=\(SeriesMapArtifacts.isoDay(Self.stepped(first, 2, forward: true, whole)))&step=previous&steps=1000", first),
                ]
                for (column, reach) in [(400, 44), (1_828, 8), (3_000, 0)] {
                    asks.append(("decade=1960&column=\(column)&reach=\(reach)",
                                 SeriesSelection.nearestDay(to: SeriesSelection.day(atColumn: column, of: sixties), within: reach, in: sixties)))
                }
                for (ask, expected) in asks {
                    let answer = try await SemanticMapReadingParityTests.json(
                        SeriesDayAnswer.self, client, "/api/v1/semantic/series/timeline/day", SemanticMapReadingParityTests.joined(scope, ask))
                    let context = "the day at '\(ask)' under '\(scope.query)'"
                    #expect(answer.day == expected.map(Int.init) && answer.isScoped == (mask != nil), "\(context)")
                    guard let day = expected else { continue }
                    let documents = SeriesSelection.documents(onDay: day, dates: kit.series.dates, scope: mask?.flags)
                    #expect(answer.iso == SeriesMapArtifacts.isoDay(day) && answer.name == SeriesMapsExport.dayName(day, locale: SearchItem.locale))
                    var count = CountCopy.documents(documents.all.count, locale: SearchItem.locale) + " dated to this day"
                    if mask != nil { count += " · " + documents.inScope.count.formatted(.number.locale(SearchItem.locale)) + " in scope" }
                    #expect(answer.count == count, "\(context)")
                    #expect(answer.inScope == documents.inScope.compactMap { Self.document(kit, $0) }, "\(context)'s documents in scope")
                    #expect(answer.others == documents.others.compactMap { Self.document(kit, $0) }, "\(context)'s others")
                    // Fewer of the served documents than Chronology loads at once overlap the window: the whole window.
                    let window = SeriesSelection.isoDays(SeriesSelection.wholeChronologyWindow(around: day))
                    #expect(answer.chronologyFrom == window.start && answer.chronologyTo == window.end, "\(context)'s Chronology")
                }
            }
        }
    }

    /// `day` stepped `count` times by the kit's one step, as the app's buttons step it, stopping where none is left.
    static func stepped(_ day: Int32, _ count: Int, forward: Bool, _ whole: SeriesChronology) -> Int32 {
        var at = day
        for _ in 0..<count {
            guard let next = SeriesSelection.step(from: at, forward: forward, in: whole) else { break }
            at = next
        }
        return at
    }

    /// The series' first day with documents.
    static func first(_ whole: SeriesChronology) -> Int32 {
        stepped(SeriesSelection.dayNumber(fromISO: "1859-12-31") ?? 0, 1, forward: true, whole)
    }

    /// A day's document as the card's row names it (`seriesCardDocument(row:)`): its volume's topic and tag apart, its
    /// headline, and whether this server serves its volume.
    static func document(_ kit: Kit, _ row: Int) -> SeriesDayAnswer.Document? {
        guard let key = kit.index.document(at: row) else { return nil }
        let entry = kit.catalogue[key.volumeID]
        let parts = entry.map {
            VolumeLabels.distilledVolumeLabelParts(volumeId: $0.volumeId, subseries: $0.subseries, title: $0.displayTitle)
        }
        return SeriesDayAnswer.Document(
            volumeId: key.volumeID, documentId: key.documentID,
            topic: parts.map { $0.topic.split(whereSeparator: \.isWhitespace).joined(separator: " ") } ?? "",
            tag: parts?.tag ?? key.volumeID,
            headline: SeriesMapsExport.documentName(volumeTitle: entry?.displayTitle, volumeID: key.volumeID, documentID: key.documentID),
            served: served.contains(key.volumeID))
    }

    @Test func theTimelinesCSVAndFigureAreTheKits() async throws {
        let kit = try Kit.open()
        let zone = "America/New_York"
        let timeZone = try #require(TimeZone(identifier: zone))
        let host = SemanticMapToolsParityTests.host(timeZone)
        let scopes = try Self.scopes(kit)
        try await ServedFixture.run { client, _ in
            for (scope, lens) in [(scopes[0], SemanticMapLens.era), (scopes[2], .provenance), (try #require(scopes.last), .availability)] {
                let mask = SemanticMapReadingParityTests.mask(kit, scope)
                let shown = Self.shown(kit, lens: lens, mask: mask)
                let label = try await SemanticMapReadingParityTests.json(
                    SemanticMapScopeAnswer.self, client, "/api/v1/semantic/map/scope", scope.query).label
                let profiles = kit.administrations
                func provenance(_ moment: Date, figureTitle: String? = nil) -> AnalyticsProvenance {
                    var provenance = SeriesMapsExport.chronologyProvenance(
                        index: kit.series.index, chronology: shown, scopeLabel: mask == nil ? nil : label,
                        scopedDocumentCount: mask?.documentCount, lens: SemanticMapReading.lens(lens).name,
                        scopeDescription: scope.term.flatMap { term in
                            mask.map { SemanticMapColouring.scopeSummary(term: term, mask: $0, locale: SearchItem.locale) }
                        },
                        figureTitle: figureTitle, coloringLens: lens,
                        plateScope: mask.map { mask in
                            scope.term.map { .term($0, successor: SemanticMapPlateScope.successor(of: $0.administrationID, in: profiles)) }
                                ?? .volumes(name: label, volumeCount: mask.volumeCount)
                        },
                        place: .server, locale: SearchItem.locale)
                    provenance.exportDate = moment
                    return provenance
                }
                let query = SemanticMapReadingParityTests.joined(scope, "lens=\(lens.rawValue)&timeZone=\(zone)")
                let before = Date()
                let response = try await SemanticMapReadingParityTests.get(client, "/api/v1/semantic/series/timeline/export", query)
                let figure = try await SemanticMapReadingParityTests.json(
                    SeriesTimelineFigure.self, client, "/api/v1/semantic/series/timeline/plate", query)
                let after = Date()
                let table = SeriesMapsExport.chronologyTable(shown, locale: SearchItem.locale)
                let written = String(buffer: response.body)
                #expect([before, after].contains { written == table.provenancedCSV(provenance($0), for: host) },
                        "the Timeline's CSV under '\(scope.query)' by \(lens.rawValue)")
                #expect(response.headers[.contentType] == "text/csv; charset=utf-8")
                #expect((response.headers[.contentDisposition] ?? "").hasPrefix("attachment; filename=\"FRUS-Analytics-The-series-chronology-"))
                if scope.term != nil {
                    #expect(written.contains("In scope: the 10,376 documents on the map dated in the term"), "the term's line in its file")
                }
                // Of the server that holds the volumes, not of a device a reader downloads them to.
                #expect(written.contains("They are drawn whether or not a volume is on this server.") && !written.contains("downloaded"))
                // The figure (`exportChronologyFigure`): the rows' rectangle and the kit's short plate.
                #expect(figure.width == 1_144 && figure.height == shown.rows.count * 88 + 8 + 24)
                let made = [before, after].first {
                    figure.plate == AnalyticsPlate(provenance($0, figureTitle: "The series’ chronology"), host: host, date: $0)
                }
                #expect(made != nil, "the figure's plate under '\(scope.query)' by \(lens.rawValue)")
                #expect(figure.plate.lines.first?.text == "The series’ chronology")
                #expect(figure.plate.fileName.hasPrefix("FRUS-Analytics-The-series-chronology-"))
            }
        }
    }
}
