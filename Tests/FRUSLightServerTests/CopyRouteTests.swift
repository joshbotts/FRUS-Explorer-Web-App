// *Copy to…*, *Send a Copy to…* and the inbox through the router (PLAN's S39b), with check 14's cast (`CastFixture`): each
// kind of record copied into another space and read there at the address the answer gives, with what went with it, which of
// the space's tags it took and which were made, and what stayed; a saved search's copy never run; a copied collection
// printing what its original prints, by each way a collection comes to print a note, a highlight, a passage or a summary; a
// copy sent to a teammate, listed in their inbox, kept once or dismissed; and what each route refuses. What a copy says, and
// that it shares no id with its original, is CopyParityTests'; whose space may be read or written, check 14's
// (`SpaceCheckTests.everyRouteThatCopiesOutOfASpaceReadsAndWritesByTheAskersRolesAlone`).

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CopyRouteTests {
    static let volume = CastFixture.volume
    static func id(_ number: Int) -> UUID { ImportRouteTests.id(number) }
    static func date(_ text: String) -> Date { ImportRouteTests.date(text) }

    // MARK: What is copied

    static func note(_ number: Int, on document: String, _ body: String, day: Int, projects: [UUID] = [], tags: [UUID] = [],
                     summaries: [UUID] = []) -> ResearchNoteExport {
        ResearchNoteExport(id: id(number), documentId: document, volumeId: volume, bodyText: body, projectIds: projects, userTagIds: tags,
                           selectedSummaryIds: summaries, linkedHighlightIds: [], createdAt: date("2026-03-01T10:00:00Z"),
                           lastModified: date("2026-03-\(String(format: "%02d", day))T10:00:00Z"))
    }

    static func highlight(_ number: Int, on document: String, _ range: Range<Int>, _ words: String, note: UUID? = nil) -> DocumentHighlightExport {
        DocumentHighlightExport(id: id(number), volumeId: volume, documentId: document, startOffset: range.lowerBound, endOffset: range.upperBound,
                                colorTag: "green", noteId: note, selectedText: words, renderingVersion: "0123456789abcdef",
                                createdAt: date("2026-03-01T09:00:00Z"))
    }

    static func summary(_ number: Int, on document: String, _ text: String, prompt: Int, day: Int, project: UUID? = nil,
                        isDraft: Bool = false) -> GeneratedSummaryExport {
        GeneratedSummaryExport(id: id(number), documentId: document, volumeId: volume,
                               promptId: isDraft ? GeneratedSummaryExport.headnoteDraftPromptId : id(prompt), responseText: text, responseFormat: .general,
                               wasChunked: false, projectId: project, createdAt: date("2026-05-\(String(format: "%02d", day))T00:00:00Z"),
                               lastModified: date("2026-05-\(String(format: "%02d", day))T00:00:00Z"), authorship: .userWritten, isHeadnoteDraft: isDraft)
    }

    static func entry(_ number: Int, _ document: String, notes: [UUID] = [], highlights: [UUID] = []) -> CollectionEntryExport {
        CollectionEntryExport(id: id(number), documentId: document, volumeId: volume, sortOrder: number, selectedNoteIds: notes, kind: "document",
                              level: 1, selectedHighlightIds: highlights)
    }

    static func heading(_ number: Int, _ text: String) -> CollectionEntryExport {
        CollectionEntryExport(id: id(number), documentId: "", volumeId: "", sortOrder: number, selectedNoteIds: [], kind: "heading", level: 1,
                              text: text, selectedHighlightIds: [])
    }

    static func envelope(notes: [ResearchNoteExport] = [], tags: [UserTagExport] = [], assignments: [DocumentTagAssignmentExport] = [],
                         highlights: [DocumentHighlightExport] = [], collections: [CollectionExport] = [], prompts: [SummarizationPromptExport] = [],
                         projects: [ProjectExport] = [], summaries: [GeneratedSummaryExport] = []) -> ResearchDataEnvelope {
        ResearchDataEnvelope(formatVersion: 8, exportedAt: date("2026-10-24T20:00:00Z"), notes: notes, tags: tags, tagAssignments: assignments,
                             highlights: highlights, collections: collections, prompts: prompts, projects: projects, summaries: summaries)
    }

    /// One record of each kind that can be copied, each naming what a record of its kind may.
    static var records: ResearchDataEnvelope {
        var smart = CollectionExport(id: id(56), name: "Every covert action", projectIds: [], savedSearchId: id(90), entries: [])
        smart.defaultBodyDepth = "full"
        var records = envelope(
            notes: [note(1, on: "d3", "The planners expected an uprising.", day: 2, projects: [id(40), id(41)], tags: [id(20), id(21)], summaries: [id(70)])],
            tags: [UserTagExport(id: id(20), name: "Cuba"), UserTagExport(id: id(21), name: "Primary source")],
            assignments: [DocumentTagAssignmentExport(id: id(30), volumeId: volume, documentId: "d3", tagId: id(20)),
                          DocumentTagAssignmentExport(id: id(31), volumeId: volume, documentId: "d4", tagId: id(20))],
            highlights: [highlight(10, on: "d3", 4..<19, "Kept verbatim", note: id(1)), highlight(11, on: "d3", 30..<44, "A second part.")],
            collections: [CollectionExport(id: id(50), name: "Briefing book", projectIds: [id(40)], entries: [entry(51, "d3", notes: [id(1)], highlights: [id(11)])]),
                          smart],
            prompts: [SummarizationPromptExport(id: id(80), name: "Cold War brief", promptText: "Brief {{DOCUMENT}}", responseFormat: .general)],
            projects: [ProjectExport(id: id(40), name: "Bay of Pigs review", defaultSubjectTagIds: [], defaultCountryTagIds: [], defaultUserTagIds: [id(20)]),
                       ProjectExport(id: id(41), name: "Nicaragua, 1894", defaultSubjectTagIds: [], defaultCountryTagIds: [], defaultUserTagIds: [])],
            summaries: [summary(70, on: "d3", "A summary of d3.", prompt: 80, day: 1, project: id(40)), summary(73, on: "d3", "A headnote.", prompt: 0, day: 2, isDraft: true)])
        records.savedSearches = [SavedSearchExport(
            id: id(90), name: "Covert action, 1961", parameters: SearchParameters(keywords: "ambassador", userTagIds: [id(21).uuidString], projectId: id(41)),
            lastRunAt: date("2026-06-07T00:00:00Z"), matchCountAtLastRun: 42, indexedVolumeCountAtLastRun: 3, createdAt: date("2026-06-01T00:00:00Z"),
            lastModified: date("2026-06-07T00:00:00Z"))]
        records.workingCorpora = [WorkingCorpusExport(
            id: id(120), name: "The planning papers", documentKeys: ["\(volume)/d3", "\(volume)/d4"], capturedAt: date("2026-06-09T00:00:00Z"),
            sourceQuery: "Zapata", sourceDescription: "From Search", indexedVolumeCountAtCapture: 3, wasTruncatedAtCapture: false,
            totalMatchCountAtCapture: 2, createdAt: date("2026-06-09T00:00:00Z"), lastModified: date("2026-06-09T00:00:00Z"))]
        records.customVolumeScopes = [CustomVolumeScopeExport(id: id(140), name: "Kennedy's volumes", volumeIds: [volume],
                                                              createdAt: date("2026-06-10T00:00:00Z"), lastModified: date("2026-06-10T00:00:00Z"))]
        records.archiveVisits = [ArchiveVisitPlanExport(
            id: id(130), name: "College Park", inquiryText: "The Zapata files", projectIds: [id(40)], tiers: [ArchiveVisitTier(id: id(133), label: "First", order: 0)],
            deliverables: ArchiveVisitDeliverables(),
            documents: [ArchiveVisitDocumentExport(id: id(131), documentKey: "\(volume)/d3", includeSource: true, includeExternalRefs: false)],
            targets: [ArchiveVisitTargetExport(id: id(132), targetKey: "lot|61D21", tierId: id(133), included: true, userNote: "Box 4")])]
        records.collectionTemplates = [CollectionTemplateExport(id: id(190), name: "Seminar packet", opening: "volumeHeading", bodyDepth: "summaryOnly",
                                                                includeFootnotes: false, includeSourceNote: true, includeNotes: true, applyHighlights: true,
                                                                includeHeadnotes: true)]
        return records
    }

    /// The records, by the number each one's id ends in.
    static let kinds: [(kind: RecordKind, id: Int, place: String)] = [
        (.note, 1, "notes"), (.highlight, 11, "highlights"), (.tag, 20, "tags"), (.collection, 50, "collections"),
        (.collectionTemplate, 190, "collection-templates"), (.project, 41, "projects"), (.savedSearch, 90, "saved-searches"),
        (.workingCorpus, 120, "working-corpora"), (.volumeScope, 140, "volume-scopes"), (.visitPlan, 130, "visits"), (.summary, 70, "summaries"),
    ]

    static func bring(_ envelope: ResearchDataEnvelope, into space: String, of fixture: CastFixture, by person: String = "maren") throws {
        _ = try MacImport.run(envelope, into: fixture.store, for: space, includingInstanceWide: false, by: RecordEdit(by: person, at: CastFixture.now))
    }

    static func body(_ kind: String, _ id: UUID, _ rest: String) -> String { #"{"kind": "\#(kind)", "id": "\#(id)", \#(rest)}"# }

    /// What an answer says of a copy, on a line.
    static func said(_ copy: CopyOutcome) -> String {
        let with = copy.with.map { "\($0.what.rawValue) \($0.count)/\($0.found)" }.joined(separator: " ")
        return "\(copy.name ?? "\(copy.volumeId ?? "")/\(copy.documentId ?? "")")\(copy.joined ? " joined" : "") | with \(with) | found "
            + "\(copy.tagsFound.joined(separator: ", ")) | made \(copy.tagsMade.joined(separator: ", ")) | left \(copy.projectsLeft.joined(separator: ", ")), "
            + "\(copy.notesLeft) notes"
    }

    static func problem(_ answer: TestResponse) throws -> String {
        let problem = try decode(APIProblem.Body.self, answer)
        return "\(answer.status.code) \(problem.code): \(problem.detail)"
    }

    // MARK: Copy to…

    /// A copy of each kind, from Maren's own space into Cuba Desk, which has a tag of the name of one of the original's in
    /// other letters, and one of its two projects: each is answered with its address there, where it's read; with what went
    /// with it, and how much of that Cuba Desk had already; the tags taken by name, and those made; and what stayed. Copied
    /// again, it's another record, and what went with it the first time is found.
    @Test(arguments: UserStoreKind.available) func eachKindIsCopiedAndReadAtItsNewAddress(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (store, cuba) = (fixture.store, fixture.cuba)
        #expect(Set(Self.kinds.map(\.kind)) == Set(RecordPack.kinds), "each kind that can be copied")
        try Self.bring(Self.records, into: "maren", of: fixture)
        try fixture.test.rows.addProject(UUID().uuidString, user: cuba, name: "Bay of Pigs review")
        _ = try store.createTag(named: "cuba", for: cuba, at: CastFixture.now)
        let original = try fixture.held("maren")
        try await fixture.app.test(.router) { client in
            func copy(_ kind: RecordKind, _ id: Int, _ rest: String = "") async throws -> CopyOutcome {
                let answer = try await fixture.ask(client, "maren", .post, "/api/v1/me/copies", Self.body(kind.rawValue, Self.id(id), #""space": "\#(cuba)"\#(rest)"#))
                #expect(answer.status == .created && answer.headers[.cacheControl] == "no-store", "\(kind.rawValue): \(String(buffer: answer.body))")
                let copy = try decode(CopyOutcome.self, answer)
                let place = try #require(Self.kinds.first { $0.kind == kind }?.place)
                let address = "/api/v1/spaces/\(cuba)/\(place)/\(copy.id)"
                #expect(answer.headers[.location] == address && copy.kind == kind, "\(kind.rawValue)")
                // At its address, to another member; a template has none of its own, and is in the space's list.
                let read = try await fixture.ask(client, "vida", .get, kind == .collectionTemplate ? "/api/v1/spaces/\(cuba)/collection-templates" : address)
                #expect(read.status == .ok && String(buffer: read.body).contains(copy.id), "\(kind.rawValue): \(String(buffer: read.body))")
                #expect(try kind == .tag || store.recordVersion(kind, copy.id, of: cuba).madeBy?.id == "maren", "\(kind.rawValue): Maren's")
                return copy
            }
            var said: [String] = []
            // The tag first, while Cuba Desk's is on nothing; then those that name it.
            for (kind, id) in [(RecordKind.tag, 20), (.note, 1), (.highlight, 10), (.highlight, 11), (.summary, 70), (.collection, 50), (.collection, 56),
                               (.collectionTemplate, 190), (.project, 40), (.project, 41), (.savedSearch, 90), (.workingCorpus, 120), (.volumeScope, 140),
                               (.visitPlan, 130)] {
                said.append("\(kind.rawValue) \(id): \(Self.said(try await copy(kind, id)))")
            }
            said.append("with its notes: \(Self.said(try await copy(.collection, 50, #", "notes": true"#)))")
            said.append("again: \(Self.said(try await copy(.note, 1)))")
            said.append("again: \(Self.said(try await copy(.tag, 20)))")
            #expect(said == [
                "tag 20: cuba joined | with document 2/0 | found  | made  | left , 0 notes",
                "note 1: frus1961-63v06/d3 | with prompt 1/0 summary 1/0 highlight 1/0 | found cuba | made Primary source | left Nicaragua, 1894, 0 notes",
                "highlight 10: frus1961-63v06/d3 | with  | found  | made  | left , 1 notes",
                "highlight 11: frus1961-63v06/d3 | with  | found  | made  | left , 0 notes",
                "summary 70: frus1961-63v06/d3 | with prompt 1/1 | found  | made  | left , 0 notes",
                "collection 50: Briefing book | with highlight 1/1 | found  | made  | left , 1 notes",
                "collection 56: Every covert action | with savedSearch 1/0 | found Primary source | made  | left Nicaragua, 1894, 0 notes",
                "collectionTemplate 190: Seminar packet | with  | found  | made  | left , 0 notes",
                "project 40: Bay of Pigs review | with  | found cuba | made  | left , 0 notes",
                "project 41: Nicaragua, 1894 | with  | found  | made  | left , 0 notes",
                "savedSearch 90: Covert action, 1961 | with  | found Primary source | made  | left , 0 notes",
                "workingCorpus 120: The planning papers | with  | found  | made  | left , 0 notes",
                "volumeScope 140: Kennedy's volumes | with  | found  | made  | left , 0 notes",
                "visitPlan 130: College Park | with  | found  | made  | left , 0 notes",
                "with its notes: Briefing book | with summary 1/1 note 1/1 highlight 2/2 | found  | made  | left , 0 notes",
                "again: frus1961-63v06/d3 | with summary 1/1 highlight 1/0 | found cuba, Primary source | made  | left , 0 notes",
                "again: cuba joined | with document 2/2 | found  | made  | left , 0 notes",
            ])
            #expect(try store.tags(of: cuba).map(\.name).sorted() == ["Primary source", "cuba"], "one of each name")
        }
        #expect(try fixture.held("maren") == original, "the originals are as they were")
    }

    /// A saved search's copy has not been run: it's shown so to whoever copied it and to everyone else in the team, while its
    /// original keeps its run; and one copied out of a team takes nothing of the run its copier had there.
    @Test(arguments: UserStoreKind.available) func aSavedSearchsCopyHasNotBeenRun(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        try Self.bring(Self.records, into: "eli", of: fixture, by: "eli")
        try await fixture.app.test(.router) { client in
            func search(_ person: String, _ address: String) async throws -> SavedSearch {
                try decode(SavedSearch.self, try await fixture.ask(client, person, .get, address))
            }
            func copied(from root: String, _ id: String, to space: String) async throws -> String {
                let answer = try await fixture.ask(client, "eli", .post, "\(root)/copies", #"{"kind": "savedSearch", "id": "\#(id)", "space": "\#(space)"}"#)
                return try #require(answer.headers[.location], "\(String(buffer: answer.body))")
            }
            let own = "/api/v1/me/saved-searches/\(Self.id(90))"
            let there = try await copied(from: "/api/v1/me", Self.id(90).uuidString, to: fixture.cuba)
            for person in ["eli", "vida"] {
                let copy = try await search(person, there)
                #expect(copy.name == "Covert action, 1961" && copy.queryText == "ambassador", "\(person)")
                #expect(copy.lastRunAt == nil && copy.matchCountAtLastRun == nil && copy.indexedVolumeCountAtLastRun == nil, "\(person)")
            }
            #expect(try await search("eli", own).matchCountAtLastRun == 42, "the original's run stays")

            // Run in the team by Eli, and copied back.
            #expect(try await fixture.ask(client, "eli", .post, "\(there)/run").status == .ok)
            #expect(try await search("eli", there).lastRunAt != nil)
            let id = try #require(there.split(separator: "/").last)
            let back = try await copied(from: "/api/v1/spaces/\(fixture.cuba)", String(id), to: "me")
            #expect(back.hasPrefix("/api/v1/me/saved-searches/") && !back.hasSuffix(Self.id(90).uuidString))
            let returned = try await search("eli", back)
            #expect(returned.lastRunAt == nil && returned.matchCountAtLastRun == nil, "no run of Eli's in the team")
        }
    }

    // MARK: What a copied collection prints

    /// A collection whose documents come to print a note, a highlight, a passage or a summary in each way one does: all of a
    /// document's, those chosen for it, those its section's settings ask for, a summary in its text's place, a headnote of its
    /// own, and the summary a headnote falls back on; beside notes, highlights and summaries it prints none of.
    static var printed: ResearchDataEnvelope {
        var summarized = heading(503, "In summary")
        summarized.bodyDepthOverride = "summaryOnly"
        summarized.summaryPromptIdOverride = id(81)
        summarized.includeNotesOverride = false
        var whole = entry(505, "d4")
        whole.bodyDepthOverride = "full"
        whole.includeHeadnote = true
        var passages = heading(506, "In passages")
        passages.bodyDepthOverride = "selectedPassages"
        passages.headnoteDefault = true
        var headnoted = entry(508, "d6", highlights: [CollectionSelectedPassages.noneChosen])
        headnoted.headnoteSummaryId = id(78)
        var collection = CollectionExport(
            id: id(500), name: "Printed", projectIds: [],
            entries: [entry(501, "d1"), entry(502, "d2", notes: [id(5)], highlights: [id(22)]), summarized, entry(504, "d3"), whole, passages,
                      entry(507, "d5"), headnoted])
        collection.defaultBodyDepth = "full"
        collection.includeNotes = true
        collection.applyHighlights = true
        collection.defaultIncludeHeadnote = false
        collection.summaryPromptId = id(80)
        return envelope(
            notes: [note(3, on: "d1", "The older note on d1.", day: 1), note(4, on: "d1", "The newer note on d1.", day: 2), note(5, on: "d2", "The chosen note on d2.", day: 3),
                    note(6, on: "d2", "Unchosen, on d2.", day: 4), note(7, on: "d3", "Unprinted, on d3.", day: 5)],
            highlights: [highlight(20, on: "d1", 0..<20, "One"), highlight(21, on: "d1", 60..<90, "Two"), highlight(22, on: "d2", 10..<30, "Three"),
                         highlight(23, on: "d2", 50..<70, "Four"), highlight(24, on: "d5", 0..<40, "Five"), highlight(25, on: "d5", 100..<140, "Six"),
                         highlight(26, on: "d6", 0..<25, "Seven")],
            collections: [collection],
            prompts: [SummarizationPromptExport(id: id(80), name: "Brief", promptText: "Brief {{DOCUMENT}}", responseFormat: .general),
                      SummarizationPromptExport(id: id(81), name: "Long", promptText: "At length {{DOCUMENT}}", responseFormat: .general)],
            summaries: [summary(71, on: "d3", "Under the other prompt, on d3.", prompt: 80, day: 9), summary(72, on: "d3", "The older summary of d3.", prompt: 81, day: 1),
                        summary(74, on: "d3", "The newest summary of d3.", prompt: 81, day: 2), summary(75, on: "d4", "The older summary of d4.", prompt: 81, day: 1),
                        summary(76, on: "d4", "The newest summary of d4.", prompt: 81, day: 3), summary(77, on: "d1", "Unprinted, on d1.", prompt: 80, day: 1),
                        summary(78, on: "d6", "A headnote of d6's own.", prompt: 0, day: 2, isDraft: true)])
    }

    /// A copied collection prints what its original does, to the byte, where the space it's copied into has nothing on its
    /// documents: straight there with its notes, and sent with them and kept. Copied without them, it prints none, and says
    /// how many stayed; and nothing it doesn't print goes with it.
    @Test(arguments: UserStoreKind.available) func aCopiedCollectionPrintsWhatItsOriginalDoes(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let cuba = fixture.cuba
        try Self.bring(Self.printed, into: "maren", of: fixture)
        try await fixture.app.test(.router) { client in
            func page(_ person: String, _ address: String) async throws -> String {
                let answer = try await fixture.ask(client, person, .post, "\(address)/export", #"{"format": "html"}"#)
                #expect(answer.status == .ok, "\(person): \(address): \(String(buffer: answer.body).prefix(400))")
                return String(buffer: answer.body)
            }
            let words = ["The older note on d1.", "The newer note on d1.", "The chosen note on d2.", "The newest summary of d3.", "The newest summary of d4.", "A headnote of d6"]
            let printed = try await page("maren", "/api/v1/me/collections/\(Self.id(500))")
            #expect(words.allSatisfy(printed.contains) && !printed.contains("Unprinted") && !printed.contains("Unchosen") && !printed.contains("The older summary"))

            // Straight into the team, with its notes.
            let answer = try await fixture.ask(client, "maren", .post, "/api/v1/me/copies", Self.body("collection", Self.id(500), #""space": "\#(cuba)", "notes": true"#))
            let copy = try decode(CopyOutcome.self, answer)
            #expect(Self.said(copy) == "Printed | with prompt 2/0 summary 3/0 note 3/0 highlight 5/0 | found  | made  | left , 0 notes")
            #expect(try await page("vida", try #require(answer.headers[.location])) == printed)
            let held = String(buffer: try await fixture.ask(client, "maren", .get, "/api/v1/spaces/\(cuba)/export").body)
            #expect(!held.contains("Unprinted") && !held.contains("Unchosen") && !held.contains("Under the other prompt") && !held.contains("Four") && !held.contains("Seven"),
                    "nothing it doesn't print")

            // Sent to Eli with them, who keeps it.
            let sent = try await fixture.ask(client, "maren", .post, "/api/v1/me/sent-copies", Self.body("collection", Self.id(500), #""person": "eli", "notes": true"#))
            #expect(sent.status == .created, "\(String(buffer: sent.body))")
            let item = try #require(try decode(Inbox.self, try await fixture.ask(client, "eli", .get, "/api/v1/me/inbox")).items.first)
            let kept = try await fixture.ask(client, "eli", .post, "/api/v1/me/inbox/\(item.id)/keep")
            #expect(try await page("eli", try #require(kept.headers[.location])) == printed)

            // Without them, into a team that has a note of its own on d1: that prints, as in any collection there.
            try fixture.test.rows.addNote(Self.id(900).uuidString, user: fixture.berlin, documentId: "d1", bodyText: "Berlin's note on d1.")
            try fixture.store.setMember("maren", role: .editor, in: fixture.berlin, makingPerson: false, at: CastFixture.now)
            let without = try await fixture.ask(client, "maren", .post, "/api/v1/me/copies", Self.body("collection", Self.id(500), #""space": "\#(fixture.berlin)""#))
            #expect(Self.said(try decode(CopyOutcome.self, without)) == "Printed | with prompt 2/0 summary 3/0 highlight 5/0 | found  | made  | left , 3 notes")
            let other = try await page("otis", try #require(without.headers[.location]))
            #expect(other.contains("Berlin's note on d1.") && !other.contains("note on d2") && !other.contains("er note on d1"))
            let notes = String(buffer: try await fixture.ask(client, "otis", .get, "/api/v1/spaces/\(fixture.berlin)/notes").body)
            #expect(!notes.contains("The older note") && !notes.contains("The chosen note"), "no note went")
        }
    }

    /// A collection's notes are those chosen for its documents, though it prints none; and all of a document's where it prints
    /// them and the only one its entry names, by an earlier version's link, is gone. They stay and are counted, or go with it.
    @Test func aCollectionsNotesAreThoseChosenForItAndThoseItPrints() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        var linked = Self.entry(521, "d1")
        linked.researchNoteId = Self.id(999)
        var unprinting = CollectionExport(id: Self.id(510), name: "Prints none", projectIds: [], entries: [Self.entry(511, "d2", notes: [Self.id(5)])])
        unprinting.includeNotes = false
        var printing = CollectionExport(id: Self.id(520), name: "Links to one gone", projectIds: [], entries: [linked])
        printing.includeNotes = true
        try Self.bring(Self.envelope(notes: Self.printed.notes, collections: [unprinting, printing]), into: "maren", of: fixture)
        try await fixture.app.test(.router) { client in
            func said(_ collection: Int, withNotes: Bool) async throws -> String {
                let body = Self.body("collection", Self.id(collection), #""space": "\#(fixture.cuba)", "notes": \#(withNotes)"#)
                return Self.said(try decode(CopyOutcome.self, try await fixture.ask(client, "maren", .post, "/api/v1/me/copies", body)))
            }
            let copies = [try await said(510, withNotes: false), try await said(510, withNotes: true),
                          try await said(520, withNotes: false), try await said(520, withNotes: true)]
            #expect(copies == [
                "Prints none | with  | found  | made  | left , 1 notes", "Prints none | with note 1/0 | found  | made  | left , 0 notes",
                "Links to one gone | with  | found  | made  | left , 2 notes", "Links to one gone | with note 2/0 | found  | made  | left , 0 notes",
            ])
        }
    }

    // MARK: What is refused

    /// A body that names no record of a kind that can be copied, or nowhere for it to go, and a query, are refused; a record
    /// the space lacks is not found, whatever its kind, a headnote's draft among them, which is no summary of anyone's list;
    /// a smart collection has no notes to ask about; and a template whose settings the other space has saved is not copied.
    /// Nothing is written.
    @Test func whatCannotBeCopiedIsRefused() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        let cuba = fixture.cuba
        try Self.bring(Self.records, into: "maren", of: fixture)
        var template = Self.envelope()
        template.collectionTemplates = Self.records.collectionTemplates
        template.collectionTemplates[0].id = Self.id(195)
        template.collectionTemplates[0].name = "Cuba's packet"
        try Self.bring(template, into: cuba, of: fixture)
        let held = try [fixture.held("maren"), fixture.held(cuba)]
        let note = Self.id(1)
        try await fixture.app.test(.router) { client in
            func refused(_ route: String, _ body: String) async throws -> String {
                try Self.problem(try await fixture.ask(client, "maren", .post, "/api/v1/me/\(route)", body))
            }
            let kinds = "one of note, highlight, tag, collection, collectionTemplate, project, savedSearch, workingCorpus, volumeScope, visitPlan, summary."
            for (route, field, value) in [("copies", "space", cuba), ("sent-copies", "person", "eli")] {
                let place = #""\#(field)": "\#(value)""#
                let answers = [
                    try await refused(route, "[]"), try await refused(route, "{\(place)}"), try await refused(route, Self.body("review", note, place)),
                    try await refused(route, Self.body("documentTags", note, place)), try await refused(route, Self.body("Note", note, place)),
                    try await refused(route, #"{"kind": "note", "id": "one", \#(place)}"#), try await refused(route, #"{"kind": "note", "id": "\#(note)"}"#),
                    try await refused(route, Self.body("note", note, "\(place), \"notes\": true")), try await refused(route, Self.body("note", note, "\(place), \"notes\": false")),
                    try await refused(route, Self.body("collection", Self.id(50), "\(place), \"notes\": 1")),
                    try await refused(route, Self.body("collection", Self.id(56), "\(place), \"notes\": true")),
                    try await refused("\(route)?notes=1", Self.body("note", note, place)),
                ]
                let expected = [
                    "400 INVALID_BODY: The body must be a JSON object.", "400 INVALID_FIELD: kind: required.", "400 INVALID_FIELD: kind: \(kinds)",
                    "400 INVALID_FIELD: kind: \(kinds)", "400 INVALID_FIELD: kind: \(kinds)", "400 INVALID_FIELD: id: a record's id is a UUID.",
                    "400 INVALID_FIELD: \(field): required.", "400 INVALID_FIELD: notes: only a collection has notes to ask about.",
                    "400 INVALID_FIELD: notes: only a collection has notes to ask about.", "400 INVALID_FIELD: notes: ",
                    "400 INVALID_FIELD: notes: a smart collection prints the notes of the space it is in, so none go with it.", "400 UNKNOWN_PARAMETER: notes ",
                ]
                for (answer, expected) in zip(answers, expected) { #expect(answer.hasPrefix(expected), "\(route)") }
                #expect(answers.count == expected.count)
                let other = field == "space" ? "person" : "space"
                #expect(try await refused(route, Self.body("note", note, "\(place), \"\(other)\": \"eli\"")).hasPrefix("400 UNKNOWN_FIELD: \(other): "), "\(route)")

                // Of each kind, one the space doesn't have, and one another space has.
                for (kind, _, _) in Self.kinds {
                    let missing = "404 RECORD_NOT_FOUND: There is no such \(kind.noun) here to copy."
                    #expect(try await refused(route, Self.body(kind.rawValue, Self.id(999), place)) == missing, "\(route)")
                    // Under the id of a record of another kind.
                    #expect(try await refused(route, Self.body(kind.rawValue, Self.id(kind == .note ? 11 : 1), place)) == missing, "\(route)")
                }
                #expect(try await refused(route, Self.body("collectionTemplate", Self.id(195), place)).hasPrefix("404 RECORD_NOT_FOUND"), "\(route): Cuba Desk's, not Maren's own")
                #expect(try await refused(route, Self.body("summary", Self.id(73), place)).hasPrefix("404 RECORD_NOT_FOUND"), "\(route): a headnote's draft")
            }
            #expect(try await refused("copies", Self.body("collectionTemplate", Self.id(190), #""space": "\#(cuba)""#))
                == "409 TEMPLATE_REFUSED: The template Cuba's packet has the same settings there, so there is nothing to copy.")
        }
        #expect(try [fixture.held("maren"), fixture.held(cuba)] == held)
        #expect(try fixture.store.inboxCount(of: "eli") == 0)
    }

    /// A copy the inbox would keep more of than it takes is refused, by a size it names, and copied to another space all the
    /// same, since nothing waits then.
    @Test func aCopyTooLargeForAnInboxIsRefused() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        try fixture.test.rows.addNote(Self.id(1).uuidString, user: "maren", bodyText: String(repeating: "Zapata. ", count: 2 * 1_024 * 1_024 + 1))
        try await fixture.app.test(.router) { client in
            let refused = try await fixture.ask(client, "maren", .post, "/api/v1/me/sent-copies", Self.body("note", Self.id(1), #""person": "eli""#))
            #expect(try Self.problem(refused) == "413 COPY_TOO_LARGE: A copy sent to someone may be at most 16 MiB, and this note is larger.")
            #expect(try fixture.store.inboxCount(of: "eli") == 0)
            let copied = try await fixture.ask(client, "maren", .post, "/api/v1/me/copies", Self.body("note", Self.id(1), #""space": "\#(fixture.cuba)""#))
            #expect(copied.status == .created)
        }
    }

    // MARK: The inbox

    /// What teammates sent waits in the order it came, the newest first: each with who sent it, when, the team it's from, to
    /// someone in that team, and what it is, by its name, or by how it begins and the document it's on; with what it holds
    /// and what comes with it. The number that wait is in the list of the person's teams.
    @Test(arguments: UserStoreKind.available) func theInboxShowsWhatEachCopyIs(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, berlin) = (fixture.cuba, fixture.berlin)
        var records = Self.records
        records.notes[0].bodyText = String(repeating: "Zapata. ", count: 40)
        records.highlights[1].documentId = "d1"
        try Self.bring(records, into: "maren", of: fixture)
        try Self.bring(Self.records, into: berlin, of: fixture, by: "otis")
        try fixture.store.setMember("maren", role: .viewer, in: berlin, makingPerson: false, at: CastFixture.now)
        try fixture.test.rows.addNote(Self.id(900).uuidString, user: cuba, documentId: "d2", bodyText: "Cuba's note.")
        // On a volume no one has here, and on a document its volume lacks.
        try fixture.test.rows.addNote(Self.id(901).uuidString, user: cuba, volumeId: "frus1861", documentId: "d1", bodyText: "Elsewhere.")
        try await fixture.app.test(.router) { client in
            func send(_ kind: RecordKind, _ id: Int, from root: String = "/api/v1/me", _ rest: String = "") async throws -> CopySent {
                let answer = try await fixture.ask(client, "maren", .post, "\(root)/sent-copies", Self.body(kind.rawValue, Self.id(id), #""person": "vida"\#(rest)"#))
                #expect(answer.status == .created && answer.headers[.cacheControl] == "no-store" && answer.headers[.location] == nil, "\(String(buffer: answer.body))")
                return try decode(CopySent.self, answer)
            }
            func inbox(_ person: String) async throws -> [Inbox.Item] {
                let answer = try await fixture.ask(client, person, .get, "/api/v1/me/inbox")
                #expect(answer.status == .ok && answer.headers[.cacheControl] == "no-store")
                return try decode(Inbox.self, answer).items
            }
            func counted(_ person: String) async throws -> Int { try decode(SpaceList.self, try await fixture.ask(client, person, .get, "/api/v1/me/spaces")).inbox }
            #expect(try await inbox("vida").isEmpty)
            #expect(try await counted("vida") == 0)

            var sent: [CopySent] = []
            for (kind, id, _) in Self.kinds { sent.append(try await send(kind, id)) }
            sent.append(try await send(.collection, 50, #", "notes": true"#))
            sent.append(try await send(.collection, 56))
            sent.append(try await send(.note, 900, from: "/api/v1/spaces/\(cuba)"))
            sent.append(try await send(.note, 901, from: "/api/v1/spaces/\(cuba)"))
            sent.append(try await send(.tag, 20, from: "/api/v1/spaces/\(berlin)"))
            #expect(sent.map(\.notesLeft) == [0, 0, 0, 1] + Array(repeating: 0, count: 12), "the first collection's note stayed")

            let items = try await inbox("vida")
            let (waiting, unsent) = (try await counted("vida"), try await counted("maren"))
            #expect(items.count == sent.count && waiting == sent.count && unsent == 0)
            #expect(items.allSatisfy { $0.kind == .copy && $0.from == RecordAuthor(id: "maren", name: "Maren") && $0.sentAt == UserStoreDate.text(CastFixture.now) })
            // All were sent at one time, so each is found by what it is.
            #expect(items.compactMap(\.copy).count == sent.count && sent.allSatisfy { one in items.contains { $0.copy == one.record } }, "each as its sender was told")
            func shown(_ kind: RecordKind, _ name: String? = nil, _ document: String? = nil) throws -> Inbox.Item {
                try #require(items.first { $0.copy?.kind == kind && $0.copy?.name == name && $0.copy?.documentId == document }, "\(kind.rawValue)")
            }
            #expect(items.filter { $0.team != nil }.map(\.team) == ["Cuba Desk", "Cuba Desk"], "not Berlin Desk, where Vida isn't")

            let title = try #require(fixture.server.resources.volume(Self.volume)?.displayTitle)
            let note = try shown(.note, nil, "d3")
            #expect(note.copy?.opening == String(String(repeating: "Zapata. ", count: 40).prefix(240)) + "…" && note.volumeTitle == title)
            #expect(note.copy?.with == [.init(what: .highlight, count: 1, found: 0), .init(what: .summary, count: 1, found: 0), .init(what: .prompt, count: 1, found: 0)])
            #expect(note.copy?.tags == ["Cuba", "Primary source"] && note.copy?.documents == nil)
            let highlight = try shown(.highlight, nil, "d1")
            #expect(highlight.copy?.opening == "A second part." && highlight.documentTitle == "1. Telegram From the Embassy in the Soviet Union", "\(highlight)")
            let elsewhere = try shown(.note, nil, "d2")
            #expect(elsewhere.copy?.opening == "Cuba's note." && elsewhere.team == "Cuba Desk")
            let unknown = try #require(items.first { $0.copy?.volumeId == "frus1861" })
            #expect(unknown.documentTitle?.isEmpty == false && unknown.volumeTitle?.isEmpty == false)
            #expect(try shown(.tag, "Cuba").copy?.documents == 2 && shown(.tag, "Cuba").copy?.tags == [], "a tag is no tag of its own")
            #expect(try shown(.collection, "Briefing book").copy?.documents == 1 && shown(.collection, "Every covert action").copy?.documents == nil)
            let briefings: [[CopyCount.What]] = items.compactMap { $0.copy?.name == "Briefing book" ? $0.copy?.with.map(\.what) : nil }
            let withAndWithout: [[CopyCount.What]] = [[.highlight], [.note, .highlight, .summary, .prompt]]
            #expect(briefings.sorted { $0.count < $1.count } == withAndWithout)
            #expect(try shown(.workingCorpus, "The planning papers").copy?.documents == 2 && shown(.volumeScope, "Kennedy's volumes").copy?.volumes == 1)
            #expect(try shown(.visitPlan, "College Park").copy?.documents == 1 && shown(.savedSearch, "Covert action, 1961").copy?.tags == ["Primary source"])
            #expect(try shown(.collectionTemplate, "Seminar packet").copy?.with == [] && shown(.project, "Nicaragua, 1894").copy?.tags == [])
            #expect(items.allSatisfy { $0.copy?.name == nil || $0.documentTitle == nil }, "a named record is on no document")

            for path in ["/api/v1/me/inbox?all=1", "/api/v1/me/teammates?of=eli"] {
                #expect(problemCode(try await fixture.ask(client, "vida", .get, path)) == "UNKNOWN_PARAMETER", "\(path)")
            }
        }
    }

    /// A copy kept is its reader's own, as it was when it was sent, whatever became of its original since, and is answered as a
    /// copy made in their space: its tags and projects by name, and the projects they have none of. It's kept once, and one
    /// that can't be kept still waits. A copy dismissed is kept nowhere.
    @Test(arguments: UserStoreKind.available) func aCopyIsKeptAsItWasSentOrDismissed(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (store, note) = (fixture.store, Self.id(1).uuidString)
        try Self.bring(Self.records, into: "maren", of: fixture)
        try fixture.test.rows.addProject(UUID().uuidString, user: "eli", name: "Nicaragua, 1894")
        try await fixture.app.test(.router) { client in
            func send(_ kind: RecordKind, _ id: Int) async throws -> String {
                let answer = try await fixture.ask(client, "maren", .post, "/api/v1/me/sent-copies", Self.body(kind.rawValue, Self.id(id), #""person": "eli""#))
                #expect(answer.status == .created, "\(String(buffer: answer.body))")
                return try #require(try store.inbox(of: "eli").first { $0.recordKind == kind }?.id)
            }
            func answer(_ method: HTTPRequest.Method, _ path: String) async throws -> TestResponse { try await fixture.ask(client, "eli", method, "/api/v1/me/inbox/\(path)") }
            let item = try await send(.note, 1)
            // Changed and deleted where it was sent from.
            try store.deleteNote(note, for: "maren")
            let kept = try await answer(.post, "\(item.lowercased())/keep")
            #expect(kept.status == .created && kept.headers[.cacheControl] == "no-store", "\(String(buffer: kept.body))")
            let copy = try decode(CopyOutcome.self, kept)
            #expect(Self.said(copy) == "frus1961-63v06/d3 | with prompt 1/0 summary 1/0 highlight 1/0 | found  | made Cuba, Primary source | left Bay of Pigs review, 0 notes")
            #expect(kept.headers[.location] == "/api/v1/me/notes/\(copy.id)" && copy.id != note)
            let own = try decode(Note.self, try await fixture.ask(client, "eli", .get, "/api/v1/me/notes/\(copy.id)"))
            #expect(own.bodyText == "The planners expected an uprising." && own.version.madeBy == RecordAuthor(id: "eli", name: "Eli"), "Eli's own")
            #expect(own.linkedHighlightIds.count == 1 && own.userTagIds.count == 2 && own.projectIds.count == 1 && own.selectedSummaryIds.count == 1)
            for path in ["\(item)/keep", "\(UUID())/keep", "none/keep"] {
                let again = try await answer(.post, path)
                #expect(try Self.problem(again) == "404 INBOX_ITEM_NOT_FOUND: Nothing waits in your inbox under the id \(path.split(separator: "/")[0]).", "\(path)")
            }

            // A template whose settings Eli has: it can't be kept, and still waits, until it's dismissed.
            let first = try await send(.collectionTemplate, 190)
            #expect(try await answer(.post, "\(first)/keep").status == .created)
            let second = try await send(.collectionTemplate, 190)
            #expect(try Self.problem(try await answer(.post, "\(second)/keep")) == "409 TEMPLATE_REFUSED: The template Seminar packet has the same settings there, so there is nothing to copy.")
            #expect(try store.inbox(of: "eli").map(\.id) == [second])
            #expect(problemCode(try await answer(.delete, "\(second)?quietly=1")) == "UNKNOWN_PARAMETER")
            #expect(problemCode(try await answer(.post, "\(second)/keep?quietly=1")) == "UNKNOWN_PARAMETER")
            let before = try fixture.held("eli")
            #expect(try await answer(.delete, second).status == .noContent)
            #expect(problemCode(try await answer(.delete, second)) == "INBOX_ITEM_NOT_FOUND")
            #expect(try store.inbox(of: "eli").isEmpty && fixture.held("eli") == before)

            // One the store holds damaged is shown as no more than who sent it, and can still be dismissed.
            let third = try await send(.project, 41)
            try fixture.test.rows.run("UPDATE inbox SET about = 'no JSON', payload = 'no JSON'")
            let items = try decode(Inbox.self, try await fixture.ask(client, "eli", .get, "/api/v1/me/inbox")).items
            #expect(items.map(\.id) == [third] && items[0].copy == nil && items[0].from?.name == "Maren")
            #expect(problemCode(try await answer(.post, "\(third)/keep")) == "COPY_FAILED")
            #expect(try await answer(.delete, third).status == .noContent)
        }
    }

    /// An inbox full of copies takes no more until one is answered, and its sender is told so.
    @Test func aFullInboxTakesNoMore() async throws {
        let fixture = try await CastFixture(.sqlite)
        defer { withExtendedLifetime(fixture) {} }
        try Self.bring(Self.records, into: "maren", of: fixture)
        for number in 1...RelationalUserStore.copiesWaitingLimit {
            try fixture.test.rows.run("INSERT INTO inbox (user_id, id, space_id, kind, about, made_at) VALUES ('eli', ?, 'maren', 'copy', '', '2026-10-24T00:00:00.000Z')",
                                      [.text("row \(number)")])
        }
        try await fixture.app.test(.router) { client in
            let refused = try await fixture.ask(client, "maren", .post, "/api/v1/me/sent-copies", Self.body("note", Self.id(1), #""person": "eli""#))
            #expect(try Self.problem(refused) == "409 INBOX_FULL: The inbox of eli holds as many copies as it takes, 200, so this one was not sent.")
        }
    }
}
