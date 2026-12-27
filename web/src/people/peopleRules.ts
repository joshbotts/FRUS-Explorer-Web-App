// The People screen's rules, the app's (`Browser/PersonIndexView.swift`, `Browser/PersonCorrectionsView.swift`,
// `Browser/VolumeSubjectsView.swift`, app code), mirrored: the list by letter, a row's spoken line, the merge picker's
// filter, the merge's question with its warning when the two records match different entries of the name authority,
// a subject chip's spoken value and its pivot's count, each count in the one form at exactly one, grouped, as the
// kit's `CountCopy` has it. The sheet's values, whether a section has any and the order within each are the server's,
// from the kit (People.swift); PersonSheet.tsx lays the sections out in the app's order. Whom a typed name finds in the list
// is the server's too, where the app's list matches a person's own name alone (FRUS-Explorer#2350, PLAN's S42a).
import type { PeopleFound, PeopleList, PersonRow, PersonSubject } from '../api/people';
import { counted } from '../browse/annotationRules';
import { copy } from '../copy';

/**
 * `PersonIndexView.displaySections`: the rows of the people `found`, by letter, empty letters left out, and every row where
 * no name is looked up. People found in a list of another version have other numbers in this one, and narrow it to no one's.
 */
export function displaySections(list: PeopleList, found: Pick<PeopleFound, 'version' | 'rollupIds'> | null): PeopleList['sections'] {
  if (found?.version !== list.version) return list.sections;
  const numbers = new Set(found.rollupIds);
  return list.sections
    .map((section) => ({ letter: section.letter, people: section.people.filter((row) => numbers.has(row.rollupId)) }))
    .filter((section) => section.people.length > 0);
}

/**
 * `PersonIndexRow.accessibilityLabelText`: the name, the line, the documents that name the person and the suggestion, one
 * stop; the documents through `PersonIndexView.spokenMentionCount`, the kit's `CountCopy.documents`, "1 document" at one.
 * The spelling a volume prints, where it is what the name typed found them by, comes after the name, as the app's Person
 * filter has it (`PersonMatchRow`).
 */
export function rowLabel(row: PersonRow, spelling?: string): string {
  const parts = [row.name];
  if (spelling) parts.push(copy.people.alsoPrinted(spelling));
  if (row.subtitle) parts.push(row.subtitle);
  if (row.mentionCount > 0) {
    parts.push(counted(row.mentionCount, copy.people.mentionCountSpokenOne, copy.people.mentionCountSpokenMany));
  }
  if (row.possibleDuplicate) parts.push(copy.people.possibleDuplicate);
  return parts.join(', ');
}

/**
 * The merge picker's line, the app's `PersonEntry.roleEraSubtitle` (`PersonMergePickerSheet`): the row's line without
 * the volume count `PersonIndexRow.subtitle` adds to it past one volume.
 */
export function roleEraLine(row: PersonRow): string | null {
  const line = row.subtitle ?? null;
  if (line == null || row.volumeCount <= 1) return line;
  const count = `${row.volumeCount.toLocaleString('en-US')} volumes`;
  if (line === count) return null;
  return line.endsWith(` · ${count}`) ? line.slice(0, line.length - count.length - 3) : line;
}

/** `PersonMergePickerSheet.filter`'s folding: case and diacritics aside. */
export function folded(text: string): string {
  return text.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase();
}

/** `PersonMergePickerSheet`: every other identity, by the list's order, whose folded name holds the folded query. */
export function pickerRows(list: PeopleList, excluding: number, query: string): PersonRow[] {
  const rows = list.sections.flatMap((section) => section.people).filter((row) => row.rollupId !== excluding);
  if (!query) return rows;
  const q = folded(query);
  return rows.filter((row) => folded(row.name).includes(q));
}

/** `PersonIndexDetailSheet.mergeConfirmMessage`: both names, the transitive union, and the authorities' warning. */
export function mergeQuestion(target: { name: string; authorityId?: number | null }, current: { name: string; authorityId?: number | null }): string {
  let message = copy.people.mergeConfirmMessage(target.name, current.name);
  if (current.authorityId != null && target.authorityId != null && current.authorityId !== target.authorityId) {
    message += `\n\n${copy.people.mergeAuthorityWarning}`;
  }
  return message;
}

/** `affinityChip`'s value: "Warfare, in 2 volumes mentioning this person". */
export function subjectChipValue(subject: PersonSubject): string {
  const words = copy.people;
  return words.subjectChipValue(subject.category, counted(subject.volumeCount, words.subjectChipVolumeOne, words.subjectChipVolumeMany));
}

/**
 * `VolumeSubjectVolumesSheet.countHeader` from a person, where no volume is excluded: "1 volume covers this subject",
 * "69 volumes cover this subject". The app's `%lld` writes a count ungrouped, as `counted` writes one below 1,000,
 * and the series has 553 volumes.
 */
export function subjectVolumesHeader(count: number): string {
  return counted(count, copy.people.subjectVolumesOne, copy.people.subjectVolumesMany);
}

/** A correction's row, as the app's Corrections sheet titles it. */
export function correctionTitle(item: { kind: 'merge' | 'split'; nameA: string; nameB?: string | null }): string {
  return item.kind === 'merge' ? copy.people.correctionMerged(item.nameA, item.nameB ?? '') : copy.people.correctionSeparated(item.nameA);
}
