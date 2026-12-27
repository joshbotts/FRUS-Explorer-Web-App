// A field that saves itself (useSaver.ts), against a model of it (PLAN's S39c). What such a field shows, says and sends turns
// on the order in which its reader types, puts back and leaves, the server takes a save, refuses it or loses the answer,
// someone else changes the record, and the page reads it again. Four fields each kept their own account of that, and each was
// wrong in some order. So this takes these in random orders, the same for a seed each time, with a server that keeps the
// record and refuses a change made from a version it has passed. Whatever the order, a field never shows words as saved while
// the record holds something else, or may, as far as its reader's own saves, their refusals and the page's reading go; never
// drops what was typed, and sends it, though the field goes; never undoes someone else's change before its reader has been
// told of it, nor puts what was typed over someone else's words before there was time to read them, nothing typed meanwhile,
// but over what it was typed in place of; doesn't wait where nothing of anyone's is replaced; is not refused twice for one
// change; says what the record reads now only once the page has read it; sends nothing the record holds, nor what was refused
// just as it was; and says that something is unsaved for no longer than something is. The field goes from the page and comes
// back to it, at any moment (S39c's follow-up): it has what was typed in it then, and why that isn't saved; one save alone is
// on its way for it at a time, so that the record is left with the newest words; and while it is gone, the page tells of what
// was refused, and why, once that is known and for as long as it is so. Its reader says in another form what it is to hold,
// which goes in its turn and is taken or isn't: what was typed before isn't sent after that, and goes for good once it is
// taken, while what is typed since, or asked for, stays, and ends over it. And once someone else may have been at the page
// (S39a's follow-up), what was typed before that, which may be theirs, is never sent until its reader types there again or
// asks for it, by Enter or a button; the field says so, for as long as that is so, or the page does once the field has gone;
// and it is offered to no one then. A seed that fails says what was done, to be made a test of its own in useSaver.test.tsx.
import { act, cleanup, renderHook } from '@testing-library/react';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { fromVersion, noteNamed } from '../api/recordVersions';
import { NeverSent } from '../api/changes';
import { ApiError } from '../api/client';
import { forgetTheReader, noteOthersMayHaveBeen, noteReader } from '../api/reader';
import { copy } from '../copy';
import { numbers } from '../test/random';
import { forgetWords, insteadOf, unsavedField, wordsLeft, wordsToTell } from './unsaved';
import { readingTime, useSavedText } from './useSaver';
import { doneWith } from './whoseWords';

const sequences = 4000;
const steps = 24;
const pause = 500;

beforeEach(() => void vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] }));
afterEach(() => vi.useRealTimers());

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
  tooSoon: 0,
  inTime: 0,
  noOnes: 0,
  noOnesLater: 0,
  putBackOnItsWay: 0,
  putBackInDoubt: 0,
  putBackBehind: 0,
  againOnItsWay: 0,
  leftEmptyInDoubt: 0,
  others: 0,
  neverSent: 0,
  kept: 0,
  keptThenSaved: 0,
  goneOnItsWay: 0,
  goneWithNewer: 0,
  goneByDone: 0,
  goneTold: 0,
  goneRefused: 0,
  goneTriedAgain: 0,
  goneThenTaken: 0,
  goneDoubted: 0,
  goneThenDoubted: 0,
  goneForGood: 0,
  setElsewhere: 0,
  setElsewhereOnItsWay: 0,
  setElsewhereInVain: 0,
  setElsewhereThenLeft: 0,
  setElsewhereThenTyped: 0,
  setElsewhereThenAsked: 0,
  backUnsaved: 0,
  backOnItsWay: 0,
  backWithNewer: 0,
  backToItsWords: 0,
};

/**
 * How a save is answered: `lost`, the server took it and its answer never came; `unsent`, it never came to the server; `failed`,
 * the server didn't take it, and says only that something went wrong; `neverSent`, the page kept it back as it waited its turn, since
 * someone else may have been there.
 */
type How = 'taken' | 'busy' | 'tooLong' | 'failed' | 'lost' | 'unsent' | 'neverSent';
const refusals = { busy: [503, 'STORE_BUSY', 'Busy.'], tooLong: [400, 'NAME_TOO_LONG', 'Too long.'], failed: [500, 'INTERNAL_ERROR', 'Failed.'] } as const;
type Thing = [often: number, does: () => void | Promise<void>];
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

  // The server's record, and the page's copy of it, which its own saves' answers and its own reading bring up to date; and whether
  // someone else wrote what it holds.
  const server = { held: 'A', version: 1 };
  let written = false;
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
   * The save of another form that says what the field is to hold, once it is on its way: how it is answered, when it is its turn; whether
   * what is in the field has been typed or asked for since; and whether the page has said why that isn't saved, or the field's own save has
   * been answered with it. A record's changes go in turn, so each waits for those sent before it.
   */
  let form: { answer: ((how: How) => void) | null; saidSince: boolean; saidWhy: boolean } | null = null;
  let formAnswered: Promise<unknown> = Promise.resolve();
  let fieldAnswered: Promise<unknown> = Promise.resolve();
  const isFormOnItsWay = () => form !== null;
  /** Whether that has said otherwise since what is in the field was typed. */
  const isSetAside = () => form !== null && !form.saidSince;
  /** Whether a save of the field's own waits for that, and whether one is on its way at all. */
  let inTurn = false;
  const isOnItsWay = () => inTurn || answers.length > 0;
  /**
   * What the record holds as far as its reader knows, or would had each answer come: what their last save left there, or what
   * the page has read since; null once a refusal has told of someone else's change, until the page has read it.
   */
  let theirs: { held: string | null; version: number } = { ...server };
  /** The same as the field itself has been told of it, which a lost answer tells nothing. */
  let known = theirs;
  /** The latest version a refusal has named, and the latest named by one that its reader was told of, as they aren't of words they have given up. */
  let [told, toldThem] = [0, 0];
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
  /** The last of the typings that wait for their reader, who hadn't been told of someone else's change as they typed, or hadn't had the time to read it. */
  let waiting = 0;
  /** The words that what was typed is in place of: those the field showed before, its own last save left, or its reader has answered. */
  let over = server.held;
  /** Whether `held` is just that, or what the field sent since and got no answer for. */
  const theirsAlready = (held: string) => [over, ...unclear.map((each) => each.value)].some((value) => same(value, held));
  /** Whether what was refused since the record had changed waits for its reader's answer, and whether they have given one that couldn't count. */
  let heldBack = false;
  let wanted = false;
  /** What the field says of that change, and since when, with nothing typed. */
  let inView: { says: string; since: number } | null = null;
  /** The saves with no clear answer since the last one taken, and the version each was made from: the page can't tell that one wasn't taken until it has a later one. */
  let unclear: { value: string; from: number }[] = [];
  /** Whether one of those may have left the record with something other than `value`, for all that the page is drawn with. */
  const doubted = (value: string) => unclear.some((each) => drawn.version <= each.from && !same(each.value, value));
  const id = `P${seed}${kind}`;
  const called = { key: `visitPlan/${id}/name`, label: 'Archives Visit name', of: 'College Park' };
  /** Whether the field has gone from the page, and whether the page told of its words when they were last looked at. */
  let gone = false;
  let wasGone = false;
  let stood = false;
  /**
   * How many times someone else may have been at the page; and how many of them were before the words were last typed, or asked for,
   * and before the save on its way was sent.
   */
  let [turns, claimed, sentAt] = [0, 0, 0];
  /** Whether what was typed may be someone else's. */
  const doubtful = () => typed !== null && claimed !== turns;
  /** Whether it is what the server refused last, and not for a change of the record's. */
  const isAsRefused = () => refused !== null && (refused.how === 'tooLong' || refused.how === 'busy') && refused.typing === typings;
  forgetTheReader();
  noteReader('eli');

  function save(value: string, version: number | undefined): Promise<unknown> {
    if (isOnItsWay()) fault('two saves were on their way at once');
    if (isSetAside()) fault(`it sent ${JSON.stringify(value)}, and another form has said otherwise since`);
    if (typed === null || !same(value, typed)) fault(`it sent ${JSON.stringify(value)}, which wasn't typed last`);
    if (doubtful()) fault(`it sent ${JSON.stringify(value)}, which someone else may have typed`);
    if (theirs.held !== null && drawn.version >= theirs.version && same(value, theirs.held) && !doubted(value)) fault(`it sent ${JSON.stringify(value)}, which the record holds`);
    if (!acted && isAsRefused()) fault(`it sent ${JSON.stringify(value)} again just as it was refused`);
    sent = typings;
    sentAt = turns;
    sending = value;
    cameOfIt = null;
    const refusedAs = (refuse: (error: Error) => void, how: How | 'stale', error: Error, from: number) => {
      cameOfIt = how;
      // One never sent is said to be where it is the last typed, and may be someone else's; it is sent by itself otherwise, once it may be.
      if (form) form.saidWhy = how !== 'neverSent' || (sent === typings && doubtful());
      refused = { typing: sent, how, said: error.message };
      if (how === 'failed' || how === 'lost' || how === 'unsent') unclear.push({ value, from });
      // As the page's own way of sending a change does.
      noteNamed(error, from);
      refuse(error);
    };
    const answeredBy = (named: number | undefined) =>
      new Promise<{ version: number }>((take, refuse) => {
        const from = named!;
        inTurn = false;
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
          if (how === 'neverSent') {
            refusedAs(refuse, how, new NeverSent(), from);
            return;
          }
          if (from !== server.version) {
            met.stale += 1;
            // Lost, it says nothing of the change, and nothing is read again.
            if (how === 'lost') {
              refusedAs(refuse, how, new TypeError('No answer.'), from);
              return;
            }
            if (from < toldThem) fault(`it was refused from version ${from}, when a refusal had named version ${toldThem}`);
            told = server.version;
            if (typed !== null) toldThem = told;
            if (server.version > theirs.version) theirs = { held: null, version: server.version };
            if (server.version > known.version) known = { held: null, version: server.version };
            const record = { kind: 'visitPlan', id, version: { number: server.version, changedBy: null, changedAt: null, madeBy: null, madeAt: null } };
            // The refusal says who changed the record, and has it read again.
            seen.add(server.version);
            page = { ...server, readAt: later() };
            waiting = typings;
            [heldBack, wanted] = [true, false];
            refusedAs(refuse, 'stale', new ApiError(409, { code: 'RECORD_CHANGED', detail: 'Changed.', record } as never), from);
            return;
          }
          if (version !== undefined && !seen.has(version)) fault(`${JSON.stringify(value)} was put over version ${version}, which its reader hadn't seen`);
          if (!same(value, server.held)) {
            // What was typed in place of these very words, or after the field had sent them itself and got no answer, is over no one's unseen.
            if (written && !theirsAlready(server.held)) {
              fault(`${JSON.stringify(value)} was put over ${JSON.stringify(server.held)}, which its reader had no time to read`);
            }
            server.held = value.trim();
            written = false;
          }
          server.version += 1;
          seen.add(server.version);
          theirs = { ...server };
          if (how === 'lost') {
            refusedAs(refuse, how, new TypeError('No answer.'), from);
            return;
          }
          page = { ...server, readAt: later() };
          known = theirs;
          over = value;
          cameOfIt = how;
          if (form) form.saidWhy = false;
          unclear = [];
          if (gone && sent === typings) met.goneThenTaken += 1;
          take({ version: server.version });
        });
      });
    const sends = () => fromVersion('visitPlan', id, version, answeredBy, (made) => made.version);
    inTurn = isFormOnItsWay();
    const saved = inTurn ? formAnswered.then(sends) : sends();
    fieldAnswered = saved.catch(() => {});
    return saved;
  }

  const blank = (value: string) => value.trim() === '';
  let drawn = page;
  const onThePage = () =>
    renderHook(({ held, version, readAt }) => useSavedText({ called, held, version, readAt, save, same, needless: blank, pause: kind === 'typed' ? pause : null }), {
      initialProps: drawn,
    });
  let hook = onThePage();
  const field = () => hook.result.current;
  const isDrawnWithThePage = () => {
    drawn = page;
    // A copy read before their last save was taken, whose answer never came, tells nothing of it.
    if (drawn.version >= theirs.version) theirs = { ...drawn };
    if (drawn.version >= known.version) known = { ...drawn };
  };
  const settle = () => act(async () => void (await vi.advanceTimersByTimeAsync(0)));
  const draw = async () => {
    if (gone) return;
    isDrawnWithThePage();
    goesOnByItself();
    hook.rerender(drawn);
    await settle();
  };
  /** Whether the record, as the page is drawn with it, holds nothing that someone else wrote and its reader has yet to see. */
  const isNoOnes = () => drawn.version >= told && theirsAlready(drawn.held);
  /** What was typed since a refusal goes by itself once the page has read that it was for something else in the record. */
  function goesOnByItself(): void {
    if (!heldBack || !wanted || !isNoOnes()) return;
    met.noOnesLater += 1;
    [heldBack, waiting, over] = [false, 0, drawn.held];
  }
  /** What its reader types, or asks for with a button, as far as it is their answer to what was refused. */
  function isAnswered(typing: boolean): void {
    if (!heldBack) return;
    // They are in view once the page has read them, however long that takes.
    const inTime = drawn.version >= told && inView !== null && Date.now() - inView.since >= readingTime;
    if (isNoOnes() || inTime) {
      met[isNoOnes() ? 'noOnes' : 'inTime'] += 1;
      [heldBack, waiting, over] = [false, 0, drawn.held];
    } else {
      if (drawn.version >= told) met.tooSoon += 1;
      [wanted, waiting] = [true, typings];
    }
    if (typing && inView) inView.since = Date.now();
  }

  /** What waits is asked for by a button, and so is what its reader says last; what is on its way itself goes before another form's as it is. */
  const isAskedFor = () => {
    if (form && (!isOnItsWay() || sent < typings)) form.saidSince = true;
  };

  /** How the save on its way is answered, if there is one. */
  const answered = (): How =>
    sentAt !== turns && below(3) === 0
      ? 'neverSent'
      : (['taken', 'taken', 'taken', 'taken', 'busy', 'tooLong', 'failed', 'lost', 'unsent'] as const)[below(9)]!;
  /** What may happen whether or not the field is on the page. */
  const things: Thing[] = [
    [3, async () => {
      done.push('pause');
      await act(async () => void (await vi.advanceTimersByTimeAsync(pause)));
      if (kind === 'typed') leftSince = true;
    }],
    [2, async () => {
      done.push('someone else may have been there');
      if (stood && !doubtful()) met.goneThenDoubted += 1;
      turns += 1;
      noteOthersMayHaveBeen();
      await settle();
    }],
    [5, async () => {
      const how = answered();
      const answer = answers.shift();
      if (!answer) return;
      done.push(how);
      await act(async () => answer(how));
      await settle();
    }],
    [2, () => {
      const theirs = words[below(3)]!;
      if (!same(theirs, server.held)) written = true;
      server.held = theirs;
      server.version += 1;
      met.others += 1;
      done.push(`someone writes ${server.held}`);
    }],
    [2, () => {
      server.version += 1;
      done.push('someone changes something else');
    }],
    [3, async () => {
      done.push('two seconds');
      await act(async () => void (await vi.advanceTimersByTimeAsync(readingTime)));
      if (kind === 'typed') leftSince = true;
    }],
    [3, async () => {
      done.push('read again');
      const was = !gone && field().unsaved;
      page = { ...server, readAt: later() };
      await draw();
      if (was && !field().unsaved) met.settledByOthers += 1;
    }],
    [1, async () => {
      done.push('the window is left');
      // Which sends a field that waits for it, or that failed before; but not a name just as the server refused it.
      if (kind === 'typed' || !isAsRefused()) acted = true;
      leftSince = true;
      const waited = !isOnItsWay();
      if (isSetAside() && waited && waits()) met.setElsewhereThenLeft += 1;
      await act(async () => unsavedField(called.key)?.send());
      if (gone && waited && isOnItsWay()) met.goneTriedAgain += 1;
    }],
    [1, () => {
      done.push('the window is back in view');
      // What was said meanwhile, no one had read.
      inView = null;
      act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    }],
  ];
  /** What its reader does in it, or on the page it is on. */
  const inTheField: Thing[] = [
    [5, () => {
      const value = words[below(words.length)]!;
      done.push(`type ${JSON.stringify(value)}`);
      if (isOnItsWay() && same(value, page.held)) met.putBackOnItsWay += 1;
      const again = isOnItsWay() && sending !== null && same(value, sending);
      if (again && sent < typings) met.againOnItsWay += 1;
      if (!isOnItsWay() && same(value, drawn.held) && theirs.held !== null && !same(value, theirs.held)) met.putBackInDoubt += 1;
      if (!isOnItsWay() && same(value, drawn.held) && theirs.held === null) met.putBackBehind += 1;
      if (isSetAside() && !again) met.setElsewhereThenTyped += 1;
      // What is on its way still, with nothing typed after it, was typed before.
      if (form && !(again && sent === typings)) form.saidSince = true;
      typed = value;
      claimed = turns;
      // The same as is on its way is that typing again.
      typings = again ? sent : typings + 1;
      leftSince = false;
      concluded = false;
      acted = true;
      isAnswered(true);
      act(() => field().type(value));
    }],
    [4, async () => {
      done.push('leave');
      if (field().unsaved && blank(field().text) && (unclear.length > 0 || theirs.held === null)) met.leftEmptyInDoubt += 1;
      acted = true;
      leftSince = true;
      await act(async () => field().leave());
    }],
    [2, async () => {
      const how = below(3) > 0 ? 'enter' : 'press Done';
      done.push(how);
      acted = true;
      leftSince = true;
      claimed = turns;
      if (isSetAside() && !isOnItsWay() && waits()) met.setElsewhereThenAsked += 1;
      isAskedFor();
      if (how === 'press Done') isAnswered(false);
      await act(async () => (how === 'enter' ? field().submit() : void field().saved(true)));
    }],
    [4, async () => {
      done.push('drawn');
      await draw();
    }],
    [2, async () => {
      const byDone = random() < 0.3;
      done.push(byDone ? 'gone by its sheet’s Done' : 'gone');
      if (isOnItsWay()) met[sent < typings && !blank(typed ?? '') ? 'goneWithNewer' : 'goneOnItsWay'] += 1;
      if (byDone && doubtful()) met.goneByDone += 1;
      // It sends what was typed since its last save, but what waits for its reader, and not a name just as the server refused it.
      if (kind === 'typed' || !isAsRefused()) acted = true;
      leftSince = true;
      gone = true;
      if (byDone) claimed = turns;
      if (byDone) isAskedFor();
      await act(async () => (byDone ? doneWith(hook.unmount) : hook.unmount()));
    }],
  ];
  /** And what brings it back, drawn with the record as the page has read it since. */
  const comesBack = async () => {
    done.push('back');
    if (waits()) met[!isOnItsWay() ? 'backUnsaved' : sent < typings ? 'backWithNewer' : 'backOnItsWay'] += 1;
    const was = waits();
    isDrawnWithThePage();
    goesOnByItself();
    // Left empty, it asked for nothing, and shows the record as the page has it, as if it had never been there: what became of a save
    // that got no answer isn't its to say any more.
    if (typed !== null && blank(typed) && !isOnItsWay()) {
      [theirs, unclear] = [{ ...drawn }, []];
      known = theirs;
    }
    [gone, wasGone, stood] = [false, true, false];
    hook = onThePage();
    await settle();
    if (was && !field().unsaved) met.backToItsWords += 1;
  };
  /** Its reader says in another form what it is to hold, which knows the record as the page has it now. */
  const setElsewhere = async () => {
    if (isFormOnItsWay()) return;
    const value = words[below(3)]!;
    done.push(`${value} sent in another form`);
    if (waits()) met[isOnItsWay() ? 'setElsewhereOnItsWay' : 'setElsewhere'] += 1;
    const mine: NonNullable<typeof form> = { answer: null, saidSince: false, saidWhy: stood };
    const from = page.version;
    const answeredBy = (named: number | undefined) =>
      new Promise<{ version: number }>((take, refuse) => {
        mine.answer = (how) => {
          if (how !== 'taken' && how !== 'lost') return refuse(new TypeError('Not taken.'));
          if (named !== server.version) {
            // It is refused, and the record read again.
            page = { ...server, readAt: later() };
            return refuse(new TypeError('Changed.'));
          }
          [server.held, server.version] = [value, server.version + 1];
          // Where its reader isn't told that it was taken, it is to the field what a change of someone else's is.
          written = how === 'lost';
          if (how === 'lost') return refuse(new TypeError('No answer.'));
          seen.add(server.version);
          page = { ...server, readAt: later() };
          // Put back since to what the record held, what is in the field asks for nothing; and one emptied stays so until it is left.
          const stays = mine.saidSince && (waits() || typed === '');
          // What it holds now, a field that has gone isn't told.
          theirs = { ...server };
          if (!stays) typed = null;
          if (!stays && gone) unclear = [];
          take({ version: server.version });
        };
      });
    form = mine;
    const sends = () => fromVersion('visitPlan', id, from, answeredBy, (made) => made.version);
    formAnswered = insteadOf(called.key, () => fieldAnswered.then(sends)).catch(() => {});
    await settle();
  };
  /** And how that is answered, once it is its turn. */
  const answersTheForm = async (how: How) => {
    if (!form?.answer) return;
    const { answer } = form;
    done.push(`the other form ${how}`);
    const waited = isSetAside() && waits();
    form = null;
    await act(async () => answer(how));
    await settle();
    // The answer is the record as the page draws it from then on.
    await draw();
    if (waited && waits()) met.setElsewhereInVain += 1;
  };
  things.push([5, () => answersTheForm((['taken', 'taken', 'taken', 'busy', 'lost', 'unsent'] as const)[below(6)]!)]);
  const back: Thing[] = [[4, comesBack], [2, setElsewhere]];

  /** Whether what was typed last is still to be saved, as far as the field was told before it went and its saves have been since. */
  const waits = () =>
    typed !== null && !concluded && !blank(typed) && !(!isOnItsWay() && known.held !== null && same(typed, known.held) && !doubted(typed));
  /** Whether another form's save is all that it waits for, which the page doesn't say. */
  const saysNoReason = () => isSetAside() && !form!.saidWhy;
  /** Why, as the page tells of it once the field has gone. */
  const why = () => {
    if (doubtful()) return copy.whosePage.goneTyped;
    if (refused?.how === 'stale') return `${refused.said} ${copy.wordsLeft.changed}`;
    return `${refused?.how === 'lost' || refused?.how === 'unsent' ? copy.wordsLeft.noAnswer : refused?.said} ${copy.wordsLeft.other}`;
  };

  /** What holds after every step while the field is gone. */
  function checkGone() {
    inView = null;
    // Saved, or put back to what the record held, it asks for nothing more.
    if ((cameOfIt === 'taken' && sent === typings) || !waits()) concluded = true;
    const lines = wordsToTell();
    // Told once it is refused, and for as long as it is, while it is tried again too; and not while it may be saved yet.
    if (lines.length !== (waits() && (!isOnItsWay() || stood) && !saysNoReason() ? 1 : 0)) fault(`the page tells of ${JSON.stringify(lines.map((each) => each.words))}, with ${JSON.stringify(typed)} ${waits() ? 'unsaved' : 'saved'}`);
    for (const line of lines) {
      if (line.why !== why()) fault(`the page says ${JSON.stringify(line.why)}, for ${JSON.stringify(why())}`);
      if (doubtful() ? line.words !== null : !same(line.words ?? '', typed!)) fault(`the page offers ${JSON.stringify(line.words)}, and ${JSON.stringify(typed)} was typed`);
      if (!stood) met.goneTold += 1;
      if (!stood && doubtful()) met.goneDoubted += 1;
      if (!stood && !doubtful() && !isOnItsWay() && done.at(-1) !== 'gone') met.goneRefused += 1;
    }
    stood = lines.length > 0;
    const held = wordsLeft();
    if (waits() && !doubtful() ? held.length !== 1 || !same(held[0]!, typed!) : held.length > 0) {
      fault(`it holds ${JSON.stringify(held)}, with ${JSON.stringify(typed)} ${doubtful() ? 'in doubt' : waits() ? 'unsaved' : 'saved'}`);
    }
    if (waits() && !doubtful() && !isOnItsWay() && !isSetAside() && sent < typings && waiting < typings && !isAsRefused()) fault(`${JSON.stringify(typed)} was never sent`);
  }

  /** And while it is on the page. */
  function check() {
    if (gone) {
      checkGone();
      return;
    }
    const { text, unsaved, failure, nowReads } = field();
    // What someone else may have typed is said to be, and nothing else is; and it takes the place of what was said before.
    if (failure === copy.whosePage.keptTyped) {
      met.kept += 1;
      if (!doubtful()) fault(`it says that ${JSON.stringify(text)} may be someone else’s, which was typed since`);
      if (cameOfIt === 'stale') cameOfIt = null;
    }
    // What the reader sees of the record: in the field, or beside it.
    if (same(text, drawn.held) || nowReads !== null || isNoOnes()) seen.add(drawn.version);
    if (!unsaved) heldBack = false;
    if (!unsaved || (same(text, drawn.held) && drawn.version >= Math.max(told, known.version))) over = text;
    const says = heldBack ? JSON.stringify(nowReads) : null;
    if (says === null) inView = null;
    else if (inView?.says !== says) inView = { says, since: Date.now() };
    // What needn't wait for its reader is sent once the typing pauses, or the field is left.
    if (leftSince && waits() && !doubtful() && !isOnItsWay() && !isSetAside() && sent < typings && waiting < typings) fault(`${JSON.stringify(typed)} was never sent`);
    // The words typed stand until they are saved, or put back, but for a space at their end once the field has gone and come back,
    // which is nothing to the record; and any are shown as saved only where the record was left with them.
    if (unsaved && typed !== null && (wasGone ? !same(text, typed) : text !== typed)) fault(`the field shows ${JSON.stringify(text)} over the words typed, ${JSON.stringify(typed)}`);
    if (!unsaved && cameOfIt === 'stale') cameOfIt = null;
    if (!unsaved && !concluded) {
      concluded = true;
      if (typed !== null && !blank(typed) && !same(text, typed)) fault(`it dropped ${JSON.stringify(typed)} for ${JSON.stringify(text)}`);
    }
    // With nothing typed, it is as the page has it.
    if (typed === null && (unsaved || !same(text, drawn.held))) fault(`it shows ${JSON.stringify(text)}${unsaved ? ' as unsaved' : ''}, with nothing typed, and the page has ${JSON.stringify(drawn.held)}`);
    if (typed !== null && !unsaved && (theirs.held === null || !same(text, theirs.held))) fault(`it shows ${JSON.stringify(text)} as saved, and the record was left with ${JSON.stringify(theirs.held)}`);
    // A field on the page says for itself why its words aren't saved.
    if (wordsToTell().length > 0) fault(`the page tells of ${JSON.stringify(text)} for it`);
    if (!unsaved && failure !== null) fault('it says why nothing is unsaved');
    if (nowReads !== null && failure === null) fault('it says what the record reads, and not why');
    if (nowReads !== null && (drawn.version < told || !same(nowReads, drawn.held))) fault(`it says the record now reads ${JSON.stringify(nowReads)}, which the page has yet to read`);
    if (nowReads === null && unsaved && cameOfIt === 'stale' && drawn.version >= told && !same(text, drawn.held)) fault('it was refused as the record had changed, and doesn’t say what it now reads');
    if (!unsaved && wordsLeft().length > 0) fault(`it holds ${JSON.stringify(wordsLeft())}, with nothing unsaved`);
    if (unsaved && !blank(text) && !doubtful() && !wordsLeft().some((each) => same(each, text))) fault(`it doesn't hold ${JSON.stringify(text)}, which is unsaved`);
    if (doubtful() && wordsLeft().length > 0) fault(`it offers ${JSON.stringify(wordsLeft())}, which someone else may have typed`);
  }

  for (let step = 0; step < steps && wrong === null; step += 1) {
    const now = [...(gone ? back : inTheField), ...things];
    let pick = below(now.reduce((sum, [often]) => sum + often, 0));
    const [, thing] = now.find(([often]) => (pick -= often) < 0)!;
    later();
    await thing();
    check();
  }

  // Gone for good, everything it sent is answered, and what isn't saved then is told of.
  if (wrong === null && gone && random() < 0.4) {
    met.goneForGood += 1;
    while (answers.length > 0 || isFormOnItsWay()) {
      if (answers.length > 0) {
        const how = answered();
        done.push(how);
        const answer = answers.shift()!;
        await act(async () => answer(how));
        await settle();
      } else await answersTheForm(random() < 0.5 ? 'taken' : 'busy');
      check();
    }
    forgetWords();
    return wrong;
  }
  if (wrong === null && gone) {
    await comesBack();
    check();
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
    while (answers.length > 0 || isFormOnItsWay()) {
      if (answers.length > 0) {
        done.push('taken');
        const answer = answers.shift()!;
        await act(async () => answer('taken'));
        await settle();
      } else await answersTheForm('taken');
      check();
    }
    page = { ...server, readAt: later() };
    await draw();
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
  // Asked for, what was kept is theirs who asks, and is saved; or, over someone else's change, once it is asked for again.
  if (wrong === null && field().failure === copy.whosePage.keptTyped) {
    const kept = field().text;
    const asks = async (how: 'enter' | 'press Done') => {
      done.push(how, 'taken');
      acted = true;
      claimed = turns;
      if (how === 'press Done') isAnswered(false);
      await act(async () => (how === 'enter' ? field().submit() : void field().saved(true)));
      if (answers.length !== 1) fault(`asked for, ${JSON.stringify(kept)} wasn't sent`);
      for (const answer of answers.splice(0)) await act(async () => answer('taken'));
      await settle();
      page = { ...server, readAt: later() };
      await draw();
      check();
    };
    await asks(random() < 0.5 ? 'enter' : 'press Done');
    if (field().unsaved) {
      await act(async () => void (await vi.advanceTimersByTimeAsync(readingTime)));
      await asks('press Done');
    }
    if (field().unsaved || !same(server.held, kept)) fault(`asked for, ${JSON.stringify(kept)} wasn't saved`);
    met.keptThenSaved += 1;
  }
  acted = true;
  hook.unmount();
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
