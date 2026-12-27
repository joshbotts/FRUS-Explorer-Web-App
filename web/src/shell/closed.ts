// Whether the team this page stands in is its reader's no longer, as the page has just said (PLAN's S39c). What the page was
// in the middle of ends there: what a field still held is shown to the reader to be copied, and nothing more is asked of the
// team or sent to it, which would refuse it (`request` in api/base.ts); and what was asked of it before, a file it was making or
// a line to be said, and is answered after, is neither saved nor said.
let closed = false;
/** Whether that is because they have left it themselves, and weren't taken out of it. */
let left = false;

/** Whether the page has said that the team is its reader's no longer. */
export function spaceIsClosed(): boolean {
  return closed;
}

/** Notes that it has, until what this gives is called. */
export function closeSpace(): () => void {
  closed = true;
  return () => {
    closed = false;
    left = false;
  };
}

/** Notes that the reader has left the team, which the page is about to say. */
export function noteLeft(): void {
  left = true;
}

/** Whether they have. */
export function hasLeft(): boolean {
  return left;
}

/** What asks the reader, before they leave a page that holds words nothing keeps, whether to leave them; null for no such words. */
let asks: (() => Promise<boolean>) | null = null;

/** Has `ask` asked before Sign Out ends the page, until what this gives is called. */
export function askBeforeLeaving(ask: () => Promise<boolean>): () => void {
  asks = ask;
  return () => {
    if (asks === ask) asks = null;
  };
}

/** Whether the reader may be signed out: nothing on the page would be lost, or they have been asked, and leave it. */
export async function mayLeave(): Promise<boolean> {
  return asks === null || (await asks());
}
