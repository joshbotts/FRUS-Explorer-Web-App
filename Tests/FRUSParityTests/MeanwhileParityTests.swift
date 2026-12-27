// The reader's Meanwhile (PLAN's S42b), the app's Research rail's tile of the name (FRUS-Explorer#2276), held to the app's
// source at the pin, line beside line: the days it opens Chronology on (`ChronologyAroundDocument`), what it opens or why it
// opens nothing (`RailWeek`), its words, the web's own where the app's asks its reader to index, and its place among the
// tiles; and, over the fixtures' index, that each document's week is the app's of the days the kit's index gives it.

import FRUSCoreKit
import FRUSLightTestSupport
import Foundation
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct MeanwhileParityTests {
    static let rule = "Chronology/ChronologyAroundDocument.swift"
    static let rail = "DocumentView/ResearchRailView.swift"
    static let week = "Sources/FRUSLightAPI/DocumentWeek.swift"
    static let catalog = "Sources/FRUSLightAPI/Catalog.swift"
    static let tile = "web:reader/WeekTile.tsx"

    @Test func theWeekIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.rule, #"static let marginDays: Int32 = 7"#, Self.week, #"static let marginDays: Int32 = 7"#),
            (Self.rule, #"guard let first = SeriesSelection.dayNumber(fromISO: firstISO) else { return nil }"#,
             Self.week, #"guard let first = SeriesSelection.dayNumber(fromISO: firstISO) else { return .none(.undated) }"#),
            (Self.rule, #"let last = lastISO.flatMap(SeriesSelection.dayNumber(fromISO:)) ?? first"#,
             Self.week, #"let last = lastISO.flatMap(SeriesSelection.dayNumber(fromISO:)) ?? first"#),
            (Self.rule, #"let days = SeriesSelection.isoDays((min(first, last) - marginDays)...(max(first, last) + marginDays))"#,
             Self.week, #"let days = SeriesSelection.isoDays((min(first, last) - marginDays)...(max(first, last) + marginDays))"#),
            (Self.rule, #"return ChronologyParameters(startDay: days.start, endDay: days.end)"#,
             Self.week, #"return DocumentWeek(from: days.start, to: days.end)"#),
            // A volume the index doesn't hold has no dates in it, and a document it dates nowhere none either.
            (Self.rail, #"week = days.map { .days($0) } ?? .undated"#,
             Self.catalog, #"week: date.map { .around(firstISO: $0.dateISO, lastISO: $0.dateISOMax) } ?? .none(.undated))"#),
            (Self.rail, #"guard appState.isVolumeIndexed(entry.volumeId), let pipeline = appState.indexingPipeline else { week = .unindexed return }"#,
             Self.catalog, #"if (served.corpus.documentsByVolume[volumeId] ?? 0) > 0 { detail.week = .none(.undated) }"#),
            // A press before the index has answered isn't lost.
            (Self.rail, #"if week == .loading { await loadWeek() } guard let days = week.range else { return }"#,
             Self.tile, #"const answer = await client.fetchQuery(missing ? { ...query, staleTime: 0 } : query).catch((error: unknown) => errorMessage(error));"#),
        ])
    }

    @Test func theTilesWordsAndPlaceAreTheApps() throws {
        let rail = try SearchSetParityTests.app(Self.rail)
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let words = try NoteViewParityTests.block("chronology", of: copy)
        for (key, text, line) in [
            ("researchRail.tile.week", "Meanwhile", "label: 'Meanwhile',"),
            ("researchRail.tile.week.help", "Show the documents dated within a week of this one, in Chronology",
             "help: 'Show the documents dated within a week of this one, in Chronology',"),
            ("researchRail.tile.week.undated", "This document has no date, so there’s no week to show",
             "undated: 'This document has no date, so there’s no week to show',"),
            // The app asks its reader to index the volume, which a reader here can't.
            ("researchRail.tile.week.unindexed", "Index this volume to see what else was happening that week",
             "unindexed: 'This server hasn’t indexed this volume, so there’s no week to show',"),
        ] {
            #expect(NoteViewParityTests.writes(rail, key, text), "the app writes \(key)")
            #expect(words.contains(line), "copy.ts holds \(line)")
        }
        // The grid's order, less Share, which the web's reader has no tile for.
        #expect(rail.contains("[cite, wordCloud, sources, graph, related, semanticMap, week, share]"))
        let reader = try SearchSetParityTests.web("reader/ReaderScreen.tsx")
        let tiles = ["{copy.reader.cite}", "{copy.wordCloud.tile}", "{copy.sources.tile}", "{copy.graph.tile}", "{copy.related.tile}",
                     "<OnTheMap ", "<WeekTile "].compactMap { reader.range(of: $0)?.lowerBound }
        #expect(tiles.count == 7 && tiles == tiles.sorted())
    }

    /// Over the fixtures' index: d1's week is the one the app's own suite names, and each document of the volume has the week
    /// of the days the kit's index gives it, or none where it gives it no date.
    @Test func everyDocumentsWeekIsTheAppsOfTheIndexsDays() async throws {
        let volume = "frus1961-63v06"
        let pipeline = try await FixtureIndex.value().index.pipeline
        let order = try await pipeline.readingSequence(forVolume: volume).map(\.documentId)
        let dates = try await pipeline.dateMetadataByDocumentKey(order.map { (volumeId: volume, documentId: $0) })
        let weeks = try await ServedFixture.run { client, _ in
            var weeks: [String: DocumentWeek] = [:]
            for id in order {
                weeks[id] = try ServedFixture.decode(DocumentDetail.self, try await client.execute(
                    uri: "/api/v1/volumes/\(volume)/documents/\(id)", method: .get)).week
            }
            return weeks
        }
        #expect(weeks["d1"] == DocumentWeek(from: "1960-11-02", to: "1960-11-16"))
        var spans = 0
        for id in order {
            guard let date = dates["\(volume)/\(id)"] else {
                #expect(weeks[id] == DocumentWeek(missing: .undated), "\(id)")
                continue
            }
            #expect(weeks[id] == .around(firstISO: date.dateISO, lastISO: date.dateISOMax) && weeks[id]?.from != nil, "\(id)")
            if let last = date.dateISOMax, last != date.dateISO { spans += 1 }
        }
        let undated = order.filter { weeks[$0]?.missing == .undated }
        #expect(dates.count > 50 && !undated.isEmpty)
        print("the reader's Meanwhile over \(volume): \(dates.count) dated documents, \(spans) to a span, and \(undated.count) with no date, \(undated.joined(separator: " "))")
    }
}
