// What a copy takes with it, and what it becomes in the space it goes to (PLAN's S39b). A record is taken out of its space
// as the kit's export writes it, with the records that go with it, each under the id it has there (`RecordPack`); and it is
// written into the other space as new records (`CopyPlan`), each with an id of its own, and each id one names is that of
// what the other space has in its place. *Copy to…* does both in one transaction. *Send a Copy to…* does the first, whose
// JSON the inbox keeps, and Keep does the second.
//
// What goes with each kind of record:
// - a note: the highlights linked to it and the summaries attached to it;
// - a highlight: nothing. Its note stays, since a note may be private and a highlight is the volume's words;
// - a tag: the documents it is on;
// - a collection: its entries, their headnotes' drafts, the highlights and summaries they chose or print, a smart one's
//   saved search, and its notes when they're asked for, as a collection file's are;
// - a project: nothing filed under it, and not its leads, which are ranked for the space they're in;
// - a visit to an archive: its tiers, documents and targets;
// - a summary, a saved search, a template, a working corpus and a volume scope: nothing.
// With any of them go the names of its tags and its projects, and a prompt of the researcher's own that it was written by.
// A review can't be copied, since its id is made of what it records (`AnnotationReviewLedger.derivedId`), nor a document's
// tags on their own, which are no record with an id.
//
// What becomes of what a record names:
// - a tag is the other space's of the same name, or one made there;
// - a project is the other space's of the same name, or the copy is filed under none, which its answer says;
// - a record that goes along, or a prompt, is one the other space has that says the same, or a new one;
// - an id that names nothing where the record is, since what it named is gone, is dropped, or where the record would read
//   differently without it is a new one that names nothing either; but a prompt's stands as it is, since the app's own
//   prompts are known by theirs alone.
// A record the other space has is never changed, but for the documents added to a tag of a copied tag's name.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

// MARK: - Taking a record out of its space

/// A record with what goes with it, as they are in the space they're taken from.
struct RecordPack: Sendable {
    /// The kinds of record that can be copied.
    static let kinds = RecordKind.allCases.filter { $0 != .documentTags && $0 != .review }

    let kind: RecordKind
    let id: UUID
    /// The record and what goes with it, under the ids they have there; and of the tags and the projects they name, the
    /// names alone.
    var envelope: ResearchDataEnvelope
    /// How many of the notes it prints, or is linked to, stay there.
    var notesLeft = 0

    /// The record `id` of `kind` with what goes with it, read from `space`, a collection's notes among them only
    /// `withNotes`.
    init(_ kind: RecordKind, _ id: UUID, withNotes: Bool = false, from space: SpaceRows, at time: Date) throws {
        var taking = Taking(space, at: time)
        do {
            guard try taking.take(kind, id, withNotes: withNotes) else {
                throw APIProblem(.notFound, code: "RECORD_NOT_FOUND", detail: "There is no such \(kind.noun) here to copy.")
            }
            try taking.takeWhatIsNamed()
        } catch let error as ResearchExportError {
            throw APIProblem(.internalServerError, code: "COPY_FAILED", detail: "The copy could not be made: \(error.description)")
        }
        self.kind = kind
        self.id = id
        envelope = taking.envelope
        notesLeft = taking.notesLeft.count
    }

    /// A pack as the inbox kept it: its JSON, the kit's export's, read as an import reads a file of its version.
    init(_ copy: SentCopy) throws {
        guard let id = UUID(uuidString: copy.recordID), let envelope = try? MacImport.envelope(of: Data(copy.payload.utf8)) else {
            throw APIProblem(.internalServerError, code: "COPY_FAILED", detail: "The copy that waits here could not be read.")
        }
        kind = copy.recordKind
        self.id = id
        self.envelope = envelope
    }

    /// The record's name, as the app's lists show it, for a kind with one.
    var name: String? {
        switch kind {
        case .tag: envelope.tags.first { $0.id == id }?.name
        case .collection: envelope.collections.first.map { CollectionEditorNaming.listName(savedName: $0.name) }
        case .collectionTemplate: envelope.collectionTemplates.first?.name
        case .project: envelope.projects.first { $0.id == id }?.name
        case .savedSearch: envelope.savedSearches.first?.name
        case .workingCorpus: envelope.workingCorpora.first?.name
        case .volumeScope: envelope.customVolumeScopes.first?.name
        case .visitPlan: envelope.archiveVisits.first.map { ArchiveVisitPlanWrites.displayName(of: $0.name) }
        case .note, .highlight, .summary, .documentTags, .review: nil
        }
    }

    /// What a note, a highlight or a summary says, and the document it's on.
    var words: (text: String, document: DocumentKey)? {
        func said(_ text: String?, _ volumeId: String?, _ documentId: String?) -> (text: String, document: DocumentKey)? {
            guard let text, let volumeId, let documentId else { return nil }
            return (text, DocumentKey(volumeId: volumeId, documentId: documentId))
        }
        switch kind {
        case .note: return said(envelope.notes.first?.bodyText, envelope.notes.first?.volumeId, envelope.notes.first?.documentId)
        case .highlight:
            return said(envelope.highlights.first?.selectedText, envelope.highlights.first?.volumeId, envelope.highlights.first?.documentId)
        case .summary:
            return said(envelope.summaries.first?.responseText, envelope.summaries.first?.volumeId, envelope.summaries.first?.documentId)
        default: return nil
        }
    }
}

/// The taking of a record's pack out of a space.
private struct Taking {
    private typealias Fields = ResearchExport.Fields

    let space: SpaceRows
    var envelope: ResearchDataEnvelope
    /// The notes it prints, or is linked to, that stay.
    var notesLeft: Set<UUID> = []

    init(_ space: SpaceRows, at time: Date) {
        self.space = space
        envelope = ResearchDataEnvelope(formatVersion: ResearchDataEnvelope.currentFormatVersion, exportedAt: time, notes: [], tags: [],
                                        tagAssignments: [], highlights: [], collections: [], prompts: [], projects: [], summaries: [])
    }

    /// Takes the record with the records that go with it; false where the space has no such record.
    mutating func take(_ kind: RecordKind, _ id: UUID, withNotes: Bool) throws -> Bool {
        switch kind {
        case .note:
            try takeNotes([id])
            return !envelope.notes.isEmpty
        case .highlight:
            envelope.highlights = try records("highlights", [id], ResearchExport.highlight)
            return !envelope.highlights.isEmpty
        case .summary:
            try takeSummaries([id])
            return !envelope.summaries.isEmpty
        case .tag:
            envelope.tags = try records("tags", [id], ResearchExport.tag)
            envelope.tagAssignments = try space.rows("tag_assignments", "tag_id", in: [id])
                .map { try ResearchExport.assignment(Fields("tag_assignments", $0)) }
            return !envelope.tags.isEmpty
        case .collection:
            return try takeCollection(id, withNotes: withNotes)
        case .collectionTemplate:
            envelope.collectionTemplates = try records("collection_templates", [id], ResearchExport.template)
            return !envelope.collectionTemplates.isEmpty
        case .project:
            envelope.projects = try records("projects", [id], ResearchExport.project)
            return !envelope.projects.isEmpty
        case .savedSearch:
            try takeSearches([id])
            return !envelope.savedSearches.isEmpty
        case .workingCorpus:
            envelope.workingCorpora = try records("working_corpora", [id], ResearchExport.corpus)
            return !envelope.workingCorpora.isEmpty
        case .volumeScope:
            envelope.customVolumeScopes = try records("volume_scopes", [id], ResearchExport.scope)
            return !envelope.customVolumeScopes.isEmpty
        case .visitPlan:
            envelope.archiveVisits = try ResearchExport.archiveVisits(ResearchRows(rows: [
                "visit_plans": try space.rows("visit_plans", in: [id]),
                "visit_documents": try space.rows("visit_documents", "plan_id", in: [id]),
                "visit_targets": try space.rows("visit_targets", "plan_id", in: [id]),
            ]))
            return !envelope.archiveVisits.isEmpty
        case .documentTags, .review:
            return false
        }
    }

    /// The records of `table` under `ids`, in the order the store took them.
    private func records<Record>(_ table: String, _ ids: Set<UUID>, _ record: (Fields) throws -> Record) throws -> [Record] {
        try space.rows(table, in: ids).map { try record(Fields(table, $0)) }
    }

    /// Adds to `taken` those of `more` it doesn't hold.
    private static func add<Record>(_ more: [Record], to taken: inout [Record], _ id: KeyPath<Record, UUID>) {
        var there = Set(taken.map { $0[keyPath: id] })
        taken += more.filter { there.insert($0[keyPath: id]).inserted }
    }

    /// Takes the notes under `ids`, the last changed first, as a list shows them, with their highlights and summaries.
    private mutating func takeNotes(_ ids: Set<UUID>) throws {
        let linked = try space.rows("highlights", "note_id", in: ids).map { try ResearchExport.highlight(Fields("highlights", $0)) }
        var links: [UUID: [UUID]] = [:]
        for highlight in linked { if let note = highlight.noteId { links[note, default: []].append(highlight.id) } }
        let notes = try records("notes", ids) { try ResearchExport.note($0, links: links) }
        envelope.notes = notes.sorted { a, b in
            let (last, other) = (a.lastModified ?? .distantPast, b.lastModified ?? .distantPast)
            return last != other ? last > other : a.id.uuidString < b.id.uuidString
        }
        Self.add(linked, to: &envelope.highlights, \.id)
        try takeSummaries(Set(notes.flatMap(\.selectedSummaryIds)))
    }

    /// Takes the summaries under `ids`, but a headnote's draft, which is its collection's.
    private mutating func takeSummaries(_ ids: Set<UUID>) throws {
        Self.add(try records("summaries", ids, ResearchExport.summary).filter { $0.isHeadnoteDraft != true }, to: &envelope.summaries, \.id)
    }

    /// Takes the saved searches under `ids`, whole but for their last runs: a copy has not been run.
    private mutating func takeSearches(_ ids: Set<UUID>) throws {
        envelope.savedSearches = try records("saved_searches", ids, ResearchExport.savedSearch).map { search in
            var search = search
            search.lastRunAt = nil
            search.matchCountAtLastRun = nil
            search.indexedVolumeCountAtLastRun = nil
            return search
        }
    }

    /// Takes a collection with its entries in the order they sit, their headnotes' drafts and the summaries they chose.
    private mutating func takeCollection(_ id: UUID, withNotes: Bool) throws -> Bool {
        guard let row = try space.rows("collections", in: [id]).first else { return false }
        var collection = try ResearchExport.collection(Fields("collections", row),
                                                       entries: try space.rows("collection_entries", "collection_id", in: [id]))
        collection.entries = CollectionEditing.modelOrder(collection.entries)
        envelope.summaries = try records("summaries", Set(collection.entries.compactMap(\.headnoteSummaryId)), ResearchExport.summary)
        if let search = collection.savedSearchId {
            // A smart collection's documents are its search's results, which print the notes, the highlights and the
            // summaries of the space it's in: the copy's will print the other space's, so there are none to take.
            guard !withNotes else {
                throw APIProblem(.badRequest, code: "INVALID_FIELD",
                                 detail: "notes: a smart collection prints the notes of the space it is in, so none go with it.")
            }
            try takeSearches([search])
        }
        try takePrinted(&collection, withNotes: withNotes)
        envelope.collections = [collection]
        return true
    }

    /// Takes what a collection's documents print of the space's other records, by the cascade its export prints them by
    /// (`CollectionContentAssembly`): the notes, the highlights and the summaries its entries chose, printing now or not, and
    /// those they print with none chosen. Without its notes, its entries choose none, as a collection file's do. Of a smart
    /// collection, whose own documents from before its search print nothing, only what they chose.
    private mutating func takePrinted(_ collection: inout CollectionExport, withNotes: Bool) throws {
        let entries = collection.entries
        let isSmart = collection.savedSearchId != nil
        let depths = CollectionEditing.bodyDepths(of: collection).map { isSmart ? .index : $0 }
        let printsNotes = Self.inForce(.notes, in: collection).map { !isSmart && ($0 as? Bool) == true }
        let printsHighlights = Self.inForce(.highlights, in: collection).map { !isSmart && ($0 as? Bool) == true }
        let printsHeadnote = Self.inForce(.headnotes, in: collection).map { !isSmart && ($0 as? Bool) == true }
        let prompts = Self.inForce(.summaryPrompt, in: collection).map { $0 as? UUID }
        let documents = entries.indices.filter { entries[$0].entryKind == .document }
        let key = { (index: Int) in DocumentKey(volumeId: entries[index].volumeId, documentId: entries[index].documentId) }

        // The notes: those chosen for a document, or all of a document's where it prints them and chose none, or only the one
        // that an entry of an earlier version links to and that is gone.
        let chosen = { (index: Int) in entries[index].selectedNoteIds + [entries[index].researchNoteId].compactMap { $0 } }
        let there = Set(try records("notes", Set(documents.flatMap(chosen))) { try $0.uuid("id") })
        let printsAll = documents.filter { index in
            printsNotes[index] && entries[index].selectedNoteIds.isEmpty && !(entries[index].researchNoteId.map(there.contains) ?? false)
        }
        let notes = there.union(try space.rows("notes", on: Set(printsAll.map(key))).map { try Fields("notes", $0).uuid("id") })
        if withNotes {
            try takeNotes(notes)
        } else {
            notesLeft = notes
            for index in entries.indices {
                collection.entries[index].selectedNoteIds = []
                collection.entries[index].researchNoteId = nil
            }
        }

        // The highlights: those chosen for a document, or all of a document's where it draws them, or prints its passages
        // and keeps none that a collection file brought, and chose none.
        let selected = { (index: Int) in entries[index].selectedHighlightIds ?? [] }
        let drawsAll = documents.filter { index in
            guard selected(index).isEmpty else { return false }
            return depths[index] == .full && printsHighlights[index]
                || depths[index] == .selectedPassages && CollectionEditing.importedPassages(of: entries[index]).isEmpty
        }
        Self.add(try records("highlights", Set(documents.flatMap(selected)), ResearchExport.highlight), to: &envelope.highlights, \.id)
        Self.add(try space.rows("highlights", on: Set(drawsAll.map(key))).map { try ResearchExport.highlight(Fields("highlights", $0)) },
                 to: &envelope.highlights, \.id)

        // The summaries: the one a document's headnote falls back on where it chose none with words, and those under its
        // prompt where a summary stands in its text's place.
        let written = Set(envelope.summaries.filter { !$0.responseText.isEmpty }.map(\.id))
        let fallsBack = documents.filter { printsHeadnote[$0] && !(entries[$0].headnoteSummaryId.map(written.contains) ?? false) }
        let summarized = documents.filter { depths[$0] == .summaryOnly && prompts[$0] != nil }
        var stored: [DocumentKey: [GeneratedSummaryExport]] = [:]
        for row in try space.rows("summaries", on: Set((fallsBack + summarized).map(key))) {
            let summary = try ResearchExport.summary(Fields("summaries", row))
            guard summary.isHeadnoteDraft != true, !summary.responseText.isEmpty else { continue }
            stored[DocumentKey(volumeId: summary.volumeId, documentId: summary.documentId), default: []].append(summary)
        }
        for index in fallsBack {
            let printed = SummaryRecency.headnoteFallback(stored[key(index)] ?? [], preferredPromptId: prompts[index],
                                                          promptId: { $0.promptId }, recency: { $0.recency })
            Self.add([printed].compactMap { $0 }, to: &envelope.summaries, \.id)
        }
        for index in summarized {
            Self.add((stored[key(index)] ?? []).filter { $0.promptId == prompts[index] }, to: &envelope.summaries, \.id)
        }
    }

    /// What each entry of `collection` prints by for `setting`: its own value, else its section's, else the collection's
    /// (`CollectionOwnSettings`).
    private static func inForce(_ setting: CollectionSetting, in collection: CollectionExport) -> [AnyHashable?] {
        let entries = collection.entries
        let sections = CollectionOutline.sectionOverrideValues(entries.map(CollectionEditing.ref), headingValues: entries.map {
            $0.entryKind == .heading ? CollectionEditing.ownValue(setting, of: $0) : nil
        })
        let own = CollectionEditing.collectionValue(setting, of: collection)
        return entries.indices.map { CollectionEditing.ownValue(setting, of: entries[$0]) ?? sections[$0] ?? own }
    }

    /// Takes the names of the tags and the projects that the taken records name, and the researcher's own prompts they
    /// were written by; and parts each highlight from a note that isn't going.
    mutating func takeWhatIsNamed() throws {
        let going = Set(envelope.notes.map(\.id))
        let apart = Set(envelope.highlights.compactMap(\.noteId)).subtracting(going)
        notesLeft.formUnion(try records("notes", apart) { try $0.uuid("id") })
        for index in envelope.highlights.indices where envelope.highlights[index].noteId.map(apart.contains) == true {
            envelope.highlights[index].noteId = nil
        }

        var tags = Set(envelope.notes.flatMap(\.userTagIds))
        for project in envelope.projects { tags.formUnion(project.defaultUserTagIds ?? []) }
        for search in envelope.savedSearches { tags.formUnion(search.parameters.userTagIds.compactMap { UUID(uuidString: $0) }) }
        Self.add(try records("tags", tags) { UserTagExport(id: try $0.uuid("id"), name: try $0.text("name"), createdAt: nil, lastModified: nil) },
                 to: &envelope.tags, \.id)
        var projects = Set(envelope.notes.flatMap(\.projectIds))
        projects.formUnion(envelope.collections.flatMap(\.projectIds))
        projects.formUnion(envelope.archiveVisits.flatMap(\.projectIds))
        projects.formUnion(envelope.summaries.compactMap(\.projectId))
        projects.formUnion(envelope.savedSearches.compactMap(\.parameters.projectId))
        Self.add(try records("projects", projects) {
            ProjectExport(id: try $0.uuid("id"), name: try $0.text("name"), researchQuestion: nil, defaultDateRangeStart: nil,
                          defaultDateRangeEnd: nil, defaultSubjectTagIds: [], defaultCountryTagIds: [], createdAt: nil, lastModified: nil)
        }, to: &envelope.projects, \.id)
        var prompts = Set(envelope.summaries.map(\.promptId))
        for collection in envelope.collections {
            if let own = collection.summaryPromptId { prompts.insert(own) }
            prompts.formUnion(collection.entries.compactMap(\.summaryPromptIdOverride))
        }
        envelope.prompts = try records("prompts", prompts, ResearchExport.prompt)
        // The newest first, as a headnote takes them, while their dates still have their milliseconds: a pack in the inbox
        // keeps whole seconds, as an export does.
        envelope.summaries.sort { $0.recency.ranksAbove($1.recency) }
    }
}

// MARK: - Making it in another space

/// A pack's records as new ones in a space.
struct CopyPlan {
    private typealias Fields = ResearchExport.Fields
    private typealias Named = (id: UUID, name: String)

    private let pack: RecordPack
    private let space: SpaceRows
    private let time: Date
    private var writes: [ImportWrite] = []
    private var outcome: CopyOutcome
    /// What stands in the space for each of the pack's records, by table and the id it has in the pack.
    private var ids: [String: [UUID: UUID]] = [:]
    /// The space's tags, projects and prompts, read when the pack names one.
    private var tagsThere: [Named] = []
    private var projectsThere: [Named] = []
    private var promptsThere: [SummarizationPromptExport] = []

    /// The rows that make `pack` in `space` at `time`, with what became of it.
    static func writes(_ pack: RecordPack, into space: SpaceRows, at time: Date) throws -> CopyWrites<CopyOutcome> {
        do {
            var plan = CopyPlan(pack, space, UserStoreDate.rounded(time))
            try plan.readNames()
            // Each before those that name it.
            try plan.copiedTag()
            plan.copiedProject()
            try plan.summaries()
            try plan.notes()
            try plan.highlights()
            try plan.searches()
            plan.collection()
            try plan.template()
            plan.corpusOrScope()
            plan.visit()
            return CopyWrites(plan.writes, answer: plan.outcome)
        } catch let error as ResearchExportError {
            throw APIProblem(.internalServerError, code: "COPY_FAILED", detail: "The copy could not be made: \(error.description)")
        }
    }

    private init(_ pack: RecordPack, _ space: SpaceRows, _ time: Date) {
        self.pack = pack
        self.space = space
        self.time = time
        outcome = CopyOutcome(kind: pack.kind, id: "", name: pack.name, volumeId: pack.words?.document.volumeId,
                              documentId: pack.words?.document.documentId, notesLeft: pack.notesLeft)
    }

    // MARK: What it names

    private mutating func readNames() throws {
        func names(in table: String) throws -> [Named] {
            try space.rows(table).map { row in
                let fields = Fields(table, row)
                return (try fields.uuid("id"), try fields.text("name"))
            }
        }
        if !pack.envelope.tags.isEmpty { tagsThere = try names(in: "tags") }
        if !pack.envelope.projects.isEmpty { projectsThere = try names(in: "projects") }
        if !pack.envelope.prompts.isEmpty {
            promptsThere = try space.rows("prompts").map { try ResearchExport.prompt(Fields("prompts", $0)) }
        }
    }

    /// The one of `there` called `name`, one spelled the same before one that differs in its letters' case.
    private static func named(_ name: String, among there: [Named]) -> Named? {
        there.first { $0.name == name } ?? there.first { $0.name.compare(name, options: .caseInsensitive) == .orderedSame }
    }

    /// The space's own tag of the name of the pack's tag `id`.
    private func tagThere(_ id: UUID) -> Named? {
        pack.envelope.tags.first { $0.id == id }.flatMap { Self.named($0.name, among: tagsThere) }
    }

    /// What a new record of the copy names for the pack's tag `id`: the space's own of its name, or one made there, which the
    /// answer says; nil for a tag that was gone already.
    private mutating func tag(_ id: UUID) -> UUID? {
        if let settled = ids["tags"]?[id] { return settled }
        let stands: Named
        if let there = tagThere(id) {
            stands = there
            if !(outcome.tagsFound + outcome.tagsMade).contains(there.name) { outcome.tagsFound.append(there.name) }
        } else if let name = pack.envelope.tags.first(where: { $0.id == id })?.name {
            stands = (UUID(), name)
            add("tags", MacImport.tag(UserTagExport(id: stands.id, name: name, createdAt: time, lastModified: time)))
            tagsThere.append(stands)
            outcome.tagsMade.append(name)
        } else {
            return nil
        }
        ids["tags", default: [:]][id] = stands.id
        return stands.id
    }

    private mutating func tags(_ list: [UUID]) -> [UUID] {
        var tags: [UUID] = []
        for id in list { if let tag = tag(id), !tags.contains(tag) { tags.append(tag) } }
        return tags
    }

    /// The space's own project of the name of the pack's project `id`.
    private func projectThere(_ id: UUID) -> UUID? {
        pack.envelope.projects.first { $0.id == id }.flatMap { Self.named($0.name, among: projectsThere)?.id }
    }

    /// What a new record of the copy is filed under for the pack's project `id`: the space's own of its name; or none, which the
    /// answer says, but for a project that was gone already.
    private mutating func project(_ id: UUID) -> UUID? {
        if let there = projectThere(id) { return there }
        if let name = pack.envelope.projects.first(where: { $0.id == id })?.name, !outcome.projectsLeft.contains(name) {
            outcome.projectsLeft.append(name)
        }
        return nil
    }

    private mutating func projects(_ list: [UUID]) -> [UUID] {
        var projects: [UUID] = []
        for id in list { if let project = project(id), !projects.contains(project) { projects.append(project) } }
        return projects
    }

    /// The space's own prompt that says what the pack's prompt `id` does.
    private func promptThere(_ id: UUID) -> UUID? {
        guard let prompt = pack.envelope.prompts.first(where: { $0.id == id }) else { return nil }
        return promptsThere.first {
            $0.name == prompt.name && $0.promptText == prompt.promptText && $0.responseFormat == prompt.responseFormat
                && $0.schema == prompt.schema
        }?.id
    }

    /// What a new record of the copy names for the prompt `id`: the space's own that says the same, or a new one; and the id as
    /// it is for one the pack doesn't hold, which is the app's own, or a Mac's.
    private mutating func prompt(_ id: UUID) -> UUID {
        if let settled = ids["prompts"]?[id] { return settled }
        guard var copy = pack.envelope.prompts.first(where: { $0.id == id }) else { return id }
        let there = promptThere(id)
        copy.id = there ?? UUID()
        if there == nil {
            copy.createdAt = time
            copy.lastModified = time
            add("prompts", MacImport.prompt(copy))
        }
        count(.prompt, found: there != nil)
        ids["prompts", default: [:]][id] = copy.id
        return copy.id
    }

    // MARK: The records

    /// A copied tag, or the space's own of its name, with the documents it's on, less those that carry it there already.
    private mutating func copiedTag() throws {
        guard pack.kind == .tag else { return }
        let there = tagThere(pack.id)
        guard let tag = tag(pack.id) else { return }
        outcome.id = tag.uuidString
        outcome.name = there?.name ?? pack.name
        outcome.joined = there != nil
        (outcome.tagsFound, outcome.tagsMade) = ([], [])
        var tagged: Set<DocumentKey> = []
        for row in try space.rows("tag_assignments", "tag_id", in: [tag]) {
            let fields = Fields("tag_assignments", row)
            tagged.insert(DocumentKey(volumeId: try fields.text("volume_id"), documentId: try fields.text("document_id")))
        }
        for document in Self.once(pack.envelope.tagAssignments.map { DocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }) {
            let isNew = tagged.insert(document).inserted
            count(.document, found: !isNew)
            guard isNew else { continue }
            add("tag_assignments", MacImport.assignment(DocumentTagAssignmentExport(
                id: UUID(), volumeId: document.volumeId, documentId: document.documentId, tagId: tag, createdAt: time)))
        }
    }

    /// A copied project, which nothing is filed under yet.
    private mutating func copiedProject() {
        guard pack.kind == .project, var copy = pack.envelope.projects.first(where: { $0.id == pack.id }) else { return }
        copy.id = UUID()
        copy.createdAt = time
        copy.lastModified = time
        if let focus = copy.defaultUserTagIds { copy.defaultUserTagIds = tags(focus) }
        add("projects", MacImport.project(copy))
        outcome.id = copy.id.uuidString
    }

    /// The documents' own summaries: a copied one new, and any other one the space has that says the same, or a new one. The
    /// newest stays the newest, since it's the one a headnote prints.
    private mutating func summaries() throws {
        let summaries = pack.envelope.summaries.filter { $0.isHeadnoteDraft != true }
        let copied = pack.kind == .summary
        let held = try records("summaries", on: copied ? [] : summaries.map { ($0.volumeId, $0.documentId) }, ResearchExport.summary)
        let dates = times(for: summaries.map(\.id))
        for summary in summaries {
            let promptId = promptThere(summary.promptId) ?? summary.promptId
            let there = held[DocumentKey(volumeId: summary.volumeId, documentId: summary.documentId)]?.first {
                $0.isHeadnoteDraft != true && $0.promptId == promptId && $0.responseText == summary.responseText
                    && $0.responseFormat == summary.responseFormat && $0.authorship == summary.authorship
            }
            let id = there?.id ?? UUID()
            ids["summaries", default: [:]][summary.id] = id
            if there == nil {
                var copy = summary
                copy.id = id
                copy.promptId = prompt(summary.promptId)
                copy.projectId = summary.projectId.flatMap { project($0) }
                copy.createdAt = dates[summary.id]
                copy.lastModified = dates[summary.id]
                add("summaries", MacImport.summary(copy))
            }
            if copied { outcome.id = id.uuidString } else { count(.summary, found: there != nil) }
        }
    }

    /// The notes: a copied one new, and any other one the space has that says the same, or a new one, in the order a list shows
    /// them in.
    private mutating func notes() throws {
        let notes = pack.envelope.notes
        let copied = pack.kind == .note
        let held = try records("notes", on: copied ? [] : notes.map { ($0.volumeId, $0.documentId) }) { try ResearchExport.note($0, links: [:]) }
        let dates = times(for: notes.map(\.id))
        for note in notes {
            let there = held[DocumentKey(volumeId: note.volumeId, documentId: note.documentId)]?.first {
                $0.bodyText == note.bodyText && $0.richText == note.richText
            }
            let id = there?.id ?? UUID()
            ids["notes", default: [:]][note.id] = id
            if there == nil {
                var copy = note
                copy.id = id
                copy.projectIds = projects(note.projectIds)
                copy.userTagIds = tags(note.userTagIds)
                copy.selectedSummaryIds = Self.once(note.selectedSummaryIds.compactMap { ids["summaries"]?[$0] })
                copy.createdAt = dates[note.id]
                copy.lastModified = dates[note.id]
                add("notes", MacImport.note(copy))
                newNotes.insert(id)
            }
            if copied { outcome.id = id.uuidString } else { count(.note, found: there != nil) }
        }
    }

    /// The notes the copy makes.
    private var newNotes: Set<UUID> = []

    /// The highlights: a copied one new, and one linked to a new note, which it's linked to; any other one the space has on the
    /// same words in the same color, or a new one.
    private mutating func highlights() throws {
        let highlights = pack.envelope.highlights
        let copied = pack.kind == .highlight
        let held = try records("highlights", on: copied ? [] : highlights.map { ($0.volumeId, $0.documentId) }, ResearchExport.highlight)
        for highlight in highlights {
            let note = highlight.noteId.flatMap { ids["notes"]?[$0] }
            let isLinked = note.map(newNotes.contains) ?? false
            let there = isLinked ? nil : held[DocumentKey(volumeId: highlight.volumeId, documentId: highlight.documentId)]?.first {
                $0.startOffset == highlight.startOffset && $0.endOffset == highlight.endOffset && $0.colorTag == highlight.colorTag
                    && $0.selectedText == highlight.selectedText
            }
            let id = there?.id ?? UUID()
            ids["highlights", default: [:]][highlight.id] = id
            if there == nil {
                var copy = highlight
                copy.id = id
                copy.noteId = note
                copy.createdAt = time
                add("highlights", MacImport.highlight(copy))
            }
            if copied { outcome.id = id.uuidString } else { count(.highlight, found: there != nil) }
        }
    }

    /// The saved searches: a copied one new, and a smart collection's one the space has of the same name that searches for the
    /// same, or a new one. A tag that is gone finds nothing, and the search without it would find more, so an id that names
    /// nothing stands for it.
    private mutating func searches() throws {
        guard !pack.envelope.savedSearches.isEmpty else { return }
        let copied = pack.kind == .savedSearch
        let rows = copied ? [] : try space.rows("saved_searches")
        let held = try rows.map { try ResearchExport.savedSearch(Fields("saved_searches", $0)) }
        for search in pack.envelope.savedSearches {
            var copy = search
            copy.parameters.projectId = search.parameters.projectId.flatMap(projectThere)
            copy.parameters.userTagIds = Self.once(search.parameters.userTagIds.map { tag in
                UUID(uuidString: tag).flatMap { tagThere($0)?.id.uuidString } ?? tag
            })
            let there = held.first { $0.name == copy.name && $0.parameters == copy.parameters }
            copy.id = there?.id ?? UUID()
            ids["saved_searches", default: [:]][search.id] = copy.id
            if there == nil {
                var tags: [String] = []
                for tag in search.parameters.userTagIds { tags.append(UUID(uuidString: tag).map { (self.tag($0) ?? UUID()).uuidString } ?? tag) }
                copy.parameters.userTagIds = Self.once(tags)
                copy.parameters.projectId = search.parameters.projectId.flatMap { project($0) }
                copy.createdAt = time
                copy.lastModified = time
                add("saved_searches", MacImport.savedSearch(copy))
            }
            if copied { outcome.id = copy.id.uuidString } else { count(.savedSearch, found: there != nil) }
        }
    }

    /// A copied collection, with each of its entries and their headnotes' drafts new. What an entry chose that was gone already
    /// is still chosen, under an id that names nothing, since an entry that chose nothing prints everything.
    private mutating func collection() {
        guard var copy = pack.envelope.collections.first else { return }
        copy.id = UUID()
        copy.createdAt = time
        copy.lastModified = time
        copy.projectIds = projects(copy.projectIds)
        copy.savedSearchId = copy.savedSearchId.map { stands("saved_searches", for: $0) }
        copy.summaryPromptId = copy.summaryPromptId.map { prompt($0) }
        let drafts = Dictionary(pack.envelope.summaries.filter { $0.isHeadnoteDraft == true }.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for var entry in copy.entries {
            entry.id = UUID()
            entry.createdAt = time
            entry.lastModified = time
            entry.selectedNoteIds = Self.once(entry.selectedNoteIds.map { stands("notes", for: $0) })
            entry.researchNoteId = entry.researchNoteId.map { stands("notes", for: $0) }
            entry.selectedHighlightIds = entry.selectedHighlightIds.map { chosen in Self.once(chosen.map { stands("highlights", for: $0) }) }
            entry.summaryPromptIdOverride = entry.summaryPromptIdOverride.map { prompt($0) }
            if var draft = entry.headnoteSummaryId.flatMap({ drafts[$0] }) {
                draft.id = UUID()
                draft.promptId = prompt(draft.promptId)
                draft.projectId = draft.projectId.flatMap { project($0) }
                draft.createdAt = time
                draft.lastModified = time
                add("summaries", MacImport.summary(draft))
                entry.headnoteSummaryId = draft.id
            } else {
                entry.headnoteSummaryId = entry.headnoteSummaryId.flatMap { ids["summaries"]?[$0] }
            }
            add("collection_entries", MacImport.entry(entry, of: copy.id))
        }
        add("collections", MacImport.collection(copy))
        outcome.id = copy.id.uuidString
    }

    /// A copied template, but one whose settings a template of the space has, as Save as Template… refuses a second.
    private mutating func template() throws {
        guard var copy = pack.envelope.collectionTemplates.first else { return }
        let held = try space.rows("collection_templates").map { try ResearchExport.template(Fields("collection_templates", $0)).savedTemplate }
        if let there = CollectionSavedTemplates.inForce(copy.savedTemplate.documents, among: held).first {
            throw APIProblem(.conflict, code: "TEMPLATE_REFUSED",
                             detail: "The template \(there.name) has the same settings there, so there is nothing to copy.")
        }
        copy.id = UUID()
        copy.createdAt = time
        copy.lastModified = time
        add("collection_templates", MacImport.template(copy))
        outcome.id = copy.id.uuidString
    }

    /// A copied working corpus or volume scope, which names no other record. A corpus keeps the day it was captured.
    private mutating func corpusOrScope() {
        if var copy = pack.envelope.workingCorpora.first {
            copy.id = UUID()
            copy.createdAt = time
            copy.lastModified = time
            add("working_corpora", MacImport.corpus(copy))
            outcome.id = copy.id.uuidString
        }
        if var copy = pack.envelope.customVolumeScopes.first {
            copy.id = UUID()
            copy.createdAt = time
            copy.lastModified = time
            add("volume_scopes", MacImport.scope(copy))
            outcome.id = copy.id.uuidString
        }
    }

    /// A copied visit, as the app duplicates one (`ArchiveVisitPlanWrites.duplicate`), under its own name and with tiers of
    /// its own.
    private mutating func visit() {
        guard let plan = pack.envelope.archiveVisits.first else { return }
        var copy = ArchiveVisitPlanWrites.duplicate(of: plan, id: UUID(), now: time)
        let tiers = Dictionary(plan.tiers.map { ($0.id, UUID()) }, uniquingKeysWith: { first, _ in first })
        copy.name = plan.name
        copy.projectIds = projects(plan.projectIds)
        copy.tiers = plan.tiers.map { ArchiveVisitTier(id: tiers[$0.id] ?? UUID(), label: $0.label, order: $0.order) }
        copy.documents = ArchiveVisitRoutes.firstOfEachId(copy.documents, \.id)
        copy.targets = ArchiveVisitRoutes.firstOfEachId(copy.targets, \.id)
        add("visit_plans", MacImport.plan(copy))
        for document in copy.documents { add("visit_documents", MacImport.seed(document, of: copy.id)) }
        for var target in copy.targets {
            target.tierId = target.tierId.flatMap { tiers[$0] }
            add("visit_targets", MacImport.target(target, of: copy.id))
        }
        outcome.id = copy.id.uuidString
    }

    // MARK: Helpers

    private mutating func add(_ table: String, _ row: ImportRow) { writes.append(ImportWrite(table, .add, row: row)) }

    private mutating func count(_ what: CopyCount.What, found: Bool) {
        let index = outcome.with.firstIndex { $0.what == what } ?? outcome.with.endIndex
        if index == outcome.with.endIndex { outcome.with.append(CopyCount(what: what, count: 0, found: 0)) }
        outcome.with[index].count += 1
        if found { outcome.with[index].found += 1 }
    }

    /// What stands in the space for the pack's `id` of `table`: for one that was gone already, a new id, which names nothing, so
    /// that the copy shares none with its original; and the kit's own for no highlight chosen, itself.
    private mutating func stands(_ table: String, for id: UUID) -> UUID {
        if id == CollectionSelectedPassages.noneChosen { return id }
        let stands = ids[table]?[id] ?? UUID()
        ids[table, default: [:]][id] = stands
        return stands
    }

    private static func once<Value: Hashable>(_ list: [Value]) -> [Value] {
        var seen = Set<Value>()
        return list.filter { seen.insert($0).inserted }
    }

    /// The time each of `ids` is made at, a millisecond before the one ahead of it, so that the first of them stays the newest.
    private func times(for ids: [UUID]) -> [UUID: Date] {
        Dictionary(ids.enumerated().map { ($1, UserStoreDate.rounded(time.addingTimeInterval(-Double($0) / 1_000))) }, uniquingKeysWith: { first, _ in first })
    }

    /// The space's records of `table` on each of `documents`.
    private func records<Record>(_ table: String, on documents: [(volumeId: String, documentId: String)],
                                 _ record: (Fields) throws -> Record) throws -> [DocumentKey: [Record]] {
        var records: [DocumentKey: [Record]] = [:]
        for row in try space.rows(table, on: Set(documents.map { DocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) })) {
            let fields = Fields(table, row)
            let document = DocumentKey(volumeId: try fields.text("volume_id"), documentId: try fields.text("document_id"))
            records[document, default: []].append(try record(fields))
        }
        return records
    }
}
