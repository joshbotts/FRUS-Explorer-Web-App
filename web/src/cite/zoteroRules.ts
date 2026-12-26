// What a send to Zotero says (PLAN's S22e and S35b), in the app's words, as the app's rows join them since
// FRUS-Explorer#2056: the export sheet's caption while its collection has a stopped send to finish, how far the
// send got and when, why it stopped where that is known, and what Finish Sending does (`zoteroStoppedCaption`);
// Cite's line while its document has one, which part stopped (`documentStopSentence`); and what a send added
// (`zoteroResultMessage`), a finish's notes alone, and the documents a finish left in the library. Held to the
// app's source by ZoteroSendParityTests.
import type { ZoteroSent, ZoteroStopped } from '../api/nara';
import { counted } from '../browse/annotationRules';
import { copy } from '../copy';

const words = copy.zotero;
const day = new Intl.DateTimeFormat('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
const time = new Intl.DateTimeFormat('en-US', { hour: 'numeric', minute: '2-digit' });
const grouped = (count: number) => count.toLocaleString('en-US');

/** When a stopped send last changed, `formatted(date: .abbreviated, time: .shortened)` in US English: "Dec 9, 2026 at 3:04 PM". */
export function stoppedWhen(text: string): string {
  const date = new Date(text);
  return `${day.format(date)} at ${time.format(date)}`;
}

/** The export sheet's caption while its collection has a stopped send to finish (`zoteroStoppedCaption`). */
export function stoppedCaption(stopped: ZoteroStopped): string {
  const when = stoppedWhen(stopped.updatedAt);
  const sentences = [
    stopped.writtenItemCount === 0
      ? words.stoppedNone(when)
      : (stopped.writtenItemCount === 1 ? words.stoppedOne : words.stoppedMany)(grouped(stopped.writtenItemCount), when),
  ];
  if (stopped.reason) sentences.push(stopped.reason);
  sentences.push(words.finishCaption);
  return sentences.join(' ');
}

/**
 * Cite's line while its document has a stopped send (`documentStopSentence`): the document went first, so with
 * it in Zotero the stop came at its notes; without it, at the document, whose answer may have been lost.
 */
export function documentStopSentence(stopped: ZoteroStopped): string {
  return stopped.writtenItemCount > 0 ? words.stoppedAtNotes : words.stoppedAtDocument;
}

/** What any send added, each count in its own form: the documents in words (`CountCopy.documents`), and the notes. */
function added(sent: ZoteroSent): string {
  const documents = counted(sent.addedItems, copy.annotations.documentsOne, copy.annotations.documentsMany);
  return counted(
    sent.addedNotes,
    (notes) => words.resultOne(notes, documents),
    (notes) => words.resultMany(notes, documents),
  );
}

/** What a document's send added (the Mac popover's `zoteroResultMessage`): a finish's notes alone in their own words. */
export function documentResult(sent: ZoteroSent): string {
  if (sent.addedItems === 0 && sent.failedItems === 0 && sent.addedNotes > 0) {
    return (sent.addedNotes === 1 ? words.notesOne : words.notesMany)(grouped(sent.addedNotes));
  }
  return added(sent);
}

/** What a collection's send added (the sheet's `zoteroResultMessage`): what failed, and what a finish left in the library. */
export function collectionResult(sent: ZoteroSent): string {
  const sentences = [added(sent)];
  if (sent.failedItems > 0) sentences.push(words.failed(sent.failedItems));
  if (sent.itemsLeftInLibrary > 0) {
    sentences.push((sent.itemsLeftInLibrary === 1 ? words.leftInLibraryOne : words.leftInLibraryMany)(grouped(sent.itemsLeftInLibrary)));
  }
  return sentences.join(' ');
}
