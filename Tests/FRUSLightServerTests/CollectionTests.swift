// Collections and their editor through the API (PLAN's S18d): a collection is made, listed, changed
// and deleted as the app's editor and Collections list do; its sections nest three deep by the kit's
// outline, moved, indented, outdented and deleted as the editors do; documents, note blocks, apparatus
// and frozen excerpts are added as the app adds them; step 1's templates are the kit's six, each writing its
// seven settings and nothing else, with the line that says what changed and its Undo, and Summaries offered
// only where a summary is stored (PLAN's S33a); Sort by Date orders by the index's days; the inspector
// shows and writes what the app's does; a rename is the list's Rename alert; a duplicate is the app's
// copy; the Research rail lists the collections holding a document; and each user's collections are
// theirs alone.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSRichText
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionTests {
    static let volume = UserHalfSearchTests.volume
    static let base = "/api/v1/me/collections"
    static let stranger = "C0110000-0000-4000-8000-0000000000FF"

    static func json(_ object: [String: Any?]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object.mapValues { $0 ?? NSNull() }), as: UTF8.self)
    }

    static func made(_ browser: Browser, _ name: String) async throws -> CollectionDetail {
        let response = try await browser.send(.post, base, try json(["name": name]))
        #expect(response.status == .created, "\(String(buffer: response.body))")
        return try decode(CollectionDetail.self, response)
    }

    static func detail(_ browser: Browser, _ method: HTTPRequest.Method, _ path: String, _ body: String? = nil,
                       sourceLocation: SourceLocation = #_sourceLocation) async throws -> CollectionDetail {
        let response = try await browser.send(method, path, body ?? (method == .post ? "{}" : nil))
        #expect(response.status == .ok, "\(String(buffer: response.body))", sourceLocation: sourceLocation)
        return try decode(CollectionDetail.self, response)
    }

    static func edit(_ browser: Browser, _ path: String, _ body: String,
                     sourceLocation: SourceLocation = #_sourceLocation) async throws -> CollectionEdit {
        let response = try await browser.send(.post, path, body)
        #expect(response.status == .ok, "\(String(buffer: response.body))", sourceLocation: sourceLocation)
        return try decode(CollectionEdit.self, response)
    }

    /// Sort by Date in `scope`, and the collection it leaves; what its answer says is `CollectionDateSortTests`'.
    static func sorted(_ browser: Browser, _ path: String, _ scope: String) async throws -> CollectionDetail {
        let response = try await browser.send(.post, "\(path)/sort", try json(["scope": scope]))
        #expect(response.status == .ok, "\(String(buffer: response.body))")
        return try decode(CollectionDateSortEdit.self, response).collection
    }

    static func documents(_ ids: [String], volume: String = volume) throws -> String {
        try json(["documents": ids.map { ["volumeId": volume, "documentId": $0] }])
    }

    /// Each entry as `kind:text-or-document@depth`, the outline at a glance.
    static func outline(_ detail: CollectionDetail) -> [String] {
        detail.entries.map { "\($0.kind):\($0.kind == "document" || $0.kind == "excerpt" ? $0.documentId : $0.text ?? $0.generatedBlockType ?? "")@\($0.depth)" }
    }

    static func entryId(_ detail: CollectionDetail, _ text: String) throws -> String {
        try #require(detail.entries.first { $0.text == text || $0.documentId == text }).id
    }

    /// New Collection names it, trimmed and never empty, in the project the user works in, the volume's heading
    /// leading, in the style chosen in Settings ▸ Display (L43, decisions 159 and 160); the list
    /// reads the most recently changed first; each field commits as the editor's does, a text trimmed
    /// and none when empty, an edit of the editor's own fields filing the collection under the project
    /// worked in; the footnote switches write the flags and the legacy style that best fits them; and
    /// the Collections list's delete takes the collection.
    @Test func aCollectionIsMadeListedChangedAndDeletedAsTheAppDoes() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let empty = try await owner.send(.post, Self.base, #"{"name": "  "}"#)
            #expect(empty.status == .badRequest && problemCode(empty) == "INVALID_FIELD")
            let berlin = try await Self.made(owner, "  Berlin\n")
            #expect(berlin.name == "Berlin" && berlin.listName == "Berlin" && berlin.projectIds.isEmpty, "Global Context")
            #expect(berlin.entries.isEmpty && berlin.documentCount == 0 && berlin.takesHandAddedEntries)
            #expect(berlin.defaultBodyDepth == "full" && berlin.includeFootnotes && !berlin.includeSourceNote && berlin.includeNotes)
            #expect(berlin.tocStyle == "citation" && !berlin.applyHighlights && !berlin.includeWordCloud && !berlin.defaultIncludeHeadnote)
            #expect(berlin.createdAt == UserStoreDate.text(UserDataFixture.now) && berlin.lastModified == berlin.createdAt)
            #expect(!berlin.summariesAvailable && berlin.bodyDepths == ["full", "index", "selectedPassages"], "Selected passages since S33d")
            #expect(berlin.presets.map(\.id) == ["fullTextAsPrinted", "fullTextWithAnnotations", "citationsWithNotes", "citationsWithSourceNotes",
                                                 "fullTextWithEverything"], "Summaries only with summaries")
            #expect(berlin.opening == "volumeHeading" && !berlin.defaultIncludeRelatedDocuments && berlin.citationStyle == "historyAtState",
                    "a new collection's opening and Display's style, History at State while none is chosen")
            #expect(berlin.wording.map(\.label) == CollectionWording.Label.allCases.map(\.rawValue) && berlin.wording.count == 13)
            #expect(berlin.wording.map(\.appWord) == CollectionWording.Label.allCases.map(\.appWord) && berlin.wording.allSatisfy { $0.ownWord == nil })

            // In the project the user works in, from creation and from an edit of its own fields.
            let project = try decode(Project.self, try await owner.send(.post, "/api/v1/me/projects", #"{"name": "Cold War"}"#))
            #expect(try await owner.send(.patch, "/api/v1/me/preferences", #"{"citationStyle": "turabian"}"#).status == .ok)
            let cuba = try await Self.made(owner, "Cuba")
            #expect(cuba.projectIds == [project.id])
            #expect(cuba.opening == "volumeHeading" && cuba.citationStyle == "turabian", "the style chosen in Settings ▸ Display")
            #expect(try fixture.rows.firstRow("SELECT opening, citation_style FROM collections WHERE name = 'Cuba'") == ["volumeHeading", "turabian"])
            let berlinStored = try await Self.detail(owner, .get, "\(Self.base)/\(berlin.id)")
            #expect(berlinStored.citationStyle == "historyAtState", "a collection keeps the style it was made in")
            let list = try decode(CollectionList.self, try await owner.get(Self.base))
            #expect(list.items.map(\.name) == ["Berlin", "Cuba"], "a tie in the store's order")
            let noted = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id.lowercased())",
                                              #"{"note": "  The wall  ", "subtitle": "", "authorLine": " J. Doe "}"#)
            #expect(noted.note == "The wall" && noted.subtitle == nil && noted.authorLine == "J. Doe")
            #expect(noted.projectIds == [project.id], "recordEdit() files it under the project worked in")
            let unnamed = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"name": "   "}"#)
            #expect(unnamed.name == "" && unnamed.listName == "Untitled Collection")
            let renamed = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"name": "Berlin 1961"}"#)
            #expect(renamed.name == "Berlin 1961")

            // The composition, as its controls write it, and nothing filed by it.
            try fixture.rows.run("UPDATE collections SET project_ids = '[]' WHERE name = 'Berlin 1961'")
            let composed = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", """
                {"defaultBodyDepth": "index", "includeFootnotes": false, "includeSourceNote": true, "tocStyle": "headerAndDateline",
                 "applyHighlights": true, "includeNotes": false, "includeWordCloud": true, "defaultIncludeHeadnote": true}
                """)
            #expect(composed.defaultBodyDepth == "index" && !composed.includeFootnotes && composed.includeSourceNote)
            #expect(composed.tocStyle == "headerAndDateline" && composed.applyHighlights && !composed.includeNotes)
            #expect(composed.includeWordCloud && composed.defaultIncludeHeadnote && composed.projectIds.isEmpty)
            #expect(try fixture.rows.column("SELECT footnote_style FROM collections WHERE name = 'Berlin 1961'") == ["sourceNoteOnly"],
                    "the legacy style that best fits the flags")
            let both = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"includeFootnotes": true}"#)
            #expect(both.includeFootnotes && both.includeSourceNote)
            #expect(try fixture.rows.column("SELECT footnote_style FROM collections WHERE name = 'Berlin 1961'") == ["all"])

            // Step 1's Opening and See also, and Citations & wording's style and labels (L43), as migration 10 stores them.
            let cited = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", """
                {"opening": "citation", "defaultIncludeRelatedDocuments": true, "citationStyle": "chicago",
                 "wording": {"contents": "  Documents printed ", "seeAlso": "Compare"}}
                """)
            #expect(cited.opening == "citation" && cited.defaultIncludeRelatedDocuments && cited.citationStyle == "chicago")
            #expect(cited.projectIds.isEmpty, "the composition's fields, which file nothing")
            #expect(cited.wording.compactMap { label in label.ownWord.map { "\(label.label): \($0)" } } == ["contents: Documents printed", "seeAlso: Compare"])
            let row = "SELECT opening, default_include_related_documents, citation_style, coalesce(labels_json, '-') FROM collections WHERE name = 'Berlin 1961'"
            #expect(try fixture.rows.firstRow(row) == ["citation", "1", "chicago", #"{"contents":"Documents printed","seeAlso":"Compare"}"#])
            // A label's own word cleared, or set to the app's, prints the app's again; with none left, there is no map.
            let reworded = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"wording": {"contents": "", "seeAlso": "See also:"}}"#)
            #expect(reworded.wording.allSatisfy { $0.ownWord == nil })
            _ = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)",
                                      #"{"opening": "volumeHeading", "defaultIncludeRelatedDocuments": false, "citationStyle": "historyAtState"}"#)
            #expect(try fixture.rows.firstRow(row) == ["volumeHeading", "0", "historyAtState", "-"])

            // The page's two choices (L48, S33e), as migration 10 stores them: no break, each format's own, until one is
            // made, and no page numbers in Word, the column's false, as the app's model starts.
            #expect(cited.documentBreak == nil && !cited.pageNumbersInWord)
            let paged = "SELECT coalesce(document_break, '-'), page_numbers_in_word FROM collections WHERE name = 'Berlin 1961'"
            #expect(try fixture.rows.firstRow(paged) == ["-", "0"])
            let runOn = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"documentBreak": "runOn", "pageNumbersInWord": true}"#)
            #expect(runOn.documentBreak == "runOn" && runOn.pageNumbersInWord && runOn.projectIds.isEmpty, "the composition's fields, which file nothing")
            #expect(try fixture.rows.firstRow(paged) == ["runOn", "1"])
            let newPage = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"documentBreak": "newPage"}"#)
            #expect(newPage.documentBreak == "newPage" && newPage.pageNumbersInWord, "a field the request leaves out is kept")
            let unbroken = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"documentBreak": null, "pageNumbersInWord": false}"#)
            #expect(unbroken.documentBreak == nil && !unbroken.pageNumbersInWord)
            #expect(try fixture.rows.firstRow(paged) == ["-", "0"])
            // A break the kit does not know, as a later app might write one, reads as none, as the kit's export reads it.
            try fixture.rows.run("UPDATE collections SET document_break = 'oddPage' WHERE name = 'Berlin 1961'")
            #expect(try await Self.detail(owner, .get, "\(Self.base)/\(berlin.id)").documentBreak == nil)
            try fixture.rows.run("UPDATE collections SET document_break = NULL WHERE name = 'Berlin 1961'")

            // The front matter's switches commit, and the introduction keeps its formatting as RTF.
            let flagged = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)",
                                                #"{"includeColophon": true, "includeMethodAppendix": true}"#)
            #expect(flagged.includeColophon && flagged.includeMethodAppendix && !flagged.includeProjectProvenance)
            let introduced = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", """
                {"introductionText": "Read this first.", "introductionRuns": [{"text": "Read this ", "bold": false, "italic": false, "underline": false}, {"text": "first", "bold": true, "italic": false, "underline": false}, {"text": ".", "bold": false, "italic": false, "underline": false}]}
                """)
            #expect(introduced.introductionText == "Read this first." && introduced.introductionRuns?.count == 3)
            #expect(introduced.introductionRuns?[1] == RichTextRun(text: "first", bold: true))
            let blank = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"introductionText": "  ", "introductionRuns": null}"#)
            #expect(blank.introductionText == nil && blank.introductionRuns == nil, "an introduction of spaces is none")

            // Selected passages, the kit's fourth depth, taken at every scope since S33d (FRUS-Explorer#2069).
            let passages = try await Self.detail(owner, .patch, "\(Self.base)/\(berlin.id)", #"{"defaultBodyDepth": "selectedPassages"}"#)
            #expect(passages.defaultBodyDepth == "selectedPassages" && passages.bodyDepthsWithoutText == ["summaryOnly", "index"])
            #expect(try fixture.rows.column("SELECT default_body_depth FROM collections WHERE name = 'Berlin 1961'") == ["selectedPassages"])

            // Refusals.
            for (body, code) in [(#"{"defaultBodyDepth": "most"}"#, "INVALID_FIELD"), (#"{"tocStyle": "list"}"#, "INVALID_FIELD"),
                                 (#"{"summaryPromptId": "\#(Self.stranger)"}"#, "INVALID_FIELD"), (#"{"colour": "red"}"#, "UNKNOWN_FIELD"),
                                 (#"{"introductionText": "Runs?"}"#, "INVALID_FIELD"),
                                 // A collection never sets the author's title as its opening, which the app's picker does not offer.
                                 (#"{"opening": "title"}"#, "INVALID_FIELD"), (#"{"citationStyle": "mla"}"#, "INVALID_FIELD"),
                                 (#"{"wording": {"preface": "Foreword"}}"#, "INVALID_FIELD"), (#"{"wording": {"contents": 5}}"#, "INVALID_FIELD"),
                                 (#"{"defaultIncludeRelatedDocuments": null}"#, "INVALID_FIELD"),
                                 (#"{"documentBreak": "oddPage"}"#, "INVALID_FIELD"), (#"{"documentBreak": true}"#, "INVALID_FIELD"),
                                 (#"{"pageNumbersInWord": null}"#, "INVALID_FIELD"), (#"{"pageNumbersInWord": "yes"}"#, "INVALID_FIELD"),
                                 (#"{"paperSize": "a4"}"#, "UNKNOWN_FIELD")] {
                let refused = try await owner.send(.patch, "\(Self.base)/\(berlin.id)", body)
                #expect(refused.status == .badRequest && problemCode(refused) == code, "\(body)")
            }
            let missing = try await owner.get("\(Self.base)/\(Self.stranger)")
            #expect(missing.status == .notFound && problemCode(missing) == "COLLECTION_NOT_FOUND")

            // Delete.
            #expect(try await owner.send(.delete, "\(Self.base)/\(cuba.id)").status == .noContent)
            #expect(try await owner.get("\(Self.base)/\(cuba.id)").status == .notFound)
            #expect(try decode(CollectionList.self, try await owner.get(Self.base)).items.map(\.id) == [berlin.id])
        }
    }

    /// Sections nest three deep by the kit's outline: a heading indents one level below the heading
    /// before it, at most to level 3, and outdents to 1; a heading moves with its section, and never
    /// into it; Delete Heading Only leaves its contents and lifts its sub-headings; Delete Section takes
    /// the heading and its section; and every change renumbers the entries in their order.
    @Test func sectionsNestThreeDeepAndMoveAsTheEditorMovesThem() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Outline")
            let path = "\(Self.base)/\(made.id)"
            var detail = made
            // Add Section Heading and Add Note Block: an empty block at the end, renumbered.
            for kind in ["heading", "heading", "prose", "heading"] {
                let added = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "\#(kind)"}"#)
                #expect(added.entryIds.count == 1)
                detail = added.collection
            }
            #expect(detail.entries.map(\.text) == ["", "", "", ""] && detail.entries.map(\.sortOrder) == [0, 1, 2, 3])
            for (index, title) in ["Europe", "Berlin", "", "Asia"].enumerated() where !title.isEmpty {
                detail = try await Self.detail(owner, .patch, "\(path)/entries/\(detail.entries[index].id)", try Self.json(["text": title]))
            }
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(detail.entries[2].id)",
                                           #"{"text": "A note.", "runs": [{"text": "A note.", "bold": false, "italic": true, "underline": false}]}"#)
            #expect(detail.entries[2].runs == [RichTextRun(text: "A note.", italic: true)] && !detail.entries[2].formattingKept)
            let documents = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1", "d2"]))
            detail = documents.collection
            #expect(Self.outline(detail) == ["heading:Europe@1", "heading:Berlin@1", "prose:A note.@1", "heading:Asia@1",
                                             "document:d1@1", "document:d2@1"])
            #expect(detail.entries[0].canIndent == false, "the first heading never indents")
            #expect(detail.entries[1].canIndent && !detail.entries[1].canOutdent)

            // Berlin under Europe, then a level deeper is refused, as the heading before it is at 1.
            let berlin = try Self.entryId(detail, "Berlin")
            detail = try await Self.detail(owner, .post, "\(path)/entries/\(berlin)/indent")
            #expect(Self.outline(detail)[1] == "heading:Berlin@2" && detail.entries[0].sectionEnd == 3)
            #expect(detail.entries[1].sectionEnd == 3, "Berlin's section ends at Asia, as Europe's does")
            let deeper = try await owner.send(.post, "\(path)/entries/\(berlin)/indent", "{}")
            #expect(deeper.status == .conflict && problemCode(deeper) == "OUTLINE_REFUSED")
            // Asia under Berlin, level 3, the cap.
            let asia = try Self.entryId(detail, "Asia")
            detail = try await Self.detail(owner, .post, "\(path)/entries/\(asia)/indent")
            detail = try await Self.detail(owner, .post, "\(path)/entries/\(asia)/indent")
            #expect(Self.outline(detail) == ["heading:Europe@1", "heading:Berlin@2", "prose:A note.@2", "heading:Asia@3",
                                             "document:d1@3", "document:d2@3"])
            #expect(!detail.entries[3].canIndent, "at the cap")
            #expect(try fixture.rows.column("SELECT CAST(level AS TEXT) FROM collection_entries WHERE kind = 'heading' ORDER BY sort_order") == ["1", "2", "3"])

            // A heading moves with its section: Berlin to the end takes the note, Asia and the documents.
            let refused = try await Self.detail(owner, .post, "\(path)/move", try Self.json(["entryId": berlin, "before": asia]))
            #expect(Self.outline(refused) == Self.outline(detail), "into its own section, nothing")
            detail = try await Self.detail(owner, .post, "\(path)/move", try Self.json(["entryId": try Self.entryId(detail, "d2"),
                                                                                   "before": berlin]))
            #expect(Self.outline(detail) == ["heading:Europe@1", "document:d2@1", "heading:Berlin@2", "prose:A note.@2",
                                             "heading:Asia@3", "document:d1@3"])
            #expect(detail.entries.map(\.sortOrder) == Array(0..<6))

            // Outdent Berlin: its sub-section shifts with it.
            detail = try await Self.detail(owner, .post, "\(path)/entries/\(berlin)/outdent")
            #expect(Self.outline(detail) == ["heading:Europe@1", "document:d2@1", "heading:Berlin@1", "prose:A note.@1",
                                             "heading:Asia@2", "document:d1@2"])
            let top = try await owner.send(.post, "\(path)/entries/\(berlin)/outdent", "{}")
            #expect(top.status == .conflict && problemCode(top) == "OUTLINE_REFUSED")

            // Delete Heading Only: Asia's document stays, under Berlin.
            detail = try await Self.detail(owner, .delete, "\(path)/entries/\(asia)")
            #expect(Self.outline(detail) == ["heading:Europe@1", "document:d2@1", "heading:Berlin@1", "prose:A note.@1", "document:d1@1"])
            // Delete Section: Berlin and everything in it.
            detail = try await Self.detail(owner, .post, "\(path)/entries/\(berlin)/delete-section")
            #expect(Self.outline(detail) == ["heading:Europe@1", "document:d2@1"] && detail.entries.map(\.sortOrder) == [0, 1])
            let notHeading = try await owner.send(.post, "\(path)/entries/\(detail.entries[1].id)/delete-section", "{}")
            #expect(notHeading.status == .conflict && problemCode(notHeading) == "NOT_A_HEADING")
            // Each kind takes its own fields alone.
            let title = try await owner.send(.patch, "\(path)/entries/\(detail.entries[0].id)", #"{"titleOverride": "No"}"#)
            #expect(title.status == .badRequest && problemCode(title) == "INVALID_FIELD")
            let missing = try await owner.send(.delete, "\(path)/entries/\(Self.stranger)")
            #expect(missing.status == .notFound && problemCode(missing) == "ENTRY_NOT_FOUND")
        }
    }

    /// Add Documents adds a document the collection holds again, badged; the picker's add takes it once,
    /// an excerpt of it not counting; the reader's Excerpt freezes the page's own text between the
    /// selection's offsets, refused when the page has changed; highlights' excerpts take their passages,
    /// colours and anchors; the apparatus goes where its type goes; and a smart collection takes none
    /// of the hand-added kinds, but its apparatus.
    @Test func documentsExcerptsAndApparatusAreAddedAsTheAppAddsThem() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        let (_, flat) = try await HighlightTests.page(fixture)
        let phrase = "Allow me to congratulate you on the occasion of your election"
        let (start, end) = try HighlightTests.offsets(of: phrase, in: flat)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Sources")
            let path = "\(Self.base)/\(made.id)"
            let twice = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1", "d1"]))
            #expect(twice.entryIds.count == 2 && twice.collection.entries.allSatisfy(\.isDuplicate) && twice.collection.documentCount == 2)
            #expect(twice.collection.entries.map(\.sortOrder) == [0, 1])
            #expect(twice.collection.entries[0].volumeTitle?.isEmpty == false, "the volume's title from the manifest")

            // The picker's add: a document it holds is not added again.
            let held = try decode(CollectionAddResult.self, try await owner.send(.post, "\(path)/document",
                                                                                 #"{"volumeId": "\#(Self.volume)", "documentId": "d1"}"#))
            #expect(!held.added && held.collection.documentCount == 2)

            // The reader's Excerpt, the page's text between the offsets, block-aware, with its version.
            let version = try await HighlightTests.pageVersion(owner)
            let other = try await HighlightTests.page(fixture, Self.volume, "d2")
            let passage2 = try #require(flatTextExcerpt(from: other.model, start: 0, end: 40))
            let version2 = try await HighlightTests.pageVersion(owner, Self.volume, "d2")
            let excerpt = try await Self.edit(owner, "\(path)/excerpts", try Self.json([
                "volumeId": Self.volume, "documentId": "d2", "startOffset": 0, "endOffset": 40, "renderingVersion": version2,
            ]))
            let frozen = try #require(excerpt.collection.entries.last)
            #expect(excerpt.entryIds == [frozen.id] && frozen.kind == "excerpt" && frozen.documentId == "d2")
            #expect(frozen.text == passage2 && frozen.excerptStart == 0 && frozen.excerptEnd == 40)
            #expect(frozen.excerptRenderingVersion == version2 && frozen.excerptColorTag == nil && frozen.sortOrder == 2)
            let stale = try await owner.send(.post, "\(path)/excerpts", try Self.json([
                "volumeId": Self.volume, "documentId": "d1", "startOffset": start, "endOffset": end, "renderingVersion": "0000000000000000",
            ]))
            #expect(stale.status == .conflict && problemCode(stale) == "DOCUMENT_CHANGED")
            // The picker counts documents, not excerpts: d2's excerpt does not hold d2.
            let added = try decode(CollectionAddResult.self, try await owner.send(.post, "\(path)/document",
                                                                                  #"{"volumeId": "\#(Self.volume)", "documentId": "d2"}"#))
            #expect(added.added && added.collection.documentCount == 3)

            // Highlights' excerpts, as `CollectionExcerpts.capture(from:)` takes them.
            let highlight = try decode(Highlight.self, try await owner.send(.post, HighlightTests.d1,
                                                                            HighlightTests.body(start, end, "green", version)))
            let passage = try await Self.edit(owner, "\(path)/excerpts", try Self.json(["highlightIds": [highlight.id.lowercased()]]))
            let fromHighlight = try #require(passage.collection.entries.last)
            #expect(fromHighlight.text == phrase && fromHighlight.excerptColorTag == "green" && fromHighlight.documentId == "d1")
            #expect(fromHighlight.excerptStart == start && fromHighlight.excerptRenderingVersion == version)
            try fixture.rows.addHighlight("B0000000-0000-0000-0000-000000000000", renderingVersion: version, createdAt: nil)
            let wordless = try await owner.send(.post, "\(path)/excerpts", #"{"highlightIds": ["B0000000-0000-0000-0000-000000000000"]}"#)
            #expect(wordless.status == .conflict && problemCode(wordless) == "HIGHLIGHT_HAS_NO_PASSAGE")

            // The apparatus: a chronology opens the collection, a bibliography closes it.
            let chronology = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "chronology"}"#)
            #expect(chronology.collection.entries.first?.generatedBlockType == "chronology")
            let bibliography = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "bibliography"}"#)
            #expect(bibliography.collection.entries.last?.generatedBlockType == "bibliography")
            #expect(bibliography.collection.entries.map(\.sortOrder) == Array(0..<bibliography.collection.entries.count))
            let unknown = try await owner.send(.post, "\(path)/blocks", #"{"generatedBlockType": "index"}"#)
            #expect(unknown.status == .badRequest && problemCode(unknown) == "INVALID_FIELD")
            #expect(try decode(APIProblem.Body.self, unknown).detail.hasSuffix(
                "is no apparatus block: bibliography, chronology, archivalSources, personsIndex, thematicIndex, documentsCited, abbreviations, archivalFilesCited, noteOnTheText."))
            // The kit's other four since S33b, each at its usual place (`CollectionApparatusRows.insertionIndex`): the Note on
            // the Text last, and any other block at the end, ahead of the Note, so that it stays last.
            let note = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "noteOnTheText"}"#)
            #expect(note.collection.entries.last?.generatedBlockType == "noteOnTheText")
            for type in ["documentsCited", "abbreviations", "archivalFilesCited"] {
                let added = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "\#(type)"}"#)
                let types = added.collection.entries.compactMap(\.generatedBlockType)
                #expect(Array(types.suffix(2)) == [type, "noteOnTheText"], "\(types)")
                #expect(added.collection.entries.map(\.sortOrder) == Array(0..<added.collection.entries.count))
            }

            // A smart collection takes no document, block or passage by hand, and keeps its apparatus.
            try fixture.rows.run("UPDATE collections SET saved_search_id = '\(Self.stranger)'")
            for (route, body) in [("documents", try Self.documents(["d2"])), ("document", #"{"volumeId": "\#(Self.volume)", "documentId": "d2"}"#),
                                  ("blocks", #"{"kind": "heading"}"#), ("excerpts", #"{"highlightIds": ["\#(highlight.id)"]}"#)] {
                let refused = try await owner.send(.post, "\(path)/\(route)", body)
                #expect(refused.status == .conflict && problemCode(refused) == "COLLECTION_IS_SMART", "\(route)")
            }
            let smart = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "personsIndex"}"#)
            #expect(!smart.collection.takesHandAddedEntries && smart.entryIds.count == 1)
            #expect(smart.collection.entries.filter(\.leftOut).map(\.kind) == ["document", "document", "excerpt", "document", "excerpt"])
            // The list says which search it is linked to, by which the question before that search is deleted names it (S42a).
            let listed = try #require(try decode(CollectionList.self, try await owner.get(Self.base)).items.first)
            #expect(listed.isSmart && listed.savedSearchId == Self.stranger)
            try fixture.rows.run("UPDATE collections SET saved_search_id = NULL")
            let byHand = try #require(try decode(CollectionList.self, try await owner.get(Self.base)).items.first)
            #expect(!byHand.isSmart && byHand.savedSearchId == nil)
        }
    }

    /// Step 2 (L44; PLAN's S33b), as the app's `CollectionApparatusRows` applies it: the collection's apparatus, the row's
    /// words, a tick for each block the outline has a row of, and Suggested for… the templates, the nearest first; a
    /// shortcut, All, None or a template's, which adds and removes in view, with the kit's line of what changed and what
    /// Undo puts back; a block's tick alone, unticking every row of its type; and the one tap under the rows, which adds
    /// the suggested blocks of the template in force. A block goes at its usual place, a Chronology first and the Note on
    /// the Text last; Undo puts each removed row back in its place and the contents list and the word cloud as they were,
    /// and takes out only blocks' rows; and none files the collection under the project, as none records an edit.
    @Test func stepTwoAppliesTheAppsApparatus() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Apparatus")
            let path = "\(Self.base)/\(made.id)"
            _ = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1", "d2"]))
            func apparatus(_ body: String, sourceLocation: SourceLocation = #_sourceLocation) async throws -> CollectionApparatusEdit {
                let response = try await owner.send(.post, "\(path)/apparatus", body)
                #expect(response.status == .ok, "\(String(buffer: response.body))", sourceLocation: sourceLocation)
                return try decode(CollectionApparatusEdit.self, response)
            }
            func undo(_ record: CollectionApparatusUndo) async throws -> CollectionDetail {
                try await Self.detail(owner, .post, "\(path)/apparatus/undo",
                                      String(decoding: try JSONEncoder().encode(["undo": record]), as: UTF8.self))
            }
            func blocks(_ detail: CollectionDetail) -> [String] { detail.entries.compactMap(\.generatedBlockType) }
            // A project the user works in from here, which an edit that records itself would file the collection under.
            _ = try decode(Project.self, try await owner.send(.post, "/api/v1/me/projects", #"{"name": "Apparatus"}"#))

            // A new collection's: contents by citation, no word cloud, no block, and its seven no template's, so the one
            // tap offers nothing; Suggested for… names the nearest template first.
            let fresh = try decode(CollectionDetail.self, try await owner.get(path))
            let none = CollectionApparatusSettings(contentsStyle: .citation, wordCloud: false, blocks: [])
            let seven = CollectionDocumentSettings(opening: .volumeHeading, bodyDepth: .full, footnotes: true, sourceNote: false,
                                                   notes: true, highlights: false, headnotes: false)
            #expect(fresh.apparatusSummary == "Contents by citation" && fresh.apparatusSummary == none.summary)
            #expect(fresh.apparatusBlocks.isEmpty && fresh.apparatusOffer == nil && !fresh.wantsNoteOnTheText)
            #expect(fresh.apparatusSuggestions.map(\.template) == CollectionPreset.suggestionOrder(for: seven).map(\.rawValue))
            #expect(fresh.apparatusSuggestions.first?.title == "Suggested for Full text as printed")
            #expect(fresh.projectIds.isEmpty)

            // All: every block at its usual place, in step 2's order, and the word cloud; the contents list as it was.
            let all = try await apparatus(#"{"shortcut": "all"}"#)
            let everything = CollectionApparatusShortcut.all.applied(to: none)
            #expect(Self.outline(all.collection) == [
                "generated:chronology@0", "document:d1@0", "document:d2@0", "generated:bibliography@0", "generated:archivalSources@0",
                "generated:personsIndex@0", "generated:thematicIndex@0", "generated:documentsCited@0", "generated:abbreviations@0",
                "generated:archivalFilesCited@0", "generated:noteOnTheText@0",
            ])
            #expect(all.collection.entries.map(\.sortOrder) == Array(0..<all.collection.entries.count))
            #expect(all.collection.apparatusBlocks == CollectionGeneratedBlockType.allCases.map(\.rawValue))
            #expect(all.collection.includeWordCloud && all.collection.tocStyle == "citation")
            #expect(all.collection.apparatusSummary == everything.summary)
            #expect(all.sentence == CollectionApparatusChange(from: none, to: everything).sentence)
            #expect(all.sentence.hasPrefix("Added Bibliography; Chronology; ") && all.sentence.hasSuffix(" Word-cloud overview on."))
            #expect(all.undo.removed.isEmpty && all.undo.added.count == 9)
            #expect(all.collection.projectIds.isEmpty, "a change of step 2's files the collection under no project")
            let again = try await apparatus(#"{"shortcut": "all"}"#)
            #expect(again.sentence == "Nothing changed: this collection already had this apparatus.")
            #expect(again.undo.added.isEmpty && again.undo.removed.isEmpty && blocks(again.collection) == blocks(all.collection))

            // Undo puts back what the change found: no block and no word cloud.
            let undone = try await undo(all.undo)
            #expect(Self.outline(undone) == Self.outline(fresh) && !undone.includeWordCloud && undone.tocStyle == "citation")
            #expect(undone.apparatusSummary == fresh.apparatusSummary)

            // A tick: the block's row at its usual place, the Note last, a Chronology first.
            _ = try await apparatus(#"{"block": "noteOnTheText", "ticked": true}"#)
            let cited = try await apparatus(#"{"block": "documentsCited", "ticked": true}"#)
            #expect(blocks(cited.collection) == ["documentsCited", "noteOnTheText"], "a block goes ahead of the Note")
            #expect(cited.sentence == "Added Documents Cited, Not Included.")
            let chronology = try await apparatus(#"{"block": "chronology", "ticked": true}"#)
            #expect(chronology.collection.entries.first?.generatedBlockType == "chronology")
            // A second row of a type, as the Add menu adds one; unticking removes both, and Undo puts each back in its place.
            _ = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "documentsCited"}"#)
            let twice = try decode(CollectionDetail.self, try await owner.get(path))
            #expect(blocks(twice) == ["chronology", "documentsCited", "documentsCited", "noteOnTheText"])
            let unticked = try await apparatus(#"{"block": "documentsCited", "ticked": false}"#)
            #expect(blocks(unticked.collection) == ["chronology", "noteOnTheText"])
            #expect(unticked.undo.removed == [.init(index: 3, type: "documentsCited"), .init(index: 4, type: "documentsCited")])
            #expect(Self.outline(try await undo(unticked.undo)) == Self.outline(twice))

            // Suggested for a template: its blocks and none other, its contents list and its word cloud.
            let summaries = try await apparatus(#"{"suggested": "summaries"}"#)
            #expect(blocks(summaries.collection) == ["chronology", "thematicIndex", "noteOnTheText"])
            #expect(summaries.collection.tocStyle == "headerAndDateline" && summaries.collection.includeWordCloud)
            #expect(summaries.undo.tocStyle == "citation" && summaries.undo.includeWordCloud == false)
            let restored = try await undo(summaries.undo)
            #expect(Self.outline(restored) == Self.outline(twice) && restored.tocStyle == "citation" && !restored.includeWordCloud)
            // None: no block, no word cloud, the contents list kept.
            _ = try await Self.detail(owner, .patch, path, #"{"tocStyle": "headerAndDateline"}"#)
            let cleared = try await apparatus(#"{"shortcut": "none"}"#)
            #expect(blocks(cleared.collection).isEmpty && cleared.collection.tocStyle == "headerAndDateline" && !cleared.collection.includeWordCloud)
            #expect(cleared.collection.apparatusSummary == "Contents by heading and dateline")

            // The one tap, once a template is in force: the template's suggested blocks added, nothing removed.
            _ = try await owner.send(.post, "\(path)/preset", #"{"preset": "fullTextAsPrinted"}"#)
            _ = try await apparatus(#"{"block": "personsIndex", "ticked": true}"#)
            let offered = try decode(CollectionDetail.self, try await owner.get(path))
            let current = CollectionApparatusSettings(contentsStyle: .headerAndDateline, wordCloud: false, blocks: [.personsIndex])
            let offer = try #require(CollectionApparatusSettings.offer(documents: CollectionPreset.fullTextAsPrinted.documents, apparatus: current))
            #expect(offered.apparatusOffer?.template == "fullTextAsPrinted")
            #expect(offered.apparatusOffer?.label == CollectionApparatusChange(from: current, to: offer.adding).addLabel)
            let tapped = try await apparatus(#"{"offer": true}"#)
            #expect(blocks(tapped.collection) == ["personsIndex", "bibliography", "archivalSources", "noteOnTheText"])
            #expect(tapped.collection.apparatusOffer == nil && tapped.undo.removed.isEmpty)
            #expect(tapped.collection.tocStyle == "headerAndDateline", "the one tap leaves the contents list as it is")
            #expect(try await undo(tapped.undo).apparatusOffer == offered.apparatusOffer)

            // What the routes refuse, each writing nothing.
            let before = try decode(CollectionDetail.self, try await owner.get(path))
            for (body, code) in [(#"{}"#, "INVALID_FIELD"), (#"{"shortcut": "some"}"#, "INVALID_FIELD"),
                                 (#"{"shortcut": "all", "offer": true}"#, "INVALID_FIELD"), (#"{"suggested": "everything"}"#, "INVALID_FIELD"),
                                 (#"{"block": "index", "ticked": true}"#, "INVALID_FIELD"), (#"{"block": "chronology"}"#, "INVALID_FIELD"),
                                 (#"{"ticked": true}"#, "INVALID_FIELD"), (#"{"offer": false}"#, "INVALID_FIELD"),
                                 (#"{"block": "chronology", "ticked": "yes"}"#, "INVALID_FIELD"), (#"{"colour": "red"}"#, "UNKNOWN_FIELD")] {
                let refused = try await owner.send(.post, "\(path)/apparatus", body)
                #expect(refused.status == .badRequest && problemCode(refused) == code, "\(body)")
            }
            for (body, code) in [(#"{"undo": {"colour": 1}}"#, "INVALID_FIELD"), (#"{"undo": 5}"#, "INVALID_FIELD"), (#"{}"#, "INVALID_FIELD"),
                                 (#"{"undo": {"removed": [], "added": []}, "offer": true}"#, "UNKNOWN_FIELD")] {
                let refused = try await owner.send(.post, "\(path)/apparatus/undo", body)
                #expect(refused.status == .badRequest && problemCode(refused) == code, "\(body)")
            }
            let after = try decode(CollectionDetail.self, try await owner.get(path))
            #expect(after == before, "a refusal writes nothing")
            #expect(after.projectIds.isEmpty)
            // An Undo that names another kind of row among those to take out, which no change of step 2's inserts, takes
            // none of them out: only a block's row is removed.
            let document = try #require(after.entries.first { $0.kind == "document" })
            let record = CollectionApparatusUndo(removed: [], added: [document.id], tocStyle: after.tocStyle, includeWordCloud: after.includeWordCloud)
            #expect(Self.outline(try await undo(record)) == Self.outline(after), "the document stays")
            let elsewhere = try await owner.send(.post, "\(Self.base)/\(Self.stranger)/apparatus", #"{"shortcut": "all"}"#)
            #expect(elsewhere.status == .notFound)
        }
    }

    /// Step 2's lines (L50, L58): under each block whose layer the collection's volumes do not all give, the kit's line
    /// of coverage, which the outline's row of the block shows too; and under the Note on the Text's tick, where the
    /// collection has no Note and its Note would say something, a line that says so: by the rule its export reads, its
    /// headnotes looked up as the app looks them up, the summary an entry chose with words, else one of its document's
    /// that is no headnote draft. Neither for a smart collection.
    @Test func stepTwosLinesSayWhatItsBlocksWouldPrint() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Lines")
            let path = "\(Self.base)/\(made.id)"
            func shown() async throws -> CollectionDetail { try decode(CollectionDetail.self, try await owner.get(path)) }
            #expect(try await shown().blockCoverage.isEmpty, "no document, no volume to say anything of")
            _ = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1"]))
            #expect(try await shown().blockCoverage.isEmpty, "the fixture's volume gives each block its layer")

            // A document of 1861, whose volume the editors tagged no person, abbreviation or reference in, and which gives no
            // source note: the volumes of 1906 and earlier print none, and what their files tag as one is a mark of the book's
            // own, which the kit has read as none since index version 81 (L171). So a line under the four blocks that read
            // those, in the kit's words for the export's locale.
            _ = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1"], volume: "frus1861"))
            let two = try await shown()
            let index = try #require(try TestResources.value().volumeAnnotations).index
            #expect(index["frus1861"]?.sourceNotes == 0 && (index[Self.volume]?.sourceNotes ?? 0) > 0)
            #expect(two.blockCoverage.map(\.type) == ["archivalSources", "personsIndex", "documentsCited", "abbreviations"])
            for coverage in two.blockCoverage {
                let layer = try #require(CollectionGeneratedBlockType(rawValue: coverage.type)?.coverageLayer)
                let kit = CollectionBlockCoverage(layer: layer, volumeIds: [Self.volume, "frus1861"], index: index)?
                    .line(locale: CollectionExportRoutes.locale)
                #expect(coverage.line == kit, "\(coverage.type)")
            }
            let lines = Dictionary(two.blockCoverage.map { ($0.type, $0.line) }, uniquingKeysWith: { first, _ in first })
            #expect(lines["archivalSources"]
                    == "The editors wrote source notes in 1 of this collection’s 2 volumes, and only that volume’s sources are listed.")
            #expect(lines["personsIndex"]
                    == "The editors tagged people in 1 of this collection’s 2 volumes, and only that volume’s people are listed.")

            // The Note: nothing to say while the documents print in full with their footnotes and no headnote.
            #expect(!two.wantsNoteOnTheText)
            let footnotes = try await Self.detail(owner, .patch, path, #"{"includeFootnotes": false}"#)
            #expect(footnotes.wantsNoteOnTheText, "the Note would say the footnotes are left out")
            let noted = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "noteOnTheText"}"#)
            #expect(!noted.collection.wantsNoteOnTheText, "a collection with a Note is offered none")
            let unnoted = try decode(CollectionApparatusEdit.self, try await owner.send(.post, "\(path)/apparatus",
                                                                                   #"{"block": "noteOnTheText", "ticked": false}"#))
            #expect(unnoted.collection.wantsNoteOnTheText)
            // A headnote the Note would name its writer of: none while the user has no summary of the document.
            _ = try await Self.detail(owner, .patch, path, #"{"includeFootnotes": true, "defaultIncludeHeadnote": true}"#)
            #expect(!(try await shown().wantsNoteOnTheText), "a headnote that is on, with nothing stored, prints none")
            let summary = try await owner.send(.post, "/api/v1/me/volumes/\(Self.volume)/documents/d1/summaries", #"{"responseText": "Mine."}"#)
            #expect(summary.status == .created || summary.status == .ok, "\(String(buffer: summary.body))")
            #expect(try await shown().wantsNoteOnTheText, "the newest summary is the headnote the file carries")
            // The headnote an entry chose, read only where no document whose headnote is on has a summary stored: here the
            // one with a summary has its headnote off, and the document of 1861's entry chooses the user's own draft.
            let entries = try await shown().entries
            let summarized = try #require(entries.first { $0.volumeId == Self.volume && $0.documentId == "d1" })
            let old = try #require(entries.first { $0.volumeId == "frus1861" })
            _ = try await Self.detail(owner, .patch, "\(path)/entries/\(summarized.id)", #"{"includeHeadnote": false}"#)
            #expect(!(try await shown().wantsNoteOnTheText), "no headnote is stored for the one document whose headnote is on")
            _ = try await Self.detail(owner, .put, "\(path)/entries/\(old.id)/headnote", #"{"text": "Mine."}"#)
            #expect(try await shown().wantsNoteOnTheText, "the entry's own draft, which no summary of its document backs")

            // A smart collection: its documents are its saved search's, which neither step 2 nor the outline runs.
            try fixture.rows.run("UPDATE collections SET saved_search_id = '\(Self.stranger)'")
            let smart = try await shown()
            #expect(smart.blockCoverage.isEmpty && !smart.wantsNoteOnTheText)
        }
    }

    /// A template's card writes its seven step-1 settings and nothing else (L44, decision 157): no block, and the
    /// contents list's style and the word cloud as they were; the choice's answer says what changed, old to new, in the
    /// kit's words, and gives the fields as they were stored, which Undo writes back exactly, a footnote flag left
    /// unset unset again; step 1's row names the template in force, or the nearest and how many settings differ, with
    /// the line naming each; Summaries, and Summary only, are offered once a document of the collection has a summary
    /// stored; and Sort by Date orders the documents by the index's days, across the collection or within each
    /// section, every other entry staying put.
    @Test func templatesAndSortByDateAreTheAppsOverTheIndex() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Reader")
            let path = "\(Self.base)/\(made.id)"
            _ = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d2", "d1"]))
            _ = try await Self.detail(owner, .patch, path, #"{"tocStyle": "headerAndDateline", "includeWordCloud": true}"#)
            func stored() throws -> [String] {
                try fixture.rows.firstRow("""
                    SELECT coalesce(opening, '-'), coalesce(default_body_depth, '-'), coalesce(footnote_style, '-'),
                        coalesce(include_footnotes, '-'), coalesce(include_source_note, '-'), coalesce(include_notes, '-'),
                        coalesce(apply_highlights, '-'), coalesce(default_include_headnote, '-') FROM collections WHERE upper(id) = upper(?)
                    """, [made.id])
            }

            // Whether a detail's body depth prints the text, as the browser app reads it with the depth it shows.
            func printsText(_ detail: CollectionDetail) -> Bool { !detail.bodyDepthsWithoutText.contains(detail.defaultBodyDepth) }

            // A new collection's seven are no template's: the nearest, and the two that differ, in the kit's words, as the
            // app's New Collection form says of one (decision 159; J26).
            let fresh = try decode(CollectionDetail.self, try await owner.get(path))
            let new = CollectionDocumentSettings(opening: .volumeHeading, bodyDepth: .full, footnotes: true, sourceNote: false,
                                                 notes: true, highlights: false, headnotes: false)
            #expect(fresh.opening == "volumeHeading" && printsText(fresh) && fresh.presets.allSatisfy { !$0.active })
            #expect(fresh.bodyDepthsWithoutText == ["summaryOnly", "index"], "the kit's depths that print no text")
            #expect(fresh.documentsSummary == "Like Full text as printed · 2 differ"
                    && fresh.documentsSummary == CollectionSavedTemplates.summary(of: new, saved: []))
            #expect(fresh.documentsDifferences == "Like Full text as printed, except Archival source note, Off; and Research notes, On."
                    && fresh.documentsDifferences == CollectionDocumentsState(new).differencesSentence(new))
            let unset = ["volumeHeading", "full", "all", "-", "-", "1", "0", "0"]
            #expect(try stored() == unset, "a new collection's footnote flags read from its legacy style")

            let annotated = try decode(CollectionTemplateChoice.self,
                                       try await owner.send(.post, "\(path)/preset", #"{"preset": "fullTextWithAnnotations"}"#))
            let chosen = annotated.collection
            #expect(chosen.opening == "volumeHeading" && chosen.defaultBodyDepth == "full" && !chosen.includeFootnotes && chosen.includeSourceNote)
            #expect(chosen.includeNotes && chosen.applyHighlights && chosen.defaultIncludeHeadnote)
            #expect(chosen.tocStyle == "headerAndDateline" && chosen.includeWordCloud, "step 2's settings are not a template's")
            #expect(Self.outline(chosen) == ["document:d2@0", "document:d1@0"], "a template adds no block")
            #expect(chosen.presets.filter(\.active).map(\.id) == ["fullTextWithAnnotations"], "no two templates write the same fields")
            #expect(chosen.documentsSummary == "Full text with your annotations" && chosen.documentsDifferences == nil)
            #expect(annotated.sentence == new.changeSentence(to: CollectionPreset.fullTextWithAnnotations.documents))
            #expect(annotated.sentence == "Changed Footnotes from On to Off, Archival source note from Off to On, "
                    + "Highlights in body from Off to On and Headnotes from Off to On.")
            #expect(annotated.before == CollectionDocumentFields(opening: "volumeHeading", defaultBodyDepth: "full", footnoteStyle: "all",
                                                                 includeFootnotes: nil, includeSourceNote: nil, includeNotes: true,
                                                                 applyHighlights: false, defaultIncludeHeadnote: false))
            #expect(try stored() == ["volumeHeading", "full", "sourceNoteOnly", "0", "1", "1", "1", "1"])
            let again = try decode(CollectionTemplateChoice.self,
                                   try await owner.send(.post, "\(path)/preset", #"{"preset": "fullTextWithAnnotations"}"#))
            #expect(again.sentence == "Nothing changed: this collection’s documents already had these settings.")

            // Undo puts back what was stored, the unset flags unset, and nothing else.
            let undone = try await Self.detail(owner, .post, "\(path)/preset/undo",
                                               String(decoding: try JSONEncoder().encode(["before": annotated.before]), as: UTF8.self))
            #expect(try stored() == unset)
            #expect(undone.documentsSummary == fresh.documentsSummary && undone.tocStyle == "headerAndDateline" && undone.includeWordCloud)
            for (body, code) in [(#"{"before": {"defaultBodyDepth": 5}}"#, "INVALID_FIELD"), (#"{"before": {"colour": "red"}}"#, "INVALID_FIELD"),
                                 (#"{"before": 5}"#, "INVALID_FIELD"), (#"{}"#, "INVALID_FIELD"),
                                 (#"{"before": {}, "preset": "summaries"}"#, "UNKNOWN_FIELD")] {
                let refused = try await owner.send(.post, "\(path)/preset/undo", body)
                #expect(refused.status == .badRequest && problemCode(refused) == code, "\(body)")
            }
            #expect(try stored() == unset, "a refused Undo writes nothing")

            // A value the kit does not name, which an import keeps as it came, is in the choice's fields as stored, and
            // Undo writes it back as it was, as the app's Undo writes what it kept.
            try fixture.rows.run("UPDATE collections SET default_body_depth = 'excerpts', footnote_style = 'endnotes' WHERE upper(id) = upper(?)",
                                 [.text(made.id)])
            let unknown = try decode(CollectionTemplateChoice.self,
                                     try await owner.send(.post, "\(path)/preset", #"{"preset": "fullTextAsPrinted"}"#))
            #expect(unknown.before.defaultBodyDepth == "excerpts" && unknown.before.footnoteStyle == "endnotes")
            _ = try await Self.detail(owner, .post, "\(path)/preset/undo",
                                      String(decoding: try JSONEncoder().encode(["before": unknown.before]), as: UTF8.self))
            #expect(try stored() == ["volumeHeading", "excerpts", "endnotes", "-", "-", "1", "0", "0"], "Undo writes back what was stored")
            _ = try await Self.detail(owner, .post, "\(path)/preset/undo",
                                      String(decoding: try JSONEncoder().encode(["before": annotated.before]), as: UTF8.self))
            #expect(try stored() == unset)

            // Citations with your notes prints no text, so *Highlights in body* has none to draw in.
            let outline = try decode(CollectionTemplateChoice.self,
                                     try await owner.send(.post, "\(path)/preset", #"{"preset": "citationsWithNotes"}"#))
            #expect(outline.collection.defaultBodyDepth == "index" && !printsText(outline.collection))
            #expect(outline.sentence == "Changed Opening from The volume’s heading leads to The citation leads, "
                    + "Body depth from Full document to Index / outline and Footnotes from On to Off.")
            let summaries = try await owner.send(.post, "\(path)/preset", #"{"preset": "summaries"}"#)
            #expect(summaries.status == .conflict && problemCode(summaries) == "PRESET_NOT_OFFERED")
            #expect(try problem(summaries, .conflict).detail
                    == "Summaries composes a summary of each document, and none of this collection's documents has one stored.")
            let retired = try await owner.send(.post, "\(path)/preset", #"{"preset": "briefingPacket"}"#)
            #expect(retired.status == .badRequest && problemCode(retired) == "INVALID_FIELD", "the four templates before L25 are gone")

            // A summary of one of its documents offers both.
            try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000001", documentId: "d1", responseText: "A summary.")
            let summarized = try decode(CollectionDetail.self, try await owner.get(path))
            #expect(summarized.summariesAvailable && summarized.bodyDepths == ["full", "summaryOnly", "index", "selectedPassages"])
            #expect(summarized.presets.map(\.id) == ["fullTextAsPrinted", "fullTextWithAnnotations", "summaries", "citationsWithNotes",
                                                     "citationsWithSourceNotes", "fullTextWithEverything"])
            let overview = try decode(CollectionTemplateChoice.self,
                                      try await owner.send(.post, "\(path)/preset", #"{"preset": "summaries"}"#)).collection
            #expect(overview.defaultBodyDepth == "summaryOnly" && overview.includeNotes && !printsText(overview))
            #expect(!overview.defaultIncludeHeadnote && !overview.applyHighlights, "a summary-only template leaves highlights off (L25)")

            // Sort by Date: d1 (9 November 1960) before d2 (10 November), the apparatus where it was.
            _ = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "personsIndex"}"#)
            let sorted = try await Self.sorted(owner, path, "wholeCollection")
            #expect(Self.outline(sorted) == ["document:d1@0", "document:d2@0", "generated:personsIndex@0"])
            #expect(sorted.entries[0].dateISO == "1960-11-09" && sorted.entries[1].dateISO == "1960-11-10")
            // Within sections: a heading between them keeps each in its run.
            // A heading added lands before the back matter, the blocks the collection ends with (FRUS-Explorer#2029).
            let heading = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            #expect(Self.outline(heading.collection) == ["document:d1@0", "document:d2@0", "heading:@1", "generated:personsIndex@1"],
                    "the block after it, in its section by the kit's outline")
            var detail = try await Self.detail(owner, .post, "\(path)/move", try Self.json(["entryId": heading.entryIds[0],
                                                                                       "before": try Self.entryId(sorted, "d2")]))
            detail = try await Self.detail(owner, .post, "\(path)/move", try Self.json(["entryId": try Self.entryId(detail, "d1"),
                                                                                   "before": nil]))
            #expect(Self.outline(detail).filter { !$0.hasPrefix("generated") } == ["heading:@1", "document:d2@1", "document:d1@1"])
            let within = try await Self.sorted(owner, path, "withinSections")
            #expect(Self.outline(within).filter { !$0.hasPrefix("generated") } == ["heading:@1", "document:d1@1", "document:d2@1"])
            let refused = try await owner.send(.post, "\(path)/sort", #"{"scope": "byTitle"}"#)
            #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD")
        }
    }

    /// Sort by Date writes nothing where the documents are in date order already (S38a): each entry keeps the number it
    /// has, gaps included, as an import or another device left it. A sort that moves one numbers them all from 0.
    @Test func aSortThatMovesNothingLeavesEachEntryAsItWas() throws {
        let dates = ["\(Self.volume)/d1": "1960-11-09", "\(Self.volume)/d2": "1960-11-10"]
        var collection = CollectionRoutes.newCollection(name: "Berlin", projectIds: [], at: Date(timeIntervalSince1970: 0))
        for (document, order) in [("d1", 2), ("d2", 5)] {
            collection.entries.append(CollectionEditing.newEntry(documentId: document, volumeId: Self.volume, sortOrder: order,
                                                                 at: Date(timeIntervalSince1970: 0)))
        }
        let before = collection
        for scope in CollectionEditing.DateSortScope.allCases {
            CollectionEditing.sortByDate(scope, in: &collection, documentDates: dates, manifest: [])
            #expect(collection == before, "\(scope)")
        }
        collection.entries.reverse()
        CollectionEditing.sortByDate(.wholeCollection, in: &collection, documentDates: dates, manifest: [])
        #expect(collection.entries.map(\.documentId) == ["d1", "d2"])
        #expect(collection.entries.map(\.sortOrder) == [0, 1])
    }

    /// The inspector shows a document's notes and highlights with what the entry includes, each named by its
    /// opening words (#2006), and writes an inclusion as the app's does: deselecting one stores the rest, selecting
    /// all is the empty set again, and deselecting the last turns the override off; each choice says what it
    /// follows (L44), a section's value first; and a section heading's inspector is its defaults, its headnote
    /// default among them (L43), as a document's date line is its own.
    @Test func theInspectorShowsAndWritesWhatTheAppsDoes() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume], indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let notes = ["A0000000-0000-4000-8000-000000000001", "A0000000-0000-4000-8000-000000000002"]
        let long = "  The first note, which runs on well past sixty characters before it stops"
        try fixture.rows.addNote(notes[0], bodyText: long, lastModified: "2026-10-01T00:00:00.000Z")
        try fixture.rows.addNote(notes[1], bodyText: "   ", lastModified: "2026-10-02T00:00:00.000Z")
        let highlights = ["B0000000-0000-4000-8000-000000000001", "B0000000-0000-4000-8000-000000000002"]
        try fixture.rows.addHighlight(highlights[0], renderingVersion: "", createdAt: "2026-10-01T00:00:00.000Z")
        try fixture.rows.addHighlight(highlights[1], renderingVersion: "", createdAt: "2026-10-02T00:00:00.000Z")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Inspected")
            let path = "\(Self.base)/\(made.id)"
            var detail = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).collection
            detail = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1"])).collection
            let heading = detail.entries[0].id
            let document = detail.entries[1].id
            #expect(detail.entries[1].noteCount == 2 && detail.entries[1].header == "1. Telegram From the Embassy in the Soviet Union")

            var inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(document)/inspector"))
            #expect(inspector.kind == "document" && inspector.notes.map(\.id) == [notes[1], notes[0]], "the last changed first")
            #expect(inspector.notes.map(\.preview) == ["Untitled Note", long.prefix(60).trimmingCharacters(in: .whitespaces)],
                    "the first 60 characters, trimmed")
            #expect(inspector.notes.map(\.opening) == ["Untitled Note", "The first note, which runs on well past…"],
                    "the preview's first eight words, an ellipsis after more")
            #expect(inspector.notes.allSatisfy(\.included) && inspector.highlights.map(\.id) == highlights)
            #expect(inspector.highlights.map(\.opening) == [nil, nil], "a highlight that stored no passage is named by its colour")
            let collectionWide = ["bodyDepth": "Follow the collection: Full document", "summaryPrompt": "Follow the collection: None",
                                  "footnotes": "Follow the collection: On", "sourceNote": "Follow the collection: Off",
                                  "seeAlso": "Follow the collection: Off", "notes": "Follow the collection: On",
                                  "highlights": "Follow the collection: Off", "headnotes": "Follow the collection: Off"]
            #expect(inspector.follows == collectionWide && inspector.followsHeadnote == false)
            #expect(inspector.headnoteEditAuthorship == "userWritten", "Edit over no headnote writes the compiler's own")
            #expect(inspector.derivedTitle == "Foreign Relations of the United States, 1961–1963, Volume VI, Kennedy-Khrushchev Exchanges, "
                        + "ed. Charles S. Sampson (Washington, D.C.: Government Printing Office, 1996), Document 1.",
                    "the citation in the collection's style, without the exporters' italic marks (L109)")
            #expect(inspector.excerpts.isEmpty)
            var section = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(heading)/inspector"))
            #expect(section.kind == "heading" && section.sectionTitle == "Untitled section" && section.follows == collectionWide)
            #expect(section.followsHeadnote == nil && section.headnoteEditAuthorship == nil && section.derivedTitle == nil)

            // A section's own values, which the document's choices then follow, and which a section inside it follows too.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(heading)",
                                           #"{"applyHighlightsOverride": true, "bodyDepthOverride": "index", "headnoteDefault": true}"#)
            #expect(detail.entries[0].headnoteDefault == true && detail.entries[1].sectionHeadnoteDefault == true)
            #expect(detail.entries[0].bodyDepthFollows == "Follow the collection: Full document" && detail.entries[1].bodyDepthFollows == nil)
            inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(document)/inspector"))
            #expect(inspector.follows["highlights"] == "Follow the section: On" && inspector.follows["bodyDepth"] == "Follow the section: Index / outline")
            #expect(inspector.follows["headnotes"] == "Follow the section: On" && inspector.followsHeadnote == true)
            #expect(inspector.follows["notes"] == "Follow the collection: On")
            section = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(heading)/inspector"))
            #expect(section.follows == collectionWide, "a section's own value is not what it follows")
            let owns = detail.ownSettings.map { "\($0.setting): \($0.count): " + $0.rows.map { "\($0.name)=\($0.value)" }.joined(separator: ", ") }
            #expect(owns == ["bodyDepth: 1 sets its own: Untitled section=Index / outline", "highlights: 1 sets its own: Untitled section=On",
                             "headnotes: 1 sets its own: Untitled section=On"])

            // Inclusions, as `setHighlightIncluded` and `setNoteIncluded` write them.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"highlight": {"id": "\#(highlights[0])", "included": false}}"#)
            #expect(detail.entries[1].selectedHighlightIds == [highlights[1]])
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"highlight": {"id": "\#(highlights[0])", "included": true}}"#)
            #expect(detail.entries[1].selectedHighlightIds.isEmpty && detail.entries[1].applyHighlightsOverride == nil, "all is the empty set")
            for id in highlights {
                detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"highlight": {"id": "\#(id)", "included": false}}"#)
            }
            #expect(detail.entries[1].selectedHighlightIds.isEmpty && detail.entries[1].applyHighlightsOverride == false,
                    "none is highlights turned off")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"note": {"id": "\#(notes[1])", "included": false}}"#)
            #expect(detail.entries[1].selectedNoteIds == [notes[0]])
            inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(document)/inspector"))
            #expect(inspector.notes.map(\.included) == [false, true])
            let foreign = try await owner.send(.patch, "\(path)/entries/\(document)", #"{"note": {"id": "\#(Self.stranger)", "included": false}}"#)
            #expect(foreign.status == .badRequest && problemCode(foreign) == "INVALID_FIELD")

            // Overrides and the title override, Default as null, an emptied title none.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", """
                {"titleOverride": "The telegram", "includeHeadnote": true, "includeRelatedDocuments": true, "bodyDepthOverride": "full"}
                """)
            #expect(detail.entries[1].titleOverride == "The telegram" && detail.entries[1].includeHeadnote == true)
            #expect(detail.entries[1].includeRelatedDocuments == true && detail.entries[1].bodyDepthOverride == "full")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)",
                                           #"{"titleOverride": "", "includeHeadnote": null, "bodyDepthOverride": null}"#)
            #expect(detail.entries[1].titleOverride == nil && detail.entries[1].includeHeadnote == nil && detail.entries[1].bodyDepthOverride == nil)
            let summaryOnly = try await owner.send(.patch, "\(path)/entries/\(document)", #"{"bodyDepthOverride": "abstract"}"#)
            #expect(summaryOnly.status == .badRequest && problemCode(summaryOnly) == "INVALID_FIELD")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"bodyDepthOverride": "selectedPassages"}"#)
            #expect(detail.entries[1].bodyDepthOverride == "selectedPassages", "Selected passages since S33d (FRUS-Explorer#2069)")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"bodyDepthOverride": null}"#)
            let headnoteOnHeading = try await owner.send(.patch, "\(path)/entries/\(heading)", #"{"includeHeadnote": true}"#)
            #expect(headnoteOnHeading.status == .badRequest, "a section's headnote is its default for the documents in it")
            let defaultOnDocument = try await owner.send(.patch, "\(path)/entries/\(document)", #"{"headnoteDefault": true}"#)
            #expect(defaultOnDocument.status == .badRequest, "a document's headnote is its own")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(heading)", #"{"headnoteDefault": null}"#)
            #expect(detail.entries[0].headnoteDefault == nil && detail.entries[1].sectionHeadnoteDefault == nil)

            // A date line, stored as typed, an emptied one none; refused on a heading.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"dateLine": "Moscow, November 9, 1960 "}"#)
            #expect(detail.entries[1].dateLine == "Moscow, November 9, 1960 ")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"dateLine": ""}"#)
            #expect(detail.entries[1].dateLine == nil)
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(document)", #"{"dateLine": null}"#)
            #expect(detail.entries[1].dateLine == nil)
            let dateLineOnHeading = try await owner.send(.patch, "\(path)/entries/\(heading)", #"{"dateLine": "Moscow"}"#)
            #expect(dateLineOnHeading.status == .badRequest)
        }
    }

    /// A summary prompt the user holds no more, or never did, as a standard one of the app's, which an export leaves out,
    /// reads *Prompt not found* wherever a choice names it (L174): what a section and a document follow, a document's own in
    /// its setting's list, and the settings it would give to others. *None* is said only where no prompt is chosen.
    @Test func aSummaryPromptTheUserDoesNotHoldReadsPromptNotFound() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        let brief = "AA000000-0000-4000-8000-000000000001", record = "AA000000-0000-4000-8000-000000000002"
        try fixture.rows.addPrompt(brief, name: "Brief")
        try fixture.rows.addPrompt(record, name: "Meeting Record")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Prompts")
            let path = "\(Self.base)/\(made.id)"
            let heading = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).entryIds[0]
            let letters = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1", "d2"])).entryIds
            _ = try await Self.detail(owner, .patch, path, #"{"summaryPromptId": "\#(brief)"}"#)
            _ = try await Self.detail(owner, .patch, "\(path)/entries/\(letters[0])", #"{"summaryPromptIdOverride": "\#(record)"}"#)

            /// What the section follows, what the second document does, and the first's own, in the list and in the sheet.
            func names() async throws -> [String?] {
                let section = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(heading)/inspector"))
                let second = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(letters[1])/inspector"))
                let own = try await Self.detail(owner, .get, path).ownSettings.first { $0.setting == "summaryPrompt" }
                let sheet = try decode(SameSettingsSheet.self, try await owner.get("\(path)/entries/\(letters[0])/same-settings"))
                return [section.follows["summaryPrompt"], second.follows["summaryPrompt"], own?.rows.first?.value,
                        sheet.settings.first { $0.setting == "summaryPrompt" }?.value]
            }
            #expect(try await names() == ["Follow the collection: Brief", "Follow the collection: Brief", "Meeting Record", "Meeting Record"])

            try fixture.rows.run("DELETE FROM prompts")
            #expect(try await names() == ["Follow the collection: Prompt not found", "Follow the collection: Prompt not found",
                                          "Prompt not found", "Prompt not found"])
            _ = try await Self.detail(owner, .patch, path, #"{"summaryPromptId": null}"#)
            _ = try await Self.detail(owner, .patch, "\(path)/entries/\(letters[0])", #"{"summaryPromptIdOverride": null}"#)
            #expect(try await names() == ["Follow the collection: None", "Follow the collection: None", nil, "Follow the collection: None"])
        }
    }

    /// Selected passages (L46, #2090): a document at the depth, its own or its section's, offers its highlights, each of
    /// them while none is chosen. Its row's chip says what it offers until its document is read (`…/passages`), then what
    /// it prints, a passage whose words its text no longer holds left out; its settings mark that passage Left out and say
    /// what the document prints. Its choice is written as the app's: deselecting one stores the rest, deselecting the last
    /// stores the none-chosen mark, which prints the heading only and leaves Highlights in body as it was, and selecting
    /// each again is the empty set; at another depth, deselecting the last turns highlights off, as before.
    @Test func selectedPassagesAreChosenMarkedAndReadAsTheAppsAre() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        let (_, flat) = try await HighlightTests.page(fixture)
        let phrase = "Allow me to congratulate you on the occasion of your election"
        let (start, end) = try HighlightTests.offsets(of: phrase, in: flat)
        // A highlight made against another text, whose words this one does not hold.
        let stale = "B0000000-0000-4000-8000-0000000000AA"
        try fixture.rows.addHighlight(stale, start: start, end: end, colorTag: "pink",
                                      selectedText: "Words this document has never held, in any of its versions.",
                                      renderingVersion: "0000000000000000", createdAt: "2026-10-01T00:00:00.000Z")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let version = try await HighlightTests.pageVersion(owner)
            let found = try decode(Highlight.self, try await owner.send(.post, HighlightTests.d1, HighlightTests.body(start, end, "green", version))).id
            let made = try await Self.made(owner, "Passages")
            let path = "\(Self.base)/\(made.id)"
            #expect(try decode(CollectionPassages.self, try await owner.get("\(path)/passages")).entries.isEmpty, "nothing to read")
            var detail = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).collection
            detail = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1", "d2"])).collection
            let (heading, letter, other) = (detail.entries[0].id, detail.entries[1].id, detail.entries[2].id)
            #expect(detail.entries.allSatisfy { $0.passages == nil }, "none at Full")

            // The section's depth, which its documents follow: what each offers, then what each prints, once read.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(heading)", #"{"bodyDepthOverride": "selectedPassages"}"#)
            #expect(detail.entries.map(\.passages?.chip) == [nil, "2 passages", "No passages"])
            #expect(detail.entries[1].passages?.sentence == "2 passages print, under the document’s heading and dateline.")
            let leftOut = "1 passage is left out: its words are not found in the document’s text as it now reads."
            let none = "No passage of this document is chosen, so it prints its heading only."
            var read = try decode(CollectionPassages.self, try await owner.get("\(path)/passages"))
            #expect(read.entries.map(\.entryId) == [letter, other])
            #expect(read.entries.map { [$0.passages.chip, $0.passages.sentence] } == [["1 passage left out", leftOut], ["No passages", none]])

            // Its settings: each highlight chosen, the one left out marked, and what the document prints.
            var inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(letter)/inspector"))
            #expect(inspector.highlights.map(\.id) == [stale, found] && inspector.highlights.map(\.included) == [true, true])
            #expect(inspector.highlights.map(\.leftOut) == [true, false])
            #expect(inspector.passages == .init(fromFile: [], fromFilePrints: false, sentence: leftOut, notFound: true))

            // Deselecting one stores the rest, and the passage left out is no longer offered.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(letter)", #"{"highlight": {"id": "\#(stale)", "included": false}}"#)
            #expect(detail.entries[1].selectedHighlightIds == [found] && detail.entries[1].passages?.chip == "1 passage")
            read = try decode(CollectionPassages.self, try await owner.get("\(path)/passages"))
            #expect([read.entries[0].passages.chip, read.entries[0].passages.sentence]
                == ["1 passage", "1 passage prints, under the document’s heading and dateline."])
            inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(letter)/inspector"))
            #expect(inspector.highlights.map(\.included) == [false, true] && inspector.highlights.map(\.leftOut) == [false, false])
            #expect(inspector.passages?.notFound == false)
            // Deselecting the last stores the none-chosen mark, which prints the heading only, Highlights in body as it was.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(letter)", #"{"highlight": {"id": "\#(found)", "included": false}}"#)
            #expect(detail.entries[1].selectedHighlightIds == [CollectionSelectedPassages.noneChosen.uuidString])
            #expect(detail.entries[1].applyHighlightsOverride == nil && detail.entries[1].passages.map { [$0.chip, $0.sentence] } == ["No passages", none])
            inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(letter)/inspector"))
            #expect(inspector.highlights.map(\.included) == [false, false] && inspector.passages?.sentence == none)
            let page = String(buffer: try await owner.get("\(path)/preview").body)
            #expect(page.contains("Message From Chairman") && !page.contains("Allow me to congratulate you"), "the heading only")
            // Selecting one after none stores it alone, and selecting each, the empty set again.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(letter)", #"{"highlight": {"id": "\#(found)", "included": true}}"#)
            #expect(detail.entries[1].selectedHighlightIds == [found])
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(letter)", #"{"highlight": {"id": "\#(stale)", "included": true}}"#)
            #expect(detail.entries[1].selectedHighlightIds.isEmpty && detail.entries[1].passages?.chip == "2 passages")

            // At Full, its own depth, the 1.0 rule: deselecting the last turns highlights off.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(letter)", #"{"bodyDepthOverride": "full"}"#)
            #expect(detail.entries[1].passages == nil && detail.entries[2].passages != nil)
            for id in [stale, found] {
                detail = try await Self.detail(owner, .patch, "\(path)/entries/\(letter)", #"{"highlight": {"id": "\#(id)", "included": false}}"#)
            }
            #expect(detail.entries[1].selectedHighlightIds.isEmpty && detail.entries[1].applyHighlightsOverride == false)
            inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(letter)/inspector"))
            #expect(inspector.passages == nil && inspector.highlights.allSatisfy { !$0.leftOut })
            #expect(try decode(CollectionPassages.self, try await owner.get("\(path)/passages")).entries.map(\.entryId) == [other])
            inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(other)/inspector"))
            #expect(inspector.passages?.sentence == none)

            // Linked to a saved search, its documents print nothing, so none is at the depth: none is offered or read,
            // and the inspector, which the app does not open on them, gives no passages.
            let search = try await SearchSetTests.saved(owner, "Treaties", "keywords=treaties")
            detail = try await Self.detail(owner, .patch, path, try Self.json(["savedSearchId": search.id]))
            #expect(detail.entries.allSatisfy { $0.passages == nil })
            #expect(try decode(CollectionPassages.self, try await owner.get("\(path)/passages")).entries.isEmpty)
            inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(other)/inspector"))
            #expect(inspector.passages == nil)
            let missing = try await owner.get("\(Self.base)/\(Self.stranger)/passages")
            #expect(missing.status == .notFound && problemCode(missing) == "COLLECTION_NOT_FOUND")
        }
    }

    /// Step 1's lists (L44): each setting a section or a document sets for itself lists them, the outline's order, by
    /// name and value, with the app's count; Clear returns the ones chosen to following, passing over an id no row
    /// holds, as a row deleted since the list was drawn, and refuses Opening, which nothing below the collection sets,
    /// a setting the kit lacks and an id that is none.
    @Test func step1ListsAndClearsTheRowsThatSetTheirOwn() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume], indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Own")
            let path = "\(Self.base)/\(made.id)"
            let heading = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).entryIds[0]
            _ = try await Self.detail(owner, .patch, "\(path)/entries/\(heading)", #"{"text": "Europe"}"#)
            let documents = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1", "d2"])).entryIds
            _ = try await Self.detail(owner, .patch, "\(path)/entries/\(heading)", #"{"includeFootnotesOverride": false}"#)
            _ = try await Self.detail(owner, .patch, "\(path)/entries/\(documents[0])", #"{"includeFootnotesOverride": true}"#)
            var detail = try await Self.detail(owner, .patch, "\(path)/entries/\(documents[1])",
                                               #"{"includeFootnotesOverride": false, "bodyDepthOverride": "index"}"#)
            #expect(detail.ownSettings.map(\.setting) == ["bodyDepth", "footnotes"], "the settings in the kit's order")
            let footnotes = try #require(detail.ownSettings.last)
            #expect(footnotes.count == "3 set their own")
            #expect(footnotes.rows.map(\.entryId) == [heading, documents[0], documents[1]])
            #expect(footnotes.rows.map(\.name) == ["Europe", "1. Telegram From the Embassy in the Soviet Union", "2. Memorandum of Conversation"])
            #expect(footnotes.rows.map(\.value) == ["Off", "On", "Off"])

            detail = try await Self.detail(owner, .post, "\(path)/own-settings/clear",
                                           try Self.json(["setting": "footnotes", "entryIds": [heading, documents[1]]]))
            #expect(detail.entries.map(\.includeFootnotesOverride) == [nil, true, nil])
            #expect(detail.ownSettings.map { "\($0.setting) \($0.count)" } == ["bodyDepth 1 sets its own", "footnotes 1 sets its own"])
            #expect(detail.entries[2].bodyDepthOverride == "index", "another setting stays")

            for (body, field) in [(#"{"setting": "opening", "entryIds": []}"#, "setting"), (#"{"setting": "bogus", "entryIds": []}"#, "setting"),
                                  (#"{"setting": "footnotes", "entryIds": ["nope"]}"#, "entryIds")] {
                let refused = try await owner.send(.post, "\(path)/own-settings/clear", body)
                #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD", "\(field): \(body)")
            }
            detail = try await Self.detail(owner, .post, "\(path)/own-settings/clear",
                                           try Self.json(["setting": "footnotes", "entryIds": [Self.stranger]]))
            #expect(detail.entries.map(\.includeFootnotesOverride) == [nil, true, nil], "an id no row holds is passed over")
        }
    }

    /// The list's Rename is the app's Rename Collection alert (FRUS-Explorer#1831): its Save writes the
    /// name trimmed and stamps the collection, which the list then reads first; a name left empty keeps
    /// the old one, as a name the same once trimmed does, and neither writes; and, unlike the editor's
    /// Name, it files the collection under no project. A collection the user holds none of is not found.
    @Test func aRenameIsTheListsAlert() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            _ = try await Self.made(owner, "Berlin")
            let cuba = try await Self.made(owner, "Cuba")
            // The user then works in a project, which a rename from the list leaves the collection out of.
            _ = try decode(Project.self, try await owner.send(.post, "/api/v1/me/projects", #"{"name": "Cold War"}"#))
            let earlier = "2026-10-01T00:00:00.000Z"
            try fixture.rows.run("UPDATE collections SET last_modified = '\(earlier)'")
            let listed = { () async throws -> [String] in try decode(CollectionList.self, try await owner.get(Self.base)).items.map(\.name) }
            #expect(try await listed() == ["Berlin", "Cuba"], "a tie in the store's order")
            let path = "\(Self.base)/\(cuba.id.lowercased())/rename"

            // Left empty, or the same once trimmed: the old name, and nothing written.
            for name in ["", "   \n", "  Cuba "] {
                let kept = try await Self.detail(owner, .post, path, try Self.json(["name": name]))
                #expect(kept.name == "Cuba" && kept.lastModified == earlier, "\(name.debugDescription)")
            }
            #expect(try await listed() == ["Berlin", "Cuba"])

            // Saved: trimmed and stamped, so first in the list now, and in the projects it was in.
            let renamed = try await Self.detail(owner, .post, path, try Self.json(["name": "\tHavana\n"]))
            #expect(renamed.name == "Havana" && renamed.listName == "Havana")
            #expect(renamed.lastModified == UserStoreDate.text(UserDataFixture.now))
            #expect(renamed.projectIds.isEmpty, "the alert saves without the editor's recordEdit()")
            #expect(try await listed() == ["Havana", "Berlin"])
            // The editor's Name, by contrast, files it under the project worked in.
            let named = try await Self.detail(owner, .patch, "\(Self.base)/\(cuba.id)", #"{"name": "Havana, 1962"}"#)
            #expect(named.name == "Havana, 1962" && named.projectIds.count == 1)

            // Refusals: no name, a null one, another field, and a collection the user holds none of.
            for body in ["{}", #"{"name": null}"#] {
                let refused = try await owner.send(.post, path, body)
                #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD", "\(body)")
            }
            let unknown = try await owner.send(.post, path, #"{"name": "Bonn", "note": "A note"}"#)
            #expect(unknown.status == .badRequest && problemCode(unknown) == "UNKNOWN_FIELD")
            let missing = try await owner.send(.post, "\(Self.base)/\(Self.stranger)/rename", #"{"name": "Bonn"}"#)
            #expect(missing.status == .notFound && problemCode(missing) == "COLLECTION_NOT_FOUND")
            #expect(try decode(CollectionDetail.self, try await owner.get("\(Self.base)/\(cuba.id)")).name == "Havana, 1962")
        }
    }

    /// The list's Duplicate is the app's copy: "copy" after the name, every entry and field copied under
    /// new ids, among them the title page's project stamp and the query log, which the app's copy dropped
    /// before FRUS-Explorer#1996 (#2029's hand-over), and format 8's facts; and each entry's headnote draft
    /// copied for it and a document's own summary left shared.
    @Test func aDuplicateIsTheAppsCopy() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Original")
            let path = "\(Self.base)/\(made.id)"
            _ = try await Self.detail(owner, .patch, path, #"{"subtitle": "A reader", "includeProjectProvenance": true, "includeMethodAppendix": true, "includeColophon": true, "tocStyle": "headerAndDateline"}"#)
            let detail = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1", "d2"])).collection
            let draft = "D2AF0000-0000-4000-8000-000000000001"
            try fixture.rows.addSummary(draft, documentId: "d1", responseText: "A draft.", isHeadnoteDraft: true)
            try fixture.rows.run("UPDATE collection_entries SET headnote_summary_id = '\(draft)', include_headnote = 1 WHERE id = '\(detail.entries[0].id)'")
            // Format 8's facts as an import writes them, which S33a's routes and S33e's set.
            try fixture.rows.run("""
                UPDATE collections SET citation_style = 'turabian', opening = 'volumeHeading', labels_json = '{"contents":"Letters"}',
                    default_include_related_documents = 1, document_break = 'runOn', page_numbers_in_word = 1 WHERE upper(id) = upper('\(made.id)')
                """)
            try fixture.rows.run("UPDATE collection_entries SET date_line = 'Washington, June 4, 1961', headnote_default = 1 WHERE upper(id) = upper('\(detail.entries[1].id)')")

            let response = try await owner.send(.post, "\(path)/duplicate", "{}")
            #expect(response.status == .created)
            let copy = try decode(CollectionDetail.self, response)
            #expect(copy.name == "Original copy" && copy.id != made.id && copy.subtitle == "A reader")
            #expect(copy.includeColophon && copy.includeProjectProvenance && copy.includeMethodAppendix && copy.tocStyle == "headerAndDateline")
            #expect(try fixture.rows.firstRow("""
                SELECT citation_style, opening, labels_json, default_include_related_documents, document_break, page_numbers_in_word
                    FROM collections WHERE upper(id) = upper(?)
                """, [copy.id]) == ["turabian", "volumeHeading", #"{"contents":"Letters"}"#, "1", "runOn", "1"])
            #expect(try fixture.rows.column("""
                SELECT coalesce(date_line, '-') || ' ' || coalesce(headnote_default, '-') FROM collection_entries
                    WHERE upper(collection_id) = upper(?) ORDER BY sort_order
                """, [.text(copy.id)]) == ["- -", "Washington, June 4, 1961 1"])
            #expect(copy.entries.map(\.documentId) == ["d1", "d2"] && Set(copy.entries.map(\.id)).isDisjoint(with: detail.entries.map(\.id)))
            let copiedDraft = try #require(copy.entries[0].headnoteSummaryId)
            #expect(copiedDraft != draft && copy.entries[0].includeHeadnote == true)
            #expect(try fixture.rows.column("SELECT response_text FROM summaries WHERE is_headnote_draft = 1 ORDER BY id") .count == 2)
            // Deleting the original takes its draft, and leaves the copy's.
            #expect(try await owner.send(.delete, path).status == .noContent)
            #expect(try fixture.rows.column("SELECT id FROM summaries WHERE is_headnote_draft = 1") == [copiedDraft])

            // An unnamed collection's copy is "Untitled Collection copy".
            _ = try await Self.detail(owner, .patch, "\(Self.base)/\(copy.id)", #"{"name": ""}"#)
            let untitled = try decode(CollectionDetail.self, try await owner.send(.post, "\(Self.base)/\(copy.id)/duplicate", "{}"))
            #expect(untitled.name == "Untitled Collection copy")
        }
    }

    /// Each entry says what its delete would take of the reader's, which its row asks about first, as the
    /// app's `CollectionEntryDeletion.holding` reads it since FRUS-Explorer#1941: a note block's text, never
    /// spaces alone; a heading's section defaults, its headnote default among them (L43); a document's
    /// headnote draft, or its own settings, a date line (L43) and a headnote that names a document's own
    /// summary among them; and nothing for an empty block, a heading with no defaults, a document at its
    /// defaults or an apparatus block.
    @Test func eachEntrySaysWhatItsDeleteWouldTake() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Held")
            let path = "\(Self.base)/\(made.id)"
            _ = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            _ = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "prose"}"#)
            _ = try await Self.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "bibliography"}"#)
            var detail = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1", "d2", "d3"])).collection
            /// Each entry, by its kind or its document, and what it holds.
            func held(_ detail: CollectionDetail) -> [String: String] {
                Dictionary(uniqueKeysWithValues: detail.entries.map { ($0.kind == "document" ? $0.documentId : $0.kind, $0.holds ?? "nothing") })
            }
            func entry(_ key: String) throws -> String {
                try #require(detail.entries.first { ($0.kind == "document" ? $0.documentId : $0.kind) == key }).id
            }
            #expect(held(detail) == ["heading": "nothing", "prose": "nothing", "generated": "nothing", "d1": "nothing", "d2": "nothing", "d3": "nothing"])

            // A note block's text, spaces and line breaks alone being none.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("prose"))", #"{"text": " \n\t", "runs": null}"#)
            #expect(held(detail)["prose"] == "nothing")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("prose"))", #"{"text": "Read these together.", "runs": null}"#)
            #expect(held(detail)["prose"] == "noteBlockText")

            // A heading's section default, and none once it is Default again.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("heading"))", #"{"includeRelatedDocuments": true}"#)
            #expect(held(detail)["heading"] == "sectionDefaults")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("heading"))", #"{"includeRelatedDocuments": null}"#)
            #expect(held(detail)["heading"] == "nothing")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("heading"))", #"{"headnoteDefault": false}"#)
            #expect(held(detail)["heading"] == "sectionDefaults", "a headnote default set to Off is set")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("heading"))", #"{"headnoteDefault": null}"#)
            #expect(held(detail)["heading"] == "nothing")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("heading"))", #"{"bodyDepthOverride": "index"}"#)
            #expect(held(detail)["heading"] == "sectionDefaults")
            // A date line alone, kept after its title was cleared, and spaces alone none.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("d1"))", #"{"dateLine": "  "}"#)
            #expect(held(detail)["d1"] == "nothing")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("d1"))", #"{"dateLine": "Moscow"}"#)
            #expect(held(detail)["d1"] == "documentSettings")
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("d1"))", #"{"dateLine": ""}"#)

            // A document's title, its headnote draft, and a headnote that names the document's own summary.
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("d1"))", #"{"titleOverride": "The telegram"}"#)
            detail = try await Self.detail(owner, .put, "\(path)/entries/\(try entry("d2"))/headnote", #"{"text": "Mine."}"#)
            let own = "D2AF0000-0000-4000-8000-000000000003"
            try fixture.rows.addSummary(own, documentId: "d3", responseText: "The document's own.")
            try fixture.rows.run("UPDATE collection_entries SET headnote_summary_id = '\(own.lowercased())' WHERE id = '\(try entry("d3"))'")
            detail = try decode(CollectionDetail.self, try await owner.get(path))
            #expect(held(detail) == ["heading": "sectionDefaults", "prose": "noteBlockText", "generated": "nothing",
                                     "d1": "documentSettings", "d2": "documentHeadnote", "d3": "documentSettings"])
        }
    }

    /// What the server's own code adds around the app's rules: a text a collection or an entry keeps is
    /// refused with U+0000, where SQLite's text ends, or past a note's limit; null clears a note, a
    /// subtitle, an author line or a title override, and is refused for a field that cannot be none;
    /// Summary only, set field by field, is refused where Summaries' card is, and a depth held
    /// stands; an entry a newer build wrote does not move; an add after the highest position an edited
    /// import can leave renumbers the entries first, where the app's arithmetic would trap; and a
    /// duplicate leaves out a draft the server cannot read rather than share it.
    @Test func theServerRefusesWhatItCannotKeepAndAddsPastAnyPosition() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Edges")
            let path = "\(Self.base)/\(made.id)"
            let d1 = try #require(try await Self.edit(owner, "\(path)/documents", try Self.documents(["d1"])).entryIds.first)
            let heading = try #require(try await Self.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).entryIds.first)

            // U+0000, and a text past a note's limit.
            let nul = "Intro" + String(decoding: [0], as: UTF8.self) + "duction"
            let long = String(repeating: "a", count: UserDataServices.noteTextLimit + 1)
            for (method, target, body): (HTTPRequest.Method, String, String) in [
                (.post, Self.base, try Self.json(["name": nul])), (.patch, path, try Self.json(["name": nul])),
                (.post, "\(path)/rename", try Self.json(["name": nul])), (.post, "\(path)/rename", try Self.json(["name": long])),
                (.patch, path, try Self.json(["subtitle": nul])), (.patch, path, try Self.json(["authorLine": long])),
                (.patch, "\(path)/entries/\(heading)", try Self.json(["text": nul])),
                (.patch, "\(path)/entries/\(heading)", try Self.json(["text": long])),
                (.patch, "\(path)/entries/\(d1)", try Self.json(["titleOverride": nul])),
            ] {
                let refused = try await owner.send(method, target, body)
                #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD", "\(target) \(body.prefix(40))")
            }

            // Null clears what can be none, and is refused for what cannot.
            _ = try await Self.detail(owner, .patch, path, #"{"subtitle": "A reader", "note": "Kept", "authorLine": "J. Doe"}"#)
            let cleared = try await Self.detail(owner, .patch, path, #"{"subtitle": null, "note": null, "authorLine": null}"#)
            #expect(cleared.subtitle == nil && cleared.note == nil && cleared.authorLine == nil)
            _ = try await Self.detail(owner, .patch, "\(path)/entries/\(d1)", #"{"titleOverride": "The telegram"}"#)
            let untitled = try await Self.detail(owner, .patch, "\(path)/entries/\(d1)", #"{"titleOverride": null}"#)
            #expect(untitled.entries.first { $0.id == d1 }?.titleOverride == nil)
            for (target, body) in [(path, #"{"name": null}"#), (path, #"{"includeColophon": null}"#),
                                   (path, #"{"defaultBodyDepth": null}"#), ("\(path)/entries/\(heading)", #"{"text": null}"#)] {
                let refused = try await owner.send(.patch, target, body)
                #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD", "\(body)")
            }

            // Summary only, field by field, where Summaries' card is offered; a depth held stands.
            for (target, body) in [(path, #"{"defaultBodyDepth": "summaryOnly"}"#),
                                   ("\(path)/entries/\(d1)", #"{"bodyDepthOverride": "summaryOnly"}"#)] {
                let refused = try await owner.send(.patch, target, body)
                #expect(refused.status == .conflict && problemCode(refused) == "DEPTH_NOT_OFFERED", "\(body)")
            }
            try fixture.rows.addSummary("D2AF0000-0000-4000-8000-0000000000A1", documentId: "d1", responseText: "A summary.",
                                        isHeadnoteDraft: false)
            let summarized = try await Self.detail(owner, .patch, path, #"{"defaultBodyDepth": "summaryOnly"}"#)
            #expect(summarized.defaultBodyDepth == "summaryOnly" && summarized.bodyDepths == ["full", "summaryOnly", "index", "selectedPassages"])
            let overridden = try await Self.detail(owner, .patch, "\(path)/entries/\(d1)", #"{"bodyDepthOverride": "summaryOnly"}"#)
            #expect(overridden.entries.first { $0.id == d1 }?.bodyDepthOverride == "summaryOnly")
            try fixture.rows.run("DELETE FROM summaries")
            #expect(try await Self.detail(owner, .patch, path, #"{"defaultBodyDepth": "summaryOnly"}"#).defaultBodyDepth == "summaryOnly",
                    "the depth the collection holds stands")

            // An entry a newer build wrote stays where it is.
            try fixture.rows.run("UPDATE collection_entries SET kind = 'timeline' WHERE id = '\(heading)'")
            let moved = try await owner.send(.post, "\(path)/move", try Self.json(["entryId": heading, "before": d1]))
            #expect(moved.status == .conflict && problemCode(moved) == "ENTRY_NOT_SUPPORTED")

            // An add after the highest position an edited import can leave renumbers the entries first.
            try fixture.rows.run("UPDATE collection_entries SET sort_order = 9223372036854775807 WHERE id = '\(d1)'")
            let appended = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d2"]))
            #expect(appended.collection.entries.map(\.sortOrder) == [0, 1, 2])
            #expect(appended.collection.entries.map(\.id) == [heading, d1] + appended.entryIds)

            // A duplicate leaves out a draft it cannot read rather than share it.
            let draft = "D2AF0000-0000-4000-8000-0000000000A2"
            try fixture.rows.addSummary(draft, documentId: "d2", responseText: "A draft.", isHeadnoteDraft: true)
            try fixture.rows.run("UPDATE summaries SET prompt_id = 'not a prompt' WHERE id = '\(draft)'")
            try fixture.rows.run("UPDATE collection_entries SET headnote_summary_id = '\(draft)' WHERE id = '\(appended.entryIds[0])'")
            let copy = try decode(CollectionDetail.self, try await owner.send(.post, "\(path)/duplicate", "{}"))
            #expect(copy.entries.map(\.documentId).suffix(2) == ["d1", "d2"] && copy.entries.last?.headnoteSummaryId == nil)
            #expect(try fixture.rows.column("SELECT id FROM summaries WHERE is_headnote_draft = 1") == [draft], "the original keeps its own")
        }
    }

    /// The Research rail lists the collections that hold a document among their documents, by the name
    /// each row prints; and two users' collections stay apart, live behind the proxy.
    @Test func theRailListsADocumentsCollectionsAndEachUsersAreTheirsAlone() async throws {
        let fixture = try await UserDataFixture(auth: .header, trustedProxies: SignInTests.loopback)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.live) { client in
            let alice = Browser(client: client, user: "alice")
            let bob = Browser(client: client, user: "bob")
            let zebra = try await Self.made(alice, "zebra")
            let apple = try await Self.made(alice, "Apple")
            let untitled = try await Self.made(alice, "Later")
            _ = try await Self.detail(alice, .patch, "\(Self.base)/\(untitled.id)", #"{"name": ""}"#)
            for collection in [zebra, apple, untitled] {
                _ = try await Self.edit(alice, "\(Self.base)/\(collection.id)/documents", try Self.documents(["d1"]))
            }
            let rail = try decode(DocumentCollections.self, try await alice.get("/api/v1/me/volumes/\(Self.volume)/documents/d1/collections"))
            #expect(rail.items.map(\.listName) == ["Apple", "Untitled Collection", "zebra"], "by the name each row prints, case aside")
            #expect(try decode(DocumentCollections.self, try await bob.get("/api/v1/me/volumes/\(Self.volume)/documents/d1/collections")).items.isEmpty)
            #expect(try decode(CollectionList.self, try await bob.get(Self.base)).total == 0)
            for (method, path) in [(HTTPRequest.Method.get, "\(Self.base)/\(zebra.id)"), (.patch, "\(Self.base)/\(zebra.id)"),
                                   (.delete, "\(Self.base)/\(zebra.id)"), (.post, "\(Self.base)/\(zebra.id)/duplicate"),
                                   (.post, "\(Self.base)/\(zebra.id)/rename"), (.post, "\(Self.base)/\(zebra.id)/blocks")] {
                let body: String? = switch method {
                case .patch: #"{"name": "Mine"}"#
                case .post: path.hasSuffix("blocks") ? #"{"kind": "heading"}"# : path.hasSuffix("rename") ? #"{"name": "Mine"}"# : "{}"
                default: nil
                }
                let response = method == .get ? try await bob.get(path) : try await bob.send(method, path, body)
                #expect(response.status == .notFound && problemCode(response) == "COLLECTION_NOT_FOUND", "\(method) \(path)")
            }
            #expect(try decode(CollectionDetail.self, try await alice.get("\(Self.base)/\(zebra.id)")).name == "zebra")
        }
    }
}
