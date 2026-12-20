// What a page says when the server refused a change because its record changed after the page read it (S38d, SPEC's
// Teams): who changed it, the reader themself in another window or tab, or another member of the team, and when, in
// the reader's own time. Every refusal's message says it (`errorMessage`), and a page that keeps what was written adds
// that it is kept.
import { useState } from 'react';
import { ApiError, sayChangedRecordsWith } from '../api/client';
import type { ChangedRecord } from '../api/types';
import { copy } from '../copy';

/** The person this browser is signed in as, which `meQuery` notes as it reads them. */
let signedIn: string | undefined;

export function rememberSignedIn(userId: string) {
  signedIn = userId;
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
 * The version a dialog's change names (S38d): the record's as the page showed it when the dialog opened, until a change
 * is refused because the record changed since, when it is the version the refusal named, which the dialog says. The
 * dialog keeps what was written, and its next send puts it in place of what is there now. The second of the pair takes
 * a refusal, any other passing it by.
 */
export function useVersionRead(read: number | undefined): [number | undefined, (error: unknown) => void] {
  const [version, setVersion] = useState(read);
  return [
    version,
    (error) => {
      const record = changedRecordOf(error);
      if (record) setVersion(record.version.number);
    },
  ];
}
