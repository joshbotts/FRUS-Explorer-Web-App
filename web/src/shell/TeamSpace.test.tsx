// The app in a team's space (PLAN's S39a): the header, the title and Settings say whose it is, every request goes to the
// team or names it but those for what is the reader's own, and what the browser keeps is the team's. An address of a team
// that isn't the reader's asks the team for nothing; and a team lost while its page is open says so, and takes nothing the
// reader was writing with it. This file's page is in the team's space from the first, as a page is for as long as it lives.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { CollectionDetail } from '../api/collections';
import type { ProjectHome } from '../api/research';
import type { Me } from '../api/types';
import { CiteZoteroSend } from '../cite/ZoteroSend';
import { CollectionExportSheet } from '../collections/CollectionExportSheet';
import { headnoteChipText } from '../collections/EntryInspector';
import { copy } from '../copy';
import { summaryLabel } from '../research/SummarySection';
import { exportContents, me, renderWithClient } from '../test/notes';
import { preferences } from '../test/research';
import { coverage, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { browser } from './leaving';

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
const settle = (time = 50) => act(() => new Promise<void>((done) => setTimeout(done, time)));

beforeEach(() => {
  vi.spyOn(browser, 'open').mockImplementation(() => {});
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

  it('keeps its last search and its lookup’s form apart from one’s own, in what the tab keeps', async () => {
    stubServer({ ...answers, [`POST ${space}/history/searches`]: { outcome: 'skipped' } });
    renderAt('/lookup', { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: copy.lookup.pasteHeader }), { target: { value: 'FRUS, 1961–1963, vol. VI, doc. 1' } });
    await settle();
    const keys = Object.keys(window.sessionStorage);
    expect(keys.length).toBeGreaterThan(0);
    for (const key of keys) expect(key.endsWith(`.${cuba}`), key).toBe(true);
  });
});

describe('a team lost while its page is open', () => {
  it('leaves what was being written on the page, says why it can’t be saved, and leads to one’s own space', async () => {
    let spaces = [desk];
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces }), [`PATCH ${space}/projects/${projectId}`]: gone });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = (await screen.findByRole('textbox', { name: 'Research question' })) as HTMLTextAreaElement;
    spaces = [];
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    const alert = await screen.findByText('You are no longer in Cuba Desk.', {}, { timeout: 3000 });
    expect(alert.closest('[role="alert"]')!.textContent).toContain(copy.spaces.goneBody);
    // The field says it too, by the team's name, where the server's sentence has its id.
    expect(screen.getByText(copy.spaces.refused('Cuba Desk'))).toBeTruthy();
    expect(screen.getByRole('textbox', { name: 'Research question' })).toBe(field);
    expect(field.value).toBe('Who proposed it, and when?');
    expect(within(alert.closest<HTMLElement>('[role="alert"]')!).getByRole('link', { name: copy.spaces.toOwn }).getAttribute('href')).toBe('/research');
    // The switcher says where the page still is, and offers the way out alone.
    fireEvent.click(screen.getByRole('button', { name: 'Team: Cuba Desk' }));
    expect(screen.getAllByRole('menuitemradio').map((item) => item.textContent)).toEqual([copy.spaces.own]);
    fireEvent.keyDown(document.activeElement!, { key: 'Escape' });
    // Another page of the team's is a page of a team the reader isn't in, and asks it for nothing.
    const before = fetch.mock.calls.length;
    await act(() => router.navigate({ to: '/settings/tags' }));
    expect((await screen.findByRole('heading', { level: 1 })).textContent).toBe(copy.spaces.absentTitle);
    await settle();
    expect(asked(fetch).slice(before).filter(({ method, path }) => method === 'GET' && path.startsWith('/api/v1/spaces'))).toEqual([]);
    // Nor is the page they left the team's again as they go back to it.
    act(() => router.history.back());
    await waitFor(() => expect(router.state.location.pathname).toBe(`/projects/${projectId}`));
    await settle();
    expect(screen.getByRole('heading', { level: 1 }).textContent).toBe(copy.spaces.absentTitle);
    expect(screen.queryByText('You are no longer in Cuba Desk.')).toBeNull();
    expect(asked(fetch).slice(before).filter(({ method, path }) => method === 'GET' && path.startsWith('/api/v1/spaces'))).toEqual([]);
  });

  it('asks no more after a job the team had, or for its leads, and says an import can be followed no more', async () => {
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
    expect(await screen.findByText('You are no longer in Cuba Desk.', {}, { timeout: 3000 })).toBeTruthy();
    expect(section.queryByText(copy.dataSettings.importRunning('desk.json'))).toBeNull();
    expect(section.getByRole('alert').textContent).toBe(`${copy.dataSettings.importLost('desk.json')} ${copy.spaces.refused('Cuba Desk')}`);
    const imports = askedOf(`import/${id}`);
    await settle(1_200);
    expect(askedOf(`import/${id}`)).toBe(imports);
    cleanup();

    lost = false;
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    await waitFor(() => expect(askedOf(`projects/${projectId}/home`)).toBeGreaterThan(1), { timeout: 4000 });
    lost = true;
    expect(await screen.findByText('You are no longer in Cuba Desk.', {}, { timeout: 4000 })).toBeTruthy();
    const homes = askedOf(`projects/${projectId}/home`);
    await settle(2_500);
    expect(askedOf(`projects/${projectId}/home`)).toBe(homes);
    expect(screen.getByRole('textbox', { name: 'Research question' })).toBe(field);
  }, 20_000);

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
    expect(await screen.findByText(copy.spaces.refused('Cuba Desk'))).toBeTruthy();
    expect(await screen.findByText('You are no longer in Cuba Desk.')).toBeTruthy();
    expect(screen.getByRole('textbox', { name: field })).toBe(name);
    expect(name.value).toBe('Missiles, sent');
  });

  it('leaves what the page had read on it when a read is refused, and says so once', async () => {
    let lost = false;
    const fetch = stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }),
      [`${space}/notes`]: () => (lost ? gone : { total: 2, limit: 1, offset: 0, items: [] }),
    });
    renderAt('/settings/data', { askSession: true });
    await screen.findByRole('link', { name: 'Export Notes as Markdown (2)' });
    lost = true;
    // The window come back to, whose lists are read again.
    act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    expect(await screen.findByText('You are no longer in Cuba Desk.')).toBeTruthy();
    await settle();
    expect(asked(fetch).filter(({ path }) => path === `${space}/notes`)).toHaveLength(2);
    expect(screen.getByRole('link', { name: 'Export Notes as Markdown (2)' })).toBeTruthy();
    expect(screen.getAllByRole('alert')).toHaveLength(1);
  });

  it('is the reader’s page again if they are added back before they leave it, with what they were writing', async () => {
    let lost = false;
    const saved: unknown[] = [];
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces: lost ? [] : [desk] }),
      [`PATCH ${space}/projects/${projectId}`]: (_: URL, init?: RequestInit) => {
        if (lost) return gone;
        const body = JSON.parse(String(init!.body)) as object;
        saved.push(body);
        return { ...project, ...body };
      },
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = (await screen.findByRole('textbox', { name: 'Research question' })) as HTMLTextAreaElement;
    lost = true;
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    await screen.findByText('You are no longer in Cuba Desk.', {}, { timeout: 3000 });
    lost = false;
    // The list is read again once it is a minute old and the window is come back to.
    const later = Date.now() + 61_000;
    vi.spyOn(Date, 'now').mockImplementation(() => later);
    act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    await waitFor(() => expect(screen.queryByText('You are no longer in Cuba Desk.')).toBeNull());
    expect(screen.getByRole('textbox', { name: 'Research question' })).toBe(field);
    expect(field.value).toBe('Who proposed it, and when?');
    fireEvent.change(field, { target: { value: 'Who proposed it, and when, and why?' } });
    await waitFor(() => expect(saved).toEqual([{ researchQuestion: 'Who proposed it, and when, and why?' }]), { timeout: 3000 });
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
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    fireEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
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

describe('Settings in a team’s space', () => {
  const panes = async () => within(await screen.findByRole('navigation', { name: copy.settings.panes }));

  it('are two lists, the team’s by its name and the reader’s', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const lists = (await panes()).getAllByRole('list');
    expect(lists.map((list) => [document.getElementById(list.getAttribute('aria-labelledby')!)!.textContent, within(list).getAllByRole('link').map((link) => link.textContent)])).toEqual([
      ['Cuba Desk', ['Tags', 'Projects', 'Data']],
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
