// Versions and authorship (PLAN's S38d), migration 13: for each record of a space's research, in `record_versions`,
// beside the tables that copy the app's models, its version, who made it and when, and who changed it last and when.
// A change names the version of the record it was made from (`RecordEdit.read`), and is refused when the record has
// moved past it (`RecordChanged`), inside the write's own transaction. The store's writes run one at a time, so two
// changes made from one version can't both pass. What a change does to other records on its way, such as a tag's
// deletion to the notes it was on, moves their versions on too, with no check, since no page named them. A record made
// before migration 13 has no row: version 0, made and changed by no one known. A record's row goes with the record, and
// with its space. No export carries one, since the app has nowhere to keep them. Written once, on
// `RelationalUserStore`, in SQL both stores read.

import Foundation
import FRUSCoreKit

/// What `record_versions` keeps versions of: each thing a page changes as one. Its raw value is the table's `kind`,
/// and what a refusal names.
public enum RecordKind: String, Sendable, CaseIterable, Codable {
    case note
    case highlight
    case tag
    /// A document's tags, as the reader sets them: one record for each document, whose id is the document's,
    /// `volumeId/documentId`.
    case documentTags
    /// A collection, with its entries and their headnotes' drafts.
    case collection
    case collectionTemplate
    case project
    case savedSearch
    case workingCorpus
    case volumeScope
    /// A plan for a visit to an archive, with its documents and its targets.
    case visitPlan
    /// A summary written by a reader, or imported.
    case summary
    /// A corrected document's review (Mark Reviewed), made once and never changed.
    case review

    /// The kind of record `table`'s rows are, or are parts of, and the columns that name the record: a part's
    /// names its parent. Nil for a table whose rows have no versions: a project's leads, which the server ranks,
    /// the history and the preferences, which are each person's, the prompts and the corrections.
    public static func of(table: String) -> (kind: RecordKind, idColumns: [String])? {
        switch table {
        case "notes": (.note, ["id"])
        case "highlights": (.highlight, ["id"])
        case "tags": (.tag, ["id"])
        case "tag_assignments": (.documentTags, ["volume_id", "document_id"])
        case "collections": (.collection, ["id"])
        case "collection_entries": (.collection, ["collection_id"])
        case "collection_templates": (.collectionTemplate, ["id"])
        case "projects": (.project, ["id"])
        case "saved_searches": (.savedSearch, ["id"])
        case "working_corpora": (.workingCorpus, ["id"])
        case "volume_scopes": (.volumeScope, ["id"])
        case "visit_plans": (.visitPlan, ["id"])
        case "visit_documents", "visit_targets": (.visitPlan, ["plan_id"])
        case "summaries": (.summary, ["id"])
        case "annotation_reviews": (.review, ["id"])
        default: nil
        }
    }

    /// The id of the record a row of `table` is, or is part of, as `record_versions` keys it; nil for a table with no
    /// versions, or a row that names no record.
    public static func record(of table: String, _ values: [String: SQLiteValue]) -> (kind: RecordKind, id: String)? {
        guard let (kind, columns) = of(table: table) else { return nil }
        let parts = columns.compactMap { values[$0]?.text }
        guard parts.count == columns.count, !parts.contains(where: \.isEmpty) else { return nil }
        return (kind, kind.key(parts.joined(separator: "/")))
    }

    /// `id` as `record_versions` keys it: a UUID in uppercase, whatever case a row was written in, and a document's
    /// id as it is.
    public func key(_ id: String) -> String {
        self == .documentTags ? id : id.uppercased()
    }

    /// The document a record of `documentTags` is.
    public static func documentKey(_ volumeId: String, _ documentId: String) -> String { "\(volumeId)/\(documentId)" }

    /// What a sentence calls a record of this kind.
    public var noun: String {
        switch self {
        case .note: "note"
        case .highlight: "highlight"
        case .tag: "tag"
        case .documentTags: "document's tags"
        case .collection: "collection"
        case .collectionTemplate: "template"
        case .project: "project"
        case .savedSearch: "saved search"
        case .workingCorpus: "working corpus"
        case .volumeScope: "volume scope"
        case .visitPlan: "visit plan"
        case .summary: "summary"
        case .review: "review"
        }
    }
}

/// A person a record's version names, with the name they show.
public struct RecordAuthor: Sendable, Equatable, Codable {
    public var id: String
    public var name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// A record's version, who made it and when, and who changed it last and when, as `record_versions` keeps them.
public struct RecordVersion: Sendable, Equatable {
    /// One for a record made, moving on one with every change; 0 for one made before migration 13 and never changed
    /// since.
    public var number: Int
    /// Who made it: nil when no one is known, as for a record made before migration 13 or by no one named.
    public var madeBy: RecordAuthor?
    public var madeAt: Date?
    /// Who changed it last, the maker until someone changes it.
    public var changedBy: RecordAuthor?
    public var changedAt: Date?

    public init(number: Int, madeBy: RecordAuthor? = nil, madeAt: Date? = nil, changedBy: RecordAuthor? = nil,
                changedAt: Date? = nil) {
        self.number = number
        self.madeBy = madeBy
        self.madeAt = madeAt
        self.changedBy = changedBy
        self.changedAt = changedAt
    }

    /// A record's version when `record_versions` holds none for it.
    public static let none = RecordVersion(number: 0)
}

/// Who makes a change, when, and from which version of the record.
public struct RecordEdit: Sendable, Equatable {
    /// The person, by id; nil for a change made for no one named, such as a test's.
    public var author: String?
    public var at: Date
    /// The version the change was made from, as the page read it; nil for a change that names none, which is made
    /// whatever the record's version, as every change was before S38d.
    public var read: Int?
    /// Whether the write is a change of the record as its readers see it, which is checked against the version it was
    /// made from and moves the version on. A run's stamp on a saved search is not: it is written whatever the version,
    /// and leaves the version as it was, since running a search is not changing it.
    public var changesRecord = true

    public init(by author: String?, at: Date, read: Int? = nil) {
        self.author = author
        self.at = at
        self.read = read
    }

    /// A write that changes no record as its readers see it: a run's stamp, a lead set aside, a person's own trail.
    public static func stamp(by author: String?, at time: Date) -> RecordEdit {
        var edit = RecordEdit(by: author, at: time)
        edit.changesRecord = false
        return edit
    }
}

/// A change refused because the record has moved past the version it was made from. Nothing of it was written.
public struct RecordChanged: Error, Equatable, CustomStringConvertible {
    public var kind: RecordKind
    /// The record's id, as `record_versions` keys it.
    public var id: String
    /// The version the change was made from.
    public var read: Int
    /// The record's version now, with who changed it last and when.
    public var current: RecordVersion

    public init(kind: RecordKind, id: String, read: Int, current: RecordVersion) {
        self.kind = kind
        self.id = id
        self.read = read
        self.current = current
    }

    public var description: String {
        "the \(kind.noun) \(id) is at version \(current.number), and the change was made from version \(read)"
    }
}

/// Where a record's version is read on its own, for an answer whose record was read some other way: read it first, then
/// the record, so that the record is never older than the version the answer gives with it. A version read after
/// could be another's change the page never saw, which its next change would then undo.
public protocol RecordVersionStore: Sendable {
    func recordVersion(_ kind: RecordKind, _ id: String, of space: String) throws -> RecordVersion
}

extension RecordEdit {
    /// Refuses this change as the store would when it names a version other than `version`: for a change that would
    /// change nothing, which the store is not asked to write.
    public func check(_ kind: RecordKind, _ id: String, at version: RecordVersion) throws {
        if let read, read != version.number { throw RecordChanged(kind: kind, id: kind.key(id), read: read, current: version) }
    }
}

extension RelationalUserStore: RecordVersionStore {
    public func recordVersion(_ kind: RecordKind, _ id: String, of space: String) throws -> RecordVersion {
        try reading { db in try Self.recordVersion(kind, id, of: space, in: db) }
    }
}

extension RelationalUserStore {
    /// The versions' table, which an erasure empties of a space's rows and a team's deletion takes with it.
    public static let recordVersionsTable = "record_versions"

    /// The record's version and authorship, each author's id with the name they show now.
    private static let versionColumns = """
        v.record_id, v.version, v.made_by, v.made_at, v.changed_by, v.changed_at, m.display_name, c.display_name
        FROM record_versions v LEFT JOIN users m ON m.user_id = v.made_by LEFT JOIN users c ON c.user_id = v.changed_by
        """

    /// The versions of `space`'s records of `kind`, by id as `RecordKind.key` gives it: of the records `ids`, or of
    /// all. A record with none is at `RecordVersion.none`.
    static func recordVersions(_ kind: RecordKind, of space: String, ids: [String]? = nil,
                               in db: UserStoreTransaction) throws -> [String: RecordVersion] {
        var bindings: [SQLiteValue] = [.text(space), .text(kind.rawValue)]
        var clause = ""
        // A few records' rows by their key; more, all of the kind's, which is one statement however many there are.
        if let ids, ids.count <= 100 {
            guard !ids.isEmpty else { return [:] }
            let keys = Set(ids.map(kind.key)).sorted()
            clause = " AND v.record_id IN (\(keys.map { _ in "?" }.joined(separator: ", ")))"
            bindings += keys.map { .text($0) }
        }
        var versions: [String: RecordVersion] = [:]
        for row in try db.query("SELECT \(versionColumns) WHERE v.space_id = ? AND v.kind = ?\(clause)", bindings) {
            guard let record = row[0].text else { continue }
            versions[record] = recordVersion(Array(row.dropFirst()))
        }
        return versions
    }

    /// A record's version from the seven columns `versionColumns` gives after its id: `RecordVersion.none` from seven
    /// nulls, a record's that has no row.
    static func recordVersion(_ row: [SQLiteValue]) -> RecordVersion {
        func author(_ id: SQLiteValue, _ name: SQLiteValue) -> RecordAuthor? {
            id.text.map { RecordAuthor(id: $0, name: name.text ?? $0) }
        }
        return RecordVersion(number: Int(row[0].integer ?? 0), madeBy: author(row[1], row[5]),
                             madeAt: row[2].text.flatMap(UserStoreDate.date), changedBy: author(row[3], row[6]),
                             changedAt: row[4].text.flatMap(UserStoreDate.date))
    }

    /// The version of `space`'s record `id` of `kind`.
    static func recordVersion(_ kind: RecordKind, _ id: String, of space: String, in db: UserStoreTransaction) throws -> RecordVersion {
        try recordVersions(kind, of: space, ids: [id], in: db)[kind.key(id)] ?? .none
    }

    /// Refuses `edit` when it names a version other than the record's, with the record as it is now; one that names
    /// none passes.
    static func checkVersion(_ kind: RecordKind, _ id: String, of space: String, against edit: RecordEdit,
                             in db: UserStoreTransaction) throws {
        guard let read = edit.read else { return }
        let current = try recordVersion(kind, id, of: space, in: db)
        guard current.number == read else { throw RecordChanged(kind: kind, id: kind.key(id), read: read, current: current) }
    }

    /// A record made by `edit`: version 1, made and changed last by its author at its time. A row left under the id
    /// moves on from its version instead, so that a page holding the version it gave refuses to take this record for it.
    static func recordMade(_ kind: RecordKind, _ id: String, of space: String, by edit: RecordEdit,
                           in db: UserStoreTransaction) throws {
        let author: SQLiteValue = edit.author.map { .text($0) } ?? .null
        let time = SQLiteValue.text(UserStoreDate.text(edit.at))
        _ = try db.query(
            """
            INSERT INTO record_versions (space_id, kind, record_id, version, made_by, made_at, changed_by, changed_at)
                VALUES (?, ?, ?, 1, ?, ?, ?, ?)
                ON CONFLICT (space_id, kind, record_id) DO UPDATE SET version = record_versions.version + 1,
                    made_by = excluded.made_by, made_at = excluded.made_at, changed_by = excluded.changed_by,
                    changed_at = excluded.changed_at
            """, [.text(space), .text(kind.rawValue), .text(kind.key(id)), author, time, author, time])
    }

    /// A record changed by `edit`: its version moves on one, and its author changed it last, at its time. A record
    /// with no row, made before migration 13, gets one at version 1, with no maker.
    static func recordChanged(_ kind: RecordKind, _ id: String, of space: String, by edit: RecordEdit,
                              in db: UserStoreTransaction) throws {
        _ = try db.query(
            """
            INSERT INTO record_versions (space_id, kind, record_id, version, made_by, made_at, changed_by, changed_at)
                VALUES (?, ?, ?, 1, NULL, NULL, ?, ?)
                ON CONFLICT (space_id, kind, record_id) DO UPDATE SET version = record_versions.version + 1,
                    changed_by = excluded.changed_by, changed_at = excluded.changed_at
            """, [.text(space), .text(kind.rawValue), .text(kind.key(id)), edit.author.map { .text($0) } ?? .null,
                  .text(UserStoreDate.text(edit.at))])
    }

    /// Each of `records` changed by `edit`, as `recordChanged` changes one.
    static func recordsChanged(_ kind: RecordKind, _ ids: some Sequence<String>, of space: String, by edit: RecordEdit,
                               in db: UserStoreTransaction) throws {
        for id in Set(ids.map(kind.key)) { try recordChanged(kind, id, of: space, by: edit, in: db) }
    }

    /// A record's row, gone with the record.
    static func recordDeleted(_ kind: RecordKind, _ id: String, of space: String, in db: UserStoreTransaction) throws {
        _ = try db.query("DELETE FROM record_versions WHERE space_id = ? AND kind = ? AND record_id = ?",
                         [.text(space), .text(kind.rawValue), .text(kind.key(id))])
    }

    /// `rows` of `table`, each with its version when the table's rows are records of their own.
    static func versioned(_ rows: [ExportRow], of table: String, of space: String, in db: UserStoreTransaction) throws -> [ExportRow] {
        guard let (kind, columns) = RecordKind.of(table: table), columns == ["id"], !rows.isEmpty else { return rows }
        let versions = try recordVersions(kind, of: space, ids: rows.compactMap { $0.values["id"]?.text }, in: db)
        return rows.map { row in
            var row = row
            row.version = row.values["id"]?.text.flatMap { versions[kind.key($0)] } ?? .none
            return row
        }
    }
}

/// The records an import made and changed, each once, for `record_versions`: a row added that is a record of its own
/// made it, and a row added to a record's parts, or one replaced, changed the record it is or is part of.
struct RecordWrites {
    private let held: ResearchRows
    /// The rows held before the import, by table and id in uppercase, read as a replacement first needs them.
    private var heldById: [String: [String: [String: SQLiteValue]]] = [:]
    private var made: [RecordKind: Set<String>] = [:]
    private var changed: [RecordKind: Set<String>] = [:]

    init(held: ResearchRows) {
        self.held = held
    }

    mutating func added(_ values: [String: SQLiteValue], to table: String) {
        guard let (kind, columns) = RecordKind.of(table: table), let record = RecordKind.record(of: table, values) else { return }
        if columns == ["id"] {
            made[kind, default: []].insert(record.id)
        } else {
            changed[kind, default: []].insert(record.id)
        }
    }

    /// A replacement names its row by the id the store holds, and may leave out the columns that name its parent: the
    /// row as it was gives them.
    mutating func replaced(_ id: String?, with values: [String: SQLiteValue], in table: String) {
        guard RecordKind.of(table: table) != nil, let id else { return }
        if heldById[table] == nil {
            heldById[table] = Dictionary(held[table].compactMap { row in row.values["id"]?.text.map { ($0.uppercased(), row.values) } }) { first, _ in first }
        }
        let row = (heldById[table]?[id.uppercased()] ?? [:]).merging(values) { _, given in given }
        guard let record = RecordKind.record(of: table, row) else { return }
        changed[record.kind, default: []].insert(record.id)
    }

    /// Writes each record's version: one made at version 1, by `edit`'s author; one changed moving on one, changed
    /// last by them. A record both made and changed, as a collection with its entries, was made.
    func record(in space: String, by edit: RecordEdit, in db: UserStoreTransaction) throws {
        for kind in RecordKind.allCases {
            for id in (made[kind] ?? []).sorted() {
                try RelationalUserStore.recordMade(kind, id, of: space, by: edit, in: db)
            }
            for id in (changed[kind] ?? []).subtracting(made[kind] ?? []).sorted() {
                try RelationalUserStore.recordChanged(kind, id, of: space, by: edit, in: db)
            }
        }
    }
}

extension DocumentKey {
    /// The document as `record_versions` names its tags (`RecordKind.documentTags`).
    public var recordId: String { RecordKind.documentKey(volumeId, documentId) }
}
