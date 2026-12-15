// The golden files: which are present and which wait, whether the present ones are current and
// whole, and the checks that read them once they land.

import FRUSLightCore
import FRUSLightTestSupport
@testable import FRUSParity
import Foundation
import ParityFormat
import Testing

@Suite struct GoldenTests {
    // MARK: - The committed golden files

    /// Only a file made from the owner's export may wait. One made from the app's source alone is
    /// made in the session that changes what it depends on.
    @Test func committedGoldenFilesAreCurrentAndWhole() throws {
        let report = GoldenValidation.validate(Repository.layout)
        #expect(report.problems.isEmpty, "\(report.problems.joined(separator: "\n"))")
        #expect(report.present.count + report.pending.count == GoldenFile.allCases.count)
        for file in GoldenFile.allCases {
            guard let reason = report.pending[file] else { continue }
            if file.needsExport {
                print("\(file.rawValue) is pending: it waits for \(reason)")
            } else {
                Issue.record(Self.mustNotWait(file))
            }
        }
    }

    static func mustNotWait(_ file: GoldenFile) -> Comment {
        "\(file.rawValue) is made from the app's source alone and must be committed, not pending: run scripts/make-golden"
    }

    @Test func eachPendingFileSaysWhatItWaitsFor() throws {
        let status = try GoldenStatus(directory: Repository.layout.golden)
        for file in GoldenFile.allCases {
            if case .pending(let reason) = status.states[file] {
                #expect(reason.contains("scripts/make-golden"), "\(file.rawValue): \(reason)")
            }
        }
    }

    /// Check 4's golden HTML is whole. It comes from the app's source alone, so it is never
    /// pending. RenderParityTests compares it with FRUSCoreKit's rendering.
    @Test func renderGoldenIsWhole() throws {
        let status = try GoldenStatus(directory: Repository.layout.golden)
        switch status.states[.render] {
        case .present:
            let golden = try GoldenJSON.read(RenderGolden.self, from: status.url(.render))
            let problems = GoldenValidation.renderProblems(golden, directory: status.url(.render).deletingLastPathComponent())
            #expect(problems.isEmpty, "\(problems.joined(separator: "\n"))")
            print("\(GoldenFile.render.rawValue): \(golden.rows.count) rows, each present and matching its manifest row")
        case .pending:
            Issue.record(Self.mustNotWait(.render))
        case nil:
            Issue.record("GoldenStatus has no state for \(GoldenFile.render.rawValue)")
        }
    }

    // MARK: - GoldenStatus

    @Test func statusReadsPresentAndPendingFiles() throws {
        let directory = try TemporaryDirectory()
        try withExtendedLifetime(directory) {
            let golden = directory.url
            try writePending(in: golden, except: .expressions, .indexSummary)
            for file in [GoldenFile.expressions, .indexSummary] {
                try Data("{}".utf8).write(to: golden.appendingPathComponent(file.rawValue))
            }
            let status = try GoldenStatus(directory: golden)
            #expect(status.states[.expressions] == .present)
            #expect(status.states[.indexSummary] == .present)
            #expect(status.states[.render] == .pending("the tests"))
            #expect(status.states[.results] == .pending("the tests"))
        }
    }

    @Test func statusRefusesAFileBothPresentAndPending() throws {
        let directory = try TemporaryDirectory()
        try withExtendedLifetime(directory) {
            try writePending(in: directory.url)
            try Data("{}".utf8).write(to: directory.url.appendingPathComponent(GoldenFile.results.rawValue))
            #expect(throws: GoldenError.malformed("PENDING", "queries.results.json exists but is still listed as pending")) {
                try GoldenStatus(directory: directory.url)
            }
        }
    }

    @Test func statusRefusesAFileNeitherPresentNorPending() throws {
        let directory = try TemporaryDirectory()
        try withExtendedLifetime(directory) {
            try writePending(in: directory.url, except: .render)
            #expect(throws: GoldenError.malformed("PENDING", "render/manifest.json is missing and not listed as pending")) {
                try GoldenStatus(directory: directory.url)
            }
        }
    }

    @Test func statusRefusesAMalformedLine() throws {
        let directory = try TemporaryDirectory()
        try withExtendedLifetime(directory) {
            try Data("render/manifest.json waits\n".utf8).write(to: directory.url.appendingPathComponent(GoldenStatus.pendingFile))
            #expect(throws: GoldenError.self) { try GoldenStatus(directory: directory.url) }
        }
    }

    // MARK: - Integrity of each kind of golden file

    @Test func renderIntegrityFindsEachProblem() throws {
        let directory = try TemporaryDirectory()
        try withExtendedLifetime(directory) {
            let folder = directory.url
            var rows: [RenderRow] = []
            for volume in ParityFixtures.volumes {
                for document in ["d1", "d2"] {
                    let html = "<p class=\"doc\">\(volume) \(document)</p>"
                    let path = folder.appendingPathComponent(RenderGolden.htmlPath(volume: volume, document: document))
                    try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try Data(html.utf8).write(to: path)
                    rows.append(RenderRow(volume: volume, document: document, html: html))
                }
            }
            let golden = RenderGolden(provenance: Self.provenance, configuration: "tests", rows: rows)
            #expect(GoldenValidation.renderProblems(golden, directory: folder) == [])

            var damaged = golden
            damaged.rows[0].bytes += 1
            damaged.rows.append(damaged.rows[1])
            damaged.rows.removeAll { $0.volume == "frus1969-76ve09p1" && $0.document == "d2" }
            damaged.rows.append(RenderRow(volume: "frus1969-76ve09p1", document: "d9", sha256: "", bytes: 0))
            let problems = GoldenValidation.renderProblems(damaged, directory: folder)
            #expect(problems == [
                "render/manifest.json: html/frus1894Nicaragua/d1.html is \(rows[0].bytes) bytes with SHA-256 \(rows[0].sha256.prefix(12)); the manifest says \(rows[0].bytes + 1) bytes, \(rows[0].sha256.prefix(12))",
                "render/manifest.json: frus1894Nicaragua d2 is listed twice",
                "render/manifest.json: html/frus1969-76ve09p1/d9.html is missing",
                "render/manifest.json: html/frus1969-76ve09p1/d2.html is not in the manifest",
                "render/manifest.json: the rows are not grouped by volume in sorted order",
            ])

            var partial = golden
            partial.rows.removeAll { $0.volume == "frus1894Nicaragua" }
            partial.rows.swapAt(0, 2)
            let coverage = GoldenValidation.renderProblems(partial, directory: folder)
            #expect(coverage.contains("render/manifest.json: the rows cover frus1961-63v06, frus1969-76ve09p1, not exactly the fixtures frus1894Nicaragua, frus1961-63v06, frus1969-76ve09p1"))
            #expect(coverage.contains("render/manifest.json: the rows are not grouped by volume in sorted order"))
        }
    }

    @Test func resultsSanityFindsEachProblem() {
        let queries = [ParityQuery(id: "q001", rule: "R01", query: "treaty"), ParityQuery(id: "q002", rule: "R01", query: "canal")]
        let good = ResultRecord(id: "q001", count: 2, top: ["v/d1", "v/d2"], scoreBits: ["bfe0000000000000", "bfd0000000000000"])
        let golden = ResultsGolden(provenance: Self.provenance, queries: [
            good,
            ResultRecord(id: "q001", count: 1, top: ["v/d1"], scoreBits: [], tieTail: ["v/d3"]),
            ResultRecord(id: "q003", count: 0, top: [], scoreBits: []),
        ])
        #expect(GoldenValidation.resultsProblems(golden, queries: queries) == [
            "queries.results.json: q001 has two records",
            "queries.results.json: no record for q002",
            "queries.results.json: records for queries not in the list: q003",
            "queries.results.json: q001 has 0 scores for 1 results",
            "queries.results.json: q001 has 0 scores for 1 tied results after the 50th",
        ])
        #expect(GoldenValidation.resultsProblems(ResultsGolden(provenance: Self.provenance, queries: [good, ResultRecord(id: "q002", count: nil, top: [], scoreBits: [], error: "emptyQuery")]),
                                                 queries: queries).isEmpty)
    }

    @Test func indexSummarySanityNeedsTheFixturesAndPassingChecks() throws {
        let summary = try summarize(ParityExport())
        #expect(GoldenValidation.indexSummaryProblems(summary).isEmpty)

        var export = ParityExport()
        export.volumes = ["frus1961-63v06", "frus1969-76ve09p1"]
        let other = try summarize(export, anyVolumes: true, fullCheckLimit: 0)
        #expect(GoldenValidation.indexSummaryProblems(other) == [
            "index-summary.json: it summarizes frus1961-63v06, frus1969-76ve09p1, not exactly the fixtures",
            "index-summary.json: it was made without the integrity checks",
        ])

        var failing = summary
        failing.gating.checks["frus_documents.docsize_orphans"] = "2"
        #expect(GoldenValidation.indexSummaryProblems(failing) == ["index-summary.json: frus_documents.docsize_orphans: is 2, expected 0"])
    }

    @Test func richTextIntegrityFindsEachProblem() throws {
        let directory = try TemporaryDirectory()
        try withExtendedLifetime(directory) {
            let root = directory.url
            let read = root.appendingPathComponent(RichTextGolden.readFolder)
            try FileManager.default.createDirectory(at: read, withIntermediateDirectories: true)
            for name in ["a", "b"] { try Data("{\\rtf1 \(name)}".utf8).write(to: read.appendingPathComponent("\(name).rtf")) }
            try FileManager.default.createDirectory(at: root.appendingPathComponent("fixtures/rich-text/web"), withIntermediateDirectories: true)
            try GoldenJSON.write(RichTextWebCases(cases: [RichTextWebCase(id: "w1", runs: [RichTextSpan(text: "1")]),
                                                          RichTextWebCase(id: "w2", runs: [RichTextSpan(text: "2")])]),
                                 to: root.appendingPathComponent(RichTextWebCases.path))
            func item(_ id: String, _ kind: RichTextCase.Kind, source: String? = nil, rtf: String? = nil, text: String = "x",
                      rewritten: Bool = true) -> RichTextCase {
                RichTextCase(id: id, kind: kind, source: source, rtf: rtf, text: text, runs: [RichTextSpan(text: text)],
                             paragraphs: [[RichTextSpan(text: text)]],
                             rewritten: rewritten ? RichTextRewrite(rtf: "{\\rtf1 \(text)}", runs: [RichTextSpan(text: text)]) : nil)
            }
            let sources = ["a", "b"].map { "\(RichTextGolden.readFolder)/\($0).rtf" } + ["w1", "w2"].map(RichTextWebCases.rtfPath)
            var provenance = Self.provenance
            for source in sources { provenance.inputs[source] = "recorded" }
            let golden = RichTextGolden(
                provenance: provenance, configuration: "tests", appearance: RichTextGolden.appearance,
                cases: [item("plain", .written, rtf: "{\\rtf1 x}"), item("read-a", .read, source: sources[0]),
                        item("read-b", .read, source: sources[1]), item("web-w1", .web, source: sources[2], rewritten: false),
                        item("web-w2", .web, source: sources[3], rewritten: false)],
                catalogColors: [CatalogColor(name: "textColor", colorHex: nil)], codePages: GoldenRepository.codePages)
            #expect(GoldenValidation.richTextProblems(golden, root: root) == [])

            var damaged = golden
            damaged.appearance = "NSAppearanceNameDarkAqua"
            damaged.cases[1].rtf = "{\\rtf1 x}"
            damaged.cases.swapAt(3, 4)
            var short = item("short-runs", .written, rtf: "{\\rtf1 xy}", text: "x")
            short.text = "xy"
            var split = item("bad-paragraphs", .written, rtf: "{\\rtf1 x}")
            split.paragraphs = []
            damaged.cases += [item("plain", .written, rtf: "{\\rtf1 x}"), item("no-rewrite", .written, rtf: "{\\rtf1 x}", rewritten: false),
                              short, split]
            damaged.provenance.inputs[sources[1]] = nil
            damaged.catalogColors.append(CatalogColor(name: "textColor", colorHex: nil))
            damaged.codePages.removeLast()
            try Data("{\\rtf1 c}".utf8).write(to: read.appendingPathComponent("c.rtf"))
            let file = GoldenFile.richText.rawValue
            #expect(GoldenValidation.richTextProblems(damaged, root: root) == [
                "\(file): it was read under NSAppearanceNameDarkAqua, not NSAppearanceNameAqua",
                "\(file): read-a is a read case with the wrong RTF or source",
                "\(file): read-b reads \(sources[1]), which it does not record",
                "\(file): plain is used twice",
                "\(file): no-rewrite is a written case without the codec's rewrite",
                "\(file): short-runs's runs do not hold its text",
                "\(file): bad-paragraphs's runs, split as CollectionProse splits them, are not its paragraphs",
                "\(file): its read cases are \(sources[0]), \(sources[1]), not the files of \(RichTextGolden.readFolder)",
                "\(file): its web cases are not those of \(RichTextWebCases.path), in order",
                "\(file): its catalog colours are missing or named twice",
                "\(file): its code pages are not those of RichTextCodePages, in order, each with a SHA-256",
            ])
        }
    }

    // MARK: - Required inputs

    /// Each golden file records every input it depends on; without one it could not go stale.
    @Test(arguments: GoldenFile.allCases)
    func eachRequiredInputMustBeRecorded(_ file: GoldenFile) throws {
        let repository = try GoldenRepository()
        try writePending(in: repository.layout.golden, except: .render, .expressions, .results, .indexSummary, .richText, .languageTags,
                         .languageNames, .semanticNeighbours, .semanticEmbeddings, .semanticCorpusNeighbours)
        for each in GoldenFile.allCases { try repository.write(each) }
        #expect(GoldenValidation.validate(repository.layout, sourceDigest: "current").problems == [])

        let required = GoldenValidation.requiredInputs(file)
        #expect(Set(required).isSubset(of: try repository.inputs(file).keys))
        for key in required {
            try repository.write(file) { $0.inputs[key] = nil }
            #expect(GoldenValidation.validate(repository.layout, sourceDigest: "current").problems
                == ["\(file.rawValue): it was made without recording \(key). Run scripts/make-golden"])
        }
    }

    @Test func requiredInputsNameTheFixturesTheQueriesAndTheStamp() {
        let tei = ["fixtures/tei/frus1894Nicaragua.xml", "fixtures/tei/frus1961-63v06.xml",
                   "fixtures/tei/frus1969-76ve09p1.xml", "fixtures/tei/SHA256SUMS"]
        let stamp = ["app_build", "current_index_version", "exported_at", "installed_index_version", "my_writing_included"]
            .map { "research_provenance.\($0)" }
        #expect(GoldenValidation.requiredInputs(.render) == tei)
        #expect(GoldenValidation.requiredInputs(.expressions) == ["fixtures/parity/queries.jsonl#records"])
        #expect(GoldenValidation.requiredInputs(.results) == ["fixtures/parity/queries.jsonl#records"] + tei + stamp)
        #expect(GoldenValidation.requiredInputs(.indexSummary) == tei + stamp)
        #expect(GoldenValidation.requiredInputs(.richText)
            == ["tools/mac-golden/Sources/mac-golden/RichText.swift", "fixtures/rich-text/web/cases.json"])
        #expect(GoldenValidation.requiredInputs(.languageNames) == tei)
        #expect(GoldenValidation.requiredInputs(.semanticNeighbours) == [
            "fixtures/semantic/frus1894Nicaragua.vec", "fixtures/semantic/frus1961-63v06.vec",
            "fixtures/semantic/frus1969-76ve09p1.vec", "fixtures/semantic/SHA256SUMS",
        ])
        // Check 9's full-scale files rest on the model and the 553 shards, which no repository holds, and on the hundred
        // queries, which their validation holds to the repository's files themselves; the embeddings on the commit of
        // llama.cpp the app's encoder runs, which the app's build script names.
        #expect(GoldenValidation.requiredInputs(.semanticEmbeddings) == ["upstream/FRUS-Explorer/Scripts/build-llama-xcframework.sh"])
        #expect(GoldenValidation.requiredInputs(.semanticCorpusNeighbours) == [])
    }

    /// A file made from an export must come from the pinned build, at the pin's index version.
    @Test(arguments: [GoldenFile.results, .indexSummary])
    func anExportFromAnotherBuildIsReported(_ file: GoldenFile) throws {
        let repository = try GoldenRepository()
        try writePending(in: repository.layout.golden, except: file)
        try repository.write(file)
        #expect(GoldenValidation.validate(repository.layout, sourceDigest: "current").problems == [])

        try repository.write(file) { $0.inputs["research_provenance.app_build"] = "48" }
        #expect(GoldenValidation.validate(repository.layout, sourceDigest: "current").problems
            == ["\(file.rawValue): its export was made by app build 48, but it records the pin's build as 49: export from the pinned build"])

        try repository.write(file) { $0.appBuild = nil }
        #expect(GoldenValidation.validate(repository.layout, sourceDigest: "current").problems
            == ["\(file.rawValue): its export was made by app build 49, but it records the pin's build as none: export from the pinned build"])

        let version = IndexCompatibility.supportedIndexVersion
        try repository.write(file) {
            $0.inputs["research_provenance.installed_index_version"] = String(version - 1)
            $0.inputs["research_provenance.current_index_version"] = String(version + 1)
        }
        #expect(GoldenValidation.validate(repository.layout, sourceDigest: "current").problems == [
            "\(file.rawValue): its export's research_provenance.installed_index_version is \(version - 1), but it was made at index version \(version)",
            "\(file.rawValue): its export's research_provenance.current_index_version is \(version + 1), but it was made at index version \(version)",
        ])
    }

    /// An export the owner chose to reuse past a build's move stands for the one pin build it names, by its stamp, and
    /// for no other: S37a's, S32a's export from 1.1 (1864) at the tag `1.1-release`, build 1865.
    @Test(arguments: [GoldenFile.results, .indexSummary])
    func aReusedExportStandsForThePinBuildItNames(_ file: GoldenFile) throws {
        let reuse = try #require(ReusedExports.all.first)
        #expect(reuse == .init(exportedAt: "2026-12-08T16:20:26Z", exportBuild: "1864", pinBuild: "1865"))
        let repository = try GoldenRepository()
        try writePending(in: repository.layout.golden, except: file)
        func made(pin: Int, exportedAt: String) throws -> [String] {
            try repository.write(file) {
                $0.appBuild = pin
                $0.inputs["research_provenance.app_build"] = reuse.exportBuild
                $0.inputs["research_provenance.exported_at"] = exportedAt
            }
            return GoldenValidation.validate(repository.layout, sourceDigest: "current").problems
        }
        #expect(try made(pin: 1865, exportedAt: reuse.exportedAt) == [])
        #expect(try made(pin: 1866, exportedAt: reuse.exportedAt)
            == ["\(file.rawValue): its export was made by app build 1864, but it records the pin's build as 1866: export from the pinned build"])
        #expect(try made(pin: 1865, exportedAt: "2026-12-08T16:20:27Z")
            == ["\(file.rawValue): its export was made by app build 1864, but it records the pin's build as 1865: export from the pinned build"])
    }

    /// The results and the index summary must come from one export.
    @Test func theTwoExportFilesMustComeFromOneExport() throws {
        let repository = try GoldenRepository()
        try writePending(in: repository.layout.golden, except: .results, .indexSummary)
        try repository.write(.results)
        try repository.write(.indexSummary)
        #expect(GoldenValidation.validate(repository.layout, sourceDigest: "current").problems == [])

        try repository.write(.indexSummary) {
            $0.inputs["research_provenance.exported_at"] = "2026-11-01T09:00:00Z"
            $0.inputs["research_provenance.semantic_provenance_digest"] = "only in one"
        }
        #expect(GoldenValidation.validate(repository.layout, sourceDigest: "current").problems == [
            "queries.results.json and index-summary.json come from different exports: research_provenance.exported_at is 2026-10-03T15:14:19Z in one and 2026-11-01T09:00:00Z in the other. Make both from one export with scripts/make-golden --export",
        ])
    }

    static let provenance = Provenance(tool: "frus-parity tests", upstreamCommit: nil, appBuild: 49,
                                       indexVersion: IndexCompatibility.supportedIndexVersion, sourceDigest: "",
                                       inputs: [:], platform: .current())
}

/// A repository of its own in a temporary directory: stand-in fixtures, a query list, and the
/// golden files a test writes, each made from them with every input recorded.
struct GoldenRepository {
    let directory: TemporaryDirectory
    let layout: RepositoryLayout

    /// Plain words, ten of them, so that check 9's hundred can take their first ten.
    static let queries = ["treaty", "canal", "berlin", "kennedy", "nicaragua", "libya", "sahara", "oil", "embassy", "cable"]
        .enumerated().map { ParityQuery(id: String(format: "q%03d", $0.offset + 1), rule: "R01", query: $0.element) }
    /// A reading of every code page, of no text.
    static let codePages = RichTextCodePages.pages.map {
        RichTextCodePageReading(name: $0.name, length: 0, sha256: ParityFormat.Digest.sha256(Data()))
    }
    static let stamp = [
        "app_build": "49", "app_version": "0.2", "current_index_version": String(IndexCompatibility.supportedIndexVersion),
        "exported_at": "2026-10-03T15:14:19Z", "installed_index_version": String(IndexCompatibility.supportedIndexVersion),
        "my_writing_included": "0",
    ]

    init() throws {
        directory = try TemporaryDirectory()
        layout = RepositoryLayout(root: directory.url)
        try writeTEIFixtures(to: layout.tei)
        try writeQueries(try Self.queries.map(ParseParityTests.line), to: layout.queries)
        let root = layout.root
        try FileManager.default.createDirectory(at: root.appendingPathComponent(RichTextGolden.readFolder), withIntermediateDirectories: true)
        let harness = root.appendingPathComponent(RichTextGolden.harnessPath)
        try FileManager.default.createDirectory(at: harness.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("// the harness\n".utf8).write(to: harness)
        try GoldenJSON.write(RichTextWebCases(cases: []), to: root.appendingPathComponent(RichTextWebCases.path))
        // The fixture volumes' shards, a few bytes each, with their sums, as fixtures/semantic holds them.
        let shards = root.appendingPathComponent(SemanticNeighboursLoop.shardsPath)
        try FileManager.default.createDirectory(at: shards, withIntermediateDirectories: true)
        var sums = ""
        for volume in ParityFixtures.volumes {
            let bytes = Data("FRSS \(volume)".utf8)
            try bytes.write(to: shards.appendingPathComponent("\(volume).vec"))
            sums += "\(ParityFormat.Digest.sha256(bytes))  \(volume).vec\n"
        }
        try Data(sums.utf8).write(to: shards.appendingPathComponent("SHA256SUMS"))
        // The app's three files of typed queries, as the submodule holds them, for check 9's hundred, and the script that
        // names the llama.cpp commit its encoder runs.
        for path in SemanticQueries.appFiles + [SemanticEmbeddingsGolden.encoderScriptPath] {
            let copy = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(contentsOf: Repository.root.appendingPathComponent(path)).write(to: copy)
        }
    }

    /// What the tools record for `file`: the fixtures, the query list's records and the stamp, as
    /// it depends on them.
    func inputs(_ file: GoldenFile) throws -> [String: String] {
        let tei = try ParityFixtures.verifiedInputs(tei: layout.tei)
        let records = [Provenance.recordsKey(RepositoryLayout.queriesPath): QueryList.recordDigest(Self.queries)]
        var inputs: [String: String]
        switch file {
        case .render, .indexSummary: inputs = tei
        case .expressions: inputs = records
        case .results: inputs = tei.merging(records) { a, _ in a }
        case .richText:
            inputs = [:]
            for path in [RichTextGolden.harnessPath, RichTextWebCases.path] {
                inputs[path] = try ParityFormat.Digest.sha256(contentsOf: layout.root.appendingPathComponent(path))
            }
        case .languageTags, .languageNames: inputs = tei
        case .semanticNeighbours: inputs = try SemanticNeighboursLoop.verifiedShardInputs(root: layout.root)
        case .semanticEmbeddings:
            let script = SemanticEmbeddingsGolden.encoderScriptPath
            inputs = ["queries.sha256": SemanticQueries.digest(try SemanticQueries.load(root: layout.root)),
                      "model.sha256": String(repeating: "b", count: 64),
                      script: try ParityFormat.Digest.sha256(contentsOf: layout.root.appendingPathComponent(script))]
        case .semanticCorpusNeighbours: inputs = ["shards": "553 of the bundled manifest's"]
        }
        if file.needsExport {
            for (key, value) in Self.stamp { inputs["research_provenance.\(key)"] = value }
        }
        return inputs
    }

    /// Writes `file`, whole, made from this repository's inputs, with `edit` applied to its provenance.
    func write(_ file: GoldenFile, _ edit: (inout Provenance) -> Void = { _ in }) throws {
        var provenance = Provenance(tool: "frus-parity tests", upstreamCommit: nil, appBuild: 49,
                                    indexVersion: IndexCompatibility.supportedIndexVersion, sourceDigest: "current",
                                    inputs: try inputs(file), platform: .current())
        edit(&provenance)
        let url = layout.golden.appendingPathComponent(file.rawValue)
        switch file {
        case .render:
            var rows: [RenderRow] = []
            for volume in ParityFixtures.volumes {
                let html = "<p class=\"doc\">\(volume) d1</p>"
                let path = url.deletingLastPathComponent().appendingPathComponent(RenderGolden.htmlPath(volume: volume, document: "d1"))
                try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(html.utf8).write(to: path)
                rows.append(RenderRow(volume: volume, document: "d1", html: html))
            }
            try GoldenJSON.write(RenderGolden(provenance: provenance, configuration: "tests", rows: rows), to: url)
        case .expressions:
            var golden = ParseParityTests.golden(for: Self.queries, sourceDigest: "current")
            golden.provenance = provenance
            try GoldenJSON.write(golden, to: url)
        case .results:
            let records = Self.queries.map { ResultRecord(id: $0.id, count: 0, top: [], scoreBits: []) }
            try GoldenJSON.write(ResultsGolden(provenance: provenance, queries: records), to: url)
        case .indexSummary:
            var summary = try summarize(ParityExport())
            summary.provenance = provenance
            try GoldenJSON.write(summary, to: url)
        case .richText:
            let cases = [RichTextCase(id: "plain", kind: .written, source: nil, rtf: "{\\rtf1 x}", text: "x",
                                      runs: [RichTextSpan(text: "x")], paragraphs: [[RichTextSpan(text: "x")]],
                                      rewritten: RichTextRewrite(rtf: "{\\rtf1 x}", runs: [RichTextSpan(text: "x")]))]
            try GoldenJSON.write(RichTextGolden(provenance: provenance, configuration: "tests", appearance: RichTextGolden.appearance,
                                                cases: cases, catalogColors: [CatalogColor(name: "textColor", colorHex: nil)],
                                                codePages: Self.codePages), to: url)
        case .languageTags:
            let documents = ParityFixtures.volumes.map { volume in
                LanguageTagsDocument(volume: volume, document: "d1", textSHA256: ParityFormat.Digest.sha256("Text"), scalars: 4, words: "0,4,N,=")
            }
            try GoldenJSON.write(LanguageTagsGolden(provenance: provenance, configuration: "tests",
                                                    health: ["lemmatizes": true, "classifiesWords": true, "recognizesNames": true],
                                                    documents: documents), to: url)
        case .languageNames:
            let documents = ParityFixtures.volumes.map { volume in
                LanguageNamesDocument(volume: volume, document: "d1", textSHA256: ParityFormat.Digest.sha256("Rusk"), scalars: 4, names: "0,4,P")
            }
            try GoldenJSON.write(LanguageNamesGolden(provenance: provenance, configuration: "tests",
                                                     health: ["lemmatizes": true, "classifiesWords": true, "recognizesNames": true],
                                                     documents: documents), to: url)
        case .semanticNeighbours:
            let anchors = ParityFixtures.volumes.enumerated().map { index, volume in
                SemanticNeighboursAnchor(document: "\(volume)/d1", row: index, fencedCandidates: SemanticNeighboursLoop.record([index + 10]),
                                         poolCandidates: SemanticNeighboursLoop.record([index + 10, 99]),
                                         neighbours: ["\(volume)/d2 \(index + 10) 3fe0000000000000"])
            }
            try GoldenJSON.write(SemanticNeighboursGolden(provenance: provenance, configuration: "tests", generation: String(repeating: "a", count: 64),
                                                          rerankPool: 800, neighbourCount: 10, anchors: anchors), to: url)
        case .semanticEmbeddings:
            let unit = [1.0] + [Double](repeating: 0, count: SemanticEmbeddingsGolden.dimensions - 1)
            let queries = try SemanticQueries.load(root: layout.root).map { SemanticEmbeddingsGolden.Query(text: $0, vector: unit) }
            try GoldenJSON.write(SemanticEmbeddingsGolden(provenance: provenance, queryPrefix: SearchModel.queryPrefix,
                                                          ggufSHA256: String(repeating: "b", count: 64), referenceEngine: "tests",
                                                          queries: queries), to: url)
        case .semanticCorpusNeighbours:
            let pool = SemanticNeighboursLoop.record(Array(0..<800))
            let anchors = (0..<SemanticCorpusLoop.rowCount).map { index in
                SemanticCorpusAnchor(document: "v\(index)/d1", row: index * 524, candidates: pool,
                                     neighbours: ["v\(index)/d2 \(index * 524 + 1) 3fe0000000000000"])
            }
            try GoldenJSON.write(SemanticCorpusNeighboursGolden(
                provenance: provenance, configuration: "tests", generation: String(repeating: "a", count: 64),
                shardManifest: String(repeating: "c", count: 64), rerankPool: 800, neighbourCount: 10, stride: 524,
                anchors: anchors), to: url)
        }
    }
}
