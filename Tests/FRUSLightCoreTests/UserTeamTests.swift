// Teams in the store (PLAN's S38b), on every store `UserStoreKind.available` names: migration 12's kind, members, runs
// and the space of a stopped send, and a store at 11 brought to 12 on each; a team made with its first manager, renamed,
// given members with their roles (S38c), a member taken out of it, or two managers at once (S39c), and deleted with
// everything that names it; no one signs in as a team, and no list of accounts names one; what each member keeps in a
// team, through a project's deletion and merge and a saved search's; an erasure of a team's research and of a member's;
// the tables that name a user, each followed by a deletion and an erasure, held to the schema; and a backup with teams
// restored.

@testable import FRUSLightCore
import FRUSCoreKit
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct UserTeamTests {
    static let created = Date(timeIntervalSince1970: 1_792_800_000)  // 2026-10-24T00:00:00Z
    static let later = created.addingTimeInterval(3_600)
    static let d1 = DocumentKey(volumeId: "frus1961-63v06", documentId: "d1")

    /// A store with two people beside `owner`, each with an account: `erin`, an admin, and `frank`, a reader.
    static func open(_ kind: UserStoreKind) async throws -> (RelationalUserStore, UserStoreRows, TestUserStore) {
        let (store, rows, test) = try await UserTagTests.open(kind)
        try store.addAccount("erin", displayName: "Erin", role: .admin, passwordHash: "h", at: created)
        try store.addAccount("frank", displayName: "Frank", role: .reader, passwordHash: "h", at: created)
        return (store, rows, test)
    }

    /// Adds `person` to `team` as `role`, as `setMember` does.
    static func addMember(_ person: String, to team: String, as role: TeamRole, _ rows: UserStoreRows) throws {
        try rows.run("INSERT INTO members (space_id, member_id, role, added_at) VALUES (?, ?, ?, ?)",
                     [.text(team), .text(person), .text(role.rawValue), .text(UserStoreDate.text(created))])
    }

    /// One row of every table of the 24 a user keeps rows in, for `user`, with a value of its kind in every column, and
    /// the id of each row that has one, by table.
    @discardableResult
    static func everyTable(for user: String, _ rows: UserStoreRows) throws -> [String: String] {
        var ids: [String: String] = [:]
        for table in UserStoreSchema.erased {
            var columns = ["user_id"]
            var values: [SQLiteValue] = [.text(user)]
            for column in table.columns {
                columns.append(column.name)
                let value: SQLiteValue = switch column.kind {
                case .text: .text("x")
                case .uuid: .text(UUID().uuidString)
                case .integer, .boolean: .integer(0)
                case .real: .real(0.5)
                case .date: .text("2026-01-01T00:00:00.000Z")
                case .blob: .blob([1])
                case .json: .text("[]")
                }
                if column.name == "id" { ids[table.name] = value.text }
                values.append(value)
            }
            try rows.run("INSERT INTO \(table.name) (\(columns.joined(separator: ", "))) VALUES (\(columns.map { _ in "?" }.joined(separator: ", ")))",
                         values)
        }
        return ids
    }

    /// The columns of `table` as each store makes them: name, type, whether it is NOT NULL, and its place in the key.
    static func columns(_ table: String, _ kind: UserStoreKind, _ rows: UserStoreRows) throws -> [String] {
        switch kind {
        case .sqlite:
            return try rows.stored("SELECT name, type, \"notnull\", pk FROM pragma_table_info(?)", [.text(table)]).map {
                "\($0[0].text ?? "") \($0[1].text ?? "") \($0[2].integer == 1 ? "NOT NULL" : "NULL") \($0[3].integer ?? 0)"
            }
        case .postgreSQL:
            let types = ["text": "TEXT", "bigint": "INTEGER"]
            return try rows.stored(
                """
                SELECT c.column_name::text, c.data_type::text, c.is_nullable::text, coalesce(c.collation_name::text, ''),
                       coalesce((SELECT k.ordinal_position FROM information_schema.key_column_usage k
                                 JOIN information_schema.table_constraints t
                                   ON t.constraint_name = k.constraint_name AND t.table_schema = k.table_schema
                                 WHERE t.constraint_type = 'PRIMARY KEY' AND k.table_schema = c.table_schema
                                   AND k.table_name = c.table_name AND k.column_name = c.column_name), 0)
                    FROM information_schema.columns c
                    WHERE c.table_schema = current_schema() AND c.table_name = ?
                    ORDER BY c.ordinal_position
                """, [.text(table)]).filter { $0[0].text != "rowid" }.map { row in
                    if row[1].text == "text" { #expect(row[3].text == "C", "\(table).\(row[0].text ?? "") compares as bytes") }
                    return "\(row[0].text ?? "") \(types[row[1].text ?? ""] ?? row[1].text ?? "") \(row[2].text == "NO" ? "NOT NULL" : "NULL") \(row[4].integer ?? 0)"
                }
        }
    }

    /// A team's id is `team-` and a lowercase UUID, with no full stop; a name of that form, or the shelf's, in any case,
    /// is no person's, and a name that only starts like one is.
    @Test func aTeamsIdHasAFormNoPersonsNameTakes() throws {
        let id = SpaceIDs.newTeam()
        #expect(id.hasPrefix("team-") && id.utf8.count == 41 && !id.contains(".") && id == id.lowercased())
        #expect(SpaceIDs.isSpace(id) && SpaceIDs.newTeam() != id)
        let uuid = "0C9B2A51-6F0E-4C8B-9D7A-3E2F1A0B9C8D"
        for name in ["team-\(uuid.lowercased())", "TEAM-\(uuid)", "Team-\(uuid.lowercased())", "shelf-\(uuid.lowercased())"] {
            #expect(SpaceIDs.isSpace(name), "\(name)")
            #expect(throws: AccountNameProblem.self, "\(name)") { try AccountNames.person(name).get() }
        }
        for name in ["team-alpha", "team-\(uuid)x", "team-\(uuid.replacingOccurrences(of: "-", with: ""))", "xteam-\(uuid)",
                     "team-", "team \(uuid)", "teams-\(uuid)", "erin@example.org"] {
            #expect(!SpaceIDs.isSpace(name), "\(name)")
            #expect(try AccountNames.person(name).get() == name)
        }
        #expect(try AccountNames.person("  team-alpha  ").get() == "team-alpha", "trimmed as any name")
        #expect(TeamRole.viewer.held == [.viewer] && TeamRole.manager.held == [.viewer, .editor, .manager])
    }

    /// Migration 12 gives each user a kind, a person's unless it says otherwise, and makes the members and their runs,
    /// and the space of a stopped send, last, in its key; a kind or a role other than the three is refused; and a
    /// person's memberships and runs go with them.
    @Test(arguments: UserStoreKind.available) func migrationTwelveMakesTheKindTheMembersAndTheirRuns(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        #expect(try Self.columns("users", kind, rows).last == "kind TEXT NOT NULL 0")
        #expect(try Self.columns("members", kind, rows) == [
            "space_id TEXT NOT NULL 1", "member_id TEXT NOT NULL 2", "role TEXT NOT NULL 0", "active_project_id TEXT NULL 0",
            "added_at TEXT NOT NULL 0",
        ])
        #expect(try Self.columns("member_search_runs", kind, rows) == [
            "space_id TEXT NOT NULL 1", "member_id TEXT NOT NULL 2", "search_id TEXT NOT NULL 3", "freshness_data TEXT NOT NULL 0",
        ])
        #expect(try Self.columns("zotero_sends", kind, rows) == [
            "user_id TEXT NOT NULL 1", "subject TEXT NOT NULL 3", "zotero_user_id INTEGER NOT NULL 4", "progress TEXT NOT NULL 0",
            "reason TEXT NULL 0", "recorded_item_count INTEGER NOT NULL 0", "key_updated_at TEXT NOT NULL 0",
            "expires_at TEXT NOT NULL 0", "space_id TEXT NOT NULL 2",
        ])
        #expect(try rows.column("SELECT kind FROM users ORDER BY user_id") == ["person", "person", "person"])
        #expect(throws: (any Error).self) { try rows.run("UPDATE users SET kind = 'robot' WHERE user_id = 'erin'") }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created)
        #expect(throws: (any Error).self) { try Self.addMember("frank", to: team.id, as: TeamRole(rawValue: "viewer")!, rows)
            try rows.run("UPDATE members SET role = 'owner' WHERE member_id = 'frank'") }
        #expect(try store.role(of: "frank", in: team.id) == .viewer, "the role refused, the member kept")

        try store.addSearchSet(.savedSearches, Self.savedSearch("5A000000-0000-4000-8000-000000000001"), for: team.id)
        try store.keepMemberSearchRun("{}", of: "5A000000-0000-4000-8000-000000000001", by: "frank", in: team.id)
        if kind == .sqlite { try rows.run("PRAGMA foreign_keys = ON") }
        try rows.run("DELETE FROM users WHERE user_id = 'frank'")
        #expect(try rows.stored("SELECT count(*) FROM members WHERE member_id = 'frank'") == [[.integer(0)]], "a membership goes with its person")
        #expect(try rows.stored("SELECT count(*) FROM member_search_runs") == [[.integer(0)]], "and the runs with the membership")
    }

    /// A saved search's columns, as the import writes one, with `id`.
    static func savedSearch(_ id: String) -> [String: SQLiteValue] {
        var values: [String: SQLiteValue] = ["id": .text(id)]
        for column in SearchSetTable.savedSearches.table.columns where column.name != "id" {
            values[column.name] = column.optional ? .null : column.kind.sqlType == "INTEGER" ? .integer(0) : .text("")
        }
        values["name"] = .text("Cuba")
        return values
    }

    /// The done-when's migration, on app.db: a store at migration 11, with a user a proxy made and their stopped send,
    /// reaches 12, and the latest after it, after a copy of itself, every user a person and the send their own space's, its
    /// place kept.
    @Test func aStoreAtMigrationElevenReachesTwelveOnAppDB() async throws {
        let directory = try TemporaryDirectory()
        let old = try await UserStoreTests.store(at: 11, in: directory)
        #expect(try old.schemaVersion() == 11)
        let rows = try UserStoreRows(directory.url.appendingPathComponent("app.db"))
        try Self.elevensRows(rows)

        let store = try await UserStoreTests.open(directory)
        #expect(try store.schemaVersion() == UserStoreMigrations.all.count)
        #expect(store.migration?.from == 11 && store.migration?.to == UserStoreMigrations.all.count && store.migration?.backup != nil)
        try Self.expectTwelvesRows(rows, store)
        #expect(try store.enforcesForeignKeys())
    }

    /// What a store at migration 11 holds for the migration's test: a user a proxy made, and two stopped sends of theirs.
    static func elevensRows(_ rows: UserStoreRows) throws {
        try rows.addUser("reader@example.org")
        for subject in ["collection:C0000000-0000-4000-8000-0000000000A1", "document:frus1961-63v06/d1"] {
            try rows.run(
                """
                INSERT INTO zotero_sends (user_id, subject, zotero_user_id, progress, reason, recorded_item_count, key_updated_at, expires_at)
                    VALUES ('reader@example.org', ?, 4210, '{}', NULL, 2, '2026-12-09T00:00:00Z', '2026-12-09T12:00:00Z')
                """, [.text(subject)])
        }
    }

    static func expectTwelvesRows(_ rows: UserStoreRows, _ store: RelationalUserStore) throws {
        #expect(try rows.column("SELECT user_id || ' ' || kind FROM users ORDER BY user_id") == ["owner person", "reader@example.org person"])
        #expect(try store.accounts().map(\.id) == ["owner", "reader@example.org"])
        #expect(try rows.column("SELECT space_id || ' ' || subject FROM zotero_sends ORDER BY rowid") == [
            "reader@example.org collection:C0000000-0000-4000-8000-0000000000A1", "reader@example.org document:frus1961-63v06/d1",
        ], "each its sender's own, in the order the store took them")
        #expect(try rows.stored("SELECT count(*) FROM members") == [[.integer(0)]])
    }

    /// A team is made with its first manager, named as given, and listed by name with its members; a name another team
    /// has, in any case, is refused, but a team's own; a manager the store doesn't hold is made a person only when asked,
    /// and a team's id is no one to make one.
    @Test(arguments: UserStoreKind.available) func aTeamIsMadeWithItsFirstManagerAndRenamed(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let cuba = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created)
        #expect(SpaceIDs.isSpace(cuba.id) && cuba.name == "Cuba Desk" && cuba.createdAt == Self.created)
        #expect(cuba.members == [TeamMember(id: "erin", displayName: "Erin", role: .manager, addedAt: Self.created)])
        #expect(try store.team(cuba.id) == cuba)
        let berlin = try store.makeTeam(named: "Berlin Desk", manager: "frank", makingManager: false, at: Self.later)
        #expect(try store.teams() == [berlin, cuba], "by name")
        #expect(try store.user(cuba.id) == UserAccount(id: cuba.id, displayName: "Cuba Desk"))

        #expect(throws: TeamStoreError.nameTaken("cuba desk")) {
            try store.makeTeam(named: "cuba desk", manager: "erin", makingManager: false, at: Self.later)
        }
        #expect(throws: TeamStoreError.nameTaken("CUBA DESK")) { try store.renameTeam(berlin.id, to: "CUBA DESK") }
        let renamed = try store.renameTeam(cuba.id, to: "cuba desk")
        #expect(renamed.name == "cuba desk" && renamed.members == cuba.members, "its own name, in another case")
        #expect(throws: TeamStoreError.notFound("erin")) { try store.renameTeam("erin", to: "Erin's") }
        let nobody = SpaceIDs.newTeam()
        #expect(throws: TeamStoreError.notFound(nobody)) { try store.renameTeam(nobody, to: "Nobody") }

        #expect(throws: TeamStoreError.noSuchPerson("grace")) {
            try store.makeTeam(named: "Geneva", manager: "grace", makingManager: false, at: Self.later)
        }
        #expect(try store.account("grace") == nil, "no one made")
        #expect(throws: TeamStoreError.noSuchPerson(berlin.id)) {
            try store.makeTeam(named: "Geneva", manager: berlin.id, makingManager: true, at: Self.later)
        }
        #expect(throws: TeamStoreError.noSuchPerson(nobody)) {
            try store.makeTeam(named: "Geneva", manager: nobody, makingManager: true, at: Self.later)
        }
        let geneva = try store.makeTeam(named: "Geneva", manager: "grace", makingManager: true, at: Self.later)
        #expect(try store.account("grace").map { "\($0.displayName) \($0.role.rawValue) \($0.passwordHash == nil)" } == "grace reader true",
                "made as a proxy's first sign-in makes a user")
        #expect(geneva.members.map(\.id) == ["grace"])

        #expect(try store.role(of: "erin", in: cuba.id) == .manager && store.role(of: "frank", in: cuba.id) == nil)
        #expect(try store.memberships(of: "frank") == [Membership(spaceID: berlin.id, name: "Berlin Desk", kind: .team, role: .manager)])
        #expect(try store.memberships(of: "owner").isEmpty)
        #expect(try store.spaces().filter { $0.kind == .team }.map(\.id).sorted() == [berlin.id, cuba.id, geneva.id].sorted())
    }

    /// A manager makes a person a member with a role, or gives a member another (PLAN's S38c): a person the store doesn't
    /// hold is made only when asked, as behind a proxy, and never one of a team's id's form; a member keeps the time they
    /// were added; a team's last manager keeps the role until another is made one; and a name of no team is refused.
    @Test(arguments: UserStoreKind.available) func aPersonIsMadeAMemberAndGivenARole(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let cuba = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created)
        let berlin = try store.makeTeam(named: "Berlin Desk", manager: "frank", makingManager: false, at: Self.created)
        let added = try store.setMember("frank", role: .viewer, in: cuba.id, makingPerson: false, at: Self.later)
        #expect(added.members == [TeamMember(id: "erin", displayName: "Erin", role: .manager, addedAt: Self.created),
                                  TeamMember(id: "frank", displayName: "Frank", role: .viewer, addedAt: Self.later)])
        #expect(try store.role(of: "frank", in: cuba.id) == .viewer && store.role(of: "frank", in: berlin.id) == .manager)
        let raised = try store.setMember("frank", role: .editor, in: cuba.id, makingPerson: false, at: Self.later.addingTimeInterval(60))
        #expect(raised.members.last == TeamMember(id: "frank", displayName: "Frank", role: .editor, addedAt: Self.later),
                "added when first made one")
        #expect(try store.team(cuba.id) == raised)

        #expect(throws: TeamStoreError.noSuchMember("grace")) {
            try store.setMember("grace", role: .viewer, in: cuba.id, makingPerson: false, at: Self.later)
        }
        #expect(try store.user("grace") == nil, "no one made")
        let made = try store.setMember("grace", role: .viewer, in: cuba.id, makingPerson: true, at: Self.later)
        #expect(made.members.map(\.id) == ["erin", "frank", "grace"])
        #expect(try store.account("grace").map { "\($0.displayName) \($0.role.rawValue) \($0.passwordHash == nil)" } == "grace reader true",
                "made as a proxy's first sign-in makes a user")
        let nobody = SpaceIDs.newTeam()
        for name in [berlin.id, berlin.id.uppercased(), nobody] {
            #expect(throws: TeamStoreError.noSuchMember(name), "\(name)") {
                try store.setMember(name, role: .viewer, in: cuba.id, makingPerson: true, at: Self.later)
            }
        }
        #expect(throws: TeamStoreError.notFound("erin")) {
            try store.setMember("frank", role: .viewer, in: "erin", makingPerson: false, at: Self.later)
        }
        #expect(throws: TeamStoreError.notFound(nobody)) {
            try store.setMember("frank", role: .viewer, in: nobody, makingPerson: false, at: Self.later)
        }

        #expect(throws: TeamStoreError.lastManager("erin")) {
            try store.setMember("erin", role: .editor, in: cuba.id, makingPerson: false, at: Self.later)
        }
        #expect(try store.role(of: "erin", in: cuba.id) == .manager, "as it was")
        _ = try store.setMember("frank", role: .manager, in: cuba.id, makingPerson: false, at: Self.later)
        let handed = try store.setMember("erin", role: .viewer, in: cuba.id, makingPerson: false, at: Self.later)
        #expect(handed.members.map { "\($0.id) \($0.role.rawValue)" } == ["erin viewer", "frank manager", "grace viewer"])
        #expect(try store.memberships(of: "frank").map(\.role) == [.manager, .manager])
        #expect(try store.teams().map(\.id).sorted() == [berlin.id, cuba.id].sorted(), "no team made")
    }

    /// A member taken out of a team, or leaving it (PLAN's S39c), takes what they keep there for themselves: their role, the
    /// project they work in, their last run of each saved search, their stopped sends of its records and the copies of its
    /// records that wait in their inbox (S39b). What they added stays the team's, under the name they show, and their own
    /// space is as it was. A send of theirs that was under way
    /// keeps nothing of the team after, and is none of its members' again when they are added once more. Someone who is no
    /// member of the team, and no team at all, are refused.
    @Test(arguments: UserStoreKind.available) func aMemberTakenOutTakesWhatTheyKeepThere(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        let other = try store.makeTeam(named: "Berlin Desk", manager: "frank", makingManager: false, at: Self.created).id
        try store.setMember("frank", role: .editor, in: team, makingPerson: false, at: Self.created)
        // What frank added to the team, and what frank and erin each keep in it for themselves.
        let tag = try store.createTag(named: "Missiles", for: team, at: Self.created)
        let project = "5E000000-0000-4000-8000-000000000001", search = "5E000000-0000-4000-8000-000000000002"
        for space in [team, other] {
            try rows.addProject(project, user: space)
            try store.addSearchSet(.savedSearches, Self.savedSearch(search), for: space)
        }
        let progress = try UserZoteroSendTests.progress(account: 4210, written: UserZoteroSendTests.documents(2))
        let stopped = StoppedZoteroSend(progress: progress, reason: nil, recordedItemCount: 2)
        for person in ["erin", "frank"] {
            try store.setSecret([1, 2, 3], keyID: "k", named: SecretName.zotero.rawValue, of: .user(person), at: Self.created)
            for space in try store.memberships(of: person).map(\.spaceID) {
                try store.setActiveProject(project, of: person, in: space)
                try store.keepMemberSearchRun("{}", of: search, by: person, in: space)
                #expect(try store.keepZoteroSend(stopped, of: UserZoteroSendTests.collection, in: space, keyUpdatedAt: Self.created, for: person))
                try rows.run("INSERT INTO inbox (user_id, id, space_id, kind, about, made_at) VALUES (?, ?, ?, 'copy', '', '2026-10-24T00:00:00.000Z')",
                             [.text(person), .text("from \(space)"), .text(space)])
            }
            #expect(try store.keepZoteroSend(stopped, of: UserZoteroSendTests.collection, in: person, keyUpdatedAt: Self.created, for: person))
        }
        func kept(_ person: String) throws -> [String] {
            try ["members WHERE member_id", "member_search_runs WHERE member_id", "zotero_sends WHERE user_id", "inbox WHERE user_id"].flatMap { table in
                try rows.column("SELECT space_id FROM \(table) = ? ORDER BY space_id", [.text(person)]).map { "\(table.prefix { $0 != " " }) \($0)" }
            }
        }
        let erins = try kept("erin")
        #expect(try kept("frank").count == 9, "a role, a run, a stopped send and a waiting copy in each team, and a send of their own")

        #expect(throws: TeamStoreError.notAMember(person: "owner", space: team)) { try store.removeMember("owner", from: team) }
        #expect(throws: TeamStoreError.notAMember(person: "grace", space: team)) { try store.removeMember("grace", from: team) }
        #expect(throws: TeamStoreError.notFound("frank")) { try store.removeMember("erin", from: "frank") }
        let nobody = SpaceIDs.newTeam()
        #expect(throws: TeamStoreError.notFound(nobody)) { try store.removeMember("frank", from: nobody) }

        try store.removeMember("frank", from: team)
        #expect(try store.role(of: "frank", in: team) == nil && store.memberships(of: "frank").map(\.spaceID) == [other])
        #expect(try store.team(team)?.members.map(\.id) == ["erin"])
        let left = ["members \(other)", "member_search_runs \(other)"] + ["frank", other].sorted().map { "zotero_sends \($0)" } + ["inbox \(other)"]
        #expect(try kept("frank") == left, "what they keep elsewhere, and their own, as it was")
        #expect(try kept("erin") == erins, "and another member's")
        #expect(try store.tags(of: team).map(\.id) == [tag.id], "what they added stays the team's")
        #expect(throws: TeamStoreError.notAMember(person: "frank", space: team)) { try store.removeMember("frank", from: team) }

        // Their send under way as they were taken out ends after, and keeps nothing; and added again, they start afresh.
        #expect(try !store.keepZoteroSend(stopped, of: UserZoteroSendTests.collection, in: team, keyUpdatedAt: Self.created, for: "frank"))
        #expect(try kept("frank") == left)
        try store.setMember("frank", role: .viewer, in: team, makingPerson: false, at: Self.later)
        #expect(try store.activeProjectId(of: "frank", in: team) == nil && store.memberSearchRun(of: search, by: "frank", in: team) == nil)
        #expect(try store.stoppedZoteroSend(of: UserZoteroSendTests.collection, in: team, to: 4210, for: "frank", at: Self.created) == nil)
        #expect(try store.keepZoteroSend(stopped, of: UserZoteroSendTests.collection, in: team, keyUpdatedAt: Self.created, for: "frank"),
                "a member's own once more")
    }

    /// A team always has a manager: its last one is neither taken out nor given another role, and once another is made one,
    /// either may go.
    @Test(arguments: UserStoreKind.available) func aTeamsLastManagerStays(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        try store.setMember("frank", role: .editor, in: team, makingPerson: false, at: Self.created)
        #expect(throws: TeamStoreError.lastManager("erin")) { try store.removeMember("erin", from: team) }
        try store.removeMember("frank", from: team)
        #expect(throws: TeamStoreError.lastManager("erin"), "alone in the team") { try store.removeMember("erin", from: team) }
        try store.setMember("frank", role: .manager, in: team, makingPerson: false, at: Self.later)
        try store.removeMember("erin", from: team)
        #expect(throws: TeamStoreError.lastManager("frank")) { try store.removeMember("frank", from: team) }
        #expect(throws: TeamStoreError.lastManager("frank")) {
            try store.setMember("frank", role: .viewer, in: team, makingPerson: false, at: Self.later)
        }
        #expect(try store.team(team)?.members.map { "\($0.id) \($0.role.rawValue)" } == ["frank manager"])
    }

    /// A change is held to who asks for it and to what they were shown, each read in the change's own transaction (PLAN's
    /// S39c): someone who manages the team no longer, taken out or given another role since they asked, changes no one, and
    /// is not made a manager again by a request of their own; and a change made from a list that has since gone out of date
    /// neither puts back someone taken out, nor changes the role of someone already added, nor of one given another, nor
    /// takes that one out. Anyone takes themself out, whatever their role.
    @Test(arguments: UserStoreKind.available) func aChangeIsHeldToWhoAsksAndWhatTheyWereShown(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        func set(_ person: String, _ role: TeamRole, by asker: String? = nil, shown: MemberChange.Shown? = nil, makingPerson: Bool = false) throws {
            try store.setMember(person, role: role, in: team, makingPerson: makingPerson, at: Self.later,
                                asked: MemberChange(auth: .local, by: asker, shown: shown))
        }
        func remove(_ person: String, by asker: String, shown: MemberChange.Shown? = nil) throws {
            try store.removeMember(person, from: team, asked: MemberChange(auth: .local, by: asker, shown: shown))
        }
        func held() throws -> [String] { try #require(try store.team(team)).members.map { "\($0.id) \($0.role.rawValue)" } }
        try set("frank", .manager, by: "erin", shown: .outside)
        #expect(try held() == ["erin manager", "frank manager"])

        // Erin, an editor now, and then no member, asks as a manager still.
        for (role, members) in [(TeamRole?.some(.editor), ["erin editor", "frank manager"]), (nil, ["frank manager"])] {
            if let role { try set("erin", role, by: "frank") } else { try remove("erin", by: "frank", shown: .member(.editor)) }
            #expect(throws: TeamStoreError.notAManager("erin")) { try set("erin", .manager, by: "erin") }
            #expect(throws: TeamStoreError.notAManager("erin")) { try set("owner", .viewer, by: "erin") }
            #expect(throws: TeamStoreError.notAManager("erin")) { try set("grace", .viewer, by: "erin", makingPerson: true) }
            #expect(throws: TeamStoreError.notAManager("erin")) { try remove("frank", by: "erin") }
            #expect(try held() == members)
        }
        #expect(try store.user("grace") == nil, "and no one is made")

        // From a list that shows someone who has gone, or lacks someone who has come, or has another role for them.
        #expect(throws: TeamStoreError.memberChanged(person: "erin", role: nil)) { try set("erin", .viewer, by: "frank", shown: .member(.manager)) }
        try set("erin", .editor, by: "frank", shown: .outside)
        #expect(throws: TeamStoreError.memberChanged(person: "erin", role: .editor)) { try set("erin", .viewer, by: "frank", shown: .outside) }
        #expect(throws: TeamStoreError.memberChanged(person: "erin", role: .editor)) { try set("erin", .manager, by: "frank", shown: .member(.viewer)) }
        #expect(throws: TeamStoreError.memberChanged(person: "grace", role: nil)) {
            try set("grace", .viewer, by: "frank", shown: .member(.editor), makingPerson: true)
        }
        #expect(throws: TeamStoreError.memberChanged(person: "erin", role: .editor)) { try remove("erin", by: "frank", shown: .member(.viewer)) }
        #expect(throws: TeamStoreError.notAMember(person: "owner", space: team)) { try remove("owner", by: "frank", shown: .member(.viewer)) }
        #expect(try held() == ["erin editor", "frank manager"] && store.user("grace") == nil)
        try set("erin", .viewer, by: "frank", shown: .member(.editor))
        #expect(try held() == ["erin viewer", "frank manager"])
        try remove("erin", by: "erin")
        #expect(try held() == ["frank manager"], "a viewer leaves")
    }

    /// A team's manager is one who can sign in. With accounts, someone whose account is disabled, or who has no password, as
    /// one a proxy made has none, isn't one, though they hold the role: the last who can stays, and they may go; and once
    /// they can sign in, they count. Behind a proxy, which keeps the accounts, whoever it names signs in, and so each counts.
    @Test(arguments: UserStoreKind.available) func aManagerWhoCannotSignInIsNoTeamsLast(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        try store.setDisabled(true, of: "frank", at: Self.created)
        for other in ["frank", "grace"] {
            let team = try store.makeTeam(named: "With \(other)", manager: "erin", makingManager: false, at: Self.created).id
            func members() throws -> [TeamMember] { try #require(try store.team(team)).members }
            func managers() throws -> [String] { try members().filter { $0.role == .manager }.map(\.id) }
            func manage(_ person: String) throws { try store.setMember(person, role: .manager, in: team, makingPerson: true, at: Self.created) }
            func stepDown(_ auth: ServerConfiguration.Auth) throws {
                try store.setMember("erin", role: .viewer, in: team, makingPerson: false, at: Self.later, asked: MemberChange(auth: auth))
            }
            try manage(other)
            #expect(try members().map { $0.canSignIn(by: .local) } == [true, false] && members().map { $0.canSignIn(by: .header) } == [true, true], "\(other)")
            #expect(throws: TeamStoreError.lastManager("erin"), "\(other)") { try store.removeMember("erin", from: team) }
            #expect(throws: TeamStoreError.lastManager("erin"), "\(other)") { try stepDown(.local) }
            try store.removeMember(other, from: team)
            #expect(try managers() == ["erin"], "one who can't sign in may go")

            try manage(other)
            try stepDown(.header)
            #expect(try managers() == [other], "behind a proxy")
            try manage("erin")
            try store.removeMember("erin", from: team, asked: MemberChange(auth: .header, by: "erin"))
            #expect(try managers() == [other], "behind a proxy")

            try manage("erin")
            if other == "frank" { try store.setDisabled(false, of: other, at: Self.later) } else { try store.setPasswordHash("h", of: other) }
            try stepDown(.local)
            #expect(try managers() == [other], "once they can sign in")
        }
    }

    /// Two managers who leave at once, or who each give up the role as the other leaves, leave one of them: each change
    /// reads who manages the team in its own transaction, which the other's waits for.
    @Test(arguments: UserStoreKind.available) func twoManagersLeavingAtOnceLeaveOne(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        for round in 0..<20 {
            for person in ["erin", "frank"] { try store.setMember(person, role: .manager, in: team, makingPerson: false, at: Self.created) }
            let refused = await withTaskGroup(of: String?.self) { group in
                for person in ["erin", "frank"] {
                    group.addTask {
                        do {
                            try await Blocking.run {
                                if round.isMultiple(of: 2) || person == "erin" {
                                    try store.removeMember(person, from: team)
                                } else {
                                    try store.setMember(person, role: .viewer, in: team, makingPerson: false, at: Self.later)
                                }
                            }
                            return nil
                        } catch TeamStoreError.lastManager(let who) {
                            return who
                        } catch {
                            return "\(person): \(error)"
                        }
                    }
                }
                return await group.reduce(into: [String]()) { found, one in if let one { found.append(one) } }
            }
            let managers = try #require(try store.team(team)).members.filter { $0.role == .manager }.map(\.id)
            #expect(managers.count == 1 && refused == managers, "round \(round): refused \(refused), managed by \(managers)")
        }
    }

    /// No one signs in as a team: a proxy's name of a team's id's form, in any case, or a row that is not a person's, is
    /// refused; no account is a team, none is listed, changed or signed in, and a team made an admin with a password
    /// counts toward no admin who can sign in.
    @Test(arguments: UserStoreKind.available) func noOneSignsInAsATeam(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created)
        for name in [team.id, team.id.uppercased(), SpaceIDs.newTeam(), "shelf-0c9b2a51-6f0e-4c8b-9d7a-3e2f1a0b9c8d"] {
            #expect(throws: AccountStoreError.notAPerson(name)) { try store.signedInUser(name, at: Self.created) }
        }
        try rows.run("INSERT INTO users (user_id, display_name, created_at, kind) VALUES ('desk', 'Desk', '2026-10-24T00:00:00Z', 'team')")
        #expect(throws: AccountStoreError.notAPerson("desk")) { try store.signedInUser("desk", at: Self.created) }
        #expect(try store.signedInUser("grace", at: Self.created) == UserAccount(id: "grace", displayName: "grace"), "a person's name as before")

        #expect(try store.accounts().map(\.id) == ["erin", "frank", "grace", "owner"], "people alone")
        #expect(try store.account(team.id) == nil)
        #expect(throws: AccountStoreError.notAPerson(team.id)) {
            try store.addAccount(team.id, displayName: "A desk", role: .admin, passwordHash: "h", at: Self.created)
        }
        let unused = SpaceIDs.newTeam()
        #expect(throws: AccountStoreError.notAPerson(unused)) {
            try store.addAccount(unused, displayName: "A desk", role: .admin, passwordHash: "h", at: Self.created)
        }
        #expect(throws: AccountStoreError.notAPerson(team.id)) { try store.setPasswordHash("h", of: team.id) }
        #expect(throws: AccountStoreError.notAPerson(team.id)) { try store.setRole(.admin, of: team.id) }
        #expect(throws: AccountStoreError.notAPerson(team.id)) { try store.setDisabled(true, of: team.id, at: Self.created) }
        #expect(throws: AccountStoreError.notAPerson(team.id)) { try store.changeAccount(team.id, role: .admin, disabled: nil, at: Self.created) }
        #expect(throws: AccountStoreError.notAPerson(team.id)) { try store.setDisplayName("A desk", of: team.id) }
        #expect(throws: AccountStoreError.notAPerson(team.id)) {
            try store.startSession(UserAccountTests.session(for: team.id))
        }
        #expect(try rows.column("SELECT coalesce(password_hash, '-') || ' ' || role FROM users WHERE user_id = ?", [.text(team.id)]) == ["- reader"])

        // Made an admin with a password behind the store's back, the team still counts for nothing: erin is the last.
        try rows.run("UPDATE users SET role = 'admin', password_hash = 'h' WHERE user_id = ?", [.text(team.id)])
        #expect(throws: AccountStoreError.lastAdmin("erin")) { try store.changeAccount("erin", role: .reader, disabled: nil, at: Self.created) }

        let erin = try store.setDisplayName("Erin Ames", of: "erin")
        #expect(erin.displayName == "Erin Ames")
        #expect(try store.user("erin")?.displayName == "Erin Ames")
        #expect(throws: AccountStoreError.notFound("nobody")) { try store.setDisplayName("Nobody", of: "nobody") }

        // A person made before migration 12 under a name of a team's id's form, which nothing then refused, with a
        // password and a session: the session signs no one in, and no new one starts.
        let legacy = "team-7e1d2c3b-4a5f-4e6d-8c7b-9a0f1e2d3c4b"
        try rows.run("INSERT INTO users (user_id, display_name, created_at, password_hash) VALUES (?, 'Old', '2026-10-24T00:00:00Z', 'h')",
                     [.text(legacy)])
        let kept = UserAccountTests.session(for: legacy)
        try rows.run("INSERT INTO sessions (session_id, user_id, created_at, last_used_at, expires_at) VALUES (?, ?, ?, ?, ?)",
                     [.text(kept.id), .text(legacy), .text(UserStoreDate.text(kept.createdAt)), .text(UserStoreDate.text(kept.lastUsedAt)),
                      .text(UserStoreDate.text(kept.expiresAt))])
        #expect(try store.session(kept.id, at: kept.createdAt) == nil)
        #expect(throws: AccountStoreError.notAPerson(legacy)) { try store.startSession(UserAccountTests.session(for: legacy), passwordHash: "h") }
        #expect(throws: AccountStoreError.notAPerson(legacy)) { try store.setPasswordHash("h", of: legacy) }
        let erinsSession = UserAccountTests.session(for: "erin")
        try store.startSession(erinsSession)
        #expect(try store.session(erinsSession.id, at: erinsSession.createdAt)?.account.id == "erin", "a person's session as before")
    }

    /// Deleting a team leaves nothing of it in any table, nor in what the kit's search reads, whichever table its rows
    /// are in, the web's own among them: its members, their runs and project there, the stopped sends of its records, the
    /// copies of its records that wait in anyone's inbox, its keys and verdicts; and only once what it holds is what the confirmation named. A person's research is as it
    /// was, and a person is no team to delete.
    @Test(arguments: UserStoreKind.available) func deletingATeamLeavesNothingOfIt(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        try Self.addMember("frank", to: team, as: .editor, rows)
        let ids = try Self.everyTable(for: team, rows)
        try Self.everyTable(for: "erin", rows)
        let tag = try store.createTag(named: "Kept", for: team, at: Self.created)
        try store.setTags([tag.id], of: Self.d1, for: team, at: Self.created)
        _ = try UserNoteTests.make(store, "Wheat for Egypt.", user: team)
        try store.setSecret([1, 2, 3], keyID: "k", named: "nara", of: .user(team), at: Self.created)
        try store.recordSemanticFeedback(SemanticFeedbackEntry(recordedAt: Self.created, anchor: "frus1961-63v06/d1",
                                                               neighbour: "frus1961-63v06/d2", verdict: .helpful, cosine: 0.7,
                                                               era: "2", sameVolume: true, provenanceDigest: nil), for: team)
        let project = try #require(ids["projects"])
        try store.setActiveProject(project, of: "frank", in: team)
        try store.keepMemberSearchRun("{}", of: try #require(ids["saved_searches"]), by: "frank", in: team)
        try store.setSecret([1, 2, 3], keyID: "k", named: SecretName.zotero.rawValue, of: .user("frank"), at: Self.created)
        let progress = try UserZoteroSendTests.progress(account: 4210, written: UserZoteroSendTests.documents(2))
        let stopped = StoppedZoteroSend(progress: progress, reason: nil, recordedItemCount: 2)
        try store.keepZoteroSend(stopped, of: UserZoteroSendTests.collection, in: team, keyUpdatedAt: Self.created, for: "frank")
        try store.keepZoteroSend(stopped, of: UserZoteroSendTests.collection, in: "frank", keyUpdatedAt: Self.created, for: "frank")
        try store.sendCopy(from: team, to: "frank", by: "erin", signingInBy: .local, at: Self.created, UserCopyTests.sent("Wheat for Egypt."))
        try store.sendCopy(from: "frank", to: "erin", by: "frank", signingInBy: .local, at: Self.created, UserCopyTests.sent("Frank's own."))
        let erinBefore = try store.researchHoldings(of: "erin")
        let held = try store.researchHoldings(of: team)
        #expect(held.filter { $0.value == 0 }.map(\.key).isEmpty, "a row of the team's in every table that counts: \(held)")
        #expect(held["zotero_sends"] == 1 && held["member_search_runs"] == 1 && held["inbox"] == 1)
        let mark = try store.searchMark()

        var stale = held
        stale["notes", default: 0] += 1
        #expect(throws: ResearchErasureError.changed(held)) { try store.deleteTeam(team, expected: stale) }
        #expect(try store.team(team) != nil, "nothing deleted")
        #expect(throws: TeamStoreError.notFound("erin")) { try store.deleteTeam("erin", expected: erinBefore) }

        #expect(try store.deleteTeam(team, expected: held) == held)
        #expect(try store.team(team) == nil && store.user(team) == nil && store.teams().isEmpty)
        #expect(try Self.rowsNaming(team, kind, rows).isEmpty)
        #expect(try rows.searched("SELECT count(*) FROM user_search WHERE user_id = ?", [.text(team)]) == [[.integer(0)]])
        #expect(try rows.searched("SELECT count(*) FROM tag_assignments WHERE user_id = ?", [.text(team)]) == [[.integer(0)]],
                "nor what the kit's search reads")
        #expect(try store.researchHoldings(of: "erin") == erinBefore, "a person's research as it was")
        #expect(try store.stoppedZoteroSend(of: UserZoteroSendTests.collection, in: "frank", to: 4210, for: "frank", at: Self.created) == stopped,
                "and a member's own send")
        #expect(try store.memberships(of: "frank").isEmpty && store.account("frank") != nil)
        #expect(try store.searchMark() > mark, "no search kept from before it is given again")
        #expect(throws: TeamStoreError.notFound(team)) { try store.deleteTeam(team, expected: held) }
    }

    /// Every column of every table that holds `name`, as `table.column`, on either store: app.db's every column, and the
    /// PostgreSQL store's every text, a comparison of another type there being an error.
    static func rowsNaming(_ name: String, _ kind: UserStoreKind, _ rows: UserStoreRows) throws -> [String] {
        let columns: [(String, String)]
        switch kind {
        case .sqlite:
            columns = try rows.column("SELECT name FROM sqlite_master WHERE type = 'table'").flatMap { table in
                try rows.column("SELECT name FROM pragma_table_info(?)", [.text(table)]).map { (table, $0) }
            }
        case .postgreSQL:
            columns = try rows.stored(
                """
                SELECT table_name::text, column_name::text FROM information_schema.columns
                    WHERE table_schema = current_schema() AND data_type = 'text'
                """).compactMap { row in row[0].text.flatMap { table in row[1].text.map { (table, $0) } } }
        }
        #expect(columns.count > 100, "every table's columns")
        return try columns.filter { table, column in
            try rows.stored("SELECT count(*) FROM \(table) WHERE \(column) = ?", [.text(name)]) != [[.integer(0)]]
        }.map { "\($0).\($1)" }
    }

    /// What a member keeps in a team for themselves: the project they work in there, one of the team's, which follows the
    /// project's merge and goes with its deletion, beside what they keep in their own space; and their run of each of
    /// the team's saved searches, kept in place of the one before, and gone with the search. A non-member keeps nothing.
    @Test(arguments: UserStoreKind.available) func whatAMemberKeepsFollowsTheTeamsProjectsAndSearches(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        try Self.addMember("frank", to: team, as: .viewer, rows)
        let (first, second, own) = ("5B000000-0000-4000-8000-000000000001", "5B000000-0000-4000-8000-000000000002",
                                    "5B000000-0000-4000-8000-000000000003")
        try rows.addProject(first, user: team, name: "Embargo")
        try rows.addProject(second, user: team, name: "Missiles")
        try rows.addProject(own, user: "frank", name: "Mine")
        try store.setActiveProject(own, for: "frank")
        try store.setActiveProject(first.lowercased(), of: "frank", in: team)
        #expect(try store.activeProjectId(of: "frank", in: team) == first, "as the team holds its id")
        #expect(try store.activeProjectId(of: "erin", in: team) == nil && store.activeProjectId(of: "frank") == own)
        #expect(throws: ProjectStoreError.projectNotFound(own)) { try store.setActiveProject(own, of: "frank", in: team) }
        #expect(throws: TeamStoreError.notAMember(person: "owner", space: team)) { try store.setActiveProject(first, of: "owner", in: team) }

        try store.mergeProject(first, into: second, for: team, at: Self.later)
        #expect(try store.activeProjectId(of: "frank", in: team) == second, "a merge takes each member to the project it keeps")
        #expect(try store.deleteProject(second, for: team))
        #expect(try store.activeProjectId(of: "frank", in: team) == nil)
        #expect(try rows.stored("SELECT active_project_id FROM members WHERE member_id = 'frank'") == [[.null]])
        #expect(try store.activeProjectId(of: "frank") == own, "and their own as it was")

        let search = "5C000000-0000-4000-8000-000000000001"
        try store.addSearchSet(.savedSearches, Self.savedSearch(search), for: team)
        #expect(try store.memberSearchRun(of: search, by: "frank", in: team) == nil)
        #expect(try store.keepMemberSearchRun(#"{"a":1}"#, of: search.lowercased(), by: "frank", in: team))
        #expect(try store.keepMemberSearchRun(#"{"a":2}"#, of: search, by: "frank", in: team))
        #expect(try store.memberSearchRun(of: search, by: "frank", in: team) == #"{"a":2}"#, "in place of the one before")
        #expect(try store.memberSearchRun(of: search, by: "erin", in: team) == nil, "each member's own")
        #expect(try rows.column("SELECT search_id FROM member_search_runs") == [search], "under the id the team holds")
        #expect(try !store.keepMemberSearchRun("{}", of: "5C000000-0000-4000-8000-000000000009", by: "frank", in: team), "no such search")
        #expect(throws: TeamStoreError.notAMember(person: "owner", space: team)) {
            try store.keepMemberSearchRun("{}", of: search, by: "owner", in: team)
        }
        #expect(try store.deleteSearchSet(.savedSearches, id: search, for: team))
        #expect(try rows.stored("SELECT count(*) FROM member_search_runs") == [[.integer(0)]], "gone with the search")
    }

    /// An erasure of a team's research takes what its members keep of it, their runs, the project each works in there, their
    /// stopped sends of its records and the copies of them that wait in an inbox, and keeps the members; a person's takes
    /// what they keep in each team, what waits in their inbox and what they sent of their own that waits in another's, and
    /// keeps their memberships and the team's research.
    @Test(arguments: UserStoreKind.available) func anErasureTakesWhatEachKeepsOfATeam(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await Self.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        try Self.addMember("frank", to: team, as: .editor, rows)
        let project = "5D000000-0000-4000-8000-000000000001"
        try rows.addProject(project, user: team)
        _ = try UserNoteTests.make(store, "Wheat for Egypt.", user: team)
        let search = "5D000000-0000-4000-8000-000000000002"
        try store.addSearchSet(.savedSearches, Self.savedSearch(search), for: team)
        try store.setSecret([1, 2, 3], keyID: "k", named: SecretName.zotero.rawValue, of: .user("frank"), at: Self.created)
        let progress = try UserZoteroSendTests.progress(account: 4210, written: UserZoteroSendTests.documents(2))
        let stopped = StoppedZoteroSend(progress: progress, reason: nil, recordedItemCount: 2)
        for member in ["erin", "frank"] {
            try store.setActiveProject(project, of: member, in: team)
            try store.keepMemberSearchRun("{}", of: search, by: member, in: team)
        }
        try store.keepZoteroSend(stopped, of: UserZoteroSendTests.collection, in: team, keyUpdatedAt: Self.created, for: "frank")
        try store.keepZoteroSend(stopped, of: UserZoteroSendTests.collection, in: "frank", keyUpdatedAt: Self.created, for: "frank")
        for (space, person, sender) in [(team, "frank", "erin"), ("frank", "erin", "frank"), (team, "erin", "frank")] {
            try store.sendCopy(from: space, to: person, by: sender, signingInBy: .local, at: Self.created, UserCopyTests.sent("Wheat for Egypt."))
        }

        // frank's erasure: their key, their two sends, their run and their project in the team, the copy that waits for them and
        // the one of their own that waits for erin; their membership stays.
        let frank = try UserErasureTests.held(store, "frank")
        #expect(frank == ["secrets": 1, "zotero_sends": 2, "member_search_runs": 1, "inbox": 2])
        #expect(try store.eraseResearch(of: "frank", expected: try store.researchHoldings(of: "frank")).values.reduce(0, +) == 6)
        #expect(try store.role(of: "frank", in: team) == .editor)
        #expect(try store.activeProjectId(of: "frank", in: team) == nil && store.activeProjectId(of: "erin", in: team) == project)
        #expect(try store.memberSearchRun(of: search, by: "erin", in: team) == "{}")

        // The team's: its records and their versions, the note's and the saved search's (S38d), and erin's run and project
        // there, with the copy that waits for erin; its members stay.
        #expect(try UserErasureTests.held(store, team) == ["notes": 1, "projects": 1, "saved_searches": 1, "member_search_runs": 1,
                                                           "inbox": 1, "record_versions": 2])
        try store.eraseResearch(of: team, expected: try store.researchHoldings(of: team))
        #expect(try UserErasureTests.held(store, team).isEmpty)
        #expect(try store.team(team)?.members.map(\.id) == ["erin", "frank"])
        #expect(try store.activeProjectId(of: "erin", in: team) == nil)
        #expect(try rows.stored("SELECT count(*) FROM members WHERE active_project_id IS NOT NULL") == [[.integer(0)]])
        #expect(try rows.searched("SELECT count(*) FROM user_search WHERE user_id = ?", [.text(team)]) == [[.integer(0)]])
    }

    /// Rule 3's hold on the schema: every table that names a user by a foreign key, or a member, follows its row's
    /// deletion (ON DELETE CASCADE), as a team's deletion counts on; and each is one an erasure empties, or one it keeps
    /// by name, with why. A column that names a user with no key is the instance's record.
    @Test(arguments: UserStoreKind.available) func everyTableThatNamesAUserFollowsItsDeletionAndItsErasure(_ kind: UserStoreKind) async throws {
        let (_, rows, test) = try await UserTagTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        // Each foreign key: its table, the table it names, and whether a deletion there takes its rows.
        let keys: [(table: String, names: String, cascades: Bool)]
        switch kind {
        case .sqlite:
            keys = try rows.column("SELECT name FROM sqlite_master WHERE type = 'table'").flatMap { table in
                try rows.stored("SELECT \"table\", on_delete FROM pragma_foreign_key_list(?)", [.text(table)]).map {
                    (table, $0[0].text ?? "", $0[1].text == "CASCADE")
                }
            }
        case .postgreSQL:
            keys = try rows.stored(
                """
                SELECT t.relname::text, r.relname::text, c.confdeltype::text FROM pg_constraint c
                    JOIN pg_class t ON t.oid = c.conrelid JOIN pg_class r ON r.oid = c.confrelid
                    JOIN pg_namespace n ON n.oid = t.relnamespace
                    WHERE c.contype = 'f' AND n.nspname = current_schema()
                """).map { ($0[0].text ?? "", $0[1].text ?? "", $0[2].text == "c") }
        }
        let held = keys.filter { !$0.cascades }
        #expect(held.isEmpty, "\(held)")
        let naming = Set(keys.filter { $0.names == "users" || $0.names == RelationalUserStore.membersTable }.map(\.table))
        // The two an erasure keeps: a person's sessions, since the account stays, and who is in each team.
        let kept: Set<String> = ["sessions", RelationalUserStore.membersTable]
        let erased = Set(UserStoreSchema.erased.map(\.name) + RelationalUserStore.erasedBeside)
        #expect(naming == erased.union(kept), "erased but not named: \(erased.subtracting(naming)); named but neither: \(naming.subtracting(erased.union(kept)))")
        #expect(keys.allSatisfy { $0.names == "users" || $0.names == RelationalUserStore.membersTable }, "and they name nothing else")
    }

    /// A backup of a store with a team, its members and its research, restores it whole, after the team's deletion.
    @Test func aBackupWithTeamsRestores() async throws {
        let directory = try TemporaryDirectory()
        let files = try await UserStoreRestoreTests.store(in: directory, tags: [])
        let (team, dump) = try await Self.teamInStore(files)
        let backup = try await UserStoreRestoreTests.backUp(files)
        try await Self.deleteTeam(team, in: files)

        _ = try await UserStoreRestoreTests.restore(backup, files)
        let store = try await SQLiteUserStore(url: files.userStore, backupsDirectory: files.backupsDirectory)
        #expect(store.migration == nil)
        let restored = try #require(try store.team(team))
        #expect(restored.members.map { "\($0.id) \($0.role.rawValue)" } == ["erin manager", "frank viewer"])
        #expect(try store.activeProjectId(of: "frank", in: team) == "5E000000-0000-4000-8000-000000000001")
        #expect(try StoreDump(files.userStore) == dump, "everything as it was backed up")
    }

    /// A team in the stopped server's store: erin its manager, frank a viewer working in its project, with a note; and
    /// what the store then holds.
    static func teamInStore(_ files: DataDirectory) async throws -> (String, StoreDump) {
        let store = try await SQLiteUserStore(url: files.userStore, backupsDirectory: files.backupsDirectory)
        try store.addAccount("erin", displayName: "Erin", role: .admin, passwordHash: "h", at: created)
        try store.addAccount("frank", displayName: "Frank", role: .reader, passwordHash: "h", at: created)
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: created).id
        let rows = try UserStoreRows(files.userStore)
        try addMember("frank", to: team, as: .viewer, rows)
        try rows.addProject("5E000000-0000-4000-8000-000000000001", user: team)
        try store.setActiveProject("5E000000-0000-4000-8000-000000000001", of: "frank", in: team)
        _ = try UserNoteTests.make(store, "Wheat for Egypt.", user: team)
        rows.closeConnections()
        return (team, try StoreDump(files.userStore))
    }

    static func deleteTeam(_ team: String, in files: DataDirectory) async throws {
        let store = try await SQLiteUserStore(url: files.userStore, backupsDirectory: files.backupsDirectory)
        try store.deleteTeam(team, expected: try store.researchHoldings(of: team))
        #expect(try store.team(team) == nil)
    }
}

/// The PostgreSQL store's half of the done-when's migration.
@Suite(.enabled(if: TestPostgreSQL.isConfigured, "the PostgreSQL store's own tests need a database: FRUS_TEST_POSTGRES_URL, as scripts/swift --postgres sets"))
struct PostgreSQLTeamMigrationTests {
    /// A store at migration 11, with a user a proxy made and their stopped sends, reaches 12 and the latest, as app.db does.
    @Test func aStoreAtMigrationElevenReachesTwelve() async throws {
        try await PostgreSQLUserStoreTests.inSchema { configuration, directory in
            let old = try await PostgreSQLUserStoreTests.open(configuration, in: directory,
                                                               migrations: Array(PostgreSQLMigrations.all.prefix(11)))
            #expect(try old.schemaVersion() == 11)
            let rows = try UserStoreRows(postgreSQL: configuration, searchCopy: directory.url.appendingPathComponent("user-search.db"))
            defer { rows.closeConnections() }
            try UserTeamTests.elevensRows(rows)
            old.close()

            let store = try await PostgreSQLUserStoreTests.open(configuration, in: directory)
            defer { store.close() }
            #expect(store.migration == UserStoreMigration(from: 11, to: PostgreSQLMigrations.all.count, backup: nil))
            try UserTeamTests.expectTwelvesRows(rows, store)
            let names = try rows.column(
                "SELECT conname::text FROM pg_constraint WHERE conrelid = 'zotero_sends'::regclass AND contype IN ('p', 'f') ORDER BY conname")
            #expect(names == ["zotero_sends_pkey", "zotero_sends_space_id_fkey", "zotero_sends_user_id_fkey"],
                    "named as a new table's would be")
        }
    }
}
