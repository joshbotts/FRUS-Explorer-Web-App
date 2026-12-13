// GET /api/v1/volumes/{v}/documents/{d}/link?href=…: what a link in the reader's page leads to.
//
// The reader's page writes its links as `frusexplorer://` URLs (FRUSRenderNodeHTMLSerializer), and
// its host script posts each one to the browser app, which asks here what to do with it. The
// answers are the kit's: `FRUSURLScheme.readerLink(from:)` reads the link as the app's handler does
// (joshbotts/FRUS-Explorer#1579), the reader's lookups give a person or a glossary term, the
// bundled broken-refs index an unresolved reference, `FRUSURLScheme.resolveCrossRefTarget` a
// cross-reference, `PageLink` where a link to a printed page goes and `WholeVolumeLink` where a
// link that opens a volume goes (joshbotts/FRUS-Explorer#1784), and, over the served index,
// `PageRangeStore` a page's document or division and `PersonMentionStore` a person's mentions. A page
// link that opens its volume's page says why and which page, as the app's `FollowedPageLink` does,
// with the printed page the kit offers there (FRUS-Explorer#2075, #2107). An index's "See"
// reference names an entry of the index it is in (joshbotts/FRUS-Explorer#1875), which both of the
// app's readers scroll to on the page on screen, and the answer says where that entry's item is on
// the index's page, which the reader parses alone, as the app's Read Index does
// (`ReaderService.sectionsReadAlone`). Only the choice between a person's two counts is the app's,
// and `mentionCount` mirrors it.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

/// What a reader link leads to, by its kind. Fields that do not apply are left out.
public struct ReaderLinkTarget: Codable, Equatable, Sendable {
    /// A person from the volume's list of names: the fields the kit's `PersonEntry` gives.
    public struct Person: Codable, Equatable, Sendable {
        public var ref: String
        public var name: String
        public var description: String?
        public var role: String?
        public var eraText: String?
    }

    /// A term from the volume's list of abbreviations and terms.
    public struct Term: Codable, Equatable, Sendable {
        public var ref: String
        public var term: String
        public var definition: String?
    }

    /// Where a cross-reference lands: a document, and a note in it when the link names one.
    public struct Destination: Codable, Equatable, Sendable {
        public var volumeId: String
        public var documentId: String
        /// The note's `xml:id`, for a link to a footnote.
        public var footnoteAnchor: String?
        /// The id of the note's entry in the page's list of footnotes, for the frame's fragment.
        public var footnoteElementId: String?
        /// The document's page on history.state.gov, for a volume this server cannot show.
        public var canonicalURL: String
    }

    /// The bundled broken-refs index's account of a reference that resolves nowhere: the kit's
    /// `BrokenRefInfo`, written here as the server writes the kit's other types.
    public struct BrokenReference: Codable, Equatable, Sendable {
        /// The verbatim target, such as `#pg_700`.
        public var target: String
        /// `unknownPage`, `unknownAnchor`, `unknownVolume`, `malformedTarget` or `emptyTarget`.
        public var reason: String
        public var resolvedVolume: String?
        public var resolvedAnchor: String?
    }

    /// An entry of a back-of-volume index, which a "See" reference names (the kit's
    /// `CrossRefDestination.indexEntry`, joshbotts/FRUS-Explorer#1875).
    public struct IndexEntry: Codable, Equatable, Sendable {
        /// The index's volume: the one the reference names, or the one the link is in.
        public var volumeId: String
        /// The entry's `xml:id`, as the reference names it, such as `in2`.
        public var anchor: String
        /// The id of the entry's item on the index's page, which the frame lands on.
        public var elementId: String
    }

    /// The destination's volume, as this server holds it; absent for a volume outside the catalogue.
    public struct DestinationVolume: Codable, Equatable, Sendable {
        public var title: String
        public var teiAvailable: Bool
        public var indexed: Bool
    }

    /// Why a page link opens its volume's page in Browse, and the page it names there, as the app keeps them
    /// (`FollowedPageLink`, app code, whose `notice` the browser app's volume page words).
    public struct FollowedPage: Codable, Equatable, Sendable {
        /// `notIndexed`, a page of a volume the served index does not hold on which the bundled page map names no
        /// document (the kit's `PageLink.volume` with a page, the app's `notDownloaded`); or `unopened`, a page of a
        /// volume it holds that nothing in the volume opens (`PageLink.unopenedPage`, FRUS-Explorer#2075).
        public var reason: String
        /// The page as the link names it (`1875`, `XLIV`); absent for a break the link names by its id alone.
        public var page: String?
        /// The page on history.state.gov that the volume's page offers (`PageLink.printedPage(inCatalogue:volumeFile:)`,
        /// FRUS-Explorer#2107); absent where it offers none.
        public var printedPage: String?
    }

    /// `person`, `gloss`, `document`, `page`, `volume`, `indexEntry`, `external`, `unresolved` or
    /// `brokenReference`.
    public var kind: String
    /// The link, as the page wrote it.
    public var href: String
    /// The person or term the link names, as decoded; for `person` and `gloss`.
    public var ref: String?
    /// The volume's entry for it; absent when the volume's list has none.
    public var person: Person?
    /// For a person the volume's list has, how many indexed documents mention them; absent while no
    /// index is served.
    public var mentionCount: Int?
    /// Where they are mentioned at all, the card's line, the kit's `ReaderCopy.personMentionCount` (Copy-6m), "Mentioned
    /// in 120 indexed documents"; absent for none, where the app's card says it found none.
    public var mentionLine: String?
    public var term: Term?
    /// The reference's target, as the TEI gives it; for `document`, `page`, `volume`, `indexEntry`,
    /// `unresolved` and `brokenReference`.
    public var target: String?
    public var destination: Destination?
    /// The index's entry a "See" reference names; for `indexEntry`.
    public var indexEntry: IndexEntry?
    /// Whether the destination is on the page the link is in, which the reader shows in place, as
    /// the app does: a note of the document the link is in, or an entry of an index of the volume
    /// the link is in, which every such reference in the corpus names. An anchor of an index entry's
    /// shape is answered so whether or not the index holds it, as the app reads it: the page then
    /// finds no such item, and nothing moves.
    public var inPlace: Bool?
    public var volume: DestinationVolume?
    /// The arabic page a page reference names, and the page's volume; for `page`, whose links to a page of the front
    /// matter (`#pg_III`) and to a break named by its id give the volume alone. Its `destination` is the document or
    /// division the kit's `PageLink` lands on: for a volume the served index holds, the document its page ranges place
    /// on the page, else the division that begins on it or prints it, and from a line of the volume's Contents what
    /// begins on the page first; else the document the bundled page map names there. Where `PageLink` opens the volume
    /// instead, `volumeId` names it, and `followedPage` says why.
    public var page: Int?
    public var pageVolumeId: String?
    /// The volume the link opens: for `volume`, the one a reference to a whole volume names, as its
    /// target gives it; for `page`, the page's, when the kit's `PageLink` names no document on
    /// the page: a volume the served index does not hold, or a page of one it holds that nothing
    /// opens. Its `volume` is what this server holds of it, absent for a volume outside the catalogue.
    public var volumeId: String?
    /// For `page`, when it opens its volume's page in Browse for a page it names: why, the page, and the printed page
    /// offered there.
    public var followedPage: FollowedPage?
    /// Where the volume `volumeId` names opens, as the kit's `WholeVolumeLink` sends it: `browse`,
    /// its page in Browse, for a volume the catalogue holds, or `web`, its page on history.state.gov,
    /// `url`; absent when the id can name neither.
    public var wholeVolumeLink: String?
    /// For `external`, the link's address; for `volume`, and for `page` when it opens the volume, the
    /// volume's page on history.state.gov (`FRUSCanonicalURL.volumeURL`), which the app opens for a
    /// volume outside its catalogue.
    public var url: String?
    /// The bundled index's account of an unresolved reference; for `brokenReference`, when it has one.
    public var brokenReference: BrokenReference?
}

extension ReaderLinkTarget: ResponseEncodable {}

/// The longest link the route takes, in UTF-8 bytes: far beyond any the kit writes.
let readerLinkMaximumLength = 2_048

enum ReaderLinkRoutes {
    /// The prefix the kit's serializer gives a note's entry in the page's list of footnotes
    /// (`FRUSRenderNodeHTMLSerializer`), before the note's key; the kit's `FootnoteLanding` script
    /// adds it to the key it is given.
    static let footnoteEntryPrefix = "fnote-"
    /// The prefix the kit's serializer gives the item of an index's entry, before the entry's
    /// `xml:id`; the kit's `IndexEntryLanding` script adds it to the id it is given.
    static let indexEntryPrefix = "ix-"

    static func add(to router: Router<APIRequestContext>, state: ServerState, provider: ServedIndexProvider,
                    reader: ReaderService, resources: ServerResources) {
        router.get("/api/v1/volumes/:volumeId/documents/:documentId/link") { request, context -> ReaderLinkTarget in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(["href"])
            guard let href = try query.single("href") else {
                throw APIProblem.invalidParameter("href", "is required: a link from the reader's page")
            }
            // A reader link's target is a few dozen characters; a longer one is refused before any
            // parse, so no request can make the kit's target patterns work on a long input.
            guard href.utf8.count <= readerLinkMaximumLength else {
                throw APIProblem.invalidParameter("href", "is longer than a reader link can be")
            }
            guard let url = URL(string: href), let link = FRUSURLScheme.readerLink(from: url) else {
                throw APIProblem.invalidParameter("href", "must be a frusexplorer:// person, gloss, doc or brokenref link")
            }
            let volumeId = try context.parameters.require("volumeId")
            let documentId = try context.parameters.require("documentId")
            guard resources.volume(volumeId) != nil else { throw APIProblem.volumeNotFound(volumeId) }
            var target = ReaderLinkTarget(kind: "", href: href)
            // The links work without an index; what only the index knows is left out without one.
            let served = try? await provider.servedIfReady()
            switch link {
            case .person(let ref):
                target.kind = "person"
                target.ref = ref
                if let person = try await reader.volume(volumeId).lookups.personsByRef[ref] {
                    target.person = .init(ref: person.ref, name: person.name, description: person.description,
                                          role: person.role, eraText: person.eraText)
                    if let served {
                        let count = await mentionCount(of: person.ref, in: volumeId, persons: served.persons)
                        target.mentionCount = count
                        target.mentionLine = count > 0 ? ReaderCopy.personMentionCount(count, locale: SearchItem.locale) : nil
                    }
                }
            case .gloss(let ref):
                target.kind = "gloss"
                target.ref = ref
                target.term = try await reader.volume(volumeId).lookups.termsByRef[ref].map {
                    .init(ref: $0.ref, term: $0.term, definition: $0.definition)
                }
            case .brokenReference(let raw):
                target.kind = "brokenReference"
                target.target = raw
                target.brokenReference = resources.brokenRefs.degradableInfo(sourceVolume: volumeId, rawTarget: raw).map {
                    .init(target: $0.target, reason: $0.reason, resolvedVolume: $0.resolvedVolume, resolvedAnchor: $0.resolvedAnchor)
                }
            case .crossReference(let raw, let hrefVolume, let citing):
                target.target = raw
                // The app resolves with the link's own volume, then falls back to the one it is in.
                switch FRUSURLScheme.resolveCrossRefTarget(raw, volumeId: hrefVolume) {
                case .document(let otherVolume, let otherDocument):
                    target.kind = "document"
                    try await land(&target, volumeId: otherVolume ?? volumeId, documentId: otherDocument, anchor: nil,
                                   from: (volumeId, documentId), state: state, reader: reader, resources: resources)
                case .footnote(let otherVolume, let otherDocument, let anchor):
                    target.kind = "document"
                    try await land(&target, volumeId: otherVolume ?? volumeId, documentId: otherDocument, anchor: anchor,
                                   from: (volumeId, documentId), state: state, reader: reader, resources: resources)
                case .page(let otherVolume, let page):
                    // Where the kit's `PageLink` sends a link to a printed page, as both of the app's
                    // readers ask it, with the volumes the served index holds as the device's: for a
                    // volume it holds, the document its page ranges place on the page, of several the
                    // one the footnote around the link names (`citing`), else the division that begins
                    // on the page (L39), else the one that prints it (L72); else the document the
                    // bundled page map names there; else, for a volume it does not hold, the volume,
                    // as a link to the whole volume opens it, which names the page; and for a volume it
                    // holds whose page nothing opens, the volume's page in Browse, which says so.
                    let pageVolume = otherVolume ?? volumeId
                    target.kind = "page"
                    target.page = page
                    target.pageVolumeId = pageVolume
                    // A line of the volume's own Contents opens what begins on its page, before a document
                    // the page is printed in (FRUS-Explorer#2074, L72): the readers ask the structure of
                    // the section they show, when the page is in its volume, as the index stores it.
                    var fromContents = false
                    if pageVolume == volumeId,
                       let structure = try? await served?.pipeline.cachedVolumeStructure(forVolumeId: volumeId) {
                        fromContents = structure.isContents(sectionId: documentId)
                    }
                    try await follow(await PageLink.destination(page: page, volumeId: pageVolume, citing: citing,
                                                                onDevice: Self.holds(served, pageVolume),
                                                                store: served?.pages, map: { resources.citedPages },
                                                                fromContents: fromContents),
                                     into: &target, from: (volumeId, documentId), state: state, reader: reader,
                                     resources: resources)
                case .romanPage(let otherVolume, let page):
                    // A page of the front matter, numbered in Roman numerals (`#pg_III`, L39), as a volume's
                    // Contents links its Preface and its lists: where the kit's `PageLink` sends it, the
                    // document or section that begins on the page or prints it, for a volume the served
                    // index holds, and otherwise the volume, which names no page.
                    let pageVolume = otherVolume ?? volumeId
                    target.kind = "page"
                    target.pageVolumeId = pageVolume
                    try await follow(await PageLink.destination(romanPage: page, volumeId: pageVolume,
                                                                onDevice: Self.holds(served, pageVolume),
                                                                store: served?.pages),
                                     into: &target, from: (volumeId, documentId), state: state, reader: reader,
                                     resources: resources)
                case .pageAnchor(let otherVolume, let anchor):
                    // A page break named by its id alone (`#pg-seq-299-chart-1`, a chart printed with no
                    // page number, #2075, L72): where the kit's `PageLink` sends it, what holds the break,
                    // for a volume the served index holds, and otherwise the volume, which names no page.
                    let pageVolume = otherVolume ?? volumeId
                    target.kind = "page"
                    target.pageVolumeId = pageVolume
                    try await follow(await PageLink.destination(pageAnchor: anchor, volumeId: pageVolume,
                                                                onDevice: Self.holds(served, pageVolume),
                                                                store: served?.pages),
                                     into: &target, from: (volumeId, documentId), state: state, reader: reader,
                                     resources: resources)
                case .volume(let otherVolume):
                    // A whole volume (joshbotts/FRUS-Explorer#1603).
                    target.kind = "volume"
                    await openVolume(otherVolume, into: &target, state: state, reader: reader, resources: resources)
                case .indexEntry(let otherVolume, let anchor):
                    // An entry of a back-of-volume index, which a "See" reference names
                    // (joshbotts/FRUS-Explorer#1875). Every such reference in the catalogue's volumes
                    // sits in the index that holds its entry, so the app's readers scroll the page on
                    // screen to it and open nothing, and leave alone one that names another volume's
                    // index, which the corpus does not have: `inPlace` is that test.
                    let entryVolume = otherVolume ?? volumeId
                    target.kind = "indexEntry"
                    target.indexEntry = .init(volumeId: entryVolume, anchor: anchor, elementId: indexEntryPrefix + anchor)
                    target.inPlace = entryVolume == volumeId
                case .external(let url):
                    target.kind = "external"
                    target.url = url.absoluteString
                case .unresolved:
                    target.kind = "unresolved"
                }
            }
            return target
        }
    }

    /// Whether the served index holds `volumeId`, which a page link reads as the app reads a volume on the device.
    private static func holds(_ served: ServedIndex?, _ volumeId: String) -> Bool {
        (served?.corpus.documentsByVolume[volumeId] ?? 0) > 0
    }

    /// Goes where a page link's `PageLink` says, as the app's readers' `follow(_:printedPage:)` does: a document or a
    /// division, which lands as a cross-reference's does, or the volume, as a link to the whole volume opens it, with
    /// why the link opened it and the page it names (the app's `FollowedPageLink`) and the printed page the volume's page
    /// offers (`PageLink.printedPage(inCatalogue:volumeFile:)`, FRUS-Explorer#2107), from this server's copy of the
    /// volume's TEI, as the app reads the device's. A volume the link names no page of, a page of the front matter
    /// or a break of a volume the index does not hold, opens with no reason, as the app's does.
    private static func follow(_ link: PageLink, into target: inout ReaderLinkTarget,
                               from origin: (volumeId: String, documentId: String), state: ServerState,
                               reader: ReaderService, resources: ServerResources) async throws {
        let opened: String
        switch link {
        case .document(let landingVolume, let landingDocument):
            try await land(&target, volumeId: landingVolume, documentId: landingDocument, anchor: nil,
                           from: origin, state: state, reader: reader, resources: resources)
            return
        case .volume(let landingVolume, let page):
            opened = landingVolume
            target.followedPage = page.map { .init(reason: "notIndexed", page: String($0)) }
        case .unopenedPage(let landingVolume, let page):
            opened = landingVolume
            target.followedPage = .init(reason: "unopened", page: page)
        }
        await openVolume(opened, into: &target, state: state, reader: reader, resources: resources)
        // Browse alone says why the link brought the reader there: a volume outside the catalogue opens on
        // history.state.gov, and the app keeps no followed page for it.
        guard target.wholeVolumeLink == "browse" else {
            target.followedPage = nil
            return
        }
        // As the app's `FollowedPageLink.printedPageSource` reads it: the catalogue publishes the volume where its entry
        // is the manifest's, not a side-loaded volume's, which the site may not have; and the file, read, mapped, only
        // for a page of a volume the index holds that nothing opens, is this server's copy.
        let entry = resources.volume(opened)
        target.followedPage?.printedPage = await link.printedPage(
            inCatalogue: entry != nil && entry?.provenance != .sideloaded,
            volumeFile: ReaderService.teiFile(for: opened, in: reader.volumesDirectory))?.absoluteString
    }

    /// Fills in a cross-reference's destination: where it lands, whether that is a note in the
    /// document the link is in, and what this server holds of the destination's volume.
    private static func land(_ target: inout ReaderLinkTarget, volumeId: String, documentId: String, anchor: String?,
                             from origin: (volumeId: String, documentId: String), state: ServerState,
                             reader: ReaderService, resources: ServerResources) async throws {
        // The kit's key for a note, and the prefix its serializer gives the note's entry in the list
        // of footnotes (FRUSRenderNodeHTMLSerializer), so the frame's fragment lands on it.
        target.destination = .init(
            volumeId: volumeId, documentId: documentId, footnoteAnchor: anchor,
            footnoteElementId: anchor.map { footnoteEntryPrefix + FRUSRenderNode.footnoteDOMKey(id: $0, sequentialNumber: 0) },
            canonicalURL: FRUSCanonicalURL.string(volumeId: volumeId, documentId: documentId))
        target.inPlace = anchor != nil && volumeId == origin.volumeId && documentId == origin.documentId
        target.volume = await describe(volumeId, state: state, reader: reader, resources: resources)
    }

    /// Fills in where a link that opens a volume goes, as the kit's `WholeVolumeLink` sends it: the
    /// volume's page in Browse when the catalogue holds it, else its page on history.state.gov,
    /// whose address the kit gives (`FRUSCanonicalURL.volumeURL`), with what this server holds of it.
    private static func openVolume(_ volumeId: String, into target: inout ReaderLinkTarget, state: ServerState,
                                   reader: ReaderService, resources: ServerResources) async {
        target.volumeId = volumeId
        target.volume = await describe(volumeId, state: state, reader: reader, resources: resources)
        target.url = FRUSCanonicalURL.volumeURL(volumeId: volumeId)?.absoluteString
        switch WholeVolumeLink.destination(for: volumeId, inCatalogue: resources.volume(volumeId) != nil) {
        case .browse?:
            target.wholeVolumeLink = "browse"
        case .web(let url)?:
            target.wholeVolumeLink = "web"
            target.url = url.absoluteString
        case nil:
            break
        }
    }

    /// What this server holds of a volume; nil for one outside the catalogue.
    private static func describe(_ volumeId: String, state: ServerState, reader: ReaderService,
                                 resources: ServerResources) async -> ReaderLinkTarget.DestinationVolume? {
        guard let entry = resources.volume(volumeId) else { return nil }
        let indexed = (await state.index?.documentsByVolume[volumeId] ?? 0) > 0
        return .init(title: entry.displayTitle,
                     teiAvailable: ReaderService.teiFile(for: volumeId, in: reader.volumesDirectory) != nil,
                     indexed: indexed)
    }

    /// How many indexed documents mention a person, as the app's person card counts them
    /// (`DocumentViewModel.loadPersonMentionCount`, app code, which this mirrors): the count of the
    /// person's rollup across the corpus when they belong to one, else their documents in this
    /// volume. Each count is the kit's (`PersonMentionStore`); 0 when the index has neither.
    static func mentionCount(of ref: String, in volumeId: String, persons: PersonMentionStore) async -> Int {
        if let rollup = try? await persons.rollupEntry(forVolumeId: volumeId, ref: ref) { return rollup.mentionCount }
        return (try? await persons.documentCount(volumeId: volumeId, ref: ref)) ?? 0
    }
}
