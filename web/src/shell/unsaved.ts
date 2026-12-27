// The words a page holds that are saved nowhere (PLAN's S39c), for the one who loses the team it stands in: everything of the
// team's goes from the screen, and these stay to be copied (TeamPages.tsx). They are what the reader has typed in a field of a
// dialog or of a form, whose words go to the server only as it is submitted; what a field that saves what is typed in it, or an
// editor of formatted text, says it has yet to save, or was refused, by `data-unsaved` on it, "true" or "false"; and what such
// a field was still to save as it left the page, its section folded, its sheet closed or a link followed, since the words then
// go to the server without it, and a refusal finds no field to keep them. A field for what to look for, and one for a
// password, hold nothing the reader is writing.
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
 * The words of each field that saves what is typed in it (useSaver.ts), from their typing until its record has them, whether or
 * not the field is still on the page, and whether someone else may have typed them by now (whoseWords.ts).
 */
const untaken = new Map<object, { words: string; inDoubt: () => boolean }>();

/** Two texts as one, however a field or a record breaks their lines. */
const plainly = (words: string) => words.replace(/\s+/g, ' ').trim();

/** Notes what was typed last in `field`, an object of the field's own, until `letGoWords` is given it; offered to no one while it is `inDoubt`. */
export function holdWords(field: object, words: string, inDoubt: () => boolean = () => false): void {
  untaken.set(field, { words, inDoubt });
}

/** Holds `words` no more, whatever field they were typed in: a record has them, or their writer does. */
export function letGoWords(words: string): void {
  for (const [field, held] of [...untaken]) if (plainly(held.words) === plainly(words)) untaken.delete(field);
}

/** The words still to be saved whose field has gone, once no field on the page has any. */
export function wordsLeft(): string[] {
  const theirs = [...untaken.values()].filter(({ inDoubt }) => !inDoubt()).map(({ words }) => words);
  return [...new Set(theirs)].filter((words) => words.trim() !== '');
}

/** Has none held, as at a sign-out: whoever reads next isn't who typed them. */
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
