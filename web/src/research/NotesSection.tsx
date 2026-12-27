// The Research rail's Notes section (PLAN's S15d), as the app's rail lists a document's notes: the
// last changed first, each its plain text to three lines, or Empty note, and the time since it
// changed, a row that opens the note in the editor; then, just after a highlight is made, Add Note
// to Highlight, which makes a note that the highlight takes as its own, as the app's link; and Add
// Note. No row is deleted here, as none is in the app's rail: All Notes and the editor delete. A
// document's note block from a research database says so under its text (S16e), the web's own line. A viewer of a team
// adds none, and a row opens the note for them to read (S39c).
import { useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import type { NoteSummary } from '../api/types';
import { copy } from '../copy';
import { NoteEditor } from './NoteEditor';
import { NoteReading } from './NoteReading';
import { railText, timeSince } from './notesRules';
import { handBack } from '../shell/focus';
import { useEditorClient } from '../shell/role';
import { useNow } from '../shell/useNow';

/** What the editor is open on: a note, a new one, or a new one for the pending highlight. */
type Composing = { note: NoteSummary } | { linkedHighlightId?: string };

export function NotesSection({
  volumeId,
  documentId,
  notes,
  error,
  pendingHighlightId,
  onPendingUsed,
  namedNoteId,
  namedNoteMissing = false,
  onDeleted,
  toggle,
}: {
  volumeId: string;
  documentId: string;
  notes?: NoteSummary[];
  error: unknown;
  /** The highlight made last on this page, which Add Note to Highlight makes a note for. */
  pendingHighlightId?: string | null;
  /** Add Note to Highlight was chosen: the highlight is no longer pending, saved or not, as the app's. */
  onPendingUsed?: () => void;
  /** The note the address names, whose row is marked, and whether it isn't among these (`useNamedNote.ts`). */
  namedNoteId?: string;
  namedNoteMissing?: boolean;
  /** Told, by its id, of a note that the reader deletes in its editor. */
  onDeleted?: (id: string) => void;
  /** The section's disclosure, which takes focus when the row that opened the editor has gone. */
  toggle: { current: HTMLButtonElement | null };
}) {
  const now = useNow();
  const list = useRef<HTMLDivElement>(null);
  const [composing, setComposing] = useState<Composing | null>(null);
  const editor = useEditorClient();
  /** What opened the editor, which focus goes back to. */
  const opener = useRef<{ noteId?: string; action?: 'add' | 'addToHighlight' } | null>(null);

  function closed() {
    const from = opener.current;
    setComposing(null);
    // Once the dialog has gone: while it is open, all else is inert.
    // A new note's editor hands focus to Add Note, opened from it or from Add Note to Highlight, which
    // is gone once chosen and stays after Add Note: Enter again never links a note by surprise.
    handBack(() => {
      const root = list.current;
      const target =
        from?.noteId !== undefined
          ? root?.querySelector<HTMLButtonElement>(`button.note-row[data-id="${CSS.escape(from.noteId)}"]`)
          : root?.querySelector<HTMLButtonElement>('button.add-note:not(.add-to-highlight)');
      return target ?? toggle.current;
    });
  }

  if (error) {
    return (
      <p className="error" role="alert">
        {errorMessage(error)}
      </p>
    );
  }
  if (!notes) return <p role="status">{copy.notes.loading}</p>;
  return (
    <div ref={list}>
      {namedNoteMissing && (
        <p className="note note-not-here" tabIndex={-1}>
          {copy.teamNotes.notHere}
        </p>
      )}
      {notes.length === 0 && !editor && <p className="note">{copy.spaces.viewer.noNotes}</p>}
      {notes.length > 0 && (
        <ul className="note-list">
          {notes.map((note) => (
            <li key={note.id}>
              <button
                type="button"
                className="note-row"
                data-id={note.id}
                aria-current={note.id === namedNoteId ? 'true' : undefined}
                aria-haspopup="dialog"
                onClick={() => {
                  opener.current = { noteId: note.id };
                  setComposing({ note });
                }}
              >
                <span className={note.bodyText === '' ? 'note-row-text empty' : 'note-row-text'}>{railText(note.bodyText)}</span>
                {note.fromResearchDatabase && <span className="note-row-origin">{copy.notes.fromResearchDatabase}</span>}
                <time className="note-row-time" dateTime={note.lastModified ?? undefined}>
                  {timeSince(note.lastModified, now)}
                </time>
              </button>
            </li>
          ))}
        </ul>
      )}
      {editor && (
        <div className="note-actions">
          {pendingHighlightId && (
            <button
              type="button"
              className="add-note add-to-highlight"
              aria-haspopup="dialog"
              onClick={() => {
                opener.current = { action: 'addToHighlight' };
                setComposing({ linkedHighlightId: pendingHighlightId });
                onPendingUsed?.();
              }}
            >
              {copy.notes.addToHighlight}
            </button>
          )}
          <button
            type="button"
            className="add-note"
            aria-haspopup="dialog"
            onClick={() => {
              opener.current = { action: 'add' };
              setComposing({});
            }}
          >
            <span aria-hidden="true">+</span> {copy.notes.add}
          </button>
        </div>
      )}
      {composing && !editor && 'note' in composing && <NoteReading note={composing.note} onClose={closed} />}
      {composing && editor && (
        <NoteEditor
          editor={editor}
          volumeId={volumeId}
          documentId={documentId}
          note={'note' in composing ? composing.note : undefined}
          linkedHighlightId={'note' in composing ? undefined : composing.linkedHighlightId}
          onClose={(outcome) => {
            if (outcome === 'deleted' && 'note' in composing) onDeleted?.(composing.note.id);
            closed();
          }}
        />
      )}
    </div>
  );
}
