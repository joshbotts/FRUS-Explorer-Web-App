// The semantic map (PLAN's S28b): the bundled map's 314,616 points, one binary answer of six bytes a point, and its 140
// regions, read on the server through SemanticVectorsKit and refused there, both alike, when the map's files and the
// bundled vectors disagree. Neither changes while the server runs, so each is fetched once a session.
import { infiniteQueryOptions, keepPreviousData, type QueryClient, queryOptions } from '@tanstack/react-query';
import type { AnalyticsPlate } from './analytics';
import type { ArchivalScope } from './archivalAnalytics';
import { request } from './base';
import { ApiError, getFile, getJSON } from './client';
import { appendScope } from './personAnalytics';
import type { EditorClient } from './roles';
import type { CorpusCoverage, WorkingCorpus } from './searchSets';
import { change } from './userData';

/** A region of the map, as the map's index has it. */
export interface SemanticMapRegion {
  /** The id a point's region names. */
  id: number;
  /** Its four terms, most distinctive first. */
  terms: string[];
  documentCount: number;
  /** Its centre on the map's grid. */
  centreX: number;
  centreY: number;
  /** Documents per coverage era, by the era's number. */
  eraCounts: Record<string, number>;
}

/** `GET /api/v1/semantic/map/regions`. */
export interface SemanticMapRegions {
  /** The layout's identity: the vectors' digest, the day it was made and its count. */
  layoutIdentity: string;
  generated: string;
  documentCount: number;
  /** The documents between regions. */
  unclusteredCount: number;
  /** Half the grid's width: every coordinate lies within it of zero. */
  gridExtent: number;
  method: string;
  clustering: string;
  /** By id. */
  regions: SemanticMapRegion[];
}

/** Bytes a point takes in the points' answer: int16 x, int16 y and uint16 region, little-endian. */
export const bytesPerPoint = 6;

/** `GET /api/v1/semantic/map`: the points, as the server sends them. Throws an `ApiError` for an error status. */
export async function semanticMapPoints(signal?: AbortSignal): Promise<ArrayBuffer> {
  const response = await request('/api/v1/semantic/map', { signal, headers: { Accept: 'application/octet-stream' } });
  if (!response.ok) throw await ApiError.from(response);
  return response.arrayBuffer();
}

export const semanticMapRegionsQuery = queryOptions({
  queryKey: ['semanticMap', 'regions'],
  queryFn: ({ signal }) => getJSON<SemanticMapRegions>('/api/v1/semantic/map/regions', undefined, signal),
  staleTime: Infinity,
  retry: false,
});

export const semanticMapPointsQuery = queryOptions({
  queryKey: ['semanticMap', 'points'],
  queryFn: ({ signal }) => semanticMapPoints(signal),
  staleTime: Infinity,
  // 1.9 MB, kept while the page is open and for a few minutes after, as it is.
  gcTime: 5 * 60_000,
  structuralSharing: false,
  retry: false,
});

// ─── The map's reading (PLAN's S28c) ─────────────────────────────────────────
// Each answer the kit's (FRUSCoreKit's `Semantic/`, S28a), computed on the server over the bundled map, the vectors'
// index, the catalogue, the bundled source-provenance aggregate and the volumes the server serves.

/** A lens the picker offers, with what its colours mean (`GET /api/v1/semantic/map/reading`). */
export interface SemanticMapLens {
  /** The kit's raw value. */
  id: string;
  name: string;
  /** The key's entries, in palette order. */
  legend: string[];
  /** What the lens measures, under the key of a map that names its regions; and where none is named, as on a slice. */
  caption?: string;
  captionWithoutNames?: string;
  /** Whether the key names every colour: not the regions', which cycle through the palette. */
  namesEveryColour: boolean;
  /** The sixteen slots' colours, red, green, blue and alpha, each 0 to 1. */
  palette: [number, number, number, number][];
}

export interface SemanticMapReadingContext {
  layoutIdentity: string;
  lenses: SemanticMapLens[];
  /** The administration menu's presidencies, with the volumes of each the map places. */
  administrations: { id: string; president: string; mappedVolumes: number }[];
  mappedVolumes: number;
}

/** A region the keyboard's list and the regions' table name, counted in the scope (`GET /api/v1/semantic/map/scope`). */
export interface SemanticMapListedRegion {
  id: number;
  name: string;
  documentCount: number;
  accessibilityLabel: string;
  accessibilityValue: string;
}

export interface SemanticMapScope {
  /** The scope's name: for one of the reader's sets, its name now, or the name it was chosen by once its record has gone. */
  label?: string;
  volumeIds?: string[];
  documentCount: number;
  volumeCount: number;
  mappedVolumes: number;
  /** The kit's sentence, under a scope alone: for a set, the set's line, or that its record has gone. */
  summary?: string;
  /** Documents in the scope by region id, under a scope alone. */
  regionCounts?: Record<string, number>;
  /** Every region with a document in the scope, largest first. */
  regions: SemanticMapListedRegion[];
  /** Of the scope's documents, or the map's, those the regions hold and those between regions, which no region lists. */
  inRegions: number;
  betweenRegions: number;
  /** Since S34b, the set the scope is, `<kind>:<id>`, under one of the reader's own sets. */
  scopeRecord?: string;
  /** Since S34b, the rows a small scope's documents are ringed on, in row order (`SemanticMapMarkers.rows`), under a scope alone. */
  markers?: number[];
}

/** One region's name for a view, at its middle in the view's CSS pixels (`GET /api/v1/semantic/map/labels`). */
export interface SemanticMapLabel {
  id: number;
  text: string;
  x: number;
  y: number;
  documentCount: number;
}

/** A point's card (`GET /api/v1/semantic/map/pick`). */
export interface SemanticMapPoint {
  row: number;
  volumeId: string;
  documentId: string;
  /** Its place on the grid. */
  x: number;
  y: number;
  regionId?: number;
  regionName?: string;
  headline: string;
  ids: string;
  /** Its volume by its short citation, as the axis's card names a pole. */
  volumeName: string;
  /** The document's own heading, where the server serves it. */
  title?: string;
  served: boolean;
}

export interface SemanticMapCameraAnswer {
  x: number;
  y: number;
  halfExtent: number;
}

/** Where the map a link names opens (`GET /api/v1/semantic/map/request`). */
export interface SemanticMapRequestAnswer {
  lens: string;
  scopeLabel?: string;
  /** A document it reveals; for a page the map has no point for, what the notice says of it. */
  reveal?: {
    key: string;
    revealed: boolean;
    point?: SemanticMapPoint;
    camera?: SemanticMapCameraAnswer;
    /** Its day on the Timeline, as `yyyy-MM-dd` (S42b): none where the series dates it to no single day. */
    day?: string;
    detail?: string;
  };
  focus?: { region: number; focused: boolean; camera?: SemanticMapCameraAnswer };
}

/** A region's card, with a page of its documents in the scope (`GET /api/v1/semantic/map/regions/{id}`). */
export interface SemanticMapRegionCard {
  id: number;
  name: string;
  countSummary: string;
  eraRows: { label: string; count: string }[];
  /** Its documents in the scope, and those the card lists and a corpus keeps, 15,000 at most. */
  total: number;
  kept: number;
  /** Where a corpus leaves some out, the volume it stops in, by its short citation. */
  stopsIn?: string;
  offset: number;
  documents: { volumeId: string; documentId: string; headline: string; title?: string; served: boolean }[];
}

/** One of the reader's own sets as the map's scope (L77): its record, `<kind>:<id>`, and the name it was chosen by. */
export interface SemanticMapSetScope {
  kind: 'set';
  record: string;
  label?: string;
}

/**
 * The scope a map is read under: the analytics scope menu's, or a presidency's, as Archival Analytics names them; or
 * since S34b one of the reader's own sets.
 */
export type SemanticMapScopeAsk = ArchivalScope | SemanticMapSetScope | undefined;

/** A scope's parameters, as Archival Analytics sends them, or a set's record with the name it was chosen by. */
export function scopeParams(scope: SemanticMapScopeAsk): URLSearchParams {
  const params = new URLSearchParams();
  if (scope?.kind === 'administration') params.set('administration', scope.id);
  else if (scope?.kind === 'set') {
    params.set('scopeRecord', scope.record);
    if (scope.label) params.set('scopeLabel', scope.label);
  } else appendScope(params, scope);
  return params;
}

/**
 * How long a scope's answers are kept: a set's documents change as the reader works, so its answers are asked again
 * whenever a page shows them, as the app reads a set when it is chosen; a scope of volumes changes only with the series.
 */
export function keptFor(scope: SemanticMapScopeAsk): number {
  return scope?.kind === 'set' ? 0 : Infinity;
}

/** One of the reader's sets as the Your Research menu lists it (`GET /api/v1/semantic/map/sets`). */
export interface SemanticMapSetItem {
  id: string;
  name: string;
}

/** The reader's sets by kind, each list in the app's menu's order. */
export interface SemanticMapSets {
  tags: SemanticMapSetItem[];
  collections: SemanticMapSetItem[];
  workingCorpora: SemanticMapSetItem[];
  savedSearches: SemanticMapSetItem[];
}

export const semanticMapSetsQuery = queryOptions({
  queryKey: ['semanticMap', 'sets'],
  queryFn: ({ signal }) => getJSON<SemanticMapSets>('/api/v1/semantic/map/sets', undefined, signal),
  // The reader's sets change wherever they work, so the menu is asked again whenever the map is opened.
  staleTime: 0,
  retry: false,
});

async function bytes(path: string, params: URLSearchParams, signal?: AbortSignal): Promise<Uint8Array> {
  const query = params.toString();
  const response = await request(query ? `${path}?${query}` : path, { signal, headers: { Accept: 'application/octet-stream' } });
  if (!response.ok) throw await ApiError.from(response);
  return new Uint8Array(await response.arrayBuffer());
}

export const semanticMapReadingQuery = queryOptions({
  queryKey: ['semanticMap', 'reading'],
  queryFn: ({ signal }) => getJSON<SemanticMapReadingContext>('/api/v1/semantic/map/reading', undefined, signal),
  staleTime: Infinity,
  retry: false,
});

/** A lens's slot for every point, one byte a point, with the lens they are for. */
export function semanticMapLensQuery(lens: string) {
  return queryOptions({
    queryKey: ['semanticMap', 'lens', lens],
    queryFn: async ({ signal }) => ({ lens, slots: await bytes('/api/v1/semantic/map/lens', new URLSearchParams({ lens }), signal) }),
    // On This Server follows the volumes the server serves, so it is asked again when the page is opened again.
    staleTime: lens === 'availability' ? 0 : Infinity,
    gcTime: 5 * 60_000,
    structuralSharing: false,
    retry: false,
    // A lens is drawn until the next one's slots have come.
    placeholderData: keepPreviousData,
  });
}

export function semanticMapScopeQuery(scope: SemanticMapScopeAsk) {
  const params = scopeParams(scope);
  return queryOptions({
    queryKey: ['semanticMap', 'scope', params.toString()],
    queryFn: ({ signal }) => getJSON<SemanticMapScope>('/api/v1/semantic/map/scope', params, signal),
    staleTime: keptFor(scope),
    retry: false,
    placeholderData: keepPreviousData,
  });
}

/** The scope's mask, one byte a point, 1 for a point outside it, with the scope's value it is for. */
export function semanticMapFlagsQuery(scope: SemanticMapScopeAsk, key: string) {
  const params = scopeParams(scope);
  return queryOptions({
    queryKey: ['semanticMap', 'flags', params.toString()],
    queryFn: async ({ signal }) => ({ key, flags: await bytes('/api/v1/semantic/map/scope/flags', params, signal) }),
    staleTime: keptFor(scope),
    gcTime: 5 * 60_000,
    structuralSharing: false,
    retry: false,
    // A scope's ghost is drawn until the next one's mask has come.
    placeholderData: keepPreviousData,
  });
}

/** A view the names are laid out for: the camera on the grid and the view's size in CSS pixels. */
export interface SemanticMapView {
  x: number;
  y: number;
  halfExtent: number;
  width: number;
  height: number;
}

/** The names for a view, with the view they were laid out for. */
export function semanticMapLabelsQuery(view: SemanticMapView, scope: SemanticMapScopeAsk) {
  const params = scopeParams(scope);
  params.set('x', String(view.x));
  params.set('y', String(view.y));
  params.set('halfExtent', String(view.halfExtent));
  params.set('width', String(view.width));
  params.set('height', String(view.height));
  return queryOptions({
    queryKey: ['semanticMap', 'labels', params.toString()],
    queryFn: async ({ signal }) => ({
      view,
      labels: (await getJSON<{ labels: SemanticMapLabel[] }>('/api/v1/semantic/map/labels', params, signal)).labels,
    }),
    staleTime: keptFor(scope),
    gcTime: 60_000,
    retry: false,
    // The last view's names are drawn, carried with the map, until the view at rest has its own.
    placeholderData: keepPreviousData,
  });
}

/** The point nearest a point of the grid, within `tolerance` grid units, under the scope; or none. */
export async function semanticMapPick(x: number, y: number, tolerance: number, scope: SemanticMapScopeAsk): Promise<SemanticMapPoint | undefined> {
  const params = scopeParams(scope);
  params.set('x', String(x));
  params.set('y', String(y));
  params.set('tolerance', String(tolerance));
  return (await getJSON<{ point?: SemanticMapPoint }>('/api/v1/semantic/map/pick', params)).point;
}

/** What a link asks of the map: its lens, its scope, and the document it reveals or the region it focuses. */
export interface SemanticMapLinkAsk {
  lens?: string;
  scope: SemanticMapScopeAsk;
  document?: string;
  region?: number;
  layout?: string;
}

/** Where the map a link names opens: the request's lens, and its reveal or its focus. */
export function semanticMapRequest(ask: SemanticMapLinkAsk, signal?: AbortSignal): Promise<SemanticMapRequestAnswer> {
  const params = scopeParams(ask.scope);
  if (ask.lens) params.set('lens', ask.lens);
  if (ask.document) params.set('document', ask.document);
  if (ask.region !== undefined) params.set('region', String(ask.region));
  if (ask.layout) params.set('layout', ask.layout);
  return getJSON<SemanticMapRequestAnswer>('/api/v1/semantic/map/request', params, signal);
}

/** The same, asked once for the page's three maps, each of which takes its own of the answer as it is ready to (S42b). */
export function semanticMapRequestQuery(ask: SemanticMapLinkAsk) {
  return queryOptions({
    queryKey: ['semanticMap', 'request', ask],
    queryFn: ({ signal }) => semanticMapRequest(ask, signal),
    // Whether its volume is served changes with an import.
    staleTime: 60_000,
    retry: false,
  });
}

/** A document's place, revealed as a link to it reveals it: its point and the camera brought to it, or none. */
export function semanticMapReveal(key: string, scope: SemanticMapScopeAsk): Promise<SemanticMapRequestAnswer> {
  return semanticMapRequest({ scope, document: key });
}

/** How many of a region's documents a page of its card lists. */
export const regionPage = 50;

/** A region's card, a page of its documents at a time, from the first: each page the next `regionPage`, to the capture's most. */
export function semanticMapRegionPages(region: number, layout: string, scope: SemanticMapScopeAsk) {
  const params = scopeParams(scope);
  params.set('layout', layout);
  return infiniteQueryOptions({
    queryKey: ['semanticMap', 'region', region, params.toString()],
    queryFn: ({ signal, pageParam }) => {
      const page = new URLSearchParams(params);
      page.set('offset', String(pageParam));
      page.set('limit', String(regionPage));
      return getJSON<SemanticMapRegionCard>(`/api/v1/semantic/map/regions/${region}`, page, signal);
    },
    initialPageParam: 0,
    getNextPageParam: (last: SemanticMapRegionCard) => {
      const next = last.offset + last.documents.length;
      return last.documents.length > 0 && next < last.kept ? next : undefined;
    },
    staleTime: keptFor(scope),
    retry: false,
  });
}

// ─── The map's tools (PLAN's S28e) ───────────────────────────────────────────
// The lasso, a region's save, the two-pole axis and its slice, Nearest in meaning and the export, each the kit's on the
// server (`SemanticMapPicking`, `SemanticMapCapture`, `SemanticAxis`, `SemanticMapPoles`, `SemanticMapSlice`,
// `SemanticMapExport`) over the same map, and S26d's semantic source for the nearest.

/** The two volumes an axis runs between: the document's volume chosen "from here", then the one "…to here". */
export interface SemanticMapPoles {
  from: string;
  to: string;
}

/** Why two poles draw no slice (`SemanticMapPoles.Refusal`), in the app's words. */
export interface SemanticMapPoleRefusal {
  reason: 'sameVolume' | 'noSummary' | 'tooAlike';
  notice: string;
}

/** `GET /api/v1/semantic/map/slice`: two poles' slice, its scale, its ticks, its strip and its caveat; or their refusal. */
export interface SemanticMapSlice {
  from: string;
  to: string;
  /** Each volume by its short citation, as the axis's card and the slice's ends name it. */
  fromName: string;
  toName: string;
  refusal?: SemanticMapPoleRefusal;
  /** Half the slice's grid. */
  gridExtent?: number;
  /** The slice's years, 0 and 0 when nothing on it has one (`hasDatedYears` false), and its undated documents; and what
   *  they are the years of, the documents' own dates (S42b) or their volumes. */
  scale?: { minYear: number; maxYear: number; undatedCount: number; hasDatedYears: boolean; height: 'documentDates' | 'volumeYears' };
  /** Each year the side names, at its place on the slice's grid. */
  ticks?: { year: number; y: number }[];
  /** The row under every dated one on the grid, when any document is in it. */
  gutterY?: number;
  /** What that row holds on a slice of the documents' own dates (S42b), as its label and in a sentence. */
  strip?: SemanticMapStrip;
  /** What a place on the slice means, under the map, and in the opening line of the regions' list. */
  caveat?: string;
  position?: string;
}

/** What the strip under a slice's dated rows holds, in the kit's words: "455 dated before 1860", and as a sentence. */
export interface SemanticMapStrip {
  label: string;
  sentence: string;
}

/** A slice's poles as a request's parameters, none for the map's own plane. */
export function sliceParams(poles: SemanticMapPoles | undefined, params = new URLSearchParams()): URLSearchParams {
  if (poles) {
    params.set('from', poles.from);
    params.set('to', poles.to);
  }
  return params;
}

export function semanticMapSliceQuery(poles: SemanticMapPoles) {
  return queryOptions({
    queryKey: ['semanticMap', 'slice', poles.from, poles.to],
    queryFn: ({ signal }) => getJSON<SemanticMapSlice>('/api/v1/semantic/map/slice', sliceParams(poles), signal),
    staleTime: Infinity,
    retry: false,
  });
}

/** A slice's points, six bytes a point as the map's are, with the poles they are for. */
export function semanticMapSlicePointsQuery(poles: SemanticMapPoles) {
  return queryOptions({
    queryKey: ['semanticMap', 'slicePoints', poles.from, poles.to],
    queryFn: async ({ signal }) => {
      const path = `/api/v1/semantic/map/slice/points?${sliceParams(poles).toString()}`;
      const response = await request(path, { signal, headers: { Accept: 'application/octet-stream' } });
      if (!response.ok) throw await ApiError.from(response);
      return { poles, points: await response.arrayBuffer() };
    },
    staleTime: Infinity,
    gcTime: 60_000,
    structuralSharing: false,
    retry: false,
  });
}

/** `GET /api/v1/semantic/map/frame`: the camera that frames a scope's documents in the layout drawn (L80), or none. */
export interface SemanticMapFrame {
  camera?: SemanticMapCameraAnswer;
}

/** The kit's frame of the scope's documents (`SemanticMapFraming`), on the slice drawn or the map's own plane. */
export function semanticMapFrame(scope: SemanticMapScopeAsk, poles: SemanticMapPoles | undefined, signal?: AbortSignal): Promise<SemanticMapFrame> {
  return getJSON<SemanticMapFrame>('/api/v1/semantic/map/frame', sliceParams(poles, scopeParams(scope)), signal);
}

/** The point nearest a point of a slice's grid, among the slice's points, under the scope; or none. */
export async function semanticMapSlicePick(x: number, y: number, tolerance: number, scope: SemanticMapScopeAsk, poles: SemanticMapPoles): Promise<SemanticMapPoint | undefined> {
  const params = sliceParams(poles, scopeParams(scope));
  params.set('x', String(x));
  params.set('y', String(y));
  params.set('tolerance', String(tolerance));
  return (await getJSON<{ point?: SemanticMapPoint }>('/api/v1/semantic/map/slice/pick', params)).point;
}

/** What a lasso caught (`POST /api/v1/semantic/map/lasso`), as the app's lasso card shows it. */
export interface SemanticMapLassoCapture {
  /** Every document of the scope inside it, and those a corpus keeps, 15,000 at most. */
  total: number;
  kept: number;
  /** Where a corpus would leave some out, the volume it would stop in, by its short citation. */
  stopsIn?: string;
  /** The regions it caught most of, most first. */
  regionNames: string[];
  /** What the served index holds of the kept documents; absent while none is served. */
  coverage?: CorpusCoverage;
}

export interface SemanticMapLassoAnswer {
  /** None for an unscoped lasso that caught nothing. */
  capture?: SemanticMapLassoCapture;
  scoped: boolean;
}

/** A lasso's path on the grid, each point to the hundredth of a grid unit, which the server holds the scan to. */
export type LassoPath = readonly (readonly [number, number])[];

function lassoBody(path: LassoPath): [number, number][] {
  return path.map(([x, y]) => [Math.round(x * 100) / 100, Math.round(y * 100) / 100]);
}

function lassoParams(scope: SemanticMapScopeAsk, poles: SemanticMapPoles | undefined): string {
  return sliceParams(poles, scopeParams(scope)).toString();
}

/** What a lasso drawn on the grid encloses, under the scope, among the points drawn. */
export async function semanticMapLasso(path: LassoPath, scope: SemanticMapScopeAsk, poles: SemanticMapPoles | undefined, signal?: AbortSignal): Promise<SemanticMapLassoAnswer> {
  const query = lassoParams(scope, poles);
  const asked = '/api/v1/semantic/map/lasso';
  const response = await request(query ? `${asked}?${query}` : asked, {
    method: 'POST',
    signal,
    headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
    body: JSON.stringify({ polygon: lassoBody(path) }),
  });
  if (!response.ok) throw await ApiError.from(response);
  return (await response.json()) as SemanticMapLassoAnswer;
}

/** The reader's time zone, in which a saved corpus's name says when it was saved. */
function timeZone(): string | undefined {
  try {
    return Intl.DateTimeFormat().resolvedOptions().timeZone;
  } catch {
    return undefined;
  }
}

/** After a save, the lists that name the reader's corpora: their own, and the map's Your Research. */
export function corporaChanged(client: QueryClient) {
  void client.invalidateQueries({ queryKey: ['workingCorpora'] });
  void client.invalidateQueries({ queryKey: ['semanticMap', 'sets'] });
}

/** A lasso saved as a working corpus, as the app's card saves it. */
export async function saveLassoCorpus(client: EditorClient, path: LassoPath, scope: SemanticMapScopeAsk, poles: SemanticMapPoles | undefined): Promise<WorkingCorpus> {
  const query = lassoParams(scope, poles);
  const saved = (await change<WorkingCorpus>(client, 'POST', `/api/v1/me/working-corpora/lasso${query ? `?${query}` : ''}`, {
    polygon: lassoBody(path),
    timeZone: timeZone(),
  }))!;
  corporaChanged(client);
  return saved;
}

/** A region saved as a working corpus under the scope, as the app's region card saves it. */
export async function saveRegionCorpus(client: EditorClient, region: number, layout: string, scope: SemanticMapScopeAsk): Promise<WorkingCorpus> {
  const query = scopeParams(scope).toString();
  const saved = (await change<WorkingCorpus>(client, 'POST', `/api/v1/me/working-corpora/region${query ? `?${query}` : ''}`, {
    region,
    layout,
    timeZone: timeZone(),
  }))!;
  corporaChanged(client);
  return saved;
}

/** A point's ten nearest in meaning (`GET /api/v1/semantic/map/nearest`), from the volumes the server serves. */
export interface SemanticMapNearest {
  document: string;
  neighbours: { volumeId: string; documentId: string; title: string; score: number; percent: number }[];
  /** Why there are none: no volume indexed, or a match file the list needed missing; absent where neither is so. */
  empty?: 'noIndex' | 'noShard';
}

export function semanticMapNearestQuery(key: string) {
  return queryOptions({
    queryKey: ['semanticMap', 'nearest', key],
    queryFn: ({ signal }) => getJSON<SemanticMapNearest>('/api/v1/semantic/map/nearest', new URLSearchParams({ document: key }), signal),
    // The served index decides what may be listed, so a card opened again later asks again.
    staleTime: 60_000,
    retry: false,
  });
}

/** The reader's time zone as a parameter, in which the method block writes the export's moment. */
export function zoned(params: URLSearchParams): URLSearchParams {
  params.set('timeZone', timeZone() || 'UTC');
  return params;
}

/** The regions' CSV under the scope with the kit's method block, named as the app names it. */
export function semanticMapCSV(scope: SemanticMapScopeAsk, lens: string): Promise<{ blob: Blob; name: string }> {
  const params = scopeParams(scope);
  params.set('lens', lens);
  return getFile(`/api/v1/semantic/map/export?${zoned(params).toString()}`, 'FRUS-Analytics-Semantic-map-regions.csv');
}

/** An exported figure's caption band, and the names over its plate, laid out for it. */
export interface SemanticMapFigure {
  plate: AnalyticsPlate;
  /** The plate's rectangle in points. */
  width: number;
  height: number;
  labels: SemanticMapLabel[];
}

/** The figure of the view on screen: its camera, the lens and scope drawn, and the slice, if one is. */
export function semanticMapFigure(scope: SemanticMapScopeAsk, lens: string, camera: SemanticMapCameraAnswer, poles: SemanticMapPoles | undefined): Promise<SemanticMapFigure> {
  const params = sliceParams(poles, scopeParams(scope));
  params.set('lens', lens);
  params.set('x', String(camera.x));
  params.set('y', String(camera.y));
  params.set('halfExtent', String(camera.halfExtent));
  return getJSON<SemanticMapFigure>('/api/v1/semantic/map/plate', zoned(params));
}
