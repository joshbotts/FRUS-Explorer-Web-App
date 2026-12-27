// What the reader's Meanwhile opens Chronology on (PLAN's S42b): the days around a document, by the app's rule for its
// Research rail's tile of the name (`ChronologyAroundDocument` and `RailWeek`, FRUS-Explorer#2276), from the index
// Chronology itself reads, so that the document is always in the list the tile opens; or why there are none.

import FRUSCoreKit
import Foundation

/// The days around a document, as ISO days, or why it has none.
public struct DocumentWeek: Codable, Equatable, Sendable {
    /// Why there are no days to open.
    public enum Missing: String, Codable, Sendable {
        /// This server has indexed the document's volume, and its index holds no date for the document.
        case undated
        /// This server has not indexed the document's volume, so it holds none of its dates.
        case unindexed
        /// The index could not be read as the document was asked for, being opened, or in the hands of a job of the library's.
        /// Whether it holds the volume isn't known, and a page asks again where the reader does.
        case unread
    }

    public var from: String?
    public var to: String?
    public var missing: Missing?

    /// The days added before a document's first day and after its last: a week.
    static let marginDays: Int32 = 7

    static func none(_ missing: Missing) -> DocumentWeek { DocumentWeek(missing: missing) }

    /// The days around a document's own: from a week before the earlier day to a week after the later one, the whole of a
    /// span; none when its first day is not a day. A last day that is not one is read as the first.
    static func around(firstISO: String, lastISO: String?) -> DocumentWeek {
        guard let first = SeriesSelection.dayNumber(fromISO: firstISO) else { return .none(.undated) }
        let last = lastISO.flatMap(SeriesSelection.dayNumber(fromISO:)) ?? first
        let days = SeriesSelection.isoDays((min(first, last) - marginDays)...(max(first, last) + marginDays))
        return DocumentWeek(from: days.start, to: days.end)
    }
}
