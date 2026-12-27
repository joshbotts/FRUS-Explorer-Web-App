// Which addresses in the tab's history its present reader chose (S39a's follow-up; SPEC, Local accounts). The browser keeps every one
// of them through a sign-out, so whoever signs in there next finds the last reader's: the one the page was left at, and those that
// Back and Forward go to. What is run or opened at one of those is no search or visit of theirs. So once the tab has had another
// reader, it keeps which addresses have been chosen since, by the name the router gives each entry of the history, which a reload
// keeps, and nothing of whose the others were. And once a page's reader is no longer the one signed in, or no one is, it keeps which
// addresses are gone to there from then on, and which may have been before the page was told of it. In a tab that has had one reader,
// whom no one else has come between, every address is theirs, and nothing is kept.
import type { RouterHistory } from '@tanstack/react-router';

/** Where the tab keeps the names of those chosen since another reader had it. */
export const chosenKey = 'frus.chosen';

/** The names of the reader's own, chosen since the tab passed to them, or of those that may be another's, where all the rest are theirs. */
type Kept = string[] | { not: string[] };

/** What the tab keeps, or null where every address in it is its reader's. */
function kept(): Kept | null {
  try {
    return JSON.parse(window.sessionStorage.getItem(chosenKey) ?? 'null') as Kept | null;
  } catch {
    // A browser that keeps nothing for the tab.
    return null;
  }
}

function keep(names: Kept): void {
  try {
    window.sessionStorage.setItem(chosenKey, JSON.stringify(names));
  } catch {
    // Then each is taken for theirs who is there, as in a tab that has had one reader.
  }
}

/** Whether the page was opened at an address of its own, as by a link, and not at one its tab had been at, by a reload, Back or Forward. */
const openedAfresh = typeof window !== 'undefined' && (window.history.state as { __TSR_key?: string } | null)?.__TSR_key === undefined;

/**
 * What is known on this page: the address it is `at`; whether anyone has `goneOn` to another on it, and the `last` of those they chose,
 * since the server last said that its reader is there; those whose visit or search the server has `taken`, for their history; the one it
 * was `opened` at; and whether its reader is `away`, no one being signed in, or someone else. Each has another name as well once it is
 * written anew in its place.
 */
const page = { at: '', path: '', goneOn: false, last: new Set<string>(), taken: new Set<string>(), opened: new Set<string>(), away: false };

function choose(name: string): void {
  page.goneOn = true;
  if (page.away) {
    disown([name]);
    return;
  }
  page.last.add(name);
  const names = kept();
  if (Array.isArray(names)) keep([...new Set([...names, name])]);
  else if (names) keep({ not: names.not.filter((each) => each !== name) });
}

/** Keeps that `these`, chosen on the page, may be someone else's than its reader's, but for those the server has taken for them. */
export function disown(these: string[]): void {
  const others = these.filter((each) => !page.taken.has(each));
  if (others.length === 0) return;
  const names = kept();
  keep(Array.isArray(names) ? names.filter((each) => !others.includes(each)) : { not: [...new Set([...(names?.not ?? []), ...others])] });
}

/** Notes that the address the page is at has another name, `to`, by which it is whose it was by the one it had. */
function renamed(from: string, to: string): void {
  for (const names of [page.last, page.taken, page.opened]) if (names.has(from)) names.add(to);
  const names = kept();
  if (Array.isArray(names) && names.includes(from)) keep([...names, to]);
  else if (names && !Array.isArray(names) && names.not.includes(from)) keep({ not: [...names.not, to] });
}

/**
 * Whether the reader chose the address they come to from the one at `path`, by `action`: the next, or the one that takes the place of
 * the last, as the document before or after it does. The same screen's address is written anew in its place, as a panel opens or by
 * the app itself, and is whose it was; and Back and Forward go to what is there already.
 */
export function chosenBy(action: { type: string }, path: string, to: { pathname: string }): boolean {
  return action.type === 'PUSH' || (action.type === 'REPLACE' && to.pathname !== path);
}

/** Notes each address the page comes to, by the router's `history`, for as long as it is open. */
export function followAddresses(history: RouterHistory): void {
  const name = () => history.location.state.__TSR_key ?? '';
  Object.assign(page, { at: name(), path: history.location.pathname });
  page.opened.add(page.at);
  history.subscribe(({ location, action }) => {
    const before = { at: page.at, path: page.path };
    Object.assign(page, { at: name(), path: location.pathname });
    if (chosenBy(action, before.path, location)) choose(page.at);
    else if (action.type === 'REPLACE') renamed(before.at, page.at);
  });
}

/** The address the page is at, by its name: what is run or opened there is to be recorded only if its reader `chose` it, once they are known. */
export function addressNow(): string {
  return page.at;
}

/** Whether the page's reader chose the address `name` names, or no one else has been at the tab. */
export function chose(name: string): boolean {
  const names = kept();
  if (names === null) return true;
  return Array.isArray(names) ? names.includes(name) : !names.not.includes(name);
}

/** Notes that the address the page is at, which this gives, is theirs who are there, whoever left it: they have asked for what is at it themselves. */
export function chooseThisOne(): string {
  choose(page.at);
  return page.at;
}

/**
 * Notes that the page's reader is known, and whether the tab was `theirs`, or no one's, before: whose the address it was opened at is,
 * if its tab hadn't been at that already. What was gone to on it by then, with no one said not to be signed in, is theirs, though it has
 * been left since they were asked after.
 */
export function noteWhoChose(theirs: boolean): void {
  page.away = false;
  if (theirs) [...page.last, ...(openedAfresh ? page.opened : [])].forEach(choose);
  else keep(theLast());
  noteReaderIsThere();
}

/** Notes that the page is left before anyone was known to be reading it, in a tab that has had a reader: nothing says that it was they who went on in it. */
export function noteLeftByAnyone(): void {
  disown([...page.last, ...(openedAfresh ? page.opened : [])]);
  page.away = true;
}

/** Notes that the server says the page's reader is there: what was chosen there until now is theirs, whoever comes to it next. */
export function noteReaderIsThere(): void {
  page.away = false;
  page.last.clear();
}

/** Those chosen since then, which are its reader's only if no one else has been at it. */
export function theLast(): string[] {
  return [...page.last];
}

/** Notes that someone else may have been: what was chosen since the reader was last known to be there may be theirs, and isn't its reader's. */
export function disownTheLast(): void {
  disown(theLast());
  page.last.clear();
}

/**
 * Notes that someone else is there instead, or that no one is signed in, so that anyone may be: nor is what is chosen from now on, until
 * its reader is back.
 */
export function noteReaderIsAway(): void {
  disownTheLast();
  page.away = true;
}

/** Notes that the server has put what is at the address `name` names in the reader's history, so that it is theirs whoever has been at the page. */
export function noteTaken(name: string): void {
  page.taken.add(name);
}

/** Has the tab pass to whoever is next in it, who has chosen none of its addresses but `chosen`. */
export function passOn(chosen: string[] = []): void {
  keep(chosen);
}

/** Whether the tab has passed from one reader to the next. */
export function wasPassedOn(): boolean {
  return Array.isArray(kept());
}

/** Whether the page is where it was opened, as by a link, in a tab of its own, and no one has gone on from there. */
export function justOpened(): boolean {
  return openedAfresh && !page.goneOn;
}

/** Has nothing known of the addresses, as on a page just loaded: for a unit test, whose module outlives it. */
export function forgetAddresses(): void {
  for (const names of [page.last, page.taken, page.opened]) names.clear();
  Object.assign(page, { goneOn: false, away: false });
}
