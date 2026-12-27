// Whose the words are in a field that saves by itself (S39a's follow-up; SPEC, Local accounts, A page is one person's). Someone else
// may have been at the page since they were typed, and have typed there, before it was told of them or while no one was signed in. So
// once its reader has gone and come back, as far as the page has been told, what the field holds and hasn't saved is in doubt, and
// isn't sent by itself: it waits for whoever is there to type in it again, or to ask for it, as by Enter or a button (useSaver.ts).
import { flushSync } from 'react-dom';
import { isAnothersPage, isSignedOut } from '../api/auth';
import { NeverSent } from '../api/changes';
import { errorMessage } from '../api/client';
import { copy } from '../copy';

/** Whether something is being closed at this moment by a button that says its reader is done with it. */
let closing = false;

/**
 * Closes something by such a button, as a sheet by its Done, which asks for what is typed in the fields that go with it to be saved:
 * it is theirs who pressed it, whoever may have been at the page since it was typed.
 */
export function doneWith(closes: () => void): void {
  closing = true;
  try {
    // Each field sends what it holds as it goes (`useSentOnLeaving`), so they go before this is over.
    flushSync(closes);
  } finally {
    closing = false;
  }
}

/** Whether a field that goes from the page now goes by that. */
export const goesByDone = (): boolean => closing;

/** What such a field says of words the server refused, with what becomes of them where that is because of who is signed in, or that no one is; and of those never sent. */
export function refusalOfWords(error: unknown): string {
  if (error instanceof NeverSent) return copy.whosePage.keptTyped;
  return isAnothersPage(error) || isSignedOut(error) ? `${errorMessage(error)} ${copy.whosePage.keptTyped}` : errorMessage(error);
}
