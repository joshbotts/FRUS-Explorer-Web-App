// The gate of copies (PLAN's S39b), on every store `UserStoreKind.available` names: a copy of each kind of record says what
// the original says and shares no id with it, so that a Mac library that imports both keeps both, by the kit's own plan of
// an import (`ResearchImportPlan`). It holds for each record of `ImportFixtures.everyType`, which has every kind with every
// field a file of version 8 carries, however it's copied: straight into another space, or sent to someone who keeps it.
// Then the same into a space where one import has brought the same records under the same ids: each row a copy makes is new
// beside them, and what goes with it that is there already is used as it is.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
@testable import FRUSParity
import Foundation
import Testing

@testable import FRUSLightAPI

@Suite struct CopyParityTests {
    static let created = Date(timeIntervalSince1970: 1_797_000_000)
    static let copied = created.addingTimeInterval(3_600)

    /// How a record comes to be copied: straight into another space, or sent to someone, who keeps it as their own.
    enum Way: CaseIterable { case straight, sent }

    /// A store where `owner` has what an envelope brings, with the two places a copy of it goes: Cuba Desk, a team of
    /// theirs, and the space of Erin, who is in it.
    struct Spaces {
        let test: TestUserStore
        let team: String
        var store: RelationalUserStore { test.store }

        init(_ kind: UserStoreKind, holding envelope: ResearchDataEnvelope) async throws {
            test = try await TestUserStore.open(kind)
            let store = test.store
            try store.addAccount("erin", displayName: "Erin", role: .reader, passwordHash: "h", at: created)
            team = try store.makeTeam(named: "Cuba Desk", manager: "owner", makingManager: false, at: created).id
            try store.setMember("erin", role: .viewer, in: team, makingPerson: false, at: created)
            try bring(envelope, into: "owner")
        }

        func bring(_ envelope: ResearchDataEnvelope, into space: String) throws {
            _ = try MacImport.run(envelope, into: store, for: space, includingInstanceWide: false, by: RecordEdit(by: "owner", at: created))
        }

        /// Where a copy goes.
        func space(_ way: Way) -> String { way == .straight ? team : "erin" }

        @discardableResult
        func copy(_ kind: RecordKind, _ id: UUID, withNotes: Bool, _ way: Way) throws -> CopyOutcome {
            switch way {
            case .straight:
                return try store.copyRecord(from: "owner", to: team, by: "owner", at: copied) { from, to in
                    try CopyPlan.writes(RecordPack(kind, id, withNotes: withNotes, from: from, at: copied), into: to, at: copied)
                }
            case .sent:
                try store.sendCopy(from: "owner", to: "erin", by: "owner", signingInBy: .none, at: copied) { from in
                    let pack = try RecordPack(kind, id, withNotes: withNotes, from: from, at: copied)
                    return (copy: try pack.sent(CopySummary(pack)), answer: ())
                }
                let item = try #require(try store.inbox(of: "erin").first)
                return try store.keepCopy(item.id, for: "erin", at: copied) { copy, to in try CopyPlan.writes(RecordPack(copy), into: to, at: copied) }
            }
        }

        /// What `space` holds, as its export gives it to a Mac.
        func file(_ space: String) throws -> Data {
            try ResearchExport.file(from: store, for: space, ResearchExport.Options(includeGeneratedSummaries: true, includingInstanceWide: false,
                                                                                    exportedAt: copied))
        }

        func empty(_ space: String) throws { try store.eraseResearch(of: space, expected: try store.researchHoldings(of: space)) }
    }

    // MARK: The library

    /// `everyType`, and what names records that are gone: a collection whose entries chose a note, a highlight and a
    /// headnote that are, and one that chose no highlight; and a saved search for a tag that is.
    static var library: ResearchDataEnvelope {
        let id = ImportFixtures.id
        var envelope = ImportFixtures.everyType(formatVersion: 8)
        var gone = CollectionEntryExport(id: id(59), documentId: "d3", volumeId: "frus1961-63v06", sortOrder: 0, researchNoteId: id(9),
                                         selectedNoteIds: [id(9)], kind: "document", level: 1, selectedHighlightIds: [id(19)])
        gone.headnoteSummaryId = id(79)
        gone.summaryPromptIdOverride = ImportFixtures.standardPrompt
        let none = CollectionEntryExport(id: id(60), documentId: "d3", volumeId: "frus1961-63v06", sortOrder: 1, selectedNoteIds: [], kind: "document",
                                         level: 1, selectedHighlightIds: [CollectionSelectedPassages.noneChosen])
        var collection = envelope.collections[2]
        collection.id = id(58)
        collection.name = "What is gone"
        collection.savedSearchId = nil
        collection.entries = [gone, none]
        envelope.collections.append(collection)
        envelope.savedSearches.append(SavedSearchExport(id: id(92), name: "A deleted tag's", parameters: SearchParameters(
            keywords: "Zapata", userTagIds: [id(29).uuidString]), createdAt: ImportFixtures.date("2026-06-09T00:00:00Z"), lastModified: nil))
        return envelope
    }

    /// A record of the library that can be copied, by the number its id ends in, whether its notes were asked for, and what
    /// goes with it, itself among them, by type.
    struct Case: CustomStringConvertible {
        let kind: RecordKind
        let id: Int
        var withNotes = false
        let going: [Int]
        var description: String { "\(kind.rawValue) \(id)\(withNotes ? " with its notes" : "")" }
    }

    static let cases = [
        // A note, with the highlight linked to it, the summary attached to it, that summary's prompt, and its tags.
        Case(kind: .note, id: 1, going: [1, 10, 70, 80, 20]),
        Case(kind: .note, id: 2, going: [2, 20, 21]),
        // Its project, its tag and its summary are gone already.
        Case(kind: .note, id: 3, going: [3]),
        Case(kind: .highlight, id: 10, going: [10]), Case(kind: .highlight, id: 11, going: [11]), Case(kind: .highlight, id: 12, going: [12]),
        // A tag, with the documents it's on.
        Case(kind: .tag, id: 20, going: [20, 30]), Case(kind: .tag, id: 21, going: [21, 31]),
        // A collection: the note it chose, asked for or not, and its highlight; the summary printed in place of the text, and
        // its prompt; and a headnote's draft.
        Case(kind: .collection, id: 50, withNotes: true, going: [50, 51, 52, 53, 54, 55, 1, 20, 10, 70, 73, 80]),
        Case(kind: .collection, id: 50, going: [50, 51, 52, 53, 54, 55, 10, 70, 73, 80]),
        // A smart one, with its search, and that search's tag; one whose search is gone; and one with an entry that chose what
        // is, and another that chose no note, and so prints the one on its document, with all that goes with it.
        Case(kind: .collection, id: 56, going: [56, 90, 20]), Case(kind: .collection, id: 57, going: [57]),
        Case(kind: .collection, id: 58, withNotes: true, going: [58, 59, 60, 1, 10, 70, 80, 20]),
        Case(kind: .collectionTemplate, id: 190, going: [190]), Case(kind: .collectionTemplate, id: 191, going: [191]),
        // A project, with the tag of its focus, and nothing filed under it.
        Case(kind: .project, id: 40, going: [40, 20]), Case(kind: .project, id: 41, going: [41]),
        Case(kind: .savedSearch, id: 90, going: [90, 20]), Case(kind: .savedSearch, id: 91, going: [91]), Case(kind: .savedSearch, id: 92, going: [92]),
        Case(kind: .workingCorpus, id: 120, going: [120]), Case(kind: .volumeScope, id: 140, going: [140]),
        Case(kind: .visitPlan, id: 130, going: [130, 131, 135, 132, 136]),
        // A summary, with its prompt where that is the researcher's own.
        Case(kind: .summary, id: 70, going: [70, 80]), Case(kind: .summary, id: 71, going: [71]), Case(kind: .summary, id: 72, going: [72, 81]),
    ]

    /// Every record of the library of a kind that can be copied is one of the cases, but a headnote's draft, which goes with
    /// its collection alone; and every kind is one of them, but the two that can't be.
    @Test func everyRecordThatCanBeCopiedIsACase() throws {
        let library = Self.library
        let records: [(RecordKind, [UUID])] = [
            (.note, library.notes.map(\.id)), (.highlight, library.highlights.map(\.id)), (.tag, library.tags.map(\.id)),
            (.collection, library.collections.map(\.id)), (.collectionTemplate, library.collectionTemplates.map(\.id)),
            (.project, library.projects.map(\.id)), (.savedSearch, library.savedSearches.map(\.id)),
            (.workingCorpus, library.workingCorpora.map(\.id)), (.volumeScope, library.customVolumeScopes.map(\.id)),
            (.visitPlan, library.archiveVisits.map(\.id)), (.summary, library.summaries.filter { $0.isHeadnoteDraft != true }.map(\.id)),
        ]
        #expect(records.map(\.0.rawValue).sorted() == RecordPack.kinds.map(\.rawValue).sorted())
        #expect(Set(RecordKind.allCases).subtracting(RecordPack.kinds) == [.documentTags, .review])
        for (kind, ids) in records {
            #expect(Set(ids) == Set(Self.cases.filter { $0.kind == kind }.map { ImportFixtures.id($0.id) }), "\(kind.rawValue)")
        }
    }

    // MARK: The gate

    /// A copy of each record says what the original says, with the records that go with it, and nothing more: each field of
    /// each, but the ids and the dates that are its own, with what its ids name in place of them. No id is in both, but a
    /// prompt's of the Mac's own, which is no record of either. And a Mac library that has imported either keeps both once
    /// it imports the other: the kit's plan adds every record, and replaces and keeps none.
    @Test(arguments: UserStoreKind.available) func aCopyOfEachKindSaysWhatTheOriginalSaysAndSharesNoIdWithIt(_ kind: UserStoreKind) async throws {
        let spaces = try await Spaces(kind, holding: Self.library)
        defer { withExtendedLifetime(spaces.test) {} }
        let original = try spaces.file("owner")
        for record in Self.cases {
            for way in Way.allCases {
                let space = spaces.space(way)
                // The space has its own projects of the originals' names, which the copy is filed under.
                var own: Set<UUID> = []
                for name in ["Bay of Pigs review", "Nicaragua, 1894"] {
                    let id = UUID()
                    try spaces.test.rows.addProject(id.uuidString, user: space, name: name)
                    own.insert(id)
                }
                let copy = try spaces.copy(record.kind, ImportFixtures.id(record.id), withNotes: record.withNotes, way)
                #expect(copy.projectsLeft.isEmpty, "\(record), \(way)")
                let file = try spaces.file(space)
                let (says, said) = (try Self.said(file, besides: own), try Self.said(original, of: Set(record.going.map(ImportFixtures.id))))
                for type in Set(says.keys).union(said.keys).sorted() {
                    #expect(says[type] == said[type], "\(record), \(way): \(type)")
                }
                let shared = Self.ids(in: file).intersection(Self.ids(in: original))
                #expect(shared.isSubset(of: [ImportFixtures.standardPrompt, ImportFixtures.headnotePrompt, CollectionSelectedPassages.noneChosen]),
                        "\(record), \(way): \(shared)")
                let made = try #require(UUID(uuidString: copy.id), "\(record), \(way)")
                #expect(Self.ids(in: file).contains(made), "\(record), \(way)")
                for (first, second) in [(original, file), (file, original)] {
                    let plan = ResearchImportPlan(file: try ResearchImportFile(data: second), library: ResearchLibrarySnapshot(try MacImport.envelope(of: first)))
                    #expect(plan.report.types.allSatisfy { $0.added == $0.inFile }, "\(record), \(way): \(plan.report.types.filter { $0.added != $0.inFile })")
                }
                try spaces.empty(space)
            }
        }
        #expect(try spaces.file("owner") == original, "the originals are as they were")
    }

    /// Into a space where an import has brought the same records under the same ids, a copy is new beside them: the kit's plan
    /// adds the rows it made, and keeps every record that was there as it was. What goes with it that is there already is
    /// used as it is, and counted so, but the highlight linked to a copied note, since a highlight is linked to one note; a
    /// tag there of the copied tag's name takes its documents; and a template there with its settings refuses it.
    @Test(arguments: UserStoreKind.available) func aCopyIsNewBesideTheRecordsOneImportBroughtIntoBothSpaces(_ kind: UserStoreKind) async throws {
        let spaces = try await Spaces(kind, holding: Self.library)
        defer { withExtendedLifetime(spaces.test) {} }
        for way in Way.allCases {
            let space = spaces.space(way)
            try spaces.bring(Self.library, into: space)
            for record in Self.cases {
                let label = "\(record), \(way)"
                let (id, before) = (ImportFixtures.id(record.id), try spaces.file(space))
                let there = try Self.records(in: before)
                func made() throws -> [String: Int] {
                    let plan = ResearchImportPlan(file: try ResearchImportFile(data: try spaces.file(space)),
                                                  library: ResearchLibrarySnapshot(try MacImport.envelope(of: before)))
                    #expect(plan.report.replaced == 0 && plan.report.kept == there, "\(label): every record there as it was")
                    return Dictionary(uniqueKeysWithValues: plan.report.types.filter { $0.added > 0 }.map { ($0.model.rawValue, $0.added) })
                }
                if record.kind == .collectionTemplate {
                    let refusal = try #require(throws: APIProblem.self, "\(label)") { try spaces.copy(.collectionTemplate, id, withNotes: false, way) }
                    #expect(refusal.code == "TEMPLATE_REFUSED", "\(label)")
                    #expect(try made().isEmpty, "\(label)")
                    for item in try spaces.store.inbox(of: "erin") { try spaces.store.dismissInboxItem(item.id, for: "erin") }
                    continue
                }
                let copy = try spaces.copy(record.kind, id, withNotes: record.withNotes, way)
                #expect(copy.tagsMade.isEmpty && copy.projectsLeft.isEmpty, "\(label): \(copy)")
                #expect(copy.joined == (record.kind == .tag) && (copy.id == id.uuidString) == copy.joined, "\(label): \(copy)")
                let found = copy.with.filter { !(record.kind == .note && $0.what == .highlight) }
                #expect(found.allSatisfy { $0.found == $0.count }, "\(label): \(copy.with)")
                let expected: [String: Int] = switch record.kind {
                case .note: record.id == 1 ? ["ResearchNote": 1, "DocumentHighlight": 1] : ["ResearchNote": 1]
                case .highlight: ["DocumentHighlight": 1]
                case .tag: [:]
                case .collection:
                    [50: ["Collection": 1, "CollectionEntry": 5, "GeneratedSummary": 1], 58: ["Collection": 1, "CollectionEntry": 2]][record.id] ?? ["Collection": 1]
                case .project: ["Project": 1]
                case .savedSearch: ["SavedSearch": 1]
                case .workingCorpus: ["WorkingCorpus": 1]
                case .volumeScope: ["CustomVolumeScope": 1]
                case .visitPlan: ["ArchiveVisitPlan": 1, "ArchiveVisitDocument": 2, "ArchiveVisitTarget": 2]
                case .summary: ["GeneratedSummary": 1]
                case .collectionTemplate, .documentTags, .review: [:]
                }
                #expect(try made() == expected, "\(label)")
            }
        }
    }

    // MARK: Reading the files

    typealias JSON = ExportCheck.JSONValue

    /// Every id in `file`, whatever it's of.
    static func ids(in file: Data) -> Set<UUID> {
        Set(String(decoding: file, as: UTF8.self).matches(of: /[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}/).compactMap { UUID(uuidString: String($0.output)) })
    }

    /// How many records an import of `file` counts.
    static func records(in file: Data) throws -> Int {
        ResearchImportPlan(file: try ResearchImportFile(data: file), library: ResearchLibrarySnapshot()).report.types.reduce(0) { $0 + $1.inFile }
    }

    /// The dates of a record, which are its copy's own, and a saved search's last run, which a copy hasn't had.
    private static let itsOwn: Set<String> = ["createdAt", "lastModified", "lastRunAt", "matchCountAtLastRun", "indexedVolumeCountAtLastRun"]
    /// Where an id that names nothing is a prompt's of the Mac's own.
    private static let prompts: Set<String> = ["promptId", "summaryPromptId", "summaryPromptIdOverride"]
    /// Where one is dropped, the record reading alike without it: in a note, a project or a headnote.
    private static let droppable: [String: Set<String>] = [
        "notes": ["projectIds", "userTagIds", "selectedSummaryIds"], "projects": ["defaultUserTagIds"], "collections": ["projectIds", "headnoteSummaryId"],
    ]

    /// What the records of `file` say, by type, in order of their words: each as its JSON, with the words of what each of its
    /// ids names in the id's place, "nothing" for one that names none, and without the dates that are its own. Of the file,
    /// the records under the ids `going` alone, or all but those of `besides`; where only some go, a note that stays isn't
    /// named by those that do.
    static func said(_ file: Data, of going: Set<UUID>? = nil, besides: Set<UUID> = []) throws -> [String: [String]] {
        var types: [String: [JSON]] = [:]
        for case (let type, .array(let records)) in try JSONDecoder().decode([String: JSON].self, from: file) { types[type] = records }
        func id(_ record: JSON) -> UUID? {
            guard case .object(let fields) = record, case .string(let id) = fields["id"] else { return nil }
            return UUID(uuidString: id)
        }
        var names: [UUID: String] = [:]
        for (type, records) in types {
            for record in records {
                guard case .object(let fields) = record, let own = id(record) else { continue }
                let words = ["bodyText", "selectedText", "responseText", "name", "documentId"].compactMap { key -> String? in
                    if case .string(let text) = fields[key] { text } else { nil }
                }
                let name = "\(type): \(words.first ?? "")"
                names[own] = name
                // The parts of a collection and of a visit, by their places in it.
                for part in ["entries", "tiers", "documents", "targets"] {
                    guard case .array(let parts) = fields[part] else { continue }
                    for (place, held) in parts.enumerated() { if let its = id(held) { names[its] = "\(part) \(place) of \(name)" } }
                }
            }
        }
        let staying = going.map { going in Set((types["notes"] ?? []).compactMap(id)).subtracting(going) } ?? []

        /// `value`, what `key` of a record of `type` says, or nil for what it says no longer.
        func words(_ value: JSON, _ key: String, _ type: String) -> JSON? {
            switch value {
            case .string(let text):
                guard let id = UUID(uuidString: text) else { return value }
                if staying.contains(id) { return nil }
                if let name = names[id] { return .string(name) }
                if prompts.contains(key) || id == CollectionSelectedPassages.noneChosen { return value }
                return droppable[type]?.contains(key) == true ? nil : .string("nothing")
            case .array(let list): return .array(list.compactMap { words($0, key, type) })
            case .object(let fields):
                return .object(fields.reduce(into: [:]) { said, field in
                    if !itsOwn.contains(field.key) { said[field.key] = words(field.value, field.key, type) }
                })
            case .null, .bool, .number: return value
            }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var said: [String: [String]] = [:]
        for (type, records) in types {
            let told = try records.filter { record in id(record).map { going?.contains($0) ?? !besides.contains($0) } ?? false }
                .compactMap { words($0, "", type) }.map { String(decoding: try encoder.encode($0), as: UTF8.self) }
            if !told.isEmpty { said[type] = told.sorted() }
        }
        return said
    }
}
