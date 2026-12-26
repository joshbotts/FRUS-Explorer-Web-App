# Upstream: a printed heading keeps with what follows it (FRUS-Explorer#2219)

FRUS-Explorer#2283, merged as `d6d1ae73`. The app's device pass of 12 December found it in a collection's web page printed from Chrome. S37b found that it reaches the web's PDF too, which is that page printed by Gotenberg's Chromium: with *Run on*, 5 of 30 headings and texts stood alone on a page. The page's print rules now keep `.section-heading` and `.prose-block` with what follows them (`break-after: avoid`, in `CollectionItemHTMLRenderer.printCSS`). Chrome honours it, and WebKit doesn't.

The same pull request closes two more issues that this project met:
- **FRUS-Explorer#2217,** a collection file's kept passages (`upstream-kept-passages.md`).
- **FRUS-Explorer#2277,** the owner's idea of 16 December. *Documents Cited, Not Included* links each document's row to its page on history.state.gov (`FRUSCanonicalURL.url(volumeId:documentId:)`), and a row of one page to the page's (`pageURL(volumeId:page:)`). A row of several pages links to their volume's page. A row of one page of a volume that numbers its pages afresh in each document stays plain: the E-volumes and `frus1981-88v16`.

## The web's steps

1. **The pin move** past it, by COORDINATION §5's checklist. The preview, the web page and the PDF are all the kit's page, so the move carries both fixes, and there's no workaround to remove.
2. **A check of the PDF:** a collection printed *Run on* through Gotenberg, with no heading or short text alone on a page.
3. **Records:** the README's Known gaps line on *Run on*, and COORDINATION §5's paragraph on #2219, which say it waits for the pin move.
