// The version a page's change names (S38d, SPEC's Teams): the version of the record the page showed when the change was
// made, which the server holds the change to, refusing one made from before another window's or another member's
// change. A page's own changes do not make what it shows stale: a change made before the page's earlier changes were
// answered was made from the version they moved the record from, and is sent naming the version they moved it to.
// A version another window or another member made is never noted here, so a change made from before theirs is refused.
import type { QueryClient, QueryKey } from '@tanstack/react-query';
import { ifStillTheirs } from './changes';

/** The versions each record's own changes moved it from and to, as their answers gave them, by kind and id. */
const ownVersions = new Map<string, Map<number, number>>();

const keyOf = (kind: string, id: string) => `${kind}/${id.toUpperCase()}`;

/** `read`, carried over the versions the page's own answered changes made, which a change made from it names. */
export function versionToSend(kind: string, id: string, read: number | undefined): number | undefined {
  if (read === undefined) return undefined;
  const moves = ownVersions.get(keyOf(kind, id));
  let version = read;
  for (let next = moves?.get(version); next !== undefined && next > version; next = moves?.get(version)) version = next;
  return version;
}

/** Notes that a change sent from `sent` was answered at `answered`: the page's own move of the record. */
export function noteOwnVersion(kind: string, id: string, sent: number | undefined, answered: number | undefined) {
  if (sent === undefined || answered === undefined || answered <= sent) return;
  const key = keyOf(kind, id);
  const moves = ownVersions.get(key) ?? new Map<number, number>();
  moves.set(sent, answered);
  ownVersions.set(key, moves);
}

/**
 * A refusal's record as it now stands, at `current`: a move of the page's own to past it cannot be the record's, whose
 * versions began again (as an erasure and an import begin them), and is forgotten, so that the version the refusal
 * named is sent as it is.
 */
export function noteRecordAt(kind: string, id: string, current: number) {
  const moves = ownVersions.get(keyOf(kind, id));
  if (!moves) return;
  for (const [sent, answered] of moves) if (answered > current) moves.delete(sent);
}

/**
 * A change of the record from `read`, sent naming the version that carries it to, its answer's version noted as the
 * page's own; `version` reads the answer's.
 */
export async function fromVersion<T>(
  kind: string,
  id: string,
  read: number | undefined,
  send: (version: number | undefined) => Promise<T>,
  version: (answer: T) => number | undefined,
): Promise<T> {
  const sent = versionToSend(kind, id, read);
  const answer = await send(sent);
  noteOwnVersion(kind, id, sent, version(answer));
  return answer;
}

/** The version each change that failed had named, by what it failed with. */
const namedBy = new WeakMap<Error, number>();

/** Notes that a change naming `version` failed with `error`, which may tell nothing of whether it was made. */
export function noteNamed(error: unknown, version: number | undefined) {
  if (version !== undefined && error instanceof Error) namedBy.set(error, version);
}

/** The version that the change which failed with `error` had named: one made from it moved the record past it. */
export function versionNamed(error: unknown): number | undefined {
  return error instanceof Error ? namedBy.get(error) : undefined;
}

/**
 * Puts a record where the page reads it, as a change's answer gives it: a reading still under way may have begun before the
 * change, and would put it back as it was. That reading may as well have been of a change made since, so it is asked for again.
 */
export function putAnswer<Data>(client: QueryClient, queryKey: QueryKey, answer: Data) {
  const only = { queryKey, exact: true };
  const wasRead = client.isFetching(only) > 0;
  // In this order the cache keeps what is put there as the reading is called off.
  client.setQueryData(queryKey, answer);
  const off = client.cancelQueries(only);
  if (wasRead) void off.then(() => client.invalidateQueries(only));
}

/** Each record's changes in turn: one is sent once the one before it is answered, so that it names what that one made. */
const queues = new Map<string, Promise<unknown>>();

export function inTurnOf<T>(kind: string, id: string, send: () => Promise<T>): Promise<T> {
  const key = keyOf(kind, id);
  const before = queues.get(key) ?? Promise.resolve();
  const sends = ifStillTheirs(send);
  const next = before.then(sends, sends);
  const settled = next.then(
    () => undefined,
    () => undefined,
  );
  queues.set(key, settled);
  void settled.then(() => {
    if (queues.get(key) === settled) queues.delete(key);
  });
  return next;
}
