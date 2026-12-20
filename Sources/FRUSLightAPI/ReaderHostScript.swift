// /reader/host.js: what the reader's page needs from its host, written for a browser.

import FRUSCoreKit

/// The script the reader's page loads from its head, after the app's three reader scripts from the
/// kit. It stands in for what FRUS Explorer's WebKit host gives the same page: the three message
/// handlers those scripts post to (`selectionChanged`, `selectionScrolled`, `highlightTapped`), the
/// call that draws the document's highlights (`FRUSHighlights.render`), the handling of the reader's
/// `frusexplorer://` links (`person/`, `gloss/`, `doc/`, `brokenref/`), and the two landings, a
/// footnote's and an index entry's. Each link becomes a message to the parent page, which acts on
/// it; the page itself navigates nowhere.
///
/// Highlights (PLAN's S15c): the parent sends the document's highlights (`{source: 'frus-app',
/// kind: 'highlights', highlights}`, each the kit's `ReaderHighlight`), and the host draws them
/// with the kit's renderer, as the app's reader evaluates `FRUSHighlights.render` after each load.
/// It first tries each with the kit's own `buildRanges`, and passes the renderer only those that
/// build, so that it can name the others: the kit's renderer has drawn a highlight that ends on a
/// line break since FRUS-Explorer#1789, and skips one whose range throws, alone, since #1793, but
/// says nothing of what it skipped. It answers `highlightsRendered`, with how many it drew and the
/// indexes of those it could not, which the rail names. `{kind: 'collapseSelection'}` collapses the
/// selection to its end once a colour is chosen, as the app's iPhone and iPad reader clears it, so
/// the new colour is not hidden under the selection's. With a selection in the text, which the
/// kit's own bridge places (`rangeEndpointToOffset`, `selectionGeometry`), ⇧⌘H, or Ctrl+Shift+H,
/// the app's shortcut for Highlight Selection ▸ Yellow, is posted as `highlightShortcut`, and
/// Alt+F10, the web's own key for a toolbar, as `selectionBarShortcut`, each with the selection's
/// offsets and rectangle; Escape with any selection is posted as `selectionEscape`, which hides the
/// bar. The parent page acts on them, since the frame's keys never reach it; for Alt+F10 pressed in
/// the parent page it asks (`{kind: 'selectionBarRequest'}`), and the host answers as for the key
/// in the frame. From PLAN's S22e, Alt+F10 over a footnote's selection, which the kit's bridge cannot
/// place in the text, is posted too, with offsets of -1, the selection's text and the footnote's, as the
/// bridge reports such a selection, so that its bar, Look Up in NARA and Note, has a key; and the
/// selection's text comes with one in the text, for Look Up. From S22e's follow-up the parent says, as each
/// page loads, whether the highlight chord is the app's (`{kind: 'highlightKey', on}`): on a server that keeps
/// no user data it highlights nothing, so the frame leaves it to the browser, as the parent page does, where
/// it took the key and posted a shortcut the parent dropped.
/// A tap the kit reports is passed on unless it came from the keyboard, whose click has no point
/// for the kit's hit test to read, or from a reader link, which is followed instead: a link inside
/// a highlight would otherwise open its card and the question to remove the highlight at once.
///
/// The footnote landing is the kit's `FootnoteLanding` script, which the app's reader runs once a
/// page has loaded, here as the body of `landOnFootnote(key)`: it scrolls a note's entry in the list
/// of footnotes into view and washes it, as the app's reader does. The index entry's landing is the
/// kit's `IndexEntryLanding` script (FRUS-Explorer#1875), which the app's readers run when an index's
/// "See" reference is tapped, here as the body of `landOnIndexEntry(key)`: it scrolls the entry's
/// item into view and washes it the same way.
///
/// What a browser adds to a WebKit view's host: a middle click on a reader link is ignored, since
/// the sandbox would refuse the window it opens; Space activates an unresolved reference, which the
/// kit marks as a button; and, since the parent cannot reach into the frame, it asks: the link last
/// activated takes focus again when a card for it closes (`{source: 'frus-app', kind:
/// 'restoreFocus'}`), and a note or an index's entry is landed on when a link names it (`{source:
/// 'frus-app', kind: 'reveal', id}`, the id of the note's entry or of the index entry's item), after
/// which it takes focus, so the next Tab continues from it. In Firefox with caret browsing on (F7), which is
/// how text is selected by keyboard there, the caret goes into what takes the focus, and from inside a note
/// Tab starts again at the page's first link: the host puts it just before the note, as the app puts it
/// before a new screen's heading (`caretBeforeFocus`, web/src/shell/focus.ts; PLAN's S36c).
enum ReaderHostScript {
    /// The kit's footnote landing, its key the parameter `key` of the function around it.
    static let footnoteLanding = FootnoteLanding.script(keyExpression: "key")
    /// The kit's index entry landing, the entry's `xml:id` the parameter `key` of the function around it.
    static let indexEntryLanding = IndexEntryLanding.script(keyExpression: "key")

    static let source = """
        // FRUS Explorer for Teams: the reader page's host script.
        (function () {
          'use strict';
          function post(kind, detail) {
            if (window.parent === window) { return; }
            window.parent.postMessage({ source: 'frus-reader', kind: kind, detail: detail }, window.location.origin);
          }
          // Whether the click being dispatched may report a tap on a highlight: set before the kit's
          // listener reads it, in the capture phase.
          var tapAllowed = true;
          // Whether the highlight chord is the app's, as the parent says once the page has loaded: not on a
          // server that keeps no user data, where it highlights nothing and stays the browser's.
          var highlightKey = true;
          if (!window.webkit) {
            var handlers = {};
            ['selectionChanged', 'selectionScrolled', 'highlightTapped'].forEach(function (name) {
              handlers[name] = { postMessage: function (body) {
                if (name === 'highlightTapped' && !tapAllowed) { return; }
                post(name, body);
              } };
            });
            window.webkit = { messageHandlers: handlers };
          }
          // The selection in the text, by the kit's selection bridge: its offsets, in the app's rule
          // for one in the document (`hasOffsets`), and its rectangle; null for none, for a
          // footnote's, and for one the bridge cannot place.
          function selectionInText() {
            var selection = window.getSelection();
            if (!selection || selection.isCollapsed || !selection.rangeCount || typeof rangeEndpointToOffset !== 'function') { return null; }
            var range = selection.getRangeAt(0);
            var start = rangeEndpointToOffset(range.startContainer, range.startOffset);
            var end = rangeEndpointToOffset(range.endContainer, range.endOffset);
            if (!(start >= 0 && end > start)) { return null; }
            return { start: start, end: end, text: selection.toString(), rect: selectionGeometry(range).rect };
          }
          // A selection the kit's bridge cannot place in the text, a footnote's: its text and the footnote's,
          // by the bridge's own `enclosingBlockText`, as it reports one, and its rectangle; null for none.
          function selectionInFootnote() {
            var selection = window.getSelection();
            if (!selection || selection.isCollapsed || !selection.rangeCount || typeof enclosingBlockText !== 'function') { return null; }
            var text = selection.toString();
            if (!text) { return null; }
            var range = selection.getRangeAt(0);
            return { start: -1, end: -1, text: text, blockText: enclosingBlockText(range, text), rect: selectionGeometry(range).rect };
          }
          // FRUS Explorer's highlights, drawn by the kit's renderer: those whose ranges the kit can
          // build, and the indexes of the others, for the parent to name.
          function drawHighlights(highlights) {
            if (!window.FRUSHighlights || !window.FRUSOffsets || typeof buildRanges !== 'function') { return; }
            var drawable = [];
            var skipped = [];
            highlights.forEach(function (highlight, index) {
              try {
                if (buildRanges(highlight.startOffset, highlight.endOffset).length) { drawable.push(highlight); return; }
              } catch (_) {}
              skipped.push(index);
            });
            window.FRUSHighlights.render(drawable);
            post('highlightsRendered', { drawn: drawable.length, skipped: skipped });
          }
          // FRUS Explorer's footnote landing (FRUSCoreKit's FootnoteLanding), for the note whose key is
          // `key`: true when the page holds the note's entry.
          function landOnFootnote(key) {
            return \(footnoteLanding);
          }
          // FRUS Explorer's index entry landing (FRUSCoreKit's IndexEntryLanding), for the entry of a
          // back-of-volume index whose xml:id is `key`: true when the page holds the entry's item.
          function landOnIndexEntry(key) {
            return \(indexEntryLanding);
          }
          // What the app may ask the page to land on, each by the prefix of its element's id.
          var landings = [
            ['\(ReaderLinkRoutes.footnoteEntryPrefix)', landOnFootnote],
            ['\(ReaderLinkRoutes.indexEntryPrefix)', landOnIndexEntry]
          ];
          var lastLink = null;
          function readerLink(event) {
            var target = event.target;
            return target && target.closest ? target.closest('a[href^="frusexplorer:"]') : null;
          }
          window.addEventListener('click', function (event) {
            tapAllowed = event.detail !== 0 && !readerLink(event);
          }, true);
          document.addEventListener('click', function (event) {
            var link = readerLink(event);
            if (!link) { return; }
            event.preventDefault();
            lastLink = link;
            post('link', { href: link.getAttribute('href') });
          });
          document.addEventListener('auxclick', function (event) {
            if (readerLink(event)) { event.preventDefault(); }
          });
          document.addEventListener('keydown', function (event) {
            var highlight = highlightKey && event.shiftKey && (event.metaKey || event.ctrlKey) && !event.altKey && (event.key === 'h' || event.key === 'H');
            var bar = event.altKey && !event.metaKey && !event.ctrlKey && event.key === 'F10';
            if (highlight || bar) {
              var inText = selectionInText();
              if (inText) {
                event.preventDefault();
                post(highlight ? 'highlightShortcut' : 'selectionBarShortcut', inText);
                return;
              }
              var inFootnote = bar ? selectionInFootnote() : null;
              if (inFootnote) {
                event.preventDefault();
                post('selectionBarShortcut', inFootnote);
                return;
              }
            }
            if (event.key === 'Escape') {
              var live = window.getSelection();
              if (live && !live.isCollapsed) { post('selectionEscape', {}); }
            }
            var link = readerLink(event);
            if (link && event.key === ' ' && link.getAttribute('role') === 'button') {
              event.preventDefault();
              link.click();
            }
          });
          window.addEventListener('message', function (event) {
            var data = event.data;
            if (event.source !== window.parent || !data || data.source !== 'frus-app') { return; }
            if (data.kind === 'restoreFocus' && lastLink && document.contains(lastLink)) {
              lastLink.focus({ preventScroll: true });
            }
            if (data.kind === 'highlights' && Array.isArray(data.highlights)) {
              drawHighlights(data.highlights);
            }
            if (data.kind === 'highlightKey' && typeof data.on === 'boolean') {
              highlightKey = data.on;
            }
            // Alt+F10 pressed in the app around the frame: the bar, where the selection is now.
            if (data.kind === 'selectionBarRequest') {
              var selected = selectionInText() || selectionInFootnote();
              if (selected) { post('selectionBarShortcut', selected); }
            }
            if (data.kind === 'collapseSelection') {
              var selection = window.getSelection();
              if (selection && selection.rangeCount && !selection.isCollapsed) { selection.collapseToEnd(); }
            }
            if (data.kind === 'reveal' && typeof data.id === 'string') {
              landings.some(function (landing) {
                var prefix = landing[0];
                if (data.id.indexOf(prefix) !== 0) { return false; }
                var target = document.getElementById(data.id);
                if (target && landing[1](data.id.slice(prefix.length))) {
                  if (!target.hasAttribute('tabindex')) { target.setAttribute('tabindex', '-1'); }
                  target.focus({ preventScroll: true });
                  var caret = window.getSelection();
                  if (caret && caret.isCollapsed && caret.anchorNode === target && caret.anchorOffset === 0) {
                    caret.collapse(target.parentNode, Array.prototype.indexOf.call(target.parentNode.childNodes, target));
                  }
                }
                return true;
              });
            }
          });
        })();

        """
}
