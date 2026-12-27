// One check for every space (PLAN's S38c). A space is where research is kept: each person's own, and a team's, whose
// members read or change it by their role (SPEC, Teams). The guard before /api/v1/me and /api/v1/spaces/{spaceId} finds
// the person, the space and the role, and hands a route the two ids as values of two types, so that a helper of the API
// given the person's id where the space's is meant, or the space's where the person's is, does not compile; the store's
// methods take either as a string, as S38b wrote them, and check 14 holds each route's calls of them. The person's
// own space is /api/v1/me, as before; a team's is /api/v1/spaces/{spaceId}, whose routes are /me's that keep research. A
// public route that reads its reader's own words takes the space from the header `X-FRUS-Space` (`SearchUsers`), and
// without it reads the person's own. The role a route needs is the census's (`SpaceCensus`), which the guard reads for
// the route the router matched, so that a route the census doesn't name answers nothing. Someone outside a team is
// answered as for a team that doesn't exist. The role is read from the store at each request, one statement, and for one
// with a body once more when all of it is there, before a change is made or a public route's answer goes, so a member
// removed or a team deleted is refused at their next request, however long its sender takes over it, and a request a
// deletion overtakes is answered as for a team that doesn't exist.
//   GET    /api/v1/me/spaces                             the teams the person is a member of, with their role in each, and
//                                                        how much waits in their inbox (PLAN's S39b)
//   GET    /api/v1/spaces/{spaceId}                      the team: its name, the asker's role and its members
//   POST   /api/v1/spaces/{spaceId}/members              {"member", "role", "held"?}: a manager adds a member, or gives one a role
//   DELETE /api/v1/spaces/{spaceId}/members/{memberId}   ?held=: a manager takes a member out of the team (PLAN's S39c)
//   POST   /api/v1/spaces/{spaceId}/leave                a member leaves it
//   GET    /api/v1/spaces/{spaceId}/holdings             what an erasure of its records would remove, table by table
//   POST   /api/v1/spaces/{spaceId}/holdings/erase       {"expected": {table: count}}: a manager erases its records

import FRUSLightCore
import Foundation
import Hummingbird

/// A person's id, as the guard hands it to a route: whose own history, preferences, keys, feedback on a match and sends
/// to Zotero are kept, whichever space they read in, and in a team's space the project they work in and their runs of its
/// saved searches.
struct PersonID: Hashable, Sendable, CustomStringConvertible {
    let id: String
    var description: String { id }
}

extension RequestUser {
    /// The person's id, as a route of their own hands it to a helper that keeps what is theirs.
    var person: PersonID { PersonID(id: id) }
}

/// A space's id, as the guard hands it to a route: whose research a route reads or writes, the person's own, whose id is
/// theirs, or a team's.
struct SpaceID: Hashable, Sendable, CustomStringConvertible {
    let id: String
    var description: String { id }
}

/// Who a request acts for, and where (PLAN's S38c): the person signed in, the space whose records it reads or writes, and
/// the person's role there.
struct SpaceAccess: Sendable {
    let person: RequestUser
    let space: SpaceID
    /// The person's role in the space. In their own space they hold every role, which `.manager` stands for.
    let role: TeamRole
    /// Whether the space is the person's own.
    let isOwn: Bool

    /// The person's own space.
    init(own person: RequestUser) {
        self.person = person
        space = SpaceID(id: person.id)
        role = .manager
        isOwn = true
    }

    /// A team's space, `space`, where the person holds `role`.
    init(person: RequestUser, team space: String, role: TeamRole) {
        self.person = person
        self.space = SpaceID(id: space)
        self.role = role
        isOwn = false
    }

    var personID: PersonID { person.person }

    /// The path the space's records are addressed under: /api/v1/me for the person's own, or the team's.
    var root: String { isOwn ? "/api/v1/me" : "/api/v1/spaces/\(space.id)" }

    /// The address of a record of the space, `path` under its root, such as `tags/<id>`, under the server's base path: a
    /// new record's `Location`.
    func location(_ path: String, _ context: APIRequestContext) -> String {
        context.basePath.prefixing(root + "/" + path)
    }

    /// Whether the person holds `needed` here.
    func holds(_ needed: TeamRole) -> Bool { role.held.contains(needed) }

    /// The project the person works in here: in their own space theirs, and in a team's the one they chose there, which is
    /// theirs alone (`members.active_project_id`). Read inside the store's blocking work.
    func activeProjectId(in store: any UserDataStore) throws -> String? {
        isOwn ? try store.activeProjectId(of: person.id) : try store.activeProjectId(of: person.id, in: space.id)
    }

    /// Sets the project the person works in here, or none.
    func setActiveProject(_ id: String?, in store: any UserDataStore) throws {
        if isOwn { try store.setActiveProject(id, for: person.id) } else { try store.setActiveProject(id, of: person.id, in: space.id) }
    }
}

/// Where the guard of a group of routes finds the space a request acts in.
enum SpaceSource: Sendable, Equatable {
    /// None: Administration's routes and the NARA Catalog's, which keep no space's records.
    case none
    /// The person's own, under /api/v1/me.
    case own
    /// The path's `{spaceId}`, under /api/v1/spaces/{spaceId}: a team's.
    case path
}

enum SpaceGuard {
    /// The prefix of a team's routes, as the router writes it.
    static let teamPrefix = "/api/v1/spaces/:spaceId"
    /// The header a public route that reads its reader's own words takes the space from (`SearchUsers`).
    static let header = HTTPFields.Element.Name("X-FRUS-Space")!

    /// The answer to someone who is no member of `id`, the same whether or not a team of that id exists.
    static func notFound(_ id: String) -> APIProblem {
        APIProblem(.notFound, code: "SPACE_NOT_FOUND", detail: "You are a member of no space with the id \(id).")
    }

    /// The answer to a member whose role is not `needed`, with the two roles, which tell it from a refusal of someone who
    /// lacks one of the server's (`RequestUser.require`): a page then reads the person's role again (PLAN's S39c).
    static func roleRequired(_ needed: TeamRole, _ access: SpaceAccess) -> APIProblem {
        func one(_ role: TeamRole) -> String { (role == .editor ? "an " : "a ") + role.rawValue }
        var problem = APIProblem(.forbidden, code: "ROLE_REQUIRED",
                                 detail: "You are \(one(access.role)) in this team, and this needs \(one(needed)): a viewer reads, an editor also adds, changes and deletes, and a manager also runs the team.")
        problem.teamRole = APIProblem.NeededRole(held: access.role.rawValue, needed: needed.rawValue)
        return problem
    }

    /// The space `person` acts in under `source`, the path's `{spaceId}` read from `context`: their own, or a team's they
    /// are a member of. A name of no space's form, a team that doesn't exist and one they are no member of are each
    /// `SPACE_NOT_FOUND`, in the same words.
    static func access(_ person: RequestUser, source: SpaceSource, context: APIRequestContext,
                       store: any UserDataStore) async throws -> SpaceAccess? {
        switch source {
        case .none:
            return nil
        case .own:
            return SpaceAccess(own: person)
        case .path:
            return try await team(context.parameters.get("spaceId") ?? "", for: person, store: store)
        }
    }

    /// The team `id`, as `person`, a member of it: one statement on `members`' key, read at each request, so that nothing
    /// a removal or a deletion should end is kept.
    static func team(_ id: String, for person: RequestUser, store: any UserDataStore) async throws -> SpaceAccess {
        guard SpaceIDs.isSpace(id) else { throw notFound(id) }
        let role = try await Blocking.run { try store.role(of: person.id, in: id) }
        guard let role else { throw notFound(id) }
        return SpaceAccess(person: person, team: id, role: role)
    }

    /// Whether `access`'s person is still a member of its team: a request the team's deletion, or the person's removal,
    /// overtook is answered as for a team that doesn't exist, where its write into the team failed. A reading of the role
    /// that fails, as when the store itself failed the request, finds no removal, and the request's own failure stands.
    static func stillMember(_ access: SpaceAccess, store: any UserDataStore) async -> Bool {
        guard !access.isOwn else { return true }
        let (person, space) = (access.person.id, access.space.id)
        do {
            return try await Blocking.run { try store.role(of: person, in: space) } != nil
        } catch {
            return true
        }
    }
}

/// Before the public routes that read their reader's own words, Search, the Word Cloud, Chronology and the rest
/// (`SearchUsers`), as the census names them (`SpaceCensus.Reads.readersWords`): a request that names a team in
/// `X-FRUS-Space` is answered only for a member of it, as a route under /api/v1/spaces/{spaceId} is, and reads that team's
/// records; one that names none reads the person's own, as before (PLAN's S38c). So a team's records are read through a
/// public route in one place, and someone outside a team is answered as if it didn't exist. Every member may name it,
/// since these routes only read. Another route reads no space, and takes no header: a space's and Administration's have
/// guards of their own, and the rest read the corpus or nothing of anyone's. A route the census doesn't name answers nothing
/// to a request that names a team, as under the guard of a space's routes.
struct SpaceHeaderGuard: RouterMiddleware {
    typealias Context = APIRequestContext
    /// Nil for a server built with no user store, as some tests build it, which holds no space.
    let services: UserDataServices?

    /// The roots whose routes' guards are their own.
    static let ownGuards = ["/api/v1/me", "/api/v1/spaces", "/api/v1/admin", "/api/v1/auth", "/api/v1/nara"]

    func handle(_ request: Request, context: Context, next: (Request, Context) async throws -> Response) async throws -> Response {
        // A path no route answers, or one under a guard of its own, reads no header.
        guard let named = request.headers[SpaceGuard.header], let path = context.endpointPath,
              !Self.ownGuards.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) else {
            return try await next(request, context)
        }
        guard let route = SpaceCensus.serverRoute(request.method, path) else {
            throw APIProblem(.internalServerError, code: "ROUTE_NOT_IN_CENSUS",
                             detail: "\(request.method.rawValue) \(path) is not in the server's census of routes, so it answers nothing.")
        }
        guard route.reads == .readersWords else { return try await next(request, context) }
        guard let services else { throw SpaceGuard.notFound(named) }
        try UserDataGuard.checkHost(request, services.address)
        guard services.enabled else {
            throw APIProblem(.forbidden, code: "USER_DATA_OFF",
                             detail: "This server keeps no tags, notes or other user data: FRUS_USER_DATA is off.")
        }
        var context = context
        let person = try await services.resolver.user(for: request, context: context)
        context.user = person
        context.access = try await SpaceGuard.team(named, for: person, store: services.store)
        let answer = try await next(request, context)
        // A route here reads its body itself, which its sender may take any time over: so whoever was taken out of the team
        // meanwhile is given nothing it read (PLAN's S39c).
        if UserDataGuard.hasBody(request) { _ = try await SpaceGuard.team(named, for: person, store: services.store) }
        return answer
    }
}

/// Around every route (PLAN's S39a): no browser keeps an answer that holds anyone's records, their own or a team's, or a
/// refusal of one (`SpaceCensus.answersRecords`). A browser going back to a page it left hands the page what it kept for
/// the same address, however old, and asks the server nothing. A public route that reads its reader's own words answers
/// at one address for every space, which only a header tells apart, so a page of one's own space would be shown a team's
/// records; and /api/v1/me is one address for everyone, so whoever signed in next at the browser would be shown the last
/// person's. Chromium and Firefox do both without this.
struct RecordAnswers: RouterMiddleware {
    typealias Context = APIRequestContext

    func handle(_ request: Request, context: Context, next: (Request, Context) async throws -> Response) async throws -> Response {
        guard let path = context.endpointPath, SpaceCensus.answersRecords(request.method, path) else {
            return try await next(request, context)
        }
        var response: Response
        do {
            response = try await next(request, context)
        } catch let refusal as any HTTPResponseError {
            response = try refusal.response(from: request, context: context)
        }
        response.headers[.cacheControl] = "no-store"
        return response
    }
}

/// `GET /api/v1/me/spaces`: the teams the person is a member of, each with their role there, for the switcher (S39a), and how
/// much waits in their inbox, for the header's button (S39b), which so asks for nothing of its own.
public struct SpaceList: Codable, Equatable, Sendable, ResponseEncodable {
    public struct Space: Codable, Equatable, Sendable {
        /// `team-` and a UUID: the space's routes are under /api/v1/spaces/{id}.
        public var id: String
        public var name: String
        /// `team`, or once there is one, `shelf`.
        public var kind: String
        /// `viewer`, `editor` or `manager`.
        public var role: String
    }

    public var spaces: [Space]
    public var inbox: Int
}

/// `GET /api/v1/spaces/{spaceId}`: a team as its members see it.
public struct SpaceDetail: Codable, Equatable, Sendable, ResponseEncodable {
    public var id: String
    public var name: String
    public var kind: String
    /// The asker's role in it.
    public var role: String
    /// Its members, by name, as Administration ▸ Teams lists them.
    public var members: [AdminTeamMember]
}

enum SpaceRoutes {
    struct Member: Decodable {
        let member: String
        let role: String
        /// The role the page shows the person with, or `none` for someone it shows outside the team.
        let held: String?
    }

    struct Erasure: Decodable {
        let expected: [String: Int]
    }

    /// `GET /api/v1/me/spaces`, the person's.
    static func addList(to me: RouterGroup<APIRequestContext>, services: UserDataServices) {
        let store = services.store
        me.get("spaces") { request, context -> EditedResponse<SpaceList> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let user = try context.requireUser()
            let (memberships, waiting) = try await Blocking.run { (try store.memberships(of: user.id), try store.inboxCount(of: user.id)) }
            let list = SpaceList(spaces: memberships.map { .init(id: $0.spaceID, name: $0.name, kind: $0.kind.rawValue, role: $0.role.rawValue) },
                                 inbox: waiting)
            return EditedResponse(headers: [.cacheControl: "no-store"], response: list)
        }
    }

    /// The team's own routes, under /api/v1/spaces/{spaceId} alone.
    static func addTeam(to team: RouterGroup<APIRequestContext>, services: UserDataServices) {
        let store = services.store
        team.get { request, context -> EditedResponse<SpaceDetail> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            return EditedResponse(headers: [.cacheControl: "no-store"], response: try await detail(access, services))
        }
        // A manager adds a member, or gives one another role. With accounts the member is an account the server holds;
        // behind a proxy, any name the proxy may send, whom the server makes a user then if it holds none, as their first
        // request would (the owner's answer of 13 December). A team always has a manager. `held` says what the page showed
        // of the person, so that a role set for someone another manager has since taken out doesn't put them back, and an
        // addition doesn't change the role of someone already there (PLAN's S39c).
        team.post("members") { request, context -> EditedResponse<SpaceDetail> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Member.self, from: request, fields: ["member", "role", "held"])
            guard let role = TeamRole(rawValue: body.role) else {
                throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "role: viewer, editor or manager.")
            }
            let shown = try body.held.map { held in
                try Self.shown(held) { APIProblem(.badRequest, code: "INVALID_FIELD", detail: "held: \($0)") }
            }
            let asked = MemberChange(auth: services.auth, by: access.person.id, shown: shown)
            let name: String
            switch AccountNames.checked(body.member) {
            case .success(let checked) where !SpaceIDs.isSpace(checked): name = checked
            case .success: throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "member: a team's id is no person's.")
            case .failure(let problem): throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "member: \(problem)")
            }
            let (space, making, time) = (access.space.id, services.auth == .header, services.now())
            do {
                _ = try await Blocking.run {
                    try store.setMember(name, role: role, in: space, makingPerson: making, at: time, asked: asked)
                }
            } catch let error as TeamStoreError {
                throw await problem(error, access, services)
            }
            context.logger.info("\(access.person.id) made \(name) \(role == .editor ? "an" : "a") \(role.rawValue) of the team \(space)")
            return EditedResponse(headers: [.cacheControl: "no-store"], response: try await detail(access, services))
        }
        // A manager takes a member out of the team, or a member leaves it (PLAN's S39c), with what they keep in it for
        // themselves; what they added stays the team's. They are refused from their next request, and a send of theirs from
        // the team's space, which takes its records to their own Zotero library, stops. The last manager stays. `held` is what
        // the page showed of them, as in the change above, so that one whom another manager has since given a role isn't taken
        // out unseen.
        team.delete("members/:memberId") { request, context -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(["held"])
            let shown = try query.single("held").map { held in try Self.shown(held) { .invalidParameter("held", $0) } }
            let access = try context.requireAccess()
            let given = try context.parameters.require("memberId")
            let member = given.removingPercentEncoding ?? given
            // No member has a name that is no person's, and PostgreSQL takes no text with a zero byte.
            guard case .success = AccountNames.checked(member) else { throw notAMember(member) }
            return try await remove(member, shown: shown, access, services, context)
        }
        team.post("leave") { request, context -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            return try await remove(access.person.id, shown: nil, access, services, context)
        }
        // A manager erases the team's records, once they have confirmed what it holds, which the erasure is refused unless
        // it still holds, as an admin deletes the team (PLAN's S39c). Its members stay, each with their role.
        team.get("holdings") { request, context -> EditedResponse<ResearchHoldings> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let space = try context.requireAccess().space.id
            let held = try await Blocking.run { try store.researchHoldings(of: space) }
            return EditedResponse(headers: [.cacheControl: "no-store"], response: AdminUserRoutes.holdings(held, of: space))
        }
        team.post("holdings/erase") { request, context -> EditedResponse<ResearchHoldings> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let (space, by) = (access.space.id, access.person.id)
            let body = try await JSONBody.decode(Erasure.self, from: request, fields: ["expected"])
            let removed = try await TeamClearing.erasure.run(space, by: by, services: services) {
                try store.eraseResearch(of: space, expected: body.expected)
            }
            context.logger.info("\(by) erased the records of the team \(space): \(removed.total) rows")
            return EditedResponse(headers: [.cacheControl: "no-store"], response: removed)
        }
    }

    /// Takes `member` out of `access`'s team, as its person asked, a manager, whose page `shown` them so, or the member
    /// themselves.
    private static func remove(_ member: String, shown: MemberChange.Shown?, _ access: SpaceAccess, _ services: UserDataServices,
                               _ context: APIRequestContext) async throws -> Response {
        let (store, space, by) = (services.store, access.space.id, access.person.id)
        let asked = MemberChange(auth: services.auth, by: by, shown: shown)
        do {
            try await Blocking.run { try store.removeMember(member, from: space, asked: asked) }
        } catch let error as TeamStoreError {
            throw await problem(error, access, services)
        }
        await ZoteroRoutes.stopSends(of: PersonID(id: member), from: space, by: by, in: services.jobs)
        context.logger.info("\(by) \(member == by ? "left" : "took \(member) out of") the team \(space)")
        return Response(status: .noContent, headers: [.cacheControl: "no-store"])
    }

    /// What a page says it showed of the person a change names, a role or `none`; anything else is refused with `problem`.
    private static func shown(_ held: String, else problem: (String) -> APIProblem) throws -> MemberChange.Shown {
        if held == "none" { return .outside }
        guard let role = TeamRole(rawValue: held) else {
            throw problem("viewer, editor, manager, or none for someone outside the team.")
        }
        return .member(role)
    }

    /// The store's refusal of a change to `access`'s team, naming its members by the names they show, and anyone else as
    /// the request did.
    private static func problem(_ error: TeamStoreError, _ access: SpaceAccess, _ services: UserDataServices) async -> APIProblem {
        let (store, space) = (services.store, access.space.id)
        func named(_ who: String) async -> String {
            ((try? await Blocking.run { try store.user(who)?.displayName }) ?? nil) ?? who
        }
        switch error {
        case .lastManager(let who) where who == access.person.id:
            return APIProblem(.conflict, code: "LAST_MANAGER",
                              detail: "You are the team's last manager\(await othersCannotSignIn(space, services)), and a team always has one: make someone else a manager first.")
        case .lastManager(let who):
            return APIProblem(.conflict, code: "LAST_MANAGER",
                              detail: "\(await named(who)) is the team's last manager\(await othersCannotSignIn(space, services)), and a team always has one.")
        case .notAMember(let who, _):
            return notAMember(who)
        case .memberChanged(let who, let role?):
            return APIProblem(.conflict, code: "MEMBER_CHANGED",
                              detail: "\(await named(who)) is \(role == .editor ? "an" : "a") \(role.rawValue) of this team now, so nothing was changed.")
        case .memberChanged(let who, nil):
            return APIProblem(.conflict, code: "MEMBER_CHANGED",
                              detail: "\(await named(who)) is no longer a member of this team, so nothing was changed.")
        case .notAManager(let who):
            // Given another role, or taken out, since the guard read theirs: as it answers their next request.
            guard let role = (try? await Blocking.run { try store.role(of: who, in: space) }) ?? nil else { return SpaceGuard.notFound(space) }
            return SpaceGuard.roleRequired(.manager, SpaceAccess(person: access.person, team: space, role: role))
        case .noSuchMember(let who), .noSuchPerson(let who):
            return APIProblem(.badRequest, code: "INVALID_FIELD", detail: "member: There is no account named \(who).")
        case .notFound, .nameTaken:
            return SpaceGuard.notFound(space)
        }
    }

    private static func notAMember(_ who: String) -> APIProblem {
        APIProblem(.notFound, code: "MEMBER_NOT_FOUND", detail: "\(who) is not a member of this team.")
    }

    /// Words for the last manager of a team another manages who can't sign in, since the page shows both.
    private static func othersCannotSignIn(_ space: String, _ services: UserDataServices) async -> String {
        let store = services.store
        let team = (try? await Blocking.run { try store.team(space) }) ?? nil
        return team?.members.contains { $0.role == .manager && !$0.canSignIn(by: services.auth) } == true ? " who can sign in" : ""
    }

    static func detail(_ access: SpaceAccess, _ services: UserDataServices) async throws -> SpaceDetail {
        let (store, space) = (services.store, access.space.id)
        guard let team = try await Blocking.run({ try store.team(space) }) else { throw SpaceGuard.notFound(space) }
        let role = team.members.first { $0.id == access.person.id }?.role ?? access.role
        return SpaceDetail(id: team.id, name: team.name, kind: UserKind.team.rawValue, role: role.rawValue,
                           members: team.members.map { AdminTeamMember($0, auth: services.auth) })
    }
}

/// What takes a team's records away once what it holds has been confirmed, an admin's deletion of the team or a manager's
/// erasure of its records (PLAN's S39c), each in its own words: refused while a send to Zotero from its space or an
/// import into it waits or runs, each of which would write there after, and if what it holds has changed since it was
/// counted. No import begins meanwhile, and a send queued meanwhile stops. One whose documents are still being gathered as
/// an erasure ends goes on with what it had read, as one asked for a moment before would have.
struct TeamClearing: Sendable {
    let sending: String
    let importing: String
    let changed: String

    static let deletion = TeamClearing(
        sending: "A send to Zotero from the team's space is queued or running: delete the team once it has ended, or cancel its job first.",
        importing: "An import into the team, or an erasure of its records, is under way: delete the team once it has ended, or cancel an import's job first.",
        changed: "What the team holds changed since it was counted, so it was not deleted: count it again, then confirm what it holds now.")
    static let erasure = TeamClearing(
        sending: "A send to Zotero from the team's space is queued or running: erase the team's records once it has ended.",
        importing: "An import into the team, or another erasure of its records, is under way: erase the team's records once it has ended.",
        changed: "What the team holds changed since it was counted, so nothing was erased: count it again, then confirm what it holds now.")

    /// Runs `work`, the store's deletion or erasure of `team`, as `by` asked, and gives what it removed.
    func run(_ team: String, by: String, services: UserDataServices,
             _ work: @escaping @Sendable () throws -> [String: Int]) async throws -> ResearchHoldings {
        guard await !ZoteroRoutes.sending(from: team, in: services.jobs) else {
            throw APIProblem(.conflict, code: "ZOTERO_SEND_IN_PROGRESS", detail: sending)
        }
        guard await services.imports.beginErasure(of: team) else {
            throw APIProblem(.conflict, code: "IMPORT_IN_PROGRESS", detail: importing)
        }
        let outcome: Result<[String: Int], any Error>
        do {
            outcome = .success(try await Blocking.run { try work() })
        } catch {
            outcome = .failure(error)
        }
        await services.imports.endErasure(of: team)
        let held: [String: Int]
        do {
            held = try outcome.get()
        } catch ResearchErasureError.changed {
            throw APIProblem(.conflict, code: "RESEARCH_CHANGED", detail: changed)
        }
        await ZoteroRoutes.stopSends(from: team, by: by, in: services.jobs)
        return AdminUserRoutes.holdings(held, of: team)
    }
}

/// The groups a space's routes are registered in, under one root, each with the guard that finds the space, one for each
/// limit of a change's body: /api/v1/me, the person's own space, or /api/v1/spaces/{spaceId}, a team's (PLAN's S38c). The
/// routes that keep research are registered under both, by the same code, so that the two differ in where the space comes
/// from alone.
struct SpaceGroups {
    /// The default limit's.
    let me: RouterGroup<APIRequestContext>
    /// The Archives Visits' adds of documents (S30c).
    let visitSeeds: RouterGroup<APIRequestContext>
    /// A working corpus's capture (S17e).
    let captures: RouterGroup<APIRequestContext>
    /// A note's (S18d).
    let notes: RouterGroup<APIRequestContext>
    /// Collections', a note's limit too.
    let collections: RouterGroup<APIRequestContext>
    /// A `.fruscollection` file's (S18f).
    let collectionFiles: RouterGroup<APIRequestContext>
    /// An import's, the export itself.
    let imports: RouterGroup<APIRequestContext>

    init(_ source: SpaceSource, router: Router<APIRequestContext>, services: UserDataServices) {
        func group(_ limit: Int) -> RouterGroup<APIRequestContext> {
            Self.group(source, router: router, services: services, bodyLimit: limit)
        }
        me = group(UserDataServices.bodyLimit)
        visitSeeds = group(ArchiveVisitRoutes.seedsBodyLimit)
        captures = group(WorkingCorpusRoutes.bodyLimit)
        notes = group(UserDataServices.noteBodyLimit)
        collections = group(UserDataServices.noteBodyLimit)
        collectionFiles = group(CollectionFileRoutes.fileLimit)
        imports = group(services.importLimit)
    }

    /// The person's own space's groups, and a team's.
    static func both(_ router: Router<APIRequestContext>, services: UserDataServices) -> [SpaceGroups] {
        [SpaceGroups(.own, router: router, services: services), SpaceGroups(.path, router: router, services: services)]
    }

    /// One group of a space's routes, under the root of `source`, with its guard: for the routes that a file registers
    /// beside its public ones, the graph's, Chronology's, the map's tools' and Browse's saves.
    static func group(_ source: SpaceSource, router: Router<APIRequestContext>, services: UserDataServices,
                      bodyLimit: Int = UserDataServices.bodyLimit) -> RouterGroup<APIRequestContext> {
        router.group(RouterPath(source == .path ? SpaceGuard.teamPrefix : "/api/v1/me"))
            .add(middleware: UserDataGuard(services: services, bodyLimit: bodyLimit, space: source))
    }

    /// The default limit's group under each root.
    static func groups(_ router: Router<APIRequestContext>, services: UserDataServices) -> [RouterGroup<APIRequestContext>] {
        [group(.own, router: router, services: services), group(.path, router: router, services: services)]
    }
}

extension APIRequestContext {
    /// The person and the space a route under /api/v1/me or /api/v1/spaces/{spaceId} acts for, which the guard resolves
    /// before it runs.
    func requireAccess() throws -> SpaceAccess {
        guard let access else {
            throw APIProblem(.internalServerError, code: "INTERNAL_ERROR", detail: "No space was resolved for this request.")
        }
        return access
    }
}
