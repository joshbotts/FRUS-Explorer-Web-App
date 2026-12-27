// Check 14 (SPEC's checks; PLAN's S38c), one check for every space. The census (`SpaceCensus`) names every route the
// router registers, however the server is set up, and no route it doesn't, and a route it doesn't name answers nothing;
// every route a space keeps is asked, on every store `UserStoreKind.available` names, as each of a team's three roles, as
// a member of another team, as someone in no team and as no one, with the other team's records among what it is asked
// for, while each member keeps a record of every kind in their own space, under the same ids where an import made it;
// each public route that reads its reader's own words is asked so, naming the team in `X-FRUS-Space`; each route that
// reads the teams a person is in, several spaces at once (S40a), is asked as each of the cast, before and after someone is
// removed; each that copies out of one space into another, or to a teammate (S39b), is asked as each of the cast, from
// every space and to every other; and no answer in a team's space shows what one member read or searched there, after an
// import as before it.
//
// The cast, whose names are no one's, as the smoke test and the browser's tests have it: Maren manages Cuba Desk, where
// Eli edits and Vida views; Otis manages Berlin Desk; and Nell, the server's admin, is in no team.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Synchronization
import Testing

@testable import FRUSLightAPI

/// Who a request of the cast acts for: the account `X-Forwarded-User` names, with the roles it holds, as a session would
/// give them; and no one, for a request that names no account.
struct CastResolver: UserResolver {
    let store: RelationalUserStore

    func user(for request: Request, context: APIRequestContext) async throws -> RequestUser {
        let (store, name) = (store, request.headers[Browser.userHeader])
        let account = try await Blocking.run { try name.flatMap { try store.account($0) } }
        guard let account else {
            throw APIProblem(.forbidden, code: "NOT_SIGNED_IN", detail: "This request names no one of the cast.")
        }
        return RequestUser(id: account.id, displayName: account.displayName,
                           roles: account.role.held.compactMap { RequestUser.Role(rawValue: $0.rawValue) })
    }
}

/// A server with accounts, serving the synthetic export with frus1961-63v06's pages, over a store of the kind asked for,
/// whose requests act for the cast; and the cast's two teams.
struct CastFixture {
    static let now = UserDataFixture.now
    static let volume = "frus1961-63v06"
    /// The cast: each one's name, the name they show and their account's role.
    static let cast: [(id: String, name: String, role: AccountRole)] = [
        ("maren", "Maren", .curator), ("eli", "Eli", .reader), ("vida", "Vida", .reader), ("otis", "Otis", .reader),
        ("nell", "Nell", .admin),
    ]
    /// Cuba Desk's members, with their roles.
    static let members: [(id: String, role: TeamRole)] = [("maren", .manager), ("eli", .editor), ("vida", .viewer)]
    /// Someone outside Cuba Desk: a member of another team, and the server's admin, in no team.
    static let outsiders = ["otis", "nell"]
    /// A team's id that no team has.
    static let unused = "team-0c9b2a51-6f0e-4c8b-9d7a-3e2f1a0b9c8d"

    let server: ServerFixture
    let test: TestUserStore
    let services: UserDataServices
    let jobs: InProcessJobQueue
    /// Cuba Desk: Maren manages it, Eli edits and Vida views.
    let cuba: String
    /// Berlin Desk: Otis manages it.
    let berlin: String

    init(_ kind: UserStoreKind) async throws {
        server = try await servingSyntheticExport(volumes: [Self.volume])
        test = try await TestUserStore.open(kind)
        let store = test.store
        let configuration = ServerConfiguration(auth: .local, dataDirectory: server.files.root, publicURL: "http://localhost:8080",
                                                userData: true)
        jobs = try await InProcessJobQueue.open(store: store)
        let secrets = try SecretVault.open(store: store, keyFile: server.files.secretKey, named: false).vault
        services = UserDataServices(store: store, configuration: configuration, secrets: secrets, jobs: jobs,
                                    resolver: CastResolver(store: store), passwords: PasswordHasher(.leastCost), now: { Self.now })
        for person in Self.cast {
            try store.addAccount(person.id, displayName: person.name, role: person.role, passwordHash: "h", at: Self.now)
        }
        cuba = try store.makeTeam(named: "Cuba Desk", manager: "maren", makingManager: false, at: Self.now).id
        try store.setMember("eli", role: .editor, in: cuba, makingPerson: false, at: Self.now)
        try store.setMember("vida", role: .viewer, in: cuba, makingPerson: false, at: Self.now)
        berlin = try store.makeTeam(named: "Berlin Desk", manager: "otis", makingManager: false, at: Self.now).id
    }

    var store: RelationalUserStore { test.store }

    var router: Router<APIRequestContext> {
        buildRouter(state: server.state, resources: server.resources, reader: server.reader, userData: services)
    }

    var app: some ApplicationProtocol { Application(router: router) }

    /// Asks `path` as `person`, or as no one for nil, as the browser app asks: from its page, with the person's token on a
    /// change, `body` as its body or `{}` for one that takes one, `space`, if any, in `X-FRUS-Space`, and `version`, if
    /// any, in `X-FRUS-Record-Version` (S38d).
    func ask(_ client: any TestClientProtocol, _ person: String?, _ method: HTTPRequest.Method, _ path: String,
             _ body: String? = nil, space: String? = nil, version: String? = nil) async throws -> TestResponse {
        var headers: HTTPFields = [.origin: "http://localhost:8080"]
        if let person {
            headers[Browser.userHeader] = person
            headers[CSRFTokens.header] = services.tokens.token(for: person)
        }
        if let space { headers[SpaceGuard.header] = space }
        if let version { headers[RecordVersions.header] = version }
        let sent = body ?? ([.post, .put, .patch].contains(method) ? "{}" : nil)
        if sent != nil { headers[.contentType] = "application/json" }
        return try await client.execute(uri: path, method: method, headers: headers, body: sent.map { ByteBuffer(string: $0) })
    }

    /// What `space` holds, as its export gives it, and its members: what no refused request may change.
    func held(_ space: String) throws -> String {
        let options = ResearchExport.Options(includeGeneratedSummaries: true, includingInstanceWide: false, exportedAt: Self.now)
        let file = try ResearchExport.file(from: store, for: space, options)
        return String(decoding: file, as: UTF8.self) + "\n\(String(describing: try store.team(space)))"
    }
}

/// Counts the runs of a route's handler.
final class Runs: Sendable {
    private let count = Mutex(0)
    var value: Int { count.withLock { $0 } }
    func add() { count.withLock { $0 += 1 } }
}

@Suite struct SpaceCheckTests {
    /// Berlin Desk's word, in every record of its own: no answer in Cuba Desk's space may hold it.
    static let berlinsWord = "zebracorn"
    /// The word of Eli's own records, in their own space: no answer in a team's space may hold it.
    static let elisWord = "okapi"
    /// Each of Cuba Desk's members' own word, in their own space's records.
    static let ownWords = ["maren": "narwhal", "eli": elisWord, "vida": "axolotl"]
    /// The guard's own answers, which a route answers a member it lets through with none of.
    static let guardCodes: Set<String> = ["SPACE_NOT_FOUND", "ROLE_REQUIRED", "NOT_SIGNED_IN", "ROUTE_NOT_IN_CENSUS",
                                         "CSRF_TOKEN_INVALID", "ORIGIN_NOT_ALLOWED", "HOST_NOT_ALLOWED", "USER_DATA_OFF",
                                         "UNSUPPORTED_MEDIA_TYPE"]

    static func described(_ routes: [SpaceCensus.Route]) -> [String] {
        routes.map { "\($0.method.rawValue) \($0.path)" }
    }

    /// The census, every route at its whole path.
    static var census: Set<String> { Set(described(SpaceCensus.everyRoute)) }

    /// `path` with each of its parameters given its value in `values`.
    static func filled(_ path: String, _ values: [String: String], sourceLocation: SourceLocation = #_sourceLocation) -> String {
        var filled = path
        for (name, value) in values { filled = filled.replacingOccurrences(of: "{\(name)}", with: value) }
        #expect(!filled.contains("{"), "\(path): a parameter with no value", sourceLocation: sourceLocation)
        return filled
    }

    /// The census against the router, both ways: every route a router registers, with no user store, with user data under
    /// each `FRUS_AUTH`, and with it off, is one the census names, at its method and path, and every route it names is one
    /// of them, each once.
    @Test func theCensusNamesEveryRouteTheRouterRegistersAndNoOther() async throws {
        let server = try await servingSyntheticExport()
        var fixtures: [UserDataFixture] = []
        for (auth, userData) in [(ServerConfiguration.Auth.none, true), (.header, true), (.local, true), (.local, false)] {
            fixtures.append(try await UserDataFixture(userData: userData, auth: auth, trustedProxies: SignInTests.loopback))
        }
        defer { withExtendedLifetime(fixtures) {} }
        let routers = [buildRouter(state: server.state, resources: server.resources, reader: server.reader)]
            + fixtures.map { buildRouter(state: $0.server.state, resources: $0.server.resources, reader: $0.server.reader,
                                         userData: $0.services) }
        var registered: Set<String> = []
        for router in routers {
            let routes = Set(router.routes.map(\.description))
            #expect(routes.subtracting(Self.census).isEmpty, "registered, and not in the census: \(routes.subtracting(Self.census).sorted())")
            registered.formUnion(routes)
        }
        #expect(Self.census.subtracting(registered).isEmpty, "in the census, and registered by no router: \(Self.census.subtracting(registered).sorted())")
        #expect(SpaceCensus.everyRoute.count == Self.census.count, "each route once")
        #expect(registered.count > 340)

        // Each table's routes are asked by whom it says: a space's by its members, a person's by themselves or, for the
        // index's corrections, a curator, and only the server's public routes read their reader's own words.
        for route in SpaceCensus.space + SpaceCensus.team {
            guard case .member = route.asker else { Issue.record("\(route.path): asked by a member"); continue }
            #expect([.space, .spaceAndPerson, .twoSpaces, .corpus].contains(route.reads), "\(route.path)")
        }
        for route in SpaceCensus.person {
            #expect(route.asker == .signedIn || (route.asker == .curator && route.reads == .index), "\(route.path)")
        }
        for route in SpaceCensus.server where route.reads == .readersWords {
            #expect(route.asker == .anyone && !route.path.hasPrefix("/api/v1/me"), "\(route.path)")
        }
        for route in SpaceCensus.server where route.path.hasPrefix("/api/v1/admin/") {
            #expect(route.asker == .admin, "\(route.path)")
        }
    }

    /// The browser app's half (S39a): from a team's page it asks /api/v1/me for what the census says is the person's own, and
    /// for that alone, the team's routes for all else; and it names the team in the guard's own header, to every public
    /// route but those with guards of their own. Its lists are in one file, web/src/api/base.ts, which this reads.
    @Test func theBrowserAsksForThePersonsOwnWhatTheCensusSaysIs() throws {
        let file = RepositoryFiles.root.appendingPathComponent("web/src/api/base.ts")
        let source = try String(contentsOf: file, encoding: .utf8)
        let list = try #require(source.firstMatch(of: /export const personal = \[\n(?<paths>(?:  '[^']*',\n)+)\] as const;/))
        let paths = list.output.paths.split(separator: "\n").map { String($0.dropFirst(3).dropLast(2)) }
        let persons = Set(SpaceCensus.person.map(\.path)), spaces = Set(SpaceCensus.space.map(\.path))
        #expect(Set(paths) == persons)
        #expect(paths.count == Set(paths).count && paths == paths.sorted(), "each once, in order")
        #expect(persons.isDisjoint(with: spaces), "no path is the person's and the space's, whichever the browser asks")

        let header = try #require(source.firstMatch(of: /export const spaceHeader = '(?<name>[^']+)';/))
        #expect(HTTPFields.Element.Name(String(header.output.name)) == SpaceGuard.header)
        let headerless = try #require(source.firstMatch(of: /const headerless = \/\^\\\/api\\\/v1\\\/\(\?:(?<roots>[a-z|]+)\)/))
        let roots = headerless.output.roots.split(separator: "|").map { "/api/v1/" + $0 }
        #expect(Set(roots) == Set(SpaceHeaderGuard.ownGuards))
    }

    /// What a screen offers by the reader's role in a team (S39c): the changes a viewer may send, and what a manager alone may
    /// ask, each listed in web/src/api/roles.ts, are the census's, both ways. Every other change is an editor's, which the
    /// browser app's types keep from a screen that hasn't asked whether its reader may: so a new route a viewer may change
    /// something by, or a manager's, belongs in one of the two lists, and one in neither is offered to no viewer.
    @Test func theBrowserOffersWhatTheCensusLetsEachRoleDo() throws {
        let source = try String(contentsOf: RepositoryFiles.root.appendingPathComponent("web/src/api/roles.ts"), encoding: .utf8)
        func listed(_ name: String) throws -> [String] {
            let start = try #require(source.range(of: "export const \(name) = [\n"), "\(name)")
            let end = try #require(source.range(of: "] as const;", range: start.upperBound..<source.endIndex), "\(name)")
            return try source[start.upperBound..<end.lowerBound].split(separator: "\n").map { line in
                String(try #require(line.wholeMatch(of: #/  '([^']+)',/#), "\(name): \(line)").output.1)
            }
        }
        func expected(_ belongs: (SpaceCensus.Route) -> Bool) -> [String] {
            (SpaceCensus.space + SpaceCensus.team).filter(belongs).sorted { ($0.path, $0.method.rawValue) < ($1.path, $1.method.rawValue) }
                .map { "\($0.method.rawValue) \($0.path)" }
        }
        #expect(try listed("viewersChanges") == expected { $0.asker == .member(.viewer) && $0.method != .get })
        #expect(try listed("managersRoutes") == expected { $0.asker == .member(.manager) })
    }

    /// A route registered with no line in the census answers nothing, under the guard of a space's routes and under the
    /// header's, and its handler never runs; without the header, a public route reads no space, as before.
    @Test func aRouteTheCensusDoesntNameAnswersNothing() async throws {
        let fixture = try await CastFixture(.sqlite)
        let router = fixture.router
        let runs = Runs()
        for group in SpaceGroups.groups(router, services: fixture.services) {
            group.get("uncounted") { _, _ in
                runs.add()
                return "ran"
            }
        }
        router.get("/api/v1/uncounted") { _, _ in
            runs.add()
            return "ran"
        }
        try await Application(router: router).test(.router) { client in
            for (path, space) in [("/api/v1/me/uncounted", nil), ("/api/v1/spaces/\(fixture.cuba)/uncounted", nil),
                                  ("/api/v1/uncounted", fixture.cuba)] {
                let response = try await fixture.ask(client, "maren", .get, path, space: space)
                #expect(response.status == .internalServerError && problemCode(response) == "ROUTE_NOT_IN_CENSUS", "\(path)")
            }
            #expect(runs.value == 0)
            #expect(try await fixture.ask(client, "maren", .get, "/api/v1/uncounted").status == .ok)
            #expect(runs.value == 1)
        }
    }

    /// Berlin Desk's records, made by Otis and each holding Berlin's word: what a route of Cuba Desk's space is asked for.
    static func berlinsRecords(_ fixture: CastFixture, _ client: any TestClientProtocol) async throws -> [String: String] {
        try await records(fixture, client, by: "otis", in: "/api/v1/spaces/\(fixture.berlin)", holding: berlinsWord)
    }

    /// A record of each kind a route's path names, made by `person` in the space at `root`, each holding `word`, with the
    /// corpus's ids, as the values of the census's parameters. Those an import makes keep the file's ids, the same in
    /// every space the file is imported into, so a route that read another space than the one it was asked in would
    /// find them by Berlin's ids.
    static func records(_ fixture: CastFixture, _ client: any TestClientProtocol, by person: String, in root: String,
                        holding word: String) async throws -> [String: String] {
        func made(_ path: String, _ body: String) async throws -> [String: Any] {
            let response = try await fixture.ask(client, person, .post, root + path, body)
            #expect(response.status == .created, "\(path): \(String(buffer: response.body))")
            return try #require(try JSONSerialization.jsonObject(with: Data(buffer: response.body)) as? [String: Any])
        }
        func id(_ object: [String: Any]) throws -> String { try #require(object["id"] as? String) }
        // A note, a tag, a highlight, two summaries, a prompt and a project, as an import into the team brings them.
        var file = try ImportRouteTests.export(noteText: "A \(word) note.")
        for (said, kind) in [("Cuba", "tag"), ("Bay of Pigs review", "project"), ("An AI summary.", "summary"),
                             ("A headnote.", "headnote"), ("Cold War brief", "prompt"), ("a text", "highlight")] {
            file = file.replacingOccurrences(of: "\"\(said)\"", with: "\"A \(word) \(kind)\"")
        }
        let queued = try await fixture.ask(client, person, .post, root + "/import", file)
        #expect(queued.status == .accepted, "\(String(buffer: queued.body))")
        let importId = try decode(ImportStatus.self, queued).id
        await fixture.jobs.waitUntilIdle()
        let imported = try decode(ImportStatus.self, try await fixture.ask(client, person, .get, "\(root)/import/\(importId)"))
        #expect(imported.state == .succeeded, "\(String(describing: imported.problem))")

        let collection = try id(try await made("/collections", #"{"name": "A \#(word) collection"}"#))
        let documents = try await fixture.ask(client, person, .post, "\(root)/collections/\(collection)/documents",
                                              try CollectionTests.documents(["d1"]))
        #expect(documents.status == .ok, "\(String(buffer: documents.body))")
        let saved = try await fixture.ask(client, person, .post, root + "/collection-templates",
                                          try CollectionTests.json(["name": "A \(word) template", "collection": collection]))
        #expect(saved.status == .created, "\(String(buffer: saved.body))")
        let template = try decode(CollectionTemplateSave.self, saved).template.id
        let search = try id(try await made("/saved-searches", #"{"name": "A \#(word) search", "search": "keywords=treaties"}"#))
        let scope = try id(try await made("/volume-scopes", #"{"name": "A \#(word) scope"}"#))
        let plan = try id(try await made("/visits", #"{"name": "A \#(word) visit"}"#))
        let corpus = try id(try await made("/working-corpora", #"{"name": "A \#(word) corpus", "search": "keywords=treaties", "reviewed": []}"#))
        let ids = ImportRouteTests.id
        return [
            "volumeId": CastFixture.volume, "documentId": "d1",
            "noteId": ids(1).uuidString, "tagId": ids(20).uuidString, "highlightId": ids(10).uuidString, "projectId": ids(40).uuidString,
            "summaryId": ids(70).uuidString, "importId": importId, "collectionId": collection, "templateId": template,
            "searchId": search, "scopeId": scope, "planId": plan, "corpusId": corpus,
            // Of no record anyone has.
            "entryId": UUID().uuidString, "tierId": UUID().uuidString, "leadId": UUID().uuidString, "jobId": UUID().uuidString,
            "name": "zotero", "correctionId": UUID().uuidString, "itemId": UUID().uuidString,
            // Of someone in no team of the cast's but the one these records are of, or in none.
            "memberId": person == "otis" ? "otis" : "nell",
        ]
    }

    /// Eli's own records, in their own space, each holding Eli's word.
    static func elisRecords(_ fixture: CastFixture) throws {
        let d1 = DocumentKey(volumeId: CastFixture.volume, documentId: "d1")
        let tag = try fixture.store.createTag(named: "An \(elisWord) tag", for: "eli", at: CastFixture.now)
        try fixture.store.createNote(in: d1, bodyText: "An \(elisWord) cable.", richText: nil, projectIds: [], userTagIds: [tag.id],
                                     selectedSummaryIds: [], linkedHighlightId: nil, for: "eli", at: CastFixture.now)
    }

    /// An answer no browser keeps (S39a): one that reads a space's records, or refuses to. A browser going back to a page
    /// hands it what it kept for the same address, which would be another space's, the header telling the two apart, or
    /// another person's.
    static func expectUnkept(_ response: TestResponse, _ label: String, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(response.headers[values: .cacheControl] == ["no-store"], "\(label): a browser may keep it", sourceLocation: sourceLocation)
    }

    /// What a route a member is let through answers: the route's own answer, never one of the guard's or a fault, and
    /// nothing of Berlin's or of any member's own, but the asker's own under /api/v1/me (`own`); and one no browser keeps.
    static func expectAnswered(_ response: TestResponse, _ label: String, own: String? = nil,
                               sourceLocation: SourceLocation = #_sourceLocation) {
        expectUnkept(response, label, sourceLocation: sourceLocation)
        let body = String(buffer: response.body)
        #expect(response.status != .internalServerError, "\(label): \(body)", sourceLocation: sourceLocation)
        #expect(!guardCodes.contains(problemCode(response) ?? ""), "\(label): \(body)", sourceLocation: sourceLocation)
        let others = [berlinsWord] + ownWords.filter { $0.key != own }.map(\.value)
        let shown = others.filter { body.contains($0) }
        #expect(shown.isEmpty, "\(label) shows \(shown): \(body.prefix(300))", sourceLocation: sourceLocation)
    }

    /// Every route of a space, under Cuba Desk's address and with Berlin Desk's records in its path, answers no one as
    /// someone not signed in; Otis and Nell, outside the team, as for a team that doesn't exist, in the same words; a
    /// member whose role is not the one the census gives it as needing that role; and changes nothing for any of them.
    /// A member whose role it is is answered by the route, with nothing of Berlin's or of any member's own, though each
    /// holds a record of each kind in their own space, those an import made under Berlin's ids; and Berlin holds what it
    /// held. Under /api/v1/me, every route answers its person, here Maren, with nothing of another space's.
    @Test(arguments: UserStoreKind.available) func everyRouteOfASpaceAnswersItsRolesAndNoOneElse(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, berlin, unused) = (fixture.cuba, fixture.berlin, CastFixture.unused)
        try await fixture.app.test(.router) { client in
            let values = try await Self.berlinsRecords(fixture, client)
            for (member, word) in Self.ownWords.sorted(by: { $0.key < $1.key }) {
                _ = try await Self.records(fixture, client, by: member, in: "/api/v1/me", holding: word)
            }
            let routes = SpaceCensus.space + SpaceCensus.team
            let (cubaHeld, berlinHeld) = (try fixture.held(cuba), try fixture.held(berlin))
            #expect(berlinHeld.contains(Self.berlinsWord))

            // First the refusals, which change nothing.
            for route in routes {
                guard case .member(let needed) = route.asker else { continue }
                let (method, path) = (route.method, Self.filled(route.path, values))
                let label = "\(method.rawValue) \(route.path)"
                let none = try await fixture.ask(client, nil, method, "/api/v1/spaces/\(cuba)\(path)")
                #expect(none.status == .forbidden && problemCode(none) == "NOT_SIGNED_IN", "no one: \(label)")
                Self.expectUnkept(none, "no one: \(label)")
                let absent = try await fixture.ask(client, "otis", method, "/api/v1/spaces/\(unused)\(path)")
                #expect(absent.status == .notFound && problemCode(absent) == "SPACE_NOT_FOUND", "no team: \(label)")
                Self.expectUnkept(absent, "no team: \(label)")
                let unknown = String(buffer: absent.body).replacingOccurrences(of: unused, with: cuba)
                for outsider in CastFixture.outsiders {
                    let answer = try await fixture.ask(client, outsider, method, "/api/v1/spaces/\(cuba)\(path)")
                    #expect(answer.status == .notFound && String(buffer: answer.body) == unknown, "\(outsider): \(label)")
                    Self.expectUnkept(answer, "\(outsider): \(label)")
                }
                for member in CastFixture.members where !member.role.held.contains(needed) {
                    let answer = try await fixture.ask(client, member.id, method, "/api/v1/spaces/\(cuba)\(path)")
                    #expect(answer.status == .forbidden && problemCode(answer) == "ROLE_REQUIRED", "\(member.id): \(label)")
                    Self.expectUnkept(answer, "\(member.id): \(label)")
                }
            }
            #expect(try fixture.held(cuba) == cubaHeld, "no refusal changed Cuba's")
            #expect(try fixture.held(berlin) == berlinHeld, "nor Berlin's")

            // Then the members whose role it is.
            for route in routes {
                guard case .member(let needed) = route.asker else { continue }
                let (method, path) = (route.method, Self.filled(route.path, values))
                for member in CastFixture.members where member.role.held.contains(needed) {
                    let answer = try await fixture.ask(client, member.id, method, "/api/v1/spaces/\(cuba)\(path)")
                    Self.expectAnswered(answer, "\(member.id): \(method.rawValue) \(route.path)")
                    // One who left is a member again for the routes after.
                    if try fixture.store.role(of: member.id, in: cuba) == nil {
                        #expect(route.path == "/leave" && answer.status == .noContent, "\(member.id): \(method.rawValue) \(route.path)")
                        try fixture.store.setMember(member.id, role: member.role, in: cuba, makingPerson: false, at: CastFixture.now)
                    }
                }
            }
            #expect(try fixture.store.team(cuba)?.members.map(\.id) == ["eli", "maren", "vida"], "every member asked every route theirs")
            #expect(try fixture.held(berlin) == berlinHeld, "Berlin holds what it held")

            // A person's own space is theirs under /api/v1/me alone.
            for person in ["maren", "eli"] {
                for (space, name) in [(person, "their own name"), (berlin, "a team they are not in"), ("team-alpha", "no space's form")] {
                    let answer = try await fixture.ask(client, person, .get, "/api/v1/spaces/\(space)/tags")
                    let unknown = String(buffer: try await fixture.ask(client, person, .get, "/api/v1/spaces/\(unused)/tags").body)
                        .replacingOccurrences(of: unused, with: space)
                    #expect(answer.status == .notFound && String(buffer: answer.body) == unknown, "\(person): \(name)")
                }
            }
            for route in SpaceCensus.space + SpaceCensus.person {
                let path = "/api/v1/me" + Self.filled(route.path, values)
                let none = try await fixture.ask(client, nil, route.method, path)
                #expect(none.status == .forbidden && problemCode(none) == "NOT_SIGNED_IN", "no one: \(route.method.rawValue) \(path)")
                Self.expectUnkept(none, "no one: \(route.method.rawValue) \(path)")
                Self.expectAnswered(try await fixture.ask(client, "maren", route.method, path), "maren: \(route.method.rawValue) \(path)",
                                    own: "maren")
            }
            #expect(try fixture.held(berlin) == berlinHeld)
        }
    }

    /// Each public route that reads its reader's own words reads the team `X-FRUS-Space` names for a member of it, with
    /// nothing of another space's, and its person's own without it; Otis and Nell, outside the team, are answered as
    /// for a team that doesn't exist, and no one as someone not signed in. A space's name the header can't give, a
    /// person's own, is no space.
    @Test(arguments: UserStoreKind.available) func everyPublicRouteThatReadsItsReadersWordsReadsTheTeamForItsMembersAlone(
        _ kind: UserStoreKind
    ) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, berlin, unused) = (fixture.cuba, fixture.berlin, CastFixture.unused)
        let d1 = DocumentKey(volumeId: CastFixture.volume, documentId: "d1")
        for (space, word) in [(cuba, "walrus"), (berlin, Self.berlinsWord)] {
            try fixture.store.createNote(in: d1, bodyText: "A \(word) cable.", richText: nil, projectIds: [], userTagIds: [],
                                         selectedSummaryIds: [], linkedHighlightId: nil, for: space, at: CastFixture.now)
        }
        try Self.elisRecords(fixture)
        try await fixture.app.test(.router) { client in
            func total(_ person: String?, _ word: String, in space: String?) async throws -> Int {
                try decode(SearchResultList.self, try await fixture.ask(client, person, .get, "/api/v1/search?keywords=\(word)", space: space)).total
            }
            let (cubas, berlins, elis) = (try await total("eli", "walrus", in: cuba), try await total("eli", Self.berlinsWord, in: cuba),
                                          try await total("eli", Self.elisWord, in: cuba))
            #expect(cubas == 1 && berlins == 0 && elis == 0, "Cuba's notes, for its member")
            let (own, ownCubas) = (try await total("eli", Self.elisWord, in: nil), try await total("eli", "walrus", in: nil))
            #expect(own == 1 && ownCubas == 0, "Eli's own, without the header")
            let (otis, nobody) = (try await total("otis", Self.berlinsWord, in: berlin), try await total(nil, "walrus", in: nil))
            #expect(otis == 1 && nobody == 0, "Berlin's for Otis; and the corpus alone for no one")
            for named in ["eli", "team-alpha"] {
                let answer = try await fixture.ask(client, "eli", .get, "/api/v1/search?keywords=walrus", space: named)
                #expect(answer.status == .notFound && problemCode(answer) == "SPACE_NOT_FOUND", "\(named)")
            }

            let values = ["volumeId": CastFixture.volume, "documentId": "d1", "jobId": UUID().uuidString, "region": "0"]
            let routes = SpaceCensus.server.filter { $0.reads == .readersWords }
            #expect(routes.count > 40)
            for route in routes {
                let label = "\(route.method.rawValue) \(route.path)"
                var path = Self.filled(route.path, values)
                if route.method == .get, route.path.hasPrefix("/api/v1/search") { path += "?keywords=cable" }
                let none = try await fixture.ask(client, nil, route.method, path, space: cuba)
                #expect(none.status == .forbidden && problemCode(none) == "NOT_SIGNED_IN", "no one: \(label)")
                Self.expectUnkept(none, "no one: \(label)")
                let absent = try await fixture.ask(client, "otis", route.method, path, space: unused)
                #expect(absent.status == .notFound && problemCode(absent) == "SPACE_NOT_FOUND", "no team: \(label)")
                Self.expectUnkept(absent, "no team: \(label)")
                let unknown = String(buffer: absent.body).replacingOccurrences(of: unused, with: cuba)
                for outsider in CastFixture.outsiders {
                    let answer = try await fixture.ask(client, outsider, route.method, path, space: cuba)
                    #expect(answer.status == .notFound && String(buffer: answer.body) == unknown, "\(outsider): \(label)")
                    Self.expectUnkept(answer, "\(outsider): \(label)")
                }
                for member in CastFixture.members {
                    Self.expectAnswered(try await fixture.ask(client, member.id, route.method, path, space: cuba), "\(member.id): \(label)")
                }
                // And in one's own space, at the same address.
                Self.expectUnkept(try await fixture.ask(client, "eli", route.method, path), "eli's own: \(label)")
            }
        }
    }

    /// Every route that reads the teams a person is in (`SpaceCensus.Reads.teams`, S40a) answers each of the cast with what
    /// those teams keep on the document it names and with nothing else: not another team's, nor what they or anyone else
    /// keep in their own space, though the imports gave every space's note there one id; no one as someone not signed in;
    /// and someone removed from a team, or whose team is deleted, with nothing of it from their next request on.
    @Test(arguments: UserStoreKind.available) func everyRouteThatReadsAPersonsTeamsAnswersWithThoseTeamsAlone(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, berlin, cubasWord) = (fixture.cuba, fixture.berlin, "walrus")
        let routes = SpaceCensus.person.filter { $0.reads == .teams }
        #expect(!routes.isEmpty && routes.allSatisfy { $0.method == .get && $0.asker == .signedIn }, "each only reads, for whoever is signed in")
        #expect(!(SpaceCensus.space + SpaceCensus.team + SpaceCensus.server).contains { $0.reads == .teams }, "and is the person's")
        try await fixture.app.test(.router) { client in
            var values = try await Self.berlinsRecords(fixture, client)
            _ = try await Self.records(fixture, client, by: "maren", in: "/api/v1/spaces/\(cuba)", holding: cubasWord)
            for (member, word) in Self.ownWords.sorted(by: { $0.key < $1.key }) {
                _ = try await Self.records(fixture, client, by: member, in: "/api/v1/me", holding: word)
            }
            // The document the imports' note is on, in every space.
            values["documentId"] = "d3"

            func expect(_ shown: [String: Set<String>], _ moment: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
                for route in routes {
                    let path = "/api/v1/me" + Self.filled(route.path, values)
                    for (person, words) in shown.sorted(by: { $0.key < $1.key }) {
                        let label = "\(person), \(moment): \(route.path)"
                        let answer = try await fixture.ask(client, person, route.method, path)
                        Self.expectUnkept(answer, label, sourceLocation: sourceLocation)
                        let body = String(buffer: answer.body)
                        #expect(answer.status == .ok, "\(label): \(body)", sourceLocation: sourceLocation)
                        let found = Set(([cubasWord, Self.berlinsWord] + Self.ownWords.values).filter { body.contains($0) })
                        #expect(found == words, "\(label): \(body.prefix(400))", sourceLocation: sourceLocation)
                    }
                    let none = try await fixture.ask(client, nil, route.method, path)
                    #expect(none.status == .forbidden && problemCode(none) == "NOT_SIGNED_IN", "no one: \(route.path)", sourceLocation: sourceLocation)
                    Self.expectUnkept(none, "no one: \(route.path)", sourceLocation: sourceLocation)
                }
            }
            let (cubas, berlins): (Set<String>, Set<String>) = ([cubasWord], [Self.berlinsWord])
            try await expect(["maren": cubas, "eli": cubas, "vida": cubas, "otis": berlins, "nell": []], "as the cast is")
            try fixture.store.setMember("eli", role: .viewer, in: berlin, makingPerson: false, at: CastFixture.now)
            try await expect(["maren": cubas, "eli": cubas.union(berlins), "otis": berlins], "with Eli in both teams")
            try fixture.test.rows.run("DELETE FROM members WHERE space_id = ? AND member_id = 'eli'", [.text(cuba)])
            try await expect(["maren": cubas, "eli": berlins, "vida": cubas], "with Eli out of Cuba Desk")
            try fixture.store.deleteTeam(berlin, expected: try fixture.store.researchHoldings(of: berlin))
            try await expect(["maren": cubas, "eli": [], "otis": [], "nell": []], "with Berlin Desk gone")
        }
    }

    /// Every route that copies out of the space it's asked in (`SpaceCensus.Reads.twoSpaces`, S39b), asked as each of the
    /// cast, from every space and to every other: it copies only for someone who reads the one and may add to the other, and
    /// sends only to someone in a team with them, and every other answer names nothing of what either space holds, writes
    /// nothing in any, and doesn't tell a space someone isn't in from one that doesn't exist, nor a person who is no
    /// teammate of theirs from no one. Someone removed from the team is refused from their next request on.
    @Test(arguments: UserStoreKind.available) func everyRouteThatCopiesOutOfASpaceReadsAndWritesByTheAskersRolesAlone(
        _ kind: UserStoreKind
    ) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, berlin, unused) = (fixture.cuba, fixture.berlin, CastFixture.unused)
        #expect(Self.described(SpaceCensus.space.filter { $0.reads == .twoSpaces }) == ["POST /copies", "POST /sent-copies"])
        #expect(!(SpaceCensus.person + SpaceCensus.team + SpaceCensus.server).contains { $0.reads == .twoSpaces }, "and each is a space's")
        let people = CastFixture.cast.map(\.id)
        let words = ["maren": "narwhal", "eli": Self.elisWord, "vida": "axolotl", "otis": "wombat", "nell": "pangolin", cuba: "walrus",
                     berlin: Self.berlinsWord]
        // One note in every space under one id, as an import into each leaves it, so that a copy from another space than the one
        // it's asked in would be found.
        let note = ImportRouteTests.id(1).uuidString
        for (space, word) in words { try fixture.test.rows.addNote(note, user: space, documentId: "d1", bodyText: "A \(word) cable.") }
        @Sendable func notes() throws -> [String: Int] {
            Dictionary(uniqueKeysWithValues: try words.keys.map { ($0, try fixture.test.rows.column("SELECT id FROM notes WHERE user_id = ?", [.text($0)]).count) })
        }
        @Sendable func waiting() throws -> [String: Int] { Dictionary(uniqueKeysWithValues: try people.map { ($0, try fixture.store.inboxCount(of: $0)) }) }
        @Sendable func root(_ space: String) -> String { SpaceIDs.isSpace(space) ? "/api/v1/spaces/\(space)" : "/api/v1/me" }
        /// Refused with `code`, showing the word of no space.
        @Sendable func expectRefused(_ answer: TestResponse, _ status: HTTPResponse.Status, _ code: String, _ label: String) {
            let body = String(buffer: answer.body)
            #expect(answer.status == status && problemCode(answer) == code, "\(label): \(body)")
            #expect(!words.values.contains { body.contains($0) }, "\(label): \(body)")
            Self.expectUnkept(answer, label)
        }

        try await fixture.app.test(.router) { client in
            func ask(_ person: String, from source: String, _ route: String, _ field: String, _ value: String) async throws -> TestResponse {
                try await fixture.ask(client, person, .post, "\(root(source))/\(route)", #"{"kind": "note", "id": "\#(note)", "\#(field)": "\#(value)"}"#)
            }
            let roles: [String: [String: TeamRole]] = [cuba: ["maren": .manager, "eli": .editor, "vida": .viewer], berlin: ["otis": .manager]]
            for person in people {
                for source in [person, cuba, berlin] {
                    let reads = source == person || roles[source]?[person] != nil
                    let word = try #require(words[source])
                    // To each space: their own, each team, another person's by their name, and none.
                    for (space, target) in [("me", person), (cuba, cuba), (berlin, berlin), (person == "eli" ? "vida" : "eli", nil), (unused, nil)] as [(String, String?)] {
                        let label = "\(person) from \(source) to \(space)"
                        let (before, items) = (try notes(), try waiting())
                        let answer = try await ask(person, from: source, "copies", "space", space)
                        let role = target.flatMap { $0 == person ? .manager : roles[$0]?[person] }
                        if !reads {
                            expectRefused(answer, .notFound, "SPACE_NOT_FOUND", label)
                        } else if target == source {
                            expectRefused(answer, .badRequest, "SAME_SPACE", label)
                        } else if let target, let role, role.held.contains(.editor) {
                            #expect(answer.status == .created, "\(label): \(String(buffer: answer.body))")
                            let made = try decode(CopyOutcome.self, answer)
                            #expect(made.id != note && answer.headers[.location] == "\(root(target))/notes/\(made.id)", "\(label)")
                            #expect(try fixture.store.note(made.id, of: target)?.bodyText == "A \(word) cable.", "\(label)")
                            #expect(try notes() == before.merging([target: 1], uniquingKeysWith: +), "\(label): one note, there")
                            try fixture.store.deleteNote(made.id, for: target)
                        } else if role != nil {
                            expectRefused(answer, .forbidden, "OTHER_ROLE_REQUIRED", label)
                        } else {
                            expectRefused(answer, .notFound, "OTHER_SPACE_NOT_FOUND", label)
                        }
                        #expect(try notes() == before && waiting() == items, "\(label): nothing else")
                    }
                    // To each person, themself and someone the server doesn't know among them, and to a team.
                    let teammates = roles.values.filter { $0[person] != nil }.flatMap(\.keys).filter { $0 != person }
                    for recipient in people + ["nobody", cuba] {
                        let label = "\(person) from \(source) to \(recipient)'s inbox"
                        let (before, items) = (try notes(), try waiting())
                        let answer = try await ask(person, from: source, "sent-copies", "person", recipient)
                        if !reads {
                            expectRefused(answer, .notFound, "SPACE_NOT_FOUND", label)
                        } else if teammates.contains(recipient) {
                            #expect(answer.status == .created, "\(label): \(String(buffer: answer.body))")
                            #expect(try waiting() == items.merging([recipient: 1], uniquingKeysWith: +), "\(label)")
                            let inbox = String(buffer: try await fixture.ask(client, recipient, .get, "/api/v1/me/inbox").body)
                            #expect(inbox.contains("A \(word) cable."), "\(label): \(inbox)")
                            #expect(inbox.contains("Cuba Desk") == (source == cuba), "\(label): the team's name, to a member of it")
                            for item in try fixture.store.inbox(of: recipient) { try fixture.store.dismissInboxItem(item.id, for: recipient) }
                        } else {
                            expectRefused(answer, .notFound, "NOT_A_TEAMMATE", label)
                            #expect(!String(buffer: answer.body).contains(CastFixture.cast.first { $0.id == recipient }?.name ?? "The name"),
                                    "\(label): no one's name")
                        }
                        #expect(try notes() == before && waiting() == items, "\(label): nothing else")
                    }
                    #expect(problemCode(try await fixture.ask(client, nil, .post, "\(root(source))/copies")) == "NOT_SIGNED_IN")
                    #expect(problemCode(try await fixture.ask(client, nil, .post, "\(root(source))/sent-copies")) == "NOT_SIGNED_IN")
                }
                // Whom they may send to, and the people alone.
                let offered = try decode(Teammates.self, try await fixture.ask(client, person, .get, "/api/v1/me/teammates"))
                #expect(offered.people.map(\.name) == (["maren": ["Eli", "Vida"], "eli": ["Maren", "Vida"], "vida": ["Eli", "Maren"]][person] ?? []))
            }

            // Someone's inbox answers them alone, and once they're out of the team nothing of it is copied, sent or kept.
            #expect(try await ask("maren", from: cuba, "sent-copies", "person", "eli").status == .created)
            #expect(try await ask("maren", from: "maren", "sent-copies", "person", "eli").status == .created)
            let items = try fixture.store.inbox(of: "eli")
            for person in ["vida", "otis", "nell"] {
                for item in items {
                    expectRefused(try await fixture.ask(client, person, .post, "/api/v1/me/inbox/\(item.id)/keep"), .notFound, "INBOX_ITEM_NOT_FOUND", person)
                    expectRefused(try await fixture.ask(client, person, .delete, "/api/v1/me/inbox/\(item.id)"), .notFound, "INBOX_ITEM_NOT_FOUND", person)
                }
            }
            try fixture.store.removeMember("eli", from: cuba)
            let shown = String(buffer: try await fixture.ask(client, "eli", .get, "/api/v1/me/inbox").body)
            #expect(shown.contains("narwhal") && !shown.contains("walrus") && !shown.contains("Cuba Desk"), "what Maren sent of her own alone: \(shown)")
            let before = try notes()
            for (source, space, code) in [(cuba, "me", "SPACE_NOT_FOUND"), ("eli", cuba, "OTHER_SPACE_NOT_FOUND")] {
                expectRefused(try await ask("eli", from: source, "copies", "space", space), .notFound, code, "eli, out of the team")
            }
            expectRefused(try await ask("eli", from: "eli", "sent-copies", "person", "maren"), .notFound, "NOT_A_TEAMMATE", "eli, out of the team")
            #expect(try notes() == before)
        }
    }

    /// A file of a researcher's, of what is each person's own: a visit, a search, an export, the preferences and a saved
    /// search's last run, and a correction of the index's; with a note and the saved search, the research.
    static func personalFile() throws -> String {
        let (id, date) = (ImportRouteTests.id, ImportRouteTests.date)
        let time = date("2026-10-01T12:00:00Z")
        let envelope = ResearchDataEnvelope(
            formatVersion: ResearchDataEnvelope.currentFormatVersion, exportedAt: date("2026-10-24T20:00:00Z"),
            notes: [ResearchNoteExport(id: id(301), documentId: "d2", volumeId: CastFixture.volume, bodyText: "A note the desk keeps.",
                                       projectIds: [], userTagIds: [], selectedSummaryIds: [], linkedHighlightIds: [], createdAt: time,
                                       lastModified: time)],
            tags: [], tagAssignments: [], highlights: [], collections: [], prompts: [], projects: [], summaries: [],
            readingHistory: [ReadingHistoryEntryExport(id: id(302), documentId: "d2", volumeId: CastFixture.volume,
                                                       displayTitle: "A wombat's reading", accessedAt: time)],
            searchHistory: [SearchHistoryEntryExport(id: id(303), queryText: "wombat", resultCount: 3, executedAt: time)],
            exportHistory: [ExportHistoryEntryExport(id: id(304), format: "html", documentCount: 1, collectionName: "A wombat's collection",
                                                     exportedAt: time)],
            savedSearches: [SavedSearchExport(id: id(305), name: "Imported search", parameters: SearchParameters(keywords: "treaties"),
                                              lastRunAt: time, matchCountAtLastRun: 2, indexedVolumeCountAtLastRun: 3, createdAt: time)],
            classificationOverrides: [DocumentClassificationOverrideExport(
                id: id(306), volumeId: CastFixture.volume, documentId: "d1", isEditorialNote: true, parsedIsEditorialNote: false,
                createdAt: time)],
            syncedPreferences: [SyncedPreferencesExport(
                createdAt: time, updatedAt: time, wcMinLength: 4, wcMinCount: 2, wcFoldPlurals: false, wcFilterMarkings: false,
                wcExcludeBoilerplate: false, wcGlobalStopwordsJSON: "", wcLensStopwordsJSON: "", citationStyleRaw: "turabian",
                defaultDocumentModeRaw: "", researchLoggingEnabled: false, listOrderJSON: "")])
        return String(decoding: try envelope.jsonData(), as: UTF8.self)
    }

    /// A file of one project, which an import keeps by its id in each space it comes into.
    static func projectFile() throws -> String {
        let time = ImportRouteTests.date("2026-10-01T12:00:00Z")
        let envelope = ResearchDataEnvelope(
            formatVersion: ResearchDataEnvelope.currentFormatVersion, exportedAt: time,
            notes: [], tags: [], tagAssignments: [], highlights: [], collections: [], prompts: [],
            projects: [ProjectExport(id: ImportRouteTests.id(401), name: "Missiles", defaultSubjectTagIds: [], defaultCountryTagIds: [],
                                     createdAt: time, lastModified: time, defaultUserTagIds: [])],
            summaries: [], readingHistory: [], searchHistory: [], exportHistory: [], savedSearches: [], classificationOverrides: [],
            syncedPreferences: [])
        return String(decoding: try envelope.jsonData(), as: UTF8.self)
    }

    /// The three leaks closed (SPEC, Teams): what Eli reads, searches, runs and exports in Cuba Desk is kept as their own,
    /// naming nothing of the team's, and no answer in the team's space shows it to anyone, Eli included: not its export's
    /// file, its saved searches' last runs, a project's home or a collection's method appendix, which prints in a
    /// person's own space alone, though the team's project and Eli's own have one id, as an import keeps it. An import
    /// into the team takes the file's research and leaves out what is each person's own and the index's corrections, and
    /// says so; and after it, as before, no answer shows what one member read or searched.
    @Test(arguments: UserStoreKind.available) func noAnswerInATeamsSpaceShowsWhatOneMemberReadOrSearched(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try await fixture.app.test(.router) { client in
            func ask(_ person: String, _ method: HTTPRequest.Method, _ path: String, _ body: String? = nil,
                     _ status: HTTPResponse.Status = .ok, sourceLocation: SourceLocation = #_sourceLocation) async throws -> TestResponse {
                let response = try await fixture.ask(client, person, method, path, body)
                #expect(response.status == status, "\(person) \(method.rawValue) \(path): \(String(buffer: response.body).prefix(400))",
                        sourceLocation: sourceLocation)
                return response
            }
            // One project by one id in two spaces, as an import keeps each record's: a file of Eli's, imported into their own
            // space and, by Maren, into Cuba, where the import says it left nothing out. Maren and Eli each work in it there,
            // and Eli in their own space too, where they search.
            let project = ImportRouteTests.id(401).uuidString
            for (person, place) in [("eli", "/api/v1/me"), ("maren", root)] {
                let queued = try decode(ImportStatus.self, try await ask(person, .post, "\(place)/import", try Self.projectFile(), .accepted))
                await fixture.jobs.waitUntilIdle()
                let status = try decode(ImportStatus.self, try await ask(person, .get, "\(place)/import/\(queued.id)"))
                #expect(status.state == .succeeded, "\(person): \(String(describing: status.problem))")
                #expect((status.leftOut?.detail.hasSuffix(" This file held none of them.") ?? false) == (place == root), "\(person)")
            }
            for (person, place) in [("maren", root), ("eli", root), ("eli", "/api/v1/me")] {
                _ = try await ask(person, .put, "\(place)/active-project", #"{"projectId": "\#(project)"}"#)
            }
            let own = try decode(RecordedSearchRun.self, try await ask("eli", .post, "/api/v1/me/history/searches", #"{"search": "keywords=quokka"}"#))
            #expect(own.outcome == "inserted" && own.search?.projectId?.uppercased() == project)
            // A collection of d1 in Cuba that asks for its method appendix, and a saved search.
            let collection = try decode(CollectionDetail.self, try await ask("maren", .post, "\(root)/collections", #"{"name": "Telegrams"}"#, .created)).id
            _ = try await ask("maren", .post, "\(root)/collections/\(collection)/documents", try CollectionTests.documents(["d1"]))
            _ = try await ask("maren", .patch, "\(root)/collections/\(collection)", #"{"includeMethodAppendix": true}"#)
            let search = try decode(SavedSearch.self, try await ask("maren", .post, "\(root)/saved-searches",
                                                                   #"{"name": "Treaties", "search": "keywords=treaties"}"#, .created)).id

            // What Eli reads, searches, runs and exports there.
            let searched = try decode(RecordedSearchRun.self, try await ask("eli", .post, "\(root)/history/searches",
                                                                          #"{"search": "keywords=ambassador+NOT+quokka"}"#))
            #expect(searched.outcome == "inserted" && searched.search?.projectId == nil && searched.search?.workingCorpusId == nil)
            let visited = try decode(RecordedVisit.self, try await ask("eli", .post, "\(root)/history/documents",
                                                                     #"{"volumeId": "frus1961-63v06", "documentId": "d2"}"#))
            #expect(visited.outcome == "inserted" && visited.visit?.projectId == nil)
            let ran = try decode(SavedSearch.self, try await ask("eli", .post, "\(root)/saved-searches/\(search)/run"))
            #expect(ran.lastRunAt != nil && ran.matchCountAtLastRun == 2)
            let exported = try await ask("eli", .post, "\(root)/collections/\(collection)/export", #"{"format": "html"}"#)
            #expect(!String(buffer: exported.body).contains("quokka"), "no appendix of Eli's searches")
            _ = try await fixture.ask(client, "eli", .get, "/api/v1/search?keywords=quokka", space: fixture.cuba)

            // Kept as Eli's own, naming nothing of the team's.
            let history = try decode(HistoryPage.self, try await ask("eli", .get, "/api/v1/me/history"))
            let projects = Dictionary(uniqueKeysWithValues: history.searches.map { ($0.queryText, $0.projectId?.uppercased() ?? "none") })
            #expect(projects == ["quokka": project, "ambassador NOT quokka": "none"])
            #expect(history.documents.map(\.documentId) == ["d2"] && history.documents.allSatisfy { $0.projectId == nil })
            #expect(history.exports.map(\.collectionName) == ["Telegrams"] && history.exports.allSatisfy { $0.projectId == nil })
            // In Eli's own space, their collection's appendix prints the search they ran there, in the project.
            let elis = try decode(CollectionDetail.self, try await ask("eli", .post, "/api/v1/me/collections", #"{"name": "Mine"}"#, .created)).id
            _ = try await ask("eli", .post, "/api/v1/me/collections/\(elis)/documents", try CollectionTests.documents(["d1"]))
            _ = try await ask("eli", .patch, "/api/v1/me/collections/\(elis)", #"{"includeMethodAppendix": true}"#)
            let ownHTML = String(buffer: try await ask("eli", .post, "/api/v1/me/collections/\(elis)/export", #"{"format": "html"}"#).body)
            #expect(ownHTML.contains("quokka"), "a person's own collection prints their appendix")

            /// What the team shows of its research, to each of its members: nothing of what one of them read or searched.
            func expectNothingOfAnyones(_ moment: String) async throws {
                for member in CastFixture.members.map(\.id) {
                    for path in ["/saved-searches", "/saved-searches/\(search)", "/projects/\(project)/home", "/research",
                                 "/notes", "/collections/\(collection)"] {
                        let body = String(buffer: try await ask(member, .get, root + path).body)
                        #expect(!body.contains("quokka") && !body.contains("wombat"), "\(moment), \(member): \(path)")
                    }
                    let searches = try decode(SavedSearchList.self, try await ask(member, .get, "\(root)/saved-searches")).items
                    let runs = searches.map { $0.lastRunAt != nil }
                    #expect(runs == searches.map { $0.id == search && member == "eli" }, "\(moment), \(member): only Eli's own run, for Eli")
                }
                let file = try await ask("maren", .get, "\(root)/export")
                #expect(!String(buffer: file.body).contains("quokka") && !String(buffer: file.body).contains("wombat"), "\(moment)")
                let envelope = try MacImport.envelope(of: Data(buffer: file.body))
                #expect(envelope.collections.map(\.name) == ["Telegrams"] && envelope.savedSearches.map(\.name).contains("Treaties"),
                        "\(moment): the team's research")
                #expect(envelope.readingHistory.isEmpty && envelope.searchHistory.isEmpty && envelope.exportHistory.isEmpty, "\(moment)")
                #expect(envelope.syncedPreferences.isEmpty && envelope.classificationOverrides.isEmpty, "\(moment)")
                #expect(envelope.savedSearches.allSatisfy { $0.lastRunAt == nil && $0.matchCountAtLastRun == nil }, "\(moment)")
            }
            try await expectNothingOfAnyones("before the import")

            // An import into the team.
            func preferences(_ person: String) async throws -> Preferences {
                try decode(Preferences.self, try await ask(person, .get, "/api/v1/me/preferences"))
            }
            let before = [try await preferences("maren"), try await preferences("eli")]
            let queued = try decode(ImportStatus.self, try await ask("maren", .post, "\(root)/import", try Self.personalFile(), .accepted))
            await fixture.jobs.waitUntilIdle()
            let status = try decode(ImportStatus.self, try await ask("maren", .get, "\(root)/import/\(queued.id)"))
            #expect(status.state == .succeeded, "\(String(describing: status.problem))")
            // What it left out of Maren's file is hers to read: another manager is answered as for no import.
            try fixture.store.setMember("eli", role: .manager, in: fixture.cuba, makingPerson: false, at: CastFixture.now)
            let others = try await ask("eli", .get, "\(root)/import/\(queued.id)", nil, .notFound)
            #expect(problemCode(others) == "IMPORT_NOT_FOUND")
            try fixture.store.setMember("eli", role: .editor, in: fixture.cuba, makingPerson: false, at: CastFixture.now)
            let left = try #require(status.leftOut)
            let counts: [Int] = [left.readingHistory, left.searchHistory, left.exportHistory, left.preferences, left.savedSearchRuns,
                                 left.corrections]
            #expect(counts == [1, 1, 1, 1, 1, 1])
            #expect(left.detail == "An import into a team's space takes the research in the file, and leaves out what is each person's own, the history, the preferences and each saved search's last run, and the corrections of the index, which are the whole server's. From this file it left out 1 document read, 1 search, 1 export, the preferences, 1 saved search's last run and 1 correction of the index.")
            let notes = String(buffer: try await ask("vida", .get, "\(root)/notes").body)
            #expect(notes.contains("A note the desk keeps."), "the research came in")
            #expect(try fixture.store.classificationOverrides().isEmpty, "and no correction of the index")
            let after = [try await preferences("maren"), try await preferences("eli")]
            #expect(after == before, "no one's preferences")
            let marens = try decode(HistoryPage.self, try await ask("maren", .get, "/api/v1/me/history"))
            #expect(marens.searches.isEmpty && marens.documents.isEmpty, "and no one's history")
            try await expectNothingOfAnyones("after the import")

            // Into Maren's own space, the same file brings her correction, her history and her preferences, and says
            // nothing of what an import into a team leaves out.
            let mine = try await ask("maren", .post, "/api/v1/me/import", try Self.personalFile(), .accepted)
            await fixture.jobs.waitUntilIdle()
            let kept = try await ask("maren", .get, "/api/v1/me/import/\(try decode(ImportStatus.self, mine).id)")
            #expect(!String(buffer: kept.body).contains("leftOut"))
            #expect(try fixture.store.classificationOverrides().count == 1)
            let hers = try decode(HistoryPage.self, try await ask("maren", .get, "/api/v1/me/history"))
            #expect(hers.searches.map(\.queryText) == ["wombat"])
        }
    }
}
