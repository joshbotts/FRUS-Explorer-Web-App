# Upstream: a live NARA lookup reads the record's scope note (FRUS-Explorer#1970)

FRUS-Explorer#2025, merged as `e3260a95`. `NARACatalogClient.buildResult(from:)` reads a v2 record's own `scopeAndContentNote` first, then `scopeContent` and `description.scopeAndContentNote`, as before; a note that is empty or only whitespace reads as none (`FRUSCoreKit/SourceExplorer/NARACatalogClient.swift`).

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `e3260a95`. The golden files take the owner's choice of export.
2. **Nothing to change in the server or the browser.** `Sources/FRUSLightAPI/OutsideServices.swift` passes the kit's `scopeNote` through (about :263). `web/src/reader/LookUpDialog.tsx` (about :242) and `web/src/sources/SourcesScreen.tsx` (about :573) draw it.
3. **A test:** the stub in `Tests/FRUSLightServerTests/OutsideServicesTests.swift` already answers a lot lookup in the live shape, with `"scopeAndContentNote": "Subject files."` on the record (about :148). Hold the lookup's answer to that note.
4. **Records:** a DEVLOG follow-up entry above Session 22e's, saying a live lookup now shows the note. S12d's entry named the gap.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 to 4: the server and the browser are unchanged, as step 2 found, and `OutsideServicesTests`' lot lookup in the live shape holds the series' scope and content note, "Subject files.", on its first result. The README's Known gaps lose the gap S12d's entry named.
