// A record that a page shows and couldn't read again, asked for until it has been (S39c's follow-up): which are, how often, and for whom.
// What waits for it, the words typed over someone else's change and a visit's targets, is in savedFields.test.tsx and Visits.test.tsx.
import { focusManager, onlineManager, QueryClient, QueryClientProvider, useQuery } from '@tanstack/react-query';
import { act, cleanup, renderHook } from '@testing-library/react';
import type { ReactNode } from 'react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ApiError } from '../api/client';
import { noteAuth, noteReader, noteStay, noteStayOver, noteWhoIsThere } from '../api/reader';
import { ownClock, passes, theirClock } from '../test/clock';
import { eli, failures, sharedBrowser, vida } from '../test/sharedBrowser';
import { useReadAgain } from './readAgain';

beforeEach(ownClock);
afterEach(() => {
  cleanup();
  focusManager.setFocused(undefined);
  onlineManager.setOnline(true);
  vi.unstubAllGlobals();
  theirClock();
});

const says = (status: number) => new ApiError(status, { code: 'SOMETHING', detail: 'Something.' } as never);
const outOfReach = () => Promise.reject(new TypeError('Failed to fetch'));

/** A page that shows the record, which `reads` gives and is `held` as it opens; with the seconds at which it was asked for since. */
function shown(reads: () => Promise<string>, held?: string) {
  // Nor does it read by itself as it is shown again, or the network is back, which is TanStack Query's or leaving.ts's to do.
  const client = new QueryClient({ defaultOptions: { queries: { retry: false, refetchOnWindowFocus: false, refetchOnReconnect: false } } });
  const [began, queryKey, asked] = [Date.now(), ['visit', 'P11'], [] as number[]];
  if (held !== undefined) client.setQueryData(queryKey, held);
  const queryFn = () => {
    asked.push(Math.round((Date.now() - began) / 1_000));
    return reads();
  };
  const wrapper = ({ children }: { children: ReactNode }) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  const page = renderHook(
    () => {
      const query = useQuery({ queryKey, queryFn, staleTime: Infinity });
      useReadAgain(query);
      return query.data;
    },
    { wrapper },
  );
  return { asked, now: () => page.result.current, changed: () => act(() => void client.invalidateQueries({ queryKey })), leaves: page.unmount };
}

describe('a record that couldn’t be read again', () => {
  it.each([
    ['the server was out of reach', new TypeError('Failed to fetch'), 'Vienna'],
    ['the server wasn’t ready', says(503), 'Vienna'],
    ['the server failed', says(500), 'Vienna'],
    ['it has been deleted', says(404), 'Berlin'],
    ['it is no longer theirs to read', says(403), 'Berlin'],
  ])('is asked for until it has been, unless that is what the server had to say of it: %s', async (_why, error, then) => {
    const page = shown(vi.fn<() => Promise<string>>().mockRejectedValueOnce(error).mockResolvedValue('Vienna'), 'Berlin');
    await passes(20_000);
    expect(page.asked).toEqual([]);
    page.changed();
    await passes(2_900);
    expect([page.asked, page.now()]).toEqual([[20], 'Berlin']);
    await passes(20_000);
    expect([page.asked, page.now()]).toEqual([then === 'Vienna' ? [20, 23] : [20], then]);
  });

  it('is asked for less and less often, once a minute at last, and soon again the next time', async () => {
    let up = false;
    const page = shown(() => (up ? Promise.resolve('Vienna') : outOfReach()), 'Berlin');
    page.changed();
    await passes(220_000);
    expect(page.asked).toEqual([0, 3, 9, 21, 45, 93, 153, 213]);
    up = true;
    await passes(200_000);
    expect([page.asked.slice(8), page.now()]).toEqual([[273], 'Vienna']);
    up = false;
    page.changed();
    await passes(4_000);
    expect(page.asked.slice(9)).toEqual([420, 423]);
  });

  it('is asked for no more where it never could be, which the page says in its place, nor once the page has gone', async () => {
    const never = shown(() => Promise.reject(says(503)));
    await passes(20_000);
    expect(never.asked).toEqual([0]);
    cleanup();
    const page = shown(outOfReach, 'Berlin');
    page.changed();
    await passes(1_000);
    page.leaves();
    await passes(20_000);
    expect(page.asked).toEqual([0]);
  });

  it.each([
    ['in view', (is: boolean) => focusManager.setFocused(is)],
    ['on the network', (is: boolean) => onlineManager.setOnline(is)],
    ['where its reader is', (is: boolean) => (is ? noteStay() : noteStayOver())],
  ])('is asked for only while the page is %s, and soon once it is again', async (_what, set) => {
    const page = shown(outOfReach, 'Berlin');
    page.changed();
    await passes(1_000);
    act(() => set(false));
    await passes(200_000);
    expect(page.asked).toEqual([0]);
    act(() => set(true));
    await passes(3_000);
    expect(page.asked).toHaveLength(2);
  });

  it.each([
    ['it', () => {}, [0, 3]],
    ['a change of the page’s', (page: ReturnType<typeof shown>) => page.changed(), [0, 1]],
  ])('is asked for once at a time, however long the answer to %s takes', async (_what, asks, times) => {
    const answers: ((text: string) => void)[] = [];
    let first = true;
    const page = shown(() => {
      if (!first) return new Promise((answer) => answers.push(answer));
      first = false;
      return outOfReach();
    }, 'Berlin');
    page.changed();
    await passes(1_000);
    asks(page);
    await passes(19_000);
    expect(page.asked).toEqual(times);
    answers[0]!('Vienna');
    await passes(100);
    expect([answers.length, page.now()]).toEqual([1, 'Vienna']);
  });

  /** Eli's page, which couldn't read the record a second ago and can now: answered, where nothing says whose page asks, for whoever is there. */
  async function atHis(auth: 'local' | 'header', unheard: boolean) {
    const { at, fetch } = sharedBrowser({}, { auth, unheard });
    noteReader('eli');
    noteAuth(auth);
    let up = false;
    const page = shown(() => (up ? Promise.resolve(`${at.who!.displayName}’s Vienna`) : outOfReach()), 'Berlin');
    page.changed();
    await passes(1_000);
    up = true;
    const whoAsked = () => fetch.mock.calls.filter(([url]) => url.endsWith('/api/v1/me')).length;
    return { ...page, at, whoAsked };
  }

  it.each([
    ['with an account', 'local', false],
    ['through a proxy', 'header', false],
    ['through a proxy that passes on nothing of whose page asks', 'header', true],
  ] as const)('is asked for its reader, who the server says is there where nothing else would, where people sign in %s', async (_how, auth, unheard) => {
    const page = await atHis(auth, unheard);
    await passes(3_000);
    expect([page.asked, page.now(), page.whoAsked()]).toEqual([[0, 3], 'Eli’s Vienna', auth === 'local' ? 0 : 1]);
  });

  it.each([false, true])('is asked for no one else behind a proxy, and who is there but once, until its reader is back; one that passes on nothing: %s', async (unheard) => {
    const page = await atHis('header', unheard);
    page.at.who = vida;
    await passes(200_000);
    expect([page.asked, page.now(), page.whoAsked()]).toEqual([[0], 'Berlin', 1]);
    page.at.who = eli;
    // As the page finds when they come back to it (leaving.ts).
    noteWhoIsThere('eli');
    await passes(60_000);
    expect([page.asked.length, page.now()]).toEqual([2, 'Eli’s Vienna']);
  });

  it.each<[string, (page: Awaited<ReturnType<typeof atHis>>) => void]>([
    ['someone else has come to it', ({ at }) => {
      noteStayOver();
      at.who = vida;
      noteStay();
    }],
    ['its record has gone from it', ({ leaves }) => leaves()],
  ])('isn’t asked for on a page behind a proxy where, since the server said that its reader was there, %s', async (_what, happens) => {
    const page = await atHis('header', true);
    const answers = globalThis.fetch as (url: string, init?: RequestInit) => Promise<Response>;
    let says = () => {};
    vi.stubGlobal('fetch', async (url: string, init?: RequestInit) => {
      const answer = await answers(url, init);
      if (url.endsWith('/api/v1/me')) await new Promise<void>((come) => (says = come));
      return answer;
    });
    await passes(3_000);
    happens(page);
    says();
    await passes(1_000);
    expect([page.asked, page.now()]).toEqual([[0], 'Berlin']);
  });

  it('has no one asked after once it has gone from a page behind a proxy', async () => {
    const page = await atHis('header', true);
    page.leaves();
    await passes(20_000);
    expect([page.asked, page.whoAsked()]).toEqual([[0], 0]);
  });

  it('isn’t asked for while there is no network, since that would wait for it, and be answered for whoever is there by then', async () => {
    const page = await atHis('header', true);
    act(() => onlineManager.setOnline(false));
    await passes(20_000);
    noteStayOver();
    page.at.who = vida;
    act(() => onlineManager.setOnline(true));
    await passes(20_000);
    expect([page.asked, page.now(), page.whoAsked()]).toEqual([[0], 'Berlin', 0]);
  });

  it.each(failures)('is asked for no one behind a proxy while the server doesn’t say who is there, who is asked less and less often: %s', async (_what, fails) => {
    const page = await atHis('header', true);
    const answers = globalThis.fetch as (url: string, init?: RequestInit) => Promise<Response>;
    let asked = 0;
    let says = false;
    vi.stubGlobal('fetch', async (url: string, init?: RequestInit) => {
      if (says) return answers(url, init);
      asked += 1;
      return fails();
    });
    page.at.who = vida;
    await passes(200_000);
    // At 3, 9, 21, 45, 93 and 153 seconds.
    expect([page.asked, page.now(), asked]).toEqual([[0], 'Berlin', 6]);
    [says, page.at.who] = [true, eli];
    await passes(60_000);
    expect([page.asked.length, page.now()]).toEqual([2, 'Eli’s Vienna']);
  });
});
