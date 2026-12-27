// The inbox in the header (PLAN's S39b), from one's own space: who has it, how many wait, what each is said to be, what becomes of
// one kept or dismissed, and where the focus goes as each goes from the list.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { CopyOutcome, InboxItem } from '../api/copies';
import { spacesQuery } from '../api/spaces';
import type { Me } from '../api/types';
import { copy } from '../copy';
import { heldOff, said } from '../test/access';
import { ownClock, passes, theirClock } from '../test/clock';
import { gate } from '../test/held';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { type Answer, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { pageGone, sharedBrowser, vida } from '../test/sharedBrowser';

const words = copy.copies;
const cuba = { id: 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061', name: 'Cuba Desk', kind: 'team', role: 'viewer' };
const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
const erin = { id: 'erin', name: 'Erin' };
const sentAt = '2026-12-27T16:11:00Z';
const book: InboxItem = {
  id: 'I1',
  kind: 'copy',
  from: erin,
  team: 'Cuba Desk',
  sentAt,
  copy: { kind: 'collection', name: 'Briefing book', documents: 12, with: [{ what: 'highlight', count: 2, found: 0 }], tags: ['Berlin', 'Cuba'] },
};
const note: InboxItem = {
  id: 'I2',
  kind: 'copy',
  from: erin,
  sentAt,
  copy: { kind: 'note', opening: 'Khrushchev’s letter', volumeId: 'frus1961-63v06', documentId: 'd1', with: [], tags: [] },
  documentTitle: '1. Telegram',
  volumeTitle: 'Kennedy-Khrushchev Exchanges',
};
const unread: InboxItem = { id: 'I3', kind: 'copy', from: erin, sentAt };
const kept: CopyOutcome = {
  kind: 'collection',
  id: 'C0000000-0000-4000-8000-000000000009',
  name: 'Briefing book',
  joined: false,
  with: [{ what: 'highlight', count: 2, found: 2 }],
  tagsFound: [],
  tagsMade: ['Cuba'],
  projectsLeft: [],
  notesLeft: 0,
};

/** A server with `waiting` in the inbox, which goes from it as it is answered. */
function server(waiting: InboxItem[], { spaces = [cuba], more = {} }: { spaces?: object[]; more?: Record<string, Answer> } = {}) {
  const inbox = { items: waiting };
  /** `answer`, once the item `id` has gone. */
  const without = (id: string, answer: CopyOutcome | null) => {
    inbox.items = inbox.items.filter((item) => item.id !== id);
    return answer;
  };
  const fetch = stubServer({
    '/readyz': ready,
    '/api/v1/auth/session': { auth: 'local', signedIn: true },
    '/api/v1/me': eli,
    '/api/v1/me/spaces': () => ({ spaces, inbox: inbox.items.length }),
    '/api/v1/me/inbox': () => ({ items: inbox.items }),
    '/api/v1/me/tags': { total: 0, items: [] },
    '/api/v1/me/projects': { total: 0, items: [] },
    '/api/v1/me/preferences': preferences,
    '/api/v1/me/collections': { total: 0, items: [] },
    ...Object.fromEntries(
      waiting.flatMap(({ id }) => [
        [`POST /api/v1/me/inbox/${id}/keep`, () => without(id, kept)],
        [`DELETE /api/v1/me/inbox/${id}`, () => without(id, null)],
      ]),
    ),
    ...more,
  });
  return { fetch, inbox };
}

const changes = (fetch: ReturnType<typeof stubServer>) =>
  fetch.mock.calls.filter(([, init]) => init?.method !== undefined && init.method !== 'GET').map(([url, init]) => `${init!.method} ${new URL(url, 'http://localhost').pathname}`);
const button = (name: string) => screen.findByRole('button', { name });

async function opened(name: string) {
  await userEvent.click(await button(name));
  const dialog = screen.getByRole('dialog');
  await within(dialog).findAllByRole('listitem');
  return dialog;
}
const rows = (dialog: HTMLElement) => within(dialog).queryAllByRole('listitem');
const inRow = (row: HTMLElement, name: string) => within(row).getByRole('button', { name });

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('the inbox’s button', () => {
  it('has how many wait, for someone in a team, and none of it for someone in no team with nothing waiting', async () => {
    server([book, note]);
    renderAt('/settings/tags', { askSession: true });
    expect((await button('Inbox 2 waiting')).closest('header')).toBeTruthy();
    cleanup();
    server([]);
    renderAt('/settings/tags', { askSession: true });
    expect(await button('Inbox')).toBeTruthy();
    cleanup();
    const { fetch } = server([], { spaces: [] });
    renderAt('/settings/tags', { askSession: true });
    await waitFor(() => expect(fetch.mock.calls.some(([url]) => url.endsWith('/api/v1/me/spaces'))).toBe(true));
    await screen.findByRole('heading', { level: 1 });
    expect(screen.queryByRole('button', { name: /^Inbox/ })).toBeNull();
  });

  it('is there for someone in no team for whom something waits, until they have answered it', async () => {
    server([note], { spaces: [] });
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened('Inbox 1 waiting');
    await userEvent.click(inRow(rows(dialog)[0]!, words.dismiss));
    await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: words.dismissConfirm }));
    await within(dialog).findByText(words.empty);
    await userEvent.click(within(dialog).getByRole('button', { name: words.done }));
    await waitFor(() => expect(screen.queryByRole('button', { name: /^Inbox/ })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1 })));
  });

  it('says that a copy has come when the list of teams is read again', async () => {
    const { inbox } = server([book]);
    const { client } = renderAt('/settings/tags', { askSession: true });
    await button('Inbox 1 waiting');
    expect(said()).not.toContain('Your inbox');
    inbox.items = [note, book];
    await act(() => client.invalidateQueries({ queryKey: spacesQuery.queryKey }));
    await button('Inbox 2 waiting');
    await waitFor(() => expect(said()).toBe('Your inbox has 1 new copy.'));
  });
});

describe('the inbox', () => {
  it('says of each who sent it, what it is, what comes with it and where from', async () => {
    server([book, note, unread]);
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened('Inbox 3 waiting');
    const time = copy.admin.time(sentAt);
    expect(rows(dialog).map((row) => [...row.querySelectorAll('h3, p')].map((line) => line.textContent))).toEqual([
      ['Erin sent you a collection, “Briefing book.”', '12 documents · 2 highlights', 'Tags: Berlin, Cuba', `From Cuba Desk · ${time}`],
      ['Erin sent you a research note on “1. Telegram.”', 'Khrushchev’s letter', 'Kennedy-Khrushchev Exchanges', time],
      ['Erin sent you a copy that this server can’t read. You can only dismiss it.', time],
    ]);
    expect(rows(dialog).map((row) => within(row).getAllByRole('button').map((each) => each.textContent))).toEqual([
      [words.keep, words.dismiss],
      [words.keep, words.dismiss],
      [words.dismiss],
    ]);
    // Each button is told from the next by the sentence over it.
    const keep = inRow(rows(dialog)[1]!, words.keep);
    expect(document.getElementById(keep.getAttribute('aria-describedby')!)!.textContent).toContain('1. Telegram');
  });

  it('keeps one, says what became of it over the rest, and leads to it', async () => {
    const answer = gate();
    const { fetch, inbox } = server([book, note], {
      more: {
        'POST /api/v1/me/inbox/I1/keep': () =>
          answer.opened.then(() => {
            inbox.items = [note];
            return kept;
          }),
      },
    });
    const { router } = renderAt('/settings/tags', { askSession: true });
    const dialog = await opened('Inbox 2 waiting');
    await userEvent.click(inRow(rows(dialog)[0]!, words.keep));
    expect(within(dialog).getByRole('status').textContent).toBe(words.keeping);
    expect(rows(dialog).flatMap((row) => within(row).getAllByRole('button')).every(heldOff)).toBe(true);
    await userEvent.click(inRow(rows(dialog)[1]!, words.keep));
    await userEvent.click(within(dialog).getByRole('button', { name: words.done }));
    expect(changes(fetch)).toEqual(['POST /api/v1/me/inbox/I1/keep']);
    answer.open();
    const heading = await within(dialog).findByRole('heading', { name: '“Briefing book” is now in your own space' });
    expect(document.activeElement).toBe(heading);
    expect([...heading.parentElement!.querySelectorAll('p')].map((line) => line.textContent)).toEqual([
      'The copy uses 2 highlights that your own space already had.',
      'The tag “Cuba” is new in your own space.',
      words.showKept,
    ]);
    expect(rows(dialog).map((row) => within(row).getByRole('heading').textContent)).toEqual(['Erin sent you a research note on “1. Telegram.”']);
    expect(document.querySelector('.inbox-way .count')!.textContent).toBe('1');
    const way = within(dialog).getByRole('link', { name: words.showKept });
    expect(way.getAttribute('href')).toBe(`/collections/${kept.id}`);
    await userEvent.click(way);
    await waitFor(() => expect(router.state.location.pathname).toBe(`/collections/${kept.id}`));
    expect(screen.queryByRole('dialog')).toBeNull();
  });

  it('has the page behind it read what it lists again once one is kept', async () => {
    const page = { allAnnotated: 0, hasNotes: 0, notes: 0, collections: [], tags: [], highlightColors: [], updated: 0 };
    const { fetch } = server([book], {
      more: { '/api/v1/me/research': page, '/api/v1/me/research/documents': { group: 'allAnnotated', total: 0, items: [] } },
    });
    renderAt('/research', { askSession: true });
    const dialog = await opened('Inbox 1 waiting');
    const reads = (path: string) => fetch.mock.calls.filter(([url]) => new URL(url, 'http://localhost').pathname === path).length;
    await waitFor(() => expect(reads('/api/v1/me/research/documents')).toBe(1));
    await userEvent.click(inRow(rows(dialog)[0]!, words.keep));
    await waitFor(() => expect([reads('/api/v1/me/research'), reads('/api/v1/me/research/documents')]).toEqual([2, 2]));
  });

  it('asks before it dismisses one, and gives the focus to the next, and after the last to its heading', async () => {
    const { fetch } = server([book, note]);
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened('Inbox 2 waiting');
    const first = inRow(rows(dialog)[0]!, words.dismiss);
    await userEvent.click(first);
    let question = screen.getByRole('alertdialog');
    expect(document.activeElement).toBe(within(question).getByRole('button', { name: words.cancel }));
    expect(within(question).getByText('The copy is deleted from your inbox. To have it after that, ask Erin to send it again.')).toBeTruthy();
    await userEvent.click(within(question).getByRole('button', { name: words.cancel }));
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(changes(fetch)).toEqual([]);
    expect(document.activeElement).toBe(first);
    for (const left of [1, 0]) {
      await userEvent.click(inRow(rows(dialog)[0]!, words.dismiss));
      question = screen.getByRole('alertdialog');
      await userEvent.click(within(question).getByRole('button', { name: words.dismissConfirm }));
      await waitFor(() => expect(rows(dialog)).toHaveLength(left));
      await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
      await waitFor(() => expect(said()).toBe(words.dismissed));
      const next = left > 0 ? inRow(rows(dialog)[0]!, words.keep) : within(dialog).getByRole('heading', { name: words.inbox });
      await waitFor(() => expect(document.activeElement).toBe(next));
    }
    expect(changes(fetch)).toEqual(['DELETE /api/v1/me/inbox/I1', 'DELETE /api/v1/me/inbox/I2']);
    expect(within(dialog).getByRole('status').textContent).toBe(words.empty);
  });

  it('takes out one that was answered elsewhere, and says that it’s gone', async () => {
    const { inbox } = server([book, note], {
      more: {
        'POST /api/v1/me/inbox/I1/keep': () => {
          inbox.items = [note];
          return new ProblemAnswer(404, 'INBOX_ITEM_NOT_FOUND', 'Nothing in your inbox is I1.');
        },
      },
    });
    renderAt('/settings/tags', { askSession: true });
    const dialog = await opened('Inbox 2 waiting');
    await userEvent.click(inRow(rows(dialog)[0]!, words.keep));
    expect((await within(dialog).findByRole('alert')).textContent).toBe(words.gone);
    await waitFor(() => expect(rows(dialog)).toHaveLength(1));
    expect(document.querySelector('.inbox-way .count')!.textContent).toBe('1');
  });
});

describe('an inbox left open', () => {
  afterEach(() => {
    pageGone();
    theirClock();
    vi.restoreAllMocks();
  });

  it('has what has come since within a minute, and never what waits for someone who has taken the browser over', async () => {
    ownClock();
    const waiting: Record<string, InboxItem[]> = { eli: [book], vida: [note] };
    // Through a proxy that passes on nothing of whose page asks, so that the server gives whatever is whoever's is there.
    const { at, fetch } = sharedBrowser(
      {
        '/api/v1/me/spaces': () => ({ spaces: [cuba], inbox: waiting[at.who!.userId]!.length }),
        '/api/v1/me/inbox': () => ({ items: waiting[at.who!.userId]! }),
        '/api/v1/me/tags': { total: 0, items: [] },
        '/api/v1/me/preferences': preferences,
      },
      { auth: 'header', unheard: true },
    );
    renderAt('/settings/tags', { askSession: true });
    fireEvent.click(await button('Inbox 1 waiting'));
    const dialog = screen.getByRole('dialog');
    await waitFor(() => expect(rows(dialog)).toHaveLength(1));
    waiting.eli = [unread, book];
    await passes(60_100);
    expect(rows(dialog)).toHaveLength(2);
    expect(document.querySelector('.inbox-way .count')!.textContent).toBe('2');
    at.who = vida;
    const before = fetch.mock.calls.length;
    await passes(120_100);
    expect(fetch.mock.calls.slice(before).map(([url]) => String(url))).not.toContain('/api/v1/me/inbox');
    expect(document.body.textContent).not.toContain('1. Telegram');
  });

  it('has nothing back that was answered while it was being read', async () => {
    ownClock();
    const inbox = { items: [book, note] };
    // Held back in turn: the reading under way as one is dismissed, and then whose page this is, which is asked before the next reading.
    const held: { reading?: ReturnType<typeof gate>; reader?: ReturnType<typeof gate> } = {};
    const { at } = sharedBrowser(
      {
        '/api/v1/me': async () => {
          await held.reader?.opened;
          return { ...at.who, auth: 'header' };
        },
        '/api/v1/me/spaces': () => ({ spaces: [cuba], inbox: inbox.items.length }),
        '/api/v1/me/inbox': async (_: URL, init?: RequestInit) => {
          const { items } = inbox;
          await held.reading?.opened;
          // As the browser gives no answer to what has been let go.
          init?.signal?.throwIfAborted();
          return { items };
        },
        'DELETE /api/v1/me/inbox/I1': () => {
          held.reader = gate();
          inbox.items = [note];
          return null;
        },
        '/api/v1/me/tags': { total: 0, items: [] },
        '/api/v1/me/preferences': preferences,
      },
      { auth: 'header', unheard: true },
    );
    renderAt('/settings/tags', { askSession: true });
    fireEvent.click(await button('Inbox 2 waiting'));
    const dialog = screen.getByRole('dialog');
    await waitFor(() => expect(rows(dialog)).toHaveLength(2));
    held.reading = gate();
    await passes(60_100);
    fireEvent.click(inRow(rows(dialog)[0]!, words.dismiss));
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: words.dismissConfirm }));
    await waitFor(() => expect(rows(dialog)).toHaveLength(1));
    held.reading.open();
    await passes(100);
    expect([rows(dialog).length, document.querySelector('.inbox-way .count')!.textContent]).toEqual([1, '1']);
    held.reader!.open();
    await passes(100);
    expect([rows(dialog).length, document.querySelector('.inbox-way .count')!.textContent]).toEqual([1, '1']);
  });
});
