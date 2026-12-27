// Where the keyboard's focus goes once what held it has gone (PLAN's S36c; SPEC, Accessibility and language). A control
// that leaves the page with the focus, a dialog's button or a deleted row's, drops it to the page itself, where a screen
// reader loses its place: what took it away says where it goes on from. A button that only turns off keeps it
// (HeldButton.tsx), and Modal.tsx closes a dialog.
import { type RefObject, useEffect, useEffectEvent, useRef } from 'react';
import { flushSync } from 'react-dom';

type Target = () => HTMLElement | null | undefined;

/**
 * Whether nothing holds the focus: what held it has gone, or is hidden, and the browser has left it at the page, or is about to;
 * or a pointer's press on what takes none has left it at the main region or the dialog round that, as every press on a button
 * does in Safari. The main region that the Skip link has given it holds it, and the browser draws the focus there.
 */
export function focusIsLost(): boolean {
  const active = document.activeElement;
  if (!active || active === document.body || !active.isConnected || active.closest('[hidden]')) return true;
  return active.matches('main, dialog') && !active.matches(':focus-visible');
}

/** Whether the focus is at one of `places`, or nowhere, what held it having gone. */
export function focusIsAt(...places: (Element | null | undefined)[]): boolean {
  return focusIsLost() || places.some((place) => place && place === document.activeElement);
}

/**
 * Notes where the focus is as a request is sent, and says, once its answer is drawn, whether it is still there, or nowhere,
 * what held it having gone with the answer. Only then does the answer give it on: a reader who has gone on while it came
 * keeps their place. It is for an effect, and for an answer whose next place is drawn already, which has the focus before
 * what was pressed goes; `restoreFocus` waits for what took it away to be drawn.
 */
export function noteFocus(): () => boolean {
  const from = document.activeElement;
  return () => focusIsAt(from);
}

/** Moves focus to `target` after a request, only while focus is within `area` or nowhere. */
export function focusAfterRequest(area: HTMLElement | null, target: HTMLElement | null | undefined): void {
  const active = document.activeElement;
  if (!active || active === document.body || area?.contains(active)) target?.focus();
}

/**
 * Gives the focus to what `target` finds if nothing has it: now, and over the next two frames, by which React has drawn
 * what a request's answer changed. The query client tells the page of an answer in a task of its own, which the browser
 * may leave until it has drawn a frame or two: each frame waited for here is one after the tasks queued before it.
 */
function keep(target: Target, options: FocusOptions | undefined, frames = 2): void {
  if (focusIsLost()) target()?.focus(options);
  if (frames > 0) setTimeout(() => requestAnimationFrame(() => keep(target, options, frames - 1)));
}

/**
 * Gives the focus to what `target` finds once what held it has gone, a dialog or a row: in the task of the press that took
 * it away, whose changes React commits first, so that the next key goes on from there. It waited a frame before S36c, in
 * which a Tab moved the focus and then lost its place. Where what is to have it cannot take it yet, as while the dialog
 * still stands, it has it once it can, if nothing else does by then.
 */
export function handBack(target: Target, options?: FocusOptions): void {
  flushSync(() => {});
  target()?.focus(options);
  keep(target, options);
}

/**
 * Keeps Tab going on from what the app gives the focus and Tab itself passes over, a new screen's heading or the rail's, in
 * Firefox with caret browsing on (F7), which is how text is selected by keyboard there. Firefox puts its caret in what takes
 * the focus, and from inside a heading its next Tab starts again at the page's first control, and Shift+Tab stays where it
 * is. From just before it, Tab, Shift+Tab and the arrow keys all go on. A caret the reader has put there is at a letter of
 * the words, and stays.
 */
export function caretBeforeFocus(): () => void {
  const came = ({ target }: FocusEvent) => {
    if (!(target instanceof HTMLElement) || target.tabIndex >= 0 || target.isContentEditable) return;
    // Once the browser has put its caret, after the page has been told of the focus.
    queueMicrotask(() => {
      const held = getSelection();
      const around = target.parentNode;
      if (!around || held?.isCollapsed !== true || held.anchorNode !== target || held.anchorOffset !== 0) return;
      held.collapse(around, [...around.childNodes].indexOf(target));
    });
  };
  document.addEventListener('focusin', came);
  return () => document.removeEventListener('focusin', came);
}

/**
 * Gives the focus to what `target` finds if a request's answer has taken away what held it: the reader, who may have gone
 * on while it was asked, keeps their place otherwise.
 */
export function restoreFocus(target: Target, options?: FocusOptions): void {
  flushSync(() => {});
  keep(target, options);
}

/**
 * Keeps the focus in `area` when what held it there goes by itself, as a row's button does once its list is read again
 * without it. `place` notes where a control is as the focus comes to it, and `target` finds what takes the focus from
 * there. A reader who has gone on meanwhile keeps their place.
 */
export function useKeptFocus<Place>(
  area: RefObject<HTMLElement | null>,
  place: (element: HTMLElement) => Place,
  target: (place: Place) => HTMLElement | null | undefined,
): void {
  const held = useRef<{ element: HTMLElement; place: Place } | null>(null);
  const note = useEffectEvent((element: HTMLElement) => {
    held.current = { element, place: place(element) };
  });
  // Where the page stands stays, for one who has scrolled on.
  const take = useEffectEvent((from: Place) => target(from)?.focus({ preventScroll: true }));
  useEffect(() => {
    const root = area.current;
    if (!root) return;
    const came = (event: FocusEvent) => {
      if (event.target instanceof HTMLElement) note(event.target);
    };
    // Gone on by itself, not because what had it was taken away, when nothing is named as having it next.
    const left = (event: FocusEvent) => {
      if (event.relatedTarget instanceof Node && !root.contains(event.relatedTarget)) held.current = null;
    };
    root.addEventListener('focusin', came);
    root.addEventListener('focusout', left);
    return () => {
      root.removeEventListener('focusin', came);
      root.removeEventListener('focusout', left);
    };
  }, [area]);
  // After each drawing, since the list is read again by what draws it: what still holds the focus may have moved in it.
  useEffect(() => {
    const was = held.current;
    if (!was) return;
    if (was.element.isConnected) {
      note(was.element);
      return;
    }
    held.current = null;
    if (focusIsLost()) take(was.place);
  });
}
