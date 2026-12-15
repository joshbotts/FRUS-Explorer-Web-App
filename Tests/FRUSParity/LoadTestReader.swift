// What a reader of check 12's load does, and what the browser app asks the server for it (PLAN's S36b; the settings, the
// order and the report are `LoadTest.swift`'s). Each request is the one `web/src` sends, with its session, its address
// and its token, and the requests a screen sends at once are sent at once.
//
// - Opening the app: whether the browser is signed in, whether the server is ready, which it asks again every half
//   minute, the user, their projects and preferences, the catalogue's volumes and the server's status, each asked once.
// - The search screen as it opens: the reader's tags, working corpora and volume scopes, which its filters offer. The
//   browser keeps a list of the reader's own for a minute, so a screen opened later asks again; a document's screen so asks
//   for their preferences.
// - A search: the Query Inspector asks what the box's text compiles to whenever it has stood for 300 ms, so after each word
//   of a reader who pauses there, and for the whole beside the search itself: the first twenty results and their count. Once
//   they are shown, the run is recorded in the reader's history, which counts the search again if the server has not kept its
//   count. A search that finds nothing asks which of its terms found nothing, and for the nearest by meaning where the
//   server searches so. Sometimes the next page, and a section of the facet panel, which is asked for as it is opened, and
//   whose button does nothing where nothing was found.
// - A document: its details, its page, what an update changed since the reader marked it, and the Research rail's five
//   lists, all at once; then the page again in its frame, which loads the page's four scripts; and the visit recorded. The
//   frame's fonts and figures are left out: the page names no font, and a figure is a file.
// - A highlight, a note, a tag or an entry in a collection of the reader's, each with the list it belongs to read again.
//   After a note or a tag, which a search may match, the results are asked for again when the reader goes back to them, and
//   the inspector's account with them.
//
// A reader goes on once everything a screen asked at once is answered, where a person need not wait for the last.
//
// What a reader asks for on other screens is left out: Browse, the timeline, the concordance, Collocates, Related, the
// analytics, the map, the exports and the rest.
//
// A note's words and a tag's are invented, consonants that no query of check 3's matches, so that what a reader writes
// never moves what their searches find. A browser opens six connections to a server at most. These open as many as a
// screen sends requests, so that every time is the server's and none a wait for the browser's own.

import FRUSCoreKit
import FRUSLightCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import ParityFormat
import Synchronization

// MARK: - The run

extension LoadTest {
    /// A run that could not be made: no account, or one the server refuses.
    public struct Refusal: Error, CustomStringConvertible {
        public let description: String
        init(_ description: String) { self.description = description }
    }

    /// Asks each query of the idle server once, one after another, as a reader asks it: what the answers under the load are
    /// held to, and what a search takes with no one else asking. It leaves in memory the index's pages that the searches read,
    /// as a server has them that has served for a while.
    public static func idleAnswers(_ queries: [ParityQuery], account: Account, api: URL, publicURL: String?,
                                   timeout: Double = Settings().timeout, progress: (Int) -> Void = { _ in }) async throws -> [IdleAnswer] {
        let browser = try LoadBrowser(reader: 0, api: api, publicURL: publicURL, timeout: timeout, recorder: nil)
        defer { browser.close() }
        try await browser.signIn(account)
        let exact = Set(try SearchTiming.exactWordQueries(queries).map(\.id))
        var answers: [IdleAnswer] = []
        for query in queries {
            let answer = await browser.send(.search, LoadReader.searchPath(query, offset: 0), query: query.id, expecting: [200, 400])
            if let failure = answer.failure { throw Refusal("the idle server failed a search: \(failure)") }
            let page = answer.status == 200 ? answer.decoded(LiveAPI.SearchPage.self) : nil
            guard answer.status == 400 || page != nil else { throw Refusal("the idle server's answer to \(query.id) is no page of results") }
            answers.append(IdleAnswer(id: query.id, total: page?.total, first: page?.items.map { "\($0.volumeId)/\($0.documentId)" } ?? [],
                                      seconds: answer.seconds, exact: exact.contains(query.id)))
            progress(answers.count)
        }
        return answers
    }

    /// Runs `settings.readers` readers at once for the warm-up and the time measured, each signed in with one of `accounts`,
    /// and returns what they recorded. The readers sign in one after another before it starts: the server verifies two
    /// passwords at once, and counts each attempt from one address until it succeeds.
    public static func run(_ settings: Settings, accounts: [Account], queries: [ParityQuery], idle: [IdleAnswer], api: URL,
                           publicURL: String?, progress: @escaping @Sendable (String) -> Void = { _ in }) async throws -> Outcome {
        guard settings.readers > 0, accounts.count >= settings.readers else {
            throw Refusal("\(settings.readers) readers need an account each, and \(accounts.count) were given")
        }
        let answers = Dictionary(idle.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        guard !queries.isEmpty, queries.allSatisfy({ answers[$0.id] != nil }) else {
            throw Refusal("the idle server's answers do not cover the queries: ask them again")
        }
        let recorder = LoadRecorder()
        var browsers: [LoadBrowser] = []
        defer { browsers.forEach { $0.close() } }
        for (place, account) in accounts.prefix(settings.readers).enumerated() {
            let browser = try LoadBrowser(reader: place, api: api, publicURL: publicURL, timeout: settings.timeout, recorder: recorder)
            browsers.append(browser)
            try await browser.signIn(account)
        }
        let counter = settings.countsClouds ? try LoadBrowser(reader: settings.readers, api: api, publicURL: publicURL,
                                                              timeout: settings.timeout, recorder: recorder) : nil
        defer { counter?.close() }
        let server = await browsers[0].send(.shell, "/api/v1/status").decoded(Server.self)
        let searchesByMeaning = server?.searchesByMeaning ?? false
        guard searchesByMeaning || settings.mix.meaning == 0 else { throw Refusal("the server does not search by meaning") }
        // In every name a reader writes, so that a run may be made again on one install.
        let stamp = Int(Date().timeIntervalSince1970)
        recorder.start(answerable: queries.map(\.id).filter { answers[$0]?.total != nil })
        let end = settings.warmUp + settings.duration
        // True from the readers, once the last of them has ended: what goes on beside them ends with them.
        await withTaskGroup(of: Bool.self) { group in
            let readers = browsers
            group.addTask {
                await withTaskGroup(of: Void.self) { group in
                    for (place, browser) in readers.enumerated() {
                        group.addTask {
                            var reader = LoadReader(place: place, settings: settings, browser: browser, recorder: recorder,
                                                    queries: queries, idle: answers, searchesByMeaning: searchesByMeaning, stamp: stamp)
                            await reader.run()
                        }
                    }
                }
                return true
            }
            // The app's shell, whatever screen it shows.
            for (place, browser) in readers.enumerated() {
                group.addTask {
                    var at = settings.warmUp / 2 * Double(place) / Double(settings.readers) + 30
                    while at < end, await recorder.sleep(until: at) {
                        _ = await browser.send(.readiness, "/readyz")
                        at += 30
                    }
                    return false
                }
            }
            if let counter {
                group.addTask {
                    await LoadCloudClient(browser: counter, recorder: recorder, end: end).run()
                    return false
                }
            }
            group.addTask {
                var minute = 60.0
                while minute < end, await recorder.sleep(until: minute) {
                    progress("\(Int(minute / 60)) of \(Int((end / 60).rounded(.up))) min: \(recorder.progress)")
                    minute += 60
                }
                return false
            }
            for await readersEnded in group where readersEnded { group.cancelAll() }
        }
        let record = recorder.taken
        return Outcome(report: report(record, settings: settings, server: server), record: record)
    }
}

// MARK: - The record

/// What the readers record, by the run's clock.
final class LoadRecorder: Sendable {
    private struct State {
        var record = LoadTest.Record()
        var started = ContinuousClock.now
    }

    private let state = Mutex(State())

    /// The run starts now: every time is from here, and what was asked before it, the sign-ins, is below 0.
    func start(answerable: [String]) {
        state.withLock { state in
            let before = SearchTiming.seconds(.now - state.started)
            state.started = .now
            state.record.began = Date().timeIntervalSince1970
            state.record.answerable = answerable
            for place in state.record.samples.indices { state.record.samples[place].at -= before }
        }
    }

    var taken: LoadTest.Record { state.withLock { $0.record } }

    var progress: String {
        state.withLock { "\(LoadTest.grouped($0.record.samples.count)) requests, \($0.record.samples.count { $0.failure != nil }) failed" }
    }

    /// Seconds since the run started, or, before it does, since the first account began to sign in.
    func seconds(at instant: ContinuousClock.Instant = .now) -> Double {
        SearchTiming.seconds(instant - state.withLock { $0.started })
    }

    func add(_ sample: LoadTest.Sample) { state.withLock { $0.record.samples.append(sample) } }

    /// An answer checked: `wrong` says what is wrong with it, or nil.
    func check(_ wrong: String?) {
        state.withLock {
            $0.record.checked += 1
            if let wrong { $0.record.wrong.append(wrong) }
        }
    }

    /// A write read back: `missing` names it where it was not there.
    func readBack(_ missing: String?) {
        state.withLock {
            $0.record.readBack += 1
            if let missing { $0.record.notReadBack.append(missing) }
        }
    }

    func add(_ pause: LoadTest.PauseTaken) { state.withLock { $0.record.pauses.append(pause) } }

    /// A reader has stopped, now.
    func stopped() {
        let at = seconds()
        state.withLock { $0.record.stopped.append(at) }
    }

    func add(cloud: String) { state.withLock { $0.record.clouds.append(cloud) } }

    /// Sleeps until `seconds` after the run's start; false where the run ended first.
    @discardableResult
    func sleep(until seconds: Double) async -> Bool {
        let started = state.withLock { $0.started }
        do {
            try await ContinuousClock().sleep(until: started + .seconds(seconds), tolerance: .zero)
            return true
        } catch {
            return false
        }
    }
}

// MARK: - The browser

/// An answer, or why there is none.
struct LoadAnswer: Sendable {
    let status: Int
    let body: Data
    /// `X-FRUS-Rendering-Version`, a page's, which a highlight on it names.
    let renderingVersion: String?
    let volumeHeld: Bool?
    let seconds: Double
    let failure: String?

    func decoded<T: Decodable>(_ type: T.Type) -> T? { try? JSONDecoder().decode(type, from: body) }
}

/// One reader's browser: its connections to the server, and the session and the token its sign-in gave it.
final class LoadBrowser: Sendable {
    private struct Signed {
        var cookie: String?
        var token: String?
    }

    private struct Me: Decodable { let csrfToken: String }
    private struct Problem: Decodable { let code: String? }

    let reader: Int
    private let api: String
    /// The address people open, `FRUS_PUBLIC_URL`, which the server holds every request under /me to.
    private let address: PublicAddress
    /// The `Host` to send, where the address the server is reached at is not that one.
    private let host: String?
    private let session: URLSession
    private let timeout: Double
    private let recorder: LoadRecorder?
    private let signed = Mutex(Signed())

    init(reader: Int, api: URL, publicURL: String?, timeout: Double, recorder: LoadRecorder?) throws {
        guard let reached = PublicAddress(api.absoluteString), let address = PublicAddress(publicURL ?? api.absoluteString) else {
            throw LoadTest.Refusal("\(publicURL ?? api.absoluteString) is not an http or https address")
        }
        self.reader = reader
        self.api = api.absoluteString.hasSuffix("/") ? String(api.absoluteString.dropLast()) : api.absoluteString
        self.address = address
        func authority(_ address: PublicAddress) -> String { String(address.description.drop { $0 != "/" }.dropFirst(2)) }
        host = address.allows(host: authority(reached)) ? nil : authority(address)
        self.timeout = timeout
        self.recorder = recorder
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.httpMaximumConnectionsPerHost = 16
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        // The session's cookie is sent by hand: it is `Secure`, which a client may keep to https alone.
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        session = URLSession(configuration: configuration)
    }

    func close() { session.finishTasksAndInvalidate() }

    /// Signs in as `account`, and keeps the session and its token.
    func signIn(_ account: LoadTest.Account) async throws {
        let answer = await send(.signIn, "/api/v1/auth/sign-in", method: "POST", json: ["name": account.name, "password": account.password])
        guard answer.failure == nil, let me = answer.decoded(Me.self) else {
            throw LoadTest.Refusal("\(account.name) could not sign in: \(answer.failure ?? "the answer names no user")")
        }
        guard signed.withLock({ signed in
            signed.token = me.csrfToken
            return signed.cookie != nil
        }) else { throw LoadTest.Refusal("\(account.name) signed in and was given no session") }
    }

    /// Asks for `path`, and records how it went. `json` makes it a change, with the headers the browser sends one with.
    /// A status outside `expected` is a failure, after which the reader waits a second, as a person whom the screen tells of
    /// it does: a run with no pauses would ask a server that has stopped thousands of times a second.
    func send(_ operation: LoadTest.Operation, _ path: String, method: String = "GET", json: [String: Any]? = nil,
              detail: String? = nil, query: String? = nil, expecting expected: Set<Int> = [200]) async -> LoadAnswer {
        guard let url = URL(string: api + path) else { preconditionFailure("\(path) is not a path") }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let host { request.setValue(host, forHTTPHeaderField: "Host") }
        let held = signed.withLock { $0 }
        if let cookie = held.cookie { request.setValue(cookie, forHTTPHeaderField: "Cookie") }
        if let json {
            request.setValue(address.description, forHTTPHeaderField: "Origin")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let token = held.token { request.setValue(token, forHTTPHeaderField: "X-CSRF-Token") }
            request.httpBody = try? JSONSerialization.data(withJSONObject: json)
        }
        let sent = ContinuousClock.now
        let answer: LoadAnswer
        do {
            let (body, response) = try await session.data(for: request)
            let seconds = SearchTiming.seconds(.now - sent)
            guard let http = response as? HTTPURLResponse else { throw LoadTest.Refusal("no HTTP answer") }
            let status = http.statusCode
            if operation == .signIn, let cookie = http.value(forHTTPHeaderField: "Set-Cookie") {
                signed.withLock { $0.cookie = String(cookie.prefix { $0 != ";" }) }
            }
            var failure: String?
            if !expected.contains(status) {
                let code = (try? JSONDecoder().decode(Problem.self, from: body))?.code
                failure = "\(method) \(path): \(status)\(code.map { " \($0)" } ?? "")"
            }
            answer = LoadAnswer(status: status, body: body, renderingVersion: http.value(forHTTPHeaderField: "X-FRUS-Rendering-Version"),
                                volumeHeld: Self.volumeHeld(http.value(forHTTPHeaderField: "Server-Timing")), seconds: seconds,
                                failure: failure)
        } catch {
            let reason = (error as? URLError).map { $0.code == .timedOut ? "no answer in \(LoadTest.number(timeout)) s" : $0.localizedDescription }
            answer = LoadAnswer(status: 0, body: Data(), renderingVersion: nil, volumeHeld: nil, seconds: SearchTiming.seconds(.now - sent),
                                failure: "\(method) \(path): \(reason ?? String(describing: error))")
        }
        // What was asked beside the readers as the last of them ended is stopped with them, and is no answer of the server's.
        if let recorder, !Task.isCancelled {
            let at = recorder.seconds(at: sent)
            recorder.add(LoadTest.Sample(
                at: at, reader: reader, operation: operation, detail: detail, query: query, seconds: answer.seconds,
                status: answer.status, volumeHeld: answer.volumeHeld, bytes: answer.body.count,
                failure: answer.failure.map { "\($0), after \(String(format: "%.2f", answer.seconds)) s, \(String(format: "%.1f", at)) s into the run" }))
        }
        if answer.failure != nil { try? await Task.sleep(for: .seconds(1)) }
        return answer
    }

    /// What a page's `Server-Timing` says of its volume: `volume;desc="held"` or `volume;desc="parsed"` with how long it
    /// was waited for; nil where it says neither.
    static func volumeHeld(_ timing: String?) -> Bool? {
        guard let timing else { return nil }
        for metric in timing.split(separator: ",") {
            let parts = metric.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.first == "volume" else { continue }
            if parts.contains("desc=\"held\"") { return true }
            if parts.contains("desc=\"parsed\"") { return false }
        }
        return nil
    }
}

// MARK: - The reader

/// One reader: their place among the readers, their browser, and what their order and pauses are drawn from.
struct LoadReader {
    /// A section of the facet panel, as the API names it.
    static let facetSections = ["years", "volumes", "people", "documentType", "provenance", "subjects"]
    static let pageLimit = SearchTiming.pageLimit

    private struct Anchor: Decodable {
        let entryId: String
        let queryText: String
    }

    private struct Recorded: Decodable {
        let outcome: String
        let anchor: Anchor?
    }

    private struct FacetSection: Decodable { let matchCount: Int }
    private struct Made: Decodable { let id: String }
    private struct Listed: Decodable { let items: [Made] }
    private struct Details: Decodable {
        struct Document: Decodable {
            let volumeId: String
            let documentId: String
        }
        struct Neighbour: Decodable {
            let documentId: String
            let readable: Bool?
        }
        let document: Document
        let next: Neighbour?
    }

    /// A document as the reader has it open.
    private struct Opened {
        let volumeId: String
        let documentId: String
        /// The version of the text a highlight names, or nil where the page did not come, or named none.
        let renderingVersion: String?
        /// The document after it, where the reader can open one.
        let next: String?
        let tagIds: [String]

        var path: String { "/api/v1/me/volumes/\(volumeId)/documents/\(documentId)" }
    }

    /// What a reader does and in what order, drawn from the seed: once for the warm-up and afresh for the time measured.
    private struct Draws {
        var deal: LoadTest.Deal
        var choices: LoadTest.SeededGenerator
        var pauses: LoadTest.SeededGenerator
        var words: LoadTest.SeededGenerator
        let sections: [String]
        /// How many sections were opened, and how many times the reader wrote: each kind in turn, and each kind of writing
        /// begun by a quarter of the readers.
        var opened = 0
        var written: Int

        init(settings: LoadTest.Settings, queries: Int, reader: Int, measured: Bool) {
            func generator(_ purpose: UInt64) -> LoadTest.SeededGenerator {
                LoadTest.SeededGenerator(seed: settings.seed, reader: reader, purpose: measured ? purpose : purpose + 10)
            }
            deal = LoadTest.Deal(seed: settings.seed, queries: queries, readers: settings.readers, reader: reader, purpose: measured ? 7 : 17)
            choices = generator(1)
            pauses = generator(2)
            words = generator(3)
            var order = generator(4)
            sections = order.shuffled(LoadReader.facetSections)
            written = reader
        }
    }

    let place: Int
    let settings: LoadTest.Settings
    let browser: LoadBrowser
    let recorder: LoadRecorder
    let queries: [ParityQuery]
    let idle: [String: LoadTest.IdleAnswer]
    let searchesByMeaning: Bool
    let stamp: Int
    private var draws: Draws
    /// Whether the reader's turns are the time measured's, and no longer the warm-up's.
    private var isMeasured = false
    private var anchor: Anchor?
    private var collectionId: String?
    /// When the lists the search screen offers, and the preferences, were last asked for, by the run's clock.
    private var listsAsked = -Double.infinity
    private var preferencesAsked = -Double.infinity

    init(place: Int, settings: LoadTest.Settings, browser: LoadBrowser, recorder: LoadRecorder, queries: [ParityQuery],
         idle: [String: LoadTest.IdleAnswer], searchesByMeaning: Bool, stamp: Int) {
        self.place = place
        self.settings = settings
        self.browser = browser
        self.recorder = recorder
        self.queries = queries
        self.idle = idle
        self.searchesByMeaning = searchesByMeaning
        self.stamp = stamp
        draws = Draws(settings: settings, queries: queries.count, reader: place, measured: false)
    }

    static func searchPath(_ query: ParityQuery, offset: Int) -> String {
        "/api/v1/search?" + APIParity.formEncode(query, limit: pageLimit, offset: offset, encoding: .urlSearchParams)
    }

    /// What the Query Inspector asks with `text` in the box and `query`'s filters, or nil where there is nothing to inspect.
    static func inspectPath(_ query: ParityQuery, text: String) -> String? {
        var asked = query
        asked.query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // The text is always the first of its fields, so a second is a filter.
        guard !asked.query.isEmpty || APIParity.items(asked).count > 1 else { return nil }
        return "/api/v1/search/inspect?" + APIParity.formEncode(asked, encoding: .urlSearchParams)
    }

    /// What the box holds as each word of `text` but the last has been typed.
    static func typed(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).dropLast().map { String(text[..<$0.endIndex]) }
    }

    /// Arrives in the warm-up's first half, opens the app, and reads until the run ends.
    mutating func run() async {
        await recorder.sleep(until: settings.warmUp / 2 * Double(place) / Double(settings.readers))
        await openTheApp()
        var turns = 0
        while goesOn, turns < settings.turns ?? .max {
            if !isMeasured, recorder.seconds() >= settings.warmUp {
                isMeasured = true
                draws = Draws(settings: settings, queries: queries.count, reader: place, measured: true)
            }
            await turn()
            turns += 1
        }
        recorder.stopped()
    }

    private var goesOn: Bool { recorder.seconds() < settings.warmUp + settings.duration }

    /// Waits as long as the next pause drawn, and says whether the run goes on.
    private mutating func pause() async -> Bool {
        let seconds = settings.pause.draw(&draws.pauses)
        guard seconds > 0 else { return goesOn }
        let at = recorder.seconds()
        let until = min(at + seconds, settings.warmUp + settings.duration)
        await recorder.sleep(until: until)
        recorder.add(LoadTest.PauseTaken(at: at, seconds: seconds, late: max(0, recorder.seconds() - until)))
        return goesOn
    }

    private mutating func openTheApp() async {
        preferencesAsked = recorder.seconds()
        let browser = browser
        _ = await browser.send(.shell, "/api/v1/auth/session")
        _ = await browser.send(.readiness, "/readyz")
        async let me = browser.send(.shell, "/api/v1/me")
        async let projects = browser.send(.shell, "/api/v1/me/projects")
        async let preferences = browser.send(.shell, "/api/v1/me/preferences")
        async let volumes = browser.send(.shell, "/api/v1/volumes?limit=1000")
        async let status = browser.send(.shell, "/api/v1/status")
        _ = await (me, projects, preferences, volumes, status)
    }

    /// Whether a minute has passed since what `asked` tells of was asked for, which the browser keeps so long; if so it is
    /// asked for again, now.
    private mutating func isStale(_ asked: WritableKeyPath<LoadReader, Double>) -> Bool {
        let now = recorder.seconds()
        guard now - self[keyPath: asked] >= 60 else { return false }
        self[keyPath: asked] = now
        return true
    }

    /// One turn: a search, what the reader does with its results, and one of them opened. What they will do is drawn before
    /// anything is asked, so that no answer moves it.
    private mutating func turn() async {
        let query = queries[draws.deal.next()]
        let turnsPage = draws.choices.chance(settings.mix.nextPage)
        let opensFacet = draws.choices.chance(settings.mix.facet)
        let asksByMeaning = draws.choices.chance(settings.mix.meaning)
        let which = draws.choices.unit()
        let writes = draws.choices.chance(settings.mix.write)
        let turnsDocument = draws.choices.chance(settings.mix.nextDocument)

        let results = await ask(query, as: .search, lists: isStale(\.listsAsked))
        if let results {
            let reader = self
            async let explained: Void = results.total == 0 ? reader.explain(query) : ()
            await record(query)
            await explained
        }
        guard await pause(), let results else { return }
        if turnsPage, results.total > Self.pageLimit {
            _ = await search(query, as: .nextPage, offset: Self.pageLimit)
            guard await pause() else { return }
        }
        if opensFacet, results.total > 0 {
            await openFacet(of: query)
            guard await pause() else { return }
        }
        if asksByMeaning, !query.query.trimmingCharacters(in: .whitespaces).isEmpty {
            _ = await browser.send(.meaning, "/api/v1/search/meaning?" + APIParity.formEncode(
                query, limit: Self.pageLimit, offset: 0, encoding: .urlSearchParams), query: query.id)
            guard await pause() else { return }
        }
        guard !results.items.isEmpty else { return }
        let item = results.items[min(results.items.count - 1, Int(which * Double(results.items.count)))]
        let document = await open(volume: item.volumeId, document: item.documentId, preferences: isStale(\.preferencesAsked))
        guard await pause() else { return }
        var searchesAgain = false
        if writes, document.renderingVersion != nil {
            searchesAgain = await write(on: document)
            guard await pause() else { return }
        }
        if turnsDocument, let next = document.next {
            _ = await open(volume: document.volumeId, document: next, preferences: isStale(\.preferencesAsked))
            guard await pause() else { return }
        }
        if searchesAgain {
            _ = await ask(query, as: .searchAgain, lists: isStale(\.listsAsked))
            _ = await pause()
        }
    }

    // MARK: Searching

    /// Searches for `query` on the search screen, which asks for the reader's `lists` as it opens. A new search is typed
    /// first: the Query Inspector asks of the box's text after each word, whatever the reader does meanwhile, and of the
    /// whole beside the search, whichever the server takes first. One asked again has its words in the box.
    private func ask(_ query: ParityQuery, as operation: LoadTest.Operation, lists: Bool) async -> LiveAPI.SearchPage? {
        await withTaskGroup(of: Void.self) { beside in
            if lists {
                for list in ["tags", "working-corpora", "volume-scopes"] {
                    beside.addTask { _ = await browser.send(.lists, "/api/v1/me/\(list)") }
                }
            }
            func inspect(_ text: String) {
                guard let path = Self.inspectPath(query, text: text) else { return }
                beside.addTask { _ = await browser.send(.inspect, path, query: query.id) }
            }
            if operation == .search, settings.pause.word > 0 {
                for text in Self.typed(query.query) {
                    inspect(text)
                    await recorder.sleep(until: recorder.seconds() + settings.pause.word)
                }
            }
            inspect(query.query)
            return await search(query, as: operation)
        }
    }

    /// A page of `query`'s results, checked against the idle server's answer; nil where it was refused, as the idle server
    /// refused it, or failed.
    private func search(_ query: ParityQuery, as operation: LoadTest.Operation, offset: Int = 0) async -> LiveAPI.SearchPage? {
        guard let idle = idle[query.id] else { preconditionFailure("\(query.id) has no idle answer") }
        let answer = await browser.send(operation, Self.searchPath(query, offset: offset), detail: idle.exact ? LoadTest.exactDetail : nil,
                                        query: query.id, expecting: idle.total == nil ? [400] : [200])
        guard answer.failure == nil else { return nil }
        guard let total = idle.total else {
            recorder.check(nil)
            return nil
        }
        guard let page = answer.decoded(LiveAPI.SearchPage.self) else {
            recorder.check("\(query.id): the answer is no page of results")
            return nil
        }
        if page.total != total {
            recorder.check("\(query.id), \(query.query.debugDescription), reader \(place + 1): \(page.total) results, \(total) from the idle server")
        } else if offset == 0, page.items.map({ "\($0.volumeId)/\($0.documentId)" }) != idle.first {
            recorder.check("\(query.id), \(query.query.debugDescription), reader \(place + 1): another first page than the idle server's")
        } else {
            recorder.check(nil)
        }
        return page
    }

    /// What the screen asks where a search found nothing: which of its terms found nothing, and the nearest by meaning.
    private func explain(_ query: ParityQuery) async {
        guard let path = Self.inspectPath(query, text: query.query) else { return }
        async let explained = browser.send(.explain, path + "&emptyConjuncts=true", query: query.id)
        if searchesByMeaning, !query.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            _ = await browser.send(.fallback, "/api/v1/search/fallback?" + APIParity.formEncode(query, encoding: .urlSearchParams), query: query.id)
        }
        _ = await explained
    }

    /// Records the run in the reader's history, under the row the last one wrote, as the search screen does. The server
    /// leaves out a run it could not count, and one of no words, which has no place in a history of searches.
    private mutating func record(_ query: ParityQuery) async {
        var body: [String: Any] = ["search": APIParity.formEncode(query, encoding: .urlSearchParams)]
        if let anchor { body["anchor"] = ["entryId": anchor.entryId, "queryText": anchor.queryText] }
        let answer = await browser.send(.recordSearch, "/api/v1/me/history/searches", method: "POST", json: body, query: query.id)
        guard answer.failure == nil else { return }
        let recorded = answer.decoded(Recorded.self)
        let outcome = recorded?.outcome ?? "no outcome"
        let meant: Set<String> = query.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? ["skipped"] : ["inserted", "refreshed"]
        recorder.check(meant.contains(outcome) ? nil : "\(query.id), reader \(place + 1): the run was not recorded, \(outcome)")
        anchor = recorded?.anchor
    }

    private mutating func openFacet(of query: ParityQuery) async {
        let section = draws.sections[draws.opened % draws.sections.count]
        draws.opened += 1
        let answer = await browser.send(.facet, "/api/v1/search/facets?" + APIParity.formEncode(query, encoding: .urlSearchParams)
            + "&section=\(section)", detail: section, query: query.id)
        guard answer.failure == nil, let total = idle[query.id]?.total else { return }
        let counted = answer.decoded(FacetSection.self)?.matchCount
        recorder.check(counted == total ? nil
            : "\(query.id)'s \(section), \(query.query.debugDescription), reader \(place + 1): over \(counted.map(String.init) ?? "no") results, \(total) from the idle server")
    }

    // MARK: Reading

    private func open(volume volumeId: String, document documentId: String, preferences asksPreferences: Bool) async -> Opened {
        let name = "\(volumeId)/\(documentId)"
        let document = "/api/v1/volumes/\(volumeId)/documents/\(documentId)"
        let mine = "/api/v1/me/volumes/\(volumeId)/documents/\(documentId)"
        let pagePath = document + "/html?colorScheme=light&textSize=medium&readingWidth=standard"
        async let details = browser.send(.details, document)
        async let checked = browser.send(.page, pagePath, detail: name)
        async let change = browser.send(.change, mine + "/change")
        async let highlights = browser.send(.highlights, mine + "/highlights")
        async let summaries = browser.send(.summaries, mine + "/summaries")
        async let notes = browser.send(.notes, mine + "/notes")
        async let tags = browser.send(.tags, mine + "/tags")
        async let collections = browser.send(.collections, mine + "/collections")
        async let preferences = asksPreferences ? browser.send(.lists, "/api/v1/me/preferences") : nil
        let page = await checked
        if page.failure == nil {
            recorder.check(page.renderingVersion == nil ? "\(name), reader \(place + 1): its page names no version of its text" : nil)
            let framed = await browser.send(.frame, pagePath, detail: name)
            if framed.failure == nil {
                recorder.check(framed.body == page.body ? nil : "\(name), reader \(place + 1): another page in its frame than was read first")
            }
            async let engine = browser.send(.script, "/reader/frus-offset-engine.js")
            async let drawing = browser.send(.script, "/reader/frus-highlights.js")
            async let selection = browser.send(.script, "/reader/frus-selection.js")
            async let hosting = browser.send(.script, "/reader/host.js")
            _ = await (engine, drawing, selection, hosting)
        }
        let answered = await details
        let said = answered.decoded(Details.self)
        if answered.failure == nil {
            let named = said.map { "\($0.document.volumeId)/\($0.document.documentId)" } ?? "no document"
            recorder.check(named == name ? nil : "\(name), reader \(place + 1): its details are of \(named)")
        }
        _ = await browser.send(.recordVisit, "/api/v1/me/history/documents", method: "POST",
                               json: ["volumeId": volumeId, "documentId": documentId])
        let tagged = await tags.decoded(Listed.self)?.items.map(\.id) ?? []
        _ = await (change, highlights, summaries, notes, collections, preferences)
        let next = said?.next
        return Opened(volumeId: volumeId, documentId: documentId, renderingVersion: page.failure == nil ? page.renderingVersion : nil,
                      next: next?.readable == false ? nil : next?.documentId, tagIds: tagged)
    }

    // MARK: Writing

    /// Writes on `document`, the next kind in turn, and reads it back; true where a search may read what was written, so
    /// that the browser asks for its results again.
    private mutating func write(on document: Opened) async -> Bool {
        defer { draws.written += 1 }
        let name = "q\(stamp) \(invented(1))"
        switch draws.written % 4 {
        case 0:
            let colour = HighlightColor.allCases[draws.written / 4 % HighlightColor.allCases.count].rawValue
            let made = await browser.send(.makeHighlight, document.path + "/highlights", method: "POST", json: [
                "startOffset": 0, "endOffset": 10, "colorTag": colour, "renderingVersion": document.renderingVersion ?? "",
            ], expecting: [201])
            await readBack(made, holding: ["startOffset": "0", "endOffset": "10", "colorTag": colour], in: document.path + "/highlights",
                           "a highlight on \(document.volumeId)/\(document.documentId)")
            return false
        case 1:
            let words = invented(40)
            let made = await browser.send(.makeNote, document.path + "/notes", method: "POST", json: [
                "bodyText": words, "runs": NSNull(), "userTagIds": [String](), "projectIds": [String](),
                "selectedSummaryIds": [String](),
            ], expecting: [201])
            await readBack(made, holding: ["bodyText": words], in: document.path + "/notes",
                           "a note on \(document.volumeId)/\(document.documentId)")
            return true
        case 2:
            let made = await browser.send(.makeTag, "/api/v1/me/tags", method: "POST", json: ["name": name], expecting: [201])
            guard made.failure == nil else { return false }
            if let tag = made.decoded(Made.self) {
                _ = await browser.send(.setTags, document.path + "/tags", method: "PUT", json: ["tagIds": document.tagIds + [tag.id]])
            }
            await readBack(made, holding: ["name": name], in: document.path + "/tags",
                           "a tag on \(document.volumeId)/\(document.documentId)")
            _ = await browser.send(.tagList, "/api/v1/me/tags")
            return true
        default:
            if collectionId == nil {
                let made = await browser.send(.makeCollection, "/api/v1/me/collections", method: "POST", json: ["name": name], expecting: [201])
                await readBack(made, holding: ["name": name], in: "/api/v1/me/collections", "a collection")
                collectionId = made.failure == nil ? made.decoded(Made.self)?.id : nil
            }
            guard let collectionId else { return false }
            let added = await browser.send(.addToCollection, "/api/v1/me/collections/\(collectionId)/document", method: "POST",
                                           json: ["volumeId": document.volumeId, "documentId": document.documentId])
            guard added.failure == nil else { return false }
            await readBack(collectionId, holding: [:], in: document.path + "/collections",
                           "\(document.volumeId)/\(document.documentId) in a collection")
            return false
        }
    }

    private func readBack(_ made: LoadAnswer, holding written: [String: String], in path: String, _ what: String) async {
        guard made.failure == nil else { return }
        guard let id = made.decoded(Made.self)?.id else {
            return recorder.readBack("\(what), reader \(place + 1): the answer that made it gives no id")
        }
        await readBack(id, holding: written, in: path, what)
    }

    /// Reads the list at `path` again, as the browser does after a change, and looks in it for `id`, with each field as it
    /// was `written`.
    private func readBack(_ id: String, holding written: [String: String], in path: String, _ what: String) async {
        let list = await browser.send(.readBack, path)
        guard list.failure == nil else { return }
        let items = ((try? JSONSerialization.jsonObject(with: list.body)) as? [String: Any])?["items"] as? [[String: Any]] ?? []
        guard let row = items.first(where: { $0["id"] as? String == id }) else {
            return recorder.readBack("\(what), reader \(place + 1): \(id) is not in \(path)")
        }
        let changed = written.filter { field, value in row[field].map { "\($0)" } != value }.keys.sorted()
        recorder.readBack(changed.isEmpty ? nil : "\(what), reader \(place + 1): its \(changed.joined(separator: " and ")) is not as it was written")
    }

    /// `count` words of consonants, each beginning with a q, which no query of check 3's matches.
    private mutating func invented(_ count: Int) -> String {
        let letters = Array("bcdfghjklmpqrstvwxz")
        return (0..<count).map { _ in
            "q" + String((0..<7).map { _ in letters[draws.words.index(letters.count)] })
        }.joined(separator: " ")
    }
}

// MARK: - Live word clouds beside the readers

/// One more client, signed in as no one, which has the server count word clouds of the whole corpus while the readers read.
/// The three names lenses are counted live whatever the reader's settings, since no cloud file carries names (PLAN's S34f).
struct LoadCloudClient {
    private struct Cloud: Decodable {
        struct Job: Decodable {
            let id: String
            let state: String
        }
        let state: String
        let job: Job?
    }

    private struct Job: Decodable {
        let state: String
    }

    let browser: LoadBrowser
    let recorder: LoadRecorder
    let end: Double

    private var goesOn: Bool { recorder.seconds() < end && !Task.isCancelled }

    func run() async {
        for lens in ["people", "places", "organizations"] where goesOn {
            let began = recorder.seconds()
            let answer = await browser.send(.cloud, "/api/v1/cloud?scope=corpus&lens=\(lens)", detail: lens, expecting: [200, 202])
            guard answer.failure == nil, let cloud = answer.decoded(Cloud.self) else { return }
            var state = cloud.job?.state ?? cloud.state
            if let job = cloud.job {
                while ["queued", "running"].contains(state), goesOn, await recorder.sleep(until: recorder.seconds() + 1) {
                    let asked = await browser.send(.cloud, "/api/v1/cloud/jobs/\(job.id)", detail: lens)
                    guard asked.failure == nil, let now = asked.decoded(Job.self) else { break }
                    state = now.state
                }
            }
            let seconds = Int((recorder.seconds() - began).rounded())
            recorder.add(cloud: "a live word cloud of the corpus, \(lens): " + (["queued", "running"].contains(state)
                ? "still being counted when the run ended, \(seconds) s after it was asked for" : "\(state) in \(seconds) s"))
        }
    }
}
