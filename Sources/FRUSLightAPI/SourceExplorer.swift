// Source Explorer (PLAN's S22d): a document's source note resolved as the app's Source Explorer resolves it,
// before it asks the NARA Catalog anything, and the panels the app draws from what it resolved.
//
// The resolution is the kit's `SourceExplorerResolution` (FRUS-Explorer#1894), which both of the app's views
// run in `load()`: the parse, the collection authority's record, the pre-1906 country series, the document's
// day, the marking the index stores, the unprinted pointers, the archival neighbours and the presidential-library
// catalogue's answer, over the served index and the server's copies of the bundled files. The panels are the
// iOS view's sections (`SourceExplorerView`), in its order, each built from the kit's readers that view calls
// while drawing (FRUS-Explorer#1895 made them public, with `SourceExplorerPanels`): the view's few rules that
// choose a section, a row or a link are mirrored here and held to the app's source by
// `SourceExplorerParityTests`. A sentence the kit chooses by what the note gives (`SourceExplorerCopy`,
// `SourceExplorerPanels`) is the kit's, sent as it writes it. The words that never change, the view's own and the
// kit's, are the browser app's (web/src/copy.ts), held to the app's source by the same suite.
//
// Nothing here calls NARA or any other service: the NARA Catalog section names the query the app would run
// and the manual search it offers, which PLAN's S22e runs through a proxy of its own. The `offline` block is
// what check 8 reads (`frus-parity check-source-explorer`): the lot the bundled central files resolve, the
// Numerical File's rolls and the authority's record, beside the parse and its keys, which the check holds to
// the export generator's record for the same note.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import SourceNoteKit

/// A document's Source Explorer, as the app's view shows it before any NARA Catalog search.
public struct SourceExplorerAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    public var volumeId: String
    public var documentId: String
    /// The document's title, as a list calls it, for the page's subtitle.
    public var documentTitle: String
    /// The source note the index stores for the document, the reader's (`IndexingPipeline.extractSourceNote`);
    /// empty for a document that prints none.
    public var rawSourceNote: String
    /// Whether the note is more than blank: the view's `hasSourceNote`.
    public var hasSourceNote: Bool
    /// The note, parsed (`SourceNoteParser`): its case and its values.
    public var parsed: ParsedNote
    /// The chip beside the note: the marking it prints, else the one the index stores
    /// (`IndexingPipeline.classificationMarking(sourceNote:stored:)`).
    public var classificationMarking: String?
    /// The dateline the panels read, the reader's or the index's (`SourceExplorerDocumentContext`), and the year
    /// every year-dependent section reads, which comes from it (`effectiveYear`).
    public var dateline: String?
    public var year: Int?
    /// The keys the parse gives, which the archival neighbours and the lot rows are matched on.
    public var keys: Keys
    /// The provenance section's panels, in the view's order, for a document with a note.
    public var provenance: [Panel]
    /// The pre-1906 section, when it found the digitized series a document was likely filed in.
    public var countrySeries: CountrySeries?
    /// The section a document with no note shows when the pre-1906 section found none.
    public var noSourceNote: NoSourceNote?
    /// The Archival Neighbors section.
    public var neighbours: Neighbours
    /// The Archival Collection section: the authority's record, when the note names one.
    public var collection: CollectionRow?
    /// The Unprinted Material section, for a document whose footnotes point at material FRUS did not print.
    public var unprinted: Unprinted?
    /// What check 8 reads.
    public var offline: Offline

    /// A parsed source note: its `ParsedSourceNote` case and the values the case holds, by their labels,
    /// absent ones left out.
    public struct ParsedNote: Codable, Equatable, Sendable {
        public var kind: String
        public var fields: [String: String]
    }

    /// The keys the app derives from the parse (SourceNoteKit's).
    public struct Keys: Codable, Equatable, Sendable {
        /// Whether the parse supports the archival neighbours' query (`supportsArchivalNeighbors`).
        public var supportsArchivalNeighbors: Bool
        /// The neighbours' key (`archivalNeighborKey`).
        public var archivalNeighborKey: String?
        /// The compact lot key of the lot the note cites (`SourceNoteParser.lotFileNorm`).
        public var lotFileNorm: String?
        /// The central-file class the note cites (`CollectionKeying.centralFilesClass`), read with its volume's year, as
        /// the index stores it and the Source Explorer export derives it (`ExportClassification.derivedKeys(for:note:
        /// volumeYear:)`), which check 8 holds it to: `File No. 138/55` is class 138 in a volume of 1915, and a case's
        /// number in one of 1909. No screen reads this key, and neither of the app's views reads a class, stored or
        /// derived: their Digitized Scans read the file identifier (`DigitizedRangeIndex.classAndSerial(fromFileIdentifier:)`),
        /// as the server's do.
        public var decimalClass: String?
        /// The marking the note prints (`SourceNoteParser.classificationMarking(fromSourceNote:)`).
        public var noteMarking: String?
    }

    /// One of the provenance section's panels: its kind, and what it shows.
    public struct Panel: Codable, Equatable, Sendable {
        public var kind: String
        /// The Type row, where the note decides it (`SourceExplorerCopy`): a central file's by its record group, a lot
        /// file's by the group the note gives, a library's by whether the National Archives runs it, and the foreign
        /// policy file's by who holds the document.
        public var typeValue: String?
        // The Provenance rows' values, each a fact the panel's kind names.
        public var recordGroup: String?
        public var recordGroupSource: String?
        public var fileIdentifier: String?
        public var lotNumber: String?
        public var series: String?
        public var lotFile: String?
        public var box: String?
        public var jobNumber: String?
        /// A library citation's place, and what its row calls it: a library, or a repository.
        public var library: String?
        public var libraryLabel: String?
        public var libraryCollection: String?
        public var seriesName: String?
        public var description: String?
        public var citation: String?
        /// What to give an archivist with a request for the original, in the kit's sentence, which says so where the note
        /// gives no number.
        public var request: String?
        /// The sentence the panel's own answer chooses: over the Numerical File's rolls and the scans, how they hold the
        /// file; under a filing period's link, what its page has; under the foreign policy file's links, what they hold;
        /// under a curated finding aid, what it covers (`CuratedLibraryResolution.readerNote`); and for a named series with
        /// nothing curated, what its name says (`NamedFileSeriesRouting.explainer`).
        public var explainer: String?
        /// A link and its words: NARA's State Department records page, a CREST search, a finding aid.
        public var link: Link?
        public var links: [Link]?
        /// A Subject-Numeric citation's designation, block of years, handbooks and the era's page.
        public var designation: String?
        public var block: String?
        public var handbooks: [Link]?
        /// The filing period a year resolves, or, with none, the full table (`allFilingPeriods`).
        public var period: Link?
        public var manual: Link?
        public var periods: [FilingPeriodRow]?
        /// The Numerical File's rolls for a file number, or none: the gap's two links.
        public var scans: [Scan]?
        /// How NARA's scans hold a decimal file: `resolved`, `multiple` or `classOnly`.
        public var scanState: String?
        public var caveat: String?
        /// The kit's words for a section it titles itself, and its notes.
        public var title: String?
        public var notes: [String]?
        /// Paris Peace Conference records, the library catalogue's collection and series.
        public var records: [Record]?
        public var findingAidsTitle: String?
        public var findingAids: [Record]?
        /// A curated lot outcome, or NARA's divided series.
        public var outcome: CuratedOutcome?
        /// A bundled lot's NARA series.
        public var lot: BundledLot?
        /// The presidential-library catalogue's answer.
        public var libraryOutcome: LibraryOutcome?
        /// The repository's own guidance, outside NARA's custody.
        public var guidance: Guidance?
        /// The NARA Catalog query the app would run here, which PLAN's S22e runs, and its manual search.
        public var catalogQuery: CatalogQuery?
        /// A named series' evidence: what a volume's own list of sources says of it.
        public var rationale: String?
        /// A previously published citation the grammar recognizes (`PublishedCitationGrammar`): its publication's
        /// case and what to look for in it.
        public var publication: String?
        public var publicationDesignation: String?

        init(kind: String) { self.kind = kind }
    }

    /// A link: where it goes and the words it shows, when the kit writes them.
    public struct Link: Codable, Equatable, Sendable {
        public var url: String
        public var label: String?
    }

    /// A row of the full table of filing periods (`FilingPeriod`).
    public struct FilingPeriodRow: Codable, Equatable, Sendable {
        public var id: String
        public var label: String
        public var url: String
        public var manuals: [Link]
    }

    /// A digitized scan: a decimal file range or a Numerical File roll (`DigitizedScanPresentation`).
    public struct Scan: Codable, Equatable, Sendable {
        public var title: String
        public var objectCount: Int
        /// The kit's count of images, when there are any.
        public var imageCountLabel: String?
        public var pdf: Link?
        public var catalogURL: String?
        /// Whether it is one of several ranges that hold the file, each shown with the app's "Possible" chip.
        public var candidate: Bool
        /// A Numerical File roll's NAID, for check 8.
        public var naId: String?
    }

    /// A catalog record the panel names: NARA's title, its dates, its address and the label above it.
    public struct Record: Codable, Equatable, Sendable {
        public var label: String?
        public var title: String
        public var dates: String?
        public var catalogURL: String?
    }

    /// A curated lot outcome (`CuratedLotOutcome`), or the series NARA divided a lot across.
    public struct CuratedOutcome: Codable, Equatable, Sendable {
        /// `possible`, `candidates` or `referral`.
        public var kind: String
        public var series: [CuratedSeriesRow]
        public var rationale: String
        public var creatorName: String?
        public var seeAllURL: String?
        public var guidance: String?
        public var seriesCount: Int?
        public var entryNumberRange: String?
        public var browseURL: String?
    }

    /// A curated series (`CuratedSeries`).
    public struct CuratedSeriesRow: Codable, Equatable, Sendable {
        public var title: String
        public var catalogURL: String
        public var entryNumber: String?
        public var dateRange: String?
    }

    /// A lot's one bundled series (`LotFileEntry`), with NARA's facts about it.
    public struct BundledLot: Codable, Equatable, Sendable {
        public var title: String
        /// The enclosing series' title, for a record below the series level.
        public var seriesTitle: String?
        public var creator: String?
        public var accessStatus: String?
        public var accessRestrictions: [String]?
        /// Shown only when publication is restricted (`isUseRestricted`).
        public var useStatus: String?
        public var useRestrictions: [String]?
        public var years: String?
        public var extent: String?
        public var heldAt: String?
        public var findingAids: [String]?
        public var entryNumbers: [String]?
        public var seriesEntryNumbers: [String]?
        public var catalogURL: String
    }

    /// The presidential-library catalogue's answer (`PresidentialLibraryOutcome`), in the kit's words.
    public struct LibraryOutcome: Codable, Equatable, Sendable {
        public var sectionTitle: String
        public var collection: Record?
        public var resolvedSeries: Record?
        public var caveat: String?
        public var candidates: [Record]
        public var provenanceNote: String
    }

    /// The repository that holds what NARA does not (`ManuscriptRepositoryGuidance.Entry`), in the kit's words.
    public struct Guidance: Codable, Equatable, Sendable {
        public var name: String
        public var formerName: String?
        public var citedAsLabel: String
        public var holdings: String
        public var link: Link?
    }

    /// The NARA Catalog query the app's `load()` runs for the note with a key, and the manual search its section
    /// offers. The NARA proxy runs it (PLAN's S22e): `search` is its body for `POST /api/v1/nara/search`.
    public struct CatalogQuery: Codable, Equatable, Sendable {
        /// `lotVariants`, `recordGroup` or `presidentialMaterials`, or nil when the app would run none.
        public var route: String?
        public var manualSearchURL: String?
        /// The query, with the fields `load()` gives it.
        public var search: NARASearch?
        /// How far the query's answer is tied to the citation (`CatalogQueryEvidence`): the section's title,
        /// its caveat and whether its rows are verified, which the app shows once it has a key.
        public var evidence: CatalogEvidence?
    }

    /// `CatalogQueryEvidence`, in the kit's words.
    public struct CatalogEvidence: Codable, Equatable, Sendable {
        public var sectionTitle: String
        public var caveat: String?
        public var isVerified: Bool
    }

    /// The pre-1906 section's homes (`CountrySeriesOutcome.resolved`), in the kit's words.
    public struct CountrySeries: Codable, Equatable, Sendable {
        /// The kit's line above the document's own rolls where they were matched to the date the Office of the
        /// Historian's editors gave it, not the dateline's (`SourceExplorerResolution.documentRollsNote`): the
        /// dateline prints no date (FRUS-Explorer#1976) or misprints it (#2071).
        public var rollsNote: String?
        /// The serial FRUS prints above the document, labelled by the lead home's direction.
        public var serial: Serial?
        /// Whether a row names the part of the page it is for (`showsPartLabels`), and the kit's note then.
        public var enclosureNote: String?
        public var homes: [Home]

        public struct Serial: Codable, Equatable, Sendable {
            public var title: String
            public var caption: String
        }

        public struct Home: Codable, Equatable, Sendable {
            public var category: String
            public var confidence: String
            /// `high` or `medium`, for the chip's colour.
            public var confidenceLevel: String
            /// Whether the register of chiefs of mission decided the row (the second provenance chip).
            public var chiefOfMission: Bool
            /// The part of the page its rolls hold, when a row names it.
            public var part: String?
            public var rationale: String
            public var rolls: [Record]
        }
    }

    /// The section a document with no note shows when the pre-1906 section found no roll.
    public struct NoSourceNote: Codable, Equatable, Sendable {
        /// `notChecked`, `notApplicable` or `noMatch`.
        public var state: String
        /// Why it was not checked (`NotCheckedReason`'s case), and the kit's sentence for it.
        public var reason: String?
        public var message: String?
        /// Where the Department filed a document of its year, the kit's sentence (`SourceExplorerCopy.likelyFiling(year:)`),
        /// for one of 1910 or earlier.
        public var likelyFiling: String?
    }

    /// The Archival Neighbors section (`relatedDocumentsSection`).
    public struct Neighbours: Codable, Equatable, Sendable {
        /// The documents from the same archival source, at most 30.
        public var documents: [Neighbour]
        /// How many matched in all.
        public var totalCount: Int
        /// The line above the list (`archivalNeighborBasis`), the kit's.
        public var basis: String?
        /// The kit's line under a list that stops short: how many more documents share the source.
        public var notShown: String?
        /// Why the list is empty (`relatedEmptyState`): `noNeighbors`, `subjectNumericNoNeighbors`,
        /// `subjectNumericUnkeyed`, `unmatched` or `noSourceNote`; or `failed`, where the search index didn't answer.
        public var emptyState: String?
        /// The kit's sentence for that state (`SourceExplorerCopy.noNeighbors`), in the server's words
        /// (`ArchivalNeighborsWords`). None for `failed`, which the browser says in its own words, since the app's asks the
        /// reader to close Source Explorer and open it again.
        public var emptyMessage: String?
        /// The footer's key (`relatedMatchKey`).
        public var matchKey: String?
    }

    /// One neighbour, as the view's row draws it (`DocumentHeaderDisplay.numberedRow`).
    public struct Neighbour: Codable, Equatable, Sendable {
        public var volumeId: String
        public var documentId: String
        public var number: String?
        public var title: String
        public var dateline: String?
    }

    /// The authority's record the note resolves to, as the section's link names it.
    public struct CollectionRow: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        /// The volumes that cite it, the section's "Cited in N volumes across the series".
        public var volumeCount: Int
    }

    /// The Unprinted Material section: each pointer's row, in reading order, and the kit's footer.
    public struct Unprinted: Codable, Equatable, Sendable {
        public var rows: [UnprintedRow]
        public var footer: String
        /// How many of the rows an Archives Visit's packet takes (`SourceExplorerResolution.packetPointers`): all but
        /// the Central Foreign Policy File's, which Add unprinted references counts and offers (FRUS-Explorer#2054).
        public var packetCount: Int
    }

    /// One pointer's row (`UnprintedPointer.rowText`), and the record it opens, when it resolved to one.
    public struct UnprintedRow: Codable, Equatable, Sendable {
        public var id: String
        public var title: String
        public var spokenTitle: String
        public var clause: String?
        public var repeatNote: String?
        public var sameLotNote: String?
        public var fileId: String?
        public var inherited: Bool
        /// The provenance chip's source (`ProvenanceSource`'s case).
        public var source: String
        public var record: CollectionRow?
    }

    /// What check 8 reads: the resolutions the export generator records for the note, each through the kit.
    public struct Offline: Codable, Equatable, Sendable {
        /// The lot the bundled central files resolve, the #321 and #351 guards applied
        /// (`ArchivalResolver.documentResolution` with the central files alone), as the export generator records
        /// it: it skips #1205's refusal of a lot NARA divides across several series, and so names one of them for
        /// such a lot, where the page's lot cards list every claimant. It is check 8's, not a lot's NARA record.
        public var lotBundle: Resolution?
        /// The Numerical File's rolls that hold the file, and whether none does (the coverage gap), for a central file's
        /// number in a document of 1906 to 1910. That is the export's window, and not the section's, which goes by the
        /// number's form in 1910 and before 1906 (`NARACatalogClient.isNumericalFile(year:fileIdentifier:)`).
        public var numericalFileRolls: [Resolution]?
        public var numericalFileCoverageGap: Bool?
        /// The authority's record (`SourceExplorerResolution.authorityRecord`).
        public var collectionAuthority: AuthorityRecord?
    }

    /// A catalog resolution (`ArchivalResolution`), or a roll's identity.
    public struct Resolution: Codable, Equatable, Sendable {
        public var naId: String
        public var catalogURL: String
        public var title: String
        public var recordGroup: String?
        public var matchType: String?
        public var hmsMlrEntryNumbers: [String]?
        public var levelOfDescription: String?
        public var seriesNaId: String?
        public var seriesTitle: String?
        public var seriesHmsMlrEntryNumbers: [String]?
    }

    /// The authority record's identity (`AuthorityCollectionRecord`).
    public struct AuthorityRecord: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        public var naId: String?
        public var catalogURL: String?
    }
}

enum SourceExplorerRoutes {
    static func add(to router: Router<APIRequestContext>, provider: ServedIndexProvider, resources: ServerResources,
                    reader: ReaderService) {
        router.get("/api/v1/volumes/:volumeId/documents/:documentId/sources") { request, context -> SourceExplorerAnswer in
            try FormQuery(request.uri.query).refuseUnknown([])
            let volumeId = try context.parameters.require("volumeId")
            let documentId = try context.parameters.require("documentId")
            guard resources.volume(volumeId) != nil else { throw APIProblem.volumeNotFound(volumeId) }
            guard documentId.utf8.count <= 256, FRUSURLScheme.isSafeComponent(documentId) else {
                throw APIProblem.invalidParameter("documentId", "\(documentId) is not a document's id.")
            }
            // The files any note may read are decoded once each, off the cooperative pool and before the index is
            // held, so that a job waits on none of it: the authority (2 MB), the central files (3.6 MB) with the
            // volume sources and the claimants, and the smaller files the panels and the classifier read.
            try await Blocking.run { warm(resources) }
            let served = try await provider.served()
            guard let entry = try await served.pipeline.document(forDocumentId: documentId, inVolume: volumeId) else {
                throw APIProblem(.notFound, code: "DOCUMENT_NOT_FOUND", detail: "The index holds no document \(documentId) in \(volumeId).")
            }
            // The presidential-library catalogue (3.3 MB) only for a library citation, as the app's views read it.
            if case .presidentialLibrary = SourceNoteParser().parse(entry.sourceNote ?? "") {
                try await Blocking.run { _ = resources.sourceExplorer(\.presidentialLibraries) }
            }
            // The stack is held until the answer is built, so that a job waits for it before it writes (PLAN's S21d).
            let answer = await answer(for: entry, pipeline: served.pipeline, resources: resources,
                                      documents: ReaderDocuments(reader: reader))
            withExtendedLifetime(served) {}
            return answer
        }
    }

    /// Decodes the files any note may read, once each: the authority, the archival indexes, the chiefs-of-mission
    /// register, the curated lots and libraries, the series facts, the digitized ranges and the roll scans.
    static func warm(_ resources: ServerResources) {
        _ = resources.collectionAuthority
        _ = resources.archivalIndexes
        _ = resources.sourceExplorer(\.chiefsOfMission)
        _ = resources.sourceExplorer(\.curatedLots)
        _ = resources.sourceExplorer(\.curatedLibraries)
        _ = resources.sourceExplorer(\.seriesFacts)
        _ = resources.sourceExplorer(\.digitizedRanges)
        _ = resources.sourceExplorer(\.rollScans)
    }

    /// The NARA client, for the addresses it builds without a key, which need no network; it never searches here,
    /// so its session, the kit's default, sends nothing.
    static let client = NARACatalogClient(keyProvider: NoKey())

    /// A key provider with no key: nothing in S22d asks NARA anything.
    struct NoKey: NARACatalogKeyProvider {
        func naraCatalogAPIKey() async throws -> String? { nil }
    }

    /// The reader's parses, which the classifier reads a pre-1906 document's enclosures from, so that a volume is
    /// parsed once for the reader and for Source Explorer alike. It keeps nothing of its own: the reader keeps its
    /// recent parses.
    struct ReaderDocuments: DocumentASTSource {
        let reader: ReaderService

        func ast(volumeId: String, documentId: String) async -> FRUSDocumentAST? {
            try? await reader.document(volume: volumeId, document: documentId).ast
        }

        func store(_ documents: [FRUSDocumentAST], volumeId: String) async {}
    }

    /// The document's Source Explorer: the kit's resolution, as the app's view runs it, and the panels drawn from it.
    static func answer(for entry: DocumentBrowserEntry, pipeline: IndexingPipeline, resources: ServerResources,
                       documents: any DocumentASTSource) async -> SourceExplorerAnswer {
        let note = entry.sourceNote ?? ""
        // The app's route: the reader's header and dateline, and no year, so that the hydration reads the kit's one
        // rule, `SourceExplorerDocumentContext.year(dateline:indexDateISO:volumeId:datelineApparentTypo:)`: the
        // dateline's year, else the index's date for the document, and the date's where the dateline misprints its
        // year (FRUS-Explorer#2025, #2071), the year the Source Explorer export reads from the same file.
        let route = CountrySeriesRoute(header: entry.header, dateline: entry.dateline, year: nil,
                                       volumeId: entry.volumeId, documentId: entry.documentId)
        let archival = resources.archivalIndexes
        let dependencies = SourceExplorerResolution.Dependencies(
            collectionAuthority: resources.collectionAuthority,
            centralFiles: archival.centralFiles,
            chiefsOfMission: resources.sourceExplorer(\.chiefsOfMission) ?? .empty,
            presidentialLibraries: resources.sourceExplorer(\.presidentialLibraries),
            curatedLibraries: resources.sourceExplorer(\.curatedLibraries),
            parsedDocuments: documents, volumeURL: nil)
        let resolution = await SourceExplorerResolution(rawSourceNote: note)
            .resolved(route: route, pipeline: pipeline, dependencies: dependencies)
        return answer(entry: entry, resolution: resolution, resources: resources)
    }

    /// The panels for a resolved note, as the view's `body` draws them.
    static func answer(entry: DocumentBrowserEntry, resolution: SourceExplorerResolution,
                       resources: ServerResources) -> SourceExplorerAnswer {
        let note = resolution.rawSourceNote
        let parsed = resolution.parsed
        let hasSourceNote = resolution.hasSourceNote
        let year = resolution.documentContext?.year
        let panels = Panels(note: note, resolution: resolution, year: year, resources: resources)

        var countrySeries: SourceExplorerAnswer.CountrySeries?
        var noSourceNote: SourceExplorerAnswer.NoSourceNote?
        switch resolution.countrySeries {
        case .resolved(let homes, let serialLabel):
            countrySeries = panels.countrySeries(homes, serialLabel: serialLabel, serial: resolution.documentContext?.despatchSerial)
        case .loading, .notChecked, .noMatch, .notApplicable:
            if !hasSourceNote { noSourceNote = panels.noSourceNote(resolution.countrySeries) }
        }

        let isEditorialNote = entry.isEditorialNote
        return SourceExplorerAnswer(
            volumeId: entry.volumeId, documentId: entry.documentId,
            documentTitle: displayTitle(header: entry.header, documentNumber: entry.documentNumber,
                                        isEditorialNote: isEditorialNote, documentId: entry.documentId),
            rawSourceNote: note, hasSourceNote: hasSourceNote,
            parsed: Self.describe(parsed),
            classificationMarking: hasSourceNote
                ? IndexingPipeline.classificationMarking(sourceNote: note, stored: resolution.storedClassification) : nil,
            dateline: resolution.documentContext?.dateline, year: year,
            keys: SourceExplorerAnswer.Keys(
                supportsArchivalNeighbors: parsed.supportsArchivalNeighbors,
                archivalNeighborKey: parsed.archivalNeighborKey,
                lotFileNorm: Self.rawLot(of: parsed).map { SourceNoteParser.lotFileNorm($0) },
                decimalClass: CollectionKeying.centralFilesClass(
                    parsed: parsed, note: note, volumeYear: SourceNoteParser.volumeYear(ofVolumeId: entry.volumeId)),
                noteMarking: SourceNoteParser.classificationMarking(fromSourceNote: note)),
            provenance: hasSourceNote ? panels.provenance(parsed) : [],
            countrySeries: countrySeries, noSourceNote: noSourceNote,
            neighbours: panels.neighbours(resolution.relatedDocuments),
            collection: resolution.authorityRecord.map(Self.row),
            unprinted: resolution.unprintedPointers.isEmpty ? nil : SourceExplorerAnswer.Unprinted(
                rows: resolution.unprintedPointers.map(Self.row),
                footer: SourceExplorerResolution.UnprintedPointer.sectionFooter(hasSourceNote: hasSourceNote),
                packetCount: resolution.packetPointers.count),
            offline: panels.offline(parsed))
    }

    /// A parse, as its case and its values by their labels, absent ones left out.
    static func describe(_ parsed: ParsedSourceNote) -> SourceExplorerAnswer.ParsedNote {
        func note(_ kind: String, _ fields: [String: String?]) -> SourceExplorerAnswer.ParsedNote {
            SourceExplorerAnswer.ParsedNote(kind: kind, fields: fields.compactMapValues { $0 })
        }
        switch parsed {
        case .centralFiles(let recordGroup, let fileIdentifier):
            return note("centralFiles", ["recordGroup": recordGroup, "fileIdentifier": fileIdentifier])
        case .cfpfFile(let fileIdentifier):
            return note("cfpfFile", ["fileIdentifier": fileIdentifier])
        case .lotFile(let recordGroup, let lotNumber, let fileIdentifier):
            return note("lotFile", ["recordGroup": recordGroup, "lotNumber": lotNumber, "fileIdentifier": fileIdentifier])
        case .presidentialLibrary(let library, let collection, let fileIdentifier):
            return note("presidentialLibrary", ["library": library, "collection": collection, "fileIdentifier": fileIdentifier])
        case .naraCollection(let recordGroup, let series, let lotFile, let box):
            return note("naraCollection", ["recordGroup": recordGroup, "series": series, "lotFile": lotFile, "box": box])
        case .ciaCollection(let jobNumber, let box, let description):
            return note("ciaCollection", ["jobNumber": jobNumber, "box": box, "description": description])
        case .namedFileSeries(let seriesName, let fileIdentifier):
            return note("namedFileSeries", ["seriesName": seriesName, "fileIdentifier": fileIdentifier])
        case .foreignGovernmentArchive(let description):
            return note("foreignGovernmentArchive", ["description": description])
        case .previouslyPublished(let citation):
            return note("previouslyPublished", ["citation": citation])
        case .unrecognized(let rawText):
            return note("unrecognized", ["rawText": rawText])
        }
    }

    /// The lot a parse cites: a lot file's, or a National Archives citation's.
    static func rawLot(of parsed: ParsedSourceNote) -> String? {
        switch parsed {
        case .lotFile(_, let lotNumber, _): return lotNumber
        case .naraCollection(_, _, let lotFile, _): return lotFile
        default: return nil
        }
    }

    static func row(_ record: AuthorityCollectionRecord) -> SourceExplorerAnswer.CollectionRow {
        SourceExplorerAnswer.CollectionRow(id: record.id, name: record.name, volumeCount: record.volumeIds.count)
    }

    static func row(_ pointer: SourceExplorerResolution.UnprintedPointer) -> SourceExplorerAnswer.UnprintedRow {
        let text = pointer.rowText
        let fileId = pointer.citation.fileId.flatMap { $0.isEmpty ? nil : $0 }
        return SourceExplorerAnswer.UnprintedRow(
            id: pointer.id, title: text.title, spokenTitle: text.spokenTitle, clause: text.clause,
            repeatNote: text.repeatNote, sameLotNote: text.sameLotNote, fileId: fileId,
            inherited: pointer.citation.inherited,
            source: "\(SourceExplorerProvenance.unprintedPointerSource(for: pointer.citation))",
            record: pointer.record.map(row))
    }
}

extension SourceExplorerRoutes {
    typealias Panel = SourceExplorerAnswer.Panel
    typealias Link = SourceExplorerAnswer.Link

    /// The panels, as `SourceExplorerView` draws them, over the server's files.
    struct Panels {
        let note: String
        let resolution: SourceExplorerResolution
        /// `effectiveYear`.
        let year: Int?
        let resources: ServerResources
        var client: NARACatalogClient { SourceExplorerRoutes.client }

        // MARK: The provenance section

        /// `provenanceSection(parsed:)`: a Subject-Numeric citation's own panel in any of its wordings, else the
        /// panel its case names.
        func provenance(_ parsed: ParsedSourceNote) -> [Panel] {
            if let subjectNumeric = SourceExplorerPanels.subjectNumericCitation(parsed: parsed, note: note,
                                                                               documentDay: resolution.documentDay) {
                return [subjectNumericPanel(subjectNumeric)]
            }
            switch parsed {
            case .centralFiles(let rg, let fileId):
                return centralFilesPanel(recordGroup: rg, fileIdentifier: fileId)
            case .cfpfFile(let fileId):
                return [foreignPolicyFilePanel(fileIdentifier: fileId)]
            case .lotFile(let rg, let lotNumber, let fileId):
                return lotFilePanel(recordGroup: rg, lotNumber: lotNumber, fileIdentifier: fileId)
            case .naraCollection(let rg, let series, let lot, let box):
                return naraCollectionPanel(recordGroup: rg, series: series, lotFile: lot, box: box)
            case .ciaCollection(let job, let box, let desc):
                var panel = Panel(kind: "cia")
                panel.jobNumber = job
                panel.box = box
                panel.description = desc
                panel.link = Link(url: client.ciaResearchURL(jobNumber: job).absoluteString,
                                  label: SourceExplorerCopy.crestLabel(jobNumber: job))
                return [panel]
            case .presidentialLibrary(let library, let collection, let fileId):
                return presidentialLibraryPanel(library: library, collection: collection, fileIdentifier: fileId)
            case .namedFileSeries(let series, let fileId):
                return namedFileSeriesPanel(seriesName: series, fileIdentifier: fileId)
            case .foreignGovernmentArchive(let desc):
                var panel = Panel(kind: "foreignArchive")
                panel.description = desc
                return [panel]
            case .previouslyPublished(let citation):
                var panel = Panel(kind: "previouslyPublished")
                panel.citation = citation
                if let published = PublishedCitationGrammar.parse(citation) {
                    panel.publication = published.publication.rawValue
                    panel.publicationDesignation = published.designation
                }
                return [panel]
            case .unrecognized:
                return [Panel(kind: "unrecognized")]
            }
        }

        /// `subjectNumericPanel(_:)`: the file designation, its block of years, the era's page and handbooks.
        func subjectNumericPanel(_ citation: SourceExplorerPanels.SubjectNumericCitation) -> Panel {
            var panel = Panel(kind: "subjectNumeric")
            panel.designation = citation.designation
            panel.block = citation.block
            panel.request = SourceExplorerCopy.subjectNumericRequest(designation: citation.designation)
            panel.handbooks = citation.handbooks.map { Link(url: $0.url.absoluteString, label: $0.label) }
            panel.period = Link(url: citation.pageURL.absoluteString)
            return panel
        }

        /// `cfpfPanel(fileIdentifier:)`: the type, whom to ask for the record, and the National Archives' two resources, by
        /// who holds the document (`ForeignPolicyFileCustody`). The Department of State still holds what is dated or was
        /// filmed from 1980 on, and the AAD database stops at 1979.
        func foreignPolicyFilePanel(fileIdentifier: String?) -> Panel {
            let text = SourceExplorerCopy.foreignPolicyFile(custody: ForeignPolicyFileCustody(note: note, year: year),
                                                            fileIdentifier: fileIdentifier)
            var panel = Panel(kind: "cfpf")
            panel.typeValue = text.typeValue
            panel.fileIdentifier = fileIdentifier
            panel.request = text.request
            panel.links = [Link(url: client.cfpfFAQURL.absoluteString, label: SourceExplorerCopy.foreignPolicyFileQuestionsLabel)]
            if text.offersAAD { panel.links?.append(Link(url: client.cfpfAADURL.absoluteString)) }
            panel.explainer = text.resourcesNote
            return panel
        }

        /// `centralFilesPanel(recordGroup:fileIdentifier:)`: the Provenance rows, then the Numerical File's rolls
        /// for a document filed there, the filing period for RG 59, the Paris Peace Conference's records for its record
        /// group, and the decimal file's scans. The kit says what was filed there
        /// (`NARACatalogClient.isNumericalFile(year:fileIdentifier:)`): every document of 1906 to 1909, and one of 1910 or
        /// of before 1906 whose number is a case's.
        func centralFilesPanel(recordGroup: String, fileIdentifier: String?) -> [Panel] {
            var provenance = Panel(kind: "centralFiles")
            provenance.typeValue = SourceExplorerCopy.centralFilesTypeValue(recordGroup: recordGroup)
            provenance.recordGroup = recordGroup.replacingOccurrences(of: "RG-", with: "RG ")
            provenance.fileIdentifier = fileIdentifier
            provenance.request = SourceExplorerCopy.centralFilesRequest(fileIdentifier: fileIdentifier)
            var panels = [provenance]
            if let fileIdentifier, let year, client.isNumericalFile(year: year, fileIdentifier: fileIdentifier) {
                panels.append(numericalFilePanel(fileIdentifier: fileIdentifier))
            }
            if recordGroup == "RG-59" || recordGroup == "59" {
                panels.append(periodPanel(fileIdentifier: fileIdentifier))
            }
            if ParisPeaceRecords.applies(recordGroup: recordGroup) {
                panels.append(parisPeacePanel())
            }
            if let fileIdentifier, let scans = digitizedScansPanel(fileIdentifier: fileIdentifier) {
                panels.append(scans)
            }
            return panels
        }

        /// The Numerical File's rolls that hold `fileIdentifier`'s case, none for a number that names no case.
        func numericalFileRolls(_ fileIdentifier: String) -> [NumericalFileRoll] {
            resources.archivalIndexes.centralFiles?.numericalFile.rolls(forFileNumber: fileIdentifier) ?? []
        }

        /// The Numerical File's rolls for a 1906–1910 file number (`numericalFileSection`), or the gap's links.
        func numericalFilePanel(fileIdentifier: String) -> Panel {
            let rolls = numericalFileRolls(fileIdentifier)
            var panel = Panel(kind: "numericalFile")
            panel.fileIdentifier = fileIdentifier
            if rolls.isEmpty {
                panel.links = [Link(url: NumericalFileIndex.cardIndexURL.absoluteString),
                               Link(url: NumericalFileIndex.numericalFileSeriesURL.absoluteString)]
            } else {
                let rollScans = resources.sourceExplorer(\.rollScans)
                panel.explainer = SourceExplorerCopy.numericalFileRolls(fileIdentifier: fileIdentifier, rollCount: rolls.count)
                panel.scans = rolls.map { roll in
                    var scan = Self.scan(DigitizedScanPresentation(roll: roll, scan: rollScans?.scan(forNaId: roll.naId)))
                    scan.naId = roll.naId
                    return scan
                }
            }
            return panel
        }

        /// `centralFilesPeriodSection(fileIdentifier:)`: the period the file's year resolves, with its finding
        /// aids, its manual and what NARA's page for it has, or the full table of periods with none.
        func periodPanel(fileIdentifier: String?) -> Panel {
            var panel = Panel(kind: "filingPeriod")
            if let year = DecimalFileSegment.filingYear(for: fileIdentifier, documentDay: resolution.documentDay,
                                                        documentYear: self.year) {
                panel.period = Link(url: client.decimalFilePeriodURL(year: year, fileIdentifier: fileIdentifier).absoluteString,
                                    label: client.decimalFilePeriodLabel(year: year, fileIdentifier: fileIdentifier))
                panel.manual = client.filingManualURL(year: year, fileIdentifier: fileIdentifier).map { Link(url: $0.absoluteString) }
                panel.explainer = SourceExplorerCopy.findingAidsNote(for: client.centralFilesPage(year: year, fileIdentifier: fileIdentifier))
            } else {
                panel.periods = SourceExplorerPanels.allFilingPeriods.map { period in
                    SourceExplorerAnswer.FilingPeriodRow(
                        id: period.id, label: period.label, url: period.url.absoluteString,
                        manuals: period.filingManuals.map { Link(url: $0.url.absoluteString, label: $0.label) })
                }
            }
            return panel
        }

        /// `parisPeaceSection()`: the Commission's record group and series, and NARA's finding aids for them.
        func parisPeacePanel() -> Panel {
            var panel = Panel(kind: "parisPeace")
            panel.title = ParisPeaceRecords.sectionTitle
            panel.records = [Self.record(ParisPeaceRecords.recordGroup, label: ParisPeaceRecords.recordGroupLabel),
                             Self.record(ParisPeaceRecords.series, label: ParisPeaceRecords.seriesLabel)]
            panel.notes = [ParisPeaceRecords.provenanceNote, ParisPeaceRecords.rollNote]
            panel.findingAidsTitle = ParisPeaceRecords.findingAidsTitle
            panel.findingAids = ParisPeaceRecords.findingAids.map { Self.record($0, label: nil) }
            return panel
        }

        /// `digitizedScansSection(fileIdentifier:)`: NARA's scans of the range a decimal citation's serial lands
        /// in, the ranges when several hold it, or the class's ranges when none covers it; nil for none.
        func digitizedScansPanel(fileIdentifier: String) -> Panel? {
            guard let index = resources.sourceExplorer(\.digitizedRanges),
                  let (cls, serial) = DigitizedRangeIndex.classAndSerial(fromFileIdentifier: fileIdentifier) else { return nil }
            var panel = Panel(kind: "digitizedScans")
            panel.fileIdentifier = fileIdentifier
            switch index.match(decimalClass: cls, serial: serial) {
            case .resolved(let range):
                panel.scanState = "resolved"
                panel.scans = [Self.scan(DigitizedScanPresentation(range))]
                panel.caveat = SourceExplorerPanels.scanCaveat
            case .multipleRanges(let ranges):
                panel.scanState = "multiple"
                panel.explainer = SourceExplorerCopy.overlappingScans(fileIdentifier: fileIdentifier, rangeCount: ranges.count)
                panel.scans = ranges.map { range in
                    var scan = Self.scan(DigitizedScanPresentation(range))
                    scan.candidate = true
                    return scan
                }
            case .classDigitizedButSerialNotCovered(let count):
                panel.scanState = "classOnly"
                panel.explainer = SourceExplorerCopy.classOnlyPartlyScanned(fileIdentifier: fileIdentifier, decimalClass: cls,
                                                                            rangeCount: count)
            case .none:
                return nil
            }
            return panel
        }

        /// `lotFilePanel(recordGroup:lotNumber:fileIdentifier:)`: the Provenance rows, the type by the record group the
        /// note gives and the group itself the curated one where there is one; the lot cards; and the NARA Catalog
        /// section, its manual search within that group.
        func lotFilePanel(recordGroup: String?, lotNumber: String, fileIdentifier: String?) -> [Panel] {
            let curatedRG = resources.sourceExplorer(\.curatedLots)?.recordGroup(forRawLot: lotNumber)
            let effectiveRG = curatedRG ?? recordGroup
            var provenance = Panel(kind: "lotFile")
            provenance.typeValue = SourceExplorerCopy.lotFileTypeValue(noteRecordGroup: recordGroup)
            if let rg = effectiveRG {
                provenance.recordGroup = rg.replacingOccurrences(of: "RG-", with: "RG ")
                provenance.recordGroupSource = "\(SourceExplorerProvenance.lotRecordGroupSource(curated: curatedRG))"
            }
            provenance.lotNumber = lotNumber
            provenance.fileIdentifier = fileIdentifier
            let fallback = client.manualSearchURL(query: "Lot \(lotNumber)", recordGroup: effectiveRG ?? "RG-59",
                                                  groups: resources.archivalIndexes.volumeSources)
            return [provenance]
                + lotCards(for: .lotFile(recordGroup: recordGroup, lotNumber: lotNumber, fileIdentifier: fileIdentifier))
                + [catalogPanel(route: "lotVariants", fallback: fallback)]
        }

        /// `naraCollectionPanel(recordGroup:series:lotFile:box:)`: the Provenance rows, the lot cards a lot cited
        /// through the National Archives gets (#1589), and the NARA Catalog section, its manual search within the
        /// record group the note gives.
        func naraCollectionPanel(recordGroup: String, series: String?, lotFile: String?, box: String?) -> [Panel] {
            var provenance = Panel(kind: "naraCollection")
            provenance.recordGroup = recordGroup
            provenance.series = series
            provenance.lotFile = lotFile
            provenance.box = box
            let fallback = client.manualSearchURL(query: [series, lotFile].compactMap { $0 }.joined(separator: " "),
                                                  recordGroup: recordGroup, groups: resources.archivalIndexes.volumeSources)
            return [provenance]
                + lotCards(for: .naraCollection(recordGroup: recordGroup, series: series, lotFile: lotFile, box: box))
                + [catalogPanel(route: lotFile != nil ? "lotVariants" : "recordGroup", fallback: fallback)]
        }

        /// `lotCardSections(for:)`: the series NARA divided the lot across, else its one bundled series, then any
        /// hand-curated outcome, by the rule both of the app's views share (`SourceExplorerProvenance.lotCards`).
        func lotCards(for parsed: ParsedSourceNote) -> [Panel] {
            let archival = resources.archivalIndexes
            let seriesFacts = resources.sourceExplorer(\.seriesFacts)
            let cards = SourceExplorerProvenance.lotCards(for: parsed, note: note, claimants: archival.claimants,
                                                          centralFiles: archival.centralFiles,
                                                          curated: resources.sourceExplorer(\.curatedLots),
                                                          seriesFacts: seriesFacts)
            var panels: [Panel] = []
            switch cards?.bundled {
            case .divided(let divided)?:
                panels.append(curatedPanel(divided))
            case .single(let entry)?:
                panels.append(bundledLotPanel(entry, centralFiles: archival.centralFiles, seriesFacts: seriesFacts))
            case nil:
                break
            }
            if let outcome = cards?.curated { panels.append(curatedPanel(outcome)) }
            return panels
        }

        /// `curatedLotSection(_:)`: a curated outcome, in the confidence grammar of the pre-1906 section.
        func curatedPanel(_ outcome: CuratedLotOutcome) -> Panel {
            var panel = Panel(kind: "curatedLot")
            func row(_ series: CuratedSeries) -> SourceExplorerAnswer.CuratedSeriesRow {
                SourceExplorerAnswer.CuratedSeriesRow(title: series.title, catalogURL: series.catalogURL,
                                                      entryNumber: series.entryNumber, dateRange: series.dateRange)
            }
            switch outcome {
            case .possible(let series, let rationale):
                panel.outcome = SourceExplorerAnswer.CuratedOutcome(kind: "possible", series: [row(series)], rationale: rationale)
            case .candidates(let series, let rationale, let creatorName, let seeAllURL):
                panel.outcome = SourceExplorerAnswer.CuratedOutcome(kind: "candidates", series: series.map(row), rationale: rationale,
                                                                    creatorName: creatorName, seeAllURL: seeAllURL?.absoluteString)
            case .referral(let referral):
                panel.outcome = SourceExplorerAnswer.CuratedOutcome(
                    kind: "referral", series: [], rationale: referral.rationale, guidance: referral.guidance,
                    seriesCount: referral.seriesCount, entryNumberRange: referral.entryNumberRange,
                    browseURL: referral.url?.absoluteString)
            }
            return panel
        }

        /// `bundledLotSection(_:)`: a lot's one bundled series, with the creator NARA names and NARA's facts about it.
        func bundledLotPanel(_ entry: LotFileEntry, centralFiles: CentralFilesIndex?, seriesFacts: SeriesFactsIndex?) -> Panel {
            var lot = SourceExplorerAnswer.BundledLot(title: entry.title, catalogURL: entry.catalogURL)
            if !entry.isSeriesLevel { lot.seriesTitle = entry.displaySeriesTitle }
            lot.creator = SeriesFactsIndex.creatorName(for: entry, centralFiles: centralFiles, seriesFacts: seriesFacts)
            if let facts = SeriesFactsIndex.facts(for: entry, centralFiles: centralFiles, seriesFacts: seriesFacts) {
                if let access = facts.accessStatus {
                    lot.accessStatus = access
                    lot.accessRestrictions = facts.accessRestrictions
                }
                if facts.isUseRestricted, let use = facts.useStatus {
                    lot.useStatus = use
                    lot.useRestrictions = facts.useRestrictions
                }
                lot.years = facts.years
                lot.extent = facts.extent
                lot.heldAt = facts.referenceUnit
                lot.findingAids = facts.findingAids.isEmpty ? nil : facts.findingAids
            }
            if let entries = entry.hmsMlrEntryNumbers, !entries.isEmpty {
                lot.entryNumbers = entries
            } else if let seriesEntries = entry.seriesHmsMlrEntryNumbers, !seriesEntries.isEmpty {
                lot.seriesEntryNumbers = seriesEntries
            }
            var panel = Panel(kind: "bundledLot")
            panel.lot = lot
            return panel
        }

        /// `naraResultSection(requiresKey:fallbackURL:)`: the NARA Catalog section. The app runs its query once it
        /// has a key; here the section names the query and offers the manual search the app offers when the
        /// query finds nothing, and PLAN's S22e runs the query.
        func catalogPanel(route: String?, fallback: URL?) -> Panel {
            var panel = Panel(kind: "naraCatalog")
            let evidence = CatalogQueryEvidence.forNote(resolution.parsed, rawNote: note).map {
                SourceExplorerAnswer.CatalogEvidence(sectionTitle: $0.sectionTitle, caveat: $0.caveat, isVerified: $0.isVerified)
            }
            panel.catalogQuery = SourceExplorerAnswer.CatalogQuery(route: route, manualSearchURL: fallback?.absoluteString,
                                                                   search: catalogSearch(), evidence: evidence)
            return panel
        }

        /// `load()`'s live query for the note, once it has a key (PLAN's S22e): a lot's variants in the record group
        /// the note names, RG 59 for none; a collection's lot the same way; a collection with no lot by its record
        /// group and series; and a library citation by its library and collection. A Subject-Numeric citation, which
        /// `load()` searches for nothing, has its own panel and none of this.
        func catalogSearch() -> NARASearch? {
            switch resolution.parsed {
            case .lotFile(let rg, let lotNumber, _):
                let rgToUse = (rg ?? "RG-59").replacingOccurrences(of: "RG-", with: "")
                return NARASearch(route: "lotVariants", lot: lotNumber, recordGroup: rgToUse)
            case .naraCollection(let rg, let series, let lot, _):
                if let lot {
                    let rgToUse = rg.replacingOccurrences(of: "RG-", with: "")
                    return NARASearch(route: "lotVariants", lot: lot, recordGroup: rgToUse)
                }
                let keywords = [series].compactMap { $0 }.joined(separator: " ")
                return NARASearch(route: "recordGroup", recordGroup: rg, keywords: keywords)
            case .presidentialLibrary(let library, let collection, _):
                return NARASearch(route: "presidentialMaterials", library: library, collection: collection)
            default:
                return nil
            }
        }

        /// `presidentialLibraryPanel(library:collection:fileIdentifier:)`: the Provenance rows, a curated finding
        /// aid, then the bundled catalogue's answer, the NARA Catalog section for a repository NARA administers,
        /// or what a repository outside its custody holds.
        func presidentialLibraryPanel(library: String, collection: String, fileIdentifier: String?) -> [Panel] {
            var provenance = Panel(kind: "presidentialLibrary")
            provenance.typeValue = SourceExplorerCopy.libraryTypeValue(repository: library)
            provenance.library = library
            provenance.libraryLabel = SourceExplorerCopy.libraryRowLabel(repository: library)
            provenance.libraryCollection = collection.isEmpty ? nil : collection
            provenance.fileIdentifier = fileIdentifier
            var panels = [provenance]
            if let curated = resources.sourceExplorer(\.curatedLibraries)?.resolution(
                repository: library, collection: collection,
                subCollection: CuratedLibraryResolutions.subCollection(inNote: note, afterCollection: collection)) {
                var panel = Panel(kind: "curatedLibrary")
                panel.title = curated.title
                panel.link = curated.findingAid.map { Link(url: $0.absoluteString) }
                panel.links = curated.catalogURL.map { [Link(url: $0.absoluteString)] }
                panel.explainer = curated.readerNote
                panels.append(panel)
            }
            let outcome = resolution.presidentialLibrary
            if outcome.isHit {
                panels.append(offlineLibraryPanel(outcome))
            } else if NARACustody.mayQueryCatalog(forRepository: library) {
                panels.append(catalogPanel(route: "presidentialMaterials", fallback: client.libraryFallbackURL(libraryName: library)))
            } else {
                var panel = Panel(kind: "outsideNARA")
                panel.library = library
                panel.guidance = ManuscriptRepositoryGuidance.guidance(forRepository: library).map { guidance in
                    SourceExplorerAnswer.Guidance(
                        name: guidance.name, formerName: guidance.formerName,
                        citedAsLabel: ManuscriptRepositoryGuidance.citedAsLabel, holdings: guidance.holdings,
                        link: guidance.url.map { Link(url: $0.absoluteString, label: ManuscriptRepositoryGuidance.linkLabel(guidance)) })
                }
                panels.append(panel)
            }
            return panels
        }

        /// `offlineLibrarySection(_:)`: the bundled catalogue's collection and series, in the kit's words.
        func offlineLibraryPanel(_ outcome: PresidentialLibraryOutcome) -> Panel {
            func series(_ series: PresidentialLibraryIndex.Series, label: String?) -> SourceExplorerAnswer.Record {
                SourceExplorerAnswer.Record(label: label, title: series.title, dates: series.inclusiveDates,
                                            catalogURL: series.catalogURL?.absoluteString)
            }
            var panel = Panel(kind: "offlineLibrary")
            panel.libraryOutcome = SourceExplorerAnswer.LibraryOutcome(
                sectionTitle: outcome.sectionTitle,
                collection: outcome.verifiedCollection.map {
                    SourceExplorerAnswer.Record(label: outcome.collectionRowLabel, title: $0.title, dates: nil,
                                                catalogURL: $0.catalogURL?.absoluteString)
                },
                resolvedSeries: outcome.resolvedSeries.map { series($0, label: outcome.seriesRowLabel) },
                caveat: outcome.caveat,
                candidates: (outcome.candidateSeries ?? []).map { series($0, label: nil) },
                provenanceNote: outcome.provenanceNote)
            return panel
        }

        /// `namedFileSeriesPanel(seriesName:fileIdentifier:)`: the Provenance rows, with the kit's explainer and
        /// NARA's State Department records page when nothing curated answers; the curated outcome; and where the
        /// volume's own Sources section or the name says the series is held.
        func namedFileSeriesPanel(seriesName: String, fileIdentifier: String?) -> [Panel] {
            let curatedLots = resources.sourceExplorer(\.curatedLots)
            let curated = curatedLots?.record(forSeriesName: seriesName)
            var provenance = Panel(kind: "namedFileSeries")
            provenance.seriesName = seriesName
            provenance.recordGroup = curatedLots?.recordGroup(forSeriesName: seriesName)?.replacingOccurrences(of: "RG-", with: "RG ")
            provenance.fileIdentifier = fileIdentifier
            if curated == nil {
                provenance.explainer = NamedFileSeriesRouting.explainer(seriesName: seriesName)
                if NamedFileSeriesRouting.offersStateRecordsLink(seriesName: seriesName) {
                    provenance.link = Link(url: NARACatalogClient.stateDepartmentRecordsURL.absoluteString,
                                           label: NARACatalogClient.stateDepartmentRecordsLabel)
                }
            }
            var panels = [provenance]
            if let outcome = curatedLots?.outcome(forSeriesName: seriesName) { panels.append(curatedPanel(outcome)) }
            if let routing = NamedFileSeriesRouting.routing(forSeriesName: seriesName) {
                var panel = Panel(kind: "namedSeriesRouting")
                panel.title = NamedFileSeriesRouting.sectionTitle
                panel.notes = [NamedFileSeriesRouting.label(routing), NamedFileSeriesRouting.title(routing)]
                panel.link = NamedFileSeriesRouting.url(routing).map {
                    Link(url: $0.absoluteString, label: NamedFileSeriesRouting.linkLabel(routing))
                }
                panel.rationale = routing.evidence
                panels.append(panel)
            }
            return panels
        }

        // MARK: The other sections

        /// `countrySeriesSection`: the homes the pre-1906 section found, with the line that says the document's own rolls
        /// were matched to the editors' date, which the view prints under its opening line, and the serial to look for on
        /// the images.
        func countrySeries(_ homes: [CentralFilesResolution], serialLabel: CentralFilesSerialLabel,
                           serial: String?) -> SourceExplorerAnswer.CountrySeries {
            let showsPartLabels = homes.contains { $0.part.isEnclosure }
            return SourceExplorerAnswer.CountrySeries(
                rollsNote: resolution.documentRollsNote,
                serial: serial.map { SourceExplorerAnswer.CountrySeries.Serial(title: serialLabel.title(serial: $0), caption: serialLabel.caption) },
                enclosureNote: showsPartLabels ? CentralFilesDocumentPart.enclosureNote : nil,
                homes: homes.map { home in
                    let classification = home.classification
                    return SourceExplorerAnswer.CountrySeries.Home(
                        category: classification.category.displayName,
                        confidence: classification.confidence.label,
                        confidenceLevel: classification.confidence == .high ? "high" : "medium",
                        chiefOfMission: home.chiefOfMission != nil,
                        part: showsPartLabels ? home.part.displayName : nil,
                        rationale: classification.rationale,
                        rolls: home.rolls.map { SourceExplorerAnswer.Record(title: $0.title, catalogURL: $0.catalogURL) })
                })
        }

        /// `noSourceNoteSection`: why the pre-1906 section found no roll, and where the Department filed a document of the
        /// year (`predictedSeriesNote`).
        func noSourceNote(_ outcome: CountrySeriesOutcome) -> SourceExplorerAnswer.NoSourceNote {
            var section = SourceExplorerAnswer.NoSourceNote(state: "noMatch")
            switch outcome {
            case .notChecked(let reason):
                section.state = "notChecked"
                section.reason = "\(reason)"
                section.message = reason.message
            case .notApplicable:
                section.state = "notApplicable"
                section.message = CountrySeriesOutcome.notApplicableMessage
            case .noMatch, .loading, .resolved:
                break
            }
            section.likelyFiling = SourceExplorerCopy.likelyFiling(year: year)
            return section
        }

        /// `relatedDocumentsSection`: the documents from the same archival source, the line above them, how many more
        /// there are, and why there are none (`relatedEmptyMessage`).
        func neighbours(_ lookup: SourceExplorerResolution.RelatedDocumentsLookup) -> SourceExplorerAnswer.Neighbours {
            let parsed = resolution.parsed
            let documents = lookup.documents.map { document in
                let row = DocumentHeaderDisplay.numberedRow(header: document.header, number: document.documentNumber)
                return SourceExplorerAnswer.Neighbour(volumeId: document.volumeId, documentId: document.documentId,
                                                      number: row.number, title: row.title.isEmpty ? document.documentId : row.title,
                                                      dateline: document.dateline)
            }
            var section = SourceExplorerAnswer.Neighbours(
                documents: documents, totalCount: lookup.totalCount,
                matchKey: SourceExplorerPanels.relatedMatchKey(for: parsed, note: note))
            if !documents.isEmpty {
                section.basis = SourceExplorerPanels.archivalNeighborBasis(
                    for: parsed, note: note, documentYear: year, documentDay: resolution.documentDay)
                if lookup.totalCount > documents.count {
                    section.notShown = SourceExplorerCopy.neighborsNotShown(lookup.totalCount - documents.count)
                }
            } else if lookup.didFail {
                section.emptyState = "failed"
            } else {
                let state = SourceExplorerPanels.relatedEmptyState(for: parsed, note: note)
                section.emptyState = "\(state)"
                section.emptyMessage = ArchivalNeighborsWords.server(SourceExplorerCopy.noNeighbors(state))
            }
            return section
        }

        // MARK: Check 8

        /// The resolutions the export generator records for the note, each through the kit: the lot the central files
        /// resolve with their guards and no other index, the Numerical File's rolls for every central file's number in a
        /// document of 1906 to 1910, and the authority's record.
        func offline(_ parsed: ParsedSourceNote) -> SourceExplorerAnswer.Offline {
            var offline = SourceExplorerAnswer.Offline()
            if let lot = SourceExplorerRoutes.rawLot(of: parsed) {
                offline.lotBundle = ArchivalResolver.documentResolution(
                    lotFile: lot, centralFiles: resources.archivalIndexes.centralFiles, volumeSources: nil, claimants: nil)
                    .map(Self.resolution)
            }
            // The export's own window (`SourceExplorerExportRunner.exportRecord`), and not the section's: it records a
            // decimal file's number of 1910 as a gap, where the section shows nothing.
            if case .centralFiles(_, let fileIdentifier?) = parsed, let year, (1906...1910).contains(year) {
                let rolls = numericalFileRolls(fileIdentifier)
                if rolls.isEmpty {
                    offline.numericalFileCoverageGap = true
                } else {
                    offline.numericalFileRolls = rolls.map {
                        SourceExplorerAnswer.Resolution(naId: $0.naId, catalogURL: $0.catalogURL, title: $0.title)
                    }
                }
            }
            offline.collectionAuthority = resolution.authorityRecord.map {
                SourceExplorerAnswer.AuthorityRecord(id: $0.id, name: $0.name, naId: $0.naId, catalogURL: $0.catalogURL)
            }
            return offline
        }

        // MARK: Rows

        static func scan(_ scan: DigitizedScanPresentation) -> SourceExplorerAnswer.Scan {
            SourceExplorerAnswer.Scan(
                title: scan.title, objectCount: scan.objectCount,
                imageCountLabel: scan.objectCount > 0 ? scan.imageCountLabel : nil,
                pdf: scan.pdfURL.flatMap { url in scan.pdfLabel.map { Link(url: url.absoluteString, label: $0) } },
                catalogURL: scan.catalogURL?.absoluteString, candidate: false)
        }

        static func record(_ record: ParisPeaceRecords.CatalogRecord, label: String?) -> SourceExplorerAnswer.Record {
            SourceExplorerAnswer.Record(label: label, title: record.title, dates: record.inclusiveDates,
                                        catalogURL: record.catalogURL?.absoluteString)
        }

        static func resolution(_ resolution: ArchivalResolution) -> SourceExplorerAnswer.Resolution {
            SourceExplorerAnswer.Resolution(
                naId: resolution.naId, catalogURL: resolution.catalogURL, title: resolution.title,
                recordGroup: resolution.recordGroup, matchType: resolution.matchType,
                hmsMlrEntryNumbers: resolution.hmsMlrEntryNumbers, levelOfDescription: resolution.levelOfDescription,
                seriesNaId: resolution.seriesNaId, seriesTitle: resolution.seriesTitle,
                seriesHmsMlrEntryNumbers: resolution.seriesHmsMlrEntryNumbers)
        }
    }
}
