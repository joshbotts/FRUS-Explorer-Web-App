// Copy to… and Send a Copy to… (PLAN's S39b) from one's own space: who has them, where a copy may go and to whom, what is asked for,
// what the page then says and where its focus goes, and what a refusal leaves. Settings' tags stand for every screen with the
// menu, and Collections for the one kind that asks about its notes; web/e2e/copies.spec.ts goes through them all on a server.
import { act, cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { CopyOutcome } from '../api/copies';
import type { Me } from '../api/types';
import { copy } from '../copy';
import { heldOff } from '../test/access';
import { gate } from '../test/held';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

const words = copy.copies;
const cuba = { id: 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061', name: 'Cuba Desk', kind: 'team', role: 'editor' };
const berlin = { id: 'team-0a1b2c3d-4e5f-4061-8273-94a5b6c7d8e9', name: 'Berlin Desk', kind: 'team', role: 'viewer' };
const laos = { id: 'team-1a1b2c3d-4e5f-4061-8273-94a5b6c7d8e9', name: 'Laos Desk', kind: 'team', role: 'manager' };
const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
const tag = { id: 'B0000000-0000-4000-8000-000000000000', name: 'Berlin' };
const made: CopyOutcome = {
  kind: 'tag',
  id: 'B0000000-0000-4000-8000-000000000009',
  name: 'Berlin',
  joined: false,
  with: [{ what: 'document', count: 3, found: 0 }],
  tagsFound: [],
  tagsMade: [],
  projectsLeft: [],
  notesLeft: 0,
};
const collection = {
  id: 'C0000000-0000-4000-8000-000000000001',
  name: 'Briefing book',
  listName: 'Briefing book',
  isSmart: false,
  subtitle: '1 document',
  caption: '1 document',
};

const answers = (spaces: object[], more: Record<string, unknown> = {}) => ({
  '/readyz': ready,
  '/api/v1/auth/session': { auth: 'local', signedIn: true },
  '/api/v1/me': eli,
  '/api/v1/me/spaces': { spaces, inbox: 0 },
  '/api/v1/me/tags': { total: 1, items: [tag] },
  '/api/v1/me/projects': { total: 0, items: [] },
  '/api/v1/me/preferences': preferences,
  ...more,
});

const sent = (fetch: ReturnType<typeof stubServer>) =>
  fetch.mock.calls
    .filter(([, init]) => init?.method === 'POST')
    .map(([url, init]) => [new URL(url, 'http://localhost').pathname, JSON.parse(String(init!.body)) as unknown]);
const askedFor = (fetch: ReturnType<typeof stubServer>, path: string) => fetch.mock.calls.filter(([url]) => new URL(url, 'http://localhost').pathname === path).length;

/** The dialog that the menu's command `label` opens for the tag. */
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

describe('who has the menu', () => {
  it('is nobody in no team, who is asked for nothing more', async () => {
    const fetch = stubServer(answers([]));
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Berlin/ });
    await waitFor(() => expect(askedFor(fetch, '/api/v1/me/spaces')).toBe(1));
    expect(screen.queryByRole('button', { name: 'Copy Berlin' })).toBeNull();
    expect(screen.queryByRole('button', { name: /^Inbox/ })).toBeNull();
    for (const path of ['/api/v1/me/inbox', '/api/v1/me/teammates']) expect(askedFor(fetch, path)).toBe(0);
  });

  it('is anyone in a team, who can copy only to a team they may add to, and can send to a teammate from any', async () => {
    stubServer(answers([berlin]));
    renderAt('/settings/tags', { askSession: true });
    await userEvent.click(await screen.findByRole('button', { name: 'Copy Berlin' }));
    expect(screen.getAllByRole('menuitem').map((item) => item.textContent)).toEqual([words.sendTo]);
    cleanup();
    stubServer(answers([berlin, cuba]));
    renderAt('/settings/tags', { askSession: true });
    await userEvent.click(await screen.findByRole('button', { name: 'Copy Berlin' }));
    expect(screen.getAllByRole('menuitem').map((item) => item.textContent)).toEqual([words.copyTo, words.sendTo]);
  });
});

describe('Copy to…', () => {
  it('puts the record in the only team there is, says what became of it, and leads there', async () => {
    const answer = gate();
    const fetch = stubServer(answers([berlin, cuba], { 'POST /api/v1/me/copies': () => answer.opened.then(() => made) }));
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.copyTo);
    expect(within(dialog).getByRole('heading').textContent).toBe('Copy “Berlin” to Another Space');
    expect(dialog.getAttribute('aria-describedby')).toBeTruthy();
    expect(within(dialog).getByRole<HTMLSelectElement>('combobox', { name: words.space }).value).toBe(cuba.id);
    expect(within(dialog).queryByRole('switch')).toBeNull();
    await press(dialog, words.copy);
    // Once, however often it's pressed, and nothing closes it meanwhile.
    expect(within(dialog).getByRole('status').textContent).toBe(words.copying);
    expect(heldOff(within(dialog).getByRole('button', { name: words.copy }))).toBe(true);
    await press(dialog, words.copy);
    await press(dialog, words.cancel);
    expect(sent(fetch)).toEqual([['/api/v1/me/copies', { kind: 'tag', id: tag.id, space: cuba.id }]]);
    answer.open();
    const said = await within(dialog).findByRole('heading', { name: 'Copied to Cuba Desk' });
    expect(document.activeElement).toBe(said);
    expect(within(dialog).getByText('The tag is on the same 3 documents.')).toBeTruthy();
    expect(within(dialog).getByRole('link', { name: 'Show in Cuba Desk' }).getAttribute('href')).toBe(`/teams/${cuba.id}/settings/tags`);
    await press(dialog, words.done);
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Copy Berlin' }));
  });

  it('chooses none of several teams for the reader', async () => {
    const fetch = stubServer(answers([berlin, cuba, laos], { 'POST /api/v1/me/copies': made }));
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.copyTo);
    const list = within(dialog).getByRole<HTMLSelectElement>('combobox', { name: words.space });
    expect([...list.options].map((option) => option.text)).toEqual([words.chooseSpace, 'Cuba Desk', 'Laos Desk']);
    expect(heldOff(within(dialog).getByRole('button', { name: words.copy }))).toBe(true);
    await press(dialog, words.copy);
    expect(sent(fetch)).toEqual([]);
    await userEvent.selectOptions(list, 'Laos Desk');
    await press(dialog, words.copy);
    await within(dialog).findByRole('heading', { name: 'Copied to Laos Desk' });
    expect(sent(fetch)).toEqual([['/api/v1/me/copies', { kind: 'tag', id: tag.id, space: laos.id }]]);
  });

  it('says a refusal where it was asked, by the team’s name, and reads the teams again where the reader has left it', async () => {
    let spaces: object[] = [cuba, laos];
    const fetch = stubServer({
      ...answers([]),
      '/api/v1/me/spaces': () => ({ spaces, inbox: 0 }),
      'POST /api/v1/me/copies': () => {
        spaces = [laos];
        return new ProblemAnswer(404, 'OTHER_SPACE_NOT_FOUND', `You’re in no team ${cuba.id}.`);
      },
    });
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.copyTo);
    await userEvent.selectOptions(within(dialog).getByRole('combobox'), 'Cuba Desk');
    await press(dialog, words.copy);
    expect((await within(dialog).findByRole('alert')).textContent).toBe('You’re no longer in Cuba Desk, so nothing was copied there.');
    // The only one left isn't chosen in its place, and the button that was pressed has the focus still, and does nothing.
    const list = within(dialog).getByRole<HTMLSelectElement>('combobox');
    await waitFor(() => expect([...list.options].map((option) => option.text)).toEqual([words.chooseSpace, 'Laos Desk']));
    expect(list.value).toBe('');
    const button = within(dialog).getByRole('button', { name: words.copy });
    expect(document.activeElement).toBe(button);
    expect(heldOff(button)).toBe(true);
    await userEvent.keyboard('{Enter}');
    expect(sent(fetch)).toHaveLength(1);
    expect(askedFor(fetch, '/api/v1/me/spaces')).toBe(2);
  });

  it('asks of a collection whether its notes go, and leaves them unless told; and asks nothing of a smart one', async () => {
    const smart = { ...collection, id: 'C0000000-0000-4000-8000-000000000002', name: 'Every cable', listName: 'Every cable', isSmart: true };
    const fetch = stubServer(
      answers([cuba], {
        '/api/v1/me/collections': { total: 2, items: [collection, smart] },
        'POST /api/v1/me/copies': { ...made, kind: 'collection', name: 'Briefing book', with: [], notesLeft: 2 },
      }),
    );
    renderAt('/collections', { askSession: true });
    for (const include of [false, true]) {
      await userEvent.click(await screen.findByRole('button', { name: 'Copy Briefing book' }));
      await userEvent.click(screen.getByRole('menuitem', { name: words.copyTo }));
      const dialog = screen.getByRole('dialog');
      const notes = within(dialog).getByRole<HTMLInputElement>('switch', { name: copy.collectionExport.includeNotes });
      expect(notes.checked).toBe(false);
      if (include) await userEvent.click(notes);
      await press(dialog, words.copy);
      expect(await within(dialog).findByText('The copy leaves out 2 research notes that go with the original.')).toBeTruthy();
      await press(dialog, words.done);
      await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    }
    await userEvent.click(screen.getByRole('button', { name: 'Copy Every cable' }));
    await userEvent.click(screen.getByRole('menuitem', { name: words.copyTo }));
    const dialog = screen.getByRole('dialog');
    expect(within(dialog).queryByRole('switch')).toBeNull();
    expect(within(dialog).getByText(words.takesSmart)).toBeTruthy();
    await press(dialog, words.copy);
    await within(dialog).findByRole('heading', { name: 'Copied to Cuba Desk' });
    expect(sent(fetch).map(([, body]) => body)).toEqual([
      { kind: 'collection', id: collection.id, space: cuba.id, notes: false },
      { kind: 'collection', id: collection.id, space: cuba.id, notes: true },
      { kind: 'collection', id: smart.id, space: cuba.id },
    ]);
  });
});

describe('Send a Copy to…', () => {
  const people = [
    { id: 'erin', name: 'Erin' },
    { id: 'vida', name: 'Vida' },
  ];

  it('reads who is in the reader’s teams as it opens, and sends to the one they choose', async () => {
    const fetch = stubServer(
      answers([berlin], {
        '/api/v1/me/teammates': { people },
        'POST /api/v1/me/sent-copies': {
          record: { kind: 'note', with: [{ what: 'highlight', count: 2, found: 0 }, { what: 'prompt', count: 1, found: 0 }], tags: [] },
          notesLeft: 0,
        },
      }),
    );
    renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: 'Copy Berlin' });
    expect(askedFor(fetch, '/api/v1/me/teammates')).toBe(0);
    const dialog = await opened(words.sendTo);
    expect(within(dialog).getByRole('heading').textContent).toBe('Send a Copy of “Berlin”');
    const list = await within(dialog).findByRole<HTMLSelectElement>('combobox', { name: words.person });
    expect([...list.options].map((option) => option.text)).toEqual([words.choosePerson, 'Erin', 'Vida']);
    expect(heldOff(within(dialog).getByRole('button', { name: words.send }))).toBe(true);
    await userEvent.selectOptions(list, 'Erin');
    await press(dialog, words.send);
    expect(document.activeElement).toBe(await within(dialog).findByRole('heading', { name: 'Sent to Erin' }));
    expect([...dialog.querySelectorAll('p:not([role])')].map((line) => line.textContent)).toEqual([words.waits, 'The copy took 2 highlights and 1 prompt with it.']);
    expect(within(dialog).queryByRole('link')).toBeNull();
    expect(sent(fetch)).toEqual([['/api/v1/me/sent-copies', { kind: 'tag', id: tag.id, person: 'erin' }]]);
  });

  it.each([
    ['is refused', true],
    ['is made', false],
  ])('chooses no one in the place of a teammate who has gone before it %s', async (_when, pressed) => {
    let there = people;
    const fetch = stubServer(
      answers([cuba], {
        '/api/v1/me/teammates': () => ({ people: there }),
        'POST /api/v1/me/sent-copies': new ProblemAnswer(404, 'NOT_A_TEAMMATE', 'erin is in no team with you, so nothing was sent.'),
      }),
    );
    const { client } = renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.sendTo);
    const list = await within(dialog).findByRole<HTMLSelectElement>('combobox');
    await userEvent.selectOptions(list, 'Erin');
    there = people.slice(1);
    if (pressed) await press(dialog, words.send);
    // As it is once the window is come back to.
    else await act(() => client.invalidateQueries({ queryKey: ['teammates'] }));
    await waitFor(() => expect([...list.options].map((option) => option.text)).toEqual([words.choosePerson, 'Vida']));
    expect(list.value).toBe('');
    await press(dialog, words.send);
    expect(sent(fetch)).toHaveLength(pressed ? 1 : 0);
  });

  it('has nobody to send to in a team of one, and says so', async () => {
    stubServer(answers([cuba], { '/api/v1/me/teammates': { people: [] } }));
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.sendTo);
    expect(await within(dialog).findByText(words.noPeople)).toBeTruthy();
    expect(within(dialog).getAllByRole('button').map((button) => button.textContent)).toEqual([words.cancel]);
  });

  it.each([
    ['NOT_A_TEAMMATE', 'Erin is no longer in a team with you, so the copy wasn’t sent.', 2],
    ['INBOX_FULL', 'Erin’s inbox is full, so the copy wasn’t sent. You can send it once they have kept or dismissed a copy that waits there.', 1],
  ])('says %s by the teammate’s name', async (code, line, reads) => {
    const fetch = stubServer(
      answers([cuba], {
        '/api/v1/me/teammates': { people },
        'POST /api/v1/me/sent-copies': new ProblemAnswer(code === 'INBOX_FULL' ? 409 : 404, code, 'No person erin.'),
      }),
    );
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened(words.sendTo);
    await userEvent.selectOptions(await within(dialog).findByRole('combobox'), 'Erin');
    await press(dialog, words.send);
    expect((await within(dialog).findByRole('alert')).textContent).toBe(line);
    await waitFor(() => expect(askedFor(fetch, '/api/v1/me/teammates')).toBe(reads));
  });
});
