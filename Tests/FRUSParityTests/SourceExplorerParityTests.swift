// Source Explorer (PLAN's S22d), over the kit's fixture index imported as an export. Check 8: every source note
// of the three fixture volumes, as the export generator reads them from the TEI, resolved through the API and
// each record held to the generator's (`SourceExplorerCheck`, which `frus-parity check-source-explorer` runs
// against a running server). And the browser app's words and the server's and the browser's mirrors of the app's
// view code, held to the app's source: the iOS view's sections and their conditions, the neighbours sheet's scopes
// and queries, the collection page's caps, the published-source guidance's links, and the chips' words. This file
// imports neither FRUSCoreKit nor the generator's cores, which share eight public names; `SourceExplorerCheck`
// reads the cores, and the server the kit.

import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSLightAPI

@Suite struct SourceExplorerParityTests {
    /// The done-when's first part: check 8 passes over the fixtures' source notes, through the API.
    @Test func checkEightPassesThroughTheAPI() async throws {
        let notes = try await SourceExplorerCheck.notes(teiDirectory: Repository.layout.tei, volumes: ParityFixtures.volumes)
        let comparator = try SourceExplorerCheck.Comparator(resources: ServedFixture.resources)
        let result = try await ServedFixture.run { client, _ in
            await SourceExplorerCheck.run(notes: notes, comparator: comparator) { path in
                let response = try await client.execute(uri: path, method: .get)
                return (Int(response.status.code), Data(buffer: response.body))
            }
        }
        for difference in result.differences { print("differs  \(difference)") }
        #expect(result.differences.isEmpty, "\(result.differences.count) differ:\n\(result.differences.prefix(40).joined(separator: "\n"))")
        #expect(result.passes, "\(result.summary(volumes: ParityFixtures.volumes.count))")
        // Every record is the export's own at the export's year, the seven whose datelines read "undated" included,
        // which the app's views dated by none until FRUS-Explorer#2025 and now date by the document's own day, as the
        // export does: a server that read another year would differ here.
        #expect(result.identical == result.notes - result.withoutId && result.identical == 245, "\(result.identical)")
        print(result.summary(volumes: ParityFixtures.volumes.count))
    }

    // MARK: - The app's words and view code

    /// The app's words the browser app takes, each where the app's source writes it, under its key, and in
    /// copy.ts's block under the key the page reads.
    @Test func theAppsWordsAreTheWebs() throws {
        let view = "SourceExplorer/SourceExplorerView.swift"
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            (view, "source.explorer.title", "Source Explorer", "sources", "title"),
            ("DocumentView/ResearchRailView.swift", "researchRail.tile.sources", "Sources", "sources", "tile"),
            ("DocumentView/ResearchRailView.swift", "researchRail.tile.sources.help",
             "Resolve this document’s source note in the NARA Catalog or RG-59 records", "sources", "tileHelp"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.heading", "About Source Explorer", "sources", "heading"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.shows.title", "What you’re seeing", "sources", "title"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.why.title", "Why it matters", "sources", "title"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.catalog.title", "Links to the National Archives", "sources", "title"),
            (view, "source.explorer.rawNote.header", "Source Note", "sources", "rawNote"),
            (view, "source.explorer.provenance.header", "Provenance", "sources", "provenance"),
            (view, "source.explorer.centralFiles.type", "Type", "sources", "type"),
            (view, "source.explorer.centralFiles.identifier", "File Identifier", "sources", "fileIdentifier"),
            (view, "source.explorer.lotFile.rg", "Record Group", "sources", "recordGroup"),
            (view, "source.explorer.nara.viewRecord", "View in NARA Catalog", "sources", "viewRecord"),
            (view, "source.explorer.centralFiles.cite.note",
             "To request the original record from NARA, give them the decimal file number above. Add any telegram serial number, the from/to information, and the document’s date from the source note. Archivists use these details to find the record within the file.",
             "sources", "centralFilesCite"),
            (view, "source.explorer.subjectNumeric.typeValue", "State Dept. Subject-Numeric File (February 1963–1973)", "sources", "subjectNumericType"),
            (view, "source.explorer.subjectNumeric.designation", "File Designation", "sources", "designation"),
            (view, "source.explorer.subjectNumeric.block", "File Years", "sources", "block"),
            (view, "source.explorer.subjectNumeric.cite.note",
             "To request the original record from NARA, you will need the file designation above and the block of years it was filed in (1963, 1964–66, 1967–69 or 1970–73). Add any telegram or airgram number, the from/to information, and the document’s date from the source note. NARA asks that a central-file citation name the file designation, not a folder or a box.",
             "sources", "subjectNumericCite"),
            (view, "source.explorer.decimalPeriod.header", "NARA Finding Aids by Period", "sources", "periodHeader"),
            (view, "source.explorer.decimalPeriod.matched", "Filing Period", "sources", "filingPeriod"),
            (view, "source.explorer.subjectNumeric.period", "February 1963–1973 (Subject-Numeric File)", "sources", "subjectNumericPeriod"),
            (view, "source.explorer.decimalPeriod.link", "Open NARA Finding Aids for This Period", "sources", "periodLink"),
            (view, "source.explorer.decimalPeriod.manualLink", "Filing Manual for This Period (PDF)", "sources", "manualLink"),
            (view, "source.explorer.decimalPeriod.hint",
             "Purport indexes and the filing manual for this period are available on the linked NARA page. Box lists are available on-site at the National Archives at College Park.",
             "sources", "periodHint"),
            (view, "source.explorer.subjectNumeric.hint",
             "The filing handbooks are on the linked NARA page: the 1963 handbook for 1963 and the 1965 handbook for 1964–1973. Box lists are available on-site at the National Archives at College Park.",
             "sources", "subjectNumericHint"),
            (view, "source.explorer.decimalPeriod.noYear", "Select the filing period that matches the document date:", "sources", "noYear"),
            (view, "source.explorer.cfpf.typeValue", "State Dept. Central Foreign Policy File (1973–1979)", "sources", "cfpfType"),
            (view, "source.explorer.cfpf.cite.note",
             "To request the original record from NARA, give them the file identifier above. Add any telegram channel and serial numbers, the from/to information, and the document’s date from the source note.",
             "sources", "cfpfCite"),
            (view, "source.explorer.cfpf.resources.header", "Research Resources", "sources", "cfpfResources"),
            (view, "source.explorer.cfpf.faqLink", "CFPF Research Guide (PDF)", "sources", "cfpfGuide"),
            (view, "source.explorer.cfpf.aadLink", "Search AAD Electronic Telegrams Database", "sources", "cfpfAAD"),
            (view, "source.explorer.cfpf.note",
             "CFPF records are available on microfilm (P-Reels, D-Reels, N-Reels) printouts at NARA and as P-Reel index descriptions and electronic telegrams in the AAD database. No API key is required for either resource.",
             "sources", "cfpfNote"),
            (view, "source.explorer.numericalFile.header", "Digitized Numerical File (M862)", "sources", "numericalFile"),
            (view, "source.explorer.numericalFile.gap",
             "No digitized roll directly covers this file number. Use the Card Index to confirm the case number, then browse the Numerical File series.",
             "sources", "numericalGap"),
            (view, "source.explorer.numericalFile.cardIndex", "Open Card Index (M1889) in NARA Catalog", "sources", "cardIndex"),
            (view, "source.explorer.numericalFile.series", "Browse the Numerical File series", "sources", "numericalSeries"),
            (view, "source.explorer.scans.header.v2", "Digitized Scans", "sources", "scans"),
            (view, "source.explorer.lotFile.typeValue", "State Dept. Lot File", "sources", "lotType"),
            (view, "source.explorer.lotFile.typeValueRG84", "State Dept. Post Records Lot File (RG 84)", "sources", "lotTypePost"),
            (view, "source.explorer.lotFile.lot", "Lot Number", "sources", "lotNumber"),
            (view, "source.explorer.curatedLot.possible.header", "Possible NARA Catalog Record", "sources", "possibleHeader"),
            (view, "source.explorer.curatedLot.open", "Open Series in NARA Catalog", "sources", "openSeries"),
            (view, "source.explorer.lotFile.bundled.open", "Open Series in NARA Catalog", "sources", "openSeries"),
            (view, "source.explorer.curatedLot.possible.note",
             "This match was made by collection name, not by a catalog control number. Confirm the lot number against the series before citing it.",
             "sources", "possibleNote"),
            (view, "source.explorer.curatedLot.candidates.header", "Candidate NARA Series", "sources", "candidatesHeader"),
            (view, "source.explorer.curatedLot.creator", "NARA Creator", "sources", "creator"),
            (view, "source.explorer.curatedLot.seeAll", "See all series by this creator", "sources", "seeAll"),
            (view, "source.explorer.curatedLot.candidates.note",
             "NARA did not accession this lot as a single series, so no one record is the answer. Review the candidates against the document’s date and type and consult with NARA archivist staff.",
             "sources", "candidatesNote"),
            (view, "source.explorer.curatedLot.referral.header", "Ask a NARA Archivist", "sources", "referralHeader"),
            (view, "source.explorer.curatedLot.referral.seriesCount", "Series in the collection", "sources", "seriesCount"),
            (view, "source.explorer.curatedLot.referral.entryRange", "HMS/MLR Entry Range", "sources", "entryRange"),
            (view, "source.explorer.curatedLot.referral.browse", "Browse the collection’s series", "sources", "browseSeries"),
            (view, "source.explorer.lotFile.hmsMlr", "HMS/MLR Entry", "sources", "hmsMlr"),
            (view, "source.explorer.curatedLot.dateRange", "Series Dates", "sources", "seriesDates"),
            (view, "source.explorer.lotFile.seriesYears", "Series Dates", "sources", "seriesDates"),
            (view, "source.explorer.lotFile.bundled.header", "NARA Catalog Record", "sources", "bundledHeader"),
            (view, "source.explorer.lotFile.series", "File Series", "sources", "fileSeries"),
            (view, "source.explorer.namedSeries.series", "File Series", "sources", "fileSeries"),
            (view, "source.explorer.lotFile.access", "Access", "sources", "access"),
            (view, "source.explorer.lotFile.use", "Use", "sources", "use"),
            (view, "source.explorer.lotFile.extent", "Extent", "sources", "extent"),
            (view, "source.explorer.lotFile.heldAt", "Held At", "sources", "heldAt"),
            (view, "source.explorer.lotFile.findingAids", "Finding Aids", "sources", "findingAids"),
            (view, "source.explorer.lotFile.hmsMlr.series", "HMS/MLR Entry (series)", "sources", "hmsMlrSeries"),
            (view, "source.explorer.lotFile.hmsMlr.series.note",
             "These entry numbers identify the enclosing file series, not this specific file unit.", "sources", "hmsMlrSeriesNote"),
            (view, "source.explorer.lotFile.cite.note",
             "When requesting the original records from NARA, cite the HMS/MLR entry number together with the lot number — it is the identifier archives staff use to locate the series.",
             "sources", "lotCite"),
            (view, "source.explorer.lotFile.bundled.note",
             "Resolved from the bundled index — no API key required. Records may be described at the series level rather than digitized page-by-page.",
             "sources", "bundledNote"),
            (view, "source.explorer.nara.repository", "Repository", "sources", "repository"),
            (view, "source.explorer.nara.series", "Series", "sources", "series"),
            (view, "source.explorer.nara.lot", "Lot File", "sources", "lotFile"),
            (view, "source.explorer.nara.box", "Box", "sources", "box"),
            (view, "source.explorer.cia.job", "Job/Accession No.", "sources", "ciaJob"),
            (view, "source.explorer.cia.header", "CIA Research", "sources", "ciaHeader"),
            (view, "source.explorer.cia.crestLink", "Search CIA CREST for This Job Number", "sources", "ciaLink"),
            (view, "source.explorer.cia.crestLinkGeneral", "Browse CIA CREST Database", "sources", "ciaLinkGeneral"),
            (view, "source.explorer.cia.note",
             "CIA records are not in the NARA Catalog. The CREST database (cia.gov/readingroom) holds declassified CIA documents, including released operational files and historical collections.",
             "sources", "ciaNote"),
            (view, "source.explorer.presLib.typeValue", "Presidential Library", "sources", "libraryType"),
            (view, "source.explorer.presLib.library", "Library", "sources", "library"),
            (view, "source.explorer.presLib.collection", "Collection", "sources", "collection"),
            (view, "source.explorer.curatedLibrary.header", "Finding Aid", "sources", "findingAid"),
            (view, "source.explorer.curatedLibrary.catalog", "NARA Catalog Record", "sources", "catalogRecord"),
            (view, "source.explorer.nara.header", "NARA Catalog", "sources", "naraHeader"),
            (view, "source.explorer.nara.searchManually", "Search NARA Catalog Manually", "sources", "searchManually"),
            (view, "source.explorer.namedSeries.file", "File", "sources", "file"),
            (view, "source.explorer.foreignArchive.typeValue", "Foreign Government Archive", "sources", "foreignType"),
            (view, "source.explorer.foreignArchive.note",
             "Foreign government archives are not indexed in the NARA Catalog. Consult the archive directly for access.", "sources", "foreignNote"),
            (view, "source.explorer.published.typeValue", "Previously Published", "sources", "publishedType"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.note",
             "This document was previously published. Consult the cited publication for the original source.", "sources", "publishedNote"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.family.treatySeries",
             "Treaty Series (Department of State)", "sources", "name"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.family.eas",
             "Executive Agreement Series (Department of State)", "sources", "name"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.family.bulletin", "Department of State Bulletin", "sources", "name"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.family.publicPapers", "Public Papers of the Presidents", "sources", "name"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.link.treaties",
             "Open the U.S. treaties research guide (Library of Congress)", "sources", "link"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.link.bulletin", "Browse the Bulletin on the Internet Archive", "sources", "link"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.link.publicPapers", "Browse the Public Papers on GovInfo", "sources", "link"),
            (view, "source.explorer.unrecognized.typeValue", "Unrecognized Format", "sources", "unrecognizedType"),
            (view, "source.explorer.unrecognized.explanation",
             "The source note format was not recognized. Its raw text is shown under Source Note. Automated NARA Catalog resolution is unavailable for this entry.",
             "sources", "unrecognizedExplanation"),
            (view, "source.explorer.countrySeries.header.v2", "Digitized Department of State Records (pre-1906)", "sources", "countrySeries"),
            (view, "source.explorer.countrySeries.intro",
             "This document predates the 1906 Numerical File. Based on its dateline and FRUS chapter, it was likely filed in the digitized series below — open a roll and review the images for the document’s date.",
             "sources", "countrySeriesIntro"),
            (view, "source.explorer.noNote.header", "Archival Source", "sources", "noNote"),
            (view, "source.explorer.noNote.detail",
             "This document carries no archival source note, and its exact filing couldn’t be predicted from its dateline and FRUS chapter.",
             "sources", "noNoteDetail"),
            (view, "source.explorer.noNote.series.diplomatic",
             "Documents of this era are held in the country-arranged diplomatic series (Despatches and Instructions) at the National Archives, Record Group 59.",
             "sources", "diplomatic"),
            (view, "source.explorer.noNote.series.numerical",
             "Documents of this era are filed in the 1906–1910 Numerical File at the National Archives, Record Group 59, arranged by case number rather than by country or date.",
             "sources", "numerical"),
            (view, "source.explorer.related.header", "Archival Neighbors", "sources", "neighbours"),
            (view, "source.explorer.related.empty.noNeighbors",
             "No other indexed documents cite this archival source. Index more volumes to surface related documents.", "sources", "noNeighbors"),
            (view, "source.explorer.related.empty.subjectNumeric",
             "This source note cites the Subject-Numeric File. No other indexed document was matched to the same file. Index more volumes to surface related documents.",
             "sources", "subjectNumericNoNeighbors"),
            (view, "source.explorer.related.empty.subjectNumeric.unkeyed",
             "This source note cites the Subject-Numeric File, but not in a form the app can match on, so documents from the same file can’t be matched.",
             "sources", "subjectNumericUnkeyed"),
            (view, "source.explorer.related.empty.unmatched",
             "This source note doesn’t cite a recognized lot file, central file, or presidential library, so related documents can’t be matched.",
             "sources", "unmatched"),
            ("Search/SearchView.swift", "search.result.archivalNeighbors", "Archival Neighbors…", "sources", "allNeighbours"),
            (view, "source.explorer.collection.header", "Archival Collection", "sources", "collectionHeader"),
            (view, "source.explorer.collection.footer", "Matched against the bundled cross-volume collection authority.", "sources", "collectionFooter"),
            ("SourceExplorer/MacSourceExplorerView.swift", "source.explorer.collection.open", "View Collection", "sources", "openCollection"),
            (view, "source.explorer.unprinted.header", "Unprinted Material", "sources", "unprinted"),
            (view, "source.explorer.unprinted.inherited", "Carried from the previous note", "sources", "inherited"),
            ("FRUSCoreKit/SourceExplorer/CentralFilesClassifier.swift", "centralFiles.confidence.medium", "Possible", "sources", "possible"),
            ("FRUSCoreKit/Provenance/ProvenanceSource.swift", "provenance.source.frusText", "FRUS text", "sources", "label"),
            ("FRUSCoreKit/Provenance/ProvenanceSource.swift", "provenance.source.nara", "FRUS + NARA catalog", "sources", "label"),
            ("FRUSCoreKit/Provenance/ProvenanceSource.swift", "provenance.source.ohPeople", "FRUS + OH people data", "sources", "label"),
            ("FRUSCoreKit/Provenance/ProvenanceSource.swift", "provenance.source.stateSchedule", "FRUS + State Dept. schedule", "sources", "label"),
            ("Provenance/ProvenanceChip.swift", "provenance.chip.a11y.frusOnly", "Source: the FRUS volumes only.", "sources", "spoken"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.title", "Archival Neighbors", "archivalNeighbors", "title"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.scope.label", "Scope", "archivalNeighbors", "scope"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.scope.volume", "This volume", "archivalNeighbors", "volume"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.scope.subseries", "This subseries", "archivalNeighbors", "subseries"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.scope.all", "All volumes", "archivalNeighbors", "all"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.preparingIndex", "Preparing your index…", "archivalNeighbors", "preparing"),
            (view, "source.explorer.related.loading", "Searching indexed volumes…", "archivalNeighbors", "loading"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.empty", "No Archival Neighbors", "archivalNeighbors", "empty"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.empty.detail",
             "No documents in your indexed volumes cite this archival source — indexing more volumes may surface some.", "archivalNeighbors", "emptyDetail"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.empty.detail.scoped",
             "No documents in this scope cite this archival source — switch to All volumes to search the whole index.", "archivalNeighbors", "emptyDetailScoped"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.title", "Collection", "archivalCollection", "title"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.overview.header", "Archival Collection", "archivalCollection", "overview"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.repository", "Repository", "archivalCollection", "repository"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.recordGroup", "Record Group", "archivalCollection", "recordGroup"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.lot", "Lot File", "archivalCollection", "lot"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.aliases", "Also cited as", "archivalCollection", "aliases"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.header", "In Your Library", "archivalCollection", "local"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.loading", "Counting your indexed documents…", "archivalCollection", "localLoading"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.empty",
             "Nothing in your index cites this collection yet. Index more of its citing volumes to surface documents.", "archivalCollection", "localEmpty"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.footer",
             "Counted from your own indexed volumes — the series-wide list below is independent of what you have downloaded.", "archivalCollection", "localFooter"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.neighbors", "Show Archival Neighbors", "archivalCollection", "neighbours"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.neighbors.hint",
             "Lists your indexed documents drawn from this collection", "archivalCollection", "neighboursHint"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.showFewer", "Show fewer", "archivalCollection", "showFewer"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.row.hint", "Opens this volume in the browser", "archivalCollection", "volumeHint"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.children.header", "Sub-Series", "archivalCollection", "children"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors", "Archival Neighbors", "archivalCollection", "childNeighbours"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.help",
             "Show indexed documents drawn from this archival source", "archivalCollection", "childNeighboursHelp"),
            ("Browser/ArchivesBrowseView.swift", "browser.archives.collection.unavailable.title", "Collection Unavailable", "archivalCollection", "unavailable"),
            ("Browser/ArchivesBrowseView.swift", "browser.archives.collection.unavailable.detail",
             "This collection is not in the bundled archival authority.", "archivalCollection", "unavailableDetail"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.loading", "Loading sources…", "volumeSources", "loading"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.empty.title", "No Sources Listed", "volumeSources", "empty"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.empty.detail", "Index this volume to load its archival sources list.",
             "volumeSources", "emptyDetail"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.about.header", "About These Sources", "volumeSources", "about"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collections.header", "Archival Collections", "volumeSources", "collections"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.expandAll", "Expand All", "volumeSources", "expandAll"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collapseAll", "Collapse All", "volumeSources", "collapseAll"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.bibliography.header", "Published Sources", "volumeSources", "bibliography"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.catalog", "View in National Archives Catalog", "volumeSources", "catalog"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.catalog.help", "View this collection in the National Archives Catalog",
             "volumeSources", "catalogHelp"),
            // S22d's follow-up: the record's NARA Catalog link and its four sections, and the outline's affordances.
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.catalog.header", "NARA Catalog", "archivalCollection", "catalog"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.catalog.open", "View in National Archives Catalog",
             "archivalCollection", "catalogOpen"),
            ("SourceExplorer/CollectionDetailView.swift", "browser.sources.catalog.help", "View this collection in the National Archives Catalog",
             "archivalCollection", "catalogHelp"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.header", "Related Collections", "archivalCollection", "related"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.empty",
             "No other collection is cited alongside this one in two or more volumes.", "archivalCollection", "relatedEmpty"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.showFewer", "Show fewer", "archivalCollection", "showFewer"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.footer",
             "These collections appear alongside this one in the same volumes’ source lists. Ranking uses the overlap coefficient, so a broad umbrella record does not dominate. The link is at volume level: both collections fed the same compilation. It does not mean the same documents cite both.",
             "archivalCollection", "relatedFooter"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.timeline.header", "Cited Over Time", "archivalCollection", "timeline"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.timeline.x", "Coverage era", "archivalCollection", "timelineEra"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.timeline.y", "Citing volumes", "archivalCollection", "timelineVolumes"),
            ("SourceExplorer/CollectionDetailView.swift", "series.inspector.viewTable", "View as table", "archivalCollection", "viewTable"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.header", "Divided at NARA", "archivalCollection", "divided"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.oneOfThem",
             "The NARA Catalog link above points to one of them; the citation alone does not say which holds a given document.",
             "archivalCollection", "dividedOneOfThem"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.view", "View", "archivalCollection", "dividedView"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.header", "Pointed At, Not Printed", "archivalCollection", "unprinted"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.footer",
             "Counted from editors’ footnotes naming material FRUS did not print. A separate body of evidence from the counts above, which record where printed documents were drawn from — the two are never added together.",
             "archivalCollection", "unprintedFooter"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.showFewer", "Show fewer", "archivalCollection", "showFewer"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.row.hint", "Opens this volume in the browser",
             "archivalCollection", "volumeHint"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors", "Archival Neighbors", "volumeSources", "neighbours"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.help",
             "Show indexed documents drawn from this archival source", "volumeSources", "neighboursHelp"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.zero.help",
             "No documents in your indexed volumes cite this collection — indexing more volumes may surface some", "volumeSources", "neighboursZeroHelp"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.zero.accessibility",
             "Archival Neighbors — no documents in your indexed volumes cite this collection; indexing more volumes may surface some",
             "volumeSources", "neighboursZero"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collection.hint", "Opens the collection’s cross-volume detail",
             "volumeSources", "collectionHint"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume.hint", "Lists the other volumes that cite this collection",
             "volumeSources", "crossVolumeHint"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume.sheet.title", "Cross-Volume Provenance", "volumeSources", "crossVolumeTitle"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume.sheet.header", "Volumes Citing This Collection",
             "volumeSources", "crossVolumeHeader"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume.row.hint", "Opens this volume in the browser", "volumeSources", "volumeHint"),
            ("Browser/VolumeSourcesView.swift", "common.done", "Done", "volumeSources", "done"),
        ]
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let sources = NoteViewParityTests.Sources()
        for word in words {
            #expect(NoteViewParityTests.writes(try sources.app(word.file), word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(try NoteViewParityTests.block(word.block, of: copy).contains("\(word.web): '\(word.value)'"),
                    "copy.\(word.block).\(word.web) is \(word.value)")
        }
    }

    /// The neighbours' scopes over the fixture index, where frus1961-63v06's d3 has neighbours: All volumes and This
    /// volume list some, This volume's all of its volume, and neither the document itself; a Sources row's lot,
    /// anchored on the volume, lists only the volume's.
    @Test func theNeighboursScopesOverTheFixtures() async throws {
        let (all, volume, row) = try await ServedFixture.run { client, _ in
            func neighbours(_ query: String) async throws -> ArchivalNeighborsAnswer {
                try ServedFixture.decode(ArchivalNeighborsAnswer.self, try await client.execute(uri: "/api/v1/archival-neighbors?\(query)", method: .get))
            }
            return (try await neighbours("volumeId=frus1961-63v06&documentId=d3"),
                    try await neighbours("volumeId=frus1961-63v06&documentId=d3&scope=volume"),
                    try await neighbours("lotFile=66%20D%20204&anchor=frus1961-63v06"))
        }
        #expect(all.scope == "all" && !all.documents.isEmpty && all.totalCount >= all.documents.count)
        #expect(volume.scope == "volume" && !volume.documents.isEmpty && volume.documents.allSatisfy { $0.volumeId == "frus1961-63v06" })
        for list in [all, volume] {
            #expect(!list.documents.contains { $0.volumeId == "frus1961-63v06" && $0.documentId == "d3" })
        }
        #expect(row.scope == "volume" && !row.documents.isEmpty && row.documents.allSatisfy { $0.volumeId == "frus1961-63v06" })
    }

    /// A volume's Sources outline over the fixture index and the bundled files: the TEI's rows in its order, and the
    /// catalogue records the kit resolves them to, a lot's from the central files and a library's collection's from
    /// the library catalogue; and none for a volume without a Sources section.
    @Test func theOutlineOverTheFixtures() async throws {
        let (v06, ve09, nicaragua) = try await ServedFixture.run { client, _ in
            func outline(_ volume: String) async throws -> VolumeSourcesOutline {
                try ServedFixture.decode(VolumeSourcesOutline.self, try await client.execute(uri: "/api/v1/volumes/\(volume)/sources", method: .get))
            }
            return (try await outline("frus1961-63v06"), try await outline("frus1969-76ve09p1"), try await outline("frus1894Nicaragua"))
        }
        #expect(v06.rows.map(\.kind).filter { $0 == "prose" }.count == 2 && v06.rows.filter { $0.kind == "item" }.count == 15
                && v06.rows.filter { $0.kind == "bibliography" }.count == 10)
        #expect(v06.rows.first { $0.kind == "item" }?.text == "Department of State")
        let linked = v06.rows.compactMap { row in row.catalogURL.map { (row.text, $0) } }
        #expect(linked.map(\.0) == ["Presidential Correspondence: Lot 66 D 204", "Presidential Correspondence: Lot 77 D 163",
                                    "National Security Files", "President’s Appointment Books", "National Security File"])
        #expect(linked.map(\.1) == ["2538452", "622626", "1164", "1154", "567979"].map { "https://catalog.archives.gov/id/\($0)" })
        #expect(v06.rows.compactMap(\.entryNumbers) == [["A1 1590"], ["A1 5196"]])
        #expect(ve09.rows.filter { $0.kind == "item" }.count == 50
                && ve09.rows.compactMap(\.catalogURL) == ["https://catalog.archives.gov/id/388"])
        #expect(nicaragua.rows.isEmpty)
    }

    /// The app's format strings and interpolations, each a function in copy.ts that writes what the app writes: a
    /// `%lld` ungrouped, as `String(format:)` prints it, an interpolated count grouped, as a localized string's is.
    @Test func theAppsFormatsAreTheWebs() throws {
        let view = "SourceExplorer/SourceExplorerView.swift"
        let formats: [(file: String, key: String, value: String, block: String, web: String)] = [
            ("SourceExplorer/ClassificationChip.swift", "classification.chip.accessibility %@", "Classification markings: %@", "sources",
             "classification: (marking: string) => `Classification markings: ${marking}`,"),
            ("SourceExplorer/ConfidenceChip.swift", "confidence.chip.accessibility %@", "Confidence: %@", "sources",
             "confidence: (label: string) => `Confidence: ${label}`,"),
            (view, "source.explorer.related.matchKey %@", "Matching archival source: %@", "sources",
             "matchKey: (key: string) => `Matching archival source: ${key}`,"),
            (view, "source.explorer.collection.cited %lld", "Cited in %lld volumes across the series", "sources",
             "collectionCited: (count: number) => `Cited in ${count} volumes across the series`,"),
            (view, "source.explorer.related.overflow", #"\(relatedTotalCount - relatedDocs.count) more documents not shown"#, "sources",
             "neighboursMore: (count: number) => `${count.toLocaleString('en-US')} more documents not shown`,"),
            (view, "source.explorer.numericalFile.found",
             #"These digitized rolls hold File No. \(fileIdentifier). Open one and review the images page by page — documents are filed in numeric order by case."#,
             "sources",
             "numericalFound: (fileIdentifier: string) => `These digitized rolls hold File No. ${fileIdentifier}. Open one and review the images page by page — documents are filed in numeric order by case.`,"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.lookFor", #"Look for \(designation) in this publication."#, "sources",
             "publishedLookFor: (designation: string) => `Look for ${designation} in this publication.`,"),
            ("SourceExplorer/ArchivalNeighborsSheet.swift", "archivalNeighbors.overflow %lld",
             "%lld more share this source — open Source Explorer to see them all.", "archivalNeighbors",
             "overflow: (count: number) => `${count} more share this source — open Source Explorer to see them all.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.aliases.more %lld", "%lld more variant forms", "archivalCollection",
             "aliasesMore: (count: number) => `${count} more variant forms`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.counts %lld %lld",
             "%lld documents in %lld of your indexed volumes cite this collection.", "archivalCollection",
             "localCounts: (documents: number, volumes: number) => `${documents} documents in ${volumes} of your indexed volumes cite this collection.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.header %lld", "Cited Across the Series (%lld volumes)", "archivalCollection",
             "volumes: (count: number) => `Cited Across the Series (${count} volumes)`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.showAll %lld", "Show all %lld volumes", "archivalCollection",
             "showAllVolumes: (count: number) => `Show all ${count} volumes`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.child.volumes %lld", "Cited in %lld volumes", "archivalCollection",
             "childVolumes: (count: number) => `Cited in ${count} volumes`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.lotFile.series %@", "File Series: %@", "volumeSources",
             "fileSeries: (title: string) => `File Series: ${title}`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.lotFile.hmsMlr %@", "HMS/MLR Entry: %@", "volumeSources",
             "entryNumbers: (numbers: string) => `HMS/MLR Entry: ${numbers}`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.lotFile.hmsMlr.series %@", "HMS/MLR Entry (series): %@", "volumeSources",
             "seriesEntryNumbers: (numbers: string) => `HMS/MLR Entry (series): ${numbers}`,"),
            // S22d's follow-up: the record's NARA Catalog link and its four sections, and the outline's affordances.
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.catalog.naid %@",
             "NAID %@ — resolved offline from the bundled index; no API key required.", "archivalCollection",
             "catalogNAID: (naId: string) => `NAID ${naId} — resolved offline from the bundled index; no API key required.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.shared %lld", "%lld shared vols", "archivalCollection",
             "relatedShared: (count: number) => `${count} shared vols`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.overlap.value %@", "Overlap %@", "archivalCollection",
             "relatedOverlap: (percent: string) => `Overlap ${percent}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.showAll %lld", "Show all %lld related collections",
             "archivalCollection", "relatedShowAll: (count: number) => `Show all ${count} related collections`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.timeline.caption %@",
             "Citing volumes by coverage era (the citing-volume list × the manifest’s date ranges). %@", "archivalCollection",
             "timelineCaption: (narrative: string) => `Citing volumes by coverage era (the citing-volume list × the manifest’s date ranges). ${narrative}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.timeline.exportTitle %@", "%@ — cited over time", "archivalCollection",
             "timelineTitle: (name: string) => `${name} — cited over time`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.intro %lld",
             "NARA later distributed material cited as this lot across %lld catalog series.", "archivalCollection",
             "dividedIntro: (count: number) => `NARA later distributed material cited as this lot across ${count} catalog series.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.naid %@", "NAID %@", "archivalCollection",
             "dividedNAID: (naId: string) => `NAID ${naId}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.entries %@", "Entry %@", "archivalCollection",
             "dividedEntries: (entries: string) => `Entry ${entries}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.footer %lld",
             "From the bundled lot-claimants index — %lld lots series-wide are claimed by more than one NARA series. Offline; no API key required.",
             "archivalCollection",
             "dividedFooter: (count: number) => `From the bundled lot-claimants index — ${count} lots series-wide are claimed by more than one NARA series. Offline; no API key required.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.counts %lld %lld",
             "FRUS editors point at unprinted material here %lld times, across %lld volumes.", "archivalCollection",
             "unprintedCounts: (total: number, volumes: number) => `FRUS editors point at unprinted material here ${total} times, across ${volumes} volumes.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.showAll %lld", "Show all %lld volumes", "archivalCollection",
             "showAllVolumes: (count: number) => `Show all ${count} volumes`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.lotFile.divided %lld",
             "NARA divides this lot across %lld series — open Collection to see them.", "volumeSources",
             "divided: (count: number) => `NARA divides this lot across ${count} series — open Collection to see them.`,"),
            // Its two forms since L110 (FRUS-Explorer#2185), as `CountCopy.phrase` chooses them, the number grouped.
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.count.accessibility.one",
             "Archival Neighbors, %@ indexed document", "volumeSources",
             "neighboursCountOne: (count: string) => `Archival Neighbors, ${count} indexed document`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.count.accessibility.many",
             "Archival Neighbors, %@ indexed documents", "volumeSources",
             "neighboursCountMany: (count: string) => `Archival Neighbors, ${count} indexed documents`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collection", #"Collection · cited in \(authority.volumeIds.count) volumes"#,
             "volumeSources", "collection: (count: number) => `Collection · cited in ${count.toLocaleString('en-US')} volumes`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume", #"Cited in \(crossVolume.volumeIds.count) volumes"#,
             "volumeSources", "crossVolume: (count: number) => `Cited in ${count.toLocaleString('en-US')} volumes`,"),
        ]
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let sources = NoteViewParityTests.Sources()
        for format in formats {
            #expect(NoteViewParityTests.writes(try sources.app(format.file), format.key, format.value), "\(format.file) writes \(format.key) as \(format.value)")
            #expect(try NoteViewParityTests.block(format.block, of: copy).contains(NoteViewParityTests.flattened(format.web)),
                    "copy.\(format.block) holds \(format.web)")
        }
        // The two multi-line literals, the scans' and the custody's, word for word, and the central files' type.
        let app = try sources.app(view)
        let block = try NoteViewParityTests.block("sources", of: copy)
        NoteViewParityTests.expect(app, holds: [
            #"\(ranges.count) scanned file ranges contain \(fileIdentifier). \ They are listed narrowest first. NARA digitized this file in \ overlapping sets, so the widest range is not wrong. The \ narrowest is simply the most specific."#,
            #"NARA has scanned \(count) file ranges in decimal class \(cls), \ but none of them covers \(fileIdentifier). The scans for this \ file are partial."#,
            #"\(repository) is not a National Archives repository, so the NARA \ Catalog has no record of this collection. A search on the \ collection name alone can return results that look authoritative but \ are not. None are shown here."#,
            #"defaultValue: "State Dept. Central Files (\(recordGroup.replacingOccurrences(of: "RG-", with: "RG ")))")"#,
            #"value: "National Archives and Records Administration""#, #"value: "Central Intelligence Agency""#,
        ], file: "SourceExplorerView.swift")
        NoteViewParityTests.expect(block, holds: [
            "scansMultiple: (count: number, fileIdentifier: string) => `${count.toLocaleString('en-US')} scanned file ranges contain ${fileIdentifier}. They are listed narrowest first. NARA digitized this file in overlapping sets, so the widest range is not wrong. The narrowest is simply the most specific.`,",
            "scansClassOnly: (count: number, decimalClass: string, fileIdentifier: string) => `NARA has scanned ${count.toLocaleString('en-US')} file ranges in decimal class ${decimalClass}, but none of them covers ${fileIdentifier}. The scans for this file are partial.`,",
            "outsideCustody: (repository: string) => `${repository} is not a National Archives repository, so the NARA Catalog has no record of this collection. A search on the collection name alone can return results that look authoritative but are not. None are shown here.`,",
            "centralFilesType: (recordGroup: string) => `State Dept. Central Files (${recordGroup})`,",
            "nara: 'National Archives and Records Administration',", "cia: 'Central Intelligence Agency',",
        ], file: "copy.ts")
        // The chips' spoken words: the app's sentences over the kit's partners.
        let chip = try sources.app("Provenance/ProvenanceChip.swift")
        #expect(NoteViewParityTests.writes(chip, "provenance.chip.a11y.joined %@", "Source: FRUS joined to %@."))
        let kit = try sources.app("FRUSCoreKit/Provenance/ProvenanceSource.swift")
        for (key, partner) in [("provenance.partner.nara", "the National Archives catalog"),
                               ("provenance.partner.ohPeople", "the Office of the Historian's working data for people (its HistoryAtState/people repository) and its Principal Officers and Chiefs of Mission"),
                               ("provenance.partner.stateSchedule", "the State Department's decimal classification schedule")] {
            #expect(NoteViewParityTests.writes(kit, key, partner), "the kit writes \(key)")
            #expect(block.contains(NoteViewParityTests.flattened("Source: FRUS joined to \(partner).")), "copy.sources speaks \(key)")
        }
        // The two reasons the pre-1906 section gives of "this device", said of this server.
        let classifier = try sources.app("FRUSCoreKit/SourceExplorer/CentralFilesClassifier.swift")
        for (reason, said) in [
            ("documentNotIndexed", "Not checked — this document is not in the search index on this device, so its dateline and FRUS chapter could not be read."),
            ("noVolumeStructure", "Not checked — this volume’s chapters are not in the search index on this device, and the chapter is what names the country."),
        ] {
            #expect(NoteViewParityTests.writes(classifier, "source.explorer.countrySeries.state.notChecked.\(reason)", said))
            #expect(block.contains("\(reason): '\(said.replacingOccurrences(of: "on this device", with: "on this server"))'"), "copy.sources.notChecked.\(reason)")
        }
    }

    /// The view code the server and the browser app mirror, held to the app's source: the iOS view's sections and
    /// their conditions, the neighbours sheet's scopes and queries, the collection page's caps, and the published-source
    /// guidance's links and freshness.
    @Test func theMirrorsAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let view = try sources.app("SourceExplorer/SourceExplorerView.swift")
        NoteViewParityTests.expect(view, holds: [
            "if let subjectNumeric = Self.subjectNumericCitation(parsed: parsed, note: rawSourceNote, documentDay: documentDay) {",
            "if let fileIdentifier, let year = effectiveYear, (1906...1910).contains(year) { numericalFileSection(fileIdentifier: fileIdentifier) }",
            #"if recordGroup == "RG-59" || recordGroup == "59" { centralFilesPeriodSection(fileIdentifier: fileIdentifier) }"#,
            "if ParisPeaceRecords.applies(recordGroup: recordGroup) { parisPeaceSection() }",
            "if let fileIdentifier { digitizedScansSection(fileIdentifier: fileIdentifier) }",
            "let curatedRG = CuratedLotResolutionsStore.shared?.recordGroup(forRawLot: lotNumber) let effectiveRG = curatedRG ?? recordGroup",
            #"let rg = effectiveRG ?? "RG-59" if rg == "RG-84" { return client.resolveRG84LotFile(lotNumber: lotNumber) } return client.resolveRG59CentralFiles(fileIdentifier: "Lot \(lotNumber)")"#,
            #"let fb = client.resolveRG59CentralFiles(fileIdentifier: [series, lotFile].compactMap { $0 }.joined(separator: " "))"#,
            "if libraryOutcome.isHit { offlineLibrarySection(libraryOutcome) } else if NARACustody.mayQueryCatalog(forRepository: library) {",
            "let fallback = client.libraryFallbackURL(libraryName: library)",
            "if let curated = CuratedLibraryResolutionsStore.shared?.resolution( repository: library, collection: collection, subCollection: CuratedLibraryResolutions.subCollection( inNote: rawSourceNote, afterCollection: collection)) {",
            "if curated == nil { Text(NamedFileSeriesRouting.explainer(seriesName: seriesName))",
            "if NamedFileSeriesRouting.offersStateRecordsLink(seriesName: seriesName) {",
            "if let outcome = CuratedLotResolutionsStore.shared?.outcome(forSeriesName: seriesName) { curatedLotSection(outcome) }",
            "if let routing = NamedFileSeriesRouting.routing(forSeriesName: seriesName) { namedSeriesRoutingSection(routing) }",
            "switch cards?.bundled { case .divided(let divided)?: curatedLotSection(divided) case .single(let entry)?: bundledLotSection(entry) case nil: EmptyView() }",
            "if !entry.isSeriesLevel, let seriesTitle = entry.displaySeriesTitle {",
            "if facts.isUseRestricted, let use = facts.useStatus {",
            #"? access : "\(access) — \(facts.accessRestrictions.joined(separator: ", "))""#,
            "if let entries = entry.hmsMlrEntryNumbers, !entries.isEmpty {",
            "} else if let seriesEntries = entry.seriesHmsMlrEntryNumbers, !seriesEntries.isEmpty {",
            "if citation.handbooks.count == 1, let handbook = citation.handbooks.first {",
            "switch countrySeriesOutcome { case .resolved: countrySeriesSection case .loading, .notChecked, .noMatch, .notApplicable: if !hasSourceNote { noSourceNoteSection } }",
            // The kit's line above the document's own rolls, under the section's opening line and before the serial
            // (FRUS-Explorer#1976, #2071), which the server sends as `rollsNote` (PLAN's S35a).
            "the images for the document’s date.\")) .font(.caption) .foregroundStyle(.secondary) if let rollsNote = resolution?.documentRollsNote {",
            "Text(rollsNote) .font(.caption) .foregroundStyle(.secondary) } if case .resolved(_, let serialLabel) = countrySeriesOutcome,",
            "countryResolutions.contains { $0.part.isEnclosure }",
            "case ..<1906:", "case 1906...1910:",
            "if hasSourceNote, let parsed { provenanceSection(parsed: parsed) }",
            "if let marking = IndexingPipeline.classificationMarking( sourceNote: rawSourceNote, stored: indexedClassification) {",
            "let row = DocumentHeaderDisplay.numberedRow(header: doc.header, number: doc.documentNumber)",
            "Text(row.title.isEmpty ? doc.documentId : row.title)",
            "if relatedTotalCount > relatedDocs.count {",
        ], file: "SourceExplorerView.swift")
        let server = try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/SourceExplorer.swift")
        NoteViewParityTests.expect(server, holds: [
            "if let subjectNumeric = SourceExplorerPanels.subjectNumericCitation(parsed: parsed, note: note, documentDay: resolution.documentDay) {",
            "if let fileIdentifier, let year, (1906...1910).contains(year) {",
            #"if recordGroup == "RG-59" || recordGroup == "59" {"#,
            "if ParisPeaceRecords.applies(recordGroup: recordGroup) {",
            "let curatedRG = resources.sourceExplorer(\\.curatedLots)?.recordGroup(forRawLot: lotNumber) let effectiveRG = curatedRG ?? recordGroup",
            #"let fallback: URL = (effectiveRG ?? "RG-59") == "RG-84" ? client.resolveRG84LotFile(lotNumber: lotNumber) : client.resolveRG59CentralFiles(fileIdentifier: "Lot \(lotNumber)")"#,
            #"let fallback = client.resolveRG59CentralFiles(fileIdentifier: [series, lotFile].compactMap { $0 }.joined(separator: " "))"#,
            "if outcome.isHit { panels.append(offlineLibraryPanel(outcome)) } else if NARACustody.mayQueryCatalog(forRepository: library) {",
            "subCollection: CuratedLibraryResolutions.subCollection(inNote: note, afterCollection: collection)) {",
            "if curated == nil { provenance.explainer = NamedFileSeriesRouting.explainer(seriesName: seriesName) if NamedFileSeriesRouting.offersStateRecordsLink(seriesName: seriesName) {",
            "case .divided(let divided)?: panels.append(curatedPanel(divided)) case .single(let entry)?:",
            "if !entry.isSeriesLevel { lot.seriesTitle = entry.displaySeriesTitle }",
            "if facts.isUseRestricted, let use = facts.useStatus {",
            "if let entries = entry.hmsMlrEntryNumbers, !entries.isEmpty {",
            "} else if let seriesEntries = entry.seriesHmsMlrEntryNumbers, !seriesEntries.isEmpty {",
            "let showsPartLabels = homes.contains { $0.part.isEnclosure }",
            "return SourceExplorerAnswer.CountrySeries( rollsNote: resolution.documentRollsNote,",
            #"case ..<1906: section.predictedSeries = "diplomatic" case 1906...1910: section.predictedSeries = "numerical""#,
            "let provenance = hasSourceNote ? panels.provenance(parsed) : []",
            "? IndexingPipeline.classificationMarking(sourceNote: note, stored: resolution.storedClassification) : nil,",
            "let row = DocumentHeaderDisplay.numberedRow(header: document.header, number: document.documentNumber)",
            "title: row.title.isEmpty ? document.documentId : row.title,",
        ], file: "SourceExplorer.swift")
        // The catalogue query each citation names, which PLAN's S22e runs: `load()`'s choice in the app, and the
        // route the server's NARA Catalog panel names for it.
        NoteViewParityTests.expect(view, holds: [
            "if CollectionKeying.isSubjectNumericCitation(parsed: note, note: rawSourceNote) { return }",
            #"let rgToUse = (rg ?? "RG-59").replacingOccurrences(of: "RG-", with: "") await fetchResults { try await client.resolveLotFileVariants(lotNumber: lotNumber, recordGroup: rgToUse) }"#,
            "if let lot { let rgToUse = rg.replacingOccurrences(of: \"RG-\", with: \"\") await fetchResults { try await client.resolveLotFileVariants(lotNumber: lot, recordGroup: rgToUse) }",
            "await fetchResults { try await client.searchByRecordGroup(rg, keywords: keywords, maxResults: 5) }",
            "guard NARACustody.mayQueryCatalog(forRepository: library) else { return }",
            "guard !libraryOutcome.suppressesLiveQuery else { return }",
        ], file: "SourceExplorerView.swift")
        NoteViewParityTests.expect(try sources.app("FRUSCoreKit/SourceExplorer/PresidentialLibraryOutcome.swift"), holds: [
            "public var suppressesLiveQuery: Bool { isHit }",
        ], file: "PresidentialLibraryOutcome.swift")
        NoteViewParityTests.expect(server, holds: [
            #"+ [catalogPanel(route: "lotVariants", fallback: fallback)]"#,
            #"+ [catalogPanel(route: lotFile != nil ? "lotVariants" : "recordGroup", fallback: fallback)]"#,
            #"panels.append(catalogPanel(route: "presidentialMaterials", fallback: client.libraryFallbackURL(libraryName: library)))"#,
        ], file: "SourceExplorer.swift")

        // The web's halves: a bundled lot's rows, the handbook rule and the access row, and the pre-1906 section's roll
        // note under its opening line (PLAN's S35a).
        let page = try sources.web("sources/SourcesScreen.tsx")
        NoteViewParityTests.expect(page, holds: [
            "<Caption>{words.countrySeriesIntro}</Caption> {series.rollsNote && <Caption>{series.rollsNote}</Caption>}",
            "{handbooks.length === 1 && handbooks[0] ? (",
            "const seriesEntries = !entries && lot.seriesEntryNumbers && lot.seriesEntryNumbers.length > 0 ? lot.seriesEntryNumbers : undefined;",
            "{(entries || seriesEntries) && <Caption>{words.lotCite}</Caption>}",
            "{neighbours.totalCount > shown.length && <p className=\"se-dates\">{words.neighboursMore(neighbours.totalCount - shown.length)}</p>}",
        ], file: "SourcesScreen.tsx")
        NoteViewParityTests.expect(view, holds: [
            "if entry.hmsMlrEntryNumbers?.isEmpty == false || entry.seriesHmsMlrEntryNumbers?.isEmpty == false {",
        ], file: "SourceExplorerView.swift")

        // The neighbours sheet: its scopes, its defaults and its queries, and the server's.
        let sheet = try sources.app("SourceExplorer/ArchivalNeighborsSheet.swift")
        NoteViewParityTests.expect(sheet, holds: [
            "guard let anchorVolumeId else { return [.allIndexed] } var scopes: [NeighborScope] = [.volume(anchorVolumeId)] if let key = anchorSubseriesKey, subseriesMembers(key).count > 1 { scopes.append(.subseries(key: key, anchorVolumeId: anchorVolumeId)) } scopes.append(.allIndexed)",
            "case .allIndexed: return nil case .volume(let v): return [v] case .subseries(let key, _): let members = subseriesMembers(key) return members.isEmpty ? nil : Set(members)",
            "case .volumeSource: return anchorVolumeId.map { .volume($0) } ?? .allIndexed case .document, .collection, .decimalClass: return .allIndexed",
            "guard aliasLot != nil || !aliasNames.isEmpty else { return nil } return .init(lotFileNorm: aliasLot, names: aliasNames)",
            "names: [record.name] + record.aliases)",
            "forLotFile: nil, recordGroup: nil, series: nil, repository: nil, decimalClass: cls,",
            "Text(doc.header.isEmpty ? doc.documentId : doc.header)",
            "if totalCount > docs.count {",
        ], file: "ArchivalNeighborsSheet.swift")
        let neighbours = try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/ArchivalNeighbors.swift")
        NoteViewParityTests.expect(neighbours, holds: [
            "let offered = asked.anchorVolumeId.map { RelatedDocumentsRoutes.scopes(for: $0, resources: resources) } ?? [.all]",
            "case .volumeSource: return anchorVolumeId == nil ? .all : .volume case .document, .collection, .decimalClass: return .all",
            "guard aliasLot != nil || !aliasNames.isEmpty else { return nil } return .init(lotFileNorm: aliasLot, names: aliasNames)",
            "names: [record.name] + record.aliases)",
            "forLotFile: nil, recordGroup: nil, series: nil, repository: nil, decimalClass: cls,",
            "title: $0.header.isEmpty ? $0.documentId : $0.header,",
        ], file: "ArchivalNeighbors.swift")
        // Related Documents' mirror of the same scope rule, which the neighbours' route reads.
        NoteViewParityTests.expect(try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/RelatedDocuments.swift"), holds: [
            "var scopes: [RelatedScope] = [.volume] if let key = subseriesKey(of: volumeId, resources: resources), resources.manifest.filter({ $0.subseries == key }).count > 1 { scopes.append(.subseries) } scopes.append(.all)",
        ], file: "RelatedDocuments.swift")

        // The collection page's caps and sections, and the web's.
        let detail = try sources.app("SourceExplorer/CollectionDetailView.swift")
        NoteViewParityTests.expect(detail, holds: [
            "private static let aliasDisplayCap = 6",
            "ForEach(record.aliases.prefix(Self.aliasDisplayCap), id: \\.self) { alias in",
            "lotFileNorm: record.lotFileNorm, repository: record.repository, recordGroup: record.recordGroup, names: [record.name] + record.aliases",
            #"value: "RG \(rg)""#,
        ], file: "CollectionDetailView.swift")
        let record = try sources.web("sources/CollectionScreen.tsx")
        NoteViewParityTests.expect(record, holds: [
            "export const aliasDisplayCap = 6;", "collection.aliases.slice(0, aliasDisplayCap)",
        ], file: "CollectionScreen.tsx")

        // S22d's follow-up: the record's sections, their order and conditions, and what each row shows, in the app's
        // view, the server and the browser. The capped lists' cap is the kit's own, `CollectionRelations.previewRowCap`,
        // which the server sends.
        NoteViewParityTests.expect(detail, holds: [
            "overviewSection if showsCatalogLink { catalogSection } localSection if record.volumeIds.count >= CollectionRelations.minimumSharedVolumes { relatedCollectionsSection } if !timeline.isEmpty { citedOverTimeSection } if let claimants = dividedLotClaimants { dividedAtNARASection(claimants) } if unprintedPointers.total > 0 { unprintedPointersSection } citingVolumesSection if !record.children.isEmpty { subSeriesSection }",
            "record.url != nil && CentralFilesIndexStore.shared?.isUntrustworthyNAID(record.naId) != true",
            "if let url = record.url {", "if let naId = record.naId { Text(String(format: String(localized: \"collection.detail.catalog.naid %@\",",
            "guard let index = CollectionAuthorityStore.shared else { return [RelatedCollection]() } return CollectionRelations.related(to: focus, in: index.collections)",
            "if related.isEmpty {", "Array(related.prefix(CollectionRelations.previewRowCap))", "if related.count > CollectionRelations.previewRowCap {",
            #"let parts = [record.repository, record.recordGroup.map { "RG \($0)" }].compactMap { $0 } return parts.isEmpty ? nil : parts.joined(separator: " · ")"#,
            "let fraction = min(max(overlap, 0), 1)", ".frame(width: max(2, 56 * fraction), height: 4)",
            "item.overlap.formatted(.percent.precision(.fractionLength(0)))",
            "guard let entry = appState.manifestStore.entry(forVolumeId: volumeId) else { return nil } return CollectionRelations.midpointYear(earliest: entry.dateRange.earliest, latest: entry.dateRange.latest)",
            "detail.record(timeline: CollectionRelations.citedOverTime(volumeMidpoints: midpoints),",
            "CollectionRelations.timelineNarrative(for: timeline)))",
            "bucket.era.shortLabel),", #"rowCells: timeline.map { [$0.era.fullLabel, "\($0.volumeCount)"] })"#,
            "guard let lot = record.lotFileNorm else { return nil } return LotClaimantsIndexStore.shared?.claimants(forRawLot: lot)",
            "Int64(claimants.count)))", "if let naId = record.naId, claimants.contains(where: { $0.naId == naId }) {",
            #"var parts = [String(format: String(localized: "collection.detail.divided.naid %@", defaultValue: "NAID %@"), claimant.naId)] if let rg = claimant.recordGroup { parts.append("RG \(rg)") } if let dates = claimant.dateRange { parts.append(dates) } return parts.joined(separator: " · ")"#,
            "if let entries = claimant.hmsMlrEntryNumbers, !entries.isEmpty {", #"entries.joined(separator: ", ")))"#,
            "if let url = URL(string: claimant.catalogURL) {", "Int64(LotClaimantsIndexStore.shared?.lots.count ?? 0)))",
            "return (index.referenceCount(forCollectionId: record.id), index.volumeCounts(forCollectionId: record.id))",
            "Int64(pointers.total), Int64(pointers.volumes.count)))",
            "Array(pointers.volumes.prefix(CollectionRelations.previewRowCap)),", "if pointers.volumes.count > CollectionRelations.previewRowCap {",
            "Text(appState.manifestStore.entry(forVolumeId: entry.volumeId)?.displayTitle ?? entry.volumeId)", "Text(verbatim: entry.count.formatted(.number))",
            "Array(record.volumeIds.prefix(CollectionRelations.previewRowCap))", "if record.volumeIds.count > CollectionRelations.previewRowCap {",
        ], file: "CollectionDetailView.swift")
        NoteViewParityTests.expect(try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/ArchivalCollection.swift"), holds: [
            "previewRowCap: CollectionRelations.previewRowCap)",
            "let showsCatalogLink = record.url != nil && archival.centralFiles?.isUntrustworthyNAID(record.naId) != true",
            "if showsCatalogLink, let url = record.url { answer.catalog = .init(url: url.absoluteString, naId: record.naId) }",
            "if record.volumeIds.count >= CollectionRelations.minimumSharedVolumes {",
            "resources.collectionAuthority.map { CollectionRelations.related(to: record, in: $0.collections) } ?? []",
            "guard let entry = resources.volume(volumeId) else { return nil } return CollectionRelations.midpointYear(earliest: entry.dateRange.earliest, latest: entry.dateRange.latest)",
            "let timeline = CollectionRelations.citedOverTime(volumeMidpoints: midpoints) if !timeline.isEmpty {",
            "narrative: CollectionRelations.timelineNarrative(for: timeline))",
            "if let lot = record.lotFileNorm, let claimants = archival.claimants?.claimants(forRawLot: lot) {",
            "catalogURL: URL(string: $0.catalogURL) == nil ? nil : $0.catalogURL)",
            "includesRecordsNAID: record.naId.map { naId in claimants.contains(where: { $0.naId == naId }) } ?? false,",
            "dividedLots: archival.claimants?.lots.count ?? 0)",
            "let total = index.referenceCount(forCollectionId: record.id) if total > 0 {",
            "index.volumeCounts(forCollectionId: record.id).map {",
        ], file: "ArchivalCollection.swift")
        NoteViewParityTests.expect(record, holds: [
            "const cap = collection.previewRowCap;",
            "{collection.catalog.naId && <p className=\"se-caption\">{words.catalogNAID(collection.catalog.naId)}</p>}",
            "{collection.related.length === 0 ? (", "collection.related.slice(0, cap)", "{collection.related.length > cap && (",
            "<span className=\"se-meter\" aria-hidden=\"true\">", "{words.relatedOverlap(overlapPercent(item.overlap))}",
            "{collection.divided.includesRecordsNAID && <p className=\"se-caption\">{words.dividedOneOfThem}</p>}",
            "{claimant.entryNumbers && claimant.entryNumbers.length > 0 && (", "words.dividedEntries(claimant.entryNumbers.join(', '))",
            "collection.pointers.volumes.slice(0, cap)", "{collection.pointers.volumes.length > cap && (",
            "<span className=\"se-count\">{volume.count.toLocaleString('en-US')}</span>",
            "collection.volumes.slice(0, cap)", "{collection.volumes.length > cap && (",
            "{era.shortLabel}", "<th scope=\"row\">{era.fullLabel}</th>", "<td>{era.volumeCount}</td>",
        ], file: "CollectionScreen.tsx")
        // The sections in the view's order on the page.
        let order = ["title={words.overview}", "title={words.catalog}", "title={words.local}", "title={words.related}",
                     "title={words.timeline}", "title={words.divided}", "title={words.unprinted}", "title={words.volumes(", "title={words.children}"]
        let places = order.map { record.range(of: $0)?.lowerBound }
        #expect(places.allSatisfy { $0 != nil } && zip(places, places.dropFirst()).allSatisfy { $0! < $1! }, "CollectionScreen.tsx draws the sections in the view's order")
        NoteViewParityTests.expect(try sources.web("sources/sourcesRules.ts"), holds: [
            "const parts = [record.repository, record.recordGroup && `RG ${record.recordGroup}`].filter((part): part is string => !!part); return parts.length > 0 ? parts.join(' · ') : undefined;",
            "return overlap.toLocaleString('en-US', { style: 'percent', minimumFractionDigits: 0, maximumFractionDigits: 0, roundingMode: 'halfEven' });",
            "const fraction = Math.min(Math.max(overlap, 0), 1); return Math.max(2, 56 * fraction);",
            "const parts = [copy.archivalCollection.dividedNAID(claimant.naId)]; if (claimant.recordGroup) parts.push(`RG ${claimant.recordGroup}`); if (claimant.dateRange) parts.push(claimant.dateRange); return parts.join(' · ');",
            "if (count === 0) return words.neighboursZero; if (count !== undefined) return counted(count, words.neighboursCountOne, words.neighboursCountMany); return words.neighbours;",
        ], file: "sourcesRules.ts")

        // The published-source guidance: its links, the day they were confirmed, and how long they stay fresh.
        let table = try sources.app("SourceExplorer/PublishedSourceLinkTable.swift")
        // The repository facts are FRUSCoreKit's since S26b's pin move (S30a, FRUS-Explorer#1981), public and unchanged.
        let facts = try sources.app("FRUSCoreKit/TripPacket/RepositoryFactTable.swift")
        NoteViewParityTests.expect(table, holds: [
            #"url: "https://guides.loc.gov/researching-treaties-and-international-agreements","#,
            #"url: "https://archive.org/details/pub_department-of-state-bulletin","#,
            #"url: "https://www.govinfo.gov/app/collection/PPP","#,
            "year: 2026, month: 11, day: 20).date",
            "if link.isStale(), let checked = link.verifiedDate {",
        ], file: "PublishedSourceLinkTable.swift")
        NoteViewParityTests.expect(facts, holds: ["static let freshnessWindow: TimeInterval = 180 * 24 * 60 * 60"], file: "RepositoryFactTable.swift")
        NoteViewParityTests.expect(try sources.web("sources/sourcesRules.ts"), holds: [
            "treatySeries: 'https://guides.loc.gov/researching-treaties-and-international-agreements',",
            "stateBulletin: 'https://archive.org/details/pub_department-of-state-bulletin',",
            "publicPapers: 'https://www.govinfo.gov/app/collection/PPP',",
            "export const publishedLinksConfirmed = Date.UTC(2026, 10, 20);",
            "const freshnessWindow = 180 * 24 * 60 * 60 * 1000;",
            "return restrictions && restrictions.length > 0 ? `${status} — ${restrictions.join(', ')}` : status;",
            "const parts = [series.entryNumber, series.dateRange].filter((part): part is string => !!part);",
            "return parts.length > 0 ? parts.join(' · ') : undefined;",
        ], file: "sourcesRules.ts")
        // A volume's Sources outline: the view's rows, its tree and its control, the server's and the web's.
        let outline = try sources.app("Browser/VolumeSourcesView.swift")
        NoteViewParityTests.expect(outline, holds: [
            "let resolution = ArchivalResolver.frontMatterResolution( recordGroup: entry.recordGroup, lotFile: entry.lotFile, entryText: entry.rawText, repository: entry.repository)",
            "if let url = resolution?.url {",
            "if let note = entry.note, !note.isEmpty {",
            "if !resolution.isSeriesLevel, let seriesTitle = resolution.displaySeriesTitle {",
            "if let entries = resolution.hmsMlrEntryNumbers, !entries.isEmpty {",
            "} else if let seriesEntries = resolution.seriesHmsMlrEntryNumbers, !seriesEntries.isEmpty {",
            #"entries.joined(separator: ", ")"#, #"seriesEntries.joined(separator: ", ")"#,
            "if item.depth < depth { break }",
            "let children = build(items, &index, depth: item.depth + 1)",
            "nodes.append(SourceTreeNode(entry: item, children: children.isEmpty ? nil : children))",
            "guard let children = node.children, !children.isEmpty else { continue }",
            "collectionTree = Self.buildTree(entries.filter { $0.kind == .item }) expandedNodes = Self.expandableIDs(collectionTree)",
            "if hasExpandableNodes {",
            "expandedNodes = allExpanded ? [] : Self.expandableIDs(collectionTree)",
        ], file: "VolumeSourcesView.swift")
        NoteViewParityTests.expect(try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/VolumeSources.swift"), holds: [
            "guard entry.kind == .item else { return row }",
            "if let note = entry.note, !note.isEmpty { row.note = note }",
            "recordGroup: entry.recordGroup, lotFile: entry.lotFile, entryText: entry.rawText, repository: entry.repository,",
            "row.catalogURL = resolution.url?.absoluteString",
            "if !resolution.isSeriesLevel, let series = resolution.displaySeriesTitle { row.seriesTitle = series }",
            "if let numbers = resolution.hmsMlrEntryNumbers, !numbers.isEmpty {",
            "} else if let numbers = resolution.seriesHmsMlrEntryNumbers, !numbers.isEmpty {",
        ], file: "VolumeSources.swift")
        NoteViewParityTests.expect(try sources.web("sources/VolumeSourcesOutline.tsx"), holds: [
            "if (row.depth < depth) break;",
            "const children = build(row.depth + 1);",
            "nodes.push(children.length > 0 ? { id, row, children } : { id, row });",
            "if (!node.children?.length) continue;",
            "const tree = useMemo(() => buildTree(rows.filter((row) => row.kind === 'item')), [rows]);",
            "const [expanded, setExpanded] = useState<Set<number>>(() => new Set(expandable));",
            "expandable.size > 0 && (",
            "onClick={() => setExpanded(allExpanded ? new Set() : new Set(expandable))}",
            "words.entryNumbers(row.entryNumbers.join(', '))",
            "words.seriesEntryNumbers(row.seriesEntryNumbers.join(', '))",
        ], file: "VolumeSourcesOutline.tsx")

        // S22d's follow-up: a row's four affordances. The neighbours' target, `makeNeighborsTarget`, line for line in the
        // app and the server, with the kit's library route and count key; the batched counts; the fallback's record;
        // the Collection link, the heading's volumes and the divided lot's line.
        let target = [
            "guard entry.kind == .item else { return nil }",
            "guard let t = s?.trimmingCharacters(in: .whitespaces), !t.isEmpty else { return nil } return t",
            "let lot = trimmed(entry.lotFile)", "let cls = trimmed(entry.decimalClass)", "let job = trimmed(entry.jobNumber)",
            "let rg = trimmed(entry.recordGroup)", "let repo = trimmed(entry.repository)", "var series = trimmed(entry.seriesName)",
            "var libraryRepo: String? = nil if let repo, IndexingPipeline.isLibraryRepository(repo) { if series == nil, !entry.rawText.localizedCaseInsensitiveContains(repo), entry.rawText.count >= 4 { series = entry.rawText } if series != nil { libraryRepo = repo } }",
            "let hasKey = lot != nil || cls != nil || libraryRepo != nil || job != nil || (rg != nil && series != nil) guard hasKey else { return nil }",
            "IndexingPipeline.neighborCountKey( forLotFile: target.lotFile, recordGroup: target.recordGroup, series: target.series, repository: target.repository, decimalClass: target.decimalClass, jobNumber: target.jobNumber)",
            "record( forFrontMatterText: entry.rawText, repository: entry.repository, lotFileNorm: entry.lotFileNorm, decimalClass: entry.decimalClass)",
            "let crossVolume: MajorCollectionRecord? = (entry.isHeading && authority == nil)",
            "authority( recordGroup: entry.recordGroup, lotFile: entry.lotFile, text: entry.rawText)",
            "} else if let crossVolume, crossVolume.volumeIds.count > 1 {",
        ]
        NoteViewParityTests.expect(outline, holds: target + [
            "lotFile: lot, recordGroup: rg, series: series, repository: libraryRepo, decimalClass: cls, jobNumber: job,",
            "neighborCounts = keys.isEmpty ? [:] : try? await pipeline.archivalNeighborCounts(forKeys: keys)",
            "return counts[key] ?? 0",
            "if let authority { presented.aliasFallback = .init(record: authority) }",
            "if resolution == nil, let claimants = ArchivalResolver.dividedLotClaimants(lotFile: lotFile) {", "claimants.count))",
            "defaultValue: \"Collection · cited in \\(authority.volumeIds.count) volumes\"",
            "defaultValue: \"Cited in \\(crossVolume.volumeIds.count) volumes\"",
            "if let count { Text(count, format: .number)",
            ".foregroundStyle(count == 0 ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint)) .help(count == 0",
            "case .some(0): return String(localized: \"browser.sources.archivalNeighbors.zero.accessibility\",",
            "case .some(let n): return CountCopy.phrase(n, one: String(localized: \"browser.sources.archivalNeighbors.count.accessibility.one\",",
            "case nil: return String(localized: \"browser.sources.archivalNeighbors\",",
        ], file: "VolumeSourcesView.swift")
        // The app's one-argument `dividedLotClaimants(lotFile:)` passes the claimants' store, as the server passes its file.
        NoteViewParityTests.expect(try sources.app("SourceExplorer/ArchivalResolver+App.swift"), holds: [
            "dividedLotClaimants(lotFile: lotFile, claimants: LotClaimantsIndexStore.shared)",
        ], file: "ArchivalResolver+App.swift")
        let outlineServer = try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/VolumeSources.swift")
        NoteViewParityTests.expect(outlineServer, holds: target + [
            "return .init(lotFile: lot, recordGroup: rg, series: series, repository: libraryRepo, decimalClass: cls, jobNumber: job)",
            "let counts = keys.isEmpty ? [:] : try? await served.pipeline.archivalNeighborCounts(forKeys: keys)",
            "row.neighbours?.count = counts.flatMap { counts in countKey(target).map { counts[$0] ?? 0 } }",
            "if let authority { row.neighbours?.aliasCollection = authority.id }",
            "if resolution == nil, let claimants = ArchivalResolver.dividedLotClaimants(lotFile: entry.lotFile, claimants: archival.claimants) { row.dividedSeriesCount = claimants.count }",
            "if let authority { row.collection = .init(id: authority.id, volumeCount: authority.volumeIds.count) }",
            // The volume as its citation names it since L119 (FRUS-Explorer#2188).
            "row.crossVolume = crossVolume.volumeIds.map { .init(volumeId: $0, title: resources.volume($0)?.displayTitle) }",
        ], file: "VolumeSources.swift")
        // The route builds the fallback from the record a row names with the kit's own initialiser.
        NoteViewParityTests.expect(neighbours, holds: [
            "let fallback = IndexingPipeline.CollectionAliasFallback(record: record) aliasLot = fallback.lotFileNorm aliasNames = fallback.names",
        ], file: "ArchivalNeighbors.swift")
        NoteViewParityTests.expect(try sources.web("sources/VolumeSourcesOutline.tsx"), holds: [
            "className={count === 0 ? 'se-link vs-neighbours vs-none' : 'se-link vs-neighbours'}",
            "aria-label={neighboursLabel(count)}", "title={count === 0 ? words.neighboursZeroHelp : words.neighboursHelp}",
            "{count !== undefined && <span className=\"vs-count\">{count.toLocaleString('en-US')}</span>}",
            "aliasCollection: neighbours.aliasCollection, anchor: volumeId,",
            "{row.dividedSeriesCount !== undefined && <p className=\"se-caption\">{words.divided(row.dividedSeriesCount)}</p>}",
            "{row.collection ? (", ") : row.crossVolume ? (",
            "{words.collection(row.collection.volumeCount)}", "{words.crossVolume(row.crossVolume.length)}",
        ], file: "VolumeSourcesOutline.tsx")

        // The provenance chip's glyphs by tier, drawn here as shapes.
        NoteViewParityTests.expect(try sources.app("Provenance/ProvenanceChip.swift"), holds: [
            #"case .frusOnly: return "square.fill" case .joined: return "triangle.fill" case .computed: return "circle.fill""#,
        ], file: "ProvenanceChip.swift")
    }
}
