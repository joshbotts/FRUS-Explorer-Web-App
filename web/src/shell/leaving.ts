// The way out of a page to another space's (PLAN's S39a). A page stands in one space for as long as it lives
// (api/base.ts), so another space is another page, which the browser loads, and what this one still holds would go with it:
// words that wait for a pause in the typing, a change or a file the server has yet to answer, words it refused, which the
// field keeps and says so, and what the reader is doing in a dialog. The way out sends the first, waits for the second, and
// stays, once, for any it leaves unsaved, and for a dialog as long as one is open. The browser's own ways out, Back, Forward, a
// reload and a closed tab, wait for nothing: what waits for a pause is sent as the page goes, for the browser to see through,
// and what waits behind a save not yet answered goes with it. And the way back in, where people sign in, since a page's reader may
// have signed out meanwhile, or someone else signed in: a page the browser kept whole shows nothing until it has asked who is
// reading, and one left open, for another window or another tab, reads nothing again until then. A page is its reader's
// (api/reader.ts): for anyone else it is loaded anew, with nothing of theirs, as it is once they have signed out.
import { focusManager, type Query, type QueryClient } from '@tanstack/react-query';
import { useEffect, useEffectEvent } from 'react';
import { disownTheLast } from '../api/addresses';
import { forgetTheTab, isSignedOut, noteSignedOut, sessionQuery, signedOutHere, signings } from '../api/auth';
import { pageSpace, request, requestAsWhoever } from '../api/base';
import { begunSoFar, everythingAnswered, noteGoing, nothingUnderWay, onRefused, onTaken, refusals } from '../api/changes';
import { ApiError } from '../api/client';
import { hearTheTabs, signingsInTheBrowser } from '../api/otherTabs';
import {
  hasAccounts,
  isSureWhoIsThere,
  lastInTheTab,
  lastSaidToBeThere,
  noteLoadedAnew,
  noteNoOne,
  noteOthersMayHaveBeen,
  noteReader,
  noteSaid,
  noteStay,
  noteStayOver,
  noteWhoIsThere,
  onSomeoneElse,
  pageReader,
  someoneElseReads,
  stayNow,
} from '../api/reader';
import { type SpacesAnswer, spacesIn, spacesPath, spacesQuery } from '../api/spaces';
import type { AuthSession, Me } from '../api/types';
import { meQuery } from '../api/userData';
import { dropMemories, keepMemories } from './tabMemory';
import { fieldsGone } from './unsaved';

/** Each field on the page that saves what is typed in it, a moment after the typing stops or as the field is left. */
const fields = new Set<{ send: () => void; refused: () => boolean }>();

/**
 * For a field that saves what is typed in it, a moment after the typing stops or as the field is left: `send`, which sends what
 * waits, if anything does, is called as the field leaves the page, its row deleted or its screen left, and as the page itself is
 * left; and `refused` says, from when the field is told, whether it holds words that no change on its way takes, since the server
 * refused them or they are still to be sent, which the way to another space stays for.
 */
export function useSentOnLeaving(send: () => void, refused: () => boolean): void {
  const sendNow = useEffectEvent(send);
  const isRefused = useEffectEvent(refused);
  useEffect(() => {
    const field = { send: () => sendNow(), refused: () => isRefused() };
    fields.add(field);
    return () => {
      fields.delete(field);
      sendNow();
    };
  }, []);
}

/** What such a field was still to save as it went is tried again with the rest. */
function sendWhatWaits(): void {
  for (const field of [...fields, ...fieldsGone()]) field.send();
}

/** Whether a dialog is open, with what the reader is doing in it. */
export function dialogOpen(): boolean {
  return document.querySelector('dialog[open]') !== null;
}

/** Whether the page itself holds what the reader has yet to finish: words in a field that no change on its way takes, or a dialog. */
export function unfinishedHere(): boolean {
  return dialogOpen() || [...fields].some((field) => field.refused());
}

/** Whether the page would take with it what its reader has yet to finish, or words that a field which has gone was refused. */
const unfinished = (): boolean => unfinishedHere() || fieldsGone().some((field) => field.refused());

/** How often a page that stayed as it was looks whether it is finished, in milliseconds. */
const looking = 250;

/** Calls `then` once nothing on the page is unfinished, which is at once where nothing is, unless what this gives is called first. */
export function onceFinished(then: () => void): () => void {
  if (!unfinishedHere()) {
    then();
    return () => {};
  }
  const timer = setInterval(() => {
    if (unfinishedHere()) return;
    clearInterval(timer);
    then();
  }, looking);
  return () => clearInterval(timer);
}

/** Whether people sign in to the server, so that someone else may be reading by the time a page is brought back. */
function signsPeopleIn(client: QueryClient): boolean {
  return client.getQueryData(sessionQuery.queryKey)?.auth !== 'none';
}

/** Why it isn't told: the server can't say `yet`, being out of reach or not ready; or `never` will, as at an address not its own. */
type Untold = 'yet' | 'never';

/**
 * What the server answers of `path`, or null for no one signed in, or why it isn't told. Asked apart from the page's own
 * queries, which wait for a network where there is none, and may be waiting still for an answer from before the page was left.
 * Once no one is signed in, a proxy that signs people in (SPEC, FRUS_AUTH=header) answers in the server's place, with a page of
 * its own, the way to one or a refusal. Where the server has accounts of its own it says so itself, and whatever else answers, as a
 * page that says it is being worked on, says nothing of it.
 */
async function answerOf<T extends object>(path: string, asks = requestAsWhoever): Promise<T | null | Untold> {
  const another = hasAccounts() ? 'yet' : null;
  try {
    const signal = AbortSignal.timeout(patience.answer);
    const answer = await asks(path, { headers: { Accept: 'application/json' }, redirect: 'manual', signal });
    if (answer.ok) return answer.headers.get('Content-Type')?.includes('json') ? ((await answer.json()) as T) : another;
    const refusal = await ApiError.from(answer);
    if (isSignedOut(refusal)) return null;
    // The server's own refusals have a code.
    if (refusal.code !== undefined) return answer.status < 500 ? 'never' : 'yet';
    return answer.type === 'opaqueredirect' || answer.status === 401 || answer.status === 403 ? another : 'yet';
  } catch {
    // Nothing answers, or not in time.
    return 'yet';
  }
}

/** Who is reading, as the server has it now, or null for no one, or why that isn't told. */
type Reading = { session: AuthSession; me: Me } | null | Untold;

async function whoReads(): Promise<Reading> {
  const session = await answerOf<AuthSession>('/api/v1/auth/session');
  if (session === null || typeof session === 'string') return session;
  if (session.auth === 'local' && !session.signedIn) return null;
  const me = await answerOf<Me>('/api/v1/me');
  return me === null || typeof me === 'string' ? me : { session, me };
}

/**
 * Has a team's page know, before any of it is drawn, whether its reader is still in the team, and in what role (S39c). A server
 * that can't say leaves that to the page's own queries; and an answer from before the page has `goneAgain` may be older than what
 * it has by now.
 */
async function askWhichTeams(client: QueryClient, goneAgain: () => boolean): Promise<void> {
  if (pageSpace === null) return;
  // In the page's reader's name, whose teams it is about, whoever may have signed in by now.
  const answer = await answerOf<SpacesAnswer>(spacesPath, request);
  if (goneAgain() || answer === null || typeof answer === 'string') return;
  client.setQueryData(spacesQuery.queryKey, spacesIn(answer));
  // By the end of which they are the team's no longer, or are as they were.
  await screensTold();
}

/** Draws the page and any dialog on it, or nothing of them, with the focus, the scroll and what is written on it kept. */
function drawn(shown: boolean): void {
  document.documentElement.classList.toggle('undrawn', !shown);
}

/** Whether the page shows nothing, so that nothing on it is to be kept for whoever is there: they may not be its reader. */
export function undrawn(): boolean {
  return document.documentElement.classList.contains('undrawn');
}

/**
 * How long the page waits for the server, in milliseconds: on the way out, at first, and once the reader goes without what it
 * waited for; brought back, before it is drawn with no word of who is reading, and between one asking and the next, there and
 * as its window is come back to; and for an answer of who is, before it is asked again.
 */
const patience = { first: 10_000, again: 2_000, back: 5_000, answer: 30_000 };

/** How many times the page has gone, which tells what was asked before one of them from what was asked since. */
let timesGone = 0;

/** Whether the page is being loaded anew, until it has gone: nothing it is told by then draws it again, or is read on it. */
let givesWay = false;

/** Whether a query's answer is what the reader's teams have, shown in their own space beside what is theirs. */
const ofTeams = ({ meta }: Query) => meta?.ofTeams === true;

/** Until the screens are told of what the queries have come to, which is in a task of its own, queued as they came to it. */
const screensTold = () => new Promise<void>((next) => setTimeout(next));

/**
 * Reads again what the page shows of its reader's teams, which it waits for before any of it is drawn, since they may be in one
 * no longer (S40a). Someone in no team has nothing to wait for. Only the last asking may call for it: one from before the page
 * went again would have this one's reading begun anew, and this one done waiting before it came.
 */
async function readOfTeams(client: QueryClient): Promise<void> {
  // A first reading still on its way as the page was left would answer for this one, with what they were in then.
  void client.cancelQueries({ predicate: ofTeams });
  await client.refetchQueries({ type: 'active', predicate: ofTeams });
  await screensTold();
}

/**
 * Takes that from the page instead, where it is to be drawn before that has been read again: to be asked for `anew` at once, its
 * reader being there, or with the rest, once they are known to be.
 */
async function dropOfTeams(client: QueryClient, anew: boolean): Promise<void> {
  if (anew) void client.resetQueries({ predicate: ofTeams });
  else for (const query of client.getQueryCache().findAll({ predicate: ofTeams })) query.reset();
  await screensTold();
}

/**
 * A page the browser kept whole as it was left, and brings back by Back or Forward, holds what it did then, and someone may
 * have signed out since in another space's, or someone else signed in. So it was left undrawn. Once the same person is known to
 * be reading, everything on it is read again but what never goes out of date, as a pass over the index that the reader asked
 * for, and it is drawn once what it shows of their teams' is there (`readOfTeams`), and a team's page once it is known whether
 * they are in the team (`askWhichTeams`); for anyone else, or no one, it is loaded anew, since nothing on it is theirs, nor is
 * what the tab keeps, which a sign-out in another tab leaves there. A server that can't say leaves it as it was, but without what
 * it showed of their teams' (`dropOfTeams`), and so does one that hasn't said, or hasn't given that, in some seconds; and the page
 * goes on asking who is reading until it is told, or told that it won't be. But where someone has `signedSince` it was left, in or
 * out, on a page of the browser's, or the tab has been another's since, it is shown to no one unless the server says that its reader
 * is there: else it is loaded anew at once, and with no network that is the browser's own page, which says there is none.
 */
async function broughtBack(client: QueryClient, signedSince: boolean): Promise<void> {
  const [time, signed, stay] = [timesGone, signings(), stayNow()];
  const before = client.getQueryData(meQuery.queryKey)?.userId ?? null;
  const anothers = lastInTheTab() !== pageReader();
  // What the way to another space had the tab keep, the page holds itself.
  if (!anothers) dropMemories();
  owed.everything = true;
  // Its reader's again, it lets go before what their teams have goes from it, or a team's own page does, for the focus to go on from there.
  const release = inert();
  // Taken away again first, it is held anew as it comes back, from where the focus was.
  window.addEventListener('pagehide', release, { once: true });
  // Taken away again before it was told, it asks again as it comes back; and one that gives way to the next asks no more.
  const goneAgain = () => givesWay || time !== timesGone;
  // Whether the page is its reader's to see, though the server may yet say otherwise; and whether what their teams have is being read.
  let [theirs, reading] = [!signedSince && !anothers, false];
  const draws = () => {
    drawn(true);
    release();
  };
  const untold = async () => {
    if (goneAgain() || !undrawn()) return;
    if (theirs) {
      release();
      await dropOfTeams(client, reading);
      if (!goneAgain()) draws();
      // What the tab keeps says whose it is, which the next page goes by.
    } else loadAnew({ back: true, keeping: true });
  };
  setTimeout(() => void untold(), patience.back);
  let now = await whoReads();
  while (now === 'yet' && !goneAgain()) {
    await untold();
    await new Promise((next) => setTimeout(next, patience.back));
    if (!goneAgain()) now = await whoReads();
  }
  if (typeof now === 'string') await untold();
  if (goneAgain() || typeof now === 'string') return;
  const who = now?.me.userId ?? null;
  // Someone who has signed in or out on it meanwhile has it hold nothing of its last reader's, whatever is said of them later.
  if (signed === signings()) {
    if (who !== before || (who === null && anothers)) {
      loadAnew({ back: true, keeping: who !== null && who === lastInTheTab() });
      return;
    }
    if (who !== null && anothers) {
      // The tab is its reader's again, with nothing of theirs who have had it since.
      forgetTheTab();
      noteReader(who);
    }
    if (now !== null) {
      theirs = true;
      client.setQueryData(sessionQuery.queryKey, now.session);
      client.setQueryData(meQuery.queryKey, now.me);
      // Left again meanwhile, it asks once more as it is come back to, and reads then.
      if (stay !== stayNow()) await untold();
      else {
        noteWhoIsThere(now.me.userId);
        release();
        reading = owed.everything;
        const ofTheirTeams = reading ? Promise.all([askWhichTeams(client, goneAgain), readOfTeams(client)]) : undefined;
        // The rest at once too, though it isn't waited for.
        readWhatIsOwed(client, (query) => !ofTeams(query));
        await ofTheirTeams;
      }
    }
  }
  if (!goneAgain()) draws();
}

/**
 * What is to be read again once the page's reader is known to be there: what is out of date, the tab having been shown again or the
 * network come back; and everything, the page having been brought back, or someone else having been there.
 */
const owed = { stale: false, everything: false };

function readWhatIsOwed(client: QueryClient, these: (query: Query) => boolean = () => true): void {
  // But not what never goes out of date, as a pass over the index that the reader asked for.
  if (owed.everything) void client.invalidateQueries({ predicate: (query) => (query.options as { staleTime?: unknown }).staleTime !== Infinity && these(query) });
  // And has go on what was to be asked again while the tab was hidden.
  if (owed.stale) readStale();
  Object.assign(owed, { stale: false, everything: false });
}

/** How many times it has been asked who is at a page whose reader is known, and which of them was the last to be told of someone. */
let [questions, told] = [0, 0];

/**
 * Who is signed in now, as `whoReads`, at a page whose reader is known, which notes whether it is anyone else: where it names no one,
 * or isn't told, what was last said stands. Two may be asked at once, as for a file while the window is come back to, and an answer
 * that comes after a later question's says nothing more, since it may be from before someone signed in; nor does one that comes after
 * someone has signed in or out on the page, or one that names its reader, who has left it since and may be there no more.
 */
async function whoIsThere(): Promise<Reading> {
  const [question, signed, stay] = [(questions += 1), signings(), stayNow()];
  const now = await whoReads();
  if (typeof now === 'string' || question <= told || signed !== signings()) return now;
  if (stay !== stayNow() && now?.me.userId === pageReader()) return now;
  told = question;
  if (now === null) noteNoOne();
  else noteWhoIsThere(now.me.userId);
  return now;
}

/**
 * Whether the page's reader is still the person signed in at the browser, as the server has it now: asked before what can't say
 * whose page it is on, as a request can, a file the browser saves from a link or a frame's page. Where no one signs in they are;
 * where no one is signed in, what is asked next is refused by itself; and where the server doesn't say, what it last said stands.
 */
export async function stillTheReader(): Promise<boolean> {
  if (pageReader() === null) return true;
  const now = await whoIsThere();
  return now === null || !someoneElseReads();
}

/**
 * Whether the page's reader is at it, as the server says now, and hasn't left it by then: asked before a record is read again by
 * itself (`readAgain.ts`), since a proxy that passes on nothing of whose page asks would have it answered for whoever is there. Unlike
 * `stillTheReader`, it is no where the server doesn't say. With accounts, the server refuses anyone else by itself.
 */
export async function readerIsHere(): Promise<boolean> {
  const [reader, stay] = [pageReader(), stayNow()];
  if (stay === null || someoneElseReads()) return false;
  if (reader === null || hasAccounts()) return true;
  const now = await whoIsThere();
  return now !== null && typeof now !== 'string' && now.me.userId === reader && stay === stayNow();
}

/** Has TanStack Query read again what is out of date on the page, as it does once the tab is shown again. */
let readStale = () => {};

// It does so at once, by itself, on a page that is no one's, and as the network comes back. On one that is someone's it waits until
// they are known to be there (`watchTheReader`), since it would be answered with the records of whoever is, were a proxy to pass on
// nothing of whose page asks for them.
focusManager.setEventListener((tell) => {
  readStale = () => tell();
  const shown = () => {
    if (pageReader() === null) tell();
  };
  window.addEventListener('visibilitychange', shown);
  return () => window.removeEventListener('visibilitychange', shown);
});

/** What each query asks unless it says otherwise (`main.tsx`): as above. */
export const queryDefaults = { refetchOnReconnect: () => pageReader() === null };

/**
 * Calls `left` as the page is left, for another window or another tab, and `back` as it is come back to, with whether its tab was
 * `shown` again, and not its window alone come back to; until what this gives is called.
 */
export function watchTheWindow(left: () => void, back: (shown: boolean) => void): () => void {
  // Once the focus is where it goes, which may be in a frame of the page's own.
  const goes = () =>
    void setTimeout(() => {
      if (!document.hasFocus()) left();
    });
  const comes = () => back(false);
  // A tab that is hidden is left, wherever on the page the focus was.
  const turns = () => (document.visibilityState === 'hidden' ? left() : back(true));
  window.addEventListener('blur', goes);
  window.addEventListener('focus', comes);
  document.addEventListener('visibilitychange', turns);
  return () => {
    window.removeEventListener('blur', goes);
    window.removeEventListener('focus', comes);
    document.removeEventListener('visibilitychange', turns);
  };
}

/** How long after the reader comes back to the window the page asks who is reading, in milliseconds: the browser tells of it twice. */
const settling = 50;

/**
 * Asks who is reading as the window is come back to, as the network is, and as another tab says that someone has signed in or out
 * there, from when this is called until what it gives is, on a page whose reader has signed in. Someone else may have since, which
 * the page then says (`ReaderChanged.tsx`), reading nothing; and once its reader is the one signed in again, what it was refused
 * meanwhile is read again, when they are at the page. Or its reader may have signed out: with accounts, the sign-in page takes the
 * place of what they left on this one, until they sign in again, but not of what they were in the middle of, which stays for them to
 * go on with, until it is done with. Where the server can't say, the page asks again until it does, and reads nothing.
 */
export function watchTheReader(client: QueryClient): () => void {
  let timer: ReturnType<typeof setTimeout> | undefined;
  /** What stops the page from asking once what is unfinished on it is done with. */
  let waits = () => {};
  /** How many times the page has asked, or has been told to go by nothing it was: what the last is told counts. */
  let asked = 0;
  /** Whether another tab has said that its reader has signed out, which the server may not have heard yet, that tab being closed. */
  let saidOut = false;
  Object.assign(owed, { stale: false, everything: false });
  if (document.visibilityState === 'hidden') noteStayOver();
  /** Has it go by nothing that has been asked, which says nothing of who is there once the page has been left, and ask no more. */
  const stops = () => {
    asked += 1;
    clearTimeout(timer);
    waits();
  };
  const ask = async () => {
    stops();
    if (pageReader() === null) return;
    const [question, signed] = [asked, signings()];
    const now = await whoIsThere();
    // Someone who has signed in or out on the page meanwhile is there, or isn't, whatever this says.
    if (question !== asked || signed !== signings()) return;
    const unheard = saidOut;
    saidOut = false;
    // Whether they are accounts of the server's own may be known from who was reading alone.
    if (now === null && (client.getQueryData(sessionQuery.queryKey) ?? client.getQueryData(meQuery.queryKey))?.auth === 'local') {
      if (!unfinishedHere()) noteSignedOut(client);
      // And its reader is asked after once more then, who may have signed in since in a tab that said nothing of it.
      else {
        waits = onceFinished(() => {
          noteSignedOut(client);
          void ask();
        });
      }
    } else if (someoneElseReads()) {
      // The sign-in page keeps nothing for its last reader to come back to, once what they left on its way, as a long import, is
      // answered.
      if (signedOutHere(client) && nothingUnderWay()) loadAnew();
      else if (signedOutHere(client)) timer = setTimeout(() => void ask(), patience.back);
    } else if (now === 'yet') {
      timer = setTimeout(() => void ask(), patience.back);
    } else {
      if (now !== null && now !== 'never') {
        // The tab, which forgot them if they signed out on the page, is theirs again too, unless it may have been another's meanwhile.
        if (!undrawn()) noteReader(now.me.userId);
        client.setQueryData(sessionQuery.queryKey, now.session);
      }
      if (unheard && now !== null) timer = setTimeout(() => void ask(), patience.again);
      // Whoever is signed in as it is told may not be a moment later, once it is left, and it reads nothing for them. A page that is
      // yet to be drawn waits for some of that first (`broughtBack`).
      if (stayNow() !== null && !undrawn()) readWhatIsOwed(client);
    }
  };
  /**
   * Sends what waits as it is left or goes, being theirs who are leaving; and behind a proxy, notes that what was gone to and typed on it
   * may not be its reader's, unless what the server last said of who is there holds till now, since someone may sign in there of whom no
   * other tab says anything, where with accounts the browser has a count. What is on its way still says so later (`noteAsked`). With no
   * sign-in there is one reader, whose page does nothing more as they go to another window than it ever did.
   */
  const parts = () => {
    if (!signsPeopleIn(client)) return;
    sendWhatWaits();
    noteStayOver();
    if (hasAccounts() || pageReader() === null || isSureWhoIsThere()) return;
    disownTheLast();
    // What was sent just now is on its way first.
    setTimeout(noteOthersMayHaveBeen);
  };
  const leaves = () => {
    parts();
    stops();
  };
  const goes = () => {
    noteGoing(true);
    leaves();
  };
  window.addEventListener('pagehide', goes);
  const unwatch = watchTheWindow(leaves, (shown) => {
    noteStay();
    stops();
    // On a page that is no one's yet, what is out of date is read again at once.
    owed.stale ||= shown && pageReader() !== null;
    timer = setTimeout(() => void ask(), settling);
  });
  const reconnects = () => {
    owed.stale ||= pageReader() !== null;
    void ask();
  };
  window.addEventListener('online', reconnects);
  const unhear = hearTheTabs((reader) => {
    noteSaid(reader);
    saidOut ||= reader === null;
    if (reader !== pageReader() || lastSaidToBeThere() !== reader || signedOutHere(client)) void ask();
  });
  const untold = onSomeoneElse(() => {
    owed.everything ||= someoneElseReads();
    // A refusal, which doesn't say who, may be of what was sent before its reader was back, so whether they are is asked.
    if (lastSaidToBeThere() === undefined) void ask();
  });
  return () => {
    stops();
    unwatch();
    window.removeEventListener('pagehide', goes);
    window.removeEventListener('online', reconnects);
    unhear();
    untold();
  };
}

/**
 * Sends what waits as the browser takes the page away, and has a page it brings back ask again, from when it is called
 * until what it gives is. With no sign-in there is one reader, whose page comes back as it was.
 */
export function watchThePageGo(client: QueryClient): () => void {
  let signedBefore: string | null = null;
  const goes = () => {
    timesGone += 1;
    noteGoing(true);
    sendWhatWaits();
    signedBefore = signingsInTheBrowser();
    if (signsPeopleIn(client)) drawn(false);
  };
  const comes = (event: PageTransitionEvent) => {
    noteGoing(false);
    if (!event.persisted) return;
    noteStay();
    if (signsPeopleIn(client)) void broughtBack(client, signingsInTheBrowser() !== signedBefore);
    else {
      dropMemories();
      drawn(true);
    }
  };
  window.addEventListener('pagehide', goes);
  window.addEventListener('pageshow', comes);
  return () => {
    // One that is asking still asks no more.
    timesGone += 1;
    window.removeEventListener('pagehide', goes);
    window.removeEventListener('pageshow', comes);
  };
}

/** The browser's own moves to a page it loads, in one place, which a unit test's page cannot make. */
export const browser = {
  open: (href: string) => window.location.assign(href),
  reload: () => window.location.reload(),
};

/** How the page is loaded anew. */
interface Anew {
  /** With what the tab keeps, which is theirs who is there. */
  keeping?: boolean;
  /** At an address that whoever is there has chosen on this page, by the name the router gave it, and not the one it was left at. */
  chosen?: string | undefined;
  /** As the browser brought it back, and so from its top, as any page just loaded is, and not from its heading, as one that takes another's place. */
  back?: boolean;
}

/** Has nothing on the page take a key or be read out, nor any dialog on it, until what this gives is called, which gives the focus back, once. */
function inert(): () => void {
  const had = document.activeElement;
  // A dialog over the page is held by none of what holds the page.
  const parts = [document.body, ...document.querySelectorAll('dialog[open]')];
  for (const part of parts) part.toggleAttribute('inert', true);
  let over = false;
  return () => {
    if (over) return;
    over = true;
    for (const part of parts) part.toggleAttribute('inert', false);
    if (had instanceof HTMLElement && had !== document.activeElement) had.focus({ preventScroll: true });
  };
}

/** The addresses that whoever is next has chosen on this page, for as long as the next one is on its way. */
let forTheNext: string[] = [];
/** What stops the last asking for the page to be loaded anew from being made again. */
let settled = () => {};

/**
 * Loads the page anew, for whoever reads next: its reader has signed out, or someone else has signed in. Everything it holds goes
 * with it, so that nothing has to be forgotten by name, and so does what the tab keeps for its session, with what is kept there
 * as a page goes. It shows nothing from here on, so that a note half written has the browser ask no one whether to stay, and
 * nothing on it takes a key or is read out while the next is on its way. Were that stopped, as by the browser's own button, nothing
 * would be left to press, so the page asks for it again, each time after waiting twice as long.
 */
export function loadAnew({ keeping = false, chosen, back = false }: Anew = {}): void {
  givesWay = true;
  drawn(false);
  inert();
  settled();
  if (chosen !== undefined) forTheNext.push(chosen);
  const handOver = () => {
    if (!keeping) forgetTheTab(forTheNext);
    if (!back) noteLoadedAnew();
  };
  handOver();
  let timer: ReturnType<typeof setTimeout>;
  const asks = (wait: number) => {
    browser.reload();
    timer = setTimeout(() => asks(2 * wait), wait);
  };
  const goes = () => {
    clearTimeout(timer);
    handOver();
    forTheNext = [];
    givesWay = false;
  };
  window.addEventListener('pagehide', goes, { once: true });
  settled = () => {
    clearTimeout(timer);
    window.removeEventListener('pagehide', goes);
  };
  asks(patience.first);
}

/** The page last chosen, and the way to it while something is under way. */
let chosen: string;
let leaving: Promise<boolean> | null = null;

/**
 * What the server has refused that nothing on the page holds, as a tag's new place in the list, for as long as no change is made
 * and taken since. A field holds the words it was refused, and says so (`useSentOnLeaving`) as soon as it is told; and what was
 * done in a dialog is the dialog's for as long as it is open.
 */
const lost = new Set<object>();
onRefused(() => {
  const refusal = {};
  lost.add(refusal);
  // Once the field has been told.
  setTimeout(() => {
    if (unfinished()) lost.delete(refusal);
  });
});
onTaken(() => lost.clear());

/**
 * Opens `href`, another space's page, once everything this page has under way is answered; or gives false, and the page stays,
 * where the server refused something, or has yet to answer, or a field holds words it refused before. `anyway`, for a reader
 * told so who asks again, goes all the same, having tried once more: what can't be saved would keep the page for good. A dialog
 * opened in the meantime keeps it either way. Asked again while it waits, it goes to the page last chosen, if at all, since no
 * one has been told anything yet.
 */
export function leaveFor(href: string, anyway = false): Promise<boolean> {
  chosen = href;
  leaving ??= leave(anyway).finally(() => {
    leaving = null;
  });
  return leaving;
}

/** Calls `told` once a page that stayed at `leaveFor` has nothing on its way, unfinished or lost, until what this gives is called. */
export function whenFinished(told: () => void): () => void {
  const timer = setInterval(() => {
    if (nothingUnderWay() && !unfinished() && lost.size === 0) told();
  }, looking);
  return () => clearInterval(timer);
}

/**
 * Sends what waits, and waits for everything under way, for `limit` milliseconds at most: whether the server took all of it.
 */
export async function everythingSaved(limit: number = patience.first): Promise<boolean> {
  const before = refusals();
  const until = Date.now() + limit;
  let begun: number;
  let onItsWay: boolean;
  let answered: boolean;
  // Again for as long as there was something to wait for, on its way already or sent here, since more may have been typed in
  // the meantime.
  do {
    [begun, onItsWay] = [begunSoFar(), !nothingUnderWay()];
    sendWhatWaits();
    answered = await everythingAnswered(until - Date.now());
  } while (answered && refusals() === before && (onItsWay || begunSoFar() !== begun));
  return answered && refusals() === before;
}

async function leave(anyway: boolean): Promise<boolean> {
  // What was refused before the space was chosen has been said, and is not what the page would stay for.
  if (!anyway) lost.clear();
  const saved = await everythingSaved(anyway ? patience.again : patience.first);
  if (dialogOpen() || !((saved && !unfinished()) || anyway)) return false;
  keepMemories();
  browser.open(chosen);
  return true;
}
