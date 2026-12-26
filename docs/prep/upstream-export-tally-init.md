# Upstream: CollectionExportTally's counting initializer is public (FRUS-Explorer#2273)

Filed on 15 December 2026 by S33f, on the owner's word, read at `v2` `7b52db9d` and at the web's pin, `a07411b7` (`1.1-release`), where `FRUSCoreKit/Collections/CollectionExportSentence.swift` is the same.

On 19 December S38g opened [FRUS-Explorer#2311](https://github.com/joshbotts/FRUS-Explorer/pull/2311) for it, together with #2197 (`upstream-host-place-words.md`), cut from `v2` at `c5f27b39`. There the initializer is `public init(documents resolved: [CollectionExportDocument], options: CollectionExportOptions)`, as the issue asked, and `init()` stays internal. It merged on 20 December as `bb54ab91`.

## Why the web waits for it

The export sheet's sentence, which says what an export will print (L35, J9, decision 192), is the kit's since Copy-6m (FRUS-Explorer#2202): `CollectionExportSentence.text(for:prints:drawsWordCloud:locale:)` writes it from a `CollectionExportTally`. The type and its counts are public, but both initializers are internal (about :222 and :227), so a host outside the app can't make a tally. So the web's sheet, from the editor and since S33f from the Collections list, says 1.0's sentence from the collection's defaults (`exportRules.ts`'s `compositionSentence`, `Collection.compositionSummarySentence`), held in `CollectionExportParityTests`. It doesn't say what the server lacks for the export before Export (J11, #2018), which the app's sheet says from the same tally's `summariesToWrite` (`deviceLacks`, about :1341 of `CollectionExportSheet.swift`); the server says it when Export is pressed, through its `SUMMARY_NOT_STORED` refusal. The owner chose on 15 December to ship S33f without both lines rather than stand in for the kit's initializer.

## The web's steps

1. **The pin move** past the merge, in a pull request of its own, by COORDINATION §5's checklist. `Package.swift` needs nothing for it.
2. **The server counts what the export prints.** Resolve the collection as an export does, through `CollectionExports.swift`'s assembly and data source, with the `.preview` purpose `CollectionContentResolver.exportTally` uses (about :704 at `v2`). Count with `CollectionExportTally(documents:options:)` and `CollectionExportOptions(composing:)`, and answer, for each format in the grid:
   - the kit's sentence, `CollectionExportSentence.text(for:prints:drawsWordCloud:locale:)`, with `Prints` mapped from the format as the app's `ExportFormat.sentencePrints` does;
   - what the server lacks before Export, the app's `deviceLacks`: for PDF, HTML and Word, the documents at Summary only with no stored summary (`summariesToWrite`), in the words of the server's `SUMMARY_NOT_STORED` refusal. A server has no Apple Intelligence (PLAN's rule 5).

   Keep this out of S33g's `GET …/preview` and its policy.
3. **The browser:** `CollectionExportSheet.tsx` says the server's sentence for the format chosen where it says `compositionSentence` now, and the lacks line above Export.
4. **Tests:**
   - `CollectionExportParityTests`' check that the tally's initializer is internal fails at the move by design. Replace it with holds on the app's lines: the sentence over the tally (about :144), `deviceLacks` (about :1341) and `sentencePrints`.
   - Add a server test of the sentence and the lacks line over the fixtures for each format.
   - Add vitest for the sheet, and a step in `web/e2e/collection-exports.spec.ts`.
5. **Records:** the pin move's DEVLOG entry names it, answering Session 33f's note on the tally, and SPEC's export sheet, README's Known gaps and COORDINATION §5 follow it.

## Taken

By S38a's pin move to `1.1.1-release` (the log's entry, Session 38a), steps 1 to 5:
- **Step 2:** `GET /api/v1/me/collections/{id}/export-sentences`, and a team's, answers for each format the server exports the kit's sentence and, where one is lacking, what the server lacks. It's counted from the collection and the space's research alone, so no volume is read to say it. It promises no word cloud, since the server draws none. `lacks` is what the export would be refused with (`SUMMARY_NOT_STORED`, or a prompt no longer there or not chosen), written by the code that refuses it.
- **Step 3:** the sheet says the sentence for the format chosen, and "Counting what this export prints…" until it has it, or why it couldn't be counted. What the server lacks is under it, before Export. It's asked for each time the sheet opens. `compositionSentence` is gone.
- **Step 4:** `CollectionExportTests.eachExportsSentenceSaysWhatItPrints` and `whatTheServerLacksForAnExportIsSaidInTheWordsItStopsWith`, `CollectionFileTests` for a smart collection, `CollectionExportParityTests` for the kit's own count of three collections and the app's lines, `CollectionExport.test.tsx`, and a step in `web/e2e/collection-exports.spec.ts`.
- **Step 5:** the records say so.
