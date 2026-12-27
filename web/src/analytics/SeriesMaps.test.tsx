// Series Maps (PLAN's S34d) over a stubbed server: the page's name and Show, Meaning's header, which hides to its
// warning and comes back, remembered; the Timeline in the map's place, its header's line the server's, a decade a
// button named as the app names its row, the strips drawn from the counts, each over its own line, the line under them
// all and the table; a click's day, asked of the server by its column and reach, and its card, its documents' Open and
// Not on this server, its steps, the presses made while one is on its way sent together, Open in Chronology, and Escape
// back to the strip; the rows scrolled as little as shows a step's decade; a decade's Enter, its busiest day; Export,
// the Timeline's own; the series maps' refusal in the server's words, and the map's
// reading's; counts that are not their answer's, asked again; and the Cross-References, which `SeriesGraph.test.tsx`
// reads, given here to a browser without WebGL2 as their table and a sentence. jsdom draws no canvas, so the strips'
// context stands in, keeping what was put on each.
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { act, cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import type { ReactNode } from 'react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { SemanticMapReadingContext, SemanticMapRegions, SemanticMapRequestAnswer, SemanticMapScope } from '../api/semanticMap';
import type { SeriesDayAnswer, SeriesGraphCard, SeriesTimelineAnswer } from '../api/seriesMaps';
import { said } from '../test/access';
import { framesPass, gate } from '../test/held';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { pickScope } from '../test/scope';
import { SeriesMapsHeader, showsAboutKey } from './SeriesMapsHeader';
import { decodeCounts, drawStrip, opaqueColours, stripHeight, stripWidth } from './seriesTimelineRules';

vi.mock('./semanticMapRenderer', () => ({
  supportsWebGL2: () => false,
  SemanticMapRenderer: class {},
}));

const saved = vi.hoisted(() => ({ files: [] as { name: string }[] }));
vi.mock('../shell/saveFile', () => ({
  saveFile: (_file: Blob, name: string) => saved.files.push({ name }),
}));

/** What the strips' canvases were given, each canvas's last. */
const drawn = vi.hoisted(() => ({ puts: 0, images: new Map<HTMLCanvasElement, Uint8ClampedArray>() }));

beforeEach(() => {
  saved.files = [];
  drawn.puts = 0;
  drawn.images = new Map();
  localStorage.clear();
  vi.spyOn(HTMLCanvasElement.prototype, 'getContext').mockImplementation(function (this: HTMLCanvasElement) {
    return {
      createImageData: (width: number, height: number) => ({ width, height, data: new Uint8ClampedArray(width * height * 4) }),
      putImageData: (image: { data: Uint8ClampedArray }) => {
        drawn.puts += 1;
        drawn.images.set(this, image.data);
      },
    };
  } as unknown as typeof HTMLCanvasElement.prototype.getContext);
});

/** Whether two bitmaps are the same, byte for byte. */
function same(a: Uint8ClampedArray | undefined, b: Uint8ClampedArray): boolean {
  if (!a || a.length !== b.length) return false;
  for (let index = 0; index < a.length; index += 1) if (a[index] !== b[index]) return false;
  return true;
}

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

const timeline: SeriesTimelineAnswer = {
  lens: 'cluster',
  isScoped: false,
  summary: 'The timeline draws 3 documents, each on the day it is dated.',
  placed: 3,
  slots: 16,
  stripWidth: 3653,
  stripHeight: 96,
  rows: [
    {
      decade: 1960,
      name: '1960s',
      firstDay: -3653,
      dayCount: 3653,
      documents: 3,
      labels: ['Densest month: January 1961 (3)', 'Busiest day: January 21, 1961 (3)'],
      accessibilityLabel: '1960s: 3 documents. Densest month: January 1961 (3). Busiest day: January 21, 1961 (3)',
      busiestDays: [-3267],
      densestMonth: [-3287, -3256],
      years: [-3287],
    },
    {
      decade: 1970,
      name: '1970s',
      firstDay: 0,
      dayCount: 3652,
      documents: 0,
      labels: ['No document placed in this decade'],
      accessibilityLabel: '1970s: 0 documents. No document placed in this decade',
      busiestDays: [],
      years: [365],
    },
  ],
  table: { title: 'The series’ chronology', columns: ['Decade', 'Documents'], rows: [['1960s', '3'], ['1970s', '0']] },
  countsTag: '"counts-1"',
};

/** The 1960s' one day, January 21, 1961, three documents in two slots, and the 1970s' none. */
const counts = new Uint8Array([1, 0, 0, 0, 386 & 0xff, 386 >> 8, 95, 0, 3, 0, 2, 0, 1, 0, 0, 0, 0, 0]);

const day: SeriesDayAnswer = {
  day: -3267,
  iso: '1961-01-21',
  name: 'January 21, 1961',
  count: '3 documents dated to this day',
  isScoped: false,
  inScope: [
    { volumeId: 'frus1961-63v06', documentId: 'd1', topic: 'Kennedy-Khrushchev Exchanges', tag: '1961–63, VI', headline: 'Foreign Relations, 1961–1963, Volume VI, Document 1', served: true },
    { volumeId: 'frus1961-63v14', documentId: 'd2', topic: 'Berlin Crisis, 1961–1962', tag: '1961–63, XIV', headline: 'Foreign Relations, 1961–1963, Volume XIV, Document 2', served: false },
  ],
  others: [],
  chronologyFrom: '1961-01-14',
  chronologyTo: '1961-01-28',
};

const next: SeriesDayAnswer = { ...day, day: -3266, iso: '1961-01-22', name: 'January 22, 1961', count: '1 document dated to this day', inScope: [day.inScope[0]!] };

/** What a link to d1 is answered (S42b): its point, whose row the Cross-References share, and its day on the Timeline, if any. */
function linked(on?: string): SemanticMapRequestAnswer {
  return {
    lens: 'cluster',
    reveal: {
      key: 'frus1961-63v06/d1',
      revealed: true,
      point: { row: 4, volumeId: 'frus1961-63v06', documentId: 'd1', x: 120, y: 210, headline: 'Foreign Relations, 1961–1963, Volume VI · d1', ids: 'frus1961-63v06 · d1', volumeName: 'FRUS, 1961–1963, vol. VI', served: true },
      camera: { x: 120, y: 210, halfExtent: 900 },
      day: on,
    },
  };
}

const graphCard: SeriesGraphCard = {
  row: 4, volumeId: 'frus1961-63v06', documentId: 'd1', topic: 'Kennedy-Khrushchev Exchanges', tag: '1961–63, VI',
  headline: 'Foreign Relations, 1961–1963, Volume VI, Document 1', served: true, x: -100, y: 100,
  citesLine: 'Cites 0 documents', cites: [], citedByLine: 'Cited by 0 documents', citedBy: [],
};

/** The regions now said, each in a region that was there before its words. */
const told = () => screen.getAllByRole('status').map((region) => region.textContent).filter((words) => words !== '');

const show = (name: string) => fireEvent.click(within(screen.getByRole('group', { name: 'Show' })).getByRole('radio', { name }));

/** A server serving the map's reading and the series maps, with the answers given beside them. */
function serve(more: Record<string, unknown> = {}) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/semantic/map/regions': regions,
    '/api/v1/semantic/map/reading': reading,
    '/api/v1/semantic/map/scope': whole,
    '/api/v1/semantic/series': {
      chronologySource: 'Each document is on the day the editors dated it, if that’s a single day from 1860 on.',
      graphSource: 'Each line joins a document to another that it cites, where the citation is a link in the published volume. A citation printed without a link isn’t drawn.',
    },
    '/api/v1/semantic/series/timeline': timeline,
    '/api/v1/semantic/series/timeline/counts': () => new Response(counts.slice(), { headers: { 'content-type': 'application/octet-stream' } }),
    '/api/v1/semantic/series/timeline/day': (url: URL) => (url.searchParams.get('step') === 'next' ? next : day),
    '/api/v1/semantic/series/graph': {
      isScoped: false,
      rowCount: 10,
      linkCount: 0,
      footnoteCount: 0,
      gridExtent: 30_000,
      summary: 'The graph draws no link in this scope.',
      mostCited: [],
      table: { title: 'The series’ most-cited documents', columns: ['Rank', 'Document', 'Cited by'], rows: [] },
      markers: [],
    },
    ...more,
  });
}

function asked(server: ReturnType<typeof serve>, path: string): URL[] {
  return server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).filter((url) => url.pathname === path);
}

describe('Series Maps', () => {
  it('is the page of the series’ three maps, Show picking the one shown into the address', async () => {
    serve();
    const { router } = renderAt('/analytics/semantic');
    expect(await screen.findByRole('heading', { level: 1, name: 'Series Maps' })).toBeTruthy();
    const show = await screen.findByRole('group', { name: 'Show' });
    expect(within(show).getAllByRole('radio').map((radio) => radio.closest('label')?.textContent)).toEqual(['Meaning', 'Timeline', 'Cross-References']);
    expect((within(show).getByRole('radio', { name: 'Meaning' }) as HTMLInputElement).checked).toBe(true);
    expect(screen.getByRole('heading', { level: 2, name: 'A model’s reading of the series' })).toBeTruthy();
    fireEvent.click(within(show).getByRole('radio', { name: 'Timeline' }));
    await waitFor(() => expect(router.state.location.search).toEqual({ show: 'chronology' }));
    expect(await screen.findByRole('heading', { level: 2, name: 'A timeline of the entire series' })).toBeTruthy();
    expect(await screen.findByText('Each document is on the day the editors dated it, if that’s a single day from 1860 on.')).toBeTruthy();
    fireEvent.click(within(show).getByRole('radio', { name: 'Cross-References' }));
    await waitFor(() => expect(router.state.location.search).toEqual({ show: 'crossReferences' }));
    expect(await screen.findByRole('heading', { level: 2, name: 'The entire series’ cross-references' })).toBeTruthy();
    expect(screen.getByText(/^Each line joins a document to another that it cites, /)).toBeTruthy();
    expect(await screen.findByText('This browser can’t draw the graph, which needs WebGL2. Its most-cited documents are in the table.')).toBeTruthy();
    fireEvent.click(within(show).getByRole('radio', { name: 'Meaning' }));
    await waitFor(() => expect(router.state.location.search).toEqual({}));
  });

  it('hides Meaning’s explanation to its warning, which brings it back, remembered under the app’s key', async () => {
    serve();
    render(<SeriesMapsHeader kind={undefined} />, { wrapper: ({ children }) => <QueryWrapper>{children}</QueryWrapper> });
    expect(screen.getByText(/Experimental: a model’s reading, not an editorial fact/)).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: 'Hide this explanation' }));
    // Named by its words, what it does the description that follows them.
    const restore = screen.getByRole('button', { name: 'Experimental — a model’s reading of the language' });
    expect(restore.getAttribute('title')).toBe('Experimental. Show what this map measures');
    expect(document.activeElement).toBe(restore);
    expect(localStorage.getItem(showsAboutKey)).toBe('false');
    cleanup();
    render(<SeriesMapsHeader kind={undefined} />, { wrapper: ({ children }) => <QueryWrapper>{children}</QueryWrapper> });
    fireEvent.click(screen.getByRole('button', { name: 'Experimental — a model’s reading of the language' }));
    expect(screen.getByRole('heading', { level: 2, name: 'A model’s reading of the series' })).toBeTruthy();
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Hide this explanation' }));
    expect(localStorage.getItem(showsAboutKey)).toBe('true');
  });

  it('draws the Timeline a decade a button, with the line under it and its table, and no lasso', async () => {
    serve();
    renderAt('/analytics/semantic?show=chronology');
    const decades = await screen.findByRole('list', { name: 'Timeline' });
    const strips = within(decades).getAllByRole('button');
    expect(strips.map((strip) => strip.getAttribute('aria-label'))).toEqual(timeline.rows.map((row) => row.accessibilityLabel));
    await waitFor(() => expect(drawn.puts).toBeGreaterThanOrEqual(2));
    // Each strip is the app's raster of its own decade's counts, in the drawn lens's colours, unscoped.
    const days = decodeCounts(counts, timeline.rows.length);
    strips.forEach((strip, index) => {
      const want = new Uint8ClampedArray(stripWidth * stripHeight * 4);
      drawStrip(want, timeline.rows[index]!, days[index]!, false, opaqueColours(palette));
      expect(same(drawn.images.get(strip.querySelector('canvas')!), want), timeline.rows[index]!.name).toBe(true);
    });
    // A decade's row is its name, its strip and, under the strip, its line.
    strips.forEach((strip, index) => {
      const row = strip.closest('li')!;
      expect([...row.children].map((child) => (child === strip ? 'the strip' : child.textContent))).toEqual([
        timeline.rows[index]!.name, 'the strip', timeline.rows[index]!.labels.join('  ·  '),
      ]);
    });
    expect(screen.getByText('The timeline draws 3 documents, each on the day it is dated.')).toBeTruthy();
    const table = screen.getByRole('table', { name: 'The series’ chronology' });
    expect(within(table).getAllByRole('row').map((row) => [...row.querySelectorAll('th, td')].map((cell) => cell.textContent))).toEqual([
      ['Decade', 'Documents'],
      ['1960s', '3'],
      ['1970s', '0'],
    ]);
    expect(screen.queryByRole('button', { name: 'Lasso' })).toBeNull();
    expect(screen.getByText('Between regions')).toBeTruthy();
  });

  it('shows the day a click finds, by its column and reach, with its card, its steps and Escape back to the strip', async () => {
    const server = serve();
    renderAt('/analytics/semantic?show=chronology');
    const decades = await screen.findByRole('list', { name: 'Timeline' });
    const strip = within(decades).getAllByRole('button')[0]!;
    // Two of the strip's columns a pixel: the click's column is 386, January 21, 1961, and its reach 44 days.
    vi.spyOn(strip, 'getBoundingClientRect').mockReturnValue(new DOMRect(0, 0, 1826.5, 48));
    fireEvent.click(strip, { detail: 1, clientX: 193 });
    const card = await screen.findByRole('region', { name: 'January 21, 1961' });
    const click = asked(server, '/api/v1/semantic/series/timeline/day')[0];
    expect([click?.searchParams.get('decade'), click?.searchParams.get('column'), click?.searchParams.get('reach')]).toEqual(['1960', '386', '44']);
    expect(within(card).getByText('3 documents dated to this day')).toBeTruthy();
    const items = within(card).getAllByRole('listitem');
    expect(items.map((item) => item.firstChild?.textContent)).toEqual([
      'Kennedy-Khrushchev Exchanges · 1961–63, VI · d1',
      'Berlin Crisis, 1961–1962 · 1961–63, XIV · d2',
    ]);
    expect(within(items[0]!).getByRole('link', { name: 'Open: Kennedy-Khrushchev Exchanges · 1961–63, VI · d1' }).getAttribute('href')).toBe('/doc/frus1961-63v06/d1');
    expect(within(items[1]!).getByText('Not on this server')).toBeTruthy();
    expect(within(card).getByRole('link', { name: 'Open in Chronology' }).getAttribute('href')).toBe('/chronology?from=1961-01-14&to=1961-01-28');
    expect(within(card).getByText('Chronology lists the documents in the volumes on this server, by day, around this one.')).toBeTruthy();
    // The card's step, and the strip's arrow keys, ask for the next day with documents from the one shown.
    fireEvent.click(within(card).getByRole('button', { name: 'Next day with documents' }));
    expect(await screen.findByRole('region', { name: 'January 22, 1961' })).toBeTruthy();
    expect(asked(server, '/api/v1/semantic/series/timeline/day').at(-1)?.searchParams.get('step')).toBe('next');
    strip.focus();
    fireEvent.keyDown(strip, { key: 'ArrowLeft' });
    await waitFor(() => expect(asked(server, '/api/v1/semantic/series/timeline/day').at(-1)?.searchParams.get('step')).toBe('previous'));
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    fireEvent.keyDown(strip, { key: 'Escape' });
    await waitFor(() => expect(screen.queryByRole('region', { name: 'January 21, 1961' })).toBeNull());
    expect(document.activeElement).toBe(strip);
  });

  it('sends the presses made while a step is on its way together, each a day, as the app’s buttons step', async () => {
    let release = () => {};
    const held = new Promise<void>((resolve) => {
      release = resolve;
    });
    const third: SeriesDayAnswer = { ...next, day: -3264, iso: '1961-01-24', name: 'January 24, 1961' };
    const server = serve({
      '/api/v1/semantic/series/timeline/day': async (url: URL) => {
        if (url.searchParams.get('step') !== 'next') return day;
        if (url.searchParams.has('steps')) return third;
        await held;
        return next;
      },
    });
    renderAt('/analytics/semantic?show=chronology');
    const decades = await screen.findByRole('list', { name: 'Timeline' });
    fireEvent.click(within(decades).getAllByRole('button')[0]!);
    const card = await screen.findByRole('region', { name: 'January 21, 1961' });
    const forward = within(card).getByRole('button', { name: 'Next day with documents' });
    fireEvent.click(forward);
    fireEvent.click(forward);
    fireEvent.click(forward);
    release();
    expect(await screen.findByRole('region', { name: 'January 24, 1961' })).toBeTruthy();
    const steps = asked(server, '/api/v1/semantic/series/timeline/day').filter((url) => url.searchParams.has('step'));
    expect(steps.map((url) => [url.searchParams.get('day'), url.searchParams.get('step'), url.searchParams.get('steps')])).toEqual([
      ['1961-01-21', 'next', null],
      ['1961-01-22', 'next', '2'],
    ]);
  });

  it.each([
    ['smoothly', false, 'smooth'],
    ['at once where the reader’s system asks for less motion', true, 'instant'],
  ])('scrolls its rows as little as shows a step’s decade whole, %s', async (_how, less, behavior) => {
    vi.stubGlobal('matchMedia', (media: string) => ({ matches: less && media === '(prefers-reduced-motion: reduce)', media, addEventListener() {}, removeEventListener() {} }));
    const seventies: SeriesDayAnswer = { ...next, day: 5, iso: '1970-01-06', name: 'January 6, 1970' };
    serve({
      '/api/v1/semantic/series/timeline/day': (url: URL) => (url.searchParams.get('step') === 'next' ? seventies : day),
    });
    renderAt('/analytics/semantic?show=chronology');
    const decades = await screen.findByRole('list', { name: 'Timeline' });
    const rows = within(decades).getAllByRole('listitem');
    const frame = document.querySelector<HTMLElement>('.series-timeline-frame')!;
    const scrolls = vi.fn();
    frame.scrollBy = scrolls;
    // The frame shows the 1960s' row whole and the head of the 1970s'.
    vi.spyOn(frame, 'getBoundingClientRect').mockReturnValue(new DOMRect(0, 100, 800, 150));
    vi.spyOn(rows[0]!, 'getBoundingClientRect').mockReturnValue(new DOMRect(16, 112, 768, 75));
    vi.spyOn(rows[1]!, 'getBoundingClientRect').mockReturnValue(new DOMRect(16, 197, 768, 75));
    fireEvent.click(within(decades).getAllByRole('button')[0]!);
    const card = await screen.findByRole('region', { name: 'January 21, 1961' });
    expect(scrolls).not.toHaveBeenCalled();
    fireEvent.click(within(card).getByRole('button', { name: 'Next day with documents' }));
    expect(await screen.findByRole('region', { name: 'January 6, 1970' })).toBeTruthy();
    // To its foot, at 272 where the frame ends at 250, and no farther: once the day's card is drawn, a moment after it.
    await waitFor(() => expect(scrolls.mock.calls).toEqual([[{ top: 22, behavior }]]));
  });

  it('shows a decade’s busiest day when the keyboard presses its strip', async () => {
    const server = serve();
    renderAt('/analytics/semantic?show=chronology');
    const decades = await screen.findByRole('list', { name: 'Timeline' });
    fireEvent.click(within(decades).getAllByRole('button')[0]!);
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    expect(asked(server, '/api/v1/semantic/series/timeline/day')[0]?.searchParams.get('day')).toBe('1961-01-21');
    // The 1970s have no busiest day: Enter shows nothing.
    fireEvent.click(within(decades).getAllByRole('button')[1]!);
    expect(screen.getByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
  });

  it('keeps the keyboard on the strip it pressed where Escape comes before the day’s card, or in place of one', async () => {
    const coming = gate();
    serve({
      '/api/v1/semantic/series/timeline': { ...timeline, rows: [timeline.rows[0]!, { ...timeline.rows[1]!, busiestDays: [5] }] },
      '/api/v1/semantic/series/timeline/day': () => coming.opened.then(() => new ProblemAnswer(503, 'SERIES_MAPS_UNAVAILABLE', 'A test.')),
    });
    renderAt('/analytics/semantic?show=chronology');
    const seventies = within(await screen.findByRole('list', { name: 'Timeline' })).getAllByRole('button')[1]!;
    const pressed = () => {
      seventies.focus();
      fireEvent.click(seventies);
    };
    pressed();
    fireEvent.keyDown(seventies, { key: 'Escape' });
    expect(document.activeElement).toBe(seventies);
    pressed();
    coming.open();
    expect((await screen.findByRole('alert')).textContent).toContain('A test.');
    fireEvent.keyDown(seventies, { key: 'Escape' });
    expect(screen.queryByRole('alert')).toBeNull();
    expect(document.activeElement).toBe(seventies);
  });

  it('closes the day’s card where a click finds no day near it, and lets go one found once the reader has turned to another map', async () => {
    const found = gate();
    const answers: Promise<unknown>[] = [];
    const none: SeriesDayAnswer = { isScoped: false, inScope: [], others: [] };
    let clicks = 0;
    serve({
      '/api/v1/semantic/series/timeline/day': () => {
        clicks += 1;
        if (clicks < 3) return clicks === 1 ? day : none;
        const answer = found.opened.then(() => day);
        answers.push(answer);
        return answer;
      },
    });
    renderAt('/analytics/semantic?show=chronology');
    const click = async () => {
      const strip = within(await screen.findByRole('list', { name: 'Timeline' })).getAllByRole('button')[0]!;
      vi.spyOn(strip, 'getBoundingClientRect').mockReturnValue(new DOMRect(0, 0, 1826.5, 48));
      fireEvent.click(strip, { detail: 1, clientX: 193 });
    };
    const card = { name: 'January 21, 1961' };
    await click();
    expect(await screen.findByRole('region', card)).toBeTruthy();
    await click();
    await waitFor(() => expect(screen.queryByRole('region', card)).toBeNull());
    await click();
    show('Cross-References');
    await screen.findByRole('table', { name: 'The series’ most-cited documents' });
    found.open();
    await Promise.all(answers);
    await framesPass();
    expect(clicks).toBe(3);
    show('Timeline');
    await screen.findByRole('list', { name: 'Timeline' });
    await framesPass();
    expect(screen.queryByRole('region', card)).toBeNull();
  });

  it('opens on a link’s document’s day, its decade in view at once, and keeps it while another map is shown (S42b)', async () => {
    const strips = gate();
    const server = serve({
      '/api/v1/semantic/map/request': linked('1961-01-21'),
      '/api/v1/semantic/series/timeline/counts': () => strips.opened.then(() => new Response(counts.slice(), { headers: { 'content-type': 'application/octet-stream' } })),
    });
    const scrolls = vi.fn();
    Object.defineProperty(HTMLElement.prototype, 'scrollBy', { value: scrolls, configurable: true, writable: true });
    // The frame shows neither decade yet: the 1960s' row ends 125 below it.
    vi.spyOn(Element.prototype, 'getBoundingClientRect').mockImplementation(function (this: Element) {
      return this.classList.contains('series-timeline-frame') ? new DOMRect(0, 100, 800, 150) : new DOMRect(16, 300, 768, 75);
    });
    renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    await waitFor(() => expect(asked(server, '/api/v1/semantic/series/timeline/day').map((url) => url.search)).toEqual(['?day=1961-01-21']));
    await framesPass();
    expect(told()).toEqual(['Loading the series maps…']);
    strips.open();
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    expect(told()).toEqual(['January 21, 1961. 3 documents dated to this day']);
    expect(scrolls.mock.calls).toEqual([[{ top: 125, behavior: 'instant' }]]);
    expect(screen.queryByRole('heading', { name: 'This document has no day on the Timeline' })).toBeNull();

    show('Meaning');
    await waitFor(() => expect(screen.queryByRole('region', { name: 'January 21, 1961' })).toBeNull());
    show('Timeline');
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    // Shown again, the rows open on it again, and the link is asked for no more.
    expect(scrolls.mock.calls).toEqual([[{ top: 125, behavior: 'instant' }], [{ top: 125, behavior: 'instant' }]]);
    expect(asked(server, '/api/v1/semantic/map/request').map((url) => url.search)).toEqual(['?document=frus1961-63v06%2Fd1']);
  });

  it('keeps the day the reader chooses before a link’s comes, and while another map is shown (S42b)', async () => {
    const link = gate();
    const answers: Promise<unknown>[] = [];
    serve({
      '/api/v1/semantic/map/request': () => {
        const answer = link.opened.then(() => linked('1961-01-22'));
        answers.push(answer);
        return answer;
      },
      '/api/v1/semantic/series/timeline/day': (url: URL) => (url.searchParams.get('day') === '1961-01-22' ? next : day),
    });
    renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    fireEvent.click(within(await screen.findByRole('list', { name: 'Timeline' })).getAllByRole('button')[0]!);
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    link.open();
    await Promise.all(answers);
    await framesPass();
    expect(screen.getByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    show('Cross-References');
    await waitFor(() => expect(screen.queryByRole('region', { name: 'January 21, 1961' })).toBeNull());
    show('Timeline');
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
  });

  it('says so where a link’s document has no single day, until a day is chosen or it is dismissed (S42b)', async () => {
    serve({ '/api/v1/semantic/map/request': linked(), '/api/v1/semantic/series/graph/card': graphCard });
    const title = 'This document has no day on the Timeline';
    const detail = 'The Timeline draws only documents dated to a single day. It leaves out those dated to a span of days, months, or years, and those with no date.';
    for (const dismissed of [true, false]) {
      renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
      const notice = await screen.findByRole('region', { name: title });
      expect(within(notice).getByText(detail)).toBeTruthy();
      expect(told()).toEqual([title]);
      const strips = within(screen.getByRole('list', { name: 'Timeline' })).getAllByRole('button');
      if (dismissed) {
        fireEvent.click(within(notice).getByRole('button', { name: 'Dismiss' }));
        expect(document.activeElement).toBe(strips[0]);
      } else {
        // The graph has the document, and no notice.
        show('Cross-References');
        expect(await screen.findByRole('region', { name: graphCard.headline })).toBeTruthy();
        expect(screen.queryByRole('region', { name: title })).toBeNull();
        expect(told()).toEqual([]);
        show('Timeline');
        expect(await screen.findByRole('region', { name: title })).toBeTruthy();
        fireEvent.click(within(await screen.findByRole('list', { name: 'Timeline' })).getAllByRole('button')[0]!);
        expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
      }
      expect(screen.queryByRole('region', { name: title })).toBeNull();
      cleanup();
    }
  });

  it('says on each map that a link’s page has no point (S42b)', async () => {
    const detail =
      'The map has a point for each document in the series as of October 15, 2026. Front matter, chapter openings, and other pages that aren’t documents have none.';
    const server = serve({ '/api/v1/semantic/map/request': { lens: 'cluster', reveal: { key: 'frus1961-63v06/ch1', revealed: false, detail } } });
    renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fch1');
    const title = 'This page has no point on the map';
    expect(within(await screen.findByRole('region', { name: title })).getByText(detail)).toBeTruthy();
    show('Cross-References');
    await screen.findByRole('table', { name: 'The series’ most-cited documents' });
    const notice = screen.getByRole('region', { name: title });
    expect(told()).toEqual([title]);
    fireEvent.click(within(notice).getByRole('button', { name: 'Dismiss' }));
    // This browser draws no graph: the keyboard goes on from the line the notice stood under.
    expect(document.activeElement?.textContent).toBe('The graph draws no link in this scope.');
    show('Timeline');
    await screen.findByRole('list', { name: 'Timeline' });
    expect(screen.queryByRole('region', { name: title })).toBeNull();
    expect(asked(server, '/api/v1/semantic/series/timeline/day')).toEqual([]);
    expect(asked(server, '/api/v1/semantic/series/graph/card')).toEqual([]);
  });

  it('says no more of a link’s document once the reader takes another scope (S42b)', async () => {
    serve({ '/api/v1/semantic/map/request': linked() });
    renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    const title = 'This document has no day on the Timeline';
    expect(await screen.findByRole('region', { name: title })).toBeTruthy();
    pickScope('Analysis scope', 'administration:kennedy');
    await waitFor(() => expect(screen.queryByRole('region', { name: title })).toBeNull());
    expect(await screen.findByRole('list', { name: 'Timeline' })).toBeTruthy();
  });

  it('takes the next link’s day in place of what was said of the last (S42b)', async () => {
    const nextLink = gate();
    serve({
      '/api/v1/semantic/map/request': (url: URL) =>
        url.searchParams.get('document') === 'frus1961-63v06/d1' ? nextLink.opened.then(() => linked('1961-01-21')) : linked(),
    });
    const { router } = renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd20');
    const title = 'This document has no day on the Timeline';
    expect(await screen.findByRole('region', { name: title })).toBeTruthy();
    await act(() => router.navigate({ to: '/analytics/semantic', search: { show: 'chronology', document: 'frus1961-63v06/d1' } }));
    // Gone with the last link, before anything is known of this one's.
    expect(screen.queryByRole('region', { name: title })).toBeNull();
    nextLink.open();
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    expect(screen.queryByRole('region', { name: title })).toBeNull();
    // And back: the day the first link chose is let go, for a document with none.
    await act(() => router.navigate({ to: '/analytics/semantic', search: { show: 'chronology', document: 'frus1961-63v06/d20' } }));
    expect(await screen.findByRole('region', { name: title })).toBeTruthy();
    expect(screen.queryByRole('region', { name: 'January 21, 1961' })).toBeNull();
  });

  it('holds nothing of the last link’s for the graph once the next link’s page has no point (S42b)', async () => {
    const server = serve({
      '/api/v1/semantic/map/request': (url: URL) =>
        url.searchParams.get('document') === 'frus1961-63v06/d1'
          ? linked('1961-01-21')
          : { lens: 'cluster', reveal: { key: 'frus1961-63v06/ch1', revealed: false, detail: 'Chapter openings have none.' } },
      '/api/v1/semantic/series/graph/card': graphCard,
    });
    const { router } = renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    await act(() => router.navigate({ to: '/analytics/semantic', search: { show: 'chronology', document: 'frus1961-63v06/ch1' } }));
    const title = 'This page has no point on the map';
    expect(await screen.findByRole('region', { name: title })).toBeTruthy();
    show('Cross-References');
    await screen.findByRole('table');
    await framesPass();
    expect(screen.getByRole('region', { name: title })).toBeTruthy();
    expect(screen.queryByRole('region', { name: graphCard.headline })).toBeNull();
    expect(asked(server, '/api/v1/semantic/series/graph/card')).toEqual([]);
  });

  it('says why a link’s document could not be read, and opens the map all the same (S42b)', async () => {
    serve({ '/api/v1/semantic/map/request': new ProblemAnswer(500, 'INTERNAL', 'The document could not be placed: a test.') });
    renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    expect((await screen.findByRole('alert')).textContent).toBe('The document could not be placed: a test.');
    expect(await screen.findByRole('list', { name: 'Timeline' })).toBeTruthy();
    expect(screen.queryByRole('region', { name: 'This document has no day on the Timeline' })).toBeNull();
  });

  it('asks for a link that could not be read again as another map is shown, and then holds its document on each (S42b)', async () => {
    const failed = 'The document could not be placed: a test.';
    let answers = 0;
    const server = serve({
      '/api/v1/semantic/map/request': () => {
        answers += 1;
        return answers === 1 ? new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', failed) : linked('1961-01-21');
      },
      '/api/v1/semantic/series/graph/card': graphCard,
    });
    renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    expect(await screen.findByText(failed)).toBeTruthy();
    show('Meaning');
    await waitFor(() => expect(screen.queryByText(failed)).toBeNull());
    show('Timeline');
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    show('Cross-References');
    expect(await screen.findByRole('region', { name: graphCard.headline })).toBeTruthy();
    expect(asked(server, '/api/v1/semantic/map/request')).toHaveLength(2);
  });

  it('says a link could not be read until the reader chooses, whose choice stands once it can be (S42b)', async () => {
    const failed = 'The document could not be placed: a test.';
    let answers = 0;
    serve({
      '/api/v1/semantic/map/request': () => {
        answers += 1;
        return answers === 1 ? new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', failed) : linked('1961-01-22');
      },
      '/api/v1/semantic/series/graph/card': graphCard,
    });
    renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    expect(await screen.findByText(failed)).toBeTruthy();
    fireEvent.click(within(await screen.findByRole('list', { name: 'Timeline' })).getAllByRole('button')[0]!);
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
    expect(screen.queryByText(failed)).toBeNull();
    show('Cross-References');
    expect(await screen.findByRole('region', { name: graphCard.headline })).toBeTruthy();
    show('Timeline');
    expect(await screen.findByRole('region', { name: 'January 21, 1961' })).toBeTruthy();
  });

  it('says on the graph alone that a link’s document’s card could not be read, and asks again as the graph is shown again (S42b)', async () => {
    const failed = 'The card could not be read: a test.';
    const noDay = { name: 'This document has no day on the Timeline' };
    let cards = 0;
    serve({
      '/api/v1/semantic/map/request': linked(),
      '/api/v1/semantic/series/graph/card': () => {
        cards += 1;
        return cards === 1 ? new ProblemAnswer(503, 'SERIES_MAPS_UNAVAILABLE', failed) : graphCard;
      },
    });
    renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    expect(await screen.findByRole('region', noDay)).toBeTruthy();
    show('Cross-References');
    expect(await screen.findByText(failed)).toBeTruthy();
    show('Timeline');
    expect(await screen.findByRole('region', noDay)).toBeTruthy();
    expect(screen.queryByText(failed)).toBeNull();
    show('Cross-References');
    expect(await screen.findByRole('region', { name: graphCard.headline })).toBeTruthy();
    expect(screen.queryByText(failed)).toBeNull();
    show('Timeline');
    expect(await screen.findByRole('region', noDay)).toBeTruthy();
  });

  it('keeps what a link left while the address names no document, for the way Back to it (S42b)', async () => {
    const server = serve({ '/api/v1/semantic/map/request': linked(), '/api/v1/semantic/series/graph/card': graphCard });
    const { router } = renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    const noDay = { name: 'This document has no day on the Timeline' };
    expect(await screen.findByRole('region', noDay)).toBeTruthy();
    // As the header's own link to the page.
    await act(() => router.navigate({ to: '/analytics/semantic' }));
    await waitFor(() => expect(screen.queryByRole('list', { name: 'Timeline' })).toBeNull());
    await act(async () => router.history.back());
    expect(await screen.findByRole('region', noDay)).toBeTruthy();
    show('Cross-References');
    expect(await screen.findByRole('region', { name: graphCard.headline })).toBeTruthy();
    expect(asked(server, '/api/v1/semantic/map/request')).toHaveLength(1);
  });

  it('opens a link’s document’s card on the graph in a browser that draws none, and gives the keyboard back (S42b)', async () => {
    const server = serve({ '/api/v1/semantic/map/request': linked('1961-01-21'), '/api/v1/semantic/series/graph/card': graphCard });
    renderAt('/analytics/semantic?show=crossReferences&document=frus1961-63v06%2Fd1');
    const shown = await screen.findByRole('region', { name: graphCard.headline });
    expect(asked(server, '/api/v1/semantic/series/graph/card').map((url) => url.search)).toEqual(['?row=4']);
    await waitFor(() => expect(said()).toBe(`${graphCard.headline}. Its card is open after the map.`));
    fireEvent.click(within(shown).getByRole('button', { name: 'Dismiss' }));
    expect(screen.queryByRole('region', { name: graphCard.headline })).toBeNull();
    expect(document.activeElement?.textContent).toBe('The graph draws no link in this scope.');
  });

  it('exports the Timeline’s table as the shown map’s CSV', async () => {
    const server = serve({
      '/api/v1/semantic/series/timeline/export': () =>
        new Response('Decade,Documents\n', { headers: { 'content-type': 'text/csv', 'content-disposition': 'attachment; filename="FRUS-Analytics-The-series-chronology.csv"' } }),
    });
    renderAt('/analytics/semantic?show=chronology&lens=era');
    await screen.findByRole('list', { name: 'Timeline' });
    fireEvent.click(screen.getByRole('button', { name: 'Export map data' }));
    fireEvent.click(await screen.findByRole('menuitem', { name: 'Chart data (CSV)…' }));
    await waitFor(() => expect(saved.files).toEqual([{ name: 'FRUS-Analytics-The-series-chronology.csv' }]));
    const csv = asked(server, '/api/v1/semantic/series/timeline/export')[0];
    expect(csv?.searchParams.get('timeZone')).toBeTruthy();
  });

  it('says why when the server refuses the series maps', async () => {
    const refusal = 'This server couldn’t read its data for this map. Ask the person who runs it to restart or update it. series-dates.bin is not among its data files.';
    serve({ '/api/v1/semantic/series/timeline': new ProblemAnswer(503, 'SERIES_MAPS_UNAVAILABLE', refusal) });
    renderAt('/analytics/semantic?show=chronology');
    expect(await screen.findByRole('heading', { level: 2, name: 'Map Unavailable' })).toBeTruthy();
    expect(screen.getByText(refusal)).toBeTruthy();
  });

  it('says why when the map’s reading, which names the Timeline’s colours, is refused', async () => {
    const server = serve({
      '/api/v1/semantic/map/reading': new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', 'The bundled vectors are refused.'),
    });
    renderAt('/analytics/semantic?show=chronology');
    expect(await screen.findByRole('heading', { level: 2, name: 'Map Unavailable' })).toBeTruthy();
    expect(screen.getAllByText('The bundled vectors are refused.').length).toBeGreaterThan(0);
    expect(screen.queryByText('Loading the series maps…')).toBeNull();
    expect(asked(server, '/api/v1/semantic/series/timeline')).toEqual([]);
  });

  it('asks again for counts that are not their answer’s, and draws them once they are', async () => {
    let asks = 0;
    const server = serve({
      '/api/v1/semantic/series/timeline/counts': () => {
        asks += 1;
        // The first counts were counted before a change the answer was counted after.
        const tag = asks === 1 ? '"counts-0"' : '"counts-1"';
        return new Response(counts.slice(), { headers: { 'content-type': 'application/octet-stream', ETag: tag } });
      },
    });
    renderAt('/analytics/semantic?show=chronology');
    const frame = await waitFor(() => {
      const found = document.querySelector('.series-timeline-frame[data-drawn]');
      expect(found).not.toBeNull();
      return found!;
    });
    expect(frame.getAttribute('data-drawn')).toBe('"counts-1"');
    expect(asked(server, '/api/v1/semantic/series/timeline/counts').length).toBe(2);
    expect(asked(server, '/api/v1/semantic/series/timeline').length).toBe(2);
  });
});

/** A query client for a header drawn alone. */
function QueryWrapper({ children }: { children: ReactNode }) {
  return <QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}>{children}</QueryClientProvider>;
}
