// The way out of a page, and back into one (PLAN's S39a): the browser's own ways out send what a field has yet to save, for
// it to see through without the page; the way to another space waits for what is under way, but not for ever, and stays for
// what isn't saved, and while a dialog is open; and a page the browser kept whole, which Back brings again as it was, shows
// nothing until it has asked who is reading, but not for ever either, reads itself again for the same person, and is loaded
// anew for anyone else.
import { QueryClient } from '@tanstack/react-query';
import { act, cleanup, fireEvent, renderHook, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { sessionQuery, signedIn, signedOut } from '../api/auth';
import { counted, everythingAnswered, onTaken, refusals, underWay } from '../api/changes';
import { getFile } from '../api/client';
import { exportCollection, importCollectionFile, renameTemplate, updateCollection } from '../api/collections';
import { searchNARA } from '../api/nara';
import type { ProjectHome } from '../api/research';
import type { EditorClient, ManagerClient } from '../api/roles';
import type { Me } from '../api/types';
import { meQuery, startImport } from '../api/userData';
import { copy } from '../copy';
import { gate } from '../test/held';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { browser, leaveFor, useSentOnLeaving } from './leaving';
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
  cleanup();
  vi.unstubAllGlobals();
  document.documentElement.classList.remove('undrawn');
  window.sessionStorage.clear();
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
      expect(window.sessionStorage).toHaveLength(0);
      expect(fetch.mock.calls.slice(before).filter(([url]) => /\/me\/(tags|projects)/.test(String(url)))).toEqual([]);
      vi.mocked(browser.reload).mockClear();
      cleanup();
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
        '/api/v1/me': (url: URL, init?: RequestInit) => (signedOut ? proxy(url, init) : eli),
      });
      await question();
      await page('pagehide', true);
      signedOut = true;
      await page('pageshow', true);
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      expect(drawn()).toBe(false);
      vi.mocked(browser.reload).mockClear();
      cleanup();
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
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    try {
      await page('pageshow', true);
      await act(() => vi.advanceTimersByTimeAsync(4_900));
      expect(drawn()).toBe(false);
      await act(() => vi.advanceTimersByTimeAsync(200));
      expect(field.isConnected && drawn()).toBe(true);
    } finally {
      vi.useRealTimers();
    }
    expect(browser.reload).not.toHaveBeenCalled();
    expect(fetch.mock.calls.slice(before).map(([url]) => String(url))).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    await act(async () => asked.open());
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
    expect(drawn()).toBe(false);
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
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    try {
      await page('pageshow', true);
      await act(() => vi.advanceTimersByTimeAsync(100));
      expect(field.isConnected && drawn()).toBe(true);
      const before = asked();
      await act(() => vi.advanceTimersByTimeAsync(4_800));
      expect(asked()).toBe(before);
      // Someone else has signed in since, and the server is back.
      session = () => answers['/api/v1/auth/session'];
      who = { ...eli, userId: 'vida', displayName: 'Vida' };
      await act(() => vi.advanceTimersByTimeAsync(300));
      expect(browser.reload).toHaveBeenCalledTimes(1);
      expect(drawn()).toBe(false);
    } finally {
      vi.useRealTimers();
    }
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
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    try {
      await page('pageshow', true);
      await act(() => vi.advanceTimersByTimeAsync(11_000));
    } finally {
      vi.useRealTimers();
    }
    expect(field.isConnected && drawn()).toBe(true);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(window.sessionStorage.getItem('frus.citationLookup')).toBe('{}');
    expect(fetch.mock.calls.slice(before).map(([url]) => String(url))).toEqual(['/api/v1/auth/session']);
  });

  it.each([
    ['someone has signed in on it', (client: QueryClient) => signedIn(client, vida), vida],
    ['they have signed out on it', signedOut, undefined],
  ])('goes by nothing said of its last reader once %s', async (_what, sign, left) => {
    const asked = gate();
    let who: () => unknown = () => eli;
    stubServer({ ...answers, '/api/v1/me': () => who() });
    const { client } = renderAt(`/projects/${projectId}`, { askSession: true });
    await screen.findByRole('textbox', { name: 'Research question' });
    await settle();
    await page('pagehide', true);
    who = () => asked.opened.then(() => eli);
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    try {
      await page('pageshow', true);
      await act(() => vi.advanceTimersByTimeAsync(5_100));
    } finally {
      vi.useRealTimers();
    }
    expect(drawn()).toBe(true);
    who = () => left ?? new ProblemAnswer(403, 'NOT_SIGNED_IN', 'Sign in first.');
    act(() => sign(client));
    await settle();
    await act(async () => asked.open());
    await settle();
    expect(client.getQueryData(meQuery.queryKey)).toEqual(left);
    expect(client.getQueryData(sessionQuery.queryKey)?.signedIn).toBe(left !== undefined);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(drawn()).toBe(true);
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
    await page('pageshow', true);
    await settle();
    expect(fetch.mock.calls).toHaveLength(before);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(field.isConnected && drawn()).toBe(true);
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
