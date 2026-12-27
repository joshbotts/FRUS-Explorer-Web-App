// The Archives Visits list (PLAN's S30c), at /visits, as the app's `ArchiveVisitListView` draws it: the user's plans, the
// most recently changed first, each row its name, the kit's count of what it derives or how many documents seed it, the
// day it was changed, and, amber, how many of its documents this server holds when it lacks some; each row's Rename,
// Duplicate, which opens the copy, and Delete, which asks first; and the list's last row, New Archives Visit, which makes
// a plan under the active project and opens its editor. A viewer of a team (S39c) opens each, and makes and changes none.
import { useQuery } from '@tanstack/react-query';
import { Link, useNavigate } from '@tanstack/react-router';
import { useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import type { EditorClient } from '../api/roles';
import type { RecordStamp } from '../api/types';
import { createVisit, deleteVisit, duplicateVisit, editVisit, visitsQuery, type VisitPlanItem } from '../api/visits';
import { shortDate } from '../browse/CorporaScreen';
import { useCopying } from '../copies/CopyMenu';
import { copy } from '../copy';
import { ResearchNav } from '../research/ResearchNav';
import { announce } from '../shell/announce';
import { handBack } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { MenuButton, type MenuEntry } from '../shell/MenuButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useNotePage } from '../shell/notePage';
import { useVersionRead } from '../shell/recordChanged';
import { useEditorClient } from '../shell/role';
import { whose } from '../shell/space';
import { fieldKey, forgetFields, insteadOf } from '../shell/unsaved';
import { useDocumentTitle } from '../shell/useDocumentTitle';

/** A row's line (`summaryLine`): the kit's count once derived, its documents' until then, and the day it changed. */
export function visitRowLine(plan: VisitPlanItem): string {
  const parts = [plan.summary ?? copy.visits.documents(plan.documentCount)];
  const modified = shortDate(plan.lastModified ?? undefined);
  if (modified) parts.push(copy.visits.modified(modified));
  return parts.join(' · ');
}

export function VisitsScreen() {
  const editor = useEditorClient();
  const navigate = useNavigate();
  const notePage = useNotePage();
  const visits = useQuery(visitsQuery);
  useDocumentTitle(copy.visits.title);
  useHeadingReady(!visits.isPending);
  const [failure, setFailure] = useState<string | null>(null);
  const [renaming, setRenaming] = useState<VisitPlanItem | null>(null);
  const [deleting, setDeleting] = useState<VisitPlanItem | null>(null);
  const heading = useRef<HTMLHeadingElement>(null);
  const newButton = useRef<HTMLButtonElement>(null);
  const list = useRef<HTMLUListElement>(null);
  const items = visits.data?.items;

  /**
   * Back to the row's menu once its dialog closes, wherever the row now sits; for a plan deleted, to the row that took its
   * place, else the one before it, else New Archives Visit; or the heading, where the reader may change none by then.
   */
  function backTo(id: string, index: number, deleted: boolean) {
    handBack(() => {
      const menus = [...(list.current?.querySelectorAll<HTMLElement>('li[data-plan]') ?? [])].map((row) => ({
        id: row.dataset.plan,
        button: row.querySelector<HTMLElement>('.visit-row-menu > button'),
      }));
      if (!deleted) {
        return menus.find((menu) => menu.id === id)?.button ?? newButton.current ?? heading.current;
      }
      const rest = menus.filter((menu) => menu.id !== id);
      return rest[index]?.button ?? rest[index - 1]?.button ?? newButton.current ?? heading.current;
    });
  }

  async function create(editor: EditorClient) {
    setFailure(null);
    const onPage = notePage();
    try {
      const plan = await createVisit(editor);
      if (onPage()) void navigate({ to: '/visits/$planId', params: { planId: plan.id } });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  async function duplicate(editor: EditorClient, plan: VisitPlanItem) {
    setFailure(null);
    const onPage = notePage();
    try {
      const copied = await duplicateVisit(editor, plan.id);
      if (onPage()) void navigate({ to: '/visits/$planId', params: { planId: copied.id } });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  return (
    <section className="screen research visits">
      <h1 ref={heading} tabIndex={-1}>
        {copy.visits.title}
      </h1>
      <ResearchNav />
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {visits.isError ? (
        <p className="error" role="alert">
          {errorMessage(visits.error)}
        </p>
      ) : !items ? (
        <p role="status">{whose(copy.visits.loading, copy.spaces.teams.loadingVisits)}</p>
      ) : items.length === 0 ? (
        <div className="empty">
          <h2>{copy.visits.emptyTitle}</h2>
          <p>{editor ? copy.visits.emptyDetail : copy.spaces.viewer.noVisits}</p>
        </div>
      ) : (
        <>
          <ul ref={list} className="visit-list" aria-label={copy.visits.title}>
            {items.map((plan) => (
              <li key={plan.id} className="visit-row" data-plan={plan.id}>
                <Link to="/visits/$planId" params={{ planId: plan.id }} className="visit-name">
                  {plan.displayName}
                </Link>
                <RowMenu
                  plan={plan}
                  edits={
                    editor && {
                      onRename: () => setRenaming(plan),
                      onDuplicate: () => void duplicate(editor, plan),
                      onDelete: () => setDeleting(plan),
                    }
                  }
                />
                <p className="meta">{visitRowLine(plan)}</p>
                {plan.indexedDocumentCount < plan.documentCount && (
                  <p className="count warning">
                    {copy.visits.coverage(plan.indexedDocumentCount, copy.visits.documents(plan.documentCount))}
                  </p>
                )}
              </li>
            ))}
          </ul>
          <p className="note">{copy.visits.footer}</p>
        </>
      )}
      {/* Every list ends with its New row, reachable from the empty state too. */}
      {editor && (
        <div className="manage">
          <button ref={newButton} type="button" onClick={() => void create(editor)}>
            {copy.visits.new}
          </button>
        </div>
      )}
      {renaming && editor && (
        <RenameVisitDialog
          editor={editor}
          plan={renaming}
          onClose={() => {
            const { id } = renaming;
            setRenaming(null);
            backTo(id, items?.findIndex((plan) => plan.id === id) ?? 0, false);
          }}
        />
      )}
      {deleting && editor && (
        <DeleteVisitDialog
          editor={editor}
          plan={deleting}
          onClose={(deleted) => {
            const { id, displayName } = deleting;
            setDeleting(null);
            backTo(id, items?.findIndex((plan) => plan.id === id) ?? 0, deleted);
            if (deleted) announce(copy.said.deleted(displayName));
          }}
        />
      )}
    </section>
  );
}

/** A plan's menu in its row: what an editor may do with it, and for anyone in a team its copies (S39b); none for a reader with neither. */
function RowMenu({ plan, edits }: { plan: VisitPlanItem; /** Null for a viewer. */ edits: { onRename: () => void; onDuplicate: () => void; onDelete: () => void } | null }) {
  const copies = useCopying({ kind: 'visitPlan', id: plan.id, name: plan.displayName });
  const entries: MenuEntry[] = edits
    ? [
        { kind: 'item', label: copy.visits.rename, onSelect: edits.onRename },
        { kind: 'item', label: copy.visits.duplicate, onSelect: edits.onDuplicate },
        ...copies.entries,
        { kind: 'item', label: copy.visits.delete, destructive: true, onSelect: edits.onDelete },
      ]
    : copies.entries;
  if (entries.length === 0) return copies.dialog;
  return (
    <>
      <MenuButton label="⋯" accessibleLabel={copy.visits.rowMenu(plan.displayName)} className="visit-row-menu" entries={entries} />
      {copies.dialog}
    </>
  );
}

/** Rename Archives Visit: the name as typed, trimmed by the server's rule; an empty one renames nothing. */
function RenameVisitDialog({ editor, plan, onClose }: { editor: EditorClient; plan: VisitPlanItem; onClose: () => void }) {
  const headingId = useId();
  const field = useRef<HTMLInputElement>(null);
  const [draft, setDraft] = useState(plan.name);
  const [failure, setFailure] = useState<string | null>(null);
  const [version, refused] = useVersionRead(plan.version?.number);
  function close() {
    field.current?.closest('dialog')?.close();
  }
  async function save() {
    try {
      const itsName = draft.trim() === '' ? null : fieldKey('visitPlan', plan.id, 'name');
      await insteadOf(itsName, () => editVisit(editor, plan.id, { name: draft }, version));
      closeAtOnce(close);
    } catch (error) {
      refused(error);
      setFailure(errorMessage(error));
    }
  }
  return (
    <Modal className="visit-rename" labelledBy={headingId} initial={field} onCancel={close} onClose={onClose}>
      <form
        onSubmit={(event) => {
          event.preventDefault();
          void save();
        }}
      >
        <h2 id={headingId} tabIndex={-1}>
          {copy.visits.renameTitle}
        </h2>
        <label>
          {copy.visits.renamePlaceholder}{' '}
          <input ref={field} type="text" value={draft} onChange={(event) => setDraft(event.target.value)} />
        </label>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {copy.visits.cancel}
          </button>
          <button type="submit">{copy.visits.save}</button>
        </div>
      </form>
    </Modal>
  );
}

/** The question before a delete, which names what goes with the plan. */
export function DeleteVisitDialog({
  editor,
  plan,
  onClose,
}: {
  editor: EditorClient;
  plan: { id: string; version?: RecordStamp };
  onClose: (deleted: boolean) => void;
}) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  const deleted = useRef(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [version, refused] = useVersionRead(plan.version?.number);
  function close() {
    cancel.current?.closest('dialog')?.close();
  }
  async function remove() {
    try {
      await deleteVisit(editor, plan.id, version);
      forgetFields(fieldKey('visitPlan', plan.id));
      deleted.current = true;
      closeAtOnce(close);
    } catch (error) {
      refused(error);
      setFailure(errorMessage(error));
    }
  }
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      onCancel={close}
      onClose={() => onClose(deleted.current)}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.visits.deleteTitle}
      </h2>
      <p id={messageId}>{copy.visits.deleteMessage}</p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={cancel} type="button" onClick={close}>
          {copy.visits.cancel}
        </button>
        <button type="button" className="destructive" onClick={() => void remove()}>
          {copy.visits.delete}
        </button>
      </div>
    </Modal>
  );
}
