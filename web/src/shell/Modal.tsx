// A modal dialog, as the app's sheets and alerts are: open while it is drawn, its first focus where
// it names, Escape its Cancel, its close after a request committed at once, and its parent told at
// once that it has closed, before another key can be pressed, so that the next one finds the page
// without it. The tag editor's, Merge Tag's and the reader's Remove Highlight. A dialog that may stay
// open on Escape, as the note editor does while it asks Discard Changes?, takes the key itself
// (`onEscape`).
import { type ReactNode, useEffect, useEffectEvent, useRef } from 'react';
import { flushSync } from 'react-dom';

/**
 * Commits at once what `close` changes, as a dialog's going. After a request, or as the browser
 * closes a dialog, React would commit it only in a later task. By then the reader may have pressed a
 * key; and while a dialog stands open the page around it is inert and takes no focus, which would
 * fall to the page's body when the dialog went.
 */
export function closeAtOnce(close: () => void): void {
  flushSync(close);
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
  /**
   * The dialog has closed, by its element's `close()` or by the browser: said once, before the next key. One that goes, still
   * open, with what drew it says nothing.
   */
  onClose: () => void;
  children: ReactNode;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  /**
   * Whether the dialog still stands after the browser asked to close it, as one does that waits for its request: the page
   * can refuse that only once (above), so the next Escape is kept from the browser, and the dialog answers it again.
   */
  const stood = useRef(false);
  const open = useEffectEvent(() => {
    const element = dialog.current;
    if (element && !element.open) element.showModal();
    (initial?.current ?? element?.querySelector<HTMLElement>('h2'))?.focus();
  });
  useEffect(() => open(), []);
  // A browser gives the focus back to what opened a dialog as it closes, but fires `close` only later, Chromium at its next
  // frame. A press on the opener in between met a page that still had the dialog open, and was lost. So the parent is told as
  // `open` goes from the element, which it does in the close itself, whoever closes it: an observer hears of that before the
  // browser's next task, and so before another key.
  const closed = useEffectEvent(() => closeAtOnce(onClose));
  useEffect(() => {
    const element = dialog.current;
    if (!element) return;
    const observer = new MutationObserver(() => {
      if (!element.open) closed();
    });
    observer.observe(element, { attributeFilter: ['open'] });
    return () => observer.disconnect();
  }, []);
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
      onCancel={(event) => {
        // A dialog's own Escape only: React would hand it another's on its way up.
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
