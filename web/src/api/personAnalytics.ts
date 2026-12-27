// Person Analytics (PLAN's S24g): the most-mentioned people of a range, the trajectories of up to five, the relationship of
// two and the co-mention network around one, computed on the server by the kit's `PersonMentionStore`,
// `PersonAnalyticsMath`, `PersonRelationshipMath` and `PersonCoMentionNetwork` over the served index, with the method
// block's CSV and a figure's caption band. Its queries are kept under `people`, so that the shell asks them again when the
// index changes and a curator's correction of the people asks them again too, as the app's view reloads after one.
import { keepPreviousData, queryOptions } from '@tanstack/react-query';
import type { AnalyticsPlate, AnalyticsScope, AnalyticsTable } from './analytics';
import { getFile, getJSON } from './client';

/** Counts of dated documents or their share of all, `PersonTrajectoryNormalization`. */
export type PersonValues = 'raw' | 'percentOfDocuments';

/** The Trends dashboard's request: the years, the scope, the people compared in the order added, by decade or not. */
export interface PersonAsk {
  from?: number;
  to?: number;
  scope?: AnalyticsScope;
  /** Each their number and their name, as the address keeps them (S42a, analytics/personReferenceRules.ts). */
  people: string[];
  decade: boolean;
  values: PersonValues;
}

export interface PersonWords {
  title: string;
  detail: string;
}

export interface PersonAnswer {
  years: { start: number; end: number; isCustom: boolean };
  /** The x-axis of both charts over time: the years asked, or whole decades with room for the marks at each end. */
  chartYears: { start: number; end: number };
  scope: { label: string; volumeIds?: string[] };
  ranking: {
    heading: string;
    subtitle: string;
    /** Each person's dated documents, one each however often it names them, and the count in words. */
    rows: { rollupId: number; name: string; axisLabel: string; documents: number; documentsLabel: string }[];
    empty?: PersonWords;
    /** Whether it is empty because the index lists no person yet while this server indexes volumes: Still Gathering People. */
    gathering: boolean;
    /** What the page says under the chart, as that few volumes tag people for the years before 1952. */
    notes: string[];
    table: AnalyticsTable;
  };
  comparison: {
    heading: string;
    /** The people compared, by the numbers and the names the index has for them now, which can be others than the address's. */
    people: { rollupId: number; name: string }[];
    /** The numbers asked for of the people the index does not hold, who are left out. */
    missing: number[];
    /** Who is left out, and why, in a sentence; none where no one is, or only numbers the address gives no name for. */
    missingNote?: string;
    atCap: boolean;
    capNote: string;
    prompt: string;
    isNormalized: boolean;
    byDecade: boolean;
    periodLabel: string;
    xAxisLabel: string;
    valueAxisLabel: string;
    /** A mark for each year, or decade, with documents that name the person; a share is a fraction. */
    points: { rollupId: number; name: string; period: number; value: number }[];
    /** The lines between the marks, at zero where a tagged volume has documents and none names the person; a line breaks between
     *  two stretches, where no volume that tags people has a document. */
    lines: { rollupId: number; name: string; period: number; value: number; stretch: string }[];
    empty?: PersonWords;
    caption: string;
    /** What the page says under the caption: that a decade counts whole, where the years cut one, and of the years before 1952. */
    notes: string[];
    table: AnalyticsTable;
  };
  relationship?: {
    heading: string;
    subtitle: string;
    xAxisLabel: string;
    valueAxisLabel: string;
    points: { period: number; coMentions: number }[];
    empty?: PersonWords;
    caption: string;
    notes: string[];
    table: AnalyticsTable;
  };
}

/** The answer with the people it was asked for, since the last one stands while the next is computed. */
export type AskedPersonAnswer = PersonAnswer & { asked: string[] };

/** A person a typed name finds, for the add field and the focus search. */
export interface PersonMatch {
  rollupId: number;
  name: string;
  /** The spelling a volume prints that has the words typed, where their own name lacks them (S42a). */
  printedSpelling?: string;
  mentions: number;
}

/** The people a typed name finds: the first twenty. */
export interface PersonMatches {
  /** The name that found them, since the last one's people stay while the next is asked for. */
  typed: string;
  people: PersonMatch[];
  /** Whether the server has yet to gather the people its volumes list, and so finds no one by any name. */
  gathering: boolean;
}

export interface NetworkNode {
  rollupId: number;
  name: string;
  label: string;
  sharedWithFocus: number;
  isFocus: boolean;
  accessibilityValue?: string;
  sharedLine?: string;
}

export interface NetworkAnswer {
  focus: NetworkNode;
  state: 'graph' | 'empty';
  empty?: PersonWords;
  nodes: NetworkNode[];
  edges: { a: number; b: number; sharedDocuments: number; isSpoke: boolean }[];
  totalPartnerCount: number;
  capApplied: boolean;
  footer: string;
}

/** The charts Person Analytics exports. */
export type PersonChart = 'ranking' | 'trajectories' | 'relationship';

/** A scope's fields, as every analytics route reads them. */
export function appendScope(params: URLSearchParams, scope: AnalyticsScope | undefined) {
  if (scope?.kind === 'subseries') params.set('subseries', scope.subseries);
  if (scope?.kind === 'volume') params.set('volume', scope.volumeId);
  if (scope?.kind === 'topic') {
    params.set('topic', scope.category);
    params.set('subtopic', scope.subcategory);
  }
  if (scope?.kind === 'volumes') {
    for (const id of scope.volumeIds) params.append('volumes', id);
    if (scope.label) params.set('scopeLabel', scope.label);
  }
}

/** The browser's time zone, in which the method block writes the export's moment. */
export function withZone(params: URLSearchParams): URLSearchParams {
  const zoned = new URLSearchParams(params);
  zoned.set('timeZone', Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC');
  return zoned;
}

export function personParams(ask: PersonAsk): URLSearchParams {
  const params = new URLSearchParams({ decade: String(ask.decade), values: ask.values });
  if (ask.from !== undefined) params.set('from', String(ask.from));
  if (ask.to !== undefined) params.set('to', String(ask.to));
  for (const person of ask.people) params.append('people', person);
  appendScope(params, ask.scope);
  return params;
}

export function personAnalyticsQuery(ask: PersonAsk) {
  const params = personParams(ask);
  return queryOptions({
    queryKey: ['people', 'analytics', params.toString()],
    queryFn: async ({ signal }): Promise<AskedPersonAnswer> => ({
      ...(await getJSON<PersonAnswer>('/api/v1/analytics/people', params, signal)),
      asked: ask.people,
    }),
    staleTime: 60_000,
    retry: false,
    // The charts on show stay while the next are computed, so the controls keep their place.
    placeholderData: keepPreviousData,
    // Asked again until the people a server is gathering come, as the People list is (`peopleQuery`).
    refetchInterval: (query) => (query.state.data?.ranking.gathering ? 15_000 : false),
  });
}

/** The people `name` finds, for the add field and the focus search, by any spelling a volume prints. */
export function personMatchesQuery(name: string) {
  return queryOptions({
    queryKey: ['people', 'matches', name],
    queryFn: async ({ signal }): Promise<PersonMatches> => ({
      ...(await getJSON<Omit<PersonMatches, 'typed'>>('/api/v1/analytics/people/search', new URLSearchParams({ q: name }), signal)),
      typed: name,
    }),
    staleTime: 60_000,
    placeholderData: keepPreviousData,
    refetchInterval: (query) => (query.state.data?.gathering ? 15_000 : false),
    retry: false,
  });
}

/** The network around `focus`, their number and their name as the address keeps them. */
export function networkQuery(focus: string | undefined, scope: AnalyticsScope | undefined) {
  const params = new URLSearchParams({ focus: focus ?? '' });
  appendScope(params, scope);
  return queryOptions({
    queryKey: ['people', 'network', params.toString()],
    queryFn: ({ signal }) => getJSON<NetworkAnswer>('/api/v1/analytics/people/network', params, signal),
    enabled: focus !== undefined,
    staleTime: 60_000,
    retry: false,
  });
}

/** A chart's CSV with the kit's method block, named as the app names it. */
export function personCSV(ask: PersonAsk, chart: PersonChart): Promise<{ blob: Blob; name: string }> {
  const params = withZone(personParams(ask));
  params.set('chart', chart);
  return getFile(`/api/v1/analytics/people/export?${params.toString()}`, 'FRUS-Analytics.csv');
}

/** A figure's caption band, written at the moment of its export. */
export function personPlate(ask: PersonAsk, chart: PersonChart): Promise<AnalyticsPlate> {
  const params = withZone(personParams(ask));
  params.set('chart', chart);
  return getJSON<AnalyticsPlate>('/api/v1/analytics/people/plate', params);
}
