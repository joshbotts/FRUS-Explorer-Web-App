// The reader: GET /api/v1/volumes/{v}/documents/{d}/html, the document's page rendered from the
// mounted TEI by FRUSCoreKit, its figures at /api/v1/volumes/{v}/figures/{file}, the app's three
// reader scripts from the kit at /reader/frus-offset-engine.js, frus-highlights.js and
// frus-selection.js, and the page's host script at /reader/host.js.
//
// The path is check 4's (Tests/FRUSParity/RenderParity.swift, `fullParsePass`): one
// `parseVolumeFull` of the volume, whose persons and glossary terms make the reader's lookups,
// then the reader's converter with the app's broken-refs index, and the reader's serializer, here
// with the server's own figure addresses (upstream #1575's `reader(figureURL:)`). A section with an
// id of its own that a full parse gives no document, such as a back-of-volume index, a table of
// contents, a list of persons or a chapter that prints only its heading, is parsed alone, as the
// app's reader parses any division it is opened on (`parseDocument(documentId:volumeURL:)`), with the
// same lookups (`ReaderService.sectionsReadAlone`). The page is the
// kit's `ReaderPage.build`, which the app's `HTMLTemplate.build` forwards to, in the appearance,
// text size and Reading Width the request names (#1665, `ReaderMeasure`). When an index is
// served, its effective classification of the document reshapes the parse first, as the app's
// reader does. The golden HTML was made by the Mac reader, and FRUSParityTests compares every row
// through this route. The reader needs no index, so it answers before an import and while search
// is unavailable (docs/SPEC.md, Upgrades). Under a base path, the page names its host script and
// figures under it.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import Synchronization

/// Parses each volume's TEI once and keeps the most recent few, so a reader paging through a
/// volume parses it once. A volume whose file changes, by size or modification time, is parsed
/// again; requests for a volume being parsed wait for that parse.
public actor ReaderService {
    /// One volume's documents, the reader's lookups and the volume's structure, from one parse.
    struct ParsedVolume: Sendable {
        let signature: FileSignature
        let documents: [String: FRUSDocumentAST]
        let lookups: ReaderLookups
        /// Its front matter, chapters and back matter, as the parse found them in the TEI.
        let structure: [VolumeSection]
        /// The sections the reader parses alone (`ReaderService.sectionsReadAlone`).
        let sectionsReadAlone: Set<String>
        /// Of those, the ones the app's Browse opens in its reader, as its Read button does
        /// (`ReaderService.sectionsReadOpens`).
        let sectionsReadOpens: Set<String>

        init(signature: FileSignature, documents: [String: FRUSDocumentAST], lookups: ReaderLookups,
             structure: [VolumeSection]) {
            self.signature = signature
            self.documents = documents
            self.lookups = lookups
            self.structure = structure
            let parsed = Set(documents.keys)
            sectionsReadAlone = Set(ReaderService.sectionsReadAlone(in: structure, documents: parsed))
            sectionsReadOpens = Set(ReaderService.sectionsReadOpens(in: structure, documents: parsed))
        }

        /// Whether the reader opens the id: a document of the full parse, or a section it parses alone.
        func opens(_ id: String) -> Bool { documents[id] != nil || sectionsReadAlone.contains(id) }

        /// What the app's Browse opens in the reader: the full parse's documents, a preface among them,
        /// and the sections its Read opens that the reader parses alone. Browse links no other section to
        /// the reader, though the reader opens it.
        var browseReaderIds: Set<String> { Set(documents.keys).union(sectionsReadOpens) }
    }

    struct FileSignature: Hashable, Sendable {
        let size: Int
        let modified: Date?
    }

    /// A section being parsed alone: its volume, its id, and the file it is read from, so a request
    /// beside a later parse of the volume never waits for a parse of the earlier file.
    struct SectionParse: Hashable, Sendable {
        let volumeId: String
        let sectionId: String
        let signature: FileSignature
    }

    /// A document parsed from its volume, and the volume's lookups.
    public struct Parsed: Sendable {
        public let ast: FRUSDocumentAST
        public let lookups: ReaderLookups
        /// How long the request waited for the volume's parse, its own or one already running, or nil where the volume was
        /// held.
        var waited: Duration?
    }

    /// A volume asked for, and how long the request waited for its parse, or nil where it was held.
    struct Asked: Sendable {
        let volume: ParsedVolume
        let waited: Duration?
    }

    /// What a request asks for: the whole page, in an appearance, a text size and a column's
    /// measure, or the fragment its body holds.
    public enum Part: Sendable, Equatable {
        case page(ReaderAppearance, TextSizePreference, ReaderMeasure)
        case body
    }

    /// A document's reader HTML, and the kit's rendering version of its text.
    public struct Rendered: Sendable {
        public let html: String
        public let renderingVersion: String
    }

    let volumesDirectory: URL
    let resources: ServerResources
    /// How many parsed volumes are kept. A large volume's parse holds tens of megabytes.
    let capacity: Int
    private var parsed: [String: ParsedVolume] = [:]
    /// Volume ids in `parsed`, least recently used first.
    private var recency: [String] = []
    private var parsing: [String: Task<ParsedVolume, any Error>] = [:]
    /// The rendering versions of documents of the volumes in `parsed`, each from the parse it names.
    private var versions: [String: (signature: FileSignature, byDocument: [String: String])] = [:]
    /// The sections of the volumes in `parsed` that were parsed alone, by volume and id, each with
    /// the signature of the file it was read from; dropped with their volume.
    private var sectionParses: [String: [String: (signature: FileSignature, ast: FRUSDocumentAST?)]] = [:]
    /// Sections being parsed alone.
    private var parsingSections: [SectionParse: Task<FRUSDocumentAST?, any Error>] = [:]
    /// The places for those parses, two at once across volumes (`SectionParseSlots`).
    nonisolated let sectionSlots = SectionParseSlots()
    /// How many parses have started.
    private(set) var parseCount = 0
    /// How many parses of a section alone have started.
    private(set) var sectionParseCount = 0

    public init(volumesDirectory: URL, resources: ServerResources, capacity: Int = 4) {
        self.volumesDirectory = volumesDirectory
        self.resources = resources
        self.capacity = max(1, capacity)
    }

    /// `<volumeId>.xml` in `directory`, when it is there. Callers pass an id `ServerResources.volume(_:)`
    /// names only, a manifest id or a side-loaded file's own name (PLAN's S21e), so nothing from a
    /// request is joined into a path.
    nonisolated static func teiFile(for volumeId: String, in directory: URL) -> URL? {
        let url = directory.appendingPathComponent("\(volumeId).xml")
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else { return nil }
        return url
    }

    /// One volume, parsed. Throws an `APIProblem` for an unknown volume, a volume whose TEI is not
    /// mounted, or TEI that will not parse.
    func volume(_ volumeId: String) async throws -> ParsedVolume { try await asked(volumeId).volume }

    private func asked(_ volumeId: String) async throws -> Asked {
        guard resources.volume(volumeId) != nil else { throw APIProblem.volumeNotFound(volumeId) }
        guard let url = Self.teiFile(for: volumeId, in: volumesDirectory) else {
            throw APIProblem(.notFound, code: "TEI_NOT_AVAILABLE",
                             detail: "\(volumeId).xml is not in the TEI folder, \(volumesDirectory.path). Mount a folder of TEI volumes there, such as FRUS Explorer's own or a clone of HistoryAtState/frus's volumes/.")
        }
        return try await parsedVolume(volumeId, at: url)
    }

    /// One document, parsed: a document of the volume's full parse, or a section the reader parses
    /// alone (`sectionsReadAlone`), with the volume's lookups. Throws an `APIProblem` for an unknown
    /// volume or document, a volume whose TEI is not mounted, or TEI that will not parse.
    public func document(volume volumeId: String, document documentId: String) async throws -> Parsed {
        let asked = try await asked(volumeId)
        return Parsed(ast: try await ast(documentId, in: asked.volume, of: volumeId), lookups: asked.volume.lookups,
                      waited: asked.waited)
    }

    /// A document of `volume`'s full parse, or one of its sections parsed alone.
    private func ast(_ documentId: String, in volume: ParsedVolume, of volumeId: String) async throws -> FRUSDocumentAST {
        if let ast = volume.documents[documentId] { return ast }
        if volume.sectionsReadAlone.contains(documentId), let ast = try await section(documentId, in: volume, of: volumeId) {
            return ast
        }
        throw APIProblem(.notFound, code: "DOCUMENT_NOT_FOUND", detail: "\(volumeId) has no document \(documentId).")
    }

    /// One section, parsed alone from the file `volume` was parsed from, as the app's reader parses a
    /// section it opens by its id (`DocumentViewModel.load`): the kit's parse of the one division,
    /// which reads the file until the division closes and captures a list the index keeps out of its
    /// rows, such as an index, whole, and reads a division the index leaves out a second time, to give
    /// it whole but for its documents (`parseTarget`), a chapter's heading. Two such parses run at once,
    /// and more wait their turn (`sectionSlots`). Kept while the volume's parse is; nil when the parse
    /// finds no such division, which is kept too.
    private func section(_ sectionId: String, in volume: ParsedVolume, of volumeId: String) async throws -> FRUSDocumentAST? {
        if let kept = sectionParses[volumeId]?[sectionId], kept.signature == volume.signature { return kept.ast }
        let key = SectionParse(volumeId: volumeId, sectionId: sectionId, signature: volume.signature)
        if let running = parsingSections[key] { return try await running.value }
        guard let url = Self.teiFile(for: volumeId, in: volumesDirectory) else {
            throw APIProblem(.notFound, code: "TEI_NOT_AVAILABLE", detail: "\(volumeId).xml is no longer in the TEI folder, \(volumesDirectory.path).")
        }
        sectionParseCount += 1
        let slots = sectionSlots
        let task = Task<FRUSDocumentAST?, any Error> {
            await slots.acquire()
            defer { slots.release() }
            do {
                return try await FRUSDocumentParser().parseDocument(documentId: sectionId, volumeURL: url)
            } catch {
                throw APIProblem(.internalServerError, code: "TEI_UNREADABLE", detail: "\(volumeId).xml could not be parsed: \(error)")
            }
        }
        parsingSections[key] = task
        defer { parsingSections[key] = nil }
        let ast = try await task.value
        // Only beside the volume's parse it was read with, and while that parse is kept.
        if parsed[volumeId]?.signature == volume.signature, Self.signature(of: url) == volume.signature {
            sectionParses[volumeId, default: [:]][sectionId] = (volume.signature, ast)
        }
        return ast
    }

    /// The sections the reader parses alone: every section of the volume's structure with an `xml:id` of
    /// its own that a full parse gives no document, in the structure's order. The app's reader opens any
    /// division by its id (`DocumentViewModel.load`, by the kit's `parseDocument(documentId:volumeURL:)`
    /// or `parseDocumentWindow`), from wherever it is asked to:
    /// - from Browse's Read, a section the kit's `VolumeSection.canReadDirectly` passes
    ///   (`sectionsReadOpens`), such as a back-of-volume index or a table of contents;
    /// - by Previous and Next, any leaf of the kit's reading order, which holds every leaf with an id of
    ///   its own (`IndexingPipeline.mergeReadingSequence`): the lists of persons and of sources, which the
    ///   app's Browse opens as lists of their own, a subseries' list of volumes, frus1902app2's Table of
    ///   Citations, a title page;
    /// - by a link, such as a table of contents' entry, a chapter, a compilation or an appendix the index
    ///   leaves out for printing nothing of its own but its heading, which the kit gives whole but for
    ///   its documents: a chapter's page is its heading, and a compilation's its heading and its
    ///   chapters', with any text they hold that is not a document. The reading order holds no such
    ///   container, so its page has no Previous or Next, in the app as here.
    ///
    /// A section with a generated id, such as the `<front>` and `<back>` wrappers, has no id to be opened
    /// by, and the reading order skips it too.
    public static func sectionsReadAlone(in structure: [VolumeSection], documents: Set<String>) -> [String] {
        sections(in: structure, notIn: documents) { $0.hasExplicitSectionId }
    }

    /// Of the sections the reader parses alone, those the app's Browse opens in its reader by their ids,
    /// as its Read button does (`CompilationView`, and the Mac's corpus browser, over the kit's
    /// `VolumeSection.canReadDirectly`): chiefly a back-of-volume index and a table of contents, the kinds
    /// Read opens that the index does not promote (`promotableQuasiDocumentKinds`), and any section of
    /// prose the parse leaves out for holding nothing. In the structure's order. Browse links these to
    /// the reader and no other section: the app's Browse opens the persons and sources lists through
    /// views of their own, a section that holds documents on its own page, and the rest nowhere.
    public static func sectionsReadOpens(in structure: [VolumeSection], documents: Set<String>) -> [String] {
        sections(in: structure, notIn: documents) { $0.canReadDirectly }
    }

    /// The sections of `structure` that `opens` passes and `documents` does not hold, each once, in the
    /// structure's order.
    private static func sections(in structure: [VolumeSection], notIn documents: Set<String>,
                                 where opens: (VolumeSection) -> Bool) -> [String] {
        var found: [String] = []
        var seen = Set<String>()
        func walk(_ sections: [VolumeSection]) {
            for section in sections {
                if opens(section), !documents.contains(section.sectionId), seen.insert(section.sectionId).inserted {
                    found.append(section.sectionId)
                }
                walk(section.subsections)
            }
        }
        walk(structure)
        return found
    }

    /// A document's rendering version, the kit's over the reader's model, which a highlight is stale
    /// against. It is computed with no classification: the served index's reshapes the page but not
    /// its flat text, so not its version (`ReaderPageRouteTests`). Kept while the volume's parse is.
    public func renderingVersion(volume volumeId: String, document documentId: String) async throws -> String {
        let volume = try await volume(volumeId)
        if let kept = versions[volumeId], kept.signature == volume.signature, let version = kept.byDocument[documentId] {
            return version
        }
        let ast = try await ast(documentId, in: volume, of: volumeId)
        let model = Self.model(Parsed(ast: ast, lookups: volume.lookups), volume: volumeId, classification: nil,
                               brokenRefs: resources.brokenRefs)
        let version = ASTToRenderNodeConverter.renderingVersion(for: model)
        // Kept only while the parse it was made from is: a section's parse may have let the volume go.
        guard parsed[volumeId]?.signature == volume.signature else { return version }
        var kept = versions[volumeId].flatMap { $0.signature == volume.signature ? $0 : nil } ?? (signature: volume.signature, byDocument: [:])
        kept.byDocument[documentId] = version
        versions[volumeId] = kept
        return version
    }

    /// One document's body, with no classification applied, its figures at the root.
    public func body(volume volumeId: String, document documentId: String) async throws -> Rendered {
        Self.render(try await document(volume: volumeId, document: documentId), volume: volumeId,
                    classification: nil, part: .body, base: .root, brokenRefs: resources.brokenRefs)
    }

    /// The reader's converter, as `ReaderRenderer.html` in FRUSParity calls it, then its serializer
    /// with the server's figure addresses under `base`, alone or in the kit's page. `classification`,
    /// the index's effective classification of the document, reshapes the parse first, as the app's
    /// reader applies it (`DocumentViewModel.load`); nil leaves the parse as it is.
    nonisolated static func render(_ parsed: Parsed, volume: String, classification: Bool?, part: Part,
                                   base: BasePath, brokenRefs: BrokenRefsIndex) -> Rendered {
        let model = model(parsed, volume: volume, classification: classification, brokenRefs: brokenRefs)
        let serializer = FRUSRenderNodeHTMLSerializer.reader(figureURL: { ReaderRoutes.figureURL(for: $0, under: base) })
        let html: String
        switch part {
        case .body:
            html = serializer.serialize(model)
        case .page(let appearance, let textSize, let measure):
            html = ReaderPage.build(model: model, appearance: appearance, textSize: textSize, measure: measure,
                                    serializer: serializer, head: ReaderRoutes.pageHead(under: base))
        }
        return Rendered(html: html, renderingVersion: ASTToRenderNodeConverter.renderingVersion(for: model))
    }

    /// The model the reader's page is built from: the parse, reshaped by `classification` as the
    /// app's reader applies it, through the reader's converter. A highlight's offsets, its text and
    /// its rendering version are the kit's over this model, as the app's reader takes them from its
    /// `renderModel`.
    nonisolated static func model(_ parsed: Parsed, volume: String, classification: Bool?,
                                  brokenRefs: BrokenRefsIndex) -> FRUSDocumentRenderModel {
        var ast = parsed.ast
        if let classification { ast = ast.applyingClassificationOverride(isEditorialNote: classification) }
        var converter = ASTToRenderNodeConverter(readerOf: volume, lookups: parsed.lookups, brokenRefs: brokenRefs)
        return converter.convert(ast)
    }

    private func parsedVolume(_ volumeId: String, at url: URL) async throws -> Asked {
        let signature = Self.signature(of: url)
        if let cached = parsed[volumeId], cached.signature == signature {
            touch(volumeId)
            return Asked(volume: cached, waited: nil)
        }
        let asked = ContinuousClock.now
        if let running = parsing[volumeId] { return Asked(volume: try await running.value, waited: .now - asked) }
        parseCount += 1
        let task = Task<ParsedVolume, any Error> {
            let parse: VolumeFullParseResult
            do {
                parse = try await FRUSDocumentParser().parseVolumeFull(volumeURL: url)
            } catch {
                throw APIProblem(.internalServerError, code: "TEI_UNREADABLE", detail: "\(volumeId).xml could not be parsed: \(error)")
            }
            var documents: [String: FRUSDocumentAST] = [:]
            for ast in parse.documents where documents[ast.documentId] == nil { documents[ast.documentId] = ast }
            return ParsedVolume(signature: signature, documents: documents,
                                lookups: ReaderLookups(persons: parse.persons, terms: parse.terms),
                                structure: parse.structureSections)
        }
        parsing[volumeId] = task
        defer { parsing[volumeId] = nil }
        let volume = try await task.value
        parsed[volumeId] = volume
        // Sections parsed alone from an earlier file are not this parse's.
        sectionParses[volumeId] = sectionParses[volumeId]?.filter { $0.value.signature == volume.signature }
        touch(volumeId)
        while recency.count > capacity {
            let evicted = recency.removeFirst()
            parsed[evicted] = nil
            versions[evicted] = nil
            sectionParses[evicted] = nil
        }
        return Asked(volume: volume, waited: .now - asked)
    }

    private func touch(_ volumeId: String) {
        recency.removeAll { $0 == volumeId }
        recency.append(volumeId)
    }

    nonisolated static func signature(of url: URL) -> FileSignature {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return FileSignature(size: (attributes?[.size] as? NSNumber)?.intValue ?? -1,
                             modified: attributes?[.modificationDate] as? Date)
    }
}

/// At most two sections parsed alone at once, across volumes, and the rest waiting their turn, first come
/// first served. Each parse reads its volume's file to the section's close, and a section the index
/// leaves out to its close twice (`parseTarget`), so a compilation that holds the rest of its volume costs
/// two parses of the volume, and while the XML parser runs it holds a thread the server answers with: a
/// burst of requests for a volume's many chapters at once waits here rather than taking every thread.
/// What each parse gives is kept, so a section is parsed once while its volume's parse is kept.
final class SectionParseSlots: Sendable {
    static let running = 2

    private struct State {
        var free = SectionParseSlots.running
        var queue: [CheckedContinuation<Void, Never>] = []
    }

    private let state = Mutex(State())

    /// Returns once a place is free, which the caller holds until `release()`.
    func acquire() async {
        let taken = state.withLock { state -> Bool in
            guard state.free > 0 else { return false }
            state.free -= 1
            return true
        }
        guard !taken else { return }
        await withCheckedContinuation { continuation in
            let resumeNow = state.withLock { state -> Bool in
                // A place freed between the two locks is taken here.
                if state.free > 0 {
                    state.free -= 1
                    return true
                }
                state.queue.append(continuation)
                return false
            }
            if resumeNow { continuation.resume() }
        }
    }

    /// Frees a place, for the parse that has waited longest if one waits: the place passes to it.
    func release() {
        let next = state.withLock { state -> CheckedContinuation<Void, Never>? in
            if state.queue.isEmpty {
                state.free += 1
                return nil
            }
            return state.queue.removeFirst()
        }
        next?.resume()
    }

    /// How many parses wait for a place, for the tests.
    var waiting: Int { state.withLock { $0.queue.count } }
}

/// The reader's Reading Width, which the app's Settings ▸ Display offers beside Document Text Size
/// (#1665): Narrow, Standard and Wide, each a measure for the page's column (`ReaderMeasure`) on the
/// ladder the app reads on an iPad and the Mac, 70ch, 87ch and 120ch, with Standard its default.
///
/// The kit leaves the measure to its host, and the ladder is app code
/// (`ReadingWidth.measure(on: .wide)`, in `FRUSExplorer/TEI/ReadingWidth.swift`), so this mirrors it;
/// `ReaderPageParityTests` reads the app's rungs from that file. A browser reads on this ladder on any
/// device, as an iPad keeps its own in a narrow window: a column narrower than the measure is filled.
public enum ReadingWidth: String, CaseIterable, Sendable {
    case narrow, standard, wide

    /// The step's measure: 70ch, the kit's `ReaderMeasure.classic`, then 87ch and 120ch.
    public var measure: ReaderMeasure {
        switch self {
        case .narrow: .classic
        case .standard: ReaderMeasure(ch: 87)
        case .wide: ReaderMeasure(ch: 120)
        }
    }
}

enum ReaderRoutes {
    /// `HTTPField.Name`, which Hummingbird does not re-export as it does `HTTPFields`.
    typealias HeaderName = HTTPFields.Element.Name

    static let renderingVersionHeader = HeaderName("X-FRUS-Rendering-Version")!

    /// Whether the server held the volume's parse as the page was asked for, or how long the page waited for it, in
    /// milliseconds, by the standard's header for a server's own times (W3C's Server Timing), which a browser's network
    /// panel shows. A reader cannot tell the two apart, and check 12 holds a warm page alone to its target (PLAN's S36b).
    static let serverTimingHeader = HeaderName("Server-Timing")!

    static func serverTiming(_ parsed: ReaderService.Parsed) -> String {
        guard let waited = parsed.waited else { return "volume;desc=\"held\"" }
        let (seconds, attoseconds) = waited.components
        return "volume;desc=\"parsed\";dur=\(seconds * 1_000 + attoseconds / 1_000_000_000_000_000)"
    }

    /// The app's reader scripts, from the kit, by the names of the app's own copies in
    /// `FRUSExplorer/Resources`, in the order the app injects them at document end
    /// (`FRUSWebViewConfiguration`): the offset engine, the highlights renderer, which reads the
    /// engine's map, and the selection bridge.
    static let annotationScripts: [(path: String, source: String)] = [
        ("/reader/frus-offset-engine.js", kOffsetEngineJS),
        ("/reader/frus-highlights.js", kHighlightsJS),
        ("/reader/frus-selection.js", kSelectionJS),
    ]

    /// What the page adds to the kit's head, under `base`: the app's three reader scripts, then the
    /// host script, each deferred, so it runs once the body has parsed, in this order, as the app's
    /// run at document end.
    static func pageHead(under base: BasePath) -> String {
        (annotationScripts.map(\.path) + ["/reader/host.js"]).map {
            "<script src=\"\(base.prefixing($0))\" defer></script>\n"
        }.joined()
    }

    /// The one inline script the reader's markup holds: a figure image's `onerror`, which shows
    /// its placeholder (`FRUSRenderNodeHTMLSerializer.figureImageHTML`), allowed by its SHA-256.
    static let figureErrorHandler = "this.parentNode.classList.add('missing')"
    static let figureErrorHandlerHash = "sha256-O4LSTB5IvR0PUzEjwmFCMZeO+YGjgMu2Q5Kea551jqY="

    /// The page loads nothing from elsewhere, runs only the server's own scripts and the figure
    /// handler, and can be framed only by the server's own pages.
    static let pagePolicy = [
        "default-src 'none'", "style-src 'unsafe-inline'", "img-src 'self' data:", "script-src 'self'",
        "script-src-attr 'unsafe-hashes' '\(figureErrorHandlerHash)'", "base-uri 'none'", "form-action 'none'",
        "frame-ancestors 'self'",
    ].joined(separator: "; ")

    /// The fragment alone is not meant to be opened: it runs no script at all.
    static let bodyPolicy = "default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:; frame-ancestors 'self'"

    static let commonHeaders: HTTPFields = [
        .xContentTypeOptions: "nosniff",
        HeaderName("Referrer-Policy")!: "no-referrer",
    ]

    /// Where the server, under `base`, serves a figure's image, or nil, and the placeholder, for a
    /// name that is no file name or a volume id that could not be one path component.
    @Sendable static func figureURL(for image: FigureImageName, under base: BasePath) -> URL? {
        guard let volumeId = image.volumeId, let file = image.fileName,
              FRUSURLScheme.isSafeComponent(volumeId), FRUSURLScheme.isSafeComponent(file) else { return nil }
        var components = URLComponents()
        components.path = base.prefixing("/api/v1/volumes/\(volumeId)/figures/\(file)")
        return components.url
    }

    static func add(to router: Router<APIRequestContext>, reader: ReaderService, provider: ServedIndexProvider,
                    resources: ServerResources, base: BasePath) {
        router.get("/api/v1/volumes/:volumeId/documents/:documentId/html") { request, context -> Response in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(["part", "textSize", "colorScheme", "readingWidth"])
            let textSize = try query.choice("textSize", among: TextSizePreference.allCases) ?? .medium
            let appearance = try query.choice("colorScheme", among: ReaderAppearance.allCases) ?? .light
            let width = try query.choice("readingWidth", among: ReadingWidth.allCases) ?? .standard
            let part: ReaderService.Part
            switch try query.single("part") {
            case nil, "page"?: part = .page(appearance, textSize, width.measure)
            case "body"?: part = .body
            case let other?: throw APIProblem.invalidParameter("part", "must be page or body, not \(other)")
            }
            let volumeId = try context.parameters.require("volumeId")
            let documentId = try context.parameters.require("documentId")
            let parsed = try await reader.document(volume: volumeId, document: documentId)
            let classification = await Self.classification(of: volumeId, documentId, provider: provider)
            let rendered = ReaderService.render(parsed, volume: volumeId, classification: classification,
                                                part: part, base: base, brokenRefs: resources.brokenRefs)
            var headers = commonHeaders
            headers[.contentSecurityPolicy] = part == .body ? bodyPolicy : pagePolicy
            headers[renderingVersionHeader] = rendered.renderingVersion
            headers[serverTimingHeader] = serverTiming(parsed)
            headers[.eTag] = "W/\"\(rendered.renderingVersion)-\(fnv1a64(rendered.html))\""
            headers[.cacheControl] = "no-cache"
            if let tags = request.headers[.ifNoneMatch], tags.split(separator: ",").contains(where: {
                $0.trimmingCharacters(in: .whitespaces) == headers[.eTag] }) {
                return Response(status: .notModified, headers: headers)
            }
            headers[.contentType] = "text/html; charset=utf-8"
            return Response(status: .ok, headers: headers, body: .init(byteBuffer: ByteBuffer(string: rendered.html)))
        }

        router.get("/api/v1/volumes/:volumeId/figures/:file") { request, context -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let volumeId = try context.parameters.require("volumeId")
            let raw = try context.parameters.require("file")
            guard resources.volume(volumeId) != nil else { throw APIProblem.volumeNotFound(volumeId) }
            guard let file = raw.removingPercentEncoding, FRUSURLScheme.isSafeComponent(file), file.hasSuffix(".png"),
                  let image = figureFile(volumeId: volumeId, file: file, in: reader.volumesDirectory),
                  let data = try? Data(contentsOf: image) else {
                throw APIProblem(.notFound, code: "FIGURE_NOT_FOUND",
                                 detail: "\(volumeId) has no figure image \(raw) in the TEI folder. Figure images come with FRUS Explorer's own folder of volumes; a clone of HistoryAtState/frus has none.")
            }
            var headers = commonHeaders
            headers[.contentType] = "image/png"
            headers[.cacheControl] = "max-age=3600"
            return Response(status: .ok, headers: headers, body: .init(byteBuffer: ByteBuffer(bytes: data)))
        }

        for (path, source) in annotationScripts + [("/reader/host.js", ReaderHostScript.source)] {
            router.get(RouterPath(path)) { _, _ -> Response in
                var headers = commonHeaders
                headers[.contentType] = "text/javascript; charset=utf-8"
                headers[.cacheControl] = "no-cache"
                return Response(status: .ok, headers: headers, body: .init(byteBuffer: ByteBuffer(string: source)))
            }
        }
    }

    /// The served index's effective classification of a document, which reshapes its parse as the
    /// app's reader applies it; nil when it has none or no index is served, since the reader works
    /// without search.
    static func classification(of volumeId: String, _ documentId: String, provider: ServedIndexProvider) async -> Bool? {
        let served = try? await provider.servedIfReady()
        let classification = try? await served?.reading.effectiveIsEditorialNote(volumeId: volumeId, documentId: documentId)
        return classification ?? nil
    }

    /// `<volumeId>.figures/<file>` in the TEI folder, where FRUS Explorer keeps a volume's figure
    /// images, when it is a file there. Both parts are single path components by then.
    static func figureFile(volumeId: String, file: String, in volumesDirectory: URL) -> URL? {
        let url = volumesDirectory.appendingPathComponent("\(volumeId).figures", isDirectory: true).appendingPathComponent(file)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else { return nil }
        return url
    }

    /// FNV-1a over the page's UTF-8 bytes, for its ETag: cheap, and the same in every process.
    static func fnv1a64(_ text: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0000_0100_0000_01b3
        }
        return String(hash, radix: 16)
    }
}
