// Words the reader typed that aren't saved, away from the field they were typed in (PLAN's S39c): shown as they were typed, to be
// copied, and asked about before they are let go.
import { useId, useRef, useState } from 'react';
import { copy } from '../copy';
import { Modal } from './Modal';

/**
 * One text, by its `name`, which `hideLabel` leaves to a screen reader where the page has just said it, with the button that copies
 * it; `onCopied` is told once the reader has the whole of it.
 */
export function KeptText({ name, hideLabel, text, onCopied }: { name: string; hideLabel?: boolean; text: string; onCopied?: () => void }) {
  const id = useId();
  const field = useRef<HTMLTextAreaElement>(null);
  const [outcome, setOutcome] = useState<string | null>(null);

  async function copyIt() {
    setOutcome(null);
    try {
      await navigator.clipboard.writeText(text);
      setOutcome(copy.cite.copied);
      onCopied?.();
    } catch {
      // An insecure origin, or a browser that refuses: selected, to copy by hand.
      setOutcome(copy.spaces.goneCopyFailed);
      field.current?.focus();
      field.current?.select();
    }
  }

  return (
    <div className="kept-text">
      <label htmlFor={id} className={hideLabel ? 'visually-hidden' : undefined}>
        {name}
      </label>
      <textarea
        ref={field}
        id={id}
        readOnly
        value={text}
        rows={Math.min(12, text.split('\n').length + 2)}
        // By hand, once the whole of it is what was selected.
        onCopy={({ currentTarget: { selectionStart, selectionEnd, value } }) => {
          if (selectionStart === 0 && selectionEnd === value.length) onCopied?.();
        }}
      />
      <div className="actions">
        <button type="button" aria-label={copy.spaces.goneCopy(name)} onClick={() => void copyIt()}>
          {copy.spaces.copy}
        </button>
        {/* In the page from the first, so that what it comes to say is heard. */}
        <span role="status">{outcome}</span>
      </div>
    </div>
  );
}

/** The question before what would take such words away: its `title`, what it does and `goOn`, the button that does it. */
export function LetThemGo({ title, body, goOn, onAnswer }: { title: string; body: string; goOn: string; onAnswer: (go: boolean) => void }) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      onCancel={() => onAnswer(false)}
      onClose={() => onAnswer(false)}
    >
      <h2 id={headingId} tabIndex={-1}>
        {title}
      </h2>
      <p id={messageId}>{body}</p>
      <div className="actions">
        <button ref={cancel} type="button" onClick={() => onAnswer(false)}>
          {copy.admin.cancel}
        </button>
        <button type="button" className="destructive" onClick={() => onAnswer(true)}>
          {goOn}
        </button>
      </div>
    </Modal>
  );
}
