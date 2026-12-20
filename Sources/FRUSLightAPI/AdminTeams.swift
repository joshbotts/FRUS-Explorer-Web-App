// /api/v1/admin/teams (PLAN's S38b): the teams the store holds, each with its members and their roles, and an admin's
// changes to them: make a team and name its first manager, rename it, and delete it, after a confirmation that names
// what it holds, which the deletion is refused unless it still holds. An admin sees a team's name and its members, and
// reads its records only as a member (PLAN, Decided for phase 6), so no route here reads them but to count them. A
// server with no sign-in makes no team. Behind a proxy, a manager who has not signed in yet is made a user, as the
// proxy's first sign-in would make them (the owner's answer of 13 December); with accounts, the manager is an account
// the server holds. What a team's page does with its members is S39c's. An admin's, behind `AdminRoutes`' guard.
//   GET    /api/v1/admin/teams                    every team
//   POST   /api/v1/admin/teams                    {"name", "manager"}
//   PATCH  /api/v1/admin/teams/{id}               {"name"}
//   GET    /api/v1/admin/teams/{id}/research      what a deletion would remove, table by table
//   DELETE /api/v1/admin/teams/{id}               {"expected": {table: count}}

import FRUSLightCore
import Foundation
import Hummingbird

/// A member of a team, as Administration ▸ Teams lists them.
public struct AdminTeamMember: Codable, Equatable, Sendable {
    public var id: String
    public var displayName: String
    /// `viewer`, `editor` or `manager`.
    public var role: String
}

/// A team, as Administration ▸ Teams lists it.
public struct AdminTeam: Codable, Equatable, Sendable, ResponseEncodable {
    /// Its id, `team-` and a UUID, under which its research is kept.
    public var id: String
    public var name: String
    public var createdAt: String?
    /// Its members, by name.
    public var members: [AdminTeamMember]
}

/// `GET /api/v1/admin/teams`.
public struct AdminTeamList: Codable, Equatable, Sendable, ResponseEncodable {
    /// `FRUS_AUTH`: a server with no sign-in, `none`, makes no team.
    public var auth: String
    public var teams: [AdminTeam]
}

enum AdminTeamRoutes {
    struct NewTeam: Decodable {
        let name: String
        let manager: String
    }

    struct Change: Decodable {
        let name: String
    }

    struct Deletion: Decodable {
        let expected: [String: Int]
    }

    static func add(to admin: RouterGroup<APIRequestContext>, services: UserDataServices) {
        let store = services.store
        let now = services.now

        admin.get("teams") { request, _ -> EditedResponse<AdminTeamList> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let teams = try await Blocking.run { try store.teams() }
            let list = AdminTeamList(auth: services.auth.rawValue, teams: teams.map(team))
            return EditedResponse(headers: [.cacheControl: "no-store"], response: list)
        }

        admin.post("teams") { request, context -> EditedResponse<AdminTeam> in
            try FormQuery(request.uri.query).refuseUnknown([])
            guard services.auth != .none else {
                throw APIProblem(.conflict, code: "TEAMS_NEED_SIGN_IN",
                                 detail: "This server has no sign-in, so it has one user, owner, and no teams: a team needs people who sign in, through a proxy or with accounts.")
            }
            let body = try await JSONBody.decode(NewTeam.self, from: request, fields: ["name", "manager"])
            let name = try checked(AccountNames.checked(body.name), field: "name")
            let manager = try checked(AccountNames.person(body.manager), field: "manager")
            // Behind a proxy someone named before they first sign in is made a user; with accounts, an account is made
            // with its password, in Administration ▸ Users.
            let making = services.auth == .header
            let time = now()
            let made: Team
            do {
                made = try await Blocking.run { try store.makeTeam(named: name, manager: manager, makingManager: making, at: time) }
            } catch TeamStoreError.noSuchPerson(let name) {
                throw APIProblem(.badRequest, code: "INVALID_FIELD",
                                 detail: "manager: There is no account named \(name): make it in Administration ▸ Users first.")
            } catch let error as TeamStoreError {
                throw problem(error)
            }
            let by = try context.requireUser().id
            context.logger.info("\(by) made the team \(made.id), with \(manager) its manager")
            let location = context.basePath.prefixing("/api/v1/admin/teams/\(made.id)")
            return EditedResponse(status: .created, headers: [.location: location, .cacheControl: "no-store"], response: team(made))
        }

        admin.patch("teams/:teamId") { request, context -> EditedResponse<AdminTeam> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let id = try teamID(context)
            let body = try await JSONBody.decode(Change.self, from: request, fields: ["name"])
            let name = try checked(AccountNames.checked(body.name), field: "name")
            let renamed: Team
            do {
                renamed = try await Blocking.run { try store.renameTeam(id, to: name) }
            } catch let error as TeamStoreError {
                throw problem(error)
            }
            let by = try context.requireUser().id
            context.logger.info("\(by) renamed the team \(id)")
            return EditedResponse(headers: [.cacheControl: "no-store"], response: team(renamed))
        }

        admin.get("teams/:teamId/research") { request, context -> EditedResponse<ResearchHoldings> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let id = try teamID(context)
            let held = try await Blocking.run { () throws -> [String: Int]? in
                guard try store.team(id) != nil else { return nil }
                return try store.researchHoldings(of: id)
            }
            guard let held else { throw notFound(id) }
            return EditedResponse(headers: [.cacheControl: "no-store"], response: AdminUserRoutes.holdings(held, of: id))
        }

        admin.delete("teams/:teamId") { request, context -> EditedResponse<ResearchHoldings> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let id = try teamID(context)
            let body = try await JSONBody.decode(Deletion.self, from: request, fields: ["expected"])
            guard try await Blocking.run({ try store.team(id) }) != nil else { throw notFound(id) }
            // A send to Zotero from the team's space under way would keep its progress there (PLAN's S38c): the deletion is
            // refused while one waits or runs, as a person's erasure is while one of theirs does.
            guard await !ZoteroRoutes.sending(from: id, in: services.jobs) else {
                throw APIProblem(.conflict, code: "ZOTERO_SEND_IN_PROGRESS",
                                 detail: "A send to Zotero from the team's space is queued or running: delete the team once it has ended, or cancel its job first.")
            }
            // An import into the team under way would write after the deletion: the deletion waits for none, and is
            // refused while one is queued or running, as an erasure is; and no import begins while it deletes.
            guard await services.imports.beginErasure(of: id) else {
                throw APIProblem(.conflict, code: "IMPORT_IN_PROGRESS",
                                 detail: "An import into the team is queued or running: delete the team once it has ended, or cancel its job first.")
            }
            let outcome: Result<[String: Int], any Error>
            do {
                outcome = .success(try await Blocking.run { try store.deleteTeam(id, expected: body.expected) })
            } catch {
                outcome = .failure(error)
            }
            await services.imports.endErasure(of: id)
            let held: [String: Int]
            do {
                held = try outcome.get()
            } catch let error as TeamStoreError {
                throw problem(error)
            } catch ResearchErasureError.changed {
                throw APIProblem(.conflict, code: "RESEARCH_CHANGED",
                                 detail: "What the team holds changed since it was counted, so it was not deleted: count it again, then confirm what it holds now.")
            }
            let removed = AdminUserRoutes.holdings(held, of: id)
            let by = try context.requireUser().id
            // A send asked for from the team while it was deleted, after the refusal's look, stops: its space is gone.
            await ZoteroRoutes.stopSends(from: id, by: by, in: services.jobs)
            context.logger.info("\(by) deleted the team \(id): \(removed.total) rows")
            return EditedResponse(headers: [.cacheControl: "no-store"], response: removed)
        }
    }

    // MARK: Parts

    static func team(_ team: Team) -> AdminTeam {
        AdminTeam(id: team.id, name: team.name, createdAt: team.createdAt.map(UserStoreDate.text),
                  members: team.members.map { AdminTeamMember(id: $0.id, displayName: $0.displayName, role: $0.role.rawValue) })
    }

    /// The team a route names, by its id, which has no character a path's segment encodes.
    private static func teamID(_ context: APIRequestContext) throws -> String {
        let id = try context.parameters.require("teamId")
        guard SpaceIDs.isSpace(id) else { throw notFound(id) }
        return id
    }

    private static func checked(_ name: Result<String, AccountNameProblem>, field: String) throws -> String {
        switch name {
        case .success(let checked): return checked
        case .failure(let problem): throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "\(field): \(problem)")
        }
    }

    private static func notFound(_ id: String) -> APIProblem {
        APIProblem(.notFound, code: "TEAM_NOT_FOUND", detail: "There is no team \(id).")
    }

    private static func problem(_ error: TeamStoreError) -> APIProblem {
        switch error {
        case .notFound(let id): notFound(id)
        case .nameTaken: APIProblem(.conflict, code: "TEAM_EXISTS", detail: error.description)
        case .noSuchPerson, .notAMember, .noSuchMember: APIProblem(.badRequest, code: "INVALID_FIELD", detail: error.description)
        case .lastManager: APIProblem(.conflict, code: "LAST_MANAGER", detail: error.description)
        }
    }
}
