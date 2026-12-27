// Signing in and out of a server with accounts of its own (PLAN's S20b), FRUS_AUTH=local: whether this
// browser is signed in, which the shell asks before anything else; the sign-in, whose answer is the
// user as GET /api/v1/me gives them; and the sign-out. The session is a cookie no script can read, so
// the server alone says whether there is one. A page is one person's (reader.ts): once they have signed out, or
// someone else signs in on it, the browser loads it anew, with nothing of theirs on it or kept in the tab
// (`shell/leaving.ts`'s `loadAnew`), so that no one sees the last person's research.
import { type Query, queryOptions, type QueryClient } from '@tanstack/react-query';
import { justOpened, passOn } from './addresses';
import { request } from './base';
import { ApiError, getJSON } from './client';
import { countSigning, tellTheTabs } from './otherTabs';
import { noteAuth, noteWhoIsThere, readerHeader, tabHasHadAReader } from './reader';
import type { AuthSession, Me } from './types';
import { meQuery, noteWhoReads } from './userData';

export const sessionQuery = queryOptions({
  queryKey: ['authSession'],
  queryFn: async ({ signal }) => {
    const session = await getJSON<AuthSession>('/api/v1/auth/session', undefined, signal);
    noteAuth(session.auth);
    return session;
  },
  staleTime: Infinity,
  retry: false,
});

/** Signs in with `name` and `password`; gives the user, or throws the server's refusal as an `ApiError`. */
export async function signIn(name: string, password: string): Promise<Me> {
  // Before it is asked as well, since the browser has their session a moment before this page is told.
  countSigning();
  const response = await request('/api/v1/auth/sign-in', {
    method: 'POST',
    headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
    body: JSON.stringify({ name, password }),
  });
  if (!response.ok) throw await ApiError.from(response);
  signed += 1;
  countSigning();
  return (await response.json()) as Me;
}

let signed = 0;

/** How many times someone has signed in or out on this page: what was asked before one of them says nothing of who is there since. */
export function signings(): number {
  return signed;
}

/** How long a sign-out is waited for, in milliseconds, before it is taken for one that the server couldn't be told of, to be asked for again. */
const answerWait = 10_000;

/**
 * Ends this browser's session, in every tab, which the browser sees through though the page is closed meanwhile; the server clears
 * its cookie whether or not it named one. With `whose`, by their id, it is theirs alone, and is refused where someone else is signed in.
 * Its answer says nothing, which this gives, of whoever is there by then where it no longer `stands`.
 */
export async function signOut(whose?: string, stands = () => true): Promise<boolean> {
  countSigning();
  const headers = { Accept: 'application/json', ...(whose === undefined ? {} : { [readerHeader]: encodeURIComponent(whose) }) };
  const late = new AbortController();
  const timer = setTimeout(() => late.abort(), answerWait);
  const asked = request('/api/v1/auth/sign-out', { method: 'POST', headers, keepalive: true, signal: late.signal });
  const response = await asked.finally(() => clearTimeout(timer));
  if (!response.ok) throw await ApiError.from(response);
  if (!stands()) return false;
  signed += 1;
  tellTheTabs(null);
  return true;
}

/**
 * The same as the page goes, which no answer comes to, unless the browser brings it back: the other tabs are told at once, and ask
 * again until the server has heard; but not where it is one person's alone, who may not be the one signed in.
 */
export function signOutAsItGoes(whose?: string): Promise<boolean> {
  const ended = signOut(whose).catch(() => false);
  if (whose === undefined) tellTheTabs(null);
  return ended;
}

/** Whether the page shows, or is about to, that no one is signed in to the server's own accounts. */
export function signedOutHere(client: QueryClient): boolean {
  return client.getQueryData(sessionQuery.queryKey)?.signedIn === false;
}

/** Has the shell show the sign-in page, on a server with accounts where no one is signed in at the browser any more. */
export function noteSignedOut(client: QueryClient): void {
  client.setQueryData(sessionQuery.queryKey, { auth: 'local', signedIn: false });
}

/**
 * Forgets what the tab keeps for its session: Citation Lookup's form, the search history's last rows, what a way to
 * another space left for the way back (S39a), and whose they are. The tab is whoever's comes next, and so are the addresses
 * `chosen` for them, and no other; but one just opened, where no one was known to read before them, is theirs with the address it was
 * opened at.
 */
export function forgetTheTab(chosen?: string[]): void {
  const passes = tabHasHadAReader() || !justOpened();
  try {
    window.sessionStorage.clear();
  } catch {
    // A browser that keeps nothing for the tab has nothing to forget.
  }
  if (passes) passOn(chosen);
}

/**
 * After a sign-in on a page that is, or may be, theirs (`mayBeReadBy`): the user, as the server answered, and the session. What
 * the page had read before it is read again, as its screens ask for it, or at once for a screen that was drawn meanwhile, the page
 * having been told that they are there before this was.
 */
export function signedIn(client: QueryClient, me: Me) {
  const readBefore = { predicate: (query: Query) => !['authSession', 'readyz', 'me'].includes(String(query.queryKey[0])) };
  client.removeQueries({ type: 'inactive', ...readBefore });
  noteWhoReads(me);
  noteWhoIsThere(me.userId);
  tellTheTabs(me.userId);
  client.setQueryData(meQuery.queryKey, me);
  client.setQueryData(sessionQuery.queryKey, { auth: me.auth, signedIn: true });
  void client.invalidateQueries(readBefore);
}

/** Whether `error` says the request carried no session that is current, as when one expires. */
export function isSignedOut(error: unknown): boolean {
  return error instanceof ApiError && error.code === 'NOT_SIGNED_IN';
}

/** Whether `error` says the request came from a page whose reader isn't the one signed in now. */
export function isAnothersPage(error: unknown): boolean {
  return error instanceof ApiError && error.code === 'READER_CHANGED';
}
