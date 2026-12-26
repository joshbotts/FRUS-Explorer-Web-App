# Upstream: a host's place in the kit's device sentences (FRUS-Explorer#2197)

Written by S38g on 19 December 2026 for [FRUS-Explorer#2311](https://github.com/joshbotts/FRUS-Explorer/pull/2311), the pull request it opened for #2197 and #2273, cut from `v2` at `c5f27b39` and merged on 20 December as `bb54ab91`, with the names below. The web's call sites and tests are read at `main` `6fbfa74`, pinned at `a07411b7` (`1.1-release`). The same pull request makes `CollectionExportTally.init(documents:options:)` public, with its own hand-over in `upstream-export-tally-init.md`.

## What it adds

`LibraryPlace` (`FRUSCoreKit/Models/LibraryPlace.swift`): `.device`, the app's, and `.server`, the web's. Each kit member that prints a device sentence the web prints in an export takes a place. Where none is given it is `.device`, and the member prints what it printed. The owner chose the scope and the words on 19 December: the issue's four, every export, the method appendix's meaning caveats, the coverage phrase and a collection's word-cloud notes, in "this server". That is 46 keys, each the device's key with `.server` after its name, or in place of its `.device` for the plate's volume phrase and the appendix's preamble, plus the packet's five coverage lines, which are English literals with no keys, as the device's are.

| Where the web gives `.server` | What it changes | Keys |
| --- | --- | --- |
| `RelatedDocumentsCounts.offIndexCaption(documents:volumes:isCapped:place:locale:)` | Beyond your library: "94 documents in 19 volumes this server does not serve read as close to this one…" | `related.offIndex.caption.one`, `.many`, `.capped` |
| `SemanticMapLens.displayName(for:)`, `legend(for:)`, `plateColoring(for:)`, `plateColorSentence(for:)` | The availability lens: "On This Server", its key "Not on this server" and "On this server", and its plate lines. The other lenses read the same on a server | `semanticMap.lens.availability`, `.plate`, `.plateSentence`; `semanticMap.legend.notDownloaded`, `.downloaded` |
| `SemanticMapExport.provenance(…, plateScope:place:locale:)` | The map's corpus sentence, its reach ("Only the 553 volumes indexed on this server can be opened from it."), its lens caveat and its plate | `semanticMap.export.caveat.corpus.counted`, `.reach` |
| `SeriesMapsExport.chronologyProvenance(…, plateScope:place:locale:)`, `graphProvenance(…, frame:place:locale:)` | The series maps' corpus sentence, and the lens's plate lines | `seriesMaps.export.corpus.counted` |
| `AnalyticsProvenance.Host(appVersion:place:locale:calendar:timeZone:)`, or `host.place` | The corpus caveat each statement prints | `analytics.export.caveat.corpus`, `.checked.one`, `.checked.many`, `.offered.one`, `.offered.many` |
| `AnalyticsProvenance.IndexedVolumes(indexedVolumeIds:catalog:place:)` | A short plate's volumes ("in the 553 volumes this server has indexed"), and the archival library's lines, which `ArchivalAnalyticsExport.library` reads from it | `analytics.plate.volumes`; `archival.export.scope.library`, `archival.export.caveat.library.offered.one`, `.offered.many`, `.partial` |
| `SeriesAnalyticsExport.production`, `geography`, `provenance`, `administration` (each `…, figure:place:locale:…`); `corpusStatement(catalog:place:…)`, `(documentsCounted:place:locale:)`, `(sourceNotesCounted:place:locale:)`; `undatedCorpusStatement(for:)` | About the Series' corpus lines, without "and they are available before you download anything" | `series.export.caveat.corpus.checked.one`, `.checked.many`, `.partial`, `.offered.one`, `.offered.many`, `.documents`, `.sourceNotes.one`, `.sourceNotes.many`, `.undated` |
| `ArchivalAnalyticsExport.ranking`, `collectionTimeline`, `network`, `flows` (each `…, place:locale:`); `corpusStatement(counted:place:locale:)` | The archival exports' corpus lines, and a scope's line | `archival.export.caveat.corpus.counted`, `.undated`; `archival.export.caveat.scope.volumes` |
| `WorkingCorpusResolution.coverageDescription(for:)`; `WorkingCorpusCapture.statement(coverage:notes:place:locale:)` | "2 of 5 documents indexed on this server", and the save's question that says it | `workingCorpus.coverage.one`, `.many` |
| `WordCloudAnalyticsExport.coverageCaveat(_:place:)`; the statement, by its indexed volumes' place, and the caption, by its host's | The word cloud's coverage caveat | `wordcloud.export.caveat.coverage.partial` |
| `QueryMethodAppendix.Host(appVersion:resources:place:locale:calendar:timeZone:)`, or `host.place`; `coverageLines(place:locale:)` | The appendix's coverage preamble and its caveats: a snapshot "in the volumes indexed on the server or device that ran it", a search that found nothing, and a search by meaning | `appendix.coverage.preamble`; `appendix.caveat.snapshot`, `.zero.one`, `.zero.many`, `.semantic.one`, `.semantic.many` |
| `CollectionItemHTMLRenderer.place` | A citation-only card: "Volume not on this server — citation only" | `collection.preview.volumeNotDownloaded` |
| `CollectionWordCloud(png:pixelWidth:pixelHeight:terms:counting:distinctive:place:)` | A collection export's word-cloud notes, once the web passes a cloud | `collection.wordCloud.table.counted`; `collection.wordCloud.distinctive.unavailable.settings`, `.reference` |
| `TripPacketExporter.place`, or `init(…, timeZone:place:)`; `coverageLine(indexed:of:place:)` | The packet's coverage line, "All 2 documents this plan is built from are indexed on this server." | none |

The as-printed notes (`collection.wordCloud.distinctive.comparedAsPrinted`, `collection.wordCloud.table.countedAsPrinted`, and the shared-word chips' and Collocates' notes) keep the device's words, as do the screens' sentences the web rewrites itself (`upstream-copy-6m-strings.md`, In the server's words). The owner left both out of this pull request.

## The web's steps

1. **The pin move** (S38a), to a `v2` commit at or past `bb54ab91`, by COORDINATION §5's checklist.
2. **The server gives `.server`** where it makes these calls:
   - Beyond your library: `RelatedDocuments.swift` :389.
   - The map's exports: `SemanticMapTools.swift` :505 and :532.
   - The series maps': `SeriesMaps.swift` :594 (`chronologyProvenance`) and :1043 (`graphProvenance`).
   - The analytics host: `CorpusAnalytics.swift` :663 (`host(timeZone:)`).
   - The indexed volumes: `ServerResources.swift` :155. Every analytics route takes them from there through `resources.indexedVolumes(_:)`, the archival library among them.
   - About the Series' four builders: `AboutSeries.swift` :631, :734, :825 and :1110.
   - The archival exports: `ArchivalAnalytics.swift` :572 and :789 (`ranking`), `ArchivalNetwork.swift` :522 and `ArchivalFlows.swift` :418.
   - The method appendix's host: `History.swift` :558.
   - A collection's page and its preview: `CollectionExports.swift` :208 and :554, `renderer.place = .server`.
   - The packet: `ArchivePacket.swift` :305, `exporter.place = .server`. Today the web's packet says "indexed on this device".
3. **The web's own words go** where the kit's now say this server:
   - `SemanticMapReading.swift` :376–391: the lens's name and key from `displayName(for: .server)` and `legend(for: .server)`, in place of `onThisServer` and `onThisServerLegend`.
   - `WorkingCorpora.swift` :550: the save's question from `statement(coverage:notes:place:locale:)` with `.server`, in place of the replacement.
   - The browser writes its coverage phrase itself (`copy.ts` :347, :780 and :2128). The server could send the kit's, `coverageDescription(for: .server)`, beside its counts. That is S38a's choice.
4. **Tests** that hold the device's words today, and should hold the server's:
   - the packet: `Tests/FRUSLightServerTests/ArchivePacketTests.swift` :178 and `scripts/compose-smoke` :1725;
   - the appendix's preamble: `ProjectHistoryTests.swift` :445;
   - the citation card: `CollectionExportTests.swift` :75, `Tests/FRUSParityTests/CollectionExportParityTests.swift` :271 and `web/e2e/collection-exports.spec.ts` :127;
   - the save's question: `CorpusDerivationTests.swift` :137–144, `CorpusDerivationParityTests.swift` :62–64 and `CaptureSaveParityTests.swift` :77;
   - the lens: `SemanticMapMirrorParityTests.swift` :404–406, which holds the app's names, beside a new hold on the kit's server names;
   - the browser's fixtures: `web/src/related/RelatedScreen.test.tsx` :78 and `web/src/analytics/analyticsRules.test.ts` :267;
   - and any golden file or smoke step that holds an export's corpus caveat or plate, which a full run of the suites finds.
5. **Records:**
   - the README's Known gaps line on the kit's sentences for a device: what stays is the as-printed notes and the screens' sentences;
   - `upstream-copy-6m-strings.md`'s In the server's words: the coverage phrase's row, and the paragraph on the export text;
   - SPEC's lines on the map, the packet and Related Documents;
   - the pin move's DEVLOG entry, which names this hand-over.

## Taken

By S38a's pin move to `1.1.1-release` (the log's entry, Session 38a), steps 1 to 5:
- **Step 2:** each call the web makes of the table's gives `.server`. So every export the web writes says "this server" where the app's says "this device": the analytics' and the semantic map's statements and short plates, About the Series' and Archival Analytics' corpus lines, the method appendix, the packet's coverage and a collection page's citation-only card. Two have no call yet, `WordCloudAnalyticsExport`'s and `CollectionWordCloud`'s, since the web puts no word cloud in a file.
- **Step 3:** the On This Server lens takes its name and its key from the kit, so `onThisServer` and `onThisServerLegend` are gone, and the save's question takes its coverage from it. The browser still writes the coverage phrase itself, from the counts it has. `SearchSetParityTests` and `CorpusDerivationParityTests` hold it to `coverageDescription(for: .server)`, which costs less than a sentence sent beside each count.
- **Step 4:** the tests it names hold the server's words, and the parity tests give their own exports `.server`, so an export that lost its place would fail them.
- **Step 5:** the four records say so.

## What still speaks of a device

At `4313ab3a`, these of the kit's sentences take no place, and the server says each in its own words by replacing the phrase in the finished sentence. A parity test holds each phrase to the kit's, so a pin move that rewords one fails until the web follows. A change upstream would give each the parameter that #2311 gave the rest. None is filed.

| The kit's | The device's phrase | Where the server replaces it |
| --- | --- | --- |
| `SourceExplorerCopy.noNeighbors(_:)` and `emptyNeighborsList(_:isScoped:)` | "in your indexed volumes", "everything you’ve indexed", "You can index more volumes and look again." | `ArchivalNeighborsWords` (`ArchivalNeighbors.swift`) |
| Search's sentences for a search that found nothing or was refused (`ZeroResultCopy`, `QueryInspectorCopy`) | "you’ve indexed", "on this device", "The app refused" | `SearchScreenWords` (`Search.swift`) |
| The facet panel's (`FacetPanelCopy`) | "The app read the source notes of", "The app is still preparing subjects for your library" | the table in `Facets.swift` |
| A Meaning search's (`SemanticSearchCopy`, and a held list's row, `SearchLayering`) | "this device’s index", "volumes you haven’t downloaded", and the match files to download | `MeaningSearchWords` (`MeaningSearch.swift`) |
| The line for one of the reader's own sets on the semantic map | "on this device" | `SemanticMapSets.swift` |
| What a visit of the graph's documents lists (`visitBasis`) | "On this device" | `CrossReferenceGraph.swift` |
| Your Library's introduction (`ArchivalCounts.libraryIntro`) | "you’ve indexed" | `ArchivalLibrary.swift` |
| The quotation check before an export (`ExcerptVerifier`), and a preview's missing volumes (`CollectionScreenCopy.previewMissingVolumes`) | "its volume is not downloaded", "not downloaded" | `CollectionExports.swift`, `Collections.swift` |
| What a review's check of a quotation found (`ExcerptReview.findingLine`) | "on this device" | `DocumentChangeWords` (`Reviews.swift`) |
| A collection's file from a newer version (`NativeCollectionError.unsupportedVersion`) | "Update the app to open it." | `CollectionFiles.swift` |
| A template saved (`CollectionSavedTemplates.savedSentence`) | ", on each of your devices." | `CollectionWords` (`Collections.swift`) |
| Why Source Explorer's pre-1906 section wasn't checked (`CentralFilesClassifier.NotCheckedReason.message`) | "on this device", "Close Source Explorer and open it again." | the browser's own words, `copy.sources.notChecked` |
| A word cloud's caveat in a file (`WordCloudAnalyticsExport.kindOfWordCaveat`) | the tagger of the reader's device | nowhere yet: the web exports no cloud, and would need this first |
