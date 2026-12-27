// A new screen takes focus at its heading, so a screen reader announces where it arrived; but only
// once the heading says it, not while it still holds an id waiting for its title. The shell asks
// for the focus when the router has rendered a new screen, and a screen whose heading waits for
// data marks it `data-loading` and says when it is ready. Where the link pressed is on the new
// screen too, as the header's are and the reader's Next, it keeps the focus, to be pressed again,
// and the heading is said instead (PLAN's S36c): nothing told a screen reader that the page had turned.
import { useEffect } from 'react';
import { announce } from './announce';

let requested = false;
/** A heading that took the focus by itself as its screen was drawn, and is read for it. */
let taken: HTMLElement | null = null;

/** Gives `heading` the focus before the shell asks for it, as a screen that failed does (ScreenFailed.tsx). */
export function takeHeadingFocus(heading: HTMLElement | null): void {
  heading?.focus();
  taken = heading;
}

/** Moves focus to the heading, or says it, if one was asked for and the heading is ready. */
function focusHeadingIfReady(): void {
  if (!requested) return;
  const heading = document.querySelector<HTMLElement>('main h1');
  if (!heading || heading.dataset.loading === 'true') return;
  requested = false;
  const read = taken === heading;
  taken = null;
  // What is hidden as the screen changes, as the header's links are at a team that has gone, has it for a moment more.
  const active = document.activeElement?.closest('[hidden]') ? null : document.activeElement;
  if (read && active === heading) return;
  // Focus on a link that is still here, or that the reader moved elsewhere in the meantime, as into the frame, stays. So
  // does the heading's own, where Back goes from one document to another: it is the same heading, whose new words are said.
  if (active && active !== document.body && active.tagName !== 'MAIN') announce(heading.textContent ?? '', { ofThePage: true });
  else heading.focus({ preventScroll: true });
}

/** Called by the shell when the router has rendered a new screen. */
export function requestHeadingFocus(): void {
  requested = true;
  focusHeadingIfReady();
}

/** A screen whose heading waits for data calls this with whether it has its text. */
export function useHeadingReady(ready: boolean): void {
  useEffect(() => {
    if (ready) focusHeadingIfReady();
  }, [ready]);
}
