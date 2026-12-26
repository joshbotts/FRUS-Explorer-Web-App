# Upstream: a collection file's kept passages print again when no highlight is chosen (FRUS-Explorer#2217)

FRUS-Explorer#2283, merged as `d6d1ae73`. The app's device pass of 12 December found it: unchecking the last highlight of a document whose collection file kept passages stored the none-chosen marker, which printed nothing, while the settings said the file's passages print. The same pull request closes FRUS-Explorer#2219 (`upstream-printed-headings.md`) and #2277.

What changed in the kit (`FRUSCoreKit/Collections/CollectionSelectedPassages.swift`):
- **A selection that names no highlight prints the file's kept passages,** `noneChosen` included, where it printed nothing: `candidates` reads the selection with `choosesNoHighlight(_:)`, which is new and public. An entry that keeps no file's passages is as it was: "none chosen" prints its heading only (decision 281).
- **The write is a rule of the kit's:** `selection(afterSetting:included:in:highlightIds:keepsFilePassages:)`, new and public. Unchecking the last highlight of an entry that keeps a file's passages stores the empty selection, so those print again, as the settings say.

What changed in the app only:
- The inspector writes through the kit's rule, and `importedPassagesPrint` reads `choosesNoHighlight`.
- The caption over the highlights at Selected passages has a second text for such an entry, `collection.inspector.highlight.passagesCaption.fileKept`: "At Selected passages, the selected passages are this document’s text, and the rest of it is left out. Unselecting every one prints the passages from the collection file instead. Highlights in body says whether the passages print in their colors."

## The web's steps

1. **The pin move** past it, by COORDINATION §5's checklist.
2. **The server's copy of the write,** `CollectionEditing.setHighlightIncluded` and its `importedPassagesPrint`. In the passages-depth branch, store `CollectionSelectedPassages.selection(afterSetting: id, included: include, in: held, highlightIds: allIds, keepsFilePassages: !importedPassages(of: entry).isEmpty)`, and return. In `importedPassagesPrint`, read `choosesNoHighlight` for `.isEmpty`.
3. **The browser:** `EntryInspector.tsx` shows the second caption where `data.passages.fromFile` isn't empty, and `copy.ts`'s `collectionInspector` block gains it beside `passagesCaption`.
4. **Two tests that quote what changed:** `CollectionParityTests`' `passagesWritten`, and `CollectionFileTests`' step that pins #2217 as the app had it. With the server following the app, unchecking the highlight stores the empty selection, `fromFilePrints` is true, the chip counts the file's passage, and the preview prints it.

## Taken

By S38a's pin move to `1.1.1-release` (the log's entry, Session 38a), steps 1 to 4:
- **Step 2:** the server's copy of the write stores what the kit's `selection(afterSetting:…)` leaves, and `importedPassagesPrint` reads `choosesNoHighlight`.
- **Step 3:** the inspector says the second caption for a document that keeps a file's passages.
- **Step 4:** `CollectionFileTests.aFileCarriesADocumentsPassagesAndAnImportPrintsThem` unchecks the last highlight and holds that the file's passage prints again, in the chip, the inspector's line and the preview. It then holds the same for an entry that keeps the none-chosen mark, as one unchecked before the move does. `CollectionParityTests` holds both captions and the app's lines.
