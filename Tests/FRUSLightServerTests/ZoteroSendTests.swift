// Send to Zotero Library as a job, and a send that stops finished (PLAN's S35b), through the router on every store
// `UserStoreKind.available` names, over a Zotero stand-in that keeps what each write made. The done-when: a collection's
// send that Zotero refuses at a later batch, finished, and the finish's own batch whose answer is lost, finished again,
// leaves one Zotero collection with each document once, the finish having sent only the rest; a send's wait on Zotero is
// its job's line in the kit's words, and its progress outlives the job until its time runs out. Beside them: a document's
// send that stopped at its notes, finished with its notes alone; a send asked for again while it runs; a cancel in Jobs,
// and one before the first write; a `Backoff` that holds the user's next send, which says so; a send under way, which
// holds an erasure and stops with its key; a replaced key and a removed one; and nothing of the key or the research in a
// job's lines.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Hummingbird
import HummingbirdTesting
import Synchronization
import Testing

@testable import FRUSLightAPI

// MARK: - Zotero's stand-in

/// What Zotero holds for one test's account, and how the test wants its writes answered: the kit's stand-in
/// (`ZoteroSendResumeTests.Library`), which answers as Zotero's Web API v3 documents (*Write Requests*): a write token of a
/// request that succeeded is remembered, and a second request under it is refused with a 412; one of a request that
/// failed is not. Its reads list a collection's items or the library's, newest first, and the account's collections, as
/// `format=json` does. Each library has a Zotero user id and keys of its own, so tests running beside each other, and the
/// `Backoff` deadlines the kit's clients share by account, never meet.
final class ZoteroLibrary: @unchecked Sendable {
    struct Collection: Equatable {
        let key: String
        let name: String
    }

    struct Item: Equatable {
        let key: String
        let url: String
        let title: String
        let collections: [String]
    }

    struct Note: Equatable {
        let key: String
        let parent: String
        let html: String
    }

    /// How one write is answered, where the test wants something other than Zotero's 200.
    enum Fault {
        /// Zotero refuses the write with this status and these headers, and writes nothing.
        case refuse(Int, headers: [String: String] = [:])
        /// Zotero writes it, and its answer never arrives: the client sees the connection lost.
        case loseAnswer
        /// Zotero writes it, and its answer asks for a pause of these seconds before the account's next request
        /// (`Backoff`).
        case pause(String)
    }

    let userID: Int
    private let lock = NSLock()
    private var storedKeys: [String] = []
    private var storedCollections: [Collection] = []
    private var storedItems: [Item] = []
    private var storedNotes: [Note] = []
    private var tokens: Set<String> = []
    private var keyCount = 0
    private var writes = 0
    private var faults: [Int: Fault] = [:]
    private var requestLog: [String] = []
    private var keyGate: DispatchSemaphore?
    private var heldLookups = 0

    private init(userID: Int) { self.userID = userID }

    /// The collections, oldest first.
    var collections: [Collection] { lock.withLock { storedCollections } }
    /// The top-level items, oldest first.
    var items: [Item] { lock.withLock { storedItems } }
    /// The child notes, oldest first.
    var notes: [Note] { lock.withLock { storedNotes } }
    /// Each request the stand-in was asked, in order: its method and path, and for a write its token.
    var log: [String] { lock.withLock { requestLog } }
    /// The first key the account was given.
    var key: String { lock.withLock { storedKeys[0] } }

    /// The URLs held by more than one item, each once, sorted.
    var duplicatedURLs: [String] {
        Dictionary(grouping: items, by: \.url).filter { $0.value.count > 1 }.keys.sorted()
    }

    /// The tokens of the writes, in order.
    var writeTokens: [String] {
        log.filter { $0.hasPrefix("POST") }.compactMap { $0.split(separator: " ").last.map(String.init) }
    }

    /// The notes under the item whose URL is `url`, each note's HTML, oldest first.
    func notes(under url: String) -> [String] {
        let keys = Set(items.filter { $0.url == url }.map(\.key))
        return notes.filter { keys.contains($0.parent) }.map(\.html)
    }

    /// Answers the `number`th write (counted from 1 over every POST, a retry included) as `fault` says.
    func answer(write number: Int, with fault: Fault) {
        lock.withLock { faults[number] = fault }
    }

    /// Holds each lookup of the account's key, `GET /keys/<key>`, until the function this gives lets one go: a test's way
    /// to act while a send reads its key's account.
    func holdKeyLookups() -> @Sendable () -> Void {
        let gate = DispatchSemaphore(value: 0)
        lock.withLock { keyGate = gate }
        return { gate.signal() }
    }

    /// How many lookups of the account's key wait to be let go.
    var lookupsHeld: Int { lock.withLock { heldLookups } }

    // MARK: The registry

    private static let libraries = Mutex<(byKey: [String: ZoteroLibrary], byUser: [String: ZoteroLibrary], lastID: Int)>(([:], [:], 7_400_000))

    /// A library of a test's own, under a user id no other test uses, with a key of its own.
    static func register() -> ZoteroLibrary {
        let library = libraries.withLock { registry in
            registry.lastID += 1
            let library = ZoteroLibrary(userID: registry.lastID)
            registry.byUser[String(registry.lastID)] = library
            return library
        }
        _ = library.addKey()
        return library
    }

    /// Another key to the account, as a reader makes on zotero.org to replace one.
    func addKey() -> String {
        let key = lock.withLock {
            let key = "stub-library-\(userID)-\(storedKeys.count + 1)"
            storedKeys.append(key)
            return key
        }
        Self.libraries.withLock { $0.byKey[key] = self }
        return key
    }

    static func library(key: String) -> ZoteroLibrary? { libraries.withLock { $0.byKey[key] } }
    static func library(user: String) -> ZoteroLibrary? { libraries.withLock { $0.byUser[user] } }

    /// A session whose requests the stand-in answers.
    static var session: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ZoteroStandIn.self]
        return URLSession(configuration: configuration)
    }

    // MARK: Answers

    /// What the stand-in answers one request with.
    struct Answer {
        /// The status, or nil for a connection that fails.
        let status: Int?
        var headers: [String: String] = [:]
        var body = Data()
    }

    /// The key's account, as `GET /keys/<key>` gives it: one that writes items and notes.
    func keyInfo() -> Answer {
        if let gate = lock.withLock({ keyGate }) {
            lock.withLock { heldLookups += 1 }
            gate.wait()
            lock.withLock { heldLookups -= 1 }
        }
        let body = #"{"userID": \#(userID), "username": "frus-library", "access": {"user": {"library": true, "write": true, "notes": true}}}"#
        return Answer(status: 200, body: Data(body.utf8))
    }

    /// Answers a request as Zotero would, the test's faults applied.
    func answer(_ request: URLRequest, body: Data) -> Answer {
        lock.withLock {
            let method = request.httpMethod ?? "GET"
            let parts = Array(request.url!.pathComponents.drop { $0 != "users" }.dropFirst(2))
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let token = request.value(forHTTPHeaderField: "Zotero-Write-Token") ?? ""
            requestLog.append(method == "POST" ? "POST /\(parts.joined(separator: "/")) \(token)" : "GET /\(parts.joined(separator: "/"))")
            return method == "POST" ? write(parts, body: body, token: token) : read(parts, query: query)
        }
    }

    // Each of the four functions below runs under the lock.

    private func nextKey(_ prefix: String) -> String {
        keyCount += 1
        return prefix + String(format: "%07d", keyCount)
    }

    private func write(_ parts: [String], body: Data, token: String) -> Answer {
        writes += 1
        if tokens.contains(token) { return Answer(status: 412) }
        let fault = faults[writes]
        if case .refuse(let status, let headers) = fault {
            return Answer(status: status, headers: headers, body: Data("{}".utf8))
        }
        let objects = (try? JSONSerialization.jsonObject(with: body)) as? [[String: Any]] ?? []
        var successful: [String: Any] = [:]
        var failed: [String: Any] = [:]
        for (index, object) in objects.enumerated() {
            let slot = String(index)
            if parts.first == "collections" {
                let key = nextKey("C")
                storedCollections.append(Collection(key: key, name: object["name"] as? String ?? ""))
                successful[slot] = ["key": key, "version": writes]
            } else if object["itemType"] as? String == "note" {
                let parent = object["parentItem"] as? String ?? ""
                guard storedItems.contains(where: { $0.key == parent }) else {
                    failed[slot] = ["code": 400, "message": "Parent item \(parent) doesn't exist"]
                    continue
                }
                let key = nextKey("N")
                storedNotes.append(Note(key: key, parent: parent, html: object["note"] as? String ?? ""))
                successful[slot] = ["key": key, "version": writes]
            } else {
                let named = object["collections"] as? [String] ?? []
                if let missing = named.first(where: { key in !storedCollections.contains { $0.key == key } }) {
                    failed[slot] = ["code": 409, "message": "Collection \(missing) doesn't exist"]
                    continue
                }
                let key = nextKey("I")
                storedItems.append(Item(key: key, url: object["url"] as? String ?? "", title: object["title"] as? String ?? "",
                                        collections: named))
                successful[slot] = ["key": key, "version": writes]
            }
        }
        tokens.insert(token)
        if case .loseAnswer = fault { return Answer(status: nil) }
        let answer: [String: Any] = ["successful": successful, "success": [:] as [String: Any],
                                     "unchanged": [:] as [String: Any], "failed": failed]
        var headers: [String: String] = [:]
        if case .pause(let seconds) = fault { headers["Backoff"] = seconds }
        return Answer(status: 200, headers: headers, body: (try? JSONSerialization.data(withJSONObject: answer)) ?? Data())
    }

    private func read(_ parts: [String], query: [URLQueryItem]) -> Answer {
        let limit = query.first { $0.name == "limit" }?.value.flatMap(Int.init) ?? 25
        let start = query.first { $0.name == "start" }?.value.flatMap(Int.init) ?? 0
        let all: [[String: Any]]
        switch parts.count {
        case 1 where parts[0] == "collections":
            all = storedCollections.map { collection in
                let count = storedItems.filter { $0.collections.contains(collection.key) }.count
                return ["key": collection.key, "version": 1,
                        "data": ["key": collection.key, "name": collection.name, "parentCollection": false],
                        "meta": ["numCollections": 0, "numItems": count]]
            }
        case 2 where parts == ["items", "top"]:
            all = storedItems.reversed().map(Self.json)
        case 4 where parts[0] == "collections" && parts[2...] == ["items", "top"]:
            all = storedItems.reversed().filter { $0.collections.contains(parts[1]) }.map(Self.json)
        default:
            return Answer(status: 404)
        }
        let page = Array(all.dropFirst(start).prefix(limit))
        return Answer(status: 200, headers: ["Total-Results": String(all.count)],
                      body: (try? JSONSerialization.data(withJSONObject: page)) ?? Data())
    }

    private static func json(_ item: Item) -> [String: Any] {
        ["key": item.key, "version": 1,
         "data": ["key": item.key, "itemType": "bookSection", "title": item.title, "url": item.url, "collections": item.collections],
         "meta": ["numChildren": 0]]
    }
}

/// Answers every request from the library its key or its user id names.
final class ZoteroStandIn: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let parts = request.url!.pathComponents
        let answer: ZoteroLibrary.Answer
        if parts.count == 3, parts[1] == "keys" {
            answer = ZoteroLibrary.library(key: parts[2])?.keyInfo() ?? .init(status: 403, body: Data("{}".utf8))
        } else if let index = parts.firstIndex(of: "users"), parts.indices.contains(index + 1),
                  let library = ZoteroLibrary.library(user: parts[index + 1]) {
            answer = library.answer(request, body: Self.body(of: request))
        } else {
            answer = .init(status: 404, body: Data("{}".utf8))
        }
        guard let status = answer.status else {
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
            return
        }
        var headers = answer.headers
        headers["Content-Type"] = "application/json"
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: answer.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    /// A request's body: `URLSession` hands a protocol the body as a stream.
    private static func body(of request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        return ServiceStub.drain(stream)
    }
}

// MARK: - The fixture

/// A clock a test moves on: the time now, and as far after it as the test has moved it.
final class MovableClock: Sendable {
    private let offset = Mutex<TimeInterval>(0)
    func now() -> Date { Date().addingTimeInterval(offset.withLock { $0 }) }
    func move(by seconds: TimeInterval) { offset.withLock { $0 += seconds } }
}

/// A server with user data on a store of either kind, the fixture volume frus1961-63v06 in its TEI folder, its jobs on
/// a queue over the store as a server's start makes it, its clock one a test moves, and its Zotero the stand-in, with a
/// library of the test's own whose key the owner keeps.
struct ZoteroSendFixture {
    let server: ServerFixture
    let test: TestUserStore
    let configuration: ServerConfiguration
    let jobs: InProcessJobQueue
    let services: UserDataServices
    let clock = MovableClock()
    let library = ZoteroLibrary.register()

    init(kind: UserStoreKind) async throws {
        server = try await ServerFixture(volumes: ["frus1961-63v06"])
        test = try await TestUserStore.open(kind)
        configuration = ServerConfiguration(dataDirectory: server.files.root, publicURL: "http://localhost:8080", userData: true)
        let clock = clock
        jobs = try await InProcessJobQueue.open(store: test.store, now: { clock.now() })
        let secrets = try SecretVault.open(store: test.store, keyFile: server.files.secretKey, named: false).vault
        var services = UserDataServices(store: test.store, configuration: configuration, secrets: secrets, jobs: jobs,
                                        passwords: PasswordHasher(.leastCost), now: { clock.now() })
        services.outside = OutsideServices(naraSession: ZoteroLibrary.session, zoteroSession: ZoteroLibrary.session)
        self.services = services
        _ = try secrets.set(library.key, named: .zotero, for: .user("owner"), at: clock.now())
    }

    var app: some ApplicationProtocol {
        let base = configuration.basePath
        return Application(router: ServedRouter(base: base, router: buildRouter(
            state: server.state, resources: server.resources, reader: server.reader, userData: services, base: base)))
    }

    /// How many stopped sends the store keeps, every user's.
    func keptSends() throws -> Int {
        Int(try test.rows.stored("SELECT count(*) FROM zotero_sends").first?.first?.integer ?? -1)
    }
}

// MARK: - The tests

@Suite struct ZoteroSendTests {
    static let finished: Set<String> = ["succeeded", "failed", "cancelled"]

    /// Follows a send's job by its route until `until` holds, by default until the job has ended, asking every 20 ms for
    /// 30 s at most.
    static func follow(_ browser: Browser, _ id: String,
                       until: (ZoteroSendState) -> Bool = { ZoteroSendTests.finished.contains($0.job?.state ?? "") })
        async throws -> ZoteroSendState {
        let deadline = ContinuousClock.now + .seconds(30)
        while true {
            let response = try await browser.get("/api/v1/me/zotero/sends/\(id)")
            #expect(response.status == .ok && response.headers[.cacheControl] == "no-store")
            let state = try decode(ZoteroSendState.self, response)
            if until(state) { return state }
            guard ContinuousClock.now < deadline else {
                Issue.record("the send's job \(id) did not reach the state the test waits for: \(state)")
                return state
            }
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    /// Sends what `path` names, 202 and the job, and follows the job to its end.
    static func send(_ browser: Browser, _ path: String) async throws -> ZoteroSendState {
        let response = try await browser.send(.post, path)
        #expect(response.status == .accepted && response.headers[.cacheControl] == "no-store")
        let job = try #require(try decode(ZoteroSendState.self, response).job)
        return try await follow(browser, job.id)
    }

    /// A collection of `name` holding the fixture volume's documents d1 to d`count`, in their order: its id.
    static func collection(_ browser: Browser, _ name: String, documents count: Int) async throws -> String {
        let made = try await browser.send(.post, "/api/v1/me/collections", #"{"name": "\#(name)"}"#)
        let id = try #require(try JSONSerialization.jsonObject(with: Data(buffer: made.body)) as? [String: Any])["id"] as? String ?? ""
        let documents = (1 ... count).map { #"{"volumeId": "frus1961-63v06", "documentId": "d\#($0)"}"# }.joined(separator: ", ")
        #expect(try await browser.send(.post, "/api/v1/me/collections/\(id)/documents", #"{"documents": [\#(documents)]}"#).status.code < 300)
        return id
    }

    /// The done-when: a collection's send that Zotero fails at its second batch with a 503, which the kit reads as a write
    /// Zotero may have taken, stops with the first batch in Zotero, the history counting it, and the second in flight;
    /// its finish, which sends the batch in flight again under its own token, and which Zotero takes and whose answer is
    /// lost, stops again with that write in flight; and the second finish, which finds the lost write taken, ends with
    /// one Zotero collection and each document once. Each finish sent only the rest, and the history counts each document
    /// once.
    @Test(arguments: UserStoreKind.available) func aStoppedSendIsFinishedWithOnlyTheRestSent(_ kind: UserStoreKind) async throws {
        let fixture = try await ZoteroSendFixture(kind: kind)
        defer { withExtendedLifetime(fixture) {} }
        let library = fixture.library
        // Writes: 1 the collection, 2 documents 1–50, 3 documents 51–60, which Zotero fails with a 503 and does not take.
        library.answer(write: 3, with: .refuse(503))
        try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let id = try await Self.collection(browser, "Berlin, 1961", documents: 60)
            let path = "/api/v1/me/collections/\(id)/zotero"
            let none = try decode(ZoteroSendState.self, try await browser.get(path))
            #expect(none == ZoteroSendState(), "no send waits or runs, and none stopped")

            let first = try await Self.send(browser, path)
            #expect(first.job?.state == "failed" && first.sent == nil)
            let refusal = ZoteroFailure(ZoteroRoutes.problem(.http(503)))
            #expect(first.failure == refusal && first.job?.error == refusal.detail)
            let stopped = try #require(first.stopped)
            #expect(stopped.writtenItemCount == 50 && stopped.writeInFlight == "items" && stopped.reason == refusal.detail)
            #expect(library.collections.count == 1 && library.items.count == 50, "the stop kept the first batch")
            #expect(try decode(ZoteroSendState.self, try await browser.get(path)) == ZoteroSendState(stopped: stopped),
                    "the collection's row offers to finish it")

            // Writes: 4 documents 51–60 again, under write 3's token, which Zotero takes, and whose answer is lost.
            library.answer(write: 4, with: .loseAnswer)
            let second = try await Self.send(browser, path)
            #expect(second.failure == ZoteroFailure(ZoteroRoutes.problem(.network(""))))
            #expect(second.stopped?.writtenItemCount == 50 && second.stopped?.writeInFlight == "items")
            #expect(library.items.count == 60, "Zotero took the write")

            let finished = try await Self.send(browser, path)
            #expect(finished.job?.state == "succeeded" && finished.failure == nil && finished.stopped == nil)
            #expect(finished.job?.progress == "Added 10 documents and 0 notes to Zotero.")
            let sent = try #require(finished.sent)
            #expect(sent.addedItems == 10 && sent.failedItems == 0 && sent.itemsLeftInLibrary == 0,
                    "the finish counts the ten it found written")
            #expect(sent.webURL == "https://www.zotero.org/frus-library/collections/\(library.collections.first?.key ?? "")")
            #expect(library.collections.count == 1, "the finishes made no second Zotero collection")
            #expect(library.items.count == 60 && library.duplicatedURLs.isEmpty, "each document once")
            // Documents 1–50 went once; documents 51–60 went three times under one token, the third refused as used.
            let tokens = library.writeTokens
            #expect(tokens.count == 5 && tokens[2] == tokens[3] && tokens[3] == tokens[4], "\(library.log)")
            #expect(library.log.filter { $0.hasPrefix("POST /items") }.count == 4)

            let history = try decode(HistoryPage.self, try await browser.get("/api/v1/me/history?scope=all"))
            #expect(history.exports.map { [$0.format, "\($0.documentCount)", $0.collectionName ?? ""] }.sorted { $0[1] < $1[1] }
                == [["zotero-api", "10", "Berlin, 1961"], ["zotero-api", "50", "Berlin, 1961"]],
                    "the stop's 50, and the finish's 10, each document once")
            #expect(try decode(ZoteroSendState.self, try await browser.get(path)) == ZoteroSendState(), "nothing left to finish")
            #expect(try problem(try await browser.get("/api/v1/me/zotero/sends/\(UUID().uuidString)"), .notFound).code == "JOB_NOT_FOUND")
        }
        #expect(try fixture.keptSends() == 0)
        // The jobs' rows name the collection by its id, and hold neither the key nor its name.
        let rows = await fixture.jobs.jobs().filter { $0.kind == .zoteroSend }
        #expect(rows.count == 3 && rows.allSatisfy { $0.subject?.hasPrefix("Collection ") == true && $0.requestedBy == "owner" })
        let lines = rows.flatMap { [$0.subject, $0.progress, $0.error].compactMap { $0 } }
        #expect(!lines.contains { $0.contains(library.key) || $0.contains("Berlin") })
    }

    /// A send's wait on Zotero is its job's line, in the kit's words, and a second request while it runs is that send; a
    /// cancel in Jobs stops it, and its progress is kept, offered until 12 hours after it last changed, and dropped then.
    @Test(arguments: UserStoreKind.available) func aSendsWaitIsItsLineAndItsProgressOutlivesItsJob(_ kind: UserStoreKind) async throws {
        let fixture = try await ZoteroSendFixture(kind: kind)
        defer { withExtendedLifetime(fixture) {} }
        // Writes: 1 the collection, 2 the documents, which Zotero asks to try again in 30 seconds.
        fixture.library.answer(write: 2, with: .refuse(429, headers: ["Retry-After": "30"]))
        try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let id = try await Self.collection(browser, "Laos", documents: 3)
            let path = "/api/v1/me/collections/\(id)/zotero"
            let queued = try await browser.send(.post, path)
            #expect(queued.status == .accepted)
            let job = try #require(try decode(ZoteroSendState.self, queued).job)
            let waiting = try await Self.follow(browser, job.id) { $0.job?.progress == "Zotero is busy: trying again in 30 seconds…" }
            #expect(waiting.job?.state == "running" && waiting.sent == nil && waiting.failure == nil)
            let again = try await browser.send(.post, path)
            let underWay = try decode(ZoteroSendState.self, again)
            #expect(again.status == .accepted && underWay.job?.id == job.id, "the send under way")
            let standing = try decode(ZoteroSendState.self, try await browser.get(path))
            #expect(standing.job?.id == job.id)
            // What the send keeps as it goes is its own progress, no send that stopped: no answer gives it while it runs.
            #expect(try fixture.keptSends() == 1 && waiting.stopped == nil && underWay.stopped == nil && standing.stopped == nil)

            _ = try await fixture.jobs.cancel(job.id, by: "owner")
            let ended = try await Self.follow(browser, job.id)
            #expect(ended.job?.state == "cancelled" && ended.failure == ZoteroRoutes.cancelled)
            let stopped = try #require(ended.stopped, "a cancel keeps how far the send got: its Zotero collection")
            #expect(stopped.writtenItemCount == 0 && stopped.reason == nil)
            let updated = try #require(UserStoreDate.date(stopped.updatedAt))
            let expires = try #require(UserStoreDate.date(stopped.expiresAt))
            #expect(abs(expires.timeIntervalSince(updated) - ZoteroSendProgress.lifetime) < 0.002, "12 hours after it last changed")
            #expect(fixture.library.collections.count == 1 && fixture.library.items.isEmpty)

            fixture.clock.move(by: expires.timeIntervalSince(fixture.clock.now()) - 60)
            #expect(try decode(ZoteroSendState.self, try await browser.get(path)).stopped == stopped, "a minute before its time")
            fixture.clock.move(by: 60)
            #expect(try decode(ZoteroSendState.self, try await browser.get(path)) == ZoteroSendState(), "at its time, none")
        }
        #expect(try fixture.keptSends() == 0, "dropped as it was read")
    }

    /// A send of the user's that waits or runs holds the erasure of their research, as an import of theirs does; and their
    /// Zotero key taken away stops it before its next write, the store keeping nothing of it after and the history no
    /// row, as the key's removal takes their stopped sends with it, the app's Disconnect's.
    @Test(arguments: UserStoreKind.available) func aSendUnderWayHoldsTheErasureAndStopsWithItsKey(_ kind: UserStoreKind) async throws {
        let fixture = try await ZoteroSendFixture(kind: kind)
        defer { withExtendedLifetime(fixture) {} }
        // Writes: 1 the collection, 2 the documents, which Zotero asks to try again in 30 seconds.
        fixture.library.answer(write: 2, with: .refuse(429, headers: ["Retry-After": "30"]))
        try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let id = try await Self.collection(browser, "Vientiane", documents: 3)
            let path = "/api/v1/me/collections/\(id)/zotero"
            let job = try #require(try decode(ZoteroSendState.self, try await browser.send(.post, path)).job)
            _ = try await Self.follow(browser, job.id) { $0.job?.progress == "Zotero is busy: trying again in 30 seconds…" }
            #expect(try fixture.keptSends() == 1, "the send keeps its progress as it goes")

            let erase = try await browser.send(.post, "/api/v1/admin/users/owner/research/erase", #"{"expected": {}}"#)
            #expect(try problem(erase, .conflict).code == "ZOTERO_SEND_IN_PROGRESS")

            #expect(try await browser.send(.delete, "/api/v1/me/secrets/zotero").status == .noContent)
            let ended = try await Self.follow(browser, job.id)
            #expect(ended.job?.state == "cancelled" && ended.sent == nil && ended.stopped == nil)
            #expect(ended.failure == ZoteroFailure(ZoteroRoutes.problem(.missingCredentials)), "the key's sentence")
            #expect(fixture.library.collections.count == 1 && fixture.library.items.isEmpty, "nothing was written after")
            let history = try decode(HistoryPage.self, try await browser.get("/api/v1/me/history?scope=all"))
            #expect(history.exports.isEmpty, "no history row")
        }
        #expect(try fixture.keptSends() == 0, "nothing kept after the key was taken away")
    }

    /// A cancel in Jobs asked for while the send reads its key's account stops it before its first write: nothing
    /// reaches Zotero, and nothing is kept to finish.
    @Test(arguments: UserStoreKind.available) func aCancelBeforeTheFirstWriteSendsNothing(_ kind: UserStoreKind) async throws {
        let fixture = try await ZoteroSendFixture(kind: kind)
        defer { withExtendedLifetime(fixture) {} }
        let release = fixture.library.holdKeyLookups()
        defer { release() }
        try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let id = try await Self.collection(browser, "Luang Prabang", documents: 2)
            let job = try #require(try decode(ZoteroSendState.self, try await browser.send(.post, "/api/v1/me/collections/\(id)/zotero")).job)
            let deadline = ContinuousClock.now + .seconds(30)
            while fixture.library.lookupsHeld == 0, ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(20)) }
            #expect(fixture.library.lookupsHeld == 1, "the send reads its key's account")
            _ = try await fixture.jobs.cancel(job.id, by: "owner")
            release()
            let ended = try await Self.follow(browser, job.id)
            #expect(ended.job?.state == "cancelled" && ended.failure == ZoteroRoutes.cancelled && ended.stopped == nil)
        }
        #expect(fixture.library.collections.isEmpty && fixture.library.log.isEmpty, "nothing was written")
        #expect(try fixture.keptSends() == 0)
    }

    /// A `Backoff` on a send's last write holds the account's next request, not the send that read it (FRUS-Explorer#1924):
    /// that send ends at once, and the user's next send waits out what is left of the pause before its first write, its
    /// job's line saying so in the kit's words. A cancel in Jobs during the wait ends the send with nothing in Zotero, so
    /// nothing is kept to finish.
    @Test(arguments: UserStoreKind.available) func aBackoffHoldsTheNextSendWhoseLineSaysSo(_ kind: UserStoreKind) async throws {
        let fixture = try await ZoteroSendFixture(kind: kind)
        defer { withExtendedLifetime(fixture) {} }
        let library = fixture.library
        // Writes: 1 the first collection, 2 its document, whose answer asks for a pause of 30 seconds.
        library.answer(write: 2, with: .pause("30"))
        try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let first = try await Self.collection(browser, "Hanoi", documents: 1)
            let started = ContinuousClock.now
            let sent = try await Self.send(browser, "/api/v1/me/collections/\(first)/zotero")
            #expect(sent.job?.state == "succeeded" && sent.sent?.addedItems == 1)
            #expect(ContinuousClock.now - started < .seconds(20), "the send that read the pause did not wait it out")

            let second = try await Self.collection(browser, "Saigon", documents: 1)
            let queued = try await browser.send(.post, "/api/v1/me/collections/\(second)/zotero")
            let job = try #require(try decode(ZoteroSendState.self, queued).job)
            let waiting = try await Self.follow(browser, job.id) { $0.job?.progress?.hasPrefix("Zotero asked for a pause") == true }
            // What is left of the 30 seconds, whole and rounded up.
            let line = waiting.job?.progress ?? ""
            let (opening, closing) = ("Zotero asked for a pause: continuing in ", " seconds…")
            let seconds = line.hasPrefix(opening) && line.hasSuffix(closing)
                ? Int(line.dropFirst(opening.count).dropLast(closing.count)) : nil
            #expect(seconds.map { (20 ... 30).contains($0) } == true, "\(line)")
            #expect(waiting.job?.state == "running" && library.collections.count == 1, "the wait comes before the send's first write")

            _ = try await fixture.jobs.cancel(job.id, by: "owner")
            let ended = try await Self.follow(browser, job.id)
            #expect(ended.job?.state == "cancelled" && ended.failure == ZoteroRoutes.cancelled)
            #expect(ended.stopped == nil && library.collections.count == 1, "nothing reached Zotero, so there is nothing to finish")
        }
        #expect(try fixture.keptSends() == 0)
    }

    /// A document's send that Zotero refused at its notes keeps the document as written; its finish adds the notes alone,
    /// each once, and ends with the app's sentence of a finish that added notes alone.
    @Test(arguments: UserStoreKind.available) func aDocumentsSendStoppedAtItsNotesIsFinishedWithThemAlone(_ kind: UserStoreKind) async throws {
        let fixture = try await ZoteroSendFixture(kind: kind)
        defer { withExtendedLifetime(fixture) {} }
        let library = fixture.library
        // Writes: 1 the document, 2 its notes, which Zotero refuses with a 503.
        library.answer(write: 2, with: .refuse(503))
        try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let document = "/api/v1/me/volumes/frus1961-63v06/documents/d3"
            for text in ["A first note.", "A second note."] {
                let note = #"{"bodyText": "\#(text)", "runs": null, "userTagIds": [], "projectIds": [], "selectedSummaryIds": []}"#
                #expect(try await browser.send(.post, "\(document)/notes", note).status == .created)
            }
            let first = try await Self.send(browser, "\(document)/zotero")
            #expect(first.job?.state == "failed" && first.stopped?.writtenItemCount == 1 && first.stopped?.writtenNoteCount == 0)
            #expect(library.items.count == 1 && library.notes.isEmpty)
            #expect(try decode(ZoteroSendState.self, try await browser.get("\(document)/zotero")).stopped == first.stopped)

            let finished = try await Self.send(browser, "\(document)/zotero")
            #expect(finished.sent.map { [$0.addedItems, $0.addedNotes, $0.failedItems] } == [0, 2, 0])
            #expect(finished.job?.progress == "Added 2 notes to Zotero." && finished.stopped == nil)
            // In the order the store gives a document's notes, the newest first, as All Notes lists them.
            #expect(library.items.count == 1
                && library.notes(under: library.items[0].url).sorted() == ["<p>A first note.</p>", "<p>A second note.</p>"])
            let history = try decode(HistoryPage.self, try await browser.get("/api/v1/me/history?scope=all"))
            #expect(history.exports.isEmpty, "a document's send records no history, as the app's Share menu records none")
        }
        #expect(try fixture.keptSends() == 0)
    }

    /// What the server remembers of its sends does not outlive a restart, and the job's row does: a send's job followed
    /// after one still gives the subject's stopped send, read back from the subject the row names, so that the page offers
    /// to finish it, where without it the page would offer the RIS file.
    @Test(arguments: UserStoreKind.available) func aStoppedSendsJobStillGivesItAfterARestart(_ kind: UserStoreKind) async throws {
        let fixture = try await ZoteroSendFixture(kind: kind)
        defer { withExtendedLifetime(fixture) {} }
        // Writes: 1 the document, 2 its note, which Zotero refuses with a 503.
        fixture.library.answer(write: 2, with: .refuse(503))
        let document = "/api/v1/me/volumes/frus1961-63v06/documents/d3"
        let job = try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let note = #"{"bodyText": "A note.", "runs": null, "userTagIds": [], "projectIds": [], "selectedSummaryIds": []}"#
            #expect(try await browser.send(.post, "\(document)/notes", note).status == .created)
            let first = try await Self.send(browser, "\(document)/zotero")
            #expect(first.job?.state == "failed" && first.stopped?.writtenItemCount == 1)
            return try #require(first.job)
        }
        // A router made again holds nothing of the first's memory of its sends, as a server started again holds nothing.
        try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let followed = try decode(ZoteroSendState.self, try await browser.get("/api/v1/me/zotero/sends/\(job.id)"))
            let standing = try decode(ZoteroSendState.self, try await browser.get("\(document)/zotero"))
            #expect(followed.job == job && followed.sent == nil && followed.failure == nil)
            #expect(followed.stopped != nil && followed.stopped == standing.stopped)
        }
        let collection = UUID()
        let cited = ZoteroSendSubject.document(volumeId: "frus1961-63v06", documentId: "d3")
        // A send from a team's space names the team after its subject (PLAN's S38c); one from the person's own, none.
        let own = SpaceAccess(own: RequestUser(id: "owner", displayName: "owner", roles: []))
        let team = SpaceAccess(person: own.person, team: "team-5f000000-0000-4000-8000-0000000000aa", role: .viewer)
        for access in [own, team] {
            #expect(ZoteroRoutes.subject(ofJob: ZoteroRoutes.jobSubject(.collection(collection), in: access)) == .collection(collection))
            #expect(ZoteroRoutes.subject(ofJob: ZoteroRoutes.jobSubject(cited, in: access)) == cited)
            #expect(ZoteroRoutes.space(ofJob: ZoteroRoutes.jobSubject(cited, in: access)) == (access.isOwn ? nil : team.space.id))
        }
        #expect(ZoteroRoutes.jobSubject(cited, in: team) == "frus1961-63v06/d3 from team-5f000000-0000-4000-8000-0000000000aa")
        #expect(["Collection 12", "frus1961-63v06", "a/b/c", "/d3", nil].allSatisfy { ZoteroRoutes.subject(ofJob: $0) == nil })
        #expect(ZoteroRoutes.space(ofJob: "frus1961-63v06/d3 from team-12") == nil)
    }

    /// A stopped send is offered for the stored key it was sent with: a replaced key offers it once a send with the new
    /// key has found its account, and the key taken away takes every stopped send of the user's with it, as the app's
    /// Disconnect does.
    @Test(arguments: UserStoreKind.available) func aStoppedSendFollowsTheKeysAccount(_ kind: UserStoreKind) async throws {
        let fixture = try await ZoteroSendFixture(kind: kind)
        defer { withExtendedLifetime(fixture) {} }
        let library = fixture.library
        // Writes: 1 the collection, 2 its document, which Zotero refuses with a 503; 3 the second collection, 4 its document.
        library.answer(write: 2, with: .refuse(503))
        try await fixture.app.test(.router) { client in
            let browser = Browser(client: client)
            let id = try await Self.collection(browser, "Congo", documents: 1)
            let path = "/api/v1/me/collections/\(id)/zotero"
            let stopped = try #require(try await Self.send(browser, path).stopped)

            fixture.clock.move(by: 1)
            let replaced = library.addKey()
            #expect(try await browser.send(.put, "/api/v1/me/secrets/zotero", #"{"value": "\#(replaced)"}"#).status.code < 300)
            #expect(try decode(ZoteroSendState.self, try await browser.get(path)).stopped == nil,
                    "not for a key whose account no send has found")
            let other = try await Self.collection(browser, "Cuba", documents: 1)
            #expect(try await Self.send(browser, "/api/v1/me/collections/\(other)/zotero").job?.state == "succeeded")
            #expect(try decode(ZoteroSendState.self, try await browser.get(path)).stopped == stopped,
                    "the send with the new key found its account, the stopped send's")

            #expect(try await browser.send(.delete, "/api/v1/me/secrets/zotero").status == .noContent)
            #expect(try decode(ZoteroSendState.self, try await browser.get(path)) == ZoteroSendState())
        }
        #expect(try fixture.keptSends() == 0, "Disconnect's: every stopped send of the user's goes with the key")
    }
}
