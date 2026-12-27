// The words a page holds that are saved nowhere (PLAN's S39c), for the one who loses the team it stands in: everything of the
// team's goes from the screen, and these stay to be copied (TeamPages.tsx). They are what the reader has typed in a field of a
// dialog or of a form, whose words go to the server only as it is submitted; what a field that saves what is typed in it, or an
// editor of formatted text, says it has yet to save, or was refused, by `data-unsaved` on it, "true" or "false"; and what such
// a field was still to save as it left the page, its section folded, its sheet closed or a link followed, since the words then
// go to the server without it. A field for what to look for, and one for a password, hold nothing the reader is writing.
//
// Those of a field that saves itself are kept here by the field's name, with the saver that sends them (useSaver.ts), until its
// record has them: the field takes that up again as it comes back, and until then the page tells what was refused (WordsLeft.tsx).
import { onReadersTurn } from '../api/reader';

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

/** What a field that saves itself (useSaver.ts) is known by. */
export interface FieldName {
  /** Its record's, and then its own in the record (`fieldKey`), which no other field of the space has. */
  key: string;
  /** What the page calls it. */
  label: string;
  /** What the page calls its record, the one whose change a refusal tells of; empty where it has no name. */
  of: string;
}

/** The key of the field `field` of the record `id`, or what every one of the record's fields' keys begins with. */
export const fieldKey = (kind: string, id: string, field = ''): string => `${kind}/${id.toUpperCase()}/${field}`;

/** Such a field, as its saver keeps it from what is typed in it until its record has that, whether or not it is on the page. */
export interface UnsavedField {
  called: () => FieldName | null;
  isOnPage: () => boolean;
  /** Whether a save of it is on its way. */
  isSaving: () => boolean;
  /** What was typed in it last, as text. */
  words: () => string | null;
  /** Whether someone else may have typed that (whoseWords.ts), so that it is offered to no one. */
  inDoubt: () => boolean;
  /** Why it isn't saved, once it was refused, with what its reader can do now that the field has gone; null where the page tells them that otherwise. */
  whyGone: () => string | null;
  /** Whether it holds words that no save on its way takes. */
  refused: () => boolean;
  /** Sends what waits in it, as its page is left. */
  send: () => void;
  /** Sends that as the field left by its reader does, and so a name again that was refused. */
  leave: () => void;
  /** Gives up what was typed in it. */
  forget: () => void;
  /**
   * Has what was typed in it so far wait, another form saying what it is to hold, until what this gives is called: given up then if that
   * was `taken`, and as it was if not. What is typed in it since, or asked for, isn't part of that.
   */
  setAside: () => (taken: boolean) => void;
}

/** Each field with something typed in it that its record hasn't taken, by its key. */
const fields = new Map<string, UnsavedField>();

/** Notes such a field as it is now, `unsaved` or no longer. */
export function noteField(field: UnsavedField, unsaved: boolean): void {
  const key = field.called()?.key;
  if (key === undefined) return;
  if (unsaved) fields.set(key, field);
  else if (fields.get(key) === field) fields.delete(key);
  lookForLeft();
}

/** The field of that key, if anything typed in it is still to be saved. */
export function unsavedField(key: string): UnsavedField | undefined {
  return fields.get(key);
}

/** Those that have gone from the page. */
export function fieldsGone(): UnsavedField[] {
  return [...fields.values()].filter((field) => !field.isOnPage());
}

/** Gives up what was typed in every field whose key begins with `key`: its reader has deleted what it was of. */
export function forgetFields(key: string): void {
  for (const [each, field] of [...fields]) if (each.startsWith(key)) field.forget();
}

/**
 * Makes `change`, with which another form says what the field of that key is to hold, as the list of visits does of a visit's name; null
 * where it says nothing of one. What was typed in the field before goes no more once that is taken, nor while it is on its way, since it
 * would follow it, and end over it.
 */
export async function insteadOf<T>(key: string | null, change: () => Promise<T>): Promise<T> {
  const answered = key === null ? undefined : fields.get(key)?.setAside();
  let taken = false;
  try {
    const answer = await change();
    taken = true;
    return answer;
  } finally {
    answered?.(taken);
  }
}

/** Words that were refused and whose field has gone, which the page tells of over the screen (WordsLeft.tsx). */
export interface Left {
  field: UnsavedField;
  called: FieldName;
  why: string;
  /** Null where someone else may have typed them. */
  words: string | null;
}
let left: readonly Left[] = [];
const watchers = new Set<() => void>();

export const wordsToTell = (): readonly Left[] => left;

/** Calls `told` whenever those are others, until what this gives is called. */
export function onWordsToTell(told: () => void): () => void {
  watchers.add(told);
  return () => void watchers.delete(told);
}

/** Looks for them again, as a field goes or comes back, is saved or refused, or may have been typed in by someone else. */
export function lookForLeft(): void {
  const before = left;
  const now = fieldsGone().flatMap((field): Left[] => {
    const [called, why] = [field.called(), field.whyGone()];
    const told = before.find((each) => each.field === field);
    // One on its way as its field goes may be saved yet; and one that has been told of still is while it is tried again.
    if (called === null || why === null || (field.isSaving() && !told)) return [];
    const words = field.inDoubt() ? null : field.words();
    return [told && told.why === why && told.words === words ? told : { field, called, why, words }];
  });
  // The newest first, since that is what its reader has yet to see.
  const isNew = ({ field }: Left) => !before.some((each) => each.field === field);
  const inOrder = [...now.filter(isNew), ...before.flatMap((each) => now.filter(({ field }) => field === each.field))];
  if (inOrder.length === before.length && inOrder.every((each, index) => each === before[index])) return;
  left = inOrder;
  for (const told of [...watchers]) told();
}

onReadersTurn(lookForLeft);

/** Has `words` be no one's to save any more, in whatever field that has gone they were typed: their writer has copied them. */
export function letGoWords(words: string): void {
  for (const field of fieldsGone()) if (plainly(field.words() ?? '') === plainly(words)) field.forget();
}

/** The words still to be saved, each field's, but for those that someone else may have typed. */
export function wordsLeft(): string[] {
  const theirs = [...fields.values()].filter((field) => !field.inDoubt()).map((field) => field.words() ?? '');
  return [...new Set(theirs)].filter((words) => words.trim() !== '');
}

/**
 * Has none held, once the page's reader has signed out or its team is theirs no more. A session that ends by itself leaves them: its
 * reader alone can sign in on the page again, since it is loaded anew for anyone else, and finds them in their fields.
 */
export function forgetWords(): void {
  forgetFields('');
}

/** Two texts as one, however a field or a record breaks their lines. */
const plainly = (words: string) => words.replace(/\s+/g, ' ').trim();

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
