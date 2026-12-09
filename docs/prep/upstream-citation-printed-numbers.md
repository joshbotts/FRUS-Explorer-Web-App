# Upstream: Citation Lookup reads a document's printed number (FRUS-Explorer#1977)

FRUS-Explorer#2035, merged as `8d38c5ab`. `ParsedCitation`'s change: the type is `CitationInput` (the issue's `ParsedCitation` names no type in the kit), and its `documentNumber` is now a `String?`, the number as the volume prints it (`"15"`, `"1190b"`, `"550A"`, `"GT–6"`, `"C"`), where it was an `Int?` of the digits. New public API: `CitationParser.normalizedDocumentNumber(_:)` (what the Document field and a parse read: digits lose their leading zeros, a prefix and a single letter are capitals, a prefix's dash is the en dash, a number's letter keeps its case), `ConfidenceLabels.numberNotPrinted(_:)` and `ConfidenceLabels.numberNotPrintedNote`. `CitationParser.extractDocumentNumber(from:)` returns `String?`. `SearchService.document(byNumber:inVolume:)` (and the pipeline's `document(forDocumentNumber:inVolume:)`) matches the number as written, then ignoring case.

What the engine does now:
- It asks for the printed number, as written and then ignoring a letter's case (`1190B` finds 1190b, and `550a` finds 550A, not its neighbour 550).
- A number with a letter that no candidate volume prints (`Document 1190c`) falls back to its digits, and the document found is a best guess, `Best guess — this volume prints no document 1190c`, with the note `ConfidenceLabels.numberNotPrintedNote` (the owner's choice, decision 214 of the plan of record). It does not fall back in a volume whose index cannot yet say what it holds, nor beside a history.state.gov link.
- A prefix (`GT–6`) or a single letter (`C`) the volume does not print finds nothing.
- The title fragment loses the whole number, so `Document C` and `Document GT–6` no longer leave words in it.

## The web's steps

1. The pin move: move to a `v2` commit at or past `8d38c5ab`.
2. The server: it builds the matcher's input through `CitationLookupFields` (`CitationLookupRequest.input`) and reads no `CitationInput.documentNumber` itself (checked at FRUS-Explorer-Web-App `0e1990d`), so the Parsed Fields route and Structured Entry compile and follow unchanged.
   - A link's numbered id now fills the Document field with its letter (`…/d373a` fills `373a`, where it was empty).
   - `CitationLookupTests`' `("documentNumber", "abc")` still finds nothing.
   - The browser's Document field asks for a numeric keyboard (`inputMode="numeric"`, `web/src/lookup/LookupScreen.tsx`), as the app's iOS field did until this change; the browser's can drop `numeric` for the document field, keeping it for the page.
3. Check 7:
   - `CitationLookupAPIParityTests` follows the kit.
   - Re-run `frus-parity check-citations` over the full corpus. The 8 of 1,659 documents not found first by their own citation at S25b should be 0: each is a printed number this change reads (1190b, 935a, 663a, the supplement's two, and the appendices C, G and A).
   - Record it in SPEC's check 7 paragraph and the session's DEVLOG entry.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 2, and step 3 but its run:
- The server is unchanged, as step 2 found.
- The browser's Document field takes the full keyboard, as the app's field has since this change (`.numbersAndPunctuation`), and keeps `inputMode="numeric"` for the page (`web/src/lookup/LookupScreen.tsx`): the keyboard PLAN's S35a names.
- `CitationLookupAPIParityTests` and `CitationCheckTests` follow the kit, every fixture volume found first by its own citation, none excused (#2175).
- Check 7's run over the full corpus is still to come (COORDINATION §5).

The keyboards, since PLAN's S35a and S35b (the log's entries, Sessions 35a and 35b):
- S35a holds each field's keyboard with tests: `CitationLookupViewParityTests.theFieldsKeyboardsAreTheApps` holds the app's iOS keyboards beside the browser's fields, and `LookupScreen.test.tsx` holds each field's `inputmode`.
- S35b makes the Volume and Part fields capitalize what is typed (`autoCapitalize="characters"`), as the app's have since its Session 30 (`.textInputAutocapitalization(.characters)`). The same two tests hold it.
