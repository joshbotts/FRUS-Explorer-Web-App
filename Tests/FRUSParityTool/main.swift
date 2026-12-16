// frus-parity: the parity harness's command line (docs/SPEC.md, Verification, checks 2-4).
//
//   frus-parity summarize <db> [--any-volumes | --library] [--golden <out.json>] [--upstream-commit <sha>] [--repo <root>]
//   frus-parity compare-summary <golden.json> <candidate.json>
//   frus-parity compare-results <golden.json> <candidate.json>
//   frus-parity results --api <url> --out <candidate.json> [--queries <jsonl>] [--repo <root>]
//   frus-parity render-api --api <url> <render folder>
//   frus-parity parse <queries.jsonl>
//   frus-parity render [<volume> <document> [--full-parse] [--out <file>]] [--repo <root>]
//   frus-parity index [<volume>...] [--tei <dir>] [--resources <dir>] [--out <db>] [--metrics] [--repo <root>]
//   frus-parity check-golden [--repo <root>]
//   frus-parity own-text --api <url> <export> [--volumes <id,id>]
//   frus-parity time-search <db> [--all] [--ids <id,...>] [--retained] [--out <results.json>] [--queries <jsonl>] [--resources <dir>] [--repo <root>]
//   frus-parity load-test --api <url> --accounts <file> [--public-url <url>] [--readers <n>] [--minutes <n>] [--warm-up <s>] [--seed <n>] [--no-pauses] [--meaning] [--live-cloud] [--report] [--answers <json>] [--queries <jsonl>] [--out <json>] [--repo <root>]
//   frus-parity highlight-samples --out <samples.json> [--repo <root>]
//   frus-parity rich-text-fixtures [--repo <root>]
//   frus-parity import-fixture [--repo <root>]
//   frus-parity import-check <export.json> [--keep <dir>]
//   frus-parity export-check <export.json> [--out <export.json>]
//   frus-parity check-highlights <export.json> --tei <dir> [--samples <out.json>] [--repo <root>]
//   frus-parity check-source-explorer --api <url> [<volume>...] [--tei <dir>] [--resources <dir>] [--parallel <n>] [--out <report.json>] [--repo <root>]
//   frus-parity apply-corrections <db> --corrections <file.json> [--resources <dir>] [--repo <root>]
//   frus-parity check-citations --api <url> --index <db> [--per-volume <n>] [--resources <dir>] [--out <report.json>] [--repo <root>]
//   frus-parity embed --api <url> [--fixture <json>] [--shards <dir>] [--out <report.json>] [--repo <root>]
//   frus-parity language-report [--golden <tags.json>] [--model <file>] [--out <report.json>] [--no-speed] [--repo <root>]
//   frus-parity names-report [--golden <names.json>] [--names-model <file>] [--details <jsonl>] [--out <report.json>] [--no-speed] [--repo <root>]
//   frus-parity neighbours [--golden <neighbours.json>] [--out <neighbours.json>] [--repo <root>]
//   frus-parity corpus-neighbours --shards <dir> [--golden <corpus-neighbours.json>] [--out <corpus-neighbours.json>] [--repo <root>]
//
// The repository is found from the current directory unless --repo names it. Exit status: 0 when
// the check passes, 1 on a refusal, a difference or a problem, 2 on a usage error.

import FRUSLanguage
import FRUSLightAPI
import FRUSParity
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import ParityFormat

let usage = """
    usage: frus-parity summarize <db> [--any-volumes | --library] [--golden <out.json>] [--upstream-commit <sha>] [--repo <root>]
           frus-parity compare-summary <golden.json> <candidate.json>
           frus-parity compare-results <golden.json> <candidate.json>
           frus-parity results --api <url> --out <candidate.json> [--queries <jsonl>] [--repo <root>]
           frus-parity render-api --api <url> <render folder>
           frus-parity parse <queries.jsonl>
           frus-parity render [<volume> <document> [--full-parse] [--out <file>]] [--repo <root>]
           frus-parity index [<volume>...] [--tei <dir>] [--resources <dir>] [--out <db>] [--metrics] [--repo <root>]
           frus-parity check-golden [--repo <root>]
           frus-parity own-text --api <url> <export> [--volumes <id,id>]
           frus-parity time-search <db> [--all] [--ids <id,...>] [--retained] [--out <results.json>] [--queries <jsonl>] [--resources <dir>] [--repo <root>]
           frus-parity load-test --api <url> --accounts <file> [--public-url <url>] [--readers <n>] [--minutes <n>] [--warm-up <s>] [--seed <n>] [--no-pauses] [--meaning] [--live-cloud] [--report] [--answers <json>] [--queries <jsonl>] [--out <json>] [--repo <root>]
           frus-parity highlight-samples --out <samples.json> [--repo <root>]
           frus-parity rich-text-fixtures [--repo <root>]
           frus-parity import-fixture [--repo <root>]
           frus-parity import-check <export.json> [--keep <dir>]
           frus-parity export-check <export.json> [--out <export.json>]
           frus-parity check-highlights <export.json> --tei <dir> [--samples <out.json>] [--repo <root>]
           frus-parity check-source-explorer --api <url> [<volume>...] [--tei <dir>] [--resources <dir>] [--parallel <n>] [--out <report.json>] [--repo <root>]
           frus-parity apply-corrections <db> --corrections <file.json> [--resources <dir>] [--repo <root>]
           frus-parity check-citations --api <url> --index <db> [--per-volume <n>] [--resources <dir>] [--out <report.json>] [--repo <root>]
           frus-parity embed --api <url> [--fixture <json>] [--shards <dir>] [--out <report.json>] [--repo <root>]
           frus-parity language-report [--golden <tags.json>] [--model <file>] [--out <report.json>] [--no-speed] [--repo <root>]
           frus-parity names-report [--golden <names.json>] [--names-model <file>] [--details <jsonl>] [--out <report.json>] [--no-speed] [--repo <root>]
           frus-parity neighbours [--golden <neighbours.json>] [--out <neighbours.json>] [--repo <root>]
           frus-parity corpus-neighbours --shards <dir> [--golden <corpus-neighbours.json>] [--out <corpus-neighbours.json>] [--repo <root>]
    """

/// A command's positional arguments, flags and options.
struct Arguments {
    var positional: [String] = []
    var flags: Set<String> = []
    var options: [String: String] = [:]

    init(_ arguments: ArraySlice<String>, flags known: Set<String> = [], options valued: Set<String> = []) throws {
        var rest = arguments[...]
        while let argument = rest.popFirst() {
            if known.contains(argument) {
                flags.insert(argument)
            } else if valued.contains(argument) {
                guard let value = rest.popFirst() else { throw UsageError("\(argument) needs a value") }
                options[argument] = value
            } else if argument.hasPrefix("--") {
                throw UsageError("unknown option \(argument)")
            } else {
                positional.append(argument)
            }
        }
    }
}

struct UsageError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("frus-parity: \(message)\n".utf8))
    exit(1)
}

func repository(_ arguments: Arguments) throws -> RepositoryLayout {
    if let root = arguments.options["--repo"] { return RepositoryLayout(root: URL(fileURLWithPath: root, isDirectory: true)) }
    return try RepositoryLayout.locate(from: URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true))
}

func summarize(_ arguments: Arguments) throws {
    guard arguments.positional.count == 1 else { throw UsageError("summarize takes one database") }
    let layout = try repository(arguments)
    let url = URL(fileURLWithPath: arguments.positional[0])
    // A golden summary names the submodule's commit, as tools/mac-golden's files do.
    var commit = arguments.options["--upstream-commit"]
    if commit == nil, arguments.options["--golden"] != nil { commit = layout.upstreamCommit() }
    // A library summary reads an upgraded library's layout and history (IndexSummarizer.library): it is
    // written where --golden says, and compares only with another.
    let summarizer = IndexSummarizer(layout: layout, anyVolumes: arguments.flags.contains("--any-volumes"),
                                     upstreamCommit: commit, library: arguments.flags.contains("--library"))
    let summary: IndexSummaryGolden
    do {
        summary = try summarizer.summarize(url)
    } catch let refusal as SummaryRefusal {
        fail("refused \(url.lastPathComponent): \(refusal.reason)")
    }
    print(url.path)
    print(summary.report())
    if let output = arguments.options["--golden"] {
        try GoldenJSON.write(summary, to: URL(fileURLWithPath: output))
        print("wrote \(output)")
    }
    let failed = IndexSummaryComparison.failedChecks(summary)
    if !failed.isEmpty { fail("checks failed: \(failed.map(\.description).joined(separator: "; "))") }
}

func compareSummary(_ arguments: Arguments) throws {
    guard arguments.positional.count == 2 else { throw UsageError("compare-summary takes a golden summary and a candidate") }
    let golden = try GoldenJSON.read(IndexSummaryGolden.self, from: URL(fileURLWithPath: arguments.positional[0]))
    let candidate = try GoldenJSON.read(IndexSummaryGolden.self, from: URL(fileURLWithPath: arguments.positional[1]))
    if let mixed = IndexSummaryComparison.mixedReading(golden, candidate) { fail("check 2 refuses: \(mixed.detail)") }
    let (a, b) = (golden.information, candidate.information)
    if golden.gating.isLibrary {
        // Two library summaries: what each library's history and layout hold apart from the index.
        print("library summaries: information, not compared: SQLite \(a.sqliteVersion) and \(b.sqliteVersion); \(a.fileBytes) and \(b.fileBytes) bytes")
        for difference in IndexSummaryComparison.informationDifferences(golden: golden, candidate: candidate) {
            print("information, not compared: \(difference)")
        }
    } else {
        print("information, not compared: SQLite \(a.sqliteVersion) and \(b.sqliteVersion); volume order \(a.volumeOrder.joined(separator: ",")) and \(b.volumeOrder.joined(separator: ","))")
    }
    let differences = IndexSummaryComparison.differences(golden: golden, candidate: candidate)
    guard differences.isEmpty else {
        for difference in differences { print(difference) }
        fail("check 2 fails: \(differences.count) gating difference(s)")
    }
    print("check 2 passes: \(golden.gating.digests.count) digests and \(golden.gating.checks.count) checks are identical")
}

/// Check 3's results: each query's count and first 50 results in a candidate, such as a file
/// `mac-golden results` writes or one from the Linux index, against the golden file's. Each tie
/// group the candidate reorders is listed, and passes.
func compareResults(_ arguments: Arguments) throws {
    guard arguments.positional.count == 2 else { throw UsageError("compare-results takes golden results and a candidate") }
    let golden = try GoldenJSON.read(ResultsGolden.self, from: URL(fileURLWithPath: arguments.positional[0]))
    let candidate = try GoldenJSON.read(ResultsGolden.self, from: URL(fileURLWithPath: arguments.positional[1]))
    func made(_ provenance: Provenance) -> String {
        "\(provenance.tool) on \(provenance.platform.os), SQLite \(provenance.platform.sqlite ?? "unknown")"
    }
    print("information, not compared: golden by \(made(golden.provenance)); candidate by \(made(candidate.provenance))")
    let report = SearchParity.compare(golden: golden, candidate: candidate)
    for permutation in report.permutations { print("tie      \(permutation)") }
    if !report.otherScores.isEmpty {
        let queries = report.otherScores.count == 1 ? "1 passing query has" : "\(report.otherScores.count) passing queries have"
        print("information, not compared: \(queries) other score bits than the golden file's: \(report.otherScores.joined(separator: ", "))")
    }
    let groups = switch report.permutations.count {
    case 0: ""
    case 1: " (1 group, listed)"
    default: " (\(report.permutations.count) groups, each listed)"
    }
    let counts = "\(report.identical.count) identical and \(report.permuted.count) reordered only within Mac tie groups\(groups)"
    guard report.passes else {
        for difference in report.differences { print("differs  \(difference)") }
        let format = report.differences.count > report.differing.count ? "the format and " : ""
        fail("check 3's results fail: \(format)\(report.differing.count) of \(report.queryCount) queries differ; \(counts)")
    }
    print("check 3's results pass: \(report.queryCount) queries, \(counts)")
}

func parse(_ arguments: Arguments) throws {
    guard arguments.positional.count == 1 else { throw UsageError("parse takes one query list") }
    struct Line: Encodable {
        let id: String
        let parse: ParseRecord
    }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    for query in try QueryList.load(URL(fileURLWithPath: arguments.positional[0])) {
        print(String(decoding: try encoder.encode(Line(id: query.id, parse: ParseParity.parse(query))), as: UTF8.self))
    }
}

/// Check 4 on this machine. With no document, renders every row of the golden manifest along the
/// reader's path and again from one full parse per volume, compares that parse's persons and terms
/// with the reader's, and reports each difference. With a
/// volume and a document, renders that document along the reader's path, or from a full parse with
/// --full-parse, says whether it is the golden file's HTML, and writes it to --out's file. The HTML
/// never goes to standard output, where a debug build of the kit prints its parser's log.
func render(_ arguments: Arguments) async throws {
    let layout = try repository(arguments)
    let renderer = try ReaderRenderer(layout: layout)
    let (golden, stale) = try RenderParity.golden(layout)
    let directory = layout.golden.appendingPathComponent(GoldenFile.render.rawValue).deletingLastPathComponent()
    var problems = stale
    switch arguments.positional.count {
    case 0:
        guard !arguments.flags.contains("--full-parse"), arguments.options["--out"] == nil else {
            throw UsageError("--full-parse and --out need a volume and a document")
        }
        let clock = ContinuousClock()
        var start = clock.now
        let reader = try await renderer.readerPass(golden.rows.map { ($0.volume, $0.document) })
        let readerTime = clock.now - start
        start = clock.now
        let volumes = ParityFixtures.volumes.sorted()
        let (full, fullLists) = try await renderer.fullParsePass(volumes)
        let fullTime = clock.now - start
        for (pass, rendered, time) in [("the reader's path", reader, readerTime), ("one full parse per volume", full, fullTime)] {
            let mismatches = RenderParity.mismatches(rendered, golden: golden, directory: directory)
            print("\(pass): \(rendered.count - mismatches.count) of \(golden.rows.count) rows identical, in \(milliseconds(time)) ms")
            problems += mismatches.map { "\(pass): \($0)" }
        }
        if full.map({ "\($0.volume)/\($0.document)" }) != golden.rows.map({ "\($0.volume)/\($0.document)" }) {
            problems.append("one full parse per volume yields \(full.count) rows, not the golden manifest's \(golden.rows.count) in its order")
        }
        // The HTML would be the same with other persons and terms, so the full parse's are compared
        // with the reader's.
        let readerLists = try await renderer.readerLists(volumes)
        for volume in volumes where fullLists[volume] != readerLists[volume] {
            problems.append("one full parse of \(volume) gives other persons or terms than parsePersons and parseTerms")
        }
    case 2:
        let (volume, document) = (arguments.positional[0], arguments.positional[1])
        let rendered: RenderedDocument
        if arguments.flags.contains("--full-parse") {
            rendered = try await renderer.fullParsePass([volume]).documents.first { $0.document == document }
                ?? RenderedDocument(volume: volume, document: document, html: nil)
        } else {
            rendered = try await renderer.readerPass([(volume, document)])[0]
        }
        if let html = rendered.html, let out = arguments.options["--out"] {
            try Data(html.utf8).write(to: URL(fileURLWithPath: out))
            print("wrote \(out)")
        }
        let mismatches = RenderParity.mismatches([rendered], golden: golden, directory: directory)
        if mismatches.isEmpty { print("\(volume)/\(document) is the golden file's HTML, byte for byte") }
        problems += mismatches.map(\.description)
    default:
        throw UsageError("render takes no arguments, or a volume and a document")
    }
    guard problems.isEmpty else {
        for problem in problems { print("problem  \(problem)") }
        fail("check 4 fails: \(problems.count) problem(s)")
    }
    print("check 4 passes")
}

/// Indexes TEI volumes with FRUSCoreKit, as checks 2 and 3 do, and says how it went: the fixtures
/// by default, or the volumes named, from --tei's folder, every .xml in it when none is named. The
/// data files come from the submodule's FRUSExplorer/Resources unless --resources names a folder.
/// It builds in a new temporary folder, which it removes, and prints each volume's documents; with
/// --metrics, each step's time, its documents per second and the peak memory, which session 6
/// records (build with -c release to measure); with --out, it keeps a copy of the index out of
/// write-ahead-log mode, which `summarize --any-volumes` reads.
func index(_ arguments: Arguments) async throws {
    let layout = try repository(arguments)
    let tei = arguments.options["--tei"].map { URL(fileURLWithPath: $0, isDirectory: true) } ?? layout.tei
    var volumes = arguments.positional
    if volumes.isEmpty {
        if arguments.options["--tei"] == nil {
            volumes = ParityFixtures.volumes
        } else {
            volumes = try FileManager.default.contentsOfDirectory(atPath: tei.path)
                .filter { $0.hasSuffix(".xml") }.map { String($0.dropLast(".xml".count)) }.sorted()
        }
    }
    guard !volumes.isEmpty else { throw UsageError("\(tei.path) holds no .xml file") }
    guard Set(volumes).count == volumes.count else { throw UsageError("a volume is named twice") }
    for volume in volumes {
        guard volume.range(of: "^[A-Za-z0-9._-]+$", options: .regularExpression) != nil else {
            throw UsageError("\(volume) is not a volume id")
        }
        guard FileManager.default.fileExists(atPath: tei.appendingPathComponent("\(volume).xml").path) else {
            fail("\(tei.path) has no \(volume).xml")
        }
    }
    let resources = arguments.options["--resources"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? layout.upstream.appendingPathComponent(ParityIndex.resourcesPath)
    let out = arguments.options["--out"].map { URL(fileURLWithPath: $0) }
    if let out, FileManager.default.fileExists(atPath: out.path) { fail("\(out.path) exists") }
    let scratch = FileManager.default.temporaryDirectory
        .appendingPathComponent("frus-parity-index-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: scratch) }

    let index = try await ParityIndex.build(volumes: volumes, tei: tei, resources: resources,
                                            database: scratch.appendingPathComponent("frus.db"))
    for volume in volumes { print("\(volume): \(index.documents[volume] ?? 0) documents") }
    print("\(volumes.count) volumes, \(index.documents.values.reduce(0, +)) documents, "
          + "\(ProcessInfo.processInfo.activeProcessorCount) processors; person rollup rebuilt: \(index.rollupRebuilt)")
    #if DEBUG
    print("a debug build: its timings are not measurements; build with -c release")
    #endif
    if arguments.flags.contains("--metrics") { print(index.metrics.report()) }
    if let out {
        try IndexCopy.rollbackJournal(of: index.database, to: out)
        let bytes = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int64) ?? nil
        print("wrote \(out.path)\(bytes.map { ", \($0) bytes" } ?? "")")
    }
}

func milliseconds(_ duration: Duration) -> Int64 {
    duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000
}

func checkGolden(_ arguments: Arguments) throws {
    guard arguments.positional.isEmpty else { throw UsageError("check-golden takes no arguments") }
    let layout = try repository(arguments)
    let report = GoldenValidation.validate(layout, sourceFilesRequired: true)
    var problems = report.problems
    for file in GoldenFile.allCases {
        if report.present.contains(file) { print("present  \(file.rawValue)") }
        if let reason = report.pending[file] { print("pending  \(file.rawValue): waits for \(reason)") }
    }
    if FileManager.default.fileExists(atPath: layout.queries.path) {
        let queries = try QueryList.load(layout.queries)
        let rules = try QueryList.loadRules(layout.rules)
        let text = try String(contentsOf: layout.queries, encoding: .utf8)
        problems += QueryListValidation.problems(queries: queries, rules: rules, text: text).map { "\(RepositoryLayout.queriesPath): \($0)" }
        print("query list: \(queries.count) queries over \(rules.count) rules")
        if report.present.contains(.expressions) {
            let golden = try GoldenJSON.read(ExpressionsGolden.self, from: layout.golden.appendingPathComponent(GoldenFile.expressions.rawValue))
            let mismatches = ParseParity.mismatches(queries: queries, golden: golden)
            problems += mismatches.map { "parse parity: \($0)" }
            print("parse parity: \(queries.count - Set(mismatches.map(\.id)).count) of \(queries.count) queries parse as the golden file says")
        }
    } else {
        problems.append("\(RepositoryLayout.queriesPath) is missing")
    }
    guard problems.isEmpty else {
        for problem in problems { print("problem  \(problem)") }
        fail("\(problems.count) problem(s) in \(layout.golden.path)")
    }
    print("golden files: \(report.present.count) present and valid, \(report.pending.count) pending")
}

/// Check 12's search times (S13b): each query's first page of 20 and its count through FRUSCoreKit's
/// SearchService over an export opened read-only and immutable, as the server opens it, one after the
/// other as `/api/v1/search` asks them; with --retained, the 7,500 results the app keeps too. By
/// default the parity queries that apply an exact term; --all times every query, and --ids those
/// named. With --out, it then writes their records as check 3 makes them, which compare-results
/// holds to another run's. Build with -c release to measure.
func timeSearch(_ arguments: Arguments) async throws {
    guard arguments.positional.count == 1 else { throw UsageError("time-search takes one index") }
    let layout = try repository(arguments)
    let database = URL(fileURLWithPath: arguments.positional[0])
    guard FileManager.default.fileExists(atPath: database.path) else { fail("\(database.path) does not exist") }
    let queriesPath = arguments.options["--queries"] ?? layout.queries.path
    var queries = try QueryList.load(URL(fileURLWithPath: queriesPath))
    if !arguments.flags.contains("--all") { queries = try SearchTiming.exactWordQueries(queries) }
    if let ids = arguments.options["--ids"] {
        let wanted = Set(ids.split(separator: ",").map(String.init))
        queries = queries.filter { wanted.contains($0.id) }
        guard queries.count == wanted.count else { throw UsageError("--ids names a query the list lacks") }
    }
    let resources = arguments.options["--resources"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? layout.upstream.appendingPathComponent(ParityIndex.resourcesPath)
    let service = try SearchTiming.service(database: database, resources: resources)
    #if DEBUG
    print("a debug build: its timings are not measurements; build with -c release")
    #endif
    print("\(queries.count) queries over \(database.lastPathComponent), upstream \(layout.upstreamCommit()?.prefix(8) ?? "unknown"), on \(Platform.current().os), SQLite \(SearchTiming.sqliteVersion)")
    let records = try await SearchTiming.run(queries, service: service, retained: arguments.flags.contains("--retained")) { record in
        print(record.line)
        if let error = record.error { print("        refused: \(error)") }
    }
    print(SearchTiming.summary(records))
    if let out = arguments.options["--out"] {
        let written = try await SearchTiming.writeRecords(queries, service: service, queriesPath: queriesPath, layout: layout,
                                                          database: database, to: URL(fileURLWithPath: out))
        print("wrote \(out): \(written.count) queries' counts, first 50 results and tie tails, score bits included")
    }
}

/// What an idle server answered each query, kept so that a later run over the same index asks them of no server again.
struct IdleAnswers: Codable {
    let index: LoadTest.Server.Index?
    /// The query list's digest.
    let queries: String
    let answers: [LoadTest.IdleAnswer]
}

/// Check 12's load (PLAN's S36b): twenty readers at once, or as many as `--readers` says, signed in with the accounts
/// `--accounts` lists, a name and a password a line, who search, read and write for fifteen minutes, or `--minutes`, after a
/// warm-up of two, with a person's pauses or none. The server must be idle when it starts: each query is first asked of it
/// alone, for the answer that a search of it under the load is held to, unless `--answers` names a file that has them for the
/// same index and list, where they are kept. `--meaning` has half the turns search by meaning too, and `--live-cloud` has the
/// server count live word clouds of the corpus meanwhile. The check fails where a target is missed, a request fails or an
/// answer is wrong; with `--report` the run is held to nothing, and fails only where it cannot be made. Build with -c release
/// to measure, and measure a server of a release build.
func loadTest(_ arguments: Arguments) async throws {
    /// A line written at once: `print` holds its lines back while its output is no terminal, and a run is followed by them.
    @Sendable func say(_ line: String) { FileHandle.standardOutput.write(Data((line + "\n").utf8)) }
    guard arguments.positional.isEmpty, let raw = arguments.options["--api"], let api = URL(string: raw) else {
        throw UsageError("load-test needs --api and no other argument")
    }
    guard let accountsPath = arguments.options["--accounts"] else { throw UsageError("load-test needs --accounts, a file of names and passwords") }
    func number(_ option: String) throws -> Double? {
        guard let raw = arguments.options[option] else { return nil }
        guard let value = Double(raw), value >= 0, value.isFinite else { throw UsageError("\(option) must be a number, not \(raw)") }
        return value
    }
    var settings = LoadTest.Settings()
    if let raw = arguments.options["--readers"] {
        guard let readers = Int(raw), readers > 0 else { throw UsageError("--readers must be a whole number from 1, not \(raw)") }
        settings.readers = readers
    }
    if let raw = arguments.options["--seed"] {
        guard let seed = UInt64(raw) else { throw UsageError("--seed must be a whole number from 0, not \(raw)") }
        settings.seed = seed
    }
    if let minutes = try number("--minutes") {
        guard minutes > 0 else { throw UsageError("--minutes must be more than 0") }
        settings.duration = minutes * 60
    }
    if let seconds = try number("--warm-up") { settings.warmUp = seconds }
    if arguments.flags.contains("--no-pauses") { settings.pause = .none }
    if arguments.flags.contains("--meaning") { settings.mix.meaning = 0.5 }
    settings.countsClouds = arguments.flags.contains("--live-cloud")

    let queriesPath = try arguments.options["--queries"] ?? repository(arguments).queries.path
    let queries = try QueryList.load(URL(fileURLWithPath: queriesPath))
    let digest = ParityFormat.Digest.sha256(try Data(contentsOf: URL(fileURLWithPath: queriesPath)))
    let accounts = LoadTest.Account.read(try String(contentsOfFile: accountsPath, encoding: .utf8))
    guard let first = accounts.first else { throw UsageError("\(accountsPath) lists no account") }
    #if DEBUG
    say("a debug build: its timings are not measurements; build with -c release")
    #endif

    // What the idle server answers: kept, or asked now.
    let (status, body) = try await httpGet(api)("/api/v1/status")
    guard status == 200, let index = try JSONDecoder().decode(LoadTest.Server.self, from: body).index else {
        fail("\(raw) serves no index: its status answered \(status)")
    }
    var idle: [LoadTest.IdleAnswer] = []
    let answersFile = arguments.options["--answers"].map { URL(fileURLWithPath: $0) }
    if let answersFile, let data = try? Data(contentsOf: answersFile) {
        let kept = try JSONDecoder().decode(IdleAnswers.self, from: data)
        guard kept.index == index, kept.queries == digest else {
            fail("\(answersFile.path) holds the answers of another index or another list of queries: name another file, or remove it")
        }
        idle = kept.answers
        say("\(idle.count) queries answered by the idle server before, from \(answersFile.lastPathComponent)")
    } else {
        say("asking each of \(queries.count) queries of the idle server, one after another")
        idle = try await LoadTest.idleAnswers(queries, account: first, api: api, publicURL: arguments.options["--public-url"]) { asked in
            if asked % 100 == 0 { say("\(asked) of \(queries.count)") }
        }
        if let answersFile { try GoldenJSON.write(IdleAnswers(index: index, queries: digest, answers: idle), to: answersFile) }
    }
    say(LoadTest.idleSummary(idle))

    let outcome: LoadTest.Outcome
    do {
        outcome = try await LoadTest.run(settings, accounts: accounts, queries: queries, idle: idle, api: api,
                                         publicURL: arguments.options["--public-url"]) { say($0) }
    } catch let refusal as LoadTest.Refusal {
        fail(refusal.description)
    }
    say(outcome.report.text)
    if let out = arguments.options["--out"] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(outcome).write(to: URL(fileURLWithPath: out))
        say("wrote \(out): the report, and each of \(outcome.record.samples.count) requests")
    }
    guard !arguments.flags.contains("--report") else { return }
    guard outcome.report.passes else { fail("check 12's load is not held") }
    say("check 12's load is held: each target, no failed request and every answer right")
}

/// GET against a server's base URL, for LiveAPI: a path with its query string, answered with the
/// status and the body. A request may take 15 minutes: over the full corpus an exact-word search
/// (`=Soviet`) took more than URLSession's default minute on a server that was busy (S10).
/// A path of the API, with its query, under a server's base URL, the base's own path kept: `http://host/frus-explorer/`
/// and `/api/v1/…` give `http://host/frus-explorer/api/v1/…`, as a server under a path (FRUS_PUBLIC_URL) answers, where
/// resolving the path against the base would drop the base's path.
func apiURL(_ base: URL, _ path: String) -> URL? {
    var root = base.absoluteString
    if !root.hasSuffix("/") { root += "/" }
    return URL(string: root + path.drop { $0 == "/" })
}

func httpGet(_ base: URL) -> @Sendable (String) async throws -> LiveAPI.Response {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 900
    configuration.timeoutIntervalForResource = 3_600
    let session = URLSession(configuration: configuration)
    return { path in
        guard let url = apiURL(base, path) else { throw LiveAPI.Failure("\(path) is not a path") }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse else { throw LiveAPI.Failure("\(url.absoluteString) gave no HTTP response") }
        return (http.statusCode, data)
    }
}

/// What a server's status says of the index it serves, which a file made through its API records.
struct ServedStatus: Decodable {
    struct Index: Decodable {
        let documents: Int
        let volumes: Int
        let indexVersion: Int
        let appBuild: String?
        let exportedAt: String?
    }

    let version: String
    let index: Index?
}

/// Check 3 against a running server (S10): each query's record, read through its API with the
/// golden tool's loop, as a results file for compare-results. The file records what the server
/// says it serves, and the query list's records.
func results(_ arguments: Arguments) async throws {
    guard arguments.positional.isEmpty, let api = arguments.options["--api"], let base = URL(string: api),
          let out = arguments.options["--out"] else { throw UsageError("results takes --api <url> and --out <file>") }
    let layout = try repository(arguments)
    let queriesPath = arguments.options["--queries"] ?? layout.queries.path
    let queries = try QueryList.load(URL(fileURLWithPath: queriesPath))
    let fetch = httpGet(base)
    // Each request's time, for the slowest few, which check 3 does not compare.
    var times: [(path: String, seconds: Double)] = []
    let get: (String) async throws -> LiveAPI.Response = { path in
        let start = Date()
        defer { times.append((path, Date().timeIntervalSince(start))) }
        return try await fetch(path)
    }
    let response = try await get("/api/v1/status")
    guard response.status == 200, let index = try JSONDecoder().decode(ServedStatus.self, from: response.body).index else {
        fail("\(api) serves no index: import an export first")
    }
    let (records, anomalies) = await LiveAPI.results(queries, get: get)
    var inputs = [Provenance.recordsKey(RepositoryLayout.queriesPath): QueryList.recordDigest(queries), "served.api": api,
                  "served.documents": String(index.documents), "served.volumes": String(index.volumes)]
    inputs["served.appBuild"] = index.appBuild
    inputs["served.exportedAt"] = index.exportedAt
    let candidate = ResultsGolden(
        provenance: Provenance(tool: "frus-parity results --api", upstreamCommit: layout.upstreamCommit(),
                               appBuild: index.appBuild.flatMap { Int($0) }, indexVersion: index.indexVersion,
                               sourceDigest: try UpstreamDigest.compute(upstream: layout.upstream), inputs: inputs,
                               platform: .current()),
        queries: records)
    try GoldenJSON.write(candidate, to: URL(fileURLWithPath: out))
    let refused = records.filter { $0.error != nil }.count
    let tails = records.filter { !$0.tieTail.isEmpty }.count
    print("results: \(records.count) queries through \(api), \(refused) refused, \(tails) with ties past the 50th, over \(index.documents) documents in \(index.volumes) volumes; wrote \(out)")
    let total = times.reduce(0) { $0 + $1.seconds }
    print("information, not compared: \(times.count) requests in \(String(format: "%.0f", total)) s; the slowest:")
    for time in times.sorted(by: { $0.seconds > $1.seconds }).prefix(5) {
        print(String(format: "  %7.1f s  ", time.seconds) + (time.path.removingPercentEncoding ?? time.path))
    }
    guard anomalies.isEmpty else {
        for anomaly in anomalies { print("anomaly  \(anomaly)") }
        fail("\(anomalies.count) page(s) are not what check 3 asked for")
    }
}

/// Check 4 against a running server (S10): every row of a render folder, such as `mac-golden
/// render --tei --rows` writes, fetched as the reader's body and compared byte for byte with the
/// row's file, figure addresses mapped back.
func renderAPI(_ arguments: Arguments) async throws {
    guard arguments.positional.count == 1, let api = arguments.options["--api"], let base = URL(string: api) else {
        throw UsageError("render-api takes --api <url> and a render folder")
    }
    let directory = URL(fileURLWithPath: arguments.positional[0], isDirectory: true)
    let golden = try GoldenJSON.read(RenderGolden.self, from: directory.appendingPathComponent("manifest.json"))
    let rows = golden.rows.map { (volume: $0.volume, document: $0.document) }
    let volumes = Set(rows.map(\.volume)).sorted()
    print("information, not compared: \(golden.provenance.tool) at \(golden.provenance.upstreamCommit?.prefix(8) ?? "an unknown commit"), \(rows.count) rows in \(volumes.count) volumes, \(volumes.first ?? "") to \(volumes.last ?? "")")
    let (documents, figures) = try await LiveAPI.bodies(rows, get: httpGet(base))
    let mismatches = RenderParity.mismatches(documents, golden: golden, directory: directory)
    for mismatch in mismatches.prefix(50) { print("differs  \(mismatch)") }
    guard mismatches.isEmpty else { fail("check 4 fails: \(mismatches.count) of \(rows.count) rows differ") }
    print("check 4 through the API: \(rows.count) of \(rows.count) rows identical, \(figures.values.reduce(0, +)) figure images in \(figures.count) rows named by the server")
}

/// A section's own text against a running server: every section of every volume an export holds,
/// or of the volumes --volumes names, through the server's API, held to the kit's rule over the
/// export's rows, read through the kit's read-only open (`OwnTextCheck`). The export must be the one
/// the server serves. Each section's page is read, and each row's neighbours in the reader.
func ownText(_ arguments: Arguments) async throws {
    guard arguments.positional.count == 1, let api = arguments.options["--api"], let base = URL(string: api) else {
        throw UsageError("own-text takes --api <url> and the export the server serves")
    }
    let database = URL(fileURLWithPath: arguments.positional[0])
    guard FileManager.default.fileExists(atPath: database.path) else { fail("\(database.path) does not exist") }
    let volumes = try arguments.options["--volumes"].map { $0.split(separator: ",").map(String.init) }
        ?? OwnTextCheck.volumes(in: database)
    let pipeline = try OwnTextCheck.readOnlyPipeline(database)
    let get = httpGet(base)
    var report = OwnTextCheck.Report()
    let clock = ContinuousClock()
    let start = clock.now
    for (number, volume) in volumes.enumerated() {
        try await OwnTextCheck.check(try await OwnTextVolume(volume, pipeline: pipeline), get: get, into: &report)
        if (number + 1) % 50 == 0 { print("\(number + 1) of \(volumes.count) volumes: \(report.rows) rows, \(report.mismatches.count) differences") }
    }
    let seconds = (clock.now - start).components.seconds
    print(report.summary)
    for mismatch in report.mismatches.prefix(50) { print("differs  \(mismatch)") }
    guard report.mismatches.isEmpty else { fail("own text differs from the kit's rule in \(report.mismatches.count) places") }
    print("own text through the API is the kit's for every section, in \(seconds) s")
}

/// Check 6's samples (PLAN's S15c): highlights placed by offset over each golden row's flat text,
/// for the browser suite. Written to `--out`, never standard output, where a debug build of the kit
/// prints its parser's log.
func highlightSamples(_ arguments: Arguments) async throws {
    guard arguments.positional.isEmpty, let out = arguments.options["--out"] else {
        throw UsageError("highlight-samples takes --out <file>, such as \(HighlightSamples.path)")
    }
    let layout = try repository(arguments)
    let (golden, stale) = try RenderParity.golden(layout)
    guard stale.isEmpty else { fail(stale.joined(separator: "\n")) }
    let file = try await HighlightSamples.make(layout: layout, rows: golden.rows.map { ($0.volume, $0.document) })
    try GoldenJSON.write(file, to: URL(fileURLWithPath: out))
    print("check 6's samples: \(file.rows.count) rows, \(file.rows.map(\.samples.count).reduce(0, +)) highlights, in \(out)")
}

/// The golden spans' web cases (S15d): the RTF the codec writes for each case of
/// fixtures/rich-text/web/cases.json, beside it, for tools/mac-golden to read with the app's code.
func richTextFixtures(_ arguments: Arguments) throws {
    guard arguments.positional.isEmpty else { throw UsageError("rich-text-fixtures takes only --repo") }
    let layout = try repository(arguments)
    let count = try RichTextParity.writeWebFixtures(root: layout.root)
    print("the codec's RTF for \(count) web cases, in \(RichTextWebCases.path)'s folder")
}

/// The browser suite's Mac JSON export (S16c), as the kit writes it, with its highlight over d3's own
/// text: fixtures/import/research-export.json, which FRUSParityTests holds to this.
func importFixture(_ arguments: Arguments) async throws {
    guard arguments.positional.isEmpty else { throw UsageError("import-fixture takes only --repo") }
    let layout = try repository(arguments)
    let url = layout.root.appendingPathComponent(ImportFixtures.browserSuitePath)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try await ImportFixtures.browserSuiteFile(layout: layout).write(to: url)
    print("the browser suite's export, in \(ImportFixtures.browserSuitePath)")
}

/// A Mac JSON export imported into a store of its own, as the server's import route does it, and read
/// back as the kit's records (S16c): per type, what the file held, what became of it, and whether the
/// store holds every record as the file has it. It prints counts, ids and field names, never what a
/// record says. The store is removed afterwards, unless --keep names a folder for it.
func importCheck(_ arguments: Arguments) async throws {
    guard arguments.positional.count == 1 else { throw UsageError("import-check takes one export file") }
    let data = try Data(contentsOf: URL(fileURLWithPath: arguments.positional[0]))
    let kept = arguments.options["--keep"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    let directory = kept
        ?? FileManager.default.temporaryDirectory.appendingPathComponent("frus-import-check-\(UUID().uuidString)", isDirectory: true)
    // Removed before any exit, a failure's too: the store holds the export's records.
    let remove = { if kept == nil { try? FileManager.default.removeItem(at: directory) } }
    let outcome: ImportCheck.Outcome
    do {
        outcome = try await ImportCheck.run(data, in: directory)
    } catch {
        remove()
        throw error
    }
    remove()
    for line in ImportCheck.describe(outcome) { print(line) }
    guard outcome.comparison.isWhole else { fail("the store does not hold every record as the file has it") }
}

/// A Mac JSON export imported into a store of its own and exported again, as the server's import and
/// export routes do (S16d): per type, whether the export carries every record of the file as the file
/// has it, at the file's version, and for a file of the kit's version which keys the export writes
/// otherwise than the file. It prints counts, ids, field names and keys, never what a record says.
/// The store is removed afterwards; --out keeps the export.
func exportCheck(_ arguments: Arguments) async throws {
    guard arguments.positional.count == 1 else { throw UsageError("export-check takes one export file") }
    let data = try Data(contentsOf: URL(fileURLWithPath: arguments.positional[0]))
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("frus-export-check-\(UUID().uuidString)",
                                                                                 isDirectory: true)
    // Removed before any exit, a failure's too, since `fail` exits: the store holds the export's records.
    let outcome: ExportCheck.Outcome
    do {
        outcome = try await ExportCheck.run(data, in: directory)
    } catch {
        try? FileManager.default.removeItem(at: directory)
        throw error
    }
    try? FileManager.default.removeItem(at: directory)
    if let out = arguments.options["--out"] { try outcome.export.write(to: URL(fileURLWithPath: out), options: .atomic) }
    for line in ExportCheck.describe(outcome) { print(line) }
    guard outcome.comparison.isWhole else { fail("the export does not carry every record as the file has it") }
    if let keys = outcome.differentKeys, keys != [ResearchExport.webKey] {
        fail("the export differs from the file by more than the web's key")
    }
}

/// Check 6 on a Mac JSON export's highlights (S16c), its Swift half: each highlight's document from the
/// TEI folder `--tei`, and where the TEI matches, its selected text one of SPEC's two forms. With
/// --samples it writes the matched highlights as check 6's samples, for the browser suite's half
/// (FRUS_CHECK6_SAMPLES). It prints counts, ids and reasons, never what a highlight says.
func checkHighlights(_ arguments: Arguments) async throws {
    guard arguments.positional.count == 1, let tei = arguments.options["--tei"] else {
        throw UsageError("check-highlights takes one export file and --tei <dir>")
    }
    let layout = try repository(arguments)
    let envelope = try MacImport.envelope(of: try Data(contentsOf: URL(fileURLWithPath: arguments.positional[0])))
    let result = try await ExportHighlights.check(envelope.highlights, layout: layout, tei: URL(fileURLWithPath: tei, isDirectory: true))
    let documents = Set(envelope.highlights.map { "\($0.volumeId)/\($0.documentId)" }).count
    let volumes = Set(envelope.highlights.map(\.volumeId)).count
    print("check 6 on \(result.highlights) highlights in \(documents) documents of \(volumes) volumes:")
    print("  the TEI matches for \(result.matched): \(result.passed) pass, \(result.rawForm) of them in the raw form of before 3 July")
    print("  \(result.toReview.count) to review, which nothing moves; \(result.failures.count) fail")
    for (id, reason) in result.toReview { print("  review \(id): \(reason)") }
    for (id, reason) in result.failures { print("  FAIL \(id): \(reason)") }
    for id in result.endingOnALineBreak { print("  \(id) ends on a line break, which the kit's renderer at the pin cannot draw: left out of the samples") }
    if let out = arguments.options["--samples"] {
        try GoldenJSON.write(result.samples, to: URL(fileURLWithPath: out))
        print("  samples for the browser suite: \(result.samples.rows.count) documents, in \(out)")
    }
    guard result.failures.isEmpty else { fail("check 6 fails on \(result.failures.count) highlights") }
}

/// What `check-source-explorer --out` writes: the summary line and every finding.
struct SourceExplorerReport: Encodable {
    let summary: String
    let volumes: Int
    let result: SourceExplorerCheck.Result
}

/// Check 8 against a running server (PLAN's S22d): every source note of the volumes named, or of the three
/// fixture volumes, read from their TEI as the Source Explorer export generator reads it, resolved through the
/// server's API, and each record held to the generator's over the bundled files in --resources, the pinned
/// commit's by default (`SourceExplorerCheck`), with the API's year held first to the export's, the one rule both of
/// the app's views read since FRUS-Explorer#2025. The server must index the same volumes and read the same files.
/// `--parallel` asks that many answers at once; `--out` writes every finding.
func checkSourceExplorer(_ arguments: Arguments) async throws {
    guard let api = arguments.options["--api"], let base = URL(string: api) else {
        throw UsageError("check-source-explorer takes --api <url>")
    }
    let layout = try repository(arguments)
    let tei = arguments.options["--tei"].map { URL(fileURLWithPath: $0, isDirectory: true) } ?? layout.tei
    let resources = arguments.options["--resources"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? layout.upstream.appendingPathComponent(ParityIndex.resourcesPath)
    let volumes = arguments.positional.isEmpty ? ParityFixtures.volumes : arguments.positional
    guard Set(volumes).count == volumes.count else { throw UsageError("a volume is named twice") }
    // How many answers to ask for at once, for the full corpus's quarter of a million notes (S25b).
    let parallel = try arguments.options["--parallel"].map { value -> Int in
        guard let count = Int(value), (1...32).contains(count) else { throw UsageError("--parallel takes 1 to 32") }
        return count
    } ?? 1
    let notes = try await SourceExplorerCheck.notes(teiDirectory: tei, volumes: volumes)
    let comparator = try SourceExplorerCheck.Comparator(resources: resources)
    let get = httpGet(base)
    FileHandle.standardError.write(Data("check 8: \(notes.count) source notes of \(volumes.count) volumes, \(parallel) asked at a time\n".utf8))
    let clock = ContinuousClock()
    let started = clock.now
    var reported = 0
    let result = await SourceExplorerCheck.run(notes: notes, comparator: comparator, parallel: parallel, progress: { done, sofar in
        guard done - reported >= 10_000 || done == notes.count - sofar.withoutId else { return }
        reported = done
        let seconds = (clock.now - started).components.seconds
        FileHandle.standardError.write(Data("check 8: \(done) asked in \(seconds) s, \(sofar.differences.count) differ\n".utf8))
    }) { path in try await get(path) }
    let verdict = result.summary(volumes: volumes.count)
    // Every finding, for the record, under the verdict the run gives: the full corpus's differ by the thousand where a rule
    // is wrong.
    if let out = arguments.options["--out"] {
        let report = SourceExplorerReport(summary: verdict, volumes: volumes.count, result: result)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(report).write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    }
    for difference in result.differences.prefix(50) { print("differs  \(difference)") }
    if !result.passes { fail(verdict) }
    print(verdict)
}

/// Check 2 at full scale (PLAN's S25b): corrections made in the app, which an export carries, given to another
/// index of the same files through the kit's own calls, as a Standalone server's curator gives them
/// (`LibraryCorrections`), so that its library summary compares with the export's. It writes the index it names:
/// give it a copy.
func applyCorrections(_ arguments: Arguments) async throws {
    guard arguments.positional.count == 1, let file = arguments.options["--corrections"] else {
        throw UsageError("apply-corrections takes one database and --corrections <file.json>")
    }
    let layout = try repository(arguments)
    let resources = arguments.options["--resources"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? layout.upstream.appendingPathComponent(ParityIndex.resourcesPath)
    let database = URL(fileURLWithPath: arguments.positional[0])
    let corrections = try LibraryCorrections.read(from: URL(fileURLWithPath: file))
    let applied = try await corrections.apply(to: database, resources: resources)
    print("gave \(database.lastPathComponent) \(corrections.classifications.count) classification correction(s), "
          + "\(applied.classificationsChanged) of them changing a document, and \(applied.personCorrections) person correction(s): "
          + "\(applied.rollupsBefore) rollups before, \(applied.rollupsAfter) after")
}

/// A GET, or a POST of a form body, against a server's base URL, for checks whose routes take a form, as Citation
/// Lookup's Batch does. A request may take 15 minutes, as `httpGet`'s.
func httpFetch(_ base: URL) -> CitationCheck.Fetch {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 900
    configuration.timeoutIntervalForResource = 3_600
    let session = URLSession(configuration: configuration)
    return { path, form in
        guard let url = apiURL(base, path) else { throw LiveAPI.Failure("\(path) is not a path") }
        var request = URLRequest(url: url)
        if let form {
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded;charset=UTF-8", forHTTPHeaderField: "Content-Type")
            request.httpBody = Data(form.utf8)
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw LiveAPI.Failure("\(url.absoluteString) gave no HTTP response") }
        return (http.statusCode, data)
    }
}

/// Check 7 at full scale (PLAN's S25b): a running server's Citation Lookup held to the kit's engine over a copy of the
/// index it serves, with the pinned commit's catalogue (`CitationCheck`): the app's own citation of every catalogue
/// volume through Batch, in each style, marked and plain, row for row, and up to --per-volume documents of each volume
/// the index holds (its first, middle and last; 3 by default) by every form PLAN's S19a asks.
func checkCitations(_ arguments: Arguments) async throws {
    guard let api = arguments.options["--api"], let base = URL(string: api), let index = arguments.options["--index"] else {
        throw UsageError("check-citations takes --api <url> and --index <db>")
    }
    let layout = try repository(arguments)
    let resources = arguments.options["--resources"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? layout.upstream.appendingPathComponent(ParityIndex.resourcesPath)
    let perVolume = try arguments.options["--per-volume"].map { value -> Int in
        guard let count = Int(value), (0...3).contains(count) else { throw UsageError("--per-volume takes 0 to 3") }
        return count
    } ?? 3
    let indexURL = URL(fileURLWithPath: index)
    let kit = try CitationCheck.Kit(index: indexURL, manifest: resources.appendingPathComponent("manifest.json"),
                                    volumesDirectory: indexURL.deletingLastPathComponent())
    FileHandle.standardError.write(Data("check 7: \(kit.catalogue.count) catalogue volumes by Batch, \(perVolume) documents of each of the index's \(kit.volumes.count)\n".utf8))
    let clock = ContinuousClock()
    let started = clock.now
    let result = await CitationCheck.run(kit: kit, perVolume: perVolume, progress: { done, sofar in
        guard done % 50 == 0 || done == kit.volumes.count else { return }
        let seconds = (clock.now - started).components.seconds
        FileHandle.standardError.write(Data("check 7: \(done) volumes in \(seconds) s, \(sofar.lookups) lookups, \(sofar.differences.count) differ\n".utf8))
    }, fetch: httpFetch(base))
    if let out = arguments.options["--out"] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(CitationReport(summary: result.summary(), result: result)).write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    }
    for difference in result.differences.prefix(50) { print("differs  \(difference)") }
    for (form, volumes) in result.ownCitationsNotFirst.sorted(by: { $0.key < $1.key }) {
        print("the kit's own answer: \(form): \(volumes.count) volumes not first as themselves: \(volumes.prefix(12).joined(separator: ", "))")
    }
    for (form, volumes) in result.ownCitationsGuessed.sorted(by: { $0.key < $1.key }) {
        print("the kit's own answer: \(form): \(volumes.count) volumes first as themselves by a best guess: \(volumes.prefix(12).joined(separator: ", "))")
    }
    for miss in result.citationsNotFindingTheirDocument.prefix(20) { print("the kit's own answer: a citation not finding its document: \(miss)") }
    for split in result.ownCitationBatchesSplit { print("the kit's own answer: own citations not split one a row: \(split)") }
    guard result.passes else { fail(result.summary()) }
    print(result.summary())
}

/// Check 9's encoder half (PLAN's S27b): each query of the app's fixture of its 25 judged queries, or of
/// --fixture's, embedded through a running server's own path, Administration's embedding route, and held to
/// the fixture's vector at the app's bar, a cosine of 0.999 or more (`EmbedCheck`). The server's address must
/// be one its FRUS_PUBLIC_URL names, as from inside its network namespace; it is an admin's route.
func embed(_ arguments: Arguments) async throws {
    guard let api = arguments.options["--api"], let base = URL(string: api) else { throw UsageError("embed takes --api <url>") }
    let fixtureURL = try arguments.options["--fixture"].map { URL(fileURLWithPath: $0) }
        ?? repository(arguments).upstream.appendingPathComponent(EmbedCheck.fixturePath)
    let fixture = try EmbedCheck.Fixture(contentsOf: fixtureURL)
    let fetch = httpFetch(base)
    let shards = arguments.options["--shards"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    let result = await EmbedCheck.run(fixture: fixture, get: { path in try await fetch(path, nil) }, keepVectors: shards != nil)
    for row in result.rows {
        print(String(format: "%.6f  %3ld signs  %4ld tokens  %6.3f s  ", row.cosine, row.signsDiffering, row.tokens, row.seconds) + row.query)
    }
    for failure in result.failures { print("not embedded  \(failure)") }
    // Reported, not gated (PLAN's S31): how many of each query's ten nearest the two encoders' vectors share.
    var agreement: EmbedCheck.Agreement?
    if let shards, result.refusals.isEmpty {
        do {
            let resources = try repository(arguments).upstream.appendingPathComponent(ParityIndex.resourcesPath)
            let found = try await EmbedCheck.agreement(fixture: fixture, server: result.serverVectors, resources: resources, shards: shards)
            for row in found.rows where row.shared < min(row.fixture.count, row.server.count) {
                print("\(row.shared) of \(min(row.fixture.count, row.server.count)) nearest shared  \(row.query)")
            }
            print(found.summary())
            agreement = found
        } catch {
            // Information, never the check: a list that cannot be compared is said, and the cosines decide.
            print("the two encoders' lists were not compared: \(error)")
        }
    }
    if let out = arguments.options["--out"] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(EmbedReport(summary: result.summary(), result: result, agreement: agreement))
            .write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    }
    guard result.passes else { fail(result.summary()) }
    print(result.summary())
}

/// The web tagger's agreement with the Mac's over the fixtures (PLAN's S29c): the fixture volumes indexed by
/// the kit, each document's body text held to the one the Mac tagged, and the words, classes and lemmas
/// compared, with the words tagged a second unless --no-speed; with --model, a model's file frus-language wrote in
/// place of the one compiled in, to compare a candidate. Information: it fails only when the inputs do.
func languageReport(_ arguments: Arguments) async throws {
    guard arguments.positional.isEmpty else { throw UsageError("language-report takes no arguments") }
    let layout = try repository(arguments)
    let goldenURL = arguments.options["--golden"].map { URL(fileURLWithPath: $0) }
        ?? layout.golden.appendingPathComponent(GoldenFile.languageTags.rawValue)
    let golden = try GoldenJSON.read(LanguageTagsGolden.self, from: goldenURL)
    let scratch = FileManager.default.temporaryDirectory
        .appendingPathComponent("frus-parity-language-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: scratch) }
    let index = try await ParityIndex.build(volumes: ParityFixtures.volumes, tei: layout.tei,
                                            resources: layout.upstream.appendingPathComponent(ParityIndex.resourcesPath),
                                            database: scratch.appendingPathComponent("frus.db"))
    let documents = try await LanguageComparison.documents(golden: golden, pipeline: index.pipeline)
    var tagger = LanguageTagger.shared
    if let path = arguments.options["--model"] {
        let bytes = [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
        let shared = LanguageTagger.shared
        tagger = LanguageTagger(model: try PerceptronModel(decoding: bytes), lemmatizer: shared.lemmatizer,
                                identity: LanguageIdentity(name: shared.identity.name, rulesVersion: LanguageTagger.rulesVersion,
                                                           modelSHA256: LanguageTagger.sha256(bytes), listsSHA256: shared.identity.listsSHA256))
    }
    var report = LanguageComparison.report(documents: documents, golden: golden, tagger: tagger)
    if !arguments.flags.contains("--no-speed") { report.speed = LanguageComparison.speed(documents: documents, tagger: tagger) }
    print(report.text)
    #if DEBUG
    print("a debug build: its speed is not a measurement; build with -c release")
    #endif
    if let out = arguments.options["--out"] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(report).write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    }
}

/// The web's names against the Mac's over the fixtures (PLAN's S34f): the fixture volumes indexed by the kit, each
/// document's body text held to the one the Mac walked, the TEI's persons placed in it, and the names compared by
/// type, with the names walked a second unless --no-speed; with --names-model, a names model's file frus-language
/// wrote in place of the one compiled in, to compare a candidate; with --details, each document's text and both
/// taggers' names, a JSON line a document. Information: it fails only when the inputs do.
func namesReport(_ arguments: Arguments) async throws {
    guard arguments.positional.isEmpty else { throw UsageError("names-report takes no arguments") }
    let layout = try repository(arguments)
    let goldenURL = arguments.options["--golden"].map { URL(fileURLWithPath: $0) }
        ?? layout.golden.appendingPathComponent(GoldenFile.languageNames.rawValue)
    let golden = try GoldenJSON.read(LanguageNamesGolden.self, from: goldenURL)
    let scratch = FileManager.default.temporaryDirectory
        .appendingPathComponent("frus-parity-names-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: scratch) }
    let resources = layout.upstream.appendingPathComponent(ParityIndex.resourcesPath)
    let index = try await ParityIndex.build(volumes: ParityFixtures.volumes, tei: layout.tei, resources: resources,
                                            database: scratch.appendingPathComponent("frus.db"))
    var documents = try await NamesComparison.documents(golden: golden, pipeline: index.pipeline)
    try await NamesComparison.placeTEIPersons(in: &documents, tei: layout.tei)
    var tagger = LanguageTagger.shared
    if let path = arguments.options["--names-model"] {
        let bytes = [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
        let shared = LanguageTagger.shared
        tagger = LanguageTagger(model: shared.model, lemmatizer: shared.lemmatizer,
                                identity: LanguageIdentity(name: shared.identity.name, rulesVersion: LanguageTagger.rulesVersion,
                                                           modelSHA256: shared.identity.modelSHA256, listsSHA256: shared.identity.listsSHA256,
                                                           namesSHA256: LanguageTagger.sha256(bytes)),
                                names: try NamesModel(decoding: bytes))
    }
    var report = try NamesComparison.report(documents: documents, golden: golden, tagger: tagger, lists: resources)
    if !arguments.flags.contains("--no-speed") { report.speed = NamesComparison.speed(documents: documents, tagger: tagger) }
    print(report.text)
    #if DEBUG
    print("a debug build: its speed is not a measurement; build with -c release")
    #endif
    if let details = arguments.options["--details"] {
        try NamesComparison.details(documents: documents, tagger: tagger).write(to: URL(fileURLWithPath: details))
        print("wrote \(details)")
    }
    if let out = arguments.options["--out"] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(report).write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    }
}

/// Check 9's kernel half on the fixtures (PLAN's S26c): each vectored fixture document's ten nearest by the kit's two
/// stages on Linux, over the server's own store of the fixture volumes' shards, held to the Mac's lists, in rows,
/// order and score bits; with --out, Linux's lists in the golden file's form.
func neighbours(_ arguments: Arguments) async throws {
    guard arguments.positional.isEmpty else { throw UsageError("neighbours takes no arguments") }
    let layout = try repository(arguments)
    let linux = try await SemanticNeighbours.golden(layout: layout)
    if let out = arguments.options["--out"] {
        try GoldenJSON.write(linux, to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    }
    let goldenURL = arguments.options["--golden"].map { URL(fileURLWithPath: $0) }
        ?? layout.golden.appendingPathComponent(GoldenFile.semanticNeighbours.rawValue)
    let mac = try GoldenJSON.read(SemanticNeighboursGolden.self, from: goldenURL)
    guard mac.generation == linux.generation, mac.rerankPool == linux.rerankPool else {
        fail("the Mac's lists are of the generation \(mac.generation.prefix(8)) at a pool of \(mac.rerankPool), Linux's of \(linux.generation.prefix(8)) at \(linux.rerankPool)")
    }
    let differences = SemanticNeighboursLoop.differences(mac.anchors, linux.anchors)
    guard differences.isEmpty else { fail("check 9's kernel half fails:\n  " + differences.joined(separator: "\n  ")) }
    let neighbours = linux.anchors.reduce(0) { $0 + $1.neighbours.count }
    print("check 9's kernel half passes: \(linux.anchors.count) documents' nearest, \(neighbours) neighbours, the Mac's in rows, order and score bits, at a pool of \(linux.rerankPool) over the generation \(linux.generation.prefix(8))")
}

/// Check 9's kernel half at full scale (PLAN's S31): 600 corpus rows' ten nearest by the kit's two stages on Linux,
/// over the server's own store of all 553 shards in --shards, each held to the bundled manifest, held to the Mac's
/// lists, in rows, order and score bits; with --out, Linux's lists in the golden file's form.
func corpusNeighbours(_ arguments: Arguments) async throws {
    guard arguments.positional.isEmpty else { throw UsageError("corpus-neighbours takes no arguments") }
    guard let shards = arguments.options["--shards"] else { throw UsageError("corpus-neighbours takes --shards <dir>") }
    let layout = try repository(arguments)
    let linux = try await SemanticNeighbours.corpusLists(
        resources: layout.upstream.appendingPathComponent(ParityIndex.resourcesPath),
        shards: URL(fileURLWithPath: shards, isDirectory: true))
    if let out = arguments.options["--out"] {
        try GoldenJSON.write(linux, to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    }
    let goldenURL = arguments.options["--golden"].map { URL(fileURLWithPath: $0) }
        ?? layout.golden.appendingPathComponent(GoldenFile.semanticCorpusNeighbours.rawValue)
    let mac = try GoldenJSON.read(SemanticCorpusNeighboursGolden.self, from: goldenURL)
    guard mac.generation == linux.generation, mac.rerankPool == linux.rerankPool, mac.shardManifest == linux.shardManifest,
          mac.stride == linux.stride else {
        fail("the Mac's lists are of the generation \(mac.generation.prefix(8)) and the shard manifest \(mac.shardManifest.prefix(8)) at a pool of \(mac.rerankPool) and a stride of \(mac.stride), Linux's of \(linux.generation.prefix(8)) and \(linux.shardManifest.prefix(8)) at \(linux.rerankPool) and \(linux.stride)")
    }
    let differences = SemanticCorpusLoop.differences(mac.anchors, linux.anchors)
    guard differences.isEmpty else { fail("check 9's kernel half at full scale fails:\n  " + differences.joined(separator: "\n  ")) }
    let neighbours = linux.anchors.reduce(0) { $0 + $1.neighbours.count }
    print("check 9's kernel half at full scale passes: \(linux.anchors.count) rows' nearest, one in every \(linux.stride), \(neighbours) neighbours over all 553 shards, the Mac's in rows, order and score bits, at a pool of \(linux.rerankPool) over the generation \(linux.generation.prefix(8))")
}

/// What `embed --out` writes: the summary line, each query's row, and with --shards the two encoders' lists.
struct EmbedReport: Encodable {
    let summary: String
    let result: EmbedCheck.Result
    let agreement: EmbedCheck.Agreement?
}

/// What `check-citations --out` writes: the summary line and every finding.
struct CitationReport: Encodable {
    let summary: String
    let result: CitationCheck.Result
}

let arguments = CommandLine.arguments.dropFirst()
do {
    switch arguments.first {
    case "summarize":
        try summarize(Arguments(arguments.dropFirst(), flags: ["--any-volumes", "--library"], options: ["--golden", "--upstream-commit", "--repo"]))
    case "compare-summary":
        try compareSummary(Arguments(arguments.dropFirst()))
    case "compare-results":
        try compareResults(Arguments(arguments.dropFirst()))
    case "results":
        try await results(Arguments(arguments.dropFirst(), options: ["--api", "--out", "--queries", "--repo"]))
    case "render-api":
        try await renderAPI(Arguments(arguments.dropFirst(), options: ["--api"]))
    case "parse":
        try parse(Arguments(arguments.dropFirst()))
    case "render":
        try await render(Arguments(arguments.dropFirst(), flags: ["--full-parse"], options: ["--out", "--repo"]))
    case "index":
        try await index(Arguments(arguments.dropFirst(), flags: ["--metrics"], options: ["--tei", "--resources", "--out", "--repo"]))
    case "check-golden":
        try checkGolden(Arguments(arguments.dropFirst(), options: ["--repo"]))
    case "own-text":
        try await ownText(Arguments(arguments.dropFirst(), options: ["--api", "--volumes"]))
    case "highlight-samples":
        try await highlightSamples(Arguments(arguments.dropFirst(), options: ["--out", "--repo"]))
    case "rich-text-fixtures":
        try richTextFixtures(Arguments(arguments.dropFirst(), options: ["--repo"]))
    case "import-fixture":
        try await importFixture(Arguments(arguments.dropFirst(), options: ["--repo"]))
    case "import-check":
        try await importCheck(Arguments(arguments.dropFirst(), options: ["--keep"]))
    case "export-check":
        try await exportCheck(Arguments(arguments.dropFirst(), options: ["--out"]))
    case "check-highlights":
        try await checkHighlights(Arguments(arguments.dropFirst(), options: ["--tei", "--samples", "--repo"]))
    case "check-source-explorer":
        try await checkSourceExplorer(Arguments(arguments.dropFirst(), options: ["--api", "--tei", "--resources", "--parallel", "--out", "--repo"]))
    case "apply-corrections":
        try await applyCorrections(Arguments(arguments.dropFirst(), options: ["--corrections", "--resources", "--repo"]))
    case "check-citations":
        try await checkCitations(Arguments(arguments.dropFirst(), options: ["--api", "--index", "--per-volume", "--resources", "--out", "--repo"]))
    case "embed":
        try await embed(Arguments(arguments.dropFirst(), options: ["--api", "--fixture", "--shards", "--out", "--repo"]))
    case "language-report":
        try await languageReport(Arguments(arguments.dropFirst(), flags: ["--no-speed"], options: ["--golden", "--model", "--out", "--repo"]))
    case "names-report":
        try await namesReport(Arguments(arguments.dropFirst(), flags: ["--no-speed"],
                                        options: ["--golden", "--names-model", "--details", "--out", "--repo"]))
    case "neighbours":
        try await neighbours(Arguments(arguments.dropFirst(), options: ["--golden", "--out", "--repo"]))
    case "corpus-neighbours":
        try await corpusNeighbours(Arguments(arguments.dropFirst(), options: ["--shards", "--golden", "--out", "--repo"]))
    case "time-search":
        try await timeSearch(Arguments(arguments.dropFirst(), flags: ["--all", "--retained"],
                                       options: ["--ids", "--out", "--queries", "--resources", "--repo"]))
    case "load-test":
        try await loadTest(Arguments(arguments.dropFirst(), flags: ["--no-pauses", "--meaning", "--live-cloud", "--report"],
                                     options: ["--api", "--accounts", "--public-url", "--readers", "--minutes", "--warm-up", "--seed",
                                               "--answers", "--queries", "--out", "--repo"]))
    default:
        throw UsageError(arguments.first.map { "unknown command \($0)" } ?? "no command")
    }
} catch let error as UsageError {
    FileHandle.standardError.write(Data("frus-parity: \(error)\n\(usage)\n".utf8))
    exit(2)
} catch {
    fail("\(error)")
}
