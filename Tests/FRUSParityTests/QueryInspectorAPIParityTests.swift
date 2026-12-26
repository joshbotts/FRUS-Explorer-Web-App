// The Query Inspector through the API, over the kit's fixture index imported as an export, beside the
// kit's own `QueryInspector` over the same index: every parity query's inspection, its scoped counts
// and the terms that match nothing are the kit's. And why a search was refused, by the app's rules.

@testable import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSLightAPI
@testable import FTS5Store

@Suite struct QueryInspectorAPIParityTests {
    /// An operand as the kit reports it, by its own fields, so the comparison reads the kit's value
    /// rather than the API's way of writing it.
    static func described(_ operand: ParsedOperand) -> String {
        "\(operand.text)|\(operand.rendered)|\(operand.kind)|\(operand.isNegated)|\(operand.isExact)|\(operand.isExactApplied)|\(operand.source)"
    }

    static func described(_ operand: SearchInspection.Operand) -> String {
        "\(operand.text)|\(operand.rendered)|\(operand.kind)|\(operand.isNegated)|\(operand.isExact)|\(operand.isExactApplied)|\(operand.source)"
    }

    static func described(_ term: InspectedOperand) -> String {
        "\(described(term.operand))|\(term.stem ?? "-")|\(term.scopedCount.map(String.init) ?? "-")|\(term.corpusDocumentFrequency.map(String.init) ?? "-")|\(term.corpusOccurrences.map(String.init) ?? "-")|\(term.corpusOccurrencesPerDocument.map { String($0.bitPattern) } ?? "-")|\(term.isStemBroadening)|\(term.showsStructuredTag)"
    }

    static func described(_ term: SearchInspection.Inspection.Term) -> String {
        "\(described(term.operand))|\(term.stem ?? "-")|\(term.scopedCount.map(String.init) ?? "-")|\(term.corpusDocumentFrequency.map(String.init) ?? "-")|\(term.corpusOccurrences.map(String.init) ?? "-")|\(term.corpusOccurrencesPerDocument.map { String($0.bitPattern) } ?? "-")|\(term.isStemBroadening)|\(term.showsStructuredTag)"
    }

    /// Every parity query's inspection through the API is the kit's over the same index, with both
    /// expensive passes: `inspect(parameters:indexedVolumeCount:)` out of the three volumes served,
    /// then `scopedCounts(for:parameters:)`, and `emptyConjuncts(parameters:)`. The queries reach every
    /// state the inspector reports, which the test counts.
    @Test func everyQueryIsInspectedAsTheKitInspectsIt() async throws {
        let queries = try QueryList.load(Repository.layout.queries)
        let inspector = QueryInspector(searchService: try await FixtureIndex.value().index.service)
        let answers = try await ServedFixture.run { client, _ in
            var answers: [SearchInspection] = []
            for query in queries {
                let uri = "/api/v1/search/inspect?\(APIParity.formEncode(query))&scopedCounts=true&emptyConjuncts=true"
                let response = try await client.execute(uri: uri, method: .get)
                guard response.status == .ok else { throw APIParityError("\(query.id): inspect answered \(response.status.code)") }
                answers.append(try ServedFixture.decode(SearchInspection.self, response))
            }
            return answers
        }

        var reached: [String: Int] = [:]
        for (query, answer) in zip(queries, answers) {
            let parameters = try LinuxSearch.parameters(query)
            let inspected = await inspector.inspect(parameters: parameters, indexedVolumeCount: 3)
            let kit = inspected.replacingOperands(await inspector.scopedCounts(for: inspected, parameters: parameters))
            let empty = await inspector.emptyConjuncts(parameters: parameters)
            let decomposition = await inspector.zeroResultDecomposition(parameters: parameters)
            guard let api = answer.inspection else {
                Issue.record("\(query.id): no inspection")
                continue
            }
            let context = "\(query.id) \(query.query)"
            #expect(api.indexedVolumeCount == 3, "\(context)")
            #expect(api.expression?.corpus == kit.expression?.corpus && api.expression?.userContent == kit.expression?.userContent, "\(context)")
            #expect(api.expression?.displayed == kit.expression?.displayed, "\(context)")
            #expect(api.expression?.expressionsDiffer == kit.expression?.expressionsDiffer, "\(context)")
            #expect(api.operands.map(Self.described) == kit.operands.map(Self.described), "\(context)")
            #expect(api.notApplied.map(Self.described) == kit.notApplied.map(Self.described), "\(context)")
            #expect(api.isFilterOnly == kit.isFilterOnly && api.isApproximate == kit.isApproximate && api.isRefused == kit.isRefused, "\(context)")
            #expect(api.malformedProximity == kit.malformedProximity, "\(context)")
            #expect(api.showsStrip == kit.showsStrip && api.showsApproximateCaption == kit.showsApproximateCaption, "\(context)")
            #expect(api.showsTermRows == kit.showsTermRows && api.hasOperands == kit.hasOperands, "\(context)")
            #expect(api.hasUncountedOperands == kit.hasUncountedOperands, "\(context)")
            #expect(answer.emptyConjuncts?.map(Self.described) == empty.map(Self.described), "\(context)")
            // The strip's sentences and the zero-result view's, each the kit's (Copy-6m, L122) by the app's rules, held below,
            // in the server's words where the kit's speak of the device.
            #expect(api.operands.map(\.countLine) == kit.operands.map { Self.server(QueryInspectorCopy.countLine(for: $0, locale: Self.english)) },
                    "\(context)")
            #expect(api.operands.map(\.stemWarning) == kit.operands.map { term in
                term.isStemBroadening ? term.stem.map { QueryInspectorCopy.stemWarning(term: term.operand.text, stem: $0) } : nil
            }, "\(context)")
            let shown = kit.expression?.displayed != nil
            let noExpression = shown ? nil : kit.isFilterOnly ? QueryInspectorCopy.filterOnly
                : kit.malformedProximity.map { Self.server(QueryInspectorCopy.refusedNear($0)) } ?? (kit.isRefused ? QueryInspectorCopy.refused : nil)
            #expect(api.words == .init(noExpression: noExpression,
                                       approximateCaption: shown && kit.showsApproximateCaption ? QueryInspectorCopy.approximateCaption : nil,
                                       expressionsDiffer: shown && kit.expression?.expressionsDiffer == true
                                           ? QueryInspectorCopy.expressionsDiffer : nil,
                                       notAppliedDetail: QueryInspectorCopy.notAppliedDetail,
                                       denominator: "Counts are over the 3 volumes indexed on this server, not the whole published series."),
                    "\(context)")
            // The last line says what the search ran over, which the query's own filters decide.
            let scope = ZeroResultScope(parameters: parameters, indexedVolumeIds: Set(ParityFixtures.volumes), workingCorpusName: nil)
            #expect(answer.zeroResult == .init(explanation: ZeroResultCopy.explanation(for: decomposition, locale: Self.english),
                                               denominator: Self.denominator(of: scope, hasTextTerms: parameters.hasTextTerms)),
                    "\(context)")

            func reach(_ state: String, _ condition: Bool) { if condition { reached[state, default: 0] += 1 } }
            reach("expression", kit.expression != nil)
            reach("expressionsDiffer", kit.expression?.expressionsDiffer == true)
            reach("notApplied", !kit.notApplied.isEmpty)
            reach("approximate", kit.isApproximate)
            reach("refused", kit.isRefused)
            reach("malformedProximity", kit.malformedProximity != nil)
            reach("stemBroadening", kit.operands.contains(where: \.isStemBroadening))
            reach("structured", kit.operands.contains(where: \.showsStructuredTag))
            reach("exactApplied", kit.operands.contains { $0.operand.isExactApplied })
            reach("negated", kit.operands.contains { $0.operand.isNegated })
            reach("noStem", kit.operands.contains { $0.stem == nil && !$0.operand.isNegated })
            reach("scopedCount", kit.operands.contains { $0.scopedCount != nil })
            reach("emptyConjunct", !empty.isEmpty)
            reach("explained", ZeroResultCopy.explanation(for: decomposition, locale: Self.english) != nil)
            reach("serverCount", api.operands.contains { $0.countLine.contains("across everything this server has indexed") })
            switch scope {
            case .everything: reach("searchedEverything", true)
            case .volumes: reach("searchedSomeVolumes", true)
            case .filters: reach("searchedByFilters", true)
            case .workingCorpus: Issue.record("\(context): no parity query searches a working corpus")
            }
        }
        let states = ["expression", "expressionsDiffer", "notApplied", "approximate", "refused", "malformedProximity",
                      "stemBroadening", "structured", "exactApplied", "negated", "noStem", "scopedCount", "emptyConjunct",
                      "explained", "serverCount", "searchedEverything", "searchedSomeVolumes", "searchedByFilters"]
        #expect(states.filter { reached[$0, default: 0] == 0 }.isEmpty, "states no query reached: \(reached)")
        print("the Query Inspector through the API: \(queries.count) queries inspected as the kit inspects them, with their scoped counts and empty terms; \(states.map { "\($0) \(reached[$0, default: 0])" }.joined(separator: ", "))")
    }

    static let english = Locale(identifier: "en_US")

    /// The last line under *No Results* on a server of the three fixture volumes, for each thing a search can have run
    /// over: written out rather than made from the kit's, so that a sentence the kit words again fails here.
    static func denominator(of scope: ZeroResultScope, hasTextTerms: Bool) -> String? {
        switch scope {
        case .everything:
            return "No results here means none in what this server has indexed: the 3 volumes."
        case .volumes(let searched, _):
            return "No results here means none in what you searched: \(searched) of the 3 volumes on this server."
        case .workingCorpus(let name):
            return "No results here means none in what you searched: the working corpus “\(name).”"
        case .filters:
            return hasTextTerms ? "No results here means none in what you searched: the documents that pass all of your filters." : nil
        }
    }

    /// The kit's sentences in the server's words: what the reader has indexed is what the server has (PLAN's rule 5).
    static func server(_ sentence: String) -> String {
        sentence.replacingOccurrences(of: "across everything you’ve indexed", with: "across everything this server has indexed")
            .replacingOccurrences(of: "The app refused the query", with: "The server refused the query")
    }

    /// Each sentence the strip and the zero-result view show, by the app's rules for when it shows it: the server sends
    /// them by the same rules (`SearchInspection.Inspection.Words`, `.Term.countLine`, `SearchInspection.ZeroResult`),
    /// and since Copy-6m (FRUS-Explorer#2202) copy.ts says none of them. A refused query's line names the parser's
    /// limit on nesting, which the kit's sentence reads from the parser.
    @Test func theStripsWordsAreTheKitsByTheAppsRules() throws {
        NoteViewParityTests.expect(try SearchSetParityTests.app("Search/QueryInspectorView.swift"), holds: [
            "if let expression = inspection.expression?.displayed {",
            "if inspection.showsApproximateCaption { Text(QueryInspectorCopy.approximateCaption)",
            "if inspection.expression?.expressionsDiffer == true { Text(QueryInspectorCopy.expressionsDiffer)",
            "} else if inspection.isFilterOnly { Text(QueryInspectorCopy.filterOnly)",
            "} else if let proximity = inspection.malformedProximity {", "Text(QueryInspectorCopy.refusedNear(proximity))",
            "} else if inspection.isRefused { Text(QueryInspectorCopy.refused)",
            "Text(QueryInspectorCopy.countLine(for: item))", "if item.isStemBroadening, let stem = item.stem {",
            "Text(QueryInspectorCopy.notAppliedDetail)",
            "Text(QueryInspectorCopy.denominator(indexedVolumeCount: inspection.indexedVolumeCount))",
            "if let explanation = ZeroResultCopy.explanation(for: decomposition) {",
            "if let line = ZeroResultCopy.denominator(for: scope, hasTextTerms: hasTextTerms, indexedVolumeCount: inspection.indexedVolumeCount) { Text(line)",
        ], file: "QueryInspectorView.swift")
        #expect(QueryInspectorCopy.refused.contains("or its parentheses nest more than \(FTS5InlineQueryParser.maximumGroupDepth) deep."))
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        for gone in ["in your current scope", "matches no document", "NEAR can", "Counts are over", "No results here", "root match"] {
            #expect(!copy.contains(gone), "copy.ts still says \(gone)")
        }
        // The device sentences in the server's words, each listed for FRUS-Explorer#2197: every replacement still finds
        // its kit sentence, so a reworded kit sentence fails here rather than reach the browser in the device's words.
        // The last line under *No Results*, for each thing a search can have run over (`ZeroResultScope`): the kit's
        // sentence, then the server's.
        let corpus = "No results here means none in what you searched: the working corpus "
        let filters = "No results here means none in what you searched: the documents that pass all of your filters."
        let lines: [(scope: ZeroResultScope, hasTextTerms: Bool, volumes: Int, kit: String?, server: String?)] = [
            (.everything, true, 553, "No results here means none in what you’ve indexed: the 553 volumes on this device.",
             "No results here means none in what this server has indexed: the 553 volumes."),
            (.everything, true, 1, "No results here means none in what you’ve indexed: the 1 volume on this device.",
             "No results here means none in what this server has indexed: the 1 volume."),
            (.volumes(searched: 27, indexed: 553), true, 553,
             "No results here means none in what you searched: 27 of the 553 volumes on this device.",
             "No results here means none in what you searched: 27 of the 553 volumes on this server."),
            (.workingCorpus(name: "Berlin"), true, 553, corpus + "“Berlin.”", corpus + "“Berlin.”"),
            (.workingCorpus(name: "Who Lost China?"), true, 553, corpus + "“Who Lost China?”", corpus + "“Who Lost China?”"),
            // The name is the reader's, whatever it says, and none of it is reworded.
            (.workingCorpus(name: "What I found on this device."), true, 553,
             corpus + "“What I found on this device.”", corpus + "“What I found on this device.”"),
            (.filters, true, 553, filters, filters),
            // Filters alone, with no words: the sentence above the line says that no document passes them all.
            (.filters, false, 553, nil, nil),
        ]
        for line in lines {
            #expect(ZeroResultCopy.denominator(for: line.scope, hasTextTerms: line.hasTextTerms, indexedVolumeCount: line.volumes,
                                               locale: Self.english) == line.kit, "the kit's words for \(line.scope)")
            #expect(SearchScreenWords.zeroResultDenominator(for: line.scope, hasTextTerms: line.hasTextTerms,
                                                            indexedVolumeCount: line.volumes) == line.server, "the server's for \(line.scope)")
        }
        #expect(SearchScreenWords.server(QueryInspectorCopy.denominator(indexedVolumeCount: 1_234, locale: Self.english))
                == "Counts are over the 1,234 volumes indexed on this server, not the whole published series.")
        #expect(SearchScreenWords.server(QueryInspectorCopy.refusedNear("NEAR(a OR b)")).hasSuffix(
            "The server refused the query rather than run it as something else."))
    }

    /// Why a search was refused, in the app's order and by the kit's own two rules, which the kit keeps to itself
    /// (`SearchQueryRefusal.readable(_:for:)`): the server's `SearchQueryRefusal` beside them, over the queries the kit's
    /// tests ask the rules of and every parity query.
    @Test func aRefusedSearchHasTheAppsReason() throws {
        func app(_ parameters: SearchParameters) -> SearchQueryRefusal? {
            let parsed = SearchService.parsedQuery(for: parameters)
            if let reason = parsed.malformedProximity { return .malformedProximity(reason.text) }
            if parsed.expression == nil {
                if QueryInspector.refusesExclusionsAlone(parameters) { return .exclusionsOnly }
                return QueryInspector.refusesNesting(parameters) ? .nestedTooDeeply : .nothingToSearch
            }
            guard !parameters.includeDocumentText, !parameters.includeSummaries, !parameters.includeNotes else { return nil }
            return .everyScopeOff
        }
        let limit = FTS5InlineQueryParser.maximumGroupDepth
        func nested(_ inner: String, _ levels: Int) -> String {
            String(repeating: "(", count: levels) + inner + String(repeating: ")", count: levels)
        }
        var nowhere = SearchParameters(keywords: "berlin")
        (nowhere.includeDocumentText, nowhere.includeSummaries, nowhere.includeNotes) = (false, false, false)
        var nowhereAndExcluded = nowhere
        nowhereAndExcluded.keywords = "-berlin"
        let refused: [(SearchParameters, SearchQueryRefusal)] = [
            (SearchParameters(keywords: "-Berlin"), .exclusionsOnly),
            (SearchParameters(keywords: "-\"Berlin Wall\""), .exclusionsOnly),
            (SearchParameters(keywords: "-“Berlin Wall”"), .exclusionsOnly),
            (SearchParameters(keywords: "-Berlin -Moscow"), .exclusionsOnly),
            (SearchParameters(keywords: "NOT korea"), .exclusionsOnly),
            (SearchParameters(keywords: "-(korea OR vietnam)"), .exclusionsOnly),
            (SearchParameters(keywords: "-negoti*"), .exclusionsOnly),
            (SearchParameters(keywords: "-(or)"), .exclusionsOnly),
            (SearchParameters(excludedTerms: ["korea"]), .exclusionsOnly),
            (SearchParameters(keywords: "-Berlin", excludedTerms: ["korea"]), .exclusionsOnly),
            (SearchParameters(keywords: "(", excludedTerms: ["europe"]), .exclusionsOnly),
            (SearchParameters(keywords: nested("-europe", limit)), .exclusionsOnly),
            (SearchParameters(keywords: nested("europe", limit + 1)), .nestedTooDeeply),
            (SearchParameters(keywords: nested("-europe", limit + 1)), .nestedTooDeeply),
            (SearchParameters(keywords: nested("NEAR(cold OR war, 3)", limit + 1)), .nestedTooDeeply),
            (SearchParameters(keywords: "containment " + nested("europe", limit + 1)), .nestedTooDeeply),
            (SearchParameters(keywords: nested("europe", limit + 1), phrase: "cold war"), .nestedTooDeeply),
            (SearchParameters(keywords: nested("europe", limit + 1), excludedTerms: ["korea"]), .nestedTooDeeply),
            // Named as the parser reads it back, a space between its parts.
            (SearchParameters(keywords: "NEAR(cold OR war, 3)"), .malformedProximity("NEAR( cold OR war, 3 )")),
            // The NEAR is what the reader has to change, whatever else is excluded beside it.
            (SearchParameters(keywords: "NEAR(cold OR war, 3) -Berlin"), .malformedProximity("NEAR( cold OR war, 3 )")),
            (SearchParameters(keywords: ""), .nothingToSearch),
            (SearchParameters(keywords: "\""), .nothingToSearch),
            (SearchParameters(keywords: "("), .nothingToSearch),
            // It searches for europe inside the group and excludes it outside, so it isn't exclusions alone.
            (SearchParameters(keywords: "-(containment -europe) -europe"), .nothingToSearch),
            (nowhere, .everyScopeOff),
            // What the text refuses comes first: turning a scope on wouldn't run it.
            (nowhereAndExcluded, .exclusionsOnly),
        ]
        for (parameters, reason) in refused {
            let context = "\(parameters.keywords ?? "-") excluding \(parameters.excludedTerms)"
            #expect(app(parameters) == reason, "the kit's rules: \(context)")
            #expect(SearchQueryRefusal(parameters) == reason, "the server's: \(context)")
        }
        #expect(SearchQueryRefusal(SearchParameters(keywords: "berlin")) == nil)

        var reasons: [String: Int] = [:]
        for query in try QueryList.load(Repository.layout.queries) {
            let parameters = try LinuxSearch.parameters(query)
            let reason = SearchQueryRefusal(parameters)
            #expect(reason == app(parameters), "\(query.id) \(query.query)")
            switch reason {
            case .malformedProximity: reasons["malformedProximity", default: 0] += 1
            case .exclusionsOnly: reasons["exclusionsOnly", default: 0] += 1
            case .nestedTooDeeply: reasons["nestedTooDeeply", default: 0] += 1
            case .nothingToSearch: reasons["nothingToSearch", default: 0] += 1
            case .everyScopeOff: reasons["everyScopeOff", default: 0] += 1
            case nil: reasons["searched", default: 0] += 1
            }
        }
        print("why each of the parity queries that is refused was: \(reasons.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")

        // The app's order and its sentence for each reason, where its source writes them.
        let models = try SearchSetParityTests.app("Search/SearchModels.swift")
        NoteViewParityTests.expect(models, holds: [
            "let parsed = SearchService.parsedQuery(for: parameters)",
            "if let reason = parsed.malformedProximity { return SearchQueryRefusal.malformedProximity(text: reason.text) } if parsed.expression == nil {",
            "if QueryInspector.refusesExclusionsAlone(parameters) { return SearchQueryRefusal.exclusionsOnly } return QueryInspector.refusesNesting(parameters) ? SearchQueryRefusal.nestedTooDeeply : SearchQueryRefusal.nothingToSearch }",
            "guard !parameters.includeDocumentText, !parameters.includeSummaries, !parameters.includeNotes else { return error }",
            "#if os(macOS) return MacSearchError.emptyScope",
            "case .exclusionsOnly: return ZeroResultCopy.exclusionsOnly",
        ], file: "SearchModels.swift")
        #expect(SearchQueryRefusal.exclusionsOnly.sentence == "A search can’t run on exclusions alone. Add a term to search for.")
        let nothing = "A search needs a word to find. Add a term to search for."
        #expect(SearchQueryRefusal.nothingToSearch.sentence == nothing)
        #expect(NoteViewParityTests.writes(models, "search.error.refusedQuery", nothing))
        #expect(SearchQueryRefusal.nestedTooDeeply.sentence
                == "A search can’t run with parentheses nested more than 32 deep. Take some out, and search again.")
        #expect(NoteViewParityTests.writes(models, "search.error.nestedTooDeeply",
                                           #"A search can’t run with parentheses nested more than \(FTS5InlineQueryParser.maximumGroupDepth) deep. Take some out, and search again."#))
        let near = "%@ cannot be searched as written: a NEAR(…) holds only words, phrases and prefixes, with an optional distance. OR, NOT, AND, a minus sign and parentheses cannot go inside one. Nothing was searched, because dropping the NEAR would run a different search."
        #expect(SearchQueryRefusal.malformedProximity("NEAR(cold OR war, 3)").sentence
                == near.replacingOccurrences(of: "%@", with: "NEAR(cold OR war, 3)"))
        #expect(NoteViewParityTests.writes(models, "search.error.malformedNear %@", near))
        // The Mac's sentence, which the browser says too before it asks (`SearchViewParityTests`): iOS's names a pane the web hasn't.
        #expect(NoteViewParityTests.writes(try SearchSetParityTests.app("App/MacSearchViewModel.swift"), "search.error.emptyScope",
                                           SearchQueryRefusal.everyScopeOff.sentence))
        #expect(SearchQueryRefusal.everyScopeOff.sentence == "Enable at least one of Documents, Notes, or Summaries to search.")
    }
}
