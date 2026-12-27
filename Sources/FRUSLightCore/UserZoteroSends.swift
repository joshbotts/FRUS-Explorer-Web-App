// The sends to Zotero that stopped part-way (PLAN's S35b): each user's, kept in `zotero_sends` (migration 11) as the
// app's `ZoteroSendProgressStore` keeps a device's in its files (FRUS-Explorer#2056, which answers #1923), so that a send
// can be finished from where it stopped, with nothing written twice. A record is the app's `StoppedZoteroSend`, mirrored
// here with its two rules for the export history, which `ZoteroSendParityTests` holds to the app's source. The app's
// store's rules, mirrored too: one record for each subject and Zotero account; a record kept as the send goes, so that a
// send the server did not live to see end can be finished; one that holds nothing to finish, or has passed its
// progress's `expiresAt`, dropped when it is read; every one of a user's dropped when their Zotero key is removed, as the
// app's Disconnect drops them. The server also drops, at each send, every record past its time, so that none outlives
// its 12 hours by long. And, the web's own: a record is offered for the stored key it was sent with, since the server
// learns which Zotero account a key is only by a send. Since S38b a record names the space whose collection or document
// was sent, a person's own or a team's, since an import keeps each record's id, so that one collection's id can be in
// two spaces; the record stays the sender's, with their key. Written once, on `RelationalUserStore`, in SQL both stores
// read; no write touches what the kit's search reads.

import FRUSCoreKit
import Foundation

/// What a send to Zotero was of (`ZoteroSendProgressStore.Subject`): a collection, from its export sheet, or one
/// document, from Cite.
public enum ZoteroSendSubject: Hashable, Sendable {
    /// A collection's send, by the collection's id.
    case collection(UUID)
    /// One document's send.
    case document(volumeId: String, documentId: String)

    /// What the store keeps its records under: `collection:` and the collection's id, or `document:` and the
    /// document's `volumeId/documentId`, as the app's file names carry them, so that no two subjects share one.
    public var key: String {
        switch self {
        case .collection(let id): "collection:" + id.uuidString
        case .document(let volumeId, let documentId): "document:\(volumeId)/\(documentId)"
        }
    }
}

/// A send to Zotero that stopped part-way, as the server keeps it so that its user can finish it: the app's
/// `StoppedZoteroSend`, how far the send got, why it stopped, and how many of the documents it sent the export history
/// counts.
public struct StoppedZoteroSend: Equatable, Sendable {
    /// How far the send got, which a finish resumes from (`ZoteroAPIClient.send(…, resuming:)`).
    public var progress: ZoteroSendProgress
    /// The sentence the send stopped with, in the server's words, or nil when the server ended before the send did.
    public var reason: String?
    /// How many of the documents the send wrote are counted in the export history already, so that a finish records the
    /// rest and the history's rows add up to the whole send. Always 0 for a document's send from Cite, which records no
    /// history.
    public var recordedItemCount: Int

    public init(progress: ZoteroSendProgress, reason: String?, recordedItemCount: Int) {
        self.progress = progress
        self.reason = reason
        self.recordedItemCount = recordedItemCount
    }

    /// What a collection's send that stopped with `stopped` leaves (`StoppedZoteroSend.afterStop`), when it ran from
    /// `earlier` (a finish) or from nothing: the documents the export history has yet to count, recorded at once as a
    /// `zotero-api` row when there are any, and the record to keep, with `reason`, the stop's sentence in the server's
    /// words, which counts them as recorded.
    public static func afterStop(_ stopped: ZoteroSendStopped, reason: String?,
                                 earlier: StoppedZoteroSend?) -> (historyCount: Int, record: StoppedZoteroSend) {
        let written = stopped.progress.writtenItemCount
        let record = StoppedZoteroSend(progress: stopped.progress, reason: reason, recordedItemCount: written)
        return (max(0, written - (earlier?.recordedItemCount ?? 0)), record)
    }

    /// The documents the export history has yet to count when a collection's send adds `addedItems`
    /// (`StoppedZoteroSend.historyCount(finishing:with:)`): all it added, for a new send; for a finish of `earlier`, also
    /// those the stopped send wrote that no row counts, as when the server ended before the send did.
    public static func historyCount(finishing earlier: StoppedZoteroSend?, addedItems: Int) -> Int {
        let unrecorded = (earlier?.progress.writtenItemCount ?? 0) - (earlier?.recordedItemCount ?? 0)
        return max(0, unrecorded) + addedItems
    }
}

/// What the store keeps of each user's sends to Zotero that stopped part-way. A subject is sent from a space, `space`,
/// the user's own or a team's they are in (S38b).
public protocol ZoteroSendStore: Sendable {
    /// The stopped send of `subject` in `space` to the Zotero account `zoteroUserID` that `user` keeps, which a finish may
    /// start from at `now` (`ZoteroSendProgressStore.load`), or nil: when there is none, and when it holds nothing to
    /// finish, has passed its `expiresAt` or cannot be read, which also drops it.
    func stoppedZoteroSend(of subject: ZoteroSendSubject, in space: String, to zoteroUserID: Int, for user: String,
                           at now: Date) throws -> StoppedZoteroSend?
    /// The stopped send of `subject` in `space` that `user` keeps for their stored Zotero key of `keyUpdatedAt`, the key it
    /// was sent with, or that a send since found to be its account's, which a finish may start from at `now`; nil as above.
    func stoppedZoteroSend(of subject: ZoteroSendSubject, in space: String, sentWithKeyOf keyUpdatedAt: Date, for user: String,
                           at now: Date) throws -> StoppedZoteroSend?
    /// Keeps `record` as `user`'s stopped send of `subject` in `space` to its progress's account, sent with their stored
    /// Zotero key of `keyUpdatedAt` (`ZoteroSendProgressStore.save`), in place of the one kept; a record whose progress holds
    /// nothing to finish is dropped instead. It is kept only while `user` keeps a Zotero key and, for a team's `space`, is a
    /// member of it, each read in the transaction that writes it, which a key's removal, a member's (S39c) and an erasure
    /// wait for as it waits for them: a send whose key was taken away, or whose sender left the team, keeps nothing after,
    /// as the removal took their stopped sends with it. Gives whether it was kept.
    @discardableResult
    func keepZoteroSend(_ record: StoppedZoteroSend, of subject: ZoteroSendSubject, in space: String, keyUpdatedAt: Date,
                        for user: String) throws -> Bool
    /// Marks every stopped send of `user`'s to the Zotero account `zoteroUserID` as sent with their stored key of
    /// `keyUpdatedAt`, which a send has just found to be that account's, so that each is offered for it.
    func markZoteroSends(to zoteroUserID: Int, keyUpdatedAt: Date, for user: String) throws
    /// Drops `user`'s stopped send of `subject` in `space` to the account `zoteroUserID` (`ZoteroSendProgressStore.remove`):
    /// its send finished.
    func removeZoteroSend(of subject: ZoteroSendSubject, in space: String, to zoteroUserID: Int, for user: String) throws
    /// Drops every stopped send of `user`'s, as disconnecting Zotero does (`ZoteroSendProgressStore.removeAll`), and gives
    /// how many there were.
    @discardableResult
    func removeZoteroSends(of user: String) throws -> Int
    /// Drops every user's stopped sends that have passed their `expiresAt` at `now`, and gives how many there were.
    @discardableResult
    func pruneZoteroSends(at now: Date) throws -> Int
}

extension RelationalUserStore: ZoteroSendStore {
    /// The stopped sends' table, which an erasure of a user's research empties of theirs too.
    public static let zoteroSendsTable = "zotero_sends"

    private static let zoteroSendColumns = "zotero_user_id, progress, reason, recorded_item_count, expires_at"

    public func stoppedZoteroSend(of subject: ZoteroSendSubject, in space: String, to zoteroUserID: Int, for user: String,
                                  at now: Date) throws -> StoppedZoteroSend? {
        try finishable(where: "subject = ? AND zotero_user_id = ?", [.text(subject.key), .integer(Int64(zoteroUserID))],
                       in: space, for: user, at: now)
    }

    public func stoppedZoteroSend(of subject: ZoteroSendSubject, in space: String, sentWithKeyOf keyUpdatedAt: Date,
                                  for user: String, at now: Date) throws -> StoppedZoteroSend? {
        try finishable(where: "subject = ? AND key_updated_at = ?",
                       [.text(subject.key), .text(UserStoreDate.text(keyUpdatedAt))], in: space, for: user, at: now)
    }

    @discardableResult
    public func keepZoteroSend(_ record: StoppedZoteroSend, of subject: ZoteroSendSubject, in space: String, keyUpdatedAt: Date,
                               for user: String) throws -> Bool {
        let account = Int64(record.progress.userID)
        guard !record.progress.isEmpty else {
            try removeZoteroSend(of: subject, in: space, to: record.progress.userID, for: user)
            return false
        }
        let progress = try Self.progressEncoder.encode(record.progress)
        return try writing(outsideSearch: true) { db in
            guard try db.scalar("SELECT 1 FROM secrets WHERE user_id = ? AND name = ?",
                                [.text(user), .text(SecretName.zotero.rawValue)]) != nil else { return false }
            guard try space == user || Self.isMember(user, of: space, in: db) else { return false }
            _ = try db.query("DELETE FROM zotero_sends WHERE user_id = ? AND space_id = ? AND subject = ? AND zotero_user_id = ?",
                             [.text(user), .text(space), .text(subject.key), .integer(account)])
            _ = try db.query("""
                INSERT INTO zotero_sends (user_id, subject, zotero_user_id, progress, reason, recorded_item_count, key_updated_at,
                                          expires_at, space_id)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, [.text(user), .text(subject.key), .integer(account), .text(String(decoding: progress, as: UTF8.self)),
                      record.reason.map(SQLiteValue.text) ?? .null, .integer(Int64(record.recordedItemCount)),
                      .text(UserStoreDate.text(keyUpdatedAt)), .text(UserStoreDate.text(record.progress.expiresAt)), .text(space)])
            return true
        }
    }

    public func markZoteroSends(to zoteroUserID: Int, keyUpdatedAt: Date, for user: String) throws {
        try writing(outsideSearch: true) { db in
            _ = try db.query("UPDATE zotero_sends SET key_updated_at = ? WHERE user_id = ? AND zotero_user_id = ?",
                             [.text(UserStoreDate.text(keyUpdatedAt)), .text(user), .integer(Int64(zoteroUserID))])
        }
    }

    public func removeZoteroSend(of subject: ZoteroSendSubject, in space: String, to zoteroUserID: Int, for user: String) throws {
        try writing(outsideSearch: true) { db in
            _ = try db.query("DELETE FROM zotero_sends WHERE user_id = ? AND space_id = ? AND subject = ? AND zotero_user_id = ?",
                             [.text(user), .text(space), .text(subject.key), .integer(Int64(zoteroUserID))])
        }
    }

    @discardableResult
    public func removeZoteroSends(of user: String) throws -> Int {
        try writing(outsideSearch: true) { db in
            let held = Int(try db.scalar("SELECT count(*) FROM zotero_sends WHERE user_id = ?", [.text(user)])?.integer ?? 0)
            _ = try db.query("DELETE FROM zotero_sends WHERE user_id = ?", [.text(user)])
            return held
        }
    }

    @discardableResult
    public func pruneZoteroSends(at now: Date) throws -> Int {
        let time = SQLiteValue.text(UserStoreDate.text(now))
        return try writing(outsideSearch: true) { db in
            let held = Int(try db.scalar("SELECT count(*) FROM zotero_sends WHERE expires_at <= ?", [time])?.integer ?? 0)
            if held > 0 { _ = try db.query("DELETE FROM zotero_sends WHERE expires_at <= ?", [time]) }
            return held
        }
    }

    /// The kit's progress as the app's file encodes it, its keys sorted so that one progress is always one text.
    private static let progressEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// The record of `user`'s in `space` matched by `clause` that a finish may start from at `now`, the newest kept if two
    /// are; one that cannot be finished is dropped, as the app's `load` drops its file.
    private func finishable(where clause: String, _ bindings: [SQLiteValue], in space: String, for user: String,
                            at now: Date) throws -> StoppedZoteroSend? {
        let rows = try reading { db in
            try db.query(
                "SELECT \(Self.zoteroSendColumns), subject FROM zotero_sends WHERE user_id = ? AND space_id = ? AND \(clause) ORDER BY rowid DESC",
                [.text(user), .text(space)] + bindings)
        }
        for row in rows {
            guard let account = row[0].integer, let subject = row[5].text else { continue }
            if let record = Self.stoppedSend(row), record.progress.canFinish(for: Int(account), at: now) { return record }
            try writing(outsideSearch: true) { db in
                _ = try db.query("DELETE FROM zotero_sends WHERE user_id = ? AND space_id = ? AND subject = ? AND zotero_user_id = ?",
                                 [.text(user), .text(space), .text(subject), .integer(account)])
            }
        }
        return nil
    }

    /// A row as the app's record, or nil for one whose progress cannot be read, which the app's `load`, decoding its file
    /// whole, would drop.
    private static func stoppedSend(_ row: [SQLiteValue]) -> StoppedZoteroSend? {
        guard let text = row[1].text,
              let progress = try? JSONDecoder().decode(ZoteroSendProgress.self, from: Data(text.utf8)),
              let recorded = row[3].integer
        else { return nil }
        return StoppedZoteroSend(progress: progress, reason: row[2].text, recordedItemCount: Int(recorded))
    }
}
