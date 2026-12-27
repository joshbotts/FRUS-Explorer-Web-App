// A volume's cross-reference graph (PLAN's S42d), which the app draws in `VolumeConnectionGraphView`: the volumes that the
// volume cites and those that cite it, with the count of references each way, by the kit's
// `CrossReferenceStore.volumeEgoGraph(forVolumeId:)` over the served index. The volumes' names are the kit's too, and the
// view's two rules the answer carries, the order its labels are placed in and the lines each is written on, are mirrored
// and held to the app's source by `VolumeConnectionParityTests`. The browser lays the graph out, as the app's view does.
//
// A volume this server hasn't indexed is one whose own references aren't counted, so its graph holds only the volumes that
// cite it: the answer says which are indexed, and the page says what that leaves out.
//
// The names the graphs' pages give a volume and a document are here as well (`GraphNames`).

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird

/// A volume, and the volumes it cites or is cited by.
public struct VolumeConnections: Codable, Equatable, Sendable, ResponseEncodable {
    /// The volume at the graph's centre.
    public var volume: Volume
    /// The volumes linked to it, most references first and then by id: the order the app places their labels in
    /// (`labelPriority`), and the page's table lists them in.
    public var partners: [Partner]

    public struct Volume: Codable, Equatable, Sendable {
        public var volumeId: String
        /// As the reader names one, "FRUS, 1943, vol. I" (`GraphNames.volume`).
        public var name: String
        /// Its label on the canvas, on a line or two.
        public var labelLines: [String]
        /// Its whole title, or nil for a volume the catalogue doesn't list, which no page of this server's opens.
        public var title: String?
        /// Whether this server has indexed it.
        public var indexed: Bool
    }

    public struct Partner: Codable, Equatable, Sendable {
        public var volume: Volume
        /// How many references it makes to the volume at the centre, and how many that volume makes to it (the app's panel's
        /// `referencesTo` and `referencesFrom`).
        public var referencesTo: Int
        public var referencesFrom: Int
    }
}

enum VolumeConnectionRoutes {
    static func add(to router: Router<APIRequestContext>, provider: ServedIndexProvider, resources: ServerResources) {
        router.get("/api/v1/volumes/:volumeId/connections") { request, context -> VolumeConnections in
            try FormQuery(request.uri.query).refuseUnknown([])
            let volumeId = try context.parameters.require("volumeId")
            guard resources.volume(volumeId) != nil else { throw APIProblem.volumeNotFound(volumeId) }
            let served = try await provider.served()
            let graph = try await served.crossReferences.volumeEgoGraph(forVolumeId: volumeId)
            let connections = connections(graph, indexed: served.indexedVolumeIds, resources: resources)
            withExtendedLifetime(served) {}
            return connections
        }
    }

    /// The kit's graph as the page draws it, each volume named.
    static func connections(_ graph: VolumeEgoGraph, indexed: Set<String>, resources: ServerResources) -> VolumeConnections {
        func volume(_ volumeId: String) -> VolumeConnections.Volume {
            let name = GraphNames.volume(volumeId, resources: resources)
            return .init(volumeId: volumeId, name: name, labelLines: labelLines(for: name),
                         title: resources.volume(volumeId)?.displayTitle, indexed: indexed.contains(volumeId))
        }
        let inbound = Dictionary(graph.inboundEdges.map { ($0.sourceVolumeId, $0.count) }, uniquingKeysWith: +)
        let outbound = Dictionary(graph.outboundEdges.map { ($0.targetVolumeId, $0.count) }, uniquingKeysWith: +)
        let ranked = graph.partnerVolumeIds.sorted { a, b in
            let ra = inbound[a, default: 0] + outbound[a, default: 0], rb = inbound[b, default: 0] + outbound[b, default: 0]
            return ra != rb ? ra > rb : a < b
        }
        return VolumeConnections(
            volume: volume(graph.centralVolumeId),
            partners: ranked.map {
                .init(volume: volume($0), referencesTo: inbound[$0, default: 0], referencesFrom: outbound[$0, default: 0])
            })
    }

    /// The most characters a line of a label may have (`labelLimit`).
    static let labelLimit = 34

    /// A volume's label on the canvas (`labelLines(for:)`): its name without its "FRUS", "1943, vol. I", in two lines where it
    /// is longer than `labelLimit`, after a comma where both then fit.
    static func labelLines(for name: String) -> [String] {
        let series = "FRUS, "
        let label = name.hasPrefix(series) ? String(name.dropFirst(series.count)) : name
        guard label.count > labelLimit else { return [label] }
        let breaks = label.indices.filter { label[$0] == " " }.map {
            (first: String(label[..<$0]), second: String(label[label.index(after: $0)...]))
        }
        func longer(_ lines: (first: String, second: String)) -> Int { max(lines.first.count, lines.second.count) }
        let afterCommas = breaks.filter { $0.first.hasSuffix(",") && longer($0) <= labelLimit }
        guard let lines = (afterCommas.isEmpty ? breaks : afterCommas).min(by: { longer($0) < longer($1) }) else {
            return [GraphNodeLabels.shortLabel(label, limit: labelLimit)]
        }
        return [lines.first, lines.second].map { GraphNodeLabels.shortLabel($0, limit: labelLimit) }
    }
}

/// What the graphs' pages call a volume and a document.
enum GraphNames {
    /// A volume as the reader names one, "FRUS, 1969–1976, vol. I" (`ReaderCopy.volumeName(_:entry:)`). Volumes are cited
    /// before they are published, and the catalogue doesn't list those: the app then gives the name of the volume's file, and
    /// this server the short form the kit reads out of it, "1977-80 v5" (`VolumeLabels`).
    static func volume(_ volumeId: String, resources: ServerResources) -> String {
        if let entry = resources.volume(volumeId) { return ReaderCopy.volumeName(volumeId, entry: entry) }
        guard volumeId.hasPrefix("frus") else { return volumeId }
        let years = volumeId.dropFirst(4).prefix { $0.isNumber || $0 == "-" }
        let tag = VolumeLabels.distilledVolumeLabelParts(volumeId: volumeId, subseries: String(years), title: "").tag
        return tag.isEmpty ? volumeId : tag
    }

    /// A document as the title of its graph's page names it, "1961-63 v5 · Doc 10", by the rule the app titles a document's
    /// window by (`MacDocumentTitle.windowTitle(for:volume:)`), over the number the index stores for it, where it holds one.
    static func document(volumeId: String, documentId: String, number stored: String?, resources: ServerResources) -> String {
        guard let entry = resources.volume(volumeId) else { return documentId }
        let tag = VolumeLabels.distilledVolumeLabelParts(volumeId: volumeId, subseries: entry.subseries, title: entry.displayTitle).tag
        guard !tag.isEmpty else { return documentId }
        guard let number = documentNumber(stored: stored, documentId: documentId) else { return "\(tag) · \(documentId)" }
        if CitableDocumentNumber.isUnnumbered(printed: number) {
            return "\(tag) · \(CitableDocumentNumber.unnumberedLabel(documentId: documentId))"
        }
        return "\(tag) · Doc \(number)"
    }

    /// The number that title names (`principalNumber(stored:documentId:)`): the stored one, else the one its id spells, and
    /// none for a chapter, whose stored number is its heading's.
    private static func documentNumber(stored: String?, documentId: String) -> String? {
        guard !(documentId.hasPrefix("ch") && documentId.dropFirst(2).first?.isNumber == true) else { return nil }
        if let stored, !stored.isEmpty { return stored }
        return CitableDocumentNumber.fromDocumentId(documentId)
    }
}
