// An admin's recovery action (PLAN's S20d): erase one user's research, every row the store keeps of
// theirs in the 24 model types' tables, with their rows of `user_search` and the tag assignments the
// kit's search reads, their stored keys, their verdicts on semantic matches (S26d), their sends to Zotero that
// stopped part-way (S35b), their records' versions (S38d) and the project they worked in, after a confirmation that
// names the counts. Their account stays as it was, with its name,
// role, password and sessions, and so
// do the jobs' rows that name them, which hold none of their research. Since S38b a team's research is erased by the
// same call, with what its members keep of it, the project each works in there and their runs of its saved searches,
// and the sends to Zotero they stopped of its records; a person's takes what they keep in each team for themselves too,
// and leaves their memberships. Since S39b it takes the copies that wait in an inbox: a person's those sent to them and
// those they sent of their own records, a team's those taken from it, whoever's inbox they wait in. Written once, on
// `RelationalUserStore`, in SQL both stores read; the erasure moves the search mark, so no search kept
// from before it is given again.

import Foundation

/// What an erasure removes, table by table.
public protocol ResearchErasureStore: Sendable {
    /// How many rows of the user's each table an erasure would remove: each of the 24 model types'
    /// tables a user keeps rows in (`UserStoreSchema.erased`), `secrets`, `semantic_feedback`, `zotero_sends`,
    /// `member_search_runs`, `inbox` and `record_versions` (`RelationalUserStore.erasedBeside`), a team's or a person's. A
    /// user the store does not hold is `AccountStoreError.notFound`.
    func researchHoldings(of user: String) throws -> [String: Int]
    /// Removes them, in one transaction, if what the user holds is still `expected`, the holdings the
    /// confirmation named; else `ResearchErasureError.changed`, with what they hold now, and nothing is
    /// removed. Gives what it removed.
    @discardableResult
    func eraseResearch(of user: String, expected: [String: Int]) throws -> [String: Int]
}

public enum ResearchErasureError: Error, Equatable, CustomStringConvertible {
    /// The user's holdings changed since they were counted: these are what they hold now.
    case changed([String: Int])

    public var description: String { "The user's research changed since it was counted." }
}

extension UserStoreSchema {
    /// The tables an erasure of one user's research empties of their rows: every user table of the 23
    /// (`Scope.user`); the two instance-wide corrections are every user's.
    public static var erased: [Table] { tables.filter { $0.scope == .user } }
}

extension RelationalUserStore: ResearchErasureStore {
    /// The stored keys' table, which an erasure empties of the user's rows too (S20c).
    public static let secretsTable = "secrets"

    /// The tables of the web's own an erasure empties beside the 24 (`UserStoreSchema.erased`), in the order a
    /// confirmation names them: the stored keys, the verdicts on semantic matches, the sends to Zotero that stopped
    /// part-way, the runs of teams' saved searches, what waits in an inbox (S39b), and the records' versions (S38d). A
    /// row of the third, the fourth and the fifth names its space and its person, so each is the research of both, and
    /// goes with the erasure of either. A version is its space's alone: what a person made in a team keeps their name
    /// when their own research is erased.
    public static let erasedBeside = [secretsTable, semanticFeedbackTable, zoteroSendsTable, memberSearchRunsTable, inboxTable,
                                       recordVersionsTable]

    /// The rows of `table` an erasure of `user`'s research takes, a team's or a person's: a clause, and its bindings,
    /// each the user, since the PostgreSQL store numbers each `?` in turn.
    private static func erased(_ table: String, of user: String) -> (clause: String, bindings: [SQLiteValue]) {
        switch table {
        case zoteroSendsTable, inboxTable: ("user_id = ? OR space_id = ?", [.text(user), .text(user)])
        case memberSearchRunsTable: ("space_id = ? OR member_id = ?", [.text(user), .text(user)])
        case recordVersionsTable: ("space_id = ?", [.text(user)])
        default: ("user_id = ?", [.text(user)])
        }
    }

    public func researchHoldings(of user: String) throws -> [String: Int] {
        try reading { db in try Self.researchHoldings(of: user, in: db) }
    }

    @discardableResult
    public func eraseResearch(of user: String, expected: [String: Int]) throws -> [String: Int] {
        try writing { db in
            let held = try Self.researchHoldings(of: user, in: db)
            guard held == expected else { throw ResearchErasureError.changed(held) }
            for table in UserStoreSchema.erased.map(\.name) + Self.erasedBeside {
                let rows = Self.erased(table, of: user)
                _ = try db.query("DELETE FROM \(table) WHERE \(rows.clause)", rows.bindings)
            }
            _ = try db.query("UPDATE users SET active_project_id = NULL WHERE user_id = ?", [.text(user)])
            // The project each member works in, in a team erased, and the one a person erased works in, in each team.
            _ = try db.query("UPDATE members SET active_project_id = NULL WHERE space_id = ? OR member_id = ?", [.text(user), .text(user)])
            // What the kit's search reads: app.db's own rows, or the PostgreSQL store's copy of them.
            _ = try db.search.query("DELETE FROM user_search WHERE user_id = ?", [.text(user)])
            try Self.copyTagAssignments(for: user, in: db)
            return held
        }
    }

    static func researchHoldings(of user: String, in db: UserStoreTransaction) throws -> [String: Int] {
        guard try db.scalar("SELECT 1 FROM users WHERE user_id = ?", [.text(user)]) != nil else {
            throw AccountStoreError.notFound(user)
        }
        var held: [String: Int] = [:]
        for table in UserStoreSchema.erased.map(\.name) + erasedBeside {
            let rows = erased(table, of: user)
            held[table] = Int(try db.scalar("SELECT count(*) FROM \(table) WHERE \(rows.clause)", rows.bindings)?.integer ?? 0)
        }
        return held
    }
}
