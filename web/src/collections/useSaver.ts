// A field that saves as it is typed, as the app's editor commits each field from its binding: the
// newest value goes a moment after the typing stops, or at once when the field is left, and a value
// is sent only after the one before it is answered, so the newest is what the server keeps. A
// refusal is said, and the field keeps what was typed, which the next keystroke or a leave sends
// again. Each save names the version of the record the field's text was read from (S38d): the record's
// while the field shows what the record holds, kept while it shows text of its own. One refused because
// the record changed after that says who changed it and when, and waits for the reader: a leave sends
// nothing, and the next keystroke sends it again, from the version the refusal named, the field's owner
// showing what is there now beside what was typed. One that wasn't saved before someone else came to the browser
// waits likewise, since the words may be theirs (S39a's follow-up).
import { useEffect, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { useSentOnLeaving } from '../shell/leaving';
import { changedRecordOf, useVersionRead } from '../shell/recordChanged';
import { refusalOfWords, useWhoseWords } from '../shell/whoseWords';

/** How long the typing pauses before the field saves, in milliseconds. */
export const saveDelay = 500;

export function useSaver<T>(
  save: (value: T, version: number | undefined) => Promise<unknown>,
  /** The record's version as the page holds it, and whether the field shows what the record holds. */
  field?: { version: number | undefined; shown: boolean },
): {
  /** A new value: saved after the pause. */
  change: (value: T) => void;
  /** Saves the value waiting, now: the field was left. */
  flush: () => void;
  /** Whether the value waiting may be someone else's, so that it stays until whoever is there types in the field or asks for it. */
  inDoubt: () => boolean;
  /** Whether a value is waiting or being sent. */
  pending: boolean;
  failure: string | null;
  /** Whether the value waiting was refused because the record changed after the page read it, which the field shows. */
  stale: boolean;
} {
  const waiting = useRef<{ value: T } | null>(null);
  const sending = useRef(false);
  // After a refusal because the record had changed: what was typed waits for the reader's next keystroke.
  const heldBack = useRef(false);
  const whose = useWhoseWords();
  const timer = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
  const [pending, setPending] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [stale, setStale] = useState(false);
  const [read, noteRefusal] = useVersionRead(field?.version, field?.shown ?? false);
  // The newest save, which a send made after the typing stops calls, and the version it names.
  const latest = useRef(save);
  const readNow = useRef(read);
  useEffect(() => {
    latest.current = save;
    readNow.current = read;
  });
  // Whether the field is still on the page: one gone before its save was refused says so through the page's announcer.
  const shown = useRef(true);
  useEffect(() => {
    shown.current = true;
    return () => {
      shown.current = false;
    };
  }, []);

  async function send() {
    clearTimeout(timer.current);
    if (sending.current || !waiting.current || heldBack.current) return;
    if (whose.inDoubt()) {
      setFailure(copy.whosePage.keptTyped);
      return;
    }
    const { value } = waiting.current;
    waiting.current = null;
    sending.current = true;
    let refused = false;
    try {
      await latest.current(value, readNow.current);
      setFailure(null);
      setStale(false);
    } catch (error) {
      refused = true;
      const record = changedRecordOf(error);
      if (record && field) noteRefusal(error);
      // Changed since the page read it: held until the reader types again, having been shown what is there now.
      heldBack.current = record !== null;
      setStale(record !== null);
      setFailure(record ? `${errorMessage(error)} ${copy.recordChanged.keptTyped}` : refusalOfWords(error));
      if (!shown.current) announce(errorMessage(error));
      // Kept to be sent again, by the next keystroke, which replaces it, or a leave; never at once.
      waiting.current ??= { value };
    } finally {
      sending.current = false;
      if (waiting.current && !refused) void send();
      // Pending while a value waits, so the field keeps what was typed and not the server's.
      else if (!waiting.current) setPending(false);
    }
  }

  // A field that goes, its row deleted, its dialog closed or its page left, sends what it was given.
  useSentOnLeaving(
    () => {
      if (waiting.current) void send();
    },
    () => waiting.current !== null,
  );

  return {
    change: (value: T) => {
      waiting.current = { value };
      heldBack.current = false;
      whose.claim();
      setPending(true);
      clearTimeout(timer.current);
      timer.current = setTimeout(() => void send(), saveDelay);
    },
    flush: () => void send(),
    inDoubt: () => waiting.current !== null && whose.inDoubt(),
    pending,
    failure,
    stale,
  };
}
