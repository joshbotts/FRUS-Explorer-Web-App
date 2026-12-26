// Source Explorer (PLAN's S22d), over the kit's fixture index imported as an export. Check 8: every source note of
// the three fixture volumes, as the export generator reads them from the TEI, resolved through the API and each
// record held to the generator's (`SourceExplorerCheck`, which `frus-parity check-source-explorer` runs against a
// running server). And the browser app's words, the kit's sentences that the server sends, the words of the web's
// own beside the app's, and the server's and the browser's mirrors of the app's view code, held to the app's
// source: the iOS view's sections and their conditions, the neighbours sheet's scopes and queries, the collection
// page's caps, the published-source guidance's links, and the chips' words. This file imports neither FRUSCoreKit
// nor the generator's cores, which share eight public names; `SourceExplorerCheck` reads the cores, and the server
// the kit.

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
    /// copy.ts's block under the key the page reads. The sentences that the kit says for both are the server's to send
    /// (`theKitsSentencesAreTheServers`), and the pages' own are held beside the app's (`thePagesOwnWordsBesideTheApps`).
    @Test func theAppsWordsAreTheWebs() throws {
        let view = "SourceExplorer/SourceExplorerView.swift"
        let kit = "FRUSCoreKit/SourceExplorer/SourceExplorerCopy.swift"
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            (view, "source.explorer.title", "Source Explorer", "sources", "title"),
            ("DocumentView/ResearchRailView.swift", "researchRail.tile.sources", "Sources", "sources", "tile"),
            ("DocumentView/ResearchRailView.swift", "researchRail.tile.sources.help",
             "Resolve this document’s source note in the NARA Catalog or RG-59 records", "sources", "tileHelp"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.heading", "About Source Explorer", "sources", "heading"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.shows.title", "What you’re seeing", "sources", "title"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.why.title", "Why it matters", "sources", "title"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.catalog.title", "Links to the National Archives", "sources", "title"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.shows.detail",
             "A structured breakdown of a document’s source note — the State Department editors’ record of where the document came from (archive, file, lot, telegram or despatch number) and how it was handled.",
             "sources", "detail"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.why.detail",
             "Source notes are your trail back to the original record. The parsed fields let you cite the document precisely and understand its provenance at a glance.",
             "sources", "detail"),
            ("Theme/FRUSTheme.swift", "source.explorer.info.catalog.detail",
             "Whenever a source note or footnote resolves to a NARA series or file unit, the explorer links straight to the NARA Catalog so you can locate the original record.",
             "sources", "detail"),
            (view, "source.explorer.rawNote.header", "Source Note", "sources", "rawNote"),
            (view, "source.explorer.provenance.header", "Provenance", "sources", "provenance"),
            (view, "source.explorer.centralFiles.type", "Type", "sources", "type"),
            (view, "source.explorer.centralFiles.identifier", "File Identifier", "sources", "fileIdentifier"),
            (view, "source.explorer.lotFile.rg", "Record Group", "sources", "recordGroup"),
            (view, "source.explorer.nara.viewRecord", "View in NARA Catalog", "sources", "viewRecord"),
            (view, "source.explorer.subjectNumeric.typeValue", "State Dept. Subject-Numeric File (February 1963–1973)", "sources", "subjectNumericType"),
            (view, "source.explorer.subjectNumeric.designation", "File Designation", "sources", "designation"),
            (view, "source.explorer.subjectNumeric.block", "File Years", "sources", "block"),
            (view, "source.explorer.decimalPeriod.header", "NARA Finding Aids by Period", "sources", "periodHeader"),
            (view, "source.explorer.decimalPeriod.matched", "Filing Period", "sources", "filingPeriod"),
            (view, "source.explorer.subjectNumeric.period", "February 1963–1973 (Subject-Numeric File)", "sources", "subjectNumericPeriod"),
            (view, "source.explorer.decimalPeriod.link", "Open NARA Finding Aids for This Period", "sources", "periodLink"),
            (view, "source.explorer.decimalPeriod.manualLink", "Filing Manual for This Period (PDF)", "sources", "manualLink"),
            (view, "source.explorer.subjectNumeric.hint",
             "The filing handbooks are on the linked NARA page: the 1963 handbook for 1963 and the 1965 handbook for 1964–1973. Box lists are available on-site at the National Archives at College Park.",
             "sources", "subjectNumericHint"),
            (view, "source.explorer.decimalPeriod.noYear", "Select the filing period that matches the document date:", "sources", "noYear"),
            (view, "source.explorer.cfpf.resources.header", "Research Resources", "sources", "cfpfResources"),
            (view, "source.explorer.cfpf.aadLink", "Search AAD Electronic Telegrams Database", "sources", "cfpfAAD"),
            (view, "source.explorer.numericalFile.header", "Digitized Numerical File (M862)", "sources", "numericalFile"),
            (view, "source.explorer.numericalFile.gap",
             "No digitized roll directly covers this file number. Use the Card Index to confirm the case number, then browse the Numerical File series.",
             "sources", "numericalGap"),
            (view, "source.explorer.numericalFile.cardIndex", "Open Card Index (M1889) in NARA Catalog", "sources", "cardIndex"),
            (view, "source.explorer.numericalFile.series", "Browse the Numerical File series", "sources", "numericalSeries"),
            (view, "source.explorer.scans.header.v2", "Digitized Scans", "sources", "scans"),
            (view, "source.explorer.lotFile.lot", "Lot Number", "sources", "lotNumber"),
            (view, "source.explorer.curatedLot.possible.header", "Possible NARA Catalog Record", "sources", "possibleHeader"),
            (view, "source.explorer.curatedLot.open", "Open Series in NARA Catalog", "sources", "openSeries"),
            (view, "source.explorer.lotFile.bundled.open", "Open Series in NARA Catalog", "sources", "openSeries"),
            (kit, "source.explorer.curatedLot.possible.note",
             "Confirm the lot number with NARA before you cite this series.",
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
            (kit, "source.explorer.lotFile.cite.note",
             "When you ask NARA for the original records, give the HMS/MLR entry number with the lot number. NARA’s staff use it to find the series.",
             "sources", "lotCite"),
            (kit, "source.explorer.lotFile.bundled.note",
             "The app found this series by its lot number. NARA’s record describes the series as a whole, and may have no scans of its pages.",
             "sources", "bundledNote"),
            (view, "source.explorer.nara.repository", "Repository", "sources", "repository"),
            (kit, "source.explorer.nara.repositoryName", "National Archives and Records Administration", "sources", "nara"),
            (view, "source.explorer.nara.series", "Series", "sources", "series"),
            (view, "source.explorer.nara.lot", "Lot File", "sources", "lotFile"),
            (view, "source.explorer.nara.box", "Box", "sources", "box"),
            (view, "source.explorer.cia.job", "Job Number", "sources", "ciaJob"),
            (kit, "source.explorer.cia.repositoryName", "Central Intelligence Agency", "sources", "cia"),
            (view, "source.explorer.cia.header", "CIA Research", "sources", "ciaHeader"),
            (kit, "source.explorer.cia.note",
             "The app doesn’t search the NARA Catalog for CIA records. The CREST database (cia.gov/readingroom) holds declassified CIA documents, including released operational files and historical collections.",
             "sources", "ciaNote"),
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
            (view, "source.explorer.countrySeries.header.v2", "Digitized Department of State Records (to August 1906)", "sources", "countrySeries"),
            (kit, "source.explorer.countrySeries.intro",
             "This document is older than the Department’s Numerical File, which began in August 1906. The app matched its dateline and FRUS chapter to the digitized series below, and says how likely each one is. Open a roll and look for the document’s date.",
             "sources", "countrySeriesIntro"),
            (view, "source.explorer.noNote.header", "Archival Source", "sources", "noNote"),
            (view, "source.explorer.noNote.detail",
             "This document has no archival source note, and its exact filing couldn’t be predicted from its dateline and FRUS chapter.",
             "sources", "noNoteDetail"),
            (view, "source.explorer.related.header", "Archival Neighbors", "sources", "neighbours"),
            ("Search/SearchView.swift", "search.result.archivalNeighbors", "Archival Neighbors…", "sources", "allNeighbours"),
            (view, "source.explorer.collection.header", "Archival Collection", "sources", "collectionHeader"),
            (view, "source.explorer.collection.footer",
             "The app matched this source note to its own list of the collections FRUS cites.",
             "sources", "collectionFooter"),
            ("SourceExplorer/MacSourceExplorerView.swift", "source.explorer.collection.open", "View Collection", "sources", "openCollection"),
            (view, "source.explorer.unprinted.header", "Unprinted Material", "sources", "unprinted"),
            (view, "source.explorer.unprinted.inherited", "Carried from the previous note", "sources", "inherited"),
            ("FRUSCoreKit/SourceExplorer/CentralFilesClassifier.swift", "centralFiles.confidence.medium", "Possible", "sources", "possible"),
            ("FRUSCoreKit/Provenance/ProvenanceSource.swift", "provenance.source.frusText", "FRUS text", "sources", "label"),
            ("FRUSCoreKit/Provenance/ProvenanceSource.swift", "provenance.source.nara", "FRUS + NARA Catalog", "sources", "label"),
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
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.title", "Collection", "archivalCollection", "title"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.overview.header", "Archival Collection", "archivalCollection", "overview"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.repository", "Repository", "archivalCollection", "repository"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.recordGroup", "Record Group", "archivalCollection", "recordGroup"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.lot", "Lot File", "archivalCollection", "lot"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.aliases", "Also cited as", "archivalCollection", "aliases"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.header", "In Your Library", "archivalCollection", "local"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.neighbors", "Show Archival Neighbors", "archivalCollection", "neighbours"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.showFewer", "Show fewer", "archivalCollection", "showFewer"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.row.hint", "Opens this volume in the browser", "archivalCollection", "volumeHint"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.children.header", "Sub-Series", "archivalCollection", "children"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors", "Archival Neighbors", "archivalCollection", "childNeighbours"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.help",
             "Show indexed documents drawn from this archival source", "archivalCollection", "childNeighboursHelp"),
            ("Browser/ArchivesBrowseView.swift", "browser.archives.collection.unavailable.title", "Collection Unavailable", "archivalCollection", "unavailable"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.loading", "Loading sources…", "volumeSources", "loading"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.empty.title", "No Sources Listed", "volumeSources", "empty"),
            // A volume that waits for its pass (`SectionNeedsIndex`), which the app says over every section of one.
            ("Browser/CompilationView.swift", "browser.compilation.indexRequired", "Not Indexed Yet", "volumeSources", "notIndexed"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.about.header", "About These Sources", "volumeSources", "about"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collections.header", "Archival Collections", "volumeSources", "collections"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.expandAll", "Expand All", "volumeSources", "expandAll"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collapseAll", "Collapse All", "volumeSources", "collapseAll"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.bibliography.header", "Published Sources", "volumeSources", "bibliography"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.catalog", "View in NARA Catalog", "volumeSources", "catalog"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.catalog.help",
             "View this collection in the NARA Catalog",
             "volumeSources", "catalogHelp"),
            // S22d's follow-up: the record's NARA Catalog link and its four sections, and the outline's affordances.
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.catalog.header", "NARA Catalog", "archivalCollection", "catalog"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.catalog.open",
             "View in NARA Catalog",
             "archivalCollection", "catalogOpen"),
            ("SourceExplorer/CollectionDetailView.swift", "browser.sources.catalog.help",
             "View this collection in the NARA Catalog",
             "archivalCollection", "catalogHelp"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.header", "Related Collections", "archivalCollection", "related"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.empty",
             "No other collection is cited alongside this one in two or more volumes.", "archivalCollection", "relatedEmpty"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.showFewer", "Show fewer", "archivalCollection", "showFewer"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.footer",
             "These collections are cited in the same volumes as this one, in a list of sources or in a document’s source note. Each bar shows what share of the less-cited collection’s volumes cite both, and the largest share comes first. The same volume doesn’t mean the same documents.",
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
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.header",
             "Unprinted Material",
             "archivalCollection", "unprinted"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.footer",
             "These are records the editors cite but don’t print. The counts above are of documents the volumes print, so the two are never added together.",
             "archivalCollection", "unprintedFooter"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.showFewer", "Show fewer", "archivalCollection", "showFewer"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.row.hint", "Opens this volume in the browser",
             "archivalCollection", "volumeHint"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors", "Archival Neighbors", "volumeSources", "neighbours"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.help",
             "Show indexed documents drawn from this archival source", "volumeSources", "neighboursHelp"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collection.hint", "Opens this collection’s page", "volumeSources", "collectionHint"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume.hint",
             "Shows the volumes whose Sources have this heading",
             "volumeSources", "crossVolumeHint"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume.sheet.title",
             "Volumes with This Heading",
             "volumeSources", "crossVolumeTitle"),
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
        // A pass over each finished, so the volume with no Sources section has no list, and isn't one that waits for its own.
        #expect(nicaragua.rows.isEmpty && nicaragua.indexed && v06.indexed && ve09.indexed)
    }

    /// The app's format strings, each a function in copy.ts that writes what the app writes. A count has two forms, the
    /// number grouped in both: `CountCopy.phrase` chooses one in the app, and `counted` does on the page.
    @Test func theAppsFormatsAreTheWebs() throws {
        let view = "SourceExplorer/SourceExplorerView.swift"
        let formats: [(file: String, key: String, value: String, block: String, web: String)] = [
            ("SourceExplorer/ClassificationChip.swift", "classification.chip.accessibility %@", "Classification markings: %@", "sources",
             "classification: (marking: string) => `Classification markings: ${marking}`,"),
            ("SourceExplorer/ConfidenceChip.swift", "confidence.chip.accessibility %@", "Confidence: %@", "sources",
             "confidence: (label: string) => `Confidence: ${label}`,"),
            (view, "source.explorer.related.matchKey %@", "Matching archival source: %@", "sources",
             "matchKey: (key: string) => `Matching archival source: ${key}`,"),
            (view, "source.explorer.collection.cited.one", "Cited in %@ volume across the series", "sources",
             "collectionCitedOne: (count: string) => `Cited in ${count} volume across the series`,"),
            (view, "source.explorer.collection.cited.many", "Cited in %@ volumes across the series", "sources",
             "collectionCitedMany: (count: string) => `Cited in ${count} volumes across the series`,"),
            ("SourceExplorer/PublishedSourceLinkTable.swift", "source.explorer.published.lookFor", #"Look for \(designation) in this publication."#, "sources",
             "publishedLookFor: (designation: string) => `Look for ${designation} in this publication.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.aliases.more.one", "%@ more spelling", "archivalCollection",
             "aliasesMoreOne: (count: string) => `${count} more spelling`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.aliases.more.many", "%@ more spellings", "archivalCollection",
             "aliasesMoreMany: (count: string) => `${count} more spellings`,"),
            // The page's own words for whose volumes they are: the app's reader indexed theirs, and a reader here indexes
            // none, so the page names this server's (`thePagesOwnWordsBesideTheApps` holds the rest).
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.counts.one", "In your indexed volumes, %1$@ document cites this collection.", "archivalCollection",
             "localCountsOne: (documents: string) => `In the volumes this server has indexed, ${documents} document cites this collection.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.counts.many", "In your indexed volumes, %1$@ documents in %2$@ cite this collection.", "archivalCollection",
             "localCountsMany: (documents: string, volumes: string) => `In the volumes this server has indexed, ${documents} documents in ${volumes} cite this collection.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.header.one", "Cited Across the Series (%@ volume)", "archivalCollection",
             "volumesOne: (count: string) => `Cited Across the Series (${count} volume)`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.header.many", "Cited Across the Series (%@ volumes)", "archivalCollection",
             "volumesMany: (count: string) => `Cited Across the Series (${count} volumes)`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.showAll.one", "Show %@ volume", "archivalCollection",
             "showAllVolumesOne: (count: string) => `Show ${count} volume`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.volumes.showAll.many", "Show all %@ volumes", "archivalCollection",
             "showAllVolumesMany: (count: string) => `Show all ${count} volumes`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.child.volumes.one", "Cited in %@ volume", "archivalCollection",
             "childVolumesOne: (count: string) => `Cited in ${count} volume`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.child.volumes.many", "Cited in %@ volumes", "archivalCollection",
             "childVolumesMany: (count: string) => `Cited in ${count} volumes`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.lotFile.series %@", "File Series: %@", "volumeSources",
             "fileSeries: (title: string) => `File Series: ${title}`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.lotFile.hmsMlr %@", "HMS/MLR Entry: %@", "volumeSources",
             "entryNumbers: (numbers: string) => `HMS/MLR Entry: ${numbers}`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.lotFile.hmsMlr.series %@", "HMS/MLR Entry (series): %@", "volumeSources",
             "seriesEntryNumbers: (numbers: string) => `HMS/MLR Entry (series): ${numbers}`,"),
            // S22d's follow-up: the record's NARA Catalog link and its four sections, and the outline's affordances.
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.catalog.naid %@", "NAID %@", "archivalCollection",
             "catalogNAID: (naId: string) => `NAID ${naId}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.shared.one", "%@ shared volume", "archivalCollection",
             "relatedSharedOne: (count: string) => `${count} shared volume`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.shared.many", "%@ shared volumes", "archivalCollection",
             "relatedSharedMany: (count: string) => `${count} shared volumes`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.overlap.value %@", "Overlap %@", "archivalCollection",
             "relatedOverlap: (percent: string) => `Overlap ${percent}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.showAll.one", "Show %@ related collection", "archivalCollection",
             "relatedShowAllOne: (count: string) => `Show ${count} related collection`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.related.showAll.many", "Show all %@ related collections", "archivalCollection",
             "relatedShowAllMany: (count: string) => `Show all ${count} related collections`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.timeline.caption %@", "Each bar counts the volumes that cite this collection, and each volume is in one bar. %@", "archivalCollection",
             "timelineCaption: (narrative: string) => `Each bar counts the volumes that cite this collection, and each volume is in one bar. ${narrative}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.timeline.exportTitle %@", "%@ — cited over time", "archivalCollection",
             "timelineTitle: (name: string) => `${name} — cited over time`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.intro %@", "NARA divided this lot file across %@ series.", "archivalCollection",
             "dividedIntro: (count: string) => `NARA divided this lot file across ${count} series.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.naid %@", "NAID %@", "archivalCollection",
             "dividedNAID: (naId: string) => `NAID ${naId}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.entries %@", "Entry %@", "archivalCollection",
             "dividedEntries: (entries: string) => `Entry ${entries}`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.footer.one", "FRUS cites %@ lot that NARA divided among more than one series.", "archivalCollection",
             "dividedFooterOne: (count: string) => `FRUS cites ${count} lot that NARA divided among more than one series.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.divided.footer.many", "FRUS cites %@ lots that NARA divided among more than one series.", "archivalCollection",
             "dividedFooterMany: (count: string) => `FRUS cites ${count} lots that NARA divided among more than one series.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.counts.one", "In %2$@, the editors’ footnotes cite unprinted records in this collection once.", "archivalCollection",
             "unprintedCountsOne: (volumes: string) => `In ${volumes}, the editors’ footnotes cite unprinted records in this collection once.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.counts.many", "In %2$@, the editors’ footnotes cite unprinted records in this collection %1$@ times.", "archivalCollection",
             "unprintedCountsMany: (total: string, volumes: string) => `In ${volumes}, the editors’ footnotes cite unprinted records in this collection ${total} times.`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.showAll.one", "Show %@ volume", "archivalCollection",
             "showAllVolumesOne: (count: string) => `Show ${count} volume`,"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.unprinted.showAll.many", "Show all %@ volumes", "archivalCollection",
             "showAllVolumesMany: (count: string) => `Show all ${count} volumes`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.lotFile.divided %@", "NARA divided this lot file across %@ series. Choose Collection below to see them.", "volumeSources",
             "divided: (count: string) => `NARA divided this lot file across ${count} series. Choose Collection below to see them.`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.count.accessibility.one",
             "Archival Neighbors, %@ indexed document", "volumeSources",
             "neighboursCountOne: (count: string) => `Archival Neighbors, ${count} indexed document`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.count.accessibility.many",
             "Archival Neighbors, %@ indexed documents", "volumeSources",
             "neighboursCountMany: (count: string) => `Archival Neighbors, ${count} indexed documents`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collection.one", "Collection · cited in %@ volume", "volumeSources",
             "collectionOne: (count: string) => `Collection · cited in ${count} volume`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.collection.many", "Collection · cited in %@ volumes", "volumeSources",
             "collectionMany: (count: string) => `Collection · cited in ${count} volumes`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume.one", "Listed in %@ volume", "volumeSources",
             "crossVolumeOne: (count: string) => `Listed in ${count} volume`,"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.crossVolume.many", "Listed in %@ volumes", "volumeSources",
             "crossVolumeMany: (count: string) => `Listed in ${count} volumes`,"),
        ]
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let sources = NoteViewParityTests.Sources()
        for format in formats {
            #expect(NoteViewParityTests.writes(try sources.app(format.file), format.key, format.value), "\(format.file) writes \(format.key) as \(format.value)")
            #expect(try NoteViewParityTests.block(format.block, of: copy).contains(NoteViewParityTests.flattened(format.web)),
                    "copy.\(format.block) holds \(format.web)")
        }
        // The custody's multi-line literal, word for word.
        let app = try sources.app(view)
        let block = try NoteViewParityTests.block("sources", of: copy)
        NoteViewParityTests.expect(app, holds: [
            #"\(repository) is not a National Archives repository, so the NARA \ Catalog has no record of this collection. A search on the \ collection name alone can return results that look authoritative but \ are not. None are shown here."#,
        ], file: "SourceExplorerView.swift")
        NoteViewParityTests.expect(block, holds: [
            "outsideCustody: (repository: string) => `${repository} is not a National Archives repository, so the NARA Catalog has no record of this collection. A search on the collection name alone can return results that look authoritative but are not. None are shown here.`,",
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
        // And the third, whose reader is told to open a window again: the web's reloads the page.
        #expect(NoteViewParityTests.writes(classifier, "source.explorer.countrySeries.state.notChecked.indexReadFailed",
                                           "Not checked — the search index could not be read. Close Source Explorer and open it again."))
        #expect(block.contains("indexReadFailed: 'Not checked — the search index could not be read. Reload this page.'"))
    }

    /// The kit's sentences for Source Explorer and its neighbours, which the app's views draw and the server sends, so that
    /// copy.ts holds none of them: each as the kit writes it, and the call that asks for it in the app and in the server.
    /// The three phrases that speak of the reader's own indexed volumes are said of this server's instead.
    @Test func theKitsSentencesAreTheServers() throws {
        let sentences: [(key: String, value: String)] = [
            ("source.explorer.presLib.typeValue", "Presidential Library"),
            ("source.explorer.presLib.typeValue.other", "Library or Archive"),
            ("source.explorer.presLib.library", "Library"),
            ("source.explorer.nara.repository", "Repository"),
            ("source.explorer.parisPeace.typeValue", "Paris Peace Conference Records (RG 256)"),
            ("source.explorer.centralFiles.typeValue", #"State Dept. Central Files (\(group))"#),
            ("source.explorer.lotFile.typeValueRG84", "State Dept. Post Records Lot File (RG 84)"),
            ("source.explorer.lotFile.typeValue", "State Dept. Lot File"),
            ("source.explorer.lotFile.typeValueOther", "Lot File"),
            ("source.explorer.centralFiles.cite.noNumber",
             "The app found no file number in this source note. To request the original record from NARA, give them the whole note, the from/to information, and the document’s date."),
            ("source.explorer.centralFiles.cite.note",
             "To request the original record from NARA, give them the file number above. Add any telegram serial number, the from/to information, and the document’s date. Archivists use these details to find the record within the file."),
            ("source.explorer.subjectNumeric.cite.note",
             "To request the original record from NARA, you will need the file designation above and the block of years it was filed in (1963, 1964–66, 1967–69 or 1970–73). Add any telegram or airgram number, the from/to information, and the document’s date. NARA asks that a central-file citation name the file designation, not a folder or a box."),
            ("source.explorer.cfpf.typeValue", "State Dept. Central Foreign Policy File (1973–1979)"),
            ("source.explorer.cfpf.cite.note",
             "To request the original record from NARA, give them the file identifier above. Add any telegram channel and serial numbers, the from/to information, and the document’s date."),
            ("source.explorer.cfpf.cite.noNumber",
             "The app found no film number in this source note. To request the original record from NARA, give them the whole note, any telegram number, the from/to information, and the document’s date."),
            ("source.explorer.cfpf.note",
             "CFPF records are available as printouts from microfilm (P-Reels and N-Reels) at NARA and as P-Reel index descriptions and electronic telegrams in the AAD database. No API key is required for either resource."),
            ("source.explorer.cfpf.typeValue.from1980", "State Dept. Central Foreign Policy File (from 1980 on)"),
            ("source.explorer.cfpf.cite.from1980",
             "NARA says that the Department of State still holds its central files from 1980 on. To see the original record, send the Department a request under the Freedom of Information Act. Give the file identifier above, any telegram number, the from/to information, and the document’s date."),
            ("source.explorer.cfpf.cite.from1980.noNumber",
             "NARA says that the Department of State still holds its central files from 1980 on. To see the original record, send the Department a request under the Freedom of Information Act. Give the whole note, any telegram number, the from/to information, and the document’s date."),
            ("source.explorer.cfpf.note.from1980",
             "NARA’s frequently asked questions say which parts of this file it holds, and where to send a request for the rest."),
            ("source.explorer.cfpf.cite.filmed1980",
             "NARA sends requests for film numbers from P80 on to the Department of State. To see the original record, send the Department a request under the Freedom of Information Act. Give the file identifier above, any telegram number, the from/to information, and the document’s date."),
            ("source.explorer.cfpf.cite.filmed1980.noNumber",
             "NARA sends requests for film numbers from P80 on to the Department of State. To see the original record, send the Department a request under the Freedom of Information Act. Give the whole note, any telegram number, the from/to information, and the document’s date."),
            ("source.explorer.cfpf.note.filmed1980",
             "The AAD database has index entries for documents dated through 1979, so it may list this one. No API key is required for either resource."),
            ("source.explorer.cfpf.faqLink", "CFPF Frequently Asked Questions (PDF)"),
            ("source.explorer.cia.crestLink", "Search CIA CREST for This Job Number"),
            ("source.explorer.cia.crestLinkGeneral", "Browse CIA CREST Database"),
            ("source.explorer.decimalPeriod.hint.early", "The linked NARA page describes the finding aids for this period."),
            ("source.explorer.decimalPeriod.hint",
             "The filing manual for this period is available on the linked NARA page, which also describes the purport indexes. Box lists are available on-site at the National Archives at College Park."),
            ("source.explorer.decimalPeriod.hint.subjectNumeric",
             "The filing manuals for this period are available on the linked NARA page. Box lists are available on-site at the National Archives at College Park."),
            ("source.explorer.decimalPeriod.hint.foreignPolicy",
             "The linked NARA page covers the central files of 1973 to 1979, and says that the Department of State still holds later ones."),
            ("source.explorer.noNote.series.diplomatic",
             "Until August 1906, the Department of State filed its diplomatic correspondence by country. Those records are at the National Archives, in Record Group 59."),
            ("source.explorer.noNote.series.numerical",
             "Until August 1906, the Department of State filed its diplomatic correspondence by country. From then to 1910, its main file was the Numerical File, arranged by case number. Both are at the National Archives, in Record Group 59."),
            ("source.explorer.numericalFile.found.one",
             #"This digitized roll holds File No. \(fileIdentifier). Its documents are filed in numeric order by case, so page through the images to find it."#),
            ("source.explorer.numericalFile.found.many",
             #"File No. \(fileIdentifier) is on one of these digitized rolls. Their documents are filed in numeric order by case, so page through the images to find it."#),
            ("source.explorer.scans.multiple",
             #"NARA’s scans overlap here, and \(ranges) of its scanned file ranges cover \(fileIdentifier). The narrowest comes first, because it’s the most specific."#),
            ("source.explorer.scans.classOnly.one",
             "NARA has scanned %1$@ file range in decimal class %2$@, but it doesn’t cover %3$@. This class is only partly scanned."),
            ("source.explorer.scans.classOnly.many",
             "NARA has scanned %1$@ file ranges in decimal class %2$@, but none covers %3$@. This class is only partly scanned."),
            ("source.explorer.related.empty.noNeighbors",
             "No other document in your indexed volumes cites this archival source. You can index more volumes and look again."),
            ("source.explorer.related.empty.subjectNumeric",
             "This source note cites the Subject-Numeric File, and no other document in your indexed volumes cites the same file. You can index more volumes and look again."),
            ("source.explorer.related.empty.subjectNumeric.unkeyed",
             "This source note cites the Subject-Numeric File, but not in a form the app can match to other documents."),
            ("source.explorer.related.empty.unmatched",
             "The app can’t match this source note to other documents. It matches a lot number, a central-files number, a film number, a CIA job number, a series in a record group, or a library’s collection."),
            ("source.explorer.related.empty.noSourceNote", "This document has no source note, so the app can’t match it to other documents."),
            ("source.explorer.related.overflow.one", "Not shown: %@ more document that shares this source."),
            ("source.explorer.related.overflow.many", "Not shown: %@ more documents that share this source."),
            ("archivalNeighbors.empty.unmatched",
             "The app can’t match this document to others. For that, it needs a source note with a lot number, a central-files number, a film number, a CIA job number, a series in a record group, or a library’s collection."),
            ("archivalNeighbors.empty.scoped.document",
             "No other document in this scope cites this archival source. Choose All volumes to search everything you’ve indexed."),
            ("archivalNeighbors.empty.detail.scoped",
             "No document in this scope cites this archival source. Choose All volumes to search everything you’ve indexed."),
            ("archivalNeighbors.empty.detail",
             "No document in your indexed volumes cites this archival source. You can index more volumes and look again."),
        ]
        let sources = NoteViewParityTests.Sources()
        let kit = try sources.app("FRUSCoreKit/SourceExplorer/SourceExplorerCopy.swift")
        for sentence in sentences {
            #expect(NoteViewParityTests.writes(kit, sentence.key, sentence.value), "the kit writes \(sentence.key) as \(sentence.value)")
        }
        let footers: [(key: String, value: String)] = [
            ("source.explorer.unprinted.footer.v3",
             "These are records that this document’s footnotes cite and FRUS doesn’t print. The source note says where the document itself came from, which is a separate claim even when both name the same records."),
            ("source.explorer.unprinted.footer.noSourceNote", "These are records that this document’s footnotes cite and FRUS doesn’t print."),
        ]
        let resolution = try sources.app("FRUSCoreKit/SourceExplorer/SourceExplorerResolution.swift")
        for footer in footers {
            #expect(NoteViewParityTests.writes(resolution, footer.key, footer.value), "the kit writes \(footer.key) as \(footer.value)")
        }
        NoteViewParityTests.expect(try sources.app("SourceExplorer/SourceExplorerView.swift"), holds: [
            "value: SourceExplorerCopy.libraryTypeValue(repository: library)",
            "LabeledContent(SourceExplorerCopy.libraryRowLabel(repository: library), value: library)",
            "value: SourceExplorerCopy.centralFilesTypeValue(recordGroup: recordGroup)",
            "value: SourceExplorerCopy.lotFileTypeValue(noteRecordGroup: recordGroup)",
            "Text(SourceExplorerCopy.centralFilesRequest(fileIdentifier: fileIdentifier))",
            "Text(SourceExplorerCopy.subjectNumericRequest(designation: citation.designation))",
            "let text = SourceExplorerCopy.foreignPolicyFile( custody: ForeignPolicyFileCustody(note: rawSourceNote, year: effectiveYear), fileIdentifier: fileIdentifier)",
            "Label(SourceExplorerCopy.foreignPolicyFileQuestionsLabel, systemImage: \"doc.fill\")",
            "Label(SourceExplorerCopy.crestLabel(jobNumber: jobNumber), systemImage: \"arrow.up.right.square\")",
            "Text(SourceExplorerCopy.findingAidsNote(for: client.centralFilesPage(year: year, fileIdentifier: fileIdentifier)))",
            "private var predictedSeriesNote: String? { SourceExplorerCopy.likelyFiling(year: effectiveYear) }",
            "Text(SourceExplorerCopy.numericalFileRolls(fileIdentifier: fileIdentifier, rollCount: rolls.count))",
            "Text(SourceExplorerCopy.overlappingScans(fileIdentifier: fileIdentifier, rangeCount: ranges.count))",
            "Text(SourceExplorerCopy.classOnlyPartlyScanned( fileIdentifier: fileIdentifier, decimalClass: cls, rangeCount: count))",
            "resolution?.relatedDocuments.didFail == true ? SourceExplorerCopy.neighborsUnavailable : SourceExplorerCopy.noNeighbors(SourceExplorerView.relatedEmptyState(for: parsed, note: rawSourceNote))",
            "if relatedTotalCount > relatedDocs.count { Text(SourceExplorerCopy.neighborsNotShown(relatedTotalCount - relatedDocs.count))",
            "Text(UnprintedPointer.sectionFooter(hasSourceNote: hasSourceNote))",
        ], file: "SourceExplorerView.swift")
        NoteViewParityTests.expect(try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/SourceExplorer.swift"), holds: [
            "provenance.typeValue = SourceExplorerCopy.libraryTypeValue(repository: library)",
            "provenance.libraryLabel = SourceExplorerCopy.libraryRowLabel(repository: library)",
            "provenance.typeValue = SourceExplorerCopy.centralFilesTypeValue(recordGroup: recordGroup)",
            "provenance.typeValue = SourceExplorerCopy.lotFileTypeValue(noteRecordGroup: recordGroup)",
            "provenance.request = SourceExplorerCopy.centralFilesRequest(fileIdentifier: fileIdentifier)",
            "panel.request = SourceExplorerCopy.subjectNumericRequest(designation: citation.designation)",
            "let text = SourceExplorerCopy.foreignPolicyFile( custody: ForeignPolicyFileCustody(note: note, year: year), fileIdentifier: fileIdentifier)",
            "panel.links = [Link(url: client.cfpfFAQURL.absoluteString, label: SourceExplorerCopy.foreignPolicyFileQuestionsLabel)]",
            "panel.link = Link(url: client.ciaResearchURL(jobNumber: job).absoluteString, label: SourceExplorerCopy.crestLabel(jobNumber: job))",
            "panel.explainer = SourceExplorerCopy.findingAidsNote(for: client.centralFilesPage(year: year, fileIdentifier: fileIdentifier))",
            "section.likelyFiling = SourceExplorerCopy.likelyFiling(year: year)",
            "panel.explainer = SourceExplorerCopy.numericalFileRolls(fileIdentifier: fileIdentifier, rollCount: rolls.count)",
            "panel.explainer = SourceExplorerCopy.overlappingScans(fileIdentifier: fileIdentifier, rangeCount: ranges.count)",
            "panel.explainer = SourceExplorerCopy.classOnlyPartlyScanned(fileIdentifier: fileIdentifier, decimalClass: cls, rangeCount: count)",
            // A failed look-up has no sentence here: the page says it, since the app's speaks of closing Source Explorer.
            #"} else if lookup.didFail { section.emptyState = "failed" } else { let state = SourceExplorerPanels.relatedEmptyState(for: parsed, note: note) section.emptyState = "\(state)" section.emptyMessage = ArchivalNeighborsWords.server(SourceExplorerCopy.noNeighbors(state)) }"#,
            "if lookup.totalCount > documents.count { section.notShown = SourceExplorerCopy.neighborsNotShown(lookup.totalCount - documents.count) }",
            "footer: SourceExplorerResolution.UnprintedPointer.sectionFooter(hasSourceNote: hasSourceNote),",
        ], file: "SourceExplorer.swift")
        NoteViewParityTests.expect(try sources.app("SourceExplorer/ArchivalNeighborsSheet.swift"), holds: [
            "if totalCount > docs.count { Text(SourceExplorerCopy.neighborsNotShown(totalCount - docs.count))",
            "SourceExplorerCopy.emptyNeighborsList(whyEmpty, isScoped: scope != .allIndexed)",
        ], file: "ArchivalNeighborsSheet.swift")
        NoteViewParityTests.expect(try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/ArchivalNeighbors.swift"), holds: [
            "if found.totalCount > found.documents.count { answer.notShown = SourceExplorerCopy.neighborsNotShown(found.totalCount - found.documents.count) }",
            "if found.whyEmpty != .failed { answer.emptyMessage = ArchivalNeighborsWords.server( SourceExplorerCopy.emptyNeighborsList(found.whyEmpty, isScoped: scope != .all)) }",
            // The phrases that the app says to a reader who indexed the volumes and can index more, which a reader here can't.
            // `SourceExplorerRouteTests.whyAListIsEmptyIsSaidOfTheServer` holds each sentence whole, before and after.
            #"("in your indexed volumes", "in the volumes this server has indexed"),"#,
            #"("to search everything you’ve indexed.", "to search everything this server has indexed."),"#,
            #"("You can index more volumes and look again.", "This server may index more volumes later."),"#,
        ], file: "ArchivalNeighbors.swift")
    }

    /// The pages' own words, each held beside the app's sentence it stands for, so that a sentence the app rewords is read
    /// again here. The collection's address that an update changed (`moved`) has no sentence of the app's: a record there is
    /// opened from a list, and never from an address kept.
    @Test func thePagesOwnWordsBesideTheApps() throws {
        let words: [(file: String, key: String, app: String, block: String, web: String)] = [
            // The volumes are the ones that this server has indexed: a reader of a server indexes none, and downloads none.
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.loading", "Counting your indexed documents…",
             "archivalCollection", "localLoading: 'Counting the indexed documents…',"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.empty",
             "No document in your indexed volumes cites this collection. The volumes that cite it, or list it as a source, are below, under Cited Across the Series.",
             "archivalCollection",
             "localEmpty: 'No document in the volumes this server has indexed cites this collection. The volumes that cite it, or list it as a source, are below, under Cited Across the Series.',"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.local.footer",
             "This counts only the volumes you’ve indexed. Cited Across the Series, below, covers every volume, downloaded or not.",
             "archivalCollection",
             "localFooter: 'This counts only the volumes this server has indexed. Cited Across the Series, below, covers every volume, indexed or not.',"),
            ("SourceExplorer/CollectionDetailView.swift", "collection.detail.neighbors.hint", "Lists your indexed documents drawn from this collection",
             "archivalCollection", "neighboursHint: 'Lists the indexed documents drawn from this collection',"),
            ("Browser/VolumeSourcesView.swift", "browser.sources.archivalNeighbors.zero.help",
             "No document in your indexed volumes cites this source as it’s listed here. The list also tries any other names the app knows for it.",
             "volumeSources",
             "neighboursZeroHelp: 'No document in the volumes this server has indexed cites this source as it’s listed here. The list also tries any other names the app knows for it.',"),
            // And a reader can't index a volume from its page, as the app's asks.
            ("Browser/CompilationDocumentsPresentation.swift", "browser.compilation.indexRequired.sources",
             "This volume lists its sources. Index the volume to see them here.",
             "volumeSources", "notIndexedDetail: 'This volume lists its sources. You’ll see them here when this server has indexed the volume.',"),
            // A page is reloaded, where the app's reader closes Source Explorer, or the list, and opens it again.
            ("FRUSCoreKit/SourceExplorer/SourceExplorerCopy.swift", "source.explorer.related.empty.failed",
             "The app couldn’t look for archival neighbors, because the search index didn’t answer. Close Source Explorer and open it again.",
             "archivalNeighbors",
             "failed: 'The app couldn’t look for archival neighbors, because the search index didn’t answer. Reload this page to try again.',"),
            ("FRUSCoreKit/SourceExplorer/SourceExplorerCopy.swift", "archivalNeighbors.empty.failed",
             "The app couldn’t look for archival neighbors, because the search index didn’t answer. Close this list and open it again.",
             "archivalNeighbors",
             "failed: 'The app couldn’t look for archival neighbors, because the search index didn’t answer. Reload this page to try again.',"),
            // The app's Collections are in its Browse, where the reader came from. The web's are in Archival Analytics, which the
            // line links.
            ("Browser/ArchivesBrowseView.swift", "browser.archives.collection.unavailable.detail",
             "The app can’t find this collection. Its name may have changed in an update, so look for it under Collections.",
             "archivalCollection",
             "unavailableDetail: 'The app can’t find this collection. Its name may have changed in an update, so look for it under Collections in Archival Analytics.',"),
        ]
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let sources = NoteViewParityTests.Sources()
        for word in words {
            #expect(NoteViewParityTests.writes(try sources.app(word.file), word.key, word.app), "\(word.file) writes \(word.key) as \(word.app)")
            #expect(try NoteViewParityTests.block(word.block, of: copy).contains(NoteViewParityTests.flattened(word.web)),
                    "copy.\(word.block) holds \(word.web)")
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
            "if let fileIdentifier, let year = effectiveYear, client.isNumericalFile(year: year, fileIdentifier: fileIdentifier) { numericalFileSection(fileIdentifier: fileIdentifier) }",
            #"if recordGroup == "RG-59" || recordGroup == "59" { centralFilesPeriodSection(fileIdentifier: fileIdentifier) }"#,
            "if ParisPeaceRecords.applies(recordGroup: recordGroup) { parisPeaceSection() }",
            "if let fileIdentifier { digitizedScansSection(fileIdentifier: fileIdentifier) }",
            "let curatedRG = CuratedLotResolutionsStore.shared?.recordGroup(forRawLot: lotNumber) let effectiveRG = curatedRG ?? recordGroup",
            #"naraResultSection(requiresKey: true, fallbackURL: client.manualSearchURL( query: "Lot \(lotNumber)", recordGroup: effectiveRG ?? "RG-59", groups: VolumeSourcesIndexStore.shared))"#,
            #"let fb = client.manualSearchURL(query: [series, lotFile].compactMap { $0 }.joined(separator: " "), recordGroup: recordGroup, groups: VolumeSourcesIndexStore.shared)"#,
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
            "Text(SourceExplorerCopy.countrySeriesIntro) .font(.caption) .foregroundStyle(.secondary) if let rollsNote = resolution?.documentRollsNote {",
            "Text(rollsNote) .font(.caption) .foregroundStyle(.secondary) } if case .resolved(_, let serialLabel) = countrySeriesOutcome,",
            "countryResolutions.contains { $0.part.isEnclosure }",
            "if let series = predictedSeriesNote { Text(series)",
            "if hasSourceNote, let parsed { provenanceSection(parsed: parsed) }",
            "if let marking = IndexingPipeline.classificationMarking( sourceNote: rawSourceNote, stored: indexedClassification) {",
            "let row = DocumentHeaderDisplay.numberedRow(header: doc.header, number: doc.documentNumber)",
            "Text(row.title.isEmpty ? doc.documentId : row.title)",
            "if relatedTotalCount > relatedDocs.count { Text(SourceExplorerCopy.neighborsNotShown(relatedTotalCount - relatedDocs.count))",
            // The words that the kit chooses and the sentences that the kit says for both twins, each where the view draws it.
            "value: SourceExplorerCopy.nationalArchivesName", "value: SourceExplorerCopy.ciaName", "Text(SourceExplorerCopy.ciaNote)",
            "value: text.typeValue", "Text(text.request)", "if text.offersAAD { Button { openURL(client.cfpfAADURL) }", "Text(text.resourcesNote)",
            "Text(SourceExplorerCopy.possibleSeriesNote)", "Text(SourceExplorerCopy.lotSeriesNote)", "if let note = curated.readerNote { Text(note)",
        ], file: "SourceExplorerView.swift")
        let server = try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/SourceExplorer.swift")
        NoteViewParityTests.expect(server, holds: [
            "if let subjectNumeric = SourceExplorerPanels.subjectNumericCitation(parsed: parsed, note: note, documentDay: resolution.documentDay) {",
            "if let fileIdentifier, let year, client.isNumericalFile(year: year, fileIdentifier: fileIdentifier) {",
            #"if recordGroup == "RG-59" || recordGroup == "59" {"#,
            "if ParisPeaceRecords.applies(recordGroup: recordGroup) {",
            "let curatedRG = resources.sourceExplorer(\\.curatedLots)?.recordGroup(forRawLot: lotNumber) let effectiveRG = curatedRG ?? recordGroup",
            #"let fallback = client.manualSearchURL(query: "Lot \(lotNumber)", recordGroup: effectiveRG ?? "RG-59", groups: resources.archivalIndexes.volumeSources)"#,
            #"let fallback = client.manualSearchURL(query: [series, lotFile].compactMap { $0 }.joined(separator: " "), recordGroup: recordGroup, groups: resources.archivalIndexes.volumeSources)"#,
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
            "section.likelyFiling = SourceExplorerCopy.likelyFiling(year: year)",
            "provenance: hasSourceNote ? panels.provenance(parsed) : [],",
            "? IndexingPipeline.classificationMarking(sourceNote: note, stored: resolution.storedClassification) : nil,",
            "let row = DocumentHeaderDisplay.numberedRow(header: document.header, number: document.documentNumber)",
            "title: row.title.isEmpty ? document.documentId : row.title,",
            "panel.typeValue = text.typeValue panel.fileIdentifier = fileIdentifier panel.request = text.request",
            "if text.offersAAD { panel.links?.append(Link(url: client.cfpfAADURL.absoluteString)) } panel.explainer = text.resourcesNote",
            "panel.explainer = curated.readerNote",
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
            "{neighbours.notShown && <p className=\"se-dates\">{neighbours.notShown}</p>}",
            // Why there are none, in the server's sentence, or in the page's for a search that did not answer.
            "neighbours.emptyState && <p className=\"se-text\">{neighbours.emptyMessage ?? copy.archivalNeighbors.failed}</p>",
            "{section.likelyFiling && <Caption>{section.likelyFiling}</Caption>}",
            // The type, what to ask NARA for and what is at NARA come from the server, in the kit's words.
            "<Rows rows={[[words.type, panel.typeValue], [words.fileIdentifier, panel.fileIdentifier]]} /> {panel.request && <Caption>{panel.request}</Caption>}",
            "<Rows rows={[[words.type, panel.typeValue], [words.recordGroup, 'RG 59'], [words.fileIdentifier, panel.fileIdentifier]]} /> {panel.request && <Caption>{panel.request}</Caption>}",
            "<Out href={panel.links[0].url}>{panel.links[0].label}</Out>", "<Out href={panel.links[1].url}>{words.cfpfAAD}</Out>",
            "{panel.explainer && <Caption>{panel.explainer}</Caption>}",
            "[words.type, panel.typeValue], [panel.libraryLabel ?? words.repository, panel.library],",
            "[words.repository, words.nara],", "<Rows rows={[[words.repository, words.cia], [words.ciaJob, panel.jobNumber], [words.box, panel.box]]} />",
            "{panel.link && <Out href={panel.link.url}>{panel.link.label}</Out>} <Caption>{words.ciaNote}</Caption>",
            "{counted(collection.volumeCount, words.collectionCitedOne, words.collectionCitedMany)}",
            "<Section title={words.unprinted} footer={unprinted.footer} action={action}>",
        ], file: "SourcesScreen.tsx")
        NoteViewParityTests.expect(view, holds: [
            "if entry.hmsMlrEntryNumbers?.isEmpty == false || entry.seriesHmsMlrEntryNumbers?.isEmpty == false { Text(SourceExplorerCopy.entryNumberNote)",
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
            "if totalCount > docs.count { Text(SourceExplorerCopy.neighborsNotShown(totalCount - docs.count))",
            // Why a list is empty: what the document gives to match on, and whether the index answered at all.
            "var whyEmpty: SourceExplorerCopy.EmptyNeighborsList = .source",
            "whyEmpty: .document) if found.documents.isEmpty { switch try await pipeline.archivalNeighborsEmptyState(forVolumeId: key.volumeId, documentId: key.documentId) { case .noNeighbors, .subjectNumericNoNeighbors: break case .unmatched, .subjectNumericUnkeyed, .noSourceNote: result.whyEmpty = .documentUnmatched } }",
            "} catch { return ArchivalNeighborsResult(whyEmpty: .failed) }",
        ], file: "ArchivalNeighborsSheet.swift")
        let neighbours = try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/ArchivalNeighbors.swift")
        NoteViewParityTests.expect(neighbours, holds: [
            "let offered = asked.anchorVolumeId.map { RelatedDocumentsRoutes.scopes(for: $0, resources: resources) } ?? [.all]",
            "case .volumeSource: return anchorVolumeId == nil ? .all : .volume case .document, .collection, .decimalClass: return .all",
            "guard aliasLot != nil || !aliasNames.isEmpty else { return nil } return .init(lotFileNorm: aliasLot, names: aliasNames)",
            "names: [record.name] + record.aliases)",
            "forLotFile: nil, recordGroup: nil, series: nil, repository: nil, decimalClass: cls,",
            "title: $0.header.isEmpty ? $0.documentId : $0.header,",
            "var whyEmpty: SourceExplorerCopy.EmptyNeighborsList = .source",
            "whyEmpty = .document if found.documents.isEmpty { switch try await pipeline.archivalNeighborsEmptyState(forVolumeId: volumeId, documentId: documentId) { case .noNeighbors, .subjectNumericNoNeighbors: break case .unmatched, .subjectNumericUnkeyed, .noSourceNote: whyEmpty = .documentUnmatched } }",
            "} catch { return Found(whyEmpty: .failed) }", #"answer.whyEmpty = "\(found.whyEmpty)""#,
        ], file: "ArchivalNeighbors.swift")
        NoteViewParityTests.expect(try sources.web("sources/NeighboursScreen.tsx"), holds: [
            "const whyEmpty = data?.emptyMessage ?? words.failed;", "<h2>{words.empty}</h2> <p>{whyEmpty}</p>",
            "{data.notShown && <p className=\"note\">{data.notShown}</p>}",
        ], file: "NeighboursScreen.tsx")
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
            // The repository and the lot by the names a reader knows, and not by the authority's keys.
            "if let repository = record.repositoryName {", "if let lot = record.lotNumber {",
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
            #"let parts = [record.repositoryName, record.recordGroup.map { "RG \($0)" }].compactMap { $0 } return parts.isEmpty ? nil : parts.joined(separator: " · ")"#,
            "let fraction = min(max(overlap, 0), 1)", ".frame(width: max(2, 56 * fraction), height: 4)",
            "item.overlap.formatted(.percent.precision(.fractionLength(0)))",
            "appState.manifestStore.entry(forVolumeId: volumeId)?.coveredYears?.middle",
            "detail.record(timeline: CollectionRelations.citedOverTime(volumeMidpoints: midpoints),",
            "CollectionRelations.timelineNarrative(for: timeline)))",
            "bucket.era.shortLabel),", #"rowCells: timeline.map { [$0.era.fullLabel, "\($0.volumeCount)"] })"#,
            "guard let lot = record.lotFileNorm else { return nil } return LotClaimantsIndexStore.shared?.claimants(forRawLot: lot)",
            "claimants.count.formatted()))", "if let naId = record.naId, claimants.contains(where: { $0.naId == naId }) {",
            #"var parts = [String(format: String(localized: "collection.detail.divided.naid %@", defaultValue: "NAID %@"), claimant.naId)] if let rg = claimant.recordGroup { parts.append("RG \(rg)") } if let dates = claimant.dateRange { parts.append(dates) } return parts.joined(separator: " · ")"#,
            "if let entries = claimant.hmsMlrEntryNumbers, !entries.isEmpty {", #"entries.joined(separator: ", ")))"#,
            "if let url = URL(string: claimant.catalogURL) {",
            "return (index.referenceCount(forCollectionId: record.id), index.volumeCounts(forCollectionId: record.id))",
            // Each count says its form for one through `CountCopy.phrase`, on the count that its sentence is about.
            "Text(CountCopy.phrase(record.aliases.count - Self.aliasDisplayCap, one: String(localized: \"collection.detail.aliases.more.one\",",
            "Text(CountCopy.phrase(stats.documentCount, one: String(localized: \"collection.detail.local.counts.one\",",
            "%1$@ documents in %2$@ cite this collection.\"), then: [CountCopy.volumes(stats.volumeCount)]))",
            ": CountCopy.phrase(related.count, one: String(localized: \"collection.detail.related.showAll.one\",",
            "Text(CountCopy.phrase(item.sharedVolumeCount, one: String(localized: \"collection.detail.related.shared.one\",",
            "Text(CountCopy.phrase(LotClaimantsIndexStore.shared?.lots.count ?? 0, one: String(localized: \"collection.detail.divided.footer.one\",",
            "Text(CountCopy.phrase(pointers.total, one: String(localized: \"collection.detail.unprinted.counts.one\",",
            "in this collection %1$@ times.\"), then: [CountCopy.volumes(pointers.volumes.count)]))",
            ": CountCopy.phrase(pointers.volumes.count, one: String(localized: \"collection.detail.unprinted.showAll.one\",",
            ": CountCopy.phrase(record.volumeIds.count, one: String(localized: \"collection.detail.volumes.showAll.one\",",
            "Text(CountCopy.phrase(record.volumeIds.count, one: String(localized: \"collection.detail.volumes.header.one\",",
            "if child.volumeIds.count > 1 { Text(CountCopy.phrase(child.volumeIds.count, one: String(localized: \"collection.detail.child.volumes.one\",",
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
            "let midpoints = record.volumeIds.compactMap { resources.volume($0)?.coveredYears?.middle }",
            "id: record.id, name: record.name, repository: record.repositoryName, recordGroup: record.recordGroup, lotNumber: record.lotNumber, aliases: record.aliases,",
            "repository: $0.record.repositoryName, recordGroup: $0.record.recordGroup, sharedVolumeCount: $0.sharedVolumeCount,",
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
            "[words.repository, collection.repository], [words.recordGroup, collection.recordGroup && `RG ${collection.recordGroup}`], [words.lot, collection.lotNumber],",
            // The counts' forms, each on the count that its sentence is about, as the app's.
            "{counted(collection.aliases.length - aliasDisplayCap, words.aliasesMoreOne, words.aliasesMoreMany)}",
            "return counted(count, copy.annotations.volumesOne, copy.annotations.volumesMany);",
            "{counted(collection.documentCount, words.localCountsOne, (documents) => words.localCountsMany(documents, volumeCount(collection.volumeCount)), )}",
            "label={counted(collection.related.length, words.relatedShowAllOne, words.relatedShowAllMany)}",
            "{counted(item.sharedVolumeCount, words.relatedSharedOne, words.relatedSharedMany)}",
            "{words.dividedIntro(collection.divided.claimants.length.toLocaleString('en-US'))}",
            "footer={counted(collection.divided.dividedLots, words.dividedFooterOne, words.dividedFooterMany)}",
            "const inVolumes = volumeCount(volumes); return counted( total, () => words.unprintedCountsOne(inVolumes), (citations) => words.unprintedCountsMany(citations, inVolumes), );",
            "{unprintedCounts(collection.pointers.total, collection.pointers.volumes.length)}",
            "label={counted(collection.pointers.volumes.length, words.showAllVolumesOne, words.showAllVolumesMany)}",
            "label={counted(collection.volumes.length, words.showAllVolumesOne, words.showAllVolumesMany)}",
            "{child.volumeCount > 1 && ( <p className=\"se-dates\">{counted(child.volumeCount, words.childVolumesOne, words.childVolumesMany)}</p> )}",
            // The page's own: an address that an update changed goes on to the record that took its place, which the server names.
            "const successor = collection.error instanceof ApiError ? collection.error.problem?.successor : undefined;",
        ], file: "CollectionScreen.tsx")
        // The sections in the view's order on the page.
        let order = ["title={words.overview}", "title={words.catalog}", "title={words.local}", "title={words.related}",
                     "title={words.timeline}", "title={words.divided}", "title={words.unprinted}",
                     "title={counted(collection.volumes.length, words.volumesOne, words.volumesMany)}", "title={words.children}"]
        let places = order.map { record.range(of: $0)?.lowerBound }
        #expect(places.allSatisfy { $0 != nil } && zip(places, places.dropFirst()).allSatisfy { $0! < $1! }, "CollectionScreen.tsx draws the sections in the view's order")
        NoteViewParityTests.expect(try sources.web("sources/sourcesRules.ts"), holds: [
            "const parts = [record.repository, record.recordGroup && `RG ${record.recordGroup}`].filter((part): part is string => !!part); return parts.length > 0 ? parts.join(' · ') : undefined;",
            "return overlap.toLocaleString('en-US', { style: 'percent', minimumFractionDigits: 0, maximumFractionDigits: 0, roundingMode: 'halfEven' });",
            "const fraction = Math.min(Math.max(overlap, 0), 1); return Math.max(2, 56 * fraction);",
            "const parts = [copy.archivalCollection.dividedNAID(claimant.naId)]; if (claimant.recordGroup) parts.push(`RG ${claimant.recordGroup}`); if (claimant.dateRange) parts.push(claimant.dateRange); return parts.join(' · ');",
            "if (count !== undefined) return counted(count, words.neighboursCountOne, words.neighboursCountMany); return words.neighbours;",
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
            // A file listed under the office that kept it is asked for by its own words, and not by the office's.
            "if lot == nil, cls == nil, job == nil, let office = series, namesAnOffice(office), let own = trimmed(entry.rawText), !own.hasPrefix(office) { series = own }",
            #"series.hasPrefix("Bureau of ") || series == "Department of State" || series == "Department of State.""#,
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
            "if resolution == nil, let claimants = ArchivalResolver.dividedLotClaimants(lotFile: lotFile) {", "claimants.count.formatted()))",
            "Text(CountCopy.phrase(authority.volumeIds.count, one: String(localized: \"browser.sources.collection.one\",",
            "Text(CountCopy.phrase(crossVolume.volumeIds.count, one: String(localized: \"browser.sources.crossVolume.one\",", "Text(CountCopy.volumes(volumeIds.count))",
            "if let count { Text(count, format: .number)",
            ".foregroundStyle(count == 0 ? AnyShapeStyle(CaptionStyle.tertiary) : AnyShapeStyle(.tint)) .help(count == 0",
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
            "{row.dividedSeriesCount !== undefined && ( <p className=\"se-caption\">{words.divided(row.dividedSeriesCount.toLocaleString('en-US'))}</p> )}",
            "{row.collection ? (", ") : row.crossVolume ? (",
            "{counted(row.collection.volumeCount, words.collectionOne, words.collectionMany)}",
            "{counted(row.crossVolume.length, words.crossVolumeOne, words.crossVolumeMany)}",
            "<h3 id={listId}>{counted(list.volumes.length, copy.annotations.volumesOne, copy.annotations.volumesMany)}</h3>",
        ], file: "VolumeSourcesOutline.tsx")

        // Whether a volume's list of sources is there to show, which the app asks of a section before it draws one, and what
        // stands in its place for a volume that waits.
        NoteViewParityTests.expect(try sources.app("Browser/BrowserViewModel.swift"), holds: [
            "guard let list = SectionNeedsIndex(section).list else { return hasDocuments } return (try? indexingPipeline?.canShow(list, of: volumeId)) == true",
        ], file: "BrowserViewModel.swift")
        NoteViewParityTests.expect(outlineServer, holds: [
            "let indexed = (try? served.pipeline.canShow(.sources, of: volumeId)) == true",
        ], file: "VolumeSources.swift")
        NoteViewParityTests.expect(try sources.web("sources/VolumeSourcesOutline.tsx"), holds: [
            "<h2>{outline.data.indexed ? words.empty : words.notIndexed}</h2> {!outline.data.indexed && <p>{words.notIndexedDetail}</p>}",
        ], file: "VolumeSourcesOutline.tsx")

        // The provenance chip's glyphs by tier, drawn here as shapes.
        NoteViewParityTests.expect(try sources.app("Provenance/ProvenanceChip.swift"), holds: [
            #"case .frusOnly: return "square.fill" case .joined: return "triangle.fill" case .computed: return "circle.fill""#,
        ], file: "ProvenanceChip.swift")
    }
}
