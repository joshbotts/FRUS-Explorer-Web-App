// Saved searches, working corpora and volume scopes (PLAN's S17e): each user's rows of the three
// tables migration 2 made for the Mac's `SavedSearch`, `WorkingCorpus` and `CustomVolumeScope`, with
// the Mac's columns. The store keeps the rows and their identity; what the columns hold is the API's,
// which writes a row as the import writes one from a Mac's file (`MacImport`) and reads one as the
// export reads it (`ResearchExport`), both held to the app's source by the parity tests, since a
// search's parameters, a watermark and a corpus's capture are values of the kit's. One change to what
// a row holds is made here, in the store's own transaction: a merged tag's searches filter by the tag
// it joins (S42a).

import Foundation
import FRUSCoreKit

/// One of the three tables a search is saved as, or runs inside.
public enum SearchSetTable: String, Sendable, CaseIterable {
    /// The Mac's `SavedSearch`.
    case savedSearches = "saved_searches"
    /// The Mac's `WorkingCorpus`.
    case workingCorpora = "working_corpora"
    /// The Mac's `CustomVolumeScope`.
    case volumeScopes = "volume_scopes"

    /// The table as `UserStoreSchema` describes it.
    public var table: UserStoreSchema.Table {
        guard let table = UserStoreSchema.tables.first(where: { $0.name == rawValue }) else {
            preconditionFailure("UserStoreSchema has no table \(rawValue)")
        }
        return table
    }
}

/// Why the store refused a row of one of the three tables: the rows' own refusals, since S17f
/// those of every user table keyed by the Mac's id.
public typealias SearchSetStoreError = ResearchRowStoreError

/// Where a user's saved searches, working corpora and volume scopes are kept: each a row of its table,
/// with its columns by name, the user's alone. A row's id is the Mac's, an uppercase `uuidString`, and
/// is found in any letter case.
public protocol SearchSetStore: Sendable {
    /// The user's rows of `table`, in the order the store took them.
    func searchSets(_ table: SearchSetTable, of user: String) throws -> [ExportRow]
    /// The user's row of `table` with this id, or nil.
    func searchSet(_ table: SearchSetTable, id: String, of user: String) throws -> ExportRow?
    /// Adds a row to the user's: `values` names each column it gives a value, `id` among them, and a
    /// column it leaves out is NULL, as `ImportRow` leaves one. Throws `SearchSetStoreError`, writing
    /// nothing, for a column the table lacks, or an id that is missing or the user's already. It is at version 1,
    /// made by `edit`'s author, and its version answers.
    @discardableResult
    func addSearchSet(_ table: SearchSetTable, _ values: [String: SQLiteValue], for user: String,
                      by edit: RecordEdit) throws -> RecordVersion
    /// Sets the columns `values` names, never the id, on the user's row with this id, and answers the
    /// row as it then stands, or nil when the user has none, writing nothing. A change made from a version the row
    /// has moved past is `RecordChanged`, here and in a deletion, and nothing is written.
    @discardableResult
    func updateSearchSet(_ table: SearchSetTable, id: String, _ values: [String: SQLiteValue], for user: String,
                         by edit: RecordEdit) throws -> ExportRow?
    /// Deletes the user's row with this id, and answers whether there was one; a saved search's, with the runs of it
    /// that a team's members keep (S38b).
    @discardableResult
    func deleteSearchSet(_ table: SearchSetTable, id: String, for user: String, by edit: RecordEdit) throws -> Bool
    /// Keeps `freshness`, a run's mark as a saved search's `freshness_data` holds it, on the user's saved search with this
    /// id, and answers the row as it then stands, or nil, keeping nothing, when the user has none. `parameters` is the
    /// search's `parameters_data` as the run read them to count by. A merge of two tags can re-point the search between that
    /// and this (S42a), and the count is then of the tag that is gone: the mark is kept with none, as the merge leaves every
    /// other, for the next look to count afresh. To run a search is not to change it, so this is checked against no version
    /// and moves none on.
    @discardableResult
    func keepSearchRun(_ freshness: String, of id: String, counting parameters: String?, for user: String) throws -> ExportRow?
}

extension RelationalUserStore: SearchSetStore {
    public func searchSets(_ table: SearchSetTable, of user: String) throws -> [ExportRow] {
        try researchRows(table.table, of: user)
    }

    public func searchSet(_ table: SearchSetTable, id: String, of user: String) throws -> ExportRow? {
        try researchRow(table.table, id: id, of: user)
    }

    @discardableResult
    public func addSearchSet(_ table: SearchSetTable, _ values: [String: SQLiteValue], for user: String,
                             by edit: RecordEdit) throws -> RecordVersion {
        try addResearchRow(table.table, values, for: user, outsideSearch: false, by: edit)
    }

    @discardableResult
    public func updateSearchSet(_ table: SearchSetTable, id: String, _ values: [String: SQLiteValue], for user: String,
                                by edit: RecordEdit) throws -> ExportRow? {
        try updateResearchRow(table.table, id: id, values, for: user, outsideSearch: false, by: edit)
    }

    @discardableResult
    public func deleteSearchSet(_ table: SearchSetTable, id: String, for user: String, by edit: RecordEdit) throws -> Bool {
        guard table == .savedSearches else {
            return try deleteResearchRow(table.table, id: id, for: user, outsideSearch: false, by: edit)
        }
        // A team's saved search takes with it the runs its members keep of it (migration 12).
        return try writing { db in
            guard let held = try Self.row(table.table, id: id, of: user, in: db), let id = held.values["id"] else { return false }
            let key = id.text ?? ""
            try Self.checkVersion(.savedSearch, key, of: user, against: edit, in: db)
            _ = try db.query("DELETE FROM saved_searches WHERE user_id = ? AND id = ?", [.text(user), id])
            _ = try db.query("DELETE FROM member_search_runs WHERE space_id = ? AND upper(search_id) = upper(?)", [.text(user), id])
            try Self.recordDeleted(.savedSearch, key, of: user, in: db)
            return true
        }
    }

    @discardableResult
    public func keepSearchRun(_ freshness: String, of id: String, counting parameters: String?, for user: String) throws -> ExportRow? {
        let table = SearchSetTable.savedSearches.table
        return try writing { db in
            guard let held = try Self.row(table, id: id, of: user, in: db) else { return nil }
            let mark = Self.runMark(freshness, counting: parameters, of: held.values["parameters_data"])
            return try Self.update(table, id: id, ["freshness_data": mark], of: user, in: db)
        }
    }
}

// MARK: - A merged tag's searches

extension RelationalUserStore {
    /// Re-points each of the user's saved searches that filters by the tag `source` to `target`, in the merge's own
    /// transaction, as the app's `SavedSearch.repointTag(from:to:in:)` does. The id is replaced where it stands, each tag
    /// once. The count its last run took goes, and so do those of the runs a team's members keep: they are of the merged
    /// tag's documents, so against them the surviving tag's would read as new ones. When it was run stays. A search
    /// changed is modified at `now` and moves to its next version, changed by `edit`, as a note the merge re-tags does.
    /// One whose parameters do not decode is left as it is: it is read from its columns, which hold no tag of the user's.
    /// Answers how many changed.
    static func repointSavedSearches(from source: String, to target: String, for user: String, at now: Date,
                                     by edit: RecordEdit, _ db: UserStoreTransaction) throws -> Int {
        let rows = try db.query(
            """
            SELECT id, parameters_data, freshness_data FROM saved_searches
                WHERE user_id = ? AND \(db.dialect.position(of: "?", in: "upper(parameters_data)")) > 0
            """, [.text(user), .text(source)])
        var changed = 0
        for row in rows {
            guard let id = row[0].text, let stored = row[1].text,
                  var parameters = try? JSONDecoder().decode(SearchParameters.self, from: Data(stored.utf8)),
                  let tags = TagReferences.replacing(source, with: target, in: parameters.userTagIds) else { continue }
            parameters.userTagIds = tags
            let rewritten = String(decoding: try JSONEncoder().encode(parameters), as: UTF8.self)
            _ = try db.query(
                "UPDATE saved_searches SET parameters_data = ?, freshness_data = ?, last_modified = ? WHERE user_id = ? AND id = ?",
                [.text(rewritten), withoutCounts(row[2]), .text(UserStoreDate.text(now)), .text(user), row[0]])
            let runs = try db.query(
                "SELECT member_id, freshness_data FROM member_search_runs WHERE space_id = ? AND upper(search_id) = upper(?)",
                [.text(user), row[0]])
            for run in runs {
                _ = try db.query(
                    "UPDATE member_search_runs SET freshness_data = ? WHERE space_id = ? AND member_id = ? AND upper(search_id) = upper(?)",
                    [withoutCounts(run[1]), .text(user), run[0], row[0]])
            }
            try recordChanged(.savedSearch, id, of: user, by: edit, in: db)
            changed += 1
        }
        return changed
    }

    /// A run's mark as it is kept of a search whose parameters are now `held`: as it is where the run counted by those, and
    /// otherwise with no count.
    static func runMark(_ freshness: String, counting parameters: String?, of held: SQLiteValue?) -> SQLiteValue {
        held?.text == parameters ? .text(freshness) : withoutCounts(.text(freshness))
    }

    /// A run's mark with no count of what it found, for the next look to count afresh; one that does not decode, or none,
    /// as it is.
    private static func withoutCounts(_ stored: SQLiteValue) -> SQLiteValue {
        guard let text = stored.text, var mark = SavedSearchFreshness.decoded(from: Data(text.utf8)) else { return stored }
        mark.matchCountAtLastRun = nil
        mark.countedByPerson = nil
        mark.deviceCounts = nil
        return mark.encoded.map { .text(String(decoding: $0, as: UTF8.self)) } ?? stored
    }
}
