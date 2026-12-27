// What a page has under way (PLAN's S39a): the changes it has made, sent or waiting their turn, and the files it is having made,
// is making or is sending. Another space is another page, and this one would take with it what it had not heard back, so the
// way there (shell/leaving.ts) waits for each to be answered, and reads whether the server refused one. What waits its turn is sent
// only for whoever made it (S39a's follow-up). And whether this page is going, when what it sends has to outlive it.
import { readersTurns } from './reader';

let unanswered = 0;
let begun = 0;
let refused = 0;
/** Whether the page has been busy ever since the server last refused something: what it takes meanwhile was made before that. */
let busySince = false;
/** What waits for the last answer. */
let quiet: (() => void)[] = [];
/** What is told of each change the server refuses, and of each it takes. */
const toldOfRefused = new Set<() => void>();
const toldOfTaken = new Set<() => void>();

/**
 * Has `work` waited for until it is done, whatever comes of it: a change from when it is made, though it waits its turn behind
 * another, and steps of which each is asked on the strength of the one before.
 */
export async function underWay<T>(work: () => Promise<T>): Promise<T> {
  unanswered += 1;
  begun += 1;
  try {
    return await work();
  } finally {
    unanswered -= 1;
    if (unanswered === 0) {
      const told = quiet;
      quiet = [];
      for (const tell of told) tell();
      // By then a change that waited its turn behind this one is on its way.
      setTimeout(() => {
        if (unanswered === 0) busySince = false;
      });
    }
  }
}

/**
 * Counts `work`, a change's request with what it asks first, or a file's, until it is answered, and whether it was taken or
 * refused. `said` is false for one that is waited for and no more, since the reader made no change and the page says nothing of
 * it when it is refused, as a visit for their trail.
 */
export function counted<T>(work: () => Promise<T>, said = true): Promise<T> {
  return underWay(async () => {
    try {
      const answer = await work();
      if (said && !busySince) for (const tell of [...toldOfTaken]) tell();
      return answer;
    } catch (error) {
      if (said) {
        refused += 1;
        busySince = true;
        for (const tell of [...toldOfRefused]) tell();
      }
      throw error;
    }
  });
}

/** What is said of something that was `NeverSent`, which `shell/ReaderChanged.tsx` gives. */
let neverSentLine = '';

export function sayNeverSentWith(line: string): void {
  neverSentLine = line;
}

/** Why what was made on the page wasn't sent when it was to be: someone else may have been at the page since, and have made it. */
export class NeverSent extends Error {
  constructor() {
    super(neverSentLine);
    this.name = 'NeverSent';
  }
}

/**
 * `send`, for what is made on the page now and sent later, as in its turn behind a change that is still to be answered, or after one
 * that was refused. It is sent only if no one else may have come to the page in between (`readersTurns`), and is refused here if
 * someone may, though the page's reader is back: they may not be who made it, and it would be taken as theirs.
 */
export function ifStillTheirs<A extends unknown[], T>(send: (...given: A) => Promise<T>): (...given: A) => Promise<T> {
  const made = readersTurns();
  return (...given) => (made === readersTurns() ? send(...given) : counted(() => Promise.reject<T>(new NeverSent())));
}

/** Whether nothing the page has begun waits for an answer. */
export function nothingUnderWay(): boolean {
  return unanswered === 0;
}

/** How much the page has begun since it opened, which says, asked twice, whether anything was begun in between. */
export function begunSoFar(): number {
  return begun;
}

/** How many changes and files the server has refused this page, or never answered. */
export function refusals(): number {
  return refused;
}

/** Calls `told` of each change and each file the server refuses this page, or never answers, until what this gives is called. */
export function onRefused(told: () => void): () => void {
  toldOfRefused.add(told);
  return () => void toldOfRefused.delete(told);
}

/**
 * Calls `told` of each change the server takes and each file it gives, made since it last refused one, until what this gives is
 * called. One on its way as another was refused, or waiting its turn then, says nothing of that other.
 */
export function onTaken(told: () => void): () => void {
  toldOfTaken.add(told);
  return () => void toldOfTaken.delete(told);
}

/**
 * True once everything under way is answered, a change that waited its turn behind another with the rest, since it is sent as
 * that one is answered; or false after `limit` milliseconds, the server having yet to answer.
 */
export async function everythingAnswered(limit: number): Promise<boolean> {
  let late = false;
  let giveUp = () => {};
  const tooLong = new Promise<void>((done) => (giveUp = done));
  const timer = setTimeout(() => {
    late = true;
    giveUp();
  }, limit);
  do {
    if (unanswered > 0) await Promise.race([new Promise<void>((done) => quiet.push(done)), tooLong]);
    await new Promise((next) => setTimeout(next));
  } while (unanswered > 0 && !late);
  clearTimeout(timer);
  return unanswered === 0;
}

let going = false;

/** Notes whether the page is going: the browser is leaving it, or has come back to it as it was. */
export function noteGoing(now: boolean): void {
  going = now;
}

/**
 * What a change's request says as the page goes, so that the browser sees it through without the page. A browser carries 64 KB
 * at most that way, which is as much as the server takes of one change (`UserDataServices.bodyLimit`).
 */
export function outliving(): { keepalive?: true } {
  return going ? { keepalive: true } : {};
}
