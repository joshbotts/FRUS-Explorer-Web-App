// The collection editor's rules (PLAN's S18d), over the research data export's values of a collection,
// `CollectionExport` and its `CollectionEntryExport`s, which the store's rows map to. The outline's
// core is FRUSCoreKit's (`CollectionOutline`: the depths, the section ranges and the move order, over
// `StructuralRef`), and so are the templates' seven settings and the lines that say what they change,
// the kinds, the block types and the naming; what the app keeps over its SwiftData models is mirrored
// here, each rule from the file and type the comment names, and `CollectionParityTests` holds each to
// the app's source at the pin: `CollectionOutline+App.swift`'s normalize, indent and outdent;
// `CollectionEntryData.swift`'s `CollectionEntryOrdering` and `sortedByDate`; the editor's appends,
// deletes and moves, and the name as its Name commits it and as the Rename alert does (`CollectionEditorCommit`, in
// `CollectionEditorView.swift`); what a row holds that its delete would take, which the app asks about
// first since FRUS-Explorer#1941 (`CollectionEntryDeletion`, in `CollectionEntryRows.swift`); the
// document and excerpt appends (`CollectionDocumentDiscovery`,
// `CollectionExcerpts`); `Collection.duplicate(in:)`, the footnote flags, `documentCount` and
// `SmartCollectionRule` (`Models/Collection.swift`); step 1's seven as a template writes them and its
// Undo puts them back, `applyDocuments(_:)`, `documentFields` and `matches(_:)` (`CollectionExporter+App.swift`,
// L44), and the choice that writes them (`CollectionDocumentsStep`, in `CollectionCompositionRows.swift`), from
// PLAN's S33a; step 2's rows, a block's row at its usual place, a whole apparatus applied and its *Undo*, and the line
// of coverage (`CollectionApparatusRows`, in `CollectionOutline+App.swift`, L44 and L50), with the line under the
// Note's tick (`CollectionApparatusStep.wantsNoteOnTheText`, L58), from PLAN's S33b; and the inspector's selections,
// resolved defaults and, from PLAN's S18f, its headnote card (`CollectionEntryInspector.swift`).

import FRUSCoreKit
import FRUSLightCore
import Foundation

/// `Collection.DocumentFields` (L44): the stored fields step 1's seven are read from, each as it is stored, so that a
/// template choice's *Undo* puts back exactly what was there: a footnote flag left unset, which reads from the legacy
/// `footnoteStyle`, is unset again, where writing the seven back would set it. A field the record lacks, as an imported
/// one can, is none here too, and a value the kit does not name, which an import keeps as it came, goes back as it was.
public struct CollectionDocumentFields: Codable, Equatable, Sendable {
    public var opening: String?
    public var defaultBodyDepth: String?
    public var footnoteStyle: String?
    public var includeFootnotes: Bool?
    public var includeSourceNote: Bool?
    public var includeNotes: Bool?
    public var applyHighlights: Bool?
    public var defaultIncludeHeadnote: Bool?

    /// The eight, by the names a body gives them.
    enum CodingKeys: String, CodingKey, CaseIterable {
        case opening, defaultBodyDepth, footnoteStyle, includeFootnotes, includeSourceNote, includeNotes, applyHighlights
        case defaultIncludeHeadnote
    }
}

/// `CollectionApparatusRows.Undo` (L44): what *Undo* needs to put one of step 2's changes back, which the browser keeps
/// while the step is open and sends back: each row the change removed, by its place before the change and its type, in
/// the outline's order; the rows it inserted; and the contents list's style and the word cloud as they were stored, a
/// field the record lacked none again.
public struct CollectionApparatusUndo: Codable, Equatable, Sendable {
    /// A row the change removed.
    public struct Removed: Codable, Equatable, Sendable {
        /// Its place in the outline before the change.
        public var index: Int
        /// A `CollectionGeneratedBlockType` raw value.
        public var type: String
    }

    public var removed: [Removed]
    /// The ids of the rows the change inserted.
    public var added: [String]
    public var tocStyle: String?
    public var includeWordCloud: Bool?

    /// The four, by the names a body gives them.
    enum CodingKeys: String, CodingKey, CaseIterable {
        case removed, added, tocStyle, includeWordCloud
    }
}

/// `CollectionDateSort`'s two orders (L173, PLAN's S42b), each every entry's id in its place, which the browser keeps while
/// the order a *Sort by Date* left stands, and sends back: with its *Undo*, which puts the first of them back, and with a
/// sort made straight after it, since sorts in a row are one change to the reader's order.
public struct CollectionDateSortOrders: Codable, Equatable, Sendable {
    /// `orderBefore`: the reader's own order, the one the sort found, or the first of several in a row found.
    public var before: [UUID]
    /// `orderAfter`: the order the sort left.
    public var after: [UUID]

    enum CodingKeys: String, CodingKey { case before, after }

    init(before: [UUID], after: [UUID]) {
        self.before = before
        self.after = after
    }

    /// The two and no more, as a body holds only the fields its route takes.
    public init(from decoder: any Decoder) throws {
        let given = try decoder.container(keyedBy: CollectionRoutes.PresetUndo.AnyKey.self).allKeys.map(\.stringValue)
        if let unknown = given.sorted().first(where: { CodingKeys(stringValue: $0) == nil }) {
            throw CollectionRoutes.invalidField(decoder.codingPath.first?.stringValue ?? "undo",
                                                "\(unknown) is not one of a sort's two orders, before and after.")
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        before = try container.decode([UUID].self, forKey: .before)
        after = try container.decode([UUID].self, forKey: .after)
    }
}

enum CollectionEditing {

    // MARK: - Ordering (`CollectionEntryOrdering`)

    /// The entries in the order they sit, `CollectionEntryOrdering.modelOrder(of:)` with no outline: by
    /// position, and at a shared position by id.
    static func modelOrder(_ entries: [CollectionEntryExport]) -> [CollectionEntryExport] {
        entries.sorted { a, b in
            a.sortOrder != b.sortOrder ? a.sortOrder < b.sortOrder : a.id.uuidString < b.id.uuidString
        }
    }

    /// `CollectionDocumentDiscovery.bulkDocumentLimit`: the most documents one add takes.
    static let bulkDocumentLimit = 1_000

    /// `CollectionEntryOrdering.backMatterRoom`: the positions an append moves the back matter past what it adds,
    /// when it has to move it (FRUS-Explorer#1995, #2029), the bulk add's limit.
    static let backMatterRoom = bulkDocumentLimit

    /// `CollectionEntryOrdering.backMatter(of:)`: the places in `ordered`, a collection's entries in model order, of
    /// the entries an append goes ahead of, its back matter: the apparatus blocks after its last entry of any other
    /// kind, or in a collection of nothing but blocks, those after the ones that open it as front matter. None where
    /// the collection ends in another kind of entry.
    static func backMatter(of ordered: [CollectionEntryExport]) -> Range<Int> {
        if let last = ordered.lastIndex(where: { $0.entryKind != .generated }) {
            return (last + 1)..<ordered.endIndex
        }
        let leads = ordered.prefix { entry in
            CollectionGeneratedBlockType(rawValue: entry.generatedBlockType ?? "")?.defaultPosition == .frontMatter
        }
        return leads.endIndex..<ordered.endIndex
    }

    /// `CollectionEntryOrdering.nextSortOrder(in:outline:count:)` over the collection's entries, in model order: the
    /// position the first of `count` appended entries takes, the others following it, one past the highest held
    /// ahead of the back matter, or 0 when there is none, never a count; and the back matter moved up, in its order,
    /// to `backMatterRoom` positions past them where its first position is not past them. The web's own where the
    /// positions leave no room for them, as an import of an edited file can: the entries are renumbered in their
    /// order first, where the app's arithmetic would trap, and with it a server every user shares.
    static func nextSortOrder(making count: Int, in collection: inout CollectionExport) -> Int {
        let highest = collection.entries.map(\.sortOrder).max() ?? -1
        if highest > Int.max - (count + backMatterRoom + collection.entries.count + 1) { renumber(&collection.entries) }
        let back = backMatter(of: collection.entries)
        let next = (collection.entries[..<back.lowerBound].map(\.sortOrder).max() ?? -1) + 1
        if let first = back.first, collection.entries[first].sortOrder < next + count {
            for (offset, index) in back.enumerated() {
                collection.entries[index].sortOrder = next + count + backMatterRoom + offset
            }
        }
        return next
    }

    /// `CollectionEntryOrdering.insertAppended(_:into:)`: `entry`, just appended, put where the collection holds it,
    /// before the first entry that sits after it, which is the back matter when the collection has any, else at the
    /// end.
    static func insertAppended(_ entry: CollectionEntryExport, into collection: inout CollectionExport) {
        collection.entries.insert(entry, at: collection.entries.firstIndex { $0.sortOrder > entry.sortOrder } ?? collection.entries.endIndex)
    }

    /// `CollectionEntryOrdering.renumber(_:in:)` over the whole outline, which holds every entry the
    /// store does: `0..<n` in its order.
    static func renumber(_ outline: inout [CollectionEntryExport]) {
        for index in outline.indices { outline[index].sortOrder = index }
    }

    // MARK: - The outline (`CollectionOutline+App.swift`)

    /// `CollectionOutline.StructuralRef(_ entry:)`.
    static func ref(_ entry: CollectionEntryExport) -> CollectionOutline.StructuralRef {
        CollectionOutline.StructuralRef(isHeading: entry.entryKind == .heading, level: entry.level ?? 1,
                                        bodyDepthOverride: entry.bodyDepthOverride)
    }

    /// Each position's resolved depth, the kit's `resolvedDepths` over the outline.
    static func depths(_ outline: [CollectionEntryExport]) -> [Int] {
        CollectionOutline.resolvedDepths(outline.map(ref))
    }

    /// The section a heading owns, the kit's `sectionRange(of:refs:)`.
    static func sectionRange(of index: Int, in outline: [CollectionEntryExport]) -> Range<Int> {
        CollectionOutline.sectionRange(of: index, refs: outline.map(ref))
    }

    /// `CollectionOutline.normalize(_:)`: writes the resolved level onto each heading whose stored one
    /// differs, and onto no other.
    static func normalize(_ outline: inout [CollectionEntryExport]) {
        let resolved = depths(outline)
        for index in outline.indices where outline[index].entryKind == .heading {
            if outline[index].level != resolved[index] { outline[index].level = resolved[index] }
        }
    }

    /// `CollectionOutline.canIndent(_:in:)`: a heading below the cap whose nearest preceding heading
    /// sits at its level or deeper; the first heading never.
    static func canIndent(_ index: Int, in outline: [CollectionEntryExport]) -> Bool {
        canIndent(index, in: outline, depths: depths(outline))
    }

    /// The same over the outline's depths resolved already, as the editor's view gives each heading, so the
    /// view resolves the outline once rather than once for each heading (S18f).
    static func canIndent(_ index: Int, in outline: [CollectionEntryExport], depths resolved: [Int]) -> Bool {
        guard outline.indices.contains(index), outline[index].entryKind == .heading else { return false }
        let level = resolved[index]
        guard level < CollectionOutline.maxLevel else { return false }
        for i in stride(from: index - 1, through: 0, by: -1) where outline[i].entryKind == .heading {
            return resolved[i] >= level
        }
        return false
    }

    /// `CollectionOutline.canOutdent(_:in:)`: any heading deeper than level 1.
    static func canOutdent(_ index: Int, in outline: [CollectionEntryExport]) -> Bool {
        canOutdent(index, in: outline, depths: depths(outline))
    }

    static func canOutdent(_ index: Int, in outline: [CollectionEntryExport], depths resolved: [Int]) -> Bool {
        guard outline.indices.contains(index), outline[index].entryKind == .heading else { return false }
        return resolved[index] > 1
    }

    /// `CollectionOutline.indentSection(at:in:)`: the heading and every heading of its section a level
    /// deeper, capped, then normalized. Nothing when it cannot indent.
    static func indentSection(at index: Int, in outline: inout [CollectionEntryExport]) {
        guard canIndent(index, in: outline) else { return }
        shiftSection(at: index, by: +1, in: &outline)
        normalize(&outline)
    }

    /// `CollectionOutline.outdentSection(at:in:)`: the heading and its section's headings a level up,
    /// then normalized. Nothing when it cannot outdent.
    static func outdentSection(at index: Int, in outline: inout [CollectionEntryExport]) {
        guard canOutdent(index, in: outline) else { return }
        shiftSection(at: index, by: -1, in: &outline)
        normalize(&outline)
    }

    /// `CollectionOutline.shiftSection(at:by:items:)`, from the resolved depths.
    private static func shiftSection(at index: Int, by delta: Int, in outline: inout [CollectionEntryExport]) {
        let resolved = depths(outline)
        for i in sectionRange(of: index, in: outline) where outline[i].entryKind == .heading {
            outline[i].level = min(max(resolved[i] + delta, 1), CollectionOutline.maxLevel)
        }
    }

    /// `CollectionOutline.applyingMove(_:fromIndex:toOffset:)`: the kit's move order, a heading taking
    /// its section; nil for a move into its own block or one that changes nothing.
    static func applyingMove(_ outline: [CollectionEntryExport], fromIndex: Int, toOffset: Int) -> [CollectionEntryExport]? {
        guard let order = CollectionOutline.movedOrder(outline.map(ref), fromIndex: fromIndex, toOffset: toOffset) else {
            return nil
        }
        return order.map { outline[$0] }
    }

    /// The editors' `finishOutlineMutation()`: renumbered, then normalized, the order the Mac's
    /// manager learnt (1.10), since normalize reads the positions.
    static func finishOutlineMutation(_ outline: inout [CollectionEntryExport]) {
        renumber(&outline)
        normalize(&outline)
    }

    // MARK: - What a collection takes (`SmartCollectionRule`)

    /// `SmartCollectionRule.takesHandAddedEntries(savedSearchId:)`: only a collection with no link.
    static func takesHandAddedEntries(_ collection: CollectionExport) -> Bool {
        collection.savedSearchId == nil
    }

    /// `SmartCollectionRule.leavesOut(_:savedSearchId:)`: a smart collection's documents, headings,
    /// note blocks and passages, which everything it produces leaves out.
    static func leavesOut(_ kind: CollectionEntryKind, savedSearchId: UUID?) -> Bool {
        guard savedSearchId != nil else { return false }
        switch kind {
        case .document, .heading, .prose, .excerpt: return true
        case .generated, .unrecognized: return false
        }
    }

    /// `Collection.documentCount`: its `.document` entries, a document added twice counting twice.
    static func documentCount(_ entries: [CollectionEntryExport]) -> Int {
        entries.count { $0.entryKind == .document }
    }

    /// `CollectionDocumentDiscovery.duplicateDocumentKeys(in:)`: the keys more than one document entry
    /// holds, which the rows badge "Also in collection".
    static func duplicateDocumentKeys(in entries: [CollectionEntryExport]) -> Set<String> {
        var counts: [String: Int] = [:]
        for entry in entries where entry.entryKind == .document {
            counts["\(entry.volumeId)/\(entry.documentId)", default: 0] += 1
        }
        return Set(counts.filter { $0.value > 1 }.keys)
    }

    // MARK: - New entries

    /// `CollectionEntry.init(collectionId:documentId:volumeId:sortOrder:researchNoteId:selectedNoteIds:)`
    /// with every other stored property at its initial value: a document entry, level 1, no overrides.
    static func newEntry(documentId: String, volumeId: String, sortOrder: Int, at time: Date) -> CollectionEntryExport {
        CollectionEntryExport(id: UUID(), documentId: documentId, volumeId: volumeId, sortOrder: sortOrder,
                              researchNoteId: nil, selectedNoteIds: [], createdAt: time, lastModified: time,
                              kind: CollectionEntryKind.document.rawValue, level: 1, selectedHighlightIds: [])
    }

    /// `CollectionEntryOrdering.appendBlock(kind:to:outline:modelContext:)` and the editor's
    /// `addStructuralEntry(kind:)`: an empty section heading or note block at `nextSortOrder`, ahead of any back
    /// matter (FRUS-Explorer#2029), its text "", then the outline renumbered. Nothing for a smart collection, which
    /// takes neither, and nothing is renumbered for it.
    @discardableResult
    static func appendBlock(_ kind: CollectionEntryKind, to collection: inout CollectionExport, at time: Date) -> CollectionEntryExport? {
        guard takesHandAddedEntries(collection) else { return nil }
        var entry = newEntry(documentId: "", volumeId: "", sortOrder: nextSortOrder(making: 1, in: &collection), at: time)
        entry.kind = kind.rawValue
        entry.text = ""
        insertAppended(entry, into: &collection)
        renumber(&collection.entries)
        return collection.entries.first { $0.id == entry.id }
    }

    /// The editor's `addGeneratedEntry(type:)`: an apparatus block, which a smart collection takes too, at the place
    /// step 2's ticks put one (`CollectionApparatusRows.insert`, L44): a Chronology first, the others at the end, and
    /// the Note on the Text last; then the outline renumbered (`reindexEntries()`).
    @discardableResult
    static func addGeneratedEntry(_ type: CollectionGeneratedBlockType, to collection: inout CollectionExport,
                                  at time: Date) -> CollectionEntryExport {
        let entry = insert(type, into: &collection.entries, time: time)
        renumber(&collection.entries)
        return entry
    }

    /// `CollectionDocumentDiscovery.appendEntries(_:collection:sortedEntries:modelContext:)`, Add
    /// Documents' add: each document in the order given ahead of any back matter (FRUS-Explorer#2029), the first at
    /// `nextSortOrder` and each after it one more, a document the collection holds added again (decision A4).
    /// Nothing for a smart collection: whether it took them.
    @discardableResult
    static func appendEntries(_ documents: [DocumentKey], to collection: inout CollectionExport, at time: Date) -> Bool {
        guard takesHandAddedEntries(collection) else { return false }
        var next = nextSortOrder(making: documents.count, in: &collection)
        for document in documents {
            insertAppended(newEntry(documentId: document.documentId, volumeId: document.volumeId, sortOrder: next, at: time),
                           into: &collection)
            next += 1
        }
        return true
    }

    /// The Add to Collection picker's add of one document (`CollectionPickerSheet.addDocument(to:)`):
    /// nothing when a `.document` entry holds it already, an excerpt of it not counting, else
    /// `CollectionDocumentDiscovery.appendToCollection` at `nextSortOrder`, ahead of any back matter, renumbering
    /// nothing else. Whether it added it.
    static func appendToCollection(_ document: DocumentKey, to collection: inout CollectionExport, at time: Date) -> Bool {
        guard !collection.entries.contains(where: {
            $0.entryKind == .document && $0.documentId == document.documentId && $0.volumeId == document.volumeId
        }) else { return false }
        let order = nextSortOrder(making: 1, in: &collection)
        insertAppended(newEntry(documentId: document.documentId, volumeId: document.volumeId, sortOrder: order, at: time),
                       into: &collection)
        return true
    }

    // MARK: - Excerpts (`CollectionExcerpts`)

    /// `CollectionExcerptCapture`: the frozen passage, its document, and the anchors its source had.
    struct ExcerptCapture: Equatable, Sendable {
        let text: String
        let volumeId: String
        let documentId: String
        let start: Int?
        let end: Int?
        let renderingVersion: String?
        let colorTag: String?
    }

    /// `CollectionExcerpts.capture(from:)`: a highlight's passage, offsets, version and colour, its
    /// version nil when it stored none; nil for one with no passage.
    static func capture(from highlight: DocumentHighlightExport) -> ExcerptCapture? {
        guard !highlight.selectedText.isEmpty else { return nil }
        return ExcerptCapture(text: highlight.selectedText, volumeId: highlight.volumeId, documentId: highlight.documentId,
                              start: highlight.startOffset, end: highlight.endOffset,
                              renderingVersion: highlight.renderingVersion.isEmpty ? nil : highlight.renderingVersion,
                              colorTag: highlight.colorTag)
    }

    /// `CollectionExcerpts.makeEntry(from:collectionId:sortOrder:)`: an `.excerpt` entry with the
    /// passage as its text, the document as its provenance and the anchors copied as they are.
    static func makeEntry(from capture: ExcerptCapture, sortOrder: Int, at time: Date) -> CollectionEntryExport {
        var entry = newEntry(documentId: capture.documentId, volumeId: capture.volumeId, sortOrder: sortOrder, at: time)
        entry.kind = CollectionEntryKind.excerpt.rawValue
        entry.text = capture.text
        entry.excerptStart = capture.start
        entry.excerptEnd = capture.end
        entry.excerptRenderingVersion = capture.renderingVersion
        entry.excerptColorTag = capture.colorTag
        return entry
    }

    /// `CollectionExcerpts.append(_:to:sortedEntries:modelContext:)`: each capture an excerpt ahead of any back
    /// matter (FRUS-Explorer#2029), in order, from `nextSortOrder`; nothing for a smart collection. Whether it took
    /// them.
    @discardableResult
    static func appendExcerpts(_ captures: [ExcerptCapture], to collection: inout CollectionExport, at time: Date) -> Bool {
        guard takesHandAddedEntries(collection) else { return false }
        var next = nextSortOrder(making: captures.count, in: &collection)
        for capture in captures {
            insertAppended(makeEntry(from: capture, sortOrder: next, at: time), into: &collection)
            next += 1
        }
        return true
    }

    // MARK: - Deletes and moves (`CollectionEditorView`)

    /// The editor's `deleteHeadingOnly(at:)`, and `deleteVisibleRow(_:)` for any other row: the one
    /// entry, a heading's contents left where they are and its sub-headings lifted by normalize, then
    /// `finishOutlineMutation()`. The store deletes its headnote draft with it.
    static func deleteEntry(at index: Int, in collection: inout CollectionExport) {
        guard collection.entries.indices.contains(index) else { return }
        collection.entries.remove(at: index)
        finishOutlineMutation(&collection.entries)
    }

    /// What a row holds of the reader's that its delete takes with it, `CollectionEntryDeletion.Holding`
    /// (`CollectionEntryRows.swift`, FRUS-Explorer#1941): its raw value is an entry's `holds`, which
    /// the editor's row asks about before it deletes, in the words the app's dialog has for it.
    enum DeletionHolding: String, Codable, Sendable {
        /// A note block's text.
        case noteBlockText
        /// A heading's section defaults.
        case sectionDefaults
        /// A document's headnote draft, which its delete takes with it.
        case documentHeadnote
        /// A document's own settings in the collection.
        case documentSettings
    }

    /// `CollectionEntryDeletion.holding(_:hasHeadnoteDraft:)`: what `entry` holds of the reader's, or
    /// nil for a row that holds nothing and goes at once, as an excerpt, an apparatus block and an
    /// entry a newer build wrote always do.
    static func deletionHolding(_ entry: CollectionEntryExport, hasHeadnoteDraft: Bool) -> DeletionHolding? {
        switch entry.entryKind {
        case .prose:
            let plain = entry.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            // A block written before rich text kept a JSON body and no plain projection until it is
            // migrated, so a body with no `text` counts as text.
            return !plain.isEmpty || (entry.text == nil && entry.richText != nil) ? .noteBlockText : nil
        case .heading:
            return hasSectionDefaults(entry) ? .sectionDefaults : nil
        case .document:
            if hasHeadnoteDraft { return .documentHeadnote }
            return hasDocumentSettings(entry) ? .documentSettings : nil
        case .excerpt, .generated, .unrecognized:
            return nil
        }
    }

    /// `CollectionEntryDeletion.hasSectionDefaults(_:)`: whether a heading sets any default for the
    /// documents of its section, its headnote default among them (L43).
    static func hasSectionDefaults(_ entry: CollectionEntryExport) -> Bool {
        entry.bodyDepthOverride != nil || entry.applyHighlightsOverride != nil
            || entry.includeNotesOverride != nil || entry.includeSourceNoteOverride != nil
            || entry.includeFootnotesOverride != nil || entry.summaryPromptIdOverride != nil
            || entry.includeRelatedDocuments != nil || entry.headnoteDefault != nil
    }

    /// `CollectionEntryDeletion.hasDocumentSettings(_:)`: whether a document row carries a choice of
    /// the reader's, a title or a date line (L43), a depth, an override, a headnote setting or pick, or
    /// a selection of its notes or highlights. The export's highlight selection is optional where the
    /// model's is a list.
    static func hasDocumentSettings(_ entry: CollectionEntryExport) -> Bool {
        let title = entry.titleOverride?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let dateLine = entry.dateLine?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !title.isEmpty || !dateLine.isEmpty || hasSectionDefaults(entry)
            || entry.includeHeadnote != nil || entry.headnoteSummaryId != nil
            || !entry.selectedNoteIds.isEmpty || entry.researchNoteId != nil
            || !(entry.selectedHighlightIds ?? []).isEmpty
    }

    /// The editor's `deleteSection(at:)`: the heading and every entry of its section, then
    /// `finishOutlineMutation()`.
    static func deleteSection(at index: Int, in collection: inout CollectionExport) {
        let range = sectionRange(of: index, in: collection.entries)
        guard range.upperBound <= collection.entries.count else { return }
        collection.entries.removeSubrange(range)
        finishOutlineMutation(&collection.entries)
    }

    /// The editor's `moveVisibleRows(_:to:visible:)` once a row and its drop are full-outline
    /// positions: the kit's move, then `finishOutlineMutation()`. Whether it moved anything.
    @discardableResult
    static func move(from index: Int, to offset: Int, in collection: inout CollectionExport) -> Bool {
        guard let reordered = applyingMove(collection.entries, fromIndex: index, toOffset: offset) else { return false }
        collection.entries = reordered
        finishOutlineMutation(&collection.entries)
        return true
    }

    // MARK: - Sort by Date (`CollectionDateSort`, `CollectionEntryData.sortedByDate`)

    /// The two scopes of Sort by Date (`CollectionDateSortScope`).
    enum DateSortScope: String, CaseIterable, Sendable {
        case wholeCollection
        case withinSections
    }

    /// `CollectionDateSort` (L173, PLAN's S42b): what a *Sort by Date* did to a collection's order, which its line says, and
    /// the order its *Undo* puts back.
    struct DateSort: Equatable, Sendable {
        /// Both orders, for the browser to keep.
        let orders: CollectionDateSortOrders
        /// How many documents the sort put in order: every document of the outline, moved or not.
        let documentCount: Int
        /// How many of them are in another section than in the reader's own order: under another heading, of any depth, or
        /// under one where they were ahead of the first, or the other way round.
        let changedSectionCount: Int

        init(from before: [CollectionEntryExport], to after: [CollectionEntryExport]) {
            orders = CollectionDateSortOrders(before: before.map(\.id), after: after.map(\.id))
            let documents = before.filter { $0.entryKind == .document }
            documentCount = documents.count
            let old = Self.headings(in: before), new = Self.headings(in: after)
            changedSectionCount = documents.count { old[$0.id] != new[$0.id] }
        }

        /// The heading each document of `outline` is under, by the document's id. One ahead of the first heading has none.
        private static func headings(in outline: [CollectionEntryExport]) -> [UUID: UUID] {
            var heading: UUID?
            var byDocument: [UUID: UUID] = [:]
            for entry in outline {
                if entry.entryKind == .heading {
                    heading = entry.id
                } else if entry.entryKind == .document, let heading {
                    byDocument[entry.id] = heading
                }
            }
            return byDocument
        }

        /// Whether the reader's own order changed. Where it did not, there is nothing to undo.
        var changedOrder: Bool { orders.before != orders.after }

        /// `sentence(locale:)`, the sort's line: how many documents were sorted, and how many of them moved to another
        /// section, where any did; or that they were in date order already, where nothing moved.
        var sentence: String {
            guard changedOrder else {
                return appWords("collection.sort.date.change.none", "These documents were already in date order.")
            }
            let documents = CountCopy.documents(documentCount, locale: SearchItem.locale)
            guard changedSectionCount > 0 else {
                return String(format: appWords("collection.sort.date.change.sorted", "Sorted %@ by date."), documents)
            }
            // Never one, as the app has it: a document that leaves a section has taken another's place.
            let moved = appWords("collection.sort.date.change.moved",
                                 "Sorted %2$@ by date. That moved %1$@ of them to another section.")
            return CountCopy.phrase(changedSectionCount, one: moved, many: moved, then: [documents], locale: SearchItem.locale)
        }
    }

    /// `CollectionDateSort.apply(_:to:in:documentDates:manifest:after:)`: the documents in date order in `scope`, and the
    /// entries numbered in the new order. A sort that moves nothing writes nothing (PLAN's S38a). `last` is the sort the
    /// page holds, if any: while its order stands, what this one did is counted from the order that one found, and so is
    /// its Undo.
    @discardableResult
    static func sortByDate(_ scope: DateSortScope, in collection: inout CollectionExport, documentDates: [String: String],
                           manifest: [VolumeManifestEntry], after last: CollectionDateSortOrders? = nil) -> DateSort {
        let sorted = sortedByDate(collection.entries, scope, documentDates: documentDates, manifest: manifest)
        let sort = DateSort(from: last.flatMap { ownOrder($0, of: collection.entries) } ?? collection.entries, to: sorted)
        guard sorted.map(\.id) != collection.entries.map(\.id) else { return sort }
        collection.entries = sorted
        renumber(&collection.entries)
        return sort
    }

    /// `CollectionDateSort.ownOrder(of:)`: `outline`'s entries in the reader's own order, or nil once the order the sort left
    /// no longer stands. Nil too, the web's own, for a `before` that is no reordering of them, which no sort's answer gives:
    /// the entries it does not name would be deleted.
    private static func ownOrder(_ orders: CollectionDateSortOrders, of outline: [CollectionEntryExport]) -> [CollectionEntryExport]? {
        guard outline.map(\.id) == orders.after else { return nil }
        var entries = Dictionary(grouping: outline, by: \.id)
        let own: [CollectionEntryExport] = orders.before.compactMap { id in
            guard entries[id]?.isEmpty == false else { return nil }
            return entries[id]?.removeFirst()
        }
        return own.count == outline.count ? own : nil
    }

    /// `CollectionDateSort.undo(outline:in:)`: the entries in the reader's own order again, and numbered in it. Whether they
    /// are: once the sort's own order no longer stands, putting the other back would lose what has changed since, and
    /// nothing is written.
    static func undoSort(_ orders: CollectionDateSortOrders, in collection: inout CollectionExport) -> Bool {
        guard let own = ownOrder(orders, of: collection.entries) else { return false }
        collection.entries = own
        renumber(&collection.entries)
        return true
    }

    /// `CollectionEntryData.sortedByDate(_:documentDates:manifest:withinSections:)`: the documents reordered by their
    /// dates into the places documents hold, every other entry staying put, across the collection or within each
    /// heading's run.
    private static func sortedByDate(_ entries: [CollectionEntryExport], _ scope: DateSortScope,
                                     documentDates: [String: String], manifest: [VolumeManifestEntry]) -> [CollectionEntryExport] {
        // Built with a loop, so that a duplicate manifest row cannot crash the sort.
        var volumeDateMap: [String: String] = [:]
        for entry in manifest {
            if let date = entry.dateRange.earliest { volumeDateMap[entry.volumeId] = date }
        }
        guard scope == .withinSections else {
            return globalSortedByDate(entries, documentDates: documentDates, volumeDateMap: volumeDateMap)
        }
        var result: [CollectionEntryExport] = []
        result.reserveCapacity(entries.count)
        var run: [CollectionEntryExport] = []
        for entry in entries {
            if entry.entryKind == .heading, !run.isEmpty {
                result.append(contentsOf: globalSortedByDate(run, documentDates: documentDates, volumeDateMap: volumeDateMap))
                run = []
            }
            run.append(entry)
        }
        if !run.isEmpty {
            result.append(contentsOf: globalSortedByDate(run, documentDates: documentDates, volumeDateMap: volumeDateMap))
        }
        return result
    }

    /// `CollectionEntryData.globalSortedByDate`: the document entries by their day, else their volume's
    /// earliest, else "9999", into the slots documents hold.
    private static func globalSortedByDate(_ entries: [CollectionEntryExport], documentDates: [String: String],
                                           volumeDateMap: [String: String]) -> [CollectionEntryExport] {
        let sortedDocs = entries
            .filter { $0.entryKind == .document }
            .sorted { a, b in
                let aDate = documentDates["\(a.volumeId)/\(a.documentId)"] ?? volumeDateMap[a.volumeId] ?? "9999"
                let bDate = documentDates["\(b.volumeId)/\(b.documentId)"] ?? volumeDateMap[b.volumeId] ?? "9999"
                return aDate < bDate
            }
        var docs = sortedDocs.makeIterator()
        return entries.map { $0.entryKind == .document ? (docs.next() ?? $0) : $0 }
    }

    // MARK: - Composition (`Models/Collection.swift`, `CollectionExporter+App.swift`)

    /// `Collection.effectiveIncludeFootnotes`: the stored flag, else what the legacy style meant.
    static func effectiveIncludeFootnotes(_ collection: CollectionExport) -> Bool {
        collection.includeFootnotes
            ?? CollectionFootnoteStyle.derivedFlags(fromStyleRawValue: collection.footnoteStyle ?? "all").footnotes
    }

    /// `Collection.effectiveIncludeSourceNote`.
    static func effectiveIncludeSourceNote(_ collection: CollectionExport) -> Bool {
        collection.includeSourceNote
            ?? CollectionFootnoteStyle.derivedFlags(fromStyleRawValue: collection.footnoteStyle ?? "all").sourceNote
    }

    /// `Collection.writeFootnoteFlags(footnotes:sourceNote:)`, both effective setters' one write: the
    /// two flags and the legacy style that best fits them, for old readers.
    static func writeFootnoteFlags(footnotes: Bool, sourceNote: Bool, to collection: inout CollectionExport) {
        collection.includeFootnotes = footnotes
        collection.includeSourceNote = sourceNote
        collection.footnoteStyle = CollectionFootnoteStyle.bestFitRawValue(footnotes: footnotes, sourceNote: sourceNote)
    }

    // MARK: - Step 1, Documents (L44: `CollectionExporter+App.swift`, `CollectionCompositionRows.swift`)

    /// `Collection.documentSettings`: the collection's seven step-1 settings, read as its export reads them, which a
    /// template's card is compared with and step 1's line says changed.
    static func documentSettings(_ collection: CollectionExport) -> CollectionDocumentSettings {
        CollectionDocumentSettings(composing: collection)
    }

    /// `Collection.applyDocuments(_:)`: writes step 1's seven settings, which choosing a document template does, and
    /// nothing else: not the apparatus, the summary prompt, a section's or a document's own settings, the citation
    /// style, the wording or the title page. The footnote pair goes through the effective setters, which keep the
    /// legacy `footnoteStyle` for 1.0's readers.
    static func applyDocuments(_ settings: CollectionDocumentSettings, to collection: inout CollectionExport) {
        collection.opening = (settings.opening == .volumeHeading ? CollectionDocumentPlan.Opening.volumeHeading
                                                                 : CollectionDocumentPlan.Opening.citation).rawValue
        collection.defaultBodyDepth = settings.bodyDepth.rawValue
        writeFootnoteFlags(footnotes: settings.footnotes, sourceNote: effectiveIncludeSourceNote(collection), to: &collection)
        writeFootnoteFlags(footnotes: effectiveIncludeFootnotes(collection), sourceNote: settings.sourceNote, to: &collection)
        collection.includeNotes = settings.notes
        collection.applyHighlights = settings.highlights
        collection.defaultIncludeHeadnote = settings.headnotes
    }

    /// `Collection.documentFields`' getter: the fields as stored.
    static func documentFields(of collection: CollectionExport) -> CollectionDocumentFields {
        CollectionDocumentFields(opening: collection.opening, defaultBodyDepth: collection.defaultBodyDepth,
                                 footnoteStyle: collection.footnoteStyle, includeFootnotes: collection.includeFootnotes,
                                 includeSourceNote: collection.includeSourceNote, includeNotes: collection.includeNotes,
                                 applyHighlights: collection.applyHighlights,
                                 defaultIncludeHeadnote: collection.defaultIncludeHeadnote)
    }

    /// `Collection.documentFields`' setter: writes each back as given, *Undo*'s write.
    static func setDocumentFields(_ fields: CollectionDocumentFields, to collection: inout CollectionExport) {
        collection.opening = fields.opening
        collection.defaultBodyDepth = fields.defaultBodyDepth
        collection.footnoteStyle = fields.footnoteStyle
        collection.includeFootnotes = fields.includeFootnotes
        collection.includeSourceNote = fields.includeSourceNote
        collection.includeNotes = fields.includeNotes
        collection.applyHighlights = fields.applyHighlights
        collection.defaultIncludeHeadnote = fields.defaultIncludeHeadnote
    }

    /// `CollectionPreset.matches(_:)`: whether this template is the one in force for `collection`, its seven step-1
    /// settings the collection's. Step 2 is not compared, since a template's apparatus is only suggested (decision 157).
    static func matches(_ preset: CollectionPreset, _ collection: CollectionExport) -> Bool {
        preset.documents == documentSettings(collection)
    }

    /// `CollectionDocumentsStep.choose(_:as:)`: writes a template's seven, one of the six's or a saved template's (L47),
    /// and keeps what was there for *Undo* with the line that says what changed, old to new
    /// (`CollectionDocumentSettings.changeSentence(to:)`). No block is added, since a template sets step 1 alone
    /// (decision 157).
    static func choose(_ documents: CollectionDocumentSettings,
                       in collection: inout CollectionExport) -> (before: CollectionDocumentFields, sentence: String) {
        let before = documentFields(of: collection)
        let old = documentSettings(collection)
        applyDocuments(documents, to: &collection)
        return (before, old.changeSentence(to: documents))
    }

    /// `Collection.applyNewCollectionDefaults(citationStyle:)` (L43): what a collection the reader has just made starts
    /// with, the volume's heading leading each document (decision 159) and the style chosen in Settings ▸ Display
    /// (decision 160), 1.0's other settings as the model's defaults give them. A collection that arrives any other way, by
    /// Duplicate, from a file, from an export or as a snapshot, keeps what it carries.
    static func applyNewCollectionDefaults(citationStyle: CitationStyle, to collection: inout CollectionExport) {
        collection.opening = CollectionDocumentPlan.Opening.volumeHeading.rawValue
        collection.citationStyle = citationStyle.rawValue
    }

    /// `CitationStyle.current`: the style chosen in Settings ▸ Display, the user's synced `citationStyleRaw`, History at
    /// State where none is chosen or the one chosen is not a style this build knows.
    static func currentCitationStyle(_ raw: String) -> CitationStyle {
        guard let style = CitationStyle(rawValue: raw) else { return .historyAtState }
        return style
    }

    // MARK: - Step 2, Apparatus (L44: `CollectionApparatusRows`, in `CollectionOutline+App.swift`)

    /// `CollectionApparatusRows.blockType(of:)`: the block type `entry` is a row of, or none for any other row, a block
    /// type this build does not know among them.
    static func blockType(of entry: CollectionEntryExport) -> CollectionGeneratedBlockType? {
        guard entry.entryKind == .generated, let raw = entry.generatedBlockType else { return nil }
        return CollectionGeneratedBlockType(rawValue: raw)
    }

    /// `CollectionApparatusRows.blocks(in:)`: the block types `outline` has a row of.
    static func blocks(in outline: [CollectionEntryExport]) -> Set<CollectionGeneratedBlockType> {
        Set(outline.compactMap(blockType(of:)))
    }

    /// `CollectionApparatusRows.settings(of:outline:)`: step 2's state, the collection's contents list's style and word
    /// cloud, each a stored value the model's default stands for where the record has none, and the blocks its outline
    /// has a row of.
    static func apparatus(_ collection: CollectionExport) -> CollectionApparatusSettings {
        CollectionApparatusSettings(contentsStyle: CollectionToCStyle(rawValue: storedTocStyle(collection)) ?? .citation,
                                    wordCloud: storedWordCloud(collection), blocks: blocks(in: collection.entries))
    }

    /// The contents list's style as the app's model stores it: the record's, or the model's default, `citation`, where a
    /// record from before the field has none.
    static func storedTocStyle(_ collection: CollectionExport) -> String {
        collection.tocStyle ?? CollectionToCStyle.citation.rawValue
    }

    /// The word cloud as the app's model stores it: the record's, or the model's default, off.
    static func storedWordCloud(_ collection: CollectionExport) -> Bool {
        collection.includeWordCloud ?? false
    }

    /// `CollectionApparatusRows.insertionIndex(for:in:)`: where a new row of `type` goes in `outline` (the design's
    /// §4.3), a Chronology first, the Note on the Text last, and any other block at the end, but ahead of the Note on the
    /// Text where the outline ends with one, so that the Note stays last.
    static func insertionIndex(for type: CollectionGeneratedBlockType, in outline: [CollectionEntryExport]) -> Int {
        switch type.defaultPosition {
        case .frontMatter:
            return 0
        case .backMatter:
            guard type != .noteOnTheText else { return outline.count }
            var index = outline.count
            while index > 0, blockType(of: outline[index - 1]) == .noteOnTheText { index -= 1 }
            return index
        }
    }

    /// `CollectionApparatusRows.insert(_:into:outline:at:modelContext:)`: a new row of `type`, an entry with no
    /// document, at `index`, held to the outline, or at its usual place. The caller renumbers, as after any outline
    /// change.
    @discardableResult
    static func insert(_ type: CollectionGeneratedBlockType, into outline: inout [CollectionEntryExport], at index: Int? = nil,
                       time: Date) -> CollectionEntryExport {
        var entry = newEntry(documentId: "", volumeId: "", sortOrder: 0, at: time)
        entry.kind = CollectionEntryKind.generated.rawValue
        entry.generatedBlockType = type.rawValue
        let place = min(max(index ?? insertionIndex(for: type, in: outline), 0), outline.count)
        outline.insert(entry, at: place)
        return entry
    }

    /// `CollectionApparatusRows.apply(_:to:outline:modelContext:)`, the editor's `applyApparatus(_:)`: every row of a
    /// block type `target` does not have removed, a row of each type it has and the outline does not inserted at its
    /// usual place, in step 2's order, and the contents list's style and the word cloud written where they differ; then
    /// the outline renumbered and normalized (`finishOutlineMutation()`). What *Undo* needs, with the line that says
    /// what changed (`CollectionApparatusChange`).
    static func applyApparatus(_ target: CollectionApparatusSettings, to collection: inout CollectionExport,
                               at time: Date) -> (undo: CollectionApparatusUndo, change: CollectionApparatusChange) {
        let before = apparatus(collection)
        let tocStyle = collection.tocStyle, wordCloud = collection.includeWordCloud
        var removed: [(index: Int, type: CollectionGeneratedBlockType)] = []
        for (index, entry) in collection.entries.enumerated() {
            if let type = blockType(of: entry), !target.blocks.contains(type) { removed.append((index, type)) }
        }
        for item in removed.reversed() { collection.entries.remove(at: item.index) }
        var added: [UUID] = []
        for type in target.orderedBlocks where !blocks(in: collection.entries).contains(type) {
            added.append(insert(type, into: &collection.entries, time: time).id)
        }
        if storedTocStyle(collection) != target.contentsStyle.rawValue { collection.tocStyle = target.contentsStyle.rawValue }
        if storedWordCloud(collection) != target.wordCloud { collection.includeWordCloud = target.wordCloud }
        finishOutlineMutation(&collection.entries)
        let undo = CollectionApparatusUndo(removed: removed.map { .init(index: $0.index, type: $0.type.rawValue) },
                                 added: added.map(\.uuidString), tocStyle: tocStyle, includeWordCloud: wordCloud)
        return (undo, CollectionApparatusChange(from: before, to: target))
    }

    /// `CollectionApparatusRows.undo(_:collection:outline:modelContext:)`, the editor's `undoApparatus(_:)`: the rows the
    /// change inserted removed, each row it removed inserted again at its place, and the contents list's style and the
    /// word cloud written back as they were stored; then the outline renumbered and normalized. A row the change
    /// inserted that is gone already is passed over, and a place past the outline's end is its end. Only a block's row is
    /// removed: a change inserts nothing else, and since the browser keeps what Undo needs, an id that names a document,
    /// a heading or any other entry is passed over too.
    static func undoApparatus(_ undo: CollectionApparatusUndo, to collection: inout CollectionExport, at time: Date) {
        let added = Set(undo.added.compactMap(UUID.init(uuidString:)))
        for index in collection.entries.indices.reversed()
            where added.contains(collection.entries[index].id) && collection.entries[index].entryKind == .generated {
            collection.entries.remove(at: index)
        }
        for item in undo.removed {
            guard let type = CollectionGeneratedBlockType(rawValue: item.type) else { continue }
            insert(type, into: &collection.entries, at: item.index, time: time)
        }
        if collection.tocStyle != undo.tocStyle { collection.tocStyle = undo.tocStyle }
        if collection.includeWordCloud != undo.includeWordCloud { collection.includeWordCloud = undo.includeWordCloud }
        finishOutlineMutation(&collection.entries)
    }

    /// `CollectionApparatusRows.coverageLine(for:in:index:)` (L50): the line of coverage under `type`'s tick and on its
    /// row in the outline, what the volumes of the collection's documents give the block, read from the editors'
    /// annotations by the kit's rule (`CollectionBlockCoverage`), in the export's locale; none where there is nothing
    /// to say, and none for a smart collection, whose documents come from its saved search, which neither step 2 nor
    /// the outline runs.
    static func coverageLine(for type: CollectionGeneratedBlockType, in collection: CollectionExport,
                             index: VolumeAnnotationsIndex?, locale: Locale) -> String? {
        guard let layer = type.coverageLayer, collection.savedSearchId == nil else { return nil }
        // The blocks' own membership: the document rows with both ids (`CollectionContentAssembly.collectionDocumentRefs`).
        let volumeIds = collection.entries
            .filter { $0.entryKind == .document && !$0.volumeId.isEmpty && !$0.documentId.isEmpty }
            .map(\.volumeId)
        return CollectionBlockCoverage(layer: layer, volumeIds: volumeIds, index: index)?.line(locale: locale)
    }

    /// `CollectionApparatusStep.wantsNoteOnTheText(_:)` (L58): whether step 2 says under the Note's tick what the Note
    /// would say, for a static collection with no Note whose Note would have something to say by the rule its export
    /// reads (`CollectionContentAssembly.noteOnTheText(over:collection:options:headnote:)`). The headnotes are looked up
    /// only where nothing else would be said, and only where a document's headnote is on, by the app's lookup
    /// (`headnoteForFile`): an entry has a headnote where the summary it chose has words, else where a summary of its
    /// document that is no headnote draft has words, which is what `summarized` holds, the set the detail reads for
    /// Summaries (`summarizedDocuments(of:)`). An entry's chosen summary is read only where no document the rule asks
    /// about is in that set, and the first with words ends the reads, so the line reads no summary's text for most
    /// collections. Who wrote a headnote changes what the Note says of it, not whether it says anything
    /// (`CollectionNoteOnTheText`'s headnotes paragraph), so the rule is asked with one writer for every headnote. A
    /// document at Selected passages is asked of with no passages read, as the app asks (L46), so the line says that it
    /// is given in passages. On the main actor, as the kit's rule is; the chosen summaries are read off it.
    @MainActor
    static func wantsNoteOnTheText(_ collection: CollectionExport, summarized: Set<String>,
                                   chosenHasWords: @Sendable (UUID) async throws -> Bool) async throws -> Bool {
        guard collection.savedSearchId == nil else { return false }
        guard !collection.entries.contains(where: {
            $0.entryKind == .generated && $0.generatedBlockType == CollectionGeneratedBlockType.noteOnTheText.rawValue
        }) else { return false }
        // The collection's values as its export reads them, as the app's `CollectionExport(collection, entries:)`.
        let export = collection
        let options = CollectionExportOptions(composing: export)
        let entries = export.entries.map { CollectionContentAssembly.Entry($0, proseParagraphs: nil) }
        if CollectionContentAssembly.noteOnTheText(over: entries, collection: export, options: options,
                                                   headnote: { _, _ in nil }).hasSomethingToSay {
            return true
        }
        // The documents the rule asks a headnote of, those whose headnote is on, each with the summary its entry chose.
        var asked: [(document: String, chosen: UUID?)] = []
        _ = CollectionContentAssembly.noteOnTheText(over: entries, collection: export, options: options) { entry, _ in
            asked.append(("\(entry.volumeId)/\(entry.documentId)", entry.headnoteSummaryId))
            return nil
        }
        var chosenWithWords = Set<UUID>()
        if !asked.contains(where: { summarized.contains($0.document) }) {
            var read = Set<UUID>()
            for id in asked.compactMap(\.chosen) where !read.contains(id) {
                read.insert(id)
                if try await chosenHasWords(id) {
                    chosenWithWords.insert(id)
                    break
                }
            }
        }
        return CollectionContentAssembly.noteOnTheText(over: entries, collection: export, options: options) { entry, _ in
            let chosen = entry.headnoteSummaryId.map(chosenWithWords.contains) ?? false
            return chosen || summarized.contains("\(entry.volumeId)/\(entry.documentId)") ? .appleIntelligence : nil
        }.hasSomethingToSay
    }

    // MARK: - The name (`CollectionEditorCommit`)

    /// `CollectionEditorCommit.name(_:to:)`, the editor's Name: the field's text, trimmed, written where it
    /// says something the saved name does not, an empty one included. Returns whether it wrote.
    static func name(_ fieldText: String, to collection: inout CollectionExport) -> Bool {
        guard !CollectionEditorNaming.fieldAgrees(fieldText, withSavedName: collection.name) else { return false }
        collection.name = fieldText.trimmingCharacters(in: .whitespacesAndNewlines)
        return true
    }

    /// `CollectionEditorCommit.rename(_:to:)`, the Rename Collection alert's Save (FRUS-Explorer#1831): as
    /// `name(_:to:)`, except that a name left empty keeps the one it had. Returns whether it wrote.
    static func rename(_ fieldText: String, to collection: inout CollectionExport) -> Bool {
        guard !fieldText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        return name(fieldText, to: &collection)
    }

    // MARK: - Duplicate (`Collection.duplicate(in:)`)

    /// `Collection.duplicate(in:)`: "%@ copy" of the name, or of "Untitled Collection" for none; every setting
    /// copied since FRUS-Explorer#2029, the description, the projects, the front matter, the colophon and the two
    /// export stamps, the smart link, the composition, the collection's own facts and the page's two choices; and a
    /// copy of every entry in order, each field as it was, under new ids, each entry's own headnote draft copied for
    /// it with its writer (`GeneratedSummary.duplicateHeadnoteDraft(from:to:in:)`), a document's own summary it chose
    /// left shared. A draft the store holds but the server cannot read, among `unreadable`, the copy
    /// leaves out, the web's own: shared, a delete of either entry would take the other's.
    static func duplicate(_ source: CollectionExport, drafts: [UUID: GeneratedSummaryExport], unreadable: Set<UUID> = [],
                          at time: Date) -> (collection: CollectionExport, drafts: [GeneratedSummaryExport]) {
        // The kit's "Untitled Collection" for an empty name, which the app's copy does not trim.
        let base = source.name.isEmpty ? CollectionEditorNaming.listName(savedName: "") : source.name
        var copy = CollectionExport(
            id: UUID(), name: duplicateName(base),
            note: source.note, projectIds: source.projectIds, savedSearchId: source.savedSearchId, entries: [],
            createdAt: time, lastModified: time,
            subtitle: source.subtitle, authorLine: source.authorLine,
            introductionText: source.introductionText, introductionRichText: source.introductionRichText,
            includeColophon: source.includeColophon, includeProjectProvenance: source.includeProjectProvenance,
            includeMethodAppendix: source.includeMethodAppendix,
            defaultBodyDepth: source.defaultBodyDepth, footnoteStyle: source.footnoteStyle,
            includeFootnotes: source.includeFootnotes, includeSourceNote: source.includeSourceNote,
            tocStyle: source.tocStyle, applyHighlights: source.applyHighlights, includeNotes: source.includeNotes,
            includeWordCloud: source.includeWordCloud, defaultIncludeHeadnote: source.defaultIncludeHeadnote,
            summaryPromptId: source.summaryPromptId, citationStyle: source.citationStyle, opening: source.opening,
            labelsJSON: source.labelsJSON, defaultIncludeRelatedDocuments: source.defaultIncludeRelatedDocuments,
            documentBreak: source.documentBreak, pageNumbersInWord: source.pageNumbersInWord)
        var copiedDrafts: [GeneratedSummaryExport] = []
        for entry in modelOrder(source.entries) {
            var e = entry
            e.id = UUID()
            e.createdAt = time
            e.lastModified = time
            if let draftId = entry.headnoteSummaryId, var draft = drafts[draftId] {
                draft.id = UUID()
                draft.authorship = draft.authorship ?? .aiGenerated
                draft.isHeadnoteDraft = true
                draft.createdAt = time
                draft.lastModified = time
                copiedDrafts.append(draft)
                e.headnoteSummaryId = draft.id
            } else if let draftId = entry.headnoteSummaryId, unreadable.contains(draftId) {
                e.headnoteSummaryId = nil
            }
            copy.entries.append(e)
        }
        return (copy, copiedDrafts)
    }

    /// The copy's name, the app's `collection.duplicate.name %@`, "%@ copy".
    static func duplicateName(_ base: String) -> String { "\(base) copy" }

    // MARK: - The inspector (`CollectionEntryInspector`)

    /// `setHighlightIncluded(_:_:)`: one highlight's inclusion, among `allIds`, the document's: every one
    /// selected is the empty set, all; none selected is the empty set with highlights turned off, since
    /// the empty set cannot mean none.
    ///
    /// At Selected passages (L46, `isAtPassagesDepth`) the switch says only which passages print, and the selection it
    /// leaves is the kit's (`CollectionSelectedPassages.selection(afterSetting:included:in:highlightIds:keepsFilePassages:)`):
    /// none selected is `noneChosen`, and the document prints its heading only, but in an entry that keeps a collection
    /// file's passages it is the empty set, which prints those again (FRUS-Explorer#2217); and every one selected stays
    /// explicit there.
    static func setHighlightIncluded(_ id: UUID, _ include: Bool, all allIds: [UUID], atPassagesDepth isAtPassagesDepth: Bool,
                                     in entry: inout CollectionEntryExport) {
        let held = entry.selectedHighlightIds ?? []
        if isAtPassagesDepth {
            entry.selectedHighlightIds = CollectionSelectedPassages.selection(
                afterSetting: id, included: include, in: held, highlightIds: allIds,
                keepsFilePassages: !importedPassages(of: entry).isEmpty)
            return
        }
        var selected = (held.isEmpty ? allIds : held).filter { $0 != CollectionSelectedPassages.noneChosen }
        if include {
            if !selected.contains(id) { selected.append(id) }
        } else {
            selected.removeAll { $0 == id }
        }
        if Set(selected).isSuperset(of: allIds) {
            entry.selectedHighlightIds = []
        } else if selected.isEmpty {
            entry.selectedHighlightIds = []
            entry.applyHighlightsOverride = false
        } else {
            entry.selectedHighlightIds = selected
        }
    }

    /// `highlightIncluded(_:)`: an empty selection is all, but at Selected passages, where an entry that keeps a
    /// collection file's passages prints those while it chooses none, so that no highlight of its reads selected then;
    /// and `CollectionSelectedPassages.noneChosen` is no highlight's.
    static func highlightIncluded(_ id: UUID, atPassagesDepth isAtPassagesDepth: Bool, in entry: CollectionEntryExport) -> Bool {
        let held = entry.selectedHighlightIds ?? []
        if held.isEmpty { return !importedPassagesPrint(entry, atPassagesDepth: isAtPassagesDepth) }
        return held.contains(id)
    }

    // MARK: - Selected passages (`CollectionSelectedPassages+App.swift`, L46)

    /// The inspector's `effectiveBodyDepth` and `CollectionSelectedPassages.depth(of:)` for every entry of `collection` at
    /// once: the depth each prints at, its own, else its section's, else the collection's, as the export's cascade and a
    /// collection file's resolve it (`sectionBodyDepthOverrides`, `CollectionBodyDepth.resolve`); a value the kit does not
    /// know reads as the full text.
    static func bodyDepths(of collection: CollectionExport) -> [CollectionBodyDepth] {
        let outline = collection.entries
        let sections = CollectionOutline.sectionBodyDepthOverrides(outline.map(ref))
        let collectionDefault = collection.defaultBodyDepth ?? CollectionBodyDepth.full.rawValue
        return outline.indices.map { index in
            CollectionBodyDepth.resolve(entryOverride: outline[index].bodyDepthOverride, sectionOverride: sections[index],
                                        collectionDefault: collectionDefault)
        }
    }

    /// The inspector's `isAtPassagesDepth`: whether the entry at `index` is a document that prints the passages chosen
    /// from it, its depth, its own or followed, being Selected passages. A smart collection's documents print nothing,
    /// its search's results taking their place, and the app lists them apart, with no inspector, so none of them is, as
    /// none has a chip (`CollectionEntryRoutes.passageEntries`).
    static func isAtPassagesDepth(_ index: Int, in collection: CollectionExport) -> Bool {
        guard collection.savedSearchId == nil else { return false }
        return collection.entries[index].entryKind == .document && bodyDepths(of: collection)[index] == .selectedPassages
    }

    /// The inspector's `importedPassages`: the passages a collection file brought for the entry's document, which its
    /// entry keeps on its text (`CollectionSelectedPassages.entryText(keeping:)`, the owner's answer 8 for L46).
    static func importedPassages(of entry: CollectionEntryExport) -> [CollectionSelectedPassages.Passage] {
        CollectionSelectedPassages.importedPassages(inEntryText: entry.text) ?? []
    }

    /// The inspector's `importedPassagesPrint`: whether the file's passages print, the depth being the passages' and no
    /// highlight of the document being chosen, its selection being empty or `noneChosen`, which an entry unchecked before
    /// FRUS-Explorer#2217 holds (`CollectionSelectedPassages.choosesNoHighlight(_:)`).
    static func importedPassagesPrint(_ entry: CollectionEntryExport, atPassagesDepth isAtPassagesDepth: Bool) -> Bool {
        isAtPassagesDepth && !importedPassages(of: entry).isEmpty
            && CollectionSelectedPassages.choosesNoHighlight(entry.selectedHighlightIds ?? [])
    }

    /// `EntryPassagesChip`'s `shown` before its document is read: what the entry offers, read from the store, as if each
    /// of its passages printed (`CollectionSelectedPassages.offered(by:in:)`).
    static func offeredResolution(of entry: CollectionEntryExport,
                                  highlights: [DocumentHighlightExport]) -> CollectionSelectedPassages.Resolution {
        let offered = CollectionSelectedPassages.candidates(highlights: highlights,
                                                            selectedHighlightIds: entry.selectedHighlightIds ?? [],
                                                            imported: CollectionSelectedPassages.importedPassages(inEntryText: entry.text))
        return CollectionSelectedPassages.Resolution(origin: offered.origin, offered: offered.passages.count,
                                                     printed: offered.passages.count, notFound: 0, placed: false)
    }

    /// `CollectionSelectedPassages.chipText(_:)`: the chip a row shows at Selected passages, *No passages*, *No passage
    /// found*, *1 passage left out*, or the count that prints, *3 passages*.
    static func passagesChipText(_ resolution: CollectionSelectedPassages.Resolution) -> String {
        if resolution.offered == 0 {
            return appWords("collection.entry.chip.passages.none", "No passages")
        }
        if resolution.placed, resolution.printed == 0 {
            return appWords("collection.entry.chip.passages.noneFound", "No passage found")
        }
        if resolution.notFound > 0 {
            return CountCopy.phrase(resolution.notFound,
                                    one: appWords("collection.entry.chip.passages.leftOut.one", "%@ passage left out"),
                                    many: appWords("collection.entry.chip.passages.leftOut.many", "%@ passages left out"),
                                    locale: SearchItem.locale)
        }
        return CountCopy.phrase(resolution.offered,
                                one: appWords("collection.entry.chip.passages.one", "%@ passage"),
                                many: appWords("collection.entry.chip.passages.many", "%@ passages"),
                                locale: SearchItem.locale)
    }

    /// `CollectionSelectedPassages.sentence(_:)`: what the row's chip says in full, which a screen reader reads, and the
    /// document's settings print under its passages, what the export prints of the document and why.
    static func passagesSentence(_ resolution: CollectionSelectedPassages.Resolution) -> String {
        if resolution.offered == 0 {
            return appWords("collection.passages.sentence.none",
                            "No passage of this document is chosen, so it prints its heading only.")
        }
        if resolution.placed, resolution.printed == 0 {
            return appWords("collection.passages.sentence.noneFound",
                            "None of this document’s passages is found in its text as it now reads, so it prints its heading only.")
        }
        if resolution.notFound > 0 {
            return CountCopy.phrase(resolution.notFound,
                                    one: appWords("collection.passages.sentence.leftOut.one",
                                                  "%@ passage is left out: its words are not found in the document’s text as it now reads."),
                                    many: appWords("collection.passages.sentence.leftOut.many",
                                                   "%@ passages are left out: their words are not found in the document’s text as it now reads."),
                                    locale: SearchItem.locale)
        }
        return CountCopy.phrase(resolution.offered,
                                one: appWords("collection.passages.sentence.one",
                                              "%@ passage prints, under the document’s heading and dateline."),
                                many: appWords("collection.passages.sentence.many",
                                               "%@ passages print, under the document’s heading and dateline."),
                                locale: SearchItem.locale)
    }

    /// `setNoteIncluded(_:_:)`: as for a highlight, seeded from the effective set, the legacy single-note
    /// link moved into the selection and cleared at the first edit.
    static func setNoteIncluded(_ id: UUID, _ include: Bool, all: [UUID], in entry: inout CollectionEntryExport) {
        var selected: [UUID]
        if !entry.selectedNoteIds.isEmpty {
            selected = entry.selectedNoteIds
        } else if let legacy = entry.researchNoteId {
            selected = [legacy]
        } else {
            selected = all
        }
        entry.researchNoteId = nil
        if include {
            if !selected.contains(id) { selected.append(id) }
        } else {
            selected.removeAll { $0 == id }
        }
        if Set(selected).isSuperset(of: all) {
            entry.selectedNoteIds = []
        } else if selected.isEmpty {
            entry.selectedNoteIds = []
            entry.includeNotesOverride = false
        } else {
            entry.selectedNoteIds = selected
        }
    }

    /// `noteIncluded(_:)`: the selection, else the legacy link's one note, else all.
    static func noteIncluded(_ id: UUID, in entry: CollectionEntryExport) -> Bool {
        if !entry.selectedNoteIds.isEmpty { return entry.selectedNoteIds.contains(id) }
        if let legacy = entry.researchNoteId { return legacy == id }
        return true
    }

    // MARK: - What a section or a document sets for itself (L44: `CollectionOwnSettings`, in `CollectionOutline+App.swift`)

    /// The settings a section's sheet or a document's settings set for themselves, each a `CollectionSetting` that
    /// `CollectionOwnSettings.cascades(_:)`: every one a template sets but the opening, the collection's alone, and the
    /// summary prompt and *See also*.
    static let cascadingSettings = CollectionSetting.allCases.filter { $0 != .opening }

    /// `CollectionOwnSettings.ownValue(_:of:)`: the value `entry` sets for itself, or `nil` where it follows: a
    /// section's or a document's own, never another kind of row's. A heading's headnote setting is its section's headnote
    /// default (L43), a document's its own `includeHeadnote`.
    static func ownValue(_ setting: CollectionSetting, of entry: CollectionEntryExport) -> AnyHashable? {
        let isHeading = entry.entryKind == .heading
        guard isHeading || entry.entryKind == .document else { return nil }
        switch setting {
        case .opening:       return nil
        case .bodyDepth:     return entry.bodyDepthOverride
        case .summaryPrompt: return entry.summaryPromptIdOverride
        case .footnotes:     return entry.includeFootnotesOverride
        case .sourceNote:    return entry.includeSourceNoteOverride
        case .seeAlso:       return entry.includeRelatedDocuments
        case .notes:         return entry.includeNotesOverride
        case .highlights:    return entry.applyHighlightsOverride
        case .headnotes:     return isHeading ? entry.headnoteDefault : entry.includeHeadnote
        }
    }

    /// `CollectionOwnSettings.rows(setting:in:)`: the rows of `outline` that set `setting` for themselves, in the
    /// outline's order.
    static func rows(setting: CollectionSetting, in outline: [CollectionEntryExport]) -> [CollectionEntryExport] {
        outline.filter { ownValue(setting, of: $0) != nil }
    }

    /// `CollectionOwnSettings.valueName(_:of:promptName:)`: the words for the value `entry` sets, *On*, *Off*, a body
    /// depth's name, or a prompt's (`promptName`).
    static func valueName(_ setting: CollectionSetting, of entry: CollectionEntryExport,
                          promptName: (UUID) -> String) -> String {
        switch ownValue(setting, of: entry) {
        case let value as Bool:
            return CollectionSetting.onOff(value)
        case let raw as String:
            return CollectionBodyDepth(rawValue: raw)?.displayName ?? raw
        case let id as UUID:
            return promptName(id)
        default:
            return ""
        }
    }

    /// `CollectionOwnSettings.clear(_:of:)`: returns each entry of `outline` whose id is in `ids` to following for
    /// `setting`, its own value cleared; an entry that sets none for it is left as it is.
    static func clear(_ setting: CollectionSetting, of ids: Set<UUID>, in outline: inout [CollectionEntryExport]) {
        for index in outline.indices where ids.contains(outline[index].id) && ownValue(setting, of: outline[index]) != nil {
            switch setting {
            case .opening:       break
            case .bodyDepth:     outline[index].bodyDepthOverride = nil
            case .summaryPrompt: outline[index].summaryPromptIdOverride = nil
            case .footnotes:     outline[index].includeFootnotesOverride = nil
            case .sourceNote:    outline[index].includeSourceNoteOverride = nil
            case .seeAlso:       outline[index].includeRelatedDocuments = nil
            case .notes:         outline[index].includeNotesOverride = nil
            case .highlights:    outline[index].applyHighlightsOverride = nil
            case .headnotes:
                if outline[index].entryKind == .heading { outline[index].headnoteDefault = nil } else { outline[index].includeHeadnote = nil }
            }
        }
    }

    /// `CollectionOwnSettings.followed(_:by:)`: what the entry at `index` follows for `setting` where it sets none (the
    /// design's §4.2): the value of the nearest section around it that sets one, else the collection's. A section's own
    /// value is never what it follows, so a section's sheet reads the sections around it; a document reads the sections
    /// it is in. The cascade is the kit's (`CollectionOutline.sectionOverrideValues`), the one the export resolves with.
    ///
    /// - Returns: The value in force there (a `Bool`, a body depth's raw value or a prompt's id, `nil` for no prompt), and
    ///   whether a section sets it rather than the collection.
    static func followed(_ setting: CollectionSetting, of index: Int,
                         in collection: CollectionExport) -> (value: AnyHashable?, fromSection: Bool) {
        let ordered = collection.entries
        if ordered.indices.contains(index) {
            let values: [AnyHashable?] = ordered.enumerated().map { position, row in
                row.entryKind == .heading && position != index ? ownValue(setting, of: row) : nil
            }
            if let value = CollectionOutline.sectionOverrideValues(ordered.map(ref), headingValues: values)[index] {
                return (value, true)
            }
        }
        return (collectionValue(setting, of: collection), false)
    }

    /// `CollectionOwnSettings.collectionValue(_:of:)`: the collection's own value for `setting`, a field the export
    /// leaves out read at the model's initial value.
    static func collectionValue(_ setting: CollectionSetting, of collection: CollectionExport) -> AnyHashable? {
        switch setting {
        case .opening:       return collection.opening
        case .bodyDepth:     return collection.defaultBodyDepth ?? CollectionBodyDepth.full.rawValue
        case .summaryPrompt: return collection.summaryPromptId
        case .footnotes:     return effectiveIncludeFootnotes(collection)
        case .sourceNote:    return effectiveIncludeSourceNote(collection)
        case .seeAlso:       return collection.defaultIncludeRelatedDocuments ?? false
        case .notes:         return collection.includeNotes ?? true
        case .highlights:    return collection.applyHighlights ?? false
        case .headnotes:     return collection.defaultIncludeHeadnote ?? false
        }
    }

    /// `CollectionOwnSettings.followedWords(_:by:promptName:)`: a choice's first item, which says what it follows and
    /// what that is, *Follow the section: On*, *Follow the collection: Full document*, *Follow the collection: None* for
    /// no summary prompt, in the kit's words (`CollectionSetting.follows(_:fromSection:)`).
    static func followedWords(_ setting: CollectionSetting, of index: Int, in collection: CollectionExport,
                              promptName: (UUID) -> String) -> String {
        let followed = followed(setting, of: index, in: collection)
        let words: String
        switch followed.value {
        case let value as Bool:
            words = CollectionSetting.onOff(value)
        case let raw as String:
            words = (CollectionBodyDepth(rawValue: raw) ?? .full).displayName
        case let id as UUID:
            words = promptName(id)
        default:
            words = promptNone
        }
        return CollectionSetting.follows(words, fromSection: followed.fromSection)
    }

    /// What a choice that follows no summary prompt says it follows.
    static let promptNone = appWords("collection.inspector.override.prompt.none", "None")

    /// `CollectionOwnSettings.promptNotFound` (L174): what a prompt the user does not have goes by, wherever a
    /// collection's settings name the prompt they were given: one deleted, or, here, one the app keeps for itself, which
    /// an import does not bring.
    static let promptNotFound = appWords("collection.setting.prompt.notFound", "Prompt not found")

    /// `CollectionOwnSettings.rowName(_:headers:)`: a row's name in the list of the rows that set their own: a
    /// section's heading, else the name an untitled one goes by; a document's title, else its heading from the index
    /// (`headers`, keyed `"volumeId/documentId"`), else its volume and number.
    static func rowName(_ entry: CollectionEntryExport, headers: [String: String]) -> String {
        if entry.entryKind == .heading {
            let text = entry.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return text.isEmpty ? CollectionEditorNaming.untitledSection : text
        }
        if let title = entry.titleOverride?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            return title
        }
        return headers["\(entry.volumeId)/\(entry.documentId)"] ?? "\(entry.volumeId) \(entry.documentId)"
    }

    /// `CollectionOwnSettings.countPhrase(_:)`: "1 sets its own", "2 set their own".
    static func countPhrase(_ count: Int) -> String {
        CountCopy.phrase(count,
                         one: appWords("collection.setting.ownCount.one", "%@ sets its own"),
                         many: appWords("collection.setting.ownCount.many", "%@ set their own"),
                         locale: SearchItem.locale)
    }

    /// `collectionEntrySectionHeadnoteDefault(_:)` for every entry of `outline` at once: the headnote default of the
    /// section each sits in (L43), the nearest enclosing heading's own, through the kit's cascade, as the resolver reads
    /// it; `nil` where no enclosing heading sets one. A row's *Headnote* chip reads it after the document's own
    /// (`collectionEntryHeadnoteIsResolvedOn(_:)`).
    static func sectionHeadnoteDefaults(_ outline: [CollectionEntryExport]) -> [Bool?] {
        // Where no section sets one, as is common, no cascade is run.
        guard outline.contains(where: { $0.headnoteDefault != nil && $0.entryKind == .heading }) else {
            return Array(repeating: nil, count: outline.count)
        }
        return CollectionOutline.sectionOverrideValues(
            outline.map(ref), headingValues: outline.map { $0.entryKind == .heading ? $0.headnoteDefault : nil })
    }

    // MARK: - The headnote card (`CollectionEntryInspector`, PLAN's S18f)

    /// `headnoteDraftPromptId`: the prompt every headnote draft carries, which no prompt holds, the kit's since
    /// FRUS-Explorer#1951, which the app's inspector forwards to.
    static let headnoteDraftPromptId = GeneratedSummaryExport.headnoteDraftPromptId

    /// `currentHeadnoteSummary`: the entry's own pick, a draft among them, when it holds text; else the
    /// document's stored summaries but drafts and those with no text, the one under the entry's prompt,
    /// its override else what Default resolves to, else the first, here the newest by `ranksAbove`, the
    /// store's order, where the app's fetch sets none.
    static func currentHeadnoteSummary(chosen: SummaryRecord?, stored: [SummaryRecord], promptId: UUID?) -> SummaryRecord? {
        if let chosen, !chosen.responseText.isEmpty { return chosen }
        let candidates = stored.filter { !$0.isHeadnoteDraft && !$0.responseText.isEmpty }
        return promptId.flatMap { pid in candidates.first { UUID(uuidString: $0.promptId) == pid } } ?? candidates.first
    }

    /// `headnoteSeedText(_:)`: the text Edit opens a headnote on, the seed's fields as *Label: text*
    /// paragraphs for a structured summary and its text as stored for any other, empty with no seed.
    static func headnoteSeedText(_ seed: SummaryRecord?) -> String {
        seed.map { SummaryDisplay.plainText($0) } ?? ""
    }

    /// `HeadnoteSave`: what a save of the headnote card's editor stores (L83), the text, trimmed, and whose it is.
    struct HeadnoteSave: Equatable, Sendable {
        /// The headnote's text, trimmed of the spaces and line breaks around it.
        let text: String
        /// Who wrote it, which every export's caption, the Note on the Text and the card's chip name.
        let authorship: SummaryAuthorship
    }

    /// `headnoteSave(draft:seedText:seedAuthorship:startedBlank:)`: what a save of the card's editor stores, or `nil`
    /// where it stores nothing (L83): the text, trimmed, with its authorship by
    /// `headnoteSaveAuthorship(seedAuthorship:startedBlank:)`. Nothing is stored for an editor emptied, or holding the
    /// text the card shows, compared trimmed to trimmed, so that a change of spaces alone mints no new draft.
    ///
    /// - Parameters:
    ///   - draft: What the editor holds.
    ///   - seedText: The text the card shows, as Edit opens on it (`headnoteSeedText(_:)`); empty where it shows none.
    ///   - seedAuthorship: Who wrote that text (`headnoteSeedAuthorship(_:)`); `nil` where the card shows none.
    ///   - startedBlank: Whether the editor opened blank, by Write Your Own, rather than on that text, by Edit.
    static func headnoteSave(draft: String, seedText: String, seedAuthorship: SummaryAuthorship?,
                             startedBlank: Bool) -> HeadnoteSave? {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text != seedText.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        return HeadnoteSave(text: text,
                            authorship: headnoteSaveAuthorship(seedAuthorship: seedAuthorship, startedBlank: startedBlank))
    }

    /// `headnoteSaveAuthorship(seedAuthorship:startedBlank:)`: whose headnote a save of the card's editor is (L83). What
    /// is written from a blank start, by Write Your Own, is the compiler's own, `userWritten`, whatever the card showed.
    /// What Edit saves keeps the part of whoever wrote the text it opened on: an edit of Apple Intelligence's draft, or
    /// of an edit of it, is `aiEdited`, however much of that text is replaced; an edit of a person's headnote, or of
    /// none, is `userWritten`. Write Your Own is offered, and the editor says so, where Edit's save would be `aiEdited`.
    static func headnoteSaveAuthorship(seedAuthorship: SummaryAuthorship?, startedBlank: Bool) -> SummaryAuthorship {
        guard !startedBlank else { return .userWritten }
        switch seedAuthorship {
        case .aiGenerated?, .aiEdited?: return .aiEdited
        case .userWritten?, nil: return .userWritten
        }
    }

    /// `headnoteSeedAuthorship(_:)`: who wrote the text the headnote card shows, as a save over it reads it: a summary's
    /// stored authorship, which one stored with none, or with one this build does not know, leaves Apple Intelligence's;
    /// `nil` where the card shows no text.
    static func headnoteSeedAuthorship(_ summary: SummaryRecord?) -> SummaryAuthorship? {
        guard let summary, !summary.responseText.isEmpty else { return nil }
        return summary.authorship.flatMap(SummaryAuthorship.init(rawValue:)) ?? .aiGenerated
    }

    /// `headnoteWriterName(authorLine:)`: the name a headnote the reader writes is stamped with (L43; decision 234), the
    /// collection's author line, trimmed, which serves as the compiler's name; `nil` when it is empty.
    static func headnoteWriterName(authorLine: String?) -> String? {
        guard let name = authorLine?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        return name
    }

    /// `swapHeadnoteDraft(text:authorship:format:for:in:)`'s new draft on the entry's document, as Edit's and Write Your
    /// Own's save makes it, in `.general`, the format of the plain text it saves:
    /// `GeneratedSummary(documentId:volumeId:promptId:responseText:responseFormat:authorship:isHeadnoteDraft:writerName:)`
    /// under the drafts' prompt, made now, every other field at its initial value. A headnote the reader writes or edits
    /// carries their name, the collection's author line as it reads at the save (`headnoteWriterName(authorLine:)`); one
    /// Apple Intelligence drafted carries none, which this server never writes. The draft the entry named before is
    /// deleted with the write that makes this one, if it is a draft. Regenerate, which writes the prompt's format, is
    /// the summarizer's, which this server has not.
    static func headnoteDraft(_ text: String, authorship: SummaryAuthorship, of entry: CollectionEntryExport,
                              authorLine: String?, at time: Date) -> GeneratedSummaryExport {
        GeneratedSummaryExport(id: UUID(), documentId: entry.documentId, volumeId: entry.volumeId, promptId: headnoteDraftPromptId,
                               responseText: text, responseFormat: .general, wasChunked: false, projectId: nil, createdAt: time,
                               lastModified: time, authorship: authorship, isHeadnoteDraft: true,
                               writerName: authorship == .aiGenerated ? nil : headnoteWriterName(authorLine: authorLine))
    }

    /// `HeadnoteWriterChip` (L69): whose headnote the card shows, as the export names its writer under it, with its
    /// person named by nobody in two forms: a headnote of this library's that was never stamped, in a collection with no
    /// author line, which the chip calls the reader's own; and one whose collection file named nobody.
    struct HeadnoteWriterChip: Equatable, Sendable {
        /// Who wrote the headnote, as the chip tells them apart.
        enum Writer: Equatable, Sendable {
            /// Apple Intelligence, and nobody edited it.
            case appleIntelligence
            /// A person, by name.
            case person(String)
            /// A person, by name, who edited Apple Intelligence's draft.
            case personFromDraft(String)
            /// A person named by nobody, who edited Apple Intelligence's draft.
            case unnamedFromDraft
            /// A person's headnote written in this library that names nobody.
            case yours
            /// A person's headnote whose collection file named nobody.
            case unnamed
        }

        /// Who wrote the headnote.
        let writer: Writer
        /// The line an export prints under the headnote (`CollectionAIAttribution.headnoteLabel(writer:label:)`), or
        /// `nil` where it prints none, which is what the chip is read as.
        let exportLine: String?

        /// The chip of a headnote with `authorship`, stamped with `storedName`, in a collection whose author line is
        /// `authorLine` and whose word for a headnote is `headnoteWord` (`CollectionWording`).
        init(authorship: SummaryAuthorship, storedName: String?, authorLine: String?, headnoteWord: String) {
            let exported = CollectionHeadnoteWriter(authorship: authorship, storedName: storedName, authorLine: authorLine)
            switch exported {
            case .appleIntelligence:
                writer = .appleIntelligence
            case .person(let name?):
                writer = .person(name)
            case .personFromDraft(let name?):
                writer = .personFromDraft(name)
            case .personFromDraft(nil):
                writer = .unnamedFromDraft
            case .person(nil):
                // The rule reads a stamp before the author line, so a person's headnote names nobody either because it was
                // never stamped and the collection has no author line, or because its stamp names nobody.
                writer = storedName == nil ? .yours : .unnamed
            }
            exportLine = CollectionAIAttribution.headnoteLabel(writer: exported, label: headnoteWord)
        }
    }
}
