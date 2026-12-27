// PLAN's S18f done-when, over the kit's own index of the three fixture volumes with their TEI mounted:
// each `.fruscollection` file the server writes is the kit's to the byte, `NativeCollectionSerializer`'s
// of the collection as the user's JSON export records it, with and without the notes, which the app's
// sheet resolves; each file imports as the kit reads it, and its export again is the same file; a smart
// collection's exports and previews, capped and whole, are the kit's for its saved search's results over
// the same index; and a snapshot is the kit's of them. The second and third tests hold the app code the
// server and the browser app mirror, and the app's words they take, to the app's source.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import FRUSRichText
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionFileParityTests {
    typealias Session = CollectionExportParityTests.Session
    static let kennedy = CollectionExportParityTests.kennedy
    static let sahara = CollectionExportParityTests.sahara

    static func json(_ object: [String: Any?]) throws -> String { try CollectionExportParityTests.json(object) }

    @Test func eachFileAndEachSmartExportAreTheKitsByteForByte() async throws {
        try await ServedFixture.run { client, files in
            let session = try await Session.open(client)
            let base = "/api/v1/me/collections"
            let project = try await session.json(Project.self, .post, "/api/v1/me/projects", ["name": "Vienna"])

            // A collection with every kind of entry and every part of a file: sections two deep, documents of two
            // volumes with overrides, a title override and a headnote, a note block in rich text, an excerpt, two
            // apparatus blocks, the title page, the introduction and the colophon; and notes, one document's all,
            // another's chosen.
            let rich = try await session.json(CollectionDetail.self, .post, base, ["name": "Letters, shared"])
            let path = "\(base)/\(rich.id)"
            _ = try await session.send(.patch, path, try Self.json([
                "subtitle": "A reader", "authorLine": "A. Historian", "includeColophon": true, "applyHighlights": true,
                "includeSourceNote": true, "tocStyle": "headerAndDateline", "defaultIncludeHeadnote": true,
                "introductionText": "An introduction, in part bold.",
                "introductionRuns": [CollectionExportParityTests.run("An introduction, "), CollectionExportParityTests.run("in part bold.", bold: true)],
            ]))
            let heading = try await session.json(CollectionEdit.self, .post, "\(path)/blocks", ["kind": "heading"])
            _ = try await session.send(.patch, "\(path)/entries/\(heading.entryIds[0])", try Self.json(["text": "The first letters"]))
            let letters = try await session.json(CollectionEdit.self, .post, "\(path)/documents",
                                                 CollectionExportParityTests.documents(Self.kennedy, ["d1", "d2", "d3"]))
            let prose = try await session.json(CollectionEdit.self, .post, "\(path)/blocks", ["kind": "prose"])
            _ = try await session.send(.patch, "\(path)/entries/\(prose.entryIds[0])", try Self.json([
                "text": "Read these together.",
                "runs": [CollectionExportParityTests.run("Read these "), CollectionExportParityTests.run("together", italic: true),
                         CollectionExportParityTests.run(".")],
            ]))
            let v2 = try await session.version(Self.kennedy, "d2")
            _ = try await session.send(.post, "\(path)/excerpts", try Self.json([
                "volumeId": Self.kennedy, "documentId": "d2", "startOffset": 200, "endOffset": 340, "renderingVersion": v2,
            ]))
            let later = try await session.json(CollectionEdit.self, .post, "\(path)/blocks", ["kind": "heading"])
            _ = try await session.send(.patch, "\(path)/entries/\(later.entryIds[0])", try Self.json(["text": "Elsewhere", "bodyDepthOverride": "index"]))
            _ = try await session.send(.post, "\(path)/entries/\(later.entryIds[0])/indent")
            _ = try await session.send(.post, "\(path)/documents", try Self.json(CollectionExportParityTests.documents(Self.sahara, ["d87"])))
            for type in ["chronology", "bibliography"] {
                _ = try await session.send(.post, "\(path)/blocks", try Self.json(["generatedBlockType": type]))
            }
            _ = try await session.send(.patch, "\(path)/entries/\(letters.entryIds[0])", try Self.json([
                "titleOverride": "The first letter", "includeRelatedDocuments": true, "includeFootnotesOverride": false,
            ]))
            func note(_ document: String, _ text: String) async throws -> Note {
                try await session.json(Note.self, .post, "/api/v1/me/volumes/\(Self.kennedy)/documents/\(document)/notes",
                                       ["bodyText": text, "runs": nil, "userTagIds": [], "projectIds": [], "selectedSummaryIds": []])
            }
            _ = try await note("d1", "Read beside the second letter.")
            // A second apart, as the JSON export the reference reads writes its times to the second, and a
            // document's every note is the app's `allNotes` order, the last changed first.
            _ = try await note("d2", "The second letter's first note.")
            try await Task.sleep(for: .milliseconds(1_100))
            let leftOut = try await note("d2", "A note left out.")
            try await Task.sleep(for: .milliseconds(1_100))
            _ = try await note("d2", "The second letter's second note.")
            _ = try await session.send(.patch, "\(path)/entries/\(letters.entryIds[1])", try Self.json(["note": ["id": leftOut.id, "included": false]]))
            // The first letter's headnote, the researcher's own, which a file carries as its text since L58
            // (FRUS-Explorer#2055), named by the author line.
            _ = try await session.send(.put, "\(path)/entries/\(letters.entryIds[0])/headnote", try Self.json(["text": "The first letter, in brief."]))
            // The first section in selected passages, and the first letter's highlight, which its file carries as a passage
            // since L46, as its text with where it was, since the highlights do not travel; the other two have none.
            let v1 = try await session.version(Self.kennedy, "d1")
            _ = try await session.send(.post, "/api/v1/me/volumes/\(Self.kennedy)/documents/d1/highlights", try Self.json([
                "startOffset": 12, "endOffset": 60, "colorTag": "green", "renderingVersion": v1,
            ]))
            _ = try await session.send(.patch, "\(path)/entries/\(heading.entryIds[0])", try Self.json(["bodyDepthOverride": "selectedPassages"]))

            // A smart collection of a saved search past the preview's cap, with two apparatus blocks, one of whose
            // results only a note of the user's finds; and a plain one.
            _ = try await session.json(Note.self, .post, "/api/v1/me/volumes/frus1894Nicaragua/documents/d1/notes",
                                       ["bodyText": "Compare the Vienna talks.", "runs": nil, "userTagIds": [], "projectIds": [], "selectedSummaryIds": []])
            let saved = try await session.json(SavedSearch.self, .post, "/api/v1/me/saved-searches",
                                               ["name": "Vienna", "search": "keywords=vienna&includeNotes=true"])
            let smart = try await session.json(CollectionDetail.self, .post, base, ["name": "Vienna, as searched"])
            for type in ["chronology", "personsIndex"] {
                _ = try await session.send(.post, "\(base)/\(smart.id)/blocks", try Self.json(["generatedBlockType": type]))
            }
            _ = try await session.send(.patch, "\(base)/\(smart.id)", try Self.json(["savedSearchId": saved.id, "includeNotes": false]))
            let plain = try await session.json(CollectionDetail.self, .post, base, ["name": "Two letters"])
            _ = try await session.send(.post, "\(base)/\(plain.id)/documents", try Self.json(CollectionExportParityTests.documents(Self.kennedy, ["d1", "d2"])))

            let active = try ServedFixture.decode(ProjectList.self, try await session.get("/api/v1/me/projects")).activeProjectId
            #expect(active == project.id)
            var kit = try await KitReference(files: files, session: session, activeProject: active)

            // The native file, the kit's to the byte, with and without the notes.
            var written: [String: Data] = [:]
            for collection in [rich.id, plain.id] {
                for includeNotes in [false, true] {
                    let served = Data(buffer: try await session.send(.post, "\(base)/\(collection)/export",
                                                                     try Self.json(["format": "fruscollection", "includeNotes": includeNotes])).body)
                    let theirs = try kit.nativeFile(collection, includeNotes: includeNotes)
                    #expect(served == theirs, "\(collection)'s file, notes \(includeNotes): \(served.count) bytes, the kit's \(theirs.count)")
                    if includeNotes { written[collection] = served }
                }
            }
            let shared = try NativeCollectionSerializer.decode(try #require(written[rich.id]))
            // The chronology at the front, as the kit places it.
            #expect(shared.formatVersion == 2 && shared.entries.map(\.kind)
                == ["generated", "heading", "document", "document", "document", "prose", "excerpt", "heading", "document", "generated"],
                "\(shared.entries.map(\.kind))")
            let d2 = try #require(shared.entries.first { $0.documentId == "d2" && $0.kind == "document" })
            #expect(d2.notes == ["The second letter's second note.", "The second letter's first note."], "the selection, newest first")
            #expect(RTFReader.read([UInt8](try #require(shared.entries.first { $0.kind == "prose" }?.richText)))?.text == "Read these together.")
            let headnote = try #require(shared.entries.first { $0.documentId == "d1" && $0.kind == "document" }?.headnote)
            #expect(headnote.text == "The first letter, in brief." && headnote.authorship == "userWritten" && headnote.writerName == "A. Historian")
            let carried = shared.entries.filter { $0.kind == "document" }.map { $0.passages?.map { [$0.colorTag ?? "", $0.renderingVersion ?? ""] } }
            #expect(carried == [[["green", v1]], nil, nil, nil], "the first letter's passage, and none for the rest: \(carried)")

            // Each file imports as the kit reads it, into a collection whose file is the same file again.
            for (collection, file) in written {
                let response = try await session.send(.post, "\(base)/import", String(decoding: file, as: UTF8.self))
                let imported = try ServedFixture.decode(CollectionDetail.self, response)
                let again = Data(buffer: try await session.send(.post, "\(base)/\(imported.id)/export",
                                                               try Self.json(["format": "fruscollection", "includeNotes": true])).body)
                #expect(again == file, "\(collection)'s file, imported and written again")
                kit = try await KitReference(files: files, session: session, activeProject: active)
                let record = try kit.collection(imported.id)
                let values = NativeCollectionSerializer.importedValues(from: try NativeCollectionSerializer.decode(file)).collection
                #expect(Self.normalized(record) == Self.normalized(values), "\(collection)'s import is the kit's reading of its file")
                #expect(record.projectIds == [try #require(UUID(uuidString: project.id))])
            }

            // A smart collection's exports and previews, the kit's for its saved search's results.
            let results = try ServedFixture.decode(CollectionExportRoutes.Results.self, try await session.get("\(base)/\(smart.id)/results"))
            #expect(results.total > 20 && results.total < 40, "past the preview's cap: \(results.total)")
            #expect(results.items.contains { $0.volumeId == "frus1894Nicaragua" && $0.documentId == "d1" }, "a result the user's note finds")
            for format in CollectionExportFormat.allCases where format != .fruscollection && format != .pdf {
                try await CollectionExportParityTests.sameDay { day in
                    let served = Data(buffer: try await session.send(.post, "\(base)/\(smart.id)/export",
                                                                     try Self.json(["format": format.rawValue, "timeZone": "UTC"])).body)
                    let theirs = try await kit.export(smart.id, format, on: day)
                    #expect(served == theirs, "the smart collection as \(format.rawValue): \(served.count) bytes, the kit's \(theirs.count)")
                }
            }
            for renderAll in [false, true] {
                try await CollectionExportParityTests.sameDay { day in
                    let served = String(buffer: try await session.get("\(base)/\(smart.id)/preview?renderAll=\(renderAll)&timeZone=UTC").body)
                    let theirs = try await kit.preview(smart.id, renderAll: renderAll, on: day)
                    // The server's one addition (PLAN's S33g), its links' script, taken out at its place.
                    #expect(CollectionExportParityTests.withoutTheLinksScript(served) == theirs, "the smart collection's preview, renderAll \(renderAll)")
                    #expect(served.components(separatedBy: "<section id=\"doc-").count - 1 == (renderAll ? results.total : 20))
                }
            }

            // A snapshot is the kit's of the results, as its values make it.
            let snapshot = try await session.json(CollectionDetail.self, .post, "\(base)/\(smart.id)/snapshot")
            kit = try await KitReference(files: files, session: session, activeProject: active)
            let made = try kit.collection(snapshot.id)
            let refs = results.items.map { (documentId: $0.documentId, volumeId: $0.volumeId) }
            // Of the smart collection with its entries: since FRUS-Explorer#2029 (L29) the snapshot keeps its apparatus blocks
            // and every setting, as the web's does since S32b, each record as the store fills it when it writes one.
            let theirs = SmartCollectionSnapshot.snapshot(of: try kit.collection(smart.id), results: refs)
            #expect(made.name == theirs.name && made.savedSearchId == nil && made.note == theirs.note)
            let shape: (CollectionEntryExport) -> [String] = { [$0.documentId, $0.volumeId, $0.kind ?? "", $0.generatedBlockType ?? ""] }
            #expect(made.entries.map(shape) == theirs.entries.map(shape))
            #expect(theirs.entries.filter { $0.entryKind == .generated }.count == 2, "the smart collection's two blocks")
            #expect(made.entries.map(\.sortOrder) == theirs.entries.map(\.sortOrder))
            let version = ResearchDataEnvelope.currentFormatVersion
            var filled = theirs.resolvedForImport(fromFormatVersion: version)
            filled.entries = theirs.entries.map { $0.resolvedForImport(fromFormatVersion: version) }
            #expect(Self.normalized(made) == Self.normalized(filled), "every setting and entry as the kit's snapshot has it")
            #expect(made.includeNotes == false, "the smart collection's own setting, kept")
            #expect(made.projectIds == [try #require(UUID(uuidString: project.id))], "the source's projects and the one worked in")
        }
    }

    /// A collection's values with what an import or a write mints left out: the ids, the times and the
    /// projects, and the notes and the headnote draft each entry names, which are new; and See also and Word's page
    /// numbers, which the app's model keeps without an optional, as their default where a file leaves them out, as
    /// `apply(_:into:)` takes them and the store keeps them since S32b's migration 10.
    static func normalized(_ collection: CollectionExport) -> CollectionExport {
        let none = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
        var values = collection
        values.id = none
        values.createdAt = nil
        values.lastModified = nil
        values.projectIds = []
        values.defaultIncludeRelatedDocuments = values.defaultIncludeRelatedDocuments ?? false
        values.pageNumbersInWord = values.pageNumbersInWord ?? false
        values.entries = values.entries.sorted { $0.sortOrder < $1.sortOrder }.map { entry in
            var entry = entry
            entry.id = none
            entry.createdAt = nil
            entry.lastModified = nil
            entry.selectedNoteIds = entry.selectedNoteIds.map { _ in none }
            entry.headnoteSummaryId = entry.headnoteSummaryId.map { _ in none }
            return entry
        }
        return values
    }

    /// The app code the server mirrors for the file, the smart collection and the headnote card, each
    /// held by the lines the app's source writes it in and the server's own.
    @Test func theServersMirrorsAreTheApps() throws {
        let sheet = try CollectionParityTests.app("Collections/CollectionExportSheet.swift")
        NoteViewParityTests.expect(sheet, holds: [
            // runNativeExport()
            #"guard collection.savedSearchId == nil else { exportError = String(localized: "export.native.smartUnsupported", defaultValue: "Smart collections can’t be shared as a file yet.") return }"#,
            "if !entry.selectedNoteIds.isEmpty { return entry.selectedNoteIds.compactMap { id in allNotes.first { $0.id == id }?.bodyText }.filter { !$0.isEmpty } }",
            "if let legacyId = entry.researchNoteId, let legacy = allNotes.first(where: { $0.id == legacyId }) { return legacy.bodyText.isEmpty ? [] : [legacy.bodyText] }",
            "return allNotes .filter { $0.documentId == entry.documentId && $0.volumeId == entry.volumeId } .map(\\.bodyText) .filter { !$0.isEmpty }",
            "let file = NativeCollectionSerializer.makeFile( from: collection, includeNotes: includeNotesInSharedFile, resolveNoteTexts: resolveNoteTexts)",
            "recordExport(format: selectedFormat.rawValue, documentCount: entries.filter { $0.entryKind == .document }.count)",
            // the notes' switch is off until turned on
            "@State private var includeNotesInSharedFile = false",
            // the native file serializes the source; every other format resolves, a smart collection's exports and RIS
            // through the one resolve (`runExport()`'s switch since FRUS-Explorer#2049, L35)
            "switch selectedFormat { case .fruscollection:",
            "runNativeExport() case .zoteroJSON:",
            "case .pdf, .html, .docx, .bibtex: await runRenderedExport() }",
        ], file: "CollectionExportSheet.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/NativeCollectionFormat+App.swift"), holds: [
            "for entry in entries where entry.entryKind == .prose { ProseRichText.migrateLegacyJSONIfNeeded(entry) }",
            "let data = try encode(file) let url = CollectionExportNaming.temporaryFileURL(savedName: file.name, suffix: \".\" + fileExtension)",
            "let data = try Data(contentsOf: url) let file = try decode(data) return apply(file, into: context)",
            "collection.includeColophon = values.includeColophon ?? collection.includeColophon",
            "let note = ResearchNote( documentId: noteValues.documentId, volumeId: noteValues.volumeId, bodyText: noteValues.bodyText )",
            // A document's headnote as the file carries it since L58 (FRUS-Explorer#2055), as the web's writes and reads it
            // since S32b: the summary its entry chose, where it has words, else the fallback over the document's stored
            // summaries, drafts left out; and on import a draft of the import's own, with its writer, which its entry names.
            "return headnoteForFile(volumeId: value.volumeId, documentId: value.documentId, summaryId: value.headnoteSummaryId, preferredPromptId: preferredPromptId, authorLine: collection.authorLine, in: context)",
            "!chosen.responseText.isEmpty { return FRUSCollectionFile.Headnote(summary: GeneratedSummaryExport(chosen), authorLine: authorLine) }",
            "predicate: #Predicate { $0.volumeId == vid && $0.documentId == did && !$0.isHeadnoteDraft }))) ?? []) .filter { !$0.responseText.isEmpty }",
            "return SummaryRecency.headnoteFallback(stored, preferredPromptId: preferredPromptId, promptId: { $0.promptId }, recency: { $0.recency }) .flatMap { FRUSCollectionFile.Headnote(summary: GeneratedSummaryExport($0), authorLine: authorLine) }",
            "let draftsById = Dictionary(imported.headnoteDrafts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })",
            "wasChunked: draft.wasChunked, authorship: draft.authorship ?? .aiGenerated, isHeadnoteDraft: true, writerName: draft.writerName) context.insert(summary) entry.headnoteSummaryId = summary.id } else { GeneratedSummary.duplicateHeadnoteDraft(id: value.headnoteSummaryId, to: entry, in: context) }",
            // The collection's own facts and the page's two choices, and an entry's date line and headnote default (L58).
            "collection.citationStyle = values.citationStyle collection.opening = values.opening collection.labelsJSON = values.labelsJSON collection.defaultIncludeRelatedDocuments = values.defaultIncludeRelatedDocuments ?? collection.defaultIncludeRelatedDocuments",
            "collection.documentBreak = values.documentBreak collection.pageNumbersInWord = values.pageNumbersInWord ?? collection.pageNumbersInWord",
            "entry.dateLine = value.dateLine entry.headnoteDefault = value.headnoteDefault",
            // A document's passages at Selected passages as the file carries them since L46: the highlights chosen for it,
            // else those an earlier file brought, else all of its highlights, the kit's candidates over the document's.
            "resolvePassages: { value in guard let context else { return CollectionSelectedPassages.importedPassages(inEntryText: value.text) ?? [] } return passagesForFile(of: value, in: context) })",
            "predicate: #Predicate { $0.volumeId == vid && $0.documentId == did }))) ?? []) .map(DocumentHighlightExport.init)",
        ], file: "NativeCollectionFormat+App.swift")
        let candidates = "return CollectionSelectedPassages.candidates( highlights: highlights, selectedHighlightIds: entry.selectedHighlightIds ?? [], imported: CollectionSelectedPassages.importedPassages(inEntryText: entry.text)).passages"
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/NativeCollectionFormat+App.swift"), holds: [candidates],
                                   file: "NativeCollectionFormat+App.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionFiles.swift"), holds: [
            "resolvePassages: { entry in passagesForFile(of: entry, highlights: highlights) })",
            "selectedHighlightIds: entry.selectedHighlightIds ?? [], imported: CollectionSelectedPassages.importedPassages(inEntryText: entry.text)).passages",
        ], file: "CollectionFiles.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionRichTextEditor.swift"), holds: [
            "guard let stored = entry.richText, decodedRTF(stored) == nil, let legacy = legacyNSAttributedString(fromJSON: stored), let rtf = rtfData(from: legacy) else { return }",
            "return try? JSONDecoder().decode(AttributedString.self, from: data)",
        ], file: "CollectionRichTextEditor.swift")
        let list = try CollectionParityTests.app("Collections/CollectionListView.swift")
        NoteViewParityTests.expect(list, holds: [
            // importCollection(from:)
            "let imported = try NativeCollectionSerializer.importCollection(from: url, into: modelContext)",
            "if let pid = appState.activeProjectId { imported.projectIds = [pid] }",
            "collectionToEdit = imported",
            // snapshotSmartCollection(_:): the snapshot's one sequence, since FRUS-Explorer#2058 (L44)
            "collectionToEdit = try await SmartCollectionSnapshot.createFromLinkedSearch(of: collection, appState: appState, in: modelContext)",
            "snapshotError = error.localizedDescription",
            // Create Static Snapshot is on a smart collection's row alone, after Word Cloud since #1831
            "if collection.savedSearchId != nil { Button { Task { await snapshotSmartCollection(collection) } }",
            ".fileImporter(isPresented: $isImporting, allowedContentTypes: [.fruscollection], allowsMultipleSelection: false)",
        ], file: "CollectionListView.swift")
        let snapshot = try CollectionParityTests.app("Collections/SmartCollectionSnapshot+App.swift")
        NoteViewParityTests.expect(snapshot, holds: [
            // createFromLinkedSearch(of:appState:in:), the list's, the Mac's window's and the editor's (FRUS-Explorer#2058, L44)
            "guard let searchId = smart.savedSearchId else { throw CollectionResolveError.savedSearchMissing }",
            "guard let searchService = appState.searchService else { throw CollectionResolveError.searchServiceUnavailable }",
            "guard let savedSearch = try? context.fetch(descriptor).first else { throw CollectionResolveError.savedSearchMissing }",
            "let parameters = await savedSearch.searchParameters.findingPerson(using: appState.personMentionStore)",
            "let refs = try await documentRefs(parameters: parameters, searchService: searchService, limit: resultLimit)",
            "if refs.isEmpty, appState.filtersByDeletedTag(parameters.userTagIds, in: context) { throw CollectionResolveError.savedSearchTagDeleted }",
            "let snapshot = create(from: smart, results: refs, into: context)",
            "if let pid = appState.activeProjectId, !snapshot.projectIds.contains(pid) { snapshot.projectIds.append(pid) }",
        ], file: "SmartCollectionSnapshot+App.swift")
        // The snapshot keeps the smart collection's apparatus blocks and every setting since L29 (FRUS-Explorer#2029), and
        // gives each entry's headnote draft a copy, as the web's does since S32b.
        NoteViewParityTests.expect(snapshot, holds: [
            "let entries = (smart.documentEntries ?? []).filter { !$0.isDeleted } .sorted { $0.sortOrder < $1.sortOrder } .map(CollectionEntryExport.init)",
            "let value = snapshot(of: CollectionExport(smart, entries: entries), results: results)",
            "let snapshot = Collection.newForImport(value)",
            "GeneratedSummary.duplicateHeadnoteDraft(id: entryValue.headnoteSummaryId, to: entry, in: context)",
        ], file: "SmartCollectionSnapshot+App.swift")
        // The most documents a smart collection's search finds, the kit's own limit, which the app's Search no longer shares:
        // its list goes on to 15,000 (L178).
        #expect(SmartCollectionSnapshot.resultLimit == 1_000)
        #expect(try CollectionParityTests.app("Search/SearchViewModel.swift").contains("static let searchHardLimit: Int = 15_000"))
        let resolver = try CollectionParityTests.app("Collections/CollectionContentResolver.swift")
        NoteViewParityTests.expect(resolver, holds: [
            "guard let searchId = collection.savedSearchId else { return [] } guard let searchService = appState.searchService else { throw CollectionResolveError.searchServiceUnavailable }",
            "guard let savedSearch = try? modelContext.fetch(descriptor).first else { throw CollectionResolveError.savedSearchMissing }",
            // The app finds the search's person again in the index as it stands (FRUS-Explorer#2210), as the web does below.
            "let refs = try await SmartCollectionSnapshot.documentRefs( parameters: savedSearch.searchParameters.findingPerson(using: appState.personMentionStore), searchService: searchService, limit: SmartCollectionSnapshot.resultLimit)",
            // A search left with nothing by a tag deleted since (L174), beside the rule for which tags are gone.
            "if refs.isEmpty, appState.filtersByDeletedTag(savedSearch.searchParameters.userTagIds, in: modelContext) { throw CollectionResolveError.savedSearchTagDeleted } return refs",
        ], file: "CollectionContentResolver.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Models/UserTagAdmin.swift"), holds: [
            "return Set(tagIds.compactMap(UUID.init(uuidString:))).subtracting(stored)",
            "guard !tagIds.isEmpty, let tags = try? context.fetch(FetchDescriptor<UserTag>()) else { return false } return !DeletedSearchTags.ids(in: tagIds, stored: settledTagIds(tags)).isEmpty",
        ], file: "UserTagAdmin.swift")
        let preview = try CollectionParityTests.app("Collections/CollectionPreviewView.swift")
        NoteViewParityTests.expect(preview, holds: [
            "let isSmart = collection.savedSearchId != nil var missing: Set<String> = [] if !isSmart, let dm = appState.downloadManager {",
            "let refs = try await resolver.smartRefs(for: collection) let docCount = refs.count",
            // capped at the page's cap, `nil` after Render All (FRUS-Explorer#2050, L36; the cap's rule is CollectionExportParityTests')
            "let cappedRefs = cap.map { docCount <= $0 ? refs : Array(refs.prefix($0)) } ?? refs",
            "let resolved = try await resolver.resolve( smartRefs: cappedRefs, collection: collection, allNotes: allNotes, purpose: .preview, fullRefs: refs)",
            "totalDocumentCount = docCount",
        ], file: "CollectionPreviewView.swift")
        let formats = try CollectionParityTests.app("Collections/CollectionExporter+App.swift")
        NoteViewParityTests.expect(formats, holds: [
            "case .fruscollection: return NativeCollectionSerializer.fileExtension",
            #"case .fruscollection: return String(localized: "export.format.native", defaultValue: "FRUS Collection (shareable)")"#,
            "let ordered: [ExportFormat] = [.pdf, .html, .docx, .bibtex, .zoteroJSON, .fruscollection] return smartCollection ? ordered.filter { $0 != .fruscollection } : ordered",
        ], file: "CollectionExporter+App.swift")
        let inspector = try CollectionParityTests.app("Collections/CollectionEntryInspector.swift")
        NoteViewParityTests.expect(inspector, holds: [
            // headnoteDraftPromptId, the kit's since FRUS-Explorer#1951 (held below)
            "private static let headnoteDraftPromptId = GeneratedSummaryExport.headnoteDraftPromptId",
            // currentHeadnoteSummary
            "if let sid = entry.headnoteSummaryId, let chosen = try? modelContext.fetch( FetchDescriptor<GeneratedSummary>(predicate: #Predicate { $0.id == sid })).first, !chosen.responseText.isEmpty { return chosen }",
            "predicate: #Predicate { $0.volumeId == vid && $0.documentId == did && !$0.isHeadnoteDraft }))) ?? []) .filter { !$0.responseText.isEmpty }",
            // headnoteSeedText(_:), which Edit opens on
            #"nonisolated static func headnoteSeedText(_ summary: GeneratedSummary?) -> String { summary?.plainReaderText() ?? "" }"#,
            // the headnote's write, whose format Edit's save leaves at .general: the old draft deleted, the new one named
            "static func swapHeadnoteDraft(text: String, authorship: SummaryAuthorship, format: ResponseFormat = .general,",
            "existing.isHeadnoteDraft { context.delete(existing) }",
            "entry.headnoteSummaryId = draft.id",
            // its Save is dimmed for no text
            ".disabled(headnoteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)",
            // Generate is offered only where the summarizer is, the card's buttons a view of their own since L170
            "offersDraft: aiSummarizationAvailable,",
            "if offersDraft { Button(action: draft) {",
        ], file: "CollectionEntryInspector.swift")
        // The headnote card's changes in 1.1, which the web's inspector follows since S33c: the section's own defaults,
        // followed (L44); the save by Write Your Own's rule, and its write static (L83); the draft stamped with its writer's
        // name (L43); and the chip naming whose headnote it is (L69). 1.0's lines are gone.
        NoteViewParityTests.expect(inspector, gone: [
            "let promptId = entry.summaryPromptIdOverride ?? resolvedEntryDefaults?.summaryPromptId",
            "if entry.includeHeadnote ?? rd?.headnote ?? false { headnoteCard }",
            "let trimmed = headnoteDraft.trimmingCharacters(in: .whitespacesAndNewlines)",
            "guard !trimmed.isEmpty, Self.headnoteSeedText(seed).trimmingCharacters(in: .whitespacesAndNewlines) != trimmed else { return }",
            "headnoteDraft = Self.headnoteSeedText(summary)",
            "let seedIsAIDerived = seedAuthorship == .aiGenerated || seedAuthorship == .aiEdited",
            "(seedIsAIDerived && !(seed?.responseText.isEmpty ?? true)) ? .aiEdited : .userWritten",
            "private func swapHeadnoteDraft(text: String, authorship: SummaryAuthorship, format: ResponseFormat = .general) {",
            "swapHeadnoteDraft(text: trimmed, authorship: authorship)",
            "existing.isHeadnoteDraft { modelContext.delete(existing) }",
            "responseFormat: format, authorship: authorship, isHeadnoteDraft: true)",
            "headnoteProvenanceChip(summary.map { $0.authorship ?? .aiGenerated })",
        ], file: "CollectionEntryInspector.swift")
        // The rules the server's mirror shares word for word: the save, by Write Your Own's rule (L83), nothing for no text
        // or the card's own; whose a save is; who wrote the card's text; the writer's name, the author line trimmed (L43);
        // and the chip, the kit's writer and the export's line under the headnote (L69).
        let headnoteRules = [
            "let text = draft.trimmingCharacters(in: .whitespacesAndNewlines) guard !text.isEmpty, text != seedText.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil } return HeadnoteSave(text: text, authorship: headnoteSaveAuthorship(seedAuthorship: seedAuthorship, startedBlank: startedBlank))",
            "guard !startedBlank else { return .userWritten } switch seedAuthorship { case .aiGenerated?, .aiEdited?: return .aiEdited case .userWritten?, nil: return .userWritten }",
            "guard let summary, !summary.responseText.isEmpty else { return nil }",
            "guard let name = authorLine?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil } return name",
            "let exported = CollectionHeadnoteWriter(authorship: authorship, storedName: storedName, authorLine: authorLine) switch exported { case .appleIntelligence: writer = .appleIntelligence case .person(let name?): writer = .person(name) case .personFromDraft(let name?): writer = .personFromDraft(name) case .personFromDraft(nil): writer = .unnamedFromDraft case .person(nil):",
            "writer = storedName == nil ? .yours : .unnamed } exportLine = CollectionAIAttribution.headnoteLabel(writer: exported, label: headnoteWord)",
        ]
        NoteViewParityTests.expect(inspector, holds: headnoteRules + [
            // the summary the card shows: under the entry's own prompt, else the one it follows (L44)
            "let promptId = entry.summaryPromptIdOverride ?? (CollectionOwnSettings.followed(.summaryPrompt, by: entry).value as? UUID) return SummaryRecency.headnoteFallback(stored, preferredPromptId: promptId, promptId: { $0.promptId }, recency: { $0.recency })",
            // Edit opens on the card's text and Write Your Own blank, offered where Edit's save keeps Apple Intelligence's
            // part, which the editor then says
            #"headnoteDraft = blank ? "" : Self.headnoteSeedText(summary) headnoteStartedBlank = blank"#,
            "offersBlankStart: Self.headnoteSaveAuthorship(seedAuthorship: Self.headnoteSeedAuthorship(summary), startedBlank: false) == .aiEdited,",
            "writeYourOwn: { openHeadnoteEditor(on: summary, blank: true) },",
            "if offersBlankStart { Button(action: writeYourOwn) {",
            "if Self.headnoteSaveAuthorship(seedAuthorship: Self.headnoteSeedAuthorship(summary), startedBlank: headnoteStartedBlank) == .aiEdited {",
            // the save, and the write that stamps the writer's name on all but Apple Intelligence's own draft
            "guard let save = Self.headnoteSave(draft: headnoteDraft, seedText: Self.headnoteSeedText(seed), seedAuthorship: Self.headnoteSeedAuthorship(seed), startedBlank: headnoteStartedBlank) else { return } Self.swapHeadnoteDraft(text: save.text, authorship: save.authorship, for: entry, in: modelContext)",
            "return summary.authorship ?? .aiGenerated",
            "promptId: Self.headnoteDraftPromptId, responseText: text, responseFormat: format, authorship: authorship, isHeadnoteDraft: true, writerName: authorship == .aiGenerated ? nil : Self.headnoteWriterName(authorLine: entry.collection?.authorLine))",
            // the chip, read as the export's line
            "HeadnoteWriterChip(authorship: summary.authorship ?? .aiGenerated, storedName: summary.writerName, authorLine: entry.collection?.authorLine, headnoteWord: CollectionWording(json: entry.collection?.labelsJSON).text(for: .headnote))",
            "var accessibilityLabel: String { exportLine ?? text }",
            ".foregroundStyle(chip.isAIAssisted ? FRUSTheme.headnotePurple : Color.secondary) .accessibilityLabel(chip.accessibilityLabel)",
        ], file: "CollectionEntryInspector.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionEditorView.swift"), holds: [
            // New Note…: a partial selection takes the new note
            "if let entry = sortedEntries.first(where: { $0.id == ctx.entryId }), !entry.selectedNoteIds.isEmpty { entry.selectedNoteIds.append(newNote.id) }",
            // Link to Saved Search…, and its record of the edit
            "static func savedSearch(_ id: UUID?, to collection: Collection) -> Bool { guard collection.savedSearchId != id else { return false } collection.savedSearchId = id return true }",
            "if CollectionEditorCommit.savedSearch(id, to: collection) { recordEdit() }",
            "if let projectId = appState.activeProjectId, !collection.projectIds.contains(projectId) { collection.projectIds.append(projectId) }",
            "SmartCollectionLinkButton(hasSavedSearches: !allSavedSearches.isEmpty) {",
            "let linked = allSavedSearches.first(where: { $0.id == searchId }) SmartCollectionLinkRows(savedSearchName: linked?.name, savedSearchTagIds: linked?.searchParameters.userTagIds ?? [],",
            // the line under the link, which says a search left with nothing by a deleted tag (L174)
            "guard savedSearchName != nil else { return String(localized: \"collection.editor.smart.missing.explanation\",",
            "guard DeletedSearchTags.ids(in: savedSearchTagIds, stored: appState.settledTagIds(userTags)).isEmpty else { return String(localized: \"collection.editor.smart.deletedTag\",",
        ], file: "CollectionEditorView.swift")
        // Collection settings in two steps since L44 (PLAN's S33a and S33b): the name, the steps' rows, the note, the title
        // page, Citations & wording with the page under it (L48, PLAN's S33e), and the linked saved search last; and the
        // web's sheet in that order, the step open in place under the rows, one at a time, step 1's Next: Apparatus opening
        // step 2 in its place.
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionEditorView.swift"), holds: [
            "nameSection CollectionSettingsSteps(collection: collection, host: settingsHost, presentation: .pushed) noteSection frontMatterSection CollectionCitationsRows(collection: collection, presentation: .pushed) smartCollectionSection",
        ], file: "CollectionEditorView.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionCompositionRows.swift"), holds: [
            "if presentation == .inPlace, let openStep { switch openStep { case .documents: CollectionDocumentsStep(collection: collection, host: host, presentation: .inPlace, onNext: { self.openStep = .apparatus }) case .apparatus: CollectionApparatusStep(collection: collection, host: host, presentation: .inPlace) } }",
            "openStep = openStep == step ? nil : step",
        ], file: "CollectionCompositionRows.swift")
        let settingsSheet = try CollectionParityTests.web("collections/CollectionSettings.tsx")
        let sheetStart = try #require(settingsSheet.range(of: "export function CollectionSettings("))
        let sheetBody = settingsSheet[sheetStart.upperBound...]
        let order = ["<section aria-labelledby={`${headingId}-name`}>", "<section ref={steps} aria-labelledby={`${headingId}-steps`}>",
                     "{openStep === 'documents' && (", "{openStep === 'apparatus' && <ApparatusStep editor={client} detail={detail} />}",
                     "<section aria-labelledby={`${headingId}-note`}>", "<section aria-labelledby={`${headingId}-front`}>",
                     "<CitationsRows editor={client} detail={detail} />", "<PageRows editor={client} detail={detail} />",
                     "<SmartCollectionRows editor={client} detail={detail} />"]
        #expect(sheetBody.contains("setOpenStep((open) => (open === 'documents' ? null : 'documents'))")
                && sheetBody.contains("setOpenStep((open) => (open === 'apparatus' ? null : 'apparatus'))"),
                "a step's row opens its step in place, and closes it")
        #expect(sheetBody.contains("setOpenStep('apparatus');"), "Next: Apparatus opens step 2 in step 1's place")
        let places = order.map { sheetBody.range(of: $0)?.lowerBound }
        #expect(places.allSatisfy { $0 != nil }, "CollectionSettings.tsx draws each of \(order)")
        let found = places.compactMap { $0 }
        #expect(found == found.sorted(), "CollectionSettings.tsx draws the app's sections in its order")
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionEntryRows.swift"), holds: [
            "let trimmed = bodyText.trimmingCharacters(in: .whitespacesAndNewlines) let note = ResearchNote( documentId: documentId, volumeId: volumeId, bodyText: trimmed, projectIds: activeProjectId.map { [$0] } ?? [] )",
            ".disabled(bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)",
        ], file: "CollectionEntryRows.swift")
        // The kit's sentences the server answers with.
        #expect(CollectionResolveError.savedSearchMissing.errorDescription == "The linked saved search could not be found. It may have been deleted.")
        #expect(CollectionResolveError.savedSearchTagDeleted.errorDescription
                == "The linked saved search filters by a tag that has been deleted, here or on another device, so this collection has no documents.")
        #expect(CollectionResolveError.searchServiceUnavailable.errorDescription == "Search is not ready yet. Try again in a moment.")
        #expect(NativeCollectionError.notACollectionFile.errorDescription == "This file isn’t a FRUS Explorer collection.")

        // And the server's own lines for each.
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionFiles.swift"), holds: [
            #"static let smartUnsupported = "Smart collections can’t be shared as a file yet.""#,
            "if !entry.selectedNoteIds.isEmpty { return entry.selectedNoteIds.compactMap { id in allNotes.first { UUID(uuidString: $0.id) == id }?.bodyText }.filter { !$0.isEmpty } }",
            "if let legacyId = entry.researchNoteId, let legacy = allNotes.first(where: { UUID(uuidString: $0.id) == legacyId }) { return legacy.bodyText.isEmpty ? [] : [legacy.bodyText] }",
            "return allNotes .filter { $0.documentId == entry.documentId && $0.volumeId == entry.volumeId } .map(\\.bodyText) .filter { !$0.isEmpty }",
            "let documents = collection.entries.filter { $0.entryKind == .document }.count",
            "collection.projectIds = projectId.map { [$0] } ?? []",
            "if let projectId, !made.projectIds.contains(projectId) { made.projectIds.append(projectId) }",
            // the snapshot of the smart collection with its entries, and the copies of its entries' drafts (#2029)
            "var made = SmartCollectionSnapshot.snapshot(of: smart, results: results.map { (documentId: $0.documentId, volumeId: $0.volumeId) })",
            "let copies = copyingDrafts(&made, drafts: drafts, unreadable: unreadable, at: time)",
            // the file's headnotes, as `headnoteForFile` reads them (#2055)
            "if let id = entry.headnoteSummaryId, let chosen = byId[id], !chosen.responseText.isEmpty { return FRUSCollectionFile.Headnote(summary: chosen, authorLine: authorLine) }",
            "return SummaryRecency.headnoteFallback(stored[\"\\(entry.volumeId)/\\(entry.documentId)\"] ?? [], preferredPromptId: preferredPromptId, promptId: { $0.promptId }, recency: { $0.recency }) .flatMap { FRUSCollectionFile.Headnote(summary: $0, authorLine: authorLine) }",
        ], file: "CollectionFiles.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionContent.swift"), holds: [
            "guard let served = try await provider.servedIfReady() else { throw CollectionResolveError.searchServiceUnavailable }",
            "throw CollectionResolveError.savedSearchMissing",
            "let refs = try await SearchPerson.running(saved.parameters, among: served.persons) { person in try await SmartCollectionSnapshot.documentRefs(parameters: person.parameters, searchService: search.service) }",
            "if refs.isEmpty, try await filtersByDeletedTag(saved.parameters.userTagIds, of: space, in: store) { throw CollectionResolveError.savedSearchTagDeleted } return refs",
            "let asked = Set(tagIds.compactMap(UUID.init(uuidString:))) guard !asked.isEmpty else { return false }",
            "return !asked.subtracting(held).isEmpty",
        ], file: "CollectionContent.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "if let saved, try await CollectionSmartSearch.filtersByDeletedTag(saved.parameters.userTagIds, of: space, in: store) { savedSearchTagDeleted = true }",
        ], file: "Collections.swift")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/CollectionSettings.tsx"), holds: [
            "{detail.savedSearchName === undefined ? words.smartMissingExplanation : detail.savedSearchTagDeleted ? words.smartDeletedTag : words.smartExplanation}",
        ], file: "CollectionSettings.tsx")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionExports.swift"), holds: [
            "let shown = renderAll || refs.count <= initialDocumentCap ? refs : Array(refs.prefix(initialDocumentCap))",
            "return try await resolve(collection, smartRefs: shown, fullRefs: refs,",
            "guard !collection.entries.isEmpty || collection.savedSearchId != nil else {",
        ], file: "CollectionExports.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: [
            "static let headnoteDraftPromptId = GeneratedSummaryExport.headnoteDraftPromptId",
            "if let chosen, !chosen.responseText.isEmpty { return chosen }",
            "let candidates = stored.filter { !$0.isHeadnoteDraft && !$0.responseText.isEmpty } return promptId.flatMap { pid in candidates.first { UUID(uuidString: $0.promptId) == pid } } ?? candidates.first",
            #"seed.map { SummaryDisplay.plainText($0) } ?? """#,
            "responseText: text, responseFormat: .general, wasChunked: false, projectId: nil, createdAt: time,",
        ] + headnoteRules + [
            "return summary.authorship.flatMap(SummaryAuthorship.init(rawValue:)) ?? .aiGenerated",
            "lastModified: time, authorship: authorship, isHeadnoteDraft: true, writerName: authorship == .aiGenerated ? nil : headnoteWriterName(authorLine: authorLine))",
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionEntries.swift"), holds: [
            "collection.entries[index].summaryPromptIdOverride ?? CollectionEditing.followed(.summaryPrompt, of: index, in: collection).value as? UUID",
            "guard let save = CollectionEditing.headnoteSave(draft: body.text, seedText: CollectionEditing.headnoteSeedText(seed), seedAuthorship: CollectionEditing.headnoteSeedAuthorship(seed), startedBlank: body.startedBlank ?? false) else {",
            "writer: writer(CollectionEditing.HeadnoteWriterChip(authorship: authorship, storedName: $0.writerName, authorLine: collection.authorLine, headnoteWord: headnoteWord)))",
            "let headnoteWord = CollectionWording(json: collection.labelsJSON).text(for: .headnote)",
            "headnoteEditAuthorship: CollectionEditing.headnoteSaveAuthorship(seedAuthorship: CollectionEditing.headnoteSeedAuthorship(headnote), startedBlank: false).rawValue,",
        ], file: "CollectionEntries.swift")
        #expect(try CollectionParityTests.server("Sources/FRUSLightAPI/Collections.swift")
            .contains("if let link, collection.savedSearchId != link { collection.savedSearchId = link committed = true }"))
    }

    /// The app's words S18f's screens take, each where the app's source writes it under its key and in
    /// copy.ts's block; and the browser app's mirrors, held to the app's source and the web's.
    @Test func theAppsWordsAndTheBrowsersMirrorsAreTheWebs() throws {
        let raw = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let blocks = try Dictionary(uniqueKeysWithValues: ["collections", "collectionEditor", "collectionExport", "collectionSettings",
                                                           "collectionInspector"].map {
            ($0, try NoteViewParityTests.block($0, of: raw))
        })
        let list = try CollectionParityTests.app("Collections/CollectionListView.swift")
        let sheet = try CollectionParityTests.app("Collections/CollectionExportSheet.swift")
        let formats = try CollectionParityTests.app("Collections/CollectionExporter+App.swift")
        let editor = try CollectionParityTests.app("Collections/CollectionEditorView.swift")
        let rows = try CollectionParityTests.app("Collections/CollectionCompositionRows.swift")
        let inspector = try CollectionParityTests.app("Collections/CollectionEntryInspector.swift")
        let entryRows = try CollectionParityTests.app("Collections/CollectionEntryRows.swift")
        let model = try CollectionParityTests.app("Models/Collection.swift")
        let naming = try CollectionParityTests.kit("FRUSCoreKit/Collections/CollectionEditorNaming.swift")
        let words: [(source: String, file: String, key: String, value: String, block: String, web: String)] = [
            (list, "CollectionListView", "collections.toolbar.import", "Import Collection…", "collections", "importCollection: 'Import Collection…'"),
            (list, "CollectionListView", "collections.import.error.title", "Couldn’t Import Collection", "collections",
             "importFailedTitle: 'Couldn’t Import Collection'"),
            (list, "CollectionListView", "collection.snapshot.action", "Create Static Snapshot", "collections", "snapshot: 'Create Static Snapshot'"),
            (list, "CollectionListView", "collection.snapshot.error.title", "Couldn’t Create Snapshot", "collections",
             "snapshotFailedTitle: 'Couldn’t Create Snapshot'"),
            (list, "CollectionListView", "collections.import.error.ok", "OK", "collections", "alertOK: 'OK'"),
            (formats, "CollectionExporter+App", "export.grid.native.title", ".fruscollection", "collectionExport",
             "fruscollection: { label: '.fruscollection', caption: 'Editable copy for a colleague' }"),
            (formats, "CollectionExporter+App", "export.grid.native.caption", "Editable copy for a colleague", "collectionExport",
             "fruscollection: { label: '.fruscollection', caption: 'Editable copy for a colleague' }"),
            (sheet, "CollectionExportSheet", "export.native.includeNotes", "Include my research notes", "collectionExport",
             "includeNotes: 'Include my research notes'"),
            // The file's hint, which names its headnotes since L58 (FRUS-Explorer#2055), as the web's file carries them
            // since S32b.
            (sheet, "CollectionExportSheet", "export.native.hint",
             "Shares an editable copy of this collection: its documents, settings, sections, prose and headnotes, each headnote named by who wrote it. Recipients open it in FRUS Explorer and download any volumes they don’t have. Your research notes stay private unless you include them above.",
             "collectionExport",
             "nativeHint: 'Shares an editable copy of this collection: its documents, settings, sections, prose and headnotes, each headnote named by who wrote it. Recipients open it in FRUS Explorer and download any volumes they don’t have. Your research notes stay private unless you include them above.'"),
            (rows, "CollectionCompositionRows", "composition.summaryPrompt.hint", SummariesNotStored.appsReason, "collectionSettings",
             "summaryOnlyReason: '\(SummariesNotStored.appsReason)'"),
            (editor, "CollectionEditorView", "collection.editor.smart.header", "Smart Collection", "collectionSettings", "smartHeader: 'Smart Collection'"),
            (editor, "CollectionEditorView", "collection.editor.smart.link", #"Link to Saved Search\u{2026}"#, "collectionSettings",
             "smartLink: 'Link to Saved Search…'"),
            (editor, "CollectionEditorView", "collection.editor.smart.unlink", "Unlink", "collectionSettings", "smartUnlink: 'Unlink'"),
            (editor, "CollectionEditorView", "collection.editor.smart.missing", "Saved search not found", "collectionSettings",
             "smartMissing: 'Saved search not found'"),
            (editor, "CollectionEditorView", "collection.editor.smart.missing.explanation",
             "The linked saved search could not be found. It may have been deleted. Unlink it to add to this collection by hand.", "collectionSettings",
             "smartMissingExplanation: 'The linked saved search could not be found. It may have been deleted. Unlink it to add to this collection by hand.'"),
            (editor, "CollectionEditorView", "collection.editor.smart.deletedTag",
             "This saved search filters by a tag that has been deleted, here or on another device, so this collection has no documents. Unlink it, then link another saved search or add documents by hand.",
             "collectionSettings",
             "smartDeletedTag: 'This saved search filters by a tag that has been deleted, here or on another device, so this collection has no documents. Unlink it, then link another saved search or add documents by hand.'"),
            (editor, "CollectionEditorView", "collection.editor.smart.explanation",
             "Documents are resolved from this saved search at export time. Static entries are ignored.", "collectionSettings",
             "smartExplanation: 'Documents are resolved from this saved search at export time. Static entries are ignored.'"),
            (editor, "CollectionEditorView", "collection.editor.smart.noSearches", "Save a search from the Search tab to enable smart collections.",
             "collectionSettings", "smartNoSearches: 'Save a search from the Search tab to enable smart collections.'"),
            (editor, "CollectionEditorView", "collection.editor.smart.picker.title", "Link to Saved Search", "collectionSettings",
             "smartPickerTitle: 'Link to Saved Search'"),
            (editor, "CollectionEditorView", "collection.editor.smart.picker.cancel", "Cancel", "collectionSettings", "smartPickerCancel: 'Cancel'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.keyTakeaway", #"Key takeaway \u{00B7} headnote"#,
             "collectionInspector", "headnoteKeyTakeaway: 'Key takeaway · headnote'"),
            // The chip of whose headnote it is (L69): a person's chip is their name, the app's `chip.person`, held below.
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.chip.ai", "AI draft", "collectionInspector",
             "headnoteChip: { ai: 'AI draft',"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.chip.aiEditedBy", #"AI \u{00B7} edited by \(name)"#,
             "collectionInspector", "aiEditedBy: (name: string) => `AI · edited by ${name}`,"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.chip.aiEdited", #"AI \u{00B7} edited"#, "collectionInspector",
             "aiEdited: 'AI · edited',"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.chip.user", "Yours", "collectionInspector", "user: 'Yours',"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.chip.unnamed", "Writer not named", "collectionInspector",
             "unnamed: 'Writer not named',"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.writeYourOwn", "Write Your Own", "collectionInspector",
             "headnoteWriteYourOwn: 'Write Your Own'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.editsDraft",
             "Saved as an edit of Apple Intelligence’s draft. To write your own instead, cancel and choose Write Your Own.", "collectionInspector",
             "headnoteEditsDraft: 'Saved as an edit of Apple Intelligence’s draft. To write your own instead, cancel and choose Write Your Own.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.empty",
             "No headnote yet. Edit to write a key takeaway, or generate a document summary to seed one.", "collectionInspector",
             "headnoteEmpty: 'No headnote yet. Edit to write a key takeaway, or generate a document summary to seed one.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.edit", "Edit", "collectionInspector", "headnoteEdit: 'Edit'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote.save", "Save", "collectionInspector", "headnoteSave: 'Save'"),
            (inspector, "CollectionEntryInspector", "common.cancel", "Cancel", "collectionInspector", "headnoteCancel: 'Cancel'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.note.new", #"New Note\u{2026}"#, "collectionInspector", "newNote: 'New Note…'"),
            (entryRows, "CollectionEntryRows", "collection.entry.newNote.title", "New Research Note", "collectionInspector",
             "newNoteTitle: 'New Research Note'"),
            (entryRows, "CollectionEntryRows", "collection.entry.newNote.save", "Save Note", "collectionInspector", "newNoteSave: 'Save Note'"),
            (entryRows, "CollectionEntryRows", "common.cancel", "Cancel", "collectionInspector", "newNoteCancel: 'Cancel'"),
            (model, "Collection", "collection.smart.earlier.heading",
             "Not part of the smart collection: added before it was linked to its saved search.", "collectionEditor",
             "earlierHeading: 'Not part of the smart collection: added before it was linked to its saved search.'"),
            (model, "Collection", "collection.smart.earlier.remove", "Remove These Entries", "collectionEditor",
             "earlierRemove: 'Remove These Entries'"),
            (model, "Collection", "collection.smart.earlier.remove.confirm.title", "Remove These Entries?", "collectionEditor",
             "earlierRemoveTitle: 'Remove These Entries?'"),
            (model, "Collection", "collection.smart.earlier.remove.confirm.message.one",
             "Removes the entry added before this collection was linked to its saved search.", "collectionEditor",
             "? 'Removes the entry added before this collection was linked to its saved search.'"),
            (model, "Collection", "collection.smart.earlier.emptyNote", "Empty note block", "collectionEditor", "earlierEmptyNote: 'Empty note block'"),
            (naming, "CollectionEditorNaming", "collection.inspector.section.untitled", "Untitled section", "collectionEditor",
             "untitledSection: 'Untitled section'"),
        ]
        for word in words {
            #expect(NoteViewParityTests.writes(word.source, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(blocks[word.block]?.contains(word.web) == true, "copy.ts's \(word.block) block holds \(word.web)")
        }
        // A person's chip is their name alone, which the browser app draws as the server sends it.
        #expect(NoteViewParityTests.writes(inspector, "collection.inspector.headnote.chip.person", #"\(name)"#))
        // The browser app's mirrors: the grid's order, the notes' switch off until turned on, the preview's count of
        // a smart collection's results, the Export a smart collection offers with no entry, and New Note…'s rule.
        NoteViewParityTests.expect(try CollectionParityTests.web("api/collections.ts"), holds: [
            "export const exportFormats = ['pdf', 'html', 'docx', 'bibtex', 'zoteroJSON', 'fruscollection'] as const;",
        ], file: "api/collections.ts")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/exportRules.ts"), holds: [
            "const formats = smartCollection ? exportFormats.filter((format) => format !== 'fruscollection') : exportFormats;",
        ], file: "collections/exportRules.ts")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/CollectionExportSheet.tsx"), holds: [
            "const [includeNotes, setIncludeNotes] = useState(false);",
            "const unavailable = detail.entries.length === 0 && !smart;",
        ], file: "collections/CollectionExportSheet.tsx")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/CollectionPreview.tsx"), holds: [
            "const documentCount = smart ? (results.data?.total ?? 0) : detail.documentCount;",
            "const missing = smart ? undefined : detail.volumesNotHeldLine;",
        ], file: "collections/CollectionPreview.tsx")
        // The many message, `CountCopy.phrase` with its count grouped, and the group's rules.
        #expect(model.contains(NoteViewParityTests.flattened(
            #"many: String(localized: "collection.smart.earlier.remove.confirm.message.many", defaultValue: "Removes the %@ entries added before this collection was linked to its saved search."),"#)))
        #expect(blocks["collectionEditor"]?.contains(
            ": `Removes the ${count.toLocaleString('en-US')} entries added before this collection was linked to its saved search.`") == true)
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionEditorView.swift"), holds: [
            "case .document: return documentHeader(for: entry) ?? entry.documentId case .heading: return text.isEmpty ? CollectionEditorNaming.untitledSection : text case .prose: return text.isEmpty ? SmartCollectionRule.emptyNoteBlock : text case .excerpt: return text",
            "case .document: parts = [documentHeader != nil ? entry.documentId : nil, entry.volumeId] case .excerpt: parts = [entry.documentId, entry.volumeId]",
            #"return named.isEmpty ? nil : named.joined(separator: " · ")"#,
        ], file: "CollectionEditorView.swift")
        NoteViewParityTests.expect(model, holds: ["outline.filter { leavesOut($0.entryKind, savedSearchId: savedSearchId) }"], file: "Collection.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionEntryData.swift"), holds: [
            "for entry in removed { GeneratedSummary.deleteHeadnoteDraft(for: entry, in: modelContext) modelContext.delete(entry) }",
        ], file: "CollectionEntryData.swift")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/collectionRules.ts"), holds: [
            "return collection.savedSearchId ? collection.entries.filter((entry) => entry.leftOut) : [];",
            "case 'document': return entry.header ?? entry.documentId; case 'heading': return text === '' ? copy.collectionEditor.untitledSection : text; case 'prose': return text === '' ? copy.collectionEditor.earlierEmptyNote : text; case 'excerpt': return text;",
            "entry.kind === 'document' ? [entry.header !== undefined ? entry.documentId : undefined, entry.volumeId] : entry.kind === 'excerpt' ? [entry.documentId, entry.volumeId] : [];",
            "return named.length === 0 ? undefined : named.join(' · ');",
        ], file: "collections/collectionRules.ts")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionEntries.swift"), holds: [
            "let kept = collection.entries.filter { !CollectionEditing.leavesOut($0.entryKind, savedSearchId: savedSearchId) }",
            "CollectionEditing.finishOutlineMutation(&collection.entries)",
        ], file: "CollectionEntries.swift")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/EntryInspector.tsx"), holds: [
            "if (entry.selectedNoteIds.length > 0) await change({ note: { id: noteId, included: true } });",
            "{(entry.includeHeadnote ?? data.followsHeadnote ?? false) && (",
            "projectIds: active ? [active] : [],",
            "const trimmed = text.trim();",
            // The headnote card (L83, L69): Write Your Own where the server says Edit's save would be an edit of Apple
            // Intelligence's text, the editor's line then, never after Write Your Own; Edit on the card's text and Write
            // Your Own blank, whose save says so; and the chip, read as the export's line.
            "editSavesAsAnEdit={data.headnoteEditAuthorship === 'aiEdited'}",
            "const savesAsAnEdit = editing === 'edit' && editSavesAsAnEdit;",
            "setDraft(blank ? '' : (headnote?.reading.text ?? ''));",
            "await saveHeadnote(client, collectionId, entryId, draft, editing === 'blank');",
            "{headnote.writer.exportLine ? ( <> <span aria-hidden=\"true\">{headnoteChipText(headnote.writer)}</span> <span className=\"visually-hidden\">{headnote.writer.exportLine}</span> </> ) : ( headnoteChipText(headnote.writer) )}",
        ], file: "collections/EntryInspector.tsx")
        NoteViewParityTests.expect(try CollectionParityTests.web("api/collections.ts"), holds: [
            "...(startedBlank ? { startedBlank } : {}),",
        ], file: "api/collections.ts")
    }
}

extension KitReference {
    /// The export sheet's native file, `runNativeExport()`: the kit's writer over the collection as the
    /// user's JSON export records it, each document entry's notes as the sheet's `resolveNoteTexts` gives
    /// them from the editor's notes, the last changed first, its headnote as `headnoteForFile` reads it from the
    /// summaries the export holds (L58, FRUS-Explorer#2055), its passages as `passagesForFile` reads them from the
    /// highlights the export holds (L46), and the kit's encoder.
    func nativeFile(_ id: String, includeNotes: Bool) throws -> Data {
        let collection = try collection(id)
        let notes = envelope.notes.sorted {
            ($0.lastModified ?? .distantPast, $1.id.uuidString) > ($1.lastModified ?? .distantPast, $0.id.uuidString)
        }
        let summaries = envelope.summaries
        let file = NativeCollectionSerializer.makeFile(from: collection, includeNotes: includeNotes, resolveNoteTexts: { entry in
            if !entry.selectedNoteIds.isEmpty {
                return entry.selectedNoteIds.compactMap { id in notes.first { $0.id == id }?.bodyText }.filter { !$0.isEmpty }
            }
            if let legacyId = entry.researchNoteId, let legacy = notes.first(where: { $0.id == legacyId }) {
                return legacy.bodyText.isEmpty ? [] : [legacy.bodyText]
            }
            return notes.filter { $0.documentId == entry.documentId && $0.volumeId == entry.volumeId }.map(\.bodyText).filter { !$0.isEmpty }
        }, resolveHeadnote: { entry, preferredPromptId in
            if let sid = entry.headnoteSummaryId, let chosen = summaries.first(where: { $0.id == sid }), !chosen.responseText.isEmpty {
                return FRUSCollectionFile.Headnote(summary: chosen, authorLine: collection.authorLine)
            }
            let stored = summaries.filter {
                $0.volumeId == entry.volumeId && $0.documentId == entry.documentId && $0.isHeadnoteDraft != true && !$0.responseText.isEmpty
            }
            return SummaryRecency.headnoteFallback(stored, preferredPromptId: preferredPromptId, promptId: { $0.promptId },
                                                   recency: { $0.recency })
                .flatMap { FRUSCollectionFile.Headnote(summary: $0, authorLine: collection.authorLine) }
        }, resolvePassages: { entry in
            // `passagesForFile(of:in:)`, over the highlights the export holds (L46).
            let highlights = envelope.highlights.filter { $0.volumeId == entry.volumeId && $0.documentId == entry.documentId }
            return CollectionSelectedPassages.candidates(
                highlights: highlights, selectedHighlightIds: entry.selectedHighlightIds ?? [],
                imported: CollectionSelectedPassages.importedPassages(inEntryText: entry.text)).passages
        })
        return try NativeCollectionSerializer.encode(file)
    }
}
