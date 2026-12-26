// Chronology's query over the image's SQLite: the dates are read by their index, in their own order, and only one
// day's documents are sorted at a time (FRUS-Explorer#2292).
//
// The kit's own test of it can't hold here. It asks for the words that newer versions of SQLite give the plan, "FOR LAST 2
// TERMS OF ORDER BY", where the image's, 3.45.1, says "FOR RIGHT PART OF ORDER BY" of the same plan. So
// `scripts/kit-tests-left-out` names it, and this holds the same plans in either version's words.

@testable import FRUSCoreKit
import FRUSLightTestSupport
import FTS5Store
import Foundation
import Testing

@Suite struct ChronologyPlanTests {
    @Test(arguments: [DateRange(earliest: "1964-06-01", latest: "1964-06-30"), DateRange(earliest: nil, latest: "1964-06-30"),
                      DateRange(earliest: nil, latest: nil)], [true, false])
    func theDatesAreReadByTheirIndexAndSortedADayAtATime(range: DateRange, ascending: Bool) async throws {
        let directory = try TemporaryDirectory()
        defer { withExtendedLifetime(directory) {} }
        let index = directory.url.appendingPathComponent("frus.db")
        let pipeline = try IndexingPipeline(fts5Store: try FTS5Store(databaseURL: index), databaseURL: index,
                                            volumesDirectory: directory.url, resources: .none, defaults: InMemoryIndexingStampStore())
        let plan = try await pipeline.documentsInDateRangePlanForTesting(range, scopeVolumeIds: nil, ascending: ascending,
                                                                         limit: 5000, userSource: .index)
        #expect(plan.contains("dd USING INDEX idx_doc_dates"), "\(plan)")
        #expect(plan.contains("USE TEMP B-TREE FOR RIGHT PART OF ORDER BY") || plan.contains("USE TEMP B-TREE FOR LAST"), "\(plan)")
        // A sort of the whole table.
        #expect(!plan.contains("USE TEMP B-TREE FOR ORDER BY"), "\(plan)")
    }
}
