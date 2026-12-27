// A page kept to its reader at a browser that people share (S39a's follow-up), with an account or through a proxy that signs
// them in. Someone signs in, in another tab, while another's page is open: the page shows nothing of theirs and saves nothing as
// theirs, keeps what was written on it, says so, and has the browser load it anew, itself for any other page and at a press for
// this one. A page left open as its reader signs out in another tab gives way to the sign-in page, and one that no one was known to
// be reading, to whoever is there since. What the tab kept for its next page, as Citation Lookup's form, is shown to its reader
// alone, once the server has said who is reading. A server with no sign-in has one reader, and none of this.
import type { RouterHistory } from '@tanstack/react-router';
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { ProjectHome } from '../api/research';
import type { EditorClient } from '../api/roles';
import { createTag, importStatusQuery } from '../api/userData';
import { copy } from '../copy';
import { hearing, said } from '../test/access';
import { ownClock, passes, theirClock } from '../test/clock';
import { gate } from '../test/held';
import { preferences } from '../test/research';
import { signedIn, signIn as signIntoTheServer } from '../api/auth';
import { counted } from '../api/changes';
import type { ApiError } from '../api/client';
import { type Answer, ProblemAnswer, ready, renderAt, signedInWithoutAccounts, stubServer } from '../test/renderRoute';
import { eli, handedOver, nextPage, pageGone, readerNamed, sharedBrowser, startedAnew, vida } from '../test/sharedBrowser';
import { browser, stillTheReader } from './leaving';

const words = copy.whosePage;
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
const tags = (...names: string[]) => ({ total: names.length, items: names.map((name) => ({ id: `${name.toUpperCase()}`, name })) });
const answers: Record<string, Answer> = {
  '/api/v1/me/tags': tags('Missiles'),
  '/api/v1/me/projects': { total: 1, items: [project] },
  '/api/v1/me/preferences': preferences,
  [`/api/v1/me/projects/${projectId}/home`]: home,
  [`PATCH /api/v1/me/projects/${projectId}`]: (_: URL, init?: RequestInit) => ({ ...project, ...(JSON.parse(String(init!.body)) as object) }),
  'POST /api/v1/citation-lookup/fields': { subseries: '', volumeNumber: '', partNumber: '', documentNumber: '', pageNumber: '', canLookUp: false },
};
const ways = [
  ['with an account', { auth: 'local' }],
  ['through a proxy', { auth: 'header' }],
] as const;

const { sessionStorage: tab } = window;
const settle = (time = 50) => passes(time);
/** The reader comes back to the window from another, or to the tab. */
const comesBack = async (to: 'window' | 'tab' = 'window') => {
  act(() => void (to === 'window' ? window.dispatchEvent(new Event('focus')) : document.dispatchEvent(new Event('visibilitychange', { bubbles: true }))));
  await settle(120);
};
/** The tab gives way to another, wherever on the page the focus was. */
const hides = async () => {
  const seen = vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('hidden');
  act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
  await settle();
  seen.mockRestore();
};
/** The reader goes to another window, or into a frame of the page's own, which has the focus in the page still. */
const goes = async (to: 'another window' | 'a frame of its own' = 'another window') => {
  const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(to === 'a frame of its own');
  act(() => void window.dispatchEvent(new Event('blur')));
  await settle();
  focused.mockRestore();
};
const signIn = async (name: string) => {
  fireEvent.change(await screen.findByLabelText(copy.signIn.name), { target: { value: name } });
  fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
  fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
};
const undrawn = () => document.documentElement.classList.contains('undrawn');
const notice = () => screen.queryByText(words.changed('Eli'))?.closest<HTMLElement>('[role="alert"]') ?? null;
const main = () => screen.getByRole('main');
/** What was asked of the API since `before`, how far the server is with its index being anyone's to ask. */
const askedSince = (fetch: ReturnType<typeof stubServer>, before: number) => fetch.mock.calls.slice(before).filter(([url]) => String(url).startsWith('/api/'));

beforeEach(() => {
  tab.clear();
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
  ownClock();
});

afterEach(() => {
  pageGone();
  theirClock();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

describe.each(ways)('a page left open while someone else signs in %s', (_how, how) => {
  it.each(['window', 'tab'] as const)('says so as its reader comes back to the %s, and keeps what is written on it, saving nothing as theirs', async (to) => {
    const { at, fetch } = sharedBrowser(answers, how);
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = (await screen.findByRole('textbox', { name: 'Research question' })) as HTMLTextAreaElement;
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    await settle();
    at.who = vida;
    const before = fetch.mock.calls.length;
    await comesBack(to);
    expect(notice()!.textContent).toContain(words.changedBody);
    expect(screen.queryByText(copy.app.signedInAs('Eli'))).toBeNull();
    // Of whoever is there now it asks who they are, and nothing else.
    expect(askedSince(fetch, before).filter(([, init]) => readerNamed(init) === null).map(([url]) => String(url))).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    expect(document.body.textContent).not.toContain('Vida');

    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    fireEvent.blur(field);
    expect(await within(main()).findByText(`${words.refused} ${words.keptTyped}`)).toBeTruthy();
    expect(field.isConnected && field.value).toBe('Who proposed it, and when?');
    const changes = fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH');
    expect(changes.map(([, init]) => readerNamed(init))).toEqual(['eli']);
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('says so at the first change it is refused, if no one has left the window', async () => {
    const { at } = sharedBrowser(answers, how);
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    await settle();
    at.who = vida;
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    fireEvent.blur(field);
    await waitFor(() => expect(notice()).not.toBeNull());
  });

  it('shows what it had read, and never theirs, where a list is read again', async () => {
    const { at, fetch } = sharedBrowser({ ...answers, '/api/v1/me/tags': () => (at.who === vida ? tags('Vida’s own') : tags('Missiles')) }, how);
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    at.who = vida;
    const before = fetch.mock.calls.length;
    await act(() => client.invalidateQueries({ queryKey: ['tags'] }));
    await settle();
    // And, the refusal not saying who, whether it is its reader come back.
    expect(askedSince(fetch, before).map(([url, init]) => [String(url), readerNamed(init)])).toEqual([['/api/v1/me/tags', 'eli'], ['/api/v1/auth/session', null], ['/api/v1/me', null]]);
    expect(notice()).not.toBeNull();
    expect(screen.getByRole('button', { name: /^Missiles/ })).toBeTruthy();
    expect(screen.queryByText(/own/)).toBeNull();
    expect(within(main()).queryByText(words.refused)).toBeNull();
  });

  it('says that a job of its reader’s can be followed no more, where a list stays as it was read', async () => {
    const { at } = sharedBrowser({ ...answers, '/api/v1/me/import/J1': { id: 'J1', state: 'running' } }, how);
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    const follow = () => client.fetchQuery(importStatusQuery('J1')).then(() => 'followed', (error: ApiError) => error.code);
    expect(await act(follow)).toBe('followed');
    at.who = vida;
    expect(await act(follow)).toBe('READER_CHANGED');
    await act(() => client.refetchQueries({ queryKey: ['tags'] }));
    const states = ['import', 'tags'].map((key) => client.getQueryCache().find({ queryKey: [key], exact: false })?.state.status);
    expect(states).toEqual(['error', 'success']);
  });

  it('is loaded anew at a press, with nothing in the tab', async () => {
    const { at } = sharedBrowser(answers, how);
    renderAt(`/projects/${projectId}`, { askSession: true });
    await screen.findByRole('textbox', { name: 'Research question' });
    await settle();
    tab.setItem('frus.citationLookup', '{"mode":"paste","text":"FRUS"}');
    at.who = vida;
    await comesBack();
    fireEvent.click(within(notice()!).getByRole('button', { name: words.reload }));
    expect(browser.reload).toHaveBeenCalledTimes(1);
    expect(undrawn()).toBe(true);
    handedOver();
  });

  it('goes on for its reader once they are the one signed in', async () => {
    let notes = 1;
    const { at, fetch } = sharedBrowser({ ...answers, [`/api/v1/me/projects/${projectId}/home`]: () => ({ ...home, counts: { ...home.counts, notes } }) }, how);
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    await settle();
    at.who = vida;
    await comesBack();
    expect(notice()).not.toBeNull();
    at.who = { ...eli, csrfToken: 'token-of-now' };
    notes = 41;
    await comesBack();
    expect(notice()).toBeNull();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(await screen.findByText('41')).toBeTruthy();
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    fireEvent.blur(field);
    await waitFor(() => expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => new Headers(init!.headers).get('X-CSRF-Token'))).toEqual(['token-of-eli', 'token-of-now']));
    await settle();
    expect(screen.queryByText(words.refused, { exact: false })).toBeNull();
  });

  it.runIf(how.auth === 'header')('says so still once the other has signed out too, until its reader is back', async () => {
    const { at } = sharedBrowser(answers, how);
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    for (const [who, says] of [[vida, true], [null, true], [eli, false]] as const) {
      at.who = who;
      await comesBack();
      expect([who?.userId, notice() !== null]).toEqual([who?.userId, says]);
    }
  });

  it('gives the keyboard the screen’s heading as the line goes from under it, and leaves it where it is anywhere else', async () => {
    const { at } = sharedBrowser(answers, how);
    renderAt('/settings/tags', { askSession: true });
    const tag = await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    for (const where of ['on its button', 'in the list'] as const) {
      at.who = vida;
      await comesBack();
      const place = where === 'in the list' ? tag : within(notice()!).getByRole('button', { name: words.reload });
      place.focus();
      at.who = eli;
      await comesBack();
      expect(notice()).toBeNull();
      // For as many frames as an answer may still give the focus on in.
      await settle(100);
      expect(document.activeElement).toBe(where === 'in the list' ? tag : screen.getByRole('heading', { level: 1 }));
    }
  });

  it.runIf(how.auth === 'local')('goes on for its reader once the other has signed out and they sign in on it again', async () => {
    const { at } = sharedBrowser(answers, how);
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    at.who = vida;
    await comesBack();
    expect(notice()).not.toBeNull();
    at.who = null;
    await act(() => client.invalidateQueries({ queryKey: ['tags'] }));
    await signIn('eli');
    expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
    expect(notice()).toBeNull();
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it.each<[string, (history: RouterHistory) => void, boolean]>([
    ['another screen', (history) => history.push('/settings/tags'), true],
    ['the same screen under other words', (history) => history.push(`/projects/${projectId}?q=1`), true],
    ['the last one, by Back', (history) => history.back(), false],
    ['the next one, by Forward', (history) => history.forward(), false],
    ['another in its place, as Next goes to the next document', (history) => history.replace('/settings/tags'), true],
  ])('has the browser load any address they go to, showing nothing of its reader’s there: %s', async (_what, go, chosen) => {
    const { at } = sharedBrowser(answers, how);
    const { router } = renderAt('/settings/tags', { askSession: true });
    // Read before, as Tags' list is by the pickers.
    await screen.findByRole('button', { name: /^Missiles/ });
    for (const to of [`/projects/${projectId}`, '/settings/tags']) {
      act(() => router.history.push(to));
      await settle();
    }
    act(() => router.history.back());
    await screen.findByRole('textbox', { name: 'Research question' });
    expect(browser.reload).not.toHaveBeenCalled();
    tab.setItem('frus.citationLookup', '{}');
    at.who = vida;
    await comesBack();
    // The page that is loaded is the one they go to, whose address is written first.
    const written = vi.spyOn(router.history, 'flush');
    act(() => go(router.history));
    expect(browser.reload).toHaveBeenCalledTimes(1);
    expect(written.mock.invocationCallOrder[0]).toBeLessThan(vi.mocked(browser.reload).mock.invocationCallOrder[0]!);
    expect(undrawn()).toBe(true);
    handedOver(...(chosen ? [router.history.location.state.__TSR_key] : []));
  });

  it('stays where the app puts the same screen’s next address in the place of the last by itself, with what is written on it', async () => {
    const { at } = sharedBrowser(answers, how);
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await settle();
    at.who = vida;
    await comesBack();
    act(() => router.history.replace(`/projects/${projectId}?q=1`));
    await settle();
    expect(browser.reload).not.toHaveBeenCalled();
    expect(screen.getByRole('textbox', { name: 'Research question' })).toBe(field);
    expect((field as HTMLTextAreaElement).value).toBe('Who proposed it, and when?');
    expect(notice()).not.toBeNull();
  });

  it('stays where a way back is held on it, as a half-written note holds one, with a question of its own', async () => {
    const { at } = sharedBrowser(answers, how);
    window.history.replaceState(null, '', '/settings/tags');
    try {
      const { router } = renderAt(null, { askSession: true });
      await screen.findByRole('button', { name: /^Missiles/ });
      act(() => router.history.push(`/projects/${projectId}`));
      await screen.findByRole('textbox', { name: 'Research question' });
      const held = vi.fn(() => true);
      const release = router.history.block({ blockerFn: held });
      at.who = vida;
      await comesBack();
      act(() => router.history.back());
      await waitFor(() => expect(held).toHaveBeenCalledTimes(1));
      await settle(150);
      expect(window.location.pathname).toBe(`/projects/${projectId}`);
      expect(browser.reload).not.toHaveBeenCalled();
      expect(notice()).not.toBeNull();
      release();
      act(() => router.history.back());
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
    } finally {
      pageGone();
      window.history.replaceState(null, '', '/');
    }
  });

  it('takes no typing in the field the keyboard is in, nor in any it goes to, until its reader is back, and what is there can be read', async () => {
    const { at } = sharedBrowser({ ...answers, '/api/v1/me/projects': { total: 0, items: [] } }, how);
    renderAt('/lookup', { askSession: true });
    const paste = await screen.findByRole<HTMLTextAreaElement>('textbox', { name: copy.lookup.pasteHeader });
    await settle();
    const user = userEvent.setup({ advanceTimers: (time) => vi.advanceTimersByTime(time) });
    // The form keeps what a test before this one left in it.
    for (const field of screen.getAllByRole('textbox')) await user.clear(field);
    await user.type(paste, 'FRUS, 1961');
    // One that takes none by itself, as a citation to be copied doesn't, takes none after either.
    const fixed = main().appendChild(document.createElement('input'));
    Object.assign(fixed, { readOnly: true, value: 'FRUS' });
    at.who = vida;
    await comesBack();
    expect(document.activeElement).toBe(paste);
    await user.keyboard('–1963, by Vida');
    expect(paste.value).toBe('FRUS, 1961');
    await user.type(fixed, 'hers');
    const fields = screen.getAllByRole<HTMLInputElement | HTMLTextAreaElement>('textbox').filter((each) => each !== paste && each !== fixed);
    expect(fields.length).toBeGreaterThan(1);
    for (const field of fields) {
      await user.type(field, 'hers');
      expect([document.activeElement === field, field.value]).toEqual([true, '']);
    }
    at.who = eli;
    await comesBack();
    await user.type(paste, '–1963');
    await user.type(fields[0]!, '6');
    await user.type(fixed, '6');
    expect([paste.value, fields[0]!.value, fixed.value]).toEqual(['FRUS, 1961–1963', '6', 'FRUS']);
    fixed.remove();
  });

  it('sends none of what was refused on it by itself once its reader is back, since it may be the other’s, until they type there again', async () => {
    const { at, fetch } = sharedBrowser(answers, how);
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    await settle();
    const sent = () => fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => (JSON.parse(String(init!.body)) as { researchQuestion: string }).researchQuestion);
    // Hers, before the page has been told that she is there.
    at.who = vida;
    fireEvent.change(field, { target: { value: 'Vida’s own question' } });
    fireEvent.blur(field);
    expect(await within(main()).findByText(`${words.refused} ${words.keptTyped}`)).toBeTruthy();
    expect(sent()).toEqual(['Vida’s own question']);
    at.who = eli;
    await comesBack();
    expect(notice()).toBeNull();
    act(() => field.focus());
    fireEvent.blur(field);
    await settle();
    expect(sent()).toHaveLength(1);
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    fireEvent.blur(field);
    await waitFor(() => expect(sent().slice(1)).toEqual(['Who proposed it, and when?']));
    // Nor as the page is left.
    at.who = vida;
    fireEvent.change(field, { target: { value: 'Vida’s second' } });
    fireEvent.blur(field);
    await waitFor(() => expect(sent()).toHaveLength(3));
    await settle();
    at.who = eli;
    await comesBack();
    act(() => router.history.push('/settings/tags'));
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    expect(sent()).toHaveLength(3);
  });

  it('says so in a dialog that is open, whose reader hears nothing of the page', async () => {
    const { at } = sharedBrowser(answers, how);
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.appendChild(document.createElement('p')).className = 'announcer';
    dialog.setAttribute('open', '');
    try {
      at.who = vida;
      await comesBack();
      await waitFor(() => expect(said()).toBe(`${words.changed('Eli')} ${words.changedBody}`));
    } finally {
      dialog.remove();
    }
  });

  it('says so again as the page is come back to, where the line came while no one was at it, and once', async () => {
    const heard = hearing();
    const { at } = sharedBrowser(answers, how);
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    const other = new BroadcastChannel('frus.reader');
    const away = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
    try {
      act(() => void window.dispatchEvent(new Event('blur')));
      await settle();
      at.who = vida;
      other.postMessage('vida');
      await waitFor(() => expect(notice()).not.toBeNull());
      await settle();
      expect(heard).toEqual([]);
      away.mockReturnValue(true);
      await comesBack();
      expect(heard).toEqual([`${words.changed('Eli')} ${words.changedBody}`]);
      await goes();
      await comesBack();
      expect(heard).toHaveLength(1);
    } finally {
      other.close();
    }
  });

  it('isn’t under that line for a refusal of what was sent while the other was there, which comes once its reader is back', async () => {
    const late = gate();
    const { at, fetch } = sharedBrowser(answers, how);
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    const answer = globalThis.fetch;
    vi.stubGlobal('fetch', (input: string, init?: RequestInit) => {
      const reply = answer(input, init);
      return input === '/api/v1/me/tags' ? late.opened.then(() => reply) : reply;
    });
    at.who = vida;
    void client.refetchQueries({ queryKey: ['tags'] });
    await settle();
    vi.stubGlobal('fetch', answer);
    await comesBack();
    expect(notice()).not.toBeNull();
    at.who = eli;
    await comesBack();
    expect(notice()).toBeNull();
    const before = fetch.mock.calls.length;
    await act(async () => late.open());
    await settle(200);
    // Which doesn't say who, so it has asked.
    expect(askedSince(fetch, before).slice(0, 2).map(([url]) => String(url))).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    expect(notice()).toBeNull();
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('asks who is there as its reader comes back, nothing more while it is them, and nothing as they go', async () => {
    const { fetch } = sharedBrowser(answers, how);
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    let before = fetch.mock.calls.length;
    await comesBack();
    expect(askedSince(fetch, before).map(([url]) => String(url))).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    before = fetch.mock.calls.length;
    vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('hidden');
    await comesBack('tab');
    expect(askedSince(fetch, before)).toEqual([]);
  });

  it('goes by what it was told last', async () => {
    const [first, second] = [gate(), gate()];
    const { at } = sharedBrowser(answers, how);
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    // Asked while Vida is signed in, and told so once Eli is again and it has asked again.
    const me = [first.opened.then(() => ({ ...vida, auth: how.auth })), second.opened.then(() => ({ ...eli, auth: how.auth }))];
    const answer = globalThis.fetch;
    vi.stubGlobal('fetch', (input: string, init?: RequestInit) => (input === '/api/v1/me' ? me.shift()!.then((who) => Response.json(who)) : answer(input, init)));
    expect(at.who).toBe(eli);
    await comesBack();
    await comesBack();
    await act(async () => second.open());
    await act(async () => first.open());
    await settle();
    expect(notice()).toBeNull();
  });

  it('has what was to be asked for again while its tab was hidden go on once its reader is back', async () => {
    const { at } = sharedBrowser(answers, how);
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    const seen = vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('hidden');
    let [asked, answered] = [0, false];
    const queryFn = () => {
      asked += 1;
      if (asked === 1) throw new Error('No.');
      return 'It is there.';
    };
    void client.fetchQuery({ queryKey: ['something'], queryFn, retry: 1, retryDelay: 1 }).then(() => (answered = true));
    await settle();
    seen.mockRestore();
    at.who = vida;
    await comesBack('tab');
    expect([asked, answered]).toEqual([1, false]);
    at.who = eli;
    await comesBack('tab');
    expect([asked, answered]).toEqual([2, true]);
  });

  it('is as it was where the server can’t say who is there', async () => {
    let failing = false;
    sharedBrowser({ ...answers, '/api/v1/auth/session': () => (failing ? new ProblemAnswer(503, 'NOT_READY', 'Starting.') : { auth: how.auth, signedIn: true }) }, how);
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    failing = true;
    await comesBack();
    expect(notice()).toBeNull();
    expect(screen.getByRole('button', { name: /^Missiles/ })).toBeTruthy();
  });
});

describe.each([...ways, ['through a proxy that passes on nothing of whose page it is', { auth: 'header', unheard: true }]] as const)(
  'a list that is out of date as the tab is shown again, where people sign in %s',
  (_how, how) => {
    it('is read again once its reader is known to be there, and never for anyone else', async () => {
      const { at, fetch } = sharedBrowser({ ...answers, '/api/v1/me/tags': () => (at.who === vida ? tags('Vida’s own') : tags('Missiles')) }, how);
      const { client } = renderAt('/settings/tags', { askSession: true });
      await screen.findByRole('button', { name: /^Missiles/ });
      await settle();
      await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
      const asked = async (to: 'window' | 'tab') => {
        const before = fetch.mock.calls.length;
        await comesBack(to);
        await settle();
        return askedSince(fetch, before).map(([url]) => String(url));
      };
      at.who = vida;
      expect(await asked('tab')).toEqual(['/api/v1/auth/session', '/api/v1/me']);
      expect(notice()).not.toBeNull();
      expect(screen.getByRole('button', { name: /^Missiles/ })).toBeTruthy();
      expect(screen.queryByText(/own/)).toBeNull();
      at.who = eli;
      expect((await asked('tab')).slice(0, 2)).toEqual(['/api/v1/auth/session', '/api/v1/me']);
      expect(notice()).toBeNull();

      await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
      // Its window alone come back to, a tab still shown reads nothing again, as before.
      expect(await asked('window')).toEqual(['/api/v1/auth/session', '/api/v1/me']);
      expect(await asked('tab')).toEqual(['/api/v1/auth/session', '/api/v1/me', '/api/v1/me/tags']);
    });
  },
);

describe('a list that is out of date, behind a proxy that passes on nothing of whose page asks for it, so that the server refuses no one', () => {
  /** Eli's tags, to be read again as the tab is shown again, how often they have been, and what the server says of who is there. */
  async function outOfDate() {
    const says: { session: () => Answer; who: () => Answer } = { session: () => ({ auth: 'header', signedIn: true }), who: () => ({ ...at.who, auth: 'header' }) };
    const { at, fetch } = sharedBrowser(
      {
        ...answers,
        '/api/v1/auth/session': () => says.session(),
        '/api/v1/me': () => says.who(),
        '/api/v1/me/tags': () => (at.who === vida ? tags('Vida’s own') : tags('Missiles')),
      },
      { auth: 'header', unheard: true },
    );
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
    const before = fetch.mock.calls.length;
    const asked = (path: string) => fetch.mock.calls.slice(before).filter(([url]) => String(url) === path).length;
    return { at, says, reads: () => asked('/api/v1/me/tags'), questions: () => asked('/api/v1/auth/session') };
  }

  it.each([
    ['its reader', eli, 1],
    ['anyone else', vida, 0],
  ])('waits until the server can say who is there, which it is asked until it can, and is read again for %s or not', async (_who, who, times) => {
    const { at, says, reads, questions } = await outOfDate();
    const working = says.session;
    says.session = () => new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    at.who = who;
    act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    await settle(10_000);
    expect([questions(), reads()]).toEqual([2, 0]);
    says.session = working;
    await settle(5_200);
    expect([questions(), reads()]).toEqual([3, times]);
    expect(notice() === null).toBe(who === eli);
    // And no more once the page has gone.
    const asked = gate();
    says.session = () => asked.opened.then(() => new ProblemAnswer(503, 'NOT_READY', 'Starting.'));
    act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    await settle(200);
    pageGone();
    asked.open();
    await vi.advanceTimersByTimeAsync(11_000);
    expect(questions()).toBe(4);
  });

  it('isn’t read again if its reader has left the window again before the server says that they are there, until they are back', async () => {
    const { at, says, reads } = await outOfDate();
    const [asked, who] = [gate(), says.who];
    says.who = () => asked.opened.then(() => ({ ...eli, auth: 'header' }));
    await comesBack('tab');
    says.who = who;
    await goes();
    at.who = vida;
    await act(async () => asked.open());
    await settle();
    expect(reads()).toBe(0);
    at.who = eli;
    await comesBack('window');
    expect(reads()).toBe(1);
  });

  it('asks nothing of whoever is there by then, if its reader leaves the window as soon as they come back to it', async () => {
    const { at, reads, questions } = await outOfDate();
    act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
    act(() => void window.dispatchEvent(new Event('blur')));
    await settle(150);
    focused.mockRestore();
    at.who = vida;
    await settle(150);
    expect([questions(), reads()]).toEqual([0, 0]);
  });

  it.each(['before the page was left', 'while it was left, as the network came back'])('goes by nothing that was asked %s, however soon it is said once it is come back to', async (when) => {
    const { at, says, reads } = await outOfDate();
    const [asked, who] = [gate(), says.who];
    if (when.startsWith('while')) await goes();
    says.who = () => asked.opened.then(() => ({ ...eli, auth: 'header' }));
    if (when.startsWith('while')) {
      act(() => void window.dispatchEvent(new Event('online')));
      await settle();
    } else await comesBack('tab');
    says.who = who;
    if (when.startsWith('before')) await goes();
    at.who = vida;
    act(() => void window.dispatchEvent(new Event('focus')));
    await act(async () => asked.open());
    await settle(150);
    expect(reads()).toBe(0);
    expect(notice()).not.toBeNull();
  });
});

// Behind a proxy that passes on nothing of whose page a request is from, so that the server refuses none.
it.each([
  ['the first is answered first', vida, vida, true],
  ['the first is answered last', vida, vida, false],
  ['the first is answered last, with who was there before', eli, vida, false],
  ['the first alone is answered', vida, null, true],
  ['the first alone is answered, and last', vida, null, false],
])('reads nothing again for anyone else, though the page asks twice at once who is there: %s', async (_how, first, second, inOrder) => {
  const gates = [gate(), gate()];
  const waiting: { opened: Promise<void> }[] = [];
  const { at } = sharedBrowser(
    {
      ...answers,
      '/api/v1/me': () => {
        const answer = second === null && waiting.length === 1 ? new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.') : { ...at.who, auth: 'header' };
        const held = waiting.shift();
        return held ? held.opened.then(() => answer) : answer;
      },
      '/api/v1/me/tags': () => (at.who === vida ? tags('Vida’s own') : tags('Missiles')),
    },
    { auth: 'header', unheard: true },
  );
  const { client } = renderAt('/settings/tags', { askSession: true });
  await screen.findByRole('button', { name: /^Missiles/ });
  await settle();
  await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
  waiting.push(...gates);
  at.who = first;
  await comesBack('tab');
  at.who = vida;
  // As for a file of its reader's own.
  const still = stillTheReader();
  await settle();
  expect(waiting).toEqual([]);
  for (const each of inOrder ? gates : gates.reverse()) {
    await act(async () => each.open());
    await settle();
    expect(screen.queryByText(/own/)).toBeNull();
  }
  // Nothing had been said of anyone else when a server that couldn't say was asked last.
  expect(await still).toBe(second === null && !inOrder);
  await settle();
  expect(notice()).not.toBeNull();
  expect(screen.queryByText(/own/)).toBeNull();
});

describe('a page left open as its reader signs out in another tab', () => {
  /** Eli's tags, come back to once he has signed out in another tab. */
  async function signedOutElsewhere(how: { auth: 'local' | 'header' } = { auth: 'local' }) {
    const server = sharedBrowser(answers, how);
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
    server.at.who = null;
    return { ...server, client };
  }
  const signInPage = () => screen.queryByRole('heading', { level: 1, name: copy.signIn.title });

  it('gives way to the sign-in page as it is come back to, and goes on for its reader, who may have signed in in the other tab', async () => {
    const { at, fetch } = await signedOutElsewhere();
    const before = fetch.mock.calls.length;
    await comesBack('tab');
    expect(document.activeElement).toBe(signInPage());
    expect(screen.queryByRole('button', { name: /^Missiles/ })).toBeNull();
    expect(screen.queryByText(copy.app.signedInAs('Eli'))).toBeNull();
    expect(askedSince(fetch, before).map(([url]) => String(url))).toEqual(['/api/v1/auth/session']);
    at.who = eli;
    await comesBack();
    expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('is loaded anew for anyone else who has signed in there, whether they come back to it or sign in on it', async () => {
    for (const where of ['there', 'here']) {
      const { at } = await signedOutElsewhere();
      await comesBack();
      expect(signInPage()).not.toBeNull();
      if (where === 'there') {
        at.who = vida;
        await comesBack();
      } else await signIn('vida');
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      expect(undrawn()).toBe(true);
      expect(document.body.textContent).not.toMatch(/Missiles|Vida|Eli/);
      vi.mocked(browser.reload).mockClear();
      pageGone();
    }
  });

  it('is its reader’s again once they sign in in the other tab, where they had signed out on this one with a file still on its way', async () => {
    const { at } = sharedBrowser(answers);
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    const file = gate();
    const sent = counted(() => file.opened);
    fireEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
    await settle(10_100);
    expect([at.who, signInPage() !== null]).toEqual([null, true]);
    at.who = eli;
    const other = new BroadcastChannel('frus.reader');
    other.postMessage('eli');
    expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
    other.close();
    await act(async () => {
      file.open();
      await sent;
    });
  });

  it('gives way to it too where the server couldn’t say at first whether people sign in', async () => {
    let session: () => Answer = () => new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    const { at } = sharedBrowser({ ...answers, '/api/v1/auth/session': () => session() });
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    at.who = null;
    session = () => ({ auth: 'local', signedIn: false });
    await comesBack();
    expect(signInPage()).not.toBeNull();
  });

  it('stays for what its reader was in the middle of, in a dialog, reading nothing again, and gives way to it once that is closed', async () => {
    const { fetch } = await signedOutElsewhere();
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    try {
      const before = fetch.mock.calls.length;
      await comesBack('tab');
      expect(signInPage()).toBeNull();
      expect(screen.getByRole('button', { name: /^Missiles/ })).toBeTruthy();
      expect(askedSince(fetch, before).map(([url]) => String(url))).toEqual(['/api/v1/auth/session']);
    } finally {
      dialog.remove();
    }
    await waitFor(() => expect(signInPage()).not.toBeNull());
    expect(screen.queryByRole('button', { name: /^Missiles/ })).toBeNull();
  });

  it('gives way to it once that is closed, too, where the page has found out by what it was refused', async () => {
    const { fetch, client } = await signedOutElsewhere();
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    await act(() => client.invalidateQueries({ queryKey: ['tags'] }));
    await settle(400);
    const asked = (path: string) => fetch.mock.calls.filter(([url]) => String(url) === path).length;
    expect(asked('/api/v1/me/tags')).toBe(2);
    expect(signInPage()).toBeNull();
    const before = asked('/api/v1/auth/session');
    dialog.remove();
    await waitFor(() => expect(signInPage()).not.toBeNull());
    // Which it has asked but once.
    await settle(1_000);
    expect(asked('/api/v1/auth/session')).toBe(before + 1);
  });

  it('is as it was once that is closed, not for a moment otherwise, where its reader is known to have signed in again by then', async () => {
    const { at, fetch } = await signedOutElsewhere();
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    const shown = screen.getByRole('button', { name: /^Missiles/ });
    await comesBack('tab');
    at.who = eli;
    await comesBack();
    // Nor is it asked again, which would have it show no one signed in until the server has answered.
    const before = fetch.mock.calls.length;
    vi.stubGlobal('fetch', vi.fn(() => new Promise(() => {})));
    dialog.remove();
    await settle(600);
    expect(signInPage()).toBeNull();
    expect(shown.isConnected).toBe(true);
    expect([fetch.mock.calls.length, vi.mocked(window.fetch).mock.calls]).toEqual([before, []]);
  });

  it('stays as it is once that is closed, where its reader has signed in again in the other tab meanwhile, and asks no more', async () => {
    const { at, fetch } = await signedOutElsewhere();
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    await comesBack('tab');
    at.who = eli;
    dialog.remove();
    await settle(600);
    expect(signInPage()).toBeNull();
    const before = fetch.mock.calls.length;
    await settle(600);
    expect(fetch.mock.calls.length).toBe(before);
  });

  it.each([
    ['a filter’s refusal', () => new Response('<h1>Blocked</h1>', { status: 403, headers: { 'content-type': 'text/html' } })],
    ['a page that says the server is being worked on', () => new Response('<h1>Back soon</h1>', { status: 200, headers: { 'content-type': 'text/html' } })],
    ['the way to another page', () => Object.defineProperty(new Response(null, { status: 200 }), 'type', { value: 'opaqueredirect' })],
  ])('isn’t signed out of by %s, which no server with accounts answers', async (_what, itsPage) => {
    for (const said of [true, false]) {
      // Whether people sign in there it may have said at first, or only who is reading.
      const session = said ? {} : { '/api/v1/auth/session': new ProblemAnswer(503, 'NOT_READY', 'Starting.') };
      sharedBrowser({ ...answers, ...session });
      renderAt('/settings/tags', { askSession: true });
      await screen.findByRole('button', { name: /^Missiles/ });
      await settle();
      vi.stubGlobal('fetch', () => Promise.resolve(itsPage()));
      await comesBack();
      expect(signInPage()).toBeNull();
      expect(screen.getByRole('button', { name: /^Missiles/ })).toBeTruthy();
      expect(notice()).toBeNull();
      pageGone();
    }
  });

  it('asks once more where another tab has said so and the server has yet to hear of it, as from one closed as it signed out', async () => {
    const { at, fetch } = await signedOutElsewhere();
    at.who = eli;
    const other = new BroadcastChannel('frus.reader');
    const questions = () => fetch.mock.calls.filter(([url]) => String(url) === '/api/v1/auth/session').length;
    const before = questions();
    try {
      other.postMessage(null);
      await waitFor(() => expect(questions()).toBe(before + 1));
      await settle();
      expect(signInPage()).toBeNull();
      at.who = null;
      await waitFor(() => expect(signInPage()).not.toBeNull(), { timeout: 3_000 });
      expect(questions()).toBe(before + 2);
      // And asks no more, once it has asked twice and been told that they are there.
      at.who = eli;
      other.postMessage('eli');
      expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
      const since = questions();
      other.postMessage(null);
      await settle(4_500);
      expect(questions()).toBe(since + 2);
      expect(signInPage()).toBeNull();
    } finally {
      other.close();
    }
  }, 15_000);

  it('goes by nothing said of someone else in the other tab from before they signed in on it again', async () => {
    const asked = gate();
    let who: () => Answer = () => eli;
    const { at } = sharedBrowser({ ...answers, '/api/v1/me': () => who() });
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    at.who = null;
    await comesBack();
    expect(signInPage()).not.toBeNull();
    // Vida has signed in in the other tab, and gone again before this one is told.
    who = () => asked.opened.then(() => vida);
    at.who = vida;
    const other = new BroadcastChannel('frus.reader');
    try {
      other.postMessage('vida');
      await settle();
      at.who = null;
      who = () => eli;
      await signIn('eli');
      await screen.findByText(copy.app.signedInAs('Eli'));
      await settle();
      await act(async () => asked.open());
      await settle(200);
      expect(notice()).toBeNull();
      expect(browser.reload).not.toHaveBeenCalled();
    } finally {
      other.close();
    }
  });

  it('is as it was behind a proxy, whose sign-in page isn’t the app’s', async () => {
    await signedOutElsewhere({ auth: 'header' });
    await comesBack();
    expect(signInPage()).toBeNull();
    // No one is there, which is not someone else.
    expect(notice()).toBeNull();
    expect(screen.getByRole('button', { name: /^Missiles/ })).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('says what the server does, behind a proxy that lets anyone through to it, in place of what it had read, once that is asked for again', async () => {
    const { client } = await signedOutElsewhere({ auth: 'header' });
    await act(() => client.invalidateQueries({ queryKey: ['tags'] }));
    await settle();
    expect(await screen.findByText(/carries no session that is current/)).toBeTruthy();
    expect(screen.queryByRole('button', { name: /^Missiles/ })).toBeNull();
  });

  it.each(['goes', 'goes back'] as const)('shows no other screen of its reader’s while it stays for a dialog, but the sign-in page, to whoever %s to one', async (way) => {
    const { at, fetch } = sharedBrowser(answers);
    const { router } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    act(() => router.history.push(`/projects/${projectId}`));
    await screen.findByRole('textbox', { name: 'Research question' });
    await settle();
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    try {
      at.who = null;
      await comesBack();
      expect(signInPage()).toBeNull();
      const before = fetch.mock.calls.length;
      act(() => (way === 'goes' ? router.history.push('/settings/tags') : router.history.back()));
      // At once, and asking nothing first, which the server might be slow to answer.
      expect(signInPage()).not.toBeNull();
      expect(screen.queryByText(/Missiles|Eli/)).toBeNull();
      await settle();
      expect(signInPage()).not.toBeNull();
      expect(askedSince(fetch, before)).toEqual([]);
    } finally {
      dialog.remove();
    }
    // Which is that address's, for its reader to go on from.
    await signIn('eli');
    expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('stays for the dialog though the same screen is gone back to under other words, and no longer than that', async () => {
    const { at } = sharedBrowser(answers);
    const { router } = renderAt('/settings/tags?of=1', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    act(() => router.history.push('/settings/tags?of=2'));
    await settle();
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    at.who = null;
    await comesBack();
    act(() => router.history.back());
    await settle(300);
    expect(signInPage()).toBeNull();
    dialog.remove();
    // Before the page has looked again whether it is finished.
    act(() => router.history.forward());
    await settle(20);
    expect(signInPage()).not.toBeNull();
  });

  it('is loaded anew behind a proxy as soon as another address is gone to on it, with what the tab keeps, which is its reader’s alone', async () => {
    for (const next of [eli, vida, null]) {
      const { at } = sharedBrowser(answers, { auth: 'header' });
      const his = await nextPage();
      const { router } = his.renderAt('/lookup', { askSession: true });
      await paste();
      at.who = null;
      await comesBack();
      expect([pasted()?.value, his.reload.mock.calls.length, undrawn()]).toEqual([citation, 0, false]);
      act(() => router.history.push('/settings/tags'));
      expect([his.reload.mock.calls.length, undrawn()]).toEqual([1, true]);
      at.who = next;
      const page = await nextPage();
      page.renderAt('/lookup', { askSession: true });
      await settle(150);
      if (next === eli) expect([pasted()?.value, page.reload.mock.calls.length]).toEqual([citation, 0]);
      else {
        expect([pasted(), page.reload.mock.calls.length]).toEqual([null, 1]);
        handedOver();
      }
      pageGone();
      vi.unstubAllGlobals();
    }
  });

  it.each([
    ['signed in on it again', true, false],
    ['signed out on it', false, true],
    ['was asked for again', true, false],
  ])('goes by nothing said of who is there from before its reader %s', async (what, is, was) => {
    const asked = gate();
    let session: () => Answer = () => ({ auth: 'local', signedIn: true });
    const { at } = sharedBrowser({ ...answers, '/api/v1/auth/session': () => session() });
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    session = () => asked.opened.then(() => ({ auth: 'local', signedIn: was }));
    await comesBack();
    session = () => ({ auth: 'local', signedIn: is });
    if (what === 'signed in on it again') await act(async () => signedIn(client, await signIntoTheServer('eli', 'a made-up password')));
    else if (what === 'was asked for again') await comesBack();
    else {
      // With a file still on its way, so that the page is there still.
      void counted(() => new Promise(() => {}));
      fireEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
      await settle(10_100);
      // His last answer was that he was there.
      at.who = eli;
      expect(signInPage()).not.toBeNull();
    }
    await act(async () => asked.open());
    await settle();
    expect(signInPage() === null).toBe(is);
    if (is) expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('reads again what it shows once they are signed in, though it was drawn for them before the server had said so', async () => {
    const [asked, names] = [gate(), ['Missiles']];
    const { at } = sharedBrowser({
      ...answers,
      'POST /api/v1/auth/sign-in': () => {
        at.who = eli;
        return asked.opened.then(() => eli);
      },
      '/api/v1/me/tags': () => tags(...names),
      'POST /api/v1/me/tags': (_: URL, init?: RequestInit) => {
        const { name } = JSON.parse(String(init!.body)) as { name: string };
        names.push(name);
        return { id: name, name };
      },
    });
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    at.who = null;
    await comesBack();
    await signIn('eli');
    // As the window is come back to while his sign-in is on its way, the server says that he is there.
    await comesBack();
    expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
    names.push('Berlin');
    await act(async () => asked.open());
    expect(await screen.findByRole('button', { name: /^Berlin/ })).toBeTruthy();
    // And whatever changes from then on.
    await act(() => createTag(client as EditorClient, 'Cuba'));
    expect(await screen.findByRole('button', { name: /^Cuba/ })).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
  });
});

const citation = 'FRUS, 1961–1963, vol. VI, doc. 1';
const pasted = () => screen.queryByRole<HTMLTextAreaElement>('textbox', { name: copy.lookup.pasteHeader });
const paste = async () => {
  fireEvent.change(await screen.findByRole('textbox', { name: copy.lookup.pasteHeader }), { target: { value: citation } });
  await settle();
};

describe.each([...ways, ['through a proxy that passes on nothing of whose page it is', { auth: 'header', unheard: true }]] as const)('a page whose reader the server couldn’t say, where people sign in %s', (_how, how) => {
  /** A page with a citation in Citation Lookup's form, on a server that can't say who is there until `says` has it do so. */
  async function unnamed() {
    let who: () => Answer = () => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.');
    const { at } = sharedBrowser({ ...answers, '/api/v1/me': () => who() }, how);
    renderAt('/lookup', { askSession: true });
    await paste();
    return (person: typeof eli) => {
      at.who = person;
      who = () => ({ ...person, auth: how.auth });
    };
  }

  it.each(['its window', 'its tab, from a frame of its own'])('is no one’s once %s has been left: whoever the server names since may not be who wrote on it', async (what) => {
    const says = await unnamed();
    if (what === 'its window') await goes();
    else {
      await goes('a frame of its own');
      await hides();
    }
    says(vida);
    await comesBack(what === 'its window' ? 'window' : 'tab');
    expect(browser.reload).toHaveBeenCalledTimes(1);
    expect(main().childElementCount).toBe(0);
    expect(undrawn()).toBe(true);
    startedAnew();
  });

  it.each([
    ['its window', 'someone else', vida],
    ['its tab', 'someone else', vida],
    ['its tab', 'its reader', eli],
  ] as const)('is no one’s once %s is come back to by %s with that still to be said, whoever was there as the server was asked', async (what, _who, who) => {
    const [first, asked] = [gate(), { times: 0 }];
    const { at } = sharedBrowser(
      {
        ...answers,
        '/api/v1/me': () => {
          const answer = { ...at.who, auth: how.auth };
          asked.times += 1;
          return asked.times === 1 ? first.opened.then(() => answer) : answer;
        },
        // It couldn’t be read at first, and is again as the tab is shown again.
        '/api/v1/me/tags': () => (asked.times === 1 && at.who === eli ? new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.') : tags(`${at.who!.displayName}’s own`)),
      },
      how,
    );
    renderAt('/settings/tags', { askSession: true });
    await settle();
    if (what === 'its window') await goes();
    else await hides();
    at.who = who;
    await comesBack(what === 'its window' ? 'window' : 'tab');
    await act(async () => first.open());
    await settle();
    expect(browser.reload).toHaveBeenCalledTimes(1);
    expect(undrawn()).toBe(true);
    startedAnew();
  });

  it('has nothing made on it sent for whoever was there as the server was asked, if it has been left since', async () => {
    const first = gate();
    let times = 0;
    const { at, fetch } = sharedBrowser(
      {
        ...answers,
        '/api/v1/me': () => {
          const answer = { ...at.who, auth: how.auth };
          times += 1;
          return times === 1 ? first.opened.then(() => answer) : answer;
        },
      },
      how,
    );
    const { client } = renderAt('/settings/tags', { askSession: true });
    await settle();
    await goes();
    at.who = vida;
    // Hers, and he is there again by the time the server has answered.
    act(() => void window.dispatchEvent(new Event('focus')));
    const made = createTag(client as EditorClient, 'Berlin').then(() => 'taken', (error: ApiError) => error.code);
    at.who = eli;
    await act(async () => first.open());
    await settle();
    expect(await made).toBe('READER_CHANGED');
    expect(fetch.mock.calls.filter(([, init]) => init?.method === 'POST')).toEqual([]);
  });

  it.each(['before', 'after'] as const)('is, opened in a tab behind another, no one’s if whoever comes to it does so before the server has said, and theirs if it has: named %s', async (named) => {
    const seen = vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('hidden');
    let who: () => Answer = () => (named === 'before' ? { ...eli, auth: how.auth } : new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.'));
    const { at } = sharedBrowser({ ...answers, '/api/v1/me': () => who() }, how);
    renderAt('/lookup', { askSession: true });
    await paste();
    // The server can say from now on.
    at.who = named === 'before' ? eli : vida;
    who = () => ({ ...at.who, auth: how.auth });
    seen.mockRestore();
    await comesBack('tab');
    expect(browser.reload).toHaveBeenCalledTimes(named === 'before' ? 0 : 1);
    expect(screen.queryByText(copy.app.signedInAs('Eli')) !== null).toBe(named === 'before');
    expect(undrawn()).toBe(named === 'after');
  });

  it.runIf(how.auth === 'local').each(['vida', 'eli'])('is no one’s once the sign-in page has taken its place, whoever signs in on that: %s', async (name) => {
    const { at } = sharedBrowser({ ...answers, '/api/v1/me': new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.') }, how);
    const { router } = renderAt('/lookup', { askSession: true });
    await paste();
    // Their session ends, as a restored backup ends every one, and the next thing asked for says so.
    at.who = null;
    act(() => router.history.push('/settings/tags'));
    await signIn(name);
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
    expect(undrawn()).toBe(true);
    handedOver();
  });

  it.runIf(how.auth === 'local')('is no one’s if it was left before the server had said so much as whether anyone is signed in', async () => {
    const asked = gate();
    let session: () => Answer = () => asked.opened.then(() => ({ auth: 'local', signedIn: true }));
    const { at } = sharedBrowser({ ...answers, '/api/v1/auth/session': () => session() }, how);
    renderAt('/lookup', { askSession: true });
    await settle();
    await goes();
    at.who = vida;
    session = () => ({ auth: 'local', signedIn: true });
    await comesBack();
    await act(async () => asked.open());
    await settle();
    expect(browser.reload).toHaveBeenCalledTimes(1);
    expect(undrawn()).toBe(true);
  });

  it('is theirs who is there while it isn’t left, though they go into a frame of its own', async () => {
    const says = await unnamed();
    await goes('a frame of its own');
    says(eli);
    await comesBack();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(pasted()!.value).toBe(citation);
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('is theirs who was there as the server was asked, though they leave it before it answers', async () => {
    const asked = gate();
    sharedBrowser({ ...answers, '/api/v1/me': () => asked.opened.then(() => ({ ...eli, auth: how.auth })) }, how);
    renderAt('/lookup', { askSession: true });
    await paste();
    await goes();
    await act(async () => asked.open());
    await settle();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(pasted()!.value).toBe(citation);
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('asks again by itself where the server fails', async () => {
    let failures = 1;
    sharedBrowser({ ...answers, '/api/v1/me': () => (failures-- > 0 ? new ProblemAnswer(500, 'INTERNAL', 'No.') : { ...eli, auth: how.auth }) }, how);
    renderAt('/lookup', { askSession: true });
    expect(await screen.findByText(copy.app.signedInAs('Eli'), {}, { timeout: 3000 })).toBeTruthy();
  });
});

describe.each(ways)('what the tab kept for its next page, where people sign in %s', (_how, how) => {
  /** Eli's page, with a citation in Citation Lookup's form, which the tab keeps for the next. */
  async function elisPage(more: Record<string, Answer> = {}) {
    const server = sharedBrowser({ ...answers, ...more }, how);
    const page = await nextPage();
    page.renderAt('/lookup', { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: copy.lookup.pasteHeader }), { target: { value: citation } });
    await settle();
    expect(tab.getItem('frus.citationLookup')).toContain('doc. 1');
    return server;
  }

  it('is shown to no one else, not for a moment, and goes with the page the browser loads for them', async () => {
    const asked = gate();
    let who: () => Answer = () => ({ ...eli, auth: how.auth });
    const { at } = await elisPage({ '/api/v1/me': () => who() });
    who = () => asked.opened.then(() => ({ ...vida, auth: how.auth }));
    at.who = vida;
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    await settle();
    expect(main().childElementCount).toBe(0);
    expect(next.reload).not.toHaveBeenCalled();
    await act(async () => asked.open());
    await waitFor(() => expect(next.reload).toHaveBeenCalledTimes(1));
    expect(pasted()).toBeNull();
    expect(undrawn()).toBe(true);

    const hers = await nextPage();
    expect(tab.getItem('frus.citationLookup')).toBeNull();
    hers.renderAt('/lookup', { askSession: true });
    expect((await screen.findByRole('textbox', { name: copy.lookup.pasteHeader }) as HTMLTextAreaElement).value).toBe('');
    // As a new screen's: the one before went with whatever had the focus.
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1 })));
    expect(hers.reload).not.toHaveBeenCalled();
  });

  it.each([
    ['someone else', vida, ''],
    ['its reader', eli, citation],
  ])('is drawn for no one on a page left before the server has named anyone, and on the next one for whose it is alone: come back to by %s', async (_who, who, theirs) => {
    const asked = gate();
    let me: () => Answer = () => ({ ...eli, auth: how.auth });
    const { at } = await elisPage({ '/api/v1/me': () => me() });
    me = () => asked.opened.then(() => ({ ...eli, auth: how.auth }));
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    await settle();
    await goes();
    at.who = who;
    me = () => ({ ...who, auth: how.auth });
    act(() => void window.dispatchEvent(new Event('focus')));
    await act(async () => asked.open());
    await settle(150);
    expect(pasted()).toBeNull();
    expect(next.reload).toHaveBeenCalledTimes(1);
    expect(undrawn()).toBe(true);
    const loaded = await nextPage();
    loaded.renderAt('/lookup', { askSession: true });
    await waitFor(() => expect(pasted()?.value).toBe(theirs));
    expect(loaded.reload).not.toHaveBeenCalled();
  });

  it('is its reader’s own at a reload, with the focus where a page just loaded has it', async () => {
    await elisPage();
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    await waitFor(() => expect(pasted()?.value).toBe(citation));
    await settle();
    expect(document.activeElement).toBe(document.body);
    expect(next.reload).not.toHaveBeenCalled();
  });

  it('waits where the server can’t say who is reading, which the page says, with a way to ask again', async () => {
    let who: () => Answer = () => ({ ...eli, auth: how.auth });
    await elisPage({ '/api/v1/me': () => who() });
    who = () => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.');
    const next = await nextPage();
    const heard = hearing();
    next.renderAt('/lookup', { askSession: true });
    expect(await screen.findByRole('heading', { level: 1, name: words.unreadTitle })).toBeTruthy();
    // An alert is read out as it comes, and by nothing else.
    expect(within(main()).getByRole('alert').textContent).toBe('The disk is full.');
    await settle();
    expect(heard).not.toContain('The disk is full.');
    expect(pasted()).toBeNull();
    // The page stays while the server is asked, with the focus on its button, and says what came of it.
    const asked = gate();
    who = () => asked.opened.then(() => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.'));
    const again = screen.getByRole('button', { name: copy.spaces.tryAgain });
    act(() => again.focus());
    fireEvent.click(again);
    await settle();
    expect([document.activeElement === again, again.getAttribute('aria-disabled')]).toEqual([true, 'true']);
    expect(within(main()).getByRole('alert').textContent).toBe('The disk is full.');
    await act(async () => asked.open());
    await waitFor(() => expect(said()).toBe('The disk is full.'), { timeout: 8000 });
    expect(document.activeElement).toBe(again);
    who = () => ({ ...eli, auth: how.auth });
    fireEvent.click(screen.getByRole('button', { name: copy.spaces.tryAgain }));
    await waitFor(() => expect(pasted()?.value).toBe(citation));
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1, name: copy.lookup.title })));
    expect(next.reload).not.toHaveBeenCalled();
  });

  it('is waited for with nothing said to have failed yet, where the page that says so comes while the server is asked again', async () => {
    let [session, who]: (() => Answer)[] = [() => ({ auth: how.auth, signedIn: true }), () => ({ ...eli, auth: how.auth })];
    await elisPage({ '/api/v1/auth/session': () => session!(), '/api/v1/me': () => who!() });
    const down = new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.');
    who = () => down;
    const next = await nextPage();
    const { client } = next.renderAt('/lookup', { askSession: true });
    await screen.findByRole('heading', { level: 1, name: words.unreadTitle });
    const [sessions, readers] = [gate(), gate()];
    session = () => sessions.opened.then(() => ({ auth: how.auth, signedIn: true }));
    who = () => readers.opened.then(() => down);
    act(() => void client.invalidateQueries({ queryKey: ['authSession'] }));
    act(() => void client.refetchQueries({ queryKey: ['me'] }));
    await settle();
    expect(main().childElementCount).toBe(0);
    await act(async () => sessions.open());
    const page = (await screen.findByRole('heading', { level: 1, name: words.unreadTitle })).parentElement!;
    expect(page.textContent).toBe(`${words.unreadTitle}${words.unreadBody}${copy.spaces.tryAgain} ${words.openWithout}`);
    await act(async () => readers.open());
    expect(await within(main()).findByText('The disk is full.', {}, { timeout: 8000 })).toBeTruthy();
  });

  it('goes with the page the browser loads where whoever is there opens it without, the server being unable to say who they are', async () => {
    let who: () => Answer = () => ({ ...eli, auth: how.auth });
    await elisPage({ '/api/v1/me': () => who() });
    who = () => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.');
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    fireEvent.click(await screen.findByRole('button', { name: words.openWithout }));
    expect(next.reload).toHaveBeenCalledTimes(1);
    handedOver();
    (await nextPage()).renderAt('/lookup', { askSession: true });
    await waitFor(() => expect(pasted()?.value).toBe(''));
  });

  it('is shown to no one where the server can’t say so much as whether anyone is signed in', async () => {
    const down = new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    let failing = false;
    await elisPage({
      '/api/v1/auth/session': () => (failing ? down : { auth: how.auth, signedIn: true }),
      '/api/v1/me': () => (failing ? down : { ...eli, auth: how.auth }),
    });
    failing = true;
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    expect(await screen.findByRole('heading', { level: 1, name: words.unreadTitle })).toBeTruthy();
    expect(pasted()).toBeNull();
    failing = false;
    fireEvent.click(screen.getByRole('button', { name: copy.spaces.tryAgain }));
    await waitFor(() => expect(pasted()?.value).toBe(citation));
    expect(next.reload).not.toHaveBeenCalled();
  });

  it.runIf(how.auth === 'local')('is its reader’s still where their session ends as the page is loaded', async () => {
    // Signed in as each page asks whether they are, and no longer as the second asks who they are, and then whether again.
    const [sessions, asked] = [[true, true], gate()];
    const { at } = await elisPage({
      '/api/v1/auth/session': () => (sessions.shift() ? { auth: how.auth, signedIn: true } : asked.opened.then(() => ({ auth: how.auth, signedIn: false }))),
    });
    at.who = null;
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    await settle();
    expect(main().childElementCount).toBe(0);
    await act(async () => asked.open());
    await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
    expect(next.reload).not.toHaveBeenCalled();
    expect(tab.getItem('frus.citationLookup')).toContain('doc. 1');
  });

  it.runIf(how.auth === 'local').each([
    ['someone else', 'vida', ''],
    ['its reader', 'eli', citation],
  ])('is for whose it is on the next page, where this one was left before the server could name anyone, and the sign-in page came: signed in on by %s', async (_who, name, theirs) => {
    let who: () => Answer = () => ({ ...eli, auth: how.auth });
    const { at } = await elisPage({ '/api/v1/me': () => who() });
    who = () => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.');
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    await screen.findByRole('heading', { level: 1, name: words.unreadTitle });
    await goes();
    // His session ends meanwhile.
    at.who = null;
    who = () => ({ ...at.who, auth: how.auth });
    await comesBack();
    await signIn(name);
    await waitFor(() => expect(next.reload).toHaveBeenCalledTimes(1));
    expect(pasted()).toBeNull();
    const loaded = await nextPage();
    loaded.renderAt('/lookup', { askSession: true });
    await waitFor(() => expect(pasted()?.value).toBe(theirs));
    expect(loaded.reload).not.toHaveBeenCalled();
  });

  it('is no one’s once no one is signed in', async () => {
    const { at } = await elisPage();
    at.who = null;
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    if (how.auth === 'local') {
      // The sign-in page has nothing of it, and its reader signs in to it again.
      await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
      await signIn('eli');
      await waitFor(() => expect(pasted()?.value).toBe(citation));
      expect(next.reload).not.toHaveBeenCalled();
    } else {
      // A proxy that lets the corpus be read by anyone.
      await waitFor(() => expect(next.reload).toHaveBeenCalledTimes(1));
      expect(pasted()).toBeNull();
    }
  });
});

describe('a page that a proxy lets anyone read', () => {
  it('has what the tab kept for no one, but not for anyone who signs in', async () => {
    const { at } = sharedBrowser(answers, { auth: 'header' });
    at.who = null;
    const first = await nextPage();
    first.renderAt('/lookup', { askSession: true });
    await paste();
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    await waitFor(() => expect(pasted()?.value).toBe(citation));
    await goes();
    await comesBack();
    expect(pasted()?.value).toBe(citation);
    expect(next.reload).not.toHaveBeenCalled();
    await goes();
    at.who = vida;
    await comesBack();
    await waitFor(() => expect(next.reload).toHaveBeenCalledTimes(1));
    expect(pasted()).toBeNull();
    handedOver();
  });
});

describe('a server with no sign-in', () => {
  it('is asked nothing as its reader comes back to the window, though it couldn’t say who they are', async () => {
    const fetch = stubServer({
      ...answers,
      '/readyz': ready,
      '/api/v1/auth/session': signedInWithoutAccounts,
      '/api/v1/me': new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.'),
    });
    renderAt('/lookup', { askSession: true });
    await paste();
    await goes();
    const before = fetch.mock.calls.length;
    await comesBack();
    expect(askedSince(fetch, before)).toEqual([]);
  });

  it('has what is out of date read again as its tab is shown again, at once, as it was', async () => {
    const fetch = stubServer({ ...answers, '/readyz': ready, '/api/v1/auth/session': signedInWithoutAccounts, '/api/v1/me': { ...eli, userId: 'owner', auth: 'none' } });
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
    const before = fetch.mock.calls.length;
    act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    // Sooner than a page that is someone's asks who is there.
    await settle(10);
    expect(askedSince(fetch, before).map(([url]) => String(url))).toEqual(['/api/v1/me/tags']);
    await settle(150);
    expect(askedSince(fetch, before).map(([url]) => String(url))).toEqual(['/api/v1/me/tags']);
  });

  it('has what was typed there saved after a pause in the typing, as it was, though its window or its tab is left before', async () => {
    let project = { id: 'D0000000-0000-4000-8000-000000000000', name: 'Quarantine', researchQuestion: 'Who proposed it?', tally: '1 note' };
    const at = `/api/v1/me/projects/${project.id}`;
    const home = { isActive: false, counts: { collections: 0, notes: 1, documentsVisited: 0, searches: 0 }, coverage: [], hasTags: false, focusTags: [], leads: [], recentVisits: [], recentNotes: [], recentSearches: [], isEmpty: false };
    const fetch = stubServer({
      ...answers,
      '/readyz': ready,
      '/api/v1/auth/session': signedInWithoutAccounts,
      '/api/v1/me': { ...eli, userId: 'owner', auth: 'none' },
      [`${at}/home`]: () => ({ ...home, project }),
      [`PATCH ${at}`]: (_: URL, init?: RequestInit) => (project = { ...project, ...(JSON.parse(String(init!.body)) as object) }),
    });
    renderAt(`/projects/${project.id}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: copy.projects.questionField });
    const saves = () => fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').length;
    for (const [times, from] of (['window', 'tab'] as const).entries()) {
      fireEvent.change(field, { target: { value: `Who proposed it, ${times}?` } });
      await (from === 'window' ? goes() : hides());
      expect(saves()).toBe(times);
      await settle(2_000);
      expect(saves()).toBe(times + 1);
      await comesBack(from);
    }
  });

  it('says at once that it couldn’t read who they are, asking but once', async () => {
    const fetch = stubServer({ ...answers, '/readyz': ready, '/api/v1/auth/session': signedInWithoutAccounts, '/api/v1/me': new ProblemAnswer(500, 'INTERNAL', 'The disk is full.') });
    renderAt('/settings/tags', { askSession: true });
    await screen.findByText('The disk is full.', {}, { timeout: 500 });
    expect(fetch.mock.calls.filter(([url]) => String(url) === '/api/v1/me')).toHaveLength(1);
  });

  it('has one reader, for whom the page is as it was: nothing asked as they come back, named, or held back', async () => {
    const asked = gate();
    let who: () => Answer = () => ({ ...eli, userId: 'owner', auth: 'none' });
    const fetch = stubServer({ ...answers, '/readyz': ready, '/api/v1/auth/session': signedInWithoutAccounts, '/api/v1/me': () => who(), '/api/v1/me/tags': tags('Missiles') });
    const page = await nextPage();
    page.renderAt('/lookup', { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: copy.lookup.pasteHeader }), { target: { value: citation } });
    await settle();
    const before = fetch.mock.calls.length;
    await comesBack();
    await comesBack('tab');
    expect(askedSince(fetch, before).filter(([url]) => ['/api/v1/auth/session', '/api/v1/me'].includes(String(url)))).toEqual([]);
    // Its form is there before anything is known of its reader.
    who = () => asked.opened.then(() => ({ ...eli, userId: 'owner', auth: 'none' }));
    const next = await nextPage();
    expect(Object.keys(tab).filter((key) => key.startsWith('frus.'))).toEqual(['frus.citationLookup']);
    next.renderAt('/lookup', { askSession: true });
    await waitFor(() => expect(pasted()?.value).toBe(citation));
    await act(async () => asked.open());
    await settle();
    expect(pasted()?.value).toBe(citation);
    expect(fetch.mock.calls.map(([, init]) => readerNamed(init)).filter((named) => named !== null)).toEqual([]);
    expect(next.reload).not.toHaveBeenCalled();
  });

  it('has its reader’s form as it was where it can’t say whether people sign in, nor who is reading', async () => {
    let failing = false;
    const down = new ProblemAnswer(503, 'NOT_READY', 'Starting.');
    stubServer({
      ...answers,
      '/readyz': ready,
      '/api/v1/auth/session': () => (failing ? down : signedInWithoutAccounts),
      '/api/v1/me': () => (failing ? down : { ...eli, userId: 'owner', auth: 'none' }),
    });
    const page = await nextPage();
    page.renderAt('/lookup', { askSession: true });
    await paste();
    failing = true;
    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    await waitFor(() => expect(pasted()?.value).toBe(citation));
    // And left, and come back to once the server can say.
    await goes();
    failing = false;
    await comesBack();
    expect(pasted()?.value).toBe(citation);
    expect(next.reload).not.toHaveBeenCalled();
  });
});
