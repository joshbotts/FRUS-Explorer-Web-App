// The way out of a page to another space's (PLAN's S39a). A page stands in one space for as long as it lives
// (api/base.ts), so another space is another page, which the browser loads, and what this one still holds would go with it:
// words that wait for a pause in the typing, a change or a file the server has yet to answer, words it refused, which the
// field keeps and says so, and what the reader is doing in a dialog. The way out sends the first, waits for the second, and
// stays, once, for any it leaves unsaved, and for a dialog as long as one is open. The browser's own ways out, Back, Forward, a
// reload and a closed tab, wait for nothing: what waits for a pause is sent as the page goes, for the browser to see through,
// and what waits behind a save not yet answered goes with it. And the way back in, to a page the browser kept whole, which
// shows nothing until it has asked who is reading, where people sign in.
import type { Query, QueryClient } from '@tanstack/react-query';
import { useEffect, useEffectEvent } from 'react';
import { forgetTheTab, isSignedOut, sessionQuery, signings } from '../api/auth';
import { pageSpace, request } from '../api/base';
import { begunSoFar, everythingAnswered, noteGoing, nothingUnderWay, onRefused, onTaken, refusals } from '../api/changes';
import { ApiError } from '../api/client';
import { type SpacesAnswer, spacesPath, spacesQuery, teamsIn } from '../api/spaces';
import type { AuthSession, Me } from '../api/types';
import { meQuery } from '../api/userData';
import { dropMemories, keepMemories } from './tabMemory';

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

function sendWhatWaits(): void {
  for (const field of [...fields]) field.send();
}

/** Whether a dialog is open, with what the reader is doing in it. */
export function dialogOpen(): boolean {
  return document.querySelector('dialog[open]') !== null;
}

/** Whether the page itself holds what the reader has yet to finish: words in a field that no change on its way takes, or a dialog. */
export function unfinishedHere(): boolean {
  return dialogOpen() || [...fields].some((field) => field.refused());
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
 * its own, the way to one or a refusal.
 */
async function answerOf<T extends object>(path: string): Promise<T | null | Untold> {
  try {
    const answer = await request(path, { headers: { Accept: 'application/json' }, redirect: 'manual' });
    if (answer.ok) return answer.headers.get('Content-Type')?.includes('json') ? ((await answer.json()) as T) : null;
    const refusal = await ApiError.from(answer);
    if (isSignedOut(refusal)) return null;
    // The server's own refusals have a code.
    if (refusal.code !== undefined) return answer.status < 500 ? 'never' : 'yet';
    return answer.type === 'opaqueredirect' || answer.status === 401 || answer.status === 403 ? null : 'yet';
  } catch {
    // Nothing answers.
    return 'yet';
  }
}

/** Who is reading, as the server has it now, or null for no one, or why that isn't told. */
async function whoReads(): Promise<{ session: AuthSession; me: Me } | null | Untold> {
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
  const answer = await answerOf<SpacesAnswer>(spacesPath);
  if (goneAgain() || answer === null || typeof answer === 'string') return;
  client.setQueryData(spacesQuery.queryKey, teamsIn(answer));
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
 * waited for; and brought back, before it is drawn with no word of who is reading, and between one asking and the next.
 */
const patience = { first: 10_000, again: 2_000, back: 5_000 };

/** How many times the page has gone, which tells what was asked before one of them from what was asked since. */
let timesGone = 0;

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

/** Takes that from the page instead, to be read anew, where the page is to be drawn before it has been read again. */
async function dropOfTeams(client: QueryClient): Promise<void> {
  void client.resetQueries({ predicate: ofTeams });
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
 * goes on asking who is reading until it is told, or told that it won't be.
 */
async function broughtBack(client: QueryClient): Promise<void> {
  const [time, signed] = [timesGone, signings()];
  const before = client.getQueryData(meQuery.queryKey)?.userId ?? null;
  // Taken away again before it was told, it asks again as it comes back.
  const goneAgain = () => time !== timesGone;
  // Someone who signs in or out on it meanwhile has it hold nothing of its last reader's, whatever is said of them later.
  const signedSince = () => signed !== signings();
  // Whether that has been settled, and the page drawn for good or loaded anew.
  let over = false;
  const asLeft = async () => {
    if (goneAgain() || !undrawn()) return;
    await dropOfTeams(client);
    if (!over && !goneAgain()) drawn(true);
  };
  const late = setTimeout(() => void asLeft(), patience.back);
  let now = await whoReads();
  while (now === 'yet' && !goneAgain()) {
    await asLeft();
    await new Promise((next) => setTimeout(next, patience.back));
    if (!goneAgain()) now = await whoReads();
  }
  if (now !== null && typeof now !== 'string' && now.me.userId === before && !goneAgain() && !signedSince()) {
    client.setQueryData(sessionQuery.queryKey, now.session);
    client.setQueryData(meQuery.queryKey, now.me);
    const theirs = Promise.all([askWhichTeams(client, goneAgain), readOfTeams(client)]);
    // The rest at once too, though it isn't waited for.
    void client.invalidateQueries({ predicate: (query) => (query.options as { staleTime?: unknown }).staleTime !== Infinity && !ofTeams(query) });
    await theirs;
  } else if (now === 'never') {
    await asLeft();
  }
  over = true;
  clearTimeout(late);
  if (goneAgain()) return;
  const anew = typeof now !== 'string' && !signedSince() && (now?.me.userId ?? null) !== before;
  drawn(!anew);
  if (anew) {
    forgetTheTab();
    browser.reload();
  }
}

/**
 * Sends what waits as the browser takes the page away, and has a page it brings back ask again, from when it is called
 * until what it gives is. With no sign-in there is one reader, whose page comes back as it was.
 */
export function watchThePageGo(client: QueryClient): () => void {
  const goes = () => {
    timesGone += 1;
    noteGoing(true);
    sendWhatWaits();
    if (signsPeopleIn(client)) drawn(false);
  };
  const comes = (event: PageTransitionEvent) => {
    noteGoing(false);
    if (!event.persisted) return;
    dropMemories();
    if (signsPeopleIn(client)) void broughtBack(client);
    else drawn(true);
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

/** The page last chosen, and the way to it while something is under way. */
let chosen: string;
let leaving: Promise<boolean> | null = null;

/** How often a page that stayed looks whether it is finished, in milliseconds. */
const looking = 250;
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
    if (unfinishedHere()) lost.delete(refusal);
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
    if (nothingUnderWay() && !unfinishedHere() && lost.size === 0) told();
  }, looking);
  return () => clearInterval(timer);
}

async function leave(anyway: boolean): Promise<boolean> {
  const before = refusals();
  // What was refused before the space was chosen has been said, and is not what the page would stay for.
  if (!anyway) lost.clear();
  const until = Date.now() + (anyway ? patience.again : patience.first);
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
  const finished = answered && refusals() === before && !unfinishedHere();
  if (dialogOpen() || !(finished || anyway)) return false;
  keepMemories();
  browser.open(chosen);
  return true;
}
