// Copies and the inbox (PLAN's S39b), migration 14: a record copied to another of a person's spaces (*Copy to…*), and a
// copy sent to a teammate (*Send a Copy to…*), which waits in their inbox until they keep it, as a record of their own,
// or dismiss it. What goes with a record, the ids a copy takes and what becomes of what it names are the API's to say
// (Sources/FRUSLightAPI/CopyPlan.swift): it reads both spaces, and gives the rows to write, inside the one transaction
// that writes them, so that a copy is of the record as it stands, and comes whole or not at all. The roles a copy takes,
// to read the one space and to add to the other, are read in that transaction too, so that someone taken out of a team
// while their request waited copies nothing out of it, or into it. Nothing joins a copy and its original afterwards.
// Written once, on `RelationalUserStore`, in SQL both stores read.

import Foundation
import FRUSCoreKit

/// A space's rows as a copy reads them, inside the transaction that writes it: those it asks for alone, since a space
/// may hold many thousands.
public struct SpaceRows {
    /// The space's id, a person's or a team's.
    public let space: String
    let db: UserStoreTransaction

    /// How many ids one statement names at most.
    private static let idsAtOnce = 500

    /// The rows of `table` whose `column` holds one of `ids`, each in any letter case, in the order the store took them.
    public func rows(_ table: String, _ column: String = "id", in ids: Set<UUID>) throws -> [ExportRow] {
        try read(table, "upper(\(column))", in: ids.map(\.uuidString)).sorted { $0.position < $1.position }
    }

    /// The rows of `table`, one whose rows are each on a document, that are on any of `documents`, in the order the store
    /// took them.
    public func rows(_ table: String, on documents: Set<DocumentKey>) throws -> [ExportRow] {
        try Dictionary(grouping: documents, by: \.volumeId).flatMap { volume, inIt in
            try read(table, "document_id", in: inIt.map(\.documentId), where: "volume_id = ?", [.text(volume)])
        }.sorted { $0.position < $1.position }
    }

    /// Every row of `table`.
    public func rows(_ table: String) throws -> [ExportRow] { try read(table, where: "1 = 1", []) }

    /// The rows that `clause` holds and whose `column` is one of `keys`, so many keys to a statement.
    private func read(_ table: String, _ column: String, in keys: [String], where clause: String = "1 = 1",
                      _ bindings: [SQLiteValue] = []) throws -> [ExportRow] {
        try stride(from: 0, to: keys.count, by: Self.idsAtOnce).flatMap { start in
            let some = keys[start..<min(start + Self.idsAtOnce, keys.count)]
            return try read(table, where: "\(clause) AND \(column) IN (\(some.map { _ in "?" }.joined(separator: ", ")))",
                            bindings + some.map { .text($0) })
        }
    }

    private func read(_ name: String, where clause: String, _ bindings: [SQLiteValue]) throws -> [ExportRow] {
        guard let table = UserStoreSchema.erased.first(where: { $0.name == name }) else { throw ResearchImportError.unknownTable(name) }
        return try RelationalUserStore.rows(of: table, where: "user_id = ? AND \(clause)", [.text(space)] + bindings, in: db)
    }
}

/// What a copy writes in the space it goes to, each row a new one, and what its caller makes of it.
public struct CopyWrites<Answer> {
    public var writes: [ImportWrite]
    public var answer: Answer

    public init(_ writes: [ImportWrite], answer: Answer) {
        self.writes = writes
        self.answer = answer
    }
}

/// A copy as it waits in an inbox: which record it is, and that record with what goes with it, as they were when it was
/// sent.
public struct SentCopy: Sendable, Equatable {
    public var recordKind: RecordKind
    /// The record's id where it was taken from, by which `payload` holds it.
    public var recordID: String
    /// What the inbox shows of it, as the API writes it.
    public var about: String
    /// The record and what goes with it, as the kit's export writes them.
    public var payload: String

    public init(recordKind: RecordKind, recordID: String, about: String, payload: String) {
        self.recordKind = recordKind
        self.recordID = recordID
        self.about = about
        self.payload = payload
    }
}

/// One thing that waits in a person's inbox, as its list shows it.
public struct InboxItem: Sendable, Equatable {
    /// What a row of `inbox` is.
    public enum Kind: String, Sendable, Codable, CaseIterable {
        /// A copy of a record that a teammate sent (S39b).
        case copy
    }

    public var id: String
    public var kind: Kind
    /// Who sent it, by the name they show now.
    public var sender: RecordAuthor?
    public var sentAt: Date?
    /// The name of the team it was taken from, for someone in that team: no other is told whose it was.
    public var team: String?
    /// The kind of record a copy is of.
    public var recordKind: RecordKind?
    /// What the list shows of it, as the API wrote it.
    public var about: String
}

/// Why the store refused a copy, of which nothing was written.
public enum CopyStoreError: Error, Equatable, CustomStringConvertible {
    /// The person may not read the space the record is in: a team they're not in, or no longer.
    case cannotRead(space: String)
    /// The person is not in the space the copy was to go to.
    case notInSpace(String)
    /// They're in it, with a role that adds nothing there.
    case cannotAdd(space: String, name: String)
    /// The person a copy was to be sent to is in no team of the sender's, or can't sign in.
    case notATeammate(String)
    /// As many copies as an inbox takes wait in theirs already.
    case inboxFull(String, limit: Int)
    /// Nothing waits in the person's inbox under this id: they've answered it, or it went.
    case notWaiting(String)

    public var description: String {
        switch self {
        case .cannotRead(let space): "They can't read \(space)."
        case .notInSpace(let space): "They aren't in \(space)."
        case .cannotAdd(_, let name): "Their role in \(name) adds nothing there."
        case .notATeammate(let person): "\(person) is in no team of theirs."
        case .inboxFull(let person, let limit): "\(limit) copies wait in the inbox of \(person) already."
        case .notWaiting(let id): "Nothing waits in the inbox under \(id)."
        }
    }
}

/// Where a record is copied from one space to another, and where what is sent to a person waits (migration 14).
public protocol CopyStore: Sendable {
    /// Copies a record from the space `source` to the space `target`, as `person` asks, in one transaction: `plan` reads
    /// both and gives the rows to write, each new, and the answer to give; each record it adds was made by `person` at
    /// `time`. The person must read the one space, their own or a team's they're in, else `CopyStoreError.cannotRead`, and
    /// change the other's records, their own or a team's where they're an editor or a manager, else `notInSpace` or
    /// `cannotAdd`. Throws what `plan` throws too, and writes nothing then.
    @discardableResult
    func copyRecord<Answer>(from source: String, to target: String, by person: String, at time: Date,
                            _ plan: (_ source: SpaceRows, _ target: SpaceRows) throws -> CopyWrites<Answer>) throws -> Answer
    /// Puts a copy of a record of the space `source` in the inbox of `recipient`, as `sender` sends it, in one transaction:
    /// `pack` reads the space and gives the copy, and the answer to give. The sender must read the space, else `cannotRead`;
    /// the recipient must be someone else in a team of theirs who can sign in, by `auth`, else `notATeammate`, whether the
    /// server knows them or not; and fewer than `RelationalUserStore.copiesWaitingLimit` copies must wait there, else
    /// `inboxFull`.
    @discardableResult
    func sendCopy<Answer>(from source: String, to recipient: String, by sender: String, signingInBy auth: ServerConfiguration.Auth,
                          at time: Date, _ pack: (SpaceRows) throws -> (copy: SentCopy, answer: Answer)) throws -> Answer
    /// Everyone who is in a team with `person` and can sign in, by `auth`, but themself, each once, by name: whom they may
    /// send a copy to.
    func teammates(of person: String, signingInBy auth: ServerConfiguration.Auth) throws -> [RecordAuthor]
    /// What waits in the inbox of `person`, the newest first.
    func inbox(of person: String) throws -> [InboxItem]
    /// How many things wait there.
    func inboxCount(of person: String) throws -> Int
    /// Keeps the copy `id` that waits in the inbox of `person`: writes it in their own space, as `copyRecord` writes one, made
    /// by them at `time`, and takes it out of the inbox, in one transaction. `notWaiting` when no such copy waits.
    @discardableResult
    func keepCopy<Answer>(_ id: String, for person: String, at time: Date,
                          _ plan: (_ copy: SentCopy, _ target: SpaceRows) throws -> CopyWrites<Answer>) throws -> Answer
    /// Takes `id` out of the inbox of `person`, kept nowhere; false when nothing waits under it.
    @discardableResult
    func dismissInboxItem(_ id: String, for person: String) throws -> Bool
}

extension RelationalUserStore: CopyStore {
    /// The inbox's table (migration 14), whose rows an erasure takes with the research of the person whose inbox they're in,
    /// or of the space they were taken from.
    public static let inboxTable = "inbox"
    /// How many copies wait in one person's inbox at most, so that no one fills the store by sending.
    public static let copiesWaitingLimit = 200
    /// How many documents a copy may be on for what the search reads of them to be made again one by one; past it, the
    /// whole space's is, as an import makes it.
    private static let documentsRefreshedAlone = 50

    @discardableResult
    public func copyRecord<Answer>(from source: String, to target: String, by person: String, at time: Date,
                                   _ plan: (_ source: SpaceRows, _ target: SpaceRows) throws -> CopyWrites<Answer>) throws -> Answer {
        try writing { db in
            guard try Self.standing(of: person, in: source, db) != nil else { throw CopyStoreError.cannotRead(space: source) }
            guard let role = try Self.standing(of: person, in: target, db) else { throw CopyStoreError.notInSpace(target) }
            guard role.held.contains(.editor) else {
                let name = try db.scalar("SELECT display_name FROM users WHERE user_id = ?", [.text(target)])?.text
                throw CopyStoreError.cannotAdd(space: target, name: name ?? target)
            }
            let copy = try plan(SpaceRows(space: source, db: db), SpaceRows(space: target, db: db))
            try Self.add(copy.writes, to: target, by: RecordEdit(by: person, at: time), in: db)
            return copy.answer
        }
    }

    @discardableResult
    public func sendCopy<Answer>(from source: String, to recipient: String, by sender: String,
                                 signingInBy auth: ServerConfiguration.Auth, at time: Date,
                                 _ pack: (SpaceRows) throws -> (copy: SentCopy, answer: Answer)) throws -> Answer {
        try writing(outsideSearch: true) { db in
            guard try Self.standing(of: sender, in: source, db) != nil else { throw CopyStoreError.cannotRead(space: source) }
            guard try !Self.teammates(of: sender, signingInBy: auth, named: recipient, in: db).isEmpty else {
                throw CopyStoreError.notATeammate(recipient)
            }
            let waiting = try db.scalar("SELECT count(*) FROM inbox WHERE user_id = ? AND kind = ?",
                                        [.text(recipient), .text(InboxItem.Kind.copy.rawValue)])?.integer ?? 0
            guard waiting < Self.copiesWaitingLimit else {
                throw CopyStoreError.inboxFull(recipient, limit: Self.copiesWaitingLimit)
            }
            let (copy, answer) = try pack(SpaceRows(space: source, db: db))
            _ = try db.query(
                """
                INSERT INTO inbox (user_id, id, space_id, kind, record_kind, record_id, about, payload, made_by, made_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, [.text(recipient), .text(UUID().uuidString), .text(source), .text(InboxItem.Kind.copy.rawValue),
                      .text(copy.recordKind.rawValue), .text(copy.recordID), .text(copy.about), .text(copy.payload), .text(sender),
                      .text(UserStoreDate.text(time))])
            return answer
        }
    }

    public func teammates(of person: String, signingInBy auth: ServerConfiguration.Auth) throws -> [RecordAuthor] {
        try reading { db in try Self.teammates(of: person, signingInBy: auth, in: db) }
            .sorted { Self.byName(($0.name, $0.id), ($1.name, $1.id)) }
    }

    public func inbox(of person: String) throws -> [InboxItem] {
        try reading { db in
            try db.query(
                """
                SELECT i.id, i.kind, i.made_by, s.display_name, i.made_at, t.display_name, i.record_kind, i.about
                    FROM inbox i LEFT JOIN users s ON s.user_id = i.made_by
                    LEFT JOIN members m ON m.space_id = i.space_id AND m.member_id = i.user_id
                    LEFT JOIN users t ON t.user_id = m.space_id
                    WHERE i.user_id = ? ORDER BY i.made_at DESC, i.id
                """, [.text(person)]).compactMap { row -> InboxItem? in
                    guard let id = row[0].text, let kind = row[1].text.flatMap(InboxItem.Kind.init(rawValue:)) else { return nil }
                    return InboxItem(id: id, kind: kind, sender: row[2].text.map { RecordAuthor(id: $0, name: row[3].text ?? $0) },
                                     sentAt: row[4].text.flatMap(UserStoreDate.date), team: row[5].text,
                                     recordKind: row[6].text.flatMap(RecordKind.init(rawValue:)), about: row[7].text ?? "")
                }
        }
    }

    public func inboxCount(of person: String) throws -> Int {
        try reading { db in Int(try db.scalar("SELECT count(*) FROM inbox WHERE user_id = ?", [.text(person)])?.integer ?? 0) }
    }

    @discardableResult
    public func keepCopy<Answer>(_ id: String, for person: String, at time: Date,
                                 _ plan: (_ copy: SentCopy, _ target: SpaceRows) throws -> CopyWrites<Answer>) throws -> Answer {
        try writing { db in
            let row = try db.query(
                "SELECT id, record_kind, record_id, about, payload FROM inbox WHERE user_id = ? AND upper(id) = upper(?) AND kind = ?",
                [.text(person), .text(id), .text(InboxItem.Kind.copy.rawValue)]).first
            guard let row, let kind = row[1].text.flatMap(RecordKind.init(rawValue:)), let record = row[2].text,
                  let payload = row[4].text else { throw CopyStoreError.notWaiting(id) }
            let copy = try plan(SentCopy(recordKind: kind, recordID: record, about: row[3].text ?? "", payload: payload),
                                SpaceRows(space: person, db: db))
            try Self.add(copy.writes, to: person, by: RecordEdit(by: person, at: time), in: db)
            _ = try db.query("DELETE FROM inbox WHERE user_id = ? AND id = ?", [.text(person), row[0]])
            return copy.answer
        }
    }

    @discardableResult
    public func dismissInboxItem(_ id: String, for person: String) throws -> Bool {
        try writing(outsideSearch: true) { db in
            let keys: [SQLiteValue] = [.text(person), .text(id)]
            guard try db.scalar("SELECT 1 FROM inbox WHERE user_id = ? AND upper(id) = upper(?)", keys) != nil else { return false }
            _ = try db.query("DELETE FROM inbox WHERE user_id = ? AND upper(id) = upper(?)", keys)
            return true
        }
    }

    // MARK: Within a transaction

    /// The role `person` holds in `space`: each of them in their own, and in a team's the one its members' table gives them,
    /// or nil, whatever a request found before this transaction began.
    private static func standing(of person: String, in space: String, _ db: UserStoreTransaction) throws -> TeamRole? {
        try space == person ? .manager : role(of: person, in: space, db)
    }

    /// Those in a team with `person` who can sign in, by `auth`, as `TeamMember.canSignIn` says, but themself: all of them, or
    /// the one `named`.
    private static func teammates(of person: String, signingInBy auth: ServerConfiguration.Auth, named: String? = nil,
                                  in db: UserStoreTransaction) throws -> [RecordAuthor] {
        try db.query(
            """
            SELECT DISTINCT p.user_id, p.display_name FROM members mine
                JOIN users t ON t.user_id = mine.space_id AND t.kind = 'team'
                JOIN members theirs ON theirs.space_id = mine.space_id
                JOIN users p ON p.user_id = theirs.member_id
                WHERE mine.member_id = ? AND theirs.member_id <> ?\(named == nil ? "" : " AND theirs.member_id = ?")\
            \(auth == .local ? " AND p.password_hash IS NOT NULL AND p.disabled_at IS NULL" : "")
            """, [.text(person), .text(person)] + (named.map { [.text($0)] } ?? []))
            .compactMap { row in row[0].text.map { RecordAuthor(id: $0, name: row[1].text ?? $0) } }
    }

    /// Adds a copy's rows to `space`, each record made by `edit`'s author, and makes again what the kit's search reads of the
    /// documents they're on.
    private static func add(_ copy: [ImportWrite], to space: String, by edit: RecordEdit, in db: UserStoreTransaction) throws {
        _ = try write(copy, over: ResearchRows(), for: space, by: edit, in: db)
        func documents(of tables: Set<String>) -> Set<DocumentKey> {
            Set(copy.filter { tables.contains($0.table) }.compactMap { write in
                guard let volume = write.row.values["volume_id"]?.text, let document = write.row.values["document_id"]?.text else { return nil }
                return DocumentKey(volumeId: volume, documentId: document)
            })
        }
        let written = documents(of: ["notes", "summaries"]), tagged = documents(of: ["tag_assignments"])
        guard written.count + tagged.count <= documentsRefreshedAlone else {
            _ = try rebuildSearch(for: space, in: db)
            return
        }
        for document in written { try refreshSearch(of: document, for: space, in: db) }
        try copyTagAssignments(of: Array(tagged), for: space, in: db)
    }
}
