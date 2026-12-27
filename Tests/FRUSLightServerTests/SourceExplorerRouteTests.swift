// Source Explorer's routes (PLAN's S22d), over the synthetic export: what a request may ask and what is refused,
// for a document's sources, the archival neighbours and a collection's record, and the answer while no index is
// served; how a neighbours request is read, as the app's sheet reads its own; and the panels the app's view draws
// for notes of the kinds the fixture volumes lack, built from the kit's resolution with the server's files. Every
// fixture note's record is held to the export generator's through the API in `SourceExplorerParityTests`. And the
// pre-1906 section's roll note over an index the kit builds of three despatches (PLAN's S35a).

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FTS5Store
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct SourceExplorerRouteTests {
    static let volume = UserHalfSearchTests.volume

    @Test func theSourcesRequestsAndRefusals() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let base = "/api/v1/volumes/\(Self.volume)/documents/d1/sources"
            let answer = try decode(SourceExplorerAnswer.self, try await client.execute(uri: base, method: .get))
            #expect(answer.volumeId == Self.volume && answer.documentId == "d1")
            // A note's sections, or a note-less document's: the provenance panels for one, never both.
            #expect(answer.hasSourceNote || (answer.provenance.isEmpty && answer.classificationMarking == nil))
            #expect(problemCode(try await client.execute(uri: "\(base)?scope=all", method: .get)) == "UNKNOWN_PARAMETER")
            #expect(problemCode(try await client.execute(uri: "/api/v1/volumes/frus1800nowhere/documents/d1/sources", method: .get))
                    == "VOLUME_NOT_FOUND")
            let long = String(repeating: "d", count: 257)
            #expect(problemCode(try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/documents/\(long)/sources", method: .get))
                    == "INVALID_PARAMETER")
            #expect(problemCode(try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/documents/d999/sources", method: .get))
                    == "DOCUMENT_NOT_FOUND")
        }
        let waiting = try await UserDataFixture()
        defer { withExtendedLifetime(waiting) {} }
        try await waiting.app.test(.router) { client in
            for path in ["/api/v1/volumes/\(Self.volume)/documents/d1/sources",
                         "/api/v1/archival-neighbors?volumeId=\(Self.volume)&documentId=d1",
                         "/api/v1/archival-collection?id=lot:66D204",
                         "/api/v1/volumes/\(Self.volume)/sources"] {
                let response = try await client.execute(uri: path, method: .get)
                #expect(response.status == .serviceUnavailable && problemCode(response) == "INDEX_NOT_READY", "\(path)")
            }
        }
    }

    @Test func theNeighboursRequestsAndRefusals() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let base = "/api/v1/archival-neighbors"
            let document = try decode(ArchivalNeighborsAnswer.self,
                                      try await client.execute(uri: "\(base)?volumeId=\(Self.volume)&documentId=d1", method: .get))
            // A document's list opens on All volumes, anchored on its volume, with the sheet's scopes. The synthetic
            // export writes no source notes, so its lists are empty: the rows each scope gives are held over the
            // fixture index, in `SourceExplorerParityTests`.
            #expect(document.scope == "all" && document.anchorVolumeId == Self.volume)
            #expect(document.scopes.first == "volume" && document.scopes.last == "all")
            // The document gives nothing to match on, and its list says so, whichever scope it looks in.
            let unmatched = "The app can’t match this document to others. For that, it needs a source note with a lot number, a central-files number, a film number, a CIA job number, a series in a record group, or a library’s collection."
            #expect(document.documents.isEmpty && document.totalCount == 0 && document.notShown == nil)
            #expect(document.whyEmpty == "documentUnmatched" && document.emptyMessage == unmatched)
            let volume = try decode(ArchivalNeighborsAnswer.self,
                                    try await client.execute(uri: "\(base)?volumeId=\(Self.volume)&documentId=d1&scope=volume", method: .get))
            #expect(volume.scope == "volume" && volume.whyEmpty == "documentUnmatched" && volume.emptyMessage == unmatched)
            // A Sources row's opens on This volume; a class alone has no picker. Neither is a document's, so its empty list
            // says that none cites the source, and where it looked.
            let row = try decode(ArchivalNeighborsAnswer.self,
                                 try await client.execute(uri: "\(base)?lotFile=66%20D%20204&anchor=\(Self.volume)", method: .get))
            #expect(row.scope == "volume" && row.anchorVolumeId == Self.volume)
            #expect(row.whyEmpty == "source" && row.emptyMessage
                    == "No document in this scope cites this archival source. Choose All volumes to search everything this server has indexed.")
            let cls = try decode(ArchivalNeighborsAnswer.self, try await client.execute(uri: "\(base)?decimalClass=611.61", method: .get))
            #expect(cls.scopes.isEmpty && cls.scope == "all" && cls.anchorVolumeId == nil)
            let collection = try decode(ArchivalNeighborsAnswer.self, try await client.execute(uri: "\(base)?collection=lot:66D204", method: .get))
            #expect(collection.scopes.isEmpty && collection.scope == "all")
            for list in [cls, collection] {
                #expect(list.whyEmpty == "source" && list.emptyMessage
                        == "No document in the volumes this server has indexed cites this archival source. This server may index more volumes later.")
            }
            // A Sources row naming its record for the fallback, which the route reads from the authority off the pool.
            let fallback = try decode(ArchivalNeighborsAnswer.self, try await client.execute(
                uri: "\(base)?lotFile=66%20D%20204&aliasCollection=lot:66D204&anchor=\(Self.volume)", method: .get))
            #expect(fallback.scope == "volume" && fallback.anchorVolumeId == Self.volume)
            for (query, code) in [
                ("", "INVALID_PARAMETER"), ("volumeId=\(Self.volume)", "INVALID_PARAMETER"),
                ("volumeId=frus1800nowhere&documentId=d1", "VOLUME_NOT_FOUND"), ("lotFile=1&anchor=frus1800nowhere", "VOLUME_NOT_FOUND"),
                ("collection=nowhere", "COLLECTION_NOT_FOUND"), ("decimalClass=611.61&scope=volume", "SCOPE_NOT_OFFERED"),
                ("volumeId=\(Self.volume)&documentId=d1&scope=everywhere", "INVALID_PARAMETER"),
                ("volumeId=\(Self.volume)&documentId=d1&year=12", "INVALID_PARAMETER"), ("degree=1", "UNKNOWN_PARAMETER"),
                // A document the index lacks; a request mixing another's keys; a document named without its volume.
                ("volumeId=\(Self.volume)&documentId=d999", "DOCUMENT_NOT_FOUND"),
                ("volumeId=\(Self.volume)&documentId=d1&lotFile=1", "INVALID_PARAMETER"),
                ("collection=nowhere&lotFile=1", "INVALID_PARAMETER"), ("documentId=d1", "INVALID_PARAMETER"),
                ("lotFile=1&aliasName=\(String(repeating: "n", count: 1_025))", "INVALID_PARAMETER"),
            ] {
                #expect(problemCode(try await client.execute(uri: "\(base)?\(query)", method: .get)) == code, "\(query)")
            }
            let aliases = (0...ArchivalNeighborsRoutes.maximumAliases).map { "aliasName=n\($0)" }.joined(separator: "&")
            #expect(problemCode(try await client.execute(uri: "\(base)?lotFile=1&\(aliases)", method: .get)) == "INVALID_PARAMETER")
        }
    }

    /// What a list says of itself, over source notes put in the index: that no other document shares a document's source, in
    /// its scope or in every volume; how many more share it than the list shows; and, where the index can't be asked, that
    /// the app couldn't look, which is no answer about the source and which the browser says in its own words. Source
    /// Explorer's own list says the same three things of the same document.
    @Test func whatANeighboursListSaysOfItself() async throws {
        let note = "Source: Department of State, Presidential Correspondence: Lot 66 D 204. Secret."
        /// Documents of the volume that cite the lot, the first of them with its note in the text that `…/sources` reads.
        func citing(_ documents: String...) -> String {
            let rows = documents.map {
                "('\(Self.volume)', '\($0)', 'Department of State', '66 D 204', '66D204', 'Presidential Correspondence', 'lot_file', '\(note)')"
            }
            return """
                UPDATE document_cache SET source_note = '\(note)' WHERE volume_id = '\(Self.volume)' AND document_id = 'd1';
                INSERT INTO document_sources (volume_id, document_id, repository, lot_file, lot_file_norm, series_name, citation_era, raw_text)
                VALUES \(rows.joined(separator: ", "));
                """
        }
        let document = "/api/v1/archival-neighbors?volumeId=\(Self.volume)&documentId=d1"
        let sources = "/api/v1/volumes/\(Self.volume)/documents/d1/sources"

        let alone = try await UserDataFixture(indexed: true, edits: citing("d1"))
        defer { withExtendedLifetime(alone) {} }
        try await alone.app.test(.router) { client in
            let everywhere = "No other document in the volumes this server has indexed cites this archival source. This server may index more volumes later."
            let all = try decode(ArchivalNeighborsAnswer.self, try await client.execute(uri: document, method: .get))
            #expect(all.documents.isEmpty && all.whyEmpty == "document" && all.emptyMessage == everywhere && all.basis == "Lot 66 D 204")
            let here = try decode(ArchivalNeighborsAnswer.self, try await client.execute(uri: "\(document)&scope=volume", method: .get))
            #expect(here.whyEmpty == "document" && here.emptyMessage
                    == "No other document in this scope cites this archival source. Choose All volumes to search everything this server has indexed.")
            let panel = try decode(SourceExplorerAnswer.self, try await client.execute(uri: sources, method: .get)).neighbours
            #expect(panel.documents.isEmpty && panel.emptyState == "noNeighbors" && panel.emptyMessage == everywhere)
        }

        // The kit counts the source notes and lists the documents, so a note whose document the index lacks is one more
        // than the list shows, as the thirty-first of a long list is.
        let more = try await UserDataFixture(indexed: true, edits: citing("d1", "d2", "d3"))
        defer { withExtendedLifetime(more) {} }
        try await more.app.test(.router) { client in
            let all = try decode(ArchivalNeighborsAnswer.self, try await client.execute(uri: document, method: .get))
            #expect(all.documents.map(\.documentId) == ["d2"] && all.totalCount == 2)
            #expect(all.notShown == "Not shown: 1 more document that shares this source.")
            #expect(all.whyEmpty == nil && all.emptyMessage == nil)
            let panel = try decode(SourceExplorerAnswer.self, try await client.execute(uri: sources, method: .get)).neighbours
            #expect(panel.documents.map(\.documentId) == ["d2"] && panel.notShown == all.notShown)
            #expect(panel.emptyState == nil && panel.emptyMessage == nil)
        }

        let unread = try await UserDataFixture(indexed: true, edits: citing("d1", "d2")
                                               + " ALTER TABLE document_sources RENAME TO document_sources_away;")
        defer { withExtendedLifetime(unread) {} }
        try await unread.app.test(.router) { client in
            let base = "/api/v1/archival-neighbors"
            for asked in [document, "\(document)&scope=volume", "\(base)?lotFile=66%20D%20204&anchor=\(Self.volume)",
                          "\(base)?decimalClass=611.61", "\(base)?collection=lot:66D204"] {
                let list = try decode(ArchivalNeighborsAnswer.self, try await client.execute(uri: asked, method: .get))
                #expect(list.documents.isEmpty && list.whyEmpty == "failed" && list.emptyMessage == nil, "\(asked)")
            }
            let panel = try decode(SourceExplorerAnswer.self, try await client.execute(uri: sources, method: .get)).neighbours
            #expect(panel.documents.isEmpty && panel.emptyState == "failed" && panel.emptyMessage == nil)
        }
    }

    /// The kit's sentences for an empty list, each as the kit writes it and as this server says it. A sentence that the kit
    /// rewords fails on its left side, before a page tells a reader that they indexed a volume, or can index one.
    @Test func whyAListIsEmptyIsSaidOfTheServer() {
        let said: [(kit: String, app: String, server: String)] = [
            (SourceExplorerCopy.noNeighbors(.noNeighbors),
             "No other document in your indexed volumes cites this archival source. You can index more volumes and look again.",
             "No other document in the volumes this server has indexed cites this archival source. This server may index more volumes later."),
            (SourceExplorerCopy.noNeighbors(.subjectNumericNoNeighbors),
             "This source note cites the Subject-Numeric File, and no other document in your indexed volumes cites the same file. You can index more volumes and look again.",
             "This source note cites the Subject-Numeric File, and no other document in the volumes this server has indexed cites the same file. This server may index more volumes later."),
            (SourceExplorerCopy.emptyNeighborsList(.document, isScoped: false),
             "No other document in your indexed volumes cites this archival source. You can index more volumes and look again.",
             "No other document in the volumes this server has indexed cites this archival source. This server may index more volumes later."),
            (SourceExplorerCopy.emptyNeighborsList(.source, isScoped: false),
             "No document in your indexed volumes cites this archival source. You can index more volumes and look again.",
             "No document in the volumes this server has indexed cites this archival source. This server may index more volumes later."),
            (SourceExplorerCopy.emptyNeighborsList(.document, isScoped: true),
             "No other document in this scope cites this archival source. Choose All volumes to search everything you’ve indexed.",
             "No other document in this scope cites this archival source. Choose All volumes to search everything this server has indexed."),
            (SourceExplorerCopy.emptyNeighborsList(.source, isScoped: true),
             "No document in this scope cites this archival source. Choose All volumes to search everything you’ve indexed.",
             "No document in this scope cites this archival source. Choose All volumes to search everything this server has indexed."),
        ]
        for sentence in said {
            #expect(sentence.kit == sentence.app)
            #expect(ArchivalNeighborsWords.server(sentence.kit) == sentence.server)
        }
        // The rest speak of the source note alone, and pass as the kit writes them.
        for sentence in [SourceExplorerCopy.noNeighbors(.subjectNumericUnkeyed), SourceExplorerCopy.noNeighbors(.unmatched),
                         SourceExplorerCopy.noNeighbors(.noSourceNote), SourceExplorerCopy.emptyNeighborsList(.documentUnmatched, isScoped: true),
                         SourceExplorerCopy.emptyNeighborsList(.documentUnmatched, isScoped: false)] {
            #expect(ArchivalNeighborsWords.server(sentence) == sentence && !sentence.contains("index"))
        }
    }

    @Test func aNeighboursRequestIsReadAsTheSheetReadsIts() throws {
        let resources = try TestResources.value()
        func request(_ query: String) throws -> ArchivalNeighborsRoutes.NeighborsRequest {
            try ArchivalNeighborsRoutes.neighborsRequest(try FormQuery(query), resources: resources)
        }
        let document = try request("volumeId=\(Self.volume)&documentId=d3&year=1961")
        #expect(document == .document(volumeId: Self.volume, documentId: "d3", documentYear: 1961))
        #expect(document.defaultScope == .all && document.anchorVolumeId == Self.volume && document.aliasFallback == nil)
        let row = try request("lotFile=66%20D%20204&recordGroup=59&aliasLot=66D204&aliasName=Presidential%20Correspondence&anchor=\(Self.volume)")
        #expect(row.defaultScope == .volume && row.anchorVolumeId == Self.volume)
        #expect(row.aliasFallback?.lotFileNorm == "66D204" && row.aliasFallback?.names == ["Presidential Correspondence"])
        // A Sources row with no anchor opens on All volumes; a class with nothing else is the class's request.
        #expect(try request("lotFile=1").defaultScope == .all)
        #expect(try request("decimalClass=611.61") == .decimalClass("611.61"))
        #expect(try request("decimalClass=611.61&anchor=\(Self.volume)").defaultScope == .volume)
        guard case .collection(let lot, _, _, let names) = try request("collection=lot:66D204") else {
            Issue.record("a collection's request")
            return
        }
        let record = try #require(resources.collectionAuthority?.record(id: "lot:66D204"))
        #expect(lot == record.lotFileNorm && names == [record.name] + record.aliases)
        // A Sources row names the record whose names its fallback reads, and the route takes them from the kit's
        // `CollectionAliasFallback(record:)` (S22d's follow-up): a record whose names run past what a query may carry
        // is named by its id alone.
        let named = try request("lotFile=66%20D%20204&aliasCollection=lot:66D204&anchor=\(Self.volume)")
        #expect(named.aliasFallback == IndexingPipeline.CollectionAliasFallback(record: record) && named.defaultScope == .volume)
        // The record whose names are longest, some past what `aliasName` may carry.
        let records = try #require(resources.collectionAuthority?.collections)
        let long = try #require(records.max { ([$0.name] + $0.aliases).joined().utf8.count < ([$1.name] + $1.aliases).joined().utf8.count })
        #expect(([long.name] + long.aliases).contains { $0.utf8.count > 1_024 })
        var query = URLComponents()
        query.queryItems = [URLQueryItem(name: "recordGroup", value: "59"), URLQueryItem(name: "series", value: "Central Files"),
                            URLQueryItem(name: "aliasCollection", value: long.id)]
        let wide = try request(query.percentEncodedQuery ?? "")
        #expect(wide.aliasFallback == IndexingPipeline.CollectionAliasFallback(record: long))
        func refusal(_ query: String) -> APIProblem? {
            do { _ = try request(query); return nil } catch { return error as? APIProblem }
        }
        for (query, name) in [("lotFile=1&aliasCollection=lot:66D204&aliasLot=66D204", "aliasCollection"),
                              ("lotFile=1&aliasCollection=lot:66D204&aliasName=a", "aliasCollection"),
                              ("collection=lot:66D204&aliasCollection=lot:66D204", "aliasCollection"),
                              ("volumeId=\(Self.volume)&documentId=d1&aliasCollection=lot:66D204", "aliasCollection")] {
            let problem = refusal(query)
            #expect(problem?.code == "INVALID_PARAMETER" && problem?.description.contains(name) == true, "\(query): \(String(describing: problem))")
        }
        #expect(refusal("lotFile=1&aliasCollection=nowhere")?.code == "COLLECTION_NOT_FOUND")
    }

    @Test func aCollectionsRecordAndItsRefusals() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let record = try #require(try TestResources.value().collectionAuthority?.record(id: "lot:66D204"))
        try await fixture.app.test(.router) { client in
            let answer = try decode(ArchivalCollectionAnswer.self,
                                    try await client.execute(uri: "/api/v1/archival-collection?id=lot:66D204", method: .get))
            #expect(answer.id == record.id && answer.name == record.name && answer.aliases == record.aliases)
            // The repository and the lot by the names a reader knows, and not by the authority's keys.
            #expect(answer.repository == record.repositoryName && answer.recordGroup == record.recordGroup)
            #expect(answer.lotNumber == record.lotNumber && answer.lotNumber == "66 D 204" && record.lotFileNorm == "66D204")
            #expect(answer.volumes.map(\.volumeId) == record.volumeIds)
            #expect(answer.volumes.allSatisfy { $0.title != nil })
            #expect(answer.children.map(\.name) == record.children.map(\.name))
            // The sections from the bundled files (S22d's follow-up), each held to the view in `SourceExplorerRecordParityTests`.
            #expect(answer.previewRowCap == CollectionRelations.previewRowCap)
            #expect(answer.catalog?.url == record.catalogURL && answer.catalog?.naId == record.naId)
            #expect(answer.related?.isEmpty == false && answer.timeline?.eras.count ?? 0 >= 2)
            for (query, code) in [("", "INVALID_PARAMETER"), ("id=", "INVALID_PARAMETER"), ("id=nowhere", "COLLECTION_NOT_FOUND"),
                                  ("id=a&id=b", "INVALID_PARAMETER"), ("scope=all", "UNKNOWN_PARAMETER")] {
                #expect(problemCode(try await client.execute(uri: "/api/v1/archival-collection?\(query)", method: .get)) == code, "\(query)")
            }
        }
    }

    /// An address kept from an earlier release (PLAN's S38a): a record's id is its lot's key or its name's, by rules the app's
    /// data can change, so an id the authority has given up goes to the record that the release named for it, or is read by the
    /// rules as they are now, and the refusal names the record they lead to. An id that neither leads on is refused as any
    /// other is.
    @Test func anAddressAnUpdateChanged() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let authority = try #require(try TestResources.value().collectionAuthority)
        @Sendable func address(_ path: String, _ name: String, _ id: String) -> String {
            "/api/v1/\(path)?\(name)=\(id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? id)"
        }
        try await fixture.app.test(.router) { client in
            for (id, successor) in [
                // The lot's key once ran on with the words after its number.
                ("lot:64D563FILESOFTHEPOLICYPLANNINGSTAFF", APIProblem.Successor(id: "lot:64D563", name: "PPS Files, Lot 64 D 563")),
                // An abbreviation's stops are no part of a name's key.
                ("txt:|j.c.s. file", APIProblem.Successor(id: "txt:|jcs file", name: "JCS Files")),
                // Two that no rule leads on: a file by its abbreviation that joined its lot's record, and a lot whose number was
                // typed with the word before it.
                ("txt:|cfm file", APIProblem.Successor(id: "lot:M88", name: "CFM Files, Lot M–88")),
                ("lot:FILE66D329", APIProblem.Successor(id: "lot:66D329", name: "ARA/PAN Files: Lot 66 D 329")),
            ] {
                #expect(authority.record(id: id) == nil && authority.record(id: successor.id)?.name == successor.name, "\(id)")
                for uri in [address("archival-collection", "id", id), address("archival-neighbors", "collection", id)] {
                    let refused = try problem(try await client.execute(uri: uri, method: .get), .notFound)
                    #expect(refused.code == "COLLECTION_NOT_FOUND" && refused.successor == successor, "\(uri)")
                }
            }
            // Two that stand for nothing now, and one that never stood for anything.
            for id in ["lot:77D351", "txt:|kissinger", "nowhere"] {
                #expect(authority.record(id: id) == nil, "\(id)")
                let refused = try problem(try await client.execute(uri: address("archival-collection", "id", id), method: .get), .notFound)
                #expect(refused.code == "COLLECTION_NOT_FOUND" && refused.successor == nil, "\(id)")
            }
        }
    }

    /// A volume's outline where the index holds the volume's documents and no list of its sources, where a pass over the volume
    /// finished and found none, and where its list is stored: the answer says whether the list is there to show
    /// (`IndexingPipeline.canShow(_:of:)`), so that the page tells a volume that waits from one with no list.
    @Test func aVolumesOutlineAndItsRefusals() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let base = "/api/v1/volumes/\(Self.volume)/sources"
            let outline = try decode(VolumeSourcesOutline.self, try await client.execute(uri: base, method: .get))
            #expect(outline.volumeId == Self.volume)
            // The index holds the volume's documents, and neither its list nor the record that a pass over it finished: the
            // list isn't there to show, and the page says that it's waiting and not that the volume has none.
            #expect(outline.rows.isEmpty && !outline.indexed)
            #expect(problemCode(try await client.execute(uri: "\(base)?scope=all", method: .get)) == "UNKNOWN_PARAMETER")
            #expect(problemCode(try await client.execute(uri: "/api/v1/volumes/frus1800nowhere/sources", method: .get)) == "VOLUME_NOT_FOUND")
        }
        // A volume whose pass finished and found no list, and one whose list is stored before its pass's end.
        let finished = try await servingSyntheticExport(includesOwnText: true)
        defer { withExtendedLifetime(finished) {} }
        try await finished.app.test(.router) { client in
            let outline = try decode(VolumeSourcesOutline.self, try await client.execute(
                uri: "/api/v1/volumes/\(SyntheticExport.ownTextVolume)/sources", method: .get))
            #expect(outline.rows.isEmpty && outline.indexed)
        }
        let listed = try await UserDataFixture(indexed: true, edits: """
            INSERT INTO volume_sources (volume_id, entry_text, kind) VALUES ('\(Self.volume)', 'Unpublished Sources', 'prose');
            """)
        defer { withExtendedLifetime(listed) {} }
        try await listed.app.test(.router) { client in
            let outline = try decode(VolumeSourcesOutline.self,
                                     try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/sources", method: .get))
            #expect(outline.rows.map(\.text) == ["Unpublished Sources"] && outline.indexed)
        }
    }

    /// The outline's rows as the app's view draws them, from rows of the kinds a volume's Sources section holds,
    /// with the server's bundled files: a lot's record and entry numbers, a record group the row names and not one
    /// it inherits, nothing for a lot NARA divides but the line that says so, and plain prose and published works;
    /// and each row's Archival Neighbors button, by its keys as `makeNeighborsTarget` builds them, a library's
    /// collection by its own text and the library's heading with none, with its count of the batch's, or none
    /// where the batch failed, and the record its fallback reads, the Collection link's.
    @Test func theOutlinesRows() throws {
        let resources = try TestResources.value()
        let entries = [
            VolumeSourceEntry(kind: .prose, rawText: "Unpublished Sources", note: "A note no prose row shows."),
            VolumeSourceEntry(kind: .item, depth: 0, isHeading: true, rawText: "National Archives and Records Administration"),
            VolumeSourceEntry(kind: .item, depth: 1, recordGroup: "59", rawText: "RG 59, Records of the Department of State"),
            VolumeSourceEntry(kind: .item, depth: 2, recordGroup: "59", rawText: "Central Files, 1970–1973"),
            VolumeSourceEntry(kind: .item, depth: 2, recordGroup: "59", lotFile: "66 D 204", lotFileNorm: "66D204",
                              rawText: "Presidential Correspondence: Lot 66 D 204", note: "Correspondence of the President."),
            VolumeSourceEntry(kind: .item, depth: 2, recordGroup: "59", lotFile: "62 D 430", lotFileNorm: "62D430",
                              rawText: "Executive Secretariat Files: Lot 62 D 430"),
            VolumeSourceEntry(kind: .item, depth: 0, isHeading: true, repository: "Kennedy Library",
                              rawText: "John F. Kennedy Library, Boston, Massachusetts"),
            VolumeSourceEntry(kind: .item, depth: 1, repository: "Kennedy Library", rawText: "National Security Files"),
            VolumeSourceEntry(kind: .item, depth: 0, jobNumber: "80-B01676R", rawText: "Job 80-B01676R"),
            VolumeSourceEntry(kind: .bibliography, lotFile: "66 D 204", rawText: "A book that names Lot 66 D 204."),
            VolumeSourceEntry(kind: .item, depth: 0, isHeading: true, repository: "Johnson Library",
                              rawText: "Lyndon B. Johnson Library, Austin, Texas"),
            // A file named with the office that kept it, whose series the parser takes for the office, and a row that names the
            // office first.
            VolumeSourceEntry(kind: .item, depth: 1, recordGroup: "59", seriesName: "Bureau of Near Eastern and South Asian Affairs",
                              rawText: "India political files, 1964–1966, Bureau of Near Eastern and South Asian Affairs"),
            VolumeSourceEntry(kind: .item, depth: 1, recordGroup: "59", seriesName: "Bureau of Intelligence and Research",
                              rawText: "Bureau of Intelligence and Research, Files of the Director"),
        ]
        let lotKey = try #require(IndexingPipeline.neighborCountKey(forLotFile: "66 D 204", recordGroup: "59", series: nil))
        let rows = VolumeSourcesRoutes.outline(volumeId: Self.volume, indexed: true, entries: entries, counts: [lotKey: 7],
                                               resources: resources).rows
        #expect(rows.map(\.kind) == ["prose", "item", "item", "item", "item", "item", "item", "item", "item", "bibliography", "item",
                                     "item", "item"])
        #expect(rows[0].note == nil && rows[0].catalogURL == nil && rows[0].neighbours == nil)
        #expect(rows[1].isHeading && rows[1].catalogURL == nil && rows[1].neighbours == nil)
        #expect(rows[2].catalogURL == "https://catalog.archives.gov/id/388")
        // A row beneath the record group that does not name it borrows no link, and a record group with no series is
        // no key.
        #expect(rows[3].catalogURL == nil && rows[2].neighbours == nil && rows[3].neighbours == nil)
        #expect(rows[4].catalogURL == "https://catalog.archives.gov/id/2538452" && rows[4].entryNumbers == ["A1 1590"])
        #expect(rows[4].note == "Correspondence of the President." && rows[4].seriesEntryNumbers == nil)
        // The lot's button, counted by the batch, with its record's names for the fallback; its Collection link.
        let lotRecord = try #require(resources.collectionAuthority?.record(id: "lot:66D204"))
        #expect(rows[4].neighbours == .init(lotFile: "66 D 204", recordGroup: "59", aliasCollection: "lot:66D204", count: 7))
        #expect(rows[4].collection == .init(id: "lot:66D204", volumeCount: lotRecord.volumeIds.count) && rows[4].dividedSeriesCount == nil)
        // NARA divides 62 D 430 across several series, so it resolves to none of them, and the row says across how many.
        let divided = try #require(resources.archivalIndexes.claimants?.claimants(forRawLot: "62D430"))
        #expect(rows[5].catalogURL == nil && rows[5].entryNumbers == nil && rows[5].dividedSeriesCount == divided.count && divided.count > 1)
        #expect(rows[5].neighbours?.lotFile == "62 D 430" && rows[5].neighbours?.count == 0)
        // A library's heading names the library, so it has no key; its collection's own text is the key.
        #expect(rows[6].neighbours == nil)
        #expect(rows[7].neighbours?.series == "National Security Files" && rows[7].neighbours?.repository == "Kennedy Library")
        #expect(rows[8].neighbours == .init(jobNumber: "80-B01676R", count: 0))
        // An office's name is no file's, so a row that names the file is asked for by its own text (the app's row L175).
        #expect(rows[11].neighbours?.series == "India political files, 1964–1966, Bureau of Near Eastern and South Asian Affairs")
        #expect(rows[12].neighbours?.series == "Bureau of Intelligence and Research" && rows[12].neighbours?.recordGroup == "59")
        #expect(rows[9].catalogURL == nil && rows[9].entryNumbers == nil && rows[9].neighbours == nil && rows[9].collection == nil)
        // A heading of the volume's own list that the authority has no record for, which the volume sources say more than
        // one volume prints: its volumes, each by the name the app gives it.
        let heading = "Lyndon B. Johnson Library, Austin, Texas"
        let cited = try #require(resources.archivalIndexes.volumeSources?.authority(recordGroup: nil, lotFile: nil, text: heading))
        #expect(resources.collectionAuthority?.record(forFrontMatterText: heading, repository: "Johnson Library", lotFileNorm: nil,
                                                      decimalClass: nil) == nil)
        #expect(cited.volumeIds.count > 1 && cited.volumeIds.contains(Self.volume))
        #expect(rows[10].collection == nil && rows[10].neighbours == nil && rows[10].crossVolume?.map(\.volumeId) == cited.volumeIds)
        #expect(rows[10].crossVolume?.allSatisfy { $0.title == resources.volume($0.volumeId)?.displayTitle } == true)
        // A batch that failed counts none, and each button is drawn plain.
        let unknown = VolumeSourcesRoutes.outline(volumeId: Self.volume, indexed: true, entries: entries, counts: nil, resources: resources).rows
        #expect(unknown.compactMap(\.neighbours).allSatisfy { $0.count == nil })
        #expect(unknown[4].neighbours?.lotFile == "66 D 204")
    }

    /// The record's NARA Catalog link, withheld where the central files trace the record's NAID to a mis-resolution
    /// (#351), as the view's `showsCatalogLink` withholds it: no shipped lot is so flagged at this pin, so the test
    /// flags 66 D 204's in a copy of the server's files.
    @Test func aRecordsCatalogLinkPastTheGuard() throws {
        let folder = try TemporaryDirectory()
        defer { withExtendedLifetime(folder) {} }
        let source = RepositoryFiles.resources
        for name in try FileManager.default.contentsOfDirectory(atPath: source.path) where name != "central-files-index.json" {
            try FileManager.default.createSymbolicLink(at: folder.url.appendingPathComponent(name),
                                                       withDestinationURL: source.appendingPathComponent(name))
        }
        let record = try #require(try TestResources.value().collectionAuthority?.record(id: "lot:66D204"))
        let naId = try #require(record.naId)
        var central = try #require(try JSONSerialization.jsonObject(
            with: Data(contentsOf: source.appendingPathComponent("central-files-index.json"))) as? [String: Any])
        var lots = try #require(central["lotFiles"] as? [[String: Any]])
        let flagged = try #require(lots.firstIndex { $0["naId"] as? String == naId })
        lots[flagged]["levelOfDescription"] = "fileUnit"
        central["lotFiles"] = lots
        try JSONSerialization.data(withJSONObject: central).write(to: folder.url.appendingPathComponent("central-files-index.json"))
        let guarded = try ServerResources.load(from: folder.url)
        let stats = IndexingPipeline.CollectionLocalStats(documentCount: 0, volumeCount: 0)
        #expect(ArchivalCollectionRoutes.answer(record: record, stats: stats, resources: guarded).catalog == nil)
        #expect(ArchivalCollectionRoutes.answer(record: record, stats: stats, resources: try TestResources.value()).catalog?.naId == naId)
    }

    /// Divided at NARA's sentence that the catalogue link names one of the series, said only where the record's own
    /// NAID is one of them: every divided record's is at this pin, so the test decodes one whose is not.
    @Test func aDividedLotsRecordNamesItsOwnSeriesOnlyWhereItIsOne() throws {
        let resources = try TestResources.value()
        let stats = IndexingPipeline.CollectionLocalStats(documentCount: 0, volumeCount: 0)
        let claimants = try #require(resources.archivalIndexes.claimants?.claimants(forRawLot: "64D563"))
        func record(naId: String?) throws -> AuthorityCollectionRecord {
            var fields: [String: Any] = ["id": "lot:64D563", "name": "S/P Files: Lot 64 D 563", "lotFileNorm": "64D563",
                                         "volumeIds": ["frus1961-63v06"]]
            if let naId { fields["naId"] = naId }
            return try JSONDecoder().decode(AuthorityCollectionRecord.self, from: JSONSerialization.data(withJSONObject: fields))
        }
        for (naId, includes) in [(claimants[0].naId, true), ("0", false), (nil, false)] {
            let divided = ArchivalCollectionRoutes.answer(record: try record(naId: naId), stats: stats, resources: resources).divided
            #expect(divided?.claimants.count == claimants.count && divided?.includesRecordsNAID == includes, "\(naId ?? "none")")
        }
    }

    /// The panels for notes of the kinds the fixtures lack, through the kit's resolution with no index, as the app's
    /// view draws them while its index starts.
    @Test func thePanelsTheFixturesLack() async throws {
        let resources = try TestResources.value()
        func answer(_ note: String, dateline: String? = nil, volume: String = Self.volume) async -> SourceExplorerAnswer {
            let entry = DocumentBrowserEntry(documentId: "d1", volumeId: volume, header: "A document", dateline: dateline, sourceNote: note)
            let dependencies = SourceExplorerResolution.Dependencies(
                collectionAuthority: resources.collectionAuthority, centralFiles: resources.archivalIndexes.centralFiles,
                chiefsOfMission: .empty, presidentialLibraries: resources.sourceExplorer(\.presidentialLibraries),
                curatedLibraries: resources.sourceExplorer(\.curatedLibraries),
                parsedDocuments: SourceExplorerRoutes.ReaderDocuments(reader: ReaderService(volumesDirectory: RepositoryFiles.resources, resources: resources)),
                volumeURL: nil)
            let resolution = await SourceExplorerResolution(rawSourceNote: note).resolved(
                route: CountrySeriesRoute(header: entry.header, dateline: dateline, year: nil, volumeId: nil, documentId: nil),
                pipeline: nil, dependencies: dependencies)
            return SourceExplorerRoutes.answer(entry: entry, resolution: resolution, resources: resources)
        }
        func kinds(_ answer: SourceExplorerAnswer) -> [String] { answer.provenance.map(\.kind) }

        // RG 256: the Paris Peace Conference's records, from the kit, after the Provenance rows.
        let paris = await answer("Paris Peace Conf. 185.001/28: Telegram")
        #expect(kinds(paris).prefix(2) == ["centralFiles", "parisPeace"])
        let peace = try #require(paris.provenance.first { $0.kind == "parisPeace" })
        #expect(peace.title == ParisPeaceRecords.sectionTitle && peace.records?.count == 2 && peace.findingAids?.isEmpty == false)

        // The Commission kept a decimal file of its own, and its records are no central files of the Department's.
        #expect(paris.provenance.first?.typeValue == "Paris Peace Conference Records (RG 256)" && paris.provenance.first?.recordGroup == "RG 256")

        // A 1906–1910 file number: the Numerical File's rolls or its gap, the year read from the dateline.
        let numerical = await answer("File No. 551/79", dateline: "Washington, March 4, 1908.")
        #expect(numerical.year == 1908 && kinds(numerical).contains("numericalFile"))
        #expect(numerical.provenance.first?.typeValue == "State Dept. Central Files (RG 59)")
        #expect(numerical.provenance.first?.request
                == "To request the original record from NARA, give them the file number above. Add any telegram serial number, the from/to information, and the document’s date. Archivists use these details to find the record within the file.")
        // The Department opened the decimal file in the middle of 1910, so a number of that year says which file it is in: a
        // case's is in the Numerical File and a class's isn't, whose period, page and manual are the decimal file's. The
        // export's record of a class's keeps the gap it writes for the year, which no screen shows.
        let ofACase = await answer("File No. 551/79", dateline: "Washington, March 4, 1910.")
        #expect(ofACase.year == 1910 && kinds(ofACase).contains("numericalFile"))
        #expect(ofACase.provenance.first { $0.kind == "filingPeriod" }?.period?.label == "1906–1910")
        let ofAClass = await answer("File No. 723.2515/110.", dateline: "Petropolis, March 17, 1910.")
        #expect(ofAClass.year == 1910 && !kinds(ofAClass).contains("numericalFile") && ofAClass.offline.numericalFileCoverageGap == true)
        let decimal = try #require(ofAClass.provenance.first { $0.kind == "filingPeriod" })
        #expect(decimal.period?.label == "1910–1929" && decimal.manual?.url.hasSuffix("manual-1910-49.pdf") == true)

        // A class of three digits, read by the volume's year (FRUS-Explorer#2281): from 1912 it's a class, and before, a case.
        let labelled = await answer("File No. 138/55", volume: "frus1915")
        #expect(labelled.keys.decimalClass == "138")
        let case138 = await answer("File No. 138/55", volume: "frus1909")
        #expect(case138.keys.decimalClass == nil)

        // The Central Foreign Policy File, by who holds the document (FRUS-Explorer#2336): the National Archives, or the
        // Department of State, which still holds what is dated from 1980 on, with no AAD database to look in, and what was
        // filmed from 1980 on whatever its date.
        let held = await answer("Source: National Archives, RG 59, Central Foreign Policy File, P780123–0667. Secret.",
                                dateline: "Washington, May 4, 1978.")
        let archives = try #require(held.provenance.first)
        #expect(kinds(held) == ["cfpf"] && archives.typeValue == "State Dept. Central Foreign Policy File (1973–1979)")
        #expect(archives.request
                == "To request the original record from NARA, give them the file identifier above. Add any telegram channel and serial numbers, the from/to information, and the document’s date.")
        #expect(archives.links?.map(\.label) == ["CFPF Frequently Asked Questions (PDF)", nil])
        let dated = await answer("Source: Department of State, Central Foreign Policy File, P820123–0667. Secret.",
                                 dateline: "Washington, May 4, 1982.")
        let from1980 = try #require(dated.provenance.first)
        #expect(kinds(dated) == ["cfpf"] && from1980.typeValue == "State Dept. Central Foreign Policy File (from 1980 on)")
        #expect(from1980.request
                == "NARA says that the Department of State still holds its central files from 1980 on. To see the original record, send the Department a request under the Freedom of Information Act. Give the file identifier above, any telegram number, the from/to information, and the document’s date.")
        #expect(from1980.links?.map(\.label) == ["CFPF Frequently Asked Questions (PDF)"])
        let filmed = await answer("Source: National Archives, RG 59, Central Foreign Policy File, P800005–0443. Secret; Nodis.",
                                  dateline: "Washington, June 4, 1979.")
        let byFilm = try #require(filmed.provenance.first)
        #expect(byFilm.typeValue == archives.typeValue && byFilm.links?.count == 2)
        #expect(byFilm.request
                == "NARA sends requests for film numbers from P80 on to the Department of State. To see the original record, send the Department a request under the Freedom of Information Act. Give the file identifier above, any telegram number, the from/to information, and the document’s date.")
        #expect(byFilm.explainer
                == "The AAD database has index entries for documents dated through 1979, so it may list this one. No API key is required for either resource.")
        // A note that gives no number has none "above" to give, and says so.
        let unnumbered = await answer("Source: National Archives, RG 59, Central Foreign Policy File. Secret.",
                                      dateline: "Washington, May 4, 1978.")
        #expect(unnumbered.provenance.first?.request
                == "The app found no film number in this source note. To request the original record from NARA, give them the whole note, any telegram number, the from/to information, and the document’s date.")

        // A decimal file in a digitized class: NARA's scans of the range its serial lands in.
        let scanned = await answer("File No. 763.72111/6000.")
        let scans = try #require(scanned.provenance.first { $0.kind == "digitizedScans" })
        #expect(scans.scanState == "resolved" && scans.scans?.count == 1 && scans.caveat == SourceExplorerPanels.scanCaveat)

        // A lot cited through the National Archives: its lot cards, and the guarded lot search for S22e.
        let nara = await answer("Source: National Archives, RG 59, S/P Files, Lot 64 D 563, Box 12. Secret.")
        #expect(nara.parsed.kind == "naraCollection" && nara.parsed.fields["lotFile"] != nil)
        #expect(kinds(nara).first == "naraCollection" && kinds(nara).last == "naraCatalog")
        #expect(nara.provenance.last?.catalogQuery?.route == "lotVariants" && nara.provenance.last?.catalogQuery?.manualSearchURL != nil)

        // A post's lot file (an F lot): RG 84's type and its catalogue search.
        let post = await answer("Moscow Embassy Files: Lot 64 F 75")
        #expect(post.parsed.kind == "lotFile" && post.parsed.fields["recordGroup"] == "RG-84")
        #expect(post.provenance.first?.typeValue == "State Dept. Post Records Lot File (RG 84)"
                && post.provenance.first?.recordGroup == "RG 84")
        #expect(post.provenance.last?.catalogQuery?.manualSearchURL != nil)
        // The Department's own lot, and another agency's, by the record group that the note gives.
        let own = await answer("Source: Department of State, S/P Files: Lot 69 D 121, BNSP 1962. Top Secret.")
        #expect(own.provenance.first?.typeValue == "State Dept. Lot File")
        let defense = await answer("Source: Washington National Records Center, RG 330, OSD Files: Lot 63 A 1770, McElroy Letters. Top Secret.")
        #expect(defense.parsed.kind == "lotFile" && defense.provenance.first?.typeValue == "Lot File" && defense.provenance.first?.recordGroup == "RG 330")

        // A presidential library, and a library that the National Archives doesn't run: the Type, and what its row calls it.
        let library = await answer("Source: Johnson Library, National Security File, Country File, Vietnam, Box 12. Secret.")
        #expect(library.provenance.first?.typeValue == "Presidential Library" && library.provenance.first?.libraryLabel == "Library")
        let congress = await answer("Source: Library of Congress, Manuscript Division, Kissinger Papers, Box TS 27. Secret.")
        #expect(congress.parsed.kind == "presidentialLibrary" && congress.provenance.first?.typeValue == "Library or Archive"
                && congress.provenance.first?.libraryLabel == "Repository")

        // Previously published: the grammar's publication and what to look for, or none it recognizes.
        let papers = await answer("Source: Public Papers of the Presidents of the United States: John F. Kennedy, 1961, pp. 1–3.")
        #expect(kinds(papers) == ["previouslyPublished"] && papers.provenance.first?.publication == "publicPapers")
        let un = await answer("U.N. Doc. A/1857")
        #expect(kinds(un) == ["previouslyPublished"] && un.provenance.first?.publication == nil)

        // A note-less document of 1894, with no index: not checked, and where the Department filed a document of the year.
        let noNote = await answer("", dateline: "Managua, February 1, 1894.")
        #expect(noNote.provenance.isEmpty && noNote.noSourceNote?.state == "notChecked")
        #expect(noNote.noSourceNote?.likelyFiling == "Until August 1906, the Department of State filed its diplomatic correspondence by country. Those records are at the National Archives, in Record Group 59.")
        #expect(noNote.noSourceNote?.reason == "noDocumentIdentity")
    }

    /// The pre-1906 section's line above the document's own rolls, the kit's (`SourceExplorerResolution.documentRollsNote`),
    /// over an index the kit builds of three despatches from Paris in a `France.` chapter: d186 prints *August 9, 1846*
    /// under the Office of the Historian's mark (FRUS-Explorer#2071), so its rolls are those of the Office's date, the same
    /// as d187's, printed right, and the answer says the dateline misprints its date; d188 prints a year alone (#1976), so
    /// its rolls are those of the index's date, and it says the dateline prints none; d187 says nothing (PLAN's S35a).
    @Test func theRollsNoteSaysWhichDateTheRollsCover() async throws {
        let resources = try TestResources.value()
        let folder = try TemporaryDirectory()
        let tei = folder.url.appendingPathComponent("tei", isDirectory: true)
        try FileManager.default.createDirectory(at: tei, withIntermediateDirectories: true)
        try Data(Self.parisDespatches.utf8).write(to: tei.appendingPathComponent("frus1864p3.xml"))
        let database = folder.url.appendingPathComponent("frus.db")
        let pipeline = try IndexingPipeline(fts5Store: try FTS5Store(databaseURL: database), databaseURL: database,
                                            volumesDirectory: tei, resources: resources.indexing,
                                            defaults: InMemoryIndexingStampStore())
        try await pipeline.indexVolume("frus1864p3")
        let reader = ReaderService(volumesDirectory: tei, resources: resources)
        func series(_ document: String) async throws -> SourceExplorerAnswer.CountrySeries? {
            let entry = try #require(try await pipeline.document(forDocumentId: document, inVolume: "frus1864p3"))
            let answer = await SourceExplorerRoutes.answer(for: entry, pipeline: pipeline, resources: resources,
                                                           documents: SourceExplorerRoutes.ReaderDocuments(reader: reader))
            #expect(answer.year == 1864, "\(document): \(String(describing: answer.year))")
            return answer.countrySeries
        }
        let misprinted = try #require(try await series("d186"), "d186's rolls")
        let printed = try #require(try await series("d187"), "d187's rolls")
        let undated = try #require(try await series("d188"), "d188's rolls")
        #expect(misprinted.rollsNote == CountrySeriesRollDates.correctedNote)
        #expect(undated.rollsNote == CountrySeriesRollDates.indexedNote)
        #expect(printed.rollsNote == nil)
        let rolls = printed.homes.flatMap(\.rolls)
        #expect(!rolls.isEmpty && misprinted.homes.flatMap(\.rolls) == rolls, "the misprint is looked up as the despatch printed right is")
    }

    /// `frus1864p3`'s d186 and d187 as the kit's resolution tests print them (`ResolutionFixtures.d186XML`), and d188, the
    /// same despatch with a dateline that prints its year alone, dated by the Office three days on.
    static let parisDespatches = """
        <?xml version="1.0"?>
        <TEI xmlns:frus="http://history.state.gov/frus/ns/1.0"><text><body>
        <div type="chapter" xml:id="ch1">
          <head>France.</head>
          <div type="document" xml:id="d186" frus:doc-dateTime-min="1864-08-09T00:00:00-05:00"
               frus:doc-dateTime-max="1864-08-09T23:59:59-05:00">
            <head>Mr. Dayton to Mr. Seward</head>
            <opener><seg rendition="#left">No. 520.]</seg>
              <dateline><placeName>Paris,</placeName> <date ana="#date_apparent-typo-based-on-sibling-dates"
                calendar="gregorian" when="1864-08-09"><hi rend="italic">August</hi> 9, 1846.</date></dateline></opener>
            <p>Sir: I have the honor to report to you the arrival of the American war steamer Iroquois at Brest.</p>
          </div>
          <div type="document" xml:id="d187" frus:doc-dateTime-min="1864-08-09T00:00:00-05:00"
               frus:doc-dateTime-max="1864-08-09T23:59:59-05:00">
            <head>Mr. Dayton to Mr. Seward</head>
            <opener><seg rendition="#left">No. 520.]</seg>
              <dateline><placeName>Paris,</placeName> <date calendar="gregorian"
                when="1864-08-09"><hi rend="italic">August</hi> 9, 1864.</date></dateline></opener>
            <p>Sir: I have the honor to report to you the arrival of the American war steamer Iroquois at Brest.</p>
          </div>
          <div type="document" xml:id="d188" frus:doc-dateTime-min="1864-08-12T00:00:00-05:00"
               frus:doc-dateTime-max="1864-08-12T23:59:59-05:00">
            <head>Mr. Dayton to Mr. Seward</head>
            <opener><seg rendition="#left">No. 521.]</seg>
              <dateline><placeName>Paris,</placeName> 1864.</dateline></opener>
            <p>Sir: I have the honor to report to you the departure of the American war steamer Iroquois from Brest.</p>
          </div>
        </div>
        </body></text></TEI>
        """
}
