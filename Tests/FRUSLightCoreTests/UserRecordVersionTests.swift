// Versions and authorship in the store (PLAN's S38d), on every store `UserStoreKind.available` names: migration 13's
// table on each; for every kind of record a page changes, a change and a deletion made from a version the record has
// moved past refused, naming who changed it and when, with nothing written, and a change from the version it is at
// made; a record's version moved on by what a change does to it on its way, with no check; a record made before
// migration 13 at version 0; a record imported into a team's space made by the member who imported it; and a record's
// row gone with the record and with its space.

@testable import FRUSLightCore
import FRUSCoreKit
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct UserRecordVersionTests {
    static let created = UserTeamTests.created
    static let later = UserTeamTests.later
    static let latest = UserTeamTests.later.addingTimeInterval(3_600)
    static let d1 = UserTeamTests.d1

    /// Erin makes, Frank changes, Erin's change from the version she read is refused.
    static func making(at time: Date = created) -> RecordEdit { RecordEdit(by: "erin", at: time) }
    static func frank(from version: Int, at time: Date = later) -> RecordEdit { RecordEdit(by: "frank", at: time, read: version) }
    static func erin(from version: Int, at time: Date = latest) -> RecordEdit { RecordEdit(by: "erin", at: time, read: version) }

    /// One kind of record, as a page changes it: made, changed to a text, its text read, and deleted; its id as the
    /// versions' table keys it, once it is made.
    struct Kind: CustomStringConvertible {
        let kind: RecordKind
        let id: () -> String
        let make: (RecordEdit) throws -> Void
        let change: (String, RecordEdit) throws -> Void
        let read: () throws -> String?
        let delete: (RecordEdit) throws -> Void
        var description: String { kind.rawValue }
    }

    /// Every kind of record a page changes, in `space` of `store`.
    static func kinds(_ store: RelationalUserStore, _ space: String) throws -> [Kind] {
        // The ids the store makes, as each record is made; the rest each space's own.
        var note = ""
        var highlight = ""
        var tag = ""
        var summary = ""
        let collection = UUID().uuidString
        let plan = UUID().uuidString
        let project = UUID().uuidString
        let template = UUID().uuidString
        let search = UUID().uuidString
        let corpus = UUID().uuidString
        let scope = UUID().uuidString
        let projects = try #require(UserStoreSchema.table(for: "Project"))
        let templates = try #require(UserStoreSchema.table(for: "CollectionTemplate"))
        // The tags a document's set is made of, made before it.
        let berlin = try store.createTag(named: "Berlin", for: space, at: created)
        let cuba = try store.createTag(named: "Cuba", for: space, at: created)

        return [
            Kind(kind: .note, id: { note.uppercased() },
                 make: { edit in
                     note = try store.createNote(in: d1, bodyText: "made", richText: nil, projectIds: [], userTagIds: [],
                                                 selectedSummaryIds: [], linkedHighlightId: nil, for: space, at: edit.at, by: edit).id
                 },
                 change: { text, edit in
                     try store.updateNote(note, body: { _ in NoteBody(text: text, richText: nil) }, projectIds: [], userTagIds: [],
                                          selectedSummaryIds: [], for: space, at: edit.at, by: edit)
                 },
                 read: { try store.note(note, of: space)?.bodyText },
                 delete: { edit in try store.deleteNote(note, for: space, by: edit) }),
            Kind(kind: .highlight, id: { highlight.uppercased() },
                 make: { edit in
                     highlight = try store.createHighlight(in: d1, start: 0, end: 4, colorTag: "yellow", selectedText: "text",
                                                           renderingVersion: "r1", for: space, at: edit.at, by: edit).id
                 },
                 change: { text, edit in try store.recolorHighlight(highlight, to: text, for: space, by: edit) },
                 read: { try store.highlight(highlight, of: space)?.colorTag },
                 delete: { edit in try store.deleteHighlight(highlight, for: space, by: edit) }),
            Kind(kind: .tag, id: { tag.uppercased() },
                 make: { edit in tag = try store.createTag(named: "made", for: space, at: edit.at, by: edit).id },
                 change: { text, edit in try store.renameTag(tag, to: text, for: space, at: edit.at, by: edit) },
                 read: { try store.tag(tag, of: space)?.name },
                 delete: { edit in try store.deleteTag(tag, for: space, at: edit.at, by: edit) }),
            Kind(kind: .documentTags, id: { RecordKind.documentKey(d1.volumeId, d1.documentId) },
                 make: { edit in try store.setTags([berlin.id], of: d1, for: space, at: edit.at, by: edit) },
                 change: { text, edit in
                     try store.setTags(text == "green" ? [cuba.id] : [berlin.id, cuba.id], of: d1, for: space, at: edit.at, by: edit)
                 },
                 read: { try store.tags(of: d1, for: space).map(\.name).joined(separator: ",") },
                 // A document's tags are taken off one at a time, by the rail's ×: its set is changed, and stays.
                 delete: { edit in
                     let first = try #require(try store.tags(of: d1, for: space).first)
                     try store.removeTag(first.id, from: d1, for: space, by: edit)
                 }),
            Kind(kind: .collection, id: { collection.uppercased() },
                 make: { edit in
                     try store.addCollection(CollectionChange(collection: UserCollectionTests.collectionRow(collection, "made"),
                                                              entries: []), for: space, by: edit)
                 },
                 change: { text, edit in
                     try store.changeCollection(collection, for: space, by: edit) { held in
                         var values = held.collection.values
                         values["name"] = .text(text)
                         return CollectionChange(collection: values, entries: held.entries.map(\.values))
                     }
                 },
                 read: { try store.collectionRows(collection, of: space)?.collection.values["name"]?.text },
                 delete: { edit in try store.deleteCollection(collection, for: space, by: edit) }),
            Kind(kind: .collectionTemplate, id: { template.uppercased() },
                 make: { edit in
                     try store.addResearchRow(templates, ["id": .text(template), "name": .text("made"), "opening": .text("none"),
                                                          "body_depth": .text("full"), "include_footnotes": .integer(1),
                                                          "include_source_note": .integer(1), "include_notes": .integer(1),
                                                          "apply_highlights": .integer(0), "include_headnotes": .integer(0)],
                                              for: space, outsideSearch: true, by: edit)
                 },
                 change: { text, edit in
                     try store.updateResearchRow(templates, id: template, ["name": .text(text)], for: space, outsideSearch: true, by: edit)
                 },
                 read: { try store.researchRow(templates, id: template, of: space)?.values["name"]?.text },
                 delete: { edit in try store.deleteResearchRow(templates, id: template, for: space, outsideSearch: true, by: edit) }),
            Kind(kind: .project, id: { project.uppercased() },
                 make: { edit in
                     try store.addResearchRow(projects, ["id": .text(project), "name": .text("made"), "default_subject_tag_ids": .text("[]"),
                                                         "default_country_tag_ids": .text("[]"), "default_user_tag_ids": .text("[]")],
                                              for: space, outsideSearch: true, by: edit)
                 },
                 change: { text, edit in
                     try store.updateResearchRow(projects, id: project, ["name": .text(text)], for: space, outsideSearch: true, by: edit)
                 },
                 read: { try store.researchRow(projects, id: project, of: space)?.values["name"]?.text },
                 delete: { edit in try store.deleteProject(project, for: space, by: edit) }),
            Self.searchSet(.savedSearch, .savedSearches, search, UserSearchSetTests.savedSearch(search, "made"), store, space),
            Self.searchSet(.workingCorpus, .workingCorpora, corpus,
                      ["id": .text(corpus), "name": .text("made"), "document_keys": .text(#"["frus1961-63v06/d1"]"#)], store, space),
            Self.searchSet(.volumeScope, .volumeScopes, scope, UserSearchSetTests.scope(scope, "made", volumes: ["frus1961-63v06"]), store, space),
            Kind(kind: .visitPlan, id: { plan.uppercased() },
                 make: { edit in
                     try store.addVisitPlan(VisitPlanChange(plan: UserVisitPlanTests.plan(plan, name: "made"), documents: [], targets: []),
                                            for: space, by: edit)
                 },
                 change: { text, edit in
                     try store.changeVisitPlan(plan, for: space, by: edit) { held in
                         var values = held.plan.values
                         values["name"] = .text(text)
                         return VisitPlanChange(plan: values, documents: held.documents.map(\.values), targets: held.targets.map(\.values))
                     }
                 },
                 read: { try store.visitPlanRows(plan, of: space)?.plan.values["name"]?.text },
                 delete: { edit in try store.deleteVisitPlan(plan, for: space, by: edit) }),
            Kind(kind: .summary, id: { summary.uppercased() },
                 make: { edit in
                     summary = try store.createOwnSummary(in: d1, text: "made", responseFormat: "general", for: space, at: edit.at, by: edit).id
                 },
                 change: { text, edit in try store.updateOwnSummary(summary, text: text, for: space, at: edit.at, by: edit) },
                 read: { try store.summary(summary, of: space)?.responseText },
                 delete: { edit in try store.deleteOwnSummary(summary, for: space, by: edit) }),
        ]
    }

    /// A saved search, a working corpus or a volume scope, as `kinds` lists them.
    static func searchSet(_ kind: RecordKind, _ table: SearchSetTable, _ id: String, _ values: [String: SQLiteValue],
                          _ store: RelationalUserStore, _ space: String) -> Kind {
        Kind(kind: kind, id: { id.uppercased() },
             make: { edit in try store.addSearchSet(table, values, for: space, by: edit) },
             change: { text, edit in try store.updateSearchSet(table, id: id, ["name": .text(text)], for: space, by: edit) },
             read: { try store.searchSet(table, id: id, of: space)?.values["name"]?.text },
             delete: { edit in try store.deleteSearchSet(table, id: id, for: space, by: edit) })
    }

    /// Migration 13's table on each store: a record's space, kind and id its key, its version, and its authors with when.
    @Test(arguments: UserStoreKind.available) func migrationThirteenMakesTheVersionsTable(_ kind: UserStoreKind) async throws {
        let (_, rows, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        #expect(try UserTeamTests.columns("record_versions", kind, rows) == [
            "space_id TEXT NOT NULL 1", "kind TEXT NOT NULL 2", "record_id TEXT NOT NULL 3", "version INTEGER NOT NULL 0",
            "made_by TEXT NULL 0", "made_at TEXT NULL 0", "changed_by TEXT NULL 0", "changed_at TEXT NULL 0",
        ])
    }

    /// For every kind of record a page changes, in a person's space and in a team's: Frank's change from version 1 is
    /// made; Erin's from version 1 is refused, naming Frank and when, and leaves Frank's; her deletion from version 1 is
    /// refused and leaves the record; from version 2, the version Frank left, her change is made, and then her deletion,
    /// which takes the record's row with it. A change from the version the record is at is never refused, and one that
    /// names none is made whatever the version.
    @Test(arguments: UserStoreKind.available) func aStaleChangeOfEveryKindIsRefused(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created)
        for space in ["owner", team.id] {
            let kinds = try Self.kinds(store, space)
            #expect(Set(kinds.map(\.kind)) == Set(RecordKind.allCases).subtracting([.review]), "every kind a page changes")
            for record in kinds {
                try record.make(Self.making())
                let id = record.id()
                let made = try store.recordVersion(record.kind, id, of: space)
                // A document's tags are a set that every document has, which no one makes: the first to tag it changed it.
                let maker = record.kind == .documentTags ? nil : RecordAuthor(id: "erin", name: "Erin")
                #expect(made.number == 1 && made.madeBy == maker && made.madeAt == (maker == nil ? nil : Self.created),
                        "\(record) in \(space)")
                #expect(made.changedBy?.id == "erin" && made.changedAt == Self.created, "\(record): its maker changed it last")

                try record.change("green", Self.frank(from: 1))
                let changed = try store.recordVersion(record.kind, id, of: space)
                #expect(changed.number == 2 && changed.changedBy == RecordAuthor(id: "frank", name: "Frank") && changed.changedAt == Self.later,
                        "\(record) in \(space)")
                #expect(changed.madeBy == maker, "\(record): made by Erin still")
                let franks = try record.read()

                let refusal = #expect(throws: RecordChanged.self, "\(record) in \(space)") { try record.change("blue", Self.erin(from: 1)) }
                #expect(refusal?.kind == record.kind && refusal?.id == id && refusal?.read == 1 && refusal?.current == changed,
                        "\(record): the refusal names the record as it is")
                #expect(try record.read() == franks, "\(record): nothing of the refused change was written")
                #expect(try store.recordVersion(record.kind, id, of: space) == changed)
                #expect(throws: RecordChanged.self, "\(record) in \(space)") { try record.delete(Self.erin(from: 1)) }
                #expect(try record.read() == franks, "\(record): a stale deletion leaves the record")

                try record.change("blue", Self.erin(from: 2))
                #expect(try store.recordVersion(record.kind, id, of: space).number == 3, "\(record)")
                #expect(try record.read() != franks, "\(record): a change from the version it is at is made")
                try record.change("green", RecordEdit(by: "frank", at: Self.later))
                #expect(try store.recordVersion(record.kind, id, of: space).number == 4, "\(record): one that names no version is made")
                try record.delete(Self.erin(from: 4))
                if record.kind != .documentTags {
                    #expect(try store.recordVersion(record.kind, id, of: space) == .none, "\(record): its row goes with it")
                }
            }
        }
        #expect(try rows.column("SELECT DISTINCT made_by FROM record_versions WHERE made_by IS NOT NULL").allSatisfy { $0 == "erin" })
    }

    /// A note, whose id the store makes: Frank's change is made from version 1, Erin's from 1 refused, and her deletion
    /// from 1 refused, in a team's space; her change from 2 made.
    @Test(arguments: UserStoreKind.available) func aStaleChangeOfANoteIsRefused(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        let note = try store.createNote(in: Self.d1, bodyText: "Erin's", richText: nil, projectIds: [], userTagIds: [], selectedSummaryIds: [],
                                        linkedHighlightId: nil, for: team, at: Self.created, by: Self.making())
        #expect(note.version.number == 1 && note.version.madeBy == RecordAuthor(id: "erin", name: "Erin"))
        let franks = try store.updateNote(note.id, body: { _ in NoteBody(text: "Frank's", richText: nil) }, projectIds: [], userTagIds: [],
                                          selectedSummaryIds: [], for: team, at: Self.later, by: Self.frank(from: 1))
        #expect(franks.version.number == 2 && franks.version.changedBy?.name == "Frank" && franks.version.madeBy?.name == "Erin")
        let refusal = #expect(throws: RecordChanged.self) {
            try store.updateNote(note.id, body: { _ in NoteBody(text: "Erin's again", richText: nil) }, projectIds: [], userTagIds: [],
                                 selectedSummaryIds: [], for: team, at: Self.latest, by: Self.erin(from: 1))
        }
        #expect(refusal?.current == franks.version && refusal?.kind == .note && refusal?.id == note.id.uppercased())
        #expect(try store.note(note.id, of: team)?.bodyText == "Frank's")
        #expect(throws: RecordChanged.self) { try store.deleteNote(note.id, for: team, by: Self.erin(from: 1)) }
        #expect(try store.note(note.id, of: team) != nil)
        let erins = try store.updateNote(note.id, body: { _ in NoteBody(text: "Erin's again", richText: nil) }, projectIds: [], userTagIds: [],
                                         selectedSummaryIds: [], for: team, at: Self.latest, by: Self.erin(from: 2))
        #expect(erins.bodyText == "Erin's again" && erins.version.number == 3 && erins.version.changedBy?.id == "erin")
    }

    /// What a change does to other records on its way moves their versions on with no check: a tag's rename changes the
    /// notes and documents that carry it in no way a page reads, but its deletion takes it from a note, whose version
    /// moves on, so that a page holding the note's old version refuses to put the tag back.
    @Test(arguments: UserStoreKind.available) func aChangesCascadeMovesTheRecordsItChanges(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let tag = try store.createTag(named: "Berlin", for: "owner", at: Self.created, by: Self.making())
        let note = try store.createNote(in: Self.d1, bodyText: "On Berlin", richText: nil, projectIds: [], userTagIds: [tag.id],
                                        selectedSummaryIds: [], linkedHighlightId: nil, for: "owner", at: Self.created, by: Self.making())
        try store.deleteTag(tag.id, for: "owner", at: Self.later, by: Self.frank(from: 1))
        let after = try #require(try store.note(note.id, of: "owner"))
        #expect(after.userTagIds.isEmpty && after.version.number == 2 && after.version.changedBy?.id == "frank",
                "the note the tag left moved on, changed by the tag's deleter")
        #expect(throws: RecordChanged.self, "a page holding the note's old version") {
            try store.updateNote(note.id, body: nil, projectIds: [], userTagIds: [tag.id], selectedSummaryIds: [], for: "owner",
                                 at: Self.latest, by: Self.erin(from: 1))
        }
    }

    /// A record made before migration 13 has no row: version 0, made by no one known. A change from version 0 is made,
    /// and gives it version 1, changed by its author, with no maker; one from version 1 then is refused, once the next
    /// change has moved it on.
    @Test(arguments: UserStoreKind.available) func aRecordMadeBeforeHasVersionZero(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let tag = try store.createTag(named: "Old", for: "owner", at: Self.created, by: Self.making())
        try rows.run("DELETE FROM record_versions")
        #expect(try store.tag(tag.id, of: "owner")?.version == RecordVersion.none)
        try store.renameTag(tag.id, to: "Older", for: "owner", at: Self.later, by: Self.frank(from: 0))
        let version = try store.recordVersion(.tag, tag.id, of: "owner")
        #expect(version.number == 1 && version.madeBy == nil && version.madeAt == nil && version.changedBy?.id == "frank")
        #expect(throws: RecordChanged.self) { try store.renameTag(tag.id, to: "Oldest", for: "owner", at: Self.latest, by: Self.erin(from: 0)) }
    }

    /// A team's research imported by a member is made by that member, each record with its version 1; the versions are
    /// kept by space, so one id in two spaces has two; the team's records go with the team, and a member who leaves
    /// leaves what they made, still named.
    @Test(arguments: UserStoreKind.available) func aRecordImportedIntoATeamNamesWhoImportedIt(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        let project = "5E38D000-0000-4000-8000-0000000000C1"
        let projects = try #require(UserStoreSchema.table(for: "Project"))
        let values: [String: SQLiteValue] = [
            "id": .text(project), "name": .text("Laos"), "research_question": .null, "default_date_range_start": .null,
            "default_date_range_end": .null, "default_subject_tag_ids": .text("[]"), "default_country_tag_ids": .text("[]"),
            "lead_axis_weights": .null, "default_user_tag_ids": .text("[]"), "created_at": .null, "last_modified": .null,
        ]
        try store.importResearch(for: team, by: RecordEdit(by: "frank", at: Self.later)) { _ in
            [ImportWrite(projects.name, .add, row: ImportRow(values: values))]
        }
        let imported = try store.recordVersion(.project, project, of: team)
        #expect(imported.number == 1 && imported.madeBy == RecordAuthor(id: "frank", name: "Frank") && imported.madeAt == Self.later)
        // The same project in Erin's own space, imported there by her: another record, with its own version.
        try store.importResearch(for: "erin", by: RecordEdit(by: "erin", at: Self.latest)) { _ in
            [ImportWrite(projects.name, .add, row: ImportRow(values: values))]
        }
        #expect(try store.recordVersion(.project, project, of: "erin").madeBy?.id == "erin")
        #expect(try store.recordVersion(.project, project, of: team) == imported, "a space's versions are its own")

        // Frank leaves the server: what he made stays the team's, made by him, with the id his name was. The test's own
        // connection to app.db enforces foreign keys only when asked, as the store's does.
        if kind == .sqlite { try rows.run("PRAGMA foreign_keys = ON") }
        try rows.run("DELETE FROM users WHERE user_id = ?", [.text("frank")])
        let left = try store.recordVersion(.project, project, of: team)
        #expect(left.number == 1 && left.madeBy == RecordAuthor(id: "frank", name: "frank"))
        // The team goes, and its versions with it; Erin's stay.
        try rows.run("DELETE FROM users WHERE user_id = ?", [.text(team)])
        #expect(try rows.column("SELECT count(*) FROM record_versions WHERE space_id = ?", [.text(team)]) == ["0"])
        #expect(try store.recordVersion(.project, project, of: "erin").number == 1)
    }

    /// A review is made once and never changed: it names who made it, and a document reviewed again moves it on.
    @Test(arguments: UserStoreKind.available) func aReviewNamesWhoMadeIt(_ kind: UserStoreKind) async throws {
        let (store, _, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let review = try store.recordDocumentReview(of: Self.d1, contentHash: "h1", changeKind: nil, for: "owner", at: Self.created,
                                                    by: Self.making())
        let version = try store.recordVersion(.review, review.id, of: "owner")
        #expect(version.number == 1 && version.madeBy?.id == "erin")
    }
}
