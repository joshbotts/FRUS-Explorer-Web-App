// What the rail says of a team's note beside the reader's own (PLAN's S40a), the web's own: who wrote it, how much of a long
// one shows at first, and where it opens.
import type { RecordStamp } from '../api/types';
import { copy } from '../copy';
import { addressIn } from '../shell/space';

/** Who wrote a note, by the names they show now (S38d), and who changed it last where that was someone else. */
export function writtenBy({ madeBy, changedBy }: RecordStamp): string {
  if (!madeBy) return changedBy ? copy.teamNotes.changedBy(changedBy.name) : copy.teamNotes.writerUnknown;
  if (!changedBy || changedBy.id === madeBy.id) return madeBy.name;
  return copy.teamNotes.writtenAndChangedBy(madeBy.name, changedBy.name);
}

/** How much of a long note shows until Show More, and how long one is before it is cut, so that what waits is worth the press. */
const opening = { characters: 360, lines: 8 };
const uncut = { characters: 480, lines: 10 };

const letters = new Intl.Segmenter('en-US', { granularity: 'grapheme' });
/** How far past the room it is read, so that the first part of a letter that runs over is not taken for one. */
const beyond = 64;

/** `text` to `room` characters at most, up to a space, or to the end of a letter where there is none in the second half. */
function within(text: string, room: number): string {
  if (text.length <= room) return text;
  const space = text.slice(0, room + 1).search(/\s\S*$/);
  if (space > room / 2) return text.slice(0, space);
  let end = 0;
  for (const { index, segment } of letters.segment(text.slice(0, room + beyond))) {
    if (index + segment.length > room) break;
    end = index + segment.length;
  }
  return text.slice(0, end || room);
}

/** What a note says, from its first line with something on it to its last. */
export const saidIn = (bodyText: string): string => bodyText.replace(/^\s*\n/, '').trimEnd();

/** What a long note shows until Show More, its first lines and a mark that there is more; or null for one that shows whole. */
export function openingOf(bodyText: string): string | null {
  const text = saidIn(bodyText);
  const lines = text.split('\n');
  if (text.length <= uncut.characters && lines.length <= uncut.lines) return null;
  return `${within(lines.slice(0, opening.lines).join('\n'), opening.characters).trimEnd()}…`;
}

/**
 * The address of a team's note on a document, in the team's space: the document's page there with its Research rail open, which
 * goes to the note (`useNamedNote.ts`). Another space's page is another page, which the browser loads, so it is a plain link's.
 */
export function teamNoteAddress(team: string, volumeId: string, documentId: string, note: string): string {
  const query = new URLSearchParams({ rail: 'research', researchNote: note });
  return addressIn(team, `doc/${encodeURIComponent(volumeId)}/${encodeURIComponent(documentId)}?${query.toString()}`);
}
