// A search for a person finds that person however the index comes to number people (`SearchPerson`, FRUS-Explorer#2210's
// rule). The index numbers everyone again whenever a volume is added or removed, or people are merged or separated, so a
// search saved under one numbering, and a link that carries a number, would otherwise come to be for someone else. First, a
// Standalone server's library gains a volume, on another it loses one, and on a third two other people are merged, and
// everything that reads a saved search for Kissinger gives the same documents before and after, for a search saved now and
// for one saved before a search kept its person's entry: the search it recalls, the count a run keeps, the count of new
// results, a smart collection, a map set and a word cloud; and so does a link kept from before. On a fourth, a curator
// separates from a person a record of the same name. Then, over the synthetic export with people of the tests' own: what a
// new search keeps of its person, two people who share a name, a person merged into another, one the index doesn't hold or
// hasn't gathered yet, a Mac's search that holds one volume's id, the mark that says a count is of a person, in a person's
// own space and in a team's, a link on the routes that read one, by meaning and within a list among them, what a recall's
// address says, people who can't be read, and people numbered again while a search runs or a list is held.

@testable import FRUSCoreKit
@testable import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Synchronization
import Testing

@testable import FRUSLightAPI

@Suite(.timeLimit(.minutes(5))) struct SearchPersonTests {
    /// The volume whose documents name Kissinger, and one whose people come before most of its own.
    static let volume = "frus1969-76ve09p1"
    static let added = "frus1961-63v06"
    /// How many fewer results than it found the search's last run is made to have counted, so that as many are new.
    static let unseen = 8

    /// `fields`, a search's as the API gives them, as a query string.
    static func query(_ fields: [String: [String]]) -> String {
        fields.keys.sorted().flatMap { name in
            fields[name, default: []].map { "\(name)=\($0.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!)" }
        }.joined(separator: "&")
    }

    /// The documents the search `query` finds, best first, all of them.
    static func found(_ owner: Browser, _ query: String) async throws -> [String] {
        var keys: [String] = []
        while true {
            let response = try await owner.get("/api/v1/search?\(query)&limit=100&offset=\(keys.count)")
            #expect(response.status == .ok, "\(query): \(String(buffer: response.body))")
            let page = try decode(SearchResultList.self, response)
            keys += page.items.map { "\($0.volumeId)/\($0.documentId)" }
            guard !page.items.isEmpty, keys.count < page.total else { return keys }
        }
    }

    /// What the owner's search `id` keeps.
    static func held(_ id: String, in store: any UserDataStore) async throws -> SearchParameters {
        try await SavedSearchRoutes.savedSearch(id, of: SpaceID(id: "owner"), in: store).parameters
    }

    /// Leaves the owner's search `id` with its person's number and name alone, as one saved before a search kept their entry.
    static func forgetEntry(of id: String, in store: any UserDataStore) async throws {
        var parameters = try await held(id, in: store)
        parameters.personAnchor = nil
        try store.updateSearchSet(.savedSearches, id: id, ["parameters_data": MacImport.json(parameters)], for: "owner")
    }

    // MARK: A server whose people are numbered again

    /// One person's search on a server: saved, and read by a collection that follows it, with the link a reader kept.
    /// `older`, it holds its person's number and name alone, as one saved before a search kept their entry does.
    struct Kept {
        let server: CorrectionRouteTests.Standalone
        let owner: Browser
        let person: PersonRow
        let search: String
        let collection: String
        /// The address of the search as it was kept, which nothing here changes.
        let link: String

        /// Saves a search for the person whose name begins `name`, run once, `unseen` of its results new since.
        static func made(_ name: String, on server: CorrectionRouteTests.Standalone, _ owner: Browser, older: Bool) async throws -> Kept {
            let person = try CorrectionRouteTests.person(name, in: try decode(PeopleList.self, try await owner.get("/api/v1/people")))
            let link = SearchPersonTests.query(["keywords": [""], "personRollupId": [String(person.rollupId)], "personLabel": [person.name]])
            let search = try await SearchSetTests.saved(owner, name, link)
            #expect(try await SearchPersonTests.held(search.id, in: server.users.store).personAnchor != nil, "a search saved now keeps its person's entry")
            if older { try await SearchPersonTests.forgetEntry(of: search.id, in: server.users.store) }
            let collection = try await CollectionTests.made(owner, name)
            _ = try await CollectionTests.detail(owner, .patch, "/api/v1/me/collections/\(collection.id)",
                                                 try CollectionTests.json(["savedSearchId": search.id]))
            let kept = Kept(server: server, owner: owner, person: person, search: search.id, collection: collection.id, link: link)
            _ = try await kept.run()
            return kept
        }

        /// Runs the search as its Run does, and gives the count it kept, which is then lowered by `unseen`.
        func run() async throws -> Int? {
            let ran = try decode(SavedSearch.self, try await owner.send(.post, "/api/v1/me/saved-searches/\(search)/run"))
            let store = server.users.store
            let text = try #require(try store.searchSet(.savedSearches, id: search, of: "owner")?.values["freshness_data"]?.text)
            var mark = try #require(SavedSearchFreshness.decoded(from: Data(text.utf8)))
            mark.matchCountAtLastRun = mark.matchCountAtLastRun.map { $0 - SearchPersonTests.unseen }
            try store.updateSearchSet(.savedSearches, id: search,
                                      ["freshness_data": .text(String(decoding: try #require(mark.encoded), as: UTF8.self))], for: "owner")
            return ran.matchCountAtLastRun
        }

        /// The person's number in the index now, and who has the number the search was saved with.
        func numbering() async throws -> (now: Int, holder: String?) {
            let list = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            let people = list.sections.flatMap(\.people)
            let now = try #require(people.first { $0.name == person.name }, "\(person.name) is still in the index")
            return (now.rollupId, people.first { $0.rollupId == person.rollupId }?.name)
        }

        /// What each reader of the search gives now.
        func read() async throws -> Read {
            let saved = try decode(SavedSearch.self, try await owner.get("/api/v1/me/saved-searches/\(search)"))
            let new = try await SearchSetTests.freshness(owner, search).newResults
            let counted = try await run()
            let results = try decode(CollectionExportRoutes.Results.self, try await owner.get("/api/v1/me/collections/\(collection)/results"))
            let id = try #require(UUID(uuidString: search))
            let parameters = try await SearchPersonTests.held(search, in: server.users.store)
            let cloud = try await WordCloudLive.documents(
                CloudResolution(scope: .savedSearch(id: id), title: "", documents: .search(parameters, user: "owner"), owner: "owner", members: nil),
                served: try await server.provider.served(), services: server.users.services)
            return Read(name: saved.name,
                        recalled: try await SearchPersonTests.found(owner, SearchPersonTests.query(saved.search)),
                        counted: counted, new: new, smart: results.items.map { "\($0.volumeId)/\($0.documentId)" },
                        mapped: try await flags("savedSearch:\(search)"), mappedCollection: try await flags("collection:\(collection)"),
                        cloud: cloud.keys.map { "\($0.volumeId)/\($0.documentId)" },
                        linked: try await SearchPersonTests.found(owner, link))
        }

        /// The places on the map of the documents a set holds: those its scope leaves in color.
        private func flags(_ record: String) async throws -> [Int] {
            let response = try await owner.get("/api/v1/semantic/map/scope/flags?scopeRecord=\(record)")
            #expect(response.status == .ok, "\(record): \(String(buffer: response.body))")
            return Array(response.body.readableBytesView).enumerated().filter { $0.element == 0 }.map(\.offset)
        }
    }

    /// The documents each reader of a saved search gives, and its counts.
    struct Read: Equatable {
        let name: String
        let recalled: [String]
        let counted: Int?
        let new: Int?
        let smart: [String]
        let mapped: [Int]
        let mappedCollection: [Int]
        let cloud: [String]
        let linked: [String]

        /// Expects every reader to give what `before` gave, each named, so that a failing run says which did not.
        func expect(sameAs before: Read, _ after: String) {
            #expect(name == before.name)
            for (what, now, then) in [("the recall", recalled, before.recalled), ("the smart collection", smart, before.smart),
                                      ("the word cloud", cloud, before.cloud), ("the link", linked, before.linked)] {
                #expect(now == then, "\(what) finds \(now.count) documents after \(after), and found \(then.count)")
            }
            #expect(counted == before.counted, "the run's count after \(after)")
            #expect(new == before.new, "the count of new results after \(after)")
            #expect(mapped == before.mapped, "the map set is \(mapped.count) documents after \(after), and was \(before.mapped.count)")
            #expect(mappedCollection == before.mappedCollection, "the map's collection after \(after)")
        }
    }

    /// Saves a search for Kissinger as each of the two kinds is saved, on a server that holds `volumes`, has `renumber` give
    /// that number to someone else, or to no one where `toNoOne`, and expects every reader of each to give after it what it
    /// gave before, each time it is asked.
    static func expectKissingerKept(_ after: String, in volumes: [String] = [volume], toNoOne: Bool = false,
                                    renumber: @Sendable (CorrectionRouteTests.Standalone, Browser) async throws -> Void) async throws {
        let server = try await CorrectionRouteTests.Standalone(volumes: volumes).indexed()
        defer { withExtendedLifetime(server) {} }
        try await server.app.test(.router) { client in
            let owner = Browser(client: client)
            var kept: [(kind: String, search: Kept, before: Read)] = []
            for (kind, older) in [("a search saved now", false), ("a search saved before", true)] {
                let search = try await Kept.made("Kissinger", on: server, owner, older: older)
                let before = try await search.read()
                #expect(before.recalled.count == 78 && before.counted == 78 && before.new == Self.unseen, "\(before.recalled.count)")
                #expect(Set(before.smart) == Set(before.recalled) && Set(before.cloud) == Set(before.recalled))
                #expect(before.linked == before.recalled && !before.mapped.isEmpty && before.mappedCollection == before.mapped)
                kept.append((kind, search, before))
            }

            try await renumber(server, owner)
            for (kind, search, before) in kept {
                let numbering = try await search.numbering()
                #expect(numbering.now != search.person.rollupId && numbering.holder != search.person.name, "everyone is numbered again")
                #expect((numbering.holder == nil) == toNoOne, "who has the number the search was saved with")
                try await search.read().expect(sameAs: before, "\(after), which gives the number to \(numbering.holder ?? "no one"), for \(kind)")
            }
        }
    }

    /// The library gains a volume, which numbers its people again: each reader goes on giving the documents of the person
    /// the search was saved for, and never those of whoever has the number now.
    @Test func aSearchKeepsItsPersonWhenTheLibraryGainsAVolume() async throws {
        try await Self.expectKissingerKept("the volume") { server, _ in
            try RepositoryFiles.mountTEI([Self.added], at: server.users.server.files.volumesDirectory)
            _ = try await server.indexer.index(.asked([Self.added]), requestedBy: nil)
            await server.users.jobs.waitUntilIdle()
        }
    }

    /// The library loses a volume, which numbers those left again: each reader goes on giving the same person's documents.
    @Test func aSearchKeepsItsPersonWhenTheLibraryLosesAVolume() async throws {
        try await Self.expectKissingerKept("the removal", in: [Self.volume, Self.added], toNoOne: true) { server, _ in
            let file = server.users.server.files.volumesDirectory.appendingPathComponent("\(Self.added).xml")
            _ = try await server.indexer.remove(Self.added, requestedBy: nil) { _ in try FileManager.default.removeItem(at: file) }
            await server.users.jobs.waitUntilIdle()
        }
    }

    /// Two other people are merged, which numbers those after them again: each reader goes on giving the same person's
    /// documents.
    @Test func aSearchKeepsItsPersonWhenTwoOthersAreMerged() async throws {
        try await Self.expectKissingerKept("the merge") { _, owner in
            let list = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            let merged = try await owner.send(.post, "/api/v1/me/people/merges",
                                              #"{"rollupId": 1, "otherRollupId": 2, "version": "\#(list.version)"}"#)
            #expect(try decode(CorrectionOutcome.self, merged).state == "applied")
        }
    }

    /// A volume that lists one person, `name`, whom each of its `documents` documents names.
    static func volume(_ id: String, naming name: String, in documents: Int) -> String {
        let letters = (1...documents).map { number in
            "<div type=\"document\" xml:id=\"d\(number)\" n=\"\(number)\"><head>\(number). Letter</head>"
                + "<p>A letter from <persName corresp=\"#p_BE1\">\(name)</persName> on the treaties.</p></div>"
        }
        return """
            <?xml version="1.0" encoding="UTF-8"?>
            <TEI xmlns="http://www.tei-c.org/ns/1.0">
              <teiHeader><fileDesc><titleStmt><title>\(id)</title></titleStmt><publicationStmt><date>1990</date></publicationStmt>
              <sourceDesc><p>Test fixture</p></sourceDesc></fileDesc></teiHeader>
              <text>
                <front><div type="section" subtype="index" xml:id="persons"><head>Persons</head>
                  <list><item><persName xml:id="p_BE1">\(name)</persName>, a consul</item></list></div></front>
                <body><div type="compilation" xml:id="comp1">\(letters.joined())</div></body>
              </text>
            </TEI>
            """
    }

    /// A curator finds that a record gathered with a person is someone else's of the same name, and separates it: the person
    /// keeps their number, and the record becomes a person with the last. A search saved now keeps the record that most
    /// documents name its person by, so it stays theirs, and doesn't go with the one taken away, though that is the first by
    /// its volume's id, which the app would keep; and a search saved before, and a link, stay theirs by their number.
    @Test func aSearchKeepsItsPersonWhenARecordOfTheirNameIsSeparated() async throws {
        let server = try await CorrectionRouteTests.Standalone(volumes: [])
        defer { withExtendedLifetime(server) {} }
        for (volume, documents) in [("frus1958-60v01", 1), ("frus1958-60v02", 2)] {
            try Data(Self.volume(volume, naming: "Baker, Edwin", in: documents).utf8)
                .write(to: server.users.server.files.volumesDirectory.appendingPathComponent("\(volume).xml"))
        }
        _ = try await server.indexed()
        try await server.app.test(.router) { client in
            let owner = Browser(client: client)
            let list = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            let person = try CorrectionRouteTests.person("Baker", in: list)
            let link = Self.link(person.rollupId, person.name)
            let now = try await SearchSetTests.saved(owner, "Saved now", link)
            let before = try await SearchSetTests.saved(owner, "Saved before", link)
            try await Self.forgetEntry(of: before.id, in: server.users.store)
            for search in [now, before] {
                #expect(try await Self.ran(owner, search.id).matchCountAtLastRun == 3, "the two volumes' records are one person's")
            }

            let separated = try await owner.send(
                .post, "/api/v1/me/people/separations",
                #"{"rollupId": \#(person.rollupId), "volumeId": "frus1958-60v01", "ref": "p_BE1", "version": "\#(list.version)"}"#)
            #expect(try decode(CorrectionOutcome.self, separated).state == "applied")
            let people = try decode(PeopleList.self, try await owner.get("/api/v1/people")).sections.flatMap(\.people)
            #expect(people.map(\.name) == [person.name, person.name], "two people of one name")

            let theirs: Set<String> = ["frus1958-60v02/d1", "frus1958-60v02/d2"]
            for search in [now, before] {
                let recalled = try await Self.recall(owner, search.id)
                #expect(Set(try await Self.found(owner, Self.query(recalled.search))) == theirs, "\(search.name)")
                #expect(try await Self.ran(owner, search.id).matchCountAtLastRun == 2, "\(search.name)")
            }
            #expect(Set(try await Self.found(owner, link)) == theirs, "a link")
        }
    }

    // MARK: People of the tests' own

    /// A person the tests give the synthetic export's index: their number, the name it has for them, and their entries.
    struct Listed: Sendable {
        /// An entry in a volume's list of persons: its id there, the name it prints, and the documents that name them by it.
        struct Entry: Sendable {
            let volume: String
            let ref: String
            var printed: String?
            let documents: [String]
        }

        let number: Int
        let name: String
        let entries: [Entry]

        /// Khrushchev, whom two documents of 1960 name, by a shorter name than the index's.
        static func khrushchev(_ number: Int, documents: [String] = ["d1", "d2"]) -> Listed {
            Listed(number: number, name: "Khrushchev, Nikita Sergeyevich",
                   entries: [Entry(volume: "frus1961-63v06", ref: "p_KNS2", printed: "Khrushchev, N. S.", documents: documents)])
        }

        /// Gresham, whom the one document of 1894 names.
        static func gresham(_ number: Int) -> Listed {
            Listed(number: number, name: "Gresham, Walter Q.",
                   entries: [Entry(volume: "frus1894Nicaragua", ref: "p_GWQ1", documents: ["d1"])])
        }

        /// A person of `name` with one entry, `ref` in `volume`, whom its `documents` name.
        static func one(_ number: Int, _ name: String, _ volume: String, _ ref: String, _ documents: [String]) -> Listed {
            Listed(number: number, name: name, entries: [Entry(volume: volume, ref: ref, documents: documents)])
        }

        /// The statements that leave the index with `people` and no one else.
        static func statements(_ people: [Listed]) -> String {
            var sql = ["persons", "person_mentions", "person_rollup_member", "person_rollup"].map { "DELETE FROM \($0);" }
            for person in people {
                let mentions = person.entries.reduce(0) { $0 + $1.documents.count }
                sql.append("INSERT INTO person_rollup (rollup_id, namekey, canonical_name, mention_count, volume_count) VALUES "
                    + "(\(person.number), '\(person.name.lowercased())', '\(person.name)', \(mentions), \(person.entries.count));")
                for entry in person.entries {
                    sql.append("INSERT INTO persons (volume_id, ref, name) VALUES ('\(entry.volume)', '\(entry.ref)', '\(entry.printed ?? person.name)');")
                    sql.append("INSERT INTO person_rollup_member (volume_id, ref, rollup_id) VALUES ('\(entry.volume)', '\(entry.ref)', \(person.number));")
                    sql += entry.documents.map {
                        "INSERT INTO person_mentions (volume_id, document_id, person_ref) VALUES ('\(entry.volume)', '\($0)', '\(entry.ref)');"
                    }
                }
            }
            return sql.joined(separator: "\n")
        }
    }

    /// The synthetic export's documents that name Khrushchev, and the one that names Gresham.
    static let khrushchevs: Set<String> = ["frus1961-63v06/d1", "frus1961-63v06/d2"]
    static let greshams: Set<String> = ["frus1894Nicaragua/d1"]

    /// Writes `people` into the index at `url`, in place of those it holds.
    static func number(_ people: [Listed], in url: URL) throws {
        let index = try SQLiteConnection(url.path, readOnly: false)
        defer { index.close() }
        try index.execute(Listed.statements(people))
    }

    /// `fixture`'s server over the synthetic export with `people` alone, as it serves the index once a job has numbered them.
    static func app(_ fixture: UserDataFixture, holding people: [Listed]) async throws -> some ApplicationProtocol {
        let (server, state) = (fixture.server, try await serving(people, on: fixture))
        return Application(router: ServedRouter(base: .root, router: buildRouter(
            state: state, resources: server.resources, reader: server.reader, userData: fixture.services, base: .root)))
    }

    /// The state of that server, which reads its index again after another connection writes it, as a Standalone one does.
    static func serving(_ people: [Listed], on fixture: UserDataFixture) async throws -> ServerState {
        let files = fixture.server.files
        if !FileManager.default.fileExists(atPath: files.liveIndex.path) { try SyntheticExport().write(to: files.liveIndex) }
        try number(people, in: files.liveIndex)
        let state = ServerState(configuration: ServerConfiguration(mode: .standalone, dataDirectory: files.root))
        await state.openExistingIndex(files: files)
        return state
    }

    /// The address of a search for `name`, by `number`, with no words, or with `keywords`.
    static func link(_ number: Int, _ name: String, keywords: String = "") -> String {
        query(["keywords": [keywords], "personRollupId": [String(number)], "personLabel": [name]])
    }

    static func recall(_ owner: Browser, _ id: String) async throws -> SavedSearch {
        try decode(SavedSearch.self, try await owner.get("/api/v1/me/saved-searches/\(id)"))
    }

    static func ran(_ owner: Browser, _ id: String) async throws -> SavedSearch {
        try decode(SavedSearch.self, try await owner.send(.post, "/api/v1/me/saved-searches/\(id)/run"))
    }

    /// The watermark the owner's search `id` keeps.
    static func mark(_ fixture: UserDataFixture, _ id: String) throws -> SavedSearchFreshness? {
        SavedSearchFreshness.decoded(from: try fixture.store.searchSet(.savedSearches, id: id, of: "owner")?
            .values["freshness_data"]?.text.map { Data($0.utf8) })
    }

    /// A search saved now keeps its person's entry with their number as the index has them, whatever number the address it
    /// is saved from has; one for someone the index doesn't hold, or saved while none is served, is kept as it was asked.
    @Test func aNewSearchKeepsItsPersonsEntry() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        @Sendable func kept(_ owner: Browser, _ query: String) async throws -> SearchParameters {
            let saved = try await SearchSetTests.saved(owner, "A person", query)
            return try await SavedSearchRoutes.savedSearch(saved.id, of: SpaceID(id: "owner"), in: fixture.store).parameters
        }
        let khrushchev = Listed.khrushchev(2)
        try await fixture.app.test(.router) { client in
            let unserved = try await kept(Browser(client: client), Self.link(7, khrushchev.name))
            #expect(unserved.personRollupId == 7 && unserved.personLabel == khrushchev.name && unserved.personAnchor == nil)
        }
        try await Self.app(fixture, holding: [.gresham(1), khrushchev]).test(.router) { client in
            let owner = Browser(client: client)
            for number in [2, 1, 7] {
                let parameters = try await kept(owner, Self.link(number, khrushchev.name))
                #expect(parameters.personRollupId == 2 && parameters.personLabel == khrushchev.name, "from \(number)")
                #expect(parameters.personAnchor == PersonRollupAnchor(volumeId: "frus1961-63v06", ref: "p_KNS2"), "from \(number)")
            }
            let nobody = try await kept(owner, Self.link(1, "Nobody, Here"))
            #expect(nobody.personRollupId == 1 && nobody.personLabel == "Nobody, Here" && nobody.personAnchor == nil)
            let noPerson = try await kept(owner, "keywords=treaties")
            #expect(noPerson.personRollupId == nil && noPerson.personAnchor == nil && noPerson.personLabel == nil)
        }
    }

    /// Two people share a name, and the index comes to give each the other's number: a search saved now finds the one it was
    /// saved for by their entry, where their name and number would find the other.
    @Test func aSearchTellsApartTwoPeopleOfOneName() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        func smiths(_ first: Int, _ second: Int) -> [Listed] {
            [.one(first, "Smith, John", "frus1961-63v06", "p_SJ1", ["d1", "d2"]),
             .one(second, "Smith, John", "frus1894Nicaragua", "p_SJ1", ["d1"])]
        }
        let id = try await Self.app(fixture, holding: smiths(1, 2)).test(.router) { client -> String in
            let owner = Browser(client: client)
            let saved = try await SearchSetTests.saved(owner, "The consul", Self.link(2, "Smith, John"))
            #expect(Set(try await Self.found(owner, Self.query(saved.search))) == Self.greshams)
            #expect(try await Self.ran(owner, saved.id).matchCountAtLastRun == 1)
            return saved.id
        }
        try await Self.app(fixture, holding: smiths(2, 1)).test(.router) { client in
            let owner = Browser(client: client)
            let recalled = try await Self.recall(owner, id)
            #expect(recalled.search["personRollupId"] == ["1"] && recalled.search["personLabel"] == ["Smith, John"])
            #expect(Set(try await Self.found(owner, Self.query(recalled.search))) == Self.greshams)
            #expect(try await SearchSetTests.freshness(owner, id).newResults == nil)
            #expect(try await Self.ran(owner, id).matchCountAtLastRun == 1)
        }
    }

    /// A search's person is merged into another, whose name the index gives the two: the search is for both from then on,
    /// under that name, by the entry it keeps; and so is a link by a name one of their volumes prints. A name that only the
    /// index gave them is no one's now, so a link that has it, and a search saved before one kept an entry, find nothing.
    @Test func aSearchFollowsItsPersonIntoAMerge() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let (gresham, khrushchev) = (Listed.gresham(1), Listed.khrushchev(2))
        let link = Self.link(2, khrushchev.name)
        let (now, before) = try await Self.app(fixture, holding: [gresham, khrushchev]).test(.router) { client -> (String, String) in
            let owner = Browser(client: client)
            let saved = (try await SearchSetTests.saved(owner, "Saved now", link).id, try await SearchSetTests.saved(owner, "Saved before", link).id)
            try await Self.forgetEntry(of: saved.1, in: fixture.store)
            return saved
        }
        let one = Listed(number: 1, name: gresham.name, entries: gresham.entries + khrushchev.entries)
        try await Self.app(fixture, holding: [one]).test(.router) { client in
            let owner = Browser(client: client)
            let both = Self.greshams.union(Self.khrushchevs)
            let recalled = try await Self.recall(owner, now)
            #expect(recalled.search["personRollupId"] == ["1"] && recalled.search["personLabel"] == [gresham.name])
            #expect(Set(try await Self.found(owner, Self.query(recalled.search))) == both)
            #expect(try await Self.ran(owner, now).matchCountAtLastRun == 3)
            #expect(Set(try await Self.found(owner, Self.link(2, "Khrushchev, N. S."))) == both)
            #expect(try await Self.found(owner, link).isEmpty)
            #expect(try await Self.recall(owner, before).search["personLabel"] == [khrushchev.name])
            #expect(try await Self.ran(owner, before).matchCountAtLastRun == nil)
        }
    }

    /// The index comes to hold no one for a search's person, whose number someone else has, or has gathered no one yet: the
    /// search keeps its name and finds nothing, wherever it is read, and no count of it is taken, or kept, or said to be
    /// new. Once it holds them again, under another number, the search is theirs again, and its next count is a baseline.
    @Test(arguments: [[Listed.gresham(1), .one(2, "Kennedy, John F.", "frus1961-63v06", "p_KJF2", ["d1"])], []])
    func aSearchForAPersonTheIndexDoesNotHoldFindsNoOneElse(_ others: [Listed]) async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let name = Listed.khrushchev(2).name
        let (id, collection) = try await Self.app(fixture, holding: [.gresham(1), .khrushchev(2, documents: ["d1"])])
            .test(.router) { client -> (String, String) in
                let owner = Browser(client: client)
                let saved = try await SearchSetTests.saved(owner, "The chairman", Self.link(2, name))
                let collection = try await CollectionTests.made(owner, "The chairman")
                _ = try await CollectionTests.detail(owner, .patch, "/api/v1/me/collections/\(collection.id)",
                                                     try CollectionTests.json(["savedSearchId": saved.id]))
                #expect(try await Self.ran(owner, saved.id).matchCountAtLastRun == 1)
                return (saved.id, collection.id)
            }
        @Sendable func documents(_ owner: Browser) async throws -> (recalled: Set<String>, smart: Set<String>, mapped: Int) {
            let recalled = try await Self.recall(owner, id)
            #expect(recalled.search["personLabel"] == [name] && recalled.notRecalled.isEmpty, "its name kept")
            let smart = try decode(CollectionExportRoutes.Results.self, try await owner.get("/api/v1/me/collections/\(collection)/results"))
            let map = try decode(SemanticMapScopeAnswer.self, try await owner.get("/api/v1/semantic/map/scope?scopeRecord=savedSearch:\(id)"))
            return (Set(try await Self.found(owner, Self.query(recalled.search))),
                    Set(smart.items.map { "\($0.volumeId)/\($0.documentId)" }), map.documentCount)
        }

        try await Self.app(fixture, holding: others).test(.router) { client in
            let owner = Browser(client: client)
            let read = try await documents(owner)
            #expect(read.recalled.isEmpty && read.smart.isEmpty && read.mapped == 0, "\(read)")
            #expect(try await Self.recall(owner, id).search["personRollupId"] == ["2"], "the number it was saved with, for next time")
            let fresh = try await SearchSetTests.freshness(owner, id)
            #expect(fresh.newResults == nil && fresh.savedSearch.matchCountAtLastRun == 1, "the baseline left as it was")
            let ran = try await Self.ran(owner, id)
            #expect(ran.lastRunAt != nil && ran.matchCountAtLastRun == nil, "a run with no count")
            #expect(try await SearchSetTests.freshness(owner, id).newResults == nil)
            #expect(try Self.mark(fixture, id)?.matchCountAtLastRun == nil)
        }
        try await Self.app(fixture, holding: [.one(1, "Baker, Lewis", "frus1894Nicaragua", "p_BL1", ["d1"]), .gresham(2), .khrushchev(3)])
            .test(.router) { client in
                let owner = Browser(client: client)
                let read = try await documents(owner)
                #expect(read.recalled == Self.khrushchevs && read.smart == Self.khrushchevs, "\(read)")
                let fresh = try await SearchSetTests.freshness(owner, id)
                #expect(fresh.newResults == nil && fresh.savedSearch.matchCountAtLastRun == 2, "taken now, and nothing claimed as new")
            }
    }

    /// A search from a Mac's file can hold one volume's id for its person in place of a number. Where one person here has
    /// the id, or one in the volume or of the name the search gives, it is theirs: recalled by their number and name, and
    /// counted so. Where several have it, it runs by the id as it always has, and says that a recall doesn't.
    @Test func aMacsSearchByOneVolumesIdFindsThePersonItStandsFor() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        @Sendable func imported(_ name: String, _ ref: String, label: String? = nil, volume: String? = nil,
                                keywords: String = "") throws -> String {
            var parameters = SearchParameters(keywords: keywords)
            parameters.personRef = ref
            parameters.personLabel = label
            parameters.personAnchor = volume.map { PersonRollupAnchor(volumeId: $0, ref: ref) }
            let search = SavedSearchExport(id: UUID(), name: name, parameters: parameters, createdAt: UserDataFixture.now)
            try fixture.store.addSearchSet(.savedSearches, MacImport.savedSearch(search).values, for: "owner")
            return search.id.uuidString
        }
        let people: [Listed] = [.khrushchev(1), .one(2, "Smith, John", "frus1961-63v06", "p_SJ1", ["d1"]),
                                .one(3, "Smithers, Jane", "frus1894Nicaragua", "p_SJ1", ["d1"])]
        try await Self.app(fixture, holding: people).test(.router) { client in
            let owner = Browser(client: client)
            for (id, number, name, documents) in [
                (try imported("One person's id", "p_KNS2"), 1, "Khrushchev, Nikita Sergeyevich", Self.khrushchevs),
                (try imported("In a volume", " p_SJ1 ", volume: "frus1894Nicaragua"), 3, "Smithers, Jane", Self.greshams),
                (try imported("Of a name", "p_SJ1", label: "Smith, John"), 2, "Smith, John", ["frus1961-63v06/d1"]),
            ] as [(String, Int, String, Set<String>)] {
                let recalled = try await Self.recall(owner, id)
                #expect(recalled.search["personRollupId"] == [String(number)] && recalled.search["personLabel"] == [name])
                #expect(recalled.notRecalled.isEmpty && recalled.search["personRef"] == nil)
                #expect(Set(try await Self.found(owner, Self.query(recalled.search))) == documents, "\(name)")
                #expect(try await Self.ran(owner, id).matchCountAtLastRun == documents.count)
                #expect(try Self.mark(fixture, id)?.countedByPerson == true, "\(name)")
            }
            let several = try imported("Two people's id", "p_SJ1")
            let recalled = try await Self.recall(owner, several)
            #expect(recalled.notRecalled == ["personRef"] && recalled.search["personRollupId"] == nil)
            #expect(try await Self.ran(owner, several).matchCountAtLastRun == 2, "both people's documents, by the id they share")
            #expect(try Self.mark(fixture, several)?.countedByPerson == nil)
            // One no volume here has stands for no one, and runs by the id too, which finds nothing.
            let none = try imported("No one's id", "p_ZZZ9")
            #expect(try await Self.recall(owner, none).notRecalled == ["personRef"])
            #expect(try await Self.ran(owner, none).matchCountAtLastRun == 0 && Self.mark(fixture, none)?.countedByPerson == nil)
            // An id with nothing in it is none, as the app reads one.
            let blank = try imported("No id", " ", keywords: "treaties")
            #expect(try await Self.recall(owner, blank).notRecalled.isEmpty)
            #expect(try await Self.ran(owner, blank).matchCountAtLastRun == 2 && Self.mark(fixture, blank)?.countedByPerson == nil)
        }
    }

    /// A run's mark says that its count is of a person found in the index, in a person's own space and in a team's, where
    /// each member's is their own. A baseline counted by a number, as each server kept until it looked for the person, is
    /// not compared with one: the count now takes its place, and nothing is said to be new.
    @Test(arguments: UserStoreKind.available)
    func aCountOfAPersonIsMarkedInEachSpace(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (store, cuba) = (fixture.store, fixture.cuba)
        try await fixture.app.test(.router) { client in
            for (person, space, root) in [("maren", "maren", "/api/v1/me"), ("eli", cuba, "/api/v1/spaces/\(cuba)")] {
                func ask<Answer: Decodable>(_ type: Answer.Type, _ path: String, _ body: String? = nil) async throws -> Answer {
                    try decode(type, try await fixture.ask(client, person, .post, "\(root)/saved-searches\(path)", body))
                }
                func saved(_ name: String, _ query: String) async throws -> String {
                    try await ask(SavedSearch.self, "", try CollectionTests.json(["name": name, "search": query])).id
                }
                func mark(_ id: String) throws -> SavedSearchFreshness? {
                    let kept = space == cuba ? try store.memberSearchRun(of: id, by: person, in: space)
                        : try store.searchSet(.savedSearches, id: id, of: space)?.values["freshness_data"]?.text
                    return SavedSearchFreshness.decoded(from: kept.map { Data($0.utf8) })
                }
                func keep(_ mark: SavedSearchFreshness, _ id: String) throws {
                    let kept = String(decoding: try #require(mark.encoded), as: UTF8.self)
                    if space == cuba {
                        try store.keepMemberSearchRun(kept, of: id, by: person, in: space)
                    } else {
                        try store.updateSearchSet(.savedSearches, id: id, ["freshness_data": .text(kept)], for: space)
                    }
                }

                let search = try await saved("The chairman", Self.link(1, "Khrushchev, Nikita Sergeyevich"))
                #expect(try await ask(SavedSearch.self, "/\(search)/run").matchCountAtLastRun == 2)
                var counted = try #require(try mark(search))
                #expect(counted.countedByPerson == true && counted.matchCountAtLastRun == 2, "\(space)")

                try keep(SavedSearchFreshness(lastRunAt: CastFixture.now, matchCountAtLastRun: 1, indexedVolumeCountAtLastRun: 2), search)
                let older = try await ask(SavedSearchFreshnessResult.self, "/\(search)/freshness")
                #expect(older.newResults == nil && older.savedSearch.matchCountAtLastRun == 2, "\(space): not compared, and taken again")
                #expect(older.savedSearch.lastRunAt == UserStoreDate.text(CastFixture.now), "\(space): a baseline, not a run")
                #expect(try mark(search) == counted, "\(space): marked as a person's")

                counted.matchCountAtLastRun = 1
                try keep(counted, search)
                #expect(try await ask(SavedSearchFreshnessResult.self, "/\(search)/freshness").newResults == 1, "\(space): compared with a person's")

                let words = try await saved("Treaties", "keywords=treaties")
                _ = try await ask(SavedSearch.self, "/\(words)/run")
                #expect(try mark(words)?.countedByPerson == nil && mark(words)?.matchCountAtLastRun == 2, "\(space): for no one")
            }
        }
    }

    /// A link that carries a person's name finds them on each route that reads a keyword search's address, whoever has the
    /// number beside it now, or no one, and inside a working corpus. A number alone is whoever has it, as it always was; and
    /// a name no one here has finds nothing.
    @Test func aLinkFindsItsPersonOnTheRoutesThatReadOne() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let name = Listed.khrushchev(2).name
        try await Self.app(fixture, holding: [.gresham(1), .khrushchev(2)]).test(.router) { client in
            let owner = Browser(client: client)
            for (query, documents) in [
                (Self.link(2, name), Self.khrushchevs), (Self.link(1, name), Self.khrushchevs), (Self.link(0, name), Self.khrushchevs),
                (Self.link(9, "Khrushchev, N. S."), Self.khrushchevs), (Self.link(1, "Nobody, Here"), Set()),
                ("keywords=&personRollupId=1", Self.greshams),
            ] as [(String, Set<String>)] {
                #expect(Set(try await Self.found(owner, query)) == documents, "\(query)")
            }

            // Gresham's number with Khrushchev's name, and a word that Khrushchev's documents have and Gresham's lacks.
            let link = Self.link(1, name, keywords: "negotiating")
            let posted = try await client.execute(uri: "/api/v1/search", method: .post, body: ByteBuffer(string: link))
            #expect(try decode(SearchResultList.self, posted).total == 2)
            let years = try decode(SearchFacetSection.self, try await owner.get("/api/v1/search/facets?\(link)&section=years"))
            #expect(years.rows.map { "\($0.key) \($0.count)" } == ["1960 2"])
            let chosen = try decode(SearchFacetSelection.self, try await owner.get("/api/v1/search/facets/selection?\(link)&section=years&include=1960"))
            #expect(chosen.keys == ["1960"])
            let collocates = try decode(SearchCollocates.self, try await owner.get("/api/v1/search/collocates?\(link)"))
            #expect(collocates.reason == "noNeighboursAboveFloor", "too few words in its two documents, where one that finds none says noMatches")
            let timeline = try decode(SearchTimeline.self, try await owner.get("/api/v1/search/timeline?\(link)"))
            #expect(timeline.years.map { "\($0.year) \($0.count)" } == ["1960 2"])
            #expect(try decode(SearchConcordance.self, try await owner.get("/api/v1/search/concordance?\(link)")).documentsOnPage == 2)
            let inspected = try decode(SearchInspection.self, try await owner.get("/api/v1/search/inspect?\(link)&scopedCounts=true"))
            #expect(inspected.inspection?.operands.map(\.scopedCount) == [2])
            let held = try await owner.get("/api/v1/search/held?within=\(SearchWithinTests.encoded(link))")
            #expect(try decode(HeldListSummary.self, held).rows == 2)
            _ = try await WordCloudRouteTests.tag(owner, "Talks", on: [("frus1961-63v06", "d1"), ("frus1961-63v06", "d2"), ("frus1894Nicaragua", "d1")])
            let tags = try decode(SearchTagCounts.self, try await owner.get("/api/v1/me/search/tags?\(link)"))
            #expect(tags.items.map(\.count) == [2])
            let capture = try await SearchSetTests.capture(owner, "/api/v1/me/working-corpora/capture", ["search": link])
            #expect(try decode(CorpusCapturePreview.self, capture).documentCount == 2)
            let recorded = try await owner.send(.post, "/api/v1/me/history/searches", try CollectionTests.json(["search": link]))
            #expect(try decode(RecordedSearchRun.self, recorded).search?.resultCount == 2, "\(String(buffer: recorded.body))")

            // Inside a corpus of one of the two, which the same link makes, and a search saved inside it.
            let corpus = try await SearchSetTests.corpus(owner, "The first", Self.link(1, name), reviewed: ["frus1961-63v06/d2"])
            let inside = "\(Self.link(1, name))&workingCorpusId=\(corpus.id)"
            #expect(try await Self.found(owner, inside) == ["frus1961-63v06/d1"])
            let saved = try await SearchSetTests.saved(owner, "Inside it", inside)
            let kept = try await Self.held(saved.id, in: fixture.store)
            #expect(kept.personRollupId == 2 && kept.personAnchor == PersonRollupAnchor(volumeId: "frus1961-63v06", ref: "p_KNS2"))
            #expect(try await Self.ran(owner, saved.id).matchCountAtLastRun == 1)
        }
    }

    /// A link finds its person in a search by meaning, and in one within a list it holds; and so does what is kept or counted
    /// of each: a capture, a row of the history and My Tags. A name no one here has finds nothing in either.
    @Test func aLinkFindsItsPersonByMeaningAndWithinAList() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let vectors = try await MeaningSearchTests.warmed(fixture)
        let directory = try TemporaryDirectory()
        let encoder = try MeaningSearchTests.standIn(directory)
        try await MeaningSearchTests.app(fixture, encoder: encoder, vectors: vectors).test(.router) { client in
            let owner = Browser(client: client)
            // Inside a corpus a search by meaning ranks every member, here each document the server holds.
            let corpus = try await SearchSetTests.corpus(owner, "All three", "keywords=canal%20OR%20treaties")
            #expect(corpus.documentCount == 3)
            // The list holds all three too, the one that doesn't name the person among them.
            let list = "keywords=canal%20OR%20treaties"
            let encoded = SearchWithinTests.within(list)
            #expect(try await SearchWithinTests.held(owner, list).rows == 3)
            func keys(_ items: [SearchItem]) -> Set<String> { Set(items.map { "\($0.volumeId)/\($0.documentId)" }) }
            let nobody = Self.link(9, "Nobody, Here", keywords: SearchWithinTests.question)
            #expect(try await MeaningSearchTests.meaning(owner, "\(nobody)&workingCorpusId=\(corpus.id)").items.isEmpty)
            #expect(try await SearchWithinTests.layer(owner, "\(nobody)&\(encoded)").items.isEmpty)

            // A number no one has here, with the name of the one person the export gathers.
            let link = Self.link(9, "Khrushchev, Nikita Sergeyevich", keywords: SearchWithinTests.question)
            let inside = "\(link)&workingCorpusId=\(corpus.id)"
            #expect(keys(try await MeaningSearchTests.meaning(owner, inside).items) == Self.khrushchevs)
            #expect(keys(try await SearchWithinTests.layer(owner, "\(link)&\(encoded)").items) == Self.khrushchevs)
            _ = try await WordCloudRouteTests.tag(owner, "Talks", on: [("frus1961-63v06", "d1"), ("frus1961-63v06", "d2"), ("frus1894Nicaragua", "d1")])
            for (what, link, how, query) in [("by meaning", inside, ["mode": "meaning"], "mode=meaning"), ("within a list", link, ["within": list], encoded)] {
                let search = ["search": link].merging(how) { $1 }
                let capture = try await SearchSetTests.capture(owner, "/api/v1/me/working-corpora/capture", search)
                #expect(try decode(CorpusCapturePreview.self, capture).documentCount == 2, "\(what): \(String(buffer: capture.body))")
                let recorded = try await owner.send(.post, "/api/v1/me/history/searches", try CollectionTests.json(search))
                #expect(try decode(RecordedSearchRun.self, recorded).search?.resultCount == 2, "\(what): \(String(buffer: recorded.body))")
                let tags = try decode(SearchTagCounts.self, try await owner.get("/api/v1/me/search/tags?\(link)&\(query)"))
                #expect(tags.items.map(\.count) == [2], "\(what)")
            }
        }
        await encoder.shutdown()
    }

    /// An index whose people can't be read: a search that an address says for a person is refused, rather than answered for
    /// whoever has its number. A saved one is listed as it was kept, and a run of it takes no count; and one for no one is
    /// answered.
    @Test func aSearchForAPersonIsRefusedWhenPeopleCannotBeRead() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let name = Listed.khrushchev(2).name
        try await Self.app(fixture, holding: [.gresham(1), .khrushchev(2)]).test(.router) { client in
            let owner = Browser(client: client)
            let saved = try await SearchSetTests.saved(owner, "The chairman", Self.link(2, name))
            #expect(try await Self.ran(owner, saved.id).matchCountAtLastRun == 2)
            let index = try SQLiteConnection(fixture.server.files.liveIndex.path, readOnly: false)
            try index.execute("DROP TABLE person_rollup_member")
            index.close()

            let refused = try await owner.get("/api/v1/search?\(Self.link(1, name))")
            #expect(refused.status == .internalServerError && problemCode(refused) == "INTERNAL_ERROR")
            let recalled = try await Self.recall(owner, saved.id)
            #expect(recalled.search["personRollupId"] == ["2"] && recalled.search["personLabel"] == [name])
            let ran = try await Self.ran(owner, saved.id)
            #expect(ran.lastRunAt != nil && ran.matchCountAtLastRun == nil)
            #expect(try await Self.found(owner, "keywords=treaties").count == 2)
        }
    }

    // MARK: The rule itself

    /// A reader's store over the synthetic export's index, holding `people` alone, which `number(_:in:)` can number again.
    static func people(_ people: [Listed], in directory: TemporaryDirectory) throws -> (store: PersonMentionStore, url: URL) {
        let url = directory.url.appendingPathComponent("people.db")
        try SyntheticExport().write(to: url)
        try number(people, in: url)
        return (try PersonMentionStore(databaseURL: url), url)
    }

    static func search(_ number: Int?, _ name: String?, _ anchor: PersonRollupAnchor? = nil) -> SearchParameters {
        var parameters = SearchParameters(keywords: "treaties")
        parameters.personRollupId = number
        parameters.personLabel = name
        parameters.personAnchor = anchor
        return parameters
    }

    /// The entry a new search keeps is the one most documents name its person by, the first in order of volume of two that as
    /// many do; and one it was given, where that is theirs.
    @Test func aNewSearchKeepsTheEntryMostDocumentsNameItsPersonBy() async throws {
        let directory = try TemporaryDirectory()
        let baker = Listed(number: 2, name: "Baker, Edwin", entries: [
            .init(volume: "frus1969-76v01", ref: "p_BE3", printed: "Baker, E.", documents: ["d1", "d2"]),
            .init(volume: "frus1961-63v06", ref: "p_BE2", documents: ["d1", "d2"]),
            .init(volume: "frus1894Nicaragua", ref: "p_BE1", documents: ["d1"]),
        ])
        let (people, _) = try Self.people([.gresham(1), baker], in: directory)
        let (main, first) = (PersonRollupAnchor(volumeId: "frus1961-63v06", ref: "p_BE2"), PersonRollupAnchor(volumeId: "frus1894Nicaragua", ref: "p_BE1"))
        #expect(await SearchPerson.saving(Self.search(7, baker.name), among: people) == Self.search(2, baker.name, main))
        #expect(await SearchPerson.saving(Self.search(2, baker.name, first), among: people) == Self.search(2, baker.name, first))
        let theirs = PersonRollupAnchor(volumeId: "frus1894Nicaragua", ref: "p_GWQ1")
        #expect(await SearchPerson.saving(Self.search(1, baker.name, theirs), among: people) == Self.search(2, baker.name, main), "another's entry")
    }

    /// A recall's address has no field for a person's entry, so its name must find them by itself: the one kept where it
    /// does, and their own where it doesn't. One kept with an entry and no name, for someone the index doesn't hold, says a
    /// number no one has, since by the kept number alone it would be whoever has it.
    @Test func aRecallNamesItsPersonByANameThatFindsThem() async throws {
        let directory = try TemporaryDirectory()
        let (people, _) = try Self.people([.gresham(1), .khrushchev(2)], in: directory)
        let (name, printed) = ("Khrushchev, Nikita Sergeyevich", "Khrushchev, N. S.")
        let entry = PersonRollupAnchor(volumeId: "frus1961-63v06", ref: "p_KNS2")
        let gone = PersonRollupAnchor(volumeId: "frus1961-63v06", ref: "p_ZZZ9")
        for (asked, number, label) in [
            (Self.search(1, name), 2, name), (Self.search(2, printed), 2, printed), (Self.search(1, printed), 2, printed),
            (Self.search(-1, name), 2, name), (Self.search(2, nil), 2, name), (Self.search(1, nil, entry), 2, name),
            (Self.search(1, " ", entry), 2, name), (Self.search(2, " ", entry), 2, name),
            // Its name is no longer one of theirs, as after a correction to the volume it came from.
            (Self.search(2, "Khrushchev, Nikita", entry), 2, name), (Self.search(1, "Khrushchev, Nikita", entry), 2, name),
            // No one here: what was kept, for another index to find them by.
            (Self.search(1, "Nobody, Here"), 1, "Nobody, Here"), (Self.search(1, "Nobody, Here", gone), 1, "Nobody, Here"),
            (Self.search(1, nil, gone), SearchPerson.nobody, nil), (Self.search(1, " ", gone), SearchPerson.nobody, " "),
        ] as [(SearchParameters, Int, String?)] {
            let said = await SearchPerson.recalling(asked, among: people)
            #expect(said.personRollupId == number && said.personLabel == label, "\(asked.personRollupId ?? 0) \(asked.personLabel ?? "no name")")
        }
        #expect(SearchRequest.formFields(await SearchPerson.recalling(Self.search(1, nil, gone), among: people))["personRollupId"] == ["0"],
                "a number the API takes, and no one has")
        // With no index served, each is said as it was kept, but for one a number alone would find.
        #expect(await SearchPerson.recalling(Self.search(1, name), among: nil) == Self.search(1, name))
        #expect(await SearchPerson.recalling(Self.search(1, nil, entry), among: nil).personRollupId == SearchPerson.nobody)
        #expect(await SearchPerson.recalling(Self.search(nil, nil), among: people) == Self.search(nil, nil))
    }

    /// A search found again keeps the name it was given while its person has the number it holds. Once they have another, one
    /// that kept their entry takes their own name, which a merge can have changed, as the app's does; one that kept no entry
    /// goes on by the name it has, which is one of theirs. One with no name, or only a space for one, takes theirs.
    @Test func aSearchKeepsTheNameItWasGivenUntilItsPersonIsNumberedAgain() async throws {
        let directory = try TemporaryDirectory()
        let (people, _) = try Self.people([.gresham(1), .khrushchev(2)], in: directory)
        let (name, printed) = ("Khrushchev, Nikita Sergeyevich", "Khrushchev, N. S.")
        let entry = PersonRollupAnchor(volumeId: "frus1961-63v06", ref: "p_KNS2")
        for (asked, label) in [(Self.search(2, printed, entry), printed), (Self.search(1, printed, entry), name),
                               (Self.search(1, printed), printed), (Self.search(2, "", entry), name), (Self.search(2, " ", entry), name)] {
            let person = try await SearchPerson.find(asked, among: people)
            #expect(person.standing == .found && person.name == name && person.parameters == Self.search(2, label, entry))
        }
        // An entry alone is no one's filter.
        #expect(try await SearchPerson.find(Self.search(nil, nil, entry), among: people).parameters == Self.search(nil, nil))
    }

    /// Before the index has gathered anyone a search runs by no one's number, since people can be gathered between the look
    /// for its person and the search itself, and someone else be given the number it holds. It is saved and recalled as it
    /// is, for its person to be looked for once they are. An index whose volumes list no one has no one to gather, and is
    /// told apart: they don't name the person.
    @Test func aSearchRunsByNoOnesNumberUntilPeopleAreGathered() async throws {
        let directory = try TemporaryDirectory()
        let (people, url) = try Self.people([], in: directory)
        let (name, entry) = ("Khrushchev, Nikita Sergeyevich", PersonRollupAnchor(volumeId: "frus1961-63v06", ref: "p_KNS2"))
        let asked = Self.search(2, name, entry)
        for standing in [SearchPerson.Standing.notHere, .notGathered] {
            let person = try await SearchPerson.find(asked, among: people)
            #expect(person.standing == standing && person.parameters == Self.search(SearchPerson.nobody, name, entry))
            #expect(await SearchPerson.recalling(asked, among: people) == asked)
            #expect(await SearchPerson.saving(asked, among: people) == asked)
            // A volume's list of persons is read, and the people in it are yet to be gathered.
            let index = try SQLiteConnection(url.path, readOnly: false)
            try index.execute("INSERT OR IGNORE INTO persons (volume_id, ref, name) VALUES ('frus1961-63v06', 'p_KNS2', 'Khrushchev, N. S.')")
            index.close()
        }
    }

    /// Everyone is numbered again while a search runs, between its person's being found and its documents' being read: it is
    /// run again for the same person, so what is kept of it is never someone else's.
    @Test func aSearchIsRunAgainWhenEveryoneIsNumberedAgainMeanwhile() async throws {
        let directory = try TemporaryDirectory()
        let (people, url) = try Self.people([.gresham(1), .khrushchev(2)], in: directory)
        let index = try SQLiteConnection(url.path, readOnly: true)
        defer { index.close() }
        var runs: [Int?] = []
        let documents = try await SearchPerson.running(Self.search(2, "Khrushchev, Nikita Sergeyevich"), among: people) { person in
            if runs.isEmpty { try Self.number([.khrushchev(1), .gresham(2)], in: url) }
            runs.append(person.parameters.personRollupId)
            return try index.query("""
                SELECT m.volume_id || '/' || m.document_id FROM person_mentions m
                JOIN person_rollup_member r ON r.volume_id = m.volume_id AND r.ref = m.person_ref WHERE r.rollup_id = ?
                """, [.integer(Int64(try #require(person.parameters.personRollupId)))]).compactMap { $0.first?.text }
        }
        #expect(runs == [2, 1] && Set(documents) == Self.khrushchevs, "\(runs) \(documents)")
    }

    /// A list held to search within can be for a person of its own. Everyone is numbered again once the list has found them,
    /// before its documents are read: it is held again for the same person, so what is kept or counted of the layer, a
    /// capture, a row of the history or My Tags, is never of someone else's documents.
    @Test func aHeldListIsHeldAgainWhenEveryoneIsNumberedAgainMeanwhile() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let (server, index) = (fixture.server, fixture.server.files.liveIndex)
        let provider = ServedIndexProvider(state: try await Self.serving([.gresham(1), .khrushchev(2)], on: fixture),
                                           resources: server.resources, volumesDirectory: server.files.volumesDirectory)
        let directory = try TemporaryDirectory()
        let encoder = try MeaningSearchTests.standIn(directory)
        let engine = MeaningSearchRoutes.MeaningEngine(encoder: encoder, vectors: try await MeaningSearchTests.warmed(fixture))
        let numbers = Mutex<[Int]>([])
        let searcher = LayerUser(user: { _ in nil }, inside: { _, parameters, _, served in
            let found = try await SearchPerson.find(parameters, among: served.persons).parameters
            guard let number = found.personRollupId else { return found }
            let first = numbers.withLock { $0.append(number); return $0.count == 1 }
            if first { try Self.number([.khrushchev(1), .gresham(2)], in: index) }
            return found
        })
        let list = try HeldListRequest(Self.link(2, "Khrushchev, Nikita Sergeyevich"))
        let asked = try SearchRequest(form: try FormQuery(SearchWithinTests.questionField))
        let layer = try await SearchWithinRoutes.run(asked, within: list, searcher: searcher, provider: provider,
                                                     resources: server.resources, engine: engine)
        #expect(numbers.withLock { $0 } == [2, 1] && Set(layer.rows.map(\.id)) == Self.khrushchevs, "\(layer.rows.map(\.id))")
        await encoder.shutdown()
    }

    /// An index whose people can't be read finds no one, and says so, where the number a search holds could be someone
    /// else's by now: the search isn't run by it. One saved or recalled meanwhile is as it was.
    @Test func aSearchIsNotRunByItsNumberWhenPeopleCannotBeRead() async throws {
        let directory = try TemporaryDirectory()
        let (people, url) = try Self.people([.gresham(1), .khrushchev(2)], in: directory)
        let index = try SQLiteConnection(url.path, readOnly: false)
        try index.execute("DROP TABLE person_rollup_member")
        index.close()
        let asked = Self.search(1, "Khrushchev, Nikita Sergeyevich")
        await #expect(throws: PersonMentionError.self) { _ = try await SearchPerson.find(asked, among: people) }
        #expect(await SearchPerson.saving(asked, among: people) == asked)
        #expect(await SearchPerson.recalling(asked, among: people) == asked)
    }
}
