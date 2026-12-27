// The app's collection view rules S18d mirrors: the list's project scope, the rows Contents lists, Move
// Up and Move Down, a document row's chips, whether the Summary prompt is shown and Sort by Date offered (PLAN's S38a)
// and its order still stands (S42b),
// a row's question before its delete, the pickers' depths and the Add to Collection picker's order and search;
// CollectionParityTests holds each to the app's source.
import { describe, expect, it } from 'vitest';
import type { CollectionEntry, CollectionListItem } from '../api/collections';
import { copy } from '../copy';
import {
  bodyDepthOptions,
  canMoveDown,
  contentsRows,
  dateSortStands,
  deletionHolding,
  entryChips,
  heldOrder,
  hiddenCollectionCount,
  isBlank,
  listNameMatches,
  moveDown,
  passagesSignature,
  moveRequest,
  moveUp,
  outlineSteps,
  printsASummary,
  sortIsOffered,
  visibleCollections,
} from './collectionRules';

const listed = (id: string, projectIds: string[] = []): CollectionListItem => ({
  id,
  name: id,
  listName: id,
  documentCount: 0,
  countLine: '0 documents',
  isSmart: false,
  projectIds,
});

function entry(id: string, kind: CollectionEntry['kind'], depth: number, extra: Partial<CollectionEntry> = {}): CollectionEntry {
  return {
    id,
    kind,
    sortOrder: 0,
    level: Math.max(depth, 1),
    depth,
    documentId: kind === 'document' ? id : '',
    volumeId: kind === 'document' ? 'frus1961-63v06' : '',
    formattingKept: false,
    selectedNoteIds: [],
    selectedHighlightIds: [],
    canIndent: false,
    canOutdent: false,
    leftOut: false,
    isDuplicate: false,
    ...extra,
  };
}

/** Europe (1) › Berlin (2) › d1, then d2 under Europe, then Asia (1) › d3: the server's depths and sections. */
const outline = [
  entry('europe', 'heading', 1, { sectionEnd: 4 }),
  entry('berlin', 'heading', 2, { sectionEnd: 3 }),
  entry('d1', 'document', 2),
  entry('d2', 'document', 1),
  entry('asia', 'heading', 1, { sectionEnd: 6 }),
  entry('d3', 'document', 1),
];

describe('the Collections list’s project scope', () => {
  const all = [listed('a', ['P1']), listed('b', ['p2']), listed('c', [])];

  it('shows every collection with the scope lifted or no project worked in, else the project’s', () => {
    expect(visibleCollections(all, null, false).map((c) => c.id)).toEqual(['a', 'b', 'c']);
    expect(visibleCollections(all, 'p1', true).map((c) => c.id)).toEqual(['a', 'b', 'c']);
    // The project's id matches in any letter case.
    expect(visibleCollections(all, 'p1', false).map((c) => c.id)).toEqual(['a']);
  });

  it('counts the collections the scope hides', () => {
    expect(hiddenCollectionCount(all, 'P2')).toBe(2);
    expect(hiddenCollectionCount(all, null)).toBe(0);
  });
});

describe('the rows Contents lists', () => {
  it('lists every row a collapsed heading does not hide, each at its depth', () => {
    expect(contentsRows({ entries: outline }, new Set()).map((row) => row.entry.id)).toEqual(['europe', 'berlin', 'd1', 'd2', 'asia', 'd3']);
    expect(contentsRows({ entries: outline }, new Set(['berlin'])).map((row) => row.entry.id)).toEqual(['europe', 'berlin', 'd2', 'asia', 'd3']);
    expect(contentsRows({ entries: outline }, new Set(['europe', 'd3'])).map((row) => row.entry.id)).toEqual(['europe', 'asia', 'd3']);
  });

  it('lists a smart collection’s kept entries alone, flush', () => {
    const smart = { entries: [entry('h', 'heading', 1, { leftOut: true }), entry('g', 'generated', 1)], savedSearchId: 'S' };
    expect(contentsRows(smart, new Set()).map((row) => [row.entry.id, row.depth])).toEqual([['g', 0]]);
  });

  it('indents a heading by its depth above 1, any other row by its heading’s', () => {
    const rows = contentsRows({ entries: outline }, new Set());
    expect(rows.map(outlineSteps)).toEqual([0, 1, 2, 1, 0, 1]);
  });
});

describe('Move Up and Move Down', () => {
  const rows = contentsRows({ entries: outline }, new Set());

  it('moves a row before the visible row above it, and the first nowhere', () => {
    expect(moveUp(rows, 0, outline.length)).toBeNull();
    expect(moveRequest(outline, moveUp(rows, 3, outline.length)!)).toEqual({ entryId: 'd2', before: 'd1' });
  });

  it('moves a heading past the first row after its section, a collapsed section hopped whole', () => {
    // Berlin carries d1, and goes after d2.
    expect(canMoveDown(rows, outline, 1)).toBe(true);
    expect(moveRequest(outline, moveDown(rows, outline, 1)!)).toEqual({ entryId: 'berlin', before: 'asia' });
    // Europe carries all of Berlin and d2, and goes after Asia, the first row past it.
    expect(moveRequest(outline, moveDown(rows, outline, 0)!)).toEqual({ entryId: 'europe', before: 'd3' });
    // Asia's section runs to the end: nothing is past it.
    expect(canMoveDown(rows, outline, 4)).toBe(false);
    expect(moveDown(rows, outline, 4)).toBeNull();
    // With Asia collapsed, d2 hops it whole, to the end.
    const collapsed = contentsRows({ entries: outline }, new Set(['asia']));
    expect(moveRequest(outline, moveDown(collapsed, outline, 3)!)).toEqual({ entryId: 'd2', before: null });
  });
});

describe('what a collection’s own rows decide (S38a)', () => {
  it('shows the Summary prompt where the collection, a section or a document prints a summary, and nowhere else', () => {
    expect(printsASummary({ defaultBodyDepth: 'summaryOnly', entries: [] })).toBe(true);
    expect(printsASummary({ defaultBodyDepth: 'full', entries: outline })).toBe(false);
    // One section's own depth, or one document's, is enough.
    for (const id of ['berlin', 'd3']) {
      const entries = outline.map((each) => (each.id === id ? { ...each, bodyDepthOverride: 'summaryOnly' } : each));
      expect(printsASummary({ defaultBodyDepth: 'full', entries })).toBe(true);
    }
    // Neither another depth, nor a row that prints none of its own.
    expect(printsASummary({ defaultBodyDepth: 'full', entries: [entry('d', 'document', 0, { bodyDepthOverride: 'index' })] })).toBe(false);
    expect(printsASummary({ defaultBodyDepth: 'full', entries: [entry('p', 'prose', 0, { bodyDepthOverride: 'summaryOnly' })] })).toBe(false);
  });

  it('offers Sort by Date for two documents listed by hand, and not for one, or a smart collection', () => {
    expect(sortIsOffered({ takesHandAddedEntries: true, entries: outline })).toBe(true);
    expect(sortIsOffered({ takesHandAddedEntries: false, entries: outline })).toBe(false);
    // A section and one document leave nothing to put in order.
    expect(sortIsOffered({ takesHandAddedEntries: true, entries: outline.slice(0, 3) })).toBe(false);
    expect(sortIsOffered({ takesHandAddedEntries: true, entries: [] })).toBe(false);
  });

  it('has a sort stand while every entry is in the place it left it in (S42b)', () => {
    const order = outline.map((each) => each.id);
    expect(dateSortStands(outline, order)).toBe(true);
    expect(dateSortStands([outline[1]!, outline[0]!, ...outline.slice(2)], order)).toBe(false);
    expect(dateSortStands(outline.slice(1), order)).toBe(false);
    expect(dateSortStands(outline.slice(0, -1), order)).toBe(false);
    expect(dateSortStands([...outline, entry('new', 'prose', 0)], order)).toBe(false);
  });
});

describe('a document row’s chips', () => {
  const collection = { defaultIncludeHeadnote: false };

  it('shows nothing for an untouched row whose document has no notes', () => {
    expect(entryChips(entry('d', 'document', 0, { noteCount: 0 }), collection)).toEqual([]);
  });

  it('shows its depth, its notes counted as the app counts them, and its flags', () => {
    const touched = entry('d', 'document', 0, {
      bodyDepthOverride: 'summaryOnly',
      noteCount: 7,
      applyHighlightsOverride: false,
      includeRelatedDocuments: true,
    });
    expect(entryChips(touched, collection)).toEqual([
      { kind: 'bodyDepth', depth: 'summaryOnly' },
      { kind: 'notes', count: 7 },
      { kind: 'highlightsOff' },
      { kind: 'seeAlso' },
    ]);
    expect(entryChips(entry('d', 'document', 0, { noteCount: 7, selectedNoteIds: ['a', 'b'] }), collection)).toEqual([{ kind: 'notes', count: 2 }]);
    expect(entryChips(entry('d', 'document', 0, { noteCount: 7, researchNoteId: 'a' }), collection)).toEqual([{ kind: 'notes', count: 1 }]);
    expect(entryChips(entry('d', 'document', 0, { noteCount: 7, includeNotesOverride: false }), collection)).toEqual([{ kind: 'notesOff' }]);
  });

  it('puts a comma in a count of a thousand or more (S38a)', () => {
    expect(copy.collectionEditor.chips.notes(1)).toBe('1 note');
    expect(copy.collectionEditor.chips.notes(1204)).toBe('1,204 notes');
    expect(copy.collectionInspector.highlightCount(1204)).toBe('1,204 highlights');
    expect(copy.collectionEditor.deleteSectionMessage(1204)).toBe('Deletes this heading and the 1,204 entries it contains.');
  });

  it('shows what a document at Selected passages prints (L46), once read, else what its entry offers', () => {
    const offered = { chip: '2 passages', sentence: '2 passages print, under the document’s heading and dateline.' };
    const read = { chip: 'No passage found', sentence: 'None of this document’s passages is found in its text as it now reads, so it prints its heading only.' };
    const own = entry('d', 'document', 0, { bodyDepthOverride: 'selectedPassages', passages: offered });
    expect(entryChips(own, collection)).toEqual([
      { kind: 'bodyDepth', depth: 'selectedPassages' },
      { kind: 'passages', ...offered },
    ]);
    expect(entryChips(own, collection, read)).toEqual([
      { kind: 'bodyDepth', depth: 'selectedPassages' },
      { kind: 'passages', ...read },
    ]);
    // The depth it follows: the passages' chip alone, and none on a row the server says is at another depth.
    expect(entryChips(entry('d', 'document', 0, { passages: offered }), collection)).toEqual([{ kind: 'passages', ...offered }]);
    expect(entryChips(entry('d', 'document', 0), collection, undefined)).toEqual([]);
  });

  it('reads the rows again when a row’s choice, depth or offer changes, and reads nothing where none is at Selected passages', () => {
    const offered = { chip: '2 passages', sentence: '2 passages print, under the document’s heading and dateline.' };
    const held = { entries: [entry('d', 'document', 0, { passages: offered, selectedHighlightIds: ['a', 'b'] }), entry('e', 'document', 0)] };
    expect(passagesSignature({ entries: [entry('d', 'document', 0)] })).toBe('');
    expect(passagesSignature(held)).not.toBe('');
    expect(passagesSignature({ entries: [...held.entries] })).toBe(passagesSignature(held));
    expect(passagesSignature({ entries: [{ ...held.entries[0]!, selectedHighlightIds: ['a'] }] })).not.toBe(passagesSignature(held));
    expect(passagesSignature({ entries: [{ ...held.entries[0]!, bodyDepthOverride: 'selectedPassages' }] })).not.toBe(passagesSignature(held));
    expect(
      passagesSignature({ entries: [{ ...held.entries[0]!, passages: { chip: 'No passages', sentence: 'No passage of this document is chosen, so it prints its heading only.' } }] }),
    ).not.toBe(passagesSignature(held));
  });

  it('shows Headnote wherever it resolves on, its own, else its section’s default (L43), else the collection’s', () => {
    expect(entryChips(entry('d', 'document', 0), { defaultIncludeHeadnote: true })).toEqual([{ kind: 'headnote' }]);
    expect(entryChips(entry('d', 'document', 0, { includeHeadnote: false }), { defaultIncludeHeadnote: true })).toEqual([]);
    expect(entryChips(entry('d', 'document', 0, { sectionHeadnoteDefault: true }), collection)).toEqual([{ kind: 'headnote' }]);
    expect(entryChips(entry('d', 'document', 0, { sectionHeadnoteDefault: false }), { defaultIncludeHeadnote: true })).toEqual([]);
    expect(entryChips(entry('d', 'document', 0, { includeHeadnote: true, sectionHeadnoteDefault: false }), collection)).toEqual([
      { kind: 'headnote' },
    ]);
  });
});

describe('a row’s question before its delete (FRUS-Explorer#1941)', () => {
  it('asks of what the server says the entry holds, and of nothing where it holds nothing', () => {
    expect(deletionHolding(entry('h', 'heading', 1, { holds: 'sectionDefaults' }))).toBe('sectionDefaults');
    expect(deletionHolding(entry('d', 'document', 0, { holds: 'documentHeadnote' }))).toBe('documentHeadnote');
    expect(deletionHolding(entry('p', 'prose', 0, { text: 'Read these two together', holds: 'noteBlockText' }))).toBe('noteBlockText');
    expect(deletionHolding(entry('d', 'document', 0))).toBeNull();
    expect(deletionHolding(entry('e', 'excerpt', 0))).toBeNull();
  });

  it('reads a note block’s text as typed while its editor holds what it has not sent, as the app reads the text as it is typed', () => {
    const block = entry('p', 'prose', 0, { text: '' });
    expect(deletionHolding(block, 'Typed, not yet sent')).toBe('noteBlockText');
    // Spaces and line breaks alone are no text, by the app's trimming, U+0085 and U+2028 among them.
    expect(deletionHolding(block, ' \n\u0085\u2028\u00A0\t')).toBeNull();
    expect(deletionHolding({ ...block, text: 'Saved', holds: 'noteBlockText' }, '')).toBeNull();
    // Another row's has no typed text to read.
    expect(deletionHolding(entry('h', 'heading', 1), 'Typed')).toBeNull();
  });
});

describe('a field the app reads trimmed', () => {
  it('is blank for Swift’s whitespace and line breaks alone, where a byte order mark is text', () => {
    expect(isBlank(undefined)).toBe(true);
    expect(isBlank(' \n\u0085\u2028\u3000\t')).toBe(true);
    expect(isBlank('\uFEFF')).toBe(false);
    expect(isBlank(' Moscow ')).toBe(false);
  });
});

describe('the pickers’ body depths', () => {
  it('offers those available and the one set, though it is not', () => {
    expect(bodyDepthOptions(['full', 'index'], 'full')).toEqual(['full', 'index']);
    expect(bodyDepthOptions(['full', 'index'], 'summaryOnly')).toEqual(['full', 'index', 'summaryOnly']);
    expect(bodyDepthOptions(['full', 'index'], undefined)).toEqual(['full', 'index']);
  });
});

describe('the Add to Collection picker', () => {
  it('keeps the order it opened with, any made since ahead', () => {
    const items = [listed('new'), listed('b'), listed('a')];
    expect(heldOrder(items, ['a', 'b']).map((c) => c.id)).toEqual(['new', 'a', 'b']);
    expect(heldOrder(items, null).map((c) => c.id)).toEqual(['new', 'b', 'a']);
  });

  it('finds a collection by the name its row prints, case aside', () => {
    expect(listNameMatches('Untitled Collection', 'untitled')).toBe(true);
    expect(listNameMatches('Berlin', 'BER')).toBe(true);
    expect(listNameMatches('Berlin', 'Cuba')).toBe(false);
  });
});
