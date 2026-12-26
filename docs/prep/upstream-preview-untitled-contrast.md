# Upstream: the preview's untitled section reaches 4.5 to 1 (FRUS-Explorer#2274)

FRUS-Explorer#2298, merged as `3b143ecb`. S36c's accessibility audit found it, and S37b filed it on the owner's word of 16 December. The app took `#555`, the grey the export's own layer already draws its quiet text in (the Contents' heading, a row's second line), and no `opacity`: `.untitled-section { font-style: italic; color: #555; }`, with its reason in a comment inside the rule. That is 7.46:1 in the page and 6.95:1 in the Contents, where it was 3.55:1 and 3.51:1. The same pull request closes FRUS-Explorer#2275, the classification chip (`upstream-classification-chip.md`), so one pin move carries both.

## The web's steps

1. **The pin move** past it, in a pull request of its own, by COORDINATION §5's checklist. The server draws its preview with the kit's page, so the move carries the fix. No file here names `.untitled-section`, and there's no workaround to remove.
2. **A browser test:** in `web/e2e/collection-exports.spec.ts`, beside the test that previews a collection (about :92 at `00c4b27`), preview one with an unnamed section at the first level and another at the third, and run `axeCheck`, which reads the preview's frame too. At the old pin it fails on `color-contrast`.
3. **Records:** the pin move's DEVLOG entry names it, answering the line Session 36c listed for it.

## Taken

By S38a's pin move to `1.1.1-release` (the log's entry, Session 38a), steps 1 to 3. The test is `web/e2e/collection-exports.spec.ts`'s "previews a section with no name, at the first level and at the third, in words dark enough to read".
