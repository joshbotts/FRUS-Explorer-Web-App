// Copies from a team's page (PLAN's S39b): what a viewer of the team, who changes nothing there, may still take from it, which space
// each request goes to, and the way to a copy, which the browser loads as another page. And the inbox there, which is the
// reader's own wherever they are. This file's page is in the team's space from the first.
import { cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { CopyOutcome, InboxItem } from '../api/copies';
import { copy } from '../copy';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

const desk = vi.hoisted(() => {
  const id = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
  window.history.replaceState(null, '', `/teams/${id}/settings/tags`);
  return { id, name: 'Cuba Desk', kind: 'team', role: 'viewer' };
});
const words = copy.copies;
const laos = { id: 'team-1a1b2c3d-4e5f-4061-8273-94a5b6c7d8e9', name: 'Laos Desk', kind: 'team', role: 'editor' };
const space = `/api/v1/spaces/${desk.id}`;
const tag = { id: 'B0000000-0000-4000-8000-000000000000', name: 'Berlin' };
const project = { id: 'D0000000-0000-4000-8000-000000000000', name: 'Missiles', researchQuestion: '', tally: '1 note' };
const made: CopyOutcome = {
  kind: 'tag',
  id: 'B0000000-0000-4000-8000-000000000009',
  name: 'Berlin',
  joined: true,
  with: [{ what: 'document', count: 3, found: 1 }],
  tagsFound: [],
  tagsMade: [],
  projectsLeft: [],
  notesLeft: 0,
};
const waiting: InboxItem = {
  id: 'I1',
  kind: 'copy',
  from: { id: 'erin', name: 'Erin' },
  sentAt: '2026-12-27T16:11:00Z',
  copy: { kind: 'tag', name: 'Berlin', documents: 3, with: [], tags: [] },
};

const answers = (more: Record<string, unknown> = {}) => ({
  '/readyz': ready,
  '/api/v1/auth/session': { auth: 'local', signedIn: true },
  '/api/v1/me': { ...me, userId: 'vida', displayName: 'Vida', auth: 'local', roles: ['reader'] },
  '/api/v1/me/spaces': { spaces: [desk, laos], inbox: 1 },
  '/api/v1/me/inbox': { items: [waiting] },
  '/api/v1/me/preferences': preferences,
  [`${space}/tags`]: { total: 1, items: [tag] },
  [`${space}/projects`]: { total: 1, items: [project] },
  [`${space}/preferences`]: { tagOrder: [], projectOrder: [] },
  ...more,
});
const changes = (fetch: ReturnType<typeof stubServer>) =>
  fetch.mock.calls
    .filter(([, init]) => init?.method !== undefined && init.method !== 'GET')
    .map(([url, init]) => [`${init!.method} ${new URL(url, 'http://localhost').pathname}`, init!.body ? (JSON.parse(String(init!.body)) as unknown) : null]);

async function opened(label: string) {
  await userEvent.click(await screen.findByRole('button', { name: 'Copy Berlin' }));
  await userEvent.click(screen.getByRole('menuitem', { name: label }));
  return screen.getByRole('dialog');
}
const press = (dialog: HTMLElement, name: string) => userEvent.click(within(dialog).getByRole('button', { name }));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('a team’s viewer', () => {
  it('copies what they read there to their own space, or to a team they may add to', async () => {
    const fetch = stubServer(answers({ [`POST ${space}/copies`]: made }));
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.copyTo);
    const list = within(dialog).getByRole<HTMLSelectElement>('combobox', { name: words.space });
    expect([...list.options].map((option) => option.text)).toEqual([words.chooseSpace, copy.spaces.own, 'Laos Desk']);
    await userEvent.selectOptions(list, copy.spaces.own);
    await press(dialog, words.copy);
    await within(dialog).findByRole('heading', { name: `Copied to ${copy.spaces.own}` });
    expect(changes(fetch)).toEqual([[`POST ${space}/copies`, { kind: 'tag', id: tag.id, space: 'me' }]]);
    expect([...dialog.querySelectorAll('p')].map((line) => line.textContent).slice(0, 3)).toEqual([
      'The copy joined the tag “Berlin,” which your own space already had.',
      'The tag is on the same 3 documents, and was already on 1 of them.',
      `Show in ${copy.spaces.own}`,
    ]);
    expect(within(dialog).getByRole('link').getAttribute('href')).toBe('/settings/tags');
  });

  it('sends a teammate a copy of the team’s, by the team’s own address', async () => {
    const fetch = stubServer(
      answers({
        '/api/v1/me/teammates': { people: [{ id: 'erin', name: 'Erin' }] },
        [`POST ${space}/sent-copies`]: { record: { kind: 'tag', name: 'Berlin', documents: 3, with: [], tags: [] }, notesLeft: 0 },
      }),
    );
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.sendTo);
    // The only one there is.
    await waitFor(() => expect(within(dialog).getByRole<HTMLSelectElement>('combobox').value).toBe('erin'));
    await press(dialog, words.send);
    await within(dialog).findByRole('heading', { name: 'Sent to Erin' });
    expect(changes(fetch)).toEqual([[`POST ${space}/sent-copies`, { kind: 'tag', id: tag.id, person: 'erin' }]]);
  });

  it('has it on a project too, whose row has nothing else for them', async () => {
    stubServer(answers());
    renderAt('/settings/projects', { askSession: true });
    const menu = await screen.findByRole('button', { name: 'Copy Missiles' });
    expect(within(menu.closest('li')!).getAllByRole('button').filter((each) => /Move|Delete/.test(each.getAttribute('aria-label') ?? each.textContent))).toEqual([]);
  });

  it('is told by the team’s name that they are in it no longer', async () => {
    let spaces: object[] = [desk, laos];
    stubServer(
      answers({
        '/api/v1/me/spaces': () => ({ spaces, inbox: 0 }),
        [`POST ${space}/copies`]: () => {
          spaces = [laos];
          return new ProblemAnswer(404, 'SPACE_NOT_FOUND', `You’re in no team ${desk.id}.`);
        },
      }),
    );
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.copyTo);
    await userEvent.selectOptions(within(dialog).getByRole('combobox'), copy.spaces.own);
    await press(dialog, words.copy);
    // The page is the team's no longer, and shows nothing of it.
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(await screen.findByRole('heading', { level: 1, name: /Cuba Desk/ })).toBeTruthy();
    expect(screen.queryByRole('button', { name: 'Copy Berlin' })).toBeNull();
  });
});

describe('the inbox on a team’s page', () => {
  it('is the reader’s own, and leads to what they keep by an address the browser loads', async () => {
    const fetch = stubServer(answers({ 'POST /api/v1/me/inbox/I1/keep': { ...made, joined: false } }));
    const { router } = renderAt('/settings/tags', { askSession: true });
    await userEvent.click(await screen.findByRole('button', { name: 'Inbox 1 waiting' }));
    const dialog = screen.getByRole('dialog');
    await userEvent.click(await within(dialog).findByRole('button', { name: words.keep }));
    const way = await within(dialog).findByRole('link', { name: words.showKept });
    expect(way.getAttribute('href')).toBe('/settings/tags');
    expect(changes(fetch)).toEqual([['POST /api/v1/me/inbox/I1/keep', null]]);
    // A press is left to the browser, which is what the window hears last: this page is the team's, and the router keeps to it.
    let taken: boolean | null = null;
    window.addEventListener(
      'click',
      (event) => {
        taken = event.defaultPrevented;
        event.preventDefault();
      },
      { once: true },
    );
    fireEvent.click(way);
    expect(taken).toBe(false);
    expect(router.state.location.pathname).toBe('/settings/tags');
    expect(screen.getByRole('dialog')).toBe(dialog);
  });
});
