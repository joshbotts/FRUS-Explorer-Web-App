// Working corpora combined and divided through the API (PLAN's S34a), on either store: combined, taken in common, one
// subtracted from another, and a part chosen by hand saved, or the rest of it, each the kit's `WorkingCorpusDerivation`
// over the reader's own records, read as the app reads a record into the rule (`WorkingCorpusSource.init(_:)`). The
// question the app asks before the save is the kit's: the name by rule, stamped at the reader's time in their zone; the
// description that names each source by what stays true of it; what the served index holds of the corpus, in this
// server's words; and the kit's notes. A refusal is the kit's sentence, at the question and at the save. The corpus
// saved is the kit's capture, recorded as the app's save records one made from others, and its sources stay as they
// were. The corpora are the kit's own fixtures (`WorkingCorpusDerivationTests`), and each answer is held to the kit's
// strings there, word for word, and to the kit's outcome over the same corpora.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

/// A served index, the synthetic export's, and a store of either kind, read at the moment the kit's fixtures stamp.
struct CorpusDerivationFixture {
    let server: ServerFixture
    let test: TestUserStore
    let configuration: ServerConfiguration
    let services: UserDataServices

    /// 10:15 on November 29, 2026, UTC: the kit's fixtures' stamp, "Nov 29, 2026 at 10:15 AM" (`DerivationFixture.stamp`).
    static let now = ISO8601DateFormatter().date(from: "2026-11-29T10:15:00Z")!

    init(kind: UserStoreKind) async throws {
        server = try await servingSyntheticExport()
        test = try await TestUserStore.open(kind)
        configuration = ServerConfiguration(dataDirectory: server.files.root, publicURL: "http://localhost:8080", userData: true)
        let secrets = try SecretVault.open(store: test.store, keyFile: server.files.secretKey, named: false).vault
        services = UserDataServices(store: test.store, configuration: configuration, secrets: secrets, jobs: InProcessJobQueue(),
                                    passwords: PasswordHasher(.leastCost), now: { Self.now })
    }

    var app: some ApplicationProtocol {
        let base = configuration.basePath
        return Application(router: ServedRouter(base: base, router: buildRouter(
            state: server.state, resources: server.resources, reader: server.reader, userData: services, base: base)))
    }

    /// The volumes the served index holds, which a corpus's coverage is read against.
    func indexed() async throws -> Set<String> {
        try await ServedIndexProvider(state: server.state, resources: server.resources,
                                      volumesDirectory: server.reader.volumesDirectory).served().indexedVolumeIds
    }

    /// `sources` kept as `user`'s records, as an import of the app's export keeps them.
    func keep(_ sources: WorkingCorpusSource..., for user: String = "owner") throws {
        for source in sources {
            let (wasTruncated, total): (Bool?, Int?) = switch source.truncation {
            case .complete: (false, source.documentCount)
            case .truncated(let total): (true, total)
            case .unrecorded: (nil, nil)
            }
            let record = WorkingCorpusExport(
                id: source.id, name: source.name, documentKeys: source.documentKeys, capturedAt: source.capturedAt,
                sourceQuery: source.sourceQuery, sourceDescription: source.sourceDescription, indexedVolumeCountAtCapture: 2,
                wasTruncatedAtCapture: wasTruncated, totalMatchCountAtCapture: total, createdAt: source.capturedAt,
                lastModified: source.capturedAt)
            try test.store.addSearchSet(.workingCorpora, MacImport.corpus(record).values, for: user)
        }
    }
}

/// The kit's fixtures (`DerivationFixture`, `WorkingCorpusPartTests`, `WorkingCorpusDerivationL94Tests`), each with an id.
enum DerivationSeeds {
    static func noon(_ day: String) -> Date { ISO8601DateFormatter().date(from: "\(day)T12:00:00Z")! }

    static func source(_ number: Int, _ name: String, _ keys: [String], captured: String = "2026-10-03", query: String? = nil,
                       description: String? = "Search results", truncation: CorpusCaptureTruncation = .complete) -> WorkingCorpusSource {
        WorkingCorpusSource(id: UUID(uuidString: String(format: "5E17C000-0000-4000-8000-%012d", number))!, name: name,
                            documentKeys: keys, capturedAt: noon(captured), sourceQuery: query, sourceDescription: description,
                            truncation: truncation)
    }

    static let berlin = source(1, "Berlin", ["v1/d1", "v1/d2", "v2/d3"], captured: "2026-10-03", query: "berlin wall")
    static let cuba = source(2, "Cuba", ["v1/d2", "v2/d4"], captured: "2026-10-05",
                             description: "Chronology, Oct 1 – 31, 1962: every document whose dates overlap the range")
    static let laos = source(3, "Laos", ["v1/d2", "v3/d9"], captured: "2026-10-07",
                             description: "Cross-reference graph of v1, Doc. 2, at 1 hop")
    static let part = source(4, "Part", ["v1/d1", "v1/d2"], captured: "2026-10-08")
    static let other = source(5, "Other", ["v4/d1"], captured: "2026-10-09")
    static let inside = source(6, "Inside", ["v1/d1", "v1/d2"], captured: "2026-10-08")
    static let elsewhere = source(7, "Elsewhere", ["v4/d1"], captured: "2026-10-09")
    static let cut = source(8, "Cut", ["v1/d1", "v1/d7"], captured: "2026-10-04",
                            description: "Search results — the highest-scoring 2 of 40 matches", truncation: .truncated(total: 40))
    static let legacy = source(9, "Legacy", ["v2/d5"], captured: "2026-09-01", truncation: .unrecorded)
    static let meaning = source(10, "Meaning", ["v2/d6", "v2/d7"], captured: "2026-10-06",
                                description: "Meaning search — the 2 closest matches", truncation: .truncated(total: nil))
    /// Two documents in `v1` and three in `v2`.
    static let ostpolitik = source(11, "Ostpolitik", ["v1/d1", "v1/d2", "v2/d3", "v2/d4", "v2/d5"], captured: "2026-10-03",
                                   description: "Search results (years 1970)")
    /// L94's corpus over the catalogue's volumes, the served index's among them, and one the catalogue does not list.
    static let walk = source(12, "A9 Meaning walk", ["frus1961-63v06/d1", "frus1961-63v06/d2", "frus1894Nicaragua/d1", "x1/d1"],
                             captured: "2026-12-02")

    static let berlinPhrase = "“Berlin” (3 documents, captured Oct 3, 2026; Search results; from “berlin wall”)"
    static let cubaPhrase = "“Cuba” (2 documents, captured Oct 5, 2026; Chronology, Oct 1 – 31, 1962: every document whose dates overlap the range)"
    static let laosPhrase = "“Laos” (2 documents, captured Oct 7, 2026; Cross-reference graph of v1, Doc. 2, at 1 hop)"
    static let ostpolitikPhrase = "“Ostpolitik” (5 documents, captured Oct 3, 2026; Search results (years 1970))"
}

@Suite struct CorpusDerivationTests {
    typealias Seeds = DerivationSeeds
    static let question = "/api/v1/me/working-corpora/derivation"
    static let saving = "/api/v1/me/working-corpora/derived"
    static let locale = Locale(identifier: "en_US")
    static let utc = TimeZone(identifier: "UTC")!
    /// The name's stamp at the fixture's moment in UTC, the kit's words for it.
    static let stamp = WorkingCorpusCapture.stamp(for: CorpusDerivationFixture.now, locale: locale, timeZone: utc)

    static func body(_ action: String, _ sources: [WorkingCorpusSource], _ fields: [String: Any] = [:]) -> [String: Any] {
        ["action": action, "corpora": sources.map(\.id.uuidString), "timeZone": "UTC"].merging(fields) { $1 }
    }

    /// The question's answer to `action` over `sources`.
    static func derive(_ owner: Browser, _ action: String, _ sources: [WorkingCorpusSource], _ fields: [String: Any] = [:],
                       sourceLocation: SourceLocation = #_sourceLocation) async throws -> CorpusDerivation {
        let response = try await SearchSetTests.capture(owner, question, body(action, sources, fields))
        #expect(response.status == .ok, "\(String(buffer: response.body))", sourceLocation: sourceLocation)
        return try decode(CorpusDerivation.self, response)
    }

    /// The save of `action` over `sources`, under `name`.
    static func save(_ owner: Browser, _ action: String, _ sources: [WorkingCorpusSource], name: String,
                     _ fields: [String: Any] = [:]) async throws -> TestResponse {
        try await SearchSetTests.capture(owner, saving, body(action, sources, fields.merging(["name": name]) { $1 }))
    }

    /// What the question says of the kit's `outcome`, read against the served index's `indexed` volumes: the kit's
    /// refusal, or its capture's name, count and description, and its statement a sentence a line, in the kit's words for
    /// volumes a server holds.
    static func kits(_ outcome: WorkingCorpusDerivation.Outcome, indexed: Set<String>) -> CorpusDerivation {
        guard case .saves(let capture, let notes) = outcome else { return CorpusDerivation(refusal: outcome.refusal(locale: locale)) }
        let coverage = WorkingCorpusResolver(indexedVolumeIds: indexed).resolve(documentKeys: capture.documentKeys)
        let statement = capture.statement(coverage: coverage, notes: notes, place: .server, locale: locale)
        #expect(statement.contains(" indexed on this server.") && !statement.contains("device"), "the kit's words for a server")
        return CorpusDerivation(name: capture.name, documentCount: capture.documentKeys.count, sourceDescription: capture.sourceDescription,
                                statement: statement.components(separatedBy: "\n"))
    }

    /// Combine… and Documents in Common…: the kit's corpus, named oldest first from whichever order they come in, with
    /// the note that it holds a source's documents where it does; and the kit's refusal of one corpus and of corpora
    /// with nothing in common.
    @Test(arguments: UserStoreKind.available) func combinedAndInCommonAsTheKitMakesThem(_ kind: UserStoreKind) async throws {
        let fixture = try await CorpusDerivationFixture(kind: kind)
        defer { fixture.test.close() }
        try fixture.keep(Seeds.berlin, Seeds.cuba, Seeds.laos, Seeds.part, Seeds.other, Seeds.meaning)
        let indexed = try await fixture.indexed()
        #expect(Self.stamp.replacingOccurrences(of: "\u{202F}", with: " ") == "Nov 29, 2026 at 10:15 AM", "the kit's fixtures' stamp")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let two = try await Self.derive(owner, "combine", [Seeds.berlin, Seeds.cuba])
            #expect(two.refusal == nil && two.documentCount == 4, "v1/d2 is in both and counts once")
            #expect(two.name == "Berlin and Cuba, combined — \(Self.stamp)")
            #expect(two.sourceDescription == "Combined from 2 working corpora, each document once: \(Seeds.berlinPhrase) and \(Seeds.cubaPhrase)")
            #expect(two.statement == ["\(two.sourceDescription ?? "").", "0 of 4 documents indexed on this server."])
            #expect(two == Self.kits(WorkingCorpusDerivation.combine([Seeds.berlin, Seeds.cuba], stamp: Self.stamp, locale: Self.locale,
                                                                     timeZone: Self.utc), indexed: indexed))

            let three = try await Self.derive(owner, "combine", [Seeds.laos, Seeds.berlin, Seeds.cuba])
            #expect(three.name == "Berlin, Cuba, and Laos, combined — \(Self.stamp)" && three.documentCount == 5)
            #expect(three.sourceDescription == "Combined from 3 working corpora, each document once: "
                    + "\(Seeds.berlinPhrase), \(Seeds.cubaPhrase), and \(Seeds.laosPhrase)")
            #expect(try await Self.derive(owner, "combine", [Seeds.cuba, Seeds.laos, Seeds.berlin]) == three, "named alike in any order")

            let same = try await Self.derive(owner, "combine", [Seeds.berlin, Seeds.part])
            #expect(same.documentCount == 3 && same.statement?.last == "It holds the same documents as “Berlin.”")
            // L94 (D7): a Meaning search's closest matches are no capture cut short.
            let meaning = try await Self.derive(owner, "combine", [Seeds.berlin, Seeds.meaning])
            #expect(meaning.sourceDescription?.contains("“Meaning” (2 documents, captured Oct 6, 2026; Meaning search — the 2 closest matches)") == true)
            #expect(meaning.sourceDescription?.contains("cut short") == false)

            let one = try await Self.derive(owner, "combine", [Seeds.berlin])
            #expect(one == CorpusDerivation(refusal: "Choose the working corpora to make the new one from. Nothing was saved."))
            #expect(one == Self.kits(.tooFewSources(needed: 2), indexed: indexed))

            let common = try await Self.derive(owner, "inCommon", [Seeds.cuba, Seeds.berlin])
            #expect(common.name == "Berlin and Cuba, in common — \(Self.stamp)" && common.documentCount == 1)
            #expect(common.sourceDescription == "In common to 2 working corpora, the documents that each of them holds: "
                    + "\(Seeds.berlinPhrase) and \(Seeds.cubaPhrase)")
            #expect(common == Self.kits(WorkingCorpusDerivation.inCommon([Seeds.cuba, Seeds.berlin], stamp: Self.stamp, locale: Self.locale,
                                                                         timeZone: Self.utc), indexed: indexed))
            #expect(try await Self.derive(owner, "inCommon", [Seeds.berlin, Seeds.cuba, Seeds.laos]).sourceDescription?
                .hasPrefix("In common to 3 working corpora") == true)
            let nothing = try await Self.derive(owner, "inCommon", [Seeds.other, Seeds.berlin])
            #expect(nothing == CorpusDerivation(refusal: "“Berlin” and “Other” have no document in common. Nothing was saved."))
        }
    }

    /// Subtract…: the first corpus kept and the second's documents taken from it, which is which mattering; the kit's
    /// refusal of a subtraction that leaves nothing, and its note on one that takes nothing away.
    @Test(arguments: UserStoreKind.available) func subtractedAsTheKitMakesIt(_ kind: UserStoreKind) async throws {
        let fixture = try await CorpusDerivationFixture(kind: kind)
        defer { fixture.test.close() }
        try fixture.keep(Seeds.berlin, Seeds.cuba, Seeds.inside, Seeds.elsewhere, Seeds.cut)
        let indexed = try await fixture.indexed()
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await Self.derive(owner, "subtract", [Seeds.berlin, Seeds.cuba])
            #expect(berlin.name == "Berlin without Cuba — \(Self.stamp)" && berlin.documentCount == 2)
            #expect(berlin.sourceDescription == "Subtracted: the documents of \(Seeds.berlinPhrase) that \(Seeds.cubaPhrase) does not hold")
            #expect(berlin == Self.kits(WorkingCorpusDerivation.subtract(Seeds.cuba, from: Seeds.berlin, stamp: Self.stamp,
                                                                         locale: Self.locale, timeZone: Self.utc), indexed: indexed))
            let cuba = try await Self.derive(owner, "subtract", [Seeds.cuba, Seeds.berlin])
            #expect(cuba.name == "Cuba without Berlin — \(Self.stamp)" && cuba.documentCount == 1)

            let nothing = try await Self.derive(owner, "subtract", [Seeds.inside, Seeds.berlin])
            #expect(nothing == CorpusDerivation(refusal: "Every document of “Inside” is in “Berlin,” so nothing would be left. Nothing was saved."))
            let whole = try await Self.derive(owner, "subtract", [Seeds.berlin, Seeds.elsewhere])
            #expect(whole.documentCount == 3 && whole.statement?.last == "It holds the same documents as “Berlin.”")
            // L94 (D7): the removed corpus cut short is named so, and leaves the result as whole as the kept one.
            let removed = try await Self.derive(owner, "subtract", [Seeds.berlin, Seeds.cut])
            #expect(removed.sourceDescription?.contains("cut short at its capture") == true)
        }
    }

    /// Save the Chosen as a Corpus… and Save the Rest as a Corpus…: the kit's part, a volume chosen whole named as a
    /// reader cites it where the catalogue lists it (L94), by its id where not; and the kit's refusals of a choice of
    /// nothing and of the rest of a choice of everything.
    @Test(arguments: UserStoreKind.available) func aPartAsTheKitMakesIt(_ kind: UserStoreKind) async throws {
        let fixture = try await CorpusDerivationFixture(kind: kind)
        defer { fixture.test.close() }
        try fixture.keep(Seeds.ostpolitik, Seeds.walk)
        let indexed = try await fixture.indexed()
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            func part(_ source: WorkingCorpusSource, _ chosen: [String], _ kept: String) async throws -> CorpusDerivation {
                try await Self.derive(owner, "part", [source], ["chosen": chosen, "kept": kept])
            }
            let one = try await part(Seeds.ostpolitik, ["v2/d3"], "chosen")
            #expect(one.name == "1 document of Ostpolitik — \(Self.stamp)" && one.documentCount == 1)
            #expect(one.sourceDescription == "Chosen by hand from \(Seeds.ostpolitikPhrase): 1 document")
            #expect(one == Self.kits(WorkingCorpusDerivation.part(of: Seeds.ostpolitik, chosenKeys: ["v2/d3"], kept: .chosen,
                                                                  stamp: Self.stamp, locale: Self.locale, timeZone: Self.utc), indexed: indexed))
            let rest = try await part(Seeds.ostpolitik, ["v2/d3", "v2/d4"], "rest")
            #expect(rest.name == "Ostpolitik without its 2 chosen documents — \(Self.stamp)" && rest.documentCount == 3)
            #expect(rest.sourceDescription == "Chosen by hand from \(Seeds.ostpolitikPhrase): all but 2 documents")
            #expect(try await part(Seeds.ostpolitik, ["v1/d1", "v1/d2"], "chosen").sourceDescription
                    == "Chosen by hand from \(Seeds.ostpolitikPhrase): 2 documents (every one it holds in v1)")
            #expect(try await part(Seeds.ostpolitik, ["v1/d1", "v1/d2", "v2/d4"], "rest").sourceDescription
                    == "Chosen by hand from \(Seeds.ostpolitikPhrase): all but 3 documents (every one it holds in v1, and 1 more)")

            let none = CorpusDerivation(refusal: "No document is chosen. Nothing was saved.")
            #expect(try await part(Seeds.ostpolitik, [], "chosen") == none)
            #expect(try await part(Seeds.ostpolitik, ["v9/d1"], "rest") == none, "a document the corpus does not hold")
            #expect(try await part(Seeds.ostpolitik, Seeds.ostpolitik.documentKeys, "rest") == CorpusDerivation(
                refusal: "Every document of “Ostpolitik” is chosen, so nothing would be left. Nothing was saved."))

            // L94 (D9): the catalogue's volumes by their short citations, in their ids' order, and one it does not list by
            // its id; what the served index holds of each, in this server's words.
            let kennedy = try await part(Seeds.walk, ["frus1961-63v06/d1", "frus1961-63v06/d2"], "chosen")
            #expect(kennedy.sourceDescription?.hasSuffix(": 2 documents (every one it holds in FRUS, 1961–1963, vol. VI)") == true)
            #expect(kennedy.statement?[1] == "2 of 2 documents indexed on this server.")
            let names = WorkingCorpusRoutes.volumeNames(ofKeys: Seeds.walk.documentKeys, resources: fixture.server.resources)
            #expect(names == ["frus1961-63v06": "FRUS, 1961–1963, vol. VI", "frus1894Nicaragua": WorkingCorpusDerivation.volumeName(
                try #require(fixture.server.resources.volume("frus1894Nicaragua")))], "x1 is no volume the catalogue lists")
            #expect(kennedy == Self.kits(WorkingCorpusDerivation.part(
                of: Seeds.walk, chosenKeys: ["frus1961-63v06/d1", "frus1961-63v06/d2"], kept: .chosen, stamp: Self.stamp,
                volumeNames: names, locale: Self.locale, timeZone: Self.utc), indexed: indexed))
            let both = try await part(Seeds.walk, ["frus1961-63v06/d1", "frus1961-63v06/d2", "frus1894Nicaragua/d1"], "chosen")
            #expect(both.sourceDescription?.hasSuffix(
                ": 3 documents (every one it holds in \(names["frus1894Nicaragua"] ?? "") and FRUS, 1961–1963, vol. VI)") == true)
            #expect(try await part(Seeds.walk, ["x1/d1", "frus1961-63v06/d1"], "chosen").sourceDescription?
                .hasSuffix(": 2 documents (every one it holds in x1, and 1 more)") == true)
            let left = try await part(Seeds.walk, ["frus1961-63v06/d1"], "rest")
            #expect(left.documentCount == 3 && left.statement?[1] == "2 of 3 documents indexed on this server.")
        }
    }

    /// The save: the kit's capture under the name typed, trimmed, or its own where the field is left empty, with no
    /// query, captured at the reader's moment, over the volumes the served index holds, and recorded whole, cut short or
    /// unrecorded as the kit records one made from such sources, its row saying so in L95's words. A refusal at the
    /// save is the kit's sentence and keeps nothing, and no source is changed.
    @Test(arguments: UserStoreKind.available) func theSaveKeepsTheKitsCorpusAndLeavesItsSources(_ kind: UserStoreKind) async throws {
        let fixture = try await CorpusDerivationFixture(kind: kind)
        defer { fixture.test.close() }
        try fixture.keep(Seeds.berlin, Seeds.cuba, Seeds.cut, Seeds.legacy, Seeds.inside, Seeds.walk)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let before = try decode(WorkingCorpusList.self, try await owner.get("/api/v1/me/working-corpora"))

            let response = try await Self.save(owner, "combine", [Seeds.berlin, Seeds.cuba], name: " \n")
            #expect(response.status == .created, "\(String(buffer: response.body))")
            let combined = try decode(WorkingCorpus.self, response)
            #expect(response.headers[.location] == "/api/v1/me/working-corpora/\(combined.id)")
            #expect(combined.name == "Berlin and Cuba, combined — \(Self.stamp)", "the name by rule, where the field is empty")
            #expect(combined.documentCount == 4 && combined.sourceQuery == nil && combined.quotableSourceQuery == nil)
            #expect(combined.sourceDescription == "Combined from 2 working corpora, each document once: \(Seeds.berlinPhrase) and \(Seeds.cubaPhrase)")
            #expect(combined.capturedAt == UserStoreDate.text(CorpusDerivationFixture.now))
            #expect(combined.indexedVolumeCountAtCapture == 2 && combined.wasTruncatedAtCapture == false)
            #expect(combined.totalMatchCountAtCapture == 4 && combined.truncationLine == nil && !combined.truncationWarns)
            #expect(!combined.isMeaningCapture)
            let detail = try decode(WorkingCorpusDetail.self, try await owner.get("/api/v1/me/working-corpora/\(combined.id)"))
            #expect(detail.sections.flatMap { $0.documents.map { "\($0.volumeId)/\($0.documentId)" } } == ["v1/d1", "v1/d2", "v2/d3", "v2/d4"])

            let named = try decode(WorkingCorpus.self, try await Self.save(owner, "inCommon", [Seeds.berlin, Seeds.cuba], name: " Both seeds\n"))
            #expect(named.name == "Both seeds" && named.documentCount == 1)
            // L94 (D7) and L95: made from a capture cut short, or one whose completeness is not recorded.
            let cut = try decode(WorkingCorpus.self, try await Self.save(owner, "combine", [Seeds.berlin, Seeds.cut], name: ""))
            #expect(cut.wasTruncatedAtCapture == true && cut.totalMatchCountAtCapture == nil && cut.truncationWarns)
            #expect(cut.truncationLine == "Made from a truncated capture of a set of results that was too large to hold")
            let legacy = try decode(WorkingCorpus.self, try await Self.save(owner, "combine", [Seeds.berlin, Seeds.legacy], name: ""))
            #expect(legacy.wasTruncatedAtCapture == nil && legacy.totalMatchCountAtCapture == nil)
            #expect(legacy.truncationLine == "Made from a capture whose completeness is not recorded")
            // A part, which names the catalogue's volume as a reader cites it.
            let part = try decode(WorkingCorpus.self, try await Self.save(
                owner, "part", [Seeds.walk], name: "", ["chosen": ["frus1961-63v06/d1", "frus1961-63v06/d2"], "kept": "chosen"]))
            #expect(part.name == "2 documents of A9 Meaning walk — \(Self.stamp)" && part.coverage?.isComplete == true)
            #expect(part.sourceDescription?.hasSuffix("(every one it holds in FRUS, 1961–1963, vol. VI)") == true)

            let refused = try await Self.save(owner, "subtract", [Seeds.inside, Seeds.berlin], name: "Nothing")
            #expect(try problem(refused, .badRequest).detail
                    == "Every document of “Inside” is in “Berlin,” so nothing would be left. Nothing was saved.")
            #expect(problemCode(refused) == "DERIVATION_REFUSED")

            let after = try decode(WorkingCorpusList.self, try await owner.get("/api/v1/me/working-corpora"))
            #expect(after.total == before.total + 5, "the five saves, and nothing of the refusal")
            #expect(before.items.allSatisfy { after.items.contains($0) }, "each source as it was")
        }
    }

    /// The reader's time zone writes the stamp and the days the sources were captured; a combination past the record's
    /// budget is the kit's refusal, and one at it is saved, opened and searched inside.
    @Test(arguments: UserStoreKind.available) func theZoneAndTheBudgetAreTheKits(_ kind: UserStoreKind) async throws {
        let fixture = try await CorpusDerivationFixture(kind: kind)
        defer { fixture.test.close() }
        let first = Seeds.source(20, "First", (1...8_000).map { "frus1961-63v06/d\($0)" })
        let second = Seeds.source(21, "Second", (7_001...15_000).map { "frus1961-63v06/d\($0)" })
        let third = Seeds.source(22, "Third", ["v9/d1"])
        try fixture.keep(Seeds.berlin, Seeds.cuba, first, second, third)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
            let there = try await Self.derive(owner, "combine", [Seeds.berlin, Seeds.cuba], ["timeZone": "Asia/Tokyo"])
            let stamp = WorkingCorpusCapture.stamp(for: CorpusDerivationFixture.now, locale: Self.locale, timeZone: tokyo)
            #expect(there.name == "Berlin and Cuba, combined — \(stamp)" && stamp != Self.stamp)
            #expect(there.sourceDescription?.contains("“Berlin” (3 documents, captured Oct 3, 2026;") == true, "noon in UTC is the evening there")

            let fits = try await Self.derive(owner, "combine", [first, second])
            #expect(fits.refusal == nil && fits.documentCount == 15_000)
            let over = try await Self.derive(owner, "combine", [first, second, third])
            #expect(over == CorpusDerivation(
                refusal: "The new corpus would hold 15,001 documents, more than the 15,000 a working corpus keeps. Nothing was saved."))
            let saved = try await Self.save(owner, "combine", [first, second], name: "At the budget")
            #expect(saved.status == .created)
            let kept = try decode(WorkingCorpus.self, saved)
            #expect(kept.documentCount == 15_000)
            // One of as many as a corpus keeps opens whole, its two dated documents by their days and the rest by number, 9
            // before 10; and a search inside it, which gives SQLite a value for each of its documents, runs with its facets
            // and its timeline.
            let detail = try decode(WorkingCorpusDetail.self, try await owner.get("/api/v1/me/working-corpora/\(kept.id)"))
            #expect(detail.sections.map(\.documents.count) == [15_000])
            let undated = detail.sections[0].documents.map(\.documentId).filter { $0 != "d1" && $0 != "d2" }
            #expect(undated == (3...15_000).map { "d\($0)" }, "the documents of one day by number")
            let search = "keywords=treaties&workingCorpusId=\(kept.id)"
            #expect(try decode(SearchResultList.self, try await owner.get("/api/v1/search?\(search)")).total == 2)
            for reading in ["facets?section=years&", "facets?section=volumes&", "timeline?"] {
                let response = try await owner.get("/api/v1/search/\(reading)\(search)")
                #expect(response.status == .ok, "\(reading): \(String(buffer: response.body))")
            }
        }
    }

    /// What the routes refuse before the kit is asked: an action they do not take, the fields another action takes, a
    /// subtraction of other than two and a part of other than one, a corpus named twice, a corpus that is not the
    /// reader's, a time zone that is none, and a field or parameter neither route takes; and at the save, a name with
    /// U+0000.
    @Test(arguments: UserStoreKind.available) func theRequestsTheRoutesRefuse(_ kind: UserStoreKind) async throws {
        let fixture = try await CorpusDerivationFixture(kind: kind)
        defer { fixture.test.close() }
        try fixture.test.rows.addUser("reader")
        let theirs = Seeds.source(30, "Theirs", ["v1/d1"])
        try fixture.keep(Seeds.berlin, Seeds.cuba, Seeds.laos)
        try fixture.keep(theirs, for: "reader")
        let (berlin, cuba, laos) = (Seeds.berlin.id.uuidString, Seeds.cuba.id.uuidString, Seeds.laos.id.uuidString)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let refusals: [([String: Any], HTTPResponse.Status, String)] = [
                (["action": "merge", "corpora": [berlin, cuba]], .badRequest, "INVALID_FIELD"),
                (["action": "combine", "corpora": [berlin, cuba], "chosen": ["v1/d1"]], .badRequest, "INVALID_FIELD"),
                (["action": "inCommon", "corpora": [berlin, cuba], "kept": "rest"], .badRequest, "INVALID_FIELD"),
                (["action": "subtract", "corpora": [berlin]], .badRequest, "INVALID_FIELD"),
                (["action": "subtract", "corpora": [berlin, cuba, laos]], .badRequest, "INVALID_FIELD"),
                (["action": "part", "corpora": [berlin, cuba], "chosen": ["v1/d1"], "kept": "chosen"], .badRequest, "INVALID_FIELD"),
                (["action": "part", "corpora": [berlin], "chosen": ["v1/d1"]], .badRequest, "INVALID_FIELD"),
                (["action": "part", "corpora": [berlin], "chosen": ["v1/d1"], "kept": "both"], .badRequest, "INVALID_FIELD"),
                (["action": "part", "corpora": [berlin], "kept": "chosen"], .badRequest, "INVALID_FIELD"),
                (["action": "combine", "corpora": [berlin, berlin.lowercased()]], .badRequest, "INVALID_FIELD"),
                (["action": "combine", "corpora": [berlin, cuba], "timeZone": "Mars/Olympus Mons"], .badRequest, "INVALID_FIELD"),
                (["action": "combine"], .badRequest, "INVALID_FIELD"),
                (["action": "combine", "corpora": [berlin, cuba], "name": "Both"], .badRequest, "UNKNOWN_FIELD"),
                (["action": "combine", "corpora": [berlin, "5E17C000-0000-4000-8000-0000000000FF"]], .notFound, "CORPUS_NOT_FOUND"),
                (["action": "combine", "corpora": [berlin, "not-a-corpus"]], .notFound, "CORPUS_NOT_FOUND"),
                (["action": "combine", "corpora": [berlin, theirs.id.uuidString]], .notFound, "CORPUS_NOT_FOUND"),
            ]
            for (fields, status, code) in refusals {
                let response = try await SearchSetTests.capture(owner, Self.question, fields)
                #expect(response.status == status && problemCode(response) == code, "\(fields): \(String(buffer: response.body))")
            }
            let nul = try await Self.save(owner, "combine", [Seeds.berlin, Seeds.cuba], name: "Both\u{0}seeds")
            #expect(nul.status == .badRequest && problemCode(nul) == "INVALID_FIELD")
            let elsewhere = try await Self.save(owner, "combine", [Seeds.berlin, theirs], name: "")
            #expect(elsewhere.status == .notFound && problemCode(elsewhere) == "CORPUS_NOT_FOUND")
            for path in ["\(Self.question)?action=combine", "\(Self.saving)?name=x"] {
                let query = try await SearchSetTests.capture(owner, path, Self.body("combine", [Seeds.berlin, Seeds.cuba]))
                #expect(query.status == .badRequest && problemCode(query) == "UNKNOWN_PARAMETER", "\(path)")
            }
            #expect(try decode(WorkingCorpusList.self, try await owner.get("/api/v1/me/working-corpora")).total == 3, "nothing refused was kept")
        }
    }
}
