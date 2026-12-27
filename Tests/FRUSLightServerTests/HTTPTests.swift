// /healthz, /readyz and /api/v1/status through the router, including /readyz at every step of an import.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Logging
import ServiceLifecycle
import Testing

@testable import FRUSLightAPI
@testable import FRUSLightServer

/// Asks `/readyz` what it reports at each import step, through the test client.
actor ReadinessProbe: ImportObserver {
    let client: any TestClientProtocol
    private(set) var seen: [(step: ReadinessStep, status: Int, body: Readiness)] = []

    init(client: any TestClientProtocol) { self.client = client }

    func importDidReach(_ step: ReadinessStep, detail: String, progress: Double?) async {
        guard seen.last?.step != step,
              let response = try? await client.execute(uri: "/readyz", method: .get),
              let body = try? JSONDecoder().decode(Readiness.self, from: Data(buffer: response.body)) else { return }
        seen.append((step, Int(response.status.code), body))
    }
}

/// The submodule's data files, read once per test process, with the language family's folder (PLAN's S29d).
enum TestResources {
    static let loaded = Result { try ServerResources.load(from: RepositoryFiles.resources, language: RepositoryFiles.language) }
    static func value() throws -> ServerResources { try loaded.get() }
}

struct ServerFixture {
    let directory: TemporaryDirectory
    let files: DataDirectory
    let state: ServerState
    let resources: ServerResources
    let reader: ReaderService

    /// A server with no index, and `volumes` from fixtures/tei in its TEI folder.
    init(volumes: [String] = []) async throws {
        directory = try TemporaryDirectory()
        files = DataDirectory(root: directory.url.appendingPathComponent("data"))
        try files.prepare()
        if !volumes.isEmpty { try RepositoryFiles.mountTEI(volumes, at: files.volumesDirectory) }
        state = ServerState(configuration: ServerConfiguration(dataDirectory: files.root))
        await state.openExistingIndex(files: files)
        resources = try TestResources.value()
        reader = ReaderService(volumesDirectory: files.volumesDirectory, resources: resources)
    }

    var router: Router<APIRequestContext> { buildRouter(state: state, resources: resources, reader: reader) }
    var app: some ApplicationProtocol { Application(router: router) }

    /// Puts the file of another export in the place of the index served, as an import does a moment before the server turns to
    /// it. A stack over the index can't be opened then, and an app that has opened none tells a request that needs one to wait.
    func putAnotherIndexInPlace() throws {
        var next = SyntheticExport()
        next.exportedAt = "2026-10-07T09:00:00Z"
        let staged = directory.url.appendingPathComponent("next.sqlite")
        try next.write(to: staged)
        #expect(rename(staged.path, files.liveIndex.path) == 0)
    }
}

extension ServerConfiguration {
    /// A test server's settings: its data in `directory`, the submodule's data files.
    static func testing(_ directory: URL, port: Int = 8080, poll: Duration = .milliseconds(50)) -> ServerConfiguration {
        ServerConfiguration(dataDirectory: directory, port: port, importPollInterval: poll,
                            resourcesDirectory: RepositoryFiles.resources)
    }
}

func decode<T: Decodable>(_ type: T.Type, _ response: TestResponse) throws -> T {
    try JSONDecoder().decode(type, from: Data(buffer: response.body))
}

@Suite struct HTTPTests {
    @Test func healthzAnswersAtOnce() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            let response = try await client.execute(uri: "/healthz", method: .get)
            #expect(response.status == .ok)
            #expect(String(buffer: response.body) == #"{"status":"ok"}"#)
        }
    }

    @Test func readyzWaitsForAnExport() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            let response = try await client.execute(uri: "/readyz", method: .get)
            #expect(response.status == .serviceUnavailable)
            let body = try decode(Readiness.self, response)
            #expect(!body.ready && body.step == .waitingForExport)
            #expect(body.detail.contains("/data/import"))
        }
    }

    /// The session 2 done-criterion: a test imports a synthetic export it builds, and walks
    /// /readyz through every step.
    @Test func readyzWalksThroughEveryImportStep() async throws {
        let fixture = try await ServerFixture()
        try SyntheticExport().write(to: fixture.files.importDirectory.appendingPathComponent("export.sqlite"))

        try await fixture.app.test(.router) { client in
            let probe = ReadinessProbe(client: client)
            let jobs = InProcessJobQueue()
            let coordinator = ImportCoordinator(
                files: fixture.files,
                importer: IndexImporter(files: fixture.files, writer: LocalIndexWriter(files: fixture.files)),
                state: fixture.state, jobs: jobs, alsoNotify: probe)
            #expect(await coordinator.scan() == nil)
            #expect(await coordinator.scan() != nil)
            await jobs.waitUntilIdle()

            let seen = await probe.seen
            #expect(seen.map(\.step) == ReadinessStep.importSteps)
            for entry in seen {
                #expect(entry.status == 503, "\(entry.step.rawValue) is not ready yet")
                #expect(entry.body.step == entry.step, "/readyz names the step under way")
            }
            let done = try await client.execute(uri: "/readyz", method: .get)
            #expect(done.status == .ok)
            let body = try decode(Readiness.self, done)
            #expect(body.ready && body.detail.contains("3 documents from 2 volumes"))
        }
    }

    @Test func statusReportsVersionsAndTheIndex() async throws {
        let fixture = try await ServerFixture()
        try SyntheticExport().write(to: fixture.files.liveIndex)
        await fixture.state.openExistingIndex(files: fixture.files)

        try await fixture.app.test(.router) { client in
            let response = try await client.execute(uri: "/api/v1/status", method: .get)
            #expect(response.status == .ok)
            let status = try decode(ServerStatus.self, response)
            #expect(status.version == FRUSLightVersion.string)
            #expect(status.mode == .import && status.auth == .none)
            #expect(status.supportedIndexVersion == IndexCompatibility.supportedIndexVersion && status.ftsSchemaVersion == 4)
            #expect(status.sqliteVersion.hasPrefix("3."))
            #expect(status.readiness.ready)
            #expect(status.index?.documents == 3 && status.index?.appBuild == "49")
        }
    }

    /// Asks /readyz until it answers 200, for up to `seconds`.
    static func waitUntilReady(_ client: any TestClientProtocol, seconds: Double = 10) async throws -> Readiness {
        var last = Readiness(step: .waitingForExport, detail: "")
        for _ in 0..<Int(seconds * 20) {
            let response = try await client.execute(uri: "/readyz", method: .get)
            last = try decode(Readiness.self, response)
            if response.status == .ok { return last }
            try await Task.sleep(for: .milliseconds(50))
        }
        return last
    }

    @Test func aRestartServesTheInstalledIndex() async throws {
        let directory = try TemporaryDirectory()
        let config = ServerConfiguration.testing(directory.url.appendingPathComponent("data"))
        let files = DataDirectory(root: config.dataDirectory)
        try files.prepare()
        try SyntheticExport().write(to: files.liveIndex)
        let app = try await buildApplication(configuration: config)
        try await app.test(.router) { client in
            let readiness = try await Self.waitUntilReady(client)
            #expect(readiness.ready && readiness.detail.contains("3 documents"))
        }
    }

    @Test func theWatcherImportsADroppedExport() async throws {
        let directory = try TemporaryDirectory()
        let config = ServerConfiguration.testing(directory.url.appendingPathComponent("data"))
        let app = try await buildApplication(configuration: config)
        try await app.test(.router) { client in
            // Built outside the drop zone, then moved in whole.
            let staged = directory.url.appendingPathComponent("staged.sqlite")
            try SyntheticExport().write(to: staged)
            try FileManager.default.moveItem(at: staged, to: DataDirectory(root: config.dataDirectory)
                .importDirectory.appendingPathComponent("export.sqlite"))
            let readiness = try await Self.waitUntilReady(client)
            #expect(readiness.ready)
        }
    }

    @Test func theWatcherStopsCleanlyOnShutdown() async throws {
        let directory = try TemporaryDirectory()
        let files = DataDirectory(root: directory.url)
        try files.prepare()
        let state = ServerState(configuration: ServerConfiguration(dataDirectory: files.root))
        let watcher = ImportWatcher(
            files: files, state: state,
            coordinator: ImportCoordinator(files: files, importer: IndexImporter(files: files, writer: LocalIndexWriter(files: files)),
                                           state: state, jobs: InProcessJobQueue()),
            interval: .seconds(60))
        let group = ServiceGroup(configuration: .init(services: [watcher], logger: Logger(label: "test")))
        try await withThrowingTaskGroup(of: Void.self) { tasks in
            tasks.addTask { try await group.run() }
            try await Task.sleep(for: .milliseconds(100))
            await group.triggerGracefulShutdown()
            try await tasks.waitForAll()  // throws if the watcher ended with an error
        }
    }

    /// `frus-teams --check-health`, the image's HEALTHCHECK, against a server on a real port. The server answers on
    /// Swift's cooperative pool, which the target's other tests can hold for seconds at a time, and a probe blocks
    /// the thread it runs on, so the probes of it run off the pool, through `Blocking`, and wait a minute where the
    /// image waits three seconds: on the pool, within three seconds, a probe missed its answer in CI (run
    /// 43646835672, 14 November). HummingbirdTesting binds a live server to localhost, ::1 in the build image, so
    /// a probe reaches it through HealthCheck's IPv6 fallback, and a miss reads as 127.0.0.1's refusal.
    @Test func healthCheckAsksTheServersOwnPort() async throws {
        let fixture = try await ServerFixture()
        let app = Application(router: fixture.router, configuration: .init(address: .hostname("127.0.0.1", port: 0)))
        try await app.test(.live) { client in
            let port = try #require(client.port)
            let healthz = try await Blocking.run { HealthCheck.probe(port: port, timeout: 60) }
            #expect(healthz.hasPrefix("HTTP/1.1 200"), "\(healthz)")
            let readyz = try await Blocking.run { HealthCheck.probe(port: port, path: "/readyz", timeout: 60) }
            #expect(!readyz.hasPrefix("HTTP/1.1 200"), "/readyz is 503 before an import: \(readyz)")
        }
        #expect(!HealthCheck.isHealthy(port: 1, timeout: 1), "nothing listens on port 1")
    }

    @Test func serverStartsFromConfiguration() async throws {
        let directory = try TemporaryDirectory()
        let config = ServerConfiguration.testing(directory.url.appendingPathComponent("data"), port: 0)
        let app = try await buildApplication(configuration: config)
        try await app.test(.router) { client in
            let response = try await client.execute(uri: "/healthz", method: .get)
            #expect(response.status == .ok)
        }
        // The data directory and the user store exist after start.
        let files = DataDirectory(root: config.dataDirectory)
        #expect(FileManager.default.fileExists(atPath: files.importDirectory.path))
        #expect(FileManager.default.fileExists(atPath: files.userStore.path))
    }

    /// A PostgreSQL store the server cannot reach stops its start, named by its URL without the password.
    @Test func anUnreachablePostgreSQLStoreStopsTheStart() async throws {
        let directory = try TemporaryDirectory()
        var config = ServerConfiguration.testing(directory.url.appendingPathComponent("data"))
        config.userStore = .postgreSQL(try PostgreSQLConfiguration(url: "postgres://frus:secret@127.0.0.1:1/frus?sslmode=disable"))
        await #expect {
            _ = try await buildApplication(configuration: config)
        } throws: { error in
            "\(error)".hasPrefix("the user store at postgres://frus@127.0.0.1:1/frus?sslmode=disable could not be opened: PostgreSQL connection:")
                && !"\(error)".contains("secret")
        }
    }

    /// FRUS_USER_STORE naming a PostgreSQL database (S14d): the server keeps the user's data there,
    /// makes no app.db, and keeps the copy search reads in the data directory, written beside each change.
    @Test(.enabled(if: TestPostgreSQL.isConfigured, "the PostgreSQL store needs FRUS_TEST_POSTGRES_URL, as scripts/swift --postgres sets"))
    func aServerKeepsItsUsersDataInThePostgreSQLStoreItIsGiven() async throws {
        let directory = try TemporaryDirectory()
        let schema = TestPostgreSQL.newSchema()
        defer { try? TestPostgreSQL.drop(schema) }
        var config = ServerConfiguration.testing(directory.url.appendingPathComponent("data"))
        config.userStore = .postgreSQL(try TestPostgreSQL.configuration(schema: schema))
        // Every server that shares the store names one key file for the stored keys (S20c).
        config.secretKeyFile = directory.url.appendingPathComponent("frus_secret_key")
        try Data(repeating: 7, count: 32).write(to: try #require(config.secretKeyFile))
        let app = try await buildApplication(configuration: config)
        try await app.test(.router) { client in
            let browser = Browser(client: client)
            let made = try await browser.send(.post, "/api/v1/me/tags", #"{"name": "Laos"}"#)
            #expect(made.status == .created)
            let tag = try decode(UserTag.self, made)
            let set = try await browser.send(.put, "/api/v1/me/volumes/frus1961-63v06/documents/d1/tags", #"{"tagIds": ["\#(tag.id)"]}"#)
            #expect(set.status == .ok)
            #expect(try decode(TagList.self, try await browser.get("/api/v1/me/tags")).items.map(\.name) == ["Laos"])
            let backup = try await client.execute(uri: "/api/v1/admin/backup", method: .get)
            #expect(backup.status == .notFound && problemCode(backup) == "BACKUP_NOT_FOUND",
                    "its backups are its database service's")
        }
        let files = DataDirectory(root: config.dataDirectory)
        #expect(!FileManager.default.fileExists(atPath: files.userStore.path), "no app.db")
        let copy = try SQLiteConnection(files.userSearchCopy.path, readOnly: true)
        defer { copy.close() }
        #expect(try copy.query("SELECT document_id FROM tag_assignments") == [[.text("d1")]])
        let db = try PostgreSQLConnection.connect(try TestPostgreSQL.configuration(schema: schema))
        defer { db.close() }
        #expect(try db.query("SELECT name FROM tags", []) == [[.text("Laos")]])
    }
}
