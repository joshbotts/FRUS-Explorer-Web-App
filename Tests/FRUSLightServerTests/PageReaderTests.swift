// A page held to the person it is read by (S39a's follow-up; SPEC, Local accounts). A browser has one session, which each of
// its tabs sends, so someone may sign in, in one tab, while another person's page is still open in the next. Where people sign
// in, with an account or through a proxy, a request that names its page's reader in X-FRUS-Reader acts for them or for no one:
// signed in as anyone else it is refused, READER_CHANGED, on every route of the census that acts for someone, before its token
// is looked at and before anything is read or written. One that names no reader acts for whoever is signed in, and a server
// with no sign-in, which has one reader, passes the header over. A sign-out that names someone ends their session or none.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct PageReaderTests {
    /// A request the browser app makes, from the page of the reader `page` names, as the header has it: signed in by `signedIn`'s
    /// headers, a change with `token`.
    static func ask(_ client: any TestClientProtocol, _ method: HTTPRequest.Method, _ path: String, _ json: String? = nil,
                    signedIn: HTTPFields, from page: String?, token: String? = nil, space: String? = nil) async throws -> TestResponse {
        var headers = signedIn
        headers[.origin] = "http://localhost:8080"
        if let page { headers[PageReaderResolver.header] = page }
        if let token { headers[CSRFTokens.header] = token }
        if let space { headers[SpaceGuard.header] = space }
        if json != nil { headers[.contentType] = "application/json" }
        return try await client.execute(uri: path, method: method, headers: headers, body: json.map { ByteBuffer(string: $0) })
    }

    static func refused(_ response: TestResponse) -> Bool {
        response.status == .forbidden && problemCode(response) == "READER_CHANGED"
    }

    /// Behind a proxy: Alice's page acts for no one once the proxy names Bob, whose tags it neither reads nor adds to, with her
    /// token or with his; and for her once it names her again. The header is the reader's id, percent-encoded, told apart by its
    /// bytes, so that a name in any script is taken and one written otherwise, or not decoded, is not.
    @Test func behindAProxyAPageActsForItsReaderAlone() async throws {
        let fixture = try await UserDataFixture(auth: .header, trustedProxies: SignInTests.loopback)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.live) { client in
            func ask(_ method: HTTPRequest.Method, _ path: String, _ json: String? = nil, as user: String?, from page: String?,
                     token: String? = nil) async throws -> TestResponse {
                try await Self.ask(client, method, path, json, signedIn: user.map { [Browser.userHeader: $0] } ?? [:], from: page, token: token)
            }
            func me(_ user: String) async throws -> Me { try await Browser(client: client, user: user).me() }
            let (alice, bob) = (try await me("alice"), try await me("bob"))
            let tag = #"{"name": "Berlin"}"#

            #expect(try decode(Me.self, try await ask(.get, "/api/v1/me", as: "alice", from: "alice")) == alice)
            #expect(try await ask(.post, "/api/v1/me/tags", tag, as: "alice", from: "alice", token: alice.csrfToken).status == .created)

            // The proxy names Bob now.
            for path in ["/api/v1/me", "/api/v1/me/tags", "/api/v1/me/export"] {
                let read = try await ask(.get, path, as: "bob", from: "alice")
                #expect(Self.refused(read) && read.headers[.cacheControl] == "no-store", "\(path)")
            }
            for token in [alice.csrfToken, bob.csrfToken] {
                #expect(Self.refused(try await ask(.post, "/api/v1/me/tags", #"{"name": "Wall"}"#, as: "bob", from: "alice", token: token)))
            }
            #expect(try fixture.store.tags(of: "bob").isEmpty && fixture.store.tags(of: "alice").map(\.name) == ["Berlin"])
            #expect(try await ask(.get, "/api/v1/volumes?limit=1", as: "bob", from: "alice").status == .ok, "the corpus is everyone's")

            // A page of his own is his, and one that names no one acts for whoever is signed in.
            #expect(try await ask(.post, "/api/v1/me/tags", tag, as: "bob", from: "bob", token: bob.csrfToken).status == .created)
            #expect(try decode(TagList.self, try await ask(.get, "/api/v1/me/tags", as: "bob", from: nil)).total == 1)
            // Alice again, and no one.
            #expect(try decode(TagList.self, try await ask(.get, "/api/v1/me/tags", as: "alice", from: "alice")).total == 1)
            #expect(problemCode(try await ask(.get, "/api/v1/me/tags", as: nil, from: "alice")) == "NOT_SIGNED_IN")

            for (user, named) in [("José Martí", "Jos%C3%A9%20Mart%C3%AD"), ("100% certain", "100%25%20certain"), ("root@example.org", "root%40example.org")] {
                #expect(try decode(Me.self, try await ask(.get, "/api/v1/me", as: user, from: named)).userId == user)
            }
            // The letter and its accent apart, which Swift's == calls the same; an encoding that isn't one; and nothing.
            for named in ["Jose%CC%81%20Marti%CC%81", "Jos%C3%A9%20Mart%C3", "%", ""] {
                #expect(Self.refused(try await ask(.get, "/api/v1/me", as: "José Martí", from: named)), "\(named)")
            }
            var twice: HTTPFields = [Browser.userHeader: "alice"]
            twice.append(HTTPFields.Element(name: PageReaderResolver.header, value: "alice"))
            twice.append(HTTPFields.Element(name: PageReaderResolver.header, value: "bob"))
            #expect(Self.refused(try await client.execute(uri: "/api/v1/me", method: .get, headers: twice)))
        }
    }

    /// With accounts: Bob signs in, in another tab, at the browser Alice's page is open in, and what she wrote on it isn't saved
    /// as his, nor his records shown there; signed in again, she goes on.
    @Test func withAccountsAPageActsForItsReaderAlone() async throws {
        let fixture = try await LocalAccountTests.fixture(volumes: ["frus1961-63v06"])
        defer { withExtendedLifetime(fixture) {} }
        let notes = "/api/v1/me/volumes/frus1961-63v06/documents/d1/notes"
        try await fixture.app.test(.router) { client async throws in
            var browser = AccountBrowser(client: client)
            try await browser.signIn("alice", LocalAccountTests.password)
            let alice = try await browser.me()
            func save(_ text: String, _ browser: AccountBrowser, token: String) async throws -> TestResponse {
                try await Self.ask(client, .post, notes, NoteJSON(bodyText: text).json, signedIn: browser.headers, from: "alice", token: token)
            }
            #expect(try await save("Alice's first.", browser, token: alice.csrfToken).status == .created)

            try await browser.signIn("bob", LocalAccountTests.password)
            let bob = try await browser.me()
            #expect(bob.userId == "bob")
            for token in [alice.csrfToken, bob.csrfToken] {
                #expect(Self.refused(try await save("Alice's second.", browser, token: token)))
            }
            #expect(Self.refused(try await Self.ask(client, .get, "/api/v1/me", signedIn: browser.headers, from: "alice")))
            #expect(Self.refused(try await Self.ask(client, .get, "/api/v1/me/notes", signedIn: browser.headers, from: "alice")))
            // Whether anyone is signed in, and who, her page may still ask, naming no one.
            #expect(try await browser.session().signedIn)

            #expect(try await browser.signOut().status == .noContent)
            #expect(problemCode(try await save("Alice's second.", browser, token: alice.csrfToken)) == "NOT_SIGNED_IN")
            try await browser.signIn("alice", LocalAccountTests.password)
            #expect(try await save("Alice's second.", browser, token: alice.csrfToken).status == .created)
        }
        #expect(try fixture.store.notes(for: "bob").isEmpty)
        #expect(Set(try fixture.store.notes(for: "alice").map(\.bodyText)) == ["Alice's first.", "Alice's second."])
    }

    /// Alice presses Sign Out, which waits for what is being saved, and Bob signs in meanwhile, in another tab: his session is not
    /// hers to end. One that says who pressed it ends theirs, and clears the cookie of a session that has ended already.
    @Test func aSignOutEndsNoSessionButWhoseItNames() async throws {
        let fixture = try await LocalAccountTests.fixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client async throws in
            var browser = AccountBrowser(client: client)
            func signOut(_ named: String?) async throws -> TestResponse {
                try await Self.ask(client, .post, "/api/v1/auth/sign-out", signedIn: browser.headers, from: named)
            }
            try await browser.signIn("bob", LocalAccountTests.password)
            let refused = try await signOut("alice")
            #expect(Self.refused(refused) && refused.headers[.setCookie] == nil)
            #expect(try await browser.session().signedIn)
            #expect(try await browser.me().userId == "bob")
            for named in ["bob", nil] {
                let ended = try await signOut(named)
                #expect(ended.status == .noContent && ended.headers[.setCookie]?.contains("Max-Age=0") == true)
                #expect(try await !browser.session().signedIn)
                #expect(try await signOut("alice").status == .noContent, "there is no one to end the session of")
                try await browser.signIn("bob", LocalAccountTests.password)
            }
        }
    }

    /// A server with no sign-in has one reader, whom no one takes the place of: whatever the header says, it answers as it did.
    @Test func withNoSignInTheHeaderIsPassedOver() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client async throws in
            let me = try await Browser(client: client).me()
            for page in ["owner", "alice", "%"] {
                #expect(try decode(Me.self, try await Self.ask(client, .get, "/api/v1/me", signedIn: [:], from: page)) == me)
                let made = try await Self.ask(client, .post, "/api/v1/me/tags", #"{"name": "Tag \#(page.count)"}"#, signedIn: [:], from: page,
                                              token: me.csrfToken)
                #expect(made.status == .created, "\(page)")
            }
        }
    }

    /// From Eli's page, Maren signed in since, or Nell, an admin, for what an admin alone may ask: every route of the census
    /// that acts for someone is refused, a public one that reads its reader's own words with them, in a team's space and in
    /// one's own, where it answers the same question from Maren's own page; and nothing of anyone's is changed. A route added
    /// later is held to it by its line in the census.
    @Test func noRouteActsForWhoeverHasSignedInSinceThePageWasOpened() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let everyone = CastFixture.cast.map(\.id) + [fixture.cuba, fixture.berlin]
        // With its encoder on, by the stand-in, a search by meaning asks who is reading too.
        let directory = try TemporaryDirectory()
        let encoder = try MeaningSearchTests.standIn(directory)
        let app = Application(router: buildRouter(state: fixture.server.state, resources: fixture.server.resources, reader: fixture.server.reader,
                                                  userData: fixture.services, encoder: encoder,
                                                  vectors: SemanticVectors(resources: fixture.server.resources.directory, shards: RepositoryFiles.semanticShards)))
        try await app.test(.router) { client in
            let values = try await SpaceCheckTests.berlinsRecords(fixture, client)
                .merging(["spaceId": fixture.cuba, "teamId": fixture.cuba, "userName": "eli", "file": "map.png", "region": "0"]) { first, _ in first }
            // Maren's own word, in a note of hers on a document the index holds, with a tag.
            let hers = try fixture.store.createTag(named: "A narwhal tag", for: "maren", at: CastFixture.now)
            try fixture.store.createNote(in: DocumentKey(volumeId: CastFixture.volume, documentId: "d1"), bodyText: "A narwhal cable.",
                                         richText: nil, projectIds: [], userTagIds: [hers.id], selectedSummaryIds: [],
                                         linkedHighlightId: nil, for: "maren", at: CastFixture.now)
            let before = try everyone.map(fixture.held)
            func ask(_ route: SpaceCensus.Route, _ path: String, space: String? = nil) async throws -> TestResponse {
                let person = route.asker == .admin || route.asker == .curator ? "nell" : "maren"
                return try await Self.ask(client, route.method, path, [.post, .put, .patch].contains(route.method) ? "{}" : nil,
                                          signedIn: [Browser.userHeader: person], from: "eli",
                                          token: fixture.services.tokens.token(for: person), space: space)
            }
            let actsForSomeone = SpaceCensus.everyRoute.filter { $0.asker != .anyone }
            let readsTheirWords = SpaceCensus.everyRoute.filter { $0.reads == .readersWords }
            #expect(actsForSomeone.count > 370 && readsTheirWords.count > 40)
            for route in actsForSomeone {
                let answer = try await ask(route, SpaceCheckTests.filled(route.path, values))
                #expect(Self.refused(answer), "\(route.method.rawValue) \(route.path): \(answer.status) \(String(buffer: answer.body).prefix(200))")
            }
            // A question whose answer is in Maren's own records, for each: a search for her word, or her tag's documents on Series Maps.
            let (word, tag) = ("keywords=narwhal", "scopeRecord=tag:\(hers.id)")
            let (map, series) = ("/api/v1/semantic/map", "/api/v1/semantic/series")
            let questions = [
                "/api/v1/chronology": "from=1961-01-01&to=1963-12-31",
                "/api/v1/search/facets": "\(word)&section=years",
                "/api/v1/search/facets/selection": "\(word)&section=volumes&include=\(CastFixture.volume)",
                "/api/v1/search/held": "within=keywords%3Dnarwhal",
                "/api/v1/search/within": "\(word)&within=keywords%3Dnarwhal",
                "\(map)/export": tag, "\(map)/frame": tag, "\(map)/lasso": tag, "\(map)/regions/{region}": tag,
                "\(map)/labels": "\(tag)&x=0&y=0&halfExtent=30000&width=900&height=600",
                "\(map)/pick": "\(tag)&x=0&y=0&tolerance=30000",
                "\(map)/plate": "\(tag)&x=0&y=0&halfExtent=30000",
                "\(map)/request": tag, "\(map)/scope": tag, "\(map)/scope/flags": tag,
                "\(map)/slice/pick": "\(tag)&from=frus1961-63v06&to=frus1969-76ve09p1&x=0&y=0&tolerance=10",
                "\(series)/graph": tag, "\(series)/graph/export": tag, "\(series)/graph/frame": tag, "\(series)/graph/scope": tag,
                "\(series)/graph/labels": "\(tag)&x=0&y=0&halfExtent=900&width=900&height=600&rows=&lines=&key=1,2,3,4",
                "\(series)/graph/pick": "\(tag)&x=0&y=0&tolerance=10",
                "\(series)/graph/plate": "\(tag)&x=0&y=0&halfExtent=900&viewHeight=600&rows=&lines=&key=1,2,3,4",
                "\(series)/timeline": tag, "\(series)/timeline/counts": tag, "\(series)/timeline/export": tag, "\(series)/timeline/plate": tag,
                "\(series)/timeline/day": "\(tag)&day=1961-01-21",
            ]
            for route in readsTheirWords {
                let (path, label) = (SpaceCheckTests.filled(route.path, values), "\(route.method.rawValue) \(route.path)")
                let team = try await ask(route, path, space: fixture.cuba)
                #expect(Self.refused(team), "\(label), in Cuba Desk: \(team.status)")
                SpaceCheckTests.expectUnkept(team, label)
                let question = questions[route.path] ?? (route.path.hasPrefix("/api/v1/search") ? word : "")
                let form = route.method == .post && route.path != "/api/v1/semantic/map/lasso"
                func own(from page: String) async throws -> TestResponse {
                    var headers: HTTPFields = [Browser.userHeader: "maren", PageReaderResolver.header: page]
                    if route.method == .post { headers[.contentType] = form ? "application/x-www-form-urlencoded" : "application/json" }
                    let uri = form || question.isEmpty ? path : "\(path)?\(question)"
                    let body = form ? question : route.method == .post ? #"{"polygon": [[-30000, -30000], [30000, -30000], [30000, 30000]]}"# : nil
                    return try await client.execute(uri: uri, method: route.method, headers: headers, body: body.map { ByteBuffer(string: $0) })
                }
                let elis = try await own(from: "eli")
                #expect(Self.refused(elis), "\(label), in her own: \(elis.status) \(String(buffer: elis.body).prefix(200))")
                let answer = try await own(from: "maren")
                // There is no such job of hers.
                #expect(answer.status == .ok || problemCode(answer) == "JOB_NOT_FOUND", "\(label), hers: \(answer.status) \(String(buffer: answer.body).prefix(200))")
            }
            #expect(try everyone.map(fixture.held) == before, "no refusal changed anything")
        }
        await encoder.shutdown()
    }
}
