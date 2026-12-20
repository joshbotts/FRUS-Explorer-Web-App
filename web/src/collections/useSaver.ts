// A field that saves as it is typed, as the app's editor commits each field from its binding: the
// newest value goes a moment after the typing stops, or at once when the field is left, and a value
// is sent only after the one before it is answered, so the newest is what the server keeps. A
// refusal is said, and the field keeps what was typed, which the next keystroke or a leave sends
// again. One refused because the record changed after the page read it (S38d) says who changed it and
// when, and waits for the reader: a leave sends nothing, and the next keystroke sends it again, from
// the record as the page shows it by then, which the field's owner shows beside what was typed.
import { useEffect, useEffectEvent, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import { copy } from '../copy';
import { changedRecordOf } from '../shell/recordChanged';

/** How long the typing pauses before the field saves, in milliseconds. */
export const saveDelay = 500;

export function useSaver<T>(save: (value: T) => Promise<unknown>): {
  /** A new value: saved after the pause. */
  change: (value: T) => void;
  /** Saves the value waiting, now: the field was left. */
  flush: () => void;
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
  const timer = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
  const [pending, setPending] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [stale, setStale] = useState(false);
  // The newest save, which a send made after the typing stops calls.
  const latest = useRef(save);
  useEffect(() => {
    latest.current = save;
  });

  async function send() {
    clearTimeout(timer.current);
    if (sending.current || !waiting.current || heldBack.current) return;
    const { value } = waiting.current;
    waiting.current = null;
    sending.current = true;
    let refused = false;
    try {
      await latest.current(value);
      setFailure(null);
      setStale(false);
    } catch (error) {
      refused = true;
      const record = changedRecordOf(error);
      // Changed since the page read it: held until the reader types again, having been shown what is there now.
      heldBack.current = record !== null;
      setStale(record !== null);
      setFailure(record ? `${errorMessage(error)} ${copy.recordChanged.keptTyped}` : errorMessage(error));
      // Kept to be sent again, by the next keystroke, which replaces it, or a leave; never at once.
      waiting.current ??= { value };
    } finally {
      sending.current = false;
      if (waiting.current && !refused) void send();
      // Pending while a value waits, so the field keeps what was typed and not the server's.
      else if (!waiting.current) setPending(false);
    }
  }

  // A field that goes, its row deleted or its dialog closed, sends what it was given.
  const leave = useEffectEvent(() => {
    if (waiting.current) void send();
  });
  useEffect(() => () => leave(), []);

  return {
    change: (value: T) => {
      waiting.current = { value };
      heldBack.current = false;
      setPending(true);
      clearTimeout(timer.current);
      timer.current = setTimeout(() => void send(), saveDelay);
    },
    flush: () => void send(),
    pending,
    failure,
    stale,
  };
}
