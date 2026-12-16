// Check 12's load (docs/SPEC.md, Verification; PLAN's S36b): twenty readers at once, each signed in with an account of
// their own, searching, reading and writing for a set time with a person's pauses between, and every request timed from
// its sending to the last byte of its answer. `LoadTestReader.swift` is what a reader does; this file is the run's
// settings, its order, its record of each request, and the report.
//
// The targets are SPEC's: a keyword search's 95th percentile at most 1.5 s, a warm page's 300 ms and a facet section's
// 3 s, and no request that fails. Each is held by its 95th percentile under all the readers, by nearest rank: the
// smallest time that at least 95 in 100 of the times do not pass. The median, the 99th percentile and the slowest stand
// beside it. What each covers, so that nothing quick flatters it:
// - A keyword search is each page of results asked for, with its count: a search's first, its next, and its first again
//   after a note or a tag. One the kit refuses is quicker, and is reported apart.
// - A page is warm when the server holds its volume's parse as it is asked, which only the server knows, and says in
//   `Server-Timing`. The browser asks for a page twice, as a document is opened and at once again in its frame. The
//   second follows the first and seldom waits, so each is held to the target apart. A page that waited for its volume's
//   parse is cold: counted, its times apart. One of a section the server parses alone is warm by this, and its time is a
//   warm page's with the section's parse in it.
// - A request fails when the server answers 5xx, or refuses with a 4xx the harness did not mean to cause, when its
//   connection drops, or when no answer has come within the timeout. A failure in the warm-up is a failure too, where a
//   time in it is left out. A connection kept from an earlier request that closes before any of an answer has come is the
//   one drop the harness cannot tell: its client asks again on another, as a browser does, and the request takes longer.
//
// A run that was not made whole is not held either: every reader goes on until the time is up, each target has answers to
// hold, and something was written and read back.
//
// Beside the times, answers are checked. A search's count is the one the server gave with no one else asking, and the
// documents of its first page are the same in the same order; a facet section counts the same match; a search's run is
// recorded, which the server leaves out where it could not count it; a document's details are its own, its page names the
// version of its text, and the page in its frame is the page first read; and what a reader writes is read back, as it was
// written. No other answer is read for what it says.
//
// The order and the pauses come from a seed. The queries are check 3's, dealt to the readers in turn in an order the seed
// gives, every one once before any is dealt again; what a reader does after a search, and how long they pause, are drawn
// from generators of their own, so that a slow answer moves when a thing is asked and never what. All are drawn afresh
// for each reader's first turn of the time measured, so that it asks the same of every server, and each query, however the
// warm-up went; a turn the warm-up began goes on into it.
// A pause is the think time TPC-W gives its emulated browsers (clause 5.3 of its specification, draft D-5.5): drawn from
// a negative exponential distribution with a mean of 7 seconds, and 70 at most. It is shorter than a person who reads a
// diplomatic document takes, so the load is the heavier.

import FRUSCoreKit
import Foundation
import ParityFormat

public enum LoadTest {
    // MARK: The settings

    /// An account of the server's, which a reader signs in with.
    public struct Account: Sendable, Equatable {
        public let name: String
        public let password: String

        public init(name: String, password: String) {
            self.name = name
            self.password = password
        }

        /// The accounts a file lists, one a line: the name, a space, and the password, which may hold spaces.
        public static func read(_ text: String) -> [Account] {
            text.split(whereSeparator: \.isNewline).compactMap { line in
                let parts = line.split(separator: " ", maxSplits: 1)
                return parts.count == 2 ? Account(name: String(parts[0]), password: String(parts[1])) : nil
            }
        }
    }

    /// How long a reader waits between an answer and the next request.
    public struct Pause: Codable, Equatable, Sendable {
        /// The mean of the negative exponential distribution a pause is drawn from, in seconds; 0 for no pause.
        public var mean: Double
        /// The longest, in seconds.
        public var longest: Double
        /// How long after each word a reader types the next, in seconds, or 0 where they paste the whole: the Query Inspector
        /// asks of what the box holds whenever it has stood for 300 ms.
        public var word: Double

        public init(mean: Double, longest: Double, word: Double) {
            self.mean = mean
            self.longest = longest
            self.word = word
        }

        /// TPC-W's think time, clause 5.3: 7 seconds on average, 70 at most; and a word a second.
        public static let person = Pause(mean: 7, longest: 70, word: 1)
        /// None: each request is sent as the last is answered, the stress run's.
        public static let none = Pause(mean: 0, longest: 0, word: 0)

        func draw(_ generator: inout SeededGenerator) -> Double {
            guard mean > 0 else { return 0 }
            // In (0, 1], so that its logarithm is finite.
            return min(longest, -mean * log(1 - generator.unit()))
        }
    }

    /// How often, in one, a reader does each thing after a search that found something. Every search is followed by one
    /// of its results, opened with its page, its details and the reader's own marks on it.
    public struct Mix: Codable, Equatable, Sendable {
        /// Turns to the results' next page, where there is one.
        public var nextPage = 0.3
        /// Opens a section of the facet panel, each of the six in turn.
        public var facet = 0.5
        /// Writes on the document open, a highlight, a note, a tag or a collection's entry in turn, and reads it back.
        public var write = 0.5
        /// Turns to the document after it.
        public var nextDocument = 0.5
        /// Asks the same words by meaning, in a run that asks so.
        public var meaning = 0.0

        public init() {}
    }

    public struct Settings: Codable, Equatable, Sendable {
        public var readers = 20
        public var seed: UInt64 = 1
        /// How long the run is measured, in seconds, after `warmUp`.
        public var duration = 900.0
        /// The run's first seconds, whose times are left out: the readers arrive one after another in its first half.
        public var warmUp = 120.0
        public var pause = Pause.person
        public var mix = Mix()
        /// How long a request waits for an answer before it has failed, in seconds.
        public var timeout = 60.0
        /// Whether one more client has the server count live word clouds of the whole corpus while the readers read.
        public var countsClouds = false
        /// How many turns a reader makes at most, or nil for as many as the time allows: a test's way to end a run by what it
        /// did rather than by the clock.
        public var turns: Int?

        public init() {}
    }

    /// The times each target holds, in seconds (SPEC's check 12). A warm page's is held twice, by the page as a document is
    /// opened and by the same page in its frame.
    public enum Target: String, Codable, CaseIterable, Sendable {
        case search, warmPage, warmFrame, facet

        public var seconds: Double {
            switch self {
            case .search: 1.5
            case .warmPage, .warmFrame: 0.3
            case .facet: 3
            }
        }

        var title: String {
            switch self {
            case .search: "Keyword search, each page with its count"
            case .warmPage: "Warm page, as a document is opened"
            case .warmFrame: "Warm page, again in its frame"
            case .facet: "Facet section"
            }
        }

        /// Whether `sample` is one this target is of: an answer the server gave, of its kind.
        func covers(_ sample: Sample) -> Bool {
            guard sample.failure == nil, sample.status == 200 else { return false }
            switch self {
            case .search: return [.search, .nextPage, .searchAgain].contains(sample.operation)
            case .warmPage: return sample.operation == .page && sample.volumeHeld == true
            case .warmFrame: return sample.operation == .frame && sample.volumeHeld == true
            case .facet: return sample.operation == .facet
            }
        }
    }

    // MARK: What was asked

    /// A kind of request, in the order the report lists them.
    public enum Operation: String, Codable, CaseIterable, Sendable {
        case search, nextPage, searchAgain, inspect, explain, fallback, facet, meaning, recordSearch, lists
        case page, frame, script, details, change, highlights, summaries, notes, tags, collections, recordVisit
        case makeHighlight, makeNote, makeTag, setTags, makeCollection, addToCollection, readBack, tagList
        case signIn, shell, readiness, cloud

        var title: String {
            switch self {
            case .search: "A search's first page"
            case .nextPage: "Its next page"
            case .searchAgain: "The search again, after a note or a tag"
            case .inspect: "The Query Inspector's account of a search"
            case .explain: "Why a search found nothing"
            case .fallback: "The nearest by meaning, where it did"
            case .facet: "A facet section"
            case .meaning: "A search by meaning"
            case .recordSearch: "Recording a search"
            case .lists: "The reader's own lists, as a screen opens"
            case .page: "A document's page, checked"
            case .frame: "The page again, in its frame"
            case .script: "The page's scripts"
            case .details: "A document's details"
            case .change: "What changed since the reader marked it"
            case .highlights: "Its highlights"
            case .summaries: "Its summaries"
            case .notes: "Its notes"
            case .tags: "Its tags"
            case .collections: "Its collections"
            case .recordVisit: "Recording a visit"
            case .makeHighlight: "Making a highlight"
            case .makeNote: "Making a note"
            case .makeTag: "Making a tag"
            case .setTags: "Tagging a document"
            case .makeCollection: "Making a collection"
            case .addToCollection: "Adding to a collection"
            case .readBack: "Reading back what was written"
            case .tagList: "The reader's tags"
            case .signIn: "Signing in"
            case .shell: "Opening the app"
            case .readiness: "Whether the server is ready"
            case .cloud: "A live word cloud and its job"
            }
        }
    }

    /// One request and how it went.
    public struct Sample: Codable, Equatable, Sendable {
        /// Seconds from the run's start to its sending, below 0 for the sign-ins before it.
        public internal(set) var at: Double
        /// The reader's place, from 0; the client that has word clouds counted comes after the last.
        public let reader: Int
        public let operation: Operation
        /// Which of its kind: a facet's section, a page's document, or `exact` for a search with an exact word.
        public let detail: String?
        /// The id of the query it is of, where it is of one.
        public let query: String?
        /// From its sending to the last byte of its answer.
        public let seconds: Double
        /// The answer's status, or 0 for none.
        public let status: Int
        /// A page's: whether the server held its volume's parse, as its `Server-Timing` says.
        public let volumeHeld: Bool?
        public let bytes: Int
        /// Why it failed, with what was asked, or nil.
        public let failure: String?

        public init(at: Double, reader: Int, operation: Operation, detail: String? = nil, query: String? = nil, seconds: Double,
                    status: Int, volumeHeld: Bool? = nil, bytes: Int = 0, failure: String? = nil) {
            self.at = at
            self.reader = reader
            self.operation = operation
            self.detail = detail
            self.query = query
            self.seconds = seconds
            self.status = status
            self.volumeHeld = volumeHeld
            self.bytes = bytes
            self.failure = failure
        }
    }

    /// What the server answered for a query with no one else asking: what the answers under the load are held to.
    public struct IdleAnswer: Codable, Equatable, Sendable {
        public let id: String
        /// The match's count, or nil where the kit refuses the query.
        public let total: Int?
        /// The first page's documents, `volume/document`, in order.
        public let first: [String]
        public let seconds: Double
        /// Whether it applies an exact word, which the kit filters each candidate's text for.
        public let exact: Bool

        public init(id: String, total: Int?, first: [String], seconds: Double, exact: Bool) {
            self.id = id
            self.total = total
            self.first = first
            self.seconds = seconds
            self.exact = exact
        }
    }

    // MARK: The order

    /// SplitMix64: the run's order and pauses, the same from one seed on every platform.
    struct SeededGenerator: Sendable {
        private var state: UInt64

        init(seed: UInt64) { state = seed }

        /// A reader's generator for one purpose, so that no draw for one moves another's.
        init(seed: UInt64, reader: Int, purpose: UInt64) {
            var mixed = SeededGenerator(seed: seed &+ UInt64(reader) &* 0x1_0000_0001 &+ purpose &* 0x1000_0000_0001)
            self.init(seed: mixed.next())
        }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        /// In [0, 1), with 53 bits.
        mutating func unit() -> Double { Double(next() >> 11) * 0x1.0p-53 }

        /// In `0..<count`.
        mutating func index(_ count: Int) -> Int { Int(next() % UInt64(max(1, count))) }

        /// True `probability` times in one.
        mutating func chance(_ probability: Double) -> Bool { unit() < probability }

        mutating func shuffled<T>(_ items: [T]) -> [T] {
            var items = items
            guard items.count > 1 else { return items }
            for place in stride(from: items.count - 1, to: 0, by: -1) { items.swapAt(place, index(place + 1)) }
            return items
        }
    }

    /// The places, in the query list, of the queries a reader asks, in order: round after round of the whole list, each in
    /// an order the seed gives, dealt to the readers in turn.
    struct Deal: Sendable {
        let seed: UInt64
        let queries: Int
        let readers: Int
        let reader: Int
        /// What the order is drawn for, as a generator's purpose is.
        let purpose: UInt64
        private var asked = 0
        private var round = -1
        private var order: [Int] = []

        init(seed: UInt64, queries: Int, readers: Int, reader: Int, purpose: UInt64 = 7) {
            self.seed = seed
            self.queries = queries
            self.readers = readers
            self.reader = reader
            self.purpose = purpose
        }

        mutating func next() -> Int {
            let place = asked * readers + reader
            asked += 1
            if place / queries != round {
                round = place / queries
                var generator = SeededGenerator(seed: seed, reader: round, purpose: purpose)
                order = generator.shuffled(Array(0..<queries))
            }
            return order[place % queries]
        }
    }

    // MARK: The figures

    /// The times of one kind of request, in seconds, each percentile by nearest rank.
    public struct Distribution: Codable, Equatable, Sendable {
        public let count: Int
        public let median: Double
        public let p95: Double
        public let p99: Double
        public let slowest: Double

        /// Nil for no times.
        public init?(_ times: [Double]) {
            let sorted = times.sorted()
            guard let last = sorted.last else { return nil }
            func percentile(_ share: Double) -> Double {
                sorted[max(0, min(sorted.count, Int((share * Double(sorted.count)).rounded(.up))) - 1)]
            }
            count = sorted.count
            median = percentile(0.5)
            p95 = percentile(0.95)
            p99 = percentile(0.99)
            slowest = last
        }
    }

    /// One line of the report.
    public struct Row: Codable, Equatable, Sendable {
        public let title: String
        public let times: Distribution
    }

    /// One target, and what it measured.
    public struct Gate: Codable, Equatable, Sendable {
        public let target: Target
        public let seconds: Double
        /// Nil where the run asked for none, which holds nothing.
        public let times: Distribution?
        public var held: Bool { times.map { $0.p95 <= seconds } ?? false }
    }

    /// What the server says of itself and its index (`GET /api/v1/status`).
    public struct Server: Codable, Equatable, Sendable {
        public struct Index: Codable, Equatable, Sendable {
            public let documents: Int
            public let volumes: Int
            public let indexVersion: Int
            public let appBuild: String?
        }

        public struct Semantic: Codable, Equatable, Sendable {
            public let searchByMeaning: Bool
        }

        public let version: String
        public let index: Index?
        public let semantic: Semantic?

        /// Whether it searches by meaning, which the browser asks before it offers to.
        var searchesByMeaning: Bool { semantic?.searchByMeaning == true }
    }

    /// A search of the report's, and what it took.
    public struct Slow: Codable, Equatable, Sendable {
        public let query: String
        public let seconds: Double
    }

    /// What a run found.
    public struct Report: Codable, Equatable, Sendable {
        public let settings: Settings
        public let server: Server?
        public let gates: [Gate]
        public let beside: [Row]
        public let operations: [Row]
        public let coldPages: Distribution?
        /// The pages whose answer does not say whether the server held the volume.
        public let pagesUnsaid: Int
        /// Every request of the run, and those measured.
        public let requests: Int
        public let measured: Int
        public let bytes: Int
        public let failures: [String]
        /// How many queries the server answers, and those of them no search measured was of.
        public let answerable: Int
        public let unmeasured: [String]
        /// The slowest searches measured, the slowest first.
        public let slowest: [Slow]
        /// How many answers were checked, and what was wrong.
        public let checked: Int
        public let wrong: [String]
        /// How many writes were read back, and those that were not.
        public let readBack: Int
        public let notReadBack: [String]
        /// The pauses drawn within the time measured, and how late the harness woke from them, which says whether it kept up.
        public let pauses: Distribution?
        public let wakes: Distribution?
        public let clouds: [String]
        /// How many of the readers went on until the time was up.
        public let toTheEnd: Int

        /// Whether the readers' run is held: each target, every request answered, every answer right, and the run made whole.
        public var passes: Bool { gates.allSatisfy(\.held) && isRight && isWhole }
        /// Whether every request was answered, every answer right and every write there, whatever it took.
        public var isRight: Bool { failures.isEmpty && wrong.isEmpty && notReadBack.isEmpty }
        /// Whether each reader went on until the time was up, or was told how many turns to make, and answers were checked and
        /// writes read back.
        public var isWhole: Bool { (settings.turns != nil || toTheEnd == settings.readers) && checked > 0 && readBack > 0 }
    }

    /// A run's report, and the record it is made from.
    public struct Outcome: Codable, Sendable {
        public let report: Report
        public let record: Record
    }

    /// What a run recorded, from which the report is made.
    public struct Record: Codable, Sendable {
        /// When it began, in seconds since 1970, by which what the server's container used is told from what came before.
        public var began = 0.0
        public var samples: [Sample] = []
        /// The queries the idle server answered, which it did not refuse.
        public var answerable: [String] = []
        public var checked = 0
        public var wrong: [String] = []
        public var readBack = 0
        public var notReadBack: [String] = []
        /// Each pause: when it began, how long it was to be, and how late the reader woke from it.
        public var pauses: [PauseTaken] = []
        public var clouds: [String] = []
        /// When each reader stopped, in seconds from the run's start.
        public var stopped: [Double] = []

        public init() {}
    }

    public struct PauseTaken: Codable, Equatable, Sendable {
        public let at: Double
        public let seconds: Double
        public let late: Double
    }

    /// The report of a run: the times of the requests sent after the warm-up and before the end, and every failure and
    /// wrong answer of the whole run.
    public static func report(_ record: Record, settings: Settings, server: Server?) -> Report {
        let window = settings.warmUp..<(settings.warmUp + settings.duration)
        let measured = record.samples.filter { window.contains($0.at) }
        func times(_ covers: (Sample) -> Bool) -> Distribution? { Distribution(measured.filter(covers).map(\.seconds)) }
        func row(_ title: String, _ covers: (Sample) -> Bool) -> Row? { times(covers).map { Row(title: title, times: $0) } }
        func answered(_ sample: Sample) -> Bool { sample.failure == nil }
        let isPage: (Sample) -> Bool = { $0.operation == .page || $0.operation == .frame }
        let searches = measured.filter(Target.search.covers)
        let asked = Set(searches.compactMap(\.query))

        var beside = [
            row("Searches with an exact word") { Target.search.covers($0) && $0.detail == exactDetail },
            row("The other searches") { Target.search.covers($0) && $0.detail != exactDetail },
            row("Searches the kit refuses") { $0.operation == .search && answered($0) && $0.status != 200 },
            row("Warm pages, both loads together") { Target.warmPage.covers($0) || Target.warmFrame.covers($0) },
            row("Cold pages, the parse waited for") { isPage($0) && answered($0) && $0.volumeHeld == false },
        ]
        beside += Set(measured.filter { $0.operation == .facet }.compactMap(\.detail)).sorted().map { section in
            row("Facet section: \(section)") { Target.facet.covers($0) && $0.detail == section }
        }
        return Report(
            settings: settings, server: server,
            gates: Target.allCases.map { Gate(target: $0, seconds: $0.seconds, times: times($0.covers)) },
            beside: beside.compactMap { $0 },
            operations: Operation.allCases.compactMap { operation in row(operation.title) { $0.operation == operation && answered($0) } },
            coldPages: times { isPage($0) && answered($0) && $0.volumeHeld == false },
            pagesUnsaid: measured.count { isPage($0) && answered($0) && $0.volumeHeld == nil },
            requests: record.samples.count, measured: measured.count, bytes: measured.reduce(0) { $0 + $1.bytes },
            failures: record.samples.compactMap(\.failure), answerable: record.answerable.count,
            unmeasured: record.answerable.filter { !asked.contains($0) },
            slowest: searches.sorted { $0.seconds > $1.seconds }.prefix(5).map { Slow(query: $0.query ?? "?", seconds: $0.seconds) },
            checked: record.checked, wrong: record.wrong, readBack: record.readBack, notReadBack: record.notReadBack,
            pauses: Distribution(record.pauses.filter { window.contains($0.at) }.map(\.seconds)),
            wakes: Distribution(record.pauses.filter { window.contains($0.at) }.map(\.late)), clouds: record.clouds,
            toTheEnd: record.stopped.count { $0 >= window.upperBound })
    }

    /// What a search with an exact word is marked by.
    static let exactDetail = "exact"

    /// What each search took on the idle server, one after another.
    public static func idleSummary(_ answers: [IdleAnswer]) -> String {
        let found = answers.filter { $0.total != nil }
        let rows = [("Searches, one at a time", found), ("of them with an exact word", found.filter(\.exact))]
        return ([heading] + rows.compactMap { title, answers in Distribution(answers.map(\.seconds)).map { line(title, $0) } }
            + ["\(answers.count - found.count) of the \(answers.count) are refused by the kit"]).joined(separator: "\n")
    }
}

// MARK: - The report in words

extension LoadTest.Report {
    /// The report as it is printed: the targets first, then what is beside them, each kind of request, and what went wrong.
    public var text: String {
        var lines: [String] = []
        let pace = settings.pause.mean > 0
            ? "pauses of \(LoadTest.number(settings.pause.mean)) s on average, \(LoadTest.number(settings.pause.longest)) at most"
            : "no pauses, each request sent as the last is answered"
        lines.append("\(settings.readers) readers for \(LoadTest.length(settings.duration)) after \(LoadTest.length(settings.warmUp)) of warm-up; seed \(settings.seed); \(pace)")
        if let server {
            let index = server.index.map {
                "\(LoadTest.grouped($0.documents)) documents in \(LoadTest.grouped($0.volumes)) volumes, index version \($0.indexVersion)\($0.appBuild.map { ", build \($0)" } ?? "")"
            } ?? "no index"
            lines.append("server \(server.version); \(index)")
        }
        lines.append("")
        lines.append(LoadTest.heading)
        for gate in gates {
            guard let times = gate.times else {
                lines.append("\(gate.target.title): none was asked for, so nothing is held")
                continue
            }
            lines.append(LoadTest.line(gate.target.title, times)
                + "   p95 ≤ \(LoadTest.number(gate.seconds)) s   \(gate.held ? "held" : "MISSED")")
        }
        lines.append("Failed requests: \(failures.count) of \(LoadTest.grouped(requests))   \(failures.isEmpty ? "held" : "MISSED")")
        lines.append(checked == 0 ? "Answers checked: NONE"
            : "Answers checked: \(LoadTest.grouped(checked)), \(wrong.isEmpty ? "every one right" : "\(wrong.count) WRONG")")
        lines.append(readBack == 0 ? "Writes read back: NONE"
            : "Writes read back: \(LoadTest.grouped(readBack)), \(notReadBack.isEmpty ? "every one there" : "\(notReadBack.count) MISSING")")
        lines.append("Readers: " + (settings.turns.map { "each told to make \($0) turns" }
            ?? (toTheEnd == settings.readers ? "each of the \(settings.readers) went on until the time was up"
                : "ONLY \(toTheEnd) of the \(settings.readers) went on until the time was up")))
        // A short run leaves hundreds, which its record names.
        let named = unmeasured.count > 12 ? unmeasured.prefix(10) + ["\(unmeasured.count - 10) more"] : unmeasured
        lines.append("Queries measured: " + (unmeasured.isEmpty ? "each of the \(answerable) the kit does not refuse"
            : "\(answerable - unmeasured.count) of the \(answerable) the kit does not refuse, and not " + named.joined(separator: ", ")))
        if !slowest.isEmpty {
            lines.append("The slowest searches: " + slowest.map { "\($0.query) \(LoadTest.time($0.seconds).trimmingCharacters(in: .whitespaces))" }.joined(separator: ", "))
        }
        lines.append("")
        lines.append("beside the targets:")
        lines += beside.map { LoadTest.line($0.title, $0.times) }
        if pagesUnsaid > 0 { lines.append("\(pagesUnsaid) pages came without saying whether the server held their volume, and count as neither") }
        lines.append("")
        lines.append("each kind of request:")
        lines += operations.map { LoadTest.line($0.title, $0.times) }
        let perSecond = settings.duration > 0 ? Double(measured) / settings.duration : 0
        lines.append("\(LoadTest.grouped(measured)) requests measured, \(String(format: "%.1f", perSecond)) a second, \(String(format: "%.1f", Double(bytes) / 1_000_000)) MB")
        if let pauses, let wakes {
            lines.append(String(format: "%d pauses, %.1f s at the median and %.1f at the longest; the harness woke from them %.0f ms late at the 95th percentile", pauses.count, pauses.median, pauses.slowest, wakes.p95 * 1_000))
        }
        lines += settings.countsClouds && clouds.isEmpty ? ["no live word cloud was counted"] : clouds
        for (title, problems) in [("failed", failures), ("wrong", wrong), ("not read back", notReadBack)] where !problems.isEmpty {
            lines.append("")
            lines.append("\(title):")
            lines += problems.prefix(20).map { "  " + $0 }
            if problems.count > 20 { lines.append("  and \(problems.count - 20) more") }
        }
        return lines.joined(separator: "\n")
    }
}

extension LoadTest {
    static let titleWidth = 44
    static let heading = "".padding(toLength: titleWidth, withPad: " ", startingAt: 0) + "     n    median       p95       p99   slowest"

    static func line(_ title: String, _ times: Distribution) -> String {
        let name = title.count < titleWidth ? title.padding(toLength: titleWidth, withPad: " ", startingAt: 0) : title + " "
        return name + String(format: "%6d", times.count) + [times.median, times.p95, times.p99, times.slowest].map(time).joined()
    }

    /// A time in ten columns: in milliseconds below a second.
    static func time(_ seconds: Double) -> String {
        let text = seconds < 1 ? String(format: "%.0f ms", seconds * 1_000) : String(format: "%.2f s", seconds)
        return String(repeating: " ", count: max(1, 10 - text.count)) + text
    }

    /// A number of seconds without a needless fraction.
    static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }

    static func length(_ seconds: Double) -> String {
        seconds >= 60 && seconds.truncatingRemainder(dividingBy: 60) == 0 ? "\(Int(seconds / 60)) min" : "\(number(seconds)) s"
    }

    static func grouped(_ value: Int) -> String {
        var digits = String(value)
        var place = digits.count - 3
        while place > 0 {
            digits.insert(",", at: digits.index(digits.startIndex, offsetBy: place))
            place -= 3
        }
        return digits
    }
}
