// What a copy of a record is called, where it may go, what a reader is told became of it, and which page shows it (PLAN's S39b):
// the web's own, apart from what draws it.
import { pageSpace } from '../api/base';
import type { CopyCount, CopyKind, CopyOutcome, CopySent, CopySummary, InboxItem } from '../api/copies';
import type { TeamSpace } from '../api/spaces';
import type { RecordPerson } from '../api/types';
import { copy } from '../copy';
import { insideQuotes, quotedNames } from '../quotes';

const words = copy.copies;

/** A record as the screen that offers to copy it has it. */
export interface Copyable {
  kind: CopyKind;
  id: string;
  /** Its name as the screen shows it, for a kind with one. */
  name?: string;
  /** Whether it's a collection whose documents are what a saved search finds. */
  smart?: boolean;
}

/** One of the reader's spaces that a copy may go to. */
export interface Place {
  /** A team's id, or null for the reader's own space. */
  id: string | null;
  /** Its name in a list or a heading, and in the middle of a sentence. */
  name: string;
  said: string;
}

const own: Place = { id: null, name: copy.spaces.own, said: words.own };

/** Where a record of the space `here` may be copied: the reader's own space, and their teams whose research they may add to. */
export function placesFor(teams: readonly TeamSpace[], here: string | null = pageSpace): Place[] {
  const others = teams.filter(({ id, role }) => id !== here && role !== 'viewer').map(({ id, name }) => ({ id, name, said: name }));
  return here === null ? others : [own, ...others];
}

/** What each of `people` is called in a list of them: the name they show, with their id where another shows the same. */
export function namesOf(people: readonly RecordPerson[]): { id: string; name: string }[] {
  return people.map(({ id, name }) => ({ id, name: people.filter((other) => other.name === name).length > 1 ? copy.admin.teams.named(name, id) : name }));
}

/** What a dialog's title calls the record. */
export const titled = ({ kind, name }: Copyable): string => (name === undefined ? (words.unnamed[kind] ?? '') : `“${name}”`);

/** What goes with a copy of the record, before it's made. */
export const takes = ({ kind, smart }: Copyable): string => (smart ? words.takesSmart : words.takes[kind]);

/** The kinds whose copies carry the names of tags and projects to someone else, which the sender is told. */
const named = new Set<CopyKind>(['note', 'collection', 'savedSearch', 'visitPlan', 'summary']);
export const carriesNames = ({ kind }: Copyable): boolean => named.has(kind);

const list = new Intl.ListFormat('en-US', { type: 'conjunction' });
const order = ['note', 'highlight', 'summary', 'savedSearch', 'prompt'] as const;

/** Each kind of thing among `counts`, by how many `number` gives, in one order whatever the server's: “2 highlights and 1 summary”. */
function counted(counts: readonly CopyCount[], number: (count: CopyCount) => number): string {
  const parts = order.flatMap((what) => {
    const count = counts.find((each) => each.what === what);
    return count && number(count) > 0 ? [words.what[what](number(count))] : [];
  });
  return list.format(parts);
}

/**
 * What stayed of a record that was copied or sent: the note a highlight is linked to; or of a collection, the notes it prints or
 * that were chosen for it, and those linked to its highlights.
 */
function leftLine(kind: CopyKind, notesLeft: number): string | null {
  if (notesLeft === 0) return null;
  return kind === 'highlight' ? words.noteLeft : words.notesLeft(notesLeft);
}

/** What a page says of a copy that was sent: that it waits, what went with it, and what stayed. */
export function sentLines({ record, notesLeft }: CopySent): string[] {
  const took = counted(record.with, ({ count }) => count);
  return [words.waits, took && words.took(took), leftLine(record.kind, notesLeft)].flatMap((line) => (line ? [line] : []));
}

/** What became of everything the original held or named, a sentence for each, with `place` as a sentence names where the copy is. */
export function outcomeLines(copied: CopyOutcome, place: string): string[] {
  const { kind, name, joined, tagsFound, tagsMade, projectsLeft, notesLeft } = copied;
  const documents = copied.with.find(({ what }) => what === 'document');
  const took = counted(copied.with, ({ count, found }) => count - found);
  const used = counted(copied.with, ({ found }) => found);
  return [
    joined && words.joined(name ?? '', place),
    documents && words.onDocuments(documents.count, documents.found),
    took && words.took(took),
    used && words.uses(used, place),
    tagsFound.length > 0 && words.tagsFound(quotedNames(tagsFound), tagsFound.length === 1, place),
    tagsMade.length > 0 && words.tagsMade(quotedNames(tagsMade), tagsMade.length === 1, place),
    projectsLeft.length > 0 && words.projectsLeft(quotedNames(projectsLeft, 'or'), projectsLeft.length === 1, place),
    leftLine(kind, notesLeft),
    words.listed[kind],
  ].flatMap((line) => (line ? [insideQuotes(line)] : []));
}

/** The page that shows a copy, under its space's address: its own, or the list it is in. */
export function pageOf({ kind, id, volumeId = '', documentId = '' }: CopyOutcome): string {
  const document = (query: Record<string, string>) =>
    `doc/${encodeURIComponent(volumeId)}/${encodeURIComponent(documentId)}?${new URLSearchParams({ rail: 'research', ...query }).toString()}`;
  const record = encodeURIComponent(id);
  switch (kind) {
    case 'note':
      return document({ researchNote: id });
    case 'highlight':
    case 'summary':
      return document({});
    case 'tag':
      return 'settings/tags';
    case 'collection':
      return `collections/${record}`;
    case 'collectionTemplate':
      return 'collections';
    case 'project':
      return `projects/${record}`;
    case 'savedSearch':
      return 'search';
    case 'workingCorpus':
      return `browse/corpora/${record}`;
    case 'volumeScope':
      return `browse/scopes/${record}`;
    case 'visitPlan':
      return `visits/${record}`;
  }
}

/** Who sent something in the inbox, as its sentence begins. */
export const senderOf = ({ from }: InboxItem): string => from?.name ?? words.someone;

/** What the inbox calls something that waits, a sentence that says who sent it. */
export function sentLine(item: InboxItem): string {
  const { copy: sent, documentTitle } = item;
  const who = senderOf(item);
  if (!sent) return words.sentUnread(who);
  const what = words.a[sent.kind];
  return insideQuotes(sent.name === undefined ? words.sentOn(who, what, documentTitle ?? '') : words.sentNamed(who, what, sent.name));
}

/** What a copy that waits holds and what comes with it, “12 documents · 2 highlights and 1 summary”. */
export function heldLine({ documents, volumes, with: counts }: CopySummary): string {
  return [
    documents !== undefined && words.documents(documents),
    volumes !== undefined && words.volumes(volumes),
    counted(counts, ({ count }) => count),
  ]
    .filter(Boolean)
    .join(' · ');
}

/** What a kept copy is called as the page says it's the reader's: its name in its marks, or the kind of thing it is. */
export const keptAs = ({ kind, name }: Pick<CopyOutcome, 'kind' | 'name'>): string => (name === undefined ? (words.the[kind] ?? '') : `“${name}”`);
