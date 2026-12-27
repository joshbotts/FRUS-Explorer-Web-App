// Person Analytics (PLAN's S24g): the most-mentioned people of a year range, the mention trajectories of up to five
// people, the relationship of two, and the co-mention network around one, as the app's `PersonAnalyticsView` and
// `PersonCoMentionGraphView` show them. Every query is the kit's `PersonMentionStore` over the served index
// (`topPeopleByMentions(inYearRange:)`, `mentioningDocumentTrajectories`, `datedDocumentTotalsByYear`,
// `datedYearsInTaggedVolumes`, `coMentionTimeline`), in the order the view asks them; the
// trajectory and relationship maths are the kit's `PersonAnalyticsMath` and `PersonRelationshipMath`, which count a decade
// whole (`WholeDecades`) and bring a person's line to zero or break it (`ChartLine`), the network's nodes, edges, partners
// and cap the kit's `PersonCoMentionNetwork` (FRUS-Explorer#1899), the tables the kit's `AnalyticsChartTables` and the
// method block the kit's `AnalyticsProvenance`, built with its caveats by the kit's `PersonAnalyticsExport` as the view's
// exports build it since FRUS-Explorer#2181, all compiled from the submodule. What the view decides between them is
// mirrored here under the view's names and held to the app's source by `PersonAndCrossReferenceMirrorParityTests`: the two
// caps, the year range and `yearRangeIsCustom`, `trajectoryPoints`, `trajectoryLines`, `decadesAreCut`, `chartYears`,
// `trajectoryExportSeries`, `relationshipPoints`, the period's name, and the words, `PersonAnalyticsCopy`'s among them.
// Each series is computed once for its index and kept (`ServedIndex.personAnalytics`).
//
// The web's own: the browser shows a chart and its table at once, so the view's chart or table mode is not asked for;
// the comparison is the address's, so a person added or removed is a new request; and the network's focus is the
// browser's, the ranking's first person until the reader picks one, as the app's `PersonNetworkFocus` seeds it. The
// caption under the scope bar that counts the volumes tagging their people (`PeopleTaggingCaption`) is not here.
//
// Two more since PLAN's S42a. The add field and the focus search find a person by any spelling a volume prints
// (PersonNames.swift), where the view's `rollupsMatchingName` finds them by their own name alone, until FRUS-Explorer#2350
// is mended. And an address keeps each person's name beside their number, `people=25+Kissinger%2C+Henry+A.`, since the index
// numbers everyone again as its volumes and its people change: each is found again by both as a search's person is
// (`SearchPerson`), and someone the volumes here list no one by the name of is left out and said to be, never replaced by
// whoever has their number now. A number alone, as every address had it before, is for whoever has it now.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

// MARK: - The answers

/// The Trends half of the app's Person Analytics for a year range, a scope and a comparison: the ranking, the
/// trajectories and, for two people, their relationship, each with its table and words.
public struct PersonAnalyticsAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    public var years: Years
    /// The x-axis of both charts over time: the years asked, or whole decades with room for the marks at each end
    /// (`chartYears`).
    public var chartYears: Span
    public var scope: CorpusAnalyticsAnswer.Scope
    public var ranking: Ranking
    public var comparison: Comparison
    /// The relationship of the two people compared, or nil unless exactly two are.
    public var relationship: Relationship?

    public struct Years: Codable, Equatable, Sendable {
        public var start: Int
        public var end: Int
        /// Whether the range is narrowed away from 1861 to the corpus's last year (`yearRangeIsCustom`).
        public var isCustom: Bool
    }

    /// Years from one to another, both drawn.
    public struct Span: Codable, Equatable, Sendable {
        public var start: Int
        public var end: Int
    }

    /// An empty state's title and words (`ContentUnavailableView`).
    public struct Words: Codable, Equatable, Sendable {
        public var title: String
        public var detail: String
    }

    /// Most-Mentioned People: the people named in the most dated documents within the range.
    public struct Ranking: Codable, Equatable, Sendable {
        public var heading: String
        public var subtitle: String
        public var rows: [Row]
        public var empty: Words?
        /// Whether the ranking is empty because the index lists no person yet, in any year, while this server is indexing
        /// volumes (`listsNoOne` and `AppState.isGatheringPeople`): the page then says *Still Gathering People*.
        public var gathering: Bool
        /// What the page says under the chart: that few volumes tag people for the years before 1952, where the range
        /// reaches back that far.
        public var notes: [String]
        public var table: CorpusAnalyticsAnswer.Table

        public struct Row: Codable, Equatable, Sendable {
            public var rollupId: Int
            public var name: String
            /// The chart's axis label, the name told apart from another rollup's of the same name.
            public var axisLabel: String
            /// The dated documents that name the person, each once however often it does.
            public var documents: Int
            /// "12 documents", a bar's value for a screen reader.
            public var documentsLabel: String
        }
    }

    /// Mention Trajectories: the dated documents that name each compared person, or their share of all dated documents, by
    /// year or decade.
    public struct Comparison: Codable, Equatable, Sendable {
        public var heading: String
        /// The people compared, in the order the request names them, by the numbers and the names the index has for them
        /// now, which can be others than the request's. Two of the request's whom a curator has since merged are one.
        public var people: [Person]
        /// The request's numbers of the people the index does not hold, who are left out of the comparison, where a refusal
        /// would leave the page nothing to show: a volume removed since, or a number no one has now, leaves them.
        public var missing: [Int]
        /// The sentence that names the people left out and says why, or nil when no one is, or the request gives their numbers
        /// alone.
        public var missingNote: String?
        /// Whether the comparison holds its five, and the sentence the add field says then.
        public var atCap: Bool
        public var capNote: String
        /// The prompt shown while no one is compared.
        public var prompt: String
        public var isNormalized: Bool
        public var byDecade: Bool
        /// Year or Decade, the period column's name.
        public var periodLabel: String
        public var xAxisLabel: String
        public var valueAxisLabel: String
        /// A mark for each year, or decade, with documents that name the person (`trajectoryPoints`).
        public var points: [Point]
        /// The lines between the marks, in the order the people were added (`trajectoryLines`).
        public var lines: [LinePoint]
        public var empty: Words?
        public var caption: String
        /// What the page says under the caption: that a decade counts whole, where the years asked cut one, and that few
        /// volumes tag people for the years before 1952, where the range reaches back that far.
        public var notes: [String]
        public var table: CorpusAnalyticsAnswer.Table

        public struct Person: Codable, Hashable, Sendable {
            public var rollupId: Int
            public var name: String

            init(rollupId: Int, name: String) {
                self.rollupId = rollupId
                self.name = name
            }

            /// The person `search` is for, by the number and the name the index has for them now, or nil where it finds no one.
            init?(_ search: SearchPerson) {
                guard search.standing == .found, let number = search.parameters.personRollupId, let name = search.name else { return nil }
                self.init(rollupId: number, name: name)
            }
        }

        public struct Point: Codable, Equatable, Sendable {
            public var rollupId: Int
            public var name: String
            public var period: Int
            public var value: Double
        }

        /// A point of a person's line: at zero where a volume that tags people has a dated document and none names them.
        public struct LinePoint: Codable, Equatable, Sendable {
            public var rollupId: Int
            public var name: String
            public var period: Int
            public var value: Double
            /// Its stretch of the line, apart from every other person's. The line breaks between two stretches, where no
            /// volume that tags people has a dated document.
            public var stretch: String
        }
    }

    /// Relationship Dynamics: the dated documents that tag both people compared, by year or decade.
    public struct Relationship: Codable, Equatable, Sendable {
        public var heading: String
        public var subtitle: String
        public var xAxisLabel: String
        public var valueAxisLabel: String
        public var points: [Point]
        public var empty: Words?
        public var caption: String
        /// What the page says under the caption: that a decade counts whole, where the years asked cut one.
        public var notes: [String]
        public var table: CorpusAnalyticsAnswer.Table

        public struct Point: Codable, Equatable, Sendable {
            public var period: Int
            public var coMentions: Int
        }
    }
}

/// The people a typed name finds, for the add field and the focus search (PersonNames.swift).
public struct PersonAnalyticsMatches: Codable, Equatable, Sendable, ResponseEncodable {
    public var people: [Person]
    /// Whether the index has yet to gather the people its volumes list, so that it finds no one by any name.
    public var gathering: Bool

    public struct Person: Codable, Equatable, Sendable {
        public var rollupId: Int
        public var name: String
        /// The spelling a volume prints that has the words typed, where their own name lacks them.
        public var printedSpelling: String?
        /// Mentions across the whole corpus, the rollup's own count.
        public var mentions: Int
    }

    init(_ names: PersonNames) {
        people = names.people.map {
            Person(rollupId: $0.person.rollupId ?? 0, name: $0.person.entry.name, printedSpelling: $0.printedSpelling,
                   mentions: $0.person.mentionCount)
        }
        gathering = names.gathering
    }
}

/// The co-mention network around one person (CA-8): the focus and their partners, the kit's choice, with the edges
/// among them and the words the app's graph says.
public struct PersonNetworkAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    public var focus: Node
    /// `graph`, or `empty` when the focus is co-mentioned with no one.
    public var state: String
    public var empty: PersonAnalyticsAnswer.Words?
    /// The focus first, then the partners, most shared documents first (`partners`).
    public var nodes: [Node]
    public var edges: [Edge]
    /// The probe's count, a lower bound once the cap bites (#1385), and whether it did.
    public var totalPartnerCount: Int
    public var capApplied: Bool
    /// The legend's sentence: the cap's disclosure, or that every partner is shown.
    public var footer: String

    public struct Node: Codable, Equatable, Sendable {
        public var rollupId: Int
        public var name: String
        /// The name cut to sixteen characters at a word's end (`GraphNodeLabels.shortLabel`), as the canvas labels it.
        public var label: String
        public var sharedWithFocus: Int
        public var isFocus: Bool
        /// "12 shared documents with Kennan, George F.", the node's value for a screen reader; nil for the focus.
        public var accessibilityValue: String?
        /// "12 shared documents with …", the info dock's line; nil for the focus.
        public var sharedLine: String?
    }

    public struct Edge: Codable, Equatable, Sendable {
        public var a: Int
        public var b: Int
        public var sharedDocuments: Int
        /// Whether the edge meets the focus, drawn in the accent colour as a spoke.
        public var isSpoke: Bool
    }
}

// MARK: - The request

/// What a request asks: the years, the scope, the people compared in the order added, the decade switch and the values.
struct PersonAnalyticsAsk: Sendable, Equatable {
    var start: Int
    var end: Int
    var scope: CorpusAnalyticsAsk.ResolvedScope
    /// The people the request names, as its address keeps them.
    var kept: [KeptPerson] = []
    /// Those of them the index holds, by the numbers and the names it has for them now, each once.
    var people: [PersonAnalyticsAnswer.Comparison.Person]
    /// Those it does not hold.
    var missing: [KeptPerson] = []
    /// Whether that is since it has gathered no one at all yet, and not since its volumes list no one by their names.
    var gatheredNoOne = false
    var byDecade: Bool
    var normalization: PersonTrajectoryNormalization

    /// The request with the people it keeps found among `people`, by the one rule a search's person is found by.
    func finding(among people: PersonMentionStore) async throws -> PersonAnalyticsAsk {
        var found = self
        found.people = []
        found.missing = []
        found.gatheredNoOne = false
        for each in kept {
            let search = try await SearchPerson.find(each, among: people)
            guard let person = PersonAnalyticsAnswer.Comparison.Person(search) else {
                found.missing.append(each)
                if search.standing == .notGathered { found.gatheredNoOne = true }
                continue
            }
            // Two kept people whom a curator has since merged are one.
            if !found.people.contains(where: { $0.rollupId == person.rollupId }) { found.people.append(person) }
        }
        return found
    }

    /// What `run` gives for the request with its people found among `people`, and over again where they are found otherwise
    /// once it has run, as `SearchPerson.running(_:among:_:)` has it of a search: a Standalone server can number everyone
    /// again meanwhile, and one person's documents would be drawn under another's name.
    func running<Answer>(among people: PersonMentionStore,
                         _ run: (PersonAnalyticsAsk) async throws -> Answer) async throws -> Answer {
        var ask = try await finding(among: people)
        while true {
            let answer = try await run(ask)
            let now = try await finding(among: people)
            if now == ask { return answer }
            ask = now
        }
    }
}

/// What the kept series are kept by. A person is their number and their name, since on a Standalone server the number can
/// come to be someone else's before the stack that keeps the series is opened again.
enum PersonSeriesKey: Hashable, Sendable {
    typealias Person = PersonAnalyticsAnswer.Comparison.Person

    case ranking(ClosedRange<Int>, scope: [String]?)
    case trajectories([Person], scope: [String]?)
    case totals(scope: [String]?)
    case taggedYears(scope: [String]?)
    case relationship(Person, Person, scope: [String]?)
    case network(Person, scope: [String]?)
}

/// A kept series of Person Analytics.
enum PersonSeries: Sendable {
    case ranking([PersonMentionRanking])
    case trajectories([Int: [Int: Int]])
    case totals([Int: Int])
    case taggedYears(Set<Int>)
    case relationship([Int: Int])
    case network(nodes: [PersonCoMentionNode], totalPartnerCount: Int, edges: [PersonCoMentionEdge])
}

enum PersonAnalyticsRoutes {
    /// The parameters each route takes.
    static let parameters: Set<String> = ["from", "to", "people", "decade", "values",
                                          "subseries", "volume", "topic", "subtopic", "volumes", "scopeLabel"]
    static let scopeParameters: Set<String> = ["subseries", "volume", "topic", "subtopic", "volumes", "scopeLabel"]

    static func add(to router: Router<APIRequestContext>, provider: ServedIndexProvider, resources: ServerResources,
                    indexer: LibraryIndexer? = nil) {
        router.get("/api/v1/analytics/people") { request, _ -> PersonAnalyticsAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters)
            // Asked before the index is, as the People list asks it (`PeopleRoutes`).
            let gathering = await PeopleRules.isGathering(indexer)
            let served = try await provider.served()
            let ask = try ask(query, served: served, resources: resources)
            var answer = try await ask.running(among: served.persons) { try await Self.answer($0, served: served, resources: resources) }
            if gathering, answer.ranking.rows.isEmpty { answer.ranking.gathering = try await isStillFilled(ask, served: served) }
            withExtendedLifetime(served) {}
            return answer
        }
        router.get("/api/v1/analytics/people/search") { request, _ -> PersonAnalyticsMatches in
            let name = try PersonNames.typed(request.uri.query)
            let served = try await provider.served()
            let found = try await PersonNames.matching(name, among: served.persons)
            withExtendedLifetime(served) {}
            return PersonAnalyticsMatches(found)
        }
        router.get("/api/v1/analytics/people/network") { request, _ -> PersonNetworkAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(scopeParameters.union(["focus"]))
            let served = try await provider.served()
            guard let raw = try query.single("focus") else { throw APIProblem.invalidParameter("focus", "a network is centred on a person") }
            let focus = try kept(raw, parameter: "focus")
            let scope = try CorpusAnalyticsRoutes.scope(query, served: served, resources: resources)
            // The person is found again after the network is read, as a comparison's people are (`PersonAnalyticsAsk.running`).
            var person = try await person(focus, served: served)
            while true {
                let answer = try await network(focus: person, scope: scope, served: served)
                let now = try await self.person(focus, served: served)
                withExtendedLifetime(served) {}
                if now == person { return answer }
                person = now
            }
        }
        router.get("/api/v1/analytics/people/export") { request, _ -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters.union(["chart", "timeZone"]))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let chart = try query.choice("chart", among: PersonAnalyticsChart.allCases) ?? .ranking
            let served = try await provider.served()
            let (ask, answer) = try await ask(query, served: served, resources: resources).running(among: served.persons) {
                ($0, try await Self.answer($0, served: served, resources: resources))
            }
            let now = Date()
            withExtendedLifetime(served) {}
            let (table, provenance) = try export(chart, ask: ask, answer: answer,
                                                 indexedVolumes: resources.indexedVolumes(served.indexedVolumeIds),
                                                 figure: false, timeZone: timeZone, date: now)
            let csv = table.provenancedCSV(provenance, for: CorpusAnalyticsRoutes.host(timeZone: timeZone))
            return AnalyticsFigures.csv(csv, name: CorpusAnalyticsRoutes.filenameStem(title: provenance.figureTitle, date: now, timeZone: timeZone))
        }
        router.get("/api/v1/analytics/people/plate") { request, _ -> AnalyticsPlate in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters.union(["chart", "timeZone"]))
            let timeZone = try AnalyticsFigures.timeZone(query)
            let chart = try query.choice("chart", among: PersonAnalyticsChart.allCases) ?? .ranking
            // The app exports the ranking and the trajectories as figures, and the relationship as a CSV alone.
            guard chart != .relationship else {
                throw APIProblem(.notFound, code: "NOTHING_TO_EXPORT", detail: "The relationship is exported as a CSV alone.")
            }
            let served = try await provider.served()
            let (ask, answer) = try await ask(query, served: served, resources: resources).running(among: served.persons) {
                ($0, try await Self.answer($0, served: served, resources: resources))
            }
            let now = Date()
            withExtendedLifetime(served) {}
            let (_, provenance) = try export(chart, ask: ask, answer: answer,
                                             indexedVolumes: resources.indexedVolumes(served.indexedVolumeIds),
                                             figure: true, timeZone: timeZone, date: now)
            return AnalyticsPlate(provenance, host: CorpusAnalyticsRoutes.host(timeZone: timeZone), date: now)
        }
    }

    // MARK: Reading the request

    /// The request's years, scope, people, decade switch and values, each checked, its people yet to be found.
    static func ask(_ query: FormQuery, served: ServedIndex, resources: ServerResources) throws -> PersonAnalyticsAsk {
        let maxYear = CorpusAnalyticsRoutes.corpusMaxYear(resources.manifest)
        let earliest = CorpusAnalyticsRoutes.earliestYear
        let start = try query.integer("from", in: earliest...maxYear, default: CorpusAnalyticsRoutes.floorYear)
        let end = try query.integer("to", in: earliest...maxYear, default: maxYear)
        guard start <= end else { throw APIProblem.invalidParameter("from", "the range must start before it ends, not \(start)–\(end)") }
        let raw = query.values("people")
        // The add field disables at the cap (`atComparisonCap`), and a person is added once (`isSelected`).
        guard raw.count <= PersonAnalyticsView.maxComparisonPeople else {
            throw APIProblem.invalidParameter("people", "compares at most \(PersonAnalyticsView.maxComparisonPeople) people, not \(raw.count)")
        }
        let people = try raw.map { try kept($0, parameter: "people") }
        guard Set(people).count == people.count else { throw APIProblem.invalidParameter("people", "names a person twice") }
        return PersonAnalyticsAsk(
            start: start, end: end,
            scope: try CorpusAnalyticsRoutes.scope(query, served: served, resources: resources),
            kept: people,
            people: [],
            byDecade: try query.bool("decade") ?? false,
            normalization: try query.choice("values", among: PersonTrajectoryNormalization.allCases) ?? .raw)
    }

    /// A person as an address keeps them: their number, as the server writes it, and their name after a space,
    /// `25 Kissinger, Henry A.`, or the number alone.
    static func kept(_ raw: String, parameter: String) throws -> KeptPerson {
        let parts = raw.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: false)
        let number = parts.first ?? ""
        let name = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines) : ""
        guard !number.isEmpty, number.allSatisfy(\.isASCIIDigitCharacter), number.count <= 18, let id = Int(number), String(id) == number,
              name.count <= PersonNames.maximumLength else {
            throw APIProblem.invalidParameter(parameter, "names a person by their number, and by their name after a space, not \(raw)")
        }
        return KeptPerson(rollupId: id, name: name.isEmpty ? nil : name)
    }

    /// The person a network is centred on, refused when the index does not hold them.
    static func person(_ kept: KeptPerson, served: ServedIndex) async throws -> PersonAnalyticsAnswer.Comparison.Person {
        let search = try await SearchPerson.find(kept, among: served.persons)
        if let person = PersonAnalyticsAnswer.Comparison.Person(search) { return person }
        let detail = if search.standing == .notGathered {
            "This server has gathered no people from its volumes yet."
        } else if let name = kept.name {
            SemanticMapPlateScope.insideQuotes("This server’s volumes list no one by the name “\(name)”.")
        } else {
            "No person of the served index has the rollup id \(kept.rollupId)."
        }
        throw APIProblem(.notFound, code: "PERSON_NOT_FOUND", detail: detail)
    }

    // MARK: The kept series

    static func ranking(_ range: ClosedRange<Int>, scope: [String]?, served: ServedIndex) async throws -> [PersonMentionRanking] {
        let store = served.persons
        guard case .ranking(let rows) = try await served.personAnalytics.value(for: .ranking(range, scope: scope), compute: {
            .ranking(try await store.topPeopleByMentions(inYearRange: range, limit: PersonAnalyticsView.rankingLimit, volumeIds: scope))
        }) else { return [] }
        return rows
    }

    /// Whether an empty ranking is one that is still being filled, asked while a job runs (`PeopleRules.isGathering`): the
    /// index lists no one at all, in any year, which is the view's `listsNoOne`, or it lists someone in these years by now,
    /// whom the job grouped after their ranking was read. Whether it lists anyone is asked of a ranking kept as the others
    /// are, since the job groups the people under an empty one before it ends; so a page asks again until the index is opened
    /// again, and its ranking names them.
    static func isStillFilled(_ ask: PersonAnalyticsAsk, served: ServedIndex) async throws -> Bool {
        let listsNoOne = try await ranking(1...9_999, scope: nil, served: served).isEmpty
        if listsNoOne { return true }
        return try await !served.persons.topPeopleByMentions(
            inYearRange: PersonAnalyticsView.yearRange(start: ask.start, end: ask.end), limit: 1, volumeIds: ask.scope.volumeIds).isEmpty
    }

    static func trajectories(_ people: [PersonAnalyticsAnswer.Comparison.Person], scope: [String]?, served: ServedIndex) async throws
        -> (documents: [Int: [Int: Int]], totals: [Int: Int], taggedYears: Set<Int>) {
        let store = served.persons
        let ids = people.map(\.rollupId)
        // `loadTrajectories()` asks the three at once; the totals and the tagged years are the scope's, whoever is compared.
        guard case .trajectories(let documents) = try await served.personAnalytics.value(for: .trajectories(people.sorted { $0.rollupId < $1.rollupId }, scope: scope), compute: {
            .trajectories(try await store.mentioningDocumentTrajectories(rollupIds: ids, volumeIds: scope))
        }), case .totals(let totals) = try await served.personAnalytics.value(for: .totals(scope: scope), compute: {
            .totals(try await store.datedDocumentTotalsByYear(volumeIds: scope))
        }), case .taggedYears(let taggedYears) = try await served.personAnalytics.value(for: .taggedYears(scope: scope), compute: {
            .taggedYears(try await store.datedYearsInTaggedVolumes(volumeIds: scope))
        }) else { return ([:], [:], []) }
        return (documents, totals, taggedYears)
    }

    static func relationship(_ a: PersonAnalyticsAnswer.Comparison.Person, _ b: PersonAnalyticsAnswer.Comparison.Person, scope: [String]?,
                             served: ServedIndex) async throws -> [Int: Int] {
        let store = served.persons
        guard case .relationship(let timeline) = try await served.personAnalytics.value(for: .relationship(a, b, scope: scope), compute: {
            .relationship(try await store.coMentionTimeline(rollupA: a.rollupId, rollupB: b.rollupId, volumeIds: scope))
        }) else { return [:] }
        return timeline
    }

    // MARK: The answers

    /// The Trends dashboard, as the view's `loadRanking()`, `loadTrajectories()` and `loadRelationship()` load it.
    static func answer(_ ask: PersonAnalyticsAsk, served: ServedIndex, resources: ServerResources) async throws -> PersonAnalyticsAnswer {
        let corpusMaxYear = CorpusAnalyticsRoutes.corpusMaxYear(resources.manifest)
        let yearRange = PersonAnalyticsView.yearRange(start: ask.start, end: ask.end)
        let scope = ask.scope.volumeIds
        let ranking = try await ranking(yearRange, scope: scope, served: served)
        let loaded = ask.people.isEmpty
            ? (documents: [:], totals: [:], taggedYears: [])
            : try await trajectories(ask.people, scope: scope, served: served)
        let timeline = ask.people.count == 2
            ? try await relationship(ask.people[0], ask.people[1], scope: scope, served: served)
            : [:]
        let view = PersonAnalyticsView(ask: ask, corpusMaxYear: corpusMaxYear, ranking: ranking, mentioningDocs: loaded.documents,
                                       datedTotals: loaded.totals, taggedYears: loaded.taggedYears, relationshipTimeline: timeline)
        return view.answer()
    }

    /// The network around `focus`, as the graph's view model's `load(from:volumeIds:)` reads it, in the kit's two halves.
    static func network(focus: PersonAnalyticsAnswer.Comparison.Person, scope: CorpusAnalyticsAsk.ResolvedScope,
                        served: ServedIndex) async throws -> PersonNetworkAnswer {
        let store = served.persons
        let volumeIds = scope.volumeIds
        guard case .network(let nodes, let total, let edges) = try await served.personAnalytics.value(
            for: .network(focus, scope: volumeIds), compute: {
                let ego = try await PersonCoMentionNetwork.nodes(
                    focusRollupId: focus.rollupId, focusName: focus.name, store: store, volumeIds: volumeIds)
                let edges = try await PersonCoMentionNetwork.edges(among: ego.nodes, store: store, volumeIds: volumeIds)
                return .network(nodes: ego.nodes, totalPartnerCount: ego.totalPartnerCount, edges: edges)
            }) else { throw APIProblem(.internalServerError, code: "INTERNAL_ERROR", detail: "The network was not kept as one.") }
        return PersonNetworkView.answer(focus: focus, nodes: nodes, totalPartnerCount: total, edges: edges)
    }

    // MARK: The export

    /// A chart's table and statement, as the view's `exportRankingCSV()`, `exportTrajectoryCSV()`,
    /// `exportRelationshipCSV()`, `exportRankingFigure(_:)` and `exportTrajectoryFigure(_:)` make them, refused where the
    /// view's control is disabled.
    static func export(_ chart: PersonAnalyticsChart, ask: PersonAnalyticsAsk, answer: PersonAnalyticsAnswer,
                       indexedVolumes: AnalyticsProvenance.IndexedVolumes, figure: Bool,
                       timeZone: TimeZone, date: Date) throws -> (ChartInspectorData, AnalyticsProvenance) {
        // A figure's statement carries its short plate (row Copy-5), and a CSV's none, as the view's exports pass them.
        let statement = { (title: String, periodGrain: String?, valueMode: String?, shown: PersonAnalyticsExport.Figure?) in
            PersonAnalyticsView.personProvenance(figureTitle: title, periodGrain: periodGrain, valueMode: valueMode,
                                                 figure: figure ? shown : nil,
                                                 scopeLabel: ask.scope.volumeIds == nil ? nil : answer.scope.label,
                                                 indexedVolumes: indexedVolumes, start: ask.start, end: ask.end,
                                                 decadesAreCut: PersonAnalyticsView.decadesAreCut(
                                                    byDecade: ask.byDecade, isCustom: answer.years.isCustom,
                                                    years: PersonAnalyticsView.yearRange(start: ask.start, end: ask.end)),
                                                 timeZone: timeZone, date: date)
        }
        let periodGrain = PersonAnalyticsView.periodGrainLabel(byDecade: ask.byDecade)
        switch chart {
        case .ranking:
            guard !answer.ranking.rows.isEmpty else {
                throw APIProblem(.notFound, code: "NOTHING_TO_EXPORT", detail: "No one is ranked in this range.")
            }
            return (inspectorData(answer.ranking.table, id: "person.ranking"),
                    statement(answer.ranking.heading, nil, nil, .ranking))
        case .trajectories:
            guard !ask.people.isEmpty else {
                throw APIProblem(.notFound, code: "NOTHING_TO_EXPORT", detail: "No one is compared.")
            }
            return (inspectorData(answer.comparison.table, id: "person.trajectory"),
                    statement(answer.comparison.heading, periodGrain, ask.normalization.pickerLabel,
                              .trajectories(byDecade: ask.byDecade, isNormalized: ask.normalization == .percentOfDocuments)))
        case .relationship:
            guard let relationship = answer.relationship else {
                throw APIProblem(.notFound, code: "NOTHING_TO_EXPORT", detail: "A relationship is of two people compared.")
            }
            return (inspectorData(relationship.table, id: "person.relationship"),
                    statement(relationship.heading, periodGrain, nil, nil))
        }
    }

    static func inspectorData(_ table: CorpusAnalyticsAnswer.Table, id: String) -> ChartInspectorData {
        ChartInspectorData(id: id, title: table.title, columns: table.columns, rowCells: table.rows)
    }
}

/// The charts Person Analytics exports.
enum PersonAnalyticsChart: String, CaseIterable, Sendable {
    case ranking
    case trajectories
    case relationship
}

// MARK: - The view's rules

/// What `PersonAnalyticsView` decides between the kit's queries and its charts, under its names (`PersonAnalyticsView.swift`),
/// with `PersonAnalyticsCopy`'s lines; held to the app's source by the mirror test.
struct PersonAnalyticsView {
    /// Maximum people in the comparison chart — the documented cap (no silent truncation: the add field disables at the
    /// cap and says why).
    static let maxComparisonPeople = 5
    /// Top-N size for the "most mentioned" ranking.
    static let rankingLimit = 15

    let ask: PersonAnalyticsAsk
    let corpusMaxYear: Int
    let ranking: [PersonMentionRanking]
    /// The dated documents that name each person compared, by rollup id and year: what the chart draws, and a share's
    /// numerator.
    let mentioningDocs: [Int: [Int: Int]]
    /// Every dated document, by year: a share's denominator.
    let datedTotals: [Int: Int]
    /// The years with a dated document in a volume that tags people: where a line stands at zero, and where it breaks.
    let taggedYears: Set<Int>
    let relationshipTimeline: [Int: Int]

    static func yearRange(start: Int, end: Int) -> ClosedRange<Int> {
        let lo = min(start, end)
        let hi = max(start, end)
        return lo...hi
    }

    static func yearRangeIsCustom(start: Int, end: Int, corpusMaxYear: Int) -> Bool {
        start != 1861 || end != corpusMaxYear
    }

    /// Whether the charts are by decade and the years asked start or end partway through one: each decade counts whole, so
    /// they then say that they hold years outside those asked.
    static func decadesAreCut(byDecade: Bool, isCustom: Bool, years: ClosedRange<Int>) -> Bool {
        byDecade && isCustom && WholeDecades.areCut(by: years)
    }

    var yearRange: ClosedRange<Int> { Self.yearRange(start: ask.start, end: ask.end) }
    var yearRangeIsCustom: Bool { Self.yearRangeIsCustom(start: ask.start, end: ask.end, corpusMaxYear: corpusMaxYear) }
    var decadesAreCut: Bool { Self.decadesAreCut(byDecade: byDecade, isCustom: yearRangeIsCustom, years: yearRange) }
    /// The x-axis of both charts over time: the years asked, or whole decades with room for the marks at each end.
    var chartYears: ClosedRange<Int> { byDecade ? WholeDecades.axis(for: yearRange) : yearRange }
    var isNormalized: Bool { ask.normalization == .percentOfDocuments }
    var byDecade: Bool { ask.byDecade }
    var selectedPeople: [PersonAnalyticsAnswer.Comparison.Person] { ask.people }
    var atComparisonCap: Bool { selectedPeople.count >= Self.maxComparisonPeople }
    var isTwoPersonComparison: Bool { selectedPeople.count == 2 }

    /// Names keyed by rollup id, for the chart series labels.
    var selectedNames: [Int: String] {
        Dictionary(uniqueKeysWithValues: selectedPeople.map { ($0.rollupId, $0.name) })
    }

    /// The chart points for the current normalization + decade toggle.
    var trajectoryPoints: [PersonTrajectoryPoint] {
        PersonAnalyticsMath.points(documents: mentioningDocs, datedTotals: datedTotals, names: selectedNames,
                                   range: yearRange, byDecade: byDecade, isShare: isNormalized)
    }

    /// Everyone's line, in the order they were added, with its zeros and its breaks (`PersonAnalyticsMath.line`).
    var trajectoryLines: [PersonAnalyticsAnswer.Comparison.LinePoint] {
        let byPerson = Dictionary(grouping: trajectoryPoints, by: \.rollupId)
        return selectedPeople.flatMap { person in
            PersonAnalyticsMath.line(through: byPerson[person.rollupId] ?? [], taggedYears: taggedYears, range: yearRange,
                                     byDecade: byDecade)
                .map { point in
                    PersonAnalyticsAnswer.Comparison.LinePoint(
                        rollupId: person.rollupId, name: person.name, period: point.period, value: point.value,
                        stretch: "\(person.rollupId)/\(point.run)")
                }
        }
    }

    /// The per-person trajectory series exactly as the CSV exports them, with both sides of a share, so that the plotted
    /// value can be recomputed from the file.
    func trajectoryExportSeries()
        -> [(rollupId: Int, name: String, points: [(period: Int, documents: Int, datedTotal: Int?, plotted: Double)])] {
        let plottedByPerson = Dictionary(grouping: trajectoryPoints, by: { $0.rollupId })
        return selectedPeople.map { person in
            let points = (plottedByPerson[person.rollupId] ?? []).sorted { $0.year < $1.year }.map { point in
                let years = PersonAnalyticsMath.sourceYears(forPeriod: point.year, byDecade: byDecade)
                // A document carries one date, so it falls in exactly one year — summing the
                // per-year distinct-document counts across a decade cannot double-count.
                let documents = years.reduce(0) { $0 + (mentioningDocs[person.rollupId]?[$1] ?? 0) }
                let totals = years.compactMap { datedTotals[$0] }
                return (period: point.year,
                        documents: documents,
                        datedTotal: totals.isEmpty ? nil : totals.reduce(0, +),
                        plotted: point.value)
            }
            return (rollupId: person.rollupId, name: person.name, points: points)
        }
    }

    /// The relationship-dynamics chart points for the current year range + decade toggle (CA-8).
    var relationshipPoints: [PersonRelationshipPoint] {
        PersonRelationshipMath.points(timeline: relationshipTimeline, range: yearRange, byDecade: byDecade)
    }

    /// The period grain label for the trajectory/relationship charts.
    static func periodGrainLabel(byDecade: Bool) -> String {
        byDecade
            ? appWords("analytics.axis.decade", "Decade")
            : appWords("analytics.axis.year", "Year")
    }

    /// "The people tagged in the most dated documents, 1940–1992. …" — the caption under Most-Mentioned People, each year
    /// written whole (`PersonAnalyticsCopy.rankingSubtitle(_:)`).
    static func rankingSubtitle(_ years: ClosedRange<Int>) -> String {
        appWords("personAnalytics.ranking.subtitle", "The people tagged in the most dated documents, \(String(years.lowerBound))–\(String(years.upperBound)). Select a person to compare them below.")
    }

    /// The line under both charts whenever the years start before 1952, when few volumes tag the people they name, or nil
    /// (`PersonAnalyticsCopy.sparseTaggingNote(_:)`).
    static func sparseTaggingNote(_ years: ClosedRange<Int>) -> String? {
        guard PersonTagging.isSparse(in: years) else { return nil }
        return appWords("personAnalytics.sparseTagging", "The editors tagged people in few volumes for the years before 1952, so people from those years are missing or undercounted.")
    }

    /// Whom the comparison leaves out and why, by the names its address keeps, or nil for no one. The app keeps no comparison,
    /// so the words are the web's own.
    var missingNote: String? {
        let names = ask.missing.compactMap(\.name)
        guard !names.isEmpty else { return nil }
        let people = SemanticMapPlateScope.quotedList(names.map { "“\($0)”" }, locale: SearchItem.locale)
        let reason = if ask.gatheredNoOne {
            "this server has gathered no people from its volumes yet."
        } else {
            "this server’s volumes list no one by \(names.count == 1 ? "that name" : "those names")."
        }
        return SemanticMapPlateScope.insideQuotes("The comparison leaves out \(people), because \(reason)")
    }

    /// The methods statement for a Person Analytics export (`personProvenance`): the kit's
    /// (`PersonAnalyticsExport.provenance`, row Copy-1b), with dated documents only, the person authority's identity, the
    /// volumes that tag few people, and the people register among the sources, stamped with the export's date; a figure's
    /// carries its short plate (row Copy-5), its counts in the server's locale and the day of an online check in the
    /// reader's time zone.
    static func personProvenance(figureTitle: String, periodGrain: String?, valueMode: String?,
                                 figure: PersonAnalyticsExport.Figure?,
                                 scopeLabel: String?, indexedVolumes: AnalyticsProvenance.IndexedVolumes, start: Int, end: Int,
                                 decadesAreCut: Bool, timeZone: TimeZone, date: Date) -> AnalyticsProvenance {
        // The ranking has no periods, and counts the years asked.
        let cut = periodGrain != nil && decadesAreCut
        var provenance = PersonAnalyticsExport.provenance(
            figureTitle: figureTitle, periodGrain: periodGrain, valueMode: valueMode, scopeLabel: scopeLabel,
            indexedVolumes: indexedVolumes, yearRange: start...end, decadesAreCut: cut, figure: figure,
            locale: SearchItem.locale, timeZone: timeZone)
        provenance.exportDate = date
        return provenance
    }

    /// The scope chip's name for the scope (`AnalyticsScopeBar.currentLabel`), the scope with nothing narrowed named for
    /// the volumes indexed, as the view's bar names it (`wholeScope: .indexed`, FRUS-Explorer#2187).
    var scopeLabel: String {
        ask.scope.volumeIds == nil
            ? appWords("analytics.scope.indexed", "All indexed volumes")
            : (ask.scope.label ?? appWords("analytics.scope.custom", "Selected volumes"))
    }

    // MARK: The answer

    func answer() -> PersonAnalyticsAnswer {
        // Under both charts, whenever the years start before 1952.
        let sparseTagging = Self.sparseTaggingNote(yearRange)
        // Under the lines and the bars by decade, when the years asked cut one: that each counts whole decades.
        let wholeDecades = decadesAreCut ? SeriesAnalyticsCopy.wholeDecadesNote(outside: yearRange) : nil
        let rankingHeading = appWords("personAnalytics.ranking.heading", "Most-Mentioned People")
        // Same id/suffix pairing the chart uses, so the "chart label" column matches the figure's y-axis text row for row.
        let labels = disambiguatedRankingLabels(
            ranking.map { (id: String($0.rollupId), name: $0.canonicalName, shortSuffix: String($0.rollupId)) })
        let rankingTable = AnalyticsChartTables.personRankingTable(
            title: rankingHeading,
            rows: ranking.map { (rollupId: $0.rollupId,
                                 name: $0.canonicalName,
                                 axisLabel: labels[String($0.rollupId)] ?? $0.canonicalName,
                                 documents: $0.mentionCount) })
        let comparisonHeading = appWords("personAnalytics.comparison.heading", "Mention Trajectories")
        let points = trajectoryPoints
        let trajectoryTable = AnalyticsChartTables.personTrajectoryTable(
            title: comparisonHeading, periodColumn: Self.periodGrainLabel(byDecade: byDecade), series: trajectoryExportSeries(),
            isNormalized: isNormalized, locale: SearchItem.locale)
        var relationship: PersonAnalyticsAnswer.Relationship?
        if isTwoPersonComparison {
            let heading = appWords("personAnalytics.relationship.heading", "Relationship Dynamics")
            let a = selectedPeople[0].name
            let b = selectedPeople[1].name
            let shown = relationshipPoints
            relationship = .init(
                heading: heading,
                subtitle: appWords("personAnalytics.relationship.subtitle", "How often \(a) and \(b) are tagged together over time."),
                xAxisLabel: appWords("personAnalytics.axis.year", "Year"),
                valueAxisLabel: appWords("personAnalytics.axis.coMentions", "Shared documents"),
                points: shown.map { .init(period: $0.year, coMentions: $0.coMentions) },
                empty: shown.isEmpty
                    ? .init(title: appWords("personAnalytics.relationship.empty.title", "No Shared Documents"),
                            detail: appWords("personAnalytics.relationship.empty.detail", "These two people are never co-mentioned in a dated document within this year range."))
                    : nil,
                caption: appWords("personAnalytics.relationship.caption", "Co-occurrences in dated documents only; documents tagging mentions of both people. Undated documents cannot be placed on the year axis."),
                notes: shown.isEmpty ? [] : [wholeDecades].compactMap { $0 },
                table: Self.table(AnalyticsChartTables.personRelationshipTable(
                    title: heading,
                    periodColumn: Self.periodGrainLabel(byDecade: byDecade),
                    personA: a,
                    personB: b,
                    points: shown.map { (period: $0.year, coMentions: $0.coMentions) })))
        }
        return PersonAnalyticsAnswer(
            years: .init(start: ask.start, end: ask.end, isCustom: yearRangeIsCustom),
            chartYears: .init(start: chartYears.lowerBound, end: chartYears.upperBound),
            scope: .init(label: scopeLabel, volumeIds: ask.scope.volumeIds),
            ranking: .init(
                heading: rankingHeading,
                subtitle: Self.rankingSubtitle(yearRange),
                rows: ranking.map { row in
                    .init(rollupId: row.rollupId, name: row.canonicalName,
                          axisLabel: labels[String(row.rollupId)] ?? row.canonicalName, documents: row.mentionCount,
                          documentsLabel: CountCopy.documents(row.mentionCount, locale: SearchItem.locale))
                },
                empty: ranking.isEmpty
                    ? .init(title: appWords("personAnalytics.ranking.empty.title", "No People in These Years"),
                            detail: appWords("personAnalytics.ranking.empty.detail", "No document from these years has a person tagged in the volumes this server has indexed. The editors tagged people in few volumes for the years before 1952. Choose other years above the chart."))
                    : nil,
                gathering: false,
                notes: ranking.isEmpty ? [] : [sparseTagging].compactMap { $0 },
                table: Self.table(rankingTable)),
            comparison: .init(
                heading: comparisonHeading,
                people: selectedPeople,
                missing: ask.missing.map(\.rollupId),
                missingNote: missingNote,
                atCap: atComparisonCap,
                capNote: CountCopy.phrase(
                    Self.maxComparisonPeople,
                    one: appWords("personAnalytics.search.cap.one", "Comparison is limited to %@ person. Remove one to add another."),
                    many: appWords("personAnalytics.search.cap.many", "Comparison is limited to %@ people. Remove one to add another."),
                    locale: SearchItem.locale),
                prompt: CountCopy.phrase(
                    Self.maxComparisonPeople,
                    one: appWords("personAnalytics.comparison.empty.one", "Add up to %@ person — from the ranking above or the search field — to compare how often each is tagged over time."),
                    many: appWords("personAnalytics.comparison.empty.many", "Add up to %@ people — from the ranking above or the search field — to compare how often each is tagged over time."),
                    locale: SearchItem.locale),
                isNormalized: isNormalized,
                byDecade: byDecade,
                periodLabel: Self.periodGrainLabel(byDecade: byDecade),
                xAxisLabel: appWords("personAnalytics.axis.year", "Year"),
                valueAxisLabel: isNormalized
                    ? appWords("personAnalytics.axis.share", "% of documents")
                    : appWords("personAnalytics.axis.mentions", "Documents"),
                points: points.map { .init(rollupId: $0.rollupId, name: $0.name, period: $0.year, value: $0.value) },
                lines: trajectoryLines,
                empty: !selectedPeople.isEmpty && points.isEmpty
                    ? .init(title: appWords("personAnalytics.comparison.noData.title", "No Dated Mentions"),
                            detail: appWords("personAnalytics.comparison.noData.detail", "The selected people have no mentions in dated documents within this year range."))
                    : nil,
                caption: appWords("personAnalytics.comparison.caption", "Counts the dated documents in which each person is tagged. A document counts once, however often it names them. Undated documents cannot be placed on the year axis."),
                notes: points.isEmpty ? [] : [wholeDecades, sparseTagging].compactMap { $0 },
                table: Self.table(trajectoryTable)),
            relationship: relationship)
    }

    static func table(_ data: ChartInspectorData) -> CorpusAnalyticsAnswer.Table {
        .init(title: data.title, columns: data.columns, rows: data.rows.map(\.cells))
    }
}

// MARK: - The network's rules

/// What `PersonCoMentionGraphView` and its view model say around the kit's network (`PersonCoMentionGraphView.swift`).
enum PersonNetworkView {
    /// The most characters a node's label may have, the "…" of a cut included (`labelLimit`).
    static let labelLimit = 16

    static func answer(focus: PersonAnalyticsAnswer.Comparison.Person, nodes: [PersonCoMentionNode], totalPartnerCount: Int,
                       edges: [PersonCoMentionEdge]) -> PersonNetworkAnswer {
        let focusName = focus.name
        let partners = PersonCoMentionNetwork.partners(of: nodes, focusRollupId: focus.rollupId)
        let capApplied = PersonCoMentionNetwork.capApplied(partnerCount: partners.count, totalPartnerCount: totalPartnerCount)
        let focusNode = PersonNetworkAnswer.Node(
            rollupId: focus.rollupId, name: focusName, label: GraphNodeLabels.shortLabel(focusName, limit: labelLimit),
            sharedWithFocus: 0, isFocus: true, accessibilityValue: nil, sharedLine: nil)
        let partnerNodes = partners.map { node -> PersonNetworkAnswer.Node in
            let shared = node.sharedWithFocus
            return .init(
                rollupId: node.rollupId, name: node.name, label: GraphNodeLabels.shortLabel(node.name, limit: labelLimit),
                sharedWithFocus: shared, isFocus: false,
                accessibilityValue: CountCopy.phrase(
                    node.sharedWithFocus,
                    one: appWords("personCoMention.node.a11yValue.one", "%1$@ shared document with %2$@"),
                    many: appWords("personCoMention.node.a11yValue.many", "%1$@ shared documents with %2$@"),
                    then: [focusName], locale: SearchItem.locale),
                sharedLine: appWords("personCoMention.info.shared", "\(grouped(shared)) shared document\(shared == 1 ? "" : "s") with \(focusName)"))
        }
        return PersonNetworkAnswer(
            focus: focusNode,
            state: partners.isEmpty ? "empty" : "graph",
            empty: partners.isEmpty
                ? .init(title: appWords("personCoMention.empty.title", "No Co-Mentions"),
                        // The app’s says to index more volumes too, which a server’s reader can’t.
                        detail: appWords("personCoMention.empty.detail", "\(focusName) is not co-mentioned with any other indexed person. Pick a more frequently tagged focus person."))
                : nil,
            nodes: [focusNode] + partnerNodes,
            edges: edges.map { .init(a: $0.a, b: $0.b, sharedDocuments: $0.sharedDocuments, isSpoke: $0.a == focus.rollupId || $0.b == focus.rollupId) },
            totalPartnerCount: totalPartnerCount,
            capApplied: capApplied,
            footer: capApplied
                ? PersonCoMentionNetwork.capDisclosure(partnerCount: partners.count)
                : CountCopy.phrase(
                    partners.count,
                    one: appWords("personCoMention.cap.all.one", "One person shares a document with the focus person. A thicker line means more documents that name both people."),
                    many: appWords("personCoMention.cap.all.many", "These are all %@ people who share a document with the focus person. A thicker line means more documents that name both people."),
                    locale: SearchItem.locale))
    }
}
