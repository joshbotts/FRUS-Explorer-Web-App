// The facets through the API, over the kit's fixture index imported as an export, beside the kit's
// own calls over the same index: every section's rows are `resultSetFacets` cut by `FacetPaging`,
// each row's narrowing is `FacetNarrowing`'s, and a staged selection resolves as `FacetSelection`
// and `FacetSelectionApplier` resolve it.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct FacetsAPIParityTests {
    /// Searches whose matches, over the three fixture volumes, give every section rows.
    static let queries = ["treaty", "khrushchev", "canal", "berlin OR nicaragua"]

    /// A query string for `fields`, with form semantics, as a browser writes it.
    static func query(_ fields: [String: [String]]) -> String {
        fields.keys.sorted().flatMap { name in
            fields[name, default: []].map { "\(APIParity.encode(name, .strict))=\(APIParity.encode($0, .strict))" }
        }.joined(separator: "&")
    }

    /// `fields` with `change` made to them, as the browser app makes it to the search it shows.
    static func applying(_ change: SearchChange, to fields: [String: [String]]) -> [String: [String]] {
        var fields = fields
        for (name, values) in change.fields { fields[name] = values }
        return fields
    }

    static func section(_ client: any TestClientProtocol, _ fields: [String: [String]]) async throws -> SearchFacetSection {
        let response = try await client.execute(uri: "/api/v1/search/facets?\(query(fields))", method: .get)
        guard response.status == .ok else { throw APIParityError("facets answered \(response.status): \(String(buffer: response.body))") }
        return try ServedFixture.decode(SearchFacetSection.self, response)
    }

    static func total(_ client: any TestClientProtocol, _ fields: [String: [String]]) async throws -> Int {
        let response = try await client.execute(uri: "/api/v1/search?\(query(fields))", method: .get)
        guard response.status == .ok else { throw APIParityError("search answered \(response.status): \(String(buffer: response.body))") }
        return try ServedFixture.decode(SearchResultList.self, response).total
    }

    /// Each section of each search, with the kit's standard sort and page size, is the kit's breakdown
    /// of the whole match cut by `FacetPaging`, with the kit's bounds, counts and sort titles.
    @Test func everySectionIsTheKitsBreakdownCutByFacetPaging() async throws {
        let kit = try await FixtureIndex.value().index.service
        let resources = try ServerResources.load(from: ServedFixture.resources)
        try await ServedFixture.run { client, _ in
            var sectionsWithRows: Set<FacetSection> = []
            var withEditorsPages = 0
            for keywords in Self.queries {
                let parameters = SearchParameters(keywords: keywords)
                for section in FacetSection.allCases {
                    let facets = try await kit.resultSetFacets(parameters: parameters, request: .one(section))
                    let page = FacetPaging.page(FacetRoutes.buckets(section, in: facets, resources: resources), with: .standard(for: section))
                    let api = try await Self.section(client, ["keywords": [keywords], "section": [section.rawValue]])
                    let context = "\(keywords), \(section)"
                    #expect(api.section == section.rawValue && api.matchCount == facets.matchCount, "\(context)")
                    #expect(api.rows.map { "\($0.key)|\($0.label)|\($0.count)" } == page.rows.map { "\($0.key)|\($0.label)|\($0.count)" }, "\(context)")
                    #expect(api.page == .init(matchingCount: page.matchingCount, totalCount: page.totalCount, pageIndex: page.pageIndex,
                                              pageCount: page.pageCount, firstRowNumber: page.firstRowNumber), "\(context)")
                    let standard = FacetDisplayState.standard(for: section)
                    #expect(api.display == .init(sort: standard.sort.rawValue, pageSize: standard.pageSize.rawValue, page: 0, filter: ""), "\(context)")
                    #expect(api.sortChoices.map(\.value) == FacetSort.choices(for: section).map(\.rawValue), "\(context)")
                    #expect(api.sortChoices.map(\.title) == FacetSort.choices(for: section).map { $0.title(for: section) }, "\(context)")
                    #expect(api.bound?.shown == facets.bounds[section]?.shown && api.bound?.total == facets.bounds[section]?.total, "\(context)")
                    #expect(api.undatedCount == (section == .years ? facets.undatedCount : nil), "\(context)")
                    #expect(api.topVolumeShare == (section == .volumes ? facets.topVolumeShare(3) : nil), "\(context)")
                    let provenance = facets.provenanceCoverage
                    #expect(api.provenanceCoverage == (section == .provenance
                        ? .init(parsed: provenance.parsed, withRecordGroup: provenance.withRecordGroup, matchCount: provenance.matchCount)
                        : nil), "\(context)")
                    #expect(api.subjectCoverage == (section == .subjects ? facets.subjectCoverage : nil), "\(context)")
                    #expect(api.subjectsPrepared == (section == .subjects ? facets.subjectsPrepared : nil), "\(context)")
                    #expect(api.selection == (FacetSelectionApplier.stagedSections.contains(section) ? "staged"
                        : section == .provenance ? "descriptive" : "immediate"), "\(context)")
                    // What the panel says beside the rows: the kit's sentences (FRUS-Explorer#2202, Copy-6m), by the rules
                    // the app's panel draws each by, held below, and where the kit names the app as the doer, the server
                    // (whole in `ServerWordsParityTests`).
                    let english = Locale(identifier: "en_US")
                    let server = { (sentence: String) in
                        sentence.replacingOccurrences(of: "The app read the source notes of ", with: "The server read the source notes of ")
                            .replacingOccurrences(of: "The app is still preparing subjects for your library",
                                                  with: "The server is still preparing subjects for its library")
                    }
                    let share = facets.topVolumeShare(3)
                    // The matches in neither of Document type's rows: front matter that the volumes' editors wrote. A section
                    // with no rows says nothing but that every match is such a page, or, in the browser's own words, that
                    // there is nothing to break down.
                    let inNoRow = section == .documentType ? FacetPanelCopy.editorsFrontMatter(facets, locale: english) : nil
                    if inNoRow != nil { withEditorsPages += 1 }
                    let said: SearchFacetSection.Words = page.totalCount == 0 ? .init(editorsFrontMatter: inNoRow) : .init(
                        range: (page.hasMultiplePages || page.isFiltered) && !page.rows.isEmpty ? FacetPanelCopy.pageRange(page, locale: english) : nil,
                        filterMatchesNothing: page.rows.isEmpty && page.totalCount > 0
                            ? FacetPanelCopy.filterMatchesNothing(totalCount: page.totalCount, locale: english) : nil,
                        undated: section == .years && facets.undatedCount > 0 ? FacetPanelCopy.undated(facets.undatedCount, locale: english) : nil,
                        editorsFrontMatter: inNoRow,
                        stoppedAt: facets.bounds[section].flatMap { $0.isTruncated ? FacetPanelCopy.stoppedAt($0, locale: english) : nil },
                        provenanceCoverage: section == .provenance
                            ? server(FacetPanelCopy.provenanceCoverage(facets.provenanceCoverage, locale: english)) : nil,
                        provenanceDescriptiveOnly: section == .provenance ? FacetPanelCopy.provenanceDescriptiveOnly : nil,
                        subjectsCoverage: section == .subjects ? server(FacetPanelCopy.subjectsCoverage(facets, locale: english)) : nil,
                        concentration: section == .volumes && facets.matchCount <= 7_500 && (share ?? 0) >= 0.25
                            ? share.map(FacetPanelCopy.concentration) : nil)
                    #expect(api.words == said, "\(context)")
                    if !api.rows.isEmpty { sectionsWithRows.insert(section) }
                }
            }
            // Each section is tested on rows, not on an empty breakdown, and Document type on matches in neither of its rows.
            #expect(sectionsWithRows == Set(FacetSection.allCases))
            #expect(withEditorsPages > 0, "no search here matches front matter that a volume's editors wrote")
        }
        // The panel's rules for each line, as the app's view draws them.
        NoteViewParityTests.expect(try SearchSetParityTests.app("Search/FacetPanelView.swift"), holds: [
            "let inNoRow = kind == .documentType ? FacetPanelCopy.editorsFrontMatter(facets) : nil if buckets.isEmpty {",
            #"if buckets.isEmpty { Text(inNoRow ?? String(localized: "facets.none", defaultValue: "Nothing to break down here."))"#,
            "if let inNoRow { // Reported for the same reason: the two rows add up to less than the match. Text(inNoRow)",
            "if page.rows.isEmpty { // Only reachable through the filter field",
            "Text(FacetPanelCopy.filterMatchesNothing(totalCount: page.totalCount))",
            "if kind == .years, facets.undatedCount > 0 {", "if let bound = facets.bounds[kind], bound.isTruncated {",
            "if kind == .provenance { provenanceCaveat(facets.provenanceCoverage) }",
            "Text(FacetPanelCopy.provenanceCoverage(coverage)) Text(FacetPanelCopy.provenanceDescriptiveOnly)",
            "Text(FacetPanelCopy.subjectsCoverage(facets))",
            "if kind == .volumes, !isPartialEvidence, let share = facets.topVolumeShare(3) {", "if share >= 0.25 { Text(FacetPanelCopy.concentration(share))",
            "let isShowingEverything = !page.hasMultiplePages && !page.isFiltered if !isShowingEverything, !page.rows.isEmpty {",
        ], file: "FacetPanelView.swift")
        let panel = try SearchSetParityTests.web("search/FacetPanel.tsx")
        #expect(panel.contains(#"if (page.totalCount === 0) return <p className="caption">{words.editorsFrontMatter ?? copy.facets.none}</p>;"#))
        #expect(panel.contains(#"{words.editorsFrontMatter !== undefined && <p className="caption">{words.editorsFrontMatter}</p>}"#))
        // Partial evidence, over which the panel claims no concentration, is a fetch cut short or a search inside a working
        // corpus whose capture was (`aCorpusCutShortAtCaptureHasNoConcentrationLine`). A fetch is cut short where the match
        // holds more than the list kept, so a match of exactly as many is whole; the server keeps 7,500 where the app's list
        // now holds 15,000 (`ReadingsAPIParityTests`), and draws the line for a match of no more than it keeps.
        let scope = try SearchSetParityTests.kit("FRUSCoreKit/Search/ResultSetScope.swift")
        #expect(scope.contains("if didHitFetchLimit { return true } if case .truncated = appliedCorpusTruncation { return true }"))
        #expect(scope.contains("if let totalMatchCount { return totalMatchCount > loaded } return loaded >= fetchLimit"))
        #expect(try SearchSetParityTests.server("Sources/FRUSLightAPI/Facets.swift")
            .contains("isPartialEvidence: facets.matchCount > SearchRequest.retainedLimit || insideTruncated)"))
        // Over the sections, the kit's headline for a keyword search and the line under it (Copy-6m), which the browser
        // keeps word for word: its count is the search's, another answer than a section's. It says the headline once the
        // search has its count; the kit's sentence for a total it couldn't count is not one a loading search has earned.
        let screenCopy = try SearchSetParityTests.kit("FRUSCoreKit/Search/SearchScreenCopy.swift")
        let copy = try NoteViewParityTests.block("facets", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        #expect(screenCopy.contains(#"return CountCopy.phrase(matchCount, one: String(localized: "facets.preamble.one", defaultValue: "Describing the 1 match"), many: String(localized: "facets.preamble", defaultValue: "Describing all %@ matches"), locale: locale)"#))
        #expect(copy.contains("count === 1 ? 'Describing the 1 match' : `Describing all ${count.toLocaleString('en-US')} matches`"))
        #expect(screenCopy.contains(#"String(localized: "facets.preamble.detail", defaultValue: "These counts cover every result your search found, including any the list doesn’t show.")"#))
        #expect(copy.contains("wholeMatch: 'These counts cover every result your search found, including any the list doesn’t show.'"))
        #expect(panel.contains(
            #"{total !== undefined && <p className="caption">{copy.facets.describing(total)}</p>} <p className="caption">{copy.facets.wholeMatch}</p>"#))
    }

    /// A sort, page size, page and filter of the browser app's choosing cut the rows as the kit cuts them.
    @Test func aSectionsSortPageAndFilterAreFacetPagings() async throws {
        let kit = try await FixtureIndex.value().index.service
        let resources = try ServerResources.load(from: ServedFixture.resources)
        try await ServedFixture.run { client, _ in
            let parameters = SearchParameters(keywords: "treaty")
            let facets = try await kit.resultSetFacets(parameters: parameters, request: .one(.people))
            let people = FacetRoutes.buckets(.people, in: facets, resources: resources)
            for (sort, size, page, filter) in [(FacetSort.labelAscending, FacetPageSize.top5, 1, ""), (.labelDescending, .top10, 0, "an"),
                                                (.count, .all, 0, "e"), (.count, .top5, 999, "")] {
                let expected = FacetPaging.page(people, with: FacetDisplayState(sort: sort, pageSize: size, pageIndex: page, filterText: filter))
                let api = try await Self.section(client, [
                    "keywords": ["treaty"], "section": ["people"], "facetSort": [sort.rawValue], "facetPageSize": [size.rawValue],
                    "facetPage": [String(page)], "facetFilter": [filter],
                ])
                let context = "\(sort), \(size), \(page), \(filter)"
                #expect(api.rows.map(\.key) == expected.rows.map(\.key), "\(context)")
                #expect(api.page.matchingCount == expected.matchingCount && api.page.pageIndex == expected.pageIndex, "\(context)")
                // The page shown is the one there is: one past the last is clamped, as the kit clamps it.
                #expect(api.display.page == expected.pageIndex, "\(context)")
            }
        }
    }

    /// A volume's row is named by the volume's topic and tag, as the app's panel names it (FRUS-Explorer#2290, PLAN's S42b),
    /// and its rows sort and filter by that name; the row's key, which a selection of rows names, stays the volume's id.
    @Test func aVolumesRowIsNamedAsTheAppNamesIt() async throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let names = ["frus1894Nicaragua", "frus1961-63v06", "frus1969-76v01"].reduce(into: [String: String]()) {
            $0[$1] = FacetRoutes.volumeLabel($1, entry: resources.volume($1))
        }
        #expect(names["frus1961-63v06"] == "Kennedy-Khrushchev Exchanges · 1961-63 v6")
        #expect(names["frus1969-76v01"] == "Foundations of Foreign Policy · 1969-76 v1")
        // Where the title says no more than its tag does, the tag alone; and the id of a volume the catalogue doesn't list.
        #expect(FacetRoutes.volumeLabel("frus1864p1", entry: resources.volume("frus1864p1")) == "1864 pt.1")
        #expect(FacetRoutes.volumeLabel("frus1999v99", entry: resources.volume("frus1999v99")) == "frus1999v99")

        try await ServedFixture.run { client, _ in
            let fields = ["keywords": ["treaty"], "section": ["volumes"]]
            let standard = try await Self.section(client, fields)
            #expect(standard.rows.count == 3 && standard.rows.allSatisfy { $0.label == names[$0.key] })
            #expect(standard.rows.map(\.count) == standard.rows.map(\.count).sorted(by: >))
            for (sort, inOrder) in [(FacetSort.labelAscending, true), (.labelDescending, false)] {
                let sorted = try await Self.section(client, fields.merging(["facetSort": [sort.rawValue]]) { $1 })
                let byName = names.values.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
                #expect(sorted.rows.map(\.label) == (inOrder ? byName : byName.reversed()), "\(sort)")
            }
            for (typed, found) in [("khrushchev", ["frus1961-63v06"]), ("1969-76 v1", ["frus1969-76v01"]), ("frus1961", [])] {
                let filtered = try await Self.section(client, fields.merging(["facetFilter": [typed]]) { $1 })
                #expect(filtered.rows.map(\.key) == found, "\(typed)")
            }
        }
        NoteViewParityTests.expect(try SearchSetParityTests.app("Search/FacetPanelView.swift"), holds: [
            "case .volumes: return facets.volumes.map { FacetBucket(key: $0.key, label: Self.volumeLabel($0.key, entry: volumeEntry($0.key)), count: $0.count) }",
            "return VolumeLabels.distilledVolumeLabelParts(volumeId: volumeId, subseries: entry.subseries, title: entry.displayTitle)",
            #"guard let parts = volumeLabelParts(volumeId, entry: entry) else { return volumeId } return parts.topic.isEmpty ? parts.tag : "\(parts.topic) · \(parts.tag)""#,
        ], file: "FacetPanelView.swift")
    }

    /// A row of a section that narrows on a click says how the search changes, and the change makes the
    /// search `FacetNarrowing` makes, which finds the row's documents.
    @Test func eachRowNarrowsAsFacetNarrowingDoes() async throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        let kit = try await FixtureIndex.value().index.service
        try await ServedFixture.run { client, _ in
            var narrowed: Set<FacetSection> = []
            for keywords in Self.queries {
                let parameters = SearchParameters(keywords: keywords)
                let fields = SearchRequest.formFields(parameters)
                for section in [FacetSection.people, .documentType, .subjects] {
                    let api = try await Self.section(client, fields.merging(["section": [section.rawValue], "facetPageSize": ["all"]]) { $1 })
                    let buckets = FacetRoutes.buckets(section, in: try await kit.resultSetFacets(parameters: parameters, request: .one(section)),
                                                      resources: resources)
                    for row in api.rows {
                        let change = try #require(row.narrowing, "\(keywords), \(section), \(row.key)")
                        let kitBucket = try #require(buckets.first { $0.key == row.key }, "\(keywords), \(section), \(row.key)")
                        let bucket = try #require(FacetNarrowing.forBucket(kitBucket, in: section))
                        var expected = parameters
                        bucket.apply(to: &expected, resources: resources.indexing)
                        let applied = Self.applying(change, to: fields)
                        #expect(try SearchRequest(formEncoded: Self.query(applied)).parameters == expected, "\(keywords), \(section), \(row.key)")
                        #expect(try await Self.total(client, applied) == row.count, "\(keywords), \(section), \(row.label)")
                        narrowed.insert(section)
                    }
                }
                // Staged and descriptive rows carry no narrowing of their own.
                for section in [FacetSection.years, .volumes, .provenance] {
                    let api = try await Self.section(client, fields.merging(["section": [section.rawValue]]) { $1 })
                    #expect(api.rows.allSatisfy { $0.narrowing == nil }, "\(keywords), \(section)")
                }
            }
            #expect(narrowed == [.people, .documentType, .subjects])
        }
    }

    /// Apply resolves a staged selection over the section's whole list, as `FacetSelection.resolved(from:)`
    /// does, into the filter `FacetSelectionApplier` sets, and the search it gives counts the chosen rows.
    @Test func aStagedSelectionResolvesAsTheKitResolvesIt() async throws {
        let kit = try await FixtureIndex.value().index.service
        let resources = try ServerResources.load(from: ServedFixture.resources)
        try await ServedFixture.run { client, _ in
            let parameters = SearchParameters(keywords: "treaty")
            let fields = SearchRequest.formFields(parameters)
            for section in [FacetSection.years, .volumes] {
                let buckets = FacetRoutes.buckets(section, in: try await kit.resultSetFacets(parameters: parameters, request: .one(section)),
                                                  resources: resources)
                try #require(buckets.count >= 3, "\(section) needs rows to choose among")
                let keys = buckets.map(\.key)
                let choices: [(included: [String], excluded: [String])] = [
                    ([keys[0], keys[2]], []), ([], [keys[1]]), (keys, []), ([], keys),
                ]
                for (included, excluded) in choices {
                    var query = fields
                    query["section"] = [section.rawValue]
                    if !included.isEmpty { query["include"] = included }
                    if !excluded.isEmpty { query["exclude"] = excluded }
                    let response = try await client.execute(uri: "/api/v1/search/facets/selection?\(Self.query(query))", method: .get)
                    let api = try ServedFixture.decode(SearchFacetSelection.self, response)
                    let resolved = FacetSelection(included: Set(included), excluded: Set(excluded)).resolved(from: keys)
                    var expected = parameters
                    FacetSelectionApplier.apply(section, keys: resolved, to: &expected)
                    let context = "\(section), included \(included), excluded \(excluded)"
                    #expect(api.section == section.rawValue && api.keys == resolved, "\(context)")
                    let applied = Self.applying(api.change, to: fields)
                    #expect(try SearchRequest(formEncoded: Self.query(applied)).parameters == expected, "\(context)")
                    // The search counts the chosen rows' documents: each document has one year and one
                    // volume. A volume selection that excludes every row clears the filter instead.
                    let chosen = buckets.filter { resolved?.contains($0.key) ?? false }.map(\.count).reduce(0, +)
                    let all = buckets.map(\.count).reduce(0, +)
                    let total = try await Self.total(client, applied)
                    if section == .volumes, resolved?.isEmpty ?? true {
                        #expect(api.change.fields["volumeIds"] == nil && total == all, "\(context)")
                    } else {
                        #expect(total == chosen, "\(context)")
                    }
                }
                // A key the section's list does not hold, as rows counted before a new index can be, is
                // refused, where the kit would drop it: rather than widen the search, the browser counts again.
                var stale = fields
                stale["section"] = [section.rawValue]
                stale["include"] = ["no such key", keys[0]]
                let response = try await client.execute(uri: "/api/v1/search/facets/selection?\(Self.query(stale))", method: .get)
                #expect(response.status == .conflict && String(buffer: response.body).contains("SECTION_CHANGED"), "\(section)")
            }
        }
    }
}
