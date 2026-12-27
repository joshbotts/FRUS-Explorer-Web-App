// Teams in the store (PLAN's S38b): a team is a row of `users` that no one signs in as, of the kind `team`, whose
// research every table keeps as it keeps a person's, by its id; its members are people, each with a role, in `members`
// (migration 12), beside what each keeps in the team for themselves, the project they work in and, in
// `member_search_runs`, when they last ran each of the team's saved searches. An admin makes a team with its first
// manager, renames it and deletes it (Administration ▸ Teams). Since S38c a manager makes a person a member with a role,
// or gives a member another (`setMember`), and the guard before a team's routes reads a member's role at each request;
// since S39c a manager takes a member out of the team, or a member leaves it (`removeMember`), and an admin names another
// manager. A team always has a manager who can sign in. Written once, on `RelationalUserStore`, in SQL both stores read.

import Foundation

/// What a row of `users` is (migration 12).
public enum UserKind: String, Sendable, Codable, CaseIterable {
    /// Someone who signs in: through a proxy, with an account, or the one user of a server with no sign-in.
    case person
    /// A team, whose members read and change its research by their roles, and as whom no one signs in.
    case team
    /// The shelf everyone on the server reads (PLAN's S40d), one for the whole server.
    case shelf
}

/// The ids of the spaces that are not one person's own: a team's, `team-` and a UUID in lowercase, and the shelf's,
/// `shelf-` and one. No person's name may take that form, in any case, so that the guard tells a space from a person by
/// the id alone, and no proxy, account or command names one as someone who signs in. The form has no full stop, so that
/// an address whose last part is a team's id is never taken for a file's.
public enum SpaceIDs {
    public static let teamPrefix = "team-"
    public static let shelfPrefix = "shelf-"

    /// A new team's id.
    public static func newTeam() -> String { teamPrefix + UUID().uuidString.lowercased() }

    /// Whether `name` has the form of a team's id or the shelf's, in any case: the one test that tells a space from a
    /// person by name.
    public static func isSpace(_ name: String) -> Bool {
        let lowered = name.lowercased()
        for prefix in [teamPrefix, shelfPrefix] where lowered.hasPrefix(prefix) {
            let rest = String(lowered.dropFirst(prefix.count))
            if rest.utf8.count == 36, UUID(uuidString: rest) != nil { return true }
        }
        return false
    }
}

/// A member's role in a team (PLAN's phase 6): a viewer reads the team's records, an editor also changes them, and a
/// manager also runs the team.
public enum TeamRole: String, Sendable, Codable, CaseIterable {
    case viewer, editor, manager

    /// The roles a member of this one holds, each the one before it and more.
    public var held: [TeamRole] { Array(Self.allCases.prefix { $0 != self }) + [self] }
}

/// A person in a team.
public struct TeamMember: Sendable, Equatable {
    public let id: String
    public var displayName: String
    public var role: TeamRole
    public var addedAt: Date?
    /// Whether they have a password, and whether an admin has disabled their account, which a sign-in with an account asks.
    public var hasPassword: Bool
    public var isDisabled: Bool

    public init(id: String, displayName: String, role: TeamRole, addedAt: Date?, hasPassword: Bool = true, isDisabled: Bool = false) {
        self.id = id
        self.displayName = displayName
        self.role = role
        self.addedAt = addedAt
        self.hasPassword = hasPassword
        self.isDisabled = isDisabled
    }

    /// Whether they can sign in to a server that signs people in by `auth`, and so act by their role: with an account, as
    /// `Account.canSignIn` says, or behind a proxy, whoever it names.
    public func canSignIn(by auth: ServerConfiguration.Auth) -> Bool { auth != .local || (hasPassword && !isDisabled) }
}

/// What a change to someone's place in a team is held to, read in the change's own transaction (PLAN's S39c), so that
/// neither a request that waited nor a page left open undoes what another manager has done since.
public struct MemberChange: Sendable, Equatable {
    /// What a page showed of the person it changes.
    public enum Shown: Sendable, Equatable {
        /// No member of the team.
        case outside
        case member(TeamRole)

        var role: TeamRole? {
            switch self {
            case .outside: nil
            case .member(let role): role
            }
        }
    }

    /// How the server signs people in: the manager a team always has is one who can.
    public var auth: ServerConfiguration.Auth
    /// The manager who asks, who must manage the team still; nil for an admin, who is no member of it.
    public var by: String?
    /// What the page they asked on showed of the person, which must hold still; nil where it isn't said.
    public var shown: Shown?

    public init(auth: ServerConfiguration.Auth, by: String? = nil, shown: Shown? = nil) {
        self.auth = auth
        self.by = by
        self.shown = shown
    }
}

/// A team, as Administration ▸ Teams shows it: its name, and who is in it with what role.
public struct Team: Sendable, Equatable {
    public let id: String
    public var name: String
    public var createdAt: Date?
    /// Its members, by name.
    public var members: [TeamMember]
}

/// A space a person is a member of, with their role there: what the guard reads (S38c).
public struct Membership: Sendable, Equatable {
    public let spaceID: String
    public var name: String
    public var kind: UserKind
    public var role: TeamRole
}

/// One row of `users`, for what goes through everyone's research: a person, a team or the shelf.
public struct Space: Sendable, Equatable {
    public let id: String
    public let kind: UserKind
    /// When a person was disabled; nil for one who is not, and for a team or the shelf.
    public let disabledAt: Date?
    /// How many of its members change its records, its editors and managers, and are not disabled; none for a person.
    public let activeEditors: Int

    /// Whether someone can act for it now, as reviewing a change to a document its research is on asks: a person who is
    /// not disabled, or a team or the shelf with an editor or a manager who is not.
    public var canAct: Bool { kind == .person ? disabledAt == nil : activeEditors > 0 }
}

/// Why the store refused a change to a team.
public enum TeamStoreError: Error, Equatable, CustomStringConvertible {
    /// The store holds no team with this id.
    case notFound(String)
    /// Another team has this name, in any case.
    case nameTaken(String)
    /// The person named to manage a new team is no person the store holds, and was not to be made.
    case noSuchPerson(String)
    /// The person is not a member of the space.
    case notAMember(person: String, space: String)
    /// The person named a member is no person the store holds, and was not to be made (PLAN's S38c).
    case noSuchMember(String)
    /// The change would leave the team with no manager who can sign in (PLAN's S38c).
    case lastManager(String)
    /// The person who asks for the change manages the team no longer (PLAN's S39c).
    case notAManager(String)
    /// The person is no longer as the page that asked for the change showed them: in the team with this role, or outside
    /// it for nil (PLAN's S39c).
    case memberChanged(person: String, role: TeamRole?)

    public var description: String {
        switch self {
        case .notFound(let id): "There is no team \(id)."
        case .nameTaken(let name): "There is already a team named \(name)."
        case .noSuchPerson(let name): "There is no one named \(name) to make the team's manager."
        case .notAMember(let person, let space): "\(person) is not a member of \(space)."
        case .noSuchMember(let name): "There is no one named \(name) to make a member."
        case .lastManager(let name): "\(name) is the team's last manager, and a team always has one."
        case .notAManager(let name): "\(name) no longer manages the team."
        case .memberChanged(let person, let role): "\(person) is now \(role.map { "a member of the team, its \($0.rawValue)" } ?? "no member of the team")."
        }
    }
}

/// Where the teams are kept: rows of `users` of the kind `team`, and their members (migration 12).
public protocol TeamStore: Sendable {
    /// Every team, by name, each with its members.
    func teams() throws -> [Team]
    /// The team with this id, or nil, as for a person's id.
    func team(_ id: String) throws -> Team?
    /// Makes a team named `name` at `time`, with `manager` as its first manager. A manager the store does not hold is
    /// made a person first when `makingManager`, as a proxy's first sign-in would make them (the owner's answer of 13
    /// December), and is otherwise `TeamStoreError.noSuchPerson`, as is a name that is not a person's. A name another
    /// team has, in any case, is `nameTaken`.
    @discardableResult
    func makeTeam(named name: String, manager: String, makingManager: Bool, at time: Date) throws -> Team
    /// Gives the team a new name, refused as `nameTaken` when another team has it.
    @discardableResult
    func renameTeam(_ id: String, to name: String) throws -> Team
    /// Deletes the team, if what it holds is still `expected`, the holdings the confirmation named
    /// (`ResearchErasureStore.researchHoldings(of:)`); else `ResearchErasureError.changed`, with what it holds now, and
    /// nothing is deleted. Every row that names it goes with it, in every table, and what the kit's search reads of it.
    /// Gives what it held.
    @discardableResult
    func deleteTeam(_ id: String, expected: [String: Int]) throws -> [String: Int]
    /// Makes `person` a member of the team `space` with `role`, or gives a member that role (PLAN's S38c, for the
    /// manager's route and the cast every later row tests with). A person the store does not hold is made first when
    /// `makingPerson`, as a proxy's first sign-in would make them, and is otherwise `TeamStoreError.noSuchMember`, as is a
    /// name that is not a person's. A team the store doesn't hold is `notFound`; a change that leaves the team with no
    /// manager who can sign in, `lastManager`; and one that `asked` no longer holds for, `notAManager` or `memberChanged`.
    /// Gives the team as it then stands.
    @discardableResult
    func setMember(_ person: String, role: TeamRole, in space: String, makingPerson: Bool, at time: Date, asked: MemberChange) throws -> Team
    /// Takes `person` out of the team `space`, as a manager asks or as they leave (PLAN's S39c), with what they keep there
    /// for themselves: their role, the project they work in there, their last run of each of its saved searches, their
    /// sends to Zotero of its records that stopped part-way, and the copies of its records that wait in their inbox
    /// (S39b), which they've neither kept nor dismissed. What they added stays the team's, under their name. A team
    /// always has a manager who can sign in, so its last one stays, `lastManager`, as `setMember` keeps their role. One that
    /// `asked` no longer holds for is `memberChanged`, or `notAManager`, but anyone takes themself out, whatever their role.
    /// Each is read in the change's own transaction. A team the store doesn't hold is `notFound`, and someone who is no
    /// member of it `notAMember`.
    func removeMember(_ person: String, from space: String, asked: MemberChange) throws
    /// The role `person` holds in `space`, or nil when they are not a member of it.
    func role(of person: String, in space: String) throws -> TeamRole?
    /// The spaces `person` is a member of, by name.
    func memberships(of person: String) throws -> [Membership]
    /// Every row of `users`, by id: the people, the teams and the shelf.
    func spaces() throws -> [Space]
    /// The project `member` works in, in `space`, as `ProjectStore.activeProjectId(of:)` gives a person's own: the
    /// space's project of the id they chose, or nil for none, or one since deleted.
    func activeProjectId(of member: String, in space: String) throws -> String?
    /// Makes `id`, a project of `space`'s, the one `member` works in there, or none for nil. Refused as
    /// `ProjectStoreError.projectNotFound` for a project the space doesn't hold, and as `TeamStoreError.notAMember`
    /// unless they are a member.
    func setActiveProject(_ id: String?, of member: String, in space: String) throws
    /// When `member` last ran `space`'s saved search `search`, and what it found then: the kit's `SavedSearchFreshness` as
    /// a saved search's `freshness_data` holds it; nil for a search they have not run there.
    func memberSearchRun(of search: String, by member: String, in space: String) throws -> String?
    /// Keeps `freshness` as `member`'s last run of `space`'s saved search `search`, in place of the one kept; false,
    /// keeping nothing, when the space holds no such search. It is kept with no count where the search's parameters are no
    /// longer `parameters`, by which the run counted, as one's own is (`SearchSetStore.keepSearchRun(_:of:counting:for:)`).
    /// `TeamStoreError.notAMember` unless they are a member.
    @discardableResult
    func keepMemberSearchRun(_ freshness: String, of search: String, counting parameters: String?, by member: String,
                             in space: String) throws -> Bool
}

extension TeamStore {
    /// `setMember`, held to nothing but the team's own rules, on a server with accounts.
    @discardableResult
    public func setMember(_ person: String, role: TeamRole, in space: String, makingPerson: Bool, at time: Date) throws -> Team {
        try setMember(person, role: role, in: space, makingPerson: makingPerson, at: time, asked: MemberChange(auth: .local))
    }

    /// `removeMember`, whoever asks, on a server with accounts.
    public func removeMember(_ person: String, from space: String) throws {
        try removeMember(person, from: space, asked: MemberChange(auth: .local))
    }
}

extension RelationalUserStore: TeamStore {
    /// The members' table (migration 12), which a team's deletion takes with it.
    public static let membersTable = "members"
    /// What each member keeps of a team's saved searches' runs, which an erasure takes with the team's research, or with
    /// the member's.
    public static let memberSearchRunsTable = "member_search_runs"

    public func teams() throws -> [Team] {
        try reading { db in try Self.teams(where: "t.kind = 'team'", [], in: db) }
    }

    public func team(_ id: String) throws -> Team? {
        try reading { db in try Self.team(id, in: db) }
    }

    @discardableResult
    public func makeTeam(named name: String, manager: String, makingManager: Bool, at time: Date) throws -> Team {
        try writing(outsideSearch: true) { db in
            try Self.refuseName(name, takenBesides: nil, in: db)
            switch try Self.kind(of: manager, in: db) {
            case .person?:
                break
            case nil where makingManager && !SpaceIDs.isSpace(manager):
                _ = try db.query("INSERT INTO users (user_id, display_name, created_at) VALUES (?, ?, ?)",
                                 [.text(manager), .text(manager), .text(UserStoreDate.text(time))])
            default:
                throw TeamStoreError.noSuchPerson(manager)
            }
            let id = SpaceIDs.newTeam()
            _ = try db.query("INSERT INTO users (user_id, display_name, created_at, kind) VALUES (?, ?, ?, 'team')",
                             [.text(id), .text(name), .text(UserStoreDate.text(time))])
            _ = try db.query("INSERT INTO members (space_id, member_id, role, added_at) VALUES (?, ?, 'manager', ?)",
                             [.text(id), .text(manager), .text(UserStoreDate.text(time))])
            guard let team = try Self.team(id, in: db) else { throw TeamStoreError.notFound(id) }
            return team
        }
    }

    @discardableResult
    public func renameTeam(_ id: String, to name: String) throws -> Team {
        try writing(outsideSearch: true) { db in
            guard try Self.kind(of: id, in: db) == .team else { throw TeamStoreError.notFound(id) }
            try Self.refuseName(name, takenBesides: id, in: db)
            _ = try db.query("UPDATE users SET display_name = ? WHERE user_id = ?", [.text(name), .text(id)])
            guard let team = try Self.team(id, in: db) else { throw TeamStoreError.notFound(id) }
            return team
        }
    }

    @discardableResult
    public func deleteTeam(_ id: String, expected: [String: Int]) throws -> [String: Int] {
        try writing { db in
            guard try Self.kind(of: id, in: db) == .team else { throw TeamStoreError.notFound(id) }
            let held = try Self.researchHoldings(of: id, in: db)
            guard held == expected else { throw ResearchErasureError.changed(held) }
            // Every table that names a user follows its row (ON DELETE CASCADE), the members and their runs with it, and
            // app.db's rows of user_search follow by a trigger. The PostgreSQL store's copy has none, so what the kit's
            // search reads there is cleared here, as an erasure clears it.
            _ = try db.query("DELETE FROM users WHERE user_id = ?", [.text(id)])
            _ = try db.search.query("DELETE FROM user_search WHERE user_id = ?", [.text(id)])
            try Self.copyTagAssignments(for: id, in: db)
            return held
        }
    }

    @discardableResult
    public func setMember(_ person: String, role: TeamRole, in space: String, makingPerson: Bool, at time: Date,
                          asked: MemberChange) throws -> Team {
        try writing(outsideSearch: true) { db in
            guard try Self.kind(of: space, in: db) == .team else { throw TeamStoreError.notFound(space) }
            if let asker = asked.by { try Self.requireManager(asker, of: space, in: db) }
            switch try Self.kind(of: person, in: db) {
            case .person? where !SpaceIDs.isSpace(person):
                break
            case nil where makingPerson && !SpaceIDs.isSpace(person):
                _ = try db.query("INSERT INTO users (user_id, display_name, created_at) VALUES (?, ?, ?)",
                                 [.text(person), .text(person), .text(UserStoreDate.text(time))])
            default:
                throw TeamStoreError.noSuchMember(person)
            }
            let held = try Self.role(of: person, in: space, db)
            if let shown = asked.shown, shown.role != held { throw TeamStoreError.memberChanged(person: person, role: held) }
            if held == .manager, role != .manager { try Self.requireAnotherManager(than: person, in: space, signingInBy: asked.auth, db) }
            if held == nil {
                _ = try db.query("INSERT INTO members (space_id, member_id, role, added_at) VALUES (?, ?, ?, ?)",
                                 [.text(space), .text(person), .text(role.rawValue), .text(UserStoreDate.text(time))])
            } else {
                _ = try db.query("UPDATE members SET role = ? WHERE space_id = ? AND member_id = ?",
                                 [.text(role.rawValue), .text(space), .text(person)])
            }
            guard let team = try Self.team(space, in: db) else { throw TeamStoreError.notFound(space) }
            return team
        }
    }

    public func removeMember(_ person: String, from space: String, asked: MemberChange) throws {
        try writing(outsideSearch: true) { db in
            guard try Self.kind(of: space, in: db) == .team else { throw TeamStoreError.notFound(space) }
            if let asker = asked.by, asker != person { try Self.requireManager(asker, of: space, in: db) }
            guard let held = try Self.role(of: person, in: space, db) else { throw TeamStoreError.notAMember(person: person, space: space) }
            if let shown = asked.shown, shown.role != held { throw TeamStoreError.memberChanged(person: person, role: held) }
            if held == .manager { try Self.requireAnotherManager(than: person, in: space, signingInBy: asked.auth, db) }
            // Their row holds the role and the project they work in, and their runs follow it (ON DELETE CASCADE). A stopped
            // send and a copy that waits in their inbox name them and the team apart, so those are taken here.
            _ = try db.query("DELETE FROM members WHERE space_id = ? AND member_id = ?", [.text(space), .text(person)])
            _ = try db.query("DELETE FROM zotero_sends WHERE space_id = ? AND user_id = ?", [.text(space), .text(person)])
            _ = try db.query("DELETE FROM inbox WHERE space_id = ? AND user_id = ?", [.text(space), .text(person)])
        }
    }

    public func role(of person: String, in space: String) throws -> TeamRole? {
        try reading { db in try Self.role(of: person, in: space, db) }
    }

    public func memberships(of person: String) throws -> [Membership] {
        try reading { db in
            try db.query(
                """
                SELECT m.space_id, u.display_name, u.kind, m.role FROM members m JOIN users u ON u.user_id = m.space_id
                    WHERE m.member_id = ?
                """, [.text(person)]).compactMap { row -> Membership? in
                    guard let id = row[0].text, let kind = row[2].text.flatMap(UserKind.init(rawValue:)),
                          let role = row[3].text.flatMap(TeamRole.init(rawValue:)) else { return nil }
                    return Membership(spaceID: id, name: row[1].text ?? id, kind: kind, role: role)
                }
                .sorted { Self.byName(($0.name, $0.spaceID), ($1.name, $1.spaceID)) }
        }
    }

    public func spaces() throws -> [Space] {
        try reading { db in
            try db.query(
                """
                SELECT u.user_id, u.kind, u.disabled_at,
                       (SELECT count(*) FROM members m JOIN users p ON p.user_id = m.member_id
                            WHERE m.space_id = u.user_id AND m.role IN ('editor', 'manager') AND p.disabled_at IS NULL)
                    FROM users u ORDER BY u.user_id
                """, []).compactMap { row -> Space? in
                    guard let id = row[0].text, let kind = row[1].text.flatMap(UserKind.init(rawValue:)) else { return nil }
                    return Space(id: id, kind: kind, disabledAt: row[2].text.flatMap(UserStoreDate.date),
                                 activeEditors: Int(row[3].integer ?? 0))
                }
        }
    }

    public func activeProjectId(of member: String, in space: String) throws -> String? {
        try reading { db in
            try db.query(
                """
                SELECT p.id FROM members m JOIN projects p ON p.user_id = m.space_id AND upper(p.id) = upper(m.active_project_id)
                    WHERE m.space_id = ? AND m.member_id = ? ORDER BY p.id LIMIT 1
                """, [.text(space), .text(member)]).first?[0].text
        }
    }

    public func setActiveProject(_ id: String?, of member: String, in space: String) throws {
        try writing(outsideSearch: true) { db in
            try Self.requireMember(member, of: space, in: db)
            var held: SQLiteValue = .null
            if let id {
                guard let project = try Self.project(id, of: space, in: db) else { throw ProjectStoreError.projectNotFound(id) }
                held = .text(project)
            }
            _ = try db.query("UPDATE members SET active_project_id = ? WHERE space_id = ? AND member_id = ?",
                             [held, .text(space), .text(member)])
        }
    }

    public func memberSearchRun(of search: String, by member: String, in space: String) throws -> String? {
        try reading { db in
            try db.scalar(
                "SELECT freshness_data FROM member_search_runs WHERE space_id = ? AND member_id = ? AND upper(search_id) = upper(?)",
                [.text(space), .text(member), .text(search)])?.text
        }
    }

    @discardableResult
    public func keepMemberSearchRun(_ freshness: String, of search: String, counting parameters: String?, by member: String,
                                    in space: String) throws -> Bool {
        try writing(outsideSearch: true) { db in
            try Self.requireMember(member, of: space, in: db)
            guard let saved = try db.query(
                "SELECT id, parameters_data FROM saved_searches WHERE user_id = ? AND upper(id) = upper(?) ORDER BY id LIMIT 1",
                [.text(space), .text(search)]).first else { return false }
            _ = try db.query(
                """
                INSERT INTO member_search_runs (space_id, member_id, search_id, freshness_data) VALUES (?, ?, ?, ?)
                    ON CONFLICT (space_id, member_id, search_id) DO UPDATE SET freshness_data = excluded.freshness_data
                """, [.text(space), .text(member), saved[0], Self.runMark(freshness, counting: parameters, of: saved[1])])
            return true
        }
    }

    // MARK: Within a transaction

    /// What `id` is, or nil for a name the store doesn't hold.
    static func kind(of id: String, in db: UserStoreTransaction) throws -> UserKind? {
        try db.scalar("SELECT kind FROM users WHERE user_id = ?", [.text(id)])?.text.flatMap(UserKind.init(rawValue:))
    }

    private static func requireMember(_ member: String, of space: String, in db: UserStoreTransaction) throws {
        guard try isMember(member, of: space, in: db) else { throw TeamStoreError.notAMember(person: member, space: space) }
    }

    /// Whether `member` is in the team `space`, whatever their role.
    static func isMember(_ member: String, of space: String, in db: UserStoreTransaction) throws -> Bool {
        try db.scalar("SELECT 1 FROM members WHERE space_id = ? AND member_id = ?", [.text(space), .text(member)]) != nil
    }

    static func role(of person: String, in space: String, _ db: UserStoreTransaction) throws -> TeamRole? {
        try db.scalar("SELECT role FROM members WHERE space_id = ? AND member_id = ?", [.text(space), .text(person)])?
            .text.flatMap(TeamRole.init(rawValue:))
    }

    /// Refuses a change to `space`'s members that `asker` asks for, unless they manage it still.
    private static func requireManager(_ asker: String, of space: String, in db: UserStoreTransaction) throws {
        guard try role(of: asker, in: space, db) == .manager else { throw TeamStoreError.notAManager(asker) }
    }

    /// Refuses a change that takes the role of `person`, a manager of `space`, unless another manages it too who can sign
    /// in, by `auth`, and so run it.
    private static func requireAnotherManager(than person: String, in space: String, signingInBy auth: ServerConfiguration.Auth,
                                              _ db: UserStoreTransaction) throws {
        let others = try team(space, in: db)?.members.filter { $0.role == .manager && $0.id != person } ?? []
        guard others.contains(where: { $0.canSignIn(by: auth) }) else { throw TeamStoreError.lastManager(person) }
    }

    /// Refuses `name` when a team other than `takenBesides` has it, in any case, compared here rather than in SQL, whose
    /// `lower` folds ASCII alone on both stores.
    private static func refuseName(_ name: String, takenBesides id: String?, in db: UserStoreTransaction) throws {
        let taken = try db.query("SELECT user_id, display_name FROM users WHERE kind = 'team'", []).contains { row in
            row[0].text != id && (row[1].text ?? "").compare(name, options: [.caseInsensitive]) == .orderedSame
        }
        if taken { throw TeamStoreError.nameTaken(name) }
    }

    private static func team(_ id: String, in db: UserStoreTransaction) throws -> Team? {
        try teams(where: "t.kind = 'team' AND t.user_id = ?", [.text(id)], in: db).first
    }

    /// The teams `clause` names, the team as `t`, by name, each with its members, by name.
    private static func teams(where clause: String, _ bindings: [SQLiteValue], in db: UserStoreTransaction) throws -> [Team] {
        var teams = try db.query("SELECT t.user_id, t.display_name, t.created_at FROM users t WHERE \(clause)", bindings).map { row in
            Team(id: row[0].text ?? "", name: row[1].text ?? "", createdAt: row[2].text.flatMap(UserStoreDate.date), members: [])
        }
        guard !teams.isEmpty else { return [] }
        let members = try db.query(
            """
            SELECT m.space_id, m.member_id, p.display_name, m.role, m.added_at, p.password_hash IS NOT NULL, p.disabled_at
                FROM members m JOIN users t ON t.user_id = m.space_id JOIN users p ON p.user_id = m.member_id
                WHERE \(clause)
            """, bindings)
        var bySpace: [String: [TeamMember]] = [:]
        for row in members {
            guard let space = row[0].text, let id = row[1].text, let role = row[3].text.flatMap(TeamRole.init(rawValue:)) else { continue }
            bySpace[space, default: []].append(TeamMember(id: id, displayName: row[2].text ?? id, role: role,
                                                          addedAt: row[4].text.flatMap(UserStoreDate.date),
                                                          hasPassword: row[5].integer == 1, isDisabled: row[6].text != nil))
        }
        for index in teams.indices {
            teams[index].members = (bySpace[teams[index].id] ?? []).sorted { byName(($0.displayName, $0.id), ($1.displayName, $1.id)) }
        }
        return teams.sorted { byName(($0.name, $0.id), ($1.name, $1.id)) }
    }

    /// Two names as a list sorts them, as `projects(for:)` sorts projects: digits as numbers, then by id.
    static func byName(_ a: (name: String, id: String), _ b: (name: String, id: String)) -> Bool {
        switch a.name.localizedStandardCompare(b.name) {
        case .orderedAscending: true
        case .orderedDescending: false
        case .orderedSame: a.id < b.id
        }
    }
}
