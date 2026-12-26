// A collection's `.fruscollection` file, both ways, and a smart collection's static snapshot (PLAN's
// S18f), each the kit's: the file written by `NativeCollectionSerializer.makeFile(from:includeNotes:
// resolveNoteTexts:resolveHeadnote:)` and `encode` from the collection's values as the store holds them, its
// prose as the RTF it keeps, S15d's codec's for a note block written here, and each document's headnote as its
// text since S32b (FRUS-Explorer#2055); read by `decode` and `importedValues(from:)` into a new collection with
// the notes and the headnote drafts the file carries; and a snapshot made by
// `SmartCollectionSnapshot.snapshot(of:results:)` of its saved search's results, which
// `CollectionSmartSearch` runs.
// - `POST /api/v1/me/collections/{id}/export` with `{"format": "fruscollection", "includeNotes"}` answers
//   the file (CollectionExports.swift's route), named as the app's `writeTemporaryFile(_:)` names it,
//   and keeps it in the history as the app's sheet keeps it, counting its document entries.
// - `POST /api/v1/me/collections/import` takes a file's bytes, as JSON, and answers the collection it
//   becomes, made as the app's Import Collection… makes it.
// - `POST /api/v1/me/collections/{id}/snapshot` answers the static collection a smart one's results make,
//   as the app's Create Static Snapshot makes it, leaving the smart one as it is.
//
// App code mirrored here, held to its source by CollectionFileParityTests:
// - `ExportSheetView.runNativeExport()`: the smart collection's refusal, the notes each document entry
//   carries when they are included (`resolveNoteTexts`), and the history's count of document entries;
// - `NativeCollectionSerializer.makeFile(from:includeNotes:resolveNoteTexts:)` over a `Collection`, which
//   heals a pre-RTF prose blob to RTF first, and each headnote as `headnoteForFile` reads it from the store;
// - `CollectionListView.importCollection(from:)` and `apply(_:into:)`: the collection filed under the
//   project the user works in, its notes made on their documents with no project, each headnote the file
//   carries a draft of the import's own, and each field the values leave out at the model's initial value;
//   a headnote draft of the user's an entry of an older file names copied for it, as
//   `GeneratedSummary.duplicateHeadnoteDraft(id:to:in:)` copies one;
// - `CollectionListView.snapshotSmartCollection(_:)` and `SmartCollectionSnapshot.create(from:results:into:)`:
//   the snapshot filed under the project the user works in too, with every setting of the smart collection and
//   its apparatus blocks, each block's headnote draft copied for it (FRUS-Explorer#2029).

import FRUSCoreKit
import FRUSLightCore
import FRUSRichText
import Foundation
import Hummingbird
import NIOCore

enum CollectionFileRoutes {
    /// The largest file an import takes: room for a collection of a thousand documents, each with notes.
    static let fileLimit = 16 * 1_024 * 1_024
    /// The most entries, and the most notes, one file brings: five times a smart collection's 1,000 results,
    /// which the app's snapshot makes a collection of, so that no file holds the store, which every user
    /// shares, for long.
    static let entryLimit = 5_000

    /// `export.native.smartUnsupported`: a smart collection's documents are its search's, which no file carries.
    static let smartUnsupported = "Smart collections can’t be shared as a file yet."

    static func add(to me: RouterGroup<APIRequestContext>, imports: RouterGroup<APIRequestContext>, services: UserDataServices,
                    resources: ServerResources, provider: ServedIndexProvider) {
        let store = services.store
        let now = services.now

        // Import Collection…: the file a reader chooses, as it is, the new collection opened in its editor.
        imports.post("collections/import") { request, context -> EditedResponse<CollectionDetail> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let data: Data
            do {
                data = Data(buffer: try await request.body.collect(upTo: fileLimit))
            } catch is NIOTooManyBytesError {
                throw JSONBody.tooLarge(fileLimit)
            } catch let error as HTTPError where error.status == .contentTooLarge {
                throw JSONBody.tooLarge(fileLimit)
            }
            let active = try await Blocking.run { try access.activeProjectId(in: store) }.flatMap(UUID.init(uuidString:))
            let instant = now()
            let time = UserStoreDate.rounded(instant)
            // Read off the cooperative pool, as a Mac JSON export's import reads its file.
            var made = try await Blocking.run { try imported(data, projectId: active, at: time) }
            let (drafts, unreadable) = try await CollectionRoutes.headnoteDrafts(of: access.space, in: store)
            let copies = copyingDrafts(&made.collection, drafts: drafts, unreadable: unreadable,
                                       leaving: Set(made.drafts.map(\.id)), at: time)
            let rows: CollectionRows
            do {
                rows = try await Blocking.run { [made] in
                    try store.addCollection(CollectionRoutes.change(made.collection, addedSummaries: made.drafts + copies,
                                                                    notes: made.notes), for: access.space.id, by: access.making(at: instant))
                }
            } catch let error as ResearchRowStoreError {
                throw APIProblem(.internalServerError, code: "STORE_REFUSED", detail: error.description)
            }
            let location = access.location("collections/\(made.collection.id.uuidString)", context)
            return EditedResponse(status: .created, headers: [.location: location],
                                  response: try await CollectionRoutes.detail(rows, for: access.space, in: store,
                                                                              resources: resources, provider: provider))
        }

        // Create Static Snapshot: the smart collection's results now, as a collection of their documents.
        me.post("collections/:collectionId/snapshot") { request, context -> EditedResponse<CollectionDetail> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let smart = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            guard smart.savedSearchId != nil else {
                throw APIProblem(.conflict, code: "COLLECTION_NOT_SMART",
                                 detail: "This collection is not linked to a saved search, so there is nothing to snapshot.")
            }
            let refs = try await context.whileClientConnected {
                try await CollectionExportRoutes.smartRefs(of: smart, for: access.space, in: store, provider: provider)
            }
            let active = try await Blocking.run { try access.activeProjectId(in: store) }.flatMap(UUID.init(uuidString:))
            // The drafts the carried blocks name, read only where one names any.
            let namesDraft = smart.entries.contains { $0.entryKind == .generated && $0.headnoteSummaryId != nil }
            let (drafts, unreadable) = namesDraft ? try await CollectionRoutes.headnoteDrafts(of: access.space, in: store) : ([:], [])
            let instant = now()
            let made = snapshot(of: smart, results: refs, projectId: active, drafts: drafts, unreadable: unreadable,
                                at: UserStoreDate.rounded(instant))
            let rows = try await Blocking.run {
                try store.addCollection(CollectionRoutes.change(made.collection, addedSummaries: made.drafts), for: access.space.id,
                                        by: access.making(at: instant))
            }
            let location = access.location("collections/\(made.collection.id.uuidString)", context)
            return EditedResponse(status: .created, headers: [.location: location],
                                  response: try await CollectionRoutes.detail(rows, for: access.space, in: store,
                                                                              resources: resources, provider: provider))
        }
    }

    // MARK: - The file a collection writes

    /// `runNativeExport()`'s file: refused for a smart collection, in the app's words; else the kit's file
    /// of the collection's values, its prose healed, each document's headnote where it prints as
    /// `headnoteForFile` reads it (`FileSummaries`), each document's passages at Selected passages as
    /// `passagesForFile` reads them (L46), and with "Include my research notes" each document
    /// entry's notes as the sheet resolves them, from the user's notes the last changed first, as the
    /// editor's `allNotes` lists them; with the document entries the history counts, and the file's name.
    static func nativeFile(_ collection: CollectionExport, includeNotes: Bool, for space: SpaceID,
                           in store: any UserDataStore) async throws -> (data: Data, documents: Int, name: String) {
        guard collection.savedSearchId == nil else {
            throw APIProblem(.conflict, code: "SMART_COLLECTION_NOT_SHAREABLE", detail: smartUnsupported)
        }
        let notes = includeNotes ? try await Blocking.run { try store.notes(for: space.id) } : []
        // A headnote travels only on a document's entry.
        let summaries = collection.entries.contains { $0.entryKind == .document }
            ? try await Blocking.run { try FileSummaries.read(for: space, in: store) } : FileSummaries()
        var values = collection
        values.entries = values.entries.map(healed)
        // L46: a document at Selected passages carries its passages as their text, since its highlights do not travel; the
        // highlights are read only where a document is at that depth.
        let highlights = CollectionEntryRoutes.passageEntries(of: values).isEmpty
            ? [:] : try await CollectionEntryRoutes.highlightsByDocument(of: space, in: store)
        // The first row the store cannot read that a headnote the file carries would read, the store's damage. The kit
        // asks only for the headnotes that print, so damage elsewhere leaves the file as it was.
        var damage: FileSummaries.Unreadable?
        let file = NativeCollectionSerializer.makeFile(
            from: values, includeNotes: includeNotes,
            resolveNoteTexts: { entry in noteTexts(for: entry, among: notes) },
            resolveHeadnote: { entry, preferredPromptId in
                if damage == nil { damage = summaries.damage(for: entry) }
                return summaries.headnote(for: entry, preferredPromptId: preferredPromptId, authorLine: collection.authorLine)
            },
            resolvePassages: { entry in passagesForFile(of: entry, highlights: highlights) })
        if let damage {
            throw APIProblem(.internalServerError, code: "STORE_DAMAGED",
                             detail: "The collection's summaries could not be read: \(damage.problem)")
        }
        let data: Data
        do {
            data = try NativeCollectionSerializer.encode(file)
        } catch {
            throw APIProblem(.internalServerError, code: "EXPORT_NOT_RENDERED", detail: "The collection's file could not be written: \(error)")
        }
        let documents = collection.entries.filter { $0.entryKind == .document }.count
        return (data, documents, CollectionExportNaming.fileName(savedName: file.name, suffix: CollectionExportFormat.fruscollection.suffix))
    }

    /// `passagesForFile(of:in:)`: the passages a document entry prints from at Selected passages, as a collection file
    /// carries them (L46): the highlights chosen for it, else those an earlier file brought, which the entry keeps, else
    /// all of the document's highlights (`CollectionSelectedPassages.candidates`), each as its words with where they were.
    static func passagesForFile(of entry: CollectionEntryExport,
                                highlights: [String: [DocumentHighlightExport]]) -> [CollectionSelectedPassages.Passage] {
        CollectionSelectedPassages.candidates(
            highlights: highlights["\(entry.volumeId)/\(entry.documentId)"] ?? [], selectedHighlightIds: entry.selectedHighlightIds ?? [],
            imported: CollectionSelectedPassages.importedPassages(inEntryText: entry.text)).passages
    }

    /// The user's summaries as `headnoteForFile(volumeId:documentId:summaryId:preferredPromptId:authorLine:in:)` reads
    /// the store for a file's headnotes: each by its id, the first the store took of an id, as the app's fetch by id
    /// takes the first, and each document's, but headnote drafts and those with no words, which its fallback leaves out.
    /// A row the export cannot read is the store's damage, which fails a file only where one of the headnotes it carries
    /// would read the row (`damage(for:)`): a file read no summaries before S32b, and damage elsewhere leaves it so.
    struct FileSummaries: Sendable {
        /// Every summary, by its id: the first copy the store took of it.
        var byId: [UUID: GeneratedSummaryExport] = [:]
        /// Each document's summaries with words, but its headnote drafts, by `volumeId/documentId`, in the store's order.
        var stored: [String: [GeneratedSummaryExport]] = [:]
        /// The rows the export cannot read, in the store's order.
        var unreadable: [Unreadable] = []

        /// A row the export cannot read: its id and its document, as far as the row gives them, whether it is marked a
        /// headnote draft, and why the export cannot read it.
        struct Unreadable: Sendable {
            var id: UUID?
            var document: String?
            var isHeadnoteDraft: Bool
            var problem: String
        }

        /// The user's summaries, read from the store, each row the export cannot read set aside among `unreadable`.
        static func read(for space: SpaceID, in store: any UserDataStore) throws -> FileSummaries {
            let rows = try store.researchRows(for: space.id, tables: ["summaries"])
            var summaries = FileSummaries()
            for row in rows["summaries"] {
                let summary: GeneratedSummaryExport
                do {
                    summary = try ResearchExport.summary(ResearchExport.Fields("summaries", row))
                } catch let error as ResearchExportError {
                    let text = { (column: String) in row.values[column]?.text }
                    summaries.unreadable.append(Unreadable(
                        id: text("id").flatMap(UUID.init(uuidString:)),
                        document: text("volume_id").flatMap { volume in text("document_id").map { "\(volume)/\($0)" } },
                        isHeadnoteDraft: row.values["is_headnote_draft"]?.integer == 1, problem: error.description))
                    continue
                }
                if summaries.byId[summary.id] == nil { summaries.byId[summary.id] = summary }
                guard summary.isHeadnoteDraft != true, !summary.responseText.isEmpty else { continue }
                summaries.stored["\(summary.volumeId)/\(summary.documentId)", default: []].append(summary)
            }
            return summaries
        }

        /// The row the store cannot read that `headnote(for:preferredPromptId:authorLine:)` would read for `entry`, if
        /// any: the summary it chose, where that is one; else, where it chose none the store can read with words, any of
        /// its document's that the fallback could take, which leaves headnote drafts out.
        func damage(for entry: CollectionEntryExport) -> Unreadable? {
            if let id = entry.headnoteSummaryId {
                if let chosen = byId[id], !chosen.responseText.isEmpty { return nil }
                if let row = unreadable.first(where: { $0.id == id }) { return row }
            }
            return unreadable.first { !$0.isHeadnoteDraft && $0.document == "\(entry.volumeId)/\(entry.documentId)" }
        }

        /// `headnoteForFile`: the summary the entry chose, where it has words, else the document's newest stored
        /// summary under `preferredPromptId`, else its newest (`SummaryRecency.headnoteFallback`), as the file carries
        /// it with its writer (`FRUSCollectionFile.Headnote(summary:authorLine:)`); none where nothing is stored.
        func headnote(for entry: CollectionEntryExport, preferredPromptId: UUID?, authorLine: String?) -> FRUSCollectionFile.Headnote? {
            if let id = entry.headnoteSummaryId, let chosen = byId[id], !chosen.responseText.isEmpty {
                return FRUSCollectionFile.Headnote(summary: chosen, authorLine: authorLine)
            }
            return SummaryRecency.headnoteFallback(stored["\(entry.volumeId)/\(entry.documentId)"] ?? [],
                                                   preferredPromptId: preferredPromptId, promptId: { $0.promptId },
                                                   recency: { $0.recency })
                .flatMap { FRUSCollectionFile.Headnote(summary: $0, authorLine: authorLine) }
        }
    }

    /// The sheet's `resolveNoteTexts`: the entry's explicit selection, else its legacy single-note link,
    /// else every note on its document, each note's text, none empty, in `allNotes`' order.
    static func noteTexts(for entry: CollectionEntryExport, among allNotes: [NoteRecord]) -> [String] {
        if !entry.selectedNoteIds.isEmpty {
            return entry.selectedNoteIds.compactMap { id in
                allNotes.first { UUID(uuidString: $0.id) == id }?.bodyText
            }.filter { !$0.isEmpty }
        }
        if let legacyId = entry.researchNoteId, let legacy = allNotes.first(where: { UUID(uuidString: $0.id) == legacyId }) {
            return legacy.bodyText.isEmpty ? [] : [legacy.bodyText]
        }
        return allNotes
            .filter { $0.documentId == entry.documentId && $0.volumeId == entry.volumeId }
            .map(\.bodyText)
            .filter { !$0.isEmpty }
    }

    /// A prose entry as the file carries it, `ProseRichText.migrateLegacyJSONIfNeeded`'s: RTF as it is
    /// kept, and a pre-RTF blob, July 2026's `AttributedString` JSON, as RTF, the codec's of the blob's own
    /// text, where the app writes its bold and italic too, which the web reads as its text alone; anything
    /// else as it is, as the app leaves what it cannot read.
    static func healed(_ entry: CollectionEntryExport) -> CollectionEntryExport {
        guard entry.entryKind == .prose, let stored = entry.richText, !stored.isEmpty, RTFReader.read([UInt8](stored)) == nil,
              let text = legacyText(stored), RichTextRuns.textProblem(text) == nil else { return entry }
        var healed = entry
        healed.richText = Data(RTFWriter.write([RichTextRun(text: text)]))
        return healed
    }

    /// The text of a legacy blob, an `AttributedString`'s `Codable` JSON: an array of its runs' strings, each
    /// followed by its attributes, an object; nil for any other JSON or none.
    static func legacyText(_ data: Data) -> String? {
        guard let runs = try? JSONSerialization.jsonObject(with: data) as? [Any], !runs.isEmpty, runs.count.isMultiple(of: 2) else {
            return nil
        }
        var text = ""
        for (index, element) in runs.enumerated() {
            if index.isMultiple(of: 2) {
                guard let run = element as? String else { return nil }
                text += run
            } else if !(element is [String: Any]) {
                return nil
            }
        }
        return text
    }

    /// Why the kit refused a file, in its words, but for one that a newer version made: the app's says "Update the app to
    /// open it.", and a server is not its reader's to update.
    static func inServersWords(_ refusal: NativeCollectionError) -> String {
        (refusal.errorDescription ?? "\(refusal)")
            .replacingOccurrences(of: "Update the app to open it.", with: "Ask the person who runs this server to update it.")
    }

    // MARK: - The collection a file makes

    /// `importCollection(from:into:)`: the file decoded and checked by the kit, refused in its words, a
    /// file that is no JSON as one that is no collection; then `apply(_:into:)` over the kit's values: a
    /// new collection, made now, in the project the user works in, its entries each made now, the notes
    /// the file carries made on their documents with no project, each linked to its entry, and each
    /// headnote it carries a draft of the import's own, made now, which its entry names (FRUS-Explorer#2055).
    /// Each text is refused as an editor's would be, with U+0000 or past a note's length.
    static func imported(_ data: Data, projectId: UUID?, at time: Date) throws
        -> (collection: CollectionExport, notes: [NoteRecord], drafts: [GeneratedSummaryExport]) {
        let file: FRUSCollectionFile
        do {
            file = try NativeCollectionSerializer.decode(data)
        } catch let error as NativeCollectionError {
            let code = if case .unsupportedVersion = error { "COLLECTION_FILE_TOO_NEW" } else { "NOT_A_COLLECTION_FILE" }
            throw APIProblem(.unprocessableContent, code: code, detail: inServersWords(error))
        } catch {
            throw APIProblem(.unprocessableContent, code: "NOT_A_COLLECTION_FILE",
                             detail: inServersWords(NativeCollectionError.notACollectionFile))
        }
        let values = NativeCollectionSerializer.importedValues(from: file)
        guard values.collection.entries.count <= entryLimit, values.notes.count <= entryLimit else {
            throw APIProblem(.unprocessableContent, code: "COLLECTION_FILE_TOO_LARGE",
                             detail: "A collection file may bring at most \(entryLimit) entries and \(entryLimit) notes; this one brings \(values.collection.entries.count) entries and \(values.notes.count) notes.")
        }
        var collection = values.collection
        try checkTexts(of: collection)
        collection.projectIds = projectId.map { [$0] } ?? []
        collection.createdAt = time
        collection.lastModified = time
        for index in collection.entries.indices {
            collection.entries[index].createdAt = time
            collection.entries[index].lastModified = time
        }
        let notes = try values.notes.enumerated().map { index, note in
            _ = try CollectionRoutes.checked(note.bodyText, "entries' notes[\(index)]")
            return NoteRecord(id: note.id.uuidString, volumeId: note.volumeId, documentId: note.documentId, bodyText: note.bodyText,
                              richText: nil, projectIds: [], userTagIds: [], selectedSummaryIds: [], createdAt: time, lastModified: time)
        }
        // As the app's `GeneratedSummary(…, authorship: draft.authorship ?? .aiGenerated, isHeadnoteDraft: true,
        // writerName: draft.writerName)`, under the id the kit gave it, which its entry names.
        let drafts = try values.headnoteDrafts.enumerated().map { index, draft in
            var draft = draft
            _ = try CollectionRoutes.checked(draft.responseText, "entries' headnotes[\(index)].text")
            if let name = draft.writerName { _ = try CollectionRoutes.checked(name, "entries' headnotes[\(index)].writerName") }
            draft.authorship = draft.authorship ?? .aiGenerated
            draft.isHeadnoteDraft = true
            draft.createdAt = time
            draft.lastModified = time
            return draft
        }
        return (collection, notes, drafts)
    }

    /// Every text a file gives its collection and entries, each held to what an editor's field keeps.
    static func checkTexts(of collection: CollectionExport) throws {
        for (text, field) in [(collection.name, "name"), (collection.note, "note"), (collection.subtitle, "subtitle"),
                              (collection.authorLine, "authorLine"), (collection.introductionText, "introductionText"),
                              (collection.defaultBodyDepth, "composition.defaultBodyDepth"),
                              (collection.footnoteStyle, "composition.footnoteStyle"), (collection.tocStyle, "composition.tocStyle"),
                              (collection.citationStyle, "citationStyle"), (collection.opening, "opening"),
                              (collection.labelsJSON, "labels"), (collection.documentBreak, "documentBreak")] {
            if let text { _ = try CollectionRoutes.checked(text, field) }
        }
        for (index, entry) in collection.entries.enumerated() {
            for (text, field) in [(entry.documentId, "documentId"), (entry.volumeId, "volumeId"), (entry.text, "text"),
                                  (entry.titleOverride, "titleOverride"), (entry.bodyDepthOverride, "bodyDepthOverride"),
                                  (entry.excerptRenderingVersion, "excerptRenderingVersion"), (entry.excerptColorTag, "excerptColorTag"),
                                  (entry.generatedBlockType, "generatedBlockType"), (entry.dateLine, "dateLine")] {
                if let text { _ = try CollectionRoutes.checked(text, "entries[\(index)].\(field)") }
            }
            // A document's and a volume's ids as the routes that add one take them, a volume's any FRUS id.
            for (id, field) in [(entry.documentId, "documentId"), (entry.volumeId, "volumeId")] where !id.isEmpty {
                guard id.utf8.count <= 256, FRUSURLScheme.isSafeComponent(id) else {
                    throw CollectionRoutes.invalidField("entries[\(index)].\(field)", "\(id.prefix(60)) is not a document's or a volume's id.")
                }
            }
        }
    }

    /// `GeneratedSummary.duplicateHeadnoteDraft(id:to:in:)`: each headnote draft of the user's an entry names,
    /// copied for it, its writer with it, so that the collection shares no draft with the one it came from, whose
    /// headnote a save or a delete of either would take: an entry of a file before L58, which named its draft by
    /// its id, brought back into the account it came from (#1999), and a block a snapshot carries
    /// (FRUS-Explorer#2029). The drafts the file's own headnotes made, among `fileDrafts`, are their entries'
    /// already. A draft the server cannot read the entry names no longer, as a duplicate's names none, the web's own.
    static func copyingDrafts(_ collection: inout CollectionExport, drafts: [UUID: GeneratedSummaryExport], unreadable: Set<UUID>,
                              leaving fileDrafts: Set<UUID> = [], at time: Date) -> [GeneratedSummaryExport] {
        var copies: [GeneratedSummaryExport] = []
        for index in collection.entries.indices {
            guard let draftId = collection.entries[index].headnoteSummaryId, !fileDrafts.contains(draftId) else { continue }
            if var draft = drafts[draftId] {
                draft.id = UUID()
                draft.authorship = draft.authorship ?? .aiGenerated
                draft.isHeadnoteDraft = true
                draft.createdAt = time
                draft.lastModified = time
                copies.append(draft)
                collection.entries[index].headnoteSummaryId = draft.id
            } else if unreadable.contains(draftId) {
                collection.entries[index].headnoteSummaryId = nil
            }
        }
        return copies
    }

    // MARK: - The snapshot

    /// `snapshotSmartCollection(_:)`: the kit's snapshot of the smart collection with its entries, every setting
    /// of it and its apparatus blocks around one document entry a result (FRUS-Explorer#2029), made now, each field
    /// its values leave out at the model's initial value, as `Collection.newForImport` writes them, filed under the
    /// project the user works in when the source was not; and the headnote drafts its blocks name, each copied for
    /// its block (`copyingDrafts`).
    static func snapshot(of smart: CollectionExport, results: [SmartCollectionDocumentRef], projectId: UUID?,
                         drafts: [UUID: GeneratedSummaryExport] = [:], unreadable: Set<UUID> = [],
                         at time: Date) -> (collection: CollectionExport, drafts: [GeneratedSummaryExport]) {
        var made = SmartCollectionSnapshot.snapshot(of: smart, results: results.map { (documentId: $0.documentId, volumeId: $0.volumeId) })
        made.createdAt = time
        made.lastModified = time
        if let projectId, !made.projectIds.contains(projectId) { made.projectIds.append(projectId) }
        for index in made.entries.indices {
            made.entries[index].createdAt = time
            made.entries[index].lastModified = time
        }
        let copies = copyingDrafts(&made, drafts: drafts, unreadable: unreadable, at: time)
        return (made, copies)
    }
}
