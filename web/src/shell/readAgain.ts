// A record that a page shows and changes, read again where it couldn't be (S39c's follow-up): the server was out of reach as the page
// asked for it, or not ready. What its reader typed waits for that where a save was refused because someone else had changed the record
// (useSaver.ts), and so do a visit's targets where a change of it was answered as the server put another index in place.
import { focusManager, onlineManager, type UseQueryResult } from '@tanstack/react-query';
import { useEffect } from 'react';
import { ApiError } from '../api/client';
import { stayNow } from '../api/reader';
import { readerIsHere } from './leaving';

/** How soon it is asked for once more, and how long after the last time at most, in milliseconds. */
const [soonest, latest] = [3_000, 60_000];

/**
 * Asks for it until it has been read, or the server says why it can't be: each time after twice as long, up to a minute, and only while
 * its reader is at the page, which is in view. As the network comes back, the page reads by itself what is out of date.
 */
export function useReadAgain({ data, error, refetch }: UseQueryResult): void {
  const unread = data !== undefined && error !== null && !(error instanceof ApiError && error.status < 500);
  useEffect(() => {
    if (!unread) return;
    let [over, wait] = [false, soonest];
    let timer: ReturnType<typeof setTimeout>;
    const asks = async () => {
      if (stayNow() !== null && focusManager.isFocused() && onlineManager.isOnline()) {
        wait = Math.min(2 * wait, latest);
        if ((await readerIsHere()) && !over) await refetch({ cancelRefetch: false });
      }
      if (!over) timer = setTimeout(() => void asks(), wait);
    };
    timer = setTimeout(() => void asks(), wait);
    return () => {
      over = true;
      clearTimeout(timer);
    };
  }, [unread, refetch]);
}
