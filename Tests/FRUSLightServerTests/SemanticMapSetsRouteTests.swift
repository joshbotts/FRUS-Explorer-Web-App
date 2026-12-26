// The map's own sets' routes (PLAN's S34b; L77, L80 and L81, FRUS-Explorer#2123, #2128 and #2129), over the synthetic
// export: the reader's sets the scope menu lists, each kind named and ordered as the app's menu names and orders it;
// each kind scoping the map, with the kit's line in a server's words; a record that has gone, another reader's, and any
// for a request that acts for no one, reading as gone; what a set's address refuses; a link's request, which names a set
// and reads it not; a set's frame and its markers; and the exports and the tools under a set. Every answer's agreement
// with the kit over the fixture index is `SemanticMapSetsParityTests`'.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import NIOCore
import SemanticVectorsKit
import Testing

@testable import FRUSLightAPI

@Suite struct SemanticMapSetsRouteTests {
    /// A set's parameters: its record, and the name the address carries.
    static func record(_ kind: String, _ id: String, _ label: String? = nil) -> String {
        "scopeRecord=\(kind):\(id)" + (label.map { "&scopeLabel=\($0.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!)" } ?? "")
    }

    static func scope(_ client: any TestClientProtocol, _ query: String, user: String? = nil) async throws -> SemanticMapScopeAnswer {
        let response = try await Browser(client: client, user: user).get("/api/v1/semantic/map/scope?\(query)")
        #expect(response.status == .ok, "\(query) answered \(response.status.code): \(String(buffer: response.body))")
        return try decode(SemanticMapScopeAnswer.self, response)
    }

    static func sets(_ client: any TestClientProtocol, user: String? = nil) async throws -> SemanticMapSetsAnswer {
        try decode(SemanticMapSetsAnswer.self, try await Browser(client: client, user: user).get("/api/v1/semantic/map/sets"))
    }

    static func frame(_ client: any TestClientProtocol, _ query: String) async throws -> SemanticMapFrameAnswer.Camera? {
        let response = try await client.execute(uri: "/api/v1/semantic/map/frame\(query.isEmpty ? "" : "?\(query)")", method: .get)
        #expect(response.status == .ok, "the frame at '\(query)' answered \(response.status.code): \(String(buffer: response.body))")
        return try decode(SemanticMapFrameAnswer.self, response).camera
    }

    /// A document's point, as a link's request reveals it.
    static func point(_ client: any TestClientProtocol, _ key: String) async throws -> SemanticMapPoint {
        let answer = try decode(SemanticMapRequestAnswer.self, try await client.execute(
            uri: "/api/v1/semantic/map/request?document=\(key)", method: .get))
        return try #require(answer.reveal?.point, "\(key) has a point")
    }

    static func savedSearch(_ owner: Browser, _ name: String, _ search: String) async throws -> String {
        try decode(SavedSearch.self, try await owner.send(.post, "/api/v1/me/saved-searches", #"{"name": "\#(name)", "search": "\#(search)"}"#)).id
    }

    /// Each kind's own sentence for a record that has gone, the kit's.
    static let gone = [
        ("tag", "This tag has been deleted, here or on another device, so nothing is in scope."),
        ("collection", "This collection has been deleted, here or on another device, so nothing is in scope."),
        ("workingCorpus", "This working corpus has been deleted, here or on another device, so nothing is in scope."),
        ("savedSearch", "This saved search has been deleted, here or on another device, so nothing is in scope."),
    ]

    @Test func theMenuListsTheReadersSetsAsTheAppsMenuDoes() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let kennedy = WorkingCorpusExport(id: UUID(), name: "Kennedy", documentKeys: ["frus1961-63v06/d1"], capturedAt: UserDataFixture.now)
        let canal = WorkingCorpusExport(id: UUID(), name: "canal", documentKeys: ["frus1894Nicaragua/d1"], capturedAt: UserDataFixture.now)
        for corpus in [kennedy, canal] { try fixture.store.addSearchSet(.workingCorpora, MacImport.corpus(corpus).values, for: "owner") }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let zebra = try await WordCloudRouteTests.tag(owner, "Zebra", on: [("frus1961-63v06", "d1")])
            let alpha = try await WordCloudRouteTests.tag(owner, "alpha", on: [])
            _ = try await WordCloudRouteTests.collection(owner, "Treaty talks", of: [("frus1961-63v06", "d1")])
            _ = try await WordCloudRouteTests.collection(owner, "Berlin", of: [])
            let search = try await Self.savedSearch(owner, "Treaties", "keywords=treaties")
            let sets = try await Self.sets(client)
            // Each list by the name it prints, whatever its case, as the app's queries sort them; a saved search alone.
            #expect(sets.tags.map(\.name) == ["alpha", "Zebra"] && sets.tags.map { $0.id.lowercased() } == [alpha, zebra].map { $0.lowercased() })
            #expect(sets.collections.map(\.name) == ["Berlin", "Treaty talks"])
            #expect(sets.workingCorpora.map(\.name) == ["canal", "Kennedy"])
            #expect(sets.workingCorpora.map(\.id) == [canal.id.uuidString, kennedy.id.uuidString])
            #expect(sets.savedSearches.map(\.name) == ["Treaties"] && sets.savedSearches.map { $0.id.lowercased() } == [search.lowercased()])
            for item in sets.tags + sets.collections + sets.workingCorpora + sets.savedSearches {
                #expect(UUID(uuidString: item.id) != nil, "\(item.name) is named by its record's UUID")
            }
            let refused = try await client.execute(uri: "/api/v1/semantic/map/sets?kind=tag", method: .get)
            #expect(refused.status == .badRequest && problemCode(refused) == "UNKNOWN_PARAMETER")
        }
        // A server that keeps no user data lists none.
        let off = try await UserDataFixture(userData: false, indexed: true)
        defer { withExtendedLifetime(off) {} }
        try await off.app.test(.router) { client in
            let sets = try await Self.sets(client)
            #expect(sets == SemanticMapSetsAnswer.empty)
        }
    }

    @Test func eachKindScopesTheMapToItsDocumentsWithTheKitsLine() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        // A chapter opener has no point on the map, and a volume the index does not hold still has its documents' points.
        let corpus = WorkingCorpusExport(id: UUID(), name: "Kennedy and the canal",
                                         documentKeys: ["frus1961-63v06/d2", "frus1969-76v01/d5", "frus1894Nicaragua/d1", "frus1961-63v06/ch1"],
                                         capturedAt: UserDataFixture.now)
        try fixture.store.addSearchSet(.workingCorpora, MacImport.corpus(corpus).values, for: "owner")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let tag = try await WordCloudRouteTests.tag(owner, "Canal", on: [("frus1894Nicaragua", "d1")])
            let collection = try await WordCloudRouteTests.collection(owner, "Treaty talks", of: [("frus1961-63v06", "d1"), ("frus1961-63v06", "d2")])
            let search = try await Self.savedSearch(owner, "Treaties", "keywords=treaties")
            // The saved search's documents, as the reader's search finds them over the volumes served.
            let found = try decode(SearchResultList.self, try await owner.get("/api/v1/search?keywords=treaties&limit=50"))
            let searched = Set(found.items.map(\.volumeId))
            #expect(found.items.count == 2)
            let cases: [(record: String, label: String, documents: Int, volumes: Int, summary: String)] = [
                ("tag:\(tag)", "Canal", 1, 1, "In scope: the tag’s 1 document on the map, in 1 volume."),
                ("collection:\(collection)", "Treaty talks", 2, 1, "In scope: the collection’s 2 documents on the map, in 1 volume."),
                ("workingCorpus:\(corpus.id.uuidString)", "Kennedy and the canal", 3, 3,
                 "In scope: the working corpus’s 3 documents on the map, in 3 volumes. One of its documents has no point on the map."),
                ("savedSearch:\(search)", "Treaties", 2, searched.count,
                 "In scope: the saved search’s 2 documents on the map, in \(CountCopy.volumes(searched.count)). The search ran over the 2 volumes indexed on this server."),
            ]
            for each in cases {
                let answer = try await Self.scope(client, "scopeRecord=\(each.record)")
                let kind = each.record.prefix { $0 != ":" }
                #expect(answer.scopeRecord == "\(kind):\(each.record.dropFirst(kind.count + 1).uppercased())", "\(each.record)")
                #expect(answer.label == each.label && answer.volumeIds == nil, "\(each.record): \(answer.label ?? "")")
                #expect(answer.documentCount == each.documents && answer.volumeCount == each.volumes, "\(each.record)")
                #expect(answer.summary == each.summary, "\(each.record): \(answer.summary ?? "")")
                #expect(answer.markers?.count == each.documents, "a small scope's documents are each ringed")
                // The list holds every region with a document of the set, however few, and a document between regions is in
                // scope and in no region's count. The map names a region under a scope only with the kit's five of its
                // documents in it, so a set this small names none.
                #expect(answer.regions.allSatisfy { $0.documentCount > 0 } && answer.regions.reduce(0) { $0 + $1.documentCount } == answer.inRegions)
                #expect(answer.regionCounts == Dictionary(uniqueKeysWithValues: answer.regions.map { ("\($0.id)", $0.documentCount) }))
                #expect(answer.inRegions + answer.betweenRegions == each.documents, "\(each.record): \(answer.inRegions) and \(answer.betweenRegions)")
                let named = try decode(SemanticMapLabelsAnswer.self, try await owner.get(
                    "/api/v1/semantic/map/labels?x=0&y=0&halfExtent=30000&width=900&height=600&scopeRecord=\(each.record)"))
                #expect(each.documents < SemanticMapLabelLayout.minimumLabelledInScope && named.labels.isEmpty, "\(each.record): \(named.labels.map(\.text))")
                let flags = Array(try await owner.get("/api/v1/semantic/map/scope/flags?scopeRecord=\(each.record)").body.readableBytesView)
                #expect(flags.count == 314_616 && flags.filter { $0 == 0 }.count == each.documents, "\(each.record)'s mask")
                // The name an address carried gives way to the record's own.
                #expect(try await Self.scope(client, "scopeRecord=\(each.record)&scopeLabel=Old").label == each.label)
            }
            // The record's id is read in either case.
            #expect(try await Self.scope(client, "scopeRecord=tag:\(tag.lowercased())").documentCount == 1)
            #expect(try await Self.scope(client, "scopeRecord=tag:\(tag.uppercased())").documentCount == 1)
            // A tag put on one more document scopes it at once: a set is read whenever it is asked for.
            _ = try await owner.send(.put, "/api/v1/me/volumes/frus1961-63v06/documents/d2/tags", #"{"tagIds": ["\#(tag)"]}"#)
            #expect(try await Self.scope(client, "scopeRecord=tag:\(tag)").documentCount == 2)
        }
        // A saved search where no index is served could not run, in a server's words.
        let unserved = try await UserDataFixture()
        defer { withExtendedLifetime(unserved) {} }
        try await unserved.app.test(.router) { client in
            let search = try await Self.savedSearch(Browser(client: client), "Treaties", "keywords=treaties")
            let answer = try await Self.scope(client, "scopeRecord=savedSearch:\(search)")
            #expect(answer.summary == "The saved search could not run on this server, so nothing is in scope." && answer.documentCount == 0)
        }
    }

    @Test func aRecordThatHasGoneReadsAsGoneAsTheKitSaysIt() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let tag = try await WordCloudRouteTests.tag(owner, "Canal", on: [("frus1894Nicaragua", "d1")])
            #expect(try await Self.scope(client, Self.record("tag", tag, "Canal")).documentCount == 1)
            #expect(try await owner.send(.delete, "/api/v1/me/tags/\(tag)").status == .noContent)
            let gone = try await Self.scope(client, Self.record("tag", tag, "Canal"))
            #expect(gone.label == "Canal" && gone.documentCount == 0 && gone.volumeCount == 0 && gone.regions.isEmpty)
            #expect(gone.inRegions == 0 && gone.betweenRegions == 0)
            #expect(gone.summary == Self.gone[0].1 && gone.markers == [] && gone.scopeRecord == "tag:\(tag.uppercased())")
            // Nothing is in scope, and the map is never the whole series: every point is ghosted.
            let flags = Array(try await owner.get("/api/v1/semantic/map/scope/flags?\(Self.record("tag", tag))").body.readableBytesView)
            #expect(flags.count == 314_616 && flags.allSatisfy { $0 == 1 })
            // With no name carried, the kind's own, as the app names a set whose request carried none.
            #expect(try await Self.scope(client, Self.record("tag", tag)).label == "Tag")
            // A record never made, of each kind: its own sentence.
            for (kind, sentence) in Self.gone {
                let answer = try await Self.scope(client, Self.record(kind, UUID().uuidString))
                #expect(answer.summary == sentence && answer.documentCount == 0, "\(kind): \(answer.summary ?? "")")
            }
            #expect(try await Self.scope(client, Self.record("workingCorpus", UUID().uuidString)).label == "Working Corpus")
            // A collection that follows a saved search is the search's results, until the search is deleted.
            let search = try await Self.savedSearch(owner, "Treaties", "keywords=treaties")
            let smart = try await WordCloudRouteTests.collection(owner, "Smart", of: [])
            _ = try await owner.send(.patch, "/api/v1/me/collections/\(smart)", #"{"savedSearchId": "\#(search)"}"#)
            let following = try await Self.scope(client, Self.record("collection", smart))
            #expect(following.documentCount == 2 && following.summary?.hasPrefix("In scope: the collection’s 2 documents on the map") == true)
            #expect(following.summary?.hasSuffix("The search ran over the 2 volumes indexed on this server.") == true)
            #expect(try await owner.send(.delete, "/api/v1/me/saved-searches/\(search)").status == .noContent)
            let orphaned = try await Self.scope(client, Self.record("collection", smart))
            #expect(orphaned.summary == "The saved search this collection follows has been deleted, so nothing is in scope.")
            #expect(orphaned.documentCount == 0 && orphaned.label == "Smart")
        }
    }

    @Test func anotherReadersRecordAndNoReadersAreGone() async throws {
        let fixture = try await UserDataFixture(indexed: true, auth: .header, trustedProxies: SignInTests.loopback)
        defer { withExtendedLifetime(fixture) {} }
        // Live, so that each request comes from the proxy's address.
        try await fixture.app.test(.live) { client in
            let alice = Browser(client: client, user: "alice")
            _ = try await Browser(client: client, user: "bob").me()
            let hers = try await WordCloudRouteTests.tag(alice, "Hers", on: [("frus1961-63v06", "d1")])
            #expect(try await Self.scope(client, Self.record("tag", hers), user: "alice").documentCount == 1)
            let his = try await Self.scope(client, Self.record("tag", hers, "Hers"), user: "bob")
            #expect(his.documentCount == 0 && his.summary == Self.gone[0].1)
            #expect(try await Self.sets(client, user: "alice").tags.map(\.name) == ["Hers"])
            #expect(try await Self.sets(client, user: "bob").tags.isEmpty)
        }
        let off = try await UserDataFixture(userData: false, indexed: true)
        defer { withExtendedLifetime(off) {} }
        try await off.app.test(.router) { client in
            let answer = try await Self.scope(client, Self.record("collection", UUID().uuidString, "Mine"))
            #expect(answer.summary == Self.gone[1].1 && answer.documentCount == 0 && answer.label == "Mine")
        }
    }

    @Test func aSetsAddressRefusesWhatItCannotRead() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let id = UUID().uuidString
        try await fixture.app.test(.router) { client in
            for path in ["scope", "scope/flags", "frame", "export", "labels", "request"] {
                for (query, code) in [
                    ("scopeRecord=tag:berlin", "INVALID_PARAMETER"),
                    ("scopeRecord=tag:", "INVALID_PARAMETER"),
                    ("scopeRecord=term:\(id)", "INVALID_PARAMETER"),
                    ("scopeRecord=Tag:\(id)", "INVALID_PARAMETER"),
                    ("scopeRecord=\(id)", "INVALID_PARAMETER"),
                    // A set is a scope of its own, never named beside the bar's or a presidency's.
                    ("scopeRecord=tag:\(id)&volume=frus1961-63v06", "INVALID_PARAMETER"),
                    ("scopeRecord=tag:\(id)&volumes=frus1961-63v06", "INVALID_PARAMETER"),
                    ("scopeRecord=tag:\(id)&subseries=1961-63", "INVALID_PARAMETER"),
                    ("scopeRecord=tag:\(id)&administration=nixon", "INVALID_PARAMETER"),
                ] {
                    let more = path == "labels" ? "&x=0&y=0&halfExtent=30000&width=900&height=600" : ""
                    let (status, named) = try await SemanticMapReadingRouteTests.status(client, "/api/v1/semantic/map/\(path)?\(query)\(more)")
                    #expect(status == 400 && named == code, "\(path)?\(query) answered \(status) \(named)")
                }
            }
            // A name alone is still no scope.
            let (status, named) = try await SemanticMapReadingRouteTests.status(client, "/api/v1/semantic/map/scope?scopeLabel=Mine")
            #expect(status == 400 && named == "INVALID_PARAMETER")
        }
    }

    /// A link's request names a set by the name its address carried and reveals what it names without reading the set,
    /// since a reveal and a focus never read the scope; the scope's own path names the set as it is named now.
    @Test func aLinksRequestNamesASetByItsAddressWithoutReadingIt() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let tag = try await WordCloudRouteTests.tag(owner, "Berlin", on: [("frus1961-63v06", "d1")])
            for (record, label) in [(Self.record("tag", tag, "Old name"), "Old name"), (Self.record("tag", UUID().uuidString), nil)] {
                let response = try await owner.get("/api/v1/semantic/map/request?\(record)&document=frus1961-63v06/d2")
                #expect(response.status == .ok, "\(record) answered \(response.status.code): \(String(buffer: response.body))")
                let answer = try decode(SemanticMapRequestAnswer.self, response)
                #expect(answer.scopeLabel == label, "\(record)")
                #expect(answer.reveal?.revealed == true && answer.reveal?.point != nil, "\(record)")
            }
            #expect(try await Self.scope(client, Self.record("tag", tag, "Old name")).label == "Berlin")
        }
    }

    @Test func aSetIsFramedAsTheKitFramesItAndItsDocumentsRinged() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            // A document's tags are put whole, so the two tags share none.
            let one = try await WordCloudRouteTests.tag(owner, "One", on: [("frus1961-63v06", "d2")])
            let two = try await WordCloudRouteTests.tag(owner, "Two", on: [("frus1961-63v06", "d1"), ("frus1894Nicaragua", "d1")])
            let only = try await Self.point(client, "frus1961-63v06/d2")
            let first = try await Self.point(client, "frus1894Nicaragua/d1")
            let second = try await Self.point(client, "frus1961-63v06/d1")
            // One document is framed as a reveal frames it.
            let single = try #require(try await Self.frame(client, Self.record("tag", one)))
            #expect(single == .init(x: Double(only.x), y: Double(only.y), halfExtent: Double(SemanticMapFraming.closestHalfExtent)))
            // Two far apart: both in view, no closer than a reveal and no wider than the whole map.
            let regions = try decode(SemanticMapRegions.self, try await client.execute(uri: "/api/v1/semantic/map/regions", method: .get))
            let pair = try #require(try await Self.frame(client, Self.record("tag", two)))
            #expect(pair.halfExtent >= Double(SemanticMapFraming.closestHalfExtent) && pair.halfExtent <= Double(regions.gridExtent))
            for point in [first, second] {
                #expect(abs(Double(point.x) - pair.x) <= pair.halfExtent && abs(Double(point.y) - pair.y) <= pair.halfExtent, "\(point.documentId) in view")
            }
            // On a slice, framed in the slice's own plane.
            let sliced = try #require(try await Self.frame(client, "\(Self.record("tag", two))&from=frus1961-63v06&to=frus1969-76ve09p1"))
            #expect(sliced.halfExtent <= Double(SemanticAxis.sliceExtent) && sliced != pair)
            // No scope, and a set with nothing on the map, leave the camera where it is.
            #expect(try await Self.frame(client, "") == nil)
            #expect(try await Self.frame(client, Self.record("tag", UUID().uuidString)) == nil)
            // Its documents ringed, by their rows; none for a scope too large to ring, and none asked of the whole map.
            #expect(try await Self.scope(client, Self.record("tag", two)).markers == [first.row, second.row].sorted())
            #expect(try await Self.scope(client, "volume=frus1919Parisv13").markers?.count == 2, "a small volume's documents too")
            #expect(try await Self.scope(client, "volume=frus1961-63v05").markers == [])
            #expect(try await Self.scope(client, "").markers == nil)
        }
    }

    @Test func theExportsAndTheToolsUnderASetSayTheSet() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let tag = try await WordCloudRouteTests.tag(owner, "Canal", on: [("frus1894Nicaragua", "d1")])
            let point = try await Self.point(client, "frus1894Nicaragua/d1")
            let line = "In scope: the tag’s 1 document on the map, in 1 volume."
            // The CSV's statement ends with what its table counts and the set's line, where a scope of volumes gives its count.
            let csv = String(buffer: try await owner.get("/api/v1/semantic/map/export?\(Self.record("tag", tag, "Canal"))&lens=cluster&timeZone=UTC").body)
            #expect(csv.contains("This table counts only documents inside the current scope. \(line)"), "\(csv.prefix(2_000))")
            let volume = String(buffer: try await owner.get("/api/v1/semantic/map/export?volume=frus1894Nicaragua&lens=cluster&timeZone=UTC").body)
            #expect(volume.contains("The current scope covers 138 of those documents, and this table counts only documents inside it.")
                    && !volume.contains("In scope:"), "\(volume.prefix(2_000))")
            // A lasso under the set is scoped to it, and its corpus says so.
            let x = point.x, y = point.y
            let around = #"{"polygon":[[\#(x - 50),\#(y - 50)],[\#(x + 50),\#(y - 50)],[\#(x + 50),\#(y + 50)],[\#(x - 50),\#(y + 50)]]}"#
            let caught = try decode(SemanticMapLassoAnswer.self, try await SemanticMapToolsRouteTests.lasso(client, Self.record("tag", tag, "Canal"), around))
            #expect(caught.scoped && caught.capture?.total == 1)
            let saved = try await owner.send(.post, "/api/v1/me/working-corpora/lasso?\(Self.record("tag", tag, "Canal"))",
                                             #"{"polygon":[[\#(x - 50),\#(y - 50)],[\#(x + 50),\#(y - 50)],[\#(x + 50),\#(y + 50)],[\#(x - 50),\#(y + 50)]]}"#)
            #expect(saved.status == .created, "\(String(buffer: saved.body))")
            let corpus = try decode(WorkingCorpus.self, saved)
            #expect(corpus.documentCount == 1)
            // The set as an exported figure names one, by its kind and its name.
            #expect(corpus.sourceDescription == SemanticMapCapture.sourceDescription(scope: .set(.tag, name: "Canal"), locale: SearchItem.locale))
            #expect(corpus.sourceDescription == "Semantic map selection from the documents tagged “Canal”")
            // The saved corpus is a set the menu lists at once.
            #expect(try await Self.sets(client).workingCorpora.contains { $0.id.lowercased() == corpus.id.lowercased() })
        }
    }
}
