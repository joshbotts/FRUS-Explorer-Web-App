// The address a screen came to what it shows at, for what is noted of that once an answer has come (S39a's follow-up;
// api/addresses.ts): by then the reader may have gone on, and the page be at the next address while the screen shows the last.
import { type RefObject, useEffect, useRef } from 'react';
import { addressNow } from '../api/addresses';

/** The name of the address at which the screen came to show `shown`, for an effect after this one or an event to read. */
export function useAddressOf(shown: string): RefObject<string> {
  const address = useRef('');
  useEffect(() => {
    address.current = addressNow();
  }, [shown]);
  return address;
}
