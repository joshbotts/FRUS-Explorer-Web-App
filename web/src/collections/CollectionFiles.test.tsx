// What S18f brings to the Collections tab and the editor, against a stubbed server: Import Collection…,
// which sends the file chosen as it is and opens the collection it makes; Create Static Snapshot on a
// smart collection's row, which opens the snapshot; a refusal of either under the app's alert's title;
// Collection settings' Smart Collection rows, Link to Saved Search… with its picker and Unlink; Summary
// only listed but not offered, with the app's reason, where no summary is stored; and the inspector's
// headnote card, with who wrote it, Edit and Save, and New Note…, which a partial selection takes.
import { cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { CollectionDetail, CollectionEntry, CollectionListItem, EntryInspector } from '../api/collections';
import { said } from '../test/access';
import { framesPass, gate } from '../test/held';
import { sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { typedIn } from '../test/saving';
import { fieldKey } from '../shell/unsaved';

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
const berlinId = 'C0110000-0000-4000-8000-000000000001';
const smartId = 'C0110000-0000-4000-8000-000000000002';
const madeId = 'C0110000-0000-4000-8000-000000000003';
const searchId = 'S0000000-0000-4000-8000-000000000001';
const project = { id: 'P0000000-0000-4000-8000-000000000001', name: 'Cold War' };
const base = '/api/v1/me/collections';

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

const telegram = entry({
  id: 'E1',
  kind: 'document',
  volumeId: 'frus1961-63v06',
  documentId: 'd1',
  header: '1. Telegram From the Embassy in the Soviet Union',
  noteCount: 1,
});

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
    documentCount: 1,
    volumesNotHeld: [],
    entries: [telegram],
    ...fields,
  };
}

function inspector(fields: Partial<EntryInspector> = {}): EntryInspector {
  return {
    entryId: 'E1',
    kind: 'document',
    documentId: 'd1',
    volumeId: 'frus1961-63v06',
    header: telegram.header,
    volumeTitle: 'Kennedy-Khrushchev Exchanges',
    derivedTitle: 'Document 1',
    notes: [{ id: 'N1', preview: 'The first note', opening: 'The first note', included: true }],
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
    followsHeadnote: false,
    headnoteEditAuthorship: 'userWritten',
    excerpts: [],
    summaryOnlyOffered: false,
    ...fields,
  };
}

const saved = { id: searchId, name: 'Berlin wall', queryText: 'wall', search: {}, notRecalled: [] };

/** A plain summary's reading: its text as stored. */
const plain = (text: string) => ({ fields: null, text, line: text });

const server = (answers: Record<string, unknown> = {}) =>
  stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/me/projects': { items: [project], activeProjectId: project.id },
    '/api/v1/me/preferences': {},
    [`${base}/${berlinId}/excerpt-check`]: { hasFailures: false, verified: 0 },
    [`${base}/${berlinId}/results`]: { total: 0, items: [] },
    ...answers,
  });

beforeEach(() => {
  vi.stubGlobal('matchMedia', (query: string) => ({ matches: false, media: query, addEventListener() {}, removeEventListener() {} }));
  vi.spyOn(HTMLIFrameElement.prototype, 'contentWindow', 'get').mockReturnValue({ location: { replace() {} } } as unknown as Window);
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

describe('the Collections tab’s files and snapshots', () => {
  it('imports the file chosen as it is, and opens the collection it makes', async () => {
    const fetch = server({
      [base]: { total: 1, items: [listed({ id: berlinId, name: 'Berlin' })] },
      [`POST ${base}/import`]: detail({ id: madeId, name: 'Shared', listName: 'Shared' }),
      [`${base}/${madeId}`]: detail({ id: madeId, name: 'Shared', listName: 'Shared' }),
      [`${base}/${madeId}/excerpt-check`]: { hasFailures: false, verified: 0 },
    });
    const { router } = renderAt('/collections');
    const button = await screen.findByRole('button', { name: 'Import Collection…' });
    const input = document.querySelector<HTMLInputElement>('input[type="file"]')!;
    expect(input.accept).toBe('.fruscollection,application/json');
    const chosen = vi.spyOn(input, 'click').mockImplementation(() => {});
    await userEvent.click(button);
    expect(chosen).toHaveBeenCalled();
    const file = new File(['{"format": "fruscollection"}'], 'Shared.fruscollection', { type: '' });
    fireEvent.change(input, { target: { files: [file] } });
    await waitFor(() => expect(router.state.location.pathname).toBe(`/collections/${madeId}`));
    const imported = fetch.mock.calls.find(([url]) => String(url).endsWith('/import'));
    expect(imported?.[1]?.method).toBe('POST');
    expect((imported?.[1]?.headers as Record<string, string>)['Content-Type']).toBe('application/json');
    expect(imported?.[1]?.body).toBe(file);
  });

  it('snapshots a smart collection from its row, opens the snapshot, and says why one was refused', async () => {
    const items = [listed({ id: berlinId, name: 'Berlin' }), listed({ id: smartId, name: 'Wall', isSmart: true })];
    server({
      [base]: { total: 2, items },
      [`POST ${base}/${smartId}/snapshot`]: detail({ id: madeId, name: 'Wall (Snapshot)', listName: 'Wall (Snapshot)' }),
      [`${base}/${madeId}`]: detail({ id: madeId, name: 'Wall (Snapshot)', listName: 'Wall (Snapshot)' }),
      [`${base}/${madeId}/excerpt-check`]: { hasFailures: false, verified: 0 },
    });
    const { router } = renderAt('/collections');
    const rows = within(await screen.findByRole('list', { name: 'Collections' })).getAllByRole('listitem');
    expect(within(rows[0]!).queryByRole('button', { name: /Create Static Snapshot/ })).toBeNull();
    await userEvent.click(within(rows[1]!).getByRole('button', { name: 'Create Static Snapshot: Wall' }));
    await waitFor(() => expect(router.state.location.pathname).toBe(`/collections/${madeId}`));
    cleanup();

    server({
      [base]: { total: 1, items: [listed({ id: smartId, name: 'Wall', isSmart: true })] },
      [`POST ${base}/${smartId}/snapshot`]: new ProblemAnswer(
        409,
        'SAVED_SEARCH_MISSING',
        'The linked saved search could not be found. It may have been deleted.',
      ),
    });
    renderAt('/collections');
    await userEvent.click(await screen.findByRole('button', { name: 'Create Static Snapshot: Wall' }));
    expect((await screen.findByRole('alert')).textContent).toBe(
      'Couldn’t Create Snapshot: The linked saved search could not be found. It may have been deleted.',
    );
  });
});

describe('a smart collection’s link to its saved search', () => {
  it('links a collection to a saved search from Collection settings, and unlinks it', async () => {
    const fetch = server({
      [`${base}/${berlinId}`]: detail(),
      '/api/v1/me/saved-searches': { total: 1, items: [saved] },
      [`PATCH ${base}/${berlinId}`]: (_url: URL, init?: RequestInit) =>
        (sent(init).body as { savedSearchId: string | null }).savedSearchId
          ? detail({ savedSearchId: searchId, savedSearchName: 'Berlin wall', takesHandAddedEntries: false })
          : detail(),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    const smart = within(settings).getByRole('region', { name: 'Smart Collection' });
    await userEvent.click(within(smart).getByRole('button', { name: 'Link to Saved Search…' }));
    const picker = screen.getByRole('dialog', { name: 'Link to Saved Search' });
    await userEvent.click(within(picker).getByRole('button', { name: /Berlin wall/ }));
    expect(await within(smart).findByText('Berlin wall')).toBeTruthy();
    expect(within(smart).getByText('Documents are resolved from this saved search at export time. Static entries are ignored.')).toBeTruthy();
    await waitFor(() => expect(document.activeElement).toBe(within(smart).getByRole('button', { name: 'Unlink' })));
    await userEvent.click(within(smart).getByRole('button', { name: 'Unlink' }));
    await waitFor(() => expect(document.activeElement).toBe(within(smart).getByRole('button', { name: 'Link to Saved Search…' })));
    const patches = fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body);
    expect(patches).toEqual([{ savedSearchId: searchId }, { savedSearchId: null }]);
  });

  it('dims Link to Saved Search… with the app’s line when none is saved, and says when the linked one is gone', async () => {
    server({ [`${base}/${berlinId}`]: detail(), '/api/v1/me/saved-searches': { total: 0, items: [] } });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    let smart = within(screen.getByRole('dialog', { name: 'Collection settings' })).getByRole('region', { name: 'Smart Collection' });
    expect(await within(smart).findByText('Save a search from the Search tab to enable smart collections.')).toBeTruthy();
    expect(within(smart).getByRole('button', { name: 'Link to Saved Search…' }).getAttribute('aria-disabled')).toBe('true');
    cleanup();

    server({
      [`${base}/${berlinId}`]: detail({ savedSearchId: searchId, takesHandAddedEntries: false }),
      '/api/v1/me/saved-searches': { total: 0, items: [] },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    smart = within(screen.getByRole('dialog', { name: 'Collection settings' })).getByRole('region', { name: 'Smart Collection' });
    expect(within(smart).getByText('Saved search not found')).toBeTruthy();
    expect(
      within(smart).getByText(
        'The linked saved search could not be found. It may have been deleted. Unlink it to add to this collection by hand.',
      ),
    ).toBeTruthy();
  });

  it('says a linked search filters by a tag deleted since, in place of the line on where its documents come from (S38a)', async () => {
    const linked = { savedSearchId: searchId, savedSearchName: 'Berlin wall', takesHandAddedEntries: false };
    const deleted =
      'This saved search filters by a tag that has been deleted, here or on another device, so this collection has no documents. Unlink it, then link another saved search or add documents by hand.';
    const comeFromSearch = 'Documents are resolved from this saved search at export time. Static entries are ignored.';
    for (const { savedSearchTagDeleted, shown, notShown } of [
      { savedSearchTagDeleted: true, shown: deleted, notShown: comeFromSearch },
      { savedSearchTagDeleted: undefined, shown: comeFromSearch, notShown: deleted },
    ]) {
      server({ [`${base}/${berlinId}`]: detail({ ...linked, savedSearchTagDeleted }), '/api/v1/me/saved-searches': { total: 1, items: [saved] } });
      renderAt(`/collections/${berlinId}`);
      await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
      const smart = within(screen.getByRole('dialog', { name: 'Collection settings' })).getByRole('region', { name: 'Smart Collection' });
      expect(within(smart).getByText('Berlin wall')).toBeTruthy();
      expect(within(smart).getByText(shown)).toBeTruthy();
      expect(within(smart).queryByText(notShown)).toBeNull();
      // Unlink, which the line tells the reader to press.
      expect(within(smart).getByRole('button', { name: 'Unlink' })).toBeTruthy();
      cleanup();
    }
  });
});

describe('a smart collection’s entries from before its link', () => {
  it('lists them apart, dimmed, and removes them once asked, focus going to Contents', async () => {
    const earlier = [
      entry({ ...telegram, leftOut: true }),
      entry({ id: 'E2', kind: 'heading', text: '  ', leftOut: true }),
      entry({ id: 'E3', kind: 'excerpt', volumeId: 'frus1961-63v06', documentId: 'd2', text: 'Allow me.', leftOut: true }),
    ];
    const chronology = entry({ id: 'E4', kind: 'generated', generatedBlockType: 'chronology' });
    const fetch = server({
      [`${base}/${berlinId}`]: detail({ savedSearchId: searchId, takesHandAddedEntries: false, entries: [...earlier, chronology] }),
      [`POST ${base}/${berlinId}/entries-from-before-link/remove`]: detail({
        savedSearchId: searchId,
        takesHandAddedEntries: false,
        entries: [chronology],
      }),
    });
    const fields = ['entry/E1/titleOverride', 'entry/E2/text', 'entry/E4/text', 'note'].map((field) => fieldKey('collection', berlinId, field));
    const unsaved = typedIn(...fields);
    renderAt(`/collections/${berlinId}`);
    const group = await screen.findByRole('region', { name: 'Not part of the smart collection: added before it was linked to its saved search.' });
    const rows = within(within(group).getByRole('list', { name: 'Entries added before the link' })).getAllByRole('listitem');
    expect(rows.map((row) => row.textContent)).toEqual([
      '1. Telegram From the Embassy in the Soviet Uniond1 · frus1961-63v06',
      'Untitled section',
      'Allow me.d2 · frus1961-63v06',
    ]);
    await userEvent.click(within(group).getByRole('button', { name: 'Remove These Entries' }));
    const question = screen.getByRole('alertdialog', { name: 'Remove These Entries?' });
    expect(within(question).getByText('Removes the 3 entries added before this collection was linked to its saved search.')).toBeTruthy();
    await userEvent.click(within(question).getByRole('button', { name: 'Remove These Entries' }));
    await waitFor(() => expect(screen.queryByRole('region', { name: /Not part of the smart collection/ })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('heading', { name: 'Contents' })));
    expect(fetch.mock.calls.filter(([url]) => String(url).endsWith('/entries-from-before-link/remove'))).toHaveLength(1);
    // What was typed in them, and wasn't saved, goes with them.
    expect(unsaved()).toEqual(fields.slice(2));
  });
});

describe('Summary only where no summary is stored', () => {
  it('is listed, not offered, with the app’s reason, for the collection and for a document', async () => {
    server({ [`${base}/${berlinId}`]: detail(), [`${base}/${berlinId}/entries/E1/inspector`]: inspector() });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Collection settings' }));
    const settings = screen.getByRole('dialog', { name: 'Collection settings' });
    await userEvent.click(within(settings).getByRole('button', { name: 'Step 1, Documents' }));
    const depth = within(settings).getByRole('combobox', { name: 'Body depth' });
    const summaryOnly = within(depth).getByRole('option', { name: 'Summary only' }) as HTMLOptionElement;
    expect(summaryOnly.disabled).toBe(true);
    expect([...(depth as HTMLSelectElement).options].map((option) => option.value)).toEqual(['full', 'summaryOnly', 'index']);
    const reason = document.getElementById(depth.getAttribute('aria-describedby')!)!;
    expect(reason.textContent).toBe(
      'Summary only is not offered: none of this collection’s documents has a summary stored. Summaries are generated on demand for documents that don’t already have one for this prompt. Requires Apple Intelligence.',
    );
    await userEvent.click(within(settings).getByRole('button', { name: 'Done' }));

    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    const own = await within(sheet).findByRole('combobox', { name: 'Body depth' });
    expect((within(own).getByRole('option', { name: 'Summary only' }) as HTMLOptionElement).disabled).toBe(true);
    expect(within(sheet).getByText(/this document has no summary stored\. Summaries are generated on demand/)).toBeTruthy();
  });
});

describe('the inspector’s headnote card and New Note…', () => {
  it('shows the headnote with who wrote it, and saves the text written over it', async () => {
    let saved = false;
    const fetch = server({
      [`${base}/${berlinId}`]: detail({ entries: [{ ...telegram, includeHeadnote: true }] }),
      [`${base}/${berlinId}/entries/E1/inspector`]: () =>
        inspector({
          headnote: saved
            ? {
                summaryId: 'D2',
                text: 'Khrushchev answers at once.',
                reading: plain('Khrushchev answers at once.'),
                authorship: 'aiEdited',
                isDraft: true,
                writer: { kind: 'unnamedFromDraft', exportLine: 'Headnote drafted by Apple Intelligence and edited' },
              }
            : {
                summaryId: 'S1',
                text: 'Khrushchev answers.',
                reading: plain('Khrushchev answers.'),
                authorship: 'aiGenerated',
                isDraft: false,
                writer: { kind: 'appleIntelligence', exportLine: 'Headnote by Apple Intelligence (on-device)' },
              },
          headnoteEditAuthorship: 'aiEdited',
        }),
      [`PUT ${base}/${berlinId}/entries/E1/headnote`]: () => {
        saved = true;
        return detail({ entries: [{ ...telegram, includeHeadnote: true, headnoteSummaryId: 'D2' }] });
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    expect(await within(sheet).findByText('Key takeaway · headnote')).toBeTruthy();
    // The chip's words, read as the line the export prints under the headnote (L69).
    expect(within(sheet).getByText('AI draft').getAttribute('aria-hidden')).toBe('true');
    expect(within(sheet).getByText('Headnote by Apple Intelligence (on-device)').className).toBe('visually-hidden');
    expect(within(sheet).getByText('Khrushchev answers.')).toBeTruthy();
    await userEvent.click(within(sheet).getByRole('button', { name: 'Edit' }));
    const field = within(sheet).getByRole('textbox', { name: 'Headnote text' });
    await waitFor(() => expect(document.activeElement).toBe(field));
    // Edit over Apple Intelligence's draft saves an edit of it, and the editor says so (L83).
    expect(field.getAttribute('aria-describedby')).toBeTruthy();
    expect(
      within(sheet).getByText('Saved as an edit of Apple Intelligence’s draft. To write your own instead, cancel and choose Write Your Own.'),
    ).toBeTruthy();
    await userEvent.clear(field);
    expect(within(sheet).getByRole('button', { name: 'Save' }).getAttribute('aria-disabled')).toBe('true');
    await userEvent.type(field, 'Khrushchev answers at once.');
    await userEvent.click(within(sheet).getByRole('button', { name: 'Save' }));
    expect(await within(sheet).findByText('AI · edited')).toBeTruthy();
    expect(within(sheet).getByText('Khrushchev answers at once.')).toBeTruthy();
    await waitFor(() => expect(document.activeElement).toBe(within(sheet).getByRole('button', { name: 'Edit' })));
    expect(sent(fetch.mock.calls.find(([, init]) => init?.method === 'PUT')?.[1]).body).toEqual({ text: 'Khrushchev answers at once.' });
  });

  it('shows a structured headnote as its fields, and opens Edit on them as Label: text paragraphs (#1824)', async () => {
    const reading = {
      fields: [
        { label: 'Key Participants', text: 'Khrushchev' },
        { label: 'Summary', text: 'He answers.' },
      ],
      text: 'Key Participants: Khrushchev\n\nSummary: He answers.',
      line: 'Key Participants: Khrushchev Summary: He answers.',
    };
    server({
      [`${base}/${berlinId}`]: detail({ entries: [{ ...telegram, includeHeadnote: true }] }),
      [`${base}/${berlinId}/entries/E1/inspector`]: inspector({
        summary: { text: '{"Summary": "He answers.", "KeyParticipants": "Khrushchev"}', reading },
        headnote: {
          summaryId: 'S1',
          text: '{"Summary": "He answers.", "KeyParticipants": "Khrushchev"}',
          reading,
          authorship: 'aiGenerated',
          isDraft: false,
          writer: { kind: 'appleIntelligence', exportLine: 'Headnote by Apple Intelligence (on-device)' },
        },
      }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    const card = (await within(sheet).findByText('Key takeaway · headnote')).closest('.headnote-card')!;
    expect([...card.querySelectorAll('.headnote-text strong')].map((label) => label.textContent)).toEqual(['Key Participants:', 'Summary:']);
    expect([...sheet.querySelectorAll('.summary-preview strong')].map((label) => label.textContent)).toEqual(['Key Participants:', 'Summary:']);
    expect(sheet.textContent).not.toContain('{"Summary"');
    await userEvent.click(within(sheet).getByRole('button', { name: 'Edit' }));
    expect((within(sheet).getByRole('textbox', { name: 'Headnote text' }) as HTMLTextAreaElement).value).toBe(reading.text);
  });

  it('writes a headnote of the reader’s own from a blank start over Apple Intelligence’s draft, by Write Your Own (L83)', async () => {
    let saved = false;
    const fetch = server({
      [`${base}/${berlinId}`]: detail({ entries: [{ ...telegram, includeHeadnote: true }], authorLine: 'Ana Ruiz' }),
      [`${base}/${berlinId}/entries/E1/inspector`]: () =>
        inspector({
          headnote: saved
            ? {
                summaryId: 'D2',
                text: 'My own reading.',
                reading: plain('My own reading.'),
                authorship: 'userWritten',
                isDraft: true,
                writer: { kind: 'person', name: 'Ana Ruiz', exportLine: 'Headnote by Ana Ruiz' },
              }
            : {
                summaryId: 'S1',
                text: 'Khrushchev answers.',
                reading: plain('Khrushchev answers.'),
                authorship: 'aiGenerated',
                isDraft: false,
                writer: { kind: 'appleIntelligence', exportLine: 'Headnote by Apple Intelligence (on-device)' },
              },
          headnoteEditAuthorship: saved ? 'userWritten' : 'aiEdited',
        }),
      [`PUT ${base}/${berlinId}/entries/E1/headnote`]: () => {
        saved = true;
        return detail({ entries: [{ ...telegram, includeHeadnote: true, headnoteSummaryId: 'D2' }], authorLine: 'Ana Ruiz' });
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    await userEvent.click(await within(sheet).findByRole('button', { name: 'Write Your Own' }));
    const field = within(sheet).getByRole('textbox', { name: 'Headnote text' });
    await waitFor(() => expect(document.activeElement).toBe(field));
    expect((field as HTMLTextAreaElement).value).toBe('');
    // A blank start is the compiler's own, so the editor says nothing of Apple Intelligence's draft.
    expect(within(sheet).queryByText(/Saved as an edit of Apple Intelligence’s draft/)).toBeNull();
    await userEvent.type(field, 'My own reading.');
    await userEvent.click(within(sheet).getByRole('button', { name: 'Save' }));
    expect(await within(sheet).findByText('Headnote by Ana Ruiz')).toBeTruthy();
    expect(within(sheet).getByText('Ana Ruiz', { selector: '[aria-hidden="true"]' })).toBeTruthy();
    // Over the reader's own headnote Edit's save is theirs already: Write Your Own is not offered, and Edit takes the focus.
    expect(within(sheet).queryByRole('button', { name: 'Write Your Own' })).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(within(sheet).getByRole('button', { name: 'Edit' })));
    expect(sent(fetch.mock.calls.find(([, init]) => init?.method === 'PUT')?.[1]).body).toEqual({ text: 'My own reading.', startedBlank: true });
  });

  it('leaves the focus where the reader is as a headnote is saved (S36c)', async () => {
    const saving = gate();
    let text = 'Khrushchev answers.';
    server({
      [`${base}/${berlinId}`]: detail({ entries: [{ ...telegram, includeHeadnote: true }], authorLine: 'Ana Ruiz' }),
      [`${base}/${berlinId}/entries/E1/inspector`]: () =>
        inspector({
          headnote: {
            summaryId: 'D1',
            text,
            reading: plain(text),
            authorship: 'userWritten',
            isDraft: true,
            writer: { kind: 'person', name: 'Ana Ruiz', exportLine: 'Headnote by Ana Ruiz' },
          },
          headnoteEditAuthorship: 'userWritten',
        }),
      [`PUT ${base}/${berlinId}/entries/E1/headnote`]: async (_url: URL, init?: RequestInit) => {
        await saving.opened;
        text = (sent(init).body as { text: string }).text;
        return detail({ entries: [{ ...telegram, includeHeadnote: true, headnoteSummaryId: 'D1' }], authorLine: 'Ana Ruiz' });
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = within(screen.getByRole('dialog', { name: 'Berlin' }));
    await userEvent.click(await sheet.findByRole('button', { name: 'Edit' }));
    await userEvent.type(sheet.getByRole('textbox', { name: 'Headnote text' }), ' Kennedy waits.');
    await userEvent.click(sheet.getByRole('button', { name: 'Save' }));
    const done = sheet.getByRole('button', { name: 'Done' });
    done.focus();
    saving.open();
    await waitFor(() => expect(sheet.queryByRole('textbox', { name: 'Headnote text' })).toBeNull());
    await framesPass();
    expect(document.activeElement).toBe(done);
  });

  it('says there is no headnote yet, and hides the card while the headnote is off', async () => {
    server({ [`${base}/${berlinId}`]: detail({ entries: [{ ...telegram, includeHeadnote: true }] }), [`${base}/${berlinId}/entries/E1/inspector`]: inspector() });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    expect(await within(sheet).findByText('No headnote yet. Edit to write a key takeaway, or generate a document summary to seed one.')).toBeTruthy();
    expect(within(sheet).queryByText('Yours')).toBeNull();
    cleanup();

    server({ [`${base}/${berlinId}`]: detail(), [`${base}/${berlinId}/entries/E1/inspector`]: inspector() });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    expect(await within(screen.getByRole('dialog', { name: 'Berlin' })).findByText('Your Annotations')).toBeTruthy();
    expect(screen.queryByText('Key takeaway · headnote')).toBeNull();
  });

  it('makes a note on the document from New Note…, in the project worked in, which a partial selection takes', async () => {
    const fetch = server({
      [`${base}/${berlinId}`]: detail({ entries: [{ ...telegram, selectedNoteIds: ['N1'] }] }),
      [`${base}/${berlinId}/entries/E1/inspector`]: inspector(),
      [`POST /api/v1/me/volumes/frus1961-63v06/documents/d1/notes`]: {
        id: 'N2',
        volumeId: 'frus1961-63v06',
        documentId: 'd1',
        bodyText: 'Read with the second letter.',
        userTagIds: [],
        projectIds: [project.id],
        selectedSummaryIds: [],
        linkedHighlightIds: [],
      },
      [`PATCH ${base}/${berlinId}/entries/E1`]: detail({ entries: [{ ...telegram, selectedNoteIds: ['N1', 'N2'] }] }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Configure: 1. Telegram From the Embassy in the Soviet Union' }));
    const sheet = screen.getByRole('dialog', { name: 'Berlin' });
    const open = await within(sheet).findByRole('button', { name: 'New Note…' });
    await userEvent.click(open);
    const note = screen.getByRole('dialog', { name: 'New Research Note' });
    expect(within(note).getByRole('button', { name: 'Save Note' }).getAttribute('aria-disabled')).toBe('true');
    await userEvent.type(within(note).getByRole('textbox', { name: 'Note text' }), '  Read with the second letter.  ');
    await userEvent.click(within(note).getByRole('button', { name: 'Save Note' }));
    await waitFor(() => expect(screen.queryByRole('dialog', { name: 'New Research Note' })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(open));
    const made = fetch.mock.calls.find(([url, init]) => String(url).endsWith('/notes') && init?.method === 'POST');
    expect(sent(made?.[1]).body).toMatchObject({ bodyText: 'Read with the second letter.', projectIds: [project.id] });
    await waitFor(() =>
      expect(sent(fetch.mock.calls.find(([, init]) => init?.method === 'PATCH')?.[1]).body).toEqual({ note: { id: 'N2', included: true } }),
    );
    await waitFor(() => expect(said()).toBe('The new note is in the list.'));
  });
});
