// What an open document reads of the index (PLAN's S36b), on a connection beside the searches', so that a reader's page waits
// for no other reader's search.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Synchronization
import Testing

@testable import FRUSCoreKit
@testable import FRUSLightAPI

extension IndexingPipeline {
    /// Holds the pipeline, and with it its connection, until `released` is signalled, as a long statement does.
    fileprivate func hold(until released: DispatchSemaphore, holding: @Sendable () -> Void) {
        holding()
        released.wait()
    }
}

/// A pipeline held from a thread of its own, so that the test holds none of Swift's cooperative pool.
private struct HeldPipeline {
    private let released = DispatchSemaphore(value: 0)
    private let task: Task<Void, any Error>

    init(_ pipeline: IndexingPipeline) async {
        let (released, holding) = (released, JobGate())
        task = Task {
            try await CollocationExecutor.run(label: "test.hold") {
                await pipeline.hold(until: released) { holding.open() }
            }
        }
        await holding.wait()
    }

    func release() async throws {
        released.signal()
        try await task.value
    }
}

@Suite(.timeLimit(.minutes(3))) struct ReadingConnectionTests {
    /// While the connection the searches share is held, as another reader's slow search holds it, a document's page, its
    /// details, what an update changed of it and its visit are answered, and a search waits its turn.
    @Test func anOpenDocumentWaitsForNoSearch() async throws {
        let fixture = try await UserDataFixture(volumes: ["frus1894Nicaragua"], indexed: true)
        let server = fixture.server
        let provider = ServedIndexProvider(state: server.state, resources: server.resources, volumesDirectory: server.files.volumesDirectory,
                                           userStore: fixture.store.searchDatabase)
        let app = Application(router: buildRouter(state: server.state, resources: server.resources, reader: server.reader,
                                                  provider: provider, userData: fixture.services))
        try await app.test(.router) { client in
            let browser = Browser(client: client)
            let document = "/volumes/frus1894Nicaragua/documents/d1"
            // Read once before, so that its volume's parse is held, as a warm page's is.
            #expect(try await browser.get("/api/v1\(document)/html").status == .ok)
            let token = try await browser.me().csrfToken

            let held = await HeldPipeline(try await provider.served().pipeline)
            let found = Mutex<HTTPResponse.Status?>(nil)
            let search = Task {
                let status = try await browser.get("/api/v1/search?keywords=treaties").status
                found.withLock { $0 = status }
            }
            let answered = Mutex<[HTTPResponse.Status]>([])
            let reading = Task {
                for path in ["/api/v1\(document)/html", "/api/v1\(document)", "/api/v1/me\(document)/change"] {
                    let status = try await browser.get(path).status
                    answered.withLock { $0.append(status) }
                }
                let visit = try await browser.send(.post, "/api/v1/me/history/documents",
                                                   #"{"volumeId":"frus1894Nicaragua","documentId":"d1"}"#, token: token).status
                answered.withLock { $0.append(visit) }
            }
            #expect(try await eventually { answered.withLock { $0.count } == 4 }, "a document waited for the searches' connection")
            #expect(found.withLock { $0 } == nil, "the search waits for it")
            try await held.release()
            try await reading.value
            try await search.value
            #expect(answered.withLock { $0 } == [.ok, .ok, .ok, .ok])
            #expect(found.withLock { $0 } == .ok)
        }
    }

    /// A job that holds the index to itself waits for a document's read in flight, which reads the file through a connection
    /// of its own, as it waits for a search.
    @Test func aDocumentsReadHoldsTheStack() async throws {
        let fixture = try await servingSyntheticExport()
        let provider = ServedIndexProvider(state: fixture.state, resources: fixture.resources, volumesDirectory: fixture.files.volumesDirectory)
        let held = await HeldPipeline(try await provider.served().reading)
        #expect(await provider.letGoOfStacks(patience: .milliseconds(300)) == false)
        try await held.release()
        #expect(await provider.letGoOfStacks(patience: .seconds(20)))
    }
}
