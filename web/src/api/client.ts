// Requests to the server's API, all same-origin under the app's base path, and its errors, which are
// RFC 9457 problem details. A change sends JSON with the token the server gave (api/userData.ts), and
// since S38d the version of the record it was made from, which the server holds it to.
import { request } from './base';
import { counted, outliving } from './changes';
import { noteNoOne, noteSomeoneElse } from './reader';
import { noteRecordAt } from './recordVersions';
import type { ChangedRecord, Problem } from './types';

type TeamRole = NonNullable<Problem['teamRole']>;

/**
 * The header a change names the version of its record in (S38d): the number of the version the page read. A change
 * made from an older version than the record's is refused, a 409 `RECORD_CHANGED` that names who changed it and when.
 */
export const recordVersionHeader = 'X-FRUS-Record-Version';

/**
 * How a change refused because its record changed is said (S38d), which `shell/recordChanged.ts` gives: who changed it,
 * the reader in another window or another member by name, and when, in the reader's own time. Without it, the server's
 * own sentence, which gives the time in UTC.
 */
let changedRecordLine: ((record: ChangedRecord) => string) | null = null;

export function sayChangedRecordsWith(line: (record: ChangedRecord) => string) {
  changedRecordLine = line;
}

/**
 * How a request into a team the person is no longer in is said to have been refused (S39a), which `shell/space.ts` gives, by
 * the team's name; and what is told of each such refusal, a read's or a change's, wherever it came.
 */
let teamGoneLine: (() => string) | null = null;
const toldOfTeamGone = new Set<() => void>();

export function sayTeamGoneWith(line: () => string) {
  teamGoneLine = line;
}

/** Calls `told` of each refusal of a team that is gone, until what this gives is called. */
export function onTeamGone(told: () => void): () => void {
  toldOfTeamGone.add(told);
  return () => void toldOfTeamGone.delete(told);
}

/**
 * How a request refused because someone else has signed in at this browser since the page was opened is said (`api/reader.ts`),
 * which `shell/ReaderChanged.tsx` gives: a read's as a change's.
 */
let readerChangedLine: string | null = null;

export function sayReaderChangedWith(line: string) {
  readerChangedLine = line;
}

/**
 * And how a request that needs more than the person's role in the team is said to have been refused (S39c), by the team's name;
 * and what is told of each. A page offers its reader nothing their role doesn't let them do (api/roles.ts), so such a refusal
 * says that the role has changed since the page read it.
 */
let roleNeededLine: ((role: TeamRole) => string) | null = null;
const toldOfRoleNeeded = new Set<() => void>();

export function sayRolesNeededWith(line: (role: TeamRole) => string) {
  roleNeededLine = line;
}

/** Calls `told` of each refusal for the person's role in the team, until what this gives is called. */
export function onRoleNeeded(told: () => void): () => void {
  toldOfRoleNeeded.add(told);
  return () => void toldOfRoleNeeded.delete(told);
}

/** A response the server answered with an error; `code` names it, as the server's problems do. */
export class ApiError extends Error {
  readonly status: number;
  readonly problem: Problem | null;

  constructor(status: number, problem: Problem | null) {
    const changed = problem?.code === 'RECORD_CHANGED' ? problem.record : undefined;
    const gone = problem?.code === 'SPACE_NOT_FOUND';
    const another = problem?.code === 'READER_CHANGED';
    const role = problem?.code === 'ROLE_REQUIRED' ? problem.teamRole : undefined;
    super(
      (changed && changedRecordLine?.(changed)) ||
        (gone && teamGoneLine?.()) ||
        (another && readerChangedLine) ||
        (role && roleNeededLine?.(role)) ||
        (problem?.detail ?? `The server answered ${status}.`),
    );
    this.name = 'ApiError';
    this.status = status;
    this.problem = problem;
  }

  get code(): string | undefined {
    return this.problem?.code;
  }

  /** For a change refused because its record changed after the page read it (S38d): the record as it now stands. */
  get changedRecord(): ChangedRecord | null {
    return this.problem?.code === 'RECORD_CHANGED' ? (this.problem.record ?? null) : null;
  }

  static async from(response: Response): Promise<ApiError> {
    const isProblem = response.headers.get('content-type')?.startsWith('application/problem+json') ?? false;
    let problem: Problem | null = null;
    if (isProblem) {
      try {
        problem = (await response.json()) as Problem;
      } catch {
        problem = null;
      }
    }
    // Someone else is signed in now, which the page says over what is on it (`shell/ReaderChanged.tsx`).
    if (problem?.code === 'READER_CHANGED') noteSomeoneElse();
    if (problem?.code === 'NOT_SIGNED_IN') noteNoOne();
    // A change refused because its record changed (S38d): what the page noted of its own moves of it is held to the
    // record as it now stands.
    if (problem?.code === 'RECORD_CHANGED' && problem.record) {
      noteRecordAt(problem.record.kind, problem.record.id, problem.record.version.number);
    }
    if (problem?.code === 'SPACE_NOT_FOUND') for (const tell of [...toldOfTeamGone]) tell();
    if (problem?.code === 'ROLE_REQUIRED' && problem.teamRole) for (const tell of [...toldOfRoleNeeded]) tell();
    return new ApiError(response.status, problem);
  }
}

/** What a failed request says: the server's problem detail, or the error's own message. */
export function errorMessage(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

/** Whether the server refused a request for what the reader is in the team by now, in no role that may ask it or in it no more (S39c). */
export function mayNoLonger(error: unknown): boolean {
  return error instanceof ApiError && (error.code === 'ROLE_REQUIRED' || error.code === 'SPACE_NOT_FOUND');
}

/**
 * What a failed request says on a screen that has words of its own for any failure, the app's `words`: a refusal for what the reader
 * is in the team says that in their place (S39c), and so do one for who is signed in by now and one of the screen's own, `code`.
 */
export function failureMessage(error: unknown, words: string, code: string): string {
  return mayNoLonger(error) || (error instanceof ApiError && [code, 'READER_CHANGED'].includes(error.code ?? '')) ? errorMessage(error) : words;
}

/**
 * The JSON at `path`, a path at the server's root, under the base path, with `params` as its query
 * string; throws an `ApiError` for an error status.
 */
export async function getJSON<T>(path: string, params?: URLSearchParams, signal?: AbortSignal): Promise<T> {
  const query = params?.toString();
  const response = await request(query ? `${path}?${query}` : path, { signal, headers: { Accept: 'application/json' } });
  if (!response.ok) throw await ApiError.from(response);
  return (await response.json()) as T;
}

/**
 * The file at `path`, a path at the server's root, under the base path, with the name the server
 * gives it in its `Content-Disposition`, or `name`: an export (PLAN's S16d). Throws an `ApiError` for
 * an error status, so that a page can say why there is no file.
 */
export function getFile(path: string, name: string): Promise<{ blob: Blob; name: string }> {
  return counted(async () => {
    const response = await request(path, { headers: { Accept: 'application/json' } });
    if (!response.ok) throw await ApiError.from(response);
    return { blob: await response.blob(), name: fileName(response, name) };
  });
}

/**
 * The name a download's `Content-Disposition` gives: its UTF-8 `filename*` whole where it has one, as
 * a collection's export names a file in any script (S18e), else its `filename`, else `name`.
 */
export function fileName(response: Response, name: string): string {
  const header = response.headers.get('content-disposition') ?? '';
  const encoded = /filename\*=UTF-8''([^;]+)/i.exec(header)?.[1];
  if (encoded) {
    try {
      return decodeURIComponent(encoded);
    } catch {
      // A name that does not decode falls back to the plain one.
    }
  }
  return /filename="([^"]+)"/.exec(header)?.[1] ?? name;
}

/**
 * A request that changes state and answers a file, as a collection's export does, which the history
 * records (S18e): `body` as JSON, `token` in `X-CSRF-Token`. Throws an `ApiError` for an error status.
 */
export async function sendForFile(path: string, token: string, body: unknown, name: string): Promise<{ blob: Blob; name: string }> {
  const headers = { Accept: 'application/json', 'X-CSRF-Token': token, 'Content-Type': 'application/json' };
  const response = await request(path, { method: 'POST', headers, body: JSON.stringify(body) });
  if (!response.ok) throw await ApiError.from(response);
  return { blob: await response.blob(), name: fileName(response, name) };
}

/**
 * The JSON a POST of `fields` as a form body to `path` answers, for a request that changes nothing
 * but carries more than an address should, such as Batch's block of notes; throws an `ApiError`
 * for an error status.
 */
export async function postForm<T>(path: string, fields: URLSearchParams, signal?: AbortSignal): Promise<T> {
  const response = await request(path, { method: 'POST', signal, headers: { Accept: 'application/json' }, body: fields });
  if (!response.ok) throw await ApiError.from(response);
  return (await response.json()) as T;
}

/**
 * A file sent as a change's body, as it is, under `contentType`, with `token` in `X-CSRF-Token`:
 * an import's export (PLAN's S16c). Gives the answer's JSON; throws an `ApiError` for an error status.
 */
export async function sendFile<T>(path: string, token: string, file: Blob, contentType: string): Promise<T> {
  const headers = { Accept: 'application/json', 'X-CSRF-Token': token, 'Content-Type': contentType };
  const response = await request(path, { method: 'POST', headers, body: file });
  if (!response.ok) throw await ApiError.from(response);
  return (await response.json()) as T;
}

/**
 * A request that changes state, to `path` at the server's root under the base path: `body` as JSON,
 * and `token` in `X-CSRF-Token`, as the server asks of every change, with `version`, the version of
 * the record the change was made from, where the page holds one (S38d). Gives the answer's JSON, or
 * null for one with no body; throws an `ApiError` for an error status.
 */
export async function sendJSON<T>(
  method: 'POST' | 'PUT' | 'PATCH' | 'DELETE',
  path: string,
  token: string,
  body?: unknown,
  version?: number,
): Promise<T | null> {
  const headers: Record<string, string> = { Accept: 'application/json', 'X-CSRF-Token': token };
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (version !== undefined) headers[recordVersionHeader] = String(version);
  const response = await request(path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body), ...outliving() });
  if (!response.ok) throw await ApiError.from(response);
  return response.status === 204 ? null : ((await response.json()) as T);
}
