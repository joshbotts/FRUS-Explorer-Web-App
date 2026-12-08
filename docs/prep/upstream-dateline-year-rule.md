# Upstream: the dateline year rule reads Zulu times, day-first dates and the editors' brackets (FRUS-Explorer#1975)

FRUS-Explorer#2025, merged as `e3260a95`. Where the rule now lives: `FRUSCoreKit/SourceExplorer/CentralFilesClassifier.swift`, `datelineDateISO(from:)` and `documentYear(fromDateline:)`. The app's `DocumentView.extractYear(from:)` and `MacDocumentView.extractYear(from:)` forward to it and the Research rail calls it; `SourceExplorerDocumentContext.year(dateline:indexDateISO:)` and `year(of:)` read it (#1976).

The rule, as merged: a day-first date (`15 December, 1918`) is a date, and the earlier of the two forms is the sent date; the year ends before an ASCII letter, so `1515Z` is no year; the editors' bracketed year after the year (`1940 [1941]`, `1944[1945]`) is the year; the year is held to 1600–2029. Three of these are the owner's choices over the issue's wording (2026-11-26, decisions 203 to 205 of the plan of record): the floor is 1600, not 1800, which keeps nine correct pre-1800 dates (the Massachusetts Bay charter of March 4, 1628 among them); the year's end is "not followed by an ASCII letter", not a word boundary, which keeps `November 30, 18811.` and `September 4, 1963è8 p.m.`, which a word boundary refused; and the editors' year is read in all 32 datelines that print a bracket, not the issue's 21.

Measured over the 301,070 datelines a full v76 index stores (a harness over a full v76 index of the corpus at `6170e4b32`, run at `bbe6686c` and at the branch): 41 documents change year: the issue's 27, the 3 misprints the range refuses (1291, 7928, 1054), and 11 more brackets, where the TEI's own date follows the original's slip as the dateline rule did (frus1925v02 d17, `Habana, October 22, 1924 [1925]`, is dated 1924-10-22 by its `frus:doc-dateTime-min`), so check 8 never saw them; 4,058 gain a day, 2 of them before 1906.

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `e3260a95`. The golden files take the owner's choice of export.
2. **Nothing in the server changes.** Its Source Explorer route passes no year and lets the kit's hydration read the dateline (`Sources/FRUSLightAPI/SourceExplorer.swift`, about :469). Check 8's `KitViewsYear` asks the same resolution, so the harness follows the new rule too.
3. **Check 8:** run `frus-parity check-source-explorer --app-questions` over the full corpus again.
   - Of S25b's 156 records of kind `anotherYear`, the 27 the rule misread should now read the right year; record how many remain.
   - Eleven records whose dateline and attribute agreed on a slip now read the editors' year in both the views and the export, so neither side reports them; their `document_dates` year is still the slip's, which Search and Chronology read.
   - Record the counts in SPEC's check 8 paragraph and in a DEVLOG entry above Session 25b's.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 2: nothing in the server changes. `KitViewsYear`, check 8's reading of the views' year, is gone with the year rules, since the export and both views read one year (#1976), and so is `--app-questions`. Step 3's full-corpus run is still to come (COORDINATION §5): it runs without the flag, and a record whose year the server reads otherwise is a difference.
