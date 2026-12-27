// The app in a team's space (PLAN's S39a): the header, the title and Settings say whose it is, every request goes to the
// team or names it but those for what is the reader's own, and what the browser keeps is the team's. An address of a team
// that isn't the reader's asks the team for nothing; and a team lost while its page is open takes all of its own off the page
// (S39c), which says so and keeps what the reader was writing. What a reader may do follows their role as it changes, but
// never under what they are doing. This file's page is in the team's space from the first, as a page is for as long as it lives.
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { act, cleanup, fireEvent, renderHook, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ApiError, getJSON } from '../api/client';
import type { CollectionDetail } from '../api/collections';
import type { ProjectHome } from '../api/research';
import { spacesQuery } from '../api/spaces';
import type { Me, Problem } from '../api/types';
import { CiteZoteroSend } from '../cite/ZoteroSend';
import { CollectionExportSheet } from '../collections/CollectionExportSheet';
import { EntryInspector, headnoteChipText } from '../collections/EntryInspector';
import { copy } from '../copy';
import { summaryLabel } from '../research/SummarySection';
import { checklistStore } from '../search/checklist';
import { heldList, holdList } from '../search/heldLists';
import { hearing, said } from '../test/access';
import { ownClock, passes, theirClock } from '../test/clock';
import { gate } from '../test/held';
import { asEditor, exportContents, me, renderWithClient } from '../test/notes';
import { preferences } from '../test/research';
import { coverage, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { countedElsewhere, nextPage, pageGone, readerNamed, sharedBrowser, vida } from '../test/sharedBrowser';
import { announce } from './announce';
import { browser } from './leaving';
import { useEditorClient, useManagerClient, useRole } from './role';
import { wordsLeft } from './unsaved';

const cuba = vi.hoisted(() => {
  const id = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
  window.history.replaceState(null, '', `/teams/${id}/browse`);
  return id;
});

const desk = { id: cuba, name: 'Cuba Desk', kind: 'team', role: 'editor' };
const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
const [blockade, missiles, mine] = ['B', 'C', 'A'].map((letter) => `${letter}0000000-0000-4000-8000-000000000000`) as [string, string, string];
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
const gone = new ProblemAnswer(404, 'SPACE_NOT_FOUND', `There is no team ${cuba} that you are in.`);
const space = `/api/v1/spaces/${cuba}`;

const answers = {
  '/readyz': ready,
  '/api/v1/auth/session': { auth: 'local', signedIn: true },
  '/api/v1/me': eli,
  '/api/v1/me/spaces': { spaces: [desk] },
  '/api/v1/me/preferences': preferences,
  [`${space}/tags`]: { total: 2, items: [{ id: blockade, name: 'Blockade' }, { id: missiles, name: 'Missiles' }] },
  [`${space}/projects`]: { total: 1, items: [project] },
  [`${space}/projects/${projectId}/home`]: home,
};

/** Every request made, with the space its header names. */
const asked = (fetch: ReturnType<typeof stubServer>) =>
  fetch.mock.calls.map(([url, init]) => ({
    method: init?.method ?? 'GET',
    path: new URL(url, 'http://localhost').pathname,
    space: new Headers(init?.headers).get('X-FRUS-Space'),
    body: typeof init?.body === 'string' ? (JSON.parse(init.body) as unknown) : undefined,
  }));
/** Has the browser's clipboard take a text as `writeText` does. */
const clipboard = (writeText: (text: string) => Promise<void>) => vi.stubGlobal('navigator', Object.assign(Object.create(window.navigator) as Navigator, { clipboard: { writeText } }));
const settle = (time = 50) => act(() => new Promise<void>((done) => setTimeout(done, time)));
/** The window is come back to `after` milliseconds from now, when what was read more than a minute before is read again. */
const cameBack = (after = 61_000) => {
  const later = Date.now() + after;
  vi.spyOn(Date, 'now').mockImplementation(() => later);
  act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
};

beforeEach(() => {
  vi.spyOn(browser, 'open').mockImplementation(() => {});
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
});

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  window.localStorage.clear();
  window.sessionStorage.clear();
  vi.unstubAllGlobals();
});

describe('a page of a team’s', () => {
  it('says whose it is in the header and the title, and keeps its links in the team', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const button = await screen.findByRole('button', { name: 'Team: Cuba Desk' });
    expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
    expect(document.title).toBe('Tags – Cuba Desk – FRUS Explorer for Teams');
    expect(document.querySelector('.app-header')!.classList.contains('in-team')).toBe(true);
    const links = within(screen.getByRole('banner')).getAllByRole('link');
    expect(links.length).toBeGreaterThan(5);
    for (const link of links) expect(link.getAttribute('href')).toMatch(new RegExp(`^/teams/${cuba}/`));
    fireEvent.click(button);
    expect(screen.getAllByRole('menuitemradio').map((item) => [item.textContent, item.getAttribute('aria-checked'), item.getAttribute('href')])).toEqual([
      [copy.spaces.own, 'false', '/settings/tags'],
      ['Cuba DeskEditor', 'true', `/teams/${cuba}/settings/tags`],
    ]);
  });

  it('asks the team for its records, names it to the public routes, and asks for the reader’s own as ever', async () => {
    const fetch = stubServer({ ...answers, '/api/v1/search': new ProblemAnswer(503, 'INDEX_NOT_READY', 'No index.') });
    renderAt('/search?keywords=cuba', { askSession: true });
    await screen.findByRole('button', { name: 'Team: Cuba Desk' });
    await waitFor(() => expect(asked(fetch).some(({ path }) => path === '/api/v1/search')).toBe(true));
    await settle();
    const requests = asked(fetch);
    const own = requests.filter(({ path }) => path.startsWith('/api/v1/me'));
    expect(new Set(own.map(({ path }) => path))).toEqual(new Set(['/api/v1/me', '/api/v1/me/preferences', '/api/v1/me/spaces']));
    expect(requests.some(({ path }) => path === `${space}/tags`)).toBe(true);
    for (const { path, space: named } of requests) {
      const guarded = /^\/api\/v1\/(me|spaces|admin|auth)(\/|$)|^\/readyz$/.test(path);
      expect(named, path).toBe(guarded ? null : cuba);
    }
  });

  it('asks nothing of the team, and draws nothing, until the reader is known to be in it', async () => {
    let answer: (value: unknown) => void = () => {};
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => new Promise((done) => (answer = done)) });
    renderAt('/settings/tags', { askSession: true });
    await waitFor(() => expect(asked(fetch).some(({ path }) => path === '/api/v1/me/spaces')).toBe(true));
    await settle();
    expect(asked(fetch).filter(({ path, space: named }) => named !== null || path.startsWith('/api/v1/spaces'))).toEqual([]);
    expect(screen.getByRole('main').textContent).toBe('');
    expect(screen.queryByRole('navigation', { name: copy.app.navigation })).toBeNull();
    await act(async () => answer({ spaces: [desk] }));
    expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
    // A page just loaded starts at its top.
    expect(document.activeElement).toBe(document.body);
  });

  it('is at no address of a team the reader isn’t in, which says so, asks the team for nothing, and leads to their own', async () => {
    for (const spaces of [[], [{ ...desk, id: 'team-0a1b2c3d-4e5f-4061-8273-94a5b6c7d8e9', name: 'Berlin Desk' }]]) {
      const fetch = stubServer({ ...answers, '/api/v1/me/spaces': { spaces } });
      renderAt('/doc/frus1961-63v06/d1?rail=research', { askSession: true });
      expect((await screen.findByRole('heading', { level: 1 })).textContent).toBe(copy.spaces.absentTitle);
      await settle();
      expect(document.title).toBe('You aren’t in this team – FRUS Explorer for Teams');
      expect(screen.getByRole('link', { name: copy.spaces.toOwn }).getAttribute('href')).toBe('/doc/frus1961-63v06/d1?rail=research');
      expect(screen.queryByRole('navigation', { name: copy.app.navigation })).toBeNull();
      expect(asked(fetch).filter(({ path, space: named }) => named !== null || path.startsWith('/api/v1/spaces'))).toEqual([]);
      // Whoever is in another team can go there from here.
      expect(screen.queryAllByRole('button', { name: copy.spaces.choose })).toHaveLength(spaces.length);
      cleanup();
    }
  });

  it('says that the reader’s teams could not be read, and asks again', async () => {
    let answer: unknown = new ProblemAnswer(403, 'NOT_NOW', 'The user store is closed.');
    stubServer({ ...answers, '/api/v1/me/spaces': () => answer });
    renderAt('/settings/tags', { askSession: true });
    expect((await screen.findByRole('heading', { level: 1 })).textContent).toBe(copy.spaces.unreadTitle);
    expect(within(screen.getByRole('main')).getByRole('alert').textContent).toBe('The user store is closed.');
    answer = { spaces: [desk] };
    fireEvent.click(screen.getByRole('button', { name: copy.spaces.tryAgain }));
    expect(await screen.findByRole('button', { name: /^Missiles/ })).toBeTruthy();
  });

  it('has no count and no list of what was read or searched at a project’s Home, a history being its reader’s own', async () => {
    stubServer({ ...answers, [`${space}/projects/${projectId}/home`]: { ...home, isEmpty: true } });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const tiles = within(await screen.findByRole('list', { name: copy.projectHome.title }));
    expect(tiles.getAllByRole('listitem').map((tile) => tile.textContent)).toEqual([`${copy.projectHome.statCollections}0`, `${copy.projectHome.statNotes}1`]);
    expect(screen.getByText('No activity in this project yet. Notes the team adds to it appear here.')).toBeTruthy();
  });

  it('keeps its last search and its lookup’s form apart from one’s own, in what the tab keeps', async () => {
    stubServer({ ...answers, [`POST ${space}/history/searches`]: { outcome: 'skipped' } });
    renderAt('/lookup', { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: copy.lookup.pasteHeader }), { target: { value: 'FRUS, 1961–1963, vol. VI, doc. 1' } });
    await settle();
    // Beside whose they all are.
    const keys = Object.keys(window.sessionStorage).filter((key) => key !== 'frus.reader');
    expect(keys.length).toBeGreaterThan(0);
    for (const key of keys) expect(key.endsWith(`.${cuba}`), key).toBe(true);
  });
});

describe('a team lost while its page is open', () => {
  const title = copy.spaces.goneTitle('Cuba Desk');
  /** The words the page keeps, by the name each is under. */
  const kept = () => within(screen.getByRole('main')).queryAllByRole<HTMLTextAreaElement>('textbox').map((field) => [field.labels![0]!.textContent, field.value, field.readOnly]);
  /** Whether the browser asks before the page goes. */
  const asksFirst = () => !window.dispatchEvent(new Event('beforeunload', { cancelable: true }));

  it('takes everything of the team’s off the page, keeps what was being written to be copied, and leads to one’s own space', async () => {
    let spaces = [desk];
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces }), [`PATCH ${space}/projects/${projectId}`]: gone });
    const copied: string[] = [];
    clipboard(async (text) => void copied.push(text));
    const { router, client } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = (await screen.findByRole('textbox', { name: 'Research question' })) as HTMLTextAreaElement;
    expect(document.body.textContent).toContain('Quarantine');
    act(() => field.focus());
    spaces = [];
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?\nAnd why?' } });
    const heading = await screen.findByRole('heading', { level: 1, name: title }, { timeout: 3000 });
    // What had the focus went with the screen.
    await waitFor(() => expect(document.activeElement).toBe(heading));
    expect(document.title).toBe(`${title} – FRUS Explorer for Teams`);
    expect(screen.getByText(copy.spaces.goneBody)).toBeTruthy();
    expect(kept()).toEqual([['Your text', 'Who proposed it, and when?\nAnd why?', true]]);
    // Nothing else of the team's: not on the page, its header or its title, and not in what it has read or last said.
    expect(document.documentElement.textContent).not.toContain('Quarantine');
    expect(screen.queryByRole('navigation', { name: copy.app.navigation })).toBeNull();
    expect(document.querySelector('.project-picker, .space-switcher, .in-team')).toBeNull();
    const keys = () => client.getQueryCache().getAll().map(({ queryKey }) => queryKey[0]);
    expect(new Set(keys())).toEqual(new Set(['authSession', 'me', 'spaces', 'readyz']));
    expect(document.querySelector('.announcer')!.textContent).toBe('');

    // The browser asks before the page goes with the words, until they are copied.
    expect(asksFirst()).toBe(true);
    fireEvent.click(screen.getByRole('button', { name: 'Copy: Your text' }));
    expect(await screen.findByText('Copied')).toBeTruthy();
    expect(copied).toEqual(['Who proposed it, and when?\nAnd why?']);
    expect(asksFirst()).toBe(false);
    expect(within(screen.getByRole('main')).getByRole('link', { name: copy.spaces.toOwn }).getAttribute('href')).toBe('/research');

    // No other address of the team's is any different, for as long as the page is open, and none asks for anything of it.
    const before = fetch.mock.calls.length;
    await act(() => router.navigate({ to: '/settings/tags' }));
    await settle();
    expect(screen.getByRole('heading', { level: 1 }).textContent).toBe(title);
    expect(kept()).toHaveLength(1);
    act(() => router.history.back());
    await waitFor(() => expect(router.state.location.pathname).toBe(`/projects/${projectId}`));
    await settle();
    expect(screen.getByRole('heading', { level: 1 }).textContent).toBe(title);
    expect(asked(fetch).slice(before).filter(({ path, space: named }) => named !== null || path.startsWith('/api/v1/spaces'))).toEqual([]);
  });

  it('has the words selected where the browser refuses the copy, and one copied by hand is copied', async () => {
    let spaces = [desk];
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces }), [`PATCH ${space}/projects/${projectId}`]: gone });
    clipboard(() => Promise.reject(new Error('NotAllowedError')));
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    spaces = [];
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await screen.findByRole('heading', { level: 1, name: title }, { timeout: 3000 });
    fireEvent.click(screen.getByRole('button', { name: 'Copy: Your text' }));
    expect(await screen.findByText(copy.spaces.goneCopyFailed)).toBeTruthy();
    const text = screen.getByRole<HTMLTextAreaElement>('textbox', { name: 'Your text' });
    expect(document.activeElement).toBe(text);
    expect(text.value.slice(text.selectionStart, text.selectionEnd)).toBe('Who proposed it, and when?');
    expect(asksFirst()).toBe(true);
    // Not a part of them.
    text.setSelectionRange(0, 3);
    fireEvent.copy(text);
    expect(asksFirst()).toBe(true);
    // A page brought back that isn't its reader's is loaded anew before it is drawn, and asks whoever is there nothing.
    document.documentElement.classList.add('undrawn');
    expect(asksFirst()).toBe(false);
    document.documentElement.classList.remove('undrawn');
    text.select();
    fireEvent.copy(text);
    expect(asksFirst()).toBe(false);
  });

  it('holds nothing more of what Search kept for the page alone, a checklist or a list to search within', async () => {
    let lost = false;
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }) });
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    const canal = { keywords: 'canal' };
    act(() => checklistStore.setOn(true, canal));
    const list = holdList(canal, ['frus1961-63v06/d1']);
    expect([checklistStore.get().on, heldList(list).reviewed]).toEqual([true, ['frus1961-63v06/d1']]);
    lost = true;
    cameBack();
    await screen.findByRole('heading', { level: 1, name: title });
    await settle();
    expect([checklistStore.get().on, heldList(list).reviewed]).toEqual([false, []]);
  });

  it('keeps the words of a field that went before they were saved, its page left for another at once', async () => {
    let lost = false;
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }), [`PATCH ${space}/projects/${projectId}`]: gone });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    lost = true;
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await act(() => router.navigate({ to: '/settings/tags' }));
    await screen.findByRole('heading', { level: 1, name: title });
    expect(kept()).toEqual([['Your text', 'Who proposed it, and when?', true]]);
    // Sent once, as the page was left, and never to a team that has gone.
    expect(asked(fetch).filter(({ method }) => method === 'PATCH')).toHaveLength(1);
  });

  it('keeps the words that a line over the screen told of, with nothing of what it said of the team’s', async () => {
    let lost = false;
    const version = (number: number) => ({ number, madeBy: null, madeAt: null, changedBy: { id: 'cleo', name: 'Cleo' }, changedAt: '2026-12-20T15:04:00.000Z' });
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }),
      [`${space}/projects/${projectId}/home`]: { ...home, project: { ...project, version: version(1) } },
      [`PATCH ${space}/projects/${projectId}`]: new ProblemAnswer(409, 'RECORD_CHANGED', 'Changed.', { record: { kind: 'project', id: projectId, version: version(2) } }),
    });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
    await act(() => router.navigate({ to: '/settings/tags' }));
    const line = await screen.findByRole('region', { name: copy.wordsLeft.region });
    expect(line.textContent).toMatch(/^Research question in “Quarantine”: Cleo changed this project /);
    lost = true;
    cameBack(200_000);
    await screen.findByRole('heading', { level: 1, name: title });
    expect([kept(), screen.queryByRole('region', { name: copy.wordsLeft.region }), wordsLeft()]).toEqual([[['Your text', 'Who proposed it, and when?', true]], null, []]);
    expect(document.documentElement.textContent).not.toMatch(/Quarantine|Cleo/);
  });

  it('sends the team nothing once it has gone, and neither saves nor says what comes of it after', async () => {
    const file = gate();
    const address = vi.fn(() => 'blob:file');
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: address, revokeObjectURL: () => {} }));
    let lost = false;
    const fetch = stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [{ ...desk, role: 'manager' }] }),
      [`${space}/export/contents`]: exportContents({ ResearchNote: 2 }),
      [`${space}/notes`]: { total: 2, limit: 1, offset: 0, items: [] },
      [`${space}/export`]: () => file.opened.then(() => new Response('{}', { headers: { 'Content-Disposition': 'attachment; filename="desk.json"' } })),
    });
    const { router } = renderAt('/settings/data', { askSession: true });
    await userEvent.click(await screen.findByRole('button', { name: 'Export as JSON' }));
    await waitFor(() => expect(asked(fetch).some(({ path }) => path === `${space}/export`)).toBe(true));
    // And one the browser saves by itself, once it is known that its reader is there.
    const there = gate();
    const answered = globalThis.fetch;
    let asks = 0;
    vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => {
      if (input === '/api/v1/auth/session' && (asks += 1) === 1) await there.opened;
      return answered(input, init);
    });
    const follows = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    fireEvent.click(screen.getByRole('link', { name: copy.dataSettings.exportMarkdown(2) }));
    await waitFor(() => expect(asks).toBe(1));
    await act(() => router.navigate({ to: '/projects/$projectId', params: { projectId } }));
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    lost = true;
    cameBack();
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    // Said a moment before: the words would come to the page a frame later.
    act(() => announce('Moved Missiles.'));
    await screen.findByRole('heading', { level: 1, name: title });
    expect(kept()).toEqual([['Your text', 'Who proposed it, and when?', true]]);
    const heard = hearing();
    act(() => announce('12 results'));
    await act(async () => {
      file.open();
      there.open();
    });
    await settle(900);
    expect(follows).not.toHaveBeenCalled();
    expect(asked(fetch).filter(({ method }) => method === 'PATCH')).toEqual([]);
    // Nor is a public route asked in the team's name; and what is the reader's own is asked for as ever.
    const before = fetch.mock.calls.length;
    await expect(getJSON('/api/v1/search?keywords=cuba')).rejects.toMatchObject({ code: 'SPACE_NOT_FOUND', message: copy.spaces.refused('Cuba Desk') });
    await getJSON('/api/v1/me/preferences');
    expect(asked(fetch).slice(before).map(({ path }) => path)).toEqual(['/api/v1/me/preferences']);
    expect(address).not.toHaveBeenCalled();
    expect(heard).toEqual([]);
    expect(document.querySelector('.announcer')!.textContent).toBe('');
  });

  it('says its heading to one whose focus is on what stays in the header', async () => {
    let lost = false;
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }) });
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    const button = screen.getByRole('button', { name: copy.app.signOut });
    button.focus();
    const heard = hearing();
    lost = true;
    cameBack();
    await waitFor(() => expect(heard).toEqual([title]));
    expect(document.activeElement).toBe(button);
  });

  it('has the focus at its heading where a header’s link had it, which goes with the team, and keeps nothing on the page that was said of it', async () => {
    let lost = false;
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }) });
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    const link = within(screen.getByRole('navigation', { name: copy.app.navigation })).getByRole('link', { name: copy.app.research });
    link.focus();
    act(() => announce('Moved Missiles to the top.'));
    await waitFor(() => expect(said()).toBe('Moved Missiles to the top.'));
    lost = true;
    cameBack();
    const heading = await screen.findByRole('heading', { level: 1, name: title });
    await waitFor(() => expect(document.activeElement).toBe(heading));
    expect(said()).toBe('');
  });

  it('asks before a sign-out takes the words with it, until they are copied', async () => {
    let [lost, signedIn] = [false, true];
    const fetch = stubServer({
      ...answers,
      '/api/v1/auth/session': () => ({ auth: 'local', signedIn }),
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }),
      [`PATCH ${space}/projects/${projectId}`]: gone,
      'POST /api/v1/auth/sign-out': () => {
        signedIn = false;
        return null;
      },
    });
    const signsOut = () => asked(fetch).filter(({ path }) => path === '/api/v1/auth/sign-out').length;
    clipboard(async () => {});
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    lost = true;
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await screen.findByRole('heading', { level: 1, name: title }, { timeout: 3000 });
    const button = screen.getByRole('button', { name: copy.app.signOut });
    await userEvent.click(button);
    const question = await screen.findByRole('alertdialog', { name: copy.spaces.leaveWordsTitle });
    expect(document.activeElement).toBe(within(question).getByRole('button', { name: 'Cancel' }));
    await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    await settle();
    expect([signsOut(), kept().length]).toEqual([0, 1]);

    await userEvent.click(button);
    await userEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: copy.app.signOut }));
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
    expect(signsOut()).toBe(1);
    pageGone();

    [lost, signedIn] = [false, true];
    renderAt(`/projects/${projectId}`, { askSession: true });
    const again = await screen.findByRole('textbox', { name: 'Research question' });
    lost = true;
    fireEvent.change(again, { target: { value: 'Who proposed it, and when?' } });
    await screen.findByRole('heading', { level: 1, name: title }, { timeout: 3000 });
    await userEvent.click(screen.getByRole('button', { name: 'Copy: Your text' }));
    await userEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(2));
    expect(signsOut()).toBe(2);
  });

  it.each([
    ['a tag’s new name, in its dialog', '/settings/tags', 'Tag name', `PATCH ${space}/tags/${missiles}`],
    ['a scope’s, on its page', `/browse/scopes/${projectId}/edit`, 'Name', `PATCH ${space}/volume-scopes/${projectId}`],
  ])('keeps %s', async (_what, address, field, change) => {
    let lost = false;
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }),
      [`${space}/volume-scopes/${projectId}`]: { id: projectId, name: 'Missiles', volumeIds: [], version: { number: 1, changedAt: null } },
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      [change]: gone,
    });
    renderAt(address, { askSession: true });
    if (address === '/settings/tags') fireEvent.click(await screen.findByRole('button', { name: /^Missiles/ }));
    const name = (await screen.findByRole('textbox', { name: field })) as HTMLInputElement;
    lost = true;
    await userEvent.type(name, ', sent{Enter}');
    await screen.findByRole('heading', { level: 1, name: title });
    expect(kept()).toEqual([['Your text', 'Missiles, sent', true]]);
    expect(document.querySelector('dialog')).toBeNull();
  });

  it('keeps nothing of a field that was only come to, or whose words are saved', async () => {
    let lost = false;
    let held = project;
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }),
      [`${space}/projects/${projectId}/home`]: () => (lost ? gone : { ...home, project: held }),
      [`PATCH ${space}/projects/${projectId}`]: (_: URL, init?: RequestInit) => (held = { ...held, ...(JSON.parse(String(init!.body)) as object) }),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = (await screen.findByRole('textbox', { name: 'Research question' })) as HTMLTextAreaElement;
    act(() => field.focus());
    expect(field.dataset['unsaved']).toBe('false');
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    expect(field.dataset['unsaved']).toBe('true');
    await waitFor(() => expect(field.dataset['unsaved']).toBe('false'), { timeout: 3000 });
    lost = true;
    cameBack();
    await screen.findByRole('heading', { level: 1, name: title });
    expect(kept()).toEqual([]);
    expect(screen.queryByText(copy.spaces.goneWordsBody)).toBeNull();
    expect(asksFirst()).toBe(false);
  });

  it('keeps nothing of what was typed to be looked for, and a name of the reader’s own only until it is saved', async () => {
    let lost = false;
    let who = eli;
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }),
      '/api/v1/me': () => who,
      'PATCH /api/v1/me': (_: URL, init?: RequestInit) => (who = { ...who, ...(JSON.parse(String(init!.body)) as { displayName: string }) }),
    });
    const lose = async () => {
      lost = true;
      cameBack();
      await screen.findByRole('heading', { level: 1, name: title });
    };
    const start = async (address: string, label: string) => {
      cleanup();
      vi.mocked(Date.now).mockRestore?.();
      lost = false;
      renderAt(address, { askSession: true });
      return screen.findByRole<HTMLInputElement>('textbox', { name: label });
    };
    await userEvent.type(await start('/lookup', copy.lookup.pasteHeader), 'FRUS, 1961–1963, vol. VI, doc. 1');
    await lose();
    expect(kept()).toEqual([]);

    await userEvent.type(await start('/settings/account', copy.account.field), ' Voss');
    await userEvent.click(screen.getByRole('button', { name: copy.account.save }));
    expect(await screen.findByText(copy.account.saved('Eli Voss'))).toBeTruthy();
    await lose();
    expect(kept()).toEqual([]);

    await userEvent.type(await start('/settings/account', copy.account.field), ', at home');
    await lose();
    expect(kept()).toEqual([['Your text', 'Eli Voss, at home', true]]);
  });

  it('asks no more after a job the team had, or for its leads', async () => {
    const id = 'E0000000-0000-4000-8000-000000000000';
    let lost = false;
    const fetch = stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [{ ...desk, role: 'manager' }] }),
      [`${space}/export/contents`]: () => (lost ? gone : exportContents({ ResearchNote: 2 })),
      [`${space}/notes`]: () => (lost ? gone : { total: 2, limit: 1, offset: 0, items: [] }),
      [`POST ${space}/import`]: { id, state: 'queued', formatVersion: 8, report: null, problem: null },
      [`${space}/import/${id}`]: () => (lost ? gone : { id, state: 'running', formatVersion: 8, report: null, problem: null }),
      [`${space}/projects/${projectId}/home`]: () => (lost ? gone : { ...home, leadsRefresh: { id, state: 'running' } }),
    });
    const askedOf = (path: string) => asked(fetch).filter((request) => request.path === `${space}/${path}`).length;
    renderAt('/settings/data', { askSession: true });
    const section = within(await screen.findByRole('region', { name: copy.dataSettings.importTitle }));
    await userEvent.upload(section.getByLabelText('Export file'), new File(['{}'], 'desk.json', { type: 'application/json' }));
    await userEvent.click(section.getByRole('button', { name: 'Import' }));
    await waitFor(() => expect(askedOf(`import/${id}`)).toBeGreaterThan(1), { timeout: 3000 });
    lost = true;
    await screen.findByRole('heading', { level: 1, name: title }, { timeout: 3000 });
    const imports = askedOf(`import/${id}`);
    await settle(1_200);
    expect(askedOf(`import/${id}`)).toBe(imports);
    cleanup();

    lost = false;
    renderAt(`/projects/${projectId}`, { askSession: true });
    await screen.findByRole('textbox', { name: 'Research question' });
    await waitFor(() => expect(askedOf(`projects/${projectId}/home`)).toBeGreaterThan(1), { timeout: 4000 });
    lost = true;
    await screen.findByRole('heading', { level: 1, name: title }, { timeout: 4000 });
    const homes = askedOf(`projects/${projectId}/home`);
    await settle(2_500);
    expect(askedOf(`projects/${projectId}/home`)).toBe(homes);
  }, 20_000);

  it('is found out by a page in view within a minute, though nothing on it is asked for', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    try {
      let lost = false;
      const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }) });
      renderAt('/settings/tags', { askSession: true });
      await screen.findByRole('button', { name: /^Missiles/ });
      lost = true;
      const lists = () => asked(fetch).filter(({ path }) => path === '/api/v1/me/spaces').length;
      expect(lists()).toBe(1);
      // Nor does one ask while its tab is hidden.
      const seen = vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('hidden');
      await act(() => vi.advanceTimersByTimeAsync(180_000));
      expect(lists()).toBe(1);
      seen.mockRestore();
      await act(() => vi.advanceTimersByTimeAsync(60_000));
      expect(lists()).toBe(2);
      expect(await screen.findByRole('heading', { level: 1, name: title })).toBeTruthy();
      // And it asks no more.
      await act(() => vi.advanceTimersByTimeAsync(180_000));
      expect(lists()).toBe(2);
    } finally {
      vi.useRealTimers();
    }
  });

  it('is found out before a page the browser kept whole is drawn again', async () => {
    let lost = false;
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }), [`${space}/tags`]: () => (lost ? gone : answers[`${space}/tags`]) });
    renderAt('/settings/tags', { askSession: true });
    const tag = await screen.findByRole('button', { name: /^Missiles/ });
    const page = (type: 'pagehide' | 'pageshow') => act(async () => void window.dispatchEvent(Object.assign(new Event(type), { persisted: true })));
    act(() => tag.focus());
    await page('pagehide');
    expect(document.documentElement.classList.contains('undrawn')).toBe(true);
    lost = true;
    const drawnWith: string[] = [];
    const watch = new MutationObserver(() => {
      if (!document.documentElement.classList.contains('undrawn')) drawnWith.push(document.body.textContent);
    });
    watch.observe(document.documentElement, { attributes: true });
    const before = fetch.mock.calls.length;
    await page('pageshow');
    await waitFor(() => expect(document.documentElement.classList.contains('undrawn')).toBe(false));
    watch.disconnect();
    // Whose teams they are is said, since someone else may have signed in just then.
    const lists = fetch.mock.calls.slice(before).filter(([url]) => String(url) === '/api/v1/me/spaces');
    expect(new Set(lists.map(([, init]) => readerNamed(init)))).toEqual(new Set(['eli']));
    expect(drawnWith).toHaveLength(1);
    expect(drawnWith[0]).toContain(title);
    expect(drawnWith[0]).not.toContain('Missiles');
    expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1 }));
    // What it showed was asked for again at once, and of the team nothing since.
    const ofTheTeam = () => asked(fetch).slice(before).filter(({ path, space: named }) => named !== null || path.startsWith('/api/v1/spaces'));
    expect(ofTheTeam().map(({ path }) => path)).toEqual([`${space}/projects`, `${space}/tags`]);
    await settle();
    expect(ofTheTeam()).toHaveLength(2);
  });

  it('is not taken back for what was asked of it before the page last went, however late that is answered', async () => {
    const late = gate();
    let spaces: () => unknown = () => ({ spaces: [desk] });
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => spaces() });
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    const lists = () => asked(fetch).filter(({ path }) => path === '/api/v1/me/spaces').length;
    const page = (type: 'pagehide' | 'pageshow') => act(async () => void window.dispatchEvent(Object.assign(new Event(type), { persisted: true })));
    await page('pagehide');
    spaces = () => late.opened.then(() => ({ spaces: [desk] }));
    await page('pageshow');
    await waitFor(() => expect(lists()).toBeGreaterThan(1));
    await page('pagehide');
    spaces = () => ({ spaces: [] });
    await page('pageshow');
    expect(await screen.findByRole('heading', { level: 1, name: title })).toBeTruthy();
    await act(async () => late.open());
    await settle();
    expect(client.getQueryData(spacesQuery.queryKey)).toEqual({ teams: [] });
  });

  it('is opened anew by whoever is added back, and this page keeps what they were writing until then', async () => {
    let lost = false;
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }), [`PATCH ${space}/projects/${projectId}`]: gone });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    lost = true;
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await screen.findByRole('heading', { level: 1, name: title }, { timeout: 3000 });
    lost = false;
    cameBack();
    fireEvent.click(await screen.findByRole('button', { name: copy.spaces.choose }));
    expect(screen.getByRole('heading', { level: 1 }).textContent).toBe(title);
    expect(kept()).toEqual([['Your text', 'Who proposed it, and when?', true]]);
    const items = screen.getAllByRole('menuitemradio');
    expect(items.map((item) => [item.textContent, item.getAttribute('aria-checked')])).toEqual([[copy.spaces.own, 'false'], ['Cuba DeskEditor', 'false']]);
    fireEvent.click(items[1]!);
    await waitFor(() => expect(vi.mocked(browser.open).mock.calls).toEqual([[`/teams/${cuba}/research`]]));
  });

  it('shows whoever signs in next none of it', async () => {
    let session = { auth: 'local', signedIn: true };
    let who = eli;
    const fetch = stubServer({
      ...answers,
      '/api/v1/auth/session': () => session,
      '/api/v1/me': () => who,
      '/api/v1/me/spaces': () => ({ spaces: who === eli ? [desk] : [] }),
      'POST /api/v1/auth/sign-out': () => {
        session = { auth: 'local', signedIn: false };
        return null;
      },
      'POST /api/v1/auth/sign-in': () => {
        who = { ...eli, userId: 'nell', displayName: 'Nell' };
        session = { auth: 'local', signedIn: true };
        return who;
      },
    });
    const page = await nextPage();
    page.renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    fireEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
    await waitFor(() => expect(page.reload).toHaveBeenCalledTimes(1));
    (await nextPage()).renderAt('/settings/tags', { askSession: true });
    fireEvent.change(await screen.findByLabelText(copy.signIn.name), { target: { value: 'nell' } });
    expect(document.querySelector('.space-switcher')).toBeNull();
    fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
    const before = fetch.mock.calls.length;
    fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
    await waitFor(() => expect(screen.getByRole('heading', { level: 1 }).textContent).toBe(copy.spaces.absentTitle));
    await settle();
    expect(screen.queryByText(/Missiles/)).toBeNull();
    expect(asked(fetch).slice(before).filter(({ path, space: named }) => named !== null || path.startsWith('/api/v1/spaces'))).toEqual([]);
  });
});

describe.each([
  ['with an account', { auth: 'local' }],
  ['through a proxy', { auth: 'header' }],
  ['through a proxy that passes on nothing of whose page asks', { auth: 'header', unheard: true }],
] as const)('a team’s page while someone else, who isn’t in the team, is at the browser, where people sign in %s', (_how, how) => {
  const line = () => screen.queryByText(copy.whosePage.changed('Eli'));
  /** Eli's page of the team's, with the server's answers for whoever is there, who is in the team or not. */
  async function opened(more: Parameters<typeof stubServer>[0] = {}) {
    const theirs = new Set(['eli']);
    const inTeam = () => theirs.has(server.at.who?.userId ?? '');
    const ofTeam = Object.fromEntries(Object.entries({ ...answers, ...more }).filter(([key]) => key.includes(space)).map(([key, answer]) => [key, () => (inTeam() ? answer : gone)]));
    const server = sharedBrowser({ '/api/v1/me/preferences': preferences, ...ofTeam, '/api/v1/me/spaces': () => ({ spaces: inTeam() ? [desk] : [] }) }, how);
    const page = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole<HTMLTextAreaElement>('textbox', { name: 'Research question' });
    const lists = () => asked(server.fetch).filter(({ path }) => path === '/api/v1/me/spaces').length;
    return { ...server, ...page, theirs, field, lists };
  }

  it('is their reader’s still, for all that is asked again by itself, and shows the team’s once they are back', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    try {
      const { at, field, lists } = await opened();
      expect(lists()).toBe(1);
      at.who = vida;
      await act(() => vi.advanceTimersByTimeAsync(60_000));
      await waitFor(() => expect(line()).not.toBeNull());
      const before = lists();
      await act(() => vi.advanceTimersByTimeAsync(180_000));
      // With an account the first asking says so, refused; and behind a proxy the page asks who is there first.
      expect([before, lists()]).toEqual(how.auth === 'local' ? [2, 2] : [1, 1]);
      expect(field.isConnected).toBe(true);
      expect(screen.queryByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') })).toBeNull();
      at.who = eli;
      act(() => void window.dispatchEvent(new Event('focus')));
      await waitFor(() => expect(line()).toBeNull());
      expect(field.isConnected).toBe(true);
      expect(lists()).toBe(before + 1);
    } finally {
      vi.useRealTimers();
    }
  });

  it('is so while a record of the team’s that couldn’t be read is asked for again, which it is for them alone', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    try {
      const { at, field } = await opened();
      const answers = globalThis.fetch as (url: string, init?: RequestInit) => Promise<Response>;
      let up = false;
      const askedBy: string[] = [];
      vi.stubGlobal('fetch', async (url: string, init?: RequestInit) => {
        if (!url.endsWith(`/projects/${projectId}/home`)) return answers(url, init);
        askedBy.push(at.who!.userId);
        return up ? answers(url, init) : new Response('{}', { status: 503, headers: { 'content-type': 'application/problem+json' } });
      });
      await act(() => vi.advanceTimersByTimeAsync(40_000));
      act(() => void document.dispatchEvent(new Event('visibilitychange')));
      await waitFor(() => expect(askedBy).toEqual(['eli']));
      up = true;
      at.who = vida;
      await act(() => vi.advanceTimersByTimeAsync(10_000));
      await waitFor(() => expect(line()).not.toBeNull());
      await act(() => vi.advanceTimersByTimeAsync(60_000));
      // With an account the server refuses it; and behind a proxy it isn't asked for.
      expect(askedBy).toEqual(how.auth === 'local' ? ['eli', 'vida'] : ['eli']);
      expect(field.isConnected).toBe(true);
      expect(screen.queryByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') })).toBeNull();
      at.who = eli;
      act(() => void window.dispatchEvent(new Event('focus')));
      await waitFor(() => expect(line()).toBeNull());
      await waitFor(() => expect(askedBy.at(-1)).toBe('eli'));
      expect(field.isConnected).toBe(true);
    } finally {
      vi.useRealTimers();
    }
  });

  it('is so though a change on it is refused for the team, and says so of the team once its reader, taken out of it meanwhile, is back', async () => {
    const { at, theirs, field } = await opened({ [`PATCH ${space}/projects/${projectId}`]: project });
    at.who = vida;
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await waitFor(() => expect(line()).not.toBeNull(), { timeout: 3000 });
    await settle(200);
    expect(field.isConnected && field.value).toBe('Who proposed it, and when?');
    expect(screen.queryByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') })).toBeNull();
    at.who = eli;
    theirs.clear();
    act(() => void window.dispatchEvent(new Event('focus')));
    expect(await screen.findByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') })).toBeTruthy();
    expect(line()).toBeNull();
  });
});

describe('words still to be saved', () => {
  it('are held no more once no one is signed in, for whoever signs in next', async () => {
    let signedIn = true;
    stubServer({
      ...answers,
      '/api/v1/auth/session': () => ({ auth: 'local', signedIn }),
      [`PATCH ${space}/projects/${projectId}`]: new ProblemAnswer(503, 'USER_STORE_BUSY', 'The server is busy.'),
    });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
    await act(() => router.navigate({ to: '/settings/tags' }));
    await settle();
    expect(wordsLeft()).toEqual(['Who proposed it, and when?']);
    // Signed out in another tab, which the page finds as it is come back to: a sign-out on it has it loaded anew.
    signedIn = false;
    cameBack();
    expect(await screen.findByLabelText(copy.signIn.name)).toBeTruthy();
    expect(wordsLeft()).toEqual([]);
  });

  describe.each(['local', 'header'] as const)('where people sign in, auth %s', (auth) => {
    const typedThere = 'Who proposed it, and when?';
    beforeEach(ownClock);
    afterEach(() => {
      pageGone();
      theirClock();
    });
    /** Eli's page of the team's, and a way for him to go to another window, and to come back a moment later or once its lists are out of date. */
    async function opened(more: Parameters<typeof stubServer>[0] = {}) {
      const team = { role: 'editor' };
      const server = sharedBrowser({ ...answers, '/api/v1/auth/session': { auth, signedIn: true }, '/api/v1/me': () => ({ ...server.at.who!, auth }), '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role: team.role }] }), ...more }, { auth });
      const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
      const field = await screen.findByRole<HTMLTextAreaElement>('textbox', { name: 'Research question' });
      await passes(100);
      const types = async () => {
        act(() => field.focus());
        fireEvent.change(field, { target: { value: typedThere } });
        await passes(700);
      };
      const leaves = async () => {
        const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
        act(() => void window.dispatchEvent(new Event('blur')));
        await passes(100);
        focused.mockRestore();
      };
      const comesBack = async (after = 0) => {
        await passes(after);
        act(() => void window.dispatchEvent(new Event('focus')));
        await passes(300);
      };
      return { ...server, team, router, types, leaves, comesBack };
    }
    const offered = () => screen.queryAllByRole<HTMLTextAreaElement>('textbox', { name: 'Your text' }).map(({ value }) => value);

    it('are offered to no one, typed by someone else while the server was out of reach, in a field that has gone since', async () => {
      const { team, router, types, leaves, comesBack, fetch } = await opened();
      await leaves();
      vi.stubGlobal('fetch', () => Promise.reject(new TypeError('Failed to fetch')));
      await comesBack();
      await types();
      await act(() => router.navigate({ to: '/settings/tags' }));
      await passes(200);
      expect(wordsLeft()).toEqual([typedThere]);
      await leaves();
      // Its reader is back, and is an editor no longer.
      if (auth === 'local') countedElsewhere();
      vi.stubGlobal('fetch', fetch);
      team.role = 'viewer';
      await comesBack(61_000);
      expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
      expect([offered(), wordsLeft()]).toEqual([[], []]);
    });

    it('are their reader’s to copy, refused for their role in the team, though they went to another window before they left the field', async () => {
      const { team, router, types, leaves, comesBack } = await opened({ [`PATCH ${space}/projects/${projectId}`]: () => (team.role === 'editor' ? project : new ProblemAnswer(403, 'ROLE_REQUIRED', 'You are a viewer.', { teamRole: { held: 'viewer', needed: 'editor' } })) });
      team.role = 'viewer';
      await types();
      expect(await screen.findByText(copy.spaces.viewersOnly('Cuba Desk'))).toBeTruthy();
      await leaves();
      await comesBack();
      await act(() => router.navigate({ to: '/settings/tags' }));
      await passes(200);
      expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
      expect(offered()).toEqual([typedThere]);
      expect(said()).not.toContain(copy.whosePage.goneTyped);
    });
  });
});

describe('a role changed while a page is open', () => {
  /** The server's refusal of a change that needs an editor, from someone made a viewer since. */
  const needsEditor = new ProblemAnswer(403, 'ROLE_REQUIRED', 'You are a viewer in this team, and this needs an editor.', { teamRole: { held: 'viewer', needed: 'editor' } });
  const question = () => screen.queryByRole<HTMLTextAreaElement>('textbox', { name: 'Research question' });
  /** The page knows of the role that it holds back from its screens: its header says that the reader only views. */
  const knows = async () => {
    expect(await within(screen.getByRole('banner')).findByText(copy.spaces.viewer.mark)).toBeTruthy();
    await settle(600);
    expect(screen.queryByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeNull();
  };

  it('offers nothing of a team’s before it is known', () => {
    const client = new QueryClient();
    const { result } = renderHook(() => ({ role: useRole(), editor: useEditorClient(), manager: useManagerClient() }), {
      wrapper: ({ children }) => <QueryClientProvider client={client}>{children}</QueryClientProvider>,
    });
    expect(result.current).toEqual({ role: 'viewer', editor: null, manager: null });
  });

  it('takes an editor’s controls from a viewer, and says why over the screen until they go to another', async () => {
    let role = 'editor';
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }) });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    expect(screen.queryByText(copy.spaces.viewer.mark)).toBeNull();
    expect(screen.queryByText(copy.spaces.roleNow.editor('Cuba Desk'))).toBeNull();
    act(() => field.focus());
    role = 'viewer';
    cameBack();
    const told = await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'));
    expect(told.closest('[role="status"]')).toBeTruthy();
    expect(question()).toBeNull();
    expect(screen.getByText('Who proposed it?')).toBeTruthy();
    expect(within(screen.getByRole('banner')).getByText(copy.spaces.viewer.mark)).toBeTruthy();
    // The field had the focus, and the screen's heading has it now.
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1 })));
    await act(() => router.navigate({ to: '/settings/tags' }));
    expect(await screen.findByText(copy.spaces.viewer.tagsOrderFooter)).toBeTruthy();
    expect(screen.queryByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeNull();

    // And gives them back.
    role = 'editor';
    cameBack(200_000);
    expect(await screen.findByText(copy.spaces.roleNow.editor('Cuba Desk'))).toBeTruthy();
    expect(screen.queryByText(copy.spaces.viewer.mark)).toBeNull();
    expect(screen.queryByText(copy.spaces.viewer.tagsOrderFooter)).toBeNull();
  });

  it('is said still where the page only an editor has gives way to the one a viewer reads', async () => {
    let role = 'editor';
    const scope = { id: blockade, name: 'Kennedy', volumeIds: ['frus1961-63v06'] };
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }), '/api/v1/volumes': { total: 0, items: [] }, [`${space}/volume-scopes/${blockade}`]: scope });
    const { router } = renderAt(`/browse/scopes/${blockade}/edit`, { askSession: true });
    await screen.findByRole('textbox', { name: copy.scopes.nameHeader });
    role = 'viewer';
    cameBack();
    expect(await screen.findByRole('heading', { level: 1, name: 'Kennedy' })).toBeTruthy();
    expect(screen.getByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    // A volume of the scope that the catalog doesn't list is named, where an editor would find it by editing.
    expect(screen.getByText(/Volume ID: frus1961-63v06\./)).toBeTruthy();
    await act(() => router.navigate({ to: '/settings/tags' }));
    await screen.findByText(copy.spaces.viewer.tagsOrderFooter);
    expect(screen.queryByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeNull();
  });

  it('is found out by a change that is refused, which says so by the team’s name, and leaves what was typed to be copied', async () => {
    let role = 'editor';
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }), [`PATCH ${space}/projects/${projectId}`]: needsEditor });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = (await screen.findByRole('textbox', { name: 'Research question' })) as HTMLTextAreaElement;
    role = 'viewer';
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    expect(await screen.findByText(copy.spaces.viewersOnly('Cuba Desk'), {}, { timeout: 3000 })).toBeTruthy();
    // The header says it at once, and the field stays with what it holds.
    expect(await within(screen.getByRole('banner')).findByText(copy.spaces.viewer.mark)).toBeTruthy();
    await settle(600);
    expect(question()).toBe(field);
    expect(field.value).toBe('Who proposed it, and when?');
    expect(asked(fetch).filter(({ path }) => path === '/api/v1/me/spaces')).toHaveLength(2);
    // Put back as it was, it holds nothing, and the screen is a viewer's.
    fireEvent.change(field, { target: { value: 'Who proposed it?' } });
    await waitFor(() => expect(question()).toBeNull(), { timeout: 3000 });
    expect(screen.getByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    await act(() => router.navigate({ to: '/settings/tags' }));
    expect(await screen.findByText(copy.spaces.viewer.tagsOrderFooter)).toBeTruthy();
  });

  it('offers the words of a field that went before they were refused, under the line that says why, until they go on', async () => {
    let role = 'editor';
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }), [`PATCH ${space}/projects/${projectId}`]: needsEditor });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    role = 'viewer';
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await act(() => router.navigate({ to: '/settings/tags' }));
    const told = await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'));
    const words = within(told.closest<HTMLElement>('[role="status"]')!).getByText(copy.spaces.roleWords);
    expect(words).toBeTruthy();
    const text = screen.getByRole<HTMLTextAreaElement>('textbox', { name: 'Your text' });
    expect([text.value, text.readOnly]).toEqual(['Who proposed it, and when?', true]);
    // It is a viewer's page otherwise, and what is on it stands.
    expect(await screen.findByText(copy.spaces.viewer.tagsOrderFooter)).toBeTruthy();
    expect(window.dispatchEvent(new Event('beforeunload', { cancelable: true }))).toBe(false);
    await act(() => router.navigate({ to: '/settings/projects' }));
    await waitFor(() => expect(screen.queryByText(copy.spaces.roleWords)).toBeNull());
    expect(screen.queryByRole('textbox', { name: 'Your text' })).toBeNull();
    expect(window.dispatchEvent(new Event('beforeunload', { cancelable: true }))).toBe(true);
    expect(asked(fetch).filter(({ method }) => method === 'PATCH')).toHaveLength(1);
  });

  it('offers them there alone where they were refused for something else, before their role changed', async () => {
    let role = 'editor';
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }),
      [`PATCH ${space}/projects/${projectId}`]: new ProblemAnswer(503, 'USER_STORE_BUSY', 'The server is busy.'),
    });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
    await act(() => router.navigate({ to: '/settings/tags' }));
    const line = () => screen.queryByRole('region', { name: copy.wordsLeft.region });
    await waitFor(() => expect(line()).toBeTruthy());
    role = 'viewer';
    cameBack();
    await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'));
    const texts = screen.getAllByRole<HTMLTextAreaElement>('textbox', { hidden: true }).filter((field) => field.readOnly);
    expect([line(), texts.map(({ value }) => value)]).toEqual([null, ['Who proposed it, and when?']]);
  });

  /** An editor's two texts, each of a field that has gone, refused together because they are a viewer now; and what is offered of them. */
  async function twoTexts() {
    const now = { role: 'editor', lost: false };
    const { opened, open } = gate();
    const taken: unknown[] = [];
    const answered = (record: object) => async (_: URL, init?: RequestInit) => {
      await opened;
      if (now.role === 'viewer') return needsEditor;
      const change = JSON.parse(String(init!.body)) as object;
      taken.push(change);
      return { ...record, ...change };
    };
    const kennedy = { id: blockade, name: 'Kennedy', volumeIds: [] };
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: now.lost ? [] : [{ ...desk, role: now.role }] }),
      '/api/v1/volumes': { total: 0, items: [] },
      [`${space}/volume-scopes/${blockade}`]: kennedy,
      [`PATCH ${space}/projects/${projectId}`]: answered(project),
      [`PATCH ${space}/volume-scopes/${blockade}`]: answered(kennedy),
    });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
    await act(() => router.navigate({ to: '/browse/scopes/$scopeId/edit', params: { scopeId: blockade } }));
    fireEvent.change(await screen.findByRole('textbox', { name: copy.scopes.nameHeader }), { target: { value: 'Kennedy, 1961' } });
    await act(() => router.navigate({ to: '/settings/tags' }));
    now.role = 'viewer';
    await act(async () => open());
    await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'));
    const offered = () => screen.queryAllByRole<HTMLTextAreaElement>('textbox').filter((field) => field.readOnly).map(({ value }) => value);
    expect(offered()).toEqual(['Who proposed it, and when?', 'Kennedy, 1961']);
    return { now, router, offered, taken };
  }

  it('sends those words again where the reader is an editor once more, a name too, but none that are copied', async () => {
    clipboard(async () => {});
    const { now, offered, taken } = await twoTexts();
    fireEvent.click(screen.getByRole('button', { name: 'Copy: Text 1 of 2' }));
    expect(await screen.findByText('Copied')).toBeTruthy();
    now.role = 'editor';
    cameBack();
    expect(await screen.findByText(copy.spaces.roleNow.editor('Cuba Desk'))).toBeTruthy();
    await waitFor(() => expect(taken).toEqual([{ name: 'Kennedy, 1961' }]));
    await settle();
    // Nothing is left of them, to be copied or told of.
    expect([offered(), wordsLeft(), screen.queryByText(copy.spaces.roleWords), screen.queryByRole('region', { name: copy.wordsLeft.region })]).toEqual([[], [], null, null]);
    expect(window.dispatchEvent(new Event('beforeunload', { cancelable: true }))).toBe(true);
  });

  it('offers those words again where the team is theirs no longer, but none that are copied', async () => {
    clipboard(async () => {});
    const { now, offered } = await twoTexts();
    fireEvent.click(screen.getByRole('button', { name: 'Copy: Text 1 of 2' }));
    expect(await screen.findByText('Copied')).toBeTruthy();
    now.lost = true;
    cameBack(200_000);
    expect(await screen.findByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') })).toBeTruthy();
    expect(offered()).toEqual(['Kennedy, 1961']);
  });

  it('offers them no more once the reader has gone on to another page, nor sends them', async () => {
    const { now, router, offered, taken } = await twoTexts();
    await act(() => router.navigate({ to: '/settings/projects' }));
    expect(offered()).toEqual([]);
    now.role = 'editor';
    cameBack();
    expect(await screen.findByText(copy.spaces.roleNow.editor('Cuba Desk'))).toBeTruthy();
    await settle();
    expect([offered(), taken]).toEqual([[], []]);
    now.lost = true;
    cameBack(200_000);
    expect(await screen.findByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') })).toBeTruthy();
    expect(offered()).toEqual([]);
  });

  const planId = 'F0000000-0000-4000-8000-000000000000';
  const plan = {
    id: planId,
    projectIds: [],
    deliverables: { includeLinks: true, includeTargets: true, includeInquiry: true, includeCitationCrib: false },
    tiers: [],
    documentCount: 0,
    indexedDocumentCount: 0,
    served: true,
    sections: [],
    storedTargets: [],
    documents: [],
    sparsity: null,
  };
  it.each([
    ['a plan’s name', `/visits/${planId}`, copy.visits.nameA11y, `${space}/visits/${planId}`, '', (name: string) => ({ ...plan, name, displayName: name })],
    ['a scope’s name', `/browse/scopes/${blockade}/edit`, copy.scopes.nameHeader, `${space}/volume-scopes/${blockade}`, '', (name: string) => ({ id: blockade, name, volumeIds: [] })],
    ['a research question', `/projects/${projectId}`, copy.projects.questionField, `${space}/projects/${projectId}`, '/home', (researchQuestion: string) => ({ ...project, researchQuestion })],
  ])('is followed where %s was saved, without the space typed at its end, and someone else has changed it since', async (_, address, label, path, read, record) => {
    let [role, words] = ['editor', 'Berlin'];
    const sends: string[] = [];
    stubServer({
      ...answers,
      '/api/v1/volumes': { total: 0, items: [] },
      '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }),
      [`${path}${read}`]: () => (read ? { ...home, project: record(words) } : record(words)),
      [`PATCH ${path}`]: (_: URL, init?: RequestInit) => {
        const typed = Object.values(JSON.parse(String(init!.body)) as Record<string, string>)[0]!;
        sends.push(typed);
        words = typed.trim();
        return record(words);
      },
    });
    renderAt(address, { askSession: true });
    const field = () => screen.getByRole<HTMLInputElement>('textbox', { name: label });
    await waitFor(() => expect(field().value).toBe('Berlin'));
    expect(field().dataset['unsaved']).toBe('false');
    fireEvent.change(field(), { target: { value: 'Vienna ' } });
    expect(field().dataset['unsaved']).toBe('true');
    fireEvent.blur(field());
    await waitFor(() => expect(field().dataset['unsaved']).toBe('false'));
    expect(sends).toHaveLength(1);
    // What the reader typed is saved, so that someone else's change takes the field, which leaving it doesn't undo.
    words = 'Laos';
    cameBack();
    await waitFor(() => expect(field().value).toBe('Laos'));
    fireEvent.focus(field());
    fireEvent.blur(field());
    await settle();
    expect(sends).toHaveLength(1);
    role = 'viewer';
    cameBack(200_000);
    expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    expect(screen.queryByRole('textbox', { name: label })).toBeNull();
  });

  it('lets the packet’s sheet close where it is the role that refuses its topic, whose words the page then offers', async () => {
    let role = 'editor';
    const visit = `${space}/visits/${planId}`;
    const documents = [{ key: 'frus1961-63v06/d10', volumeId: 'frus1961-63v06', documentId: 'd10', label: 'Document 10', includeSource: true, includeExternalRefs: false }];
    let refusal = new ProblemAnswer(503, 'USER_STORE_BUSY', 'The server is busy.');
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }),
      '/api/v1/pdf': { available: false },
      [visit]: { ...plan, name: 'Berlin', displayName: 'Berlin', inquiryText: 'What did Khrushchev want?', documents, documentCount: 1, indexedDocumentCount: 1 },
      [`${visit}/packet`]: { text: 'The packet', day: '2026-12-27', repository: null, repositories: [], drafts: [], topic: '', topicPlaceholder: '', researchQuestion: null, title: 'Berlin', fileName: 'b.pdf', textFileName: 'b.txt', deliverables: plan.deliverables },
      [`PATCH ${visit}`]: () => refusal,
    });
    renderAt(`/visits/${planId}`, { askSession: true });
    await userEvent.click(await screen.findByRole('button', { name: copy.visits.exportPacket }));
    const sheet = await screen.findByRole('dialog', { name: copy.visits.packetTitle });
    const topic = await within(sheet).findByRole('textbox', { name: copy.visits.packetTopicHeader });
    await userEvent.type(topic, ' And when?');
    await userEvent.click(within(sheet).getByRole('button', { name: 'Done' }));
    // For any other reason the sheet stays, with the words in their field.
    expect(await within(sheet).findByText('The server is busy.')).toBeTruthy();
    expect(screen.queryByRole('dialog')).toBe(sheet);
    [role, refusal] = ['viewer', needsEditor];
    await userEvent.click(within(sheet).getByRole('button', { name: 'Done' }));
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    expect(screen.getByRole<HTMLTextAreaElement>('textbox', { name: 'Your text' }).value).toBe('What did Khrushchev want? And when?');
  });

  it('waits for the answer to a change', async () => {
    let role = 'editor';
    const { opened, open } = gate();
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }),
      // A change of what is the reader's own there, which a viewer may make too.
      [`PUT ${space}/active-project`]: async () => {
        await opened;
        return { projectId };
      },
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    fireEvent.change(await screen.findByRole('combobox', { name: copy.projectPicker.a11y }), { target: { value: projectId } });
    role = 'viewer';
    cameBack();
    await knows();
    expect(question()).toBe(field);
    await act(async () => open());
    expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    expect(question()).toBeNull();
  });

  it('waits for a word that its field has yet to send', async () => {
    let role = 'editor';
    const scope = { id: blockade, name: 'Kennedy', volumeIds: [] };
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }), '/api/v1/volumes': { total: 0, items: [] }, [`${space}/volume-scopes/${blockade}`]: scope });
    renderAt(`/browse/scopes/${blockade}/edit`, { askSession: true });
    const field = await screen.findByRole<HTMLInputElement>('textbox', { name: copy.scopes.nameHeader });
    fireEvent.change(field, { target: { value: 'Kennedy, 1961' } });
    role = 'viewer';
    cameBack();
    await knows();
    expect(field.isConnected).toBe(true);
    expect(field.value).toBe('Kennedy, 1961');
    // Put back as it was, and left, it holds nothing.
    fireEvent.change(field, { target: { value: 'Kennedy' } });
    fireEvent.blur(field);
    expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    expect(screen.queryByRole('textbox', { name: copy.scopes.nameHeader })).toBeNull();
  });

  it('waits for a name typed in a form of the page, until it is cleared', async () => {
    let role = 'manager';
    const members = () => [
      { id: 'eli', displayName: 'Eli', role },
      { id: 'maren', displayName: 'Maren', role: 'manager' },
    ];
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }), [space]: () => ({ ...desk, role, members: members() }) });
    renderAt('/settings/members', { askSession: true });
    const name = await screen.findByRole<HTMLInputElement>('textbox', { name: 'Name' });
    await userEvent.type(name, 'vida');
    role = 'viewer';
    cameBack();
    await knows();
    expect([name.isConnected, name.value]).toEqual([true, 'vida']);
    await userEvent.clear(name);
    expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    expect(name.isConnected).toBe(false);
  });

  it('waits for a dialog that nothing has been typed in', async () => {
    let role = 'editor';
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }) });
    renderAt('/settings/tags', { askSession: true });
    fireEvent.click(await screen.findByRole('button', { name: /^Missiles/ }));
    const name = await screen.findByRole('textbox', { name: 'Tag name' });
    role = 'viewer';
    cameBack();
    await knows();
    expect(name.isConnected).toBe(true);
    fireEvent.click(within(screen.getByRole('dialog')).getByRole('button', { name: 'Cancel' }));
    expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    expect(screen.queryByRole('button', { name: /^Missiles/ })).toBeNull();
  });

  it('waits for a dialog whose words were refused', async () => {
    let role = 'editor';
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces: [{ ...desk, role }] }), [`PATCH ${space}/tags/${missiles}`]: needsEditor });
    renderAt('/settings/tags', { askSession: true });
    fireEvent.click(await screen.findByRole('button', { name: /^Missiles/ }));
    const name = (await screen.findByRole('textbox', { name: 'Tag name' })) as HTMLInputElement;
    role = 'viewer';
    await userEvent.type(name, ', sent{Enter}');
    expect(await screen.findByText(copy.spaces.viewersOnly('Cuba Desk'))).toBeTruthy();
    await settle(600);
    expect(name.value).toBe('Missiles, sent');
    expect(screen.queryByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeNull();
    fireEvent.click(within(screen.getByRole('dialog')).getByRole('button', { name: 'Cancel' }));
    expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();
    expect(screen.queryByRole('button', { name: /^Missiles/ })).toBeNull();
  });

  it('says that a manager is needed, where one was', () => {
    expect(new ApiError(403, { code: 'ROLE_REQUIRED', teamRole: { held: 'editor', needed: 'manager' } } as Problem).message).toBe('Only a manager of Cuba Desk can do this.');
    // The server's own roles, an admin's and a curator's, have the server's sentence.
    expect(new ApiError(403, { code: 'ROLE_REQUIRED', detail: 'This needs an admin.' } as Problem).message).toBe('This needs an admin.');
  });
});

describe('Settings in a team’s space', () => {
  const panes = async () => within(await screen.findByRole('navigation', { name: copy.settings.panes }));

  it('are two lists, the team’s by its name and the reader’s', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const lists = (await panes()).getAllByRole('list');
    expect(lists.map((list) => [document.getElementById(list.getAttribute('aria-labelledby')!)!.textContent, within(list).getAllByRole('link').map((link) => link.textContent)])).toEqual([
      ['Cuba Desk', ['Members', 'Tags', 'Projects', 'Data']],
      ['Yours in Every Space', ['Research Sessions', 'Reading', 'Word Cloud', 'Account', 'Keys']],
    ]);
  });

  it('give a member the team’s notes, and a manager its export and an import, with nothing of anyone’s own', async () => {
    for (const role of ['viewer', 'editor', 'manager']) {
      const fetch = stubServer({
        ...answers,
        '/api/v1/me/spaces': { spaces: [{ ...desk, role }] },
        [`${space}/export/contents`]: role === 'manager' ? exportContents({ ResearchNote: 2 }) : new ProblemAnswer(403, 'ROLE_REQUIRED', 'This needs a manager.'),
        [`${space}/notes`]: { total: 2, limit: 1, offset: 0, items: [] },
      });
      renderAt('/settings/data', { askSession: true });
      const notes = await screen.findByRole('link', { name: 'Export Notes as Markdown (2)' });
      expect(notes.getAttribute('href')).toBe(`${space}/notes/export`);
      await settle();
      const manages = role === 'manager';
      expect(asked(fetch).some(({ path }) => path === `${space}/export/contents`), role).toBe(manages);
      expect(screen.queryByText(copy.spaces.managersData) === null, role).toBe(manages);
      expect(screen.queryAllByRole('button', { name: copy.dataSettings.exportJSON }), role).toHaveLength(manages ? 1 : 0);
      expect(screen.queryAllByRole('heading', { name: copy.dataSettings.importTitle }), role).toHaveLength(manages ? 1 : 0);
      expect(screen.queryByRole('alert'), role).toBeNull();
      if (manages) {
        const rows = within(screen.getByRole('table')).getAllByRole('rowheader').map((row) => row.textContent);
        expect(rows).toContain('Research Notes');
        for (const own of ['Documents Visited', 'Searches Executed', 'Collections Exported', 'Synced Settings', 'Person Corrections']) expect(rows).not.toContain(own);
        expect(screen.getByText(copy.dataSettings.teamJSONFooter)).toBeTruthy();
        expect(screen.getByText(copy.dataSettings.teamNoSummaries)).toBeTruthy();
      }
      // The reader's own query log and feedback are where they were, in their own space.
      expect(screen.queryByText(copy.dataSettings.appendixAction)).toBeNull();
      expect(screen.queryByText(copy.semanticFeedback.title)).toBeNull();
      expect(screen.getByRole('link', { name: copy.spaces.toOwnData }).getAttribute('href')).toBe('/settings/data');
      expect(asked(fetch).some(({ path }) => path.startsWith('/api/v1/me/semantic-feedback') || path.startsWith('/api/v1/me/history')), role).toBe(false);
      cleanup();
    }
  });

  it('say what an import into the team left out, in the server’s words', async () => {
    const id = 'E0000000-0000-4000-8000-000000000000';
    const detail = 'The file’s 3 documents visited are a person’s own, so they were left out of the team.';
    const fetch = stubServer({
      ...answers,
      '/api/v1/me/spaces': { spaces: [{ ...desk, role: 'manager' }] },
      [`${space}/export/contents`]: exportContents({ ResearchNote: 2 }),
      [`${space}/notes`]: { total: 2, limit: 1, offset: 0, items: [] },
      [`POST ${space}/import`]: { id, state: 'queued', formatVersion: 8, report: null, problem: null },
      [`${space}/import/${id}`]: { id, state: 'succeeded', formatVersion: 8, report: null, problem: null, leftOut: { detail } },
    });
    renderAt('/settings/data', { askSession: true });
    const section = within(await screen.findByRole('region', { name: copy.dataSettings.importTitle }));
    expect(section.getByText(copy.dataSettings.teamImportLead)).toBeTruthy();
    expect(section.queryByText(detail)).toBeNull();
    await userEvent.upload(section.getByLabelText('Export file'), new File(['{}'], 'desk.json', { type: 'application/json' }));
    await userEvent.click(section.getByRole('button', { name: 'Import' }));
    expect(await section.findByText(detail, undefined, { timeout: 3000 })).toBeTruthy();
    expect(asked(fetch).filter(({ path }) => path.includes('/import')).every(({ path }) => path.startsWith(`${space}/import`))).toBe(true);
  });

  it('keep the order the reader gave their own tags when they move one of the team’s', async () => {
    const fetch = stubServer({
      ...answers,
      '/api/v1/me/preferences': { ...preferences, tagOrder: [mine, blockade.toLowerCase()] },
      'PATCH /api/v1/me/preferences': (_: URL, init?: RequestInit) => ({ ...preferences, ...(JSON.parse(String(init!.body)) as object) }),
    });
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    fireEvent.click(screen.getByRole('button', { name: copy.listOrder.moveLabel(copy.listOrder.moveToTop, 'Missiles') }));
    await waitFor(() => expect(asked(fetch).filter(({ method }) => method === 'PATCH')).toEqual([
      { method: 'PATCH', path: '/api/v1/me/preferences', space: null, body: { tagOrder: [missiles, blockade, mine] } },
    ]));
  });
});

describe('what is every member’s, in a team’s space', () => {
  it('is called the team’s where it is sent out, and where the app says Yours', async () => {
    expect(summaryLabel({ authorship: 'userWritten' })).toBe('The team’s');
    expect(headnoteChipText({ kind: 'yours' })).toBe('The team’s');
    const collection = 'C0110000-0000-4000-8000-000000000001';
    stubServer({
      ...answers,
      '/api/v1/pdf': { configured: false },
      '/api/v1/me/secrets': { secrets: [{ name: 'nara', set: false }, { name: 'zotero', set: true, updatedAt: '2026-11-14T00:00:00.000Z' }], instance: [] },
      [`${space}/collections/${collection}/export-sentences`]: { formats: [{ format: 'fruscollection', sentence: 'An editable copy of this collection.' }] },
      [`${space}/collections/${collection}/excerpt-check`]: { hasFailures: false },
      [`${space}/collections/${collection}/zotero`]: {},
      [`${space}/volumes/frus1961-63v06/documents/d3/zotero`]: {},
    });
    renderWithClient(
      <>
        <CollectionExportSheet detail={{ id: collection, name: 'Berlin', takesHandAddedEntries: true, entries: [], documentCount: 1 } as unknown as CollectionDetail} onClose={() => {}} />
        <CiteZoteroSend volumeId="frus1961-63v06" documentId="d3" />
      </>,
    );
    fireEvent.click(await screen.findByText('.fruscollection'));
    expect(await screen.findByText('Include the team’s research notes')).toBeTruthy();
    expect(screen.getByText(/The team’s research notes stay private unless you include them above\.$/)).toBeTruthy();
    expect(await screen.findByText('Over the Zotero web API — carries the team’s tags & research notes.')).toBeTruthy();
    expect(await screen.findByText('Adds this document — with the team’s tags and research notes — straight to your Zotero library.')).toBeTruthy();
    expect(screen.queryByText(/my research notes|your (tags|research notes)/i)).toBeNull();
  });

  it('is called the team’s where a document’s date line in a collection prints under its title', async () => {
    const Inspector = asEditor(EntryInspector);
    const entry = { id: 'E2', kind: 'document', documentId: 'd1', volumeId: 'frus1961-63v06', dateLine: 'Moscow' };
    const collection = (titleOverride?: string) =>
      ({ id: 'C1', name: 'Berlin', bodyDepths: [], prompts: [], entries: [{ ...entry, titleOverride }] }) as unknown as CollectionDetail;
    stubServer({
      ...answers,
      [`${space}/collections/C1/entries/E2/inspector`]: { entryId: 'E2', kind: 'document', documentId: 'd1', volumeId: 'frus1961-63v06', notes: [], highlights: [], tags: [], follows: {}, followsHeadnote: false, excerpts: [] },
    });
    renderWithClient(<Inspector detail={collection('The first letter')} entryId="E2" onClose={() => {}} />);
    expect(await screen.findByText('Prints under the team’s title, above the words As published: and the volume’s own heading and dateline.')).toBeTruthy();
    cleanup();
    renderWithClient(<Inspector detail={collection()} entryId="E2" onClose={() => {}} />);
    expect(
      await screen.findByText('Not printed: a date line that the team sets prints only under a title of the team’s. Give the document a title to print it.'),
    ).toBeTruthy();
  });

  it('is deleted for everyone, as a saved search’s question says (S42a)', async () => {
    const id = 'E0000000-0000-4000-8000-000000000000';
    const search = { id, name: 'Quarantine', queryText: 'quarantine', search: { keywords: 'quarantine' }, notRecalled: [] };
    const smart = { id: 'C1', name: 'Ships', listName: 'Ships', documentCount: 0, countLine: '', isSmart: true, savedSearchId: id, projectIds: [] };
    let items = [search];
    const fetch = stubServer({
      ...answers,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      [`${space}/saved-searches`]: () => ({ total: items.length, items }),
      [`${space}/collections`]: { total: 1, items: [smart] },
      [`DELETE ${space}/saved-searches/${id}`]: () => {
        items = [];
        return null;
      },
    });
    renderAt('/search', { askSession: true });
    await userEvent.click(await screen.findByRole('button', { name: copy.savedSearches.open }));
    await userEvent.click(await screen.findByRole('button', { name: 'Delete Quarantine' }));
    const question = await screen.findByRole('alertdialog', { name: 'Delete “Quarantine”?' });
    expect(document.getElementById(question.getAttribute('aria-describedby')!)!.textContent).toBe(
      'The saved search is deleted for everyone in the team. The documents it finds are not. ' +
        'This search supplies the documents for the smart collection “Ships,” which will have none without it.',
    );
    await userEvent.click(within(question).getByRole('button', { name: 'Delete' }));
    expect(await screen.findByText(copy.savedSearches.emptyTitle)).toBeTruthy();
    expect(asked(fetch).filter(({ method }) => method === 'DELETE').map(({ path }) => path)).toEqual([`${space}/saved-searches/${id}`]);
  });
});

describe('what is the reader’s own, in a team’s space', () => {
  it('says so on the History page', async () => {
    stubServer({ ...answers, '/api/v1/me/history': { scope: 'all', limit: 500, documents: [], searches: [], exports: [], totalDocuments: 0, totalSearches: 0, totalExports: 0, projects: [], loggingEnabled: true } });
    renderAt('/research/history', { askSession: true });
    expect(await screen.findByText(copy.spaces.ownHistory)).toBeTruthy();
  });
});
