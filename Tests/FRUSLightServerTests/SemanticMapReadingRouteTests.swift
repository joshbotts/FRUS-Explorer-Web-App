// The semantic map's reading's routes (PLAN's S28c), over the bundled files and a server with no index: what each
// refuses, in the API's words; a lens's and a mask's answers revalidated by their own bytes; and, with no index served,
// nothing on this server: On This Server colours no point, and a point's card opens nothing. Every answer's agreement
// with the kit over the fixture index is `SemanticMapReadingParityTests`'.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct SemanticMapReadingRouteTests {
    static func status(_ client: any TestClientProtocol, _ uri: String) async throws -> (Int, String) {
        let response = try await client.execute(uri: uri, method: .get)
        let code = (try? JSONDecoder().decode(APIProblem.Body.self, from: Data(buffer: response.body)))?.code ?? ""
        return (Int(response.status.code), code)
    }

    @Test func eachRouteRefusesWhatItCannotRead() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            for (uri, expected, code) in [
                ("/api/v1/semantic/map/reading?lens=era", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/map/lens", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/lens?lens=administration", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/lens?lens=era&lens=cluster", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/scope?subseries=1961-63&volume=frus1961-63v06", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/scope?volume=frus1800", 404, "VOLUME_NOT_FOUND"),
                ("/api/v1/semantic/map/scope?administration=nobody", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/scope?scopeLabel=Mine", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/scope/flags", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/labels?x=0&y=0&halfExtent=30000&width=900", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/labels?x=0&y=0&halfExtent=0&width=900&height=600", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/labels?x=nan&y=0&halfExtent=30000&width=900&height=600", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/labels?x=0&y=0&halfExtent=30000&width=20000&height=600", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/labels?x=0&y=0&halfExtent=30000&width=900&height=600&zoom=2", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/map/pick?x=0&y=0", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/pick?x=0&y=0&tolerance=-1", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/pick?x=1e99&y=0&tolerance=10", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/request?region=-1", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/request?region=1&region=2", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/request?focus=1", 400, "UNKNOWN_PARAMETER"),
                ("/api/v1/semantic/map/regions/twelve", 404, "REGION_NOT_FOUND"),
                ("/api/v1/semantic/map/regions/012", 404, "REGION_NOT_FOUND"),
                ("/api/v1/semantic/map/regions/140", 404, "REGION_NOT_FOUND"),
                ("/api/v1/semantic/map/regions/3?layout=00000000:2026-01-01:1", 409, "LAYOUT_CHANGED"),
                ("/api/v1/semantic/map/regions/3?limit=0", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/regions/3?limit=201", 400, "INVALID_PARAMETER"),
                ("/api/v1/semantic/map/regions/3?offset=15001", 400, "INVALID_PARAMETER"),
            ] {
                let (answered, named) = try await Self.status(client, uri)
                #expect(answered == expected && named == code, "\(uri) answered \(answered) \(named)")
            }
        }
    }

    @Test func withNoIndexServedNothingIsOnThisServer() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            let onServer = try await client.execute(uri: "/api/v1/semantic/map/lens?lens=availability", method: .get)
            #expect(onServer.status == .ok)
            let slots = Array(onServer.body.readableBytesView)
            #expect(slots.count == 314_616 && slots.allSatisfy { $0 == 0 }, "no volume is on this server")
            // A point is picked all the same, the map drawing the whole series, and its card opens nothing.
            let picked = try decode(SemanticMapPickAnswer.self, try await client.execute(
                uri: "/api/v1/semantic/map/pick?x=0&y=0&tolerance=30000", method: .get))
            let point = try #require(picked.point)
            #expect(!point.served && point.title == nil && !point.headline.isEmpty)
            let card = try decode(SemanticMapRegionCard.self, try await client.execute(
                uri: "/api/v1/semantic/map/regions/3?limit=5", method: .get))
            #expect(card.documents.count == 5 && card.documents.allSatisfy { !$0.served && $0.title == nil })
            // Of its 37,899 documents a saved corpus keeps the first 15,000, by volume, and the card names the volume it stops in.
            #expect(card.total == 37_899 && card.kept == 15_000 && card.stopsIn == "FRUS, 1933, vol. III", "\(card.stopsIn ?? "none")")
            let last = try decode(SemanticMapRegionCard.self, try await client.execute(
                uri: "/api/v1/semantic/map/regions/3?limit=5&offset=14999", method: .get))
            #expect(last.documents.map(\.volumeId) == ["frus1933v03"], "the last document kept, \(last.documents.map(\.volumeId))")
            // One of 10,914 is kept whole, and its card names none.
            let whole = try decode(SemanticMapRegionCard.self, try await client.execute(
                uri: "/api/v1/semantic/map/regions/115?limit=1", method: .get))
            #expect(whole.total == 10_914 && whole.kept == 10_914 && whole.stopsIn == nil)
        }
    }

    /// A page the map has no point for is told so with the day the map was made, whose documents are the ones it places.
    @Test func aPageWithNoPointIsToldTheDayTheMapWasMade() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            let answer = try decode(SemanticMapRequestAnswer.self, try await client.execute(
                uri: "/api/v1/semantic/map/request?document=frus1961-63v06/ch1", method: .get))
            let reveal = try #require(answer.reveal)
            #expect(!reveal.revealed && reveal.point == nil)
            #expect(reveal.detail == "The map has a point for each document in the series as of October 15, 2026. "
                    + "Front matter, chapter openings, and other pages that aren’t documents have none.")
            let found = try decode(SemanticMapRequestAnswer.self, try await client.execute(
                uri: "/api/v1/semantic/map/request?document=frus1961-63v06/d1", method: .get))
            #expect(found.reveal?.revealed == true && found.reveal?.detail == nil)
            // The point names its volume by its short citation, as the axis's card and the slice name it.
            #expect(found.reveal?.point?.volumeName == "FRUS, 1961–1963, vol. VI", "\(found.reveal?.point?.volumeName ?? "none")")
            #expect(found.reveal?.day == "1960-11-09" && reveal.day == nil)
        }
        // A map whose stamp is no day says it another way.
        #expect(SemanticMapReading.noPoint(mapMadeOn: "soon").hasPrefix("The map has a point for each document in the series when it was made. "))
    }

    /// Where the series maps' files are refused, a link's document still has its point on the map, with no day for a Timeline
    /// that can't be drawn (S42b).
    @Test func aLinksDocumentHasItsPointWhereTheSeriesMapsAreRefused() async throws {
        let fixture = try await ServerFixture()
        let folder = try SeriesMapsRouteTests.folder(leaving: SeriesMapFiles.datesFile)
        let router = buildRouter(state: fixture.state, resources: fixture.resources, reader: fixture.reader,
                                 vectors: SemanticVectors(resources: folder.url, shards: folder.url))
        try await Application(router: router).test(.router) { client in
            let found = try decode(SemanticMapRequestAnswer.self, try await client.execute(
                uri: "/api/v1/semantic/map/request?document=frus1961-63v06/d1", method: .get))
            #expect(found.reveal?.revealed == true && found.reveal?.point?.documentId == "d1" && found.reveal?.day == nil)
        }
        withExtendedLifetime(folder) {}
    }

    @Test func aLensAndAMaskRevalidateByTheirBytes() async throws {
        let fixture = try await ServerFixture()
        try await fixture.app.test(.router) { client in
            // A lens is the corpus's, the same for everyone, and the browser keeps it; a mask can read a reader's own set, at
            // one address for each of their spaces, and it keeps none (S39a).
            for (uri, kept) in [("/api/v1/semantic/map/lens?lens=era", "private, no-cache"),
                                ("/api/v1/semantic/map/scope/flags?subseries=1961-63", "no-store")] {
                let first = try await client.execute(uri: uri, method: .get)
                let tag = try #require(first.headers[.eTag])
                #expect(first.status == .ok && first.headers[.cacheControl] == kept, "\(uri)")
                let again = try await client.execute(uri: uri, method: .get, headers: [.ifNoneMatch: tag])
                #expect(again.status == .notModified && again.body.readableBytes == 0, "\(uri)")
                let other = try await client.execute(uri: uri, method: .get, headers: [.ifNoneMatch: "\"0\""])
                #expect(other.status == .ok && other.headers[.eTag] == tag)
            }
            // Two lenses, two answers.
            let era = try await client.execute(uri: "/api/v1/semantic/map/lens?lens=era", method: .get)
            let regions = try await client.execute(uri: "/api/v1/semantic/map/lens?lens=cluster", method: .get)
            #expect(era.headers[.eTag] != regions.headers[.eTag])
        }
    }
}
