// What the server and the browser app mirror of Archival Analytics' and About the Series' views (PLAN's S24h), held to
// the app's source at the pin, line beside line: `ArchivalAnalyticsView`'s defaults, weights, denominator, families,
// caveats, scope and Your Library; `ArchivalAllUnitsSheet`; `ArchivalNetworkView`'s threshold, measure, first focus,
// picker, "Show only this group", dock, cards, labels and export; `ArchivalFlowsView`'s build, cards, caveats, picker,
// export and diagram; the four dashboards', `TopCollectionsCard`'s and `SeriesScopeBar`'s rules; since
// FRUS-Explorer#2186, what each export's statement says its figures counted, and when; the browser's canvases, colours
// and controls; and every word the server writes and copy.ts holds, under the app's key.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct ArchivalAndSeriesMirrorParityTests {
    static let view = "Analytics/ArchivalAnalyticsView.swift"
    static let network = "Analytics/ArchivalNetworkView.swift"
    static let flows = "Analytics/ArchivalFlowsView.swift"
    static let units = "Analytics/ArchivalAllUnitsSheet.swift"
    static let make = "Analytics/ArchivalCollectionsData+App.swift"
    static let chrome = "Analytics/AnalyticsChartChrome.swift"
    static let production = "SeriesAnalytics/SeriesProductionDashboard.swift"
    static let geography = "SeriesAnalytics/SeriesGeographyDashboard.swift"
    static let sourcing = "SeriesAnalytics/SourceProvenanceDashboard.swift"
    static let top = "SeriesAnalytics/TopCollectionsCard.swift"
    static let administrations = "SeriesAnalytics/AdministrationProfilesDashboard.swift"
    static let scopeBar = "SeriesAnalytics/SeriesScopeBar.swift"
    static let tags = "Models/Tags/VolumeLevelTagStore.swift"
    static let parties = "SeriesAnalytics/PoliticalParty+Color.swift"
    static let custodians = "Analytics/ArchivalRepositoryCategory+Color.swift"
    static let guide = "Onboarding/IndexingEducationView.swift"
    /// The app's files of words alone, and the kit's its views take words from (1.1.1's row L176, PLAN's S38a).
    static let seriesCopy = "SeriesAnalytics/SeriesAnalyticsCopy.swift"
    static let personCopy = "Analytics/PersonAnalyticsCopy.swift"
    /// The card and the marks the series' charts share, and the kit's rules for charts by decade (1.1.1's row L176).
    static let chartCard = "SeriesAnalytics/SeriesChartCard.swift"
    static let periods = "kit:FRUSCoreKit/Analytics/ChartPeriods.swift"
    static let counts = "kit:FRUSCoreKit/Analytics/Archival/ArchivalCounts.swift"
    static let networkData = "kit:FRUSCoreKit/Analytics/Archival/ArchivalNetworkData.swift"
    static let libraryProfile = "kit:FRUSCoreKit/Analytics/Archival/ArchivalLibraryProfile.swift"
    static let seriesExport = "kit:FRUSCoreKit/Analytics/Export/SeriesAnalyticsExport.swift"
    static let archivalExport = "kit:FRUSCoreKit/Analytics/Export/ArchivalAnalyticsExport.swift"
    /// The authority's count and day, and the device's volumes set against the series, which the statements name
    /// (row L118, FRUS-Explorer#2186).
    static let authorityStore = "SourceExplorer/CollectionAuthorityStore.swift"
    static let provenanceApp = "Analytics/Export/AnalyticsProvenance+App.swift"
    /// The kit's own file and tests: the axes' words, and the estimate of the canvas's font the server's measure is.
    static let axes = "kit:FRUSCoreKit/Analytics/Archival/ArchivalAnalyticsAxes.swift"
    static let labelTests = "kit:FRUSExplorerTests/FRUSCoreKit/PersonAnalyticsTests.swift"
    static let archivalSupport = "kit:FRUSExplorerTests/FRUSCoreKit/ArchivalTestSupport.swift"
    static let archivalServer = "Sources/FRUSLightAPI/ArchivalAnalytics.swift"
    static let networkServer = "Sources/FRUSLightAPI/ArchivalNetwork.swift"
    static let flowsServer = "Sources/FRUSLightAPI/ArchivalFlows.swift"
    static let libraryServer = "Sources/FRUSLightAPI/ArchivalLibrary.swift"
    static let seriesServer = "Sources/FRUSLightAPI/AboutSeries.swift"
    static let bundleServer = "Sources/FRUSLightAPI/BundledAnalytics.swift"
    static let resourcesServer = "Sources/FRUSLightAPI/ServerResources.swift"
    static let rules = "web:analytics/archivalRules.ts"
    static let chartRules = "web:analytics/analyticsRules.ts"
    static let canvas = "web:analytics/ArchivalNetworkCanvas.tsx"
    static let archivalScreen = "web:analytics/ArchivalAnalyticsScreen.tsx"
    static let seriesScreen = "web:analytics/AboutSeriesScreen.tsx"

    /// A file, flattened: the app's by its path in its folder, the kit's from the submodule's root, the browser app's, or
    /// the server's.
    static func source(_ path: String) throws -> String {
        if path.hasPrefix("kit:") { return try SearchSetParityTests.kit(String(path.dropFirst(4))) }
        if path.hasPrefix("web:") { return try SearchSetParityTests.web(String(path.dropFirst(4))) }
        if path.hasPrefix("Sources/") { return try SearchSetParityTests.server(path) }
        return try SearchSetParityTests.app(path)
    }

    /// Each pair: the app's file and line, and the mirror's file and line.
    static func expect(_ pairs: [(app: String, appLine: String, mirror: String, mirrorLine: String)]) throws {
        var read: [String: String] = [:]
        for pair in pairs {
            let app = try read[pair.app] ?? Self.source(pair.app)
            read[pair.app] = app
            let mirror = try read[pair.mirror] ?? Self.source(pair.mirror)
            read[pair.mirror] = mirror
            #expect(app.contains(NoteViewParityTests.flattened(pair.appLine)), "\(pair.app) holds \(pair.appLine)")
            #expect(mirror.contains(NoteViewParityTests.flattened(pair.mirrorLine)), "\(pair.mirror) holds \(pair.mirrorLine)")
        }
    }

    @Test func collectionsAndYourLibraryAreTheApps() throws {
        try Self.expect([
            (Self.view, #"@State private var band: ArchivalEraBand = ArchivalEraBand.all[1]"#,
             Self.archivalServer, #"static let defaultBand = ArchivalEraBand.all[1]"#),
            (Self.view, #"private var unitLensRaw: String = ArchivalUnitLens.namedCollections.rawValue"#,
             Self.archivalServer, #"lens: try query.choice("lens", among: ArchivalUnitLens.allCases) ?? .namedCollections,"#),
            (Self.view, #"private var weightRaw: String = ArchivalWeight.documents.rawValue"#,
             Self.archivalServer, #"storedWeight: try query.choice("weight", among: ArchivalWeight.allCases) ?? .documents,"#),
            (Self.view, #"@State private var hidesUmbrella = true"#,
             Self.archivalServer, #"hidesUmbrella: !(try query.bool("umbrella") ?? false),"#),
            (Self.view, #"let stored = ArchivalWeight(rawValue: weightRaw) ?? .documents return supports(stored) ? stored : .volumes"#,
             Self.archivalServer, #"let stored = ask.storedWeight return supports(stored) ? stored : .volumes"#),
            // A class's volumes come from the usage index, as its documents do; a collection's from the authority.
            (Self.view, #"case .volumes: return lens == .namedCollections || (collectionsData?.supportsDocumentWeight ?? true) case .documents: return collectionsData?.supportsDocumentWeight ?? true"#,
             Self.archivalServer, #"case .volumes: return lens == .namedCollections || data.supportsDocumentWeight case .documents: return data.supportsDocumentWeight"#),
            (Self.view, #"return (lens == .namedCollections || lens == .centralFileClasses) && (collectionsData?.supportsPointerWeight ?? false)"#,
             Self.archivalServer, #"return (lens == .namedCollections || lens == .centralFileClasses) && data.supportsPointerWeight"#),
            (Self.view, #"let ranking = data.ranking(band: band, lens: unitLens, weight: weight, hidingUmbrella: hidesUmbrella)"#,
             Self.archivalServer, #"data.ranking(band: band, lens: unitLens, weight: weight, hidingUmbrella: hidesUmbrella)"#),
            (Self.view, #"if let notes = data.noteCount(band: band) {"#,
             Self.archivalServer, #"denominator: data.noteCount(band: band).map {"#),
            // The line under the controls is the kit's: the volumes counted, their source notes, and the bars' share of them.
            (Self.view, #"Text(ArchivalCounts.sourceNoteLine(band: band, volumeCount: ranking.bandVolumeCount, noteCount: notes, barCount: ranking.rows.count, share: ranking.shownShare(weight: weight), scopeLabel: scopeLabel))"#,
             Self.archivalServer, #"ArchivalCounts.sourceNoteLine(band: band, volumeCount: ranking.bandVolumeCount, noteCount: notes, barCount: ranking.rows.count, share: ranking.shownShare(weight: weight), scopeLabel: scopeLabel, locale: SearchItem.locale)"#),
            (Self.view, #"let other: ArchivalUnitLens = unitLens == .namedCollections ? .centralFileClasses : .namedCollections let mine = data.reach(band: band, lens: unitLens) let theirs = data.reach(band: band, lens: other) guard theirs > mine * 2 else { return nil } return ArchivalCounts.switchLens(to: other)"#,
             Self.archivalServer, #"let other: ArchivalUnitLens = unitLens == .namedCollections ? .centralFileClasses : .namedCollections let mine = data.reach(band: band, lens: unitLens) let theirs = data.reach(band: band, lens: other) guard theirs > mine * 2 else { return nil } return ArchivalCounts.switchLens(to: other)"#),
            // The full list is offered under every ranking that draws a bar, a short one too.
            (Self.view, #"if !ranking.rows.isEmpty { Button { allUnits = ArchivalAllUnitsPresentation("#,
             Self.archivalServer, #"showAllUnits: ranking.rows.isEmpty ? nil : ArchivalCounts.showAll("#),
            (Self.view, #"Label(ArchivalCounts.showAll(ranking.unitsReached, lens: unitLens),"#,
             Self.archivalServer, #"ArchivalCounts.showAll(ranking.unitsReached, lens: unitLens, locale: SearchItem.locale),"#),
            (Self.view, #"let families = ranking.rows.filter(\.isFamily) if unitLens == .centralFileClasses, !families.isEmpty {"#,
             Self.archivalServer, #"let families = ranking.rows.filter(\.isFamily) guard unitLens == .centralFileClasses, !families.isEmpty else { return nil }"#),
            // A group's files in the ranking's own order, each with its value by the weight ranked, and with no word of its
            // kind beside it.
            (Self.view, #"ForEach(family.leaves) { leaf in"#,
             Self.archivalServer, #"leaves: family.leaves.map { leaf in"#),
            (Self.view, #"Text(leaf.value(weight: weight), format: .number)"#,
             Self.archivalServer, #"ArchivalCollectionsAnswer.Leaf(key: leaf.key, gloss: leaf.gloss, value: leaf.value(weight: weight))"#),
            (Self.view, #"Text(ArchivalCounts.files(family.leaves.count))"#,
             Self.archivalServer, #"count: ArchivalCounts.files(family.leaves.count, locale: SearchItem.locale),"#),
            (Self.view, #"Text(ArchivalCounts.groupsCaption(weight: weight))"#,
             Self.archivalServer, #"caption: ArchivalCounts.groupsCaption(weight: weight),"#),
            (Self.view, #"rowCells: ranking.rows.map { [$0.label, $0.category.displayName, "\($0.value)"] })"#,
             Self.archivalServer, #"rowCells: ranking.rows.map { [$0.label, $0.category.displayName, "\($0.value)"] })"#),
            (Self.view, #"guard !ranking.rows.isEmpty else { return nil } return ChartInspectorData(id: "archival.ranking","#,
             Self.archivalServer, #"guard !ranking.rows.isEmpty else { return nil } return ChartInspectorData(id: "archival.ranking","#),
            // The statement names the count and the day of the file the ranking was read from, and no count of the
            // device's (FRUS-Explorer#2186), says why the Central Files are left out only where they would flatten the bars,
            // and speaks of this server where it would speak of the device (FRUS-Explorer#2197).
            (Self.view, #"hiddenUmbrella: ranking.hiddenUmbrellaValue, unitsReached: ranking.unitsReached, bandVolumeCount: ranking.bandVolumeCount, noteCount: ranking.bandNoteCount, shownValue: ranking.shownValue, scopeLabel: scopeLabel, counted: ranking.seriesCount, umbrellaFlattensScale: ranking.hiddenUmbrellaFlattensScale)"#,
             Self.archivalServer, #"hiddenUmbrella: ranking.hiddenUmbrellaValue, unitsReached: ranking.unitsReached, bandVolumeCount: ranking.bandVolumeCount, noteCount: ranking.bandNoteCount, shownValue: ranking.shownValue, scopeLabel: scopeLabel, counted: ranking.seriesCount, umbrellaFlattensScale: ranking.hiddenUmbrellaFlattensScale, place: .server, locale: SearchItem.locale)"#),
            (Self.view, #"ArchivalCounts.rankingCaption(band: band, bandVolumeCount: ranking.bandVolumeCount, unitsReached: ranking.unitsReached, lens: unitLens, measuresPrintedMaterial: weight.measuresPrintedMaterial)"#,
             Self.archivalServer, #"ArchivalCounts.rankingCaption(band: band, bandVolumeCount: ranking.bandVolumeCount, unitsReached: ranking.unitsReached, lens: unitLens, measuresPrintedMaterial: weight.measuresPrintedMaterial, locale: SearchItem.locale)"#),
            (Self.view, #"ArchivalCounts.rankingAccessibilityValue(row.value, weight: weight, custodian: row.category.displayName)"#,
             Self.archivalServer, #"ArchivalCounts.rankingAccessibilityValue(row.value, weight: weight, custodian: row.category.displayName)"#),
            (Self.view, #"Text([row.label, row.gloss, row.glossAlternates.isEmpty ? nil : ArchivalCounts.andOthers(row.glossAlternates.count)] .compactMap { $0 } .joined(separator: ", "))"#,
             Self.archivalServer, #"[row.label, row.gloss, row.glossAlternates.isEmpty ? nil : ArchivalCounts.andOthers(row.glossAlternates.count)] .compactMap { $0 } .joined(separator: ", ")"#),
            (Self.view, #"if let leftOut = ArchivalCounts.umbrellaCaveat(ranking, weight: weight) {"#,
             Self.archivalServer, #"if let leftOut = ArchivalCounts.umbrellaCaveat(ranking, weight: weight, locale: SearchItem.locale) { caveats.append(leftOut) }"#),
            (Self.view, #"if !data.supportsDocumentWeight {"#,
             Self.archivalServer, #"if !data.supportsDocumentWeight {"#),
            (Self.view, #"if unitLens == .centralFileClasses, weight == .unprintedPointers {"#,
             Self.archivalServer, #"if unitLens == .centralFileClasses, weight == .unprintedPointers {"#),
            (Self.view, #"} else if !data.supportsPointerWeight {"#,
             Self.archivalServer, #"} else if !data.supportsPointerWeight {"#),
            (Self.view, #"unitLens == .centralFileClasses || (appState != nil && data.record(forId: row.id) != nil)"#,
             Self.archivalServer, #"unitLens == .centralFileClasses || data.record(forId: row.id) != nil"#),
            (Self.view, #"if unitLens == .namedCollections { Button {"#,
             Self.archivalServer, #"umbrella: unitLens == .namedCollections"#),
            (Self.view, #"ArchivalCollectionsData.make(authority: CollectionAuthorityStore.shared?.collections ?? [], usage: CollectionUsageIndexStore.shared, coverage: coverage)"#,
             Self.archivalServer, #"let usage = bundle.usage.value(in: directory) return ArchivalCollectionsData.make(authority: resources.collectionAuthority?.collections ?? [], usage: usage, coverage: coverage,"#),
            (Self.make, #"external: ExternalCitationIndex? = ExternalCitationIndexStore.shared, labels: DecimalClassLabelTable? = DecimalClassLabelStore.shared,"#,
             Self.archivalServer, #"external: resources.sourceExplorer(\.externalCitations), labels: bundle.decimalLabels.value(in: directory),"#),
            (Self.make, #"readingSubjectNumericLabels: { SubjectNumericLabelStore.shared },"#,
             Self.archivalServer, #"subjectNumericLabels: bundle.subjectNumericLabels.value(in: directory),"#),
            // The authority's count and day, where the usage index counted the same volumes on the same day, which a
            // ranking of the named collections' Volumes and the network's statement name (FRUS-Explorer#2186).
            (Self.make, #"authorityCount: AnalyticsProvenance.SeriesCount? = CollectionAuthorityStore.seriesCount)"#,
             Self.archivalServer, #"authorityCount: ArchivalNetworkRoutes.seriesCount(resources, usage: usage))"#),
            (Self.authorityStore, #"shared?.seriesCount(countedWith: CollectionUsageIndexStore.shared?.seriesCount)"#,
             Self.networkServer, #"resources.collectionAuthority?.seriesCount(countedWith: usage?.seriesCount)"#),
            (Self.view, #"return ArchivalVolumeCoverage.map(from: store.diffResult?.known ?? store.bundledEntries, limitedTo: scope.map(Set.init))"#,
             Self.archivalServer, #"let coverage = ArchivalVolumeCoverage.map(from: resources.manifest, limitedTo: key.set)"#),
            (Self.view, #"return Set(entries.map(\.volumeId))"#,
             Self.archivalServer, #"Set(resources.manifest.map(\.volumeId))"#),
            // The volumes of the series not indexed: the series' without the index's, since a volume side-loaded from a file
            // is indexed and is none of the series'.
            (Self.view, #"let series = scopableVolumeIds guard let appState, !series.isEmpty else { return nil } return series.subtracting(appState.indexedVolumeIds).count"#,
             Self.libraryServer, #"let series = scopableVolumeIds guard !series.isEmpty else { return nil } return series.subtracting(indexedVolumeIds).count"#),
            // The served index's volumes set against the series as the library last read GitHub's listing, which the
            // library's statements read, as the app's set the device's against its own last read (FRUS-Explorer#2186).
            (Self.view, #"appState?.indexedVolumes ?? AnalyticsProvenance.IndexedVolumes(indexedVolumeIds: [], catalog: .init(offeredVolumeIds: [], listing: nil))"#,
             Self.libraryServer, #"indexedVolumes = resources.indexedVolumes(indexedVolumeIds)"#),
            (Self.provenanceApp, #"let source = manifestStore.diffResult?.known ?? manifestStore.bundledEntries return Set(source.filter { $0.sizeBytes >= 20_000 }.map(\.volumeId))"#,
             Self.resourcesServer, #"let source = read.map { read in manifest.filter { read.knownVolumeIds.contains($0.volumeId) } } ?? manifest let catalog = AnalyticsProvenance.SeriesCatalog(offeredVolumeIds: Set(source.filter { $0.sizeBytes >= 20_000 }.map(\.volumeId)), listing: read?.listing)"#),
            (Self.provenanceApp, #"return AnalyticsProvenance.SeriesCatalog.Listing(publishedVolumeIds: diff.listedVolumeIds, readAt: readAt)"#,
             Self.resourcesServer, #"AnalyticsProvenance.SeriesCatalog.Listing(publishedVolumeIds: publishedVolumeIds, readAt: readAt)"#),
            // The statement names them as this server's (FRUS-Explorer#2197).
            (Self.provenanceApp, #"AnalyticsProvenance.IndexedVolumes(indexedVolumeIds: indexedVolumeIds, catalog: seriesCatalog)"#,
             Self.resourcesServer, #"return AnalyticsProvenance.IndexedVolumes(indexedVolumeIds: indexedVolumeIds, catalog: catalog, place: .server)"#),
            (Self.view, #"let ids = profile.volumes.map(\.volumeId) .filter { scopableVolumeIds.contains($0) } guard !ids.isEmpty else { return } setScope(ids.sorted(), label: profile.president)"#,
             Self.archivalServer, #"let ids = profile.volumes.map(\.volumeId) .filter { scopable.contains($0) }"#),
            (Self.view, #"setScope(ids.sorted(), label: profile.president)"#,
             Self.archivalServer, #"return ArchivalScope(volumeIds: ids.sorted(), label: profile.president)"#),
            (Self.view, #"let profiles = appState?.administrationProfilesStore.index?.administrations ?? []"#,
             Self.archivalServer, #"let administrations = resources.administrationProfiles?.administrations ?? []"#),
            (Self.chrome, #"Button(sub) { setScope(volumes(inSubseries: sub), label: sub) }"#,
             Self.archivalServer, #"return ArchivalScope(volumeIds: ids, label: subseries)"#),
            (Self.chrome, #"setScope([volumeId], label: volumeTitle(volumeId))"#,
             Self.archivalServer, #"return ArchivalScope(volumeIds: [volume], label: CorpusAnalyticsRoutes.volumeTitle(volume, resources: resources))"#),
            // Each volume named by its citation's title, the entry's `displayTitle` (FRUS-Explorer#2188), which
            // `CorpusAnalyticsRoutes.volumeTitle` reads.
            (Self.view, #"volumeTitle: { appState?.manifestStore.entry(forVolumeId: $0)?.displayTitle ?? $0 },"#,
             Self.archivalServer, #"CorpusAnalyticsRoutes.volumeTitle($0, resources: resources)"#),
            // The scope with nothing narrowed is the series' bundled data, "Whole corpus" on this page, where the pages
            // over the indexed volumes say "All indexed volumes" (FRUS-Explorer#2187).
            (Self.view, #"wholeScope: .series,"#,
             Self.archivalServer, #"? appWords("analytics.scope.wholeCorpus", "Whole corpus")"#),
            (Self.chrome, #"case .series: String(localized: "analytics.scope.wholeCorpus", defaultValue: "Whole corpus")"#,
             Self.archivalScreen, #"const groups = scopeGroups(asContext, resolved, 'series');"#),
            (Self.chrome, #"let indexed = profileVolumeIds.intersection(indexedVolumeIds)"#,
             Self.archivalServer, #"let count = profile.intersection(scopable).count"#),
            (Self.view, #"indexedVolumeIds: scopableVolumeIds,"#,
             Self.archivalServer, #"let scopable = scopableVolumeIds(resources)"#),
            (Self.view, #"let groups = try await pipeline.archivalLibraryGroups() let collectionGroups = try await pipeline.archivalLibraryCollectionGroups() libraryProfile = ArchivalLibraryProfile.make(groups: groups, collectionGroups: collectionGroups, coverage: coverage, authority: authority)"#,
             Self.libraryServer, #"let groups = try await pipeline.archivalLibraryGroups() let collectionGroups = try await pipeline.archivalLibraryCollectionGroups() return ArchivalLibraryProfile.make(groups: groups, collectionGroups: collectionGroups, coverage: coverage, authority: authority)"#),
            // A query that fails leaves the app's profile empty, so its page says No Source Notes Yet, which is wrong
            // (FRUS-Explorer#2431); the server says that it couldn't read them (PLAN's S42b).
            (Self.view, #"libraryProfile = .empty"#,
             Self.libraryServer, #"throw APIProblem(.internalServerError, code: "SOURCE_NOTES_UNREAD", detail: unread)"#),
            // Every volume a reader can have, side-loaded ones among them, so that the chart by era has their notes too.
            (Self.view, #"let coverage = ArchivalVolumeCoverage.map(from: appState?.manifestStore.browsableEntries ?? []) let authority = CollectionAuthorityStore.shared"#,
             Self.libraryServer, #"let coverage = ArchivalVolumeCoverage.map(from: resources.manifest + resources.localVolumes) let authority = resources.collectionAuthority"#),
            (Self.view, #"if profile.isEmpty { libraryEmptyState"#,
             Self.libraryServer, #"empty: profile.isEmpty"#),
            (Self.view, #"static func percentString(_ value: Int, of total: Int, locale: Locale = .autoupdatingCurrent) -> String { guard total > 0 else { return "0%" } return (Double(value) / Double(total)) .formatted(.percent.precision(.fractionLength(0...1)).locale(locale))"#,
             Self.libraryServer, #"static func percentString(_ value: Int, of total: Int, locale: Locale = SearchItem.locale) -> String { guard total > 0 else { return "0%" } return (Double(value) / Double(total)) .formatted(.percent.precision(.fractionLength(0...1)).locale(locale))"#),
            (Self.view, #"ArchivalCounts.libraryIntro(notes: profile.noteCount, volumes: profile.volumeCount, indexed: appState?.indexedVolumeIds.count ?? profile.volumeCount, others: seriesVolumesNotIndexed)"#,
             Self.libraryServer, #"ArchivalCounts.libraryIntro(notes: profile.noteCount, volumes: profile.volumeCount, indexed: indexedVolumeCount, others: seriesVolumesNotIndexed, locale: SearchItem.locale)"#),
            // The share is written for the reader's region on a screen and for the file in a CSV, so its cells are made for a locale.
            (Self.view, #"locale: .autoupdatingCurrent) { locale in profile.composition.map { [$0.category.displayName, "\($0.documentCount)", Self.percentString($0.documentCount, of: profile.noteCount, locale: locale)]"#,
             Self.libraryServer, #"locale: SearchItem.locale) { locale in profile.composition.map { [$0.category.displayName, "\($0.documentCount)", Self.percentString($0.documentCount, of: profile.noteCount, locale: locale)]"#),
            (Self.view, #"rowCells: profile.bands.flatMap { band in band.categories.map { [band.band.title, $0.category.displayName, "\($0.documentCount)"] } })"#,
             Self.libraryServer, #"rowCells: profile.bands.flatMap { band in band.categories.map { [band.band.title, $0.category.displayName, "\($0.documentCount)"] } })"#),
            (Self.view, #"[$0.record.name, $0.record.repository ?? ArchivalRepositoryCategory.from($0.record).displayName, "\($0.documentCount)"]"#,
             Self.libraryServer, #"[$0.record.name, $0.record.repository ?? ArchivalRepositoryCategory.from($0.record).displayName, "\($0.documentCount)"]"#),
            (Self.view, #"profile: profile, indexedVolumes: indexedVolumes)"#,
             Self.libraryServer, #"profile: profile, indexedVolumes: indexedVolumes, locale: SearchItem.locale)"#),
            (Self.view, #"caption: ArchivalCounts.libraryCollections(profile),"#,
             Self.libraryServer, #"caption: ArchivalCounts.libraryCollections(profile, locale: SearchItem.locale),"#),
            // An index with no source note in it: the app's reader is told to download and index a volume, which a server's can't.
            (Self.view, #"String(localized: "archival.library.empty.title", defaultValue: "No Source Notes Yet")"#,
             Self.libraryServer, #"title: appWords("archival.library.empty.title", "No Source Notes Yet"),"#),
            (Self.view, #"localized: "archival.library.empty.detail", defaultValue: "Download and index a volume and this page will show where its documents came from. The Collections mode works without any downloads.""#,
             Self.libraryServer, #"detail: "Once this server has indexed a volume with source notes, this page shows where its documents came from. The Collections mode works without one.")"#),
            (Self.view, #"Text(CountCopy.phrase(item.documentCount, one: String(localized: "archival.library.collections.count.one","#,
             Self.libraryServer, #"count: CountCopy.phrase($0.documentCount, one: appWords("archival.library.collections.count.one","#),
            (Self.view, #".accessibilityValue(Text(CountCopy.phrase(item.documentCount, one: String(localized: "archival.library.composition.a11y.one","#,
             Self.libraryServer, #"accessibilityValue: CountCopy.phrase($0.documentCount, one: appWords("archival.library.composition.a11y.one","#),
            (Self.view, #"then: [percentString(item.documentCount, of: profile.noteCount)])))"#,
             Self.libraryServer, #"then: [Self.percentString($0.documentCount, of: profile.noteCount)], locale: SearchItem.locale))"#),
            (Self.units, #"data.ranking(band: band, lens: lens, weight: weight, hidingUmbrella: hidingUmbrella, limit: .max)"#,
             Self.archivalServer, #"view.data.ranking(band: view.band, lens: view.unitLens, weight: view.weight, hidingUmbrella: view.hidesUmbrella, limit: .max)"#),
            (Self.units, #"let reading = row.gloss.map { gloss -> String in ArchivalCounts.exportReading(gloss: gloss, alternates: row.glossAlternates.count) } return [[row.label, reading].compactMap { $0 }.joined(separator: " — "), row.category.displayName, "\(row.value)"]"#,
             Self.archivalServer, #"let reading = row.gloss.map { gloss -> String in ArchivalCounts.exportReading(gloss: gloss, alternates: row.glossAlternates.count) } return [[row.label, reading].compactMap { $0 }.joined(separator: " — "), row.category.displayName, "\(row.value)"]"#),
            (Self.units, #"glossesWritten: ranking.rows.contains { $0.gloss != nil }, counted: ranking.seriesCount, umbrellaFlattensScale: ranking.hiddenUmbrellaFlattensScale)"#,
             Self.archivalServer, #"rowCapApplied: false, scopeLabel: view.scopeLabel, glossesWritten: ranking.rows.contains { $0.gloss != nil }, counted: ranking.seriesCount, umbrellaFlattensScale: ranking.hiddenUmbrellaFlattensScale, place: .server, locale: SearchItem.locale)"#),
            // Named for what its lens lists, All Collections or All Classes.
            (Self.units, #"private var title: String { ArchivalCounts.fullListTitle(lens: lens) }"#,
             Self.archivalServer, #"var title: String { ArchivalCounts.fullListTitle(lens: view.unitLens) }"#),
            (Self.units, #"ArchivalCounts.units(ranking.rows.count, lens: lens), band.title)"#,
             Self.archivalServer, #"ArchivalCounts.units(ranking.rows.count, lens: view.unitLens, locale: SearchItem.locale), view.band.title)"#),
            (Self.units, #"ArchivalCounts.fullListFooter(weight: weight, leavesOutUmbrella: ranking.hiddenUmbrellaValue != nil)"#,
             Self.archivalServer, #"ArchivalCounts.fullListFooter(weight: view.weight, leavesOutUmbrella: ranking.hiddenUmbrellaValue != nil)"#),
            (Self.units, #"title: String(format: lens == .namedCollections ? String(localized: "archival.allUnits.export.title.collections %@","#,
             Self.archivalServer, #"title: String(format: view.unitLens == .namedCollections ? appWords("archival.allUnits.export.title.collections %@","#),
            (Self.units, #"Text("\(index + 1).")"#,
             Self.archivalServer, #"rank: "\(index + 1).","#),
        ])
    }

    @Test func theNetworkIsTheApps() throws {
        try Self.expect([
            (Self.network, #"@State private var minimumStrength: Double = 0.25"#,
             Self.networkServer, #"static let defaultThreshold = 0.25"#),
            (Self.network, #"Slider(value: $minimumStrength, in: 0.05...0.60, step: 0.05)"#,
             Self.networkServer, #"static let thresholds: [Double] = stride(from: 5, through: 60, by: 5).map { Double($0) / 100 }"#),
            (Self.network, #"private var measureRaw: String = ArchivalEdgeMeasure.sharedVolumes.rawValue"#,
             Self.networkServer, #"storedMeasure: try query.choice("measure", among: ArchivalEdgeMeasure.allCases) ?? .sharedVolumes,"#),
            (Self.network, #"@State private var expansionRaw: String = ArchivalUmbrellaExpansion.collapsed.rawValue"#,
             Self.networkServer, #"expansion: try query.choice("expansion", among: ArchivalUmbrellaExpansion.allCases) ?? .collapsed,"#),
            (Self.network, #"return (stored == .sharedDocuments && usage == nil) ? .sharedVolumes : stored"#,
             Self.networkServer, #"(stored == .sharedDocuments && usage == nil) ? .sharedVolumes : stored"#),
            (Self.network, #".filter { $0.id != ArchivalCollectionsData.umbrellaCollectionId } .max { a, b in if a.volumeIds.count != b.volumeIds.count { return a.volumeIds.count < b.volumeIds.count } return a.id > b.id }"#,
             Self.networkServer, #".filter { $0.id != ArchivalCollectionsData.umbrellaCollectionId } .max { a, b in if a.volumeIds.count != b.volumeIds.count { return a.volumeIds.count < b.volumeIds.count } return a.id > b.id }"#),
            (Self.network, #".filter { $0.volumeIds.count >= ArchivalNetworkBuilder.minimumSharedVolumes } .filter { query.isEmpty || $0.name.lowercased().contains(query) || ($0.repository?.lowercased().contains(query) ?? false) } .sorted { a, b in if a.volumeIds.count != b.volumeIds.count { return a.volumeIds.count > b.volumeIds.count } return a.id < b.id } }"#,
             Self.networkServer, #".filter { $0.volumeIds.count >= ArchivalNetworkBuilder.minimumSharedVolumes } .filter { query.isEmpty || $0.name.lowercased().contains(query) || ($0.repository?.lowercased().contains(query) ?? false) } .sorted { a, b in if a.volumeIds.count != b.volumeIds.count { return a.volumeIds.count > b.volumeIds.count } return a.id < b.id } }"#),
            // The list shows the first two hundred the search finds, and says so where it finds more.
            (Self.network, #"private static let pickerCap = 200"#,
             Self.networkServer, #"static let pickerCap = 200"#),
            (Self.network, #"let candidates = focusCandidates List { ForEach(candidates.prefix(Self.pickerCap), id: \.id) { record in"#,
             Self.networkServer, #"candidates: candidates.prefix(ArchivalNetworkView.pickerCap).map {"#),
            (Self.network, #"if candidates.count > Self.pickerCap { Text(String(localized: "archival.network.picker.stops","#,
             Self.networkServer, #"stops: candidates.count > ArchivalNetworkView.pickerCap ? appWords("archival.network.picker.stops","#),
            (Self.network, #"Text(CountCopy.phrase(record.volumeIds.count, one: String(localized: "archival.network.picker.caption.one","#,
             Self.networkServer, #"CountCopy.phrase(record.volumeIds.count, one: appWords("archival.network.picker.caption.one","#),
            (Self.network, #"then: [record.repository ?? ArchivalRepositoryCategory.from(record).displayName]))"#,
             Self.networkServer, #"then: [record.repository ?? ArchivalRepositoryCategory.from(record).displayName], locale: SearchItem.locale)"#),
            (Self.network, #"guard showsOnlySelectedSector, let selectedSector else { return graph } let kept = graph.nodes.filter { $0.category == selectedSector } guard !kept.isEmpty else { return graph }"#,
             Self.networkServer, #"guard showsOnlySelectedSector, let selectedSector else { return graph } let kept = graph.nodes.filter { $0.category == selectedSector } guard !kept.isEmpty else { return graph }"#),
            (Self.network, #"strongestMeasureValue: kept.map(\.measureValue).max() ?? graph.strongestMeasureValue,"#,
             Self.networkServer, #"strongestMeasureValue: kept.map(\.measureValue).max() ?? graph.strongestMeasureValue,"#),
            // What the kit's sentences read of the graph a group's alone is drawn from.
            (Self.network, #"expansion: graph.expansion, expansionNotDrawn: graph.expansionNotDrawn, measure: graph.measure, minimumRelativeStrength: graph.minimumRelativeStrength)"#,
             Self.networkServer, #"expansion: graph.expansion, expansionNotDrawn: graph.expansionNotDrawn, measure: graph.measure, minimumRelativeStrength: graph.minimumRelativeStrength)"#),
            (Self.network, #"(.stateDepartment, 180), (.lotFile, 270), (.presidentialLibrary, 0), (.otherInstitution, 90),"#,
             Self.networkServer, #"(.stateDepartment, 180), (.lotFile, 270), (.presidentialLibrary, 0), (.otherInstitution, 90),"#),
            // The dock's sentences and a group's are the kit's, each of the whole graph whatever the canvas draws.
            (Self.network, #"Text(ArchivalCounts.networkSummary(graph))"#,
             Self.networkServer, #"summary: ArchivalCounts.networkSummary(graph, locale: SearchItem.locale),"#),
            (Self.network, #"private var canLowerThreshold: Bool { minimumStrength > 0.05 }"#,
             Self.networkServer, #"var canLowerThreshold: Bool { ask.threshold > 0.05 }"#),
            (Self.network, #"Text(ArchivalCounts.networkGroup(category, in: graph, canLowerThreshold: canLowerThreshold))"#,
             Self.networkServer, #"detail: ArchivalCounts.networkGroup(category, in: graph, canLowerThreshold: canLowerThreshold, locale: SearchItem.locale),"#),
            (Self.network, #"if !partners.isEmpty { if showsOnlySelectedSector { Text(String(localized: "archival.network.group.rescaled","#,
             Self.networkServer, #"rescaled: !partners.isEmpty && showsOnlySelectedSector ? appWords("archival.network.group.rescaled","#),
            (Self.network, #"private func sectorPartners(_ graph: ArchivalNetworkGraph) -> [ArchivalNetworkNode] { guard let selectedSector else { return [] } return graph.nodes.filter { $0.category == selectedSector } }"#,
             Self.networkServer, #"func sectorPartners(_ graph: ArchivalNetworkGraph) -> [ArchivalNetworkNode] { guard let selectedSector else { return [] } return graph.nodes.filter { $0.category == selectedSector } }"#),
            (Self.network, #"showsOnlySelectedSector ? String(localized: "archival.network.group.showAll", defaultValue: "Show Every Group") : String(localized: "archival.network.group.only", defaultValue: "Show Only This Group")"#,
             Self.networkServer, #"(showsOnlySelectedSector ? appWords("archival.network.group.showAll", "Show Every Group") : appWords("archival.network.group.only", "Show Only This Group"))"#),
            (Self.network, #"if let node = graph.nodes.first(where: { $0.id == selectedNodeId }) { selectedCard(node, in: graph) } else if let selectedSector { groupCard(selectedSector, in: graph) }"#,
             Self.networkServer, #"group: dockNode == nil ? selectedSector.map { groupCard($0, in: graph) } : nil)"#),
            (Self.network, #"detail: ArchivalNetworkBuilder.cardDetail(for: node, in: graph, usage: usage),"#,
             Self.networkServer, #"detail: ArchivalNetworkBuilder.cardDetail(for: node, in: graph, usage: usage, locale: SearchItem.locale),"#),
            (Self.network, #"caption: node.kind == .collection ? node.category.displayName : String(localized: "archival.network.class.caption.v2","#,
             Self.networkServer, #"caption: node.kind == .collection ? node.category.displayName : appWords("archival.network.class.caption.v2","#),
            (Self.network, #"ArchivalCounts.networkNothingToDraw(graph.focus, partners: graph.partnersTotal, isMatched: usage?.hasRow(forCollectionId: graph.focus.id) ?? false)"#,
             Self.networkServer, #"ArchivalCounts.networkNothingToDraw(graph.focus, partners: graph.partnersTotal, isMatched: usage?.hasRow(forCollectionId: graph.focus.id) ?? false, locale: SearchItem.locale)"#),
            (Self.network, #"measure.detail(shared: node.sharedVolumeCount, documents: node.sharedDocumentCount))"#,
             Self.networkServer, #"measure.detail(shared: node.sharedVolumeCount, documents: node.sharedDocumentCount))"#),
            (Self.network, #"kind, node.category.displayName,"#,
             Self.networkServer, #"kind, node.category.displayName,"#),
            (Self.network, #"rowCells: graph.nodes.map(ArchivalNetworkBuilder.exportCells(for:)))"#,
             Self.networkServer, #"rowCells: graph.nodes.map(ArchivalNetworkBuilder.exportCells(for:)))"#),
            (Self.network, #"title: ArchivalAnalyticsExport.networkTitle(graph),"#,
             Self.networkServer, #"title: ArchivalAnalyticsExport.networkTitle(graph),"#),
            // The statement reads the graph, and names the authority's count and day and no count of the device's
            // (FRUS-Explorer#2186); it speaks of this server where it would speak of the device (FRUS-Explorer#2197).
            (Self.network, #"provenance: ArchivalAnalyticsExport.network(graph, counted: CollectionAuthorityStore.seriesCount)))"#,
             Self.networkServer, #"ArchivalAnalyticsExport.network(graph, counted: counted, place: .server, locale: SearchItem.locale)"#),
            (Self.network, #"counted: CollectionAuthorityStore.seriesCount)))"#,
             Self.networkServer, #"view.neighbourhoodProvenance(counted: seriesCount(resources, usage: view.usage))"#),
            (Self.network, #"ArchivalNetworkBuilder.graph(focus: inputs.focus, in: inputs.collections, usage: inputs.usage, measure: inputs.measure, minimumRelativeStrength: inputs.threshold, expansion: inputs.expansion)"#,
             Self.networkServer, #"ArchivalNetworkBuilder.graph(focus: ask.focus, in: collections, usage: usage, measure: measure, minimumRelativeStrength: ask.threshold, expansion: ask.expansion)"#),
            (Self.network, #""\(focus?.id ?? "")|\(measure.rawValue)|\(expansion.rawValue)|\(minimumStrength)""#,
             Self.networkServer, #"let key = ArchivalNetworkKey(focusId: ask.focus.id, measure: measure.rawValue, expansion: ask.expansion.rawValue, threshold: ask.threshold)"#),
            (Self.network, #"let layout = ArchivalNetworkBuilder.layout(graph, in: geometry.size)"#,
             Self.networkServer, #"let layout = ArchivalNetworkBuilder.layout(drawn, in: CGSize(width: CGFloat(ask.width), height: CGFloat(ask.height)), captionSize: Self.estimatedCaptionSize)"#),
            (Self.network, #"graphRegion(drawnGraph(graph))"#,
             Self.networkServer, #"let drawn = drawnGraph(graph)"#),
            (Self.network, #"let drawn = ArchivalNetworkBuilder.drawnLabels(in: graph) for id in ArchivalNetworkBuilder.labelPriority(graph, selectedNodeId: selectedNodeId) {"#,
             Self.networkServer, #"let texts = ArchivalNetworkBuilder.drawnLabels(in: drawn) var sizes: [String: CGSize] = [:] for id in ArchivalNetworkBuilder.labelPriority(drawn, selectedNodeId: selected) {"#),
            (Self.network, #"let requests = ArchivalNetworkBuilder.labelRequests(graph, layout: layout, selectedNodeId: selectedNodeId, sizes: sizes) let placed = GraphNodeLabels.place(requests, avoiding: ArchivalNetworkBuilder.labelObstacles(layout)) if let plate = GraphNodeLabels.plate(for: requests, placed: placed) {"#,
             Self.networkServer, #"let requests = ArchivalNetworkBuilder.labelRequests(drawn, layout: layout, selectedNodeId: selected, sizes: sizes) let placed = GraphNodeLabels.place(requests, avoiding: ArchivalNetworkBuilder.labelObstacles(layout)) let plate = GraphNodeLabels.plate(for: requests, placed: placed)"#),
            (Self.network, #"? text.font(.system(size: 9, weight: .semibold)).foregroundStyle(Color.primary) : text.font(.system(size: 8)).foregroundStyle(Color.secondary)"#,
             Self.networkServer, #"fontSize: id == drawn.focus.id ? 9 : 8)"#),
            (Self.network, #"labelText(drawn[id] ?? "", isFocus: id == graph.focus.id)"#,
             Self.networkServer, #"sizes[id] = Self.estimatedSize(texts[id] ?? "", fontSize: id == drawn.focus.id ? 9 : 8)"#),
            (Self.network, #"let radius = ArchivalNetworkBuilder.drawnRadius(for: node, isSelected: isSelected)"#,
             Self.networkServer, #"radius: Double(ArchivalNetworkBuilder.drawnRadius(for: node, isSelected: false)), selectedRadius: Double(ArchivalNetworkBuilder.drawnRadius(for: node, isSelected: true)),"#),
            (Self.network, #"guard let rect = layout.classHull, graph.expandedUmbrella != nil else { return }"#,
             Self.networkServer, #"classHull: drawn.expandedUmbrella == nil ? nil : layout.classHull.map(Self.rect),"#),
            (Self.network, #"if !built.nodes.contains(where: { $0.id == selectedNodeId }) { selectedNodeId = nil }"#,
             Self.networkServer, #"let selected = drawn.nodes.contains(where: { $0.id == ask.selectedNodeId }) ? ask.selectedNodeId : nil"#),
            (Self.labelTests, #"CGSize(width: CGFloat(label.count) * fontSize * 0.55, height: fontSize * 1.25)"#,
             Self.networkServer, #"CGSize(width: CGFloat(Double(text.count) * fontSize * 0.55), height: CGFloat(fontSize * 1.25))"#),
            (Self.archivalSupport, #"let size = GraphNodeLabelTests.estimatedSize(text, fontSize: captionPointSize) return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))"#,
             Self.networkServer, #"let size = estimatedSize(text, fontSize: Double(ArchivalNetworkBuilder.captionPointSize)) return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))"#),
        ])
    }

    @Test func theFlowsAreTheApps() throws {
        try Self.expect([
            (Self.flows, #"@State private var direction: ArchivalFlowDirection = .outgoing"#,
             Self.flowsServer, #"direction: try query.choice("direction", among: ArchivalFlowDirection.allCases) ?? .outgoing,"#),
            (Self.flows, #"@State private var layer: ArchivalFlowLayer = .betweenPrinted"#,
             Self.flowsServer, #"let layer = try query.choice("layer", among: ArchivalFlowLayer.allCases) ?? .betweenPrinted"#),
            (Self.flows, #"if inputs.layer == .toUnprinted, let external = inputs.external { guard let focus = inputs.focus else { return ArchivalFlowsData.corpusWideExternal(index: external, authority: inputs.authority, entriesById: inputs.entries) } return ArchivalFlowsData.focusedExternal(on: focus, direction: inputs.direction, index: external, authority: inputs.authority, entriesById: inputs.entries) } guard let focus = inputs.focus else { return ArchivalFlowsData.corpusWide(index: inputs.index, authority: inputs.authority) } return ArchivalFlowsData.focused(on: focus, direction: inputs.direction, index: inputs.index, authority: inputs.authority)"#,
             Self.flowsServer, #"if ask.layer == .toUnprinted, let external { guard let focus = ask.focus else { return ArchivalFlowsData.corpusWideExternal(index: external, authority: authority, entriesById: entries) } return ArchivalFlowsData.focusedExternal(on: focus, direction: ask.direction, index: external, authority: authority, entriesById: entries) } guard let focus = ask.focus else { return ArchivalFlowsData.corpusWide(index: index, authority: authority) } return ArchivalFlowsData.focused(on: focus, direction: ask.direction, index: index, authority: authority)"#),
            (Self.view, #"return Dictionary(store.browsableEntries.map { ($0.volumeId, $0) }, uniquingKeysWith: { first, _ in first })"#,
             Self.flowsServer, #"let entries = Dictionary(resources.manifest.map { ($0.volumeId, $0) }, uniquingKeysWith: { first, _ in first })"#),
            (Self.flows, #".task(id: "\(focus?.id ?? "")|\(direction.rawValue)|\(layer.rawValue)")"#,
             Self.flowsServer, #"let key = ArchivalFlowsKey(focusId: ask.focus?.id, direction: ask.direction.rawValue, layer: ask.layer.rawValue)"#),
            (Self.flows, #"if data.focus == nil { corpusWideCard(data) } else if data.endpoints.isEmpty { noFlowsState(data) } else {"#,
             Self.flowsServer, #"if data.focus == nil { answer.corpusWide = .init("#),
            (Self.flows, #"} else if data.endpoints.isEmpty { noFlowsState(data)"#,
             Self.flowsServer, #"} else if data.endpoints.isEmpty { answer.none = noFlowsState"#),
            (Self.flows, #"if let selected = data.endpoints.first(where: { $0.id == selectedEndpointId }), !selected.isRemainder {"#,
             Self.flowsServer, #"if let selected = data.endpoints.first(where: { $0.id == ask.selectedEndpointId }), !selected.isRemainder {"#),
            (Self.flows, #"ForEach(Array(data.allEndpoints.dropFirst(ArchivalFlowsData.endpointCap))) { endpoint in"#,
             Self.flowsServer, #"remainder: Array(data.allEndpoints.dropFirst(ArchivalFlowsData.endpointCap)).map(endpoint))"#),
            // A flow's sentence and share are the kit's, and so is what a diagram's caption counts.
            (Self.flows, #"Text(ArchivalFlowsCopy.card(endpoint.count, of: data.totalReferences, layer: data.layer, direction: direction))"#,
             Self.flowsServer, #"detail: ArchivalFlowsCopy.card(endpoint.count, of: data.totalReferences, layer: data.layer, direction: direction, locale: SearchItem.locale),"#),
            (Self.flows, #"ArchivalFlowsCopy.caption(data, direction: direction)"#,
             Self.flowsServer, #"ArchivalFlowsCopy.caption(data, direction: direction, locale: SearchItem.locale)"#),
            (Self.flows, #"direction == .outgoing ? (data.focus?.name ?? "") : endpoint.label, direction == .outgoing ? endpoint.label : (data.focus?.name ?? "")))"#,
             Self.flowsServer, #"direction == .outgoing ? (data.focus?.name ?? "") : endpoint.label, direction == .outgoing ? endpoint.label : (data.focus?.name ?? "")),"#),
            (Self.flows, #"if let record = authority.record(id: endpoint.id) {"#,
             Self.flowsServer, #"collectionId: authority.record(id: endpoint.id)?.id,"#),
            (Self.flows, #"if let facts = data.externalFacts { unprintedCaveats(data, facts: facts) } else { printedCaveats(data) }"#,
             Self.flowsServer, #"if let facts = data.externalFacts {"#),
            (Self.flows, #"Text(ArchivalFlowsCopy.unprintedScope(facts, volumesScanned: data.volumesScanned))"#,
             Self.flowsServer, #"ArchivalFlowsCopy.unprintedScope(facts, volumesScanned: data.volumesScanned, locale: SearchItem.locale),"#),
            (Self.flows, #"facts.inheritedShare.formatted(.percent.precision(.fractionLength(1)))))"#,
             Self.flowsServer, #"facts.inheritedShare.formatted(.percent.precision(.fractionLength(1)).locale(SearchItem.locale))),"#),
            (Self.flows, #"data.footnoteShare.formatted(.percent.precision(.fractionLength(1)))))"#,
             Self.flowsServer, #"data.footnoteShare.formatted(.percent.precision(.fractionLength(1)).locale(SearchItem.locale))),"#),
            // The volumes the printed layer's diagrams draw from, where the data counts them, and not all that have a
            // cross-reference; then the central-file classes' references, over their pairs.
            (Self.flows, #"if let volumes = data.volumesBetweenCollections { Text(CountCopy.phrase(volumes, one: String(localized: "archival.flows.caveats.body.v4.one","#,
             Self.flowsServer, #"lines.append(CountCopy.phrase(volumes, one: appWords("archival.flows.caveats.body.v4.one","#),
            (Self.flows, #"if let volumes = data.volumesBetweenCollections {"#,
             Self.flowsServer, #"if let volumes = data.volumesBetweenCollections {"#),
            (Self.flows, #"then: [Self.seriesVolumes(data.volumesScanned), CountCopy.phrase(data.classBetweenReferences, one: String(localized: "archival.flows.caveats.classes.one","#,
             Self.flowsServer, #"let classes = CountCopy.phrase(data.classBetweenReferences, one: appWords("archival.flows.caveats.classes.one","#),
            (Self.flows, #"then: [Self.seriesVolumes(data.volumesScanned), CountCopy.phrase(data.classBetweenReferences,"#,
             Self.flowsServer, #"then: [Self.seriesVolumes(data.volumesScanned), classes], locale: SearchItem.locale))"#),
            (Self.flows, #"then: [CountCopy.phrase(data.classBetweenPairs, one: String(localized: "archival.flows.caveats.classes.pairs.one","#,
             Self.flowsServer, #"let pairs = CountCopy.phrase(data.classBetweenPairs, one: appWords("archival.flows.caveats.classes.pairs.one","#),
            // With nothing to draw, which way nothing runs, in the words of the layer, and the collection's name without the
            // mark it ends in, which would meet the sentence's.
            (Self.flows, #"Self.noFlowsSentence(layer: data.layer, direction: direction, focus: data.focus?.name ?? "")"#,
             Self.flowsServer, #"Self.noFlowsSentence(layer: data.layer, direction: direction, focus: data.focus?.name ?? "")"#),
            (Self.flows, #"let name = CollectionNameMarks.inSentence(focus), last = CollectionNameMarks.inSentence(focus, endsSentence: true) switch (layer, direction) {"#,
             Self.flowsServer, #"let name = CollectionNameMarks.inSentence(focus), last = CollectionNameMarks.inSentence(focus, endsSentence: true) switch (layer, direction) {"#),
            (Self.flows, #"Text(CountCopy.phrase(data.totalReferences, one: String(localized: "archival.flows.focusBlock.one","#,
             Self.flowsServer, #"focusTotal: CountCopy.phrase(data.totalReferences, one: appWords("archival.flows.focusBlock.one","#),
            (Self.flows, #"if layer == .toUnprinted, let external = externalIndex { candidates = ArchivalFlowsData.externalFocusCandidates(index: external, authority: authority) } else { candidates = ArchivalFlowsData.focusCandidates(index: index, authority: authority) }"#,
             Self.flowsServer, #"if layer == .toUnprinted, let external { candidates = ArchivalFlowsData.externalFocusCandidates(index: external, authority: authority) } else { candidates = ArchivalFlowsData.focusCandidates(index: index, authority: authority) }"#),
            (Self.flows, #".filter { query.isEmpty || $0.record.name.lowercased().contains(query) || ($0.record.repository?.lowercased().contains(query) ?? false) } .map { $0 } }"#,
             Self.flowsServer, #".filter { query.isEmpty || $0.record.name.lowercased().contains(query) || ($0.record.repository?.lowercased().contains(query) ?? false) } .map { $0 } }"#),
            // The list shows the first two hundred the search finds, and says so where it finds more.
            (Self.flows, #"private static let pickerCap = 200"#,
             Self.flowsServer, #"static let pickerCap = 200"#),
            (Self.flows, #"let candidates = pickerCandidates List { ForEach(candidates.prefix(Self.pickerCap), id: \.record.id) { candidate in"#,
             Self.flowsServer, #"candidates: candidates.prefix(ArchivalFlowsView.pickerCap).map {"#),
            (Self.flows, #"if candidates.count > Self.pickerCap { Text(String(localized: "archival.flows.picker.stops","#,
             Self.flowsServer, #"stops: candidates.count > ArchivalFlowsView.pickerCap ? appWords("archival.flows.picker.stops","#),
            (Self.flows, #"Text(CountCopy.phrase(candidate.references, one: String(localized: "archival.flows.picker.caption.one","#,
             Self.flowsServer, #"CountCopy.phrase(candidate.references, one: appWords("archival.flows.picker.caption.one","#),
            (Self.flows, #"then: [candidate.record.repository ?? ArchivalRepositoryCategory.from(candidate.record).displayName]))"#,
             Self.flowsServer, #"then: [candidate.record.repository ?? ArchivalRepositoryCategory.from(candidate.record).displayName], locale: SearchItem.locale)"#),
            (Self.flows, #"rows = data.allEndpoints.map { [$0.label, $0.category.displayName, "\($0.count)"] }"#,
             Self.flowsServer, #"rows = data.allEndpoints.map { [$0.label, $0.category.displayName, "\($0.count)"] }"#),
            (Self.flows, #"rows = data.topPairs.map { [$0.source.label, $0.target.label, "\($0.source.count)"] }"#,
             Self.flowsServer, #"rows = data.topPairs.map { [$0.source.label, $0.target.label, "\($0.source.count)"] }"#),
            (Self.flows, #"focus.name, direction.title)"#,
             Self.flowsServer, #"focus.name, direction.title)"#),
            (Self.flows, #"axis = ArchivalAnalyticsExport.collectionAxis"#,
             Self.flowsServer, #"axis = ArchivalAnalyticsExport.collectionAxis"#),
            // The statement names the count and the day of the layer's own file, which the kit reads from the flows
            // (`ArchivalFlowsData.seriesCount`), and no count of the device's (FRUS-Explorer#2186); it speaks of this server
            // where it would speak of the device (FRUS-Explorer#2197).
            (Self.flows, #"provenance: ArchivalAnalyticsExport.flows(title: title, axisLabel: axis, data: data)))"#,
             Self.flowsServer, #"ArchivalAnalyticsExport.flows(title: title, axisLabel: axis, data: data, place: .server, locale: SearchItem.locale))"#),
            (Self.flows, #".accessibilityLabel(CountCopy.phrase(pair.source.count, one: String(localized: "archival.flows.top.a11y.one","#,
             Self.flowsServer, #"accessibilityLabel: CountCopy.phrase(pair.source.count, one: appWords("archival.flows.top.a11y.one","#),
            (Self.flows, #"then: [pair.source.label, pair.target.label]))"#,
             Self.flowsServer, #"then: [pair.source.label, pair.target.label], locale: SearchItem.locale))"#),
        ])
    }

    @Test func theDashboardsAreTheApps() throws {
        try Self.expect([
            (Self.production, #"private static let defaultEnd = SeriesChartKind.productionCeilingYear"#,
             Self.seriesServer, #"case .production, .administrations: SeriesChartKind.productionCeilingYear"#),
            (Self.geography, #"private static let defaultEnd = SeriesChartKind.coverageCeilingYear"#,
             Self.seriesServer, #"case .geography, .sourcing: SeriesChartKind.coverageCeilingYear"#),
            (Self.sourcing, #"private static let defaultEnd = SeriesChartKind.coverageCeilingYear"#,
             Self.seriesServer, #"case .geography, .sourcing: SeriesChartKind.coverageCeilingYear"#),
            (Self.administrations, #"private static let defaultEnd = SeriesChartKind.productionCeilingYear"#,
             Self.seriesServer, #"static let defaultEnd = SeriesChartKind.productionCeilingYear"#),
            (Self.production, #"@State private var yearStart = SeriesChartKind.floorYear"#,
             Self.seriesServer, #"let start = try query.integer("from", in: CorpusAnalyticsRoutes.earliestYear...end, default: SeriesChartKind.floorYear)"#),
            (Self.production, #"yearStart != SeriesChartKind.floorYear || yearEnd != Self.defaultEnd"#,
             Self.seriesServer, #"isCustomRange: ask.start != SeriesChartKind.floorYear || ask.end != end)"#),
            (Self.production, #"SeriesProductionData(entries: scope.filter(entries))"#,
             Self.seriesServer, #"SeriesProductionData(entries: scope.filter(resources.manifest))"#),
            (Self.production, #"let domain = effectiveDomain(userStart: yearStart, userEnd: yearEnd, kind: .production)"#,
             Self.seriesServer, #"effectiveDomain(userStart: ask.start, userEnd: ask.end, kind: .production)"#),
            (Self.production, #"let points = data.lagPoints(in: domain) let targetSteps = PublicationLagTarget.stepPoints(in: domain)"#,
             Self.seriesServer, #"PublicationLagTarget.stepPoints(in: domain)"#),
            (Self.production, #"let buckets = data.volumesPerPrintYearByEra(in: domain)"#,
             Self.seriesServer, #"let buckets = data.volumesPerPrintYearByEra(in: domain)"#),
            (Self.production, #"let points = data.cumulativeByPrintYear(in: domain)"#,
             Self.seriesServer, #"let cumulative = data.cumulativeByPrintYear(in: domain)"#),
            (Self.production, #"inspector: ChartInspectorAdapters.lagTable(points),"#,
             Self.seriesServer, #"ChartInspectorAdapters.lagTable(points)"#),
            (Self.production, #"inspector: ChartInspectorAdapters.perYearTable(buckets),"#,
             Self.seriesServer, #"ChartInspectorAdapters.perYearTable(buckets)"#),
            (Self.production, #"inspector: ChartInspectorAdapters.cumulativeTable(points),"#,
             Self.seriesServer, #"ChartInspectorAdapters.cumulativeTable(cumulative)"#),
            // The corpus line claims the whole series only with the reader's day of the listing's last read, and names
            // the volumes the figures count otherwise (FRUS-Explorer#2186).
            // Each chart's figure, whose short plate the statement prints (FRUS-Explorer#2201, decision 633).
            (Self.production, #"scopeLabel: scope.label, yearRange: yearStart...yearEnd, catalog: seriesCatalog, figure: .lag),"#,
             Self.seriesServer, #"scopeLabel: ask.scope.label, yearRange: ask.start...ask.end, catalog: resources.seriesCatalog, figure: figure, place: .server, locale: SearchItem.locale, timeZone: timeZone)"#),
            (Self.production, #"catalog: seriesCatalog, figure: .perYear),"#, Self.seriesServer, #"figure: .perYear, timeZone: timeZone)"#),
            (Self.production, #"catalog: seriesCatalog, figure: .cumulative),"#, Self.seriesServer, #"figure: .cumulative, timeZone: timeZone)"#),
            (Self.production, #"AnalyticsProvenance.SeriesCatalog(offeredVolumeIds: Set(entries.map(\.volumeId)), listing: appState?.seriesListing)"#,
             Self.resourcesServer, #"AnalyticsProvenance.SeriesCatalog(offeredVolumeIds: Set(manifest.map(\.volumeId)), listing: listing.read()?.listing)"#),
            (Self.production, #".chartForegroundStyleScale(domain: CoverageEra.ordered.map(\.label))"#,
             Self.seriesServer, #"let eras = CoverageEra.ordered.map(\.label)"#),
            // The running total's caption counts a scope's volumes in a scope, and the caveat the catalog's whatever the scope.
            (Self.production, #"caption: SeriesAnalyticsCopy.cumulativeCaption(data.total, isScoped: scope.isNarrowed),"#,
             Self.seriesServer, #"caption: SeriesAnalyticsCopy.cumulativeCaption(data.total, isScoped: ask.scope.isNarrowed),"#),
            (Self.seriesCopy, #"isScoped ? CountCopy.phrase(volumes, one: String(localized: "series.chart.cumulative.caption.scoped.one","#,
             Self.seriesServer, #"isScoped ? CountCopy.phrase(volumes, one: appWords("series.chart.cumulative.caption.scoped.one","#),
            (Self.production, #"Text(CountCopy.phrase(entries.count, one: String(localized: "series.caveats.body.v2.one","#,
             Self.seriesServer, #"lines.append(CountCopy.phrase(entries.count, one: appWords("series.caveats.body.v2.one","#),
            (Self.production, #"if entries.isEmpty { emptyState"#,
             Self.seriesServer, #"empty: entries.isEmpty"#),
            (Self.production, #"if let label = scope.label { Text(SeriesAnalyticsCopy.scopeLine(label))"#,
             Self.seriesServer, #"if let label = ask.scope.label { lines.append(SeriesAnalyticsCopy.scopeLine(label)) }"#),
            // A name's own period or comma goes inside its closing mark, by the rule the kit's plates have.
            (Self.seriesCopy, #"static func scopeLine(_ name: String) -> String { SemanticMapPlateScope.insideQuotes(String(format: String(localized: "series.caveats.scope %@","#,
             Self.seriesServer, #"static func scopeLine(_ name: String) -> String { SemanticMapPlateScope.insideQuotes(String(format: appWords("series.caveats.scope %@","#),
            (Self.geography, #"SeriesGeographyData(entries: scope.filter(entries), placeRegions: placeRegions)"#,
             Self.seriesServer, #"SeriesGeographyData(entries: scope.filter(resources.manifest), placeRegions: resources.bundledAnalytics.placeRegions(in: resources.directory))"#),
            (Self.geography, #"for tag in store.allTags(inCategory: .places) { map[tag.slug] = GeographicRegion.from(subcategory: tag.subcategory) }"#,
             Self.bundleServer, #"map[tag.slug] = GeographicRegion.from(subcategory: tag.subcategory)"#),
            (Self.tags, #"let category = TagCategory(rawValue: entry.category) ?? .topics"#,
             Self.bundleServer, #"(TagCategory(rawValue: tag.category) ?? .topics) == .places"#),
            (Self.geography, #"appState?.volumeLevelTagStore.resolve(slug: slug)?.displayName ?? slug"#,
             Self.bundleServer, #"tags(in: directory)[slug]?.displayName ?? slug"#),
            (Self.geography, #"let domain = effectiveDomain(userStart: yearStart, userEnd: yearEnd, kind: .coverage)"#,
             Self.seriesServer, #"effectiveDomain(userStart: ask.start, userEnd: ask.end, kind: .coverage)"#),
            (Self.geography, #"let shares = data.regionShareByDecade(in: domain)"#,
             Self.seriesServer, #"let shares = data.regionShareByDecade(in: domain)"#),
            (Self.geography, #"inspector: ChartInspectorAdapters.regionTotalsTable(data.regionTotals),"#,
             Self.seriesServer, #"ChartInspectorAdapters.regionTotalsTable(data.regionTotals)"#),
            (Self.geography, #"ChartInspectorAdapters.topCountriesTable(data.topCountries, displayName: { displayName(forSlug: $0) })"#,
             Self.seriesServer, #"ChartInspectorAdapters.topCountriesTable(data.topCountries, displayName: { displayName(forSlug: $0) })"#),
            (Self.geography, #"scopeLabel: scope.label, yearRange: yearStart...yearEnd, catalog: seriesCatalog, figure: .regionTrend, lastDecade: lastDecade, decadesAreCut: decades.holdYearsOutside),"#,
             Self.seriesServer, #"years: true, figure: .regionTrend, lastDecade: lastDecade, decadesAreCut: decades.holdYearsOutside, timeZone: timeZone))"#),
            (Self.geography, #"catalog: seriesCatalog, figure: .regionTrend, lastDecade: lastDecade, decadesAreCut: decades.holdYearsOutside),"#,
             Self.seriesServer, #"scopeLabel: ask.scope.label, yearRange: years ? ask.start...ask.end : nil, catalog: resources.seriesCatalog, figure: figure, place: .server, lastDecade: lastDecade, decadesAreCut: decadesAreCut, locale: SearchItem.locale, timeZone: timeZone)"#),
            // Each chart by decade draws every decade the years chosen touch, whole, and says under it where a decade holds
            // years outside them, and how few volumes its last one has (1.1.1's row L176).
            (Self.geography, #"let lastDecade = data.lastDecade(in: domain), decades = SeriesDecades(shares.map(\.decade), for: domain)"#,
             Self.seriesServer, #"let shares = data.regionShareByDecade(in: domain) let lastDecade = data.lastDecade(in: domain), decades = SeriesDecades(shares.map(\.decade), for: domain)"#),
            (Self.geography, #"notes: [decades.holdYearsOutside ? PersonAnalyticsCopy.wholeDecadesNote(outside: domain) : nil, lastDecade?.note(isScoped: scope.isNarrowed)].compactMap { $0 }, inspector: ChartInspectorAdapters.regionTrendTable(shares),"#,
             Self.seriesServer, #"notes: [decades.holdYearsOutside ? SeriesAnalyticsCopy.wholeDecadesNote(outside: domain) : nil, lastDecade?.note(isScoped: ask.scope.isNarrowed, locale: SearchItem.locale)].compactMap { $0 }, xLabel: appWords("series.geography.trend.x", "Coverage decade"),"#),
            (Self.personCopy, #"static func wholeDecadesNote(outside years: ClosedRange<Int>) -> String { String(format: String(localized: "personAnalytics.wholeDecades","#,
             Self.seriesServer, #"static func wholeDecadesNote(outside years: ClosedRange<Int>) -> String { String(format: appWords("personAnalytics.wholeDecades","#),
            (Self.geography, #"ForEach(SeriesGeographyData.stacked(shares)) { point in"#,
             Self.seriesServer, #"marks: SeriesGeographyData.stacked(shares).map {"#),
            (Self.geography, #".chartXScale(domain: decades.axis)"#,
             Self.seriesServer, #"domain: [decades.axis.lowerBound, decades.axis.upperBound], onlyDecade: decades.isOne ? decades.drawn.first : nil, series: regions),"#),
            (Self.geography, #"scopeLabel: scope.label, yearRange: nil, catalog: seriesCatalog, figure: .regionTotals),"#,
             Self.seriesServer, #"years: false, figure: .regionTotals, timeZone: timeZone)"#),
            (Self.geography, #"scopeLabel: scope.label, yearRange: nil, catalog: seriesCatalog, figure: .topCountries),"#,
             Self.seriesServer, #"years: false, figure: .topCountries, timeZone: timeZone)"#),
            (Self.geography, #"AnalyticsProvenance.SeriesCatalog(offeredVolumeIds: Set(entries.map(\.volumeId)), listing: appState?.seriesListing)"#,
             Self.resourcesServer, #"AnalyticsProvenance.SeriesCatalog(offeredVolumeIds: Set(manifest.map(\.volumeId)), listing: listing.read()?.listing)"#),
            (Self.geography, #"if entries.isEmpty || placeRegions.isEmpty {"#,
             Self.seriesServer, #"let empty = entries.isEmpty || resources.bundledAnalytics.placeRegions(in: resources.directory).isEmpty"#),
            // The caveat's counts are the catalog's, whatever the scope.
            (Self.geography, #"let catalog = scope.isNarrowed ? SeriesGeographyData(entries: entries, placeRegions: placeRegions) : data"#,
             Self.seriesServer, #".answer(catalog: geography(.whole, resources: resources))"#),
            (Self.geography, #"Text(CountCopy.phrase(catalog.volumesWithAnyRegion, one: String(localized: "series.geography.caveats.body.v2.one","#,
             Self.seriesServer, #"lines.append(CountCopy.phrase(catalog.volumesWithAnyRegion, one: appWords("series.geography.caveats.body.v2.one","#),
            (Self.geography, #"then: [CountCopy.phrase(catalog.totalVolumes, one: String(localized: "series.geography.caveats.volumes.one","#,
             Self.seriesServer, #"then: [CountCopy.phrase(catalog.totalVolumes, one: appWords("series.geography.caveats.volumes.one","#),
            (Self.geography, #"if let label = scope.label { Text(SeriesAnalyticsCopy.scopeLine(label))"#,
             Self.seriesServer, #"if let label = ask.scope.label { lines.append(SeriesAnalyticsCopy.scopeLine(label)) } lines.append(CountCopy.phrase(catalog.volumesWithAnyRegion,"#),
            (Self.geography, #".chartForegroundStyleScale(domain: GeographicRegion.ordered.map(\.displayName))"#,
             Self.seriesServer, #"let regions = GeographicRegion.ordered.map(\.displayName)"#),
            (Self.sourcing, #"SourceProvenanceData(index: appState?.sourceProvenanceStore.index, scopeVolumeIds: scope.volumeIds)"#,
             Self.seriesServer, #"SourceProvenanceData(index: resources.bundledAnalytics.sourceProvenance.value(in: resources.directory), scopeVolumeIds: scope.volumeIds)"#),
            (Self.sourcing, #"if data.supportsVolumeScope {"#,
             Self.seriesServer, #"supportsScope: data.supportsVolumeScope,"#),
            (Self.sourcing, #"} else if hiddenCategories.count < SourceProvenanceCategory.ordered.count - 1 {"#,
             Self.seriesServer, #"guard categories.count < SourceProvenanceCategory.ordered.count else {"#),
            (Self.sourcing, #"!hiddenCategories.contains(category) && hiddenCategories.count == SourceProvenanceCategory.ordered.count - 1"#,
             Self.seriesServer, #"!hiddenCategories.contains(category) && hiddenCategories.count == SourceProvenanceCategory.ordered.count - 1"#),
            (Self.sourcing, #"Int64(SourceProvenanceCategory.ordered.count - hiddenCategories.count)))"#,
             Self.seriesServer, #"let shown = Int64(SourceProvenanceCategory.ordered.count - hiddenCategories.count)"#),
            // The corpus line names the file's own count and day, once, where an Artifact line named its day again
            // (FRUS-Explorer#2186), and the hidden categories are listed in the server's US English (#1973).
            (Self.sourcing, #"counted: data.seriesCount, noteCount: data.totalSourceNotes, hiddenCategories: hiddenCategories.map(\.displayName), figure: figure, lastDecade: lastDecade, decadesAreCut: decadesAreCut)"#,
             Self.seriesServer, #"counted: data.seriesCount, noteCount: data.totalSourceNotes, hiddenCategories: hiddenCategories.map(\.displayName), figure: figure, place: .server, lastDecade: lastDecade, decadesAreCut: decadesAreCut, locale: SearchItem.locale)"#),
            (Self.sourcing, #"let shares = data.shareByDecade(in: domain, excluding: hiddenCategories)"#,
             Self.seriesServer, #"let shares = data.shareByDecade(in: domain, excluding: hiddenCategories)"#),
            (Self.sourcing, #"yearRange: domain.lowerBound...domain.upperBound, figure: .provenanceTrend, lastDecade: lastDecade, decadesAreCut: decades.holdYearsOutside),"#,
             Self.seriesServer, #"yearRange: domain.lowerBound...domain.upperBound, figure: .provenanceTrend, lastDecade: lastDecade, decadesAreCut: decades.holdYearsOutside))"#),
            (Self.sourcing, #"let shares = data.shareByDecade(in: domain, excluding: hiddenCategories) let lastDecade = data.lastDecade(in: domain), decades = SeriesDecades(shares.map(\.decade), for: domain)"#,
             Self.seriesServer, #"let shares = data.shareByDecade(in: domain, excluding: hiddenCategories) let lastDecade = data.lastDecade(in: domain), decades = SeriesDecades(shares.map(\.decade), for: domain)"#),
            (Self.sourcing, #"notes: [decades.holdYearsOutside ? PersonAnalyticsCopy.wholeDecadesNote(outside: domain) : nil, lastDecade?.note(isScoped: scope.isNarrowed)].compactMap { $0 }, inspector: ChartInspectorAdapters.provenanceMixTable(shares),"#,
             Self.seriesServer, #"notes: [decades.holdYearsOutside ? SeriesAnalyticsCopy.wholeDecadesNote(outside: domain) : nil, lastDecade?.note(isScoped: ask.scope.isNarrowed, locale: SearchItem.locale)].compactMap { $0 }, xLabel: appWords("series.provenance.trend.x", "Coverage decade"),"#),
            (Self.sourcing, #".chartXScale(domain: decades.axis)"#,
             Self.seriesServer, #"domain: [decades.axis.lowerBound, decades.axis.upperBound], onlyDecade: decades.isOne ? decades.drawn.first : nil, series: categories),"#),
            // The name under a kind's bar, the short one where there is one.
            (Self.sourcing, #"String(localized: "series.provenance.composition.x", defaultValue: "Provenance"), item.category.shortName"#,
             Self.seriesServer, #"marks: composition.map { .init(x: $0.category.shortName, y: Double($0.noteCount), series: $0.category.displayName) },"#),
            (Self.sourcing, #"yearRange: nil, figure: .composition),"#, Self.seriesServer, #"yearRange: nil, figure: .composition))"#),
            (Self.sourcing, #"yearRange: domain.lowerBound...domain.upperBound, figure: .density, decadesAreCut: decades.holdYearsOutside),"#,
             Self.seriesServer, #"yearRange: domain.lowerBound...domain.upperBound, figure: .density, decadesAreCut: decades.holdYearsOutside))"#),
            (Self.sourcing, #"let density = data.notesByDecade(in: domain) let decades = SeriesDecades(density.map(\.decade), for: domain)"#,
             Self.seriesServer, #"let density = data.notesByDecade(in: domain) let decades = SeriesDecades(density.map(\.decade), for: domain)"#),
            (Self.sourcing, #"notes: decades.holdYearsOutside ? [PersonAnalyticsCopy.wholeDecadesNote(outside: domain)] : [],"#,
             Self.seriesServer, #"notes: densityDecades.holdYearsOutside ? [SeriesAnalyticsCopy.wholeDecadesNote(outside: domain)] : [],"#),
            (Self.sourcing, #".chartXScale(domain: decades.barAxis)"#,
             Self.seriesServer, #"domain: [densityDecades.barAxis.lowerBound, densityDecades.barAxis.upperBound], onlyDecade: densityDecades.isOne ? densityDecades.drawn.first : nil, series: []),"#),
            (Self.sourcing, #"let composition = data.overallComposition(excluding: hiddenCategories)"#,
             Self.seriesServer, #"let composition = data.overallComposition(excluding: hiddenCategories)"#),
            (Self.sourcing, #"let density = data.notesByDecade(in: domain)"#,
             Self.seriesServer, #"let density = data.notesByDecade(in: domain)"#),
            // Data the server can't read is one thing, and a scope whose volumes print no source notes another, which keeps its menu.
            (Self.sourcing, #"!(appState?.sourceProvenanceStore.index?.byDecade.isEmpty ?? true)"#,
             Self.seriesServer, #"!(resources.bundledAnalytics.sourceProvenance.value(in: resources.directory)?.byDecade.isEmpty ?? true)"#),
            (Self.sourcing, #"if !indexHasData { emptyState"#,
             Self.seriesServer, #"empty: !indexHasData"#),
            (Self.sourcing, #"if data.shareByDecade.isEmpty { noNotesInScope } else { categoryFilterBar mixOverTimeChart compositionChart densityChart"#,
             Self.seriesServer, #"scopeEmpty: indexHasData && data.shareByDecade.isEmpty"#),
            (Self.sourcing, #"Text(String(localized: "series.provenance.caveats.filtered.v2","#,
             Self.seriesServer, #"if !hiddenCategories.isEmpty { lines.append(appWords("series.provenance.caveats.filtered.v2","#),
            (Self.sourcing, #"Text(CountCopy.phrase(entries.count, one: String(localized: "series.provenance.caveats.body.v3.one","#,
             Self.seriesServer, #"lines.append(CountCopy.phrase(entries.count, one: appWords("series.provenance.caveats.body.v3.one","#),
            (Self.sourcing, #"then: [data.volumesCovered.formatted()]))"#,
             Self.seriesServer, #"then: [grouped(data.volumesCovered)], locale: SearchItem.locale))"#),
            (Self.top, #"private static let rowLimit = ArchivalCollectionsData.rowCap"#,
             Self.seriesServer, #"static let rowLimit = ArchivalCollectionsData.rowCap"#),
            (Self.top, #"ArchivalEraBand.bands(overlapping: yearStart, through: yearEnd)"#,
             Self.seriesServer, #"ArchivalEraBand.bands(overlapping: ask.start, through: ask.end)"#),
            (Self.top, #"(data?.supportsDocumentWeight ?? true) ? .documents : .volumes"#,
             Self.seriesServer, #"data.supportsDocumentWeight ? .documents : .volumes"#),
            (Self.top, #"data.ranking(bands: bands, lens: .namedCollections, weight: weight, hidingUmbrella: true, limit: Self.rowLimit)"#,
             Self.seriesServer, #"data.ranking(bands: bands, lens: .namedCollections, weight: weight, hidingUmbrella: true, limit: Self.rowLimit)"#),
            (Self.top, #"let coverage = ArchivalVolumeCoverage.map(from: entries, limitedTo: scope.volumeIds)"#,
             Self.archivalServer, #"let coverage = ArchivalVolumeCoverage.map(from: resources.manifest, limitedTo: key.set)"#),
            (Self.top, #"let maximum = max(ranking.rows.first?.value ?? 1, 1)"#,
             Self.seriesServer, #"let maximum = max(ranking.rows.first?.value ?? 1, 1)"#),
            (Self.top, #"min(1, max(0, Double(row.value) / Double(maximum)))"#,
             Self.seriesServer, #"min(1, max(0, Double(row.value) / Double(maximum)))"#),
            // The sentences under the list, and the volumes they name: the eras only where the reader has narrowed to some.
            (Self.top, #"TopCollectionsCopy.howMany(ranking, share: ranking.shownShare(weight: weight), of: volumes(in: ranking))"#,
             Self.seriesServer, #"TopCollectionsCopy.howMany(ranking, share: ranking.shownShare(weight: weight), of: volumes(in: ranking))"#),
            (Self.top, #"TopCollectionsCopy.Volumes(count: ranking.bandVolumeCount, eras: bands.count == ArchivalEraBand.all.count ? [] : bands, isScoped: scope.isNarrowed)"#,
             Self.seriesServer, #"TopCollectionsCopy.Volumes(count: ranking.bandVolumeCount, eras: bands.count == ArchivalEraBand.all.count ? [] : bands, isScoped: ask.scope.isNarrowed)"#),
            (Self.top, #"if let centralFiles = TopCollectionsCopy.centralFiles(ranking, weight: weight) {"#,
             Self.seriesServer, #"if let centralFiles = TopCollectionsCopy.centralFiles(ranking, weight: weight) { footnotes.append(centralFiles) }"#),
            (Self.top, #"Text(TopCollectionsCopy.method)"#,
             Self.seriesServer, #"card.method = TopCollectionsCopy.method"#),
            (Self.seriesCopy, #"var isWholeSeries: Bool { eras.isEmpty && !isScoped }"#,
             Self.seriesServer, #"var isWholeSeries: Bool { eras.isEmpty && !isScoped }"#),
            (Self.seriesCopy, #"guard let first = eras.first, let last = eras.last else { return nil } guard eras.count > 1 else { return first.inSentence } return first.index == 0"#,
             Self.seriesServer, #"guard let first = eras.first, let last = eras.last else { return nil } guard eras.count > 1 else { return first.inSentence } return first.index == 0"#),
            (Self.seriesCopy, #": "\(first.startYear)–\(last.endYear)""#,
             Self.seriesServer, #": "\(first.startYear)–\(last.endYear)""#),
            (Self.seriesCopy, #"let (shown, all) = (ranking.rows.count, ranking.unitsReached) let list = if shown < all {"#,
             Self.seriesServer, #"let (shown, all) = (ranking.rows.count, ranking.unitsReached) let list = if shown < all {"#),
            (Self.seriesCopy, #"guard let share else { return list } let whose = volumes.isWholeSeries"#,
             Self.seriesServer, #"guard let share else { return list } let whose = volumes.isWholeSeries"#),
            (Self.seriesCopy, #": volumes.count == 1 ? String(localized: "series.provenance.topCollections.whose.volume","#,
             Self.seriesServer, #": volumes.count == 1 ? appWords("series.provenance.topCollections.whose.volume","#),
            (Self.seriesCopy, #"let format = shown == 1 ? String(localized: "series.provenance.topCollections.share.one %@ %@","#,
             Self.seriesServer, #"let format = shown == 1 ? appWords("series.provenance.topCollections.share.one %@ %@","#),
            (Self.seriesCopy, #"return list + " " + String(format: format, ArchivalCounts.shareText(share, locale: locale), whose)"#,
             Self.seriesServer, #"return list + " " + String(format: format, ArchivalCounts.shareText(share, locale: SearchItem.locale), whose)"#),
            (Self.seriesCopy, #"let single = volumes.count == 1 guard let years = volumes.years else { guard volumes.isScoped else { return String(localized: "series.provenance.topCollections.of.series","#,
             Self.seriesServer, #"let single = volumes.count == 1 guard let years = volumes.years else { guard volumes.isScoped else { return appWords("series.provenance.topCollections.of.series","#),
            (Self.seriesCopy, #"let format = switch (volumes.isScoped, single) { case (false, false): String(localized: "series.provenance.topCollections.of.eras.many %@","#,
             Self.seriesServer, #"let format = switch (volumes.isScoped, single) { case (false, false): appWords("series.provenance.topCollections.of.eras.many %@","#),
            (Self.seriesCopy, #"case (true, true): String(localized: "series.provenance.topCollections.of.scopeEras.one %@","#,
             Self.seriesServer, #"case (true, true): appWords("series.provenance.topCollections.of.scopeEras.one %@","#),
            (Self.seriesCopy, #"guard let hidden = ranking.hiddenUmbrellaValue, let largest = ranking.rows.first?.value else { return nil } return ArchivalCounts.umbrellaLeftOut(hidden, weight: weight, flattensScale: false, locale: locale) + " ""#,
             Self.seriesServer, #"guard let hidden = ranking.hiddenUmbrellaValue, let largest = ranking.rows.first?.value else { return nil } return ArchivalCounts.umbrellaLeftOut(hidden, weight: weight, flattensScale: false, locale: SearchItem.locale) + " ""#),
            (Self.top, #"if bands.isEmpty {"#,
             Self.seriesServer, #"guard !bands.isEmpty else {"#),
            (Self.top, #"if ranking.rows.isEmpty { emptyState"#,
             Self.seriesServer, #"guard !ranking.rows.isEmpty else {"#),
            (Self.top, #"let opens = onOpenCollection != nil && data?.record(forId: row.id) != nil"#,
             Self.seriesServer, #"opens: data.record(forId: $0.id) != nil)"#),
            (Self.administrations, #"data.profiles.filter { profile in guard let termStart = Int(profile.start.prefix(4)) else { return true } let termEnd = profile.end.flatMap { Int($0.prefix(4)) } ?? Self.defaultEnd return termStart <= yearEnd && termEnd >= yearStart }"#,
             Self.seriesServer, #"data.profiles.filter { profile in guard let termStart = Int(profile.start.prefix(4)) else { return true } let termEnd = profile.end.flatMap { Int($0.prefix(4)) } ?? Self.defaultEnd return termStart <= yearEnd && termEnd >= yearStart }"#),
            (Self.administrations, #"if let id = selectedAdministrationID, let match = visible.first(where: { $0.id == id }) { return match } return visible.max { $0.documentCount < $1.documentCount }"#,
             Self.seriesServer, #"if let id = ask.administration, let match = visible.first(where: { $0.id == id }) { return match } return visible.max { $0.documentCount < $1.documentCount }"#),
            (Self.administrations, #"selectedAdministrationID = data.mostDocumentedProfile?.id"#,
             Self.seriesServer, #"if let id = ask.administration,"#),
            (Self.administrations, #"AdministrationProfilesData(index: appState?.administrationProfilesStore.index, includeEditorialNotes: includeEditorialNotes, scopeVolumeIds: scope.volumeIds)"#,
             Self.seriesServer, #"AdministrationProfilesData(index: resources.administrationProfiles, includeEditorialNotes: ask.includeEditorialNotes, scopeVolumeIds: ask.scope.volumeIds)"#),
            (Self.administrations, #"!(appState?.administrationProfilesStore.index?.administrations.isEmpty ?? true)"#,
             Self.seriesServer, #"!(resources.administrationProfiles?.administrations.isEmpty ?? true)"#),
            (Self.administrations, #"if visibleProfiles.isEmpty { narrowedEmptyState"#,
             Self.seriesServer, #"narrowedEmpty: indexHasData && visible.isEmpty"#),
            (Self.administrations, #"let profiles = visibleProfiles.filter { $0.termYears > 0 }"#,
             Self.seriesServer, #"visibleProfiles.filter { $0.termYears > 0 }"#),
            (Self.administrations, #"inspector: ChartInspectorAdapters.administrationDocumentsTable(profiles),"#,
             Self.seriesServer, #"ChartInspectorAdapters.administrationDocumentsTable(visible)"#),
            (Self.administrations, #"inspector: ChartInspectorAdapters.administrationVolumesPerYearTable(profiles),"#,
             Self.seriesServer, #"ChartInspectorAdapters.administrationVolumesPerYearTable(perYear)"#),
            // The corpus line names the file's own count and day (FRUS-Explorer#2186).
            (Self.administrations, #"scopeLabel: scope.label, yearRange: yearStart...yearEnd, counted: data.seriesCount, includesEditorialNotes: includeEditorialNotes, figure: .adminDocuments),"#,
             Self.seriesServer, #"scopeLabel: ask.scope.label, yearRange: yearStart...yearEnd, counted: data.seriesCount, includesEditorialNotes: includeEditorialNotes, figure: figure, place: .server, locale: SearchItem.locale)"#),
            (Self.administrations, #"includesEditorialNotes: includeEditorialNotes, figure: .adminPerYear),"#, Self.seriesServer, #"figure: .adminPerYear)"#),
            (Self.administrations, #"fullName.split(separator: " ").last.map(String.init) ?? fullName"#,
             Self.seriesServer, #"fullName.split(separator: " ").last.map(String.init) ?? fullName"#),
            (Self.administrations, #"iso.count >= 4 ? String(iso.prefix(4)) : iso"#,
             Self.seriesServer, #"iso.count >= 4 ? String(iso.prefix(4)) : iso"#),
            (Self.administrations, #"var counts: [String: Int] = [:] for profile in profiles { counts[lastName(profile.president), default: 0] += 1 }"#,
             Self.seriesServer, #"var counts: [String: Int] = [:] for profile in profiles { counts[lastName(profile.president), default: 0] += 1 }"#),
            (Self.administrations, #"if counts[name, default: 0] > 1 { labels[profile.id] = "\(name) \(year(from: profile.start))" } else { labels[profile.id] = name }"#,
             Self.seriesServer, #"if counts[name, default: 0] > 1 { labels[profile.id] = "\(name) \(year(from: profile.start))" } else { labels[profile.id] = name }"#),
            (Self.administrations, #"let startYear = Self.year(from: profile.start) if let end = profile.end { let endYear = Self.year(from: end) return "\(startYear)\u{2013}\(endYear)" }"#,
             Self.seriesServer, #"let startYear = Self.year(from: profile.start) if let end = profile.end { let endYear = Self.year(from: end) return "\(startYear)\u{2013}\(endYear)" }"#),
            (Self.administrations, #"defaultValue: "\(String(startYear))–present")"#,
             Self.seriesServer, #"return "\(String(startYear))–present""#),
            (Self.administrations, #"let sharesName = data.profiles.filter { $0.president == profile.president }.count > 1 guard sharesName else { return profile.president }"#,
             Self.seriesServer, #"let sharesName = data.profiles.filter { $0.president == profile.president }.count > 1 guard sharesName else { return profile.president }"#),
            (Self.administrations, #"defaultValue: "\(profile.president) (\(termText(profile)))")"#,
             Self.seriesServer, #"return "\(profile.president) (\(termText(profile)))""#),
            (Self.administrations, #"if includeEditorialNotes { return SeriesAnalyticsCopy.documents(profile.documentCount, oneDay: profile.pointDocCount, span: profile.rangeDocCount) }"#,
             Self.seriesServer, #"if includeEditorialNotes { return SeriesAnalyticsCopy.documents(profile.documentCount, oneDay: profile.pointDocCount, span: profile.rangeDocCount) }"#),
            (Self.seriesCopy, #"number(total), number(oneDay), number(span))"#,
             Self.seriesServer, #"grouped(total), grouped(oneDay), grouped(span))"#),
            (Self.administrations, #"return profile.pointDocCount.formatted(.number)"#,
             Self.seriesServer, #"return grouped(profile.pointDocCount)"#),
            (Self.administrations, #"value: profile.volumeCount.formatted(.number)"#,
             Self.seriesServer, #"value: grouped(profile.volumeCount)"#),
            (Self.administrations, #"value: profile.volumesPerAdministrationYear.formatted(.number.precision(.fractionLength(1)))"#,
             Self.seriesServer, #"value: profile.volumesPerAdministrationYear.formatted(.number.precision(.fractionLength(1)).locale(SearchItem.locale))"#),
            (Self.administrations, #"if profile.termYears > 0 {"#,
             Self.seriesServer, #"if profile.termYears > 0 {"#),
            (Self.administrations, #"if let earliest = profile.coverageEarliest, let latest = profile.coverageLatest {"#,
             Self.seriesServer, #"if let earliest = profile.coverageEarliest, let latest = profile.coverageLatest {"#),
            (Self.administrations, #""\(String(earliest))\u{2013}\(String(latest))""#,
             Self.seriesServer, #""\(String(earliest))\u{2013}\(String(latest))""#),
            (Self.administrations, #"let rows = data.volumeShares(for: profile.id)"#,
             Self.seriesServer, #"let rows = data.volumeShares(for: profile.id)"#),
            (Self.administrations, #"defaultValue: "Volumes covering this administration (\(rows.count))")"#,
             Self.seriesServer, #""Volumes covering this administration (\(grouped(rows.count)))""#),
            (Self.administrations, #"Text(CountCopy.phrase(row.documentCount, one: String(localized: "series.admin.volumes.docCount.one","#,
             Self.seriesServer, #"documents: CountCopy.phrase($0.documentCount, one: appWords("series.admin.volumes.docCount.one","#),
            // Its switch's name in bold.
            (Self.administrations, #"if rows.isEmpty { Text(AttributedString(markdownBody: SeriesAnalyticsCopy.noVolumeToList))"#,
             Self.seriesServer, #"volumesEmpty: rows.isEmpty ? SeriesAnalyticsCopy.noVolumeToList : nil,"#),
            (Self.administrations, #"Text(row.proportion, format: FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(0)))"#,
             Self.seriesServer, #"$0.proportion.formatted(.percent.precision(.fractionLength(0)).locale(SearchItem.locale))"#),
            // Each volume named by its citation's title, the entry's `displayTitle` (FRUS-Explorer#2188).
            (Self.administrations, #"appState?.manifestStore.entry(forVolumeId: volumeId)?.displayTitle ?? volumeId"#,
             Self.seriesServer, #"resources.volume(volumeId)?.displayTitle ?? volumeId"#),
            (Self.administrations, #"if let label = scope.label { Text(SeriesAnalyticsCopy.administrationsScopeLine(label))"#,
             Self.seriesServer, #"if let label = ask.scope.label { lines.append(SeriesAnalyticsCopy.administrationsScopeLine(label)) }"#),
            (Self.seriesCopy, #"static func administrationsScopeLine(_ name: String) -> String { SemanticMapPlateScope.insideQuotes(String(format: String(localized: "series.admin.caveats.scope %@","#,
             Self.seriesServer, #"static func administrationsScopeLine(_ name: String) -> String { SemanticMapPlateScope.insideQuotes(String(format: appWords("series.admin.caveats.scope %@","#),
            (Self.administrations, #"Text(CountCopy.phrase(data.volumesCovered, one: String(localized: "series.admin.caveats.body.v2.one","#,
             Self.seriesServer, #"lines.append(CountCopy.phrase(data.volumesCovered, one: appWords("series.admin.caveats.body.v2.one","#),
            (Self.scopeBar, #"for entry in entries where !entry.subseries.isEmpty { byName[entry.subseries, default: []].insert(entry.volumeId) }"#,
             Self.seriesServer, #"for entry in entries where !entry.subseries.isEmpty { byName[entry.subseries, default: []].insert(entry.volumeId) }"#),
            (Self.scopeBar, #"let leadingYear = Int(name.prefix(4)) ?? 0 let decade = (leadingYear / 10) * 10"#,
             Self.seriesServer, #"let leadingYear = Int(name.prefix(4)) ?? 0 let decade = (leadingYear / 10) * 10"#),
            (Self.scopeBar, #".map { DecadeGroup(decade: $0.key, buckets: $0.value.sorted { $0.subseries < $1.subseries }) } .sorted { $0.decade < $1.decade }"#,
             Self.seriesServer, #".map { DecadeGroup(decade: $0.key, buckets: $0.value.sorted { $0.subseries < $1.subseries }) } .sorted { $0.decade < $1.decade }"#),
            (Self.scopeBar, #"var label: String { "\(decade)s" }"#,
             Self.seriesServer, #"var label: String { "\(decade)s" }"#),
            (Self.scopeBar, #"scope.label ?? String(localized: "series.scope.wholeSeries", defaultValue: "Whole series")"#,
             Self.seriesServer, #"scope.label ?? appWords("series.scope.wholeSeries", "Whole series")"#),
            (Self.scopeBar, #"Text(String(format: String(localized: "series.scope.label %@", defaultValue: "Scope: %@"), currentLabel))"#,
             Self.seriesServer, #"scopeLabel: String(format: appWords("series.scope.label %@", "Scope: %@"), currentLabel(ask.scope)),"#),
            (Self.scopeBar, #"let catIds = ScopeFacets.volumeIds(forCategory: category.label, resolvedByVolume: resolved) .intersection(manifestIds) if !catIds.isEmpty {"#,
             Self.seriesServer, #"let catIds = ScopeFacets.volumeIds(forCategory: category.label, resolvedByVolume: resolved) .intersection(manifestIds) guard !catIds.isEmpty else { continue }"#),
            (Self.scopeBar, #"setScope(SeriesScope(volumeIds: subIds, label: "\(sub.category) · \(sub.subcategory)"))"#,
             Self.seriesServer, #"return SeriesScopeAsk(volumeIds: ids, label: "\(category) · \(subcategory)")"#),
            (Self.scopeBar, #"let resolved = CustomScopeResolver.manifestVolumeIds(memberVolumeIds: customScope.volumeIds, manifestIds: Set(entries.map(\.volumeId)))"#,
             Self.seriesServer, #"let resolved = CustomScopeResolver.manifestVolumeIds(memberVolumeIds: ids, manifestIds: manifestIds)"#),
            (Self.scopeBar, #"setScope(SeriesScope(volumeIds: bucket.volumeIds, label: bucket.subseries))"#,
             Self.seriesServer, #"return SeriesScopeAsk(volumeIds: ids, label: subseries)"#),
            (Self.scopeBar, #"guard let ids = volumeIds else { return entries } return entries.filter { ids.contains($0.volumeId) }"#,
             Self.seriesServer, #"guard let ids = volumeIds else { return entries } return entries.filter { ids.contains($0.volumeId) }"#),
            (Self.scopeBar, #"DocumentSubjectStore.shared?.subjectsByVolume ?? VolumeSubjectProfilesStore.shared?.resolvedByVolume"#,
             Self.archivalServer, #"CorpusAnalyticsRoutes.detectedTopics(resources)"#),
        ])
    }

    @Test func theBrowsersRulesAreTheApps() throws {
        try Self.expect([
            (Self.flows, #"let rowHeight: CGFloat = 44"#,
             Self.rules, #"const rowHeight = 44;"#),
            (Self.flows, #"max(min(size.width * 0.42, 260), size.width * 0.34)"#,
             Self.rules, #"return Math.max(Math.min(width * 0.42, 260), width * 0.34);"#),
            (Self.flows, #"frames[endpoint.id] = CGRect(x: size.width - width, y: CGFloat(index) * rowHeight + 12, width: width, height: rowHeight - 8)"#,
             Self.rules, #"frames.set(endpoint.id, { x: width - column, y: index * rowHeight + 12, width: column, height: rowHeight - 8 });"#),
            (Self.flows, #"let width = max(size.width - destinationWidth(for: size) - 48, 60) let height = min(CGFloat(data.endpoints.count) * 44, size.height - 24) return CGRect(x: 0, y: 12, width: width, height: max(height - 8, 44))"#,
             Self.rules, #"const blockWidth = Math.max(width - destinationWidth(width) - 48, 60); const blockHeight = Math.min(endpoints * 44, height - 24); return { x: 0, y: 12, width: blockWidth, height: Math.max(blockHeight - 8, 44) };"#),
            (Self.flows, #"CGFloat(max(data.endpoints.count, 1)) * 44 + 24"#,
             Self.rules, #"return Math.max(endpoints, 1) * 44 + 24;"#),
            (Self.flows, #"let thickness = max(2, CGFloat(endpoint.count) / CGFloat(maxCount) * 22)"#,
             Self.rules, #"const thickness = Math.max(2, (count / maxCount) * 22);"#),
            (Self.flows, #"control1: CGPoint(x: origin.maxX + 60, y: startY - thickness / 2), control2: CGPoint(x: frame.minX - 60, y: endY - thickness / 2))"#,
             Self.rules, #"`C ${fromX + 60} ${startY - thickness / 2} ${toX - 60} ${endY - thickness / 2} ${toX} ${endY - thickness / 2}`,"#),
            (Self.flows, #".opacity(isSelected ? 0.55 : 0.28))"#,
             Self.rules, #"return isSelected ? 0.55 : 0.28;"#),
            (Self.flows, #"with: .color((data.focusCategory ?? .otherInstitution).color.opacity(0.18)))"#,
             Self.archivalScreen, #"fill={custodianColors[diagram.focusCategory] ?? custodianColors.otherInstitution} fillOpacity={0.18}"#),
            (Self.network, #"opacity = selectedSector == category ? 0.17 : 0.04"#,
             Self.rules, #"return selected === category ? 0.17 : 0.04;"#),
            (Self.network, #"opacity = 0.07"#,
             Self.rules, #"if (selected === undefined) return 0.07;"#),
            (Self.network, #"with: .color(node.category.color.opacity(0.2 + weight * 0.45)), lineWidth: 0.5 + weight * 3)"#,
             Self.rules, #"return { opacity: 0.2 + relativeStrength * 0.45, width: 0.5 + relativeStrength * 3 };"#),
            (Self.network, #": node.category.color.opacity(0.62)))"#,
             Self.rules, #"return isSelected ? 1 : 0.62;"#),
            (Self.network, #"style: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))"#,
             Self.canvas, #"strokeWidth={0.5} strokeDasharray="4 4""#),
            (Self.network, #"context.stroke(Path(roundedRect: rect, cornerRadius: 18), with: .color(ArchivalRepositoryCategory.stateDepartment.color.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))"#,
             Self.canvas, #"rx={18} fill="none" stroke={custodianColors.stateDepartment} strokeOpacity={0.5} strokeWidth={1} strokeDasharray="5 4""#),
            // The web's is in the page's colours for text (S36c), as the custodians' own at these opacities are too faint to read.
            (Self.network, #".foregroundStyle(category.color.opacity(selectedSector == category ? 0.95 : 0.55))"#,
             Self.canvas, #"className={group === sector.category ? 'archival-network-caption chosen' : 'archival-network-caption'}"#),
            (Self.network, #"context.stroke(path, with: .color(category.color.opacity(0.45)), style: StrokeStyle(lineWidth: 1))"#,
             Self.canvas, #"strokeOpacity={0.45} strokeWidth={1}"#),
            (Self.network, #"let radius = ArchivalNetworkBuilder.focusRadius"#,
             Self.canvas, #"data: { id: 'focus', size: 52,"#),
            (Self.network, #"scale = max(0.5, min(steadyScale * $0, 4))"#,
             Self.canvas, #"minZoom: 0.5, maxZoom: 4,"#),
            (Self.network, #"? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: radius * ArchivalNetworkBuilder.classCornerFraction)"#,
             Self.canvas, #"classes: node.kind === 'collection' ? 'partner' : 'partner square',"#),
            (Self.view, #".frame(height: CGFloat(ranking.rows.count) * 26 + 60)"#,
             Self.rules, #"height: rows.length * 26 + 60,"#),
            // The sentences that name the page's controls, and the choices to make in them, set those names in bold; and a
            // diagram's caption its word in italics.
            (Self.view, #"Text(AttributedString(markdownBody: pointer)).font(.footnote)"#,
             Self.archivalScreen, #"<Markdown body={answer.denominator.pointer} />"#),
            (Self.view, #"if ranking.rows.isEmpty { Text(AttributedString(markdownBody: String(localized: "archival.ranking.empty","#,
             Self.archivalScreen, #"<Markdown body={answer.ranking.empty} />"#),
            (Self.view, #"Text(AttributedString(markdownBody: leftOut))"#,
             Self.archivalScreen, #"<Markdown body={caveat} />"#),
            (Self.view, #"Text(AttributedString(markdownBody: ArchivalCounts.libraryIntro("#,
             Self.archivalScreen, #"<Markdown body={answer.intro} />"#),
            (Self.network, #"description: Text(AttributedString(markdownBody: ArchivalCounts.networkNothingToDraw("#,
             Self.archivalScreen, #"<Empty title={answer.empty.title} detail={<Markdown body={answer.empty.detail} />} />"#),
            (Self.flows, #"Text(AttributedString(markdownBody: ArchivalFlowsCopy.caption(data, direction: direction)))"#,
             Self.archivalScreen, #"<Markdown body={diagram.caption} />"#),
            // The full list is named for its lens before it's read, and where the list to choose a focus from stops is said
            // under it.
            (Self.counts, #"public static func fullListTitle(lens: ArchivalUnitLens) -> String { lens == .namedCollections ?"#,
             Self.archivalScreen, #"const title = answer?.title ?? (lens === 'centralFileClasses' ? words.allClasses : words.allCollections);"#),
            (Self.network, #"if candidates.count > Self.pickerCap { Text(String(localized: "archival.network.picker.stops","#,
             Self.archivalScreen, #"{answer ? (answer.stops ?? words.candidateCount(answer.candidates.length)) : ''}"#),
            // With no collection to list, the library's caption says so.
            (Self.view, #"if !profile.collections.isEmpty { VStack(alignment: .leading, spacing: 8) { ForEach(profile.collections) { item in"#,
             Self.archivalScreen, #"{answer.collections.rows.length > 0 && (<> <ul className="archival-library-collections"> {answer.collections.rows.map((row) => ("#),
            (Self.custodians, #"case .stateDepartment: return .blue case .lotFile: return .teal case .presidentialLibrary: return .purple case .otherInstitution: return .orange"#,
             Self.rules, #"stateDepartment: system.blue, lotFile: system.teal, presidentialLibrary: system.purple, otherInstitution: system.orange,"#),
            (Self.parties, #"case .republican: return .red case .democratic: return .blue case .nationalUnion: return .orange case .other: return .gray"#,
             Self.rules, #"export const partyColors = [system.red, system.blue, system.orange, system.gray];"#),
            (Self.sourcing, #"case .centralDecimalFile: return .blue case .subjectNumericFile: return .brown case .centralForeignPolicyFile: return .green case .lotFile: return .orange case .presidentialLibrary: return .purple case .naraCollection: return .red case .intelligence: return .teal case .namedFileSeries: return .yellow case .foreignArchive: return .blue case .previouslyPublished: return .green case .unrecognized: return .orange"#,
             Self.rules, #"centralDecimalFile: system.blue, subjectNumericFile: system.brown, centralForeignPolicyFile: system.green, lotFile: system.orange, presidentialLibrary: system.purple, naraCollection: system.red, intelligence: system.teal, namedFileSeries: system.yellow, foreignArchive: system.blue, previouslyPublished: system.green, unrecognized: system.orange,"#),
            (Self.sourcing, #"default cycle's colour for its POSITION: blue, green, orange, purple, red, teal, yellow,"#,
             Self.rules, #"export const defaultCycle = [system.blue, system.green, system.orange, system.purple, system.red, system.teal, system.yellow];"#),
            (Self.production, #".symbolSize(20)"#,
             Self.rules, #"mark: { type: 'point', filled: true, size: 20 },"#),
            (Self.production, #".lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4])) .interpolationMethod(.stepEnd)"#,
             Self.rules, #"mark: { type: 'line', interpolate: 'step-after', strokeDash: [4, 4], strokeWidth: 1.5,"#),
            // A height at the standard text size, which the app's grows from with the reader's text, since its labels and its
            // legend are inside it. Vega's are outside the plot, whose height is this one whatever the text's size.
            (Self.production, #".seriesChartHeight(260)"#,
             Self.rules, #"height: 260,"#),
            (Self.geography, #".seriesChartHeight(CGFloat(max(data.topCountries.count, 1)) * 24 + 40)"#,
             Self.rules, #"height: Math.max(chart.marks.length, 1) * 24 + 40,"#),
            // A chart by decade: a decade's bar as wide as the kit draws it, a chart of one decade a bar of its shares, with one
            // line and label under it; and the lines under the chart.
            (Self.periods, #"public static func bar(_ decade: Int) -> Range<Int> { (decade - 4)..<(decade + 4) }"#,
             Self.chartRules, #"export function decadeBar(decade: number): [number, number] { return [decade - 4, decade + 4]; }"#),
            (Self.chartCard, #"if decades.isOne { BarMark(x: .value(x, WholeDecades.bar(decade)), y: .value(y, share)) } else { AreaMark(x: .value(x, decade), y: .value(y, share)) }"#,
             Self.rules, #"mark: { type: chart.onlyDecade === undefined ? 'area' : 'bar' },"#),
            (Self.chartCard, #"if decades.isOne { AxisMarks(values: decades.drawn) { _ in"#,
             Self.rules, #"...(only === undefined ? {} : { values: [only] })"#),
            (Self.chartCard, #"ForEach(notes, id: \.self) { note in Text(note)"#,
             Self.seriesScreen, #"{chart.notes.map((note) => (<p key={note} className="analytics-caption"> {note} </p>))}"#),
            (Self.sourcing, #".chartLegend(.hidden)"#,
             Self.rules, #"color: color(key !== 'sourcing.composition'),"#),
            (Self.administrations, #".seriesChartHeight(320)"#,
             Self.rules, #"height: key.startsWith('administrations') ? 320"#),
            (Self.production, #".foregroundStyle(Color.accentColor.opacity(0.25))"#,
             Self.rules, #"{ mark: { type: 'area', color: accent(dark), opacity: 0.25 } },"#),
            (Self.view, #"@AppStorage("frus.archivalAnalytics.unitLens")"#,
             Self.archivalScreen, #"lens: 'frus.archivalAnalytics.unitLens',"#),
            (Self.view, #"@AppStorage("frus.archivalAnalytics.weight")"#,
             Self.archivalScreen, #"weight: 'frus.archivalAnalytics.weight',"#),
            (Self.network, #"@AppStorage("frus.archivalAnalytics.edgeMeasure")"#,
             Self.archivalScreen, #"measure: 'frus.archivalAnalytics.edgeMeasure',"#),
            (Self.flows, #"focus = nil selectedEndpointId = nil isRemainderExpanded = false"#,
             Self.archivalScreen, #"onChange={(value) => onChange({ layer: value === 'betweenPrinted' ? undefined : value, flowFocus: undefined })}"#),
            (Self.flows, #"if endpoint.isRemainder { isRemainderExpanded.toggle() } else { selectedEndpointId = selectedEndpointId == endpoint.id ? nil : endpoint.id }"#,
             Self.archivalScreen, #"if (endpoint.isRemainder) setExpanded((open) => !open); else setSelected((current) => (current === endpoint.id ? undefined : endpoint.id));"#),
            (Self.network, #"if selectedSector == category { clearSector() } else { selectedSector = category"#,
             Self.archivalScreen, #"onChange(search.group === category ? { group: undefined, only: undefined } : { group: category, only: undefined });"#),
            (Self.network, #"if let focus, focus.id != record.id { history.append(focus) }"#,
             Self.archivalScreen, #"trail: current && current !== id ? [...trail, current].join('\u001f') : search.trail"#),
            (Self.network, #"guard let previous = history.popLast() else { return }"#,
             Self.archivalScreen, #"const previous = trail[trail.length - 1];"#),
            (Self.sourcing, #"} else if hiddenCategories.count < SourceProvenanceCategory.ordered.count - 1 {"#,
             Self.seriesScreen, #"else if (hidden.length < filter.categories.length - 1) onHidden([...hidden, value]);"#),
            (Self.production, #"onReset: { yearStart = SeriesChartKind.floorYear yearEnd = Self.defaultEnd scope = .whole }"#,
             Self.seriesScreen, #"const resetYears = () => onChange({ from: undefined, to: undefined, ...(dashboard === 'sourcing' ? {} : clearedScope) });"#),
            (Self.sourcing, #"onReset: { yearStart = SeriesChartKind.floorYear yearEnd = Self.defaultEnd })"#,
             Self.seriesScreen, #"...(dashboard === 'sourcing' ? {} : clearedScope)"#),
            // Reset says that it brings back every volume too on the pages where it does.
            (Self.production, #"scope = .whole }, resetsVolumes: true)"#,
             Self.seriesScreen, #"resetsVolumes={dashboard !== 'sourcing'}"#),
            (Self.geography, #"scope = .whole }, resetsVolumes: true)"#,
             Self.seriesScreen, #"resetsVolumes={dashboard !== 'sourcing'}"#),
            (Self.administrations, #"scope = .whole }, resetsVolumes: true)"#,
             Self.seriesScreen, #"resetsVolumes={dashboard !== 'sourcing'}"#),
            // A scope with nothing to draw is said under the scope's menu and the years, which bring the charts back.
            (Self.sourcing, #"yearRangeBar if data.shareByDecade.isEmpty { noNotesInScope } else { categoryFilterBar"#,
             Self.seriesScreen, #"const nothing = sourcing?.scopeEmpty ?? administrations?.narrowedEmpty;"#),
            (Self.administrations, #"Text(AttributedString(markdownBody: SeriesAnalyticsCopy.noVolumeToList))"#,
             Self.seriesScreen, #"<Markdown body={detail.volumesEmpty} />"#),
            (Self.scopeBar, #"setScope(.whole) onReset()"#,
             Self.seriesScreen, #"onReset={() => onChange({ ...clearedScope, from: undefined, to: undefined })}"#),
            (Self.sourcing, #"if data.supportsVolumeScope { SeriesScopeBar("#,
             Self.seriesScreen, #"{(!sourcing || sourcing.supportsScope) && ("#),
            // S38f: the menu's long lists folded in the scope picker, as the bar's submenus are: By Subseries, a list for
            // each decade, and By Subject, a list for each category, under its section's title.
            (Self.scopeBar, #"Menu(String(localized: "series.scope.bySubseries", defaultValue: "By Subseries")) { ForEach(groups, id: \.decade) { group in Menu(group.label) {"#,
             Self.seriesScreen, #"made.push({ label: decade.label, fold: words.bySubseries,"#),
            (Self.scopeBar, #"Menu(String(localized: "analytics.scope.bySubject", defaultValue: "By Subject")) { Section(String(localized: "analytics.scope.subject.experimental", defaultValue: "Subjects — experimental")) {"#,
             Self.seriesScreen, #"made.push({ label: topic.label, fold: words.bySubject, foldNote: words.subjectsNote,"#),
        ])
    }

    /// Every word the server's six files write through `appWords`, each where the app's source writes it under its key.
    @Test func theAppsWordsAreTheServers() throws {
        let apps = try [Self.view, Self.network, Self.flows, Self.units, Self.chrome, Self.production, Self.geography, Self.sourcing,
                        Self.top, Self.administrations, Self.scopeBar, Self.guide, Self.seriesCopy, Self.personCopy, Self.axes, Self.counts,
                        Self.networkData, Self.libraryProfile, Self.seriesExport, Self.archivalExport].map(Self.source).joined(separator: " ")
        let servers = try [Self.archivalServer, Self.networkServer, Self.flowsServer, Self.libraryServer, Self.seriesServer, Self.bundleServer]
            .map(Self.source).joined(separator: " ")
        let pattern = try NSRegularExpression(pattern: #"appWords\("((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)"\)"#)
        let words = pattern.matches(in: servers, range: NSRange(servers.startIndex..., in: servers)).map { match in
            (key: String(servers[Range(match.range(at: 1), in: servers)!]), value: String(servers[Range(match.range(at: 2), in: servers)!]))
        }
        #expect(words.count > 250, "the server writes \(words.count) of the app's words")
        for word in words {
            #expect(NoteViewParityTests.writes(apps, word.key, word.value), "the app writes \(word.key) as \(word.value)")
        }
    }

    /// The app's words the browser app takes, each where the app's source writes it, and in copy.ts's block.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let (a, n, f, u, sb, sp, axes) = (Self.view, Self.network, Self.flows, Self.units, Self.scopeBar, Self.sourcing, Self.axes)
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            (a, "archival.title", "Archival Analytics", "archivalAnalytics", "title"),
            (a, "archival.mode.picker", "Mode", "archivalAnalytics", "mode"),
            (a, "archival.mode.help.v2", "Choose what to see: collections ranked by era, the network of collections that the same volumes cite, references between collections, or where your own volumes’ documents come from.", "archivalAnalytics", "modeHelp"),
            (axes, "archival.mode.collections", "Collections", "archivalAnalytics", "collections"),
            (axes, "archival.mode.network", "Network", "archivalAnalytics", "network"),
            (axes, "archival.mode.flows", "Flows", "archivalAnalytics", "flows"),
            (axes, "archival.mode.yourLibrary", "Your Library", "archivalAnalytics", "yourLibrary"),
            (a, "archival.filter.era", "Era", "archivalAnalytics", "era"),
            (a, "archival.filter.units", "Show", "archivalAnalytics", "show"),
            (a, "archival.filter.weight", "Count by", "archivalAnalytics", "countBy"),
            (a, "archival.filter.administration", "Administration", "archivalAnalytics", "administration"),
            (axes, "archival.category.stateDepartment", "Department of State", "archivalAnalytics", "stateDepartment"),
            (axes, "archival.category.lotFile", "State lot files", "archivalAnalytics", "lotFile"),
            (axes, "archival.category.presidentialLibrary", "Presidential libraries", "archivalAnalytics", "presidentialLibrary"),
            (axes, "archival.category.otherInstitution", "Other institutions", "archivalAnalytics", "otherInstitution"),
            (a, "archival.collections.loading", "Loading collections…", "archivalAnalytics", "loadingCollections"),
            (a, "archival.library.loading", "Counting your indexed source notes…", "archivalAnalytics", "loadingLibrary"),
            (a, "archival.unavailable.title", "Data Unavailable", "archivalAnalytics", "unavailableTitle"),
            (Self.counts, "archival.allUnits.title.collections", "All Collections", "archivalAnalytics", "allCollections"),
            (Self.counts, "archival.allUnits.title.classes", "All Classes", "archivalAnalytics", "allClasses"),
            (u, "common.done", "Done", "archivalAnalytics", "done"),
            (n, "archival.network.focus", "Focus", "archivalAnalytics", "focus"),
            (n, "archival.network.focus.none", "Choose…", "archivalAnalytics", "focusNone"),
            (n, "archival.network.measure", "Link strength", "archivalAnalytics", "measure"),
            (n, "archival.network.umbrella", "Central Files", "archivalAnalytics", "umbrella"),
            (n, "archival.network.group", "Group", "archivalAnalytics", "group"),
            (n, "archival.network.back", "Back", "archivalAnalytics", "back"),
            (n, "archival.network.threshold", "Show links above", "archivalAnalytics", "threshold"),
            (n, "archival.network.threshold.a11y", "Minimum link strength, as a share of the strongest link", "archivalAnalytics", "thresholdA11y"),
            (n, "archival.network.resetView", "Reset View", "archivalAnalytics", "resetView"),
            (n, "archival.network.sector.hint", "Select to inspect this custodian’s partners as a group", "archivalAnalytics", "sectorHint"),
            (n, "archival.network.recentre", "Explore This Collection", "archivalAnalytics", "recentre"),
            (n, "archival.network.neighbors", "Show Archival Neighbors", "archivalAnalytics", "neighbors"),
            (n, "archival.network.openCollection", "Open Collection", "archivalAnalytics", "openCollection"),
            (n, "archival.network.classNeighbors", "Show Documents in This Class", "archivalAnalytics", "classNeighbors"),
            (n, "common.cancel", "Cancel", "archivalAnalytics", "cancel"),
            (n, "archival.network.picker.title", "Focus Collection", "archivalAnalytics", "pickerTitle"),
            (n, "archival.network.picker.prompt", "Set focus collection…", "archivalAnalytics", "pickerPrompt"),
            (f, "archival.flows.layer", "References", "archivalAnalytics", "layer"),
            (f, "archival.flows.direction", "Direction", "archivalAnalytics", "direction"),
            (Self.guide, "education.category.series", "About the Series", "aboutSeries", "title"),
            (sb, "series.scope.menu.a11y", "Analysis scope", "aboutSeries", "scopeA11y"),
            (sb, "series.scope.wholeSeries", "Whole series", "aboutSeries", "wholeSeries"),
            (sb, "series.scope.reset.a11y", "Reset scope to the whole series", "aboutSeries", "resetA11y"),
            (sb, "analytics.scope.customScopes", "My Volume Scopes", "aboutSeries", "customScopes"),
            // The menu's folded lists and the title over its subjects (S38f).
            (sb, "series.scope.bySubseries", "By Subseries", "aboutSeries", "bySubseries"),
            (sb, "analytics.scope.bySubject", "By Subject", "aboutSeries", "bySubject"),
            (sb, "analytics.scope.subject.experimental", "Subjects — experimental", "aboutSeries", "subjectsNote"),
            (sp, "series.provenance.filter.hideOther", "Hide Other Sources", "aboutSeries", "hideOther"),
            (sp, "series.provenance.filter.showOther", "Show Other Sources", "aboutSeries", "showOther"),
            ("App/FRUSExplorerApp.swift", "menu.analytics.archival", "Archival Analytics", "app", "archivalAnalytics"),
            (Self.guide, "education.category.series", "About the Series", "app", "aboutSeries"),
        ]
        var read: [String: String] = [:]
        for word in words {
            let app = try read[word.file] ?? Self.source(word.file)
            read[word.file] = app
            #expect(NoteViewParityTests.writes(app, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            let block = try NoteViewParityTests.block(word.block, of: copy)
            #expect(block.contains("\(word.web): '\(word.value)'"), "copy.ts's \(word.block) block has \(word.web): \(word.value)")
        }
        // The words the web composes from the app's: a scope of the reader's.
        let scopeBar = try Self.source(sb)
        let series = try NoteViewParityTests.block("aboutSeries", of: copy)
        #expect(NoteViewParityTests.writes(scopeBar, "series.scope.customScope.one", "%2$@ (%1$@ volume)"))
        #expect(NoteViewParityTests.writes(scopeBar, "series.scope.customScope.many", "%2$@ (%1$@ volumes)"))
        #expect(series.contains("customScope: (name: string, count: number) => `${name} (${count.toLocaleString('en-US')} ${count === 1 ? 'volume' : 'volumes'})`"))
        #expect(NoteViewParityTests.writes(scopeBar, "series.scope.customScope.none %@", "%@ — no volumes in this series"))
        #expect(series.contains("customScopeNone: (name: string) => `${name} — no volumes in this series`"))
    }
}
