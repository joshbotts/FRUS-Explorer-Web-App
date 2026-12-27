// A field that saves itself (useSaver.ts), against a model of it (PLAN's S39c). What such a field shows, says and sends turns on
// the order in which its reader types, puts back and leaves, the server takes a save, refuses it or loses the answer, someone
// else changes the record, and the page reads it again. Four fields each kept their own account of that, and each was wrong in
// some order. So this takes these in random orders, the same for a seed each time, with a server that keeps the record and
// refuses a change made from a version it has passed. Whatever the order, a field never shows as saved what the record doesn't
// hold, never drops what was typed, never undoes someone else's change before its reader has been told of it, and says that
// something is unsaved for no longer than something is. A seed that fails says what was done, to be made a test of its own in
// useSaver.test.tsx.
import { act, cleanup, renderHook } from '@testing-library/react';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { fromVersion } from '../api/recordVersions';
import { ApiError } from '../api/client';
import { forgetWords, wordsLeft } from './unsaved';
import { useSavedText } from './useSaver';

const sequences = 1200;
const steps = 24;
const pause = 500;

beforeEach(() => void vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] }));
afterEach(() => vi.useRealTimers());

/** Numbers from 0 to 1 in the same order each time for one seed (mulberry32). */
function numbers(seed: number): () => number {
  let state = seed;
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let mixed = Math.imul(state ^ (state >>> 15), state | 1);
    mixed ^= mixed + Math.imul(mixed ^ (mixed >>> 7), mixed | 61);
    return ((mixed ^ (mixed >>> 14)) >>> 0) / 2 ** 32;
  };
}

/** What a field may hold: names, two of which the record takes for one, and nothing. */
const words = ['A', 'B', 'C', 'B ', ''];
const same = (one: string, other: string) => one.trim() === other.trim();

/** What was met of the orders that matter, over all the sequences, so that a model that met none isn't taken for one that held. */
const met = { taken: 0, refused: 0, stale: 0, lost: 0, settledByOthers: 0, putBackOnItsWay: 0, others: 0 };

/** One sequence, and what the field did in it that the model doesn't allow, if anything. */
async function play(seed: number, kind: 'typed' | 'left'): Promise<string | null> {
  const random = numbers(seed);
  const below = (count: number) => Math.floor(random() * count);
  const done: string[] = [];
  let wrong: string | null = null;
  const fault = (what: string) => void (wrong ??= `${kind}, seed ${seed}: ${what}, after: ${done.join(', ')}`);

  // The server's record, and the page's copy of it, which its own saves' answers and its own reading bring up to date.
  const server = { held: 'A', version: 1 };
  let page = { ...server };
  /** The versions whose words the reader has seen, in the field or in what a refusal said. */
  const seen = new Set([1]);
  const answers: ((how: 'taken' | 'refused' | 'lost') => void)[] = [];
  /** What the server took last of this field, by which a value the reader typed is known to have been saved. */
  const taken: string[] = [];
  const id = `P${seed}${kind}`;

  function save(value: string, version: number | undefined): Promise<unknown> {
    if (answers.length > 0) fault('two saves were on their way at once');
    return fromVersion(
      'visitPlan',
      id,
      version,
      (sent) =>
        new Promise<{ version: number }>((take, refuse) => {
          answers.push((how) => {
            if (how === 'refused') {
              refuse(new ApiError(503, { code: 'STORE_BUSY', detail: 'Busy.' } as never));
              return;
            }
            if (sent !== server.version) {
              met.stale += 1;
              refuse(new ApiError(409, { code: 'RECORD_CHANGED', detail: 'Changed.', record: { kind: 'visitPlan', id, version: { number: server.version } } } as never));
              // The refusal says who changed the record, and has it read again.
              seen.add(server.version);
              page = { ...server };
              return;
            }
            if (version !== undefined && !seen.has(version)) fault(`${JSON.stringify(value)} was put over version ${version}, which its reader hadn't seen`);
            if (!same(value, server.held)) server.held = value.trim();
            server.version += 1;
            seen.add(server.version);
            taken.push(value);
            if (how === 'lost') {
              met.lost += 1;
              refuse(new Error('No answer.'));
              return;
            }
            page = { ...server };
            take({ version: server.version });
          });
        }),
      (made) => made.version,
    );
  }

  const blank = (value: string) => value.trim() === '';
  let drawn = page;
  const { result, rerender, unmount } = renderHook(
    ({ held, version }) => useSavedText({ held, version, save, same, needless: blank, pause: kind === 'typed' ? pause : null }),
    { initialProps: page },
  );
  const field = () => result.current;
  const draw = () => {
    drawn = page;
    rerender(drawn);
  };
  /** What was typed last, and whether the field was left since. */
  let typed: string | null = null;
  let leftSince = true;

  const settle = () => act(async () => void (await vi.advanceTimersByTimeAsync(0)));
  const things: [number, () => void | Promise<void>][] = [
    [5, () => {
      const value = words[below(words.length)]!;
      done.push(`type ${JSON.stringify(value)}`);
      if (answers.length > 0 && same(value, page.held)) met.putBackOnItsWay += 1;
      act(() => field().type(value));
      typed = value;
      leftSince = false;
    }],
    [4, async () => {
      done.push('leave');
      await act(async () => field().leave());
      leftSince = true;
    }],
    [3, async () => {
      done.push('pause');
      await act(async () => void (await vi.advanceTimersByTimeAsync(pause)));
      if (kind === 'typed') leftSince = true;
    }],
    [5, async () => {
      const how = (['taken', 'taken', 'taken', 'refused', 'lost'] as const)[below(5)]!;
      const answer = answers.shift();
      if (!answer) return;
      done.push(how);
      met[how === 'lost' ? 'refused' : how] += 1;
      await act(async () => answer(how));
      await settle();
    }],
    [2, () => {
      server.held = words[below(3)]!;
      server.version += 1;
      met.others += 1;
      done.push(`someone writes ${server.held}`);
    }],
    [3, () => {
      done.push('read again');
      const was = field().unsaved;
      page = { ...server };
      draw();
      if (was && !field().unsaved) met.settledByOthers += 1;
    }],
    [4, () => {
      done.push('drawn');
      draw();
    }],
  ];
  const weight = things.reduce((sum, [each]) => sum + each, 0);

  /** What holds after every step. */
  function check() {
    const { text, unsaved, failure, nowReads } = field();
    // What the reader sees of the record: in the field, or beside it.
    if (same(text, drawn.held) || nowReads !== null) seen.add(drawn.version);
    // The words typed stand until they are saved, or put back.
    if (unsaved && typed !== null && text !== typed) fault(`the field shows ${JSON.stringify(text)} over the words typed, ${JSON.stringify(typed)}`);
    if (!unsaved && failure !== null) fault('it says why nothing is unsaved');
    if (nowReads !== null && failure === null) fault('it says what the record reads, and not why');
    if (!unsaved && wordsLeft().length > 0) fault(`it holds ${JSON.stringify(wordsLeft())}, with nothing unsaved`);
    if (unsaved && !blank(text) && !wordsLeft().includes(text)) fault(`it doesn't hold ${JSON.stringify(text)}, which is unsaved`);
  }

  for (let step = 0; step < steps && wrong === null; step += 1) {
    let pick = below(weight);
    const [, thing] = things.find(([each]) => (pick -= each) < 0)!;
    await thing();
    check();
  }

  // Gone in the middle of things, the field sends what it was given, but what waits for its reader's next keystroke; and what
  // isn't then the record's is held for the page to offer them.
  if (wrong === null && random() < 0.3) {
    done.push('gone');
    const last = field().unsaved && !blank(field().text) ? field().text : null;
    const waits = field().failure !== null;
    const stale = met.stale;
    let refused = false;
    unmount();
    while (answers.length > 0) {
      const how = random() < 0.7 ? 'taken' : 'refused';
      done.push(how);
      refused ||= how === 'refused';
      const answer = answers.shift()!;
      await act(async () => answer(how));
      await settle();
    }
    // Put back to what the page has of the record, they are no change to save.
    const saved = last === null || same(taken.at(-1) ?? '', last) || same(page.held, last) || same(drawn.held, last);
    if (!saved && !wordsLeft().includes(last)) fault(`${JSON.stringify(last)} was neither saved nor held`);
    if (!waits && !refused && met.stale === stale && wordsLeft().length > 0) fault(`it holds ${JSON.stringify(wordsLeft())}, with nothing refused`);
    forgetWords();
    return wrong;
  }

  // At rest: the field left, everything answered, and the page drawn with the record as it stands.
  const sinceTyped = () => typed !== null && !leftSince;
  if (wrong === null && random() < 0.5) {
    done.push('left at the end');
    await act(async () => field().leave());
    leftSince = true;
  }
  for (let round = 0; round < 6 && wrong === null; round += 1) {
    await act(async () => void (await vi.advanceTimersByTimeAsync(pause)));
    if (kind === 'typed') leftSince = true;
    while (answers.length > 0) {
      done.push('taken');
      const answer = answers.shift()!;
      await act(async () => answer('taken'));
      await settle();
    }
    page = { ...server };
    draw();
    check();
  }
  if (wrong === null) {
    const { text, unsaved, failure } = field();
    if (!unsaved && !same(text, server.held)) fault(`it shows ${JSON.stringify(text)} as saved, and the record holds ${JSON.stringify(server.held)}`);
    if (unsaved && same(text, server.held)) fault(`it says ${JSON.stringify(text)} is unsaved, which the record holds`);
    if (unsaved && !sinceTyped() && failure === null) fault(`it says ${JSON.stringify(text)} is unsaved, and not why`);
    if (unsaved && !sinceTyped() && answers.length === 0 && failure === null) fault('nothing is on its way, and nothing was refused');
  }
  unmount();
  while (answers.length > 0) {
    const answer = answers.shift()!;
    await act(async () => answer('taken'));
  }
  cleanup();
  forgetWords();
  return wrong;
}

it.each(['typed', 'left'] as const)('holds to the model whatever the order, for a field saved once it is %s', async (kind) => {
  Object.assign(met, { taken: 0, refused: 0, stale: 0, lost: 0, settledByOthers: 0, putBackOnItsWay: 0, others: 0 });
  const faults: string[] = [];
  for (let seed = 1; seed <= sequences; seed += 1) {
    const wrong = await play(seed, kind);
    if (wrong) faults.push(wrong);
  }
  expect(faults.slice(0, 3), `${faults.length} of ${sequences}`).toEqual([]);
  for (const [what, times] of Object.entries(met)) expect(times, what).toBeGreaterThan(50);
}, 60_000);
