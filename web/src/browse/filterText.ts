// The text a list of volumes is narrowed by, kept in the address: Browse's catalogue's, and since PLAN's S42d the graph
// picker's.
import { useState } from 'react';

/**
 * A filter's text, and what to call as it is typed.
 *
 * It is kept here as it is typed, and `write` copies it into the URL in place of the last copy, so a narrowed list survives
 * going to a volume and back, and can be bookmarked, without a history entry per keystroke. The URL catches up a moment after
 * each keystroke, so the values written and not yet seen are remembered: when the URL shows one of them, it is the screen's
 * own; when it shows anything else, as after the header's Browse link or Back, the box takes it.
 */
export function useFilterText(q: string | undefined, write: (q: string | undefined) => void): [string, (typed: string) => void] {
  const [text, setText] = useState(q ?? '');
  const [seen, setSeen] = useState(q);
  const [pending, setPending] = useState<(string | undefined)[]>([]);
  if (q !== seen) {
    setSeen(q);
    const own = pending.indexOf(q);
    if (own >= 0) {
      setPending(pending.slice(own + 1));
    } else {
      setPending([]);
      setText(q ?? '');
    }
  }
  function type(typed: string) {
    const next = typed || undefined;
    setText(typed);
    if (next !== q) setPending((written) => [...written, next]);
    write(next);
  }
  return [text, type];
}
