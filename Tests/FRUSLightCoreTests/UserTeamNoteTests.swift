// The notes a person's teams have on a document, read beside their own (PLAN's S40a), on every store
// `UserStoreKind.available` names: each of their teams' notes on that document and on no other, as the team's own list has
// them, with who wrote each; nothing of a team they are not in, are in no longer, or that is gone, nor of anyone's own
// space or of the shelf; and each note read with the person's place in its team, in one statement, so that what is written
// after someone's removal is never read for them.

import CSQLite
@testable import FRUSLightCore
import FRUSCoreKit
import FRUSLightTestSupport
import Foundation
import Testing

/// The statements a store's connection ran, by their SQL, for `UserTeamNoteTests.statements`.
private final class Statements {
    var run: [String] = []
}

@Suite struct UserTeamNoteTests {
    static let created = UserTeamTests.created
    static let later = UserTeamTests.later
    static let latest = UserTeamTests.later.addingTimeInterval(3_600)
    static let d1 = UserTeamTests.d1
    static let d2 = DocumentKey(volumeId: "frus1961-63v06", documentId: "d2")

    /// A note in `space`, written by `author`.
    @discardableResult
    static func write(_ body: String, in space: String, by author: String, on document: DocumentKey = d1,
                      at time: Date = created, _ store: RelationalUserStore) throws -> NoteRecord {
        try store.createNote(in: document, bodyText: body, richText: nil, projectIds: [], userTagIds: [], selectedSummaryIds: [],
                             linkedHighlightId: nil, for: space, at: time, by: RecordEdit(by: author, at: time))
    }

    /// A team named `name` that Erin manages.
    static func team(_ name: String, _ store: RelationalUserStore) throws -> String {
        try store.makeTeam(named: name, manager: "erin", makingManager: false, at: created).id
    }

    /// `space`'s notes on `document` as its own list has them, in the form its members read them beside their own.
    static func listed(_ space: String, on document: DocumentKey = d1, _ store: RelationalUserStore) throws -> [TeamNote] {
        try store.notes(of: document, for: space).map {
            TeamNote(id: $0.id, bodyText: $0.bodyText, createdAt: $0.createdAt, lastModified: $0.lastModified, version: $0.version)
        }
    }

    /// The statements `store` ran on its own connection while `body` ran, as SQLite's trace reports each one's start.
    static func statements(by store: SQLiteUserStore, during body: () throws -> Void) throws -> [String] {
        let statements = Statements()
        let context = Unmanaged.passUnretained(statements).toOpaque()
        try store.withConnection { db in
            _ = sqlite3_trace_v2(db.handle, UInt32(SQLITE_TRACE_STMT), { _, context, statement, _ in
                guard let context, let statement, let sql = sqlite3_sql(OpaquePointer(statement)) else { return 0 }
                Unmanaged<Statements>.fromOpaque(context).takeUnretainedValue().run.append(String(cString: sql))
                return 0
            }, context)
        }
        defer { _ = try? store.withConnection { sqlite3_trace_v2($0.handle, 0, nil, nil) } }
        try withExtendedLifetime(statements) { try body() }
        return statements.run
    }

    /// Each team's notes on the document, the teams by name and one with none on it left out, each team's as its own list
    /// has them: in its order, with who made each and who changed it last, one from before versions were kept as no
    /// one's, and one that an import brought into two spaces, under one id, as each space has it.
    @Test(arguments: UserStoreKind.available) func aMemberReadsWhatEachOfTheirTeamsHasOnTheDocument(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let cuba = try Self.team("Cuba Desk", store)
        let berlin = try Self.team("Berlin Desk", store)
        let vienna = try Self.team("Vienna Desk", store)
        try store.setMember("frank", role: .viewer, in: cuba, makingPerson: false, at: Self.created)

        let erins = try Self.write("Erin's.", in: cuba, by: "erin", store)
        try Self.write("Frank's.", in: cuba, by: "frank", at: Self.later, store)
        try store.updateNote(erins.id, body: { _ in NoteBody(text: "Erin's, changed by Frank.", richText: nil) }, projectIds: [],
                             userTagIds: [], selectedSummaryIds: [], for: cuba, at: Self.latest, by: RecordEdit(by: "frank", at: Self.latest))
        // Two no one is known to have made, the later the later by its id too.
        try rows.addNote("B0000000-0000-4000-8000-000000000001", user: cuba, bodyText: "From before.")
        try rows.addNote("C0000000-0000-4000-8000-000000000003", user: cuba, bodyText: "From before, but later.", lastModified: "2026-01-02T00:00:00.000Z")
        try Self.write("In Berlin.", in: berlin, by: "erin", store)
        // One an import brought into both teams and into Erin's own space under one id, in Cuba's file in lowercase, each made by
        // someone of its own; and another kind of record with that id in Cuba Desk.
        try rows.addNote("a0000000-0000-4000-8000-000000000002", user: cuba, bodyText: "Imported.", createdAt: nil, lastModified: nil)
        try rows.addNote("A0000000-0000-4000-8000-000000000002", user: berlin, bodyText: "Imported there.", createdAt: nil, lastModified: nil)
        try rows.addNote("A0000000-0000-4000-8000-000000000002", user: "erin", bodyText: "Erin's own of it.", createdAt: nil, lastModified: nil)
        for (space, kind, version, maker) in [(cuba, RecordKind.note, 1, "erin"), (berlin, .note, 3, "frank"), (cuba, .highlight, 5, "frank"),
                                              ("erin", .note, 7, "owner")] {
            try rows.run("""
                INSERT INTO record_versions (space_id, kind, record_id, version, made_by, made_at, changed_by, changed_at)
                    VALUES (?, ?, 'A0000000-0000-4000-8000-000000000002', \(version), ?, ?, ?, ?)
                """, [.text(space), .text(kind.rawValue), .text(maker), .text(UserStoreDate.text(Self.created)), .text(maker),
                      .text(UserStoreDate.text(Self.created))])
        }
        // None of these: another document's, another volume's first, and what each keeps in their own space.
        try Self.write("Cuba's, on the second document.", in: cuba, by: "erin", on: Self.d2, store)
        try Self.write("Cuba's, in another volume.", in: cuba, by: "erin", on: DocumentKey(volumeId: "frus1961-63v10", documentId: "d1"), store)
        try Self.write("Vienna's, on the second document.", in: vienna, by: "erin", on: Self.d2, store)
        for person in ["owner", "erin", "frank"] { try Self.write("\(person)'s own.", in: person, by: person, store) }

        let read = try store.teamNotes(of: Self.d1, for: "erin")
        #expect(read.map(\.teamID) == [berlin, cuba] && read.map(\.teamName) == ["Berlin Desk", "Cuba Desk"])
        #expect(try read.map(\.notes) == [Self.listed(berlin, store), Self.listed(cuba, store)])
        let notes = try #require(read.last?.notes)
        #expect(notes.map(\.bodyText) == ["Erin's, changed by Frank.", "Frank's.", "From before, but later.", "From before.", "Imported."])
        #expect(notes.map(\.version.madeBy?.name) == ["Erin", "Frank", nil, nil, "Erin"])
        #expect(notes.map(\.version.changedBy?.name) == ["Frank", "Frank", nil, nil, "Erin"])
        #expect(notes.map(\.version.number) == [2, 1, 0, 0, 1])
        let berlins = try #require(read.first?.notes)
        #expect(berlins.map(\.bodyText) == ["In Berlin.", "Imported there."])
        #expect(berlins.map(\.version.madeBy?.name) == ["Erin", "Frank"] && berlins.map(\.version.number) == [1, 3])

        #expect(try store.teamNotes(of: Self.d1, for: "frank") == [read[1]], "a viewer reads what an editor does, of their one team")
        #expect(try store.teamNotes(of: Self.d2, for: "erin").map(\.teamName) == ["Cuba Desk", "Vienna Desk"])
        #expect(try store.teamNotes(of: Self.d1, for: "owner").isEmpty, "someone in no team")
        #expect(try store.teamNotes(of: DocumentKey(volumeId: "frus1961-63v06", documentId: "d9"), for: "erin").isEmpty)
        // The names are those they show now, a team's and a person's, and the teams in the order their list has them, whatever the case.
        try store.renameTeam(cuba, to: "aden desk")
        try store.setDisplayName("Frank F.", of: "frank")
        let renamed = try store.teamNotes(of: Self.d1, for: "erin")
        #expect(renamed.map(\.teamName) == ["aden desk", "Berlin Desk"])
        #expect(try store.memberships(of: "erin").map(\.name) == ["aden desk", "Berlin Desk", "Vienna Desk"])
        #expect(renamed.first?.notes.map(\.version.changedBy?.name) == ["Frank F.", "Frank F.", nil, nil, "Erin"])
    }

    /// Someone who is in a team no longer reads none of its notes, their own there among them, while whoever stays reads
    /// what they read, and so with a team that is gone. A team's own id, and a name no one has, read nothing. The shelf is
    /// no team, whoever is written down as a member of it.
    @Test(arguments: UserStoreKind.available) func someoneNoLongerInATeamReadsNoneOfItsNotes(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let cuba = try Self.team("Cuba Desk", store)
        let berlin = try Self.team("Berlin Desk", store)
        try Self.write("Erin's.", in: cuba, by: "erin", store)
        try Self.write("In Berlin.", in: berlin, by: "erin", store)
        #expect(try store.teamNotes(of: Self.d1, for: "frank").isEmpty, "not a member yet")
        for role in TeamRole.allCases {
            try store.setMember("frank", role: role, in: cuba, makingPerson: false, at: Self.created)
            #expect(try store.teamNotes(of: Self.d1, for: "frank").map(\.teamID) == [cuba], "\(role.rawValue)")
        }
        try Self.write("Frank's.", in: cuba, by: "frank", at: Self.later, store)
        #expect(try store.teamNotes(of: Self.d1, for: "frank").first?.notes.count == 2)

        try rows.run("DELETE FROM members WHERE space_id = ? AND member_id = 'frank'", [.text(cuba)])
        #expect(try store.teamNotes(of: Self.d1, for: "frank").isEmpty, "none, their own there among them")
        #expect(try store.teamNotes(of: Self.d1, for: "erin").map(\.notes.count) == [1, 2])
        #expect(try store.teamNotes(of: Self.d1, for: cuba).isEmpty, "a team is no one")
        #expect(try store.teamNotes(of: Self.d1, for: "grace").isEmpty, "nor is someone in none")

        try store.deleteTeam(cuba, expected: try store.researchHoldings(of: cuba))
        #expect(try store.teamNotes(of: Self.d1, for: "erin").map(\.teamID) == [berlin])

        let shelf = SpaceIDs.shelfPrefix + UUID().uuidString.lowercased()
        try rows.addUser(shelf)
        try rows.run("UPDATE users SET kind = 'shelf' WHERE user_id = ?", [.text(shelf)])
        try UserTeamTests.addMember("frank", to: shelf, as: .editor, rows)
        try rows.addNote("B0000000-0000-4000-8000-000000000003", user: shelf, bodyText: "On the shelf.")
        #expect(try store.memberships(of: "frank").map(\.spaceID) == [shelf])
        #expect(try store.teamNotes(of: Self.d1, for: "frank").isEmpty, "the shelf's are not a team's")
    }

    /// One statement reads the notes and who may read them, so that none can be read by a membership that ended before it
    /// was written; and it finds each row by an index, however much the teams and everyone else keep.
    @Test func theNotesAreReadWithTheMembershipsInOneStatement() async throws {
        let (store, rows, directory) = try await UserTagTests.open()
        defer { withExtendedLifetime(directory) {} }
        try store.addAccount("erin", displayName: "Erin", role: .admin, passwordHash: "h", at: Self.created)
        for name in ["Berlin Desk", "Cuba Desk", "Vienna Desk"] {
            let team = try Self.team(name, store)
            for note in 1...3 { try Self.write("Note \(note).", in: team, by: "erin", store) }
        }
        var read: [Int] = []
        let statements = try Self.statements(by: store) { read = try store.teamNotes(of: Self.d1, for: "erin").map(\.notes.count) }
        #expect(read == [3, 3, 3])
        let statement = try #require(statements.first)
        #expect(statements.count == 1, "\(statements)")
        #expect(statement.contains("members") && statement.contains("notes"))

        let plan = try rows.stored("EXPLAIN QUERY PLAN \(statement)", (0..<5).map { _ in .null }).compactMap { $0.last?.text }
        #expect(plan.count >= 6 && plan.allSatisfy { !$0.hasPrefix("SCAN") }, "\(plan)")
        #expect(plan.contains { $0.contains("members_by_member") } && plan.contains { $0.contains("notes_by_document") }, "\(plan)")
    }
}
