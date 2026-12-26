# Upstream: the classification chip's words, size and wrapping (FRUS-Explorer#2275)

FRUS-Explorer#2298, merged as `3b143ecb`. S36c's accessibility audit found it, and S37b filed it on the owner's word of 16 December. The chip is written as `<span class="visually-hidden" data-skip="1">Classification markings: </span><span class="classification-chip" data-skip="1">Secret; Nodis</span>`, in the note's popover and in the Footnotes list alike, with no `aria-label`. The class for hidden words is `visually-hidden`, the web's own name. Its rule is in the kit's page (`FRUSCoreKit/TEI/ReaderPage.swift`): where `app.css`'s rule of that name also applies, the two agree, and the kit's adds `user-select: none`, which keeps the words out of a copied note. The words are a localized string, `document.footnote.classification`, whose text is unchanged. The chip wraps (`overflow-wrap: anywhere`, and no `white-space: nowrap`), its corners are `1em` round, so a chip of one line is still a capsule, and it takes its note's size, where it was 85% of it (the owner's answer 659). The reader's Find matches the hidden words, which the owner kept over a named role (answer 665). The same pull request closes FRUS-Explorer#2274, the preview's untitled section (`upstream-preview-untitled-contrast.md`), so one pin move carries both.

## The web's steps

1. **The pin move** past it, in a pull request of its own, by COORDINATION §5's checklist. The server sends the kit's page, so the move carries the fix, and there's no workaround to remove.
2. **Golden files:** `scripts/make-golden` remakes them. At `00c4b27`, 236 of the 410 reader pages hold the chip: 112 of `frus1961-63v06`'s and 124 of `frus1969-76ve09p1`'s. Each should change by the chip's markup alone, and by the page's styles where a golden file holds them: the chip's rule and the new `.visually-hidden`.
3. **A browser test:** open `doc/frus1961-63v06/d96` at 320 px. Its marking, "Secret; Verbatim Text; Operational Immediate; Eyes Only", makes the reader's page scroll sideways at the old pin, and shouldn't at the new one. Check too that the words are in the note and that the chip has no `aria-label`.
4. **The app's own chip** doesn't change, so `SourceExplorerParityTests` keeps its words (about :368).
5. **Records:** the pin move's DEVLOG entry names it, answering the line Session 36c listed for it.

## Taken

By S38a, whose pin move to `1.1.1-release` (`4313ab3a`) is past the merge.
1. **The pin** carries the fix: the reader's page is the kit's.
2. **The golden files** changed as the note says, in 236 of the 410 render rows, by the chip's markup alone.
3. **A browser test** opens `doc/frus1961-63v06/d96` at 320 pixels (`states.spec.ts`, *at 320 pixels, a long classification wraps in its document’s note, after the words that say what it is*). Neither the text nor the page around it scrolls sideways, *Classification markings:* comes before the marking in the list and in the note over its mark, and no chip has an `aria-label`.
4. **`SourceExplorerParityTests`** kept the app's chip's words, as it said.
5. **The log's entry**, Session 38a, answers the line Session 36c listed. SPEC's and INSTALL's sentences on narrow windows name no exception now.
