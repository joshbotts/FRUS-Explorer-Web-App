// Check 8 for the notes the fixture volumes lack (PLAN's S22d): a 1906–1910 file number, whose Numerical File rolls
// or coverage gap the export records, which no fixture document is dated to. Each answer is the route's own, built
// from the kit's resolution over the server's bundled files as `…/sources` builds it, and held to the export
// generator's record by check 8's comparator, as the API's answers are.

import FRUSCoreKit
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Testing

@testable import FRUSLightAPI

@Suite struct SourceExplorerNumericalFileTests {
    /// The route's answer for a document with `note` and `dateline`, as JSON, at `year` where the route passes one,
    /// which stands here for the year the server's index gives a document whose dateline gives none: the helper builds
    /// no index.
    static func answer(_ note: String, dateline: String, year: Int? = nil,
                       resources: ServerResources) async throws -> (SourceExplorerAnswer, Data) {
        let entry = DocumentBrowserEntry(documentId: "d1", volumeId: "frus1908", header: "A document", dateline: dateline, sourceNote: note)
        let dependencies = SourceExplorerResolution.Dependencies(
            collectionAuthority: resources.collectionAuthority, centralFiles: resources.archivalIndexes.centralFiles,
            chiefsOfMission: .empty, presidentialLibraries: resources.sourceExplorer(\.presidentialLibraries),
            curatedLibraries: resources.sourceExplorer(\.curatedLibraries),
            parsedDocuments: SourceExplorerRoutes.ReaderDocuments(reader: ReaderService(volumesDirectory: ServedFixture.resources, resources: resources)),
            volumeURL: nil)
        let resolution = await SourceExplorerResolution(rawSourceNote: note).resolved(
            route: CountrySeriesRoute(header: entry.header, dateline: dateline, year: year, volumeId: nil, documentId: nil),
            pipeline: nil, dependencies: dependencies)
        let answer = SourceExplorerRoutes.answer(entry: entry, resolution: resolution, resources: resources)
        return (answer, try JSONEncoder().encode(answer))
    }

    @Test func theNumericalFileIsTheExports() async throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let comparator = try SourceExplorerCheck.Comparator(resources: ServedFixture.resources)
        // Case 551 is on roll 549–552; case 20200 falls in the rolls' gap between 20184 and 20233.
        for (note, onRolls) in [("File No. 551/79", true), ("File No. 20200/3", false)] {
            let (answer, body) = try await Self.answer(note, dateline: "Washington, March 4, 1908.", resources: resources)
            #expect(answer.year == 1908 && answer.provenance.contains { $0.kind == "numericalFile" }, "\(note)")
            if onRolls {
                #expect(answer.offline.numericalFileRolls?.map(\.naId) == ["19157669"] && answer.offline.numericalFileCoverageGap == nil)
            } else {
                #expect(answer.offline.numericalFileRolls == nil && answer.offline.numericalFileCoverageGap == true)
            }
            let result = await SourceExplorerCheck.run(
                notes: [SourceExplorerCheck.Note(volumeId: answer.volumeId, documentId: answer.documentId, note: note, year: 1908)],
                comparator: comparator) { _ in (200, body) }
            #expect(result.passes, "\(note): \(result.differences.joined(separator: "; "))")
        }
        // A dateline that gives no year: the one rule's year is then the document's own date's (FRUS-Explorer#2025),
        // which the server reads from its index and the export from its parse of the same file. At that year the API
        // resolves the rolls as the export does; with none, it shows no Numerical File, and the check names the year as
        // the server's difference.
        let (dated, datedBody) = try await Self.answer("File No. 551/79", dateline: "Washington, undated.", year: 1908,
                                                       resources: resources)
        #expect(dated.year == 1908 && dated.offline.numericalFileRolls?.map(\.naId) == ["19157669"])
        let held = await SourceExplorerCheck.run(
            notes: [SourceExplorerCheck.Note(volumeId: "frus1908", documentId: "d1", note: "File No. 551/79", year: 1908)],
            comparator: comparator) { _ in (200, datedBody) }
        #expect(held.passes && held.identical == 1 && held.byOutcome == ["resolvedNumericalFile": 1], "\(held.differences)")
        let (_, undatedBody) = try await Self.answer("File No. 551/79", dateline: "Washington, undated.", resources: resources)
        let differs = await SourceExplorerCheck.run(
            notes: [SourceExplorerCheck.Note(volumeId: "frus1908", documentId: "d1", note: "File No. 551/79", year: 1908)],
            comparator: comparator) { _ in (200, undatedBody) }
        #expect(!differs.passes && differs.differences.first?.contains("the API gives the year none") == true,
                "\(differs.differences)")
    }

    /// A 1906–1910 file number in the Decimal File's form names no Numerical File case to the kit, both of the app's
    /// views' reading since FRUS-Explorer#722, and since #1974 the export generator's core reads it so too
    /// (`NumericalFileIndex.caseNumber(fromFileNumber:)`): the export records the window's coverage gap and no rolls,
    /// as the API does, and the record is the export's own. Until #1974 the core read the digits before the point as
    /// a case, and check 8 held such a record by a rule of its own (S25b), which S32a's pin move took out.
    @Test func aDecimalFormFileNumberIsReadAsTheKitReadsIt() async throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let comparator = try SourceExplorerCheck.Comparator(resources: ServedFixture.resources)
        let note = "File No. 723.2515/110."
        let exported = comparator.record(volumeId: "frus1908", documentId: "d1", note: note, year: 1910)
        #expect(exported.resolution.numericalFileRolls == nil && exported.resolution.numericalFileCoverageGap == true)
        let (answer, body) = try await Self.answer(note, dateline: "American Embassy, Petropolis, March 17, 1910.", resources: resources)
        #expect(answer.year == 1910 && answer.offline.numericalFileRolls == nil && answer.offline.numericalFileCoverageGap == true)
        let result = await SourceExplorerCheck.run(
            notes: [SourceExplorerCheck.Note(volumeId: "frus1908", documentId: "d1", note: note, year: 1910)],
            comparator: comparator) { _ in (200, body) }
        #expect(result.passes && result.identical == 1, "\(result.differences)")

        // A Numerical File number is no Decimal File form: its rolls resolve.
        let (_, numbered) = try await Self.answer("File No. 551/79.", dateline: "Washington, March 4, 1908.", resources: resources)
        let rolls = await SourceExplorerCheck.run(
            notes: [SourceExplorerCheck.Note(volumeId: "frus1908", documentId: "d1", note: "File No. 551/79.", year: 1908)],
            comparator: comparator) { _ in (200, numbered) }
        #expect(rolls.passes && rolls.byOutcome == ["resolvedNumericalFile": 1], "\(rolls.byOutcome)")
    }
}
