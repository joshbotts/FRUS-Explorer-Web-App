// A field that saves as it is typed, as the app's editor commits each field from its binding: the newest value goes a moment
// after the typing stops, or at once when the field is left, and a value is sent only after the one before it is answered, so
// the newest is what the server keeps. A name waits to be left. A refusal is said, and the field keeps what was typed, which
// the next keystroke or a leave sends again. Each save names the version of the record the field's text was read from (S38d):
// the record's while the field shows what the record holds, kept while it shows text of its own. One refused because the
// record changed after that says who changed it and when, and waits for the reader: a leave sends nothing, and the next
// keystroke sends it again, from the version the refusal named, the field's owner showing what is there now beside what was
// typed.
//
// A value the record holds needs no save, put back to it or made so by someone else, and nothing refused before is then wanted
// of the field; until then what was typed is noted for as long as the page is open, though the field goes (S39c, `unsaved.ts`).
// A save that got no answer may have been taken all the same, and a refusal may tell of a change the page has yet to read, so
// what is put back after either is a change like any other. And what was typed before someone else may have been at the page
// waits as a refusal has it wait, since it may be theirs (whoseWords.ts): for a keystroke, or for Enter or a button that asks for it.
// What was typed, what is on its way and what was refused are kept together here, apart from the screen, for every order they
// come in (useSaver.model.test.tsx).
import { useEffect, useLayoutEffect, useState, useSyncExternalStore } from 'react';
import { NeverSent } from '../api/changes';
import { ApiError, errorMessage } from '../api/client';
import { readersTurns } from '../api/reader';
import { versionNamed } from '../api/recordVersions';
import { copy } from '../copy';
import { announce } from './announce';
import { useSentOnLeaving } from './leaving';
import { changedRecordOf } from './recordChanged';
import { holdWords, letGoWords } from './unsaved';
import { goesByDone, refusalOfWords } from './whoseWords';

/** How long the typing pauses before the field saves, in milliseconds. */
export const saveDelay = 500;

/** What a field saves: its text, or a text with its formatting. */
type Typed = string | { text: string };
const wordsOf = (value: Typed) => (typeof value === 'string' ? value : value.text);

type Save<T> = (value: T, version: number | undefined) => Promise<unknown>;

/** The record a field saves to, as the page has it, and when the field does. */
interface SavedTo<T> {
  /** The record's version. */
  version?: number;
  /** What the record holds, by which a change of one with no version is seen. */
  record?: string;
  /** When the page last read the record, as React Query's `dataUpdatedAt`: a name left empty is put back once it has since a save with no answer. */
  readAt?: number;
  /** Whether the field shows what the record holds, so that what is typed next is a change of this version. */
  shown?: boolean;
  /** Whether the record holds a value already. */
  holds?: (value: T) => boolean;
  /** Whether two values are one to the record. */
  same?: (one: T, other: T) => boolean;
  /** Whether a value is none to save, as a name with nothing in it: the field left with it, the record's stands. */
  needless?: (value: T) => boolean;
  /** How long the typing pauses before a save, `saveDelay` unless given; null for a field that saves once it is left. */
  pause?: number | null;
}

/**
 * Whether a save that failed may have been taken: there was no answer, or one that tells only that something went wrong. A 503
 * says that the server, or what stands before it, didn't take the request up.
 */
const mayBeTaken = (error: unknown) => !(error instanceof ApiError) || (error.status >= 500 && error.status !== 503);

/** What a field shows of its saving. */
interface Saving {
  /** Whether what was typed is still to be saved: it waits, is on its way or was refused. */
  pending: boolean;
  /** Why it was refused. */
  failure: string | null;
  /** Whether that was because the record had changed, and the page has read it again since. */
  stale: boolean;
  /** Whether the page is still drawn with the record as it was before the last save, or before the change a refusal told of. */
  ahead: boolean;
}

/** One field's saving, from its first drawing to the answer to its last save, which may come after the field has gone. */
function savingOf<T extends Typed>(save: Save<T>, to: SavedTo<T>) {
  /** What was typed last, until a save has taken it or the record is found to hold it. */
  let typed: { value: T } | null = null;
  /** The save on its way, what it takes and its answer. */
  let onItsWay: { value: T } | null = null;
  let answered: Promise<void> = Promise.resolve();
  /** What the last save left the record with, until the page is drawn with the record as it is since. */
  let left: { value: T } | null = null;
  /** The saves since the last one taken that failed with no word of whether the record has them, the version each named, and when. */
  let perhaps: { value: T; from: number | undefined; at: number }[] = [];
  /** The version the next save names. */
  let read = to.version;
  /** The version that a refusal said the record is at, until the page has it. */
  let toldOf: number | undefined;
  /** Why the last save was refused, and what it was to take. */
  let refusal: { of: { value: T }; error: unknown; said: string; stale: boolean } | null = null;
  /** After a refusal because the record had changed: what was typed waits for the reader's next keystroke. */
  let heldBack = false;
  /**
   * The pause was over, or the field left, too soon: what was typed since a save goes once that is answered, and a field left
   * with nothing to save shows the record's once it is certain what that is.
   */
  let due = false;
  let timer: ReturnType<typeof setTimeout> | undefined;
  /** Whether the field is on the page: one gone before its save was refused says so through the page's announcer. */
  let onPage = false;
  /** How many times the page's reader had gone from it or come back, or may have, as what is typed was last typed or asked for. */
  let claimed = 0;
  let saving: Saving = { pending: false, failure: null, stale: false, ahead: false };
  const field = {};
  const told = new Set<() => void>();

  function tell(): void {
    const now = {
      pending: typed !== null,
      failure: refusal && (refusal.stale ? `${refusal.said} ${copy.recordChanged.keptTyped}` : refusalOfWords(refusal.error)),
      stale: refusal !== null && refusal.stale && !isBehind(),
      ahead: left !== null || isBehind(),
    };
    if (now.pending === saving.pending && now.failure === saving.failure && now.stale === saving.stale && now.ahead === saving.ahead) return;
    saving = now;
    for (const each of [...told]) each();
  }

  /** Whether what was typed may be someone else's, who may have been at the page since. */
  const inDoubt = (): boolean => claimed !== readersTurns();
  /** Has it be theirs who type it now, or ask for it to be saved, and says no more that it may be someone else's. */
  function claim(): void {
    claimed = readersTurns();
    if (refusal?.error instanceof NeverSent) refusal = null;
  }

  const isSame = (one: T, other: T): boolean => (to.same ?? Object.is)(one, other);
  /** Whether the page has yet to read the record again after a refusal told of its change. */
  const isBehind = (): boolean => toldOf !== undefined && to.version !== undefined && to.version < toldOf;
  /** Whether the page has the record at a version later than this one, which a save that named it would have made, or another in its place. */
  const isPast = (from: number | undefined): boolean => from !== undefined && to.version !== undefined && to.version > from;
  /** Whether the record holds a value already, whatever became of the saves that got no answer. */
  const isHeld = (value: T): boolean =>
    (left ? isSame(left.value, value) : !isBehind() && (to.holds?.(value) ?? false)) &&
    perhaps.every((each) => isPast(each.from) || isSame(each.value, value));
  /**
   * Whether the page has the record as it is, for all that this field's saves have done or been told: read again since each that
   * got no answer, or as that would have left it. A name to be put back asks no more; `isHeld` does, since words typed as the
   * record's are sent where that is in doubt, and the answer tells.
   */
  const isCertain = (): boolean =>
    left === null &&
    !isBehind() &&
    perhaps.every((each) => isPast(each.from) || (to.readAt ?? 0) > each.at || (to.holds?.(each.value) ?? false));

  /** What was typed needs no save, and nothing refused before is wanted of the field. */
  function settle(): void {
    clearTimeout(timer);
    if (typed) letGoWords(wordsOf(typed.value));
    typed = null;
    refusal = null;
    heldBack = false;
    due = false;
  }

  /** Saves what was typed: the pause is over, or the field left. */
  function send(): void {
    clearTimeout(timer);
    // What is on its way itself isn't sent again at once, should it be refused.
    due = onItsWay !== null && typed !== onItsWay;
    if (onItsWay || !typed) return;
    if (to.needless?.(typed.value)) {
      due = !isCertain();
      if (!due) settle();
    } else if (!heldBack) {
      if (inDoubt()) keep(typed);
      else {
        onItsWay = typed;
        answered = attempt(typed);
      }
    }
    letGoDoubtful();
    tell();
  }

  /** Keeps what was typed in the field, which says that it isn't saved: someone else may have typed it. */
  function keep(doubtful: { value: T }): void {
    const error = new NeverSent();
    refusal = { of: doubtful, error, said: error.message, stale: false };
    // It goes with its field, which has nowhere of its own to say so.
    if (!onPage) announce(copy.whosePage.goneTyped);
  }

  /** Holds such words for no one, once their field has gone. */
  function letGoDoubtful(): void {
    if (typed && !onPage && inDoubt()) letGoWords(wordsOf(typed.value));
  }

  async function attempt(sent: { value: T }): Promise<void> {
    try {
      await save(sent.value, read);
      left = sent;
      perhaps = [];
      refusal = null;
      if (typed === sent) {
        typed = null;
        letGoWords(wordsOf(sent.value));
      }
    } catch (error) {
      if (!(error instanceof NeverSent)) refused(sent, error);
      // It waited its turn, and someone else may have been at the page by then.
      else if (typed === sent && inDoubt()) keep(sent);
      else {
        // What is there now was typed since, by who is there, the same words too, and goes by itself.
        refusal = null;
        due ||= typed === sent;
      }
    }
    onItsWay = null;
    // What was typed meanwhile may be what the record now has, or has still.
    if (typed && isHeld(typed.value)) settle();
    else if (due) send();
    letGoDoubtful();
    tell();
  }

  /** Notes why a save wasn't taken, or may not have been, which the field says, or the page once it has gone. */
  function refused(sent: { value: T }, error: unknown): void {
    const record = changedRecordOf(error);
    if (record && to.version !== undefined) {
      toldOf = read = record.version.number;
      left = null;
    }
    if (mayBeTaken(error)) perhaps.push({ value: sent.value, from: versionNamed(error) ?? read, at: Date.now() });
    const said = errorMessage(error);
    // What the field said of these words before it went isn't said again.
    if (!onPage && (refusal?.of !== sent || refusal.said !== said)) announce(said);
    refusal = { of: sent, error, said, stale: record !== null };
    heldBack = record !== null;
  }

  return {
    /** The field as it is drawn now, which what is typed next is by. */
    follow(newest: Save<T>, now: SavedTo<T>): void {
      const moved = now.version !== to.version || now.record !== to.record;
      [save, to] = [newest, now];
      if (left && (moved || to.holds?.(left.value))) left = null;
      if (!isBehind()) {
        toldOf = undefined;
        if (to.shown) read = to.version;
      }
      if (typed && !onItsWay) {
        if (isHeld(typed.value)) settle();
        else if (due) send();
      }
      tell();
    },
    change(value: T): void {
      clearTimeout(timer);
      // The same as is on its way needs no save of its own.
      typed = onItsWay && isSame(onItsWay.value, value) ? onItsWay : { value };
      claim();
      holdWords(field, wordsOf(value));
      heldBack = false;
      due = false;
      if (!onItsWay && isHeld(value)) settle();
      else if (typed !== onItsWay && to.pause !== null) timer = setTimeout(send, to.pause ?? saveDelay);
      tell();
    },
    send,
    /** Enter, or a button, asks for what was typed to be saved: it is theirs who pressed it, and goes as it does once the field is left. */
    submit(): void {
      claim();
      send();
    },
    async sendAndWait(anyway = false): Promise<unknown> {
      if (anyway) {
        heldBack = false;
        claim();
      }
      send();
      while (onItsWay) await answered;
      return refusal?.error ?? null;
    },
    /** The field goes, or its page: what was typed is sent, but not a name just as the server refused it a moment ago. */
    sendAsItGoes(): void {
      if (goesByDone()) claim();
      if (to.pause !== null || refusal?.of !== typed || mayBeTaken(refusal?.error) || inDoubt()) send();
    },
    /** Whether what is still to be saved may be someone else's, so that it waits for whoever is there. */
    inDoubt: () => typed !== null && inDoubt(),
    /** Whether the field holds words that no save on its way takes. */
    holdsUnsent: () => typed !== null && typed !== onItsWay && !to.needless?.(typed.value),
    standsOnPage(): () => void {
      onPage = true;
      return () => {
        onPage = false;
      };
    },
    now: () => saving,
    subscribe(tellThem: () => void): () => void {
      told.add(tellThem);
      return () => void told.delete(tellThem);
    },
  };
}

export function useSaver<T extends Typed>(
  save: Save<T>,
  to: SavedTo<T> = {},
): Saving & {
  /** A new value: saved after the pause. */
  change: (value: T) => void;
  /** Saves the value waiting, now: the field was left. */
  flush: () => void;
  /** The same, asked for by Enter or a button: it is theirs who pressed it. */
  submit: () => void;
  /** Saves it, and gives why it isn't saved, or null once it is; `anyway`, though it waits for the reader's next keystroke. */
  saved: (anyway?: boolean) => Promise<unknown>;
  /** Whether what is still to be saved may be someone else's, who has been at the page since it was typed. */
  inDoubt: () => boolean;
} {
  const [field] = useState(() => savingOf(save, to));
  // As the page is drawn, before anything more is typed.
  useLayoutEffect(() => field.follow(save, to));
  useEffect(() => field.standsOnPage(), [field]);
  const saving = useSyncExternalStore(field.subscribe, field.now);
  // A field that goes, its row deleted, its dialog closed or its page left, sends what it was given.
  useSentOnLeaving(field.sendAsItGoes, field.holdsUnsent);
  return { ...saving, change: field.change, flush: field.send, submit: field.submit, saved: field.sendAndWait, inDoubt: field.inDoubt };
}

/** Whether two texts are one to a record that keeps a text without the spaces at its ends. */
export const sameTrimmed = (one: string, other: string): boolean => one.trim() === other.trim();

/**
 * A field of plain text that saves itself: the words its record holds, `held`, which it follows as they change, until the
 * reader types, and then theirs, which nothing takes from them until they are saved. One that is told whether it is `focused`
 * follows no change until it is left, and then shows the record's own words; one that isn't keeps a space typed at the end of
 * them, since its reader may be about to type after it.
 */
export function useSavedText({
  held,
  save,
  same = Object.is,
  focused,
  ...to
}: { held: string; save: Save<string>; focused?: boolean } & Pick<SavedTo<string>, 'version' | 'readAt' | 'same' | 'needless' | 'pause'>) {
  const [text, setText] = useState(held);
  const saver = useSaver(save, { ...to, record: held, same, shown: same(text, held), holds: (typed) => same(typed, held) });
  if (!focused && !saver.pending && !saver.ahead && (focused === false ? text !== held : !same(text, held))) setText(held);
  return {
    text,
    /** Whether the words are still to be saved, for the field's `data-unsaved`. */
    unsaved: saver.pending,
    failure: saver.failure,
    /** What the record holds now, where they were refused because that had changed. */
    nowReads: saver.stale && !same(text, held) ? held : null,
    type: (words: string) => {
      setText(words);
      saver.change(words);
    },
    leave: saver.flush,
    submit: saver.submit,
    saved: saver.saved,
    inDoubt: saver.inDoubt,
  };
}
