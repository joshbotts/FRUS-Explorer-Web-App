// Series Maps (PLAN's S34d): the bundled series maps beside the semantic map, read on the server through the kits and
// refused there, every answer alike, when the files are missing, were made for another map, or cannot be read. The
// headers' lines are the files' and change only with them; the Timeline is drawn under the map's lens and scope, so its
// answers are asked again with either, and a set's whenever the page shows it, as the map's are, and On This Server's
// whenever the page is opened again, since it follows the volumes the server serves, as the map's lens does.
import { keepPreviousData, queryOptions } from '@tanstack/react-query';
import type { AnalyticsPlate } from './analytics';
import { servedPath } from './base';
import { ApiError, getFile, getJSON } from './client';
import { keptFor, type SemanticMapScopeAsk, scopeParams, zoned } from './semanticMap';

/** `GET /api/v1/semantic/series`: what the Timeline's and the Cross-References' headers say they are drawn from. */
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
  /** The line over the strip: the densest month and the busiest day, or that the decade places none. */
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
