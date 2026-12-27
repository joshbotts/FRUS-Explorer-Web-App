// Saved searches, working corpora and volume scopes (PLAN's S17e), under /api/v1/me: what a search is
// saved as, captured as, or runs inside. Each list is the user's, read as the server sorts it, and asked
// again after a change to it, and after an import, which can bring any of the three (`researchImported`).
import { queryOptions, type QueryClient, type QueryKey } from '@tanstack/react-query';
import { ApiError, getJSON } from './client';
import { formEncode } from './form';
import type { Coverage, RecordStamp } from './types';
import { fromVersion, putAnswer, versionToSend } from './recordVersions';
import type { EditorClient } from './roles';
import { ask, change, noteForReader, recordChanged } from './userData';
import { filterFields, type SearchState } from '../search/searchState';

const segment = encodeURIComponent;

/** One of the user's saved searches. */
export interface SavedSearch {
  id: string;
  name: string;
  /** The search box's words, which the list shows under the name. */
  queryText: string;
  /** The search a recall runs, as the search's query fields, its own document gates left out. */
  search: Record<string, string[]>;
  /** What the saved search sets that a recall here runs without, a Mac's own: `booleanMode`, `personRef`, `projectId`, `subjectRef`. */
  notRecalled: string[];
  /** Its watermark: when it was last run, what it matched then, and how many volumes the index held. */
  lastRunAt?: string;
  matchCountAtLastRun?: number;
  indexedVolumeCountAtLastRun?: number;
  createdAt?: string;
  lastModified?: string;
  /** Its version, which a change of it names (S38d), and who made it and changed it last; absent only in a test's stand-in. */
  version?: RecordStamp;
}

export interface SavedSearchList {
  total: number;
  items: SavedSearch[];
}

/** One evaluation of a saved search's watermark: "+N since last run", or no badge. */
export interface SavedSearchFreshness {
  newResults?: number;
  savedSearch: SavedSearch;
}

/** What the served index reaches of a working corpus, by the kit's resolver. */
export interface CorpusCoverage {
  indexedCount: number;
  totalCount: number;
  missingVolumeIds: string[];
  isComplete: boolean;
}

/** One of the user's working corpora. */
export interface WorkingCorpus {
  id: string;
  /** May be empty, as an import can leave it: Untitled Corpus. */
  name: string;
  documentCount: number;
  capturedAt?: string;
  sourceQuery?: string;
  /** Those words as a list quotes them, by the kit's rule: a query that is one phrase, once, without its own marks. */
  quotableSourceQuery?: string;
  sourceDescription?: string;
  indexedVolumeCountAtCapture?: number;
  wasTruncatedAtCapture?: boolean;
  totalMatchCountAtCapture?: number;
  createdAt?: string;
  lastModified?: string;
  isMeaningCapture: boolean;
  /** The kit's line for its capture's completeness, absent for a capture of every match. */
  truncationLine?: string;
  /** Whether that line warns: a capture cut short of its match. */
  truncationWarns: boolean;
  /** Absent while the server serves no index. */
  coverage?: CorpusCoverage;
  /** Its version, which a change of it names (S38d), and who made it and changed it last; absent only in a test's stand-in. */
  version?: RecordStamp;
}

export interface WorkingCorpusList {
  total: number;
  items: WorkingCorpus[];
}

/** A working corpus opened, a section a volume, as Browse's drill shows it. */
export interface WorkingCorpusDetail {
  corpus: WorkingCorpus;
  sections: {
    volumeId: string;
    title?: string;
    /** Whether the index holds the volume, whose documents then open. */
    indexed: boolean;
    documents: { volumeId: string; documentId: string; displayTitle?: string; dateISO?: string }[];
  }[];
  coverage: Coverage;
}

/** What Save would capture of a search's rows, as the Save Working Corpus sheet shows it. */
export interface CorpusCapturePreview {
  documentCount: number;
  sourceQuery?: string;
  narrowing: string[];
  indexedVolumeCount: number;
  truncationWarning?: string;
  checklistWarning?: string;
  sourceDescription: string;
  wasTruncated: boolean;
  /** The search's exact count; absent for a search by meaning's list, which is no count of a match (S27d). */
  totalMatchCount?: number;
}

/** One of the user's volume scopes. */
export interface VolumeScope {
  id: string;
  /** May be empty, as New Scope makes one: Untitled Scope. */
  name: string;
  volumeIds: string[];
  createdAt?: string;
  lastModified?: string;
  /** The members the index holds, which a search's volume filter takes; absent when it holds none. */
  indexedVolumeIds?: string[];
  indexedResolution?: 'resolved' | 'noIndexedMembers';
  /** How many of its members the catalogue lists. */
  cataloguedCount: number;
  /** Its version, which a change of it names (S38d), and who made it and changed it last; absent only in a test's stand-in. */
  version?: RecordStamp;
}

export interface VolumeScopeList {
  total: number;
  items: VolumeScope[];
}

/** A search as the server reads it in a body: its fields as a query string. */
function searchString(state: SearchState): string {
  return formEncode(filterFields(state)).toString();
}

export const savedSearchesQuery = queryOptions({
  queryKey: ['savedSearches'],
  queryFn: ({ signal }) => getJSON<SavedSearchList>('/api/v1/me/saved-searches', undefined, signal),
  staleTime: 60_000,
  retry: false,
});

export async function saveSearch(client: EditorClient, name: string, state: SearchState): Promise<SavedSearch> {
  const saved = (await change<SavedSearch>(client, 'POST', '/api/v1/me/saved-searches', { name, search: searchString(state) }))!;
  void client.invalidateQueries({ queryKey: ['savedSearches'] });
  return saved;
}

/**
 * A change made from a record's version the page read (S38d), after whose refusal because the record changed since
 * `refresh` reads again what shows it, so that the page shows it as it stands.
 */
async function versioned<T>(work: Promise<T>, refresh: () => void): Promise<T> {
  try {
    return await work;
  } catch (error) {
    if (recordChanged(error)) refresh();
    throw error;
  }
}

export async function renameSavedSearch(client: EditorClient, id: string, name: string, version?: number): Promise<SavedSearch> {
  const path = `/api/v1/me/saved-searches/${segment(id)}`;
  const saved = await versioned(
    fromVersion('savedSearch', id, version, async (sent) => (await change<SavedSearch>(client, 'PATCH', path, { name }, sent))!, (made) => made.version?.number),
    () => savedSearchesChanged(client),
  );
  savedSearchesChanged(client);
  return saved;
}

/** Deletes a saved search, from `version`; one already deleted elsewhere is deleted. */
export async function deleteSavedSearch(client: EditorClient, id: string, version?: number): Promise<void> {
  const path = `/api/v1/me/saved-searches/${segment(id)}`;
  try {
    await versioned(change(client, 'DELETE', path, undefined, versionToSend('savedSearch', id, version)), () => savedSearchesChanged(client));
  } catch (error) {
    if (!(error instanceof ApiError && error.code === 'SAVED_SEARCH_NOT_FOUND')) throw error;
  }
  savedSearchesChanged(client);
}

/**
 * After a saved search is renamed or deleted: the list, and the collections a smart collection's link names it
 * in, with their results (S18f).
 */
function savedSearchesChanged(client: QueryClient) {
  void client.invalidateQueries({ queryKey: ['savedSearches'] });
  void client.invalidateQueries({ queryKey: ['collection'] });
  void client.invalidateQueries({ queryKey: ['collectionResults'] });
}

/** A recall's stamp, from the saved search's own count, which its badge is measured against. */
export async function recordRun(client: QueryClient, id: string): Promise<SavedSearch> {
  const saved = (await noteForReader<SavedSearch>(client, `/api/v1/me/saved-searches/${segment(id)}/run`))!;
  void client.invalidateQueries({ queryKey: ['savedSearches'] });
  return saved;
}

/** "+N since last run" for one saved search: the server counts it, and writes the baseline it may backfill. */
export async function evaluateFreshness(client: QueryClient, id: string): Promise<SavedSearchFreshness> {
  return (await ask<SavedSearchFreshness>(client, `/api/v1/me/saved-searches/${segment(id)}/freshness`))!;
}

export const workingCorporaQuery = queryOptions({
  queryKey: ['workingCorpora'],
  queryFn: ({ signal }) => getJSON<WorkingCorpusList>('/api/v1/me/working-corpora', undefined, signal),
  staleTime: 60_000,
  retry: false,
});

/** One of the user's working corpora, by its id in any letter case, as its page reads it. */
export function workingCorpusQuery(id: string) {
  return queryOptions({
    queryKey: ['workingCorpus', id.toUpperCase()],
    queryFn: ({ signal }) => getJSON<WorkingCorpusDetail>(`/api/v1/me/working-corpora/${segment(id)}`, undefined, signal),
    staleTime: 60_000,
    retry: false,
  });
}

/**
 * What Save as Working Corpus would capture of the search's rows, less those Checklist Mode hides: a keyword search's
 * results kept, or with `engine` `meaning` a search by meaning's list (S27d), or with `within` a layer's rows inside the
 * list it names (S27e).
 */
export async function previewCapture(
  client: EditorClient,
  state: SearchState,
  reviewed: readonly string[],
  engine: 'keywords' | 'meaning' = 'keywords',
  within?: string,
): Promise<CorpusCapturePreview> {
  return (await ask<CorpusCapturePreview>(client, '/api/v1/me/working-corpora/capture', {
    search: searchString(state),
    reviewed,
    ...(engine === 'meaning' ? { mode: engine } : {}),
    ...(within !== undefined ? { within } : {}),
  }))!;
}

export async function saveCorpus(
  client: EditorClient,
  name: string,
  state: SearchState,
  reviewed: readonly string[],
  engine: 'keywords' | 'meaning' = 'keywords',
  within?: string,
): Promise<WorkingCorpus> {
  const corpus = (await change<WorkingCorpus>(client, 'POST', '/api/v1/me/working-corpora', {
    name,
    search: searchString(state),
    reviewed,
    ...(engine === 'meaning' ? { mode: engine } : {}),
    ...(within !== undefined ? { within } : {}),
  }))!;
  void client.invalidateQueries({ queryKey: ['workingCorpora'] });
  return corpus;
}

/**
 * A corpus made from others (S34a), as the app's lists and a corpus's screen ask for one: combined, taken in common, one
 * subtracted from another (the kept corpus first), or a part of one chosen by hand, the documents chosen or the rest.
 */
export type CorpusDerivationRequest =
  | { action: 'combine' | 'inCommon'; corpora: string[] }
  | { action: 'subtract'; corpora: [kept: string, removed: string] }
  | { action: 'part'; corpora: [string]; chosen: string[]; kept: 'chosen' | 'rest' };

/** What the kit would make, as the app's save question says it, or why it makes nothing. */
export interface CorpusDerivation {
  /** The kit's refusal, which the app says in place of the question. */
  refusal?: string;
  /** The name by rule, stamped now, which the question's field holds. */
  name?: string;
  documentCount?: number;
  sourceDescription?: string;
  /** The question's message, a sentence a line. */
  statement?: string[];
}

/** The reader's time zone, which the name's stamp and a source's day are written in. */
function timeZone(): string | undefined {
  try {
    return Intl.DateTimeFormat().resolvedOptions().timeZone;
  } catch {
    return undefined;
  }
}

/** What the derivation would make, for the save's question, or the kit's refusal. */
export async function previewDerivation(client: QueryClient, request: CorpusDerivationRequest): Promise<CorpusDerivation> {
  return (await ask<CorpusDerivation>(client, '/api/v1/me/working-corpora/derivation', { ...request, timeZone: timeZone() }))!;
}

/** The corpus made, saved under `name`, or the kit's name where it is empty; the lists are asked again. */
export async function saveDerivedCorpus(client: EditorClient, request: CorpusDerivationRequest, name: string): Promise<WorkingCorpus> {
  const corpus = (await change<WorkingCorpus>(client, 'POST', '/api/v1/me/working-corpora/derived', {
    ...request,
    name,
    timeZone: timeZone(),
  }))!;
  void client.invalidateQueries({ queryKey: ['workingCorpora'] });
  return corpus;
}

export async function renameCorpus(client: EditorClient, id: string, name: string, version?: number): Promise<WorkingCorpus> {
  const refresh = () => {
    void client.invalidateQueries({ queryKey: ['workingCorpora'] });
    void client.invalidateQueries({ queryKey: workingCorpusQuery(id).queryKey });
  };
  const path = `/api/v1/me/working-corpora/${segment(id)}`;
  const corpus = await versioned(
    fromVersion('workingCorpus', id, version, async (sent) => (await change<WorkingCorpus>(client, 'PATCH', path, { name }, sent))!, (made) => made.version?.number),
    refresh,
  );
  refresh();
  return corpus;
}

export async function deleteCorpus(client: EditorClient, id: string, version?: number): Promise<void> {
  await versioned(change(client, 'DELETE', `/api/v1/me/working-corpora/${segment(id)}`, undefined, versionToSend('workingCorpus', id, version)), () => {
    void client.invalidateQueries({ queryKey: ['workingCorpora'] });
    void client.invalidateQueries({ queryKey: workingCorpusQuery(id).queryKey });
  });
  void client.invalidateQueries({ queryKey: ['workingCorpora'] });
  forget(client, workingCorpusQuery(id).queryKey);
}

/**
 * Takes a deleted record's answer out of the cache: at once or, where the record's own screen still shows it, as that screen
 * goes. Taken from under the screen, the answer would be asked for again as the screen is drawn on its way out, and the
 * server says there is none (PLAN's S36c).
 */
function forget(client: QueryClient, queryKey: QueryKey) {
  const cache = client.getQueryCache();
  for (const query of cache.findAll({ queryKey })) {
    if (query.getObserversCount() === 0) {
      cache.remove(query);
      continue;
    }
    const stop = cache.subscribe((event) => {
      if (event.query !== query || (event.type !== 'removed' && query.getObserversCount() > 0)) return;
      stop();
      if (event.type !== 'removed') cache.remove(query);
    });
  }
}

export const volumeScopesQuery = queryOptions({
  queryKey: ['volumeScopes'],
  queryFn: ({ signal }) => getJSON<VolumeScopeList>('/api/v1/me/volume-scopes', undefined, signal),
  staleTime: 60_000,
  retry: false,
});

/** One of the user's scopes, by its id in any letter case, as its page and its editor read it. */
export function volumeScopeQuery(id: string) {
  return queryOptions({
    queryKey: ['volumeScope', id.toUpperCase()],
    queryFn: ({ signal }) => getJSON<VolumeScope>(`/api/v1/me/volume-scopes/${segment(id)}`, undefined, signal),
    staleTime: 60_000,
    retry: false,
  });
}

/** Each change to a scope answers the scope as it then stands, which its page and editor show at once. */
function scopeChanged(client: QueryClient, scope: VolumeScope) {
  putAnswer(client, volumeScopeQuery(scope.id).queryKey, scope);
  void client.invalidateQueries({ queryKey: ['volumeScopes'] });
}

export async function createScope(client: EditorClient, fields: { name?: string; volumeIds?: string[] } = {}): Promise<VolumeScope> {
  const scope = (await change<VolumeScope>(client, 'POST', '/api/v1/me/volume-scopes', fields))!;
  scopeChanged(client, scope);
  return scope;
}

export async function editScope(
  client: EditorClient,
  id: string,
  fields: { name?: string; volumeIds?: string[] },
  version?: number,
): Promise<VolumeScope> {
  const refresh = () => {
    void client.invalidateQueries({ queryKey: ['volumeScopes'] });
    void client.invalidateQueries({ queryKey: volumeScopeQuery(id).queryKey });
  };
  const path = `/api/v1/me/volume-scopes/${segment(id)}`;
  const scope = await versioned(
    fromVersion('volumeScope', id, version, async (sent) => (await change<VolumeScope>(client, 'PATCH', path, fields, sent))!, (made) => made.version?.number),
    refresh,
  );
  scopeChanged(client, scope);
  return scope;
}

export async function deleteScope(client: EditorClient, id: string, version?: number): Promise<void> {
  await versioned(change(client, 'DELETE', `/api/v1/me/volume-scopes/${segment(id)}`, undefined, versionToSend('volumeScope', id, version)), () => {
    void client.invalidateQueries({ queryKey: ['volumeScopes'] });
    void client.invalidateQueries({ queryKey: volumeScopeQuery(id).queryKey });
  });
  forget(client, volumeScopeQuery(id).queryKey);
  void client.invalidateQueries({ queryKey: ['volumeScopes'] });
}
