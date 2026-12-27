// Saving from Chronology and the cross-reference graph (PLAN's S34c; the app's L56 and L42, FRUS-Explorer#2051 and
// #2037), over the kit's fixture index imported as an export, and what the server and the browser app mirror of the app,
// held to its source at the pin. A range's question and save through the API are the kit's
// (`ChronologyRangeSave.plan(entries:startISO:endISO:limit:)` over the pipeline's `documentDatesInDateRange`), and so
// are the graph's (`CrossReferenceGraphDisplay.capture(nodes:edges:graph:dateValues:dateWindow:)` over the graph the app's
// view model builds, computed here with a host's own store): every document drawn, its pages left out and counted, a
// brushed range honoured, the kit's sentence where it leaves none, and a visit's seeds with the picker's basis, the kit's
// line over the packet a visit of them derives. The kit writes a brushed range's two days in the process's locale; the
// server writes them in US English, and says this server where a visit's basis in the kit says this device. Mirrored:
// the app's save of each screen, the menus that offer them and when, and every word.

import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSCoreKit
@testable import FRUSLightAPI

@Suite struct CaptureSaveParityTests {
    typealias Host = CrossReferenceGraphParityTests.Host
    typealias Ask = CrossReferenceGraphParityTests.Ask
    typealias Session = CollectionExportParityTests.Session

    static let locale = Locale(identifier: "en_US")
    static let utc = TimeZone(identifier: "UTC")!
    static let served = Set(ParityFixtures.volumes)

    static let chronologyView = "Chronology/ChronologyView.swift"
    static let chronologyModel = "Chronology/ChronologyViewModel.swift"
    static let graphView = "CrossReference/CrossReferenceGraphView.swift"
    static let graphModel = "CrossReference/CrossReferenceGraphViewModel.swift"
    static let referenceList = "CrossReference/ReferenceListPanel.swift"
    static let sheet = "Search/SaveWorkingCorpusSheet.swift"
    static let picker = "TripPacket/PlanPickerSheet.swift"
    static let display = "kit:FRUSCoreKit/CrossReference/CrossReferenceGraphDisplay.swift"
    static let rangeSave = "kit:FRUSCoreKit/Chronology/ChronologyRangeSave.swift"
    static let resolver = "kit:FRUSCoreKit/Models/WorkingCorpusResolver.swift"
    static let chronologyServer = "Sources/FRUSLightAPI/Chronology.swift"
    static let graphServer = "Sources/FRUSLightAPI/CrossReferenceGraph.swift"
    static let corporaServer = "Sources/FRUSLightAPI/WorkingCorpora.swift"
    static let chronologyScreen = "web:analytics/ChronologyScreen.tsx"
    static let graphScreen = "web:graph/GraphScreen.tsx"
    static let captureSave = "web:browse/CaptureSave.tsx"
    static let planPicker = "web:visits/PlanPicker.tsx"

    // MARK: Through the API

    /// `text` with the brushed range's two days in US English where the kit wrote them in the process's locale: the
    /// kit's formatter (`dateWindowPhrase`) in `en_US`, as the app writes them on a device in the United States.
    static func relabelled(_ text: String, _ capture: CrossReferenceGraphCapture) -> String {
        guard let window = capture.dateWindow, let written = capture.dateWindowPhrase else { return text }
        return text.replacingOccurrences(of: written, with: usEnglish(window))
    }

    /// A brushed range's two days in US English: the kit's formatter in `en_US`, which
    /// `theBrushedRangesDaysAreWrittenInUSEnglish()` holds to the words, as it holds the server's.
    static func usEnglish(_ window: ClosedRange<TimeInterval>) -> String {
        let formatter = DateIntervalFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = locale
        formatter.dateTemplate = "MMM d y"
        return formatter.string(from: Date(timeIntervalSinceReferenceDate: window.lowerBound),
                                to: Date(timeIntervalSinceReferenceDate: window.upperBound))
    }

    /// The question the app asks before `capture` is saved (`WorkingCorpusSaveModifier`): the kit's statement over what
    /// the served index holds of it, a sentence a line, in its words for volumes a server holds.
    static func question(_ capture: WorkingCorpusCapture, notes: [String]) -> CorpusDerivation {
        let coverage = WorkingCorpusResolver(indexedVolumeIds: served).resolve(documentKeys: capture.documentKeys)
        return CorpusDerivation(name: capture.name, documentCount: capture.documentKeys.count, sourceDescription: capture.sourceDescription,
                                statement: capture.statement(coverage: coverage, notes: notes, place: .server, locale: locale)
                                    .components(separatedBy: "\n"))
    }

    /// The question the server asks at a moment between `before` and `after`, whose stamp is either's minute.
    static func expect(_ answer: CorpusDerivation, isOneOf made: (String) -> CorpusDerivation, between before: Date, and after: Date,
                       _ context: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let stamps = [before, after].map { WorkingCorpusCapture.stamp(for: UserStoreDate.rounded($0), locale: locale, timeZone: utc) }
        #expect(stamps.map(made).contains(answer), "\(context): \(answer)", sourceLocation: sourceLocation)
    }

    /// What a visit of the capture's documents lists over the fixture index, as the app's `visitPreview(of:)` reads it: the
    /// packet a plan of them derives, both halves on, over the bundled files and the catalogue the app's editor hands its
    /// data source.
    @MainActor
    static func preview(of capture: CrossReferenceGraphCapture, pipeline: IndexingPipeline) async throws -> CrossReferenceGraphVisitPreview {
        let catalogue = try FixedVolumeCatalogue(contentsOf: ServedFixture.resources.appendingPathComponent("manifest.json")).citableEntries
        let dataSource = TripPacketDataSource(pipeline: pipeline,
                                              manifestMap: Dictionary(catalogue.map { ($0.volumeId, $0) }, uniquingKeysWith: { first, _ in first }))
        let model = await TripPacketBuilder.build(sourceDocuments: capture.seeds, referenceDocuments: capture.seeds, researchQuestion: nil,
                                                  dataSource: dataSource, indexes: try ArchiveVisitParityTests.indexes())
        return CrossReferenceGraphVisitPreview(model: model, capture: capture, indexedVolumeIds: served)
    }

    /// What the app's graph saves for `key` as `ask` draws it (`saveCapture()`, `saveDocumentLabel`).
    static func kit(_ host: Host, _ key: DocumentKey, _ ask: Ask) async throws -> (capture: CrossReferenceGraphCapture, label: String) {
        let (graph, _) = try await host.loaded(key, degree: ask.degree)
        let (nodes, edges, _) = try await host.display(key, graph: graph, expanded: Set(ask.expanded))
        let values = CrossReferenceGraphDisplay.buildDateValues(for: nodes)
        let eligible = CrossReferenceGraphDisplay.isTimelineEligible(centralKey: key.compositeString, dateValues: values, nodes: nodes)
        let layout = ask.layout ?? (eligible ? .timeline : .network)
        let capture = CrossReferenceGraphDisplay.capture(nodes: nodes, edges: edges, graph: graph, dateValues: values,
                                                         dateWindow: layout == .timeline && eligible ? ask.domain : nil)
        return (capture, CrossReferenceGraphCapture.documentLabel(volumeId: key.volumeId, volumeName: host.volumeName(key.volumeId),
                                                                  documentId: key.documentId,
                                                                  documentNumber: graph.nodeMetadata[key.compositeString]?.documentNumber))
    }

    /// The asks the graph's saves are read for: every fourth document as it opens, every ninth at three hops and in the
    /// network, and for six whose timeline is drawn, its middle half brushed, and a range past every date it holds.
    static func asks(_ host: Host, _ documents: [DocumentKey]) async throws -> (asks: [(DocumentKey, Ask)], beyond: [(DocumentKey, Ask)]) {
        var asks: [(DocumentKey, Ask)] = []
        var beyond: [(DocumentKey, Ask)] = []
        for (index, document) in documents.enumerated() {
            if index.isMultiple(of: 4) { asks.append((document, Ask())) }
            if index.isMultiple(of: 9) {
                asks.append((document, Ask(degree: 3)))
                asks.append((document, Ask(degree: 2, layout: .network)))
            }
            guard beyond.count < 6 else { continue }
            let (graph, _) = try await host.loaded(document, degree: 3)
            let (nodes, _, _) = try await host.display(document, graph: graph, expanded: [])
            let values = CrossReferenceGraphDisplay.buildDateValues(for: nodes)
            guard CrossReferenceGraphDisplay.isTimelineEligible(centralKey: document.compositeString, dateValues: values, nodes: nodes),
                  let lower = values.values.min(), let upper = values.values.max(), upper > lower else { continue }
            let quarter = (upper - lower) / 4
            asks.append((document, Ask(degree: 3, domain: (lower + quarter)...(upper - quarter))))
            beyond.append((document, Ask(degree: 3, domain: (upper + 1e9)...(upper + 2e9))))
        }
        return (asks, beyond)
    }

    /// The graph's question, save and visit seeds through the API are the kit's: every document the graph holds as the
    /// ask draws it, its pages left out and said; the brushed range's days in US English; the question's statement over
    /// what this server holds; the save the app's record of a screen's capture, its keys each once and sorted; and the
    /// seeds, in the kit's order, with the picker's basis over the packet a visit of them derives. A brushed range past
    /// every date leaves only the undated documents, and where it leaves none, both saves say the kit's sentence and the
    /// save keeps nothing.
    @Test func theGraphsSavesAreTheKits() async throws {
        let host = try await Host.open()
        let documents = try await CrossReferenceGraphParityTests.documents()
        let (asks, beyond) = try await Self.asks(host, documents)
        #expect(asks.count > 40 && !beyond.isEmpty, "the fixtures' graphs: \(asks.count) asks, \(beyond.count) timelines")
        var kits: [(capture: CrossReferenceGraphCapture, label: String)] = []
        for (document, ask) in asks + beyond { kits.append(try await Self.kit(host, document, ask)) }
        var previews: [CrossReferenceGraphVisitPreview] = []
        for kit in kits { previews.append(try await Self.preview(of: kit.capture, pipeline: host.pipeline)) }
        #expect(kits.contains { $0.capture.pageCount > 0 }, "a graph with pages, which the question says are left out")
        #expect(kits.contains { $0.capture.dateWindow != nil && $0.capture.documentCount > 0 }, "a brushed range that holds documents")
        let empty = kits.suffix(beyond.count).filter { $0.capture.documentCount == 0 }.count
        #expect(empty > 0, "a brushed range that leaves no document, which both saves refuse")
        let everything = asks + beyond
        let found = kits
        let listed = previews
        try await ServedFixture.run { client, _ in
            let session = try await Session.open(client)
            var saves = 0
            for (at, (document, ask)) in everything.enumerated() {
                let (capture, label) = found[at]
                let path = "/api/v1/me/volumes/\(document.volumeId)/documents/\(document.documentId)/graph"
                let context = "\(document.compositeString) \(ask)"
                let before = Date()
                let answer = try ServedFixture.decode(CorpusDerivation.self, try await session.get("\(path)/working-corpus?\(ask.query)&timeZone=UTC"))
                let after = Date()
                let visit = try ServedFixture.decode(GraphVisitDocuments.self, try await session.get("\(path)/visit-documents?\(ask.query)"))
                guard capture.documentCount > 0 else {
                    #expect(answer == CorpusDerivation(refusal: CrossReferenceGraphCapture.nothingToSave), "\(context)")
                    #expect(visit == GraphVisitDocuments(refusal: CrossReferenceGraphCapture.nothingToSave), "\(context)")
                    let refused = try await client.execute(
                        uri: "\(path)/working-corpus?\(ask.query)", method: .post,
                        headers: [.origin: "http://localhost:8080", CSRFTokens.header: session.token, .contentType: "application/json"],
                        body: ByteBuffer(string: #"{"timeZone":"UTC"}"#))
                    #expect(refused.status == .badRequest && String(buffer: refused.body).contains("CAPTURE_REFUSED"), "\(context)")
                    continue
                }
                Self.expect(answer, isOneOf: { stamp in
                    let kit = capture.workingCorpus(documentLabel: label, stamp: stamp)
                    return Self.question(WorkingCorpusCapture(name: kit.name, keys: capture.documentKeys,
                                                              sourceDescription: Self.relabelled(kit.sourceDescription, capture)),
                                         notes: capture.pagesNote(locale: Self.locale).map { [$0] } ?? [])
                }, between: before, and: after, context)
                if capture.dateWindow != nil {
                    // "dated Oct 5, 1962 – Jan 3, 1963", the month first, as the app writes it in the United States.
                    let dated = try #require(answer.sourceDescription?.components(separatedBy: ", dated ").last, "\(context)")
                    #expect(dated.first?.isLetter == true, "\(context): \(dated)")
                }
                #expect(visit.documents.map { "\($0.volumeId)/\($0.documentId)" } == capture.seeds.map { "\($0.volumeId)/\($0.documentId)" }, "\(context)")
                #expect(visit.documents.count == capture.documentCount, "\(context)")
                #expect(visit.suggestedName == CrossReferenceGraphCapture.visitName(documentLabel: label), "\(context)")
                #expect(visit.basis == Self.relabelled(capture.visitBasis(documentLabel: label, preview: listed[at], locale: Self.locale), capture)
                    .replacingOccurrences(of: "On this device ", with: "On this server "), "\(context)")
                #expect(visit.basis?.contains("device") == false, "\(context)")
                // A save of each of the first few, and of each brushed range.
                guard saves < 8 || capture.dateWindow != nil else { continue }
                saves += 1
                let corpus = try await session.json(WorkingCorpus.self, .post, "\(path)/working-corpus?\(ask.query)", ["timeZone": "UTC"])
                let time = try #require(corpus.capturedAt.flatMap(UserStoreDate.date), "\(context)")
                let kit = capture.workingCorpus(documentLabel: label, stamp: WorkingCorpusCapture.stamp(for: time, locale: Self.locale, timeZone: Self.utc))
                #expect(corpus.name == kit.name && corpus.sourceDescription == Self.relabelled(kit.sourceDescription, capture), "\(context)")
                #expect(corpus.documentCount == kit.documentKeys.count && corpus.sourceQuery == nil, "\(context)")
                #expect(corpus.wasTruncatedAtCapture == kit.recordedWasTruncated && corpus.totalMatchCountAtCapture == kit.recordedTotalMatchCount, "\(context)")
                #expect(corpus.indexedVolumeCountAtCapture == Self.served.count, "\(context)")
            }
            #expect(saves >= 8)
            let export = try ResearchDataEnvelope.makeDecoder().decode(
                ResearchDataEnvelope.self, from: Data(buffer: try await session.get("/api/v1/me/export").body))
            #expect(export.workingCorpora.count == saves, "\(empty) brushed ranges left nothing and saved nothing")
            for kept in export.workingCorpora {
                let at = try #require(everything.indices.first { found[$0].capture.documentCount > 0
                    && Self.relabelled(found[$0].capture.sourceDescription(documentLabel: found[$0].label), found[$0].capture) == kept.sourceDescription
                    && Array(Set(found[$0].capture.documentKeys)).sorted() == kept.documentKeys },
                    "\(kept.name) holds a capture's documents, each once and sorted, as the app's WorkingCorpus.init keeps them")
                #expect(Array(Set(found[at].capture.documentKeys)).sorted() == kept.documentKeys)
            }
        }
    }

    /// The brushed range's two days as the server writes them in a graph's description, in US English whatever the
    /// process's locale, as the app writes them on a device in the United States: the words themselves, to which the
    /// server's formatter and this suite's copy of it (`usEnglish(_:)`, through which the tests above check a brushed
    /// graph's description) are both held. Noon in UTC is the same day in any zone within twelve hours of it, and the
    /// formatter sets the thin spaces around the dash.
    @Test func theBrushedRangesDaysAreWrittenInUSEnglish() throws {
        func noon(_ day: String) throws -> TimeInterval {
            try #require(ISO8601DateFormatter().date(from: "\(day)T12:00:00Z")).timeIntervalSinceReferenceDate
        }
        for (from, to, written) in [
            ("1962-10-01", "1962-10-04", "Oct 1 – 4, 1962"),
            ("1962-10-01", "1962-11-05", "Oct 1 – Nov 5, 1962"),
            ("1962-12-30", "1963-01-02", "Dec 30, 1962 – Jan 2, 1963"),
        ] {
            let window = try noon(from)...noon(to)
            for phrase in [CrossReferenceGraphRoutes.dateWindowPhrase(window), Self.usEnglish(window)] {
                #expect(phrase.replacingOccurrences(of: "\u{2009}", with: " ") == written, "\(from) to \(to): \(phrase)")
            }
        }
    }

    /// A range's question and save through the API are the kit's over the fixture index: every document whose dates overlap
    /// the range, named for its two days and described by them, its kinds counted, the legend's sentence last while the
    /// filter is on; the kit's sentence for a range of no document; and the save the kit's documents, each once and sorted.
    @Test func aRangesSaveIsTheKits() async throws {
        let host = try await Host.open()
        let all = try await host.pipeline.documentDatesInDateRange(DateRange(earliest: "1700-01-01", latest: "2100-12-31"))
        let days = all.map { String($0.dateISO.prefix(10)) }.sorted()
        #expect(all.count > 100, "the fixture volumes' dated documents")
        let (first, middle, last) = (days[0], days[days.count / 2], days[days.count - 1])
        let ranges = [(first, last), (first, first), (middle, last), (String(middle.prefix(7)) + "-01", String(middle.prefix(7)) + "-28"),
                      (last, middle), ("1700-01-01", "1700-12-31")]
        var plans: [ChronologyRangeSave.Plan] = []
        for (from, to) in ranges {
            let (start, end) = (min(from, to), max(from, to))
            let entries = try await host.pipeline.documentDatesInDateRange(DateRange(earliest: start, latest: end))
            plans.append(ChronologyRangeSave.plan(entries: entries, startISO: start, endISO: end))
        }
        let found = plans
        try await ServedFixture.run { client, _ in
            let session = try await Session.open(client)
            for (at, (from, to)) in ranges.enumerated() {
                let context = "\(from) to \(to)"
                for filtered in [false, true] {
                    let before = Date()
                    let answer = try ServedFixture.decode(CorpusDerivation.self, try await session.get(
                        "/api/v1/me/working-corpora/chronology?from=\(from)&to=\(to)&timeZone=UTC\(filtered ? "&legendFiltered=true" : "")"))
                    let after = Date()
                    guard case .saves(let save) = found[at] else {
                        #expect(answer == CorpusDerivation(refusal: ChronologyRangeSave.nothingToSave), "\(context)")
                        continue
                    }
                    Self.expect(answer, isOneOf: { stamp in
                        Self.question(save.workingCorpus(stamp: stamp, locale: Self.locale), notes: save.notes(legendFiltered: filtered, locale: Self.locale))
                    }, between: before, and: after, context)
                    #expect((answer.statement?.last == ChronologyRangeSave.legendFilterSentence) == filtered, "\(context)")
                }
            }
            guard case .saves(let whole) = found[0] else {
                Issue.record("the fixture's whole span saves")
                return
            }
            let corpus = try await session.json(WorkingCorpus.self, .post, "/api/v1/me/working-corpora/chronology?from=\(last)&to=\(first)",
                                                ["timeZone": "UTC"])
            let time = try #require(corpus.capturedAt.flatMap(UserStoreDate.date))
            let kit = whole.workingCorpus(stamp: WorkingCorpusCapture.stamp(for: time, locale: Self.locale, timeZone: Self.utc), locale: Self.locale)
            #expect(corpus.name == kit.name && corpus.sourceDescription == kit.sourceDescription && corpus.sourceQuery == nil)
            #expect(corpus.documentCount == all.count && corpus.indexedVolumeCountAtCapture == Self.served.count)
            #expect(corpus.wasTruncatedAtCapture == kit.recordedWasTruncated && corpus.totalMatchCountAtCapture == kit.recordedTotalMatchCount)
            let export = try ResearchDataEnvelope.makeDecoder().decode(
                ResearchDataEnvelope.self, from: Data(buffer: try await session.get("/api/v1/me/export").body))
            #expect(export.workingCorpora.first?.documentKeys == Array(Set(kit.documentKeys)).sorted(),
                    "the kit's documents, each once and sorted, as the app's WorkingCorpus.init keeps them")
        }
    }

    // MARK: The mirrors

    /// The server's saves, the app's lines beside its own: the range's plan over the days the screen loaded and its
    /// refusals; the graph's capture over the graph as built, the range the timeline draws within, the central document's
    /// label, the pages said before the save and the seeds' preview; and the record a screen's capture writes.
    @Test func theServerSavesAsTheAppDoes() throws {
        let (view, model, graph, server) = (Self.chronologyView, Self.chronologyModel, Self.graphView, Self.chronologyServer)
        try ArchivalAndSeriesMirrorParityTests.expect([
            (model, #"let entries = try await pipeline.documentDatesInDateRange(DateRange(earliest: startISO, latest: endISO))"#,
             server, #"let entries = try await pipeline.documentDatesInDateRange(DateRange(earliest: range.startISO, latest: range.endISO))"#),
            (model, #"ChronologyRangeSave.plan(entries: entries, startISO: startISO, endISO: endISO)"#,
             server, #"ChronologyRangeSave.plan(entries: entries, startISO: range.startISO, endISO: range.endISO)"#),
            (view, #"capture: save.workingCorpus(stamp: WorkingCorpusCapture.stamp(for: Date())), notes: save.notes(legendFiltered: legendFiltered))"#,
             server, #"save.workingCorpus(stamp: WorkingCorpusCapture.stamp(for: time, locale: SearchItem.locale, timeZone: timeZone), locale: SearchItem.locale)"#),
            (view, #"notes: save.notes(legendFiltered: legendFiltered))"#,
             server, #"notes: save.notes(legendFiltered: legendFiltered, locale: SearchItem.locale),"#),
            (view, #"case .firstDayOverLimit(let day, let count)?: saveOutcome = ChronologyRangeSave.firstDayOverLimitSentence(day: day, count: count)"#,
             server, #"case .firstDayOverLimit(let day, let count): ChronologyRangeSave.firstDayOverLimitSentence(day: day, count: count, locale: SearchItem.locale)"#),
            (view, #"case .empty?: saveOutcome = ChronologyRangeSave.nothingToSave"#,
             server, #"case .empty: ChronologyRangeSave.nothingToSave"#),
            (Self.graphModel, #"layoutMode == .timeline && timelineEligible ? timelineBrushRange : nil"#,
             Self.graphServer, #"let window = layout == .timeline && eligible ? request.domain : nil"#),
            (Self.graphModel, #"return CrossReferenceGraphDisplay.capture(nodes: baseDisplayNodes, edges: baseDisplayEdges, graph: graph, dateValues: nodeDateValues, dateWindow: drawnDateWindow)"#,
             Self.graphServer, #"let capture = CrossReferenceGraphDisplay.capture(nodes: nodes, edges: edges, graph: loaded, dateValues: dateValues, dateWindow: window)"#),
            (Self.graphModel, #"CrossReferenceGraphCapture.documentLabel(volumeId: centralVolumeId, volumeName: volumeName(of: centralVolumeId), documentId: centralDocumentId, documentNumber: graph?.nodeMetadata[centralKey]?.documentNumber)"#,
             Self.graphServer, #"let label = CrossReferenceGraphCapture.documentLabel(volumeId: volumeId, volumeName: volumeName(volumeId), documentId: documentId, documentNumber: loaded.nodeMetadata[centralKey]?.documentNumber)"#),
            (graph, #"guard capture.documentCount > 0 else { saveOutcome = CrossReferenceGraphCapture.nothingToSave"#,
             Self.graphServer, #"return (saved.capture.documentCount > 0 ? saved : nil, served)"#),
            (graph, #"let corpus = capture.workingCorpus(documentLabel: vm.saveDocumentLabel, stamp: WorkingCorpusCapture.stamp(for: Date()))"#,
             Self.graphServer, #"let kit = capture.workingCorpus(documentLabel: label, stamp: WorkingCorpusCapture.stamp( for: time, locale: SearchItem.locale, timeZone: timeZone))"#),
            (graph, #"notes: capture.pagesNote().map { [$0] } ?? [])"#,
             Self.graphServer, #"notes: saved.capture.pagesNote(locale: SearchItem.locale).map { [$0] } ?? [], served: served)"#),
            (graph, #"let model = await TripPacketBuilder.build( sourceDocuments: capture.seeds, referenceDocuments: capture.seeds, researchQuestion: nil, dataSource: dataSource, indexes: .bundled)"#,
             Self.graphServer, #"let model = await TripPacketBuilder.build( sourceDocuments: capture.seeds, referenceDocuments: capture.seeds, researchQuestion: nil, dataSource: TripPacketDataSource(pipeline: served.pipeline, manifestMap: manifest), indexes: indexes)"#),
            (graph, #"return CrossReferenceGraphVisitPreview(model: model, capture: capture, indexedVolumeIds: appState.indexedVolumeIds)"#,
             Self.graphServer, #"return CrossReferenceGraphVisitPreview(model: model, capture: capture, indexedVolumeIds: served.indexedVolumeIds)"#),
            (graph, #"basis: capture.visitBasis(documentLabel: label, preview: preview), suggestedName: CrossReferenceGraphCapture.visitName(documentLabel: label))"#,
             Self.graphServer, #"suggestedName: CrossReferenceGraphCapture.visitName(documentLabel: saved.label))"#),
            // The one write a screen's capture goes through, `WorkingCorpusCapture.save(in:indexedVolumeCount:name:)`.
            (Self.sheet, #"name: trimmed.isEmpty ? name : trimmed, documentKeys: documentKeys,"#,
             Self.corporaServer, #"WorkingCorpusExport(id: UUID(), name: capture.name, documentKeys: Array(Set(capture.documentKeys)).sorted(), capturedAt: time, sourceQuery: nil,"#),
            // Which `WorkingCorpus.init` stores each once and sorted, whatever order the screen read them in.
            ("Models/WorkingCorpus.swift", #"self.documentKeys = Array(Set(documentKeys)).sorted()"#,
             Self.corporaServer, #"documentKeys: Array(Set(capture.documentKeys)).sorted(),"#),
            (Self.sheet, #"sourceQuery: nil, sourceDescription: sourceDescription, indexedVolumeCountAtCapture: indexedVolumeCount, wasTruncatedAtCapture: recordedWasTruncated, totalMatchCountAtCapture: recordedTotalMatchCount)"#,
             Self.corporaServer, #"sourceDescription: capture.sourceDescription, indexedVolumeCountAtCapture: served?.indexedVolumeIds.count ?? 0, wasTruncatedAtCapture: capture.recordedWasTruncated, totalMatchCountAtCapture: capture.recordedTotalMatchCount, createdAt: time, lastModified: time)"#),
            // The brushed range's two days, the kit's formatter in US English.
            (Self.display, #"formatter.calendar = Calendar(identifier: .gregorian) formatter.dateTemplate = "MMM d y""#,
             Self.graphServer, #"formatter.calendar = Calendar(identifier: .gregorian) formatter.locale = SearchItem.locale formatter.dateTemplate = "MMM d y""#),
        ])
        // The kit's basis says this device; the server's says this server, the one change it makes to the kit's words.
        let kit = try ArchivalAndSeriesMirrorParityTests.source(Self.display)
        #expect(kit.contains(#"defaultValue: "On this device a visit of these documents lists %1$@, from the %2$@ indexed here"),"#))
        #expect(kit.contains(#"defaultValue: "On this device a visit of these documents lists %@"), targets))"#))
        let own = try ArchivalAndSeriesMirrorParityTests.source(Self.graphServer)
        #expect(own.contains(#".replacingOccurrences(of: "On this device ", with: "On this server ")"#))
    }

    /// The browser's menus, when they are offered, what they ask and what they say, beside the app's.
    @Test func theBrowserOffersTheAppsSaves() throws {
        let (view, graph, screen, save) = (Self.chronologyView, Self.graphView, Self.chronologyScreen, Self.captureSave)
        try ArchivalAndSeriesMirrorParityTests.expect([
            // This Range, once a load holds a document and not while one loads; its hand-offs once one is dated inside it.
            (view, #".disabled(!vm.hasLoaded || vm.isLoading || !vm.loadedRangeHoldsDocuments)"#,
             screen, #"{answer && answer.state === 'loaded' && (<div ref={bar} className="analytics-options">"#),
            (view, #".disabled(!vm.hasLoaded || vm.isLoading || !vm.loadedRangeHoldsDocuments)"#,
             screen, #"label={words.rangeMenu} className="range-menu" hint={editor ? words.rangeMenuHelp : copy.spaces.viewer.rangeMenuHelp} disabled={loaded.isPlaceholderData}"#),
            (Self.chronologyModel, #"!groups.isEmpty || !overflowRows.isEmpty || !spanningRows.isEmpty"#,
             Self.chronologyServer, #"state: groups.isEmpty && spanningRows.isEmpty && overflowRows.isEmpty ? "noDocuments" : "loaded","#),
            (view, #"vm.hasLoaded && !vm.isLoading && !vm.groups.isEmpty"#,
             screen, #"label: words.searchRange, disabled: !holdsDatedDocument(answer),"#),
            (view, #"Text(String(localized: "chronology.wordcloud", defaultValue: "Word Cloud for this range")) } icon: { Image(systemName: WordCloudGlyph.symbol) } } .disabled(!rangeHandOffsAvailable)"#,
             screen, #"label: words.wordCloud, hint: words.wordCloudHelp, disabled: !holdsDatedDocument(answer),"#),
            (view, #".disabled(isPreparingSave) .help(String(localized: "chronology.saveCorpus.help","#,
             screen, #"label: words.saveCorpus, hint: words.saveCorpusHelp, disabled: saving.busy,"#),
            (view, #"let legendFiltered = selectedSeries != nil"#,
             screen, #"question: () => chronologyCorpusQuestion(range, shown.filter !== undefined),"#),
            // The question, or the screen's sentence in its place, and the line after the save.
            (view, #"saveOutcome = ChronologyRangeSave.firstDayOverLimitSentence(day: day, count: count)"#,
             save, #"if (question.refusal !== undefined) setOutcome(question.refusal);"#),
            (view, #"case nil: saveOutcome = WorkingCorpusCapture.outcome(savedName: nil)"#,
             save, #"setOutcome(failureMessage(error, words.saveFailed, 'CAPTURE_REFUSED'));"#),
            (Self.sheet, #"Button(String(localized: "common.save", defaultValue: "Save")) { save(request) } Button(String(localized: "common.cancel", defaultValue: "Cancel"), role: .cancel) {}"#,
             save, #"<button type="button" onClick={close}> {words.cancel} </button> <button ref={saveButton} type="button" aria-disabled={busy ? 'true' : undefined} onClick={() => void confirm()}> {words.saveButton}"#),
            (Self.sheet, #"Text(verbatim: request.capture.statement(coverage: coverage(of: request.capture), notes: request.notes))"#,
             save, #"{(question.statement ?? []).map((line, index) => (<p key={index}>{line}</p>))}"#),
            (Self.sheet, #"outcome = WorkingCorpusCapture.outcome(savedName: corpus.name)"#,
             save, #"onSaved(words.saved(corpus.name));"#),
            // The graph's Save As, in the toolbar and under the list, while the graph holds a node and no save is prepared.
            (graph, #"GraphSaveActions(isEnabled: !vm.isLoading && !vm.baseDisplayNodes.isEmpty && !isPreparingVisit,"#,
             Self.graphScreen, #"enabled: graph.data !== undefined && !graph.isPlaceholderData && graph.data.nodes.length > 0 && !saving.busy && !preparingVisit,"#),
            (graph, #"Button(action: actions.saveAsWorkingCorpus) { Label(String(localized: "graph.save.corpus", defaultValue: "Working Corpus…"),"#,
             Self.graphScreen, #"{ kind: 'item', label: copy.graph.saveCorpus, onSelect: () => saves.saveAsWorkingCorpus(where) },"#),
            (graph, #"Button(action: actions.addToArchivesVisit) { Label(String(localized: "graph.save.visit", defaultValue: "Archives Visit…"),"#,
             Self.graphScreen, #"{ kind: 'item', label: copy.graph.saveVisit, onSelect: () => saves.addToArchivesVisit(where) },"#),
            (graph, #".disabled(!saveActions.isEnabled)"#,
             Self.graphScreen, #"<MenuButton label={copy.graph.saveAs} className={where} hint={hint} disabled={!saves.enabled}"#),
            (Self.referenceList, #"GraphSaveMenuItems(actions: saveActions)"#,
             Self.graphScreen, #"<SaveAsMenu saves={saves} where="graph-list-save" />"#),
            (graph, #"Menu { GraphSaveMenuItems(actions: saveActions) } label: { Label(Self.saveAsName, systemImage: "square.and.arrow.down") } .disabled(!saveActions.isEnabled)"#,
             Self.graphScreen, #"{saves && <SaveAsMenu saves={saves} where="graph-save" hint={copy.graph.saveAsHelp} />}"#),
            // The visit's seeds, both halves on, and the line the picker's add leaves.
            (graph, #"documents: capture.seeds, includeSource: true, includeExternalRefs: true,"#,
             Self.graphScreen, #"documents: found.documents, includeSource: true, includeExternalRefs: true, basis: found.basis ?? '', suggestedName: found.suggestedName,"#),
            (graph, #"saveOutcome = CrossReferenceGraphCapture.visitOutcome(documentCount: planPickerDocumentCount, planName: plan.displayName)"#,
             Self.graphScreen, #"onAdded={(plan) => saving.say(copy.graph.visitAdded(visit.documents.length, plan))}"#),
            (Self.picker, #"addedPlanId = plan.id onAdded?(plan)"#,
             Self.planPicker, #"onAdded?.(plan.displayName);"#),
        ])
    }

    /// Each word the browser takes from the app, where the app's source writes it under its key, and in copy.ts's
    /// Chronology and graph blocks; and the kit's line after a visit's add, as copy.ts writes it.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let chronology = try NoteViewParityTests.block("chronology", of: copy)
        let graphWords = try NoteViewParityTests.block("graph", of: copy)
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            (Self.chronologyView, "chronology.rangeMenu", "This Range", chronology, "rangeMenu"),
            (Self.chronologyView, "chronology.rangeMenu.help",
             "Search in the displayed date range, build a word cloud from it, or save it as a working corpus", chronology, "rangeMenuHelp"),
            (Self.chronologyView, "chronology.saveCorpus", "Save as Working Corpus…", chronology, "saveCorpus"),
            (Self.chronologyView, "chronology.saveCorpus.help", "Save every document of the displayed date range as a working corpus",
             chronology, "saveCorpusHelp"),
            (Self.chronologyView, "chronology.searchRange", "Search in this range", chronology, "searchRange"),
            (Self.chronologyView, "chronology.wordcloud", "Word Cloud for this range", chronology, "wordCloud"),
            (Self.chronologyView, "chronology.wordcloud.help", "Build a word cloud from the documents in the displayed date range",
             chronology, "wordCloudHelp"),
            (Self.graphView, "graph.save.menu", "Save As", graphWords, "saveAs"),
            (Self.graphView, "graph.save.menu.help", "Save the graph’s documents as a working corpus, or add them to an Archives Visit",
             graphWords, "saveAsHelp"),
            (Self.graphView, "graph.save.corpus", "Working Corpus…", graphWords, "saveCorpus"),
            (Self.graphView, "graph.save.visit", "Archives Visit…", graphWords, "saveVisit"),
        ]
        var read: [String: String] = [:]
        for word in words {
            let app = try read[word.file] ?? ArchivalAndSeriesMirrorParityTests.source(word.file)
            read[word.file] = app
            #expect(NoteViewParityTests.writes(app, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(word.block.contains("\(word.web): '\(word.value)'"), "copy.ts has \(word.web): \(word.value)")
        }
        let kit = try ArchivalAndSeriesMirrorParityTests.source(Self.display)
        #expect(kit.contains(#"one: String(localized: "graph.save.visit.added.one %@ %@", defaultValue: "Added %1$@ document to “%2$@”"),"#))
        #expect(kit.contains(#"many: String(localized: "graph.save.visit.added.many %@ %@", defaultValue: "Added %1$@ documents to “%2$@”"),"#))
        #expect(graphWords.contains("visitAdded: (count: number, plan: string) => `Added ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'} to “${plan}”`,"))
        // The question's words, the corpora block's, which S34a holds to the app's.
        let corpora = try NoteViewParityTests.block("corpora", of: copy)
        #expect(corpora.contains("deriveTitle: 'Save as Working Corpus?'") && corpora.contains("saveButton: 'Save'") && corpora.contains("cancel: 'Cancel'"))
    }
}
