// Check 8's year, the one rule both of the app's views and the export read since FRUS-Explorer#2025 (for #1976): the
// API's year is held to the export's, and any other is the server's difference, however the dateline reads, before the
// records are compared; a server that resolves otherwise differs too. Until #2025 the two read different years, and
// the full corpus's run (PLAN's S25b) held such records apart by rules S32a's pin move took out. Each answer is the
// route's own, built from the kit's resolution over the server's bundled files, with no index, so that its year is the
// dateline's.

import FRUSCoreKit
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Testing

@testable import FRUSLightAPI

@Suite struct SourceExplorerYearRuleTests {
    /// The route's answer for a document `documentId` of frus1953 with `note` and `dateline`, as JSON.
    static func answer(_ note: String, dateline: String, documentId: String = "d1",
                       resources: ServerResources) async throws -> Data {
        let entry = DocumentBrowserEntry(documentId: documentId, volumeId: "frus1953", header: "A document", dateline: dateline,
                                         sourceNote: note)
        let dependencies = SourceExplorerResolution.Dependencies(
            collectionAuthority: resources.collectionAuthority, centralFiles: resources.archivalIndexes.centralFiles,
            chiefsOfMission: .empty, presidentialLibraries: resources.sourceExplorer(\.presidentialLibraries),
            curatedLibraries: resources.sourceExplorer(\.curatedLibraries),
            parsedDocuments: SourceExplorerRoutes.ReaderDocuments(reader: ReaderService(volumesDirectory: ServedFixture.resources, resources: resources)),
            volumeURL: nil)
        let resolution = await SourceExplorerResolution(rawSourceNote: note).resolved(
            route: CountrySeriesRoute(header: entry.header, dateline: dateline, year: nil, volumeId: nil, documentId: nil),
            pipeline: nil, dependencies: dependencies)
        return try JSONEncoder().encode(SourceExplorerRoutes.answer(entry: entry, resolution: resolution, resources: resources))
    }

    static let lot = "S/S–NSC files, lot 63 D 351, NSC 140"

    /// Each way a year the API gives can be other than the export's, for a note whose resolution no year changes: a
    /// dateline's year where the export reads another, none where the export reads one, and one where the export reads
    /// none. Each is the server's difference, which names both years.
    @Test(arguments: [
        ("Washington, January 1, 1953.", 1952),
        ("", 1953),
        ("Washington, March 4, 1953.", nil),
    ] as [(String, Int?)])
    func aYearOtherThanTheExportsIsTheServersDifference(_ dateline: String, _ exportYear: Int?) async throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let comparator = try SourceExplorerCheck.Comparator(resources: ServedFixture.resources)
        let body = try await Self.answer(Self.lot, dateline: dateline, resources: resources)
        let result = await SourceExplorerCheck.run(
            notes: [SourceExplorerCheck.Note(volumeId: "frus1953", documentId: "d1", note: Self.lot, year: exportYear)],
            comparator: comparator) { _ in (200, body) }
        #expect(!result.passes && result.identical == 0, "\(dateline)")
        #expect(result.differences.first?.contains("where the export reads \(exportYear.map(String.init) ?? "none")") == true,
                "\(result.differences)")
        #expect(result.summary(volumes: 1) == "check 8 fails: 0 of 1 source notes held, 1 differ")
    }

    /// A server that resolves the note otherwise differs at the export's year, field by field, and never lets an
    /// answer through that the generator does not give.
    @Test func aServerThatResolvesOtherwiseStillDiffers() async throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let comparator = try SourceExplorerCheck.Comparator(resources: ServedFixture.resources)
        let body = try await Self.answer(Self.lot, dateline: "Washington, January 1, 1953.", resources: resources)
        var json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        var keys = try #require(json["keys"] as? [String: Any])
        keys["lotFileNorm"] = "64D999"
        json["keys"] = keys
        let tampered = try JSONSerialization.data(withJSONObject: json)
        let result = await SourceExplorerCheck.run(
            notes: [SourceExplorerCheck.Note(volumeId: "frus1953", documentId: "d1", note: Self.lot, year: 1953)],
            comparator: comparator) { _ in (200, tampered) }
        #expect(!result.passes)
        #expect(result.differences.first?.contains("derived is") == true, "\(result.differences)")
    }

    /// The API's year is held to the export's, not read again from the dateline: a year the dateline holds that is not
    /// the export's is the server's difference, and the export's year passes where the dateline names another, as
    /// a misprinted dateline's does, whose year the kit takes from the document's own day (FRUS-Explorer#2071).
    @Test func theAPIsYearIsHeldToTheExports() async throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let comparator = try SourceExplorerCheck.Comparator(resources: ServedFixture.resources)
        let body = try await Self.answer(Self.lot, dateline: "Washington, March 4, 1953.", resources: resources)
        func tampered(year: Int?, dateline: String? = nil) throws -> Data {
            var json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            json["year"] = year.map { $0 as Any } ?? NSNull()
            if let dateline { json["dateline"] = dateline }
            return try JSONSerialization.data(withJSONObject: json)
        }
        let cases: [(year: Int?, dateline: String?, exportYear: Int?, passes: Bool)] = [
            (nil, nil, 1953, false),
            (1952, nil, 1953, false),
            (1957, nil, 1953, false),
            (1952, "Telegram 1952 from Washington, March 4, 1953.", 1953, false),
            (1953, "Telegram 1952 from Washington, March 4, 1953.", 1953, true),
            (1953, "Lisbon, May 19, 1913", 1953, true),
        ]
        for item in cases {
            let answer = try tampered(year: item.year, dateline: item.dateline)
            let result = await SourceExplorerCheck.run(
                notes: [SourceExplorerCheck.Note(volumeId: "frus1953", documentId: "d1", note: Self.lot, year: item.exportYear)],
                comparator: comparator) { _ in (200, answer) }
            #expect(result.passes == item.passes, "\(String(describing: item.year)) \(String(describing: item.dateline)): \(result.differences)")
            if !item.passes {
                #expect(result.differences.first?.contains("the one rule's over the same file") == true, "\(result.differences)")
            }
        }
    }

    /// Asking several answers at once holds each record as asking one at a time does, in the notes' order.
    @Test func askingSeveralAtOnceIsAskingOneAtATime() async throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let comparator = try SourceExplorerCheck.Comparator(resources: ServedFixture.resources)
        let cases: [(id: String, note: String, dateline: String, year: Int?)] = [
            ("d1", Self.lot, "Washington, March 4, 1953.", 1953),
            ("d2", Self.lot, "Washington, January 1, 1952.", 1952),
            ("d3", "Department of State, Central Files, 611.61/3–453", "Washington, March 4, 1953.", 1953),
            ("d4", Self.lot, "", nil),
            ("d5", "Eisenhower Library, Whitman File, NSC Series", "Washington, undated.", nil),
            ("", Self.lot, "Washington, March 4, 1953.", 1953),
        ]
        var bodies: [String: Data] = [:]
        for item in cases where !item.id.isEmpty {
            bodies["/api/v1/volumes/frus1953/documents/\(item.id)/sources"] = try await Self.answer(item.note, dateline: item.dateline,
                                                                                                 documentId: item.id, resources: resources)
        }
        let notes = cases.map { SourceExplorerCheck.Note(volumeId: "frus1953", documentId: $0.id, note: $0.note, year: $0.year) }
        let answers = bodies
        let one = await SourceExplorerCheck.run(notes: notes, comparator: comparator) { path in (answers[path] == nil ? 404 : 200, answers[path] ?? Data()) }
        var heard: [Int] = []
        let several = await SourceExplorerCheck.run(notes: notes, comparator: comparator, parallel: 3, progress: { done, _ in heard.append(done) }) { path in
            (answers[path] == nil ? 404 : 200, answers[path] ?? Data())
        }
        #expect(several == one)
        #expect(one.passes, "\(one.differences)")
        #expect(one.withoutId == 1 && one.identical == 5)
        #expect(heard == [5])
    }

    /// The answers asked at once come back in the paths' order, each the path's own and a refusal its own failure,
    /// with never more than the width asked at a time; a width under one asks one at a time.
    @Test func answersKeepThePathsOrderWithinTheWidth() async throws {
        let paths = (0..<23).map { "/p/\($0)" }
        for width in [0, 1, 4, 40] {
            let gauge = InFlight()
            let answers = await SourceExplorerCheck.answers(paths: paths, width: width) { path in
                await gauge.enter()
                try await Task.sleep(nanoseconds: 2_000_000)
                await gauge.leave()
                if path == "/p/7" { throw Refused() }
                return (200, Data(path.utf8))
            }
            #expect(answers.count == paths.count)
            for (path, answer) in zip(paths, answers) {
                switch answer {
                case .success(let response):
                    #expect(path != "/p/7" && response.status == 200 && String(decoding: response.body, as: UTF8.self) == path)
                case .failure(let error):
                    #expect(path == "/p/7" && error is Refused)
                }
            }
            let most = await gauge.most
            #expect(most >= 1 && most <= max(1, min(width, paths.count)), "width \(width): \(most) at once")
        }
    }
}

/// How many answers are being asked at once, and the most at any time.
private actor InFlight {
    private var now = 0
    private(set) var most = 0

    func enter() {
        now += 1
        most = max(most, now)
    }

    func leave() { now -= 1 }
}

/// A refusal, for an answer that fails.
private struct Refused: Error {}
