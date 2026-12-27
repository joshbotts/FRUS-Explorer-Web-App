// The way out of a page, and back into one (PLAN's S39a): the browser's own ways out send what a field has yet to save, for
// it to see through without the page; the way to another space waits for what is under way, but not for ever, and stays for
// what isn't saved, and while a dialog is open; and a page the browser kept whole, which Back brings again as it was, shows
// nothing until it has asked who is reading, but not for ever either, reads itself again for the same person, and is loaded
// anew for anyone else.
import { QueryClient } from '@tanstack/react-query';
import { act, fireEvent, renderHook, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { sessionQuery, signedIn, signIn } from '../api/auth';
import { counted, everythingAnswered, onTaken, refusals, underWay } from '../api/changes';
import { getFile } from '../api/client';
import { noteAuth, noteReader, noteStay, noteStayOver, noteWhoIsThere } from '../api/reader';
import { exportCollection, importCollectionFile, renameTemplate, updateCollection } from '../api/collections';
import { searchNARA } from '../api/nara';
import type { ProjectHome } from '../api/research';
import type { EditorClient, ManagerClient } from '../api/roles';
import type { Me } from '../api/types';
import { meQuery, startImport } from '../api/userData';
import { copy } from '../copy';
import { lookupState, resetLookupState } from '../lookup/lookupState';
import { ownClock, passes, theirClock } from '../test/clock';
import { gate } from '../test/held';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { handedOver, pageGone } from '../test/sharedBrowser';
import { browser, leaveFor, loadAnew, readerIsHere, stillTheReader, useSentOnLeaving } from './leaving';
import { keptOverASwitch } from './tabMemory';

const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
const vida: Me = { ...eli, userId: 'vida', displayName: 'Vida', csrfToken: 'token-of-vida' };
const projectId = 'D0000000-0000-4000-8000-000000000000';
const project = { id: projectId, name: 'Quarantine', researchQuestion: 'Who proposed it?', tally: '1 note' };
const home: ProjectHome = {
  project,
  isActive: false,
  counts: { collections: 0, notes: 1, documentsVisited: 0, searches: 0 },
  coverage: [],
  hasTags: false,
  focusTags: [],
  leads: [],
  recentVisits: [],
  recentNotes: [],
  recentSearches: [],
  isEmpty: false,
};
const answers = {
  '/readyz': ready,
  '/api/v1/auth/session': { auth: 'local', signedIn: true },
  '/api/v1/me': eli,
  '/api/v1/me/spaces': { spaces: [] },
  '/api/v1/me/tags': { total: 0, items: [] },
  '/api/v1/me/projects': { total: 1, items: [project] },
  '/api/v1/me/preferences': preferences,
  [`/api/v1/me/projects/${projectId}/home`]: home,
  [`PATCH /api/v1/me/projects/${projectId}`]: (_: URL, init?: RequestInit) => ({ ...project, ...(JSON.parse(String(init!.body)) as object) }),
};

const settle = (time = 50) => act(() => new Promise<void>((done) => setTimeout(done, time)));
/** The browser takes the page away, or shows it: one it kept as it was, if `persisted`. */
const page = (type: 'pagehide' | 'pageshow', persisted = false) =>
  act(async () => void window.dispatchEvent(Object.assign(new Event(type), { persisted })));

/** Project Home, with the question's field. */
async function question() {
  renderAt(`/projects/${projectId}`, { askSession: true });
  return (await screen.findByRole('textbox', { name: 'Research question' })) as HTMLTextAreaElement;
}
/** Whether anything of the page is drawn, or of a dialog on it, by the rule in app.css that web/e2e/spaces.spec.ts sees in a browser. */
const drawn = () => !document.documentElement.classList.contains('undrawn');
const patches = (fetch: ReturnType<typeof stubServer>) => fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => init!);

beforeEach(() => {
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
});

afterEach(() => {
  pageGone();
  vi.unstubAllGlobals();
});

describe('a page the browser takes away', () => {
  it('sends what a field has yet to save, for the browser to see through, once', async () => {
    const fetch = stubServer(answers);
    const field = await question();
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    expect(patches(fetch)).toEqual([]);
    await page('pagehide');
    expect(patches(fetch).map((init) => [JSON.parse(String(init.body)), init.keepalive])).toEqual([
      [expect.objectContaining({ researchQuestion: 'Who proposed it, and when?' }), true],
    ]);
    // Brought back, the field saves after a pause as it did, by the page itself.
    await page('pageshow', true);
    await settle();
    fireEvent.change(field, { target: { value: 'Who proposed it, and why?' } });
    await waitFor(() => expect(patches(fetch)).toHaveLength(2), { timeout: 2000 });
    expect(patches(fetch)[1]!.keepalive).toBeUndefined();
  });

  it.each([
    ['a visit’s', '/visits/', 'visits', 'Name', { displayName: 'Berlin', projectIds: [], tiers: [], documentCount: 0, indexedDocumentCount: 0, served: true, deliverables: {}, sections: [], storedTargets: [], documents: [] }],
    ['a scope’s', '/browse/scopes/', 'volume-scopes', 'Name', { volumeIds: [], cataloguedCount: 0 }],
  ])('sends %s name still being typed, once, and not one just as the server refused it', async (_whose, page_, records, label, held) => {
    let taken = true;
    const path = `/api/v1/me/${records}/${projectId}`;
    const fetch = stubServer({
      ...answers,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage: { indexed: 0, total: 0 } },
      [path]: { id: projectId, name: 'Berlin', ...held },
      [`PATCH ${path}`]: (_: URL, init?: RequestInit) =>
        taken ? { id: projectId, ...held, ...(JSON.parse(String(init!.body)) as object) } : new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.'),
    });
    renderAt(`${page_}${projectId}${records === 'volume-scopes' ? '/edit' : ''}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: records === 'visits' ? copy.visits.nameA11y : label });
    fireEvent.change(field, { target: { value: 'Berlin, 1961' } });
    await page('pagehide');
    await page('pagehide');
    const names = () => patches(fetch).map((init) => [(JSON.parse(String(init.body)) as { name: string }).name, init.keepalive]);
    await waitFor(() => expect(names()).toEqual([['Berlin, 1961', true]]));
    await page('pageshow');
    taken = false;
    fireEvent.change(field, { target: { value: 'Berlin, 1962' } });
    fireEvent.blur(field);
    expect(await screen.findByText('The disk is full.')).toBeTruthy();
    await page('pagehide');
    await settle();
    expect(names()).toEqual([['Berlin, 1961', true], ['Berlin, 1962', undefined]]);
    // One typed since is another.
    await page('pageshow');
    fireEvent.change(field, { target: { value: 'Berlin, 1963' } });
    await page('pagehide');
    await settle();
    expect(names().at(-1)).toEqual(['Berlin, 1963', true]);
  });

  it('tries again what was refused of a field that has gone, as its window is left, and says no more of it once it is taken', async () => {
    let up = false;
    const fetch = stubServer({
      ...answers,
      [`PATCH /api/v1/me/projects/${projectId}`]: (_: URL, init?: RequestInit) =>
        up ? { ...project, ...(JSON.parse(String(init!.body)) as object) } : new ProblemAnswer(503, 'USER_STORE_BUSY', 'The server is busy.'),
    });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
    await act(() => router.navigate({ to: '/settings/tags' }));
    const line = () => screen.queryByRole('region', { name: copy.wordsLeft.region });
    await waitFor(() => expect(line()?.textContent).toMatch(/^Research question in “Quarantine”: The server is busy\. /));
    expect(patches(fetch)).toHaveLength(1);
    up = true;
    const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
    await act(async () => void window.dispatchEvent(new Event('blur')));
    await waitFor(() => expect(line()).toBeNull());
    focused.mockRestore();
    expect(patches(fetch).map((init) => (JSON.parse(String(init.body)) as { researchQuestion: string }).researchQuestion)).toEqual(Array(2).fill('Who proposed it, and when?'));
  });

  it('sends nothing where nothing waits', async () => {
    const fetch = stubServer(answers);
    await question();
    const before = fetch.mock.calls.length;
    await page('pagehide');
    await settle();
    expect(fetch.mock.calls).toHaveLength(before);
  });

  it('sends no name that was opened and not typed in, though it is stored with a space the field would leave out', async () => {
    const visit = { id: projectId, name: 'Berlin ', displayName: 'Berlin ', projectIds: [], tiers: [], documentCount: 0, indexedDocumentCount: 0, served: true, deliverables: {}, sections: [], storedTargets: [], documents: [] };
    const fetch = stubServer({ ...answers, [`/api/v1/me/visits/${projectId}`]: visit, '/api/v1/me/visits': { total: 1, items: [visit] } });
    const { router } = renderAt(`/visits/${projectId}`, { askSession: true });
    expect(((await screen.findByRole('textbox', { name: copy.visits.nameA11y })) as HTMLInputElement).value).toBe('Berlin ');
    await page('pagehide');
    await page('pageshow');
    await act(() => router.navigate({ to: '/visits' }));
    await settle();
    expect(patches(fetch)).toEqual([]);
  });
});

describe('a page the browser kept, and brings back', () => {
  beforeEach(ownClock);
  afterEach(() => {
    pageGone();
    theirClock();
  });
  const settle = (time = 50) => passes(time);

  it('reads what it shows again for the same person, with what they were writing as it was', async () => {
    let asked = home;
    const fetch = stubServer({ ...answers, [`/api/v1/me/projects/${projectId}/home`]: () => asked, [`PATCH /api/v1/me/projects/${projectId}`]: new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.') });
    const field = await question();
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await page('pagehide', true);
    await settle();
    asked = { ...home, counts: { ...home.counts, notes: 41 } };
    const before = fetch.mock.calls.length;
    expect(drawn()).toBe(false);
    await page('pageshow', true);
    expect(await screen.findByText('41')).toBeTruthy();
    expect(drawn()).toBe(true);
    const again = fetch.mock.calls.slice(before).map(([url]) => String(url));
    // Who is reading, before anything of theirs, and once: that is of what never goes out of date, and is not read again.
    expect(again.slice(0, 2)).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    expect(again.filter((path) => ['/api/v1/auth/session', '/api/v1/me'].includes(path))).toHaveLength(2);
    expect(again).toContain('/api/v1/me/spaces');
    expect(browser.reload).not.toHaveBeenCalled();
    expect(field.isConnected && field.value).toBe('Who proposed it, and when?');
  });

  it('is loaded anew once no one is signed in, or someone else is, and shows nothing more of who was', async () => {
    for (const [session, who] of [
      [{ auth: 'local', signedIn: false }, new ProblemAnswer(403, 'NOT_SIGNED_IN', 'Sign in first.')],
      [{ auth: 'local', signedIn: true }, { ...eli, userId: 'vida', displayName: 'Vida' }],
      [{ auth: 'header', signedIn: true }, new ProblemAnswer(403, 'NOT_SIGNED_IN', 'The proxy names no one.')],
    ] as const) {
      const now = { session: answers['/api/v1/auth/session'] as unknown, who: eli as unknown };
      const fetch = stubServer({ ...answers, '/api/v1/auth/session': () => now.session, '/api/v1/me': () => now.who });
      await question();
      // As Search keeps its last rows for the tab, which a sign-out in another tab leaves there.
      window.sessionStorage.setItem('frus.search.trail', '{}');
      await page('pagehide', true);
      [now.session, now.who] = [session, who];
      const before = fetch.mock.calls.length;
      await page('pageshow', true);
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      await settle();
      // Not for a moment, from when it was left.
      expect(drawn()).toBe(false);
      expect(Object.entries(window.sessionStorage)).toEqual([['frus.chosen', '[]']]);
      expect(fetch.mock.calls.slice(before).filter(([url]) => /\/me\/(tags|projects)/.test(String(url)))).toEqual([]);
      vi.mocked(browser.reload).mockClear();
      pageGone();
    }
  });

  it('is loaded anew where a proxy that signs people in answers for the server, with a page of its own, the way to one or a refusal', async () => {
    const itsPage = () => new Response('<!doctype html><title>Sign in</title>', { headers: { 'content-type': 'text/html' } });
    // A fetch may not follow the way to another site's page, and is only told of it where it asks not to.
    const elsewhere = (_: URL, init?: RequestInit) => {
      if (init?.redirect !== 'manual') throw new TypeError('Failed to fetch');
      return Object.defineProperties(new Response(null, { status: 204 }), { type: { value: 'opaqueredirect' }, status: { value: 0 }, ok: { value: false } });
    };
    const refuses = (status: number) => () => new Response('{"error":"unauthorized"}', { status, headers: { 'content-type': 'application/json' } });
    // Before all it passes on, or before all but what anyone may ask.
    for (const [proxy, all] of [itsPage, elsewhere, refuses(401), refuses(403)].flatMap((proxy) => [[proxy, true], [proxy, false]] as const)) {
      let signedOut = false;
      stubServer({
        ...answers,
        '/api/v1/auth/session': (url: URL, init?: RequestInit) => (signedOut && all ? proxy(url, init) : { auth: 'header', signedIn: true }),
        '/api/v1/me': (url: URL, init?: RequestInit) => (signedOut ? proxy(url, init) : { ...eli, auth: 'header' }),
      });
      await question();
      await page('pagehide', true);
      signedOut = true;
      await page('pageshow', true);
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      expect(drawn()).toBe(false);
      vi.mocked(browser.reload).mockClear();
      pageGone();
    }
  });

  it('is drawn as it was once the server has said nothing in five seconds, and loaded anew if it says someone else later', async () => {
    const asked = gate();
    let who: () => unknown = () => eli;
    const fetch = stubServer({ ...answers, '/api/v1/me': () => who() });
    const field = await question();
    await settle();
    await page('pagehide', true);
    who = () => asked.opened.then(() => ({ ...eli, userId: 'vida', displayName: 'Vida' }));
    const before = fetch.mock.calls.length;
    const takesKeys = () => !document.body.hasAttribute('inert');
    await page('pageshow', true);
    await settle(4_900);
    expect([drawn(), takesKeys()]).toEqual([false, false]);
    await settle(200);
    expect([field.isConnected, drawn(), takesKeys()]).toEqual([true, true, true]);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(fetch.mock.calls.slice(before).map(([url]) => String(url))).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    await act(async () => asked.open());
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
    expect(drawn()).toBe(false);
  });

  it('goes by nothing that it had asked before the browser took it away', async () => {
    const [asked, askedSince] = [gate(), gate()];
    const his = { ...eli, auth: 'header' };
    let who: () => unknown = () => his;
    const fetch = stubServer({ ...answers, '/api/v1/auth/session': { auth: 'header', signedIn: true }, '/api/v1/me': () => who() });
    await question();
    await settle();
    // Someone with no session comes back to its window, and goes on to another page.
    who = () => asked.opened.then(() => new ProblemAnswer(403, 'NOT_SIGNED_IN', 'The proxy names no one.'));
    window.dispatchEvent(new Event('focus'));
    await settle(100);
    await page('pagehide', true);
    who = () => askedSince.opened.then(() => his);
    await page('pageshow', true);
    await settle();
    const before = fetch.mock.calls.length;
    await act(async () => asked.open());
    await settle();
    expect(fetch.mock.calls.slice(before).map(([url]) => String(url))).toEqual([]);
    expect(drawn()).toBe(false);
    await act(async () => askedSince.open());
    await settle();
    expect(drawn()).toBe(true);
    expect(fetch.mock.calls.length).toBeGreaterThan(before);
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('keeps what is on it, though what it had asked by then is answered that no one is signed in, as no one was', async () => {
    const [asked, askedSince] = [gate(), gate()];
    let session: () => unknown = () => answers['/api/v1/auth/session'];
    stubServer({ ...answers, '/api/v1/auth/session': () => session() });
    const field = await question();
    await settle();
    session = () => asked.opened.then(() => ({ auth: 'local', signedIn: false }));
    window.dispatchEvent(new Event('focus'));
    await settle(100);
    await page('pagehide', true);
    session = () => askedSince.opened.then(() => answers['/api/v1/auth/session']);
    await page('pageshow', true);
    await act(async () => asked.open());
    await settle();
    await act(async () => askedSince.open());
    await settle();
    expect([drawn(), field.isConnected]).toEqual([true, true]);
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('stays undrawn once Sign Out has it loaded anew, though it is told of its reader only then', async () => {
    const asked = gate();
    let who: () => unknown = () => eli;
    const fetch = stubServer({ ...answers, '/api/v1/me': () => who(), 'POST /api/v1/auth/sign-out': null });
    await question();
    await settle();
    await page('pagehide', true);
    who = () => asked.opened.then(() => eli);
    await page('pageshow', true);
    await settle(5_100);
    expect(drawn()).toBe(true);
    fireEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
    await settle();
    expect(browser.reload).toHaveBeenCalledTimes(1);
    expect(drawn()).toBe(false);
    const before = fetch.mock.calls.length;
    await act(async () => asked.open());
    await settle();
    expect([drawn(), document.body.hasAttribute('inert')]).toEqual([false, true]);
    expect(fetch.mock.calls.slice(before)).toEqual([]);
  });

  describe('since when someone has signed in or out at the browser', () => {
    const unreachable = () => {
      throw new TypeError('Failed to fetch');
    };
    /** What the tab keeps by now, its next page having been another space's, where Eli signed out and Vida in. */
    const hers = { 'frus.reader': 'vida', 'frus.chosen': '["K1"]', 'frus.citationLookup': '{"text":"Hers"}', 'frus.search.heldLists': '{"reader":"vida","held":{}}' };
    /** Or where she has used its next page with no one named, as a proxy lets anyone, he having left nothing in it. */
    const unnamed = { 'frus.lastReader': 'eli', 'frus.citationLookup': '{"text":"Hers"}' };
    /** Eli's page, kept whole, and that someone has since, as the browser says; or the tab, by what it keeps, which is `whose` by now. */
    async function keptSince(session: () => unknown, whose?: Record<string, string>, who: Me = eli) {
      let answer: () => unknown = () => answers['/api/v1/auth/session'];
      let reads = eli;
      const fetch = stubServer({ ...answers, '/api/v1/auth/session': () => answer(), '/api/v1/me': () => reads });
      const field = await question();
      await settle();
      await page('pagehide', true);
      expect(drawn()).toBe(false);
      if (whose === undefined) window.localStorage.setItem('frus.signings', '41');
      else {
        window.sessionStorage.clear();
        for (const [name, value] of Object.entries(whose)) window.sessionStorage.setItem(name, value);
      }
      [answer, reads] = [session, who];
      return { field, fetch };
    }
    const kept = () => Object.fromEntries(Object.entries(window.sessionStorage));
    const loadings = () => vi.mocked(browser.reload).mock.calls.length;
    const saysHeIsThere = () => answers['/api/v1/auth/session'];

    it.each([
      ['in another tab, as the browser has kept count', undefined],
      ['in this tab, which is another’s by now', hers],
      ['in this tab, or no one, which keeps what it says of no one’s', unnamed],
    ])('%s, is shown to no one where the server can’t say that its reader is there, and is loaded anew, once', async (_where, whose) => {
      const cases: [string, (later: Promise<void>) => unknown, number][] = [
        ['no network', unreachable, 100],
        ['not ready', () => new ProblemAnswer(503, 'NOT_READY', 'Starting.'), 100],
        ['the proxy’s own page', () => new Response('<h1>502 Bad Gateway</h1>', { status: 502, headers: { 'content-type': 'text/html' } }), 100],
        ['an address that isn’t its own', () => new ProblemAnswer(403, 'HOST_NOT_ALLOWED', 'This server is at http://localhost:8080.'), 100],
        ['silence, and then that he is', (later) => later.then(saysHeIsThere), 5_100],
      ];
      for (const [what, session, within] of cases) {
        const later = gate();
        await keptSince(() => session(later.opened), whose);
        const before = kept();
        const shown = vi.spyOn(document.documentElement.classList, 'toggle');
        await page('pageshow', true);
        if (within > 5_000) {
          await settle(4_800);
          expect([what, loadings(), drawn()]).toEqual([what, 0, false]);
        }
        await settle(within);
        expect([what, loadings(), drawn()]).toEqual([what, 1, false]);
        // What is said after that is of no use to it.
        await act(async () => later.open());
        await settle(4_000);
        expect([what, loadings(), drawn()]).toEqual([what, 1, false]);
        // It has not been drawn for a moment; and what the tab keeps is as it was, for whose it says it is.
        expect(shown.mock.calls.filter(([name, on]) => name === 'undrawn' && !on)).toEqual([]);
        expect(document.body.hasAttribute('inert')).toBe(true);
        expect(kept()).toEqual(before);
        shown.mockRestore();
        vi.mocked(browser.reload).mockClear();
        pageGone();
        window.localStorage.removeItem('frus.signings');
        vi.unstubAllGlobals();
      }
    });

    it('in this tab, adds nothing to what the tab keeps for whoever has it by now, though something it had asked is answered only then', async () => {
      const read = gate();
      let answer: () => unknown = () => answers['/api/v1/auth/session'];
      stubServer({
        ...answers,
        '/api/v1/auth/session': () => answer(),
        'POST /api/v1/citation-lookup/fields': () => read.opened.then(() => ({ subseries: '1961–1963', volumeNumber: 'VI', partNumber: '', documentNumber: '1', pageNumber: '', canLookUp: true })),
      });
      renderAt('/lookup', { askSession: true });
      fireEvent.change(await screen.findByRole('textbox', { name: copy.lookup.pasteHeader }), { target: { value: 'FRUS, 1961–1963, vol. VI, doc. 1' } });
      await settle(1_000);
      expect(kept()['frus.citationLookup']).toContain('doc. 1');
      await page('pagehide', true);
      window.sessionStorage.clear();
      for (const [name, value] of Object.entries(hers)) window.sessionStorage.setItem(name, value);
      answer = unreachable;
      await page('pageshow', true);
      await act(async () => read.open());
      await settle();
      expect(lookupState().derived.documentNumber).toBe('1');
      expect(loadings()).toBe(1);
      expect(kept()).toEqual(hers);
      resetLookupState();
    });

    it('in this tab, is as it was once the server says that its reader is there, and the tab is theirs again, with nothing of whoever’s it has been', async () => {
      // Vida's, or no one's yet, Eli having signed out in it and in again in another; or his still by name, and not what is in it.
      for (const whose of [hers, { 'frus.chosen': '[]' }, unnamed] as Record<string, string>[]) {
        const asked = gate();
        const { field } = await keptSince(() => asked.opened.then(saysHeIsThere), whose);
        await page('pageshow', true);
        await settle();
        expect([drawn(), kept()]).toEqual([false, whose]);
        await act(async () => asked.open());
        await settle();
        expect([field.isConnected, drawn(), loadings()]).toEqual([true, true, 0]);
        expect(kept()).toEqual({ 'frus.reader': 'eli', 'frus.chosen': '[]' });
        pageGone();
      }
    });

    it('in this tab, is loaded anew for whoever else is there, with what the tab keeps where that is theirs, and for no one, with nothing', async () => {
      const otis: Me = { ...vida, userId: 'otis', displayName: 'Otis' };
      const noOne = () => ({ auth: 'local', signedIn: false });
      for (const [session, who, keeps] of [
        [saysHeIsThere, vida, hers],
        [saysHeIsThere, otis, { 'frus.chosen': '[]' }],
        [noOne, eli, { 'frus.chosen': '[]' }],
      ] as const) {
        await keptSince(session, hers, who);
        await page('pageshow', true);
        await settle();
        expect([loadings(), drawn(), kept()]).toEqual([1, false, keeps]);
        vi.mocked(browser.reload).mockClear();
        pageGone();
      }
    });

    it('in this tab, is loaded anew for no one, where no one was ever named on it, and is as it was where the tab is no one’s still', async () => {
      for (const [whose, loaded] of [[hers, true], [{}, false]] as [Record<string, string>, boolean][]) {
        // Behind a proxy that lets anyone read.
        stubServer({ ...answers, '/api/v1/auth/session': { auth: 'header', signedIn: true }, '/api/v1/me': new ProblemAnswer(403, 'NOT_SIGNED_IN', 'This request carries no session that is current.') });
        renderAt('/lookup', { askSession: true });
        const form = await screen.findByRole('textbox', { name: copy.lookup.pasteHeader });
        await settle();
        await page('pagehide', true);
        for (const [name, value] of Object.entries(whose)) window.sessionStorage.setItem(name, value);
        await page('pageshow', true);
        await settle();
        expect([loadings(), drawn(), form.isConnected]).toEqual([loaded ? 1 : 0, !loaded, true]);
        if (loaded) expect(kept()).toEqual({ 'frus.chosen': '[]' });
        vi.mocked(browser.reload).mockClear();
        pageGone();
      }
    });

    it('is as it was in a tab that is its reader’s still, though the page after it had yet to be told who was there', async () => {
      const handed = { 'frus.search.heldLists': '{"reader":"eli","held":{}}' };
      for (const [whose, more] of [[{ 'frus.lastReader': 'eli' }, {}], [{ 'frus.reader': 'eli' }, handed]] as const) {
        const { field } = await keptSince(unreachable, { ...whose, ...more });
        await page('pageshow', true);
        await settle();
        expect(field.isConnected && drawn()).toBe(true);
        expect(browser.reload).not.toHaveBeenCalled();
        // What the way to another space had the tab keep, the page has itself.
        expect(kept()).toEqual(whose);
        pageGone();
      }
    });

    it('is as it was once the server says that its reader is there, taking no key until then, nor a dialog on it, with the focus where it was', async () => {
      const asked = gate();
      const { field } = await keptSince(() => asked.opened.then(saysHeIsThere));
      window.sessionStorage.setItem('frus.citationLookup', '{"text":"His"}');
      const before = kept();
      const dialog = document.body.appendChild(document.createElement('dialog'));
      dialog.setAttribute('open', '');
      const inside = dialog.appendChild(document.createElement('button'));
      const holds = () => [document.body, dialog].map((each) => each.hasAttribute('inert'));
      try {
        for (const had of [field, inside]) {
          act(() => had.focus());
          await page('pageshow', true);
          await settle();
          expect([drawn(), ...holds()]).toEqual([false, true, true]);
          // As a browser does to what is held so, which jsdom does not.
          act(() => had.blur());
          if (had === field) {
            await page('pagehide', true);
            expect([drawn(), ...holds()]).toEqual([false, false, false]);
            expect(document.activeElement).toBe(field);
            window.localStorage.setItem('frus.signings', '42');
          }
        }
        await act(async () => asked.open());
        await waitFor(() => expect(drawn()).toBe(true));
        expect(holds()).toEqual([false, false]);
        expect(document.activeElement).toBe(inside);
        expect(browser.reload).not.toHaveBeenCalled();
        expect(field.isConnected).toBe(true);
        // The tab, which has been no one else's, keeps what it did.
        expect(kept()).toEqual(before);
      } finally {
        dialog.remove();
      }
    });

    it('is as it was where the browser keeps nothing, which can’t say so', async () => {
      const keeps = vi.spyOn(Storage.prototype, 'getItem').mockImplementation(() => {
        throw new DOMException('The operation is insecure.', 'SecurityError');
      });
      try {
        stubServer({ ...answers, '/api/v1/auth/session': () => (gone ? unreachable() : answers['/api/v1/auth/session']) });
        let gone = false;
        const field = await question();
        await settle();
        await page('pagehide', true);
        gone = true;
        await page('pageshow', true);
        await settle();
        expect(field.isConnected && drawn()).toBe(true);
        expect(browser.reload).not.toHaveBeenCalled();
      } finally {
        keeps.mockRestore();
      }
    });
  });

  it('goes on asking where the server can’t say, until it does', async () => {
    let session: () => unknown = () => answers['/api/v1/auth/session'];
    let who: unknown = eli;
    const fetch = stubServer({ ...answers, '/api/v1/auth/session': () => session(), '/api/v1/me': () => who });
    const field = await question();
    await settle();
    await page('pagehide', true);
    session = () => new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    const asked = () => fetch.mock.calls.filter(([url]) => String(url) === '/api/v1/auth/session').length;
    act(() => field.focus());
    await page('pageshow', true);
    await settle(100);
    expect(field.isConnected && drawn()).toBe(true);
    expect(document.activeElement).toBe(field);
    const before = asked();
    const next = screen.getAllByRole('link')[0]!;
    act(() => next.focus());
    await settle(5_000);
    expect(asked()).toBe(before + 1);
    // The focus is where they have taken it since.
    expect(document.activeElement).toBe(next);
    await settle(4_800);
    // Someone else has signed in since, and the server is back.
    session = () => answers['/api/v1/auth/session'];
    who = { ...eli, userId: 'vida', displayName: 'Vida' };
    await settle(300);
    expect(browser.reload).toHaveBeenCalledTimes(1);
    expect(drawn()).toBe(false);
  });

  it('leaves the focus where its reader has taken it meanwhile, once the server says that they are there', async () => {
    let session: () => unknown = () => answers['/api/v1/auth/session'];
    stubServer({ ...answers, '/api/v1/auth/session': () => session() });
    const field = await question();
    await settle();
    await page('pagehide', true);
    session = () => new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    act(() => field.focus());
    await page('pageshow', true);
    await settle(100);
    expect(document.activeElement).toBe(field);
    const next = screen.getAllByRole('link')[0]!;
    act(() => next.focus());
    session = () => answers['/api/v1/auth/session'];
    await settle(5_300);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(drawn()).toBe(true);
    expect(document.activeElement).toBe(next);
  });

  it('asks no more for the time before, once it has been taken away again, nor is drawn by it as it is brought back again', async () => {
    let session: () => unknown = () => answers['/api/v1/auth/session'];
    const fetch = stubServer({ ...answers, '/api/v1/auth/session': () => session() });
    await question();
    await settle();
    await page('pagehide', true);
    session = () => new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    await page('pageshow', true);
    await settle(100);
    await page('pagehide', true);
    const asked = () => fetch.mock.calls.filter(([url]) => String(url) === '/api/v1/auth/session').length;
    const before = asked();
    await settle(6_000);
    expect(asked()).toBe(before);
    // The server says nothing at all, for five seconds from each time.
    session = () => new Promise(() => {});
    await page('pageshow', true);
    await settle(3_000);
    await page('pagehide', true);
    await page('pageshow', true);
    await settle(4_800);
    expect(drawn()).toBe(false);
    await settle(300);
    expect(drawn()).toBe(true);
  });

  it('reads nothing again until its reader is back, if they have gone to another window by the time that the server says they are there', async () => {
    const asked = gate();
    let session: () => unknown = () => answers['/api/v1/auth/session'];
    const fetch = stubServer({ ...answers, '/api/v1/auth/session': () => session() });
    await question();
    await settle();
    await page('pagehide', true);
    session = () => asked.opened.then(() => answers['/api/v1/auth/session']);
    await page('pageshow', true);
    const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
    act(() => void window.dispatchEvent(new Event('blur')));
    await settle();
    const homes = () => fetch.mock.calls.filter(([url]) => String(url).endsWith('/home')).length;
    const before = homes();
    await act(async () => asked.open());
    await settle();
    expect([drawn(), homes()]).toEqual([true, before]);
    focused.mockRestore();
    act(() => void window.dispatchEvent(new Event('focus')));
    await settle(100);
    expect(homes()).toBe(before + 1);
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('is as it was, and asks no more, where the server won’t say, as at an address that isn’t its own', async () => {
    const session = { answer: answers['/api/v1/auth/session'] as unknown };
    const fetch = stubServer({ ...answers, '/api/v1/auth/session': () => session.answer });
    const field = await question();
    await settle();
    window.sessionStorage.setItem('frus.citationLookup', '{}');
    await page('pagehide', true);
    session.answer = new ProblemAnswer(403, 'HOST_NOT_ALLOWED', 'This server is at http://localhost:8080.');
    const before = fetch.mock.calls.length;
    await page('pageshow', true);
    await settle(11_000);
    expect(field.isConnected && drawn()).toBe(true);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(window.sessionStorage.getItem('frus.citationLookup')).toBe('{}');
    expect(fetch.mock.calls.slice(before).map(([url]) => String(url))).toEqual(['/api/v1/auth/session']);
  });

  it('goes by nothing said of who was reading before its reader signed in on it again', async () => {
    const asked = gate();
    let who: () => unknown = () => eli;
    stubServer({ ...answers, '/api/v1/me': () => who(), 'POST /api/v1/auth/sign-in': { ...eli, csrfToken: 'token-of-now' } });
    const { client } = renderAt(`/projects/${projectId}`, { askSession: true });
    await screen.findByRole('textbox', { name: 'Research question' });
    await settle();
    await page('pagehide', true);
    // Vida was, as the page was brought back, and has signed out since.
    who = () => asked.opened.then(() => vida);
    await page('pageshow', true);
    await settle(5_100);
    expect(drawn()).toBe(true);
    who = () => eli;
    await act(async () => signedIn(client, await signIn('eli', 'a made-up password')));
    await settle();
    await act(async () => asked.open());
    await settle();
    expect(client.getQueryData(meQuery.queryKey)).toEqual({ ...eli, csrfToken: 'token-of-now' });
    expect(client.getQueryData(sessionQuery.queryKey)?.signedIn).toBe(true);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(drawn()).toBe(true);
  });

  it('says no more that someone else has signed in once its reader is the one signed in', async () => {
    let who: unknown = eli;
    stubServer({ ...answers, '/api/v1/me': () => who });
    await question();
    await settle();
    who = vida;
    await act(() => stillTheReader());
    expect(screen.getByText(copy.whosePage.changed('Eli'))).toBeTruthy();
    await page('pagehide', true);
    who = eli;
    await page('pageshow', true);
    await settle();
    expect(screen.queryByText(copy.whosePage.changed('Eli'))).toBeNull();
    expect(drawn()).toBe(true);
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('is drawn as it was at once where there is no network, which a query of the page’s would wait for', async () => {
    let network = true;
    stubServer({
      ...answers,
      '/api/v1/auth/session': () => {
        if (!network) throw new TypeError('Failed to fetch');
        return answers['/api/v1/auth/session'];
      },
    });
    const field = await question();
    await page('pagehide', true);
    network = false;
    act(() => void window.dispatchEvent(new Event('offline')));
    try {
      await page('pageshow', true);
      await settle();
      expect(field.isConnected && drawn()).toBe(true);
      expect(browser.reload).not.toHaveBeenCalled();
    } finally {
      act(() => void window.dispatchEvent(new Event('online')));
    }
  });

  it('goes by no answer from before it was taken away again', async () => {
    const asked = gate();
    let who: () => unknown = () => eli;
    stubServer({ ...answers, '/api/v1/me': () => who() });
    await question();
    await page('pagehide', true);
    who = () => asked.opened.then(() => eli);
    await page('pageshow', true);
    await page('pagehide', true);
    // Answered as the page lies kept, or as it wakes; and someone else has signed in since.
    who = () => new Promise(() => {});
    await page('pageshow', true);
    await act(async () => asked.open());
    await settle();
    expect(drawn()).toBe(false);
  });

  it('comes back at once, as it was, on a server with no sign-in, which has one reader', async () => {
    const fetch = stubServer({ ...answers, '/api/v1/auth/session': { auth: 'none', signedIn: true }, '/api/v1/me': { ...eli, auth: 'none' } });
    const field = await question();
    await settle();
    const before = fetch.mock.calls.length;
    await page('pagehide', true);
    expect(drawn()).toBe(true);
    // As the way to another space has the tab keep what the page holds.
    window.sessionStorage.setItem('frus.search.heldLists', '{}');
    await page('pageshow', true);
    await settle();
    expect(fetch.mock.calls).toHaveLength(before);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(field.isConnected && drawn()).toBe(true);
    expect(window.sessionStorage.getItem('frus.search.heldLists')).toBeNull();
  });

  it('is left as it was where the server can’t say who is reading; and one just loaded asks for nothing twice', async () => {
    const notReady = () => new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    const badGateway = () => new Response('<h1>502 Bad Gateway</h1>', { status: 502, headers: { 'content-type': 'text/html' } });
    // As a proxy says while the server starts again behind it.
    const notFound = () => new Response('404 page not found', { status: 404, headers: { 'content-type': 'text/plain; charset=utf-8' } });
    const unreachable = () => {
      throw new TypeError('Failed to fetch');
    };
    let session: () => unknown = () => answers['/api/v1/auth/session'];
    const fetch = stubServer({ ...answers, '/api/v1/auth/session': () => session() });
    const field = await question();
    await settle();
    const before = fetch.mock.calls.length;
    await page('pageshow');
    await settle();
    expect(fetch.mock.calls).toHaveLength(before);
    for (const answer of [notReady, badGateway, notFound, unreachable]) {
      session = answer;
      await page('pagehide', true);
      expect(drawn()).toBe(false);
      await page('pageshow', true);
      await settle();
      expect(browser.reload).not.toHaveBeenCalled();
      expect(field.isConnected && drawn()).toBe(true);
    }
    // And nothing of theirs is asked for.
    expect(new Set(fetch.mock.calls.slice(before).map(([url]) => String(url)))).toEqual(new Set(['/api/v1/auth/session']));
  });
});

describe('a page loaded anew', () => {
  it('leaves the next nothing in the tab, whatever is kept there as it goes, and asks nothing', async () => {
    stubServer(answers);
    await question();
    window.sessionStorage.setItem('frus.citationLookup', '{}');
    const keeps = () => window.sessionStorage.setItem('frus.search.trail', '{}');
    window.addEventListener('pagehide', keeps);
    try {
      loadAnew();
      expect(browser.reload).toHaveBeenCalledTimes(1);
      // Nothing on it is drawn, and nothing takes a key or is read out, while the next is on its way.
      expect(drawn()).toBe(false);
      expect(document.body.hasAttribute('inert')).toBe(true);
      handedOver();
      await page('pagehide');
      handedOver();
    } finally {
      window.removeEventListener('pagehide', keeps);
    }
  });
});

describe('a page that is to be loaded anew', () => {
  it('asks for it again where the next is stopped on its way, each time after twice as long, until it goes', async () => {
    stubServer(answers);
    await question();
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    try {
      const times = () => vi.mocked(browser.reload).mock.calls.length;
      loadAnew();
      const asked = [times()];
      for (const wait of [9_900, 200, 19_800, 200, 39_800, 200]) {
        await vi.advanceTimersByTimeAsync(wait);
        asked.push(times());
      }
      expect(asked).toEqual([1, 1, 2, 2, 3, 3, 4]);
      await page('pagehide');
      await vi.advanceTimersByTimeAsync(200_000);
      expect(times()).toBe(4);
    } finally {
      vi.useRealTimers();
    }
  });

  it('hands on each address that whoever is next has gone to on it, however often it is asked for, and as it goes', async () => {
    stubServer(answers);
    await question();
    const { router } = renderAt('/settings/tags', { askSession: true });
    await settle();
    const names: string[] = [];
    for (const to of ['/browse', '/about']) {
      act(() => router.history.push(to));
      names.push(router.history.location.state.__TSR_key!);
      loadAnew({ chosen: names.at(-1) });
    }
    loadAnew();
    handedOver(...names);
    // As a page tells it that keeps something as it goes.
    window.sessionStorage.setItem('frus.chosen', '[]');
    await page('pagehide');
    handedOver(...names);
    // The next page to go hands on none of them.
    loadAnew();
    handedOver();
  });
});

describe('whether a page’s reader is still there, for what can’t say whose page it is from', () => {
  it('is what the server says, or said last where it can’t; and where no one is signed in what is asked is refused by itself', async () => {
    let [session, who]: unknown[] = [answers['/api/v1/auth/session'], eli];
    stubServer({ ...answers, '/api/v1/auth/session': () => session, '/api/v1/me': () => who });
    expect(await stillTheReader()).toBe(true);
    await question();
    await settle();
    const down = new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    const nobody = { auth: 'local', signedIn: false };
    const asked: [unknown, unknown, boolean][] = [
      [session, eli, true],
      [down, eli, true],
      [session, vida, false],
      // Vida was, when it was last known.
      [down, vida, false],
      [session, down, false],
      [nobody, vida, true],
      [session, eli, true],
      [down, eli, true],
    ];
    for (const [index, [now, reads, still]] of asked.entries()) {
      [session, who] = [now, reads];
      expect(await act(() => stillTheReader()), `question ${index}`).toBe(still);
    }
  });

  it('is what the server says though the window has been left before it does', async () => {
    const asked = gate();
    let who: () => unknown = () => eli;
    stubServer({ ...answers, '/api/v1/me': () => who() });
    await question();
    await settle();
    who = () => asked.opened.then(() => vida);
    const still = stillTheReader();
    await settle();
    const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
    act(() => void window.dispatchEvent(new Event('blur')));
    await settle();
    focused.mockRestore();
    await act(async () => asked.open());
    expect(await still).toBe(false);
  });
});

describe('whether a page’s reader is at it, for a record that it reads again by itself', () => {
  it('is so where no one signs in, and with accounts, whose server refuses anyone else, and nothing is asked; but not once it is left, or someone else is known to be there', async () => {
    const fetch = stubServer(answers);
    expect(await readerIsHere()).toBe(true);
    noteReader('eli');
    noteAuth('local');
    expect(await readerIsHere()).toBe(true);
    noteStayOver();
    expect(await readerIsHere()).toBe(false);
    noteStay();
    expect(await readerIsHere()).toBe(true);
    noteWhoIsThere('vida');
    expect(await readerIsHere()).toBe(false);
    expect(fetch).not.toHaveBeenCalled();
  });

  it('is what the server says where a proxy signs people in, and isn’t so where it can’t say, nor where the page has been left since it was asked', async () => {
    let who: () => unknown = () => eli;
    stubServer({ ...answers, '/api/v1/auth/session': { auth: 'header', signedIn: true }, '/api/v1/me': () => who() });
    noteReader('eli');
    noteAuth('header');
    expect(await readerIsHere()).toBe(true);
    who = () => new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    expect(await readerIsHere()).toBe(false);
    who = () => vida;
    expect(await readerIsHere()).toBe(false);
    noteWhoIsThere('eli');
    const asked = gate();
    who = () => asked.opened.then(() => eli);
    const here = readerIsHere();
    await settle();
    noteStayOver();
    noteStay();
    asked.open();
    expect(await here).toBe(false);
    expect(await readerIsHere()).toBe(true);
  });
});

describe('what a page has under way', () => {
  it('is waited for until the last is answered, a change that waits its turn behind another with the rest, each taken or refused', async () => {
    const before = refusals();
    const taken = vi.fn();
    const untold = onTaken(taken);
    let first: () => void = () => {};
    let second: (error: Error) => void = () => {};
    const one = counted(() => new Promise<void>((done) => (first = done)));
    // Sent as the first is answered, as a record's changes are, one at a time.
    const two = one.then(() => counted(() => new Promise<void>((_, refuse) => (second = refuse))));
    const refused = expect(two).rejects.toThrow('No.');
    let quiet = false;
    const all = everythingAnswered(5_000).then((answered) => (quiet = answered));
    first();
    await new Promise((done) => setTimeout(done, 20));
    expect(quiet).toBe(false);
    second(new Error('No.'));
    await refused;
    await all;
    untold();
    expect(quiet).toBe(true);
    expect(refusals() - before).toBe(1);
    expect(taken).toHaveBeenCalledTimes(1);
    // One the page says nothing of, as a visit for the trail, is no refusal it stays for.
    await expect(counted(() => Promise.reject(new Error('No.')), false)).rejects.toThrow('No.');
    expect(refusals() - before).toBe(1);
    // And with none on its way, for nothing.
    expect(await everythingAnswered(5_000)).toBe(true);
  });

  it('is waited for where it is several steps, which come to no more than their changes do', async () => {
    const [step, before] = [gate(), refusals()];
    const taken = vi.fn();
    const untold = onTaken(taken);
    const steps = underWay(async () => {
      await counted(() => Promise.reject(new Error('No.'))).catch(() => {});
      await step.opened;
    });
    expect(await everythingAnswered(20)).toBe(false);
    step.open();
    await steps;
    untold();
    expect(await everythingAnswered(20)).toBe(true);
    expect(refusals() - before).toBe(1);
    expect(taken).not.toHaveBeenCalled();
  });
});

describe('the way to another space', () => {
  beforeEach(() => {
    vi.spyOn(browser, 'open').mockImplementation(() => {});
  });
  afterEach(() => vi.useRealTimers());

  it('stays, for one the server never answers, after ten seconds, and asked again goes after two', async () => {
    vi.useFakeTimers();
    let answer: () => void = () => {};
    const never = counted(() => new Promise<void>((done) => (answer = done)));
    const left = leaveFor('/teams/cuba/research');
    await vi.advanceTimersByTimeAsync(9_900);
    let stayed: boolean | undefined;
    void left.then((went) => (stayed = !went));
    await vi.advanceTimersByTimeAsync(0);
    expect(stayed).toBeUndefined();
    await vi.advanceTimersByTimeAsync(200);
    expect(stayed).toBe(true);
    expect(browser.open).not.toHaveBeenCalled();
    const gone = leaveFor('/teams/cuba/research', true);
    await vi.advanceTimersByTimeAsync(1_900);
    expect(browser.open).not.toHaveBeenCalled();
    await vi.advanceTimersByTimeAsync(200);
    expect(await gone).toBe(true);
    expect(browser.open).toHaveBeenCalledExactlyOnceWith('/teams/cuba/research');
    answer();
    await never;
  });

  it('waits ten seconds in all, for what was typed in the meantime too', async () => {
    vi.useFakeTimers();
    // A field typed in again each time what it holds is sent, to a server that takes six seconds to answer.
    let sends = 0;
    const send = () => {
      sends += 1;
      void counted(() => new Promise<void>((done) => setTimeout(done, 6_000)));
    };
    const field = renderHook(() => useSentOnLeaving(send, () => false));
    let stayed: boolean | undefined;
    void leaveFor('/teams/cuba/research').then((went) => (stayed = !went));
    await vi.advanceTimersByTimeAsync(9_900);
    expect([sends, stayed]).toEqual([2, undefined]);
    await vi.advanceTimersByTimeAsync(200);
    expect(stayed).toBe(true);
    expect(browser.open).not.toHaveBeenCalled();
    field.unmount();
    await vi.advanceTimersByTimeAsync(7_000);
  });

  it('sends what is typed as it waits for a change already on its way, and waits for that too', async () => {
    const [change, words] = [gate(), gate()];
    let typed = false;
    const send = () => {
      if (typed) void counted(() => words.opened);
      typed = false;
    };
    renderHook(() => useSentOnLeaving(send, () => false));
    void counted(() => change.opened);
    const left = leaveFor('/teams/cuba/research');
    typed = true;
    change.open();
    await new Promise((done) => setTimeout(done, 30));
    expect(typed).toBe(false);
    expect(browser.open).not.toHaveBeenCalled();
    words.open();
    expect(await left).toBe(true);
  });

  it('has the tab keep what the page keeps for the session alone, until the page is back with it itself', async () => {
    stubServer(answers);
    await question();
    keptOverASwitch('frus.test', () => ({ marks: 3 }), () => {});
    expect(await leaveFor('/teams/cuba/research')).toBe(true);
    // Whose it is with it.
    expect(JSON.parse(window.sessionStorage.getItem('frus.test')!)).toEqual({ reader: eli.userId, held: { marks: 3 } });
    await page('pagehide', true);
    await page('pageshow', true);
    expect(window.sessionStorage.getItem('frus.test')).toBeNull();
  });

  it('stays while a dialog is open, asked again or not, and goes once it is closed', async () => {
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    expect(await leaveFor('/teams/cuba/research')).toBe(false);
    expect(await leaveFor('/teams/cuba/research', true)).toBe(false);
    expect(browser.open).not.toHaveBeenCalled();
    dialog.remove();
    expect(await leaveFor('/teams/cuba/research')).toBe(true);
  });

  it('waits for a change that is to follow a read in its record’s turn', async () => {
    const collectionId = 'C0110000-0000-4000-8000-000000000001';
    const read = gate();
    const path = `/api/v1/me/collections/${collectionId}`;
    const fetch = stubServer({
      ...answers,
      'POST /api/v1/me/collection-templates/T1/rename': { id: 'T1', name: 'Brief', line: '' },
      [path]: () => read.opened.then(() => ({ id: collectionId, name: 'Berlin', entries: [] })),
      [`PATCH ${path}`]: { id: collectionId, name: 'Vienna', entries: [] },
    });
    const client = new QueryClient() as EditorClient;
    client.setQueryData(meQuery.queryKey, eli);
    void renameTemplate(client, collectionId, 'T1', 'Brief');
    void updateCollection(client, collectionId, { name: 'Vienna' });
    await waitFor(() => expect(fetch.mock.calls.some(([url]) => String(url) === path)).toBe(true));
    const left = leaveFor('/teams/cuba/research');
    await new Promise((done) => setTimeout(done, 30));
    expect(browser.open).not.toHaveBeenCalled();
    read.open();
    expect(await left).toBe(true);
    expect(patches(fetch)).toHaveLength(1);
  });

  it.each([
    ['an import', '/api/v1/me/import', (client: ManagerClient) => startImport(client, new File(['{}'], 'research.json'))],
    ['a collection’s import', '/api/v1/me/collections/import', (client: ManagerClient) => importCollectionFile(client, new File(['{}'], 'Berlin.fruscollection'))],
    ['a collection’s export', `/api/v1/me/collections/${projectId}/export`, (client: ManagerClient) => exportCollection(client, projectId, 'html')],
  ])('waits for %s sent again with a new token, and stays for no refusal of the old', async (_what, path, send) => {
    const [refusal, token] = [gate(), gate()];
    const fetch = stubServer({
      '/api/v1/me': () => token.opened.then(() => ({ ...eli, csrfToken: 'token-2' })),
      [`POST ${path}`]: (_: URL, init?: RequestInit) =>
        new Headers(init?.headers).get('X-CSRF-Token') === 'token-2'
          ? { id: 'I1', state: 'queued', entries: [] }
          : refusal.opened.then(() => new ProblemAnswer(403, 'CSRF_TOKEN_INVALID', 'No longer current.')),
    });
    const client = new QueryClient() as ManagerClient;
    client.setQueryData(meQuery.queryKey, eli);
    const done = send(client);
    await waitFor(() => expect(fetch).toHaveBeenCalledTimes(1));
    const left = leaveFor('/teams/cuba/research');
    refusal.open();
    await waitFor(() => expect(fetch).toHaveBeenCalledTimes(2));
    await new Promise((later) => setTimeout(later, 30));
    expect(browser.open).not.toHaveBeenCalled();
    token.open();
    expect(await left).toBe(true);
    expect(fetch).toHaveBeenCalledTimes(3);
    await done;
  });

  it('waits for a file being made, which would go with the page', async () => {
    let made: () => void = () => {};
    const fetch = vi.fn(() => new Promise<Response>((done) => (made = () => done(new Response('a,b', { headers: { 'Content-Disposition': 'attachment; filename="Tags.csv"' } })))));
    vi.stubGlobal('fetch', fetch);
    const file = getFile('/api/v1/analytics/corpus/export', 'FRUS.csv');
    const left = leaveFor('/teams/cuba/research');
    await new Promise((done) => setTimeout(done, 30));
    expect(browser.open).not.toHaveBeenCalled();
    made();
    expect((await file).name).toBe('Tags.csv');
    expect(await left).toBe(true);
  });

  it('waits for no search of NARA’s, which changes nothing of the reader’s', async () => {
    const client = new QueryClient();
    client.setQueryData(meQuery.queryKey, eli);
    vi.stubGlobal('fetch', vi.fn(() => new Promise<Response>(() => {})));
    void searchNARA(client, { q: 'cuba' } as unknown as Parameters<typeof searchNARA>[1]);
    expect(await leaveFor('/teams/cuba/research')).toBe(true);
    expect(fetch).toHaveBeenCalledTimes(1);
  });
});
