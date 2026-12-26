// A collection's live preview and its exports (PLAN's S18e), each the kit's: the collection resolved by
// its assembly (`CollectionContentAssembly`) over this server's data source (CollectionContent.swift),
// then rendered by its renderers, as the app's preview and export sheet resolve and render one.
// - The preview, `GET /api/v1/me/collections/{id}/preview`, is the HTML export's page,
//   `CollectionItemHTMLRenderer.pageHTML`, resolved for the preview, which downloads and generates
//   nothing: the first 20 documents, with every apparatus block, until Render All asks for all; a
//   document of a volume the server's folder lacks as its citation card; a summary not stored as its
//   placeholder. It is a page of its own, for the editor's sandboxed frame, which loads nothing from
//   elsewhere and runs one script, the server's, which follows its links as the app's preview follows
//   them (PLAN's S33g, CollectionPreviewLinks.swift).
// - The exports, `POST /api/v1/me/collections/{id}/export`: HTML, the page `HTMLCollectionExporter`
//   writes; Word, `DocxCollectionExporter.documentData`; BibTeX and RIS, `BibTeXCollectionExporter.bibTeX`
//   and `ZoteroCollectionExporter.ris`, the bytes each exporter writes to its file, named as it names
//   it, which the browser saves. Each is kept in the history as the app's `ExportHistoryRecorder`
//   keeps it, while Log Research Sessions is on. No word cloud is drawn, since its drawing is the
//   app's (SwiftUI). From PLAN's S18f, `.fruscollection` too, the file the kit's
//   `NativeCollectionSerializer` writes of the collection's source, which resolves nothing
//   (CollectionFiles.swift). From PLAN's S25a, PDF, while the server has a PDF service
//   (`FRUS_PDF_URL`): the HTML export's page, printed by the service's Chromium with its print CSS
//   (PDFService.swift), named as the app's `PDFCollectionExporter` names its file. From PLAN's S33e, on the
//   paper the browser keeps, Letter or A4, which the export's request names, as the app's sheet passes the
//   device's, and which the Word file is laid out on too; tagged, outlined, titled and numbered as the app's.
// - What each export prints, `GET /api/v1/me/collections/{id}/export-sentences`, which the export sheet says for the
//   format chosen: the kit's `CollectionExportSentence` over a `CollectionExportTally` of the documents, counted from the
//   collection and the research alone (FRUS-Explorer#2273, PLAN's S38a), with what this server lacks for it, in the words
//   its export would stop with.
// - The quotation check, `GET /api/v1/me/collections/{id}/excerpt-check`, which the export sheet runs
//   as it opens and which warns without blocking: the kit's `ExcerptVerifier` over the served index's
//   body texts, a document an update removed told apart by its revision, and the report's sentence.
// A smart collection's documents are its saved search's results (PLAN's S18f), run before the resolve
// (`CollectionSmartSearch`): the preview caps them before any is parsed, as the app's does, and
// `GET /api/v1/me/collections/{id}/results` counts them for its bar; an export resolves them all.
//
// App code mirrored here, held to its source by CollectionExportParityTests:
// - `CollectionPreviewView`: its cap, `capEntries(_:cap:)`, `previewOptions()` and the volumes it
//   names as not downloaded, here those the server's folder of volumes lacks, none for a smart
//   collection, whose results it caps before they are resolved;
// - `ExportFormat`: the six formats' raw values, suffixes, `printsOnPaper`, `exportOptions(for:paperSize:)`,
//   `sentencePrints` and `printsSummaries`;
// - `CollectionContentResolver.exportTally(collection:entries:allNotes:)`, what an export prints, counted, and
//   `CollectionExportSentence.deviceLacks(_:format:availability:)`, what stops it;
// - `CollectionExportMetadata.forExport(of:activeProject:modelContext:)`, with its method appendix
//   (`ResearchDataExporter.collectionMethodAppendixLines`);
// - `ProseRichText.exportRTF` read by `CollectionProse.paragraphs(fromRTF:)`, through the web's codec;
// - `ExportSheetView`'s `verifyExcerpts()`, `exportZoteroRIS()`, `runNativeExport()` and
//   `recordExport`, with `ExportHistoryRecorder.record`; its Export, disabled for a collection with no
//   entry that is not smart.

import FRUSCoreKit
import FRUSLightCore
import FRUSRichText
import Foundation
import Hummingbird

/// What the export sheet's check of a collection's quotations says, as the kit's
/// `ExcerptVerificationReport` reports it.
public struct ExcerptCheck: Codable, Equatable, Sendable, ResponseEncodable {
    /// The sentence the sheet shows above its Export button, or nil when there is nothing to say,
    /// as for a collection with no excerpt.
    public var summary: String?
    /// Whether a quotation was not found in the document it names, which the sheet shows in orange.
    public var hasFailures: Bool
    /// How many were found in their documents.
    public var verified: Int
    /// Those not found in the document they name.
    public var notFound: [ExcerptQuotation]
    /// Those of a document the served index does not hold, which could not be checked.
    public var notIndexed: [ExcerptQuotation]
    /// Those of a document an update removed from its volume.
    public var vanished: [ExcerptQuotation]
    /// Those too short, or too elided, to check.
    public var inconclusive: [ExcerptQuotation]
}

/// One quotation the check names.
public struct ExcerptQuotation: Codable, Equatable, Sendable {
    public var volumeId: String
    public var documentId: String
    public var text: String
}

/// The formats a collection exports to here, the app's `ExportFormat` cases, PDF while the server has a
/// PDF service (PLAN's S25a).
enum CollectionExportFormat: String, CaseIterable, Sendable {
    case pdf, html, docx, bibtex, zoteroJSON, fruscollection

    /// The end of the file's name, as each exporter names its file (`CollectionExportNaming.fileName`),
    /// and the native file `writeTemporaryFile(_:)` names.
    var suffix: String {
        switch self {
        case .pdf: ".pdf"
        case .html: ".html"
        case .docx: ".docx"
        case .bibtex: ".bib"
        case .zoteroJSON: "-zotero.ris"
        case .fruscollection: "." + NativeCollectionSerializer.fileExtension
        }
    }

    /// The native file's is JSON's, which the app's `UTType.fruscollection` conforms to.
    var mediaType: String {
        switch self {
        case .pdf: "application/pdf"
        case .html: "text/html; charset=utf-8"
        case .docx: "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        case .bibtex: "application/x-bibtex; charset=utf-8"
        case .zoteroJSON: "application/x-research-info-systems; charset=utf-8"
        case .fruscollection: "application/json; charset=utf-8"
        }
    }

    /// `ExportFormat.printsFigureImages`: PDF, HTML and Word print a figure's image.
    var printsFigureImages: Bool { self == .pdf || self == .html || self == .docx }

    /// `ExportFormat.drawsWordCloud`: PDF, HTML and Word draw the word cloud when the collection asks.
    var drawsWordCloud: Bool { self == .pdf || self == .html || self == .docx }

    /// `ExportFormat.sentencePrints` (L35): what an export prints of the collection's documents, which decides how the
    /// sheet's sentence reads: BibTeX and RIS print citations, and the collection file the collection itself.
    var sentencePrints: CollectionExportSentence.Prints {
        switch self {
        case .fruscollection: .collectionFile
        case .bibtex, .zoteroJSON: .citations
        case .pdf, .html, .docx: .renderedText
        }
    }

    /// `ExportFormat.printsSummaries` (L35): PDF, HTML and Word print a document at Summary only as its summary, so they
    /// alone need one stored.
    var printsSummaries: Bool { self == .pdf || self == .html || self == .docx }

    /// `ExportFormat.printsOnPaper` (L48): the PDF and the Word file are laid out on paper, Letter or A4; a web page is
    /// printed on the paper its browser's print dialog chooses, and the other three print no pages.
    var printsOnPaper: Bool { self == .pdf || self == .docx }

    /// The formats this server exports: PDF only while it has a PDF service, whether or not it answers now.
    static func offered(pdf: PDFService?) -> [CollectionExportFormat] {
        allCases.filter { $0 != .pdf || pdf != nil }
    }

    /// `ExportFormat.exportOptions(for:paperSize:)`: the collection's composition, the word cloud asked of a
    /// format that draws one, and the paper (L48), the browser's where the app's is the device's, only for a
    /// format laid out on it; none, by default, so that each format prints as 1.0 did.
    func exportOptions(for collection: CollectionExport, paperSize: CollectionPaperSize? = nil) -> CollectionExportOptions {
        var options = CollectionExportOptions(composing: collection)
        options.includeWordCloud = options.includeWordCloud && drawsWordCloud
        options.paperSize = printsOnPaper ? paperSize : nil
        return options
    }
}

enum CollectionExportRoutes {
    /// `CollectionPreviewView.initialDocumentCap`: the documents the preview resolves before Render All.
    static let initialDocumentCap = 20
    /// The locale the app writes an export's dates in on the owner's devices: the Word cover's and the
    /// colophon's long date, and the Chronology's.
    static let locale = Locale(identifier: "en_US")

    struct Export: Decodable {
        let format: String
        let timeZone: String?
        /// The native file's "Include my research notes", off unless asked, as the app's sheet has it.
        let includeNotes: Bool?
        /// The paper the browser keeps (PLAN's S33e), `letter` or `a4`, the kit's `CollectionPaperSize`, which the
        /// app's sheet passes from the device for every format and a format not laid out on paper sets aside; none
        /// until the browser chooses, where the PDF prints on Letter and the Word file names no size.
        let paperSize: String?
    }

    /// A smart collection's results, which the preview's bar counts.
    struct Results: Codable, Equatable, Sendable, ResponseEncodable {
        var total: Int
        var items: [CollectionExportRoutes.Result]
    }

    struct Result: Codable, Equatable, Sendable {
        var volumeId: String
        var documentId: String
    }

    /// What each export of a collection prints, which the export sheet says for the format chosen.
    struct Sentences: Codable, Equatable, Sendable, ResponseEncodable {
        /// One for each format the collection exports to, in the grid's order: PDF among them whether or not a PDF service
        /// answers, and `.fruscollection` for all but a smart collection, whose documents no file carries.
        var formats: [Sentence]
    }

    struct Sentence: Codable, Equatable, Sendable {
        /// The format's raw value, as an export's request names it.
        var format: String
        /// What the export prints: "The full text of 6 documents, with your notes."
        var sentence: String
        /// What this server lacks for it, in the words the export would stop with, or nil when nothing stops it.
        var lacks: String?
    }

    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources,
                    reader: ReaderService, provider: ServedIndexProvider) {
        let store = services.store
        let now = services.now
        let parses = CollectionDocumentParses(reader: reader, resources: resources)
        // The server's PDF service, which its state holds (PLAN's S25a).
        let pdf = provider.state.pdf
        let figures = ServedFigureImages(volumesDirectory: reader.volumesDirectory, resources: resources)

        // The live preview, as the app's pane renders it, for the editor's frame: a problem is a page
        // too, the app's Preview Unavailable over what went wrong, since the frame shows what comes.
        me.get("collections/:collectionId/preview") { request, context -> Response in
            do {
                let query = try FormQuery(request.uri.query)
                try query.refuseUnknown(["renderAll", "timeZone"])
                let access = try context.requireAccess()
                let renderAll = try query.bool("renderAll") ?? false
                let timeZone = try zone(try query.single("timeZone"), field: "timeZone")
                let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"),
                                                                       of: access.space, in: store)
                let time = now()
                let research = try await CollectionResearch.read(for: access, in: store)
                let metadata = try await metadata(of: collection, research: research, for: access, in: store,
                                                  resources: resources, at: time, timeZone: timeZone)
                // None while no index is installed; one being installed is a 503, as for a search.
                let served = try await provider.servedIfReady()
                try await warm(collection, resources: resources)
                let items: [CollectionExportItem]
                let missing: Set<String>
                if collection.savedSearchId != nil {
                    // The smart path: the results first, an FTS5 query, capped before any is parsed, the whole set
                    // the membership the apparatus counts; no volume named as missing, as the app names none.
                    items = try await context.whileClientConnected {
                        let refs = try await smartRefs(of: collection, for: access.space, in: store, provider: provider)
                        let shown = renderAll || refs.count <= initialDocumentCap ? refs : Array(refs.prefix(initialDocumentCap))
                        return try await resolve(collection, smartRefs: shown, fullRefs: refs, research: research, served: served,
                                                 resources: resources, parses: parses, purpose: .preview)
                    }
                    missing = []
                } else {
                    let entries = renderAll ? collection.entries : capped(collection.entries, cap: initialDocumentCap)
                    items = try await context.whileClientConnected {
                        try await resolve(collection, entries: entries, research: research, served: served, resources: resources,
                                          parses: parses, purpose: .preview)
                    }
                    missing = volumesNotHeld(collection.entries, resources: resources, in: reader.volumesDirectory)
                }
                let page = try await Blocking.run {
                    var renderer = CollectionItemHTMLRenderer(options: previewOptions(collection))
                    renderer.figureImages = figures
                    renderer.citationOnlyVolumeIds = missing
                    renderer.showsSummaryPlaceholders = true
                    renderer.place = .server
                    return renderer.pageHTML(metadata: metadata, items: items)
                }
                // The page's links followed as the app's preview follows them, by the server's script (PLAN's S33g).
                return Response(status: .ok, headers: previewHeaders,
                                body: .init(byteBuffer: ByteBuffer(string: CollectionPreviewLinks.page(page))))
            } catch let problem as APIProblem {
                return Response(status: problem.status, headers: previewHeaders,
                                body: .init(byteBuffer: ByteBuffer(string: unavailablePage(problem.detail))))
            } catch is CancellationError {
                throw CancellationError()
            } catch let closed as ClientClosedConnection {
                throw closed
            } catch {
                context.logger.error("A collection's preview could not be built: \(error)")
                return Response(status: .internalServerError, headers: previewHeaders,
                                body: .init(byteBuffer: ByteBuffer(string: unavailablePage("The server could not build the preview."))))
            }
        }

        // Export {Format}: the file the app's sheet writes for the format chosen, which the browser
        // saves, kept in the history.
        me.post("collections/:collectionId/export") { request, context -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Export.self, from: request, fields: ["format", "timeZone", "includeNotes", "paperSize"])
            let offered = CollectionExportFormat.offered(pdf: pdf)
            guard let format = CollectionExportFormat(rawValue: body.format), offered.contains(format) else {
                let names = offered.map(\.rawValue).joined(separator: ", ")
                throw CollectionRoutes.invalidField("format", "\(body.format) is not a format this server exports: \(names).")
            }
            if body.includeNotes != nil, format != .fruscollection {
                throw CollectionRoutes.invalidField("includeNotes", "only a .fruscollection file carries research notes.")
            }
            let timeZone = try zone(body.timeZone, field: "timeZone")
            let paperSize = try paper(body.paperSize)
            let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            // The sheet's Export is disabled for a collection with no entry that is not smart, as its button is.
            guard !collection.entries.isEmpty || collection.savedSearchId != nil else {
                throw APIProblem(.conflict, code: "COLLECTION_EMPTY", detail: "This collection has nothing in it to export yet.")
            }
            // A PDF only while the service answers, asked before the collection is resolved for it.
            if format == .pdf, await pdf?.isAvailable() != true { throw PDFRoutes.unavailable }
            let file: (data: Data, documents: Int, name: String)
            if format == .fruscollection {
                // `runNativeExport()`: the collection's source, which resolves nothing and needs no index.
                file = try await CollectionFileRoutes.nativeFile(collection, includeNotes: body.includeNotes ?? false,
                                                                 for: access.space, in: store)
                try await recordKept(format, documents: file.documents, of: collection, for: access, in: store, at: now(), context: context)
                return download(file.data, named: file.name, as: format)
            }
            let time = now()
            let research = try await CollectionResearch.read(for: access, in: store)
            let served = try await provider.servedIfReady()
            try await warm(collection, resources: resources)
            let options = format.exportOptions(for: collection, paperSize: paperSize)
            if format == .zoteroJSON {
                // `exportZoteroRIS()`: the documents alone, no summary phase, and metadata of the name and
                // note, which names the file; none to send is the sheet's refusal.
                let documents = try await context.whileClientConnected {
                    let refs = collection.savedSearchId == nil ? nil
                        : try await smartRefs(of: collection, for: access.space, in: store, provider: provider)
                    return try await resolveDocuments(collection, smartRefs: refs, research: research, served: served, resources: resources,
                                                      parses: parses)
                }
                guard !documents.isEmpty else {
                    throw APIProblem(.conflict, code: "NOTHING_TO_EXPORT", detail: "This collection has no documents to send.")
                }
                let metadata = CollectionExportMetadata(name: collection.name, note: collection.note)
                let text = ZoteroCollectionExporter().ris(for: documents.map { .document($0) }, options: options)
                file = (Data(text.utf8), documents.count, CollectionExportNaming.fileName(savedName: metadata.name, suffix: format.suffix))
            } else {
                let metadata = try await metadata(of: collection, research: research, for: access, in: store,
                                                  resources: resources, at: time, timeZone: timeZone)
                file = try await context.whileClientConnected {
                    let refs = collection.savedSearchId == nil ? nil
                        : try await smartRefs(of: collection, for: access.space, in: store, provider: provider)
                    // `runRenderedExport()`: BibTeX prints each document's citation and notes and nothing of its body, so
                    // it resolves the documents alone, as RIS does, and asks for no summary (FRUS-Explorer#2049, L35).
                    let items: [CollectionExportItem] = format == .bibtex
                        ? try await resolveDocuments(collection, smartRefs: refs, research: research, served: served,
                                                     resources: resources, parses: parses).map(CollectionExportItem.document)
                        : try await resolve(collection, entries: collection.entries, smartRefs: refs, research: research,
                                            served: served, resources: resources, parses: parses, purpose: .export,
                                            printsFigureImages: format.printsFigureImages)
                    let page = try await Blocking.run { rendered(items, metadata: metadata, format: format, options: options, figures: figures) }
                    let data = format == .pdf
                        ? try await printed(page, by: pdf, on: PDFService.CollectionPage(paper: options.paperSize, savedName: collection.name),
                                            context: context)
                        : page
                    return (data, items.documents.count, CollectionExportNaming.fileName(savedName: metadata.name, suffix: format.suffix))
                }
            }
            try await recordKept(format, documents: file.documents, of: collection, for: access, in: store, at: now(), context: context)
            return download(file.data, named: file.name, as: format)
        }

        // A smart collection's results, counted for the preview's bar, "Showing first 20 of N documents",
        // as the app's preview counts the results it fetched.
        me.get("collections/:collectionId/results") { request, context -> Results in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            guard collection.savedSearchId != nil else {
                throw APIProblem(.conflict, code: "COLLECTION_NOT_SMART",
                                 detail: "This collection is not linked to a saved search, so it has no results to count.")
            }
            let refs = try await context.whileClientConnected {
                try await smartRefs(of: collection, for: access.space, in: store, provider: provider)
            }
            return Results(total: refs.count, items: refs.map { Result(volumeId: $0.volumeId, documentId: $0.documentId) })
        }

        // What each export prints, and what this server lacks for it, which the sheet says for the format chosen, as the
        // app's says it (`countWhatWillPrint()`): counted from the collection and the space's research, so that no volume is
        // parsed to say it.
        me.get("collections/:collectionId/export-sentences") { request, context -> Sentences in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            let research = try await CollectionResearch.read(for: access, in: store)
            return try await context.whileClientConnected {
                let refs = collection.savedSearchId == nil ? nil
                    : try await smartRefs(of: collection, for: access.space, in: store, provider: provider)
                return try await sentences(for: collection, smartRefs: refs, research: research, resources: resources, parses: parses)
            }
        }

        // The quotation check the export sheet runs as it opens (`verifyExcerpts()`), which never blocks.
        me.get("collections/:collectionId/excerpt-check") { request, context -> ExcerptCheck in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            return try await excerptCheck(collection.entries, provider: provider)
        }
    }

    // MARK: - Resolving

    /// The collection's items, as the app's resolver gives them to the preview or the export sheet: its
    /// entries as their values, a prose block's paragraphs decoded, the introduction leading, with this
    /// user's research and the library as the data source; for a smart collection, its results, run
    /// before (`smartRefs`), in the entries' place.
    @MainActor
    static func resolve(_ collection: CollectionExport, entries: [CollectionEntryExport], smartRefs: [SmartCollectionDocumentRef]? = nil,
                        research: CollectionResearch, served: ServedIndex?, resources: ServerResources, parses: CollectionDocumentParses,
                        purpose: CollectionContentAssembly.Purpose, printsFigureImages: Bool = false) async throws -> [CollectionExportItem] {
        let entries = entries.map(entry)
        do {
            return try await assembly(collection, reading: smartRefs.map { $0.map(CollectionContentAssembly.Entry.init) } ?? entries,
                                      smartRefs: smartRefs, research: research, served: served, resources: resources, parses: parses)
                .resolve(entries: entries, introduction: introduction(of: collection), purpose: purpose,
                         printsFigureImages: printsFigureImages)
        } catch {
            throw refusal(error)
        }
    }

    /// The preview's smart path, `resolve(smartRefs:introduction:purpose:fullRefs:)`: the results shown,
    /// with every result the membership the apparatus counts.
    @MainActor
    static func resolve(_ collection: CollectionExport, smartRefs: [SmartCollectionDocumentRef], fullRefs: [SmartCollectionDocumentRef],
                        research: CollectionResearch, served: ServedIndex?, resources: ServerResources, parses: CollectionDocumentParses,
                        purpose: CollectionContentAssembly.Purpose) async throws -> [CollectionExportItem] {
        do {
            return try await assembly(collection, reading: smartRefs.map(CollectionContentAssembly.Entry.init), smartRefs: fullRefs,
                                      research: research, served: served, resources: resources, parses: parses)
                .resolve(smartRefs: smartRefs, introduction: introduction(of: collection), purpose: purpose, fullRefs: fullRefs)
        } catch {
            throw refusal(error)
        }
    }

    /// The collection's documents alone, for RIS, as `resolveDocuments(collection:entries:allNotes:purpose:)`.
    @MainActor
    static func resolveDocuments(_ collection: CollectionExport, smartRefs: [SmartCollectionDocumentRef]? = nil, research: CollectionResearch,
                                 served: ServedIndex?, resources: ServerResources,
                                 parses: CollectionDocumentParses) async throws -> [CollectionExportDocument] {
        let entries = collection.entries.map(entry)
        do {
            return try await assembly(collection, reading: smartRefs.map { $0.map(CollectionContentAssembly.Entry.init) } ?? entries,
                                      smartRefs: smartRefs, research: research, served: served, resources: resources, parses: parses)
                .resolveDocuments(entries: entries, purpose: .export)
        } catch {
            throw refusal(error)
        }
    }

    /// What each export of `collection` prints, in the kit's sentence, counted as the app's sheet counts it
    /// (`CollectionContentResolver.exportTally`): its documents, with the headings whose section defaults reach them, or a
    /// smart collection's results (`smartRefs`), resolved for the preview over the research alone.
    ///
    /// A server draws no word cloud, so no sentence promises one, and the sheet says so under it. The app's sheet says too
    /// what its device lacks (`deviceLacks`), that writing a summary no one has stored takes Apple Intelligence; this
    /// server writes none, so what it lacks is said in the words its export would stop with.
    @MainActor
    static func sentences(for collection: CollectionExport, smartRefs: [SmartCollectionDocumentRef]? = nil, research: CollectionResearch,
                          resources: ServerResources, parses: CollectionDocumentParses) async throws -> Sentences {
        var counted = collection
        counted.entries = smartRefs == nil ? collection.entries.filter { $0.entryKind == .document || $0.entryKind == .heading } : []
        let entries = counted.entries.map(entry)
        let assembly = assembly(counted, reading: entries, smartRefs: smartRefs, research: research, served: nil,
                                resources: resources, parses: parses, readsText: false)
        do {
            let items = try await assembly.resolve(entries: entries, introduction: nil, purpose: .preview)
            let tally = CollectionExportTally(documents: items.documents, options: CollectionExportOptions(composing: counted))
            let lacks = tally.summariesToWrite == 0 ? nil : try await summariesLacked(for: items, by: assembly)
            let formats = CollectionExportFormat.allCases.filter { $0 != .fruscollection || smartRefs == nil }
            return Sentences(formats: formats.map { format in
                Sentence(format: format.rawValue,
                         sentence: CollectionExportSentence.text(for: tally, prints: format.sentencePrints, drawsWordCloud: false,
                                                                 locale: locale),
                         lacks: format.printsSummaries ? lacks : nil)
            })
        } catch {
            throw refusal(error)
        }
    }

    /// What an export that prints summaries stops with, for `items` as the count resolved them: no prompt chosen, or the
    /// documents with no summary stored under theirs, named. Nil when it would not stop.
    @MainActor
    private static func summariesLacked(for items: [CollectionExportItem], by assembly: CollectionContentAssembly) async throws -> String? {
        do {
            _ = try await assembly.applySummaryPhase(to: items, purpose: .export)
            return nil
        } catch {
            guard let problem = refusal(error) as? APIProblem else { throw error }
            return problem.detail
        }
    }

    /// A smart collection's results (`CollectionSmartSearch`), its refusals as the sheet shows them.
    static func smartRefs(of collection: CollectionExport, for space: SpaceID, in store: any UserDataStore,
                          provider: ServedIndexProvider) async throws -> [SmartCollectionDocumentRef] {
        do {
            return try await CollectionSmartSearch.refs(of: collection, for: space, in: store, provider: provider)
        } catch {
            throw refusal(error)
        }
    }

    /// The kit's refusal of an export as the sheet shows it, in the app's words: no summary prompt for
    /// Summary only, or one its store does not hold; a smart collection's saved search gone, one left with
    /// nothing by a tag that was deleted, or no index open to run it, in the kit's sentences; a summary only
    /// an export would write, as on a device without Apple Intelligence; and, the web's own, the documents at
    /// Summary only with none stored, named, with the app's reason. Any other error is as it was.
    static func refusal(_ error: any Error) -> any Error {
        switch error {
        case let error as SummariesNotStored:
            return APIProblem(.conflict, code: "SUMMARY_NOT_STORED", detail: error.detail)
        case let error as CollectionResolveError:
            let detail = error.errorDescription ?? "\(error)"
            switch error {
            case .summaryPromptMissing: return APIProblem(.conflict, code: "SUMMARY_PROMPT_MISSING", detail: detail)
            case .summaryPromptsNotFound: return APIProblem(.conflict, code: "SUMMARY_PROMPT_NOT_FOUND", detail: detail)
            case .savedSearchMissing: return APIProblem(.conflict, code: "SAVED_SEARCH_MISSING", detail: detail)
            case .savedSearchTagDeleted: return APIProblem(.conflict, code: "SAVED_SEARCH_TAG_DELETED", detail: detail)
            case .searchServiceUnavailable: return APIProblem(.serviceUnavailable, code: "SEARCH_NOT_READY", detail: detail)
            }
        case let error as ExportError:
            return APIProblem(.conflict, code: "EXPORT_NOT_RENDERED", detail: error.errorDescription ?? "\(error)")
        default:
            return error
        }
    }

    /// The assembly over this server's data source, its batch reading the documents of `reading` a volume
    /// at a time, and a smart collection's results its saved search's; `readsText` false for the sheet's count.
    @MainActor
    private static func assembly(_ collection: CollectionExport, reading: [CollectionContentAssembly.Entry],
                                 smartRefs: [SmartCollectionDocumentRef]?, research: CollectionResearch, served: ServedIndex?,
                                 resources: ServerResources, parses: CollectionDocumentParses,
                                 readsText: Bool = true) -> CollectionContentAssembly {
        var source = CollectionContentSource(research: research, served: served, resources: resources, parses: parses,
                                             batch: CollectionDocumentBatch(reading))
        source.smartRefs = smartRefs
        source.readsText = readsText
        return CollectionContentAssembly(collection: collection, notes: research.notes, source: source, locale: locale)
    }

    /// What a collection's blocks read of the app's data files, decoded before it is resolved, off the main actor the
    /// assembly runs on, which would otherwise decode each there the first time: the archival indexes a Sources &
    /// Archives block links a lot through, with the label tables and the scans (L54); the editors' annotations, for the
    /// line of coverage a block that fills from them prints (L50); and the administrations' terms, which head a
    /// Chronology's documents (L54), with the days the presidency changed (L168).
    static func warm(_ collection: CollectionExport, resources: ServerResources) async throws {
        let types = Set(collection.entries.compactMap { entry in
            entry.entryKind == .generated ? entry.generatedBlockType.flatMap(CollectionGeneratedBlockType.init(rawValue:)) : nil
        })
        guard !types.isEmpty else { return }
        try await Blocking.run {
            if types.contains(.archivalSources) { _ = resources.collectionArchivalIndexes }
            if types.contains(where: { $0.coverageLayer != nil }) { _ = resources.volumeAnnotations }
            if types.contains(.chronology) {
                _ = resources.administrationProfiles
                _ = resources.presidentialHandovers
            }
        }
    }

    /// An entry as the assembly reads it: its values, and a prose block's paragraphs.
    static func entry(_ entry: CollectionEntryExport) -> CollectionContentAssembly.Entry {
        CollectionContentAssembly.Entry(entry, proseParagraphs: entry.entryKind == .prose
            ? proseParagraphs(stored: entry.richText, text: entry.text) : nil)
    }

    /// A prose block's paragraphs, as the app's resolver decodes `ProseRichText.exportRTF(from:)` with
    /// `CollectionProse.paragraphs(fromRTF:)`: its RTF when the codec reads it, each run as the app
    /// reads it split by the kit's rule, none for RTF of no text; otherwise its text, which the app
    /// writes as plain RTF and reads back as one run with no formatting. A pre-RTF blob of July 2026's,
    /// which the app reads as its bold and italic, the web reads as that text.
    static func proseParagraphs(stored: Data?, text: String?) -> [[ProseFormattedSpan]] {
        if let stored, let reading = RTFReader.read([UInt8](stored)) { return paragraphs(reading.text, reading.runs) }
        let plain = text ?? ""
        return paragraphs(plain, [RichTextRun(text: plain)])
    }

    /// The collection's introduction, `ProseRichText.exportRTF(richText:plainText:)` read so: its RTF
    /// when that reads as some text, else its text when that holds more than spaces, else none.
    static func introduction(of collection: CollectionExport) -> [[ProseFormattedSpan]]? {
        if let stored = collection.introductionRichText, let reading = RTFReader.read([UInt8](stored)), !reading.text.isEmpty {
            return paragraphs(reading.text, reading.runs)
        }
        guard let plain = collection.introductionText, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return paragraphs(plain, [RichTextRun(text: plain)])
    }

    /// `CollectionProse.paragraphs(fromDecoded:)`: each run appended by the kit's rule, or none for no text.
    private static func paragraphs(_ text: String, _ runs: [RichTextRun]) -> [[ProseFormattedSpan]] {
        guard !text.isEmpty else { return [] }
        var paragraphs: [[ProseFormattedSpan]] = [[]]
        for run in runs {
            CollectionProse.append(text: run.text, bold: run.bold, italic: run.italic, underline: run.underline,
                                   colorHex: run.colorHex, linkURL: run.linkURL, to: &paragraphs)
        }
        return paragraphs
    }

    /// `CollectionPreviewView.capEntries(_:cap:)`: the entries in their order, up to `cap` documents,
    /// and every apparatus block past them, which costs no parse and renders over the whole collection.
    static func capped(_ entries: [CollectionEntryExport], cap: Int) -> [CollectionEntryExport] {
        var documentCount = 0
        var out: [CollectionEntryExport] = []
        for entry in entries.sorted(by: { $0.sortOrder < $1.sortOrder }) {
            if entry.entryKind == .document { documentCount += 1 }
            if documentCount > cap {
                if entry.entryKind == .generated { out.append(entry) }
                continue
            }
            out.append(entry)
        }
        return out
    }

    /// `CollectionPreviewView.previewOptions()`: the HTML export's options, every setting the page draws, with the
    /// word cloud off, as the app's preview takes them since FRUS-Explorer#2050 (L36).
    static func previewOptions(_ collection: CollectionExport) -> CollectionExportOptions {
        var options = CollectionExportFormat.html.exportOptions(for: collection)
        options.includeWordCloud = false
        return options
    }

    /// The volumes of the collection's documents the server cannot open, which the preview prints as
    /// citations, as the app's prints those not downloaded: one the folder of volumes lacks, or one
    /// outside the catalogue, whose file the server never opens.
    static func volumesNotHeld(_ entries: [CollectionEntryExport], resources: ServerResources, in volumesDirectory: URL) -> Set<String> {
        let needed = Set(entries.filter { $0.entryKind == .document && !$0.volumeId.isEmpty }.map(\.volumeId))
        return needed.filter { resources.volume($0) == nil || ReaderService.teiFile(for: $0, in: volumesDirectory) == nil }
    }

    /// The metadata an export of `collection` carries, which the preview shows too:
    /// `CollectionExportMetadata.forExport`, the project the person works in as its provenance where the
    /// collection asks, and the method appendix of its searches where it asks; dated now, in the app's
    /// `en_US` and the browser's time zone. The appendix is the person's own searches in their own space
    /// alone: a team's collection prints none, so that no file of a team's shows what one of its members
    /// searched (PLAN's S38c).
    static func metadata(of collection: CollectionExport, research: CollectionResearch, for access: SpaceAccess,
                         in store: any UserDataStore, resources: ServerResources, at time: Date,
                         timeZone: TimeZone) async throws -> CollectionExportMetadata {
        let project = research.activeProject
        let provenance = CollectionExportMetadata.projectProvenance(
            enabled: collection.includeProjectProvenance ?? false, projectName: project?.name,
            researchQuestion: project?.researchQuestion)
        var appendixLines: [String] = []
        if collection.includeMethodAppendix ?? false, access.isOwn {
            // `CollectionExportMetadata.methodAppendix(enabled:appendix:)`: none for an appendix of no search.
            let appendix = try await HistoryRoutes.methodAppendix(of: access.personID, in: store, generatedAt: time)
                .scoped(toProject: project?.id)
            if !appendix.rows.isEmpty {
                appendixLines = appendix.plainTextLines(for: HistoryRoutes.appendixHost(resources: resources, timeZone: timeZone))
            }
        }
        return CollectionExportMetadata(
            name: collection.name, note: collection.note, subtitle: collection.subtitle, authorLine: collection.authorLine,
            projectName: provenance.name, projectResearchQuestion: provenance.question,
            includeColophon: collection.includeColophon ?? false, methodAppendixLines: appendixLines,
            exportDate: CollectionExportDate(date: time, locale: locale, timeZone: timeZone))
    }

    // MARK: - Writing

    /// The file `format`'s exporter writes for `items`: the HTML exporter's page, with no word cloud,
    /// which its drawing alone could add, and the Word exporter's package, both with the folder's
    /// figures; BibTeX's text. For PDF, the HTML export's page, which the PDF service prints.
    static func rendered(_ items: [CollectionExportItem], metadata: CollectionExportMetadata, format: CollectionExportFormat,
                         options: CollectionExportOptions, figures: any FigureImageSource) -> Data {
        switch format {
        case .html, .pdf:
            var renderer = CollectionItemHTMLRenderer(options: options)
            renderer.figureImages = figures
            renderer.place = .server
            return Data(renderer.pageHTML(metadata: metadata, items: items, wordCloudPNGBase64: nil).utf8)
        case .docx:
            return DocxCollectionExporter(figureImages: figures).documentData(metadata: metadata, items: items, options: options)
        case .bibtex:
            return Data(BibTeXCollectionExporter().bibTeX(for: items, options: options).utf8)
        case .zoteroJSON:
            return Data(ZoteroCollectionExporter().ris(for: items, options: options).utf8)
        case .fruscollection:
            // Written from the collection's source, never from resolved items (`CollectionFileRoutes.nativeFile`).
            return Data()
        }
    }

    /// The HTML export's `page` printed as a PDF by the server's PDF service, Gotenberg's Chromium, with its
    /// print CSS, on the app's page (`PDFService.CollectionPage`); what goes wrong is said in the log and is the
    /// sheet's refusal.
    static func printed(_ page: Data, by service: PDFService?, on paper: PDFService.CollectionPage,
                        context: APIRequestContext) async throws -> Data {
        guard let service else { throw PDFRoutes.unavailable }
        do {
            return try await service.pdf(fromHTML: page, fields: paper.fields, files: paper.files)
        } catch let error as PDFServiceError {
            context.logger.error("The PDF service at \(service.url) made no PDF of a collection: \(error)")
            throw PDFRoutes.problem(error)
        }
    }

    /// Keeps the export in the person's own history once its file is made, as the app keeps it then; a row that cannot be
    /// written is said in the log, as the file is the export.
    static func recordKept(_ format: CollectionExportFormat, documents: Int, of collection: CollectionExport, for access: SpaceAccess,
                           in store: any UserDataStore, at time: Date, context: APIRequestContext) async throws {
        try await recordKept(format: format.rawValue, documents: documents, of: collection, for: access, in: store, at: time,
                             context: context)
    }

    /// The same for a format's raw value: one of `CollectionExportFormat`'s, or `zotero-api` for Send to Zotero
    /// Library (PLAN's S22e), as the app's sheet records its send.
    static func recordKept(format: String, documents: Int, of collection: CollectionExport, for access: SpaceAccess,
                           in store: any UserDataStore, at time: Date, context: APIRequestContext) async throws {
        do {
            try await record(format: format, documents: documents, of: collection, for: access, in: store, at: time)
        } catch {
            context.logger.error("A collection's export could not be kept in the history: \(error)")
        }
    }

    /// The file as the browser saves it: its media type, and its name as an attachment's.
    static func download(_ data: Data, named name: String, as format: CollectionExportFormat) -> Response {
        var headers = HTTPFields()
        headers[.contentType] = format.mediaType
        headers[.contentDisposition] = attachment(name)
        headers[.cacheControl] = "no-store"
        headers[.xContentTypeOptions] = "nosniff"
        return Response(status: .ok, headers: headers, body: .init(byteBuffer: ByteBuffer(bytes: data)))
    }

    /// `recordExport(format:documentCount:)`, through `ExportHistoryRecorder.record`: the format's raw
    /// value, the documents that went out, the collection's name trimmed or none, and the project the
    /// person works in, unless Log Research Sessions is off; kept in the person's own history, which names
    /// no project of a team's (PLAN's S38c).
    static func record(_ format: CollectionExportFormat, documents: Int, of collection: CollectionExport, for access: SpaceAccess,
                       in store: any UserDataStore, at time: Date) async throws {
        try await record(format: format.rawValue, documents: documents, of: collection, for: access, in: store, at: time)
    }

    static func record(format: String, documents: Int, of collection: CollectionExport, for access: SpaceAccess,
                       in store: any UserDataStore, at time: Date) async throws {
        guard try await PreferenceRoutes.isLogging(access.personID, in: store) else { return }
        let name = collection.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let project = try await HistoryRoutes.recordedProject(for: access, in: store)
        let entry = ExportHistoryEntryExport(id: UUID(), format: format, documentCount: documents,
                                             collectionName: name.isEmpty ? nil : name, projectId: project,
                                             exportedAt: UserStoreDate.rounded(time))
        let person = access.person.id
        try await Blocking.run {
            try store.addResearchRow(TrailTable.exports.table, MacImport.exported(entry).values, for: person, outsideSearch: true,
                                     by: .stamp(by: person, at: time))
        }
    }

    /// A download's `Content-Disposition`: the name in ASCII, a character outside it as `_`, and whole in
    /// UTF-8 (RFC 6266), which a browser prefers.
    static func attachment(_ name: String) -> String {
        let ascii = String(name.unicodeScalars.map { $0.isASCII && $0.value >= 0x20 && $0 != "\"" && $0 != "\\" ? Character($0) : "_" })
        var allowed = CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn: Unicode.Scalar(0)..<Unicode.Scalar(0x80)))
        allowed.insert(charactersIn: "!#$&+-.^_`|~")
        let encoded = name.addingPercentEncoding(withAllowedCharacters: allowed) ?? ascii
        return "attachment; filename=\"\(ascii)\"; filename*=UTF-8''\(encoded)"
    }

    // MARK: - The preview's page

    /// The preview's page loads nothing from elsewhere, styles itself and embeds its figures; only the
    /// server's own app may frame it, and it is sandboxed wherever it is opened. It runs one script, the
    /// server's, which its SHA-256 allows alone (PLAN's S33g, `CollectionPreviewLinks`): a link into the
    /// collection scrolls the page in place, one outside it opens a tab of its own, which the sandbox's popups
    /// allow, escaping the sandbox, and a link of any other kind is never followed. The sandbox allows scripts,
    /// as the reader's frame does, for that script, and so that a browser's own tools, an accessibility check
    /// among them, reach the page.
    static let previewPolicy = [
        "default-src 'none'", "script-src \(CollectionPreviewLinks.policySource)", "style-src 'unsafe-inline'", "img-src data:", "base-uri 'none'",
        "form-action 'none'", "frame-ancestors 'self'", "sandbox allow-scripts allow-popups allow-popups-to-escape-sandbox",
    ].joined(separator: "; ")

    static var previewHeaders: HTTPFields {
        var headers = ReaderRoutes.commonHeaders
        headers[.contentType] = "text/html; charset=utf-8"
        headers[.contentSecurityPolicy] = previewPolicy
        headers[.cacheControl] = "no-store"
        return headers
    }

    /// The app's Preview Unavailable over what went wrong, as a page for the frame.
    static func unavailablePage(_ detail: String) -> String {
        """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="UTF-8">
          <title>Preview Unavailable</title>
          <style>body { font: 15px/1.5 -apple-system, system-ui, sans-serif; color: #1c1c1e; margin: 3rem 1.5rem; text-align: center; }</style>
        </head>
        <body>
          <h1>Preview Unavailable</h1>
          <p>\(escaped(detail))</p>
        </body>
        </html>
        """
    }

    static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    // MARK: - The quotation check

    /// `verifyExcerpts()`: each excerpt's stored text checked against its document's body text as the
    /// served index holds it, a document whose revision says an update removed it told apart from one
    /// the index does not hold, and every one uncheckable while no index is installed. A read that fails
    /// is no verdict: the app reads it as nothing indexed, and so does this; an index being installed is
    /// the 503 a search answers then.
    static func excerptCheck(_ entries: [CollectionEntryExport], provider: ServedIndexProvider) async throws -> ExcerptCheck {
        let requests = entries.compactMap { entry -> ExcerptVerifier.Request? in
            guard entry.entryKind == .excerpt, let text = entry.text, !text.isEmpty,
                  !entry.volumeId.isEmpty, !entry.documentId.isEmpty else { return nil }
            return ExcerptVerifier.Request(volumeId: entry.volumeId, documentId: entry.documentId, text: text)
        }
        guard !requests.isEmpty else { return check(nil) }
        guard let served = try await provider.servedIfReady() else {
            return check(ExcerptVerificationReport(outcomes: Dictionary(requests.map { ($0, .documentNotIndexed) },
                                                                        uniquingKeysWith: { first, _ in first })))
        }
        let keys = Set(requests.map { WordCloudDocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) })
        let bodies = (try? await served.pipeline.documentBodyTextsByKey(forKeys: Array(keys))) ?? [:]
        let outcomes = ExcerptVerifier.verify(requests, bodyTexts: bodies)
        var changeKinds: [String: String] = [:]
        for request in outcomes.filter({ $0.value == .documentNotIndexed }).keys {
            let key = "\(request.volumeId)/\(request.documentId)"
            guard changeKinds[key] == nil else { continue }
            let row = try? await served.pipeline.documentRevision(volumeId: request.volumeId, documentId: request.documentId)
            changeKinds[key] = row?.changeKind ?? ""
        }
        return check(ExcerptVerificationReport(outcomes: ExcerptVerifier.upgradingVanished(outcomes, changeKinds: changeKinds)))
    }

    private static func check(_ report: ExcerptVerificationReport?) -> ExcerptCheck {
        func quotations(_ requests: [ExcerptVerifier.Request]?) -> [ExcerptQuotation] {
            (requests ?? []).map { ExcerptQuotation(volumeId: $0.volumeId, documentId: $0.documentId, text: $0.text) }
        }
        return ExcerptCheck(summary: report?.summary.map(inServersWords), hasFailures: report?.hasFailures ?? false, verified: report?.verifiedCount ?? 0,
                            notFound: quotations(report?.failures), notIndexed: quotations(report?.unindexed),
                            vanished: quotations(report?.vanished), inconclusive: quotations(report?.inconclusive))
    }

    /// The quotation check's summary, the kit's, with the volumes it couldn't look in as ones this server has not indexed,
    /// where the app's are ones its reader has not downloaded.
    static func inServersWords(_ summary: String) -> String {
        summary.replacingOccurrences(of: "its volume is not downloaded", with: "this server has not indexed its volume")
            .replacingOccurrences(of: "their volumes are not downloaded", with: "this server has not indexed their volumes")
    }

    // MARK: - Fields

    /// The paper an export's request names (PLAN's S33e), one of the kit's two, by its raw value; none when it names
    /// none.
    static func paper(_ name: String?) throws -> CollectionPaperSize? {
        guard let name else { return nil }
        guard let paper = CollectionPaperSize(rawValue: name) else {
            let names = CollectionPaperSize.allCases.map(\.rawValue).joined(separator: ", ")
            throw CollectionRoutes.invalidField("paperSize", "\(name) is not a paper size this server prints on: \(names).")
        }
        return paper
    }

    /// The time zone an export's day is read in, the browser's: UTC when none is named, and a zone this
    /// server does not know refused.
    static func zone(_ name: String?, field: String) throws -> TimeZone {
        let name = name ?? "UTC"
        guard let zone = TimeZone(identifier: name) else {
            throw CollectionRoutes.invalidField(field, "\(name) is not a time zone this server knows.")
        }
        return zone
    }
}
