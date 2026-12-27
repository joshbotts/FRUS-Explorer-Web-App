// Sort by Date's line and its Undo (PLAN's S42b; the app's L173), over a stand-in that answers as the server does. What the
// sort did is said under the toolbar, once for each sort; a sort made straight after another is sent with the orders of the
// one before, though it was pressed before that was answered; Undo is sent once however fast it is pressed, its line going at
// once and the keyboard back to the menu, and comes back where it fails; where someone else has changed the collection, it is
// refused, saying who, and offered again only over the order the sort left; and the line goes for good with the first change
// of that order, whoever made it.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { collectionQuery, type CollectionDetail, type CollectionEntry } from '../api/collections';
import type { RecordPerson } from '../api/types';
import { gate } from '../test/held';
import { sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader'], userData: true, csrfToken: 't' };
const owner: RecordPerson = { id: 'owner', name: 'Owner' };
const frank: RecordPerson = { id: 'frank', name: 'Frank' };

function entry(id: string, fields: Partial<CollectionEntry>): CollectionEntry {
  return {
    id,
    kind: 'document',
    sortOrder: 0,
    level: 1,
    depth: 0,
    documentId: '',
    volumeId: '',
    formattingKept: false,
    selectedNoteIds: [],
    selectedHighlightIds: [],
    canIndent: false,
    canOutdent: false,
    leftOut: false,
    isDuplicate: false,
    ...fields,
  };
}

const document_ = (id: string) => entry(id, { documentId: id, volumeId: 'frus1961-63v06' });

/** Dated as they are numbered, with a section between d3 and the two before it: by date d1 comes ahead of it, and d3 goes to the end. */
const all: Record<string, CollectionEntry> = {
  d3: document_('d3'),
  berlin: entry('berlin', { kind: 'heading', text: 'Berlin', depth: 1, sectionEnd: 4 }),
  d1: document_('d1'),
  d2: document_('d2'),
};
const arranged = ['d3', 'berlin', 'd2', 'd1'];
const byDate = ['d1', 'berlin', 'd2', 'd3'];
const bySection = ['d3', 'berlin', 'd1', 'd2'];
const moved = 'Sorted 3 documents by date. That moved 2 of them to another section.';
const inOrder = 'These documents were already in date order.';

type Orders = { before: string[]; after: string[] };
const same = (one: string[], other: string[]) => one.join() === other.join();
/** Each section's documents, those ahead of the first heading among them. */
const sections = (order: string[]) => order.join().split('berlin').map((each) => each.split(',').filter((id) => id !== ''));

/** The order the server's sort leaves: the documents by date through the places they hold, in all or in each section. */
function sorted(order: string[], scope: string): string[] {
  const within = sections(order);
  const inTurn = (scope === 'withinSections' ? within.map((each) => [...each].sort()) : [within.flat().sort()]).flat();
  return order.map((id) => (id === 'berlin' ? id : inTurn.shift()!));
}

/** Its line, from the reader's own order to the one it left. */
function sentence(before: string[], after: string[]): string {
  if (same(before, after)) return inOrder;
  const count = sections(before).flatMap((each, at) => each.filter((id) => !sections(after)[at]!.includes(id))).length;
  return count === 0 ? 'Sorted 3 documents by date.' : `Sorted 3 documents by date. That moved ${count} of them to another section.`;
}

let made = 0;

/** The server over one collection of its own: its order and version, and what each change does to them. */
function serving({ order = arranged, wait }: { order?: string[]; wait?: (route: string) => Promise<void> | undefined } = {}) {
  made += 1;
  // The page's own versions of a record outlive a test.
  const id = `C0110000-0000-4000-8000-0000000004${String(made).padStart(2, '0')}`;
  const path = `/api/v1/me/collections/${id}`;
  const now = { order, version: 1, by: owner, subtitle: undefined as string | undefined };
  const requests: { route: string; body: unknown; version: string | undefined }[] = [];
  let failing: ProblemAnswer | null = null;
  const stamp = () => ({ number: now.version, madeBy: owner, madeAt: '2026-12-20T15:00:00.000Z', changedBy: now.by, changedAt: '2026-12-20T15:04:00.000Z' });
  const shown = () => ({
    id,
    name: 'Berlin',
    listName: 'Berlin',
    subtitle: now.subtitle,
    version: stamp(),
    introductionFormattingKept: false,
    projectIds: [],
    takesHandAddedEntries: true,
    defaultBodyDepth: 'full',
    includeFootnotes: true,
    tocStyle: 'citation',
    includeNotes: true,
    bodyDepths: ['full', 'index'],
    bodyDepthsWithoutText: ['summaryOnly', 'index'],
    savedTemplates: [],
    opening: 'citation',
    citationStyle: 'historyAtState',
    apparatusBlocks: [],
    blockCoverage: [],
    apparatusSuggestions: [],
    wording: [],
    presets: [],
    prompts: [],
    ownSettings: [],
    documentCount: 3,
    volumesNotHeld: [],
    entries: now.order.map((each) => all[each]!),
  }) as unknown as CollectionDetail;
  /** Someone's change, in another window or of another member. */
  function change(to: Partial<typeof now>) {
    Object.assign(now, to);
    now.version += 1;
  }
  const answer = (route: string, make: (body: never) => unknown) => async (_: URL, init?: RequestInit) => {
    const { body, version } = sent(init);
    requests.push({ route, body, version });
    await wait?.(route);
    if (failing) return failing;
    if (version !== String(now.version)) return new ProblemAnswer(409, 'RECORD_CHANGED', 'Changed.', { record: { kind: 'collection', id, version: stamp() } });
    return make(body as never);
  };
  stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/me/projects': { items: [] },
    '/api/v1/me/preferences': {},
    [path]: async () => {
      await wait?.('read');
      return shown();
    },
    [`POST ${path}/sort`]: answer('sort', ({ scope, last }: { scope: string; last?: Orders }) => {
      const before = last && same(last.after, now.order) ? last.before : now.order;
      const after = sorted(now.order, scope);
      if (!same(now.order, after)) change({ order: after, by: owner });
      return { collection: shown(), sentence: sentence(before, after), undo: same(before, after) ? undefined : { before, after } };
    }),
    [`POST ${path}/sort/undo`]: answer('sort/undo', ({ undo }: { undo: Orders }) => {
      if (!same(undo.after, now.order)) return new ProblemAnswer(409, 'ORDER_CHANGED', 'This collection’s order has changed since it was sorted by date.');
      change({ order: undo.before, by: owner });
      return shown();
    }),
    [`POST ${path}/move`]: answer('move', ({ entryId, before }: { entryId: string; before: string | null }) => {
      const rest = now.order.filter((each) => each !== entryId);
      const at = before === null ? rest.length : rest.indexOf(before);
      change({ order: [...rest.slice(0, at), entryId, ...rest.slice(at)], by: owner });
      return shown();
    }),
  });
  const page = renderAt(`/collections/${id}`);
  return {
    now,
    change,
    /** The bodies of the requests a route has had, each with the version it named. */
    asked: (route: string) => requests.filter((each) => each.route === route).map(({ body, version }) => ({ ...(body as object), version })),
    fail: (with_: ProblemAnswer | null) => {
      failing = with_;
    },
    /** The page reads the collection again, as on coming back to its window. */
    readAgain: () => act(() => page.client.invalidateQueries({ queryKey: collectionQuery(id).queryKey })),
  };
}

/** The rows as they stand, by the names of their menus. */
const rows = () => screen.getAllByRole('button', { name: /^Actions: / }).map((button) => button.getAttribute('aria-label')!.replace('Actions: ', ''));
const line = () => document.querySelector('.sort-line p');
const undo = () => screen.queryByRole('button', { name: 'Undo' });
const menu = () => screen.findByRole('button', { name: 'Sort by Date' });

async function choose(scope: 'Across the Whole Collection' | 'Within Each Section' = 'Across the Whole Collection') {
  await userEvent.click(await menu());
  await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: scope }));
}

async function moves(row: string, item: 'Move Up' | 'Move Down') {
  await userEvent.click(screen.getByRole('button', { name: `Actions: ${row}` }));
  await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: item }));
}

/** What the editor's own live region says. */
const editorSays = () => document.querySelector('main p.visually-hidden[role="status"]')?.textContent;
const undoneLine = 'The documents are in the order they had before the sort.';

describe('Sort by Date', () => {
  it('says what it did, each time it is chosen, and Undo puts the reader’s own order back', async () => {
    const server = serving();
    await menu();
    expect(rows()).toEqual(['d3', 'Berlin', 'd2', 'd1']);
    expect(line()).toBeNull();
    await choose();
    await waitFor(() => expect(line()?.textContent).toBe(moved));
    expect(line()!.closest('[role="status"]')).toBeTruthy();
    expect(rows()).toEqual(['d1', 'Berlin', 'd2', 'd3']);
    // The second moves nothing, is sent with the first's orders, and says again what became of the reader's own.
    const first = line();
    await choose('Within Each Section');
    await waitFor(() => expect(line()).not.toBe(first));
    expect(line()!.textContent).toBe(moved);
    const orders = { before: arranged, after: byDate };
    expect(server.asked('sort')).toEqual([
      { scope: 'wholeCollection', version: '1' },
      { scope: 'withinSections', last: orders, version: '2' },
    ]);

    // Two presses, as fast as a double click gives them: the first takes the line and its button away.
    // Neither gives the button the focus, as no press of a pointer does in Safari.
    const press = undo()!;
    expect(press.getAttribute('aria-describedby')).toBe(line()!.id);
    fireEvent.click(press);
    fireEvent.click(press);
    expect(line()).toBeNull();
    expect(undo()).toBeNull();
    expect(document.activeElement).toBe(await menu());
    await waitFor(() => expect(editorSays()).toBe(undoneLine));
    expect(server.asked('sort/undo')).toEqual([{ undo: orders, version: '2' }]);
    expect(rows()).toEqual(['d3', 'Berlin', 'd2', 'd1']);
    // The next sort is of the reader's own order again.
    await choose();
    await waitFor(() => expect(line()?.textContent).toBe(moved));
    expect(server.asked('sort')[2]).toEqual({ scope: 'wholeCollection', version: '3' });
  });

  it('has nothing to undo where the documents were in date order', async () => {
    serving({ order: byDate });
    await choose();
    await waitFor(() => expect(line()?.textContent).toBe(inOrder));
    expect(undo()).toBeNull();
  });

  it('sends a second, pressed before the first is answered, with the first’s orders, and one Undo undoes both', async () => {
    const answers = gate();
    const server = serving({ wait: (route) => (route === 'sort' ? answers.opened : undefined) });
    await choose();
    await choose('Within Each Section');
    expect(server.asked('sort')).toHaveLength(1);
    answers.open();
    await waitFor(() => expect(server.asked('sort')).toHaveLength(2));
    expect(server.asked('sort')[1]).toEqual({ scope: 'withinSections', last: { before: arranged, after: byDate }, version: '2' });
    await waitFor(() => expect(undo()).toBeTruthy());
    await userEvent.click(undo()!);
    await waitFor(() => expect(rows()).toEqual(['d3', 'Berlin', 'd2', 'd1']));
  });

  it('is undone with a second that was pressed before it and not answered yet', async () => {
    const answers = gate();
    let hold = false;
    const server = serving({ wait: (route) => (hold && route === 'sort' ? answers.opened : undefined) });
    await choose('Within Each Section');
    await waitFor(() => expect(line()?.textContent).toBe('Sorted 3 documents by date.'));
    expect(server.now.order).toEqual(bySection);
    hold = true;
    await choose();
    await userEvent.click(undo()!);
    answers.open();
    await waitFor(() => expect(editorSays()).toBe(undoneLine));
    // By the orders the second left, which are the ones that stand.
    expect(server.asked('sort/undo')).toEqual([{ undo: { before: arranged, after: byDate }, version: '3' }]);
    // The second's line came with its answer, and went with the order it was of.
    await waitFor(() => expect(line()).toBeNull());
    expect(rows()).toEqual(['d3', 'Berlin', 'd2', 'd1']);
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('is not undone where someone else has changed the collection since, and offers it again over the order it left', async () => {
    const reading = gate();
    let hold = false;
    const server = serving({ wait: (route) => (hold && route === 'read' ? reading.opened : undefined) });
    await choose();
    await waitFor(() => expect(undo()).toBeTruthy());
    server.change({ subtitle: 'Frank’s', by: frank });
    hold = true;
    await userEvent.click(undo()!);
    expect((await screen.findByRole('alert')).textContent).toMatch(/^Frank changed this collection at .+ so your change wasn’t saved\. This page now shows it as it stands\.$/);
    expect(document.activeElement).toBe(await menu());
    // Until the page has read what Frank changed, which may be the order, there is nothing to offer.
    expect(undo()).toBeNull();
    reading.open();
    await waitFor(() => expect(line()?.textContent).toBe(moved));
    await userEvent.click(undo()!);
    await waitFor(() => expect(editorSays()).toBe(undoneLine));
    expect(server.asked('sort/undo').map(({ version }) => version)).toEqual(['2', '3']);
    expect(server.now).toMatchObject({ order: arranged, subtitle: 'Frank’s' });
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('is not undone where someone else has changed the order since, whose order the page then shows, with no more Undo', async () => {
    const server = serving();
    await choose();
    await waitFor(() => expect(undo()).toBeTruthy());
    const franks = ['berlin', 'd2', 'd1', 'd3'];
    server.change({ order: franks, by: frank });
    await userEvent.click(undo()!);
    expect((await screen.findByRole('alert')).textContent).toMatch(/^Frank changed this collection at /);
    await waitFor(() => expect(rows()).toEqual(['Berlin', 'd2', 'd1', 'd3']));
    expect(line()).toBeNull();
    expect(undo()).toBeNull();
    expect(server.now.order).toEqual(franks);
    // A sort of it is of Frank's order, and not of the one the refused Undo would have put back.
    await choose();
    await waitFor(() => expect(undo()).toBeTruthy());
    expect(server.asked('sort')[1]).toEqual({ scope: 'wholeCollection', version: '3' });
  });

  it('keeps its Undo where it fails, and the next sort still knows the order before both', async () => {
    const server = serving();
    await choose();
    await waitFor(() => expect(undo()).toBeTruthy());
    server.fail(new ProblemAnswer(503, 'STORE_BUSY', 'The store is busy.'));
    await userEvent.click(undo()!);
    expect((await screen.findByRole('alert')).textContent).toContain('The store is busy.');
    await waitFor(() => expect(undo()).toBeTruthy());
    expect(line()?.textContent).toBe(moved);
    server.fail(null);
    await choose('Within Each Section');
    await waitFor(() => expect(server.asked('sort')).toHaveLength(2));
    expect(server.asked('sort')[1]).toMatchObject({ last: { before: arranged, after: byDate } });
  });

  it('takes its line away with the first change of the order, for good, though a row moved away comes back', async () => {
    const server = serving();
    await choose();
    await waitFor(() => expect(undo()).toBeTruthy());
    await moves('d2', 'Move Down');
    await waitFor(() => expect(rows()).toEqual(['d1', 'Berlin', 'd3', 'd2']));
    await waitFor(() => expect(line()).toBeNull());
    await moves('d2', 'Move Up');
    await waitFor(() => expect(rows()).toEqual(['d1', 'Berlin', 'd2', 'd3']));
    expect(line()).toBeNull();
    await choose();
    await waitFor(() => expect(line()?.textContent).toBe(inOrder));
    expect(server.asked('sort')[1]).toEqual({ scope: 'wholeCollection', version: '4' });
  });

  it('keeps its line over a change that leaves the order, and hands the keyboard back to the menu where Undo goes by itself', async () => {
    const server = serving();
    await choose();
    await waitFor(() => expect(undo()).toBeTruthy());
    undo()!.focus();
    server.change({ subtitle: 'Frank’s', by: frank });
    await server.readAgain();
    expect(line()?.textContent).toBe(moved);
    expect(document.activeElement).toBe(undo());
    server.change({ order: arranged, by: frank });
    await server.readAgain();
    await waitFor(() => expect(undo()).toBeNull());
    expect(document.activeElement).toBe(await menu());
    expect(line()).toBeNull();
  });

  it('says so in a narrow window with the preview shown', async () => {
    vi.stubGlobal('matchMedia', (media: string) => ({ matches: media === '(max-width: 899.98px)', media, addEventListener() {}, removeEventListener() {} }));
    serving();
    await userEvent.click(await screen.findByRole('radio', { name: 'Preview' }));
    expect(screen.queryByRole('heading', { name: 'Contents' })).toBeNull();
    await choose();
    await waitFor(() => expect(line()?.textContent).toBe(moved));
    expect(undo()).toBeTruthy();
  });
});
