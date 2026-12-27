// /api/v1/me/tags and a document's tags (PLAN's S14c): the user's tags, made, renamed, deleted and
// merged as the app's Settings ▸ Tags does them, and the tags of one document, set as the tag
// picker's Done sets them and taken off one at a time as the Research rail's × takes them, each by
// the store's rules (`TagStore`), which are the app's.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

/// One of the user's tags.
public struct UserTag: Codable, Equatable, Sendable, ResponseEncodable {
    public var id: String
    public var name: String
    /// When it was made and last renamed, as the store keeps dates.
    public var createdAt: String?
    public var lastModified: String?
    /// The tag's version, which a rename, a deletion or a merge names, and who made it and changed it last (S38d).
    public var version: RecordStamp

    init(_ record: UserTagRecord) {
        id = record.id
        name = record.name
        createdAt = record.createdAt.map(UserStoreDate.text)
        lastModified = record.lastModified.map(UserStoreDate.text)
        version = RecordStamp(record.version)
    }
}

/// The user's tags, by name.
public struct TagList: Codable, Equatable, Sendable, ResponseEncodable {
    public var total: Int
    public var items: [UserTag]
}

/// The tags one document carries, in the tag list's order, with the version of the set, which the tag picker's Done
/// and the rail's × name (S38d).
public struct DocumentTags: Codable, Equatable, Sendable, ResponseEncodable {
    public var volumeId: String
    public var documentId: String
    public var items: [UserTag]
    public var version: RecordStamp
}

enum TagRoutes {
    struct Named: Decodable { let name: String }
    struct Merge: Decodable { let into: String }
    struct TagSet: Decodable { let tagIds: [String] }

    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources) {
        let store = services.store
        let now = services.now

        me.get("tags") { request, context -> TagList in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let tags = try await Blocking.run { try store.tags(of: access.space.id) }
            return TagList(total: tags.count, items: tags.map(UserTag.init))
        }
        me.post("tags") { request, context -> EditedResponse<UserTag> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let body = try await JSONBody.decode(Named.self, from: request, fields: ["name"])
            let time = now()
            let tag = try await stored { try store.createTag(named: body.name, for: access.space.id, at: time, by: access.making(at: time)) }
            let location = access.location("tags/\(tag.id)", context)
            return EditedResponse(status: .created, headers: [.location: location], response: UserTag(tag))
        }
        me.get("tags/:tagId") { request, context -> UserTag in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("tagId")
            guard let tag = try await Blocking.run({ try store.tag(id, of: access.space.id) }) else {
                throw problem(TagStoreError.tagNotFound(id))
            }
            return UserTag(tag)
        }
        me.patch("tags/:tagId") { request, context -> UserTag in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("tagId")
            let body = try await JSONBody.decode(Named.self, from: request, fields: ["name"])
            let time = now()
            let edit = try access.edit(request, at: time)
            return UserTag(try await stored { try store.renameTag(id, to: body.name, for: access.space.id, at: time, by: edit) })
        }
        me.delete("tags/:tagId") { request, context -> Response in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("tagId")
            let time = now()
            let edit = try access.edit(request, at: time)
            _ = try await stored { try store.deleteTag(id, for: access.space.id, at: time, by: edit) }
            return Response(status: .noContent)
        }
        // Merge Tag: this tag's notes, projects, documents and saved searches take the tag it is merged
        // into, and it is deleted. Answers the tag that remains.
        me.post("tags/:tagId/merge") { request, context -> UserTag in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("tagId")
            let body = try await JSONBody.decode(Merge.self, from: request, fields: ["into"])
            let time = now()
            let edit = try access.edit(request, at: time)
            return try await stored { () -> UserTag in
                try store.mergeTag(id, into: body.into, for: access.space.id, at: time, by: edit)
                guard let survivor = try store.tag(body.into, of: access.space.id) else { throw TagStoreError.tagNotFound(body.into) }
                return UserTag(survivor)
            }
        }

        let documentTags: RouterPath = "volumes/:volumeId/documents/:documentId/tags"
        me.get(documentTags) { request, context -> DocumentTags in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let document = try UserDataRoutes.document(context, resources: resources)
            return DocumentTags(document, try await Blocking.run { try store.tagSet(of: document, for: access.space.id) })
        }
        // The tag picker's Done: the document carries exactly these tags.
        me.put(documentTags) { request, context -> DocumentTags in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let document = try UserDataRoutes.document(context, resources: resources)
            let body = try await JSONBody.decode(TagSet.self, from: request, fields: ["tagIds"])
            let time = now()
            let edit = try access.edit(request, at: time)
            return DocumentTags(document, try await stored { try store.setTags(body.tagIds, of: document, for: access.space.id, at: time, by: edit) })
        }
        // The Research rail's ×: one tag off the document.
        me.delete("volumes/:volumeId/documents/:documentId/tags/:tagId") { request, context -> DocumentTags in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let document = try UserDataRoutes.document(context, resources: resources)
            let id = try context.parameters.require("tagId")
            let edit = try access.edit(request, at: now())
            return DocumentTags(document, try await stored { try store.removeTag(id, from: document, for: access.space.id, by: edit) })
        }
    }

    /// Runs a store call off the cooperative pool, its refusals as problems.
    private static func stored<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        do {
            return try await Blocking.run(work)
        } catch let error as TagStoreError {
            throw problem(error)
        }
    }

    static func problem(_ error: TagStoreError) -> APIProblem {
        switch error {
        case .emptyName:
            APIProblem(.badRequest, code: "INVALID_FIELD", detail: "name: a tag's name, trimmed of spaces and new lines, cannot be empty.")
        case .tagNotFound(let id):
            APIProblem(.notFound, code: "TAG_NOT_FOUND", detail: "You have no tag with the id \(id).")
        case .mergeIntoItself:
            APIProblem(.badRequest, code: "INVALID_FIELD", detail: "into: a tag cannot be merged into itself.")
        }
    }
}

extension DocumentTags {
    init(_ document: DocumentKey, _ set: DocumentTagSet) {
        self.init(volumeId: document.volumeId, documentId: document.documentId, items: set.tags.map(UserTag.init),
                  version: RecordStamp(set.version))
    }
}
