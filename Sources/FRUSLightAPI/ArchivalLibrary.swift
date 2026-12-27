// Archival Analytics' Your Library mode (PLAN's S24h): the archival profile of the volumes the served index holds, as
// the app's `ArchivalAnalyticsView` counts it in the volumes its reader has indexed. The profile is the kit's
// `ArchivalLibraryProfile.make` over the pipeline's two grouped queries (`archivalLibraryGroups()`,
// `archivalLibraryCollectionGroups()`), the years of every volume the index can hold and the authority, as the view's
// `loadLibraryIfNeeded()` loads it, computed once for the served index and kept (`ServedIndex.archivalLibrary`). A query
// that fails is refused with why, and isn't kept, so the page can ask again (PLAN's S42b); the view's leaves the profile
// empty, and says No Source Notes Yet (FRUS-Explorer#2431). The page's first sentences and the collections' caption are the
// kit's (`ArchivalCounts`); the cards, their tables and their other words are the view's, mirrored under its names.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import Logging

/// Your Library's cards (`yourLibraryMode`).
public struct ArchivalLibraryAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// "No Source Notes Yet", when the index holds no source note.
    public var empty: Empty?
    /// What the charts count, whose `**…**` the browser sets in bold, as the app's Markdown body does.
    public var intro: String
    public var composition: Composition
    public var bands: Bands
    public var collections: Collections

    public struct Empty: Codable, Equatable, Sendable {
        public var title: String
        public var detail: String
    }

    public struct Composition: Codable, Equatable, Sendable {
        public var title: String
        public var caption: String
        public var axisLabel: String
        public var legendTitle: String
        public var items: [Item]
        public var table: CorpusAnalyticsAnswer.Table

        public struct Item: Codable, Equatable, Sendable {
            public var category: String
            public var categoryName: String
            public var documents: Int
            public var share: String
            public var accessibilityValue: String
        }
    }

    public struct Bands: Codable, Equatable, Sendable {
        public var title: String
        public var caption: String
        public var xLabel: String
        public var yLabel: String
        public var legendTitle: String
        public var items: [Item]
        public var table: CorpusAnalyticsAnswer.Table

        public struct Item: Codable, Equatable, Sendable {
            public var band: String
            public var category: String
            public var categoryName: String
            public var documents: Int
        }
    }

    public struct Collections: Codable, Equatable, Sendable {
        public var title: String
        /// What the list has, of how many, and the source notes it can't list; with nothing to list, that.
        public var caption: String
        public var hint: String
        public var rows: [Row]
        public var table: CorpusAnalyticsAnswer.Table

        public struct Row: Codable, Equatable, Sendable {
            public var id: String
            public var name: String
            public var repository: String?
            public var count: String
        }
    }
}

enum ArchivalLibraryRoutes {
    static func add(to router: Router<APIRequestContext>, provider: ServedIndexProvider, resources: ServerResources) {
        router.get("/api/v1/analytics/archives/library") { request, context -> ArchivalLibraryAnswer in
            try FormQuery(request.uri.query).refuseUnknown([])
            let served = try await provider.served()
            let profile = try await profile(served: served, resources: resources, logger: context.logger)
            let answer = ArchivalLibraryView(profile: profile, indexedVolumeIds: served.indexedVolumeIds, resources: resources).answer()
            withExtendedLifetime(served) {}
            return answer
        }
    }

    /// The view's `loadLibraryIfNeeded()`, once for the served index and kept: the pipeline's two grouped queries over
    /// the volumes' years and the authority. A query that fails says so, since an empty profile would say that the volumes
    /// have no source notes, and isn't kept, so whoever asks next reads the index again.
    static func profile(served: ServedIndex, resources: ServerResources, logger: Logger) async throws -> ArchivalLibraryProfile {
        do {
            return try await served.archivalLibrary.value(for: 0) {
                let pipeline = served.pipeline
                let (coverage, authority) = try await Blocking.run {
                    // Every volume this server can hold, those side-loaded from a file among them (`localVolumes`): the
                    // total has their source notes, so the chart by era has them too.
                    let coverage = ArchivalVolumeCoverage.map(from: resources.manifest + resources.localVolumes)
                    let authority = resources.collectionAuthority
                    return (coverage, authority)
                }
                let groups = try await pipeline.archivalLibraryGroups()
                let collectionGroups = try await pipeline.archivalLibraryCollectionGroups()
                return ArchivalLibraryProfile.make(
                    groups: groups, collectionGroups: collectionGroups,
                    coverage: coverage, authority: authority)
            }
        } catch let gone as ClientClosedConnection {
            throw gone
        } catch {
            logger.error("The source notes in the index could not be read for Archival Analytics: \(error)")
            throw APIProblem(.internalServerError, code: "SOURCE_NOTES_UNREAD", detail: unread)
        }
    }

    /// What the page says when the index's source notes couldn't be read. The app's own page has no words for it yet; these
    /// follow the kit's for the people it couldn't read (`PersonMentionStore`), whose reader can index the volumes again,
    /// where a server's can only tell the person who runs it.
    static let unread = "This server couldn’t read the source notes in its index. Try again in a moment. If this keeps happening, tell the person who runs it."
}

/// What `ArchivalAnalyticsView`'s Your Library cards decide, under their names; held to the app's source by the mirror
/// test.
struct ArchivalLibraryView {
    let profile: ArchivalLibraryProfile
    /// The served index's volumes, "the volumes this server has indexed".
    let indexedVolumeCount: Int
    /// The series' volumes the served index lacks, "the series has N more".
    let seriesVolumesNotIndexed: Int?
    /// The served index's volumes set against the series as the library last checked it (`indexedVolumes`, row L118),
    /// which the statements read.
    let indexedVolumes: AnalyticsProvenance.IndexedVolumes

    init(profile: ArchivalLibraryProfile, indexedVolumeIds: Set<String>, resources: ServerResources) {
        self.profile = profile
        indexedVolumeCount = indexedVolumeIds.count
        seriesVolumesNotIndexed = Self.seriesVolumesNotIndexed(indexedVolumeIds, scopableVolumeIds: ArchivalAnalyticsRoutes.scopableVolumeIds(resources))
        indexedVolumes = resources.indexedVolumes(indexedVolumeIds)
    }

    /// The volumes of the series that the index lacks, or nil where the server has no catalogue. A volume side-loaded from
    /// a file is indexed and is none of the series', so the two counts can't be subtracted.
    static func seriesVolumesNotIndexed(_ indexedVolumeIds: Set<String>, scopableVolumeIds: Set<String>) -> Int? {
        let series = scopableVolumeIds
        guard !series.isEmpty else { return nil }
        return series.subtracting(indexedVolumeIds).count
    }

    /// A count's share of a total, to one decimal at most, written for `locale`.
    static func percentString(_ value: Int, of total: Int, locale: Locale = SearchItem.locale) -> String {
        guard total > 0 else { return "0%" }
        return (Double(value) / Double(total))
            .formatted(.percent.precision(.fractionLength(0...1)).locale(locale))
    }

    /// The kit's sentence, of the volumes this server has indexed, where the app's are the reader's own.
    var intro: String {
        ArchivalCounts.libraryIntro(
            notes: profile.noteCount, volumes: profile.volumeCount,
            indexed: indexedVolumeCount, others: seriesVolumesNotIndexed, locale: SearchItem.locale)
            .replacingOccurrences(of: "you’ve indexed", with: "this server has indexed")
    }

    static let compositionTitle = appWords("archival.library.composition.title", "Where your documents come from")
    static let bandsTitle = appWords("archival.library.bands.title", "Citation forms across your volumes")
    static let collectionsTitle = appWords("archival.library.collections.title", "Your most-cited collections")

    var compositionTable: ChartInspectorData {
        ChartInspectorData(
            id: "archival.library.composition",
            title: Self.compositionTitle,
            columns: [
                appWords("archival.table.provenance", "Provenance"),
                appWords("archival.table.documents", "Documents"),
                appWords("archival.table.share", "Share"),
            ],
            locale: SearchItem.locale
        ) { locale in
            profile.composition.map {
                [$0.category.displayName, "\($0.documentCount)",
                 Self.percentString($0.documentCount, of: profile.noteCount, locale: locale)]
            }
        }
    }

    var bandsTable: ChartInspectorData {
        ChartInspectorData(
            id: "archival.library.bands",
            title: Self.bandsTitle,
            columns: [
                appWords("archival.filter.era", "Era"),
                appWords("archival.table.provenance", "Provenance"),
                appWords("archival.table.documents", "Documents"),
            ],
            rowCells: profile.bands.flatMap { band in
                band.categories.map {
                    [band.band.title, $0.category.displayName, "\($0.documentCount)"]
                }
            })
    }

    var collectionsTable: ChartInspectorData {
        ChartInspectorData(
            id: "archival.library.collections",
            title: Self.collectionsTitle,
            columns: [
                appWords("archival.table.unit", "Archival unit"),
                appWords("archival.table.custodian", "Custodian"),
                appWords("archival.table.documents", "Documents"),
            ],
            rowCells: profile.collections.map {
                [$0.record.name,
                 $0.record.repository ?? ArchivalRepositoryCategory.from($0.record).displayName,
                 "\($0.documentCount)"]
            })
    }

    func provenance(title: String, axisLabel: String) -> AnalyticsProvenance {
        ArchivalAnalyticsExport.library(
            title: title, axisLabel: axisLabel,
            profile: profile, indexedVolumes: indexedVolumes, locale: SearchItem.locale)
    }

    /// A card's table and statement, as its export control makes them.
    func export(_ chart: ArchivalAnalyticsChart) -> (ChartInspectorData, AnalyticsProvenance) {
        switch chart {
        case .bands:
            return (bandsTable, provenance(title: Self.bandsTitle,
                                           axisLabel: appWords("archival.export.axis.bands", "Era and kind of source")))
        case .collections:
            return (collectionsTable, provenance(title: Self.collectionsTitle,
                                                 axisLabel: appWords("archival.export.axis.collections", "Collection")))
        default:
            return (compositionTable, provenance(title: Self.compositionTitle,
                                                 axisLabel: appWords("archival.export.axis.composition", "Kind of source")))
        }
    }

    func answer() -> ArchivalLibraryAnswer {
        let documents = appWords("archival.table.documents", "Documents")
        let provenanceLegend = appWords("archival.table.provenance", "Provenance")
        return ArchivalLibraryAnswer(
            empty: profile.isEmpty
                ? .init(title: appWords("archival.library.empty.title", "No Source Notes Yet"),
                        // The app’s tells its reader to download and index a volume, which a server’s reader can’t; and
                        // some volumes have no source notes, such as those the server has indexed when it says this.
                        detail: "Once this server has indexed a volume with source notes, this page shows where its documents came from. The Collections mode works without one.")
                : nil,
            intro: intro,
            composition: .init(
                title: Self.compositionTitle,
                caption: appWords("archival.library.composition.caption", "Every source note in your index, by the kind of source it cites."),
                axisLabel: documents, legendTitle: provenanceLegend,
                items: profile.composition.map {
                    .init(category: $0.category.rawValue, categoryName: $0.category.displayName, documents: $0.documentCount,
                          share: Self.percentString($0.documentCount, of: profile.noteCount),
                          accessibilityValue: CountCopy.phrase(
                            $0.documentCount,
                            one: appWords("archival.library.composition.a11y.one", "%1$@ document, %2$@"),
                            many: appWords("archival.library.composition.a11y.many", "%1$@ documents, %2$@"),
                            then: [Self.percentString($0.documentCount, of: profile.noteCount)], locale: SearchItem.locale))
                },
                table: ArchivalTables.table(compositionTable)),
            bands: .init(
                title: Self.bandsTitle,
                caption: appWords("archival.library.bands.caption", "The same source notes, by era. Each volume counts in one era, by the middle year it covers."),
                xLabel: appWords("archival.filter.era", "Era"), yLabel: documents, legendTitle: provenanceLegend,
                items: profile.bands.flatMap { band in
                    band.categories.map {
                        .init(band: band.band.title, category: $0.category.rawValue, categoryName: $0.category.displayName,
                              documents: $0.documentCount)
                    }
                },
                table: ArchivalTables.table(bandsTable)),
            collections: .init(
                title: Self.collectionsTitle,
                caption: ArchivalCounts.libraryCollections(profile, locale: SearchItem.locale),
                hint: appWords("archival.library.collections.hint", "Shows the documents in your index drawn from this collection"),
                rows: profile.collections.map {
                    .init(id: $0.record.id, name: $0.record.name, repository: $0.record.repository,
                          count: CountCopy.phrase($0.documentCount,
                                                  one: appWords("archival.library.collections.count.one", "%@ doc"),
                                                  many: appWords("archival.library.collections.count.many", "%@ docs"),
                                                  locale: SearchItem.locale))
                },
                table: ArchivalTables.table(collectionsTable)))
    }
}
