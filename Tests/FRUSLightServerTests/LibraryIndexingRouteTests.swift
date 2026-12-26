// The library's indexing through the router (PLAN's S21d): Index, a job whose volumes the served index then
// holds; the Library's word on each volume, a pass that failed kept with its stage; Status with the job's
// progress while it runs; the people's list, which says it is still being filled until the job has grouped them; a
// cancel within a volume, which S21a's stop ends once its documents are stored and the next indexing finishes; Remove
// refused while a job may index the volume; and an Import server, which indexes nothing.

@testable import FRUSCoreKit
@testable import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite(.timeLimit(.minutes(2))) struct LibraryIndexingRouteTests {
    static let library = "/api/v1/admin/library"
    static let index = "/api/v1/admin/library/index"
    static let fixtures = ["frus1894Nicaragua", "frus1961-63v06", "frus1969-76ve09p1"]

    /// A Standalone server keeping user data, with the fixture volumes in its library's folder, and its indexer.
    struct Fixture {
        let users: UserDataFixture
        let library: VolumeLibrary
        let indexer: LibraryIndexer
        /// The stacks every route reads the index through, which a job that holds the index lets go of before it writes.
        let provider: ServedIndexProvider
        /// The data files, with a catalogue overlay of the fixture's own (PLAN's S21e), and the reader over them.
        let resources: ServerResources
        let reader: ReaderService

        init(mode: ServerConfiguration.Mode = .standalone, volumes: [String] = LibraryIndexingRouteTests.fixtures) async throws {
            users = try await UserDataFixture()
            let files = users.server.files
            try RepositoryFiles.mountTEI(volumes, at: files.volumesDirectory)
            // The process's data files are every test's: a side-load's overlay stays the fixture's.
            resources = users.server.resources.withOwnCatalogueOverlay()
            reader = ReaderService(volumesDirectory: files.volumesDirectory, resources: resources)
            library = VolumeLibrary(volumesDirectory: files.volumesDirectory, store: users.store, jobs: users.jobs,
                                    catalogue: resources.manifest, sources: FakeGitHub().sources, transport: nil, mode: mode)
            try library.prepare()
            let state = users.server.state
            provider = ServedIndexProvider(state: state, resources: resources, volumesDirectory: files.volumesDirectory,
                                           userStore: users.store.searchDatabase)
            indexer = LibraryIndexer(liveIndex: files.liveIndex, volumesDirectory: files.volumesDirectory, mode: mode,
                                     resources: resources.indexing, jobs: users.jobs, state: state,
                                     observer: ServedIndexWriting(state: state, provider: provider, log: { _ in }), capacity: { .max })
        }

        var app: some ApplicationProtocol {
            Application(router: ServedRouter(base: .root, router: buildRouter(
                state: users.server.state, resources: resources, reader: reader, provider: provider,
                userData: users.services, library: library, indexer: indexer)))
        }

        func breakVolume(_ volumeId: String) throws {
            let xml = """
                <?xml version="1.0" encoding="UTF-8"?>
                <TEI xmlns="http://www.tei-c.org/ns/1.0"><text><body><div type="document" xml:id="d1"><head>One</head>
                <p>A paragraph that is never closed
                """
            try Data(xml.utf8).write(to: users.server.files.volumesDirectory.appendingPathComponent("\(volumeId).xml"))
        }
    }

    static func volume(_ library: AdminLibrary, _ id: String) throws -> AdminLibrary.Volume {
        try #require(library.volumes.first { $0.volumeId == id })
    }

    /// Index indexes what the library holds: the served index then answers for those volumes; one whose
    /// XML does not parse is listed failed, with why and where its pass was, while the others are indexed;
    /// and each refusal says why.
    @Test func anAdminIndexesTheLibraryAndTheLibrarySaysHowEachVolumeWent() async throws {
        let fixture = try await Fixture()
        defer { withExtendedLifetime(fixture) {} }
        try fixture.breakVolume("frus1961-63v06")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let before = try decode(AdminLibrary.self, try await owner.get(Self.library))
            #expect(before.counts == ["downloaded": 3, "notDownloaded": 550] && before.indexing == .init(active: false, volume: nil))
            #expect(problemCode(try await owner.get("/api/v1/search?keywords=nicaragua")) == "INDEX_NOT_READY")

            let posted = try await owner.send(.post, Self.index, #"{"all":true}"#)
            #expect(posted.status == .accepted)
            let job = try decode(AdminJob.self, posted)
            #expect(job.kind == "libraryIndex" && job.subject == "every volume waiting" && job.requestedBy == "owner")
            #expect(posted.headers[.location] == "/api/v1/admin/jobs/\(job.id)")
            await fixture.users.jobs.waitUntilIdle()
            let ended = try decode(AdminJob.self, try await owner.get("/api/v1/admin/jobs/\(job.id)"))
            #expect(ended.state == "failed" && ended.error == "Indexed 2 of 3 volumes; 1 could not be indexed, which the Library says why.")

            let after = try decode(AdminLibrary.self, try await owner.get(Self.library))
            #expect(after.counts == ["indexed": 2, "failed": 1, "notDownloaded": 550], "\(after.counts)")
            let broken = try Self.volume(after, "frus1961-63v06")
            #expect(broken.status == "failed" && broken.downloaded && !broken.indexed)
            #expect(broken.index?.state == "failed" && broken.index?.stage == "reading" && broken.index?.at != nil)
            #expect(broken.error?.hasPrefix("Its XML could not be parsed while its XML was read") == true, "\(broken.error ?? "")")
            #expect(try Self.volume(after, "frus1894Nicaragua").status == "indexed")
            // The served index is the one the job wrote.
            let search = try await owner.get("/api/v1/search?keywords=nicaragua")
            #expect(search.status == .ok)
            let found = try decode(SearchResultList.self, search)
            #expect(found.total > 0)

            for (body, code) in [(#"{"volumeIds":["frus1894Nicaragua"]}"#, "VOLUME_INDEXED"),
                                 (#"{"volumeIds":["frus1999v99"]}"#, "VOLUME_NOT_FOUND"),
                                 (#"{"volumeIds":["frus1964-68v01"]}"#, "VOLUME_NOT_DOWNLOADED"),
                                 ("{}", "INVALID_FIELD"), (#"{"volumeIds":[]}"#, "INVALID_FIELD"), (#"{"all":false}"#, "INVALID_FIELD"),
                                 (#"{"other":1}"#, "UNKNOWN_FIELD")] {
                #expect(problemCode(try await owner.send(.post, Self.index, body)) == code, "\(body)")
            }

            // The failed volume, its file put right, is indexed when asked for, and then nothing waits.
            try FileManager.default.removeItem(at: fixture.users.server.files.volumesDirectory.appendingPathComponent("frus1961-63v06.xml"))
            try RepositoryFiles.mountTEI(["frus1961-63v06"], at: fixture.users.server.files.volumesDirectory)
            #expect(try await owner.send(.post, Self.index, #"{"volumeIds":["frus1961-63v06"]}"#).status == .accepted)
            await fixture.users.jobs.waitUntilIdle()
            let fixed = try decode(AdminLibrary.self, try await owner.get(Self.library))
            #expect(fixed.counts == ["indexed": 3, "notDownloaded": 550], "\(fixed.counts)")
            #expect(try Self.volume(fixed, "frus1961-63v06").index == nil && Self.volume(fixed, "frus1961-63v06").error == nil)
            #expect(problemCode(try await owner.send(.post, Self.index, #"{"all":true}"#)) == "NOTHING_TO_INDEX")
        }
    }

    /// While a job indexes, Status gives its line and how far through it is, the Library names the volume
    /// under way and lists one the job has indexed as indexed, and Remove is refused for every volume of the
    /// job's, the one it indexed already among them, whose file the index it writes was made from.
    @Test func statusShowsTheJobsProgressAndRemoveWaits() async throws {
        let fixture = try await Fixture()
        defer { withExtendedLifetime(fixture) {} }
        let gate = JobGate()
        await fixture.indexer.setWriterOpenedTestHook { pipeline in
            await pipeline.setDocumentBatchStoredTestHook { volumeId, _ in
                if volumeId == "frus1961-63v06" { await gate.wait() }
            }
        }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let job = try decode(AdminJob.self, try await owner.send(.post, Self.index, #"{"all":true}"#))
            await gate.untilReached()
            let status = try decode(AdminStatus.self, try await owner.get("/api/v1/admin/status"))
            let running = try #require(status.jobs.running)
            #expect(running.id == job.id && running.kind == "libraryIndex")
            #expect(running.progress?.hasPrefix("Indexing frus1961-63v06 (2 of 3)") == true, "\(running.progress ?? "")")
            #expect(running.fraction != nil)
            let listed = try decode(AdminLibrary.self, try await owner.get(Self.library))
            #expect(listed.indexing == .init(active: true, volume: "frus1961-63v06"))
            #expect(try Self.volume(listed, "frus1961-63v06").status == "indexing")
            #expect(try Self.volume(listed, "frus1894Nicaragua").status == "indexed", "the job has indexed it")
            for id in Self.fixtures {
                #expect(problemCode(try await owner.send(.delete, "\(Self.library)/volumes/\(id)")) == "INDEXING_IN_PROGRESS", "\(id)")
            }
            gate.open()
            await fixture.users.jobs.waitUntilIdle()
            #expect(try decode(AdminJob.self, try await owner.get("/api/v1/admin/jobs/\(job.id)")).state == "succeeded")
            #expect(try decode(AdminLibrary.self, try await owner.get(Self.library)).indexing == .init(active: false, volume: nil))
        }
    }

    /// A list of people with no one in it says it is still being filled while a job indexes, and not that the volumes name
    /// no one: an index of a volume with no list of persons has no people and is not gathering them; while the next job is
    /// held inside a volume that has one, it is; and once that job ends the people are there, and it is not. An Import
    /// server, which indexes nothing, never is. Person Analytics says it of its ranking at the same moments (S38a), and not
    /// of one with no one in the years chosen while a job runs, where the index lists people in others.
    @Test func aListOfPeopleWithNoOneInItSaysTheyAreStillGatheredWhileAJobRuns() async throws {
        let fixture = try await Fixture()
        defer { withExtendedLifetime(fixture) {} }
        let gate = JobGate()
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            #expect(try await owner.send(.post, Self.index, #"{"volumeIds":["frus1894Nicaragua"]}"#).status == .accepted)
            await fixture.users.jobs.waitUntilIdle()
            let none = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            #expect(none.count == 0 && none.sections.isEmpty && !none.gathering)
            let ranking = { (years: String) in
                try decode(PersonAnalyticsAnswer.self, try await owner.get("/api/v1/analytics/people\(years)")).ranking
            }
            let noRanking = try await ranking("")
            #expect(noRanking.rows.isEmpty && noRanking.empty != nil && !noRanking.gathering)

            await fixture.indexer.setWriterOpenedTestHook { pipeline in
                await pipeline.setDocumentBatchStoredTestHook { volumeId, _ in
                    if volumeId == "frus1961-63v06" { await gate.wait() }
                }
            }
            #expect(try await owner.send(.post, Self.index, #"{"volumeIds":["frus1961-63v06"]}"#).status == .accepted)
            await gate.untilReached()
            let during = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            let duringRanking = try await ranking("")
            gate.open()
            #expect(during.count == 0 && during.gathering)
            #expect(duringRanking.rows.isEmpty && duringRanking.gathering)

            await fixture.users.jobs.waitUntilIdle()
            let after = try decode(PeopleList.self, try await owner.get("/api/v1/people"))
            #expect(after.count > 0 && !after.gathering, "\(after.count)")
            let afterRanking = try await ranking("")
            #expect(!afterRanking.rows.isEmpty && afterRanking.empty == nil && !afterRanking.gathering)

            let again = JobGate()
            await fixture.indexer.setWriterOpenedTestHook { pipeline in
                await pipeline.setDocumentBatchStoredTestHook { volumeId, _ in
                    if volumeId == "frus1969-76ve09p1" { await again.wait() }
                }
            }
            #expect(try await owner.send(.post, Self.index, #"{"volumeIds":["frus1969-76ve09p1"]}"#).status == .accepted)
            await again.untilReached()
            let otherYears = try await ranking("?from=1861&to=1870")
            again.open()
            #expect(otherYears.rows.isEmpty && otherYears.empty != nil && !otherYears.gathering)
            await fixture.users.jobs.waitUntilIdle()
        }
        let importing = try await Fixture(mode: .import, volumes: [])
        #expect(await PeopleRules.isGathering(importing.indexer) == false)
        #expect(await PeopleRules.isGathering(nil) == false)
        withExtendedLifetime(importing) {}
    }

    /// A ranking is kept while its index is served (S38a), so people whom a job groups after it was read, with no one in it,
    /// are said to be gathered still, whether or not the page had asked by then if the index lists anyone, until the job ends
    /// and the index is opened again. Years with no one in them are not, once the index lists people in others.
    @Test func peopleGroupedUnderAnEmptyRankingAreGatheredUntilTheIndexIsOpenedAgain() async throws {
        let fixture = try await Fixture(volumes: ["frus1961-63v06"])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let posted = try await Browser(client: client).send(.post, Self.index, #"{"volumeIds":["frus1961-63v06"]}"#)
            #expect(posted.status == .accepted)
        }
        await fixture.users.jobs.waitUntilIdle()
        let files = fixture.users.server.files
        let opened = {
            try ServedIndex(corpus: try CorpusIndex.open(files.liveIndex, live: true), resources: fixture.resources,
                            volumesDirectory: files.volumesDirectory)
        }
        let ask = { (start: Int, end: Int) in
            PersonAnalyticsAsk(start: start, end: end, scope: .wholeCorpus, people: [], byDecade: false, normalization: .raw)
        }
        let isRanked = { (served: ServedIndex) in
            try await !PersonAnalyticsRoutes.ranking(1961...1963, scope: nil, served: served).isEmpty
        }
        let writer = try SQLiteConnection(files.liveIndex.path, readOnly: false)
        try writer.execute("CREATE TABLE people_kept AS SELECT * FROM person_rollup")
        try writer.execute("DELETE FROM person_rollup")
        let (asked, notAsked) = (try opened(), try opened())
        #expect(try await !isRanked(asked))
        #expect(try await PersonAnalyticsRoutes.isStillFilled(ask(1961, 1963), served: asked))
        #expect(try await !isRanked(notAsked))

        try writer.execute("INSERT INTO person_rollup SELECT * FROM people_kept")
        try writer.execute("DROP TABLE people_kept")
        for served in [asked, notAsked] {
            #expect(try await !served.persons.topPeopleByMentions(inYearRange: 1961...1963, limit: 1).isEmpty)
            #expect(try await !isRanked(served))
            #expect(try await PersonAnalyticsRoutes.isStillFilled(ask(1961, 1963), served: served))
        }
        #expect(try await !PersonAnalyticsRoutes.isStillFilled(ask(1861, 1870), served: notAsked))
        let again = try opened()
        #expect(try await isRanked(again))
        #expect(try await !PersonAnalyticsRoutes.isStillFilled(ask(1861, 1870), served: again))
        withExtendedLifetime((asked, notAsked, again)) {}
    }

    /// A Standalone server with no index says that one is on its way while it writes its first (S38a), and not while it waits
    /// for volumes to index.
    @Test func theFirstIndexIsOnItsWayWhileItsFirstVolumeIsIndexed() async throws {
        let fixture = try await Fixture(volumes: ["frus1894Nicaragua"])
        defer { withExtendedLifetime(fixture) {} }
        let gate = JobGate()
        await fixture.indexer.setWriterOpenedTestHook { _ in await gate.wait() }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let waiting = try problem(try await owner.get("/api/v1/people"), .serviceUnavailable)
            #expect(waiting.code == "INDEX_NOT_READY" && waiting.preparing == false, "\(waiting.detail)")
            #expect(waiting.detail.contains("a FRUS Explorer research export into /data/import"), "\(waiting.detail)")
            #expect(try await owner.send(.post, Self.index, #"{"volumeIds":["frus1894Nicaragua"]}"#).status == .accepted)
            await gate.untilReached()
            let writing = try problem(try await owner.get("/api/v1/people"), .serviceUnavailable)
            gate.open()
            #expect(writing.code == "INDEX_NOT_READY" && writing.preparing == true, "\(writing.detail)")
            // The step INSTALL gives a new server until its first volume is indexed, and what is under way.
            #expect(writing.detail == "No index is being served yet (waiting_for_export): "
                + "The library's first volume is being indexed, and search answers once it is stored")
            await fixture.users.jobs.waitUntilIdle()
            #expect(try await owner.get("/api/v1/people").status == .ok)
            #expect(await !fixture.users.server.state.isPreparingIndex)
        }
    }

    /// A cancel asked for while a volume's pass runs stops it once its documents are stored (S21a's stop):
    /// the job ends cancelled, the volume is listed stopped with where it was, the index holds its
    /// documents and no record that its pass finished, and the next indexing finishes it.
    @Test func aCancelWithinAVolumeStopsItOnceItsDocumentsAreStored() async throws {
        let fixture = try await Fixture(volumes: ["frus1894Nicaragua"])
        defer { withExtendedLifetime(fixture) {} }
        let jobs = fixture.users.jobs
        await fixture.indexer.setWriterOpenedTestHook { pipeline in
            await pipeline.setDocumentBatchStoredTestHook { _, _ in
                // The documents are committed: an admin asks the job to stop, and the job's watcher cancels
                // the pass, which the kit then stops at its next check.
                let running = await jobs.jobs().first { $0.state == .running }
                if let running { _ = try? await jobs.cancel(running.id, by: "owner") }
                let deadline = ContinuousClock.now.advanced(by: .seconds(10))
                while !Task.isCancelled, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(10)) }
            }
        }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let job = try decode(AdminJob.self, try await owner.send(.post, Self.index, #"{"volumeIds":["frus1894Nicaragua"]}"#))
            await jobs.waitUntilIdle()
            let ended = try decode(AdminJob.self, try await owner.get("/api/v1/admin/jobs/\(job.id)"))
            #expect(ended.state == "cancelled", "\(ended)")
            #expect(ended.progress == "Indexed 0 of 1 volume before the cancel. frus1894Nicaragua was stopped once its documents were stored, and the next indexing finishes it.",
                    "\(ended.progress ?? "")")
            let listed = try Self.volume(try decode(AdminLibrary.self, try await owner.get(Self.library)), "frus1894Nicaragua")
            #expect(listed.status == "failed" && listed.index?.state == "stopped" && listed.index?.stage == "storingTables", "\(listed)")
            #expect(listed.error == "An admin's cancel stopped its pass once its documents were stored, before its other tables: the next indexing finishes it.")
            let db = try SQLiteConnection(fixture.users.server.files.liveIndex.path, readOnly: true)
            #expect(try db.query("SELECT count(*) FROM document_cache WHERE volume_id = 'frus1894Nicaragua'").first?.first?.integer == 139)
            #expect(try db.query("SELECT count(*) FROM volume_structures WHERE volume_id = 'frus1894Nicaragua'").first?.first?.integer == 0)
            db.close()

            await fixture.indexer.setWriterOpenedTestHook(nil)
            #expect(try await owner.send(.post, Self.index, #"{"volumeIds":["frus1894Nicaragua"]}"#).status == .accepted)
            await jobs.waitUntilIdle()
            let finished = try Self.volume(try decode(AdminLibrary.self, try await owner.get(Self.library)), "frus1894Nicaragua")
            #expect(finished.status == "indexed" && finished.index == nil && finished.error == nil, "\(finished)")
            let again = try SQLiteConnection(fixture.users.server.files.liveIndex.path, readOnly: true)
            defer { again.close() }
            #expect(try again.query("SELECT count(*) FROM volume_structures WHERE volume_id = 'frus1894Nicaragua'").first?.first?.integer == 1)
        }
    }

    /// While a job writes the index, search answers (PLAN's S21e, S21d's follow-up, the second half of the
    /// owner's choice B of 11 November): held inside a volume's pass, once its documents are committed and
    /// before its other tables are stored, a search finds that volume's documents through the live stack,
    /// while the kit names the volume unfinished; the volume indexed before it answers too; `/readyz` is
    /// ready; the reader renders; and once the job ends search answers over all it wrote. A search asked
    /// before the volume's pass keeps its answer, which the stack keeps (`RecentSearches`), until the pass
    /// ends and the index is opened again with the volume, as each volume's end opens it.
    @Test func searchAnswersWhileAJobWritesTheIndex() async throws {
        let fixture = try await Fixture(volumes: ["frus1894Nicaragua", "frus1961-63v06"])
        defer { withExtendedLifetime(fixture) {} }
        let gate = JobGate()
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            #expect(try await owner.send(.post, Self.index, #"{"volumeIds":["frus1894Nicaragua"]}"#).status == .accepted)
            await fixture.users.jobs.waitUntilIdle()
            let before = try decode(SearchResultList.self, try await owner.get("/api/v1/search?keywords=khrushchev"))
            #expect(before.total == 0)

            // The next job, held inside frus1961-63v06's pass, its documents committed and its other tables not.
            await fixture.indexer.setWriterOpenedTestHook { pipeline in
                await pipeline.setDocumentBatchStoredTestHook { volumeId, _ in
                    if volumeId == "frus1961-63v06" { await gate.wait() }
                }
            }
            let job = try decode(AdminJob.self, try await owner.send(.post, Self.index, #"{"volumeIds":["frus1961-63v06"]}"#))
            await gate.untilReached()
            #expect(try decode(AdminJob.self, try await owner.get("/api/v1/admin/jobs/\(job.id)")).state == "running")
            #expect(try decode(SearchResultList.self, try await owner.get("/api/v1/search?keywords=khrushchev")).total == 0,
                    "the answer kept from before the pass")
            let during = try await owner.get("/api/v1/search?keywords=kennedy")
            #expect(during.status == .ok, "\(problemCode(during) ?? "")")
            let found = try decode(SearchResultList.self, during)
            #expect(found.total > 0 && found.items.allSatisfy { $0.volumeId == "frus1961-63v06" }, "\(found.total)")
            #expect(try await fixture.provider.served().pipeline.isStoreUnfinished("frus1961-63v06"), "its pass has not finished")
            // What opening a document reads, over a connection of its own (PLAN's S36b), follows what the job commits too.
            let opened = try decode(DocumentDetail.self, try await owner.get("/api/v1/volumes/frus1961-63v06/documents/d1"))
            #expect(opened.document.inIndex, "the index holds it, where the volume's file alone would answer")
            #expect(try decode(SearchResultList.self, try await owner.get("/api/v1/search?keywords=nicaragua")).total > 0)
            let readyz = try await owner.get("/readyz")
            let readiness = try decode(Readiness.self, readyz)
            #expect(readyz.status == .ok && readiness.step == .ready, "\(readiness.detail)")
            #expect(try await owner.get("/api/v1/volumes/frus1894Nicaragua/documents/d1/html?part=body").status == .ok)
            gate.open()
            await fixture.users.jobs.waitUntilIdle()

            #expect(try decode(AdminJob.self, try await owner.get("/api/v1/admin/jobs/\(job.id)")).state == "succeeded")
            #expect(try decode(SearchResultList.self, try await owner.get("/api/v1/search?keywords=khrushchev")).total > 0,
                    "the answer kept from before the pass goes with the stack the job's end replaced")
            #expect(try decode(SearchResultList.self, try await owner.get("/api/v1/search?keywords=kennedy")).total == found.total)
            #expect(try await !fixture.provider.served().pipeline.isStoreUnfinished("frus1961-63v06"))
            #expect(await fixture.users.server.state.index?.documentsByVolume["frus1961-63v06"] == 123, "the counts follow the job")
            #expect(try decode(Readiness.self, try await owner.get("/readyz")).ready)
        }
    }

    /// Before a job that holds the index to itself writes, as a compaction does (PLAN's S21e), the provider
    /// lets go of its stack and waits until no request holds one, for at most its patience.
    @Test func theProviderWaitsUntilNoRequestHoldsAStack() async throws {
        let fixture = try await Fixture(volumes: ["frus1894Nicaragua"])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let posted = try await owner.send(.post, Self.index, #"{"all":true}"#)
            #expect(posted.status == .accepted)
            await fixture.users.jobs.waitUntilIdle()
        }
        let state = fixture.users.server.state
        do {
            // A computation kept beside a search holds the stack's pipeline past the stack's last request.
            let held = try await fixture.provider.served().pipeline
            await state.beginIndexWrite("A compaction holds the index")
            #expect(await !fixture.provider.letGoOfStacks(patience: .milliseconds(300)), "a computation holds the pipeline")
            await #expect(throws: APIProblem.self) { try await fixture.provider.served() }
            #expect(try await fixture.provider.servedIfReady() == nil)
            withExtendedLifetime(held) {}
        }
        #expect(await fixture.provider.letGoOfStacks(patience: .seconds(5)), "the request's stack was released")
        await state.endIndexWrite()
        #expect(try await fixture.provider.servedIfReady() != nil)
    }

    /// An Import server indexes nothing.
    @Test func anImportServerIndexesNothing() async throws {
        let fixture = try await Fixture(mode: .import)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let refused = try await owner.send(.post, Self.index, #"{"all":true}"#)
            #expect(problemCode(refused) == "LIBRARY_NOT_AVAILABLE")
            let listed = try decode(AdminLibrary.self, try await owner.get(Self.library))
            #expect(listed.indexing == .init(active: false, volume: nil))
        }
    }
}
