// /api/v1/me/collection-templates (PLAN's S33f): the templates a user saves of step 1's seven settings (L47), which step 1
// lists as *Your Templates* under the six, for every collection. A template is the research data export's record of it,
// `CollectionTemplateExport`, its row written as the import writes a Mac's (`MacImport.template`) and read as the export
// reads one (`ResearchExport.template`), so a template saved here travels in the JSON export as the Mac's does, and the
// kit's import plan reads it back whole; its values are the kit's reading of the record
// (`CollectionTemplateExport.savedTemplate`), which every rule reads. Saved from a collection's seven under a name the kit
// takes (`CollectionSavedTemplates.validName`), refused where one of the six or a saved template has them already
// (`saveRefusal(for:saved:)`), with the kit's line; renamed; deleted, with the kit's line; and saved again under its id,
// its name and its seven, the delete's *Undo*. Step 1's card writes a saved template's seven through the collection's
// `preset` route (Collections.swift), and the collection's detail lists them (`CollectionDetail.savedTemplates`).
//
// App code mirrored here, held to its source by CollectionParityTests:
// - `CollectionTemplate.init(name:documents:)` and `openingValue(_:)` (`Models/CollectionTemplate.swift`): the record a
//   save writes, its opening the volume's heading or the citation, made and stamped now;
// - `CollectionTemplate.rename(_:to:in:)`: the name, stamped now;
// - `CollectionDocumentsStep.delete(_:)`'s *Undo* (`CollectionCompositionRows.swift`): the template made again from its
//   name and its seven under its id, made now but for the day it was first made, where the store had one.
// The store keeps one row for each id, so there are no copies to fold (`CollectionTemplate.oneCopyEach`, #1791), and a
// rename or a delete reaches the one.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

/// A template's seven (`CollectionDocumentSettings`), by the names a body gives them: the opening, `volumeHeading` or
/// `citation`; a `CollectionBodyDepth` raw value; and the five switches.
public struct CollectionTemplateDocuments: Codable, Equatable, Sendable {
    public var opening: String
    public var bodyDepth: String
    public var footnotes: Bool
    public var sourceNote: Bool
    public var notes: Bool
    public var highlights: Bool
    public var headnotes: Bool

    init(_ settings: CollectionDocumentSettings) {
        opening = CollectionTemplateRoutes.openingValue(settings.opening)
        bodyDepth = settings.bodyDepth.rawValue
        footnotes = settings.footnotes
        sourceNote = settings.sourceNote
        notes = settings.notes
        highlights = settings.highlights
        headnotes = settings.headnotes
    }

    /// The seven, read as the kit reads a template's record: an opening other than the volume's heading as the citation
    /// leading, a body depth this build does not know as full text.
    var settings: CollectionDocumentSettings {
        CollectionDocumentSettings(
            opening: opening == CollectionDocumentPlan.Opening.volumeHeading.rawValue ? .volumeHeading : .citation,
            bodyDepth: CollectionBodyDepth(rawValue: bodyDepth) ?? .full, footnotes: footnotes, sourceNote: sourceNote,
            notes: notes, highlights: highlights, headnotes: headnotes)
    }
}

/// A template the user saved (L47).
public struct CollectionTemplateItem: Codable, Equatable, Sendable, ResponseEncodable {
    public var id: String
    public var name: String
    /// What its card says it writes, the kit's (`CollectionSavedTemplates.documentsLine(_:)`): *Full text · footnotes ·
    /// notes · the volume’s heading leads*.
    public var line: String
    public var documents: CollectionTemplateDocuments
    public var createdAt: String?
    public var lastModified: String?
    /// The template's version, which a rename or a deletion names, and who made it and changed it last (S38d).
    public var version: RecordStamp

    init(_ record: CollectionTemplateExport, version: RecordVersion) {
        self.version = RecordStamp(version)
        let template = record.savedTemplate
        id = record.id.uuidString
        name = record.name
        line = CollectionSavedTemplates.documentsLine(template.documents)
        documents = CollectionTemplateDocuments(template.documents)
        createdAt = record.createdAt.map(UserStoreDate.text)
        lastModified = record.lastModified.map(UserStoreDate.text)
    }
}

/// The user's templates, in step 1's order (`CollectionSavedTemplates.sorted`).
public struct CollectionTemplateList: Codable, Equatable, Sendable, ResponseEncodable {
    public var total: Int
    public var items: [CollectionTemplateItem]
}

/// What *Save Template* did: the template, the kit's line that says so in the server's words, and the collection it was
/// saved from, whose step 1 then draws it chosen.
public struct CollectionTemplateSave: Codable, Equatable, Sendable, ResponseEncodable {
    public var template: CollectionTemplateItem
    public var sentence: String
    public var collection: CollectionDetail
}

/// What *Delete Template* did: the kit's line, and what its *Undo* sends back to save the template again.
public struct CollectionTemplateDeletion: Codable, Equatable, Sendable, ResponseEncodable {
    public var sentence: String
    public var restore: CollectionTemplateRestore
}

/// What a deleted template's *Undo* saves again under its id: its name, its seven, and when it was first made, where the
/// store had a time.
public struct CollectionTemplateRestore: Codable, Equatable, Sendable {
    public var name: String
    public var documents: CollectionTemplateDocuments
    public var createdAt: String?
}

enum CollectionTemplateRoutes {
    /// *Save Template*'s field and the collection whose seven it keeps.
    struct Save: Decodable {
        let name: String
        let collection: String
    }

    /// *Rename*'s field.
    struct Rename: Decodable { let name: String }

    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources,
                    provider: ServedIndexProvider) {
        let store = services.store
        let now = services.now

        me.get("collection-templates") { request, context -> CollectionTemplateList in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let items = try await versionedRecords(of: access.space, in: store).map { CollectionTemplateItem($0.record, version: $0.version) }
            return CollectionTemplateList(total: items.count, items: items)
        }
        // *Save Template* (`CollectionDocumentsStep.commitName(_:)`): the collection's seven as it holds them, under the
        // name typed, trimmed, refused where one of the six or a saved template has them already, with the kit's line.
        me.post("collection-templates") { request, context -> EditedResponse<CollectionTemplateSave> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Save.self, from: request, fields: ["name", "collection"])
            let name = try validName(body.name)
            let rows = try await CollectionRoutes.rows(body.collection, of: access.space, in: store)
            let collection = try CollectionRoutes.values(rows)
            let settings = CollectionEditing.documentSettings(collection)
            let saved = try await savedTemplates(of: access.space, in: store)
            if let refusal = CollectionSavedTemplates.saveRefusal(for: settings, saved: saved) {
                throw APIProblem(.conflict, code: "TEMPLATE_REFUSED", detail: refusal)
            }
            let time = now()
            let record = made(name: name, documents: settings, at: UserStoreDate.rounded(time))
            let version = try await Blocking.run {
                try store.addResearchRow(table, MacImport.template(record).values, for: access.space.id, outsideSearch: true,
                                         by: access.making(at: time))
            }
            let location = access.location("collection-templates/\(record.id.uuidString)", context)
            let detail = try await CollectionRoutes.detail(rows, for: access.space, in: store, resources: resources, provider: provider)
            return EditedResponse(status: .created, headers: [.location: location], response: CollectionTemplateSave(
                template: CollectionTemplateItem(record, version: version), sentence: CollectionWords.templateSaved(name: name), collection: detail))
        }
        // *Rename* (`CollectionTemplate.rename(_:to:in:)`): the name typed, trimmed, stamped now. Every collection keeps the
        // settings it has.
        me.post("collection-templates/:templateId/rename") { request, context -> CollectionTemplateItem in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("templateId")
            let body = try await JSONBody.decode(Rename.self, from: request, fields: ["name"])
            let name = try validName(body.name)
            let time = now()
            let edit = try access.edit(request, at: time)
            let values: [String: SQLiteValue] = ["name": .text(name), "last_modified": MacImport.date(UserStoreDate.rounded(time))]
            guard let row = try await Blocking.run({
                try store.updateResearchRow(table, id: id, values, for: access.space.id, outsideSearch: true, by: edit)
            }) else { throw notFound() }
            return CollectionTemplateItem(try record(row), version: row.version)
        }
        // *Delete Template* (`CollectionDocumentsStep.delete(_:)`): the template gone, with the kit's line and what its
        // *Undo* saves again. Every collection keeps the settings it has.
        me.delete("collection-templates/:templateId") { request, context -> CollectionTemplateDeletion in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("templateId")
            let edit = try access.edit(request, at: now())
            guard let row = try await Blocking.run({ try store.researchRow(table, id: id, of: access.space.id) }) else { throw notFound() }
            let held = try record(row)
            guard try await Blocking.run({
                try store.deleteResearchRow(table, id: id, for: access.space.id, outsideSearch: true, by: edit)
            }) else {
                throw notFound()
            }
            return CollectionTemplateDeletion(
                sentence: CollectionSavedTemplates.deletedSentence(name: held.name),
                restore: CollectionTemplateRestore(name: held.name, documents: CollectionTemplateDocuments(held.savedTemplate.documents),
                                                   createdAt: held.createdAt.map(UserStoreDate.text)))
        }
        // The delete's *Undo*: the template made again from its name and its seven under its id, made now but for the time
        // it was first made, which the delete's answer gave. An id the user's templates hold already is refused.
        me.post("collection-templates/:templateId/restore") { request, context -> EditedResponse<CollectionTemplateItem> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let given = try context.parameters.require("templateId")
            guard let id = UUID(uuidString: given) else {
                throw APIProblem.invalidParameter("templateId", "\(given) is not a template's id.")
            }
            let body = try await JSONBody.decode(CollectionTemplateRestore.self, from: request, fields: ["name", "documents", "createdAt"])
            let name = try validName(body.name)
            let createdAt = try body.createdAt.map { text in
                guard let date = UserStoreDate.date(text) else {
                    throw CollectionRoutes.invalidField("createdAt", "\(text) is not a time the store writes.")
                }
                return date
            }
            let time = now()
            var record = made(name: name, documents: body.documents.settings, at: UserStoreDate.rounded(time))
            record.id = id
            record.createdAt = createdAt ?? record.createdAt
            let restored = record
            let version: RecordVersion
            do {
                version = try await Blocking.run {
                    try store.addResearchRow(table, MacImport.template(restored).values, for: access.space.id, outsideSearch: true,
                                             by: access.making(at: time))
                }
            } catch ResearchRowStoreError.invalidId {
                throw APIProblem(.conflict, code: "TEMPLATE_EXISTS", detail: "That template is saved already.")
            }
            let location = access.location("collection-templates/\(id.uuidString)", context)
            return EditedResponse(status: .created, headers: [.location: location],
                                  response: CollectionTemplateItem(restored, version: version))
        }
    }

    // MARK: - The templates

    /// The store's table of templates, format 8's 24th model type's (S32b).
    static var table: UserStoreSchema.Table {
        guard let table = UserStoreSchema.table(for: "CollectionTemplate") else {
            preconditionFailure("UserStoreSchema has no collection_templates")
        }
        return table
    }

    /// The user's templates as the export's records, in step 1's order (`CollectionSavedTemplates.sorted`).
    static func records(of space: SpaceID, in store: any UserDataStore) async throws -> [CollectionTemplateExport] {
        try await versionedRecords(of: space, in: store).map(\.record)
    }

    /// The same, each with its version.
    static func versionedRecords(of space: SpaceID,
                                 in store: any UserDataStore) async throws -> [(record: CollectionTemplateExport, version: RecordVersion)] {
        let rows = try await Blocking.run { try store.researchRows(table, of: space.id) }
        let records = try rows.map { (record: try record($0), version: $0.version) }
        let order = CollectionSavedTemplates.sorted(records.map(\.record.savedTemplate)).map(\.id)
        let byId = Dictionary(records.map { ($0.record.id, $0) }, uniquingKeysWith: { first, _ in first })
        return order.compactMap { byId[$0] }
    }

    /// The user's templates as the kit's rules read them, in step 1's order: what step 1 lists, draws chosen and refuses
    /// to save again.
    static func savedTemplates(of space: SpaceID, in store: any UserDataStore) async throws -> [CollectionSavedTemplate] {
        try await records(of: space, in: store).map(\.savedTemplate)
    }

    /// A stored row as the export's record of it.
    static func record(_ row: ExportRow) throws -> CollectionTemplateExport {
        do {
            return try ResearchExport.template(ResearchExport.Fields("collection_templates", row))
        } catch let error as ResearchExportError {
            throw APIProblem(.internalServerError, code: "STORE_DAMAGED", detail: "The template could not be read: \(error.description)")
        }
    }

    /// `CollectionTemplate.init(name:documents:)`: a template of `documents` under `name`, made and stamped at `time`.
    static func made(name: String, documents: CollectionDocumentSettings, at time: Date) -> CollectionTemplateExport {
        CollectionTemplateExport(
            id: UUID(), name: name, opening: openingValue(documents.opening), bodyDepth: documents.bodyDepth.rawValue,
            includeFootnotes: documents.footnotes, includeSourceNote: documents.sourceNote, includeNotes: documents.notes,
            applyHighlights: documents.highlights, includeHeadnotes: documents.headnotes, createdAt: time, lastModified: time)
    }

    /// `CollectionTemplate.openingValue(_:)`: the stored opening for a template's, the volume's heading or the citation,
    /// which a title of the author's reads as, since a collection never sets the title's.
    static func openingValue(_ opening: CollectionDocumentPlan.Opening) -> String {
        (opening == .volumeHeading ? CollectionDocumentPlan.Opening.volumeHeading
                                   : CollectionDocumentPlan.Opening.citation).rawValue
    }

    /// The name *Save Template* and *Rename* write, the kit's (`CollectionSavedTemplates.validName`): the text trimmed,
    /// refused where nothing is left, as the app's button waits for a name; and refused as a collection's text is, with
    /// U+0000 or past a note's length.
    static func validName(_ text: String) throws -> String {
        guard let name = CollectionSavedTemplates.validName(try CollectionRoutes.checked(text, "name")) else {
            throw CollectionRoutes.invalidField("name", "a template's name, trimmed, cannot be empty.")
        }
        return name
    }

    /// A template the user doesn't hold, one deleted in another window among them, in words without its id, which the
    /// request's path holds and a reader sees no use in (the voice guide's rule 14).
    static func notFound() -> APIProblem {
        APIProblem(.notFound, code: "TEMPLATE_NOT_FOUND", detail: "You have no such template.")
    }
}
