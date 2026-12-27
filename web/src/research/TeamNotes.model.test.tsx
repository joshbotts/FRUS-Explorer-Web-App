// What the reader's teams have on a document, on a page the browser kept whole as they left it (PLAN's S40a), against a model of
// it. Whether such a page is drawn with a note of a team they have been taken out of meanwhile turns on the order in which it is
// left and brought back, its rail is closed and opened, the browser loses and finds the network, and the server answers. So this
// takes these in random orders, the same for a seed each time, each answer as the server had it when it was asked, however late
// it comes. No such note may be drawn, if only for a frame, but where the server fails to say who is reading, or once the page
// has been back for five seconds and is still owed that, or both of the answers that would take the note away: the list of the
// reader's teams, and the notes. And once all is answered there is none. A seed that fails says what was done, to be made a test
// of its own in TeamNotes.test.tsx.
import { QueryClient, QueryClientProvider, useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect, useRef, useState } from 'react';
import { flushSync } from 'react-dom';
import { createRoot } from 'react-dom/client';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { sessionQuery } from '../api/auth';
import { spacesQuery } from '../api/spaces';
import { meQuery } from '../api/userData';
import { browser, watchThePageGo } from '../shell/leaving';
import { me } from '../test/notes';
import { numbers } from '../test/random';
import { TeamNotes } from './TeamNotes';

// The way out of the page is the router's page's, of which this draws the rail's section alone.
vi.mock('../shell/useWayOut', () => ({ useWayOut: () => ({ open: () => {}, follow: () => false, saving: false, kept: false }) }));

const sequences = 1500;
const steps = 30;

const [cuba, berlin] = [
  { id: 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061', name: 'Cuba Desk', kind: 'team', role: 'editor' },
  { id: 'team-0a1b2c3d-4e5f-4061-8273-94a5b6c7d8e9', name: 'Berlin Desk', kind: 'team', role: 'viewer' },
];
const theirs = 'The blockade.';
const version = { number: 1, madeBy: { id: 'maren', name: 'Maren' }, madeAt: null, changedBy: null, changedAt: null };
const notes = (bodyText: string) => [{ id: 'A0000000-0000-4000-8000-000000000000', bodyText, createdAt: null, lastModified: null, fromResearchDatabase: false, version }];

/** Closes the rail, or opens it. */
let setRail: (open: boolean) => void;

/** The reader's page: who they are and which teams they are in, as the shell reads them, and the rail's section of the teams' notes. */
function Page() {
  const client = useQueryClient();
  const toggle = useRef<HTMLButtonElement>(null);
  const [open, setOpen] = useState(true);
  useEffect(() => {
    setRail = (next) => flushSync(() => setOpen(next));
  }, []);
  useEffect(() => watchThePageGo(client), [client]);
  useQuery(sessionQuery);
  useQuery(meQuery);
  useQuery(spacesQuery);
  return open ? <TeamNotes volumeId="frus1961-63v06" documentId="d1" toggle={toggle} /> : null;
}

const drawn = () => !document.documentElement.classList.contains('undrawn');
/** All that waits for no time and no answer is done. */
const settled = async () => {
  for (let turn = 0; turn < 30; turn += 1) await Promise.resolve();
};
const pass = async (time: number) => {
  await vi.advanceTimersByTimeAsync(time);
  await settled();
};

beforeEach(() => {
  vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'Date'] });
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT', false);
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
});
afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

/**
 * One sequence, and what the page did in it that the model doesn't allow, if anything. `seen` counts the sequences that the reader
 * ended out of the team, and the times such a note was drawn that the model allows.
 */
async function play(seed: number, seen: { out: number; allowed: number }): Promise<string | null> {
  const random = numbers(seed);
  const below = (count: number) => Math.floor(random() * count);
  const done: string[] = [];
  let wrong: string | null = null;
  const fault = (what: string) => void (wrong ??= `seed ${seed}: ${what}, after: ${done.join(', ')}`);

  // The server, and what it has yet to answer: whether it was asked to say who is reading, as the page came back, which takes two
  // requests, the second once the first is answered; and how many times the page had come back when it was asked.
  let teams = [berlin!, cuba!];
  let fails = false;
  let [backs, asking] = [0, 0];
  const waiting: { name: string; who: boolean; since: number; answer: () => void }[] = [];
  const answerTo = (path: string): object => {
    if (path.endsWith('/session')) return { auth: 'local', signedIn: true };
    if (path.endsWith('/me')) return { ...me, userId: 'eli', auth: 'local', roles: ['reader'] };
    if (path.endsWith('/spaces')) return { spaces: teams };
    return { volumeId: 'frus1961-63v06', documentId: 'd1', teams: teams.map(({ id, name }) => ({ id, name, notes: notes(id === cuba!.id ? theirs : 'The wall.') })) };
  };
  vi.stubGlobal('fetch', (path: string, init?: RequestInit) =>
    new Promise<Response>((take, refuse) => {
      const name = path.replace(/^.*\//, '');
      const body = JSON.stringify(fails ? { status: 503, code: 'USER_DATA_UNAVAILABLE', detail: 'Busy.' } : answerTo(path));
      const [failed, who] = [fails, init?.redirect === 'manual'];
      const since = who && name === 'me' ? asking : backs;
      const one = {
        name,
        who,
        since,
        answer: () => {
          done.push(failed ? `${name} fails` : name);
          told = Date.now();
          if (who) asking = since;
          if (since === backs && who && (failed || name === 'me')) untold = failed;
          if (since === backs && name === 'spaces') listless = failed;
          take(new Response(body, { status: failed ? 503 : 200, headers: { 'content-type': failed ? 'application/problem+json' : 'application/json' } }));
        },
      };
      waiting.push(one);
      init?.signal?.addEventListener('abort', () => {
        if (waiting.includes(one)) waiting.splice(waiting.indexOf(one), 1);
        refuse(new DOMException('Aborted.', 'AbortError'));
      });
    }));
  const answer = async (at: number) => {
    const [one] = waiting.splice(at, 1);
    one!.answer();
    await settled();
  };

  // The page, and what is drawn on it at each change.
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  const place = document.body.appendChild(document.createElement('div'));
  const root = createRoot(place);
  flushSync(() => root.render(<QueryClientProvider client={client}><Page /></QueryClientProvider>));
  let kept = false;
  let online = true;
  /** Whether the page is loaded anew, as one left before its reader was known is, and this one gone. */
  let anew = false;
  vi.mocked(browser.reload).mockImplementation(() => void (anew = true));
  /** When it last came back, and whether its reader was out of the team by then. */
  let back = 0;
  let isOut = false;
  /** Whether the server has failed since to say who is reading, and to list their teams; and when it last answered anything. */
  let [untold, listless, told] = [false, false, 0];
  const owes = (what: 'spaces' | 'team-notes') => waiting.some(({ name, since }) => name === what && since === backs);
  /** Whether nothing the server has said since would take the note away: what it said just now is drawn in a task of its own. */
  const unanswered = () =>
    told + 1 >= Date.now() || waiting.some(({ who, since }) => who && since === backs) || (owes('team-notes') && (owes('spaces') || listless || !online));
  const look = () => {
    if (kept || !isOut || untold || !drawn() || !place.textContent.includes(theirs)) return;
    const passed = Date.now() - back;
    if (passed < 5_000 || !unanswered()) fault(`the note is drawn ${passed} ms after the page came back`);
    else seen.allowed += 1;
  };
  const watch = new MutationObserver(look);
  watch.observe(document, { attributes: true, childList: true, characterData: true, subtree: true });

  const leave = () => {
    done.push('LEAVE');
    kept = true;
    window.dispatchEvent(Object.assign(new Event('pagehide'), { persisted: true }));
  };
  const comeBack = () => {
    done.push('BACK');
    backs += 1;
    [kept, back, isOut, untold, listless] = [false, Date.now(), !teams.includes(cuba!), false, false];
    window.dispatchEvent(new Event('visibilitychange'));
    window.dispatchEvent(Object.assign(new Event('pageshow'), { persisted: true }));
  };
  const network = () => {
    online = !online;
    done.push(online ? 'online' : 'offline');
    window.dispatchEvent(new Event(online ? 'online' : 'offline'));
  };
  let railOpen = true;
  const acts: [weight: number, act: () => void | Promise<void>][] = [
    [18, leave],
    [46, () => (waiting.length > 0 ? answer(below(waiting.length)) : undefined)],
    [16, () => {
      const time = [0, 1, 20, 300, 2_000, 5_000][below(6)]!;
      done.push(`${time} ms`);
      return pass(time);
    }],
    [5, () => {
      done.push('the window');
      window.dispatchEvent(new Event('visibilitychange'));
    }],
    [5, network],
    [3, () => {
      fails = !fails;
      done.push(fails ? 'the server fails' : 'the server is well');
    }],
    [7, async () => {
      railOpen = !railOpen;
      done.push(railOpen ? 'the rail opened' : 'the rail closed');
      setRail(railOpen);
      // No reader does two things in one task.
      await pass(1);
    }],
  ];

  // At times all of the page is read before it is first left, at times all but the notes, and at times none of it.
  const read = below(10);
  for (let round = 0; round < 8 && read > 0; round += 1) {
    for (let at = 0; at < waiting.length; ) {
      if (read > 5 && waiting[at]!.name === 'team-notes') at += 1;
      else await answer(at);
    }
    await pass(5);
  }
  for (let step = 0; step < steps && !anew && wrong === null; step += 1) {
    if (kept) {
      if (teams.includes(cuba!) && random() < 0.4) {
        done.push('TAKEN OUT');
        teams = [berlin!];
      } else comeBack();
    } else {
      let at = below(100);
      await acts.find(([weight]) => (at -= weight) < 0)![1]();
    }
    await settled();
    look();
  }

  // The reader is on the page then, the server well, and all is answered.
  if (kept && !anew) comeBack();
  if (isOut) seen.out += 1;
  fails = false;
  for (let round = 0; round < 40 && !anew && wrong === null; round += 1) {
    while (waiting.length > 0) await answer(0);
    await pass(round < 20 ? 5 : 600);
  }
  if (drawn() === anew) fault(anew ? 'a page loaded anew is drawn' : 'nothing is drawn in the end');
  if (!anew && isOut && place.textContent.includes(theirs)) fault('the note is there in the end');

  // The page's own account of its goings goes on into the next sequence, so this one ends with nothing on its way.
  watch.disconnect();
  if (!online) network();
  root.unmount();
  place.remove();
  client.clear();
  document.documentElement.classList.remove('undrawn');
  await pass(6_000);
  return wrong;
}

it('is drawn with no note of a team its reader was out of by the time the page came back', { timeout: 120_000 }, async () => {
  const seen = { out: 0, allowed: 0 };
  for (let seed = 1; seed <= sequences; seed += 1) expect(await play(seed, seen)).toBeNull();
  // They were out of it often, and at times the page couldn't have known.
  expect(seen.out).toBeGreaterThan(sequences / 2);
  expect(seen.allowed).toBeGreaterThan(sequences / 50);
});
