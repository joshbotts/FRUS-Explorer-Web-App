// A volume's connections (PLAN's S42d). The graph of each fixture volume through the API, and that of every volume they cite,
// is the kit's, `CrossReferenceStore.volumeEgoGraph(forVolumeId:)`, read here with a host's own store: the volumes, and the
// counts each way. What the server and the browser app mirror of the app's view, its labels, their order, its discs, its
// lines and its layout, and of the kit's placing of labels, are held to the source of each, as are the words, and the title
// a document's graph has, which the app gives its window.

import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSCoreKit
@testable import FRUSLightAPI

@Suite struct VolumeConnectionParityTests {
    typealias Host = CrossReferenceGraphParityTests.Host

    static func app(_ path: String) throws -> String { try ProjectHistoryParityTests.app(path) }
    static func kit(_ path: String) throws -> String { try ProjectHistoryParityTests.kit(path) }
    static func server(_ path: String) throws -> String { try ProjectHistoryParityTests.server(path) }
    static func web(_ path: String) throws -> String { try ProjectHistoryParityTests.web(path) }

    static let view = "CrossReference/VolumeConnectionGraphView.swift"
    static let window = "CrossReference/CrossReferenceGraphWindowView.swift"
    static let mine = "Sources/FRUSLightAPI/VolumeConnections.swift"

    /// The volumes each fixture volume is linked to, with the references to it and from it: none of the three cites another,
    /// and no volume but theirs is indexed, so every one is a volume it cites.
    static let fixtures: [String: [String: [Int]]] = [
        "frus1894Nicaragua": ["frus1889": [0, 1], "frus1888p1": [0, 1]],
        "frus1961-63v06": [
            "frus1961-63v07": [0, 17], "frus1961-63v05": [0, 13], "frus1961-63v15": [0, 9], "frus1961-63v14": [0, 8],
            "frus1961-63v11": [0, 7], "frus1961-63v24": [0, 3], "frus1961-63v16": [0, 2], "frus1961-63v13": [0, 2],
            "frus1961-63v13-15mSupp": [0, 1], "frus1961-63v08": [0, 1], "frus1961-63v04": [0, 1],
        ],
        "frus1969-76ve09p1": [
            "frus1950-55Intel": [0, 4], "frus1945-50Intel": [0, 3], "frus1969-76ve05p2": [0, 2], "frus1964-68v33": [0, 2],
            "frus1961-63v10": [0, 2], "frus1969-76ve06": [0, 1], "frus1969-76v28": [0, 1], "frus1969-76v02": [0, 1],
            "frus1961-63v08": [0, 1],
        ],
    ]

    @Test func theGraphOfEachFixtureVolumeIsTheKits() async throws {
        let host = try await Host.open()
        var kit: [String: VolumeEgoGraph] = [:]
        for volume in ParityFixtures.volumes { kit[volume] = try await host.store.volumeEgoGraph(forVolumeId: volume) }
        // And of each volume those cite, which a reader goes on to: one this server hasn't indexed, with what cites it.
        for volume in Set(kit.values.flatMap(\.partnerVolumeIds)) where host.entries[volume] != nil {
            kit[volume] = try await host.store.volumeEgoGraph(forVolumeId: volume)
        }
        let asked = kit.keys.sorted()
        let read = try await ServedFixture.run { client, _ in
            var read: [String: VolumeConnections] = [:]
            for volume in asked {
                let response = try await client.execute(uri: "/api/v1/volumes/\(volume)/connections", method: .get)
                guard response.status == .ok else {
                    throw APIParityError("\(volume): \(response.status.code) \(String(buffer: response.body))")
                }
                read[volume] = try ServedFixture.decode(VolumeConnections.self, response)
            }
            return read
        }
        for (volume, graph) in kit {
            let api = try #require(read[volume])
            // Each partner's counts as the app's panel has them (`inboundCount(for:)`, `outboundCount(for:)`), and the order
            // its labels are placed in (`labelPriority`).
            let counts = graph.partnerVolumeIds.map { id in
                (id: id, to: graph.inboundEdges.first { $0.sourceVolumeId == id }?.count ?? 0,
                 from: graph.outboundEdges.first { $0.targetVolumeId == id }?.count ?? 0)
            }.sorted { ($1.to + $1.from, $0.id) < ($0.to + $0.from, $1.id) }
            #expect(api.partners.map { "\($0.volume.volumeId) \($0.referencesTo) \($0.referencesFrom)" }
                    == counts.map { "\($0.id) \($0.to) \($0.from)" }, "\(volume)")
            #expect(api.volume.volumeId == volume)
            for each in [api.volume] + api.partners.map(\.volume) {
                // Named and titled as the reader names one, and no volume by its file; and indexed only if a fixture.
                #expect(each.name == host.volumeName(each.volumeId) && !each.name.hasPrefix("frus"), "\(each)")
                #expect(each.title == host.entries[each.volumeId]?.displayTitle && each.indexed == host.downloaded.contains(each.volumeId), "\(each)")
            }
        }
        // The fixtures' own, written out, so that neither side is empty for being the same.
        for (volume, expected) in Self.fixtures {
            let partners = try #require(read[volume]).partners
            #expect(Dictionary(uniqueKeysWithValues: partners.map { ($0.volume.volumeId, [$0.referencesTo, $0.referencesFrom]) }) == expected, "\(volume)")
        }
    }

    /// A label on the canvas, as the app's own tests have it at this pin: the name of each of the catalogue's volumes drawn
    /// whole, on one line or, for 33 of them, on two, and no two alike.
    @Test func eachVolumesLabelIsTheApps() throws {
        let entries = try FixedVolumeCatalogue(contentsOf: ServedFixture.resources.appendingPathComponent("manifest.json")).citableEntries
        var labels: Set<String> = [], onTwo = 0
        for entry in entries {
            let name = ReaderCopy.volumeName(entry.volumeId, entry: entry)
            let lines = VolumeConnectionRoutes.labelLines(for: name)
            #expect(lines.count <= 2 && lines.allSatisfy { $0.count <= VolumeConnectionRoutes.labelLimit }, "\(lines)")
            #expect("FRUS, " + lines.joined(separator: " ") == name, "\(lines) for \(name)")
            labels.insert(lines.joined(separator: " "))
            if lines.count == 2 { onTwo += 1 }
        }
        #expect(entries.count == 553 && labels.count == entries.count && onTwo == 33, "\(entries.count), \(labels.count), \(onTwo)")
        #expect(VolumeConnectionRoutes.labelLines(for: "FRUS, 1943, vol. I") == ["1943, vol. I"])
        #expect(VolumeConnectionRoutes.labelLines(for: "FRUS, The Conference of Berlin (The Potsdam Conference), 1945, vol. II")
                == ["The Conference of Berlin (The", "Potsdam Conference), 1945, vol. II"])
        // A name with nowhere to break is cut and marked.
        let cut = VolumeConnectionRoutes.labelLines(for: String(repeating: "a", count: 60))
        #expect(cut.count == 1 && cut[0].count == VolumeConnectionRoutes.labelLimit && cut[0].hasSuffix("…"), "\(cut)")
    }

    /// Each pair: a line of the app's or the kit's, and the line that mirrors it.
    static func expect(_ pairs: [(source: String, line: String, mirror: String, mirrored: String)]) {
        for pair in pairs {
            #expect(pair.source.contains(NoteViewParityTests.flattened(pair.line)), "the app or the kit holds \(pair.line)")
            #expect(pair.mirror.contains(NoteViewParityTests.flattened(pair.mirrored)), "the web holds \(pair.mirrored)")
        }
    }

    @Test func theServersMirrorsAreTheApps() throws {
        let view = try Self.app(Self.view), server = try Self.server(Self.mine)
        let title = try Self.app("App/MacDocumentTitle.swift")
        Self.expect([
            (view, "let ego = try await store.volumeEgoGraph(forVolumeId: centralVolumeId)",
             server, "let graph = try await served.crossReferences.volumeEgoGraph(forVolumeId: volumeId)"),
            (view, "ReaderCopy.volumeName($0, entry: entry($0))",
             server, "if let entry = resources.volume(volumeId) { return ReaderCopy.volumeName(volumeId, entry: entry) }"),
            // The order the labels are placed in, but for the volume shown, which the browser knows.
            (view, "for edge in inboundEdges { references[edge.sourceVolumeId, default: 0] += edge.count } for edge in outboundEdges { references[edge.targetVolumeId, default: 0] += edge.count }",
             server, "let ra = inbound[a, default: 0] + outbound[a, default: 0], rb = inbound[b, default: 0] + outbound[b, default: 0]"),
            (view, "return ra != rb ? ra > rb : a < b", server, "return ra != rb ? ra > rb : a < b"),
            // A label's lines.
            (view, "static let labelLimit = 34", server, "static let labelLimit = 34"),
            (view, "let label = name.hasPrefix(series) ? String(name.dropFirst(series.count)) : name guard label.count > Self.labelLimit else { return [label] }",
             server, "let label = name.hasPrefix(series) ? String(name.dropFirst(series.count)) : name guard label.count > labelLimit else { return [label] }"),
            (view, "let breaks = label.indices.filter { label[$0] == \" \" }.map { (first: String(label[..<$0]), second: String(label[label.index(after: $0)...])) }",
             server, "let breaks = label.indices.filter { label[$0] == \" \" }.map { (first: String(label[..<$0]), second: String(label[label.index(after: $0)...])) }"),
            (view, "let afterCommas = breaks.filter { $0.first.hasSuffix(\",\") && longer($0) <= Self.labelLimit } guard let lines = (afterCommas.isEmpty ? breaks : afterCommas).min(by: { longer($0) < longer($1) }) else { return [GraphNodeLabels.shortLabel(label, limit: Self.labelLimit)] } return [lines.first, lines.second].map { GraphNodeLabels.shortLabel($0, limit: Self.labelLimit) }",
             server, "let afterCommas = breaks.filter { $0.first.hasSuffix(\",\") && longer($0) <= labelLimit } guard let lines = (afterCommas.isEmpty ? breaks : afterCommas).min(by: { longer($0) < longer($1) }) else { return [GraphNodeLabels.shortLabel(label, limit: labelLimit)] } return [lines.first, lines.second].map { GraphNodeLabels.shortLabel($0, limit: labelLimit) }"),
            // The title a document's graph has, its window's (`windowTitle(for:volume:)`).
            (title, "ChronologyViewModel.distilledVolumeLabelParts(volumeId: $0.volumeId, subseries: $0.subseries, title: $0.displayTitle).tag",
             server, "let tag = VolumeLabels.distilledVolumeLabelParts(volumeId: volumeId, subseries: entry.subseries, title: entry.displayTitle).tag"),
            (title, "guard let volumeTag, !volumeTag.isEmpty else { return documentId }",
             server, "guard let entry = resources.volume(volumeId) else { return documentId }"),
            (title, "documentId.hasPrefix(\"ch\") && documentId.dropFirst(2).first?.isNumber == true",
             server, "guard !(documentId.hasPrefix(\"ch\") && documentId.dropFirst(2).first?.isNumber == true) else { return nil }"),
            (title, "if let stored, !stored.isEmpty { return stored } return CitableDocumentNumber.fromDocumentId(documentId)",
             server, "if let stored, !stored.isEmpty { return stored } return CitableDocumentNumber.fromDocumentId(documentId)"),
            (title, "if CitableDocumentNumber.isUnnumbered(printed: documentNumber) {", server, "if CitableDocumentNumber.isUnnumbered(printed: number) {"),
        ])
        // The app's graph has that title beside its own, of the document at its centre now (FRUS-Explorer#2267).
        NoteViewParityTests.expect(try Self.app("CrossReference/CrossReferenceGraphView.swift"), holds: [
            "return MacDocumentTitle.windowTitle(for: centre, volume: volume(centre.volumeId))", ".navigationSubtitle(centreSubtitle)",
        ], file: "CrossReferenceGraphView.swift")
    }

    /// What the title's rule answers, the app's own tests' cases among them, and what each graph's page calls a volume.
    @Test func aGraphNamesItsDocumentAndItsVolumes() throws {
        let resources = try ServerResources.load(from: ServedFixture.resources)
        func titled(_ volumeId: String, _ documentId: String, _ number: String?) -> String {
            GraphNames.document(volumeId: volumeId, documentId: documentId, number: number, resources: resources)
        }
        #expect(titled("frus1961-63v05", "d10", "10") == "1961-63 v5 · Doc 10" && titled("frus1961-63v05", "d10", nil) == "1961-63 v5 · Doc 10")
        #expect(titled("frus1946v06", "d475", "475") == "1946 v6 · Doc 475")
        #expect(titled("frus1945Berlinv02", "d710a-1", "[Unnumbered document following Document 710 (#1)]").hasSuffix(" · Unnumbered (d710a-1)"))
        #expect(titled("frus1946v06", "persons", nil) == "1946 v6 · persons" && titled("frus1946v06", "terms", "") == "1946 v6 · terms")
        #expect(titled("frus1946v06", "ch3", "III") == "1946 v6 · ch3", "a chapter's number is its heading's")
        #expect(titled("frus1800nowhere", "d475", "475") == "d475")
        // A volume no catalogue lists, by the short form of its id, and one of someone's own by its id.
        #expect(GraphNames.volume("frus1977-80v05", resources: resources) == "1977-80 v5")
        #expect(GraphNames.volume("frus1961-63v13-15mSupp", resources: resources) == "1961-63 v13–15 fiche")
        #expect(GraphNames.volume("mine", resources: resources) == "mine")
    }

    /// What the browser app mirrors of the app's canvas, and of the kit's rule for its labels. The layout is the network of
    /// people's, whose own lines `PersonAndCrossReferenceMirrorParityTests` holds: here, that the volumes' still has the same.
    @Test func theBrowsersMirrorsAreTheAppsAndTheKits() throws {
        let view = try Self.app(Self.view), labels = try Self.kit("FRUSCoreKit/Analytics/GraphNodeLabels.swift"), window = try Self.app(Self.window)
        let layout = try Self.web("analytics/personReferenceRules.ts"), rules = try Self.web("graph/volumeGraphRules.ts")
        let placement = try Self.web("graph/labelPlacement.ts"), canvas = try Self.web("graph/VolumeCanvas.tsx")
        let screen = try Self.web("graph/VolumeGraphScreen.tsx"), picker = try Self.web("graph/GraphPicker.tsx")
        Self.expect([
            // The layout, its first places and its passes.
            (view, "let k_s: CGFloat = 0.008 let L0: CGFloat = 150 let k_r: CGFloat = 6_000 let damping: CGFloat = 0.82 let pad: CGFloat = 48",
             layout, "const kS = 0.008; const restLength = 150; const kR = 6_000; const damping = 0.82; const pad = 48;"),
            (view, "let f = k_s * (d - L0)", layout, "const f = kS * (d - restLength);"),
            (view, "let f = k_r / (d * d)", layout, "const f = kR / (d * d);"),
            (view, "v.dx = (v.dx + f.dx) * damping v.dy = (v.dy + f.dy) * damping p.x = max(pad, min(size.width - pad, p.x + v.dx)) p.y = max(pad, min(size.height - pad, p.y + v.dy))",
             layout, "v.dx = (v.dx + f.dx) * damping; v.dy = (v.dy + f.dy) * damping; p.x = Math.max(pad, Math.min(size.width - pad, p.x + v.dx)); p.y = Math.max(pad, Math.min(size.height - pad, p.y + v.dy));"),
            (view, "let r = min(size.width, size.height) * 0.35", layout, "const r = Math.min(size.width, size.height) * 0.35;"),
            (view, "let angle = 2 * Double.pi * Double(i) / Double(partners.count)", layout, "const angle = (2 * Math.PI * i) / partners.length;"),
            (view, "if reduceMotion || ids.count <= 3 {", layout, "if (reducedMotion || ids.length <= 3)"),
            (view, "positions: initial, size: size, iterations: 300)", layout, "current, size, 300)"),
            (view, "static let layoutSteps = 15", layout, "export const layoutSteps = 15;"),
            (view, "positions: current, size: size, iterations: 20)", layout, "current, size, 20)"),
            (view, "return ids.sorted()", rules, "partners: partners.map((partner) => partner.volume.volumeId).sort()"),
            (view, "let allEdges = inbound + outbound", rules, "const edges = [...inbound, ...outbound];"),
            // The discs and the lines.
            (view, "static let centralRadius: CGFloat = 28", rules, "export const centralRadius = 28;"),
            (view, "if volumeId == centralVolumeId { return Self.centralRadius } return displayedPartnerId == volumeId ? 22 : 18",
             rules, "const partnerRadius = 18; const shownRadius = 22;"),
            (view, "if volumeId == centralVolumeId { return Self.centralRadius }",
             rules, "const radius = (id: string, shown?: string) => (id === centre ? centralRadius : id === shown ? shownRadius : partnerRadius);"),
            (view, "(inboundEdges.map(\\.count) + outboundEdges.map(\\.count)).max() ?? 1", rules, "const maxCount = Math.max(1, ...edges.map((edge) => edge.count));"),
            (view, "weight: CGFloat(edge.count) / maxCount)", rules, "const weight = count / maxCount;"),
            (view, "with: .color(color.opacity(0.2 + weight * 0.5)), lineWidth: 0.5 + weight * 3.5)",
             rules, "return { a, b, width: 0.5 + weight * 3.5, opacity: 0.2 + weight * 0.5, classes };"),
            // The labels: their order, their sizes, and the kit's rule for where one goes and whether it is drawn.
            (view, "return [centralVolumeId] + ranked.filter { $0 == displayedPartnerId } + ranked.filter { $0 != displayedPartnerId }",
             rules, "[...new Set([centre, shown, active, ...partners.map((partner) => partner.volume.volumeId)])]"),
            (view, "? text.font(.system(size: 9, weight: .semibold))", canvas, "const centralLabelSize = 9;"),
            (view, ": text.font(.system(size: 8))", canvas, "const labelSize = 8;"),
            (labels, "public static let spacing: CGFloat = 3", placement, "export const spacing = 3;"),
            (labels, "public static let clearance: CGFloat = 3", placement, "export const clearance = 3;"),
            (labels, "CGRect(x: request.center.x - request.size.width / 2, y: request.center.y + request.radius + spacing,",
             placement, "x: center.x - size.width / 2, y: center.y + radius + spacing,"),
            (labels, "CGRect(x: request.center.x - request.size.width / 2, y: request.center.y - request.radius - spacing - request.size.height,",
             placement, "x: center.x - size.width / 2, y: center.y - radius - spacing - size.height,"),
            (labels, "let rect = moved(labelRect(for: request), inside: canvas)", placement, "index === 0 ? places[0]"),
            (labels, "!kept.contains { crowds(rect, $0) } && !obstacles.contains { crowds(rect, $0) } && !requests.indices.contains { $0 != index && covers(rect, disc: requests[$0]) }",
             placement, "!kept.some((other) => crowds(place, other)) && !requests.some((other, at) => at !== index && covers(place, other))"),
            (labels, "guard let rect = [labelRect(for: request), labelRectAbove(for: request)] .map({ moved($0, inside: canvas) }).first(where: fits)",
             placement, "const places = [labelRect(request), labelRectAbove(request)].map((rect) => moved(rect, canvasWidth));"),
            (labels, "let x = max(canvas.minX, min(rect.minX, canvas.maxX - rect.width))", placement, "x: Math.max(0, Math.min(rect.x, canvasWidth - rect.width)),"),
            (labels, "a.minX < b.maxX + clearance && b.minX < a.maxX + clearance && a.minY < b.maxY + clearance && b.minY < a.maxY + clearance",
             placement, "a.x < b.x + b.width + clearance && b.x < a.x + a.width + clearance && a.y < b.y + b.height + clearance && b.y < a.y + a.height + clearance;"),
            (labels, "let dx = max(rect.minX - node.center.x, 0, node.center.x - rect.maxX) let dy = max(rect.minY - node.center.y, 0, node.center.y - rect.maxY)",
             placement, "const dx = Math.max(rect.x - node.center.x, 0, node.center.x - (rect.x + rect.width)); const dy = Math.max(rect.y - node.center.y, 0, node.center.y - (rect.y + rect.height));"),
            (labels, "return hypot(dx, dy) < node.radius + clearance", placement, "return Math.hypot(dx, dy) < node.radius + clearance;"),
            // What the panel shows, and what a click does on a disc and, with a pointer, beside them. The volume the pointer is on
            // gives way to the one chosen as it leaves the disc; with none chosen the web's stays, to be followed to the panel.
            (view, "var displayedPartnerId: String? { hoveredPartnerId ?? selectedPartnerId }", screen, "const shown = partnerOf(hovered ?? chosen);"),
            (view, "} else if hoveredPartnerId == volumeId { hoveredPartnerId = nil }",
             screen, "const hover = (id: string | undefined) => setHovered((last) => id ?? (chosen === undefined ? last : undefined));"),
            (view, "selectedPartnerId = (selectedPartnerId == volumeId) ? nil : volumeId hoveredPartnerId = nil",
             screen, "const toggle = (id: string) => choose(id === chosen ? undefined : id);"),
            (view, "func clearSelection() { selectedPartnerId = nil hoveredPartnerId = nil }", screen, "const clear = () => choose(undefined);"),
            (view, "GraphEmptyCanvas() #if os(macOS) .onTapGesture { vm.clearSelection() } #endif", screen, "onEmpty={hovers ? clear : undefined}"),
            // What Explore connections and Back walk.
            (view, "history.append(centralVolumeId)", screen, "[...trail, centre.volumeId]"),
            (view, "guard let prev = history.popLast() else { return }", screen, "const previous = trail?.at(-1);"),
            // The page a volume is picked on: those indexed, the newest subseries first, each with its id under its title.
            (window, "Text(vol.displayTitle) .font(.body) .foregroundStyle(.primary) .lineLimit(2) Text(vol.volumeId)",
             picker, "{volume.displayTitle} </Link> <p className=\"meta\">{volume.volumeId}</p>"),
            (window, "allEntries.filter { appState.isVolumeIndexed($0.volumeId) }.sorted { let a = Int(String($0.subseries.prefix(4))) ?? 0 let b = Int(String($1.subseries.prefix(4))) ?? 0 return a > b",
             picker, "const year = (volume: Volume) => Number(volume.subseries.slice(0, 4)) || 0; return volumes.filter((volume) => volume.indexed).sort((a, b) => year(b) - year(a));"),
        ])
        // The two directions' colours are a document's graph's, where the app's view has green for the second and an indigo
        // for both: told apart by each kind of colour blindness, and the same on the two pages.
        for (line, own) in [("color: .blue, weight:", "{ selector: 'edge.inbound', style: { 'line-color': blue } },"),
                            ("color: .green, weight:", "{ selector: 'edge.outbound', style: { 'line-color': orange } },"),
                            ("nodeColor = .indigo", "'background-gradient-stop-colors': `${blue} ${blue} ${orange} ${orange}`,")] {
            #expect(view.contains(line) && canvas.contains(NoteViewParityTests.flattened(own)), "\(line) \(own)")
        }
        // A volume's page in the app offers its graph only where the index holds it, and so does the web's.
        #expect(try Self.app("Browser/VolumeView.swift").contains(".disabled(!isIndexed)"))
        #expect(try Self.web("browse/VolumeScreen.tsx").contains("{data.indexed && ("))
    }

    /// The words, `copy.ts`'s `volumeGraph` block, beside the app's, each where the app's source writes it under its key. The
    /// app's reader has indexed the volumes, and the web's reader has a server that has.
    @Test func theWordsAreTheApps() throws {
        let view = try Self.app(Self.view), window = try Self.app(Self.window)
        let block = try NoteViewParityTests.block("volumeGraph", of: NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let cites = "The volumes this one cites, and the volumes you’ve indexed that cite it."
        let words: [(app: String, key: String, text: String, web: String)] = [
            (view, "volumeGraph.loading", "Loading connections…", "loading: 'Loading connections…',"),
            (view, "volumeGraph.empty.title", "No Cross-Volume References", "empty: 'No Cross-Volume References',"),
            (view, "volumeGraph.empty.detail", "This volume cites no other volume, and no volume you’ve indexed cites it.",
             "emptyDetail: 'This volume cites no other volume, and no volume this server has indexed cites it.',"),
            (view, "volumeGraph.resetView", "Reset View", "resetView: 'Reset View',"),
            (view, "volumeGraph.back", "Back", "back: 'Back',"),
            (view, "volumeGraph.back.help", "Return to the previous volume in the navigation history", "backHelp: 'Return to the previous volume in the navigation history',"),
            (view, "volumeGraph.panel.to.one", "%1$@ reference to %2$@", "referencesTo: (count: number, volume: string) => `${count.toLocaleString('en-US')} ${count === 1 ? 'reference' : 'references'} to ${volume}`,"),
            (view, "volumeGraph.panel.to.many", "%1$@ references to %2$@", "${count === 1 ? 'reference' : 'references'} to ${volume}`,"),
            (view, "volumeGraph.panel.from.one", "%1$@ reference from %2$@", "referencesFrom: (count: number, volume: string) => `${count.toLocaleString('en-US')} ${count === 1 ? 'reference' : 'references'} from ${volume}`,"),
            (view, "volumeGraph.panel.from.many", "%1$@ references from %2$@", "${count === 1 ? 'reference' : 'references'} from ${volume}`,"),
            (view, "volumeGraph.exploreConnections", "Explore connections", "explore: 'Explore connections',"),
            (view, "volumeGraph.exploreConnections.help", "Recenter the graph on this volume to explore its own cross-volume references", "exploreHelp: 'Recenter the graph on this volume to explore its own cross-volume references',"),
            (window, "xref.picker.selectVolume.title", "Select a Volume", "selectVolume: 'Select a Volume',"),
            (window, "xref.picker.noVolumes.title", "No Indexed Volumes", "noVolumes: 'No Indexed Volumes',"),
            (window, "xref.picker.volumeGraph", "Volume Connections", "connections: 'Volume Connections',"),
            (window, "xref.picker.volumeGraph.footer", cites, "connectionsDetail: 'The volumes this one cites, and the volumes this server has indexed that cite it.',"),
            (window, "xref.picker.browseDocuments", "Browse Documents", "documents: 'Browse Documents',"),
            (window, "xref.picker.browseDocuments.footer", "Choose a document to see what it cites and what cites it.", "documentsDetail: 'Choose a document to see what it cites and what cites it.',"),
            (window, "xref.picker.noDocs.title", "No Documents", "noDocuments: 'No Documents',"),
            (window, "xref.picker.noDocs.detail", "No documents were found for this volume in the index.", "noDocumentsDetail: 'No documents were found for this volume in the index.',"),
        ]
        for word in words {
            #expect(NoteViewParityTests.writes(word.app, word.key, word.text), "the app writes \(word.key) as \(word.text)")
            #expect(block.contains(NoteViewParityTests.flattened(word.web)), "copy.ts holds \(word.web)")
        }
        // The page and the menu's item are the app's Window menu's.
        #expect(try Self.app("App/FRUSExplorerApp.swift").contains("defaultValue: \"Cross-Reference Graph\""))
        #expect(block.contains("title: 'Cross-Reference Graph',"))
        #expect(try Self.web("copy.ts").contains("crossReferenceGraph: 'Cross-Reference Graph',"))
    }
}
