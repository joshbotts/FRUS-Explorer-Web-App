// A field that saves itself, for a test of what is told of such fields by themselves (shell/unsaved.ts), with no field and no save;
// and the time that its reader has to read what someone else wrote there (shell/useSaver.ts).
import { onTestFinished } from 'vitest';
import { noteField, type UnsavedField, unsavedField } from '../shell/unsaved';
import { readingTime } from '../shell/useSaver';

/** Has the page's clock go on by the time there is to read what a refusal says is there now, with nothing typed, until the test ends. */
export function hasTimeToRead(): void {
  const [clock, now] = [Date, Date.now];
  clock.now = () => now.call(clock) + readingTime;
  onTestFinished(() => void (clock.now = now));
}

/** A field that saves itself, as its saver keeps it (useSaver.ts), gone from the page with `words` still to be saved, unless `as` says otherwise. */
export function saving(key: string, words: string | null, as: { onPage?: boolean; sent?: boolean; inDoubt?: boolean; why?: string | null } = {}) {
  const now = { words, onPage: false, sent: false, inDoubt: false, why: 'Not saved.' as string | null, aside: false, ...as };
  const becomes = (then: Partial<typeof now>) => {
    Object.assign(now, then);
    noteField(field, now.words !== null || now.sent);
  };
  const field: UnsavedField = {
    called: () => ({ key, label: key, of: 'Berlin' }),
    isOnPage: () => now.onPage,
    isSaving: () => now.sent,
    words: () => now.words,
    inDoubt: () => now.inDoubt,
    whyGone: () => now.why,
    refused: () => now.words !== null && !now.sent,
    send: () => {},
    leave: () => {},
    forget: () => becomes({ words: null }),
    setAside: () => {
      now.aside = true;
      return (taken) => becomes({ aside: false, ...(taken && { words: null }) });
    },
  };
  becomes({});
  return { field, becomes, isSetAside: () => now.aside };
}

/**
 * Fields that have gone with something typed in them, by their keys; what it gives are the keys of those that still have it, and of those
 * in which it is `setAside`, as another form says otherwise. One whose field the page draws is to be made once that is drawn, since a
 * field takes up the saver kept for it, which this isn't.
 */
export function typedIn(...keys: string[]): (() => string[]) & { setAside: () => string[] } {
  const fields = keys.map((key) => ({ key, ...saving(key, 'What was typed') }));
  return Object.assign(() => keys.filter((key) => unsavedField(key) !== undefined), {
    setAside: () => fields.filter(({ isSetAside }) => isSetAside()).map(({ key }) => key),
  });
}
