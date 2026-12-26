// Browse's clusters' routes (PLAN's S28d), over the bundled files: what each refuses, in the API's words; a server with no
// index, whose clusters list their documents and open none; the map's refusals in the clusters' words; and Save as
// Working Corpus, the user's, with the kit's capture at the app's 15,000, its name in the reader's time zone, and its
// refusals. Every answer's agreement with the kit over the fixture index is `ClustersParityTests`'.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import SemanticVectorsKit
import Testing

@testable import FRUSLightAPI

@Suite struct ClustersRouteTests {
    /// The bundled map's layout identity and regions, as the kit reads them.
    static func mapIndex() throws -> SemanticMapArtifacts.MapIndex {
        try JSONDecoder().decode(SemanticMapArtifacts.MapIndex.self,
                                 from: Data(contentsOf: RepositoryFiles.resources.appendingPathComponent("semantic-map-index.json")))
    }

    @Test func eachRouteRefusesWhatItCannotRead() async throws {
        let fixture = try await ServerFixture()
        let index = try Self.mapIndex()
        try await fixture.app.test(.router) { client in
            for (uri, expected, code) in [
                ("/api/v1/clusters?shown=500", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/clusters/twelve", 404, "CLUSTER_NOT_FOUND"),
                ("/api/v1/clusters/012", 404, "CLUSTER_NOT_FOUND"),
                ("/api/v1/clusters/-3", 404, "CLUSTER_NOT_FOUND"),
                ("/api/v1/clusters/140", 404, "CLUSTER_NOT_FOUND"),
                ("/api/v1/clusters/65535", 404, "CLUSTER_NOT_FOUND"),
                ("/api/v1/clusters/3?layout=00000000:2026-01-01:1", 409, "LAYOUT_CHANGED"),
                ("/api/v1/clusters/3?shown=0", 400, "INVALID_PARAMETER"),
                ("/api/v1/clusters/3?shown=five", 400, "INVALID_PARAMETER"),
                ("/api/v1/clusters/3?shown=500&shown=1000", 400, "INVALID_PARAMETER"),
                ("/api/v1/clusters/3?shown=500&after=500", 400, "INVALID_PARAMETER"),
                ("/api/v1/clusters/122?shown=500&after=300", 400, "INVALID_PARAMETER"),
                // A page lists at most 500 members past those listed before, as "Show more" adds them.
                ("/api/v1/clusters/3?shown=501", 400, "INVALID_PARAMETER"),
                ("/api/v1/clusters/3?shown=37899", 400, "INVALID_PARAMETER"),
                ("/api/v1/clusters/3?shown=1001&after=500", 400, "INVALID_PARAMETER"),
                ("/api/v1/clusters/3?page=2", 400, "UNKNOWN_PARAMETER"),
            ] {
                let (answered, named) = try await SemanticMapReadingRouteTests.status(client, uri)
                #expect(answered == expected && named == code, "\(uri) answered \(answered) \(named)")
            }
            // Every region of the layout answers; its id alone, or with its own layout.
            let (answered, _) = try await SemanticMapReadingRouteTests.status(client, "/api/v1/clusters/3?layout=\(index.layoutIdentity)")
            #expect(answered == 200)
            // Save as Working Corpus is a route of a server that keeps user data alone.
            let save = try await client.execute(uri: "/api/v1/me/working-corpora/cluster", method: .post,
                                                headers: [.contentType: "application/json"], body: ByteBuffer(string: #"{"cluster":3}"#))
            #expect(save.status == .notFound)
        }
    }

    @Test func withNoIndexServedARegionListsItsDocumentsAndOpensNone() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            let index = try decode(ClustersIndex.self, try await client.execute(uri: "/api/v1/clusters", method: .get))
            #expect(index.clusters.count == 140 && index.clusters.first?.id == 3)
            let page = try decode(ClusterDocuments.self, try await client.execute(uri: "/api/v1/clusters/115", method: .get))
            #expect(page.total == 10_914 && page.shown == 500 && page.after == 0 && page.coverage == nil && page.indexedVolumes == nil)
            #expect(page.sections.reduce(0) { $0 + $1.documents.count } == 500)
            #expect(page.sections.allSatisfy { !$0.indexed && $0.documents.allSatisfy { $0.displayTitle == nil && $0.dateISO == nil } })
            #expect(page.sections.allSatisfy { $0.title != nil }, "every volume the map places is in the catalogue")
            // It holds fewer than a corpus's 15,000, so a save of it stops nowhere; "nanking shanghai chinese" has 37,899, the
            // first 15,000 of which end in 1933's third volume.
            #expect(page.stopsIn == nil)
            let largest = try decode(ClusterDocuments.self, try await client.execute(uri: "/api/v1/clusters/3?shown=1", method: .get))
            #expect(largest.total == 37_899 && largest.stopsIn == "FRUS, 1933, vol. III", "\(largest.stopsIn ?? "none")")
            // The next page gives the sections it changed: the volume the boundary split, whole, and the volumes after it.
            let next = try decode(ClusterDocuments.self, try await client.execute(uri: "/api/v1/clusters/115?shown=1000&after=500", method: .get))
            #expect(next.shown == 1_000 && next.after == 500)
            // The 501st member's volume, from a page of it alone.
            let one = try decode(ClusterDocuments.self, try await client.execute(uri: "/api/v1/clusters/115?shown=501&after=500", method: .get))
            let split = try #require(one.sections.first?.volumeId)
            #expect(one.sections.count == 1)
            let boundary = try #require(page.sections.last)
            if split == boundary.volumeId {
                #expect(next.sections.first?.volumeId == split, "the volume the boundary split comes first, whole")
                #expect((next.sections.first?.documents.count ?? 0) > boundary.documents.count)
            } else {
                #expect(!next.sections.contains { $0.volumeId == boundary.volumeId }, "a volume the first page ended is not given again")
            }
            #expect(Set(next.sections.map(\.volumeId)).intersection(page.sections.dropLast().map(\.volumeId)).isEmpty)
            // Asked past its members, a page lists them all.
            let whole = try decode(ClusterDocuments.self, try await client.execute(uri: "/api/v1/clusters/122?shown=500", method: .get))
            #expect(whole.shown == 254 && whole.total == 254)
        }
    }

    /// The documents of one day in a volume are in their number's order, as the app's other lists put them (L178), and not in
    /// their ids', where d10 is before d9: here in a volume no index dates, whose documents all sort by its first day of
    /// coverage.
    @Test func aDaysDocumentsAreInTheirNumbersOrder() async throws {
        let resources = try TestResources.value()
        let keys = ["d10", "d9", "d1", "d100", "d2"].map { "frus1961-63v06/\($0)" } + ["frus1894Nicaragua/d11", "frus1894Nicaragua/d3", "nothing"]
        let sections = try await ClustersRoutes.sections(of: keys, onlyVolumes: nil, served: nil, resources: resources)
        #expect(sections.map(\.volumeId) == ["frus1894Nicaragua", "frus1961-63v06"])
        #expect(sections.map { $0.documents.map(\.documentId) } == [["d3", "d11"], ["d1", "d2", "d9", "d10", "d100"]])
    }

    /// One sentence for the map's files however they can't be read, in the clusters' words, and after it the file and the
    /// reason, for the person who runs the server.
    @Test func theMapsRefusalIsSaidInTheClustersWords() {
        let unread = "This server couldn’t read its data on semantic clusters. Ask the person who runs it to restart or update it."
        let mismatch = ClustersRoutes.refusal(SemanticMapFiles.refusal(.provenanceMismatch(expected: "a", found: "b"), file: "semantic-map-index.json"))
        #expect(mismatch.status == .serviceUnavailable && mismatch.code == "CLUSTERS_UNAVAILABLE")
        #expect(mismatch.detail == unread + " semantic-map-index.json was made from the vectors b, and this server’s are a.")
        let missing = ClustersRoutes.refusal(SemanticMapFiles.refusal(.noArtifact, file: "semantic-map.bin"))
        #expect(missing.code == "CLUSTERS_UNAVAILABLE")
        #expect(missing.detail == unread + " semantic-map.bin is not among its data files.")
        let other = APIProblem(.notFound, code: "VOLUME_NOT_FOUND", detail: "No.")
        #expect(ClustersRoutes.refusal(other) == other, "a problem that is not the map's is its own")
    }

    @Test func savingARegionKeepsTheKitsCaptureForItsUser() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let map = try Self.mapIndex()
        let layout = map.layoutIdentity
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            func save(_ fields: [String: Any]) async throws -> TestResponse {
                try await owner.send(.post, "/api/v1/me/working-corpora/cluster",
                                     String(decoding: try JSONSerialization.data(withJSONObject: fields), as: UTF8.self))
            }
            let response = try await save(["cluster": 115, "layout": layout])
            #expect(response.status == .created, "\(String(buffer: response.body))")
            let corpus = try decode(WorkingCorpus.self, response)
            #expect(response.headers[.location] == "/api/v1/me/working-corpora/\(corpus.id)")
            // The kit's capture of "edc nato nuclear": all 10,914 of its documents, named by the map's rule in UTC, no time
            // zone named, and described as a browse.
            let stamp = SemanticMapCapture.stamp(for: UserDataFixture.now, locale: Locale(identifier: "en_US"),
                                                 timeZone: try #require(TimeZone(identifier: "UTC")))
            #expect(corpus.name == SemanticMapCapture.corpusName(regionNames: ["edc nato nuclear"], stamp: stamp))
            #expect(corpus.documentCount == 10_914 && corpus.totalMatchCountAtCapture == 10_914 && corpus.wasTruncatedAtCapture == false)
            #expect(corpus.sourceDescription == "Semantic cluster, browsed" && corpus.sourceQuery == nil)
            #expect(corpus.indexedVolumeCountAtCapture == 2 && corpus.capturedAt == UserStoreDate.text(UserDataFixture.now))
            let listed = try decode(WorkingCorpusList.self, try await owner.get("/api/v1/me/working-corpora"))
            #expect(listed.items.map(\.id) == [corpus.id])
            // In the reader's time zone, when the browser names it.
            let york = try decode(WorkingCorpus.self, try await save(["cluster": 122, "layout": layout, "timeZone": "America/New_York"]))
            #expect(york.name == SemanticMapCapture.corpusName(
                regionNames: [try #require(map.clusters.first { $0.id == 122 }).terms.prefix(3).joined(separator: " ")],
                stamp: SemanticMapCapture.stamp(for: UserDataFixture.now, locale: Locale(identifier: "en_US"),
                                                timeZone: try #require(TimeZone(identifier: "America/New_York")))))
            #expect(york.documentCount == 254 && york.wasTruncatedAtCapture == false && york.totalMatchCountAtCapture == 254)
            // One of more documents than a corpus holds keeps the first 15,000 of them, in order by volume.
            let largest = try decode(WorkingCorpus.self, try await save(["cluster": 3, "layout": layout]))
            #expect(largest.documentCount == 15_000 && largest.wasTruncatedAtCapture == true && largest.totalMatchCountAtCapture == 37_899)

            for (fields, status, code) in [
                (["cluster": 115, "layout": "00000000:2026-01-01:1"] as [String: Any], 409, "LAYOUT_CHANGED"),
                (["cluster": 999], 404, "CLUSTER_NOT_FOUND"),
                (["cluster": 115, "timeZone": "Mars/Olympus"], 400, "INVALID_FIELD"),
                (["cluster": 115, "name": "Mine"], 400, "UNKNOWN_FIELD"),
                (["layout": layout], 400, "INVALID_FIELD"),
            ] {
                let refused = try await save(fields)
                #expect(Int(refused.status.code) == status && problemCode(refused) == code, "\(fields) answered \(refused.status.code) \(problemCode(refused) ?? "")")
            }
            let unsigned = try await owner.send(.post, "/api/v1/me/working-corpora/cluster", #"{"cluster":115}"#, token: "stale")
            #expect(unsigned.status == .forbidden && problemCode(unsigned) == "CSRF_TOKEN_INVALID")
            #expect(try decode(WorkingCorpusList.self, try await owner.get("/api/v1/me/working-corpora")).total == 3, "nothing refused was kept")
        }
        // A server that keeps no user data saves nothing.
        let off = try await UserDataFixture(userData: false)
        defer { withExtendedLifetime(off) {} }
        try await off.app.test(.router) { client in
            let refused = try await Browser(client: client).send(.post, "/api/v1/me/working-corpora/cluster", #"{"cluster":115}"#)
            #expect(refused.status == .forbidden && problemCode(refused) == "USER_DATA_OFF")
        }
    }
}
