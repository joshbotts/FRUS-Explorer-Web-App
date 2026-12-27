// Whose page this is (S39a's follow-up; SPEC, Local accounts). A browser has one session, which every one of its tabs sends, so
// someone may sign in, in one tab, while another person's page is still open in the next. A page is one person's for as long as
// it lives, whoever the server first says is reading, and another person's is another page, which the browser loads
// (`shell/leaving.ts`), as another space's is. So where people sign in, each request says whose page it comes from, once that is
// known, and the server refuses one whose reader isn't the person signed in (`PageReaderResolver`): the page is shown no one
// else's records, and nothing written on it is saved as theirs. A page left before the server had said whose it was is no one's.
// And what the tab keeps for its session, from which its next page starts, says whose it is. A server with no sign-in has one
// reader, and nothing here is asked of it or kept for it.
import { chose, chosenKey, disown, disownTheLast, noteLeftByAnyone, noteReaderIsAway, noteReaderIsThere, noteWhoChose, theLast, wasPassedOn } from './addresses';
import { signingsInTheBrowser, tellTheTabs } from './otherTabs';

/** The header a request names its page's reader in (`PageReaderResolver.header`). */
export const readerHeader = 'X-FRUS-Reader';

/** Where the tab keeps whose its things are. */
const mark = 'frus.reader';
/** And who last read in it, where they left nothing there: whoever comes next may find the address they had it at. */
const last = 'frus.lastReader';
/** Where one page tells the next, in the same tab, that it was loaded anew in its place (`leaving.ts`'s `loadAnew`). */
const anew = 'frus.loadedAnew';

/** Whether the tab keeps anything of the app's but what says whose it is. */
const holds = (tab: Storage) =>
  Array.from({ length: tab.length }, (_, index) => tab.key(index) ?? '').some((name) => name.startsWith('frus.') && ![mark, last, chosenKey].includes(name));

/** What the tab kept for this page of anything the app keeps there, by whose it is, null where that isn't said; null for nothing. */
interface Kept {
  by: string | null;
}

/** Read before any module takes up what the tab kept for it, as each does when it is first loaded; and where that is nothing, nothing is anyone's. */
const [kept, lastReader, inPlace] = ((): [Kept | null, string | null, boolean] => {
  try {
    const { sessionStorage } = window;
    const inPlace = sessionStorage.getItem(anew) !== null;
    sessionStorage.removeItem(anew);
    const by = sessionStorage.getItem(mark);
    const held = holds(sessionStorage);
    // What is kept from here on, before anyone is known to be reading, isn't to be taken for theirs.
    if (!held && by !== null) {
      sessionStorage.removeItem(mark);
      sessionStorage.setItem(last, by);
    }
    return [held ? { by } : null, by ?? sessionStorage.getItem(last), inPlace];
  } catch {
    // A browser that keeps nothing for the tab.
    return [null, null, false];
  }
})();

/** Whether this page took the place of the tab's last one, another person's or no one's, and so starts at its heading, as a new screen does. */
export const openedAnew = inPlace;

/** Has the tab tell its next page that it takes this one's place. */
export function noteLoadedAnew(): void {
  try {
    window.sessionStorage.setItem(anew, 'true');
  } catch {
    // Then the next page opens as any other does.
  }
}

/** What the tab says of whose it is, which a later page of its may have it say otherwise. */
function tabSays(): string {
  try {
    return JSON.stringify([mark, last].map((name) => window.sessionStorage.getItem(name)));
  } catch {
    return '';
  }
}

/** What is known of the page's reader, in one place, which a unit test, as another page, has forgotten (`test/setup.ts`). */
interface Known {
  reader: string | null;
  /** Who is signed in at the browser, by their id, as the server last said since the reader was named: null for no one, undefined where it said no more than that they are another. */
  there: string | null | undefined;
  /** And as the browser's other tabs last said. */
  said: string | null;
  /** The browser's count of who has signed in and out, with an account, as the page last looked. */
  signings: string | null;
  /** Whether what the server last said of who is there still holds: the page hasn't been come back to since, and the server has answered all it asked. */
  sure: boolean;
  /** This stay at the page, from when it is come to until it is left, or null while it is: what is asked in one says nothing of who is there in the next. */
  stay: object | null;
  /** How many times either has changed, or may have. */
  turns: number;
  kept: Kept | null;
  /** Who last read in the tab: before this page, and then on it. */
  lastReader: string | null;
  /** What the tab says of that, as this page last had it. */
  tab: string;
  leftUnnamed: boolean;
  auth: string | null;
}
const unknown: Known = { reader: null, there: null, said: null, signings: null, sure: false, stay: null, turns: 0, kept: null, lastReader: null, tab: '', leftUnnamed: false, auth: null };
const page: Known = { ...unknown, signings: signingsInTheBrowser(), stay: {}, kept, lastReader, tab: tabSays() };
const listeners = new Set<() => void>();

/** Notes how people sign in to the server, with an account of its own or through a proxy, or that none do, as it says before anything else. */
export function noteAuth(auth: string): void {
  page.auth = auth;
}

/** Whether people sign in to the server, once it has said so. */
export function signsIn(): boolean {
  return page.auth !== null && page.auth !== 'none';
}

/** Whether they do with accounts of the server's own, once it has said so: no one else then answers for who is signed in. */
export function hasAccounts(): boolean {
  return page.auth === 'local';
}

/** Whose page this is, by their id: null until the server has said who is reading, and always where no one signs in. */
export function pageReader(): string | null {
  return page.reader;
}

/** Whether the tab kept something for this page, which may be someone else's, and nobody has been told yet to be reading. */
export function keptForSomeone(): boolean {
  return page.reader === null && page.kept !== null;
}

/**
 * Whether the page, with what the tab kept for it, is `userId`'s to see: it is no one else's. `null` is for no one signed in, where
 * a proxy lets the corpus be read by anyone, who may see what the tab kept for no one. `left` says whether the page had been left
 * with no reader known (`leftUnnamed`) when the server was asked who is there.
 */
export function mayBeReadBy(userId: string | null, left = page.leftUnnamed): boolean {
  if (page.reader !== null) return page.reader === userId;
  if (userId !== null && left) return false;
  return page.kept === null || page.kept.by === userId;
}

/** Whether the tab is `userId`'s, with whatever it kept for this page. */
export function tabIsOf(userId: string): boolean {
  return page.lastReader === userId && (page.kept === null || page.kept.by === userId);
}

/**
 * Who last read in the tab, as a later page of its may have said since this one was left; or null for no one it still says so of, or
 * where it keeps something and not whose, as a page does on which no one was named, so that it may be anyone's.
 */
export function lastInTheTab(): string | null {
  try {
    const { sessionStorage } = window;
    return sessionStorage.getItem(mark) ?? (holds(sessionStorage) ? null : sessionStorage.getItem(last));
  } catch {
    return page.reader;
  }
}

/**
 * Has the tab keep `value`, as JSON has it, under `key`, which begins `frus.`, for its session: what its next page starts from. But not
 * once the tab is another page's, as while one brought back has yet to be told who is there, nor once this one's reader has signed out.
 */
export function keepInTheTab(key: string, value: unknown): void {
  if (tabSays() !== page.tab) return;
  try {
    window.sessionStorage.setItem(key, JSON.stringify(value));
  } catch {
    // A browser that keeps nothing for the tab: this page alone holds it.
  }
}

/** Whether anyone has read in the tab, on this page or before it, as far as the tab says: it may have kept something and not whose. */
export function tabHasHadAReader(): boolean {
  return page.lastReader !== null || page.kept !== null || wasPassedOn();
}

/** Whether the page has been left with no reader known: whoever the server names, asked since, may not be who left it. */
export function leftUnnamed(): boolean {
  return page.leftUnnamed;
}

/**
 * Notes that the page is left, which counts while the server has yet to say who is reading it. In a tab that has had a reader, who may
 * be named in it next, what was gone to on it isn't theirs then, as far as is known.
 */
export function noteLeft(): void {
  if (page.reader !== null) return;
  page.leftUnnamed = true;
  if (page.lastReader !== null) noteLeftByAnyone();
}

/**
 * Notes that `userId` is reading, where people sign in, as the server says: the first who may read the page is its reader. `left`
 * is `mayBeReadBy`'s: an answer to what was asked before the page was left names who was there, whenever it comes.
 */
export function noteReader(userId: string, left?: boolean): void {
  if (!mayBeReadBy(userId, left)) return;
  if (page.reader === null) {
    noteWhoChose(page.lastReader === userId || (page.lastReader === null && (openedAnew || !wasPassedOn())));
    Object.assign(page, { there: userId, said: userId, signings: signingsInTheBrowser(), sure: true });
    tellTheTabs(userId);
  }
  Object.assign(page, { reader: userId, lastReader: userId, leftUnnamed: false });
  try {
    window.sessionStorage.setItem(mark, userId);
    window.sessionStorage.removeItem(last);
  } catch {
    // Nor is anything kept that would need it.
  }
  page.tab = tabSays();
}

/** Who is signed in at the browser, by their id, as the server last said, or null for no one; undefined for someone else whom it didn't name. */
export function lastSaidToBeThere(): string | null | undefined {
  return page.there;
}

/** Whether the server last said that someone other than the page's reader is signed in. */
export function someoneElseReads(): boolean {
  return page.reader !== null && page.there !== null && page.there !== page.reader;
}

/** Whether the server last said that its reader is signed in no more, nor anyone else, so that whoever is at the page may be anyone. */
export function noOneReads(): boolean {
  return page.reader !== null && page.there === null;
}

/** What is told of each time its reader has gone or come back, or may have, once what says so is done. */
const toldOfTurns = new Set<() => void>();

function noteTurn(): void {
  page.turns += 1;
  queueMicrotask(() => {
    for (const tell of [...toldOfTurns]) tell();
  });
}

/** Calls `told` each time `readersTurns` counts another, until what this gives is called. */
export function onReadersTurn(told: () => void): () => void {
  toldOfTurns.add(told);
  return () => void toldOfTurns.delete(told);
}

function noteThere(there: Known['there']): void {
  lookAtTheCount();
  page.sure = true;
  const before = someoneElseReads();
  if (page.there !== there) {
    page.there = there;
    noteTurn();
  }
  const now = someoneElseReads();
  if (there !== null && there === page.reader) noteReaderIsThere();
  else noteReaderIsAway();
  if (before !== now) for (const listener of [...listeners]) listener();
}

/** Notes that `userId` is signed in now, as the server says. */
export function noteWhoIsThere(userId: string): void {
  noteThere(userId);
}

/** Notes that someone other than the page's reader is, as a refusal says, which doesn't say who. */
export function noteSomeoneElse(): void {
  noteThere(someoneElseReads() ? page.there : undefined);
}

/** Notes that no one is signed in any more, so that whoever is at the page may not be its reader; if someone else was, that stands. */
export function noteNoOne(): void {
  if (!someoneElseReads()) noteThere(null);
}

/** Notes that the page is come to, or come back to, by whoever it may be, who may no longer be the one the server last said is signed in. */
export function noteStay(): void {
  page.stay ??= {};
  page.sure = false;
}

/**
 * Notes that it is left, for another window or another tab, or as the browser takes it away; and if anyone has signed in or out at the
 * browser since the page last looked, that it may not have been its reader who was at it, which the tab's next page couldn't tell.
 */
export function noteStayOver(): void {
  lookAtTheCount();
  page.stay = null;
}

/** The stay at the page that this is, or null while it is left. */
export function stayNow(): object | null {
  return page.stay;
}

/**
 * Notes that something is asked of the server at `path`, and gives what is to be called where the server refuses whoever is there, as it
 * does anyone but its reader, or anything else answers, or nothing does: whoever is at the page may not be its reader. And if it has
 * been left by then, nor may whoever left it, as where it is left knowing no better; but with accounts the browser's count says so.
 * Whether the server is ready says nothing of anyone.
 */
export function noteAsked(path: string): () => void {
  if (!path.startsWith('/api/v1/')) return () => {};
  const [stay, goneTo] = [page.stay, theLast()];
  return () => {
    page.sure = false;
    if (hasAccounts() || page.reader === null || (stay !== null && stay === page.stay)) return;
    noteOthersMayHaveBeen();
    disown(goneTo);
  };
}

/** Whether what the server last said of who is there still holds. */
export function isSureWhoIsThere(): boolean {
  return page.sure;
}

/**
 * Notes that someone may have been at the page since its reader was last known to be there, whom the server hasn't told it of, being
 * out of reach at the time: what was gone to and typed on it since may be theirs.
 */
export function noteOthersMayHaveBeen(): void {
  if (page.reader === null) return;
  noteTurn();
  disownTheLast();
}

/**
 * Notes the same if anyone has signed in or out at the browser since the page last looked. It may be its own reader alone who has, and
 * whom the server says is there now as it did before: but their session had ended then, of which the page may have been told nothing,
 * and whoever was at it had none of theirs.
 */
function lookAtTheCount(): void {
  const now = signingsInTheBrowser();
  if (now === page.signings) return;
  page.signings = now;
  noteOthersMayHaveBeen();
}

/** Notes that `reader` is signed in now, by their id, or no one, as another tab says, where the server's word may never come. */
export function noteSaid(reader: string | null): void {
  if (page.said === reader) return;
  page.said = reader;
  noteOthersMayHaveBeen();
}

/**
 * How many times the page's reader has gone from the browser, or come back to it, or may have, as far as the page has been told. What
 * was typed on it before the last of them may be someone else's (`shell/whoseWords.ts`).
 */
export function readersTurns(): number {
  lookAtTheCount();
  return page.turns;
}

/** Whether the page's reader chose the address `name` names (`addresses.ts`), as far as the page has been told. */
export function readerChose(name: string): boolean {
  lookAtTheCount();
  return chose(name);
}

/** Calls `listener` whenever `someoneElseReads` comes to say otherwise, until what this gives is called. */
export function onSomeoneElse(listener: () => void): () => void {
  listeners.add(listener);
  return () => void listeners.delete(listener);
}

/** Has nothing known of the page's reader, as a page just loaded with nothing kept for it: for a unit test, whose module outlives it. */
export function forgetTheReader(): void {
  const before = someoneElseReads();
  Object.assign(page, unknown, { signings: signingsInTheBrowser(), stay: {}, tab: tabSays() });
  if (before) for (const listener of [...listeners]) listener();
}

/**
 * What a request to `path` says of whose page it comes from: the reader, by their id, percent-encoded, since a header is ASCII.
 * Nothing before they are known, and nothing to sign in or out, which is anyone's to ask.
 */
export function readerHeaders(path: string): Record<string, string> {
  if (page.reader === null || !path.startsWith('/api/v1/') || path.startsWith('/api/v1/auth/')) return {};
  return { [readerHeader]: encodeURIComponent(page.reader) };
}
