// Tags in the user store (S14c), held to the app's rules: names trimmed and never empty, as its
// picker and editor make them; a deleted tag gone from every note, project and document, as
// `UserTagAdmin.deleteCascading` leaves them; a merged tag's references moved to the tag it joins,
// as `UserTagAdmin.merge` moves them; and one assignment per document and tag, as the picker's Done
// and the Research rail's × write them.

@testable import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import FRUSCoreKit
import Testing

@Suite struct UserTagTests {
    static let created = Date(timeIntervalSince1970: 1_792_800_000)  // 2026-10-24T00:00:00Z
    static let later = Date(timeIntervalSince1970: 1_792_803_600.25)  // an hour and a quarter second on
    static let laterText = "2026-10-24T01:00:00.250Z"
    static let d1 = DocumentKey(volumeId: "frus1961-63v06", documentId: "d1")
    static let d2 = DocumentKey(volumeId: "frus1961-63v06", documentId: "d2")

    /// A new store of `kind`, a second connection to it, and what holds them, which a test keeps until
    /// it ends: app.db, or the PostgreSQL store where the run has a database for it. The store tests
    /// that take a kind are the conformance suite (S14d), each run on every store `UserStoreKind.available`
    /// names.
    static func open(_ kind: UserStoreKind) async throws -> (RelationalUserStore, UserStoreRows, TestUserStore) {
        let test = try await TestUserStore.open(kind)
        return (test.store, test.rows, test)
    }

    /// A new app.db, a second connection to its file, and its folder, for what only SQLite shows.
    static func open() async throws -> (SQLiteUserStore, UserStoreRows, TemporaryDirectory) {
        let directory = try TemporaryDirectory()
        let url = directory.url.appendingPathComponent("app.db")
        let store = try await SQLiteUserStore(url: url, backupsDirectory: directory.url.appendingPathComponent("backups"))
        return (store, try UserStoreRows(url), directory)
    }

    @Test(arguments: UserStoreKind.available) func aTagsNameIsTrimmedAndNeverEmpty(_ kind: UserStoreKind) async throws {
        let (store, _, directory) = try await Self.open(kind)
        defer { withExtendedLifetime(directory) {} }
        let tag = try store.createTag(named: "  Primary source\n", for: "owner", at: Self.created)
        #expect(tag.name == "Primary source")
        #expect(UUID(uuidString: tag.id)?.uuidString == tag.id, "an uppercase uuidString, as the Mac's ids are")
        #expect(tag.createdAt == Self.created && tag.lastModified == Self.created)
        #expect(try store.tags(of: "owner") == [tag], "as stored")
        for name in ["", "   ", "\n\t "] {
            #expect(throws: TagStoreError.emptyName) { try store.createTag(named: name, for: "owner", at: Self.created) }
            #expect(throws: TagStoreError.emptyName) { try store.renameTag(tag.id, to: name, for: "owner", at: Self.later) }
        }
        #expect(try store.tags(of: "owner") == [tag], "nothing made or renamed")
        // Two tags may share a name: the app makes no check.
        _ = try store.createTag(named: "Primary source", for: "owner", at: Self.created)
        #expect(try store.tags(of: "owner").count == 2)
    }

    @Test(arguments: UserStoreKind.available) func tagsAreListedByNameAsTheAppSortsThemAndEachUsersAlone(_ kind: UserStoreKind) async throws {
        let (store, rows, directory) = try await Self.open(kind)
        defer { withExtendedLifetime(directory) {} }
        try rows.addUser("reader")
        for name in ["revisit", "Berlin", "berlin", "Africa", "Tag 10", "Tag 9", "Élysée"] {
            try store.createTag(named: name, for: "owner", at: Self.created)
        }
        try store.createTag(named: "Theirs", for: "reader", at: Self.created)
        // As the app's query sorts them, by Foundation's localized standard comparison: digits as
        // numbers, an accent after its letter, and a lowercase name before its capital.
        let names = try store.tags(of: "owner").map(\.name)
        #expect(names == ["Africa", "berlin", "Berlin", "Élysée", "revisit", "Tag 9", "Tag 10"], "\(names)")
        #expect(try store.tags(of: "reader").map(\.name) == ["Theirs"])
        let theirs = try #require(try store.tags(of: "reader").first)
        #expect(try store.tag(theirs.id, of: "owner") == nil, "another user's tag is not the owner's")
        #expect(throws: TagStoreError.tagNotFound(theirs.id)) { try store.deleteTag(theirs.id, for: "owner", at: Self.later) }
        #expect(try store.tags(of: "reader").count == 1)
    }

    @Test(arguments: UserStoreKind.available) func aRenameMovesLastModifiedOnlyWhenTheNameChanges(_ kind: UserStoreKind) async throws {
        let (store, _, directory) = try await Self.open(kind)
        defer { withExtendedLifetime(directory) {} }
        let tag = try store.createTag(named: "Revisit", for: "owner", at: Self.created)
        #expect(try store.renameTag(tag.id, to: " Revisit ", for: "owner", at: Self.later) == tag, "the editor's Save leaves it")
        let renamed = try store.renameTag(tag.id.lowercased(), to: "Read again", for: "owner", at: Self.later)
        #expect(renamed.name == "Read again" && renamed.createdAt == Self.created && renamed.lastModified == UserStoreDate.rounded(Self.later))
        #expect(try store.tag(tag.id, of: "owner") == renamed)
        #expect(throws: TagStoreError.tagNotFound("not-an-id")) { try store.renameTag("not-an-id", to: "x", for: "owner", at: Self.later) }
    }

    /// `UserTagAdmin.deleteCascading`: the id leaves every note and project, each changed one
    /// stamped as modified, and every assignment goes.
    @Test(arguments: UserStoreKind.available) func aDeletedTagLeavesNoReferenceBehind(_ kind: UserStoreKind) async throws {
        let (store, rows, directory) = try await Self.open(kind)
        defer { withExtendedLifetime(directory) {} }
        let doomed = try store.createTag(named: "Doomed", for: "owner", at: Self.created)
        let kept = try store.createTag(named: "Kept", for: "owner", at: Self.created)
        try rows.addNote("N1", tagIds: [kept.id, doomed.id])
        try rows.addNote("N2", tagIds: [kept.id])
        try rows.addNote("N3", tagIds: [doomed.id.lowercased()])
        try rows.addProject("P1", tagIds: [doomed.id, kept.id])
        try rows.addProject("P2", tagIds: [])
        try store.setTags([doomed.id, kept.id], of: Self.d1, for: "owner", at: Self.created)
        try store.setTags([doomed.id], of: Self.d2, for: "owner", at: Self.created.addingTimeInterval(1))

        let change = try store.deleteTag(doomed.id, for: "owner", at: Self.later)
        #expect(change == TagChange(documents: [Self.d1, Self.d2], notes: 2, projects: 1))
        #expect(try rows.note("N1") == [UserStoreRows.json([kept.id]), Self.laterText])
        #expect(try rows.note("N2") == [UserStoreRows.json([kept.id]), "2026-01-01T00:00:00.000Z"], "untouched")
        #expect(try rows.note("N3") == ["[]", Self.laterText], "an id written in lowercase is the same id")
        #expect(try rows.project("P1") == [UserStoreRows.json([kept.id]), Self.laterText])
        #expect(try rows.project("P2") == ["[]", "2026-01-01T00:00:00.000Z"])
        #expect(try store.tags(of: Self.d1, for: "owner") == [kept])
        #expect(try store.tags(of: Self.d2, for: "owner") == [])
        #expect(try rows.assignments().map(\.tagId) == [kept.id], "no assignment of it is left")
        #expect(try store.tags(of: "owner") == [kept])
        #expect(throws: TagStoreError.tagNotFound(doomed.id)) { try store.deleteTag(doomed.id, for: "owner", at: Self.later) }
    }

    /// `UserTagAdmin.merge`: every reference to the source names the target once, and the source
    /// goes. A document that carried both keeps one assignment of the target.
    @Test(arguments: UserStoreKind.available) func aMergedTagsReferencesMoveToTheTagItJoins(_ kind: UserStoreKind) async throws {
        let (store, rows, directory) = try await Self.open(kind)
        defer { withExtendedLifetime(directory) {} }
        let source = try store.createTag(named: "Cold War", for: "owner", at: Self.created)
        let target = try store.createTag(named: "Cold war", for: "owner", at: Self.created)
        let other = try store.createTag(named: "Berlin", for: "owner", at: Self.created)
        try rows.addNote("N1", tagIds: [source.id, other.id])
        try rows.addNote("N2", tagIds: [target.id, source.id])
        try rows.addNote("N3", tagIds: [other.id])
        try rows.addProject("P1", tagIds: [source.id])
        try store.setTags([source.id], of: Self.d1, for: "owner", at: Self.created)
        try store.setTags([target.id, source.id, other.id], of: Self.d2, for: "owner", at: Self.created.addingTimeInterval(1))
        let targetRowOnD2 = try #require(try rows.assignments().first { $0.documentId == "d2" && $0.tagId == target.id })

        let change = try store.mergeTag(source.id, into: target.id, for: "owner", at: Self.later)
        #expect(change == TagChange(documents: [Self.d1, Self.d2], notes: 2, projects: 1))
        #expect(try rows.note("N1") == [UserStoreRows.json([other.id, target.id]), Self.laterText], "the target after the rest")
        #expect(try rows.note("N2") == [UserStoreRows.json([target.id]), Self.laterText], "once")
        #expect(try rows.note("N3").last == "2026-01-01T00:00:00.000Z")
        #expect(try rows.project("P1") == [UserStoreRows.json([target.id]), Self.laterText])
        #expect(try store.tags(of: Self.d1, for: "owner") == [target])
        #expect(try store.tags(of: Self.d2, for: "owner") == [other, target])
        let d2 = try rows.assignments().filter { $0.documentId == "d2" }
        #expect(d2.filter { $0.tagId == target.id }.map(\.id) == [targetRowOnD2.id], "one per document and tag, the target's own")
        #expect(try store.tags(of: "owner") == [other, target], "the source is gone; the target is as it was")

        #expect(throws: TagStoreError.mergeIntoItself) { try store.mergeTag(target.id, into: target.id, for: "owner", at: Self.later) }
        #expect(throws: TagStoreError.tagNotFound(source.id)) { try store.mergeTag(other.id, into: source.id, for: "owner", at: Self.later) }
    }

    /// The app's `SavedSearch.repointTag`: a saved search that filtered by the source filters by the target, once and
    /// where it stood, in the tags' own space alone, since an import can leave one id in two. The counts of its runs go,
    /// a member's too, and when it was run stays. It moves to its next version, changed by whoever merged, so a page that
    /// read it before is refused. One by another tag, and one whose parameters don't decode, are as they were.
    @Test(arguments: UserStoreKind.available) func aMergedTagsSavedSearchesFilterByTheTagItJoins(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        try UserTeamTests.addMember("frank", to: team, as: .editor, rows)
        let source = try store.createTag(named: "Cold War", for: team, at: Self.created)
        let target = try store.createTag(named: "Cold war", for: team, at: Self.created)
        let other = try store.createTag(named: "Berlin", for: team, at: Self.created)
        let run = SavedSearchFreshness(lastRunAt: Self.created, matchCountAtLastRun: 7, indexedVolumeCountAtLastRun: 3,
                                       countedByPerson: true, deviceCounts: [.init(device: "here", matchCount: 7)])
        let mark = String(decoding: try #require(run.encoded), as: UTF8.self)
        func json(_ tags: [String]) throws -> String {
            var parameters = SearchParameters(keywords: "wheat")
            parameters.userTagIds = tags
            return String(decoding: try JSONEncoder().encode(parameters), as: UTF8.self)
        }
        func add(_ id: String, _ parameters: String, to space: String) throws {
            var values = UserSearchSetTests.savedSearch(id, "Held")
            values["parameters_data"] = .text(parameters)
            values["freshness_data"] = .text(mark)
            try store.addSearchSet(.savedSearches, values, for: space)
        }
        func held(_ id: String, of space: String) throws -> (tags: [String]?, run: SavedSearchFreshness?, modified: String?) {
            let values = try #require(try store.searchSet(.savedSearches, id: id, of: space)).values
            let parameters = values["parameters_data"]?.text.flatMap { try? JSONDecoder().decode(SearchParameters.self, from: Data($0.utf8)) }
            return (parameters?.userTagIds, SavedSearchFreshness.decoded(from: values["freshness_data"]?.text.map { Data($0.utf8) }),
                    values["last_modified"]?.text)
        }
        let ids = (1...4).map { "5A000000-0000-4000-8000-00000000000\($0)" }
        try add(ids[0], json([source.id, other.id]), to: team)
        try add(ids[1], json([other.id, source.id.lowercased(), target.id]), to: team)
        try add(ids[2], json([other.id]), to: team)
        let broken = "{\"userTagIds\":[\"\(source.id)\""
        try add(ids[3], broken, to: team)
        try add(ids[0], json([source.id, other.id]), to: "erin")
        try store.keepMemberSearchRun(mark, of: ids[0], by: "frank", in: team)

        let change = try store.mergeTag(source.id, into: target.id, for: team, at: Self.later, by: RecordEdit(by: "frank", at: Self.later))
        #expect(change == TagChange(documents: [], notes: 0, projects: 0, searches: 2))
        let counted = SavedSearchFreshness(lastRunAt: Self.created, matchCountAtLastRun: nil, indexedVolumeCountAtLastRun: 3)
        let first = try held(ids[0], of: team)
        #expect(first.tags == [target.id, other.id], "where the source stood")
        #expect(first.run == counted && first.modified == Self.laterText)
        #expect(try held(ids[1], of: team).tags == [other.id, target.id], "a search by both, by the target once")
        let members = try store.memberSearchRun(of: ids[0], by: "frank", in: team)
        #expect(SavedSearchFreshness.decoded(from: members.map { Data($0.utf8) }) == counted, "a member's own run too")
        let version = try store.recordVersion(.savedSearch, ids[0], of: team)
        #expect(version.number == 2 && version.changedBy?.id == "frank")
        #expect(throws: RecordChanged.self, "a page that read the search before the merge") {
            try store.deleteSearchSet(.savedSearches, id: ids[0], for: team, by: UserRecordVersionTests.erin(from: 1))
        }

        let unrelated = try held(ids[2], of: team)
        #expect(unrelated.tags == [other.id] && unrelated.run == run && unrelated.modified != Self.laterText)
        #expect(try store.searchSet(.savedSearches, id: ids[3], of: team)?.values["parameters_data"] == .text(broken))
        let elsewhere = try held(ids[0], of: "erin")
        #expect(elsewhere.tags == [source.id, other.id] && elsewhere.run == run, "the same id in another space is another tag")
        for id in [ids[2], ids[3]] { #expect(try store.recordVersion(.savedSearch, id, of: team).number == 1) }
        #expect(try store.recordVersion(.savedSearch, ids[0], of: "erin").number == 1)
    }

    /// A run counts what a saved search finds and only then keeps its mark, and two tags can be merged in between: a count by
    /// the tag that is gone is kept nowhere, on the search or as a team member's, though the run's time is. One that counted
    /// by the search as it stands is kept whole. A run moves no version on.
    @Test(arguments: UserStoreKind.available) func aRunThatAMergeOvertookIsKeptWithoutItsCount(_ kind: UserStoreKind) async throws {
        let (store, rows, test) = try await UserTeamTests.open(kind)
        defer { withExtendedLifetime(test) {} }
        let team = try store.makeTeam(named: "Cuba Desk", manager: "erin", makingManager: false, at: Self.created).id
        try UserTeamTests.addMember("frank", to: team, as: .editor, rows)
        let source = try store.createTag(named: "Cold War", for: team, at: Self.created)
        let target = try store.createTag(named: "Cold war", for: team, at: Self.created)
        var parameters = SearchParameters(keywords: "wheat")
        parameters.userTagIds = [source.id]
        let read = String(decoding: try JSONEncoder().encode(parameters), as: UTF8.self)
        let id = "5A000000-0000-4000-8000-000000000001"
        var values = UserSearchSetTests.savedSearch(id, "Held")
        values["parameters_data"] = .text(read)
        try store.addSearchSet(.savedSearches, values, for: team)

        let run = SavedSearchFreshness(lastRunAt: Self.later, matchCountAtLastRun: 7, indexedVolumeCountAtLastRun: 3, countedByPerson: true)
        let mark = String(decoding: try #require(run.encoded), as: UTF8.self)
        /// The two marks, the search's own and Frank's, once a run that counted by `parameters` is kept as each.
        func kept(counting parameters: String?) throws -> [SavedSearchFreshness?] {
            let row = try #require(try store.keepSearchRun(mark, of: id.lowercased(), counting: parameters, for: team))
            #expect(try store.keepMemberSearchRun(mark, of: id.lowercased(), counting: parameters, by: "frank", in: team))
            #expect(try row == store.searchSet(.savedSearches, id: id, of: team), "the row as it stands")
            return [row.values["freshness_data"]?.text, try store.memberSearchRun(of: id, by: "frank", in: team)]
                .map { SavedSearchFreshness.decoded(from: $0.map { Data($0.utf8) }) }
        }
        #expect(try kept(counting: read) == [run, run])
        try store.mergeTag(source.id, into: target.id, for: team, at: Self.later, by: RecordEdit(by: "erin", at: Self.later))
        let uncounted = SavedSearchFreshness(lastRunAt: Self.later, matchCountAtLastRun: nil, indexedVolumeCountAtLastRun: 3)
        #expect(try kept(counting: read) == [uncounted, uncounted], "counted by the tag that is gone")
        let now = try #require(try store.searchSet(.savedSearches, id: id, of: team)?.values["parameters_data"]?.text)
        #expect(try now != read && kept(counting: now) == [run, run])
        #expect(try store.recordVersion(.savedSearch, id, of: team).number == 2, "the merge's alone")
        #expect(try store.keepSearchRun(mark, of: "5A000000-0000-4000-8000-000000000009", counting: nil, for: team) == nil, "no such search")
    }

    /// The picker's Done: the document carries exactly the tags asked for, one assignment each, and
    /// a tag it kept keeps its assignment.
    @Test(arguments: UserStoreKind.available) func aDocumentsTagsAreSetOneAssignmentEach(_ kind: UserStoreKind) async throws {
        let (store, rows, directory) = try await Self.open(kind)
        defer { withExtendedLifetime(directory) {} }
        let a = try store.createTag(named: "A", for: "owner", at: Self.created)
        let b = try store.createTag(named: "B", for: "owner", at: Self.created)
        let c = try store.createTag(named: "C", for: "owner", at: Self.created)
        #expect(try store.setTags([b.id, a.id, b.id.lowercased()], of: Self.d1, for: "owner", at: Self.created) == [a, b])
        let first = try rows.assignments()
        #expect(first.count == 2)
        // A duplicate an import left, and an assignment of a tag the user no longer has.
        try rows.addAssignment("DUPLICATE", documentId: "d1", tagId: a.id, createdAt: "2026-10-24T00:30:00.000Z")
        try rows.addAssignment("DANGLING", documentId: "d1", tagId: UUID().uuidString)
        #expect(try store.tags(of: Self.d1, for: "owner") == [a, b], "a dangling assignment names nothing")

        #expect(try store.setTags([a.id, c.id], of: Self.d1, for: "owner", at: Self.later) == [a, c])
        let now = try rows.assignments()
        #expect(now.count == 2)
        #expect(now.first { $0.tagId == a.id }?.id == first.first { $0.tagId == a.id }?.id, "A keeps its oldest assignment")
        #expect(!now.contains { $0.id == "DUPLICATE" || $0.id == "DANGLING" })

        // A tag the user has not: refused, and nothing changed.
        let unknown = UUID().uuidString
        #expect(throws: TagStoreError.tagNotFound(unknown)) { try store.setTags([b.id, unknown], of: Self.d1, for: "owner", at: Self.later) }
        #expect(try store.tags(of: Self.d1, for: "owner") == [a, c])
        #expect(try store.setTags([], of: Self.d1, for: "owner", at: Self.later) == [])
        #expect(try rows.assignments().isEmpty)
    }

    /// The Research rail's ×: one tag off one document, every assignment of it there.
    @Test(arguments: UserStoreKind.available) func aTagIsTakenOffOneDocument(_ kind: UserStoreKind) async throws {
        let (store, rows, directory) = try await Self.open(kind)
        defer { withExtendedLifetime(directory) {} }
        let a = try store.createTag(named: "A", for: "owner", at: Self.created)
        let b = try store.createTag(named: "B", for: "owner", at: Self.created)
        try store.setTags([a.id, b.id], of: Self.d1, for: "owner", at: Self.created)
        try store.setTags([a.id], of: Self.d2, for: "owner", at: Self.created)
        try rows.addAssignment("DUPLICATE", documentId: "d1", tagId: a.id)
        #expect(try store.removeTag(a.id, from: Self.d1, for: "owner") == [b])
        #expect(try store.tags(of: Self.d2, for: "owner") == [a], "the other document keeps it")
        #expect(try store.removeTag(a.id, from: Self.d1, for: "owner") == [b], "again changes nothing")
        #expect(throws: TagStoreError.tagNotFound("x")) { try store.removeTag("x", from: Self.d1, for: "owner") }
    }

    /// Add Documents' Tags tab reads every assignment of the user's (PLAN's S25d), each as it was written, in
    /// the order the store took them, as an export reads them, which stands for the app's fetch with no
    /// sort: not by when each was made, a time an import brings from another device, or none.
    @Test(arguments: UserStoreKind.available) func aUsersAssignmentsAreReadInTheOrderTheStoreTookThem(_ kind: UserStoreKind) async throws {
        let (store, rows, directory) = try await Self.open(kind)
        defer { withExtendedLifetime(directory) {} }
        try rows.addUser("reader")
        let a = try store.createTag(named: "A", for: "owner", at: Self.created)
        let b = try store.createTag(named: "B", for: "owner", at: Self.created)
        #expect(try store.tagAssignments(of: "owner").isEmpty)
        // The picker's Done writes them in the order it was given them.
        try store.setTags([b.id, a.id], of: Self.d2, for: "owner", at: Self.later)
        // As an import writes them: a later time first, then none, a tag's id in lower case, and an older
        // assignment of a tag the user no longer has; and another user's.
        try rows.addAssignment("IMPORTED", documentId: "d1", tagId: a.id, createdAt: "2026-12-01T00:00:00.000Z")
        try rows.run("INSERT INTO tag_assignments (user_id, id, volume_id, document_id, tag_id) VALUES (?, ?, ?, ?, ?)",
                     [.text("owner"), .text("UNDATED"), .text("frus1964-68v30"), .text("d5"), .text(b.id.lowercased())])
        let gone = UUID().uuidString
        try rows.addAssignment("DANGLING", documentId: "d3", tagId: gone, createdAt: "2020-01-01T00:00:00.000Z")
        try rows.addAssignment("THEIRS", user: "reader", documentId: "d1", tagId: a.id)

        let read = try store.tagAssignments(of: "owner")
        #expect(read.count == 5)
        #expect(read.prefix(2).map(\.tagId) == [b.id, a.id] && read.prefix(2).allSatisfy { $0.document == Self.d2 })
        #expect(read.prefix(2).allSatisfy { $0.createdAt == UserStoreDate.date(Self.laterText) })
        #expect(Array(read.dropFirst(2)) == [
            TagAssignmentRecord(id: "IMPORTED", volumeId: "frus1961-63v06", documentId: "d1", tagId: a.id,
                                createdAt: UserStoreDate.date("2026-12-01T00:00:00.000Z")),
            TagAssignmentRecord(id: "UNDATED", volumeId: "frus1964-68v30", documentId: "d5", tagId: b.id.lowercased(), createdAt: nil),
            TagAssignmentRecord(id: "DANGLING", volumeId: "frus1961-63v06", documentId: "d3", tagId: gone,
                                createdAt: UserStoreDate.date("2020-01-01T00:00:00.000Z")),
        ])
        #expect(try store.tagAssignments(of: "reader").map(\.id) == ["THEIRS"], "each user's alone")
        // A merge re-points an assignment where it stands.
        try store.mergeTag(b.id, into: a.id, for: "owner", at: Self.later)
        #expect(try store.tagAssignments(of: "owner").map(\.id) == read.map(\.id).filter { $0 != read[0].id },
                "d2 kept A's own assignment, and the undated one is A's now")
    }

    @Test func theAppsRewritesOfAListOfIds() {
        #expect(TagReferences.removing("A", from: ["B", "C"]) == nil)
        #expect(TagReferences.removing("A", from: ["A", "B", "A"]) == ["B"])
        #expect(TagReferences.repointing("A", to: "T", in: ["A", "B"]) == ["B", "T"])
        #expect(TagReferences.repointing("A", to: "T", in: ["T", "A"]) == ["T"])
        #expect(TagReferences.repointing("A", to: "T", in: ["B"]) == nil)
        #expect(TagReferences.decode("not json") == nil && TagReferences.encode(["A", "B"]) == #"["A","B"]"#)
    }
}
