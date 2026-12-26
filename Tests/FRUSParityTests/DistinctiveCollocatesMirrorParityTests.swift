// What the server and the browser app mirror of the app's Distinctive measure and its Collocates panel (PLAN's S29f),
// held to the app's source at the pin, line beside line, where the kit does not hold it: the Word Cloud's ranking of its
// count (`WordCloudView.recomputeKeyness`), which the kit takes the series' documents and the words hidden from since
// FRUS-Explorer#2299 (`KeynessCloud.rank(distinctiveOf:hiding:termLimit:availability:minimumScopeCount:)`), its caveat,
// its count line and its bar; Collocates' rebuild over the results kept (`SearchView.rebuildCollocation`), the panel's
// windows, orders and caveat (`CollocationView`, `CollocationOrder`), whose note, what it says of the set it measured
// (`ResultSetScope.collocationNote`), and rows are the kit's since FRUS-Explorer#2205 (`CollocationCaveatCopy`), which
// the server calls where the app does; where the note and what *unpriced* means stand in the list
// (`CollocationListRow`, FRUS-Explorer#2290); the browser's keys for the window and the order
// (`SearchCollocationDefaults`) and its rows' numbers; every word the server writes and copy.ts holds, under the app's
// key; and, where the server says something of its own in place of the app's words, the two beside each other with the
// reason.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct DistinctiveCollocatesMirrorParityTests {
    static let collocationView = "Search/CollocationView.swift"
    static let searchView = "Search/SearchView.swift"
    static let searchSheet = "App/SearchSheet.swift"
    static let scope = "kit:FRUSCoreKit/Search/ResultSetScope.swift"
    static let macSearch = "App/MacSearchViewModel.swift"
    static let cloudView = "Analytics/WordCloud/WordCloudView.swift"
    static let baseline = "Analytics/WordCloud/BundledKeynessBaseline.swift"
    static let collocates = "Sources/FRUSLightAPI/Collocates.swift"
    static let distinctive = "Sources/FRUSLightAPI/WordCloudDistinctive.swift"
    static let readings = "web:search/Readings.tsx"
    static let screen = "web:cloud/CloudScreen.tsx"
    static let copy = "web:copy.ts"

    @Test func collocatesAreRebuiltAsTheAppsPanelRebuildsThem() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.searchSheet, #"guard !results.isEmpty else { collocation = .unavailable(.noMatches); return }"#,
             Self.collocates, #"guard !results.isEmpty else { return .unavailable(.noMatches) }"#),
            (Self.searchSheet, #"let availability = BundledKeynessBaseline.baseline( for: .allTerms, tuning: configuration.tuning, includeDiplomatic: configuration.includeDiplomatic, languageAnalysis: configuration.languageAnalysis)"#,
             Self.collocates, #"let availability = references.baseline( for: .allTerms, tuning: configuration.tuning, includeDiplomatic: configuration.includeDiplomatic, languageAnalysis: configuration.languageAnalysis, tokenizer: WordCloudLive.tagger.identity)"#),
            (Self.searchSheet, #"case .unavailable(.noArtifact), .unavailable(.lensNotPriced): collocation = .unavailable(.noArtifact); return"#,
             Self.collocates, #"case .unavailable(.noArtifact), .unavailable(.lensNotPriced): return .unavailable(.noArtifact)"#),
            (Self.searchSheet, #"case .unavailable(.languageAnalysisUnavailable): collocation = .unavailable(.languageAnalysisUnavailable); return"#,
             Self.collocates, #"case .unavailable(.languageAnalysisUnavailable): return .unavailable(.languageAnalysisUnavailable)"#),
            (Self.searchSheet, #"case .unavailable(.configurationMismatch(let mismatches)): collocation = .unavailable(.configurationMismatch(mismatches)); return"#,
             Self.collocates, #"case .unavailable(.configurationMismatch(let mismatches)): return .unavailable(.configurationMismatch(mismatches))"#),
            (Self.searchSheet, #"case .available(let found): reference = found"#,
             Self.collocates, #"case .available(let found): reference = found"#),
            (Self.searchSheet, #"windowSize: collocationWindow, configuration: configuration, reference: reference)"#,
             Self.collocates, #"windowSize: window, configuration: configuration, reference: reference,"#),
            (Self.searchSheet, #"} catch is CancellationError {"#,
             Self.collocates, #"} catch is CancellationError { throw CancellationError()"#),
            (Self.searchSheet, #"} catch { collocation = .unavailable(.scanFailed) }"#,
             Self.collocates, #"return .unavailable(.scanFailed)"#),
            // The whole retained set, less what Checklist Mode hides, as `displayedResults` is: not the page.
            (Self.searchSheet, #"let results = searchVM.displayedResults"#,
             Self.collocates, #"let shown = search.sort.sorted(loaded.filter { !search.hides($0) })"#),
            // The order a scan reads the results in, which decides what one the budget stops reads: the list's as shown, in the
            // order chosen, less what Checklist Mode hides.
            (Self.macSearch, #"private func shown(_ rows: [SearchResult]) -> [SearchResult] { let sorted = sortOrder.sorted(rows) let hidden = hiddenReviewedKeys guard !hidden.isEmpty else { return sorted } return sorted.filter { !hidden.contains(Self.reviewedKey(volumeId: $0.volumeId, documentId: $0.documentId)) } }"#,
             Self.collocates, #"let shown = search.sort.sorted(loaded.filter { !search.hides($0) }) let outcome = try await outcome(of: shown,"#),
            // iOS's panel rebuilds as the Mac's does.
            (Self.searchView, #"guard !results.isEmpty else { collocation = .unavailable(.noMatches); return }"#,
             Self.collocates, #"guard !results.isEmpty else { return .unavailable(.noMatches) }"#),
            ("kit:FRUSCoreKit/Search/CollocationConfiguration.swift", #"public static func configured(tuning: WordCloudTuning, includeDiplomatic: Bool, languageAnalysis: NaturalLanguageHealth, stopwords: WordCloudStopwordSet, lexicons: WordCloudLexiconSet) -> CollocationConfiguration {"#,
             Self.collocates, #"let configuration = CollocationConfiguration.configured( tuning: settings.tuning, includeDiplomatic: settings.includeDiplomatic, languageAnalysis: WordCloudLive.tagger.health, stopwords: stopwords, lexicons: lexicons)"#),
            ("Search/CollocationService.swift", #"let includeDiplomatic = UserDefaults.standard .object(forKey: WordCloudSettings.Keys.excludeBoilerplate) as? Bool ?? true"#,
             Self.collocates, #"tuning: settings.tuning, includeDiplomatic: settings.includeDiplomatic,"#),
        ])
    }

    @Test func thePanelsControlsOrdersAndCaveatAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.collocationView, #"static let windowSizes = [5, 10, 20, 50]"#,
             Self.collocates, #"static let windowSizes = [5, 10, 20, 50]"#),
            (Self.searchSheet, #"@AppStorage(SearchCollocationDefaults.windowKey) private var collocationWindow = 10"#,
             Self.collocates, #"static let defaultWindow = 10"#),
            (Self.collocationView, #"case evidence"#, Self.collocates, #"case evidence"#),
            (Self.collocationView, #"case effect"#, Self.collocates, #"case effect"#),
            (Self.collocationView, #"return scores.sorted { $0.logLikelihood == $1.logLikelihood ? $0.term < $1.term : $0.logLikelihood > $1.logLikelihood }"#,
             Self.collocates, #"return scores.sorted { $0.logLikelihood == $1.logLikelihood ? $0.term < $1.term : $0.logLikelihood > $1.logLikelihood }"#),
            (Self.collocationView, #"func unpriced(_ s: KeynessScore) -> Bool { Self.isUnpriced(s, cutoffCount: cutoffCount) } return scores.sorted { if unpriced($0) != unpriced($1) { return !unpriced($0) } return $0.logRatio == $1.logRatio ? $0.term < $1.term : $0.logRatio > $1.logRatio }"#,
             Self.collocates, #"func unpriced(_ s: KeynessScore) -> Bool { Self.isUnpriced(s, cutoffCount: cutoffCount) } return scores.sorted { if unpriced($0) != unpriced($1) { return !unpriced($0) } return $0.logRatio == $1.logRatio ? $0.term < $1.term : $0.logRatio > $1.logRatio }"#),
            // What is unpriced, one test for the order, a row's numbers and where the definition stands (FRUS-Explorer#2290).
            (Self.collocationView, #"static func isUnpriced(_ score: KeynessScore, cutoffCount: Int) -> Bool { score.referenceCount == 0 && cutoffCount > 1 }"#,
             Self.collocates, #"static func isUnpriced(_ score: KeynessScore, cutoffCount: Int) -> Bool { score.referenceCount == 0 && cutoffCount > 1 }"#),
            (Self.collocationView, #"for (index, score) in order.apply(to: scores, cutoffCount: cutoffCount).enumerated() {"#,
             Self.collocates, #"(order.rawValue, order.apply(to: result.scores, cutoffCount: result.referenceCutoffCount).compactMap { position[$0.term] })"#),
            (Self.collocationView, #"if CollocationOrder.isUnpriced(score, cutoffCount: result.referenceCutoffCount) {"#,
             Self.collocates, #"unpriced: CollocationRules.Order.isUnpriced(score, cutoffCount: result.referenceCutoffCount),"#),
            // The note and a row's numbers, the kit's sentences since FRUS-Explorer#2205, called as the app calls them: the
            // set measured and how much of it the scan read, in one sentence, how a phrase's words were read, where the scan
            // stopped, and the occurrences the per-document bound left out; then, under Evidence alone, what the score is, which
            // the answer gives apart, since the page changes the order without asking again.
            (Self.collocationView, #"scope.collocationNote(occurrences: result.anchorCount, documents: result.documentsScanned, wordsSoughtTogether: result.wordsSoughtTogether)"#,
             Self.collocates, #"facts.scope.collocationNote(occurrences: result.anchorCount, documents: result.documentsScanned, wordsSoughtTogether: result.wordsSoughtTogether),"#),
            (Self.collocationView, #"if result.wasBounded { parts.append(CollocationCaveatCopy.bounded(offered: result.documentsOffered, inScope: result.documentsInScope)) }"#,
             Self.collocates, #"if result.wasBounded { parts.append(CollocationCaveatCopy.bounded(offered: result.documentsOffered, inScope: result.documentsInScope, locale: SearchItem.locale)) }"#),
            (Self.collocationView, #"if result.omittedAnchorCount > 0 { parts.append(CollocationCaveatCopy.omitted(result.omittedAnchorCount)) }"#,
             Self.collocates, #"if result.omittedAnchorCount > 0 { parts.append(CollocationCaveatCopy.omitted(result.omittedAnchorCount, locale: SearchItem.locale)) }"#),
            (Self.collocationView, #"if order == .evidence { parts.append(CollocationCaveatCopy.score) }"#,
             Self.collocates, #"answer.scoreNote = CollocationCaveatCopy.score"#),
            (Self.collocationView, #"return parts.joined(separator: " ")"#, Self.collocates, #"return parts.joined(separator: " ")"#),
            // What *unpriced* means, given where a word of the list is, whose row the page puts just above the first.
            (Self.collocationView, #"case .unpricedDefinition: noteRow(CollocationCaveatCopy.unpriced(cutoff: result.referenceCutoffCount), identifier: Self.unpricedDefinitionIdentifier)"#,
             Self.collocates, #"if answer.items.contains(where: \.unpriced) { answer.unpricedNote = CollocationCaveatCopy.unpriced(cutoff: result.referenceCutoffCount, locale: SearchItem.locale) }"#),
            (Self.collocationView, #"let formatted = fold >= 10 ? fold.formatted(.number.precision(.fractionLength(0))) : fold.formatted(.number.precision(.fractionLength(1)))"#,
             Self.collocates, #"let formatted = fold >= 10 ? fold.formatted(.number.precision(.fractionLength(0)).locale(SearchItem.locale)) : fold.formatted(.number.precision(.fractionLength(1)).locale(SearchItem.locale))"#),
            (Self.collocationView, #"if CollocationOrder.isUnpriced(score, cutoffCount: result.referenceCutoffCount) { return CollocationCaveatCopy.rowCountsUnpriced(fold: formatted, nearby: score.scopeCount, cutoff: result.referenceCutoffCount) }"#,
             Self.collocates, #"if Order.isUnpriced(score, cutoffCount: result.referenceCutoffCount) { return CollocationCaveatCopy.rowCountsUnpriced(fold: formatted, nearby: score.scopeCount, cutoff: result.referenceCutoffCount, locale: SearchItem.locale) }"#),
            (Self.collocationView, #"return CollocationCaveatCopy.rowCounts(fold: formatted, nearby: score.scopeCount, seriesWide: score.referenceCount)"#,
             Self.collocates, #"return CollocationCaveatCopy.rowCounts(fold: formatted, nearby: score.scopeCount, seriesWide: score.referenceCount, locale: SearchItem.locale)"#),
            (Self.collocationView, #"Text(CountCopy.phrase($0, one: String(localized: "search.collocation.window.one", defaultValue: "±%@ word"), many: String(localized: "search.collocation.window.many", defaultValue: "±%@ words"))).tag($0)"#,
             Self.collocates, #"CountCopy.phrase(size, one: appWords("search.collocation.window.one", "±%@ word"), many: appWords("search.collocation.window.many", "±%@ words"), locale: SearchItem.locale)"#),
            // What the set measured over says of itself: the kit's scope over the keyword route's values, as the Mac's
            // window builds it, whose note says whether the fetch stopped short and what Checklist Mode excludes.
            (Self.macSearch, #"ResultSetScope(loaded: results.count, shown: displayedResults.count, fetchLimit: lastFetchLimit, totalMatchCount: totalMatchCount,"#,
             Self.collocates, #"ResultSetScope(loaded: loaded, shown: shown, fetchLimit: SearchRequest.retainedLimit, totalMatchCount: total,"#),
            (Self.macSearch, #"appliedCorpusTruncation: filterVM?.appliedWorkingCorpusTruncation, route: executedRoute,"#,
             Self.collocates, #"appliedCorpusTruncation: insideTruncatedCorpus ? .truncated(total: nil) : nil, route: .keywords,"#),
            (Self.scope, #"public func collocationNote(occurrences: Int, documents: Int, wordsSoughtTogether together: WordsSoughtTogether? = nil) -> String {"#,
             Self.collocates, #"facts.scope.collocationNote(occurrences:"#),
            // The settings that count words unlike the series' counts, one or several, as Distinctive names them.
            (Self.collocationView, #"let differences = WordCloudSettingNames.differences(mismatches) let sentence = differences.count > 1 ?"#,
             Self.collocates, #"let differences = CloudRules.settingDifferences(mismatches) let sentence = differences.count > 1 ?"#),
            (Self.collocationView, #"return String(format: sentence, differences.joined(separator: "; "))"#,
             Self.collocates, #"return String(format: sentence, differences.joined(separator: "; "))"#),
        ])
    }

    /// Distinctive ranks a count's tally of the scope's documents of the series, less the words hidden from this cloud, which
    /// the kit takes from the count itself since FRUS-Explorer#2299 (`rank(distinctiveOf:)`), against the reference the kit's
    /// lookup finds; and its line counts those documents.
    @Test func distinctiveRanksTheTermsShownAsTheAppsViewRanksThem() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.cloudView, #"keyness = KeynessCloud.rank(distinctiveOf: result, hiding: sessionHiddenWords, termLimit: Self.termLimit, lens: lens, tuning: WordCloudSettings.tuning, includeDiplomatic: excludeBoilerplate, languageAnalysis: languageAnalysis)"#,
             Self.distinctive, #"let outcome = KeynessCloud.rank(distinctiveOf: result, hiding: hidden, termLimit: WordCloudLive.termLimit,"#),
            // The app's own form of the kit's ranking, whose lookup and floor the server passes as it does.
            (Self.baseline, #"rank(distinctiveOf: result, hiding: hidden, termLimit: termLimit, availability: BundledKeynessBaseline.baseline(for: lens, tuning: tuning, includeDiplomatic: includeDiplomatic, languageAnalysis: languageAnalysis), minimumScopeCount: minimumScopeCount ?? Self.minimumScopeCount(for: tuning))"#,
             Self.distinctive, #"termLimit: WordCloudLive.termLimit, availability: references.baseline(for: lens, tuning: settings.tuning, includeDiplomatic: settings.includeDiplomatic, languageAnalysis: result.languageAnalysis ?? WordCloudLive.tagger.health, tokenizer: WordCloudLive.tagger.identity), minimumScopeCount: KeynessCloud.minimumScopeCount(for: settings.tuning))"#),
            (Self.cloudView, #"result.languageAnalysis ?? languageHealth"#,
             Self.distinctive, #"languageAnalysis: result.languageAnalysis ?? WordCloudLive.tagger.health,"#),
            (Self.cloudView, #"return KeynessCloud.layoutTerms(ranking.scores)"#, Self.distinctive, #"reading.layout = KeynessCloud.layoutTerms(ranking.scores)"#),
            (Self.cloudView, #"for: displayState, shownTerms: ranking?.scores.count ?? visibleTerms.count, documentCount: (ranking == nil ? nil : result.series?.documentCount) ?? result.documentCount) {"#,
             Self.distinctive, #"let documents = result.series?.documentCount ?? result.documentCount reading.countLine = countLine(terms: ranking.scores.count, documents: documents)"#),
            // The page's own count of the words left, once some are hidden from it, over the same documents.
            (Self.cloudView, #"documentCount: (ranking == nil ? nil : result.series?.documentCount) ?? result.documentCount) {"#,
             Self.screen, #"const documents = ranked?.documentCount ?? answer.documentCount;"#),
            (Self.cloudView, #"if ranking.rankedAmongTopFrequent {"#, Self.distinctive, #"if ranking.rankedAmongTopFrequent {"#),
            (Self.cloudView, #"String(localized: "wordcloud.keyness.caveat.truncated %@", defaultValue: "Ranked among this scope’s %@ most frequent words."), ranking.candidateCount.formatted()))"#,
             Self.distinctive, #"appWords("wordcloud.keyness.caveat.truncated %@", "Ranked among this scope’s %@ most frequent words."), grouped(ranking.candidateCount)))"#),
            (Self.cloudView, #"parts.append(CountCopy.phrase(ranking.minimumScopeCount, one: String(localized: "wordcloud.keyness.caveat.complete.one", defaultValue: "Ranked over every word occurring at least %@ time here."), many: String(localized: "wordcloud.keyness.caveat.complete.many", defaultValue: "Ranked over every word occurring at least %@ times here.")))"#,
             Self.distinctive, #"parts.append(CountCopy.phrase(ranking.minimumScopeCount, one: appWords("wordcloud.keyness.caveat.complete.one", "Ranked over every word occurring at least %@ time here."), many: appWords("wordcloud.keyness.caveat.complete.many", "Ranked over every word occurring at least %@ times here."), locale: SearchItem.locale))"#),
            (Self.cloudView, #"if ranking.referenceCutoffCount > 1 {"#, Self.distinctive, #"if ranking.referenceCutoffCount > 1 {"#),
            (Self.cloudView, #"ranking.referenceCutoffCount.formatted()))"#,
             Self.distinctive, #"grouped(ranking.referenceCutoffCount)))"#),
            (Self.cloudView, #"if ranking?.isUnpriced(score) == true, let cutoff = ranking?.referenceCutoffCount {"#,
             Self.distinctive, #"unpriced: ranking.isUnpriced(score),"#),
            (Self.cloudView, #"let differences = WordCloudSettingNames.differences(mismatches) return String(format: differences.count > 1 ?"#,
             Self.distinctive, #"let differences = settingDifferences(mismatches) return String(format: differences.count > 1 ?"#),
            (Self.cloudView, #"differences.joined(separator: "; "))"#, Self.distinctive, #"differences.joined(separator: "; "))"#),
            (Self.cloudView, #"guard fold.isFinite, fold > 0 else { return "" }"#,
             Self.screen, #"const fold = Number.isFinite(score.fold) && score.fold > 0 ? words.foldPhrase(multiple) : '';"#),
            (Self.cloudView, #"let fraction = maxScore > 0 ? CGFloat(max(0, min(1, score / maxScore))) : 0"#,
             Self.screen, #"style={{ width: `${Math.round(60 * Math.max(0, Math.min(1, term.score.logLikelihood / maxScore)))}px` }}"#),
            (Self.cloudView, #"let maxScore = scores.first?.logLikelihood ?? 1"#, Self.screen, #"const maxScore = scores?.[0]?.logLikelihood ?? 1;"#),
            (Self.cloudView, #"Text("\(foldDifference(score)) · \(countsCaption(for: score))")"#, Self.screen, #"{fold ? `${fold} · ${counts}` : counts}"#),
        ])
    }

    @Test func theBrowsersKeysAndNumbersAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.collocationView, #"static let windowKey = "frus.search.collocation.window""#,
             Self.readings, #"const collocationKeys = { window: 'frus.search.collocation.window', order: 'frus.search.collocation.order' };"#),
            (Self.collocationView, #"static let orderKey = "frus.search.collocation.order""#,
             Self.readings, #"order: 'frus.search.collocation.order' };"#),
            (Self.collocationView, #"static let windowSizes = [5, 10, 20, 50]"#, Self.readings, #"const collocationWindows = [5, 10, 20, 50];"#),
            (Self.searchSheet, #"private var collocationWindow = 10"#, Self.readings, #"return collocationWindows.includes(value) ? value : 10;"#),
            (Self.searchSheet, #"private var collocationOrderRaw = CollocationOrder.evidence.rawValue"#,
             Self.readings, #"return storedValue(collocationKeys.order) === 'effect' ? 'effect' : 'evidence';"#),
            (Self.collocationView, #"let formatted = fold >= 10 ? fold.formatted(.number.precision(.fractionLength(0))) : fold.formatted(.number.precision(.fractionLength(1)))"#,
             Self.copy, #"fold >= 10 ? fold.toLocaleString('en-US', { maximumFractionDigits: 0, roundingMode: 'halfEven' }) : fold.toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 1, roundingMode: 'halfEven' }),"#),
            (Self.collocationView, #"case .evidence: return Self.scoreFormatter.string(from: NSNumber(value: score.logLikelihood)) ?? """#,
             Self.readings, #"{order === 'evidence' ? copy.collocates.evidence(neighbour.logLikelihood) : copy.collocates.concentration(multiple)}"#),
            (Self.collocationView, #"f.maximumFractionDigits = 1 f.minimumFractionDigits = 1"#,
             Self.copy, #"logLikelihood.toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 1, roundingMode: 'halfEven' }),"#),
            (Self.collocationView, #"fold.formatted(.number.precision(.fractionLength(1)))) + "×""#, Self.copy, #"concentration: (multiple: string) => `${multiple}×`,"#),
            // The notes are rows of the list (FRUS-Explorer#2290): what the scan measured first, with what the score is under
            // Evidence; then what a ranking of printed forms says; and what *unpriced* means just above the first word marked so
            // in the order shown.
            (Self.collocationView, #"noteRow(scanNote(result), identifier: Self.noteIdentifier)"#,
             Self.readings, #"{scanNote && <li className="caption collocates-note">{scanNote}</li>}"#),
            (Self.collocationView, #"if order == .evidence { parts.append(CollocationCaveatCopy.score) } return parts.joined(separator: " ")"#,
             Self.readings, #"const scanNote = [collocates.caveat, order === 'evidence' ? collocates.scoreNote : undefined].filter(Boolean).join(' ');"#),
            (Self.collocationView, #"if let note = result.printedFormsNote { printedFormsNoteRow(note) }"#,
             Self.readings, #"{collocates.printedFormsNote && <li className="caption collocates-note">{collocates.printedFormsNote}</li>}"#),
            (Self.collocationView, #"ForEach(CollocationListRow.rows(for: result.scores, order: order, cutoffCount: result.referenceCutoffCount)) { row in"#,
             Self.readings, #"const positions = collocates.orders[order] ?? collocates.items.map((_, index) => index);"#),
            (Self.collocationView, #"for (index, score) in order.apply(to: scores, cutoffCount: cutoffCount).enumerated() { if !defined, CollocationOrder.isUnpriced(score, cutoffCount: cutoffCount) { rows.append(.unpricedDefinition) defined = true } rows.append(.word(rank: index + 1, score: score)) } return rows"#,
             Self.readings, #"const neighbours = positions.flatMap((position) => collocates.items[position] ?? []); const firstUnpriced = neighbours.findIndex((neighbour) => neighbour.unpriced);"#),
            (Self.collocationView, #"rows.append(.word(rank: index + 1, score: score))"#,
             Self.readings, #"{index === firstUnpriced && collocates.unpricedNote && <li className="caption collocates-note">{collocates.unpricedNote}</li>} <CollocatesRow neighbour={neighbour} rank={index + 1} order={order} />"#),
            (Self.collocationView, #"enum CollocationOrder: String, CaseIterable, Sendable { /// Log-likelihood — the corpus-linguistics standard, and comparable with published figures. case evidence"#,
             Self.readings, #"const collocationOrders: readonly CollocationOrder[] = ['evidence', 'effect'];"#),
        ])
    }

    /// Where the server says something of its own in place of the app's words, both, each pair with why: a change to the app's
    /// sentence asks whether the server's should change too. Counts of the series that could not be read are
    /// `ServerWordsParityTests`' (`serverCouldNotRead`).
    @Test func theServersOwnWordsAreHeldBesideTheApps() throws {
        let words = "kit:FRUSCoreKit/Search/Collocation.swift"
        try ArchivalAndSeriesMirrorParityTests.expect([
            // The page has no panel to close; loading it again asks again.
            (Self.collocationView, #"defaultValue: "The app couldn’t finish reading your results. Close Collocates and open it again.""#,
             Self.collocates, #"return "This server couldn’t finish reading your results. Reload the page to try again.""#),
            // A device's language analysis fails for a while and may recover; a server's tagger reduces words or never does
            // (FRUS-Explorer#1972).
            (Self.collocationView, #"defaultValue: "This device’s language analysis isn’t reducing words to their dictionary forms right now, so the words near your matches can’t be compared with the series’ word counts. The app checks again each time you come back to it, and this panel updates if it recovers; if it doesn’t, quitting and reopening the app may restore it.""#,
             Self.collocates, #"return "This server’s tagger doesn’t reduce words to their dictionary forms, so the words near your matches were counted as printed, and this server couldn’t read its counts of printed words for the series to compare them with.""#),
            (words, #"defaultValue: "Compared as printed: this device’s language analysis isn’t reducing words to their dictionary forms right now, so “negotiate” and “negotiated” count as two words, here and in the series’ word counts. A device that does reduce them (a Mac, or another iPhone or iPad) can rank these words differently.""#,
             Self.collocates, #"return "Compared as printed: this server’s tagger doesn’t reduce words to their dictionary forms, so “negotiate” and “negotiated” count as two words, here and in the series’ word counts. A device that does reduce them can rank these words differently.""#),
            (Self.cloudView, #"defaultValue: "These words were counted as printed, because this device’s language analysis wasn’t reducing them to their dictionary forms, and the app couldn’t read its counts of printed words for the series. Choose Frequency instead. The app checks again each time you come back to it, and the cloud is counted again if the analysis recovers; if it doesn’t, quitting and reopening the app may restore it.""#,
             Self.distinctive, #"return "These words were counted as printed, because this server’s tagger doesn’t reduce them to their dictionary forms, and this server couldn’t read its counts of printed words for the series. Choose Frequency instead.""#),
            (Self.cloudView, #"defaultValue: "Counted and compared as printed: this device isn’t reducing words to their dictionary forms right now, so “negotiate” and “negotiated” are two words, here and in the series’ word counts. A device that does reduce them (a Mac, or another iPhone or iPad) can rank these words differently.""#,
             Self.distinctive, #"return "Counted and compared as printed: this server’s tagger doesn’t reduce words to their dictionary forms, so “negotiate” and “negotiated” are two words, here and in the series’ word counts. A device that does reduce them can rank these words differently.""#),
        ])
    }

    /// Every word the two new server files write through `appWords`, each where the app's source writes it under its key.
    @Test func theAppsWordsAreTheServers() throws {
        let apps = try [Self.collocationView, Self.scope, Self.cloudView].map(ArchivalAndSeriesMirrorParityTests.source).joined(separator: " ")
        let server = try [Self.collocates, Self.distinctive].map(ArchivalAndSeriesMirrorParityTests.source).joined(separator: " ")
        let pattern = try NSRegularExpression(pattern: #"appWords\("((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)"\)"#)
        let words = pattern.matches(in: server, range: NSRange(server.startIndex..., in: server)).map { match in
            (key: String(server[Range(match.range(at: 1), in: server)!]), value: String(server[Range(match.range(at: 2), in: server)!]))
        }
        // Fewer since FRUS-Explorer#2205, whose note and rows the server takes from the kit.
        #expect(words.count >= 20, "the server writes \(words.count) of the app's words")
        for word in words {
            #expect(NoteViewParityTests.writes(apps, word.key, word.value), "the app writes \(word.key) as \(word.value)")
        }
    }

    /// The app's words copy.ts takes for Collocates and Distinctive, each where the app's source writes it, and the
    /// phrases it composes from the app's.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            (Self.collocationView, "search.collocation.window.label", "Within", "collocates", "within"),
            (Self.collocationView, "search.collocation.order.label", "Rank by", "collocates", "rankBy"),
            (Self.collocationView, "search.collocation.loading", "Reading the words around your matches…", "collocates", "loading"),
            (Self.collocationView, "search.collocation.order.evidence", "Evidence", "collocates", "evidence"),
            (Self.collocationView, "search.collocation.order.effect", "Concentration", "collocates", "effect"),
            (Self.cloudView, "wordcloud.word.search", "Search for this term", "collocates", "searchHint"),
            (Self.searchView, "search.mode.collocates", "Collocates", "readings", "collocates"),
            (Self.cloudView, "wordcloud.keyness.unavailable.title", "No Distinctive Ranking", "wordCloud", "keynessTitle"),
        ]
        for word in words {
            let app = try ArchivalAndSeriesMirrorParityTests.source(word.file)
            #expect(NoteViewParityTests.writes(app, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            let block = try NoteViewParityTests.block(word.block, of: copy)
            #expect(block.contains("\(word.web): '\(word.value)'"), "copy.ts's \(word.block) block has \(word.web): \(word.value)")
        }
        let view = try ArchivalAndSeriesMirrorParityTests.source(Self.collocationView)
        let cloud = try ArchivalAndSeriesMirrorParityTests.source(Self.cloudView)
        let collocates = try NoteViewParityTests.block("collocates", of: copy)
        let wordCloud = try NoteViewParityTests.block("wordCloud", of: copy)
        // The Within picker's choices.
        #expect(NoteViewParityTests.writes(view, "search.collocation.window.one", "±%@ word")
                && NoteViewParityTests.writes(view, "search.collocation.window.many", "±%@ words")
                && collocates.contains("window: (size: number) => `±${size.toLocaleString('en-US')} ${size === 1 ? 'word' : 'words'}`,"))
        // A neighbour's row is the kit's since FRUS-Explorer#2205 (`CollocationCaveatCopy.rowCounts`), which the server sends.
        #expect(!collocates.contains("nearby ·") && !collocates.contains("row:") && !collocates.contains("rowUnpriced:"))
        // A Distinctive row's multiple, its counts in their two forms, and the app's reading of it aloud.
        #expect(NoteViewParityTests.writes(cloud, "wordcloud.keyness.row.fold %@", "%@× more often here")
                && wordCloud.contains("foldPhrase: (multiple: string) => `${multiple}× more often here`"))
        #expect(NoteViewParityTests.writes(cloud, "wordcloud.keyness.row.counts %@ %@", "%1$@ here · %2$@ series-wide")
                && wordCloud.contains("`${here.toLocaleString('en-US')} here · ${seriesWide.toLocaleString('en-US')} series-wide`"))
        #expect(NoteViewParityTests.writes(cloud, "wordcloud.keyness.row.counts.unpriced %@ %@", "%1$@ here · fewer than %2$@ series-wide (unpriced)")
                && wordCloud.contains("`${here.toLocaleString('en-US')} here · fewer than ${cutoff.toLocaleString('en-US')} series-wide (unpriced)`"))
        #expect(NoteViewParityTests.writes(cloud, "wordcloud.keyness.row.a11y.v2 %@ %@ %@", "score %@; %@; %@")
                && wordCloud.contains("keynessA11y: (value: string, fold: string, counts: string) => `score ${value}; ${fold}; ${counts}`"))
        // The refusal S24i offered in the picker's place is gone, and so is Distinctive's.
        #expect(!copy.contains("collocatesUnavailable") && !copy.contains("keynessReason"))
    }
}
