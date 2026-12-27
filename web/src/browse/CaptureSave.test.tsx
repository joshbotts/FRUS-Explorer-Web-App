// Saving from Chronology and the cross-reference graph in the browser (PLAN's S34c, the app's L56 and L42): Chronology's
// This Range, its two hand-offs and its Save as Working Corpus…, which asks the server's question with Cancel and Save and
// says what the save did, or the kit's sentence in the question's place; and the graph's Save As, in its toolbar and under
// its reference list, whose Working Corpus… asks the same question and whose Archives Visit… opens the plan picker over
// the graph's documents, its line saying how much a visit of them lists before the add, and the screen's line what the
// add did after. A server that keeps no user data offers neither save.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { AnalyticsContext, ChronologyAnswer, ChronologyRow } from '../api/analytics';
import type { DocumentGraph, GraphNode } from '../api/graph';
import type { WorkingCorpus } from '../api/searchSets';
import { copy } from '../copy';
import { sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

vi.mock('../analytics/VegaChart', () => ({ VegaChart: () => <div data-testid="chart" /> }));
vi.mock('../graph/GraphCanvas', () => ({ GraphCanvas: () => <div data-testid="canvas" /> }));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
const zone = Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';

/** The requests sent to `path`, by `method`, their addresses and bodies in order. */
function requests(fetch: ReturnType<typeof stubServer>, method: string, path: string) {
  return fetch.mock.calls
    .filter(([url, init]) => (init?.method ?? 'GET') === method && new URL(String(url), 'http://localhost').pathname === path)
    .map(([url, init]) => ({ url: new URL(String(url), 'http://localhost'), body: sent(init).body }));
}

/** What the screen's line says, the live region a save's outcome is said in. */
function outcome(): string | null {
  return screen.getAllByRole('status').find((line) => line.classList.contains('capture-outcome'))?.textContent ?? null;
}

function corpus(name: string): WorkingCorpus {
  return { id: 'NEW', name, documentCount: 2, isMeaningCapture: false, truncationWarns: false };
}

describe('Chronology’s This Range (L56)', () => {
  const context: AnalyticsContext = {
    floorYear: 1861,
    corpusMaxYear: 1990,
    earliestYear: 1861,
    chronologyFrom: '1962-10-01',
    chronologyTo: '1962-10-31',
    presets: [],
    colorCounts: [6, 7, 8, 9, 10, 11, 12],
    defaultColors: 8,
    indexedVolumeCount: 2,
    subseries: [],
    topics: [],
  };

  function row(documentId: string): ChronologyRow {
    return {
      volumeId: 'frus1961-63v06',
      documentId,
      snippet: `Telegram ${documentId}`,
      volumeTitle: '1961–63, vol. VI',
      approximate: false,
      isEditorialNote: false,
      isFrontMatter: false,
    };
  }

  function answer(fields: Partial<ChronologyAnswer> = {}): ChronologyAnswer {
    return {
      from: '1962-10-01',
      to: '1962-10-31',
      ascending: true,
      granularity: 'day',
      domainFrom: '1962-10-01',
      domainTo: '1962-10-31',
      state: 'loaded',
      totalShown: 2,
      isCapped: false,
      chartShowsFullDistribution: true,
      summary: '2 documents',
      buckets: [{ key: '1962-10-16', label: 'Oct 16', date: '1962-10-16', segments: [{ seriesKey: 'frus1961-63v06', count: 2 }], total: 2 }],
      series: [{ key: 'frus1961-63v06', title: '1961–63, vol. VI', total: 2, totalPhrase: '2 documents', isOther: false }],
      colors: 8,
      groups: [{ key: '1962-10-16', label: 'October 16, 1962', count: 2, aggregate: '2 documents', rows: [row('d1'), row('d2')] }],
      table: { title: 'Chronology', columns: ['Date', 'Documents'], rows: [['Oct 16', '2']] },
      ...fields,
    };
  }

  const name = 'Chronology, Oct 1 – 31, 1962 — Dec 9, 2026 at 10:15 AM';
  const question = {
    name,
    documentCount: 2,
    sourceDescription: 'Chronology, Oct 1 – 31, 1962: every document whose dates overlap the range',
    statement: [
      'Chronology, Oct 1 – 31, 1962: every document whose dates overlap the range.',
      '2 of 2 documents indexed on this server.',
      '2 are dated inside the range.',
    ],
  };

  function server(answers: Record<string, unknown> = {}) {
    return stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/analytics/context': context,
      '/api/v1/chronology': answer(),
      '/api/v1/me/working-corpora/chronology': question,
      'POST /api/v1/me/working-corpora/chronology': corpus(name),
      '/api/v1/me/working-corpora': { total: 0, items: [] },
      ...answers,
    });
  }

  async function openRangeMenu(user: ReturnType<typeof userEvent.setup>) {
    const menu = await screen.findByRole('button', { name: 'This Range' });
    await user.click(menu);
    return within(screen.getByRole('menu', { name: 'This Range' }));
  }

  it('offers the two hand-offs and the save, asks the server’s question, and says what the save did', async () => {
    const user = userEvent.setup();
    const fetch = server();
    renderAt('/chronology?from=1962-10-01&to=1962-10-31');
    const button = await screen.findByRole('button', { name: 'This Range' });
    expect(button.getAttribute('title')).toBe('Search in the displayed date range, build a word cloud from it, or save it as a working corpus');
    const menu = await openRangeMenu(user);
    const items = menu.getAllByRole('menuitem');
    expect(items.map((item) => item.textContent)).toEqual(['Search in this range', 'Word Cloud for this range', 'Save as Working Corpus…']);
    expect(items[1]!.getAttribute('title')).toBe('Build a word cloud from the documents in the displayed date range');
    expect(items[2]!.getAttribute('title')).toBe('Save every document of the displayed date range as a working corpus');
    await user.click(items[2]!);
    const dialog = await screen.findByRole('alertdialog', { name: 'Save as Working Corpus?' });
    expect(within(dialog).getAllByRole('paragraph').map((line) => line.textContent)).toEqual(question.statement);
    // No name is asked: a screen's capture is saved under its name by rule.
    expect(within(dialog).queryByRole('textbox')).toBeNull();
    expect(within(dialog).getAllByRole('button').map((each) => each.textContent)).toEqual(['Cancel', 'Save']);
    const asked = requests(fetch, 'GET', '/api/v1/me/working-corpora/chronology')[0]!;
    expect(Object.fromEntries(asked.url.searchParams)).toEqual({ from: '1962-10-01', to: '1962-10-31', timeZone: zone });
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(outcome()).toBe(`Saved as the working corpus “${name}”`);
    const saved = requests(fetch, 'POST', '/api/v1/me/working-corpora/chronology')[0]!;
    expect(saved.url.search).toBe('?from=1962-10-01&to=1962-10-31');
    expect(saved.body).toEqual({ timeZone: zone });
    // The keyboard goes back to the menu the save was chosen from.
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'This Range' })));
  });

  it('says the legend’s filter does not narrow the save, as the server writes it, and Cancel saves nothing', async () => {
    const user = userEvent.setup();
    const filtered = { key: 'frus1961-63v06', title: '1961–63, vol. VI', banner: 'Showing 1961–63, vol. VI' };
    const fetch = server({ '/api/v1/chronology': answer({ filter: filtered }) });
    renderAt('/chronology?from=1962-10-01&to=1962-10-31&series=frus1961-63v06');
    await user.click((await openRangeMenu(user)).getByRole('menuitem', { name: 'Save as Working Corpus…' }));
    const dialog = await screen.findByRole('alertdialog', { name: 'Save as Working Corpus?' });
    expect(requests(fetch, 'GET', '/api/v1/me/working-corpora/chronology')[0]!.url.searchParams.get('legendFiltered')).toBe('true');
    await user.click(within(dialog).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(requests(fetch, 'POST', '/api/v1/me/working-corpora/chronology')).toEqual([]);
    expect(outcome()).toBe('');
  });

  it('says the kit’s sentence in the question’s place, and the save’s refusal or failure in the question', async () => {
    const user = userEvent.setup();
    const over =
      'The range cannot be saved: its first day with documents, Oct 1, 1962, holds 15,001 of them, more than the 15,000 a working corpus keeps.';
    const nothing = 'The range holds no document, so there is nothing to save.';
    let asked: unknown = { refusal: over };
    let saved: unknown = new ProblemAnswer(400, 'CAPTURE_REFUSED', nothing);
    const fetch = server({
      '/api/v1/me/working-corpora/chronology': () => asked,
      'POST /api/v1/me/working-corpora/chronology': () => saved,
    });
    renderAt('/chronology?from=1962-10-01&to=1962-10-31');
    await user.click((await openRangeMenu(user)).getByRole('menuitem', { name: 'Save as Working Corpus…' }));
    await waitFor(() => expect(outcome()).toBe(over));
    expect(screen.queryByRole('alertdialog')).toBeNull();

    // An index changed after the question: the save is refused in the kit's words, and the question stays open.
    asked = question;
    await user.click((await openRangeMenu(user)).getByRole('menuitem', { name: 'Save as Working Corpus…' }));
    const dialog = await screen.findByRole('alertdialog', { name: 'Save as Working Corpus?' });
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    expect((await within(dialog).findByRole('alert')).textContent).toBe(nothing);
    // Any other failure is the app's sentence.
    saved = new ProblemAnswer(500, 'INTERNAL', 'The store failed.');
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(within(dialog).getByRole('alert').textContent).toBe('The working corpus could not be saved.'));
    expect(requests(fetch, 'POST', '/api/v1/me/working-corpora/chronology')).toHaveLength(2);
    // But a refusal for what the reader is, which trying again won't change, says so (S39c), in the question and in its place.
    const only = 'This needs an editor.';
    saved = new ProblemAnswer(403, 'ROLE_REQUIRED', only);
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(within(dialog).getByRole('alert').textContent).toBe(only));
    // And so does one for who is signed in at the browser by now (S39a's follow-up).
    saved = new ProblemAnswer(403, 'READER_CHANGED', 'The server’s own words.');
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(within(dialog).getByRole('alert').textContent).toBe(copy.whosePage.refused));
    saved = new ProblemAnswer(403, 'ROLE_REQUIRED', only);
    await user.click(within(dialog).getByRole('button', { name: 'Cancel' }));
    asked = saved;
    await user.click((await openRangeMenu(user)).getByRole('menuitem', { name: 'Save as Working Corpus…' }));
    await waitFor(() => expect(outcome()).toBe(only));
    asked = new ProblemAnswer(500, 'INTERNAL', 'The store failed.');
    await user.click((await openRangeMenu(user)).getByRole('menuitem', { name: 'Save as Working Corpus…' }));
    await waitFor(() => expect(outcome()).toBe('The working corpus could not be saved.'));
  });

  it('offers the hand-offs alone on a server that keeps no user data', async () => {
    const user = userEvent.setup();
    server({ '/api/v1/me': { ...me, userData: false } });
    renderAt('/chronology?from=1962-10-01&to=1962-10-31');
    const menu = await openRangeMenu(user);
    expect(menu.getAllByRole('menuitem').map((item) => item.textContent)).toEqual(['Search in this range', 'Word Cloud for this range']);
  });
});

describe('the graph’s Save As (L42)', () => {
  const central = 'frus1961-63v06/d1';
  const path = '/api/v1/volumes/frus1961-63v06/documents/d1/graph';
  const saves = '/api/v1/me/volumes/frus1961-63v06/documents/d1/graph';
  const anchor = {
    document: { volumeId: 'frus1961-63v06', documentId: 'd1', displayTitle: 'Telegram to Moscow', inIndex: true },
    canonicalURL: 'https://history.state.gov/historicaldocuments/frus1961-63v06/d1',
    teiAvailable: true,
  };
  const graph: DocumentGraph = {
    volumeId: 'frus1961-63v06',
    documentId: 'd1',
    centralKey: central,
    subtitle: '1961-63 v6 · Doc 1',
    degree: 1,
    widened: false,
    layout: 'network',
    timelineEligible: false,
    hasUndownloadedSources: false,
    undownloadedCitingVolumeIds: [],
    undownloadedCitingCount: 0,
    expandedClusters: [],
    nodes: [
      {
        id: central,
        kind: 'central',
        degree: 0,
        isDownloaded: true,
        label: 'Telegram to Moscow',
        rowTitle: 'Telegram to Moscow',
        isPageNode: false,
        opens: true,
        header: 'Telegram to Moscow',
        volumeId: 'frus1961-63v06',
        documentId: 'd1',
      },
      {
        id: 'frus1961-63v06/d2',
        kind: 'inbound',
        degree: 1,
        isDownloaded: true,
        label: 'Inbound: Memorandum of Conversation',
        rowTitle: 'Memorandum of Conversation',
        isPageNode: false,
        opens: true,
        header: '2. Memorandum of Conversation',
        volumeId: 'frus1961-63v06',
        documentId: 'd2',
        documentNumber: '2',
      },
    ],
    edges: [
      {
        id: `frus1961-63v06/d2->${central}`,
        source: 'frus1961-63v06/d2',
        target: central,
        referenceType: 'footnote',
        contexts: [],
        referenceCount: 1,
        degree: 1,
      },
    ],
    referenceList: { inbound: ['frus1961-63v06/d2'], outbound: [], extended: [] },
  };
  const name = 'Cross-references of FRUS, 1961–1963, vol. VI, Doc. 1 — Dec 9, 2026 at 10:15 AM';
  const question = {
    name,
    documentCount: 2,
    sourceDescription: 'Cross-reference graph of FRUS, 1961–1963, vol. VI, Doc. 1, at one hop',
    statement: ['Cross-reference graph of FRUS, 1961–1963, vol. VI, Doc. 1, at one hop.', '2 of 2 documents indexed on this server.'],
  };
  const basis = 'from the cross-reference graph of FRUS, 1961–1963, vol. VI, Doc. 1, at one hop. On this server a visit of these documents lists 3 targets.';
  const seeds = {
    documents: [
      { volumeId: 'frus1961-63v06', documentId: 'd1' },
      { volumeId: 'frus1961-63v06', documentId: 'd2' },
    ],
    basis,
    suggestedName: 'Cross-references of FRUS, 1961–1963, vol. VI, Doc. 1',
  };
  const planId = '5E34C000-0000-4000-8000-000000000001';
  const plan = { id: planId, name: 'Berlin', displayName: 'Berlin', documentCount: 3, indexedDocumentCount: 3 };

  function server(answers: Record<string, unknown> = {}) {
    return stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/volumes/frus1961-63v06/documents/d1': anchor,
      [path]: graph,
      [`${saves}/working-corpus`]: question,
      [`POST ${saves}/working-corpus`]: corpus(name),
      [`${saves}/visit-documents`]: seeds,
      '/api/v1/me/visits': { total: 1, items: [plan] },
      [`POST /api/v1/me/visits/${planId}/documents`]: plan,
      '/api/v1/me/working-corpora': { total: 0, items: [] },
      ...answers,
    });
  }

  async function choose(user: ReturnType<typeof userEvent.setup>, menu: HTMLElement, item: string) {
    await user.click(menu);
    await user.click(within(screen.getByRole('menu', { name: 'Save As' })).getByRole('menuitem', { name: item }));
  }

  it('saves the graph’s documents as a working corpus from the toolbar, asking the server’s question first', async () => {
    const user = userEvent.setup();
    const fetch = server();
    renderAt('/graph/frus1961-63v06/d1');
    const [toolbar, list] = (await screen.findAllByRole('button', { name: 'Save As' })) as [HTMLElement, HTMLElement];
    expect(toolbar.getAttribute('title')).toBe('Save the graph’s documents as a working corpus, or add them to an Archives Visit');
    expect(list.closest('.graph-list-save-bar')).not.toBeNull();
    await user.click(toolbar);
    expect(within(screen.getByRole('menu', { name: 'Save As' })).getAllByRole('menuitem').map((item) => item.textContent)).toEqual([
      'Working Corpus…',
      'Archives Visit…',
    ]);
    await user.click(within(screen.getByRole('menu', { name: 'Save As' })).getByRole('menuitem', { name: 'Working Corpus…' }));
    const dialog = await screen.findByRole('alertdialog', { name: 'Save as Working Corpus?' });
    expect(within(dialog).getAllByRole('paragraph').map((line) => line.textContent)).toEqual(question.statement);
    const asked = requests(fetch, 'GET', `${saves}/working-corpus`)[0]!;
    const drawn = requests(fetch, 'GET', path)[0]!.url.searchParams;
    // The question asks for the graph as drawn, in the reader's zone.
    expect(Object.fromEntries(asked.url.searchParams)).toEqual({ ...Object.fromEntries(drawn), timeZone: zone });
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(outcome()).toBe(`Saved as the working corpus “${name}”`));
    const saved = requests(fetch, 'POST', `${saves}/working-corpus`)[0]!;
    expect(Object.fromEntries(saved.url.searchParams)).toEqual(Object.fromEntries(drawn));
    expect(saved.body).toEqual({ timeZone: zone });
    await waitFor(() => expect(document.activeElement).toBe(toolbar));
  });

  it('opens the plan picker over the graph’s documents, saying first what a visit of them lists, and says what the add did', async () => {
    const user = userEvent.setup();
    let settle: (value: unknown) => void = () => {};
    const held = new Promise((resolve) => {
      settle = resolve;
    });
    const fetch = server({ [`${saves}/visit-documents`]: () => held });
    renderAt('/graph/frus1961-63v06/d1');
    const list = (await screen.findAllByRole('button', { name: 'Save As' }))[1]!;
    await choose(user, list, 'Archives Visit…');
    // While the server reads what a visit lists, neither Save As is offered, and neither opens.
    await waitFor(() => expect(list.getAttribute('aria-disabled')).toBe('true'));
    for (const menu of screen.getAllByRole('button', { name: 'Save As' })) expect(menu.getAttribute('aria-disabled')).toBe('true');
    await user.click(list);
    expect(screen.queryByRole('menu', { name: 'Save As' })).toBeNull();
    settle(seeds);
    const picker = await screen.findByRole('dialog', { name: 'Add to Archives Visit' });
    expect(within(picker).getByText(`Adding 2 documents: their archival sources and unprinted references, ${basis}`)).toBeTruthy();
    expect(requests(fetch, 'GET', `${saves}/visit-documents`)[0]!.url.searchParams.get('timeZone')).toBeNull();
    await user.click(await within(picker).findByRole('button', { name: /Berlin/ }));
    await waitFor(() => expect(outcome()).toBe('Added 2 documents to “Berlin”'));
    expect(requests(fetch, 'POST', `/api/v1/me/visits/${planId}/documents`).map((each) => each.body)).toEqual([
      { documents: seeds.documents, includeSource: true, includeExternalRefs: true },
    ]);
    await waitFor(() => expect(screen.queryByRole('dialog', { name: 'Add to Archives Visit' })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(screen.getAllByRole('button', { name: 'Save As' })[1]));
  });

  it('says the kit’s sentence where a brushed range leaves no document, and offers no save without user data', async () => {
    const user = userEvent.setup();
    const empty = 'The graph has no document in the dates you’ve chosen on the timeline, so there is nothing to save.';
    const refusing = { [`${saves}/visit-documents`]: { refusal: empty, documents: [] }, [`${saves}/working-corpus`]: { refusal: empty } };
    // Each item on a screen of its own, whose line is empty until that item's route answers.
    for (const item of ['Archives Visit…', 'Working Corpus…']) {
      const fetch = server(refusing);
      renderAt('/graph/frus1961-63v06/d1');
      const toolbar = (await screen.findAllByRole('button', { name: 'Save As' }))[0]!;
      expect(outcome()).toBe('');
      await choose(user, toolbar, item);
      await waitFor(() => expect(outcome()).toBe(empty));
      const route = item === 'Archives Visit…' ? 'visit-documents' : 'working-corpus';
      expect(requests(fetch, 'GET', `${saves}/${route}`)).toHaveLength(1);
      expect(screen.queryByRole('dialog', { name: 'Add to Archives Visit' })).toBeNull();
      expect(screen.queryByRole('alertdialog')).toBeNull();
      cleanup();
    }

    server({ '/api/v1/me': { ...me, userData: false } });
    renderAt('/graph/frus1961-63v06/d1');
    await screen.findByRole('heading', { level: 2, name: 'Cites This Document' });
    expect(screen.queryByRole('button', { name: 'Save As' })).toBeNull();
  });

  it('drops a question or a visit’s documents that come back after the reader has moved to another document', async () => {
    const user = userEvent.setup();
    const answers: { question?: (value: unknown) => void; seeds?: (value: unknown) => void } = {};
    // d2's graph: d2 at its centre, which d1 cites.
    const second = 'frus1961-63v06/d2';
    const [centre, citer] = graph.nodes as [GraphNode, GraphNode];
    const other: DocumentGraph = {
      ...graph,
      documentId: 'd2',
      centralKey: second,
      nodes: [
        { ...citer, id: second, kind: 'central', degree: 0 },
        { ...centre, id: central, kind: 'inbound', degree: 1, label: 'Inbound: Telegram to Moscow' },
      ],
      edges: [{ ...graph.edges[0]!, id: `${central}->${second}`, source: central, target: second }],
      referenceList: { inbound: [central], outbound: [], extended: [] },
    };
    const fetch = server({
      [`${saves}/working-corpus`]: () => new Promise((resolve) => (answers.question = resolve)),
      [`${saves}/visit-documents`]: () => new Promise((resolve) => (answers.seeds = resolve)),
      '/api/v1/volumes/frus1961-63v06/documents/d2': { ...anchor, document: { ...anchor.document, documentId: 'd2' } },
      '/api/v1/volumes/frus1961-63v06/documents/d2/graph': other,
    });
    const { router } = renderAt('/graph/frus1961-63v06/d1');
    const toD = (documentId: string) =>
      router.navigate({ to: '/graph/$volumeId/$documentId', params: { volumeId: 'frus1961-63v06', documentId } });

    // A question asked on d1's graph, which comes back once d2's is shown, opens nothing there.
    await choose(user, (await screen.findAllByRole('button', { name: 'Save As' }))[0]!, 'Working Corpus…');
    await waitFor(() => expect(answers.question).toBeDefined());
    await toD('d2');
    await waitFor(() => expect(requests(fetch, 'GET', '/api/v1/volumes/frus1961-63v06/documents/d2/graph')).toHaveLength(1));
    // d2's saves are offered at once, the question asked of d1 no longer holding them back.
    await waitFor(() => expect(screen.getAllByRole('button', { name: 'Save As' })[0]!.getAttribute('aria-disabled')).toBeNull());
    answers.question!(question);
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(outcome()).toBe('');

    // And a visit's documents read for d1, which come back once d2's graph is shown, open no picker there.
    await toD('d1');
    await waitFor(() => expect(screen.getAllByRole('button', { name: 'Save As' })[0]!.getAttribute('aria-disabled')).toBeNull());
    await choose(user, screen.getAllByRole('button', { name: 'Save As' })[1]!, 'Archives Visit…');
    await waitFor(() => expect(answers.seeds).toBeDefined());
    await toD('d2');
    await waitFor(() => expect(screen.getAllByRole('button', { name: 'Save As' })[0]!.getAttribute('aria-disabled')).toBeNull());
    answers.seeds!(seeds);
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(screen.queryByRole('dialog', { name: 'Add to Archives Visit' })).toBeNull();
    expect(outcome()).toBe('');
  });
});
