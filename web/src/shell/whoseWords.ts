// Whose the words are in a field that saves by itself (S39a's follow-up; SPEC, Local accounts, A page is one person's). Someone else
// may have been at the page since they were typed, and have typed there, before it was told of them or while no one was signed in. So
// once its reader has gone and come back, as far as the page has been told, what the field holds and hasn't saved is in doubt, and
// isn't sent by itself: it waits for whoever is there to type in it again, or to ask for it, as by Enter or a button.
import { useEffect, useRef } from 'react';
import { flushSync } from 'react-dom';
import { isAnothersPage, isSignedOut } from '../api/auth';
import { NeverSent } from '../api/changes';
import { errorMessage } from '../api/client';
import { readersTurns } from '../api/reader';
import { copy } from '../copy';
import { announce } from './announce';

/** What a field asks of the words in it: `claim`, as they are typed or asked to be saved, and whether they are `inDoubt` by now. */
export interface WhoseWords {
  claim: () => void;
  inDoubt: () => boolean;
}

/** Whether the reader is saying at this moment that they are done with what they typed, which is to ask for it. */
let done = false;

/**
 * Does what a button does by which the reader says that they are done with something, as a sheet's Done, which `closes` it: what is
 * typed in the fields that go with it is saved, as theirs, whoever may have been at the page since it was typed.
 */
export function doneWith(closes: () => void): void {
  done = true;
  try {
    // Each field sends what it holds as it goes (`useSentOnLeaving`), so they go before this is over.
    flushSync(closes);
  } finally {
    done = false;
  }
}

export function useWhoseWords(): WhoseWords {
  const claimed = useRef<number | null>(null);
  const gone = useRef(false);
  useEffect(() => {
    gone.current = false;
    return () => {
      gone.current = true;
    };
  }, []);
  return {
    claim: () => {
      claimed.current = readersTurns();
    },
    inDoubt: () => {
      const doubtful = !done && claimed.current !== null && claimed.current !== readersTurns();
      // A field that is going, and its words with it, has nowhere of its own to say so.
      if (doubtful && gone.current) announce(copy.whosePage.goneTyped);
      return doubtful;
    },
  };
}

/** What such a field says of words the server refused, with what becomes of them where that is because of who is signed in, or that no one is; and of those never sent. */
export function refusalOfWords(error: unknown): string {
  if (error instanceof NeverSent) return copy.whosePage.keptTyped;
  return isAnothersPage(error) || isSignedOut(error) ? `${errorMessage(error)} ${copy.whosePage.keptTyped}` : errorMessage(error);
}
