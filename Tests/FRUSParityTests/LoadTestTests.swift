// Check 12's harness (PLAN's S36b), kept working where the full corpus never runs: a few readers signed in to a server over
// the fixtures, who search, read and write for a turn or two each, by what they do rather than by the clock, and whose
// answers are held to the idle server's; a server that answers wrongly and fails in each way a run looks for; and, with no
// server, the order, the pauses, the percentiles and the gate's rules, which decide whether a run passes. Times here say
// nothing of the targets: the server is a debug build under a suite.

#if canImport(Glibc)
import Glibc
#else
import Darwin
#endif
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Hummingbird
import HummingbirdTesting
import ParityFormat
import Synchronization
import Testing

@testable import FRUSLightAPI
@testable import FRUSParity

@Suite struct LoadTestTests {
    // MARK: The run, over the fixtures

    /// Each thing a reader does is done, every request answered, every total and first page the idle server's, and every write
    /// read back; a page says whether its volume was held; and the report, its gates and its words come from the record.
    @Test func readersSearchReadAndWriteOverTheFixtures() async throws {
        try await Self.serving { api, accounts in
            var settings = LoadTest.Settings()
            settings.readers = 4
            settings.duration = 600
            settings.warmUp = 0
            settings.pause = .init(mean: 0.01, longest: 0.05, word: 0.01)
            settings.turns = 3
            settings.mix = Self.everything
            let queries = try Self.queries(finding: 10) + [try Self.queryFindingNothing(), try Self.refusedQuery()]
            let idle = try await LoadTest.idleAnswers(queries, account: accounts[0], api: api, publicURL: Self.publicURL)
            #expect(idle.map(\.id) == queries.map(\.id))
            #expect(idle.filter { $0.total == nil }.map(\.id) == [queries[11].id], "the kit refuses this one and no other")
            #expect(idle.filter { $0.total == 0 }.map(\.id) == [queries[10].id])

            let outcome = try await LoadTest.run(settings, accounts: accounts, queries: queries, idle: idle, api: api,
                                                 publicURL: Self.publicURL)
            let report = outcome.report
            let samples = outcome.record.samples
            #expect(report.failures == [])
            #expect(report.wrong == [])
            #expect(report.notReadBack == [])
            #expect(report.isRight && report.isWhole)
            #expect(report.pagesUnsaid == 0, "every page says whether the server held its volume")
            // A turn of each reader's asks for one of the queries, and the twelve are asked once.
            let searches = samples.filter { $0.operation == .search }
            #expect(Set(searches.compactMap(\.query)) == Set(queries.map(\.id)) && searches.count == 12)
            #expect(searches.filter { $0.status == 400 }.map(\.query) == [queries[11].id], "asked, and refused as the idle server refused it")
            #expect(report.answerable == 11 && report.unmeasured == [] && report.slowest.count == 5)
            // The inspector is asked of each word's end and of the whole, and what found nothing is explained and has no facets.
            // A search asked again has its words in the box already, and its account asked again with it.
            let words = queries.reduce(0) { $0 + LoadReader.typed($1.query).count + (LoadReader.inspectPath($1, text: $1.query) == nil ? 0 : 1) }
            #expect(samples.count { $0.operation == .inspect } == words + samples.count { $0.operation == .searchAgain })
            // The search screen's three lists, which the browser keeps for a minute: asked for by each reader once in the first,
            // however slow the server is.
            #expect(samples.count { $0.operation == .lists && $0.at < 60 } == 12)
            #expect(samples.filter { $0.operation == .explain || $0.operation == .fallback }.map(\.query) == [queries[10].id, queries[10].id])
            #expect(!samples.contains { $0.operation == .facet && $0.query == queries[10].id })
            // Four readers with a write of each kind to begin with: each kind was made, and read back.
            for operation in LoadTest.Operation.allCases where ![.readiness, .cloud].contains(operation) {
                #expect(samples.contains { $0.operation == operation }, "\(operation)")
            }
            #expect(report.readBack >= 4)
            #expect(report.server?.index?.documents == 393)
            #expect(report.gates.map(\.target) == LoadTest.Target.allCases)
            for gate in report.gates { #expect((gate.times?.count ?? 0) > 0, "\(gate.target)") }
            // The sign-ins and the status were asked before the run began, and are no part of its time.
            #expect(samples.filter { $0.at < 0 }.map(\.operation) == [.signIn, .signIn, .signIn, .signIn, .shell])
            #expect(abs(outcome.record.began - Date().timeIntervalSince1970) < 600)
            let text = report.text
            #expect(text.contains("Failed requests: 0 of \(LoadTest.grouped(report.requests))   held"), "\(text)")
            #expect(text.contains("Keyword search, each page with its count"), "\(text)")
            #expect(text.contains("Queries measured: each of the 11 the kit does not refuse"), "\(text)")
            // The report is the record's: read back from JSON, it makes the same one.
            let kept = try JSONDecoder().decode(LoadTest.Outcome.self, from: try JSONEncoder().encode(outcome))
            #expect(LoadTest.report(kept.record, settings: kept.report.settings, server: kept.report.server) == report)
        }
    }

    /// An answer other than the idle server's is found, and an account the server does not know stops a run before it begins.
    @Test func aWrongAnswerIsFound() async throws {
        try await Self.serving { api, accounts in
            var settings = LoadTest.Settings()
            settings.readers = 1
            settings.duration = 600
            settings.warmUp = 0
            settings.pause = .none
            settings.turns = 1
            settings.mix = LoadTest.Mix()
            settings.mix.facet = 1
            let query = try #require(try Self.queries(finding: 1).first)
            let idle = try await LoadTest.idleAnswers([query], account: accounts[0], api: api, publicURL: Self.publicURL)
            let total = try #require(idle.first?.total)
            let other = [LoadTest.IdleAnswer(id: query.id, total: total + 1, first: idle[0].first, seconds: 0, exact: false)]
            let outcome = try await LoadTest.run(settings, accounts: accounts, queries: [query], idle: other, api: api,
                                                 publicURL: Self.publicURL)
            #expect(outcome.report.failures == [])
            #expect(outcome.report.wrong.count >= 2, "the search's total and the section's: \(outcome.report.wrong)")
            #expect(!outcome.report.passes && !outcome.report.isRight)

            let stranger = [LoadTest.Account(name: "nobody", password: "not a password of theirs")]
            await #expect(throws: LoadTest.Refusal.self) {
                _ = try await LoadTest.run(settings, accounts: stranger, queries: [query], idle: idle, api: api, publicURL: Self.publicURL)
            }
            settings.readers = accounts.count + 1
            await #expect(throws: LoadTest.Refusal.self) {
                _ = try await LoadTest.run(settings, accounts: accounts, queries: [query], idle: idle, api: api, publicURL: Self.publicURL)
            }
        }
    }

    /// A server that fails in each way a request can, and answers wrongly in each way an answer is checked for: a run over it
    /// names every one, and is not held. It is the fixtures' server, with one that changes its answers before it.
    @Test func eachFailureAndEachWrongAnswerIsNamed() async throws {
        try await Self.serving { api, accounts in
            var settings = LoadTest.Settings()
            settings.readers = 1
            settings.duration = 600
            settings.warmUp = 0
            settings.pause = .none
            settings.turns = 1
            settings.mix = Self.everything
            settings.mix.nextDocument = 0
            let query = try #require(try Self.queries(finding: 1).first)
            let idle = try await LoadTest.idleAnswers([query], account: accounts[0], api: api, publicURL: Self.publicURL)
            let framed = Mutex(Set<String>())
            let given = settings
            let outcome = try await FaultyServer(api: api) { request, answer in
                func edited(_ edit: (inout [String: Any]) -> Void) throws -> FaultyServer.Answer {
                    var object = try #require(try JSONSerialization.jsonObject(with: answer.body) as? [String: Any])
                    edit(&object)
                    return .answer(answer.status, try JSONSerialization.data(withJSONObject: object))
                }
                switch (request.method, request.uri.path.split(separator: "/").last ?? "") {
                case (.get, "notes"): return .answer(500, Data())
                case (.get, "summaries"): return .answer(404, Data(#"{"code":"NOT_THERE"}"#.utf8))
                case (.get, "tags") where request.uri.path.contains("/documents/"): return .cut
                case (.get, "search"): return try edited { $0["items"] = ($0["items"] as? [Any]).map { Array($0.reversed()) } }
                case (.get, "facets"): return try edited { $0["matchCount"] = 1 + ($0["matchCount"] as? Int ?? 0) }
                case (.post, "searches"): return try edited { $0["outcome"] = "skipped" }
                case (.get, "highlights"): return try edited { $0["items"] = [Any]() }
                case (.get, "html") where !framed.withLock({ $0.insert(request.uri.path).inserted }):
                    return .answer(200, answer.body + Data("<!-- another page -->".utf8))
                case (.get, _) where request.uri.path.contains("/documents/") && !request.uri.path.hasPrefix("/api/v1/me/")
                    && !request.uri.path.hasSuffix("/html"):
                    return try edited { object in
                        var document = object["document"] as? [String: Any]
                        document?["volumeId"] = "another"
                        object["document"] = document
                    }
                default: return .answer(answer.status, answer.body)
                }
            }.run { faulty in
                try await LoadTest.run(given, accounts: accounts, queries: [query], idle: idle, api: faulty, publicURL: Self.publicURL)
            }
            let report = outcome.report
            for failure in ["/notes: 500", "/summaries: 404 NOT_THERE"] {
                #expect(report.failures.contains { $0.contains(failure) }, "\(failure): \(report.failures)")
            }
            #expect(report.failures.contains { $0.contains("/tags: ") }, "a connection dropped within an answer: \(report.failures)")
            for wrong in ["another first page than the idle server's", "from the idle server", "the run was not recorded, skipped",
                          "its details are of another/", "another page in its frame"] {
                #expect(report.wrong.contains { $0.contains(wrong) }, "\(wrong): \(report.wrong)")
            }
            #expect(report.notReadBack.contains { $0.hasPrefix("a highlight on ") }, "\(report.notReadBack)")
            #expect(!report.passes && !report.isRight)
            #expect(report.text.contains("MISSED") && report.text.contains("WRONG") && report.text.contains("MISSING"), "\(report.text)")
        }
    }

    /// A write whose answer names no id, or that is not in its list as it was written, is named; and where no page names the
    /// version of its text, each is a wrong answer, nothing can be highlighted, and a run that wrote nothing is not held.
    @Test func aWriteNotThereAsItWasWrittenIsNamed() async throws {
        try await Self.serving { api, accounts in
            var settings = LoadTest.Settings()
            settings.duration = 600
            settings.warmUp = 0
            settings.pause = .none
            settings.turns = 1
            settings.mix = Self.everything
            settings.mix.nextDocument = 0
            let queries = try Self.queries(finding: 4)
            let idle = try await LoadTest.idleAnswers(queries, account: accounts[0], api: api, publicURL: Self.publicURL)
            func run(readers: Int, _ change: @escaping @Sendable (Request, (status: Int, body: Data)) throws -> FaultyServer.Answer) async throws
                -> LoadTest.Report {
                var settings = settings
                settings.readers = readers
                let given = settings
                return try await FaultyServer(api: api, change: change).run { faulty in
                    try await LoadTest.run(given, accounts: accounts, queries: queries, idle: idle, api: faulty, publicURL: Self.publicURL).report
                }
            }
            // Four readers, the first of whom highlights, the second notes, the third tags and the fourth collects.
            let lost = try await run(readers: 4) { request, answer in
                func edited(_ edit: (inout [String: Any]) -> Void) throws -> FaultyServer.Answer {
                    var object = try #require(try JSONSerialization.jsonObject(with: answer.body) as? [String: Any])
                    edit(&object)
                    return .answer(answer.status, try JSONSerialization.data(withJSONObject: object))
                }
                func eachItem(_ edit: (inout [String: Any]) -> Void) throws -> FaultyServer.Answer {
                    try edited { object in
                        object["items"] = (object["items"] as? [[String: Any]])?.map { item in
                            var item = item
                            edit(&item)
                            return item
                        }
                    }
                }
                switch (request.method, request.uri.path.split(separator: "/").last ?? "") {
                case (.get, "highlights"): return try eachItem { $0["endOffset"] = 9 }
                case (.get, "notes"): return try eachItem { $0["bodyText"] = "other words" }
                case (.post, "tags"): return try edited { $0["id"] = nil }
                case (.get, "collections") where request.uri.path == "/api/v1/me/collections": return try eachItem { $0["name"] = "another" }
                default: return .answer(answer.status, answer.body)
                }
            }
            for (what, how) in [("a highlight on ", "its endOffset is not as it was written"), ("a note on ", "its bodyText is not as it was written"),
                                ("a tag on ", "the answer that made it gives no id"), ("a collection, ", "its name is not as it was written")] {
                #expect(lost.notReadBack.contains { $0.hasPrefix(what) && $0.hasSuffix(how) }, "\(what): \(lost.notReadBack)")
            }
            #expect(lost.notReadBack.count == 4 && lost.failures == [] && lost.wrong == [], "\(lost.text)")
            #expect(!lost.passes && !lost.isRight)

            let unnamed = try await run(readers: 1) { _, answer in .unnamed(answer.status, answer.body) }
            #expect(unnamed.wrong.contains { $0.hasSuffix("its page names no version of its text") }, "\(unnamed.wrong)")
            #expect(unnamed.readBack == 0 && !unnamed.isWhole && unnamed.text.contains("Writes read back: NONE"), "\(unnamed.text)")
        }
    }

    /// A run by the clock lasts as long as it was told, its warm-up and the time measured: every reader goes on until both
    /// are over, and from the second on asks the queries the seed deals for it, whatever the warm-up asked.
    @Test func aRunLastsAsLongAsItIsTold() async throws {
        try await Self.serving { api, accounts in
            var settings = LoadTest.Settings()
            settings.readers = 2
            settings.warmUp = 1
            settings.duration = 2
            settings.pause = .init(mean: 0.02, longest: 0.1, word: 0)
            let queries = try Self.queries(finding: 7)
            let idle = try await LoadTest.idleAnswers(queries, account: accounts[0], api: api, publicURL: Self.publicURL)
            let outcome = try await LoadTest.run(settings, accounts: accounts, queries: queries, idle: idle, api: api, publicURL: Self.publicURL)
            let (report, record) = (outcome.report, outcome.record)
            #expect(report.failures == [] && report.wrong == [], "\(report.text)")
            #expect(report.toTheEnd == 2 && record.stopped.count == 2 && record.stopped.allSatisfy { $0 >= 3 }, "\(record.stopped)")
            #expect(report.text.contains("2 readers for 2 s after 1 s of warm-up") && report.text.contains("Readers: each of the 2 went on"))
            for reader in 0..<2 {
                var deal = LoadTest.Deal(seed: settings.seed, queries: queries.count, readers: 2, reader: reader)
                let asked = record.samples.filter { $0.reader == reader && $0.operation == .search && $0.at >= 1 }.map(\.query)
                let dealt = (0..<max(1, asked.count)).map { _ in queries[deal.next()].id as String? }
                // The warm-up's last turn may have begun just before its search was sent.
                #expect(asked == Array(dealt.prefix(asked.count)) || asked.dropFirst() == dealt.prefix(asked.count - 1), "\(asked), dealt \(dealt)")
            }
        }
    }

    /// A connection that closes unanswered fails the request it was opened for. One kept from an earlier request does not:
    /// the client asks again on another, as a browser does, which the harness cannot tell from a slow answer.
    @Test func aDroppedConnectionFailsARequestWhereItWasNew() async throws {
        let server = try DroppingServer()
        defer { server.stop() }
        let recorder = LoadRecorder()
        let browser = try LoadBrowser(reader: 0, api: server.url, publicURL: nil, timeout: 60, recorder: recorder)
        defer { browser.close() }
        server.plan([.drop])
        let dropped = await browser.send(.notes, "/first")
        #expect(dropped.failure != nil && dropped.status == 0, "\(dropped)")
        server.plan([.answer, .drop, .answer])
        #expect(await browser.send(.notes, "/second").failure == nil)
        let resent = await browser.send(.notes, "/third")
        #expect(resent.failure == nil && resent.status == 200, "\(resent)")
        #expect(server.asked == ["/first", "/second", "/third", "/third"], "asked again by the client")
        #expect(recorder.taken.samples.map { $0.failure == nil } == [false, true, true])
    }

    /// A request that has had no answer when its time is up fails, and is said to have waited so long.
    @Test func aRequestNotAnsweredInTimeFails() async throws {
        let server = try DroppingServer()
        defer { server.stop() }
        let recorder = LoadRecorder()
        let browser = try LoadBrowser(reader: 0, api: server.url, publicURL: nil, timeout: 1, recorder: recorder)
        defer { browser.close() }
        server.plan([.silence])
        let silent = await browser.send(.notes, "/first")
        #expect(silent.status == 0 && silent.failure?.contains("/first: no answer in 1 s") == true, "\(silent)")
        #expect(recorder.taken.samples.count == 1 && recorder.taken.samples.allSatisfy { $0.seconds > 0.9 }, "\(recorder.taken.samples)")
    }

    // MARK: What the Query Inspector asks

    /// The inspector asks of each word's end, and of nothing where the box and the filters are empty, as the strip does.
    @Test func theInspectorAsksAsTheBoxIsTyped() throws {
        #expect(LoadReader.typed("berlin crisis 1961") == ["berlin", "berlin crisis"])
        #expect(LoadReader.typed("\"test  ban\"") == ["\"test"])
        #expect(LoadReader.typed("berlin") == [] && LoadReader.typed("  ") == [] && LoadReader.typed("") == [])
        let query = ParityQuery(id: "q", rule: "r", query: " berlin crisis ")
        #expect(LoadReader.inspectPath(query, text: query.query) == "/api/v1/search/inspect?keywords=berlin+crisis")
        #expect(LoadReader.inspectPath(query, text: " ") == nil)
        var filters = QueryFilters()
        filters.phrase = "test ban"
        #expect(LoadReader.inspectPath(ParityQuery(id: "q", rule: "r", query: "", filters: filters), text: "")
            == "/api/v1/search/inspect?keywords=&phrase=test+ban")
    }

    // MARK: The order and the pauses

    /// Every query is asked once before any is asked twice, whoever asks, in an order the seed gives.
    @Test func everyQueryIsAskedBeforeAnyIsAskedTwice() {
        func round(seed: UInt64, _ round: Int) -> [Int] {
            let readers = 20, queries = 482
            var deals = (0..<readers).map { LoadTest.Deal(seed: seed, queries: queries, readers: readers, reader: $0) }
            var asked: [Int] = []
            for _ in 0..<(queries * (round + 1) / readers + 1) { for reader in deals.indices { asked.append(deals[reader].next()) } }
            return Array(asked[(queries * round)..<(queries * (round + 1))])
        }
        #expect(round(seed: 1, 0).sorted() == Array(0..<482))
        #expect(round(seed: 1, 1).sorted() == Array(0..<482))
        #expect(round(seed: 1, 0) != round(seed: 1, 1), "each round has an order of its own")
        #expect(round(seed: 1, 0) == round(seed: 1, 0))
        #expect(round(seed: 1, 0) != round(seed: 2, 0))
    }

    /// A pause is TPC-W's think time: exponential, with a mean of 7 seconds, and 70 at most. A stress run's is none.
    @Test func aPauseIsDrawnFromTheSeed() {
        var generator = LoadTest.SeededGenerator(seed: 1, reader: 3, purpose: 2)
        let pauses = (0..<200_000).map { _ in LoadTest.Pause.person.draw(&generator) }
        let mean = pauses.reduce(0, +) / Double(pauses.count)
        #expect(abs(mean - 7) < 0.1, "\(mean)")
        #expect(pauses.allSatisfy { $0 >= 0 && $0 <= 70 })
        #expect(pauses.contains(70), "one in e^10 is cut at 70")
        // Half of an exponential's draws fall below its mean's logarithm of two.
        let below = Double(pauses.count { $0 < 7 * log(2) }) / Double(pauses.count)
        #expect(abs(below - 0.5) < 0.01, "\(below)")
        var again = LoadTest.SeededGenerator(seed: 1, reader: 3, purpose: 2)
        #expect((0..<100).map { _ in LoadTest.Pause.person.draw(&again) } == Array(pauses.prefix(100)))
        var another = LoadTest.SeededGenerator(seed: 1, reader: 4, purpose: 2)
        #expect(LoadTest.Pause.person.draw(&another) != pauses[0], "each reader's are their own")
        #expect(LoadTest.Pause.none.draw(&another) == 0)
    }

    // MARK: The figures and the gate

    /// A percentile is by nearest rank: the smallest time that so many in a hundred do not pass.
    @Test func aPercentileIsByNearestRank() throws {
        let hundred = try #require(LoadTest.Distribution((1...100).map(Double.init).shuffled()))
        #expect(hundred.count == 100 && hundred.median == 50 && hundred.p95 == 95 && hundred.p99 == 99 && hundred.slowest == 100)
        let twenty = try #require(LoadTest.Distribution((1...20).map(Double.init)))
        #expect(twenty.median == 10 && twenty.p95 == 19 && twenty.p99 == 20)
        let one = try #require(LoadTest.Distribution([0.4]))
        #expect(one.median == 0.4 && one.p95 == 0.4 && one.p99 == 0.4 && one.slowest == 0.4)
        #expect(LoadTest.Distribution([]) == nil)
    }

    private static let settings: LoadTest.Settings = {
        var settings = LoadTest.Settings()
        settings.warmUp = 100
        settings.duration = 100
        return settings
    }()

    /// A run just inside every target: 20 searches, 20 warm pages, 20 in their frames and 20 facet sections, 19 of each at
    /// the target.
    private static func held() -> LoadTest.Record {
        var record = LoadTest.Record()
        record.answerable = ["q001", "q002"]
        (record.checked, record.readBack) = (40, 10)
        record.stopped = Array(repeating: 200, count: 20)
        for place in 0..<20 {
            let at = 100 + Double(place)
            func add(_ operation: LoadTest.Operation, _ seconds: Double, query: String? = nil, volumeHeld: Bool? = nil) {
                record.samples.append(.init(at: at, reader: place, operation: operation, query: query, seconds: place == 0 ? 60 : seconds,
                                            status: 200, volumeHeld: volumeHeld))
            }
            add([.search, .nextPage, .searchAgain][place % 3], 1.5, query: place == 0 ? "q002" : "q001")
            add(.page, 0.3, volumeHeld: true)
            add(.frame, 0.3, volumeHeld: true)
            add(.facet, 3)
        }
        return record
    }

    private static func passes(_ record: LoadTest.Record) -> Bool { LoadTest.report(record, settings: settings, server: nil).passes }

    /// Each target holds its own requests' 95th percentile: one in twenty may pass it, and two may not.
    @Test(arguments: LoadTest.Target.allCases) func aTargetIsHeldByItsRequests95thPercentile(_ target: LoadTest.Target) {
        #expect(Self.passes(Self.held()))
        var missed = Self.held()
        let operation: LoadTest.Operation = switch target { case .search: .nextPage; case .warmPage: .page; case .warmFrame: .frame; case .facet: .facet }
        missed.samples.append(.init(at: 150, reader: 1, operation: operation, seconds: target.seconds + 0.001, status: 200, volumeHeld: true))
        let report = LoadTest.report(missed, settings: Self.settings, server: nil)
        #expect(!report.passes && report.gates.filter { !$0.held }.map(\.target) == [target])
        #expect(report.text.contains("MISSED") && report.isRight)
        // A target none was asked for is not held.
        var none = Self.held()
        none.samples.removeAll { target.covers($0) }
        #expect(!Self.passes(none))
    }

    /// What is no part of a target's figure: a request of the warm-up, or sent after the end; a page that waited on a parse,
    /// or that does not say; a search the kit refuses; and what is asked beside a search or a page.
    @Test func whatATargetLeavesOut() {
        var record = Self.held()
        let slow: [LoadTest.Sample] = [
            .init(at: 99.9, reader: 1, operation: .search, seconds: 30, status: 200),
            .init(at: 200, reader: 1, operation: .search, seconds: 30, status: 200),
            .init(at: 150, reader: 1, operation: .page, seconds: 30, status: 200, volumeHeld: false),
            .init(at: 150, reader: 1, operation: .frame, seconds: 30, status: 200),
            .init(at: 150, reader: 1, operation: .search, seconds: 30, status: 400),
            .init(at: 150, reader: 1, operation: .inspect, seconds: 30, status: 200),
            .init(at: 150, reader: 1, operation: .details, seconds: 30, status: 200),
        ]
        for sample in slow { for _ in 0..<5 { record.samples.append(sample) } }
        let report = LoadTest.report(record, settings: Self.settings, server: nil)
        #expect(report.passes)
        #expect(report.coldPages?.count == 5 && report.pagesUnsaid == 5)
        // But each is shown beside the targets.
        #expect(report.operations.map(\.title).contains(LoadTest.Operation.inspect.title))
        #expect(report.text.contains("5 pages came without saying whether the server held their volume"), "\(report.text)")
    }

    /// The report names the queries no search measured was of, the warm-up's being none, and the slowest of those measured.
    @Test func aQueryNotMeasuredIsNamed() {
        let held = LoadTest.report(Self.held(), settings: Self.settings, server: nil)
        #expect(held.unmeasured == [] && held.slowest.first == .init(query: "q002", seconds: 60) && held.slowest.count == 5)
        #expect(held.text.contains("Queries measured: each of the 2 the kit does not refuse"), "\(held.text)")
        #expect(held.text.contains("The slowest searches: q002 60.00 s, q001 1.50 s"), "\(held.text)")
        var record = Self.held()
        record.answerable.append("q003")
        record.samples.append(.init(at: 99, reader: 1, operation: .search, query: "q003", seconds: 1, status: 200))
        let report = LoadTest.report(record, settings: Self.settings, server: nil)
        #expect(report.unmeasured == ["q003"])
        #expect(report.text.contains("Queries measured: 2 of the 3 the kit does not refuse, and not q003\n"), "\(report.text)")
        record.answerable += (104...130).map { "q\($0)" }
        let short = LoadTest.report(record, settings: Self.settings, server: nil)
        #expect(short.unmeasured.count == 28)
        #expect(short.text.contains(", and not q003, q104, q105, q106, q107, q108, q109, q110, q111, q112, 18 more\n"), "\(short.text)")
    }

    /// One failure fails the run, in the warm-up too; so does one wrong answer, and one write not read back.
    @Test func oneFailureFailsTheRun() {
        var failed = Self.held()
        failed.samples.append(.init(at: 3, reader: 1, operation: .notes, seconds: 60, status: 0, failure: "GET /notes: no answer in 60 s"))
        #expect(!Self.passes(failed))
        #expect(LoadTest.report(failed, settings: Self.settings, server: nil).text.contains("GET /notes: no answer in 60 s"))
        var different = Self.held()
        different.wrong = ["q001: 3 results, 4 from the idle server"]
        #expect(!Self.passes(different))
        var lost = Self.held()
        lost.notReadBack = ["a note"]
        #expect(!Self.passes(lost))
    }

    /// A run that was not made whole is not held, however good its times: one whose readers stopped before the time was up,
    /// or that checked no answer, or read back no write. Nor does one say that word clouds were counted where none was.
    @Test func aRunNotMadeWholeIsNotHeld() {
        func report(_ change: (inout LoadTest.Record) -> Void) -> LoadTest.Report {
            var record = Self.held()
            change(&record)
            return LoadTest.report(record, settings: Self.settings, server: nil)
        }
        let whole = report { _ in }
        #expect(whole.passes && whole.text.contains("Readers: each of the 20 went on until the time was up"), "\(whole.text)")
        for (said, short) in [("ONLY 19 of the 20 went on until the time was up", report { $0.stopped[7] = 199.9 }),
                              ("ONLY 19 of the 20 went on until the time was up", report { $0.stopped.removeLast() }),
                              ("Answers checked: NONE", report { $0.checked = 0 }), ("Writes read back: NONE", report { $0.readBack = 0 })] {
            #expect(!short.passes && short.isRight && short.gates.allSatisfy(\.held), "\(said)")
            #expect(short.text.contains(said), "\(short.text)")
        }
        var settings = Self.settings
        settings.countsClouds = true
        #expect(LoadTest.report(Self.held(), settings: settings, server: nil).text.contains("no live word cloud was counted"))
    }

    @Test func whatAPageSaysOfItsVolume() {
        #expect(LoadBrowser.volumeHeld("volume;desc=\"held\"") == true)
        #expect(LoadBrowser.volumeHeld("volume;desc=\"parsed\";dur=812") == false)
        #expect(LoadBrowser.volumeHeld("cache;desc=\"held\", volume; desc=\"parsed\"; dur=1") == false)
        #expect(LoadBrowser.volumeHeld("volume;dur=3") == nil)
        #expect(LoadBrowser.volumeHeld("db;dur=3") == nil)
        #expect(LoadBrowser.volumeHeld(nil) == nil)
    }

    @Test func accountsAreReadALineEach() {
        #expect(LoadTest.Account.read("reader01 a pass word\nreader02 b\n\nnameless\n")
            == [.init(name: "reader01", password: "a pass word"), .init(name: "reader02", password: "b")])
    }

    // MARK: The server

    /// The address people open, as an install's `FRUS_PUBLIC_URL` is, which the port a test's server is given is not.
    static let publicURL = "http://localhost:8080"

    /// A reader who does each thing a reader may, every turn.
    static let everything: LoadTest.Mix = {
        var mix = LoadTest.Mix()
        (mix.nextPage, mix.facet, mix.write, mix.nextDocument, mix.meaning) = (1, 1, 1, 1, 1)
        return mix
    }()

    /// A query of words that the kit refuses over any index.
    static func refusedQuery() throws -> ParityQuery {
        try #require(try QueryList.load(Repository.layout.queries).first { $0.id == "q093" })
    }

    /// The count each of check 3's queries has over the fixtures, by its id.
    private static func totals() throws -> [String: Int] {
        let golden = try GoldenJSON.read(ResultsGolden.self, from: Repository.layout.golden.appendingPathComponent(GoldenFile.results.rawValue))
        return Dictionary(golden.queries.compactMap { record in record.count.map { (record.id, $0) } }, uniquingKeysWith: { first, _ in first })
    }

    /// A query of two words or more that finds nothing over the fixtures.
    static func queryFindingNothing() throws -> ParityQuery {
        let totals = try totals()
        return try #require(try QueryList.load(Repository.layout.queries).first { totals[$0.id] == 0 && !LoadReader.typed($0.query).isEmpty })
    }

    /// `count` queries of check 3's that find more than one page over the fixtures, with an exact word among them.
    static func queries(finding count: Int) throws -> [ParityQuery] {
        let all = try QueryList.load(Repository.layout.queries)
        let totals = try totals()
        let exact = Set(try SearchTiming.exactWordQueries(all).map(\.id))
        let many = all.filter { (totals[$0.id] ?? 0) > SearchTiming.pageLimit }
        let chosen = many.filter { exact.contains($0.id) }.prefix(2) + many.filter { !exact.contains($0.id) }.prefix(max(0, count - 2))
        return Array(chosen.prefix(count))
    }

    /// A server of local accounts over the fixture index, on a real socket, with four readers' accounts, which searches by
    /// meaning with the encoder's stand-in.
    static func serving(_ body: @escaping @Sendable (URL, [LoadTest.Account]) async throws -> Void) async throws {
        let copy = try await FixtureIndex.value().copy
        let directory = try TemporaryDirectory()
        defer { withExtendedLifetime(directory) {} }
        let files = DataDirectory(root: directory.url.appendingPathComponent("data"))
        try RepositoryFiles.mountTEI(ParityFixtures.volumes, at: files.volumesDirectory)
        let app = try await buildApplication(configuration: ServerConfiguration(
            auth: .local, dataDirectory: files.root, publicURL: publicURL, importPollInterval: .milliseconds(50),
            resourcesDirectory: ServedFixture.resources, languageDirectory: RepositoryFiles.language,
            semanticShards: RepositoryFiles.semanticShards),
            encoder: try StandInEncoder.settings(in: directory.url.appendingPathComponent("model")))
        // Made beside the running server, as `frus-teams user add` makes them.
        let accounts = (1...4).map { LoadTest.Account(name: "reader\($0)", password: "a password of reader \($0)'s") }
        do {
            let store = try await SQLiteUserStore(url: files.userStore, backupsDirectory: files.backupsDirectory)
            let hasher = PasswordHasher(.leastCost)
            for account in accounts {
                _ = try store.addAccount(account.name, displayName: account.name, role: .reader,
                                         passwordHash: try hasher.hash(account.password), at: Date())
            }
        }
        try await app.test(.live) { client in
            let staged = directory.url.appendingPathComponent("staged.sqlite")
            try FileManager.default.copyItem(at: copy, to: staged)
            try FileManager.default.moveItem(at: staged, to: files.importDirectory.appendingPathComponent("fixtures.sqlite"))
            var looks = 0
            while try await client.execute(uri: "/readyz", method: .get).status != .ok {
                looks += 1
                try #require(looks < 2_400, "the import did not end in two minutes")
                try await Task.sleep(for: .milliseconds(50))
            }
            let port = try #require(client.port)
            try await body(try #require(URL(string: "http://localhost:\(port)")), accounts)
        }
    }
}

/// A server that asks `api` what it is asked itself, and answers as `change` says of that answer.
private struct FaultyServer {
    enum Answer: Sendable {
        case answer(Int, Data)
        /// The same without the header that names the version of a page's text.
        case unnamed(Int, Data)
        /// Less of an answer than its length says, and then the connection closed.
        case cut
    }

    private struct Cut: Error {}

    let api: URL
    let change: @Sendable (Request, (status: Int, body: Data)) throws -> Answer

    func run<T: Sendable>(_ body: @escaping @Sendable (URL) async throws -> T) async throws -> T {
        let (api, change) = (String(api.absoluteString.prefix { $0 != "?" }), change)
        // Each reader's cookie is passed on as it came: a session that keeps cookies would send one reader's for another.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.httpMaximumConnectionsPerHost = 32
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let responder = CallbackResponder<BasicRequestContext> { request, _ in
            var request = request
            var asked = URLRequest(url: try #require(URL(string: api + request.uri.description)))
            asked.httpMethod = request.method.rawValue
            for field in request.headers where field.name != .contentLength { asked.setValue(field.value, forHTTPHeaderField: field.name.canonicalName) }
            asked.setValue(request.head.authority, forHTTPHeaderField: "Host")
            let sent = try await request.collectBody(upTo: 1 << 20)
            if sent.readableBytes > 0 { asked.httpBody = Data(sent.readableBytesView) }
            let (body, response) = try await session.data(for: asked)
            let http = try #require(response as? HTTPURLResponse)
            var headers = HTTPFields()
            for name in [.setCookie, .contentType, ReaderRoutes.serverTimingHeader, ReaderRoutes.renderingVersionHeader] {
                if let value = http.value(forHTTPHeaderField: name.canonicalName) { headers[name] = value }
            }
            switch try change(request, (http.statusCode, body)) {
            case .answer(let status, let body):
                return Response(status: .init(code: status), headers: headers, body: .init(byteBuffer: ByteBuffer(bytes: body)))
            case .unnamed(let status, let body):
                headers[ReaderRoutes.renderingVersionHeader] = nil
                return Response(status: .init(code: status), headers: headers, body: .init(byteBuffer: ByteBuffer(bytes: body)))
            case .cut:
                return Response(status: .ok, headers: headers, body: .init(contentLength: body.count + 1) { writer in
                    try await writer.write(ByteBuffer(bytes: body.prefix(1)))
                    throw Cut()
                })
            }
        }
        let made = Mutex<T?>(nil)
        try await Application(responder: responder, configuration: .init(address: .hostname("localhost", port: 0))).test(.live) { client in
            let port = try #require(client.port)
            let result = try await body(try #require(URL(string: "http://localhost:\(port)")))
            made.withLock { $0 = result }
        }
        return try #require(made.withLock { $0 })
    }
}

/// A server on a plain socket that answers each request it reads as it is next told: with an empty object, on a connection
/// it keeps; by closing the connection without a byte; or not at all, until the client gives up and closes it.
private final class DroppingServer: @unchecked Sendable {
    enum Step { case answer, drop, silence }

    let url: URL
    private let listener: Int32
    private let state = Mutex<(steps: [Step], asked: [String])>(([], []))

    var asked: [String] { state.withLock { $0.asked } }

    init() throws {
        #if canImport(Glibc)
        let listener = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        #else
        let listener = socket(AF_INET, SOCK_STREAM, 0)
        #endif
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafeMutablePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
                listener >= 0 && bind(listener, address, length) == 0 && listen(listener, 8) == 0 && getsockname(listener, address, &length) == 0
            }
        }
        try #require(bound)
        self.listener = listener
        url = try #require(URL(string: "http://127.0.0.1:\(UInt16(bigEndian: address.sin_port))"))
        Thread.detachNewThread { [self] in
            while case let connection = accept(listener, nil, nil), connection >= 0 {
                while let path = Self.request(on: connection) {
                    let step = state.withLock { state in
                        state.asked.append(path)
                        return state.steps.isEmpty ? .drop : state.steps.removeFirst()
                    }
                    if step == .silence { continue }
                    guard step == .answer else { break }
                    let answer = Array("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}".utf8)
                    _ = write(connection, answer, answer.count)
                }
                close(connection)
            }
        }
    }

    func plan(_ steps: [Step]) { state.withLock { $0.steps = steps } }

    func stop() {
        shutdown(listener, Int32(SHUT_RDWR))
        close(listener)
    }

    /// The path of the next request on `connection`, which has no body, or nil once it is closed.
    private static func request(on connection: Int32) -> String? {
        var read = [UInt8](), byte: UInt8 = 0
        while !read.suffix(4).elementsEqual(Array("\r\n\r\n".utf8)) {
            guard recv(connection, &byte, 1, 0) == 1 else { return nil }
            read.append(byte)
        }
        return String(decoding: read, as: UTF8.self).split(separator: " ").dropFirst().first.map(String.init)
    }
}
