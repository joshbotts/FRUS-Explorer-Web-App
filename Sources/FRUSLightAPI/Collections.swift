// /api/v1/me/collections (PLAN's S18d): the user's collections and their editor. A collection is the
// research data export's record of it, `CollectionExport`, its rows written as the import writes a
// Mac's (`MacImport.collection`, `.entry`) and read as the export reads one (`ResearchExport`), so a
// collection made here travels in the JSON export as the Mac's does. Listed as the Collections tab
// lists them, the most recently changed first; made as the Mac's New Collection sheet makes one, named
// and in the project the user works in; read with its entries in their order, each with what the
// editor's row shows and the outline the kit derives (`CollectionOutline`); changed field by field as
// the editor commits each (`CollectionEditorCommit`); renamed as the list's Rename alert renames one;
// deleted with its entries and their headnote drafts; duplicated as `Collection.duplicate(in:)`; given
// a template's seven in step 1, with the choice's Undo (L44, PLAN's S33a), a template the user saved among them, which
// step 1 lists under the six (L47, PLAN's S33f; the templates' routes are CollectionTemplates.swift); given step 2's
// apparatus, by a shortcut, a block's tick or the one tap under its row, with the change's Undo (L44, PLAN's S33b); and
// listed in the Research rail's Collections section for a document it holds. The entries' routes are
// CollectionEntries.swift.

import FRUSCoreKit
import FRUSLightCore
import FRUSRichText
import Foundation
import Hummingbird
import Synchronization

/// A collection in the Collections list, and in the Add to Collection picker.
public struct CollectionListItem: Codable, Equatable, Sendable {
    public var id: String
    /// As it was saved.
    public var name: String
    /// What a row prints for it, the kit's `CollectionEditorNaming.listName(savedName:)`: the name
    /// trimmed, or "Untitled Collection".
    public var listName: String
    /// Its `.document` entries, `Collection.documentCount`.
    public var documentCount: Int
    /// What a row says of them, "1 document" or "1,234 documents": the kit's words (`CollectionScreenCopy.listRowCount`,
    /// FRUS-Explorer#2202, Copy-6m).
    public var countLine: String
    /// Whether it is linked to a saved search, a smart collection, whose row says so where an
    /// ordinary one counts its documents.
    public var isSmart: Bool
    /// The saved search it is linked to, which the question before that search is deleted names it by (S42a).
    public var savedSearchId: String?
    public var projectIds: [String]
    public var createdAt: String?
    public var lastModified: String?
    /// The collection's version, which the list's Rename and Delete name, and who made it and changed it last (S38d).
    public var version: RecordStamp

    init(_ collection: CollectionExport, version: RecordVersion) {
        self.version = RecordStamp(version)
        id = collection.id.uuidString
        name = collection.name
        listName = CollectionEditorNaming.listName(savedName: collection.name)
        documentCount = CollectionEditing.documentCount(collection.entries)
        countLine = CollectionScreenCopy.listRowCount(documentCount, locale: SearchItem.locale)
        isSmart = collection.savedSearchId != nil
        savedSearchId = collection.savedSearchId?.uuidString
        projectIds = collection.projectIds.map(\.uuidString)
        createdAt = collection.createdAt.map(UserStoreDate.text)
        lastModified = collection.lastModified.map(UserStoreDate.text)
    }
}

/// The user's collections, the most recently changed first.
public struct CollectionList: Codable, Equatable, Sendable, ResponseEncodable {
    public var total: Int
    public var items: [CollectionListItem]
}

/// One collection, as its editor shows it.
public struct CollectionDetail: Codable, Equatable, Sendable, ResponseEncodable {
    public var id: String
    public var name: String
    public var listName: String
    public var note: String?
    public var subtitle: String?
    public var authorLine: String?
    /// The introduction's plain text, and its formatting as the codec reads its RTF, null for none;
    /// `introductionFormattingKept` when the RTF holds what runs cannot carry, kept until it is edited.
    public var introductionText: String?
    public var introductionRuns: [RichTextRun]?
    public var introductionFormattingKept: Bool
    public var includeColophon: Bool
    public var includeProjectProvenance: Bool
    public var includeMethodAppendix: Bool
    public var projectIds: [String]
    public var savedSearchId: String?
    /// The linked saved search's name, which Collection settings' Smart Collection rows show; absent for
    /// none, or for a link to a search the user no longer has, "Saved search not found".
    public var savedSearchName: String?
    /// Whether the linked saved search filters by a tag the user has deleted since, which leaves it with no documents:
    /// the line under the link says so (L174). Absent where every tag it filters by is held.
    public var savedSearchTagDeleted: Bool?
    /// Whether it takes documents, headings, note blocks and passages by hand: not a smart one.
    public var takesHandAddedEntries: Bool
    /// The composition: a `CollectionBodyDepth`, the effective footnote flags, a `CollectionToCStyle`.
    public var defaultBodyDepth: String
    public var includeFootnotes: Bool
    public var includeSourceNote: Bool
    public var tocStyle: String
    public var applyHighlights: Bool
    public var includeNotes: Bool
    public var includeWordCloud: Bool
    public var defaultIncludeHeadnote: Bool
    public var summaryPromptId: String?
    /// Whether summaries can be had for it: whether one of its documents has a summary stored, since
    /// the server writes none. Summary only, and Summaries, are offered only then.
    public var summariesAvailable: Bool
    /// The body depths a picker offers, `CollectionBodyDepth.available(summariesAvailable:)`, Selected passages among
    /// them since S33d (`CollectionRoutes.offeredBodyDepths`).
    public var bodyDepths: [String]
    /// The body depths whose body prints no text (`CollectionBodyDepth.printsText`), Summary only and Index / outline:
    /// *Highlights in body*, which needs the text (L46), is dimmed at these. A depth the kit does not know reads as Full
    /// document, which prints it. The browser app reads them with the depth it shows, which a change sets before the
    /// server answers, as the app's switch reads its picker's binding.
    public var bodyDepthsWithoutText: [String]
    /// The templates offered, in the kit's order, each with whether it is in force: its seven step-1 settings the
    /// collection's (`CollectionPreset.matches`, L44).
    public var presets: [Preset]
    /// The templates the user saved (L47), which step 1 lists as *Your Templates* under the six, in the kit's order
    /// (`CollectionSavedTemplates.sorted`), each with its card's line and whether it is in force: its seven the
    /// collection's (`CollectionSavedTemplates.inForce`).
    public var savedTemplates: [SavedTemplate]
    /// Why *Save as Template…* is not offered, the kit's line under it (`CollectionSavedTemplates.saveRefusal(for:saved:)`):
    /// one of the six or a saved template has the collection's seven already. Absent where it is offered.
    public var saveRefusal: String?
    /// Step 1's row's words (`CollectionSavedTemplates.summary(of:saved:)`): the template in force, one of the six or a
    /// saved one, or *Like Full text as printed · 2 differ*.
    public var documentsSummary: String
    /// The line under step 1's templates for documents no template's, naming each setting that differs and its value
    /// (`CollectionDocumentsState.differencesSentence(_:)`); absent where a template is in force, one of the six or a
    /// saved one.
    public var documentsDifferences: String?
    /// Which line leads a document with no title of the author's, as step 1's *Opening* reads it: `volumeHeading`,
    /// else `citation`, which a collection with none reads as (L43).
    public var opening: String
    /// *See also* for the collection (L43): whether a document's *See also* line prints where neither it nor its
    /// section sets one.
    public var defaultIncludeRelatedDocuments: Bool
    /// The style every citation in the collection's exports prints in, a `CitationStyle` raw value: History at State
    /// for none, or for one this build does not know (L43).
    public var citationStyle: String
    /// *Between documents* (L48; PLAN's S33e): where the exports break the page between documents, a
    /// `CollectionDocumentBreak` raw value, `newPage` or `runOn`; absent for none, each format's own, which a value this
    /// build does not know reads as.
    public var documentBreak: String?
    /// *Page numbers in Word* (L48): whether the Word file numbers its pages, at the foot of each.
    public var pageNumbersInWord: Bool
    /// Step 2's row's words (`CollectionApparatusSettings.summary`, L44): the contents list's style, the word cloud where
    /// it prints, and the blocks the outline has a row of, *Contents by citation · Bibliography · Note on the Text*.
    public var apparatusSummary: String
    /// The block types the outline has a row of, in step 2's order (`CollectionApparatusSettings.orderedBlocks`): step
    /// 2's ticks, each a `CollectionGeneratedBlockType` raw value.
    public var apparatusBlocks: [String]
    /// The line of coverage of each block that has one, in step 2's order (L50;
    /// `CollectionApparatusRows.coverageLine(for:in:index:)`), which step 2 shows under the block's tick and the outline
    /// on its row: none where the collection's every volume gives the block, or it has no document, and none for a
    /// smart collection.
    public var blockCoverage: [BlockCoverage]
    /// Whether step 2 says under the Note on the Text's tick what the Note would say (L58;
    /// `CollectionApparatusStep.wantsNoteOnTheText(_:)`): a static collection with no Note, whose Note would have
    /// something to say.
    public var wantsNoteOnTheText: Bool
    /// *Suggested for…*'s templates, the one for these documents first (decision 168;
    /// `CollectionPreset.suggestionOrder(for:)`), each with its shortcut's name (`CollectionApparatusShortcut.title`).
    public var apparatusSuggestions: [ApparatusSuggestion]
    /// The one tap under step 2's row (decision 157; `CollectionApparatusSettings.offer(documents:apparatus:)`): where
    /// the collection's documents are a template's and it lacks part of that template's suggested set, the template
    /// and the tap's label, which lists every block it adds and the word cloud (`CollectionApparatusChange.addLabel`);
    /// absent where there is nothing to add.
    public var apparatusOffer: ApparatusOffer?
    /// *Wording*'s labels, in the kit's order (`CollectionWording.Label.allCases`), each with the app's word and the
    /// collection's own, absent for none.
    public var wording: [Wording]
    /// Step 1's *2 set their own* under each setting some of its sections or documents set for themselves (L44; the
    /// design's §4.2), in `CollectionSetting`'s order: the rows that do, in the outline's order, each named and with its
    /// value. A setting no row sets is absent.
    public var ownSettings: [OwnSetting]
    /// The user's summary prompts, which the Summary prompt pickers offer, by name.
    public var prompts: [Prompt]
    public var documentCount: Int
    /// The volumes of its documents the server cannot open, sorted: those its folder of volumes
    /// lacks, or outside the catalogue, whose documents the preview prints as citations, as the app's
    /// prints those of a volume not downloaded (PLAN's S18e); none for a smart collection.
    public var volumesNotHeld: [String]
    /// The preview's bar over them, the kit's `CollectionScreenCopy.previewMissingVolumes` (Copy-6m) in the server's
    /// words, "2 volumes not on this server"; absent for none.
    public var volumesNotHeldLine: String?
    public var entries: [Entry]
    public var createdAt: String?
    public var lastModified: String?
    /// The collection's version, which each of the editor's changes names, and who made it and changed it last (S38d):
    /// its entries and their headnote drafts are its parts, so that a change to any of them moves it on.
    public var version: RecordStamp

    public struct Preset: Codable, Equatable, Sendable {
        /// A `CollectionPreset` raw value.
        public var id: String
        public var active: Bool
    }

    /// A block's line of coverage (L50).
    public struct BlockCoverage: Codable, Equatable, Sendable {
        /// A `CollectionGeneratedBlockType` raw value.
        public var type: String
        public var line: String
    }

    /// One of *Suggested for…*'s templates (decision 168).
    public struct ApparatusSuggestion: Codable, Equatable, Sendable {
        /// A `CollectionPreset` raw value.
        public var template: String
        /// "Suggested for Summaries".
        public var title: String
    }

    /// Step 2's row's one tap (decision 157).
    public struct ApparatusOffer: Codable, Equatable, Sendable {
        /// The template whose suggested set the tap adds, a `CollectionPreset` raw value.
        public var template: String
        /// "Add Bibliography, Sources & Archives and the word cloud".
        public var label: String
    }

    /// One of *Wording*'s labels (`CollectionWording.Label`).
    public struct Wording: Codable, Equatable, Sendable {
        /// The label's name, as the stored map names it.
        public var label: String
        /// The app's word, which prints where the collection has none of its own.
        public var appWord: String
        /// The collection's own word (`CollectionWording.ownWord(for:)`).
        public var ownWord: String?
    }

    public struct Prompt: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
    }

    /// The rows that set one setting for themselves (`CollectionOwnSettings.rows(setting:in:)`), which step 1 counts
    /// under the setting and lists with *Clear*.
    public struct OwnSetting: Codable, Equatable, Sendable {
        /// A `CollectionSetting` raw value.
        public var setting: String
        /// "1 sets its own", "2 set their own" (`CollectionOwnSettings.countPhrase(_:)`).
        public var count: String
        public var rows: [OwnRow]
    }

    /// A row in a setting's list of the rows that set their own (`CollectionOwnSettingsList`).
    public struct OwnRow: Codable, Equatable, Sendable {
        public var entryId: String
        /// The row's name (`CollectionOwnSettings.rowName(_:headers:)`): a section's heading, a document's title or
        /// heading.
        public var name: String
        /// The value it sets, *On*, *Off*, a body depth's name or a prompt's
        /// (`CollectionOwnSettings.valueName(_:of:promptName:)`).
        public var value: String
    }

    /// One entry, as it is stored, with what its row shows and the outline's facts for it.
    public struct Entry: Codable, Equatable, Sendable {
        public var id: String
        /// The kit's reading of its kind (`CollectionEntryExport.entryKind`): `unrecognized` for one a
        /// newer build wrote.
        public var kind: String
        public var sortOrder: Int
        /// As stored; `depth` is the outline's, `CollectionOutline.resolvedDepths`.
        public var level: Int
        public var depth: Int
        public var documentId: String
        public var volumeId: String
        public var text: String?
        /// A note block's formatting, as the codec reads its RTF; null for none or for RTF it cannot
        /// read as the text, which `formattingKept` says is kept until the block is edited.
        public var runs: [RichTextRun]?
        public var formattingKept: Bool
        public var titleOverride: String?
        /// A document's date line (L43), which prints under a title of the reader's.
        public var dateLine: String?
        public var bodyDepthOverride: String?
        public var applyHighlightsOverride: Bool?
        public var includeNotesOverride: Bool?
        public var includeSourceNoteOverride: Bool?
        public var includeFootnotesOverride: Bool?
        public var summaryPromptIdOverride: String?
        public var includeRelatedDocuments: Bool?
        public var includeHeadnote: Bool?
        /// A heading's headnote default for the documents of its section (L43).
        public var headnoteDefault: Bool?
        /// For a heading: its body depth picker's first item, what it follows where it sets none
        /// (`CollectionOwnSettings.followedWords(.bodyDepth, by:promptName:)`), *Follow the collection: Full document*.
        public var bodyDepthFollows: String?
        /// For a document: the headnote default of the section it is in (`collectionEntrySectionHeadnoteDefault(_:)`),
        /// which its row's *Headnote* chip reads after its own and before the collection's; absent where no section
        /// around it sets one.
        public var sectionHeadnoteDefault: Bool?
        public var headnoteSummaryId: String?
        public var researchNoteId: String?
        public var selectedNoteIds: [String]
        public var selectedHighlightIds: [String]
        public var excerptStart: Int?
        public var excerptEnd: Int?
        public var excerptRenderingVersion: String?
        public var excerptColorTag: String?
        public var generatedBlockType: String?
        /// A heading's section, the kit's `sectionRange`: the position after its last entry.
        public var sectionEnd: Int?
        public var canIndent: Bool
        public var canOutdent: Bool
        /// Whether a smart collection leaves it out (`SmartCollectionRule.leavesOut`).
        public var leftOut: Bool
        /// Whether another document entry holds its document, "Also in collection".
        public var isDuplicate: Bool
        /// For a document or an excerpt: the index's header, the volume's title and the document's
        /// day, where the server has them.
        public var header: String?
        public var volumeTitle: String?
        public var dateISO: String?
        /// For a document: how many notes its document has, which its row's chip counts by.
        public var noteCount: Int?
        /// What the entry holds of the reader's that its delete would take, which its row asks about
        /// first, as the app's has since FRUS-Explorer#1941 (`CollectionEditing.DeletionHolding`'s raw
        /// value); absent for a row that goes at once.
        public var holds: String?
        /// For a document of a static collection at Selected passages, its own depth or the one it follows (L46): its
        /// row's chip as `EntryPassagesChip` shows it before its document is read, what the entry offers as if each of
        /// its passages printed; `…/passages` reads what prints. Absent at another depth.
        public var passages: PassagesChip?
    }

    /// A template the user saved, as step 1's card shows it (`CollectionTemplateCard`, L47).
    public struct SavedTemplate: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        /// The card's line, the kit's (`CollectionSavedTemplates.documentsLine(_:)`).
        public var line: String
        /// Whether its seven are the collection's, which draws its card chosen.
        public var active: Bool
    }

    /// A document row's chip at Selected passages (`EntryPassagesChip`, L46): its words and what it says in full.
    public struct PassagesChip: Codable, Equatable, Sendable {
        /// `CollectionSelectedPassages.chipText(_:)`: *3 passages*, *No passages*, *No passage found* or *1 passage left
        /// out*.
        public var chip: String
        /// `CollectionSelectedPassages.sentence(_:)`, which a screen reader reads as the chip, and the document's
        /// settings print under its passages.
        public var sentence: String

        init(_ resolution: CollectionSelectedPassages.Resolution) {
            chip = CollectionEditing.passagesChipText(resolution)
            sentence = CollectionEditing.passagesSentence(resolution)
        }
    }
}

/// A document template chosen in step 1 (L44): the collection as it then stands, the line that says what changed, and
/// the fields as they were stored before, which the choice's *Undo* writes back.
public struct CollectionTemplateChoice: Codable, Equatable, Sendable, ResponseEncodable {
    public var collection: CollectionDetail
    /// `CollectionDocumentSettings.changeSentence(to:)`: "Changed Footnotes from On to Off.", or that nothing did.
    public var sentence: String
    public var before: CollectionDocumentFields
}

/// One of step 2's changes (L44), a shortcut, a tick or the one tap under its row: the collection as it then stands, the
/// line that says what changed (`CollectionApparatusChange.sentence`), and what its *Undo* puts back.
public struct CollectionApparatusEdit: Codable, Equatable, Sendable, ResponseEncodable {
    public var collection: CollectionDetail
    /// "Added Bibliography and Sources & Archives. Word-cloud overview on.", or that nothing changed.
    public var sentence: String
    public var undo: CollectionApparatusUndo
}

/// What the Add to Collection picker's add did: whether the collection took the document, or held it
/// already, and the collection as it then stands.
public struct CollectionAddResult: Codable, Equatable, Sendable, ResponseEncodable {
    public var added: Bool
    public var collection: CollectionListItem
}

/// The collections that hold a document, as the Research rail's Collections section lists them.
public struct DocumentCollections: Codable, Equatable, Sendable, ResponseEncodable {
    public var volumeId: String
    public var documentId: String
    public var items: [Membership]

    public struct Membership: Codable, Equatable, Sendable {
        public var id: String
        public var listName: String
    }
}

enum CollectionRoutes {
    struct NewCollection: Decodable { let name: String }

    /// The Rename Collection alert's field.
    struct Rename: Decodable { let name: String }

    struct Duplicate: Decodable {}

    /// A template's card in step 1: exactly one of the six, by its name, or a template the user saved, by its id (L47).
    struct PresetChoice: Decodable {
        let preset: String?
        let template: String?
    }

    /// A template choice's *Undo*: the fields as the choice's answer gave them, and none it does not know, as a body
    /// holds only the fields its route takes.
    struct PresetUndo: Decodable {
        let before: CollectionDocumentFields

        enum CodingKeys: String, CodingKey { case before }

        /// Any key `before` holds, to refuse one that names no field.
        struct AnyKey: CodingKey {
            let stringValue: String
            init?(stringValue: String) { self.stringValue = stringValue }
            var intValue: Int? { nil }
            init?(intValue: Int) { nil }
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let known = Set(CollectionDocumentFields.CodingKeys.allCases.map(\.rawValue))
            let keys = try container.nestedContainer(keyedBy: AnyKey.self, forKey: .before).allKeys.map(\.stringValue)
            if let unknown = keys.sorted().first(where: { !known.contains($0) }) {
                throw CollectionRoutes.invalidField("before", "\(unknown) is not one of the fields step 1 writes.")
            }
            before = try container.decode(CollectionDocumentFields.self, forKey: .before)
        }
    }

    /// One of step 2's changes (L44), exactly one of: a shortcut, `all` or `none`; *Suggested for…* a template; a block's
    /// tick, the block and whether it is ticked; or the one tap under step 2's row, `offer`.
    struct ApparatusChoice: Decodable {
        let shortcut: String?
        let suggested: String?
        let block: String?
        let ticked: Bool?
        let offer: Bool?
    }

    /// A change's *Undo*: what the change's answer gave, and nothing it does not know, as a body holds only the fields
    /// its route takes.
    struct ApparatusUndo: Decodable {
        let undo: CollectionApparatusUndo

        enum CodingKeys: String, CodingKey { case undo }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let known = Set(CollectionApparatusUndo.CodingKeys.allCases.map(\.rawValue))
            let keys = try container.nestedContainer(keyedBy: PresetUndo.AnyKey.self, forKey: .undo).allKeys.map(\.stringValue)
            if let unknown = keys.sorted().first(where: { !known.contains($0) }) {
                throw CollectionRoutes.invalidField("undo", "\(unknown) is not one of the fields a change's Undo holds.")
            }
            undo = try container.decode(CollectionApparatusUndo.self, forKey: .undo)
        }
    }

    /// The apparatus a choice makes of `current`, the collection's as stored: a shortcut's
    /// (`CollectionApparatusShortcut.applied(to:)`), `current` with a block ticked or not, as step 2's tick binds it, or
    /// the one tap's (`CollectionApparatusSettings.offer(documents:apparatus:)`), `current` itself where the collection has
    /// the whole set already, a change that changes nothing. A body that is none of these, or more than one, is refused.
    static func target(of choice: ApparatusChoice, from current: CollectionApparatusSettings,
                       documents: CollectionDocumentSettings) throws -> CollectionApparatusSettings {
        let named = [choice.shortcut != nil, choice.suggested != nil, choice.block != nil || choice.ticked != nil,
                     choice.offer != nil].filter { $0 }.count
        guard named == 1 else {
            throw invalidField("shortcut", "a change is one of a shortcut, suggested, a block with ticked, or offer.")
        }
        if let shortcut = choice.shortcut {
            switch shortcut {
            case "all": return CollectionApparatusShortcut.all.applied(to: current)
            case "none": return CollectionApparatusShortcut.none.applied(to: current)
            default: throw invalidField("shortcut", "\(shortcut) is no shortcut: all or none.")
            }
        }
        if let suggested = choice.suggested {
            guard let preset = CollectionPreset(rawValue: suggested) else {
                let names = CollectionPreset.allCases.map(\.rawValue)
                throw invalidField("suggested", "\(suggested) is no template: \(names.joined(separator: ", ")).")
            }
            return CollectionApparatusShortcut.suggested(preset).applied(to: current)
        }
        if let raw = choice.block {
            guard let type = CollectionGeneratedBlockType(rawValue: raw) else {
                let names = CollectionGeneratedBlockType.allCases.map(\.rawValue)
                throw invalidField("block", "\(raw) is no apparatus block: \(names.joined(separator: ", ")).")
            }
            guard let ticked = choice.ticked else { throw invalidField("ticked", "a block's tick says whether it is ticked.") }
            var target = current
            if ticked { target.blocks.insert(type) } else { target.blocks.remove(type) }
            return target
        }
        guard choice.ticked == nil else { throw invalidField("block", "a tick names its block.") }
        guard choice.offer == true else { throw invalidField("offer", "the one tap is offer: true.") }
        return CollectionApparatusSettings.offer(documents: documents, apparatus: current)?.adding ?? current
    }

    /// A change to a collection's own fields, each absent to leave it: a note, subtitle or author line
    /// null or empty to clear it, a summary prompt null for none, and any other field refused as null.
    struct Change: Decodable, Sendable {
        var name: String?
        var note: String?
        var subtitle: String?
        var authorLine: String?
        /// The introduction's text with its runs, null for a plain edit; text alone is refused.
        var introduction: (text: String, runs: [RichTextRun]?)?
        var includeColophon: Bool?
        var includeProjectProvenance: Bool?
        var includeMethodAppendix: Bool?
        var defaultBodyDepth: String?
        var includeFootnotes: Bool?
        var includeSourceNote: Bool?
        var tocStyle: String?
        var applyHighlights: Bool?
        var includeNotes: Bool?
        var includeWordCloud: Bool?
        var defaultIncludeHeadnote: Bool?
        var summaryPromptId: String??
        /// Link to Saved Search…'s pick, or null for Unlink (PLAN's S18f).
        var savedSearchId: String??
        /// Step 1's *Opening* (L43): `volumeHeading` or `citation`.
        var opening: String?
        /// *See also* for the collection (L43).
        var defaultIncludeRelatedDocuments: Bool?
        /// *Citation style* (L43): a `CitationStyle` raw value.
        var citationStyle: String?
        /// *Between documents* (L48): a `CollectionDocumentBreak` raw value, or null for each format's own.
        var documentBreak: String??
        /// *Page numbers in Word* (L48).
        var pageNumbersInWord: Bool?
        /// *Wording*'s fields (L43): a label's name to its text, each written as the field writes it, an empty text or
        /// the app's word removing the label's own (`CollectionWording.updating(_:label:with:)`).
        var wording: [String: String]?

        static let fields: Set<String> = [
            "name", "note", "subtitle", "authorLine", "introductionText", "introductionRuns", "includeColophon",
            "includeProjectProvenance", "includeMethodAppendix", "defaultBodyDepth", "includeFootnotes", "includeSourceNote",
            "tocStyle", "applyHighlights", "includeNotes", "includeWordCloud", "defaultIncludeHeadnote", "summaryPromptId",
            "savedSearchId", "opening", "defaultIncludeRelatedDocuments", "citationStyle", "wording", "documentBreak",
            "pageNumbersInWord",
        ]

        enum CodingKeys: String, CodingKey {
            case name, note, subtitle, authorLine, introductionText, introductionRuns, includeColophon, includeProjectProvenance
            case includeMethodAppendix, defaultBodyDepth, includeFootnotes, includeSourceNote, tocStyle, applyHighlights
            case includeNotes, includeWordCloud, defaultIncludeHeadnote, summaryPromptId, savedSearchId
            case opening, defaultIncludeRelatedDocuments, citationStyle, wording, documentBreak, pageNumbersInWord
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            /// A field the change names, which may not be null.
            func given<T: Decodable>(_ key: CodingKeys) throws -> T? {
                container.contains(key) ? try container.decode(T.self, forKey: key) : nil
            }
            /// A text null clears, as an empty one does.
            func clearable(_ key: CodingKeys) throws -> String? {
                container.contains(key) ? (try container.decodeIfPresent(String.self, forKey: key) ?? "") : nil
            }
            name = try given(.name)
            note = try clearable(.note)
            subtitle = try clearable(.subtitle)
            authorLine = try clearable(.authorLine)
            switch (container.contains(.introductionText), container.contains(.introductionRuns)) {
            case (true, true):
                introduction = (try container.decode(String.self, forKey: .introductionText),
                                try NoteFormatting.decodeRuns(from: container, forKey: .introductionRuns))
            case (true, false):
                throw DecodingError.keyNotFound(CodingKeys.introductionRuns, .init(
                    codingPath: [], debugDescription: "required with introductionText: its runs, or null for a plain one"))
            case (false, true):
                throw DecodingError.dataCorrupted(.init(
                    codingPath: [CodingKeys.introductionRuns], debugDescription: "runs come with the introductionText they format."))
            case (false, false):
                introduction = nil
            }
            includeColophon = try given(.includeColophon)
            includeProjectProvenance = try given(.includeProjectProvenance)
            includeMethodAppendix = try given(.includeMethodAppendix)
            defaultBodyDepth = try given(.defaultBodyDepth)
            includeFootnotes = try given(.includeFootnotes)
            includeSourceNote = try given(.includeSourceNote)
            tocStyle = try given(.tocStyle)
            applyHighlights = try given(.applyHighlights)
            includeNotes = try given(.includeNotes)
            includeWordCloud = try given(.includeWordCloud)
            defaultIncludeHeadnote = try given(.defaultIncludeHeadnote)
            summaryPromptId = container.contains(.summaryPromptId)
                ? .some(try container.decodeIfPresent(String.self, forKey: .summaryPromptId)) : nil
            savedSearchId = container.contains(.savedSearchId)
                ? .some(try container.decodeIfPresent(String.self, forKey: .savedSearchId)) : nil
            opening = try given(.opening)
            defaultIncludeRelatedDocuments = try given(.defaultIncludeRelatedDocuments)
            citationStyle = try given(.citationStyle)
            wording = try given(.wording)
            documentBreak = container.contains(.documentBreak)
                ? .some(try container.decodeIfPresent(String.self, forKey: .documentBreak)) : nil
            pageNumbersInWord = try given(.pageNumbersInWord)
        }
    }

    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources,
                    provider: ServedIndexProvider) {
        let store = services.store
        let now = services.now

        me.get("collections") { request, context -> CollectionList in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let collections = try await heldCollections(of: access.space, in: store)
            return CollectionList(total: collections.count, items: collections.map { CollectionListItem($0.collection, version: $0.version) })
        }
        // The Mac's New Collection sheet: a name, trimmed and never empty, in the project the user works in; and what a
        // new collection starts with, the volume's heading leading, in the style chosen in Settings ▸ Display (L43).
        me.post("collections") { request, context -> EditedResponse<CollectionDetail> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(NewCollection.self, from: request, fields: ["name"])
            let name = try checked(body.name, "name").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else {
                throw invalidField("name", "a new collection's name, trimmed, cannot be empty.")
            }
            let active = try await Blocking.run { try access.activeProjectId(in: store) }
            let time = UserStoreDate.rounded(now())
            var made = newCollection(name: name, projectIds: active.flatMap(UUID.init(uuidString:)).map { [$0] } ?? [], at: time)
            let display = try await PreferenceRoutes.preferences(of: access.personID, in: store).citationStyle
            CollectionEditing.applyNewCollectionDefaults(citationStyle: CollectionEditing.currentCitationStyle(display), to: &made)
            let collection = made
            let rows = try await Blocking.run {
                try store.addCollection(change(collection), for: access.space.id, by: access.making(at: time))
            }
            let location = access.location("collections/\(collection.id.uuidString)", context)
            return EditedResponse(status: .created, headers: [.location: location],
                                  response: try await detail(rows, for: access.space, in: store, resources: resources, provider: provider))
        }
        me.get("collections/:collectionId") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let rows = try await self.rows(try context.parameters.require("collectionId"), of: access.space, in: store)
            return try await detail(rows, for: access.space, in: store, resources: resources, provider: provider)
        }
        // Each field as the editor commits it: a text trimmed, an empty one none, and written only when
        // it changes what is saved (`CollectionEditorCommit`); an edit of the name, the description or the
        // title page files the collection under the project the user works in, as the editor's
        // `recordEdit()` does; the composition's fields as its pickers and switches write them.
        me.patch("collections/:collectionId") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(Change.self, from: request, fields: Change.fields,
                                                 limit: UserDataServices.noteBodyLimit)
            for case let (text?, field) in [(body.name, "name"), (body.note, "note"), (body.subtitle, "subtitle"),
                                            (body.authorLine, "authorLine")] {
                _ = try checked(text, field)
            }
            // Step 1's and the citations' facts (L43), each a value its control offers.
            let opening = try body.opening.map(Self.takenOpening)
            let style = try body.citationStyle.map(Self.takenCitationStyle)
            let wording = try body.wording.map(Self.takenWording)
            // The page's two choices (L48): a break between documents *Between documents* offers, or none.
            let documentBreak = try body.documentBreak.map { try $0.map(Self.takenDocumentBreak) }
            let summaryOnly = CollectionBodyDepth.summaryOnly.rawValue
            let summaryOnlyOffered: Bool
            if body.defaultBodyDepth == summaryOnly {
                let held = try await collection(id, of: access.space, in: store)
                summaryOnlyOffered = summariesAvailable(held, summarized: try await summarizedDocuments(of: access.space, in: store))
            } else {
                summaryOnlyOffered = true
            }
            let promptIds = body.summaryPromptId != nil ? try await promptIds(of: access.space, in: store) : []
            // Link to Saved Search… offers the user's saved searches, so a link names one of them.
            let link: UUID??
            switch body.savedSearchId {
            case .none: link = nil
            case .some(.none): link = .some(nil)
            case .some(.some(let raw)): link = .some(try await savedSearchLink(raw, of: access.space, in: store))
            }
            let active = try await Blocking.run { try access.activeProjectId(in: store) }.flatMap(UUID.init(uuidString:))
            let time = UserStoreDate.rounded(now())
            let rows = try await changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time)) { collection in
                var committed = false
                if let name = body.name, CollectionEditing.name(name, to: &collection) { committed = true }
                for (text, keyPath) in [(body.note, \CollectionExport.note), (body.subtitle, \.subtitle),
                                        (body.authorLine, \.authorLine)] {
                    guard let text, !CollectionEditorNaming.fieldAgrees(text, withSavedName: collection[keyPath: keyPath] ?? "") else {
                        continue
                    }
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    collection[keyPath: keyPath] = trimmed.isEmpty ? nil : trimmed
                    committed = true
                }
                for (flag, keyPath) in [(body.includeColophon, \CollectionExport.includeColophon),
                                        (body.includeProjectProvenance, \.includeProjectProvenance),
                                        (body.includeMethodAppendix, \.includeMethodAppendix)] {
                    guard let flag, collection[keyPath: keyPath] != flag else { continue }
                    collection[keyPath: keyPath] = flag
                    committed = true
                }
                // `CollectionEditorCommit.savedSearch(_:to:)`: the link, or none, when it differs from the saved one.
                if let link, collection.savedSearchId != link {
                    collection.savedSearchId = link
                    committed = true
                }
                // `recordEdit()`, after a commit of one of the editor's own fields.
                if committed, let active, !collection.projectIds.contains(active) { collection.projectIds.append(active) }
                // `saveIntroduction(rtf:plain:)`: an introduction with no text but spaces is none.
                if let edit = body.introduction {
                    let introduction = try introductionBody(edit.text, runs: edit.runs, held: collection.introductionRichText)
                    collection.introductionText = introduction?.text
                    collection.introductionRichText = introduction?.richText.map { Data($0) }
                }
                if let depth = body.defaultBodyDepth {
                    guard Self.takenBodyDepth(depth) != nil else {
                        throw invalidField("defaultBodyDepth", "\(depth) is no body depth: full, summaryOnly, index or selectedPassages.")
                    }
                    // Offered by the kit's rule, as Summaries is; a depth the collection holds stands.
                    guard depth != summaryOnly || summaryOnlyOffered || collection.defaultBodyDepth == depth else {
                    throw depthNotOffered(smart: collection.savedSearchId != nil)
                }
                    collection.defaultBodyDepth = depth
                }
                if let footnotes = body.includeFootnotes {
                    CollectionEditing.writeFootnoteFlags(footnotes: footnotes, sourceNote: CollectionEditing.effectiveIncludeSourceNote(collection),
                                                         to: &collection)
                }
                if let sourceNote = body.includeSourceNote {
                    CollectionEditing.writeFootnoteFlags(footnotes: CollectionEditing.effectiveIncludeFootnotes(collection), sourceNote: sourceNote,
                                                         to: &collection)
                }
                if let style = body.tocStyle {
                    guard CollectionToCStyle(rawValue: style) != nil else {
                        throw invalidField("tocStyle", "\(style) is no contents style: citation or headerAndDateline.")
                    }
                    collection.tocStyle = style
                }
                if let flag = body.applyHighlights { collection.applyHighlights = flag }
                if let flag = body.includeNotes { collection.includeNotes = flag }
                if let flag = body.includeWordCloud { collection.includeWordCloud = flag }
                if let flag = body.defaultIncludeHeadnote { collection.defaultIncludeHeadnote = flag }
                if let prompt = body.summaryPromptId {
                    collection.summaryPromptId = try promptId(prompt, among: promptIds, field: "summaryPromptId")
                }
                // `CollectionDocumentsStep`'s *Opening* and *See also*, and `CollectionCitationsRows`' *Citation style*
                // and *Wording* (L43), each written as its binding writes it.
                if let opening { collection.opening = opening.rawValue }
                if let flag = body.defaultIncludeRelatedDocuments { collection.defaultIncludeRelatedDocuments = flag }
                if let style { collection.citationStyle = style.rawValue }
                for (label, text) in wording ?? [] {
                    collection.labelsJSON = CollectionWording.updating(collection.labelsJSON, label: label, with: text)
                }
                // `CollectionPageRows`' *Between documents* and *Page numbers in Word* (L48), each written as its binding
                // writes it: the choice's raw value, or none for *Each format’s own*.
                if let documentBreak { collection.documentBreak = documentBreak?.rawValue }
                if let flag = body.pageNumbersInWord { collection.pageNumbersInWord = flag }
            }
            return try await detail(rows, for: access.space, in: store, resources: resources, provider: provider)
        }
        // The list's Rename, the app's Rename Collection alert (FRUS-Explorer#1831): its Save commits the name
        // through `CollectionEditorCommit.rename`, trimmed and written where it differs, a name left empty
        // keeping the old one; and saves, without the editor's `recordEdit()`, so the collection stays in the
        // projects it was in.
        me.post("collections/:collectionId/rename") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            // PATCH's limit, so that any name the editor's Name keeps can be sent back as the alert holds it.
            let body = try await JSONBody.decode(Rename.self, from: request, fields: ["name"], limit: UserDataServices.noteBodyLimit)
            let name = try checked(body.name, "name")
            let rows = try await changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()), by: try access.edit(request, at: now())) { collection in
                _ = CollectionEditing.rename(name, to: &collection)
            }
            return try await detail(rows, for: access.space, in: store, resources: resources, provider: provider)
        }
        // The Collections list's delete: the collection, its entries and their headnote drafts.
        me.delete("collections/:collectionId") { request, context -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let edit = try access.edit(request, at: now())
            guard try await Blocking.run({ try store.deleteCollection(id, for: access.space.id, by: edit) }) else { throw notFound(id) }
            return Response(status: .noContent)
        }
        // The list's Duplicate, `Collection.duplicate(in:)`.
        me.post("collections/:collectionId/duplicate") { request, context -> EditedResponse<CollectionDetail> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let source = try await collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            let (drafts, unreadable) = try await headnoteDrafts(of: access.space, in: store)
            let time = now()
            let (copy, copied) = CollectionEditing.duplicate(source, drafts: drafts, unreadable: unreadable, at: UserStoreDate.rounded(time))
            let rows = try await Blocking.run {
                try store.addCollection(change(copy, addedSummaries: copied), for: access.space.id, by: access.making(at: time))
            }
            let location = access.location("collections/\(copy.id.uuidString)", context)
            return EditedResponse(status: .created, headers: [.location: location],
                                  response: try await detail(rows, for: access.space, in: store, resources: resources, provider: provider))
        }
        // A template's card in step 1 (`CollectionDocumentsStep.choose(_:as:)`, L44): its seven written, and nothing else,
        // with the line that says what changed and the fields as they were, for its Undo; one of the six, or since S33f a
        // template the user saved, which the app's card writes as it writes one of the six (L47). One that composes a
        // summary of each document, where no summary can be had, is refused, as the Summaries card is not offered then and
        // Summary only is refused (PLAN's S18f).
        me.post("collections/:collectionId/preset") { request, context -> CollectionTemplateChoice in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(PresetChoice.self, from: request, fields: ["preset", "template"])
            let chosen: (name: String, documents: CollectionDocumentSettings)
            switch (body.preset, body.template) {
            case (let name?, nil):
                guard let preset = CollectionPreset(rawValue: name) else {
                    let names = CollectionPreset.allCases.map(\.rawValue)
                    throw invalidField("preset", "\(name) is no preset: \(names.joined(separator: ", ")).")
                }
                chosen = (preset.displayName, preset.documents)
            case (nil, let templateId?):
                guard let row = try await Blocking.run({
                    try store.researchRow(CollectionTemplateRoutes.table, id: templateId, of: access.space.id)
                }) else { throw CollectionTemplateRoutes.notFound() }
                let template = try CollectionTemplateRoutes.record(row).savedTemplate
                chosen = (template.name, template.documents)
            default:
                throw invalidField("preset", "a choice names one of the six by preset, or a saved template by template.")
            }
            let held = try await collection(id, of: access.space, in: store)
            let summaries = try await summarizedDocuments(of: access.space, in: store)
            guard chosen.documents.bodyDepth != .summaryOnly || summariesAvailable(held, summarized: summaries) else {
                let none = held.savedSearchId != nil ? "you have no summary stored" : "none of this collection's documents has one stored"
                throw APIProblem(.conflict, code: "PRESET_NOT_OFFERED",
                                 detail: "\(chosen.name) composes a summary of each document, and \(none).")
            }
            // Read inside its write, so that the fields kept for Undo are the ones the choice wrote over.
            let made = Mutex<(before: CollectionDocumentFields, sentence: String)?>(nil)
            let rows = try await changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()), by: try access.edit(request, at: now())) { collection in
                let choice = CollectionEditing.choose(chosen.documents, in: &collection)
                made.withLock { $0 = choice }
            }
            guard let choice = made.withLock({ $0 }) else { throw notFound(id) }
            return CollectionTemplateChoice(
                collection: try await detail(rows, for: access.space, in: store, resources: resources, provider: provider),
                sentence: choice.sentence, before: choice.before)
        }
        // The choice's *Undo* (`CollectionDocumentsStep.changeLine(_:)`): the fields written back as they were stored,
        // each value the record held, one the kit does not name among them, as an import keeps one.
        me.post("collections/:collectionId/preset/undo") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(PresetUndo.self, from: request, fields: ["before"])
            let rows = try await changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()), by: try access.edit(request, at: now())) { collection in
                CollectionEditing.setDocumentFields(body.before, to: &collection)
            }
            return try await detail(rows, for: access.space, in: store, resources: resources, provider: provider)
        }
        // Step 2's changes (L44): a shortcut, *Suggested for…* a template, *All* or *None* (`CollectionApparatusStep.apply`),
        // a block's tick, and the one tap under its row, each applied as the editor's `applyApparatus(_:)` applies one
        // (`CollectionApparatusRows.apply`), from the collection as the write finds it, with the line that says what
        // changed and what its Undo puts back. None files the collection under the project, as none records an edit.
        me.post("collections/:collectionId/apparatus") { request, context -> CollectionApparatusEdit in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(ApparatusChoice.self, from: request,
                                                 fields: ["shortcut", "suggested", "block", "ticked", "offer"])
            // Read inside its write, so that the target is made from the apparatus the change writes over.
            let time = UserStoreDate.rounded(now())
            let made = Mutex<(undo: CollectionApparatusUndo, change: CollectionApparatusChange)?>(nil)
            let rows = try await changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time)) { collection in
                let target = try Self.target(of: body, from: CollectionEditing.apparatus(collection),
                                             documents: CollectionEditing.documentSettings(collection))
                let applied = CollectionEditing.applyApparatus(target, to: &collection, at: time)
                made.withLock { $0 = applied }
            }
            guard let applied = made.withLock({ $0 }) else { throw notFound(id) }
            return CollectionApparatusEdit(
                collection: try await detail(rows, for: access.space, in: store, resources: resources, provider: provider),
                sentence: applied.change.sentence, undo: applied.undo)
        }
        // A change's *Undo* (`CollectionApparatusRows.undo`): the rows it inserted removed, those it removed put back in
        // their places, and the contents list's style and the word cloud written back as they were stored.
        me.post("collections/:collectionId/apparatus/undo") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(ApparatusUndo.self, from: request, fields: ["undo"])
            let time = UserStoreDate.rounded(now())
            let rows = try await changed(id, for: access.space, in: store, at: time, by: try access.edit(request, at: time)) { collection in
                CollectionEditing.undoApparatus(body.undo, to: &collection, at: time)
            }
            return try await detail(rows, for: access.space, in: store, resources: resources, provider: provider)
        }
        // The Research rail's Collections section: those that hold the document among their documents,
        // by the name each row prints, a tie by id (`ResearchRailView.distinctCollections(from:)`).
        me.get("volumes/:volumeId/documents/:documentId/collections") { request, context -> DocumentCollections in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let document = try UserDataRoutes.document(context, resources: resources)
            let rows = try await Blocking.run { try store.collections(holding: document.volumeId, document.documentId, of: access.space.id) }
            let held = try rows.map { row -> (id: String, name: String) in
                let fields = ResearchExport.Fields("collections", row)
                return (try fields.uuid("id").uuidString, try fields.text("name"))
            }
            let sorted = held.sorted {
                let order = CollectionEditorNaming.listOrder($0.name, $1.name)
                return order != .orderedSame ? order == .orderedAscending : $0.id < $1.id
            }
            return DocumentCollections(volumeId: document.volumeId, documentId: document.documentId, items: sorted.map {
                .init(id: $0.id, listName: CollectionEditorNaming.listName(savedName: $0.name))
            })
        }
    }

    // MARK: - Reading and writing

    /// The user's collections, the most recently changed first, as `@Query(sort: \Collection.lastModified,
    /// order: .reverse)` lists them, one with no time last; a tie in the store's order.
    static func collections(of space: SpaceID, in store: any UserDataStore) async throws -> [CollectionExport] {
        try await heldCollections(of: space, in: store).map(\.collection)
    }

    /// The same, each with its version.
    static func heldCollections(of space: SpaceID,
                                in store: any UserDataStore) async throws -> [(collection: CollectionExport, version: RecordVersion)] {
        let (rows, entries) = try await Blocking.run { try store.collectionRows(of: space.id) }
        var byCollection: [String: [ExportRow]] = [:]
        for entry in entries {
            guard let id = entry.values["collection_id"]?.text else { continue }
            byCollection[UserSearchText.uuidString(id), default: []].append(entry)
        }
        let collections = try rows.map { row in
            (collection: try values(CollectionRows(collection: row,
                                                   entries: byCollection[UserSearchText.uuidString(row.values["id"]?.text ?? "")] ?? [])),
             version: row.version)
        }
        return collections.enumerated().sorted { a, b in
            let (x, y) = (a.element.collection.lastModified ?? .distantPast, b.element.collection.lastModified ?? .distantPast)
            return x != y ? x > y : a.offset < b.offset
        }.map(\.element)
    }

    static func collection(_ id: String, of space: SpaceID, in store: any UserDataStore) async throws -> CollectionExport {
        try values(try await rows(id, of: space, in: store))
    }

    /// The collection's rows, its own with its version (S38d).
    static func rows(_ id: String, of space: SpaceID, in store: any UserDataStore) async throws -> CollectionRows {
        guard let rows = try await Blocking.run({ try store.collectionRows(id, of: space.id) }) else { throw notFound(id) }
        return rows
    }

    /// A collection's values as the export reads them, its entries in the order they sit
    /// (`CollectionEntryOrdering.modelOrder(of:)`).
    static func values(_ rows: CollectionRows) throws -> CollectionExport {
        do {
            var collection = try ResearchExport.collection(ResearchExport.Fields("collections", rows.collection), entries: rows.entries)
            collection.entries = CollectionEditing.modelOrder(collection.entries)
            return collection
        } catch let error as ResearchExportError {
            throw APIProblem(.internalServerError, code: "STORE_DAMAGED", detail: "The collection could not be read: \(error.description)")
        }
    }

    /// The rows the store keeps for `collection`, as the import writes a Mac's record of the export's version,
    /// with the headnote drafts the write adds and deletes, and the notes a new collection's file brings.
    static func change(_ collection: CollectionExport, addedSummaries: [GeneratedSummaryExport] = [],
                       deletedSummaries: [UUID] = [], notes: [NoteRecord] = []) -> CollectionChange {
        CollectionChange(collection: MacImport.collection(collection).values,
                         entries: collection.entries.map { MacImport.entry($0, of: collection).values },
                         addedSummaries: addedSummaries.map { MacImport.summary($0).values },
                         deletedSummaries: deletedSummaries.map(\.uuidString), addedNotes: notes)
    }

    /// Changes the user's collection in one write: `edit` makes what it becomes from the values as the
    /// write finds them, and each entry it changes is stamped now, and the collection when its own
    /// fields change or an entry joins or leaves it, as the app's save stamps each model it changed
    /// (`ModelModificationStamper`), with the headnote drafts the write adds and those it deletes. Throws
    /// what `edit` throws, writing nothing. `writer` names the version the page read, which the store holds the
    /// collection to before `edit` is asked, and who makes the change (S38d).
    @discardableResult
    static func changed(_ id: String, for space: SpaceID, in store: any UserDataStore, at time: Date, by writer: RecordEdit,
                        addingSummaries added: [GeneratedSummaryExport] = [], deletingSummaries deleted: [UUID] = [],
                        _ edit: @escaping @Sendable (inout CollectionExport) throws -> Void) async throws -> CollectionRows {
        let rows: CollectionRows?
        do {
            rows = try await Blocking.run {
                try store.changeCollection(id, for: space.id, by: writer) { held in
                    let before = try values(held)
                    var after = before
                    try edit(&after)
                    return change(stamped(after, from: before, at: time), addedSummaries: added, deletedSummaries: deleted)
                }
            }
        } catch let error as ResearchRowStoreError {
            throw APIProblem(.internalServerError, code: "STORE_REFUSED", detail: error.description)
        }
        guard let rows else { throw notFound(id) }
        return rows
    }

    /// `after` with `lastModified` now on each entry that differs from `before`'s, and on the collection
    /// when its own fields differ or an entry joined or left it.
    static func stamped(_ after: CollectionExport, from before: CollectionExport, at time: Date) -> CollectionExport {
        var result = after
        let held = Dictionary(before.entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for index in result.entries.indices {
            guard let old = held[result.entries[index].id] else { continue }
            var compared = result.entries[index]
            compared.lastModified = old.lastModified
            if compared != old { result.entries[index].lastModified = time }
        }
        var own = result
        own.entries = []
        own.lastModified = before.lastModified
        var heldOwn = before
        heldOwn.entries = []
        if own != heldOwn || Set(result.entries.map(\.id)) != Set(before.entries.map(\.id)) { result.lastModified = time }
        return result
    }

    /// A collection made now with `name` and `projectIds`, each other field at the app's initial value
    /// (`Collection.init(name:note:projectIds:)`).
    static func newCollection(name: String, projectIds: [UUID], at time: Date) -> CollectionExport {
        CollectionExport(id: UUID(), name: name, note: nil, projectIds: projectIds, savedSearchId: nil, entries: [],
                         createdAt: time, lastModified: time, includeColophon: false, includeProjectProvenance: false,
                         includeMethodAppendix: false, defaultBodyDepth: CollectionBodyDepth.full.rawValue,
                         footnoteStyle: CollectionFootnoteStyle.all.rawValue, includeFootnotes: nil, includeSourceNote: nil,
                         tocStyle: CollectionToCStyle.citation.rawValue, applyHighlights: false, includeNotes: true,
                         includeWordCloud: false, defaultIncludeHeadnote: false, summaryPromptId: nil,
                         defaultIncludeRelatedDocuments: false, pageNumbersInWord: false)
    }

    /// The introduction as the store keeps it: none for text with nothing but spaces, as
    /// `saveIntroduction(rtf:plain:)` keeps none, else its text and the codec's RTF of its runs, or
    /// its text alone for a plain edit, a link the introduction held accepted back as a note's is.
    static func introductionBody(_ text: String, runs: [RichTextRun]?, held: Data?) throws -> NoteBody? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return try NoteFormatting.body(text, runs: runs, stored: { NoteFormatting.links(of: held.map { [UInt8]($0) }) },
                                       isNew: false)
    }

    // MARK: - The editor's view

    /// What the editor shows of the collection its rows hold, with its version.
    static func detail(_ rows: CollectionRows, for space: SpaceID, in store: any UserDataStore,
                       resources: ServerResources, provider: ServedIndexProvider) async throws -> CollectionDetail {
        try await detail(try values(rows), version: rows.collection.version, for: space, in: store, resources: resources,
                         provider: provider)
    }

    /// What the editor shows of a collection.
    static func detail(_ collection: CollectionExport, version: RecordVersion, for space: SpaceID, in store: any UserDataStore,
                       resources: ServerResources, provider: ServedIndexProvider) async throws -> CollectionDetail {
        // The headnote drafts only where a document entry names a headnote, which only then can be one.
        let namesHeadnote = collection.entries.contains { $0.entryKind == .document && $0.headnoteSummaryId != nil }
        let (prompts, noteCounts, drafts) = try await Blocking.run {
            (try store.prompts(for: space.id), try store.noteCounts(of: space.id), namesHeadnote ? try store.headnoteDraftIds(of: space.id) : [])
        }
        var savedSearchName: String?
        var savedSearchTagDeleted: Bool?
        if let id = collection.savedSearchId,
           let row = try await Blocking.run({ try store.searchSet(.savedSearches, id: id.uuidString, of: space.id) }) {
            let saved = try? SavedSearchRoutes.read(row)
            savedSearchName = saved?.name
            if let saved, try await CollectionSmartSearch.filtersByDeletedTag(saved.parameters.userTagIds, of: space, in: store) {
                savedSearchTagDeleted = true
            }
        }
        let summarized = try await summarizedDocuments(of: space, in: store)
        let available = summariesAvailable(collection, summarized: summarized)
        let entries = collection.entries
        let keys = entries.filter { $0.entryKind == .document || $0.entryKind == .excerpt }
            .map { DocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }
        let facts = await documentFacts(keys, provider: provider)
        // The outline resolved once for the whole view, each heading's facts read from it.
        let depths = CollectionEditing.depths(entries)
        let refs = entries.map(CollectionEditing.ref)
        let duplicates = CollectionEditing.duplicateDocumentKeys(in: entries)
        let introduction = NoteFormatting.runs(of: collection.introductionRichText.map { [UInt8]($0) },
                                               text: collection.introductionText ?? "")
        let settings = CollectionEditing.documentSettings(collection)
        // L47: the templates the user saved, and those whose seven are the collection's.
        let saved = try await CollectionTemplateRoutes.savedTemplates(of: space, in: store)
        let savedInForce = Set(CollectionSavedTemplates.inForce(settings, among: saved).map(\.id))
        let wording = CollectionWording(json: collection.labelsJSON)
        let sectionHeadnoteDefaults = CollectionEditing.sectionHeadnoteDefaults(entries)
        // L46: what each document at Selected passages offers, its highlights read only where one is.
        let passageEntries = Set(CollectionEntryRoutes.passageEntries(of: collection))
        let highlights = passageEntries.isEmpty ? [:] : try await CollectionEntryRoutes.highlightsByDocument(of: space, in: store)
        let headers = facts.compactMapValues(\.header)
        // Step 2 (L44): the apparatus, the editors' annotations its lines of coverage read, decoded off the cooperative
        // pool the first time and only for a static collection with a document, and the Note's line, which reads a
        // summary an entry chose only where no document whose headnote is on has a summary in `summarized`.
        let apparatus = CollectionEditing.apparatus(collection)
        let annotations: VolumeAnnotationsIndex?
        if collection.savedSearchId == nil, entries.contains(where: { $0.entryKind == .document }) {
            _ = try await Blocking.run { resources.volumeAnnotations != nil }
            annotations = resources.volumeAnnotations?.index
        } else {
            annotations = nil
        }
        let wantsNoteOnTheText = try await CollectionEditing.wantsNoteOnTheText(collection, summarized: summarized) { id in
            try await Blocking.run { try store.summary(id.uuidString, of: space.id).map { !$0.responseText.isEmpty } ?? false }
        }
        let offer = CollectionApparatusSettings.offer(documents: settings, apparatus: apparatus)
        // None for a smart collection, whose documents are its search's results, as the app names none.
        let volumesNotHeld = collection.savedSearchId != nil ? []
            : CollectionExportRoutes.volumesNotHeld(entries, resources: resources, in: provider.volumesDirectory).sorted()
        return CollectionDetail(
            id: collection.id.uuidString, name: collection.name, listName: CollectionEditorNaming.listName(savedName: collection.name),
            note: collection.note, subtitle: collection.subtitle, authorLine: collection.authorLine,
            introductionText: collection.introductionText, introductionRuns: introduction.runs,
            introductionFormattingKept: introduction.kept, includeColophon: collection.includeColophon ?? false,
            includeProjectProvenance: collection.includeProjectProvenance ?? false,
            includeMethodAppendix: collection.includeMethodAppendix ?? false, projectIds: collection.projectIds.map(\.uuidString),
            savedSearchId: collection.savedSearchId?.uuidString, savedSearchName: savedSearchName,
            savedSearchTagDeleted: savedSearchTagDeleted,
            takesHandAddedEntries: CollectionEditing.takesHandAddedEntries(collection),
            defaultBodyDepth: collection.defaultBodyDepth ?? CollectionBodyDepth.full.rawValue,
            includeFootnotes: CollectionEditing.effectiveIncludeFootnotes(collection),
            includeSourceNote: CollectionEditing.effectiveIncludeSourceNote(collection),
            tocStyle: collection.tocStyle ?? CollectionToCStyle.citation.rawValue, applyHighlights: collection.applyHighlights ?? false,
            includeNotes: collection.includeNotes ?? true, includeWordCloud: collection.includeWordCloud ?? false,
            defaultIncludeHeadnote: collection.defaultIncludeHeadnote ?? false, summaryPromptId: collection.summaryPromptId?.uuidString,
            summariesAvailable: available,
            bodyDepths: Self.offeredBodyDepths(summariesAvailable: available).map(\.rawValue),
            bodyDepthsWithoutText: CollectionBodyDepth.allCases.filter { !$0.printsText }.map(\.rawValue),
            presets: offeredPresets(summariesAvailable: available).map {
                .init(id: $0.rawValue, active: CollectionEditing.matches($0, collection))
            },
            savedTemplates: saved.map {
                .init(id: $0.id.uuidString, name: $0.name, line: CollectionSavedTemplates.documentsLine($0.documents),
                      active: savedInForce.contains($0.id))
            },
            saveRefusal: CollectionSavedTemplates.saveRefusal(for: settings, saved: saved),
            documentsSummary: CollectionSavedTemplates.summary(of: settings, saved: saved),
            // `CollectionDocumentsStep`: the line only where no saved template is in force, as none of the six is where it
            // says anything.
            documentsDifferences: savedInForce.isEmpty ? CollectionDocumentsState(settings).differencesSentence(settings) : nil,
            opening: collection.opening == CollectionDocumentPlan.Opening.volumeHeading.rawValue
                ? CollectionDocumentPlan.Opening.volumeHeading.rawValue : CollectionDocumentPlan.Opening.citation.rawValue,
            defaultIncludeRelatedDocuments: collection.defaultIncludeRelatedDocuments ?? false,
            citationStyle: (collection.citationStyle.flatMap(CitationStyle.init(rawValue:)) ?? .historyAtState).rawValue,
            documentBreak: collection.documentBreak.flatMap(CollectionDocumentBreak.init(rawValue:))?.rawValue,
            pageNumbersInWord: collection.pageNumbersInWord ?? false,
            apparatusSummary: apparatus.summary,
            apparatusBlocks: apparatus.orderedBlocks.map(\.rawValue),
            blockCoverage: CollectionGeneratedBlockType.allCases.compactMap { type in
                CollectionEditing.coverageLine(for: type, in: collection, index: annotations, locale: CollectionExportRoutes.locale)
                    .map { .init(type: type.rawValue, line: $0) }
            },
            wantsNoteOnTheText: wantsNoteOnTheText,
            apparatusSuggestions: CollectionPreset.suggestionOrder(for: settings).map {
                .init(template: $0.rawValue, title: CollectionApparatusShortcut.suggested($0).title)
            },
            apparatusOffer: offer.map {
                .init(template: $0.preset.rawValue, label: CollectionApparatusChange(from: apparatus, to: $0.adding).addLabel)
            },
            wording: CollectionWording.Label.allCases.map { label in
                .init(label: label.rawValue, appWord: label.appWord, ownWord: wording.ownWord(for: label))
            },
            ownSettings: CollectionEditing.cascadingSettings.compactMap { setting in
                let rows = CollectionEditing.rows(setting: setting, in: entries)
                guard !rows.isEmpty else { return nil }
                return .init(setting: setting.rawValue, count: CollectionEditing.countPhrase(rows.count), rows: rows.map { row in
                    .init(entryId: row.id.uuidString, name: CollectionEditing.rowName(row, headers: headers),
                          value: CollectionEditing.valueName(setting, of: row) { prompts[$0.uuidString] ?? CollectionEditing.promptNotFound })
                })
            },
            prompts: prompts.map { .init(id: $0.key, name: $0.value) }.sorted {
                $0.name != $1.name ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : $0.id < $1.id
            },
            documentCount: CollectionEditing.documentCount(entries),
            volumesNotHeld: volumesNotHeld,
            volumesNotHeldLine: volumesNotHeld.isEmpty ? nil : CollectionWords.missingVolumes(volumesNotHeld.count),
            entries: entries.enumerated().map { index, entry in
                let key = "\(entry.volumeId)/\(entry.documentId)"
                let kind = entry.entryKind
                let carriesDocument = kind == .document || kind == .excerpt
                let runs = kind == .prose
                    ? NoteFormatting.runs(of: entry.richText.map { [UInt8]($0) }, text: entry.text ?? "") : (runs: nil, kept: false)
                return CollectionDetail.Entry(
                    id: entry.id.uuidString, kind: kind.rawValue, sortOrder: entry.sortOrder, level: entry.level ?? 1,
                    depth: depths[index], documentId: entry.documentId, volumeId: entry.volumeId, text: entry.text,
                    runs: runs.runs, formattingKept: runs.kept, titleOverride: entry.titleOverride, dateLine: entry.dateLine,
                    bodyDepthOverride: entry.bodyDepthOverride, applyHighlightsOverride: entry.applyHighlightsOverride,
                    includeNotesOverride: entry.includeNotesOverride, includeSourceNoteOverride: entry.includeSourceNoteOverride,
                    includeFootnotesOverride: entry.includeFootnotesOverride,
                    summaryPromptIdOverride: entry.summaryPromptIdOverride?.uuidString,
                    includeRelatedDocuments: entry.includeRelatedDocuments, includeHeadnote: entry.includeHeadnote,
                    headnoteDefault: entry.headnoteDefault,
                    bodyDepthFollows: kind == .heading
                        ? CollectionEditing.followedWords(.bodyDepth, of: index, in: collection, promptName: { _ in "" }) : nil,
                    sectionHeadnoteDefault: kind == .document ? sectionHeadnoteDefaults[index] : nil,
                    headnoteSummaryId: entry.headnoteSummaryId?.uuidString, researchNoteId: entry.researchNoteId?.uuidString,
                    selectedNoteIds: entry.selectedNoteIds.map(\.uuidString),
                    selectedHighlightIds: (entry.selectedHighlightIds ?? []).map(\.uuidString),
                    excerptStart: entry.excerptStart, excerptEnd: entry.excerptEnd,
                    excerptRenderingVersion: entry.excerptRenderingVersion, excerptColorTag: entry.excerptColorTag,
                    generatedBlockType: entry.generatedBlockType,
                    sectionEnd: kind == .heading ? CollectionOutline.sectionRange(of: index, refs: refs).upperBound : nil,
                    canIndent: CollectionEditing.canIndent(index, in: entries, depths: depths),
                    canOutdent: CollectionEditing.canOutdent(index, in: entries, depths: depths),
                    leftOut: CollectionEditing.leavesOut(kind, savedSearchId: collection.savedSearchId),
                    isDuplicate: kind == .document && duplicates.contains(key),
                    header: carriesDocument ? facts[key]?.header : nil,
                    volumeTitle: carriesDocument ? resources.volume(entry.volumeId)?.displayTitle : nil,
                    dateISO: carriesDocument ? facts[key]?.dateISO : nil,
                    noteCount: kind == .document ? noteCounts[key] ?? 0 : nil,
                    holds: CollectionEditing.deletionHolding(entry, hasHeadnoteDraft: kind == .document
                        && entry.headnoteSummaryId.map { drafts.contains($0.uuidString.uppercased()) } == true)?.rawValue,
                    passages: passageEntries.contains(index)
                        ? .init(CollectionEditing.offeredResolution(of: entry, highlights: highlights[key] ?? [])) : nil)
            },
            createdAt: collection.createdAt.map(UserStoreDate.text), lastModified: collection.lastModified.map(UserStoreDate.text),
            version: RecordStamp(version))
    }

    /// The presets a collection is offered, the app's templates, in the kit's order: Summaries, which
    /// composes a summary of each document, only where summaries can be had.
    static func offeredPresets(summariesAvailable: Bool) -> [CollectionPreset] {
        CollectionPreset.allCases.filter { summariesAvailable || $0.documents.bodyDepth != .summaryOnly }
    }

    /// The body depths a collection is offered: the kit's (`CollectionBodyDepth.available(summariesAvailable:)`), at
    /// every scope, Selected passages among them since S33d (FRUS-Explorer#2069).
    static func offeredBodyDepths(summariesAvailable: Bool) -> [CollectionBodyDepth] {
        CollectionBodyDepth.available(summariesAvailable: summariesAvailable)
    }

    /// The body depth a request names, where the server takes it: one of the kit's four.
    static func takenBodyDepth(_ name: String) -> CollectionBodyDepth? {
        CollectionBodyDepth(rawValue: name)
    }

    /// The opening a request names: one of the two step 1's *Opening* offers, the volume's heading or the citation; a
    /// title of the author's is a document's own, never the collection's.
    static func takenOpening(_ name: String) throws -> CollectionDocumentPlan.Opening {
        guard let opening = CollectionDocumentPlan.Opening(rawValue: name), opening != .title else {
            throw invalidField("opening", "\(name) is no opening: volumeHeading or citation.")
        }
        return opening
    }

    /// The break between documents a request names: one of the kit's two (`CollectionDocumentBreak.allCases`), as
    /// *Between documents* offers them beside *Each format’s own*, which is null.
    static func takenDocumentBreak(_ name: String) throws -> CollectionDocumentBreak {
        guard let choice = CollectionDocumentBreak(rawValue: name) else {
            let names = CollectionDocumentBreak.allCases.map(\.rawValue).joined(separator: " or ")
            throw invalidField("documentBreak", "\(name) is no break between documents: \(names), or null for none.")
        }
        return choice
    }

    /// The citation style a request names: one of the kit's (`CitationStyle.allCases`), as *Citation style* offers them.
    static func takenCitationStyle(_ name: String) throws -> CitationStyle {
        guard let style = CitationStyle(rawValue: name) else {
            let names = CitationStyle.allCases.map(\.rawValue).joined(separator: ", ")
            throw invalidField("citationStyle", "\(name) is no citation style: \(names).")
        }
        return style
    }

    /// *Wording*'s fields a request names, in the kit's order: each a label of the kit's, its text one a note's field
    /// would take.
    static func takenWording(_ fields: [String: String]) throws -> [(CollectionWording.Label, String)] {
        for name in fields.keys.sorted() where CollectionWording.Label(rawValue: name) == nil {
            let names = CollectionWording.Label.allCases.map(\.rawValue).joined(separator: ", ")
            throw invalidField("wording", "\(name) is no label: \(names).")
        }
        return try CollectionWording.Label.allCases.compactMap { label in
            try fields[label.rawValue].map { (label, try checked($0, "wording.\(label.rawValue)")) }
        }
    }

    /// Whether summaries can be had for a collection on a server that writes none: whether a document
    /// entry's document has a summary stored that is not a headnote draft. The kit's
    /// `CollectionBodyDepth.available(summariesAvailable:)` reads it, as a host without a summarizer
    /// passes whether it has summaries to show. A smart collection's documents are its search's results,
    /// which change with the index and are not run for this, so it can have them where the user has any
    /// summary stored (S18f), an export naming each result with none.
    static func summariesAvailable(_ collection: CollectionExport, summarized: Set<String>) -> Bool {
        if collection.savedSearchId != nil { return !summarized.isEmpty }
        return collection.entries.contains { $0.entryKind == .document && summarized.contains("\($0.volumeId)/\($0.documentId)") }
    }

    /// The documents the user has a summary of that is no headnote draft and holds text, by key.
    static func summarizedDocuments(of space: SpaceID, in store: any UserDataStore) async throws -> Set<String> {
        try await Blocking.run { try store.summarizedDocuments(of: space.id) }
    }

    /// The user's headnote drafts, by id, which a duplicate's entries take copies of, and the ids of
    /// those the export's reader cannot read, which a copy leaves out.
    static func headnoteDrafts(of space: SpaceID, in store: any UserDataStore) async throws
        -> (drafts: [UUID: GeneratedSummaryExport], unreadable: Set<UUID>) {
        let rows = try await Blocking.run { try store.researchRows(UserStoreSchema.table(for: "GeneratedSummary")!, of: space.id) }
        var drafts: [UUID: GeneratedSummaryExport] = [:]
        var unreadable = Set<UUID>()
        for row in rows where row.values["is_headnote_draft"]?.integer == 1 {
            guard let summary = try? ResearchExport.summary(ResearchExport.Fields("summaries", row)) else {
                if let id = row.values["id"]?.text.flatMap(UUID.init(uuidString:)) { unreadable.insert(id) }
                continue
            }
            if drafts[summary.id] == nil { drafts[summary.id] = summary }
        }
        return (drafts, unreadable.subtracting(drafts.keys))
    }

    /// What the served index says of each document: its header, as `CrossReferenceStore.documentHeaders`
    /// gives it, none when empty; its source note; and its day. Nothing while no index is served, or for
    /// a document it does not hold.
    struct DocumentFacts: Sendable {
        var header: String?
        var sourceNote: String?
        var documentNumber: String?
        var dateISO: String?
    }

    static func documentFacts(_ keys: [DocumentKey], provider: ServedIndexProvider) async -> [String: DocumentFacts] {
        guard !keys.isEmpty, let served = try? await provider.servedIfReady() else { return [:] }
        var facts: [String: DocumentFacts] = [:]
        let byVolume = Dictionary(grouping: keys, by: \.volumeId)
        for (volumeId, documents) in byVolume where served.indexedVolumeIds.contains(volumeId) {
            let wanted = Set(documents.map(\.documentId))
            guard let entries = try? await served.pipeline.documents(forVolume: volumeId) else { continue }
            for entry in entries where wanted.contains(entry.documentId) {
                facts["\(volumeId)/\(entry.documentId)"] = DocumentFacts(
                    header: entry.header.isEmpty ? nil : entry.header, sourceNote: entry.sourceNote,
                    documentNumber: entry.documentNumber)
            }
        }
        if let dates = try? await served.pipeline.datesByDocumentKey(keys.map { (volumeId: $0.volumeId, documentId: $0.documentId) }) {
            for (key, date) in dates { facts[key, default: DocumentFacts()].dateISO = date }
        }
        return facts
    }

    // MARK: - Fields

    /// The ids of the user's summary prompts, in uppercase.
    static func promptIds(of space: SpaceID, in store: any UserDataStore) async throws -> Set<String> {
        Set(try await Blocking.run { try store.prompts(for: space.id) }.keys)
    }

    /// The saved search a link names, one the user holds.
    static func savedSearchLink(_ raw: String, of space: SpaceID, in store: any UserDataStore) async throws -> UUID {
        guard let id = UUID(uuidString: raw), try await Blocking.run({ try store.searchSet(.savedSearches, id: id.uuidString, of: space.id) }) != nil else {
            throw invalidField("savedSearchId", "you have no saved search with the id \(raw).")
        }
        return id
    }

    /// A prompt the user holds, or none for null.
    static func promptId(_ raw: String?, among held: Set<String>, field: String) throws -> UUID? {
        guard let raw else { return nil }
        guard let id = UUID(uuidString: raw), held.contains(id.uuidString) else {
            throw invalidField(field, "you have no summary prompt with the id \(raw).")
        }
        return id
    }

    static func invalidField(_ name: String, _ detail: String) -> APIProblem {
        APIProblem(.badRequest, code: "INVALID_FIELD", detail: "\(name): \(detail)")
    }

    /// A text a collection or an entry keeps as it is given: refused, as a note's is, with U+0000, where
    /// SQLite's text ends, or past `UserDataServices.noteTextLimit` in UTF-8.
    static func checked(_ text: String, _ field: String) throws -> String {
        guard text.utf8.count <= UserDataServices.noteTextLimit else {
            throw invalidField(field, "may hold at most \(UserDataServices.noteTextLimit / 1_048_576) MiB of text, in UTF-8.")
        }
        guard !text.unicodeScalars.contains("\0") else { throw invalidField(field, "cannot hold U+0000.") }
        return text
    }

    /// Summary only, set where the kit's rule does not offer it, as Summaries' card is refused, with the
    /// app's reason a summary must be had (PLAN's S18f).
    static func depthNotOffered(smart: Bool = false) -> APIProblem {
        let none = smart ? "you have no summary stored" : "none of this collection's documents has one stored"
        return APIProblem(.conflict, code: "DEPTH_NOT_OFFERED",
                          detail: "Summary only shows a summary of each document, and \(none). \(SummariesNotStored.appsReason)")
    }

    /// Summary only, set on a document whose document has no summary stored, with the app's reason.
    static func documentDepthNotOffered() -> APIProblem {
        APIProblem(.conflict, code: "DEPTH_NOT_OFFERED",
                   detail: "Summary only shows this document's summary, and it has none stored. \(SummariesNotStored.appsReason)")
    }

    static func notFound(_ id: String) -> APIProblem {
        APIProblem(.notFound, code: "COLLECTION_NOT_FOUND", detail: "You have no collection with the id \(id).")
    }

    /// The Add to Collection picker's refusal of a smart collection, in its words: the kit's since FRUS-Explorer#2202
    /// (`CollectionPickerCopy.addFailureSmartCollection`).
    static func smart() -> APIProblem {
        APIProblem(.conflict, code: "COLLECTION_IS_SMART", detail: CollectionPickerCopy.addFailureSmartCollection)
    }
}

/// The kit's Collections sentences (Copy-6m) in the server's words, where they speak of the device (PLAN's rule 5; each
/// listed in `docs/prep/upstream-copy-6m-strings.md` for FRUS-Explorer#2197).
enum CollectionWords {
    /// `CollectionScreenCopy.previewMissingVolumes`: a server downloads no volume, and its folder of volumes lacks these.
    static func missingVolumes(_ count: Int) -> String {
        CollectionScreenCopy.previewMissingVolumes(count, locale: SearchItem.locale)
            .replacingOccurrences(of: " not downloaded", with: " not on this server")
    }

    /// `CollectionSavedTemplates.savedSentence(name:)` (L47, PLAN's S33f): a template saved here is listed for every
    /// collection on this server, where the app's travels to each of the user's devices. The device's words end the
    /// kit's sentence, so the name, whatever it holds, is left as typed.
    static func templateSaved(name: String) -> String {
        let sentence = CollectionSavedTemplates.savedSentence(name: name)
        guard sentence.hasSuffix(templateDevices) else { return sentence }
        return String(sentence.dropLast(templateDevices.count)) + " on this server."
    }

    /// The words that end the kit's line for a template saved, which speak of the user's devices.
    static let templateDevices = ", on each of your devices."
}
