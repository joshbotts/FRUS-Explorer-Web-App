// A collection's live preview and its export sheet (S18e), against a stubbed server: the frame sent to
// the server's page, the first 20 documents until Render All, again a second after a change, the bars
// for the cap and the volumes the server lacks, and a smart collection's results counted (S18f); the
// sheet's sentence, the server's for the format chosen, with what the server lacks for it (S38a), its grid and
// quotation check, Export {Format} saving the server's file under its name,
// the native file with its notes switch, which a smart collection's grid drops (S18f), a refusal in
// the app's words, and focus back on Export… when it closes; from S25a PDF, first and chosen as the
// sheet opens while the server's PDF service answers, and absent while it does not; from S33e the
// paper under the PDF's and Word's cards, kept in this browser and sent with their export; and from S33f the
// format each collection last exported as, which the sheet opens on, kept in this browser too.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { CollectionDetail, CollectionEntry } from '../api/collections';
import { sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { gridFormats } from './exportRules';

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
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

const documents = (count: number) =>
  Array.from({ length: count }, (_, at) => entry({ id: `E${at + 1}`, kind: 'document', volumeId: 'frus1961-63v06', documentId: `d${at + 1}` }));

function detail(fields: Partial<CollectionDetail> = {}): CollectionDetail {
  const entries = fields.entries ?? documents(2);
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
    documentCount: entries.filter((each) => each.kind === 'document').length,
    volumesNotHeld: [],
    ...fields,
    entries,
  };
}

/** What each export of the collection prints, as the server says it: two documents in full, with the reader's notes. */
const sentences = {
  pdf: 'The full text of 2 documents, with your notes.',
  html: 'The full text of 2 documents, with your notes.',
  docx: 'The full text of 2 documents, with your notes.',
  bibtex: 'A citation for each of 2 documents, with your notes.',
  zoteroJSON: 'A citation for each of 2 documents, with your notes.',
  fruscollection: 'An editable copy of this collection and its 2 documents.',
};

/** The server's answer for `sentences`, with what it lacks for the formats that print summaries, where it lacks anything. */
function printed(lacks?: string) {
  const formats = Object.entries(sentences).map(([format, sentence]) => ({
    format,
    sentence,
    ...(lacks !== undefined && ['pdf', 'html', 'docx'].includes(format) ? { lacks } : {}),
  }));
  return { formats };
}

function server(answers: Record<string, unknown>) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/me/projects': { items: [] },
    '/api/v1/me/preferences': {},
    [`${path}/export-sentences`]: printed(),
    ...answers,
  });
}

/** Where the preview's frame has been sent, each address in turn, in its own place in the history. */
let navigations: string[] = [];

/** The address the frame was last sent to, read as the server reads it. */
function frameAddress(): URL {
  return new URL(navigations.at(-1) ?? '', 'http://localhost');
}

const pause = (milliseconds: number) => new Promise((resolve) => setTimeout(resolve, milliseconds));

beforeEach(() => {
  vi.stubGlobal('matchMedia', (query: string) => ({ matches: false, media: query, addEventListener() {}, removeEventListener() {} }));
  navigations = [];
  vi.spyOn(HTMLIFrameElement.prototype, 'contentWindow', 'get').mockReturnValue({
    location: { replace: (address: string) => navigations.push(address) },
  } as unknown as Window);
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
  vi.useRealTimers();
  // Each sheet opens as on a browser that has exported nothing: the format an export keeps is this browser's (S33f).
  window.localStorage.removeItem('frus.collections.exportFormatById');
});

describe('the grid’s formats', () => {
  it('are the app’s, in its order, with PDF while the server’s PDF service answers and no native file for a smart collection', () => {
    expect(gridFormats(false, true)).toEqual(['pdf', 'html', 'docx', 'bibtex', 'zoteroJSON', 'fruscollection']);
    expect(gridFormats(false, false)).toEqual(['html', 'docx', 'bibtex', 'zoteroJSON', 'fruscollection']);
    expect(gridFormats(true, true)).toEqual(['pdf', 'html', 'docx', 'bibtex', 'zoteroJSON']);
    expect(gridFormats(true, false)).toEqual(['html', 'docx', 'bibtex', 'zoteroJSON']);
  });
});

describe('the live preview', () => {
  it('sends its frame to the server’s page, the first 20 documents until Render All, and names the volumes the server lacks', async () => {
    server({
      [path]: detail({ entries: documents(22), volumesNotHeld: ['frus1961-63v05'], volumesNotHeldLine: '1 volume not on this server' }),
    });
    renderAt(`/collections/${berlinId}`);
    await waitFor(() => expect(frameAddress().pathname).toBe(`${path}/preview`));
    expect(frameAddress().searchParams.get('renderAll')).toBe('false');
    expect(frameAddress().searchParams.get('timeZone')).toBeTruthy();
    const frame = screen.getByTitle('Preview of the collection’s HTML export');
    expect(frame.getAttribute('sandbox')).toBe('allow-scripts allow-popups allow-popups-to-escape-sandbox');
    expect(screen.getByText('Showing the first 20 of 22 documents')).toBeTruthy();
    expect(screen.getByText('1 volume not on this server')).toBeTruthy();
    expect(screen.getByText('Preview of the HTML export — PDF and Word pagination will differ')).toBeTruthy();

    // Render All, at once, for as long as the editor is open; its bar goes, and focus with it to the
    // preview, which says what it shows.
    const renderAll = screen.getByRole('button', { name: 'Render All' });
    renderAll.focus();
    await userEvent.keyboard('{Enter}');
    await waitFor(() => expect(frameAddress().searchParams.get('renderAll')).toBe('true'));
    expect(screen.queryByText('Showing the first 20 of 22 documents')).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('region', { name: 'Preview' })));
    expect(screen.getByText('Showing all 22 documents')).toBeTruthy();
    expect(navigations).toHaveLength(2);
  });

  it('builds the page again a second after a change is answered, and once, never while the change waits', async () => {
    let answer: (value: unknown) => void = () => {};
    const fetch = server({
      [path]: detail(),
      // The server's answer, held until the test gives it, a stamp unlike the change shown at once.
      [`PATCH ${path}`]: () => new Promise((resolve) => (answer = resolve)),
    });
    renderAt(`/collections/${berlinId}`);
    await waitFor(() => expect(navigations).toHaveLength(1));
    expect(frameAddress().pathname).toBe(`${path}/preview`);
    await userEvent.click(screen.getByRole('button', { name: 'Collection settings' }));
    const settings = within(screen.getByRole('dialog', { name: 'Collection settings' }));
    // Include colophon, the first of step 2's three switches On export (L44).
    await userEvent.click(settings.getByRole('button', { name: 'Step 2, Apparatus' }));
    await userEvent.click(settings.getByRole('switch', { name: 'Include colophon' }));
    await waitFor(() => expect(fetch.mock.calls.some(([, init]) => init?.method === 'PATCH')).toBe(true));
    await pause(1_300);
    expect(navigations, 'not while the change waits for its answer').toHaveLength(1);
    answer(detail({ includeColophon: true, lastModified: '2026-10-29T12:00:00.000Z' }));
    await waitFor(() => expect(navigations).toHaveLength(2), { timeout: 2_500 });
    await pause(1_300);
    expect(navigations, 'once').toHaveLength(2);
  });

  it('previews a smart collection’s results, and counts them in the bar as the app counts those it fetched', async () => {
    const results = Array.from({ length: 25 }, (_, at) => ({ volumeId: 'frus1961-63v06', documentId: `d${at + 1}` }));
    server({
      // A volume named, which the preview does not count for a smart collection, as the app counts none.
      [path]: detail({
        savedSearchId: 'S0000000-0000-4000-8000-000000000001',
        takesHandAddedEntries: false,
        entries: [],
        volumesNotHeld: ['frus1961-63v05'],
        volumesNotHeldLine: '1 volume not on this server',
      }),
      [`${path}/results`]: { total: results.length, items: results },
    });
    renderAt(`/collections/${berlinId}`);
    await waitFor(() => expect(frameAddress().pathname).toBe(`${path}/preview`));
    expect(await screen.findByText('Showing the first 20 of 25 documents')).toBeTruthy();
    expect(screen.queryByText(/not on this server/)).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: 'Render All' }));
    await waitFor(() => expect(frameAddress().searchParams.get('renderAll')).toBe('true'));
    expect(screen.getByText('Showing all 25 documents')).toBeTruthy();
  });
});

describe('what the export sheet says an export prints', () => {
  const noWordCloud = 'An export from this server draws no word cloud: the app draws it with a renderer of its own.';

  it('is the server’s sentence for the format chosen, with what the server lacks for a format that prints summaries', async () => {
    const lacks = '“Volume V — d2” has no summary stored for this prompt. Summaries are generated on demand.';
    server({
      [path]: detail({ includeWordCloud: true }),
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`${path}/export-sentences`]: printed(lacks),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = within(screen.getByRole('dialog', { name: 'Export collection' }));
    await sheet.findAllByRole('radio');
    // Said as it comes and as the format changes, by the region it stands in.
    const said = (await sheet.findByText(sentences.html)).closest('[role="status"]')!;
    expect(said.textContent).toBe(`${sentences.html}⚠︎ ${lacks}`);
    expect(said.getAttribute('aria-busy')).toBeNull();
    // The app's cloud is drawn in the PDF, the web page and the Word file alone, so only they are said to lack it.
    expect(sheet.getByText(noWordCloud)).toBeTruthy();
    for (const [name, sentence] of [
      ['BibTeX, Reference manager', sentences.bibtex],
      ['RIS, Zotero / EndNote', sentences.zoteroJSON],
      ['.fruscollection, Editable copy for a colleague', sentences.fruscollection],
    ] as const) {
      await userEvent.click(sheet.getByRole('radio', { name }));
      expect(said.textContent, name).toBe(sentence);
      expect(sheet.queryByText(noWordCloud), name).toBeNull();
    }
    await userEvent.click(sheet.getByRole('radio', { name: 'Word, Editable .docx' }));
    expect(said.textContent).toBe(`${sentences.docx}⚠︎ ${lacks}`);
    expect(sheet.getByText(noWordCloud)).toBeTruthy();
    // Said, and nothing more: what the server lacks holds no Export back, whose refusal says it again.
    expect(sheet.getByRole('button', { name: 'Export Word' }).getAttribute('aria-disabled')).toBe('false');
  });

  it('has its place held while the server counts, and says in it why it couldn’t be counted', async () => {
    let answer: (value: unknown) => void = () => {};
    const fetch = server({
      [path]: detail({ savedSearchId: 'S0000000-0000-4000-8000-000000000001', takesHandAddedEntries: false, entries: [] }),
      [`${path}/results`]: { total: 0, items: [] },
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`${path}/export-sentences`]: () => new Promise((resolve) => (answer = resolve)),
    });
    renderAt(`/collections/${berlinId}`);
    const open = await screen.findByRole('button', { name: 'Export…' });
    expect(fetch.mock.calls.some(([url]) => String(url).endsWith('/export-sentences')), 'not before the sheet opens').toBe(false);
    await userEvent.click(open);
    const sheet = within(screen.getByRole('dialog', { name: 'Export collection' }));
    const said = sheet.getByText('Counting what this export prints…').closest('[role="status"]')!;
    expect(said.getAttribute('aria-busy')).toBe('true');
    // Export doesn't wait for the count.
    await sheet.findAllByRole('radio');
    expect(sheet.getByRole('button', { name: 'Export HTML' }).getAttribute('aria-disabled')).toBe('false');
    answer(new ProblemAnswer(409, 'SAVED_SEARCH_MISSING', 'The linked saved search could not be found. It may have been deleted.'));
    await waitFor(() => expect(said.textContent).toBe('The linked saved search could not be found. It may have been deleted.'));
    expect(said.getAttribute('aria-busy')).toBeNull();
    expect(sheet.queryByRole('alert')).toBeNull();
  });

  it('is counted again each time the sheet opens', async () => {
    const fetch = server({ [path]: detail(), [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 } });
    renderAt(`/collections/${berlinId}`);
    const open = await screen.findByRole('button', { name: 'Export…' });
    for (const times of [1, 2]) {
      await userEvent.click(open);
      const sheet = within(screen.getByRole('dialog', { name: 'Export collection' }));
      expect(await sheet.findByText(sentences.html)).toBeTruthy();
      expect(fetch.mock.calls.filter(([url]) => String(url).endsWith(`${path}/export-sentences`))).toHaveLength(times);
      await userEvent.click(sheet.getByRole('button', { name: 'Close' }));
    }
  });
});

describe('the export sheet', () => {
  it('saves the server’s file for the format chosen, under the name it gives, and says so', async () => {
    const saved: { name: string; type: string }[] = [];
    URL.createObjectURL = vi.fn((file: Blob) => {
      saved.push({ name: '', type: file.type });
      return 'blob:export';
    });
    URL.revokeObjectURL = vi.fn();
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(function (this: HTMLAnchorElement) {
      saved[saved.length - 1]!.name = this.download;
    });
    const fetch = server({
      [path]: detail({ includeWordCloud: true }),
      [`${path}/excerpt-check`]: { summary: 'One quotation was not found in the document it cites.', hasFailures: true, verified: 0 },
      [`POST ${path}/export`]: () =>
        new Response('PK', {
          headers: {
            'content-type': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            'content-disposition': `attachment; filename="Caf_.docx"; filename*=UTF-8''Caf%C3%A9.docx`,
          },
        }),
    });
    renderAt(`/collections/${berlinId}`);
    const open = await screen.findByRole('button', { name: 'Export…' });
    await userEvent.click(open);
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    expect(await within(sheet).findByText(sentences.html)).toBeTruthy();
    // The grid comes once the server has said whether it makes PDFs: this one cannot say, so it has none.
    expect((await within(sheet).findAllByRole('radio')).map((radio) => radio.closest('label')?.textContent)).toEqual([
      'HTMLWeb page',
      'WordEditable .docx',
      'BibTeXReference manager',
      'RISZotero / EndNote',
      '.fruscollectionEditable copy for a colleague',
    ]);
    expect(within(sheet).queryByRole('switch', { name: 'Include my research notes' })).toBeNull();
    const check = await within(sheet).findByText('One quotation was not found in the document it cites.');
    expect(check.closest('p')?.className).toBe('excerpt-check warning');

    await userEvent.click(within(sheet).getByRole('radio', { name: /Word/ }));
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export Word' }));
    await waitFor(() => expect(within(sheet).getByText('Export Complete: Café.docx')).toBeTruthy());
    const exported = fetch.mock.calls.find(([url, init]) => String(url).endsWith('/export') && init?.method === 'POST');
    expect(sent(exported?.[1]).body).toMatchObject({ format: 'docx' });
    expect(sent(exported?.[1]).token).toBe('t');
    expect(saved).toEqual([{ name: 'Café.docx', type: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' }]);

    await userEvent.click(within(sheet).getByRole('button', { name: 'Close' }));
    await waitFor(() => expect(document.activeElement).toBe(open));
    click.mockRestore();
  });

  it('writes the native file, with the reader’s notes only when they are included, and drops it for a smart collection', async () => {
    URL.createObjectURL = vi.fn(() => 'blob:export');
    URL.revokeObjectURL = vi.fn();
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    const fetch = server({
      [path]: detail(),
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`POST ${path}/export`]: () =>
        new Response('{}', { headers: { 'content-type': 'application/json', 'content-disposition': 'attachment; filename="Berlin.fruscollection"' } }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    let sheet = screen.getByRole('dialog', { name: 'Export collection' });
    await userEvent.click(await within(sheet).findByRole('radio', { name: /fruscollection/ }));
    const notes = within(sheet).getByRole('switch', { name: 'Include my research notes' }) as HTMLInputElement;
    expect(notes.checked).toBe(false);
    expect(within(sheet).getByText(/Shares an editable copy of this collection/).id).toBe(notes.getAttribute('aria-describedby'));
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export .fruscollection' }));
    await waitFor(() => expect(within(sheet).getByText('Export Complete: Berlin.fruscollection')).toBeTruthy());
    await userEvent.click(notes);
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export .fruscollection' }));
    await waitFor(() => expect(fetch.mock.calls.filter(([url]) => String(url).endsWith('/export'))).toHaveLength(2));
    const bodies = fetch.mock.calls.filter(([url]) => String(url).endsWith('/export')).map(([, init]) => sent(init).body);
    expect(bodies.map((body) => [(body as { format: string }).format, (body as { includeNotes?: boolean }).includeNotes])).toEqual([
      ['fruscollection', false],
      ['fruscollection', true],
    ]);
    cleanup();

    // A smart collection's grid has no native file, and its Export is offered with no entry, as its results are its documents.
    server({
      [path]: detail({ savedSearchId: 'S0000000-0000-4000-8000-000000000001', takesHandAddedEntries: false, entries: [] }),
      [`${path}/results`]: { total: 0, items: [] },
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    sheet = screen.getByRole('dialog', { name: 'Export collection' });
    expect(await within(sheet).findAllByRole('radio')).toHaveLength(4);
    expect(within(sheet).queryByRole('radio', { name: /fruscollection/ })).toBeNull();
    expect(within(sheet).getByRole('button', { name: 'Export HTML' }).getAttribute('aria-disabled')).toBe('false');
    click.mockRestore();
  });

  it('sends the collection to Zotero with the user’s key, as the app’s row does, and saves the RIS file without one (PLAN’s S22e)', async () => {
    const keys = (zotero: boolean) => ({ secrets: [{ name: 'nara', set: false }, { name: 'zotero', set: zotero }], instance: [] });
    let keyed = true;
    const fetch = server({
      [path]: detail(),
      [`${path}/excerpt-check`]: { summary: '', hasFailures: false, verified: 0 },
      '/api/v1/me/secrets': () => keys(keyed),
      [`${path}/zotero`]: {},
      // A job (S35b), which the row follows to what it added.
      [`POST ${path}/zotero`]: { job: { id: 'send-1', state: 'running', progress: 'Checking your Zotero key…' } },
      '/api/v1/me/zotero/sends/send-1': {
        job: { id: 'send-1', state: 'succeeded', progress: 'Added 2 documents and 1 notes to Zotero. 1 failed.' },
        sent: { addedItems: 2, failedItems: 1, addedNotes: 1, itemsLeftInLibrary: 0, webURL: 'https://www.zotero.org/frus-stub/collections/COLL0000' },
      },
      [`POST ${path}/export`]: () =>
        new Response('TY  - CHAP', {
          headers: { 'content-type': 'application/x-research-info-systems', 'content-disposition': 'attachment; filename="Berlin-zotero.ris"' },
        }),
    });
    URL.createObjectURL = vi.fn(() => 'blob:export');
    URL.revokeObjectURL = vi.fn();
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    expect(await within(sheet).findByText('Over the Zotero web API — carries your tags & research notes.')).toBeTruthy();
    await userEvent.click(within(sheet).getByRole('button', { name: 'Send to Zotero Library' }));
    await waitFor(() =>
      expect(within(sheet).getByText(/^Added 2 documents and 1 notes to Zotero\. 1 failed\.$/)).toBeTruthy(),
    );
    expect(within(sheet).getByRole('link', { name: 'View in Zotero' }).getAttribute('href')).toBe('https://www.zotero.org/frus-stub/collections/COLL0000');
    expect(fetch.mock.calls.filter(([url, init]) => String(url).endsWith(`${path}/zotero`) && init?.method === 'POST')).toHaveLength(1);

    // With no key, the row saves the RIS file, as the app's does with no account.
    keyed = false;
    await userEvent.click(within(sheet).getByRole('button', { name: 'Send to Zotero Library' }));
    await waitFor(() => expect(within(sheet).getByText('Export Complete: Berlin-zotero.ris')).toBeTruthy());
    const exported = fetch.mock.calls.find(([url, init]) => String(url).endsWith('/export') && init?.method === 'POST');
    expect(sent(exported?.[1]).body).toMatchObject({ format: 'zoteroJSON' });
    expect(fetch.mock.calls.filter(([url, init]) => String(url).endsWith(`${path}/zotero`) && init?.method === 'POST')).toHaveLength(1);
    click.mockRestore();
  });

  it('holds Export while the Zotero row sends, as the app’s one flag holds both, so neither runs over the other (S22e’s follow-up)', async () => {
    let answer: (state: unknown) => void = () => {};
    const fetch = server({
      [path]: detail(),
      [`${path}/excerpt-check`]: { summary: '', hasFailures: false, verified: 0 },
      '/api/v1/me/secrets': { secrets: [{ name: 'nara', set: false }, { name: 'zotero', set: true }], instance: [] },
      [`${path}/zotero`]: {},
      // Its job runs until the server says it has ended (S35b): Export waits for all of it.
      [`POST ${path}/zotero`]: { job: { id: 'send-2', state: 'running' } },
      '/api/v1/me/zotero/sends/send-2': () =>
        new Promise((resolve) => {
          answer = resolve;
        }),
      [`POST ${path}/export`]: () =>
        new Response('<html></html>', { headers: { 'content-type': 'text/html', 'content-disposition': 'attachment; filename="Berlin.html"' } }),
    });
    URL.createObjectURL = vi.fn(() => 'blob:export');
    URL.revokeObjectURL = vi.fn();
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    await within(sheet).findAllByRole('radio');
    const exportHTML = within(sheet).getByRole('button', { name: 'Export HTML' });
    await userEvent.click(within(sheet).getByRole('button', { name: 'Send to Zotero Library' }));
    expect(await within(sheet).findByText('Sending to Zotero…')).toBeTruthy();
    expect(exportHTML.getAttribute('aria-disabled')).toBe('true');
    await userEvent.click(exportHTML);
    const exports = () => fetch.mock.calls.filter(([url, init]) => String(url).endsWith(`${path}/export`) && init?.method === 'POST');
    expect(exports()).toHaveLength(0);
    answer({ job: { id: 'send-2', state: 'succeeded' }, sent: { addedItems: 2, failedItems: 0, addedNotes: 0, itemsLeftInLibrary: 0 } });
    expect(await within(sheet).findByText(/^Added 2 documents and 0 notes to Zotero\.$/)).toBeTruthy();
    expect(exportHTML.getAttribute('aria-disabled')).toBe('false');
    await userEvent.click(exportHTML);
    await waitFor(() => expect(within(sheet).getByText('Export Complete: Berlin.html')).toBeTruthy());
    expect(exports()).toHaveLength(1);
    click.mockRestore();
  });

  it('finishes a send that stopped, as the app’s row does, saying how far it got, and offers no RIS file after a stop (PLAN’s S35b)', async () => {
    const stopped = (written: number, reason: string) => ({
      writtenItemCount: written,
      writtenNoteCount: 0,
      writeInFlight: 'items',
      updatedAt: '2026-12-09T15:04:00.000Z',
      expiresAt: '2026-12-10T03:04:00.000Z',
      reason,
    });
    const busy = 'Zotero returned an unexpected error (HTTP 503).';
    let job = 0;
    let posts = 0;
    const fetch = server({
      [path]: detail(),
      [`${path}/excerpt-check`]: { summary: '', hasFailures: false, verified: 0 },
      '/api/v1/me/secrets': { secrets: [{ name: 'nara', set: false }, { name: 'zotero', set: true }], instance: [] },
      [`${path}/zotero`]: { stopped: stopped(50, busy) },
      // The second press is refused before a job is made.
      [`POST ${path}/zotero`]: () =>
        ++posts === 2
          ? new ProblemAnswer(409, 'OFFLINE', 'This server is offline (FRUS_OFFLINE=true), so it asks Zotero nothing.')
          : { job: { id: `send-${++job}`, state: 'queued' } },
      // The first finish stops again, its answer lost; the second sends the rest, one document having left the collection.
      '/api/v1/me/zotero/sends/send-1': {
        job: { id: 'send-1', state: 'failed', error: 'Couldn’t reach Zotero. Check your connection and try again.' },
        failure: { code: 'ZOTERO_UNREACHABLE', detail: 'Couldn’t reach Zotero. Check your connection and try again.' },
        stopped: stopped(55, 'Couldn’t reach Zotero. Check your connection and try again.'),
      },
      '/api/v1/me/zotero/sends/send-2': {
        job: { id: 'send-2', state: 'succeeded' },
        sent: { addedItems: 10, failedItems: 0, addedNotes: 0, itemsLeftInLibrary: 1, webURL: 'https://www.zotero.org/frus-stub/collections/COLL0000' },
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    const finish = await within(sheet).findByRole('button', { name: 'Finish Sending to Zotero Library' });
    const caption = document.getElementById(finish.getAttribute('aria-describedby')!)!;
    expect(caption.textContent).toMatch(
      /^50 documents reached Zotero on Dec 9, 2026 at 3:04\sPM, before the send stopped\. Zotero returned an unexpected error \(HTTP 503\)\. Finish Sending sends the rest into the same Zotero collection, and nothing twice\.$/u,
    );
    await userEvent.click(finish);
    expect((await within(sheet).findByRole('alert')).textContent).toBe('Couldn’t Send to Zotero. Couldn’t reach Zotero. Check your connection and try again.');
    // Importing a file would put the documents already sent in Zotero twice.
    expect(within(sheet).queryByRole('button', { name: 'Save a Zotero file instead' })).toBeNull();
    expect(caption.textContent).toMatch(/^55 documents reached Zotero on Dec 9, 2026 at 3:04\sPM, before the send stopped\. Couldn’t reach Zotero\./u);
    // A finish the server refuses before it begins offers no file either, beside the stopped send.
    await userEvent.click(finish);
    await waitFor(() =>
      expect(within(sheet).getByRole('alert').textContent).toBe(
        'Couldn’t Send to Zotero. This server is offline (FRUS_OFFLINE=true), so it asks Zotero nothing.',
      ),
    );
    expect(within(sheet).queryByRole('button', { name: 'Save a Zotero file instead' })).toBeNull();
    expect(finish.textContent).toBe('Finish Sending to Zotero Library');
    await userEvent.click(finish);
    await waitFor(() =>
      expect(within(sheet).getByText('Sent to Zotero.').parentElement?.textContent).toBe(
        'Sent to Zotero. Added 10 documents and 0 notes to Zotero. 1 document removed from this collection since the send stopped stays in your Zotero library. View in Zotero',
      ),
    );
    expect(within(sheet).getByRole('button', { name: 'Send to Zotero Library' })).toBe(finish);
    expect(caption.textContent).toBe('Over the Zotero web API — carries your tags & research notes.');
    expect(within(sheet).queryByRole('alert')).toBeNull();
    expect(fetch.mock.calls.filter(([url, init]) => String(url).endsWith(`${path}/zotero`) && init?.method === 'POST')).toHaveLength(3);
  });

  it('takes away a failed send’s error and its file when Export starts, as the app’s Export does, so the two never run together', async () => {
    let finish: (file: Response) => void = () => {};
    const fetch = server({
      [path]: detail(),
      [`${path}/excerpt-check`]: { summary: '', hasFailures: false, verified: 0 },
      '/api/v1/me/secrets': { secrets: [{ name: 'nara', set: false }, { name: 'zotero', set: true }], instance: [] },
      [`POST ${path}/zotero`]: new ProblemAnswer(409, 'ZOTERO_KEY_REJECTED', 'Zotero rejected the API key. Check it in Settings ▸ Keys.'),
      [`POST ${path}/export`]: () =>
        new Promise<Response>((resolve) => {
          finish = resolve;
        }),
    });
    URL.createObjectURL = vi.fn(() => 'blob:export');
    URL.revokeObjectURL = vi.fn();
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    await within(sheet).findAllByRole('radio');
    await userEvent.click(within(sheet).getByRole('button', { name: 'Send to Zotero Library' }));
    expect(await within(sheet).findByRole('button', { name: 'Save a Zotero file instead' })).toBeTruthy();
    expect(within(sheet).getByText(/^Zotero rejected the API key/)).toBeTruthy();
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export HTML' }));
    await waitFor(() => expect(within(sheet).queryByRole('button', { name: 'Save a Zotero file instead' })).toBeNull());
    expect(within(sheet).queryByText(/^Zotero rejected the API key/)).toBeNull();
    finish(new Response('<html></html>', { headers: { 'content-type': 'text/html', 'content-disposition': 'attachment; filename="Berlin.html"' } }));
    await waitFor(() => expect(within(sheet).getByText('Export Complete: Berlin.html')).toBeTruthy());
    const exports = fetch.mock.calls.filter(([url, init]) => String(url).endsWith(`${path}/export`) && init?.method === 'POST');
    expect(exports.map(([, init]) => sent(init).body.format)).toEqual(['html']);
    click.mockRestore();
  });

  it('says why the server refused an export, and offers none for a collection with nothing in it', async () => {
    server({
      [path]: detail(),
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`POST ${path}/export`]: new ProblemAnswer(409, 'EXPORT_NOT_RENDERED', 'The export could not be rendered.'),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    await within(sheet).findAllByRole('radio');
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export HTML' }));
    expect((await within(sheet).findByRole('alert')).textContent).toBe('The export could not be rendered.');
    cleanup();

    server({ [path]: detail({ entries: [] }), [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 } });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    expect(within(screen.getByRole('dialog', { name: 'Export collection' })).getByRole('button', { name: 'Export HTML' }).getAttribute('aria-disabled')).toBe(
      'true',
    );
  });

  it('offers PDF first while the server’s PDF service answers, opens on it as the app’s sheet does, and saves its file', async () => {
    const saved: { name: string; type: string }[] = [];
    URL.createObjectURL = vi.fn((file: Blob) => {
      saved.push({ name: '', type: file.type });
      return 'blob:export';
    });
    URL.revokeObjectURL = vi.fn();
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(function (this: HTMLAnchorElement) {
      saved[saved.length - 1]!.name = this.download;
    });
    const fetch = server({
      [path]: detail(),
      '/api/v1/pdf': { available: true },
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`POST ${path}/export`]: () =>
        new Response('%PDF-1.4', { headers: { 'content-type': 'application/pdf', 'content-disposition': 'attachment; filename="Berlin.pdf"' } }),
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    expect((await within(sheet).findAllByRole('radio')).map((radio) => radio.closest('label')?.textContent)).toEqual([
      'PDFFormatted reader',
      'HTMLWeb page',
      'WordEditable .docx',
      'BibTeXReference manager',
      'RISZotero / EndNote',
      '.fruscollectionEditable copy for a colleague',
    ]);
    expect((within(sheet).getByRole('radio', { name: 'PDF, Formatted reader' }) as HTMLInputElement).checked).toBe(true);
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export PDF' }));
    await waitFor(() => expect(within(sheet).getByText('Export Complete: Berlin.pdf')).toBeTruthy());
    const exported = fetch.mock.calls.find(([url, init]) => String(url).endsWith('/export') && init?.method === 'POST');
    // The format alone, with the browser's zone, as for HTML: only the native file carries notes.
    expect(sent(exported?.[1]).body).toMatchObject({ format: 'pdf' });
    expect(Object.keys(sent(exported?.[1]).body as object).sort()).toEqual(['format', 'timeZone']);
    expect(saved).toEqual([{ name: 'Berlin.pdf', type: 'application/pdf' }]);
    // Asked as the editor opened, and not again for the sheet, within the ten seconds an answer holds.
    expect(fetch.mock.calls.filter(([url]) => new URL(String(url), 'http://localhost').pathname === '/api/v1/pdf')).toHaveLength(1);
    click.mockRestore();
  });

  it('lays a PDF and a Word file out on the paper this browser keeps, chosen under their cards and sent with their export (S33e)', async () => {
    URL.createObjectURL = vi.fn(() => 'blob:export');
    URL.revokeObjectURL = vi.fn();
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    window.localStorage.removeItem('frus.collections.paperSize');
    const fetch = server({
      [path]: detail(),
      '/api/v1/pdf': { available: true },
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`POST ${path}/export`]: () =>
        new Response('%PDF-1.4', { headers: { 'content-type': 'application/pdf', 'content-disposition': 'attachment; filename="Berlin.pdf"' } }),
    });
    renderAt(`/collections/${berlinId}`);
    const open = await screen.findByRole('button', { name: 'Export…' });
    await userEvent.click(open);
    let sheet = screen.getByRole('dialog', { name: 'Export collection' });
    await within(sheet).findByRole('radio', { name: 'PDF, Formatted reader' });
    // Not chosen until a choice is made, and the line under it says what each format prints on then.
    const paper = within(sheet).getByRole('combobox', {
      name: 'Paper size',
      description: 'Until you choose, the PDF prints on Letter. Your choice is kept in this browser, for every collection.',
    }) as HTMLSelectElement;
    expect([...paper.options].map((option) => option.text)).toEqual(['Not chosen', 'Letter, 8.5 × 11 in', 'A4, 210 × 297 mm']);
    expect(paper.value).toBe('');
    await userEvent.click(within(sheet).getByRole('radio', { name: 'Word, Editable .docx' }));
    expect(
      within(sheet).getByRole('combobox', {
        name: 'Paper size',
        description:
          'Until you choose, the Word file names no paper size, so Word or Pages uses its own. Your choice is kept in this browser, for every collection.',
      }),
    ).toBeTruthy();
    // The web page and the other three print no pages of their own.
    for (const name of ['HTML, Web page', 'BibTeX, Reference manager', 'RIS, Zotero / EndNote', '.fruscollection, Editable copy for a colleague']) {
      await userEvent.click(within(sheet).getByRole('radio', { name }));
      expect(within(sheet).queryByRole('combobox', { name: 'Paper size' })).toBeNull();
    }
    await userEvent.click(within(sheet).getByRole('radio', { name: 'PDF, Formatted reader' }));
    await userEvent.selectOptions(within(sheet).getByRole('combobox', { name: 'Paper size' }), 'A4, 210 × 297 mm');
    expect(window.localStorage.getItem('frus.collections.paperSize')).toBe('a4');
    expect(
      within(sheet).getByRole('combobox', { name: 'Paper size', description: 'Kept in this browser, for every collection’s PDF and Word file.' }),
    ).toBeTruthy();
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export PDF' }));
    await waitFor(() => expect(within(sheet).getByText('Export Complete: Berlin.pdf')).toBeTruthy());
    await userEvent.click(within(sheet).getByRole('radio', { name: 'HTML, Web page' }));
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export HTML' }));
    const exports = () => fetch.mock.calls.filter(([url, init]) => String(url).endsWith('/export') && init?.method === 'POST');
    await waitFor(() => expect(exports()).toHaveLength(2));
    // The PDF's request names the paper; the web page's names none.
    expect(exports().map(([, init]) => sent(init).body)).toEqual([
      { format: 'pdf', timeZone: expect.any(String), paperSize: 'a4' },
      { format: 'html', timeZone: expect.any(String) },
    ]);
    // Kept for the sheet's next opening, for every collection; Not chosen forgets it. The sheet opens on the web page,
    // the format the collection last exported as (S33f), which prints no pages, so the PDF is chosen again.
    await userEvent.click(within(sheet).getByRole('button', { name: 'Close' }));
    await userEvent.click(open);
    sheet = screen.getByRole('dialog', { name: 'Export collection' });
    expect(((await within(sheet).findByRole('radio', { name: 'HTML, Web page' })) as HTMLInputElement).checked).toBe(true);
    await userEvent.click(within(sheet).getByRole('radio', { name: 'PDF, Formatted reader' }));
    const kept = (await within(sheet).findByRole('combobox', { name: 'Paper size' })) as HTMLSelectElement;
    expect(kept.value).toBe('a4');
    await userEvent.selectOptions(kept, 'Not chosen');
    expect(window.localStorage.getItem('frus.collections.paperSize')).toBeNull();
    click.mockRestore();
  });

  it('stops offering PDF once an export finds the server’s PDF service not answering, and says why', async () => {
    let answering = true;
    const unanswered = 'The server’s PDF service is not answering, so no PDF was made. Try again in a moment, or choose another format.';
    const fetch = server({
      [path]: detail(),
      '/api/v1/pdf': () => ({ available: answering }),
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`POST ${path}/export`]: () => {
        answering = false;
        return new ProblemAnswer(503, 'PDF_SERVICE_UNAVAILABLE', unanswered);
      },
    });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    await within(sheet).findByRole('radio', { name: 'PDF, Formatted reader' });
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export PDF' }));
    expect((await within(sheet).findByRole('alert')).textContent).toBe(unanswered);
    // Asked again at once, the server says no, and the grid is the app's less PDF, on HTML.
    await waitFor(() => expect(within(sheet).queryByRole('radio', { name: 'PDF, Formatted reader' })).toBeNull());
    expect((within(sheet).getByRole('radio', { name: 'HTML, Web page' }) as HTMLInputElement).checked).toBe(true);
    expect(fetch.mock.calls.filter(([url]) => new URL(String(url), 'http://localhost').pathname === '/api/v1/pdf')).toHaveLength(2);
  });

  it('offers no PDF while the server’s PDF service does not answer, and opens on HTML', async () => {
    server({ [path]: detail(), '/api/v1/pdf': { available: false }, [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 } });
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    const sheet = screen.getByRole('dialog', { name: 'Export collection' });
    const radios = (await within(sheet).findAllByRole('radio')) as HTMLInputElement[];
    expect(radios.map((radio) => radio.value)).toEqual(['html', 'docx', 'bibtex', 'zoteroJSON', 'fruscollection']);
    expect(radios[0]!.checked).toBe(true);
    expect(within(sheet).getByRole('button', { name: 'Export HTML' }).getAttribute('aria-disabled')).toBe('false');
  });

  it('opens on the format this browser last exported the collection as, kept once Export saves its file, as the app’s sheet does (L35, S33f)', async () => {
    URL.createObjectURL = vi.fn(() => 'blob:export');
    URL.revokeObjectURL = vi.fn();
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    // The app's key and its map, from a collection's id as the app's uuidString writes it to its format's raw value.
    const key = 'frus.collections.exportFormatById';
    const otherId = 'C0110000-0000-4000-8000-000000000009';
    window.localStorage.setItem(key, JSON.stringify({ [otherId]: 'html', [berlinId]: 'docx' }));
    const kept = () => JSON.parse(window.localStorage.getItem(key) ?? '{}') as Record<string, string>;
    let refuse = true;
    const answers = (pdf: boolean) => ({
      [path]: detail(),
      '/api/v1/pdf': { available: pdf },
      [`${path}/excerpt-check`]: { hasFailures: false, verified: 0 },
      [`POST ${path}/export`]: () =>
        refuse
          ? new ProblemAnswer(409, 'EXPORT_NOT_RENDERED', 'The export could not be rendered.')
          : new Response('@book{}', { headers: { 'content-type': 'application/x-bibtex', 'content-disposition': 'attachment; filename="Berlin.bib"' } }),
    });
    server(answers(true));
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    let sheet = screen.getByRole('dialog', { name: 'Export collection' });
    expect(((await within(sheet).findAllByRole('radio')) as HTMLInputElement[]).find((radio) => radio.checked)?.value).toBe('docx');
    // A card chosen keeps nothing, and neither does an export the server refuses.
    await userEvent.click(within(sheet).getByRole('radio', { name: 'BibTeX, Reference manager' }));
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export BibTeX' }));
    expect((await within(sheet).findByRole('alert')).textContent).toBe('The export could not be rendered.');
    expect(kept()).toEqual({ [otherId]: 'html', [berlinId]: 'docx' });
    // A file saved keeps its format for this collection alone.
    refuse = false;
    await userEvent.click(within(sheet).getByRole('button', { name: 'Export BibTeX' }));
    await waitFor(() => expect(within(sheet).getByText('Export Complete: Berlin.bib')).toBeTruthy());
    expect(kept()).toEqual({ [otherId]: 'html', [berlinId]: 'bibtex' });
    cleanup();

    server(answers(true));
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    sheet = screen.getByRole('dialog', { name: 'Export collection' });
    expect(((await within(sheet).findAllByRole('radio')) as HTMLInputElement[]).find((radio) => radio.checked)?.value).toBe('bibtex');
    cleanup();

    // A format the sheet does not offer now opens on the grid's first: PDF, kept while the PDF service answered, on HTML.
    window.localStorage.setItem(key, JSON.stringify({ [berlinId]: 'pdf' }));
    server(answers(false));
    renderAt(`/collections/${berlinId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Export…' }));
    sheet = screen.getByRole('dialog', { name: 'Export collection' });
    expect(((await within(sheet).findAllByRole('radio')) as HTMLInputElement[]).find((radio) => radio.checked)?.value).toBe('html');
    click.mockRestore();
  });
});
