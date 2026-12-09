// Collections and their editor through the API (PLAN's S18d): a collection is made, listed, changed
// and deleted as the app's editor and Collections list do; its sections nest three deep by the kit's
// outline, moved, indented, outdented and deleted as the editors do; documents, note blocks, apparatus
// and frozen excerpts are added as the app adds them; the presets are the kit's six recipes, Summaries
// with overview offered only where a summary is stored; Sort by Date orders by the index's days; the inspector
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

    /// New Collection names it, trimmed and never empty, in the project the user works in; the list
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
            #expect(!berlin.summariesAvailable && berlin.bodyDepths == ["full", "index"])
            #expect(berlin.presets.map(\.id) == ["fullTextAsPrinted", "fullTextWithAnnotations", "citationsWithNotes", "citationsWithSourceNotes",
                                                 "fullTextWithEverything"], "Summaries only with summaries")

            // In the project the user works in, from creation and from an edit of its own fields.
            let project = try decode(Project.self, try await owner.send(.post, "/api/v1/me/projects", #"{"name": "Cold War"}"#))
            let cuba = try await Self.made(owner, "Cuba")
            #expect(cuba.projectIds == [project.id])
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

            // Refusals.
            // Selected passages, the kit's fourth depth, is refused until S33d fills it (FRUS-Explorer#2069).
            for (body, code) in [(#"{"defaultBodyDepth": "most"}"#, "INVALID_FIELD"), (#"{"defaultBodyDepth": "selectedPassages"}"#, "INVALID_FIELD"),
                                 (#"{"tocStyle": "list"}"#, "INVALID_FIELD"),
                                 (#"{"summaryPromptId": "\#(Self.stranger)"}"#, "INVALID_FIELD"), (#"{"colour": "red"}"#, "UNKNOWN_FIELD"),
                                 (#"{"introductionText": "Runs?"}"#, "INVALID_FIELD")] {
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
            // The pin's other four blocks are S33b's, which prints them (PLAN's S32a): the Add menu offers 1.0's five.
            for type in ["documentsCited", "abbreviations", "archivalFilesCited", "noteOnTheText"] {
                let later = try await owner.send(.post, "\(path)/blocks", #"{"generatedBlockType": "\#(type)"}"#)
                let detail = try decode(APIProblem.Body.self, later).detail
                #expect(later.status == .badRequest && problemCode(later) == "INVALID_FIELD", "\(type)")
                #expect(detail.hasSuffix("is no apparatus block: bibliography, chronology, archivalSources, personsIndex, thematicIndex."), "\(detail)")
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
            #expect(try decode(CollectionList.self, try await owner.get(Self.base)).items.first?.isSmart == true)
        }
    }

    /// A preset writes its recipe's fields and adds the apparatus it calls for that the collection does
    /// not carry, at each type's place; Summaries, and Summary only, are offered once a document of
    /// the collection has a summary stored; and Sort by Date orders the documents by the index's days,
    /// across the collection or within each section, every other entry staying put.
    @Test func presetsAndSortByDateAreTheAppsOverTheIndex() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await Self.made(owner, "Reader")
            let path = "\(Self.base)/\(made.id)"
            _ = try await Self.edit(owner, "\(path)/documents", try Self.documents(["d2", "d1"]))
            let annotated = try await Self.detail(owner, .post, "\(path)/preset", #"{"preset": "fullTextWithAnnotations"}"#)
            #expect(annotated.defaultBodyDepth == "full" && !annotated.includeFootnotes && annotated.includeSourceNote)
            #expect(annotated.includeNotes && annotated.applyHighlights && annotated.defaultIncludeHeadnote && !annotated.includeWordCloud)
            #expect(annotated.tocStyle == "headerAndDateline")
            #expect(annotated.presets.filter(\.active).map(\.id) == ["fullTextWithAnnotations"], "no two templates write the same fields")
            #expect(Self.outline(annotated) == ["generated:chronology@0", "document:d2@0", "document:d1@0", "generated:personsIndex@0"])
            let again = try await Self.detail(owner, .post, "\(path)/preset", #"{"preset": "fullTextWithEverything"}"#)
            #expect(Self.outline(again) == ["generated:chronology@0", "document:d2@0", "document:d1@0", "generated:personsIndex@0",
                                            "generated:bibliography@0", "generated:archivalSources@0", "generated:thematicIndex@0"],
                    "only the blocks it does not carry")
            #expect(again.presets.filter(\.active).map(\.id) == ["fullTextWithEverything"])
            let summaries = try await owner.send(.post, "\(path)/preset", #"{"preset": "summaries"}"#)
            #expect(summaries.status == .conflict && problemCode(summaries) == "PRESET_NOT_OFFERED")
            #expect(try problem(summaries, .conflict).detail
                    == "Summaries composes a summary of each document, and none of this collection's documents has one stored.")
            let retired = try await owner.send(.post, "\(path)/preset", #"{"preset": "briefingPacket"}"#)
            #expect(retired.status == .badRequest && problemCode(retired) == "INVALID_FIELD", "the four templates before L25 are gone")

            // A summary of one of its documents offers both.
            try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000001", documentId: "d1", responseText: "A summary.")
            let summarized = try decode(CollectionDetail.self, try await owner.get(path))
            #expect(summarized.summariesAvailable && summarized.bodyDepths == ["full", "summaryOnly", "index"])
            #expect(summarized.presets.map(\.id) == ["fullTextAsPrinted", "fullTextWithAnnotations", "summaries", "citationsWithNotes",
                                                     "citationsWithSourceNotes", "fullTextWithEverything"])
            let overview = try await Self.detail(owner, .post, "\(path)/preset", #"{"preset": "summaries"}"#)
            #expect(overview.defaultBodyDepth == "summaryOnly" && overview.includeNotes && overview.includeWordCloud)
            #expect(!overview.defaultIncludeHeadnote && !overview.applyHighlights, "a summary-only template leaves highlights off (L25)")

            // Sort by Date: d1 (9 November 1960) before d2 (10 November), the apparatus where it was.
            let sorted = try await Self.detail(owner, .post, "\(path)/sort", #"{"scope": "wholeCollection"}"#)
            #expect(Self.outline(sorted).prefix(3) == ["generated:chronology@0", "document:d1@0", "document:d2@0"])
            #expect(sorted.entries[1].dateISO == "1960-11-09" && sorted.entries[2].dateISO == "1960-11-10")
            // Within sections: a heading between them keeps each in its run.
            // A heading added lands before the back matter, the four blocks the collection ends with (FRUS-Explorer#2029).
            let heading = try await Self.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            #expect(Self.outline(heading.collection).prefix(4) == ["generated:chronology@0", "document:d1@0", "document:d2@0", "heading:@1"])
            var detail = try await Self.detail(owner, .post, "\(path)/move", try Self.json(["entryId": heading.entryIds[0],
                                                                                       "before": try Self.entryId(sorted, "d2")]))
            detail = try await Self.detail(owner, .post, "\(path)/move", try Self.json(["entryId": try Self.entryId(detail, "d1"),
                                                                                   "before": nil]))
            #expect(Self.outline(detail).filter { !$0.hasPrefix("generated") } == ["heading:@1", "document:d2@1", "document:d1@1"])
            let within = try await Self.detail(owner, .post, "\(path)/sort", #"{"scope": "withinSections"}"#)
            #expect(Self.outline(within).filter { !$0.hasPrefix("generated") } == ["heading:@1", "document:d1@1", "document:d2@1"])
            let refused = try await owner.send(.post, "\(path)/sort", #"{"scope": "byTitle"}"#)
            #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD")
        }
    }

    /// The inspector shows a document's notes and highlights with what the entry includes, and writes
    /// an inclusion as the app's does: deselecting one stores the rest, selecting all is the empty set
    /// again, and deselecting the last turns the override off; each override shows what it resolves to
    /// at Default, a section's default first; and a section heading's inspector is its defaults.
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
            #expect(inspector.notes.allSatisfy(\.included) && inspector.highlights.map(\.id) == highlights)
            #expect(inspector.resolved?.highlights == false && inspector.resolved?.notes == true && inspector.resolved?.bodyDepth == "full")
            #expect(inspector.derivedTitle?.isEmpty == false && inspector.excerpts.isEmpty)
            let section = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(heading)/inspector"))
            #expect(section.kind == "heading" && section.sectionTitle == "Untitled section" && section.resolved == nil)

            // A section default, which the document's Default resolves to.
            _ = try await Self.detail(owner, .patch, "\(path)/entries/\(heading)", #"{"applyHighlightsOverride": true, "bodyDepthOverride": "index"}"#)
            inspector = try decode(EntryInspector.self, try await owner.get("\(path)/entries/\(document)/inspector"))
            #expect(inspector.resolved?.highlights == true && inspector.resolved?.bodyDepth == "index")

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
            let passages = try await owner.send(.patch, "\(path)/entries/\(document)", #"{"bodyDepthOverride": "selectedPassages"}"#)
            #expect(passages.status == .badRequest && problemCode(passages) == "INVALID_FIELD", "Selected passages, S33d's")
            let headnoteOnHeading = try await owner.send(.patch, "\(path)/entries/\(heading)", #"{"includeHeadnote": true}"#)
            #expect(headnoteOnHeading.status == .badRequest, "a section has no headnote default")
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
            // Format 8's facts, which no route sets before S33a, as an import writes them.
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
    /// spaces alone; a heading's section defaults; a document's headnote draft, or its own settings, a
    /// headnote that names a document's own summary among them; and nothing for an empty block, a heading
    /// with no defaults, a document at its defaults or an apparatus block.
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
            detail = try await Self.detail(owner, .patch, "\(path)/entries/\(try entry("heading"))", #"{"bodyDepthOverride": "index"}"#)
            #expect(held(detail)["heading"] == "sectionDefaults")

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
            #expect(summarized.defaultBodyDepth == "summaryOnly" && summarized.bodyDepths == ["full", "summaryOnly", "index"])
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
