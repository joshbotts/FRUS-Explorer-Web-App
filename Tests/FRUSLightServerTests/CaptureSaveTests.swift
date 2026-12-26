// Saving from Chronology and the cross-reference graph through the API (PLAN's S34c), on either store. A Chronology range
// is saved by the kit's rule (`ChronologyRangeSave`) over a synthetic export whose October 1962 is seeded past the 15,000
// documents a working corpus keeps: cut at the last whole day that fits, with the kit's sentence saying where and from
// which day to save the rest, and refused, in the kit's words, where the first day with documents already holds more. The
// question says that the legend's filter does not narrow the save while one is on, and a range that holds nothing is the
// kit's sentence in the question's place. The graph's question, save and visit seeds are read over the synthetic export's
// one-node graph. And the routes' refusals, before the kit is asked. The graph's saves over real cross-references, and
// the range's over the fixture index, are held to the kit's in `CaptureSaveParityTests`.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

/// The synthetic export, with `edits` run on it, served beside a store of either kind, read at S34a's fixed moment.
struct CaptureSaveFixture {
    let server: ServerFixture
    let test: TestUserStore
    let configuration: ServerConfiguration
    let services: UserDataServices

    init(kind: UserStoreKind, edits: String? = nil) async throws {
        server = try await servingSyntheticExport(edits: edits)
        test = try await TestUserStore.open(kind)
        configuration = ServerConfiguration(dataDirectory: server.files.root, publicURL: "http://localhost:8080", userData: true)
        let secrets = try SecretVault.open(store: test.store, keyFile: server.files.secretKey, named: false).vault
        services = UserDataServices(store: test.store, configuration: configuration, secrets: secrets, jobs: InProcessJobQueue(),
                                    passwords: PasswordHasher(.leastCost), now: { CorpusDerivationFixture.now })
    }

    var app: some ApplicationProtocol {
        let base = configuration.basePath
        return Application(router: ServedRouter(base: base, router: buildRouter(
            state: server.state, resources: server.resources, reader: server.reader, userData: services, base: base)))
    }
}

@Suite struct CaptureSaveTests {
    static let volume = "frus1961-63v06"
    /// The volume by the name a reader knows it by, as the graph's saves name the document they're made from.
    static let named = "FRUS, 1961–1963, vol. VI"
    static let chronology = "/api/v1/me/working-corpora/chronology"
    static let graph = "/api/v1/me/volumes/frus1961-63v06/documents/d1/graph"
    static let locale = Locale(identifier: "en_US")
    static let utc = TimeZone(identifier: "UTC")!
    /// The name's stamp at the fixture's moment in UTC.
    static let stamp = WorkingCorpusCapture.stamp(for: CorpusDerivationFixture.now, locale: locale, timeZone: utc)

    /// The days of October 1962's seeded documents: 15,001 on the 1st, 8,000 on the 2nd, 7,200 on the 3rd and 1 on the 4th.
    static let october: [(day: String, count: Int)] = [("1962-10-01", 15_001), ("1962-10-02", 8_000), ("1962-10-03", 7_200),
                                                         ("1962-10-04", 1)]

    /// The seeded documents, `oct1` on, each dated one day, as the export's own are.
    static var seeded: String {
        let total = october.reduce(0) { $0 + $1.count }
        var bound = 0
        let days = october.map { day -> String in
            bound += day.count
            return "WHEN i <= \(bound) THEN '\(day.day)'"
        }.joined(separator: " ")
        return """
            WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < \(total))
            INSERT INTO document_cache (volume_id, document_id, header, body_text)
                SELECT '\(volume)', 'oct' || i, 'Telegram', 'October.' FROM n;
            WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < \(total))
            INSERT INTO document_dates (volume_id, document_id, date_iso, date_iso_max, date_precision)
                SELECT '\(volume)', 'oct' || i, CASE \(days) END, CASE \(days) END, 'day' FROM n;
            """
    }

    /// The seeded documents whose day is in `from ... to`, as the pipeline reads them for a save.
    static func entries(from: String, to: String) -> [ChronologyRangeEntry] {
        var number = 0
        return october.flatMap { day in
            (0..<day.count).map { _ -> ChronologyRangeEntry in
                number += 1
                return ChronologyRangeEntry(volumeId: volume, documentId: "oct\(number)", dateISO: day.day, dateISOMax: day.day)
            }
        }.filter { $0.dateISO >= from && $0.dateISO <= to }
    }

    /// A sentence with the thin and narrow spaces the formatters write as plain ones.
    static func plain(_ text: String?) -> String? {
        text?.replacingOccurrences(of: "\u{2009}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
    }

    static func question(_ owner: Browser, _ query: String, sourceLocation: SourceLocation = #_sourceLocation) async throws -> CorpusDerivation {
        let response = try await owner.get("\(chronology)?\(query)")
        #expect(response.status == .ok, "\(String(buffer: response.body))", sourceLocation: sourceLocation)
        return try decode(CorpusDerivation.self, response)
    }

    static func save(_ owner: Browser, _ path: String, _ body: [String: Any] = ["timeZone": "UTC"]) async throws -> TestResponse {
        try await SearchSetTests.capture(owner, path, body)
    }

    /// The range's question over more documents than a corpus keeps: cut at the last whole day that fits, its sentence
    /// saying where and from which day to save the rest, as the kit says it; refused where the range's first day with
    /// documents already holds more, a range that begins before it included; and whole where the budget is not reached,
    /// with no sentence of a cut. The legend's sentence comes last while the filter is on, and a range of no document is
    /// the kit's sentence in the question's place.
    @Test(arguments: UserStoreKind.available) func aRangeIsCutOnAWholeDayAndAnOverfullFirstDayRefused(_ kind: UserStoreKind) async throws {
        let fixture = try await CaptureSaveFixture(kind: kind, edits: Self.seeded)
        defer { fixture.test.close() }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let cut = try await Self.question(owner, "from=1962-10-02&to=1962-10-04&timeZone=UTC")
            #expect(cut.refusal == nil && cut.documentCount == 8_000, "the 2nd's documents, all of them")
            #expect(Self.plain(cut.name) == "Chronology, Oct 2, 1962 — \(Self.plain(Self.stamp) ?? "")")
            #expect(Self.plain(cut.sourceDescription) == "Chronology, Oct 2, 1962: every document whose dates overlap the range")
            let lines = try #require(cut.statement).compactMap(Self.plain)
            #expect(lines == [
                "Chronology, Oct 2, 1962: every document whose dates overlap the range.",
                "8,000 of 8,000 documents indexed on this server.",
                "Oct 2 – 4, 1962 holds 15,201 documents, more than the 15,000 a working corpus keeps, so the save ends on Oct 2, 1962, "
                    + "the last whole day that fits. To save the rest, save again from Oct 3, 1962.",
                "8,000 are dated inside the range.",
            ])
            // The kit's plan over the same documents says each line.
            guard case .saves(let kit) = ChronologyRangeSave.plan(entries: Self.entries(from: "1962-10-02", to: "1962-10-04"),
                                                                  startISO: "1962-10-02", endISO: "1962-10-04") else {
                Issue.record("the kit saves the 2nd")
                return
            }
            let capture = kit.workingCorpus(stamp: Self.stamp, locale: Self.locale)
            #expect(cut.name == capture.name && cut.sourceDescription == capture.sourceDescription)
            #expect(Array((cut.statement ?? []).suffix(2)) == kit.notes(legendFiltered: false, locale: Self.locale))

            // The legend's filter does not narrow the save, and the question says so last.
            let filtered = try await Self.question(owner, "from=1962-10-02&to=1962-10-04&legendFiltered=true&timeZone=UTC")
            #expect(filtered.documentCount == 8_000 && filtered.statement?.last == ChronologyRangeSave.legendFilterSentence)
            #expect(filtered.statement?.last == "This saves every volume’s documents in the range, not just the ones you’re showing.")
            #expect(Array((filtered.statement ?? []).dropLast()) == cut.statement ?? [])

            // The 1st holds 15,001, so no whole day fits, whichever day before it the range begins on.
            let refusal = "The range cannot be saved: its first day with documents, Oct 1, 1962, holds 15,001 of them, more than the 15,000 a working corpus keeps."
            for range in ["from=1962-10-01&to=1962-10-04", "from=1962-09-30&to=1962-10-02", "from=1962-10-01&to=1962-10-01"] {
                let over = try await Self.question(owner, range)
                #expect(Self.plain(over.refusal) == refusal && over.documentCount == nil && over.statement == nil, "\(range)")
            }
            #expect(ChronologyRoutes.refusal(of: .firstDayOverLimit(day: "1962-10-01", count: 15_001))
                    == ChronologyRangeSave.firstDayOverLimitSentence(day: "1962-10-01", count: 15_001, locale: Self.locale))

            // Under the budget, the range whole, and no cut said.
            let whole = try await Self.question(owner, "from=1962-10-03&to=1962-10-04")
            #expect(whole.documentCount == 7_201 && whole.statement?.count == 3)
            #expect(Self.plain(whole.name) == "Chronology, Oct 3 – 4, 1962 — \(Self.plain(Self.stamp) ?? "")")
            #expect(whole.statement?.last == "7,201 are dated inside the range.")

            let nothing = try await Self.question(owner, "from=1950-01-01&to=1950-12-31")
            #expect(nothing == CorpusDerivation(refusal: "The range holds no document, so there is nothing to save."))
            #expect(nothing.refusal == ChronologyRangeSave.nothingToSave)
        }
    }

    /// The save: the kit's capture of the range as cut, recorded as the app's save records a screen's capture, no query,
    /// captured at the reader's moment and named in their zone; the kit's sentence where it saves nothing, keeping nothing.
    @Test(arguments: UserStoreKind.available) func theRangesSaveKeepsTheKitsCapture(_ kind: UserStoreKind) async throws {
        let fixture = try await CaptureSaveFixture(kind: kind, edits: Self.seeded)
        defer { fixture.test.close() }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let response = try await Self.save(owner, "\(Self.chronology)?from=1962-10-04&to=1962-10-02", ["timeZone": "Asia/Tokyo"])
            #expect(response.status == .created, "\(String(buffer: response.body))")
            let saved = try decode(WorkingCorpus.self, response)
            #expect(response.headers[.location] == "/api/v1/me/working-corpora/\(saved.id)")
            let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
            let stamp = WorkingCorpusCapture.stamp(for: CorpusDerivationFixture.now, locale: Self.locale, timeZone: tokyo)
            guard case .saves(let kit) = ChronologyRangeSave.plan(entries: Self.entries(from: "1962-10-02", to: "1962-10-04"),
                                                                  startISO: "1962-10-02", endISO: "1962-10-04") else {
                Issue.record("the kit saves the 2nd")
                return
            }
            #expect(saved.name == "\(kit.subject(locale: Self.locale)) — \(stamp)" && stamp != Self.stamp,
                    "either day first, the range as a load takes it, named in the reader's zone")
            #expect(saved.documentCount == 8_000 && saved.sourceQuery == nil && saved.quotableSourceQuery == nil)
            #expect(Self.plain(saved.sourceDescription) == "Chronology, Oct 2, 1962: every document whose dates overlap the range")
            #expect(saved.capturedAt == UserStoreDate.text(CorpusDerivationFixture.now))
            #expect(saved.wasTruncatedAtCapture == false && saved.totalMatchCountAtCapture == 8_000 && !saved.truncationWarns)
            #expect(saved.indexedVolumeCountAtCapture == 2)
            let export = try ResearchDataEnvelope.makeDecoder().decode(
                ResearchDataEnvelope.self, from: Data(buffer: try await owner.get("/api/v1/me/export").body))
            let kept = try #require(export.workingCorpora.first { $0.id.uuidString.lowercased() == saved.id.lowercased() })
            // Each once and sorted, as the app's `WorkingCorpus.init` keeps them, where the range read them by date:
            // "oct10" before "oct2".
            #expect(kept.documentKeys == Self.entries(from: "1962-10-02", to: "1962-10-02").map(\.key).sorted())
            #expect(kept.documentKeys.count == 8_000)

            for (range, words) in [
                ("from=1962-10-01&to=1962-10-04", "The range cannot be saved: its first day with documents, Oct 1, 1962, holds 15,001 of them, more than the 15,000 a working corpus keeps."),
                ("from=1950-01-01&to=1950-12-31", "The range holds no document, so there is nothing to save."),
            ] {
                let refused = try await Self.save(owner, "\(Self.chronology)?\(range)")
                #expect(Self.plain(try problem(refused, .badRequest).detail) == words && problemCode(refused) == "CAPTURE_REFUSED", "\(range)")
            }
            #expect(try decode(WorkingCorpusList.self, try await owner.get("/api/v1/me/working-corpora")).total == 1, "nothing refused was kept")
        }
    }

    /// The graph's three paths over the synthetic export's graph of d1, its one node: the question, named for the
    /// document with the reader's stamp; the save; and the seeds of a visit, with the picker's basis in this server's words
    /// and the name a plan takes.
    @Test(arguments: UserStoreKind.available) func theGraphsSavesHoldItsDocuments(_ kind: UserStoreKind) async throws {
        let fixture = try await CaptureSaveFixture(kind: kind)
        defer { fixture.test.close() }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let asked = try await owner.get("\(Self.graph)/working-corpus?timeZone=UTC")
            #expect(asked.status == .ok, "\(String(buffer: asked.body))")
            let question = try decode(CorpusDerivation.self, asked)
            #expect(question.refusal == nil && (question.documentCount ?? 0) >= 1)
            #expect(question.name?.hasPrefix("Cross-references of \(Self.named), ") == true && question.name?.hasSuffix(" — \(Self.stamp)") == true)
            #expect(question.sourceDescription?.hasPrefix("Cross-reference graph of \(Self.named), ") == true)
            #expect(question.statement?.first == "\(question.sourceDescription ?? "").")

            let response = try await Self.save(owner, "\(Self.graph)/working-corpus")
            #expect(response.status == .created, "\(String(buffer: response.body))")
            let saved = try decode(WorkingCorpus.self, response)
            #expect(saved.name == question.name && saved.sourceDescription == question.sourceDescription)
            #expect(saved.documentCount == question.documentCount && saved.sourceQuery == nil)
            #expect(saved.wasTruncatedAtCapture == false && saved.totalMatchCountAtCapture == question.documentCount)
            #expect(saved.capturedAt == UserStoreDate.text(CorpusDerivationFixture.now))

            let visit = try decode(GraphVisitDocuments.self, try await owner.get("\(Self.graph)/visit-documents"))
            #expect(visit.refusal == nil && visit.documents.map { "\($0.volumeId)/\($0.documentId)" }.contains("\(Self.volume)/d1"))
            #expect(visit.documents.count == question.documentCount)
            #expect(visit.basis?.hasPrefix("from the cross-reference graph of \(Self.named), ") == true)
            #expect(visit.basis?.contains(". On this server a visit of these documents lists ") == true)
            #expect(visit.basis?.contains("device") == false && visit.basis?.hasSuffix(".") == true)
            // The plan's name is the corpus's subject, with no stamp.
            #expect(visit.suggestedName.map { "\($0) — \(Self.stamp)" } == question.name)
            #expect(try decode(WorkingCorpusList.self, try await owner.get("/api/v1/me/working-corpora")).total == 1, "the visit's seeds save no corpus")
        }
    }

    /// What the routes refuse before the kit is asked: a parameter or field neither takes, a range or a graph's request
    /// that does not read, a time zone that is none, a volume the catalogue does not list and a document id that is none.
    @Test(arguments: UserStoreKind.available) func theRequestsTheRoutesRefuse(_ kind: UserStoreKind) async throws {
        let fixture = try await CaptureSaveFixture(kind: kind)
        defer { fixture.test.close() }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            for (path, code) in [
                ("\(Self.chronology)?from=1960-11-09", "INVALID_PARAMETER"),
                ("\(Self.chronology)?from=1960-11-09&to=November", "INVALID_PARAMETER"),
                ("\(Self.chronology)?from=1960-11-09&to=1960-11-10&order=newest", "UNKNOWN_PARAMETER"),
                ("\(Self.chronology)?from=1960-11-09&to=1960-11-10&series=frus1961-63v06", "UNKNOWN_PARAMETER"),
                ("\(Self.chronology)?from=1960-11-09&to=1960-11-10&legendFiltered=maybe", "INVALID_PARAMETER"),
                ("\(Self.chronology)?from=1960-11-09&to=1960-11-10&timeZone=Mars/Olympus", "INVALID_PARAMETER"),
                ("\(Self.graph)/working-corpus?degree=4", "INVALID_PARAMETER"),
                ("\(Self.graph)/working-corpus?scope=all", "UNKNOWN_PARAMETER"),
                ("\(Self.graph)/working-corpus?timeZone=Mars/Olympus", "INVALID_PARAMETER"),
                ("\(Self.graph)/visit-documents?timeZone=UTC", "UNKNOWN_PARAMETER"),
                ("\(Self.graph)/visit-documents?from=1", "INVALID_PARAMETER"),
                ("/api/v1/me/volumes/frus1800nowhere/documents/d1/graph/working-corpus", "VOLUME_NOT_FOUND"),
                ("/api/v1/me/volumes/frus1800nowhere/documents/d1/graph/visit-documents", "VOLUME_NOT_FOUND"),
                ("/api/v1/me/volumes/\(Self.volume)/documents/\(String(repeating: "d", count: 257))/graph/visit-documents", "INVALID_PARAMETER"),
                // A graph is saved only of a document the served index holds, though the graph's own path draws one of
                // any catalogued document: one the volume lacks, and one of a catalogued volume the server does not serve.
                ("/api/v1/me/volumes/\(Self.volume)/documents/d99999/graph/working-corpus", "DOCUMENT_NOT_FOUND"),
                ("/api/v1/me/volumes/\(Self.volume)/documents/d99999/graph/visit-documents", "DOCUMENT_NOT_FOUND"),
                ("/api/v1/me/volumes/frus1961-63v05/documents/d134/graph/working-corpus", "DOCUMENT_NOT_FOUND"),
            ] {
                let response = try await owner.get(path)
                #expect(response.status != .ok && problemCode(response) == code, "\(path): \(String(buffer: response.body))")
            }
            for (path, body, code) in [
                ("\(Self.chronology)?from=1960-11-09&to=1960-11-10", ["timeZone": "Mars/Olympus"], "INVALID_FIELD"),
                ("\(Self.chronology)?from=1960-11-09&to=1960-11-10", ["name": "Mine"], "UNKNOWN_FIELD"),
                ("\(Self.chronology)?from=1960-11-09&to=1960-11-10&timeZone=UTC", ["timeZone": "UTC"], "UNKNOWN_PARAMETER"),
                ("\(Self.chronology)?from=1960-11-09&to=1960-11-10&legendFiltered=true", ["timeZone": "UTC"], "UNKNOWN_PARAMETER"),
                ("\(Self.graph)/working-corpus", ["timeZone": "Mars/Olympus"], "INVALID_FIELD"),
                ("\(Self.graph)/working-corpus", ["timeZone": "UTC", "name": "Mine"], "UNKNOWN_FIELD"),
                ("\(Self.graph)/working-corpus?timeZone=UTC", ["timeZone": "UTC"], "UNKNOWN_PARAMETER"),
            ] as [(String, [String: Any], String)] {
                let response = try await Self.save(owner, path, body)
                #expect(response.status == .badRequest && problemCode(response) == code, "\(path) \(body): \(String(buffer: response.body))")
            }
            let unindexed = try await Self.save(owner, "/api/v1/me/volumes/\(Self.volume)/documents/d99999/graph/working-corpus", ["timeZone": "UTC"])
            #expect(unindexed.status == .notFound && problemCode(unindexed) == "DOCUMENT_NOT_FOUND")
            #expect(try decode(WorkingCorpusList.self, try await owner.get("/api/v1/me/working-corpora")).total == 0, "nothing refused was kept")
            // A save carries the reader's token, as every change does.
            let unsigned = try await owner.send(.post, "\(Self.graph)/working-corpus", #"{"timeZone":"UTC"}"#, token: "stale")
            #expect(unsigned.status == .forbidden && problemCode(unsigned) == "CSRF_TOKEN_INVALID")
        }
        // A server that keeps no user data saves nothing.
        let off = try await UserDataFixture(userData: false, indexed: true)
        defer { withExtendedLifetime(off) {} }
        try await off.app.test(.router) { client in
            let browser = Browser(client: client)
            for path in ["\(Self.chronology)?from=1960-11-09&to=1960-11-10", "\(Self.graph)/working-corpus", "\(Self.graph)/visit-documents"] {
                let refused = try await browser.get(path)
                #expect(refused.status == .forbidden && problemCode(refused) == "USER_DATA_OFF", "\(path)")
            }
        }
    }
}
