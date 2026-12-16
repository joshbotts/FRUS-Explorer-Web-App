// A modal dialog, as the app's sheets and alerts are: open while it is drawn, its first focus where
// it names, Escape its Cancel, its close after a request committed at once, and the focus given back
// once, so that a key pressed meanwhile keeps the place it went to. The tag editor's, Merge Tag's and
// the reader's Remove Highlight. A dialog that may stay open on Escape, as the note editor does while
// it asks Discard Changes?, takes the key itself (`onEscape`).
import { type ReactNode, useEffect, useEffectEvent, useRef } from 'react';
import { flushSync } from 'react-dom';

/**
 * A dialog's close once its request has been answered, committed at once. A close from a press or a
 * key is committed before the next frame, where each dialog's parent sends focus back; one after a
 * request would be committed only in a later task, so that frame could find the page around the
 * dialog still inert, and focus would fall to the page's body when the dialog went.
 */
export function closeAtOnce(close: () => void): void {
  flushSync(close);
}

/**
 * Where the reader is, if they have moved on since the dialog closed, whose focus the browser gives back to `opener` as it
 * closes, a task before it says so: a Tab pressed between the two has gone on from there, and is not to be undone.
 */
function movedOn(dialog: HTMLDialogElement, opener: Element | null): HTMLElement | null {
  const active = document.activeElement;
  if (!(active instanceof HTMLElement) || active === document.body || active === opener || dialog.contains(active)) return null;
  return active;
}

/** A modal dialog, open while it is drawn, that focuses `initial` or its heading when it opens. */
export function Modal({
  className,
  role,
  labelledBy,
  describedBy,
  busy,
  initial,
  onCancel,
  onEscape,
  onClose,
  children,
}: {
  className?: string;
  role?: 'alertdialog';
  labelledBy: string;
  describedBy?: string;
  /** While what the dialog asked for is under way. */
  busy?: boolean;
  initial?: { current: HTMLElement | null };
  onCancel: () => void;
  /**
   * Escape pressed in the dialog, in place of `onCancel`: called at the key, which is kept from the
   * browser, so that the dialog stays open while this says. Chrome lets a page refuse a close only once
   * between two of the reader's other inputs, and closes the dialog on a second Escape whatever the
   * page says; a dialog that asks before it closes cannot rely on a refused `cancel`.
   */
  onEscape?: () => void;
  onClose: () => void;
  children: ReactNode;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  /**
   * Whether the dialog still stands after the browser asked to close it, as one does that waits for its request: the page
   * can refuse that only once (above), so the next Escape is kept from the browser, and the dialog answers it again.
   */
  const stood = useRef(false);
  /** What had the focus as the dialog opened, to which the browser gives it back. */
  const opener = useRef<Element | null>(null);
  const open = useEffectEvent(() => {
    const element = dialog.current;
    opener.current = document.activeElement;
    if (element && !element.open) element.showModal();
    (initial?.current ?? element?.querySelector<HTMLElement>('h2'))?.focus();
  });
  useEffect(() => open(), []);
  // A dialog leaves with what drew it, still open, and WebKit then goes on refusing the focus to what is drawn where it stood,
  // the next screen's heading, until it has worked out the page's style again, which reading a height makes it do (S36c).
  useEffect(() => () => void document.body.offsetHeight, []);
  return (
    <dialog
      ref={dialog}
      className={className ? `card ${className}` : 'card'}
      role={role}
      aria-labelledby={labelledBy}
      aria-describedby={describedBy}
      aria-busy={busy}
      // A dialog's own close and Escape only: React would hand it another's on their way up.
      onClose={(event) => {
        if (event.target !== event.currentTarget) return;
        const place = movedOn(event.currentTarget, opener.current);
        onClose();
        place?.focus();
      }}
      onCancel={(event) => {
        if (event.target !== event.currentTarget) return;
        event.preventDefault();
        stood.current = true;
        onCancel();
      }}
      // Escape is the dialog's Cancel, not a key for the rail around it, which closes on Escape: the
      // browser fires cancel after the keydown has gone up through the page. One a control in the
      // dialog took for itself, as the formatting editor takes it, or one that ends a composition, is
      // not the dialog's.
      onKeyDown={(event) => {
        if (event.key !== 'Escape') return;
        event.stopPropagation();
        // A search field with words in it empties at the key, and the browser asks for no close.
        const empties = event.target instanceof HTMLInputElement && event.target.type === 'search' && event.target.value !== '';
        if ((onEscape || (stood.current && !empties)) && !event.defaultPrevented && !event.nativeEvent.isComposing) {
          event.preventDefault();
          (onEscape ?? onCancel)();
        }
      }}
    >
      {children}
      {/* What `announce` says while the dialog is open. */}
      <div className="visually-hidden announcer" aria-live="polite" aria-atomic="true" />
    </dialog>
  );
}
