// Saved templates and Same Settings for Others… through the API (PLAN's S33f), on either store: a template is step 1's
// seven under a name (L47), saved from a collection, listed in the kit's order, chosen in another collection as one of
// the six is, renamed, deleted and saved again under its id, each with the kit's line or refusal, and each user's alone;
// a template saved here travels in the research data export, which the kit's import plan, the app's Import from JSON…,
// reads back whole; and a document's eight settings go to the documents chosen and nothing else, with Undo.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionTemplateTests {
    static let base = CollectionTests.base
    static let templates = "/api/v1/me/collection-templates"
    static let stranger = CollectionTests.stranger

    /// A new collection's seven, the volume's heading leading (decision 159): none of the six's.
    static let new = CollectionDocumentSettings(opening: .volumeHeading, bodyDepth: .full, footnotes: true, sourceNote: false,
                                                notes: true, highlights: false, headnotes: false)

    /// *Save Template*'s answer, checked to be a template made at the address it names.
    static func save(_ browser: Browser, _ name: String, from collection: String,
                     sourceLocation: SourceLocation = #_sourceLocation) async throws -> CollectionTemplateSave {
        let response = try await browser.send(.post, templates, try CollectionTests.json(["name": name, "collection": collection]))
        #expect(response.status == .created, "\(String(buffer: response.body))", sourceLocation: sourceLocation)
        let saved = try decode(CollectionTemplateSave.self, response)
        #expect(response.headers[.location] == "\(templates)/\(saved.template.id)", sourceLocation: sourceLocation)
        return saved
    }

    static func body<Value: Encodable>(_ key: String, _ value: Value) throws -> String {
        String(decoding: try JSONEncoder().encode([key: value]), as: UTF8.self)
    }

    /// Save as Template… keeps a collection's seven under the name typed, trimmed, stamped now, as the export's record of
    /// a template, which the import writes for a Mac's; the collection then lists it in force, names it on step 1's row and
    /// refuses to save the seven again, with the kit's line, as it does where one of the six has them. Another collection
    /// chooses it by its id as one of the six, with the kit's line and Undo's fields; the list is in the kit's order; a
    /// rename writes the name trimmed; a delete says the kit's line and gives what its Undo saves again, under its id,
    /// made when it was first made; and every collection keeps the settings it has. Another user's template is none of
    /// theirs.
    @Test(arguments: UserStoreKind.available) func aTemplateIsSavedListedChosenRenamedDeletedAndSavedAgain(_ kind: UserStoreKind) async throws {
        let fixture = try await AddDocumentsFixture(kind: kind)
        defer { fixture.test.close() }
        let store = fixture.test.store
        try fixture.test.rows.addUser("reader")
        let theirs = CollectionTemplateRoutes.made(name: "Theirs", documents: Self.new, at: UserDataFixture.now)
        try store.addResearchRow(CollectionTemplateRoutes.table, MacImport.template(theirs).values, for: "reader", outsideSearch: true)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let mine = try await CollectionTests.made(owner, "Mine")
            let path = "\(Self.base)/\(mine.id)"
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            let fresh = try decode(CollectionDetail.self, try await owner.get(path))
            #expect(fresh.savedTemplates.isEmpty && fresh.saveRefusal == nil, "a new collection's seven are none of the six's")
            let none = try decode(CollectionTemplateList.self, try await owner.get(Self.templates))
            #expect(none.total == 0 && none.items.isEmpty, "another user's template is none of theirs")

            // Saved under the name trimmed, stamped now, with the kit's line in the server's words.
            let saved = try await Self.save(owner, "  Briefing \n", from: mine.id)
            let briefing = saved.template
            #expect(briefing.name == "Briefing" && briefing.documents == CollectionTemplateDocuments(Self.new))
            #expect(briefing.line == CollectionSavedTemplates.documentsLine(Self.new)
                    && briefing.line == "Full text · footnotes · notes · the volume’s heading leads")
            #expect(briefing.createdAt == UserStoreDate.text(UserDataFixture.now) && briefing.lastModified == briefing.createdAt)
            #expect(saved.sentence == "Saved Briefing. It is listed here for every collection on this server.")
            #expect(saved.sentence == CollectionSavedTemplates.savedSentence(name: "Briefing")
                .replacingOccurrences(of: CollectionWords.templateDevices, with: " on this server."), "the kit's line, its devices this server")
            #expect(CollectionWords.templateSaved(name: "On each, of you") == "Saved On each, of you. It is listed here for every collection on this server.")
            #expect(saved.collection.savedTemplates == [.init(id: briefing.id, name: "Briefing", line: briefing.line, active: true)])
            #expect(saved.collection.documentsSummary == "Briefing" && saved.collection.documentsDifferences == nil)
            // Stored as the export's record of a template, as the import writes a Mac's.
            let row = try #require(try store.researchRow(CollectionTemplateRoutes.table, id: briefing.id, of: "owner"))
            let record = try CollectionTemplateRoutes.record(row)
            #expect(record.id.uuidString == briefing.id && record.name == "Briefing" && record.opening == "volumeHeading" && record.bodyDepth == "full")
            #expect(record.includeFootnotes && !record.includeSourceNote && record.includeNotes && !record.applyHighlights && !record.includeHeadnotes)
            #expect(record.createdAt == UserDataFixture.now && record.lastModified == UserDataFixture.now)
            let refusal = "Briefing already has these settings. Change one to save a template of your own."
            #expect(saved.collection.saveRefusal == refusal
                    && saved.collection.saveRefusal == CollectionSavedTemplates.saveRefusal(for: Self.new, saved: [record.savedTemplate]))

            // The seven again are refused with the kit's line; so are a name empty once trimmed, a field it does not take,
            // and a collection the user does not hold.
            let again = try await owner.send(.post, Self.templates, try CollectionTests.json(["name": "Other", "collection": mine.id]))
            #expect(again.status == .conflict && problemCode(again) == "TEMPLATE_REFUSED")
            #expect(try problem(again, .conflict).detail == refusal)
            for (body, status, code) in [
                (try CollectionTests.json(["name": " \n ", "collection": mine.id]), HTTPResponse.Status.badRequest, "INVALID_FIELD"),
                (try CollectionTests.json(["name": "A\u{0}B", "collection": mine.id]), .badRequest, "INVALID_FIELD"),
                (try CollectionTests.json(["name": "Other"]), .badRequest, "INVALID_FIELD"),
                (try CollectionTests.json(["name": "Other", "collection": mine.id, "preset": "summaries"]), .badRequest, "UNKNOWN_FIELD"),
                (try CollectionTests.json(["name": "Other", "collection": Self.stranger]), .notFound, "COLLECTION_NOT_FOUND"),
            ] {
                let refused = try await owner.send(.post, Self.templates, body)
                #expect(refused.status == status && problemCode(refused) == code, "\(body)")
            }

            // Where one of the six has the seven, the refusal names it, and the saved template is not in force.
            let printed = try decode(CollectionTemplateChoice.self,
                                     try await owner.send(.post, "\(path)/preset", #"{"preset": "fullTextAsPrinted"}"#)).collection
            #expect(printed.saveRefusal == "Full text as printed already has these settings. Change one to save a template of your own.")
            #expect(printed.savedTemplates.map(\.active) == [false] && printed.documentsSummary == "Full text as printed")

            // Another collection chooses it by its id, as one of the six: its seven written, with the kit's line and the
            // fields Undo writes back.
            let other = try await CollectionTests.made(owner, "Other")
            let otherPath = "\(Self.base)/\(other.id)"
            let outline = try decode(CollectionTemplateChoice.self,
                                     try await owner.send(.post, "\(otherPath)/preset", #"{"preset": "citationsWithNotes"}"#)).collection
            #expect(outline.savedTemplates.map(\.active) == [false])
            let chosen = try decode(CollectionTemplateChoice.self,
                                    try await owner.send(.post, "\(otherPath)/preset", try CollectionTests.json(["template": briefing.id.lowercased()])))
            #expect(chosen.sentence == CollectionPreset.citationsWithNotes.documents.changeSentence(to: Self.new))
            #expect(chosen.collection.savedTemplates.map(\.active) == [true] && chosen.collection.documentsSummary == "Briefing")
            #expect(chosen.collection.opening == "volumeHeading" && chosen.collection.defaultBodyDepth == "full" && chosen.collection.includeFootnotes)
            #expect(chosen.before.defaultBodyDepth == "index" && chosen.before.opening == "citation")
            for (body, status, code) in [
                (try CollectionTests.json(["template": theirs.id.uuidString]), HTTPResponse.Status.notFound, "TEMPLATE_NOT_FOUND"),
                (try CollectionTests.json(["template": "not-a-template"]), .notFound, "TEMPLATE_NOT_FOUND"),
                (try CollectionTests.json(["template": briefing.id, "preset": "summaries"]), .badRequest, "INVALID_FIELD"),
                ("{}", .badRequest, "INVALID_FIELD"),
            ] {
                let refused = try await owner.send(.post, "\(otherPath)/preset", body)
                #expect(refused.status == status && problemCode(refused) == code, "\(body)")
            }
            let undone = try await CollectionTests.detail(owner, .post, "\(otherPath)/preset/undo", try Self.body("before", chosen.before))
            #expect(undone.defaultBodyDepth == "index" && undone.savedTemplates.map(\.active) == [false])

            // A second template, of other seven, listed by name as the Finder sorts names, then by id.
            _ = try await CollectionTests.detail(owner, .patch, otherPath, #"{"applyHighlights": true}"#)
            let alpha = try await Self.save(owner, "alpha", from: other.id).template
            let listed = try decode(CollectionTemplateList.self, try await owner.get(Self.templates))
            #expect(listed.total == 2 && listed.items.map(\.name) == ["alpha", "Briefing"])
            #expect(listed.items.map(\.id) == [alpha.id, briefing.id])
            let query = try await owner.get("\(Self.templates)?sort=name")
            #expect(query.status == .badRequest && problemCode(query) == "UNKNOWN_PARAMETER")

            // Renamed: the name trimmed. Every collection keeps the settings it has.
            let renamed = try decode(CollectionTemplateItem.self,
                                     try await owner.send(.post, "\(Self.templates)/\(briefing.id)/rename", #"{"name": " Brief "}"#))
            #expect(renamed.id == briefing.id && renamed.name == "Brief" && renamed.documents == briefing.documents)
            #expect(try decode(CollectionDetail.self, try await owner.get(path)).savedTemplates.first { $0.id == briefing.id }?.name == "Brief")
            for (id, body, status, code) in [
                (briefing.id, #"{"name": "  "}"#, HTTPResponse.Status.badRequest, "INVALID_FIELD"),
                (briefing.id, #"{"name": "B", "colour": "red"}"#, .badRequest, "UNKNOWN_FIELD"),
                (theirs.id.uuidString, #"{"name": "Mine now"}"#, .notFound, "TEMPLATE_NOT_FOUND"),
                (Self.stranger, #"{"name": "B"}"#, .notFound, "TEMPLATE_NOT_FOUND"),
            ] {
                let refused = try await owner.send(.post, "\(Self.templates)/\(id)/rename", body)
                #expect(refused.status == status && problemCode(refused) == code, "\(id) \(body)")
            }

            // Deleted, with the kit's line and what its Undo saves again; the collection that chose it keeps its seven.
            let deleted = try decode(CollectionTemplateDeletion.self, try await owner.send(.delete, "\(Self.templates)/\(briefing.id)"))
            #expect(deleted.sentence == "Deleted Brief. Every collection keeps the settings it has."
                    && deleted.sentence == CollectionSavedTemplates.deletedSentence(name: "Brief"))
            #expect(deleted.restore == CollectionTemplateRestore(name: "Brief", documents: briefing.documents, createdAt: briefing.createdAt))
            let kept = try decode(CollectionDetail.self, try await owner.get(path))
            #expect(kept.documentsSummary == "Full text as printed" && kept.savedTemplates.map(\.name) == ["alpha"])
            for (method, address) in [(HTTPRequest.Method.delete, "\(Self.templates)/\(briefing.id)"),
                                      (.delete, "\(Self.templates)/\(theirs.id.uuidString)"),
                                      (.post, "\(Self.templates)/\(briefing.id)/rename")] {
                let refused = try await owner.send(method, address, method == .post ? #"{"name": "B"}"# : nil)
                #expect(refused.status == .notFound && problemCode(refused) == "TEMPLATE_NOT_FOUND", "\(method) \(address)")
            }
            #expect(try store.researchRow(CollectionTemplateRoutes.table, id: theirs.id.uuidString, of: "reader") != nil, "theirs stays")

            // Its Undo saves it again under its id, made when it was first made; a second is refused, as is an id that
            // names none or a time the store does not write.
            let restoreBody = String(decoding: try JSONEncoder().encode(deleted.restore), as: UTF8.self)
            let restored = try await owner.send(.post, "\(Self.templates)/\(briefing.id.lowercased())/restore", restoreBody)
            #expect(restored.status == .created && restored.headers[.location] == "\(Self.templates)/\(briefing.id)")
            let back = try decode(CollectionTemplateItem.self, restored)
            #expect(back.id == briefing.id && back.name == "Brief" && back.documents == briefing.documents && back.createdAt == briefing.createdAt)
            #expect(try decode(CollectionTemplateList.self, try await owner.get(Self.templates)).items.map(\.name) == ["alpha", "Brief"])
            let twice = try await owner.send(.post, "\(Self.templates)/\(briefing.id)/restore", restoreBody)
            #expect(twice.status == .conflict && problemCode(twice) == "TEMPLATE_EXISTS")
            let badId = try await owner.send(.post, "\(Self.templates)/not-an-id/restore", restoreBody)
            #expect(badId.status == .badRequest && problemCode(badId) == "INVALID_PARAMETER")
            var badTime = deleted.restore
            badTime.createdAt = "yesterday"
            let refusedTime = try await owner.send(.post, "\(Self.templates)/\(UUID().uuidString)/restore",
                                                   String(decoding: try JSONEncoder().encode(badTime), as: UTF8.self))
            #expect(refusedTime.status == .badRequest && problemCode(refusedTime) == "INVALID_FIELD")
        }
    }

    /// A template saved on the web travels in the research data export as a Mac's does, and the kit's import plan, which
    /// the app's Import from JSON… runs, reads it back whole: an addition to an empty library, the record as the export
    /// has it, its seven the collection's, and the one a library holds already under its id left alone.
    @Test(arguments: UserStoreKind.available) func aTemplateSavedHereReachesTheExportAndTheKitsImportReadsItWhole(_ kind: UserStoreKind) async throws {
        let fixture = try await AddDocumentsFixture(kind: kind)
        defer { fixture.test.close() }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let mine = try await CollectionTests.made(owner, "Outline")
            let detail = try await CollectionTests.detail(owner, .patch, "\(Self.base)/\(mine.id)",
                                                          #"{"opening": "citation", "defaultBodyDepth": "index", "includeSourceNote": true}"#)
            let seven = CollectionEditing.documentSettings(try await CollectionRoutes.collection(mine.id, of: SpaceID(id: "owner"), in: fixture.test.store))
            #expect(detail.defaultBodyDepth == "index" && seven.opening == .citation && seven.bodyDepth == .index && seven.sourceNote)
            let saved = try await Self.save(owner, "Outlines", from: mine.id).template

            let response = try await owner.get("/api/v1/me/export")
            #expect(response.status == .ok)
            let file = try ResearchImportFile(data: Data(buffer: response.body))
            let export = file.envelope
            #expect(export.formatVersion == 8 && export.collectionTemplates.count == 1)
            let record = try #require(export.collectionTemplates.first)
            #expect(record.id.uuidString == saved.id && record.name == "Outlines")
            #expect(record.opening == "citation" && record.bodyDepth == "index" && record.includeSourceNote)
            #expect(record.savedTemplate.documents == seven && record.savedTemplate.documents == saved.documents.settings)
            #expect(record.createdAt == UserDataFixture.now && record.lastModified == UserDataFixture.now)

            let plan = ResearchImportPlan(file: file, library: ResearchLibrarySnapshot())
            #expect(plan.collectionTemplates.map(\.action) == [.add])
            #expect(plan.collectionTemplates.map(\.record) == export.collectionTemplates, "the record as the export has it")
            #expect(plan.collectionTemplates.map(\.parentId) == [nil])
        }
    }

    /// Same Settings for Others… gives a document's eight to the documents chosen, as the app's sheet does: its read names
    /// the source as its row in a setting's list does, says each of the eight in the words its settings show, and lists
    /// the collection's other documents in the outline's order; the copy writes the eight and nothing else, a choice that
    /// follows given as following, never a title, a date line, a selection or a headnote, with the kit's line counting
    /// those that changed, and each one's eight as they were for Undo, which writes them back. A heading gives none, a
    /// smart collection's documents take none, and documents chosen that are no longer there write nothing.
    @Test(arguments: UserStoreKind.available) func aDocumentsEightGoToTheOthersChosenAndNothingElse(_ kind: UserStoreKind) async throws {
        let fixture = try await AddDocumentsFixture(kind: kind)
        defer { fixture.test.close() }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await CollectionTests.made(owner, "Copies")
            let path = "\(Self.base)/\(made.id)"
            let heading = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).entryIds[0]
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(heading)", #"{"text": "Europe"}"#)
            let ids = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2", "d3"])).entryIds
            // The source: its own depth, footnotes off and See also on, with a title and a date line of its own.
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(ids[0])",
                                                 #"{"bodyDepthOverride": "index", "includeFootnotesOverride": false, "includeRelatedDocuments": true, "titleOverride": "Mine", "dateLine": "Washington, May 1"}"#)
            // A target with a choice and a title of its own, and its headnote on.
            var detail = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(ids[1])",
                                                          #"{"includeSourceNoteOverride": true, "titleOverride": "Theirs", "includeHeadnote": true}"#)
            let third = try #require(detail.entries.first { $0.id == ids[2] })

            let sheet = try decode(SameSettingsSheet.self, try await owner.get("\(path)/entries/\(ids[0].lowercased())/same-settings"))
            #expect(sheet.entryId == ids[0] && sheet.sourceName == "Mine")
            #expect(sheet.settings.map(\.setting) == CollectionEntryChoices.settings.map(\.rawValue))
            #expect(sheet.settings.map(\.label) == ["Body depth", "Summary prompt", "Footnotes", "Archival source note", "See also",
                                                   "Research notes", "Highlights in body", "Headnotes"])
            #expect(sheet.settings.map(\.value) == ["Index / outline", "Follow the collection: None", "Off", "Follow the collection: Off",
                                                   "On", "Follow the collection: On", "Follow the collection: Off", "Follow the collection: Off"])
            #expect(sheet.targets.map(\.entryId) == [ids[1], ids[2]], "every other document, in the outline's order")
            #expect(sheet.targets.map(\.name) == ["Theirs", third.header ?? "\(CollectionTests.volume) d3"], "a title, else the index's heading")
            #expect(sheet.targets.map(\.documentId) == ["d2", "d3"] && sheet.targets.allSatisfy { $0.volumeId == CollectionTests.volume })

            // Given to both: the eight and nothing else, the source's following choice given as following.
            let gave = try decode(CollectionSameSettingsEdit.self,
                                  try await owner.send(.post, "\(path)/entries/\(ids[0])/same-settings", try CollectionTests.json(["targets": [ids[1], ids[2].lowercased()]])))
            #expect(gave.sentence == "2 documents now have the same settings as Mine."
                    && gave.sentence == CollectionSameSettings.doneSentence(count: 2, changed: 2, source: "Mine"))
            detail = gave.collection
            func entry(_ id: String) throws -> CollectionDetail.Entry { try #require(detail.entries.first { $0.id == id }) }
            for id in [ids[1], ids[2]] {
                let target = try entry(id)
                #expect(target.bodyDepthOverride == "index" && target.includeFootnotesOverride == false && target.includeRelatedDocuments == true, "\(id)")
                #expect(target.includeSourceNoteOverride == nil && target.includeHeadnote == nil && target.includeNotesOverride == nil, "\(id)")
                #expect(target.dateLine == nil, "a date line is never given")
            }
            #expect(try entry(ids[1]).titleOverride == "Theirs" && entry(ids[2]).titleOverride == nil, "a title is never given")
            #expect(try entry(ids[0]).titleOverride == "Mine" && entry(ids[0]).dateLine == "Washington, May 1", "the source as it was")
            #expect(gave.undo.before.map(\.entryId) == [ids[1], ids[2]])
            #expect(gave.undo.before.map(\.choices) == [
                CollectionEntryChoiceValues(CollectionEntryChoices(sourceNote: true, headnote: true)),
                CollectionEntryChoiceValues(CollectionEntryChoices()),
            ])

            // Given again: none changed, so the kit's other line.
            let unchanged = try decode(CollectionSameSettingsEdit.self,
                                       try await owner.send(.post, "\(path)/entries/\(ids[0])/same-settings", try CollectionTests.json(["targets": [ids[1]]])))
            #expect(unchanged.sentence == "The 1 document chosen already had the same settings as Mine.")

            // Undo writes each back as it was.
            detail = try await CollectionTests.detail(owner, .post, "\(path)/same-settings/undo", try Self.body("undo", gave.undo))
            #expect(try entry(ids[1]).includeSourceNoteOverride == true && entry(ids[1]).includeHeadnote == true && entry(ids[1]).bodyDepthOverride == nil)
            #expect(try entry(ids[2]).bodyDepthOverride == nil && entry(ids[2]).includeFootnotesOverride == nil && entry(ids[2]).includeRelatedDocuments == nil)
            #expect(try entry(ids[1]).titleOverride == "Theirs")

            // Refused: a heading as the source, no document chosen, a choice that names none, documents no longer there
            // or the source itself, an entry the collection does not hold, and an Undo of fields it does not know.
            for (method, address, body, status, code) in [
                (HTTPRequest.Method.get, "\(path)/entries/\(heading)/same-settings", nil, HTTPResponse.Status.conflict, "NOT_A_DOCUMENT"),
                (.get, "\(path)/entries/\(Self.stranger)/same-settings", nil, .notFound, "ENTRY_NOT_FOUND"),
                (.get, "\(Self.base)/\(Self.stranger)/entries/\(ids[0])/same-settings", nil, .notFound, "COLLECTION_NOT_FOUND"),
                (.post, "\(path)/entries/\(ids[0])/same-settings", #"{"targets": []}"#, .badRequest, "INVALID_FIELD"),
                (.post, "\(path)/entries/\(ids[0])/same-settings", #"{"targets": ["nope"]}"#, .badRequest, "INVALID_FIELD"),
                (.post, "\(path)/entries/\(ids[0])/same-settings", try CollectionTests.json(["targets": [Self.stranger, ids[0]]]), .conflict, "TARGETS_GONE"),
                (.post, "\(path)/entries/\(heading)/same-settings", try CollectionTests.json(["targets": [ids[1]]]), .conflict, "NOT_A_DOCUMENT"),
                (.post, "\(path)/same-settings/undo", try CollectionTests.json(["undo": ["before": [["entryId": ids[1], "choices": ["colour": "red"]]]]]),
                 .badRequest, "INVALID_FIELD"),
                (.post, "\(path)/same-settings/undo", try CollectionTests.json(["undo": ["before": [["entryId": "nope", "choices": [String: String]()]]]]),
                 .badRequest, "INVALID_FIELD"),
            ] as [(HTTPRequest.Method, String, String?, HTTPResponse.Status, String)] {
                let refused = try await owner.send(method, address, body)
                #expect(refused.status == status && problemCode(refused) == code, "\(method) \(address) \(body ?? "")")
            }
            #expect(try decode(CollectionDetail.self, try await owner.get(path)).entries.first { $0.id == ids[1] }?.includeSourceNoteOverride == true,
                    "a refusal writes nothing")

            // The web's own: the source's own Summary only goes only to documents with a summary stored, as a document's own
            // setting is refused it, the others named; once each has one, it goes.
            for document in ["d1", "d2"] {
                let summary = try await owner.send(.post, "/api/v1/me/volumes/\(CollectionTests.volume)/documents/\(document)/summaries",
                                                   #"{"responseText": "Mine."}"#)
                #expect(summary.status == .created || summary.status == .ok, "\(String(buffer: summary.body))")
            }
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(ids[0])", #"{"bodyDepthOverride": "summaryOnly"}"#)
            let unsummarized = try await owner.send(.post, "\(path)/entries/\(ids[0])/same-settings",
                                                    try CollectionTests.json(["targets": [ids[1], ids[2]]]))
            #expect(unsummarized.status == .conflict && problemCode(unsummarized) == "DEPTH_NOT_OFFERED")
            let thirdName = sheet.targets[1].name
            #expect(try decode(APIProblem.Body.self, unsummarized).detail
                == "Summary only shows each document's summary, and “\(thirdName)” has none stored. \(SummariesNotStored.appsReason)")
            #expect(try decode(CollectionDetail.self, try await owner.get(path)).entries.first { $0.id == ids[1] }?.bodyDepthOverride == nil,
                    "the refusal writes nothing, d2's own choice among it")
            #expect(CollectionSameSettingsRoutes.depthNotOffered(["A", "B"]).detail.hasPrefix(
                "Summary only shows each document's summary, and “A” and “B” have none stored."))
            #expect(CollectionSameSettingsRoutes.depthNotOffered(["A", "B", "C", "D", "E"]).detail.hasPrefix(
                "Summary only shows each document's summary, and “A”, “B”, “C”, and 2 other documents have none stored."))
            let summarizedGive = try decode(CollectionSameSettingsEdit.self, try await owner.send(
                .post, "\(path)/entries/\(ids[0])/same-settings", try CollectionTests.json(["targets": [ids[1]]])))
            #expect(summarizedGive.collection.entries.first { $0.id == ids[1] }?.bodyDepthOverride == "summaryOnly")

            // Linked to a saved search, its documents take no settings of their own.
            let search = try await SearchSetTests.saved(owner, "Treaties", "keywords=treaties")
            _ = try await CollectionTests.detail(owner, .patch, path, try CollectionTests.json(["savedSearchId": search.id]))
            let smart = try await owner.get("\(path)/entries/\(ids[0])/same-settings")
            #expect(smart.status == .conflict && problemCode(smart) == "COLLECTION_IS_SMART")
            let smartGive = try await owner.send(.post, "\(path)/entries/\(ids[0])/same-settings", try CollectionTests.json(["targets": [ids[1]]]))
            #expect(smartGive.status == .conflict && problemCode(smartGive) == "COLLECTION_IS_SMART")
        }
    }
}
