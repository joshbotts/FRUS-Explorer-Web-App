// What a page says when the server refused a change because its record changed after the page read it (S38d, SPEC's
// Teams): who changed it, the reader themself in another window or tab, or another member of the team, and when, in
// the reader's own time. Every refusal's message says it (`errorMessage`), and a page that keeps what was written adds
// that it is kept.
import { useState } from 'react';
import { ApiError, sayChangedRecordsWith } from '../api/client';
import type { ChangedRecord } from '../api/types';
import { copy } from '../copy';
import { readBy } from './tabMemory';

/** The person this browser is signed in as, which `meQuery` notes as it reads them. */
let signedIn: string | undefined;

export function rememberSignedIn(userId: string) {
  signedIn = userId;
  readBy(userId);
}

/** The record a change was refused for, as it now stands, where the refusal was that it had changed. */
export function changedRecordOf(error: unknown): ChangedRecord | null {
  return error instanceof ApiError ? error.changedRecord : null;
}

/** "at 3:04 PM on Dec 20, 2026", in `timeZone` or the browser's own; empty for no time. */
function when(iso: string | null, timeZone?: string): string {
  const date = iso ? new Date(iso) : null;
  if (!date || Number.isNaN(date.getTime())) return '';
  const time = new Intl.DateTimeFormat('en-US', { hour: 'numeric', minute: '2-digit', timeZone }).format(date);
  const day = new Intl.DateTimeFormat('en-US', { month: 'short', day: 'numeric', year: 'numeric', timeZone }).format(date);
  return copy.recordChanged.when(time, day);
}

/**
 * The sentence for `record`, refused for the person `userId` names, the one signed in unless given: theirs in another
 * window, another's by name, or someone's the server does not know.
 */
export function changedLine(record: ChangedRecord, userId: string | undefined = signedIn, timeZone?: string): string {
  const noun = copy.recordChanged.nouns[record.kind] ?? copy.recordChanged.noun;
  const { changedBy, changedAt, madeBy, madeAt } = record.version;
  // A record made and not changed since was "changed" by its making: a deletion made from before it was made again.
  const by = changedAt ? changedBy : madeBy;
  const at = when(changedAt ?? madeAt, timeZone);
  if (by && userId !== undefined && by.id === userId) return copy.recordChanged.byYou(noun, at);
  if (by) return copy.recordChanged.byOther(by.name, noun, at);
  return copy.recordChanged.bySomeone(noun, at);
}

sayChangedRecordsWith((record) => changedLine(record));

/**
 * The version of a record that a page's copy of it was read from, which a change made from the copy names (S38d): the
 * record's `version` as the copy was opened, a dialog's or a field's, and again whenever the copy `shows` what the record
 * now holds, so that a copy keeping words or choices of its own over another window's change names the version before
 * that change, and is refused; then the version the refusal named, once the page has said what is there now, so that
 * the copy, kept, is put in its place by the next send. The second of the pair takes a refusal, any other passing it by.
 */
export function useVersionRead(version: number | undefined, shows = false): [number | undefined, (error: unknown) => void] {
  const [read, setRead] = useState(version);
  if (shows && read !== version) setRead(version);
  return [
    read,
    (error) => {
      const record = changedRecordOf(error);
      if (record) setRead(record.version.number);
    },
  ];
}
