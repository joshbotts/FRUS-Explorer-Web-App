// The way out of a page to another space's (PLAN's S39a), against a model of it. What the page waits for, stays for and says
// of itself turns on the order in which a reader changes things, types, opens a dialog and chooses a space, and the server
// answers. So this takes these in random orders, the same for a seed each time, and keeps an account of its own of what is on
// its way, held on the page or lost. While there is any of that, the page may not go, unless its reader was told and chose
// again; and the line that says something isn't finished stays for as long as there is, and goes once there is none. A seed
// that fails says what was done, to be made a test of its own in leaving.test.tsx or SpaceSwitcher.test.tsx.
import { cleanup, renderHook } from '@testing-library/react';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { counted, underWay } from '../api/changes';
import { browser, leaveFor, useSentOnLeaving, whenFinished } from './leaving';

const sequences = 1500;
const steps = 30;

beforeEach(() => {
  vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'Date'] });
  vi.spyOn(browser, 'open').mockImplementation(() => {});
});
afterEach(() => vi.useRealTimers());
const pass = (time: number) => vi.advanceTimersByTimeAsync(time);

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

/** One sequence, and what the page did in it that the model doesn't allow, if anything; `stayed` counts the choices it stayed for. */
async function play(seed: number, stayed: { count: number }): Promise<string | null> {
  const random = numbers(seed);
  const below = (count: number) => Math.floor(random() * count);
  const done: string[] = [];
  let wrong: string | null = null;
  const fault = (what: string) => void (wrong ??= `seed ${seed}: ${what}, after: ${done.join(', ')}`);

  // The model's account, by a clock that moves with each change made and each answer.
  let clock = 0;
  /** What was made and isn't answered, a change that waits its turn with the rest. */
  let onItsWay = 0;
  /** When each change was refused that nothing on the page held, until one made since is taken. */
  let lost: number[] = [];
  /** The same as the page may count them: until one is taken that was made once all from before a refusal was answered. */
  let counts = 0;
  let busySinceRefusal = false;
  let dialog: HTMLElement | null = null;
  const held = () => dialog !== null || fields.some(({ state }) => state.refused || (state.saysUnsent && state.unsent));

  const unanswered: { what: string; answer: (taken: boolean) => void }[] = [];
  let lastAnswer = 0;
  /** A change made now, which is sent as what this gives is called. */
  function make(what: string, { onRefusal, said = true }: { onRefusal?: () => void; said?: boolean } = {}): () => Promise<void> {
    const made = ++clock;
    onItsWay += 1;
    const answered = () => {
      onItsWay -= 1;
      if (onItsWay === 0) setTimeout(() => void (onItsWay === 0 && (busySinceRefusal = false)));
    };
    const taken = () => {
      clock += 1;
      if (said) lost = lost.filter((at) => at > made);
      if (said && !busySinceRefusal) counts = 0;
      answered();
    };
    const refused = () => {
      clock += 1;
      onRefusal?.();
      if (said) busySinceRefusal = true;
      if (said && !held()) {
        lost.push(clock);
        counts += 1;
      }
      answered();
    };
    const sent = () => new Promise<void>((take, refuse) => unanswered.push({ what, answer: (well) => (well ? take() : refuse(new Error('No.'))) }));
    return () => counted(sent, said).then(taken, refused);
  }

  /** A field that says it holds words not yet sent, as Project Home's question, or only those refused, as a visit's name. */
  function field(saysUnsent: boolean) {
    const state = { saysUnsent, unsent: false, refused: false, typed: 0 };
    const send = () => {
      if (!state.unsent) return;
      state.unsent = false;
      void make('words', { onRefusal: () => void (state.refused = !state.unsent) })();
    };
    renderHook(() => useSentOnLeaving(send, () => state.refused || (state.saysUnsent && state.unsent)));
    return { state, send };
  }
  const fields = [field(true), field(false)];
  const putBack = () => fields.forEach(({ state }) => Object.assign(state, { unsent: false, refused: false }));
  const close = () => {
    dialog?.remove();
    dialog = null;
  };
  const answer = (at: number, taken: boolean) => {
    const [one] = unanswered.splice(at, 1);
    done.push(`${one!.what} ${taken ? 'taken' : 'refused'}`);
    lastAnswer = ++clock;
    one!.answer(taken);
  };

  // The switcher's line, and what it does with a space chosen (SpaceSwitcher.tsx).
  let line = false;
  let stop: (() => void) | undefined;
  function draw(now: boolean) {
    stop?.();
    line = now;
    stop = now
      ? whenFinished(() => {
          if (onItsWay > 0 || held() || lost.length > 0) fault(`the line went with ${onItsWay} on their way, ${lost.length} lost and ${held() ? 'something' : 'nothing'} held`);
          draw(false);
        })
      : undefined;
  }
  let choosing = 0;
  let toldAlready = false;
  let gone = false;
  function choose() {
    done.push(line ? 'choose again' : 'choose');
    if (choosing === 0) {
      toldAlready = line;
      // What was refused before has been said.
      if (!line) [lost, counts] = [[], 0];
    }
    const left = leaveFor('/teams/cuba/research', line);
    choosing += 1;
    draw(false);
    void left.then((went) => {
      choosing -= 1;
      if (went) gone = true;
      else {
        stayed.count += 1;
        draw(true);
      }
    });
  }
  vi.mocked(browser.open).mockImplementation(() => {
    if (dialog) fault('the page went with a dialog open');
    if (toldAlready) return;
    if (onItsWay > 0 || held() || lost.length > 0) fault(`the page went with ${onItsWay} on their way, ${lost.length} lost and ${held() ? 'something' : 'nothing'} held`);
    // What is typed after the last answer is sent as the browser takes the page.
    if (fields.some(({ state }) => state.unsent && state.typed < lastAnswer)) fault('the page went with words unsent');
  });

  let last: Promise<unknown> = Promise.resolve();
  const acts: [weight: number, act: () => void | Promise<void>][] = [
    [16, () => void (done.push('change'), make('change')())],
    [8, () => {
      done.push('one behind the last');
      const [send, before] = [make('one behind'), last];
      last = random() < 0.5 ? underWay(() => before.then(send, send)) : before.then(send, send);
    }],
    [5, () => void (done.push('visit noted'), make('visit', { said: false })())],
    [10, () => {
      done.push('type');
      Object.assign(fields[below(2)]!.state, { unsent: true, refused: false, typed: ++clock });
    }],
    [5, () => {
      done.push('pause');
      fields[below(2)]!.send();
    }],
    [5, () => {
      done.push('put back');
      Object.assign(fields[below(2)]!.state, { unsent: false, refused: false });
    }],
    [6, () => {
      done.push(dialog ? 'close' : 'open');
      if (dialog) return close();
      dialog = document.body.appendChild(document.createElement('dialog'));
      dialog.setAttribute('open', '');
    }],
    [12, () => void (dialog || choose())],
    [26, () => void (unanswered.length > 0 && answer(below(unanswered.length), random() < 0.6))],
    [7, async () => {
      done.push('ten seconds');
      await pass(10_100);
    }],
  ];
  for (let step = 0; step < steps && !gone && wrong === null; step += 1) {
    let at = below(100);
    await acts.find(([weight]) => (at -= weight) < 0)![1]();
    const time = [0, 20, 600][below(3)]!;
    await pass(time);
    if (time === 600 && line && onItsWay === 0 && !held() && counts === 0) fault('the line stays for nothing');
  }

  // Everything is answered and taken then, what is held let go, and a change made after that: there is nothing to stay for.
  for (let round = 0; round < 40 && !gone && wrong === null; round += 1) {
    close();
    putBack();
    while (unanswered.length > 0) answer(0, true);
    if (round === 20) void make('change')();
    await pass(300);
  }
  if (!gone && wrong === null) {
    await pass(11_000);
    if (line) fault('the line stays for good');
    choose();
    await pass(100);
    if (!gone) fault('the page never goes');
  }

  // The page's own account goes on into the next sequence, so this one ends with nothing on its way.
  close();
  putBack();
  cleanup();
  stop?.();
  for (let round = 0; round < 100 && onItsWay > 0; round += 1) {
    while (unanswered.length > 0) answer(0, true);
    await pass(5);
  }
  if (onItsWay > 0) fault('a change was never sent');
  await pass(11_000);
  return wrong;
}

it('goes with nothing on its way, held or lost that its reader wasn’t told of, and says so for as long as there is any', { timeout: 120_000 }, async () => {
  const stayed = { count: 0 };
  for (let seed = 1; seed <= sequences; seed += 1) expect(await play(seed, stayed)).toBeNull();
  // It did stay, and often.
  expect(stayed.count).toBeGreaterThan(sequences / 2);
});
