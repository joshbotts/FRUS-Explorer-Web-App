// What the browser's tabs tell each other of who is signed in (S39a's follow-up; SPEC, Local accounts). A page someone has been named
// on, or has signed in or out on, says so, and those in the other tabs ask the server who is there, without waiting to be come back to:
// so that a person's sign-out reaches every page of theirs at once, before anyone else can come to one. They take nothing from what
// they are told but that it is time to ask, and that someone else may have been at them since they last were.

const name = 'frus.reader';

/**
 * Where the browser keeps, for its pages in every tab, a count that goes up as someone signs in or out on one of them, and nothing of
 * who. It says so at once, where what a tab tells is on its way still, or reaches no page that the browser has put to sleep.
 */
const signingsKey = 'frus.signings';

/** That count, which says whether anyone has, or has tried to, since it was last read; null where the browser keeps nothing. */
export function signingsInTheBrowser(): string | null {
  try {
    return window.localStorage.getItem(signingsKey);
  } catch {
    return null;
  }
}

export function countSigning(): void {
  try {
    window.localStorage.setItem(signingsKey, String(Number(signingsInTheBrowser() ?? 0) + 1));
  } catch {
    // Then a page goes by what the server and the other tabs say, and by its own tab.
  }
}

let channel: BroadcastChannel | null = null;

/** Tells the browser's other tabs that `reader` is signed in, by their id, or null for no one any more; as the page goes too. */
export function tellTheTabs(reader: string | null): void {
  if (typeof BroadcastChannel === 'undefined') return;
  const to = channel ?? new BroadcastChannel(name);
  to.postMessage(reader);
  // One of a page that listens no longer, as when it is on its way out.
  if (to !== channel) to.close();
}

/**
 * Calls `told` of what another tab says of who is signed in, until what this gives is called. It isn't told while the browser keeps
 * the page whole for Back and Forward, which one that is listening may keep it from doing.
 */
export function hearTheTabs(told: (reader: string | null) => void): () => void {
  if (typeof BroadcastChannel === 'undefined') return () => {};
  const listens = () => {
    channel ??= new BroadcastChannel(name);
    channel.onmessage = ({ data }: MessageEvent<string | null>) => told(data);
  };
  const stops = () => {
    channel?.close();
    channel = null;
  };
  listens();
  window.addEventListener('pagehide', stops);
  window.addEventListener('pageshow', listens);
  return () => {
    window.removeEventListener('pagehide', stops);
    window.removeEventListener('pageshow', listens);
    stops();
  };
}
