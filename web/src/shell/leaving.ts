// The way out of a page to another space's (PLAN's S39a). A page stands in one space for as long as it lives
// (api/base.ts), so another space is another page, which the browser loads, and what this one still holds would go with it:
// words that wait for a pause in the typing, a change or a file the server has yet to answer, words it refused, which the
// field keeps and says so, and what the reader is doing in a dialog. The way out sends the first, waits for the second, and
// stays, once, for any it leaves unsaved, and for a dialog as long as one is open. The browser's own ways out, Back, Forward, a
// reload and a closed tab, wait for nothing: what waits for a pause is sent as the page goes, for the browser to see through,
// and what waits behind a save not yet answered goes with it. And the way back in, to a page the browser kept whole, which
// shows nothing until it has asked who is reading, where people sign in.
import type { QueryClient } from '@tanstack/react-query';
import { useEffect, useEffectEvent } from 'react';
import { forgetTheTab, isSignedOut, sessionQuery } from '../api/auth';
import { request } from '../api/base';
import { begunSoFar, everythingAnswered, noteGoing, refusals } from '../api/changes';
import { getJSON } from '../api/client';
import type { AuthSession, Me } from '../api/types';
import { meQuery } from '../api/userData';
import { dropMemories, keepMemories } from './tabMemory';

/** Each field on the page that saves what is typed in it, a moment after the typing stops or as the field is left. */
const fields = new Set<{ send: () => void; refused: () => boolean }>();

/**
 * For a field that saves what is typed in it, a moment after the typing stops or as the field is left: `send`, which sends what
 * waits, if anything does, is called as the field leaves the page, its row deleted or its screen left, and as the page itself is
 * left; and `refused` says whether the field holds words the server refused, which the way to another space stays for.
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

/** Whether the page itself holds what the reader has yet to finish: words in a field that the server refused, or a dialog. */
export function unfinishedHere(): boolean {
  return dialogOpen() || [...fields].some((field) => field.refused());
}

/** Whether people sign in to the server, so that someone else may be reading by the time a page is brought back. */
function signsPeopleIn(client: QueryClient): boolean {
  return client.getQueryData(sessionQuery.queryKey)?.auth !== 'none';
}

/**
 * Who is reading, as the server has it now, or null for no one signed in. Asked apart from the page's own queries, which wait
 * for a network where there is none, and may be waiting still for an answer from before the page was left.
 */
async function whoReads(): Promise<{ session: AuthSession; me: Me } | null> {
  const session = await getJSON<AuthSession>('/api/v1/auth/session');
  if (session.auth === 'local' && !session.signedIn) return null;
  try {
    return { session, me: await getJSON<Me>('/api/v1/me') };
  } catch (error) {
    // A session that ended just then, or a proxy that names no one.
    if (isSignedOut(error)) return null;
    throw error;
  }
}

/**
 * Whether something else answers in the server's place: a proxy that signs people in (SPEC, FRUS_AUTH=header), with a page of
 * its own, the way to one or a refusal, as it does once no one is signed in. It is asked of `/me`, which needs a person: a proxy
 * may let anyone ask whether they are signed in.
 */
async function aProxyAnswers(): Promise<boolean> {
  try {
    const answer = await request('/api/v1/me', { redirect: 'manual' });
    if (answer.type === 'opaqueredirect' || answer.status === 401 || answer.status === 403) return true;
    return answer.status < 500 && !answer.headers.get('Content-Type')?.includes('json');
  } catch {
    // Nothing answers.
    return false;
  }
}

/**
 * Who is reading a page that `before` read, and whether that is someone else, or no one; or null where the server can't say.
 */
async function toldOf(before: string | null): Promise<{ anew: boolean; now: Awaited<ReturnType<typeof whoReads>> } | null> {
  try {
    const now = await whoReads();
    return { anew: (now?.me.userId ?? null) !== before, now };
  } catch {
    return (await aProxyAnswers()) ? { anew: true, now: null } : null;
  }
}

/** Draws the page and any dialog on it, or nothing of them, with the focus, the scroll and what is written on it kept. */
function drawn(shown: boolean): void {
  document.documentElement.classList.toggle('undrawn', !shown);
}

/**
 * How long the page waits for the server, in milliseconds: on the way out, at first, and once the reader goes without what it
 * waited for; and brought back, before it is drawn with no word of who is reading, and between one asking and the next.
 */
const patience = { first: 10_000, again: 2_000, back: 5_000 };

/** How many times the page has gone, which tells what was asked before one of them from what was asked since. */
let timesGone = 0;

/**
 * A page the browser kept whole as it was left, and brings back by Back or Forward, holds what it did then, and someone may
 * have signed out since in another space's, or someone else signed in. So it was left undrawn, and is drawn once the same
 * person is known to be reading, everything on it then read again but what never goes out of date, as a pass over the index
 * that the reader asked for; for anyone else, or no one, it is loaded anew, since nothing on it is theirs, nor is what the tab
 * keeps, which a sign-out in another tab leaves there. A server that can't say leaves it as it was, and so does one that hasn't
 * said in some seconds, and the page goes on asking until it does.
 */
async function broughtBack(client: QueryClient): Promise<void> {
  const time = timesGone;
  const before = client.getQueryData(meQuery.queryKey)?.userId ?? null;
  // Taken away again before it was told, it asks again as it comes back.
  const goneAgain = () => time !== timesGone;
  const late = setTimeout(() => {
    if (!goneAgain()) drawn(true);
  }, patience.back);
  let told = await toldOf(before);
  while (told === null && !goneAgain()) {
    drawn(true);
    await new Promise((next) => setTimeout(next, patience.back));
    if (!goneAgain()) told = await toldOf(before);
  }
  clearTimeout(late);
  if (told === null || goneAgain()) return;
  const { anew, now } = told;
  drawn(!anew);
  if (anew) {
    forgetTheTab();
    browser.reload();
  } else if (now) {
    client.setQueryData(sessionQuery.queryKey, now.session);
    client.setQueryData(meQuery.queryKey, now.me);
    await client.invalidateQueries({ predicate: ({ options }) => (options as { staleTime?: unknown }).staleTime !== Infinity });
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

async function leave(anyway: boolean): Promise<boolean> {
  const before = refusals();
  const until = Date.now() + (anyway ? patience.again : patience.first);
  let begun: number;
  let answered: boolean;
  // Again for as long as there was something to send, as what was typed in the meantime.
  do {
    begun = begunSoFar();
    sendWhatWaits();
    answered = await everythingAnswered(until - Date.now());
  } while (answered && refusals() === before && begunSoFar() !== begun && Date.now() < until);
  const finished = answered && refusals() === before && !unfinishedHere();
  if (dialogOpen() || !(finished || anyway)) return false;
  keepMemories();
  browser.open(chosen);
  return true;
}
