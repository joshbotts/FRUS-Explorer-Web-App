// `GET /api/v1/me/volumes/{volumeId}/documents/{documentId}/team-notes` through the router (PLAN's S40a), with check 14's
// cast (`CastFixture`): the notes a person's teams have on a document, the teams by name, each note with who made it and
// changed it last, and with nothing the team's own list has beside; and what the route refuses. Whose notes it answers with is
// check 14's (`SpaceCheckTests.everyRouteThatReadsAPersonsTeamsAnswersWithThoseTeamsAlone`).

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct TeamNoteRouteTests {
    static let path = "/api/v1/me/volumes/frus1961-63v06/documents/d1/team-notes"

    /// The teams by name, each with its notes on the document as its own rail lists them, the latest first; each note with
    /// its text, its times, whether a research database brought it, and who made it and changed it last, and no more; and
    /// a team with none on the document left out. The names are those a person and a team show now.
    @Test(arguments: UserStoreKind.available) func aMemberIsGivenEachTeamsNotesWithWhoWroteThem(_ kind: UserStoreKind) async throws {
        let fixture = try await CastFixture(kind)
        defer { withExtendedLifetime(fixture) {} }
        let (cuba, berlin) = (fixture.cuba, fixture.berlin)
        let vienna = try fixture.store.makeTeam(named: "Vienna Desk", manager: "maren", makingManager: false, at: CastFixture.now).id
        try fixture.store.setMember("eli", role: .viewer, in: berlin, makingPerson: false, at: CastFixture.now)
        try fixture.store.setMember("eli", role: .viewer, in: vienna, makingPerson: false, at: CastFixture.now)
        let document = DocumentKey(volumeId: "frus1961-63v06", documentId: "d1")
        let block = ResearchDatabaseMark.noteId(for: document)
        // Under its id in lowercase, as a file may write it, which an answer gives in capitals.
        try fixture.test.rows.addNote(block.lowercased(), user: cuba, bodyText: "From a research database.", createdAt: nil, lastModified: nil)
        try await fixture.app.test(.router) { client in
            func write(_ body: String, as person: String, in space: String, on document: String = "d1") async throws -> Note {
                let made = try await fixture.ask(client, person, .post, "/api/v1/spaces/\(space)/volumes/frus1961-63v06/documents/\(document)/notes",
                                                 NoteJSON(bodyText: body).json)
                #expect(made.status == .created, "\(String(buffer: made.body))")
                return try decode(Note.self, made)
            }
            let marens = try await write("Maren's", as: "maren", in: cuba)
            let changed = try await fixture.ask(client, "eli", .put, "/api/v1/spaces/\(cuba)/notes/\(marens.id)", NoteJSON(bodyText: "Maren's, as Eli has it").json,
                                                version: "1")
            #expect(changed.status == .ok, "\(String(buffer: changed.body))")
            _ = try await write("Otis's", as: "otis", in: berlin)
            _ = try await write("On another document", as: "maren", in: vienna, on: "d2")

            let answer = try await fixture.ask(client, "eli", .get, Self.path)
            #expect(answer.status == .ok && answer.headers[.cacheControl] == "no-store", "\(String(buffer: answer.body))")
            let read = try decode(DocumentTeamNotes.self, answer)
            #expect(read.volumeId == "frus1961-63v06" && read.documentId == "d1")
            #expect(read.teams.map(\.id) == [berlin, cuba] && read.teams.map(\.name) == ["Berlin Desk", "Cuba Desk"])
            // Each as the team's own list has it.
            for team in read.teams {
                let list = try decode(DocumentNotes.self, try await fixture.ask(client, "eli", .get, "/api/v1/spaces/\(team.id)/volumes/frus1961-63v06/documents/d1/notes"))
                #expect(team.notes.map(\.id) == list.items.map(\.id) && team.notes.map(\.bodyText) == list.items.map(\.bodyText))
                #expect(team.notes.map(\.version) == list.items.map(\.version) && team.notes.map(\.lastModified) == list.items.map(\.lastModified))
                #expect(team.notes.map(\.createdAt) == list.items.map(\.createdAt))
                #expect(team.notes.map(\.fromResearchDatabase) == list.items.map(\.fromResearchDatabase))
            }
            let cubas = try #require(read.teams.last?.notes)
            #expect(cubas.map(\.bodyText) == ["Maren's, as Eli has it", "From a research database."])
            #expect(cubas.map(\.fromResearchDatabase) == [false, true])
            #expect(cubas[0].version.madeBy == RecordAuthor(id: "maren", name: "Maren") && cubas[0].version.changedBy == RecordAuthor(id: "eli", name: "Eli"))
            #expect(cubas[1].version.madeBy == nil && cubas[1].version.number == 0, "no one is known to have made it")
            #expect(cubas[1].id == block && cubas[1].fromResearchDatabase)

            // Its fields, and no others: what a note is filed under in the team is the team's page's to show.
            let raw = try #require(try JSONSerialization.jsonObject(with: Data(buffer: answer.body)) as? [String: Any])
            #expect(Set(raw.keys) == ["volumeId", "documentId", "teams"])
            let team = try #require((raw["teams"] as? [[String: Any]])?.last)
            #expect(Set(team.keys) == ["id", "name", "notes"])
            for note in try #require(team["notes"] as? [[String: Any]]) {
                #expect(Set(note.keys) == ["id", "bodyText", "createdAt", "lastModified", "fromResearchDatabase", "version"])
            }

            try fixture.store.setDisplayName("Maren K.", of: "maren")
            try fixture.store.renameTeam(berlin, to: "Zagreb Desk")
            let renamed = try decode(DocumentTeamNotes.self, try await fixture.ask(client, "eli", .get, Self.path))
            #expect(renamed.teams.map(\.name) == ["Cuba Desk", "Zagreb Desk"] && renamed.teams.first?.notes.first?.version.madeBy?.name == "Maren K.")
        }
    }

    /// A volume the catalogue hasn't, a document's id that is none, and a parameter it doesn't take are refused as a
    /// document's own notes refuse them; and a server with no sign-in, which has no teams, answers with none.
    @Test func whatItRefusesAndAServerWithNoTeams() async throws {
        let fixture = try await CastFixture(.sqlite)
        try await fixture.app.test(.router) { client in
            for (path, status, code) in [
                ("/api/v1/me/volumes/frus2099v01/documents/d1/team-notes", HTTPResponse.Status.notFound, "VOLUME_NOT_FOUND"),
                ("/api/v1/me/volumes/frus1961-63v06/documents/\(String(repeating: "d", count: 257))/team-notes", .badRequest, "INVALID_PARAMETER"),
                (Self.path + "?team=\(fixture.cuba)", .badRequest, "UNKNOWN_PARAMETER"),
            ] {
                let refused = try await fixture.ask(client, "eli", .get, path)
                #expect(refused.status == status && problemCode(refused) == code, "\(path): \(String(buffer: refused.body))")
                let own = try await fixture.ask(client, "eli", .get, path.replacingOccurrences(of: "team-notes", with: "notes"))
                #expect(own.status == status && problemCode(own) == code, "\(path): as a document's own notes")
            }
        }
        let alone = try await UserDataFixture()
        try await alone.app.test(.router) { client in
            let answer = try await Browser(client: client).get(Self.path)
            #expect(try answer.status == .ok && decode(DocumentTeamNotes.self, answer).teams.isEmpty)
        }
        withExtendedLifetime((fixture, alone)) {}
    }
}
