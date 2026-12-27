// A research note to read (PLAN's S39c), the web's own: what a row of notes opens for a viewer of a team, in the place of the
// editor. The note's text with its formatting, whole, where the rows cut it short; the names of its tags and its projects;
// a copy of it (S39b), and Done. A link in it opens in a tab of its own.
import { useQuery } from '@tanstack/react-query';
import { type CSSProperties, Fragment, type ReactNode, useId } from 'react';
import { errorMessage } from '../api/client';
import type { Note, NoteRun, NoteSummary } from '../api/types';
import { noteQuery, projectsQuery, tagsQuery } from '../api/userData';
import { CopyMenu } from '../copies/CopyMenu';
import { copy } from '../copy';
import { darkThemeColor } from '../editor/noteColor';
import { followableScheme } from '../editor/runs';
import { useListOrder } from '../settings/syncedPreferences';
import { closeAtOnce, Modal } from '../shell/Modal';
import { applyOrder } from './listOrder';

export function NoteReading({ note, onClose }: { note: Pick<NoteSummary, 'id'>; onClose: () => void }) {
  const headingId = useId();
  const stored = useQuery(noteQuery(note.id));
  const tags = useQuery(tagsQuery);
  const projects = useQuery(projectsQuery);
  const { tagOrder, projectOrder } = useListOrder();
  const read = stored.data;
  /** The names of those the note holds, in the reader's own order; one since deleted is left out, as the rows leave it. */
  const names = (held: readonly string[], items: readonly { id: string; name: string }[] | undefined, order: readonly string[]) => {
    const ids = new Set(held.map((id) => id.toUpperCase()));
    return applyOrder(items ?? [], order, (item) => item.id).filter((item) => ids.has(item.id.toUpperCase()));
  };
  return (
    <Modal className="note-editor" labelledBy={headingId} onCancel={onClose} onClose={onClose}>
      <div className="note-editor-header">
        <h2 id={headingId} tabIndex={-1}>
          {copy.notes.note}
        </h2>
        <div className="note-editor-actions">
          {read && <CopyMenu of={{ kind: 'note', id: note.id }} />}
          <button type="button" onClick={() => closeAtOnce(onClose)}>
            {copy.spaces.viewer.done}
          </button>
        </div>
      </div>
      {stored.isError ? (
        <p className="error" role="alert">
          {errorMessage(stored.error)}
        </p>
      ) : !read ? (
        <p role="status">{copy.noteEditor.loading}</p>
      ) : (
        <>
          {read.formattingKept && <p className="note">{copy.spaces.viewer.formattingKept}</p>}
          <p className="note-reading">
            <NoteText note={read} />
          </p>
          <Named title={copy.noteEditor.tags} items={names(read.userTagIds, tags.data?.items, tagOrder)} />
          <Named title={copy.noteEditor.projects} items={names(read.projectIds, projects.data?.items, projectOrder)} />
        </>
      )}
    </Modal>
  );
}

function Named({ title, items }: { title: string; items: { id: string; name: string }[] }) {
  const titleId = useId();
  if (items.length === 0) return null;
  return (
    <>
      <h3 id={titleId}>{title}</h3>
      <ul className="chips" aria-labelledby={titleId}>
        {items.map((item) => (
          <li key={item.id} className="chip">
            {item.name}
          </li>
        ))}
      </ul>
    </>
  );
}

/** The note's text, in the formatting its runs carry, or as it is stored; the rows' words for one with none. */
function NoteText({ note }: { note: Pick<Note, 'bodyText' | 'runs'> }) {
  if (note.bodyText === '') return <em>{copy.notes.emptyNote}</em>;
  if (!note.runs) return <>{note.bodyText}</>;
  return (
    <>
      {note.runs.map((run, index) => (
        <Fragment key={index}>{drawn(run)}</Fragment>
      ))}
    </>
  );
}

function drawn(run: NoteRun): ReactNode {
  let text: ReactNode = run.text;
  if (run.underline) text = <u>{text}</u>;
  if (run.italic) text = <em>{text}</em>;
  if (run.bold) text = <strong>{text}</strong>;
  if (run.colorHex && /^[0-9A-Fa-f]{6}$/.test(run.colorHex)) {
    // Through the CSSOM, as the editor draws it: the page's policy refuses a style attribute.
    const color = { '--note-color': `#${run.colorHex}`, '--note-color-dark': darkThemeColor(run.colorHex) } as CSSProperties;
    text = (
      <span data-color={run.colorHex} style={color}>
        {text}
      </span>
    );
  }
  if (!run.linkURL) return text;
  // One of another kind, which a note from the Mac may hold, is drawn as linked and leads nowhere, as in the editor.
  if (!followableScheme(run.linkURL)) return <a>{text}</a>;
  return (
    <a href={run.linkURL} target="_blank" rel="noopener noreferrer nofollow">
      {text}
    </a>
  );
}
