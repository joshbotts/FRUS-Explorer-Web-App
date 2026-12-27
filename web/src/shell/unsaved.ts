// The words a page holds that are saved nowhere (PLAN's S39c), read from the page itself, for the one who loses the team it
// stands in: everything of the team's goes from the screen, and these stay to be copied (TeamPages.tsx). They are what the
// reader has typed in a field of a dialog or of a form, whose words go to the server only as it is submitted; and what a field
// that saves what is typed in it, or an editor of formatted text, says it has yet to save, or was refused, by `data-unsaved` on
// it, "true" or "false". A field for what to look for, and one for a password, hold nothing the reader is writing.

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

/** What `element` holds, a field, or an editor of formatted text, whose paragraphs are its lines. */
function wordsIn(element: Element): string {
  if (element instanceof HTMLInputElement || element instanceof HTMLTextAreaElement) return element.value;
  const text = element.matches('[contenteditable]') ? element : element.querySelector('[contenteditable]');
  return text ? [...text.children].map((paragraph) => paragraph.textContent).join('\n') : '';
}

/** Whether a field has words the reader typed in it, not those it held as they came to it. */
function holdsTyped(field: Element): boolean {
  return typedIn.has(field as Field) && (field as Field).value !== cameTo.get(field as Field);
}

/** The words on the page that are saved nowhere, each field's by itself, in the order they are on it. */
export function unsavedWords(): string[] {
  return [...document.querySelectorAll(`${saysUnsaved}, ${written}`)]
    .filter((element) => element.matches(saysUnsaved) || holdsTyped(element))
    .map(wordsIn)
    .filter((words) => words.trim() !== '');
}

/** Whether the reader is in the middle of writing: a field has yet to save what is in it, or they are at one they have typed in. */
export function writingHere(): boolean {
  const at = document.activeElement;
  return document.querySelector(saysUnsaved) !== null || (at !== null && at.matches(written) && holdsTyped(at));
}
