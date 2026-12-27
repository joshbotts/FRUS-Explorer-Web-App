// /api/v1/me/volumes/{volumeId}/documents/{documentId}/team-notes (PLAN's S40a): the notes that a person's teams have on
// a document, for the reader's rail to show beside their own. One request for all of someone's teams, where asking each
// team's own route would be one for each. It is the person's, since it answers for no one space, and it is the one route
// that reads several: the store reads each note by the person's row among its team's members, in the statement that reads
// the note (`NoteStore.teamNotes(of:for:)`). It only reads. A change is made in the team's space, by the team's routes,
// where the role and the version are checked.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

/// A team's note, as a member reads it beside their own: what it says, its times, and who made it and changed it last.
/// Its tags, projects, summaries and highlights are the team's page's to show, and so is its formatting.
public struct TeamNoteSummary: Codable, Equatable, Sendable {
    public var id: String
    /// The plain text, which is canonical.
    public var bodyText: String
    /// As the store keeps dates, or null.
    public var createdAt: String?
    public var lastModified: String?
    /// A document's note block from a research database (`ResearchDatabaseMark.isNoteBlock`), as in the team's own list.
    public var fromResearchDatabase: Bool
    /// Who made it and changed it last, by the names they show now (S38d).
    public var version: RecordStamp

    init(_ note: TeamNote, on document: DocumentKey) {
        id = NoteRoutes.wire(note.id)
        bodyText = note.bodyText
        createdAt = note.createdAt.map(UserStoreDate.text)
        lastModified = note.lastModified.map(UserStoreDate.text)
        fromResearchDatabase = ResearchDatabaseMark.isNoteBlock(note.id, on: document)
        version = RecordStamp(note.version)
    }

    /// Each field, a date with none as null.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(bodyText, forKey: .bodyText)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(lastModified, forKey: .lastModified)
        try container.encode(fromResearchDatabase, forKey: .fromResearchDatabase)
        try container.encode(version, forKey: .version)
    }
}

/// The notes one of a person's teams has on a document, the latest first, as the team's own rail lists them.
public struct TeamNoteList: Codable, Equatable, Sendable {
    /// The team's id, which `/api/v1/spaces/{spaceId}` takes, and its name.
    public var id: String
    public var name: String
    public var notes: [TeamNoteSummary]
}

/// The notes that a person's teams have on a document: the teams by name, each with one note at least.
public struct DocumentTeamNotes: Codable, Equatable, Sendable, ResponseEncodable {
    public var volumeId: String
    public var documentId: String
    public var teams: [TeamNoteList]
}

enum TeamNoteRoutes {
    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources) {
        let store = services.store
        me.get("volumes/:volumeId/documents/:documentId/team-notes") { request, context -> DocumentTeamNotes in
            try FormQuery(request.uri.query).refuseUnknown([])
            let user = try context.requireUser()
            let document = try UserDataRoutes.document(context, resources: resources)
            let teams = try await Blocking.run { try store.teamNotes(of: document, for: user.id) }
            return DocumentTeamNotes(volumeId: document.volumeId, documentId: document.documentId, teams: teams.map { team in
                TeamNoteList(id: team.teamID, name: team.teamName, notes: team.notes.map { TeamNoteSummary($0, on: document) })
            })
        }
    }
}
