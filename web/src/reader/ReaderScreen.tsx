// The reader (SPEC, Reader rendering and Reader and Research rail): the document's header and
// toolbar, the server's page in a sandboxed frame with the user's highlights drawn in it and the
// selection bar over it, the note editor the bar's Note opens, the rail beside it, Cite or
// Research, the second only on a server that keeps user data, and what the page's
// links lead to: another document or a note in one, the document on a printed page, a whole
// volume in Browse or, outside the catalogue, on history.state.gov, or a card for a person, a term
// or an unresolved reference. From S17f each document opened is recorded in the trail, and opens in
// the mode Settings ▸ Reading names when the link that opened it names no rail. From PLAN's S22e the
// bar's Look Up in NARA opens the Look Up in NARA Catalog sheet over the selection, with or without
// user data.
import { type QueryClient, useQuery, useQueryClient } from '@tanstack/react-query';
import { getRouteApi, Link } from '@tanstack/react-router';
import { type ReactNode, useEffect, useEffectEvent, useRef, useState, useSyncExternalStore } from 'react';
import { ApiError } from '../api/client';
import { documentQuery, linkQuery, type ReadingWidth, readerPageURL, type TextSize, volumesQuery } from '../api/endpoints';
import type { ReaderLinkTarget } from '../api/types';
import type { LookUpSelection } from '../api/nara';
import { pendingPreferenceChanges, preferencesQuery, recordVisit } from '../api/research';
import { meQuery } from '../api/userData';
import { CitePanel } from '../cite/CitePanel';
import { CollectionPicker, type ExcerptCapture } from '../collections/CollectionPicker';
import { copy } from '../copy';
import { NoteEditor } from '../research/NoteEditor';
import { ResearchRail } from '../research/ResearchRail';
import type { ReaderSearch } from '../router';
import { checklistStore, reviewedKey } from '../search/checklist';
import { useReadingWidth, useTextSize } from '../settings/preferences';
import { lastPanelVisible, rememberPanelVisible, useDocumentMode, useSyncedPreferences } from '../settings/syncedPreferences';
import { useScheme } from '../shell/AppShell';
import { handBack } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { useEditorClient } from '../shell/role';
import { useAddressOf } from '../shell/useAddressOf';
import { plainTitle, useDocumentTitle } from '../shell/useDocumentTitle';
import { LinkCard } from './LinkCard';
import { LookUpDialog } from './LookUpDialog';
import { readerMessage } from './readerMessages';
import { DocumentChangeBanner, ReviewSheet } from './ReviewSheet';
import { useReaderHighlights } from './useReaderHighlights';
import { WeekTile } from './WeekTile';

const route = getRouteApi('/doc/$volumeId/$documentId');

/** Below this width the rail is a sheet over the text (SPEC, Shell and navigation). */
const narrowQuery = '(max-width: 899.98px)';

function subscribeToWidth(onChange: () => void): () => void {
  const list = window.matchMedia?.(narrowQuery);
  list?.addEventListener('change', onChange);
  return () => list?.removeEventListener('change', onChange);
}

/**
 * Fetches the page before the frame loads it, so an error is a notice, never raw JSON in the frame;
 * gives the kit's rendering version of its text, which a highlight made in it names.
 */
async function checkPage(url: string, signal: AbortSignal): Promise<{ renderingVersion: string | null }> {
  // The frame's own request, which can carry no space (api/base.ts); the page is the document's alone, in any.
  // eslint-disable-next-line no-restricted-syntax
  const response = await fetch(url, { signal });
  if (!response.ok) throw await ApiError.from(response);
  return { renderingVersion: response.headers.get('X-FRUS-Rendering-Version') };
}

/**
 * An arrival at a document, once its account has loaded, as the app's reader records a visit after
 * its load (S17f): the visit is sent at once, since the server records it only while Log Research
 * Sessions is on; while that is on, a document opened during Checklist Mode leaves its list (S17e), as
 * the Mac's reading history hides it, once the user's preferences say so; with no user data kept, it
 * leaves the list, as before the switch. It runs to its end after the reader is left, so a document
 * left before the user and their preferences are read is visited all the same. One at an address that
 * the tab's last reader chose is no visit of whoever is there now (S39a's follow-up).
 */
async function recordArrival(client: QueryClient, address: string, volumeId: string, documentId: string, documentLoaded: boolean): Promise<void> {
  const key = reviewedKey(volumeId, documentId);
  if (!(await client.ensureQueryData(meQuery)).userData) {
    checklistStore.opened(key);
    return;
  }
  const visit = documentLoaded ? recordVisit(client, volumeId, documentId, address).catch(() => {}) : undefined;
  const preferences = { ...(await client.ensureQueryData(preferencesQuery)), ...pendingPreferenceChanges() };
  if (preferences.researchLoggingEnabled) checklistStore.opened(key);
  await visit;
}

export function ReaderScreen() {
  const { volumeId, documentId } = route.useParams();
  const { rail, note, researchNote } = route.useSearch();
  const navigate = route.useNavigate();
  const queryClient = useQueryClient();
  const citeToggle = useRef<HTMLButtonElement>(null);
  const researchToggle = useRef<HTMLButtonElement>(null);
  // The Research rail holds the user's data, which a server with FRUS_USER_DATA=off keeps none of.
  const me = useQuery(meQuery);
  const keepsUserData = me.data?.userData === true;
  const shownRail = rail === 'research' && !keepsUserData ? undefined : rail;
  const { preferences } = useSyncedPreferences();
  const mode = useDocumentMode();
  const scheme = useScheme();
  const [textSize, setTextSize] = useTextSize();
  const [readingWidth, setReadingWidth] = useReadingWidth();
  const narrow = useSyncExternalStore(subscribeToWidth, () => window.matchMedia?.(narrowQuery).matches ?? false, () => false);
  // The reader works without an index, so metadata that fails leaves the id and the volume's title.
  const detail = useQuery(documentQuery(volumeId, documentId));
  const volumes = useQuery(volumesQuery);
  const pageURL = readerPageURL(volumeId, documentId, scheme, textSize, readingWidth);
  const frameURL = note ? `${pageURL}#${note}` : pageURL;
  // Checked each time the frame loads a page, as the frame fetches the page each time, so the version
  // a highlight names is the one the frame holds; a refocused tab, or a server briefly away, leaves an
  // open document open, and its last check with it.
  const page = useQuery({
    queryKey: ['page', pageURL],
    queryFn: ({ signal }) => checkPage(pageURL, signal),
    retry: false,
    staleTime: 0,
    refetchOnWindowFocus: false,
    refetchOnReconnect: false,
  });
  const frame = useRef<HTMLIFrameElement>(null);
  const body = useRef<HTMLDivElement>(null);
  // A notice and a card belong to the document they were shown for: another document, reached by
  // any route, Back and Forward among them, starts without them.
  const documentKey = `${volumeId}/${documentId}`;
  const [notice, setNotice] = useState<ReactNode>(null);
  const [card, setCard] = useState<ReaderLinkTarget | null>(null);
  // The highlight made last, which the rail's Add Note to Highlight makes a note for until it is
  // chosen or the document changes, as the app's `HighlightCoordinator` holds it, with the document
  // it is in: one whose request comes back after a move to another is never offered there; and
  // whether the bar's Note has the editor open.
  const [pendingHighlight, setPendingHighlight] = useState<{ documentKey: string; id: string } | null>(null);
  const [composing, setComposing] = useState(false);
  // The selection the bar's Excerpt freezes, while the Add Excerpt to Collection picker is open (S18d).
  const [excerpting, setExcerpting] = useState<ExcerptCapture | null>(null);
  const editor = useEditorClient();
  // The selection the bar's Look Up in NARA reads, while its sheet is open (PLAN's S22e).
  const [lookingUp, setLookingUp] = useState<LookUpSelection | null>(null);
  // Whether the review of what an update changed is open (PLAN's S21f).
  const [reviewing, setReviewing] = useState(false);
  // A new frame once a curator's correction of the document's classification is applied, which reshapes its text (S21g).
  const [frameRevision, setFrameRevision] = useState(0);
  const reviewButton = useRef<HTMLDivElement>(null);
  const [shownKey, setShownKey] = useState(documentKey);
  if (shownKey !== documentKey) {
    setShownKey(documentKey);
    setNotice(null);
    setCard(null);
    setPendingHighlight(null);
    setComposing(false);
    setExcerpting(null);
    setLookingUp(null);
    setReviewing(false);
  }
  // Each arrival at a document, once its account has loaded (`recordArrival`), taken once: a reader
  // left before the user's preferences are read still records it.
  const visited = useRef<string | null>(null);
  const address = useAddressOf(documentKey);
  const loaded = detail.isSuccess || detail.isError;
  useEffect(() => {
    if (!loaded || visited.current === documentKey) return;
    visited.current = documentKey;
    void recordArrival(queryClient, address.current, volumeId, documentId, detail.isSuccess).catch(() => {});
  }, [loaded, documentKey, detail.isSuccess, address, volumeId, documentId, queryClient]);
  // Open Documents In (S17f): a document a link opens with no rail named opens with the Research rail
  // in Research mode, as last left in Remember Last, and without it in Read; a rail the link names, as
  // the rail's own toggle does, wins. The rail as the reader leaves it is what Remember Last reopens.
  const arrivedMode = useRef<string | null>(null);
  useEffect(() => {
    if (!keepsUserData || !preferences) return;
    if (arrivedMode.current !== documentKey) {
      arrivedMode.current = documentKey;
      const wanted = mode === 'research' || (mode === 'rememberLast' && lastPanelVisible());
      if (rail === undefined && wanted) {
        void navigate({ search: (previous: ReaderSearch) => ({ ...previous, rail: 'research' }), replace: true });
        return;
      }
    }
    if (rail !== 'cite') rememberPanelVisible(rail === 'research');
  }, [keepsUserData, preferences, documentKey, mode, rail, navigate]);
  // A note is landed on once each time the reader arrives at it, by a link or by Back and Forward.
  // A page loaded again for another text size, reading width or appearance leaves focus on the
  // control that asked for it (WCAG 3.2.2), and the frame's URL fragment keeps the note in view.
  const arrival = `${documentKey}#${note ?? ''}`;
  const [arrivedAt, setArrivedAt] = useState(arrival);
  const [landing, setLanding] = useState(note);
  if (arrivedAt !== arrival) {
    setArrivedAt(arrival);
    setLanding(note);
  }
  // The rail takes focus when the reader opens it, not when a page loads with it open.
  const [focusRail, setFocusRail] = useState(false);
  const sheet = shownRail !== undefined && narrow;
  const highlights = useReaderHighlights({
    volumeId,
    documentId,
    enabled: keepsUserData,
    userDataKnown: me.data !== undefined,
    frame,
    frameURL,
    pageVersion: page.data?.renderingVersion,
    say: setNotice,
    onHighlightMade: (made) => setPendingHighlight({ documentKey: `${made.volumeId}/${made.documentId}`, id: made.id }),
    onNote: () => setComposing(true),
    onExcerpt: (selection) => setExcerpting({ volumeId, documentId, ...selection }),
    onLookUp: setLookingUp,
  });

  /** Opens a link's destination: a note of this document in place, else its document, if this server has it. */
  function open(target: ReaderLinkTarget, destination: NonNullable<ReaderLinkTarget['destination']>) {
    if (target.inPlace) {
      // A note in this document is shown in place, as the app does: no navigation, so the frame
      // keeps its history and Back still leaves the document.
      setNotice(null);
      if (destination.footnoteElementId) reveal(destination.footnoteElementId);
    } else if (!target.volume) {
      setNotice(copy.reader.linkUnknownVolume);
    } else if (!target.volume.teiAvailable) {
      setNotice(
        <>
          {copy.reader.linkNotOnServer(plainTitle(target.volume.title))}{' '}
          <a href={destination.canonicalURL} target="_blank" rel="noopener noreferrer">
            {copy.reader.openOnline}
          </a>
        </>,
      );
    } else {
      // A link goes forward, so Back returns to the document it was in.
      void navigate({
        to: '/doc/$volumeId/$documentId',
        params: { volumeId: destination.volumeId, documentId: destination.documentId },
        search: { rail, note: destination.footnoteElementId },
      });
    }
  }

  /**
   * Opens the volume a link opens where the kit's WholeVolumeLink sends it, as the server says: its
   * page in Browse, which says why a page link brought the reader there and names its page, or,
   * outside the catalogue, its page on history.state.gov, which the notice offers.
   */
  function openVolume(target: ReaderLinkTarget) {
    if (target.wholeVolumeLink === 'browse' && target.volumeId) {
      const followedPage = target.followedPage;
      void navigate({
        to: '/browse/$volumeId',
        params: { volumeId: target.volumeId },
        state: followedPage === undefined ? undefined : { followedPage },
      });
    } else if (target.wholeVolumeLink === 'web' && target.url) {
      setNotice(
        <>
          {copy.reader.linkUnknownVolume}{' '}
          <a href={target.url} target="_blank" rel="noopener noreferrer">
            {copy.reader.openOnline}
          </a>
        </>,
      );
    } else {
      setNotice(copy.reader.linkUnknownVolume);
    }
  }

  /** Acts on a link from the page, as the app does: the server says where it leads. */
  async function follow(href: string) {
    let target: ReaderLinkTarget;
    try {
      target = await queryClient.fetchQuery(linkQuery(volumeId, documentId, href));
    } catch (error) {
      setNotice(error instanceof ApiError ? error.message : String(error));
      return;
    }
    const say = (content: ReactNode) => setNotice(content);
    switch (target.kind) {
      case 'person':
      case 'gloss':
        setCard(target);
        return;
      case 'brokenReference':
        if (target.brokenReference) setCard(target);
        else say(copy.reader.linkBrokenUnknown);
        return;
      case 'page':
        // Where the kit's PageLink sends it: the document or division on the page, which opens as a
        // cross-reference's does, or, where it names none, the volume, as a link to the whole volume
        // opens it, whose page in Browse says why: the index does not hold the volume, or nothing
        // in it opens the page.
        if (target.destination) open(target, target.destination);
        else if (target.volumeId) openVolume(target);
        else say(copy.reader.linkUnknownVolume);
        return;
      case 'document':
        if (target.destination) open(target, target.destination);
        return;
      case 'volume':
        openVolume(target);
        return;
      case 'indexEntry':
        // An index's "See" reference (FRUS-Explorer#1875): its entry is on the page on screen, so the
        // page scrolls to it and nothing opens, as the app's readers do. One that names another
        // volume's index, which the corpus does not have and the app leaves alone, has no
        // destination this reader can open.
        if (target.inPlace && target.indexEntry) {
          setNotice(null);
          reveal(target.indexEntry.elementId);
        } else {
          say(copy.reader.linkUnresolved);
        }
        return;
      case 'external':
        say(
          <>
            {copy.reader.linkExternal}{' '}
            <a href={target.url} target="_blank" rel="noopener noreferrer">
              {target.url}
            </a>
          </>,
        );
        return;
      case 'unresolved':
        say(copy.reader.linkUnresolved);
        return;
    }
  }

  // The listener follows a link with the document shown when the link arrives, and hands the
  // page's other messages, its selection, a tap on a highlight and its keys, to the highlights.
  const onLink = useEffectEvent((href: string) => void follow(href));
  const onReaderMessage = useEffectEvent(highlights.onMessage);
  useEffect(() => {
    function onMessage(event: MessageEvent) {
      const message = readerMessage(event, frame.current?.contentWindow);
      if (message?.kind === 'link') onLink(message.href);
      else if (message) onReaderMessage(message);
    }
    window.addEventListener('message', onMessage);
    return () => window.removeEventListener('message', onMessage);
  }, []);

  /** Asks the page to scroll to a note's entry or an index's, and take focus there, where the next Tab continues. */
  function reveal(id: string) {
    frame.current?.focus();
    frame.current?.contentWindow?.postMessage({ source: 'frus-app', kind: 'reveal', id }, '*');
  }

  /** A card closed: focus goes back into the frame, and the page refocuses the link it came from. */
  function closeCard() {
    setCard(null);
    // Once the card has gone: while it is open, the frame is inert, and takes no focus for the page to give its link.
    handBack(() => frame.current, { preventScroll: true });
    frame.current?.contentWindow?.postMessage({ source: 'frus-app', kind: 'restoreFocus' }, '*');
  }

  // When the sheet comes to cover the text while focus is in it, as when a window narrows with the
  // rail open, the text is set aside and focus goes to the sheet, rather than to nowhere.
  useEffect(() => {
    if (!sheet) return;
    const active = document.activeElement;
    if (!active || active === document.body || body.current?.contains(active)) {
      document.getElementById(`${shownRail}-heading`)?.focus();
    }
  }, [sheet, shownRail]);

  /**
   * Opens a rail, Cite or Research, or closes the one open, in place of the history entry, so Back
   * leaves the document; closing it hands focus back to its toggle.
   */
  function setRail(next: ReaderSearch['rail']) {
    const toggle = rail === 'research' ? researchToggle : citeToggle;
    highlights.hideBar();
    setFocusRail(next !== undefined);
    // The research note an address names was the open rail's to go to (S40a).
    const search = (previous: ReaderSearch): ReaderSearch => ({ ...previous, rail: next, researchNote: undefined });
    // Where the rail covers the text, its toggle takes the focus once the text is no longer set aside.
    void navigate({ search, replace: true }).then(() => {
      if (!next) handBack(() => toggle.current);
    });
  }

  const entry = detail.data?.document;
  // Named as the app's reader names it: by the kit's rule for lists over the index's head, as the row
  // that opened it is, or, for a document the index does not hold, by the head the server parses from
  // its TEI, as History names a visit to it.
  const header = entry?.displayTitle ?? documentId;
  const volumeTitle = volumes.data?.items.find((volume) => volume.volumeId === volumeId)?.displayTitle ?? volumeId;
  useDocumentTitle(header);
  useHeadingReady(!detail.isPending);
  const previous = detail.data?.previous?.readable === false ? undefined : detail.data?.previous;
  const next = detail.data?.next?.readable === false ? undefined : detail.data?.next;

  return (
    <div className={shownRail ? 'reader with-rail' : 'reader'}>
      <section className="reader-main">
        <header className="document-header">
          <p className="volume">
            <Link to="/browse/$volumeId" params={{ volumeId }}>
              {plainTitle(volumeTitle)}
            </Link>
          </p>
          <h1 tabIndex={-1} data-loading={detail.isPending ? 'true' : undefined}>
            {plainTitle(header)}
          </h1>
          {entry?.dateline && <p className="dateline">{entry.dateline}</p>}
        </header>
        {/* Below 900 px the rail is a sheet over the toolbar and the text, which are set aside while it is open. */}
        <div className="reader-body" ref={body} inert={sheet}>
          <div className="toolbar" role="group" aria-label={copy.reader.toolbar}>
            {/* Previous and next turn the page in place, as the app's do; a link in the text goes forward. */}
            {previous && (
              <Link to="/doc/$volumeId/$documentId" params={{ volumeId, documentId: previous.documentId }} search={{ rail }} replace>
                <span aria-hidden="true">← </span>
                {copy.reader.previous}
              </Link>
            )}
            {next && (
              <Link to="/doc/$volumeId/$documentId" params={{ volumeId, documentId: next.documentId }} search={{ rail }} replace>
                {copy.reader.next}
                <span aria-hidden="true"> →</span>
              </Link>
            )}
            {detail.data?.canonicalURL && (
              <a href={detail.data.canonicalURL} target="_blank" rel="noopener noreferrer">
                {copy.reader.openOnline}
              </a>
            )}
            <label>
              {copy.reader.textSize}{' '}
              <select value={textSize} onChange={(event) => setTextSize(event.target.value as TextSize)}>
                {(['small', 'medium', 'large', 'extraLarge'] as const).map((size) => (
                  <option key={size} value={size}>
                    {copy.reader.textSizes[size]}
                  </option>
                ))}
              </select>
            </label>
            {/* Beside Text Size, as the app's Settings ▸ Display has it: how long the page's lines may grow. */}
            <label>
              {copy.reader.readingWidth}{' '}
              <select value={readingWidth} onChange={(event) => setReadingWidth(event.target.value as ReadingWidth)}>
                {(['narrow', 'standard', 'wide'] as const).map((width) => (
                  <option key={width} value={width}>
                    {copy.reader.readingWidths[width]}
                  </option>
                ))}
              </select>
            </label>
            <button
              ref={citeToggle}
              type="button"
              aria-expanded={shownRail === 'cite'}
              aria-controls={shownRail === 'cite' ? 'cite-panel' : undefined}
              onClick={() => setRail(rail === 'cite' ? undefined : 'cite')}
            >
              {copy.reader.cite}
            </button>
            {/* The rail's Word Cloud tile (S24i), after Cite as the app's: since S29e the document's own cloud, counted live, a page of its own. */}
            <Link to="/cloud" search={{ scope: `doc:${volumeId}/${documentId}` }} title={copy.wordCloud.tileHelp}>
              {copy.wordCloud.tile}
            </Link>
            {/* The rail's Sources tile (S22d): the document's Source Explorer, a page of its own. */}
            <Link to="/sources/$volumeId/$documentId" params={{ volumeId, documentId }} title={copy.sources.tileHelp}>
              {copy.sources.tile}
            </Link>
            {/* The rail's Graph tile (S23e): the document's cross-reference graph, a page of its own. */}
            <Link to="/graph/$volumeId/$documentId" params={{ volumeId, documentId }} title={copy.graph.tileHelp}>
              {copy.graph.tile}
            </Link>
            {/* The rail's Related tile (S23d): the documents related to this one, a page of their own. */}
            <Link to="/related/$volumeId/$documentId" params={{ volumeId, documentId }} title={copy.related.tileHelp}>
              {copy.related.tile}
            </Link>
            {/* The rail's On the Map tile (S28c), after Related as the app's: the semantic map, revealing this document. */}
            <Link to="/analytics/semantic" search={{ document: `${volumeId}/${documentId}` }} title={copy.semanticAnalytics.tileHelp}>
              {copy.semanticAnalytics.tile}
            </Link>
            {/* The rail's Meanwhile (S42b), after On the Map as the app's: Chronology on the week around this document. */}
            <WeekTile volumeId={volumeId} documentId={documentId} say={setNotice} />
            {keepsUserData && (
              <button
                ref={researchToggle}
                type="button"
                aria-expanded={shownRail === 'research'}
                aria-controls={shownRail === 'research' ? 'research-panel' : undefined}
                onClick={() => setRail(rail === 'research' ? undefined : 'research')}
              >
                {copy.reader.research}
              </button>
            )}
          </div>
          {/* What an update changed since the user annotated the document, in the app's words (PLAN's S21f). */}
          <div ref={reviewButton}>
            <DocumentChangeBanner volumeId={volumeId} documentId={documentId} enabled={keepsUserData} onReview={() => setReviewing(true)} />
          </div>
          <p className="notice" role="status">
            {notice}
          </p>
          {page.data ? (
            // A new frame for each page: changing a frame's address would add entries to the
            // browser's history inside it, which Back would walk before leaving the document.
            <iframe
              key={`${frameURL}|${frameRevision}`}
              ref={frame}
              className="reader-frame"
              title={copy.reader.frameTitle(plainTitle(header))}
              src={frameURL}
              sandbox="allow-scripts"
              referrerPolicy="no-referrer"
              // A link to a note lands on it: the fragment scrolls the page there, and focus goes to
              // the note, so the next Tab continues from it; once for each arrival at the note.
              onLoad={() => {
                highlights.onFrameLoad();
                if (!landing) return;
                setLanding(undefined);
                reveal(landing);
              }}
            />
          ) : page.isError ? (
            <p className="error" role="alert">
              {page.error instanceof ApiError ? page.error.message : String(page.error)}
            </p>
          ) : (
            <p role="status">{copy.reader.loading}</p>
          )}
          {highlights.elements}
        </div>
      </section>
      {shownRail === 'cite' && (
        <CitePanel volumeId={volumeId} documentId={documentId} autoFocus={focusRail} onClose={() => setRail(undefined)} />
      )}
      {shownRail === 'research' && (
        <ResearchRail
          volumeId={volumeId}
          documentId={documentId}
          documentNumber={entry?.documentNumber}
          undrawnHighlights={highlights.undrawn}
          pendingHighlightId={pendingHighlight?.documentKey === documentKey ? pendingHighlight.id : null}
          onPendingUsed={() => setPendingHighlight(null)}
          namedNoteId={researchNote}
          autoFocus={focusRail}
          onClose={() => setRail(undefined)}
          onClassificationChanged={() => {
            void queryClient.invalidateQueries({ queryKey: ['page', pageURL] });
            setFrameRevision((revision) => revision + 1);
          }}
        />
      )}
      {/* Outside the text's part of the page, which is inert while the rail is a sheet over it. */}
      {composing && keepsUserData && editor && (
        <NoteEditor
          editor={editor}
          volumeId={volumeId}
          documentId={documentId}
          onClose={() => {
            setComposing(false);
            // Back to the text, once the dialog has gone: while it is open, the frame is inert.
            handBack(() => frame.current, { preventScroll: true });
          }}
        />
      )}
      {excerpting && editor && (
        <CollectionPicker
          editor={editor}
          document={{ volumeId, documentId }}
          excerpt={excerpting}
          onClose={() => {
            setExcerpting(null);
            handBack(() => frame.current, { preventScroll: true });
          }}
        />
      )}
      {lookingUp && (
        <LookUpDialog
          volumeId={volumeId}
          documentId={documentId}
          selection={lookingUp}
          onClose={() => {
            setLookingUp(null);
            handBack(() => frame.current, { preventScroll: true });
          }}
        />
      )}
      {reviewing && keepsUserData && (
        <ReviewSheet
          volumeId={volumeId}
          documentId={documentId}
          title={plainTitle(header)}
          documentNumber={entry?.documentNumber}
          onClose={() => {
            setReviewing(false);
            // Back to Review…, or, once the banner has gone with the change reviewed, to the text.
            handBack(() => reviewButton.current?.querySelector<HTMLElement>('button') ?? frame.current, { preventScroll: true });
          }}
        />
      )}
      {card && <LinkCard target={card} onClose={closeCard} />}
    </div>
  );
}
