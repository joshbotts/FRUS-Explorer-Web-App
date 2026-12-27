// The People screen and a curator's corrections (PLAN's S21g): the served index's person rollup, as the app's
// People browser lists it, an identity's sheet, the corrections a curator makes to it, Merge and Separate, and the
// one made to a document's classification in the rail. Each correction is answered once the index has taken it, on a
// Standalone server, or kept for the next export an Import server installs; either way what the browser holds of
// the people, of search and of the document is asked for again. A sheet's subject chip asks for the volumes covering
// its subject, its pivot (S21g's follow-up), which the bundled files answer whatever the index holds.
import { keepPreviousData, queryOptions, type QueryClient } from '@tanstack/react-query';
import { getJSON } from './client';
import { corpusQueryKeys, retryServerFaults } from './endpoints';
import { change, searchesChanged } from './userData';

const segment = encodeURIComponent;

/** One identity of the rollup, as the app's People list prints it. */
export interface PersonRow {
  rollupId: number;
  name: string;
  /** The app's `role · era · N volumes`. */
  subtitle?: string | null;
  mentionCount: number;
  volumeCount: number;
  /** The bundled name authority's id, which a merge's question compares. */
  authorityId?: number | null;
  /** Whether a "possibly the same person" suggestion waits. */
  possibleDuplicate: boolean;
}

export interface PeopleList {
  /** The rollup it came from, which a correction sends back. */
  version: string;
  count: number;
  sections: { letter: string; people: PersonRow[] }[];
  /** Whether it has no one in it while the server indexes volumes, whose people it lists once it has finished. */
  gathering: boolean;
}

/** A person a typed name finds, as Search's Person field lists them (S42a): what tells them from anyone who shares their name. */
export interface PersonOffered {
  rollupId: number;
  name: string;
  /** The spelling a volume prints that has the words typed, where their own name lacks them. */
  printedSpelling?: string;
  /** Their role, as the volumes' lists of persons give it. */
  role?: string;
  /** Their years in those lists and the documents that mention them, "1961–1963 · 245 documents". */
  yearsAndDocuments: string;
}

/** Whom a typed name finds, for Search's Person field: the first twenty of them, and how many there are. */
export interface PeopleOffered {
  /** The name that found them, since the last one's people stay while the next is asked for. */
  typed: string;
  people: PersonOffered[];
  total: number;
  /** Whether the server has yet to gather the people its volumes list, and so finds no one by any name. */
  gathering: boolean;
}

/** Everyone in the People list a typed name finds (S42a), by their number in the list of the same `version`. */
export interface PeopleFound {
  /** The name that found them, since the last one's people stay while the next is asked for. */
  typed: string;
  version: string;
  rollupIds: number[];
  /** By number, the spelling a volume prints that has the words typed, for those whose own name lacks them. */
  printedSpellings: Record<string, string>;
  /** Whether the server has yet to gather the people its volumes list, and so finds no one by any name. */
  gathering: boolean;
}

/** A subject of the volumes a person is mentioned in, the kit's ranking's, as the sheet's chip draws it. */
export interface PersonSubject {
  ref: string;
  name: string;
  category: string;
  /** How many of the volumes the person is mentioned in carry it. */
  volumeCount: number;
}

/** An identity's sheet. */
export interface PersonSheet {
  version: string;
  rollupId: number;
  name: string;
  description?: string | null;
  /** The kit's lifespan line: the name authority's years, a gap filled from the register's career. */
  lifespan?: string | null;
  registerRole?: string | null;
  reconciled: boolean;
  authorityId?: number | null;
  mentionCount: number;
  mentions: string;
  active?: string | null;
  /** Subjects, in the kit's order; none where the sheet shows no section. */
  subjects: PersonSubject[];
  viafURL?: string | null;
  wikidataURL?: string | null;
  /**
   * Career, the register's posts in its order, each the kit's title and dates, how it ended and the register's note on the
   * post itself, as that it was declined; none where the sheet shows no section.
   */
  career: { title: string; dates?: string | null; ending?: string | null; note?: string | null }[];
  candidates: { rollupId: number; name: string; reason?: string | null }[];
  records: { volumeId: string; ref: string; name: string }[];
}

/** A chip's pivot: every volume covering a subject, by volume id, each by the title its citation names (#2188). */
export interface SubjectVolumes {
  ref: string;
  volumes: { volumeId: string; title?: string | null }[];
}

/** Where a correction stands once it is kept. */
export interface CorrectionOutcome {
  /** `applied`: the index holds it; `waiting`: a job will apply it; `nextExport`: the next export installed takes it. */
  state: 'applied' | 'waiting' | 'nextExport';
  entryId: string;
}

/** The person corrections kept, as the app's Corrections sheet lists them. */
export interface PersonCorrections {
  items: {
    id: string;
    kind: 'merge' | 'split';
    nameA: string;
    nameB?: string | null;
    madeBy?: string | null;
    madeAt?: string | null;
    applied: boolean;
  }[];
  mode: 'import' | 'standalone';
}

/** A document's classification, as the rail's Classification section shows it. */
export interface DocumentClassification {
  indexed: boolean;
  isEditorialNote?: boolean | null;
  parsedIsEditorialNote?: boolean | null;
  correction?: { isEditorialNote: boolean; madeBy?: string | null; madeAt?: string | null } | null;
  waiting?: 'correction' | 'restore' | null;
  canCorrect: boolean;
  mode: 'import' | 'standalone';
}

/** One entry of the log, as an admin reads it. */
export interface CorrectionLogEntry {
  id: string;
  correction: 'classification' | 'person';
  action: 'made' | 'undone';
  overrideId: string;
  volumeId?: string | null;
  documentId?: string | null;
  isEditorialNote?: boolean | null;
  kind?: 'merge' | 'split' | null;
  userId: string;
  userName: string;
  madeAt: string;
  appliedAt?: string | null;
  title?: string | null;
  nameA?: string | null;
  nameB?: string | null;
}

export interface CorrectionLog {
  entries: CorrectionLogEntry[];
  mode: 'import' | 'standalone';
}

export const correctionLogQuery = queryOptions({
  queryKey: ['admin', 'corrections'],
  queryFn: ({ signal }) => getJSON<CorrectionLog>('/api/v1/admin/corrections', undefined, signal),
  staleTime: 0,
  retry: false,
});

/**
 * The served rollup's people, some 18,000 on a full corpus: read once, and again only after a correction, or when a
 * correction finds the rollup rebuilt since (`PEOPLE_CHANGED`); and every fifteen seconds while the server is still
 * gathering them, since the rollup is built after the job's last volume, with no count of `/readyz`'s to say so.
 */
export const peopleQuery = queryOptions({
  queryKey: ['people'],
  queryFn: ({ signal }) => getJSON<PeopleList>('/api/v1/people', undefined, signal),
  staleTime: Infinity,
  refetchInterval: (query) => (query.state.data?.gathering ? 15_000 : false),
  retry: retryServerFaults,
});

/** The people `name` finds, for Search's Person field, asked for again while the server is still gathering them. */
export function peopleOfferedQuery(name: string) {
  return queryOptions({
    queryKey: ['people', 'offered', name],
    queryFn: async ({ signal }): Promise<PeopleOffered> => ({
      ...(await getJSON<Omit<PeopleOffered, 'typed'>>('/api/v1/people/matches', new URLSearchParams({ q: name }), signal)),
      typed: name,
    }),
    staleTime: 60_000,
    placeholderData: keepPreviousData,
    refetchInterval: (query) => (query.state.data?.gathering ? 15_000 : false),
    retry: retryServerFaults,
  });
}

/** Everyone in the list of `version` that `name` finds, asked for again while the server is still gathering them. */
export function peopleFoundQuery(name: string, version: string) {
  return queryOptions({
    queryKey: ['people', 'filter', version, name],
    queryFn: async ({ signal }): Promise<PeopleFound> => ({
      ...(await getJSON<Omit<PeopleFound, 'typed'>>('/api/v1/people/filter', new URLSearchParams({ q: name }), signal)),
      typed: name,
    }),
    staleTime: 60_000,
    refetchInterval: (query) => (query.state.data?.gathering ? 15_000 : false),
    retry: retryServerFaults,
  });
}

/** The sheet of whoever has the number, for a row of the list of `version`: another list numbers everyone otherwise (S42b). */
export function personQuery(rollupId: number, version: string | undefined) {
  return queryOptions({
    queryKey: ['people', 'person', rollupId, version ?? null],
    queryFn: ({ signal }) => getJSON<PersonSheet>(`/api/v1/people/${rollupId}`, undefined, signal),
    // A rollup built again since the list was read may number no one so: said at once, not after retries.
    retry: retryServerFaults,
  });
}

/** A subject's covering volumes, from the server's bundled files, which do not change while it runs. */
export function subjectVolumesQuery(ref: string) {
  return queryOptions({
    queryKey: ['subjects', ref, 'volumes'],
    queryFn: ({ signal }) => getJSON<SubjectVolumes>(`/api/v1/subjects/${segment(ref)}/volumes`, undefined, signal),
    staleTime: Infinity,
    retry: retryServerFaults,
  });
}

export const personCorrectionsQuery = queryOptions({
  queryKey: ['people', 'corrections'],
  queryFn: ({ signal }) => getJSON<PersonCorrections>('/api/v1/me/people/corrections', undefined, signal),
  retry: retryServerFaults,
});

export function classificationQuery(volumeId: string, documentId: string) {
  return queryOptions({
    queryKey: ['classification', volumeId, documentId],
    queryFn: ({ signal }) =>
      getJSON<DocumentClassification>(`/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/classification`, undefined, signal),
    retry: retryServerFaults,
  });
}

/**
 * After a correction: every query that reads what the server indexes, as when its index changes, since a
 * document's classification shapes searches, their facets, Browse's badges and the reader's page, and a person
 * correction renumbers the people; and the searches' own.
 */
function corrected(client: QueryClient) {
  for (const key of corpusQueryKeys) void client.invalidateQueries({ queryKey: [key] });
  searchesChanged(client);
}

export async function mergePeople(client: QueryClient, rollupId: number, otherRollupId: number, version: string): Promise<CorrectionOutcome> {
  const outcome = (await change<CorrectionOutcome>(client, 'POST', '/api/v1/me/people/merges', { rollupId, otherRollupId, version }))!;
  corrected(client);
  return outcome;
}

export async function separatePerson(
  client: QueryClient,
  rollupId: number,
  record: { volumeId: string; ref: string },
  version: string,
): Promise<CorrectionOutcome> {
  const outcome = (await change<CorrectionOutcome>(client, 'POST', '/api/v1/me/people/separations', {
    rollupId,
    volumeId: record.volumeId,
    ref: record.ref,
    version,
  }))!;
  corrected(client);
  return outcome;
}

export async function undoPersonCorrection(client: QueryClient, id: string): Promise<CorrectionOutcome> {
  const outcome = (await change<CorrectionOutcome>(client, 'DELETE', `/api/v1/me/people/corrections/${segment(id)}`))!;
  corrected(client);
  return outcome;
}

export async function reclassify(client: QueryClient, volumeId: string, documentId: string, isEditorialNote: boolean): Promise<CorrectionOutcome> {
  const path = `/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/classification` as const;
  const outcome = (await change<CorrectionOutcome>(client, 'PUT', path, { isEditorialNote }))!;
  corrected(client);
  return outcome;
}

export async function restoreClassification(client: QueryClient, volumeId: string, documentId: string): Promise<CorrectionOutcome> {
  const path = `/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/classification` as const;
  const outcome = (await change<CorrectionOutcome>(client, 'DELETE', path))!;
  corrected(client);
  return outcome;
}
