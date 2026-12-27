// The frame around every screen: a skip link, the header with navigation, the switcher between the
// reader's own space and their teams' (PLAN's S39a) and their inbox (S39b), which someone in no team never sees, the
// project picker (S17f) and appearance, the "Working on:" line over Browse and Search, the readiness banner, the
// screen, and the footer. Behind a proxy that signs people in (PLAN's S14e), or signed in with an
// account of the server's own (S20b), the header names the user and the footer says that the
// instance's operator can read what it keeps for them, as SPEC's Privacy asks; with an account, the
// header has Sign Out, after which the browser loads the page anew, and until someone signs in the screen
// is the sign-in page, whatever the address. A page is its reader's alone (ReaderChanged.tsx).
// The header's links are grouped by area, under a line each, in the order of the app's tabs (PLAN's
// S20a): a new link goes beside its area's kin, never at the end.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useRouter } from '@tanstack/react-router';
import { createContext, type MouseEvent, useContext, useEffect, useRef, useState } from 'react';
import {
  forgetTheTab,
  isAnothersPage,
  isSignedOut,
  noteSignedOut,
  sessionQuery,
  signedOutHere,
  signings,
  signOut,
  signOutAsItGoes,
} from '../api/auth';
import { nothingUnderWay } from '../api/changes';
import { corpusQueryKeys, readinessQuery } from '../api/endpoints';
import { signingsInTheBrowser } from '../api/otherTabs';
import { lastSaidToBeThere, noteLeft, openedAnew } from '../api/reader';
import { meQuery } from '../api/userData';
import { Inbox } from '../copies/Inbox';
import { copy } from '../copy';
import { type Appearance, useAppearance, useResolvedScheme } from '../settings/preferences';
import { mayLeave } from './closed';
import { caretBeforeFocus } from './focus';
import { requestHeadingFocus } from './headingFocus';
import { everythingSaved, loadAnew, onceFinished, watchThePageGo } from './leaving';
import { MenuButton } from './MenuButton';
import { ProjectPicker, WorkingOn } from './ProjectPicker';
import { ReaderUnread, SomeoneElse, useHeldBack, useKeptToItsReader, useNoOnesOnceLeft, useSomeoneElse } from './ReaderChanged';
import { SignInScreen } from './SignInScreen';
import { SpaceSwitcher } from './SpaceSwitcher';
import { useStanding } from './standing';
import { StandingScreen } from './TeamPages';
import { forgetWords, watchTyping } from './unsaved';

/** How long Sign Out waits for what is under way before the header says that it does, in milliseconds, as a switch of spaces does. */
const slow = 500;

const SchemeContext = createContext<'light' | 'dark'>('light');

/** The scheme the app shows, for the reader's page to match. */
export const useScheme = () => useContext(SchemeContext);

export function AppShell() {
  const [appearance, setAppearance] = useAppearance();
  const scheme = useResolvedScheme(appearance);
  const router = useRouter();
  const queryClient = useQueryClient();
  // Whether this browser is signed in (S20b): a server with accounts of its own shows its sign-in page
  // in place of any other until someone signs in, and asks nothing of a user before. One that cannot
  // say, as a server from before accounts, needs no sign-in of the app's.
  const session = useQuery(sessionQuery);
  const signingIn = session.data?.auth === 'local' && !session.data.signedIn;
  const entered = (session.isSuccess && !signingIn) || session.isError;
  // Signed in, through the proxy or with an account: a server with no sign-in has one user, its operator.
  const me = useQuery({ ...meQuery, enabled: entered });
  const signedIn = entered && me.data && me.data.auth !== 'none' ? me.data : undefined;
  const keepsUserData = me.data?.userData === true;
  // From S20d: an admin's link to administration, on a server that keeps user data.
  const isAdmin = keepsUserData && me.data?.roles.includes('admin') === true;
  // The space the page stands in (S39a). At a team's address nothing is asked of the team, or drawn, until the reader is
  // known to be in it.
  const { standing, teams } = useStanding(entered);
  const team = standing.kind === 'team' ? standing.team : null;
  const inSpace = entered && (standing.kind === 'own' || team !== null);
  // Whose page it is, where people sign in.
  const heldBack = useHeldBack(session, me);
  const someoneElse = useSomeoneElse();
  useKeptToItsReader();
  useNoOnesOnceLeft(!signingIn && !me.data && session.data?.auth !== 'none');
  const [signingOut, setSigningOut] = useState<'no' | 'asked' | 'saving' | 'failed'>('no');
  /** The sign-out that waits for its answer, with how many had signed in and out at the browser by then. */
  const leaving = useRef<{ after: string | null } | null>(null);
  // Signing in shows another screen, so focus moves to its heading once it has rendered, as the
  // router's arrivals move it; the field or button that had it is gone by then. A page just loaded
  // starts at its top, the sign-in page too, but for one loaded anew, whose reader has signed out or
  // given way to another by a button that went with the last one.
  const shown = signingIn
    ? 'signIn'
    : !entered || heldBack === 'waiting' || (heldBack === 'no' && standing.kind === 'waiting')
      ? 'waiting'
      : heldBack === 'unread'
        ? 'unread'
        : 'app';
  const lastShown = useRef<'signIn' | 'unread' | 'app' | null>(null);
  useEffect(() => {
    if (shown === 'waiting') return;
    const last = lastShown.current;
    if (last === null ? openedAnew : last !== shown) requestHeadingFocus();
    // Whoever signs in there may not be who was at the page it takes the place of, if no one was named on it.
    if (shown === 'signIn' && last === 'app') noteLeft();
    lastShown.current = shown;
  }, [shown]);

  // A session that ends while a page is open, expired or ended by an admin, is refused at the next
  // request, and the shell asks again whether it is signed in, which shows the sign-in page: but not in place of what the
  // reader is in the middle of, as a note in its dialog, which says so itself once they save it, until that is done with (S39a's
  // follow-up).
  useEffect(() => {
    let waits = () => {};
    const unsubscribe = queryClient.getQueryCache().subscribe((event) => {
      if (event.type !== 'updated' || event.action.type !== 'error' || !isSignedOut(event.action.error)) return;
      waits();
      waits = onceFinished(() => void queryClient.invalidateQueries({ queryKey: sessionQuery.queryKey }));
    });
    return () => {
      waits();
      unsubscribe();
    };
  }, [queryClient]);

  /**
   * Ends the session, once what the reader changed here is saved, as the way to another space waits for it, since it is saved
   * while they are signed in; then the browser loads the page anew. A file that is still on its way by then, a long import's,
   * goes on under the sign-in page, and the page is loaded anew as someone else signs in on it, or, if they do in another tab, once
   * the file is answered. It stays as it is if the server could not be told, since its cookie would. A page closed while it waits
   * ends the session as it goes, since whoever is next at the browser would have it. But it ends no session of anyone's who has
   * signed in in another tab while it waited, unless they press it too: the page is only loaded anew for them. Where the page holds
   * words that nothing keeps, whoever pressed it is asked first (S39c).
   */
  async function leave() {
    if (!(await mayLeave())) return;
    // Asked once, however often it is pressed; but again by whoever has signed in since, whose then takes the place of the last.
    if (leaving.current?.after === signingsInTheBrowser()) return;
    const mine = (leaving.current = { after: signingsInTheBrowser() });
    let signed = signings();
    const stands = () => leaving.current === mine && signed === signings();
    const says = (how: typeof signingOut) => {
      if (leaving.current === mine) setSigningOut(how);
    };
    const done = (how: 'no' | 'failed') => {
      says(how);
      if (leaving.current === mine) leaving.current = null;
    };
    says('asked');
    const [inTheBrowser, whose] = [signingsInTheBrowser(), lastSaidToBeThere()];
    /**
     * Ends the browser's session, which is theirs who pressed it, whosever page this is; or, once someone has signed in or out in
     * another tab since, that of the person the server had named, if it hasn't ended with that.
     */
    const ends = <T,>(how: (whose?: string, stands?: () => boolean) => T): T | undefined => {
      if (signingsInTheBrowser() === inTheBrowser) return how(undefined, stands);
      return whose == null ? undefined : how(whose, stands);
    };
    const saying = setTimeout(() => says('saving'), slow);
    // The sign-in page has come meanwhile, as after a sign-out in another tab, or someone has signed in on it, or the page has gone,
    // and asks who is there if the browser brings it back.
    let gone = false;
    const over = () => gone || !stands() || signedOutHere(queryClient);
    const goes = () => {
      if (!over()) {
        // Answered once the browser has brought the page back, it has it loaded anew then, whatever that is told of who was there before.
        void ends(signOutAsItGoes)?.then((ended) => {
          if (ended) loadAnew({ back: true });
        });
        forgetTheTab();
      }
      gone = true;
    };
    window.addEventListener('pagehide', goes);
    await everythingSaved();
    clearTimeout(saying);
    window.removeEventListener('pagehide', goes);
    if (over()) {
      done('no');
      return;
    }
    let failed = false;
    // Nor does the tab keep anything for them if the page goes before it is answered.
    const forgets = () => {
      if (stands()) forgetTheTab();
    };
    window.addEventListener('pagehide', forgets);
    try {
      const asked = ends(signOut);
      // The browser has counted this one too.
      mine.after = signingsInTheBrowser();
      if (await asked) signed += 1;
    } catch (error) {
      // Whoever has signed in since stays signed in.
      failed = !isAnothersPage(error);
    }
    window.removeEventListener('pagehide', forgets);
    // It is the page of whoever has signed in on it meanwhile, and stays for whoever has pressed it since.
    if (failed || !stands()) {
      done(signed === signings() ? 'failed' : 'no');
      return;
    }
    if (nothingUnderWay()) {
      loadAnew();
      return;
    }
    done('no');
    forgetTheTab();
    // What they typed goes with them, as it does where the page is loaded anew; a session that ends by itself keeps it (unsaved.ts).
    forgetWords();
    noteSignedOut(queryClient);
  }

  // A new screen takes focus at its heading, so a screen reader announces where it arrived. The
  // router says when the new screen has rendered; a new search on the same screen keeps its focus,
  // unless the link that opened it went with the last one's results, and a page just loaded starts
  // at its top, where Skip to content is the first stop.
  useEffect(
    () =>
      router.subscribe('onRendered', (event) => {
        if ((event.pathChanged || event.toLocation.state.opensAnew) && event.fromLocation) requestHeadingFocus();
      }),
    [router],
  );
  useEffect(caretBeforeFocus, []);
  // Another space's page is another page (S39a), so what a field has yet to save is sent as this one goes, and it asks who is
  // reading if the browser brings it back.
  useEffect(() => watchThePageGo(queryClient), [queryClient]);
  // And what they type is noted, to be told from what the page showed them, should the team the page stands in be theirs no more.
  useEffect(watchTyping, []);

  /**
   * Opens a tool from the header's Analytics menu. The menu hands the focus back to its button as it closes, and a new
   * screen takes the focus at its heading only from the page itself, so the button lets it go first.
   */
  function openTool(to: '/analytics/corpus' | '/analytics/people' | '/analytics/cross-references' | '/graph' | '/analytics/archives' | '/analytics/semantic' | '/about' | '/chronology' | '/cloud') {
    // On the tool's own page no new screen comes, so the button keeps the focus.
    const leaving = !router.state.location.pathname.endsWith(to);
    if (leaving && document.activeElement instanceof HTMLElement) document.activeElement.blur();
    void router.navigate({ to });
  }

  return (
    <SchemeContext.Provider value={scheme}>
      {/* Against the page's <base>, #main names the app's first page, so the link moves focus itself. */}
      <a className="skip-link" href="#main" onClick={skipToMain}>
        {copy.app.skipToContent}
      </a>
      {/* Named, as its footer is, since a collection's preview frames the kit's page, whose own header and
          footer are a banner and a page's footer too, and two of a kind need names to be told apart (S18e). */}
      <header className={team ? 'app-header in-team' : 'app-header'} aria-label={copy.app.name}>
        <Link to="/search" className="brand">
          {copy.app.name}
        </Link>
        {/* Hidden on the sign-in page, where every link would lead back to it, and at the address of a team that isn't the
            reader's, where every link would too (S39a). */}
        <nav aria-label={copy.app.navigation} hidden={!inSpace}>
          {/* ─── Browse and search ─────────────────────────────────────── */}
          <Link to="/browse" activeProps={{ 'aria-current': 'page' }}>
            {copy.app.browse}
          </Link>
          <Link to="/search" activeProps={{ 'aria-current': 'page' }}>
            {copy.app.search}
          </Link>
          {/* ─── Research ──────────────────────────────────────────────── */}
          {/* Between Search and Settings, as the app's tabs order them. */}
          <Link to="/research" activeProps={{ 'aria-current': 'page' }}>
            {copy.app.research}
          </Link>
          {/* ─── Collections ───────────────────────────────────────────── */}
          {/* From S18d, the app's Collections tab, on a server that keeps user data. */}
          {keepsUserData && (
            <Link to="/collections" activeProps={{ 'aria-current': 'page' }}>
              {copy.app.collections}
            </Link>
          )}
          {/* ─── Tools ─────────────────────────────────────────────────── */}
          {/* From S24f, the Mac's Analytics menu: its items in the app's order, Chronology after a divider. */}
          <MenuButton
            label={copy.app.analytics}
            accessibleLabel={copy.app.analytics}
            className="nav-menu"
            entries={[
              { kind: 'item', label: copy.app.corpusAnalytics, onSelect: () => openTool('/analytics/corpus') },
              { kind: 'item', label: copy.app.personAnalytics, onSelect: () => openTool('/analytics/people') },
              { kind: 'item', label: copy.app.crossReferenceAnalytics, onSelect: () => openTool('/analytics/cross-references') },
              // From S42d, the graph with no document, which the app's Window menu opens: here beside the analytics of the
              // same references, in the header's one list of the tools that belong to no document.
              { kind: 'item', label: copy.app.crossReferenceGraph, onSelect: () => openTool('/graph') },
              { kind: 'item', label: copy.app.archivalAnalytics, onSelect: () => openTool('/analytics/archives') },
              // From S28b, the map after Archival Analytics, as the Mac's menu has it; since S34d Series Maps.
              { kind: 'item', label: copy.app.seriesMaps, onSelect: () => openTool('/analytics/semantic') },
              { kind: 'separator' },
              { kind: 'item', label: copy.app.chronology, onSelect: () => openTool('/chronology') },
              // From S24i, the Word Cloud after Chronology, as the Mac's menu has it, on the whole corpus.
              { kind: 'item', label: copy.app.wordCloud, onSelect: () => openTool('/cloud') },
              // From S24h, About the Series, which the app reaches from its Research Guide, which the web has not.
              { kind: 'separator' },
              { kind: 'item', label: copy.app.aboutSeries, onSelect: () => openTool('/about') },
            ]}
          >
            {copy.app.analytics} <span aria-hidden="true">▾</span>
          </MenuButton>
          {/* ─── Settings ──────────────────────────────────────────────── */}
          <Link to="/settings" activeProps={{ 'aria-current': 'page' }}>
            {copy.app.settings}
          </Link>
          {/* ─── Admin ─────────────────────────────────────────────────── */}
          {isAdmin && (
            <Link to="/admin" activeProps={{ 'aria-current': 'page' }} activeOptions={{ exact: false }}>
              {copy.admin.link}
            </Link>
          )}
        </nav>
        {/* Before the projects, which are the space's. */}
        {entered && (teams.length > 0 || team) && <SpaceSwitcher here={team} teams={teams} />}
        {/* What their teammates sent them, their own wherever they stand (S39b). */}
        {entered && <Inbox inTeams={teams.length > 0 || team !== null} />}
        {inSpace && <ProjectPicker viewer={team?.role === 'viewer'} />}
        <label className="appearance">
          {copy.appearance.label}{' '}
          <select value={appearance} onChange={(event) => setAppearance(event.target.value as Appearance)}>
            <option value="system">{copy.appearance.system}</option>
            <option value="light">{copy.appearance.light}</option>
            <option value="dark">{copy.appearance.dark}</option>
          </select>
        </label>
        {/* Nor does the page know the name of someone who has signed in since; Sign Out ends the browser's session, whosever. */}
        {signedIn && !someoneElse && <p className="signed-in">{copy.app.signedInAs(signedIn.displayName)}</p>}
        {signedIn?.auth === 'local' && (
          <div className="signing-out">
            <button type="button" className="sign-out" onClick={() => void leave()}>
              {copy.app.signOut}
            </button>
            {/* In the page from the first, so that what it comes to say is heard. */}
            <span role="status">{signingOut === 'saving' && copy.spaces.saving}</span>
          </div>
        )}
        {signingOut === 'failed' && (
          <p className="error" role="alert">
            {copy.app.signOutFailed}
          </p>
        )}
        {/* The header's last row, so that it lies in a landmark, beside the project it speaks of (S36c). */}
        {inSpace && <WorkingOn />}
      </header>
      <ReadinessBanner />
      <main id="main" tabIndex={-1}>
        {signingIn ? (
          <SignInScreen />
        ) : !entered || heldBack === 'waiting' ? null : heldBack === 'unread' ? (
          <ReaderUnread me={me} />
        ) : (
          <>
            {/* The screen keeps its place under it, and what is written on it. */}
            {someoneElse && <SomeoneElse name={me.data?.displayName ?? ''} />}
            <StandingScreen standing={standing} />
          </>
        )}
      </main>
      <footer className="app-footer" aria-label={copy.app.footerLabel}>
        <p>{copy.app.footer}</p>
        <p>{copy.app.notTeamsApp}</p>
        {(signedIn || signingIn) && <p>{copy.app.operatorReads}</p>}
      </footer>
      {/* What `announce` says (PLAN's S36c), here from the first. */}
      <div className="visually-hidden announcer" aria-live="polite" aria-atomic="true" />
    </SchemeContext.Provider>
  );
}

function skipToMain(event: MouseEvent<HTMLAnchorElement>) {
  event.preventDefault();
  document.getElementById('main')?.focus();
}


/** While no index is served, says which step the server is at; the reader works meanwhile. */
function ReadinessBanner() {
  const readiness = useQuery(readinessQuery);
  const queryClient = useQueryClient();
  const ready = readiness.data?.ready;
  const wasReady = useRef(ready);
  // A Standalone server's index changes while it is served (PLAN's S21e), which its ready sentence's counts say.
  const detail = ready ? readiness.data?.detail : undefined;
  const wasDetail = useRef(detail);

  // When an index becomes ready, or a served one changes, what was asked before is asked again: searches and
  // their readings, citations, related documents (S23d) and Citation Lookup's answers, documents, and what
  // Browse shows of what the server indexes.
  useEffect(() => {
    if ((ready && wasReady.current === false) || (ready && wasReady.current && detail !== wasDetail.current)) {
      for (const key of corpusQueryKeys) void queryClient.invalidateQueries({ queryKey: [key] });
    }
    wasReady.current = ready;
    wasDetail.current = detail;
  }, [ready, detail, queryClient]);

  // In the page from the first, so that what it comes to say is heard.
  return (
    <div aria-live="polite">
      {readiness.data && !readiness.data.ready && (
        <p className="banner">
          {copy.readiness.notReady} {readiness.data.detail}
        </p>
      )}
    </div>
  );
}
