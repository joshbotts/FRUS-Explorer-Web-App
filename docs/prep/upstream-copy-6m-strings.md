# Upstream: Copy-6m's strings in the kit (FRUS-Explorer#2196)

FRUS-Explorer#2202, merged as `91183029`, the app's row Copy-6m. It builds the sentences of four paths in FRUSCoreKit: Search, the reader, Collections and the first run. Its hand-over, the pull request's last comment, lists each new public declaration by file, with its signature:

- `FRUSCoreKit/Collections/`: `CollectionExportSentence`, `CollectionPickerCopy`, `CollectionPickerOutcome` and `CollectionScreenCopy`;
- `FRUSCoreKit/DocumentView/`: `ReaderCopy` and `UserTagPickerCopy`;
- `FRUSCoreKit/Onboarding/OnboardingCopy.swift`;
- `FRUSCoreKit/Search/`: `ChecklistCopy`, `CollocationCaveatCopy`, `ResultSelectionCopy`, `ResultSetScope`, `SearchLayerCopy`, `SearchScreenCopy` (`EmptyLibraryCopy`, `MacResultCountCopy`, `SearchScopeCopy`, `ZeroResultCopy`, `QueryInspectorCopy` and `FacetPanelCopy`), and `SemanticSearchCopy`'s `SemanticModelOfferCopy`;
- `CrossReferenceError.description`, the store's words, where `errorDescription` now gives a reader's.

It reworded 41 strings under their keys and retired 18 keys for 24 new ones. Every string it reworded is in a kit file, so it left none in the app's files to mirror again. Each function that writes a count takes `locale:`. Where the Mac's sentence differs from iPhone and iPad's, a function takes `platform:`, whose `current` is `.iOS` on Linux.

Two merges at the same pin build on it: L122 (FRUS-Explorer#2204) gives `ZeroResultCopy.explanation(for:)` a `ZeroResultDecomposition`, and the copy pass (#2205) contracts the sentences on screen.

## The web's steps

The hand-over's, in brief:

1. **The pin move:** S37a's, to `1.1-release`, by COORDINATION §5's checklist.
2. **The server (rule 4):** each new kit function replaces the web's copy of its text.
   - Where the server builds the same text, it calls the function.
   - Where the browser builds it, the server sends the function's text in its answer.
   - Where a kit sentence speaks of a device, keep the server's words.
3. **The browser:** delete each `web/src/copy.ts` entry the server now sends, and copy each string reworded in an app file again (none).
4. **Tests:** re-point or delete each held line that moved, then run `scripts/swift test`, `scripts/npm test` and the e2e specs that check these texts.
5. **Records:** COORDINATION §1's rows, the log's entry, PLAN's S37a.

## Taken

By S37a's pin move to the tag `1.1-release` (`a07411b7`), steps 1 to 5 (the log's entry, Session 37a). Each sentence went one of four ways:

- **Sent.** The browser built it from values in one answer. The server now builds the kit's sentence and sends it in that answer, and `copy.ts` no longer says it.
- **Called.** The server built it already, and now calls the kit.
- **Kept.** It is a label or a static sentence, or the browser builds it from its own state (a selection, the checklist's marks, a toggle) or from two answers. It stays in `copy.ts`, word for word the kit's, and a parity test holds it to the kit's file.
- **In the server's words.** It speaks of the device. It is the kit's sentence with the device's phrase replaced by the server's, and is listed below for #2197.

### Sent

| The kit's | The answer's field | Shown in |
| --- | --- | --- |
| `QueryInspectorCopy.countLine(for:)` and `stemWarning(term:stem:)` | `GET /search/inspect`: each term's `countLine` and `stemWarning` | the Query Inspector's rows |
| `QueryInspectorCopy.filterOnly`, `refusedNear(_:)`, `refused`, `approximateCaption`, `expressionsDiffer`, `notAppliedDetail` and `denominator(indexedVolumeCount:)` | `inspection.words`, by the rules of the app's `QueryInspectorView` | the strip |
| `ZeroResultCopy.explanation(for:)` and `denominator(indexedVolumeCount:)`, over `QueryInspector.zeroResultDecomposition(parameters:)` (L122's web step) | `zeroResult`, with `emptyConjuncts=true` | the view of a search that found nothing |
| `FacetPanelCopy.pageRange`, `filterMatchesNothing`, `undated`, `stoppedAt`, `provenanceCoverage`, `provenanceDescriptiveOnly`, `subjectsCoverage` and `concentration` | `GET /search/facets`: `words`, by the rules of the app's `FacetPanelView` | each section |
| `ResultSetScope.headerDescription` for the Meaning route | `GET /search/meaning`: `header` | the results header |
| `CollocationCaveatCopy.rowCounts` and `rowCountsUnpriced` | `GET /search/collocates`: each row's `counts` | Collocates |
| `CollectionScreenCopy.listRowCount` | `GET /me/collections`: each row's `countLine` | the Collections list |
| `CollectionScreenCopy.citationsResolved(_:of:)` and `citationsToReview` | Add Documents' citations: `tally` and `toReview` | the paste's tally |
| `CollectionScreenCopy.previewMissingVolumes`, in the server's words | a collection's `volumesNotHeldLine` | the preview's bar |
| `ReaderCopy.personMentionCount` | the reader's link target: `mentionLine` | a person's card |

### Called

- `ResultSetScope`, over a layer's values (`SearchWithin.swift`'s `LayerScope.kit`): the results header, a capture's warnings, its provenance and whether it is partial. `SearchLayerCopy.unrankedHeader` and `swapHelp` too.
- `ResultSetScope` over a capture's values (`WorkingCorpora.swift`), for Save as Working Corpus.
- The Meaning mode's sentences (`MeaningSearch.swift`).
- `ResultSetScope.collocationNote` and `CollocationCaveatCopy.bounded`, `omitted` and `unpriced`, for Collocates' caveat.

### Kept, each held to the kit's file

- **Search:** `SearchLayerCopy`'s labels and helps (`swapLabel`, `leftAnnouncement`, `saveSearchUnavailable`, and `searchWithinResultsHelp`'s three, the last ranking the whole match); `ChecklistCopy` (the strip, Mark Page Reviewed, Undo and what each says aloud); and `ResultSelectionCopy`'s labels for a working corpus's selection.
- **The facet panel's headline and the line under it** (`FacetPanelCopy.preambleHeadline` for a keyword search, and `preambleDetail`). The count is the search's, another answer than a section's. The browser shows the headline once the search has its count, since the kit's sentence for a total it couldn't count is not one a loading search has earned.
- **The timeline's caption** (`ResultSetScope.timelineBiasCaption` for a keyword search). The browser shows it by the app's rule, over the timeline's answer and the search's count.
- **What a narrowing made of the match** (`MacResultCountCopy.narrowedFrom`), after the web's own count line. The web draws its middle dot.
- **Collections:** the list's banner (`filterBannerShowingAll` and `filterBannerFiltered`), which follows the reader's toggle over two answers; the picker's title, marks, failure title and announcements (`CollectionPickerCopy`, with `CollectionPickerOutcome`'s rule and pause); Add Documents' button and its toast (`addButton` and `addedToast`), which count the reader's choice; and the preview's bar past its cap (`previewCapNotice`), which the browser shows by its Render All, over a count a smart collection's search answers.

### Not on the web

- `MacResultCountCopy.countLine` and `capTooltip`: the Mac window's count line. The web's line is its own since S11, a count, the page and the volumes served.
- `SearchScopeCopy`: iPhone and iPad's chip.
- `EmptyLibraryCopy` and `OnboardingCopy`: a device's first run and its empty library. A server's empty state is its own administration.
- `UserTagPickerCopy`, and `ResultSelectionCopy`'s outcomes (tagged, added, removed, dropped and Undo's failure): the web has no multi-document tagging or adding from a selection.
- `SearchFinishAnnouncement`: what VoiceOver hears when a search finishes. The web's count line is a status region, said as it changes.
- `SemanticModelOfferCopy`: a server has no model for a reader to download.
- `SearchLayerCopy.heldEngineHelp`: the web hides Search by while a list is held, so there is no engine to explain.
- `CollectionExportSentence`: the export sheet's sentence since L35. A host can't make the tally it is written from, since `CollectionExportTally`'s initializers are internal at the pin. So the web's sheet, from the editor and, since S33f, from the Collections list, says `Collection.compositionSummarySentence`'s, held in `CollectionExportParityTests`, and doesn't say what the server lacks before Export. The owner chose on 15 December to ship S33f without both lines. The initializer was filed as [FRUS-Explorer#2273](https://github.com/joshbotts/FRUS-Explorer/issues/2273), with the web's steps in `upstream-export-tally-init.md`.
- `CrossReferenceError`: the server's graph routes answer with problems of their own.

### In the server's words (rule 5), for FRUS-Explorer#2197

Each is the kit's sentence with the phrase on the left replaced by the one on the right, and each replacement is held to a sentence the kit says, so that a pin move that rewords one fails until the web follows it.

| The kit's sentence | The device's phrase | The server's | Where |
| --- | --- | --- | --- |
| `QueryInspectorCopy.countLine(for:)` | across everything you’ve indexed | across everything this server has indexed | `SearchScreenWords` (`Search.swift`) |
| `QueryInspectorCopy.denominator` | indexed on this device, not the whole published series | indexed on this server, not the whole published series | the same |
| `QueryInspectorCopy.refusedNear` | The app refused the query | The server refused the query | the same |
| `ZeroResultCopy.denominator` | No results here means none in what you’ve indexed: the %@ on this device. | No results here means none in what this server has indexed: the %@. | the same |
| `FacetPanelCopy.provenanceCoverage` | The app read the source notes of | The server read the source notes of | `FacetRoutes.replacements` (`Facets.swift`) |
| `FacetPanelCopy.subjectsCoverage`, while subjects are prepared | The app is still preparing subjects for your library | The server is still preparing subjects for its library | the same |
| `CollectionScreenCopy.previewMissingVolumes` | not downloaded | not on this server | `CollectionWords` (`Collections.swift`) |
| `WorkingCorpusCapture.statement(coverage:notes:locale:)`, the save's question, over `WorkingCorpusResolver`'s coverage | indexed on this device | indexed on this server | `WorkingCorpora.swift` |
| `CollectionSavedTemplates.savedSentence(name:)`, a template saved (S33f) | , on each of your devices. | on this server. | `CollectionWords.templateSaved` (`Collections.swift`) |
| The Meaning mode's sentences (`SemanticSearchCopy`), and a held Meaning list's row (`SearchLayering`'s) | on this device; this device’s index; The app couldn’t rank; the app has no match data; volumes you haven’t downloaded; volumes you have not downloaded; a volume you have not downloaded; Settings' download remedies | on this server; this server’s index; The server couldn’t rank; the server has no match data; volumes this server does not serve, for both; a volume this server does not serve; what is so, or nothing | `MeaningSearchWords` (`MeaningSearch.swift`) |

The web's own sentence stands in for these kit sentences, which speak of a device the web has no counterpart of:

- `ReaderCopy.crossReferenceDownloadMessage`: the web's reader says "The linked document is in “title”, which isn’t on this server." (`copy.ts`'s `linkNotOnServer`).
- `ReaderCopy.volumeMissingDetail`, `EmptyLibraryCopy`'s titles and details, and `CollectionScreenCopy.previewVolumesUnavailable`: a server downloads no volume, so the web never shows them.
- `CollectionPickerCopy.addFailureSave` and `UserTagPickerCopy.addFailureSave` ("The app couldn’t save…"): the server answers a failed write with a problem of its own.

The kit's export text keeps its device sentences, as the README's Known gaps says: the export is the kit's file, byte for byte the app's. These are the plates' "this device has indexed", the CSV's corpus caveat, the packet's coverage ("indexed on this device"), the method appendix, and the preview frame's "Volume not downloaded — citation only".

Since S33c, a screen shows one of them too. The headnote card's chip in a collection's inspector is read as the line an export prints under the headnote (`CollectionAIAttribution.headnoteLabel(writer:label:)`, L69), as the app's chip is read. A headnote Apple Intelligence wrote is therefore read on the web as "Headnote by Apple Intelligence (on-device)". The phrase says where the model ran when it wrote the headnote, on the Mac, iPhone or iPad of whoever compiled the collection, so it stays true on the web, where no model writes a headnote. It is listed here for #2197 all the same, since the web's reader has no device in the sentence.

Two of the app's own view lines, which the web mirrors, say the web's place where the app names a device. They are the app's words, not the kit's, so #2197 doesn't reach them. They are listed so that a pin move that rewords either one finds both:

- Since S33e, the export sheet's lines about the paper size (`CollectionExportSheet`'s) say "in this browser" where the app says "on this device", since the browser keeps the choice (`copy.ts`'s `paperCaption…` and `pageFooter`).
- Since S33f, Your Templates' footer (`collection.savedTemplate.footer`, `CollectionCompositionRows`) says "for every collection on this server" where the app says "for every collection, on each of your devices" (`copy.ts`'s `savedTemplatesFooter`), held to the app's footer in `CollectionParityTests`.

The format an export from a collection's sheet opens on (L35, `CollectionExportFormatMemory`) is kept in this browser, under the app's key, as the app keeps it on a device. No line says where it is kept, on the web or in the app.
