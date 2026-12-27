// The fields that save themselves (useSaver.ts), on their screens (PLAN's S39c): what was typed in one stays on the page while the
// server is out of reach, and isn't taken for another record's; one refused because its record changed says what that reads now;
// each names the version that last held what it shows; and a record read before a save doesn't put back what it changed. And what
// was refused in one is there as it comes back, however it went from the page, which says so meanwhile.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import { afterEach, describe, expect, it, onTestFinished, vi } from 'vitest';
import type { CollectionDetail, CollectionEntry } from '../api/collections';
import type { NoteRun } from '../api/types';
import { copy } from '../copy';
import { said } from '../test/access';
import { ownClock, passes, theirClock } from '../test/clock';
import { gate } from '../test/held';
import { me, sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { hasTimeToRead } from '../test/saving';
import { fieldsGone, forgetWords, wordsLeft } from './unsaved';
import { saveDelay } from './useSaver';

// The formatting editor stands in here by a field that takes its text as it opens, and gives what is typed in it plain. It says that
// it can't show one it opens with that has ¤ in it.
vi.mock('../editor/RichTextEditor', async () => {
  const React = await import('react');
  function FakeEditor({ onUnreadable, ...props }: { text: string; label: string; unsaved: boolean; onChange: (runs: NoteRun[]) => void; onUnreadable: () => void }) {
    const [text, setText] = React.useState(props.text);
    const [opened] = React.useState(props.text);
    React.useEffect(() => {
      if (opened.includes('¤')) onUnreadable();
    }, [opened, onUnreadable]);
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

/** The field of a name, on the page: the last of them, as a section's title comes after that of the one it is in. */
const field = async (name: string) => (await screen.findAllByRole<HTMLInputElement | HTMLTextAreaElement>('textbox', { name })).at(-1)!;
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

describe('refused, and gone from the page', () => {
  const settings = copy.collectionSettings;
  const typed = 'What Eli typed';
  const theirs = 'What Frank wrote';
  /** The line over the screen, or null. */
  const line = () => screen.queryByRole('region', { name: copy.wordsLeft.region });

  interface Kept {
    /** What the page calls it once it has gone, where its record holds `text` in it. */
    called: string | ((text: string) => string);
    label: string;
    address: (id: string) => string;
    /** Where its changes go, and what the server answers of its record that reads `text`, at `version`; the first is the record's. */
    changes: (id: string) => string;
    reads: (id: string, text: string, version: number) => Record<string, unknown>;
    /** The kind of record a refusal names. */
    kind: string;
    /** Opens what the field is in, once its page is there. */
    opens?: () => Promise<unknown>;
    /** Takes it from the page as its reader does, and brings back the place it was in, which `opens` then opens. */
    goes: (router: ReturnType<typeof renderAt>['router']) => unknown;
    back?: (router: ReturnType<typeof renderAt>['router']) => unknown;
    /** In a window too narrow for the preview beside the outline. */
    narrow?: boolean;
    /** Whether it is saved only once the typing has stopped for a moment, and not as it is left. */
    pauses?: boolean;
  }

  const collectionAt = (id: string) => `/api/v1/me/collections/${id}`;
  const press = (name: string | RegExp, within_: HTMLElement = document.body) => async () => void fireEvent.click(await within(within_).findByRole('button', { name }));
  const pressDone = (dialog: string) => () => press('Done', screen.getByRole('dialog', { name: dialog }))();
  /** To another page by a link, and back by Back. */
  const byALink = {
    goes: async (router: Parameters<Kept['goes']>[0]) => {
      act(() => router.history.push('/settings/tags'));
      await screen.findByRole('heading', { level: 1, name: copy.settings.tags });
    },
    back: (router: Parameters<Kept['goes']>[0]) => act(() => router.history.back()),
  };

  const inACollection = (fields: (text: string) => Partial<CollectionDetail>, path = '') => ({
    kind: 'collection',
    address: (id: string) => `/collections/${id}`,
    changes: (id: string) => `${collectionAt(id)}${path}`,
    reads: (id: string, text: string, version: number) => ({ [collectionAt(id)]: berlin(version, { id, ...fields(text) }) }),
  });
  const inSettings = (fields: (text: string) => Partial<CollectionDetail>) => ({
    ...inACollection(fields),
    opens: openSettings,
    goes: pressDone('Collection settings'),
  });
  /** Opens the inspector of one of a collection's documents, by its number. */
  const configure = (number: number) => async () => void fireEvent.click((await screen.findAllByRole('button', { name: /^Configure: / }))[number - 1]!);
  /** A document of a collection, by the number it has there and in its volume. */
  const documentAt = (number: number, fields: Partial<CollectionEntry>) =>
    entry({ id: `E${number + 1}`, kind: 'document', volumeId: 'frus1961-63v06', documentId: `d${number}`, header: `${number}. Telegram`, ...fields });
  const inTheInspector = (fields: (text: string) => Partial<CollectionEntry>, others: CollectionEntry[] = []) => {
    const inIt = inACollection((text) => ({ entries: [documentAt(1, fields(text)), ...others] }), '/entries/E2');
    const inspects = ({ id: entryId, documentId, volumeId, header }: CollectionEntry) => ({
      ...{ entryId, kind: 'document', documentId, volumeId, header, volumeTitle: 'Exchanges', derivedTitle: `Document ${documentId.slice(1)}` },
      ...{ notes: [], highlights: [], tags: [], follows: {}, followsHeadnote: false, excerpts: [] },
    });
    return {
      ...inIt,
      reads: (id: string, text: string, version: number) => ({
        ...inIt.reads(id, text, version),
        ...Object.fromEntries([documentAt(1, {}), ...others].map((each) => [`${collectionAt(id)}/entries/${each.id}/inspector`, inspects(each)])),
      }),
      opens: configure(1),
      goes: async () => press('Done', (await screen.findByRole('textbox', { name: 'Title override' })).closest('dialog')!)(),
    };
  };
  /** A block or a section's title, itself in a section, which folds. */
  const inASection = (made: (text: string) => CollectionEntry) => ({
    ...inACollection((text) => ({ entries: [entry({ id: 'E0', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 2 }), { ...made(text), level: 2, depth: 2, sectionEnd: 2 }] }), '/entries/E1'),
    goes: async () => void fireEvent.click((await screen.findAllByRole('button', { name: 'Collapse section' }))[0]!),
    back: async () => void fireEvent.click((await screen.findAllByRole('button', { name: 'Expand section' }))[0]!),
  });
  const byThePreview = {
    narrow: true,
    goes: async () => void fireEvent.click(await screen.findByRole('radio', { name: copy.collectionEditor.preview })),
    back: async () => void fireEvent.click(await screen.findByRole('radio', { name: copy.collectionEditor.outline })),
  };
  const visitAt = (id: string) => `/api/v1/me/visits/${id}`;
  const scopeAt = (id: string) => `/api/v1/me/volume-scopes/${id}`;
  const project = (id: string, researchQuestion: string, version: number) => ({ id, name: 'Quarantine', researchQuestion, tally: '1 note', version: stamp(version) });

  const wordings = (ownWord: string) =>
    ({ wording: [{ label: 'contents', appWord: 'Contents', ownWord }, { label: 'notes', appWord: 'Notes', ownWord: 'Remarks' }] }) as Partial<CollectionDetail>;
  const openWordings = async () => {
    await openSettings();
    await press(settings.wording)();
  };

  const kept: [what: string, by: string, Kept][] = [
    [
      'a project’s question',
      'a link',
      {
        called: 'Research question in “Quarantine”',
        label: copy.projects.questionField,
        address: (id) => `/projects/${id}`,
        changes: (id) => `/api/v1/me/projects/${id}`,
        reads: (id, text, version) => ({
          [`/api/v1/me/projects/${id}/home`]: {
            ...{ project: project(id, text, version), isActive: false, counts: { collections: 0, notes: 1, documentsVisited: 0, searches: 0 } },
            ...{ coverage: [], hasTags: false, focusTags: [], leads: [], recentVisits: [], recentNotes: [], recentSearches: [], isEmpty: false },
          },
        }),
        kind: 'project',
        ...byALink,
      },
    ],
    [
      'a visit’s name',
      'a link',
      {
        called: (name) => `${copy.visits.nameA11y} in “${name}”`,
        label: copy.visits.nameA11y,
        address: (id) => `/visits/${id}`,
        changes: visitAt,
        reads: (id, text, version) => ({ [visitAt(id)]: plan(id, text, version), '/api/v1/me/visits': { total: 1, items: [plan(id, text, version)] } }),
        kind: 'visitPlan',
        ...byALink,
      },
    ],
    [
      'a packet’s topic',
      'Back, its sheet open',
      {
        called: `${copy.visits.packetTopicHeader} in “Berlin”`,
        label: 'Inquiry topic sentence',
        address: (id) => `/visits/${id}`,
        changes: visitAt,
        reads: (id, text, version) => ({
          [visitAt(id)]: { ...plan(id, 'Berlin', version), documentCount: 1, documents: [{ key: 'v/d1', volumeId: 'v', documentId: 'd1', label: 'Document 1' }], inquiryText: text },
          [`${visitAt(id)}/packet`]: {
            ...{ text: '# Berlin', day: '2026-12-20', repository: null, repositories: [], drafts: [], topic: text, topicPlaceholder: '', deliverables: {} },
            ...{ title: 'Berlin', fileName: 'Berlin.pdf', textFileName: 'Berlin.txt' },
          },
        }),
        kind: 'visitPlan',
        pauses: true,
        opens: press('Export packet'),
        // Its sheet stays open while the topic isn't saved.
        ...byALink,
      },
    ],
    [
      'a scope’s name',
      'Done',
      {
        called: (name) => `Scope name in “${name}”`,
        label: copy.scopes.nameHeader,
        address: (id) => `/browse/scopes/${id}/edit`,
        changes: scopeAt,
        reads: (id, text, version) => ({ [scopeAt(id)]: { id, name: text, volumeIds: [], cataloguedCount: 0, version: stamp(version) } }),
        kind: 'volumeScope',
        goes: press('Done'),
        back: byALink.back,
      },
    ],
    ['a collection’s name', 'Done', { called: (name) => `${settings.nameLabel} in “${name}”`, label: settings.nameLabel, ...inSettings((name) => ({ name })) }],
    ['a collection’s note', 'Done', { called: 'Collection note in “Berlin”', label: settings.noteLabel, ...inSettings((note) => ({ note })) }],
    ['a collection’s subtitle', 'Done', { called: `${settings.subtitleLabel} in “Berlin”`, label: settings.subtitleLabel, ...inSettings((subtitle) => ({ subtitle })) }],
    ['a collection’s author line', 'Done', { called: `${settings.authorLabel} in “Berlin”`, label: settings.authorLabel, ...inSettings((authorLine) => ({ authorLine })) }],
    [
      'a collection’s introduction',
      'Done',
      { called: 'Introduction in “Berlin”', label: settings.introduction, pauses: true, ...inSettings((introductionText) => ({ introductionText, introductionRuns: plain(introductionText) })) },
    ],
    [
      'a wording',
      'Done',
      {
        called: 'Wording for “Contents” in “Berlin”',
        label: settings.wordingField('Contents'),
        ...inSettings((ownWord) => wordings(ownWord)),
        opens: openWordings,
      },
    ],
    ['a section’s title', 'the section it is in, folded', { called: 'Section heading in “Berlin”', label: 'Section heading', ...inASection(heading) }],
    ['a section’s title', 'Preview, in a narrow window', { called: 'Section heading in “Berlin”', label: 'Section heading', ...inACollection((text) => ({ entries: [heading(text)] }), '/entries/E1'), ...byThePreview }],
    ['a note block', 'the section it is in, folded', { called: 'Note block in “Berlin”', label: 'Note block', pauses: true, ...inASection(block), opens: openEditor }],
    ['a note block', 'Preview, in a narrow window', { called: 'Note block in “Berlin”', label: 'Note block', pauses: true, ...inACollection((text) => ({ entries: [block(text)] }), '/entries/E1'), ...byThePreview, opens: openEditor }],
    ['a document’s title', 'Done', { called: 'Title override for d1 in “Berlin”', label: 'Title override', ...inTheInspector((titleOverride) => ({ titleOverride })) }],
    ['a document’s date line', 'Done', { called: 'Date line for d1 in “Berlin”', label: 'Date line', ...inTheInspector((dateLine) => ({ dateLine })) }],
  ];

  /** The first of them that is of `what`. */
  const theField = (what: string) => kept.find(([each]) => each === what)![2];

  let ids = 100;
  /**
   * The page with the field on it, its record as it was, which someone else then changes, to `then` in this field; `answered` holds back
   * what a change is answered. `readAt` is where the record is read.
   */
  async function opened(each: Kept, answered?: Promise<void>, then = theirs) {
    if (each.narrow) vi.stubGlobal('matchMedia', (media: string) => ({ matches: media === '(max-width: 899.98px)', media, addEventListener() {}, removeEventListener() {} }));
    // An id that no other test's record has, since the page's own changes to one are kept for as long as this file runs.
    const id = `C0110000-0000-4000-8000-${String((ids += 1)).padStart(12, '0')}`;
    const record = { version: 1, text: 'As it was', takes: '' };
    const reads = () => each.reads(id, record.text, record.version);
    const { changes } = server({
      '/api/v1/me/tags': { total: 0, items: [] },
      '/api/v1/me/volume-scopes': { total: 0, items: [] },
      '/api/v1/pdf': { available: false },
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage: { indexed: 0, total: 0 } },
      ...Object.fromEntries(Object.keys(reads()).map((path) => [path, () => reads()[path]])),
      [`PATCH ${each.changes(id)}`]: async (_: URL, init?: RequestInit) => {
        await answered;
        if (sent(init).version !== `${record.version}`) return changed(each.kind, record.version, id);
        Object.assign(record, { version: record.version + 1, text: record.takes });
        return each.kind === 'project' ? project(id, record.text, record.version) : Object.values(reads())[0];
      },
    });
    const { router } = renderAt(each.address(id));
    await each.opens?.();
    await field(each.label);
    Object.assign(record, { version: 2, text: then });
    const called = (reads: string) => (typeof each.called === 'string' ? each.called : each.called(reads));
    return { router, changes, called, takes: (words: string) => void (record.takes = words), readAt: Object.keys(reads())[0]! };
  }
  /** What the field says, and the line once it has gone, of a refusal because the record had changed. */
  const why = (kind: string) => new RegExp(`Frank changed this .+, after this page read it, so your change wasn’t saved\\. ${kind}`);

  it.each(kept)('of %s, by %s, is said over the screen, and is there as it comes back, with why and what its record reads now, until it is saved', async (_what, _by, each) => {
    const { router, changes, called, takes } = await opened(each);
    await write(each.label, typed);
    expect(await screen.findByText(why(copy.recordChanged.keptTyped), undefined, { timeout: 2000 })).toBeTruthy();
    expect(await screen.findByText(copy.recordChanged.nowReads(theirs))).toBeTruthy();
    expect(line()).toBeNull();
    await each.goes(router);
    await waitFor(() => expect(line()).not.toBeNull());
    expect(line()!.textContent).toMatch(new RegExp(`^${called(theirs)}: ${why(copy.wordsLeft.changed).source}`));
    // The words are in no field but the line's own, to be copied.
    expect(screen.getAllByDisplayValue(typed).map((each) => each.closest('section'))).toEqual([line()]);

    await each.back?.(router);
    await each.opens?.();
    const again = await field(each.label);
    expect([again.value, again.dataset['unsaved']]).toEqual([typed, 'true']);
    expect(await screen.findByText(why(copy.recordChanged.keptTyped))).toBeTruthy();
    expect(screen.getByText(copy.recordChanged.nowReads(theirs))).toBeTruthy();
    await waitFor(() => expect(line()).toBeNull());
    expect(changes().map(([, version]) => version)).toEqual(['1']);

    // Typed before there was time to read what is there now, nothing is put in its place.
    await write(each.label, `${typed}, and`);
    await settle(each.pauses ? saveDelay + 60 : 20);
    expect([(await field(each.label)).value, changes().length]).toEqual([`${typed}, and`, 1]);
    hasTimeToRead();
    takes(`${typed}, and more`);
    await write(each.label, `${typed}, and more`);
    await waitFor(() => expect(changes().map(([, version]) => version)).toEqual(['1', '2']), { timeout: 2000 });
    await waitFor(async () => expect((await field(each.label)).dataset['unsaved']).toBe('false'));
    await each.goes(router);
    await settle();
    expect([line(), wordsLeft()]).toEqual([null, []]);
  });

  it.each(kept.filter(([what], place) => kept.findIndex(([other]) => other === what) === place))(
    'of %s, is saved at the next letter where someone else changed something else, since nothing of theirs is there to read',
    async (_what, _by, each) => {
      const { changes, takes } = await opened(each, undefined, 'As it was');
      await write(each.label, typed);
      expect(await screen.findByText(copy.recordChanged.nowReads('As it was'), undefined, { timeout: 2000 })).toBeTruthy();
      expect(changes()).toHaveLength(1);
      takes(`${typed}, and`);
      await write(each.label, `${typed}, and`);
      await waitFor(() => expect(changes().map(([, version]) => version)).toEqual(['1', '2']), { timeout: 2000 });
    },
  );

  it.each(kept)('of %s, by %s, is said over the screen, and heard, where its save is refused only once it has', async (_what, _by, each) => {
    const answer = gate();
    const { router, changes, called } = await opened(each, answer.opened);
    fireEvent.change(await field(each.label), { target: { value: typed } });
    await each.goes(router);
    await waitFor(() => expect(changes()).toHaveLength(1));
    expect(line()).toBeNull();
    await act(async () => answer.open());
    await waitFor(() => expect(line()).not.toBeNull());
    expect(line()!.textContent).toMatch(new RegExp(`^${called('As it was')}: ${why(copy.wordsLeft.changed).source}`));
    await waitFor(() => expect(said()).toMatch(new RegExp(`^${called('As it was')}: ${why(copy.wordsLeft.changed).source}$`)));
  });

  /** Types in such a field, which is refused, and takes it from the page. */
  async function refusedAndGone(each: Omit<Kept, 'called'>, words = typed) {
    const page = await opened({ called: '', ...each });
    await write(each.label, words);
    expect(await screen.findByText(why(copy.recordChanged.keptTyped), undefined, { timeout: 2000 })).toBeTruthy();
    await each.goes(page.router);
    await waitFor(() => expect(line()).not.toBeNull());
    return page;
  }

  it('of a visit’s name goes for good once its reader has renamed the visit in the list of them, and is never sent over the new name', async () => {
    const name = theField('a visit’s name');
    const { router, changes, takes } = await refusedAndGone(name);
    act(() => router.history.push('/visits'));
    fireEvent.click(await screen.findByRole('button', { name: `Actions for ${theirs}` }));
    fireEvent.click(screen.getByRole('menuitem', { name: copy.visits.rename }));
    takes('Berlin, 1961');
    fireEvent.change(await field(copy.visits.renamePlaceholder), { target: { value: 'Berlin, 1961' } });
    fireEvent.click(screen.getByRole('button', { name: copy.visits.save }));
    await waitFor(() => expect([line(), fieldsGone()]).toEqual([null, []]));
    fireEvent.click(await screen.findByRole('link', { name: 'Berlin, 1961' }));
    const again = await field(name.label);
    expect([again.value, again.dataset['unsaved']]).toEqual(['Berlin, 1961', 'false']);
    await name.goes(router);
    act(() => void window.dispatchEvent(new Event('pagehide')));
    await settle();
    expect(changes().map(([, version, body]) => [version, (body as { name: string }).name])).toEqual([['1', typed], ['2', 'Berlin, 1961']]);
  });

  describe('of a visit’s name, as its reader has renamed the visit in the list of them and has no answer yet', () => {
    /** The visit, whose name was typed while the server was out of reach, and then given in the list; `renamed` opens on the server's answer to that. */
    async function renaming() {
      const id = `C0110000-0000-4000-8000-${String((ids += 1)).padStart(12, '0')}`;
      const renamed = gate();
      let [record, up] = [plan(id, 'As it was', 1), false];
      const { changes } = server({
        '/api/v1/me/visits': () => ({ total: 1, items: [record] }),
        [visitAt(id)]: () => record,
        [`PATCH ${visitAt(id)}`]: async (_: URL, init?: RequestInit) => {
          if (!up) unreachable();
          const { version, body } = sent(init);
          await renamed.opened;
          if (version !== `${record.version.number}`) return changed('visitPlan', record.version.number, id);
          return (record = plan(id, (body as { name: string }).name, record.version.number + 1));
        },
      });
      const { router } = renderAt(`/visits/${id}`);
      await write(copy.visits.nameA11y, typed);
      expect(await screen.findByText('No connection.')).toBeTruthy();
      act(() => router.history.push('/visits'));
      await waitFor(() => expect(line()).not.toBeNull());
      const before = changes().length;
      up = true;
      fireEvent.click(await screen.findByRole('button', { name: 'Actions for As it was' }));
      fireEvent.click(screen.getByRole('menuitem', { name: copy.visits.rename }));
      fireEvent.change(await field(copy.visits.renamePlaceholder), { target: { value: 'Berlin, 1961' } });
      fireEvent.click(screen.getByRole('button', { name: copy.visits.save }));
      const names = () => changes().slice(before).map(([, version, body]) => [version, (body as { name: string }).name]);
      await waitFor(() => expect(names()).toEqual([['1', 'Berlin, 1961']]));
      return { renamed, names, reads: () => record.name };
    }
    const leavesThePage = () => act(async () => void window.dispatchEvent(new Event('pagehide')));

    it('isn’t sent after that, though the page is left then', async () => {
      const { renamed, names, reads } = await renaming();
      await leavesThePage();
      await act(async () => renamed.open());
      await waitFor(() => expect([line(), fieldsGone()]).toEqual([null, []]));
      await leavesThePage();
      await settle();
      expect([names(), reads()]).toEqual([[['1', 'Berlin, 1961']], 'Berlin, 1961']);
    });

    it('is what they type in its field meanwhile, which stays, and is saved over that', async () => {
      const { renamed, names, reads } = await renaming();
      fireEvent.click(screen.getByRole('button', { name: copy.visits.cancel }));
      fireEvent.click(await screen.findByRole('link', { name: 'As it was' }));
      const name = await field(copy.visits.nameA11y);
      expect(name.value).toBe(typed);
      fireEvent.change(name, { target: { value: 'Berlin, August 1961' } });
      await act(async () => renamed.open());
      await waitFor(() => expect(reads()).toBe('Berlin, 1961'));
      await settle();
      expect([name.value, name.dataset['unsaved']]).toEqual(['Berlin, August 1961', 'true']);
      fireEvent.blur(name);
      await waitFor(() => expect(name.dataset['unsaved']).toBe('false'));
      expect([names().map(([, words]) => words), reads()]).toEqual([['Berlin, 1961', 'Berlin, August 1961'], 'Berlin, August 1961']);
    });
  });

  it('of a packet’s topic is there to be read beside from when its field is, which comes with the packet; and until then Done and Escape close its sheet', async () => {
    const topic = theField('a packet’s topic');
    const packet: { comes?: Promise<void> } = {};
    const slowly: Kept = {
      ...topic,
      reads: (id, text, version) =>
        Object.fromEntries(Object.entries(topic.reads(id, text, version)).map(([path, answer]) => [path, path.endsWith('/packet') && packet.comes ? packet.comes.then(() => answer) : answer])),
    };
    const { router, changes } = await refusedAndGone(slowly);
    const comes = gate();
    packet.comes = comes.opened;
    await slowly.back?.(router);
    const opens = async () => {
      await slowly.opens?.();
      return screen.findByRole('dialog', { name: 'Archives Visit' });
    };
    for (const closes of [press('Done'), () => fireEvent(screen.getByRole('dialog'), new Event('cancel', { cancelable: true }))]) {
      await opens();
      await closes();
      await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
      expect(line()).not.toBeNull();
    }
    await opens();
    hasTimeToRead();
    await act(async () => comes.open());
    await write(topic.label, `${typed}, and`);
    await settle(saveDelay + 60);
    expect([(await field(topic.label)).value, changes().length]).toEqual([`${typed}, and`, 1]);
    hasTimeToRead();
    await write(topic.label, `${typed}, and more`);
    await waitFor(() => expect(changes().map(([, version]) => version)).toEqual(['1', '2']), { timeout: 2000 });
  });

  it.each(['a project’s question', 'a visit’s name', 'a scope’s name', 'a collection’s note'].map((what) => [what, theField(what)] as const))(
    'of %s has what its record reads now beside it once that can be read, the server out of reach as it was refused, or not ready',
    async (_what, each) => {
      ownClock();
      onTestFinished(theirClock);
      const { changes, takes, readAt } = await opened(each);
      const answers = globalThis.fetch as (url: string, init?: RequestInit) => Promise<Response>;
      const fails = [unreachable, () => new Response('{}', { status: 503, headers: { 'content-type': 'application/problem+json' } })];
      let asked = 0;
      let refused = false;
      vi.stubGlobal('fetch', async (url: string, init?: RequestInit) => {
        if (refused && url.endsWith(readAt) && (asked += 1) <= fails.length) return fails[asked - 1]!();
        const answer = await answers(url, init);
        refused ||= answer.status === 409;
        return answer;
      });
      await write(each.label, typed);
      await passes(700);
      expect(screen.getByText(why(copy.recordChanged.keptTyped))).toBeTruthy();
      // What is there now can't be said, and nothing goes over it.
      await write(each.label, `${typed}, and`);
      await passes(700);
      expect([screen.queryByText(copy.recordChanged.nowReads(theirs)), changes().length]).toEqual([null, 1]);
      // It is asked for again three seconds after the first time, and six after that.
      await passes(8_000);
      expect(screen.getByText(copy.recordChanged.nowReads(theirs))).toBeTruthy();
      expect([(await field(each.label)).value, changes().length]).toEqual([`${typed}, and`, 1]);
      await passes(2_000);
      takes(`${typed}, and more`);
      await write(each.label, `${typed}, and more`);
      await passes(700);
      expect(changes().map(([, version]) => version)).toEqual(['1', '2']);
      // Read, it is asked for no more.
      const times = asked;
      await passes(20_000);
      expect(asked).toBe(times);
    },
  );

  it('in a field that its record shows only where it has something in it, is there all the same as it comes back', async () => {
    // A note just added to a collection, which has none still.
    await refusedAndGone({
      label: settings.noteLabel,
      ...inSettings(() => ({})),
      opens: async () => {
        await openSettings();
        await press(settings.addNote)();
      },
    });
    await openSettings();
    expect((await field(settings.noteLabel)).value).toBe(typed);
    expect(screen.queryByRole('button', { name: settings.addNote })).toBeNull();
  });

  it('of a document’s title has its date line’s field come back with it, and of the date line its own, though someone else has cleared the title', async () => {
    const title = { label: 'Title override', ...inTheInspector(() => ({})) };
    await refusedAndGone(title);
    await title.opens();
    expect([(await field('Title override')).value, (await field('Date line')).value]).toEqual([typed, '']);
    cleanup();
    forgetWords();
    const date = { label: 'Date line', ...inTheInspector((text) => (text === theirs ? {} : { titleOverride: text })) };
    await refusedAndGone(date);
    await date.opens();
    expect([(await field('Title override')).value, (await field('Date line')).value]).toEqual(['', typed]);
  });

  it('is in no other field like it', async () => {
    const others = [documentAt(2, { titleOverride: 'Of another' })];
    await refusedAndGone({ label: 'Title override', ...inTheInspector((titleOverride) => ({ titleOverride }), others) });
    await configure(2)();
    expect((await field('Title override')).value).toBe('Of another');
    cleanup();
    forgetWords();
    await refusedAndGone({ label: settings.wordingField('Contents'), ...inSettings(wordings), opens: openWordings });
    await openWordings();
    expect([(await field(settings.wordingField('Contents'))).value, (await field(settings.wordingField('Notes'))).value]).toEqual([typed, 'Remarks']);
  });

  it.each<[string, string, Omit<Kept, 'called'>]>([
    ['an introduction', copy.collectionSettings.introductionUnreadable, { label: settings.introduction, ...inSettings((introductionText) => ({ introductionText })) }],
    ['a note block', copy.collectionEditor.proseUnreadable, { label: 'Note block', ...inASection(block), opens: openEditor }],
  ])('of %s that its editor can’t show formatted is there plain', async (_what, unreadable, each) => {
    const { router } = await refusedAndGone(each, `${typed} ¤`);
    await each.back?.(router);
    await each.opens?.();
    expect(await screen.findByText(unreadable)).toBeTruthy();
    expect((await field(each.label)).value).toBe(`${typed} ¤`);
  });
});
