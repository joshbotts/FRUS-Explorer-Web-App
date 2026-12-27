// The header's switcher (PLAN's S39a) from one's own space: for someone in teams, where they are and the way to each, a
// link to the page there that answers to this one, taken once what was changed here is saved. Someone in no team has none,
// and asks for nothing they didn't but whether they are in one; and a server with no sign-in is not asked that.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { counted, underWay } from '../api/changes';
import type { ProjectHome } from '../api/research';
import type { Me } from '../api/types';
import { copy } from '../copy';
import { said } from '../test/access';
import { gate } from '../test/held';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { hasTimeToRead } from '../test/saving';
import { browser } from './leaving';

const cuba = { id: 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061', name: 'Cuba Desk', kind: 'team', role: 'editor' };
const berlin = { id: 'team-0a1b2c3d-4e5f-4061-8273-94a5b6c7d8e9', name: 'Berlin Desk', kind: 'team', role: 'viewer' };
const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
const tag = { id: 'B0000000-0000-4000-8000-000000000000', name: 'Berlin' };
const projectId = 'D0000000-0000-4000-8000-000000000000';
const project = { id: projectId, name: 'Missiles', researchQuestion: 'What did Berlin fear?', tally: '1 note' };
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
  '/api/v1/me/spaces': { spaces: [berlin, cuba] },
  '/api/v1/me/tags': { total: 1, items: [tag] },
  '/api/v1/me/projects': { total: 1, items: [project] },
  '/api/v1/me/preferences': preferences,
};

const switcher = () => screen.findByRole('button', { name: copy.spaces.own });

beforeEach(() => {
  vi.spyOn(browser, 'open').mockImplementation(() => {});
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('the switcher, in one’s own space', () => {
  it('says where the reader is, and has each space for a link to its own address of this page, with what they may do there', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const button = await switcher();
    expect(within(screen.getByRole('banner')).getByRole('button', { name: copy.spaces.own })).toBe(button);
    expect(document.title).toBe('Tags – FRUS Explorer for Teams');
    expect(document.querySelector('.app-header')!.classList.contains('in-team')).toBe(false);
    fireEvent.click(button);
    const items = screen.getAllByRole('menuitemradio');
    expect(items.map((item) => [item.textContent, item.getAttribute('aria-checked'), item.getAttribute('href')])).toEqual([
      [copy.spaces.own, 'true', '/settings/tags'],
      ['Berlin DeskViewer', 'false', `/teams/${berlin.id}/settings/tags`],
      ['Cuba DeskEditor', 'false', `/teams/${cuba.id}/settings/tags`],
    ]);
    const second = screen.getByRole('menuitemradio', { name: 'Berlin Desk' });
    expect(document.getElementById(second.getAttribute('aria-describedby')!)!.textContent).toBe('Viewer');
  });

  it('leaves out of the way there what names a record of one’s own', async () => {
    stubServer(answers);
    renderAt(`/search?keywords=cuba&userTagIds=${tag.id}`, { askSession: true });
    fireEvent.click(await switcher());
    expect(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }).getAttribute('href')).toBe(`/teams/${cuba.id}/search?keywords=cuba`);
  });

  it('opens the space chosen, another page for the browser to load, and does nothing for the one the page is in', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const button = await switcher();
    fireEvent.click(button);
    fireEvent.click(screen.getByRole('menuitemradio', { name: copy.spaces.own }));
    await act(() => new Promise<void>((done) => setTimeout(done, 20)));
    expect(browser.open).not.toHaveBeenCalled();
    expect(document.activeElement).toBe(button);
    fireEvent.click(button);
    fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }));
    await waitFor(() => expect(browser.open).toHaveBeenCalledExactlyOnceWith(`/teams/${cuba.id}/settings/tags`));
  });

  it('sends the words a field has yet to save, waits for the answer, and says so if it is slow', async () => {
    let saved: (project: unknown) => void = () => {};
    const fetch = stubServer({
      ...answers,
      [`/api/v1/me/projects/${projectId}/home`]: home,
      [`PATCH /api/v1/me/projects/${projectId}`]: () => new Promise((done) => (saved = done)),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    fireEvent.change(field, { target: { value: 'What did Berlin know?' } });
    fireEvent.click(await switcher());
    fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }));
    const sent = () => fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => JSON.parse(String(init!.body)) as unknown);
    await waitFor(() => expect(sent()).toEqual([expect.objectContaining({ researchQuestion: 'What did Berlin know?' })]));
    expect(await screen.findByText(copy.spaces.saving, {}, { timeout: 2000 })).toBeTruthy();
    expect(browser.open).not.toHaveBeenCalled();
    await act(async () => saved({ ...project, researchQuestion: 'What did Berlin know?' }));
    // A project's page has no page of its own there.
    await waitFor(() => expect(browser.open).toHaveBeenCalledExactlyOnceWith(`/teams/${cuba.id}/research`));
    expect(screen.queryByText(copy.spaces.saving)).toBeNull();
  });

  it('goes once, to the space last chosen, when another is chosen while the page waits, with what was typed meanwhile', async () => {
    const saving: (() => void)[] = [];
    const fetch = stubServer({
      ...answers,
      [`/api/v1/me/projects/${projectId}/home`]: home,
      [`PATCH /api/v1/me/projects/${projectId}`]: (_: URL, init?: RequestInit) =>
        new Promise((done) => saving.push(() => done({ ...project, ...(JSON.parse(String(init!.body)) as object) }))),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    const button = await switcher();
    const choose = (name: string) => {
      fireEvent.click(button);
      fireEvent.click(screen.getByRole('menuitemradio', { name }));
    };
    fireEvent.change(field, { target: { value: 'What did Berlin know?' } });
    choose('Cuba Desk');
    await waitFor(() => expect(saving).toHaveLength(1));
    choose('Berlin Desk');
    fireEvent.change(field, { target: { value: 'What did Berlin know, and when?' } });
    await act(async () => saving[0]!());
    await waitFor(() => expect(saving).toHaveLength(2));
    expect(browser.open).not.toHaveBeenCalled();
    // Nor are words typed as the second is on its way words the server refused.
    fireEvent.change(field, { target: { value: 'What did Berlin know, and how?' } });
    await act(async () => saving[1]!());
    await waitFor(() => expect(saving).toHaveLength(3));
    expect(browser.open).not.toHaveBeenCalled();
    await act(async () => saving[2]!());
    await waitFor(() => expect(browser.open).toHaveBeenCalledExactlyOnceWith(`/teams/${berlin.id}/research`));
    const sent = fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => (JSON.parse(String(init!.body)) as { researchQuestion: string }).researchQuestion);
    expect(sent).toEqual(['What did Berlin know?', 'What did Berlin know, and when?', 'What did Berlin know, and how?']);
    expect(screen.queryByText(copy.spaces.kept)).toBeNull();
  });

  it('stays, and says why, when the server won’t take what was changed; and goes when the space is chosen again', async () => {
    stubServer({
      ...answers,
      [`/api/v1/me/projects/${projectId}/home`]: home,
      [`PATCH /api/v1/me/projects/${projectId}`]: new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.'),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    fireEvent.change(field, { target: { value: 'What did Berlin know?' } });
    const button = await switcher();
    fireEvent.click(button);
    fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }));
    const line = await screen.findByText(copy.spaces.kept);
    expect(line.getAttribute('role')).toBe('alert');
    expect(browser.open).not.toHaveBeenCalled();
    expect((field as HTMLTextAreaElement).value).toBe('What did Berlin know?');
    fireEvent.click(button);
    fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }));
    await waitFor(() => expect(browser.open).toHaveBeenCalledTimes(1));
  });

  it('stays for a refusal that comes once another space was chosen, since no one had been told of it', async () => {
    let refuse: (() => void) | undefined;
    let patches = 0;
    stubServer({
      ...answers,
      [`/api/v1/me/projects/${projectId}/home`]: home,
      // The first is taken, as a page's changes are, and the next refused, in its own time.
      [`PATCH /api/v1/me/projects/${projectId}`]: () =>
        ++patches === 1 ? project : new Promise((done) => (refuse = () => done(new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.')))),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    const button = await switcher();
    fireEvent.change(field, { target: { value: 'What did Berlin' } });
    await waitFor(() => expect(patches).toBe(1), { timeout: 2000 });
    fireEvent.change(field, { target: { value: 'What did Berlin know?' } });
    for (const name of ['Cuba Desk', 'Berlin Desk']) {
      fireEvent.click(button);
      fireEvent.click(screen.getByRole('menuitemradio', { name }));
    }
    await waitFor(() => expect(refuse).toBeDefined());
    await act(async () => refuse!());
    expect(await screen.findByText(copy.spaces.kept)).toBeTruthy();
    await act(() => new Promise<void>((done) => setTimeout(done, 50)));
    expect(browser.open).not.toHaveBeenCalled();
    expect((field as HTMLTextAreaElement).value).toBe('What did Berlin know?');
    // Asked once, and told once.
    expect(patches).toBe(2);
  });
});

describe('a change made and not yet sent as another space is chosen', () => {
  it('is waited for, behind the reading of its record that one refused before it asks for', async () => {
    const theirs = { number: 5, madeBy: null, madeAt: null, changedBy: { id: 'frank', name: 'Frank' }, changedAt: '2026-12-20T15:04:00.000Z' };
    const [reading, sends] = [gate(), [] as string[][]];
    let homes = 0;
    stubServer({
      ...answers,
      '/api/v1/me/tags': { total: 2, items: [tag, { id: 'C0000000-0000-4000-8000-000000000000', name: 'Vienna' }] },
      [`/api/v1/me/projects/${projectId}/home`]: () => (++homes === 1 ? { ...home, hasTags: true } : reading.opened.then(() => ({ ...home, hasTags: true, project: { ...project, version: theirs } }))),
      [`PATCH /api/v1/me/projects/${projectId}`]: (_: URL, init?: RequestInit) => {
        sends.push((JSON.parse(String(init!.body)) as { defaultUserTagIds: string[] }).defaultUserTagIds);
        return sends.length === 1
          ? new ProblemAnswer(409, 'RECORD_CHANGED', 'Frank changed this project.', { record: { kind: 'project', id: projectId, version: theirs } })
          : { ...project, version: { ...theirs, number: 6 } };
      },
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    fireEvent.click(within(await screen.findByRole('region', { name: 'Focus tags' })).getByRole('button', { name: /^Add/ }));
    const dialog = within(await screen.findByRole('dialog', { name: 'Focus Tags' }));
    fireEvent.click(await dialog.findByRole('checkbox', { name: 'Berlin' }));
    fireEvent.click(dialog.getByRole('checkbox', { name: 'Vienna' }));
    await waitFor(() => expect(homes).toBeGreaterThan(1));
    expect(sends).toEqual([[tag.id]]);
    fireEvent.click(dialog.getByRole('button', { name: 'Done' }));
    fireEvent.click(await switcher());
    fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }));
    await act(() => new Promise<void>((done) => setTimeout(done, 50)));
    expect(browser.open).not.toHaveBeenCalled();
    await act(async () => reading.open());
    await waitFor(() => expect(browser.open).toHaveBeenCalledTimes(1));
    expect(sends).toEqual([[tag.id], ['C0000000-0000-4000-8000-000000000000']]);
  });
});

describe('a dialog the reader opens while the page waits', () => {
  it('keeps the page, says so in the dialog, and is what the line is of until it is closed', async () => {
    let save: (project: unknown) => void = () => {};
    stubServer({
      ...answers,
      [`/api/v1/me/projects/${projectId}/home`]: { ...home, hasTags: true },
      [`PATCH /api/v1/me/projects/${projectId}`]: () => new Promise((done) => (save = done)),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    fireEvent.change(field, { target: { value: 'What did Berlin know?' } });
    fireEvent.click(await switcher());
    fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }));
    fireEvent.click(within(screen.getByRole('region', { name: 'Focus tags' })).getByRole('button', { name: /^Add/ }));
    const dialog = within(await screen.findByRole('dialog', { name: 'Focus Tags' }));
    await act(async () => save({ ...project, researchQuestion: 'What did Berlin know?' }));
    expect(await screen.findByText(copy.spaces.kept, { selector: '.space-switcher *' })).toBeTruthy();
    await waitFor(() => expect(said()).toBe(copy.spaces.kept));
    expect(browser.open).not.toHaveBeenCalled();
    fireEvent.click(dialog.getByRole('button', { name: 'Done' }));
    await waitFor(() => expect(screen.queryByText(copy.spaces.kept, { selector: '.space-switcher *' })).toBeNull(), { timeout: 2000 });
    fireEvent.click(await switcher());
    fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }));
    await waitFor(() => expect(browser.open).toHaveBeenCalledTimes(1));
  });
});

describe('the line that says something isn’t finished', () => {
  const pass = (time: number) => act(() => vi.advanceTimersByTimeAsync(time));
  const line = () => screen.queryByText(copy.spaces.kept);
  /** Settings' Tags, with no way to it that waits, and Cuba Desk chosen in the switcher. */
  async function chosen() {
    const button = await switcher();
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'Date'] });
    return () => {
      fireEvent.click(button);
      fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }));
    };
  }
  afterEach(() => vi.useRealTimers());
  /** A change, as a tag's new place in the list, which no field holds, and how it is answered. */
  function change() {
    const answer = { take: () => {}, refuse: () => {} };
    counted(() => new Promise<void>((done, no) => Object.assign(answer, { take: done, refuse: () => no(new Error('No.')) }))).catch(() => {});
    return answer;
  }
  /** A dialog the reader has open, and gone as they close it. */
  function dialog() {
    const open = document.body.appendChild(document.createElement('dialog'));
    open.setAttribute('open', '');
    return open;
  }

  it('is of what the server has yet to answer until it has, whatever else is taken, and though a dialog is open then', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const choose = await chosen();
    // As an import that is still being sent.
    const sent = change();
    choose();
    await pass(10_100);
    expect(line()).toBeTruthy();
    await act(() => counted(() => Promise.resolve()));
    await pass(600);
    expect(line()).toBeTruthy();
    const open = dialog();
    await act(async () => sent.take());
    await pass(600);
    expect(line()).toBeTruthy();
    open.remove();
    await pass(600);
    expect(line()).toBeNull();
    // Gone, it lets nothing changed since go unsaved without a word.
    let refuse: () => void = () => {};
    counted(() => new Promise<void>((_, no) => (refuse = () => no(new Error('No.'))))).catch(() => {});
    choose();
    await act(async () => refuse());
    await pass(100);
    expect(line()).toBeTruthy();
    expect(browser.open).not.toHaveBeenCalled();
  });

  it('is of a change refused, which no field holds, until one is made and taken', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const choose = await chosen();
    const [one, other] = [change(), change()];
    choose();
    await act(async () => one.refuse());
    // On its way as the first was refused, it says nothing of that.
    await pass(10_100);
    expect(line()).toBeTruthy();
    await act(async () => other.take());
    await pass(600);
    expect(line()).toBeTruthy();
    // Nor does a dialog opened since and closed, nor a search noted for the reader's trail.
    const open = dialog();
    await pass(600);
    open.remove();
    await act(() => counted(() => Promise.resolve(), false));
    await pass(600);
    expect(line()).toBeTruthy();
    await act(async () => change().take());
    await pass(600);
    expect(line()).toBeNull();
    expect(browser.open).not.toHaveBeenCalled();
  });

  it.each([
    ['sent as that one is answered', (before: Promise<unknown>, send: () => Promise<unknown>) => before.then(send, send)],
    ['counted from when it was made', (before: Promise<unknown>, send: () => Promise<unknown>) => underWay(() => before.then(send, send))],
  ])('is of a change refused though the one that waited its turn behind it, %s, is taken', async (_how, behind) => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const choose = await chosen();
    for (const late of [false, true]) {
      const [refusal, answer] = [gate(), gate()];
      const first = counted(() => refusal.opened.then(() => Promise.reject(new Error('No.'))));
      behind(first, () => counted(() => answer.opened)).catch(() => {});
      choose();
      if (late) await pass(10_100);
      await act(async () => refusal.open());
      await act(async () => answer.open());
      await pass(600);
      expect(line()).toBeTruthy();
      await pass(600);
      expect(line()).toBeTruthy();
      await act(async () => change().take());
      await pass(600);
      expect(line()).toBeNull();
    }
    expect(browser.open).not.toHaveBeenCalled();
  });

  it('is of a change refused in a dialog until that is closed, and of none refused before the space was chosen', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const choose = await chosen();
    await act(async () => change().refuse());
    await pass(100);
    const slow = change();
    choose();
    const open = dialog();
    await act(async () => change().refuse());
    await act(async () => slow.take());
    await pass(600);
    expect(line()).toBeTruthy();
    open.remove();
    await pass(600);
    expect(line()).toBeNull();
    expect(browser.open).not.toHaveBeenCalled();
  });

  it('is of a change refused only once the page has stayed for it, and of one refused before another space was chosen', async () => {
    stubServer(answers);
    renderAt('/settings/tags', { askSession: true });
    const choose = await chosen();
    const late = change();
    choose();
    await pass(10_100);
    expect(line()).toBeTruthy();
    await act(async () => late.refuse());
    await pass(600);
    expect(line()).toBeTruthy();
    await act(async () => change().take());
    await pass(600);
    expect(line()).toBeNull();
    // Chosen, and chosen again as the page waits, one change refused in between.
    const [one, other] = [change(), change()];
    choose();
    await act(async () => one.refuse());
    choose();
    await act(async () => other.take());
    await pass(600);
    expect(line()).toBeTruthy();
    await pass(600);
    expect(line()).toBeTruthy();
    expect(browser.open).not.toHaveBeenCalled();
  });
});

describe('words the server refused before another space was chosen', () => {
  const planId = '5E30C000-0000-4000-8000-000000000001';
  const visit = {
    id: planId, name: 'Berlin', displayName: 'Berlin', projectIds: [], tiers: [], documentCount: 0, indexedDocumentCount: 0, served: true,
    deliverables: { includeLinks: true, includeTargets: true, includeInquiry: true, includeCitationCrib: false },
    sections: [], storedTargets: [], documents: [],
  };
  const scope = { id: projectId, name: 'Vienna', volumeIds: [], cataloguedCount: 0 };
  const choose = async (name: string) => {
    fireEvent.click(await switcher());
    fireEvent.click(screen.getByRole('menuitemradio', { name }));
  };

  it('keep the page, with a line that goes once they are saved', async () => {
    const theirs = { number: 5, madeBy: null, madeAt: null, changedBy: { id: 'frank', name: 'Frank' }, changedAt: '2026-12-20T15:04:00.000Z' };
    let changedElsewhere = false;
    const sends: string[] = [];
    stubServer({
      ...answers,
      [`/api/v1/me/projects/${projectId}/home`]: () => (changedElsewhere ? { ...home, project: { ...project, researchQuestion: 'What did Bonn fear?', version: theirs } } : home),
      [`PATCH /api/v1/me/projects/${projectId}`]: (_: URL, init?: RequestInit) => {
        const { researchQuestion } = JSON.parse(String(init!.body)) as { researchQuestion: string };
        sends.push(researchQuestion);
        changedElsewhere = true;
        return sends.length === 1
          ? new ProblemAnswer(409, 'RECORD_CHANGED', 'Frank changed this project.', { record: { kind: 'project', id: projectId, version: theirs } })
          : { ...project, researchQuestion, version: { ...theirs, number: 6 } };
      },
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = (await screen.findByRole('textbox', { name: 'Research question' })) as HTMLTextAreaElement;
    fireEvent.change(field, { target: { value: 'What did Berlin know?' } });
    fireEvent.blur(field);
    // Refused, and said, before the space is chosen.
    await screen.findByText(/What you typed is kept here\./);
    await choose('Cuba Desk');
    expect(await screen.findByText(copy.spaces.kept)).toBeTruthy();
    expect(browser.open).not.toHaveBeenCalled();
    expect(field.value).toBe('What did Berlin know?');
    expect(sends).toEqual(['What did Berlin know?']);
    // Typed on, once what is there now has been read, they are saved, and there is nothing to stay for.
    hasTimeToRead();
    fireEvent.change(field, { target: { value: 'What did Berlin know, and when?' } });
    fireEvent.blur(field);
    await waitFor(() => expect(screen.queryByText(copy.spaces.kept)).toBeNull());
    expect(sends).toHaveLength(2);
    await choose('Cuba Desk');
    await waitFor(() => expect(browser.open).toHaveBeenCalledTimes(1));
  });

  it.each([
    ['a visit’s name', `/visits/${planId}`, copy.visits.nameA11y, `/api/v1/me/visits/${planId}`, visit],
    ['a scope’s name', `/browse/scopes/${projectId}/edit`, copy.scopes.nameHeader, `/api/v1/me/volume-scopes/${projectId}`, scope],
  ])('keep the page for %s, which its field sends once, as it is left', async (_what, address, label, path, held) => {
    const refusal = new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.');
    let writable = false;
    const fetch = stubServer({
      ...answers,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage: { indexed: 0, total: 0 } },
      [path]: held,
      [`PATCH ${path}`]: (_: URL, init?: RequestInit) => (writable ? { ...held, ...(JSON.parse(String(init!.body)) as object) } : refusal),
    });
    const names = () => fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => (JSON.parse(String(init!.body)) as { name: string }).name);
    renderAt(address, { askSession: true });
    const field = (await screen.findByRole('textbox', { name: label })) as HTMLInputElement;
    fireEvent.change(field, { target: { value: 'Berlin, 1961' } });
    fireEvent.blur(field);
    expect(await screen.findByText('The disk is full.')).toBeTruthy();
    await choose('Cuba Desk');
    expect(await screen.findByText(copy.spaces.kept)).toBeTruthy();
    expect(browser.open).not.toHaveBeenCalled();
    expect(field.value).toBe('Berlin, 1961');
    expect(names()).toEqual(['Berlin, 1961']);
    // Its reader's to send again, from the field; once it is taken the page goes.
    writable = true;
    fireEvent.blur(field);
    await waitFor(() => expect(screen.queryByText(copy.spaces.kept)).toBeNull());
    await choose('Cuba Desk');
    await waitFor(() => expect(browser.open).toHaveBeenCalledTimes(1));
    expect(names()).toEqual(['Berlin, 1961', 'Berlin, 1961']);
  });

  it('are there still as another change is taken, and the line with them; put back as they were, they are not', async () => {
    stubServer({
      ...answers,
      [`/api/v1/me/projects/${projectId}/home`]: home,
      [`PATCH /api/v1/me/projects/${projectId}`]: new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.'),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    fireEvent.change(field, { target: { value: 'What did Berlin know?' } });
    fireEvent.blur(field);
    await screen.findByText('The disk is full.');
    await choose('Cuba Desk');
    expect(await screen.findByText(copy.spaces.kept)).toBeTruthy();
    // As another's name in a list, or a tag's order.
    await act(() => counted(() => Promise.resolve()));
    await act(() => new Promise<void>((done) => setTimeout(done, 700)));
    expect(screen.getByText(copy.spaces.kept)).toBeTruthy();
    fireEvent.change(field, { target: { value: project.researchQuestion } });
    await waitFor(() => expect(screen.queryByText(copy.spaces.kept)).toBeNull(), { timeout: 2000 });
    // Nor are words refused as the page waits.
    fireEvent.change(field, { target: { value: 'What did Bonn know?' } });
    await choose('Cuba Desk');
    expect(await screen.findByText(copy.spaces.kept)).toBeTruthy();
    fireEvent.change(field, { target: { value: project.researchQuestion } });
    await waitFor(() => expect(screen.queryByText(copy.spaces.kept)).toBeNull(), { timeout: 2000 });
    expect(browser.open).not.toHaveBeenCalled();
    await choose('Cuba Desk');
    await waitFor(() => expect(browser.open).toHaveBeenCalledTimes(1));
  });

  it('are over the next page once their own is left, without the line that said it stayed, and keep the page once more until they are given up', async () => {
    stubServer({
      ...answers,
      [`/api/v1/me/projects/${projectId}/home`]: home,
      [`PATCH /api/v1/me/projects/${projectId}`]: new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.'),
    });
    const { router } = renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    fireEvent.change(field, { target: { value: 'What did Berlin know?' } });
    await choose('Cuba Desk');
    expect(await screen.findByText(copy.spaces.kept)).toBeTruthy();
    await act(() => router.navigate({ to: '/settings/tags' }));
    await screen.findByRole('button', { name: /^Berlin/ });
    expect(screen.queryByText(copy.spaces.kept)).toBeNull();
    await act(() => new Promise<void>((done) => setTimeout(done, 50)));
    await choose('Cuba Desk');
    expect(await screen.findByText(copy.spaces.kept)).toBeTruthy();
    expect(browser.open).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole('button', { name: copy.wordsLeft.discardNamed('Research question in “Missiles”') }));
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: copy.wordsLeft.discard }));
    await waitFor(() => expect(screen.queryByText(copy.spaces.kept)).toBeNull());
    await choose('Cuba Desk');
    await waitFor(() => expect(browser.open).toHaveBeenCalledExactlyOnceWith(`/teams/${cuba.id}/settings/tags`));
  });
});

describe('someone in no team', () => {
  /** Every request made at `href`, in the order of their addresses, with the header a team's page sends. */
  async function asked(href: string, given: Record<string, unknown>) {
    const fetch = stubServer(given);
    renderAt(href, { askSession: true });
    await screen.findByRole('heading', { level: 1 });
    await act(() => new Promise<void>((done) => setTimeout(done, 50)));
    return fetch.mock.calls.map(([url, init]) => `${init?.method ?? 'GET'} ${url} ${new Headers(init?.headers).get('X-FRUS-Space')}`).sort();
  }

  it('has no switcher, and the header, the title and the settings they had', async () => {
    stubServer({ ...answers, '/api/v1/me/spaces': { spaces: [] } });
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Berlin/ });
    await act(() => new Promise<void>((done) => setTimeout(done, 50)));
    expect(document.querySelector('.space-switcher')).toBeNull();
    expect(screen.queryByText(copy.spaces.own)).toBeNull();
    expect(document.querySelector('.app-header')!.className).toBe('app-header');
    expect(document.title).toBe('Tags – FRUS Explorer for Teams');
    const panes = screen.getByRole('navigation', { name: copy.settings.panes });
    expect(within(panes).getAllByRole('list')).toHaveLength(1);
    expect(within(panes).getAllByRole('link').map((link) => [link.textContent, link.getAttribute('href')])).toEqual([
      ['Tags', '/settings/tags'],
      ['Projects', '/settings/projects'],
      ['Research Sessions', '/settings/sessions'],
      ['Reading', '/settings/reading'],
      ['Word Cloud', '/settings/word-cloud'],
      ['Account', '/settings/account'],
      ['Data', '/settings/data'],
      ['Keys', '/settings/keys'],
    ]);
  });

  it('asks for what they did, at the addresses they did, with no space named, and once whether they are in a team', async () => {
    const own = { ...answers, '/api/v1/me/spaces': { spaces: [] } };
    for (const href of ['/settings/tags', '/research', '/search?keywords=cuba', '/browse/corpora']) {
      const requests = await asked(href, own);
      cleanup();
      expect(requests.filter((line) => line.includes('/me/spaces')), href).toEqual(['GET /api/v1/me/spaces null']);
      for (const line of requests) expect(line, href).toMatch(/ null$/);
      for (const line of requests) expect(line, href).not.toContain('/api/v1/spaces/');
      // On a server with no sign-in, whose one reader can be in no team, the same but that.
      const alone = await asked(href, { ...own, '/api/v1/auth/session': { auth: 'none', signedIn: true }, '/api/v1/me': { ...eli, auth: 'none' } });
      cleanup();
      expect(alone, href).toEqual(requests.filter((line) => !line.includes('/me/spaces')));
    }
  });

  it('is told of no team’s pages at an address that is no team’s', async () => {
    stubServer({ ...answers, '/api/v1/me/spaces': { spaces: [] } });
    renderAt('/teams/cuba-desk/browse', { askSession: true });
    expect((await screen.findByRole('heading', { level: 1 })).textContent).toBe(copy.notFound.title);
  });
});
