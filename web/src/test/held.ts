// An answer a test holds back, so that it can go on as a reader may before the answer comes (PLAN's S36c).
import { act } from '@testing-library/react';

/** A gate shut on the server's answers until the test opens it: an answer that waits for `opened` comes then. */
export function gate(): { opened: Promise<void>; open: () => void } {
  let open = () => {};
  const opened = new Promise<void>((resolve) => {
    open = resolve;
  });
  return { opened, open: () => open() };
}

/** Lets the frames pass in which an answer may still give the focus on (`restoreFocus`), for a focus that must stay. */
export async function framesPass(): Promise<void> {
  for (let left = 3; left > 0; left -= 1) {
    await act(() => new Promise<void>((done) => setTimeout(() => requestAnimationFrame(() => done()))));
  }
}
