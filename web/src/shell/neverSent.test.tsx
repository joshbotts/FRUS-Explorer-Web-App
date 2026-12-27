// What someone else presses in a dialog left open on Eli's page, that waits for a change of his before it is sent, or goes on after one
// is refused (S39a's follow-up; api/changes.ts's `ifStillTheirs`). Eli may be back by then, and it would be taken as his, so it is never
// sent, and the page says so.
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import type { FocusSubject, ProjectHome } from '../api/research';
import type { DocumentDetail, UserTag } from '../api/types';
import { copy } from '../copy';
import { gate } from '../test/held';
import { preferences } from '../test/research';
import { type Answer, coverage, renderAt } from '../test/renderRoute';
import { eli, pageGone, sharedBrowser, vida } from '../test/sharedBrowser';
import { browser } from './leaving';

const id = 'D0000000-0000-4000-8000-000000000000';
const subjects: FocusSubject[] = ['Berlin', 'Cuba', 'Grain'].map((name) => ({ ref: name.toLowerCase(), name, category: 'Policy', subcategory: 'General', volumeCount: 2 }));
const tags: UserTag[] = ['Wheat', 'Barley', 'Oats'].map((name) => ({ id: name, name }));
const home: ProjectHome = {
  project: { id, name: 'Quarantine', defaultSubjectTagIds: [] },
  isActive: false,
  counts: { collections: 0, notes: 1, documentsVisited: 0, searches: 0 },
  coverage: [],
  focusSubjects: [],
  focusSuggestions: [],
  hasTags: true,
  focusTags: [tags[0]!],
  leads: [],
  recentVisits: [],
  recentNotes: [],
  recentSearches: [],
  isEmpty: false,
};
const d1: DocumentDetail = {
  document: {
    ...{ documentId: 'd1', volumeId: 'frus1961-63v06', documentNumber: '1', header: '1. Telegram', displayTitle: '1. Telegram' },
    ...{ isEditorialNote: false, inIndex: true },
  },
  canonicalURL: 'https://history.state.gov/historicaldocuments/frus1961-63v06/d1',
  teiAvailable: true,
};
const onDocument = '/api/v1/me/volumes/frus1961-63v06/documents/d1';
const none = { volumeId: 'frus1961-63v06', documentId: 'd1', items: [] };

let other: BroadcastChannel;
beforeEach(() => {
  window.sessionStorage.clear();
  window.localStorage.setItem('frus.research.tags', 'open');
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
  other = new BroadcastChannel('frus.reader');
});
afterEach(() => {
  other.close();
  pageGone();
  window.localStorage.clear();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const settle = (time = 80) => act(() => new Promise<void>((done) => setTimeout(done, time)));
const notice = () => screen.queryByText(copy.whosePage.changed('Eli'));

const volumes = ['frus1961-63v06', 'frus1961-63v10', 'frus1961-63v11'];
const scope = { id, name: 'Cuba', volumeIds: volumes, cataloguedCount: 0 };

/** Eli's page at `address`, every change on it answered once the gate opens, and what the server takes of them, by whose it is. */
async function opened(address: string, answers: Record<string, Answer>) {
  const taken: string[] = [];
  const takes = (record: object) => (_: URL, init?: RequestInit) => {
    const fields = JSON.parse(String(init!.body)) as object;
    taken.push(`${server.at.who!.userId}: ${JSON.stringify(Object.values(fields)[0])}`);
    return { ...record, ...fields };
  };
  const server = sharedBrowser({
    '/api/v1/me/preferences': preferences,
    '/api/v1/me/projects': { total: 1, items: [home.project] },
    [`/api/v1/me/projects/${id}/home`]: home,
    '/api/v1/me/focus-subjects': { total: subjects.length, items: subjects },
    '/api/v1/me/tags': { total: tags.length, items: tags },
    '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
    '/api/v1/volumes/frus1961-63v06/documents/d1': d1,
    '/api/v1/volumes/frus1961-63v06/documents/d1/html': {},
    [`${onDocument}/tags`]: none,
    [`${onDocument}/notes`]: none,
    [`${onDocument}/summaries`]: none,
    [`PATCH /api/v1/me/projects/${id}`]: takes(home.project),
    '/api/v1/me/volume-scopes': { total: 1, items: [scope] },
    [`/api/v1/me/volume-scopes/${id}`]: scope,
    [`PATCH /api/v1/me/volume-scopes/${id}`]: takes(scope),
    ...answers,
  });
  renderAt(address, { askSession: true });
  await screen.findByText(copy.app.signedInAs('Eli'));
  const { opened, open } = gate();
  vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => {
    const answer = await server.fetch(input, init);
    if (['PATCH', 'DELETE'].includes(init?.method ?? 'GET')) await opened;
    return answer;
  });
  /** Someone's turn at the page, as the other tab they sign in on says. */
  const comes = async (who: typeof eli) => {
    server.at.who = who;
    other.postMessage(who.userId);
    await settle();
  };
  return { ...server, taken, comes, answer: open };
}

const checked = (box: HTMLElement) => (box as HTMLInputElement).checked;

it('a focus tag switched on Eli’s page, behind one of his, is not made his', async () => {
  const { at, taken, comes, answer } = await opened(`/projects/${id}`, {});
  fireEvent.click(within(await screen.findByRole('region', { name: 'Focus tags' })).getByRole('button', { name: /^Edit/ }));
  const sheet = within(await screen.findByRole('dialog', { name: 'Focus Tags' }));
  fireEvent.click(await sheet.findByRole('checkbox', { name: 'Barley' }));
  await waitFor(() => expect(taken).toEqual(['eli: ["Wheat","Barley"]']));
  at.who = vida;
  fireEvent.click(sheet.getByRole('checkbox', { name: 'Oats' }));
  await comes(vida);
  await comes(eli);
  expect(notice()).toBeNull();
  answer();
  await waitFor(() => expect(checked(sheet.getByRole('checkbox', { name: 'Oats' }))).toBe(false));
  expect(checked(sheet.getByRole('checkbox', { name: 'Barley' }))).toBe(true);
  expect(sheet.getByRole('alert').textContent).toBe(copy.whosePage.neverSent);
  expect(taken).toHaveLength(1);
  // His own goes, pressed again.
  fireEvent.click(sheet.getByRole('checkbox', { name: 'Oats' }));
  await waitFor(() => expect(taken[1]).toBe('eli: ["Wheat","Barley","Oats"]'));
});

it('a focus subject switched on Eli’s page, behind one of his, is not made his', async () => {
  const { at, taken, comes, answer } = await opened(`/projects/${id}`, {});
  fireEvent.click(within(await screen.findByRole('region', { name: 'Focus subjects' })).getByRole('button', { name: /^Add/ }));
  const sheet = within(await screen.findByRole('dialog', { name: 'Focus Subjects' }));
  fireEvent.click(await sheet.findByRole('checkbox', { name: /Berlin/ }));
  await waitFor(() => expect(taken).toEqual(['eli: ["berlin"]']));
  at.who = vida;
  fireEvent.click(sheet.getByRole('checkbox', { name: /Cuba/ }));
  await comes(vida);
  await comes(eli);
  expect(notice()).toBeNull();
  answer();
  expect((await sheet.findByRole('alert')).textContent).toBe(copy.whosePage.neverSent);
  expect(taken).toHaveLength(1);
});

it('a volume taken out of a scope on Eli’s page, behind one that he took out, is not taken out as his', async () => {
  const { at, taken, comes, answer } = await opened(`/browse/scopes/${id}/edit`, {});
  const removes = async (volume: string) => fireEvent.click(await screen.findByRole('button', { name: new RegExp(`^Remove.*${volume}`) }));
  await removes(volumes[0]!);
  await waitFor(() => expect(taken).toEqual([`eli: ${JSON.stringify(volumes.slice(1))}`]));
  at.who = vida;
  await removes(volumes[1]!);
  await comes(vida);
  await comes(eli);
  expect(notice()).toBeNull();
  answer();
  expect((await screen.findByRole('alert')).textContent).toBe(copy.whosePage.neverSent);
  expect(taken).toHaveLength(1);
});

it('tags that Eli made in the picker are not deleted by whoever cancels it, once he is back', async () => {
  const made: UserTag[] = [];
  const deleted: string[] = [];
  const { at, fetch, comes, answer } = await opened('/doc/frus1961-63v06/d1?rail=research', {
    'POST /api/v1/me/tags': (_: URL, init?: RequestInit) => {
      const { name } = JSON.parse(String(init!.body)) as { name: string };
      made.push({ id: name, name });
      return made.at(-1)!;
    },
    ...Object.fromEntries(['Draft', 'Later'].map((name) => [`DELETE /api/v1/me/tags/${name}`, () => (deleted.push(name), null)])),
  });
  fireEvent.click(await screen.findByRole('button', { name: 'Add Tag' }));
  const picker = within(await screen.findByRole('dialog'));
  for (const name of ['Draft', 'Later']) {
    await userEvent.type(picker.getByRole('textbox', { name: copy.tagPicker.newTagField }), `${name}{Enter}`);
    await picker.findByRole('checkbox', { name: new RegExp(`^${name}`) });
  }
  at.who = vida;
  fireEvent.click(picker.getByRole('button', { name: copy.tagPicker.cancel }));
  const deletes = () => fetch.mock.calls.filter(([, init]) => init?.method === 'DELETE').map(([url]) => String(url));
  await waitFor(() => expect(deletes()).toEqual(['/api/v1/me/tags/Draft']));
  await comes(vida);
  await comes(eli);
  answer();
  await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
  expect(deletes()).toHaveLength(1);
  expect(deleted).toEqual([]);
});
