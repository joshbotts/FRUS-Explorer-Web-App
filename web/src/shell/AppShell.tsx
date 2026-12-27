// The frame around every screen: a skip link, the header with navigation, the switcher between the
// reader's own space and their teams' (PLAN's S39a), which someone in no team never sees, the project picker
// (S17f) and appearance, the "Working on:" line over Browse and Search, the readiness banner, the
// screen, and the footer. Behind a proxy that signs people in (PLAN's S14e), or signed in with an
// account of the server's own (S20b), the header names the user and the footer says that the
// instance's operator can read what it keeps for them, as SPEC's Privacy asks; with an account, the
// header has Sign Out, and until someone signs in the screen is the sign-in page, whatever the address.
// The header's links are grouped by area, under a line each, in the order of the app's tabs (PLAN's
// S20a): a new link goes beside its area's kin, never at the end.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useRouter } from '@tanstack/react-router';
import { createContext, type MouseEvent, useContext, useEffect, useRef, useState } from 'react';
import { isSignedOut, sessionQuery, signedOut, signOut } from '../api/auth';
import { corpusQueryKeys, readinessQuery } from '../api/endpoints';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { type Appearance, useAppearance, useResolvedScheme } from '../settings/preferences';
import { mayLeave } from './closed';
import { caretBeforeFocus } from './focus';
import { requestHeadingFocus } from './headingFocus';
import { watchThePageGo } from './leaving';
import { MenuButton } from './MenuButton';
import { ProjectPicker, WorkingOn } from './ProjectPicker';
import { SignInScreen } from './SignInScreen';
import { SpaceSwitcher } from './SpaceSwitcher';
import { useStanding } from './standing';
import { StandingScreen } from './TeamPages';
import { watchTyping } from './unsaved';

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
  const [signOutFailed, setSignOutFailed] = useState(false);
  // Signing in or out shows another screen, so focus moves to its heading once it has rendered, as the
  // router's arrivals move it; the field or button that had it is gone by then. A page just loaded
  // starts at its top, the sign-in page too.
  const shown = signingIn ? 'signIn' : entered && standing.kind !== 'waiting' ? 'app' : 'waiting';
  const lastShown = useRef<'signIn' | 'app' | null>(null);
  useEffect(() => {
    if (shown === 'waiting') return;
    if (lastShown.current !== null && lastShown.current !== shown) requestHeadingFocus();
    lastShown.current = shown;
  }, [shown]);

  // A session that ends while a page is open, expired or ended by an admin, is refused at the next
  // request, and the shell asks again whether it is signed in, which shows the sign-in page.
  useEffect(
    () =>
      queryClient.getQueryCache().subscribe((event) => {
        if (event.type === 'updated' && event.action.type === 'error' && isSignedOut(event.action.error)) {
          void queryClient.invalidateQueries({ queryKey: sessionQuery.queryKey });
        }
      }),
    [queryClient],
  );

  /**
   * Ends the session, once the reader has been asked where the page holds words of theirs that nothing keeps (S39c); the page
   * stays as it is if the server could not be told, since its cookie would.
   */
  async function leave() {
    if (!(await mayLeave())) return;
    setSignOutFailed(false);
    try {
      await signOut();
    } catch {
      setSignOutFailed(true);
      return;
    }
    signedOut(queryClient);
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
  function openTool(to: '/analytics/corpus' | '/analytics/people' | '/analytics/cross-references' | '/analytics/archives' | '/analytics/semantic' | '/about' | '/chronology' | '/cloud') {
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
        {inSpace && <ProjectPicker viewer={team?.role === 'viewer'} />}
        <label className="appearance">
          {copy.appearance.label}{' '}
          <select value={appearance} onChange={(event) => setAppearance(event.target.value as Appearance)}>
            <option value="system">{copy.appearance.system}</option>
            <option value="light">{copy.appearance.light}</option>
            <option value="dark">{copy.appearance.dark}</option>
          </select>
        </label>
        {signedIn && <p className="signed-in">{copy.app.signedInAs(signedIn.displayName)}</p>}
        {signedIn?.auth === 'local' && (
          <button type="button" className="sign-out" onClick={() => void leave()}>
            {copy.app.signOut}
          </button>
        )}
        {signOutFailed && (
          <p className="error" role="alert">
            {copy.app.signOutFailed}
          </p>
        )}
        {/* The header's last row, so that it lies in a landmark, beside the project it speaks of (S36c). */}
        {inSpace && <WorkingOn />}
      </header>
      <ReadinessBanner />
      <main id="main" tabIndex={-1}>
        {signingIn ? <SignInScreen /> : entered ? <StandingScreen standing={standing} /> : null}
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
