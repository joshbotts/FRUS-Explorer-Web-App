// The research note editor (PLAN's S15d), as the app's sheet: New Research Note or Edit Note, and
// in it the note's text with the Formatting switch, its tags with a field that makes one at once,
// its projects, and the document's summaries to insert into it; Delete for a note being edited,
// which asks All Notes' Delete Note? first; Discard, which Escape is, and which asks Discard
// Changes? while the editor holds something Save would write that it did not open with, and leaves
// at once otherwise, both as the app's editor asks since FRUS-Explorer#1941 (L19,
// noteEditorRules.ts); and Save, which asks nothing. Escape is taken at the key, in the editor and
// in both questions, so that Chrome, which lets a page refuse a dialog's close only once between
// two of the reader's other inputs, cannot close the editor while it holds changes; a close the
// browser makes anyway opens it again and asks. The browser's own ways out ask by the same rule
// (S36d): Back, Forward and the app's moves to another page ask Discard Changes?, through the
// router's blocker, a Back or Forward stepped back while it asks, and go on only on Discard
// Changes; a reload or a close of the tab asks the browser's own question, through `beforeunload`;
// with nothing to lose each goes at once; and a move to another page takes the editor with the
// page, whose heading then takes the focus. A new note starts filed under the project the reader
// works in, as the app's does, which leaving it so does not count as a change. A save is the
// edit's, as the app's: the text and its formatting go only when the text was changed here, as
// runs when it was changed with formatting on and as plain text, which drops the formatting, when
// it was typed with it off; otherwise the store keeps both as they are. Ids a list does not show,
// a tag or project gone since or one the Mac's data names, are kept as the note has them, and the
// tags and projects are boxes to tick, in name order, the web's own, where the app's picker waits
// for S17b.
import { useQuery } from '@tanstack/react-query';
import { type BlockerFn, useRouter } from '@tanstack/react-router';
import { Component, lazy, type ReactNode, Suspense, useEffect, useEffectEvent, useId, useRef, useState } from 'react';
import { ApiError, errorMessage } from '../api/client';
import type { EditorClient } from '../api/roles';
import type { ChangedRecord, NoteRun, NoteSummary, Summary, UserTag } from '../api/types';
import {
  createNote,
  createTag,
  documentNotesQuery,
  documentSummariesQuery,
  type NoteChanges,
  noteGone,
  noteQuery,
  notesQuery,
  projectsQuery,
  tagsQuery,
  updateNote,
} from '../api/userData';
import { CopyMenu } from '../copies/CopyMenu';
import { copy } from '../copy';
import type { RichTextEditorHandle } from '../editor/RichTextEditor';
import { runsText, withSummary } from '../editor/runs';
import { useNoteEditorRichText } from '../settings/preferences';
import { useListOrder } from '../settings/syncedPreferences';
import { applyOrder } from './listOrder';
import { announce } from '../shell/announce';
import { handBack } from '../shell/focus';
import { undrawn } from '../shell/leaving';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useActiveProjectId } from '../shell/ProjectPicker';
import { changedRecordOf } from '../shell/recordChanged';
import { DeleteNote } from './DeleteNote';
import { holdsChanges, type NoteSnapshot } from './noteEditorRules';
import { SummaryReadingText } from './SummaryReadingText';

const RichTextEditor = lazy(() => import('../editor/RichTextEditor'));

/** The formatting editor, or, when its code could not be loaded, nothing, so the note opens plain. */
class EditorBoundary extends Component<{ onFailure: () => void; children: ReactNode }, { failed: boolean }> {
  override state = { failed: false };

  static getDerivedStateFromError() {
    return { failed: true };
  }

  override componentDidCatch() {
    this.props.onFailure();
  }

  override render() {
    return this.state.failed ? null : this.props.children;
  }
}

/** The note's text as it stands, its formatting or null for none, and whether it was changed here. */
interface Body {
  text: string;
  runs: NoteRun[] | null;
  edited: boolean;
}

interface Draft {
  body: Body;
  userTagIds: string[];
  projectIds: string[];
  selectedSummaryIds: string[];
}

/** A new note's draft: no text, no formatting, on no tag, project or summary. */
const emptyDraft: Draft = { body: { text: '', runs: null, edited: false }, userTagIds: [], projectIds: [], selectedSummaryIds: [] };

/** The draft as the rule before a discard reads it, with whether the note it opened kept formatting the server could not give. */
function snapshot(draft: Draft, formattingKept = false): NoteSnapshot {
  const { body, userTagIds, projectIds, selectedSummaryIds } = draft;
  return { text: body.text, runs: body.runs, edited: body.edited, formattingKept, userTagIds, projectIds, selectedSummaryIds };
}

const upper = (id: string) => id.toUpperCase();

/** Whether runs carry any formatting, which an edit typed with formatting off drops. */
function carriesFormatting(runs: readonly NoteRun[] | null | undefined): boolean {
  return !!runs?.some((run) => run.bold || run.italic || run.underline || run.colorHex !== undefined || run.linkURL !== undefined);
}

/** The ids to save: those ticked that a list shows or the note already holds, in the order ticked. */
function kept(ids: readonly string[], listed: readonly { id: string }[], held: readonly string[] = []): string[] {
  const keep = new Set([...listed.map((item) => upper(item.id)), ...held.map(upper)]);
  return ids.filter((id) => keep.has(upper(id)));
}

function toggled(ids: readonly string[], id: string, on: boolean): string[] {
  const rest = ids.filter((other) => upper(other) !== upper(id));
  return on ? [...rest, id] : rest;
}

export type NoteEditorOutcome = 'saved' | 'deleted' | 'discarded';

export function NoteEditor({
  editor: client,
  volumeId,
  documentId,
  note,
  linkedHighlightId,
  onClose,
}: {
  editor: EditorClient;
  volumeId: string;
  documentId: string;
  /** The note to edit; none for a new one. */
  note?: Pick<NoteSummary, 'id' | 'volumeId' | 'documentId'>;
  /** The highlight a new note is the note of, the rail's Add Note to Highlight. */
  linkedHighlightId?: string;
  /**
   * The editor left on purpose, once: saved, deleted or discarded. A move to another page or document takes the editor
   * away with the page instead, as its caller closes it there, and calls nothing.
   */
  onClose: (outcome: NoteEditorOutcome) => void;
}) {
  const headingId = useId();
  const bodyHeadingId = useId();
  const bodyId = useId();
  const textarea = useRef<HTMLTextAreaElement>(null);
  const editorHandle = useRef<RichTextEditorHandle>(null);
  const editing = note !== undefined;
  const stored = useQuery({ ...noteQuery(note?.id ?? ''), enabled: editing });
  const tags = useQuery(tagsQuery);
  const projects = useQuery(projectsQuery);
  const activeProjectId = useActiveProjectId(projects.data);
  const summaries = useQuery(documentSummariesQuery(volumeId, documentId));
  const [richText, setRichText] = useNoteEditorRichText();
  // For this note only: its formatting could not be shown, or the editor could not be loaded.
  const [fallback, setFallback] = useState<'unreadable' | 'failed' | null>(null);
  const formatted = richText === 'true' && fallback === null;
  const [draft, setDraft] = useState<Draft | null>(() => (editing ? null : emptyDraft));
  // What the editor opened with, recorded once, as the app's `opening` is, which Discard and Escape hold
  // the draft to before they let it go.
  const [opening, setOpening] = useState<NoteSnapshot | null>(() => (editing ? null : snapshot(emptyDraft)));
  /**
   * The note's version the draft was made from, which a save names (S38d): the opening's read, and after a save refused
   * because the note changed since, the version that refusal showed, so that a save from there puts the draft in its place.
   */
  const [base, setBase] = useState<number | undefined>(undefined);
  /** The note as it stood when a save was refused because it had changed since the draft's version. */
  const [changedSince, setChangedSince] = useState<ChangedRecord | null>(null);
  // From this opening's own read, never from a copy an earlier one left in the cache, which a change
  // in another tab or browser, or a tag deleted since, may have made old; and not from one whose
  // read again failed, as for a note deleted elsewhere, whose refusal is shown.
  if (draft === null && stored.data && stored.isFetchedAfterMount && !stored.isError) {
    const { bodyText, runs, userTagIds, projectIds, selectedSummaryIds, formattingKept } = stored.data;
    const first: Draft = { body: { text: bodyText, runs, edited: false }, userTagIds, projectIds, selectedSummaryIds };
    setDraft(first);
    setOpening(snapshot(first, formattingKept === true));
    setBase(stored.data.version?.number);
  }
  /** What the note says now, once the read after a refused save has brought the version the refusal named. */
  const now =
    changedSince && stored.data && (stored.data.version?.number ?? 0) >= changedSince.version.number ? stored.data : null;
  // A new note starts filed under the project the reader works in, as the app's does (`startingProjects`), in what it
  // opened with as in its draft, so that leaving it so asks nothing: once the projects have been read, before which the
  // editor shows no project to tick.
  const [filed, setFiled] = useState(editing);
  if (!filed && (projects.data || projects.isError)) {
    setFiled(true);
    const projectIds = activeProjectId ? [activeProjectId] : [];
    setDraft((earlier) => earlier && { ...earlier, projectIds });
    setOpening((earlier) => earlier && { ...earlier, projectIds });
  }
  /** The question up, Discard Changes? or Delete Note?, keyed so that one asked again is drawn above the editor again. */
  const [question, setQuestion] = useState<{ kind: 'discard' | 'delete'; key: number } | null>(null);
  /** Where focus was when the question was asked, which it goes back to when the reader keeps the note. */
  const askedFrom = useRef<HTMLElement | null>(null);
  /** Set as the editor leaves on purpose, so a close of its dialog that comes after is not taken for the browser's own. */
  const left = useRef(false);
  /** Set once the editor lets the page go, as it leaves or with a move: nothing asks after it, the browser's question among them. */
  const released = useRef(false);
  /** The tags made here, which the list may not hold yet. */
  const [made, setMade] = useState<UserTag[]>([]);
  const [newTag, setNewTag] = useState('');
  const [making, setMaking] = useState(false);
  const [announcement, setAnnouncement] = useState('');
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);

  // A note deleted elsewhere leaves the lists it was in.
  useEffect(() => {
    if (!note || !noteGone(stored.error)) return;
    void client.invalidateQueries({ queryKey: notesQuery.queryKey });
    void client.invalidateQueries({ queryKey: documentNotesQuery(note.volumeId, note.documentId).queryKey });
  }, [client, note, stored.error]);

  // A new note's text takes focus, once its heading has had it, as the dialog opens; in the plain
  // field at once, in the formatting editor once it has loaded.
  useEffect(() => {
    if (!editing) textarea.current?.focus();
  }, [editing]);

  // Both lists in the reader's own order (S17f), as the app's note editor lists them.
  const { tagOrder, projectOrder } = useListOrder();
  const tagItems = [
    ...applyOrder(tags.data?.items ?? [], tagOrder, (tag) => tag.id),
    ...made.filter((tag) => !tags.data?.items.some((listed) => listed.id === tag.id)),
  ];
  const projectItems = applyOrder(projects.data?.items ?? [], projectOrder, (project) => project.id);
  const summaryItems = summaries.data?.items ?? [];

  function setBody(body: Body) {
    setDraft((earlier) => earlier && { ...earlier, body });
  }

  /** Whether leaving now would lose something done here, the app's `hasChanges`; a note not yet read holds nothing. */
  const changed = draft !== null && opening !== null && holdsChanges(opening, snapshot(draft));
  /** And whether it would lose words. */
  const unsaved = draft !== null && draft.body.edited && draft.body.text !== opening?.text;

  /** Leaves on purpose, once: saved, deleted or discarded. */
  function leave(outcome: NoteEditorOutcome) {
    if (left.current) return;
    left.current = true;
    released.current = true;
    onClose(outcome);
  }

  /** Asks Discard Changes? or Delete Note?, from where focus is. */
  function ask(kind: 'discard' | 'delete') {
    askedFrom.current = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    setQuestion((asked) => ({ kind, key: (asked?.key ?? 0) + 1 }));
  }

  /** The editor's own dialog. */
  const dialogElement = () => document.getElementById(headingId)?.closest('dialog') ?? null;

  /** The reader keeps the note: the question goes, and focus goes back where it was asked from, else to the heading. */
  function keep() {
    setQuestion(null);
    handBack(() => {
      const dialog = dialogElement();
      const back = askedFrom.current;
      return back && back !== dialog && back.isConnected && dialog?.contains(back) ? back : dialog?.querySelector<HTMLElement>('h2');
    });
  }

  /** Discard, and Escape: leaves at once when there is nothing to lose, and asks Discard Changes? when there is (`requestDiscard`). */
  function discard() {
    if (busy) return;
    if (changed) ask('discard');
    else leave('discarded');
  }

  /**
   * The editor's dialog closed by the browser rather than by the editor, as Chrome closes one on a second close request
   * between two of the reader's other inputs whatever the page says. A save on its way decides: the editor opens again
   * and waits for it. Otherwise, with nothing to lose the editor has gone; else it opens again and asks, as the app's
   * guard keeps a sheet that would lose changes, focus coming back to its heading.
   */
  function closedByTheBrowser() {
    if (left.current) return;
    // A move let go, the page not yet gone: the editor goes now.
    if (released.current) {
      leave('discarded');
      return;
    }
    if (busy) {
      dialogElement()?.showModal();
      return;
    }
    if (!changed) {
      leave('discarded');
      return;
    }
    dialogElement()?.showModal();
    ask('discard');
  }

  /** Whether leaving now would lose something, as the last render had it: the browser asks between renders. */
  const holding = useRef(false);
  useEffect(() => {
    holding.current = changed;
  });
  /** A move held on Discard Changes?, which the answer settles, true to stay and false to go on, and whether it stays on this page. */
  const held = useRef<{ settle: (stay: boolean) => void; samePage: boolean } | null>(null);

  /**
   * A move let go, after which nothing asks. One that stays on this page leaves the editor open, so the editor leaves,
   * and focus goes back where its caller puts it. One to another page or document takes the editor away with the page,
   * as such a move always has, so the page it goes to takes the focus at its heading.
   */
  function letGo(samePage: boolean) {
    released.current = true;
    // Once the call that moved is done, which may be one of React's own steps, as an effect's move is.
    if (samePage) queueMicrotask(() => leave('discarded'));
  }

  /**
   * A move to another page while the editor is open, by Back, Forward or the app. It is refused while a save is on its
   * way, while Delete Note? is up, and while another move waits on Discard Changes?. With nothing to lose it goes at
   * once; otherwise it waits on Discard Changes?, asked as Discard asks it. True to stay, false to go, and null once
   * asked, the answer then going to `settle`.
   */
  const leaving = useEffectEvent((samePage: boolean, settle: (stay: boolean) => void): boolean | null => {
    if (held.current || busy || question?.kind === 'delete') return true;
    if (!changed) {
      letGo(samePage);
      return false;
    }
    held.current = { settle, samePage };
    if (question?.kind !== 'discard') ask('discard');
    return null;
  });

  // The browser's own ways out ask as Discard does: Back, Forward and the app's moves to another page through the
  // router's blocker (`leaving`), and a reload or a close of the tab through `beforeunload`, which the browser asks in
  // its own words while the editor holds changes. A move that only replaces the address on this page, as the reader's
  // rail does, loses nothing and asks nothing. A move off the app asks too, though the router gives it the address it
  // leaves as the one it goes to. With no router, as for the editor alone in a unit test, there is nothing to ask.
  const history = (useRouter({ warn: false }) as ReturnType<typeof useRouter> | undefined)?.history;
  useEffect(() => {
    if (!history) return;
    const blockerFn: BlockerFn = ({ action, currentLocation, nextLocation }) => {
      const samePage = nextLocation.pathname === currentLocation.pathname;
      const inPlace = action === 'REPLACE' && samePage && nextLocation.href !== currentLocation.href;
      if (released.current || inPlace) return false;
      if (action === 'PUSH' || action === 'REPLACE') {
        // Not yet made: the router waits for the answer.
        return new Promise<boolean>((settle) => {
          const answer = leaving(samePage, settle);
          if (answer !== null) settle(answer);
        });
      }
      // Back, Forward or a step of several, which the browser has already made. Held, its address would show the page it
      // went to, and the router would measure the next step from this page, so another while the question is up would land
      // wrong or reload the page. It is stepped back at once, and taken again on Discard Changes.
      const steps = nextLocation.state.__TSR_index - currentLocation.state.__TSR_index;
      return (
        leaving(samePage, (stay) => {
          if (!stay) history.go(steps, { ignoreBlocker: true });
        }) ?? true
      );
    };
    // Of a page that shows nothing, whoever is there may not be the one who wrote it, and is asked nothing of it.
    const release = history.block({ blockerFn, enableBeforeUnload: () => holding.current && !released.current && !undrawn() });
    return () => {
      release();
      // The editor gone, a move it held goes on.
      const move = held.current;
      held.current = null;
      move?.settle(false);
    };
  }, [history]);

  /**
   * Discard Changes? answered. Keep Editing stays, and so does a move held on it. Discard Changes leaves, and a move held
   * on it goes on: one to another page takes the editor with it (`letGo`).
   */
  function answered(discarded: boolean) {
    const move = held.current;
    held.current = null;
    move?.settle(!discarded);
    if (!discarded) keep();
    else if (move && !move.samePage) {
      letGo(false);
      setQuestion(null);
    } else leave('discarded');
  }

  async function addTag() {
    const name = newTag.trim();
    if (!name || making) return;
    setMaking(true);
    setFailure(null);
    try {
      // Made at once, as the app's is, so Discard keeps it.
      const tag = await createTag(client, name);
      setMade((earlier) => [...earlier, tag]);
      setDraft((earlier) => earlier && { ...earlier, userTagIds: toggled(earlier.userTagIds, tag.id, true) });
      setNewTag('');
      setAnnouncement(copy.tagPicker.created(tag.name));
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setMaking(false);
    }
  }

  /**
   * Insert into note, as the app's: the summary's plain text, a structured one's fields as *Label: text*
   * paragraphs since FRUS-Explorer#1824, after a blank line, or alone in an empty note.
   */
  function insert(summary: Summary) {
    if (!draft || draft.selectedSummaryIds.some((id) => upper(id) === upper(summary.id))) return;
    setDraft({ ...draft, selectedSummaryIds: [...draft.selectedSummaryIds, summary.id] });
    const { text } = draft.body;
    const inserted = summary.reading.text;
    if (formatted && editorHandle.current) {
      // The web's own: added to the formatted text, whose formatting stays, where the app's drops it.
      editorHandle.current.insertSummary(inserted);
    } else if (formatted) {
      // The same while the formatting editor is still loading: added to the runs it will open with.
      const runs = withSummary(draft.body.runs, text, inserted);
      setBody({ text: runsText(runs), runs, edited: true });
    } else {
      setBody({ text: text === '' ? inserted : `${text}\n\n${inserted}`, runs: null, edited: true });
    }
  }

  async function save() {
    if (!draft || busy) return;
    const lists = {
      userTagIds: kept(draft.userTagIds, tagItems, stored.data?.userTagIds),
      projectIds: kept(draft.projectIds, projectItems, stored.data?.projectIds),
      selectedSummaryIds: kept(draft.selectedSummaryIds, summaryItems, stored.data?.selectedSummaryIds),
    };
    setBusy(true);
    setFailure(null);
    try {
      if (note) {
        const changes: NoteChanges = { ...lists };
        if (draft.body.edited) {
          changes.bodyText = draft.body.text;
          changes.runs = draft.body.runs;
        }
        await updateNote(client, note, changes, base);
      } else {
        await createNote(client, volumeId, documentId, {
          bodyText: draft.body.text,
          runs: draft.body.edited ? draft.body.runs : null,
          ...lists,
          ...(linkedHighlightId ? { linkedHighlightId } : {}),
        });
      }
      closeAtOnce(() => leave('saved'));
    } catch (error) {
      setBusy(false);
      // Changed since the draft's version (S38d): the draft stays as it is, the note as it now stands is shown under it,
      // and a save from here puts the draft in its place, since the reader has now been shown what it replaces.
      const record = changedRecordOf(error);
      if (record) {
        setChangedSince(record);
        setBase(record.version.number);
        setFailure(`${errorMessage(error)} ${copy.recordChanged.kept}`);
        return;
      }
      setChangedSince(null);
      setFailure(errorMessage(error));
      // A tag, project or summary the server no longer has: the lists and the note are read again,
      // so what is gone is not sent again.
      if (error instanceof ApiError && (error.code === 'TAG_NOT_FOUND' || error.code === 'INVALID_FIELD')) {
        for (const key of [tagsQuery.queryKey, projectsQuery.queryKey, documentSummariesQuery(volumeId, documentId).queryKey]) {
          void client.invalidateQueries({ queryKey: key });
        }
        if (note) void client.invalidateQueries({ queryKey: noteQuery(note.id).queryKey });
      }
    }
  }

  // A plain note has no formatting to keep: what the formatting editor cannot show is its line breaks.
  const unreadable = stored.data?.runs || stored.data?.formattingKept ? copy.noteEditor.unreadable : copy.noteEditor.unreadablePlain;
  // A note with formatting, the server's or made here before the editor failed, loses it once its
  // text is typed in the plain field, so the sentence says so, as the one for a note it cannot show.
  const hasFormatting = stored.data?.formattingKept === true || carriesFormatting(stored.data?.runs) || carriesFormatting(draft?.body.runs);
  const notice =
    fallback === 'failed'
      ? hasFormatting
        ? copy.noteEditor.editorFailedFormatted
        : copy.noteEditor.editorFailed
      : fallback === 'unreadable'
        ? unreadable
        : stored.data?.formattingKept && !draft?.body.edited
          ? copy.noteEditor.formattingKept
          : null;

  return (
    <Modal className="note-editor" labelledBy={headingId} onCancel={discard} onEscape={discard} onClose={closedByTheBrowser}>
      <div className="note-editor-header">
        <h2 id={headingId} tabIndex={-1}>
          {editing ? copy.noteEditor.titleEdit : copy.noteEditor.titleNew}
        </h2>
        {note && draft && (
          <div className="note-editor-actions">
            {/* A copy is of the note as it is saved (S39b). */}
            <CopyMenu of={{ kind: 'note', id: note.id }} unsaved={changed || busy} />
            {/* aria-disabled, not disabled, so a press by keyboard keeps its focus. */}
            <button type="button" className="destructive" aria-disabled={busy} onClick={() => !busy && ask('delete')}>
              {copy.noteEditor.delete}
            </button>
          </div>
        )}
      </div>
      {!draft ? (
        stored.isError ? (
          <p className="error" role="alert">
            {errorMessage(stored.error)}
          </p>
        ) : (
          <p role="status">{copy.noteEditor.loading}</p>
        )
      ) : (
        <>
          <section className="note-text" aria-labelledby={bodyHeadingId}>
            <div className="note-text-header">
              <h3 id={bodyHeadingId}>{copy.noteEditor.body}</h3>
              {/* Named by the word it shows: the app's hidden "Formatted text" would not match it. */}
              <label className="switch">
                <input
                  type="checkbox"
                  role="switch"
                  checked={formatted}
                  // Held off, not disabled: a press that turned it on may be how the editor was found to fail, and the focus
                  // stays (S36c).
                  aria-disabled={fallback !== null || undefined}
                  onChange={(event) => {
                    if (fallback === null) setRichText(event.target.checked ? 'true' : 'false');
                  }}
                />{' '}
                {copy.noteEditor.formatting}
              </label>
            </div>
            {/* Said as it comes, while the reader is in the field below: that its formatting would be lost, or cannot show. */}
            <div aria-live="polite">{notice && <p className="note">{notice}</p>}</div>
            {formatted ? (
              <EditorBoundary onFailure={() => setFallback('failed')}>
                <Suspense fallback={<p role="status">{copy.noteEditor.editorLoading}</p>}>
                  <RichTextEditor
                    ref={editorHandle}
                    id={bodyId}
                    label={copy.noteEditor.bodyLabel}
                    runs={draft.body.runs}
                    text={draft.body.text}
                    unsaved={unsaved}
                    autoFocus={!editing}
                    onChange={(runs) => setBody({ text: runsText(runs), runs, edited: true })}
                    onDiscard={discard}
                    onUnreadable={() => setFallback('unreadable')}
                  />
                </Suspense>
              </EditorBoundary>
            ) : (
              <textarea
                ref={textarea}
                id={bodyId}
                className="note-body plain"
                aria-label={copy.noteEditor.bodyLabel}
                value={draft.body.text}
                data-unsaved={unsaved}
                rows={8}
                // Typed with formatting off: the formatting goes, as the app's setPlainBody drops it.
                onChange={(event) => setBody({ text: event.target.value.replace(/\0/g, ' '), runs: null, edited: true })}
              />
            )}
          </section>
          <fieldset className="note-assignments">
            <legend>{copy.noteEditor.tags}</legend>
            {!tags.data && !tags.isError ? (
              <p role="status">{copy.research.loading}</p>
            ) : tagItems.length === 0 ? (
              <p className="note">{copy.noteEditor.tagsEmpty}</p>
            ) : (
              <ul className="assignment-options">
                {tagItems.map((tag) => (
                  <li key={tag.id}>
                    <label>
                      <input
                        type="checkbox"
                        checked={draft.userTagIds.some((id) => upper(id) === upper(tag.id))}
                        onChange={(event) => setDraft({ ...draft, userTagIds: toggled(draft.userTagIds, tag.id, event.target.checked) })}
                      />{' '}
                      {tag.name}
                    </label>
                  </li>
                ))}
              </ul>
            )}
            <form
              className="new-tag"
              onSubmit={(event) => {
                event.preventDefault();
                void addTag();
              }}
            >
              <input
                type="text"
                value={newTag}
                placeholder={copy.noteEditor.newTag}
                aria-label={copy.noteEditor.newTag}
                onChange={(event) => setNewTag(event.target.value)}
              />
              {/* aria-disabled, not disabled, so Add pressed by keyboard keeps its focus while the tag is made. */}
              <button type="submit" aria-disabled={newTag.trim() === '' || making}>
                {copy.noteEditor.addTag}
              </button>
            </form>
            <p className="visually-hidden" role="status">
              {announcement}
            </p>
          </fieldset>
          <fieldset className="note-assignments">
            <legend>{copy.noteEditor.projects}</legend>
            {projects.data && projectItems.length === 0 ? (
              <p className="note">{copy.noteEditor.projectsEmpty}</p>
            ) : (
              <ul className="assignment-options">
                {projectItems.map((project) => (
                  <li key={project.id}>
                    <label>
                      <input
                        type="checkbox"
                        checked={draft.projectIds.some((id) => upper(id) === upper(project.id))}
                        onChange={(event) => setDraft({ ...draft, projectIds: toggled(draft.projectIds, project.id, event.target.checked) })}
                      />{' '}
                      {project.name}
                    </label>
                  </li>
                ))}
              </ul>
            )}
          </fieldset>
          {summaryItems.length > 0 && (
            <section className="note-summaries" aria-labelledby={`${headingId}-summaries`}>
              <h3 id={`${headingId}-summaries`}>{copy.noteEditor.summaries}</h3>
              <ul>
                {summaryItems.map((summary) => (
                  <SummaryRow
                    key={summary.id}
                    summary={summary}
                    inserted={draft.selectedSummaryIds.some((id) => upper(id) === upper(summary.id))}
                    onInsert={() => {
                      insert(summary);
                      announce(copy.said.summaryInserted);
                    }}
                    onRemove={() =>
                      setDraft({ ...draft, selectedSummaryIds: draft.selectedSummaryIds.filter((id) => upper(id) !== upper(summary.id)) })
                    }
                  />
                ))}
              </ul>
            </section>
          )}
        </>
      )}
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {now && (
        <section className="note-now" aria-labelledby={`${headingId}-now`}>
          <h3 id={`${headingId}-now`}>{copy.noteEditor.nowSaved}</h3>
          <p className="note-now-text">{now.bodyText === '' ? copy.noteEditor.nowSavedEmpty : now.bodyText}</p>
        </section>
      )}
      <div className="actions">
        <button type="button" aria-disabled={busy} onClick={discard}>
          {copy.noteEditor.discard}
        </button>
        {draft && (
          <button type="button" aria-disabled={busy} onClick={() => void save()}>
            {copy.noteEditor.save}
          </button>
        )}
      </div>
      {question?.kind === 'discard' && (
        <DiscardChanges key={question.key} isNewNote={!editing} onClose={answered} />
      )}
      {question?.kind === 'delete' && note && (
        // All Notes' own question, in its words, as the app's editor asks it (`DeleteNoteConfirmation`).
        <DeleteNote key={question.key} editor={client} note={note} version={base} onClose={(deleted) => (deleted ? leave('deleted') : keep())} />
      )}
    </Modal>
  );
}

/**
 * Discard Changes?, the app's (`DiscardChangesConfirmation`): what has not been saved, a new note's or an edit's, then Keep
 * Editing, which takes focus and which Escape is, and Discard Changes, which leaves the note as it was. Escape is taken at
 * the key, as the editor's is: a question asked and kept by Escape alone, again and again, would otherwise run down
 * Chrome's allowance of separate closes, until one Escape closed the editor with the question.
 */
function DiscardChanges({ isNewNote, onClose }: { isNewNote: boolean; onClose: (discarded: boolean) => void }) {
  const headingId = useId();
  const messageId = useId();
  const keepEditing = useRef<HTMLButtonElement>(null);
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={keepEditing}
      onCancel={() => onClose(false)}
      onEscape={() => onClose(false)}
      onClose={() => {}}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.noteEditor.discardTitle}
      </h2>
      <p id={messageId}>{isNewNote ? copy.noteEditor.discardMessageNew : copy.noteEditor.discardMessageEdit}</p>
      <div className="actions">
        <button ref={keepEditing} type="button" onClick={() => onClose(false)}>
          {copy.noteEditor.keepEditing}
        </button>
        <button type="button" className="destructive" onClick={() => onClose(true)}>
          {copy.noteEditor.discardConfirm}
        </button>
      </div>
    </Modal>
  );
}

/**
 * A summary in the editor's Generated Summaries, as the reader shows it (a structured summary's fields),
 * to three lines, with Insert into note, or Remove from note once it is in, which only unticks it, as the
 * app's leaves the text.
 */
function SummaryRow({ summary, inserted, onInsert, onRemove }: { summary: Summary; inserted: boolean; onInsert: () => void; onRemove: () => void }) {
  const textId = useId();
  return (
    <li className="note-summary">
      <p id={textId} className="note-summary-text">
        <SummaryReadingText reading={summary.reading} />
      </p>
      {inserted ? (
        <button type="button" className="destructive" aria-describedby={textId} onClick={onRemove}>
          {copy.noteEditor.remove}
        </button>
      ) : (
        <button type="button" aria-describedby={textId} onClick={onInsert}>
          {copy.noteEditor.insert}
        </button>
      )}
    </li>
  );
}
