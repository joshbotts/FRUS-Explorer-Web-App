// Copies of a record, and the inbox (PLAN's S39b; SPEC, Teams). *Copy to…* puts a record of the space the page stands in into
// another of the reader's spaces, and *Send a Copy to…* puts one in the inbox of a teammate, who keeps it, as a record of their
// own, or dismisses it. The two are separate from then on. A team's viewer may do both, since a copy takes only what they read:
// the server asks for their role in the space it goes to. The inbox and the teammates are the reader's own, wherever they work,
// so both are asked for at /api/v1/me; how many wait comes with the list of their teams (spaces.ts).
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { pageSpace } from './base';
import { ApiError, getJSON } from './client';
import { retryServerFaults } from './endpoints';
import { spacesQuery } from './spaces';
import type { RecordPerson } from './types';
import { askAgainFor } from '../shell/standing';
import { change, researchImported } from './userData';

/** The kinds of record that can be copied, by the server's names (`RecordPack.kinds`). */
export type CopyKind =
  | 'note'
  | 'highlight'
  | 'tag'
  | 'collection'
  | 'collectionTemplate'
  | 'project'
  | 'savedSearch'
  | 'workingCorpus'
  | 'volumeScope'
  | 'visitPlan'
  | 'summary';

/** The records of one kind that go with a copy, and how many of them its space had already, which it uses as they are. */
export interface CopyCount {
  what: 'document' | 'note' | 'highlight' | 'summary' | 'savedSearch' | 'prompt';
  count: number;
  found: number;
}

/** A copy made, in another space or out of the inbox, and what became of all that its original held or named. */
export interface CopyOutcome {
  kind: CopyKind;
  /** The new record's; or for a tag that joined one of its name, that tag's. */
  id: string;
  name?: string;
  volumeId?: string;
  documentId?: string;
  joined: boolean;
  with: CopyCount[];
  tagsFound: string[];
  tagsMade: string[];
  projectsLeft: string[];
  notesLeft: number;
}

/** What the inbox shows of a copy that waits. */
export interface CopySummary {
  kind: CopyKind;
  name?: string;
  /** How a note, a highlight or a summary begins, with an ellipsis where it goes on. */
  opening?: string;
  volumeId?: string;
  documentId?: string;
  documents?: number;
  volumes?: number;
  with: CopyCount[];
  tags: string[];
}

/** A copy sent, and how many of the notes that go with its original stayed. */
export interface CopySent {
  record: CopySummary;
  notesLeft: number;
}

/** Something that waits in the inbox: so far a copy that a teammate sent. */
export interface InboxItem {
  id: string;
  kind: string;
  /** Absent for someone whom the server no longer knows. */
  from?: RecordPerson;
  /** The team it was taken from, where the reader is in it. */
  team?: string;
  sentAt?: string;
  /** Absent for one that the server can't read, which can only be dismissed. */
  copy?: CopySummary;
  documentTitle?: string;
  volumeTitle?: string;
}

/**
 * Everyone in a team with the reader, by name: asked for as the reader comes to send a copy, and never kept, since either of them
 * may have been removed from the team by the next time.
 */
export const teammatesQuery = queryOptions({
  queryKey: ['teammates'],
  queryFn: ({ signal }) => getJSON<{ people: RecordPerson[] }>('/api/v1/me/teammates', undefined, signal),
  staleTime: 0,
  gcTime: 0,
  retry: retryServerFaults,
  meta: { ofTeams: true },
});

/**
 * What waits for the reader, the newest first: read as the inbox is opened, and again and again while it is open, as the list of
 * their teams is (standing.ts); and never kept, since what was taken from a team goes from it as they are removed from the team. A
 * page that the browser kept whole reads it again before it's drawn.
 */
export const inboxQuery = queryOptions({
  queryKey: ['inbox'],
  queryFn: async ({ client, signal }) => {
    const inbox = await getJSON<{ items: InboxItem[] }>('/api/v1/me/inbox', undefined, signal);
    // How many wait, which the header says, may have been read before the last of them came. The teams it came with are as old as they were.
    const updatedAt = client.getQueryState(spacesQuery.queryKey)?.dataUpdatedAt;
    client.setQueryData(spacesQuery.queryKey, (read) => read && { ...read, inbox: inbox.items.length }, { updatedAt });
    return inbox;
  },
  staleTime: 0,
  gcTime: 0,
  retry: retryServerFaults,
  meta: { ofTeams: true },
});

/** The record in another space: `space`, a team's id, or null for the reader's own; a collection's with its notes if they're asked for. */
export async function copyRecord(client: QueryClient, kind: CopyKind, id: string, space: string | null, notes?: boolean): Promise<CopyOutcome> {
  const copy = (await change<CopyOutcome>(client, 'POST', '/api/v1/me/copies', { kind, id, space: space ?? 'me', notes }))!;
  // A page of one's own shows the teams' notes on a document beside one's own (S40a), and a note may have gone to one of them.
  void client.invalidateQueries({ queryKey: ['teamNotes'] });
  return copy;
}

/** The same in the inbox of `person`. */
export async function sendCopy(client: QueryClient, kind: CopyKind, id: string, person: string, notes?: boolean): Promise<CopySent> {
  return (await change<CopySent>(client, 'POST', '/api/v1/me/sent-copies', { kind, id, person, notes }))!;
}

/**
 * What `ask` gives of an item of the inbox, which is in it no longer: answered here, or before, in another window, or gone with the
 * space it was taken from, as the server then says.
 */
async function answered<Answer>(client: QueryClient, id: string, ask: () => Promise<Answer>): Promise<Answer> {
  const gone = () => {
    // A reading begun before this may have it still: it is let go, and both are read again below.
    for (const { queryKey } of [inboxQuery, spacesQuery]) if (client.getQueryData(queryKey) !== undefined) void client.cancelQueries({ queryKey });
    client.setQueryData(inboxQuery.queryKey, (inbox) => inbox && { items: inbox.items.filter((item) => item.id !== id) });
    client.setQueryData(spacesQuery.queryKey, (read) => read && { ...read, inbox: Math.max(0, read.inbox - 1) });
    void askAgainFor(client, inboxQuery.queryKey, spacesQuery.queryKey);
  };
  try {
    const answer = await ask();
    gone();
    return answer;
  } catch (error) {
    if (error instanceof ApiError && error.code === 'INBOX_ITEM_NOT_FOUND') gone();
    throw error;
  }
}

/** Makes a copy that waits a record of the reader's own, in their own space, which any list there may then show. */
export async function keepCopy(client: QueryClient, id: string): Promise<CopyOutcome> {
  const copy = await answered(client, id, () => change<CopyOutcome>(client, 'POST', `/api/v1/me/inbox/${encodeURIComponent(id)}/keep`));
  if (pageSpace === null) researchImported(client);
  return copy!;
}

/** Takes something out of the inbox, kept nowhere. */
export async function dismissFromInbox(client: QueryClient, id: string): Promise<void> {
  await answered(client, id, () => change(client, 'DELETE', `/api/v1/me/inbox/${encodeURIComponent(id)}`));
}
