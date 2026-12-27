// How the collection editor carries a change through (S18d's review): focus back to what opened a
// sheet, and kept on a row Move Down moves; a second Move Down worked out from where the first left
// the row; a switch shown as it was turned, before the server answers, and a second press read from
// it; a block of step 2 ticked as it was turned, the Note on the Text's line going with it; step 2's Undo sent once
// however fast it is pressed, and put back where it is refused; a refused title kept and
// sent again; the picker's add made once however fast it is pressed, and
// an add or a New Collection answered after its Cancel leaving a picker or sheet opened since alone; a
// collection opened by its id in lower case; a note block the formatting editor cannot show edited
// plain; a note block's delete asked of the text typed, before the server has it (#1941); and a reader
// who has gone on before an answer comes left where they are (S36c).
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { useRef, useState } from 'react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { CollectionDetail, CollectionEntry } from '../api/collections';
import type { NoteRun } from '../api/types';
import { said } from '../test/access';
import { framesPass } from '../test/held';
import { asEditor, renderWithClient, sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { CollectionPicker as Picker, heldPause } from './CollectionPicker';

/** As the screen that opens it, an editor's, hands it its client. */
const CollectionPicker = asEditor(Picker);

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
    presets: [],
    prompts: [],
    ownSettings: [],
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

/** What the editor's own live region, which it had before the shell's, says. */
const editorSays = () => document.querySelector('main p.visually-hidden[role="status"]')?.textContent;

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
    await waitFor(() => expect(editorSays()).toBe('Moved to 3 of 3.'));
  });

  it('says what Sort by Date put in order, and the level an indent gave a section (S36c)', async () => {
    const heading = (depth: number) => entry({ id: 'H1', kind: 'heading', text: 'Europe', depth, canIndent: depth < 2, canOutdent: depth > 1 });
    const holding = (depth = 1) => detail({ entries: [documentEntry('E1', 'd1'), heading(depth), documentEntry('E2', 'd2')] });
    const orders = [holding(), holding()];
    server({ [path]: holding(), [`POST ${path}/sort`]: () => orders.shift(), [`POST ${path}/entries/H1/indent`]: holding(2) });
    renderAt(`/collections/${berlinId}`);
    const sort = await screen.findByRole('button', { name: 'Sort by Date' });
    await userEvent.click(sort);
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Across the Whole Collection' }));
    await waitFor(() => expect(editorSays()).toBe('The documents are in date order.'));
    await userEvent.click(sort);
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Within Each Section' }));
    await waitFor(() => expect(editorSays()).toBe('The documents are in date order within each section.'));
    await userEvent.click(screen.getByRole('button', { name: 'Actions: Europe' }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Indent' }));
    await waitFor(() => expect(editorSays()).toBe('The section is at level 2.'));
  });

  it('leaves a reader who has gone on from a row where they are when its delete is answered (S36c)', async () => {
    const deletes = held();
    server({ [path]: detail({ entries: [documentEntry('E1', 'd1'), documentEntry('E2', 'd2')] }), [`DELETE ${path}/entries/E1`]: deletes.answer });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Actions: d1' }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Remove document' }));
    await waitFor(() => expect(deletes.waiting).toHaveLength(1));
    const settings = screen.getByRole('button', { name: 'Collection settings' });
    settings.focus();
    deletes.waiting[0]!(detail({ entries: [documentEntry('E2', 'd2')] }));
    await waitFor(() => expect(screen.queryByRole('button', { name: 'Actions: d1' })).toBeNull());
    await new Promise((resolve) => setTimeout(resolve, 100));
    expect(document.activeElement).toBe(settings);
  });

  it('leaves a reader who has gone on where they are when a section’s delete is answered, or that of the entries from before the link (S36c)', async () => {
    const answers = held();
    const left = [documentEntry('E3', 'd3')];
    const section = [entry({ id: 'H1', kind: 'heading', text: 'Europe', depth: 1, sectionEnd: 2 }), documentEntry('E2', 'd2')];
    const before = [entry({ ...documentEntry('E1', 'd1'), leftOut: true })];
    for (const { entries, linked, request, press, question, says } of [
      {
        entries: [...section, ...left],
        linked: {},
        request: `POST ${path}/entries/H1/delete-section`,
        press: async () => {
          await userEvent.click(await screen.findByRole('button', { name: 'Actions: Europe' }));
          await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Delete Section' }));
        },
        question: 'Delete Section',
        says: 'Removed 2 entries.',
      },
      {
        entries: [...before, ...left],
        linked: { savedSearchId: 'A0000000-0000-4000-8000-00000000000A', takesHandAddedEntries: false },
        request: `POST ${path}/entries-from-before-link/remove`,
        press: async () => userEvent.click(await screen.findByRole('button', { name: 'Remove These Entries' })),
        question: 'Remove These Entries',
        says: 'Removed 1 entry.',
      },
    ]) {
      server({ [path]: detail({ ...linked, entries }), [request]: answers.answer });
      renderAt(`/collections/${berlinId}`);
      await press();
      await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: question }));
      await waitFor(() => expect(answers.waiting).toHaveLength(1));
      const settings = screen.getByRole('button', { name: 'Collection settings' });
      settings.focus();
      answers.waiting.pop()!(detail({ ...linked, entries: left }));
      await waitFor(() => expect(editorSays()).toBe(says));
      await new Promise((resolve) => setTimeout(resolve, 100));
      expect(document.activeElement, question).toBe(settings);
      cleanup();
    }
  });

  it('shows a switch as it was turned before the server answers, and a second press turns it back', async () => {
    const patches = held();
    const fetch = server({ [path]: detail(), [`PATCH ${path}`]: patches.answer });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = within(screen.getByRole('dialog', { name: 'Collection settings' }));
    // Include colophon, the first of step 2's three switches On export (L44).
    await userEvent.click(settings.getByRole('button', { name: 'Step 2, Apparatus' }));
    const colophon = settings.getByRole('switch', { name: 'Include colophon' }) as HTMLInputElement;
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

  it('shows a block of step 2 ticked as it was turned, before the server answers, with the Note’s line until the Note is ticked', async () => {
    const choices = held();
    const noteLine =
      'This collection’s export adds your own changes to what FRUS volumes printed: it adds your titles or headnotes, or leaves something out. A Note on the Text would say so.';
    const people = 'The editors tagged people in 1 of this collection’s 2 volumes, and only that volume’s people are listed.';
    const before = detail({
      entries: [documentEntry('E1', 'd1')],
      wantsNoteOnTheText: true,
      blockCoverage: [{ type: 'personsIndex', line: people }],
    });
    const fetch = server({ [path]: before, [`POST ${path}/apparatus`]: choices.answer });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = within(screen.getByRole('dialog', { name: 'Collection settings' }));
    await userEvent.click(settings.getByRole('button', { name: 'Step 2, Apparatus' }));
    const blocks = within(settings.getByRole('region', { name: 'Blocks' }));
    const note = blocks.getByRole('switch', { name: 'Note on the Text' }) as HTMLInputElement;
    const persons = blocks.getByRole('switch', { name: 'Persons Index' }) as HTMLInputElement;
    // The lines under the ticks, each said with its switch: what the Note would say, and what the volumes give a block.
    expect(blocks.getAllByRole('switch')).toHaveLength(9);
    expect(note.getAttribute('aria-describedby')?.split(' ').map((id) => document.getElementById(id)?.textContent)).toEqual([noteLine]);
    expect(persons.getAttribute('aria-describedby')?.split(' ').map((id) => document.getElementById(id)?.textContent)).toEqual([people]);
    expect(blocks.getByRole('switch', { name: 'Chronology' }).hasAttribute('aria-describedby')).toBe(false);
    // Ticked: shown at once, and the Note's line goes, before the answer.
    await userEvent.click(note);
    expect(note.checked).toBe(true);
    expect(note.hasAttribute('aria-describedby')).toBe(false);
    await waitFor(() => expect(choices.waiting).toHaveLength(1));
    const noted = detail({
      ...before,
      apparatusBlocks: ['noteOnTheText'],
      apparatusSummary: 'Contents by citation · Note on the Text',
      wantsNoteOnTheText: false,
      entries: [documentEntry('E1', 'd1'), entry({ id: 'E2', kind: 'generated', generatedBlockType: 'noteOnTheText' })],
    });
    choices.waiting[0]!({ collection: noted, sentence: 'Added Note on the Text.', undo: { removed: [], added: ['E2'], tocStyle: 'citation', includeWordCloud: false } });
    await waitFor(() => expect(settings.getByRole('button', { name: 'Step 2, Apparatus' }).textContent).toContain('Contents by citation · Note on the Text'));
    expect(note.checked).toBe(true);
    const bodies = fetch.mock.calls.filter(([url]) => String(url).endsWith('/apparatus')).map(([, init]) => sent(init).body);
    expect(bodies).toEqual([{ block: 'noteOnTheText', ticked: true }]);
  });

  it('sends step 2’s Undo once however fast it is pressed, its line going at once and the keyboard back to the shortcut', async () => {
    const undos = held();
    const both = detail({
      entries: [
        entry({ id: 'E2', kind: 'generated', generatedBlockType: 'chronology' }),
        documentEntry('E1', 'd1'),
        entry({ id: 'E3', kind: 'generated', generatedBlockType: 'bibliography' }),
      ],
      apparatusBlocks: ['bibliography', 'chronology'],
      apparatusSummary: 'Contents by citation · Bibliography · Chronology',
    });
    const removed = { removed: [{ index: 0, type: 'chronology' }, { index: 2, type: 'bibliography' }], added: [], tocStyle: 'citation', includeWordCloud: false };
    const fetch = server({
      [path]: both,
      [`POST ${path}/apparatus`]: { collection: detail({ entries: [documentEntry('E1', 'd1')] }), sentence: 'Removed Bibliography and Chronology.', undo: removed },
      [`POST ${path}/apparatus/undo`]: undos.answer,
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = within(screen.getByRole('dialog', { name: 'Collection settings' }));
    await userEvent.click(settings.getByRole('button', { name: 'Step 2, Apparatus' }));
    const shortcuts = within(settings.getByRole('region', { name: 'Shortcuts' }));
    const none = shortcuts.getByRole('button', { name: 'None' });
    await userEvent.click(none);
    // Two clicks on Undo, as fast as a double click gives them: the first takes the button away.
    const undo = await shortcuts.findByRole('button', { name: 'Undo' });
    fireEvent.click(undo);
    fireEvent.click(undo);
    // The line and its Undo went with the first press, before the answer, and the keyboard is back on None.
    expect(shortcuts.queryByRole('button', { name: 'Undo' })).toBeNull();
    expect(shortcuts.getByRole('status').textContent).toBe('');
    expect(document.activeElement).toBe(none);
    await waitFor(() => expect(undos.waiting).toHaveLength(1));
    undos.waiting[0]!(both);
    await waitFor(() => expect((settings.getByRole('switch', { name: 'Bibliography' }) as HTMLInputElement).checked).toBe(true));
    const undone = () => fetch.mock.calls.filter(([url]) => String(url).endsWith('/apparatus/undo')).map(([, init]) => sent(init).body);
    expect(undone()).toEqual([{ undo: removed }]);

    // A refused Undo puts the line and its Undo back, with the server's words, to be pressed again.
    await userEvent.click(none);
    await userEvent.click(await shortcuts.findByRole('button', { name: 'Undo' }));
    await waitFor(() => expect(undos.waiting).toHaveLength(2));
    undos.waiting[1]!(new ProblemAnswer(503, 'STORE_BUSY', 'The store is busy.'));
    expect(await shortcuts.findByRole('alert')).toBeTruthy();
    expect(shortcuts.getByRole('button', { name: 'Undo' })).toBeTruthy();
    expect(shortcuts.getByRole('status').textContent).toBe('Removed Bibliography and Chronology.');
    expect(undone()).toHaveLength(2);
  });

  it('hands the keyboard to step 2’s row when a save’s answer takes the one tap away, and to its Undo once a tap pressed before is answered (S36c)', async () => {
    const saves = held();
    const taps = held();
    const worded = (ownWord?: string) => ({ wording: [{ label: 'contents', appWord: 'Contents', ownWord }] });
    const offering = (ownWord?: string) => detail({ ...worded(ownWord), apparatusOffer: { template: 'fullTextAsPrinted', label: 'Add Bibliography' } });
    // What another tab has made of it since the sheet opened: the block is there, so nothing is left to offer.
    const whole = (ownWord?: string) => detail({ ...worded(ownWord), apparatusBlocks: ['bibliography'], apparatusSummary: 'Contents by citation · Bibliography' });
    server({ [path]: offering(), [`PATCH ${path}`]: saves.answer, [`POST ${path}/apparatus`]: taps.answer });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = within(screen.getByRole('dialog', { name: 'Collection settings' }));
    await userEvent.click(settings.getByRole('button', { name: 'Wording' }));
    const field = settings.getByRole('textbox', { name: 'Contents, printed as' });
    const row = settings.getByRole('button', { name: 'Step 2, Apparatus' });
    const offer = () => settings.queryByRole('button', { name: /Add Bibliography/ });

    // A word typed is saved as its field is left, and the answer comes with the keyboard on the tap.
    await userEvent.type(field, 'A');
    offer()!.focus();
    await waitFor(() => expect(saves.waiting).toHaveLength(1));
    saves.waiting[0]!(whole('A'));
    await waitFor(() => expect(offer()).toBeNull());
    expect(document.activeElement).toBe(row);

    // The same once the tap is pressed, which waits its turn behind the word, saved here after the field's own pause.
    await userEvent.type(field, 'B');
    await waitFor(() => expect(saves.waiting).toHaveLength(2), { timeout: 3_000 });
    saves.waiting[1]!(offering('AB'));
    await waitFor(() => expect(offer()).toBeTruthy());
    await userEvent.type(field, 'C');
    await userEvent.click(offer()!);
    await waitFor(() => expect(saves.waiting).toHaveLength(3));
    saves.waiting[2]!(whole('ABC'));
    await waitFor(() => expect(offer()).toBeNull());
    expect(document.activeElement).toBe(row);
    await waitFor(() => expect(taps.waiting).toHaveLength(1));
    const none = { removed: [], added: [] };
    taps.waiting[0]!({ collection: whole('ABC'), sentence: 'Nothing changed: this collection already had this apparatus.', undo: none });
    await waitFor(() => expect(document.activeElement).toBe(settings.getByRole('button', { name: 'Undo' })));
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

  it('shows a note block’s text as it was typed until it is saved, though it was refused, and opens its editor on it again (S39c)', async () => {
    fake.unreadable = true;
    let refused = true;
    let prose = entry({ id: 'E3', kind: 'prose', text: 'Read these together.' });
    server({
      [path]: () => detail({ entries: [prose] }),
      [`PATCH ${path}/entries/E3`]: (_url: URL, init?: RequestInit) => {
        if (refused) return new ProblemAnswer(503, 'STORE_BUSY', 'The store is busy.');
        prose = { ...prose, text: sent(init).body.text as string };
        return detail({ entries: [prose] });
      },
    });
    const { client } = renderAt(`/collections/${berlinId}`);
    const edit = async () => userEvent.click(await screen.findByRole('button', { name: 'Edit: Note block' }));
    const atRest = () => document.querySelector<HTMLElement>('.prose-text');
    await edit();
    await userEvent.type(await screen.findByRole('textbox', { name: 'Note block' }), ' Then the reply.');
    await userEvent.click(screen.getByRole('button', { name: 'Done' }));
    expect([atRest()!.textContent, atRest()!.dataset['unsaved']]).toEqual(['Read these together. Then the reply.', 'true']);
    expect(await screen.findByText('The store is busy.')).toBeTruthy();
    expect(atRest()!.textContent).toBe('Read these together. Then the reply.');

    refused = false;
    await edit();
    const plain = (await screen.findByRole('textbox', { name: 'Note block' })) as HTMLTextAreaElement;
    expect(plain.value).toBe('Read these together. Then the reply.');
    await userEvent.type(plain, ' At last.');
    await userEvent.click(screen.getByRole('button', { name: 'Done' }));
    await waitFor(() => expect(atRest()!.dataset['unsaved']).toBe('false'));
    expect(atRest()!.textContent).toBe('Read these together. Then the reply. At last.');
    expect(screen.queryByText('The store is busy.')).toBeNull();
    // Someone else's change of it then shows, as it did before.
    prose = { ...prose, text: 'Read this one first.' };
    await client.invalidateQueries({ queryKey: ['collection'] });
    await waitFor(() => expect(atRest()!.textContent).toBe('Read this one first.'));
  });

  it('sends what is typed in a note block next from the collection as it now stands, one put back as it was having changed nothing (S39c)', async () => {
    fake.unreadable = true;
    const prose = entry({ id: 'E3', kind: 'prose', text: 'Read these together.' });
    let version = 11;
    const fetch = server({
      [path]: () => detail({ entries: [prose], version: { number: version, madeBy: null, madeAt: null, changedBy: null, changedAt: null } }),
      [`PATCH ${path}/entries/E3`]: (_url: URL, init?: RequestInit) => detail({ entries: [{ ...prose, text: sent(init).body.text }] }),
    });
    const { client } = renderAt(`/collections/${berlinId}`);
    const write = async (words: string) => {
      await userEvent.click(await screen.findByRole('button', { name: 'Edit: Note block' }));
      await userEvent.type(await screen.findByRole('textbox', { name: 'Note block' }), words);
      await userEvent.click(screen.getByRole('button', { name: 'Done' }));
    };
    await write('!{Backspace}');
    // Someone else changes another of its entries, which leaves this one as it is.
    version = 12;
    await act(() => client.invalidateQueries({ queryKey: ['collection'] }));
    await write(' Then the reply.');
    const patches = () => fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => [sent(init).body.text, sent(init).version]);
    await waitFor(() => expect(patches()).toEqual([['Read these together. Then the reply.', '12']]));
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
    const heading = entry({
      id: 'E1',
      kind: 'heading',
      text: 'Europe',
      depth: 1,
      sectionEnd: 2,
      holds: 'sectionDefaults',
      bodyDepthOverride: 'index',
      bodyDepthFollows: 'Follow the collection: Full document',
    });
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
    await userEvent.selectOptions(await screen.findByRole('combobox', { name: 'Body depth' }), 'full');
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

  it('says no collection matches, the period inside the marks around what was typed (S38a)', async () => {
    server({
      '/api/v1/me/collections': { total: 1, items: [{ id: berlinId, name: 'Berlin', listName: 'Berlin', documentCount: 0, isSmart: false, projectIds: [] }] },
    });
    renderWithClient(<CollectionPicker document={{ volumeId: 'frus1961-63v06', documentId: 'd1' }} onClose={() => {}} />);
    await screen.findByRole('button', { name: /^Berlin/ });
    const search = screen.getByRole('searchbox');
    await userEvent.type(search, 'Grain');
    expect(screen.getByText('No collections match “Grain.”')).toBeTruthy();
    // A name that ends in a question mark takes no period.
    await userEvent.type(search, '?');
    expect(screen.getByText('No collections match “Grain?”')).toBeTruthy();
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

/**
 * An answer gives the focus on from what it takes away, and from nothing else (S36c): each change here is asked for, the
 * reader goes on to the collection's name or to Done while it is answered, and the answer leaves them there.
 */
describe('an answer that comes once the reader has gone on', () => {
  const sheet = async () => {
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    return within(screen.getByRole('dialog', { name: 'Collection settings' }));
  };
  const before = {
    defaultBodyDepth: 'full',
    footnoteStyle: 'all',
    includeFootnotes: true,
    includeSourceNote: false,
    includeNotes: true,
    applyHighlights: false,
    defaultIncludeHeadnote: false,
  };
  const presets = (active?: string) =>
    ['fullTextAsPrinted', 'fullTextWithAnnotations', 'citationsWithNotes', 'citationsWithSourceNotes', 'fullTextWithEverything'].map((id) => ({
      id,
      active: id === active,
    })) as CollectionDetail['presets'];

  it('leaves the focus in the name being typed as the one tap is answered, and as its Undo is', async () => {
    const taps = held();
    const undos = held();
    const offering = detail({ apparatusOffer: { template: 'fullTextAsPrinted', label: 'Add Bibliography' } });
    server({ [path]: offering, [`POST ${path}/apparatus`]: taps.answer, [`POST ${path}/apparatus/undo`]: undos.answer });
    renderAt(`/collections/${berlinId}`);
    const settings = await sheet();
    const name = settings.getByRole('textbox', { name: 'Collection name' });
    await userEvent.click(settings.getByRole('button', { name: /Add Bibliography/ }));
    await waitFor(() => expect(taps.waiting).toHaveLength(1));
    await userEvent.click(name);
    taps.waiting[0]!({ collection: detail({ apparatusBlocks: ['bibliography'] }), sentence: 'Added Bibliography.', undo: { removed: [], added: ['bibliography'] } });
    const undo = await settings.findByRole('button', { name: 'Undo' });
    await framesPass();
    expect(document.activeElement).toBe(name);
    await userEvent.click(undo);
    await waitFor(() => expect(undos.waiting).toHaveLength(1));
    await userEvent.click(name);
    undos.waiting[0]!(offering);
    expect(await settings.findByRole('button', { name: /Add Bibliography/ })).toBeTruthy();
    await framesPass();
    expect(document.activeElement).toBe(name);
  });

  it('leaves the focus on step 2’s row, gone to by the reader, as the one tap pressed before is answered', async () => {
    const taps = held();
    const offering = detail({ apparatusOffer: { template: 'fullTextAsPrinted', label: 'Add Bibliography' } });
    server({ [path]: offering, [`POST ${path}/apparatus`]: taps.answer });
    renderAt(`/collections/${berlinId}`);
    const settings = await sheet();
    await userEvent.click(settings.getByRole('button', { name: /Add Bibliography/ }));
    await waitFor(() => expect(taps.waiting).toHaveLength(1));
    const row = settings.getByRole('button', { name: 'Step 2, Apparatus' });
    row.focus();
    taps.waiting[0]!({ collection: detail({ apparatusBlocks: ['bibliography'] }), sentence: 'Added Bibliography.', undo: { removed: [], added: ['bibliography'] } });
    expect(await settings.findByRole('button', { name: 'Undo' })).toBeTruthy();
    await framesPass();
    expect(document.activeElement).toBe(row);
  });

  it('leaves the focus where the reader is as a template’s Undo is answered', async () => {
    const undos = held();
    const sentence = 'Changed Opening from The citation leads to The volume’s heading leads.';
    server({
      [path]: detail({ presets: presets() }),
      [`POST ${path}/preset`]: { collection: detail({ presets: presets('fullTextWithAnnotations') }), sentence, before },
      [`POST ${path}/preset/undo`]: undos.answer,
    });
    renderAt(`/collections/${berlinId}`);
    const settings = await sheet();
    await userEvent.click(settings.getByRole('button', { name: 'Step 1, Documents' }));
    await userEvent.click(settings.getByRole('button', { name: 'Full text with your annotations' }));
    await userEvent.click(await settings.findByRole('button', { name: 'Undo' }));
    await waitFor(() => expect(undos.waiting).toHaveLength(1));
    const name = settings.getByRole('textbox', { name: 'Collection name' });
    await userEvent.click(name);
    undos.waiting[0]!(detail({ presets: presets() }));
    await waitFor(() => expect(settings.queryByText(sentence)).toBeNull());
    await framesPass();
    expect(document.activeElement).toBe(name);
  });

  it('leaves the focus where the reader is as a saved template is renamed, deleted and brought back', async () => {
    const templateId = 'T0000000-0000-4000-8000-000000000001';
    const documents = { opening: 'citation', bodyDepth: 'full', footnotes: true, sourceNote: false, notes: true, highlights: false, headnotes: false };
    const listing = (name?: string) =>
      detail({ presets: presets(), savedTemplates: name ? [{ id: templateId, name, line: 'Full text · footnotes', active: false }] : [] });
    let current = listing('Briefing');
    const answers = held();
    const later = (then: () => unknown) => () => answers.answer().then(then);
    server({
      [path]: () => current,
      [`POST /api/v1/me/collection-templates/${templateId}/rename`]: later(() => {
        current = listing('Brief');
        return { id: templateId, name: 'Brief', line: 'Full text · footnotes', documents };
      }),
      [`DELETE /api/v1/me/collection-templates/${templateId}`]: later(() => {
        current = listing();
        return { sentence: 'Deleted Brief.', restore: { name: 'Brief', documents, createdAt: '2026-10-24T00:00:00.000Z' } };
      }),
      [`POST /api/v1/me/collection-templates/${templateId}/restore`]: later(() => {
        current = listing('Brief');
        return { id: templateId, name: 'Brief', line: 'Full text · footnotes', documents };
      }),
    });
    renderAt(`/collections/${berlinId}`);
    const settings = await sheet();
    await userEvent.click(settings.getByRole('button', { name: 'Step 1, Documents' }));
    const mine = within(settings.getByRole('region', { name: 'Your Templates' }));
    const name = settings.getByRole('textbox', { name: 'Collection name' });
    /** Goes on to the name, has the change answered, and says whether the focus is still there once `drawn`. */
    const goneOn = async (request: number, drawn: () => void) => {
      await waitFor(() => expect(answers.waiting).toHaveLength(request));
      await userEvent.click(name);
      answers.waiting[request - 1]!(undefined);
      await waitFor(drawn);
      await framesPass();
      expect(document.activeElement).toBe(name);
    };

    await userEvent.click(mine.getByRole('button', { name: 'Actions: Briefing' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Rename…' }));
    const field = mine.getByRole('textbox', { name: 'New name for Briefing' });
    await userEvent.clear(field);
    await userEvent.type(field, 'Brief');
    await userEvent.click(mine.getByRole('button', { name: 'Rename' }));
    await goneOn(1, () => expect(mine.getByRole('button', { name: 'Brief' })).toBeTruthy());

    await userEvent.click(mine.getByRole('button', { name: 'Actions: Brief' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Delete Template' }));
    await goneOn(2, () => expect(mine.queryByRole('button', { name: 'Brief' })).toBeNull());

    await userEvent.click(mine.getByRole('button', { name: 'Undo' }));
    await goneOn(3, () => expect(mine.getByRole('button', { name: 'Brief' })).toBeTruthy());
  });

  it('leaves a form opened since for another template, and the name being typed in it, as a rename is answered', async () => {
    const line = 'Full text · footnotes';
    const [one, other] = ['T0000000-0000-4000-8000-000000000001', 'T0000000-0000-4000-8000-000000000002'];
    const listing = (first: string) =>
      detail({
        presets: presets(),
        savedTemplates: [
          { id: one, name: first, line, active: false },
          { id: other, name: 'Reader', line, active: false },
        ],
      });
    let current = listing('Briefing');
    const renames = held();
    server({
      [path]: () => current,
      [`POST /api/v1/me/collection-templates/${one}/rename`]: () =>
        renames.answer().then(() => {
          current = listing('Brief');
          return { id: one, name: 'Brief', line };
        }),
    });
    renderAt(`/collections/${berlinId}`);
    const settings = await sheet();
    await userEvent.click(settings.getByRole('button', { name: 'Step 1, Documents' }));
    const mine = within(settings.getByRole('region', { name: 'Your Templates' }));
    /** Opens a template's form, whose field takes the focus. */
    const renaming = async (name: string) => {
      await userEvent.click(mine.getByRole('button', { name: `Actions: ${name}` }));
      await userEvent.click(screen.getByRole('menuitem', { name: 'Rename…' }));
      const field = mine.getByRole('textbox', { name: `New name for ${name}` }) as HTMLInputElement;
      expect(document.activeElement).toBe(field);
      return field;
    };
    await userEvent.type(await renaming('Briefing'), '{Backspace>3/}{Enter}');
    await waitFor(() => expect(renames.waiting).toHaveLength(1));
    const field = await renaming('Reader');
    await userEvent.type(field, ' two');
    renames.waiting[0]!(undefined);
    await waitFor(() => expect(mine.getByRole('button', { name: 'Brief' })).toBeTruthy());
    await framesPass();
    expect(field.isConnected).toBe(true);
    expect(field.value).toBe('Reader two');
    expect(document.activeElement).toBe(field);
  });

  it('leaves the focus where the reader is as the last row that sets its own is cleared, and on the setting where that goes too', async () => {
    const footnotes = { setting: 'footnotes' as const, count: '1 sets its own', rows: [{ entryId: 'E1', name: 'd1', value: 'Off' }] };
    for (const stays of [true, false]) {
      const clears = held();
      server({ [path]: detail({ presets: presets(), ownSettings: [footnotes] }), [`POST ${path}/own-settings/clear`]: clears.answer });
      renderAt(`/collections/${berlinId}`);
      const settings = await sheet();
      await userEvent.click(settings.getByRole('button', { name: 'Step 1, Documents' }));
      await userEvent.click(settings.getByRole('button', { name: '1 sets its own: Footnotes' }));
      await userEvent.click(settings.getByRole('button', { name: 'd1 Off' }));
      await userEvent.click(settings.getByRole('button', { name: 'Clear' }));
      await waitFor(() => expect(clears.waiting).toHaveLength(1));
      // The list's own buttons go with its last row.
      const gone = stays ? settings.getByRole('textbox', { name: 'Collection name' }) : settings.getByRole('button', { name: 'Choose None' });
      gone.focus();
      clears.waiting[0]!(detail({ presets: presets() }));
      await waitFor(() => expect(settings.queryByRole('button', { name: /^1 sets its own/ })).toBeNull());
      await framesPass();
      expect(document.activeElement).toBe(stays ? gone : settings.getByRole('switch', { name: 'Footnotes' }));
      cleanup();
    }
  });

  it('leaves the focus where the reader is as a saved search is unlinked', async () => {
    const patches = held();
    server({
      [path]: detail({ savedSearchId: 'S1', savedSearchName: 'Berlin wall', takesHandAddedEntries: false }),
      '/api/v1/me/saved-searches': { total: 1, items: [{ id: 'S1', name: 'Berlin wall', queryText: 'wall', search: {}, notRecalled: [] }] },
      [`PATCH ${path}`]: patches.answer,
    });
    renderAt(`/collections/${berlinId}`);
    const settings = await sheet();
    const smart = within(settings.getByRole('region', { name: 'Smart Collection' }));
    await userEvent.click(smart.getByRole('button', { name: 'Unlink' }));
    await waitFor(() => expect(patches.waiting).toHaveLength(1));
    const done = settings.getByRole('button', { name: 'Done' });
    done.focus();
    patches.waiting[0]!(detail());
    expect(await smart.findByRole('button', { name: 'Link to Saved Search…' })).toBeTruthy();
    await framesPass();
    expect(document.activeElement).toBe(done);
  });

  it('leaves the focus where the reader is as Undo takes the same settings back', async () => {
    const undos = held();
    const rows = [documentEntry('E1', 'd1'), documentEntry('E2', 'd2')];
    const sentence = '1 document now has the same settings as d1.';
    server({
      [path]: detail({ entries: rows, documentCount: 2 }),
      [`${path}/entries/E1/same-settings`]: {
        entryId: 'E1',
        sourceName: 'd1',
        settings: [{ setting: 'bodyDepth', label: 'Body depth', value: 'Index / outline' }],
        targets: [{ entryId: 'E2', name: 'd2', volumeId: 'frus1961-63v06', documentId: 'd2' }],
      },
      [`POST ${path}/entries/E1/same-settings`]: {
        collection: detail({ entries: rows, documentCount: 2 }),
        sentence,
        undo: { before: [{ entryId: 'E2', choices: {} }] },
      },
      [`POST ${path}/same-settings/undo`]: undos.answer,
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Actions: d1' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Same Settings for Others…' }));
    const dialog = within(screen.getByRole('dialog', { name: 'Same Settings for Others' }));
    await userEvent.click(await dialog.findByRole('button', { name: 'd2 frus1961-63v06 · d2' }));
    await userEvent.click(dialog.getByRole('button', { name: /^Give/ }));
    await userEvent.click(await dialog.findByRole('button', { name: 'Undo' }));
    await waitFor(() => expect(undos.waiting).toHaveLength(1));
    const done = dialog.getByRole('button', { name: 'Done' });
    done.focus();
    undos.waiting[0]!(detail({ entries: rows, documentCount: 2 }));
    await waitFor(() => expect(dialog.queryByText(sentence)).toBeNull());
    await framesPass();
    expect(document.activeElement).toBe(done);
  });

  it('leaves the focus where the reader is as a row is added, and says what was', async () => {
    const adds = held();
    server({ [path]: detail(), [`POST ${path}/blocks`]: adds.answer });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: /Add documents, a section heading/ }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Add Section Heading' }));
    await waitFor(() => expect(adds.waiting).toHaveLength(1));
    const settings = screen.getByRole('button', { name: 'Collection settings' });
    settings.focus();
    adds.waiting[0]!({ collection: detail({ entries: [entry({ id: 'E9', kind: 'heading', text: '', depth: 1, sectionEnd: 1 })] }), entryIds: ['E9'] });
    expect(await screen.findByRole('textbox', { name: 'Section heading' })).toBeTruthy();
    await waitFor(() => expect(said()).toBe('Added Section heading.'));
    await framesPass();
    expect(document.activeElement).toBe(settings);
  });

  it('gives the focus to the last of the rows asked for, and says the one before it', async () => {
    const adds = held();
    server({ [path]: detail(), [`POST ${path}/blocks`]: adds.answer });
    renderAt(`/collections/${berlinId}`);
    const add = await screen.findByRole('button', { name: /Add documents, a section heading/ });
    for (const name of ['Add Section Heading', 'Bibliography']) {
      await userEvent.click(add);
      await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name }));
    }
    // They go one at a time.
    await waitFor(() => expect(adds.waiting).toHaveLength(1));
    const heading = entry({ id: 'E9', kind: 'heading', text: '', depth: 1, sectionEnd: 1 });
    adds.waiting[0]!({ collection: detail({ entries: [heading] }), entryIds: ['E9'] });
    await waitFor(() => expect(said()).toBe('Added Section heading.'));
    await waitFor(() => expect(adds.waiting).toHaveLength(2));
    await framesPass();
    expect(document.activeElement).toBe(add);
    adds.waiting[1]!({
      collection: detail({ entries: [heading, entry({ id: 'E10', kind: 'generated', generatedBlockType: 'bibliography', sortOrder: 1 })] }),
      entryIds: ['E10'],
    });
    const actions = await screen.findByRole('button', { name: 'Actions: Bibliography' });
    await framesPass();
    expect(document.activeElement).toBe(actions);
  });

  it('says what was added in the dialog opened since, which is all that is read while it is open', async () => {
    const adds = held();
    server({ [path]: detail(), [`POST ${path}/blocks`]: adds.answer });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: /Add documents, a section heading/ }));
    await userEvent.click(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Add Section Heading' }));
    await waitFor(() => expect(adds.waiting).toHaveLength(1));
    await sheet();
    const dialog = screen.getByRole('dialog', { name: 'Collection settings' });
    adds.waiting[0]!({ collection: detail({ entries: [entry({ id: 'E9', kind: 'heading', text: '', depth: 1, sectionEnd: 1 })] }), entryIds: ['E9'] });
    await waitFor(() => expect(dialog.querySelector('.announcer')?.textContent).toBe('Added Section heading.'));
    await framesPass();
    expect(dialog.contains(document.activeElement)).toBe(true);
  });
});
