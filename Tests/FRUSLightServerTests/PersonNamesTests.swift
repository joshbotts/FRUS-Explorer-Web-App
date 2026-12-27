// Whom a typed name finds (PLAN's S42a, `PersonNames`), on the three routes that ask: the people Search's field offers,
// everyone in the People list it finds, and the people Person Analytics' two fields offer. Over the synthetic export with
// people of the tests' own: a name found by a spelling a volume prints, its words in any order and without its accents,
// with the spelling that has them; how many a cut list leaves out; what a request may ask; an index that has yet to gather
// its people, which isn't one that finds no one; and none served. Then PLAN's gate for the row, over the fixture volumes: a
// name typed without its accents, searched, saved, and found again once a volume is added, and there too a spelling a
// volume prints, on all three. Last, over values, that the People list is filtered by its own numbers once a job has
// numbered everyone again under it.

@testable import FRUSCoreKit
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct PersonNamesTests {
    typealias Listed = SearchPersonTests.Listed

    /// The three routes that find people by a name.
    static let routes = ["/api/v1/people/matches", "/api/v1/people/filter", "/api/v1/analytics/people/search"]

    /// Two people whose own names aren't as a volume prints them, one with an accent, and Gresham.
    static let zhou = Listed(number: 1, name: "Zhou Enlai", entries: [
        .init(volume: "frus1961-63v06", ref: "p_ZEL1", printed: "Chou En-lai", documents: ["d1", "d2"]),
        .init(volume: "frus1894Nicaragua", ref: "p_ZEL2", printed: "Chow En Lai", documents: ["d1"]),
    ])
    static let boumediene = Listed(number: 2, name: "Boumédiene, Houari", entries: [
        .init(volume: "frus1961-63v06", ref: "p_BH1", printed: "Boumedienne, Col. Houari", documents: ["d1"]),
    ])
    static let people = [zhou, boumediene, Listed.gresham(3)]

    static func asked(_ route: String, _ name: String) -> String {
        "\(route)?q=\(name.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!)"
    }

    /// What each route finds by `name`: the number, and the spelling it says a volume prints.
    static func found(_ owner: Browser, _ name: String) async throws -> [[Int: String?]] {
        let matches = try decode(PersonMatches.self, try await owner.get(asked(routes[0], name)))
        let filter = try decode(PeopleFilter.self, try await owner.get(asked(routes[1], name)))
        let analytics = try decode(PersonAnalyticsMatches.self, try await owner.get(asked(routes[2], name)))
        #expect(!matches.gathering && !filter.gathering && !analytics.gathering, "\(name)")
        #expect(matches.total == matches.people.count && filter.rollupIds.count == matches.total, "\(name)")
        #expect(matches.people.map(\.name) == analytics.people.map(\.name), "\(name)")
        return [
            Dictionary(uniqueKeysWithValues: matches.people.map { ($0.rollupId, $0.printedSpelling) }),
            Dictionary(uniqueKeysWithValues: filter.rollupIds.map { ($0, filter.printedSpellings[String($0)]) }),
            Dictionary(uniqueKeysWithValues: analytics.people.map { ($0.rollupId, $0.printedSpelling) }),
        ]
    }

    /// A name finds its person by their own name or by any spelling a volume prints, the words in any order, without regard
    /// to letter case or accents, and says the spelling where their own name lacks the words.
    @Test func aNameFindsItsPersonByAnySpellingAVolumePrints() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await SearchPersonTests.app(fixture, holding: Self.people).test(.router) { client in
            let owner = Browser(client: client)
            for (name, number, spelling) in [
                ("Chou En-lai", 1, "Chou En-lai"), ("en-lai  chou", 1, "Chou En-lai"), ("CHOU", 1, "Chou En-lai"), ("chow", 1, "Chow En Lai"),
                ("Zhou Enlai", 1, nil), ("enlai, zhou", 1, nil),
                ("Boumediene", 2, nil), ("houari boumédiene", 2, nil), ("Boumedienne", 2, "Boumedienne, Col. Houari"),
                ("Gresham", 3, nil), ("q. walter", 3, nil),
            ] as [(String, Int, String?)] {
                for (route, people) in zip(Self.routes, try await Self.found(owner, name)) {
                    #expect(people == [number: spelling], "\(route), \(name)")
                }
            }
            // The words must all be in one name, and what no name holds finds no one; so does a blank field.
            for name in ["Chou Gresham", "Khrushchev", "", "  ", ",", " , "] {
                #expect(try await Self.found(owner, name) == [[:], [:], [:]], "\(name)")
            }
            // What tells one of them from another: the role, the years and the documents.
            let zhou = try #require(try decode(PersonMatches.self, try await owner.get(Self.asked(Self.routes[0], "Chou"))).people.first)
            #expect(zhou.name == "Zhou Enlai" && zhou.role == nil && zhou.yearsAndDocuments == "3 documents")
            let gresham = try #require(try decode(PersonMatches.self, try await owner.get(Self.asked(Self.routes[0], "Gresham"))).people.first)
            #expect(gresham.yearsAndDocuments == "1 document")
            let counted = try decode(PersonAnalyticsMatches.self, try await owner.get(Self.asked(Self.routes[2], "Chou")))
            #expect(counted.people.map(\.mentions) == [3])
            // Chosen, they narrow a search to every document that mentions them, in each volume, however it prints their name.
            let search = SearchPersonTests.query(["keywords": [""], "personRollupId": [String(zhou.rollupId)], "personLabel": [zhou.name]])
            #expect(Set(try await SearchPersonTests.found(owner, search)) == ["frus1961-63v06/d1", "frus1961-63v06/d2", "frus1894Nicaragua/d1"])
            // The filter's numbers are the list's.
            let list = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            #expect(try decode(PeopleFilter.self, try await owner.get(Self.asked(Self.routes[1], "Chou"))).version == list.version)
        }
    }

    /// PLAN's gate for S42a, on a Standalone server over a fixture volume: a name typed without its accents finds the person,
    /// the search narrowed to them finds as many documents as their row says, and the search, once saved, still finds the
    /// same ones after another volume is added, which gives them another number.
    @Test(.timeLimit(.minutes(5))) func aNameTypedWithoutItsAccentsIsSearchedSavedAndFoundAgain() async throws {
        let server = try await CorrectionRouteTests.Standalone(volumes: [SearchPersonTests.volume]).indexed()
        defer { withExtendedLifetime(server) {} }
        try await server.app.test(.router) { client in
            let owner = Browser(client: client)
            func chosen() async throws -> PersonMatches.Person {
                let matches = try decode(PersonMatches.self, try await owner.get(Self.asked(Self.routes[0], "houari boumediene")))
                #expect(matches.total == 1)
                return try #require(matches.people.first)
            }
            let person = try await chosen()
            #expect(person.name == "Boumédiene, Houari" && person.printedSpelling == nil)
            let link = SearchPersonTests.query(["keywords": [""], "personRollupId": [String(person.rollupId)], "personLabel": [person.name]])
            let found = try await SearchPersonTests.found(owner, link)
            #expect(!found.isEmpty && person.yearsAndDocuments.hasSuffix("\(found.count) documents"), "\(person.yearsAndDocuments), \(found.count)")
            let saved = try await SearchSetTests.saved(owner, "Boumédiene", link)
            // A spelling the volume prints, which the person's own name lacks, on each screen.
            let list = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            let qaddafi = try CorrectionRouteTests.person("Qaddafi, Muammar", in: list).rollupId
            for (route, people) in zip(Self.routes, try await Self.found(owner, "mu'ammar qadhafi")) {
                #expect(people == [qaddafi: "Qadhafi, Mu’ammar"], "\(route)")
            }

            try RepositoryFiles.mountTEI([SearchPersonTests.added], at: server.users.server.files.volumesDirectory)
            _ = try await server.indexer.index(.asked([SearchPersonTests.added]), requestedBy: nil)
            await server.users.jobs.waitUntilIdle()
            let now = try await chosen()
            #expect(now.name == person.name && now.rollupId != person.rollupId, "the volume added numbers them again")
            let recalled = try decode(SavedSearch.self, try await owner.get("/api/v1/me/saved-searches/\(saved.id)")).search
            #expect(recalled["personRollupId"] == [String(now.rollupId)])
            #expect(Set(try await SearchPersonTests.found(owner, SearchPersonTests.query(recalled))) == Set(found))
        }
    }

    /// A field is offered twenty people, the most mentioned first, and told how many there are; the list is given them all.
    @Test func aFieldIsOfferedTwentyAndTheListIsGivenThemAll() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let smiths = (1...23).map { number in
            Listed.one(number, "Smith, Consul No. \(number)", "frus1961-63v06", "p_S\(number)", number == 23 ? ["d1", "d2"] : ["d1"])
        }
        try await SearchPersonTests.app(fixture, holding: smiths + [.gresham(24)]).test(.router) { client in
            let owner = Browser(client: client)
            let matches = try decode(PersonMatches.self, try await owner.get("/api/v1/people/matches?q=smith"))
            #expect(matches.people.count == 20 && matches.total == 23 && matches.people.first?.rollupId == 23)
            let analytics = try decode(PersonAnalyticsMatches.self, try await owner.get("/api/v1/analytics/people/search?q=smith"))
            #expect(analytics.people.map(\.rollupId) == matches.people.map(\.rollupId))
            let filter = try decode(PeopleFilter.self, try await owner.get("/api/v1/people/filter?q=smith"))
            #expect(filter.rollupIds == Array(1...23) && filter.printedSpellings.isEmpty)
        }
    }

    /// A request gives a name of 200 characters at most, the spaces around it apart, once, and nothing else.
    @Test func whatARequestMayAsk() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await SearchPersonTests.app(fixture, holding: Self.people).test(.router) { client in
            let owner = Browser(client: client)
            for route in Self.routes {
                #expect(try await owner.get("\(route)?q=%20\(String(repeating: "a", count: 200))%20").status == .ok, "\(route)")
                #expect(try await owner.get(route).status == .ok, "\(route)")
                for (query, code) in [("q=\(String(repeating: "a", count: 201))", "INVALID_PARAMETER"), ("q=a&q=b", "INVALID_PARAMETER"),
                                      ("name=a", "UNKNOWN_PARAMETER"), ("q=a&limit=3", "UNKNOWN_PARAMETER")] {
                    let refused = try await owner.get("\(route)?\(query)")
                    #expect(refused.status == .badRequest && problemCode(refused) == code, "\(route)?\(query): \(problemCode(refused) ?? "-")")
                }
            }
        }
        // No index served yet: each says so.
        let waiting = try await UserDataFixture()
        defer { withExtendedLifetime(waiting) {} }
        try await waiting.app.test(.router) { client in
            for route in Self.routes {
                let response = try await client.execute(uri: "\(route)?q=a", method: .get)
                #expect(response.status == .serviceUnavailable && problemCode(response) == "INDEX_NOT_READY", "\(route)")
            }
        }
    }

    /// An index whose volumes list people it has yet to gather says so of any name, since no one is found by any; one whose
    /// volumes list no one finds no one.
    @Test func peopleYetToBeGatheredAreNotSaidToBeNoOne() async throws {
        let entries = "INSERT INTO persons (volume_id, ref, name) VALUES ('frus1961-63v06', 'p_ZEL1', 'Chou En-lai');"
        for (listed, gathering) in [(entries, true), ("", false)] {
            let fixture = try await UserDataFixture(indexed: true, edits: Listed.statements([]) + listed)
            defer { withExtendedLifetime(fixture) {} }
            try await fixture.app.test(.router) { client in
                let owner = Browser(client: client)
                for name in ["Chou En-lai", "Khrushchev"] {
                    let matches = try decode(PersonMatches.self, try await owner.get(Self.asked(Self.routes[0], name)))
                    #expect(matches == PersonMatches(PersonNames(people: [], total: 0, gathering: gathering)), "\(name)")
                    let filter = try decode(PeopleFilter.self, try await owner.get(Self.asked(Self.routes[1], name)))
                    #expect(filter.rollupIds.isEmpty && filter.gathering == gathering, "\(name)")
                    let analytics = try decode(PersonAnalyticsMatches.self, try await owner.get(Self.asked(Self.routes[2], name)))
                    #expect(analytics.people.isEmpty && analytics.gathering == gathering, "\(name)")
                }
                // An empty field asks for no one.
                #expect(try decode(PersonMatches.self, try await owner.get(Self.asked(Self.routes[0], " "))).gathering == false)
            }
        }
    }

    /// The list the screen holds is the one the served stack read first. Once a job has numbered everyone again under it, and
    /// until the stack is opened again, the people a name finds are given by the list's own numbers, by which the screen shows
    /// them, and never as whoever has their new number in the list.
    @Test func theFilterGivesTheListsOwnNumbers() {
        func person(_ number: Int, _ name: String) -> PersonIndexEntry {
            PersonIndexEntry(entry: PersonEntry(ref: "p_X\(number)", name: name), mentionCount: 1, rollupId: number, volumeCount: 1)
        }
        func found(_ people: [(PersonIndexEntry, String?)]) -> PersonNames {
            PersonNames(people: people.map { PersonNameMatch(person: $0.0, anchor: .init(volumeId: "v", ref: $0.0.entry.ref), printedSpelling: $0.1) },
                        total: people.count, gathering: false)
        }
        let entries = [person(1, "Adams"), person(2, "Smith"), person(3, "Zhou Enlai"), person(4, "Smith")]
        let list = ServedPeople.List(entries: entries, byRollup: Dictionary(uniqueKeysWithValues: entries.map { ($0.rollupId!, $0) }),
                                     candidates: [], version: "abc")
        let same = PeopleFilter(found([(entries[2], "Chou En-lai"), (entries[1], nil)]), in: list)
        #expect(same.rollupIds == [2, 3] && same.printedSpellings == ["3": "Chou En-lai"] && same.version == "abc")
        // Everyone after a new Baker is one further on: Zhou is 4 now, which is a Smith's number in the list.
        let moved = PeopleFilter(found([(person(4, "Zhou Enlai"), "Chou En-lai")]), in: list)
        #expect(moved.rollupIds == [3] && moved.printedSpellings == ["3": "Chou En-lai"])
        // Two of one name can't be told apart by it, so both are shown; and someone the list lacks isn't.
        #expect(PeopleFilter(found([(person(5, "Smith"), nil)]), in: list).rollupIds == [2, 4])
        #expect(PeopleFilter(found([(person(2, "Baker"), nil)]), in: list).rollupIds.isEmpty)
    }
}
