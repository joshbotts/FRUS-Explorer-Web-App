// Checks 3 and 4 through the API, on the real Import path: the kit's fixture index, dropped into the
// server's drop zone as the owner drops an export, is imported, checked and installed, and opened
// read-only; then every parity query is searched and compiled over HTTP, and every golden row read
// as a page.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSLightAPI

/// A server with the fixture volumes' TEI mounted, serving the kit's fixture index once it has
/// imported it from the drop zone. The index is the shared fixture index's rollback-journal copy,
/// unstamped, which Import mode accepts because every document is at the index version it serves.
enum ServedFixture {
    static let resources = Repository.layout.upstream.appendingPathComponent(ParityIndex.resourcesPath)

    static func run<T: Sendable>(_ body: @escaping @Sendable (any TestClientProtocol, DataDirectory) async throws -> T) async throws -> T {
        try await run(index: try await FixtureIndex.value().copy, volumes: ParityFixtures.volumes, body)
    }

    /// The same with another index the kit built, in rollback-journal mode, and the volumes named
    /// mounted from the repository's fixtures, with the fixture volumes' shards (`fixtures/semantic`) where the
    /// image holds every volume's, or the folder `shards` names (PLAN's S26d); and the encoder's settings `encoder`
    /// names, the stand-in's, where a test searches by meaning (PLAN's S27d), whose child stops with the server's services;
    /// and the ceiling a keyword list held for a layer is fetched under, which a test lowers to cut the fixtures (S27e).
    static func run<T: Sendable>(index copy: URL, volumes: [String], shards: URL = RepositoryFiles.semanticShards,
                                 encoder: EncoderSettings? = nil, searchCeiling: Int = SearchRequest.retainedLimit,
                                 _ body: @escaping @Sendable (any TestClientProtocol, DataDirectory) async throws -> T) async throws -> T {
        let directory = try TemporaryDirectory()
        defer { withExtendedLifetime(directory) {} }
        let files = DataDirectory(root: directory.url.appendingPathComponent("data"))
        try RepositoryFiles.mountTEI(volumes, at: files.volumesDirectory)
        // The language family's folder, the repository's, which the image's path stands for (PLAN's S29f: Distinctive and
        // Collocates rank against its references, and the corpus's, a subseries' and a volume's clouds are its lists).
        let app = try await buildApplication(configuration: ServerConfiguration(
            dataDirectory: files.root, importPollInterval: .milliseconds(50), resourcesDirectory: resources,
            languageDirectory: RepositoryFiles.language, semanticShards: shards),
            encoder: encoder, searchCeiling: searchCeiling)
        return try await app.test(.router) { client in
            // Staged outside the drop zone and moved in whole, as `docker compose cp` delivers a
            // file; the import removes what it installs, so it must not be the shared copy.
            let staged = directory.url.appendingPathComponent("staged.sqlite")
            try FileManager.default.copyItem(at: copy, to: staged)
            try FileManager.default.moveItem(at: staged, to: files.importDirectory.appendingPathComponent("fixtures.sqlite"))
            var readiness = ""
            for _ in 0..<2_400 {
                let response = try await client.execute(uri: "/readyz", method: .get)
                if response.status == .ok { return try await body(client, files) }
                readiness = String(buffer: response.body)
                try await Task.sleep(for: .milliseconds(50))
            }
            throw APIParityError("the import did not finish: \(readiness)")
        }
    }

    static func decode<T: Decodable>(_ type: T.Type, _ response: TestResponse) throws -> T {
        try JSONDecoder().decode(type, from: Data(buffer: response.body))
    }
}

/// An HTTP answer the test did not expect, or the kit's refusal carried by a problem, named as the
/// kit names it so a record holds the same error as the golden file.
struct APIParityError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

/// The live index's file: its SHA-256, the names in its folder, and header bytes 18 and 19.
struct ServedFile: Equatable {
    let sha256: String
    let names: [String]
    let versions: [UInt8]

    init(_ files: DataDirectory) throws {
        let data = try Data(contentsOf: files.liveIndex)
        sha256 = ParityFormat.Digest.sha256(data)
        names = try FileManager.default.contentsOfDirectory(atPath: files.liveIndex.deletingLastPathComponent().path).sorted()
        versions = [data[18], data[19]]
    }
}

@Suite struct ServedAPIParityTests {
    static let coverage = Coverage(indexedVolumes: 3, indexedDocuments: 393, manifestVolumes: 553, indexVersion: IndexCompatibility.supportedIndexVersion)

    /// One page of a parity query's search, or the kit's refusal as an error.
    static func search(_ client: any TestClientProtocol, _ query: ParityQuery, limit: Int, offset: Int) async throws -> SearchResultList {
        let response = try await client.execute(uri: "/api/v1/search?\(APIParity.formEncode(query, limit: limit, offset: offset))", method: .get)
        if response.status == .badRequest, let refusal = try? ServedFixture.decode(APIProblem.Body.self, response).searchError {
            throw APIParityError(refusal)
        }
        guard response.status == .ok else { throw APIParityError("\(query.id): \(response.status.code) \(String(buffer: response.body))") }
        return try ServedFixture.decode(SearchResultList.self, response)
    }

    /// Check 3 through the API. Every query's count, first 50 results and tie tail, read over
    /// HTTP through ResultsLoop as the golden tool reads them, pass against the golden results, and
    /// are exactly what the kit gives in process, score bits and tie order included. Every query
    /// compiles over HTTP as the golden expressions say. The import installed the index as
    /// `frus.db` alone, in rollback-journal mode, and the searches leave it byte for byte as it was.
    /// While the golden results wait for the owner's export, the test still checks what needs none:
    /// the records against the kit's own, the expressions, and the live index.
    ///
    /// Since S17d each search is the server's single user's, whose half the kit reads from the user
    /// store attached to the index (`SearchUserSource.attachedStore(userId:)`), where the kit in process
    /// reads the index's own: after the queries, a note the user writes is found by the next search,
    /// which shows they ran through the store.
    @Test func checkThreePassesThroughTheAPI() async throws {
        let queries = try QueryList.load(Repository.layout.queries)
        let (status, records, inspections, anomalies, before, after, live, attached) = try await ServedFixture.run { client, files in
            let status = try ServedFixture.decode(ServerStatus.self, try await client.execute(uri: "/api/v1/status", method: .get))
            let before = try ServedFile(files)
            var records: [ResultRecord] = []
            var anomalies: [String] = []
            for query in queries {
                var first: SearchResultList?
                func page(_ limit: Int, _ offset: Int) async throws -> SearchResultList {
                    if offset == 0, let first, first.limit == limit { return first }
                    let list = try await Self.search(client, query, limit: limit, offset: offset)
                    if list.countBasis != "exact" || list.coverage != Self.coverage || list.limit != limit || list.offset != offset {
                        anomalies.append("\(query.id) at \(offset): \(list.countBasis), \(list.coverage), \(list.limit)/\(list.offset)")
                    }
                    if let first, first.total != list.total { anomalies.append("\(query.id): total \(first.total), then \(list.total)") }
                    return list
                }
                records.append(await ResultsLoop.record(
                    id: query.id,
                    count: {
                        let list = try await page(ResultsLoop.limit, 0)
                        first = list
                        return list.total
                    },
                    page: { limit, offset in
                        try await page(limit, offset).items.map { SearchHit(volume: $0.volumeId, document: $0.documentId, score: $0.bm25Score) }
                    }))
            }
            struct Inspected: Decodable { let parse: ParseRecord; let search: SearchExpressionRecord }
            var inspections: [ExpressionRecord] = []
            for query in queries {
                let response = try await client.execute(uri: "/api/v1/search/inspect?\(APIParity.formEncode(query))", method: .get)
                guard response.status == .ok else { throw APIParityError("\(query.id): inspect answered \(response.status.code)") }
                let inspected = try ServedFixture.decode(Inspected.self, response)
                inspections.append(ExpressionRecord(id: query.id, parse: inspected.parse, search: inspected.search))
            }
            // frus-parity's results --api reads the same records through LiveAPI, as S10 read them from
            // a Compose install.
            let live = await LiveAPI.results(queries) { path in
                let response = try await client.execute(uri: path, method: .get)
                return (Int(response.status.code), Data(response.body.readableBytesView))
            }
            let after = try ServedFile(files)
            return (status, records, inspections, anomalies, before, after, live, try await Self.searchesReadTheUsersStore(client))
        }

        #expect(status.index?.documents == 393 && status.index?.volumes == 3 && status.index?.exportedAt == nil)
        #expect(status.lastImport?.outcome == .installed)
        #expect(before.names == ["frus.db"] && before.versions == [1, 1])
        #expect(after == before, "the searches changed the live index or its folder")
        #expect(attached, "the searches did not read the single user's store")
        #expect(anomalies.isEmpty, "\(anomalies.joined(separator: "\n"))")
        #expect(live.records == records && live.anomalies.isEmpty, "LiveAPI.results reads other records: \(live.anomalies)")

        // Against the kit in process: nothing between the kit and the client changes a record.
        let inProcess = try await FixtureIndex.results()
        let differing = zip(records, inProcess).filter { $0 != $1 }.map(\.0.id)
        #expect(records.count == inProcess.count && differing.isEmpty, "\(differing.count) records differ from the kit's: \(differing.joined(separator: ", "))")

        // The expressions, every query in its own scope.
        let expressions = try SearchRunTests.expressionsGolden()
        let mismatches = ParseParity.recordMismatches(queries: queries, golden: expressions, linux: inspections)
        #expect(mismatches.isEmpty, "\(mismatches.count) differ:\n\(mismatches.map(\.description).joined(separator: "\n"))")
        let refused = inspections.filter { $0.search.error != nil }.count
        // 43 until the app's 1.1.1, whose kit searches for the words of q460 and q461 (index version 81's search text).
        #expect(refused == 41 && records.filter { $0.error != nil }.count == 41)

        // Against the golden results, as check 3 compares them: order, apart from exact Mac ties.
        switch try GoldenValidation.load(.results, as: ResultsGolden.self, layout: Repository.layout) {
        case .present(let golden, let stale):
            #expect(stale.isEmpty, "\(stale.joined(separator: "\n"))")
            var provenance = golden.provenance
            provenance.tool = "FRUSParityTests (Linux, through the API)"
            let report = SearchParity.compare(golden: golden, candidate: ResultsGolden(provenance: provenance, queries: records))
            #expect(report.passes, "\(report.differences.map(\.description).joined(separator: "\n"))")
            #expect(report.queryCount == queries.count)
            if report.passes, mismatches.isEmpty, differing.isEmpty {
                print("check 3 through the API: \(report.queryCount) queries, \(report.identical.count) identical and \(report.permuted.count) reordered only within Mac tie groups, every record the kit's own, each searched with the user's store attached; \(queries.count) compiled as the golden file says, \(refused) refused; the live index unchanged")
            }
        case .pending(let reason):
            print("\(GoldenFile.results.rawValue) is pending: it waits for \(reason)")
        }
    }

    /// Whether the server's searches read its single user's store: none finds a word no document holds
    /// until the user writes it in a note, and then the next one does, in the note.
    static func searchesReadTheUsersStore(_ client: any TestClientProtocol) async throws -> Bool {
        func found() async throws -> Int {
            let response = try await client.execute(uri: "/api/v1/search?keywords=zanzibarquux", method: .get)
            return try ServedFixture.decode(SearchResultList.self, response).total
        }
        guard try await found() == 0 else { return false }
        let me = try ServedFixture.decode(Me.self, try await client.execute(uri: "/api/v1/me", method: .get))
        let note = #"{"bodyText": "A zanzibarquux cable", "runs": null, "userTagIds": [], "projectIds": [], "selectedSummaryIds": []}"#
        let written = try await client.execute(
            uri: "/api/v1/me/volumes/frus1961-63v06/documents/d1/notes", method: .post,
            headers: [.origin: "http://localhost:8080", .contentType: "application/json", CSRFTokens.header: me.csrfToken],
            body: ByteBuffer(string: note))
        guard written.status == .created else { throw APIParityError("the note was refused: \(String(buffer: written.body))") }
        return try await found() == 1
    }

    /// Check 4 through the page. Every golden row, read as the page the browser loads, the index and
    /// the tables of contents the reader parses alone among them, holds the
    /// golden fragment between its one `<body>\n` and `\n</body>`, once the 8 figure images, which
    /// the server names by its own address, are named by the app's again; the body alone is the
    /// same; and every page's head is the kit's `ReaderPage.build` head with the host script, at the
    /// Reading Width's default, Standard. The index is served, so the reader applies its
    /// classifications, which for the fixtures are the TEI's.
    @Test func checkFourPassesThroughThePage() async throws {
        let (golden, directory) = try RenderParityTests.currentGolden()
        let rows = golden.rows.map { (volume: $0.volume, document: $0.document) }
        let (pages, bodies, live) = try await ServedFixture.run { client, _ in
            var pages: [(String, String, String)] = []
            var bodies: [String: String] = [:]
            for row in rows {
                let base = "/api/v1/volumes/\(row.volume)/documents/\(row.document)/html"
                let page = try await client.execute(uri: base, method: .get)
                let body = try await client.execute(uri: "\(base)?part=body", method: .get)
                guard page.status == .ok, body.status == .ok else {
                    throw APIParityError("\(row.volume)/\(row.document): \(page.status.code) and \(body.status.code)")
                }
                pages.append((row.volume, row.document, String(buffer: page.body)))
                bodies["\(row.volume)/\(row.document)"] = String(buffer: body.body)
            }
            // frus-parity's render-api reads the bodies through LiveAPI, as S10 read them from a Compose install.
            let live = try await LiveAPI.bodies(rows) { path in
                let response = try await client.execute(uri: path, method: .get)
                return (Int(response.status.code), Data(response.body.readableBytesView))
            }
            return (pages.map { [$0.0, $0.1, $0.2] }, bodies, live)
        }

        let expectedHead = try await ReaderRenderer(layout: Repository.layout)
            .fullParsePass([ParityFixtures.volumes[0]], write: {
                ReaderPage.build(model: $0, measure: ReadingWidth.standard.measure, head: ReaderRoutes.pageHead(under: .root))
            })
            .documents.first?.html?.components(separatedBy: "<body>\n").first
        var heads = Set<String>()
        var mapped: [RenderedDocument] = []
        var replaced: [String: Int] = [:]
        var failures: [String] = []
        let figureBase = "/api/v1/volumes/"
        for page in pages {
            let (volume, document, html) = (page[0], page[1], page[2])
            let parts = html.components(separatedBy: "<body>\n")
            guard parts.count == 2, parts[1].hasSuffix("\n</body>\n</html>"), parts[1].components(separatedBy: "\n</body>").count == 2 else {
                failures.append("\(volume)/\(document): not exactly one body")
                continue
            }
            heads.insert(parts[0])
            let fragment = String(parts[1].dropLast("\n</body>\n</html>".count))
            if bodies["\(volume)/\(document)"] != fragment { failures.append("\(volume)/\(document): part=body is not the page's body") }
            let count = fragment.components(separatedBy: "src=\"\(figureBase)").count - 1
            if count > 0 { replaced["\(volume)/\(document)"] = count }
            let back = fragment.replacing(/src="\/api\/v1\/volumes\/([^\/"]+)\/figures\//) { "src=\"frusexplorer://figure/\($0.1)/" }
            mapped.append(RenderedDocument(volume: volume, document: document, html: back))
        }
        #expect(failures.isEmpty, "\(failures.joined(separator: "\n"))")
        #expect(heads.count == 1 && heads.first == expectedHead, "every page's head is ReaderPage.build's, with the host script")
        #expect(replaced == ["frus1969-76ve09p1/d87": 7, "frus1969-76ve09p1/d116": 1])
        #expect(live.documents == mapped && live.figures == replaced, "LiveAPI.bodies reads other bodies or figures")
        let mismatches = RenderParity.mismatches(mapped, golden: golden, directory: directory)
        #expect(mismatches.isEmpty, "\(mismatches.count) rows differ:\n\(mismatches.map(\.description).joined(separator: "\n"))")
        print("check 4 through the page: \(mapped.count - mismatches.count) of \(golden.rows.count) rows identical, \(replaced.values.reduce(0, +)) figure images in \(replaced.count) rows named by the server; one head for every page")
    }

    /// Each Reading Width through the API is the kit's page at the step's measure (#1665): the first
    /// document of every fixture volume, which holds no figure, in both appearances, is byte for byte
    /// `ReaderPage.build` with the host script at 70, 87 and 120ch.
    @Test func eachReadingWidthIsTheKitsPageAtItsMeasure() async throws {
        let combinations = ReadingWidth.allCases.flatMap { width in ReaderAppearance.allCases.map { (width, $0) } }
        // One parse of each volume; each d1 is written in every combination, apart by a NUL.
        let (pages, _) = try await ReaderRenderer(layout: Repository.layout).fullParsePass(ParityFixtures.volumes, write: { model in
            guard model.documentId == "d1" else { return "" }
            return combinations.map {
                ReaderPage.build(model: model, appearance: $0.1, measure: $0.0.measure, head: ReaderRoutes.pageHead(under: .root))
            }.joined(separator: "\u{0}")
        })
        var expected: [String: String] = [:]
        for page in pages where page.document == "d1" {
            for (combination, html) in zip(combinations, (page.html ?? "").components(separatedBy: "\u{0}")) {
                expected["\(page.volume) \(combination.0.rawValue) \(combination.1.rawValue)"] = html
            }
        }
        let keys = expected.keys.sorted()
        let served = try await ServedFixture.run { client, _ in
            var served: [String: String] = [:]
            for key in keys {
                let parts = key.split(separator: " ").map(String.init)
                let uri = "/api/v1/volumes/\(parts[0])/documents/d1/html?readingWidth=\(parts[1])&colorScheme=\(parts[2])"
                let response = try await client.execute(uri: uri, method: .get)
                guard response.status == .ok else { throw APIParityError("\(key): \(response.status.code)") }
                served[key] = String(buffer: response.body)
            }
            return served
        }
        #expect(keys.count == ParityFixtures.volumes.count * 6)
        for key in keys { #expect(served[key] == expected[key], "\(key) is not the kit's page") }
        print("the Reading Width through the API: \(keys.count) pages, each the kit's at 70, 87 or 120ch")
    }

    /// A section the reader parses alone, which the index leaves out and its reading order holds, is
    /// headed by its parsed head and takes its neighbours from that order, as the app's reader turns its
    /// pages from any entry (`DocumentViewModel.loadAdjacentEntries`): frus1961-63v06's index follows
    /// its last document, which turns to it, and its table of contents sits between two lists the reader
    /// opens as the app's reader turns to them, a subseries' list of volumes and the list of sources, each
    /// headed by its parsed head between its own neighbours, so Previous and Next walk the front matter
    /// through them, as in the app, where they stopped at them before.
    @Test func aSectionReadAloneTakesItsNeighboursFromTheIndexsReadingOrder() async throws {
        let built = try await FixtureIndex.value()
        let volume = "frus1961-63v06"
        let order = try await built.index.pipeline.readingSequence(forVolume: volume).map(\.documentId)
        let indexAt = try #require(order.firstIndex(of: "index"))
        let tocAt = try #require(order.firstIndex(of: "toc"))
        let last = order[indexAt - 1]
        let lists = ["subseriesvols", "sources", "persons"]
        let (index, toc, before, listed) = try await ServedFixture.run { client, _ in
            func detail(_ id: String) async throws -> DocumentDetail {
                try ServedFixture.decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(volume)/documents/\(id)", method: .get))
            }
            var listed: [String: DocumentDetail] = [:]
            for id in lists {
                let page = try await client.execute(uri: "/api/v1/volumes/\(volume)/documents/\(id)/html", method: .get)
                guard page.status == .ok else { throw APIParityError("\(id)'s page: \(page.status.code)") }
                listed[id] = try await detail(id)
            }
            return (try await detail("index"), try await detail("toc"), try await detail(last), listed)
        }
        #expect(index.document.displayTitle == "Index" && !index.document.inIndex && index.teiAvailable)
        #expect(index.previous?.documentId == last && index.previous?.inIndex == true && index.previous?.readable == true)
        #expect(index.next?.documentId == (indexAt + 1 < order.count ? order[indexAt + 1] : nil))
        #expect(before.next?.documentId == "index" && before.next?.inIndex == false && before.next?.readable == true)
        #expect(toc.document.displayTitle == "Contents" && !toc.document.inIndex)
        #expect(toc.previous?.documentId == order[tocAt - 1] && toc.next?.documentId == order[tocAt + 1])
        #expect(toc.previous?.documentId == "subseriesvols" && toc.previous?.readable == true && toc.previous?.inIndex == false)
        #expect(toc.next?.documentId == "sources" && toc.next?.readable == true && toc.next?.inIndex == false)
        for (id, title) in zip(lists, ["List of Kennedy Administration Volumes", "List of Sources", "List of Names"]) {
            let detail = try #require(listed[id], "\(id)")
            let at = try #require(order.firstIndex(of: id), "\(id) is in the reading order")
            #expect(detail.document.displayTitle == title && !detail.document.inIndex && detail.teiAvailable, "\(id)")
            #expect(detail.previous?.documentId == order[at - 1] && detail.next?.documentId == order[at + 1], "\(id)'s neighbours")
            #expect(detail.previous?.readable == true && detail.next?.readable == true, "\(id)'s neighbours open")
        }
        print("a section read alone through the API: \(volume)'s index after \(last), its table of contents between \(order[tocAt - 1]) and \(order[tocAt + 1]), "
              + "and its lists, " + lists.map { id in "\(id) between \(listed[id]?.previous?.documentId ?? "none") and \(listed[id]?.next?.documentId ?? "none")" }.joined(separator: ", "))
    }

    /// A table of contents' link to a chapter, which the app's reader opens on the chapter's id as
    /// everything the chapter holds but its documents, its heading: frus1969-76ve09p1's contents link
    /// each of its five chapters and its compilation, which print nothing of their own, so the index
    /// holds no row of them. The link route says where the link lands, and the reader opens it there,
    /// headed by the chapter's head and with no Previous or Next, since the reading order holds no such
    /// chapter, in the app as here; the page is the kit's parse of the chapter alone.
    @Test func aTableOfContentsLinkOpensAChapterAsItsHeading() async throws {
        let built = try await FixtureIndex.value()
        let volume = "frus1969-76ve09p1"
        let order = try await built.index.pipeline.readingSequence(forVolume: volume).map(\.documentId)
        #expect(!order.contains("ch1") && !order.contains("comp1"), "the reading order holds no chapter that prints only its heading")
        let url = Repository.layout.tei.appendingPathComponent("\(volume).xml")
        let ast = try #require(try await FRUSDocumentParser().parseDocument(documentId: "ch1", volumeURL: url))
        let (link, chapter, page) = try await ServedFixture.run { client, _ in
            // The link as the contents' page writes it, its target `#ch1`.
            let link = try ServedFixture.decode(ReaderLinkTarget.self, try await client.execute(
                uri: ReaderLinkParityTests.uri("frusexplorer://doc/%23ch1", volume: volume, document: "toc"), method: .get))
            let chapter = try ServedFixture.decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(volume)/documents/ch1", method: .get))
            let page = try await client.execute(uri: "/api/v1/volumes/\(volume)/documents/ch1/html?part=body", method: .get)
            return (link, chapter, page)
        }
        #expect(link.kind == "document" && link.destination?.documentId == "ch1" && link.destination?.volumeId == volume)
        #expect(link.inPlace == false && link.volume?.teiAvailable == true)
        #expect(chapter.document.displayTitle == "Algeria, 1973–1976" && !chapter.document.inIndex && chapter.teiAvailable)
        #expect(chapter.previous == nil && chapter.next == nil, "no neighbours, as the app's reader has none for it")
        #expect(page.status == .ok)
        // The volume's persons and terms, from a full parse made here, as the server's lookups are.
        let full = try await FRUSDocumentParser().parseVolumeFull(volumeURL: url)
        let lookups = ReaderLookups(persons: full.persons, terms: full.terms)
        let brokenRefs = try ServerResources.load(from: ServedFixture.resources).brokenRefs
        #expect(String(buffer: page.body) == ReaderService.render(.init(ast: ast, lookups: lookups), volume: volume, classification: nil,
                                                                   part: .body, base: .root, brokenRefs: brokenRefs).html,
                "the chapter's page is the kit's parse of it alone")
        #expect(!full.documents.contains { $0.documentId == "ch1" }, "a full parse gives the chapter no document")
        print("a table of contents' link through the API: \(volume)'s toc opens ch1, \"\(chapter.document.displayTitle)\", with no neighbours")
    }

    /// Browsing through the API: the catalogue's coverage, each fixture volume's documents, reading
    /// order and structure, and a document's neighbours, as the kit's index holds them.
    @Test func browsingThroughTheAPIShowsTheIndex() async throws {
        let (golden, _) = try RenderParityTests.currentGolden()
        let built = try await FixtureIndex.value()
        var sequences: [String: [String]] = [:]
        var structures: [String: [String]] = [:]
        for volume in ParityFixtures.volumes {
            sequences[volume] = try await built.index.pipeline.readingSequence(forVolume: volume).map(\.documentId)
            structures[volume] = try await built.index.pipeline.cachedVolumeStructure(forVolumeId: volume)?.sections.map(\.sectionId)
        }
        let (list, volumes, documents, details, section) = try await ServedFixture.run { client, _ in
            let list = try ServedFixture.decode(VolumeList.self, try await client.execute(uri: "/api/v1/volumes?limit=1000", method: .get))
            // A section of v06's, from the index's structure: its compilation, comp1.
            let section = try ServedFixture.decode(VolumeSectionPage.self,
                                                   try await client.execute(uri: "/api/v1/volumes/frus1961-63v06/sections/comp1", method: .get))
            var volumes: [String: Volume] = [:]
            var documents: [String: DocumentList] = [:]
            var details: [String: DocumentDetail] = [:]
            for volume in ParityFixtures.volumes {
                volumes[volume] = try ServedFixture.decode(Volume.self, try await client.execute(uri: "/api/v1/volumes/\(volume)", method: .get))
                documents[volume] = try ServedFixture.decode(DocumentList.self,
                                                             try await client.execute(uri: "/api/v1/volumes/\(volume)/documents?limit=1000", method: .get))
                details[volume] = try ServedFixture.decode(DocumentDetail.self,
                                                           try await client.execute(uri: "/api/v1/volumes/\(volume)/documents/d1", method: .get))
            }
            return (list, volumes, documents, details, section)
        }
        // The index's structure comes first, with the TEI mounted beside it.
        #expect(section.structureSource == "index" && section.documents.count == 120 && section.documents.allSatisfy(\.inIndex))
        #expect(list.total == 553 && list.coverage == Self.coverage)
        #expect(ParityFixtures.volumes.map { documents[$0]?.total } == [140, 128, 134], "front matter, documents and back matter")
        #expect(Set(list.items.filter(\.indexed).map(\.volumeId)) == Set(ParityFixtures.volumes))
        for volume in ParityFixtures.volumes {
            // The golden rows less the sections the reader parses alone, which the index leaves out. Its
            // reading order holds the leaves among them, as the app's reader turns its pages to them, and
            // none of the compilations and chapters, which only a link opens.
            func ids(_ rows: [String]) -> Set<String> {
                Set(rows.filter { $0.hasPrefix("\(volume)/") }.map { String($0.dropFirst(volume.count + 1)) })
            }
            let alone = ids(RenderParityTests.expectedSectionsReadAlone)
            let containers = ids(RenderParityTests.expectedContainersReadAlone)
            let rows = Set(golden.rows.filter { $0.volume == volume }.map(\.document)).subtracting(alone)
            let order = documents[volume]?.items ?? []
            #expect(alone.subtracting(containers) == Set(order.filter { !$0.inIndex }.map(\.documentId)),
                    "\(volume)'s leaves read alone are its reading order's entries the index does not hold")
            #expect(containers.isDisjoint(with: order.map(\.documentId)), "\(volume)'s reading order holds no container read alone")
            #expect(volumes[volume]?.indexedDocuments == built.index.documents[volume] && volumes[volume]?.teiAvailable == true)
            #expect(volumes[volume]?.structure?.isEmpty == false, "\(volume) has a structure")
            #expect(volumes[volume]?.structureSource == "index", "\(volume)'s structure is the index's")
            #expect(volumes[volume]?.structure?.map(\.sectionId) == structures[volume], "\(volume)'s sections are the index's")
            let listed = documents[volume]?.items ?? []
            #expect(listed.map(\.documentId) == sequences[volume], "\(volume)'s list is the kit's reading order")
            #expect(Set(listed.filter(\.inIndex).map(\.documentId)) == rows, "\(volume)'s documents are the golden rows")
            #expect(documents[volume]?.total == listed.count && listed.count >= rows.count)
            let detail = details[volume]
            #expect(detail?.document.documentId == "d1" && detail?.teiAvailable == true)
            #expect(detail?.canonicalURL == "https://history.state.gov/historicaldocuments/\(volume)/d1")
            if let position = listed.firstIndex(where: { $0.documentId == "d1" }) {
                #expect(detail?.previous?.documentId == (position > 0 ? listed[position - 1].documentId : nil), "\(volume): d1's previous entry")
                #expect(detail?.next?.documentId == (position + 1 < listed.count ? listed[position + 1].documentId : nil), "\(volume): d1's next entry")
            }
        }
        print("browse through the API: 3 volumes of 553 indexed, \(ParityFixtures.volumes.map { "\(documents[$0]?.items.filter(\.inIndex).count ?? 0) of \(documents[$0]?.total ?? 0)" }.joined(separator: ", ")) entries in reading order held by the index")
    }

    /// The page's policy lets the figure handler run by its SHA-256 alone, and that handler is what
    /// the reader's markup holds.
    @Test func thePolicyAllowsExactlyTheFigureHandler() throws {
        let hex = ParityFormat.Digest.sha256(ReaderRoutes.figureErrorHandler)
        var bytes: [UInt8] = []
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            bytes.append(UInt8(hex[index..<next], radix: 16)!)
            index = next
        }
        #expect(ReaderRoutes.figureErrorHandlerHash == "sha256-\(Data(bytes).base64EncodedString())")
        let golden = try String(contentsOf: Repository.layout.golden.appendingPathComponent("render/html/frus1969-76ve09p1/d87.html"), encoding: .utf8)
        #expect(golden.contains("onerror=\"\(ReaderRoutes.figureErrorHandler)\""))
        #expect(golden.components(separatedBy: "onerror=").count - 1 == golden.components(separatedBy: "onerror=\"\(ReaderRoutes.figureErrorHandler)\"").count - 1,
                "every onerror in the reader's markup is the figure handler")
    }
}
