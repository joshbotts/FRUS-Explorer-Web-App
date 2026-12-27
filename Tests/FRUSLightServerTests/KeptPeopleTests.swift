// An address of Person Analytics stays with the people it was made for (PLAN's S42a), as a search does (SearchPersonTests).
// The index numbers everyone again whenever a volume is added or removed, or people are merged or separated, so a kept
// comparison, and a kept network, would otherwise come to be of other people. First, a Standalone server's library gains a
// volume, and on another two other people are merged: the comparison, its figures and its table, and the network, are
// the same people's before and after, while an address with numbers alone is for whoever has them now, as it always was.
// Then, over the synthetic export with people of the tests' own: someone the volumes list no one by the name of, who is
// left out and named, someone whose own name has changed, two of the people merged into one, an index that has gathered no
// one yet, people numbered again while a comparison is computed, and a series kept from before they were; and what an
// address may say of a person.

@testable import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite(.timeLimit(.minutes(5))) struct KeptPeopleTests {
    typealias Listed = SearchPersonTests.Listed

    /// A person as an address keeps them.
    static func said(_ number: Int, _ name: String) -> String {
        "\(number) \(name)".addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
    }

    static func comparison(_ owner: Browser, _ query: String) async throws -> PersonAnalyticsAnswer {
        try decode(PersonAnalyticsAnswer.self, try await owner.get("/api/v1/analytics/people?\(query)"))
    }

    static func network(_ owner: Browser, _ focus: String) async throws -> PersonNetworkAnswer {
        try decode(PersonNetworkAnswer.self, try await owner.get("/api/v1/analytics/people/network?focus=\(focus)"))
    }

    // MARK: A server whose people are numbered again

    /// What an address of Person Analytics shows, with no number in it.
    struct Shown: Equatable {
        let people: [String]
        let points: [String]
        let together: [String]
        /// The rows of the chart's CSV, without the statement above them, which counts the volumes indexed, and without its
        /// column of the people's numbers.
        let table: [String]
        let focus: String
        let partners: [String]

        init(_ owner: Browser, people query: String, focus: String) async throws {
            let answer = try await comparison(owner, query)
            people = answer.comparison.people.map(\.name)
            points = answer.comparison.points.map { "\($0.name) \($0.period) \($0.value)" }
            together = answer.relationship?.points.map { "\($0.period) \($0.coMentions)" } ?? []
            #expect(answer.comparison.missing.isEmpty && answer.comparison.missingNote == nil)
            let csv = String(buffer: try await owner.get("/api/v1/analytics/people/export?chart=trajectories&timeZone=UTC&\(query)").body)
            table = answer.comparison.people.reduce(csv) { table, person in
                table.replacingOccurrences(of: "\"\(person.name)\",\(person.rollupId),", with: "\"\(person.name)\",")
            }.split(separator: "\n").filter { !$0.hasPrefix("#") }.map(String.init)
            let graph = try await network(owner, focus)
            self.focus = graph.focus.name
            partners = graph.nodes.map { "\($0.name) \($0.sharedWithFocus)" }
        }
    }

    /// Keeps a comparison of Kissinger with Sadat, and Kissinger's network, on a server that holds one volume, has `renumber`
    /// give their numbers to others, and expects the two addresses to show what they showed before.
    static func expectKept(_ after: String, renumber: @Sendable (CorrectionRouteTests.Standalone, Browser) async throws -> Void) async throws {
        let server = try await CorrectionRouteTests.Standalone(volumes: [SearchPersonTests.volume]).indexed()
        defer { withExtendedLifetime(server) {} }
        try await server.app.test(.router) { client in
            let owner = Browser(client: client)
            let list = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            let (kissinger, sadat) = (try CorrectionRouteTests.person("Kissinger", in: list), try CorrectionRouteTests.person("Sadat", in: list))
            let kept = "people=\(said(kissinger.rollupId, kissinger.name))&people=\(said(sadat.rollupId, sadat.name))"
            let before = try await Shown(owner, people: kept, focus: said(kissinger.rollupId, kissinger.name))
            #expect(before.people == [kissinger.name, sadat.name] && before.focus == kissinger.name)
            #expect(!before.points.isEmpty && !before.together.isEmpty && !before.table.isEmpty && before.partners.count > 1, "\(before)")
            // By their numbers alone, the same two.
            let numbers = "people=\(kissinger.rollupId)&people=\(sadat.rollupId)"
            #expect(try await Shown(owner, people: numbers, focus: String(kissinger.rollupId)) == before)

            try await renumber(server, owner)
            let now = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            for person in [kissinger, sadat] {
                #expect(try CorrectionRouteTests.person(person.name, in: now).rollupId != person.rollupId, "\(person.name) is numbered again")
            }
            #expect(try await Shown(owner, people: kept, focus: said(kissinger.rollupId, kissinger.name)) == before, "after \(after)")
            // A number alone is for whoever has it now, as in every address from before the people had names.
            let holders = Dictionary(uniqueKeysWithValues: now.sections.flatMap(\.people).map { ($0.rollupId, $0.name) })
            let alone = try await comparison(owner, numbers).comparison
            #expect(alone.people.map(\.name) == [kissinger, sadat].compactMap { holders[$0.rollupId] } && alone.missingNote == nil)
            #expect(try await network(owner, String(kissinger.rollupId)).focus.name == holders[kissinger.rollupId])
        }
    }

    /// The library gains a volume, which numbers its people again.
    @Test func aComparisonAndANetworkKeepTheirPeopleWhenTheLibraryGainsAVolume() async throws {
        try await Self.expectKept("the volume") { server, _ in
            try RepositoryFiles.mountTEI([SearchPersonTests.added], at: server.users.server.files.volumesDirectory)
            _ = try await server.indexer.index(.asked([SearchPersonTests.added]), requestedBy: nil)
            await server.users.jobs.waitUntilIdle()
        }
    }

    /// Two other people are merged, which numbers those after them again.
    @Test func aComparisonAndANetworkKeepTheirPeopleWhenTwoOthersAreMerged() async throws {
        try await Self.expectKept("the merge") { _, owner in
            let list = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            let merged = try await owner.send(.post, "/api/v1/me/people/merges",
                                              #"{"rollupId": 1, "otherRollupId": 2, "version": "\#(list.version)"}"#)
            #expect(try decode(CorrectionOutcome.self, merged).state == "applied")
        }
    }

    // MARK: People of the tests' own

    /// Someone the volumes list no one by the name of is left out, and said to be, whoever has their number; the network
    /// refuses them so. A number no one has is left out alone, as it always was.
    @Test func someoneNoVolumeListsIsLeftOutAndNamed() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let khrushchev = Listed.khrushchev(2)
        try await SearchPersonTests.app(fixture, holding: [.gresham(1), khrushchev]).test(.router) { client in
            let owner = Browser(client: client)
            let one = try await Self.comparison(owner, "people=\(Self.said(1, "Baker, Lewis"))&people=\(Self.said(1, khrushchev.name))").comparison
            #expect(one.people == [.init(rollupId: 2, name: khrushchev.name)] && one.missing == [1])
            #expect(one.missingNote == "The comparison leaves out “Baker, Lewis,” because this server’s volumes list no one by that name.")
            #expect(one.points.map { "\($0.name) \($0.period) \($0.value)" } == ["\(khrushchev.name) 1960 2.0"])
            let several = try await Self.comparison(owner, "people=\(Self.said(1, "Baker, Lewis"))&people=9&people=\(Self.said(4, "Who?"))").comparison
            #expect(several.people.isEmpty && several.missing == [1, 9, 4] && several.points.isEmpty)
            #expect(several.missingNote == "The comparison leaves out “Baker, Lewis” and “Who?” because this server’s volumes list no one by those names.")
            let alone = try await Self.comparison(owner, "people=9").comparison
            #expect(alone.missing == [9] && alone.missingNote == nil)
            // Its CSV and its figure are for whom it finds too, and there are none where that is no one.
            for file in ["export", "plate"] {
                let path = "/api/v1/analytics/people/\(file)?chart=trajectories&people="
                #expect(problemCode(try await owner.get(path + Self.said(1, "Baker, Lewis"))) == "NOTHING_TO_EXPORT", "\(file)")
                #expect(try await owner.get(path + Self.said(1, khrushchev.name)).status == .ok, "\(file)")
            }
            // The comma that a few of the volumes' lists leave at a name's end is not the sentence's.
            for (people, sentence) in [
                (["Adams, Jon “Tom,”"], "“Adams, Jon “Tom”,” because this server’s volumes list no one by that name."),
                (["Hart, Donald F.,", "Adams, Jon “Tom,”"],
                 "“Hart, Donald F.” and “Adams, Jon “Tom”,” because this server’s volumes list no one by those names."),
            ] {
                let query = people.map { "people=\(Self.said(1, $0))" }.joined(separator: "&")
                #expect(try await Self.comparison(owner, query).comparison.missingNote == "The comparison leaves out \(sentence)")
            }
            for (focus, detail) in [(Self.said(1, "Baker, L."), "This server’s volumes list no one by the name “Baker, L.”"),
                                    (Self.said(1, "Baker, Lewis"), "This server’s volumes list no one by the name “Baker, Lewis.”"),
                                    (Self.said(1, "Hart, Donald F.,"), "This server’s volumes list no one by the name “Hart, Donald F.”"),
                                    ("9", "No person of the served index has the rollup id 9.")] {
                let refused = try problem(try await owner.get("/api/v1/analytics/people/network?focus=\(focus)"), .notFound)
                #expect(refused.code == "PERSON_NOT_FOUND" && refused.detail == detail, "\(focus)")
            }
        }
    }

    /// An address keeps a name and no entry, so it has a search address's limit. Once its person's own name changes, as a
    /// merge or a volume removed can change it, it goes on finding them while a volume prints the name it keeps, and finds no
    /// one after that, not whoever has the number.
    @Test func anAddressFindsNoOneOnceNothingHasTheNameItKeeps() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let kept = Self.said(2, "Khrushchev, Nikita Sergeyevich")
        func renamed(printing name: String) -> Listed {
            Listed(number: 1, name: "Khrushchev, N.", entries: [.init(volume: "frus1961-63v06", ref: "p_KNS2", printed: name, documents: ["d1"])])
        }
        for (printed, found) in [("Khrushchev, Nikita Sergeyevich", true), ("Khrushchev, N. S.", false)] {
            try await SearchPersonTests.app(fixture, holding: [renamed(printing: printed), .gresham(2)]).test(.router) { client in
                let owner = Browser(client: client)
                let answer = try await Self.comparison(owner, "people=\(kept)").comparison
                #expect(answer.people == (found ? [.init(rollupId: 1, name: "Khrushchev, N.")] : []) && answer.missing == (found ? [] : [2]), "\(printed)")
                let network = try await owner.get("/api/v1/analytics/people/network?focus=\(kept)")
                #expect(found ? network.status == .ok : problemCode(network) == "PERSON_NOT_FOUND", "\(printed)")
            }
        }
    }

    /// A name a volume prints finds the person as their own does; and two of a comparison's people whom a curator has since
    /// merged are one, compared once.
    @Test func twoOfItsPeopleWhoAreOneNowAreComparedOnce() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let (gresham, khrushchev) = (Listed.gresham(1), Listed.khrushchev(2))
        let kept = "people=\(Self.said(2, "Khrushchev, N. S."))&people=\(Self.said(1, gresham.name))"
        try await SearchPersonTests.app(fixture, holding: [gresham, khrushchev]).test(.router) { client in
            let answer = try await Self.comparison(Browser(client: client), kept)
            #expect(answer.comparison.people.map(\.name) == [khrushchev.name, gresham.name] && answer.relationship != nil)
        }
        let one = Listed(number: 1, name: gresham.name, entries: gresham.entries + khrushchev.entries)
        try await SearchPersonTests.app(fixture, holding: [one]).test(.router) { client in
            let answer = try await Self.comparison(Browser(client: client), kept)
            #expect(answer.comparison.people == [.init(rollupId: 1, name: gresham.name)] && answer.relationship == nil)
            #expect(answer.comparison.missing.isEmpty && answer.comparison.points.map(\.period) == [1894, 1960])
        }
    }

    /// While the index has yet to gather the people its volumes list, it can't be said that they list no one by a name, as
    /// it can where they list no one at all.
    @Test func anIndexThatHasGatheredNoOneSaysSo() async throws {
        let entry = "INSERT INTO persons (volume_id, ref, name) VALUES ('frus1894Nicaragua', 'p_BL1', 'Baker, Lewis');"
        let yet = "his server has gathered no people from its volumes yet."
        for (listed, reason, byName, byNumber) in [
            (entry, "t\(yet)", "T\(yet)", "T\(yet)"),
            ("", "this server’s volumes list no one by that name.", "This server’s volumes list no one by the name “Baker, Lewis.”",
             "No person of the served index has the rollup id 2."),
        ] {
            let fixture = try await UserDataFixture(indexed: true, edits: Listed.statements([]) + listed)
            defer { withExtendedLifetime(fixture) {} }
            try await fixture.app.test(.router) { client in
                let owner = Browser(client: client)
                let answer = try await Self.comparison(owner, "people=\(Self.said(1, "Baker, Lewis"))&people=2").comparison
                #expect(answer.people.isEmpty && answer.missing == [1, 2])
                #expect(answer.missingNote == "The comparison leaves out “Baker, Lewis,” because \(reason)")
                for (focus, detail) in [(Self.said(1, "Baker, Lewis"), byName), ("2", byNumber)] {
                    let refused = try problem(try await owner.get("/api/v1/analytics/people/network?focus=\(focus)"), .notFound)
                    #expect(refused.code == "PERSON_NOT_FOUND" && refused.detail == detail, "\(focus)")
                }
            }
        }
    }

    /// Everyone is numbered again while a comparison is computed, between its people's being found and their documents' being
    /// read: it is computed again for the same people, so that no one's documents are drawn under another's name.
    @Test func aComparisonIsComputedAgainWhenEveryoneIsNumberedAgainMeanwhile() async throws {
        let directory = try TemporaryDirectory()
        let (people, url) = try SearchPersonTests.people([.gresham(1), .khrushchev(2)], in: directory)
        let name = Listed.khrushchev(2).name
        let ask = PersonAnalyticsAsk(start: 1861, end: 1992, scope: .wholeCorpus,
                                     kept: [KeptPerson(rollupId: 2, name: name), KeptPerson(rollupId: 1, name: "Nobody, Here")],
                                     people: [], byDecade: false, normalization: .raw)
        var runs: [[Int]] = []
        let answer = try await ask.running(among: people) { ask in
            if runs.isEmpty { try SearchPersonTests.number([.khrushchev(1), .gresham(2)], in: url) }
            runs.append(ask.people.map(\.rollupId))
            return ask
        }
        #expect(runs == [[2], [1]] && answer.people == [.init(rollupId: 1, name: name)])
        #expect(answer.missing == [KeptPerson(rollupId: 1, name: "Nobody, Here")] && !answer.gatheredNoOne)
    }

    /// A Standalone server keeps what it computed for as long as it serves the index it opened, and a job can number everyone
    /// again under it: what was kept for a number is never given for whoever has the number now.
    @Test func aKeptSeriesIsNeverSomeoneElses() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let khrushchev = Listed.khrushchev(2)
        let ford = Listed.one(3, "Ford, Gerald R.", "frus1961-63v06", "p_FGR1", ["d2"])
        try await SearchPersonTests.app(fixture, holding: [.gresham(1), khrushchev, ford]).test(.router) { client in
            let owner = Browser(client: client)
            let pair = "people=\(Self.said(2, khrushchev.name))&people=\(Self.said(3, ford.name))"
            let before = try await Self.comparison(owner, pair)
            #expect(before.comparison.points.map { "\($0.name) \($0.value)" } == ["\(khrushchev.name) 2.0", "\(ford.name) 1.0"])
            #expect(before.relationship?.points.map(\.coMentions) == [1])
            #expect(try await Self.network(owner, "2").nodes.map(\.name) == [khrushchev.name, ford.name])
            // Khrushchev's number is Gresham's now, and Ford's another's, over the same open index.
            try SearchPersonTests.number([.khrushchev(1), .gresham(2), .one(3, "Baker, Lewis", "frus1894Nicaragua", "p_BL1", ["d1"]),
                                          .one(4, ford.name, "frus1961-63v06", "p_FGR1", ["d2"])], in: fixture.server.files.liveIndex)
            let others = try await Self.comparison(owner, "people=2&people=3")
            #expect(others.comparison.points.map { "\($0.name) \($0.period)" } == ["Gresham, Walter Q. 1894", "Baker, Lewis 1894"])
            #expect(others.relationship?.points.map(\.period) == [1894])
            #expect(try await Self.network(owner, "2").nodes.map(\.name) == ["Gresham, Walter Q.", "Baker, Lewis"])
            let after = try await Self.comparison(owner, pair)
            #expect(after.comparison.people == [.init(rollupId: 1, name: khrushchev.name), .init(rollupId: 4, name: ford.name)])
            #expect(after.comparison.points.map { "\($0.name) \($0.value)" } == ["\(khrushchev.name) 2.0", "\(ford.name) 1.0"])
            #expect(try await Self.network(owner, Self.said(2, khrushchev.name)).nodes.map(\.name) == [khrushchev.name, ford.name])
        }
    }

    /// A person in an address: a number as the server writes it, and after one space their name, or nothing.
    @Test func whatAnAddressMaySayOfAPerson() throws {
        for (raw, number, name) in [
            ("25", 25, nil), ("25 Kissinger, Henry A.", 25, "Kissinger, Henry A."), ("0 X", 0, "X"), ("25 ", 25, nil), ("25   ", 25, nil),
            ("25  Kissinger ", 25, "Kissinger"), ("7 1st Earl of Balfour", 7, "1st Earl of Balfour"),
            ("7 \(String(repeating: "a", count: 200))", 7, String(repeating: "a", count: 200)),
        ] as [(String, Int, String?)] {
            #expect(try PersonAnalyticsRoutes.kept(raw, parameter: "people") == KeptPerson(rollupId: number, name: name), "\(raw)")
        }
        for raw in ["", " ", "Kissinger", "025 Kissinger", "-1 Kissinger", "25Kissinger", " 25 Kissinger", "+25", "٢٥ Kissinger",
                    "9999999999999999999 Kissinger", "7 \(String(repeating: "a", count: 201))"] {
            #expect(throws: APIProblem.self, "\(raw)") { try PersonAnalyticsRoutes.kept(raw, parameter: "people") }
        }
    }
}
