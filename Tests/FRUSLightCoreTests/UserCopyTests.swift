// Copies and the inbox in the store (PLAN's S39b), on every store `UserStoreKind.available` names: migration 14's table; a
// copy written from one space to another for someone who reads the one and may add to the other, by what their roles are in
// the transaction that writes it, and for no one else; what the kit's search reads made again for it; a copy sent to someone
// in a team with its sender, and to no one else, which waits until its reader keeps it or dismisses it; how many wait at
// most; and what becomes of one that waits when its reader, its space or its team goes. What a copy takes with it is held by
// CopyParityTests, and the routes by CopyRouteTests.

@testable import FRUSLightCore
import FRUSCoreKit
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct UserCopyTests {
    static let created = UserTeamTests.created
    static let later = UserTeamTests.later
    static let latest = UserTeamTests.later.addingTimeInterval(3_600)
    static let d1 = UserTeamTests.d1

    /// What a plan of a copy answers here: the id of the note it made.
    typealias Plan = (SpaceRows, SpaceRows) throws -> CopyWrites<String>

    /// The row that is the note `id` of `space`, under a new id, in the words `body` when it's given.
    static func row(of id: String, in space: SpaceRows, body: String? = nil, on document: String? = nil) throws -> ImportRow {
        let own = try #require(UUID(uuidString: id))
        var values = try #require(space.rows("notes", in: [own]).first).values
        values["id"] = .text(UUID().uuidString)
        if let body { values["body_text"] = .text(body) }
        if let document { values["document_id"] = .text(document) }
        return ImportRow(values: values)
    }

    static func copying(_ id: String) -> Plan {
        { source, _ in
            let row = try row(of: id, in: source)
            return CopyWrites([ImportWrite("notes", .add, row: row)], answer: row.values["id"]?.text ?? "")
        }
    }

    /// A store with Cuba Desk, which Erin manages and Frank views, and Berlin Desk, which Grace manages alone; Grace's account
    /// is a third.
    static func open(_ kind: UserStoreKind) async throws -> (store: RelationalUserStore, rows: UserStoreRows, test: TestUserStore,
                                                             cuba: String, berlin: String) {
        let (store, rows, test) = try await UserTeamTests.open(kind)
        try store.addAccount("grace", displayName: "Grace", role: .reader, passwordHash: "h", at: created)
        let cuba = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: created).id
        try store.setMember("frank", role: .viewer, in: cuba, makingPerson: false, at: created)
        let berlin = try store.makeTeam(named: "Berlin Desk", manager: "grace", makingManager: false, at: created).id
        return (store, rows, test, cuba, berlin)
    }

    @Test(arguments: UserStoreKind.available) func migrationFourteenMakesTheInbox(_ kind: UserStoreKind) async throws {
        let (_, rows, test) = try await UserTagTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        #expect(try UserTeamTests.columns("inbox", kind, rows) == [
            "user_id TEXT NOT NULL 1", "id TEXT NOT NULL 2", "space_id TEXT NOT NULL 0", "kind TEXT NOT NULL 0", "record_kind TEXT NULL 0",
            "record_id TEXT NULL 0", "about TEXT NOT NULL 0", "payload TEXT NULL 0", "made_by TEXT NULL 0", "made_at TEXT NOT NULL 0",
        ])
    }

    /// A copy takes a reader's role in the space it's from and an editor's in the space it goes to: a viewer copies out of a
    /// team and not into it. It's a record of its own, made by whoever copied it, which the search finds; and its original is as
    /// it was. A space someone isn't in is neither read nor written, nor is another person's; and a plan is asked for nothing
    /// then.
    @Test(arguments: UserStoreKind.available) func aCopyIsMadeForWhoeverReadsTheOneSpaceAndAddsToTheOther(_ kind: UserStoreKind) async throws {
        let (store, rows, test, cuba, berlin) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        var notes: [String: String] = [:]
        for space in [cuba, berlin, "erin", "frank"] { notes[space] = try UserNoteTests.make(store, "Wheat from \(space).", user: space).id }
        func copy(from source: String, to target: String, by person: String) throws -> String {
            try store.copyRecord(from: source, to: target, by: person, at: Self.later, Self.copying(notes[source] ?? ""))
        }

        for (source, target, person) in [(cuba, "erin", "erin"), ("erin", cuba, "erin"), (cuba, "frank", "frank")] {
            let before = try store.note(notes[source] ?? "", of: source)
            let id = try copy(from: source, to: target, by: person)
            let made = try #require(try store.note(id, of: target))
            #expect(id != notes[source] && made.bodyText == "Wheat from \(source).", "\(source) to \(target)")
            #expect(made.version.number == 1 && made.version.madeBy?.id == person && made.version.madeAt == Self.later, "\(source) to \(target)")
            #expect(try store.note(notes[source] ?? "", of: source) == before, "the original as it was")
            #expect(try rows.userSearch(user: target).first?.noteText?.contains("Wheat from \(source).") == true, "the search reads it")
        }

        let asked: [(source: String, target: String, person: String, refusal: CopyStoreError)] = [
            ("frank", cuba, "frank", .cannotAdd(space: cuba, name: "Cuba Desk")),
            ("frank", berlin, "frank", .notInSpace(berlin)), ("frank", "erin", "frank", .notInSpace("erin")),
            (berlin, "frank", "frank", .cannotRead(space: berlin)), ("erin", "frank", "frank", .cannotRead(space: "erin")),
            (berlin, cuba, "erin", .cannotRead(space: berlin)), (cuba, berlin, "erin", .notInSpace(berlin)),
            (cuba, "owner", "owner", .cannotRead(space: cuba)),
        ]
        let held = try [cuba, berlin, "erin", "frank", "owner"].map { try rows.column("SELECT id FROM notes WHERE user_id = ? ORDER BY id", [.text($0)]) }
        for (source, target, person, refusal) in asked {
            var planned = false
            #expect(throws: refusal, "\(person): \(source) to \(target)") {
                try store.copyRecord(from: source, to: target, by: person, at: Self.later) { from, to in
                    planned = true
                    return try Self.copying(notes[source] ?? "")(from, to)
                }
            }
            #expect(!planned, "\(person): nothing of \(source) is read")
        }
        #expect(try [cuba, berlin, "erin", "frank", "owner"].map { try rows.column("SELECT id FROM notes WHERE user_id = ? ORDER BY id", [.text($0)]) } == held)

        // The roles are read as the copy is written: whoever is taken out of the team, or given another role, before it is refused.
        try store.setMember("frank", role: .editor, in: cuba, makingPerson: false, at: Self.later)
        _ = try copy(from: "frank", to: cuba, by: "frank")
        try store.removeMember("frank", from: cuba)
        #expect(throws: CopyStoreError.cannotRead(space: cuba)) { try copy(from: cuba, to: "frank", by: "frank") }
        #expect(throws: CopyStoreError.notInSpace(cuba)) { try copy(from: "frank", to: cuba, by: "frank") }
    }

    /// A copy's plan reads the two spaces it's given and no other, by ids in any letter case; and one that refuses, or whose
    /// rows don't fit, writes nothing.
    @Test(arguments: UserStoreKind.available) func aPlanReadsItsTwoSpacesAndARefusedCopyWritesNothing(_ kind: UserStoreKind) async throws {
        struct Refused: Error {}
        let (store, rows, test, cuba, _) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let shared = "5E16C000-0000-4000-8000-0000000000A1"
        // One id in three spaces, as an import into each leaves it, in the store's lowercase in one.
        try rows.addNote(shared, user: "erin", documentId: "d1", bodyText: "Erin's.")
        try rows.addNote(shared.lowercased(), user: cuba, documentId: "d2", bodyText: "Cuba's.")
        try rows.addNote(shared, user: "grace", documentId: "d1", bodyText: "Grace's.")
        let words = try store.copyRecord(from: "erin", to: cuba, by: "erin", at: Self.later) { source, target -> CopyWrites<[String]> in
            let d1 = DocumentKey(volumeId: "frus1961-63v06", documentId: "d1"), d2 = DocumentKey(volumeId: "frus1961-63v06", documentId: "d2")
            let read = try [source.rows("notes", in: [#require(UUID(uuidString: shared))]), target.rows("notes", in: [#require(UUID(uuidString: shared))]),
                            source.rows("notes", on: [d1, d2]), target.rows("notes", on: [d1]), target.rows("notes", on: []), target.rows("notes")]
            return CopyWrites([], answer: read.map { rows in rows.compactMap { $0.values["body_text"]?.text }.joined(separator: " ") })
        }
        #expect(words == ["Erin's.", "Cuba's.", "Erin's.", "", "", "Cuba's."])

        let held = try rows.column("SELECT id FROM notes ORDER BY id")
        #expect(throws: Refused.self) {
            try store.copyRecord(from: "erin", to: cuba, by: "erin", at: Self.later) { _, _ -> CopyWrites<Int> in throw Refused() }
        }
        #expect(throws: (any Error).self) {
            try store.copyRecord(from: "erin", to: cuba, by: "erin", at: Self.later) { source, _ in
                var short = try Self.row(of: shared, in: source)
                short.values["body_text"] = nil
                return CopyWrites([ImportWrite("notes", .add, row: try Self.row(of: shared, in: source)), ImportWrite("notes", .add, row: short)], answer: 0)
            }
        }
        #expect(try rows.column("SELECT id FROM notes ORDER BY id") == held)
        #expect(try rows.stored("SELECT count(*) FROM record_versions WHERE space_id = ?", [.text(cuba)]) == [[.integer(0)]])
    }

    /// A copy on many documents, past the number the search's words are made again one by one for, is found on each.
    @Test(arguments: UserStoreKind.available) func aCopyOnManyDocumentsIsFoundOnEach(_ kind: UserStoreKind) async throws {
        let (store, rows, test, cuba, _) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let note = try UserNoteTests.make(store, "Wheat.", user: "erin").id
        let tag = try store.createTag(named: "Grain", for: cuba, at: Self.created)
        try store.setTags([tag.id], of: Self.d1, for: cuba, at: Self.created)
        for (count, word) in [(3, "barley"), (70, "oats")] {
            let documents = (1...count).map { "d\($0)" }
            try store.copyRecord(from: "erin", to: cuba, by: "erin", at: Self.later) { source, _ in
                CopyWrites(try documents.flatMap { document -> [ImportWrite] in
                    // A document the space has tagged already is among them: its tags are one record, which moves on.
                    let assignment = ImportRow(values: ["id": .text(UUID().uuidString), "volume_id": .text(Self.d1.volumeId), "document_id": .text(document),
                                                        "tag_id": .text(tag.id), "created_at": .text(UserStoreDate.text(Self.later))])
                    return [ImportWrite("notes", .add, row: try Self.row(of: note, in: source, body: word, on: document))]
                        + (document == "d1" ? [] : [ImportWrite("tag_assignments", .add, row: assignment)])
                }, answer: ())
            }
            #expect(try rows.userSearchMatches(word, user: cuba).count == count)
            #expect(try rows.searched("SELECT count(DISTINCT document_id) FROM tag_assignments WHERE user_id = ?", [.text(cuba)]) == [[.integer(Int64(count))]])
        }
        #expect(try store.recordVersion(.documentTags, RecordKind.documentKey(Self.d1.volumeId, "d2"), of: cuba).number == 2, "tagged twice")
        #expect(try rows.userSearchMatches("oats", user: "erin").isEmpty)
    }

    /// A copy as a send packs it, whose words are `body`.
    static func sent(_ body: String) -> (SpaceRows) throws -> (copy: SentCopy, answer: String) {
        { _ in (SentCopy(recordKind: .note, recordID: "5E16C000-0000-4000-8000-0000000000A1", about: "about \(body)", payload: body), "sent \(body)") }
    }

    /// A copy someone sent waits in the inbox of a teammate, the newest first, with who sent it, by the name they show now,
    /// and the team it's from. Its reader alone keeps it, once, as a record of their own, or dismisses it.
    @Test(arguments: UserStoreKind.available) func aCopyWaitsUntilItsReaderKeepsItOrDismissesIt(_ kind: UserStoreKind) async throws {
        let (store, rows, test, cuba, _) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        #expect(try store.inbox(of: "erin").isEmpty && store.inboxCount(of: "erin") == 0)
        #expect(try store.sendCopy(from: cuba, to: "erin", by: "frank", signingInBy: .local, at: Self.created, Self.sent("wheat")) == "sent wheat",
                "a viewer sends what they read")
        try store.sendCopy(from: "frank", to: "erin", by: "frank", signingInBy: .local, at: Self.later, Self.sent("barley"))
        try store.setDisplayName("Frank F.", of: "frank")
        let waiting = try store.inbox(of: "erin")
        #expect(waiting.map(\.about) == ["about barley", "about wheat"] && waiting.map(\.team) == [nil, "Cuba Desk"])
        #expect(waiting.allSatisfy { $0.kind == .copy && $0.recordKind == .note && $0.sender == RecordAuthor(id: "frank", name: "Frank F.") })
        #expect(waiting.map(\.sentAt) == [Self.later, Self.created])
        #expect(try store.inboxCount(of: "erin") == 2 && store.inboxCount(of: "frank") == 0)

        let (barley, wheat) = (waiting[0].id, waiting[1].id)
        let keep: (SentCopy, SpaceRows) throws -> CopyWrites<String> = { copy, target in
            #expect(target.space == "erin")
            let id = UUID().uuidString
            let values: [String: SQLiteValue] = [
                "id": .text(id), "volume_id": .text(Self.d1.volumeId), "document_id": .text("d1"), "body_text": .text(copy.payload), "rich_text": .null,
                "project_ids": .text("[]"), "user_tag_ids": .text("[]"), "selected_summary_ids": .text("[]"), "created_at": .null, "last_modified": .null,
            ]
            return CopyWrites([ImportWrite("notes", .add, row: ImportRow(values: values))], answer: id)
        }
        for person in ["frank", "grace", "owner"] {
            #expect(throws: CopyStoreError.notWaiting(wheat), "\(person)") { try store.keepCopy(wheat, for: person, at: Self.latest, keep) }
            #expect(try !store.dismissInboxItem(barley, for: person), "\(person)")
        }
        struct Refused: Error {}
        #expect(throws: Refused.self) { try store.keepCopy(wheat, for: "erin", at: Self.latest) { _, _ -> CopyWrites<Int> in throw Refused() } }
        #expect(try store.inbox(of: "erin") == waiting, "one that couldn't be kept still waits")

        let kept = try store.keepCopy(wheat.lowercased(), for: "erin", at: Self.latest, keep)
        let note = try #require(try store.note(kept, of: "erin"))
        #expect(note.bodyText == "wheat" && note.version.madeBy?.id == "erin" && note.version.madeAt == Self.latest, "theirs, not its sender's")
        #expect(try rows.userSearchMatches("wheat", user: "erin") == ["d1"])
        #expect(throws: CopyStoreError.notWaiting(wheat), "once") { try store.keepCopy(wheat, for: "erin", at: Self.latest, keep) }
        #expect(try store.inbox(of: "erin").map(\.id) == [barley])
        #expect(try store.dismissInboxItem(barley.lowercased(), for: "erin"))
        #expect(try !store.dismissInboxItem(barley, for: "erin") && store.inboxCount(of: "erin") == 0)
        #expect(try store.notes(of: Self.d1, for: "erin").count == 1, "one dismissed is kept nowhere")
    }

    /// A copy goes to someone else in a team of its sender's who can sign in, and everyone else is refused alike, whether the
    /// server knows them or not; and those are the people a sender is offered, each once, by name. A sender who doesn't read
    /// the space sends nothing of it.
    @Test(arguments: UserStoreKind.available) func aCopyIsSentToATeammateAlone(_ kind: UserStoreKind) async throws {
        let (store, rows, test, cuba, berlin) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        func teammates(_ person: String, _ auth: ServerConfiguration.Auth = .local) throws -> [String] {
            try store.teammates(of: person, signingInBy: auth).map(\.name)
        }
        #expect(try teammates("erin") == ["Frank"] && teammates("frank") == ["Erin"])
        #expect(try teammates("grace").isEmpty && teammates("owner").isEmpty && teammates(cuba).isEmpty && teammates("nobody").isEmpty)
        for (sender, person) in ["erin", "grace", "owner", "nobody", cuba].map({ ("erin", $0) }) + [("grace", "frank"), ("frank", "grace")] {
            var isRead = false
            #expect(throws: CopyStoreError.notATeammate(person), "\(sender) to \(person)") {
                try store.sendCopy(from: sender, to: person, by: sender, signingInBy: .local, at: Self.created) { source in
                    isRead = true
                    return try Self.sent("wheat")(source)
                }
            }
            #expect(!isRead, "nothing is read for \(person)")
        }
        #expect(throws: CopyStoreError.cannotRead(space: berlin)) {
            try store.sendCopy(from: berlin, to: "frank", by: "erin", signingInBy: .local, at: Self.created, Self.sent("wheat"))
        }
        #expect(throws: CopyStoreError.cannotRead(space: "frank")) {
            try store.sendCopy(from: "frank", to: "frank", by: "erin", signingInBy: .local, at: Self.created, Self.sent("wheat"))
        }

        // In two teams with someone, they're offered once; and one from neither team's space goes to either's members.
        try store.setMember("erin", role: .viewer, in: berlin, makingPerson: false, at: Self.created)
        try store.setMember("frank", role: .viewer, in: berlin, makingPerson: false, at: Self.created)
        #expect(try teammates("erin") == ["Frank", "Grace"])
        try store.sendCopy(from: cuba, to: "grace", by: "erin", signingInBy: .local, at: Self.created, Self.sent("wheat"))
        #expect(try store.inbox(of: "grace").map(\.team) == [nil], "Grace isn't told of a team she isn't in")

        // With accounts, someone who can't sign in is no one to send to: disabled, or with no password, as a proxy left one.
        try store.setMember("heidi", role: .viewer, in: cuba, makingPerson: true, at: Self.created)
        try store.setDisabled(true, of: "frank", at: Self.created)
        #expect(try teammates("erin") == ["Grace"] && teammates("erin", .header) == ["Frank", "Grace", "heidi"])
        for person in ["frank", "heidi"] {
            #expect(throws: CopyStoreError.notATeammate(person)) {
                try store.sendCopy(from: "erin", to: person, by: "erin", signingInBy: .local, at: Self.created, Self.sent("wheat"))
            }
            try store.sendCopy(from: "erin", to: person, by: "erin", signingInBy: .header, at: Self.created, Self.sent("wheat"))
            #expect(try store.inboxCount(of: person) == 1)
        }
        // Someone written down in the shelf, which is no team, is no one's teammate by it.
        try rows.run("INSERT INTO users (user_id, display_name, created_at, kind) VALUES (?, 'Shelf', '2026-10-24T00:00:00Z', 'shelf')", [.text("shelf-1")])
        for person in ["owner", "grace"] { try UserTeamTests.addMember(person, to: "shelf-1", as: .viewer, rows) }
        #expect(try teammates("owner").isEmpty)
    }

    /// An inbox holds so many copies, each inbox its own; and once one is answered, another may come.
    @Test(arguments: UserStoreKind.available) func anInboxHoldsSoManyCopies(_ kind: UserStoreKind) async throws {
        let (store, rows, test, _, _) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let limit = RelationalUserStore.copiesWaitingLimit
        for number in 1..<limit {
            try rows.run("INSERT INTO inbox (user_id, id, space_id, kind, about, made_at) VALUES ('erin', ?, 'frank', 'copy', '', '2026-10-24T00:00:00.000Z')",
                         [.text("row \(number)")])
        }
        try store.sendCopy(from: "frank", to: "erin", by: "frank", signingInBy: .local, at: Self.later, Self.sent("the last"))
        #expect(throws: CopyStoreError.inboxFull("erin", limit: limit)) {
            try store.sendCopy(from: "frank", to: "erin", by: "frank", signingInBy: .local, at: Self.later, Self.sent("one more"))
        }
        #expect(try store.inboxCount(of: "erin") == limit)
        try store.sendCopy(from: "erin", to: "frank", by: "erin", signingInBy: .local, at: Self.later, Self.sent("the other way"))
        #expect(try store.dismissInboxItem("row 1", for: "erin"))
        try store.sendCopy(from: "frank", to: "erin", by: "frank", signingInBy: .local, at: Self.later, Self.sent("one more"))
        #expect(try store.inbox(of: "erin").prefix(2).map(\.about).sorted() == ["about one more", "about the last"])
    }

    /// What waits goes with its reader's research, with the research of the space it was taken from, and with its reader's place
    /// in that space's team; it stays when its sender leaves the team. Each is counted by the erasure that takes it.
    @Test(arguments: UserStoreKind.available) func whatWaitsGoesWithItsReaderItsSpaceAndItsReadersPlaceThere(_ kind: UserStoreKind) async throws {
        let (store, rows, test, cuba, _) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        func fill() throws {
            try rows.run("DELETE FROM inbox")
            try store.setMember("frank", role: .editor, in: cuba, makingPerson: false, at: Self.created)
            for (source, recipient, sender) in [(cuba, "erin", "frank"), ("frank", "erin", "frank"), (cuba, "frank", "erin"), ("erin", "frank", "erin")] {
                let name = source == cuba ? "Cuba Desk" : source
                try store.sendCopy(from: source, to: recipient, by: sender, signingInBy: .local, at: Self.created, Self.sent("\(name)'s to \(recipient)"))
            }
        }
        func waiting() throws -> [String] { try rows.column("SELECT payload FROM inbox ORDER BY payload") }
        try fill()
        #expect(try waiting() == ["Cuba Desk's to erin", "Cuba Desk's to frank", "erin's to frank", "frank's to erin"])

        try store.removeMember("frank", from: cuba)
        #expect(try waiting() == ["Cuba Desk's to erin", "erin's to frank", "frank's to erin"], "what Frank sent stays, and what he had of the team's goes")

        try fill()
        #expect(try UserErasureTests.held(store, "frank")["inbox"] == 3 && UserErasureTests.held(store, cuba)["inbox"] == 2)
        try store.eraseResearch(of: "frank", expected: try store.researchHoldings(of: "frank"))
        #expect(try waiting() == ["Cuba Desk's to erin"], "Frank's own research, and what waits for Frank")

        try fill()
        try store.eraseResearch(of: cuba, expected: try store.researchHoldings(of: cuba))
        #expect(try waiting() == ["erin's to frank", "frank's to erin"])
        try fill()
        try store.deleteTeam(cuba, expected: try store.researchHoldings(of: cuba))
        #expect(try waiting() == ["erin's to frank", "frank's to erin"])
        #expect(try UserTeamTests.rowsNaming(cuba, kind, rows).isEmpty)
    }
}
