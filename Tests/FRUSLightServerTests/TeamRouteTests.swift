// Teams through the router (PLAN's S38b): no request, sign-in, account or route of Administration ▸ Users acts as a
// team or on one; Administration ▸ Teams makes a team with its first manager, a person the server holds or, behind a
// proxy, one it makes, names another (S39c), renames it, counts what it holds and deletes it, and a server with no sign-in
// has none; a person
// sets the name they show, which their next request carries; a team's projects get leads with everyone's; and a corrected
// document waits for the team's review while someone can make it.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct TeamRouteTests {
    static let password = LocalAccountTests.password
    static let now = UserDataFixture.now
    static let unused = "team-0c9b2a51-6f0e-4c8b-9d7a-3e2f1a0b9c8d"

    static func confirmation(_ holdings: ResearchHoldings) -> String {
        "{\"expected\":{" + holdings.holdings.map { "\"\($0.table)\":\($0.count)" }.joined(separator: ",") + "}}"
    }

    /// Behind a proxy, a request whose header names a team's id, or any name of that form, in any case, is refused as
    /// naming no one, and makes no user; so is one naming a row that is no person's.
    @Test func noRequestActsAsATeamBehindAProxy() async throws {
        let fixture = try await UserDataFixture(auth: .header, trustedProxies: SignInTests.loopback, adminUsers: ["root@example.org"])
        defer { withExtendedLifetime(fixture) {} }
        let team = try fixture.store.makeTeam(named: "Cuba Desk", manager: "owner", makingManager: false, at: Self.now).id
        try fixture.rows.run("INSERT INTO users (user_id, display_name, created_at, kind) VALUES ('desk', 'Desk', '2026-10-24T00:00:00Z', 'team')")
        try await fixture.app.test(.live) { client in
            for name in [team, team.uppercased(), Self.unused, "desk"] {
                let response = try await Browser(client: client, user: name).get("/api/v1/me")
                #expect(response.status == .forbidden && problemCode(response) == "NOT_SIGNED_IN", "\(name)")
                #expect(String(buffer: response.body).contains("a team's id, which no one signs in as"), "\(name)")
            }
            #expect(try await Browser(client: client, user: "team-alpha").me().userId == "team-alpha", "a name that only starts like one")
        }
        #expect(try fixture.store.user(Self.unused) == nil, "no user made")
        #expect(try fixture.store.user("desk")?.displayName == "Desk")
    }

    /// With accounts, a team's id signs in as no one, and is refused as an unknown name is; Administration ▸ Users lists
    /// people alone, makes no account of a team's id's form, and acts on no team: its role, password, research and
    /// erasure answer as for no user.
    @Test func noAccountIsATeamAndNoUsersRouteActsOnOne() async throws {
        let fixture = try await LocalAccountTests.fixture()
        defer { withExtendedLifetime(fixture) {} }
        let team = try fixture.store.makeTeam(named: "Cuba Desk", manager: "bob", makingManager: false, at: Self.now).id
        // Made an admin with a password behind the server's back, the team still signs in as no one.
        try fixture.rows.run("UPDATE users SET role = 'admin', password_hash = (SELECT password_hash FROM users WHERE user_id = 'bob') WHERE user_id = ?",
                             [.text(team)])
        try await fixture.app.test(.router) { client in
            var desk = AccountBrowser(client: client)
            let refused = try await desk.signIn(team, Self.password)
            #expect(refused.status == .forbidden && problemCode(refused) == "SIGN_IN_FAILED")
            var alice = AccountBrowser(client: client)
            try await alice.signIn("alice", Self.password)

            let list = try decode(AdminUserList.self, try await alice.get("/api/v1/admin/users"))
            #expect(list.users.map(\.id) == ["alice", "bob", "owner"], "people alone")
            let made = try await alice.send(.post, "/api/v1/admin/users", #"{"name":"\#(Self.unused.uppercased())","password":"\#(Self.password)"}"#)
            #expect(made.status == .badRequest && problemCode(made) == "INVALID_FIELD")
            #expect(String(buffer: made.body).contains("the form of a team's id"))
            let path = "/api/v1/admin/users/\(team)"
            for (method, route, body) in [(HTTPRequest.Method.patch, path, #"{"role":"reader"}"#),
                                          (.put, "\(path)/password", #"{"password":"\#(Self.password)"}"#),
                                          (.post, "\(path)/research/erase", #"{"expected":{}}"#)] {
                let response = try await alice.send(method, route, body)
                #expect(response.status == .notFound && problemCode(response) == "USER_NOT_FOUND", "\(method) \(route)")
            }
            #expect(problemCode(try await alice.get("\(path)/research")) == "USER_NOT_FOUND")
            // The team, an admin with a password, counts toward no admin who can sign in.
            #expect(problemCode(try await alice.send(.patch, "/api/v1/admin/users/alice", #"{"role":"reader"}"#)) == "LAST_ADMIN")
        }
        #expect(try fixture.store.team(team)?.members.map(\.id) == ["bob"], "the team as it was")
    }

    /// An admin makes a team with its first manager, an account the server holds, renames it, and deletes it once what it
    /// holds is confirmed; a name another team has, a manager the server doesn't hold, a counting from before a change,
    /// and an id of no team are refused.
    @Test func anAdminMakesRenamesAndDeletesATeam() async throws {
        let fixture = try await LocalAccountTests.fixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            var alice = AccountBrowser(client: client)
            try await alice.signIn("alice", Self.password)
            #expect(try decode(AdminTeamList.self, try await alice.get("/api/v1/admin/teams")) == AdminTeamList(auth: "local", teams: []))

            let made = try await alice.send(.post, "/api/v1/admin/teams", #"{"name":" Cuba Desk ","manager":"bob"}"#)
            #expect(made.status == .created, "\(String(buffer: made.body))")
            let cuba = try decode(AdminTeam.self, made)
            #expect(SpaceIDs.isSpace(cuba.id) && made.headers[.location] == "/api/v1/admin/teams/\(cuba.id)")
            #expect(cuba.name == "Cuba Desk" && cuba.members == [AdminTeamMember(id: "bob", displayName: "bob", role: "manager")])
            #expect(try decode(AdminTeamList.self, try await alice.get("/api/v1/admin/teams")).teams == [cuba])

            let taken = try await alice.send(.post, "/api/v1/admin/teams", #"{"name":"CUBA DESK","manager":"alice"}"#)
            #expect(taken.status == .conflict && problemCode(taken) == "TEAM_EXISTS")
            let nobody = try await alice.send(.post, "/api/v1/admin/teams", #"{"name":"Berlin Desk","manager":"grace"}"#)
            #expect(nobody.status == .badRequest && problemCode(nobody) == "INVALID_FIELD")
            #expect(String(buffer: nobody.body).contains("There is no account named grace"))
            #expect(problemCode(try await alice.send(.post, "/api/v1/admin/teams", #"{"name":"Berlin Desk","manager":"\#(cuba.id)"}"#))
                    == "INVALID_FIELD", "no team manages a team")
            #expect(problemCode(try await alice.send(.post, "/api/v1/admin/teams", #"{"name":"Berlin Desk"}"#)) == "INVALID_FIELD")
            #expect(try fixture.store.account("grace") == nil && fixture.store.teams().count == 1)

            let renamed = try decode(AdminTeam.self, try await alice.send(.patch, "/api/v1/admin/teams/\(cuba.id)", #"{"name":"Havana Desk"}"#))
            #expect(renamed.id == cuba.id && renamed.name == "Havana Desk" && renamed.members == cuba.members)
            _ = try await alice.send(.post, "/api/v1/admin/teams", #"{"name":"Berlin Desk","manager":"alice"}"#)
            #expect(problemCode(try await alice.send(.patch, "/api/v1/admin/teams/\(cuba.id)", #"{"name":"berlin desk"}"#)) == "TEAM_EXISTS")

            // What it holds, counted, then changed, then confirmed.
            _ = try fixture.store.createTag(named: "Sugar", for: cuba.id, at: Self.now)
            let counted = try decode(ResearchHoldings.self, try await alice.get("/api/v1/admin/teams/\(cuba.id)/research"))
            #expect(counted.userId == cuba.id && counted.total == 1 && counted.holdings.last?.type == "RecordVersion")
            _ = try fixture.store.createTag(named: "Tobacco", for: cuba.id, at: Self.now)
            let stale = try await alice.send(.delete, "/api/v1/admin/teams/\(cuba.id)", Self.confirmation(counted))
            #expect(stale.status == .conflict && problemCode(stale) == "RESEARCH_CHANGED")
            #expect(try fixture.store.team(cuba.id) != nil, "nothing deleted")
            let recounted = try decode(ResearchHoldings.self, try await alice.get("/api/v1/admin/teams/\(cuba.id)/research"))
            let deleted = try await alice.send(.delete, "/api/v1/admin/teams/\(cuba.id)", Self.confirmation(recounted))
            #expect(deleted.status == .ok)
            #expect(try decode(ResearchHoldings.self, deleted) == recounted)
            #expect(try decode(AdminTeamList.self, try await alice.get("/api/v1/admin/teams")).teams.map(\.name) == ["Berlin Desk"])
            #expect(try fixture.store.user(cuba.id) == nil && fixture.store.tags(of: cuba.id).isEmpty)
            #expect(try fixture.store.account("bob") != nil, "its manager stays")

            for path in ["/api/v1/admin/teams/\(cuba.id)", "/api/v1/admin/teams/bob", "/api/v1/admin/teams/\(Self.unused)"] {
                #expect(problemCode(try await alice.send(.patch, path, #"{"name":"Again"}"#)) == "TEAM_NOT_FOUND", "\(path)")
                #expect(problemCode(try await alice.get("\(path)/research")) == "TEAM_NOT_FOUND", "\(path)")
                #expect(problemCode(try await alice.send(.delete, path, #"{"expected":{}}"#)) == "TEAM_NOT_FOUND", "\(path)")
            }
        }
    }

    /// An admin, in no team, names another manager of one (PLAN's S39c), a member given the role or someone who joins with
    /// it, beside those it has, as when none of them can act: who can then take out the one who can't. A name of no
    /// account, a team's and an id of no team are refused, and no one is made.
    @Test func anAdminNamesAnotherManager() async throws {
        let fixture = try await LocalAccountTests.fixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            var alice = AccountBrowser(client: client)
            try await alice.signIn("alice", Self.password)
            let made = try decode(AdminTeam.self, try await alice.send(.post, "/api/v1/admin/teams", #"{"name":"Cuba Desk","manager":"alice"}"#))
            let path = "/api/v1/admin/teams/\(made.id)/managers"
            // alice, the team's one manager, steps out of it once bob is one: an admin alone, with no role in the team.
            let named = try await alice.send(.post, path, #"{"manager":" bob "}"#)
            #expect(named.status == .ok && named.headers[.cacheControl] == "no-store", "\(String(buffer: named.body))")
            #expect(try decode(AdminTeam.self, named).members == [AdminTeamMember(id: "alice", displayName: "Alice Liddell", role: "manager"),
                                                                  AdminTeamMember(id: "bob", displayName: "bob", role: "manager")])
            #expect(try await alice.send(.post, "/api/v1/spaces/\(made.id)/leave").status == .noContent)

            // bob is disabled, so no one can act for the team; owner, a member who could only read it, is made a manager, and
            // can act for it once they have a password too. The list says who can't sign in.
            func listed(_ answer: TestResponse) throws -> [String] {
                try decode(AdminTeam.self, answer).members.map { "\($0.id) \($0.role)\($0.cannotSignIn == true ? ", can't sign in" : "")" }
            }
            #expect(try await alice.send(.patch, "/api/v1/admin/users/bob", #"{"disabled":true}"#).status == .ok)
            try fixture.store.setMember("owner", role: .viewer, in: made.id, makingPerson: false, at: Self.now)
            #expect(try listed(try await alice.send(.post, path, #"{"manager":"owner"}"#)) == ["bob manager, can't sign in", "owner manager, can't sign in"])
            try fixture.store.setPasswordHash("h", of: "owner")
            #expect(try listed(try await alice.send(.post, path, #"{"manager":"owner"}"#)) == ["bob manager, can't sign in", "owner manager"])
            try fixture.store.removeMember("bob", from: made.id)

            for (body, said) in [(#"{"manager":"grace"}"#, "There is no account named grace: make it in Administration ▸ Users first."),
                                 (#"{"manager":"\#(made.id)"}"#, "the form of a team's id"), (#"{"manager":" "}"#, "A name cannot be empty.")] {
                let refused = try await alice.send(.post, path, body)
                #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD", "\(body)")
                #expect(try decode(APIProblem.Body.self, refused).detail.contains(said), "\(body): \(String(buffer: refused.body))")
            }
            #expect(problemCode(try await alice.send(.post, path, #"{"manager":"bob","role":"viewer"}"#)) == "UNKNOWN_FIELD")
            for team in [Self.unused, "bob"] {
                let absent = try await alice.send(.post, "/api/v1/admin/teams/\(team)/managers", #"{"manager":"bob"}"#)
                #expect(absent.status == .notFound && problemCode(absent) == "TEAM_NOT_FOUND", "\(team)")
            }
            #expect(try fixture.store.team(made.id)?.members.map(\.id) == ["owner"] && fixture.store.user("grace") == nil)
        }
    }

    /// Behind a proxy, a first manager the server doesn't hold yet is made a user, as their first sign-in would make
    /// them, and signs in to find themselves the manager; with no sign-in there is no team to make.
    @Test func behindAProxyAFirstManagerIsMadeAndWithNoSignInThereAreNoTeams() async throws {
        let fixture = try await UserDataFixture(auth: .header, trustedProxies: SignInTests.loopback, adminUsers: ["root@example.org"])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.live) { client in
            let root = Browser(client: client, user: "root@example.org")
            let made = try await root.send(.post, "/api/v1/admin/teams", #"{"name":"Cuba Desk","manager":"grace@example.org"}"#)
            #expect(made.status == .created, "\(String(buffer: made.body))")
            let team = try decode(AdminTeam.self, made)
            #expect(team.members == [AdminTeamMember(id: "grace@example.org", displayName: "grace@example.org", role: "manager")])
            #expect(try fixture.store.account("grace@example.org")?.passwordHash == nil)
            let grace = try await Browser(client: client, user: "grace@example.org").me()
            #expect(grace.userId == "grace@example.org" && grace.roles == [.reader])
            #expect(try fixture.store.role(of: "grace@example.org", in: team.id) == .manager)
            #expect(problemCode(try await root.send(.post, "/api/v1/admin/teams", #"{"name":"Berlin Desk","manager":"\#(Self.unused)"}"#))
                    == "INVALID_FIELD", "a name of a team's id's form is no one to make")
            // And another manager, who hasn't signed in yet either (S39c).
            let another = try await root.send(.post, "/api/v1/admin/teams/\(team.id)/managers", #"{"manager":"ada@example.org"}"#)
            #expect(try decode(AdminTeam.self, another).members.map { "\($0.id) \($0.role)" } == ["ada@example.org manager", "grace@example.org manager"])
            #expect(try fixture.store.account("ada@example.org")?.role == .reader)
        }

        let none = try await UserDataFixture()
        defer { withExtendedLifetime(none) {} }
        try await none.app.test(.router) { client in
            let owner = Browser(client: client)
            #expect(try decode(AdminTeamList.self, try await owner.get("/api/v1/admin/teams")) == AdminTeamList(auth: "none", teams: []))
            let refused = try await owner.send(.post, "/api/v1/admin/teams", #"{"name":"Cuba Desk","manager":"owner"}"#)
            #expect(refused.status == .conflict && problemCode(refused) == "TEAMS_NEED_SIGN_IN")
        }
        #expect(try none.store.teams().isEmpty)
    }

    /// A person sets the name they show, which the answer and their next request carry at once, behind a proxy whose
    /// users the server holds and with accounts, whose sessions it holds; a name the server doesn't take is refused, and
    /// a server that keeps no user data keeps none.
    @Test func aPersonSetsTheNameTheyShow() async throws {
        let proxied = try await UserDataFixture(auth: .header, trustedProxies: SignInTests.loopback)
        defer { withExtendedLifetime(proxied) {} }
        try await proxied.app.test(.live) { client in
            let erin = Browser(client: client, user: "erin@example.org")
            #expect(try await erin.me().displayName == "erin@example.org")
            let set = try await erin.send(.patch, "/api/v1/me", #"{"displayName":"  Erin Ames "}"#)
            #expect(set.status == .ok && set.headers[.cacheControl] == "no-store")
            #expect(try decode(Me.self, set).displayName == "Erin Ames")
            #expect(try await erin.me().displayName == "Erin Ames", "the next request carries it")
            #expect(problemCode(try await erin.send(.patch, "/api/v1/me", #"{"displayName":"   "}"#)) == "INVALID_FIELD")
            #expect(problemCode(try await erin.send(.patch, "/api/v1/me", #"{"displayName":"Erin","role":"admin"}"#)) == "UNKNOWN_FIELD")
            #expect(problemCode(try await erin.send(.patch, "/api/v1/me", #"{"displayName":"Erin"}"#, token: "0")) == "CSRF_TOKEN_INVALID")
        }
        #expect(try proxied.store.user("erin@example.org")?.displayName == "Erin Ames")

        let local = try await LocalAccountTests.fixture()
        defer { withExtendedLifetime(local) {} }
        try await local.app.test(.router) { client in
            var bob = AccountBrowser(client: client)
            try await bob.signIn("bob", Self.password)
            #expect(try decode(Me.self, try await bob.send(.patch, "/api/v1/me", #"{"displayName":"Bob Cratchit"}"#)).displayName == "Bob Cratchit")
            #expect(try await bob.me().displayName == "Bob Cratchit", "the session the server holds carries it")
        }
        #expect(try local.store.account("bob")?.displayName == "Bob Cratchit")

        let off = try await UserDataFixture(userData: false)
        defer { withExtendedLifetime(off) {} }
        try await off.app.test(.router) { client in
            let refused = try await Browser(client: client).send(.patch, "/api/v1/me", #"{"displayName":"Owner"}"#)
            #expect(problemCode(refused) == "USER_DATA_OFF")
        }
    }

    /// Once an export is about to be served, every team's projects get their leads with everyone's, a disabled person's
    /// aside.
    @Test func aTeamsProjectsGetLeadsWithEveryonesWhenAnExportIsServed() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let store = fixture.store
        try store.addAccount("bob", displayName: "bob", role: .reader, passwordHash: "h", at: Self.now)
        try store.addAccount("carol", displayName: "carol", role: .reader, passwordHash: "h", at: Self.now)
        let team = try store.makeTeam(named: "Cuba Desk", manager: "bob", makingManager: false, at: Self.now).id
        // Each project's seed is d1, which a note filed under it is on.
        for (user, project, note) in [(team, "5F000000-0000-4000-8000-000000000001", "5F000000-0000-4000-8000-000000000011"),
                                      ("carol", "5F000000-0000-4000-8000-000000000002", "5F000000-0000-4000-8000-000000000012")] {
            try fixture.rows.addProject(project, user: user, name: "Grain")
            try fixture.rows.addNote(note, user: user, documentId: "d1", projectIds: [project])
        }
        try store.setDisabled(true, of: "carol", at: Self.now)
        let provider = ServedIndexProvider(state: fixture.server.state, resources: fixture.server.resources,
                                           volumesDirectory: await fixture.server.reader.volumesDirectory,
                                           userStore: fixture.services.store.searchDatabase)
        let leads = ProjectLeadsQueue(store: fixture.services.store, jobs: fixture.jobs, provider: provider, resources: fixture.server.resources,
                                      now: fixture.services.now)
        await leads.refreshAfterImport(of: nil)
        await fixture.jobs.waitUntilIdle()
        let jobs = await fixture.jobs.jobs().filter { $0.kind == .projectLeads }
        #expect(jobs.count == 1 && jobs.first?.subject == "Every project" && jobs.first?.state == .succeeded, "\(jobs)")
        #expect(jobs.first?.progress == "Found the leads of 1 project", "the team's, and not the disabled person's")
        #expect(await leads.latestJob("5F000000-0000-4000-8000-000000000001", of: SpaceID(id: team))?.id == jobs.first?.id)
        #expect(await leads.latestJob("5F000000-0000-4000-8000-000000000002", of: SpaceID(id: "carol")) == nil)
    }

    /// A corrected document a team's research is on waits for the team's review, once, which any of its editors makes in
    /// its space: a member's review of their own is not the team's. A team none of whose editors can act holds nothing up.
    @Test func aCorrectedDocumentWaitsForTheTeamsReview() async throws {
        let users = try await UserDataFixture()
        defer { withExtendedLifetime(users) {} }
        let store = users.store
        try store.addAccount("bob", displayName: "bob", role: .reader, passwordHash: "h", at: Self.now)
        try store.addAccount("carol", displayName: "carol", role: .reader, passwordHash: "h", at: Self.now)
        let team = try store.makeTeam(named: "Cuba Desk", manager: "bob", makingManager: false, at: Self.now).id
        let idle = try store.makeTeam(named: "Berlin Desk", manager: "carol", makingManager: false, at: Self.now).id
        let document = DocumentKey(volumeId: "frus1961-63v06", documentId: "d2")
        for space in [team, idle] {
            _ = try store.createHighlight(in: document, start: 0, end: 5, colorTag: "yellow", selectedText: "words",
                                          renderingVersion: "0000000000000001", for: space, at: Self.now)
        }
        // The Berlin Desk's one manager is disabled, so no one can review for it.
        try store.setDisabled(true, of: "carol", at: Self.now)
        _ = try store.recordDocumentReview(of: document, contentHash: "c1", changeKind: "body", for: "bob", at: Self.now)
        #expect(try await ReviewRoutes.settledReviews(store: store).isEmpty, "bob's own review is not the team's")
        _ = try store.recordDocumentReview(of: document, contentHash: "c1", changeKind: "body", for: team, at: Self.now)
        #expect(try await ReviewRoutes.settledReviews(store: store)
                == [AnnotationReviewData(annotationType: "document", volumeId: "frus1961-63v06", documentId: "d2", contentHash: "c1", changeKind: "body")])
        let (concerned, annotated) = try await ReviewRoutes.annotators(store: store)
        #expect(concerned == ["frus1961-63v06/d2": [team]] && annotated == ["frus1961-63v06/d2"])
    }
}
