// A volume's connections through the router (PLAN's S42d), over the synthetic export with references between volumes written
// into it: each volume linked to it with its count each way, most first; what is said of one this server hasn't indexed and
// of one no catalogue lists; the graph of a volume that isn't indexed, which has only what cites it; and what is refused. The
// fixture volumes' graphs are held to the kit's in `VolumeConnectionParityTests`.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct VolumeConnectionRouteTests {
    static let volume = UserHalfSearchTests.volume
    static let nicaragua = "frus1894Nicaragua"

    /// Kennedy-Khrushchev Exchanges cited twice by Nicaragua, the export's other volume, which it cites three times; citing
    /// a volume of the Paris Peace Conference four times, vol. V once, a microfiche supplement no catalogue lists once and a
    /// volume of someone's own once; and citing itself, which links it to no other.
    static let references = """
        INSERT INTO cross_references (source_volume_id, source_document_id, target_volume_id, target_document_id) VALUES
            ('frus1894Nicaragua', 'd1', 'frus1961-63v06', 'd1'), ('frus1894Nicaragua', 'd1', 'frus1961-63v06', 'd2'),
            ('frus1961-63v06', 'd1', 'frus1894Nicaragua', 'd1'), ('frus1961-63v06', 'd1', 'frus1894Nicaragua', 'd2'),
            ('frus1961-63v06', 'd2', 'frus1894Nicaragua', 'd1'),
            ('frus1961-63v06', 'd1', 'frus1919Parisv08', 'd1'), ('frus1961-63v06', 'd1', 'frus1919Parisv08', 'd2'),
            ('frus1961-63v06', 'd2', 'frus1919Parisv08', 'd3'), ('frus1961-63v06', 'd2', 'frus1919Parisv08', 'd4'),
            ('frus1961-63v06', 'd1', 'frus1961-63v05', 'd10'), ('frus1961-63v06', 'd1', 'frus1961-63v13-15mSupp', 'd3'),
            ('frus1961-63v06', 'd1', 'mine', 'd1'), ('frus1961-63v06', 'd1', 'frus1961-63v06', 'd2');
        """

    static func connections(_ client: any TestClientProtocol, _ volumeId: String) async throws -> VolumeConnections {
        try decode(VolumeConnections.self, try await client.execute(uri: "/api/v1/volumes/\(volumeId)/connections", method: .get))
    }

    @Test func eachVolumeIsNamedAndCountedEachWay() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.references)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let graph = try await Self.connections(client, Self.volume)
            #expect(graph.volume.name == "FRUS, 1961–1963, vol. VI" && graph.volume.labelLines == ["1961–1963, vol. VI"] && graph.volume.indexed)
            #expect(graph.volume.title?.hasSuffix("Kennedy-Khrushchev Exchanges") == true, "\(graph.volume)")
            // Most references first, whichever way they go, and then by id.
            #expect(graph.partners.map { [$0.volume.volumeId, "\($0.referencesTo)", "\($0.referencesFrom)"] } == [
                [Self.nicaragua, "2", "3"], ["frus1919Parisv08", "0", "4"], ["frus1961-63v05", "0", "1"],
                ["frus1961-63v13-15mSupp", "0", "1"], ["mine", "0", "1"],
            ])
            let volumes = Dictionary(uniqueKeysWithValues: graph.partners.map { ($0.volume.volumeId, $0.volume) })
            // Which this server has indexed, the export's two alone.
            #expect(volumes.filter(\.value.indexed).keys.sorted() == [Self.nicaragua])
            // The names, and a label on two lines where one is too long.
            #expect(volumes["frus1961-63v05"]?.name == "FRUS, 1961–1963, vol. V")
            #expect(volumes["frus1919Parisv08"]?.labelLines == ["The Paris Peace Conference,", "1919, vol. VIII"])
            // No catalogue lists these two: the first goes by the kit's short form of its id, as no file's name is shown, and
            // neither has a title, which is what the page knows it by.
            #expect(volumes["frus1961-63v13-15mSupp"]?.name == "1961-63 v13–15 fiche" && volumes["mine"]?.name == "mine")
            #expect(volumes.filter { $0.value.title == nil }.keys.sorted() == ["frus1961-63v13-15mSupp", "mine"])

            // From the other side the same references are counted the other way about.
            let other = try await Self.connections(client, Self.nicaragua)
            #expect(other.partners.map(\.volume.volumeId) == [Self.volume])
            #expect(other.partners.first?.referencesTo == 3 && other.partners.first?.referencesFrom == 2)
        }
    }

    @Test func aVolumeNotIndexedHasTheVolumesThatCiteItAlone() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.references)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let paris = try await Self.connections(client, "frus1919Parisv08")
            #expect(!paris.volume.indexed && paris.partners.map(\.volume.volumeId) == [Self.volume])
            #expect(paris.partners.first?.referencesTo == 4 && paris.partners.first?.referencesFrom == 0)
            // One that no indexed volume cites is answered too, with no partner.
            let alone = try await Self.connections(client, "frus1861")
            #expect(!alone.volume.indexed && alone.volume.title != nil && alone.partners.isEmpty)
        }
    }

    @Test func theRequestsRefused() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: Self.references)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            // One that no catalogue lists has no graph of its own, though an indexed volume cites it.
            for volumeId in ["frus1961-63v13-15mSupp", "mine", "frus1800nowhere"] {
                let response = try await client.execute(uri: "/api/v1/volumes/\(volumeId)/connections", method: .get)
                #expect(response.status == .notFound && problemCode(response) == "VOLUME_NOT_FOUND", "\(volumeId)")
            }
            #expect(problemCode(try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/connections?degree=2", method: .get))
                    == "UNKNOWN_PARAMETER")
        }
        let waiting = try await UserDataFixture()
        defer { withExtendedLifetime(waiting) {} }
        try await waiting.app.test(.router) { client in
            let response = try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/connections", method: .get)
            #expect(response.status == .serviceUnavailable && problemCode(response) == "INDEX_NOT_READY")
        }
    }
}
