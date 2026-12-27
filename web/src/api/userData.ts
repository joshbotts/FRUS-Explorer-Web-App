// The user's own data, under /api/v1/me (PLAN's S14c): who the server takes the browser to be, with
// the token every change carries, the user's tags, theirs and a document's, a document's highlights
// (S15c), the user's research notes, a document's summaries and the user's projects (S15d), the
// import of a Mac JSON export (S16c), the export and what it carries (S16d), and the user's tags
// counted over a search (S17d). A change that the server refuses for its token, as after a restart,
// asks for a new one and is sent once more, but never as anyone else: the token of a page whose reader is no longer the person
// signed in at the browser is refused as well. A change to the user's notes, summaries or tags changes
// what their searches find, so every search the browser holds is asked again.
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { noteTaken } from './addresses';
import { counted, NeverSent } from './changes';
import { ApiError, getFile, getJSON, sendFile, sendJSON } from './client';
import { retryServerFaults } from './endpoints';
import { formEncode } from './form';
import { leftUnnamed, mayBeReadBy, noteAuth, noteLeft, noteReader, noteSomeoneElse, pageReader, readerChose, readersTurns, signsIn } from './reader';
import { fromVersion, noteNamed, versionToSend } from './recordVersions';
import { type AnyonesPath, type EditorClient, type ManagerClient, isManagersAlone } from './roles';
import { rememberSignedIn } from '../shell/recordChanged';
import { filterFields, type SearchState } from '../search/searchState';
import type {
  DocumentHighlights,
  DocumentNotes,
  DocumentSummaries,
  DocumentTags,
  ExportContents,
  Highlight,
  HighlightColor,
  ImportStatus,
  Me,
  Note,
  NoteList,
  NoteRun,
  NoteSummary,
  ProjectList,
  SearchTagCounts,
  Summary,
  TagList,
  UserTag,
} from './types';

const segment = encodeURIComponent;

/**
 * Notes who is reading, as the server says: whom a refusal because a record changed names as "you" (S38d), and whose page this is,
 * unless it had been `left` by the time the server was asked.
 */
export function noteWhoReads(me: Me, left?: boolean): void {
  rememberSignedIn(me.userId);
  noteAuth(me.auth);
  if (me.auth !== 'none') noteReader(me.userId, left);
}

/**
 * What a page is refused once someone else than its reader is signed in, as the server refuses it (`READER_CHANGED`), where the
 * page finds it first: a proxy may pass on none of what its requests say of whose they are.
 */
function readerChanged(): ApiError {
  noteSomeoneElse();
  const detail = 'Someone else has signed in at this browser since this page was opened.';
  return new ApiError(403, { type: 'about:blank', title: 'Forbidden', status: 403, detail, instance: '/api/v1/me', code: 'READER_CHANGED' });
}

export const meQuery = queryOptions({
  queryKey: ['me'],
  queryFn: async ({ signal }) => {
    const left = leftUnnamed();
    // A tab opened behind another is left until someone comes to it, who may not be who opened it, unless this names them first.
    if (document.visibilityState === 'hidden') noteLeft();
    const me = await getJSON<Me>('/api/v1/me', undefined, signal);
    // Asked again since, the page having been left, this names no one.
    signal.throwIfAborted();
    // Whoever else is signed in now, this page isn't theirs, and keeps the name and the token of the one whose it is.
    if (pageReader() !== null && pageReader() !== me.userId) throw readerChanged();
    noteWhoReads(me, left);
    return me;
  },
  staleTime: Infinity,
  // Where people sign in, a page is no one's until this is answered.
  retry: (failures, error) => signsIn() && retryServerFaults(failures, error),
});

export const tagsQuery = queryOptions({
  queryKey: ['tags'],
  queryFn: ({ signal }) => getJSON<TagList>('/api/v1/me/tags', undefined, signal),
  staleTime: 60_000,
  retry: false,
});

function documentTagsPath(volumeId: string, documentId: string): string {
  return `/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/tags`;
}

export function documentTagsQuery(volumeId: string, documentId: string) {
  return queryOptions({
    queryKey: ['documentTags', volumeId, documentId],
    queryFn: ({ signal }) => getJSON<DocumentTags>(documentTagsPath(volumeId, documentId), undefined, signal),
    staleTime: 60_000,
    retry: false,
  });
}

/**
 * The user's tags, each counted over the search's results, as the Mac's My Tags toggles count them
 * when the filter is opened, never before. Another search's counts never stand in while the next
 * load, as the Mac's toggles show none while they count.
 */
export function searchTagsQuery(state: SearchState, enabled: boolean, engine: 'keywords' | 'meaning' = 'keywords', within?: string) {
  const search = filterFields(state);
  // A search by meaning's are counted over the rows it listed (S27d), and a layer's over its rows inside the list it
  // names (S27e).
  const asked = within !== undefined ? { ...search, within } : engine === 'meaning' ? { ...search, mode: engine } : search;
  return queryOptions<SearchTagCounts, unknown, SearchTagCounts, unknown[]>({
    queryKey: ['searchTags', search, engine, within],
    queryFn: ({ signal }) => getJSON<SearchTagCounts>('/api/v1/me/search/tags', formEncode(asked), signal),
    enabled,
    staleTime: 5 * 60_000,
    retry: false,
  });
}

/**
 * After a change to what the user's searches read, their notes, summaries, tags and a document's,
 * every search the browser holds is read again: its results, readings, facets and inspector counts,
 * and the tags' counts.
 */
export function searchesChanged(client: QueryClient) {
  // A search by meaning's rows (S27d), a held list and a layer (S27e) carry the user's tags too.
  for (const key of ['search', 'timeline', 'concordance', 'facets', 'inspect', 'searchTags', 'meaning', 'held', 'layer']) {
    void client.invalidateQueries({ queryKey: [key] });
  }
}

/**
 * Sends what `send` does with the user's token, and once more with a new one if the server no longer knows it, as after a restart.
 * It doesn't know it either once someone else has signed in at the browser, whose session the page's requests now carry: their
 * token isn't given to this page (`meQuery`), and what was made on it is refused, and sent to no one: nor once the page's reader is
 * back, since it was made before that. Nor is anything sent from a page that was left before anyone was known to be reading it, for
 * whoever is there since.
 */
export async function withToken<T>(client: QueryClient, send: (token: string) => Promise<T>): Promise<T> {
  const made = readersTurns();
  // Asked once, so that what is made here is answered as soon as the server says that it can't tell who makes it. Where the page is
  // asking already, this waits for that, tried again as it is.
  const asked = { ...meQuery, retry: false };
  const me = await client.ensureQueryData(asked);
  if (me.auth !== 'none' && !mayBeReadBy(me.userId)) throw readerChanged();
  try {
    return await send(me.csrfToken);
  } catch (error) {
    if (!(error instanceof ApiError && error.code === 'CSRF_TOKEN_INVALID')) throw error;
    const fresh = await client.fetchQuery({ ...asked, staleTime: 0 });
    if (made !== readersTurns()) throw new NeverSent();
    return await send(fresh.csrfToken);
  }
}

type Method = 'POST' | 'PUT' | 'PATCH' | 'DELETE';

/**
 * Sends a change with the user's token, and once more with a new one if the server no longer knows it; with `version`,
 * the version of the record the page read, which the server holds the change to (S38d). A change to the space's research takes
 * the client of a reader who may make one (S39c, api/roles.ts), and any reader's client sends only what is any reader's to.
 */
export function change<T>(client: EditorClient, method: Method, path: string, body?: unknown, version?: number): Promise<T | null>;
export function change<T>(client: QueryClient, method: Method, path: AnyonesPath, body?: unknown, version?: number): Promise<T | null>;
export async function change<T>(client: QueryClient, method: Method, path: string, body?: unknown, version?: number) {
  if (import.meta.env.DEV && isManagersAlone(method, path)) throw new Error(`${method} ${path} is a manager's alone: send it with runTeam.`);
  try {
    return await counted(() => withToken(client, (token) => sendJSON<T>(method, path, token, body, version)));
  } catch (error) {
    noteNamed(error, version);
    throw error;
  }
}

/** Sends a change to the team itself, its members or all it holds, which its managers alone may make (S39c). */
export async function runTeam<T>(client: ManagerClient, method: Method, path: string, body?: unknown) {
  return counted(() => withToken(client, (token) => sendJSON<T>(method, path, token, body)));
}

/**
 * Sends what the page notes for the reader as they work, as a visit for their trail: a refusal keeps no one on the page (S39a). What
 * the page did of itself at an `address` is noted only if they chose it, and not the tab's last reader (`addresses.ts`), which is
 * known once they are, and this gives null where they didn't.
 */
export async function noteForReader<T>(client: QueryClient, path: AnyonesPath, body?: unknown, address?: string): Promise<T | null> {
  return counted(async () => {
    if (address !== undefined) await client.ensureQueryData({ ...meQuery, retry: false });
    if (address !== undefined && !readerChose(address)) return null;
    const noted = await withToken(client, (token) => sendJSON<T>('POST', path, token, body));
    if (address !== undefined) noteTaken(address);
    return noted;
  }, false);
}

/** Sends a question as a change is sent, which changes nothing of the reader's: the way to another space waits for none (S39a). */
export function ask<T>(client: EditorClient, path: string, body?: unknown): Promise<T | null>;
export function ask<T>(client: QueryClient, path: AnyonesPath, body?: unknown): Promise<T | null>;
export async function ask<T>(client: QueryClient, path: string, body?: unknown) {
  return withToken(client, (token) => sendJSON<T>('POST', path, token, body));
}

/** Whether the server refused a change because its record changed after the page read it (S38d). */
export const recordChanged = (error: unknown) => error instanceof ApiError && error.code === 'RECORD_CHANGED';

/**
 * After a change to a tag itself, every list of tags may name it: the user's and each document's;
 * and a deleted or merged tag's id leaves, or moves in, every note that carried it.
 */
function tagsChanged(client: QueryClient) {
  void client.invalidateQueries({ queryKey: ['tags'] });
  void client.invalidateQueries({ queryKey: ['documentTags'] });
  for (const key of ['notes', 'documentNotes', 'note']) void client.invalidateQueries({ queryKey: [key] });
  // Project Home names its focus tags, and shows them once the reader has a tag (S17f); a deleted or merged tag moves each
  // project that carried it on to its next version (S38d), which the projects' lists then show.
  for (const key of ['projectHome', 'projects']) void client.invalidateQueries({ queryKey: [key] });
  // A smart collection whose saved search filters by a deleted tag says so, and has no documents (PLAN's S38a).
  for (const key of ['collection', 'collectionResults']) void client.invalidateQueries({ queryKey: [key] });
  searchesChanged(client);
}

/** Sets the name the user shows (S38b); every list that names them is read again. */
export async function setDisplayName(client: QueryClient, displayName: string): Promise<Me | null> {
  const me = await change<Me>(client, 'PATCH', '/api/v1/me', { displayName });
  if (me) client.setQueryData(meQuery.queryKey, me);
  void client.invalidateQueries({ queryKey: ['admin'] });
  return me;
}

export async function createTag(client: EditorClient, name: string): Promise<UserTag> {
  const tag = (await change<UserTag>(client, 'POST', '/api/v1/me/tags', { name }))!;
  void client.invalidateQueries({ queryKey: ['tags'] });
  void client.invalidateQueries({ queryKey: ['searchTags'] });
  void client.invalidateQueries({ queryKey: ['projectHome'] });
  return tag;
}

/**
 * A change that the server may refuse because its record changed after the page read it (S38d): `refresh` reads again
 * what the page shows of the record, so that it shows what is there now, and the refusal is thrown on for the page to say.
 */
async function refreshedOnChange<T>(work: Promise<T>, refresh: () => unknown): Promise<T> {
  try {
    return await work;
  } catch (error) {
    if (recordChanged(error)) await refresh();
    throw error;
  }
}

/** A tag renamed, from `version`, the tag's version the page read, where it holds one. */
export async function renameTag(client: EditorClient, id: string, name: string, version?: number): Promise<UserTag> {
  const tag = await refreshedOnChange(
    fromVersion('tag', id, version, async (sent) => (await change<UserTag>(client, 'PATCH', `/api/v1/me/tags/${segment(id)}`, { name }, sent))!, (made) => made.version?.number),
    () => tagsChanged(client),
  );
  tagsChanged(client);
  return tag;
}

/** Deletes a tag, and with it its assignments and its id in every note and project. */
export async function deleteTag(client: EditorClient, id: string, version?: number): Promise<void> {
  await refreshedOnChange(change(client, 'DELETE', `/api/v1/me/tags/${segment(id)}`, undefined, versionToSend('tag', id, version)), () =>
    tagsChanged(client),
  );
  tagsChanged(client);
}

/** Merges a tag into another, which takes its documents, notes, projects and saved searches; answers the other. */
export async function mergeTag(client: EditorClient, id: string, into: string, version?: number): Promise<UserTag> {
  const tag = (await refreshedOnChange(
    change<UserTag>(client, 'POST', `/api/v1/me/tags/${segment(id)}/merge`, { into }, versionToSend('tag', id, version)),
    () => tagsChanged(client),
  ))!;
  tagsChanged(client);
  // Each saved search that filtered by it filters by the other now, at its next version (S42a).
  void client.invalidateQueries({ queryKey: ['savedSearches'] });
  return tag;
}

/** The tag picker's Done: the document carries exactly these tags, from `version`, the set's version the picker read. */
export async function setDocumentTags(client: EditorClient, volumeId: string, documentId: string, tagIds: string[], version?: number) {
  const query = documentTagsQuery(volumeId, documentId).queryKey;
  const key = `${volumeId}/${documentId}`;
  const tags = await refreshedOnChange(
    fromVersion('documentTags', key, version, async (sent) => (await change<DocumentTags>(client, 'PUT', documentTagsPath(volumeId, documentId), { tagIds }, sent))!, (made) => made.version?.number),
    () => client.invalidateQueries({ queryKey: query }),
  );
  client.setQueryData(query, tags);
  searchesChanged(client);
  return tags;
}

/** The Research rail's ×: one tag off the document. */
export async function removeDocumentTag(client: EditorClient, volumeId: string, documentId: string, tagId: string, version?: number) {
  const query = documentTagsQuery(volumeId, documentId).queryKey;
  const path = `${documentTagsPath(volumeId, documentId)}/${segment(tagId)}`;
  const tags = await refreshedOnChange(
    fromVersion('documentTags', `${volumeId}/${documentId}`, version, async (sent) => (await change<DocumentTags>(client, 'DELETE', path, undefined, sent))!, (made) => made.version?.number),
    () => client.invalidateQueries({ queryKey: query }),
  );
  client.setQueryData(query, tags);
  searchesChanged(client);
  return tags;
}

function documentHighlightsPath(volumeId: string, documentId: string): string {
  return `/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/highlights`;
}

/** A document's highlights, in the order the reader draws them, each stale or not by the kit's rule. */
export function documentHighlightsQuery(volumeId: string, documentId: string) {
  return queryOptions({
    queryKey: ['documentHighlights', volumeId, documentId],
    queryFn: ({ signal }) => getJSON<DocumentHighlights>(documentHighlightsPath(volumeId, documentId), undefined, signal),
    staleTime: 60_000,
    retry: false,
  });
}

/** After a change to one of a document's highlights, its list is read again: the server says what is stale. */
function highlightsChanged(client: QueryClient, volumeId: string, documentId: string) {
  // A highlight is a document annotated, which Project Home's coverage counts (S17f).
  void client.invalidateQueries({ queryKey: ['projectHome'] });
  return client.invalidateQueries({ queryKey: documentHighlightsQuery(volumeId, documentId).queryKey });
}

/**
 * A colour chosen over a selection: a highlight over its offsets in the page whose rendering version
 * the request names. The server takes its text and version from the page's model, as the app's
 * reader does.
 */
export async function createHighlight(
  client: EditorClient,
  volumeId: string,
  documentId: string,
  highlight: { startOffset: number; endOffset: number; colorTag: HighlightColor; renderingVersion: string },
): Promise<Highlight> {
  const made = (await change<Highlight>(client, 'POST', documentHighlightsPath(volumeId, documentId), highlight))!;
  await highlightsChanged(client, volumeId, documentId);
  return made;
}

/** Whether the server has no such highlight: removed elsewhere, in another tab or browser. */
const gone = (error: unknown) => error instanceof ApiError && error.code === 'HIGHLIGHT_NOT_FOUND';

/** Another colour for a highlight, keeping its text, offsets and rendering version, from the record's version the page read. */
export async function recolorHighlight(client: EditorClient, highlight: Highlight, colorTag: HighlightColor): Promise<Highlight> {
  try {
    const path = `/api/v1/me/highlights/${segment(highlight.id)}`;
    const recoloured = await fromVersion(
      'highlight',
      highlight.id,
      highlight.version?.number,
      async (sent) => (await change<Highlight>(client, 'PATCH', path, { colorTag }, sent))!,
      (made) => made.version?.number,
    );
    await highlightsChanged(client, highlight.volumeId, highlight.documentId);
    return recoloured;
  } catch (error) {
    // One removed elsewhere leaves the list, one changed elsewhere is shown as it stands, and the refusal is said.
    if (gone(error) || recordChanged(error)) await highlightsChanged(client, highlight.volumeId, highlight.documentId);
    throw error;
  }
}

/** Removes a highlight, as the app's Remove Highlight does; one already removed elsewhere is removed. */
export async function deleteHighlight(client: EditorClient, highlight: Highlight): Promise<void> {
  try {
    const sent = versionToSend('highlight', highlight.id, highlight.version?.number);
    await change(client, 'DELETE', `/api/v1/me/highlights/${segment(highlight.id)}`, undefined, sent);
  } catch (error) {
    if (recordChanged(error)) await highlightsChanged(client, highlight.volumeId, highlight.documentId);
    if (!gone(error)) throw error;
  }
  await highlightsChanged(client, highlight.volumeId, highlight.documentId);
}

function documentNotesPath(volumeId: string, documentId: string): string {
  return `/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/notes`;
}

/** Every note of the user's, the last changed first: All Notes' rows, and the count Settings ▸ Data exports. */
export const notesQuery = queryOptions({
  queryKey: ['notes'],
  queryFn: ({ signal }) => getJSON<NoteList>('/api/v1/me/notes', undefined, signal),
  staleTime: 60_000,
  retry: false,
});

/** A document's notes, the last changed first, as the app's rail lists them. */
export function documentNotesQuery(volumeId: string, documentId: string) {
  return queryOptions({
    queryKey: ['documentNotes', volumeId, documentId],
    queryFn: ({ signal }) => getJSON<DocumentNotes>(documentNotesPath(volumeId, documentId), undefined, signal),
    staleTime: 60_000,
    retry: false,
  });
}

/** One note with its formatting, read afresh each time the editor opens it. */
export function noteQuery(id: string) {
  return queryOptions({
    queryKey: ['note', id],
    queryFn: ({ signal }) => getJSON<Note>(`/api/v1/me/notes/${segment(id)}`, undefined, signal),
    staleTime: 0,
    retry: false,
  });
}

/** The ZIP of every note as the app's Markdown files, a path at the server's root. */
export const notesExportPath = '/api/v1/me/notes/export';

/** What a new note is made with; `linkedHighlightId` is the highlight it is the note of, the app's link. */
export interface NewNote {
  bodyText: string;
  runs: NoteRun[] | null;
  userTagIds: string[];
  projectIds: string[];
  selectedSummaryIds: string[];
  linkedHighlightId?: string;
}

/**
 * What a save sends: the lists always, and the body only when it was edited, its runs null for a
 * plain edit; with neither, the stored text and formatting are kept as they are.
 */
export interface NoteChanges {
  bodyText?: string;
  runs?: NoteRun[] | null;
  userTagIds: string[];
  projectIds: string[];
  selectedSummaryIds: string[];
}

/** Whether the server has no such note: deleted elsewhere, in another tab or browser. */
export const noteGone = (error: unknown) => error instanceof ApiError && error.code === 'NOTE_NOT_FOUND';

/**
 * After a change to one of a document's notes, its list and the user's are read again, both before
 * the change is done, so a screen that moves focus after it finds the rows as they now are.
 */
async function notesChanged(client: QueryClient, volumeId: string, documentId: string) {
  searchesChanged(client);
  // Project Home counts and lists the notes filed under it, and a project's tally counts them (S17f):
  // the tally is read again where it is next shown, not at each save of a note's words.
  void client.invalidateQueries({ queryKey: ['projectHome'] });
  void client.invalidateQueries({ queryKey: ['projects'], refetchType: 'none' });
  await Promise.all([
    client.invalidateQueries({ queryKey: notesQuery.queryKey }),
    client.invalidateQueries({ queryKey: documentNotesQuery(volumeId, documentId).queryKey }),
  ]);
}

/** A new note on a document; a highlight it names takes it as its note, as the app's link does. */
export async function createNote(client: EditorClient, volumeId: string, documentId: string, note: NewNote): Promise<Note> {
  const made = (await change<Note>(client, 'POST', documentNotesPath(volumeId, documentId), note))!;
  client.setQueryData(noteQuery(made.id).queryKey, made);
  if (note.linkedHighlightId) void client.invalidateQueries({ queryKey: documentHighlightsQuery(volumeId, documentId).queryKey });
  await notesChanged(client, volumeId, documentId);
  return made;
}

/**
 * A note saved again, from `version`, the note's version the editor opened, where it holds one (S38d). One deleted
 * elsewhere leaves the lists; one changed elsewhere since is read again, so the editor can show what it now says; and
 * the refusal is said.
 */
export async function updateNote(
  client: EditorClient,
  note: Pick<NoteSummary, 'id' | 'volumeId' | 'documentId'>,
  changes: NoteChanges,
  version?: number,
): Promise<Note> {
  try {
    const path = `/api/v1/me/notes/${segment(note.id)}`;
    const saved = await fromVersion('note', note.id, version, async (sent) => (await change<Note>(client, 'PUT', path, changes, sent))!, (made) => made.version?.number);
    client.setQueryData(noteQuery(saved.id).queryKey, saved);
    await notesChanged(client, note.volumeId, note.documentId);
    return saved;
  } catch (error) {
    if (noteGone(error)) {
      client.removeQueries({ queryKey: noteQuery(note.id).queryKey });
      await notesChanged(client, note.volumeId, note.documentId);
    }
    if (recordChanged(error)) {
      await client.invalidateQueries({ queryKey: noteQuery(note.id).queryKey });
      await notesChanged(client, note.volumeId, note.documentId);
    }
    throw error;
  }
}

/** Deletes a note, as the app's editor and All Notes do, from `version`; one already deleted elsewhere is deleted. */
export async function deleteNote(client: EditorClient, note: Pick<NoteSummary, 'id' | 'volumeId' | 'documentId'>, version?: number): Promise<void> {
  try {
    await change(client, 'DELETE', `/api/v1/me/notes/${segment(note.id)}`, undefined, versionToSend('note', note.id, version));
  } catch (error) {
    if (recordChanged(error)) {
      await client.invalidateQueries({ queryKey: noteQuery(note.id).queryKey });
      await notesChanged(client, note.volumeId, note.documentId);
    }
    if (!noteGone(error)) throw error;
  }
  client.removeQueries({ queryKey: noteQuery(note.id).queryKey });
  await notesChanged(client, note.volumeId, note.documentId);
}

function documentSummariesPath(volumeId: string, documentId: string): string {
  return `/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/summaries`;
}

/** A document's summaries, drafts left out, the newest first by the app's order. */
export function documentSummariesQuery(volumeId: string, documentId: string) {
  return queryOptions({
    queryKey: ['documentSummaries', volumeId, documentId],
    queryFn: ({ signal }) => getJSON<DocumentSummaries>(documentSummariesPath(volumeId, documentId), undefined, signal),
    staleTime: 60_000,
    retry: false,
  });
}

/** Whether the server has no such summary: deleted elsewhere. */
const summaryGone = (error: unknown) => error instanceof ApiError && error.code === 'SUMMARY_NOT_FOUND';

/**
 * After a change to the user's summaries, the lines that read them are read again: Related Documents' rows
 * (FRUS-Explorer#1907), Chronology's rows (#1927) and Project Home's Suggested Next leads (#1902), each of which
 * shows a document's summary where its reader wrote one.
 */
export function summaryLinesChanged(client: QueryClient) {
  for (const key of ['related', 'chronology', 'projectHome']) void client.invalidateQueries({ queryKey: [key] });
}

function summariesChanged(client: QueryClient, volumeId: string, documentId: string) {
  searchesChanged(client);
  summaryLinesChanged(client);
  return client.invalidateQueries({ queryKey: documentSummariesQuery(volumeId, documentId).queryKey });
}

/** A summary the researcher writes of a document, the web's own: the app writes none by hand. */
export async function createSummary(client: EditorClient, volumeId: string, documentId: string, responseText: string): Promise<Summary> {
  const made = (await change<Summary>(client, 'POST', documentSummariesPath(volumeId, documentId), { responseText }))!;
  await summariesChanged(client, volumeId, documentId);
  return made;
}

/** The researcher's own summary, its whole text replaced, from the summary's version the page read (S38d). */
export async function updateSummary(client: EditorClient, summary: Summary, responseText: string): Promise<Summary> {
  try {
    const path = `/api/v1/me/summaries/${segment(summary.id)}`;
    const saved = await fromVersion(
      'summary',
      summary.id,
      summary.version?.number,
      async (sent) => (await change<Summary>(client, 'PUT', path, { responseText }, sent))!,
      (made) => made.version?.number,
    );
    await summariesChanged(client, summary.volumeId, summary.documentId);
    return saved;
  } catch (error) {
    if (summaryGone(error) || recordChanged(error)) await summariesChanged(client, summary.volumeId, summary.documentId);
    throw error;
  }
}

/** Deletes the researcher's own summary; one already deleted elsewhere is deleted. */
export async function deleteSummary(client: EditorClient, summary: Summary): Promise<void> {
  try {
    const sent = versionToSend('summary', summary.id, summary.version?.number);
    await change(client, 'DELETE', `/api/v1/me/summaries/${segment(summary.id)}`, undefined, sent);
  } catch (error) {
    if (recordChanged(error)) await summariesChanged(client, summary.volumeId, summary.documentId);
    if (!summaryGone(error)) throw error;
  }
  await summariesChanged(client, summary.volumeId, summary.documentId);
}

/** What an export of the user's carries of each type, for Settings ▸ Data's Contents (S16d). */
export const exportContentsQuery = queryOptions({
  queryKey: ['exportContents'],
  queryFn: ({ signal }) => getJSON<ExportContents>('/api/v1/me/export/contents', undefined, signal),
  staleTime: 0,
  retry: false,
});

/**
 * Export as JSON's address: every summary with the app's switch on, and from S17f the project the
 * user works in, which its header names, as the Mac's names its active project.
 */
export function exportPath(includeGeneratedSummaries: boolean, projectId?: string): string {
  const query = new URLSearchParams();
  if (includeGeneratedSummaries) query.set('includeGeneratedSummaries', 'true');
  if (projectId) query.set('projectId', projectId);
  const fields = query.toString();
  return '/api/v1/me/export' + (fields ? `?${fields}` : '');
}

/**
 * Export as JSON: the user's research as the Mac's export, the kit's envelope with the web's one key
 * more, under the name the server gives it, the app's export sheet's.
 */
export function fetchExport(includeGeneratedSummaries: boolean, projectId?: string): Promise<{ blob: Blob; name: string }> {
  return getFile(exportPath(includeGeneratedSummaries, projectId), 'frus-research-export.json');
}

/** The user's projects, by name, for the note editor's Projects and All Notes' filter, and since S17f the one they work in. */
export const projectsQuery = queryOptions({
  queryKey: ['projects'],
  queryFn: ({ signal }) => getJSON<ProjectList>('/api/v1/me/projects', undefined, signal),
  staleTime: 60_000,
  retry: false,
});

/**
 * Sends a Mac JSON export to be imported, as it is, with the user's token, and once more with a new
 * one if the server no longer knows it. Answers the import's status: queued, or already running.
 */
export function startImport(client: ManagerClient, file: Blob): Promise<ImportStatus> {
  return counted(() => withToken(client, (token) => sendFile<ImportStatus>('/api/v1/me/import', token, file, 'application/json')));
}

/** How often an import still under way is asked after, in milliseconds. */
export const importPollInterval = 500;

/** An import's status, asked after until its job has finished, or until the server cannot say. */
export function importStatusQuery(id: string) {
  return queryOptions({
    queryKey: ['import', id],
    queryFn: ({ signal }) => getJSON<ImportStatus>(`/api/v1/me/import/${segment(id)}`, undefined, signal),
    meta: { followsJob: true },
    staleTime: 0,
    retry: false,
    refetchInterval: (query) => {
      if (query.state.status === 'error') return false;
      const state = query.state.data?.state;
      return state === 'succeeded' || state === 'failed' ? false : importPollInterval;
    },
  });
}

/** After an import, or a copy kept (S39b), every list of the user's may hold what it brought, the saved searches, corpora and scopes among them (S17e). */
export function researchImported(client: QueryClient) {
  for (const key of ['tags', 'documentTags', 'notes', 'documentNotes', 'note', 'documentSummaries', 'documentHighlights', 'projects', 'exportContents']) {
    void client.invalidateQueries({ queryKey: [key] });
  }
  for (const key of ['savedSearches', 'workingCorpora', 'workingCorpus', 'volumeScopes', 'volumeScope']) void client.invalidateQueries({ queryKey: [key] });
  // And the project worked in, Project Home, the trail and the synced preferences (S17f).
  for (const key of ['projectHome', 'history', 'sessionLog', 'preferences']) void client.invalidateQueries({ queryKey: [key] });
  // And the collections (S18d).
  for (const key of ['collections', 'collection', 'collectionInspector', 'documentCollections']) {
    void client.invalidateQueries({ queryKey: [key] });
  }
  searchesChanged(client);
  // And the visits to archives, which an export has held since its version 8, and a copy kept may be one of (S39b).
  for (const key of ['visits', 'visit', 'projectVisit']) void client.invalidateQueries({ queryKey: [key] });
  // A copy is kept over whichever page the reader is on, so what that page may draw is read again too: Research, what a smart
  // collection finds, the passages a collection prints, a document's line on what an update changed, and the map's sets.
  for (const key of ['researchPage', 'researchDocuments', 'collectionResults', 'collectionPassages', 'documentChange']) {
    void client.invalidateQueries({ queryKey: [key] });
  }
  void client.invalidateQueries({ queryKey: ['semanticMap', 'sets'] });
  // And the lines that read the summaries it brought or erased.
  summaryLinesChanged(client);
}
