// Archival Analytics' page (PLAN's S38a): the controls that a line names, in bold on the page and without their marks as it
// is said; the full list, which opens under any ranking with a bar and is named for what it lists before its answer comes;
// where a list to choose from stops, for everyone, and else how many it has, for a screen reader; and a library whose source
// notes name no collection, which has its sentence and nothing to list.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { ArchivalContext, CollectionsAnswer, FocusCandidates, LibraryAnswer, NetworkAnswer, UnitsAnswer } from '../api/archivalAnalytics';
import { said } from '../test/access';
import { gate } from '../test/held';
import { me } from '../test/notes';
import { type Answer, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

// A chart's place alone: what Vega draws is archivalRules.test.ts's.
vi.mock('./VegaChart', () => ({ VegaChart: ({ label }: { label: string }) => <div role="img" aria-label={label} /> }));
vi.mock('./ArchivalNetworkCanvas', () => ({ ArchivalNetworkCanvas: () => null }));

beforeEach(() => {
  vi.stubGlobal(
    'ResizeObserver',
    class {
      observe() {}
      unobserve() {}
      disconnect() {}
    },
  );
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  localStorage.clear();
});

const context: ArchivalContext = {
  modes: [
    { value: 'collections', title: 'Collections' }, { value: 'network', title: 'Network' },
    { value: 'flows', title: 'Flows' }, { value: 'yourLibrary', title: 'Your Library' },
  ],
  bands: [{ value: '1', title: '1948–1960' }, { value: '4', title: '1977–1992' }],
  defaultBand: '1',
  lenses: [{ value: 'namedCollections', title: 'Named collections' }, { value: 'centralFileClasses', title: 'Central-file classes' }],
  weights: [{ value: 'documents', title: 'Documents' }, { value: 'volumes', title: 'Volumes' }],
  measures: [{ value: 'sharedVolumes', title: 'Shared volumes' }, { value: 'sharedDocuments', title: 'Shared documents' }],
  expansions: [{ value: 'collapsed', title: 'One circle' }],
  layers: [{ value: 'betweenPrinted', title: 'Printed' }, { value: 'toUnprinted', title: 'Unprinted' }],
  directions: [{ value: 'outgoing', title: 'Outgoing' }, { value: 'incoming', title: 'Incoming' }],
  thresholds: [0.05, 0.6], defaultThreshold: 0.25, subseries: [], topics: [], administrations: [], seriesVolumeIds: [],
  indexedVolumeCount: 2, researchGuide: 'Research guide', methodPointer: 'Method',
};

const pointer = 'Far more of these source notes name a central-file number than a collection. To rank those, set **Show** to **Central-file classes**.';
const caveat = 'The ranking leaves out the Central Files cited without years, which 43 documents name. To include them, set **Central Files** to **Shown**.';
const nothing = 'There’s nothing to rank for these choices. Try another era, or change **Show** or **Count by**.';

/** The ranking a request asks for: one bar in 1948–1960, and none in 1977–1992. */
function ranking(url: URL): CollectionsAnswer {
  const lens = url.searchParams.get('lens') ?? 'namedCollections';
  const empty = url.searchParams.get('band') === '4';
  const classes = lens === 'centralFileClasses';
  const row = { id: classes ? '611.61' : 'lot:66D204', label: classes ? '611.61' : 'Presidential Correspondence: Lot 66 D 204' };
  return {
    scope: { label: 'Whole corpus', isNarrowed: false },
    band: url.searchParams.get('band') ?? '1', lens, weight: 'documents',
    weights: [{ value: 'documents', title: 'Documents', enabled: true }, { value: 'volumes', title: 'Volumes', enabled: true }],
    hidesUmbrella: true,
    denominator: { sentence: 'The volumes have 59,736 source notes.', pointer: empty ? undefined : pointer },
    ranking: {
      title: 'Top collections by era', caption: 'The caption.', empty: empty ? nothing : undefined, axisLabel: 'Documents',
      rows: empty
        ? []
        : [{ ...row, category: 'lotFile', categoryName: 'State lot files', value: 9, glossAlternates: [], accessibilityLabel: row.label, accessibilityValue: '9 documents', opens: true }],
      table: empty ? undefined : { title: 'Top collections by era', columns: ['Archival unit'], rows: [[row.label]] },
    },
    drillInHint: empty ? undefined : 'Select a bar, or a row in the full list.',
    showAllUnits: empty ? undefined : classes ? 'Show all 3 classes in this era' : 'Show the 1 collection in this era',
    caveats: empty ? [] : [caveat],
    timingPointer: 'The timing.',
  };
}

const units = (url: URL): UnitsAnswer => ({
  title: url.searchParams.get('lens') === 'centralFileClasses' ? 'All Classes' : 'All Collections',
  header: '3 units · 1948–1960', footer: 'Ranked by documents, as in the chart.',
  rows: [{ rank: '1.', id: 'lot:66D204', label: 'Presidential Correspondence: Lot 66 D 204', glossAlternates: [], value: 9, opens: true }],
});

function open(address: string, answers: Record<string, Answer> = {}) {
  stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/me/volume-scopes': { total: 0, items: [] },
    '/api/v1/analytics/archives/context': context,
    '/api/v1/analytics/archives': ranking,
    '/api/v1/analytics/archives/units': units,
    ...answers,
  });
  return renderAt(address);
}

/** The words in bold in the one paragraph that reads `text` once its marks are taken out. */
function boldIn(text: string): string[] {
  const words = text.replaceAll('**', '');
  const paragraphs = [...document.querySelectorAll('main p:not(.announcer)')].filter((each) => each.textContent === words);
  expect(paragraphs, words).toHaveLength(1);
  return [...paragraphs[0]!.querySelectorAll('strong')].map((each) => each.textContent ?? '');
}

describe('the Collections ranking', () => {
  it('sets the controls that its lines name in bold', async () => {
    open('/analytics/archives');
    await screen.findByRole('heading', { level: 2, name: 'Top collections by era' });
    expect(boldIn(pointer)).toEqual(['Show', 'Central-file classes']);
    expect(boldIn(caveat)).toEqual(['Central Files', 'Shown']);
  });

  it('says why an era has nothing to rank, in bold on the page and without the marks aloud, with no list to open', async () => {
    open('/analytics/archives');
    await screen.findByRole('button', { name: 'Show the 1 collection in this era' });
    fireEvent.change(screen.getByLabelText('Era'), { target: { value: '4' } });
    await waitFor(() => expect(said()).toBe('There’s nothing to rank for these choices. Try another era, or change Show or Count by.'));
    expect(boldIn(nothing)).toEqual(['Show', 'Count by']);
    expect(screen.queryByRole('button', { name: /^Show (all|the) / })).toBeNull();
    expect(screen.queryByText('Select a bar, or a row in the full list.')).toBeNull();
  });

  it.each([
    ['a ranking of one collection', '/analytics/archives', 'Show the 1 collection in this era', 'All Collections'],
    ['the classes', '/analytics/archives?lens=centralFileClasses', 'Show all 3 classes in this era', 'All Classes'],
  ])('opens the full list of %s, named for what it lists before its answer comes', async (_, address, button, title) => {
    const shut = gate();
    open(address, { '/api/v1/analytics/archives/units': (url: URL) => shut.opened.then(() => units(url)) });
    const showAll = await screen.findByRole('button', { name: button });
    fireEvent.click(showAll);
    const heading = await screen.findByRole('heading', { level: 3, name: title });
    expect(document.activeElement).toBe(heading);
    expect(screen.queryByText('3 units · 1948–1960')).toBeNull();
    shut.open();
    const list = await screen.findByRole('region', { name: `${title}: 3 units · 1948–1960` });
    expect(within(list).getAllByRole('listitem')).toHaveLength(1);
    // The heading the keyboard is on is the same one, under the same words.
    expect(document.activeElement).toBe(heading);
    expect(heading.textContent).toBe(title);
    fireEvent.click(screen.getByRole('button', { name: 'Done' }));
    expect(document.activeElement).toBe(showAll);
    expect(screen.queryByRole('heading', { level: 3, name: title })).toBeNull();
  });
});

describe('a focus picker', () => {
  const stops = 'The list stops at 200 collections, the ones with the most references. To find another, search for its name.';
  const candidates = (url: URL): FocusCandidates => {
    const found = ['Whitman File', 'Ann Whitman File'].map((name) => ({ id: name, name, caption: 'Eisenhower Library · 2 references' }));
    return { title: 'Focus Collection', prompt: 'Set focus collection…', candidates: found, stops: url.searchParams.get('q') ? undefined : stops };
  };
  const flows = {
    layer: 'betweenPrinted', direction: 'outgoing', intro: 'The flows.', focusCaption: 'Focus', focusValue: 'The whole series', clearFocus: 'Clear focus',
    caveats: { title: 'Measured here', lines: [] },
  };

  it('says where its list stops to everyone, and how many it has to a screen reader where it holds them all', async () => {
    open('/analytics/archives?mode=flows', { '/api/v1/analytics/archives/flows': flows, '/api/v1/analytics/archives/flows/candidates': candidates });
    fireEvent.click(await screen.findByRole('button', { name: 'Focus: The whole series' }));
    const picker = await screen.findByRole('dialog', { name: 'Focus Collection' });
    const status = within(picker).getByRole('status');
    await waitFor(() => expect(status.textContent).toBe(stops));
    expect(status.className).toBe('analytics-caption');
    fireEvent.change(within(picker).getByRole('searchbox'), { target: { value: 'whitman' } });
    // The same element says it, so that a screen reader hears the change.
    await waitFor(() => expect(status.textContent).toBe('2 collections'));
    expect(status.className).toBe('visually-hidden');
    expect(status.isConnected).toBe(true);
  });
});

describe('a network with nothing to draw', () => {
  it('names the menu to change, and the choice in it, in bold', async () => {
    const detail = 'The app matched no document to INR–NIE Files, so it has no shared documents to count. To see the 260 collections cited in two or more of the same volumes, set **Link strength** to **Shared volumes**.';
    const network: NetworkAnswer = {
      focus: { id: 'c1', name: 'INR–NIE Files', label: 'INR–NIE Files', drawnLabel: 'INR–NIE Files' },
      measure: 'sharedDocuments', usageAvailable: true, expansion: 'collapsed', threshold: 0.25, thresholdText: '25%',
      nodes: [], labels: [], sectors: [], dock: { title: '', summary: '', legend: [] }, empty: { title: 'No Links to Show', detail },
    };
    vi.stubGlobal(
      'ResizeObserver',
      class {
        readonly callback: ResizeObserverCallback;
        constructor(callback: ResizeObserverCallback) {
          this.callback = callback;
        }
        observe() {
          const entry = { contentRect: { width: 720, height: 420 } };
          queueMicrotask(() => this.callback([entry as unknown as ResizeObserverEntry], this as unknown as ResizeObserver));
        }
        unobserve() {}
        disconnect() {}
      },
    );
    open('/analytics/archives?mode=network&focus=c1&measure=sharedDocuments', { '/api/v1/analytics/archives/network': network });
    await screen.findByRole('heading', { name: 'No Links to Show' });
    expect(boldIn(detail)).toEqual(['Link strength', 'Shared volumes']);
  });
});

describe('Your Library', () => {
  const table = (title: string, rows: string[][]) => ({ title, columns: ['Archival unit', 'Documents'], rows });
  const library = (rows: LibraryAnswer['collections']['rows'], caption: string): LibraryAnswer => ({
    intro: 'These charts count **your** library: 1 source note, in 1 of the 2 volumes this server has indexed.',
    composition: { title: 'Where your documents come from', caption: 'Every note.', axisLabel: 'Documents', legendTitle: 'Provenance', items: [], table: table('Where your documents come from', [['Lot Files', '1']]) },
    bands: { title: 'Citation forms across your volumes', caption: 'By era.', xLabel: 'Era', yLabel: 'Documents', legendTitle: 'Provenance', items: [], table: table('Citation forms across your volumes', [['1961–1968', '1']]) },
    collections: { title: 'Your most-cited collections', caption, hint: 'Shows the documents.', rows, table: table('Your most-cited collections', rows.map((row) => [row.name, row.count])) },
  });

  it('lists the collections its source notes name, with their table', async () => {
    const caption = 'This is the 1 collection your source notes name.';
    open('/analytics/archives?mode=yourLibrary', {
      '/api/v1/analytics/archives/library': library([{ id: 'lot:66D204', name: 'Presidential Correspondence: Lot 66 D 204', count: '1 doc' }], caption),
    });
    expect(await screen.findByText(caption)).toBeTruthy();
    expect(screen.getByRole('link', { name: 'Presidential Correspondence: Lot 66 D 204' })).toBeTruthy();
    expect(screen.getByRole('table', { name: 'Your most-cited collections' })).toBeTruthy();
    expect(boldIn('These charts count **your** library: 1 source note, in 1 of the 2 volumes this server has indexed.')).toEqual(['your']);
  });

  it.each([
    [true, 'Preparing your index…', 'A new index is being installed; ask again in a moment.'],
    // A server that waits for an export prepares nothing.
    [false, 'The search index isn’t ready', 'This server is waiting for an export.'],
  ])('says whether an index is on its way while none is served (%s), over the server’s own sentence', async (preparing, title, why) => {
    open('/analytics/archives?mode=yourLibrary', {
      '/api/v1/analytics/archives/library': new ProblemAnswer(503, 'INDEX_NOT_READY', why, { preparing }),
    });
    const alert = await screen.findByRole('alert');
    expect(within(alert).getByRole('heading', { name: title })).toBeTruthy();
    expect(alert.textContent).toBe(`${title}${why}`);
  });

  it('says that its source notes couldn’t be read, and asks again by its button (S42b)', async () => {
    const why = 'This server couldn’t read the source notes in its index. Try again in a moment.';
    const caption = 'This is the 1 collection your source notes name.';
    let now: unknown = new ProblemAnswer(500, 'SOURCE_NOTES_UNREAD', why);
    open('/analytics/archives?mode=yourLibrary', { '/api/v1/analytics/archives/library': () => now });
    const alert = await screen.findByRole('alert');
    expect(alert.textContent).toBe(`This Chart Didn’t Load${why}Try Again`);
    const again = within(alert).getByRole('button', { name: 'Try Again' });
    again.focus();
    act(() => again.click());
    // The words stay while it is asked for, and the focus on the button; and the same words again are said.
    expect(screen.getByRole('alert')).toBe(alert);
    expect(document.activeElement).toBe(again);
    await waitFor(() => expect(said()).toBe(why));
    expect(document.activeElement).toBe(again);

    now = library([{ id: 'lot:66D204', name: 'Presidential Correspondence: Lot 66 D 204', count: '1 doc' }], caption);
    act(() => again.click());
    expect(await screen.findByText(caption)).toBeTruthy();
    expect(screen.queryByRole('alert')).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1 })));
  });

  it('has the sentence alone where they name none that the app knows', async () => {
    const caption = 'None of your volumes’ source notes names a collection the app recognizes.';
    open('/analytics/archives?mode=yourLibrary', { '/api/v1/analytics/archives/library': library([], caption) });
    expect(await screen.findByText(caption)).toBeTruthy();
    expect(screen.queryByRole('table', { name: 'Your most-cited collections' })).toBeNull();
    // The charts above it, of every source note, keep their tables.
    expect(screen.getAllByRole('table')).toHaveLength(2);
    expect(document.querySelector('.archival-library-collections')).toBeNull();
  });
});
