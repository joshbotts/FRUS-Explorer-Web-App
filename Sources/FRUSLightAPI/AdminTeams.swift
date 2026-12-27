// /api/v1/admin/teams (PLAN's S38b): the teams the store holds, each with its members and their roles, and an admin's
// changes to them: make a team and name its first manager, name another (PLAN's S39c), as when its managers have gone,
// rename it, and delete it, after a confirmation that names what it holds, which the deletion is refused unless it still
// holds. An admin sees a team's name and its members, and
// reads its records only as a member (PLAN, Decided for phase 6), so no route here reads them but to count them. A
// server with no sign-in makes no team. Behind a proxy, a manager who has not signed in yet is made a user, as the
// proxy's first sign-in would make them (the owner's answer of 13 December); with accounts, the manager is an account
// the server holds. What else is done with a team's members is its managers', on the team's page (Spaces.swift). An
// admin's, behind `AdminRoutes`' guard.
//   GET    /api/v1/admin/teams                    every team
//   POST   /api/v1/admin/teams                    {"name", "manager"}
//   PATCH  /api/v1/admin/teams/{id}               {"name"}
//   POST   /api/v1/admin/teams/{id}/managers      {"manager"}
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
    /// True for someone who can't sign in to this server, whose account is disabled or has no password, and absent for
    /// anyone else (PLAN's S39c).
    public var cannotSignIn: Bool?
}

extension AdminTeamMember {
    /// `member`, on a server that signs people in by `auth`.
    init(_ member: TeamMember, auth: ServerConfiguration.Auth) {
        self.init(id: member.id, displayName: member.displayName, role: member.role.rawValue,
                  cannotSignIn: member.canSignIn(by: auth) ? nil : true)
    }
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

    struct NewManager: Decodable {
        let manager: String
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
            let list = AdminTeamList(auth: services.auth.rawValue, teams: teams.map { team($0, services) })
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
                throw noAccount(name)
            } catch let error as TeamStoreError {
                throw problem(error)
            }
            let by = try context.requireUser().id
            context.logger.info("\(by) made the team \(made.id), with \(manager) its manager")
            let location = context.basePath.prefixing("/api/v1/admin/teams/\(made.id)")
            return EditedResponse(status: .created, headers: [.location: location, .cacheControl: "no-store"], response: team(made, services))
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
            return EditedResponse(headers: [.cacheControl: "no-store"], response: team(renamed, services))
        }

        // Another manager beside those the team has: a member given the role, or someone who joins with it.
        admin.post("teams/:teamId/managers") { request, context -> EditedResponse<AdminTeam> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let id = try teamID(context)
            let body = try await JSONBody.decode(NewManager.self, from: request, fields: ["manager"])
            let manager = try checked(AccountNames.person(body.manager), field: "manager")
            let making = services.auth == .header
            let time = now()
            let managed: Team
            do {
                managed = try await Blocking.run {
                    try store.setMember(manager, role: .manager, in: id, makingPerson: making, at: time, asked: MemberChange(auth: services.auth))
                }
            } catch TeamStoreError.noSuchMember(let name) {
                throw noAccount(name)
            } catch let error as TeamStoreError {
                throw problem(error)
            }
            let by = try context.requireUser().id
            context.logger.info("\(by) made \(manager) a manager of the team \(id)")
            return EditedResponse(headers: [.cacheControl: "no-store"], response: team(managed, services))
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
            let by = try context.requireUser().id
            let removed: ResearchHoldings
            do {
                removed = try await TeamClearing.deletion.run(id, by: by, services: services) {
                    try store.deleteTeam(id, expected: body.expected)
                }
            } catch let error as TeamStoreError {
                throw problem(error)
            }
            context.logger.info("\(by) deleted the team \(id): \(removed.total) rows")
            return EditedResponse(headers: [.cacheControl: "no-store"], response: removed)
        }
    }

    // MARK: Parts

    static func team(_ team: Team, _ services: UserDataServices) -> AdminTeam {
        AdminTeam(id: team.id, name: team.name, createdAt: team.createdAt.map(UserStoreDate.text),
                  members: team.members.map { AdminTeamMember($0, auth: services.auth) })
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

    /// The refusal of a manager who holds no account, on a server whose accounts are its own.
    private static func noAccount(_ name: String) -> APIProblem {
        APIProblem(.badRequest, code: "INVALID_FIELD",
                   detail: "manager: There is no account named \(name): make it in Administration ▸ Users first.")
    }

    private static func problem(_ error: TeamStoreError) -> APIProblem {
        switch error {
        case .notFound(let id): notFound(id)
        case .nameTaken: APIProblem(.conflict, code: "TEAM_EXISTS", detail: error.description)
        case .noSuchPerson, .notAMember, .noSuchMember: APIProblem(.badRequest, code: "INVALID_FIELD", detail: error.description)
        case .lastManager: APIProblem(.conflict, code: "LAST_MANAGER", detail: error.description)
        // An admin's change names no one who asks, and says nothing of what a page showed.
        case .notAManager, .memberChanged: APIProblem(.conflict, code: "MEMBER_CHANGED", detail: error.description)
        }
    }
}
