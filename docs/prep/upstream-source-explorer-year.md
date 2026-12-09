# Upstream: Source Explorer's export and views read one year (FRUS-Explorer#1976)

FRUS-Explorer#2025, merged as `e3260a95`. The choice: the views fall back to the document's date (decision 175, "A: views fall back to the index's date"). And one choice more of the owner's, made as the row measured what the fallback reaches (2026-11-26, decision 206): where a pre-1906 dateline prints no date, the country series looks the document's rolls up by the index's date.

What changed in the kit:
- `IndexingPipeline.SourceExplorerFacts` carries the document's first and last day as `document_dates` stores them (`dateISO`, `dateISOMax`), read with the facts by `sourceExplorerFacts(volumeId:documentId:)`.
- `SourceExplorerDocumentContext.hydrate` takes the route's year, else the dateline's, else the index's date's (`year(dateline:indexDateISO:)`). The gate calls a hydrated year of 1906 or later not applicable before it asks for a dateline, so a 1909 document with no dateline reads "not applicable" rather than "no dateline".
- `SourceExplorerDocumentContext.year(of:)`, public: the same year for a parsed document, over `IndexingPipeline.extractDateline(from:)` and `extractDateRange(from:dateTimeMin:dateTimeMax:)`, the functions the index stores them by. The export reads it.
- `CountrySeriesRollDates` (public): the dateline's day, else the index's days (a span for a document dated across several), unless a dateline that prints a year alone names one they do not fall in; `SourceExplorerDocumentContext.rollDates`; `SourceExplorerResolution.documentRollsAreIndexDated`, and the sentence both Apple views show above such rolls, `CountrySeriesRollDates.indexedNote`.
- The export: `SourceExplorerExportGeneratorCore` depends on FRUSCoreKit (only `DocumentYearExtractor.swift` imports it, since the kit declares `CentralFilesIndex`, `NumericalFileIndex` and `VolumeSourcesIndex` too). `DocumentYearExtractor` is an enum, and `extract(fromXML:named:)` is `async throws` and parses the volume with the kit; `SourceExplorerExportRunner.run` and `run(volumesDir:…)` are `async`.

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `e3260a95`. The golden files take the owner's choice of export.
2. **The server:** its Source Explorer route passes no year and lets the kit's hydration give one (`Sources/FRUSLightAPI/SourceExplorer.swift`, about :469). The views now fall back to the document's date in the kit, so nothing changes in the route. Its package must give `SourceExplorerExportGeneratorCore` FRUSCoreKit as a dependency, and check 8's comparator reads a year through `try await DocumentYearExtractor.extract(fromXML:named:)`.
3. **Check 8:** run `frus-parity check-source-explorer` over the full corpus again.
   - S22d's undated rule (3,343 records at S25b) and S25b's year rule (4,832 records, 23 of them the app's questions) should both find none; record what they find.
   - Keep the rules as tripwires that fail if one comes back, or remove them.
   - Record the counts in SPEC's check 8 paragraph and in a DEVLOG entry above Session 25b's.
4. **The pre-1906 section,** if the web draws it: a document whose dateline prints no date is matched by the index's days, and `documentRollsAreIndexDated` says when to show `CountrySeriesRollDates.indexedNote`. Measured over the full v76 index, 678 of the 46,326 pre-1906 candidates' outcomes move: the 462 that printed no year leave "not checked" (230 resolve, with a median of 6 rolls; 212 find no match; 20 sit outside the volume's structure); 8 of 1906 and 62 with no dateline read "not applicable"; 141 that print a year alone or a day-first date list fewer rolls (10,689 in all to 1,218), and of those 2 now resolve and 1 finds none; and the 5 misread years read "not applicable".

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 2, and step 3 but its run:
- `Package.swift` gives `SourceExplorerExportGeneratorCore` FRUSCoreKit (the watch's issue #176), and check 8's comparator reads the export's year through `try await DocumentYearExtractor.extract(fromXML:named:volumeId:)`.
- The route is unchanged: it passes no year, and the kit's hydration gives the one rule's.
- S22d's undated rule and S25b's year rule are gone, with the command's `--undated`, and not kept as tripwires: the check holds the API's year to the export's, so a record either rule held is a difference (`SourceExplorerYearRuleTests`). Over the fixtures, every one of the 245 source notes is the generator's record.
- The full corpus's run is still to come (COORDINATION §5).
- Step 4, the pre-1906 section's roll note, is PLAN's S35a.

By PLAN's S35a (the log's entry, Session 35a), step 4: the pre-1906 section's answer carries `rollsNote`, the kit's `SourceExplorerResolution.documentRollsNote`. That is `CountrySeriesRollDates.indexedNote` where the dateline prints no date, and, since #2180, `correctedNote` where the Office of the Historian's editors mark the date misprinted. The browser shows it under the section's opening line, where both of the app's views print it.
