// Series Maps' routes (PLAN's S34d, S34e), over the bundled files and a server with no index: what each refuses, in the
// API's words; the series maps refused, every Timeline and Cross-References answer alike, with what a reader can do and
// then the reason, when one of the four files is missing, was made for another map or cannot be read, while the headers'
// lines, which count nothing, stand, and a president's term scopes the map by its volumes, whole, as the app's falls
// back; and the strips' counts and the graph's bytes revalidated by their own bytes. Every answer's agreement with the
// kit over the bundled files is `SeriesMapsParityTests`'.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct SeriesMapsRouteTests {
    @Test func eachRouteRefusesWhatItCannotRead() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            for (uri, expected, code) in [
                ("/api/v1/semantic/series?lens=era", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/timeline?zoom=2", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/timeline?lens=administration", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline?administration=nobody", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/counts?subseries=1961-63&volume=frus1961-63v06", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?day=21%20January%201961", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?day=1961-01-21&step=sideways", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?day=1961-01-21&step=next&steps=0", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?day=1961-01-21&step=next&steps=1001", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?day=1961-01-21&steps=2", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?day=1961-01-21&lens=era", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?decade=1965&column=0&reach=0", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?decade=1850&column=0&reach=0", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?decade=1960&column=3653&reach=0", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/day?decade=1960&column=0&reach=-1", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/export?timeZone=Mars%2FOlympus", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/timeline/plate?zoom=1", 400, "UNKNOWN_PARAMETER"),
                // The Cross-References: their answers take the scope, and only their exports the lens.
                ("/api/v1/semantic/series/graph?lens=era", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/graph/points?x=1", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/graph/links?volume=frus1961-63v06", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/graph/scope", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/frame?lens=era", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=0&width=900&height=600&rows=&lines=&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=7&lines=1,2,3&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=7&lines=1,2,3,-4&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=a&lines=1,2,3,4&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=07&lines=1,2,3,4&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=&lines=&key=1,2,3", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=1,2,3,4,5,6,7,8,9,10,11&lines=&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=&lines=\(Array(repeating: "1", count: 41).joined(separator: ","))&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=&lines=&key=1,2,3,4,5", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=99999&height=600&rows=&lines=&key=1,2,3,4", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=&lines=&key=1,2,3,4&lens=era", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/graph/pick?x=0&y=0", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/pick?x=0&y=0&tolerance=-1", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/card", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/card?row=first", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/card?row=1&volume=frus1961-63v06", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/graph/export?timeZone=Mars%2FOlympus", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/export?lens=administration", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/series/graph/plate?zoom=1", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/series/graph/plate?x=0&y=0&rows=&lines=&key=1,2,3,4", 400, "INVALID_PARAMETER"),
            ] {
                let (answered, named) = try await SemanticMapReadingRouteTests.status(client, uri)
                #expect(answered == expected && named == code, "\(uri) answered \(answered) \(named)")
            }
            // A click that finds no day in its reach finds none, and a day with no document is shown with none.
            let missed = try decode(SeriesDayAnswer.self, try await client.execute(
                uri: "/api/v1/semantic/series/timeline/day?decade=1860&column=0&reach=0", method: .get))
            #expect(missed.day == nil && missed.inScope.isEmpty && missed.others.isEmpty)
        }
    }

    /// A folder of the bundled files the map and the series maps read, linked from the repository's, with `change` made
    /// to one of them, or `leaving` one out.
    static func folder(leaving: String? = nil, change: (name: String, edit: (inout Data) throws -> Void)? = nil) throws -> TemporaryDirectory {
        let folder = try TemporaryDirectory()
        let names = ["semantic-vectors-index.json", "semantic-vectors-binary.bin", "semantic-map-index.json", "semantic-map.bin"]
            + SeriesMapFiles.files
        for name in names where name != leaving {
            let source = RepositoryFiles.resources.appendingPathComponent(name)
            let target = folder.url.appendingPathComponent(name)
            if let change, change.name == name {
                var data = try Data(contentsOf: source)
                try change.edit(&data)
                try data.write(to: target)
            } else {
                try FileManager.default.createSymbolicLink(at: target, withDestinationURL: source)
            }
        }
        return folder
    }

    /// The series index with one of its fields set.
    static func index(_ key: String, _ value: Any) -> (name: String, edit: (inout Data) throws -> Void) {
        (SeriesMapFiles.indexFile, { data in
            var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            object[key] = value
            data = try JSONSerialization.data(withJSONObject: object)
        })
    }

    @Test func theSeriesMapsAreRefusedWholeWhenTheirFilesCannotBeRead() async throws {
        let fixture = try await ServerFixture()
        // The map's identity, which the bundled series maps were made for.
        let series = try String(decoding: Data(contentsOf: RepositoryFiles.resources.appendingPathComponent(SeriesMapFiles.indexFile)),
                                as: UTF8.self)
        let identity = try #require(series.firstMatch(of: /"mapLayoutIdentity"\s*:\s*"([^"]+)"/)?.1)
        // The same first words whichever way the files can't be read: what a reader can do is the same.
        let unread = "This server couldn’t read its data for this map. Ask the person who runs it to restart or update it. "
        // A row's two days are 8 bytes, after a header of 64.
        let whole = try Data(contentsOf: RepositoryFiles.resources.appendingPathComponent(SeriesMapFiles.datesFile)).count
        let cases: [(String, TemporaryDirectory, String)] = [
            ("the dates are missing", try Self.folder(leaving: SeriesMapFiles.datesFile),
             unread + "series-dates.bin is not among its data files."),
            ("the index is missing", try Self.folder(leaving: SeriesMapFiles.indexFile),
             unread + "series-maps-index.json is not among its data files."),
            ("the layout is missing", try Self.folder(leaving: SeriesMapFiles.layoutFile),
             unread + "series-layout.bin is not among its data files."),
            ("the links are missing", try Self.folder(leaving: SeriesMapFiles.linksFile),
             unread + "series-links.bin is not among its data files."),
            ("the index was made for another map", try Self.folder(change: Self.index("mapLayoutIdentity", "00000000:2026-01-01:1")),
             unread + "series-maps-index.json was made for the map 00000000, and this server’s is \(identity.prefix(8))."),
            ("the index is another schema", try Self.folder(change: Self.index("schema", 99)),
             unread + "series maps index: schema 99."),
            ("the dates are cut short", try Self.folder(change: (SeriesMapFiles.datesFile, { $0.removeLast(8) })),
             unread + "series-dates.bin should be \(whole) bytes for \((whole - 64) / 8) records, and is \(whole - 8)."),
        ]
        let paths = [
            "/api/v1/semantic/series/timeline", "/api/v1/semantic/series/timeline/counts?lens=era",
            "/api/v1/semantic/series/timeline/day?day=1961-01-21", "/api/v1/semantic/series/timeline/export",
            "/api/v1/semantic/series/timeline/plate?administration=kennedy",
            "/api/v1/semantic/series/graph", "/api/v1/semantic/series/graph/points", "/api/v1/semantic/series/graph/links",
            "/api/v1/semantic/series/graph/scope?administration=kennedy",
            "/api/v1/semantic/series/graph/labels?x=0&y=0&halfExtent=900&width=900&height=600&rows=&lines=&key=1,2,3,4",
            "/api/v1/semantic/series/graph/pick?x=0&y=0&tolerance=10", "/api/v1/semantic/series/graph/card?row=0",
            "/api/v1/semantic/series/graph/frame?volume=frus1961-63v06", "/api/v1/semantic/series/graph/export",
            "/api/v1/semantic/series/graph/plate?x=0&y=0&halfExtent=900&rows=&lines=&key=1,2,3,4",
        ]
        for (what, folder, detail) in cases {
            let router = buildRouter(state: fixture.state, resources: fixture.resources, reader: fixture.reader,
                                     vectors: SemanticVectors(resources: folder.url, shards: folder.url))
            try await Application(router: router).test(.router) { client in
                for path in paths {
                    let body = try problem(try await client.execute(uri: path, method: .get), .serviceUnavailable)
                    #expect(body.code == "SERIES_MAPS_UNAVAILABLE" && body.detail == detail, "\(path) when \(what): \(body.detail)")
                }
                // The headers' lines say what each map draws, and need none of its files.
                let lines = try decode(SeriesMapsAnswer.self, try await client.execute(uri: "/api/v1/semantic/series", method: .get))
                #expect(lines.chronologySource == "Each document is on the day the editors dated it, if that’s a single day from 1860 on.",
                        "\(what)")
                #expect(lines.graphSource == "Each line joins a document to another that it cites, where the citation is a link in the "
                    + "published volume. A citation printed without a link isn’t drawn.", "\(what)")
                // The map is drawn all the same, and a president's term scopes it by its volumes, whole, as before L97.
                #expect(try await client.execute(uri: "/api/v1/semantic/map/regions", method: .get).status == .ok)
                let kennedy = try decode(SemanticMapScopeAnswer.self, try await client.execute(
                    uri: "/api/v1/semantic/map/scope?administration=kennedy", method: .get))
                #expect(kennedy.label == "John F. Kennedy" && kennedy.summary?.contains("In scope: all ") == true
                        && kennedy.summary?.contains(" documents on the map from ") == true
                        && kennedy.summary?.contains(" of the series’ 553 volumes.") == true, "\(what): \(kennedy.summary ?? "")")
            }
        }
    }

    @Test func theStripsCountsRevalidateByTheirBytes() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            let uri = "/api/v1/semantic/series/timeline/counts?lens=era&administration=kennedy"
            let first = try await client.execute(uri: uri, method: .get)
            let tag = try #require(first.headers[.eTag])
            #expect(first.status == .ok && first.headers[.contentType] == "application/octet-stream")
            let timeline = try decode(SeriesTimelineAnswer.self, try await client.execute(
                uri: "/api/v1/semantic/series/timeline?lens=era&administration=kennedy", method: .get))
            #expect(timeline.countsTag == tag, "the Timeline's answer names the counts drawn under it")
            let again = try await client.execute(uri: uri, method: .get, headers: [.ifNoneMatch: tag])
            #expect(again.status == .notModified && again.body.readableBytes == 0)
            // Another lens, another scope: other counts.
            let regions = try await client.execute(uri: "/api/v1/semantic/series/timeline/counts?administration=kennedy", method: .get)
            let whole = try await client.execute(uri: "/api/v1/semantic/series/timeline/counts?lens=era", method: .get)
            #expect(Set([tag, regions.headers[.eTag], whole.headers[.eTag]]).count == 3)
        }
    }

    @Test func theGraphsBytesRevalidateByTheirTags() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            var tags: [String] = []
            for uri in ["/api/v1/semantic/series/graph/points", "/api/v1/semantic/series/graph/links",
                        "/api/v1/semantic/series/graph/scope?administration=kennedy", "/api/v1/semantic/series/graph/scope?volume=frus1961-63v06"] {
                let first = try await client.execute(uri: uri, method: .get)
                let tag = try #require(first.headers[.eTag], "\(uri) names its bytes")
                #expect(first.status == .ok && first.headers[.contentType] == "application/octet-stream" && first.body.readableBytes > 0)
                let again = try await client.execute(uri: uri, method: .get, headers: [.ifNoneMatch: tag])
                #expect(again.status == .notModified && again.body.readableBytes == 0, "\(uri)")
                tags.append(tag)
            }
            #expect(Set(tags).count == 4)
            // The graph's answer names the ghost and the links' states drawn under its scope.
            let graph = try decode(SeriesGraphAnswer.self, try await client.execute(
                uri: "/api/v1/semantic/series/graph?administration=kennedy", method: .get))
            #expect(graph.isScoped && graph.scopeTag == tags[2])
            let whole = try decode(SeriesGraphAnswer.self, try await client.execute(uri: "/api/v1/semantic/series/graph", method: .get))
            #expect(!whole.isScoped && whole.scopeTag == nil && whole.mostCited.count == 10)
        }
    }
}
