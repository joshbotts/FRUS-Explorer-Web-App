// A field that saves as it is typed, as the app's editor commits each field from its binding: the newest value goes a moment
// after the typing stops, or at once when the field is left, and a value is sent only after the one before it is answered, so
// the newest is what the server keeps. A name waits to be left. A refusal is said, and the field keeps what was typed, which
// the next keystroke or a leave sends again. Each save names the version of the record the field's text was read from (S38d):
// the record's while the field shows what the record holds, kept while it shows text of its own. One refused because the
// record changed after that says who changed it and when, and waits for the reader: a leave sends nothing, and the field's
// owner shows what is there now beside what was typed. A keystroke, or a button that asks for it, sends it again: at once where
// the change was of something else in the record, since nothing of anyone's is then replaced; and where it was of these very
// words, only once they have been in view for a time with nothing typed (`readingTime`), since the rest of a sentence isn't its
// writer's answer to what they have yet to read.
//
// A value the record holds needs no save, put back to it or made so by someone else, and nothing refused before is then wanted
// of the field; until then what was typed is kept for as long as the page is open, though the field goes, its sheet closed, its
// section folded or a link followed. It is kept by the field's name (unsaved.ts), with what is on its way and what was refused, and
// the field goes on from there as it comes back, so that one saver alone sends what is typed in it, in the order it was typed. While
// it is gone, a line over the screen says what was refused (WordsLeft.tsx). Another form may say what the field is to hold: what was
// typed before waits while that is on its way, and is given up once it is taken, and what is typed since ends over it (`insteadOf`).
// A save that got no answer may have been taken all the same, and a refusal may tell of a change the page has yet to read, so
// what is put back after either is a change like any other. And what was typed before someone else may have been at the page
// waits as a refusal has it wait, since it may be theirs (whoseWords.ts): for a keystroke, or for Enter or a button that asks for it.
// What was typed, what is on its way and what was refused are kept together here, apart from the screen, for every order they
// come in (useSaver.model.test.tsx).
import { useEffect, useLayoutEffect, useState, useSyncExternalStore } from 'react';
import { NeverSent } from '../api/changes';
import { ApiError, errorMessage, mayNoLonger } from '../api/client';
import { readersTurns } from '../api/reader';
import { versionNamed } from '../api/recordVersions';
import { copy } from '../copy';
import { useSentOnLeaving } from './leaving';
import { changedRecordOf } from './recordChanged';
import { type FieldName, noteField, type UnsavedField, unsavedField } from './unsaved';
import { goesByDone, refusalOfWords } from './whoseWords';

/** How long the typing pauses before the field saves, in milliseconds. */
export const saveDelay = 500;

/** How long someone else's words are in view beside what was typed, with nothing typed meanwhile, before a keystroke puts it in their place, in milliseconds. */
export const readingTime = 2000;

/** What a field saves: its text, or a text with its formatting. */
type Typed = string | { text: string };
const wordsOf = (value: Typed) => (typeof value === 'string' ? value : value.text);

type Save<T> = (value: T, version: number | undefined) => Promise<unknown>;

/** The record a field saves to, as the page has it, and when the field does. */
interface SavedTo<T> {
  /** The record's version. */
  version?: number;
  /** What the record holds, as the field shows it. */
  held?: T;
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
  /** Whether the page is still drawn with the record as it was before the last save. */
  ahead: boolean;
}

/** One field's saving, from its first drawing until its record has what was typed in it, which may be after the field has gone. */
function savingOf<T extends Typed>(called: FieldName | null, save: Save<T>, to: SavedTo<T>) {
  /** What was typed last, until a save has taken it or the record is found to hold it. */
  let typed: { value: T } | null = null;
  /** The save on its way, what it takes and its answer. */
  let onItsWay: { value: T } | null = null;
  let answered: Promise<void> = Promise.resolve();
  /** What the last save left the record with, until the page is drawn with the record as it is since. */
  let left: { value: T } | null = null;
  /** The saves since the last one taken that failed with no word of whether the record has them, the version each named, and when. */
  let perhaps: { value: T; from: number | undefined; at: number }[] = [];
  /** The version the next save names, and what is typed in place of: what the field was read as then, what its last save left there, or what its reader has answered. */
  let read = to.version;
  let over = to.held;
  /** The version that a refusal said the record is at, until the page has it. */
  let toldOf: number | undefined;
  /** Why the last save was refused, and what it was to take. */
  let refusal: { of: { value: T }; error: unknown; said: string; stale: boolean } | null = null;
  /**
   * After a refusal because the record had changed: what was typed waits for its reader's answer. `still` is since when they have had
   * what is there now beside it, and typed nothing; and `wanted`, whether they have typed since they were refused, or asked for it.
   */
  let heldBack: { still: number; wanted: boolean } | null = null;
  /**
   * The saves on their way of other forms that say what the field is to hold, each with what was typed `before` it, which isn't sent
   * meanwhile: it would follow it, and end over it. Null once its reader has asked for that again.
   */
  const forms = new Set<{ before: { value: T } | null }>();
  /**
   * The pause was over, or the field left, too soon: what was typed since a save goes once that is answered, and a field left
   * with nothing to save shows the record's once it is certain what that is.
   */
  let due = false;
  let timer: ReturnType<typeof setTimeout> | undefined;
  /** In how many places the field is on the page: one or none, but for a moment as it goes from one to another. */
  let places = 0;
  /** How many times the page's reader had gone from it or come back, or may have, as what is typed was last typed or asked for. */
  let claimed = 0;
  let saving: Saving = { pending: false, failure: null, stale: false, ahead: false };
  const told = new Set<() => void>();

  function tell(): void {
    noteField(field, typed !== null || onItsWay !== null);
    const now = {
      pending: typed !== null,
      failure: refusal && (refusal.stale ? `${refusal.said} ${copy.recordChanged.keptTyped}` : refusalOfWords(refusal.error)),
      stale: refusal !== null && refusal.stale && !isBehind(),
      ahead: left !== null,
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
    // It is what they say last, though another form is on its way.
    if (typed !== onItsWay) for (const form of forms) form.before = null;
    if (refusal?.error instanceof NeverSent) refusal = null;
  }

  /** Whether another form has said otherwise since it was typed, and is on its way. */
  const isSetAside = (): boolean => typed !== null && [...forms].some(({ before }) => before === typed);
  const isSame = (one: T, other: T): boolean => (to.same ?? Object.is)(one, other);
  /** Whether the page has yet to read the record again after a refusal told of its change. */
  const isBehind = (): boolean => toldOf !== undefined && to.version !== undefined && to.version < toldOf;
  /** Whether what was typed takes the place of nothing that someone else wrote: the record has what it had before, or what this field sent it with no answer. */
  const isNoOnes = (): boolean =>
    !isBehind() && [...(over === undefined ? [] : [over]), ...perhaps.map((each) => each.value)].some((value) => to.holds?.(value) ?? false);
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
    typed = null;
    refusal = null;
    heldBack = null;
    due = false;
  }

  /** What was typed waits no more: it is to take the place of what the page has of the record, which its reader has been shown. */
  function goesOn(): void {
    heldBack = null;
    read = to.version;
    over = to.held;
  }

  /** Takes a keystroke, or a button that asks for what was typed, for its reader's answer to what it was refused for, if it can be. */
  function answers(typing: boolean): void {
    if (!heldBack) return;
    if (isNoOnes() || (!isBehind() && Date.now() - heldBack.still >= readingTime)) goesOn();
    else heldBack = { still: typing ? Date.now() : heldBack.still, wanted: true };
  }

  /** Saves what was typed: the pause is over, or the field left. */
  function send(): void {
    clearTimeout(timer);
    // What is on its way itself isn't sent again at once, should it be refused.
    due = onItsWay !== null && typed !== onItsWay;
    if (onItsWay || !typed) return;
    if (to.needless?.(typed.value)) {
      // A field that has gone has nothing to show.
      due = places > 0 && !isCertain();
      if (!due) settle();
    } else if (heldBack || isSetAside()) {
      // It goes once it waits no more, as where the page reads that the change was of something else in the record, or the form's isn't taken.
      due = true;
    } else if (inDoubt()) keep(typed);
    else {
      onItsWay = typed;
      answered = attempt(typed);
    }
    tell();
  }

  /** Keeps what was typed in the field, which says that it isn't saved: someone else may have typed it. */
  function keep(doubtful: { value: T }): void {
    const error = new NeverSent();
    refusal = { of: doubtful, error, said: error.message, stale: false };
  }

  async function attempt(sent: { value: T }): Promise<void> {
    try {
      await save(sent.value, read);
      left = sent;
      over = sent.value;
      perhaps = [];
      refusal = null;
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
    // What was typed may be what the record now has, or has still; and what was given up asks for nothing.
    if (!typed || isHeld(typed.value)) settle();
    else if (due) send();
    tell();
  }

  /** Notes why a save wasn't taken, or may not have been. */
  function refused(sent: { value: T }, error: unknown): void {
    const record = changedRecordOf(error);
    if (record && to.version !== undefined) {
      toldOf = record.version.number;
      left = null;
    }
    if (mayBeTaken(error)) perhaps.push({ value: sent.value, from: versionNamed(error) ?? read, at: Date.now() });
    refusal = { of: sent, error, said: errorMessage(error), stale: record !== null };
    heldBack = record && { still: Date.now(), wanted: false };
  }

  const field = {
    /** The field as it is drawn now, which what is typed next is by. */
    follow(name: FieldName | null, newest: Save<T>, now: SavedTo<T>): void {
      const other = now.held === undefined || to.held === undefined ? now.held !== to.held : !isSame(now.held, to.held);
      const moved = now.version !== to.version || other;
      const wasBehind = isBehind();
      [called, save, to] = [name, newest, now];
      if (left && (moved || to.holds?.(left.value))) left = null;
      if (!isBehind()) toldOf = undefined;
      if (to.shown) {
        read = to.version;
        // Until the page is drawn with the last save, what is typed is in place of what that left there; and words that come to be the same
        // as in a copy known to be out of date are in place of what they were before.
        if (!left && !isBehind()) over = to.held;
      }
      if (heldBack) {
        if (heldBack.wanted && isNoOnes()) goesOn();
        // There is something else beside it to be read.
        else if (other || wasBehind !== isBehind()) heldBack.still = Date.now();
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
      answers(true);
      due = false;
      if (!onItsWay && isHeld(value)) settle();
      else if (typed !== onItsWay && to.pause !== null) timer = setTimeout(send, to.pause ?? saveDelay);
      tell();
    },
    /** The field is left. */
    leave: send,
    /** Enter, or a button, asks for what was typed to be saved: it is theirs who pressed it, and goes as it does once the field is left. */
    submit(): void {
      claim();
      send();
    },
    async sendAndWait(anyway = false): Promise<unknown> {
      if (anyway) {
        claim();
        answers(false);
      }
      send();
      while (onItsWay) await answered;
      return refusal?.error ?? null;
    },
    /** The field goes, or its page: what was typed is sent, but not a name just as the server refused it a moment ago. */
    send(): void {
      if (goesByDone()) claim();
      if (to.pause !== null || refusal?.of !== typed || mayBeTaken(refusal?.error)) send();
      tell();
    },
    /** Has nothing typed be there to save; a save on its way goes on, whatever comes of it. */
    forget(): void {
      settle();
      tell();
    },
    setAside(): (taken: boolean) => void {
      const form = { before: typed };
      forms.add(form);
      return (taken) => {
        forms.delete(form);
        if (form.before !== typed) return;
        if (taken) settle();
        else if (due) send();
        tell();
      };
    },
    /** What was typed, for the field to show as it comes back. */
    typed: () => typed?.value,
    called: () => called,
    words: () => typed && wordsOf(typed.value),
    /** Whether what is still to be saved may be someone else's, so that it waits for whoever is there. */
    inDoubt: () => typed !== null && inDoubt(),
    refused: () => typed !== null && typed !== onItsWay && !to.needless?.(typed.value),
    whyGone(): string | null {
      // What the reader may no longer change is told of by what tells them so (TeamPages.tsx), and there is no field to go back to.
      if (!refusal || mayNoLonger(refusal.error)) return null;
      if (inDoubt()) return copy.whosePage.goneTyped;
      if (refusal.stale) return `${refusal.said} ${copy.wordsLeft.changed}`;
      if (refusal.error instanceof ApiError && refusal.error.status === 404) return copy.wordsLeft.deleted;
      return `${refusal.error instanceof ApiError ? refusal.said : copy.wordsLeft.noAnswer} ${copy.wordsLeft.other}`;
    },
    isSaving: () => onItsWay !== null,
    isOnPage: () => places > 0,
    standsOnPage(): () => void {
      // What its record reads now is there to be read from now on, and again from when a window that was left is back in view.
      const comesIntoView = () => void (heldBack && (heldBack.still = Date.now()));
      if (places === 0) comesIntoView();
      document.addEventListener('visibilitychange', comesIntoView);
      places += 1;
      tell();
      return () => {
        document.removeEventListener('visibilitychange', comesIntoView);
        places -= 1;
      };
    },
    now: () => saving,
    subscribe(tellThem: () => void): () => void {
      told.add(tellThem);
      return () => void told.delete(tellThem);
    },
  } satisfies UnsavedField & Record<string, unknown>;
  return field;
}

/** The saver of the field of that name, kept while its record hasn't what was typed in it; the field's name says what it saves. */
const keptSaver = <T extends Typed>(called: FieldName | null) =>
  (called ? unsavedField(called.key) : undefined) as ReturnType<typeof savingOf<T>> | undefined;

/** What was typed in the field of that name and is still to be saved, which it shows as it comes back to the page. */
export const keptIn = <T extends Typed>(called: FieldName | null): T | undefined => keptSaver<T>(called)?.typed();

/** `called` names the field for as long as it is there; null for one that nothing is typed in. */
export function useSaver<T extends Typed>(
  called: FieldName | null,
  save: Save<T>,
  to: SavedTo<T> = {},
): Saving & {
  /** A new value: saved after the pause. */
  change: (value: T) => void;
  /** Saves the value waiting, now: the field was left. */
  flush: () => void;
  /** The same, asked for by Enter or a button: it is theirs who pressed it. */
  submit: () => void;
  /** Saves it, and gives why it isn't saved, or null once it is; `anyway`, though it waits for the reader's answer, which this then is. */
  saved: (anyway?: boolean) => Promise<unknown>;
  /** Whether what is still to be saved may be someone else's, who has been at the page since it was typed. */
  inDoubt: () => boolean;
} {
  const [field] = useState(() => keptSaver<T>(called) ?? savingOf(called, save, to));
  // As the page is drawn, before anything more is typed.
  useLayoutEffect(() => field.follow(called, save, to));
  useEffect(() => field.standsOnPage(), [field]);
  const saving = useSyncExternalStore(field.subscribe, field.now);
  // A field that goes, its row deleted, its dialog closed or its page left, sends what it was given.
  useSentOnLeaving(field.send, field.refused);
  return { ...saving, change: field.change, flush: field.leave, submit: field.submit, saved: field.sendAndWait, inDoubt: field.inDoubt };
}

/** Whether two texts are one to a record that keeps a text without the spaces at its ends. */
export const sameTrimmed = (one: string, other: string): boolean => one.trim() === other.trim();

/**
 * A field of plain text that saves itself, by its name, `called`: the words its record holds, `held`, which it follows as they
 * change, until the reader types, and then theirs, which nothing takes from them until they are saved, not though the field
 * goes. One that is told whether it is `focused` follows no change until it is left, and then shows the record's own words; one
 * that isn't keeps a space typed at the end of them, since its reader may be about to type after it.
 */
export function useSavedText({
  called,
  held,
  save,
  same = Object.is,
  focused,
  ...to
}: { called: FieldName | null; held: string; save: Save<string>; focused?: boolean } & Pick<
  SavedTo<string>,
  'version' | 'readAt' | 'same' | 'needless' | 'pause'
>) {
  const [text, setText] = useState(() => keptIn<string>(called) ?? held);
  const saver = useSaver(called, save, { ...to, held, same, shown: same(text, held), holds: (typed) => same(typed, held) });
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
