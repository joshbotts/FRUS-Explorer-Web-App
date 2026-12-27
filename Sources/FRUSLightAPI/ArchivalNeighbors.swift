// Archival Neighbors (PLAN's S22d): the documents drawn from the same archival source as a document, a volume's
// Sources row, a collection or a central-file class, as the app's `ArchivalNeighborsSheet` lists them, in its
// three scopes: This volume, This subseries and All volumes.
//
// The lists are the kit's three public queries (`IndexingPipeline.archivalNeighbors(forVolumeId:…)`,
// `archivalNeighbors(forLotFile:…)` and `collectionNeighbors(…)`), which order the rows, cut them at thirty,
// leave out the document itself, try the collection authority's aliases when nothing else matches, count the rows
// in the scope and write the line that names the source. The request's shape, the picker's rules and why a list is
// empty are the sheet's (`ArchivalNeighborsRequest`, `ArchivalNeighborsContent.availableScopes`,
// `resolvedScopeVolumeIds`, `ArchivalNeighborsResult`), mirrored, the scopes through Related Documents' mirror of the
// same rule (`RelatedDocumentsRoutes.scopes`), and held to the app's source by `SourceExplorerParityTests`.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import SourceNoteKit

/// One archival source's neighbours in one scope.
public struct ArchivalNeighborsAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    /// The scopes the picker offers, in its order; empty when it shows none (a collection's, a class's).
    public var scopes: [String]
    /// The scope listed.
    public var scope: String
    /// The volume the scopes are anchored on: the document's, or the Sources row's.
    public var anchorVolumeId: String?
    /// The documents, at most thirty, in the kit's order.
    public var documents: [Row]
    /// How many share the source in the scope, which may exceed the rows.
    public var totalCount: Int
    /// The kit's line under a list that stops short: how many more documents share the source.
    public var notShown: String?
    /// The line under the title, the kit's.
    public var basis: String?
    /// Why the list is empty (`SourceExplorerCopy.EmptyNeighborsList`): `document`, where no other document shares its
    /// source; `source`, where none cites it; `documentUnmatched`, where the document gives nothing to match on; or
    /// `failed`, where the search index didn't answer.
    public var whyEmpty: String?
    /// The kit's sentence for it, by the scope, in the server's words (`ArchivalNeighborsWords`). None for `failed`, which
    /// the browser says in its own words, since the app's asks the reader to close the list and open it again.
    public var emptyMessage: String?

    /// A row, as the sheet's draws it: the head, or the document's id for none, its volume and dateline.
    public struct Row: Codable, Equatable, Sendable {
        public var volumeId: String
        public var documentId: String
        public var title: String
        public var dateline: String?
    }
}

/// The kit's sentences for a list of archival neighbors with nothing in it (`SourceExplorerCopy`), in the server's words, for
/// the neighbours' page and for Source Explorer's own list. The app speaks to a reader who indexed the volumes and can index
/// more. A reader here does neither, so the volumes are the ones that this server has indexed, and what comes next is the
/// server's too (PLAN's S38a).
enum ArchivalNeighborsWords {
    static let replacements: [(app: String, server: String)] = [
        ("in your indexed volumes", "in the volumes this server has indexed"),
        ("to search everything you’ve indexed.", "to search everything this server has indexed."),
        ("You can index more volumes and look again.", "This server may index more volumes later."),
    ]

    static func server(_ sentence: String) -> String {
        replacements.reduce(sentence) { $0.replacingOccurrences(of: $1.app, with: $1.server) }
    }
}

enum ArchivalNeighborsRoutes {
    /// The longest alias list a request may name.
    static let maximumAliases = 64

    static func add(to router: Router<APIRequestContext>, provider: ServedIndexProvider, resources: ServerResources) {
        router.get("/api/v1/archival-neighbors") { request, _ -> ArchivalNeighborsAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(["volumeId", "documentId", "year", "collection", "lotFile", "recordGroup", "series",
                                     "repository", "decimalClass", "jobNumber", "aliasLot", "aliasName", "aliasCollection",
                                     "anchor", "scope"])
            // A collection's record is read from the authority, 2 MB of JSON, decoded once, off the cooperative pool:
            // a collection's own, or the one whose names a Sources row's fallback reads.
            if !query.values("collection").isEmpty || !query.values("aliasCollection").isEmpty {
                try await Blocking.run { _ = resources.collectionAuthority }
            }
            let asked = try neighborsRequest(query, resources: resources)
            let offered = asked.anchorVolumeId.map { RelatedDocumentsRoutes.scopes(for: $0, resources: resources) } ?? [.all]
            let scope = try query.choice("scope", among: RelatedScope.allCases) ?? asked.defaultScope
            guard offered.contains(scope) else {
                throw APIProblem(.badRequest, code: "SCOPE_NOT_OFFERED",
                                 detail: "These neighbours have no \(scope.rawValue) scope: the picker offers \(offered.map(\.rawValue).joined(separator: ", ")).")
            }
            let served = try await provider.served()
            // A document's neighbours are its own source's, so the index must hold it, as `…/sources` asks.
            if case .document(let volumeId, let documentId, _) = asked,
               try await served.pipeline.document(forDocumentId: documentId, inVolume: volumeId) == nil {
                throw APIProblem(.notFound, code: "DOCUMENT_NOT_FOUND", detail: "The index holds no document \(documentId) in \(volumeId).")
            }
            let scopeVolumeIds = asked.anchorVolumeId.flatMap {
                RelatedDocumentsRoutes.volumeIds(of: scope, anchorVolumeId: $0, resources: resources)
            }
            let found = await load(asked, scopeVolumeIds: scopeVolumeIds, pipeline: served.pipeline)
            withExtendedLifetime(served) {}
            return answer(found, anchorVolumeId: asked.anchorVolumeId, offered: offered, scope: scope)
        }
    }

    /// The answer for what a query found in `scope`: its rows, how many more there are, or why there are none.
    static func answer(_ found: Found, anchorVolumeId: String?, offered: [RelatedScope], scope: RelatedScope) -> ArchivalNeighborsAnswer {
        var answer = ArchivalNeighborsAnswer(
            scopes: offered.count > 1 ? offered.map(\.rawValue) : [], scope: scope.rawValue, anchorVolumeId: anchorVolumeId,
            documents: found.documents.map {
                ArchivalNeighborsAnswer.Row(volumeId: $0.volumeId, documentId: $0.documentId,
                                            title: $0.header.isEmpty ? $0.documentId : $0.header, dateline: $0.dateline)
            },
            totalCount: found.totalCount, basis: found.basis)
        if found.totalCount > found.documents.count {
            answer.notShown = SourceExplorerCopy.neighborsNotShown(found.totalCount - found.documents.count)
        }
        if found.documents.isEmpty {
            answer.whyEmpty = "\(found.whyEmpty)"
            if found.whyEmpty != .failed {
                answer.emptyMessage = ArchivalNeighborsWords.server(
                    SourceExplorerCopy.emptyNeighborsList(found.whyEmpty, isScoped: scope != .all))
            }
        }
        return answer
    }

    /// What a sheet is opened for (`ArchivalNeighborsRequest`): a document, a volume's Sources row, a collection's
    /// record or a central-file class.
    enum NeighborsRequest: Equatable {
        case document(volumeId: String, documentId: String, documentYear: Int?)
        case volumeSource(lotFile: String?, recordGroup: String?, series: String?, repository: String?, decimalClass: String?,
                          jobNumber: String?, aliasLotFileNorm: String?, aliasNames: [String], anchorVolumeId: String?)
        case collection(lotFileNorm: String?, repository: String?, recordGroup: String?, names: [String])
        case decimalClass(String)

        /// The sheet's `anchorVolumeId`: the document's volume, or the Sources row's.
        var anchorVolumeId: String? {
            switch self {
            case .document(let volumeId, _, _): return volumeId
            case .volumeSource(_, _, _, _, _, _, _, _, let anchor): return anchor
            case .collection, .decimalClass: return nil
            }
        }

        /// The sheet's `defaultScope`: This volume for a Sources row, All volumes otherwise.
        var defaultScope: RelatedScope {
            switch self {
            case .volumeSource: return anchorVolumeId == nil ? .all : .volume
            case .document, .collection, .decimalClass: return .all
            }
        }

        /// `reconstructedAliasFallback`: the record's lot and names a Sources row carries, or none.
        var aliasFallback: IndexingPipeline.CollectionAliasFallback? {
            guard case .volumeSource(_, _, _, _, _, _, let aliasLot, let aliasNames, _) = self else { return nil }
            guard aliasLot != nil || !aliasNames.isEmpty else { return nil }
            return .init(lotFileNorm: aliasLot, names: aliasNames)
        }
    }

    /// The request a query names: a document by its volume and id, with the year it was opened with; a collection
    /// of the authority by its id; or an archival source by its keys, anchored on a volume or not, a class alone. A
    /// source's alias fallback is its two values, or the authority's record whose values they are (`aliasCollection`),
    /// as a volume's Sources outline names a row's record: the kit's `CollectionAliasFallback(record:)` gives them, and
    /// a record's names can run past what a query should carry (S22d's follow-up).
    static func neighborsRequest(_ query: FormQuery, resources: ServerResources) throws -> NeighborsRequest {
        func value(_ name: String) throws -> String? {
            guard let raw = try query.single(name) else { return nil }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.utf8.count <= 1_024 else { throw APIProblem.invalidParameter(name, "is longer than 1,024 bytes") }
            return trimmed.isEmpty ? nil : trimmed
        }
        // The keys of the other requests, which a document's or a collection's request may not mix with its own.
        let sourceKeys = ["lotFile", "recordGroup", "series", "repository", "decimalClass", "jobNumber", "aliasLot", "aliasName",
                          "aliasCollection", "anchor"]
        func refuseMixing(_ names: [String], in request: String) throws {
            if let mixed = names.first(where: { !query.values($0).isEmpty }) {
                throw APIProblem.invalidParameter(mixed, "a \(request)'s neighbours take no \(mixed)")
            }
        }
        if let volumeId = try value("volumeId") {
            try refuseMixing(["collection"] + sourceKeys, in: "document")
            guard resources.volume(volumeId) != nil else { throw APIProblem.volumeNotFound(volumeId) }
            guard let documentId = try value("documentId"), documentId.utf8.count <= 256, FRUSURLScheme.isSafeComponent(documentId) else {
                throw APIProblem.invalidParameter("documentId", "a document's neighbours need its id")
            }
            return .document(volumeId: volumeId, documentId: documentId, documentYear: try query.optionalInteger("year", in: 1_000...3_000))
        }
        if try value("documentId") != nil || !query.values("year").isEmpty {
            throw APIProblem.invalidParameter("volumeId", "a document's neighbours need its volume")
        }
        if let id = try value("collection") {
            try refuseMixing(sourceKeys, in: "collection")
            guard let record = try resources.collectionAuthorityRecord(id) else { throw resources.collectionNotFound(id) }
            return .collection(lotFileNorm: record.lotFileNorm, repository: record.repository, recordGroup: record.recordGroup,
                               names: [record.name] + record.aliases)
        }
        let lotFile = try value("lotFile"), recordGroup = try value("recordGroup"), series = try value("series")
        let repository = try value("repository"), decimalClass = try value("decimalClass"), jobNumber = try value("jobNumber")
        var aliasLot = try value("aliasLot")
        var aliasNames = (try query.list("aliasName") ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard aliasNames.count <= maximumAliases else {
            throw APIProblem.invalidParameter("aliasName", "names \(aliasNames.count) aliases, more than \(maximumAliases)")
        }
        guard aliasNames.allSatisfy({ $0.utf8.count <= 1_024 }) else {
            throw APIProblem.invalidParameter("aliasName", "is longer than 1,024 bytes")
        }
        if let id = try value("aliasCollection") {
            guard aliasLot == nil, aliasNames.isEmpty else {
                throw APIProblem.invalidParameter("aliasCollection", "names the fallback's record, so the query names no aliasLot or aliasName")
            }
            guard let record = try resources.collectionAuthorityRecord(id) else { throw resources.collectionNotFound(id) }
            let fallback = IndexingPipeline.CollectionAliasFallback(record: record)
            aliasLot = fallback.lotFileNorm
            aliasNames = fallback.names
        }
        var anchor: String?
        if let named = try value("anchor") {
            guard resources.volume(named) != nil else { throw APIProblem.volumeNotFound(named) }
            anchor = named
        }
        guard lotFile != nil || recordGroup != nil || series != nil || repository != nil || decimalClass != nil || jobNumber != nil else {
            throw APIProblem.invalidParameter("volumeId", "name a document, a collection or an archival source's keys")
        }
        if let decimalClass, lotFile == nil, recordGroup == nil, series == nil, repository == nil, jobNumber == nil,
           aliasLot == nil, aliasNames.isEmpty, anchor == nil {
            return .decimalClass(decimalClass)
        }
        return .volumeSource(lotFile: lotFile, recordGroup: recordGroup, series: series, repository: repository,
                             decimalClass: decimalClass, jobNumber: jobNumber, aliasLotFileNorm: aliasLot,
                             aliasNames: aliasNames, anchorVolumeId: anchor)
    }

    /// What a request's query found (`ArchivalNeighborsResult`): its documents, how many share the source, the line that
    /// names it, and why there are none where there are none.
    struct Found: Sendable {
        var documents: [IndexingPipeline.RelatedDocument] = []
        var totalCount = 0
        var basis: String?
        var whyEmpty: SourceExplorerCopy.EmptyNeighborsList = .source
    }

    /// `ArchivalNeighborsRequest.load(appState:scopeVolumeIds:)`: the kit's query for the request, over the volumes
    /// the scope names, or all of them. A document's empty list says whether the document gives anything to match on, and
    /// a query that fails says so: a source no document cites is another answer.
    static func load(_ request: NeighborsRequest, scopeVolumeIds: Set<String>?, pipeline: IndexingPipeline) async -> Found {
        do {
            let found: (documents: [IndexingPipeline.RelatedDocument], totalCount: Int, basis: String?)
            var whyEmpty: SourceExplorerCopy.EmptyNeighborsList = .source
            switch request {
            case .document(let volumeId, let documentId, let documentYear):
                found = try await pipeline.archivalNeighbors(
                    forVolumeId: volumeId, documentId: documentId, documentYear: documentYear,
                    scopeVolumeIds: scopeVolumeIds)
                whyEmpty = .document
                if found.documents.isEmpty {
                    switch try await pipeline.archivalNeighborsEmptyState(forVolumeId: volumeId, documentId: documentId) {
                    case .noNeighbors, .subjectNumericNoNeighbors: break
                    case .unmatched, .subjectNumericUnkeyed, .noSourceNote: whyEmpty = .documentUnmatched
                    }
                }
            case .volumeSource(let lotFile, let recordGroup, let series, let repository, let decimalClass, let jobNumber, _, _, _):
                found = try await pipeline.archivalNeighbors(
                    forLotFile: lotFile, recordGroup: recordGroup, series: series, repository: repository,
                    decimalClass: decimalClass, jobNumber: jobNumber, aliasFallback: request.aliasFallback,
                    scopeVolumeIds: scopeVolumeIds)
            case .collection(let lotFileNorm, let repository, let recordGroup, let names):
                found = try await pipeline.collectionNeighbors(
                    lotFileNorm: lotFileNorm, repository: repository, recordGroup: recordGroup, names: names,
                    scopeVolumeIds: scopeVolumeIds)
            case .decimalClass(let cls):
                found = try await pipeline.archivalNeighbors(
                    forLotFile: nil, recordGroup: nil, series: nil, repository: nil, decimalClass: cls,
                    scopeVolumeIds: scopeVolumeIds)
            }
            return Found(documents: found.documents, totalCount: found.totalCount, basis: found.basis, whyEmpty: whyEmpty)
        } catch {
            return Found(whyEmpty: .failed)
        }
    }
}

extension ServerResources {
    /// The collection authority's record `id`, the authority decoded on first use, which a route does first off the
    /// cooperative pool (`Blocking.run`); nil for an id it does not hold, and for an authority missing or malformed.
    func collectionAuthorityRecord(_ id: String) throws -> AuthorityCollectionRecord? {
        guard id.utf8.count <= 1_024 else { throw APIProblem.invalidParameter("collection", "is longer than 1,024 bytes") }
        return collectionAuthority?.record(id: id)
    }

    /// The refusal for an id the authority does not hold, with the record that took its place where the kit's rules lead
    /// to one, so that an address kept from an earlier release can still be followed.
    func collectionNotFound(_ id: String) -> APIProblem {
        var problem = APIProblem(.notFound, code: "COLLECTION_NOT_FOUND", detail: "The collection authority has no record \(id).")
        problem.successor = collectionAuthoritySuccessor(of: id).map { APIProblem.Successor(id: $0.id, name: $0.name) }
        return problem
    }

    /// The record an id that has left the authority now stands for: the one that a release named when it gave the id up
    /// (`RetiredCollections`), or else the one that the kit's rules lead to. A record's id is `lot:` and its lot's norm, or
    /// `txt:`, its repository's, a bar and its name's, and a release can change how either norm is made. So the id's own lot
    /// or name goes through the kit's rule again, and the record under that id, if there is one, is its successor. None where
    /// the rule leaves the id as it is, or leads to no record.
    func collectionAuthoritySuccessor(of id: String) -> AuthorityCollectionRecord? {
        if let named = RetiredCollections.successors[id].flatMap({ collectionAuthority?.record(id: $0) }) { return named }
        let current: String
        if id.hasPrefix("lot:") {
            current = "lot:" + SourceNoteParser.lotFileNorm(String(id.dropFirst(4)))
        } else if id.hasPrefix("txt:"), let bar = id.firstIndex(of: "|") {
            current = String(id[...bar]) + CollectionKeying.segmentNorm(String(id[id.index(after: bar)...]))
        } else {
            return nil
        }
        return current == id ? nil : collectionAuthority?.record(id: current)
    }

    /// The collection that an address puts in Archival Analytics' focus: the authority's record under the id, or the one
    /// that took its place, so that a graph's address kept from an earlier release opens on the collection it named.
    func collectionInFocus(_ id: String) throws -> AuthorityCollectionRecord {
        if let record = try collectionAuthorityRecord(id) ?? collectionAuthoritySuccessor(of: id) { return record }
        throw APIProblem(.notFound, code: "COLLECTION_NOT_FOUND",
                         detail: "The app can’t find this collection. Its name may have changed in an update, so look for it under Focus.")
    }
}
