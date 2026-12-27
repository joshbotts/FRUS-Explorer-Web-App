# Upstream: six of the kit's members are public (FRUS-Explorer#2432)

Filed on 26 December 2026, from what S38a found. The same day a web session opened [FRUS-Explorer#2434](https://github.com/joshbotts/FRUS-Explorer/pull/2434) for it, together with #2433 (`upstream-linux-sqlite-tests.md`), cut from `v2` at `1f224be9`. It merged that day, at 20:53 UTC, as `c43039b7`, and the pin moved there the same evening (Taken, below). The lines below are the web's at `main` `9fc3fe25`, and the app's at the pin before, `4313ab3a`.

**S42b needs it,** in wave 6: without `FacetBucket`'s initializer the server can't have the kit sort and filter the volumes' rows by name, as the app's panel does. So the pull request and a pin move past it land before S42b starts. PLAN's row for S42b ended by telling its session to file an issue for this and leave the names for the next pin move. That issue is #2432, so those words went with the pin move, and the names stay in the row.

## What it makes public

| Member | What the web does without it |
| --- | --- |
| `FacetBucket.init(key:label:count:)` | Its facets name a volume by its id (`Facets.swift` :327–341) |
| `QueryInspector.refusesExclusionsAlone(_:)` and `refusesNesting(_:)` | `SearchQueryRefusal` keeps a copy of each (`Search.swift` :434–460) |
| `SemanticMapPlateScope.insideQuotes(_:)` and `quotedList(_:locale:)` | `ServerWords.swift` :22–50 keeps a copy of each |
| `CollectionUsageIndex.hasRow(forCollectionId:)` | For an empty network whose focus has partners, the server ranks every collection over the whole series, to learn whether the index has a row for one (`ArchivalNetwork.swift` :204–209 and :293–302) |

The five functions change by the one word. The initializer was the compiler's, and is written out with the same parameters. Nothing that calls them changes.

## The pin move's steps

1. **The pin,** to a `v2` commit at or past the merge, in a pull request of its own, by COORDINATION §5's checklist. `Package.swift` needs nothing for it.
   - **The golden files go stale,** since the kit's files are in their digest. The pull request changes nothing on the indexing path, and no Swift file changed between the pin and `1f224be9`. So S38a's export can serve again, if the owner agrees and `v2` has gained nothing else that matters. The app's build 1867 made it. If the app's build has moved on by then, `ReusedExports.all` (`Tests/ParityFormat/Provenance.swift` :78) needs a line for the export, or `make-golden` refuses it.
2. **The copies go:**
   - **`Search.swift`:** `SearchQueryRefusal.init?` (:408) asks `QueryInspector` the two questions, in the order it asks them now, which is the app's. `standIn`, `probe(_:)` and the two rules go, and the doc comment above the type no longer says that the kit keeps them.
   - **`ServerWords.swift`:** `insideQuotes(_:)` and `quotedList(_:)` go, and `serverCouldNotRead` stays. Their callers name the kit's: `AboutSeries.swift` :616 and :621, `CorpusAnalytics.swift` :1060 and :1078, and `CollectionContent.swift` :301, which gives `quotedList` its `locale: SearchItem.locale`. The kit's sets the web's own last item, "and 2 other documents", as the copy did. The head of the file (:1–2), `CollectionContent.swift` :297 and `web/src/quotes.test.ts` :1 no longer speak of the server's copies.
   - **`ArchivalNetwork.swift`:** `matchedCollectionIds(_:)` and the view's `isMatched` go. The sentence (:466) takes `isMatched: usage?.hasRow(forCollectionId: graph.focus.id) ?? false`, which is the app's own line, and the route (:204–209) answers from the view at once.
   - **`Facets.swift`** shows the id until S42b. Its comment (:330–331) no longer says that the kit keeps the initializer to itself, nor points to COORDINATION.
   - **The browser's `insideQuotes`** (`web/src/quotes.ts`) stays, since it can't call the kit.
3. **The tests:**
   - `ServerWordsParityTests`: `aNamesMarksAreSetAsTheKitSetsThem` loses its line on the server's copy (:148), and still holds the browser's to the kit's. `aListOfNamesHasItsCommasInsideTheMarks` (:156) loses its loop over the two copies (:157–163). Its other lines ask `SummariesNotStored.naming(_:)`, the list's one caller, so that the web's own end is still held. They give it bare names, since it adds the marks, and five of them for "and 2 other documents", since it names three at most. Its comment (:154–155) no longer says "for any number of names".
   - `ArchivalAndSeriesParityTests`: `theMatchedCollectionsAreTheUsageIndexs` (:488) and its `UsageRows` (:471) go. `everyNetworkIsTheKits` holds each empty network's sentence to the kit's already.
   - `ArchivalAndSeriesMirrorParityTests`: the server's lines quoted at :323, :513 and :742 change with the code, to `isMatched: usage?.hasRow(forCollectionId: graph.focus.id) ?? false` and, twice, `SemanticMapPlateScope.insideQuotes(`. Each stays beside the app's. The comment at :320–321 goes.
   - `QueryInspectorAPIParityTests.aRefusedSearchHasTheAppsReason` passes as it is. Its comment (:213) no longer says that the kit keeps the rules to itself.
   - `AnalyticsMirrorParityTests` :233 and :249 pass as they are, since each quotes the line from `insideQuotes(` on.
4. **`scripts/kit-tests-left-out`:** both names come out, each with the reason above it (:8–10 and :12–15), for #2433 (`upstream-linux-sqlite-tests.md`).
5. **The records:**
   - **COORDINATION §5:** the two bullets go, on the two tests (:509) and on the rules that the kit keeps to itself (:510). The paragraph above them (:508) no longer counts three things left upstream, and says that a volume's name in the facets waits for S42b. Phase 6's line (:466) counts this pull request beside S38g's.
   - **COORDINATION §1's row (:43)** no longer says that two of the kit's tests are left out.
   - **PLAN:** the end of S42b's row (:1019), as above, and a row for Mac check 45 after 44's (:1305).
   - **The move's entry in the log,** and a Taken section in each of the two hand-overs.

**The code of steps 2 and 3 was tried on 26 December,** over the pull request's kit files, and taken back: 10 files, 26 lines in and 145 out. The server and its parity tests build, with no new warning. Of FRUSParityTests' 539 tests, 21 fail, each of them because a golden file is stale, as step 1 expects. The rest pass, those of the five suites above among them.

## Then, S42b: a volume's name in the facets

S42b has `buckets(_:in:)` (`Facets.swift` :332) make each volume's row again with `FacetBucket(key:label:count:)`, as the app's `FacetPanelView.rows(for:in:)` does (:987). It then needs the catalogue, from the routes (:216 and :269) and from `FacetsAPIParityTests` (:58, :161, :190 and :221). The rows are sorted and filtered after that (:216), so both go by the name, as in the app. The label is the app's `volumeLabel(_:entry:)` (:1106): the volume's topic and then its tag, "Germany and Austria · 1948 v2"; the tag alone where the title says no more; and the id where the catalogue has no entry. The kit's `VolumeLabels.distilledVolumeLabelParts(volumeId:subseries:title:)`, public already, gives the two parts. A row's key stays the id, so what a reader chooses (:269) and an address with it stay as they are.

## Taken

By the pin's move to `c43039b7` on 26 December (the log's entry, Session 38g, second follow-up), steps 1 to 5:
- **Step 1:** the golden files were made again from S38a's export, by the owner's choice, and only their provenance and the index summary's timings changed.
- **Step 2:** the four copies and the ranking are gone, and each caller names the kit's. Over the fixtures the server's answers, recorded before and after, are the same byte for byte. One thing differs that the fixtures can't show: in a list, after a name that holds an Arabic or a Hebrew letter, the kit's `quotedList(_:locale:)` leaves the comma outside the quotation mark, where the copy put it inside. The app's lists do the same, so it's the kit's to mend, and it has been filed as [FRUS-Explorer#2435](https://github.com/joshbotts/FRUS-Explorer/issues/2435) since 27 December.
- **Step 3:** the tests that held the copies are gone, and the rest changed as above.
- **Step 4:** `scripts/kit-tests-left-out` is empty.
- **Step 5:** the records say so.

S42b's part is still to do. `Facets.swift` changed by its comment alone, so the lines above still hold.
