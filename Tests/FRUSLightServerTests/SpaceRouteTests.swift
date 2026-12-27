// A team's space through the router (PLAN's S38c), with check 14's cast (`CastFixture`): each person lists the teams
// they are in, and a member reads the team; a manager makes a person a member and gives a member a role, a team always
// keeping a manager, and behind a proxy someone not yet signed in is made as their first request would make them; a
// manager takes a member out, or a member leaves, what they added staying the team's and their sends of it stopping
// (S39c), and changes and reads nothing after with a request they had open; a change made from a list of the members
// that has gone out of date is refused; a record made in a team's space is addressed there; each member works in a
// project of their own choosing; a manager erases the team's records once what it holds is confirmed; none of them is
// erased, nor a team deleted, while a send to Zotero from its space or an import into it waits; and a member removed, a
// team deleted, or a request either overtakes is answered as for a team that doesn't exist.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Logging
import Testing

@testable import FRUSLightAPI

@Suite struct SpaceRouteTests {
    static func members(_ response: TestResponse) throws -> [String] {
        try decode(SpaceDetail.self, response).members.map { "\($0.id) \($0.role)" }
    }

    /// `GET /api/v1/me/spaces` lists the teams a person is in, with their role in each, for the switcher; and a member
    /// of a team reads it, its name, their role and its members.
    @Test(arguments: UserStoreKind.available) func eachPersonListsTheirTeamsAndAMemberReadsTheTeam(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, berlin) = (fixture.cuba, fixture.berlin)
        try await fixture.app.test(.router) { client in
            for (person, spaces) in [("maren", ["\(cuba) Cuba Desk team manager"]), ("eli", ["\(cuba) Cuba Desk team editor"]),
                                     ("vida", ["\(cuba) Cuba Desk team viewer"]), ("otis", ["\(berlin) Berlin Desk team manager"]),
                                     ("nell", [])] {
                let response = try await fixture.ask(client, person, .get, "/api/v1/me/spaces")
                #expect(response.status == .ok && response.headers[.cacheControl] == "no-store")
                let list = try decode(SpaceList.self, response)
                #expect(list.spaces.map { "\($0.id) \($0.name) \($0.kind) \($0.role)" } == spaces, "\(person)")
            }
            let none = try await fixture.ask(client, nil, .get, "/api/v1/me/spaces")
            #expect(none.status == .forbidden && problemCode(none) == "NOT_SIGNED_IN")

            let team = try decode(SpaceDetail.self, try await fixture.ask(client, "vida", .get, "/api/v1/spaces/\(cuba)"))
            #expect(team == SpaceDetail(id: cuba, name: "Cuba Desk", kind: "team", role: "viewer", members: [
                AdminTeamMember(id: "eli", displayName: "Eli", role: "editor"),
                AdminTeamMember(id: "maren", displayName: "Maren", role: "manager"),
                AdminTeamMember(id: "vida", displayName: "Vida", role: "viewer"),
            ]))
            let outside = try await fixture.ask(client, "otis", .get, "/api/v1/spaces/\(cuba)")
            #expect(outside.status == .notFound && problemCode(outside) == "SPACE_NOT_FOUND")
        }
    }

    /// A manager makes a person with an account a member, who reads the team at their next request, or gives a member
    /// another role, a team always keeping a manager; a name of no account, a team's, an unknown role, an editor's
    /// request and a manager's who stepped down are refused, and no one is made.
    @Test(arguments: UserStoreKind.available) func aManagerMakesMembersAndGivesThemRoles(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, berlin) = (fixture.cuba, fixture.berlin)
        let path = "/api/v1/spaces/\(cuba)/members"
        try await fixture.app.test(.router) { client in
            let added = try await fixture.ask(client, "maren", .post, path, #"{"member": "nell", "role": "viewer"}"#)
            #expect(added.status == .ok && added.headers[.cacheControl] == "no-store", "\(String(buffer: added.body))")
            #expect(try Self.members(added) == ["eli editor", "maren manager", "nell viewer", "vida viewer"])
            #expect(try await fixture.ask(client, "nell", .get, "/api/v1/spaces/\(cuba)").status == .ok, "a member from their next request")

            for (body, status, code) in [
                (#"{"member": "grace", "role": "viewer"}"#, HTTPResponse.Status.badRequest, "INVALID_FIELD"),
                (#"{"member": "\#(berlin)", "role": "viewer"}"#, .badRequest, "INVALID_FIELD"),
                (#"{"member": "otis", "role": "chief"}"#, .badRequest, "INVALID_FIELD"),
                (#"{"member": "maren", "role": "editor"}"#, .conflict, "LAST_MANAGER"),
            ] {
                let refused = try await fixture.ask(client, "maren", .post, path, body)
                #expect(refused.status == status && problemCode(refused) == code, "\(body): \(String(buffer: refused.body))")
            }
            #expect(try fixture.store.user("grace") == nil, "with accounts, no one is made")
            // A role refused says which the member holds and which it needs, to read and in fields of its own, which tell it
            // from a refusal of someone without one of the server's roles; and names no team by its id.
            let editor = try await fixture.ask(client, "eli", .post, path, #"{"member": "otis", "role": "viewer"}"#)
            let problem = try decode(APIProblem.Body.self, editor)
            #expect(editor.status == .forbidden && problem.code == "ROLE_REQUIRED")
            #expect(problem.detail == "You are an editor in this team, and this needs a manager: a viewer reads, an editor also adds, changes and deletes, and a manager also runs the team.")
            #expect(problem.teamRole == APIProblem.NeededRole(held: "editor", needed: "manager"))
            let viewer = try decode(APIProblem.Body.self, try await fixture.ask(client, "vida", .post, "/api/v1/spaces/\(cuba)/tags", #"{"name": "x"}"#))
            #expect(viewer.detail.hasPrefix("You are a viewer in this team, and this needs an editor: ") && viewer.teamRole?.needed == "editor")
            let curator = try decode(APIProblem.Body.self, try await fixture.ask(client, "eli", .get, "/api/v1/admin/teams"))
            #expect(curator.code == "ROLE_REQUIRED" && curator.teamRole == nil, "one of the server's")

            // Maren hands the team on to Eli, then is an editor.
            #expect(try await fixture.ask(client, "maren", .post, path, #"{"member": "eli", "role": "manager"}"#).status == .ok)
            let stepped = try await fixture.ask(client, "maren", .post, path, #"{"member": "maren", "role": "editor"}"#)
            #expect(try Self.members(stepped) == ["eli manager", "maren editor", "nell viewer", "vida viewer"])
            let refused = try await fixture.ask(client, "maren", .post, path, #"{"member": "otis", "role": "viewer"}"#)
            #expect(refused.status == .forbidden && problemCode(refused) == "ROLE_REQUIRED", "a manager no longer")
            let list = try decode(SpaceList.self, try await fixture.ask(client, "maren", .get, "/api/v1/me/spaces"))
            #expect(list.spaces.map(\.role) == ["editor"])
        }
    }

    /// Behind a proxy, a manager makes a member of someone who has not signed in yet, whom the server makes a user as
    /// their first request would; their first request then reads and writes the team.
    @Test func behindAProxyAManagerMakesAMemberOfSomeoneNotYetSignedIn() async throws {
        let fixture = try await UserDataFixture(auth: .header, trustedProxies: SignInTests.loopback)
        defer { withExtendedLifetime(fixture) {} }
        let team = try fixture.store.makeTeam(named: "Cuba Desk", manager: "maren", makingManager: true, at: CastFixture.now).id
        try await fixture.app.test(.live) { client in
            let maren = Browser(client: client, user: "maren")
            let added = try await maren.send(.post, "/api/v1/spaces/\(team)/members", #"{"member": "eli", "role": "editor"}"#)
            #expect(added.status == .ok, "\(String(buffer: added.body))")
            #expect(try fixture.store.user("eli")?.displayName == "eli")
            let eli = Browser(client: client, user: "eli")
            #expect(try decode(SpaceList.self, try await eli.get("/api/v1/me/spaces")).spaces.map(\.role) == ["editor"])
            let tag = try await eli.send(.post, "/api/v1/spaces/\(team)/tags", #"{"name": "Missiles"}"#)
            #expect(tag.status == .created && tag.headers[.location]?.hasPrefix("/api/v1/spaces/\(team)/tags/") == true)
            let named = try await maren.send(.post, "/api/v1/spaces/\(team)/members", #"{"member": "\#(team)", "role": "viewer"}"#)
            #expect(named.status == .badRequest && problemCode(named) == "INVALID_FIELD", "a team is no one")

            // Whoever the proxy names signs in, with no password here, and so runs the team in Maren's place (S39c).
            let raised = try await maren.send(.post, "/api/v1/spaces/\(team)/members", #"{"member": "eli", "role": "manager"}"#)
            #expect(try decode(SpaceDetail.self, raised).members.map(\.cannotSignIn) == [nil, nil])
            // With a body of no length, as a browser sends one it has nothing for; this client sends none as one of unknown length.
            let left = try await maren.send(.post, "/api/v1/spaces/\(team)/leave", "")
            #expect(left.status == .noContent, "\(String(buffer: left.body))")
            #expect(try fixture.store.team(team)?.members.map { "\($0.id) \($0.role.rawValue)" } == ["eli manager"])
        }
    }

    /// A manager takes a member out of the team, or a member leaves it (PLAN's S39c), and is answered from their next
    /// request as for a team that doesn't exist. What they added stays the team's, under their name. Someone who is no
    /// member, an editor's request and the last manager's own leaving are refused; and once another manages it, either may
    /// go. A name is given in the path as any segment is, its slashes and spaces encoded.
    @Test(arguments: UserStoreKind.available) func aManagerTakesAMemberOutOrAMemberLeaves(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, root) = (fixture.cuba, "/api/v1/spaces/\(fixture.cuba)")
        let absent = "/api/v1/spaces/\(CastFixture.unused)"
        try fixture.store.addAccount("desk/ünit 1", displayName: "Unit 1", role: .reader, passwordHash: "h", at: CastFixture.now)
        try fixture.store.setMember("desk/ünit 1", role: .viewer, in: cuba, makingPerson: false, at: CastFixture.now)
        try await fixture.app.test(.router) { client in
            let tag = try decode(FRUSLightAPI.UserTag.self, try await fixture.ask(client, "eli", .post, "\(root)/tags", #"{"name": "Missiles"}"#))
            func refused(_ person: String, _ method: HTTPRequest.Method, _ path: String) async throws -> String {
                let answer = try await fixture.ask(client, person, method, root + path)
                let problem = try decode(APIProblem.Body.self, answer)
                return "\(answer.status.code) \(problem.code): \(problem.detail)"
            }
            let refusals = [
                try await refused("eli", .delete, "/members/vida"), try await refused("maren", .delete, "/members/otis"),
                try await refused("maren", .delete, "/members/nobody"), try await refused("maren", .delete, "/members/maren"),
                try await refused("maren", .post, "/leave"), try await refused("nell", .delete, "/members/vida"),
            ]
            #expect(refusals == [
                "403 ROLE_REQUIRED: You are an editor in this team, and this needs a manager: a viewer reads, an editor also adds, changes and deletes, and a manager also runs the team.",
                "404 MEMBER_NOT_FOUND: otis is not a member of this team.", "404 MEMBER_NOT_FOUND: nobody is not a member of this team.",
                "409 LAST_MANAGER: You are the team's last manager, and a team always has one: make someone else a manager first.",
                "409 LAST_MANAGER: You are the team's last manager, and a team always has one: make someone else a manager first.",
                "404 SPACE_NOT_FOUND: \(SpaceGuard.notFound(cuba).detail)",
            ])
            #expect(try fixture.store.team(cuba)?.members.count == 4, "no one gone")

            // Taken out: Eli, and one whose name is no plain segment.
            for name in ["eli", "desk%2F%C3%BCnit%201"] {
                let out = try await fixture.ask(client, "maren", .delete, "\(root)/members/\(name)")
                #expect(out.status == .noContent && out.headers[values: .cacheControl] == ["no-store"], "\(name): \(String(buffer: out.body))")
            }
            #expect(try Self.members(try await fixture.ask(client, "maren", .get, root)) == ["maren manager", "vida viewer"])
            let unknown = String(buffer: try await fixture.ask(client, "eli", .get, "\(absent)/tags").body)
                .replacingOccurrences(of: CastFixture.unused, with: cuba)
            let gone = try await fixture.ask(client, "eli", .get, "\(root)/tags")
            #expect(gone.status == .notFound && String(buffer: gone.body) == unknown, "as for a team that doesn't exist")
            #expect(try decode(SpaceList.self, try await fixture.ask(client, "eli", .get, "/api/v1/me/spaces")).spaces.isEmpty)
            let tags = try decode(TagList.self, try await fixture.ask(client, "vida", .get, "\(root)/tags")).items
            #expect(tags.map(\.id) == [tag.id] && tags.first?.version.madeBy == RecordAuthor(id: "eli", name: "Eli"), "what Eli added stays, under their name")

            // Left: Vida; and Maren, once Otis manages the team too.
            #expect(try await fixture.ask(client, "vida", .post, "\(root)/leave").status == .noContent)
            #expect(try await fixture.ask(client, "vida", .get, root).status == .notFound)
            #expect(try await fixture.ask(client, "maren", .post, "\(root)/members", #"{"member": "otis", "role": "manager"}"#).status == .ok)
            #expect(try await fixture.ask(client, "maren", .post, "\(root)/leave").status == .noContent)
            #expect(try Self.members(try await fixture.ask(client, "otis", .get, root)) == ["otis manager"])
            #expect(try await fixture.ask(client, "maren", .delete, "\(root)/members/otis").status == .notFound, "a manager no longer")
        }
    }

    /// A page says what it shows of the person it changes, their role or that they are outside the team, and a change is
    /// refused once that no longer holds, by the name they show: so a role set for someone another manager has taken out
    /// doesn't put them back, an addition doesn't change the role of someone already there, and someone whom another manager
    /// has given a role since isn't taken out unseen. A page that says nothing of it is answered as before.
    @Test func aChangeFromAListThatHasGoneOutOfDateIsRefused() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let path = "/api/v1/spaces/\(fixture.cuba)/members"
        try await fixture.app.test(.router) { client in
            func answer(_ member: String, _ role: String, _ held: String) async throws -> String {
                let answer = try await fixture.ask(client, "maren", .post, path, #"{"member": "\#(member)", "role": "\#(role)", "held": \#(held)}"#)
                guard answer.status != .ok else { return try Self.members(answer).joined(separator: ", ") }
                let problem = try decode(APIProblem.Body.self, answer)
                return "\(answer.status.code) \(problem.code): \(problem.detail)"
            }
            let answers = [
                try await answer("nell", "viewer", #""none""#), try await answer("nell", "editor", #""none""#),
                try await answer("eli", "manager", #""viewer""#), try await answer("otis", "editor", #""viewer""#),
                try await answer("nell", "editor", #""viewer""#), try await answer("vida", "viewer", #""chief""#),
                try await answer("grace", "viewer", #""none""#), try await answer("vida", "editor", "null"),
            ]
            #expect(answers == [
                "eli editor, maren manager, nell viewer, vida viewer",
                "409 MEMBER_CHANGED: Nell is a viewer of this team now, so nothing was changed.",
                "409 MEMBER_CHANGED: Eli is an editor of this team now, so nothing was changed.",
                "409 MEMBER_CHANGED: Otis is no longer a member of this team, so nothing was changed.",
                "eli editor, maren manager, nell editor, vida viewer",
                "400 INVALID_FIELD: held: viewer, editor, manager, or none for someone outside the team.",
                "400 INVALID_FIELD: member: There is no account named grace.",
                "eli editor, maren manager, nell editor, vida editor",
            ])

            func out(_ member: String, _ held: String) async throws -> String {
                let answer = try await fixture.ask(client, "maren", .delete, "\(path)/\(member)\(held)")
                guard answer.status != .noContent else {
                    return try Self.members(try await fixture.ask(client, "maren", .get, "/api/v1/spaces/\(fixture.cuba)")).joined(separator: ", ")
                }
                let problem = try decode(APIProblem.Body.self, answer)
                return "\(answer.status.code) \(problem.code): \(problem.detail)"
            }
            let removals = [
                try await out("vida", "?held=viewer"), try await out("vida", "?held=chief"), try await out("vida", "?role=editor"),
                try await out("otis", "?held=viewer"), try await out("vida", "?held=editor"), try await out("nell", ""),
            ]
            #expect(removals == [
                "409 MEMBER_CHANGED: Vida is an editor of this team now, so nothing was changed.",
                "400 INVALID_PARAMETER: held: viewer, editor, manager, or none for someone outside the team.",
                "400 UNKNOWN_PARAMETER: role is not a parameter here; known: held",
                "404 MEMBER_NOT_FOUND: otis is not a member of this team.",
                "eli editor, maren manager, nell editor",
                "eli editor, maren manager",
            ])
        }
    }

    /// A team's last manager who can sign in is told so where the page shows others beside them, whom it marks: one whose
    /// account is disabled, and one with no password, as the store's own user begins.
    @Test func theLastManagerIsToldOfOthersWhoCannotSignIn() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try fixture.store.setDisabled(true, of: "otis", at: CastFixture.now)
        try await fixture.app.test(.router) { client in
            for other in ["otis", "owner"] {
                let made = try await fixture.ask(client, "maren", .post, "\(root)/members", #"{"member": "\#(other)", "role": "manager"}"#)
                #expect(made.status == .ok, "\(String(buffer: made.body))")
                let team = try decode(SpaceDetail.self, try await fixture.ask(client, "vida", .get, root))
                #expect(team.members.filter { $0.cannotSignIn != nil }.map { "\($0.id) \($0.cannotSignIn!)" } == ["\(other) true"])
                let left = try await fixture.ask(client, "maren", .post, "\(root)/leave")
                #expect(left.status == .conflict && problemCode(left) == "LAST_MANAGER")
                #expect(try decode(APIProblem.Body.self, left).detail
                    == "You are the team's last manager who can sign in, and a team always has one: make someone else a manager first.")
                #expect(try await fixture.ask(client, "maren", .delete, "\(root)/members/\(other)").status == .noContent)
            }
        }
    }

    /// Runs `meanwhile` before what it stands ahead of: ahead of a team's guard, once the request's body is asked for, as
    /// for a sender who took that long over it, and behind the guard, between its reading of the role and the route.
    struct Meanwhile: RouterMiddleware {
        typealias Context = APIRequestContext
        let inTheBody: Bool
        let meanwhile: @Sendable () throws -> Void

        func handle(_ request: Request, context: Context, next: (Request, Context) async throws -> Response) async throws -> Response {
            guard inTheBody else {
                try meanwhile()
                return try await next(request, context)
            }
            var request = request
            let whole = try await request.collectBody(upTo: 1_024)
            let asked = Runs()
            request.body = RequestBody(asyncSequence: AsyncThrowingStream(unfolding: { () throws -> ByteBuffer? in
                guard asked.value == 0 else { return nil }
                asked.add()
                try meanwhile()
                return whole
            }))
            return try await next(request, context)
        }
    }

    /// Someone taken out of the team, or given another role, while a request of theirs is on its way changes nothing with
    /// it: neither one whose body they hold open past it, whatever it is for, an import's among them, nor a change of the
    /// members that meets it after the guard has read their role. So no manager taken out makes themself one again.
    @Test(arguments: [true, false]) func aRequestOpenAsItsSenderIsTakenOutChangesNothing(_ inTheBody: Bool) async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let (store, cuba) = (fixture.store, fixture.cuba)
        for person in ["otis", "nell"] { try store.setMember(person, role: .manager, in: cuba, makingPerson: false, at: CastFixture.now) }
        let ran = Runs()
        func app(_ meanwhile: @escaping @Sendable () throws -> Void) -> some ApplicationProtocol {
            let router = Router(context: APIRequestContext.self)
            router.add(middleware: ProblemMiddleware(logger: Logger(label: "test")))
            let between = Meanwhile(inTheBody: inTheBody, meanwhile: meanwhile)
            if inTheBody { router.add(middleware: between) }
            let team = SpaceGroups.group(.path, router: router, services: fixture.services)
            if !inTheBody { team.add(middleware: between) }
            SpaceRoutes.addTeam(to: team, services: fixture.services)
            // An editor's change, and an import, by their lines in the census.
            for path in ["tags", "import"] as [RouterPath] {
                team.post(path) { _, _ -> Response in
                    ran.add()
                    return Response(status: .created)
                }
            }
            return Application(router: router)
        }
        func answer(_ person: String, _ path: String, _ body: String, _ meanwhile: @escaping @Sendable () throws -> Void) async throws -> TestResponse {
            try await app(meanwhile).test(.router) { try await fixture.ask($0, person, .post, "/api/v1/spaces/\(cuba)\(path)", body) }
        }
        let again = #"{"member": "maren", "role": "manager"}"#
        let stepped = try await answer("maren", "/members", again) {
            _ = try store.setMember("maren", role: .editor, in: cuba, makingPerson: false, at: CastFixture.now)
        }
        #expect(stepped.status == .forbidden && problemCode(stepped) == "ROLE_REQUIRED", "\(String(buffer: stepped.body))")
        #expect(try decode(APIProblem.Body.self, stepped).teamRole == APIProblem.NeededRole(held: "editor", needed: "manager"))
        #expect(try store.role(of: "maren", in: cuba) == .editor)
        try store.setMember("maren", role: .manager, in: cuba, makingPerson: false, at: CastFixture.now)
        let gone = try await answer("maren", "/members", again) { try store.removeMember("maren", from: cuba) }
        #expect(gone.status == .notFound && problemCode(gone) == "SPACE_NOT_FOUND", "\(String(buffer: gone.body))")
        #expect(try store.role(of: "maren", in: cuba) == nil, "and is no member again")
        guard inTheBody else { return }

        for (person, path) in [("eli", "/tags"), ("otis", "/import")] {
            let late = try await answer(person, path, "{}") { try store.removeMember(person, from: cuba) }
            #expect(late.status == .notFound && problemCode(late) == "SPACE_NOT_FOUND", "\(path): \(String(buffer: late.body))")
        }
        #expect(ran.value == 0, "neither reached its route")
        #expect(try await answer("nell", "/import", "{}") {}.status == .created && ran.value == 1, "and a member's does, its body read whole")
    }

    /// A public route that reads its reader's own words reads its request's body itself, once the guard has found them a
    /// member: so someone taken out of the team as they hold a posted search open is answered as for a team that doesn't
    /// exist, and given nothing of what it found; and a member is given it.
    @Test func aSearchOpenAsItsSenderIsTakenOutGivesThemNothing() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let (store, cuba) = (fixture.store, fixture.cuba)
        let ran = Runs()
        func search(_ person: String, _ meanwhile: @escaping @Sendable () throws -> Void) async throws -> TestResponse {
            let router = Router(context: APIRequestContext.self)
            router.add(middleware: ProblemMiddleware(logger: Logger(label: "test")))
            router.add(middleware: Meanwhile(inTheBody: true, meanwhile: meanwhile))
            router.add(middleware: SpaceHeaderGuard(services: fixture.services))
            router.post("/api/v1/search") { request, context -> String in
                _ = try await request.body.collect(upTo: 1_024)
                ran.add()
                return "found in \(context.access?.space.id ?? "their own")"
            }
            return try await Application(router: router).test(.router) { try await fixture.ask($0, person, .post, "/api/v1/search", "{}", space: cuba) }
        }
        let gone = try await search("vida") { try store.removeMember("vida", from: cuba) }
        #expect(gone.status == .notFound && problemCode(gone) == "SPACE_NOT_FOUND", "\(String(buffer: gone.body))")
        #expect(ran.value == 1, "it had read the team's words")
        let member = try await search("eli") {}
        #expect(member.status == .ok && String(buffer: member.body) == "found in \(cuba)", "\(String(buffer: member.body))")
    }

    /// A send to Zotero whose documents were still being gathered as its sender was taken out of the team is queued once the
    /// removal has looked for sends of theirs to stop. It sends nothing: its job asks first whether they are in the team
    /// still. Another member's goes.
    @Test(.timeLimit(.minutes(2))) func aSendQueuedAfterItsSenderIsTakenOutSendsNothing() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, library) = (fixture.cuba, ZoteroLibrary.register())
        var services = fixture.services
        services.outside = OutsideServices(naraSession: ZoteroLibrary.session, zoteroSession: ZoteroLibrary.session)
        for person in ["eli", "vida"] { _ = try services.secrets.set(library.key, named: .zotero, for: .user(person), at: CastFixture.now) }
        let router = buildRouter(state: fixture.server.state, resources: fixture.server.resources, reader: fixture.server.reader, userData: services)
        try await Application(router: router).test(.router) { client in
            // Another send holds the queue, so that both wait as Eli is taken out by the store alone, which looks for none.
            let letGo = Runs()
            _ = try await fixture.jobs.submit(.zoteroSend, subject: "frus1961-63v06/d1", requestedBy: "otis", id: nil) { job in
                while letGo.value == 0 {
                    try await job.checkpoint()
                    try await Task.sleep(for: .milliseconds(10))
                }
                return nil
            }
            var sends: [String] = []
            for person in ["eli", "vida"] {
                let asked = try await fixture.ask(client, person, .post, "/api/v1/spaces/\(cuba)/volumes/frus1961-63v06/documents/d1/zotero")
                #expect(asked.status == .accepted, "\(String(buffer: asked.body))")
                sends.append(try #require(try decode(ZoteroSendState.self, asked).job).id)
            }
            try fixture.store.removeMember("eli", from: cuba)
            letGo.add()
            await fixture.jobs.waitUntilIdle()
            let (elis, vidas) = (await fixture.jobs.job(sends[0]), await fixture.jobs.job(sends[1]))
            #expect(elis?.state == .cancelled && vidas?.state == .succeeded, "\(String(describing: vidas?.error))")
        }
        #expect(library.items.count == 1, "Vida's alone: \(library.log)")
    }

    /// A send to Zotero from the team's space takes its records to its sender's own library, so a member's stops, waiting or
    /// running, as they are taken out or leave; another member's of the team, and their own from another space, go on.
    @Test(.timeLimit(.minutes(2))) func aMembersSendsFromTheTeamStopAsTheyGo() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let cuba = fixture.cuba
        try await fixture.app.test(.router) { client in
            // Each job takes its steps until it is let go, as a send does, and stops at its next once it is asked to. Eli's from
            // Cuba runs; the rest wait behind it, or run as it stops.
            let letGo = Runs()
            var jobs: [String: String] = [:]
            for (name, person, subject) in [("elis", "eli", "frus1961-63v06/d1 from \(cuba)"), ("elis next", "eli", "frus1961-63v06/d2 from \(cuba)"),
                                            ("vidas", "vida", "frus1961-63v06/d1 from \(cuba)"), ("elis own", "eli", "frus1961-63v06/d1")] {
                jobs[name] = try await fixture.jobs.submit(.zoteroSend, subject: subject, requestedBy: person, id: nil) { job in
                    while letGo.value == 0 {
                        try await job.checkpoint()
                        try await Task.sleep(for: .milliseconds(10))
                    }
                    return nil
                }.id
            }
            func ended(_ name: String) async -> Bool { await fixture.jobs.job(jobs[name]!)?.state.isFinished == true }
            #expect(try await fixture.ask(client, "maren", .delete, "/api/v1/spaces/\(cuba)/members/eli").status == .noContent)
            for name in ["elis", "elis next"] {
                while await !ended(name) { try await Task.sleep(for: .milliseconds(10)) }
                #expect(await fixture.jobs.job(jobs[name]!)?.state == .cancelled, "\(name)")
            }
            let (vidas, own) = (await ended("vidas"), await ended("elis own"))
            #expect(!vidas && !own, "another member's, and Eli's from their own space, go on")
            #expect(try await fixture.ask(client, "vida", .post, "/api/v1/spaces/\(cuba)/leave").status == .noContent)
            while await !ended("vidas") { try await Task.sleep(for: .milliseconds(10)) }
            #expect(await fixture.jobs.job(jobs["vidas"]!)?.state == .cancelled)
            letGo.add()
            await fixture.jobs.waitUntilIdle()
            #expect(await fixture.jobs.job(jobs["elis own"]!)?.state == .succeeded)
        }
    }

    /// A manager erases the team's records once what it holds is confirmed (PLAN's S39c), as an admin deletes the team: a
    /// counting from before a change is refused, and nothing erased. The team and its members stay, each with their role,
    /// and so does what each of them keeps of their own; and an editor may neither count nor erase.
    @Test(arguments: UserStoreKind.available) func aManagerErasesTheTeamsRecords(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try await fixture.app.test(.router) { client in
            func tag(_ name: String, _ root: String) async throws {
                #expect(try await fixture.ask(client, "eli", .post, "\(root)/tags", #"{"name": "\#(name)"}"#).status == .created)
            }
            try await tag("Sugar", root)
            try await tag("Eli's own", "/api/v1/me")
            let counting = try await fixture.ask(client, "maren", .get, "\(root)/holdings")
            #expect(counting.status == .ok && counting.headers[values: .cacheControl] == ["no-store"])
            let counted = try decode(ResearchHoldings.self, counting)
            #expect(counted.userId == fixture.cuba && counted.total == 1, "a tag: its version is no record of its own")
            try await tag("Tobacco", root)
            let stale = try await fixture.ask(client, "maren", .post, "\(root)/holdings/erase", TeamRouteTests.confirmation(counted))
            #expect(stale.status == .conflict && problemCode(stale) == "RESEARCH_CHANGED")
            #expect(try decode(APIProblem.Body.self, stale).detail.contains("nothing was erased"))
            #expect(try fixture.store.tags(of: fixture.cuba).count == 2)
            for (method, path) in [(HTTPRequest.Method.get, "/holdings"), (.post, "/holdings/erase")] {
                let refused = try await fixture.ask(client, "eli", method, root + path)
                #expect(refused.status == .forbidden && problemCode(refused) == "ROLE_REQUIRED", "\(path)")
            }

            let recounted = try decode(ResearchHoldings.self, try await fixture.ask(client, "maren", .get, "\(root)/holdings"))
            let erased = try await fixture.ask(client, "maren", .post, "\(root)/holdings/erase", TeamRouteTests.confirmation(recounted))
            #expect(erased.status == .ok && erased.headers[values: .cacheControl] == ["no-store"], "\(String(buffer: erased.body))")
            #expect(try decode(ResearchHoldings.self, erased) == recounted)
            #expect(try decode(ResearchHoldings.self, try await fixture.ask(client, "maren", .get, "\(root)/holdings")).total == 0)
            #expect(try Self.members(try await fixture.ask(client, "vida", .get, root)) == ["eli editor", "maren manager", "vida viewer"])
            #expect(try fixture.store.tags(of: "eli").map(\.name) == ["Eli's own"])
        }
    }

    /// A record made in a team's space is addressed under the team's, where a viewer reads it, or for an import's status
    /// the manager who asked for it: each route whose answer says where what it made is. A template has no address to read.
    @Test func aRecordMadeInATeamsSpaceIsAddressedThere() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try await fixture.app.test(.router) { client in
            func made(_ person: String, _ path: String, _ body: String, under kind: String,
                      _ status: HTTPResponse.Status = .created, readBy reader: String? = "vida") async throws -> String {
                let response = try await fixture.ask(client, person, .post, root + path, body)
                #expect(response.status == status, "\(path): \(String(buffer: response.body))")
                let object = try #require(try JSONSerialization.jsonObject(with: Data(buffer: response.body)) as? [String: Any])
                let id = try #require((object["id"] ?? (object["template"] as? [String: Any])?["id"]) as? String)
                let location = try #require(response.headers[.location])
                #expect(location.lowercased() == "\(root)/\(kind)/\(id)".lowercased(), "\(path)")
                if let reader {
                    let read = try await fixture.ask(client, reader, .get, location)
                    #expect(read.status == .ok, "\(path): read at its address, by \(reader)")
                }
                return id
            }
            _ = try await made("eli", "/tags", #"{"name": "Missiles"}"#, under: "tags")
            _ = try await made("eli", "/projects", #"{"name": "Missiles"}"#, under: "projects")
            let collection = try await made("eli", "/collections", #"{"name": "Telegrams"}"#, under: "collections")
            _ = try await made("eli", "/collections/\(collection)/duplicate", "{}", under: "collections")
            _ = try await made("eli", "/collection-templates", try CollectionTests.json(["name": "Plain", "collection": collection]),
                               under: "collection-templates", readBy: nil)
            _ = try await made("eli", "/saved-searches", #"{"name": "Treaties", "search": "keywords=treaties"}"#, under: "saved-searches")
            _ = try await made("eli", "/volume-scopes", #"{"name": "Sixties"}"#, under: "volume-scopes")
            let plan = try await made("eli", "/visits", #"{"name": "Abilene"}"#, under: "visits")
            _ = try await made("eli", "/visits/\(plan)/duplicate", "{}", under: "visits")
            _ = try await made("eli", "/working-corpora", #"{"name": "Treaties", "search": "keywords=treaties", "reviewed": []}"#,
                               under: "working-corpora")
            _ = try await made("eli", "/volumes/frus1961-63v06/documents/d1/notes", try CollectionTests.json([
                "bodyText": "A note", "runs": String?.none, "userTagIds": [String](), "projectIds": [String](), "selectedSummaryIds": [String](),
            ]), under: "notes")
            _ = try await made("maren", "/import", try ImportRouteTests.export(), under: "import", .accepted, readBy: "maren")
            await fixture.jobs.waitUntilIdle()
        }
    }

    /// Each member works in a project of their own choosing in a team's space, apart from the one they work in in their
    /// own, and one the team deleted is none; a project of another space's is none of the team's.
    @Test(arguments: UserStoreKind.available) func eachMemberWorksInAProjectOfTheirOwnChoosing(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try await fixture.app.test(.router) { client in
            func project(_ person: String, _ root: String, _ name: String) async throws -> String {
                try decode(FRUSLightAPI.Project.self, try await fixture.ask(client, person, .post, "\(root)/projects", #"{"name": "\#(name)"}"#)).id
            }
            func active(_ person: String, _ root: String) async throws -> String? {
                try decode(ActiveProject.self, try await fixture.ask(client, person, .get, "\(root)/active-project")).projectId
            }
            let (missiles, blockade) = (try await project("maren", root, "Missiles"), try await project("eli", root, "Blockade"))
            let marens = try await project("maren", "/api/v1/me", "Her own")
            for (person, chosen) in [("maren", missiles), ("eli", blockade)] {
                let set = try await fixture.ask(client, person, .put, "\(root)/active-project", #"{"projectId": "\#(chosen)"}"#)
                #expect(set.status == .ok, "\(String(buffer: set.body))")
            }
            _ = try await fixture.ask(client, "maren", .put, "/api/v1/me/active-project", #"{"projectId": "\#(marens)"}"#)
            let chosen = [try await active("maren", root), try await active("eli", root), try await active("vida", root),
                          try await active("maren", "/api/v1/me"), try await active("eli", "/api/v1/me")]
            #expect(chosen == [missiles, blockade, nil, marens, nil])

            #expect(try await fixture.ask(client, "eli", .delete, "\(root)/projects/\(blockade)").status == .noContent)
            let after = [try await active("maren", root), try await active("eli", root)]
            #expect(after == [missiles, nil], "a deleted project is none")
            let foreign = try await fixture.ask(client, "maren", .put, "\(root)/active-project", #"{"projectId": "\#(marens)"}"#)
            #expect(foreign.status == .notFound && problemCode(foreign) == "PROJECT_NOT_FOUND", "her own project is not the team's")
        }
    }

    /// The census of what the admin counts, confirmed as the delete's body.
    static func deletion(_ fixture: CastFixture, _ client: any TestClientProtocol, _ team: String) async throws -> TestResponse {
        let counted = try await fixture.ask(client, "nell", .get, "/api/v1/admin/teams/\(team)/research")
        return try await fixture.ask(client, "nell", .delete, "/api/v1/admin/teams/\(team)",
                                     TeamRouteTests.confirmation(try decode(ResearchHoldings.self, counted)))
    }

    /// A manager's erasure of the team's records, what it holds counted and confirmed.
    static func erasure(_ fixture: CastFixture, _ client: any TestClientProtocol, _ team: String) async throws -> TestResponse {
        let counted = try await fixture.ask(client, "maren", .get, "/api/v1/spaces/\(team)/holdings")
        return try await fixture.ask(client, "maren", .post, "/api/v1/spaces/\(team)/holdings/erase",
                                     TeamRouteTests.confirmation(try decode(ResearchHoldings.self, counted)))
    }

    /// A team is not deleted, nor its records erased, while a send to Zotero from its space, or an import into it, waits or
    /// runs; once both have ended it is, and its members, as one removed before, are answered as for a team that doesn't
    /// exist.
    @Test func aTeamIsNotDeletedWhileASendFromItsSpaceOrAnImportIntoItWaits() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let cuba = fixture.cuba
        try await fixture.app.test(.router) { client in
            // A send from Cuba's space, running until let go, and one from Eli's own space queued behind it, which holds
            // nothing of the team's: it runs, held, while the team's import below waits.
            let (sending, sent) = AsyncStream<Void>.makeStream()
            let (ownSending, ownSent) = AsyncStream<Void>.makeStream()
            let teams = try await fixture.jobs.submit(.zoteroSend, subject: "frus1961-63v06/d1 from \(cuba)", requestedBy: "eli", id: nil) { _ in
                for await _ in sending {}
                return nil
            }
            _ = try await fixture.jobs.submit(.zoteroSend, subject: "frus1961-63v06/d1", requestedBy: "eli", id: nil) { _ in
                for await _ in ownSending {}
                return nil
            }
            let refused = try await Self.deletion(fixture, client, cuba)
            #expect(refused.status == .conflict && problemCode(refused) == "ZOTERO_SEND_IN_PROGRESS", "\(String(buffer: refused.body))")
            let kept = try await Self.erasure(fixture, client, cuba)
            #expect(kept.status == .conflict && problemCode(kept) == "ZOTERO_SEND_IN_PROGRESS", "\(String(buffer: kept.body))")
            sent.finish()
            while await fixture.jobs.job(teams.id)?.state.isFinished != true { try await Task.sleep(for: .milliseconds(10)) }

            // An import into Cuba, queued behind Eli's own send and a job held running.
            let (holding, held) = AsyncStream<Void>.makeStream()
            _ = try await fixture.jobs.submit(.indexImport) { _ in
                for await _ in holding {}
                return nil
            }
            let queued = try await fixture.ask(client, "maren", .post, "/api/v1/spaces/\(cuba)/import", try ImportRouteTests.export())
            #expect(queued.status == .accepted)
            let waiting = try await Self.deletion(fixture, client, cuba)
            #expect(waiting.status == .conflict && problemCode(waiting) == "IMPORT_IN_PROGRESS", "\(String(buffer: waiting.body))")
            let unerased = try await Self.erasure(fixture, client, cuba)
            #expect(unerased.status == .conflict && problemCode(unerased) == "IMPORT_IN_PROGRESS", "\(String(buffer: unerased.body))")
            #expect(try decode(APIProblem.Body.self, unerased).detail
                == "An import into the team, or another erasure of its records, is under way: erase the team's records once it has ended.")
            ownSent.finish()
            held.finish()
            await fixture.jobs.waitUntilIdle()

            // Vida, removed, is refused at her next request: the role is read at each.
            #expect(try await fixture.ask(client, "vida", .get, "/api/v1/spaces/\(cuba)/tags").status == .ok)
            #expect(try await fixture.ask(client, "maren", .delete, "/api/v1/spaces/\(cuba)/members/vida").status == .noContent)
            let removed = try await fixture.ask(client, "vida", .get, "/api/v1/spaces/\(cuba)/tags")
            #expect(removed.status == .notFound && problemCode(removed) == "SPACE_NOT_FOUND")

            let deleted = try await Self.deletion(fixture, client, cuba)
            #expect(deleted.status == .ok, "\(String(buffer: deleted.body))")
            for member in ["maren", "eli"] {
                let gone = try await fixture.ask(client, member, .get, "/api/v1/spaces/\(cuba)/tags")
                #expect(gone.status == .notFound && problemCode(gone) == "SPACE_NOT_FOUND", "\(member)")
                #expect(try decode(SpaceList.self, try await fixture.ask(client, member, .get, "/api/v1/me/spaces")).spaces.isEmpty)
            }
        }
    }

    /// A request the team's deletion overtakes, whose write into the team then fails, is answered as for a team that
    /// doesn't exist, never as a fault, and so is one its asker's own removal overtakes; while the member still is one, a
    /// route's failure is its own.
    @Test(arguments: UserStoreKind.available) func aRequestTheTeamsDeletionOvertakesIsAnsweredAsForNoTeam(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (store, cuba, unused) = (fixture.store, fixture.cuba, CastFixture.unused)
        let router = Router(context: APIRequestContext.self)
        router.add(middleware: ProblemMiddleware(logger: Logger(label: "test")))
        let team = SpaceGroups.group(.path, router: router, services: fixture.services)
        // Two routes of the census: one whose handler meets the team's deletion before it writes, and one that fails.
        team.post("tags") { _, context -> Response in
            let space = try context.requireAccess().space.id
            try await Blocking.run {
                _ = try store.deleteTeam(space, expected: try store.researchHoldings(of: space))
                _ = try store.createTag(named: "Too late", for: space, at: CastFixture.now)
            }
            return Response(status: .created)
        }
        team.get("tags") { _, _ -> Response in
            throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "The route's own.")
        }
        // And one whose handler meets its asker's removal before it keeps their run.
        team.post("saved-searches/:searchId/run") { _, context -> Response in
            let access = try context.requireAccess()
            try await Blocking.run {
                try store.removeMember(access.person.id, from: access.space.id)
                try store.keepMemberSearchRun("{}", of: "5E000000-0000-4000-8000-000000000002", by: access.person.id, in: access.space.id)
            }
            return Response(status: .ok)
        }
        try await Application(router: router).test(.router) { client in
            let failed = try await fixture.ask(client, "eli", .get, "/api/v1/spaces/\(cuba)/tags")
            #expect(failed.status == .badRequest && problemCode(failed) == "INVALID_FIELD", "a member's failure is the route's own")
            let vidas = try await fixture.ask(client, "vida", .post, "/api/v1/spaces/\(cuba)/saved-searches/\(UUID().uuidString)/run")
            #expect(vidas.status == .notFound && problemCode(vidas) == "SPACE_NOT_FOUND", "\(String(buffer: vidas.body))")
            let absent = try await fixture.ask(client, "eli", .post, "/api/v1/spaces/\(unused)/tags", #"{"name": "x"}"#)
            let late = try await fixture.ask(client, "eli", .post, "/api/v1/spaces/\(cuba)/tags", #"{"name": "x"}"#)
            #expect(late.status == .notFound && problemCode(late) == "SPACE_NOT_FOUND", "\(String(buffer: late.body))")
            #expect(String(buffer: late.body) == String(buffer: absent.body).replacingOccurrences(of: unused, with: cuba))
        }
        #expect(try store.team(cuba) == nil && store.user(cuba) == nil, "deleted, with nothing written after")
        #expect(try store.tags(of: cuba).isEmpty)
    }

    /// A request in a team's space whose store fails, and with it the guard's second reading of the role, keeps its own
    /// failure: a store's failure is no removal, so a member is never answered as if the team had gone.
    @Test func aRequestTheStoreFailsKeepsItsOwnFailure() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, rows) = (fixture.cuba, fixture.test.rows)
        let router = Router(context: APIRequestContext.self)
        router.add(middleware: ProblemMiddleware(logger: Logger(label: "test")))
        let team = SpaceGroups.group(.path, router: router, services: fixture.services)
        // A route of the census whose handler meets the store's failure, the table of members gone from under it.
        team.delete("tags/:tagId") { _, _ -> Response in
            try rows.run("ALTER TABLE members RENAME TO members_away")
            throw APIProblem(.serviceUnavailable, code: "STORE_UNAVAILABLE", detail: "The store's own.")
        }
        try await Application(router: router).test(.router) { client in
            let failed = try await fixture.ask(client, "eli", .delete, "/api/v1/spaces/\(cuba)/tags/\(UUID().uuidString)")
            try rows.run("ALTER TABLE members_away RENAME TO members")
            #expect(failed.status == .serviceUnavailable && problemCode(failed) == "STORE_UNAVAILABLE", "\(String(buffer: failed.body))")
        }
        #expect(try fixture.store.role(of: "eli", in: cuba) == .editor, "Eli is still a member")
    }
}
