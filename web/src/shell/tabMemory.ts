// What a page keeps for the session in its own memory alone, as Search's checklist and the lists Search Within holds, and which
// goes with the page as a reload ends it. Another space is another page (PLAN's S39a), and choosing one is no reload to the
// reader, so the tab keeps such things, each space's by itself, from when they choose another in the switcher until its page has
// the tab again.
import { spaceKey } from '../api/base';

/** What the page keeps so, by the name the tab keeps it under: each gives what it holds, or undefined for nothing. */
const memories = new Map<string, () => unknown>();

/**
 * What the page's space held under `name` as the reader left it from the switcher, or null for nothing, for a page that starts
 * from it; and `held`, which gives what this page holds, as JSON has it, for the next. It is given once, so a reload has none.
 */
export function keptOverASwitch(name: string, held: () => unknown): unknown {
  const key = spaceKey(name);
  memories.set(key, held);
  try {
    const kept = JSON.parse(window.sessionStorage.getItem(key) ?? 'null') as unknown;
    window.sessionStorage.removeItem(key);
    return kept;
  } catch {
    // A browser that keeps nothing for the tab: what the page holds goes with it.
    return null;
  }
}

/** Has the tab keep what the page holds, as the reader leaves it for another space's. */
export function keepMemories(): void {
  for (const [key, held] of memories) {
    try {
      const now = held();
      if (now !== undefined) window.sessionStorage.setItem(key, JSON.stringify(now));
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
