// The sends to Zotero that stopped part-way (PLAN's S35b), as the user store keeps them on every store
// `UserStoreKind.available` names: one record for each user, subject and Zotero account, kept in place of the one before;
// one that holds nothing to finish never kept, nor one for a user who keeps no Zotero key; one past its progress's
// `expiresAt`, or that cannot be read, dropped when it is read and pruned at a send; one offered for the stored key it
// was sent with, or that a send since found to be its account's; every one of a user's dropped as the app's Disconnect
// drops them; and the two rules the export history counts a collection's send by, mirrored from the app's
// `StoppedZoteroSend`.

@testable import FRUSLightCore
import FRUSCoreKit
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct UserZoteroSendTests {
    static let now = Date(timeIntervalSince1970: 1_796_774_400)  // 2026-12-09T00:00:00Z
    static let key = Date(timeIntervalSince1970: 1_796_700_000.123)
    static let collection = ZoteroSendSubject.collection(UUID(uuidString: "C0000000-0000-4000-8000-0000000000A1")!)
    static let document = ZoteroSendSubject.document(volumeId: "frus1961-63v06", documentId: "d12")

    /// A progress of the kit's, as a stopped send's: the account `account`, the documents `written` with their notes, and
    /// the write `inFlight` names, first sent at `sent`, if any. The kit makes one only as a send goes, so a test decodes
    /// one, in the coding the app's file and the store keep it in.
    static func progress(account: Int, collectionKey: String? = "C0000001", written: [(url: String, notes: Int)] = [],
                         inFlight: String? = nil, sent: Date? = nil, at updated: Date = now) throws -> ZoteroSendProgress {
        var object: [String: Any] = ["userID": account, "updatedAt": updated.timeIntervalSinceReferenceDate]
        if let collectionKey { object["collectionKey"] = collectionKey }
        object["written"] = written.enumerated().map { index, item -> [String: Any] in
            ["identity": ["name": item.url, "occurrence": 1], "key": String(format: "I%07d", index + 1),
             "noteDigests": (0 ..< item.notes).map { String(repeating: String($0), count: 64) }]
        }
        if let inFlight {
            object["inFlight"] = ["kind": inFlight, "writeToken": "0123456789abcdef0123456789abcdef",
                                  "firstSentAt": (sent ?? updated).timeIntervalSinceReferenceDate,
                                  "items": [] as [Any], "notes": [] as [Any]]
        }
        return try JSONDecoder().decode(ZoteroSendProgress.self, from: JSONSerialization.data(withJSONObject: object))
    }

    /// `count` documents' addresses, the first `notes` of them with a note each.
    static func documents(_ count: Int, notes: Int = 0) -> [(url: String, notes: Int)] {
        (1 ... count).map { ("https://history.state.gov/historicaldocuments/frus1961-63v06/d\($0)", $0 <= notes ? 1 : 0) }
    }

    /// A store with the users `erin` and `frank`, each keeping a Zotero key, set at `key`.
    static func open(_ kind: UserStoreKind) async throws -> (RelationalUserStore, UserStoreRows, TestUserStore) {
        let (store, rows, test) = try await UserTagTests.open(kind)
        for user in ["erin", "frank"] {
            try store.addAccount(user, displayName: user.capitalized, role: .reader, passwordHash: "h", at: now)
            try store.setSecret([1, 2, 3], keyID: "k", named: SecretName.zotero.rawValue, of: .user(user), at: key)
        }
        return (store, rows, test)
    }

    /// A record is kept for its user, subject and account, read back as it was kept, and kept again in place of the one
    /// before; another user, subject or account reads none.
    @Test(arguments: UserStoreKind.available) func aStoppedSendIsKeptForItsUserSubjectAndAccount(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let first = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(50, notes: 3)),
                                      reason: "Zotero is having trouble right now (error 503). Try again later.", recordedItemCount: 50)
        try store.keepZoteroSend(first, of: Self.collection, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", to: 4210, for: "erin", at: Self.now) == first)
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", sentWithKeyOf: Self.key, for: "erin", at: Self.now) == first)
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "frank", to: 4210, for: "frank", at: Self.now) == nil, "another user's")
        #expect(try store.stoppedZoteroSend(of: Self.document, in: "erin", to: 4210, for: "erin", at: Self.now) == nil, "another subject's")
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", to: 4211, for: "erin", at: Self.now) == nil, "another account's")
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", to: 4210, for: "erin", at: Self.now) == first,
                "and reading another account's drops nothing of this one")

        let later = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(75, notes: 3),
                                                                  inFlight: "items", at: Self.now.addingTimeInterval(60)),
                                      reason: nil, recordedItemCount: 50)
        try store.keepZoteroSend(later, of: Self.collection, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", to: 4210, for: "erin", at: Self.now) == later, "in place of the first")
        #expect(try rows.stored("SELECT count(*) FROM zotero_sends WHERE user_id = 'erin'") == [[.integer(1)]])
        #expect(later.progress.writtenItemCount == 75 && later.progress.writtenNoteCount == 3 && later.progress.writeInFlight == .items)
        #expect(try rows.stored("SELECT expires_at FROM zotero_sends") == [[.text("2026-12-09T12:01:00.000Z")]],
                "12 hours after the write in flight was first sent")
    }

    /// A record is kept only while its user keeps a Zotero key: once the key is taken away, by its user or with their
    /// research, a send that runs on keeps nothing, as the key's removal took the user's stopped sends with it.
    @Test(arguments: UserStoreKind.available) func aSendWhoseKeyIsGoneKeepsNothing(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let record = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(2)), reason: nil,
                                       recordedItemCount: 0)
        let keyed = try store.keepZoteroSend(record, of: Self.collection, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        #expect(keyed)
        #expect(try store.removeSecret(named: SecretName.zotero.rawValue, of: .user("erin")))
        #expect(try store.removeZoteroSends(of: "erin") == 1)
        let unkeyed = try store.keepZoteroSend(record, of: Self.collection, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        #expect(!unkeyed)
        #expect(try rows.stored("SELECT count(*) FROM zotero_sends") == [[.integer(0)]])
    }

    /// A progress that holds nothing to finish is not kept, and takes the record before it away: the app's `save` removes
    /// the file of an empty progress.
    @Test(arguments: UserStoreKind.available) func aProgressThatHoldsNothingIsNotKept(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let kept = StoppedZoteroSend(progress: try Self.progress(account: 4210, collectionKey: nil, written: Self.documents(1)),
                                     reason: nil, recordedItemCount: 0)
        try store.keepZoteroSend(kept, of: Self.document, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        let empty = StoppedZoteroSend(progress: try Self.progress(account: 4210, collectionKey: nil), reason: nil, recordedItemCount: 0)
        #expect(empty.progress.isEmpty)
        try store.keepZoteroSend(empty, of: Self.document, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        #expect(try store.stoppedZoteroSend(of: Self.document, in: "erin", to: 4210, for: "erin", at: Self.now) == nil)
        #expect(try rows.stored("SELECT count(*) FROM zotero_sends") == [[.integer(0)]])
    }

    /// A record past its progress's `expiresAt` is dropped when it is read, as the app's `load` drops its file, and every
    /// user's is dropped by a prune; one still in its time is kept by both.
    @Test(arguments: UserStoreKind.available) func aSendPastItsTimeIsDropped(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let lifetime = ZoteroSendProgress.lifetime
        let old = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(2), at: Self.now),
                                    reason: nil, recordedItemCount: 2)
        try store.keepZoteroSend(old, of: Self.collection, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        try store.keepZoteroSend(old, of: Self.collection, in: "frank", keyUpdatedAt: Self.key, for: "frank")
        let fresh = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(2),
                                                                  at: Self.now.addingTimeInterval(lifetime)),
                                      reason: nil, recordedItemCount: 2)
        try store.keepZoteroSend(fresh, of: Self.document, in: "frank", keyUpdatedAt: Self.key, for: "frank")
        let past = Self.now.addingTimeInterval(lifetime)

        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", to: 4210, for: "erin", at: past.addingTimeInterval(-1)) == old,
                "a second before its time")
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", to: 4210, for: "erin", at: past) == nil, "at its time")
        #expect(try rows.stored("SELECT user_id FROM zotero_sends ORDER BY user_id, subject") == [[.text("frank")], [.text("frank")]],
                "erin's dropped as it was read")
        #expect(try store.pruneZoteroSends(at: past) == 1)
        #expect(try rows.stored("SELECT subject FROM zotero_sends") == [[.text(Self.document.key)]], "frank's in its time is kept")
        #expect(try store.pruneZoteroSends(at: past) == 0)
    }

    /// A record whose progress cannot be read is dropped when it is read, as the app's `load` drops a file it cannot
    /// decode; another of the user's is kept.
    @Test(arguments: UserStoreKind.available) func anUnreadableSendIsDropped(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let kept = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(3)), reason: nil,
                                     recordedItemCount: 3)
        try store.keepZoteroSend(kept, of: Self.collection, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        try store.keepZoteroSend(kept, of: Self.document, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        try rows.run("UPDATE zotero_sends SET progress = '{\"userID\": 4210}' WHERE subject = ?", [.text(Self.collection.key)])
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", to: 4210, for: "erin", at: Self.now) == nil)
        #expect(try rows.stored("SELECT subject FROM zotero_sends") == [[.text(Self.document.key)]])
    }

    /// A record is offered for the stored key it was sent with; once that key is replaced, for the new one only when a send
    /// with it has found its account to be the record's, which marks every one of the user's to that account, theirs alone.
    @Test(arguments: UserStoreKind.available) func aSendIsOfferedForTheKeyOfItsAccount(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let toFirst = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(4)), reason: nil,
                                        recordedItemCount: 4)
        let toSecond = StoppedZoteroSend(progress: try Self.progress(account: 5300, written: Self.documents(5)), reason: nil,
                                         recordedItemCount: 5)
        try store.keepZoteroSend(toFirst, of: Self.collection, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        try store.keepZoteroSend(toSecond, of: Self.document, in: "erin", keyUpdatedAt: Self.key, for: "erin")
        try store.keepZoteroSend(toFirst, of: Self.collection, in: "frank", keyUpdatedAt: Self.key, for: "frank")
        let replaced = Self.key.addingTimeInterval(3_600)
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", sentWithKeyOf: replaced, for: "erin", at: Self.now) == nil,
                "not for a key whose account no send has found")

        try store.markZoteroSends(to: 4210, keyUpdatedAt: replaced, for: "erin")
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "erin", sentWithKeyOf: replaced, for: "erin", at: Self.now) == toFirst)
        #expect(try store.stoppedZoteroSend(of: Self.document, in: "erin", sentWithKeyOf: replaced, for: "erin", at: Self.now) == nil,
                "another account's is not")
        #expect(try store.stoppedZoteroSend(of: Self.document, in: "erin", sentWithKeyOf: Self.key, for: "erin", at: Self.now) == toSecond)
        #expect(try store.stoppedZoteroSend(of: Self.collection, in: "frank", sentWithKeyOf: Self.key, for: "frank", at: Self.now) == toFirst,
                "and another user's is as it was")
    }

    /// A finished send's record is dropped, and a user's every record goes with their Zotero key, as the app's Disconnect
    /// drops them; another user's are kept.
    @Test(arguments: UserStoreKind.available) func aFinishAndADisconnectDropTheRecords(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let record = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(6)), reason: nil,
                                       recordedItemCount: 6)
        for user in ["erin", "frank"] {
            try store.keepZoteroSend(record, of: Self.collection, in: user, keyUpdatedAt: Self.key, for: user)
            try store.keepZoteroSend(record, of: Self.document, in: user, keyUpdatedAt: Self.key, for: user)
        }
        try store.removeZoteroSend(of: Self.document, in: "erin", to: 4210, for: "erin")
        #expect(try store.stoppedZoteroSend(of: Self.document, in: "erin", to: 4210, for: "erin", at: Self.now) == nil)
        #expect(try store.removeZoteroSends(of: "erin") == 1)
        #expect(try store.removeZoteroSends(of: "erin") == 0)
        #expect(try rows.stored("SELECT DISTINCT user_id FROM zotero_sends") == [[.text("frank")]])
        #expect(try store.stoppedZoteroSend(of: Self.document, in: "frank", to: 4210, for: "frank", at: Self.now) == record)
    }

    /// The export history's two rules, as the app's `StoppedZoteroSend` counts a collection's send: a stop records the
    /// documents no row counts yet, and its record counts every document written as recorded; a finish records what it
    /// added and what the stopped send wrote that no row counts, as when the server ended before the send did.
    @Test func theHistoryCountsEachDocumentOnce() throws {
        let stopped = ZoteroSendStopped(cause: CancellationError(), progress: try Self.progress(account: 4210, written: Self.documents(75)))
        let (first, record) = StoppedZoteroSend.afterStop(stopped, reason: "Stopped.", earlier: nil)
        #expect(first == 75 && record.recordedItemCount == 75 && record.reason == "Stopped.")
        let earlier = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(50)), reason: nil,
                                        recordedItemCount: 50)
        let (second, _) = StoppedZoteroSend.afterStop(stopped, reason: nil, earlier: earlier)
        #expect(second == 25, "a finish that stopped again records what it wrote since")
        #expect(StoppedZoteroSend.historyCount(finishing: nil, addedItems: 120) == 120)
        #expect(StoppedZoteroSend.historyCount(finishing: record, addedItems: 45) == 45)
        let unrecorded = StoppedZoteroSend(progress: try Self.progress(account: 4210, written: Self.documents(30)), reason: nil,
                                           recordedItemCount: 0)
        #expect(StoppedZoteroSend.historyCount(finishing: unrecorded, addedItems: 45) == 75,
                "the 30 a send wrote before the server ended, which no row counts, with the 45 its finish added")
    }

    /// The subjects' keys: a collection's by its id, a document's by its volume and id, no two alike.
    @Test func eachSubjectHasAKeyOfItsOwn() {
        #expect(Self.collection.key == "collection:C0000000-0000-4000-8000-0000000000A1")
        #expect(Self.document.key == "document:frus1961-63v06/d12")
    }
}
