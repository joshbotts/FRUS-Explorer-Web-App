// What the server and the browser app mirror of the app's Browse clusters (PLAN's S28d), held to the app's source at the
// pin, line beside line. The axis's order, labels, histograms, membership and capture are the kit's `ClustersAxis` (S28a),
// computed on the server and held to the kit by `ClustersParityTests`; what is mirrored is the app's view: the drill's
// pages and their sections (`ClusterDocumentsView` over `CorporaAxis`), the coverage line and the save's record of it,
// See on the semantic map's request, the histogram's bars (`ClusterEraHistogramView`), the axis's place in the Mac's
// sidebar, and every word the server writes and copy.ts holds, under the app's key, those the app keeps off its view since
// its L176 among them (`SemanticMapCopy`). A pin move that changes one fails here until the web follows it.

import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct ClustersMirrorParityTests {
    static let view = "Browser/ClustersBrowseView.swift"
    static let corpora = "Browser/CorpusBrowseView.swift"
    static let mapCopy = "Semantic/Map/SemanticMapCopy.swift"
    static let sidebar = "App/MacCorpusBrowserWindow.swift"
    static let axis = "kit:FRUSCoreKit/Semantic/ClustersAxis.swift"
    static let server = "Sources/FRUSLightAPI/Clusters.swift"
    static let api = "web:api/clusters.ts"
    static let screen = "web:browse/ClustersScreen.tsx"
    static let axes = "web:browse/BrowseAxes.tsx"
    static let styles = "web:styles/app.css"

    @Test func theDrillsPagesAndSectionsAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // The kit's rules, which the app's views call and the server calls in their place.
            (Self.view, #"ForEach(ClustersAxis.ordered(index.clusters), id: \.id) { cluster in"#,
             Self.server, #"clusters: ClustersAxis.ordered(index.clusters).map { cluster in"#),
            (Self.view, #"let label = ClustersAxis.rowLabel(cluster)"#, Self.server, #"id: cluster.id, label: ClustersAxis.rowLabel(cluster), documentCount: cluster.documentCount,"#),
            (Self.view, #"ClusterEraHistogramView(bars: ClustersAxis.eraBars(cluster.eraCounts))"#,
             Self.server, #"eras: ClustersAxis.eraBars(cluster.eraCounts).map"#),
            (Self.view, #"""
             let found = ClustersAxis.membershipRows(in: map, clusterId: id)
             return ClustersAxis.documentKeys(rows: found.rows, index: vectorIndex)
             """#,
             Self.server, #"ClustersAxis.documentKeys(rows: ClustersAxis.membershipRows(in: plane.map.vectors, clusterId: id).rows,"#),
            (Self.view, #"ForEach(SemanticMapRegionRows.eraRows(cluster), id: \.label) { row in"#,
             Self.server, #"eraRows: SemanticMapRegionRows.eraRows(cluster, locale: SearchItem.locale)"#),
            (Self.view, #"LabeledContent(String(localized: "browser.clusters.drill.count", defaultValue: "Documents in the series"), value: cluster.documentCount.formatted())"#,
             Self.screen, #"<dd>{first.documentCount.toLocaleString('en-US')}</dd>"#),
            // The pages: 500 first, 500 more at each Show more, never past the members.
            (Self.view, #"private static let pageSize = 500"#, Self.server, #"static let pageSize = 500"#),
            (Self.view, #"private static let pageSize = 500"#, Self.api, #"export const clusterPage = 500;"#),
            (Self.view, #"shownCount: min(loadedKeys.count, Self.pageSize),"#, Self.server, #"let shown = min(asked, keys.count)"#),
            (Self.view, #"shown = min(memberKeys.count, shown + pageSize)"#,
             Self.api, #"last.shown < last.total ? { shown: Math.min(last.shown + clusterPage, last.total), after: last.shown, layout: last.layoutIdentity } : undefined,"#),
            (Self.view, #"private static let pageSize = 500"#,
             Self.server, #"guard asked <= after + ClustersRoutes.pageSize else {"#),
            (Self.view, #"ForEach(CorporaAxis.volumeSections(from: Array(keys.prefix(shownCount)))) { section in"#,
             Self.server, #"let listed = Array(keys.prefix(shown))"#),
            (Self.view, #"if shownCount < keys.count { showMoreSection }"#, Self.screen, #"{pages.hasNextPage && ("#),
            // `CorporaAxis`: a section a volume, the volumes by id; a section's documents by date, then the volume's first day
            // of coverage, then none, and those of one day by number, each place read once; a volume the device has indexed
            // opening its documents.
            (Self.corpora, #"guard parts.count == 2 else { continue }"#, Self.server, #"guard parts.count == 2 else { continue }"#),
            (Self.corpora, #"return byVolume.keys.sorted().map { VolumeSection(volumeId: $0, documents: byVolume[$0] ?? []) }"#,
             Self.server, #"for volumeId in byVolume.keys.sorted() where onlyVolumes?.contains(volumeId) ?? true {"#),
            (Self.corpora, #"dateISO ?? volumeEarliest ?? "9999""#,
             Self.server, #"func sortKey(_ id: String) -> String { dates["\(volumeId)/\(id)"] ?? earliest ?? "9999" }"#),
            (Self.corpora, #"return (document, date, DocumentPlace(volumeId: document.volumeId, documentId: document.documentId))"#,
             Self.server, #"(id, sortKey(id), DocumentPlace(volumeId: volumeId, documentId: id))"#),
            (Self.corpora, #"a.date == b.date ? a.place < b.place : a.date < b.date"#, Self.server, #"a.date == b.date ? a.place < b.place : a.date < b.date"#),
            (Self.view, #"ForEach(CorporaAxis.ordered(section.documents, dates: dates, volumeEarliest: entry?.dateRange.earliest)) { ref in"#,
             Self.server, #"let earliest = entry?.dateRange.earliest"#),
            (Self.corpora, #"if volumeIndexed { return .open }"#, Self.server, #"let indexed = served?.indexedVolumeIds.contains(volumeId) ?? false"#),
            // A section named by its volume's citation title, which the server sends, since FRUS-Explorer#2188.
            (Self.view, #"Section(entry?.displayTitle ?? section.volumeId) {"#, Self.screen, #"{section.title ?? section.volumeId}"#),
            (Self.view, #"Section(entry?.displayTitle ?? section.volumeId) {"#, Self.server, #"title: entry?.displayTitle, indexed: indexed"#),
            (Self.view, #"Text(DocumentDisplayTitle.text(headers[ref.key], documentId: ref.documentId))"#,
             Self.server, #"titles[document.documentId] = DocumentEntry(document, inIndex: true, dateISO: nil).displayTitle"#),
            (Self.view, #"Text("\(ref.volumeId) · \(ref.documentId)")"#, Self.screen, #"{document.volumeId} · {document.documentId}"#),
            // The coverage, once, in the resolver's words, amber when this server lacks some of it.
            (Self.view, #"let resolution = WorkingCorpusResolver(indexedVolumeIds: appState.indexedVolumeIds) .resolve(WorkingCorpus(name: "", documentKeys: keys))"#,
             Self.server, #"WorkingCorpusResolver(indexedVolumeIds: $0.indexedVolumeIds).resolve(documentKeys: keys)"#),
            (Self.view, #"if !keys.isEmpty { Text(resolution.coverageDescription)"#, Self.screen, #"{first.coverage && first.total > 0 && ("#),
            (Self.view, #".foregroundStyle(resolution.isComplete ? Color.secondary : FRUSTheme.warningText)"#,
             Self.screen, #"<p className={first.coverage.isComplete ? 'count' : 'count warning'}>"#),
        ])
    }

    @Test func theSaveAndTheMapsLinkAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.view, #"let capture = ClustersAxis.capture(keys: keys, cluster: cluster)"#,
             Self.server, #"let capture = ClustersAxis.capture(keys: keys, cluster: cluster)"#),
            (Self.view, #"let name = SemanticMapCapture.corpusName(regionNames: capture.regionNames, stamp: SemanticMapCapture.stamp(for: Date()))"#,
             Self.server, #"let name = SemanticMapCapture.corpusName(regionNames: capture.regionNames, stamp: SemanticMapCapture.stamp(for: time, locale: SearchItem.locale, timeZone: timeZone))"#),
            (Self.view, #"sourceQuery: nil, sourceDescription: ClustersAxis.corpusSourceDescription, indexedVolumeCountAtCapture: appState.indexedVolumeIds.count,"#,
             Self.server, #"id: UUID(), name: name, documentKeys: capture.documentKeys, capturedAt: time, sourceQuery: nil, sourceDescription: ClustersAxis.corpusSourceDescription, indexedVolumeCountAtCapture: served?.indexedVolumeIds.count ?? 0,"#),
            (Self.view, #"wasTruncatedAtCapture: capture.isTruncated, totalMatchCountAtCapture: capture.total)"#,
             Self.server, #"wasTruncatedAtCapture: capture.isTruncated, totalMatchCountAtCapture: capture.total,"#),
            // The confirmation, and for a capture cut short at the app's 15,000 the volume it stops in, amber: its last
            // document's volume, since a capture takes documents in order by volume, by its short citation, which the server
            // gives with the cluster.
            (Self.mapCopy, #"guard capture.isTruncated else { return saved } return saved + " " + cutShort("#,
             Self.screen, #"cut === true && total !== undefined && region.stopsIn !== undefined ? { line: `${line} ${onePeriod(copy.clusters.savedCutShort(corpus.documentCount, total, region.stopsIn))}`, warns: true } : { line, warns: false },"#),
            (Self.view, #"let saved = Text(SemanticMapCopy.clusterSaved(savedCorpusName, capture: savedCapture) { volumeID in ReaderCopy.volumeName(volumeID, entry: appState.manifestStore.entry(forVolumeId: volumeID)) })"#,
             Self.server, #"total: keys.count, stopsIn: reading.stopsIn(ClustersAxis.capture(keys: keys, cluster: cluster)),"#),
            (Self.view, #"if savedCapture.isTruncated { saved.foregroundStyle(FRUSTheme.warningText) } else { saved }"#,
             Self.screen, #"<p className={saved?.warns ? 'note warning' : 'note'} role="status">"#),
            (Self.view, #".disabled(keys.isEmpty)"#,
             Self.screen, #"<button type="button" disabled={first.total === 0} aria-disabled={saving ? 'true' : undefined} onClick={() => void save(editor, first)}>"#),
            (Self.view, #".disabled(keys.isEmpty)"#, Self.server, #"guard !capture.documentKeys.isEmpty else {"#),
            // The app reloads its rows' metadata when the count of indexed volumes changes; the web lists its pages again.
            (Self.view, #".clusterMetadataLoad(clusterId: clusterId, indexedVolumeCount: appState.indexedVolumeIds.count) {"#,
             Self.screen, #"const mixed = loaded !== undefined && loaded.some((page) => page.indexedVolumes !== loaded[0]?.indexedVolumes);"#),
            // See on the semantic map: the map on the region, its lens Regions, against the layout's identity.
            (Self.view, #"if let onSeeMap, let digest = BundledSemanticMap.index?.layoutIdentity {"#,
             Self.screen, #"<Link to="/analytics/semantic" search={{ region: first.id, layout: first.layoutIdentity }}>"#),
            (Self.view, #"onSeeMap(SemanticMapRequest(volumeIDs: nil, scopeLabel: nil, lensRawValue: SemanticMapLens.cluster.rawValue, focusClusterID: clusterId, focusClusterDigest: digest))"#,
             "Sources/FRUSLightAPI/SemanticMapReading.swift", #"focusClusterID: try query.optionalInteger("region", in: 0...Int(UInt16.max) - 1), focusClusterDigest: try query.single("layout"))"#),
        ])
    }

    @Test func theHistogramIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.view, #"private static let maxBarHeight: CGFloat = 18"#, Self.screen, #"const tallest = 18;"#),
            (Self.view, #"private static let minBarHeight: CGFloat = 2"#, Self.screen, #"const shortest = 2;"#),
            (Self.view, #"let peak = bars.map(\.count).max() ?? 0"#, Self.screen, #"const peak = Math.max(0, ...bars.map((bar) => bar.count));"#),
            (Self.view, #"guard peak > 0, count > 0 else { return Self.minBarHeight }"#, Self.screen, #"if (peak <= 0 || count <= 0) return shortest;"#),
            (Self.view, #"return max(Self.minBarHeight, Self.maxBarHeight * CGFloat(count) / CGFloat(peak))"#,
             Self.screen, #"return Math.max(shortest, (tallest * count) / peak);"#),
            (Self.view, #"HStack(alignment: .bottom, spacing: 3) {"#, Self.styles, #"gap: 3px;"#),
            (Self.view, #".frame(width: 5, height: barHeight(bar.count, peak: peak))"#, Self.styles, #".cluster-bar { width: 5px;"#),
            (Self.view, #".fill(bar.isPeak ? Color.accentColor : Color.secondary.opacity(0.35))"#,
             Self.styles, #"background: color-mix(in srgb, var(--text-secondary) 35%, transparent); } .cluster-bar.peak { background: var(--accent); }"#),
            (Self.view, #".accessibilityHidden(true)"#, Self.screen, #"<span className="cluster-histogram" aria-hidden="true">"#),
        ])
    }

    @Test func theWordsAndTheAxissPlaceAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let view = try sources.app(Self.view)
        let mapCopy = try sources.app(Self.mapCopy)
        let sidebar = try sources.app(Self.sidebar)
        let axis = try sources.app(String(Self.axis.dropFirst("kit:".count)))
        let screen = try SearchSetParityTests.web("browse/ClustersScreen.tsx")
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let block = try NoteViewParityTests.block("clusters", of: copy)
        let axesBlock = try NoteViewParityTests.block("axes", of: copy)
        let server = try SearchSetParityTests.server(Self.server)

        // Clusters in the Mac's sidebar after Archives and before Editors' Annotations; in the web's axes after All Volumes,
        // whose arrangements, Administrations, Editors and Archives are not the web's yet, and before Editors' Annotations.
        #expect(sidebar.contains(#"Label(String(localized: "browser.clusters.title", defaultValue: "Clusters"),"#))
        let order = ["CorpusSidebarItem.archives", "CorpusSidebarItem.clusters", "CorpusSidebarItem.annotations"].compactMap { sidebar.range(of: ".tag(\($0))")?.lowerBound }
        #expect(order.count == 3 && order == order.sorted())
        let axes = try SearchSetParityTests.web("browse/BrowseAxes.tsx")
        let webOrder = ["axis: 'volumes'", "axis: 'clusters'", "axis: 'annotations'"].compactMap { axes.range(of: $0)?.lowerBound }
        #expect(webOrder.count == 3 && webOrder == webOrder.sorted())
        #expect(axesBlock.contains("clusters: 'Clusters',"))

        for (key, words, line) in [
            ("browser.clusters.title", "Clusters", "title: 'Clusters',"),
            ("browser.clusters.pending", "Loading the cluster data…", "loading: 'Loading the cluster data…',"),
            ("browser.clusters.unavailable.title", "Clusters Unavailable", "unavailableTitle: 'Clusters Unavailable',"),
            ("browser.clusters.row.help", "Browse this cluster’s documents, grouped by volume", "rowHelp: 'Browse this cluster’s documents, grouped by volume',"),
            ("browser.clusters.drill.count", "Documents in the series", "countLabel: 'Documents in the series',"),
            ("browser.clusters.seeOnMap", "See on the semantic map", "seeOnMap: 'See on the semantic map',"),
            ("browser.clusters.saveCorpus", "Save as Working Corpus", "saveCorpus: 'Save as Working Corpus',"),
            ("browser.clusters.showMore", "Show more", "showMore: 'Show more',"),
        ] {
            #expect(NoteViewParityTests.writes(view, key, words), "the app writes \(key)")
            #expect(block.contains(line), "copy.ts holds \(line)")
        }
        // The words with counts in them, one document in the singular (`CountCopy.phrase`), the app's integers grouped as
        // the web groups numbers.
        for (key, one, many, line) in [
            ("browser.clusters.row.count", "%@ document", "%@ documents",
             "rowCount: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`,"),
            ("browser.clusters.row.a11y", "%2$@, %1$@ document", "%2$@, %1$@ documents",
             "rowLabel: (label: string, count: number) => `${label}, ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`,"),
            ("browser.clusters.paging", "Showing the first %2$@ of %1$@ document, in volume order.", "Showing the first %2$@ of %1$@ documents, in volume order.",
             "paging: (shown: number, total: number) => `Showing the first ${shown.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} ${total === 1 ? 'document' : 'documents'}, in volume order.`,"),
        ] {
            #expect(NoteViewParityTests.writes(view, "\(key).one", one), "the app writes \(key).one")
            #expect(NoteViewParityTests.writes(view, "\(key).many", many), "the app writes \(key).many")
            #expect(block.contains(line), "copy.ts holds \(line)")
        }
        #expect(view.contains(#"Text(CountCopy.phrase(cluster.documentCount, one: String(localized: "browser.clusters.row.count.one","#))
        #expect(view.contains(#"CountCopy.phrase(cluster.documentCount, one: String(localized: "browser.clusters.row.a11y.one","#) && view.contains("then: [label])"))
        #expect(view.contains(#"Text(CountCopy.phrase(keys.count, one: String(localized: "browser.clusters.paging.one","#) && view.contains("then: [shownCount.formatted()]))"))
        // The save's words, each read through the rule for its end: the period inside the name's closing quotation mark, and
        // one after a volume's citation that ends in a period of its own.
        #expect(mapCopy.contains(#"let saved = SemanticMapPlateScope.insideQuotes(String(localized: "browser.clusters.saved", defaultValue: "Saved “\(name)”."))"#))
        #expect(block.contains("saved: (name: string) => `Saved “${name}”.`,"))
        #expect(screen.contains("const line = insideQuotes(copy.clusters.saved(corpus.name));"))
        #expect(NoteViewParityTests.writes(mapCopy, "browser.clusters.saved.cutShort %@ %@ %@",
                                           "It has the first %1$@ of the cluster’s %2$@ documents, in order by volume, so it stops in %3$@. A working corpus can hold no more."))
        #expect(block.contains("savedCutShort: (kept: number, total: number, stopsIn: string) => `It has the first ${kept.toLocaleString('en-US')} of the cluster’s ${total.toLocaleString('en-US')} documents, in order by volume, so it stops in ${stopsIn}. A working corpus can hold no more.`,"))
        let footer = "A cluster is a grouping detected by an AI model that the corpus fell into on its own. It is comprised of documents whose language reads alike to an AI model. It is detected mathematically by turning its text into numeric vectors and clustering documents measured as similar rather than chosen by an editor. Its label is automatically assigned from the most distinctive words in a sample of the cluster’s documents. It is not a subject heading. Era counts reflect each volume’s coverage era, not each document’s own date."
        #expect(NoteViewParityTests.writes(view, "browser.clusters.drill.footer", footer))
        #expect(block.contains("footer: '\(footer)',"))

        // The kit's caption over the list, its counts the server's and its figures the web's, in the singular for one cluster
        // and for one document in none.
        let grouped = " by meaning. Each cluster’s name is the most distinctive words in a sample of its documents, not a subject heading. The semantic map draws each cluster as a colored region. The bars count a cluster’s documents by the era each one’s volume covers, not by its own date."
        for (key, words) in [
            ("browser.clusters.caption.one", "An AI model and a clustering algorithm grouped the series’ documents into %1$@ cluster" + grouped),
            ("browser.clusters.caption.many", "An AI model and a clustering algorithm grouped the series’ documents into %1$@ clusters" + grouped),
            ("browser.clusters.caption.unclustered.one", "Another %1$@ document (%2$@%%) belongs to no cluster, so it isn’t in this list."),
            ("browser.clusters.caption.unclustered.many", "Another %1$@ documents (%2$@%%) belong to no cluster, so they aren’t in this list."),
        ] {
            #expect(NoteViewParityTests.writes(axis, key, words), "the kit writes \(key)")
        }
        #expect(axis.contains("let unclustered = CountCopy.phrase(unclusteredCount,") && axis.contains("then: [percentText])"))
        #expect(axis.contains("return CountCopy.phrase(clusterCount,") && axis.contains(#"+ " " + unclustered"#))
        #expect(axis.contains("let percent = documentCount > 0 ? Double(unclusteredCount) / Double(documentCount) * 100 : 0"))
        #expect(axis.contains("let percentText = percent.formatted(.number.precision(.fractionLength(1)))"))
        #expect(block.contains(NoteViewParityTests.flattened("""
            `An AI model and a clustering algorithm grouped the series’ documents into ${clusters.toLocaleString('en-US')} ${clusters === 1 ? 'cluster' : 'clusters'}\(grouped) Another ${unclustered.toLocaleString('en-US')} ${unclustered === 1 ? 'document' : 'documents'} (${(documents > 0 ? (unclustered / documents) * 100 : 0).toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 1 })}%) ${unclustered === 1 ? 'belongs to no cluster, so it isn’t in this list.' : 'belong to no cluster, so they aren’t in this list.'}`,
            """)))
        #expect(view.contains(NoteViewParityTests.flattened("""
            Text(ClustersAxis.indexCaption(
                clusterCount: index.clusters.count,
                unclusteredCount: index.layout.unclusteredCount,
                documentCount: index.documentCount))
            """)))
        #expect(server.contains("layoutIdentity: index.layoutIdentity, clusterCount: index.clusters.count, documentCount: index.documentCount, unclusteredCount: index.layout.unclusteredCount,"))

        // A document of a volume this server lacks, the app's device a server; and the one sentence for data that can't be
        // read, on the list and on a cluster's page, which on a server is for its reader to pass on: they can't quit it, or
        // look for an update to it. The server puts it before the file and the reason, and the page shows what the server says.
        #expect(NoteViewParityTests.writes(view, "browser.clusters.row.notIndexed", "Not indexed on this device"))
        #expect(block.contains("notIndexed: 'Not indexed on this server',"))
        #expect(NoteViewParityTests.writes(mapCopy, "browser.clusters.missing",
                                           "The app couldn’t read its data on semantic clusters. Quit the app and open it again. If this page still doesn’t load, check for an update to the app."))
        #expect(view.contains("default: return SemanticMapCopy.clustersUnreadable") && view.contains("description: Text(SemanticMapCopy.clustersUnreadable)"))
        #expect(server.contains(#"static let unreadableWords = serverCouldNotRead("its data on semantic clusters")"#))
        #expect(server.contains(#"return APIProblem(problem.status, code: "CLUSTERS_UNAVAILABLE", detail: unreadableWords + reason)"#))
        #expect(screen.contains("<p>{errorMessage(error)}</p>"))
    }
}
