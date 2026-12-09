// How the collection editor carries a change through (S18d's review): focus back to what opened a
// sheet, and kept on a row Move Down moves; a second Move Down worked out from where the first left
// the row; a switch shown as it was turned, before the server answers, and a second press read from
// it; a refused title kept and sent again; the picker's add made once however fast it is pressed, and
// an add or a New Collection answered after its Cancel leaving a picker or sheet opened since alone; a
// collection opened by its id in lower case; a note block the formatting editor cannot show edited
// plain; and a note block's delete asked of the text typed, before the server has it (#1941).
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { useRef, useState } from 'react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { CollectionDetail, CollectionEntry } from '../api/collections';
import type { NoteRun } from '../api/types';
import { renderWithClient, sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { CollectionPicker, heldPause } from './CollectionPicker';

// The formatting editor stands in here, as in the note editor's tests: it shows its text, and reports
// the text unreadable when asked to.
const fake = vi.hoisted(() => ({ unreadable: false }));
vi.mock('../editor/RichTextEditor', async () => {
  const React = await import('react');
  function FakeEditor(props: { runs: NoteRun[] | null; text: string; label: string; onUnreadable: () => void }) {
    const { onUnreadable } = props;
    React.useEffect(() => {
      if (fake.unreadable) onUnreadable();
    }, [onUnreadable]);
    return React.createElement('p', { 'aria-label': props.label }, props.text);
  }
  return { default: FakeEditor };
});

beforeEach(() => {
  fake.unreadable = false;
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader'], userData: true, csrfToken: 't' };
const berlinId = 'C0110000-0000-4000-8000-000000000001';
const path = `/api/v1/me/collections/${berlinId}`;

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

const documentEntry = (id: string, documentId: string) => entry({ id, kind: 'document', volumeId: 'frus1961-63v06', documentId });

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
    documentsSummary: 'Like Full text as printed · 2 differ',
    opening: 'citation',
    defaultIncludeRelatedDocuments: false,
    citationStyle: 'historyAtState',
    wording: [],
    presets: [],
    prompts: [],
    documentCount: 0,
    volumesNotHeld: [],
    entries: [],
    ...fields,
  };
}

const server = (answers: Record<string, unknown>) =>
  stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/me/projects': { items: [] }, '/api/v1/me/preferences': {}, ...answers });

/** An answer the test gives when it says, in the order the requests came. */
function held() {
  const waiting: ((value: unknown) => void)[] = [];
  return { answer: () => new Promise((resolve) => waiting.push(resolve)), waiting };
}

describe('the collection editor', () => {
  it('sends focus back to what opened a sheet when the sheet closes', async () => {
    server({ [path]: detail({ entries: [documentEntry('E1', 'd1')] }) });
    renderAt(`/collections/${berlinId}`);
    const settings = await screen.findByRole('button', { name: 'Collection settings' });
    await userEvent.click(settings);
    await userEvent.click(within(screen.getByRole('dialog', { name: 'Collection settings' })).getByRole('button', { name: 'Done' }));
    await waitFor(() => expect(document.activeElement).toBe(settings));
    const add = screen.getByRole('button', { name: 'Add Documents…' });
    await userEvent.click(add);
    await userEvent.click(within(screen.getByRole('dialog', { name: 'Add Documents' })).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(document.activeElement).toBe(add));
  });

  it('keeps focus on a row Move Down moves, and works a second Move Down out from where the first left it', async () => {
    const moves = held();
    const fetch = server({ [path]: detail({ entries: [documentEntry('E1', 'd1'), documentEntry('E2', 'd2'), documentEntry('E3', 'd3')] }), [`POST ${path}/move`]: moves.answer });
    renderAt(`/collections/${berlinId}`);
    const actions = await screen.findByRole('button', { name: 'Actions: d1' });
    for (let press = 0; press < 2; press++) {
      await userEvent.click(actions);
      await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Move Down' }));
    }
    await waitFor(() => expect(moves.waiting).toHaveLength(1));
    moves.waiting[0]!(detail({ entries: [documentEntry('E2', 'd2'), documentEntry('E1', 'd1'), documentEntry('E3', 'd3')] }));
    await waitFor(() => expect(moves.waiting).toHaveLength(2));
    moves.waiting[1]!(detail({ entries: [documentEntry('E2', 'd2'), documentEntry('E3', 'd3'), documentEntry('E1', 'd1')] }));
    const bodies = () => fetch.mock.calls.filter(([url]) => String(url).endsWith('/move')).map(([, init]) => sent(init).body);
    await waitFor(() => expect(bodies()).toEqual([{ entryId: 'E1', before: 'E3' }, { entryId: 'E1', before: null }]));
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Actions: d1' })));
  });

  it('shows a switch as it was turned before the server answers, and a second press turns it back', async () => {
    const patches = held();
    const fetch = server({ [path]: detail(), [`PATCH ${path}`]: patches.answer });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const colophon = within(screen.getByRole('dialog', { name: 'Collection settings' })).getByRole('switch', { name: 'Include colophon' }) as HTMLInputElement;
    await userEvent.click(colophon);
    expect(colophon.checked).toBe(true);
    await userEvent.click(colophon);
    expect(colophon.checked).toBe(false);
    // The first answer comes while the second press waits its turn: the second press still shows.
    await waitFor(() => expect(patches.waiting).toHaveLength(1));
    patches.waiting[0]!(detail({ includeColophon: true }));
    await waitFor(() => expect(patches.waiting).toHaveLength(2));
    expect(colophon.checked).toBe(false);
    patches.waiting[1]!(detail({ includeColophon: false }));
    const bodies = fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body);
    expect(bodies).toEqual([{ includeColophon: true }, { includeColophon: false }]);
    await waitFor(() => expect(colophon.checked).toBe(false));
  });

  it('keeps a title the server refused, and sends it again when the field is left', async () => {
    const heading = entry({ id: 'E1', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 1 });
    let refused = false;
    const fetch = server({
      [path]: detail({ entries: [heading] }),
      [`PATCH ${path}/entries/E1`]: (_url: URL, init?: RequestInit) => {
        if (!refused) {
          refused = true;
          return new ProblemAnswer(503, 'STORE_BUSY', 'The store is busy.');
        }
        return detail({ entries: [{ ...heading, text: sent(init).body.text }] });
      },
    });
    renderAt(`/collections/${berlinId}`);
    const title = (await screen.findByRole('textbox', { name: 'Section heading' })) as HTMLInputElement;
    await userEvent.type(title, ' 1961');
    expect(await screen.findByRole('alert', {}, { timeout: 2000 })).toBeTruthy();
    await userEvent.tab();
    const patches = () => fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body);
    await waitFor(() => expect(patches()).toEqual([{ text: 'Europe 1961' }, { text: 'Europe 1961' }]));
    expect(title.value).toBe('Europe 1961');
  });

  it('follows a collection opened by its id in lower case', async () => {
    const heading = entry({ id: 'E9', kind: 'heading', text: '', depth: 1, sectionEnd: 1 });
    server({ [`/api/v1/me/collections/${berlinId.toLowerCase()}`]: detail(), [`POST ${path}/blocks`]: { collection: detail({ entries: [heading] }), entryIds: ['E9'] } });
    renderAt(`/collections/${berlinId.toLowerCase()}`);
    await userEvent.click(await screen.findByRole('button', { name: /Add documents, a section heading/ }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Add Section Heading' }));
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('textbox', { name: 'Section heading' })));
  });

  it('opens a note block the formatting editor cannot show as plain text, and saves its text plain', async () => {
    fake.unreadable = true;
    const prose = entry({ id: 'E3', kind: 'prose', text: 'Read these together.' });
    const fetch = server({
      [path]: detail({ entries: [prose] }),
      [`PATCH ${path}/entries/E3`]: (_url: URL, init?: RequestInit) => detail({ entries: [{ ...prose, text: sent(init).body.text }] }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Edit: Note block' }));
    const plain = (await screen.findByRole('textbox', { name: 'Note block' })) as HTMLTextAreaElement;
    expect(screen.getByText(/could not be shown with its formatting, so it is open as plain text/)).toBeTruthy();
    await waitFor(() => expect(document.activeElement).toBe(plain));
    await userEvent.type(plain, ' Then the reply.');
    await userEvent.click(screen.getByRole('button', { name: 'Done' }));
    await waitFor(() =>
      expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body).at(-1)).toEqual({
        text: 'Read these together. Then the reply.',
        runs: null,
      }),
    );
  });

  it('asks before a note block goes with text the server has not yet answered for, reading it as typed (FRUS-Explorer#1941)', async () => {
    fake.unreadable = true;
    const prose = entry({ id: 'E3', kind: 'prose', text: '' });
    const patches = held();
    const fetch = server({
      [path]: detail({ entries: [prose] }),
      [`PATCH ${path}/entries/E3`]: patches.answer,
      [`DELETE ${path}/entries/E3`]: detail(),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Edit: Note block' }));
    const plain = (await screen.findByRole('textbox', { name: 'Note block' })) as HTMLTextAreaElement;
    await waitFor(() => expect(document.activeElement).toBe(plain));
    await userEvent.type(plain, 'Typed');
    // The delete sends what is typed first, and asks once the collection's changes are answered, of the text as typed,
    // though the answer, as the server read the block before, says it holds nothing.
    await userEvent.click(screen.getByRole('button', { name: 'Actions: Note block' }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Delete note block' }));
    await waitFor(() => expect(patches.waiting).toHaveLength(1));
    expect(sent(fetch.mock.calls.find(([, init]) => init?.method === 'PATCH')?.[1]).body).toEqual({ text: 'Typed', runs: null });
    expect(screen.queryByRole('alertdialog')).toBeNull();
    patches.waiting[0]!(detail({ entries: [prose] }));
    const question = await screen.findByRole('alertdialog', { name: 'Delete Note Block?' });
    await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));
    expect(fetch.mock.calls.some(([, init]) => init?.method === 'DELETE')).toBe(false);
  });

  it('asks one question at a time, the first chosen, of two deletes waiting on the same answers', async () => {
    const heading = entry({ id: 'E1', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 2, holds: 'sectionDefaults', bodyDepthOverride: 'index' });
    const prose = entry({ id: 'E2', kind: 'prose', depth: 1, text: 'Read these together.', holds: 'noteBlockText' });
    const changes = held();
    const fetch = server({
      [path]: detail({ entries: [heading, prose] }),
      [`PATCH ${path}/entries/E1`]: changes.answer,
      [`DELETE ${path}/entries/E1`]: detail({ entries: [prose] }),
      [`DELETE ${path}/entries/E2`]: detail({ entries: [heading] }),
    });
    renderAt(`/collections/${berlinId}`);
    // A change on its way, which both deletes wait for.
    await userEvent.selectOptions(await screen.findByRole('combobox', { name: 'Section body' }), 'full');
    await waitFor(() => expect(changes.waiting).toHaveLength(1));
    await userEvent.click(screen.getByRole('button', { name: 'Actions: Note block' }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Delete note block' }));
    await userEvent.click(screen.getByRole('button', { name: 'Actions: Europe' }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Delete Heading Only' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    changes.waiting[0]!(detail({ entries: [{ ...heading, bodyDepthOverride: 'full' }, prose] }));
    const question = await screen.findByRole('alertdialog', { name: 'Delete Note Block?' });
    expect(screen.getAllByRole('alertdialog')).toHaveLength(1);
    // Its answer is the note block's: the heading, chosen second, stays, to be chosen again.
    await userEvent.click(within(question).getByRole('button', { name: 'Delete Note Block' }));
    await waitFor(() => expect(fetch.mock.calls.filter(([, init]) => init?.method === 'DELETE').map(([url]) => String(url))).toEqual([`${path}/entries/E2`]));
    expect(screen.queryByRole('alertdialog')).toBeNull();
  });
});

describe('the Add to Collection picker', () => {
  it('adds the document once, however fast its row is pressed', async () => {
    const adds = held();
    const fetch = server({
      '/api/v1/me/collections': { total: 1, items: [{ id: berlinId, name: 'Berlin', listName: 'Berlin', documentCount: 0, isSmart: false, projectIds: [] }] },
      [`POST ${path}/document`]: adds.answer,
    });
    renderWithClient(<CollectionPicker document={{ volumeId: 'frus1961-63v06', documentId: 'd1' }} onClose={() => {}} />);
    const row = await screen.findByRole('button', { name: /^Berlin/ });
    await userEvent.dblClick(row);
    await userEvent.click(row);
    adds.waiting[0]?.({ added: true, collection: { id: berlinId, name: 'Berlin', listName: 'Berlin', documentCount: 1, isSmart: false, projectIds: [] } });
    expect(await screen.findByText('Added')).toBeTruthy();
    expect(screen.getByRole('alert').textContent).toBe('Added to “Berlin”');
    expect(fetch.mock.calls.filter(([url]) => String(url).endsWith('/document'))).toHaveLength(1);
  });

  it('marks a collection that held the document already Already here, and says so at once (FRUS-Explorer#1941)', async () => {
    const berlin = { id: berlinId, name: 'Berlin', listName: 'Berlin', documentCount: 1, isSmart: false, projectIds: [] };
    server({ '/api/v1/me/collections': { total: 1, items: [berlin] }, [`POST ${path}/document`]: { added: false, collection: berlin } });
    renderWithClient(<CollectionPicker document={{ volumeId: 'frus1961-63v06', documentId: 'd1' }} onClose={() => {}} />);
    await userEvent.click(await screen.findByRole('button', { name: /^Berlin/ }));
    const mark = await screen.findByText('Already here');
    expect(mark.closest('.added')?.classList.contains('held')).toBe(true);
    expect(screen.getByRole('button', { name: /^Berlin/ }).textContent).toContain('Already in this collection');
    expect(screen.getByRole('alert').textContent).toBe('Already in “Berlin”');
    expect(screen.queryByText('Added')).toBeNull();
  });

  it('leaves its New Collection sheet opened since alone when a create is answered after its Cancel', async () => {
    const creates = held();
    const fetch = server({ '/api/v1/me/collections': { total: 0, items: [] }, 'POST /api/v1/me/collections': creates.answer });
    renderWithClient(<CollectionPicker document={{ volumeId: 'frus1961-63v06', documentId: 'd1' }} onClose={() => {}} />);
    const picker = await screen.findByRole('dialog', { name: 'Add to Collection' });
    // The picker's own, taken before the sheet, which is drawn within the picker and has a Cancel of its own.
    const opener = within(picker).getByRole('button', { name: 'New Collection' });
    const cancel = within(picker).getByRole('button', { name: 'Cancel' });
    await userEvent.click(opener);
    const first = screen.getByRole('dialog', { name: 'New Collection' });
    await userEvent.type(within(first).getByRole('textbox', { name: 'Name' }), 'Grain{Enter}');
    await userEvent.click(within(first).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(document.activeElement).toBe(cancel));
    await userEvent.click(opener);
    const field = within(screen.getByRole('dialog', { name: 'New Collection' })).getByRole('textbox', { name: 'Name' });
    await waitFor(() => expect(document.activeElement).toBe(field));
    const lists = () =>
      fetch.mock.calls.filter(([url, init]) => String(url).endsWith('/api/v1/me/collections') && (init?.method ?? 'GET') === 'GET').length;
    const read = lists();
    creates.waiting[0]?.(detail({ name: 'Grain', listName: 'Grain' }));
    // Once the answer has been taken, the picker reads its list again; the sheet opened since stays, its
    // field focused.
    await waitFor(() => expect(lists()).toBeGreaterThan(read));
    await new Promise((resolve) => requestAnimationFrame(resolve));
    expect(field.isConnected).toBe(true);
    expect(document.activeElement).toBe(field);
  });

  it('leaves a picker opened since alone when an add is answered after its Cancel', async () => {
    const adds = held();
    server({
      '/api/v1/me/collections': { total: 1, items: [{ id: berlinId, name: 'Berlin', listName: 'Berlin', documentCount: 0, isSmart: false, projectIds: [] }] },
      [`POST ${path}/document`]: adds.answer,
    });
    // The research rail's Add to Collection, which opens the picker and takes focus back when it closes.
    function Rail() {
      const [picking, setPicking] = useState(false);
      const add = useRef<HTMLButtonElement>(null);
      return (
        <>
          <button ref={add} type="button" onClick={() => setPicking(true)}>
            Add to Collection…
          </button>
          {picking && (
            <CollectionPicker
              document={{ volumeId: 'frus1961-63v06', documentId: 'd1' }}
              onClose={() => {
                setPicking(false);
                requestAnimationFrame(() => add.current?.focus());
              }}
            />
          )}
        </>
      );
    }
    renderWithClient(<Rail />);
    const add = screen.getByRole('button', { name: 'Add to Collection…' });
    await userEvent.click(add);
    await userEvent.click(await screen.findByRole('button', { name: /^Berlin/ }));
    await waitFor(() => expect(adds.waiting).toHaveLength(1));
    await userEvent.click(within(screen.getByRole('dialog', { name: 'Add to Collection' })).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(document.activeElement).toBe(add));
    await userEvent.click(add);
    const picker = screen.getByRole('dialog', { name: 'Add to Collection' });
    const cancel = within(picker).getByRole('button', { name: 'Cancel' });
    await waitFor(() => expect(document.activeElement).toBe(cancel));
    adds.waiting[0]!({ added: true, collection: { id: berlinId, name: 'Berlin', listName: 'Berlin', documentCount: 1, isSmart: false, projectIds: [] } });
    // Longer than a picker shows Added before it closes: the picker opened since stays, its Cancel focused.
    await new Promise((resolve) => setTimeout(resolve, heldPause + 100));
    expect(picker.isConnected).toBe(true);
    expect(document.activeElement).toBe(cancel);
  });
});
