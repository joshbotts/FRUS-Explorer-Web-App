// Series Maps' Cross-References (PLAN's S34e) over a stubbed server: the graph drawn from the points and the links, each
// link's two ends gathered from the points, the footnotes' first; the most cited in the keyboard's list box, as the app
// names them to VoiceOver, and in the kit's table, with the line under the graph and its key; the labels asked for the
// view at rest, from the lines the browser measured and the key's, and drawn against the side their lines meet; a
// document's card from the list box, its two lists' rows each opening its own, the note for a volume the server does not
// serve, and Escape and Dismiss; a click's document by the view's tolerance, and a click on empty ground clearing the card;
// a scope's ghost and the links' states, the kit's, given to the renderer; a set's frame in the graph's own layout, asked
// for once; the most cited's CSV, and the figure asked for as the graph is seen, its height among what is sent; and a
// browser without WebGL2 given the table and a sentence, with nothing fetched to draw. jsdom has no WebGL, so the
// renderer stands in, keeping what it was given; the frame's size and the lines' are the stubbed observer's.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { SemanticMapReadingContext, SemanticMapRegions, SemanticMapRequestAnswer, SemanticMapScope } from '../api/semanticMap';
import type { SeriesGraphAnswer, SeriesGraphCard, SeriesGraphLabels } from '../api/seriesMaps';
import { hearing, said } from '../test/access';
import { framesPass, gate } from '../test/held';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { pickScope } from '../test/scope';
import { labelTail, nameLabel } from './seriesGraphRules';

const webGL2 = vi.hoisted(() => ({
  supported: false,
  draws: false,
  links: [] as { vertices: Int16Array; footnotes: number }[],
  scopes: [] as (Uint8Array | undefined)[],
  states: [] as (Uint8Array | undefined)[],
  frames: 0,
}));
vi.mock('./semanticMapRenderer', () => ({
  supportsWebGL2: () => webGL2.supported,
  SemanticMapRenderer: class {
    constructor() {
      if (!webGL2.draws) throw new Error('jsdom has no WebGL2');
    }
    setPoints() {}
    setLens() {}
    setMarkers() {}
    setScope(flags: Uint8Array | undefined) {
      webGL2.scopes.push(flags);
    }
    setLinks(vertices: Int16Array, footnotes: number) {
      webGL2.links.push({ vertices, footnotes });
    }
    setLinkStates(states: Uint8Array | undefined) {
      webGL2.states.push(states);
    }
    draw() {
      webGL2.frames += 1;
    }
    dispose() {}
    release() {}
    get maximumSide() {
      return 4096;
    }
  },
}));

const saved = vi.hoisted(() => ({ files: [] as { name: string }[] }));
vi.mock('../shell/saveFile', () => ({
  saveFile: (_file: Blob, name: string) => saved.files.push({ name }),
}));

beforeEach(() => {
  webGL2.supported = false;
  webGL2.draws = false;
  webGL2.links = [];
  webGL2.scopes = [];
  webGL2.states = [];
  webGL2.frames = 0;
  saved.files = [];
});

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const regions: SemanticMapRegions = {
  layoutIdentity: '89481b18:2026-10-15:10',
  generated: '2026-10-15',
  documentCount: 10,
  unclusteredCount: 3,
  gridExtent: 30_000,
  method: 'PCA-50 -> UMAP-2 (cosine)',
  clustering: 'HDBSCAN(min_cluster_size=250) over the 2-D embedding',
  regions: [{ id: 0, terms: ['berlin', 'soviet', 'access'], documentCount: 7, centreX: 0, centreY: 0, eraCounts: { '2': 7 } }],
};

const palette = Array.from({ length: 16 }, (_, slot) => [slot / 16, 0.5, 0.5, 0.7] as [number, number, number, number]);

const reading: SemanticMapReadingContext = {
  layoutIdentity: regions.layoutIdentity,
  lenses: [
    { id: 'cluster', name: 'Regions', legend: ['Between regions'], caption: 'Each color marks several regions, so go by the names on the map.', namesEveryColour: false, palette },
    { id: 'era', name: 'Era', legend: ['Before 1900', '1900–1944', '1945–1990', '1991–present'], namesEveryColour: true, palette },
  ],
  administrations: [{ id: 'kennedy', president: 'John F. Kennedy', mappedVolumes: 31 }],
  mappedVolumes: 553,
};

const whole: SemanticMapScope = { documentCount: 10, volumeCount: 553, mappedVolumes: 553, regions: [], inRegions: 7, betweenRegions: 3 };

/** Ten rows' places, six bytes a row as the map's points are sent: x and y, then no region. */
function places(): ArrayBuffer {
  const view = new DataView(new ArrayBuffer(10 * 6));
  for (let row = 0; row < 10; row += 1) {
    view.setInt16(row * 6, row * 100 - 500, true);
    view.setInt16(row * 6 + 2, 300 - row * 50, true);
    view.setUint16(row * 6 + 4, 0xffff, true);
  }
  return view.buffer;
}

/** Three links, the footnotes' two first: 0 cites 2 and 1 cites 2 in footnotes, and 2 cites 3 in its text. */
const pairs = [
  [0, 2],
  [1, 2],
  [2, 3],
] as const;

function links(): ArrayBuffer {
  const view = new DataView(new ArrayBuffer(pairs.length * 8));
  pairs.forEach(([citing, cited], link) => {
    view.setUint32(link * 8, citing, true);
    view.setUint32(link * 8 + 4, cited, true);
  });
  return view.buffer;
}

const answer: SeriesGraphAnswer = {
  isScoped: false,
  rowCount: 10,
  linkCount: 3,
  footnoteCount: 2,
  gridExtent: 30_000,
  summary: 'The graph draws 3 links between 4 documents. Of these links, 2 are in footnotes.',
  mostCited: [
    {
      row: 2,
      rank: 1,
      volumeId: 'frus1961-63v06',
      documentId: 'd1',
      topic: 'Kennedy-Khrushchev Exchanges',
      tag: '1961–63, VI',
      name: 'Kennedy-Khrushchev Exchanges · 1961–63, VI, Document 1',
      citedBy: 'Cited by 2 documents',
      detail: 'd1 · Cited by 2 documents',
      x: -300,
      y: 200,
    },
    {
      row: 3,
      rank: 2,
      volumeId: 'frus1969-76v12',
      documentId: 'd45',
      topic: '',
      tag: 'frus1969-76v12',
      name: 'frus1969-76v12, Document 45',
      citedBy: 'Cited by 1 document',
      detail: 'd45 · Cited by 1 document',
      x: -200,
      y: 150,
    },
  ],
  table: {
    title: 'The series’ most-cited documents',
    columns: ['Rank', 'Document', 'Cited by'],
    rows: [
      ['1', 'Kennedy-Khrushchev Exchanges · 1961–63, VI, Document 1', '2'],
      ['2', 'frus1969-76v12, Document 45', '1'],
    ],
  },
  markers: [],
};

const card: SeriesGraphCard = {
  row: 2,
  volumeId: 'frus1961-63v06',
  documentId: 'd1',
  topic: 'Kennedy-Khrushchev Exchanges',
  tag: '1961–63, VI',
  headline: 'Foreign Relations, 1961–1963, Volume VI, Document 1',
  served: true,
  x: -300,
  y: 200,
  citesLine: 'Cites 1 document',
  cites: [{ row: 3, kind: 'text', volumeId: 'frus1969-76v12', documentId: 'd45', topic: '', tag: 'frus1969-76v12' }],
  citedByLine: 'Cited by 2 documents',
  citedBy: [
    { row: 0, kind: 'footnote', volumeId: 'frus1958-60v10p1', documentId: 'd7', topic: 'Eastern Europe; Soviet Union; Cyprus', tag: '1958–60, X, Part 1' },
    { row: 1, kind: 'footnote', volumeId: 'frus1958-60v10p1', documentId: 'd9', topic: 'Eastern Europe; Soviet Union; Cyprus', tag: '1958–60, X, Part 1' },
  ],
};

const unserved: SeriesGraphCard = {
  row: 3,
  volumeId: 'frus1969-76v12',
  documentId: 'd45',
  topic: '',
  tag: 'frus1969-76v12',
  headline: 'frus1969-76v12, Document 45',
  served: false,
  x: -200,
  y: 150,
  citesLine: 'Cites 0 documents',
  cites: [],
  citedByLine: 'Cited by 1 document',
  citedBy: [{ row: 2, kind: 'text', volumeId: 'frus1961-63v06', documentId: 'd1', topic: 'Kennedy-Khrushchev Exchanges', tag: '1961–63, VI' }],
};

/** What a link to the most cited is answered (S42b): its point, whose row the graph shares, and the reveal's camera on the map. */
const linked: SemanticMapRequestAnswer = {
  lens: 'cluster',
  reveal: {
    key: 'frus1961-63v06/d1',
    revealed: true,
    point: { row: 2, volumeId: 'frus1961-63v06', documentId: 'd1', x: 120, y: 210, headline: 'Foreign Relations, 1961–1963, Volume VI · d1', ids: 'frus1961-63v06 · d1', volumeName: 'FRUS, 1961–1963, vol. VI', served: true },
    camera: { x: 120, y: 210, halfExtent: 900 },
    day: '1960-11-09',
  },
};

const octets = (body: ArrayBuffer | Uint8Array<ArrayBuffer>, tag?: string) =>
  new Response(body, { headers: { 'content-type': 'application/octet-stream', ...(tag ? { ETag: tag } : {}) } });

/** A server serving the map's reading and the Cross-References, with the answers given beside them. */
function serve(more: Record<string, unknown> = {}) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/semantic/map/regions': regions,
    '/api/v1/semantic/map/reading': reading,
    '/api/v1/semantic/map/scope': whole,
    '/api/v1/semantic/map/lens': () => octets(new Uint8Array(10)),
    '/api/v1/semantic/series': {
      chronologySource: 'Each document is on the day the editors dated it, if that’s a single day from 1860 on.',
      graphSource: 'Each line joins a document to another that it cites, where the citation is a link in the published volume. A citation printed without a link isn’t drawn.',
    },
    '/api/v1/semantic/series/graph': answer,
    '/api/v1/semantic/series/graph/points': () => octets(places()),
    '/api/v1/semantic/series/graph/links': () => octets(links()),
    '/api/v1/semantic/series/graph/card': (url: URL) => (url.searchParams.get('row') === '3' ? unserved : card),
    ...more,
  });
}

function asked(server: ReturnType<typeof serve>, path: string): URL[] {
  return server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).filter((url) => url.pathname === path);
}

/** A browser whose WebGL2 draws, as far as the page can tell: the renderer stands in, and nothing has a size. */
function drawing() {
  webGL2.supported = true;
  webGL2.draws = true;
  vi.stubGlobal(
    'ResizeObserver',
    class {
      observe() {}
      disconnect() {}
    },
  );
}

/** Characters' width in a measured line, in CSS pixels, and a line's height: the stubbed layout's. */
const characterWidth = 6;
const lineHeight = 13;

/**
 * A browser that draws, with a frame of `width` by `height` CSS pixels at one device pixel a pixel, whose lines measure
 * `characterWidth` a character and `lineHeight` tall: each observed element is reported once, as it is observed.
 */
function sized(width = 800, height = 600) {
  drawing();
  vi.stubGlobal(
    'ResizeObserver',
    class {
      readonly callback: ResizeObserverCallback;
      constructor(callback: ResizeObserverCallback) {
        this.callback = callback;
      }
      observe(target: Element) {
        const entry = { target, contentRect: { width, height }, devicePixelContentBoxSize: [{ inlineSize: width, blockSize: height }] };
        queueMicrotask(() => this.callback([entry as unknown as ResizeObserverEntry], this as unknown as ResizeObserver));
      }
      disconnect() {}
    },
  );
  vi.spyOn(Element.prototype, 'getBoundingClientRect').mockImplementation(function (this: Element) {
    if (this.hasAttribute('data-line')) return new DOMRect(0, 0, (this.textContent ?? '').length * characterWidth, lineHeight);
    return new DOMRect(0, 0, width, height);
  });
}

/** The graph's frame, once it is drawn. */
async function graphFrame(): Promise<HTMLElement> {
  await screen.findByRole('listbox', { name: 'Cross-reference graph' });
  return document.querySelector('.series-graph-frame') as HTMLElement;
}

describe('Series Maps’ Cross-References', () => {
  it('draws the graph from the points and the links, its most cited in the list box and the table, with its line and key', async () => {
    drawing();
    serve();
    renderAt('/analytics/semantic?show=crossReferences');
    const frame = await graphFrame();
    // Each link's two ends gathered from the points, four int16 a link, the footnotes' two first.
    await waitFor(() => expect(webGL2.links.length).toBeGreaterThan(0));
    const given = webGL2.links.at(-1)!;
    expect(given.footnotes).toBe(2);
    const place = (row: number) => [row * 100 - 500, 300 - row * 50];
    expect([...given.vertices]).toEqual(pairs.flatMap(([citing, cited]) => [...place(citing), ...place(cited)]));
    expect(frame.getAttribute('data-links')).toBe('3');
    expect(frame.getAttribute('data-ghost')).toBe('whole');
    // The list box names each document as the app names it to VoiceOver: its name, then its count.
    const keys = screen.getByRole('listbox', { name: 'Cross-reference graph' });
    expect(within(keys).getAllByRole('option').map((option) => option.textContent)).toEqual([
      'Kennedy-Khrushchev Exchanges · 1961–63, VI, Document 1. Cited by 2 documents',
      'frus1969-76v12, Document 45. Cited by 1 document',
    ]);
    expect(keys.getAttribute('aria-describedby')).toBeTruthy();
    expect(screen.getByText(/^With the graph focused, Up and Down move between its most-cited documents/)).toBeTruthy();
    const table = screen.getByRole('table', { name: 'The series’ most-cited documents' });
    expect(within(table).getAllByRole('row').map((row) => [...row.querySelectorAll('th, td')].map((cell) => cell.textContent))).toEqual([
      ['Rank', 'Document', 'Cited by'],
      ['1', 'Kennedy-Khrushchev Exchanges · 1961–63, VI, Document 1', '2'],
      ['2', 'frus1969-76v12, Document 45', '1'],
    ]);
    expect(screen.getByText('The graph draws 3 links between 4 documents. Of these links, 2 are in footnotes.')).toBeTruthy();
    expect(screen.getByText('In a footnote')).toBeTruthy();
    expect(screen.getByText('In an editorial note or other text')).toBeTruthy();
    expect(screen.getByRole('heading', { level: 2, name: 'The entire series’ cross-references' })).toBeTruthy();
  });

  it('asks for the labels of the view at rest from the lines measured, and draws them against the side their lines meet', async () => {
    sized();
    const labels: SeriesGraphLabels = {
      labels: [
        { ranks: [1], rows: [2], anchors: [[300, 200]], frame: { x: 316, y: 187, width: 180, height: 26 }, leaderEnd: [316, 200] },
        { ranks: [2], rows: [3], anchors: [[320, 210]], frame: { x: 250, y: 160, width: 140, height: 26 } },
      ],
      key: { x: 12, y: 12, width: 238, height: 46 },
    } as unknown as SeriesGraphLabels;
    const server = serve({ '/api/v1/semantic/series/graph/labels': labels });
    renderAt('/analytics/semantic?show=crossReferences');
    const frame = await graphFrame();
    await waitFor(() => expect(frame.getAttribute('data-labels')).toBe('2'));
    expect(frame.getAttribute('data-ranks')).toBe('1 2');
    expect(frame.getAttribute('data-names')).toBe('laid-out');
    // The view at rest, the whole graph, and each named document's two lines and the key's, as the browser measured them.
    const ask = asked(server, '/api/v1/semantic/series/graph/labels').at(-1)!;
    expect(['x', 'y', 'halfExtent', 'width', 'height'].map((name) => ask.searchParams.get(name))).toEqual(['0', '0', '30000', '800', '600']);
    expect(ask.searchParams.get('rows')).toBe('2,3');
    const measured = (text: string) => [text.length * characterWidth, lineHeight];
    expect(ask.searchParams.get('lines')).toBe(
      [
        ...measured(nameLabel('Kennedy-Khrushchev Exchanges', '1961–63, VI')),
        ...measured('d1 · Cited by 2 documents'),
        ...measured(nameLabel('', 'frus1969-76v12')),
        ...measured('d45 · Cited by 1 document'),
      ].join(','),
    );
    expect(ask.searchParams.get('key')).toBe([...measured('In a footnote'), ...measured('In an editorial note or other text')].join(','));
    // A label beside its document against the side its line meets, one above its document centred; each name's topic
    // and its tag apart, over its id and count.
    const drawn = [...frame.querySelectorAll('.series-graph-label')];
    expect(drawn.map((label) => label.className)).toEqual(['series-graph-label is-leading', 'series-graph-label is-center']);
    expect(drawn[0]?.querySelector('.series-graph-topic')?.textContent).toBe('Kennedy-Khrushchev Exchanges');
    expect(drawn[0]?.querySelector('.series-graph-tail')?.textContent).toBe(' · 1961–63, VI');
    expect(drawn[0]?.querySelector('.series-graph-detail')?.textContent).toBe('d1 · Cited by 2 documents');
    expect(drawn[1]?.querySelector('.series-graph-topic')).toBeNull();
    expect(drawn[1]?.querySelector('.series-graph-tail')?.textContent).toBe('frus1969-76v12');
    expect(frame.querySelectorAll('.series-graph-leaders line')).toHaveLength(1);
    expect(frame.querySelectorAll('.series-graph-leaders circle')).toHaveLength(2);
  });

  it('opens a document’s card from the list box, each of its lists’ rows opening its own, and closes it by Escape or Dismiss', async () => {
    drawing();
    const server = serve();
    renderAt('/analytics/semantic?show=crossReferences');
    await graphFrame();
    const keys = screen.getByRole('listbox', { name: 'Cross-reference graph' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const shown = await screen.findByRole('region', { name: 'Foreign Relations, 1961–1963, Volume VI, Document 1' });
    expect(asked(server, '/api/v1/semantic/series/graph/card')[0]?.searchParams.get('row')).toBe('2');
    expect(within(shown).getByText('frus1961-63v06 · d1')).toBeTruthy();
    expect(within(shown).getByRole('link', { name: 'Open Document' }).getAttribute('href')).toBe('/doc/frus1961-63v06/d1');
    expect(within(shown).getByRole('link', { name: 'Cross-Reference Graph' }).getAttribute('href')).toBe('/graph/frus1961-63v06/d1');
    expect(within(shown).queryByText(/^This volume is not on this server/)).toBeNull();
    expect(within(shown).getAllByRole('heading', { level: 3 }).map((heading) => heading.textContent)).toEqual(['Cites 1 document', 'Cited by 2 documents']);
    const cites = within(shown).getByRole('list', { name: 'Cites 1 document' });
    expect(within(cites).getAllByRole('button').map((row) => row.getAttribute('aria-label'))).toEqual([
      `${nameLabel('', labelTail('frus1969-76v12', 'd45'))}, In an editorial note or other text`,
    ]);
    const citedBy = within(shown).getByRole('list', { name: 'Cited by 2 documents' });
    expect(within(citedBy).getAllByRole('button').map((row) => row.getAttribute('aria-label'))).toEqual([
      'Eastern Europe; Soviet Union; Cyprus · 1958–60, X, Part 1 · d7, In a footnote',
      'Eastern Europe; Soviet Union; Cyprus · 1958–60, X, Part 1 · d9, In a footnote',
    ]);
    // A row of a list opens its document's card, whose heading takes the focus; a volume the server does not serve is said.
    fireEvent.click(within(cites).getByRole('button'));
    const next = await screen.findByRole('region', { name: 'frus1969-76v12, Document 45' });
    await waitFor(() => expect(document.activeElement).toBe(within(next).getByRole('heading', { level: 2 })));
    expect(within(next).queryByRole('link', { name: 'Open Document' })).toBeNull();
    expect(
      within(next).getByText('This volume is not on this server, so its cross-reference graph shows only the documents in other volumes that cite it.'),
    ).toBeTruthy();
    expect(within(next).queryByRole('list', { name: 'Cites 0 documents' })).toBeNull();
    // Escape on the graph closes the card; Down and Enter open the second most cited's; Dismiss closes it, back to the graph.
    keys.focus();
    fireEvent.keyDown(keys, { key: 'Escape' });
    await waitFor(() => expect(screen.queryByRole('region', { name: 'frus1969-76v12, Document 45' })).toBeNull());
    fireEvent.keyDown(keys, { key: 'ArrowDown' });
    fireEvent.keyDown(keys, { key: 'Enter' });
    const second = await screen.findByRole('region', { name: 'frus1969-76v12, Document 45' });
    expect(asked(server, '/api/v1/semantic/series/graph/card').map((url) => url.searchParams.get('row'))).toEqual(['2', '3']);
    fireEvent.click(within(second).getByRole('button', { name: 'Dismiss' }));
    expect(screen.queryByRole('region', { name: 'frus1969-76v12, Document 45' })).toBeNull();
    expect(document.activeElement).toBe(keys);
  });

  it('leaves the keyboard where the reader is, gone on before a row’s card comes, and says that it has (S36c)', async () => {
    drawing();
    const coming = gate();
    serve({ '/api/v1/semantic/series/graph/card': (url: URL) => (url.searchParams.get('row') === '3' ? coming.opened.then(() => unserved) : card) });
    renderAt('/analytics/semantic?show=crossReferences');
    await graphFrame();
    const keys = screen.getByRole('listbox', { name: 'Cross-reference graph' });
    keys.focus();
    fireEvent.keyDown(keys, { key: 'Enter' });
    const shown = await screen.findByRole('region', { name: 'Foreign Relations, 1961–1963, Volume VI, Document 1' });
    const row = within(within(shown).getByRole('list', { name: 'Cites 1 document' })).getByRole('button');
    row.focus();
    fireEvent.click(row);
    keys.focus();
    coming.open();
    expect(await screen.findByRole('region', { name: 'frus1969-76v12, Document 45' })).toBeTruthy();
    await waitFor(() => expect(said()).toBe('frus1969-76v12, Document 45. Its card is open after the map.'));
    expect(document.activeElement).toBe(keys);
  });

  it('gives the next card’s heading the keyboard from another row of the card that goes, and says no card to a reader who has left the graph (S36c)', async () => {
    drawing();
    for (const left of [false, true]) {
      const coming = gate();
      serve({ '/api/v1/semantic/series/graph/card': (url: URL) => (url.searchParams.get('row') === '3' ? coming.opened.then(() => unserved) : card) });
      const { router } = renderAt('/analytics/semantic?show=crossReferences');
      await graphFrame();
      const keys = screen.getByRole('listbox', { name: 'Cross-reference graph' });
      keys.focus();
      fireEvent.keyDown(keys, { key: 'Enter' });
      const shown = within(await screen.findByRole('region', { name: 'Foreign Relations, 1961–1963, Volume VI, Document 1' }));
      await waitFor(() => expect(said()).toMatch(/^Foreign Relations, 1961–1963, Volume VI, Document 1\./));
      const heard = hearing();
      if (left) {
        // From the list box, whose card is said once it has come.
        fireEvent.keyDown(keys, { key: 'ArrowDown' });
        fireEvent.keyDown(keys, { key: 'Enter' });
        await act(() => router.navigate({ to: '/search' }));
        expect(screen.queryByRole('listbox', { name: 'Cross-reference graph' })).toBeNull();
      } else {
        const row = within(shown.getByRole('list', { name: 'Cites 1 document' })).getByRole('button');
        row.focus();
        fireEvent.click(row);
        within(shown.getByRole('list', { name: 'Cited by 2 documents' })).getAllByRole('button')[1]!.focus();
      }
      coming.open();
      if (!left) {
        const next = await screen.findByRole('region', { name: 'frus1969-76v12, Document 45' });
        await waitFor(() => expect(document.activeElement).toBe(within(next).getByRole('heading', { level: 2 })));
      }
      await framesPass();
      expect(heard.filter((line) => line.includes('Its card is open'))).toEqual([]);
      cleanup();
    }
  });

  it('opens the card of the document under a click, within the view’s tolerance, and a click on empty ground clears it', async () => {
    sized();
    // jsdom captures no pointer.
    Object.defineProperty(HTMLElement.prototype, 'setPointerCapture', { value: () => undefined, configurable: true, writable: true });
    let found = true;
    const server = serve({ '/api/v1/semantic/series/graph/pick': () => (found ? { card } : {}) });
    renderAt('/analytics/semantic?show=crossReferences');
    const frame = await graphFrame();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBeTruthy());
    const click = (x: number, y: number) => {
      fireEvent.pointerDown(frame, { pointerId: 1, pointerType: 'mouse', button: 0, buttons: 1, clientX: x, clientY: y });
      fireEvent.pointerUp(frame, { pointerId: 1, pointerType: 'mouse', button: 0, clientX: x, clientY: y });
      fireEvent.click(frame, { button: 0, clientX: x, clientY: y });
    };
    click(400, 300);
    expect(await screen.findByRole('region', { name: 'Foreign Relations, 1961–1963, Volume VI, Document 1' })).toBeTruthy();
    const pick = asked(server, '/api/v1/semantic/series/graph/pick')[0]!;
    expect([pick.searchParams.get('x'), pick.searchParams.get('y')].map(Number)).toEqual([0, 0]);
    expect(Number(pick.searchParams.get('tolerance'))).toBeGreaterThan(0);
    await waitFor(() => expect(frame.getAttribute('data-selected')).toBe('2'));
    expect(frame.querySelector('.semantic-map-marker')).not.toBeNull();
    found = false;
    click(10, 590);
    await waitFor(() => expect(screen.queryByRole('region', { name: 'Foreign Relations, 1961–1963, Volume VI, Document 1' })).toBeNull());
    expect(frame.getAttribute('data-selected')).toBeNull();
  });

  it('ghosts a scope by the kit’s flags and each link’s state, the answer’s by their tag', async () => {
    drawing();
    const scoped: SeriesGraphAnswer = { ...answer, isScoped: true, scopeTag: '"scope-1"', markers: [2, 3] };
    // The rows' and the links' counts, then a flag a row, 0 in scope, then a state a link: leaving, entering, in scope.
    const bytes = new Uint8Array([10, 0, 0, 0, 3, 0, 0, 0, ...[1, 1, 0, 0, 1, 1, 1, 1, 1, 1], 1, 2, 0]);
    const server = serve({
      '/api/v1/semantic/series/graph': (url: URL) => (url.searchParams.has('volume') ? scoped : answer),
      '/api/v1/semantic/series/graph/scope': () => octets(bytes.slice(), '"scope-1"'),
    });
    renderAt('/analytics/semantic?show=crossReferences&volume=frus1961-63v06');
    const frame = await graphFrame();
    await waitFor(() => expect(frame.getAttribute('data-ghost')).toBe('scoped'));
    expect(asked(server, '/api/v1/semantic/series/graph/scope')[0]?.searchParams.get('volume')).toBe('frus1961-63v06');
    await waitFor(() => expect(webGL2.states.at(-1)).toBeDefined());
    expect([...webGL2.scopes.at(-1)!]).toEqual([1, 1, 0, 0, 1, 1, 1, 1, 1, 1]);
    // A state for each end of a link: the renderer reads its vertex's.
    expect([...webGL2.states.at(-1)!]).toEqual([1, 1, 2, 2, 0, 0]);
    expect(frame.getAttribute('data-markers')).toBe('2');
  });

  it('frames a set the address names in the graph’s own layout, once, when the graph is drawn under it', async () => {
    sized();
    const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
    const tag = '6F9619FF-8B86-D011-B42D-00C04FC964FF';
    const scoped: SeriesGraphAnswer = { ...answer, isScoped: true, scopeTag: '"scope-1"' };
    const bytes = new Uint8Array([10, 0, 0, 0, 3, 0, 0, 0, ...[1, 1, 0, 0, 1, 1, 1, 1, 1, 1], 1, 2, 0]);
    const server = serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': { tags: [{ id: tag, name: 'Berlin' }], collections: [], workingCorpora: [], savedSearches: [] },
      '/api/v1/semantic/series/graph': scoped,
      '/api/v1/semantic/series/graph/scope': () => octets(bytes.slice(), '"scope-1"'),
      '/api/v1/semantic/series/graph/frame': { camera: { x: 120, y: 210, halfExtent: 5_000 } },
    });
    renderAt(`/analytics/semantic?show=crossReferences&scopeRecord=tag%3A${tag}&scopeLabel=Berlin`);
    const frame = await graphFrame();
    // Six times the whole graph's magnification, about the set's documents.
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('6.000 120 210'));
    expect(frame.getAttribute('data-scope')).toBe(`set:tag:${tag}`);
    const framed = asked(server, '/api/v1/semantic/series/graph/frame');
    expect(framed).toHaveLength(1);
    expect([framed[0]?.searchParams.get('scopeRecord'), framed[0]?.searchParams.get('scopeLabel')]).toEqual([`tag:${tag}`, 'Berlin']);
    // Paid, the frame is not asked for again as the graph moves.
    const keys = screen.getByRole('listbox', { name: 'Cross-reference graph' });
    fireEvent.keyDown(keys, { key: '0' });
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('1.000 0 0'));
    expect(asked(server, '/api/v1/semantic/series/graph/frame')).toHaveLength(1);
  });

  it('keeps a set’s frame for the graph shown again, until a move or another scope lets it go', async () => {
    sized();
    const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
    const tag = '6F9619FF-8B86-D011-B42D-00C04FC964FF';
    const scoped: SeriesGraphAnswer = { ...answer, isScoped: true, scopeTag: '"scope-1"' };
    const bytes = new Uint8Array([10, 0, 0, 0, 3, 0, 0, 0, ...[1, 1, 0, 0, 1, 1, 1, 1, 1, 1], 1, 2, 0]);
    const server = serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': { tags: [{ id: tag, name: 'Berlin' }], collections: [], workingCorpora: [], savedSearches: [] },
      '/api/v1/semantic/series/graph': scoped,
      '/api/v1/semantic/series/graph/scope': () => octets(bytes.slice(), '"scope-1"'),
      '/api/v1/semantic/series/graph/frame': { camera: { x: 120, y: 210, halfExtent: 5_000 } },
    });
    renderAt(`/analytics/semantic?show=crossReferences&scopeRecord=tag%3A${tag}&scopeLabel=Berlin`);
    const show = await screen.findByRole('group', { name: 'Show' });
    const showAgain = async () => {
      fireEvent.click(within(show).getByRole('radio', { name: 'Timeline' }));
      await waitFor(() => expect(document.querySelector('.series-graph-frame')).toBeNull());
      fireEvent.click(within(show).getByRole('radio', { name: 'Cross-References' }));
      return graphFrame();
    };
    let frame = await graphFrame();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('6.000 120 210'));
    // Shown again before any move, the graph opens on the set's frame, where the reader left it, and asks for it no more.
    frame = await showAgain();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('6.000 120 210'));
    expect(asked(server, '/api/v1/semantic/series/graph/frame')).toHaveLength(1);
    // Another scope lets the frame go: shown again, the graph opens whole, as the app's `dropScopeFrame` leaves it.
    pickScope('Analysis scope', 'administration:kennedy');
    await waitFor(() => expect(frame.getAttribute('data-scope')).toBe('administration:kennedy'));
    frame = await showAgain();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('1.000 0 0'));
    // The set chosen again is owed its frame again, and a move lets that go too.
    pickScope('Analysis scope', `set:tag:${tag}`);
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('6.000 120 210'));
    expect(asked(server, '/api/v1/semantic/series/graph/frame')).toHaveLength(2);
    fireEvent.keyDown(screen.getByRole('listbox', { name: 'Cross-reference graph' }), { key: '0' });
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('1.000 0 0'));
    frame = await showAgain();
    await waitFor(() => expect(frame.getAttribute('data-scope')).toBe(`set:tag:${tag}`));
    expect(frame.getAttribute('data-view')).toBe('1.000 0 0');
  });

  it('opens on a link’s document, ringed, with its card and the camera brought to it, and keeps it while another map is shown (S42b)', async () => {
    sized();
    const server = serve({ '/api/v1/semantic/map/request': linked });
    const heard = hearing();
    renderAt('/analytics/semantic?show=crossReferences&document=frus1961-63v06%2Fd1');
    let frame = await graphFrame();
    expect(await screen.findByRole('region', { name: card.headline })).toBeTruthy();
    // At the reveal's own extent, about the document's place in the graph's layout, not the map's.
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('33.333 -300 200'));
    const opened = `${card.headline}. Its card is open after the map.`;
    await waitFor(() => expect(heard).toEqual([opened]));
    const showAgain = async () => {
      const show = within(screen.getByRole('group', { name: 'Show' }));
      fireEvent.click(show.getByRole('radio', { name: 'Timeline' }));
      await waitFor(() => expect(document.querySelector('.series-graph-frame')).toBeNull());
      fireEvent.click(show.getByRole('radio', { name: 'Cross-References' }));
      return graphFrame();
    };
    frame = await showAgain();
    expect(screen.getByRole('region', { name: card.headline })).toBeTruthy();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('33.333 -300 200'));
    // A move of the graph lets the place go, and the document stays.
    fireEvent.keyDown(screen.getByRole('listbox', { name: 'Cross-reference graph' }), { key: '0' });
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('1.000 0 0'));
    frame = await showAgain();
    expect(screen.getByRole('region', { name: card.headline })).toBeTruthy();
    await framesPass();
    expect(frame.getAttribute('data-view')).toBe('1.000 0 0');
    expect(heard).toEqual([opened]);
    expect(asked(server, '/api/v1/semantic/map/request')).toHaveLength(1);
    expect(asked(server, '/api/v1/semantic/series/graph/card').map((url) => url.searchParams.get('row'))).toEqual(['2']);
  });

  it.each(['the link', 'its document’s card'])('keeps the document the reader opens before %s has come (S42b)', async (late) => {
    sized();
    const coming = gate();
    const answers: Promise<unknown>[] = [];
    const held = <Answer,>(answer: Answer) => {
      const answered = coming.opened.then(() => answer);
      answers.push(answered);
      return answered;
    };
    serve({
      '/api/v1/semantic/map/request': () => (late === 'the link' ? held(linked) : linked),
      '/api/v1/semantic/series/graph/card': (url: URL) => (url.searchParams.get('row') === '3' ? unserved : late === 'the link' ? card : held(card)),
    });
    renderAt('/analytics/semantic?show=crossReferences&document=frus1961-63v06%2Fd1');
    const frame = await graphFrame();
    await waitFor(() => expect(answers).toHaveLength(1));
    const keys = screen.getByRole('listbox', { name: 'Cross-reference graph' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'ArrowDown' });
    fireEvent.keyDown(keys, { key: 'Enter' });
    expect(await screen.findByRole('region', { name: unserved.headline })).toBeTruthy();
    coming.open();
    await Promise.all(answers);
    await framesPass();
    expect(screen.getByRole('region', { name: unserved.headline })).toBeTruthy();
    expect(screen.queryByRole('region', { name: card.headline })).toBeNull();
    expect(frame.getAttribute('data-view')).toBe('1.000 0 0');
  });

  it('says a link could not be read until the reader opens a document of their own (S42b)', async () => {
    sized();
    const failed = 'The document could not be placed: a test.';
    serve({
      '/api/v1/semantic/map/request': new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', failed),
      '/api/v1/semantic/series/graph/card': unserved,
    });
    renderAt('/analytics/semantic?show=crossReferences&document=frus1961-63v06%2Fd1');
    await graphFrame();
    expect(await screen.findByText(failed)).toBeTruthy();
    const keys = screen.getByRole('listbox', { name: 'Cross-reference graph' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'ArrowDown' });
    fireEvent.keyDown(keys, { key: 'Enter' });
    expect(await screen.findByRole('region', { name: unserved.headline })).toBeTruthy();
    expect(screen.queryByText(failed)).toBeNull();
  });

  it('shows a link’s document in place of the frame of the set it is opened under (S42b)', async () => {
    sized();
    const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
    const tag = '6F9619FF-8B86-D011-B42D-00C04FC964FF';
    const bytes = new Uint8Array([10, 0, 0, 0, 3, 0, 0, 0, ...[1, 1, 0, 0, 1, 1, 1, 1, 1, 1], 1, 2, 0]);
    const framed = gate();
    const frames: Promise<unknown>[] = [];
    serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': { tags: [{ id: tag, name: 'Berlin' }], collections: [], workingCorpora: [], savedSearches: [] },
      '/api/v1/semantic/map/request': linked,
      '/api/v1/semantic/series/graph': { ...answer, isScoped: true, scopeTag: '"scope-1"' },
      '/api/v1/semantic/series/graph/scope': () => octets(bytes.slice(), '"scope-1"'),
      '/api/v1/semantic/series/graph/frame': () => {
        const paid = framed.opened.then(() => ({ camera: { x: 120, y: 210, halfExtent: 5_000 } }));
        frames.push(paid);
        return paid;
      },
    });
    renderAt(`/analytics/semantic?show=crossReferences&scopeRecord=tag%3A${tag}&scopeLabel=Berlin&document=frus1961-63v06%2Fd1`);
    const frame = await graphFrame();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('33.333 -300 200'));
    framed.open();
    await Promise.all(frames);
    await framesPass();
    expect(frame.getAttribute('data-view')).toBe('33.333 -300 200');
    expect(screen.getByRole('region', { name: card.headline })).toBeTruthy();
  });

  it('says so when a scope’s bytes are not the graph’s', async () => {
    drawing();
    const scoped: SeriesGraphAnswer = { ...answer, isScoped: true, scopeTag: '"scope-1"' };
    serve({
      '/api/v1/semantic/series/graph': scoped,
      // Nine rows, where the graph has ten.
      '/api/v1/semantic/series/graph/scope': () => octets(new Uint8Array([9, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]), '"scope-1"'),
    });
    renderAt('/analytics/semantic?show=crossReferences&volume=frus1961-63v06');
    expect(await screen.findByText('The graph’s scope couldn’t be read.')).toBeTruthy();
    expect(screen.queryByRole('listbox', { name: 'Cross-reference graph' })).toBeNull();
  });

  it('exports the most cited as the shown map’s CSV, under the scope with the lens drawn', async () => {
    drawing();
    const server = serve({
      // Regions' slots never come, so Era stays drawn once the address has moved on to Regions.
      '/api/v1/semantic/map/lens': (url: URL) => (url.searchParams.get('lens') === 'cluster' ? new Promise(() => {}) : octets(new Uint8Array(10))),
      '/api/v1/semantic/series/graph/export': () =>
        new Response('Rank,Document,Cited by\n', {
          headers: { 'content-type': 'text/csv', 'content-disposition': 'attachment; filename="FRUS-Analytics-The-series-cross-references.csv"' },
        }),
    });
    const { router } = renderAt('/analytics/semantic?show=crossReferences&lens=era');
    const frame = await graphFrame();
    await waitFor(() => expect(frame.getAttribute('data-lens')).toBe('era'));
    fireEvent.change(screen.getByRole('combobox', { name: 'Color by' }), { target: { value: 'cluster' } });
    await waitFor(() => expect(router.state.location.search).not.toHaveProperty('lens'));
    expect(frame.getAttribute('data-lens')).toBe('era');
    fireEvent.click(screen.getByRole('button', { name: 'Export map data' }));
    expect(await screen.findByRole('menuitem', { name: 'Figure (PNG)…' })).toBeTruthy();
    fireEvent.click(screen.getByRole('menuitem', { name: 'Chart data (CSV)…' }));
    await waitFor(() => expect(saved.files).toEqual([{ name: 'FRUS-Analytics-The-series-cross-references.csv' }]));
    const csv = asked(server, '/api/v1/semantic/series/graph/export')[0];
    expect(csv?.searchParams.get('lens')).toBe('era');
    expect(csv?.searchParams.get('timeZone')).toBeTruthy();
  });

  it('asks for the figure of the graph as it is seen: its camera, its height, and the lines measured for its labels', async () => {
    sized(800, 640);
    const server = serve({
      '/api/v1/semantic/series/graph/labels': { labels: [], key: { x: 12, y: 12, width: 238, height: 46 } },
      '/api/v1/semantic/series/graph/plate': new ProblemAnswer(503, 'SERIES_MAPS_UNAVAILABLE', 'This server couldn’t read its data for this map.'),
    });
    renderAt('/analytics/semantic?show=crossReferences');
    await graphFrame();
    // The labels on screen are asked for once the lines are measured, and laid out in the whole view.
    await waitFor(() => expect(asked(server, '/api/v1/semantic/series/graph/labels')).toHaveLength(1));
    const labels = asked(server, '/api/v1/semantic/series/graph/labels')[0]!.searchParams;
    expect([labels.get('width'), labels.get('height')]).toEqual(['800', '640']);
    fireEvent.click(screen.getByRole('button', { name: 'Export map data' }));
    fireEvent.click(await screen.findByRole('menuitem', { name: 'Figure (PNG)…' }));
    await waitFor(() => expect(asked(server, '/api/v1/semantic/series/graph/plate')).toHaveLength(1));
    const plate = asked(server, '/api/v1/semantic/series/graph/plate')[0]!.searchParams;
    // A marker keeps on the plate the share of its height that it is of the view's, which the server cannot know.
    expect(plate.get('viewHeight')).toBe('640');
    for (const name of ['x', 'y', 'halfExtent', 'rows', 'lines', 'key']) expect(plate.get(name), name).toBe(labels.get(name));
    expect(await screen.findByText('This server couldn’t read its data for this map.')).toBeTruthy();
  });

  it('gives a browser without WebGL2 the table, the line and a sentence, and fetches nothing to draw', async () => {
    const server = serve();
    renderAt('/analytics/semantic?show=crossReferences');
    expect(await screen.findByText('This browser can’t draw the graph, which needs WebGL2. Its most-cited documents are in the table.')).toBeTruthy();
    expect(screen.getByRole('table', { name: 'The series’ most-cited documents' })).toBeTruthy();
    expect(screen.getByText('The graph draws 3 links between 4 documents. Of these links, 2 are in footnotes.')).toBeTruthy();
    expect(screen.queryByRole('listbox', { name: 'Cross-reference graph' })).toBeNull();
    for (const path of ['points', 'links', 'scope', 'labels']) expect(asked(server, `/api/v1/semantic/series/graph/${path}`)).toEqual([]);
  });
});
