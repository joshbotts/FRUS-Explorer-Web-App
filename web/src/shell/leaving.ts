// The way out of a page to another space's (PLAN's S39a). A page stands in one space for as long as it lives
// (api/base.ts), so another space is another page, which the browser loads, and what this one still holds would go with it:
// words that wait for a pause in the typing, a change or a file the server has yet to answer, and words it refused, which the
// field keeps and says so. The way out sends the first, waits for the second, and stays, once, for any it leaves unsaved. The
// browser's own ways out, Back, Forward, a reload and a closed tab, wait for nothing: what waits for a pause is sent as the page
// goes, for the browser to see through, and what waits behind a save not yet answered goes with it. And the way back in, to a
// page the browser kept whole, which shows nothing until it has asked who is reading, where people sign in.
import type { QueryClient } from '@tanstack/react-query';
import { useEffect, useEffectEvent } from 'react';
import { isSignedOut, sessionQuery } from '../api/auth';
import { request } from '../api/base';
import { everythingAnswered, noteGoing, refusals } from '../api/changes';
import { meQuery } from '../api/userData';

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

/** Whether a field on the page holds words the server refused. */
export function holdsRefusedWords(): boolean {
  return [...fields].some((field) => field.refused());
}

/** Whether people sign in to the server, so that someone else may be reading by the time a page is brought back. */
function signsPeopleIn(client: QueryClient): boolean {
  return client.getQueryData(sessionQuery.queryKey)?.auth !== 'none';
}

/** Who is reading, as the server has it now: a person's id, or null for no one signed in. */
async function whoReads(client: QueryClient): Promise<string | null> {
  const session = await client.fetchQuery({ ...sessionQuery, staleTime: 0 });
  if (session.auth === 'local' && !session.signedIn) return null;
  try {
    return (await client.fetchQuery({ ...meQuery, staleTime: 0 })).userId;
  } catch (error) {
    // A session that ended just then, or a proxy that names no one.
    if (isSignedOut(error)) return null;
    throw error;
  }
}

/**
 * Whether something else answers in the server's place: a proxy that signs people in (SPEC, FRUS_AUTH=header), with a page of
 * its own or the way to one, as it does once no one is signed in.
 */
async function aProxyAnswers(): Promise<boolean> {
  try {
    const answer = await request('/api/v1/auth/session', { redirect: 'manual' });
    return answer.type === 'opaqueredirect' || (answer.status < 500 && !answer.headers.get('Content-Type')?.includes('json'));
  } catch {
    // Nothing answers.
    return false;
  }
}

/** Draws the page, or nothing of it, with the focus, the scroll and what is written on it kept. */
function drawn(shown: boolean): void {
  document.documentElement.style.opacity = shown ? '' : '0';
}

/**
 * A page the browser kept whole as it was left, and brings back by Back or Forward, holds what it did then, and someone may
 * have signed out since in another space's, or someone else signed in. So it was left undrawn, and is drawn once the same
 * person is known to be reading, everything on it then read again; for anyone else, or no one, it is loaded anew, since
 * nothing on it is theirs. A server that can't say leaves it as it was.
 */
async function broughtBack(client: QueryClient): Promise<void> {
  const before = client.getQueryData(meQuery.queryKey)?.userId ?? null;
  let now: string | null;
  try {
    now = await whoReads(client);
  } catch {
    if (await aProxyAnswers()) browser.reload();
    else drawn(true);
    return;
  }
  if (now !== before) {
    browser.reload();
    return;
  }
  drawn(true);
  await client.invalidateQueries();
}

/**
 * Sends what waits as the browser takes the page away, and has a page it brings back ask again, from when it is called
 * until what it gives is. With no sign-in there is one reader, whose page comes back as it was.
 */
export function watchThePageGo(client: QueryClient): () => void {
  const goes = () => {
    noteGoing(true);
    sendWhatWaits();
    if (signsPeopleIn(client)) drawn(false);
  };
  const comes = (event: PageTransitionEvent) => {
    noteGoing(false);
    if (!event.persisted) return;
    if (signsPeopleIn(client)) void broughtBack(client);
    else drawn(true);
  };
  window.addEventListener('pagehide', goes);
  window.addEventListener('pageshow', comes);
  return () => {
    window.removeEventListener('pagehide', goes);
    window.removeEventListener('pageshow', comes);
  };
}

/** The browser's own moves to a page it loads, in one place, which a unit test's page cannot make. */
export const browser = {
  open: (href: string) => window.location.assign(href),
  reload: () => window.location.reload(),
};

/** How long the way out waits for the server's answers, in milliseconds: at first, and once the reader goes without them. */
const patience = { first: 10_000, again: 2_000 };

/** The page last chosen, and the way to it while something is under way. */
let chosen: string;
let underWay: Promise<boolean> | null = null;

/**
 * Opens `href`, another space's page, once everything this page has under way is answered; or gives false, and the page stays,
 * where the server refused something, or has yet to answer, or a field holds words it refused before. `anyway`, for a reader
 * told so who asks again, goes all the same, having tried once more: what can't be saved would keep the page for good. Asked
 * again while it waits, it goes to the page last chosen, if at all, since no one has been told anything yet.
 */
export function leaveFor(href: string, anyway = false): Promise<boolean> {
  chosen = href;
  underWay ??= leave(anyway).finally(() => {
    underWay = null;
  });
  return underWay;
}

async function leave(anyway: boolean): Promise<boolean> {
  const before = refusals();
  const answered = () => {
    sendWhatWaits();
    return everythingAnswered(anyway ? patience.again : patience.first);
  };
  // A second time for what was typed in the meantime.
  const saved = (await answered()) && refusals() === before && (await answered()) && refusals() === before && !holdsRefusedWords();
  if (!saved && !anyway) return false;
  browser.open(chosen);
  return true;
}
