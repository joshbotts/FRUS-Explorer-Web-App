// The NARA Catalog proxy, Look Up and Send to Zotero Library (PLAN's S22e). The server asks NARA and Zotero
// with the keys it keeps, the user's own or for NARA the instance's, which never reach the page: a search is
// sent to the server, as a change is, with the user's token, and its answer is NARA's records alone. Look
// Up's candidates are the kit's reading of a selection and the passage around it, which needs no key. A
// send runs as a job on the server's queue (S35b), which the page follows to what Zotero took; one that
// stopped part-way is kept, and the next send of its subject finishes it.
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { getJSON } from './client';
import { whenAnswered } from './collections';
import type { AnyonesPath } from './roles';
import { isTeamGone } from './spaces';
import { ask, change } from './userData';

const segment = encodeURIComponent;

/**
 * A search of the NARA Catalog: Look Up's, a strategy of the kit's with its text; or Source Explorer's, the
 * query the app's `load()` runs for a note, as its NARA Catalog section names it.
 */
export interface NARASearch {
  strategy?: string;
  query?: string;
  route?: string;
  lot?: string;
  recordGroup?: string;
  keywords?: string;
  library?: string;
  collection?: string;
}

/** A NARA Catalog record as the app's rows show it. */
export interface NARACatalogRecord {
  naId: string;
  title: string;
  catalogURL: string;
  scopeNote?: string;
  recordGroupNumber?: string;
  seriesTitle?: string;
  dateRange?: string;
}

export interface NARASearchAnswer {
  results: NARACatalogRecord[];
  /** Whether the server kept the answer from an earlier search of the same query. */
  cached: boolean;
}

/** `GET /api/v1/nara`: whose key a search uses, and with the instance's the user's calls of the day. */
export interface NARAStatus {
  key?: 'user' | 'instance';
  quota?: { used: number; limit: number };
  offline: boolean;
}

export const naraStatusQuery = queryOptions({
  queryKey: ['nara'],
  queryFn: ({ signal }) => getJSON<NARAStatus>('/api/v1/nara', undefined, signal),
  staleTime: 0,
  retry: false,
});

/** Whether a search can be made: a key to ask with, the user's or the instance's, on a server that is not offline. */
export function canSearch(status: NARAStatus | undefined): boolean {
  return !!status?.key && !status.offline;
}

/** Runs `search`; the user's count of the day is read again after it. */
export async function searchNARA(client: QueryClient, search: NARASearch): Promise<NARASearchAnswer> {
  const answer = (await ask<NARASearchAnswer>(client, '/api/v1/nara/search', search))!;
  void client.invalidateQueries({ queryKey: naraStatusQuery.queryKey });
  return answer;
}

/** One reading of a selection (`NARALookupCandidate`), with the record the bundled indexes give it. */
export interface LookUpCandidate {
  id: string;
  label: string;
  query: string;
  strategy: string;
  origin: 'selection' | 'context';
  resolution?: { naId: string; title: string; catalogURL: string };
}

/** A strategy of the kit's, in its words, and whether it searches NARA, which needs a key. */
export interface LookUpStrategy {
  id: string;
  name: string;
  hint: string;
  searches: boolean;
}

/** A filing period and its manuals (`SourceExplorerPanels.allFilingPeriods`). */
export interface FilingPeriod {
  id: string;
  label: string;
  url: string;
  manuals: { url: string; label?: string }[];
}

/** Look Up's sheet: the readings, best first, the strategy it opens on, the strategies and the periods. */
export interface LookUpAnswer {
  candidates: LookUpCandidate[];
  strategy: string;
  strategies: LookUpStrategy[];
  periods: FilingPeriod[];
}

/**
 * What the reader sends of a selection: its text, and its offsets in the document's flat text when it is in
 * the text, or its footnote's text when it is in a footnote.
 */
export interface LookUpSelection {
  text: string;
  start?: number;
  end?: number;
  blockText?: string;
}

export function lookUpQuery(client: QueryClient, volumeId: string, documentId: string, selection: LookUpSelection) {
  return queryOptions({
    queryKey: ['lookUp', volumeId, documentId, selection],
    queryFn: async () =>
      (await ask<LookUpAnswer>(client, `/api/v1/volumes/${segment(volumeId)}/documents/${segment(documentId)}/lookup`, selection))!,
    staleTime: Infinity,
    retry: false,
  });
}

/** What a send to Zotero added (`ZoteroSendResult`), with the documents a finish left in the library. */
export interface ZoteroSent {
  addedItems: number;
  failedItems: number;
  addedNotes: number;
  itemsLeftInLibrary: number;
  webURL?: string;
}

/** A send's job (S35b): where it stands, and what the send last said, each step and each wait on Zotero. */
export interface ZoteroJob {
  id: string;
  state: 'queued' | 'running' | 'succeeded' | 'failed' | 'cancelled';
  progress?: string;
  error?: string;
}

/** A send that stopped part-way, which Finish Sending finishes (`StoppedZoteroSend`). */
export interface ZoteroStopped {
  writtenItemCount: number;
  writtenNoteCount: number;
  writeInFlight?: 'collection' | 'items' | 'notes';
  updatedAt: string;
  expiresAt: string;
  reason?: string;
}

/**
 * A subject's send as the server answers for it: its job while it waits or runs, or, from the job's own
 * route, once it has ended, what it added or why not; and the send that stopped part-way, if the user's
 * Zotero key has one to finish.
 */
export interface ZoteroSendState {
  job?: ZoteroJob;
  sent?: ZoteroSent;
  failure?: { code: string; detail: string };
  stopped?: ZoteroStopped;
}

/** Cite's send's route: the document, with the user's tags and notes, into their Zotero library. */
export const zoteroDocumentPath = (volumeId: string, documentId: string) =>
  `/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/zotero` as const;

/** The export sheet's: the collection's documents, into a Zotero collection of its name; kept in the history. */
export const zoteroCollectionPath = (collectionId: string) => `/api/v1/me/collections/${segment(collectionId)}/zotero` as const;

/** Whether a job has yet to end. */
export const unfinished = (state: ZoteroJob['state'] | undefined) => state === 'queued' || state === 'running';

/** The send of the subject at `path` that waits or runs, and the one that stopped part-way. */
export function zoteroSendQuery(path: string) {
  return queryOptions({
    queryKey: ['zoteroSend', path],
    queryFn: ({ signal }) => getJSON<ZoteroSendState>(path, undefined, signal),
    retry: false,
  });
}

/**
 * The send's job, asked again each second until it ends. Its end is the subject's answer too: the
 * stopped send it leaves, or none; and a collection's send has written its history rows.
 */
export function zoteroJobQuery(client: QueryClient, path: string, id: string, records: boolean) {
  return queryOptions({
    queryKey: ['zoteroSendJob', id],
    queryFn: async ({ signal }) => {
      const answer = await getJSON<ZoteroSendState>(`/api/v1/me/zotero/sends/${segment(id)}`, undefined, signal);
      if (answer.job && !unfinished(answer.job.state)) {
        client.setQueryData<ZoteroSendState>(zoteroSendQuery(path).queryKey, { stopped: answer.stopped });
        if (records) void client.invalidateQueries({ queryKey: ['history'] });
      }
      return answer;
    },
    meta: { followsJob: true },
    // One poll that fails is asked again before the row says so.
    retry: 2,
    // A team that is gone answers for it no more (S39a).
    refetchInterval: (query) => (unfinished(query.state.data?.job?.state) && !isTeamGone(query.state.error) ? 1_000 : false),
  });
}

/** Sends the subject at `path`, or finishes its stopped send: the job's answer, or the one already under way. */
export async function startZoteroSend(client: QueryClient, path: AnyonesPath): Promise<ZoteroSendState> {
  return (await change<ZoteroSendState>(client, 'POST', path))!;
}

/** The export sheet's send: the collection as the user last left it, its name and entries once their edits have been answered. */
export async function sendCollectionToZotero(client: QueryClient, collectionId: string): Promise<ZoteroSendState> {
  await whenAnswered(collectionId);
  return await startZoteroSend(client, zoteroCollectionPath(collectionId));
}
