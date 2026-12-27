// What a page keeps for the session in its own memory alone, as Search's checklist and the lists Search Within holds, and which
// goes with the page as a reload ends it. Another space is another page (PLAN's S39a), and choosing one is no reload to the
// reader, so the tab keeps such things, each space's by itself, from when they choose another in the switcher until its page has
// the tab again. They are one person's: once the server says that someone else is reading, the page holds none of them.
import { spaceKey } from '../api/base';

interface Memory {
  /** What the page holds, as JSON has it, or undefined for nothing. */
  held: () => unknown;
  /** Has the page hold nothing. */
  empty: () => void;
}

/** What the page keeps so, by the name the tab keeps it under. */
const memories = new Map<string, Memory>();
/** Whose the page's memory is: whoever's the tab kept, until the server has said who is reading. */
let reader: string | null = null;

/**
 * What the page's space held under `name` as its reader left it from the switcher, or null for nothing, for a page that starts
 * from it; with `held`, which gives what this page holds for the next, and `empty`, which has it hold nothing. It is given once,
 * so a reload has none.
 */
export function keptOverASwitch(name: string, held: () => unknown, empty: () => void): unknown {
  const key = spaceKey(name);
  memories.set(key, { held, empty });
  try {
    const kept = JSON.parse(window.sessionStorage.getItem(key) ?? 'null') as { reader: string | null; held: unknown } | null;
    window.sessionStorage.removeItem(key);
    if (kept === null || (reader !== null && reader !== kept.reader)) return null;
    reader = kept.reader;
    return kept.held;
  } catch {
    // A browser that keeps nothing for the tab: what the page holds goes with it.
    return null;
  }
}

/**
 * Notes who is reading, as the server says: what someone else left in the tab for this page, or held on it as they signed out,
 * goes. What they left there for another space's page, that page doesn't take up.
 */
export function readBy(userId: string): void {
  if (reader !== null && reader !== userId) for (const { empty } of memories.values()) empty();
  reader = userId;
}

/** Has the page hold nothing it kept so: the team it stands in is its reader's no longer (S39c). */
export function forgetMemories(): void {
  for (const { empty } of memories.values()) empty();
}

/** Has the tab keep what the page holds, as the reader leaves it for another space's. */
export function keepMemories(): void {
  for (const [key, { held }] of memories) {
    try {
      const now = held();
      if (now === undefined) window.sessionStorage.removeItem(key);
      else window.sessionStorage.setItem(key, JSON.stringify({ reader, held: now }));
    } catch {
      // As above.
    }
  }
}

/** Has the tab keep it no more, the page having come back with what it held. */
export function dropMemories(): void {
  for (const key of memories.keys()) {
    try {
      window.sessionStorage.removeItem(key);
    } catch {
      // As above.
    }
  }
}
