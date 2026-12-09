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
// PLAN's S33a; and the inspector's selections, resolved defaults and, from PLAN's S18f, its headnote card
// (`CollectionEntryInspector.swift`).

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

    /// The editor's `addGeneratedEntry(type:)`: an apparatus block, which a smart collection takes too,
    /// before the first entry for a front-matter type and after the last for a back-matter one, then
    /// the outline renumbered.
    @discardableResult
    static func addGeneratedEntry(_ type: CollectionGeneratedBlockType, to collection: inout CollectionExport,
                                  at time: Date) -> CollectionEntryExport {
        var entry = newEntry(documentId: "", volumeId: "", sortOrder: 0, at: time)
        entry.kind = CollectionEntryKind.generated.rawValue
        entry.generatedBlockType = type.rawValue
        switch type.defaultPosition {
        case .frontMatter: collection.entries.insert(entry, at: 0)
        case .backMatter: collection.entries.append(entry)
        }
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
    /// documents of its section.
    static func hasSectionDefaults(_ entry: CollectionEntryExport) -> Bool {
        entry.bodyDepthOverride != nil || entry.applyHighlightsOverride != nil
            || entry.includeNotesOverride != nil || entry.includeSourceNoteOverride != nil
            || entry.includeFootnotesOverride != nil || entry.summaryPromptIdOverride != nil
            || entry.includeRelatedDocuments != nil
    }

    /// `CollectionEntryDeletion.hasDocumentSettings(_:)`: whether a document row carries a choice of
    /// the reader's, a title, a depth, an override, a headnote setting or pick, or a selection of its
    /// notes or highlights. The export's highlight selection is optional where the model's is a list.
    static func hasDocumentSettings(_ entry: CollectionEntryExport) -> Bool {
        let title = entry.titleOverride?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !title.isEmpty || hasSectionDefaults(entry)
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

    // MARK: - Sort by Date (`CollectionEntryData.sortedByDate`)

    /// The two scopes of Sort by Date (`CollectionDateSortScope`).
    enum DateSortScope: String, CaseIterable, Sendable {
        case wholeCollection
        case withinSections
    }

    /// `CollectionEntryData.sortedByDate(_:documentDates:manifest:withinSections:)` and the editor's
    /// `sortByDate(withinSections:)`: the documents reordered by their dates into the places documents
    /// hold, every other entry staying put, across the collection or within each heading's run, then
    /// renumbered.
    static func sortByDate(_ scope: DateSortScope, in collection: inout CollectionExport,
                           documentDates: [String: String], manifest: [VolumeManifestEntry]) {
        // Built with a loop, so that a duplicate manifest row cannot crash the sort.
        var volumeDateMap: [String: String] = [:]
        for entry in manifest {
            if let date = entry.dateRange.earliest { volumeDateMap[entry.volumeId] = date }
        }
        let entries = collection.entries
        guard scope == .withinSections else {
            collection.entries = globalSortedByDate(entries, documentDates: documentDates, volumeDateMap: volumeDateMap)
            renumber(&collection.entries)
            return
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
        collection.entries = result
        renumber(&collection.entries)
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

    /// `CollectionDocumentsStep.choose(_:as:)`: writes the template's seven, and keeps what was there for *Undo* with
    /// the line that says what changed, old to new (`CollectionDocumentSettings.changeSentence(to:)`). No block is
    /// added, since a template sets step 1 alone (decision 157).
    static func choose(_ preset: CollectionPreset,
                       in collection: inout CollectionExport) -> (before: CollectionDocumentFields, sentence: String) {
        let before = documentFields(of: collection)
        let old = documentSettings(collection)
        applyDocuments(preset.documents, to: &collection)
        return (before, old.changeSentence(to: preset.documents))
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

    /// 1.0's five blocks, the ones the editor's Add menu adds and the exports print until S33b: the Note on the Text,
    /// which L44 suggests with every template, and L56's four are S33b's.
    static let sheetBlocks: [CollectionGeneratedBlockType] = [
        .bibliography, .chronology, .archivalSources, .personsIndex, .thematicIndex,
    ]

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

    /// `setHighlightIncluded(_:_:)`: one highlight's inclusion, among `all`, the document's: every one
    /// selected is the empty set, all; none selected is the empty set with highlights turned off, since
    /// the empty set cannot mean none.
    static func setHighlightIncluded(_ id: UUID, _ include: Bool, all: [UUID], in entry: inout CollectionEntryExport) {
        let held = entry.selectedHighlightIds ?? []
        var selected = held.isEmpty ? all : held
        if include {
            if !selected.contains(id) { selected.append(id) }
        } else {
            selected.removeAll { $0 == id }
        }
        if Set(selected).isSuperset(of: all) {
            entry.selectedHighlightIds = []
        } else if selected.isEmpty {
            entry.selectedHighlightIds = []
            entry.applyHighlightsOverride = false
        } else {
            entry.selectedHighlightIds = selected
        }
    }

    /// `highlightIncluded(_:)`: an empty selection is all.
    static func highlightIncluded(_ id: UUID, in entry: CollectionEntryExport) -> Bool {
        let held = entry.selectedHighlightIds ?? []
        return held.isEmpty || held.contains(id)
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

    /// `ResolvedEntryDefaults`: what a document entry's overrides resolve to at Default.
    struct ResolvedDefaults: Equatable, Sendable {
        let bodyDepth: CollectionBodyDepth
        let highlights: Bool
        let notes: Bool
        let sourceNote: Bool
        let footnotes: Bool
        let related: Bool
        let summaryPromptId: UUID?
        let headnote: Bool
    }

    /// `resolvedEntryDefaults`: each override's nearest ancestor heading's value, by the kit's cascade
    /// (`sectionOverrideValues`), else the collection's; the body depth by `CollectionBodyDepth.resolve`;
    /// the headnote the collection's, with no section default. Nil for a heading, whose own values are
    /// the section's.
    static func resolvedDefaults(of index: Int, in collection: CollectionExport) -> ResolvedDefaults? {
        let ordered = collection.entries
        guard ordered.indices.contains(index), ordered[index].entryKind != .heading else { return nil }
        let refs = ordered.map(ref)
        func section<Value>(_ field: (CollectionEntryExport) -> Value?) -> Value? {
            CollectionOutline.sectionOverrideValues(
                refs, headingValues: ordered.map { $0.entryKind == .heading ? field($0) : nil })[index]
        }
        return ResolvedDefaults(
            bodyDepth: CollectionBodyDepth.resolve(entryOverride: nil, sectionOverride: section { $0.bodyDepthOverride },
                                                   collectionDefault: collection.defaultBodyDepth ?? "full"),
            highlights: section { $0.applyHighlightsOverride } ?? collection.applyHighlights ?? false,
            notes: section { $0.includeNotesOverride } ?? collection.includeNotes ?? true,
            sourceNote: section { $0.includeSourceNoteOverride } ?? effectiveIncludeSourceNote(collection),
            footnotes: section { $0.includeFootnotesOverride } ?? effectiveIncludeFootnotes(collection),
            related: section { $0.includeRelatedDocuments } ?? false,
            summaryPromptId: section { $0.summaryPromptIdOverride } ?? collection.summaryPromptId,
            headnote: collection.defaultIncludeHeadnote ?? false)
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

    /// What `commitHeadnote(seed:)` saves, nil for nothing: the text trimmed, nothing when that is empty or
    /// the seed's text as Edit showed it (`headnoteSeedText(_:)`), trimmed; AI · edited when the seed is the
    /// model's, generated or edited, and holds text, else Yours. A seed with no authorship is the model's,
    /// as every reader takes one.
    static func headnoteCommit(_ text: String, seed: SummaryRecord?) -> (text: String, authorship: SummaryAuthorship)? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, headnoteSeedText(seed).trimmingCharacters(in: .whitespacesAndNewlines) != trimmed else { return nil }
        let seedAuthorship = seed.map { $0.authorship.flatMap(SummaryAuthorship.init(rawValue:)) ?? .aiGenerated }
        let seedIsAIDerived = seedAuthorship == .aiGenerated || seedAuthorship == .aiEdited
        let authorship: SummaryAuthorship = (seedIsAIDerived && !(seed?.responseText.isEmpty ?? true)) ? .aiEdited : .userWritten
        return (trimmed, authorship)
    }

    /// `swapHeadnoteDraft(text:authorship:format:)`'s new draft on the entry's document, as Edit's commit
    /// makes it, in `.general`, the format of the plain text it saves:
    /// `GeneratedSummary(documentId:volumeId:promptId:responseText:responseFormat:authorship:isHeadnoteDraft:)`
    /// under the drafts' prompt, made now, every other field at its initial value. The draft the entry named
    /// before is deleted with the write that makes this one, if it is a draft. Regenerate, which writes the
    /// prompt's format, is the summarizer's, which this server has not.
    static func headnoteDraft(_ text: String, authorship: SummaryAuthorship, of entry: CollectionEntryExport,
                              at time: Date) -> GeneratedSummaryExport {
        GeneratedSummaryExport(id: UUID(), documentId: entry.documentId, volumeId: entry.volumeId, promptId: headnoteDraftPromptId,
                               responseText: text, responseFormat: .general, wasChunked: false, projectId: nil, createdAt: time,
                               lastModified: time, authorship: authorship, isHeadnoteDraft: true)
    }
}
