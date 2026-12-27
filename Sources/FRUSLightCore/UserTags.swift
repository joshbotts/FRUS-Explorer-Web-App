// Tags and their assignments to documents (PLAN's S14c), kept by the app's rules: `UserTagAdmin`'s
// cascading delete and merge, the tag editor's and the picker's trimmed names, and the picker's and
// the Research rail's writes of one document's tags.

import Foundation
import FRUSCoreKit

/// One of a user's tags, as the store keeps the Mac's `UserTag`.
public struct UserTagRecord: Sendable, Equatable {
    /// The Mac's id, an uppercase `uuidString`.
    public var id: String
    public var name: String
    public var createdAt: Date?
    public var lastModified: Date?
    /// Its version and who made and changed it (S38d), read with it.
    public var version: RecordVersion = .none

    public init(id: String, name: String, createdAt: Date?, lastModified: Date?) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.lastModified = lastModified
    }
}

/// A document's tags, with the version of the set, which the reader changes as one record (S38d).
public struct DocumentTagSet: Sendable, Equatable {
    /// In the order `tags(of:)` gives them, each with its own version.
    public var tags: [UserTagRecord]
    public var version: RecordVersion

    public init(tags: [UserTagRecord], version: RecordVersion) {
        self.tags = tags
        self.version = version
    }
}

/// One of a user's tag assignments, as the store keeps the Mac's `DocumentTagAssignment`: a tag on a
/// document, by the tag's id as it was written, which may name a tag the user no longer has.
public struct TagAssignmentRecord: Sendable, Equatable {
    public var id: String
    public var volumeId: String
    public var documentId: String
    public var tagId: String
    public var createdAt: Date?

    public init(id: String, volumeId: String, documentId: String, tagId: String, createdAt: Date?) {
        self.id = id
        self.volumeId = volumeId
        self.documentId = documentId
        self.tagId = tagId
        self.createdAt = createdAt
    }

    public var document: DocumentKey { DocumentKey(volumeId: volumeId, documentId: documentId) }
}

/// What deleting or merging a tag changed beside the tag itself.
public struct TagChange: Sendable, Equatable {
    /// The documents whose assignment of the tag was deleted or now names the tag it joined, each
    /// once, as `UserTagAdmin` returns them.
    public let documents: [DocumentKey]
    /// How many notes and projects carried the tag's id.
    public let notes: Int
    public let projects: Int
    /// How many saved searches filtered by the tag, and filter by the one it joined since (S42a). A deletion leaves them.
    public var searches = 0
}

/// Why the store refused a change to tags.
public enum TagStoreError: Error, Equatable, CustomStringConvertible {
    /// A name with nothing left once it is trimmed, which the app's editor and picker refuse.
    case emptyName
    /// The user has no tag with this id.
    case tagNotFound(String)
    /// A tag asked to merge into itself.
    case mergeIntoItself

    public var description: String {
        switch self {
        case .emptyName: "a tag's name cannot be empty"
        case .tagNotFound(let id): "no tag has the id \(id)"
        case .mergeIntoItself: "a tag cannot be merged into itself"
        }
    }
}

/// Where a user's tags and their assignments to documents are kept.
public protocol TagStore: Sendable {
    /// The user's tags in the order the app lists them before the reader's own order (S17f): by
    /// name, as `@Query(sort: \UserTag.name)` sorts them, with Foundation's localized standard
    /// comparison, `SortDescriptor`'s for a string, which reads digits as numbers; then by id.
    func tags(of user: String) throws -> [UserTagRecord]
    /// One of the user's tags, or nil.
    func tag(_ id: String, of user: String) throws -> UserTagRecord?
    /// Makes a tag, its name trimmed of white space and new lines, as the app's picker and editor
    /// trim it. Throws `TagStoreError.emptyName` for a name with nothing left.
    @discardableResult func createTag(named name: String, for user: String, at now: Date, by edit: RecordEdit) throws -> UserTagRecord
    /// Renames a tag, trimmed as a new one is. A name that is the tag's already changes nothing,
    /// as the editor's Save leaves it. Here, and in the deletion and the merge, a change made from a version
    /// the tag has moved past is `RecordChanged`, and nothing is written.
    @discardableResult func renameTag(_ id: String, to name: String, for user: String, at now: Date,
                                      by edit: RecordEdit) throws -> UserTagRecord
    /// Deletes a tag as `UserTagAdmin.deleteCascading` does: its id leaves every note's
    /// `userTagIds` and every project's `defaultUserTagIds`, which each changed one records as
    /// modified, and its assignments go with it. Each note, project and document it was on moves to its next
    /// version.
    @discardableResult func deleteTag(_ id: String, for user: String, at now: Date, by edit: RecordEdit) throws -> TagChange
    /// Merges a tag into another as `UserTagAdmin.merge` does: every note and project that names it
    /// names the other once instead, and every assignment of it is the other's; then it is deleted.
    /// A document that carried both keeps the other's assignment, one per document and tag. So does every saved search
    /// of the same space's that filters by it (S42a), which moves to its next version as a note does, with no check:
    /// no page named it.
    @discardableResult func mergeTag(_ id: String, into target: String, for user: String, at now: Date,
                                     by edit: RecordEdit) throws -> TagChange
    /// The tags a document carries, in the order `tags(of:)` gives them. An assignment of a tag the
    /// user no longer has names nothing, as the Research rail shows nothing for one.
    func tags(of document: DocumentKey, for user: String) throws -> [UserTagRecord]
    /// The same, with the version of the set.
    func tagSet(of document: DocumentKey, for user: String) throws -> DocumentTagSet
    /// Every assignment of the user's, each as it was written, in the order the store took them, as an
    /// export reads them (`researchRows`), which stands for the app's fetch of its assignments with no
    /// sort (`@Query`): what Add Documents' Tags tab hands the kit's tag union, as the app's sheet does,
    /// with the user's notes (PLAN's S25d).
    func tagAssignments(of user: String) throws -> [TagAssignmentRecord]
    /// Gives a document exactly these tags, as the tag picker's Done replaces a document's set:
    /// one assignment per tag, a tag it carries already keeping the one it has. Throws
    /// `TagStoreError.tagNotFound` for an id the user has no tag for, changing nothing. Here and in `removeTag`, a
    /// change made from a version of the document's tags it has moved past is `RecordChanged`.
    @discardableResult func setTags(_ ids: [String], of document: DocumentKey, for user: String, at now: Date,
                                    by edit: RecordEdit) throws -> DocumentTagSet
    /// Takes one tag off a document, as the Research rail's × does: every assignment of it there.
    @discardableResult func removeTag(_ id: String, from document: DocumentKey, for user: String,
                                      by edit: RecordEdit) throws -> DocumentTagSet
}

extension RelationalUserStore: TagStore {
    private static let tagColumns = "id, name, created_at, last_modified"

    public func tags(of user: String) throws -> [UserTagRecord] {
        try reading { db in
            try Self.versioned(Self.ordered(try db.query("SELECT \(Self.tagColumns) FROM tags WHERE user_id = ?", [.text(user)])
                .map(Self.tag)), of: user, in: db)
        }
    }

    /// Tags in the order `tags(of:)` gives them.
    static func ordered(_ tags: [UserTagRecord]) -> [UserTagRecord] {
        tags.sorted { a, b in
            switch a.name.localizedStandardCompare(b.name) {
            case .orderedAscending: true
            case .orderedDescending: false
            case .orderedSame: a.id < b.id
            }
        }
    }

    public func tag(_ id: String, of user: String) throws -> UserTagRecord? {
        guard let id = TagReferences.normalized(id) else { return nil }
        return try reading { try Self.tag(id, of: user, in: $0) }
    }

    @discardableResult
    public func createTag(named name: String, for user: String, at now: Date, by edit: RecordEdit) throws -> UserTagRecord {
        let trimmed = try Self.trimmed(name)
        let time = UserStoreDate.rounded(now)
        var tag = UserTagRecord(id: UUID().uuidString, name: trimmed, createdAt: time, lastModified: time)
        try writing { db in
            _ = try db.query("INSERT INTO tags (user_id, \(Self.tagColumns)) VALUES (?, ?, ?, ?, ?)",
                             [.text(user), .text(tag.id), .text(tag.name), .text(UserStoreDate.text(time)),
                              .text(UserStoreDate.text(time))])
            try Self.recordMade(.tag, tag.id, of: user, by: edit, in: db)
            tag.version = try Self.recordVersion(.tag, tag.id, of: user, in: db)
        }
        return tag
    }

    @discardableResult
    public func renameTag(_ id: String, to name: String, for user: String, at now: Date,
                          by edit: RecordEdit) throws -> UserTagRecord {
        let trimmed = try Self.trimmed(name)
        return try writing { db in
            guard let key = TagReferences.normalized(id), var tag = try Self.tag(key, of: user, in: db) else {
                throw TagStoreError.tagNotFound(id)
            }
            try Self.checkVersion(.tag, key, of: user, against: edit, in: db)
            guard tag.name != trimmed else { return tag }
            tag.name = trimmed
            tag.lastModified = UserStoreDate.rounded(now)
            _ = try db.query("UPDATE tags SET name = ?, last_modified = ? WHERE user_id = ? AND id = ?",
                             [.text(trimmed), .text(UserStoreDate.text(now)), .text(user), .text(key)])
            try Self.recordChanged(.tag, key, of: user, by: edit, in: db)
            tag.version = try Self.recordVersion(.tag, key, of: user, in: db)
            return tag
        }
    }

    @discardableResult
    public func deleteTag(_ id: String, for user: String, at now: Date, by edit: RecordEdit) throws -> TagChange {
        try writing { db in
            guard let key = TagReferences.normalized(id), try Self.tag(key, of: user, in: db) != nil else {
                throw TagStoreError.tagNotFound(id)
            }
            try Self.checkVersion(.tag, key, of: user, against: edit, in: db)
            let notes = try Self.rewriteReferences(in: "notes", column: "user_tag_ids", naming: key, for: user, at: now,
                                                   by: edit, db) {
                TagReferences.removing(key, from: $0)
            }
            let documents = try Self.documents(carrying: key, for: user, db)
            _ = try db.query("DELETE FROM tag_assignments WHERE user_id = ? AND upper(tag_id) = ?", [.text(user), .text(key)])
            try Self.copyTagAssignments(of: documents, for: user, in: db)
            try Self.recordsChanged(.documentTags, documents.map(\.recordId), of: user, by: edit, in: db)
            let projects = try Self.rewriteReferences(in: "projects", column: "default_user_tag_ids", naming: key, for: user,
                                                      at: now, by: edit, db) {
                TagReferences.removing(key, from: $0)
            }
            _ = try db.query("DELETE FROM tags WHERE user_id = ? AND id = ?", [.text(user), .text(key)])
            try Self.recordDeleted(.tag, key, of: user, in: db)
            return TagChange(documents: documents, notes: notes, projects: projects)
        }
    }

    @discardableResult
    public func mergeTag(_ id: String, into target: String, for user: String, at now: Date,
                         by edit: RecordEdit) throws -> TagChange {
        try writing { db in
            guard let source = TagReferences.normalized(id), try Self.tag(source, of: user, in: db) != nil else {
                throw TagStoreError.tagNotFound(id)
            }
            guard let survivor = TagReferences.normalized(target), try Self.tag(survivor, of: user, in: db) != nil else {
                throw TagStoreError.tagNotFound(target)
            }
            guard source != survivor else { throw TagStoreError.mergeIntoItself }
            try Self.checkVersion(.tag, source, of: user, against: edit, in: db)
            let notes = try Self.rewriteReferences(in: "notes", column: "user_tag_ids", naming: source, for: user, at: now,
                                                   by: edit, db) {
                TagReferences.repointing(source, to: survivor, in: $0)
            }
            // Each assignment of the source becomes the survivor's, unless the document carries the
            // survivor already: the app re-points both and keeps two, which every reader of them
            // takes as one; the store keeps one per document and tag.
            let rows = try db.query(
                """
                SELECT id, volume_id, document_id FROM tag_assignments WHERE user_id = ? AND upper(tag_id) = ?
                    ORDER BY created_at ASC NULLS FIRST, id
                """, [.text(user), .text(source)])
            var documents: [DocumentKey] = []
            var seen: Set<DocumentKey> = []
            for row in rows {
                let document = DocumentKey(volumeId: row[1].text ?? "", documentId: row[2].text ?? "")
                guard seen.insert(document).inserted else {
                    _ = try db.query("DELETE FROM tag_assignments WHERE user_id = ? AND id = ?", [.text(user), row[0]])
                    continue
                }
                documents.append(document)
                let carries = try db.scalar(
                    """
                    SELECT count(*) FROM tag_assignments
                        WHERE user_id = ? AND volume_id = ? AND document_id = ? AND upper(tag_id) = ?
                    """, [.text(user), .text(document.volumeId), .text(document.documentId), .text(survivor)])?.integer ?? 0
                if carries > 0 {
                    _ = try db.query("DELETE FROM tag_assignments WHERE user_id = ? AND id = ?", [.text(user), row[0]])
                } else {
                    _ = try db.query("UPDATE tag_assignments SET tag_id = ? WHERE user_id = ? AND id = ?",
                                     [.text(survivor), .text(user), row[0]])
                }
            }
            try Self.copyTagAssignments(of: documents, for: user, in: db)
            try Self.recordsChanged(.documentTags, documents.map(\.recordId), of: user, by: edit, in: db)
            let projects = try Self.rewriteReferences(in: "projects", column: "default_user_tag_ids", naming: source,
                                                      for: user, at: now, by: edit, db) {
                TagReferences.repointing(source, to: survivor, in: $0)
            }
            let searches = try Self.repointSavedSearches(from: source, to: survivor, for: user, at: now, by: edit, db)
            _ = try db.query("DELETE FROM tags WHERE user_id = ? AND id = ?", [.text(user), .text(source)])
            try Self.recordDeleted(.tag, source, of: user, in: db)
            return TagChange(documents: documents, notes: notes, projects: projects, searches: searches)
        }
    }

    public func tags(of document: DocumentKey, for user: String) throws -> [UserTagRecord] {
        try reading { try Self.tags(of: document, for: user, in: $0) }
    }

    public func tagSet(of document: DocumentKey, for user: String) throws -> DocumentTagSet {
        try reading { try Self.tagSet(of: document, for: user, in: $0) }
    }

    public func tagAssignments(of user: String) throws -> [TagAssignmentRecord] {
        try reading { db in
            try db.query("SELECT id, volume_id, document_id, tag_id, created_at FROM tag_assignments WHERE user_id = ? ORDER BY rowid",
                         [.text(user)]).map { row in
                TagAssignmentRecord(id: row[0].text ?? "", volumeId: row[1].text ?? "", documentId: row[2].text ?? "",
                                    tagId: row[3].text ?? "", createdAt: row[4].text.flatMap(UserStoreDate.date))
            }
        }
    }

    @discardableResult
    public func setTags(_ ids: [String], of document: DocumentKey, for user: String, at now: Date,
                        by edit: RecordEdit) throws -> DocumentTagSet {
        try writing { db in
            var wanted: [String] = []
            for id in ids {
                guard let key = TagReferences.normalized(id), try Self.tag(key, of: user, in: db) != nil else {
                    throw TagStoreError.tagNotFound(id)
                }
                if !wanted.contains(key) { wanted.append(key) }
            }
            try Self.checkVersion(.documentTags, document.recordId, of: user, against: edit, in: db)
            var changed = false
            let rows = try db.query(
                """
                SELECT id, tag_id FROM tag_assignments WHERE user_id = ? AND volume_id = ? AND document_id = ?
                    ORDER BY created_at ASC NULLS FIRST, id
                """, [.text(user), .text(document.volumeId), .text(document.documentId)])
            var kept: Set<String> = []
            for row in rows {
                let tag = TagReferences.normalized(row[1].text ?? "") ?? (row[1].text ?? "")
                // The oldest assignment of a tag the document keeps stays; any other goes.
                if wanted.contains(tag), kept.insert(tag).inserted { continue }
                _ = try db.query("DELETE FROM tag_assignments WHERE user_id = ? AND id = ?", [.text(user), row[0]])
                changed = true
            }
            for tag in wanted where !kept.contains(tag) {
                changed = true
                _ = try db.query(
                    """
                    INSERT INTO tag_assignments (user_id, id, volume_id, document_id, tag_id, created_at)
                        VALUES (?, ?, ?, ?, ?, ?)
                    """, [.text(user), .text(UUID().uuidString), .text(document.volumeId), .text(document.documentId),
                          .text(tag), .text(UserStoreDate.text(now))])
            }
            try Self.copyTagAssignments(of: [document], for: user, in: db)
            if changed { try Self.recordChanged(.documentTags, document.recordId, of: user, by: edit, in: db) }
            return try Self.tagSet(of: document, for: user, in: db)
        }
    }

    @discardableResult
    public func removeTag(_ id: String, from document: DocumentKey, for user: String,
                          by edit: RecordEdit) throws -> DocumentTagSet {
        try writing { db in
            guard let key = TagReferences.normalized(id), try Self.tag(key, of: user, in: db) != nil else {
                throw TagStoreError.tagNotFound(id)
            }
            try Self.checkVersion(.documentTags, document.recordId, of: user, against: edit, in: db)
            let held = try db.scalar(
                "SELECT count(*) FROM tag_assignments WHERE user_id = ? AND volume_id = ? AND document_id = ? AND upper(tag_id) = ?",
                [.text(user), .text(document.volumeId), .text(document.documentId), .text(key)])?.integer ?? 0
            _ = try db.query(
                "DELETE FROM tag_assignments WHERE user_id = ? AND volume_id = ? AND document_id = ? AND upper(tag_id) = ?",
                [.text(user), .text(document.volumeId), .text(document.documentId), .text(key)])
            try Self.copyTagAssignments(of: [document], for: user, in: db)
            if held > 0 { try Self.recordChanged(.documentTags, document.recordId, of: user, by: edit, in: db) }
            return try Self.tagSet(of: document, for: user, in: db)
        }
    }

    // MARK: Within a transaction

    private static func tag(_ row: [SQLiteValue]) -> UserTagRecord {
        UserTagRecord(id: row[0].text ?? "", name: row[1].text ?? "", createdAt: row[2].text.flatMap(UserStoreDate.date),
                      lastModified: row[3].text.flatMap(UserStoreDate.date))
    }

    private static func tag(_ id: String, of user: String, in db: UserStoreTransaction) throws -> UserTagRecord? {
        try versioned(db.query("SELECT \(tagColumns) FROM tags WHERE user_id = ? AND id = ?", [.text(user), .text(id)]).map(tag),
                      of: user, in: db).first
    }

    private static func tags(of document: DocumentKey, for user: String, in db: UserStoreTransaction) throws -> [UserTagRecord] {
        try versioned(ordered(try db.query(
            """
            SELECT \(tagColumns) FROM tags WHERE user_id = ? AND id IN (
                SELECT upper(tag_id) FROM tag_assignments WHERE user_id = ? AND volume_id = ? AND document_id = ?)
            """, [.text(user), .text(user), .text(document.volumeId), .text(document.documentId)]).map(tag)), of: user, in: db)
    }

    private static func tagSet(of document: DocumentKey, for user: String, in db: UserStoreTransaction) throws -> DocumentTagSet {
        DocumentTagSet(tags: try tags(of: document, for: user, in: db),
                       version: try recordVersion(.documentTags, document.recordId, of: user, in: db))
    }

    /// `tags`, each with its version.
    private static func versioned(_ tags: [UserTagRecord], of user: String, in db: UserStoreTransaction) throws -> [UserTagRecord] {
        let versions = try recordVersions(.tag, of: user, ids: tags.map(\.id), in: db)
        return tags.map { tag in
            var tag = tag
            tag.version = versions[RecordKind.tag.key(tag.id)] ?? .none
            return tag
        }
    }

    /// The documents an assignment of `tag` is on, each once, oldest assignment first.
    private static func documents(carrying tag: String, for user: String, _ db: UserStoreTransaction) throws -> [DocumentKey] {
        var seen: Set<DocumentKey> = []
        return try db.query(
            """
            SELECT volume_id, document_id FROM tag_assignments WHERE user_id = ? AND upper(tag_id) = ?
                ORDER BY created_at ASC NULLS FIRST, id
            """,
            [.text(user), .text(tag)]
        ).compactMap { row in
            let document = DocumentKey(volumeId: row[0].text ?? "", documentId: row[1].text ?? "")
            return seen.insert(document).inserted ? document : nil
        }
    }

    /// Rewrites the id list in `column` of each of the user's rows in `table` that names `tag`, as
    /// `rewrite` gives it, and records the row as modified at `now`, as the app's save stamps a
    /// changed note or project, and as changed by `edit`, its record moving to its next version. A list that does
    /// not decode is left as it is. Returns how many rows changed.
    static func rewriteReferences(in table: String, column: String, naming tag: String, for user: String,
                                          at now: Date, by edit: RecordEdit, _ db: UserStoreTransaction,
                                          _ rewrite: ([String]) -> [String]?) throws -> Int {
        let rows = try db.query(
            "SELECT id, \(column) FROM \(table) WHERE user_id = ? AND \(db.dialect.position(of: "?", in: "upper(\(column))")) > 0",
            [.text(user), .text(tag)])
        var changed = 0
        for row in rows {
            guard let ids = row[1].text.flatMap(TagReferences.decode), let rewritten = rewrite(ids) else { continue }
            _ = try db.query("UPDATE \(table) SET \(column) = ?, last_modified = ? WHERE user_id = ? AND id = ?",
                             [.text(TagReferences.encode(rewritten)), .text(UserStoreDate.text(now)), .text(user), row[0]])
            if let record = RecordKind.record(of: table, ["id": row[0]]) {
                try recordChanged(record.kind, record.id, of: user, by: edit, in: db)
            }
            changed += 1
        }
        return changed
    }

    private static func trimmed(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TagStoreError.emptyName }
        return trimmed
    }
}

/// The app's two rewrites of a list of tag ids, a note's `userTagIds` or a project's
/// `defaultUserTagIds`, kept apart from the SQL.
public enum TagReferences {
    /// An id as the store keeps it, an uppercase `uuidString`; nil for text that is not a UUID.
    public static func normalized(_ id: String) -> String? { UUID(uuidString: id)?.uuidString }

    /// `ids` without `tag`, as `UserTagAdmin.deleteCascading` strips it; nil when they do not name it.
    public static func removing(_ tag: String, from ids: [String]) -> [String]? {
        guard ids.contains(where: { names($0, tag) }) else { return nil }
        return ids.filter { !names($0, tag) }
    }

    /// `ids` with `source` gone and `target` after the rest unless they name it already, as
    /// `UserTagAdmin.merge` re-points them; nil when they do not name `source`.
    public static func repointing(_ source: String, to target: String, in ids: [String]) -> [String]? {
        guard var kept = removing(source, from: ids) else { return nil }
        if !kept.contains(where: { names($0, target) }) { kept.append(target) }
        return kept
    }

    /// `ids` with each `source` replaced by `target` where it stands, each id once, the first kept, as
    /// `ProjectAdminService.merge` re-points an Archives Visit's projects, whose first is its owner, and
    /// `SavedSearch.repointTag` a saved search's tags;
    /// nil when they do not name `source`.
    public static func replacing(_ source: String, with target: String, in ids: [String]) -> [String]? {
        guard ids.contains(where: { names($0, source) }) else { return nil }
        var kept: [String] = []
        for id in ids.map({ names($0, source) ? target : $0 }) where !kept.contains(where: { names($0, normalized(id) ?? id) }) {
            kept.append(id)
        }
        return kept
    }

    /// A list as the store holds it, JSON text of strings.
    public static func decode(_ text: String) -> [String]? {
        try? JSONDecoder().decode([String].self, from: Data(text.utf8))
    }

    public static func encode(_ ids: [String]) -> String {
        (try? JSONEncoder().encode(ids)).map { String(decoding: $0, as: UTF8.self) } ?? "[]"
    }

    private static func names(_ id: String, _ tag: String) -> Bool { (normalized(id) ?? id) == tag }
}
