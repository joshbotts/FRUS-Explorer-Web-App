// The live preview beside Contents (PLAN's S18e), the app's `CollectionPreviewView`: the HTML export's
// page, which the server builds for this frame, sandboxed, with the one script the server adds to it
// (PLAN's S33g), which the sandbox lets run: a link into the collection scrolls the frame in place,
// and one outside it opens a tab of its own. The frame is sent to the page again a second after
// the collection last changed, once the changes sent are answered and only if nothing has changed
// since, and at once for the first page and for Render All, each time in the frame's own place in the
// browser's history, so Back leaves the editor; the page it holds stays while the next is built,
// under a spinner. It shows the first 20 documents until Render All, which the editor keeps; a bar
// names the volumes the server's folder lacks, whose documents the page shows as citations; and the
// app's caption says what the preview is. A smart collection's page is its saved search's results,
// which the server caps as the app's preview does, and the bar counts them, as the app's counts the
// results it fetched (S18f); no volume is named as missing for it, as the app names none. The browser asks for the
// page, and can't say whose this one is, so where people sign in the frame is sent to it only while the page's reader is
// still the one signed in (S39a's follow-up).
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect, useRef, useState } from 'react';
import { collectionQuery, previewDocumentCap, previewURL, smartResultsQuery, whenAnswered, type CollectionDetail } from '../api/collections';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { handBack } from '../shell/focus';
import { stillTheReader } from '../shell/leaving';
import { useSomeoneElse } from '../shell/ReaderChanged';
import { previewSettleMilliseconds, showsCapBar } from './exportRules';

const words = copy.collectionPreview;

/** Whether the keyboard is in something typed in. */
function typing(): boolean {
  const at = document.activeElement;
  return at instanceof HTMLTextAreaElement || (at instanceof HTMLInputElement && at.type === 'text') || (at instanceof HTMLElement && at.isContentEditable);
}

export function CollectionPreview({ detail, renderAll, onRenderAll }: { detail: CollectionDetail; renderAll: boolean; onRenderAll: () => void }) {
  const client = useQueryClient();
  const region = useRef<HTMLElement>(null);
  const frame = useRef<HTMLIFrameElement>(null);
  // Whether the frame has been sent to a page, holds one yet, and is on its way to the next.
  const asked = useRef(false);
  const [shown, setShown] = useState(false);
  const [building, setBuilding] = useState(false);
  const [said, setSaid] = useState<string | null>(null);
  // The page is built again whenever anything the collection holds changes.
  const fingerprint = JSON.stringify(detail);
  const first = useRef(true);
  const atOnce = useRef(false);
  const smart = !detail.takesHandAddedEntries;
  const results = useQuery({ ...smartResultsQuery(detail.id), enabled: smart });
  const documentCount = smart ? (results.data?.total ?? 0) : detail.documentCount;
  const someoneElse = useSomeoneElse();
  // How many times the page has been wanted, of which the last is built.
  const wanted = useRef(0);

  useEffect(() => {
    // Nothing more is built for anyone else; and once its reader is back, what would have been is.
    if (someoneElse) return;
    const wait = first.current || atOnce.current ? 0 : previewSettleMilliseconds;
    const leaving = new AbortController();
    const reading = () => asked.current && document.activeElement === frame.current;
    const left = () =>
      new Promise<void>((done) => {
        const look = () => void (reading() || done());
        document.addEventListener('focusin', look, { signal: leaving.signal });
        window.addEventListener('focus', look, { signal: leaving.signal });
      });
    const build = async () => {
      const turn = (wanted.current += 1);
      // A reader whose keyboard is in the page, as it is by now if they went in as this was asked, keeps it, and their place in it,
      // until they leave it (PLAN's S36c).
      do {
        if (reading()) await left();
        if (!(await stillTheReader()) || turn !== wanted.current || !frame.current) return;
      } while (reading());
      asked.current = true;
      setBuilding(true);
      // In the frame's own place in the history, so that Back leaves the editor, not the page.
      const address = previewURL(detail.id, renderAll);
      if (frame.current.contentWindow) frame.current.contentWindow.location.replace(address);
      else frame.current.src = address;
    };
    const timer = setTimeout(() => {
      first.current = false;
      atOnce.current = false;
      void whenAnswered(detail.id).then(() => {
        // An answer unlike what was shown is drawn first, and this effect runs again for it.
        const held = client.getQueryData(collectionQuery(detail.id).queryKey);
        if (leaving.signal.aborted || (held !== undefined && JSON.stringify(held) !== fingerprint)) return;
        void build();
      });
    }, wait);
    return () => {
      leaving.abort();
      clearTimeout(timer);
    };
  }, [fingerprint, renderAll, detail.id, client, someoneElse]);

  const missing = smart ? undefined : detail.volumesNotHeldLine;
  return (
    <section ref={region} className="collection-preview" aria-label={copy.collectionEditor.preview} tabIndex={-1}>
      <p className="visually-hidden" role="status">
        {said}
      </p>
      {missing !== undefined && (
        <div className="preview-bar">
          <p>{missing}</p>
          <p className="note">{words.missingVolumesNote}</p>
        </div>
      )}
      {showsCapBar(documentCount, renderAll) && (
        <div className="preview-bar">
          <p>{words.capNotice(previewDocumentCap, documentCount)}</p>
          <button
            type="button"
            onClick={() => {
              atOnce.current = true;
              onRenderAll();
              // The bar goes with its button: focus goes to the preview, which says what it now shows.
              handBack(() => region.current);
              setSaid(words.renderingAll(documentCount));
            }}
          >
            {words.renderAll}
          </button>
        </div>
      )}
      <div className="preview-surface" aria-busy={building}>
        <iframe
          ref={frame}
          className="preview-frame"
          title={words.frameTitle}
          sandbox="allow-scripts allow-popups allow-popups-to-escape-sandbox"
          onLoad={() => {
            // The frame's first, empty document loads too; only a page asked for counts.
            if (!asked.current) return;
            // Built again: said, but not over what is being typed, nor over a sheet the preview stands behind.
            if (shown && building && !typing() && !document.querySelector('dialog[open]')) announce(copy.said.previewUpdated);
            setShown(true);
            setBuilding(false);
          }}
        />
        {!shown && (
          <p className="preview-loading" role="status">
            {someoneElse ? copy.whosePage.refused : words.loading}
          </p>
        )}
        {shown && building && <span className="preview-spinner" aria-hidden="true" />}
      </div>
      <p className="preview-caption">{words.fidelityNote}</p>
    </section>
  );
}
