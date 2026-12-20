// The live preview's links (PLAN's S33g): the one script the server adds to the kit's page in the editor's
// frame, so that the page's links lead where the app's preview leads them.

import Crypto
import Foundation

/// The script the server adds to a collection's live preview, the kit's page in the editor's sandboxed frame, so that
/// its links lead where the app's preview leads them, by the navigation policy of `CollectionPreviewWebView.Coordinator`:
/// an anchor on the page is followed in the view, and a link the reader activates whose address is `http`, `https` or
/// `mailto` opens outside it. Since L68 (FRUS-Explorer#2101) a cross-reference leads to the cited document's place on the
/// page where the collection holds it (`#doc-…`, a note's `#fnote-…`, an index entry's `#ix-…`) and otherwise to its
/// page on history.state.gov, or to the reference's own address, a `mailto:` among them; since L112 (#2194) every
/// contents row leads to its place, a section's `#section-N` and a block's `#block-N` as a document's.
///
/// - **A link into the collection,** an anchor on the page, is followed in place. The app's web view follows it in
///   itself; the frame follows it too, but adds no entry to the browser's history, as the editor sends the frame to
///   each page without one, so that Back still leaves the editor rather than scrolling the frame back. The browser
///   scrolls the frame alone to the place, and the next Tab goes on from it.
/// - **A link outside it,** whose address is written with `http`, `https` or `mailto`, opens outside the preview, which
///   stays on the page: the app opens it in the system's browser or mail app, and the frame in a tab of its own, with no
///   opener and no referrer, which the frame's sandbox lets escape the sandbox.
/// - **A link of any other kind** is never followed, by any button: an address with another scheme, or with none, such
///   as a note block imported from the Mac may hold, by the web's rule for a note's link (`RichTextRuns.isFollowable`:
///   the Mac links any text its reader types, and the web keeps such a link and never follows it). The app's view loads
///   the page with no base, so a relative address leads nowhere there, and it cannot load another scheme; in the frame
///   a relative address would resolve against the server's own.
/// - **The web's own:** a click on one of the first two with a modifier key or another button is the browser's, which
///   opens it elsewhere itself, in a tab or a window, as a browser's reader expects; the app's policy reads neither.
///
/// It is the page's one script, which the preview's policy allows alone, by its SHA-256. It goes at the end of the
/// page's head, so that it decides every click from the first link the browser draws, where the app's policy is its
/// web view's own and holds from the first byte: a script at the end of the body, where the app puts its own scripts
/// (`Coordinator.page(_:landing:parts:)`), would leave a long page's links to the browser until the page was read
/// whole. The rest of the page is the kit's to the byte, as CollectionExportParityTests compares it.
enum CollectionPreviewLinks {
    /// The script's text, the whole of its element's content.
    static let source = """

        // FRUS Explorer for Teams: the preview's links, as the app's preview follows them.
        (function () {
          'use strict';
          function follow(event) {
            if (event.defaultPrevented) { return; }
            var link = event.target && event.target.closest ? event.target.closest('a[href]') : null;
            if (!link) { return; }
            var href = link.getAttribute('href');
            var address = null;
            if (href.charAt(0) !== '#') {
              // An address written with http, https or mailto opens outside the preview; one of any other kind, or of
              // none, is never followed.
              try { address = /^(https?|mailto):/i.test(href) ? new URL(href) : null; } catch (_) { address = null; }
              if (!address) { event.preventDefault(); return; }
            }
            // A click with a modifier key or another button, which the browser opens elsewhere itself.
            if (event.type !== 'click' || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) { return; }
            event.preventDefault();
            // An address outside opens in a tab of its own, with no opener and no referrer; an anchor on the page is
            // followed in place, adding no entry to the history.
            if (address) { window.open(address.href, '_blank', 'noopener,noreferrer'); } else { window.location.replace(href); }
          }
          document.addEventListener('click', follow);
          document.addEventListener('auxclick', follow);
        })();

        """

    /// What the server adds to the page: the script, as the app writes its own, an element and a line of its own.
    static let element = "<script>\(source)</script>\n"

    /// The policy's source that allows the script and nothing else: its SHA-256.
    static let policySource = "'sha256-\(Data(SHA256.hash(data: Data(source.utf8))).base64EncodedString())'"

    /// The kit's page `html` with the script at the end of its head, or at its end when it has no head's end.
    static func page(_ html: String) -> String {
        guard let end = html.range(of: "</head>") else { return html + element }
        var page = html
        page.insert(contentsOf: element, at: end.lowerBound)
        return page
    }
}
