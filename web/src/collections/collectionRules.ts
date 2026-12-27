// The few lines of the app's collection views that the browser app mirrors (PLAN: "mirrored with a
// parity test that reads the app's source at the pin"). FRUSParityTests' CollectionParityTests reads
// this file and the app's source and holds each to the other: the Collections list's project scope
// (`Collection.visibleCollections`, `hiddenCollectionCount`); the rows Contents lists
// (`CollectionOutline.contentsRows`, over the kit's section ranges the server sends) and their
// indentation; Move Up and Move Down in visible-row coordinates (`moveVisibleRowUp`,
// `canMoveVisibleRowDown`, `moveVisibleRowDown`, `movedBlockEnd`); a document row's status chips
// (`entryStatusChips`), Selected passages' among them since S33d (`EntryPassagesChip`, over what the server reads);
// the pickers' body depths (`bodyDepthOptions`); whether a collection's Summary prompt is shown and Sort by Date
// offered (`printsASummary`, `CollectionDateSort.isOffered`, PLAN's S38a); and the Add to Collection
// picker's rows, order and search (`CollectionPickerRow`, `CollectionPickerOrder.held`, the kit's
// `listNameMatches`); and a row's question before its delete (`CollectionEntryDeletion`), over what
// the server says the entry holds. The outline itself, each entry's depth and each heading's section,
// is the kit's, which the server sends.
import { bodyDepths, type CollectionDetail, type CollectionEntry, type CollectionListItem, type EntryHolding, type PassagesChip } from '../api/collections';
import { copy } from '../copy';

/** `Collection.managerDefaultShowAllCollections`: the list opens on every project's collections. */
export const managerDefaultShowAllCollections = true;

/**
 * `Collection.visibleCollections(_:activeProjectId:showAll:)`: every collection when the scope is
 * lifted or no project is worked in, else those filed under the project.
 */
export function visibleCollections(all: readonly CollectionListItem[], activeProjectId: string | null, showAll: boolean): CollectionListItem[] {
  if (!activeProjectId || showAll) return [...all];
  return all.filter((collection) => collection.projectIds.some((id) => id.toUpperCase() === activeProjectId.toUpperCase()));
}

/** `hiddenCollectionCount`: the collections not filed under the project worked in. */
export function hiddenCollectionCount(all: readonly CollectionListItem[], activeProjectId: string | null): number {
  if (!activeProjectId) return 0;
  return all.filter((collection) => !collection.projectIds.some((id) => id.toUpperCase() === activeProjectId.toUpperCase())).length;
}

/** One row Contents lists: the entry's place in the collection, and the depth it is drawn at. */
export interface ContentsRow {
  index: number;
  depth: number;
  entry: CollectionEntry;
}

/**
 * `CollectionOutline.contentsRows(in:collapsedHeadingIds:savedSearchId:)`: for a collection with no
 * saved search, every row a collapsed heading does not hide (`visibleIndices`, a collapsed heading
 * hiding the rest of its section); for a smart collection, only the entries it keeps, each flush and
 * none hidden.
 */
export function contentsRows(collection: Pick<CollectionDetail, 'entries' | 'savedSearchId'>, collapsed: ReadonlySet<string>): ContentsRow[] {
  const entries = collection.entries;
  if (collection.savedSearchId) {
    return entries.flatMap((entry, index) => (entry.leftOut ? [] : [{ index, depth: 0, entry }]));
  }
  const hidden = new Set<number>();
  entries.forEach((entry, index) => {
    if (entry.kind !== 'heading' || !collapsed.has(entry.id)) return;
    for (let i = index + 1; i < (entry.sectionEnd ?? index + 1); i += 1) hidden.add(i);
  });
  return entries.flatMap((entry, index) => (hidden.has(index) ? [] : [{ index, depth: entry.depth, entry }]));
}

/** `outlineIndent(for:)` in steps: a heading by its depth above level 1, any other row by its heading's depth. */
export function outlineSteps(row: ContentsRow): number {
  return row.entry.kind === 'heading' ? Math.max(0, row.depth - 1) : row.depth;
}

/** `movedBlockEnd(of:)`: the end of what a move carries, a heading's whole section, any other row itself. */
export function movedBlockEnd(entries: readonly CollectionEntry[], index: number): number {
  const entry = entries[index];
  if (!entry) return entries.length;
  return entry.kind === 'heading' ? (entry.sectionEnd ?? index + 1) : index + 1;
}

/** A move in full-outline positions: the row's place, and the offset it is dropped at. */
export interface OutlineMove {
  from: number;
  to: number;
}

/** `moveVisibleRows(_:to:visible:)`'s mapping from visible rows to the outline. */
function visibleMove(rows: readonly ContentsRow[], pos: number, newOffset: number, count: number): OutlineMove | null {
  const row = rows[pos];
  if (!row) return null;
  return { from: row.index, to: newOffset >= rows.length ? count : rows[newOffset]!.index };
}

/** `moveVisibleRowUp(_:rows:)`: before the visible row above, a collapsed section above hopped whole. */
export function moveUp(rows: readonly ContentsRow[], pos: number, count: number): OutlineMove | null {
  return pos > 0 ? visibleMove(rows, pos, pos - 1, count) : null;
}

/** `canMoveVisibleRowDown(_:rows:)`: a listed row past the block the move carries. */
export function canMoveDown(rows: readonly ContentsRow[], entries: readonly CollectionEntry[], pos: number): boolean {
  const row = rows[pos];
  if (!row) return false;
  const blockEnd = movedBlockEnd(entries, row.index);
  return rows.slice(pos + 1).some((later) => later.index >= blockEnd);
}

/** `moveVisibleRowDown(_:rows:)`: after the first visible row past the block it carries. */
export function moveDown(rows: readonly ContentsRow[], entries: readonly CollectionEntry[], pos: number): OutlineMove | null {
  const row = rows[pos];
  if (!row) return null;
  const blockEnd = movedBlockEnd(entries, row.index);
  const nextPos = rows.findIndex((later) => later.index >= blockEnd);
  return nextPos < 0 ? null : visibleMove(rows, pos, nextPos + 1, entries.length);
}

/** The server's move for an outline move: the entry, and the one it goes before, none for the end. */
export function moveRequest(entries: readonly CollectionEntry[], move: OutlineMove): { entryId: string; before: string | null } {
  return { entryId: entries[move.from]!.id, before: entries[move.to]?.id ?? null };
}

/** A document row's chips, each a word `copy.collections.chips` names, but Selected passages', whose words the server's. */
export type EntryChip =
  | { kind: 'bodyDepth'; depth: string }
  | ({ kind: 'passages' } & PassagesChip)
  | { kind: 'notesOff' }
  | { kind: 'notes'; count: number }
  | { kind: 'highlightsOff' }
  | { kind: 'headnote' }
  | { kind: 'seeAlso' };

/**
 * `collectionEntryHeadnoteIsResolvedOn(_:)`: the entry's own headnote, else its section's headnote default (L43), which
 * the server reads through the kit's cascade (`collectionEntrySectionHeadnoteDefault(_:)`), else the collection's.
 */
export function headnoteResolvedOn(entry: CollectionEntry, collection: Pick<CollectionDetail, 'defaultIncludeHeadnote'>): boolean {
  return entry.includeHeadnote ?? entry.sectionHeadnoteDefault ?? collection.defaultIncludeHeadnote;
}

/**
 * `entryStatusChips(entry:availableNoteCount:)`: the body depth an entry sets; at Selected passages, its own or followed,
 * what the document prints (L46, `EntryPassagesChip`), `passages` once it is read, else what the entry offers; Notes off,
 * or its notes' count, the selection's, else the legacy note's one, else all the document's; Highlights off; the
 * headnote when it resolves on; and See also.
 */
export function entryChips(
  entry: CollectionEntry,
  collection: Pick<CollectionDetail, 'defaultIncludeHeadnote'>,
  passages: PassagesChip | undefined = entry.passages,
): EntryChip[] {
  const chips: EntryChip[] = [];
  if (entry.bodyDepthOverride && (bodyDepths as readonly string[]).includes(entry.bodyDepthOverride)) {
    chips.push({ kind: 'bodyDepth', depth: entry.bodyDepthOverride });
  }
  if (entry.kind === 'document' && passages) chips.push({ kind: 'passages', ...passages });
  if (entry.includeNotesOverride === false) {
    chips.push({ kind: 'notesOff' });
  } else {
    const count = entry.selectedNoteIds.length > 0 ? entry.selectedNoteIds.length : entry.researchNoteId ? 1 : (entry.noteCount ?? 0);
    if (count > 0) chips.push({ kind: 'notes', count });
  }
  if (entry.applyHighlightsOverride === false) chips.push({ kind: 'highlightsOff' });
  if (headnoteResolvedOn(entry, collection)) chips.push({ kind: 'headnote' });
  if (entry.includeRelatedDocuments === true) chips.push({ kind: 'seeAlso' });
  return chips;
}

/**
 * `CollectionOwnSettings.printsASummary(_:outline:)` (L174): whether anything in the collection prints a summary, by its
 * own Body depth or by a section's or a document's, so that its Summary prompt has something to say.
 */
export function printsASummary(collection: Pick<CollectionDetail, 'defaultBodyDepth' | 'entries'>): boolean {
  return (
    collection.defaultBodyDepth === 'summaryOnly' ||
    collection.entries.some((entry) => (entry.kind === 'heading' || entry.kind === 'document') && entry.bodyDepthOverride === 'summaryOnly')
  );
}

/**
 * `CollectionDateSort.isOffered(for:savedSearchId:)` (L173): whether Sort by Date has documents to put in order, two of
 * them, in a collection that lists its own.
 */
export function sortIsOffered(collection: Pick<CollectionDetail, 'takesHandAddedEntries' | 'entries'>): boolean {
  return collection.takesHandAddedEntries && collection.entries.filter((entry) => entry.kind === 'document').length > 1;
}

/**
 * `CollectionDateSort.stands(in:)` (L173): whether the entries are in the order a sort left, `order`, which its line and its
 * Undo last as long as.
 */
export function dateSortStands(entries: readonly Pick<CollectionEntry, 'id'>[], order: readonly string[]): boolean {
  return entries.length === order.length && entries.every((entry, at) => entry.id === order[at]);
}

/** Each collection's `passagesSignature`, worked out once for the detail the editor holds. */
const signatures = new WeakMap<Pick<CollectionDetail, 'entries'>, string>();

/**
 * What the rows' read at Selected passages (L46, `collectionPassagesQuery`) depends on, as the app's `EntryPassagesChip`
 * reads its document again when its `signature` changes: each row at that depth, with its choice, its own depth and
 * what it offers, which its kept passages and the depth it follows decide; empty where no row is at that depth, which
 * reads nothing.
 */
export function passagesSignature(collection: Pick<CollectionDetail, 'entries'>): string {
  let signature = signatures.get(collection);
  if (signature === undefined) {
    const rows = collection.entries.flatMap((entry) =>
      entry.passages ? [[entry.id, entry.selectedHighlightIds.join(','), entry.bodyDepthOverride ?? '', entry.passages.sentence]] : [],
    );
    signature = rows.length === 0 ? '' : JSON.stringify(rows);
    signatures.set(collection, signature);
  }
  return signature;
}

/** `trimmingCharacters(in: .whitespacesAndNewlines)`. */
const whitespacesAndNewlines = /^[\t\n\v\f\r\u{0085}\u{2028}\u{2029}\p{Zs}]+|[\t\n\v\f\r\u{0085}\u{2028}\u{2029}\p{Zs}]+$/gu;

/**
 * `trimmingCharacters(in: .whitespacesAndNewlines).isEmpty`, for a field the app reads trimmed: a title, a date line. A
 * byte order mark is not blank, as it is not to Swift, where JavaScript's `\s` takes it.
 */
export function isBlank(text: string | undefined): boolean {
  return (text ?? '').replace(whitespacesAndNewlines, '') === '';
}

/**
 * What a row's delete would take of the reader's, which the row asks about first, as the app's `requestDelete(at:)`
 * asks since FRUS-Explorer#1941 (`CollectionEntryDeletion.holding`): the server's reading of the entry as it stands
 * once every change sent is answered, or, for a note block whose editor holds text it has not yet sent, that text, as
 * the app's row reads a block's text as it is typed; null for a row that goes at once.
 */
export function deletionHolding(entry: CollectionEntry, typed?: string): EntryHolding | null {
  if (entry.kind === 'prose' && typed !== undefined) return typed.replace(whitespacesAndNewlines, '') !== '' ? 'noteBlockText' : null;
  return entry.holds ?? null;
}

/**
 * `bodyDepthOptions` and the rows' `depthOptions`: the depths offered, and the one set even when it is
 * not, so a collection from a Mac with summaries still shows its choice.
 */
export function bodyDepthOptions(offered: readonly string[], current: string | undefined): string[] {
  return current && !offered.includes(current) ? [...offered, current] : [...offered];
}

/**
 * A body depth picker's choices: `bodyDepthOptions`, and Summary only where it is not offered, after Full,
 * disabled, so that the line under the picker can say why, the web's own (PLAN's S18f), where the app's
 * picker leaves it out.
 */
export function bodyDepthChoices(offered: readonly string[], current: string | undefined): { depth: string; disabled: boolean }[] {
  const choices = bodyDepthOptions(offered, current).map((depth) => ({ depth, disabled: false }));
  if (!choices.some((choice) => choice.depth === 'summaryOnly')) choices.splice(Math.min(1, choices.length), 0, { depth: 'summaryOnly', disabled: true });
  return choices;
}

/** `CollectionPickerRow`: whether a collection takes the document or excerpt: a smart one takes none. */
export function pickerTakesEntries(collection: Pick<CollectionListItem, 'isSmart'>): boolean {
  return !collection.isSmart;
}

/**
 * `CollectionPickerOrder.held(_:id:listed:)`: the collections in the order the picker opened with,
 * any made since ahead of them.
 */
export function heldOrder<T extends { id: string }>(items: readonly T[], listed: readonly string[] | null): T[] {
  if (!listed) return [...items];
  const place = new Map<string, number>();
  listed.forEach((id, at) => {
    if (!place.has(id)) place.set(id, at);
  });
  const known: { at: number; item: T }[] = [];
  const made: T[] = [];
  for (const item of items) {
    const at = place.get(item.id);
    if (at === undefined) made.push(item);
    else known.push({ at, item });
  }
  return [...made, ...known.sort((a, b) => a.at - b.at).map((entry) => entry.item)];
}

/** The kit's `CollectionEditorNaming.listNameMatches(savedName:searchText:)`: the row's name holds the text, case aside. */
export function listNameMatches(listName: string, searchText: string): boolean {
  return listName.toLocaleLowerCase('en-US').includes(searchText.toLocaleLowerCase('en-US'));
}

/** `CollectionDocumentDiscovery.documentKey`: `volumeId/documentId`. */
export function documentKey(volumeId: string, documentId: string): string {
  return `${volumeId}/${documentId}`;
}

/**
 * `SmartCollectionRule.entriesFromBeforeLink(in:savedSearchId:)`: a smart collection's entries of the kinds it
 * leaves out, added before its link, in their order.
 */
export function entriesFromBeforeLink(collection: Pick<CollectionDetail, 'entries' | 'savedSearchId'>): CollectionEntry[] {
  return collection.savedSearchId ? collection.entries.filter((entry) => entry.leftOut) : [];
}

/** A row by name, as its menu names it: what is said of it once it has gone. */
export function rowName(entry: CollectionEntry): string {
  switch (entry.kind) {
    case 'document':
      return entry.titleOverride?.trim() || entry.header || entry.documentId;
    case 'heading':
      return (entry.text ?? '').trim() || copy.collectionEditor.headingPlaceholder;
    case 'excerpt':
      return copy.collectionEditor.excerptLabel(entry.documentId, (entry.text ?? '').slice(0, 40));
    case 'generated':
      return copy.collectionEditor.blocks[entry.generatedBlockType ?? ''] ?? copy.collectionEditor.generatedUnsupported;
    default:
      return copy.collectionEditor.proseLabel;
  }
}

/** `SmartCollectionEntriesFromBeforeLink.title(for:)`: a row's words in that group. */
export function earlierTitle(entry: CollectionEntry): string {
  const text = (entry.text ?? '').trim();
  switch (entry.kind) {
    case 'document':
      return entry.header ?? entry.documentId;
    case 'heading':
      return text === '' ? copy.collectionEditor.untitledSection : text;
    case 'prose':
      return text === '' ? copy.collectionEditor.earlierEmptyNote : text;
    case 'excerpt':
      return text;
    default:
      return '';
  }
}

/** `SmartCollectionEntriesFromBeforeLink.caption(for:documentHeader:)`: a document's or a passage's ids under its words. */
export function earlierCaption(entry: CollectionEntry): string | undefined {
  const parts =
    entry.kind === 'document' ? [entry.header !== undefined ? entry.documentId : undefined, entry.volumeId]
    : entry.kind === 'excerpt' ? [entry.documentId, entry.volumeId]
    : [];
  const named = parts.filter((part): part is string => part !== undefined && part !== '');
  return named.length === 0 ? undefined : named.join(' · ');
}
