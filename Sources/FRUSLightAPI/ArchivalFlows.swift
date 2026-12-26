// Archival Analytics' Flows mode (PLAN's S24h): where the editors sent the reader when they annotated one published
// document by pointing at another, or at material they did not print, as the app's `ArchivalFlowsView` shows it. The
// data is the kit's `ArchivalFlowsData`, corpus-wide or around a focus, on either layer, over the bundled provenance
// flows or external citations and the authority, built as the view's `rebuild()` builds it and kept for its focus,
// direction and layer. A diagram's caption, a flow's card and what the unprinted layer draws from are the kit's
// (`ArchivalFlowsCopy`). What the view decides between those and the screen is mirrored under its names: the intro, the
// titles, the remainder, the empty state, the caveats, the picker and where its list stops, and the export's table and
// statement. The ribbon diagram is drawn in the browser by the view's geometry (`blockFrames`, `focusFrame`,
// `ribbonCanvas`).

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import SourceNoteKit

/// The flows, corpus-wide or around a focus, on a layer, with their words (`ArchivalFlowsView`).
public struct ArchivalFlowsAnswer: Codable, Equatable, Sendable, ResponseEncodable {
    public var layer: String
    public var direction: String
    public var focus: Focus?
    public var intro: String
    /// The focus chip's caption and value, and the clear button's words.
    public var focusCaption: String
    public var focusValue: String
    public var clearFocus: String
    /// The pairs with the most references, with no focus (`corpusWideCard`).
    public var corpusWide: CorpusWide?
    /// The diagram around a focus (`diagramCard`), with the folded remainder's rows.
    public var diagram: Diagram?
    /// No flow around the focus in this direction (`noFlowsState`).
    public var none: None?
    /// The flow a reader selected, unless it is the remainder (`flowCard`).
    public var card: Card?
    public var caveats: Caveats
    public var table: CorpusAnalyticsAnswer.Table?

    public struct Focus: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
    }

    public struct Endpoint: Codable, Equatable, Sendable {
        public var id: String
        public var label: String
        public var repository: String?
        public var category: String
        public var categoryName: String
        public var count: Int
        public var isRemainder: Bool
        public var accessibilityValue: String
        public var hint: String
    }

    public struct Pair: Codable, Equatable, Sendable {
        public var source: Endpoint
        public var target: Endpoint
        public var count: Int
        public var accessibilityLabel: String
    }

    public struct CorpusWide: Codable, Equatable, Sendable {
        public var title: String
        public var caption: String
        public var pairs: [Pair]
    }

    public struct Diagram: Codable, Equatable, Sendable {
        public var title: String
        public var countLabel: String
        /// The caption, whose `*…*` the browser sets in italics, as the app's Markdown body does.
        public var caption: String
        public var focusName: String
        public var focusCategory: String
        public var focusTotal: String
        public var endpoints: [Endpoint]
        public var remainderTitle: String
        public var remainder: [Endpoint]
    }

    public struct None: Codable, Equatable, Sendable {
        public var title: String
        public var detail: String
    }

    public struct Card: Codable, Equatable, Sendable {
        public var title: String
        public var detail: String
        /// The authority's record the endpoint names, which Show Archival Neighbors and Open Collection read.
        public var collectionId: String?
        public var neighbors: String
        public var openCollection: String
    }

    public struct Caveats: Codable, Equatable, Sendable {
        public var title: String
        public var lines: [String]
    }
}

/// What the flows ask: the layer, the focus, the direction and the flow selected.
struct ArchivalFlowsAsk: Sendable {
    var layer: ArchivalFlowLayer
    var focus: AuthorityCollectionRecord?
    var direction: ArchivalFlowDirection
    var selectedEndpointId: String?
}

enum ArchivalFlowsRoutes {
    static let parameters: Set<String> = ["layer", "focus", "direction", "selected"]

    static func add(to router: Router<APIRequestContext>, provider: ServedIndexProvider, resources: ServerResources) {
        router.get("/api/v1/analytics/archives/flows") { request, _ -> ArchivalFlowsAnswer in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(parameters)
            let (index, authority) = try await files(resources)
            let ask = try ask(query, authority: authority, resources: resources)
            let data = try await flows(ask, index: index, authority: authority, resources: resources)
            return ArchivalFlowsView(ask: ask, data: data, authority: authority).answer()
        }
        router.get("/api/v1/analytics/archives/flows/candidates") { request, _ -> ArchivalFocusCandidates in
            let query = try FormQuery(request.uri.query)
            try query.refuseUnknown(["layer", "q"])
            let (index, authority) = try await files(resources)
            let layer = try layer(query, resources: resources)
            let text = try query.single("q") ?? ""
            let candidates = try await Blocking.run {
                ArchivalFlowsView.pickerCandidates(layer: layer, searchText: text, index: index,
                                                   external: resources.sourceExplorer(\.externalCitations), authority: authority)
            }
            return ArchivalFocusCandidates(
                title: appWords("archival.flows.picker.title", "Focus Collection"),
                prompt: appWords("archival.flows.picker.prompt", "Set focus collection…"),
                candidates: candidates.prefix(ArchivalFlowsView.pickerCap).map {
                    .init(id: $0.record.id, name: $0.record.name, caption: ArchivalFlowsView.pickerCaption($0))
                },
                stops: candidates.count > ArchivalFlowsView.pickerCap
                    ? appWords("archival.flows.picker.stops",
                               "The list stops at 200 collections, the ones with the most references. To find another, search for its name.")
                    : nil)
        }
    }

    /// The flow index and the authority, or a 404 in the server's words where the bundle lacks either. Each is decoded
    /// once, on its first read, off the cooperative pool, with the external citations the unprinted layer reads.
    static func files(_ resources: ServerResources) async throws -> (ProvenanceFlowIndex, CollectionAuthorityIndex) {
        let (flows, authority) = try await Blocking.run {
            _ = resources.sourceExplorer(\.externalCitations)
            return (resources.bundledAnalytics.flows.value(in: resources.directory), resources.collectionAuthority)
        }
        guard let index = flows, let authority else {
            throw APIProblem(.notFound, code: "NO_FLOWS", detail: serverCouldNotRead("its data on references between collections"))
        }
        return (index, authority)
    }

    /// The layer asked for: the printed one unless the unprinted is asked, which needs the external-citation index, as
    /// the app offers the layer picker only with it.
    static func layer(_ query: FormQuery, resources: ServerResources) throws -> ArchivalFlowLayer {
        let layer = try query.choice("layer", among: ArchivalFlowLayer.allCases) ?? .betweenPrinted
        if layer == .toUnprinted, resources.sourceExplorer(\.externalCitations) == nil {
            throw APIProblem.invalidParameter("layer", "this server has no external-citation index")
        }
        return layer
    }

    static func ask(_ query: FormQuery, authority: CollectionAuthorityIndex, resources: ServerResources) throws -> ArchivalFlowsAsk {
        var focus: AuthorityCollectionRecord?
        if let id = try query.single("focus") {
            guard let record = authority.record(id: id) else {
                throw APIProblem(.notFound, code: "COLLECTION_NOT_FOUND", detail: "The authority holds no collection \(id).")
            }
            focus = record
        }
        return ArchivalFlowsAsk(
            layer: try layer(query, resources: resources),
            focus: focus,
            direction: try query.choice("direction", among: ArchivalFlowDirection.allCases) ?? .outgoing,
            selectedEndpointId: try query.single("selected"))
    }

    /// The view's `rebuild()`: the unprinted layer over the external citations, corpus-wide or focused, else the printed
    /// one over the flow index, kept for the focus, direction and layer.
    static func flows(_ ask: ArchivalFlowsAsk, index: ProvenanceFlowIndex, authority: CollectionAuthorityIndex,
                      resources: ServerResources) async throws -> ArchivalFlowsData {
        let key = ArchivalFlowsKey(focusId: ask.focus?.id, direction: ask.direction.rawValue, layer: ask.layer.rawValue)
        let external = resources.sourceExplorer(\.externalCitations)
        let entries = Dictionary(resources.manifest.map { ($0.volumeId, $0) }, uniquingKeysWith: { first, _ in first })
        return try await resources.bundledAnalytics.flowsData.value(for: key) {
            try await Blocking.run {
                if ask.layer == .toUnprinted, let external {
                    guard let focus = ask.focus else {
                        return ArchivalFlowsData.corpusWideExternal(index: external,
                                                                    authority: authority,
                                                                    entriesById: entries)
                    }
                    return ArchivalFlowsData.focusedExternal(on: focus, direction: ask.direction,
                                                             index: external,
                                                             authority: authority,
                                                             entriesById: entries)
                }
                guard let focus = ask.focus else {
                    return ArchivalFlowsData.corpusWide(index: index,
                                                        authority: authority)
                }
                return ArchivalFlowsData.focused(on: focus, direction: ask.direction,
                                                 index: index, authority: authority)
            }
        }
    }

    /// The flows' table and statement (`export(_:)`).
    static func export(query: FormQuery, resources: ServerResources) async throws -> (ChartInspectorData, AnalyticsProvenance) {
        let (index, authority) = try await files(resources)
        let ask = try ask(query, authority: authority, resources: resources)
        let data = try await flows(ask, index: index, authority: authority, resources: resources)
        let view = ArchivalFlowsView(ask: ask, data: data, authority: authority)
        let (table, provenance) = view.export()
        guard !table.rows.isEmpty else {
            throw APIProblem(.notFound, code: "NOTHING_TO_EXPORT", detail: "\(table.title) holds nothing to export.")
        }
        return (table, provenance)
    }
}

/// What `ArchivalFlowsView` decides between the kit's flows and its diagram, under its names
/// (`ArchivalFlowsView.swift`); held to the app's source by the mirror test.
struct ArchivalFlowsView {
    /// How many collections the picker lists, the ones with the most references first; the line that says so names the
    /// number.
    static let pickerCap = 200

    let ask: ArchivalFlowsAsk
    let data: ArchivalFlowsData
    let authority: CollectionAuthorityIndex

    var direction: ArchivalFlowDirection { ask.direction }

    var intro: String {
        data.layer == .toUnprinted
            ? appWords("archival.flows.intro.unprinted",
                       "FRUS editors often include references to documents they did not print, and say where they are filed. Added up across the series, those pointers show where in the archives the editors sent readers for records they left out.")
            : appWords("archival.flows.intro",
                       "When a FRUS editor annotated one published document by pointing to another, the two documents sometimes came from different archives. Added up across the series, those pointers map the research paths the editors walked between bodies of records.")
    }

    var topTitle: String {
        data.layer == .toUnprinted
            ? appWords("archival.flows.top.title.unprinted", "The pairs with the most citations to unprinted material")
            : appWords("archival.flows.top.title", "The pairs with the most references")
    }

    var topCaption: String {
        data.layer == .toUnprinted
            ? appWords("archival.flows.top.caption.unprinted", "Choose a focus collection above to see everywhere its footnotes send you.")
            : appWords("archival.flows.top.caption", "Choose a focus collection above to see everywhere its documents point.")
    }

    var diagramTitle: String {
        if data.layer == .toUnprinted {
            return direction == .outgoing
                ? appWords("archival.flows.title.unprinted.outgoing", "Where the footnotes send you")
                : appWords("archival.flows.title.unprinted.incoming", "Which collections’ footnotes send you here")
        }
        return direction == .outgoing
            ? appWords("archival.flows.title.outgoing", "Where these documents point")
            : appWords("archival.flows.title.incoming", "What points at these documents")
    }

    var diagramCaption: String { ArchivalFlowsCopy.caption(data, direction: direction, locale: SearchItem.locale) }

    var countLabel: String {
        direction == .outgoing
            ? CountCopy.phrase(data.allEndpoints.count,
                               one: appWords("archival.flows.showingAll.outgoing.one", "%@ destination"),
                               many: appWords("archival.flows.showingAll.outgoing.many", "all %@ destinations"),
                               locale: SearchItem.locale)
            : CountCopy.phrase(data.allEndpoints.count,
                               one: appWords("archival.flows.showingAll.incoming.one", "%@ origin"),
                               many: appWords("archival.flows.showingAll.incoming.many", "all %@ origins"),
                               locale: SearchItem.locale)
    }

    func endpoint(_ endpoint: ArchivalFlowEndpoint) -> ArchivalFlowsAnswer.Endpoint {
        ArchivalFlowsAnswer.Endpoint(
            id: endpoint.id, label: endpoint.label, repository: endpoint.repository,
            category: endpoint.category.rawValue, categoryName: endpoint.category.displayName,
            count: endpoint.count, isRemainder: endpoint.isRemainder,
            accessibilityValue: CountCopy.phrase(endpoint.count,
                                                 one: appWords("archival.flows.block.a11y.one", "%@ reference"),
                                                 many: appWords("archival.flows.block.a11y.many", "%@ references"),
                                                 locale: SearchItem.locale),
            hint: endpoint.isRemainder
                ? appWords("archival.flows.block.hint.remainder", "Shows the rest of the collections")
                : appWords("archival.flows.block.hint", "Selects these references"))
    }

    func flowCard(_ endpoint: ArchivalFlowEndpoint) -> ArchivalFlowsAnswer.Card {
        ArchivalFlowsAnswer.Card(
            title: String(format: appWords("archival.flows.card.title %@ %@", "%1$@ → %2$@"),
                          direction == .outgoing ? (data.focus?.name ?? "") : endpoint.label,
                          direction == .outgoing ? endpoint.label : (data.focus?.name ?? "")),
            detail: ArchivalFlowsCopy.card(endpoint.count, of: data.totalReferences, layer: data.layer, direction: direction,
                                           locale: SearchItem.locale),
            collectionId: authority.record(id: endpoint.id)?.id,
            neighbors: appWords("archival.flows.card.neighbors", "Show Archival Neighbors"),
            openCollection: appWords("archival.flows.card.openCollection", "Open Collection"))
    }

    var noFlowsState: ArchivalFlowsAnswer.None {
        ArchivalFlowsAnswer.None(
            title: appWords("archival.flows.none.title", "No References to Show"),
            detail: Self.noFlowsSentence(layer: data.layer, direction: direction, focus: data.focus?.name ?? ""))
    }

    /// Which way nothing runs from or to `focus`, in the words of the layer it was looked for in. The caveats below say how
    /// many volumes have such references, so this doesn't.
    static func noFlowsSentence(layer: ArchivalFlowLayer, direction: ArchivalFlowDirection, focus: String) -> String {
        // A name in the middle of the sentence, and one that ends it, whose own last period would meet the sentence's.
        let name = CollectionNameMarks.inSentence(focus), last = CollectionNameMarks.inSentence(focus, endsSentence: true)
        switch (layer, direction) {
        case (.betweenPrinted, .outgoing):
            return String(format: appWords("archival.flows.none.printed.outgoing %@",
                                           "No reference runs from %@ to another collection."), name)
        case (.betweenPrinted, .incoming):
            return String(format: appWords("archival.flows.none.printed.incoming %@",
                                           "No reference runs from another collection to %@."), last)
        case (.toUnprinted, .outgoing):
            return String(format: appWords("archival.flows.none.unprinted.outgoing %@",
                                           "No footnote on a document from %@ names unprinted material in another collection."), name)
        case (.toUnprinted, .incoming):
            return String(format: appWords("archival.flows.none.unprinted.incoming %@",
                                           "No footnote on a document from another collection names unprinted material in %@."), last)
        }
    }

    /// "the 553 volumes", as the printed layer's caveat names the series.
    static func seriesVolumes(_ count: Int) -> String {
        CountCopy.phrase(count,
                         one: appWords("archival.flows.seriesVolumes.one", "the %@ volume"),
                         many: appWords("archival.flows.seriesVolumes.many", "the %@ volumes"),
                         locale: SearchItem.locale)
    }

    var caveats: ArchivalFlowsAnswer.Caveats {
        let title = appWords("archival.caveats.measured", "Measured here")
        if let facts = data.externalFacts {
            return .init(title: title, lines: [
                ArchivalFlowsCopy.unprintedScope(facts, volumesScanned: data.volumesScanned, locale: SearchItem.locale),
                String(format: appWords("archival.flows.caveats.unprinted.ibid.v2 %@",
                                        "Of these citations, %@ come from an “Ibid.” that the app follows back. That’s a reading, not a quotation, as the ⓘ explains."),
                       facts.inheritedShare.formatted(.percent.precision(.fractionLength(1)).locale(SearchItem.locale))),
            ])
        }
        var lines = [
            String(format: appWords("archival.flows.caveats.footnotes %@",
                                    "Of these references, %@ are footnotes. While annotating material from one collection, the editors pointed the reader to material from another. It is not necessarily a relationship between the archives themselves."),
                   data.footnoteShare.formatted(.percent.precision(.fractionLength(1)).locale(SearchItem.locale))),
        ]
        // Of the volumes the diagrams draw from, and not of all that have a cross-reference.
        if let volumes = data.volumesBetweenCollections {
            let pairs = CountCopy.phrase(data.classBetweenPairs,
                                         one: appWords("archival.flows.caveats.classes.pairs.one", "%@ pair"),
                                         many: appWords("archival.flows.caveats.classes.pairs.many", "%@ pairs"),
                                         locale: SearchItem.locale)
            let classes = CountCopy.phrase(
                data.classBetweenReferences,
                one: appWords("archival.flows.caveats.classes.one",
                              "The central-file classes left out of the diagrams carry %1$@ reference over %2$@."),
                many: appWords("archival.flows.caveats.classes.many",
                               "The central-file classes left out of the diagrams carry %1$@ references over %2$@."),
                then: [pairs], locale: SearchItem.locale)
            lines.append(CountCopy.phrase(
                volumes,
                one: appWords("archival.flows.caveats.body.v4.one",
                              "Across the series, %1$@ of %2$@ has a reference from one collection to another. %3$@ These figures cover the whole series regardless of what you have downloaded, and carry no dates, so this mode cannot be narrowed to a period."),
                many: appWords("archival.flows.caveats.body.v4.many",
                               "Across the series, %1$@ of %2$@ have a reference from one collection to another. %3$@ These figures cover the whole series regardless of what you have downloaded, and carry no dates, so this mode cannot be narrowed to a period."),
                then: [Self.seriesVolumes(data.volumesScanned), classes], locale: SearchItem.locale))
        }
        // The app's volumes are the ones its reader has downloaded, where these are the server's.
        lines = lines.map { $0.replacingOccurrences(of: "regardless of what you have downloaded", with: "whatever this server has indexed") }
        return .init(title: title, lines: lines)
    }

    /// Every collection the search finds, the ones with the most references first, of which the picker lists the first
    /// `pickerCap`.
    static func pickerCandidates(layer: ArchivalFlowLayer, searchText: String, index: ProvenanceFlowIndex,
                                 external: ExternalCitationIndex?, authority: CollectionAuthorityIndex)
        -> [(record: AuthorityCollectionRecord, references: Int)] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let candidates: [(record: AuthorityCollectionRecord, references: Int)]
        if layer == .toUnprinted, let external {
            candidates = ArchivalFlowsData.externalFocusCandidates(index: external,
                                                                   authority: authority)
        } else {
            candidates = ArchivalFlowsData.focusCandidates(index: index, authority: authority)
        }
        return candidates
            .filter {
                query.isEmpty || $0.record.name.lowercased().contains(query)
                    || ($0.record.repository?.lowercased().contains(query) ?? false)
            }
            .map { $0 }
    }

    static func pickerCaption(_ candidate: (record: AuthorityCollectionRecord, references: Int)) -> String {
        CountCopy.phrase(candidate.references,
                         one: appWords("archival.flows.picker.caption.one", "%2$@ · %1$@ reference"),
                         many: appWords("archival.flows.picker.caption.many", "%2$@ · %1$@ references"),
                         then: [candidate.record.repository ?? ArchivalRepositoryCategory.from(candidate.record).displayName],
                         locale: SearchItem.locale)
    }

    func export() -> (ChartInspectorData, AnalyticsProvenance) {
        let title: String
        let axis: String
        let columns: [String]
        let rows: [[String]]
        if let focus = data.focus {
            title = String(format: appWords("archival.export.title.flows %@ %@", "%1$@ — %2$@"),
                           focus.name, direction.title)
            axis = ArchivalAnalyticsExport.collectionAxis
            columns = [
                appWords("archival.table.unit", "Archival unit"),
                appWords("archival.table.custodian", "Custodian"),
                appWords("archival.export.unit.references", "References"),
            ]
            rows = data.allEndpoints.map {
                [$0.label, $0.category.displayName, "\($0.count)"]
            }
        } else {
            title = topTitle
            axis = appWords("archival.export.axis.flows.top", "Pair of collections")
            columns = [
                appWords("archival.export.column.source", "From"),
                appWords("archival.export.column.target", "To"),
                appWords("archival.export.unit.references", "References"),
            ]
            rows = data.topPairs.map { [$0.source.label, $0.target.label, "\($0.source.count)"] }
        }
        return (ChartInspectorData(id: "archival.flows", title: title, columns: columns, rowCells: rows),
                ArchivalAnalyticsExport.flows(title: title, axisLabel: axis, data: data, place: .server, locale: SearchItem.locale))
    }

    func answer() -> ArchivalFlowsAnswer {
        let (table, _) = export()
        var answer = ArchivalFlowsAnswer(
            layer: data.layer.rawValue, direction: direction.rawValue,
            focus: data.focus.map { .init(id: $0.id, name: $0.name) },
            intro: intro,
            focusCaption: appWords("archival.flows.focus", "Focus"),
            focusValue: data.focus?.name ?? appWords("archival.flows.focus.all", "The whole series"),
            clearFocus: appWords("archival.flows.clearFocus", "Clear focus"),
            corpusWide: nil, diagram: nil, none: nil, card: nil,
            caveats: caveats,
            table: table.rows.isEmpty ? nil : ArchivalTables.table(table))
        if data.focus == nil {
            answer.corpusWide = .init(
                title: topTitle, caption: topCaption,
                pairs: data.topPairs.map { pair in
                    .init(source: endpoint(pair.source), target: endpoint(pair.target), count: pair.source.count,
                          accessibilityLabel: CountCopy.phrase(
                            pair.source.count,
                            one: appWords("archival.flows.top.a11y.one", "%2$@ to %3$@, %1$@ reference"),
                            many: appWords("archival.flows.top.a11y.many", "%2$@ to %3$@, %1$@ references"),
                            then: [pair.source.label, pair.target.label], locale: SearchItem.locale))
                })
        } else if data.endpoints.isEmpty {
            answer.none = noFlowsState
        } else {
            answer.diagram = .init(
                title: diagramTitle, countLabel: countLabel, caption: diagramCaption,
                focusName: data.focus?.name ?? "",
                focusCategory: (data.focusCategory ?? .otherInstitution).rawValue,
                focusTotal: CountCopy.phrase(data.totalReferences,
                                             one: appWords("archival.flows.focusBlock.one", "%@ reference"),
                                             many: appWords("archival.flows.focusBlock.many", "%@ references"),
                                             locale: SearchItem.locale),
                endpoints: data.endpoints.map(endpoint),
                remainderTitle: direction == .outgoing
                    ? appWords("archival.flows.remainder.title.outgoing", "The rest of the destinations")
                    : appWords("archival.flows.remainder.title.incoming", "The rest of the origins"),
                remainder: Array(data.allEndpoints.dropFirst(ArchivalFlowsData.endpointCap)).map(endpoint))
        }
        if let selected = data.endpoints.first(where: { $0.id == ask.selectedEndpointId }),
           !selected.isRemainder {
            answer.card = flowCard(selected)
        }
        return answer
    }
}
