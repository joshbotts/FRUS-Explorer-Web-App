// A document in a team's space (PLAN's S40a), where a team's note read beside one's own opens: its address names the note, and
// the reader is taken to it once, in the rail's Notes, wherever those stood, and keeps their place if they have gone on. The
// rail there is the team's alone, and asks for no other team's notes. This file's page is in the team's space from the first,
// as a page is for as long as it lives.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { Me } from '../api/types';
import { copy } from '../copy';
import { resetPreferences } from '../settings/preferences';
import { gate } from '../test/held';
import { me, note, noteSummary } from '../test/notes';
import { preferences } from '../test/research';
import { coverage, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { teamNoteAddress } from './teamNoteRules';

const cuba = vi.hoisted(() => {
  const id = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
  window.history.replaceState(null, '', `/teams/${id}/browse`);
  return id;
});

const volume = 'frus1961-63v06';
const desk = { id: cuba, name: 'Cuba Desk', kind: 'team', role: 'editor' };
const berlin = { id: 'team-0a1b2c3d-4e5f-4061-8273-94a5b6c7d8e9', name: 'Berlin Desk', kind: 'team', role: 'viewer' };
const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
const [one, two] = [noteSummary({ id: 'A0000000-0000-4000-8000-000000000000', bodyText: 'The blockade.' }), noteSummary({ id: 'B0000000-0000-4000-8000-000000000000', bodyText: 'The wall.' })];
const gone = 'C0000000-0000-4000-8000-000000000000';

const theirs = (documentId: string, part: string) => `/api/v1/spaces/${cuba}/volumes/${volume}/documents/${documentId}/${part}`;
const list = (documentId: string, items: unknown[] = []) => ({ volumeId: volume, documentId, items });
const answers = {
  '/readyz': ready,
  '/api/v1/auth/session': { auth: 'local', signedIn: true },
  '/api/v1/me': eli,
  '/api/v1/me/spaces': { spaces: [berlin, desk] },
  '/api/v1/me/preferences': preferences,
  [`/api/v1/spaces/${cuba}/projects`]: { total: 0, items: [] },
  '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
  ...Object.fromEntries(
    ['d1', 'd2'].flatMap((documentId) => {
      const document = { documentId, volumeId: volume, header: documentId, displayTitle: `The document ${documentId}`, isEditorialNote: false, inIndex: true };
      return [
        [`/api/v1/volumes/${volume}/documents/${documentId}`, { document, canonicalURL: '', teiAvailable: true, ...(documentId === 'd1' ? { next: { documentId: 'd2', readable: true } } : {}) }],
        [`/api/v1/volumes/${volume}/documents/${documentId}/html`, {}],
        ...['summaries', 'notes', 'tags', 'highlights', 'collections'].map((part) => [theirs(documentId, part), list(documentId)]),
      ];
    }),
  ),
  [theirs('d1', 'notes')]: list('d1', [one, two]),
};

/** The address in the team's space of `note` on the first document, as the link to it beside one's own has it, under the space's path. */
const at = (note: string) => teamNoteAddress(cuba, volume, 'd1', note).slice(`/teams/${cuba}`.length);
const row = (text: string) => screen.findByRole('button', { name: new RegExp(`^${text}`) });
const settle = (time = 50) => act(() => new Promise<void>((done) => setTimeout(done, time)));
const pathsOf = (fetch: ReturnType<typeof stubServer>) => fetch.mock.calls.map(([url]) => new URL(url, 'http://localhost').pathname);
/** A minute goes by, after which a list of notes is out of date. */
const later = () => {
  const then = Date.now() + 61_000;
  vi.spyOn(Date, 'now').mockImplementation(() => then);
};
/** The window come back to a minute later, when the notes are read again. */
const comeBackLater = () => {
  later();
  act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
};
/** Goes on in the app to a document, its rail open, and to a note on it if one is given. */
async function goTo({ router }: ReturnType<typeof renderAt>, documentId: 'd1' | 'd2', researchNote?: string) {
  await act(() => router.navigate({ to: '/doc/$volumeId/$documentId', params: { volumeId: volume, documentId }, search: { rail: 'research', researchNote } }));
  await screen.findByRole('heading', { level: 1, name: `The document ${documentId}` });
}
/** And back to the first. */
async function goBack({ router }: ReturnType<typeof renderAt>) {
  act(() => router.history.back());
  await screen.findByRole('heading', { level: 1, name: 'The document d1' });
}
/** The reader is taken to the row of `text`, which is in the rail or comes to be. */
const takenTo = (text: string) => waitFor(async () => expect(document.activeElement).toBe(await row(text)));
/** What the server answers with either note to open in its editor, by the plain field. */
const toOpen = { ...answers, ...Object.fromEntries([one, two].map(({ id, bodyText }) => [`/api/v1/spaces/${cuba}/notes/${id}`, note({ id, bodyText })])) };
async function editor(text: string): Promise<HTMLElement> {
  window.localStorage.setItem('frus.notes.editor.richText', 'false');
  fireEvent.click(await row(text));
  return screen.findByRole('dialog', { name: 'Edit Note' });
}
/** What has been brought into view, which jsdom, laying nothing out, does not do. */
let shown: Element[];

beforeEach(() => {
  resetPreferences();
  window.localStorage.clear();
  shown = [];
  Element.prototype.scrollIntoView = function () {
    shown.push(this);
  };
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  Reflect.deleteProperty(Element.prototype, 'scrollIntoView');
});

describe('a team’s rail', () => {
  it('is the team’s alone, and asks for the notes of no other team', async () => {
    const fetch = stubServer(answers);
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await row('The blockade');
    await settle();
    expect(pathsOf(fetch).filter((path) => path.includes('team-notes') || path.includes(berlin.id))).toEqual([]);
    expect(screen.queryByRole('button', { name: /^Notes in / })).toBeNull();
    const rail = screen.getByRole('complementary', { name: 'Research' });
    expect(within(rail).getAllByRole('heading', { level: 3 })).toHaveLength(6);
    // Nothing is named, so the reader is taken nowhere.
    expect(document.activeElement).toBe(document.body);
    expect(shown).toEqual([]);
  });
});

describe('an address that names a note', () => {
  it('opens the rail’s Notes, however they were left, with the note in view, focused and marked, and its editor for the reader to open', async () => {
    window.localStorage.setItem('frus.research.notes', 'closed');
    stubServer(answers);
    renderAt(at(two.id), { askSession: true });
    const named = await row('The wall');
    await waitFor(() => expect(document.activeElement).toBe(named));
    expect(shown).toEqual([named]);
    expect(named.getAttribute('aria-current')).toBe('true');
    expect((await row('The blockade')).hasAttribute('aria-current')).toBe(false);
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(screen.queryByText(copy.teamNotes.notHere)).toBeNull();
    // Taken there once: a list read again, and Notes closed and opened, leave the reader where they are.
    act(() => (document.activeElement as HTMLElement).blur());
    act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    await settle();
    const toggle = screen.getByRole('button', { name: 'Notes, 2 notes' });
    fireEvent.click(toggle);
    expect(toggle.getAttribute('aria-expanded')).toBe('false');
    fireEvent.click(toggle);
    await settle();
    expect(document.activeElement).toBe(document.body);
    expect(shown).toHaveLength(1);
  });

  it('waits for the summary above the notes, which would move them', async () => {
    const above = gate();
    stubServer({ ...answers, [theirs('d1', 'summaries')]: () => above.opened.then(() => list('d1')) });
    renderAt(at(two.id), { askSession: true });
    const named = await row('The wall');
    await settle();
    expect(document.activeElement).toBe(document.body);
    await act(async () => above.open());
    await waitFor(() => expect(document.activeElement).toBe(named));
  });

  it('takes the focus from the heading of the page or of the rail, and from nothing the reader has gone on to', async () => {
    for (const [name, place, taken] of [
      ['the page’s heading', () => screen.getByRole('heading', { level: 1 }), true],
      ['the rail’s heading', () => screen.getByRole('heading', { level: 2, name: 'Research' }), true],
      ['a control', () => screen.getByRole('button', { name: 'Cite' }), false],
    ] as const) {
      const notes = gate();
      stubServer({ ...answers, [theirs('d1', 'notes')]: () => notes.opened.then(() => list('d1', [one, two])) });
      renderAt(at(two.id), { askSession: true });
      await screen.findByRole('complementary', { name: 'Research' });
      await settle();
      act(() => place().focus());
      const held = document.activeElement;
      expect(held, name).not.toBe(document.body);
      await act(async () => notes.open());
      const named = await row('The wall');
      await settle();
      expect(document.activeElement, name).toBe(taken ? named : held);
      expect(shown, name).toEqual(taken ? [named] : []);
      expect(named.getAttribute('aria-current')).toBe('true');
      cleanup();
      shown = [];
    }
  });

  it('opens Notes that were folded on the next document, as the reader goes back', async () => {
    stubServer(answers);
    const page = renderAt(at(two.id), { askSession: true });
    await takenTo('The wall');
    await goTo(page, 'd2');
    const toggle = screen.getByRole('button', { name: 'Notes' });
    fireEvent.click(toggle);
    expect(toggle.getAttribute('aria-expanded')).toBe('false');
    await goBack(page);
    await takenTo('The wall');
    expect(shown).toHaveLength(2);
  });

  it('takes no one there later who had gone on, as they fold Notes and open them again', async () => {
    const notes = gate();
    stubServer({ ...answers, [theirs('d1', 'notes')]: () => notes.opened.then(() => list('d1', [one, two])) });
    renderAt(at(two.id), { askSession: true });
    await screen.findByRole('complementary', { name: 'Research' });
    await settle();
    act(() => screen.getByRole('button', { name: 'Cite' }).focus());
    await act(async () => notes.open());
    await row('The wall');
    await settle();
    act(() => (document.activeElement as HTMLElement).blur());
    const toggle = screen.getByRole('button', { name: 'Notes, 2 notes' });
    fireEvent.click(toggle);
    fireEvent.click(toggle);
    await settle();
    expect(shown).toEqual([]);
    expect(document.activeElement).toBe(document.body);
  });

  it('says so where the note is not there, and takes the reader to that', async () => {
    stubServer(answers);
    renderAt(at(gone), { askSession: true });
    const line = await screen.findByText(copy.teamNotes.notHere);
    await waitFor(() => expect(document.activeElement).toBe(line));
    expect(shown).toEqual([line]);
    expect(document.querySelector('[aria-current="true"].note-row')).toBeNull();
    // And stays, with the reader at it, as the notes are read again.
    cleanup();
    const again = gate();
    let reads = 0;
    stubServer({ ...answers, [theirs('d1', 'notes')]: () => (++reads === 1 ? list('d1', [one]) : again.opened.then(() => list('d1', [one]))) });
    renderAt(at(gone), { askSession: true });
    const said = await screen.findByText(copy.teamNotes.notHere);
    await waitFor(() => expect(document.activeElement).toBe(said));
    comeBackLater();
    await waitFor(() => expect(reads).toBe(2));
    await settle();
    expect(document.activeElement).toBe(said);
    await act(async () => again.open());
    await settle();
    expect(document.activeElement).toBe(said);
    // As it is where the document has no note at all.
    cleanup();
    stubServer({ ...answers, [theirs('d1', 'notes')]: list('d1') });
    renderAt(at(gone), { askSession: true });
    expect(await screen.findByText(copy.teamNotes.notHere)).toBeTruthy();
    // But not where the notes could not be read, which the section says.
    cleanup();
    stubServer({ ...answers, [theirs('d1', 'notes')]: new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The user store is busy.') });
    renderAt(at(gone), { askSession: true });
    expect(await screen.findByText('The user store is busy.')).toBeTruthy();
    expect(screen.queryByText(copy.teamNotes.notHere)).toBeNull();
  });

  it.each([
    ['as the page loaded', false],
    ['on Back, in a list read not a minute before', true],
  ])('says nothing of a note that its reader deletes there, found %s, nor once they have deleted another', async (_when, back) => {
    let items = [one, two];
    const deleting = ({ id }: typeof one) => ({
      [`DELETE /api/v1/spaces/${cuba}/notes/${id}`]: () => {
        items = items.filter((each) => each.id !== id);
        return null;
      },
    });
    stubServer({ ...toOpen, [theirs('d1', 'notes')]: () => list('d1', items), ...deleting(one), ...deleting(two) });
    const page = renderAt(at(two.id), { askSession: true });
    await takenTo('The wall');
    if (back) {
      await goTo(page, 'd2');
      await goBack(page);
      await takenTo('The wall');
    }
    // Nor for a moment.
    const said = vi.fn();
    const watch = new MutationObserver(() => void (screen.queryByText(copy.teamNotes.notHere) && said()));
    watch.observe(document, { childList: true, subtree: true });
    for (const [text, left] of [['The wall', 'Notes, 1 note'], ['The blockade', 'Notes']] as const) {
      fireEvent.click(await within(await editor(text)).findByRole('button', { name: 'Delete' }));
      fireEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete Note?' })).getByRole('button', { name: 'Delete' }));
      await waitFor(() => expect(screen.queryByText(`${text}.`)).toBeNull());
      await settle();
      expect(document.activeElement).toBe(screen.getByRole('button', { name: left }));
    }
    watch.disconnect();
    expect(said).not.toHaveBeenCalled();
    // But the address says it of the note to whoever comes to it from then on.
    await goTo(page, 'd2');
    await goBack(page);
    expect(await screen.findByText(copy.teamNotes.notHere)).toBeTruthy();
  });

  it.each([
    ['as the page loaded', 0],
    ['on Back, in a list read not a minute before', 1],
    ['on Back, in a list older than that, which has it still once it is read again', 2],
  ])('says so of one, found %s, that another member deletes once the reader has read it, and gives them that with the page where it stands', async (_when, minutes) => {
    let items = [one, two];
    let answered = Promise.resolve();
    stubServer({ ...toOpen, [theirs('d1', 'notes')]: () => answered.then(() => list('d1', items)) });
    const page = renderAt(at(two.id), { askSession: true });
    await takenTo('The wall');
    if (minutes > 0) {
      await goTo(page, 'd2');
      if (minutes > 1) later();
      await goBack(page);
      await takenTo('The wall');
      await settle();
    }
    const before = [...shown];
    fireEvent.click(await within(await editor('The wall')).findByRole('button', { name: 'Discard' }));
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    await takenTo('The wall');
    const again = gate();
    [items, answered] = [[one], again.opened];
    comeBackLater();
    await settle();
    await act(async () => again.open());
    const line = await screen.findByText(copy.teamNotes.notHere);
    await waitFor(() => expect(document.activeElement).toBe(line));
    // They may have scrolled on meanwhile.
    expect(shown).toEqual(before);
  });

  it('brings into view the note of another address on the same document, though they were taken to one there', async () => {
    stubServer(answers);
    const page = renderAt(at(two.id), { askSession: true });
    await takenTo('The wall');
    act(() => (document.activeElement as HTMLElement).blur());
    await goTo(page, 'd1', one.id);
    await takenTo('The blockade');
    expect(shown).toEqual([await row('The wall'), await row('The blockade')]);
  });

  it('takes the reader on to the line from a note in a list kept from before, once it is read again without it', async () => {
    const again = gate();
    let reads = 0;
    stubServer({ ...answers, [theirs('d1', 'notes')]: () => (++reads === 1 ? list('d1', [one, two]) : again.opened.then(() => list('d1', [one]))) });
    const page = renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await row('The wall');
    later();
    await goTo(page, 'd2');
    await goTo(page, 'd1', two.id);
    const named = await row('The wall');
    await waitFor(() => expect(document.activeElement).toBe(named));
    await waitFor(() => expect(reads).toBe(2));
    await act(async () => again.open());
    const line = await screen.findByText(copy.teamNotes.notHere);
    await waitFor(() => expect(document.activeElement).toBe(line));
    expect(shown).toEqual([named, line]);
  });

  it.each([
    ['the note', 'without it', [one], [one, two]],
    ['the line', 'with it', [one, two], [one]],
    ['the line', 'without it', [one], [one]],
  ])('goes to %s once the notes are read, a list kept from before %s having failed to be read again', async (_what, _kept, kept, items) => {
    let given: () => unknown = () => list('d1', kept);
    stubServer({ ...answers, [theirs('d1', 'notes')]: () => given() });
    const page = renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await row('The blockade');
    later();
    await goTo(page, 'd2');
    given = () => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The user store is busy.');
    await goTo(page, 'd1', two.id);
    await screen.findByText('The user store is busy.');
    await settle();
    given = () => list('d1', items);
    comeBackLater();
    await row('The blockade');
    await waitFor(() => expect(document.activeElement).toBe(items.includes(two) ? screen.getByRole('button', { name: /^The wall/ }) : screen.getByText(copy.teamNotes.notHere)));
    expect(shown.at(-1)).toBe(document.activeElement);
  });

  it('says nothing is missing from a list kept from before until it is read again', async () => {
    const again = gate();
    let reads = 0;
    stubServer({ ...answers, [theirs('d1', 'notes')]: () => (++reads === 1 ? list('d1', [one]) : again.opened.then(() => list('d1', [one, two]))) });
    const page = renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await row('The blockade');
    later();
    await goTo(page, 'd2');
    await goTo(page, 'd1', two.id);
    await row('The blockade');
    await waitFor(() => expect(reads).toBe(2));
    await settle();
    expect(screen.queryByText(copy.teamNotes.notHere)).toBeNull();
    await act(async () => again.open());
    const named = await row('The wall');
    await waitFor(() => expect(shown).toEqual([named]));
  });

  it('is left with the document, or with its rail, and gone back to with the reader taken to the note again', async () => {
    stubServer(answers);
    const page = renderAt(at(two.id), { askSession: true });
    const { router } = page;
    await takenTo('The wall');
    await goTo(page, 'd2');
    expect(router.state.location.searchStr).toBe('?rail=research');
    await goBack(page);
    const named = await row('The wall');
    await waitFor(() => expect(shown).toHaveLength(2));
    expect(shown[1]).toBe(named);
    fireEvent.click(screen.getByRole('button', { name: 'Close' }));
    await waitFor(() => expect(router.state.location.searchStr).toBe(''));
    fireEvent.click(screen.getByRole('button', { name: 'Research' }));
    expect((await row('The wall')).hasAttribute('aria-current')).toBe(false);
    expect(router.state.location.searchStr).toBe('?rail=research');
    // The next document's address names none.
    await goTo(page, 'd1', two.id);
    expect(screen.getByRole('link', { name: /Next/ }).getAttribute('href')).toBe(`/teams/${cuba}/doc/${volume}/d2?rail=research`);
  });

  it('is read in either case, and is none where it is no note’s id', async () => {
    stubServer(answers);
    renderAt(at(two.id.toLowerCase()), { askSession: true });
    await waitFor(async () => expect(document.activeElement).toBe(await row('The wall')));
    cleanup();
    shown = [];
    renderAt(at('fnote-1'), { askSession: true });
    await row('The wall');
    await settle();
    expect(screen.queryByText(copy.teamNotes.notHere)).toBeNull();
    expect(shown).toEqual([]);
  });
});
