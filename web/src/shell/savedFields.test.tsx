// The fields that save themselves (useSaver.ts), on their screens (PLAN's S39c): what was typed in one stays on the page while the
// server is out of reach, and isn't taken for another record's; one refused because its record changed says what that reads now;
// each names the version that last held what it shows; and a record read before a save doesn't put back what it changed.
import { act, cleanup, fireEvent, screen, waitFor } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { CollectionDetail, CollectionEntry } from '../api/collections';
import type { NoteRun } from '../api/types';
import { copy } from '../copy';
import { gate } from '../test/held';
import { me, sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { forgetWords } from './unsaved';

// The formatting editor stands in here by a field that takes its text as it opens, and gives what is typed in it plain.
vi.mock('../editor/RichTextEditor', async () => {
  const React = await import('react');
  function FakeEditor(props: { text: string; label: string; unsaved: boolean; onChange: (runs: NoteRun[]) => void }) {
    const [text, setText] = React.useState(props.text);
    return React.createElement('textarea', {
      'aria-label': props.label,
      'data-unsaved': props.unsaved,
      value: text,
      onChange: (event: { target: { value: string } }) => {
        setText(event.target.value);
        props.onChange(plain(event.target.value));
      },
    });
  }
  return { default: FakeEditor };
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  forgetWords();
});

const plain = (text: string, bold = false): NoteRun[] => [{ text, bold, italic: false, underline: false }];
const one = 'C0110000-0000-4000-8000-000000000001';
const two = 'C0110000-0000-4000-8000-000000000002';
const collection = `/api/v1/me/collections/${one}`;
const visit = `/api/v1/me/visits/${one}`;
const stamp = (number: number) => ({ number, madeBy: null, madeAt: null, changedBy: { id: 'frank', name: 'Frank' }, changedAt: '2026-12-20T15:04:00.000Z' });
const changed = (kind: string, number: number, id = one) => new ProblemAnswer(409, 'RECORD_CHANGED', 'Changed.', { record: { kind, id, version: stamp(number) } });
const busy = new ProblemAnswer(503, 'STORE_BUSY', 'The store is busy.');
const unreachable = () => {
  throw new TypeError('No connection.');
};

const entry = (fields: Partial<CollectionEntry> & Pick<CollectionEntry, 'id' | 'kind'>) =>
  ({ sortOrder: 0, level: 1, depth: 0, documentId: '', volumeId: '', formattingKept: false, selectedNoteIds: [], selectedHighlightIds: [], ...fields }) as CollectionEntry;
const heading = (text: string) => entry({ id: 'E1', kind: 'heading', text, depth: 1, sectionEnd: 1 });
const block = (text: string) => entry({ id: 'E1', kind: 'prose', text });

const berlin = (version: number, fields: Partial<CollectionDetail> = {}) =>
  ({
    id: one, name: 'Berlin', listName: 'Berlin', introductionFormattingKept: false, projectIds: [], takesHandAddedEntries: true, defaultBodyDepth: 'full',
    tocStyle: 'citation', bodyDepths: ['full', 'index'], bodyDepthsWithoutText: ['index'], savedTemplates: [], documentsSummary: '', opening: 'citation',
    citationStyle: 'historyAtState', apparatusSummary: '', apparatusBlocks: [], blockCoverage: [], apparatusSuggestions: [], wording: [], presets: [],
    prompts: [], ownSettings: [], documentCount: 0, volumesNotHeld: [], entries: [], version: stamp(version), ...fields,
  }) as unknown as CollectionDetail;
const plan = (id: string, name: string, version: number) => ({
  id, name, displayName: name, projectIds: [], tiers: [], documentCount: 0, indexedDocumentCount: 0, served: true, deliverables: {}, sections: [],
  storedTargets: [], documents: [], version: stamp(version),
});

function server(answers: Record<string, unknown>) {
  const fetch = stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/me/projects': { items: [] },
    '/api/v1/me/preferences': {},
    '/api/v1/me/visits': { total: 0, items: [] },
    ...answers,
  });
  /** The changes sent: where, the version each named, and what it held. */
  const changes = () =>
    fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([url, init]) => [new URL(url, 'http://localhost').pathname, sent(init).version, sent(init).body]);
  return { changes };
}

/** The field of a name, on the page. */
const field = (name: string) => screen.findByRole<HTMLInputElement | HTMLTextAreaElement>('textbox', { name });
/** Types in a field, and leaves it. */
async function write(name: string, value: string) {
  const at = await field(name);
  fireEvent.focus(at);
  fireEvent.change(at, { target: { value } });
  fireEvent.blur(at);
}
const settle = (time = 60) => act(() => new Promise<void>((done) => setTimeout(done, time)));
const openEditor = async () => fireEvent.click(await screen.findByRole('button', { name: 'Edit: Note block' }));
const openSettings = async () => fireEvent.click(await screen.findByRole('button', { name: copy.collectionEditor.settings }));

describe('while the server is out of reach', () => {
  it.each([
    ['a section’s title', heading('Europe'), 'Section heading', null],
    ['a note block', block('Read these.'), 'Note block', openEditor],
  ])('leaves what was typed in %s on the page, though the collection can’t be read again', async (_what, first, name, open) => {
    let up = true;
    server({ [collection]: () => (up ? berlin(1, { entries: [first] }) : unreachable()), [`PATCH ${collection}/entries/E1`]: unreachable });
    renderAt(`/collections/${one}`);
    await open?.();
    await field(name);
    up = false;
    fireEvent.change(await field(name), { target: { value: 'Europe, 1961: the wall, and after' } });
    expect(await screen.findByText('No connection.', undefined, { timeout: 2000 })).toBeTruthy();
    await settle();
    expect((await field(name)).value).toBe('Europe, 1961: the wall, and after');
  });

  it('leaves what was typed in a visit’s name on the page, though the visit can’t be read again', async () => {
    let up = true;
    server({ [visit]: () => (up ? plan(one, 'Berlin', 1) : unreachable()), [`PATCH ${visit}`]: unreachable });
    const { client } = renderAt(`/visits/${one}`);
    await field(copy.visits.nameA11y);
    up = false;
    await write(copy.visits.nameA11y, 'Berlin, College Park first');
    await act(() => client.invalidateQueries({ queryKey: ['visit'] }));
    await settle();
    expect((await field(copy.visits.nameA11y)).value).toBe('Berlin, College Park first');
  });
});

describe('a visit’s name left empty after a save that got no answer', () => {
  it('is put back once the page has read the visit again, though no change was made to it', async () => {
    server({ [visit]: plan(one, 'Berlin', 1), [`PATCH ${visit}`]: unreachable });
    const { client } = renderAt(`/visits/${one}`);
    await write(copy.visits.nameA11y, 'Vienna');
    await write(copy.visits.nameA11y, '');
    expect(await screen.findByText('No connection.')).toBeTruthy();
    expect((await field(copy.visits.nameA11y)).value).toBe('');
    await act(() => client.invalidateQueries({ queryKey: ['visit'] }));
    await waitFor(async () => expect((await field(copy.visits.nameA11y)).value).toBe('Berlin'));
    expect(screen.queryByText('No connection.')).toBeNull();
  });
});

describe('from one record straight to another of its kind, by Back', () => {
  it.each([
    ['visit', '/visits', '', copy.visits.nameA11y, '/api/v1/me/visits', plan],
    ['scope', '/browse/scopes', '/edit', copy.scopes.nameHeader, '/api/v1/me/volume-scopes', (id: string, name: string, version: number) => ({ id, name, volumeIds: [], cataloguedCount: 0, version: stamp(version) })],
  ])('takes a name typed for the one %s for neither the other’s nor saves it there', async (_what, list, editor, label, api, record) => {
    const { changes } = server({
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage: { indexed: 0, total: 0 } },
      '/api/v1/me/volume-scopes': { total: 0, items: [] },
      [`${api}/${one}`]: record(one, 'Berlin', 1),
      [`${api}/${two}`]: record(two, 'Vienna', 1),
      [`PATCH ${api}/${one}`]: busy,
      [`PATCH ${api}/${two}`]: record(two, 'Berlin, 1961', 2),
    });
    const { router } = renderAt(`${list}/${two}${editor}`);
    const reads = (name: string) => waitFor(async () => expect((await field(label)).value).toBe(name));
    await reads('Vienna');
    await act(() => router.navigate({ to: list }));
    await act(() => router.navigate({ to: `${list}/${one}${editor}` }));
    await reads('Berlin');
    await write(label, 'Berlin, 1961');
    expect(await screen.findByText(busy.detail)).toBeTruthy();
    await act(async () => router.history.go(-2));
    await reads('Vienna');
    fireEvent.blur(await field(label));
    await settle();
    expect(new Set(changes().map(([path]) => path))).toEqual(new Set([`${api}/${one}`]));
  });
});

describe('refused because the collection changed', () => {
  it.each([
    ['a section’s title', heading, 'Section heading', null],
    ['a note block', block, 'Note block', openEditor],
  ])('says what %s reads now', async (_what, made, name, open) => {
    let theirs = false;
    server({
      [collection]: () => (theirs ? berlin(2, { entries: [made('Germany and Austria')] }) : berlin(1, { entries: [made('Europe')] })),
      [`PATCH ${collection}/entries/E1`]: () => changed('collection', 2),
    });
    renderAt(`/collections/${one}`);
    await open?.();
    await field(name);
    theirs = true;
    fireEvent.change(await field(name), { target: { value: 'Europe, 1961' } });
    expect(await screen.findByText(/^Frank changed this collection/, undefined, { timeout: 2000 })).toBeTruthy();
    expect(await screen.findByText(copy.recordChanged.nowReads('Germany and Austria'))).toBeTruthy();
    expect((await field(name)).value).toBe('Europe, 1961');
  });

  it('keeps what was typed in a note block in view once its editor is closed, though the page has read the block as it is now', async () => {
    let theirs = false;
    server({
      [collection]: () => berlin(theirs ? 2 : 1, { entries: [block(theirs ? 'Read the reply first.' : 'Read these.')] }),
      [`PATCH ${collection}/entries/E1`]: () => changed('collection', 2),
    });
    renderAt(`/collections/${one}`);
    await openEditor();
    theirs = true;
    fireEvent.change(await field('Note block'), { target: { value: 'Read these, then the reply.' } });
    expect(await screen.findByText(copy.recordChanged.nowReads('Read the reply first.'), undefined, { timeout: 2000 })).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: copy.collectionEditor.proseDone }));
    await settle();
    expect(screen.getByText('Read these, then the reply.')).toBeTruthy();
    expect(screen.getByText(copy.recordChanged.nowReads('Read the reply first.'))).toBeTruthy();
  });

  it('is told of it where the introduction’s formatting alone was changed, which its editor doesn’t show', async () => {
    let theirs = false;
    const { changes } = server({
      [collection]: () => berlin(theirs ? 2 : 1, { introductionText: 'The wall.', introductionRuns: plain('The wall.', theirs) }),
      [`PATCH ${collection}`]: () => changed('collection', 2),
    });
    const { client } = renderAt(`/collections/${one}`);
    await openSettings();
    await field(copy.collectionSettings.introduction);
    theirs = true;
    await act(() => client.invalidateQueries({ queryKey: ['collection'] }));
    await settle();
    fireEvent.change(await field(copy.collectionSettings.introduction), { target: { value: 'The wall. And after.' } });
    expect(await screen.findByText(/^Frank changed this collection/, undefined, { timeout: 2000 })).toBeTruthy();
    expect(changes().map(([, version]) => version)).toEqual(['1']);
  });

  const ofBlock = (text: string, formattingKept: boolean) => ({ entries: [{ ...block(text), formattingKept }] });
  const ofIntroduction = (introductionText: string, introductionFormattingKept: boolean) => ({ introductionText, introductionFormattingKept });
  // A collection that is changed here is a test's own, since the page's own changes to one are kept for as long as this file runs.
  it.each([
    ['a note block', one, '/entries/E1', 'Note block', openEditor, ofBlock, false],
    ['a note block that was just saved', 'C0110000-0000-4000-8000-000000000003', '/entries/E1', 'Note block', openEditor, ofBlock, true],
    ['the introduction', one, '', copy.collectionSettings.introduction, openSettings, ofIntroduction, false],
    ['the introduction that was just saved', 'C0110000-0000-4000-8000-000000000004', '', copy.collectionSettings.introduction, openSettings, ofIntroduction, true],
  ])('is told of it where someone gave %s formatting that its editor can’t show', async (_what, id, path, name, open, reads, savedFirst) => {
    let held = berlin(1, { id, ...reads('The wall.', false) });
    let refuses = false;
    const { changes } = server({
      [`/api/v1/me/collections/${id}`]: () => held,
      [`PATCH /api/v1/me/collections/${id}${path}`]: () =>
        refuses ? changed('collection', held.version!.number, id) : (held = berlin(2, { id, ...reads('The wall, 1961.', false) })),
    });
    const { client } = renderAt(`/collections/${id}`);
    await open();
    await field(name);
    if (savedFirst) {
      fireEvent.change(await field(name), { target: { value: 'The wall, 1961.' } });
      await waitFor(async () => expect((await field(name)).dataset['unsaved']).toBe('false'), { timeout: 2000 });
    }
    const readFrom = held.version!.number;
    held = berlin(readFrom + 1, { id, ...reads(savedFirst ? 'The wall, 1961.' : 'The wall.', true) });
    refuses = true;
    await act(() => client.invalidateQueries({ queryKey: ['collection'] }));
    await settle();
    fireEvent.change(await field(name), { target: { value: 'The wall. And after.' } });
    expect(await screen.findByText(/^Frank changed this collection/, undefined, { timeout: 2000 })).toBeTruthy();
    expect(changes().at(-1)![1]).toBe(`${readFrom}`);
  });
});

describe('what a save is a change of', () => {
  it.each([
    ['the collection as the page shows it, though someone else changed another part of it', 'Read these.', '2'],
    ['the block as its editor took it, though the page has someone else’s change of it since', 'Read the reply first.', '1'],
  ])('is, for a note block being written in, of %s', async (_what, text, version) => {
    let theirs = false;
    const entries = () => (theirs ? [block(text), entry({ id: 'E2', kind: 'excerpt', text: 'Frank’s passage.' })] : [block('Read these.')]);
    const { changes } = server({
      [collection]: () => berlin(theirs ? 2 : 1, { entries: entries() }),
      [`PATCH ${collection}/entries/E1`]: () => (version === '1' ? changed('collection', 2) : berlin(3, { entries: entries() })),
    });
    const { client } = renderAt(`/collections/${one}`);
    await openEditor();
    await field('Note block');
    theirs = true;
    await act(() => client.invalidateQueries({ queryKey: ['collection'] }));
    expect(await screen.findByText('Frank’s passage.')).toBeTruthy();
    fireEvent.change(await field('Note block'), { target: { value: 'Read these, then the reply.' } });
    await waitFor(() => expect(changes().map(([, named]) => named)).toEqual([version]), { timeout: 2000 });
  });

  it('is nothing, for a collection’s note that it holds but for a space at its end, though no answer said that it was saved', async () => {
    const held = { note: 'The wall.', version: 1 };
    const { changes } = server({
      [collection]: () => berlin(held.version, { note: held.note }),
      [`PATCH ${collection}`]: (_: URL, init?: RequestInit) => {
        Object.assign(held, { note: (sent(init).body.note as string).trim(), version: 2 });
        unreachable();
      },
    });
    renderAt(`/collections/${one}`);
    await openSettings();
    const note = await field('Collection note');
    fireEvent.focus(note);
    fireEvent.change(note, { target: { value: 'The wall, and ' } });
    // It is saved in the pause after the word, the answer is lost, and the page reads the collection again.
    await waitFor(() => expect(changes()).toHaveLength(1), { timeout: 2000 });
    await waitFor(() => expect(note.dataset['unsaved']).toBe('false'));
    // The space stays while the reader may be about to type after it.
    expect(note.value).toBe('The wall, and ');
    fireEvent.blur(note);
    await settle();
    expect([note.value, changes().length, screen.queryByText('No connection.')]).toEqual(['The wall, and', 1, null]);
  });

  it('stands, though the visit was asked for before it and comes after', async () => {
    const late = gate();
    let held = plan(one, 'Berlin', 1);
    let asked = 0;
    server({
      [visit]: async () => {
        asked += 1;
        const read = held;
        if (asked === 2) await late.opened;
        return read;
      },
      [`PATCH ${visit}`]: () => (held = plan(one, 'Berlin, College Park first', 2)),
    });
    const { client } = renderAt(`/visits/${one}`);
    await field(copy.visits.nameA11y);
    act(() => void client.invalidateQueries({ queryKey: ['visit'] }));
    await waitFor(() => expect(asked).toBe(2));
    await write(copy.visits.nameA11y, 'Berlin, College Park first');
    await waitFor(async () => expect((await field(copy.visits.nameA11y)).dataset['unsaved']).toBe('false'));
    late.open();
    await settle();
    expect((await field(copy.visits.nameA11y)).value).toBe('Berlin, College Park first');
  });
});
