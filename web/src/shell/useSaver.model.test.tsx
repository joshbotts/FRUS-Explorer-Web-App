// A field that saves itself (useSaver.ts), against a model of it (PLAN's S39c). What such a field shows, says and sends turns on
// the order in which its reader types, puts back and leaves, the server takes a save, refuses it or loses the answer, someone
// else changes the record, and the page reads it again. Four fields each kept their own account of that, and each was wrong in
// some order. So this takes these in random orders, the same for a seed each time, with a server that keeps the record and
// refuses a change made from a version it has passed. Whatever the order, a field never shows words as saved while the record
// holds something else, or may, as far as its reader's own saves, their refusals and the page's reading go; never drops what was
// typed, and sends it, though the field goes; never undoes someone else's change before its reader has been told of it, nor
// is refused twice for one; says what the record reads now only once the page has read it; sends nothing the record holds, nor
// what was refused just as it was; says that something is unsaved for no longer than something is; and has the page say, once
// the field has gone, a refusal it hadn't said itself. A seed that fails says what was done, to be made a test of its own in
// useSaver.test.tsx.
import { act, cleanup, renderHook } from '@testing-library/react';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { fromVersion, noteNamed } from '../api/recordVersions';
import { ApiError } from '../api/client';
import { forgetWords, wordsLeft } from './unsaved';
import { useSavedText } from './useSaver';

/** What the page's announcer was given. */
const announced = vi.hoisted((): string[] => []);
vi.mock('./announce', async (original) => ({ ...(await original<typeof import('./announce')>()), announce: (text: string) => void announced.push(text) }));

const sequences = 2400;
const steps = 24;
const pause = 500;

beforeEach(() => void vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] }));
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
const met = {
  taken: 0,
  busy: 0,
  tooLong: 0,
  failed: 0,
  stale: 0,
  lost: 0,
  unsent: 0,
  settledByOthers: 0,
  putBackOnItsWay: 0,
  putBackInDoubt: 0,
  putBackBehind: 0,
  againOnItsWay: 0,
  leftEmptyInDoubt: 0,
  others: 0,
  goneRefused: 0,
  goneSilent: 0,
};

/**
 * How a save is answered: `lost`, the server took it and its answer never came; `unsent`, it never came to the server; `failed`,
 * the server didn't take it, and says only that something went wrong.
 */
type How = 'taken' | 'busy' | 'tooLong' | 'failed' | 'lost' | 'unsent';
const refusals = { busy: [503, 'STORE_BUSY', 'Busy.'], tooLong: [400, 'NAME_TOO_LONG', 'Too long.'], failed: [500, 'INTERNAL_ERROR', 'Failed.'] } as const;
/** Which typing was refused, and how and in what words. */
interface Refused {
  typing: number;
  how: How | 'stale';
  said: string;
}

/** One sequence, and what the field did in it that the model doesn't allow, if anything. */
async function play(seed: number, kind: 'typed' | 'left'): Promise<string | null> {
  const random = numbers(seed);
  const below = (count: number) => Math.floor(random() * count);
  const done: string[] = [];
  let wrong: string | null = null;
  const fault = (what: string) => void (wrong ??= `${kind}, seed ${seed}: ${what}, after: ${done.join(', ')}`);

  // The server's record, and the page's copy of it, which its own saves' answers and its own reading bring up to date.
  const server = { held: 'A', version: 1 };
  /** The time, a moment later each time it is asked, so that no two things happen at once. */
  const later = () => {
    vi.setSystemTime(Date.now() + 1);
    return Date.now();
  };
  let page = { ...server, readAt: later() };
  /** The versions whose words the reader has seen, in the field or in what a refusal said. */
  const seen = new Set([1]);
  const answers: ((how: How) => void)[] = [];
  /**
   * What the record holds as far as its reader knows, or would had each answer come: what their last save left there, or what
   * the page has read since; null once a refusal has told of someone else's change, until the page has read it.
   */
  let theirs: { held: string | null; version: number } = { ...server };
  /** The latest version a refusal has named. */
  let told = 0;
  /** What was typed last, how many times something was, and whether the field was left since. */
  let typed: string | null = null;
  let typings = 0;
  let leftSince = true;
  /** Whether the field has shown what was typed last to be saved, and whether its reader has typed or left it since the last answer. */
  let concluded = true;
  let acted = false;
  /** Which typing the last save took, and its words, what came of it, and which was refused last, in what words. */
  let sent = 0;
  let sending: string | null = null;
  let cameOfIt: How | 'stale' | null = null;
  let refused: Refused | null = null;
  /** The last of the typings that wait for their reader, who hadn't been told of someone else's change as they typed. */
  let waiting = 0;
  /** The saves with no clear answer since the last one taken, and the version each was made from: the page can't tell that one wasn't taken until it has a later one. */
  let unclear: { value: string; from: number }[] = [];
  /** Whether one of those may have left the record with something other than `value`, for all that the page is drawn with. */
  const doubted = (value: string) => unclear.some((each) => drawn.version <= each.from && !same(each.value, value));
  const id = `P${seed}${kind}`;
  announced.length = 0;

  function save(value: string, version: number | undefined): Promise<unknown> {
    if (answers.length > 0) fault('two saves were on their way at once');
    if (typed === null || !same(value, typed)) fault(`it sent ${JSON.stringify(value)}, which wasn't typed last`);
    if (theirs.held !== null && drawn.version >= theirs.version && same(value, theirs.held) && !doubted(value)) fault(`it sent ${JSON.stringify(value)}, which the record holds`);
    if (!acted && (refused?.how === 'tooLong' || refused?.how === 'busy') && refused.typing === typings) fault(`it sent ${JSON.stringify(value)} again just as it was refused`);
    sent = typings;
    sending = value;
    cameOfIt = null;
    const refusedAs = (refuse: (error: Error) => void, how: How | 'stale', error: Error, from: number) => {
      cameOfIt = how;
      refused = { typing: sent, how, said: error.message };
      if (how === 'failed' || how === 'lost' || how === 'unsent') unclear.push({ value, from });
      // As the page's own way of sending a change does.
      noteNamed(error, from);
      refuse(error);
    };
    return fromVersion(
      'visitPlan',
      id,
      version,
      (named) =>
        new Promise<{ version: number }>((take, refuse) => {
          const from = named!;
          answers.push((how) => {
            met[how] += 1;
            acted = false;
            if (how === 'busy' || how === 'tooLong' || how === 'failed') {
              const [status, code, detail] = refusals[how];
              refusedAs(refuse, how, new ApiError(status, { code, detail } as never), from);
              return;
            }
            if (how === 'unsent') {
              refusedAs(refuse, how, new TypeError('No connection.'), from);
              return;
            }
            if (from !== server.version) {
              met.stale += 1;
              // Lost, it says nothing of the change, and nothing is read again.
              if (how === 'lost') {
                refusedAs(refuse, how, new TypeError('No answer.'), from);
                return;
              }
              if (from < told) fault(`it was refused from version ${from}, when a refusal had named version ${told}`);
              told = server.version;
              if (server.version > theirs.version) theirs = { held: null, version: server.version };
              const record = { kind: 'visitPlan', id, version: { number: server.version, changedBy: null, changedAt: null, madeBy: null, madeAt: null } };
              // The refusal says who changed the record, and has it read again.
              seen.add(server.version);
              page = { ...server, readAt: later() };
              waiting = typings;
              refusedAs(refuse, 'stale', new ApiError(409, { code: 'RECORD_CHANGED', detail: 'Changed.', record } as never), from);
              return;
            }
            if (version !== undefined && !seen.has(version)) fault(`${JSON.stringify(value)} was put over version ${version}, which its reader hadn't seen`);
            if (!same(value, server.held)) server.held = value.trim();
            server.version += 1;
            seen.add(server.version);
            theirs = { ...server };
            if (how === 'lost') {
              refusedAs(refuse, how, new TypeError('No answer.'), from);
              return;
            }
            page = { ...server, readAt: later() };
            cameOfIt = how;
            unclear = [];
            take({ version: server.version });
          });
        }),
      (made) => made.version,
    );
  }

  const blank = (value: string) => value.trim() === '';
  let drawn = page;
  const { result, rerender, unmount } = renderHook(
    ({ held, version, readAt }) => useSavedText({ held, version, readAt, save, same, needless: blank, pause: kind === 'typed' ? pause : null }),
    { initialProps: page },
  );
  const field = () => result.current;
  const draw = () => {
    drawn = page;
    // A copy read before their last save was taken, whose answer never came, tells nothing of it.
    if (drawn.version >= theirs.version) theirs = { ...drawn };
    rerender(drawn);
  };

  const settle = () => act(async () => void (await vi.advanceTimersByTimeAsync(0)));
  const things: [number, () => void | Promise<void>][] = [
    [5, () => {
      const value = words[below(words.length)]!;
      done.push(`type ${JSON.stringify(value)}`);
      if (answers.length > 0 && same(value, page.held)) met.putBackOnItsWay += 1;
      const again = answers.length > 0 && sending !== null && same(value, sending);
      if (again && sent < typings) met.againOnItsWay += 1;
      if (answers.length === 0 && same(value, drawn.held) && theirs.held !== null && !same(value, theirs.held)) met.putBackInDoubt += 1;
      if (answers.length === 0 && same(value, drawn.held) && theirs.held === null) met.putBackBehind += 1;
      typed = value;
      // The same as is on its way is that typing again.
      typings = again ? sent : typings + 1;
      leftSince = false;
      concluded = false;
      acted = true;
      act(() => field().type(value));
    }],
    [4, async () => {
      done.push('leave');
      if (field().unsaved && blank(field().text) && (unclear.length > 0 || theirs.held === null)) met.leftEmptyInDoubt += 1;
      acted = true;
      leftSince = true;
      await act(async () => field().leave());
    }],
    [3, async () => {
      done.push('pause');
      await act(async () => void (await vi.advanceTimersByTimeAsync(pause)));
      if (kind === 'typed') leftSince = true;
    }],
    [5, async () => {
      const how = (['taken', 'taken', 'taken', 'taken', 'busy', 'tooLong', 'failed', 'lost', 'unsent'] as const)[below(9)]!;
      const answer = answers.shift();
      if (!answer) return;
      done.push(how);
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
      page = { ...server, readAt: later() };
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
    // The words typed stand until they are saved, or put back, and any are shown as saved only where the record was left with them.
    if (unsaved && typed !== null && text !== typed) fault(`the field shows ${JSON.stringify(text)} over the words typed, ${JSON.stringify(typed)}`);
    if (!unsaved && cameOfIt === 'stale') cameOfIt = null;
    if (!unsaved && !concluded) {
      concluded = true;
      if (typed !== null && !blank(typed) && !same(text, typed)) fault(`it dropped ${JSON.stringify(typed)} for ${JSON.stringify(text)}`);
    }
    if (!unsaved && (theirs.held === null || !same(text, theirs.held))) fault(`it shows ${JSON.stringify(text)} as saved, and the record was left with ${JSON.stringify(theirs.held)}`);
    // A field on the page says for itself why its words aren't saved.
    if (announced.length > 0) fault(`the page said ${JSON.stringify(announced)} for it`);
    if (!unsaved && failure !== null) fault('it says why nothing is unsaved');
    if (nowReads !== null && failure === null) fault('it says what the record reads, and not why');
    if (nowReads !== null && (drawn.version < told || !same(nowReads, drawn.held))) fault(`it says the record now reads ${JSON.stringify(nowReads)}, which the page has yet to read`);
    if (nowReads === null && unsaved && cameOfIt === 'stale' && drawn.version >= told && !same(text, drawn.held)) fault('it was refused as the record had changed, and doesn’t say what it now reads');
    if (!unsaved && wordsLeft().length > 0) fault(`it holds ${JSON.stringify(wordsLeft())}, with nothing unsaved`);
    if (unsaved && !blank(text) && !wordsLeft().includes(text)) fault(`it doesn't hold ${JSON.stringify(text)}, which is unsaved`);
  }

  for (let step = 0; step < steps && wrong === null; step += 1) {
    let pick = below(weight);
    const [, thing] = things.find(([each]) => (pick -= each) < 0)!;
    later();
    await thing();
    check();
  }

  // Gone in the middle of things, the field sends what was typed since its last save, but what waits for its reader; what isn't
  // then the record's is held for the page to offer; and the page says each refusal but one that the field had said of the same
  // words.
  if (wrong === null && random() < 0.3) {
    done.push('gone');
    const last = field().unsaved && !blank(field().text) ? field().text : null;
    acted = true;
    unmount();
    while (answers.length > 0) {
      const before = refused as Refused | null;
      // Often as the last was, which a server that is busy or out of reach goes on being.
      const again = before !== null && before.how !== 'stale' && random() < 0.5 ? before.how : null;
      const how = again ?? (['taken', 'taken', 'busy', 'tooLong', 'failed', 'lost', 'unsent'] as const)[below(7)]!;
      done.push(how);
      const answer = answers.shift()!;
      await act(async () => answer(how));
      await settle();
      const now = refused as Refused | null;
      const news = now !== before && !(before?.typing === now?.typing && before?.said === now?.said) ? [now!.said] : [];
      if (now !== before) met[news.length > 0 ? 'goneRefused' : 'goneSilent'] += 1;
      if (JSON.stringify(announced) !== JSON.stringify(news)) fault(`the page said ${JSON.stringify(announced)}, for ${JSON.stringify(news)}`);
      announced.length = 0;
    }
    const saved = last === null || (theirs.held !== null && same(theirs.held, last));
    if (!saved && sent < typings && waiting < typings) fault(`${JSON.stringify(last)} was never sent`);
    if (!saved && !wordsLeft().includes(last)) fault(`${JSON.stringify(last)} was neither saved nor held`);
    if (wordsLeft().length > 0 && (cameOfIt === 'taken' || (sent < typings && waiting < typings))) fault(`it holds ${JSON.stringify(wordsLeft())}, with nothing refused`);
    forgetWords();
    return wrong;
  }

  // At rest: the field left, everything answered, and the page drawn with the record as it stands.
  const sinceTyped = () => typed !== null && !leftSince;
  if (wrong === null && random() < 0.5) {
    done.push('left at the end');
    acted = true;
    leftSince = true;
    await act(async () => field().leave());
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
    page = { ...server, readAt: later() };
    draw();
    check();
  }
  if (wrong === null) {
    const { text, unsaved, failure } = field();
    if (!unsaved && !same(text, server.held)) fault(`it shows ${JSON.stringify(text)} as saved, and the record holds ${JSON.stringify(server.held)}`);
    if (unsaved && same(text, server.held) && !doubted(text)) fault(`it says ${JSON.stringify(text)} is unsaved, which the record holds`);
    if (unsaved && blank(text) && leftSince) fault(`left empty, it doesn't show ${JSON.stringify(server.held)}, which the record holds`);
    if (unsaved && !sinceTyped() && failure === null) fault(`it says ${JSON.stringify(text)} is unsaved, and not why`);
    if (unsaved && !sinceTyped() && answers.length === 0 && failure === null) fault('nothing is on its way, and nothing was refused');
  }
  acted = true;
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
  for (const what of Object.keys(met) as (keyof typeof met)[]) met[what] = 0;
  const faults: string[] = [];
  for (let seed = 1; seed <= sequences; seed += 1) {
    const wrong = await play(seed, kind);
    if (wrong) faults.push(wrong);
  }
  expect(faults.slice(0, 3), `${faults.length} of ${sequences}`).toEqual([]);
  for (const [what, times] of Object.entries(met)) expect(times, what).toBeGreaterThan(4);
}, 60_000);
