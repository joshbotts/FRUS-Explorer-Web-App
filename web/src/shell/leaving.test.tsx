// The way out of a page, and back into one (PLAN's S39a): the browser's own ways out send what a field has yet to save, for
// it to see through without the page; and a page the browser kept whole, which Back brings again as it was, shows nothing
// until it has asked who is reading, reads itself again for the same person, and is loaded anew for anyone else.
import { act, cleanup, fireEvent, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { changesSoFar, counted, everyChangeAnswered } from '../api/changes';
import type { ProjectHome } from '../api/research';
import type { Me } from '../api/types';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { browser } from './leaving';

const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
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
/** Whether anything of the page is drawn. */
const drawn = () => getComputedStyle(document.documentElement).opacity !== '0';
const patches = (fetch: ReturnType<typeof stubServer>) => fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => init!);

beforeEach(() => {
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  document.documentElement.removeAttribute('style');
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

  it('sends nothing where nothing waits', async () => {
    const fetch = stubServer(answers);
    await question();
    const before = fetch.mock.calls.length;
    await page('pagehide');
    await settle();
    expect(fetch.mock.calls).toHaveLength(before);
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
    // Who is reading, before anything of theirs.
    expect(again.slice(0, 2)).toEqual(['/api/v1/auth/session', '/api/v1/me']);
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
      await page('pagehide', true);
      [now.session, now.who] = [session, who];
      const before = fetch.mock.calls.length;
      await page('pageshow', true);
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      await settle();
      // Not for a moment, from when it was left.
      expect(drawn()).toBe(false);
      expect(fetch.mock.calls.slice(before).filter(([url]) => /\/me\/(tags|projects)/.test(String(url)))).toEqual([]);
      vi.mocked(browser.reload).mockClear();
      cleanup();
    }
  });

  it('is loaded anew where a proxy that signs people in answers for the server, with a page of its own or the way to one', async () => {
    const itsPage = () => new Response('<!doctype html><title>Sign in</title>', { headers: { 'content-type': 'text/html' } });
    // A fetch may not follow the way to another site's page, and is only told of it where it asks not to.
    const elsewhere = (_: URL, init?: RequestInit) => {
      if (init?.redirect !== 'manual') throw new TypeError('Failed to fetch');
      return Object.defineProperty(new Response(null, { status: 204 }), 'type', { value: 'opaqueredirect' });
    };
    for (const proxy of [itsPage, elsewhere]) {
      let signedOut = false;
      stubServer({ ...answers, '/api/v1/auth/session': (url: URL, init?: RequestInit) => (signedOut ? proxy(url, init) : { auth: 'header', signedIn: true }) });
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
    for (const answer of [notReady, badGateway, unreachable]) {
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

describe('the changes a page has sent', () => {
  it('are waited for until the last is answered, one that waits its turn behind another with them, and counted as taken or refused', async () => {
    const before = changesSoFar();
    let first: () => void = () => {};
    let second: (error: Error) => void = () => {};
    const one = counted(() => new Promise<void>((done) => (first = done)));
    // Sent as the first is answered, as a record's changes are, one at a time.
    const two = one.then(() => counted(() => new Promise<void>((_, refuse) => (second = refuse))));
    const refused = expect(two).rejects.toThrow('No.');
    let quiet = false;
    const all = everyChangeAnswered().then(() => (quiet = true));
    first();
    await new Promise((done) => setTimeout(done, 20));
    expect(quiet).toBe(false);
    second(new Error('No.'));
    await refused;
    await all;
    const now = changesSoFar();
    expect([now.taken - before.taken, now.refused - before.refused]).toEqual([1, 1]);
    // And with none on its way, for nothing.
    await everyChangeAnswered();
  });
});
