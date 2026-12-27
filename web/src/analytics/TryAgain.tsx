// Try Again: a page's button for what it couldn't read and may read the next time (PLAN's S42b), a failure of the server's
// or of the network, where a refusal stands until something else changes. The page keeps its words, and the button the
// keyboard's focus, while that is asked for. What fails again is said, since the words over the button may be the same; and
// once it comes, a keyboard that was on the button goes on from what is there.
import type { UseQueryResult } from '@tanstack/react-query';
import { useLayoutEffect, useRef, useState } from 'react';
import { ApiError, errorMessage } from '../api/client';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { restoreFocus } from '../shell/focus';
import { HeldButton } from '../shell/HeldButton';

/** Whether to offer it for `error`. An index that isn't ready is asked for by the page itself once it is. */
export function mayComeAgain(error: unknown): boolean {
  return !(error instanceof ApiError) || (error.status >= 500 && error.code !== 'INDEX_NOT_READY');
}

/** What `query` last failed with, which stays on the page while `ask` asks for it again; `ask` gives what to say if that fails too. */
export function useFailure(query: Pick<UseQueryResult<unknown, unknown>, 'error' | 'refetch'>) {
  const [asked, setAsked] = useState<unknown>(null);
  return {
    failure: query.error ?? asked,
    ask: async () => {
      setAsked(query.error);
      const { error } = await query.refetch();
      setAsked(null);
      return error === null ? undefined : errorMessage(error);
    },
  };
}

export function TryAgain({
  ask,
  onward = () => null,
}: {
  /** Asks again, and gives what to say if it failed again and the button is still there. */
  ask: () => Promise<string | undefined>;
  /** Where the keyboard goes on from once it has come, or the page's heading where that finds nothing. */
  onward?: () => HTMLElement | null;
}) {
  const [asking, setAsking] = useState(false);
  const button = useRef<HTMLButtonElement>(null);
  const heading = useRef(onward);
  useLayoutEffect(() => {
    heading.current = onward;
  });
  useLayoutEffect(() => {
    const own = button.current;
    return () => {
      if (document.activeElement !== own) return;
      setTimeout(() => restoreFocus(() => heading.current() ?? document.querySelector<HTMLElement>('main h1'), { preventScroll: true }));
    };
  }, []);
  return (
    <HeldButton
      type="button"
      ref={button}
      off={asking}
      onClick={() => {
        setAsking(true);
        void ask().then((words) => {
          setAsking(false);
          if (words !== undefined) announce(words);
        });
      }}
    >
      {copy.corpusAnalytics.tryAgain}
    </HeldButton>
  );
}
