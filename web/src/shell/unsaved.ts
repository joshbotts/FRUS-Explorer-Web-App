// The words a page holds that are saved nowhere (PLAN's S39c), for the one who loses the team it stands in: everything of the
// team's goes from the screen, and these stay to be copied (TeamPages.tsx). They are what the reader has typed in a field of a
// dialog or of a form, whose words go to the server only as it is submitted; what a field that saves what is typed in it, or an
// editor of formatted text, says it has yet to save, or was refused, by `data-unsaved` on it, "true" or "false"; and what such
// a field was still to save as it left the page, its section folded, its sheet closed or a link followed, since the words then
// go to the server without it, and a refusal finds no field to keep them. A field for what to look for, and one for a
// password, hold nothing the reader is writing.
import { useState } from 'react';

type Field = HTMLInputElement | HTMLTextAreaElement;

/** The fields a reader writes in, but those that say for themselves whether what they hold is saved. */
const written = 'textarea:not([data-unsaved], [readonly]), input:not([data-unsaved], [readonly]):is([type="text"], [type="url"], :not([type]))';
const saysUnsaved = '[data-unsaved="true"]';

/** What each field held as the reader first came to it. */
const cameTo = new WeakMap<Field, string>();
/** The fields the reader has typed in. */
const typedIn = new WeakSet<Field>();

/** Notes what each field holds as the reader comes to it, and which they type in, until what this gives is called. */
export function watchTyping(): () => void {
  const comes = ({ target }: Event) => {
    if (target instanceof HTMLElement && target.matches(written) && !cameTo.has(target as Field)) cameTo.set(target as Field, (target as Field).value);
  };
  const types = ({ target }: Event) => {
    if (target instanceof HTMLElement && target.matches(written)) typedIn.add(target as Field);
  };
  document.addEventListener('focusin', comes);
  document.addEventListener('input', types);
  return () => {
    document.removeEventListener('focusin', comes);
    document.removeEventListener('input', types);
  };
}

/**
 * The words of each field that saves what is typed in it, by a key of the field's own, from their typing until its record has
 * taken them, whether or not the field is still on the page.
 */
const untaken = new Map<object, string>();

/** Two texts as one, however a field or a record breaks their lines. */
const plainly = (words: string) => words.replace(/\s+/g, ' ').trim();

/** Where such a field notes its words: `hold`, as they are typed, `held`, what it holds, and `letGo`, once a record has them, and then of any field. */
export function useHeldWords(): { hold: (words: string) => void; held: () => string | undefined; letGo: (words: string) => void } {
  const [field] = useState(() => ({}));
  return {
    hold: (words) => void untaken.set(field, words),
    held: () => untaken.get(field),
    letGo: (words) => {
      untaken.delete(field);
      for (const [other, held] of [...untaken]) if (plainly(held) === plainly(words)) untaken.delete(other);
    },
  };
}

/** The words still to be saved whose field has gone, once no field on the page has any. */
export function wordsLeft(): string[] {
  return [...new Set(untaken.values())].filter((words) => words.trim() !== '');
}

/** Has none held: they have been handed to the reader, or whoever reads next isn't who typed them. */
export function forgetWords(): void {
  untaken.clear();
}

/** What `element` holds: a field, an editor of formatted text, whose paragraphs are its lines, or a paragraph that shows such text. */
function wordsIn(element: Element): string {
  if (element instanceof HTMLInputElement || element instanceof HTMLTextAreaElement) return element.value;
  if (element.matches('p')) return element.textContent;
  const text = element.matches('[contenteditable]') ? element : element.querySelector('[contenteditable]');
  return text ? [...text.children].map((paragraph) => paragraph.textContent).join('\n') : '';
}

/** Whether a field has words the reader typed in it, not those it held as they came to it. */
function holdsTyped(field: Element): boolean {
  return typedIn.has(field as Field) && (field as Field).value !== cameTo.get(field as Field);
}

/** The words that are saved nowhere, each field's by itself: those on the page, in the order they are on it, and then those whose field has gone. */
export function unsavedWords(): string[] {
  const here = [...document.querySelectorAll(`${saysUnsaved}, ${written}`)]
    .filter((element) => element.matches(saysUnsaved) || holdsTyped(element))
    .map(wordsIn)
    .filter((words) => words.trim() !== '');
  const shown = new Set(here.map(plainly));
  return [...here, ...wordsLeft().filter((words) => !shown.has(plainly(words)))];
}

/** Whether the reader is in the middle of writing: a field has yet to save what is in it, or they are at one they have typed in. */
export function writingHere(): boolean {
  const at = document.activeElement;
  return document.querySelector(saysUnsaved) !== null || (at !== null && at.matches(written) && holdsTyped(at));
}

/** Whether two texts are one to the record that keeps them, which may take the spaces at a text's ends off it. */
type Same = (one: string, other: string) => boolean;

/**
 * Whether a field that saves what is typed in it holds words still to be saved, for its `data-unsaved`: from their typing
 * until its record has taken them, or needn't, being what it holds. That is not whether the field and the record differ, as
 * they also do once a name is saved without the space typed at its end, or once someone else has changed the record: the
 * screen would wait for ever for words nobody has to save.
 */
export function useUnsaved(same: Same = Object.is): { unsaved: boolean; typed: (text: string) => void; taken: (text: string) => void } {
  const [words, setWords] = useState<string | null>(null);
  const { hold, letGo, held } = useHeldWords();
  return {
    unsaved: words !== null,
    typed: (text) => {
      setWords(text);
      hold(text);
    },
    /** The record has `text`: the words are saved, unless more has been typed since. */
    taken: (text) => {
      setWords((now) => (now !== null && same(now, text) ? null : now));
      const now = held();
      if (now !== undefined && same(now, text)) letGo(text);
    },
  };
}

/**
 * What such a field shows: the words its record holds, `held`, which it follows as they change, until the reader types; then
 * theirs, which nothing takes from them until they are saved.
 */
export function useDraft(held: string, same: Same = Object.is) {
  const [draft, setDraft] = useState(held);
  const [read, setRead] = useState(held);
  const { unsaved, typed, taken } = useUnsaved(same);
  if (read !== held) {
    setRead(held);
    if (!unsaved && !same(draft, held)) setDraft(held);
  }
  return {
    draft,
    unsaved,
    type: (text: string) => {
      setDraft(text);
      typed(text);
    },
    taken,
    /** Puts the record's words back in place of the reader's. */
    putBack: () => {
      setDraft(held);
      taken(draft);
    },
  };
}
