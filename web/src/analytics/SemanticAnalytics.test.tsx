// Semantic Analytics (PLAN's S28b, S28c): the regions' table, largest first, with the app's summary; a browser without
// WebGL2 given the table and a sentence, with no points fetched; the map's refusal from the server in the app's words;
// and an answer of the wrong length refused before anything is drawn. Since S28c: the lens picker and the scope menu
// with its presidencies, each choice in the address; the keyboard's list of the regions, in the app's words; a link's
// request revealing its document's card, with Open Document, or saying that it has no place on the map; and a region's
// card, the kit's rows from the server, whose documents each show their point. Since S28e, the map's tools: the axis's
// two poles from points' cards, the slice in the address and Back to the map, a refusal in the app's words; a region's
// save; a point's nearest in meaning; a lasso's card and its save; and the regions' CSV. Since S32a, the axis's card
// says a slice's scale, a slice no volume's year can place among them (FRUS-Explorer#1986). Since S34b, the reader's own
// sets in the scope menu under Your Research, a set chosen in the address by its record and name and framed, by the menu,
// by the address alone, and on the plane where the address's slice is refused, a small scope's markers, the line for a
// record that has gone and for a saved search still running, and a point's card's way to its region in Browse. Since the
// app's 1.1.1 (S38a), the table and its opening line count the scope's regions; the axis names a volume by its short
// citation; a corpus cut short says the volume it stops in; the key sends no reader to names a slice does not draw; and a
// page with no point is told what has one. jsdom has no WebGL, so the canvas is the browser suite's: here the renderer
// stands in, drawing nothing.
import { act, cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type {
  SemanticMapLassoAnswer,
  SemanticMapNearest,
  SemanticMapPoint,
  SemanticMapReadingContext,
  SemanticMapRegionCard,
  SemanticMapRegions,
  SemanticMapScope,
  SemanticMapSlice,
} from '../api/semanticMap';
import { hearing, heldOff, said as lastSaid } from '../test/access';
import { framesPass, gate } from '../test/held';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { keyScope, openScopes, pickScope, scopeLists, scopePicker, scopeShown, typeScope } from '../test/scope';
import { AxisCard, LassoCard } from './SemanticMapCards';

const webGL2 = vi.hoisted(() => ({ supported: false, draws: false }));
vi.mock('./semanticMapRenderer', () => ({
  supportsWebGL2: () => webGL2.supported,
  SemanticMapRenderer: class {
    constructor() {
      if (!webGL2.draws) throw new Error('jsdom has no WebGL2');
    }
    setPoints() {}
    setLens() {}
    setScope() {}
    setMarkers() {}
    draw() {}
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

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

beforeEach(() => {
  webGL2.supported = false;
  webGL2.draws = false;
  saved.files = [];
});

const regions: SemanticMapRegions = {
  layoutIdentity: '89481b18:2026-10-15:10',
  generated: '2026-10-15',
  documentCount: 10,
  unclusteredCount: 3,
  gridExtent: 30_000,
  method: 'PCA-50 -> UMAP-2 (cosine)',
  clustering: 'HDBSCAN(min_cluster_size=250) over the 2-D embedding',
  regions: [
    { id: 0, terms: ['spanish', 'salazar', 'spain', 'lagen'], documentCount: 2, centreX: -2259, centreY: -10310, eraCounts: { '1': 2 } },
    { id: 1, terms: ['berlin', 'soviet', 'access', 'wall'], documentCount: 3, centreX: 100, centreY: 200, eraCounts: { '2': 3 } },
    { id: 2, terms: ['oil', 'iran', 'shah', 'consortium'], documentCount: 2, centreX: 300, centreY: -400, eraCounts: { '3': 2 } },
  ],
};

const palette = Array.from({ length: 16 }, (_, slot) => [slot / 16, 0.5, 0.5, 0.7] as [number, number, number, number]);

const reading: SemanticMapReadingContext = {
  layoutIdentity: regions.layoutIdentity,
  lenses: [
    {
      id: 'cluster',
      name: 'Regions',
      legend: ['Between regions'],
      caption: 'Each color marks several regions, so go by the names on the map.',
      captionWithoutNames: 'Each color marks several of the semantic map’s regions, so a color alone does not say which.',
      namesEveryColour: false,
      palette,
    },
    { id: 'era', name: 'Era', legend: ['Before 1900', '1900–1944', '1945–1990', '1991–present'], namesEveryColour: true, palette },
    { id: 'availability', name: 'On This Server', legend: ['Not on this server', 'On this server'], namesEveryColour: true, palette },
  ],
  administrations: [
    { id: 'washington', president: 'George Washington', mappedVolumes: 0 },
    { id: 'nixon', president: 'Richard M. Nixon', mappedVolumes: 3 },
  ],
  mappedVolumes: 553,
};

const whole: SemanticMapScope = {
  documentCount: 10,
  volumeCount: 553,
  mappedVolumes: 553,
  regions: [
    { id: 1, name: 'berlin soviet access', documentCount: 3, accessibilityLabel: 'berlin soviet access, region', accessibilityValue: '3 documents, mostly 1945–1990' },
    { id: 0, name: 'spanish salazar spain', documentCount: 2, accessibilityLabel: 'spanish salazar spain, region', accessibilityValue: '2 documents, mostly 1900–1944' },
    { id: 2, name: 'oil iran shah', documentCount: 2, accessibilityLabel: 'oil iran shah, region', accessibilityValue: '2 documents' },
  ],
  inRegions: 7,
  betweenRegions: 3,
};

const point: SemanticMapPoint = {
  row: 4,
  volumeId: 'frus1961-63v06',
  documentId: 'd1',
  x: 120,
  y: 210,
  regionId: 1,
  regionName: 'berlin soviet access',
  headline: 'Foreign Relations, 1961–1963, Volume VI · d1',
  ids: 'frus1961-63v06 · d1',
  volumeName: 'FRUS, 1961–1963, vol. VI',
  title: '1. Telegram From the Embassy in the Soviet Union',
  served: true,
};

const card: SemanticMapRegionCard = {
  id: 1,
  name: 'berlin soviet access',
  countSummary: '3 documents in the series',
  eraRows: [{ label: '1945–1990', count: '3' }],
  total: 2,
  kept: 2,
  offset: 0,
  documents: [
    { volumeId: 'frus1961-63v06', documentId: 'd1', headline: point.headline, title: point.title, served: true },
    { volumeId: 'frus1969-76v12', documentId: 'd45', headline: 'Foreign Relations, 1969–1976, Volume XII · d45', served: false },
  ],
};

function rows() {
  const table = screen.getByRole('table', { name: 'Semantic map regions' });
  return within(table)
    .getAllByRole('row')
    .map((row) => [...row.querySelectorAll('th, td')].map((cell) => cell.textContent));
}

/** A server serving the map and its reading, with the answers given beside them. */
function serve(more: Record<string, unknown> = {}) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/semantic/map/regions': regions,
    '/api/v1/semantic/map/reading': reading,
    '/api/v1/semantic/map/scope': whole,
    '/api/v1/semantic/map': () => new Response(new ArrayBuffer(6 * 10), { headers: { 'content-type': 'application/octet-stream' } }),
    '/api/v1/semantic/map/lens': () => new Response(new Uint8Array(10), { headers: { 'content-type': 'application/octet-stream' } }),
    ...more,
  });
}

/** What the server gives of a Timeline of one decade, beside the map: its one day, January 21, 1961. */
const aTimeline = {
  '/api/v1/semantic/series': { chronologySource: '', graphSource: '' },
  '/api/v1/semantic/series/timeline': {
    lens: 'cluster', isScoped: false, summary: 'The timeline draws 1 document, on the day it is dated.', placed: 1, slots: 16, stripWidth: 3653, stripHeight: 96,
    rows: [{ decade: 1960, name: '1960s', firstDay: -3653, dayCount: 3653, documents: 1, labels: [], accessibilityLabel: '1960s: 1 document', busiestDays: [-3267], years: [] }],
    table: { title: 'The series’ chronology', columns: ['Decade', 'Documents'], rows: [['1960s', '1']] }, countsTag: '"none"',
  },
  '/api/v1/semantic/series/timeline/counts': () =>
    new Response(new Uint8Array([1, 0, 0, 0, 386 & 0xff, 386 >> 8, 95, 0, 1, 0, 1, 0]), { headers: { 'content-type': 'application/octet-stream' } }),
  '/api/v1/semantic/series/timeline/day': { day: -3267, iso: '1961-01-21', name: 'January 21, 1961', count: '1 document dated to this day', isScoped: false, inScope: [], others: [] },
};

const maps = { Meaning: ['listbox', 'Semantic map'], Timeline: ['list', 'Timeline'] } as const;
type MapShown = keyof typeof maps;

/** Waits for one of the series' maps to be drawn. */
const mapShown = (map: MapShown) => screen.findByRole(maps[map][0], { name: maps[map][1] });

/** Turns to one, by Show. */
async function showMap(map: MapShown) {
  fireEvent.click(screen.getByRole('radio', { name: map }));
  await mapShown(map);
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

describe('Series Maps’ Meaning, the semantic map', () => {
  it('gives a browser without WebGL2 the regions’ table, largest first, and a sentence, and fetches no points', async () => {
    const server = serve();
    renderAt('/analytics/semantic');
    expect(await screen.findByRole('heading', { level: 1, name: 'Series Maps' })).toBeTruthy();
    expect(await screen.findByText('This browser can’t draw the map, which needs WebGL2. Its regions are in the table.')).toBeTruthy();
    expect(rows()).toEqual([
      ['Region', 'Terms', 'Documents'],
      ['1', 'berlin soviet access wall', '3'],
      ['0', 'spanish salazar spain lagen', '2'],
      ['2', 'oil iran shah consortium', '2'],
    ]);
    // The app's three sentences, the last for a screen reader alone: on screen it is the caveat under the map.
    const opening = screen.getByText('Semantic map: 3 regions covering 7 documents. Not listed: 3 documents that sit between regions.');
    expect(opening.textContent).toBe(
      'Semantic map: 3 regions covering 7 documents. Not listed: 3 documents that sit between regions. Documents near each other are alike in meaning, but distance between far-apart regions means nothing.',
    );
    expect(opening.querySelector('.visually-hidden')?.textContent).toBe(' Documents near each other are alike in meaning, but distance between far-apart regions means nothing.');
    expect(screen.queryByRole('listbox', { name: 'Semantic map' })).toBeNull();
    const asked = server.mock.calls.map(([url]) => new URL(url, 'http://localhost').pathname);
    expect(asked).not.toContain('/api/v1/semantic/map');
    expect(asked).not.toContain('/api/v1/semantic/map/lens');
  });

  it('counts the scope’s regions and documents in the table, as the keyboard’s list does, and none of a scope still coming (S38a)', async () => {
    drawing();
    const coming = gate();
    const nixon: SemanticMapScope = {
      ...whole,
      label: 'Richard M. Nixon',
      documentCount: 1_204,
      volumeCount: 1,
      summary: 'In scope: all 1,204 documents on the map from 1 of the series’ 553 volumes.',
      regions: [
        { id: 2, name: 'oil iran shah', documentCount: 1_201, accessibilityLabel: 'oil iran shah, region', accessibilityValue: '1,201 documents in scope, mostly 1945–1990' },
        { id: 0, name: 'spanish salazar spain', documentCount: 1, accessibilityLabel: 'spanish salazar spain, region', accessibilityValue: '1 document in scope' },
        { id: 1, name: 'berlin soviet access', documentCount: 1, accessibilityLabel: 'berlin soviet access, region', accessibilityValue: '1 document in scope' },
      ],
      inRegions: 1_203,
      betweenRegions: 1,
    };
    serve({ '/api/v1/semantic/map/scope': (url: URL) => (url.searchParams.get('administration') === 'nixon' ? coming.opened.then(() => nixon) : whole) });
    renderAt('/analytics/semantic?administration=nixon');
    // The map's own answer has come, and counts the whole series: no table until the scope's has.
    expect(await screen.findByRole('radio', { name: 'Meaning' })).toBeTruthy();
    await framesPass();
    expect(screen.queryByRole('table')).toBeNull();
    coming.open();
    // Every region with a document in the scope, down to one with a single document, by the map's own terms.
    await waitFor(() =>
      expect(rows()).toEqual([
        ['Region', 'Terms', 'Documents'],
        ['2', 'oil iran shah consortium', '1,201'],
        ['0', 'spanish salazar spain lagen', '1'],
        ['1', 'berlin soviet access wall', '1'],
      ]),
    );
    expect(screen.getByText('Semantic map: 3 regions covering 1,203 documents. Not listed: 1 document that sits between regions.')).toBeTruthy();
    const keys = screen.getByRole('listbox', { name: 'Semantic map' });
    expect(within(keys).getAllByRole('option').map((option) => option.textContent)).toEqual([
      'oil iran shah, region, 1,201 documents in scope, mostly 1945–1990',
      'spanish salazar spain, region, 1 document in scope',
      'berlin soviet access, region, 1 document in scope',
    ]);
    // Back at the whole series, the map's.
    pickScope('Analysis scope', 'whole');
    await waitFor(() => expect(rows()[1]).toEqual(['1', 'berlin soviet access wall', '3']));
    expect(screen.getByText('Semantic map: 3 regions covering 7 documents. Not listed: 3 documents that sit between regions.')).toBeTruthy();
  });

  it('counts one region and one document in the singular (S38a)', async () => {
    serve({
      '/api/v1/semantic/map/scope': {
        ...whole, documentCount: 2, volumeCount: 1, inRegions: 1, betweenRegions: 1,
        regions: [{ id: 2, name: 'oil iran shah', documentCount: 1, accessibilityLabel: 'oil iran shah, region', accessibilityValue: '1 document in scope' }],
      },
    });
    renderAt('/analytics/semantic?volume=frus1969-76v12');
    expect(await screen.findByText('Semantic map: 1 region covering 1 document. Not listed: 1 document that sits between regions.')).toBeTruthy();
  });

  it('says why when the server refuses the map', async () => {
    const refusal =
      'This server couldn’t read its data for this map. Ask the person who runs it to restart or update it. semantic-map-index.json was made from the vectors 00000000, and this server’s are 89481b18.';
    stubServer({ '/readyz': ready, '/api/v1/semantic/map/regions': new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', refusal) });
    renderAt('/analytics/semantic');
    expect(await screen.findByRole('heading', { level: 2, name: 'Map Unavailable' })).toBeTruthy();
    expect(screen.getByText(refusal)).toBeTruthy();
    expect(screen.queryByRole('table')).toBeNull();
  });

  it('refuses points whose length is not the regions’ count, and keeps the table', async () => {
    webGL2.supported = true;
    serve({ '/api/v1/semantic/map': () => new Response(new ArrayBuffer(6 * 9), { headers: { 'content-type': 'application/octet-stream' } }) });
    renderAt('/analytics/semantic');
    expect(await screen.findByRole('heading', { level: 2, name: 'Map Unavailable' })).toBeTruthy();
    expect(screen.getByText('This server couldn’t read its data for this map. Ask the person who runs it to restart or update it.')).toBeTruthy();
    expect(rows()).toHaveLength(4);
  });

  it('falls back to a sentence of its own when the browser’s WebGL2 fails as the map is made', async () => {
    webGL2.supported = true;
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    serve();
    renderAt('/analytics/semantic');
    expect(await screen.findByText('This browser couldn’t draw the map. Its regions are in the table.')).toBeTruthy();
    expect(warn).toHaveBeenCalledWith('Semantic map: jsdom has no WebGL2');
    expect(rows()).toHaveLength(4);
  });

  it('offers the server’s lenses and the scope menu’s presidencies, and puts each choice in the address', async () => {
    serve({
      '/api/v1/semantic/map/scope': (url: URL) =>
        url.searchParams.get('administration') === 'nixon'
          ? { ...whole, label: 'Richard M. Nixon', volumeIds: ['frus1969-76v12'], documentCount: 229, volumeCount: 1, summary: 'In scope: all 229 documents on the map from 1 of the series’ 553 volumes.', regionCounts: { '1': 3 } }
          : whole,
    });
    const { router } = renderAt('/analytics/semantic');
    const lens = await screen.findByRole('combobox', { name: 'Color by' });
    expect(within(lens).getAllByRole('option').map((option) => option.textContent)).toEqual(['Regions', 'Era', 'On This Server']);
    fireEvent.change(lens, { target: { value: 'era' } });
    await waitFor(() => expect(router.state.location.search).toEqual({ lens: 'era' }));

    // A presidency with no volume on the map is offered, off, saying why; another is chosen by typing (S38f).
    const none = within(openScopes('Analysis scope')).getByRole('button', { name: 'George Washington (no volumes yet)' });
    expect(none.getAttribute('aria-disabled')).toBe('true');
    await typeScope('Analysis scope', 'nixon', 'Richard M. Nixon');
    await waitFor(() => expect(router.state.location.search).toEqual({ lens: 'era', administration: 'nixon' }));
    expect(await screen.findByText('In scope: all 229 documents on the map from 1 of the series’ 553 volumes.')).toBeTruthy();
  });

  it('reveals the document a link names, with its card and Open Document, and lists the regions for the keyboard', async () => {
    drawing();
    const server = serve({ '/api/v1/semantic/map/request': { lens: 'cluster', reveal: { key: 'frus1961-63v06/d1', revealed: true, point, camera: { x: 120, y: 210, halfExtent: 900 } } } });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    expect(await screen.findByRole('heading', { level: 2, name: point.headline })).toBeTruthy();
    await waitFor(() => expect(lastSaid()).toBe(`${point.headline}. Its card is open after the map.`));
    expect(screen.getByText(point.ids)).toBeTruthy();
    expect(screen.getByText(point.title ?? '')).toBeTruthy();
    expect(screen.getByText('berlin soviet access')).toBeTruthy();
    expect(screen.getByRole('link', { name: 'Open Document' }).getAttribute('href')).toBe('/doc/frus1961-63v06/d1');
    const request = server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).find((url) => url.pathname === '/api/v1/semantic/map/request');
    expect(request?.searchParams.get('document')).toBe('frus1961-63v06/d1');
    // The canvas's one stop: the regions largest first, each in the app's words.
    const keys = screen.getByRole('listbox', { name: 'Semantic map' });
    expect(within(keys).getAllByRole('option').map((option) => option.textContent)).toEqual([
      'berlin soviet access, region, 3 documents, mostly 1945–1990',
      'spanish salazar spain, region, 2 documents, mostly 1900–1944',
      'oil iran shah, region, 2 documents',
    ]);
    // Escape closes the point's card.
    fireEvent.keyDown(keys, { key: 'Escape' });
    expect(screen.queryByRole('heading', { level: 2, name: point.headline })).toBeNull();
  });

  it('says in a point’s card what its color says under the lens (S36c)', async () => {
    drawing();
    // The point is the fifth, in the era's third slot.
    const slots = new Uint8Array(10);
    slots[point.row] = 2;
    const reveal = { key: 'frus1961-63v06/d1', revealed: true, point, camera: { x: 120, y: 210, halfExtent: 900 } };
    serve({
      '/api/v1/semantic/map/request': { lens: 'era', reveal },
      '/api/v1/semantic/map/lens': () => new Response(slots.slice(), { headers: { 'content-type': 'application/octet-stream' } }),
    });
    renderAt('/analytics/semantic?lens=era&document=frus1961-63v06%2Fd1');
    const card = (await screen.findByRole('heading', { level: 2, name: point.headline })).closest('section')!;
    expect(await within(card).findByText('Era: 1945–1990')).toBeTruthy();
    cleanup();
    // Under Regions the card names the region, and says no more.
    serve({ '/api/v1/semantic/map/request': { lens: 'cluster', reveal } });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    await screen.findByRole('heading', { level: 2, name: point.headline });
    expect(screen.queryByText(/^Regions: /)).toBeNull();
  });

  it('says so when a link names a page with no point on the map, and what has one, as of the day the map was made', async () => {
    drawing();
    const detail =
      'The map has a point for each document in the series as of October 15, 2026. Front matter, chapter openings, and other pages that aren’t documents have none.';
    serve({ '/api/v1/semantic/map/request': { lens: 'cluster', reveal: { key: 'frus1961-63v06/ch1', revealed: false, detail } } });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fch1');
    expect(await screen.findByRole('heading', { level: 2, name: 'This page has no point on the map' })).toBeTruthy();
    expect(screen.getByText(detail)).toBeTruthy();
    // Said in a region that was there before it.
    expect(screen.getAllByRole('status').some((status) => status.textContent === 'This page has no point on the map')).toBe(true);
    fireEvent.click(screen.getByRole('button', { name: 'Dismiss' }));
    expect(screen.queryByRole('heading', { level: 2, name: 'This page has no point on the map' })).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('listbox', { name: 'Semantic map' }));
  });

  it('says it on the Timeline too, and on neither once it is dismissed on one, or the reader chooses something on one (S42b)', async () => {
    drawing();
    // jsdom captures no pointer.
    Object.defineProperty(HTMLElement.prototype, 'setPointerCapture', { value: () => undefined, configurable: true, writable: true });
    serve({
      ...aTimeline,
      '/api/v1/semantic/map/request': { lens: 'cluster', reveal: { key: 'frus1961-63v06/ch1', revealed: false, detail: 'Chapter openings have none.' } },
      '/api/v1/semantic/map/regions/1': card,
      '/api/v1/semantic/map/pick': { point },
    });
    const notice = { name: 'This page has no point on the map' };
    const dismissing = () => fireEvent.click(within(screen.getByRole('region', notice)).getByRole('button', { name: 'Dismiss' }));
    const press = (key: string) => {
      const keys = screen.getByRole('listbox', { name: 'Semantic map' });
      fireEvent.focus(keys);
      fireEvent.keyDown(keys, { key });
    };
    const goesOn: Record<MapShown, Record<string, () => unknown>> = {
      Meaning: {
        dismissing,
        'pressing Escape': () => press('Escape'),
        'opening a region': () => press('Enter'),
        'picking a point': async () => {
          const frame = document.querySelector('.semantic-map-frame')!;
          const at = { pointerId: 1, pointerType: 'mouse', button: 0, clientX: 5, clientY: 5 };
          fireEvent.pointerDown(frame, { ...at, buttons: 1 });
          fireEvent.pointerUp(frame, at);
          fireEvent.click(frame, at);
          await screen.findByRole('region', { name: point.headline });
        },
      },
      Timeline: {
        dismissing,
        'choosing a day': () => fireEvent.click(within(screen.getByRole('list', { name: 'Timeline' })).getByRole('button')),
      },
    };
    for (const [here, there] of [['Meaning', 'Timeline'], ['Timeline', 'Meaning']] as const) {
      // Where the link opened, with the other map seen before that, or not yet.
      for (const seen of [true, false]) {
        for (const [way, going] of Object.entries(goesOn[here])) {
          renderAt(`/analytics/semantic?document=frus1961-63v06%2Fch1${here === 'Timeline' ? '&show=chronology' : ''}`);
          await mapShown(here);
          expect(await screen.findByRole('region', notice)).toBeTruthy();
          if (seen) {
            await showMap(there);
            expect(await screen.findByRole('region', notice)).toBeTruthy();
            await showMap(here);
          }
          await going();
          expect(screen.queryByRole('region', notice), way).toBeNull();
          await showMap(there);
          await framesPass();
          expect(screen.queryByRole('region', notice), `${way} on ${here}, ${there} ${seen ? '' : 'not '}seen before`).toBeNull();
          cleanup();
        }
      }
    }
  });

  it('takes the last point’s card away for a link whose page has none, so that it says so, and leaves a region’s (S42b)', async () => {
    drawing();
    serve({
      '/api/v1/semantic/map/request': (url: URL) => ({
        lens: 'cluster',
        reveal:
          url.searchParams.get('document') === 'frus1961-63v06/d1'
            ? { key: 'frus1961-63v06/d1', revealed: true, point, camera: { x: 120, y: 210, halfExtent: 900 } }
            : { key: 'frus1961-63v06/ch1', revealed: false, detail: 'Chapter openings have none.' },
      }),
      '/api/v1/semantic/map/regions/1': card,
    });
    const { router } = renderAt('/analytics/semantic');
    const keys = await mapShown('Meaning');
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = await screen.findByRole('region', { name: 'Region' });
    fireEvent.click(await within(region).findByRole('button', { name: `Show on the map: ${point.title}` }));
    expect(await screen.findByRole('region', { name: point.headline })).toBeTruthy();
    await act(() => router.navigate({ to: '/analytics/semantic', search: { document: 'frus1961-63v06/ch1' } }));
    expect(await screen.findByRole('region', { name: 'This page has no point on the map' })).toBeTruthy();
    expect(screen.queryByRole('region', { name: point.headline })).toBeNull();
    expect(screen.getByRole('region', { name: 'Region' })).toBeTruthy();
  });

  it('reads a link once for all its maps, and shows its point on Meaning though that is turned to long after (S42b)', async () => {
    drawing();
    const reveal = { key: 'frus1961-63v06/d1', revealed: true, point, camera: { x: 120, y: 210, halfExtent: 900 } };
    let answers = 0;
    serve({
      ...aTimeline,
      '/api/v1/semantic/map/request': () => {
        answers += 1;
        return answers === 1 ? { lens: 'cluster', reveal } : new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', 'A test.');
      },
    });
    const { client } = renderAt('/analytics/semantic?show=chronology&document=frus1961-63v06%2Fd1');
    expect(await screen.findByRole('region', { name: 'This document has no day on the Timeline' })).toBeTruthy();
    client.removeQueries({ queryKey: ['semanticMap', 'request'] });
    await showMap('Meaning');
    expect(await screen.findByRole('heading', { level: 2, name: point.headline })).toBeTruthy();
    // Its card closed, the Timeline still says why it has no day for the document.
    fireEvent.click(within(screen.getByRole('region', { name: point.headline })).getByRole('button', { name: 'Dismiss' }));
    await showMap('Timeline');
    expect(await screen.findByRole('region', { name: 'This document has no day on the Timeline' })).toBeTruthy();
    expect(answers).toBe(1);
  });

  it('drops a point’s card when the scope changes, and does not bring it back with the scope', async () => {
    drawing();
    serve({ '/api/v1/semantic/map/request': { lens: 'cluster', reveal: { key: 'frus1961-63v06/d1', revealed: true, point, camera: { x: 120, y: 210, halfExtent: 900 } } } });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    expect(await screen.findByRole('heading', { level: 2, name: point.headline })).toBeTruthy();
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(screen.queryByRole('heading', { level: 2, name: point.headline })).toBeNull());
    pickScope('Analysis scope', 'whole');
    await waitFor(() => expect(scopeShown('Analysis scope')).toBe('whole'));
    expect(screen.queryByRole('heading', { level: 2, name: point.headline })).toBeNull();
  });

  it('says a region’s card as the reader opens it and each scope’s line as they choose it, and neither by itself (S36c)', async () => {
    drawing();
    const summary = 'In scope: all 229 documents on the map from 1 of the series’ 553 volumes.';
    serve({
      '/api/v1/semantic/map/regions/1': card,
      '/api/v1/semantic/map/scope': (url: URL) => (url.searchParams.get('administration') === 'nixon' ? { ...whole, label: 'Richard M. Nixon', documentCount: 229, volumeCount: 1, summary } : whole),
    });
    const heard = hearing();
    renderAt('/analytics/semantic');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const opened = 'berlin soviet access. Its card is open after the map.';
    await waitFor(() => expect(heard).toEqual([opened]), { timeout: 2_000 });
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(heard).toEqual([opened, summary]), { timeout: 2_000 });
    // The card is made again for the scope, and the whole series has no line.
    pickScope('Analysis scope', 'whole');
    expect(await within(await screen.findByRole('region', { name: 'Region' })).findByText('3 documents in the series')).toBeTruthy();
    await new Promise((resolve) => setTimeout(resolve, 900));
    expect(heard).toEqual([opened, summary]);
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(heard).toEqual([opened, summary, summary]), { timeout: 2_000 });
  });

  it('says a region’s card each time the reader opens it, and not as they come back to it from the Timeline (S36c)', async () => {
    drawing();
    const summary = 'In scope: all 229 documents on the map from 1 of the series’ 553 volumes.';
    serve({
      '/api/v1/semantic/map/regions/1': card,
      '/api/v1/semantic/map/scope': (url: URL) => (url.searchParams.get('administration') === 'nixon' ? { ...whole, label: 'Richard M. Nixon', documentCount: 229, volumeCount: 1, summary } : whole),
    });
    const heard = hearing();
    renderAt('/analytics/semantic');
    const opened = 'berlin soviet access. Its card is open after the map.';
    const open = async () => {
      const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
      fireEvent.focus(keys);
      fireEvent.keyDown(keys, { key: 'Enter' });
    };
    await open();
    await waitFor(() => expect(heard).toEqual([opened]), { timeout: 2_000 });
    fireEvent.click(screen.getByRole('radio', { name: 'Timeline' }));
    await waitFor(() => expect(screen.queryByRole('region', { name: 'Region' })).toBeNull());
    fireEvent.click(screen.getByRole('radio', { name: 'Meaning' }));
    expect(await within(await screen.findByRole('region', { name: 'Region' })).findByText('3 documents in the series')).toBeTruthy();
    await new Promise((resolve) => setTimeout(resolve, 900));
    expect(heard).toEqual([opened]);
    // Another scope makes the card again, and says nothing of it; the same region pressed then opens it.
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(heard).toEqual([opened, summary]), { timeout: 2_000 });
    await open();
    await waitFor(() => expect(heard).toEqual([opened, summary, opened]), { timeout: 2_000 });
  });

  it('says why a document could not be shown under the scope it was asked in, until the next press or another map (S36c)', async () => {
    drawing();
    const why = 'The document could not be placed: a test.';
    const waiting: (() => void)[] = [];
    serve({
      '/api/v1/semantic/map/regions/1': card,
      '/api/v1/semantic/map/request': (url: URL) =>
        url.searchParams.has('document')
          ? new Promise((resolve) => waiting.push(() => resolve(new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', why))))
          : { lens: 'cluster' },
    });
    const answer = async () => {
      await waitFor(() => expect(waiting).toHaveLength(1));
      waiting.pop()!();
    };
    renderAt('/analytics/semantic');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const show = async () => fireEvent.click(await screen.findByRole('button', { name: `Show on the map: ${point.title}` }));
    await show();
    await answer();
    expect((await screen.findByRole('alert')).textContent).toBe(why);
    await show();
    expect(screen.queryByRole('alert'), 'while the next is asked for').toBeNull();
    await answer();
    expect((await screen.findByRole('alert')).textContent).toBe(why);
    fireEvent.click(screen.getByRole('radio', { name: 'Timeline' }));
    await waitFor(() => expect(screen.queryByRole('region', { name: 'Region' })).toBeNull());
    fireEvent.click(screen.getByRole('radio', { name: 'Meaning' }));
    expect(await screen.findByRole('region', { name: 'Region' })).toBeTruthy();
    expect(screen.queryByRole('alert'), 'on coming back to the map').toBeNull();
    await show();
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(scopeShown('Analysis scope')).toBe('administration:nixon'));
    await answer();
    await new Promise((resolve) => setTimeout(resolve, 50));
    expect(screen.queryByRole('alert'), 'under another scope').toBeNull();
  });

  it('takes away why a document could not be shown once another scope is chosen (S36c)', async () => {
    drawing();
    serve({
      '/api/v1/semantic/map/regions/1': card,
      '/api/v1/semantic/map/request': (url: URL) =>
        url.searchParams.has('document') ? new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', 'The document could not be placed: a test.') : { lens: 'cluster' },
    });
    renderAt('/analytics/semantic');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    fireEvent.click(await screen.findByRole('button', { name: `Show on the map: ${point.title}` }));
    expect((await screen.findByRole('alert')).textContent).toBe('The document could not be placed: a test.');
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(screen.queryByRole('alert')).toBeNull());
  });

  it('says why when the lenses cannot be read, rather than waiting for them', async () => {
    drawing();
    serve({ '/api/v1/semantic/map/reading': new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', 'This server couldn’t read its data for this map: a test.') });
    renderAt('/analytics/semantic');
    expect(await screen.findByText('This server couldn’t read its data for this map: a test.')).toBeTruthy();
  });

  it('opens a region’s card from the keyboard’s list, and shows one of its documents’ points', async () => {
    drawing();
    const server = serve({
      '/api/v1/semantic/map/regions/1': card,
      '/api/v1/semantic/map/request': (url: URL) =>
        url.searchParams.get('document') === 'frus1961-63v06/d1'
          ? { lens: 'cluster', reveal: { key: 'frus1961-63v06/d1', revealed: true, point, camera: { x: 120, y: 210, halfExtent: 900 } } }
          : { lens: 'cluster' },
    });
    renderAt('/analytics/semantic');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = await screen.findByRole('region', { name: 'Region' });
    expect(await within(region).findByText('3 documents in the series')).toBeTruthy();
    expect(within(region).getByText('1945–1990')).toBeTruthy();
    expect(within(region).getByText('A document counts in the era its volume covers, not by its own date.')).toBeTruthy();
    // What a region is ends on where else the reader has met it, Browse's clusters.
    expect(within(region).getByText(/ Browse lists the same groups under Clusters\.$/)).toBeTruthy();
    expect(within(keys).getAllByRole('option')[0]?.getAttribute('aria-selected')).toBe('true');
    const regionAsk = server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).find((url) => url.pathname === '/api/v1/semantic/map/regions/1');
    expect(regionAsk?.searchParams.get('layout')).toBe(regions.layoutIdentity);
    // Its documents: the server's headings where it serves them, each showing its point and its card.
    const shower = within(region).getByRole('button', { name: `Show on the map: ${point.title}` });
    fireEvent.click(shower);
    const heading = await screen.findByRole('heading', { level: 2, name: point.headline });
    await waitFor(() => expect(document.activeElement).toBe(heading));
    expect(within(region).getByRole('button', { name: 'Show on the map: Foreign Relations, 1969–1976, Volume XII · d45' })).toBeTruthy();
    expect(within(region).getByText('2 of 2, in their volumes’ order.')).toBeTruthy();
    expect(within(region).queryByRole('button', { name: 'Show More' })).toBeNull();
    // Closing the point's card sends the keyboard back to the document that showed it, and the region's to the map.
    fireEvent.click(screen.getByRole('button', { name: 'Dismiss' }));
    expect(screen.queryByRole('heading', { level: 2, name: point.headline })).toBeNull();
    expect(document.activeElement).toBe(shower);
    fireEvent.click(within(region).getByRole('button', { name: 'Dismiss region' }));
    expect(screen.queryByRole('region', { name: 'Region' })).toBeNull();
    expect(document.activeElement).toBe(keys);
  });

  it('lists a region’s documents a page at a time, through the capture, and says where the capture stops', async () => {
    drawing();
    const many = (offset: number, count: number) =>
      Array.from({ length: count }, (_, at) => ({ volumeId: 'frus1969-76v12', documentId: `d${offset + at + 1}`, headline: `Volume XII · d${offset + at + 1}`, served: false }));
    const server = serve({
      '/api/v1/semantic/map/regions/1': (url: URL) => {
        const offset = Number(url.searchParams.get('offset'));
        return { ...card, total: 9_000, kept: 60, offset, documents: many(offset, Math.min(50, 60 - offset)) };
      },
    });
    renderAt('/analytics/semantic');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = await screen.findByRole('region', { name: 'Region' });
    expect(await within(region).findByText('50 of 9,000, in their volumes’ order.')).toBeTruthy();
    fireEvent.click(within(region).getByRole('button', { name: 'Show More' }));
    expect(await within(region).findByText('60 of 9,000, in their volumes’ order. The first 60 of 9,000 can be listed here.')).toBeTruthy();
    expect(within(region).queryByRole('button', { name: 'Show More' })).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(within(region).getByRole('button', { name: 'Show on the map: Volume XII · d51' })));
    const offsets = server.mock.calls
      .map(([url]) => new URL(url, 'http://localhost'))
      .filter((url) => url.pathname === '/api/v1/semantic/map/regions/1')
      .map((url) => `${url.searchParams.get('offset')}+${url.searchParams.get('limit')}`);
    expect(offsets).toEqual(['0+50', '50+50']);
  });

  it('leaves the keyboard where the reader is, gone on before Show More’s page comes (S36c)', async () => {
    drawing();
    const more = gate();
    const documents = (from: number, count: number) =>
      Array.from({ length: count }, (_, at) => ({ volumeId: 'frus1969-76v12', documentId: `d${from + at}`, headline: `Volume XII · d${from + at}`, served: false }));
    serve({
      '/api/v1/semantic/map/regions/1': (url: URL) =>
        url.searchParams.get('offset') === '50'
          ? more.opened.then(() => ({ ...card, total: 60, kept: 60, offset: 50, documents: documents(51, 10) }))
          : { ...card, total: 60, kept: 60, documents: documents(1, 50) },
    });
    renderAt('/analytics/semantic');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    keys.focus();
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = within(await screen.findByRole('region', { name: 'Region' }));
    const button = await region.findByRole('button', { name: 'Show More' });
    button.focus();
    fireEvent.click(button);
    keys.focus();
    more.open();
    expect(await region.findByRole('button', { name: 'Show on the map: Volume XII · d51' })).toBeTruthy();
    await framesPass();
    expect(document.activeElement).toBe(keys);
  });
});

describe('the map’s tools (S28e)', () => {
  const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
  const far: SemanticMapPoint = {
    ...point,
    row: 7,
    volumeId: 'frus1969-76v12',
    documentId: 'd45',
    x: -500,
    y: 600,
    headline: 'Foreign Relations, 1969–1976, Volume XII · d45',
    ids: 'frus1969-76v12 · d45',
    volumeName: 'FRUS, 1969–1976, vol. XII',
    title: undefined,
    served: false,
  };
  const nearest: SemanticMapNearest = {
    document: 'frus1961-63v06/d1',
    neighbours: [
      { volumeId: 'frus1961-63v06', documentId: 'd2', title: '2. Letter From President Kennedy to Chairman Khrushchev', score: 0.8712, percent: 87 },
      { volumeId: 'frus1969-76ve09p1', documentId: 'd10', title: '10. Memorandum of Conversation', score: 0.6049, percent: 60 },
    ],
  };
  const slice: SemanticMapSlice = {
    from: 'frus1961-63v06',
    to: 'frus1969-76v12',
    fromName: point.volumeName,
    toName: far.volumeName,
    gridExtent: 30_000,
    scale: { minYear: 1860, maxYear: 1991, undatedCount: 0, hasDatedYears: true, height: 'documentDates' },
    ticks: [{ year: 1875, y: -18_000 }, { year: 1925, y: 2_000 }, { year: 1975, y: 23_000 }],
    gutterY: -28_800,
    strip: { label: '455 dated before 1860', sentence: 'The strip at the bottom holds the 455 dated before 1860.' },
    caveat:
      'Left to right is how far each document leans in meaning from FRUS, 1961–1963, vol. VI, toward FRUS, 1969–1976, vol. XII. That distance is approximate, so a small gap means little. Up and down is each document’s date, with later dates higher. One dated to a span sits at the middle of its span.',
    position:
      'On this slice, left to right is how far each document leans from FRUS, 1961–1963, vol. VI, toward FRUS, 1969–1976, vol. XII. Up and down is each document’s date, from 1860 to 1991, with later dates higher. The strip at the bottom holds the 455 dated before 1860.',
  };
  /** A point of the slice's: row 4, d1's, at 1,000 and 2,000; the rest at the middle. */
  function slicePoints() {
    const bytes = new ArrayBuffer(6 * 10);
    const view = new DataView(bytes);
    view.setInt16(4 * 6, 1_000, true);
    view.setInt16(4 * 6 + 2, 2_000, true);
    return new Response(bytes, { headers: { 'content-type': 'application/octet-stream' } });
  }
  const reveals = (url: URL) =>
    url.searchParams.get('document') === 'frus1961-63v06/d1'
      ? { lens: 'cluster', reveal: { key: 'frus1961-63v06/d1', revealed: true, point, camera: { x: 120, y: 210, halfExtent: 900 } } }
      : url.searchParams.get('document') === 'frus1969-76v12/d45'
        ? { lens: 'cluster', reveal: { key: 'frus1969-76v12/d45', revealed: true, point: far, camera: { x: -500, y: 600, halfExtent: 900 } } }
        : { lens: 'cluster' };

  it('sets the axis’s two poles from points’ cards, lays out the slice in the address, and goes back to the map', async () => {
    drawing();
    const server = serve({
      '/api/v1/semantic/map/regions/1': card,
      '/api/v1/semantic/map/request': reveals,
      '/api/v1/semantic/map/nearest': nearest,
      '/api/v1/semantic/map/slice': slice,
      '/api/v1/semantic/map/slice/points': slicePoints,
    });
    const { router } = renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    const card1 = await screen.findByRole('region', { name: point.headline });
    // What a slice adds, until one is drawn, and the two ends, the high one once the low is set.
    expect(within(card1).getByText(/^On the map no direction has a meaning\./)).toBeTruthy();
    const to = within(card1).getByRole('button', { name: '…to here' }) as HTMLButtonElement;
    expect(heldOff(to)).toBe(true);
    fireEvent.click(within(card1).getByRole('button', { name: 'Axis: from here' }));
    const axis = await screen.findByRole('region', { name: 'Axis' });
    expect(within(axis).getByText('FRUS, 1961–1963, vol. VI')).toBeTruthy();
    expect(within(axis).getByText(/^Select a document in a different volume and choose “…to here\.” The map will then display /)).toBeTruthy();
    expect(heldOff(to)).toBe(false);
    // The map names its regions, so its key sends the reader to their names.
    expect(await screen.findByText('Each color marks several regions, so go by the names on the map.')).toBeTruthy();
    // Another volume's document, from a region's card, as the high end: the server lays the slice out.
    const keys = screen.getByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = await screen.findByRole('region', { name: 'Region' });
    fireEvent.click(await within(region).findByRole('button', { name: 'Show on the map: Foreign Relations, 1969–1976, Volume XII · d45' }));
    const card45 = await screen.findByRole('region', { name: far.headline });
    fireEvent.click(within(card45).getByRole('button', { name: '…to here' }));
    await waitFor(() => expect(router.state.location.search).toEqual({ document: 'frus1961-63v06/d1', from: 'frus1961-63v06', to: 'frus1969-76v12' }));
    expect(await within(axis).findByText('FRUS, 1961–1963, vol. VI → FRUS, 1969–1976, vol. XII')).toBeTruthy();
    expect(await screen.findByText(slice.caveat ?? '')).toBeTruthy();
    await waitFor(() => expect(document.querySelector('.semantic-map-frame')?.getAttribute('data-layout')).toBe('slice:frus1961-63v06|frus1969-76v12'));
    // No names on a slice; its scale is drawn over the canvas, which jsdom gives no size (the browser suite reads it).
    expect(document.querySelector('.semantic-map-frame')?.getAttribute('data-names')).toBe('none');
    // So its key says what the colors are without them (S38a).
    expect(screen.getByText('Each color marks several of the semantic map’s regions, so a color alone does not say which.')).toBeTruthy();
    expect(screen.queryByText('Each color marks several regions, so go by the names on the map.')).toBeNull();
    const asked = server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).find((url) => url.pathname === '/api/v1/semantic/map/slice');
    expect(asked?.searchParams.get('from')).toBe('frus1961-63v06');
    expect(asked?.searchParams.get('to')).toBe('frus1969-76v12');
    // Back to the map: the poles cleared, the map's plane again, and the keyboard on the map.
    fireEvent.click(within(axis).getByRole('button', { name: 'Back to the map' }));
    await waitFor(() => expect(router.state.location.search).toEqual({ document: 'frus1961-63v06/d1' }));
    expect(screen.queryByRole('region', { name: 'Axis' })).toBeNull();
    expect(document.activeElement).toBe(keys);
    await waitFor(() => expect(document.querySelector('.semantic-map-frame')?.getAttribute('data-layout')).toBe('map'));
    expect(document.querySelector('.semantic-map-caveat')?.textContent).toBe(
      'Documents near each other are alike in meaning, but distance between far-apart regions means nothing.',
    );
    expect(screen.getByText('Each color marks several regions, so go by the names on the map.')).toBeTruthy();
  });

  it('leaves a reader who has gone to another page there as the slice comes (S36c)', async () => {
    drawing();
    const asked = gate();
    const coming = gate();
    serve({
      '/api/v1/semantic/map/request': reveals,
      '/api/v1/semantic/map/nearest': nearest,
      '/api/v1/semantic/map/slice': () => {
        asked.open();
        return coming.opened.then(() => slice);
      },
      '/api/v1/semantic/map/slice/points': slicePoints,
    });
    const { router } = renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    const shown = within(await screen.findByRole('region', { name: point.headline }));
    fireEvent.click(shown.getByRole('button', { name: 'Axis: from here' }));
    fireEvent.click(shown.getByRole('button', { name: '…to here' }));
    await asked.opened;
    fireEvent.click(screen.getByRole('link', { name: 'Search' }));
    await waitFor(() => expect(router.state.location.pathname).toBe('/search'));
    coming.open();
    await framesPass();
    expect(router.state.location.pathname).toBe('/search');
  });

  it('opens a slice the address names, and shows a document at its place on the slice', async () => {
    drawing();
    serve({ '/api/v1/semantic/map/request': reveals, '/api/v1/semantic/map/nearest': nearest, '/api/v1/semantic/map/slice': slice, '/api/v1/semantic/map/slice/points': slicePoints });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1&from=frus1961-63v06&to=frus1969-76v12');
    expect(await screen.findByRole('region', { name: point.headline })).toBeTruthy();
    const map = document.querySelector('.semantic-map-frame');
    await waitFor(() => expect(map?.getAttribute('data-marker')).toBe('1000 2000'));
    expect(map?.getAttribute('data-layout')).toBe('slice:frus1961-63v06|frus1969-76v12');
    // The regions' summary says what a point's place on the slice means, between the slice's two ends (FRUS-Explorer#2185),
    // in the server's words, to a screen reader; the slice's own caveat says it on screen.
    await waitFor(() => expect(document.querySelector('.semantic-regions-summary .visually-hidden')?.textContent).toBe(` ${slice.position}`));
    // On a slice, a point's card no longer says what a slice adds.
    expect(screen.queryByText(/^On the map no direction has a meaning\./)).toBeNull();
    // That names the years up the side and what the strip holds, so the axis's card doesn't say them again (S42b).
    expect(screen.getByRole('region', { name: 'Axis' }).querySelector('.visually-hidden')).toBeNull();
  });

  it('refuses two ends in one volume in the app’s words, and keeps the low end', async () => {
    drawing();
    serve({
      '/api/v1/semantic/map/request': reveals,
      '/api/v1/semantic/map/nearest': nearest,
      '/api/v1/semantic/map/slice': {
        from: 'frus1961-63v06',
        to: 'frus1961-63v06',
        fromName: point.volumeName,
        toName: point.volumeName,
        refusal: { reason: 'sameVolume', notice: 'An axis runs between two volumes, and both of these documents are in the same one. Pick a document from a different volume as the second end.' },
      },
    });
    const { router } = renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    const card1 = await screen.findByRole('region', { name: point.headline });
    fireEvent.click(within(card1).getByRole('button', { name: 'Axis: from here' }));
    fireEvent.click(within(card1).getByRole('button', { name: '…to here' }));
    const axis = await screen.findByRole('region', { name: 'Axis' });
    expect(await within(axis).findByText(/^An axis runs between two volumes, and both of these documents are in the same one\./)).toBeTruthy();
    expect(within(axis).getByRole('status').textContent).toMatch(/^An axis runs between two volumes/);
    expect(within(axis).getByText('FRUS, 1961–1963, vol. VI')).toBeTruthy();
    expect(router.state.location.search).toEqual({ document: 'frus1961-63v06/d1' });
    // The low end stands, so the high end may be chosen again.
    expect(heldOff(within(card1).getByRole('button', { name: '…to here' }))).toBe(false);
    // Clearing the axis takes the notice with it.
    fireEvent.click(within(axis).getByRole('button', { name: 'Clear axis and return to the map' }));
    expect(screen.queryByRole('region', { name: 'Axis' })).toBeNull();
  });

  it('lists a point’s nearest in meaning, each showing its point, and says why there are none', async () => {
    drawing();
    const server = serve({
      '/api/v1/semantic/map/request': reveals,
      '/api/v1/semantic/map/nearest': (url: URL) =>
        url.searchParams.get('document') === 'frus1961-63v06/d1' ? nearest : { document: url.searchParams.get('document'), neighbours: [], empty: 'noShard' },
      '/api/v1/semantic/map/regions/1': card,
    });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    const card1 = await screen.findByRole('region', { name: point.headline });
    const list = await within(card1).findByRole('list', { name: 'Nearest in meaning' });
    expect(within(list).getAllByRole('listitem').map((item) => item.textContent)).toEqual([
      '2. Letter From President Kennedy to Chairman Khrushchev87%',
      '10. Memorandum of Conversation60%',
    ]);
    expect(
      within(card1).getByText('This list covers only volumes this server has indexed and has a match file for. The series may hold nearer documents.'),
    ).toBeTruthy();
    fireEvent.click(within(list).getByRole('button', { name: '10. Memorandum of Conversation' }));
    await waitFor(() =>
      expect(
        server.mock.calls.some(([url]) => new URL(url, 'http://localhost').searchParams.get('document') === 'frus1969-76ve09p1/d10'),
      ).toBe(true),
    );
    // A point whose volume's match file the server lacks says so, under the list's name.
    const keys = screen.getByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = await screen.findByRole('region', { name: 'Region' });
    fireEvent.click(await within(region).findByRole('button', { name: 'Show on the map: Foreign Relations, 1969–1976, Volume XII · d45' }));
    const card45 = await screen.findByRole('region', { name: far.headline });
    expect(
      await within(card45).findByText('This list needs match files that aren’t on this server. Ask the person who runs it to restart or update it.'),
    ).toBeTruthy();
    expect(within(card45).getByRole('heading', { level: 3, name: 'Nearest in meaning' })).toBeTruthy();
  });

  it('says that no volume is indexed yet where the nearest have none to be found in, and says nothing where none is nearer (S38a)', async () => {
    drawing();
    serve({ '/api/v1/semantic/map/request': reveals, '/api/v1/semantic/map/nearest': { document: 'frus1961-63v06/d1', neighbours: [], empty: 'noIndex' } });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    const card1 = await screen.findByRole('region', { name: point.headline });
    expect(await within(card1).findByText('This list compares the volumes this server has indexed, and there are none yet.')).toBeTruthy();
    expect(within(card1).getByRole('heading', { level: 3, name: 'Nearest in meaning' })).toBeTruthy();
    cleanup();
    const answered = gate();
    serve({
      '/api/v1/semantic/map/request': reveals,
      '/api/v1/semantic/map/nearest': () => {
        answered.open();
        return { document: 'frus1961-63v06/d1', neighbours: [] };
      },
    });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    const again = await screen.findByRole('region', { name: point.headline });
    await answered.opened;
    await waitFor(() => expect(within(again).queryByText('Finding nearest documents…')).toBeNull());
    expect(within(again).queryByRole('heading', { level: 3, name: 'Nearest in meaning' })).toBeNull();
    expect(again.querySelector('.semantic-card-nearest')).toBeNull();
  });

  it('saves a region as a working corpus where the server keeps user data, and says where it is', async () => {
    drawing();
    const server = serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/regions/1': { ...card, total: 37_899, kept: 15_000, stopsIn: 'FRUS, 1943, China' },
      'POST /api/v1/me/working-corpora/region': {
        id: 'c1',
        name: 'berlin soviet access — Nov 25, 2026 at 9:41 AM',
        documentCount: 15_000,
        wasTruncatedAtCapture: true,
        totalMatchCountAtCapture: 37_899,
        truncationWarns: true,
        isMeaningCapture: false,
      },
    });
    renderAt('/analytics/semantic?volume=frus1961-63v06');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = await screen.findByRole('region', { name: 'Region' });
    fireEvent.click(await within(region).findByRole('button', { name: 'Save as Working Corpus' }));
    // The period inside the name's quotation marks, and the volume a corpus cut short stops in.
    const line = await within(region).findByText('Saved as “berlin soviet access — Nov 25, 2026 at 9:41 AM.” Find it under Working Corpora, where it can scope a search.');
    await waitFor(() => expect(document.activeElement).toBe(line));
    expect(
      within(region).getByText(
        'It has the first 15,000 of the region’s 37,899 documents, in order by volume, so it stops in FRUS, 1943, China. A working corpus can hold no more.',
      ),
    ).toBeTruthy();
    expect(within(region).queryByRole('button', { name: 'Save as Working Corpus' })).toBeNull();
    const [url, init] = server.mock.calls.find(([, init]) => init?.method === 'POST') ?? [];
    const asked = new URL(url ?? '', 'http://localhost');
    expect(asked.pathname).toBe('/api/v1/me/working-corpora/region');
    expect(asked.searchParams.get('volume')).toBe('frus1961-63v06');
    expect(JSON.parse(String(init?.body))).toMatchObject({ region: 1, layout: regions.layoutIdentity });
  });

  it('leaves the keyboard where the reader is, gone on before a region’s document is shown or its corpus saved, and says each (S36c)', async () => {
    drawing();
    const showing = gate();
    const saving = gate();
    const shown = { lens: 'cluster', reveal: { key: 'frus1961-63v06/d1', revealed: true, point, camera: { x: 120, y: 210, halfExtent: 900 } } };
    serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/regions/1': card,
      '/api/v1/semantic/map/request': (url: URL) => (url.searchParams.has('document') ? showing.opened.then(() => shown) : { lens: 'cluster' }),
      'POST /api/v1/me/working-corpora/region': () => saving.opened.then(() => ({ id: 'c1', name: 'berlin', documentCount: 2, isMeaningCapture: false })),
    });
    renderAt('/analytics/semantic');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    keys.focus();
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = within(await screen.findByRole('region', { name: 'Region' }));
    /** Presses a button of the card's from the keyboard, and goes back to the map before it is answered. */
    const pressAndLeave = (button: HTMLElement) => {
      button.focus();
      fireEvent.click(button);
      keys.focus();
    };
    pressAndLeave(await region.findByRole('button', { name: `Show on the map: ${point.title}` }));
    showing.open();
    expect(await screen.findByRole('heading', { level: 2, name: point.headline })).toBeTruthy();
    await waitFor(() => expect(lastSaid()).toBe(`${point.headline}. Its card is open after the map.`));
    await framesPass();
    expect(document.activeElement).toBe(keys);

    pressAndLeave(region.getByRole('button', { name: 'Save as Working Corpus' }));
    saving.open();
    const line = 'Saved as “berlin.” Find it under Working Corpora, where it can scope a search.';
    expect(await region.findByText(line)).toBeTruthy();
    await waitFor(() => expect(lastSaid()).toBe(line));
    expect(document.activeElement).toBe(keys);
  });

  it('offers no save on a server that keeps no user data', async () => {
    drawing();
    serve({ '/api/v1/me': { ...me, userData: false }, '/api/v1/semantic/map/regions/1': card });
    renderAt('/analytics/semantic');
    const keys = await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.focus(keys);
    fireEvent.keyDown(keys, { key: 'Enter' });
    const region = await screen.findByRole('region', { name: 'Region' });
    expect(await within(region).findByText('3 documents in the series')).toBeTruthy();
    expect(within(region).queryByRole('button', { name: 'Save as Working Corpus' })).toBeNull();
  });

  it('leaves the keyboard where the reader is, gone on before a lasso’s corpus is saved, and says it (S36c)', async () => {
    const saving = gate();
    const onSave = () => saving.opened.then(() => ({ id: 'c2', name: 'berlin soviet', documentCount: 2, isMeaningCapture: false, truncationWarns: false }));
    render(
      <>
        <p className="announcer" role="status" />
        <LassoCard capture={{ total: 2, kept: 2, regionNames: [] }} onSave={onSave} onDismiss={() => {}} />
      </>,
    );
    const save = screen.getByRole('button', { name: 'Save as Working Corpus' });
    save.focus();
    fireEvent.click(save);
    const dismiss = screen.getByRole('button', { name: 'Dismiss' });
    dismiss.focus();
    saving.open();
    expect(await screen.findByText('Saved as berlin soviet')).toBeTruthy();
    await waitFor(() => expect(lastSaid()).toBe('Saved as berlin soviet'));
    expect(document.activeElement).toBe(dismiss);
  });

  it('draws a lasso by pointer with Lasso on, says what it caught as the app’s card does, and saves it', async () => {
    drawing();
    // jsdom captures no pointer.
    Object.defineProperty(HTMLElement.prototype, 'setPointerCapture', { value: () => undefined, configurable: true, writable: true });
    const caught: SemanticMapLassoAnswer = {
      scoped: false,
      capture: {
        total: 19_120,
        kept: 15_000,
        stopsIn: 'FRUS, 1914–1920, Lansing Papers, vol. I.',
        regionNames: ['berlin soviet', 'spanish salazar'],
        coverage: { indexedCount: 80, totalCount: 15_000, missingVolumeIds: ['frus1969-76v12'], isComplete: false },
      },
    };
    const server = serve({
      '/api/v1/me': me,
      'POST /api/v1/semantic/map/lasso': caught,
      'POST /api/v1/me/working-corpora/lasso': { id: 'c2', name: 'berlin soviet, spanish salazar — Nov 25, 2026 at 9:42 AM', documentCount: 15_000 },
    });
    renderAt('/analytics/semantic');
    await screen.findByRole('listbox', { name: 'Semantic map' });
    const lasso = screen.getByRole('button', { name: 'Lasso' });
    expect(lasso.getAttribute('aria-pressed')).toBe('false');
    fireEvent.click(lasso);
    expect(lasso.getAttribute('aria-pressed')).toBe('true');
    const frame = document.querySelector('.semantic-map-frame') as HTMLElement;
    expect(frame.getAttribute('data-lassoing')).toBe('true');
    fireEvent.pointerDown(frame, { pointerId: 1, pointerType: 'mouse', button: 0, buttons: 1, clientX: 10, clientY: 10 });
    for (const [x, y] of [[12, 11], [60, 10], [60, 60], [10, 60]]) {
      fireEvent.pointerMove(frame, { pointerId: 1, pointerType: 'mouse', buttons: 1, clientX: x, clientY: y });
    }
    fireEvent.pointerUp(frame, { pointerId: 1, pointerType: 'mouse', button: 0, clientX: 10, clientY: 60 });
    const card = await screen.findByRole('region', { name: 'Lasso' });
    expect(within(card).getByRole('heading', { level: 2, name: '19,120 documents' })).toBeTruthy();
    expect(within(card).getByText('berlin soviet · spanish salazar')).toBeTruthy();
    expect(within(card).getByRole('img', { name: 'Source: computed by this app.' }).textContent).toContain('This app’s model');
    // Where a corpus of it would stop, said before one is made, with one period where the citation ends in its own.
    expect(
      within(card).getByText(
        'A working corpus can hold 15,000 documents. This one would have the first 15,000 of these 19,120, in order by volume, and stop in FRUS, 1914–1920, Lansing Papers, vol. I.',
      ),
    ).toBeTruthy();
    expect(within(card).getByText('80 of 15,000 documents indexed on this server')).toBeTruthy();
    // The stroke as it was sent: thinned at four pixels, its first point, then three more, the second dropped.
    const sent = server.mock.calls.find(([url, init]) => init?.method === 'POST' && String(url).includes('/semantic/map/lasso'));
    expect((JSON.parse(String(sent?.[1]?.body)) as { polygon: number[][] }).polygon).toHaveLength(4);
    fireEvent.click(within(card).getByRole('button', { name: 'Save as Working Corpus' }));
    const line = await within(card).findByText('Saved as berlin soviet, spanish salazar — Nov 25, 2026 at 9:42 AM');
    await waitFor(() => expect(document.activeElement).toBe(line.closest('p')));
    // Lasso off drops the card, as the app's toggle does.
    fireEvent.click(lasso);
    expect(screen.queryByRole('region', { name: 'Lasso' })).toBeNull();
  });

  it('says why a slice the address names could not be drawn, and draws the map', async () => {
    drawing();
    serve({
      '/api/v1/semantic/map/slice': slice,
      '/api/v1/semantic/map/slice/points': new ProblemAnswer(503, 'SEMANTIC_MAP_UNAVAILABLE', 'This server couldn’t read its data for this map: a test.'),
    });
    renderAt('/analytics/semantic?from=frus1961-63v06&to=frus1969-76v12');
    const axis = await screen.findByRole('region', { name: 'Axis' });
    expect(await within(axis).findByText('This server couldn’t read its data for this map: a test.')).toBeTruthy();
    expect(within(axis).queryByText(/^Select a document in a different volume/)).toBeNull();
    expect(document.querySelector('.semantic-map-frame')?.getAttribute('data-layout')).toBe('map');
  });

  it('never draws a slice again once the map has been, while the next slice comes', async () => {
    drawing();
    const other: SemanticMapSlice = { ...slice, from: 'frus1969-76v12', to: 'frus1961-63v06', fromName: far.volumeName, toName: point.volumeName };
    serve({
      '/api/v1/semantic/map/request': reveals,
      '/api/v1/semantic/map/nearest': nearest,
      '/api/v1/semantic/map/slice': (url: URL) => (url.searchParams.get('from') === 'frus1961-63v06' ? slice : other),
      // The second slice's points never come.
      '/api/v1/semantic/map/slice/points': (url: URL) => (url.searchParams.get('from') === 'frus1961-63v06' ? slicePoints() : new Promise(() => undefined)),
    });
    const { router } = renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1&from=frus1961-63v06&to=frus1969-76v12');
    const map = await waitFor(() => {
      const frame = document.querySelector('.semantic-map-frame');
      expect(frame?.getAttribute('data-layout')).toBe('slice:frus1961-63v06|frus1969-76v12');
      return frame;
    });
    const axis = await screen.findByRole('region', { name: 'Axis' });
    expect(within(axis).getByRole('status').textContent).toBe('Laid out from FRUS, 1961–1963, vol. VI, to FRUS, 1969–1976, vol. XII.');
    fireEvent.click(within(axis).getByRole('button', { name: 'Back to the map' }));
    await waitFor(() => expect(map?.getAttribute('data-layout')).toBe('map'));
    // The next slice, laid out but its points on their way: the map stays drawn, and the card says it is coming.
    await router.navigate({ to: '/analytics/semantic', search: { document: 'frus1961-63v06/d1', from: 'frus1969-76v12', to: 'frus1961-63v06' } });
    const coming = await screen.findByRole('region', { name: 'Axis' });
    await waitFor(() => expect(within(coming).getByRole('status').textContent).toBe('Laying out the slice…'));
    expect(map?.getAttribute('data-layout')).toBe('map');
  });

  /** A lasso drawn round the map by the pointer, which jsdom captures none of. */
  function drawLasso() {
    Object.defineProperty(HTMLElement.prototype, 'setPointerCapture', { value: () => undefined, configurable: true, writable: true });
    const frame = document.querySelector('.semantic-map-frame') as HTMLElement;
    fireEvent.pointerDown(frame, { pointerId: 1, pointerType: 'mouse', button: 0, buttons: 1, clientX: 10, clientY: 10 });
    for (const [x, y] of [[60, 10], [60, 60], [10, 60]]) fireEvent.pointerMove(frame, { pointerId: 1, pointerType: 'mouse', buttons: 1, clientX: x, clientY: y });
    fireEvent.pointerUp(frame, { pointerId: 1, pointerType: 'mouse', button: 0, clientX: 10, clientY: 60 });
  }

  it('says what a lasso caught once, and not as the reader comes back to its card from the Timeline (S36c)', async () => {
    drawing();
    serve({ 'POST /api/v1/semantic/map/lasso': { scoped: false, capture: { total: 3, kept: 3, regionNames: ['berlin soviet'] } } satisfies SemanticMapLassoAnswer });
    const heard = hearing();
    renderAt('/analytics/semantic');
    await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.click(screen.getByRole('button', { name: 'Lasso' }));
    drawLasso();
    const caught = '3 documents. Its card is open after the map.';
    await waitFor(() => expect(heard).toEqual([caught]), { timeout: 2_000 });
    fireEvent.click(screen.getByRole('radio', { name: 'Timeline' }));
    await waitFor(() => expect(screen.queryByRole('region', { name: 'Lasso' })).toBeNull());
    fireEvent.click(screen.getByRole('radio', { name: 'Meaning' }));
    expect(await screen.findByRole('region', { name: 'Lasso' })).toBeTruthy();
    await new Promise((resolve) => setTimeout(resolve, 900));
    expect(heard).toEqual([caught]);
    drawLasso();
    await waitFor(() => expect(heard).toEqual([caught, caught]), { timeout: 2_000 });
  });

  it('drops a lasso’s answer still on its way when Lasso is turned off, and says why a lasso could not be read', async () => {
    drawing();
    let answer: (value: SemanticMapLassoAnswer) => void = () => undefined;
    let fail = false;
    serve({
      'POST /api/v1/semantic/map/lasso': () =>
        fail
          ? new ProblemAnswer(400, 'INVALID_PARAMETER', 'polygon: each point is two finite numbers on the map’s grid')
          : new Promise<SemanticMapLassoAnswer>((resolve) => {
              answer = resolve;
            }),
    });
    renderAt('/analytics/semantic');
    await screen.findByRole('listbox', { name: 'Semantic map' });
    const lasso = screen.getByRole('button', { name: 'Lasso' });
    const gathering = () => screen.getAllByRole('status').some((status) => status.textContent === 'Gathering what the lasso enclosed…');
    fireEvent.click(lasso);
    drawLasso();
    await waitFor(() => expect(gathering()).toBe(true));
    fireEvent.click(lasso);
    answer({ scoped: false, capture: { total: 3, kept: 3, regionNames: ['berlin soviet'] } });
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(screen.queryByRole('region', { name: 'Lasso' })).toBeNull();
    // A lasso the server refuses says why, as an alert.
    fail = true;
    fireEvent.click(lasso);
    drawLasso();
    expect(await screen.findByText('polygon: each point is two finite numbers on the map’s grid')).toBeTruthy();
    expect(screen.getByRole('alert').textContent).toMatch(/^The lasso couldn’t be read\./);
    // One refused once another scope is chosen says nothing there.
    fail = false;
    drawLasso();
    await waitFor(() => expect(gathering()).toBe(true));
    expect(screen.queryByRole('alert')).toBeNull();
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(gathering()).toBe(false));
    answer(new ProblemAnswer(400, 'INVALID_PARAMETER', 'A refusal come too late.') as unknown as SemanticMapLassoAnswer);
    await new Promise((resolve) => setTimeout(resolve, 50));
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('exports the regions’ CSV under the scope with the lens drawn', async () => {
    drawing();
    const server = serve({
      '/api/v1/semantic/map/export': () =>
        new Response('# Semantic map regions\nRegion,Terms\n', {
          headers: { 'content-type': 'text/csv', 'content-disposition': 'attachment; filename="FRUS-Analytics-Semantic-map-regions-2026-11-25.csv"' },
        }),
    });
    renderAt('/analytics/semantic?volume=frus1961-63v06&lens=era');
    await screen.findByRole('listbox', { name: 'Semantic map' });
    fireEvent.click(screen.getByRole('button', { name: 'Export map data' }));
    expect(await screen.findByRole('menuitem', { name: 'Figure (PNG)…' })).toBeTruthy();
    fireEvent.click(screen.getByRole('menuitem', { name: 'Chart data (CSV)…' }));
    await waitFor(() => expect(saved.files).toEqual([{ name: 'FRUS-Analytics-Semantic-map-regions-2026-11-25.csv' }]));
    const asked = server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).find((url) => url.pathname === '/api/v1/semantic/map/export');
    expect(asked?.searchParams.get('volume')).toBe('frus1961-63v06');
    expect(asked?.searchParams.get('lens')).toBe('era');
    expect(asked?.searchParams.get('timeZone')).toBeTruthy();
  });
});

/** The same, its map 800 by 600, so that the frame says the view drawn in it (`data-view`). */
function sized() {
  drawing();
  vi.stubGlobal(
    'ResizeObserver',
    class {
      readonly callback: ResizeObserverCallback;
      constructor(callback: ResizeObserverCallback) {
        this.callback = callback;
      }
      observe(target: Element) {
        const entry = { target, contentRect: { width: 800, height: 600 }, devicePixelContentBoxSize: [{ inlineSize: 800, blockSize: 600 }] };
        queueMicrotask(() => this.callback([entry as unknown as ResizeObserverEntry], this as unknown as ResizeObserver));
      }
      disconnect() {}
    },
  );
  vi.spyOn(Element.prototype, 'getBoundingClientRect').mockReturnValue(new DOMRect(0, 0, 800, 600));
}

describe('the reader’s own sets (S34b)', () => {
  const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
  const tag = '6F9619FF-8B86-D011-B42D-00C04FC964FF';
  const collection = '0E984725-C51C-4BF4-9960-E1C80E27ABA0';
  const corpus = 'A3BB189E-8BF9-3888-9912-ACE4E6543002';
  const search = '7C9E6679-7425-40DE-944B-E07FC1F90AE7';
  const sets = {
    tags: [{ id: tag, name: 'Berlin' }],
    collections: [{ id: collection, name: 'Crisis Reading' }],
    workingCorpora: [{ id: corpus, name: 'Lassoed — Dec 8, 2026 at 9:41 AM' }],
    savedSearches: [{ id: search, name: 'Untitled' }],
  };

  it('lists the reader’s sets under Your Research, in its order, and scopes the map to one by its record and name', async () => {
    drawing();
    const server = serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': sets,
      '/api/v1/semantic/map/scope': (url: URL) =>
        url.searchParams.get('scopeRecord') === `tag:${tag}`
          ? { ...whole, label: 'Berlin', documentCount: 2, volumeCount: 1, summary: 'In scope: the tag’s 2 documents on the map, in 1 volume.', scopeRecord: `tag:${tag}`, markers: [4, 7] }
          : whole,
      '/api/v1/semantic/map/frame': { camera: { x: 120, y: 210, halfExtent: 900 } },
    });
    const { router } = renderAt('/analytics/semantic');
    // Open before the reader's sets come, which come into it as it stands (S38f).
    fireEvent.click(await screen.findByRole('button', { name: /^Analysis scope / }));
    await screen.findByRole('heading', { name: 'Your Research: Tag' });
    const groups = scopeLists('Analysis scope').map(([heading]) => heading).filter((label) => label.startsWith('Your Research'));
    expect(groups).toEqual(['Your Research: Tag', 'Your Research: Collection', 'Your Research: Working Corpus', 'Your Research: Saved Search']);
    // Chosen by the keyboard alone.
    await keyScope('Analysis scope', 'berlin', 'Berlin');
    await waitFor(() => expect(router.state.location.search).toEqual({ scopeRecord: `tag:${tag}`, scopeLabel: 'Berlin' }));
    expect(document.activeElement).toBe(scopePicker('Analysis scope'));
    const line = await screen.findByText('In scope: the tag’s 2 documents on the map, in 1 volume.');
    expect(line.className).toBe('semantic-scope-summary');
    expect(scopeShown('Analysis scope')).toBe(`set:tag:${tag}`);
    // Its small scope's documents ringed, and its frame asked for on the map's own plane.
    await waitFor(() => expect(document.querySelector('.semantic-map-frame')?.getAttribute('data-markers')).toBe('2'));
    await waitFor(() => {
      const framed = server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).find((url) => url.pathname === '/api/v1/semantic/map/frame');
      expect(framed?.searchParams.get('scopeRecord')).toBe(`tag:${tag}`);
      expect(framed?.searchParams.get('scopeLabel')).toBe('Berlin');
    });
    // A scope of volumes leaves the set.
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(router.state.location.search).toEqual({ administration: 'nixon' }));
  });

  it('lists the reader’s sets first and the volumes last, since a browser’s menu lays every list out (S37b)', async () => {
    drawing();
    serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': sets,
      '/api/v1/me/volume-scopes': { total: 1, items: [{ id: search, name: 'Asia', volumeIds: ['frus1961-63v06'] }] },
      '/api/v1/analytics/archives/context': {
        subseries: [
          { name: '1894', volumes: [{ id: 'frus1894Nicaragua', title: 'Affairs in Nicaragua' }] },
          { name: '1961-63', volumes: [{ id: 'frus1961-63v06', title: 'Kennedy-Khrushchev Exchanges' }] },
        ],
        topics: [{ label: 'Arms Control', items: [{ subcategory: 'Nuclear Testing', label: 'Nuclear Testing (1 of 2 indexed)', indexed: 1, total: 2 }] }],
        seriesVolumeIds: ['frus1894Nicaragua', 'frus1961-63v06'],
      },
    });
    renderAt('/analytics/semantic');
    fireEvent.click(await screen.findByRole('button', { name: /^Analysis scope / }));
    await screen.findByRole('heading', { name: 'Your Research: Tag' });
    await screen.findByRole('heading', { name: 'My Volume Scopes' });
    // The reader's own and the presidencies open, the long lists folded, as the app's submenus are (S38f).
    expect(scopeLists('Analysis scope').map(([heading]) => heading)).toEqual([
      '', 'Your Research: Tag', 'Your Research: Collection', 'Your Research: Working Corpus', 'Your Research: Saved Search', 'My Volume Scopes', 'Administration',
      'By Subseries', 'By Subject ▸ Arms Control', 'By Volume ▸ 1894', 'By Volume ▸ 1961-63',
    ]);
    expect(scopeShown('Analysis scope')).toBe('whole');
    // A volume chosen from its folded list.
    pickScope('Analysis scope', 'volume:frus1894Nicaragua');
    await waitFor(() => expect(scopeShown('Analysis scope')).toBe('volume:frus1894Nicaragua'));
  });

  it('reads a set whose record has gone as gone, under the name its address carried', async () => {
    drawing();
    serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': { tags: [], collections: [], workingCorpora: [], savedSearches: [] },
      '/api/v1/semantic/map/scope': {
        ...whole, label: 'Old Tag', documentCount: 0, volumeCount: 0, regions: [], scopeRecord: `tag:${tag}`, markers: [],
        summary: 'This tag has been deleted, here or on another device, so nothing is in scope.',
      },
      '/api/v1/semantic/map/frame': {},
    });
    renderAt(`/analytics/semantic?scopeRecord=tag%3A${tag}&scopeLabel=Old%20Tag`);
    const line = await screen.findByText('This tag has been deleted, here or on another device, so nothing is in scope.');
    expect(line.className).toBe('semantic-scope-summary is-empty');
    // With no region to choose the map is no list box, which would need one, and keeps its keys (S36c).
    expect((await screen.findByRole('group', { name: 'Semantic map' })).tabIndex).toBe(0);
    expect(screen.queryByRole('listbox', { name: 'Semantic map' })).toBeNull();
    expect(scopeShown('Analysis scope')).toBe(`set:tag:${tag}`);
    expect(screen.getByRole('button', { name: 'Analysis scope Old Tag' })).toBe(scopePicker('Analysis scope'));
    expect(scopeLists('Analysis scope').some(([heading]) => heading.startsWith('Your Research'))).toBe(false);
  });

  it('frames a set the address names on the map’s plane when the slice it names is refused', async () => {
    drawing();
    const server = serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': sets,
      '/api/v1/semantic/map/scope': { ...whole, label: 'Berlin', documentCount: 2, volumeCount: 1, summary: 'In scope: the tag’s 2 documents on the map, in 1 volume.', scopeRecord: `tag:${tag}`, markers: [4, 7] },
      '/api/v1/semantic/map/slice': {
        from: 'frus1961-63v06',
        to: 'frus1961-63v06',
        fromName: point.volumeName,
        toName: point.volumeName,
        refusal: { reason: 'sameVolume', notice: 'An axis runs between two volumes, and both of these documents are in the same one. Pick a document from a different volume as the second end.' },
      },
      '/api/v1/semantic/map/frame': { camera: { x: 120, y: 210, halfExtent: 900 } },
    });
    renderAt(`/analytics/semantic?scopeRecord=tag%3A${tag}&scopeLabel=Berlin&from=frus1961-63v06&to=frus1961-63v06`);
    expect(await screen.findByText(/^An axis runs between two volumes/)).toBeTruthy();
    // The frame owed on the refused slice is asked for on the plane drawn instead, as the app frames it.
    await waitFor(() => {
      const framed = server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).filter((url) => url.pathname === '/api/v1/semantic/map/frame');
      expect(framed).toHaveLength(1);
      expect(framed[0]?.searchParams.get('scopeRecord')).toBe(`tag:${tag}`);
      expect(framed[0]?.searchParams.has('from')).toBe(false);
    });
  });

  it('owes a set reached by the address alone its frame, as one chosen from the menu', async () => {
    drawing();
    const server = serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': sets,
      '/api/v1/semantic/map/scope': (url: URL) => ({
        ...whole, label: url.searchParams.get('scopeLabel') ?? '', documentCount: 2, volumeCount: 1, scopeRecord: url.searchParams.get('scopeRecord') ?? undefined,
        summary: `In scope: ${url.searchParams.get('scopeLabel') ?? ''}.`, markers: [4, 7],
      }),
      '/api/v1/semantic/map/frame': { camera: { x: 120, y: 210, halfExtent: 900 } },
    });
    const { router } = renderAt(`/analytics/semantic?scopeRecord=tag%3A${tag}&scopeLabel=Berlin`);
    const frames = () => server.mock.calls.map(([url]) => new URL(url, 'http://localhost')).filter((url) => url.pathname === '/api/v1/semantic/map/frame').map((url) => url.searchParams.get('scopeRecord'));
    await waitFor(() => expect(frames()).toEqual([`tag:${tag}`]));
    // Another set by the address, as Back or Forward reaches one: framed in its turn.
    await router.navigate({ to: '/analytics/semantic', search: { scopeRecord: `collection:${collection}`, scopeLabel: 'Crisis Reading' } });
    expect(await screen.findByText('In scope: Crisis Reading.')).toBeTruthy();
    await waitFor(() => expect(frames()).toEqual([`tag:${tag}`, `collection:${collection}`]));
    // A scope of volumes by the address owes none.
    await router.navigate({ to: '/analytics/semantic', search: { administration: 'nixon' } });
    await waitFor(() => expect(router.state.location.search).toEqual({ administration: 'nixon' }));
    expect(frames()).toHaveLength(2);
  });

  it('keeps a set’s frame for the map shown again, until a move or another scope lets it go (S39a)', async () => {
    sized();
    const server = serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': sets,
      '/api/v1/semantic/map/scope': (url: URL) =>
        url.searchParams.has('scopeRecord') ? { ...whole, label: 'Berlin', documentCount: 2, volumeCount: 1, scopeRecord: `tag:${tag}`, markers: [4, 7] } : whole,
      '/api/v1/semantic/map/scope/flags': () => new Response(new Uint8Array(10), { headers: { 'content-type': 'application/octet-stream' } }),
      '/api/v1/semantic/map/frame': { camera: { x: 120, y: 210, halfExtent: 5_000 } },
    });
    renderAt(`/analytics/semantic?scopeRecord=tag%3A${tag}&scopeLabel=Berlin`);
    const show = await screen.findByRole('group', { name: 'Show' });
    const mapFrame = async () => {
      await screen.findByRole('listbox', { name: 'Semantic map' });
      return document.querySelector<HTMLElement>('.semantic-map-frame')!;
    };
    const showAgain = async () => {
      fireEvent.click(within(show).getByRole('radio', { name: 'Timeline' }));
      await waitFor(() => expect(document.querySelector('.semantic-map-frame')).toBeNull());
      fireEvent.click(within(show).getByRole('radio', { name: 'Meaning' }));
      return mapFrame();
    };
    const framed = () => server.mock.calls.filter(([url]) => url.startsWith('/api/v1/semantic/map/frame')).length;
    let frame = await mapFrame();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('6.000 120 210'));
    // Shown again before any move, the map opens on the set's frame, where the reader left it, and asks for it no more.
    frame = await showAgain();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('6.000 120 210'));
    expect(framed()).toBe(1);
    // Another scope lets the frame go: shown again, the map opens whole.
    pickScope('Analysis scope', 'administration:nixon');
    await waitFor(() => expect(frame.getAttribute('data-scope')).toBe('administration:nixon'));
    frame = await showAgain();
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('1.000 0 0'));
    // The set chosen again is owed its frame again, and a move lets that go too.
    pickScope('Analysis scope', `set:tag:${tag}`);
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('6.000 120 210'));
    expect(framed()).toBe(2);
    fireEvent.keyDown(screen.getByRole('listbox', { name: 'Semantic map' }), { key: '0' });
    await waitFor(() => expect(frame.getAttribute('data-view')).toBe('1.000 0 0'));
    frame = await showAgain();
    await waitFor(() => expect(frame.getAttribute('data-scope')).toBe(`set:tag:${tag}`));
    await waitFor(() => expect(frame.getAttribute('data-view')).toBeTruthy());
    expect(frame.getAttribute('data-view')).toBe('1.000 0 0');
    expect(framed()).toBe(2);
  });

  it('says a saved search is running until its set is read, and never the last scope’s line meanwhile', async () => {
    drawing();
    let answer: (value: SemanticMapScope) => void = () => undefined;
    serve({
      '/api/v1/me': me,
      '/api/v1/semantic/map/sets': sets,
      '/api/v1/semantic/map/scope': (url: URL) =>
        url.searchParams.get('scopeRecord') === `savedSearch:${search}`
          ? new Promise<SemanticMapScope>((resolve) => {
              answer = resolve;
            })
          : { ...whole, label: 'Foreign Relations, 1961–1963, Volume VI', volumeIds: ['frus1961-63v06'], documentCount: 3, volumeCount: 1, summary: 'In scope: all 3 documents on the map from 1 of the series’ 553 volumes.' },
      '/api/v1/semantic/map/frame': {},
    });
    renderAt('/analytics/semantic?volume=frus1961-63v06');
    expect(await screen.findByText('In scope: all 3 documents on the map from 1 of the series’ 553 volumes.')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: /^Analysis scope / }));
    await screen.findByRole('heading', { name: 'Your Research: Saved Search' });
    pickScope('Analysis scope', `set:savedSearch:${search}`);
    // Shown in the line's place, and said in a status region that was there before the words.
    await waitFor(() => expect(document.querySelector('.semantic-scope-summary')?.textContent).toBe('Running the saved search…'));
    expect(screen.getAllByRole('status').some((region) => region.textContent === 'Running the saved search…')).toBe(true);
    expect(document.querySelector('.semantic-scope-summary')?.getAttribute('role')).toBeNull();
    expect(screen.queryByText('In scope: all 3 documents on the map from 1 of the series’ 553 volumes.')).toBeNull();
    answer({ ...whole, label: 'Untitled', documentCount: 0, volumeCount: 0, regions: [], scopeRecord: `savedSearch:${search}`, summary: 'The search ran over the 3 volumes indexed on this server. No mapped documents in this scope.' });
    expect(await screen.findByText('The search ran over the 3 volumes indexed on this server. No mapped documents in this scope.')).toBeTruthy();
    expect(screen.queryByText('Running the saved search…')).toBeNull();
  });

  it('opens a point’s region in Browse from its card, under the layout its id was minted in, and offers none between regions', async () => {
    drawing();
    const between: SemanticMapPoint = { ...point, regionId: undefined, regionName: undefined };
    serve({
      '/api/v1/semantic/map/request': (url: URL) => ({
        lens: 'cluster',
        reveal: { key: url.searchParams.get('document'), revealed: true, point: url.searchParams.get('document') === 'frus1961-63v06/d1' ? point : between, camera: { x: 120, y: 210, halfExtent: 900 } },
      }),
    });
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd1');
    const card = await screen.findByRole('region', { name: point.headline });
    const browse = within(card).getByRole('link', { name: 'Show Cluster in Browse' });
    expect(browse.getAttribute('href')).toBe(`/browse/clusters/1?layout=${encodeURIComponent(regions.layoutIdentity)}`);
    cleanup();
    renderAt('/analytics/semantic?document=frus1961-63v06%2Fd2');
    const other = await screen.findByRole('region', { name: point.headline });
    expect(within(other).getByText('Between regions')).toBeTruthy();
    expect(within(other).queryByRole('link', { name: 'Show Cluster in Browse' })).toBeNull();
  });
});

describe('the axis’s card (S32a)', () => {
  const said = (scale: Omit<NonNullable<SemanticMapSlice['scale']>, 'height'>, height: 'documentDates' | 'volumeYears' = 'volumeYears') => {
    render(<AxisCard slice={{ from: 'frus1861', to: 'frus1862' }} scale={{ ...scale, height }} laying={false} onClear={() => {}} />);
    const text = screen.getByRole('region', { name: 'Axis' }).querySelector('.visually-hidden')?.textContent;
    cleanup();
    return text;
  };

  it('says the years of a slice laid out by its volumes’ and its undated documents, or that no volume on it has a year to place it by', () => {
    expect(said({ minYear: 1861, maxYear: 1862, undatedCount: 0, hasDatedYears: true })).toBe('Up the side, the years 1861 to 1862.');
    expect(said({ minYear: 1861, maxYear: 1862, undatedCount: 1_204, hasDatedYears: true })).toBe(
      'Up the side, the years 1861 to 1862, and 1,204 documents of undated volumes below them.',
    );
    expect(said({ minYear: 0, maxYear: 0, undatedCount: 1, hasDatedYears: false })).toBe(
      'No volume on the slice has a coverage year, so its 1 document is in the undated row at the bottom.',
    );
    expect(said({ minYear: 0, maxYear: 0, undatedCount: 2_310, hasDatedYears: false })).toBe(
      'No volume on the slice has a coverage year, so its 2,310 documents are in the undated row at the bottom.',
    );
  });

  it('leaves the years of the documents’ own dates to the line over the list of regions (S42b)', () => {
    expect(said({ minYear: 1860, maxYear: 1991, undatedCount: 3, hasDatedYears: true }, 'documentDates')).toBeUndefined();
    expect(said({ minYear: 0, maxYear: 0, undatedCount: 3, hasDatedYears: false }, 'documentDates')).toBeUndefined();
  });
});
