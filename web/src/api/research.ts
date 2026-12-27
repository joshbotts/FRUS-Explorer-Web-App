// Projects, the history and the synced preferences (PLAN's S17f), under /api/v1/me: the project the
// user works in, Project Home and its leads, with its focus subjects and their vocabulary (S25c), the
// research trail with its Session Log and method appendix, and the Mac's synced settings. A change
// asks again what it can change, and an import, which can bring any of it, asks again for all of it
// (`researchImported`).
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { getJSON } from './client';
import { storedWeights } from './related';
import type { Project, ProjectList } from './types';
import { fromVersion, inTurnOf, versionToSend } from './recordVersions';
import type { EditorClient } from './roles';
import { change, noteForReader, projectsQuery, recordChanged } from './userData';

const segment = encodeURIComponent;

/** The project the user works in; absent for Global Context. */
export interface ActiveProject {
  projectId?: string;
}

/** One subject of the vocabulary a project's focus is chosen from (S25c), the kit's `SubjectOption`. */
export interface FocusSubject {
  /** What a project's `defaultSubjectTagIds` holds of it. */
  ref: string;
  name: string;
  category: string;
  subcategory: string;
  /** How many volumes' profiles carry it. */
  volumeCount: number;
}

/** The vocabulary, in its own order: the focus subjects editor's All subjects. */
export interface FocusSubjectList {
  total: number;
  items: FocusSubject[];
}

/** Project Home's account of a project, as the app's view shows it. */
export interface ProjectHome {
  project: Project;
  isActive: boolean;
  counts: { collections: number; notes: number; documentsVisited: number; searches: number };
  coverage: {
    corpusId: string;
    corpusName: string;
    engagedCount: number;
    totalCount: number;
    untouched: string;
    description: string;
    truncationLine?: string;
    truncationWarns: boolean;
  }[];
  /** The subjects it chose, in the vocabulary's order; absent on a server with no vocabulary, which shows no section. */
  focusSubjects?: FocusSubject[];
  /** The subjects their editor suggests from the project's volumes, those chosen left out; absent with `focusSubjects`. */
  focusSuggestions?: FocusSubject[];
  hasTags: boolean;
  focusTags: { id: string; name: string }[];
  leads: ProjectLead[];
  /** Where the newest computation of its leads stands (S23d); absent when none was asked for since the server started. */
  leadsRefresh?: LeadsRefresh;
  recentVisits: { volumeId: string; documentId: string; title: string }[];
  recentNotes: { id: string; volumeId: string; documentId: string }[];
  recentSearches: { id: string; queryText: string; resultCount: number }[];
  isEmpty: boolean;
}

/** Where a computation of a project's leads stands: a job of the server's queue (S23d). */
export interface LeadsRefresh {
  state: 'queued' | 'running' | 'succeeded' | 'failed' | 'cancelled';
  finishedAt?: string;
  /** Why it failed, in the server's words. */
  error?: string;
}

/** Whether a project's leads are being found: its computation waits or runs. */
export function findingLeads(home: Pick<ProjectHome, 'leadsRefresh'> | undefined): boolean {
  return home?.leadsRefresh?.state === 'queued' || home?.leadsRefresh?.state === 'running';
}

/** One of Suggested Next's leads, computed on the server (S23d) or brought by an import from the Mac. */
export interface ProjectLead {
  id: string;
  volumeId: string;
  documentId: string;
  title: string;
  isNew: boolean;
  relatedCount: number;
  isEditorialNote: boolean;
  /** The line under it, its document's text in the served index; absent while none is served or it holds none. */
  snippet?: string;
}

/** One recorded visit. */
export interface DocumentVisit {
  id: string;
  volumeId: string;
  documentId: string;
  displayTitle?: string;
  /** The row's first line: the document's title, else `volumeId · documentId`. */
  title: string;
  /** `volumeId · documentId` under a title; absent when the title is that pair. */
  caption?: string;
  accessedAt?: string;
  projectId?: string;
}

/** One recorded search, with its count and scope in the method appendix's words. */
export interface SearchRun {
  id: string;
  queryText: string;
  resultCount: number;
  executedAt?: string;
  projectId?: string;
  count: string;
  countBasis: string;
  scope: string;
  workingCorpusId?: string;
}

/** One recorded export. */
export interface ExportRecord {
  id: string;
  format: string;
  formatName: string;
  documentCount: number;
  collectionName?: string;
  title: string;
  exportedAt?: string;
  projectId?: string;
}

/** One page of the trail for a project's scope. */
export interface HistoryPage {
  scope: string;
  limit: number;
  documents: DocumentVisit[];
  searches: SearchRun[];
  exports: ExportRecord[];
  totalDocuments: number;
  totalSearches: number;
  totalExports: number;
  projects: { id: string; name: string }[];
  loggingEnabled: boolean;
}

/** The scope a page of the trail reads: every row, those under no project, or one project's. */
export type HistoryScope = 'all' | 'unfiled' | string;

/** One session's activity, as the Session Log draws it. */
export interface SessionActivity {
  id: string;
  kind: 'documentOpen' | 'search' | 'export';
  timestamp: string;
  projectId?: string;
  volumeId?: string;
  documentId?: string;
  displayTitle?: string;
  query?: string;
  resultCount?: number;
  format?: string;
  formatName?: string;
  documentCount?: number;
  collectionName?: string;
}

/** The Session Log and the Research Sessions pane's summary. */
export interface SessionLog {
  sessions: {
    id: string;
    startedAt: string;
    endedAt: string;
    duration: number;
    activityCount: number;
    isOngoing: boolean;
    activities: SessionActivity[];
  }[];
  loadedActivities: number;
  totalActivities: number;
  pageLimit: number;
  hasMore: boolean;
  summary: { sessionCount: number; isSessionCountExact: boolean; eventCount: number; lastSessionStart?: string };
}

/** The row a search screen last wrote, which its next run of the same query refreshes. */
export interface SearchAnchor {
  entryId: string;
  queryText: string;
}

export interface RecordedSearchRun {
  outcome: 'inserted' | 'refreshed' | 'suppressed' | 'skipped';
  anchor?: SearchAnchor;
  search?: SearchRun;
}

/** The user's synced preferences, the Mac's `SyncedPreferences`. */
export interface Preferences {
  /** `historyAtState`, `chicago` or `turabian`, or empty for none chosen. */
  citationStyle: string;
  /** `read`, `research` or `rememberLast`, or empty for none chosen, which is Remember Last. */
  defaultDocumentMode: string;
  researchLoggingEnabled: boolean;
  tagOrder: string[];
  projectOrder: string[];
  wordCloud: {
    minLength: number;
    minCount: number;
    foldPlurals: boolean;
    filterMarkings: boolean;
    excludeBoilerplate: boolean;
    globalStopwords: string[];
    lensStopwordsJSON: string;
    /** Each lens's own hidden words, by the lens's raw value, as the Mac's settings read them (S24i). */
    lensStopwords: Record<string, string[]>;
  };
  createdAt?: string;
  updatedAt?: string;
}

/** What a change to the preferences may set. */
export type PreferenceChange = Partial<
  Pick<Preferences, 'citationStyle' | 'defaultDocumentMode' | 'researchLoggingEnabled' | 'tagOrder' | 'projectOrder'>
>;

/** The rows a page of the trail holds at first, and how many Show More adds (`HistoryPaneSnapshot`). */
export const historyPageLimit = 500;
export const historyPageIncrement = 500;
/** The activities the Session Log loads at first, and how many Show More adds (`SessionLogSnapshot`). */
export const sessionLogLimit = 1000;
export const sessionLogIncrement = 1000;

export function projectHomeQuery(projectId: string) {
  return queryOptions({
    queryKey: ['projectHome', projectId],
    queryFn: ({ signal }) => getJSON<ProjectHome>(`/api/v1/me/projects/${segment(projectId)}/home`, undefined, signal),
    staleTime: 30_000,
    retry: false,
  });
}

/** The subjects a project's focus is chosen from: the app's bundled vocabulary, the same until the server starts again. */
export const focusSubjectsQuery = queryOptions({
  queryKey: ['focusSubjects'],
  queryFn: ({ signal }) => getJSON<FocusSubjectList>('/api/v1/me/focus-subjects', undefined, signal),
  staleTime: 60 * 60_000,
  retry: false,
});

export function historyQuery(scope: HistoryScope, limit: number) {
  return queryOptions({
    queryKey: ['history', scope, limit],
    queryFn: ({ signal }) =>
      getJSON<HistoryPage>('/api/v1/me/history', new URLSearchParams({ scope, limit: String(limit) }), signal),
    staleTime: 0,
    retry: false,
    placeholderData: (previous) => previous,
  });
}

export function sessionLogQuery(limit: number) {
  return queryOptions({
    queryKey: ['sessionLog', limit],
    queryFn: ({ signal }) => getJSON<SessionLog>('/api/v1/me/history/sessions', new URLSearchParams({ limit: String(limit) }), signal),
    staleTime: 0,
    retry: false,
    placeholderData: (previous) => previous,
  });
}

export const preferencesQuery = queryOptions({
  queryKey: ['preferences'],
  queryFn: ({ signal }) => getJSON<Preferences>('/api/v1/me/preferences', undefined, signal),
  staleTime: 60_000,
  retry: false,
});

/** After a project changes, every list of them and every account of one, and what a note names of them. */
function projectsChanged(client: QueryClient) {
  // Plan a Visit's gate reads the project's engaged documents, which its focus tags are among (#1457).
  for (const key of ['projects', 'projectHome', 'projectVisit', 'history', 'notes', 'note', 'documentNotes', 'exportContents']) {
    void client.invalidateQueries({ queryKey: [key] });
  }
}

/** After the trail changes, what reads it: the history, the Session Log, Project Home and the counts. */
export function trailChanged(client: QueryClient) {
  for (const key of ['history', 'sessionLog', 'projectHome', 'exportContents']) void client.invalidateQueries({ queryKey: [key] });
}

/** New Project…: made, and the project the user works in. */
export async function createProject(client: EditorClient, name: string, researchQuestion?: string): Promise<Project> {
  const project = (await change<Project>(client, 'POST', '/api/v1/me/projects', { name, researchQuestion }))!;
  projectsChanged(client);
  return project;
}

/**
 * A change of a project made from `version`, the project's version the page read (S38d), after whose refusal because
 * it changed since every list of projects, and Project Home, is read again, to show it as it stands.
 */
async function projectChange<T>(work: Promise<T>, client: QueryClient): Promise<T> {
  try {
    return await work;
  } catch (error) {
    if (recordChanged(error)) {
      projectsChanged(client);
      void client.invalidateQueries({ queryKey: ['projectHome'] });
    }
    throw error;
  }
}

/** The editor's Save, Project Home's question, the focus subjects or the focus tags, from the project's `version`. */
export async function updateProject(
  client: EditorClient,
  id: string,
  fields: { name?: string; researchQuestion?: string; defaultSubjectTagIds?: string[]; defaultUserTagIds?: string[] },
  version?: number,
): Promise<Project> {
  const path = `/api/v1/me/projects/${segment(id)}`;
  // In the project's turn, so that a save sent while another is on its way names the version that one makes (S39a).
  const project = await projectChange(
    inTurnOf('project', id, () =>
      fromVersion('project', id, version, async (sent) => (await change<Project>(client, 'PATCH', path, fields, sent))!, (made) => made.version?.number),
    ),
    client,
  );
  // Project Home's project is the server's answer at once; what follows from it comes when it is read again.
  client.setQueriesData<ProjectHome>({ queryKey: ['projectHome'] }, (home) =>
    home && home.project.id.toUpperCase() === project.id.toUpperCase() ? { ...home, project } : home,
  );
  projectsChanged(client);
  return project;
}

export async function deleteProject(client: EditorClient, id: string, version?: number): Promise<void> {
  await projectChange(change(client, 'DELETE', `/api/v1/me/projects/${segment(id)}`, undefined, versionToSend('project', id, version)), client);
  projectsChanged(client);
}

/** Merge into…: answers the project that takes what was filed under this one. */
export async function mergeProject(client: EditorClient, id: string, into: string, version?: number): Promise<Project> {
  const path = `/api/v1/me/projects/${segment(id)}/merge`;
  const project = (await projectChange(change<Project>(client, 'POST', path, { into }, versionToSend('project', id, version)), client))!;
  projectsChanged(client);
  // What was filed under it moves to its next version, filed under the other (S38d): the collections, plans and
  // summaries the page holds are read again, so that a change made from them is not refused as another window's.
  for (const key of ['collection', 'collections', 'visit', 'visits', 'documentSummaries', 'summary']) {
    void client.invalidateQueries({ queryKey: [key] });
  }
  return project;
}

/** The project picker: a project to work in, or none, Global Context. */
/**
 * The project chosen and not yet answered, shown at once by every picker over the server's, as the
 * preferences' changes are, until the newest choice is answered: then the server's stands, or, when
 * it refuses, the one it holds.
 */
let pendingActive: { projectId: string | null } | undefined;
let activeChoicesSent = 0;
const activeListeners = new Set<() => void>();

function setPendingActive(next: { projectId: string | null } | undefined) {
  pendingActive = next;
  for (const listener of activeListeners) listener();
}

export function subscribePendingActiveProject(listener: () => void): () => void {
  activeListeners.add(listener);
  return () => {
    activeListeners.delete(listener);
  };
}

export function pendingActiveProject(): { projectId: string | null } | undefined {
  return pendingActive;
}

export async function setActiveProject(client: QueryClient, projectId: string | null): Promise<ActiveProject> {
  const sent = ++activeChoicesSent;
  setPendingActive({ projectId });
  try {
    const active = (await change<ActiveProject>(client, 'PUT', '/api/v1/me/active-project', { projectId }))!;
    if (sent === activeChoicesSent) {
      client.setQueryData<ProjectList>(projectsQuery.queryKey, (list) => list && { ...list, activeProjectId: active.projectId });
      setPendingActive(undefined);
    }
    for (const key of ['projects', 'projectHome']) void client.invalidateQueries({ queryKey: [key] });
    return active;
  } catch (error) {
    if (sent === activeChoicesSent) {
      setPendingActive(undefined);
      void client.invalidateQueries({ queryKey: projectsQuery.queryKey });
    }
    throw error;
  }
}

/**
 * Suggested Next's Refresh (S23d): the project's leads computed again on the server, with the tuning
 * this browser keeps for a project with none of its own, as the app's recompute reads its device's.
 */
export async function refreshLeads(client: EditorClient, projectId: string): Promise<LeadsRefresh> {
  const weights = storedWeights();
  const job = (await change<LeadsRefresh>(client, 'POST', `/api/v1/me/projects/${segment(projectId)}/leads/refresh`,
    weights === undefined ? {} : { weights }))!;
  await client.invalidateQueries({ queryKey: ['projectHome', projectId] });
  return job;
}

/** Suggested Next's ×. */
export async function dismissLead(client: EditorClient, projectId: string, leadId: string): Promise<void> {
  await change(client, 'POST', `/api/v1/me/projects/${segment(projectId)}/leads/${segment(leadId)}/dismiss`);
  // Waited for: the lead's row, and the button just pressed, go with the list as it is read again.
  await client.invalidateQueries({ queryKey: ['projectHome', projectId] });
}

/** A document the reader opened, at `address`, which the trail records while Log Research Sessions is on. */
export async function recordVisit(client: QueryClient, volumeId: string, documentId: string, address: string): Promise<void> {
  if (await noteForReader(client, '/api/v1/me/history/documents', { volumeId, documentId }, address)) trailChanged(client);
}

/**
 * A search the screen ran at `address`, recorded as the Mac's search window records one, with its anchor; with `within`, a layer
 * of Search Within These Results inside the list it names, whose engine the list decides (S27e). Null where the reader didn't
 * choose the address.
 */
export async function recordSearch(
  client: QueryClient,
  address: string,
  search: string,
  anchor?: SearchAnchor,
  engine: 'keywords' | 'meaning' = 'keywords',
  within?: string,
): Promise<RecordedSearchRun | null> {
  // A search by meaning is recorded as one, its list whole under the Meaning route's signature (S27d).
  const body = { search, anchor, ...(engine === 'meaning' ? { mode: engine } : {}), ...(within !== undefined ? { within } : {}) };
  const run = await noteForReader<RecordedSearchRun>(client, '/api/v1/me/history/searches', body, address);
  if (run?.outcome === 'inserted' || run?.outcome === 'refreshed') trailChanged(client);
  return run;
}

/** A history row's Delete. */
export async function deleteHistoryEntry(client: QueryClient, kind: 'documents' | 'searches' | 'exports', id: string): Promise<void> {
  await change(client, 'DELETE', `/api/v1/me/history/${kind}/${segment(id)}`);
  trailChanged(client);
}

/** Delete Recorded Sessions…: every visit, search and export. */
export async function deleteTrail(client: QueryClient): Promise<{ visits: number; searches: number; exports: number }> {
  const deleted = (await change<{ visits: number; searches: number; exports: number }>(client, 'DELETE', '/api/v1/me/history'))!;
  trailChanged(client);
  return deleted;
}

/**
 * The preference changes sent and not yet answered. Each shows at once over the server's copy, as a
 * control's own choice does, until the newest is answered: then the server's copy stands, or, when the
 * server refuses it, its copy as it was. An older answer arriving after a newer change is sent is not
 * the copy, since it lacks the newer change.
 */
let pendingPreferences: PreferenceChange = {};
let preferenceChangesSent = 0;
const pendingListeners = new Set<() => void>();

function setPendingPreferences(next: PreferenceChange) {
  pendingPreferences = next;
  for (const listener of pendingListeners) listener();
}

export function subscribePendingPreferences(listener: () => void): () => void {
  pendingListeners.add(listener);
  return () => {
    pendingListeners.delete(listener);
  };
}

export function pendingPreferenceChanges(): PreferenceChange {
  return pendingPreferences;
}

export async function updatePreferences(client: QueryClient, changed: PreferenceChange): Promise<Preferences> {
  const sent = ++preferenceChangesSent;
  setPendingPreferences({ ...pendingPreferences, ...changed });
  try {
    const preferences = (await change<Preferences>(client, 'PATCH', '/api/v1/me/preferences', changed))!;
    if (sent === preferenceChangesSent) {
      client.setQueryData(preferencesQuery.queryKey, preferences);
      setPendingPreferences({});
    }
    if (changed.researchLoggingEnabled !== undefined) trailChanged(client);
    return preferences;
  } catch (error) {
    if (sent === preferenceChangesSent) {
      setPendingPreferences({});
      void client.invalidateQueries({ queryKey: preferencesQuery.queryKey });
    }
    throw error;
  }
}

/** The method appendix's address, in `format`, its dates in this browser's time zone. */
export function appendixPath(format: 'markdown' | 'csv'): string {
  let timeZone = 'UTC';
  try {
    timeZone = Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';
  } catch {
    // A browser that names no zone gets UTC's dates.
  }
  return `/api/v1/me/history/appendix?${new URLSearchParams({ format, timeZone }).toString()}`;
}
