// The question All Notes asks before a note is deleted, as the app's: Delete Note?, its sentence,
// and Delete and Cancel, Cancel first. The note editor's Delete asks it too, in All Notes' words, as
// the app's has since FRUS-Explorer#1941 (L19).
import { useQueryClient } from '@tanstack/react-query';
import { useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import type { NoteSummary } from '../api/types';
import { deleteNote } from '../api/userData';
import { copy } from '../copy';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useVersionRead } from '../shell/recordChanged';

/**
 * Asks, then deletes `note`, from `version`, the note's version the page read (S38d); `onClose` says whether it was
 * deleted. One changed since is not deleted, and the question says who changed it and when.
 */
export function DeleteNote({
  note,
  version,
  onClose,
}: {
  note: Pick<NoteSummary, 'id' | 'volumeId' | 'documentId'>;
  version?: number;
  onClose: (deleted: boolean) => void;
}) {
  const client = useQueryClient();
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [read, refused] = useVersionRead(version);

  async function remove() {
    if (busy) return;
    setBusy(true);
    setFailure(null);
    try {
      await deleteNote(client, note, read);
      closeAtOnce(() => onClose(true));
    } catch (problem) {
      refused(problem);
      setFailure(errorMessage(problem));
      setBusy(false);
    }
  }

  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      // While the deletion is sent, Cancel and Escape wait for it: it cannot be called back. Escape is taken at the key,
      // so a second one cannot have the browser close the question while it waits, nor, over the note editor, close the
      // editor with it.
      onCancel={() => {
        if (!busy) onClose(false);
      }}
      onEscape={() => {
        if (!busy) onClose(false);
      }}
      onClose={() => {}}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.allNotes.deleteTitle}
      </h2>
      <p id={messageId}>{copy.allNotes.deleteMessage}</p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={cancel} type="button" aria-disabled={busy} onClick={() => !busy && onClose(false)}>
          {copy.allNotes.deleteCancel}
        </button>
        <button type="button" className="destructive" aria-disabled={busy} onClick={() => void remove()}>
          {copy.allNotes.deleteConfirm}
        </button>
      </div>
    </Modal>
  );
}
