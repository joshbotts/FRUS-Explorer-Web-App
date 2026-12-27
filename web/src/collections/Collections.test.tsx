// The Collections tab, a collection's editor and the Add to Collection picker (S18d), against a stubbed
// server: the list's rows, its scope banner, New Collection, Rename, Duplicate and Delete…; the editor's rows
// by kind, the Add menu, a heading's menu and its Delete Section, a row's question before its delete takes
// the reader's work (FRUS-Explorer#1941), Move Down, Collection settings' step 1, citations and page (S33e), and the
// inspector's inclusions; and the picker's add of a document and of an excerpt. From S33f a row's Export…, step 1's Your
// Templates, and a document's Same Settings for Others….
import { focusManager } from '@tanstack/react-query';
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { CollectionDetail, CollectionEntry, CollectionListItem, EntryInspector, SavedTemplate } from '../api/collections';
import { said } from '../test/access';
import { sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { typedIn } from '../test/saving';
import { fieldKey } from '../shell/unsaved';
import { collectionCaption } from './CollectionsScreen';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.useRealTimers();
  // The format an export keeps is this browser's (S33f): each test's sheet opens as on a browser that has kept none.
  window.localStorage.removeItem('frus.collections.exportFormatById');
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
const berlinId = 'C0110000-0000-4000-8000-000000000001';
const cubaId = 'C0110000-0000-4000-8000-000000000002';
const project = { id: 'P0000000-0000-4000-8000-000000000001', name: 'Cold War' };
const templateId = '7E000000-0000-4000-8000-000000000001';

function listed(fields: Partial<CollectionListItem> & Pick<CollectionListItem, 'id' | 'name'>): CollectionListItem {
  const count = fields.documentCount ?? 0;
  const countLine = count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`;
  return { listName: fields.name || 'Untitled Collection', documentCount: 0, countLine, isSmart: false, projectIds: [], ...fields };
}

function entry(fields: Partial<CollectionEntry> & Pick<CollectionEntry, 'id' | 'kind'>): CollectionEntry {
  return {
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

function detail(fields: Partial<CollectionDetail> = {}): CollectionDetail {
  return {
    id: berlinId,
    name: 'Berlin',
    listName: 'Berlin',
    introductionFormattingKept: false,
    includeColophon: false,
    includeProjectProvenance: false,
    includeMethodAppendix: false,
    projectIds: [],
    takesHandAddedEntries: true,
    defaultBodyDepth: 'full',
    includeFootnotes: true,
    includeSourceNote: false,
    tocStyle: 'citation',
    applyHighlights: false,
    includeNotes: true,
    includeWordCloud: false,
    defaultIncludeHeadnote: false,
    summariesAvailable: false,
    bodyDepths: ['full', 'index'],
    bodyDepthsWithoutText: ['summaryOnly', 'index'],
    savedTemplates: [],
    documentsSummary: 'Like Full text as printed · 2 differ',
    opening: 'citation',
    defaultIncludeRelatedDocuments: false,
    citationStyle: 'historyAtState',
    pageNumbersInWord: false,
    apparatusSummary: 'Contents by citation',
    apparatusBlocks: [],
    blockCoverage: [],
    wantsNoteOnTheText: false,
    apparatusSuggestions: [],
    wording: [],
    presets: [
      { id: 'fullTextAsPrinted', active: false },
      { id: 'fullTextWithAnnotations', active: false },
      { id: 'citationsWithNotes', active: false },
      { id: 'citationsWithSourceNotes', active: false },
      { id: 'fullTextWithEverything', active: false },
    ],
    prompts: [],
    ownSettings: [],
    documentCount: 0,
    volumesNotHeld: [],
    entries: [],
    ...fields,
  };
}

/** Europe › Berlin's telegram, then a note block, an excerpt and a chronology. */
const outline: CollectionEntry[] = [
  entry({ id: 'E1', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 5, canIndent: false }),
  entry({
    id: 'E2',
    kind: 'document',
    depth: 1,
    volumeId: 'frus1961-63v06',
    documentId: 'd1',
    header: '1. Telegram From the Embassy in the Soviet Union',
    volumeTitle: 'Kennedy-Khrushchev Exchanges',
    dateISO: '1960-11-09',
    noteCount: 2,
    bodyDepthOverride: 'index',
  }),
  entry({ id: 'E3', kind: 'prose', depth: 1, text: 'Read these together.' }),
  entry({ id: 'E4', kind: 'excerpt', depth: 1, volumeId: 'frus1961-63v06', documentId: 'd2', text: 'Allow me to congratulate you.', excerptColorTag: 'green', volumeTitle: 'Kennedy-Khrushchev Exchanges' }),
  entry({ id: 'E5', kind: 'generated', depth: 1, generatedBlockType: 'chronology' }),
];

/** The Contents list's rows, its own items and not its rows' chips. */
const contentRows = () => [...screen.getByRole('list', { name: 'Contents' }).children] as HTMLElement[];

const server = (answers: Record<string, unknown> = {}) =>
  stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/me/projects': { items: [project] },
    '/api/v1/me/preferences': {},
    ...answers,
  });

describe('the Collections tab', () => {
  it('lists each collection by its name, its count or Smart collection, and its day', async () => {
    const items = [
      listed({ id: berlinId, name: 'Berlin', documentCount: 1, lastModified: '2026-10-24T12:00:00.000Z' }),
      listed({ id: cubaId, name: '', isSmart: true }),
    ];
    server({ '/api/v1/me/collections': { total: 2, items } });
    renderAt('/collections');
    const rows = within(await screen.findByRole('list', { name: 'Collections' })).getAllByRole('listitem');
    expect(within(rows[0]!).getByRole('link').textContent).toBe('Berlin');
    expect(rows[0]!.querySelector('.meta')?.textContent).toBe('1 document · Oct 24, 2026');
    expect(within(rows[1]!).getByRole('link').textContent).toBe('Untitled Collection');
    expect(rows[1]!.querySelector('.meta')?.textContent).toBe('Smart collection');
    expect(collectionCaption(listed({ id: 'x', name: 'x', documentCount: 3 }))).toBe('3 documents');
  });

  it('says there are none, with New Collection', async () => {
    server({ '/api/v1/me/collections': { total: 0, items: [] } });
    renderAt('/collections');
    expect(await screen.findByRole('heading', { name: 'No Collections' })).toBeTruthy();
    expect(screen.getByText('Create a collection to group documents for export.')).toBeTruthy();
  });

  it('scopes the list to the project worked in, from every project’s, and back', async () => {
    const items = [listed({ id: berlinId, name: 'Berlin', projectIds: [project.id] }), listed({ id: cubaId, name: 'Cuba' })];
    server({ '/api/v1/me/collections': { total: 2, items }, '/api/v1/me/projects': { items: [project], activeProjectId: project.id } });
    renderAt('/collections');
    expect(await screen.findByText('Showing collections from every project, including ones outside “Cold War.”')).toBeTruthy();
    await userEvent.click(screen.getByRole('button', { name: 'Scope to “Cold War”' }));
    expect(screen.getByText('Showing collections for “Cold War.” 1 other collection is hidden.')).toBeTruthy();
    expect(within(screen.getByRole('list', { name: 'Collections' })).getAllByRole('link').map((link) => link.textContent)).toEqual(['Berlin']);
    await userEvent.click(screen.getByRole('button', { name: 'Show All' }));
    expect(within(screen.getByRole('list', { name: 'Collections' })).getAllByRole('link')).toHaveLength(2);
  });

  it('gives the heading the focus where the project hides no collection, and so there is no Show All to have it (S36c)', async () => {
    const items = [listed({ id: berlinId, name: 'Berlin', projectIds: [project.id] })];
    server({ '/api/v1/me/collections': { total: 1, items }, '/api/v1/me/projects': { items: [project], activeProjectId: project.id } });
    renderAt('/collections');
    await userEvent.click(await screen.findByRole('button', { name: 'Scope to “Cold War”' }));
    expect(screen.getByText('Showing collections for “Cold War.”')).toBeTruthy();
    expect(screen.queryByRole('button', { name: 'Show All' })).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1, name: 'Collections' }));
  });

  it('makes a collection by the New Collection sheet, its name required, and opens it', async () => {
    const fetch = server({
      '/api/v1/me/collections': { total: 0, items: [] },
      'POST /api/v1/me/collections': detail({ name: 'Grain', listName: 'Grain' }),
      [`/api/v1/me/collections/${berlinId}`]: detail({ name: 'Grain', listName: 'Grain' }),
    });
    const { router } = renderAt('/collections');
    await userEvent.click(await screen.findByRole('button', { name: 'New Collection' }));
    const sheet = screen.getByRole('dialog', { name: 'New Collection' });
    const create = within(sheet).getByRole('button', { name: 'Create' });
    expect(create.getAttribute('aria-disabled')).toBe('true');
    await userEvent.type(within(sheet).getByRole('textbox', { name: 'Name' }), 'Grain');
    await userEvent.click(create);
    await waitFor(() => expect(router.state.location.pathname).toBe(`/collections/${berlinId}`));
    const made = fetch.mock.calls.find(([, init]) => init?.method === 'POST');
    expect(sent(made?.[1]).body).toEqual({ name: 'Grain' });
    expect(await screen.findByRole('heading', { level: 1, name: 'Grain' })).toBeTruthy();
  });

  it('asks before Delete… in the app’s words, naming the collection, and sends focus on to the next row', async () => {
    let items = [listed({ id: berlinId, name: 'Berlin' }), listed({ id: cubaId, name: 'Cuba' })];
    const fetch = server({
      '/api/v1/me/collections': () => ({ total: items.length, items }),
      [`DELETE /api/v1/me/collections/${berlinId}`]: () => {
        items = items.filter((item) => item.id !== berlinId);
        return null;
      },
    });
    const unsaved = typedIn(fieldKey('collection', berlinId, 'note'), fieldKey('collection', berlinId, 'entry/E1/text'), fieldKey('collection', cubaId, 'note'));
    renderAt('/collections');
    await userEvent.click(await screen.findByRole('button', { name: 'Delete… Berlin' }));
    const question = screen.getByRole('alertdialog', { name: 'Delete “Berlin”?' });
    expect(question.getAttribute('aria-describedby')).toBeTruthy();
    expect(within(question).getByText(
      'Its section headings, note blocks and headnotes go with it. The documents in it, and your notes and highlights on them, stay.',
    )).toBeTruthy();
    expect(within(question).getAllByRole('button').map((button) => button.textContent)).toEqual(['Cancel', 'Delete']);
    await userEvent.click(within(question).getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(fetch.mock.calls.some(([, init]) => init?.method === 'DELETE')).toBe(true));
    await waitFor(() => expect(document.activeElement?.getAttribute('aria-label')).toBe('Delete… Cuba'));
    await waitFor(() => expect(said()).toBe('Deleted Berlin.'));
    // What was typed in it, and wasn't saved, goes with it.
    expect(unsaved()).toEqual([fieldKey('collection', cubaId, 'note')]);
  });

  /** The server's rename as a stub: the name trimmed, one left empty keeping the old, and the renamed first. */
  function renaming(asked = () => {}) {
    let items = [listed({ id: berlinId, name: 'Berlin' }), listed({ id: cubaId, name: 'Cuba' })];
    const fetch = server({
      '/api/v1/me/collections': () => ({ total: items.length, items }),
      [`POST /api/v1/me/collections/${cubaId}/rename`]: (_url: URL, init?: RequestInit) => {
        asked();
        const name = (sent(init).body as { name: string }).name.trim();
        if (name !== '') items = [listed({ id: cubaId, name }), ...items.filter((item) => item.id !== cubaId)];
        return detail({ id: cubaId, name: name || 'Cuba', listName: name || 'Cuba' });
      },
    });
    return fetch;
  }

  it('renames a collection by the app’s Rename Collection alert, the field holding its saved name, and keeps focus on its Rename', async () => {
    const setAside: string[][] = [];
    const fetch = renaming(() => setAside.push(unsaved.setAside()));
    // Another name typed in its settings before, and not saved, gives way to this one, from when it is sent, and nothing else does.
    const [typedBefore, ...others] = [fieldKey('collection', cubaId, 'name'), fieldKey('collection', cubaId, 'note'), fieldKey('collection', berlinId, 'name')];
    const unsaved = typedIn(typedBefore!, ...others);
    renderAt('/collections');
    const rows = await screen.findByRole('list', { name: 'Collections' });
    // Export… first, as the app's row menu has it since L35 (S33f).
    expect(within(within(rows).getAllByRole('listitem')[0]!).getAllByRole('button').map((button) => button.textContent)).toEqual([
      'Export…',
      'Rename',
      'Duplicate',
      'Delete…',
    ]);
    await userEvent.click(screen.getByRole('button', { name: 'Rename Cuba' }));
    const alert = screen.getByRole('dialog', { name: 'Rename Collection' });
    const field = within(alert).getByRole('textbox', { name: 'Collection Name' });
    expect(field).toHaveProperty('value', 'Cuba');
    expect(field.getAttribute('placeholder')).toBe('Collection Name');
    await waitFor(() => expect(document.activeElement).toBe(field));
    await userEvent.clear(field);
    await userEvent.type(field, ' Havana {Enter}');
    await waitFor(() => expect(screen.queryByRole('dialog', { name: 'Rename Collection' })).toBeNull());
    const renamed = fetch.mock.calls.find(([url]) => String(url).endsWith('/rename'));
    expect(sent(renamed?.[1]).body).toEqual({ name: ' Havana ' });
    await waitFor(() => expect(within(rows).getAllByRole('link').map((link) => link.textContent)).toEqual(['Havana', 'Berlin']));
    await waitFor(() => expect(document.activeElement?.getAttribute('aria-label')).toBe('Rename Havana'));
    expect([unsaved(), setAside]).toEqual([others, [[typedBefore]]]);
  });

  it('keeps the old name for a name left empty, Save offered as the app’s alert offers it, and sends nothing for Cancel or the name as it opened', async () => {
    const setAside: string[][] = [];
    const fetch = renaming(() => setAside.push(unsaved.setAside()));
    const typedBefore = fieldKey('collection', cubaId, 'name');
    const unsaved = typedIn(typedBefore);
    renderAt('/collections');
    await userEvent.click(await screen.findByRole('button', { name: 'Rename Cuba' }));
    let alert = screen.getByRole('dialog', { name: 'Rename Collection' });
    await userEvent.type(within(alert).getByRole('textbox', { name: 'Collection Name' }), 'n');
    await userEvent.click(within(alert).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(document.activeElement?.getAttribute('aria-label')).toBe('Rename Cuba'));
    // Save on the name as it opened writes nothing, so a rename made elsewhere since the list was read stands.
    await userEvent.click(screen.getByRole('button', { name: 'Rename Cuba' }));
    alert = screen.getByRole('dialog', { name: 'Rename Collection' });
    expect(within(alert).getByRole('textbox', { name: 'Collection Name' })).toHaveProperty('value', 'Cuba');
    await userEvent.click(within(alert).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(screen.queryByRole('dialog', { name: 'Rename Collection' })).toBeNull());
    await waitFor(() => expect(document.activeElement?.getAttribute('aria-label')).toBe('Rename Cuba'));
    expect(fetch.mock.calls.some(([url]) => String(url).endsWith('/rename'))).toBe(false);

    await userEvent.click(screen.getByRole('button', { name: 'Rename Cuba' }));
    alert = screen.getByRole('dialog', { name: 'Rename Collection' });
    expect(within(alert).getByRole('textbox', { name: 'Collection Name' })).toHaveProperty('value', 'Cuba');
    await userEvent.clear(within(alert).getByRole('textbox', { name: 'Collection Name' }));
    const save = within(alert).getByRole('button', { name: 'Save' });
    expect(save.getAttribute('aria-disabled')).toBe('false');
    await userEvent.click(save);
    await waitFor(() => expect(screen.queryByRole('dialog', { name: 'Rename Collection' })).toBeNull());
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/rename'))?.[1]).body).toEqual({ name: '' });
    expect(within(screen.getByRole('list', { name: 'Collections' })).getAllByRole('link').map((link) => link.textContent)).toEqual([
      'Berlin',
      'Cuba',
    ]);
    await waitFor(() => expect(document.activeElement?.getAttribute('aria-label')).toBe('Rename Cuba'));
    // None of these says what it is to be called, so a name typed in its settings that wasn't saved stays.
    expect([unsaved(), setAside]).toEqual([[typedBefore], [[]]]);
  });

  /** A list of Berlin and Cuba whose answer to `change` waits until the test gives it. */
  function answeredLater(change: string) {
    let answer: (value: unknown) => void = () => {};
    const items = [listed({ id: berlinId, name: 'Berlin' }), listed({ id: cubaId, name: 'Cuba' })];
    const fetch = server({
      '/api/v1/me/collections': { total: items.length, items },
      [change]: () =>
        new Promise((resolve) => {
          answer = resolve;
        }),
    });
    const lists = () => fetch.mock.calls.filter(([url]) => String(url).endsWith('/api/v1/me/collections')).length;
    return { answer: (value: unknown) => answer(value), lists };
  }

  it('leaves a dialog opened since alone when a rename is answered after its Cancel', async () => {
    const later = answeredLater(`POST /api/v1/me/collections/${cubaId}/rename`);
    renderAt('/collections');
    await userEvent.click(await screen.findByRole('button', { name: 'Rename Cuba' }));
    const cuba = screen.getByRole('dialog', { name: 'Rename Collection' });
    await userEvent.type(within(cuba).getByRole('textbox', { name: 'Collection Name' }), 'n{Enter}');
    await userEvent.click(within(cuba).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(document.activeElement?.getAttribute('aria-label')).toBe('Rename Cuba'));
    await userEvent.click(screen.getByRole('button', { name: 'Rename Berlin' }));
    const berlin = within(screen.getByRole('dialog', { name: 'Rename Collection' })).getByRole('textbox', { name: 'Collection Name' });
    await waitFor(() => expect(document.activeElement).toBe(berlin));
    const read = later.lists();
    later.answer(detail({ id: cubaId, name: 'Cuban', listName: 'Cuban' }));
    // Once the answer has been taken, the list is read again; Berlin's alert stays, its field focused.
    await waitFor(() => expect(later.lists()).toBeGreaterThan(read));
    await new Promise((resolve) => requestAnimationFrame(resolve));
    expect(berlin.isConnected).toBe(true);
    expect(document.activeElement).toBe(berlin);
  });

  it('leaves a question asked since alone when a delete is answered after its Cancel', async () => {
    const later = answeredLater(`DELETE /api/v1/me/collections/${berlinId}`);
    renderAt('/collections');
    await userEvent.click(await screen.findByRole('button', { name: 'Delete… Berlin' }));
    const berlin = screen.getByRole('alertdialog', { name: 'Delete “Berlin”?' });
    await userEvent.click(within(berlin).getByRole('button', { name: 'Delete' }));
    await userEvent.click(within(berlin).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(document.activeElement?.getAttribute('aria-label')).toBe('Delete… Berlin'));
    await userEvent.click(screen.getByRole('button', { name: 'Delete… Cuba' }));
    const cuba = screen.getByRole('alertdialog', { name: 'Delete “Cuba”?' });
    await waitFor(() => expect(document.activeElement).toBe(within(cuba).getByRole('button', { name: 'Cancel' })));
    const read = later.lists();
    later.answer(null);
    await waitFor(() => expect(later.lists()).toBeGreaterThan(read));
    await new Promise((resolve) => requestAnimationFrame(resolve));
    expect(cuba.isConnected).toBe(true);
    expect(document.activeElement).toBe(within(cuba).getByRole('button', { name: 'Cancel' }));
  });

  it('leaves a New Collection sheet opened since alone, and opens nothing, when a create is answered after its Cancel', async () => {
    const later = answeredLater('POST /api/v1/me/collections');
    const { router } = renderAt('/collections');
    const opener = await screen.findByRole('button', { name: 'New Collection' });
    await userEvent.click(opener);
    const first = screen.getByRole('dialog', { name: 'New Collection' });
    await userEvent.type(within(first).getByRole('textbox', { name: 'Name' }), 'Grain{Enter}');
    await userEvent.click(within(first).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(document.activeElement).toBe(opener));
    await userEvent.click(opener);
    const field = within(screen.getByRole('dialog', { name: 'New Collection' })).getByRole('textbox', { name: 'Name' });
    await waitFor(() => expect(document.activeElement).toBe(field));
    const read = later.lists();
    later.answer(detail({ name: 'Grain', listName: 'Grain' }));
    // Once the answer has been taken, the list is read again; the sheet opened since stays, its field
    // focused, and the made collection's editor is not opened.
    await waitFor(() => expect(later.lists()).toBeGreaterThan(read));
    await new Promise((resolve) => requestAnimationFrame(resolve));
    expect(field.isConnected).toBe(true);
    expect(document.activeElement).toBe(field);
    expect(router.state.location.pathname).toBe('/collections');
  });

  it('exports a collection from its row, the sheet opening on the format it last exported as, and gives the keyboard back to that Export… (L35, S33f)', async () => {
    // The app's key and map: the collection's id as its uuidString writes it, to its format's raw value.
    window.localStorage.setItem('frus.collections.exportFormatById', JSON.stringify({ [cubaId]: 'bibtex' }));
    const items = [listed({ id: berlinId, name: 'Berlin', documentCount: 2 }), listed({ id: cubaId, name: 'Cuba', documentCount: 1 })];
    const cuba = detail({
      id: cubaId,
      name: 'Cuba',
      listName: 'Cuba',
      documentCount: 1,
      entries: [entry({ id: 'E1', kind: 'document', volumeId: 'frus1961-63v06', documentId: 'd1' })],
    });
    const fetch = server({
      '/api/v1/me/collections': { total: 2, items },
      [`/api/v1/me/collections/${cubaId}`]: cuba,
      [`/api/v1/me/collections/${cubaId}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`/api/v1/me/collections/${cubaId}/export-sentences`]: { formats: [{ format: 'bibtex', sentence: 'A citation for 1 document.' }] },
      '/api/v1/pdf': { available: true },
    });
    const { router } = renderAt('/collections');
    const open = await screen.findByRole('button', { name: 'Export… Cuba' });
    await userEvent.click(open);
    const sheet = await screen.findByRole('dialog', { name: 'Export collection' });
    expect(((await within(sheet).findAllByRole('radio')) as HTMLInputElement[]).find((radio) => radio.checked)?.value).toBe('bibtex');
    expect(within(sheet).getByRole('button', { name: 'Export BibTeX' })).toBeTruthy();
    expect(await within(sheet).findByText('A citation for 1 document.'), 'what Cuba’s export prints').toBeTruthy();
    // The list stays where it was, under the sheet, and Berlin was never read.
    expect(router.state.location.pathname).toBe('/collections');
    expect(fetch.mock.calls.some(([url]) => String(url).endsWith(`/collections/${berlinId}`))).toBe(false);
    await userEvent.click(within(sheet).getByRole('button', { name: 'Close' }));
    await waitFor(() => expect(screen.queryByRole('dialog', { name: 'Export collection' })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(open));
  });

  it('closes a row’s export sheet when its collection was deleted in another window, the keyboard back on the list (S36c)', async () => {
    const errors = vi.spyOn(console, 'error').mockImplementation(() => {});
    let held = true;
    server({
      '/api/v1/me/collections': { total: 1, items: [listed({ id: cubaId, name: 'Cuba' })] },
      [`/api/v1/me/collections/${cubaId}`]: () =>
        held ? detail({ id: cubaId, name: 'Cuba', listName: 'Cuba' }) : new ProblemAnswer(404, 'COLLECTION_NOT_FOUND', 'You have no collection with the id.'),
      '/api/v1/pdf': { available: false },
    });
    renderAt('/collections');
    const open = await screen.findByRole('button', { name: 'Export… Cuba' });
    await userEvent.click(open);
    await screen.findByRole('dialog', { name: 'Export collection' });
    // Back from the other window a minute later, the page reads what it shows again.
    held = false;
    vi.useFakeTimers({ toFake: ['Date'], now: Date.now() + 60_000 });
    act(() => {
      focusManager.setFocused(false);
      focusManager.setFocused(true);
    });
    await waitFor(() => expect(screen.queryByRole('dialog', { name: 'Export collection' })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(open));
    focusManager.setFocused(undefined);
    vi.useRealTimers();
    // React says so where a commit is asked for in the middle of one.
    expect(errors.mock.calls.filter(([message]) => String(message).includes('flushSync'))).toEqual([]);
    errors.mockRestore();
  });
});

describe('a collection’s editor', () => {
  it('draws each row as the app’s: a heading, a document with its chips, a note block, an excerpt and a block', async () => {
    server({ [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline, documentCount: 1 }) });
    renderAt(`/collections/${berlinId}`);
    await screen.findByRole('list', { name: 'Contents' });
    const rows = contentRows();
    expect((within(rows[0]!).getByRole('textbox', { name: 'Section heading' }) as HTMLInputElement).value).toBe('Europe');
    expect(within(rows[1]!).getByText('1. Telegram From the Embassy in the Soviet Union')).toBeTruthy();
    expect(rows[1]!.querySelector('.meta')?.textContent).toBe('d1 · Kennedy-Khrushchev Exchanges · 1960-11-09');
    expect([...rows[1]!.querySelectorAll('.chip')].map((chip) => chip.textContent)).toEqual(['Index', '2 notes']);
    expect(within(rows[2]!).getByText('Read these together.')).toBeTruthy();
    expect(within(rows[3]!).getByRole('group', { name: 'Excerpt from d2: Allow me to congratulate you.' })).toBeTruthy();
    expect(within(rows[4]!).getByText('Chronology')).toBeTruthy();
    expect(within(rows[4]!).getByText('Lists 1 document. Generated from this collection’s documents at export and in the preview.')).toBeTruthy();
    expect(rows.map((row) => row.className.match(/indent-\d/)?.[0])).toEqual(['indent-0', 'indent-1', 'indent-1', 'indent-1', 'indent-1']);
  });

  it('adds its reading list to an Archives Visit from the Add menu, both halves on (S30d)', async () => {
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline, documentCount: 1 }),
      [`/api/v1/me/collections/${berlinId}/visit-documents`]: {
        documents: [
          { volumeId: 'frus1961-63v06', documentId: 'd1' },
          { volumeId: 'frus1961-63v06', documentId: 'd2' },
        ],
        listName: 'Berlin',
        suggestedName: 'Berlin',
      },
      '/api/v1/me/visits': { total: 0, items: [] },
      'POST /api/v1/me/visits': { id: 'V1' },
    });
    renderAt(`/collections/${berlinId}`);
    await screen.findByRole('list', { name: 'Contents' });
    await userEvent.click(screen.getByRole('button', { name: /^Add documents, a section heading/ }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Add to Archives Visit…' }));
    const picker = await screen.findByRole('dialog', { name: 'Add to Archives Visit' });
    expect(within(picker).getByText('Adding 2 documents: their archival sources and unprinted references, from the collection “Berlin”')).toBeTruthy();
    await userEvent.click(within(picker).getByRole('button', { name: 'New Archives Visit' }));
    await waitFor(() => expect(fetch.mock.calls.some(([url, init]) => String(url).endsWith('/api/v1/me/visits') && init?.method === 'POST')).toBe(true));
    const made = fetch.mock.calls.find(([url, init]) => String(url).endsWith('/api/v1/me/visits') && init?.method === 'POST');
    expect(JSON.parse(String(made?.[1]?.body))).toEqual({
      name: 'Berlin',
      documents: [
        { volumeId: 'frus1961-63v06', documentId: 'd1' },
        { volumeId: 'frus1961-63v06', documentId: 'd2' },
      ],
      includeSource: true,
      includeExternalRefs: true,
    });
  });

  it('says why a collection’s add found no reading list (S30d)', async () => {
    server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline, documentCount: 1 }),
      [`/api/v1/me/collections/${berlinId}/visit-documents`]: new ProblemAnswer(409, 'SAVED_SEARCH_MISSING', 'The linked saved search could not be found.'),
    });
    renderAt(`/collections/${berlinId}`);
    await screen.findByRole('list', { name: 'Contents' });
    await userEvent.click(screen.getByRole('button', { name: /^Add documents, a section heading/ }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Add to Archives Visit…' }));
    const alert = await screen.findByRole('alertdialog', { name: 'Couldn’t Add to Archives Visit' });
    expect(within(alert).getByText('The linked saved search could not be found.')).toBeTruthy();
  });

  it('names each row’s remove for its kind, with the app’s help as its tip (FRUS-Explorer#1941)', async () => {
    server({ [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline, documentCount: 1 }) });
    renderAt(`/collections/${berlinId}`);
    await screen.findByRole('list', { name: 'Contents' });
    const removes: (string | null)[][] = [];
    for (const row of contentRows().slice(1)) {
      await userEvent.click(within(row).getByRole('button', { name: /^Actions: / }));
      const last = within(screen.getByRole('menu')).getAllByRole('menuitem').at(-1)!;
      removes.push([last.textContent, last.getAttribute('title')]);
      await userEvent.keyboard('{Escape}');
    }
    expect(removes).toEqual([
      ['Remove document', 'Remove this document from the collection'],
      ['Delete note block', 'Delete this note block and its text'],
      ['Remove excerpt', 'Remove this excerpt from the collection'],
      ['Remove block', 'Remove this block from the collection'],
    ]);
  });

  it('collapses a section, saying how many it hides', async () => {
    server({ [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline }) });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collapse section' }));
    expect(contentRows()).toHaveLength(1);
    expect(screen.getByText('4 hidden')).toBeTruthy();
    await userEvent.click(screen.getByRole('button', { name: 'Expand section' }));
    expect(contentRows()).toHaveLength(5);
  });

  it('adds a section heading from the Add menu and puts focus in its title', async () => {
    const heading = entry({ id: 'E9', kind: 'heading', text: '', depth: 1 });
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail(),
      [`POST /api/v1/me/collections/${berlinId}/blocks`]: { collection: detail({ entries: [heading] }), entryIds: ['E9'] },
    });
    renderAt(`/collections/${berlinId}`);
    expect(await screen.findByText('No content yet. Add documents, headings, notes, and apparatus from the toolbar above.')).toBeTruthy();
    await userEvent.click(screen.getByRole('button', { name: /Add documents, a section heading/ }));
    const menu = screen.getByRole('menu');
    expect(within(menu).getByRole('menuitem', { name: 'Add Highlighted Passages…' }).getAttribute('aria-disabled')).toBe('true');
    // The kit's nine since S33b, in step 2's order.
    expect(within(within(menu).getByRole('group', { name: 'Apparatus' })).getAllByRole('menuitem').map((item) => item.textContent)).toEqual([
      'Bibliography',
      'Chronology',
      'Sources & Archives',
      'Persons Index',
      'Thematic Index',
      'Documents Cited, Not Included',
      'Abbreviations & Terms',
      'Archival Files Cited',
      'Note on the Text',
    ]);
    await userEvent.click(within(menu).getByRole('menuitem', { name: 'Add Section Heading' }));
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('textbox', { name: 'Section heading' })));
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/blocks'))?.[1]).body).toEqual({ kind: 'heading' });
  });

  it('moves a row down as the app’s Move Down does, a heading taking its section', async () => {
    const two = [
      entry({ id: 'E1', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 2 }),
      entry({ id: 'E2', kind: 'document', depth: 1, volumeId: 'frus1961-63v06', documentId: 'd1' }),
      entry({ id: 'E3', kind: 'heading', text: 'Asia', depth: 1, sectionEnd: 4 }),
      entry({ id: 'E4', kind: 'document', depth: 1, volumeId: 'frus1961-63v06', documentId: 'd2' }),
    ];
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: two }),
      [`POST /api/v1/me/collections/${berlinId}/move`]: detail({ entries: two }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Actions: Europe' }));
    expect(within(screen.getByRole('menu')).queryByRole('menuitem', { name: 'Move Up' })).toBeNull();
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Move Down' }));
    await waitFor(() => expect(fetch.mock.calls.some(([url]) => String(url).endsWith('/move'))).toBe(true));
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/move'))?.[1]).body).toEqual({ entryId: 'E1', before: 'E4' });
  });

  it('asks before a heading’s Delete Section, with the app’s count', async () => {
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline }),
      [`POST /api/v1/me/collections/${berlinId}/entries/E1/delete-section`]: detail(),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Actions: Europe' }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Delete Section' }));
    const question = screen.getByRole('alertdialog', { name: 'Delete Section?' });
    expect(within(question).getByText('Deletes this heading and the 4 entries it contains.')).toBeTruthy();
    await userEvent.click(within(question).getByRole('button', { name: 'Delete Section' }));
    await waitFor(() => expect(fetch.mock.calls.some(([url]) => String(url).endsWith('/delete-section'))).toBe(true));
  });

  it('says a section with nothing in it holds no entries, and one with a single entry holds 1 (S38a)', async () => {
    server({
      [`/api/v1/me/collections/${berlinId}`]: detail({
        entries: [
          entry({ id: 'E1', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 1 }),
          entry({ id: 'E2', kind: 'heading', text: 'Asia', depth: 1, sectionEnd: 3 }),
          entry({ id: 'E3', kind: 'document', depth: 1, volumeId: 'frus1961-63v06', documentId: 'd2' }),
        ],
      }),
    });
    renderAt(`/collections/${berlinId}`);
    for (const { section, says } of [
      { section: 'Europe', says: 'Deletes this heading. It contains no entries.' },
      { section: 'Asia', says: 'Deletes this heading and the 1 entry it contains.' },
    ]) {
      await userEvent.click(await screen.findByRole('button', { name: `Actions: ${section}` }));
      await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Delete Section' }));
      const question = screen.getByRole('alertdialog', { name: 'Delete Section?' });
      expect(within(question).getByText(says)).toBeTruthy();
      await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));
    }
  });

  it('says under each of Sort by Date’s two what it does to the sections, and offers neither with one document to order (S38a)', async () => {
    const second = entry({ id: 'E6', kind: 'document', depth: 1, volumeId: 'frus1961-63v06', documentId: 'd2', header: '2. Message' });
    for (const { entries, offered } of [
      { entries: [...outline, second], offered: true },
      { entries: outline, offered: false },
    ]) {
      server({ [`/api/v1/me/collections/${berlinId}`]: detail({ entries }) });
      renderAt(`/collections/${berlinId}`);
      await userEvent.click(await screen.findByRole('button', { name: 'Sort by Date' }));
      const menu = within(screen.getByRole('menu'));
      const items = [
        menu.getByRole('menuitem', { name: 'Across the Whole Collection', description: 'Documents can move to another section' }),
        menu.getByRole('menuitem', { name: 'Within Each Section', description: 'Documents stay in their sections' }),
      ];
      expect(menu.getAllByRole('menuitem')).toEqual(items);
      expect(menu.getByText('Documents can move to another section')).toBeTruthy();
      expect(items.map((item) => item.getAttribute('aria-disabled'))).toEqual(offered ? [null, null] : ['true', 'true']);
      cleanup();
    }
  });

  /** A row of each kind, the first three holding the reader's work as the server says. */
  const holding: CollectionEntry[] = [
    entry({ id: 'H1', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 6, holds: 'sectionDefaults', bodyDepthOverride: 'index' }),
    entry({ id: 'D1', kind: 'document', depth: 1, volumeId: 'frus1961-63v06', documentId: 'd1', header: 'Headnoted', holds: 'documentHeadnote' }),
    entry({ id: 'P1', kind: 'prose', depth: 1, text: 'Read these together.', holds: 'noteBlockText' }),
    entry({ id: 'X1', kind: 'excerpt', depth: 1, volumeId: 'frus1961-63v06', documentId: 'd2', text: 'Allow me to congratulate you.' }),
    entry({ id: 'D2', kind: 'document', depth: 1, volumeId: 'frus1961-63v06', documentId: 'd2', header: 'At its defaults' }),
    entry({ id: 'G1', kind: 'generated', depth: 1, generatedBlockType: 'chronology' }),
  ];

  it('asks before a row’s delete takes the reader’s work, in the app’s words for what it holds, Cancel first, as the app’s has since #1941', async () => {
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: holding }),
      [`DELETE /api/v1/me/collections/${berlinId}/entries/P1`]: detail({ entries: holding.filter((each) => each.id !== 'P1') }),
    });
    const deletes = () => fetch.mock.calls.filter(([, init]) => init?.method === 'DELETE').map(([url]) => String(url).split('/').pop());
    renderAt(`/collections/${berlinId}`);
    const menuOf = (name: string) => screen.findByRole('button', { name: `Actions: ${name}` });
    await menuOf('Note block');
    const fields = ['entry/P1/text', 'entry/P10/text', 'note'].map((field) => fieldKey('collection', berlinId, field));
    const unsaved = typedIn(...fields);

    async function choose(row: string, item: string) {
      await userEvent.click(await menuOf(row));
      await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: item }));
    }

    // A note block with text: Delete Note Block?, Cancel first and focused; Cancel keeps it, focus back on its menu.
    await choose('Note block', 'Delete note block');
    let question = await screen.findByRole('alertdialog', { name: 'Delete Note Block?' });
    expect(within(question).getByText('Its text goes with it.')).toBeTruthy();
    expect(within(question).getAllByRole('button').map((button) => button.textContent)).toEqual(['Cancel', 'Delete Note Block']);
    expect(document.activeElement).toBe(within(question).getByRole('button', { name: 'Cancel' }));
    await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Actions: Note block' })));
    expect(deletes()).toEqual([]);

    // A heading's Delete Heading Only, its section defaults going with it; Escape is Cancel.
    await choose('Europe', 'Delete Heading Only');
    question = await screen.findByRole('alertdialog', { name: 'Delete Heading?' });
    expect(
      within(question).getByText('Its section defaults go with it. The entries under it stay.'),
    ).toBeTruthy();
    expect(within(question).getByRole('button', { name: 'Delete Heading' })).toBeTruthy();
    fireEvent(question, new Event('cancel', { cancelable: true }));
    expect(screen.queryByRole('alertdialog')).toBeNull();

    // A document with its headnote draft.
    await choose('Headnoted', 'Remove document');
    question = await screen.findByRole('alertdialog', { name: 'Remove Document?' });
    expect(
      within(question).getByText(
        'Its headnote and its settings in this collection go with it. The document, and your notes and highlights on it, stay.',
      ),
    ).toBeTruthy();
    await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));
    expect(deletes()).toEqual([]);

    // Confirmed, the note block goes.
    await choose('Note block', 'Delete note block');
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete Note Block?' })).getByRole('button', { name: 'Delete Note Block' }));
    await waitFor(() => expect(deletes()).toEqual(['P1']));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    // What was typed in it, and wasn't saved, goes with it, and with nothing else of the collection.
    await waitFor(() => expect(unsaved()).toEqual(fields.slice(1)));
  });

  it('deletes a section with all that is in it, and with what was typed there and wasn’t saved', async () => {
    const after = entry({ id: 'E6', kind: 'heading', text: 'Asia', depth: 1, sectionEnd: 6 });
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: [...outline, after] }),
      [`POST /api/v1/me/collections/${berlinId}/entries/E1/delete-section`]: detail({ entries: [after] }),
    });
    renderAt(`/collections/${berlinId}`);
    await screen.findByRole('button', { name: 'Actions: Asia' });
    const fields = ['entry/E1/text', 'entry/E2/titleOverride', 'entry/E3/text', 'entry/E6/text', 'note'].map((field) => fieldKey('collection', berlinId, field));
    const unsaved = typedIn(...fields);
    const deletes = async (answer: string) => {
      await userEvent.click(await screen.findByRole('button', { name: 'Actions: Europe' }));
      await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Delete Section' }));
      await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete Section?' })).getByRole('button', { name: answer }));
    };
    await deletes('Cancel');
    expect(unsaved()).toEqual(fields);
    await deletes('Delete Section');
    await waitFor(() => expect(unsaved()).toEqual(fields.slice(3)));
    expect(fetch.mock.calls.filter(([, init]) => init?.method === 'POST')).toHaveLength(1);
  });

  it('deletes at once a row that holds none of the reader’s work: an excerpt, a block and a document at its defaults', async () => {
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: holding }),
      [`DELETE /api/v1/me/collections/${berlinId}/entries/X1`]: detail({ entries: holding }),
      [`DELETE /api/v1/me/collections/${berlinId}/entries/G1`]: detail({ entries: holding }),
      [`DELETE /api/v1/me/collections/${berlinId}/entries/D2`]: detail({ entries: holding }),
    });
    const deletes = () => fetch.mock.calls.filter(([, init]) => init?.method === 'DELETE').map(([url]) => String(url).split('/').pop());
    renderAt(`/collections/${berlinId}`);
    for (const [row, item, id] of [
      [/^Actions: Excerpt from d2/, 'Remove excerpt', 'X1'],
      ['Actions: Chronology', 'Remove block', 'G1'],
      ['Actions: At its defaults', 'Remove document', 'D2'],
    ] as const) {
      await userEvent.click(await screen.findByRole('button', { name: row }));
      await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: item }));
      await waitFor(() => expect(deletes().at(-1)).toBe(id));
      expect(screen.queryByRole('alertdialog')).toBeNull();
    }
  });

  it('saves a heading’s title as it is typed, once the typing stops', async () => {
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline }),
      [`PATCH /api/v1/me/collections/${berlinId}/entries/E1`]: (_url: URL, init?: RequestInit) =>
        detail({ entries: [{ ...outline[0]!, text: sent(init).body.text }, ...outline.slice(1)] }),
    });
    renderAt(`/collections/${berlinId}`);
    const title = await screen.findByRole('textbox', { name: 'Section heading' });
    await userEvent.type(title, ' 1961');
    await waitFor(() => expect(fetch.mock.calls.some(([, init]) => init?.method === 'PATCH')).toBe(true), { timeout: 2000 });
    const patches = fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH');
    expect(patches).toHaveLength(1);
    expect(sent(patches[0]![1]).body).toEqual({ text: 'Europe 1961' });
  });

  it('chooses a template in step 1, says what changed and undoes it, Summaries offered only where the server offers it', async () => {
    // The stored fields as the choice found them, which Undo sends back as they are.
    const before = {
      defaultBodyDepth: 'full',
      footnoteStyle: 'all',
      includeFootnotes: true,
      includeSourceNote: false,
      includeNotes: true,
      applyHighlights: false,
      defaultIncludeHeadnote: false,
    };
    const annotated = detail({
      entries: outline,
      includeSourceNote: true,
      applyHighlights: true,
      defaultIncludeHeadnote: true,
      opening: 'volumeHeading',
      documentsSummary: 'Full text with your annotations',
      presets: [
        { id: 'fullTextAsPrinted', active: false },
        { id: 'fullTextWithAnnotations', active: true },
        { id: 'citationsWithNotes', active: false },
        { id: 'citationsWithSourceNotes', active: false },
        { id: 'fullTextWithEverything', active: false },
      ],
    });
    const sentence = 'Changed Opening from The citation leads to The volume’s heading leads, and turned on Archival source note, Highlights in body and Headnotes.';
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline, documentsDifferences: 'Archival source note: Off. Research notes: On.' }),
      [`POST /api/v1/me/collections/${berlinId}/preset`]: { collection: annotated, sentence, before },
      [`POST /api/v1/me/collections/${berlinId}/preset/undo`]: detail({ entries: outline }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    // Step 1's row, Step 1, Documents, says what is set, and opens the step under it.
    const step = within(settings).getByRole('button', { name: 'Step 1, Documents', description: 'Like Full text as printed · 2 differ' });
    expect(step.getAttribute('aria-expanded')).toBe('false');
    expect(within(settings).queryByRole('heading', { name: 'Templates' })).toBeNull();
    await userEvent.click(step);
    expect(step.getAttribute('aria-expanded')).toBe('true');
    expect(within(settings).queryByRole('button', { name: 'Summaries' })).toBeNull();
    expect(within(settings).getAllByRole('button', { name: /^(Full text|Citations) / })).toHaveLength(5);
    expect(within(settings).getByText('Archival source note: Off. Research notes: On.')).toBeTruthy();
    const card = within(settings).getByRole('button', {
      name: 'Full text with your annotations',
      description:
        'Full text · source notes · notes · highlights · headnotes. A headnote prints only where the document has one. Sets the seven settings below. Undo stays offered while this screen is open.',
    });
    expect(card.getAttribute('aria-pressed')).toBe('false');
    await userEvent.click(card);
    await waitFor(() => expect(card.getAttribute('aria-pressed')).toBe('true'));
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/preset'))?.[1]).body).toEqual({ preset: 'fullTextWithAnnotations' });
    // The line says what changed, in its place of the differences, under the card's row, two cards to a row as the
    // app's grid: its Undo the stop after the row's cards, before the next row's.
    expect(within(settings).getByText(sentence).closest('[role="status"]')).not.toBeNull();
    expect(within(settings).queryByText('Archival source note: Off. Research notes: On.')).toBeNull();
    const undo = within(settings).getByRole('button', { name: 'Undo' });
    const next = within(settings).getByRole('button', { name: 'Citations with your notes' });
    expect(card.compareDocumentPosition(undo) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(undo.compareDocumentPosition(next) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(document.activeElement).toBe(card);
    await userEvent.tab();
    expect(document.activeElement).toBe(undo);
    expect(
      within(settings).getByRole('button', {
        name: 'Full text with your annotations',
        description: 'Active Sets the seven settings below. Undo stays offered while this screen is open.',
      }),
    ).toBe(card);
    expect((within(settings).getByRole('combobox', { name: 'Opening' }) as HTMLSelectElement).value).toBe('volumeHeading');
    await userEvent.click(within(settings).getByRole('button', { name: 'Undo' }));
    await waitFor(() => expect(within(settings).queryByRole('button', { name: 'Undo' })).toBeNull());
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/preset/undo'))?.[1]).body).toEqual({ before });
    expect(document.activeElement).toBe(card);
    expect(card.getAttribute('aria-pressed')).toBe('false');
    // Highlights in body only where the body depth prints the text.
    expect((within(settings).getByRole('switch', { name: 'Highlights in body' }) as HTMLInputElement).disabled).toBe(false);
  });

  /** A saved template's card as the server lists it, Briefing by default. */
  const briefing = (fields: Partial<SavedTemplate> = {}): SavedTemplate => ({
    id: templateId,
    name: 'Briefing',
    line: 'Full text · footnotes · notes · the citation leads',
    active: false,
    ...fields,
  });
  const templateDocuments = { opening: 'citation', bodyDepth: 'full', footnotes: true, sourceNote: false, notes: true, highlights: false, headnotes: false };
  const hint = 'Sets the seven settings below. Undo stays offered while this screen is open.';

  it('saves step 1’s seven as a template under the name typed, listed under the six, with the kit’s line and an Undo that deletes it (L47, S33f)', async () => {
    let current = detail({ entries: outline });
    const saved = () =>
      detail({
        entries: outline,
        savedTemplates: [briefing({ active: true })],
        saveRefusal: 'Briefing already has these settings. Change one to save a template of your own.',
        documentsSummary: 'Briefing',
      });
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: () => current,
      'POST /api/v1/me/collection-templates': () => {
        current = saved();
        return {
          template: { id: templateId, name: 'Briefing', line: briefing().line, documents: templateDocuments },
          sentence: 'Saved Briefing. It is listed here for every collection on this server.',
          collection: current,
        };
      },
      [`DELETE /api/v1/me/collection-templates/${templateId}`]: () => {
        current = detail({ entries: outline });
        return { sentence: 'Deleted Briefing. Every collection keeps the settings it has.', restore: { name: 'Briefing', documents: templateDocuments } };
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    // Your Templates, under the six, with no template yet: Save as Template… with the app's hint, and the footer.
    const mine = within(settings).getByRole('region', { name: 'Your Templates' });
    expect(within(settings).getByRole('region', { name: 'Templates' }).compareDocumentPosition(mine) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    const save = within(mine).getByRole('button', { name: 'Save as Template…', description: 'Keeps the seven settings below as a template you name.' });
    expect(save.getAttribute('aria-disabled')).toBe('false');
    expect(
      within(mine).getByText(
        'Save the seven settings below as a named template so you can reuse them for other collections. Templates you save are listed here for every collection on this server. Renaming or deleting templates doesn’t affect collections that use them.',
      ),
    ).toBeTruthy();

    // The name field, its Save waiting for a name, its Cancel back to the button.
    await userEvent.click(save);
    let field = within(mine).getByRole('textbox', { name: 'Name for the new template' });
    expect(document.activeElement).toBe(field);
    expect(field.getAttribute('placeholder')).toBe('Template name');
    expect(within(mine).getByRole('button', { name: 'Save Template' }).getAttribute('aria-disabled')).toBe('true');
    await userEvent.type(field, '   ');
    expect(within(mine).getByRole('button', { name: 'Save Template' }).getAttribute('aria-disabled')).toBe('true');
    await userEvent.click(within(mine).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(document.activeElement).toBe(within(mine).getByRole('button', { name: 'Save as Template…' })));
    expect(fetch.mock.calls.some(([url]) => String(url).endsWith('/collection-templates'))).toBe(false);

    // Saved under the name trimmed: its card in force, the step's row naming it, the kit's line with Undo, and Save as
    // Template… not offered, with the kit's refusal under it.
    await userEvent.click(within(mine).getByRole('button', { name: 'Save as Template…' }));
    field = within(mine).getByRole('textbox', { name: 'Name for the new template' });
    await userEvent.type(field, '  Briefing {Enter}');
    await waitFor(() => expect(within(mine).getByText('Saved Briefing. It is listed here for every collection on this server.')).toBeTruthy());
    const made = fetch.mock.calls.find(([url, init]) => String(url).endsWith('/collection-templates') && init?.method === 'POST');
    expect(sent(made?.[1]).body).toEqual({ name: 'Briefing', collection: berlinId });
    const card = within(mine).getByRole('button', { name: 'Briefing', description: `Active ${hint}` });
    expect(card.getAttribute('aria-pressed')).toBe('true');
    expect(within(settings).getByRole('button', { name: 'Step 1, Documents', description: 'Briefing' })).toBeTruthy();
    const refused = within(mine).getByRole('button', {
      name: 'Save as Template…',
      description: 'Briefing already has these settings. Change one to save a template of your own.',
    });
    expect(refused.getAttribute('aria-disabled')).toBe('true');
    await waitFor(() => expect(document.activeElement).toBe(refused));
    await userEvent.click(refused);
    expect(within(mine).queryByRole('textbox')).toBeNull();

    // Undo deletes it, and the keyboard goes back to Save as Template….
    await userEvent.click(within(mine).getByRole('button', { name: 'Undo' }));
    await waitFor(() => expect(within(mine).queryByRole('button', { name: 'Briefing' })).toBeNull());
    expect(fetch.mock.calls.some(([url, init]) => String(url).endsWith(`/collection-templates/${templateId}`) && init?.method === 'DELETE')).toBe(true);
    expect(within(mine).queryByText('Saved Briefing. It is listed here for every collection on this server.')).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(within(mine).getByRole('button', { name: 'Save as Template…' })));
  });

  it('chooses a saved template as one of the six, renames it, and deletes it with an Undo that saves it again under its id (L47, S33f)', async () => {
    const before = {
      defaultBodyDepth: 'index',
      footnoteStyle: 'all',
      includeFootnotes: true,
      includeSourceNote: false,
      includeNotes: true,
      applyHighlights: false,
      defaultIncludeHeadnote: false,
    };
    const listing = (fields: Partial<SavedTemplate> = {}) =>
      detail({
        entries: outline,
        defaultBodyDepth: fields.active ? 'full' : 'index',
        savedTemplates: [briefing(fields)],
        documentsSummary: fields.active ? (fields.name ?? 'Briefing') : 'Like Citations with your notes · 1 differs',
        ...(fields.active ? { saveRefusal: `${fields.name ?? 'Briefing'} already has these settings. Change one to save a template of your own.` } : {}),
      });
    let current = listing();
    const restore = { name: 'Brief', documents: templateDocuments, createdAt: '2026-10-24T00:00:00.000Z' };
    const sentence = 'Changed Body depth from Index / outline to Full document.';
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: () => current,
      [`POST /api/v1/me/collections/${berlinId}/preset`]: () => {
        current = listing({ active: true });
        return { collection: current, sentence, before };
      },
      [`POST /api/v1/me/collections/${berlinId}/preset/undo`]: () => {
        current = listing();
        return current;
      },
      [`POST /api/v1/me/collection-templates/${templateId}/rename`]: (_url: URL, init?: RequestInit) => {
        const name = (sent(init).body as { name: string }).name.trim();
        current = listing({ name });
        return { id: templateId, name, line: briefing().line, documents: templateDocuments };
      },
      [`DELETE /api/v1/me/collection-templates/${templateId}`]: () => {
        current = detail({ entries: outline, defaultBodyDepth: 'index', documentsSummary: 'Like Citations with your notes · 1 differs' });
        return { sentence: 'Deleted Brief. Every collection keeps the settings it has.', restore };
      },
      [`POST /api/v1/me/collection-templates/${templateId}/restore`]: () => {
        current = listing({ name: 'Brief' });
        return { id: templateId, name: 'Brief', line: briefing().line, documents: templateDocuments, createdAt: restore.createdAt };
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    const mine = within(settings).getByRole('region', { name: 'Your Templates' });
    // The card's value is its line, the kit's, and its hint the six's.
    const card = within(mine).getByRole('button', { name: 'Briefing', description: `Full text · footnotes · notes · the citation leads ${hint}` });
    expect(card.getAttribute('aria-pressed')).toBe('false');

    // Chosen, it writes its seven by its id, with the kit's line and Undo under its row, as one of the six's.
    await userEvent.click(card);
    await waitFor(() => expect(card.getAttribute('aria-pressed')).toBe('true'));
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/preset'))?.[1]).body).toEqual({ template: templateId });
    expect(within(mine).getByText(sentence).closest('[role="status"]')).not.toBeNull();
    expect(within(within(settings).getByRole('region', { name: 'Templates' })).queryByText(sentence)).toBeNull();
    const undo = within(mine).getByRole('button', { name: 'Undo' });
    expect(card.compareDocumentPosition(undo) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    await userEvent.click(undo);
    await waitFor(() => expect(card.getAttribute('aria-pressed')).toBe('false'));
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/preset/undo'))?.[1]).body).toEqual({ before });
    expect(document.activeElement).toBe(card);

    // Rename…, from the card's menu: the field holds the name, Escape is the field's Cancel and not the sheet's.
    await userEvent.click(within(mine).getByRole('button', { name: 'Actions: Briefing' }));
    expect(screen.getAllByRole('menuitem').map((item) => item.textContent)).toEqual(['Rename…', 'Delete Template']);
    await userEvent.click(screen.getByRole('menuitem', { name: 'Rename…' }));
    let field = within(mine).getByRole('textbox', { name: 'New name for Briefing' });
    expect(field).toHaveProperty('value', 'Briefing');
    await userEvent.keyboard('{Escape}');
    expect(screen.getByRole('dialog', { name: 'Collection settings' })).toBe(settings);
    await waitFor(() => expect(document.activeElement).toBe(within(mine).getByRole('button', { name: 'Actions: Briefing' })));
    await userEvent.click(within(mine).getByRole('button', { name: 'Actions: Briefing' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Rename…' }));
    field = within(mine).getByRole('textbox', { name: 'New name for Briefing' });
    await userEvent.clear(field);
    await userEvent.type(field, ' Brief ');
    await userEvent.click(within(mine).getByRole('button', { name: 'Rename' }));
    await waitFor(() => expect(within(mine).getByRole('button', { name: 'Brief' })).toBeTruthy());
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/rename'))?.[1]).body).toEqual({ name: 'Brief' });
    await waitFor(() => expect(document.activeElement).toBe(within(mine).getByRole('button', { name: 'Actions: Brief' })));

    // Delete Template: the kit's line, and the keyboard on its Undo, which saves it again under its id.
    await userEvent.click(within(mine).getByRole('button', { name: 'Actions: Brief' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Delete Template' }));
    await waitFor(() => expect(within(mine).queryByRole('button', { name: 'Brief' })).toBeNull());
    expect(within(mine).getByText('Deleted Brief. Every collection keeps the settings it has.')).toBeTruthy();
    const restoreUndo = within(mine).getByRole('button', { name: 'Undo' });
    await waitFor(() => expect(document.activeElement).toBe(restoreUndo));
    await userEvent.click(restoreUndo);
    await waitFor(() => expect(within(mine).getByRole('button', { name: 'Brief' })).toBeTruthy());
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/restore'))?.[1]).body).toEqual(restore);
    await waitFor(() => expect(document.activeElement).toBe(within(mine).getByRole('button', { name: 'Actions: Brief' })));
  });

  it('reads step 1 again when a saved template was deleted in another window, its card refused in the server’s words (L47, S33f)', async () => {
    let current = detail({ entries: outline, savedTemplates: [briefing()] });
    server({
      [`/api/v1/me/collections/${berlinId}`]: () => current,
      [`POST /api/v1/me/collections/${berlinId}/preset`]: () => {
        current = detail({ entries: outline });
        return new ProblemAnswer(404, 'TEMPLATE_NOT_FOUND', 'You have no such template.');
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    const mine = within(settings).getByRole('region', { name: 'Your Templates' });
    await userEvent.click(within(mine).getByRole('button', { name: 'Briefing' }));
    expect((await within(settings).findByRole('alert')).textContent).toBe('You have no such template.');
    // Read again, the step draws the templates as the server holds them: the card is gone.
    await waitFor(() => expect(within(mine).queryByRole('button', { name: 'Briefing' })).toBeNull());
  });

  it('gives a document’s eight settings to the others chosen, from its row’s menu, with the kit’s line and an Undo (L47, S33f)', async () => {
    const documentEntry = (id: string, documentId: string, fields: Partial<CollectionEntry> = {}) =>
      entry({ id, kind: 'document', depth: 1, volumeId: 'frus1961-63v06', documentId, ...fields });
    const held = [
      entry({ id: 'E1', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 4 }),
      documentEntry('E2', 'd1', { bodyDepthOverride: 'index', includeFootnotesOverride: false }),
      documentEntry('E3', 'd2', { includeSourceNoteOverride: true }),
      documentEntry('E4', 'd3'),
    ];
    const given = held.map((each) => (each.id === 'E3' || each.id === 'E4' ? { ...each, bodyDepthOverride: 'index', includeFootnotesOverride: false, includeSourceNoteOverride: undefined } : each));
    let current = detail({ entries: held, documentCount: 3 });
    const sheet = {
      entryId: 'E2',
      sourceName: 'd1',
      settings: [
        { setting: 'bodyDepth', label: 'Body depth', value: 'Index / outline' },
        { setting: 'summaryPrompt', label: 'Summary prompt', value: 'Follow the collection: None' },
        { setting: 'footnotes', label: 'Footnotes', value: 'Off' },
        { setting: 'sourceNote', label: 'Archival source note', value: 'Follow the collection: Off' },
        { setting: 'seeAlso', label: 'See also', value: 'Follow the collection: Off' },
        { setting: 'notes', label: 'Research notes', value: 'Follow the collection: On' },
        { setting: 'highlights', label: 'Highlights in body', value: 'Follow the collection: Off' },
        { setting: 'headnotes', label: 'Headnotes', value: 'Follow the collection: Off' },
      ],
      targets: [
        { entryId: 'E3', name: 'd2', volumeId: 'frus1961-63v06', documentId: 'd2' },
        { entryId: 'E4', name: 'd3', volumeId: 'frus1961-63v06', documentId: 'd3' },
      ],
    };
    const undo = { before: [{ entryId: 'E3', choices: { sourceNote: true } }, { entryId: 'E4', choices: {} }] };
    const sentence = '2 documents now have the same settings as d1.';
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: () => current,
      [`/api/v1/me/collections/${berlinId}/entries/E2/same-settings`]: sheet,
      [`POST /api/v1/me/collections/${berlinId}/entries/E2/same-settings`]: () => {
        current = detail({ entries: given, documentCount: 3 });
        return { collection: current, sentence, undo };
      },
      [`POST /api/v1/me/collections/${berlinId}/same-settings/undo`]: () => {
        current = detail({ entries: held, documentCount: 3 });
        return current;
      },
    });
    renderAt(`/collections/${berlinId}`);
    // After Open Document, as the app's menu has it.
    const menu = await screen.findByRole('button', { name: 'Actions: d1' });
    await userEvent.click(menu);
    expect(screen.getAllByRole('menuitem').slice(0, 2).map((item) => item.textContent)).toEqual(['Open Document', 'Same Settings for Others…']);
    await userEvent.click(screen.getByRole('menuitem', { name: 'Same Settings for Others…' }));
    const dialog = screen.getByRole('dialog', { name: 'Same Settings for Others' });
    const done = within(dialog).getByRole('button', { name: 'Done' });
    await waitFor(() => expect(document.activeElement).toBe(done));
    const source = await within(dialog).findByRole('region', { name: 'The settings of d1' });
    expect([...source.querySelectorAll('dt')].map((term) => term.textContent)).toEqual(sheet.settings.map((row) => row.label));
    expect([...source.querySelectorAll('dd')].map((value) => value.textContent)).toEqual(sheet.settings.map((row) => row.value));
    expect(
      within(source).getByText(
        'Gives the eight settings above, as they are here. A setting on “Follow” stays “Follow,” so a document elsewhere in the collection may get a different value. Titles, date lines, selected notes and highlights, and headnote text are never changed.',
      ),
    ).toBeTruthy();

    // Each document chosen with a press, Choose All and None, and Give counting the ones chosen.
    const targets = within(dialog).getByRole('list', { name: 'Give them to' });
    const give = within(dialog).getByRole('button', { name: 'Give These Settings' });
    expect(give.getAttribute('aria-disabled')).toBe('true');
    const second = within(targets).getByRole('button', { name: 'd2 frus1961-63v06 · d2' });
    await userEvent.click(second);
    expect(second.getAttribute('aria-pressed')).toBe('true');
    expect(give.textContent).toBe('Give 1 Document These Settings');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Choose All' }));
    expect(within(targets).getAllByRole('button').map((button) => button.getAttribute('aria-pressed'))).toEqual(['true', 'true']);
    await userEvent.click(within(dialog).getByRole('button', { name: 'Choose None' }));
    expect(give.getAttribute('aria-disabled')).toBe('true');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Choose All' }));
    expect(give.textContent).toBe('Give 2 Documents These Settings');

    // Given: the kit's line, with Undo, which writes back what each had.
    await userEvent.click(give);
    await waitFor(() => expect(within(dialog).getByText(sentence).closest('[role="status"]')).not.toBeNull());
    const gave = fetch.mock.calls.find(([url, init]) => String(url).endsWith('/entries/E2/same-settings') && init?.method === 'POST');
    expect(sent(gave?.[1]).body).toEqual({ targets: ['E3', 'E4'] });
    await userEvent.click(within(dialog).getByRole('button', { name: 'Undo' }));
    await waitFor(() => expect(within(dialog).queryByText(sentence)).toBeNull());
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/same-settings/undo'))?.[1]).body).toEqual({ undo });
    expect(document.activeElement).toBe(give);

    // Done closes it, and the keyboard goes back to the row's menu.
    await userEvent.click(done);
    await waitFor(() => expect(screen.queryByRole('dialog', { name: 'Same Settings for Others' })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Actions: d1' })));
  });

  it('offers Same Settings for Others… only where the collection takes documents by hand and holds another document (L47, S33f)', async () => {
    const one = [entry({ id: 'E2', kind: 'document', volumeId: 'frus1961-63v06', documentId: 'd1' })];
    const two = [...one, entry({ id: 'E3', kind: 'document', volumeId: 'frus1961-63v06', documentId: 'd2', sortOrder: 1 })];
    for (const [fields, offered] of [
      [{ entries: one }, false],
      [{ entries: two, takesHandAddedEntries: false, savedSearchId: 'S1' }, false],
      [{ entries: two }, true],
    ] as const) {
      server({ [`/api/v1/me/collections/${berlinId}`]: detail({ ...fields }) });
      renderAt(`/collections/${berlinId}`);
      await screen.findByRole('heading', { level: 1, name: 'Berlin' });
      // A smart collection may draw no row for a document entered by hand, and then offers it nowhere.
      const menu = screen.queryByRole('button', { name: 'Actions: d1' });
      if (menu) await userEvent.click(menu);
      expect(screen.queryByRole('menuitem', { name: 'Same Settings for Others…' }) !== null).toBe(offered);
      cleanup();
    }
  });

  it('lists under a setting the sections and documents that set their own, and clears the ones chosen (L44)', async () => {
    const footnotes = {
      setting: 'footnotes' as const,
      count: '2 set their own',
      rows: [
        { entryId: 'E1', name: 'Europe', value: 'Off' },
        { entryId: 'E2', name: '1. Telegram From the Embassy in the Soviet Union', value: 'On' },
      ],
    };
    // The rows that still set their own, as the server holds them.
    let rows = footnotes.rows;
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline, ownSettings: [footnotes] }),
      [`POST /api/v1/me/collections/${berlinId}/own-settings/clear`]: (_url: URL, init?: RequestInit) => {
        const { entryIds } = sent(init).body as { entryIds: string[] };
        rows = rows.filter((row) => !entryIds.includes(row.entryId));
        return detail({ entries: outline, ownSettings: rows.length > 0 ? [{ ...footnotes, count: '1 sets its own', rows }] : [] });
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    // Under Footnotes alone, which some rows set for themselves.
    const count = within(settings).getByRole('button', {
      name: '2 set their own: Footnotes',
      description: 'Lists the sections and documents that set Footnotes for themselves.',
    });
    expect(within(settings).getAllByRole('button', { name: /^\d+ sets? (its|their) own/ })).toHaveLength(1);
    expect(count.getAttribute('aria-expanded')).toBe('false');
    await userEvent.click(count);
    expect(count.getAttribute('aria-expanded')).toBe('true');
    const list = within(settings).getByRole('list', { name: 'Footnotes' });
    const europe = within(list).getByRole('button', { name: 'Europe Off' });
    expect(europe.getAttribute('aria-pressed')).toBe('false');
    const clear = within(settings).getByRole('button', {
      name: 'Clear',
      description: 'The chosen sections and documents follow the collection again.',
    });
    expect(clear.getAttribute('aria-disabled')).toBe('true');
    await userEvent.click(within(settings).getByRole('button', { name: 'Choose All' }));
    expect(within(settings).getByRole('button', { name: 'Choose None' })).toBeTruthy();
    await userEvent.click(within(settings).getByRole('button', { name: 'Choose None' }));
    await userEvent.click(europe);
    expect(europe.getAttribute('aria-pressed')).toBe('true');
    expect(clear.getAttribute('aria-disabled')).toBe('false');
    await userEvent.click(clear);
    await waitFor(() => expect(within(settings).getByRole('button', { name: '1 sets its own: Footnotes' })).toBeTruthy());
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/own-settings/clear'))?.[1]).body).toEqual({
      setting: 'footnotes',
      entryIds: ['E1'],
    });
    // The last row cleared, the count and its list go, and the keyboard goes to the setting.
    await userEvent.click(within(settings).getByRole('button', { name: '1. Telegram From the Embassy in the Soviet Union On' }));
    await userEvent.click(within(settings).getByRole('button', { name: 'Clear' }));
    await waitFor(() => expect(within(settings).queryByRole('button', { name: /^\d+ sets? (its|their) own/ })).toBeNull());
    expect(document.activeElement).toBe(within(settings).getByRole('switch', { name: 'Footnotes' }));
  });

  it('gives the keyboard to the control after a dimmed setting once its last row that sets its own is cleared', async () => {
    const highlights = {
      setting: 'highlights' as const,
      count: '1 sets its own',
      rows: [{ entryId: 'E2', name: '1. Telegram From the Embassy in the Soviet Union', value: 'On' }],
    };
    server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline, defaultBodyDepth: 'index', ownSettings: [highlights] }),
      [`POST /api/v1/me/collections/${berlinId}/own-settings/clear`]: detail({ entries: outline, defaultBodyDepth: 'index', ownSettings: [] }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    // Highlights in body is dimmed while the body prints no text, so the keyboard goes on to Headnotes.
    expect((within(settings).getByRole('switch', { name: 'Highlights in body' }) as HTMLInputElement).disabled).toBe(true);
    await userEvent.click(within(settings).getByRole('button', { name: '1 sets its own: Highlights in body' }));
    await userEvent.click(within(settings).getByRole('button', { name: '1. Telegram From the Embassy in the Soviet Union On' }));
    await userEvent.click(within(settings).getByRole('button', { name: 'Clear' }));
    await waitFor(() => expect(within(settings).queryByRole('button', { name: /^1 sets its own/ })).toBeNull());
    expect(document.activeElement).toBe(within(settings).getByRole('switch', { name: 'Headnotes' }));
  });

  it('names each setting’s count for its setting, after the words it shows, where two say the same (S37b)', async () => {
    const row = { entryId: 'E2', name: '1. Telegram From the Embassy in the Soviet Union', value: 'On' };
    const ownSettings = (['footnotes', 'headnotes'] as const).map((setting) => ({ setting, count: '1 sets its own', rows: [row] }));
    server({ [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline, ownSettings }) });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    const counts = within(settings).getAllByRole('button', { name: /^1 sets its own/ });
    expect(counts.map((count) => count.textContent)).toEqual(['1 sets its own', '1 sets its own']);
    expect(within(settings).getByRole('button', { name: '1 sets its own: Footnotes' })).toBe(counts[0]);
    expect(within(settings).getByRole('button', { name: '1 sets its own: Headnotes' })).toBe(counts[1]);
  });

  it('dims Highlights in body where the body depth prints no text, and sends See also, the opening and the citations', async () => {
    const held = {
      entries: outline,
      defaultBodyDepth: 'index',
      wording: [
        { label: 'contents', appWord: 'Contents' },
        { label: 'headnote', appWord: 'Headnote', ownWord: 'Summary note' },
      ],
    };
    // The body depth's change is answered only once the switch has been read.
    let answer = () => {};
    const answered = new Promise<void>((resolve) => {
      answer = resolve;
    });
    const stored: typeof held = { ...held };
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail(held),
      [`PATCH /api/v1/me/collections/${berlinId}`]: async (_url: URL, init?: RequestInit) => {
        const { wording, ...fields } = sent(init).body as Partial<CollectionDetail> & { wording?: Record<string, string> };
        if ('defaultBodyDepth' in fields) await answered;
        Object.assign(stored, fields, {
          wording: stored.wording.map((label) => (wording?.[label.label] ? { ...label, ownWord: wording[label.label] } : label)),
        });
        return detail(stored);
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    const highlights = within(settings).getByRole('switch', { name: 'Highlights in body' }) as HTMLInputElement;
    expect(highlights.disabled).toBe(true);
    // The depth shown sets the switch at once, as the app's picker's binding does, before the server answers.
    await userEvent.selectOptions(within(settings).getByRole('combobox', { name: 'Body depth' }), 'Full document');
    expect(highlights.disabled).toBe(false);
    await userEvent.selectOptions(within(settings).getByRole('combobox', { name: 'Body depth' }), 'Index / outline');
    expect(highlights.disabled).toBe(true);
    answer();
    await waitFor(() => expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH')).toHaveLength(2));
    await userEvent.click(within(settings).getByRole('switch', { name: 'See also' }));
    await userEvent.selectOptions(within(settings).getByRole('combobox', { name: 'Opening' }), 'The volume’s heading leads');
    await userEvent.selectOptions(within(settings).getByRole('combobox', { name: 'Citation style' }), 'Chicago');
    const wording = within(settings).getByRole('button', {
      name: 'Wording',
      description: 'Your own words for the labels an export prints. A word left empty prints the app’s default.',
    });
    expect(within(settings).queryByRole('textbox', { name: 'Contents, printed as' })).toBeNull();
    await userEvent.click(wording);
    expect(wording.getAttribute('aria-expanded')).toBe('true');
    const contents = within(settings).getByRole('textbox', { name: 'Contents, printed as' }) as HTMLInputElement;
    expect(contents.placeholder).toBe('Contents');
    expect((within(settings).getByRole('textbox', { name: 'Headnote, printed as' }) as HTMLInputElement).value).toBe('Summary note');
    await userEvent.type(contents, 'Documents printed');
    await userEvent.tab();
    await waitFor(() =>
      expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body)).toEqual([
        { defaultBodyDepth: 'full' },
        { defaultBodyDepth: 'index' },
        { defaultIncludeRelatedDocuments: true },
        { opening: 'volumeHeading' },
        { citationStyle: 'chicago' },
        { wording: { contents: 'Documents printed' } },
      ]),
    );
  });

  it('sends the page’s two choices, Between documents with the line under it for each, and Page numbers in Word (L48)', async () => {
    const stored: Partial<CollectionDetail> = {};
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail(),
      [`PATCH /api/v1/me/collections/${berlinId}`]: (_url: URL, init?: RequestInit) => {
        const fields = sent(init).body as { documentBreak?: CollectionDetail['documentBreak'] | null; pageNumbersInWord?: boolean };
        if ('documentBreak' in fields) stored.documentBreak = fields.documentBreak ?? undefined;
        if (fields.pageNumbersInWord !== undefined) stored.pageNumbersInWord = fields.pageNumbersInWord;
        return detail(stored);
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    const page = within(settings).getByRole('region', { name: 'Page' });
    const sentences = {
      formatDefault:
        'A PDF starts each document on a new page, a printed web page starts a new page after each document, and a Word file runs on.',
      newPage: 'Each document starts on a new page, in a PDF, a printed web page and a Word file.',
      runOn: 'Each document follows the one before it on the page, in a PDF, a printed web page and a Word file.',
    };
    const between = within(page).getByRole('combobox', { name: 'Between documents', description: sentences.formatDefault }) as HTMLSelectElement;
    expect([...between.options].map((option) => option.text)).toEqual(['Each format’s own', 'A new page for each', 'Run on']);
    await userEvent.selectOptions(between, 'Run on');
    await waitFor(() => expect(within(page).getByRole('combobox', { name: 'Between documents', description: sentences.runOn })).toBe(between));
    await userEvent.selectOptions(between, 'A new page for each');
    await waitFor(() => expect(within(page).getByRole('combobox', { name: 'Between documents', description: sentences.newPage })).toBe(between));
    await userEvent.selectOptions(between, 'Each format’s own');
    await waitFor(() =>
      expect(within(page).getByRole('combobox', { name: 'Between documents', description: sentences.formatDefault })).toBe(between),
    );
    const numbers = within(page).getByRole('switch', {
      name: 'Page numbers in Word',
      description: 'At the foot of each page of the Word file. A PDF numbers its pages whatever this says.',
    }) as HTMLInputElement;
    expect(numbers.checked).toBe(false);
    await userEvent.click(numbers);
    await waitFor(() => expect(numbers.checked).toBe(true));
    // The paper is not the collection's: the footer says where it is chosen and kept.
    expect(
      within(page).getByText(
        'Paper size, Letter or A4, is chosen when you export a PDF or a Word file, and kept in this browser for every collection.',
      ),
    ).toBeTruthy();
    await waitFor(() =>
      expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body)).toEqual([
        { documentBreak: 'runOn' },
        { documentBreak: 'newPage' },
        { documentBreak: null },
        { pageNumbersInWord: true },
      ]),
    );
  });

  it('shows a document’s inspector and writes an inclusion as it is changed', async () => {
    const inspector: EntryInspector = {
      entryId: 'E2',
      kind: 'document',
      documentId: 'd1',
      volumeId: 'frus1961-63v06',
      header: '1. Telegram From the Embassy in the Soviet Union',
      volumeTitle: 'Kennedy-Khrushchev Exchanges',
      derivedTitle: 'Foreign Relations of the United States, 1961–1963, Volume VI, Document 1',
      notes: [{ id: 'N1', preview: 'The first note', opening: 'The first note', included: true }],
      highlights: [
        { id: 'H1', colorTag: 'yellow', text: 'Allow me', opening: 'Allow me', included: true, leftOut: false },
        { id: 'H2', colorTag: 'pink', included: false, leftOut: false },
      ],
      tags: ['Berlin'],
      follows: {
        bodyDepth: 'Follow the section: Index / outline',
        summaryPrompt: 'Follow the collection: None',
        footnotes: 'Follow the collection: On',
        sourceNote: 'Follow the collection: Off',
        seeAlso: 'Follow the collection: Off',
        notes: 'Follow the collection: On',
        highlights: 'Follow the section: Off',
        headnotes: 'Follow the collection: Off',
      },
      followsHeadnote: false,
      excerpts: [],
    };
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline }),
      [`/api/v1/me/collections/${berlinId}/entries/E2/inspector`]: inspector,
      [`PATCH /api/v1/me/collections/${berlinId}/entries/E2`]: detail({ entries: outline }),
      [`POST /api/v1/me/collections/${berlinId}/excerpts`]: { collection: detail({ entries: outline }), entryIds: ['E7'] },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    expect(await within(sheet).findByText('Kennedy-Khrushchev Exchanges')).toBeTruthy();
    expect((within(sheet).getByRole('textbox', { name: 'Title override' }) as HTMLInputElement).placeholder).toBe(inspector.derivedTitle);
    expect(within(sheet).getByText('2 highlights')).toBeTruthy();
    // Each choice is named by the kit's setting, its first item what it follows (L44): Body depth set on the entry, and
    // Highlights in body following the section.
    expect((within(sheet).getByRole('combobox', { name: 'Body depth' }) as HTMLSelectElement).value).toBe('index');
    const highlights = within(sheet).getByRole('combobox', { name: 'Highlights in body' }) as HTMLSelectElement;
    expect(highlights.value).toBe('');
    expect(highlights.selectedOptions[0]?.textContent).toBe('Follow the section: Off');
    expect([...highlights.options].map((option) => option.textContent)).toEqual(['Follow the section: Off', 'On', 'Off']);
    expect(within(sheet).getByRole('combobox', { name: 'Archival source note' })).toBeTruthy();
    expect(within(sheet).getByRole('combobox', { name: 'See also' })).toBeTruthy();
    expect(
      within(sheet).getByText(
        '“Follow” uses the setting of the section this document is in, or the collection’s if no section sets one. Any other choice applies to this document only, and later changes to the section or collection won’t change it.',
      ),
    ).toBeTruthy();
    // No title, no date line (L43): it is offered once the document has a title.
    expect(within(sheet).queryByRole('textbox', { name: 'Date line' })).toBeNull();
    // Each checkbox named by its note's or passage's opening words, or a highlight with none by its colour (#2006).
    expect(within(sheet).getByRole('checkbox', { name: 'Include the passage “Allow me”' })).toBeTruthy();
    expect(within(sheet).getByRole('checkbox', { name: 'Include the Pink highlight' })).toBeTruthy();
    await userEvent.click(within(sheet).getByRole('checkbox', { name: 'Include the note “The first note”' }));
    await waitFor(() => expect(fetch.mock.calls.some(([, init]) => init?.method === 'PATCH')).toBe(true));
    expect(sent(fetch.mock.calls.find(([, init]) => init?.method === 'PATCH')?.[1]).body).toEqual({ note: { id: 'N1', included: false } });
    await userEvent.click(within(sheet).getByRole('button', { name: 'Insert as Excerpt: Allow me' }));
    expect((await within(sheet).findByText('Inserted')).getAttribute('aria-label')).toBe('Inserted: Allow me');
    expect(sent(fetch.mock.calls.find(([url]) => String(url).endsWith('/excerpts'))?.[1]).body).toEqual({ highlightIds: ['H1'] });
    await userEvent.click(within(sheet).getByRole('button', { name: 'Done' }));
    await waitFor(() => expect(document.activeElement?.getAttribute('aria-label')).toBe('Configure: 1. Telegram From the Embassy in the Soviet Union'));
  });

  it('shows a document’s passages at Selected passages as the app’s inspector does, and its row’s chip once it is read (L46, #2192)', async () => {
    const offered = { chip: '2 passages', sentence: '2 passages print, under the document’s heading and dateline.' };
    const read = { chip: '1 passage left out', sentence: '1 passage is left out: its words are not found in the document’s text as it now reads.' };
    const inspector: EntryInspector = {
      entryId: 'E2',
      kind: 'document',
      documentId: 'd1',
      volumeId: 'frus1961-63v06',
      header: '1. Telegram From the Embassy in the Soviet Union',
      volumeTitle: 'Kennedy-Khrushchev Exchanges',
      notes: [],
      highlights: [
        { id: 'H1', colorTag: 'yellow', text: 'Allow me', opening: 'Allow me', included: true, leftOut: false },
        { id: 'H2', colorTag: 'pink', text: 'to congratulate you', opening: 'to congratulate you', included: true, leftOut: true },
      ],
      tags: [],
      follows: {
        bodyDepth: 'Follow the section: Full document',
        summaryPrompt: 'Follow the collection: None',
        footnotes: 'Follow the collection: On',
        sourceNote: 'Follow the collection: Off',
        seeAlso: 'Follow the collection: Off',
        notes: 'Follow the collection: On',
        highlights: 'Follow the collection: Off',
        headnotes: 'Follow the collection: Off',
      },
      followsHeadnote: false,
      excerpts: [],
      passages: {
        fromFile: [{ text: 'The passage the file brought', colorTag: 'green', leftOut: false }],
        fromFilePrints: false,
        sentence: read.sentence,
        notFound: true,
      },
    };
    const atPassages = { ...outline[1]!, bodyDepthOverride: 'selectedPassages', selectedHighlightIds: ['H1', 'H2'], passages: offered };
    let answer = () => {};
    const answered = new Promise<void>((resolve) => {
      answer = resolve;
    });
    server({
      [`/api/v1/me/collections/${berlinId}`]: detail({
        entries: [outline[0]!, atPassages, ...outline.slice(2)],
        bodyDepths: ['full', 'index', 'selectedPassages'],
      }),
      [`/api/v1/me/collections/${berlinId}/passages`]: async () => {
        await answered;
        return { entries: [{ entryId: 'E2', passages: read }] };
      },
      [`/api/v1/me/collections/${berlinId}/entries/E2/inspector`]: inspector,
    });
    renderAt(`/collections/${berlinId}`);
    await screen.findByRole('list', { name: 'Contents' });
    const chips = () => [...contentRows()[1]!.querySelectorAll('.chip')].map((chip) => chip.textContent);
    // What the entry offers until its document is read, then what it prints, read as the sentence its settings print.
    expect(chips()).toEqual(['Passages', `2 passages${offered.sentence}`, '2 notes']);
    answer();
    await waitFor(() => expect(chips()).toEqual(['Passages', `1 passage left out${read.sentence}`, '2 notes']));
    expect([...contentRows()[1]!.querySelectorAll('.chip span[aria-hidden="true"]')].map((chip) => chip.textContent)).toEqual(['1 passage left out']);
    await userEvent.click(screen.getByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    expect(
      await within(sheet).findByText(
        'At Selected passages, the selected passages are this document’s text, and the rest of it is left out. Unselecting every one prints the passages from the collection file instead. Highlights in body says whether the passages print in their colors.',
      ),
    ).toBeTruthy();
    expect(within(sheet).queryByText(/turns highlights off for it/)).toBeNull();
    // Left out on the passage the export leaves out, which its checkbox is read with (#2090).
    expect(within(sheet).getByRole('checkbox', { name: 'Include the passage “to congratulate you”', description: 'Left out' })).toBeTruthy();
    expect(within(sheet).getByRole('checkbox', { name: 'Include the passage “Allow me”', description: '' })).toBeTruthy();
    expect(within(sheet).getAllByText('Left out')).toHaveLength(1);
    // The passages the collection file brought, kept while a passage of the reader's is selected.
    expect(within(sheet).getByText('From the collection file')).toBeTruthy();
    expect(within(sheet).getByText('The passage the file brought')).toBeTruthy();
    expect(within(sheet).getByText('These passages came with the collection file. They are kept, and print again if no passage of yours is selected.')).toBeTruthy();
    expect(within(sheet).getByText(read.sentence).className).toBe('note warning');
    expect(
      [...(within(sheet).getByRole('combobox', { name: 'Body depth' }) as HTMLSelectElement).options].map((option) => option.textContent),
    ).toEqual(['Follow the section: Full document', 'Full document', 'Summary only', 'Index / outline', 'Selected passages']);
  });

  it('keeps each row’s read while the passages are read again, as the app’s chip keeps its own, so a change to one row leaves the others as they are (L46)', async () => {
    const two = { chip: '2 passages', sentence: '2 passages print, under the document’s heading and dateline.' };
    const one = { chip: '1 passage', sentence: '1 passage prints, under the document’s heading and dateline.' };
    const leftOut = { chip: '1 passage left out', sentence: '1 passage is left out: its words are not found in the document’s text as it now reads.' };
    const noneFound = {
      chip: 'No passage found',
      sentence: 'None of this document’s passages is found in its text as it now reads, so it prints its heading only.',
    };
    const telegram = { ...outline[1]!, bodyDepthOverride: 'selectedPassages', selectedHighlightIds: ['H1', 'H2'], passages: two };
    const message = entry({
      id: 'E6',
      kind: 'document',
      volumeId: 'frus1961-63v06',
      documentId: 'd2',
      header: '2. Message From Chairman Khrushchev to President-elect Kennedy',
      volumeTitle: 'Kennedy-Khrushchev Exchanges',
      dateISO: '1960-11-09',
      bodyDepthOverride: 'selectedPassages',
      passages: one,
    });
    const inspector: EntryInspector = {
      entryId: 'E2',
      kind: 'document',
      documentId: 'd1',
      volumeId: 'frus1961-63v06',
      header: '1. Telegram From the Embassy in the Soviet Union',
      volumeTitle: 'Kennedy-Khrushchev Exchanges',
      notes: [],
      highlights: [
        { id: 'H1', colorTag: 'yellow', text: 'Allow me', opening: 'Allow me', included: true, leftOut: false },
        { id: 'H2', colorTag: 'pink', text: 'to congratulate you', opening: 'to congratulate you', included: true, leftOut: true },
      ],
      tags: [],
      follows: {
        bodyDepth: 'Follow the section: Full document',
        summaryPrompt: 'Follow the collection: None',
        footnotes: 'Follow the collection: On',
        sourceNote: 'Follow the collection: Off',
        seeAlso: 'Follow the collection: Off',
        notes: 'Follow the collection: On',
        highlights: 'Follow the collection: Off',
        headnotes: 'Follow the collection: Off',
      },
      followsHeadnote: false,
      excerpts: [],
      passages: { fromFile: [], fromFilePrints: false, sentence: leftOut.sentence, notFound: true },
    };
    const held = { entries: [outline[0]!, telegram, ...outline.slice(2), message], bodyDepths: ['full', 'index', 'selectedPassages'] };
    let reads = 0;
    let answer = () => {};
    const answered = new Promise<void>((resolve) => {
      answer = resolve;
    });
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail(held),
      [`/api/v1/me/collections/${berlinId}/passages`]: async () => {
        reads += 1;
        if (reads === 1) return { entries: [{ entryId: 'E2', passages: leftOut }, { entryId: 'E6', passages: noneFound }] };
        await answered;
        return { entries: [{ entryId: 'E2', passages: one }, { entryId: 'E6', passages: noneFound }] };
      },
      [`/api/v1/me/collections/${berlinId}/entries/E2/inspector`]: inspector,
      [`PATCH /api/v1/me/collections/${berlinId}/entries/E2`]: detail({
        ...held,
        entries: [outline[0]!, { ...telegram, selectedHighlightIds: ['H1'], passages: one }, ...outline.slice(2), message],
      }),
    });
    renderAt(`/collections/${berlinId}`);
    await screen.findByRole('list', { name: 'Contents' });
    const chip = (row: number) => contentRows()[row]!.querySelector('.chip span[aria-hidden="true"]')?.textContent;
    await waitFor(() => expect([chip(1), chip(5)]).toEqual(['1 passage left out', 'No passage found']));
    await userEvent.click(screen.getByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    await userEvent.click(await within(sheet).findByRole('checkbox', { name: 'Include the passage “to congratulate you”' }));
    // The document keeps no collection file's passages, so with none of the reader's selected its heading prints alone.
    expect(within(sheet).getByText(/Unselecting every one prints the document’s heading only\./)).toBeTruthy();
    await waitFor(() => expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body)).toEqual([
      { highlight: { id: 'H2', included: false } },
    ]));
    // The telegram's choice changed, so the passages are read again; until they are, each chip keeps its read, the
    // message's, which nothing changed, and the telegram's own, as the app's keeps its until its task reads again.
    await waitFor(() => expect(reads).toBe(2));
    expect([chip(1), chip(5)]).toEqual(['1 passage left out', 'No passage found']);
    answer();
    await waitFor(() => expect([chip(1), chip(5)]).toEqual(['1 passage', 'No passage found']));
    expect(reads).toBe(2);
  });

  it('offers Selected passages as the collection’s depth, where Highlights in body is not dimmed, since it prints text (L46)', async () => {
    const stored = detail({ entries: outline, bodyDepths: ['full', 'index', 'selectedPassages'] });
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: stored,
      [`PATCH /api/v1/me/collections/${berlinId}`]: (_url: URL, init?: RequestInit) => detail({ ...stored, ...(sent(init).body as Partial<CollectionDetail>) }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    const depth = within(settings).getByRole('combobox', { name: 'Body depth' }) as HTMLSelectElement;
    expect([...depth.options].map((option) => option.textContent)).toEqual(['Full document', 'Summary only', 'Index / outline', 'Selected passages']);
    await userEvent.selectOptions(depth, 'Selected passages');
    expect((within(settings).getByRole('switch', { name: 'Highlights in body' }) as HTMLInputElement).disabled).toBe(false);
    await waitFor(() =>
      expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body)).toEqual([
        { defaultBodyDepth: 'selectedPassages' },
      ]),
    );
  });

  it('shows the Summary prompt where only a section prints summaries, and a prompt this server lacks as not found (S38a)', async () => {
    const gone = 'B0000000-0000-4000-8000-00000000000B';
    const briefing = { id: 'B0000000-0000-4000-8000-00000000000C', name: 'Briefing' };
    const shown = async (fields: Partial<CollectionDetail>) => {
      server({ [`/api/v1/me/collections/${berlinId}`]: detail({ summariesAvailable: true, bodyDepths: ['full', 'summaryOnly', 'index'], prompts: [briefing], ...fields }) });
      renderAt(`/collections/${berlinId}`);
      await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
      const settings = screen.getByRole('dialog', { name: 'Collection settings' });
      await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
      return within(settings).queryByRole<HTMLSelectElement>('combobox', { name: 'Summary prompt' });
    };
    const options = (menu: HTMLSelectElement | null) => [...(menu?.options ?? [])].map((option) => option.textContent);

    // Nothing in the collection prints a summary.
    expect(await shown({ entries: outline })).toBeNull();
    cleanup();
    // One section's documents print theirs, and follow the collection's prompt.
    const summaries = outline.map((each) => (each.id === 'E1' ? { ...each, bodyDepthOverride: 'summaryOnly' } : each));
    let menu = await shown({ entries: summaries });
    expect(options(menu)).toEqual(['Select…', 'Briefing']);
    expect(menu?.selectedOptions[0]?.textContent).toBe('Select…');
    cleanup();
    // The prompt chosen is one this server has.
    menu = await shown({ entries: summaries, summaryPromptId: briefing.id });
    expect(options(menu)).toEqual(['Select…', 'Briefing']);
    expect(menu?.selectedOptions[0]?.textContent).toBe('Briefing');
    cleanup();
    // It is one this server lacks: the menu says so, where it said none was chosen.
    menu = await shown({ entries: summaries, summaryPromptId: gone });
    expect(options(menu)).toEqual(['Select…', 'Briefing', 'Prompt not found']);
    expect(menu?.selectedOptions[0]?.textContent).toBe('Prompt not found');
  });

  it('sets a section’s defaults in its sheet, its headnote default among them, each following the collection until set (L43, L44)', async () => {
    const inspector: EntryInspector = {
      entryId: 'E1',
      kind: 'heading',
      sectionTitle: 'Europe',
      documentId: '',
      volumeId: '',
      notes: [],
      highlights: [],
      tags: [],
      follows: {
        bodyDepth: 'Follow the collection: Full document',
        summaryPrompt: 'Follow the collection: None',
        footnotes: 'Follow the collection: On',
        sourceNote: 'Follow the collection: Off',
        seeAlso: 'Follow the collection: Off',
        notes: 'Follow the collection: On',
        highlights: 'Follow the collection: Off',
        headnotes: 'Follow the collection: Off',
      },
      excerpts: [],
    };
    // Its own summary prompt is one this server lacks (S38a).
    const gone = 'B0000000-0000-4000-8000-00000000000B';
    const heading = { ...outline[0]!, bodyDepthFollows: 'Follow the collection: Full document', summaryPromptIdOverride: gone };
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: [heading, ...outline.slice(1)], prompts: [{ id: 'B0000000-0000-4000-8000-00000000000C', name: 'Briefing' }] }),
      [`/api/v1/me/collections/${berlinId}/entries/E1/inspector`]: inspector,
      [`PATCH /api/v1/me/collections/${berlinId}/entries/E1`]: detail({ entries: [{ ...heading, headnoteDefault: true }, ...outline.slice(1)] }),
    });
    renderAt(`/collections/${berlinId}`);
    // The row's body depth, named by the kit's setting, its first choice what it follows.
    const depth = (await screen.findByRole('combobox', { name: 'Body depth' })) as HTMLSelectElement;
    expect(depth.selectedOptions[0]?.textContent).toBe('Follow the collection: Full document');
    await userEvent.click(screen.getByRole('button', { name: 'Section defaults' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    const defaults = await within(sheet).findByRole('region', { name: 'Section Defaults' });
    // The section's seven, its body depth staying on its row.
    expect(within(defaults).getAllByRole('combobox').map((control) => (control as HTMLSelectElement).labels[0]?.textContent)).toEqual([
      'Highlights in body',
      'Research notes',
      'Archival source note',
      'Footnotes',
      'Summary prompt',
      'See also',
      'Headnotes',
    ]);
    const prompt = within(defaults).getByRole('combobox', { name: 'Summary prompt' }) as HTMLSelectElement;
    expect([...prompt.options].map((option) => option.textContent)).toEqual(['Follow the collection: None', 'Briefing', 'Prompt not found']);
    expect(prompt.selectedOptions[0]?.textContent).toBe('Prompt not found');
    const headnotes = within(defaults).getByRole('combobox', { name: 'Headnotes' }) as HTMLSelectElement;
    expect(headnotes.selectedOptions[0]?.textContent).toBe('Follow the collection: Off');
    expect(within(defaults).getByText('Documents in this section adopt these settings as their defaults. You can override them for each document.')).toBeTruthy();
    await userEvent.selectOptions(headnotes, 'On');
    await waitFor(() => expect(fetch.mock.calls.some(([, init]) => init?.method === 'PATCH')).toBe(true));
    expect(sent(fetch.mock.calls.find(([, init]) => init?.method === 'PATCH')?.[1]).body).toEqual({ headnoteDefault: true });
  });

  it('offers a document’s date line once it has a title, and says where one without a title does not print (L43)', async () => {
    const inspector: EntryInspector = {
      entryId: 'E2',
      kind: 'document',
      documentId: 'd1',
      volumeId: 'frus1961-63v06',
      volumeTitle: 'Kennedy-Khrushchev Exchanges',
      derivedTitle: 'Foreign Relations of the United States, 1961–1963, Volume VI, Document 1',
      notes: [],
      highlights: [],
      tags: [],
      follows: {
        bodyDepth: 'Follow the section: Index / outline',
        summaryPrompt: 'Follow the collection: None',
        footnotes: 'Follow the collection: On',
        sourceNote: 'Follow the collection: Off',
        seeAlso: 'Follow the collection: Off',
        notes: 'Follow the collection: On',
        highlights: 'Follow the collection: Off',
        headnotes: 'Follow the collection: Off',
      },
      followsHeadnote: false,
      excerpts: [],
    };
    const titled = { ...outline[1]!, titleOverride: 'The first letter' };
    const fetch = server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: [outline[0]!, titled, ...outline.slice(2)] }),
      [`/api/v1/me/collections/${berlinId}/entries/E2/inspector`]: inspector,
      [`PATCH /api/v1/me/collections/${berlinId}/entries/E2`]: detail({
        entries: [outline[0]!, { ...titled, dateLine: 'Moscow, 9 November 1960' }, ...outline.slice(2)],
      }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: The first letter' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    const dateLine = (await within(sheet).findByRole('textbox', { name: 'Date line' })) as HTMLInputElement;
    expect(dateLine.placeholder).toBe('Date line, such as Moscow, 22 February 1946');
    expect(within(sheet).getByText('Prints under your title, above the words As published: and the volume’s own heading and dateline.')).toBeTruthy();
    await userEvent.type(dateLine, 'Moscow, 9 November 1960');
    await userEvent.tab();
    await waitFor(() =>
      expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body)).toEqual([
        { dateLine: 'Moscow, 9 November 1960' },
      ]),
    );
    cleanup();

    // A date line kept where the title has since been cleared stays, with the line that says it does not print.
    server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: [outline[0]!, { ...outline[1]!, dateLine: 'Moscow' }, ...outline.slice(2)] }),
      [`/api/v1/me/collections/${berlinId}/entries/E2/inspector`]: inspector,
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const cleared = screen.getByRole('dialog', { name: 'Berlin' });
    expect(((await within(cleared).findByRole('textbox', { name: 'Date line' })) as HTMLInputElement).value).toBe('Moscow');
    expect(
      within(cleared).getByText(
        'Not printed: a date line that you set prints only under a title of yours. Give the document a title to print it.',
      ),
    ).toBeTruthy();
    cleanup();

    // A title offers the date line as it is typed, before its save is sent, so the keyboard's next stop is the date line,
    // as the app's field, bound to the model, is there as the title is typed.
    server({
      [`/api/v1/me/collections/${berlinId}`]: detail({ entries: outline }),
      [`/api/v1/me/collections/${berlinId}/entries/E2/inspector`]: inspector,
      [`PATCH /api/v1/me/collections/${berlinId}/entries/E2`]: detail({ entries: [outline[0]!, titled, ...outline.slice(2)] }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const untitled = screen.getByRole('dialog', { name: 'Berlin' });
    const title = await within(untitled).findByRole('textbox', { name: 'Title override' });
    expect(within(untitled).queryByRole('textbox', { name: 'Date line' })).toBeNull();
    await userEvent.type(title, 'The first letter');
    await userEvent.tab();
    expect(document.activeElement).toBe(within(untitled).getByRole('textbox', { name: 'Date line' }));
  });

  it('says a smart collection is one, and takes nothing by hand but its apparatus', async () => {
    server({
      [`/api/v1/me/collections/${berlinId}`]: detail({
        savedSearchId: 'S',
        takesHandAddedEntries: false,
        entries: [{ ...outline[1]!, leftOut: true }, outline[4]!],
      }),
    });
    renderAt(`/collections/${berlinId}`);
    expect(await screen.findByText('Smart collection. Its documents come from its saved search.')).toBeTruthy();
    expect(contentRows()).toHaveLength(1);
    expect(screen.queryByRole('button', { name: 'Add Documents…' })).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: /Add documents, a section heading/ }));
    const menu = screen.getByRole('menu');
    expect(within(menu).getByRole('menuitem', { name: 'Add Section Heading' }).getAttribute('aria-disabled')).toBe('true');
    expect(within(menu).getByRole('menuitem', { name: 'Chronology' }).getAttribute('aria-disabled')).toBeNull();
  });
});
