// Sort by Date and its Undo (PLAN's S42b, the app's L173). First the rule over the server's values, on the app's own fixture
// and cases (`CollectionDateSortTests`, in FRUSExplorerTests/CollectionTests.swift): the order before, after and after Undo,
// the line that says what moved, a second sort that keeps the way back, and how long Undo is offered. Then the routes over
// the index: what the sort's answer says and gives, what its Undo puts back, and what each refuses. Last, two members of a
// team on one collection, on both stores: the Undo of an order someone else has changed since is refused, and one of an
// order they have left alone keeps what they changed beside it.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionDateSortTests {

    // MARK: - The rule

    enum Row {
        case document(String)
        case heading(String, level: Int = 1)
        case note
        case bibliography
    }

    /// The collection as the app's test arranges one: a document ahead of the first heading, two sections, a note inside one,
    /// and a Bibliography at the end.
    static let arranged: [Row] = [
        .document("d1"), .heading("Berlin"), .document("d2"), .note, .document("d3"),
        .heading("Cuba"), .document("d4"), .document("d5"), .bibliography,
    ]
    static let asArranged = ["d1", "§Berlin", "d2", "note", "d3", "§Cuba", "d4", "d5", "[bibliography]"]

    /// Each document's day, as the index gives it: by date the five run d3, d5, d2, d4, d1.
    static let dates = ["v1/d1": "1962-10-22", "v1/d2": "1961-08-13", "v1/d3": "1958-11-10",
                        "v1/d4": "1962-10-16", "v1/d5": "1961-04-17"]
    static let time = Date(timeIntervalSince1970: 0)

    static func collection(_ rows: [Row]) -> CollectionExport {
        var collection = CollectionRoutes.newCollection(name: "Berlin", projectIds: [], at: time)
        collection.entries = rows.enumerated().map { position, row in
            var entry = CollectionEditing.newEntry(documentId: "", volumeId: "", sortOrder: position, at: time)
            switch row {
            case .document(let id):
                entry.documentId = id
                entry.volumeId = "v1"
            case .heading(let title, let level):
                entry.kind = CollectionEntryKind.heading.rawValue
                entry.text = title
                entry.level = level
            case .note:
                entry.kind = CollectionEntryKind.prose.rawValue
                entry.text = "note"
            case .bibliography:
                entry.kind = CollectionEntryKind.generated.rawValue
                entry.generatedBlockType = CollectionGeneratedBlockType.bibliography.rawValue
            }
            return entry
        }
        return collection
    }

    /// The outline as words.
    static func names(_ collection: CollectionExport) -> [String] {
        collection.entries.map { entry in
            switch entry.entryKind {
            case .document: entry.documentId
            case .heading: "§\(entry.text ?? "")"
            case .generated: "[\(entry.generatedBlockType ?? "")]"
            default: entry.text ?? ""
            }
        }
    }

    @discardableResult
    static func sort(_ scope: CollectionEditing.DateSortScope, _ collection: inout CollectionExport,
                     after last: CollectionDateSortOrders? = nil) -> CollectionEditing.DateSort {
        CollectionEditing.sortByDate(scope, in: &collection, documentDates: dates, manifest: [], after: last)
    }

    /// Across the whole collection the documents go by date through the places documents hold: d3 leaves *Berlin* for the
    /// place ahead of it, d5 leaves *Cuba* for *Berlin*, and d1 goes under *Cuba*, three in another section. Undo puts every
    /// entry back in its place.
    @Test func acrossTheWholeCollectionThenUndo() {
        var collection = Self.collection(Self.arranged)
        let start = collection
        #expect(Self.names(collection) == Self.asArranged)
        let sort = Self.sort(.wholeCollection, &collection)
        #expect(Self.names(collection) == ["d3", "§Berlin", "d5", "note", "d2", "§Cuba", "d4", "d1", "[bibliography]"])
        #expect(collection.entries.map(\.sortOrder) == Array(0..<9))
        #expect(sort.documentCount == 5 && sort.changedSectionCount == 3)
        #expect(sort.sentence == "Sorted 5 documents by date. That moved 3 of them to another section.")
        #expect(sort.orders.before == start.entries.map(\.id) && sort.orders.after == collection.entries.map(\.id))

        #expect(CollectionEditing.undoSort(sort.orders, in: &collection))
        #expect(collection == start, "Undo left \(Self.names(collection))")
    }

    /// Within each section none leaves the one it was in, and the line says no more than that they were sorted.
    @Test func withinEachSectionThenUndo() {
        var collection = Self.collection(Self.arranged)
        let start = collection
        let sort = Self.sort(.withinSections, &collection)
        #expect(Self.names(collection) == ["d1", "§Berlin", "d3", "note", "d2", "§Cuba", "d5", "d4", "[bibliography]"])
        #expect(sort.changedSectionCount == 0)
        #expect(sort.sentence == "Sorted 5 documents by date.")
        #expect(CollectionEditing.undoSort(sort.orders, in: &collection))
        #expect(collection == start, "Undo left \(Self.names(collection))")
    }

    /// Sorts in a row are one change to the reader's order: the second, which moves nothing where the first sorted the whole
    /// collection, still says what became of that order and still puts it back.
    @Test(arguments: [[CollectionEditing.DateSortScope.wholeCollection, .withinSections], [.withinSections, .wholeCollection],
                      [.wholeCollection, .wholeCollection]])
    func aSecondSortKeepsTheWayBack(_ scopes: [CollectionEditing.DateSortScope]) throws {
        var collection = Self.collection(Self.arranged)
        let start = collection
        var held: CollectionEditing.DateSort?
        for scope in scopes { held = Self.sort(scope, &collection, after: held?.orders) }
        let sort = try #require(held)
        #expect(Self.names(collection) == ["d3", "§Berlin", "d5", "note", "d2", "§Cuba", "d4", "d1", "[bibliography]"])
        #expect(sort.sentence == "Sorted 5 documents by date. That moved 3 of them to another section.")
        #expect(CollectionEditing.undoSort(sort.orders, in: &collection))
        #expect(collection == start, "Undo left \(Self.names(collection))")
    }

    /// A row moved between two sorts is the reader's own arrangement again, which the second's Undo puts back, and not the
    /// first's.
    @Test func aSortAfterAMoveStartsAgain() {
        var collection = Self.collection(Self.arranged)
        let first = Self.sort(.wholeCollection, &collection)
        #expect(CollectionEditing.move(from: 0, to: 3, in: &collection))
        let arrangedAgain = collection.entries.map(\.id)
        let second = Self.sort(.wholeCollection, &collection, after: first.orders)
        #expect(second.changedOrder && second.orders.before == arrangedAgain)
        #expect(CollectionEditing.undoSort(second.orders, in: &collection))
        #expect(collection.entries.map(\.id) == arrangedAgain, "Undo left \(Self.names(collection))")
    }

    /// A document's section is the heading right above it, of any depth.
    @Test func aSubsectionIsAnotherSection() {
        var collection = Self.collection([.heading("Berlin"), .document("d1"), .heading("The wall", level: 2), .document("d3")])
        let sort = Self.sort(.wholeCollection, &collection)
        #expect(Self.names(collection) == ["§Berlin", "d3", "§The wall", "d1"])
        #expect(sort.changedSectionCount == 2)
    }

    /// A sort that moves nothing says so, has nothing to undo, and leaves each entry the number it has, the room an append
    /// left ahead of the Bibliography among them.
    @Test func aSortThatMovesNothingSaysSo() {
        var collection = Self.collection([.document("d3"), .heading("Cuba"), .document("d5"), .document("d4"), .bibliography])
        collection.entries[4].sortOrder = 1_005
        let start = collection
        for scope in CollectionEditing.DateSortScope.allCases {
            let sort = Self.sort(scope, &collection)
            #expect(!sort.changedOrder && sort.sentence == "These documents were already in date order.")
            #expect(collection == start, "\(scope)")
        }
    }

    enum LaterChange: CaseIterable { case added, moved, removed }

    /// Undo puts nothing back once an entry has been added, moved or removed.
    @Test(arguments: LaterChange.allCases) func aLaterChangeEndsUndo(_ change: LaterChange) {
        var collection = Self.collection(Self.arranged)
        let sort = Self.sort(.wholeCollection, &collection)
        switch change {
        case .added: CollectionEditing.appendBlock(.prose, to: &collection, at: Self.time)
        case .moved: CollectionEditing.move(from: 0, to: 3, in: &collection)
        case .removed: collection.entries.remove(at: 2)
        }
        let left = collection
        #expect(!CollectionEditing.undoSort(sort.orders, in: &collection))
        #expect(collection == left, "Undo undid more than the sort")
    }

    /// The web's own: orders no sort's answer gave, whose first is no reordering of the entries, put nothing back, since an
    /// entry it leaves out would be deleted; and a sort after one counts from the order it finds.
    @Test func anOrderThatIsNoReorderingPutsNothingBack() {
        var collection = Self.collection(Self.arranged)
        let sort = Self.sort(.wholeCollection, &collection)
        let left = collection
        let before = sort.orders.before
        for wrong in [Array(before.dropLast()), before + [UUID()], [before[1]] + before.dropFirst(), []] {
            let orders = CollectionDateSortOrders(before: wrong, after: sort.orders.after)
            #expect(!CollectionEditing.undoSort(orders, in: &collection))
            #expect(!Self.sort(.wholeCollection, &collection, after: orders).changedOrder)
            #expect(collection == left)
        }
    }

    @Test func theLineGroupsItsCounts() {
        let documents = (0..<2_408).map { Row.document("d\($0)") }
        var sorted = Self.collection([.heading("A")] + documents[..<1_204] + [.heading("B")] + documents[1_204...])
        let before = sorted.entries
        let (first, second) = (Array(before[1..<1_205]), Array(before[1_206...]))
        sorted.entries = [before[0]] + second + [before[1_205]] + first
        #expect(CollectionEditing.DateSort(from: before, to: sorted.entries).sentence
                == "Sorted 2,408 documents by date. That moved 2,408 of them to another section.")
    }

    // MARK: - The routes

    static func json(_ object: [String: Any]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self)
    }

    static func given(_ orders: CollectionDateSortOrders) -> [String: Any] {
        ["before": orders.before.map(\.uuidString), "after": orders.after.map(\.uuidString)]
    }

    /// By the index's days: the sort's answer says what it did and gives both orders; a second straight after it, told of the
    /// first, writes nothing and says the same; Undo puts the reader's own order back, once; and an Undo that finds another
    /// order is refused, with why, and nothing written.
    @Test func theSortSaysWhatItDidAndItsUndoPutsTheOrderBack() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let made = try await CollectionTests.made(owner, "By Date")
            let path = "\(CollectionTests.base)/\(made.id)"
            // d4 (January 21, 1961), Berlin, d2 (November 10, 1960), Cuba, d1 (November 9, 1960), and an index of persons.
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d4"]))
            for (title, document) in [("Berlin", "d2"), ("Cuba", "d1")] {
                let heading = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).entryIds[0]
                _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(heading)", try Self.json(["text": title]))
                _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents([document]))
            }
            let start = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"generatedBlockType": "personsIndex"}"#).collection
            let arranged = ["document:d4@0", "heading:Berlin@1", "document:d2@1", "heading:Cuba@1", "document:d1@1", "generated:personsIndex@1"]
            #expect(CollectionTests.outline(start) == arranged)

            func sort(_ body: [String: Any]) async throws -> CollectionDateSortEdit {
                let response = try await owner.send(.post, "\(path)/sort", try Self.json(body))
                #expect(response.status == .ok, "\(String(buffer: response.body))")
                return try decode(CollectionDateSortEdit.self, response)
            }
            let sorted = try await sort(["scope": "wholeCollection"])
            #expect(CollectionTests.outline(sorted.collection)
                    == ["document:d1@0", "heading:Berlin@1", "document:d2@1", "heading:Cuba@1", "document:d4@1", "generated:personsIndex@1"])
            #expect(sorted.sentence == "Sorted 3 documents by date. That moved 2 of them to another section.")
            let undo = try #require(sorted.undo)
            #expect(undo.before.map(\.uuidString) == start.entries.map(\.id) && undo.after.map(\.uuidString) == sorted.collection.entries.map(\.id))
            #expect(sorted.collection.version.number == start.version.number + 1)

            // The other scope next: it moves nothing, and is told of the first, so it says what became of the order arranged.
            let again = try await sort(["scope": "withinSections", "last": Self.given(undo)])
            #expect(again.sentence == sorted.sentence && again.undo == undo)
            #expect(again.collection.version.number == sorted.collection.version.number, "a sort that moves nothing writes nothing")
            // Told of none, it says they were in order, with nothing to undo.
            let alone = try await sort(["scope": "withinSections"])
            #expect(alone.sentence == "These documents were already in date order." && alone.undo == nil)

            let body = try Self.json(["undo": Self.given(undo)])
            let undone = try await CollectionTests.detail(owner, .post, "\(path)/sort/undo", body)
            #expect(CollectionTests.outline(undone) == arranged && undone.entries.map(\.id) == start.entries.map(\.id))
            #expect(undone.version.number == sorted.collection.version.number + 1)

            // The order is no longer the one the sort left: an Undo sent twice, and one made after an entry is added.
            func refused(_ body: String, _ why: String) async throws {
                let held = try decode(CollectionDetail.self, try await owner.get(path))
                let response = try await owner.send(.post, "\(path)/sort/undo", body)
                #expect(try problem(response, .conflict).detail
                        == "This collection’s order has changed since it was sorted by date, so the sort can’t be undone.", "\(why)")
                #expect(problemCode(response) == "ORDER_CHANGED")
                #expect(try decode(CollectionDetail.self, try await owner.get(path)) == held, "\(why): nothing is written")
            }
            try await refused(body, "undone already")
            let resorted = try await sort(["scope": "wholeCollection"])
            _ = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "prose"}"#)
            try await refused(try Self.json(["undo": Self.given(try #require(resorted.undo))]), "a note block added")

            // What a sort and its Undo take, and no more.
            for (route, body, code) in [
                ("sort", #"{"scope": "wholeCollection", "last": {"before": []}}"#, "INVALID_FIELD"),
                ("sort", #"{"scope": "wholeCollection", "last": {"before": [], "after": [], "colour": "red"}}"#, "INVALID_FIELD"),
                ("sort", #"{"scope": "wholeCollection", "undo": {"before": [], "after": []}}"#, "UNKNOWN_FIELD"),
                ("sort/undo", "{}", "INVALID_FIELD"),
                ("sort/undo", #"{"undo": {"before": ["nope"], "after": []}}"#, "INVALID_FIELD"),
                ("sort/undo", #"{"undo": {"before": [], "after": [], "colour": "red"}}"#, "INVALID_FIELD"),
                ("sort/undo", #"{"undo": {"before": [], "after": []}, "scope": "wholeCollection"}"#, "UNKNOWN_FIELD"),
            ] {
                let response = try await owner.send(.post, "\(path)/\(route)", body)
                #expect(response.status == .badRequest && problemCode(response) == code, "\(route) \(body)")
            }
            let strangers = try await owner.send(.post, "\(CollectionTests.base)/\(CollectionTests.stranger)/sort/undo", body)
            #expect(strangers.status == .notFound && problemCode(strangers) == "COLLECTION_NOT_FOUND")

            // While a job has the index to itself, the documents' days can't be read, and nothing is sorted by their volumes'.
            let held = try decode(CollectionDetail.self, try await owner.get(path))
            await fixture.server.state.beginIndexWrite()
            let waits = try await owner.send(.post, "\(path)/sort", #"{"scope": "wholeCollection"}"#)
            #expect(waits.status == .serviceUnavailable && problemCode(waits) == "INDEX_BEING_WRITTEN")
            await fixture.server.state.endIndexWrite()
            #expect(try decode(CollectionDetail.self, try await owner.get(path)).entries.map(\.id) == held.entries.map(\.id))
            #expect(try await sort(["scope": "wholeCollection"]).sentence == "These documents were already in date order.")
        }
    }

    /// A server that waits for an export goes by the volumes' own days, as the app does for a volume it hasn't indexed.
    @Test func aServerWithNoIndexComingSortsByTheVolumesDays() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let path = "\(CollectionTests.base)/\(try await CollectionTests.made(owner, "By Volume").id)"
            _ = try await CollectionTests.edit(owner, "\(path)/documents", #"{"documents": [{"volumeId": "frus1961-63v06", "documentId": "d1"}, {"volumeId": "frus1861", "documentId": "d1"}]}"#)
            let sorted = try decode(CollectionDateSortEdit.self, try await owner.send(.post, "\(path)/sort", #"{"scope": "wholeCollection"}"#))
            #expect(sorted.collection.entries.map(\.volumeId) == ["frus1861", "frus1961-63v06"] && sorted.sentence == "Sorted 2 documents by date.")
        }
    }

    // MARK: - Two members

    /// Eli sorts Cuba Desk's collection, and Maren changes it before Eli presses Undo. Where Maren moved a row, the Undo is
    /// refused as any stale change is, naming Maren, whose order stands. Where Maren wrote the subtitle, it is refused until
    /// Eli's page has read that, and then puts the order back and leaves the subtitle. Vida, who views, may do neither.
    @Test(arguments: UserStoreKind.available) func anOrderSomeoneElseHasChangedIsNotUndone(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try await fixture.app.test(.router) { client in
            let made = try decode(CollectionDetail.self, try await fixture.ask(client, "maren", .post, "\(root)/collections", #"{"name": "Telegrams"}"#))
            let path = "\(root)/collections/\(made.id)"
            // One of 1961's volumes ahead of 1861's: by date, whatever day the index has for either, the other way round.
            let added = try await fixture.ask(client, "maren", .post, "\(path)/documents", """
                {"documents": [{"volumeId": "frus1961-63v06", "documentId": "d1"}, {"volumeId": "frus1861", "documentId": "d1"}]}
                """)
            let start = try decode(CollectionEdit.self, added).collection
            let arranged = start.entries.map(\.id)
            #expect(start.entries.map(\.volumeId) == ["frus1961-63v06", "frus1861"])
            func held() async throws -> CollectionDetail { try decode(CollectionDetail.self, try await fixture.ask(client, "vida", .get, path)) }
            func eliSorts(from version: Int) async throws -> CollectionDateSortEdit {
                let sorted = try await fixture.ask(client, "eli", .post, "\(path)/sort", #"{"scope": "wholeCollection"}"#, version: "\(version)")
                #expect(sorted.status == .ok, "\(String(buffer: sorted.body))")
                return try decode(CollectionDateSortEdit.self, sorted)
            }

            // Maren puts the first row at the end again, from the order Eli left.
            let first = try await eliSorts(from: start.version.number)
            #expect(first.collection.entries.map(\.id) == arranged.reversed() && first.sentence == "Sorted 2 documents by date.")
            let undo = try Self.json(["undo": Self.given(try #require(first.undo))])
            let sortedAt = first.collection.version.number
            let moved = try await fixture.ask(client, "maren", .post, "\(path)/move",
                                              try Self.json(["entryId": arranged[1], "before": NSNull()]), version: "\(sortedAt)")
            #expect(try moved.status == .ok && decode(CollectionDetail.self, moved).entries.map(\.id) == arranged)
            let stale = try await fixture.ask(client, "eli", .post, "\(path)/sort/undo", undo, version: "\(sortedAt)")
            #expect(stale.status == .conflict && problemCode(stale) == "RECORD_CHANGED")
            #expect(try RecordVersionRouteTests.problem(stale).record?.version.changedBy?.id == "maren")
            // From the version Eli's page then reads, where the order is Maren's, there is nothing of the sort's to undo.
            let late = try await fixture.ask(client, "eli", .post, "\(path)/sort/undo", undo, version: "\(sortedAt + 1)")
            #expect(late.status == .conflict && problemCode(late) == "ORDER_CHANGED")
            #expect(try await held().entries.map(\.id) == arranged && held().version.number == sortedAt + 1)

            // The subtitle, which moves no row.
            let second = try await eliSorts(from: sortedAt + 1)
            let again = try Self.json(["undo": Self.given(try #require(second.undo))])
            let subtitled = try await fixture.ask(client, "maren", .patch, path, #"{"subtitle": "Maren's"}"#, version: "\(sortedAt + 2)")
            #expect(subtitled.status == .ok, "\(String(buffer: subtitled.body))")
            let unread = try await fixture.ask(client, "eli", .post, "\(path)/sort/undo", again, version: "\(sortedAt + 2)")
            #expect(unread.status == .conflict && problemCode(unread) == "RECORD_CHANGED")
            for (route, body) in [("sort", #"{"scope": "wholeCollection"}"#), ("sort/undo", again)] {
                let viewers = try await fixture.ask(client, "vida", .post, "\(path)/\(route)", body, version: "\(sortedAt + 3)")
                #expect(viewers.status == .forbidden && problemCode(viewers) == "ROLE_REQUIRED", "\(route)")
            }
            let read = try await fixture.ask(client, "eli", .post, "\(path)/sort/undo", again, version: "\(sortedAt + 3)")
            #expect(read.status == .ok, "\(String(buffer: read.body))")
            let undone = try decode(CollectionDetail.self, read)
            #expect(undone.entries.map(\.id) == arranged && undone.subtitle == "Maren's")
            #expect(undone.version.changedBy?.id == "eli" && undone.version.madeBy?.id == "maren")
        }
    }
}
