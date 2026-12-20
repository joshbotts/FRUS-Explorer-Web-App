// A team's space through the router (PLAN's S38c), with check 14's cast (`CastFixture`): each person lists the teams
// they are in, and a member reads the team; a manager makes a person a member and gives a member a role, a team always
// keeping a manager, and behind a proxy someone not yet signed in is made as their first request would make them; a
// record made in a team's space is addressed there; each member works in a project of their own choosing; a team is not
// deleted while a send to Zotero from its space or an import into it waits; and a member removed, a team deleted, or a
// request the deletion overtakes is answered as for a team that doesn't exist.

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
            let editor = try await fixture.ask(client, "eli", .post, path, #"{"member": "otis", "role": "viewer"}"#)
            #expect(editor.status == .forbidden && problemCode(editor) == "ROLE_REQUIRED")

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

    /// A team is not deleted while a send to Zotero from its space, or an import into it, waits or runs; once both have
    /// ended it is, and its members, as one removed before, are answered as for a team that doesn't exist.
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
            ownSent.finish()
            held.finish()
            await fixture.jobs.waitUntilIdle()

            // Vida, removed, is refused at her next request: the role is read at each.
            #expect(try await fixture.ask(client, "vida", .get, "/api/v1/spaces/\(cuba)/tags").status == .ok)
            try fixture.test.rows.run("DELETE FROM members WHERE space_id = ? AND member_id = 'vida'", [.text(cuba)])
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
    /// doesn't exist, never as a fault; while the member still is one, a route's failure is its own.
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
        try await Application(router: router).test(.router) { client in
            let failed = try await fixture.ask(client, "eli", .get, "/api/v1/spaces/\(cuba)/tags")
            #expect(failed.status == .badRequest && problemCode(failed) == "INVALID_FIELD", "a member's failure is the route's own")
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
