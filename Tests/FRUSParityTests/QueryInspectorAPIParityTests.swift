// The Query Inspector through the API, over the kit's fixture index imported as an export, beside the
// kit's own `QueryInspector` over the same index: every parity query's inspection, its scoped counts
// and the terms that match nothing are the kit's.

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
            #expect(answer.zeroResult == .init(explanation: ZeroResultCopy.explanation(for: decomposition, locale: Self.english),
                                               denominator: "No results here means none in what this server has indexed: the 3 volumes."),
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
        }
        let states = ["expression", "expressionsDiffer", "notApplied", "approximate", "refused", "malformedProximity",
                      "stemBroadening", "structured", "exactApplied", "negated", "noStem", "scopedCount", "emptyConjunct",
                      "explained", "serverCount"]
        #expect(states.filter { reached[$0, default: 0] == 0 }.isEmpty, "states no query reached: \(reached)")
        print("the Query Inspector through the API: \(queries.count) queries inspected as the kit inspects them, with their scoped counts and empty terms; \(states.map { "\($0) \(reached[$0, default: 0])" }.joined(separator: ", "))")
    }

    static let english = Locale(identifier: "en_US")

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
            "Text(ZeroResultCopy.denominator(indexedVolumeCount: inspection.indexedVolumeCount))",
        ], file: "QueryInspectorView.swift")
        #expect(QueryInspectorCopy.refused.contains("or its parentheses nest more than \(FTS5InlineQueryParser.maximumGroupDepth) deep."))
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        for gone in ["in your current scope", "matches no document", "NEAR can", "Counts are over", "No results here", "root match"] {
            #expect(!copy.contains(gone), "copy.ts still says \(gone)")
        }
        // The device sentences in the server's words, each listed for FRUS-Explorer#2197: every replacement still finds
        // its kit sentence, so a reworded kit sentence fails here rather than reach the browser in the device's words.
        #expect(SearchScreenWords.zeroResultDenominator(indexedVolumeCount: 1) == "No results here means none in what this server has indexed: the 1 volume.")
        #expect(SearchScreenWords.server(QueryInspectorCopy.denominator(indexedVolumeCount: 1_234, locale: Self.english))
                == "Counts are over the 1,234 volumes indexed on this server, not the whole published series.")
        #expect(SearchScreenWords.server(QueryInspectorCopy.refusedNear("NEAR(a OR b)")).hasSuffix(
            "The server refused the query rather than run it as something else."))
    }
}
