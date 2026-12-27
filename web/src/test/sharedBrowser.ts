// A browser that people share, for a test: its one session, whoever's it is, which every tab's page sends (S39a's follow-up),
// and the pages it loads, one after another, in a tab.
import { cleanup } from '@testing-library/react';
import { expect, vi } from 'vitest';
import type { Me } from '../api/types';
import { me } from './notes';
import { type Answer, ProblemAnswer, ready, stubServer } from './renderRoute';

export const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'], csrfToken: 'token-of-eli' };
export const vida: Me = { ...eli, userId: 'vida', displayName: 'Vida', csrfToken: 'token-of-vida' };

/** How a request names its page's reader. */
export const readerNamed = (init?: RequestInit) => new Headers(init?.headers).get('X-FRUS-Reader');

/** Someone signs in or out in another tab of the browser's, on a page of the app's, which counts it for the browser's others. */
export const countedElsewhere = () => window.localStorage.setItem('frus.signings', String(Number(window.localStorage.getItem('frus.signings')) + 1));

/** What answers where the server itself doesn't, or can't, each saying nothing of who is signed in. */
export const failures: [string, () => Response][] = [
  ['the server fails', () => new Response(JSON.stringify({ type: 'about:blank', title: 'Problem', status: 503, detail: 'Try again.', instance: '/', code: 'USER_DATA_UNAVAILABLE' }), { status: 503, headers: { 'content-type': 'application/problem+json' } })],
  ['nothing answers', () => {
    throw new TypeError('Failed to fetch');
  }],
  ['a page that says there is no such page answers', () => new Response('404 page not found', { status: 404, headers: { 'content-type': 'text/plain; charset=utf-8' } })],
  ['a page to sign in on answers', () => new Response('<h1>Sign in</h1>', { headers: { 'content-type': 'text/html' } })],
];

/**
 * What the server asks whose page it is from: what acts for someone or is theirs, and the search, the word cloud, Chronology and the maps,
 * which read their reader's own words. The rest is the volumes', which anyone reads from any page (`SpaceCensus`).
 */
const actsForSomeone = /^\/api\/v1\/(?:me|spaces|admin|nara|search|cloud|chronology|semantic)(?:\/|$)|\/related$/;

/**
 * A server that people sign in to, with an account or through a proxy, or one with no sign-in, as this browser finds it: whoever
 * `at.who` is, wherever they signed in. What comes from another's page it refuses, but for the volumes, unless `unheard`, where a proxy
 * passes on nothing of whose page a request comes from; a change without their token, as with the last one's; and a sign-out that names
 * someone else. `answers` are as `stubServer`'s, for whoever it is.
 */
export function sharedBrowser(answers: Record<string, Answer>, { auth = 'local', unheard = false }: { auth?: Me['auth']; unheard?: boolean } = {}) {
  const at: { who: Me | null } = { who: eli };
  const all: Record<string, Answer> = {
    '/readyz': ready,
    '/api/v1/auth/session': () => ({ auth, signedIn: auth !== 'local' || at.who !== null }),
    'POST /api/v1/auth/sign-out': (_: URL, init?: RequestInit) => {
      const named = readerNamed(init);
      if (at.who !== null && named !== null && decodeURIComponent(named) !== at.who.userId) return new ProblemAnswer(403, 'READER_CHANGED', 'The server’s own words.');
      at.who = null;
      return null;
    },
    'POST /api/v1/auth/sign-in': (_: URL, init?: RequestInit) => (at.who = (JSON.parse(String(init!.body)) as { name: string }).name === 'eli' ? eli : vida),
    '/api/v1/me': () => ({ ...at.who, auth }),
    '/api/v1/me/spaces': { spaces: [] },
    '/api/v1/me/projects': { total: 0, items: [] },
    ...answers,
  };
  const guarded = Object.entries(all).map(([key, answer]) => [
    key,
    (url: URL, init?: RequestInit) => {
      const [named, method] = [readerNamed(init), init?.method ?? 'GET'];
      const theirs = /^\/api\/v1\/(?:me|spaces)(?:\/|$)/.test(url.pathname);
      if (theirs && at.who === null) return new ProblemAnswer(403, 'NOT_SIGNED_IN', 'This request carries no session that is current: sign in.');
      if (at.who !== null && actsForSomeone.test(url.pathname)) {
        if (!unheard && named !== null && decodeURIComponent(named) !== at.who.userId) return new ProblemAnswer(403, 'READER_CHANGED', 'The server’s own words.');
        if (theirs && method !== 'GET' && new Headers(init?.headers).get('X-CSRF-Token') !== at.who.csrfToken) return new ProblemAnswer(403, 'CSRF_TOKEN_INVALID', 'No longer current.');
      }
      return typeof answer === 'function' ? (answer as (url: URL, init?: RequestInit) => Answer)(url, init) : answer;
    },
  ]);
  return { at, fetch: stubServer(Object.fromEntries(guarded) as Record<string, Answer>) };
}

/** That the tab has nothing for its next page but that it takes this one's place, and which addresses whoever is next in it has chosen. */
export const handedOver = (...chosen: (string | undefined)[]) =>
  expect(Object.fromEntries(Object.entries(window.sessionStorage))).toEqual({ 'frus.loadedAnew': 'true', 'frus.chosen': JSON.stringify(chosen) });
/** The same of a tab just opened, where no one was known to read before them: its address is theirs. */
export const startedAnew = () => expect(Object.fromEntries(Object.entries(window.sessionStorage))).toEqual({ 'frus.loadedAnew': 'true' });

/**
 * The page goes, with what it says to the tab's next as it does (`leaving.ts`'s `loadAnew`), and the tab with it: for a test of one
 * page, whose window outlives it.
 */
export function pageGone() {
  cleanup();
  window.dispatchEvent(new Event('pagehide'));
  document.documentElement.classList.remove('undrawn');
  document.body.removeAttribute('inert');
  window.sessionStorage.clear();
}

/**
 * The page the browser loads next in the tab, as a reload does: the app's modules as that page has them, with nothing of the last
 * page's, which goes first, but what the tab keeps and the address.
 */
export async function nextPage() {
  window.dispatchEvent(new Event('pagehide'));
  cleanup();
  document.documentElement.classList.remove('undrawn');
  document.body.removeAttribute('inert');
  vi.resetModules();
  const [{ renderAt }, { browser }, { checklistStore }, versions, { trail }] = await Promise.all([
    import('./renderRoute'),
    import('../shell/leaving'),
    import('../search/checklist'),
    import('../api/recordVersions'),
    import('../search/searchHistory').then((module) => ({ trail: module })),
  ]);
  return { renderAt, reload: vi.spyOn(browser, 'reload').mockImplementation(() => {}), checklist: checklistStore, versions, trail };
}
