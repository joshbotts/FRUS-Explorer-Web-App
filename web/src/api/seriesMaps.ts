// Series Maps (PLAN's S34d): the bundled series maps beside the semantic map, read on the server through the kits and
// refused there, every answer alike, when the files are missing, were made for another map, or cannot be read. The
// headers' lines are the kit's words, which count nothing; the Timeline is drawn under the map's lens and scope, so its
// answers are asked again with either, and a set's whenever the page shows it, as the map's are, and On This Server's
// whenever the page is opened again, since it follows the volumes the server serves, as the map's lens does.
//
// Since S34e the Cross-References: the graph's points and links, read once, as the map's points are; under the map's
// scope its answer, its ghost and its links' states, a set's asked again whenever the page shows them; its labels for a
// view at rest, laid out by the kit on the server from the lines the browser measured; a click's document and a row's
// card; the frame a set is owed; and its CSV and its figure.
import { keepPreviousData, queryOptions } from '@tanstack/react-query';
import type { AnalyticsPlate } from './analytics';
import { servedPath } from './base';
import { ApiError, getFile, getJSON } from './client';
import { keptFor, type SemanticMapScopeAsk, scopeParams, zoned } from './semanticMap';

/** `GET /api/v1/semantic/series`: what the Timeline's and the Cross-References' headers say each map draws. */
export interface SeriesMapsLines {
  chronologySource: string;
  graphSource: string;
}

export const seriesMapsLinesQuery = queryOptions({
  queryKey: ['seriesMaps', 'lines'],
  queryFn: ({ signal }) => getJSON<SeriesMapsLines>('/api/v1/semantic/series', undefined, signal),
  staleTime: Infinity,
  retry: false,
});

/** A decade of the Timeline, as the app's rows draw one. Days count from 1970-01-01, as the series counts them. */
export interface SeriesTimelineRow {
  decade: number;
  /** "1960s". */
  name: string;
  firstDay: number;
  dayCount: number;
  documents: number;
  /** The line under the strip: the densest month and the busiest day, or that the decade places none, or none of the scope's. */
  labels: string[];
  /** The decade, its documents and its labels, as a screen reader is told them. */
  accessibilityLabel: string;
  busiestDays: number[];
  /** The densest month's first day and the next month's, shaded behind the bars. */
  densestMonth?: [number, number];
  /** The first day of each year after the decade's first, a faint line on the strip. */
  years: number[];
}

/** `GET /api/v1/semantic/series/timeline`. */
export interface SeriesTimelineAnswer {
  lens: string;
  isScoped: boolean;
  /** The line under the view, which says it in orange when it places none. */
  summary: string;
  placed: number;
  /** The kit's slots, and a strip's columns and pixels a column. */
  slots: number;
  stripWidth: number;
  stripHeight: number;
  rows: SeriesTimelineRow[];
  /** The table that holds what the strips draw. */
  table: { title: string; columns: string[]; rows: string[][] };
  /** The counts' answer's tag: the counts drawn must be this answer's. */
  countsTag: string;
}

/** A scope and a lens's parameters. */
function timelineParams(scope: SemanticMapScopeAsk, lens: string): URLSearchParams {
  const params = scopeParams(scope);
  if (lens !== 'cluster') params.set('lens', lens);
  return params;
}

/** How long the Timeline's answers under `scope` and `lens` are kept: On This Server's are asked again on every open. */
function timelineKeptFor(scope: SemanticMapScopeAsk, lens: string): number {
  return lens === 'availability' ? 0 : keptFor(scope);
}

export function seriesTimelineQuery(scope: SemanticMapScopeAsk, lens: string) {
  const params = timelineParams(scope, lens);
  return queryOptions({
    queryKey: ['seriesMaps', 'timeline', params.toString()],
    queryFn: ({ signal }) => getJSON<SeriesTimelineAnswer>('/api/v1/semantic/series/timeline', params, signal),
    staleTime: timelineKeptFor(scope, lens),
    retry: false,
    placeholderData: keepPreviousData,
  });
}

/** The strips' counts, and their tag, which says which answer they are the counts of (`countsTag`). */
export interface SeriesTimelineCounts {
  bytes: Uint8Array;
  tag: string | undefined;
}

/** An entity tag as a strong tag: a proxy that compresses an answer may weaken it. */
export function strongTag(tag: string | null | undefined): string | undefined {
  return tag ? tag.replace(/^W\//, '') : undefined;
}

export function seriesTimelineCountsQuery(scope: SemanticMapScopeAsk, lens: string) {
  const params = timelineParams(scope, lens);
  return queryOptions({
    queryKey: ['seriesMaps', 'timeline', 'counts', params.toString()],
    queryFn: async ({ signal }): Promise<SeriesTimelineCounts> => {
      const url = servedPath('/api/v1/semantic/series/timeline/counts');
      const response = await fetch(`${url}?${params.toString()}`, { signal, headers: { Accept: 'application/octet-stream' } });
      if (!response.ok) throw await ApiError.from(response);
      return { bytes: new Uint8Array(await response.arrayBuffer()), tag: strongTag(response.headers.get('ETag')) };
    },
    staleTime: timelineKeptFor(scope, lens),
    structuralSharing: false,
    retry: false,
    placeholderData: keepPreviousData,
  });
}

/** One of a day's documents, as the card's row names it. */
export interface SeriesDayDocument {
  volumeId: string;
  documentId: string;
  /** Its volume's topic, uncut, or "", and its tag. */
  topic: string;
  tag: string;
  headline: string;
  served: boolean;
}

/** `GET /api/v1/semantic/series/timeline/day`: a day and its card, or no day where a click found none in its reach. */
export interface SeriesDayAnswer {
  day?: number;
  iso?: string;
  name?: string;
  count?: string;
  isScoped: boolean;
  inScope: SeriesDayDocument[];
  others: SeriesDayDocument[];
  /** Analytics' Chronology around the day, as ISO days. */
  chronologyFrom?: string;
  chronologyTo?: string;
}

/** What a day's card is asked for: a day, stepped or not, `steps` presses at once, or a click on a decade's strip. */
export type SeriesDayAsk =
  | { kind: 'day'; iso: string; step?: 'next' | 'previous'; steps?: number }
  | { kind: 'click'; decade: number; column: number; reach: number };

/** A day's card under the scope, asked again when the scope changes, as the app lists the day again under it. */
export function seriesDayQuery(scope: SemanticMapScopeAsk, iso: string) {
  const params = scopeParams(scope);
  params.set('day', iso);
  return queryOptions({
    queryKey: ['seriesMaps', 'day', params.toString()],
    queryFn: ({ signal }) => getJSON<SeriesDayAnswer>('/api/v1/semantic/series/timeline/day', params, signal),
    staleTime: keptFor(scope),
    retry: false,
    placeholderData: keepPreviousData,
  });
}

/** A day a click or a step finds, which the card then shows by its day (`seriesDayQuery`). */
export function seriesDay(scope: SemanticMapScopeAsk, ask: SeriesDayAsk, signal?: AbortSignal): Promise<SeriesDayAnswer> {
  const params = scopeParams(scope);
  if (ask.kind === 'day') {
    params.set('day', ask.iso);
    if (ask.step) params.set('step', ask.step);
    if (ask.step && ask.steps !== undefined && ask.steps > 1) params.set('steps', String(ask.steps));
  } else {
    params.set('decade', String(ask.decade));
    params.set('column', String(ask.column));
    params.set('reach', String(ask.reach));
  }
  return getJSON<SeriesDayAnswer>('/api/v1/semantic/series/timeline/day', params, signal);
}

/** The Timeline's table as CSV under the chronology's methods statement, named as the app names it. */
export function seriesTimelineCSV(scope: SemanticMapScopeAsk, lens: string): Promise<{ blob: Blob; name: string }> {
  const params = zoned(timelineParams(scope, lens));
  return getFile(`/api/v1/semantic/series/timeline/export?${params.toString()}`, 'FRUS-Analytics-The-series-chronology.csv');
}

/** The Timeline's figure: its short plate, and the rows' rectangle in points. */
export interface SeriesTimelineFigure {
  plate: AnalyticsPlate;
  width: number;
  height: number;
}

export function seriesTimelineFigure(scope: SemanticMapScopeAsk, lens: string): Promise<SeriesTimelineFigure> {
  return getJSON<SeriesTimelineFigure>('/api/v1/semantic/series/timeline/plate', zoned(timelineParams(scope, lens)));
}

// ─── The Cross-References (PLAN's S34e) ──────────────────────────────────────

/** One of the scope's most cited, as the graph names it (`SeriesGraphLabels.Named`). */
export interface SeriesGraphNamed {
  row: number;
  /** Its rank among the scope's most cited, from 1. */
  rank: number;
  volumeId: string;
  documentId: string;
  /** Its volume's topic, uncut, or "", and its tag. */
  topic: string;
  tag: string;
  /** Its name whole, as a screen reader is told it. */
  name: string;
  /** "Cited by 312 documents". */
  citedBy: string;
  /** Its label's second line: its id and `citedBy`. */
  detail: string;
  /** Where the graph draws it, on its grid. */
  x?: number;
  y?: number;
}

/** `GET /api/v1/semantic/series/graph`: the Cross-References under a scope. */
export interface SeriesGraphAnswer {
  isScoped: boolean;
  rowCount: number;
  linkCount: number;
  /** The links that stand in footnotes, which come first. */
  footnoteCount: number;
  gridExtent: number;
  /** The line under the graph. */
  summary: string;
  /** The scope's most cited, at the app's ten. */
  mostCited: SeriesGraphNamed[];
  table: { title: string; columns: string[]; rows: string[][] };
  /** A small scope's documents, ringed as the map's are. */
  markers: number[];
  /** The scope's bytes' tag: the ghost drawn must be this answer's. */
  scopeTag?: string;
}

export function seriesGraphQuery(scope: SemanticMapScopeAsk) {
  const params = scopeParams(scope);
  return queryOptions({
    queryKey: ['seriesMaps', 'graph', params.toString()],
    queryFn: ({ signal }) => getJSON<SeriesGraphAnswer>('/api/v1/semantic/series/graph', params, signal),
    staleTime: keptFor(scope),
    retry: false,
    placeholderData: keepPreviousData,
  });
}

/** An octet-stream answer's bytes. */
async function octets(path: string, params: URLSearchParams | undefined, signal?: AbortSignal): Promise<Response> {
  const query = params?.toString();
  const url = servedPath(path);
  const response = await fetch(query ? `${url}?${query}` : url, { signal, headers: { Accept: 'application/octet-stream' } });
  if (!response.ok) throw await ApiError.from(response);
  return response;
}

/** The graph's points, six bytes a row as the map's are sent, read once. */
export const seriesGraphPointsQuery = queryOptions({
  queryKey: ['seriesMaps', 'graph', 'points'],
  queryFn: async ({ signal }) => (await octets('/api/v1/semantic/series/graph/points', undefined, signal)).arrayBuffer(),
  staleTime: Infinity,
  gcTime: 5 * 60_000,
  structuralSharing: false,
  retry: false,
});

/** The graph's links, eight bytes a link, the citing row and the cited, footnotes first, read once. */
export const seriesGraphLinksQuery = queryOptions({
  queryKey: ['seriesMaps', 'graph', 'links'],
  queryFn: async ({ signal }) => (await octets('/api/v1/semantic/series/graph/links', undefined, signal)).arrayBuffer(),
  staleTime: Infinity,
  gcTime: 5 * 60_000,
  structuralSharing: false,
  retry: false,
});

/** A scope's ghost and its links' states, and their tag, which names the answer they are drawn under. */
export interface SeriesGraphScopeBytes {
  bytes: Uint8Array;
  tag: string | undefined;
}

export function seriesGraphScopeQuery(scope: SemanticMapScopeAsk) {
  const params = scopeParams(scope);
  return queryOptions({
    queryKey: ['seriesMaps', 'graph', 'scope', params.toString()],
    queryFn: async ({ signal }): Promise<SeriesGraphScopeBytes> => {
      const response = await octets('/api/v1/semantic/series/graph/scope', params, signal);
      return { bytes: new Uint8Array(await response.arrayBuffer()), tag: strongTag(response.headers.get('ETag')) };
    },
    staleTime: keptFor(scope),
    gcTime: 5 * 60_000,
    structuralSharing: false,
    retry: false,
    placeholderData: keepPreviousData,
  });
}

/** A view the labels are laid out for: the camera on the graph's grid and the view's size in CSS pixels. */
export interface SeriesGraphView {
  x: number;
  y: number;
  halfExtent: number;
  width: number;
  height: number;
}

/** What the browser measured for the labels: the rows, each one's name and detail lines, and the key's two lines. */
export interface SeriesGraphMeasured {
  rows: number[];
  /** Four numbers a row: its name's width and height, then its detail's. */
  lines: number[];
  /** Four numbers: each of the key's two lines' width and height. */
  key: number[];
}

/** A box in the view's CSS pixels. */
export interface SeriesGraphBox {
  x: number;
  y: number;
  width: number;
  height: number;
}

/** A label as the kit places it: the ranks and rows it names, where each is drawn, its box, and where its lines meet it. */
export interface SeriesGraphLabel {
  ranks: number[];
  rows: number[];
  anchors: [number, number][];
  frame: SeriesGraphBox;
  leaderEnd?: [number, number];
}

/** `GET /api/v1/semantic/series/graph/labels`, with the view it was laid out for. */
export interface SeriesGraphLabels {
  labels: SeriesGraphLabel[];
  key: SeriesGraphBox;
  view: SeriesGraphView;
}

function measuredParams(params: URLSearchParams, measured: SeriesGraphMeasured): URLSearchParams {
  params.set('rows', measured.rows.join(','));
  params.set('lines', measured.lines.map(String).join(','));
  params.set('key', measured.key.map(String).join(','));
  return params;
}

export function seriesGraphLabelsQuery(view: SeriesGraphView, scope: SemanticMapScopeAsk, measured: SeriesGraphMeasured) {
  const params = scopeParams(scope);
  params.set('x', String(view.x));
  params.set('y', String(view.y));
  params.set('halfExtent', String(view.halfExtent));
  params.set('width', String(view.width));
  params.set('height', String(view.height));
  measuredParams(params, measured);
  return queryOptions({
    queryKey: ['seriesMaps', 'graph', 'labels', params.toString()],
    queryFn: async ({ signal }): Promise<SeriesGraphLabels> => ({
      ...(await getJSON<Omit<SeriesGraphLabels, 'view'>>('/api/v1/semantic/series/graph/labels', params, signal)),
      view,
    }),
    staleTime: keptFor(scope),
    gcTime: 60_000,
    retry: false,
    // A view's labels are drawn, carried with the graph, until the next view's have come.
    placeholderData: keepPreviousData,
  });
}

/** A document the graph links to or from (`SeriesSelection.Neighbour`), as the card's lists name it. */
export interface SeriesGraphNeighbour {
  row: number;
  /** Where the reference stands: in a footnote, or in an editorial note or other text. */
  kind: 'footnote' | 'text';
  volumeId: string;
  documentId: string;
  topic: string;
  tag: string;
}

/** A document's card on the graph (`SeriesDocumentCard`), with its first hop. */
export interface SeriesGraphCard {
  row: number;
  volumeId: string;
  documentId: string;
  topic: string;
  tag: string;
  headline: string;
  served: boolean;
  x: number;
  y: number;
  citesLine: string;
  cites: SeriesGraphNeighbour[];
  citedByLine: string;
  citedBy: SeriesGraphNeighbour[];
}

/** The card of the document nearest a point of the graph's grid, within `tolerance` grid units, under the scope; or none. */
export async function seriesGraphPick(x: number, y: number, tolerance: number, scope: SemanticMapScopeAsk, signal?: AbortSignal): Promise<SeriesGraphCard | undefined> {
  const params = scopeParams(scope);
  params.set('x', String(x));
  params.set('y', String(y));
  params.set('tolerance', String(tolerance));
  return (await getJSON<{ card?: SeriesGraphCard | null }>('/api/v1/semantic/series/graph/pick', params, signal)).card ?? undefined;
}

/** A document's card by its row, as a row of a card's lists selects it, in or out of the scope. */
export function seriesGraphCardQuery(row: number) {
  return queryOptions({
    queryKey: ['seriesMaps', 'graph', 'card', row],
    queryFn: ({ signal }) => getJSON<SeriesGraphCard>('/api/v1/semantic/series/graph/card', new URLSearchParams({ row: String(row) }), signal),
    // Whether its volume is served changes with an import.
    staleTime: 60_000,
    retry: false,
  });
}

/** The kit's frame of the scope's documents in the graph's layout (`payOwedScopeFrame`), or none. */
export function seriesGraphFrame(scope: SemanticMapScopeAsk, signal?: AbortSignal): Promise<{ camera?: { x: number; y: number; halfExtent: number } }> {
  return getJSON('/api/v1/semantic/series/graph/frame', scopeParams(scope), signal);
}

/** The scope's most cited, a hundred at most, as CSV under the graph's methods statement, named as the app names it. */
export function seriesGraphCSV(scope: SemanticMapScopeAsk, lens: string): Promise<{ blob: Blob; name: string }> {
  return getFile(`/api/v1/semantic/series/graph/export?${zoned(timelineParams(scope, lens)).toString()}`, 'FRUS-Analytics-The-series-cross-references.csv');
}

/** The graph's figure: its short plate, its rectangle, and its labels and key laid out for it. */
export interface SeriesGraphFigure {
  plate: AnalyticsPlate;
  width: number;
  height: number;
  labels: SeriesGraphLabel[];
  key: SeriesGraphBox;
}

/**
 * The figure of the graph as `view` shows it on screen: its camera, and its height in CSS pixels, whose share a small
 * scope's markers keep on the plate, which its labels stand clear of.
 */
export function seriesGraphFigure(
  scope: SemanticMapScopeAsk,
  lens: string,
  view: Omit<SeriesGraphView, 'width'>,
  measured: SeriesGraphMeasured,
): Promise<SeriesGraphFigure> {
  const params = zoned(timelineParams(scope, lens));
  params.set('x', String(view.x));
  params.set('y', String(view.y));
  params.set('halfExtent', String(view.halfExtent));
  params.set('viewHeight', String(view.height));
  return getJSON<SeriesGraphFigure>('/api/v1/semantic/series/graph/plate', measuredParams(params, measured));
}
