// Stale changes through the router (PLAN's S38d), with check 14's cast (`CastFixture`): two members of Cuba Desk change
// one note, one collection's settings and one collection's order, each from the version their page read; the second
// change from a version the first moved past is refused, 409 `RECORD_CHANGED`, naming who changed it and when, with the
// record as it now stands, and nothing of it written; a change from the version the record is at is made; a header that
// is no version is refused; a change that names none is made whatever the version; a record's answer names who made it
// and changed it last; and a record imported into the team's space is made by the member who imported it.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct RecordVersionRouteTests {
    static func problem(_ response: TestResponse) throws -> APIProblem.Body { try decode(APIProblem.Body.self, response) }

    /// One person in two browsers is one person: Maren's own change from another window is refused as Eli's is, and
    /// named as hers.
    @Test(arguments: UserStoreKind.available) func aStaleChangeOfANoteIsRefusedAndSaysWhoAndWhen(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try await fixture.app.test(.router) { client in
            let made = try await fixture.ask(client, "maren", .post, "\(root)/volumes/frus1961-63v06/documents/d1/notes",
                                             NoteJSON(bodyText: "Maren's").json)
            #expect(made.status == .created, "\(String(buffer: made.body))")
            let note = try decode(Note.self, made)
            #expect(note.version.number == 1 && note.version.madeBy == RecordAuthor(id: "maren", name: "Maren"))
            #expect(note.version.madeAt == "2026-10-24T00:00:00.000Z" && note.version.changedBy == note.version.madeBy)
            let path = "\(root)/notes/\(note.id)"

            // Eli saves from version 1: made, his name on the change, Maren's on the note.
            let elis = try await fixture.ask(client, "eli", .put, path, NoteJSON(bodyText: "Eli's").json, version: "1")
            #expect(elis.status == .ok, "\(String(buffer: elis.body))")
            let changed = try decode(Note.self, elis).version
            #expect(changed.number == 2 && changed.changedBy == RecordAuthor(id: "eli", name: "Eli") && changed.madeBy?.id == "maren")

            // Maren saves from version 1, the one her page read: refused, saying Eli changed it and when.
            let stale = try await fixture.ask(client, "maren", .put, path, NoteJSON(bodyText: "Maren's again").json, version: "1")
            #expect(stale.status == .conflict && stale.headers[.contentType] == "application/problem+json")
            let refusal = try Self.problem(stale)
            #expect(refusal.code == "RECORD_CHANGED" && refusal.status == 409)
            #expect(refusal.detail == "Eli changed this note on October 24, 2026, at 00:00 UTC, after the version your change was made from, so it wasn't made.")
            #expect(refusal.record == ChangedRecord(kind: "note", id: note.id.uppercased(), version: changed))
            let raw = try #require(try JSONSerialization.jsonObject(with: Data(buffer: stale.body)) as? [String: Any])
            let record = try #require(raw["record"] as? [String: Any])
            let version = try #require(record["version"] as? [String: Any])
            #expect(Set(version.keys) == ["number", "madeBy", "madeAt", "changedBy", "changedAt"])
            #expect(try decode(Note.self, try await fixture.ask(client, "maren", .get, path)).bodyText == "Eli's", "nothing of it written")

            // A deletion from version 1 is refused too, and leaves the note.
            let gone = try await fixture.ask(client, "maren", .delete, path, version: "1")
            #expect(gone.status == .conflict && problemCode(gone) == "RECORD_CHANGED")
            #expect(try await fixture.ask(client, "vida", .get, path).status == .ok)

            // What is no version is refused before anything is read.
            for header in ["x", "-1", "1.5", ""] {
                let bad = try await fixture.ask(client, "maren", .put, path, NoteJSON(bodyText: "Bad").json, version: header)
                #expect(bad.status == .badRequest && problemCode(bad) == "INVALID_HEADER", "\(header)")
            }

            // From version 2, the one Eli left, her save is made, as a page shown his would make it.
            let again = try await fixture.ask(client, "maren", .put, path, NoteJSON(bodyText: "Maren's again").json, version: "2")
            #expect(again.status == .ok && (try decode(Note.self, again).version.number) == 3)
            // In another window, Maren's own page from version 2 is refused as Eli's would be, and names her.
            let own = try await fixture.ask(client, "maren", .put, path, NoteJSON(bodyText: "Other window").json, version: "2")
            #expect(own.status == .conflict && (try Self.problem(own).record?.version.changedBy?.id) == "maren")
            // A change that names no version is made whatever the version, as every change was before S38d.
            let unnamed = try await fixture.ask(client, "eli", .put, path, NoteJSON(bodyText: "Unnamed").json)
            #expect(unnamed.status == .ok && (try decode(Note.self, unnamed).version.number) == 4)
            #expect(try await fixture.ask(client, "maren", .delete, path, version: "4").status == .noContent)
        }
    }

    /// One collection's settings and one collection's order, changed by Maren and by Eli from the version each read:
    /// the second of each is refused and leaves the first's; from the version the first left, each is made.
    @Test(arguments: UserStoreKind.available) func aStaleChangeOfACollectionIsRefused(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try await fixture.app.test(.router) { client in
            let made = try decode(CollectionDetail.self, try await fixture.ask(client, "maren", .post, "\(root)/collections", #"{"name": "Telegrams"}"#))
            #expect(made.version.number == 1 && made.version.madeBy?.id == "maren")
            let path = "\(root)/collections/\(made.id)"
            // Two note blocks, each from the version the one before left.
            for version in ["1", "2"] {
                let added = try await fixture.ask(client, "maren", .post, "\(path)/blocks", #"{"kind": "prose"}"#, version: version)
                #expect(added.status == .ok, "\(String(buffer: added.body))")
            }

            // The settings: Eli's subtitle from version 3 is made; Maren's note from 3 is refused, and the note isn't set.
            let subtitle = try await fixture.ask(client, "eli", .patch, path, #"{"subtitle": "Eli's"}"#, version: "3")
            #expect(subtitle.status == .ok && (try decode(CollectionDetail.self, subtitle).version.number) == 4)
            let note = try await fixture.ask(client, "maren", .patch, path, #"{"note": "Maren's"}"#, version: "3")
            #expect(note.status == .conflict && (try Self.problem(note).record?.kind) == "collection")
            #expect(try Self.problem(note).record?.version.changedBy?.name == "Eli")
            let held = try decode(CollectionDetail.self, try await fixture.ask(client, "vida", .get, path))
            #expect(held.subtitle == "Eli's" && held.note == nil && held.version.number == 4 && held.entries.count == 2)
            let noted = try await fixture.ask(client, "maren", .patch, path, #"{"note": "Maren's"}"#, version: "4")
            #expect(noted.status == .ok && (try decode(CollectionDetail.self, noted)).note == "Maren's")

            // The order: Eli moves the first block to the end from version 5; Maren's move from 5 is refused.
            let entries = held.entries.map(\.id)
            let moved = try await fixture.ask(client, "eli", .post, "\(path)/move", #"{"entryId": "\#(entries[0])", "before": null}"#, version: "5")
            #expect(moved.status == .ok && (try decode(CollectionDetail.self, moved)).entries.map(\.id) == [entries[1], entries[0]])
            let stale = try await fixture.ask(client, "maren", .post, "\(path)/move", #"{"entryId": "\#(entries[1])", "before": null}"#, version: "5")
            #expect(stale.status == .conflict && problemCode(stale) == "RECORD_CHANGED")
            #expect(try decode(CollectionDetail.self, try await fixture.ask(client, "vida", .get, path)).entries.map(\.id) == [entries[1], entries[0]])

            // A deletion from a version the collection has moved past is refused.
            let gone = try await fixture.ask(client, "maren", .delete, path, version: "5")
            #expect(gone.status == .conflict && problemCode(gone) == "RECORD_CHANGED")
            #expect(try await fixture.ask(client, "maren", .delete, path, version: "6").status == .noContent)
        }
    }

    /// A record imported into the team's space is made by the member who imported it, and its answer says so.
    @Test(arguments: UserStoreKind.available) func aRecordImportedIntoATeamNamesWhoImportedIt(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let root = "/api/v1/spaces/\(fixture.cuba)"
        try await fixture.app.test(.router) { client in
            let queued = try await fixture.ask(client, "maren", .post, "\(root)/import", try ImportRouteTests.export())
            #expect(queued.status == .accepted, "\(String(buffer: queued.body))")
            await fixture.jobs.waitUntilIdle()
            let note = try decode(Note.self, try await fixture.ask(client, "eli", .get, "\(root)/notes/\(ImportRouteTests.id(1).uuidString)"))
            #expect(note.version.number == 1 && note.version.madeBy == RecordAuthor(id: "maren", name: "Maren"))
            let tags = try decode(TagList.self, try await fixture.ask(client, "eli", .get, "\(root)/tags"))
            #expect(tags.items.map { $0.version.madeBy?.id } == ["maren"])
            // Nothing of who made it leaves in the team's export.
            let options = ResearchExport.Options(includeGeneratedSummaries: true, includingInstanceWide: false, exportedAt: CastFixture.now)
            let file = String(decoding: try ResearchExport.file(from: fixture.store, for: fixture.cuba, options), as: UTF8.self)
            #expect(!file.lowercased().contains("maren") && file.contains("An imported note."))
        }
    }
}
