// A collection's `.fruscollection` file both ways, a smart collection, its link to a saved search and its
// snapshot, Summary only's refusal and the headnote card, through the API (PLAN's S18f): the file is the
// kit's of the collection's source, its prose RTF, its notes only when they are included, refused for a
// smart collection in the app's words; a file the web wrote imports as the app's Import Collection… makes
// it, and its export again is the same file; a smart collection resolves its saved search for the
// preview, each export and the preview's count, and a snapshot freezes its results; Summary only names the
// documents with no summary stored, with the app's reason; and the card writes the researcher's headnote,
// AI · edited over the model's, a draft of the entry's own in place of the last. That the file and a smart
// collection's exports are the kit's to the byte is FRUSParityTests' CollectionFileParityTests.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSRichText
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionFileTests {
    static let volume = CollectionTests.volume
    static let base = CollectionTests.base

    static func native(_ browser: Browser, _ id: String, includeNotes: Bool? = nil) async throws -> TestResponse {
        try await browser.send(.post, "\(base)/\(id)/export", try CollectionTests.json(["format": "fruscollection", "includeNotes": includeNotes]))
    }

    static func file(_ response: TestResponse, sourceLocation: SourceLocation = #_sourceLocation) throws -> FRUSCollectionFile {
        #expect(response.status == .ok, "\(String(buffer: response.body))", sourceLocation: sourceLocation)
        return try NativeCollectionSerializer.decode(Data(buffer: response.body))
    }

    static func importing(_ browser: Browser, _ body: Data) async throws -> TestResponse {
        try await browser.send(.post, "\(base)/import", String(decoding: body, as: UTF8.self))
    }

    static func note(_ browser: Browser, _ documentId: String, _ text: String) async throws -> Note {
        let response = try await browser.send(.post, "/api/v1/me/volumes/\(volume)/documents/\(documentId)/notes", try CollectionTests.json([
            "bodyText": text, "runs": nil, "userTagIds": [], "projectIds": [], "selectedSummaryIds": [],
        ]))
        #expect(response.status == .created, "\(String(buffer: response.body))")
        return try decode(Note.self, response)
    }

    /// The file a collection writes, as the app's sheet writes it: the kit's, at format 2 for a collection
    /// using its features, its entries in order with their levels, a note block's RTF as the codec wrote
    /// it and a pre-RTF blob healed to the codec's RTF of its text; no notes unless they are included,
    /// then each document entry's as the sheet resolves them; named as the app names it, kept in the
    /// history with its document entries; refused for a smart collection in the app's words.
    @Test func theFileIsTheKitsOfTheCollectionsSource() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            let heading = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            _ = try await owner.send(.patch, "\(path)/entries/\(heading.entryIds[0])", #"{"text": "Letters"}"#)
            let letters = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            let prose = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "prose"}"#)
            _ = try await owner.send(.patch, "\(path)/entries/\(prose.entryIds[0])", try CollectionTests.json([
                "text": "Read together.", "runs": [["text": "Read ", "bold": false, "italic": false, "underline": false, "colorHex": nil, "linkURL": nil],
                                                   ["text": "together.", "bold": true, "italic": false, "underline": false, "colorHex": nil, "linkURL": nil]],
            ]))
            _ = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "bibliography"}"#)
            _ = try await Self.note(owner, "d1", "Read beside the second letter.")
            let other = try await Self.note(owner, "d2", "Left out.")
            _ = try await Self.note(owner, "d2", "Chosen alone.")
            let excluded = try await owner.send(.patch, "\(path)/entries/\(letters.entryIds[1])",
                                                try CollectionTests.json(["note": ["id": other.id, "included": false]]))
            #expect(excluded.status == .ok, "\(String(buffer: excluded.body))")

            let plain = try await Self.native(owner, berlin.id)
            #expect(plain.headers[.contentType] == "application/json; charset=utf-8")
            #expect(plain.headers[.contentDisposition] == #"attachment; filename="Berlin.fruscollection"; filename*=UTF-8''Berlin.fruscollection"#)
            let file = try Self.file(plain)
            #expect(file.format == "fruscollection" && file.formatVersion == 2 && file.minimumReaderVersion == 1, "a bibliography is a v2 feature")
            #expect(file.name == "Berlin" && file.entries.map(\.kind) == ["heading", "document", "document", "prose", "generated"])
            #expect(file.entries.map(\.documentId) == [nil, "d1", "d2", nil, nil] && file.entries[0].text == "Letters")
            #expect(file.entries.allSatisfy { $0.notes == nil }, "no notes unless they are included")
            let rtf = try #require(file.entries[3].richText)
            let reading = try #require(RTFReader.read([UInt8](rtf)))
            #expect(reading.text == "Read together." && reading.runs.last?.bold == true && file.entries[3].text == "Read together.")

            // With the notes: d1's every note, d2's the selection, the note left out of it not among them.
            let shared = try Self.file(try await Self.native(owner, berlin.id, includeNotes: true))
            #expect(shared.entries[1].notes == ["Read beside the second letter."])
            #expect(shared.entries[2].notes == ["Chosen alone."])

            // A pre-RTF blob, July 2026's `AttributedString` JSON, healed to RTF of its own text; any other JSON kept.
            try fixture.rows.run("UPDATE collection_entries SET rich_text = ? WHERE upper(id) = ?",
                                 [.blob(Array(#"["Read ",{"a":1},"from the blob.",{}]"#.utf8)), .text(prose.entryIds[0])])
            let healed = try Self.file(try await Self.native(owner, berlin.id))
            #expect(RTFReader.read([UInt8](try #require(healed.entries[3].richText)))?.text == "Read from the blob.")
            try fixture.rows.run("UPDATE collection_entries SET rich_text = ? WHERE upper(id) = ?",
                                 [.blob(Array(#"{"text": "no runs"}"#.utf8)), .text(prose.entryIds[0])])
            #expect(try Self.file(try await Self.native(owner, berlin.id)).entries[3].richText == Data(#"{"text": "no runs"}"#.utf8))

            let history = try decode(HistoryPage.self, try await owner.get("/api/v1/me/history"))
            #expect(history.exports.map(\.format) == ["fruscollection", "fruscollection", "fruscollection", "fruscollection"])
            #expect(history.exports.map(\.documentCount) == [2, 2, 2, 2] && history.exports.first?.formatName == "FRUS Collection (shareable)")

            let notes = try await owner.send(.post, "\(path)/export", #"{"format": "html", "includeNotes": true}"#)
            #expect(notes.status == .badRequest && problemCode(notes) == "INVALID_FIELD")
            try fixture.rows.run("UPDATE collections SET saved_search_id = '\(CollectionTests.stranger)' WHERE upper(id) = '\(berlin.id)'")
            let smart = try await Self.native(owner, berlin.id)
            #expect(smart.status == .conflict && problemCode(smart) == "SMART_COLLECTION_NOT_SHAREABLE")
            #expect(try decode(APIProblem.Body.self, smart).detail == "Smart collections can’t be shared as a file yet.")
            let empty = try await CollectionTests.made(owner, "Empty")
            #expect(problemCode(try await Self.native(owner, empty.id)) == "COLLECTION_EMPTY")
        }
    }

    /// A file the web wrote imports as the app's Import Collection… makes it: a new collection under new
    /// ids, in the project worked in, each entry as the file has it, the notes it carries made on their
    /// documents, with no project, and taken by their entries, where the search finds them at once; its
    /// export again is the same file. A file that is no collection, or needs a newer reader, is refused in
    /// the kit's words, and a text no field keeps in the editor's.
    @Test func aFileImportsAsTheAppsImportCollectionMakesIt() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            let heading = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            _ = try await owner.send(.patch, "\(path)/entries/\(heading.entryIds[0])", #"{"text": "Letters"}"#)
            let letters = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            _ = try await owner.send(.patch, "\(path)/entries/\(letters.entryIds[0])", #"{"includeHeadnote": true, "titleOverride": "The first"}"#)
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"subtitle": "A reader", "includeColophon": true}"#)
            _ = try await Self.note(owner, "d1", "Zanzibar, the first word.")
            let exported = Data(buffer: try await Self.native(owner, berlin.id, includeNotes: true).body)

            let project = try decode(Project.self, try await owner.send(.post, "/api/v1/me/projects", #"{"name": "Berlin crisis"}"#))
            let response = try await Self.importing(owner, exported)
            #expect(response.status == .created, "\(String(buffer: response.body))")
            let imported = try decode(CollectionDetail.self, response)
            #expect(response.headers[.location] == "/api/v1/me/collections/\(imported.id)")
            #expect(imported.id != berlin.id && imported.name == "Berlin" && imported.subtitle == "A reader" && imported.includeColophon)
            #expect(imported.projectIds == [project.id] && imported.createdAt == UserStoreDate.text(UserDataFixture.now))
            #expect(CollectionTests.outline(imported) == ["heading:Letters@1", "document:d1@1", "document:d2@1"])
            #expect(Set(imported.entries.map(\.id)).isDisjoint(with: letters.entryIds + heading.entryIds))
            #expect(imported.entries[1].titleOverride == "The first" && imported.entries[1].includeHeadnote == true)
            let brought = try #require(imported.entries[1].selectedNoteIds.first)
            #expect(imported.entries[1].selectedNoteIds == [brought] && imported.entries[2].selectedNoteIds.isEmpty)
            let note = try #require(try fixture.store.notes(for: "owner").first { $0.id == brought })
            #expect(note.bodyText == "Zanzibar, the first word." && note.projectIds.isEmpty && note.documentId == "d1")
            #expect(try fixture.rows.userSearchMatches("zanzibar") == ["d1"], "the import's note is searched at once")

            let again = Data(buffer: try await Self.native(owner, imported.id, includeNotes: true).body)
            #expect(again == exported, "the export of the imported file is the file")

            for (body, code) in [("not json", "NOT_A_COLLECTION_FILE"), (#"{"format": "frusnotes", "formatVersion": 1}"#, "NOT_A_COLLECTION_FILE"),
                                 (#"{"format": "fruscollection", "formatVersion": 3, "name": "N", "composition": {}, "entries": []}"#,
                                  "NOT_A_COLLECTION_FILE")] {
                let refused = try await Self.importing(owner, Data(body.utf8))
                #expect(refused.status == .unprocessableContent && problemCode(refused) == code, "\(body)")
                #expect(try decode(APIProblem.Body.self, refused).detail == "This file isn’t a FRUS Explorer collection.")
            }
            var newer = try NativeCollectionSerializer.decode(exported)
            newer.formatVersion = 3
            newer.minimumReaderVersion = 3
            let tooNew = try await Self.importing(owner, try NativeCollectionSerializer.encode(newer))
            #expect(tooNew.status == .unprocessableContent && problemCode(tooNew) == "COLLECTION_FILE_TOO_NEW")
            #expect(try decode(APIProblem.Body.self, tooNew).detail
                == "This collection was made with a newer version of FRUS Explorer (format 3). Ask the person who runs this server to update it.")
            var nul = try NativeCollectionSerializer.decode(exported)
            nul.entries[0].text = "Let\u{0}ters"
            let refusedText = try await Self.importing(owner, try NativeCollectionSerializer.encode(nul))
            #expect(refusedText.status == .badRequest && problemCode(refusedText) == "INVALID_FIELD")
            var climbing = try NativeCollectionSerializer.decode(exported)
            climbing.entries[1].documentId = "../d1"
            let refusedId = try await Self.importing(owner, try NativeCollectionSerializer.encode(climbing))
            #expect(refusedId.status == .badRequest && problemCode(refusedId) == "INVALID_FIELD")
            var many = try NativeCollectionSerializer.decode(exported)
            many.entries = Array(repeating: FRUSCollectionFile.Entry(kind: "heading", text: "A"), count: CollectionFileRoutes.entryLimit + 1)
            let tooMany = try await Self.importing(owner, try NativeCollectionSerializer.encode(many))
            #expect(tooMany.status == .unprocessableContent && problemCode(tooMany) == "COLLECTION_FILE_TOO_LARGE")
            let plainText = try await owner.send(.post, "\(Self.base)/import", "{}", contentType: "text/plain")
            #expect(plainText.status == .unsupportedMediaType)
            #expect(try decode(CollectionList.self, try await owner.get(Self.base)).total == 2, "a refused file makes nothing")
        }
    }

    /// A collection file made from the reader's highlights carries a document's passages at Selected passages as their
    /// text (L46, `passagesForFile`), since its highlights do not travel: those chosen for it, else all of them, none for a
    /// document with none, and nothing at another depth. An import keeps them on the entry as the kit keeps them, where
    /// they print, under the document's heading and dateline with *Left out of this collection.* where its text is left
    /// out, until a highlight of the reader's is chosen; they stay kept after, and print again once that highlight is
    /// unchecked too (FRUS-Explorer#2217). The kit's other four blocks, which S33b prints, are kept where the file places
    /// them. `CollectionFileParityTests` holds the file to the kit's byte for byte, and `CollectionExportParityTests` each
    /// export of passages.
    @Test func aFileCarriesADocumentsPassagesAndAnImportPrintsThem() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        let (_, flat) = try await HighlightTests.page(fixture)
        let first = "Allow me to congratulate you on the occasion of your election"
        let second = "the eyes of many people are fixed on the United States and the Soviet Union"
        let (start1, end1) = try HighlightTests.offsets(of: first, in: flat)
        let (start2, end2) = try HighlightTests.offsets(of: second, in: flat)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let version = try await HighlightTests.pageVersion(owner)
            let green = try decode(Highlight.self, try await owner.send(.post, HighlightTests.d1, HighlightTests.body(start1, end1, "green", version)))
            _ = try decode(Highlight.self, try await owner.send(.post, HighlightTests.d1, HighlightTests.body(start2, end2, "blue", version)))
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            let added = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            _ = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "bibliography"}"#)
            #expect(try Self.file(try await Self.native(owner, berlin.id)).entries.allSatisfy { $0.passages == nil }, "none at Full")

            // At Selected passages, the collection's depth: d1's chosen highlight, the second, and nothing for d2, which has none.
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"defaultBodyDepth": "selectedPassages"}"#)
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(added.entryIds[0])",
                                                 #"{"highlight": {"id": "\#(green.id)", "included": false}}"#)
            var file = try Self.file(try await Self.native(owner, berlin.id))
            #expect(file.entries.map(\.kind) == ["document", "document", "generated"])
            let carried = try #require(file.entries[0].passages)
            #expect(carried == [.init(text: second, start: start2, end: end2, renderingVersion: version, colorTag: "blue")])
            #expect(file.entries[1].passages == nil, "a document with no highlight carries none")

            for type in ["documentsCited", "noteOnTheText"] {
                var block = file.entries[2]
                block.generatedBlockType = type
                file.entries.append(block)
            }
            let response = try await Self.importing(owner, try NativeCollectionSerializer.encode(file))
            #expect(response.status == .created, "\(String(buffer: response.body))")
            var imported = try decode(CollectionDetail.self, response)
            let kinds = imported.entries.map { $0.generatedBlockType ?? $0.kind }
            #expect(kinds == ["document", "document", "bibliography", "documentsCited", "noteOnTheText"])
            let letter = imported.entries[0].id
            #expect(imported.entries[0].selectedHighlightIds.isEmpty, "the reader's choice does not travel")
            #expect(try fixture.rows.column("SELECT text FROM collection_entries WHERE upper(id) = upper(?)", [.text(letter)])
                        == [CollectionSelectedPassages.entryText(keeping: carried)].compactMap { $0 }, "kept as the kit keeps them")
            #expect(imported.entries.map(\.passages?.chip) == ["1 passage", "No passages", nil, nil, nil])

            // The file's passages print, and the reader's highlights are not chosen while they do.
            let importedPath = "\(Self.base)/\(imported.id)"
            var inspector = try decode(EntryInspector.self, try await owner.get("\(importedPath)/entries/\(letter)/inspector"))
            #expect(inspector.passages?.fromFile.map(\.text) == [second] && inspector.passages?.fromFile.map(\.colorTag) == ["blue"])
            #expect(inspector.passages?.fromFilePrints == true && inspector.highlights.allSatisfy { !$0.included })
            #expect(inspector.passages?.sentence == "1 passage prints, under the document’s heading and dateline.")
            func section(_ page: String, _ document: String) -> Substring? {
                guard let start = page.range(of: "<section id=\"doc-\(Self.volume)-\(document)\""),
                      let end = page.range(of: "</section>", range: start.upperBound..<page.endIndex) else { return nil }
                return page[start.lowerBound..<end.upperBound]
            }
            var page = String(buffer: try await owner.get("\(importedPath)/preview").body)
            var printed = try #require(section(page, "d1"))
            #expect(printed.contains("Message From Chairman") && printed.contains("November 9"), "its heading and dateline")
            #expect(printed.contains("the eyes of many people are fixed") && !printed.contains("Allow me to congratulate you"))
            #expect(printed.contains("Left out of this collection."))
            let headingOnly = try #require(section(page, "d2"))
            #expect(headingOnly.contains("Message From President-elect Kennedy") && !headingOnly.contains("I am most appreciative"),
                    "a document with no passage prints its heading only: \(headingOnly)")
            #expect(page.contains("generated-bibliography") && page.contains("generated-documentsCited") && page.contains("generated-noteOnTheText"))
            #expect(page.contains("stand where its text is left out"), "the Note on the Text says what the collection gives")

            // A highlight of the reader's, chosen, prints in their place, and the file's are kept.
            imported = try await CollectionTests.detail(owner, .patch, "\(importedPath)/entries/\(letter)",
                                                        #"{"highlight": {"id": "\#(green.id)", "included": true}}"#)
            #expect(imported.entries[0].selectedHighlightIds == [green.id] && imported.entries[0].passages?.chip == "1 passage")
            inspector = try decode(EntryInspector.self, try await owner.get("\(importedPath)/entries/\(letter)/inspector"))
            #expect(inspector.passages?.fromFilePrints == false && inspector.passages?.fromFile.map(\.text) == [second])
            page = String(buffer: try await owner.get("\(importedPath)/preview").body)
            printed = try #require(section(page, "d1"))
            #expect(printed.contains("Allow me to congratulate you") && !printed.contains("the eyes of many people are fixed"))
            let exported = String(buffer: try await CollectionExportTests.export(owner, imported.id, "html").body)
            #expect(section(exported, "d1")?.contains("Allow me to congratulate you") == true, "and so in an export")

            // Unchecking that highlight, the last chosen, leaves the selection empty, and the file's passages print again, as
            // their line says they do (FRUS-Explorer#2217).
            imported = try await CollectionTests.detail(owner, .patch, "\(importedPath)/entries/\(letter)",
                                                        #"{"highlight": {"id": "\#(green.id)", "included": false}}"#)
            #expect(imported.entries[0].selectedHighlightIds.isEmpty && imported.entries[0].passages?.chip == "1 passage")
            func printsTheFilesAgain(_ what: String) async throws {
                let inspector = try decode(EntryInspector.self, try await owner.get("\(importedPath)/entries/\(letter)/inspector"))
                #expect(inspector.passages?.fromFilePrints == true && inspector.passages?.fromFile.map(\.text) == [second], "\(what)")
                #expect(inspector.highlights.allSatisfy { !$0.included }, "\(what)")
                #expect(inspector.passages?.sentence == "1 passage prints, under the document’s heading and dateline.", "\(what)")
                let page = String(buffer: try await owner.get("\(importedPath)/preview").body)
                let printed = try #require(section(page, "d1"), "\(what)")
                #expect(printed.contains("the eyes of many people are fixed") && !printed.contains("Allow me to congratulate you"), "\(what)")
            }
            try await printsTheFilesAgain("unchecked")
            // And so does an entry that keeps the none-chosen mark, which unchecking the last stored until then.
            try fixture.rows.run("UPDATE collection_entries SET selected_highlight_ids = ? WHERE upper(id) = upper(?)",
                                 [.text(#"["\#(CollectionSelectedPassages.noneChosen.uuidString)"]"#), .text(letter)])
            try await printsTheFilesAgain("the mark")
        }
    }

    /// A smart collection, linked to a saved search from Collection settings, takes its saved search's
    /// results: in the preview, capped, with no volume named as missing; counted for its bar; in each
    /// export, whose history counts them; and a snapshot freezes them as a collection of their documents,
    /// with the smart one's apparatus blocks and settings since FRUS-Explorer#2029, filed under the project worked in,
    /// leaving the smart one as it is. The export sheet's sentences count the results, for each format but the collection
    /// file. A link names a search the user holds, Unlink takes it away, and a search gone is the kit's sentence.
    @Test func aSmartCollectionResolvesItsSavedSearch() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume], indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let search = try await SearchSetTests.saved(owner, "Treaties", "keywords=treaties")
            let treaties = try await CollectionTests.made(owner, "Treaties")
            let path = "\(Self.base)/\(treaties.id)"
            _ = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "bibliography"}"#)
            let stranger = try await owner.send(.patch, path, try CollectionTests.json(["savedSearchId": SearchSetTests.stranger]))
            #expect(stranger.status == .badRequest && problemCode(stranger) == "INVALID_FIELD")
            let linked = try await CollectionTests.detail(owner, .patch, path, try CollectionTests.json(["savedSearchId": search.id.lowercased()]))
            #expect(linked.savedSearchId == search.id && linked.savedSearchName == "Treaties" && !linked.takesHandAddedEntries)
            #expect(linked.volumesNotHeld.isEmpty && linked.volumesNotHeldLine == nil && linked.documentCount == 0)
            // Its documents are its results, so Summary only is had where the user has any summary stored.
            #expect(!linked.summariesAvailable && !linked.bodyDepths.contains("summaryOnly"))
            let none = try await owner.send(.patch, path, #"{"defaultBodyDepth": "summaryOnly"}"#)
            let noneDetail = try decode(APIProblem.Body.self, none).detail
            #expect(problemCode(none) == "DEPTH_NOT_OFFERED" && noneDetail.contains("you have no summary stored"), "\(noneDetail)")
            try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000009", documentId: "d2", responseText: "A summary of d2.")
            #expect(try await CollectionTests.detail(owner, .get, path).bodyDepths == ["full", "summaryOnly", "index", "selectedPassages"])

            let results = try decode(CollectionExportRoutes.Results.self, try await owner.get("\(path)/results"))
            #expect(results.total == 2 && Set(results.items.map(\.documentId)) == ["d1", "d2"])
            let preview = String(buffer: try await owner.get("\(path)/preview").body)
            #expect(CollectionExportTests.count("<section id=\"doc-", in: preview) == 2 && preview.contains("generated-bibliography"))
            #expect(!preview.contains("citation only"))
            let html = try await CollectionExportTests.export(owner, treaties.id, "html")
            #expect(html.status == .ok && CollectionExportTests.count("<section id=\"doc-", in: String(buffer: html.body)) == 2)
            let ris = String(buffer: try await CollectionExportTests.export(owner, treaties.id, "zoteroJSON").body)
            #expect(CollectionExportTests.count("TY  - ", in: ris) == 2)
            #expect(try decode(HistoryPage.self, try await owner.get("/api/v1/me/history")).exports.map(\.documentCount) == [2, 2])
            let said = try decode(CollectionExportRoutes.Sentences.self, try await owner.get("\(path)/export-sentences")).formats
            #expect(said.map(\.format) == ["pdf", "html", "docx", "bibtex", "zoteroJSON"])
            #expect(said.map(\.sentence) == ["The full text of 2 documents.", "The full text of 2 documents.", "The full text of 2 documents.",
                                             "A citation for each of 2 documents.", "A citation for each of 2 documents."])
            #expect(said.allSatisfy { $0.lacks == nil })

            let project = try decode(Project.self, try await owner.send(.post, "/api/v1/me/projects", #"{"name": "Berlin crisis"}"#))
            let response = try await owner.send(.post, "\(path)/snapshot")
            #expect(response.status == .created, "\(String(buffer: response.body))")
            let snapshot = try decode(CollectionDetail.self, response)
            #expect(snapshot.name == "Treaties (Snapshot)" && snapshot.savedSearchId == nil && snapshot.takesHandAddedEntries)
            #expect(CollectionTests.outline(snapshot) == ["document:d1@0", "document:d2@0", "generated:bibliography@0"],
                    "the results, then the smart one's back matter")
            #expect(snapshot.entries.map(\.sortOrder) == [0, 1, 2] && snapshot.projectIds == [project.id])
            #expect(try await CollectionTests.detail(owner, .get, path).savedSearchId == search.id, "the smart one is as it was")
            for route in ["snapshot", "results"] {
                let notSmart = route == "snapshot" ? try await owner.send(.post, "\(Self.base)/\(snapshot.id)/snapshot")
                    : try await owner.get("\(Self.base)/\(snapshot.id)/results")
                #expect(notSmart.status == .conflict && problemCode(notSmart) == "COLLECTION_NOT_SMART", "\(route)")
            }

            _ = try await owner.send(.delete, "/api/v1/me/saved-searches/\(search.id)")
            #expect(try await CollectionTests.detail(owner, .get, path).savedSearchName == nil)
            let gone = try await CollectionExportTests.export(owner, treaties.id, "html")
            #expect(gone.status == .conflict && problemCode(gone) == "SAVED_SEARCH_MISSING")
            #expect(try decode(APIProblem.Body.self, gone).detail == "The linked saved search could not be found. It may have been deleted.")
            #expect(String(buffer: try await owner.get("\(path)/preview").body).contains("The linked saved search could not be found."))
            let unlinked = try await CollectionTests.detail(owner, .patch, path, #"{"savedSearchId": null}"#)
            #expect(unlinked.savedSearchId == nil && unlinked.takesHandAddedEntries && unlinked.projectIds == [project.id])
        }
    }

    /// A saved search that filters by a tag deleted since finds nothing (L174, FRUS-Explorer#2283): the collection's view says
    /// it, and its preview, results, sentences, exports and snapshot are refused in the kit's sentence. A search with a tag
    /// the user has is neither, whatever it finds, and one that is gone altogether is the missing search's.
    @Test func aSmartCollectionSaysThatATagOfItsSearchWasDeleted() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume], indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let tag = try await WordCloudRouteTests.tag(owner, "Vienna", on: [(Self.volume, "d1")])
            let search = try await SearchSetTests.saved(owner, "Vienna treaties", "keywords=treaties&userTagIds=\(tag)")
            let treaties = try await CollectionTests.made(owner, "Treaties")
            let path = "\(Self.base)/\(treaties.id)"
            let linked = try await CollectionTests.detail(owner, .patch, path, try CollectionTests.json(["savedSearchId": search.id]))
            #expect(linked.savedSearchName == "Vienna treaties" && linked.savedSearchTagDeleted == nil)
            let results = try decode(CollectionExportRoutes.Results.self, try await owner.get("\(path)/results"))
            #expect(results.items.map(\.documentId) == ["d1"], "the tagged document alone")

            // With no document tagged the search finds none, and says no tag was deleted.
            _ = try await owner.send(.put, "/api/v1/me/volumes/\(Self.volume)/documents/d1/tags", #"{"tagIds": []}"#)
            #expect(try decode(CollectionExportRoutes.Results.self, try await owner.get("\(path)/results")).total == 0)
            #expect(try await CollectionTests.detail(owner, .get, path).savedSearchTagDeleted == nil)

            _ = try await owner.send(.delete, "/api/v1/me/tags/\(tag)")
            let detail = try await CollectionTests.detail(owner, .get, path)
            #expect(detail.savedSearchName == "Vienna treaties" && detail.savedSearchTagDeleted == true)
            let sentence = "The linked saved search filters by a tag that has been deleted, here or on another device, so this collection has no documents."
            let answers = try await [("results", owner.get("\(path)/results")), ("sentences", owner.get("\(path)/export-sentences")),
                                     ("export", CollectionExportTests.export(owner, treaties.id, "html")),
                                     ("snapshot", owner.send(.post, "\(path)/snapshot"))]
            for (what, answer) in answers {
                #expect(answer.status == .conflict && problemCode(answer) == "SAVED_SEARCH_TAG_DELETED", "\(what): \(String(buffer: answer.body))")
                #expect(try decode(APIProblem.Body.self, answer).detail == sentence, "\(what)")
            }
            #expect(String(buffer: try await owner.get("\(path)/preview").body).contains("filters by a tag that has been deleted"))
            #expect(try decode(CollectionList.self, try await owner.get(Self.base)).total == 1, "no snapshot is made")

            _ = try await owner.send(.delete, "/api/v1/me/saved-searches/\(search.id)")
            let missing = try await CollectionTests.detail(owner, .get, path)
            #expect(missing.savedSearchName == nil && missing.savedSearchTagDeleted == nil)
            #expect(problemCode(try await owner.get("\(path)/results")) == "SAVED_SEARCH_MISSING")
        }
    }

    /// Remove These Entries takes a smart collection's entries from before its link, with their headnote
    /// drafts, keeping its apparatus, the outline renumbered; nothing for a collection with no link.
    @Test func removeTheseEntriesTakesWhatTheLinkLeavesOut() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume], indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let search = try await SearchSetTests.saved(owner, "Treaties", "keywords=treaties")
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            _ = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            let letters = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1"]))
            _ = try await owner.send(.patch, "\(path)/entries/\(letters.entryIds[0])", #"{"includeHeadnote": true}"#)
            _ = try await CollectionTests.detail(owner, .put, "\(path)/entries/\(letters.entryIds[0])/headnote", #"{"text": "Mine."}"#)
            _ = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "bibliography"}"#)
            let unlinked = try await CollectionTests.detail(owner, .post, "\(path)/entries-from-before-link/remove")
            #expect(unlinked.entries.count == 3, "a collection with no link keeps them all")
            let linked = try await CollectionTests.detail(owner, .patch, path, try CollectionTests.json(["savedSearchId": search.id]))
            #expect(linked.entries.map(\.leftOut) == [true, true, false])
            let removed = try await CollectionTests.detail(owner, .post, "\(path)/entries-from-before-link/remove")
            #expect(removed.entries.map(\.kind) == ["generated"] && removed.entries.map(\.sortOrder) == [0])
            #expect(try fixture.rows.column("SELECT id FROM summaries WHERE is_headnote_draft = 1").isEmpty, "the entry's draft went with it")
        }
    }

    /// A file brought back into the account it came from takes a copy of each headnote draft its entries
    /// name, the web's own, so that the headnote it shares with its source is not lost by a save or a delete
    /// of either. Since L58 the kit's file carries a headnote as its text and names no draft
    /// (FRUS-Explorer#2055), as the web's does since S32b, so the file here is one from before L58, which
    /// names it.
    @Test func anImportCopiesTheHeadnoteDraftsItsEntriesName() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            let letters = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1"]))
            _ = try await owner.send(.patch, "\(path)/entries/\(letters.entryIds[0])", #"{"includeHeadnote": true}"#)
            let written = try await CollectionTests.detail(owner, .put, "\(path)/entries/\(letters.entryIds[0])/headnote", #"{"text": "Mine."}"#)
            let original = try #require(written.entries[0].headnoteSummaryId)
            var exported = try NativeCollectionSerializer.decode(Data(buffer: try await Self.native(owner, berlin.id).body))
            #expect(exported.entries[0].headnoteSummaryId == nil && exported.entries[0].headnote?.text == "Mine.",
                    "the web's file carries the headnote as its text, and names no draft")
            // A file from before L58 names the draft, and carries no text.
            exported.entries[0].headnote = nil
            exported.entries[0].headnoteSummaryId = UUID(uuidString: original)
            let file = try NativeCollectionSerializer.encode(exported)
            let imported = try decode(CollectionDetail.self, try await Self.importing(owner, file))
            let copy = try #require(imported.entries[0].headnoteSummaryId)
            #expect(copy != original)
            #expect(try fixture.rows.column("SELECT response_text || ' ' || authorship FROM summaries WHERE is_headnote_draft = 1")
                == ["Mine. userWritten", "Mine. userWritten"])
            _ = try await CollectionTests.detail(owner, .put, "\(Self.base)/\(imported.id)/entries/\(imported.entries[0].id)/headnote", #"{"text": "Theirs."}"#)
            _ = try await owner.send(.delete, "\(Self.base)/\(imported.id)")
            #expect(try fixture.rows.column("SELECT upper(id) FROM summaries WHERE is_headnote_draft = 1") == [original], "the source's headnote stays")
        }
    }

    /// A file carries a document's headnote as its text since L58 (FRUS-Explorer#2055), as the web's does since S32b: the
    /// one the export prints, the entry's own draft, or else the document's newest summary, each with its authorship
    /// and, for a person's, its writer, the collection's author line where the draft was stamped with none. It carries
    /// the collection's own facts, a document's date line and a section's headnote default too, which the store keeps
    /// since S32b's migration 10, written here as an import writes them, since no screen sets them before S33a.
    /// Imported, each headnote is a draft of the import's own with its text, its authorship and its writer, which its
    /// entry names, and the facts are stored as the file has them; and the import's file is the file again.
    @Test func aFilesHeadnotesAndFactsTravelBothWays() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"authorLine": "A. Historian"}"#)
            let heading = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            _ = try await owner.send(.patch, "\(path)/entries/\(heading.entryIds[0])", #"{"text": "Letters"}"#)
            let letters = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            for entry in letters.entryIds {
                _ = try await owner.send(.patch, "\(path)/entries/\(entry)", #"{"includeHeadnote": true}"#)
            }
            _ = try await CollectionTests.detail(owner, .put, "\(path)/entries/\(letters.entryIds[0])/headnote", #"{"text": "Mine."}"#)
            try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000009", documentId: "d2", responseText: "A summary of d2.")
            try fixture.rows.run("""
                UPDATE collections SET citation_style = 'turabian', opening = 'volumeHeading', labels_json = ?,
                    default_include_related_documents = 1, document_break = 'runOn', page_numbers_in_word = 1
                    WHERE upper(id) = upper(?)
                """, [.text(#"{"contents":"Documents"}"#), .text(berlin.id)])
            try fixture.rows.run("UPDATE collection_entries SET date_line = 'Washington, June 4, 1961' WHERE upper(id) = upper(?)",
                                 [.text(letters.entryIds[0])])
            try fixture.rows.run("UPDATE collection_entries SET headnote_default = 1 WHERE upper(id) = upper(?)", [.text(heading.entryIds[0])])

            let exported = Data(buffer: try await Self.native(owner, berlin.id).body)
            let file = try NativeCollectionSerializer.decode(exported)
            #expect(file.citationStyle == "turabian" && file.opening == "volumeHeading" && file.labels == ["contents": "Documents"])
            #expect(file.includeRelatedDocuments == true && file.documentBreak == "runOn" && file.pageNumbersInWord == true)
            #expect(file.entries.map(\.kind) == ["heading", "document", "document"] && file.entries[0].headnoteDefault == true)
            let mine = try #require(file.entries[1].headnote)
            #expect(file.entries[1].dateLine == "Washington, June 4, 1961" && file.entries[1].headnoteSummaryId == nil)
            #expect(mine.text == "Mine." && mine.authorship == "userWritten" && mine.writerName == "A. Historian")
            let summary = try #require(file.entries[2].headnote)
            #expect(summary.text == "A summary of d2." && summary.authorship == "aiGenerated" && summary.writerName == nil)

            let imported = try decode(CollectionDetail.self, try await Self.importing(owner, exported))
            let named = try imported.entries.dropFirst().map { try #require($0.headnoteSummaryId) }
            let drafts = try named.map { id in
                try fixture.rows.firstRow("SELECT response_text, authorship, coalesce(writer_name, '-'), is_headnote_draft FROM summaries WHERE upper(id) = ?",
                                          [id.uppercased()])
            }
            #expect(drafts == [["Mine.", "userWritten", "A. Historian", "1"], ["A summary of d2.", "aiGenerated", "-", "1"]], "\(drafts)")
            #expect(try fixture.rows.firstRow("""
                SELECT citation_style, opening, default_include_related_documents, document_break, page_numbers_in_word
                    FROM collections WHERE upper(id) = ?
                """, [imported.id.uppercased()]) == ["turabian", "volumeHeading", "1", "runOn", "1"])
            #expect(try fixture.rows.column("SELECT coalesce(date_line, '-') || ' ' || coalesce(headnote_default, '-') FROM collection_entries WHERE upper(collection_id) = ? ORDER BY sort_order",
                                            [.text(imported.id.uppercased())]) == ["- 1", "Washington, June 4, 1961 -", "- -"])
            let again = Data(buffer: try await Self.native(owner, imported.id).body)
            #expect(again == exported, "the import's file is the file")
        }
    }

    /// A summary the store cannot read fails a collection's file, as the store's damage, only where a headnote the file
    /// carries would read it: the draft an entry chose, or a summary of a document whose headnote falls back to its
    /// summaries. Elsewhere in the store, or on a document whose headnote is off, the file is as it was before S32b.
    @Test func aSummaryTheStoreCannotReadFailsAFileOnlyWhereAHeadnoteReadsIt() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            let letters = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            _ = try await owner.send(.patch, "\(path)/entries/\(letters.entryIds[0])", #"{"includeHeadnote": true}"#)
            _ = try await CollectionTests.detail(owner, .put, "\(path)/entries/\(letters.entryIds[0])/headnote", #"{"text": "Mine."}"#)
            // A summary of d3, which the collection does not hold, and one of d2, whose headnote is off.
            try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000011", documentId: "d3", responseFormat: "not a format")
            try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000012", documentId: "d2", responseFormat: "not a format")
            #expect(try Self.file(try await Self.native(owner, berlin.id)).entries.map { $0.headnote?.text } == ["Mine.", nil])

            // d2's headnote on, which falls back to its summaries, the damaged one among them.
            try fixture.rows.run("UPDATE collection_entries SET include_headnote = 1 WHERE upper(id) = upper(?)", [.text(letters.entryIds[1])])
            let fallback = try problem(try await Self.native(owner, berlin.id), .internalServerError)
            #expect(fallback.code == "STORE_DAMAGED" && fallback.detail.hasPrefix(
                "The collection's summaries could not be read: the row 5A000000-0000-4000-8000-000000000012 of summaries holds a response_format"))

            // d2's off again, and the draft d1 chose damaged.
            try fixture.rows.run("UPDATE collection_entries SET include_headnote = 0 WHERE upper(id) = upper(?)", [.text(letters.entryIds[1])])
            #expect(try Self.file(try await Self.native(owner, berlin.id)).entries.map { $0.headnote?.text } == ["Mine.", nil])
            try fixture.rows.run("UPDATE summaries SET response_format = 'not a format' WHERE is_headnote_draft = 1")
            let chosen = try problem(try await Self.native(owner, berlin.id), .internalServerError)
            #expect(chosen.code == "STORE_DAMAGED" && chosen.detail.hasPrefix("The collection's summaries could not be read: the row "))
        }
    }

    /// While no index is served a smart collection has no search to run, the kit's sentence, 503.
    @Test func aSmartCollectionWaitsForAnIndex() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let treaties = try await CollectionTests.made(owner, "Treaties")
            try fixture.rows.run("UPDATE collections SET saved_search_id = '\(CollectionTests.stranger)' WHERE upper(id) = '\(treaties.id)'")
            for response in [try await CollectionExportTests.export(owner, treaties.id, "html"),
                             try await owner.send(.post, "\(Self.base)/\(treaties.id)/snapshot")] {
                #expect(response.status == .serviceUnavailable && problemCode(response) == "SEARCH_NOT_READY")
                #expect(try decode(APIProblem.Body.self, response).detail == "Search is not ready yet. Try again in a moment.")
            }
        }
    }

    /// Summary only, refused where a document has no summary stored: an export names the documents with
    /// none, with the app's reason; a document's own Summary only is offered only where it has one; and
    /// the inspector says so.
    @Test func summaryOnlyIsRefusedWithTheAppsReason() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        let prompt = "AA000000-0000-4000-8000-000000000001"
        try fixture.rows.addPrompt(prompt, name: "Brief")
        try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000001", promptId: prompt, responseText: "Kennedy writes to Khrushchev.")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let brief = try await CollectionTests.made(owner, "Brief")
            let path = "\(Self.base)/\(brief.id)"
            let both = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2", "d3", "d4", "d5"]))
            let refused = try await owner.send(.patch, "\(path)/entries/\(both.entryIds[1])", #"{"bodyDepthOverride": "summaryOnly"}"#)
            #expect(refused.status == .conflict && problemCode(refused) == "DEPTH_NOT_OFFERED")
            #expect(try decode(APIProblem.Body.self, refused).detail
                == "Summary only shows this document's summary, and it has none stored. \(SummariesNotStored.appsReason)")
            let offered = try await owner.send(.patch, "\(path)/entries/\(both.entryIds[0])", #"{"bodyDepthOverride": "summaryOnly"}"#)
            #expect(offered.status == .ok, "d1 has one")
            let first = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(both.entryIds[0])/inspector"))
            let second = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(both.entryIds[1])/inspector"))
            #expect(first.summaryOnlyOffered == true && second.summaryOnlyOffered == false)

            _ = try await CollectionTests.detail(owner, .patch, path, #"{"defaultBodyDepth": "summaryOnly", "summaryPromptId": "\#(prompt)"}"#)
            let missing = try await CollectionExportTests.export(owner, brief.id, "docx")
            #expect(missing.status == .conflict && problemCode(missing) == "SUMMARY_NOT_STORED")
            let detail = try decode(APIProblem.Body.self, missing).detail
            #expect(detail.hasPrefix("“") && detail.hasSuffix(",” and 1 other document have no summary stored for this prompt. \(SummariesNotStored.appsReason)"),
                    "\(detail)")
            #expect(SummariesNotStored.appsReason
                == "Summaries are generated on demand for documents that don’t already have one for this prompt. Requires Apple Intelligence.")
        }
    }

    /// The headnote card shows the summary the headnote takes, with whose it is (L69): its chip's writer, named by
    /// the name its draft was stamped with, else the collection's author line as it reads now, and the line an
    /// export prints under it. Save writes the researcher's text as a draft of the entry's own in place of the one it
    /// named, stamped with the author line, trimmed (L43): AI · edited over the model's, by Edit, and theirs over
    /// nothing, over their own, or from a blank start, by Write Your Own (L83); nothing for no text or the text the
    /// card shows; and the preview shows it.
    @Test func theHeadnoteCardWritesTheResearchersOwn() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000001", responseText: "The model's takeaway.")
        try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000002", documentId: "d3", promptId: CollectionEditing.headnoteDraftPromptId.uuidString,
                                    responseText: "An imported headnote.", authorship: "userWritten", isHeadnoteDraft: true)
        // As an import stamps a headnote whose file names nobody.
        try fixture.rows.run("UPDATE summaries SET writer_name = '' WHERE upper(id) = '5A000000-0000-4000-8000-000000000002'")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            let made = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2", "d3"]))
            for entry in made.entryIds {
                _ = try await owner.send(.patch, "\(path)/entries/\(entry)", #"{"includeHeadnote": true}"#)
            }
            try fixture.rows.run("UPDATE collection_entries SET headnote_summary_id = '5A000000-0000-4000-8000-000000000002' WHERE upper(id) = ?",
                                 [.text(made.entryIds[2])])
            func inspected(_ entry: String) async throws -> EntryInspector {
                try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(entry)/inspector"))
            }
            func card(_ entry: String) async throws -> EntryInspector.Headnote? { try await inspected(entry).headnote }
            func save(_ entry: String, _ text: String, startedBlank: Bool? = nil) async throws -> CollectionDetail {
                try await CollectionTests.detail(owner, .put, "\(path)/entries/\(entry)/headnote",
                                                 try CollectionTests.json(["text": text, "startedBlank": startedBlank]))
            }
            func drafts() throws -> [String] {
                try fixture.rows.column("""
                    SELECT response_text || ' ' || authorship || ' [' || coalesce(writer_name, '-') || ']'
                    FROM summaries WHERE is_headnote_draft = 1 ORDER BY response_text
                    """)
            }
            let ai = EntryInspector.Writer(kind: "appleIntelligence", exportLine: "Headnote by Apple Intelligence (on-device)")
            #expect(try await card(made.entryIds[0]) == .init(summaryId: "5A000000-0000-4000-8000-000000000001", text: "The model's takeaway.",
                                                               reading: Self.plain("The model's takeaway."), authorship: "aiGenerated",
                                                               isDraft: false, writer: ai))
            #expect(try await inspected(made.entryIds[0]).headnoteEditAuthorship == "aiEdited", "Edit would save an edit of the model's")
            #expect(try await card(made.entryIds[1]) == nil)
            #expect(try await inspected(made.entryIds[1]).headnoteEditAuthorship == "userWritten")
            let imported = try await card(made.entryIds[2])
            #expect(imported?.authorship == "userWritten" && imported?.writer == .init(kind: "unnamed"),
                    "an imported headnote whose file named nobody, which no line names")

            let edited = try await save(made.entryIds[0], "  The model's takeaway, edited.  ")
            let draftId = try #require(edited.entries[0].headnoteSummaryId)
            #expect(try await card(made.entryIds[0]) == .init(summaryId: draftId, text: "The model's takeaway, edited.",
                                                               reading: Self.plain("The model's takeaway, edited."), authorship: "aiEdited",
                                                               isDraft: true,
                                                               writer: .init(kind: "unnamedFromDraft",
                                                                             exportLine: "Headnote drafted by Apple Intelligence and edited")))
            #expect(try drafts() == ["An imported headnote. userWritten []", "The model's takeaway, edited. aiEdited [-]"],
                    "no author line stamps no name")
            // A draft stamped with no name is named by the author line as it reads now.
            _ = try await owner.send(.patch, path, #"{"authorLine": "  Ana Ruiz "}"#)
            #expect(try await card(made.entryIds[0])?.writer
                    == .init(kind: "personFromDraft", name: "Ana Ruiz", exportLine: "Headnote by Ana Ruiz, from a draft by Apple Intelligence"))
            let again = try await save(made.entryIds[0], "Edited again.")
            #expect(try drafts() == ["An imported headnote. userWritten []", "Edited again. aiEdited [Ana Ruiz]"],
                    "the draft it named is gone, and the new one is stamped with the author line, trimmed")
            let named = again.entries[0].headnoteSummaryId
            #expect(named != draftId)
            #expect(try await save(made.entryIds[0], "Edited again. ").entries[0].headnoteSummaryId == named, "the summary's own text saves nothing")
            #expect(try await save(made.entryIds[0], "   ").entries[0].headnoteSummaryId == named, "nor does no text")
            #expect(try await save(made.entryIds[0], "Edited again.", startedBlank: true).entries[0].headnoteSummaryId == named,
                    "nor the card's text written again from a blank start")
            #expect(try drafts().count == 2)
            // The stamp stays the name it was written by.
            _ = try await owner.send(.patch, path, #"{"authorLine": "Ana Ruiz and Li Wei"}"#)
            #expect(try await card(made.entryIds[0])?.writer.name == "Ana Ruiz")

            _ = try await save(made.entryIds[1], "Mine alone.")
            #expect(try await card(made.entryIds[1])?.writer == .init(kind: "person", name: "Ana Ruiz and Li Wei",
                                                                         exportLine: "Headnote by Ana Ruiz and Li Wei"))
            #expect(try await inspected(made.entryIds[1]).headnoteEditAuthorship == "userWritten", "Write Your Own is not offered over one's own")
            _ = try await save(made.entryIds[2], "Mine over mine.")
            #expect(try await card(made.entryIds[2])?.authorship == "userWritten")
            // Write Your Own over the model's edited draft writes the compiler's own.
            _ = try await save(made.entryIds[0], "My own takeaway.", startedBlank: true)
            #expect(try await card(made.entryIds[0])?.authorship == "userWritten")
            #expect(try drafts() == ["Mine alone. userWritten [Ana Ruiz and Li Wei]", "Mine over mine. userWritten [Ana Ruiz and Li Wei]",
                                     "My own takeaway. userWritten [Ana Ruiz and Li Wei]"])
            #expect(try fixture.rows.column("SELECT response_text FROM summaries WHERE is_headnote_draft = 0") == ["The model's takeaway."],
                    "a document's own summary stays")
            #expect(String(buffer: try await owner.get("\(path)/preview").body).contains("Mine alone."))

            let heading = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            let refused = try await owner.send(.put, "\(path)/entries/\(heading.entryIds[0])/headnote", #"{"text": "No."}"#)
            #expect(refused.status == .conflict && problemCode(refused) == "NOT_A_DOCUMENT")
            let wrongType = try await owner.send(.put, "\(path)/entries/\(made.entryIds[0])/headnote", #"{"text": "No.", "startedBlank": "yes"}"#)
            #expect(wrongType.status == .badRequest)
        }
    }

    /// A plain summary's reading: its text as stored, on one line as in paragraphs.
    static func plain(_ text: String) -> SummaryReading { SummaryReading(fields: nil, text: text, line: text) }

    /// A structured summary in the card, and in the AI summary row, shows its fields, and Edit opens on them as
    /// *Label: text* paragraphs (`headnoteSeedText(_:)`, FRUS-Explorer#1824): Save with them as they were saves
    /// nothing, as the seed's own text does; edited, a draft of the plain text, AI · edited, which shows as written.
    @Test func aStructuredHeadnoteIsEditedAsItsFields() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        let structured = #"{"structured":{"schema":{"fields":[{"description":"Who","name":"KeyParticipants"},{"description":"What","name":"Summary"}]}}}"#
        try fixture.rows.addSummary("5B000000-0000-4000-8000-000000000001", responseText: #"{"Summary": "A meeting.", "KeyParticipants": "Rusk"}"#,
                                    responseFormat: structured)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            let entry = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1"])).entryIds[0]
            _ = try await owner.send(.patch, "\(path)/entries/\(entry)", #"{"includeHeadnote": true}"#)
            func inspected() async throws -> EntryInspector {
                try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(entry)/inspector"))
            }
            func save(_ text: String) async throws -> CollectionDetail {
                try await CollectionTests.detail(owner, .put, "\(path)/entries/\(entry)/headnote", try CollectionTests.json(["text": text]))
            }
            let seed = "Key Participants: Rusk\n\nSummary: A meeting."
            let shown = SummaryReading(fields: [.init(label: "Key Participants", text: "Rusk"), .init(label: "Summary", text: "A meeting.")],
                                       text: seed, line: "Key Participants: Rusk Summary: A meeting.")
            #expect(try await inspected().headnote?.reading == shown)
            #expect(try await inspected().summary?.reading == shown, "the AI summary row too")
            #expect(try await save("  \(seed)\n").entries[0].headnoteSummaryId == nil, "the seed as Edit showed it saves nothing")
            let draftId = try #require(try await save(seed + " Edited.").entries[0].headnoteSummaryId)
            #expect(try await inspected().headnote == .init(summaryId: draftId, text: seed + " Edited.", reading: Self.plain(seed + " Edited."),
                                                            authorship: "aiEdited", isDraft: true,
                                                            writer: .init(kind: "unnamedFromDraft",
                                                                          exportLine: "Headnote drafted by Apple Intelligence and edited")))
            #expect(try fixture.rows.column("SELECT response_format FROM summaries WHERE is_headnote_draft = 1") == [#"{"general":{}}"#])
        }
    }
}
