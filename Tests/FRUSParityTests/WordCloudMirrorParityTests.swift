// What the server and the browser app mirror of the app's Word Cloud (PLAN's S24i, S29e), held to the app's source at
// the pin, line beside line, where the kit does not hold it: since S29e the server calls the kit's tokenizer assembly
// (`WordCloudTokenizer.configured`), its scope's signatures (`WordCloudScope(signature:)`) and its count
// (`WordCloudCount.count`), and holds what stays the app's: `BundledCloudVectors`' reading of a scope's list and
// `LensChip`'s words; its settings bench (`WordCloudBench`); `WordCloudSettings`' lists and their JSON as
// `SettingsSyncCoordinator` syncs it; `WordCloudDisplayState`'s states, count lines and the lenses a health leaves;
// the resolver (`WordCloudScopeResolver`), each scope's documents, limits and title; the loader's term limit and its
// scopes that outlast a request (`WordCloudLoader`); the service's count, the series' list it is given (PLAN's S38a)
// and what keys it (`WordFrequencyService`); the scope menu (`WordCloudScopeBar`) and the scoped hand-off; the
// generator's layer; the browser's layout (`WordCloudLayout`), palette, typefaces and densities, and the settings pane's
// controls; every word the server writes and copy.ts holds, under the app's key; and, where the web says something of its
// own in place of the app's words, the two beside each other with the reason.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct WordCloudMirrorParityTests {
    static let bundled = "Analytics/WordCloud/BundledCloudVectors.swift"
    static let backdrop = "Analytics/WordCloud/WordCloudBackdropView.swift"
    static let configured = "kit:FRUSCoreKit/Analytics/WordCloud/WordCloudTokenizer+Configured.swift"
    static let bench = "Analytics/WordCloud/WordCloudBench.swift"
    static let settings = "Analytics/WordCloud/WordCloudSettings.swift"
    static let sync = "Settings/SettingsSyncCoordinator.swift"
    static let view = "Analytics/WordCloud/WordCloudView.swift"
    static let resolver = "Analytics/WordCloud/WordCloudScopeResolver.swift"
    static let lensUI = "Analytics/WordCloud/WordCloudLens+UI.swift"
    static let keyness = "kit:FRUSCoreKit/Analytics/WordCloud/KeynessCloud.swift"
    static let layout = "Analytics/WordCloud/WordCloudLayout.swift"
    static let models = "Analytics/WordCloud/WordCloudModels.swift"
    static let scope = "kit:FRUSCoreKit/Analytics/WordCloud/WordCloudScope.swift"
    static let lexicons = "Analytics/WordCloud/WordCloudLexicons.swift"
    static let pane = "Settings/WordCloudSettingsView.swift"
    static let rail = "DocumentView/ResearchRailView.swift"
    static let menu = "App/FRUSExplorerApp.swift"
    static let runner = "kit:CloudVectorsGeneratorCore/CloudVectorsRunner.swift"
    static let server = "Sources/FRUSLightAPI/WordCloud.swift"
    static let live = "Sources/FRUSLightAPI/WordCloudLive.swift"
    static let loader = "Analytics/WordCloud/WordCloudLoader.swift"
    static let service = "Analytics/WordCloud/WordFrequencyService.swift"
    static let searchCut = "kit:FRUSCoreKit/Analytics/Export/WordCloudAnalyticsExport.swift"
    static let chronologyView = "Chronology/ChronologyView.swift"
    static let preferences = "Sources/FRUSLightAPI/Preferences.swift"
    static let rules = "web:cloud/cloudRules.ts"
    static let screen = "web:cloud/CloudScreen.tsx"
    static let settingsPane = "web:settings/WordCloudSettings.tsx"
    static let shell = "web:shell/AppShell.tsx"
    static let reader = "web:reader/ReaderScreen.tsx"
    static let copy = "web:copy.ts"

    @Test func theBundledCloudsAreReadAsTheAppReadsThem() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.bundled, #"case .corpus: return list(in: core, scope: CloudVectorsAggregatorScopeKeys.corpus, lens: lens) .map { ($0, .exact) }"#,
             Self.server, #"case .corpus: return list(in: core, scope: corpusKey, lens: lens) .map { ($0, nil) }"#),
            (Self.bundled, #"case .subseries(let id): return list(in: core, scope: id, lens: lens).map { ($0, .exact) }"#,
             Self.server, #"case .subseries(let id): return list(in: core, scope: id, lens: lens).map { ($0, nil) }"#),
            (Self.bundled, #"if let own = list(in: volumes, scope: volumeId, lens: lens), !isBelowSignal(volumes, volumeId, lens) { return (own, .exact) } return list(in: core, scope: subseries, lens: lens) .map { ($0, .subseriesFallback(subseries)) }"#,
             Self.server, #"if let own = list(in: volumes, scope: volumeId, lens: lens), !isBelowSignal(volumes, volumeId, lens) { return (own, nil) } return list(in: core, scope: subseries, lens: lens) .map { ($0, subseries) }"#),
            (Self.bundled, #"file?.scopes[scope]?.lists[lens.rawValue]?.belowSignalThreshold ?? false"#,
             Self.server, #"file?.scopes[scope]?.lists[lens.rawValue]?.belowSignalThreshold ?? false"#),
            (Self.bundled, #"guard let file, let stored = file.scopes[scope]?.lists[lens.rawValue], !stored.entries.isEmpty else { return nil } return stored.entries.compactMap { entry in guard entry.term >= 0, entry.term < file.vocabulary.count else { return nil } return TermCount(term: file.vocabulary[entry.term], count: entry.count) }"#,
             Self.server, #"guard let file, let stored = file.scopes[scope]?.lists[lens.rawValue], !stored.entries.isEmpty else { return nil } return stored.entries.compactMap { entry in guard entry.term >= 0, entry.term < file.vocabulary.count else { return nil } return TermCount(term: file.vocabulary[entry.term], count: entry.count) }"#),
            (Self.bundled, #"static let corpus = "corpus""#,
             Self.server, #"static let corpusKey = "corpus""#),
            (Self.backdrop, #"case .exact: return lens.shortLabel"#,
             Self.server, #"guard let subseries = fallbackSubseries else { return shortLabel(lens) }"#),
            (Self.backdrop, #"defaultValue: "\(lens.shortLabel) · \(subseries.replacingOccurrences(of: "-", with: "–")) subseries","#,
             Self.server, #"return "\(shortLabel(lens)) · \(subseries.replacingOccurrences(of: "-", with: "–")) subseries""#),
            (Self.runner, #"let tuning = WordCloudTuning.standard"#,
             Self.server, #"KeynessBaselineFile.Configuration(tuning: file.provenance.tuning,"#),
            (Self.runner, #"let includeDiplomatic = true"#,
             Self.server, #"static let generatorIncludesDiplomatic = true"#),
            (Self.view, #"ForEach(WordCloudLens.allCases) { option in"#,
             Self.server, #"static let lenses: [WordCloudLens] = WordCloudLens.allCases"#),
        ])
    }

    @Test func theReadersSettingsAreReadAndKeptAsTheAppsAre() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.configured, #"public static func configured(tuning: WordCloudTuning, lens: WordCloudLens = .allTerms, includeDiplomatic: Bool, extraStopwords: Set<String> = [], wordForm: WordCloudWordForm, stopwords: WordCloudStopwordSet, lexicons: WordCloudLexiconSet) -> WordCloudTokenizer {"#,
             Self.server, #"WordCloudTokenizer.configured(tuning: tuning, lens: lens, includeDiplomatic: includeDiplomatic, extraStopwords: extraStopwords(for: lens),"#),
            (Self.bench, #"let kept = sample.filter { $0.count >= tuning.minimumCount && tokenizer.accepts($0.term.lowercased()) }"#,
             Self.server, #"return sample.filter { $0.count >= tuning.minimumCount && tokenizer.accepts($0.term.lowercased()) }"#),
            (Self.bench, #"wordForm: .dictionary"#,
             Self.server, #"wordForm: .dictionary"#),
            (Self.bench, #"guard sampleSize > 0 else { return String(localized: "settings.wordcloud.bench.pending", defaultValue: "Measuring…") }"#,
             Self.server, #"guard sampleSize > 0 else { return appWords("settings.wordcloud.bench.pending", "Measuring…") }"#),
            (Self.bench, #"return CountCopy.phrase(sampleSize, one: String(localized: "settings.wordcloud.bench.keeps.one", defaultValue: "Keeps %2$@ of %1$@ term in this sample"), many: String(localized: "settings.wordcloud.bench.keeps.many", defaultValue: "Keeps %2$@ of %1$@ terms in this sample"), then: [keptCount.formatted()])"#,
             Self.server, #"return CountCopy.phrase(sampleSize, one: appWords("settings.wordcloud.bench.keeps.one", "Keeps %2$@ of %1$@ term in this sample"), many: appWords("settings.wordcloud.bench.keeps.many", "Keeps %2$@ of %1$@ terms in this sample"), then: [grouped(kept)], locale: SearchItem.locale)"#),
            (Self.settings, #"Set(globalStopwords).union(lensStopwords(lens))"#,
             Self.server, #"Set(globalStopwords).union(lensStopwords(lens))"#),
            (Self.settings, #"lensStopwordMap()[lens.rawValue] ?? []"#,
             Self.server, #"lensStopwords[lens.rawValue] ?? []"#),
            (Self.settings, #"guard let data = store.data(forKey: Keys.lensStopwords), let map = try? JSONDecoder().decode([String: [String]].self, from: data) else { return [:] }"#,
             Self.server, #"guard let map = try? JSONDecoder().decode([String: [String]].self, from: Data(json.utf8)) else { return [:] }"#),
            (Self.sync, #"let modelLensData = Data(p.wcLensStopwordsJSON.utf8)"#,
             Self.server, #"CloudSettings.lensStopwordMap(preferences.wcLensStopwordsJSON)"#),
            (Self.sync, #"guard !json.isEmpty, let data = json.data(using: .utf8), let array = try? JSONDecoder().decode([String].self, from: data) else { return [] } return array"#,
             Self.server, #"guard !json.isEmpty, let data = json.data(using: .utf8), let array = try? JSONDecoder().decode([String].self, from: data) else { return [] } return array"#),
            (Self.sync, #"guard let data = try? JSONEncoder().encode(array),"#,
             Self.server, #"return ["wc_global_stopwords_json": .text(TagReferences.encode(set.sorted()))]"#),
            (Self.settings, #"let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() return trimmed.isEmpty ? nil : trimmed"#,
             Self.server, #"let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() return trimmed.isEmpty ? nil : trimmed"#),
            (Self.settings, #"var set = Set(globalStopwords) guard set.insert(normalized).inserted else { return } store.set(set.sorted(), forKey: Keys.globalStopwords)"#,
             Self.server, #"var set = Set(CloudSettings.decodeStringArray(preferences.wcGlobalStopwordsJSON)) guard set.insert(word).inserted else { return [:] } return ["wc_global_stopwords_json": .text(TagReferences.encode(set.sorted()))]"#),
            (Self.settings, #"guard set.remove(word.lowercased()) != nil else { return } store.set(set.sorted(), forKey: Keys.globalStopwords)"#,
             Self.server, #"guard set.remove(word.lowercased()) != nil else { return [:] } return ["wc_global_stopwords_json": .text(TagReferences.encode(set.sorted()))]"#),
            (Self.settings, #"var set = Set(map[lens.rawValue] ?? []) guard set.insert(normalized).inserted else { return } map[lens.rawValue] = set.sorted()"#,
             Self.server, #"var set = Set(map[lens.rawValue] ?? []) guard set.insert(word).inserted else { return [:] } map[lens.rawValue] = set.sorted()"#),
            (Self.settings, #"guard set.remove(word.lowercased()) != nil else { return } map[lens.rawValue] = set.isEmpty ? nil : set.sorted()"#,
             Self.server, #"guard set.remove(word.lowercased()) != nil else { return [:] } map[lens.rawValue] = set.isEmpty ? nil : set.sorted()"#),
            (Self.pane, #"Stepper(value: $minLength, in: 2...8) {"#,
             Self.preferences, #"static let minLengths = 2...8"#),
            (Self.pane, #"Stepper(value: $minCount, in: 1...20) {"#,
             Self.preferences, #"static let minCounts = 1...20"#),
        ])
    }

    @Test func theStatesTitlesAndHandOffsAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.view, #"if result.terms.isEmpty { return result.documentCount == 0 ? .noIndexedText : .noTerms(lens) } if lens.isSignalDependent && result.terms.count < lens.minimumSignalTerms { return .insufficientSignal(lens) } return .terms"#,
             Self.server, #"if kept.isEmpty { return "noTerms" } if lens.isSignalDependent && kept.count < lens.minimumSignalTerms { return "insufficientSignal" } return "terms""#),
            (Self.view, #"CountCopy.phrase(terms, one: String(localized: "wordcloud.count.terms.one", defaultValue: "%@ term"), many: String(localized: "wordcloud.count.terms.many", defaultValue: "%@ terms")),"#,
             Self.server, #"CountCopy.phrase(terms, one: appWords("wordcloud.count.terms.one", "%@ term"), many: appWords("wordcloud.count.terms.many", "%@ terms"), locale: SearchItem.locale)"#),
            // Too few words to fill a cloud: a sentence for each lens that can have too few, and for any other what it says of
            // finding nothing (FRUS-Explorer#2338).
            (Self.view, #"description: Text(WordCloudDisplayState.insufficientDetail(for: lens))"#,
             Self.server, #"detail: insufficientDetail(for: lens))"#),
            (Self.view, #"case .allTerms, .topics, .actions, .descriptors: return noTermsDetail(for: lens)"#,
             Self.server, #"case .allTerms, .topics, .actions, .descriptors: noTermsDetail(for: lens)"#),
            // The settings that count words unlike the series' own counts, each by its name in Settings and as it stands, each
            // once (`WordCloudSettingNames`), which Distinctive, Collocates and the settings a family's list can't show all say.
            (Self.view, #"static func differences(_ mismatches: [KeynessBaselineFile.Configuration.Mismatch]) -> [String] { mismatches.map { mismatch in switch mismatch {"#,
             Self.server, #"static func settingDifferences(_ mismatches: [KeynessBaselineFile.Configuration.Mismatch]) -> [String] { mismatches.map { mismatch in switch mismatch {"#),
            (Self.view, #"static let referenceMinimumLength = 3"#,
             Self.server, #"static let referenceMinimumLength = 3"#),
            (Self.view, #"String(format: String(localized: "wordcloud.keyness.mismatch.length %@", defaultValue: "“Minimum word length” is below %@"), referenceMinimumLength.formatted())"#,
             Self.server, #"String(format: appWords("wordcloud.keyness.mismatch.length %@", "“Minimum word length” is below %@"), grouped(referenceMinimumLength))"#),
            (Self.view, #"// `.lexicons` and `.stopwords` share one description. .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } } } }"#,
             Self.server, #"// `.lexicons` and `.stopwords` share one description. .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } } }"#),
            (Self.view, #"differences.joined(separator: "; "))"#,
             Self.server, #"settingDifferences(mismatches).joined(separator: "; ")"#),
            (Self.view, #"var seen = Set<String>() var all: [String] = [] for entry in entries where seen.insert(entry.subseries).inserted { all.append(entry.subseries) } return all"#,
             Self.server, #"var seen = Set<String>() var all: [String] = [] for entry in entries where seen.insert(entry.subseries).inserted { all.append(entry.subseries) } return all"#),
            // A volume by the title its citation names, the kit's `displayTitle`, in the menu and the heading, as the app's
            // since FRUS-Explorer#2188.
            (Self.view, #"Button(vol.displayTitle.isEmpty ? vol.volumeId : vol.displayTitle) {"#,
             Self.server, #"title: $0.displayTitle.isEmpty ? $0.volumeId : $0.displayTitle)"#),
            (Self.resolver, #"let title = manifestStore.entry(forVolumeId: volumeId)?.displayTitle ?? volumeId return Resolved(scope: scope, title: title, keys: try await keys(forVolume: volumeId), isCorpus: false)"#,
             Self.server, #"resources.volume(volumeId)?.displayTitle ?? volumeId"#),
            (Self.resolver, #"return Resolved(scope: scope, title: subseriesId, keys: keys, isCorpus: false)"#,
             Self.server, #"case .subseries(let subseriesId): subseriesId"#),
            (Self.view, #"case let .volume(volumeId): return ([volumeId], title.isEmpty ? volumeId : title)"#,
             Self.server, #"volumeIds: [volumeId], scopeLabel: title.isEmpty ? volumeId : title)"#),
            (Self.view, #"let volumeIds = appState.manifestStore.bundledEntries .filter { $0.subseries == subseriesId } .map(\.volumeId) guard !volumeIds.isEmpty else { return (nil, nil) } return (volumeIds, title.isEmpty ? subseriesId : title)"#,
             Self.server, #"let volumeIds = resources.manifest .filter { $0.subseries == subseriesId } .map(\.volumeId) guard !volumeIds.isEmpty else { return nil }"#),
            (Self.view, #"case .corpus, .document, .collection, .userTag, .savedSearch, .workingCorpus, .dateRange: return nil"#,
             Self.server, #"case .corpus: return nil"#),
            // A working corpus offers no scoped hand-off either since FRUS-Explorer#2095, as the live count's switch has it;
            // since S34a this server counts a corpus's cloud (`theLiveCountIsTheApps`).
            (Self.view, #"case .corpus, .document, .collection, .userTag, .savedSearch, .workingCorpus, .dateRange: return nil"#,
             Self.live, #"case .corpus, .document, .collection, .userTag, .savedSearch, .workingCorpus, .dateRange: return nil"#),
            (Self.scope, #"public init?(signature: String) {"#,
             Self.server, #"guard let scope = WordCloudScope(signature: raw) else {"#),
            (Self.lexicons, #"switch shared.polarity(of: term.lowercased()) {"#,
             Self.server, #"polarity: lens.colorsBySentiment ? lexicons.polarity(of: $0.term.lowercased()) : nil)"#),
        ])
    }

    /// The live count (PLAN's S29e): each scope's documents, limits and title as the resolver gives them, the loader's
    /// term limit and the scopes that outlast a request, the service's count and the settings that key it, and the
    /// states a count's result decides, the app's lines beside the server's.
    @Test func theLiveCountIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.resolver, #"let title = manifestStore.entry(forVolumeId: volumeId)?.displayTitle ?? volumeId return Resolved( scope: scope, title: title, keys: [WordCloudDocumentKey(volumeId: volumeId, documentId: documentId)],"#,
             Self.server, #"let title = resources.volume(volumeId)?.displayTitle ?? volumeId return plain(title, .keys([WordCloudDocumentKey(volumeId: volumeId, documentId: documentId)]))"#),
            (Self.resolver, #"let volumeIds = manifestStore.bundledEntries .filter { $0.subseries == subseriesId } .map(\.volumeId)"#,
             Self.server, #"let volumeIds = resources.manifest.filter { $0.subseries == subseriesId }.map(\.volumeId)"#),
            (Self.resolver, #"let entries = (try await pipeline?.documents(forVolume: volumeId)) ?? [] return entries.map { WordCloudDocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }"#,
             Self.live, #"keys += try await served.pipeline.documents(forVolume: id).map { WordCloudDocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }"#),
            (Self.service, #"let keys = try await pipeline.allDocumentKeys()"#,
             Self.live, #"return (try await served.pipeline.allDocumentKeys(), nil)"#),
            (Self.resolver, #"let title = collection.map { CollectionEditorNaming.listName(savedName: $0.name) }"#,
             Self.server, #"title: CollectionEditorNaming.listName(savedName: collection.name),"#),
            (Self.resolver, #"let keys = (collection?.documentEntries ?? []).map { WordCloudDocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }"#,
             Self.server, #"let keys = collection.entries.map { WordCloudDocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }"#),
            (Self.resolver, #"let keys = (try await pipeline?.documentKeys(forUserTagId: id.uuidString)) ?? []"#,
             Self.server, #"let keys = assignments.filter { SearchUsers.caseFolded($0.tagId) == wanted }"#),
            // A saved search's first thousand results, its person found again in the index as it stands (FRUS-Explorer#2210),
            // and, where a list that long is one cut short, how many of how many are counted, which the page says under the
            // count, as the app's header does (FRUS-Explorer#2335).
            (Self.resolver, #"let parameters = await saved.searchParameters.findingPerson(using: personMentionStore)"#,
             Self.live, #"return try await SearchPerson.running(parameters, among: served.persons) { person in"#),
            (Self.resolver, #"let limit = SavedSearchCut.limit let results = try await searchService.search(parameters: parameters, limit: limit)"#,
             Self.live, #"let results = try await search.service.search(parameters: person.parameters, limit: searchLimit)"#),
            (Self.searchCut, #"public static let limit = 1_000"#,
             Self.live, #"searchLimit: Int = SavedSearchCut.limit) async throws -> (keys: [WordCloudDocumentKey], searchCut: SavedSearchCut?) {"#),
            (Self.resolver, #"if results.count >= limit { searchCut = SavedSearchCut(counted: results.count, total: try await searchService.searchCount(parameters: parameters)) }"#,
             Self.live, #"if results.count >= searchLimit { cut = SavedSearchCut(counted: results.count, total: try await served.recent.count(of: person.parameters, in: search)) }"#),
            (Self.view, #"if let searchCut { Text(searchCut.sentence())"#,
             Self.server, #"answer.searchCut = documents?.searchCut?.sentence(locale: SearchItem.locale)"#),
            (Self.view, #"if let searchCut { Text(searchCut.sentence())"#,
             Self.screen, #"{answer.searchCut && <p className="analytics-caption">{answer.searchCut}</p>}"#),
            (Self.resolver, #"for volumeId in record?.volumeIds ?? [] {"#,
             Self.server, #"documents: .volumes(record.volumeIds), owner: space.id,"#),
            // A working corpus (L65, S34a): its record by its id, named as its rows name it, and its documents those whose
            // volume the index holds, by the resolver its coverage line is worded from, split at their first slash. A
            // record that has gone is refused as not found on this server, as a collection's is, where the app counts
            // nothing under the scope's own name.
            (Self.resolver, #"return Resolved(scope: scope, title: CorporaAxis.displayName(record), keys: Self.documentKeys(coverage.indexedKeys), isCorpus: false, coverage: coverage)"#,
             Self.server, #"return CloudResolution(scope: scope, title: WorkingCorpusRoutes.displayName(corpus), documents: .workingCorpus(corpus.documentKeys), owner: space.id, members: nil)"#),
            (Self.resolver, #"let coverage = WorkingCorpusResolver(indexedVolumeIds: indexedVolumeIds).resolve(record)"#,
             Self.live, #"return (documentKeys(WorkingCorpusResolver(indexedVolumeIds: served.indexedVolumeIds).resolve(documentKeys: keys).indexedKeys), nil)"#),
            (Self.resolver, #"composite.compactMap { key in let parts = key.split(separator: "/", maxSplits: 1) guard parts.count == 2 else { return nil } return WordCloudDocumentKey(volumeId: String(parts[0]), documentId: String(parts[1])) }"#,
             Self.live, #"composite.compactMap { key in let parts = key.split(separator: "/", maxSplits: 1) guard parts.count == 2 else { return nil } return WordCloudDocumentKey(volumeId: String(parts[0]), documentId: String(parts[1])) }"#),
            (Self.view, #"case .workingCorpus: return String(localized: "wordcloud.loading.workingCorpus","#,
             Self.live, #"case .workingCorpus: detail = appWords("wordcloud.loading.workingCorpus","#),
            (Self.resolver, #"volumeIds = ScopeFacets.volumeIds(forCategory: category, subcategory: subcategory, resolvedByVolume: resolved) } else { volumeIds = ScopeFacets.volumeIds(forCategory: category, resolvedByVolume: resolved) }"#,
             Self.server, #"ScopeFacets.volumeIds(forCategory: category, subcategory: $0, resolvedByVolume: resolved) } ?? ScopeFacets.volumeIds(forCategory: category, resolvedByVolume: resolved)"#),
            (Self.resolver, #"for volumeId in volumeIds.sorted() {"#,
             Self.server, #".volumes(volumeIds.sorted()))"#),
            (Self.resolver, #"let title = subcategory.map { "\(category) · \($0)" } ?? category"#,
             Self.server, #"return plain(subcategory.map { "\(category) · \($0)" } ?? category,"#),
            // Every document dated in the range, with no limit (FRUS-Explorer#2335).
            (Self.resolver, #"let entries = (try await pipeline?.documentDatesInDateRange(range)) ?? [] let keys = entries.map { WordCloudDocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }"#,
             Self.live, #"return (try await served.pipeline.documentDatesInDateRange(range) .map { WordCloudDocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }, nil)"#),
            (Self.resolver, #"title: WordCloudScope.dateRangeTitle(startISO: startISO, endISO: endISO),"#,
             Self.server, #"return plain(WordCloudScope.dateRangeTitle(startISO: startISO, endISO: endISO, locale: SearchItem.locale),"#),
            // The corpus named by what its count folds, the indexed volumes, since FRUS-Explorer#2187.
            (Self.resolver, #"title: String(localized: "wordcloud.scope.corpus.v2", defaultValue: "All Indexed Volumes"),"#,
             Self.server, #"return plain(appWords("wordcloud.scope.corpus.v2", "All Indexed Volumes"), .corpus)"#),
            (Self.loader, #"static let standardTermLimit = 1_000"#,
             Self.live, #"static let termLimit = 1_000"#),
            // What the app keeps on disk is what this server counts as a job, but for two scopes: the corpus, which the app's
            // `corpusTopTerms` keeps on disk and never asks this of, is always a job; and a range of dates, which the app keeps
            // on disk whatever it holds, is one here by the documents it holds (`requestLimit`), since many hold few and a
            // server that keeps its counts in memory has no disk to spare a job.
            (Self.loader, #"static func keepsOnDisk(_ scope: WordCloudScope) -> Bool { switch scope { case .subseries, .subjectCategory, .dateRange: true case .document, .volume, .corpus, .collection, .userTag, .savedSearch, .customScope, .workingCorpus: false } }"#,
             Self.live, #"static func isHeavy(_ scope: WordCloudScope) -> Bool { switch scope { case .corpus, .subseries, .subjectCategory: true case .document, .volume, .collection, .userTag, .savedSearch, .customScope, .workingCorpus, .dateRange: false } }"#),
            (Self.service, #"wordForm: languageAnalysis.wordForm"#,
             Self.live, #"wordForm: tagger.health.wordForm,"#),
            (Self.service, #"let result = try await WordCloudCount.count( keys: keys, pipeline: pipeline, tokenizer: tokenizer, tagger: NaturalLanguageWordCloudTagger(), countedUnder: languageAnalysis, indexVersion: indexVersion, limit: limit, minimumCount: tuning.minimumCount, seriesList: seriesList, progress: progress)"#,
             Self.live, #"try await WordCloudCount.count(keys: keys, pipeline: pipeline, tokenizer: tokenizer, tagger: tagger, countedUnder: tagger.health, indexVersion: indexVersion, limit: WordCloudLive.termLimit, minimumCount: minimumCount, seriesList: seriesList, progress: progress)"#),
            // Every count is given the series' list, the bundled semantic index's, so that it tallies the scope's documents of
            // the series, which Distinctive ranks (FRUS-Explorer#2299); without the file a count is made without one; and a
            // count kept without one is not given for one made with it.
            (Self.service, #"let seriesList = await Self.seriesList()"#,
             Self.server, #"let seriesList = (try? await vectors.tiers().get())?.index"#),
            (Self.service, #"static func seriesList() async -> SemanticVectorIndex? { await BundledSemanticVectors.prepare() return BundledSemanticVectors.index }"#,
             Self.server, #"try await WordCloudLive.count(keys, lens: lens, settings: settings, served: served, resources: resources, seriesList: seriesList)"#),
            (Self.service, #"Self.isReusableInMemory(cached, for: lens, countedUnder: languageAnalysis, countsSeries: seriesList != nil) {"#,
             Self.live, #"WordCloudCount.isReusableInMemory(kept, for: lens, countedUnder: tagger.health, countsSeries: seriesList != nil)"#),
            // The key's parts are the app's: the tuning's token, the diplomatic layer and the hidden words sorted, which the
            // server writes as a JSON list where the app joins them with commas.
            (Self.service, #""\(signature)|n=\(limit)|diplo=\(includeDiplomatic)|x=\(extras)|t=\(tuning)""#,
             Self.live, #""t=\(tuning.cacheToken)|diplo=\(includeDiplomatic)|x=\(TagReferences.encode(extraStopwords(for: lens).sorted()))""#),
            (Self.service, #"extras.isEmpty ? "" : extras.sorted().joined(separator: ",")"#,
             Self.live, #"TagReferences.encode(extraStopwords(for: lens).sorted())"#),
            (Self.view, #"if let languageAnalysis, !languageAnalysis.supports(lens) { return .lensUnavailable(lens, languageAnalysis) } if result.terms.isEmpty { return result.documentCount == 0 ? .noIndexedText : .noTerms(lens) }"#,
             Self.live, #"if result.terms.isEmpty { return result.documentCount == 0 ? "noIndexedText" : "noTerms" }"#),
            (Self.view, #"if lens.isSignalDependent && result.terms.count < lens.minimumSignalTerms { return .insufficientSignal(lens) } return .terms"#,
             Self.live, #"if lens.isSignalDependent && result.terms.count < lens.minimumSignalTerms { return "insufficientSignal" } return "terms""#),
            (Self.view, #"WordCloudLens.allCases.filter { health.supports($0) }"#,
             Self.live, #"WordCloudLens.allCases.filter { health.supports($0) }"#),
            (Self.view, #"String(format: String(localized: "wordcloud.provenance %@ %@", defaultValue: "%1$@ from %2$@"), CountCopy.phrase(terms, one: String(localized: "wordcloud.count.terms.one", defaultValue: "%@ term"), many: String(localized: "wordcloud.count.terms.many", defaultValue: "%@ terms")), CountCopy.documents(documents))"#,
             Self.live, #"String(format: appWords("wordcloud.provenance %@ %@", "%1$@ from %2$@"), CountCopy.phrase(terms, one: appWords("wordcloud.count.terms.one", "%@ term"), many: appWords("wordcloud.count.terms.many", "%@ terms"), locale: SearchItem.locale), CountCopy.documents(documents, locale: SearchItem.locale))"#),
            (Self.view, #"guard !state.isLensUnavailable else { return nil }"#,
             Self.server, #"answer.state = "lensUnavailable""#),
            (Self.view, #"guard case let .resolved(ids) = CustomScopeResolver.indexedResolution( memberVolumeIds: record.volumeIds, indexed: appState.indexedVolumeIds) else { return nil } return ids.sorted()"#,
             Self.live, #"guard case .resolved(let ids) = CustomScopeResolver.indexedResolution(memberVolumeIds: resolution.members ?? [], indexed: indexed)"#),
            (Self.view, #"return ids.isEmpty ? nil : ids.sorted()"#,
             Self.live, #"guard case .volumes(let ids) = resolution.documents, !ids.isEmpty else { return nil }"#),
            (Self.view, #"let end = corpus.upperBound let start = cal.date(byAdding: .year, value: -1, to: end) ?? corpus.lowerBound"#,
             "Sources/FRUSLightAPI/Chronology.swift", #"let start = cal.date(byAdding: .year, value: -1, to: upper) ?? lower"#),
            // Word Cloud for this range hands on the two days the screen loaded, not the pickers', since FRUS-Explorer#2051
            // (#2012): the answer's, whose range Show applies.
            (Self.chronologyView, #"guard let range = vm.loadedRange, let startISO = range.earliest, let endISO = range.latest else { return } let scope = WordCloudScope.dateRange(startISO: startISO, endISO: endISO)"#,
             "web:analytics/ChronologyScreen.tsx", #"search={{ scope: `daterange:${answer.from}..${answer.to}` }}"#),
            // It is offered once a load holds a document dated inside the range, since FRUS-Explorer#2051, and not for one
            // that holds only documents spanning more than a year or reaching past it, which only the save as a working
            // corpus (S34c's) takes: the web's summary line, which holds both hand-offs, is drawn as the app's is. While the
            // next range loads, the web keeps the last answer and the line with it, as the app keeps its groups, and the
            // hand-offs are not offered meanwhile.
            (Self.chronologyView, #"if vm.hasLoaded && !vm.groups.isEmpty { HStack(spacing: 12) { Text(summaryLine)"#,
             "web:analytics/ChronologyScreen.tsx", #"{answer && answer.state === 'loaded' && holdsDatedDocument(answer) && ("#),
            (Self.chronologyView, #"private var rangeHandOffsAvailable: Bool { vm.hasLoaded && !vm.isLoading && !vm.groups.isEmpty }"#,
             "web:analytics/ChronologyScreen.tsx", #"{loaded.isPlaceholderData ? ( <a role="link" aria-disabled="true">{words.searchRange}</a>"#),
            (Self.chronologyView, #".disabled(!rangeHandOffsAvailable) .help(String(localized: "chronology.wordcloud.help","#,
             "web:analytics/ChronologyScreen.tsx", #"<a role="link" aria-disabled="true" title={words.wordCloudHelp}>{words.wordCloud}</a>"#),
        ])
    }

    @Test func theBrowsersLayoutAndChoicesAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.layout, #"maxWords: Int = 180, minFontSize: CGFloat = 13, maxFontSize: CGFloat = 64, spacingScale: CGFloat = 1, widthFactor: CGFloat = 0.54,"#,
             Self.rules, #"{ maxWords = 180, minFontSize = 13, maxFontSize = 64, spacingScale = 1, widthFactor = 0.54 } = {},"#),
            (Self.layout, #"let words = Array(terms.prefix(maxWords))"#,
             Self.rules, #"const words = terms.slice(0, maxWords);"#),
            (Self.layout, #"guard size.width > 0, size.height > 0, let maxCount = words.first?.count, maxCount > 0 else { return [] } let minCount = words.last?.count ?? maxCount"#,
             Self.rules, #"if (!(width > 0 && height > 0) || maxCount === undefined || !(maxCount > 0)) return []; const minCount = words[words.length - 1]?.count ?? maxCount;"#),
            (Self.layout, #"let vertical = rank > words.count / 4 && rank % 3 == 1"#,
             Self.rules, #"const vertical = rank > Math.floor(words.length / 4) && rank % 3 === 1;"#),
            (Self.layout, #"if vertical { estimate = CGSize(width: estimate.height, height: estimate.width) }"#,
             Self.rules, #"if (vertical) estimate = { width: estimate.height, height: estimate.width };"#),
            (Self.layout, #"let angleStep: CGFloat = 0.30 let spiralTightness: CGFloat = max(estimate.height, minFontSize) * 0.22 * spacingScale"#,
             Self.rules, #"const angleStep = 0.3; const spiralTightness = Math.max(estimate.height, minFontSize) * 0.22 * spacingScale;"#),
            (Self.layout, #"while angle < 70 {"#,
             Self.rules, #"while (angle < 70) {"#),
            (Self.layout, #"let radius = spiralTightness * angle let point = CGPoint(x: center.x + radius * cos(angle) * 1.7, y: center.y + radius * sin(angle) * yCompression)"#,
             Self.rules, #"const radius = spiralTightness * angle; const point = { x: center.x + radius * Math.cos(angle) * 1.7, y: center.y + radius * Math.sin(angle) * 1 };"#),
            (Self.layout, #"if bounds.contains(rect), !exclusionZones.contains(where: { $0.intersects(rect) }), !occupied.contains(where: { $0.intersects(rect) }) { slot = rect break } angle += angleStep"#,
             Self.rules, #"if (contains(bounds, rect) && !occupied.some((taken) => intersects(taken, rect))) { slot = rect; break; } angle += angleStep;"#),
            (Self.layout, #"colorIndex: rank, rotationDegrees: vertical ? 90 : 0"#,
             Self.rules, #"colorIndex: rank, rotation: vertical ? 90 : 0,"#),
            (Self.layout, #"let gap = -1.5 * spacingScale occupied.append(rect.insetBy(dx: gap, dy: gap))"#,
             Self.rules, #"const gap = -1.5 * spacingScale; occupied.push({ x: slot.x + gap, y: slot.y + gap, width: slot.width - 2 * gap, height: slot.height - 2 * gap });"#),
            (Self.layout, #"guard maxCount > minCount else { return (minFontSize + maxFontSize) / 2 } let t = max(0, min(1, CGFloat(count - minCount) / CGFloat(maxCount - minCount))) let curve = sizeExponent.map { pow(t, $0) } ?? sqrt(t) return minFontSize + (maxFontSize - minFontSize) * curve"#,
             Self.rules, #"if (!(maxCount > minCount)) return (minFontSize + maxFontSize) / 2; const t = Math.max(0, Math.min(1, (count - minCount) / (maxCount - minCount))); const curve = Math.sqrt(t); return minFontSize + (maxFontSize - minFontSize) * curve;"#),
            (Self.layout, #"let width = CGFloat(term.count) * fontSize * widthFactor + fontSize * 0.4 let height = fontSize * 1.25"#,
             Self.rules, #"const width = characters(term) * size * widthFactor + size * 0.4; const height = size * 1.25;"#),
            (Self.view, #"private static let palette: [Color] = [ .blue, .teal, .indigo, .purple, .pink, .orange, .green, .red, .cyan, .mint ]"#,
             Self.rules, #"export const palette = ['blue', 'teal', 'indigo', 'purple', 'pink', 'orange', 'green', 'red', 'cyan', 'mint'] as const;"#),
            (Self.view, #"case .positive: return .green case .negative: return .red case .none: return .secondary } } return Self.palette[colorIndex % Self.palette.count]"#,
             Self.rules, #"return palette[rank % palette.length]!;"#),
            (Self.view, #".font(.system(size: word.fontSize, weight: .semibold, design: fontDesign.swiftUIDesign))"#,
             "web:styles/app.css", #".cloud-canvas text { font-weight: 600; cursor: pointer; }"#),
            (Self.view, #"spacingScale: density.spacingScale, widthFactor: fontDesign.widthFactor"#,
             Self.screen, #"place(terms, width, height, { spacingScale: spacingScales[density], widthFactor: widthFactors[design] }),"#),
            (Self.view, #".onTapGesture { analyze(for: WordCloudLexicons.bareTerm(word.term)) } .accessibilityHidden(true)"#,
             Self.screen, #"aria-hidden="true" onClick={() => void navigate({ to: '/analytics/corpus', search: { term: word.term } })}"#),
            (Self.models, #"case .rounded: return 0.54 case .standard: return 0.54 case .serif: return 0.52 case .monospaced: return 0.62"#,
             Self.rules, #"export const widthFactors: Record<FontDesign, number> = { rounded: 0.54, standard: 0.54, serif: 0.52, monospaced: 0.62 };"#),
            (Self.models, #"case .compact: return 0.72 case .balanced: return 1.0 case .airy: return 1.45"#,
             Self.rules, #"export const spacingScales: Record<Density, number> = { compact: 0.72, balanced: 1.0, airy: 1.45 };"#),
            (Self.settings, #"static let fontDesign = "frus.wordcloud.fontDesign""#,
             Self.rules, #"fontDesign: 'frus.wordcloud.fontDesign'"#),
            (Self.settings, #"static let density = "frus.wordcloud.density""#,
             Self.rules, #"density: 'frus.wordcloud.density'"#),
            (Self.settings, #"static let measure = "frus.wordcloud.measure""#,
             Self.rules, #"const keys = { measure: 'frus.wordcloud.measure',"#),
            (Self.settings, #"(store.string(forKey: Keys.fontDesign)).flatMap(WordCloudFontDesign.init(rawValue:)) ?? .rounded"#,
             Self.rules, #"return fontDesigns.includes(value as FontDesign) ? (value as FontDesign) : 'rounded';"#),
            (Self.settings, #"(store.string(forKey: Keys.density)).flatMap(WordCloudDensity.init(rawValue:)) ?? .balanced"#,
             Self.rules, #"return densities.includes(value as Density) ? (value as Density) : 'balanced';"#),
            (Self.view, #"@AppStorage(WordCloudSettings.Keys.measure) private var measureRaw = KeynessCloudMeasure.frequency.rawValue"#,
             Self.rules, #"return stored(keys.measure) === 'keyness' ? 'keyness' : 'frequency';"#),
            (Self.pane, #"guard terms.count > 1 else { return 20 } let t = CGFloat(rank) / CGFloat(terms.count - 1) return 20 - (9 * t)"#,
             Self.rules, #"if (!(count > 1)) return 20; const t = rank / (count - 1); return 20 - 9 * t;"#),
            (Self.pane, #"SampleTermsRow(terms: Array(bench.kept.prefix(12)),"#,
             Self.settingsPane, #"const shown = kept.slice(0, 12);"#),
            (Self.pane, #"weight: index < 2 ? .semibold : .regular,"#,
             Self.settingsPane, #"fontWeight: index < 2 ? 600 : 400"#),
            (Self.pane, #".foregroundStyle(index < 3 ? Color.accentColor : Color.primary.opacity(0.75))"#,
             Self.settingsPane, #"data-rank={index < 3 ? 'top' : undefined}"#),
            (Self.pane, #".accessibilityElement(children: .ignore) .accessibilityLabel(sampleAccessibilityLabel)"#,
             Self.settingsPane, #"role="img" aria-label={words.sampleA11y(shown.map((term) => term.term).join(', '))}> {shown.map((term, index) => ( <span key={term.term} aria-hidden="true""#),
            (Self.pane, #"Form { sampleSection filteringSection thresholdsSection appearanceSection stopListSection }"#,
             Self.settingsPane, #"</section> {appearance} <HiddenWords"#),
            (Self.pane, #"Text(bench.summary) .foregroundStyle(bench.kept.isEmpty ? Color.red : Color.secondary)"#,
             Self.settingsPane, #"<span data-empty={sample.data && kept.length === 0 ? 'true' : undefined}>{sample.data?.summary ?? words.measuring}</span>"#),
            (Self.pane, #"lens: stopListScope.lens ?? .allTerms,"#,
             Self.settingsPane, #"const sample = useQuery(cloudSampleQuery(scope || undefined, token));"#),
            (Self.pane, #"ForEach(WordCloudLens.allCases) { lens in Text(lens.label).tag(StopListScope.lens(lens)) }"#,
             Self.settingsPane, #"const lenses = ['allTerms', 'people', 'places', 'organizations', 'topics', 'actions', 'descriptors', 'concepts', 'sentiment'] as const;"#),
            (Self.view, #"sessionHiddenWords.insert(term.lowercased())"#,
             Self.screen, #"setSession({ scope: drawnScope, words: [...sessionWords, term.toLowerCase()] });"#),
            (Self.view, #"WordCloudMainArea(state: displayState) { if measure == .keyness, case .unavailable(let reason) = keyness ?? .pending {"#,
             Self.screen, #"<Empty level={3} title={distinctive.message?.title ?? words.keynessTitle} detail={distinctive.message?.detail ?? ''} />"#),
            (Self.scope, #"guard !hidden.isEmpty else { return terms } return terms.filter { !hidden.contains($0.term.lowercased()) }"#,
             Self.screen, #"return (answer?.terms ?? []).filter((term) => !hidden.has(term.term.toLowerCase()));"#),
            (Self.view, #"if !hiddenWords.isEmpty || !sessionHiddenWords.isEmpty {"#,
             Self.screen, #"{sessionWords.length > 0 && ("#),
            (Self.view, #"let maxCount = visibleTerms.first?.count ?? 1"#,
             Self.screen, #"const maxCount = terms[0]?.count ?? 1;"#),
            (Self.view, #"let fraction = maxCount > 0 ? CGFloat(count) / CGFloat(maxCount) : 0 return RoundedRectangle(cornerRadius: 2) .fill(Color.accentColor.opacity(0.55)) .frame(width: 60 * fraction, height: 6)"#,
             Self.screen, #"style={{ width: `${Math.round((60 * term.count) / maxCount)}px` }}"#),
            (Self.view, #"if let scopedLabel = scopedAnalyzeMenuLabel {"#,
             Self.screen, #"...(within"#),
            (Self.view, #"appState.openSearch(SearchParameters(keywords: term), from: target)"#,
             Self.screen, #"onSelect: () => void navigate({ to: '/search', search: { keywords: term.term } })"#),
            (Self.view, #"AnalyticsParameters(term: term, scopeVolumeIds: volumeIds, scopeLabel: label),"#,
             Self.screen, #"search: { term: term.term, volumes: within.volumeIds, scopeLabel: within.scopeLabel }"#),
            (Self.menu, #"appState.openWordCloud(.corpus, from: nil) // corpus scope, matching the toolbar affordance"#,
             Self.shell, #"{ kind: 'item', label: copy.app.wordCloud, onSelect: () => openTool('/cloud') },"#),
            // S34a: the reader's working corpora in the scope menu, after the saved searches, by name, each with how much
            // of it is indexed and listed but not chosen where none is (L65, `WorkingCorpusCloudChoice`); one the menu no
            // longer lists, as one gone since, under the scope's own name.
            (Self.view, #"if !corpora.isEmpty { Menu(String(localized: "wordcloud.scope.workingCorpus", defaultValue: "Working Corpus")) { ForEach(corpora) { corpus in workingCorpusItem(corpus) } } }"#,
             Self.screen, #"if (records.workingCorpora.length > 0) { lists.push({ label: words.workingCorpus,"#),
            (Self.view, #"@Query(sort: \WorkingCorpus.name) private var corpora: [WorkingCorpus]"#,
             Self.screen, #".sort((a, b) => a.name.localeCompare(b.name, 'en-US'))"#),
            (Self.view, #"let choice = WorkingCorpusCloudChoice(corpus, indexedVolumeIds: appState.indexedVolumeIds) Button(choice.title) { scope = .workingCorpus(id: corpus.id) } .disabled(!choice.isEnabled)"#,
             Self.screen, #"const choice = workingCorpusChoice(each.name, each.coverage); return { value: `workingcorpus:${each.id}`, label: choice.title, disabled: !choice.isEnabled };"#),
            (Self.resolver, #"isEnabled = coverage.indexedCount > 0 if isEnabled {"#,
             Self.rules, #"return indexed > 0 ? { title: copy.wordCloud.workingCorpusItem(name, indexed, coverage?.totalCount ?? 0), isEnabled: true }"#),
            (Self.view, #"return corpora.first { $0.id == id }.map(CorporaAxis.displayName) ?? String(localized: "wordcloud.scope.workingCorpus", defaultValue: "Working Corpus")"#,
             Self.screen, #"scope.startsWith('workingcorpus:') ? words.workingCorpus : scope"#),
            // S38f: the scope menu's long lists folded in the scope picker, as the app's submenus are: Subseries; Volume, a
            // list for each subseries; and By Subject, a list for each category, under its section's title.
            (Self.view, #"Menu(String(localized: "wordcloud.scope.subseries", defaultValue: "Subseries")) { ForEach(subseriesList, id: \.self) { sub in Button(sub) { scope = .subseries(subseriesId: sub) } } }"#,
             Self.screen, #"lists.push({ label: words.subseries, fold: words.subseries, options: context.subseries.map((each) => ({ value: `sub:${each.id}`, label: each.id })) });"#),
            (Self.view, #"Menu(String(localized: "wordcloud.scope.volume", defaultValue: "Volume")) { ForEach(subseriesList, id: \.self) { sub in Menu(sub) {"#,
             Self.screen, #"lists.push({ label: each.id, fold: words.volume,"#),
            (Self.view, #"Menu(String(localized: "wordcloud.scope.bySubject", defaultValue: "By Subject")) { Section(String(localized: "wordcloud.scope.subject.experimental", defaultValue: "Subjects — experimental")) {"#,
             Self.screen, #"fold: words.bySubject, foldNote: words.subjectExperimental,"#),
            (Self.view, #"ForEach(ScopeFacets.narrowingCategories(resolvedByVolume: resolved)) { category in Menu(category.label) {"#,
             Self.screen, #"lists.push({ label: each.label, fold: words.bySubject,"#),
            (Self.menu, #"Button(String(localized: "menu.analytics.chronology", defaultValue: "Chronology")) { appState.bindTool(.chronology, to: nil) openWindow.fronting(id: "frus.chronology") } Button(String(localized: "menu.analytics.wordcloud", defaultValue: "Word Cloud")) {"#,
             Self.shell, #"{ kind: 'item', label: copy.app.chronology, onSelect: () => openTool('/chronology') }, // From S24i, the Word Cloud after Chronology, as the Mac's menu has it, on the whole corpus. { kind: 'item', label: copy.app.wordCloud, onSelect: () => openTool('/cloud') },"#),
            (Self.rail, #"railTile(WordCloudGlyph.symbol, RailTileCopy.wordCloud, action: openWordCloud) railTile("archivebox", RailTileCopy.sources, action: openSources)"#,
             Self.reader, #"<Link to="/cloud" search={{ scope: `doc:${volumeId}/${documentId}` }} title={copy.wordCloud.tileHelp}>"#),
            (Self.rail, #"appState.openWordCloud(.document(volumeId: entry.volumeId, documentId: entry.documentId), from: sceneID)"#,
             Self.reader, #"search={{ scope: `doc:${volumeId}/${documentId}` }}"#),
        ])
    }

    /// The app's words the browser app takes, each where the app's source writes it, and in copy.ts's block.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let (v, p, m, l) = (Self.view, Self.pane, Self.models, Self.lensUI)
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            (v, "wordcloud.title", "Word Cloud", "wordCloud", "title"),
            (Self.rail, "researchRail.tile.wordCloud", "Word Cloud", "wordCloud", "tile"),
            (v, "wordcloud.scopeBar.label", "Scope", "wordCloud", "scope"),
            (v, "wordcloud.scope.subseries", "Subseries", "wordCloud", "subseries"),
            (v, "wordcloud.scope.volume", "Volume", "wordCloud", "volume"),
            (v, "wordcloud.scope.collection", "Collection", "wordCloud", "collection"),
            (v, "wordcloud.scope.tag", "Tag", "wordCloud", "tag"),
            (v, "wordcloud.scope.savedSearch", "Saved Search", "wordCloud", "savedSearch"),
            (v, "wordcloud.scope.workingCorpus", "Working Corpus", "wordCloud", "workingCorpus"),
            (v, "analytics.scope.customScopes", "My Volume Scopes", "wordCloud", "customScopes"),
            (v, "wordcloud.scope.bySubject", "By Subject", "wordCloud", "bySubject"),
            (v, "wordcloud.scope.subject.experimental", "Subjects — experimental", "wordCloud", "subjectExperimental"),
            (v, "wordcloud.scope.dateRange", "Date Range", "wordCloud", "dateRange"),
            (v, "wordcloud.scope.dateRange.from", "Range start", "wordCloud", "rangeStart"),
            (v, "wordcloud.scope.dateRange.to", "Range end", "wordCloud", "rangeEnd"),
            (v, "wordcloud.scope.untitled", "Untitled", "wordCloud", "untitled"),
            (v, "wordcloud.viewInChronology", "View in Chronology", "wordCloud", "viewInChronology"),
            (Self.chronologyView, "chronology.wordcloud", "Word Cloud for this range", "chronology", "wordCloud"),
            (Self.chronologyView, "chronology.wordcloud.help", "Build a word cloud from the documents in the displayed date range", "chronology", "wordCloudHelp"),
            (v, "wordcloud.lens.label", "Show", "wordCloud", "show"),
            (v, "wordcloud.measure.label", "Size words by", "wordCloud", "sizeBy"),
            (v, "wordcloud.sentiment.positive", "Positive", "wordCloud", "positive"),
            (v, "wordcloud.sentiment.negative", "Negative", "wordCloud", "negative"),
            (v, "wordcloud.filter.boilerplate", "Hide common diplomatic words", "wordCloud", "boilerplate"),
            (v, "wordcloud.word.analyze", "Analyze in Corpus Analytics", "wordCloud", "analyze"),
            (v, "wordcloud.word.search", "Search for this term", "wordCloud", "searchTerm"),
            (v, "wordcloud.word.hide.session", "Hide in this word cloud", "wordCloud", "hideSession"),
            (v, "wordcloud.word.hide.lens", "Hide this word in this lens", "wordCloud", "hideLens"),
            (v, "wordcloud.word.hide.global", "Hide this word in all word clouds", "wordCloud", "hideGlobal"),
            (v, "wordcloud.tap.hint", "Charts this term in Corpus Analytics", "wordCloud", "tapHint"),
            (v, "wordcloud.keyness.unavailable.title", "No Distinctive Ranking", "wordCloud", "keynessTitle"),
            (v, "wordcloud.error.title", "Couldn’t Build Word Cloud", "wordCloud", "errorTitle"),
            (v, "wordcloud.loading", "Building word cloud…", "wordCloud", "loading"),
            (p, "settings.wordcloud.title", "Word Cloud", "wordCloudSettings", "title"),
            (p, "settings.wordcloud.sample.header", "Sample", "wordCloudSettings", "sample"),
            (p, "settings.wordcloud.sample.none", "These settings keep nothing from the sample. Lower a threshold or turn a filter off.", "wordCloudSettings", "sampleNone"),
            (p, "settings.wordcloud.filtering.header", "Filtering", "wordCloudSettings", "filtering"),
            (p, "settings.wordcloud.boilerplate", "Hide common diplomatic words", "wordCloudSettings", "boilerplate"),
            (p, "settings.wordcloud.markings", "Filter classification markings", "wordCloudSettings", "markings"),
            (p, "settings.wordcloud.foldPlurals", "Merge plural and singular forms", "wordCloudSettings", "foldPlurals"),
            (p, "settings.wordcloud.markings.footer", "Classification markings include terms like “Top Secret” and “Confidential,” precedence words like “Priority” and “Immediate,” and month names. These words describe the handling of a document, not its content. Left in, they crowd the cloud, especially the named-entity lenses.", "wordCloudSettings", "markingsFooter"),
            (p, "settings.wordcloud.thresholds.header", "Thresholds", "wordCloudSettings", "thresholds"),
            (p, "settings.wordcloud.bench.label", "Effect", "wordCloudSettings", "effect"),
            (Self.bench, "settings.wordcloud.bench.pending", "Measuring…", "wordCloudSettings", "measuring"),
            (p, "settings.wordcloud.thresholds.footer", "Drops terms shorter than the minimum length, and terms appearing fewer than the minimum number of times. Raising either option results in a sparser cloud of stronger terms. Occurrences are counted across the whole scope before the top terms are picked, so raising the minimum count may thin a “long tail” you never see rather than the sample above.", "wordCloudSettings", "thresholdsFooter"),
            (p, "settings.wordcloud.appearance.header", "Appearance", "wordCloudSettings", "appearance"),
            (p, "settings.wordcloud.font", "Font", "wordCloudSettings", "font"),
            (p, "settings.wordcloud.density", "Density", "wordCloudSettings", "density"),
            (p, "settings.wordcloud.appearance.footer", "Choose the typeface the cloud is drawn in and how tightly its words pack together. Compact fits more terms; airy spaces them out for legibility. These settings apply on this device only.", "wordCloudSettings", "appearanceFooter"),
            (m, "wordcloud.font.rounded", "Rounded", "wordCloudSettings", "rounded"),
            (m, "wordcloud.font.standard", "Default", "wordCloudSettings", "standard"),
            (m, "wordcloud.font.serif", "Serif", "wordCloudSettings", "serif"),
            (m, "wordcloud.font.monospaced", "Monospaced", "wordCloudSettings", "monospaced"),
            (m, "wordcloud.density.compact", "Compact", "wordCloudSettings", "compact"),
            (m, "wordcloud.density.balanced", "Balanced", "wordCloudSettings", "balanced"),
            (m, "wordcloud.density.airy", "Airy", "wordCloudSettings", "airy"),
            (p, "settings.wordcloud.stoplist.header", "Hidden Words", "wordCloudSettings", "hiddenWords"),
            (p, "settings.wordcloud.stoplist.scope", "Applies to", "wordCloudSettings", "appliesTo"),
            (p, "settings.wordcloud.stoplist.allLenses", "Every cloud", "wordCloudSettings", "everyCloud"),
            (l, "wordcloud.lens.all", "All terms", "wordCloudSettings", "allTerms"),
            (l, "wordcloud.lens.people", "People", "wordCloudSettings", "people"),
            (l, "wordcloud.lens.places", "Places", "wordCloudSettings", "places"),
            (l, "wordcloud.lens.orgs", "Organizations", "wordCloudSettings", "organizations"),
            (l, "wordcloud.lens.topics", "Topics (nouns)", "wordCloudSettings", "topics"),
            (l, "wordcloud.lens.actions", "Actions (verbs)", "wordCloudSettings", "actions"),
            (l, "wordcloud.lens.descriptors", "Descriptors (adjectives)", "wordCloudSettings", "descriptors"),
            (l, "wordcloud.lens.concepts", "Concepts", "wordCloudSettings", "concepts"),
            (l, "wordcloud.lens.sentiment", "Sentiment", "wordCloudSettings", "sentiment"),
            (p, "settings.wordcloud.addWord.prompt", "Add a word…", "wordCloudSettings", "addPrompt"),
            (p, "settings.wordcloud.add.a11y", "Add hidden word", "wordCloudSettings", "addA11y"),
            (p, "settings.wordcloud.empty", "No custom words yet.", "wordCloudSettings", "empty"),
            (p, "settings.wordcloud.global.footer", "The app leaves these words out of every word cloud, as it does common words like “the” and “which.”", "wordCloudSettings", "globalFooter"),
            (p, "settings.wordcloud.lens.footer", "The app leaves these words out only in the lens you chose. Use it for a word the app keeps getting wrong there, such as a name it takes for a place.", "wordCloudSettings", "lensFooter"),
            ("Search/SearchView.swift", "search.mode.collocates", "Collocates", "readings", "collocates"),
            (Self.menu, "menu.analytics.wordcloud", "Word Cloud", "app", "wordCloud"),
        ]
        var read: [String: String] = [:]
        for word in words {
            let app = try read[word.file] ?? ArchivalAndSeriesMirrorParityTests.source(word.file)
            read[word.file] = app
            #expect(NoteViewParityTests.writes(app, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            let block = try NoteViewParityTests.block(word.block, of: copy)
            #expect(block.contains("\(word.web): '\(word.value)'"), "copy.ts's \(word.block) block has \(word.web): \(word.value)")
        }
        // The words the web composes from the app's: an announcement, the hidden words' count, the sample's name, a removal.
        let view = try ArchivalAndSeriesMirrorParityTests.source(v)
        let pane = try ArchivalAndSeriesMirrorParityTests.source(p)
        let cloud = try NoteViewParityTests.block("wordCloud", of: copy)
        let settings = try NoteViewParityTests.block("wordCloudSettings", of: copy)
        #expect(NoteViewParityTests.writes(view, "wordcloud.word.hidden.a11y", "%@ hidden from this word cloud")
                && cloud.contains("hiddenAnnouncement: (term: string) => `${term} hidden from this word cloud`"))
        #expect(NoteViewParityTests.writes(view, "wordcloud.filter.showHidden.one", "Show %@ hidden word")
                && NoteViewParityTests.writes(view, "wordcloud.filter.showHidden.many", "Show %@ hidden words")
                && cloud.contains("showHidden: (count: number) => `Show ${count.toLocaleString('en-US')} hidden ${count === 1 ? 'word' : 'words'}`,"))
        #expect(NoteViewParityTests.writes(pane, "settings.wordcloud.sample.a11y %@", "Sample of kept terms: %@")
                && settings.contains("sampleA11y: (terms: string) => `Sample of kept terms: ${terms}`"))
        #expect(NoteViewParityTests.writes(pane, "settings.wordcloud.remove %@", "Remove %@")
                && settings.contains("remove: (word: string) => `Remove ${word}`"))
        #expect(NoteViewParityTests.writes(view, "wordcloud.count.terms.one", "%@ term") && NoteViewParityTests.writes(view, "wordcloud.count.terms.many", "%@ terms")
                && cloud.contains("countLine: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'term' : 'terms'}`"))
        // S29e's: a document's scope as the scope bar names it, and a count's line.
        #expect(NoteViewParityTests.writes(view, "wordcloud.scope.document %@", "Document %@")
                && cloud.contains("document: (documentId: string) => `Document ${documentId}`"))
        // S34a's: a working corpus in the scope menu, with how much of it is indexed, or that none is
        // (`WorkingCorpusCloudChoice`), its counts grouped.
        let resolver = try ArchivalAndSeriesMirrorParityTests.source(Self.resolver)
        #expect(NoteViewParityTests.writes(resolver, "wordcloud.scope.workingCorpus.item %@ %@ %@", "%1$@ (%2$@ of %3$@ indexed)")
                && cloud.contains("workingCorpusItem: (name: string, indexed: number, total: number) => `${name} (${indexed.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} indexed)`"))
        #expect(NoteViewParityTests.writes(resolver, "wordcloud.scope.workingCorpus.none %@", "%@ — none indexed yet")
                && cloud.contains("workingCorpusNone: (name: string) => `${name} — none indexed yet`"))
        #expect(NoteViewParityTests.writes(view, "wordcloud.provenance %@ %@", "%1$@ from %2$@")
                && cloud.contains("${count === 1 ? 'term' : 'terms'} from ${documents.toLocaleString('en-US')} ${documents === 1 ? 'document' : 'documents'}`"))
    }

    /// Where the web says something of its own in place of the app's words, both, each pair with why: a change to the app's
    /// sentence asks whether the web's should change too.
    @Test func theWebsOwnWordsAreHeldBesideTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // The server in the device's place: a server's volumes are indexed by the person who runs it.
            (Self.view, #"defaultValue: "This scope has no indexed documents. Either it’s empty, or its volumes aren’t downloaded and indexed on this device yet.""#,
             Self.server, #"detail: "This scope has no indexed documents. Either it’s empty, or its volumes aren’t indexed on this server yet.")"#),
            // The app samples the last All terms cloud its device counted and kept on disk, and tells the reader to open one; a
            // server keeps its counts for its served index and for no one reader, and has none to sample.
            (Self.bench, #"defaultValue: "These are example words. Open a word cloud of a subseries, a subject, a date range, or all your indexed volumes, with All terms chosen, and the sample comes from it instead.""#,
             Self.server, #"provenance: "These are example words, not words counted from this server’s volumes.")"#),
            // Closing the app's screen stops its count, and an older device counts more slowly; here a job runs on when its reader
            // leaves the page, and no reader's device does the counting.
            (Self.view, #"defaultValue: "Processing every indexed document. On a full library this takes about twenty minutes, and longer on an older device; the finished cloud is kept, but closing this screen before then stops it.""#,
             Self.live, #"detail = "This server is counting every indexed document as a job, which on a full library takes some minutes. The finished cloud is kept, and leaving this page doesn’t stop it.""#),
            (Self.view, #"defaultValue: "Processing the documents dated in this range. A range of several years can take a few minutes, and longer on an older device. The app keeps the finished cloud, but closing this screen before it’s finished stops the count.""#,
             Self.live, #"detail = "This server is counting the documents dated in this range as a job. A range of several years can take a few minutes. The finished cloud is kept, and leaving this page doesn’t stop it.""#),
            // A device's language analysis fails for a while and may recover; a server's tagger lacks a capability for good
            // (FRUS-Explorer#1972).
            (Self.view, #"defaultValue: "This device’s language analysis isn’t recognizing names right now, so the “%1$@” lens can’t be drawn. %2$@ still work. The app checks again each time you come back to it, and the cloud updates if it recovers; if it doesn’t, quitting and reopening the app may restore it.""#,
             Self.live, #"detail: "This server’s tagger \(lacks), so the “\(label(lens))” lens can’t be drawn. \(working) still work.")"#),
            (Self.view, #"defaultValue: "This device’s language analysis isn’t telling nouns, verbs, and adjectives apart right now, so the “%1$@” lens can’t be drawn. %2$@ still work. The app checks again each time you come back to it, and the cloud updates if it recovers; if it doesn’t, quitting and reopening the app may restore it.""#,
             Self.live, #"let lacks = lens.isEntity ? "doesn’t recognize names" : "doesn’t tell nouns, verbs, and adjectives apart""#),
            // A count that failed: the page gives the server's own account of a request it refused, and there is no cloud to close.
            (Self.view, #"defaultValue: "The app couldn’t count these words, because the search index didn’t answer. Close this word cloud and open it again.""#,
             Self.screen, #"<Empty failed title={words.errorTitle} detail={errorMessage(cloud.error)} />"#),
            // The app's info sheet, which the page has none of, gives Show and Size words by their help: the server's tagger in
            // the device's place; and of the two measures the sentences that tell them apart, and what Distinctive counts.
            (Self.view, #"defaultValue: "Each lens narrows the cloud to one kind of word. People, Places, and Organizations show names; Topics, Actions, and Descriptors show nouns, verbs, and adjectives. This device’s language analysis picks those out, and it gets some wrong. Concepts and Sentiment show only the words on the app’s own lists.""#,
             Self.copy, #"lensHelp: 'Each lens narrows the cloud to one kind of word. People, Places, and Organizations show names; Topics, Actions, and Descriptors show nouns, verbs, and adjectives. This server’s tagger picks those out, and it gets some wrong. Concepts and Sentiment show only the words on the app’s own lists.',"#),
            (Self.view, #"defaultValue: "Frequency sizes each word by how often it appears here. That tends to surface the vocabulary every FRUS volume shares. Distinctive compares this scope with bundled reference data for the whole series. It sizes each word by how strong the evidence is that the word is used more here than across the series, measured by log-likelihood keyness, the corpus-linguistics standard. Distinctive lists only words used more here than in the series.""#,
             Self.copy, #"measureHelp: 'Frequency sizes each word by how often it appears here. Distinctive compares this scope with bundled reference data for the whole series. It sizes each word by how strong the evidence is that the word is used more here than across the series."#),
            (Self.view, #"defaultValue: "Distinctive counts the documents alone, as the reference data does. It leaves out each volume’s front matter and the editors’ notes that open its chapters.""#,
             Self.copy, #" Distinctive counts the documents alone, as the reference data does. It leaves out each volume’s front matter and the editors’ notes that open its chapters.',"#),
        ])
    }

    /// The settings bench's stand-in sample, every term and count, in its order, as the app's `WordCloudBench` lists it.
    @Test func theBenchsSampleIsTheApps() throws {
        let pattern = try NSRegularExpression(pattern: #"TermCount\(term: "([^"]+)", count: (\d+)\)"#)
        func sample(_ path: String) throws -> [String] {
            let source = try ArchivalAndSeriesMirrorParityTests.source(path)
            let start = try #require(source.range(of: "static let canonicalSample: [TermCount] = ["), "\(path) lists the sample")
            let end = try #require(source.range(of: "]", range: start.upperBound..<source.endIndex))
            let block = String(source[start.upperBound..<end.lowerBound])
            return pattern.matches(in: block, range: NSRange(block.startIndex..., in: block)).map { match in
                "\(block[Range(match.range(at: 1), in: block)!]) \(block[Range(match.range(at: 2), in: block)!])"
            }
        }
        let app = try sample(Self.bench)
        let server = try sample(Self.server)
        #expect(app.count == 23 && app.first == "negotiation 84" && app.last == "rapprochement 1")
        #expect(server == app)
    }

    /// Every word the server writes through `appWords`, each where the app's source writes it under its key.
    @Test func theAppsWordsAreTheServers() throws {
        let apps = try [Self.view, Self.lensUI, Self.keyness, Self.resolver, Self.bench, Self.backdrop]
            .map(ArchivalAndSeriesMirrorParityTests.source).joined(separator: " ")
        let server = try [Self.server, Self.live].map(ArchivalAndSeriesMirrorParityTests.source).joined(separator: " ")
        let pattern = try NSRegularExpression(pattern: #"appWords\("((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)"\)"#)
        let words = pattern.matches(in: server, range: NSRange(server.startIndex..., in: server)).map { match in
            (key: String(server[Range(match.range(at: 1), in: server)!]), value: String(server[Range(match.range(at: 2), in: server)!]))
        }
        #expect(words.count >= 50, "the server writes \(words.count) of the app's words")
        for word in words {
            #expect(NoteViewParityTests.writes(apps, word.key, word.value), "the app writes \(word.key) as \(word.value)")
        }
    }
}
