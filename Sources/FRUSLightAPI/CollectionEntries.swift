// A collection's entries (PLAN's S18d), changed as the app's editors change them, each rule
// CollectionEditing's, over the values the store's rows map to: documents added by Add Documents and
// by the Add to Collection picker; a section heading, a note block or an apparatus block added from
// the editor's Add menu; a frozen excerpt of a selection, the reader's Excerpt, or of highlights, Add
// Highlighted Passages and the inspector's Insert as Excerpt; an entry's text, formatting and
// overrides, and a document's notes and highlights included or not, as the row and the inspector
// write them; a row deleted, a heading alone or with its section; a section indented or outdented; a
// row moved, a heading taking its section; Sort by Date across the collection or within its sections;
// and the inspector's view of a document or a section. From PLAN's S18f, the inspector's headnote card,
// which writes the researcher's headnote as the app's card writes one, a draft of the entry's own, and
// shows an imported one with who wrote it; and Summary only refused for a document with no summary
// stored, with the app's reason. From PLAN's S33c, a document's and a section's settings as the app's
// two steps left them (FRUS-Explorer#2053, #2058, #2099, #2144 and #2178): each choice's first item
// says what it follows, a section's sheet sets its headnote default and a document its date line, the
// headnote card's Write Your Own saves the compiler's own and every save is stamped with its writer, its
// chip names whose headnote it is, the Title override's placeholder is the plain citation in the
// collection's style, and step 1's lists of the rows that set their own are cleared from there.

import FRUSCoreKit
import FRUSLightCore
import FRUSRichText
import Foundation
import Hummingbird
import SourceNoteKit
import Synchronization

/// A collection after a change that added entries, with the ids of those it added, in order.
public struct CollectionEdit: Codable, Equatable, Sendable, ResponseEncodable {
    public var collection: CollectionDetail
    public var entryIds: [String]
}

/// What a *Sort by Date* did (`CollectionDateSort`, L173): the collection as it then stands, the line that says it, and what
/// its *Undo* sends back, none where the documents were in date order already.
public struct CollectionDateSortEdit: Codable, Equatable, Sendable, ResponseEncodable {
    public var collection: CollectionDetail
    /// "Sorted 5 documents by date. That moved 3 of them to another section.", or that nothing moved.
    public var sentence: String
    public var undo: CollectionDateSortOrders?
}

/// What each document entry at Selected passages prints (L46), read as the app's rows read it (`EntryPassagesChip`),
/// for the editor's rows' chips, in the collection's order.
public struct CollectionPassages: Codable, Equatable, Sendable, ResponseEncodable {
    public var entries: [Entry]

    public struct Entry: Codable, Equatable, Sendable {
        public var entryId: String
        /// The chip's words and what it says in full.
        public var passages: CollectionDetail.PassagesChip
    }
}

/// What the entry inspector shows of a document entry, or of a heading's section defaults.
public struct EntryInspector: Codable, Equatable, Sendable, ResponseEncodable {
    public var entryId: String
    /// `document` or `heading`, the two kinds the inspector opens for.
    public var kind: String
    /// A heading's title, or the kit's `CollectionEditorNaming.untitledSection` for one with none.
    public var sectionTitle: String?
    public var documentId: String
    public var volumeId: String
    /// The index's header, where the server has it.
    public var header: String?
    public var volumeTitle: String?
    /// What the export's heading falls back to with no title override, the override's placeholder
    /// (`titlePlaceholder(citation:volumeTitle:volumeId:documentId:)`): the citation in the collection's
    /// style, without the exporters' italic marks, else the volume's title and the document's id.
    public var derivedTitle: String?
    /// The document's notes, the last changed first, each with whether the entry includes it.
    public var notes: [NoteChoice]
    /// The document's highlights, the oldest first, each with whether the entry includes it.
    public var highlights: [HighlightChoice]
    /// The names of the tags on the document and on its notes, sorted.
    public var tags: [String]
    /// The summary the inspector shows: one made with the collection's prompt, else the first stored.
    public var summary: ShownSummary?
    /// What each of the entry's choices follows where it sets none (L44): its first item's words
    /// (`CollectionOwnSettings.followedWords`), *Follow the section: On* or *Follow the collection: Full
    /// document*, by `CollectionSetting` raw value, for each setting a section or a document sets for
    /// itself. A section's choice follows the sections around it, a document's the sections it is in.
    public var follows: [String: String]
    /// For a document: whether the headnote it follows is on, its section's headnote default (L43) else
    /// the collection's, which shows the headnote card where it sets none of its own.
    public var followsHeadnote: Bool?
    /// The document's excerpts in this collection, in order.
    public var excerpts: [Excerpt]
    /// The document's archival source note, where the index has one.
    public var sourceNote: String?
    /// Whether the document has a summary stored that is no draft, for a document: only then is its
    /// Summary only offered, since the server writes none (PLAN's S18f).
    public var summaryOnlyOffered: Bool?
    /// The summary the headnote card shows, for a document: `currentHeadnoteSummary`, absent for none.
    public var headnote: Headnote?
    /// For a document: whose headnote Edit's save is (`headnoteSaveAuthorship(seedAuthorship:startedBlank:)`
    /// over the card's text, L83), a `SummaryAuthorship` raw value: `aiEdited` over Apple Intelligence's
    /// text or an edit of it, where Write Your Own is offered and the editor says so; else `userWritten`.
    public var headnoteEditAuthorship: String?
    /// For a document at Selected passages, its own depth or the one it follows (L46; `isAtPassagesDepth`): what it
    /// prints of its passages; absent at another depth.
    public var passages: Passages?

    /// What a document at Selected passages prints (L46), as its settings say it under its highlights.
    public struct Passages: Codable, Equatable, Sendable {
        /// The passages a collection file brought, which the entry keeps (the owner's answer 8), in the file's order.
        public var fromFile: [FilePassage]
        /// Whether the file's passages print (`importedPassagesPrint`): no highlight of the document is chosen.
        public var fromFilePrints: Bool
        /// What the export prints of the document and why (`CollectionSelectedPassages.sentence(_:)`).
        public var sentence: String
        /// Whether a passage is left out because its words are not found, which the sentence is shown in orange for.
        public var notFound: Bool
    }

    /// A passage a collection file brought (`importedPassagesRows`).
    public struct FilePassage: Codable, Equatable, Sendable {
        public var text: String
        /// Its colour, the kit's `HighlightColor` raw value: yellow where it names none this build knows.
        public var colorTag: String
        /// Whether the export leaves it out (#2090, L113): only while the file's passages print, since a kept one is
        /// offered by no export.
        public var leftOut: Bool
    }

    public struct Headnote: Codable, Equatable, Sendable {
        public var summaryId: String
        /// Its text as stored.
        public var text: String
        /// As the card shows it, a structured summary's fields (the summary's `readerText`), and the text
        /// Edit opens on, `headnoteSeedText(_:)`, which is the reading's plain text.
        public var reading: SummaryReading
        /// Who wrote it, the kit's `SummaryAuthorship`, a missing one `aiGenerated`.
        public var authorship: String
        /// Whether it is a headnote draft, a collection's own, rather than one of the document's summaries.
        public var isDraft: Bool
        /// Whose headnote it is, as its export names the writer (L69; `HeadnoteWriterChip`), which the card's
        /// chip says.
        public var writer: Writer
    }

    /// The headnote card's chip (`HeadnoteWriterChip`): who wrote the headnote, and the line its export
    /// prints under it.
    public struct Writer: Codable, Equatable, Sendable {
        /// `HeadnoteWriterChip.Writer`'s case: `appleIntelligence`, `person`, `personFromDraft`,
        /// `unnamedFromDraft`, `yours` or `unnamed`.
        public var kind: String
        /// The person's name, for `person` and `personFromDraft`.
        public var name: String?
        /// The line an export prints under the headnote, in the collection's word for one
        /// (`CollectionAIAttribution.headnoteLabel(writer:label:)`), which the chip is read as; absent
        /// where it prints none.
        public var exportLine: String?
    }

    public struct NoteChoice: Codable, Equatable, Sendable {
        public var id: String
        /// Its first 60 characters, trimmed, or the inspector's "Untitled Note".
        public var preview: String
        /// The opening words of the preview, which name its checkbox (`openingWords(_:)`, #2006):
        /// *Include the note “…”*.
        public var opening: String
        public var included: Bool
    }

    public struct HighlightChoice: Codable, Equatable, Sendable {
        public var id: String
        public var colorTag: String
        /// Its passage, absent for one that stored none, which cannot be excerpted.
        public var text: String?
        /// The passage's opening words, which name its checkbox (`openingWords(_:)`, #2006): *Include
        /// the passage “…”*; absent with the passage, where the colour names it.
        public var opening: String?
        public var included: Bool
        /// Whether the export leaves out the passage it gives at Selected passages (`leavesOut(_:)`, #2090, L113): the
        /// highlight is one the document offers, and its words are not found in the document's text as it now reads.
        public var leftOut: Bool
    }

    public struct ShownSummary: Codable, Equatable, Sendable {
        /// Its text as stored.
        public var text: String
        /// Its prompt's name, while the user has the prompt.
        public var promptName: String?
        /// As the inspector's AI summary row shows it (`summaryPreview`, the summary's `readerText`):
        /// a structured summary's fields.
        public var reading: SummaryReading
    }

    public struct Excerpt: Codable, Equatable, Sendable {
        public var id: String
        public var text: String
    }
}

enum CollectionEntryRoutes {
    struct Documents: Decodable, Sendable {
        let documents: [Key]
    }

    struct Key: Decodable, Sendable {
        let volumeId: String
        let documentId: String
    }

    struct Block: Decodable, Sendable {
        let kind: String?
        let generatedBlockType: String?
    }

    /// A selection's excerpt, or highlights' excerpts.
    struct Excerpts: Decodable, Sendable {
        let volumeId: String?
        let documentId: String?
        let startOffset: Int?
        let endOffset: Int?
        let renderingVersion: String?
        let highlightIds: [String]?
    }

    struct Move: Decodable, Sendable {
        let entryId: String
        /// The entry the moved one goes before; none for the end.
        let before: String?
    }

    struct Sort: Decodable, Sendable {
        let scope: String
        /// The two orders of the last sort the page holds, if any: the next one is counted from the first of them while the
        /// second stands.
        let last: CollectionDateSortOrders?
    }

    /// A sort's *Undo*: the two orders its answer gave.
    struct SortUndo: Decodable, Sendable { let undo: CollectionDateSortOrders }

    struct Inclusion: Decodable, Sendable {
        let id: String
        let included: Bool
    }

    /// The headnote card's Save: the text the researcher wrote, and whether the editor opened blank, by
    /// Write Your Own (L83), rather than on the card's text, by Edit; absent for Edit.
    struct HeadnoteText: Decodable, Sendable {
        let text: String
        let startedBlank: Bool?
    }

    /// Step 1's *Clear* under a setting's list of the rows that set their own (L44): the setting, a
    /// `CollectionSetting` a section or a document sets, and the rows chosen, by id.
    struct OwnSettingsClear: Decodable, Sendable {
        let setting: String
        let entryIds: [String]
    }

    /// A change to one entry, each field absent to leave it: an override null to follow, a title
    /// override or a date line null or empty to clear it, and a heading's text refused as null.
    struct Change: Decodable, Sendable {
        var text: String?
        /// A note block's text with its runs, null for a plain edit.
        var prose: (text: String, runs: [RichTextRun]?)?
        var titleOverride: String?
        /// A document's date line (L43), which prints under a title of the reader's.
        var dateLine: String?
        var bodyDepthOverride: String??
        var applyHighlightsOverride: Bool??
        var includeNotesOverride: Bool??
        var includeSourceNoteOverride: Bool??
        var includeFootnotesOverride: Bool??
        var summaryPromptIdOverride: String??
        var includeRelatedDocuments: Bool??
        var includeHeadnote: Bool??
        /// A heading's headnote default for its section (L43), null to follow the sections around it.
        var headnoteDefault: Bool??
        var highlight: Inclusion?
        var note: Inclusion?
        var given: Set<String>

        static let fields: Set<String> = [
            "text", "runs", "titleOverride", "dateLine", "bodyDepthOverride", "applyHighlightsOverride", "includeNotesOverride",
            "includeSourceNoteOverride", "includeFootnotesOverride", "summaryPromptIdOverride", "includeRelatedDocuments",
            "includeHeadnote", "headnoteDefault", "highlight", "note",
        ]

        enum CodingKeys: String, CodingKey, CaseIterable {
            case text, runs, titleOverride, dateLine, bodyDepthOverride, applyHighlightsOverride, includeNotesOverride
            case includeSourceNoteOverride, includeFootnotesOverride, summaryPromptIdOverride, includeRelatedDocuments
            case includeHeadnote, headnoteDefault, highlight, note
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            given = Set(CodingKeys.allCases.filter { container.contains($0) }.map(\.rawValue))
            func nullable<T: Decodable>(_ key: CodingKeys) throws -> T?? {
                container.contains(key) ? .some(try container.decodeIfPresent(T.self, forKey: key)) : nil
            }
            if container.contains(.runs) {
                guard container.contains(.text) else {
                    throw DecodingError.dataCorrupted(.init(codingPath: [CodingKeys.runs], debugDescription: "runs come with the text they format."))
                }
                prose = (try container.decode(String.self, forKey: .text), try NoteFormatting.decodeRuns(from: container, forKey: .runs))
            } else if container.contains(.text) {
                text = try container.decode(String.self, forKey: .text)
            }
            titleOverride = container.contains(.titleOverride)
                ? (try container.decodeIfPresent(String.self, forKey: .titleOverride) ?? "") : nil
            dateLine = container.contains(.dateLine) ? (try container.decodeIfPresent(String.self, forKey: .dateLine) ?? "") : nil
            bodyDepthOverride = try nullable(.bodyDepthOverride)
            applyHighlightsOverride = try nullable(.applyHighlightsOverride)
            includeNotesOverride = try nullable(.includeNotesOverride)
            includeSourceNoteOverride = try nullable(.includeSourceNoteOverride)
            includeFootnotesOverride = try nullable(.includeFootnotesOverride)
            summaryPromptIdOverride = try nullable(.summaryPromptIdOverride)
            includeRelatedDocuments = try nullable(.includeRelatedDocuments)
            includeHeadnote = try nullable(.includeHeadnote)
            headnoteDefault = try nullable(.headnoteDefault)
            highlight = try container.decodeIfPresent(Inclusion.self, forKey: .highlight)
            note = try container.decodeIfPresent(Inclusion.self, forKey: .note)
        }
    }

    /// The fields each kind of entry takes: a section's title and its defaults, its headnote default
    /// among them (L43); a note block's text; a document's title override, date line, overrides,
    /// headnote and selections. An excerpt's passage is frozen (decision A9), and an apparatus block or
    /// an entry a newer build wrote has nothing to edit.
    static func editable(_ kind: CollectionEntryKind) -> Set<String> {
        let overrides: Set<String> = ["bodyDepthOverride", "applyHighlightsOverride", "includeNotesOverride",
                                      "includeSourceNoteOverride", "includeFootnotesOverride", "summaryPromptIdOverride",
                                      "includeRelatedDocuments"]
        switch kind {
        case .heading: return overrides.union(["text", "headnoteDefault"])
        case .prose: return ["text", "runs"]
        case .document: return overrides.union(["titleOverride", "dateLine", "includeHeadnote", "highlight", "note"])
        case .excerpt, .generated, .unrecognized: return []
        }
    }

    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources,
                    reader: ReaderService, provider: ServedIndexProvider) {
        let store = services.store
        let now = services.now
        // The documents a row's chip and a document's settings read at Selected passages (L46), parsed as an export
        // parses them and the most recent kept, so that a row read again after an edit parses nothing again.
        let parses = CollectionDocumentParses(reader: reader, resources: resources)

        /// The collection as the editor shows it.
        @Sendable func detail(_ rows: CollectionRows, _ space: SpaceID) async throws -> CollectionDetail {
            try await CollectionRoutes.detail(rows, for: space, in: store, resources: resources, provider: provider)
        }

        /// A change that adds entries, and the ids of those it made, in order, read inside its write, so
        /// that an entry another request added meanwhile is never among them.
        @Sendable func adding(_ id: String, for space: SpaceID, at time: Date, by change: RecordEdit,
                              _ edit: @escaping @Sendable (inout CollectionExport) throws -> Void) async throws -> (CollectionRows, [String]) {
            let made = Mutex<[String]>([])
            let rows = try await CollectionRoutes.changed(id, for: space, in: store, at: time, by: change) { collection in
                let held = Set(collection.entries.map(\.id))
                try edit(&collection)
                let ids = collection.entries.filter { !held.contains($0.id) }.map(\.id.uuidString)
                made.withLock { $0 = ids }
            }
            return (rows, made.withLock { $0 })
        }

        // Add Documents' add, `CollectionDocumentDiscovery.appendEntries`: at the end, in the order
        // chosen, a document the collection holds added again.
        me.post("collections/:collectionId/documents") { request, context -> CollectionEdit in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(Documents.self, from: request, fields: ["documents"],
                                                 limit: UserDataServices.noteBodyLimit)
            let documents = try keys(body.documents, resources: resources)
            let time = UserStoreDate.rounded(now())
            let (rows, made) = try await adding(id, for: access.space, at: time, by: try access.edit(request, at: time)) { collection in
                guard CollectionEditing.appendEntries(documents, to: &collection, at: time) else { throw CollectionRoutes.smart() }
            }
            return CollectionEdit(collection: try await detail(rows, access.space), entryIds: made)
        }
        // The Add to Collection picker's add of one document: nothing again for one it holds.
        me.post("collections/:collectionId/document") { request, context -> CollectionAddResult in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(Key.self, from: request, fields: ["volumeId", "documentId"])
            guard let document = try keys([body], resources: resources).first else { throw CollectionRoutes.notFound(id) }
            let time = UserStoreDate.rounded(now())
            let took = Mutex(false)
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time)) { collection in
                guard CollectionEditing.takesHandAddedEntries(collection) else { throw CollectionRoutes.smart() }
                let added = CollectionEditing.appendToCollection(document, to: &collection, at: time)
                took.withLock { $0 = added }
            }
            return CollectionAddResult(added: took.withLock { $0 },
                                       collection: CollectionListItem(try CollectionRoutes.values(rows), version: rows.collection.version))
        }
        // The Add menu's Add Section Heading and Add Note Block, `appendBlock(kind:)`, and its Apparatus
        // items, `addGeneratedEntry(type:)`, which a smart collection takes too: the kit's nine, each at its
        // usual place since PLAN's S33b.
        me.post("collections/:collectionId/blocks") { request, context -> CollectionEdit in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(Block.self, from: request, fields: ["kind", "generatedBlockType"])
            let time = UserStoreDate.rounded(now())
            let added: (rows: CollectionRows, made: [String])
            switch (body.kind, body.generatedBlockType) {
            case (let kind?, nil):
                guard let block = CollectionEntryKind(rawValue: kind), [.heading, .prose].contains(block) else {
                    throw CollectionRoutes.invalidField("kind", "\(kind) is no block the Add menu adds: heading or prose.")
                }
                added = try await adding(id, for: access.space, at: time, by: try access.edit(request, at: time)) { collection in
                    guard CollectionEditing.appendBlock(block, to: &collection, at: time) != nil else { throw CollectionRoutes.smart() }
                }
            case (nil, let raw?):
                guard let type = CollectionGeneratedBlockType(rawValue: raw) else {
                    let names = CollectionGeneratedBlockType.allCases.map(\.rawValue)
                    throw CollectionRoutes.invalidField("generatedBlockType", "\(raw) is no apparatus block: \(names.joined(separator: ", ")).")
                }
                added = try await adding(id, for: access.space, at: time, by: try access.edit(request, at: time)) { collection in
                    CollectionEditing.addGeneratedEntry(type, to: &collection, at: time)
                }
            default:
                throw CollectionRoutes.invalidField("kind", "a block is a kind, heading or prose, or a generatedBlockType, and not both.")
            }
            return CollectionEdit(collection: try await detail(added.rows, access.space), entryIds: added.made)
        }
        // Excerpts: of the reader's selection, frozen from the page's own model as the app's
        // `selectionExcerptCapture` freezes one, with its offsets and version; or of highlights, as
        // `CollectionExcerpts.capture(from:)` takes one, in the order given. A smart collection takes none.
        me.post("collections/:collectionId/excerpts") { request, context -> CollectionEdit in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(Excerpts.self, from: request,
                                                 fields: ["volumeId", "documentId", "startOffset", "endOffset", "renderingVersion",
                                                          "highlightIds"])
            let captures: [CollectionEditing.ExcerptCapture]
            if let ids = body.highlightIds {
                guard body.volumeId == nil, body.documentId == nil, body.startOffset == nil, body.endOffset == nil,
                      body.renderingVersion == nil else {
                    throw CollectionRoutes.invalidField("highlightIds", "highlights' excerpts take no selection.")
                }
                let highlights = try await Blocking.run { try store.highlights(for: access.space.id) }
                captures = try ids.map { raw in
                    guard let highlight = highlights.first(where: { UserSearchText.uuidString($0.id) == UserSearchText.uuidString(raw) }) else {
                        throw APIProblem(.notFound, code: "HIGHLIGHT_NOT_FOUND", detail: "You have no highlight with the id \(raw).")
                    }
                    guard let capture = CollectionEditing.capture(from: exported(highlight)) else {
                        throw APIProblem(.conflict, code: "HIGHLIGHT_HAS_NO_PASSAGE",
                                         detail: "No stored passage text — open the document and re-create this highlight to excerpt it.")
                    }
                    return capture
                }
            } else {
                guard let volumeId = body.volumeId, let documentId = body.documentId, let start = body.startOffset,
                      let end = body.endOffset, let version = body.renderingVersion else {
                    throw CollectionRoutes.invalidField("body", "a selection's excerpt names its volumeId, documentId, startOffset, endOffset and renderingVersion.")
                }
                captures = [try await selectionCapture(volumeId: volumeId, documentId: documentId, start: start, end: end,
                                                       version: version, resources: resources, reader: reader, provider: provider)]
            }
            let time = UserStoreDate.rounded(now())
            let (rows, made) = try await adding(id, for: access.space, at: time, by: try access.edit(request, at: time)) { collection in
                guard CollectionEditing.appendExcerpts(captures, to: &collection, at: time) else { throw CollectionRoutes.smart() }
            }
            return CollectionEdit(collection: try await detail(rows, access.space), entryIds: made)
        }
        // A row moved, a heading with its section, through the kit's move: before the entry named, or to
        // the end. One the kit refuses, into its own section or onto itself, changes nothing, as the
        // editor's drop does.
        me.post("collections/:collectionId/move") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(Move.self, from: request, fields: ["entryId", "before"])
            let time = UserStoreDate.rounded(now())
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time)) { collection in
                let from = try index(of: body.entryId, in: collection)
                // An entry a newer build wrote offers nothing to do, as `UnrecognizedEntryRow` offers nothing.
                guard collection.entries[from].entryKind != .unrecognized else { throw unsupported() }
                let to = try body.before.map { try index(of: $0, in: collection) } ?? collection.entries.count
                CollectionEditing.move(from: from, to: to, in: &collection)
            }
            return try await detail(rows, access.space)
        }
        // Sort by Date, `CollectionEntryData.sortedByDate`: each document by its day in the index, else
        // its volume's first, across the collection or within each section; with what it did to the order, and what its
        // Undo takes (`CollectionDateSort`, PLAN's S42b).
        me.post("collections/:collectionId/sort") { request, context -> CollectionDateSortEdit in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(Sort.self, from: request, fields: ["scope", "last"], limit: UserDataServices.noteBodyLimit)
            guard let scope = CollectionEditing.DateSortScope(rawValue: body.scope) else {
                throw CollectionRoutes.invalidField("scope", "\(body.scope) is no scope: wholeCollection or withinSections.")
            }
            // Its days are the index's. While that is on its way, or a job has it to itself, the sort is refused, since every
            // document would be placed by its volume's days and said to be in date order.
            do { _ = try await provider.served() } catch let problem as APIProblem where problem.preparing == false {
                // A server with no index coming goes by the volumes' days, as the app does for a volume it hasn't indexed.
            }
            let manifest = resources.manifest
            /// The dates were read for other entries than the write found.
            struct Stale: Error {}
            for attempt in 1... {
                let held = try await CollectionRoutes.collection(id, of: access.space, in: store)
                let keys = held.entries.map { DocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }
                let read = Set(keys.map { "\($0.volumeId)/\($0.documentId)" })
                let dates = await CollectionRoutes.documentFacts(keys, provider: provider).compactMapValues(\.dateISO)
                let time = UserStoreDate.rounded(now())
                let made = Mutex<CollectionEditing.DateSort?>(nil)
                do {
                    let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time)) { collection in
                        guard collection.entries.allSatisfy({ read.contains("\($0.volumeId)/\($0.documentId)") }) else { throw Stale() }
                        let sort = CollectionEditing.sortByDate(scope, in: &collection, documentDates: dates, manifest: manifest,
                                                                after: body.last)
                        made.withLock { $0 = sort }
                    }
                    guard let sort = made.withLock({ $0 }) else { throw CollectionRoutes.notFound(id) }
                    return CollectionDateSortEdit(collection: try await detail(rows, access.space), sentence: sort.sentence,
                                                  undo: sort.changedOrder ? sort.orders : nil)
                } catch is Stale where attempt < 3 {
                    continue
                } catch is Stale {
                    throw APIProblem(.conflict, code: "COLLECTION_CHANGING",
                                     detail: "The collection kept changing while its documents' dates were read. Sort it again.")
                }
            }
            fatalError("unreachable: the loop returns or throws")
        }
        // Its Undo (`CollectionDateSort.undo(outline:in:)`): the order the sort found put back. One made from a version the
        // collection has moved past is refused before this is asked (S38d), and here one that names no version and finds
        // another order than the sort left, where the app's, whose line goes with the first change, does nothing.
        me.post("collections/:collectionId/sort/undo") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(SortUndo.self, from: request, fields: ["undo"], limit: UserDataServices.noteBodyLimit)
            let time = UserStoreDate.rounded(now())
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time)) { collection in
                guard CollectionEditing.undoSort(body.undo, in: &collection) else {
                    throw APIProblem(.conflict, code: "ORDER_CHANGED",
                                     detail: "This collection’s order has changed since it was sorted by date, so the sort can’t be undone.")
                }
            }
            return try await detail(rows, access.space)
        }
        // A row's edit and the inspector's: each field its kind takes, as the row's and the inspector's
        // bindings write them.
        me.patch("collections/:collectionId/entries/:entryId") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let entryId = try context.parameters.require("entryId")
            let body = try await JSONBody.decode(Change.self, from: request, fields: Change.fields, limit: UserDataServices.noteBodyLimit)
            let held = try await CollectionRoutes.collection(id, of: access.space, in: store)
            let entry = held.entries[try index(of: entryId, in: held)]
            let kind = entry.entryKind
            if let field = body.given.sorted().first(where: { !editable(kind).contains($0) }) {
                throw CollectionRoutes.invalidField(field, "a \(kind.rawValue) entry does not take it.")
            }
            if kind == .prose, body.given.contains("text"), body.prose == nil {
                throw CollectionRoutes.invalidField("runs", "required with a note block's text: its runs, or null for a plain one.")
            }
            if let text = body.text { _ = try CollectionRoutes.checked(text, "text") }
            if let title = body.titleOverride { _ = try CollectionRoutes.checked(title, "titleOverride") }
            if let dateLine = body.dateLine { _ = try CollectionRoutes.checked(dateLine, "dateLine") }
            let summaryOnly = CollectionBodyDepth.summaryOnly.rawValue
            // Summary only where a summary can be had: a document's own, a section's where the collection has
            // one, each refused with the app's reason.
            let summaryOnlyRefused: APIProblem?
            if body.bodyDepthOverride == .some(summaryOnly) {
                let summarized = try await CollectionRoutes.summarizedDocuments(of: access.space, in: store)
                if kind == .document {
                    summaryOnlyRefused = summarized.contains("\(entry.volumeId)/\(entry.documentId)") ? nil : CollectionRoutes.documentDepthNotOffered()
                } else {
                    summaryOnlyRefused = CollectionRoutes.summariesAvailable(held, summarized: summarized)
                        ? nil : CollectionRoutes.depthNotOffered(smart: held.savedSearchId != nil)
                }
            } else {
                summaryOnlyRefused = nil
            }
            let prompts = body.summaryPromptIdOverride != nil ? try await CollectionRoutes.promptIds(of: access.space, in: store) : []
            let document = DocumentKey(volumeId: entry.volumeId, documentId: entry.documentId)
            let highlightIds = body.highlight != nil
                ? try await documentHighlights(document, of: access.space, in: store).compactMap { UUID(uuidString: $0.id) } : []
            let noteIds = body.note != nil
                ? try await documentNotes(document, of: access.space, in: store).compactMap { UUID(uuidString: $0.id) } : []
            let time = UserStoreDate.rounded(now())
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time)) { collection in
                let at = try index(of: entryId, in: collection)
                var edited = collection.entries[at]
                if let text = body.text { edited.text = text }
                if let prose = body.prose {
                    let held = edited.richText.map { [UInt8]($0) }
                    let made = try NoteFormatting.body(prose.text, runs: prose.runs, stored: { NoteFormatting.links(of: held) }, isNew: false)
                    edited.text = made.text
                    edited.richText = made.richText.map { Data($0) }
                }
                // The inspector's bindings: an emptied field is none.
                if let title = body.titleOverride { edited.titleOverride = title.isEmpty ? nil : title }
                if let dateLine = body.dateLine { edited.dateLine = dateLine.isEmpty ? nil : dateLine }
                if let depth = body.bodyDepthOverride {
                    if let depth, CollectionRoutes.takenBodyDepth(depth) == nil {
                        throw CollectionRoutes.invalidField("bodyDepthOverride", "\(depth) is no body depth: full, summaryOnly, index or selectedPassages.")
                    }
                    // Offered by the kit's rule, as the collection's own is; an override the entry holds stands.
                    if depth == summaryOnly, edited.bodyDepthOverride != depth, let summaryOnlyRefused { throw summaryOnlyRefused }
                    edited.bodyDepthOverride = depth
                }
                if let value = body.applyHighlightsOverride { edited.applyHighlightsOverride = value }
                if let value = body.includeNotesOverride { edited.includeNotesOverride = value }
                if let value = body.includeSourceNoteOverride { edited.includeSourceNoteOverride = value }
                if let value = body.includeFootnotesOverride { edited.includeFootnotesOverride = value }
                if let value = body.includeRelatedDocuments { edited.includeRelatedDocuments = value }
                if let value = body.includeHeadnote { edited.includeHeadnote = value }
                if let value = body.headnoteDefault { edited.headnoteDefault = value }
                if let prompt = body.summaryPromptIdOverride {
                    edited.summaryPromptIdOverride = try CollectionRoutes.promptId(prompt, among: prompts, field: "summaryPromptIdOverride")
                }
                if let highlight = body.highlight {
                    guard let id = UUID(uuidString: highlight.id), highlightIds.contains(id) else {
                        throw CollectionRoutes.invalidField("highlight", "the document has no highlight of yours with the id \(highlight.id).")
                    }
                    // At the depth the document prints at with the rest of this change (L46).
                    var changed = collection
                    changed.entries[at] = edited
                    CollectionEditing.setHighlightIncluded(id, highlight.included, all: highlightIds,
                                                           atPassagesDepth: CollectionEditing.isAtPassagesDepth(at, in: changed),
                                                           in: &edited)
                }
                if let note = body.note {
                    guard let id = UUID(uuidString: note.id), noteIds.contains(id) else {
                        throw CollectionRoutes.invalidField("note", "the document has no note of yours with the id \(note.id).")
                    }
                    CollectionEditing.setNoteIncluded(id, note.included, all: noteIds, in: &edited)
                }
                collection.entries[at] = edited
            }
            return try await detail(rows, access.space)
        }
        // A row's delete: the one entry, a heading alone, its contents left. An entry a newer build wrote
        // offers nothing to do (`UnrecognizedEntryRow`).
        me.delete("collections/:collectionId/entries/:entryId") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let entryId = try context.parameters.require("entryId")
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()),
                                                          by: try access.edit(request, at: now())) { collection in
                let at = try index(of: entryId, in: collection)
                guard collection.entries[at].entryKind != .unrecognized else { throw unsupported() }
                CollectionEditing.deleteEntry(at: at, in: &collection)
            }
            return try await detail(rows, access.space)
        }
        // A heading's Delete Section, once the reader has said so.
        me.post("collections/:collectionId/entries/:entryId/delete-section") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let entryId = try context.parameters.require("entryId")
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()),
                                                          by: try access.edit(request, at: now())) { collection in
                let at = try index(of: entryId, in: collection)
                guard collection.entries[at].entryKind == .heading else { throw notAHeading(entryId) }
                CollectionEditing.deleteSection(at: at, in: &collection)
            }
            return try await detail(rows, access.space)
        }
        // A smart collection's Remove These Entries (`removeEntriesFromBeforeLink(of:outline:modelContext:)`): the
        // entries it leaves out, added before its link, with their headnote drafts, then the outline renumbered and
        // normalized, as `finishOutlineMutation()` leaves it; nothing for a collection that keeps them (S18f).
        me.post("collections/:collectionId/entries-from-before-link/remove") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()),
                                                          by: try access.edit(request, at: now())) { collection in
                let savedSearchId = collection.savedSearchId
                let kept = collection.entries.filter { !CollectionEditing.leavesOut($0.entryKind, savedSearchId: savedSearchId) }
                guard kept.count != collection.entries.count else { return }
                collection.entries = kept
                CollectionEditing.finishOutlineMutation(&collection.entries)
            }
            return try await detail(rows, access.space)
        }
        // A heading's Indent and Outdent, refused where the menu would not offer them.
        for (path, indent) in [("indent", true), ("outdent", false)] {
            me.post("collections/:collectionId/entries/:entryId/\(path)") { request, context -> CollectionDetail in
                try FormQuery(request.uri.query).refuseUnknown([])
                let access = try context.requireAccess()
                let id = try context.parameters.require("collectionId")
                let entryId = try context.parameters.require("entryId")
                let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()),
                                                          by: try access.edit(request, at: now())) { collection in
                    let at = try index(of: entryId, in: collection)
                    guard collection.entries[at].entryKind == .heading else { throw notAHeading(entryId) }
                    if indent {
                        guard CollectionEditing.canIndent(at, in: collection.entries) else {
                            throw APIProblem(.conflict, code: "OUTLINE_REFUSED",
                                             detail: "This heading cannot indent: a section nests at most \(CollectionOutline.maxLevel) deep, one level below the heading before it.")
                        }
                        CollectionEditing.indentSection(at: at, in: &collection.entries)
                    } else {
                        guard CollectionEditing.canOutdent(at, in: collection.entries) else {
                            throw APIProblem(.conflict, code: "OUTLINE_REFUSED", detail: "This heading is at the outline's first level already.")
                        }
                        CollectionEditing.outdentSection(at: at, in: &collection.entries)
                    }
                }
                return try await detail(rows, access.space)
            }
        }
        // The headnote card's Save, `commitHeadnote(seed:)` by `headnoteSave(draft:seedText:seedAuthorship:startedBlank:)`
        // (L83): the text trimmed, saved as a draft of the entry's own in place of the one it named; the compiler's own when
        // the editor opened blank, by Write Your Own, else as much Apple Intelligence's as the text Edit opened on; nothing
        // for no text or the card's own. The draft carries its writer's name, the collection's author line (L43). The card's
        // seed and the author line are read before the write and held to it, so a save another made meanwhile is read
        // again, three tries at most.
        me.put("collections/:collectionId/entries/:entryId/headnote") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let entryId = try context.parameters.require("entryId")
            let body = try await JSONBody.decode(HeadnoteText.self, from: request, fields: ["text", "startedBlank"],
                                                 limit: UserDataServices.noteBodyLimit)
            _ = try CollectionRoutes.checked(body.text, "text")
            for _ in 0..<3 {
                let heldRows = try await CollectionRoutes.rows(id, of: access.space, in: store)
                let held = try CollectionRoutes.values(heldRows)
                let at = try index(of: entryId, in: held)
                let entry = held.entries[at]
                guard entry.entryKind == .document else {
                    throw APIProblem(.conflict, code: "NOT_A_DOCUMENT", detail: "Only a document entry has a headnote.")
                }
                let seed = try await headnote(of: at, in: held, for: access.space, in: store)
                let prompt = Self.headnotePrompt(of: at, in: held)
                guard let save = CollectionEditing.headnoteSave(draft: body.text, seedText: CollectionEditing.headnoteSeedText(seed),
                                                                seedAuthorship: CollectionEditing.headnoteSeedAuthorship(seed),
                                                                startedBlank: body.startedBlank ?? false) else {
                    // Nothing to write, but a stale page is told so, as a change would be (S38d).
                    try access.edit(request, at: now()).check(.collection, id, at: heldRows.collection.version)
                    return try await detail(heldRows, access.space)
                }
                let time = UserStoreDate.rounded(now())
                let draft = CollectionEditing.headnoteDraft(save.text, authorship: save.authorship, of: entry, authorLine: held.authorLine,
                                                            at: time)
                let named = entry.headnoteSummaryId
                do {
                    let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time),
                                                                  addingSummaries: [draft],
                                                                  deletingSummaries: named.map { [$0] } ?? []) { collection in
                        let position = try index(of: entryId, in: collection)
                        // The seed was found by the summary the entry names, else by its prompt, and the writer named by the
                        // author line: any of them moved, it is read again.
                        guard collection.entries[position].headnoteSummaryId == named, Self.headnotePrompt(of: position, in: collection) == prompt,
                              collection.authorLine == held.authorLine else {
                            throw HeadnoteMoved()
                        }
                        collection.entries[position].headnoteSummaryId = draft.id
                    }
                    return try await detail(rows, access.space)
                } catch is HeadnoteMoved {
                    continue
                }
            }
            throw APIProblem(.conflict, code: "COLLECTION_CHANGING", detail: "The headnote kept changing while it was being saved. Try again.")
        }
        // Step 1's Clear under a setting's list of the rows that set their own (L44; `CollectionOwnSettingsList`): the
        // rows chosen go back to following, each one's own value for the setting cleared, as
        // `CollectionOwnSettings.clear(_:of:)` clears it; a row that no longer sets one, or has gone, is passed over.
        me.post("collections/:collectionId/own-settings/clear") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(OwnSettingsClear.self, from: request, fields: ["setting", "entryIds"])
            guard let setting = CollectionSetting(rawValue: body.setting), CollectionEditing.cascadingSettings.contains(setting) else {
                let names = CollectionEditing.cascadingSettings.map(\.rawValue).joined(separator: ", ")
                throw CollectionRoutes.invalidField("setting", "\(body.setting) is no setting a section or a document sets: \(names).")
            }
            let ids = Set(try body.entryIds.map { given in
                guard let entry = UUID(uuidString: given) else { throw CollectionRoutes.invalidField("entryIds", "\(given) is no entry's id.") }
                return entry
            })
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()),
                                                          by: try access.edit(request, at: now())) { collection in
                CollectionEditing.clear(setting, of: ids, in: &collection.entries)
            }
            return try await detail(rows, access.space)
        }
        me.get("collections/:collectionId/entries/:entryId/inspector") { request, context -> EntryInspector in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let entryId = try context.parameters.require("entryId")
            let collection = try await CollectionRoutes.collection(id, of: access.space, in: store)
            return try await inspector(of: try index(of: entryId, in: collection), in: collection, for: access.space, in: store,
                                       resources: resources, provider: provider, parses: parses)
        }
        // What each document at Selected passages prints (L46), for the editor's rows: each row's chip shows what its
        // entry offers until this is read, as the app's `EntryPassagesChip` shows it until it reads its document.
        me.get("collections/:collectionId/passages") { request, context -> CollectionPassages in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            return try await passages(of: collection, for: access.space, in: store, provider: provider, parses: parses)
        }
    }

    // MARK: - Selected passages (L46)

    /// What each document entry of a static collection at Selected passages prints, read as its export resolves it
    /// (`CollectionPassagesRead`), with the chip's words and what it says in full, in the collection's order. None for a
    /// smart collection, whose entries print nothing.
    static func passages(of collection: CollectionExport, for space: SpaceID, in store: any UserDataStore,
                         provider: ServedIndexProvider, parses: CollectionDocumentParses) async throws -> CollectionPassages {
        let read = passageEntries(of: collection)
        guard !read.isEmpty else { return CollectionPassages(entries: []) }
        let highlights = try await highlightsByDocument(of: space, in: store)
        let served = try? await provider.servedIfReady()
        var entries: [CollectionPassages.Entry] = []
        for index in read {
            let entry = collection.entries[index]
            let resolution = await CollectionPassagesRead.resolution(
                of: entry, highlights: highlights["\(entry.volumeId)/\(entry.documentId)"] ?? [], served: served, parses: parses)
            entries.append(.init(entryId: entry.id.uuidString, passages: .init(resolution)))
        }
        return CollectionPassages(entries: entries)
    }

    /// The positions of a static collection's document entries at Selected passages, their own depth or the one they
    /// follow, in order; none for a smart collection.
    static func passageEntries(of collection: CollectionExport) -> [Int] {
        guard collection.savedSearchId == nil else { return [] }
        let depths = CollectionEditing.bodyDepths(of: collection)
        return collection.entries.indices.filter {
            collection.entries[$0].entryKind == .document && depths[$0] == .selectedPassages
        }
    }

    /// The user's highlights as the export's records, by `volumeId/documentId`, in the store's order, but one whose id
    /// is no UUID, which no entry can choose.
    static func highlightsByDocument(of space: SpaceID, in store: any UserDataStore) async throws -> [String: [DocumentHighlightExport]] {
        let all = try await Blocking.run { try store.highlights(for: space.id) }
        var byDocument: [String: [DocumentHighlightExport]] = [:]
        for highlight in all where UUID(uuidString: highlight.id) != nil {
            byDocument["\(highlight.volumeId)/\(highlight.documentId)", default: []].append(exported(highlight))
        }
        return byDocument
    }

    // MARK: - The inspector

    /// The inspector's `load()`: for a heading, its section's title and what each of its section's
    /// defaults follows; for a document, its identity, the citation the title override stands in for,
    /// its notes and highlights with what the entry includes, the tags, the summary shown, what each of
    /// its choices follows, its excerpts here, its source note and its headnote card.
    static func inspector(of index: Int, in collection: CollectionExport, for space: SpaceID, in store: any UserDataStore,
                          resources: ServerResources, provider: ServedIndexProvider,
                          parses: CollectionDocumentParses) async throws -> EntryInspector {
        let entry = collection.entries[index]
        guard entry.entryKind == .heading || entry.entryKind == .document else {
            throw APIProblem(.conflict, code: "NOT_INSPECTABLE", detail: "The inspector opens for a document or a section heading.")
        }
        let prompts = try await Blocking.run { try store.prompts(for: space.id) }
        let follows = follows(of: index, in: collection, prompts: prompts)
        if entry.entryKind == .heading {
            let text = entry.text ?? ""
            return EntryInspector(entryId: entry.id.uuidString, kind: CollectionEntryKind.heading.rawValue,
                                  sectionTitle: text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                      ? CollectionEditorNaming.untitledSection : text,
                                  documentId: entry.documentId, volumeId: entry.volumeId, notes: [], highlights: [], tags: [],
                                  follows: follows, excerpts: [])
        }
        let document = DocumentKey(volumeId: entry.volumeId, documentId: entry.documentId)
        let notes = try await documentNotes(document, of: space, in: store)
        let highlights = try await documentHighlights(document, of: space, in: store)
        let (summaries, assigned, tags) = try await Blocking.run {
            (try store.summaries(of: document, for: space.id), try store.tags(of: document, for: space.id), try store.tags(of: space.id))
        }
        // The names of the tags on the document and on its notes (`ZoteroJSONExporter.fetchTagsAndNotes`).
        let names = Dictionary(tags.map { (UserSearchText.uuidString($0.id), $0.name) }, uniquingKeysWith: { first, _ in first })
        var tagNames = Set(assigned.map(\.name))
        for note in notes {
            for id in note.userTagIds { if let name = names[UserSearchText.uuidString(id)] { tagNames.insert(name) } }
        }
        // The summary shown: one with the collection's prompt, else the newest by the app's
        // `ranksAbove`, where the app takes the first its fetch returns, in no order it sets; no draft
        // and none empty.
        let shown = summaries.filter { !$0.responseText.isEmpty && !$0.isHeadnoteDraft }
        let collectionPrompt = collection.summaryPromptId?.uuidString
        let summary = collectionPrompt.flatMap { prompt in shown.first { UserSearchText.uuidString($0.promptId) == prompt } } ?? shown.first
        let facts = await CollectionRoutes.documentFacts([document], provider: provider)["\(document.volumeId)/\(document.documentId)"]
        let volume = resources.volume(entry.volumeId)
        let style = collection.citationStyle.flatMap(CitationStyle.init(rawValue:)) ?? .historyAtState
        let citation = await exportCitation(entry, volume: volume, style: style, provider: provider)
        let headnote = try await self.headnote(of: index, in: collection, for: space, in: store, stored: summaries)
        let headnoteWord = CollectionWording(json: collection.labelsJSON).text(for: .headnote)
        // L46: at Selected passages, what the document prints, read as its export resolves it, which marks each passage
        // the export leaves out (#2090, L113); its highlights as the export's records, each the passage it gives.
        let atPassagesDepth = CollectionEditing.isAtPassagesDepth(index, in: collection)
        let choices = highlights.compactMap { highlight in UUID(uuidString: highlight.id).map { ($0, highlight, exported(highlight)) } }
        let resolution = atPassagesDepth
            ? await CollectionPassagesRead.resolution(of: entry, highlights: choices.map(\.2), served: try? await provider.servedIfReady(),
                                                      parses: parses)
            : nil
        let importedPassagesPrint = CollectionEditing.importedPassagesPrint(entry, atPassagesDepth: atPassagesDepth)
        return EntryInspector(
            entryId: entry.id.uuidString, kind: CollectionEntryKind.document.rawValue, sectionTitle: nil,
            documentId: entry.documentId, volumeId: entry.volumeId, header: facts?.header, volumeTitle: volume?.displayTitle,
            derivedTitle: titlePlaceholder(citation: citation, volumeTitle: volume?.displayTitle ?? "", volumeId: entry.volumeId,
                                           documentId: entry.documentId),
            notes: notes.compactMap { note in
                guard let id = UUID(uuidString: note.id) else { return nil }
                let preview = notePreview(note.bodyText)
                return .init(id: id.uuidString, preview: preview, opening: openingWords(preview),
                             included: CollectionEditing.noteIncluded(id, in: entry))
            },
            highlights: choices.map { id, highlight, passage in
                let text = highlight.selectedText.isEmpty ? nil : highlight.selectedText
                let included = CollectionEditing.highlightIncluded(id, atPassagesDepth: atPassagesDepth, in: entry)
                // `leavesOut(_:)`: a highlight that is not offered is neither printed nor left out, whatever its words.
                return .init(id: id.uuidString, colorTag: highlight.colorTag, text: text, opening: text.map(openingWords),
                             included: included,
                             leftOut: atPassagesDepth && included
                                 && resolution?.leavesOut(CollectionSelectedPassages.Passage(passage)) == true)
            },
            tags: tagNames.sorted(),
            summary: summary.map {
                .init(text: $0.responseText, promptName: prompts[UserSearchText.uuidString($0.promptId)], reading: SummaryReading($0))
            },
            follows: follows,
            followsHeadnote: CollectionEditing.followed(.headnotes, of: index, in: collection).value as? Bool ?? false,
            excerpts: collection.entries.filter {
                $0.entryKind == .excerpt && $0.volumeId == entry.volumeId && $0.documentId == entry.documentId
            }.map { .init(id: $0.id.uuidString, text: $0.text ?? "") },
            // As the export asks for it (PLAN's S38a).
            sourceNote: SourceNoteParser.sourceNote(facts?.sourceNote, inVolume: entry.volumeId),
            summaryOnlyOffered: !shown.isEmpty,
            headnote: headnote.map {
                let authorship = $0.authorship.flatMap(SummaryAuthorship.init(rawValue:)) ?? .aiGenerated
                return .init(summaryId: $0.id, text: $0.responseText, reading: SummaryReading($0), authorship: authorship.rawValue,
                             isDraft: $0.isHeadnoteDraft,
                             writer: writer(CollectionEditing.HeadnoteWriterChip(authorship: authorship, storedName: $0.writerName,
                                                                                 authorLine: collection.authorLine,
                                                                                 headnoteWord: headnoteWord)))
            },
            headnoteEditAuthorship: CollectionEditing.headnoteSaveAuthorship(
                seedAuthorship: CollectionEditing.headnoteSeedAuthorship(headnote), startedBlank: false).rawValue,
            passages: resolution.map { resolution in
                .init(fromFile: CollectionEditing.importedPassages(of: entry).map { passage in
                          // #2090 (L113): only while the file's passages print; kept ones are offered by no export.
                          .init(text: passage.text, colorTag: passage.color.rawValue,
                                leftOut: importedPassagesPrint && resolution.leavesOut(passage))
                      },
                      fromFilePrints: importedPassagesPrint,
                      sentence: CollectionEditing.passagesSentence(resolution), notFound: resolution.notFound > 0)
            })
    }

    /// What each of the settings a section or a document sets for itself follows at the entry at `index`, its choice's
    /// first item (`followText(_:)`), by `CollectionSetting` raw value; a prompt named by the user's prompts, *Prompt
    /// not found* where they hold none by its id (`promptName(_:)`).
    static func follows(of index: Int, in collection: CollectionExport, prompts: [String: String]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: CollectionEditing.cascadingSettings.map { setting in
            (setting.rawValue, CollectionEditing.followedWords(setting, of: index, in: collection) { id in
                prompts[id.uuidString] ?? CollectionEditing.promptNotFound
            })
        })
    }

    /// The chip's answer: its writer's kind and name, and the line its export prints.
    static func writer(_ chip: CollectionEditing.HeadnoteWriterChip) -> EntryInspector.Writer {
        switch chip.writer {
        case .appleIntelligence: return .init(kind: "appleIntelligence", exportLine: chip.exportLine)
        case .person(let name): return .init(kind: "person", name: name, exportLine: chip.exportLine)
        case .personFromDraft(let name): return .init(kind: "personFromDraft", name: name, exportLine: chip.exportLine)
        case .unnamedFromDraft: return .init(kind: "unnamedFromDraft", exportLine: chip.exportLine)
        case .yours: return .init(kind: "yours", exportLine: chip.exportLine)
        case .unnamed: return .init(kind: "unnamed", exportLine: chip.exportLine)
        }
    }

    /// The summary an entry's headnote card shows, `currentHeadnoteSummary`: its own pick, read by its id,
    /// else one of `stored`, the document's, read here when none are given, under the entry's prompt, its
    /// own else what it follows.
    static func headnote(of index: Int, in collection: CollectionExport, for space: SpaceID, in store: any UserDataStore,
                         stored: [SummaryRecord]? = nil) async throws -> SummaryRecord? {
        let entry = collection.entries[index]
        let document = DocumentKey(volumeId: entry.volumeId, documentId: entry.documentId)
        let (chosen, summaries) = try await Blocking.run {
            (try entry.headnoteSummaryId.flatMap { try store.summary($0.uuidString, of: space.id) },
             try stored ?? store.summaries(of: document, for: space.id))
        }
        return CollectionEditing.currentHeadnoteSummary(chosen: chosen, stored: summaries, promptId: headnotePrompt(of: index, in: collection))
    }

    /// The prompt a headnote's seed is found by where the entry names none (`currentHeadnoteSummary`): its own, else
    /// the one it follows, its section's or the collection's.
    static func headnotePrompt(of index: Int, in collection: CollectionExport) -> UUID? {
        collection.entries[index].summaryPromptIdOverride ?? CollectionEditing.followed(.summaryPrompt, of: index, in: collection).value as? UUID
    }

    /// A headnote the card was written over that another save replaced before this one's write.
    struct HeadnoteMoved: Error {}

    /// `exportCitation(documentId:volumeId:manifestEntry:pipeline:style:)`: the citation the export's document heading
    /// falls back to, built as `CollectionContentResolver` builds it, from the manifest's volume and the printed number
    /// the index stores (`CitableDocumentNumber`), in the collection's style (L43), a Chicago or Turabian note naming the
    /// document by the heading and dateline the index stores; with the exporters' italic marks. Empty where the manifest
    /// lacks the volume.
    static func exportCitation(_ entry: CollectionEntryExport, volume: VolumeManifestEntry?, style: CitationStyle,
                               provider: ServedIndexProvider) async -> String {
        guard let volume else { return "" }
        let pipeline = try? await provider.servedIfReady()?.pipeline
        let printed = (try? await pipeline?.documentNumber(volumeId: entry.volumeId, documentId: entry.documentId)) ?? nil
        let heading = style == .historyAtState ? nil
            : (try? await pipeline?.documentHeadingsByKey([(volumeId: entry.volumeId, documentId: entry.documentId)]))?[
                "\(entry.volumeId)/\(entry.documentId)"]
        let metadata = FRUSDocumentMetadata(
            documentId: entry.documentId,
            documentNumber: CitableDocumentNumber.resolve(printed: printed, documentId: entry.documentId),
            header: heading?.header ?? "", dateline: heading?.dateline)
        return CitationItalics.underscored(style.makeFormatter().format(document: metadata, volume: FRUSVolumeMetadata(volume)))
    }

    /// `titlePlaceholder(citation:volumeTitle:volumeId:documentId:)`: the *Title override* field's placeholder, what the
    /// export's heading prints when the field is blank: the citation without the exporters' italic marks (#2084, L109),
    /// else the volume, by its title where the manifest has one, and the document's id.
    static func titlePlaceholder(citation: String, volumeTitle: String, volumeId: String, documentId: String) -> String {
        if !citation.isEmpty { return CitationPlainText.plain(citation) }
        let volume = volumeTitle.isEmpty ? volumeId : volumeTitle
        return "\(volume) — \(documentId)"
    }

    /// `openingWords(_:)`: the first eight words of `text`, with an ellipsis where it has more, which a note's or a
    /// highlight's checkbox is named by (#2006), so five notes are five checkboxes a screen reader tells apart.
    static func openingWords(_ text: String) -> String {
        let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        let opening = words.prefix(8).joined(separator: " ")
        return words.count > 8 ? opening + "…" : opening
    }

    /// A note's row in the inspector: its first 60 characters, trimmed, or "Untitled Note".
    static func notePreview(_ text: String) -> String {
        let trimmed = text.prefix(60).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled Note" : String(trimmed)
    }

    /// A document's notes, the last changed first, as the inspector lists them.
    static func documentNotes(_ document: DocumentKey, of space: SpaceID, in store: any UserDataStore) async throws -> [NoteRecord] {
        let notes = try await Blocking.run { try store.notes(of: document, for: space.id) }
        return notes.enumerated().sorted { a, b in
            let (x, y) = (a.element.lastModified ?? .distantPast, b.element.lastModified ?? .distantPast)
            return x != y ? x > y : a.offset < b.offset
        }.map(\.element)
    }

    /// A document's highlights, the oldest first, as the inspector lists them.
    static func documentHighlights(_ document: DocumentKey, of space: SpaceID,
                                   in store: any UserDataStore) async throws -> [HighlightRecord] {
        let highlights = try await Blocking.run { try store.highlights(of: document, for: space.id) }
        return highlights.enumerated().sorted { a, b in
            let (x, y) = (a.element.createdAt ?? .distantPast, b.element.createdAt ?? .distantPast)
            return x != y ? x < y : a.offset < b.offset
        }.map(\.element)
    }

    // MARK: - Helpers

    /// The documents a request names, each a manifest volume's and a document's id, at most the app's
    /// bulk limit (`CollectionDocumentDiscovery.bulkDocumentLimit`) at a time, refused over it in the Add to Collection
    /// picker's words (`CollectionPickerCopy.addFailureOverLimit`, the kit's since FRUS-Explorer#2202).
    static func keys(_ given: [Key], resources: ServerResources) throws -> [DocumentKey] {
        let limit = 1_000
        guard given.count <= limit else {
            throw CollectionRoutes.invalidField("documents", CollectionPickerCopy.addFailureOverLimit(count: given.count, limit: limit,
                                                                                                     locale: SearchItem.locale))
        }
        return try given.map { key in
            guard resources.volume(key.volumeId) != nil else { throw APIProblem.volumeNotFound(key.volumeId) }
            guard key.documentId.utf8.count <= 256, FRUSURLScheme.isSafeComponent(key.documentId) else {
                throw APIProblem.invalidParameter("documentId", "\(key.documentId) is not a document's id.")
            }
            return DocumentKey(volumeId: key.volumeId, documentId: key.documentId)
        }
    }

    /// The selection's excerpt: the passage the page's own model holds between its offsets, block-aware
    /// (`flatTextExcerpt`), with the offsets and the page's rendering version, refused as a highlight's
    /// selection is when the text has changed since the page was loaded.
    static func selectionCapture(volumeId: String, documentId: String, start: Int, end: Int, version: String,
                                 resources: ServerResources, reader: ReaderService,
                                 provider: ServedIndexProvider) async throws -> CollectionEditing.ExcerptCapture {
        let document = try keys([Key(volumeId: volumeId, documentId: documentId)], resources: resources)[0]
        guard start >= 0 else { throw CollectionRoutes.invalidField("startOffset", "must be 0 or more, not \(start).") }
        guard end > start else { throw CollectionRoutes.invalidField("endOffset", "must be after startOffset, \(start), not \(end).") }
        let page = try await HighlightRoutes.page(of: document, reader: reader, provider: provider, resources: resources)
        guard version == page.renderingVersion else {
            throw APIProblem(.conflict, code: "DOCUMENT_CHANGED",
                             detail: "renderingVersion: the document's text has changed since the page was loaded, from \(version) to \(page.renderingVersion). Load it again and select once more.")
        }
        guard end <= page.length else {
            throw CollectionRoutes.invalidField("endOffset", "the document's text has \(page.length) characters, so an excerpt ends at \(page.length) at most, not \(end).")
        }
        guard let text = flatTextExcerpt(from: page.model, start: start, end: end), !text.isEmpty else {
            throw CollectionRoutes.invalidField("endOffset", "the selection holds no text to excerpt.")
        }
        return CollectionEditing.ExcerptCapture(text: text, volumeId: volumeId, documentId: documentId, start: start, end: end,
                                                renderingVersion: page.renderingVersion, colorTag: nil)
    }

    /// A stored highlight as the export's record of it.
    static func exported(_ highlight: HighlightRecord) -> DocumentHighlightExport {
        DocumentHighlightExport(id: UUID(uuidString: highlight.id) ?? UUID(), volumeId: highlight.volumeId,
                                documentId: highlight.documentId, startOffset: highlight.startOffset, endOffset: highlight.endOffset,
                                colorTag: highlight.colorTag, noteId: highlight.noteId.flatMap(UUID.init(uuidString:)),
                                selectedText: highlight.selectedText, renderingVersion: highlight.renderingVersion,
                                createdAt: highlight.createdAt)
    }

    /// An entry's place in the collection's order, found by its id in any letter case.
    static func index(of entryId: String, in collection: CollectionExport) throws -> Int {
        let key = UserSearchText.uuidString(entryId)
        guard let index = collection.entries.firstIndex(where: { $0.id.uuidString == key }) else {
            throw APIProblem(.notFound, code: "ENTRY_NOT_FOUND", detail: "The collection has no entry with the id \(entryId).")
        }
        return index
    }

    static func notAHeading(_ entryId: String) -> APIProblem {
        APIProblem(.conflict, code: "NOT_A_HEADING", detail: "The entry \(entryId) is not a section heading.")
    }

    /// `UnrecognizedEntryRow`'s line, in a server's words: an entry a newer build wrote, which this one neither edits nor
    /// deletes. The row itself says so too (`copy.ts`'s `unrecognizedDetail`).
    static func unsupported() -> APIProblem {
        APIProblem(.conflict, code: "ENTRY_NOT_SUPPORTED", detail: "This server needs an update to show this entry.")
    }
}
