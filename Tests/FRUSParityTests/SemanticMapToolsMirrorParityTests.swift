// What the server and the browser app mirror of the app's semantic map's tools (PLAN's S28e), held to the app's source
// at the pin, line beside line. The rules are the kit's (`FRUSCoreKit/Semantic`, S28a), computed on the server; what is
// mirrored is the app's view and model around them (`SemanticMapSpikeView`): the lasso's stroke, its close and its scan,
// a scope's and the toggle's dropping of it, and its card; the save of a lasso and of a region, and the region card's
// line; the poles' setting, their refusal and Reset, the point card's controls and order, the axis's card and the
// slice's scale; Nearest in meaning's call and its row; and the export's table, statement, plate and figure. Since S34b
// a reader's set's own line at the end of both statements (L77), a set's frame (L80) and the sentence a small scope's
// markers add to the figure (L81). Since S38a the volume a capture stops in, each volume by its short citation, and the
// frame, which counts what the figure shows. With them every word the server writes and copy.ts holds, under the app's
// key, those that speak of a device in a server's words beside the app's. A pin move that changes one fails here until
// the web follows it.

import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct SemanticMapToolsMirrorParityTests {
    static let view = "Semantic/Map/SemanticMapSpikeView.swift"
    static let mapCopy = "Semantic/Map/SemanticMapCopy.swift"
    static let mapExport = "kit:FRUSCoreKit/Semantic/SemanticMapExport.swift"
    static let figureExport = "Analytics/Export/AnalyticsFigureExport.swift"
    static let delivery = "Analytics/Export/AnalyticsExportDelivery.swift"
    static let chip = "Provenance/ProvenanceChip.swift"
    static let source = "kit:FRUSCoreKit/Provenance/ProvenanceSource.swift"
    static let count = "kit:FRUSCoreKit/Models/CountCopy.swift"
    static let rules = "web:analytics/semanticMapRules.ts"
    static let map = "web:analytics/SemanticMap.tsx"
    static let cards = "web:analytics/SemanticMapCards.tsx"
    static let screen = "web:analytics/SemanticAnalyticsScreen.tsx"
    static let figure = "web:analytics/semanticMapFigure.ts"
    static let tools = "Sources/FRUSLightAPI/SemanticMapTools.swift"
    static let reading = "Sources/FRUSLightAPI/SemanticMapReading.swift"
    static let renderer = "Semantic/Map/SemanticMapRenderer.swift"
    static let copy = "web:copy.ts"
    static let styles = "web:styles/app.css"

    @Test func theLassoIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // The stroke thinned as it is drawn, at four points on both axes.
            (Self.view, #"""
             if let last = lassoPath.last,
                abs(last.x - point.x) < 4, abs(last.y - point.y) < 4 { return }
             lassoPath.append(point)
             """#,
             Self.rules, #"""
             if (last && Math.abs(last[0] - point[0]) < lassoStep && Math.abs(last[1] - point[1]) < lassoStep) return [...path];
             return [...path, point];
             """#),
            (Self.view, #"abs(last.x - point.x) < 4"#, Self.rules, #"export const lassoStep = 4;"#),
            // Drawn closed, since what it holds is decided against the closed shape.
            (Self.view, #"path.addLines(model.lassoPath) path.closeSubpath()"#, Self.map, #"<polygon points={lassoPath.map(([x, y]) => `${x},${y}`).join(' ')} />"#),
            // A path of fewer than three points closes no lasso.
            (Self.view, #"guard let map = BundledSemanticMap.vectors, let index, lassoPath.count >= 3 else {"#,
             Self.map, #"if (event.type !== 'pointerup' || press.current?.moved !== true || stroke.points.length < 3) return;"#),
            (Self.view, #"guard let map = BundledSemanticMap.vectors, let index, lassoPath.count >= 3 else {"#,
             Self.tools, #"guard polygon.count >= 3 else { return (nil, mask) }"#),
            // The scan of the positions drawn, under the scope, at the capture's cap, and the kit's capture of it.
            (Self.view, #"""
             let found = SemanticMapPicking.rows(
                 inside: lassoPath, positions: positions, camera: camera, size: size,
                 limit: SemanticMapPicking.corpusCaptureLimit,
                 scopeMask: scope?.flags)
             """#,
             Self.tools, #"""
             let found = SemanticMapPicking.rows(insideGrid: polygon, positions: positions,
                                                 limit: SemanticMapPicking.corpusCaptureLimit, scopeMask: mask.mask?.flags)
             """#),
            (Self.view, #"""
             lassoResult = SemanticMapCapture.lasso(
                 rows: found.rows, total: found.total, isScoped: scope != nil,
                 map: map, index: index, clusters: clusters)
             """#,
             Self.tools, #"""
             return SemanticMapCapture.lasso(rows: found.rows, total: found.total, isScoped: mask.mask != nil,
                                             map: plane.map.vectors, index: plane.index, clusters: plane.clusters)
             """#),
            // The view's point turned into the grid's (`unproject`), as the browser's lasso is sent in it.
            (Self.view, #"inside: lassoPath, positions: positions, camera: camera, size: size,"#,
             Self.map, #"onLasso?.(stroke.points.map(([x, y]) => gridPoint(latest.current, view, x, y)));"#),
            // A scope drops the lasso, as it drops the selection; the toggle drops it too.
            (Self.view, #"selection = nil lassoResult = nil renderer?.setScopeFlags(scope?.flags ?? [])"#,
             Self.screen, #"setCards((current) => ({ region: current.region })); setShowFailure(undefined); setLasso(undefined);"#),
            (Self.view, #".onChange(of: isLassoing) { _, _ in model.clearLasso()"#,
             Self.screen, #"setLassoing((on) => !on); setLasso(undefined);"#),
            // Its card: the count or that nothing in scope is there, the regions, the model's chip, the cap, the coverage
            // and the save, offered for a capture that holds something.
            (Self.view, #"""
             Text(verbatim: result.total == 0
                  ? String(localized: "semanticMap.lasso.emptyInScope",
                           defaultValue: "Nothing in scope here")
                  : Self.documentCount(result.total))
             """#,
             Self.cards, #"<h2 id={heading}>{empty ? words.lasso.emptyInScope : words.lasso.documents(capture.total)}</h2>"#),
            (Self.view, #"Text(verbatim: result.regionNames.joined(separator: " · "))"#,
             Self.cards, #"{capture.regionNames.length > 0 && <p className="semantic-card-region">{capture.regionNames.join(' · ')}</p>}"#),
            (Self.view, #"if result.total > 0 { ProvenanceChip(source: .appModel) }"#, Self.cards, #"{!empty && <ProvenanceChip source="appModel" />}"#),
            (Self.view, #"""
             if result.isTruncated {
                 // Say it before the corpus is made, not only in its provenance afterwards.
                 Text(verbatim: SemanticMapCopy.lassoCutShort(result, volumeName: volumeName))
             """#,
             Self.cards, #"""
             {onSave && capture.stopsIn !== undefined && (
               <p className="semantic-card-absent">{onePeriod(words.lasso.truncated(capture.kept, capture.total, capture.stopsIn))}</p>
             )}
             """#),
            (Self.view, #".foregroundStyle(StatusLineStyle(isWarning: !coverage(for: result).isComplete))"#,
             Self.cards, #"<p className={capture.coverage.isComplete ? 'semantic-card-note' : 'semantic-card-absent'}>"#),
            // The volume a capture stops in is its last document's, by its short citation, which the server names, for a
            // capture that leaves some out; a citation that ends in a period of its own takes no second one.
            (Self.mapCopy, #"let volumeID = capture.documentKeys.last.flatMap { $0.split(separator: "/", maxSplits: 1).first }.map(String.init) ?? """#,
             Self.reading, #"""
             guard capture.isTruncated, let last = capture.documentKeys.last, let key = SemanticMapReveal.documentKey(last) else { return nil }
             return volumeName(key.volumeID)
             """#),
            (Self.view, #"ReaderCopy.volumeName(volumeID, entry: appState.manifestStore.entry(forVolumeId: volumeID))"#,
             Self.reading, #"ReaderCopy.volumeName(volumeId, entry: resources.volume(volumeId))"#),
            (Self.mapCopy, #"return sentence.replacingOccurrences(of: ".. ", with: ". ").replacingOccurrences(of: "..", with: ".")"#,
             Self.rules, #"return sentence.replaceAll('.. ', '. ').replaceAll('..', '.');"#),
            (Self.view, #"if result.total == 0 { EmptyView() } else if let saved = savedCorpusName {"#,
             Self.cards, #"{!empty && onSave && ( saved ? ("#),
            // The coverage the card says is the resolver's, over the volumes served.
            (Self.view, #"WorkingCorpusResolver(indexedVolumeIds: appState.indexedVolumeIds)"#,
             Self.tools, #"CorpusCoverage(WorkingCorpusResolver(indexedVolumeIds: $0.indexedVolumeIds).resolve(documentKeys: capture.documentKeys))"#),
        ])
    }

    @Test func theSavesAreTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.view, #"""
             let name = SemanticMapCapture.corpusName(regionNames: result.regionNames,
                                                      stamp: SemanticMapCapture.stamp(for: Date()))
             """#,
             Self.tools, #"""
             let name = SemanticMapCapture.corpusName(
                 regionNames: capture.regionNames,
                 stamp: SemanticMapCapture.stamp(for: time, locale: SearchItem.locale, timeZone: timeZone))
             """#),
            (Self.view, #"""
             sourceQuery: nil,
             """#, Self.tools, #"sourceQuery: nil,"#),
            // Described by what the map was showing, in the words the figure's plate names a scope by.
            (Self.view, #"sourceDescription: SemanticMapCapture.sourceDescription(scope: plateScope),"#,
             Self.tools, #"sourceDescription: SemanticMapCapture.sourceDescription(scope: scope.plateScope, locale: SearchItem.locale),"#),
            (Self.view, #"""
             indexedVolumeCountAtCapture: appState.indexedVolumeIds.count,
             wasTruncatedAtCapture: result.isTruncated,
             totalMatchCountAtCapture: result.total)
             """#,
             Self.tools, #"""
             indexedVolumeCountAtCapture: served?.indexedVolumeIds.count ?? 0,
             wasTruncatedAtCapture: capture.isTruncated, totalMatchCountAtCapture: capture.total,
             """#),
            // A region's capture, the kit's under the scope, saved by the same path.
            (Self.view, #"return SemanticMapCapture.region(region, map: map, index: index, scopeMask: scope?.flags)"#,
             Self.tools, #"SemanticMapCapture.region(cluster, map: plane.map.vectors, index: plane.index, scopeMask: mask.mask?.flags)"#),
            (Self.view, #"if let capture = model.regionCapture() { savedRegionCorpusName = saveWorkingCorpus(capture)"#,
             Self.cards, #"setSaved(await saveRegionCorpus(editor, region, layout, scope));"#),
            // The card's line once saved, in place of its button, its period inside the name's quotation marks, and the cap's
            // beside it, with the volume the corpus stops in.
            (Self.view, #"""
             if let saved = savedRegionCorpusName {
                 Text(SemanticMapPlateScope.insideQuotes(String(
                     format: String(localized: "semanticMap.region.saved %@",
             """#,
             Self.cards, #"{saved ? ( <p ref={savedLine} tabIndex={-1} className="semantic-card-note"> {insideQuotes(words.regionSave.saved(saved.name))}"#),
            (Self.view, #"Text(SemanticMapCopy.regionCutShort(truncated, volumeName: volumeName))"#,
             Self.cards, #"{onePeriod(words.regionSave.truncated(saved.documentCount, saved.totalMatchCountAtCapture, answer.stopsIn))}"#),
            // A new region is a new capture: the card is made again, its line with it.
            (Self.view, #".onChange(of: region.id) { _, _ in savedRegionCorpusName = nil regionCaptureTruncation = nil }"#,
             Self.screen, #"key={`${cards.region}|${chosen}`}"#),
        ])
    }

    @Test func theAxisIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // A pole set clears the last notice; a refusal lets the end just set go and says why; Reset clears both.
            (Self.view, #"if isPositive { poles.positive = volumeID } else { poles.negative = volumeID } axisNotice = nil"#,
             Self.screen, #"const next: Poles = positive ? { ...poles, positive: pole } : { ...poles, negative: pole }; const serial = ++poleSerial.current; setNotice(undefined);"#),
            (Self.view, #"""
             case .refused(let refusal):
                 if isPositive { poles.positive = nil } else { poles.negative = nil }
                 axisNotice = refusal.notice
             """#,
             Self.screen, #"""
             if (answer.refusal) {
               setPoles(positive ? { negative: { volume: ends.from, name: answer.fromName } } : { positive: { volume: ends.to, name: answer.toName } });
               setNotice(answer.refusal.notice);
             """#),
            (Self.view, #"switch SemanticMapPoles.resolve(negative: poles.negative, positive: poles.positive,"#,
             Self.tools, #"let resolution = SemanticMapPoles.resolve(negative: from, positive: to, isReady: true) { volume in"#),
            (Self.view, #"return SemanticAxis.centroid(forVolume: volumeID, index: index, corpus: vectors)"#,
             Self.tools, #"SemanticAxis.centroid(forVolume: volume, index: index, corpus: corpus)"#),
            (Self.view, #"poles = (nil, nil) requestedPoles = (nil, nil) axisNotice = nil"#, Self.screen, #"setPoles({}); setNotice(undefined);"#),
            // The layout, each document at its own date (the app's L179, PLAN's S42b), which the series maps' files hold; and
            // where they are refused, the middle of the years its volume covers.
            (Self.view, #"""
             let layout = if let dates = sliceDates.days() {
                 SemanticMapSlice.layout(along: axis, map: map, corpus: vectors, dates: dates)
             } else {
                 SemanticMapSlice.layout(along: axis, map: map, index: index, corpus: vectors, yearForVolume: yearForVolume)
             }
             """#,
             Self.tools, #"""
             let layout = if let dates {
                 SemanticMapSlice.layout(along: axis, map: plane.map.vectors, corpus: corpus, dates: dates)
             } else {
             """#),
            (Self.view, #"SemanticMapSlice.layout(along: axis, map: map, index: index, corpus: vectors, yearForVolume: yearForVolume)"#,
             Self.tools, #"SemanticMapSlice.layout(along: axis, map: plane.map.vectors, index: index, corpus: corpus, yearForVolume: yearForVolume)"#),
            (Self.view, #"days: { BundledSeriesMaps.maps?.dates })"#,
             Self.tools, #"let dates = try? await reading.series.loaded().get().maps.dates"#),
            (Self.view, #"SemanticMapVolumes.coverageYear(of: appState.manifestStore.entry(forVolumeId: volumeID))"#,
             Self.tools, #"yearForVolume: { SemanticMapVolumes.coverageYear(of: resources.volume($0)) })"#),
            // Only a complete axis travels in the request, as the address carries both poles or neither.
            (Self.view, #"axisNegativeVolumeID: model.slice != nil ? model.poles.negative : nil,"#,
             Self.rules, #"if (from !== undefined && to !== undefined) { search.from = from; search.to = to; }"#),
            // The point card: what a slice adds, until one is drawn; the two poles, the high end once the low is set;
            // then the nearest, then Open Document.
            (Self.view, #"if model.slice == nil { Text(String( localized: "semanticMap.axis.whatItAdds","#,
             Self.cards, #"{!poles.sliced && <p className="semantic-card-note">{words.axis.whatItAdds}</p>}"#),
            (Self.view, #".disabled(model.poles.negative == nil)"#, Self.cards, #"<HeldButton type="button" off={!poles.canSetTo} onClick={poles.onTo}>"#),
            (Self.view, #".disabled(model.poles.negative == nil)"#, Self.screen, #"canSetTo: poles.negative !== undefined,"#),
            (Self.view, #"model.setPole(volumeID: selection.volumeID, isPositive: false,"#, Self.screen, #"onFrom: () => void setPole({ volume: point.volumeId, name: point.volumeName }, false),"#),
            (Self.view, #"model.setPole(volumeID: selection.volumeID, isPositive: true,"#, Self.screen, #"onTo: () => void setPole({ volume: point.volumeId, name: point.volumeName }, true),"#),
            (Self.view, #"nearestSection(for: selection) if selection.isDownloaded { openButton(for: selection)"#,
             Self.cards, #"{onShow && <Nearest key={`${point.volumeId}/${point.documentId}`} point={point} onShow={onShow} />} {point.served ? ("#),
            // The axis's card: the slice's two ends with the way back, or the one pole set, and the notice; each volume by its
            // short citation, whole, since each stands alone, which the server names.
            (Self.view, #"Text(verbatim: "\(volumeName(slice.negativeLabel)) → \(volumeName(slice.positiveLabel))")"#,
             Self.cards, #"<p className="semantic-card-ids">{words.axis.poles(slice.from, slice.to)}</p>"#),
            (Self.view, #"Text(verbatim: "\(volumeName(slice.negativeLabel)) → \(volumeName(slice.positiveLabel))")"#,
             Self.tools, #"let (fromName, toName) = (reading.volumeName(from), reading.volumeName(to))"#),
            (Self.view, #"Text(verbatim: volumeName(pole))"#, Self.screen, #"pole={pole && (pole.name ?? pole.volume)}"#),
            (Self.view, #"} else if let pole = model.poles.negative ?? model.poles.positive {"#, Self.screen, #"const pole = sliced || laying || (named && !addressRefusal) ? undefined : (poles.negative ?? poles.positive);"#),
            // The slice's scale: each tick's year at its row on the left edge while in view; the poles at the ends, side by side
            // along the foot, half the width each and at most two lines; and the undated volumes' row.
            (Self.view, #"SemanticMapLabelLayout.project( SIMD2<Float>(-extent, y), camera: model.camera, size: proxy.size)"#,
             Self.map, #"const y = viewPoint(camera, size, [-gridExtent, tick.y])[1];"#),
            (Self.view, #"if at.y > 8, at.y < proxy.size.height - 8 {"#, Self.map, #"const inView = (y: number) => y > 8 && y < size.height - 8;"#),
            (Self.view, #".position(x: 24, y: at.y)"#, Self.map, #"style={{ left: '24px', top: `${y}px` }}"#),
            (Self.view, #"""
             HStack(alignment: .bottom, spacing: 12) {
                 Text(verbatim: "← \(volumeName(slice.negativeLabel))")
                     .frame(maxWidth: .infinity, alignment: .leading)
                 Text(verbatim: "\(volumeName(slice.positiveLabel)) →")
                     .multilineTextAlignment(.trailing)
                     .frame(maxWidth: .infinity, alignment: .trailing)
             }
             .font(.caption2.weight(.medium))
             .lineLimit(2)
             """#,
             Self.map, #"""
               <span className="semantic-slice-pole">{words.axis.low(slice.from)}</span>
               <span className="semantic-slice-pole">{words.axis.high(slice.to)}</span>
             </span>
             """#),
            (Self.view, #".padding(.horizontal, 12) .padding(.bottom, 6) .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)"#,
             Self.styles, #".semantic-slice-poles { position: absolute; inset: auto 12px 6px; display: flex; gap: 12px; align-items: flex-end; }"#),
            (Self.view, #"Text(verbatim: "← \(volumeName(slice.negativeLabel))") .frame(maxWidth: .infinity, alignment: .leading)"#,
             Self.styles, #".semantic-slice-pole { display: -webkit-box; flex: 1 1 0; min-width: 0;"#),
            (Self.view, #".font(.caption2.weight(.medium)) .lineLimit(2) .foregroundStyle(.white.opacity(0.85))"#,
             Self.styles, #"-webkit-line-clamp: 2; line-clamp: 2; color: rgba(255, 255, 255, 0.85); font-weight: 500;"#),
            // The strip's label. A slice of the documents' own dates names what it holds there (`stripContents`), over the
            // strip's middle, in the ticks' color; the web's stands over the two volumes' names besides, where the app's keeps
            // clear of its axis card, which the web's page has under the map. One of their volumes' years has the undated alone.
            (Self.view, #"if let holds = SemanticMapSlice.stripContents(scale) { let above = gutterAt.y - 14"#,
             Self.tools, #"let strip = SemanticMapSlice.stripContents(scale, locale: SearchItem.locale)"#),
            (Self.view, #"if let holds = SemanticMapSlice.stripContents(scale) { let above = gutterAt.y - 14"#,
             Self.map, #"const above = gutter === undefined ? undefined : gutter - 14;"#),
            (Self.view, #"SIMD2<Float>(0, SemanticMapModel.sliceGutterY * extent),"#,
             Self.map, #"viewPoint(camera, size, [0, slice.gutterY]);"#),
            (Self.view, #"if above > 8, above < proxy.size.height - 8 { Text(verbatim: holds) .font(.caption2) .foregroundStyle(.white.opacity(0.7))"#,
             Self.map, #"{slice.strip !== undefined && above !== undefined && inView(above) && ("#),
            (Self.view, #"if above > 8, above < proxy.size.height - 8 { Text(verbatim: holds) .font(.caption2) .foregroundStyle(.white.opacity(0.7))"#,
             Self.styles, #".semantic-slice-tick, .semantic-slice-strip { color: rgba(255, 255, 255, 0.7);"#),
            (Self.view, #"} else if scale.undatedCount > 0, gutterAt.y > 8, gutterAt.y < proxy.size.height - 8 {"#,
             Self.map, #"{slice.strip === undefined && slice.undatedCount > 0 && gutter !== undefined && inView(gutter) && ("#),
            (Self.view, #".position(x: 44, y: gutterAt.y)"#, Self.map, #"style={{ left: '44px', top: `${gutter}px` }}"#),
            // The names are drawn on the map alone; a tap on one is a slice's no more.
            (Self.view, #"let labels = model.slice == nil ? SemanticMapLabelLayout.labels("#, Self.screen, #"names={!sliced}"#),
            (Self.view, #"guard slice == nil else { return nil }"#, Self.map, #"enabled: names && settled !== undefined,"#),
            // A slice's frame is fitted to its own grid (`frameAll(extent:)`).
            (Self.view, #"renderer.frameAll(extent: Float(SemanticAxis.sliceExtent))"#, Self.map, #"setCamera(fitCamera(gridExtent));"#),
            // The caveat under the map is the slice's on a slice, its two volumes named as a sentence names them, the second
            // without the names the first has given.
            (Self.view, #"if let names = sliceNames {"#,
             Self.screen, #"<p className="semantic-map-caveat">{sliced?.answer.caveat ?? words.caveat}</p>"#),
            (Self.view, #"SemanticMapSlice.caveat(from: names.from, to: names.to, height: model.sliceScale?.height ?? .volumeYears),"#,
             Self.tools, #"caveat: SemanticMapSlice.caveat(from: ends.from, to: ends.to, height: scale.height),"#),
            (Self.view, #"""
             SemanticMapExport.sliceVolumeNames(
                 negative: ($0.negativeLabel, appState.manifestStore.entry(forVolumeId: $0.negativeLabel)),
                 positive: ($0.positiveLabel, appState.manifestStore.entry(forVolumeId: $0.positiveLabel)))
             """#,
             Self.tools, #"SemanticMapExport.sliceVolumeNames(negative: (from, resources.volume(from)), positive: (to, resources.volume(to)))"#),
            // What the axis's card says as a slice is laid out is the web's own, for a screen reader, and closes the first
            // volume's name before "to" as the kit closes it before "toward" (answer 382).
            (Self.mapExport, #"public static func closed(_ name: String) -> String { name.contains(", ") ? name + "," : name }"#,
             Self.copy, #"laid: (from: string, to: string) => `Laid out from ${from.includes(', ') ? `${from},` : from} to ${to}.`,"#),
        ])
    }

    @Test func nearestInMeaningIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.view, #"""
             let pool = try? await SemanticSimilarityGenerator().candidates(
                 for: DocumentKey(volumeId: selection.volumeID, documentId: selection.documentID),
                 anchorYear: nil,
                 limit: Self.nearestCount,
             """#,
             Self.tools, #"let pool = try await semantic.source.candidates(for: anchor, anchorYear: nil, limit: nearestCount, scopeVolumeIds: nil)"#),
            // Unscoped, with each match file it is short of on record: the app's to ask for it, and the server's to say why
            // there are none, since it downloads none.
            (Self.view, #"""
             // Unscoped on purpose: a map scope narrows what is DRAWN, and a reader asking what a
             // document is nearest to is asking about the corpus, not about their current view.
             scopeVolumeIds: nil,
             """#,
             Self.tools, #"scopeVolumeIds: nil)"#),
            (Self.view, #"requestShard: { requests.add($0) }) else { return }"#, Self.tools, #"return (pool, semantic.missingShards)"#),
            (Self.view, #"static let nearestCount = 10"#, Self.tools, #"static let nearestCount = 10"#),
            (Self.view, #"Text(verbatim: candidate.record.header)"#, Self.tools, #": candidate.record.header,"#),
            (Self.view, #"Int64((candidate.strength * 100).rounded())))"#, Self.tools, #"score: candidate.strength, percent: Int((candidate.strength * 100).rounded()))"#),
            (Self.view, #"model.reveal(documentKey: "\(candidate.key.volumeId)/\(candidate.key.documentId)","#,
             Self.cards, #"<button type="button" className="link-button" data-key={key} onClick={() => onShow(key)}>"#),
            // With nothing to list, why, under the list's name, since the sentence says "this list": no volume indexed, or a
            // match file that isn't here. Where neither is so, nothing.
            (Self.view, #"} else if let absence = neighboursAbsence, neighboursAnchor == selection.row {"#,
             Self.cards, #"if (answer && answer.neighbours.length === 0 && answer.empty === undefined) return null;"#),
            (Self.view, #"""
             // The sentence says "this list", so it stands under the list's name.
             nearestHeader
             Text(AttributedString(markdownBody: SemanticMapNearest.text(absence)))
             """#,
             Self.cards, #"""
             // The sentence says "this list", so it stands under the list's name.
             <>
               <h3 id={heading}>{words.nearest.header}</h3>
               <p className="semantic-card-note">{answer?.empty === 'noIndex' ? words.nearest.noIndex : words.nearest.noShard}</p>
             </>
             """#),
            (Self.mapCopy, #"""
             if indexedVolumes == 0 { return .nothingIndexed }
             guard !wanted.isEmpty else { return nil }
             return underWay.isEmpty ? .filesMissing : .downloading
             """#,
             Self.tools, #"""
             let empty: String? = !neighbours.isEmpty ? nil
                 : served.indexedVolumeIds.isEmpty ? "noIndex"
                 : missing.isEmpty ? nil : "noShard"
             """#),
        ])
    }

    @Test func theExportIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // Every region with a document in the scope, however few, as the page's table has them.
            (Self.view, #"let clusters = model.listedClusters let table = SemanticMapExport.regionsTable(clusters: clusters)"#,
             Self.tools, #"let table = SemanticMapExport.regionsTable(clusters: SemanticMapLabelLayout.listedClusters(plane.clusters, scope: mask.mask))"#),
            // The statement's counts, and after them a scope's own line (`scopeDescription`): a reader's set's since
            // FRUS-Explorer#2123 (L77), which S34b brought, and a president's term's since FRUS-Explorer#2163 (L97), which
            // S34d brought. A scope of volumes has no line of its own, its count being the statement's (`exportSentence`
            // is nil).
            (Self.view, #"""
             scopedDocumentCount: model.scope?.documentCount,
             lens: lens,
             indexedVolumeCount: appState.indexedVolumeIds.count,
             """#,
             Self.tools, #"scopedDocumentCount: mask.mask?.documentCount, lens: lens, indexedVolumeCount: served.count,"#),
            (Self.view, #"""
             indexedVolumeCount: appState.indexedVolumeIds.count,
             // L77: a set's scope says in the file what its caption says on screen; L97: and so does a term's.
             scopeDescription: scopeExportSentence)
             exportBox.deliver(table, provenance)
             """#,
             Self.tools, #"""
             indexedVolumeCount: served.count,
             // L77: a set's scope says in the file what its caption says on screen; L97: and so does a term's.
             scopeDescription: mask.exportSentence, place: .server, locale: SearchItem.locale)
             return (table, provenance)
             """#),
            // The sentence is the one the caption says: the kit's summary of the set's reading under its mask, or since
            // S34d the term's (L97), the set's first. The app's third, a range of dates' (its L179), the web leaves for later
            // with the range itself (PLAN's S38a).
            (Self.view, #"private var scopeExportSentence: String? { readerSetScopeSentence ?? termScopeSentence ?? dateRangeScopeSentence }"#,
             Self.reading, #"""
             var exportSentence: String? {
                 guard let mask else { return nil }
                 if let set { return SemanticMapSets.summary(set.reading, mask: mask) }
                 if let term { return SemanticMapColouring.scopeSummary(term: term.term, mask: mask, locale: SearchItem.locale) }
                 return nil
             }
             """#),
            (Self.view, #"let mapPoints = CGSize(width: AnalyticsFigureExporter.defaultWidth - 56, height: 900)"#,
             Self.tools, #"static let plateWidth: CGFloat = 1_200 - 56 static let plateHeight: CGFloat = 900"#),
            (Self.figureExport, #"static let defaultWidth: CGFloat = 1200"#, Self.tools, #"static let plateWidth: CGFloat = 1_200 - 56"#),
            (Self.figureExport, #"static let scale: CGFloat = 2"#, Self.figure, #"export const figureScale = 2;"#),
            (Self.view, #"""
             let labels = model.slice == nil
                 ? SemanticMapLabelLayout.labels(
                     for: model.labelledClusters, camera: model.camera, size: mapPoints)
                 : []
             """#,
             Self.tools, #"""
             let labels = slice == nil
                 ? SemanticMapLabelLayout.labels(for: SemanticMapLabelLayout.labelledClusters(plane.clusters, scope: mask.mask),
                                                 camera: camera, size: size)
                 : []
             """#),
            // The figure's frame, over the points drawn, a slice's while one is, so that the figure says how much of them and
            // of the scope it shows (FRUS-Explorer#2213).
            (Self.view, #"""
             let frame = SemanticMapExport.FigureFrame(camera: model.camera, size: mapPoints,
                                                       labelledRegionCount: labels.count,
                                                       positions: model.positions, scopeFlags: model.scope?.flags)
             """#,
             Self.tools, #"""
             let named = labels.count
             let frame = try await Blocking.run {
                 SemanticMapExport.FigureFrame(camera: camera, size: size, labelledRegionCount: named, positions: positions, scopeFlags: flags)
             }
             """#),
            (Self.view, #"""
             frame: frame,
             scopeDescription: scopeExportSentence, plateScope: plateScope)
             """#,
             Self.tools, #"""
             frame: frame,
             scopeDescription: mask.exportSentence, plateScope: mask.plateScope, place: .server, locale: SearchItem.locale)
             """#),
            // Row Copy-5: a slice's two volumes, each by its short citation as the catalogue gives it (row 1.1's copy pass,
            // answer 382), as its caveat names them (`theAxisIsTheApps`); the kit writes the slice's plate and its method's
            // lead sentence, which say what up and down is by the slice's scale.
            (Self.view, #"slice: sliceNames,"#, Self.tools, #"slice: slice.map { sliceNames(from: $0.from, to: $0.to) },"#),
            (Self.view, #"sliceScale: model.sliceScale,"#, Self.tools, #"sliceScale: slice?.layout.scale,"#),
            // What the plate calls the scope (row Copy-3): a set by its kind and name; a president's term (L97), since
            // S34d the web's too, with the successor whose first day ends it; or a scope of volumes by the bar's label and
            // its volumes on the map.
            (Self.view, #"""
             if let kind = scopeRecord?.kind, let scopeLabel {
                 return .set(kind, name: scopeLabel)
             }
             """#,
             Self.reading, #"if let set, let label { return .set(set.kind, name: label) }"#),
            (Self.view, #"""
             if scopeRecord == nil, let term = model.scopeTerm {
                 let profiles = appState.administrationProfilesStore.index?.administrations ?? []
                 return .term(term, successor: SemanticMapPlateScope.successor(of: term.administrationID, in: profiles))
             }
             """#,
             Self.reading, #"if let term { return .term(term.term, successor: term.successor) }"#),
            (Self.view, #"return .term(term, successor: SemanticMapPlateScope.successor(of: term.administrationID, in: profiles))"#,
             Self.reading, #"term: (term, SemanticMapPlateScope.successor(of: id, in: profiles)),"#),
            // L97: a term's own line, the kit's, in the caption and every export, after a set's; and a term whose dates
            // cannot be read scopes the map by its volumes, whole, as before.
            (Self.view, #"""
             guard scopeRecord == nil, let term = model.scopeTerm, let scope = model.scope else { return nil }
             return SemanticMapColouring.scopeSummary(term: term, mask: scope)
             """#,
             Self.reading, #"if let term { return SemanticMapColouring.scopeSummary(term: term.term, mask: mask, locale: SearchItem.locale) }"#),
            (Self.view, #"readerSetScopeSentence ?? termScopeSentence"#,
             Self.reading, #"if let set { return SemanticMapSets.summary(set.reading, mask: mask) }"#),
            (Self.view, #"""
             guard let term = SemanticMapTerm(profile: profile) else {
                 applyScope(ids, label: profile.president)
                 return
             }
             """#,
             Self.reading, #"guard let profile = profiles.first(where: { $0.id == id }), let term = SemanticMapTerm(profile: profile),"#),
            (Self.view, #"return .volumes(name: scopeLabel, volumeCount: scope.volumeCount)"#,
             Self.reading, #"return .volumes(name: label, volumeCount: mask.volumeCount)"#),
            // L81: a small scope's markers are drawn larger than the points, and the figure says so in sentences of its
            // own, the kit's, over the rows the figure draws, where it shows any of them: in the method, and on the plate
            // after the scope's sentence.
            (Self.view, #"""
             if let markers = SemanticMapMarkers.figureCaveat(markedDocumentCount: marked) {
                 provenance.extraCaveats.append(markers)
             }
             """#,
             Self.tools, #"""
             if let markers = SemanticMapMarkers.figureCaveat(markedDocumentCount: marked, locale: SearchItem.locale) {
                 provenance.extraCaveats.append(markers)
             }
             """#),
            (Self.view, #"""
             if let markers = SemanticMapMarkers.plateSentence(markedDocumentCount: marked) {
                 provenance.plate?.scope.append(markers)
             }
             """#,
             Self.tools, #"""
             if let markers = SemanticMapMarkers.plateSentence(markedDocumentCount: marked) {
                 provenance.plate?.scope.append(markers)
             }
             """#),
            (Self.view, #"""
             renderer?.setMarkers(rows: SemanticMapMarkers.rows(scopeFlags: scope?.flags ?? []))
             markedDocumentCount = renderer?.uploadedMarkerCount ?? 0
             """#,
             Self.tools, #"SemanticMapMarkers.rows(scopeFlags: flags ?? []).count"#),
            (Self.view, #"let marked = SemanticMapMarkers.explainedCount(model.markedDocumentCount, in: frame)"#,
             Self.tools, #"let marked = SemanticMapMarkers.explainedCount(SemanticMapMarkers.rows(scopeFlags: flags ?? []).count, in: frame)"#),
            // The figure's short plate, which the app's figure prints in place of the method block since Copy-3, and which
            // the web's prints since S37a (FRUS-Explorer#2191): it sends the reader to the method in the image's metadata,
            // which each figure's file holds, as the app's `AnalyticsFigureMetadata` writes it (decision 633).
            (Self.figureExport, #"kCGImagePropertyPNGDescription as String: method,"#,
             "web:analytics/figureFile.ts", #"['Description', file.method],"#),
            // The plate, the points drawn again at the raster's size, its names over it in the app's white.
            (Self.view, #"pixelSize: CGSize(width: mapPoints.width * scale, height: mapPoints.height * scale),"#,
             Self.figure, #"canvas.width = figure.width * figureScale; canvas.height = figure.height * figureScale;"#),
            (Self.view, #"Text(label.text) .font(.caption2.weight(.medium)) .foregroundStyle(.white)"#,
             Self.figure, #"mark: { type: 'text', fontSize: 11, fontWeight: 500, color: '#ffffff' },"#),
            // Each point the share of the plate's height that it is of the screen's.
            (Self.renderer, #"pointSize: pointSize * Float(height) / Float(max(1, drawablePixelSize.height)),"#,
             Self.figure, #"return (pointSize * height) / Math.max(1, screenHeight);"#),
        ])
    }

    /// A set's frame (L80, FRUS-Explorer#2128): the kit's camera over the scope's documents in the layout drawn, the
    /// plane's whole extent or a slice's, paid once their documents have a place there, and none for a set with none.
    @Test func aSetsFrameIsTheApps() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.view, #"""
             guard owesScopeFrame, isLoaded, let flags = scope?.flags,
                   let framed = SemanticMapFraming.camera(positions: positions, scopeFlags: flags,
                                                          wholeExtent: layoutExtent) else { return }
             """#,
             Self.tools, #"""
             guard let flags = mask.mask?.flags else { return SemanticMapFrameAnswer(camera: nil) }
             let positions = slice?.layout.positions ?? plane.positions
             let whole = Float(slice == nil ? plane.map.vectors.gridExtent : SemanticAxis.sliceExtent)
             let camera = try await Blocking.run {
                 SemanticMapFraming.camera(positions: positions, scopeFlags: flags, wholeExtent: whole)
             }
             """#),
            (Self.view, #"""
             slice == nil
                 ? Float(BundledSemanticMap.vectors?.gridExtent ?? SemanticAxis.sliceExtent)
                 : Float(SemanticAxis.sliceExtent)
             """#,
             Self.tools, #"let whole = Float(slice == nil ? plane.map.vectors.gridExtent : SemanticAxis.sliceExtent)"#),
            // Owed at a set's choice, and dropped by what moves the camera first or by a scope of another kind.
            (Self.view, #"model.requestScopeFrame()"#,
             Self.screen, #"setOwed(value.startsWith(setValue) ? { scope: value, layout: layoutKey } : undefined);"#),
            (Self.view, #"case .volumes, .term, .dates: owesScopeFrame = false"#,
             Self.screen, #"setOwed(value.startsWith(setValue) ? { scope: value, layout: layoutKey } : undefined);"#),
            (Self.view, #"private func moveCamera(to target: SemanticMapCamera) {"#,
             Self.screen, #"function dropMapFrame() { setOwed(undefined); setFocus(undefined); }"#),
            (Self.view, #"private func moveCamera(to target: SemanticMapCamera) {"#, Self.screen, #"onMove={dropMapFrame}"#),
        ])
    }

    @Test func theWordsAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let view = try sources.app(Self.view)
        let mapCopy = try sources.app(Self.mapCopy)
        let delivery = try sources.app(Self.delivery)
        let chip = try sources.app(Self.chip)
        let source = try sources.app(String(Self.source.dropFirst("kit:".count)))
        let count = try sources.app(String(Self.count.dropFirst("kit:".count)))
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let block = try NoteViewParityTests.block("semanticAnalytics", of: copy)
        let sourcesBlock = try NoteViewParityTests.block("sources", of: copy)
        let tools = try SearchSetParityTests.server(Self.tools)

        for (from, key, words, line) in [
            (view, "semanticMap.lasso", "Lasso", "toggle: 'Lasso',"),
            (view, "semanticMap.lasso.emptyInScope", "Nothing in scope here", "emptyInScope: 'Nothing in scope here',"),
            (view, "semanticMap.lasso.dismiss", "Dismiss", "dismiss: 'Dismiss',"),
            (view, "semanticMap.lasso.save", "Save as Working Corpus", "save: 'Save as Working Corpus',"),
            (view, "semanticMap.lasso.emptyInScope.detail",
             "Everything you drew around is outside the current scope. Widen the scope, or draw around the colored documents.",
             "emptyInScopeDetail: 'Everything you drew around is outside the current scope. Widen the scope, or draw around the colored documents.',"),
            (mapCopy, "semanticMap.lasso.cutShort %@ %@ %@",
             "A working corpus can hold %1$@ documents. This one would have the first %1$@ of these %2$@, in order by volume, and stop in %3$@.",
             """
             truncated: (kept: number, total: number, stopsIn: string) =>
               `A working corpus can hold ${kept.toLocaleString('en-US')} documents. This one would have the first ${kept.toLocaleString('en-US')} of these ${total.toLocaleString('en-US')}, in order by volume, and stop in ${stopsIn}.`,
             """),
            (count, "count.documents.one", "%@ document", "documents: (count: number) => (count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`),"),
            (count, "count.documents.many", "%@ documents", "documents: (count: number) => (count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`),"),
            (view, "semanticMap.region.save", "Save as Working Corpus", "save: 'Save as Working Corpus',"),
            (view, "semanticMap.region.saved %@", "Saved as “%@”. Find it under Working Corpora, where it can scope a search.",
             "saved: (name: string) => `Saved as “${name}”. Find it under Working Corpora, where it can scope a search.`,"),
            (mapCopy, "semanticMap.region.saved.cutShort %@ %@ %@",
             "It has the first %1$@ of the region’s %2$@ documents, in order by volume, so it stops in %3$@. A working corpus can hold no more.",
             """
             truncated: (kept: number, total: number, stopsIn: string) =>
               `It has the first ${kept.toLocaleString('en-US')} of the region’s ${total.toLocaleString('en-US')} documents, in order by volume, so it stops in ${stopsIn}. A working corpus can hold no more.`,
             """),
            (view, "semanticMap.axis.title", "Axis", "title: 'Axis',"),
            (view, "semanticMap.axis.clear", "Clear axis and return to the map", "clear: 'Clear axis and return to the map',"),
            (view, "semanticMap.axis.back", "Back to the map", "back: 'Back to the map',"),
            (view, "semanticMap.axis.poleFrom", "Axis: from here", "from: 'Axis: from here',"),
            (view, "semanticMap.axis.poleTo", "…to here", "to: '…to here',"),
            (view, "semanticMap.slice.gutter %lld", "undated (%lld)", "gutter: (count: number) => `undated (${count.toLocaleString('en-US')})`,"),
            (view, "semanticMap.nearest.loading", "Finding nearest documents…", "loading: 'Finding nearest documents…',"),
            (view, "semanticMap.nearest.header", "Nearest in meaning", "header: 'Nearest in meaning',"),
            (view, "semanticMap.nearest.score %lld", "%lld%%", "score: (percent: number) => `${percent}%`,"),
            (view, "semanticMap.export.a11y", "Export map data", "accessibleLabel: 'Export map data',"),
            (delivery, "analytics.export.section.button", "Export", "label: 'Export',"),
            (delivery, "analytics.export.csv", "Chart data (CSV)…", "csv: 'Chart data (CSV)…',"),
            (delivery, "analytics.export.png", "Figure (PNG)…", "png: 'Figure (PNG)…',"),
            (view, "analytics.export.error.render", "The app couldn’t draw the figure. Try again.", "renderError: 'The app couldn’t draw the figure. Try again.',"),
        ] {
            #expect(NoteViewParityTests.writes(from, key, words), "the app writes \(key)")
            #expect(block.contains(NoteViewParityTests.flattened(line)), "copy.ts holds \(line)")
        }
        // The sentence the app's source writes with escapes.
        #expect(NoteViewParityTests.writes(view, "semanticMap.axis.needsSecondPole.v2",
            #"Select a document in a different volume and choose \u{201C}…to here.\u{201D} The map will then display every document in the series by where it falls between your chosen documents’ enclosing volumes."#))
        #expect(block.contains("needsSecondPole: 'Select a document in a different volume and choose “…to here.” The map will then display every document in the series by where it falls between your chosen documents’ enclosing volumes.',"))
        let whatItAdds = "On the map no direction has a meaning. A slice gives one that does: left to right becomes how far each document “leans” between two volumes you pick, with time running up the side. Any two volumes should produce a spread, so read it as a contrast you are interested in investigating — not one the corpus found."
        #expect(NoteViewParityTests.writes(view, "semanticMap.axis.whatItAdds", whatItAdds))
        #expect(block.contains("whatItAdds: '\(whatItAdds)',"))

        // Nearest's sentences that speak of a device's volumes and match files, in a server's words beside the app's: what the
        // list covers, and why it has nothing. A server's volumes are not the reader's to index, and a match file it does not
        // have is not theirs to download, but for the person who runs it to put right. It downloads none, so nothing is said
        // of one on its way, as the app says.
        #expect(NoteViewParityTests.writes(view, "semanticMap.nearest.fence",
            "This list covers only volumes you’ve indexed that have a match file on this device. The series may hold nearer documents."))
        #expect(block.contains("fence: 'This list covers only volumes this server has indexed and has a match file for. The series may hold nearer documents.',"))
        #expect(NoteViewParityTests.writes(mapCopy, "semanticMap.nearest.nothingIndexed",
            "This list compares the volumes you’ve indexed, and there are none on this device yet."))
        #expect(block.contains("noIndex: 'This list compares the volumes this server has indexed, and there are none yet.',"))
        #expect(NoteViewParityTests.writes(mapCopy, "semanticMap.nearest.filesMissing",
            "This list needs match files that aren’t on this device. You can download them under **Match Files**, in Settings → Volumes & Storage."))
        #expect(block.contains("noShard: 'This list needs match files that aren’t on this server. Ask the person who runs it to restart or update it.',"))
        #expect(NoteViewParityTests.writes(mapCopy, "semanticMap.nearest.downloading",
            "The match files this list needs are downloading. It will appear here when they arrive."))
        #expect(!block.contains("downloading"), "nothing of a match file on its way")

        // The figure's title, which the server writes into the kit's statement. A slice's sentence is the kit's since Copy-5
        // (`SemanticMapExport.sliceCaveat`), which the server calls through the statement, so neither the view nor the
        // server words it.
        #expect(NoteViewParityTests.writes(view, "semanticMap.export.figureTitle", "Semantic map"))
        #expect(tools.contains(#"static let figureTitle = "Semantic map""#))
        #expect(!view.contains("semanticMap.export.caveat.slice") && !tools.contains("sliceDescription"))

        // The lasso's chip: the kit's label for the app's model, its tier computed, and the app's spoken words.
        #expect(NoteViewParityTests.writes(source, "provenance.source.model", "This app’s model"))
        #expect(source.contains("case .appWordLists, .appModel: return .computed"))
        #expect(NoteViewParityTests.writes(chip, "provenance.chip.a11y.computed", "Source: computed by this app."))
        #expect(sourcesBlock.contains("appModel: { label: 'This app’s model', tier: 'computed', spoken: 'Source: computed by this app.' },"))
    }
}
