// What a send to Zotero says (PLAN's S35b), as the app's rows join it: a stopped send's caption, with its count, its
// date and time as the app abbreviates them and its reason; a document's line, which part stopped; and what a send
// added, a finish's notes alone and the documents it left in the library. The tests run in UTC (vite.config.ts).
import { describe, expect, it } from 'vitest';
import type { ZoteroSent, ZoteroStopped } from '../api/nara';
import { collectionResult, documentResult, documentStopSentence, stoppedCaption, stoppedWhen } from './zoteroRules';

const stopped = (writtenItemCount: number, reason?: string): ZoteroStopped => ({
  writtenItemCount,
  writtenNoteCount: 0,
  updatedAt: '2026-12-09T15:04:00.000Z',
  expiresAt: '2026-12-10T03:04:00.000Z',
  ...(reason && { reason }),
});
const sent = (fields: Partial<ZoteroSent>): ZoteroSent => ({ addedItems: 0, failedItems: 0, addedNotes: 0, itemsLeftInLibrary: 0, ...fields });
// The time's space before PM is a narrow one in some versions of ICU, as in the app's.
const spaced = (text: string) => text.replace(/\s/gu, ' ');

describe('a send to Zotero’s words', () => {
  it('dates a stopped send as the app abbreviates its day and shortens its time', () => {
    expect(spaced(stoppedWhen('2026-12-09T15:04:00.000Z'))).toBe('Dec 9, 2026 at 3:04 PM');
    expect(spaced(stoppedWhen('2026-01-05T00:30:00.000Z'))).toBe('Jan 5, 2026 at 12:30 AM');
  });

  it('says how far a collection’s send got, when, why it stopped, and what Finish Sending does', () => {
    expect(spaced(stoppedCaption(stopped(0)))).toBe(
      'A send on Dec 9, 2026 at 3:04 PM stopped before Zotero confirmed any of its documents. Finish Sending sends the rest into the same Zotero collection, and nothing twice.',
    );
    expect(spaced(stoppedCaption(stopped(1, 'Zotero returned an unexpected error (HTTP 503).')))).toBe(
      '1 document reached Zotero on Dec 9, 2026 at 3:04 PM, before the send stopped. Zotero returned an unexpected error (HTTP 503). Finish Sending sends the rest into the same Zotero collection, and nothing twice.',
    );
    expect(spaced(stoppedCaption(stopped(1250, '')))).toBe(
      '1,250 documents reached Zotero on Dec 9, 2026 at 3:04 PM, before the send stopped. Finish Sending sends the rest into the same Zotero collection, and nothing twice.',
    );
  });

  it('says which part of a document’s send stopped: its notes once the document is in Zotero, else the document', () => {
    expect(documentStopSentence(stopped(1))).toBe(
      'The document is in your Zotero library, but not all of its notes are. Finish Sending adds the rest, and nothing twice.',
    );
    expect(documentStopSentence(stopped(0))).toBe(
      'The document may not have reached your Zotero library. Finish Sending checks, and adds what did not arrive, nothing twice.',
    );
  });

  it('says what a send added, a finish’s notes alone in their own words, and what a finish left in the library', () => {
    expect(documentResult(sent({ addedItems: 1, addedNotes: 2 }))).toBe('Added 1 document and 2 notes to Zotero.');
    expect(documentResult(sent({ addedNotes: 1 }))).toBe('Added 1 note to Zotero.');
    expect(documentResult(sent({ addedNotes: 1200 }))).toBe('Added 1,200 notes to Zotero.');
    // Each count in its own form, and grouped: one note, one document, and none of either.
    expect(documentResult(sent({ addedItems: 1, addedNotes: 1 }))).toBe('Added 1 document and 1 note to Zotero.');
    expect(documentResult(sent({}))).toBe('Added 0 documents and 0 notes to Zotero.');
    expect(collectionResult(sent({ addedItems: 1, addedNotes: 0 }))).toBe('Added 1 document and 0 notes to Zotero.');
    expect(collectionResult(sent({ addedItems: 1250, addedNotes: 3400 }))).toBe('Added 1,250 documents and 3,400 notes to Zotero.');
    expect(collectionResult(sent({ addedItems: 2, addedNotes: 1, failedItems: 1 }))).toBe('Added 2 documents and 1 note to Zotero. 1 failed.');
    expect(collectionResult(sent({ addedItems: 10, itemsLeftInLibrary: 1 }))).toBe(
      'Added 10 documents and 0 notes to Zotero. 1 document removed from this collection since the send stopped stays in your Zotero library.',
    );
    expect(collectionResult(sent({ addedItems: 3, itemsLeftInLibrary: 2 }))).toBe(
      'Added 3 documents and 0 notes to Zotero. 2 documents removed from this collection since the send stopped stay in your Zotero library.',
    );
  });
});
