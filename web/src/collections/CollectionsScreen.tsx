// The Collections tab (PLAN's S18d), as the app's `CollectionListView` lists the user's collections:
// the most recently changed first, each by the name its row prints, with its count of documents, or
// Smart collection for one linked to a saved search, and the day it last changed; every project's at
// first, with the banner that scopes the list to the project the user works in, and back; New
// Collection, the Mac's sheet, which names it and opens its editor; Import Collection…, which makes a
// collection of a `.fruscollection` file and opens it (S18f); and on each row the app's context menu, in
// its order (FRUS-Explorer#1831, #2049): from S33f Export…, the editor's export sheet, opened on the format the
// collection last exported as in this browser; Rename, its Rename Collection alert, where a name left empty keeps the
// old one; Duplicate; Create Static Snapshot for a smart collection, which opens the snapshot (S18f); and
// Delete…, the web's own button for the menu's Delete, which asks the app's question first. The menu's
// Word Cloud waits for the web's word cloud (PLAN's S24i). A failed import or snapshot says why under
// the app's alert's title, the web's own place for it. A viewer of a team (S39c) opens and exports them, and makes and
// changes none.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useNavigate } from '@tanstack/react-router';
import { useEffect, useEffectEvent, useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import {
  collectionGone,
  collectionQuery,
  collectionsQuery,
  createCollection,
  deleteCollection,
  duplicateCollection,
  importCollectionFile,
  renameCollection,
  snapshotCollection,
  type CollectionListItem,
} from '../api/collections';
import type { EditorClient } from '../api/roles';
import { projectsQuery } from '../api/userData';
import { shortDate } from '../browse/CorporaScreen';
import { CopyMenu } from '../copies/CopyMenu';
import { copy } from '../copy';
import { insideQuotes } from '../quotes';
import { announce, useAnswerSaid } from '../shell/announce';
import { handBack } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useNotePage } from '../shell/notePage';
import { useActiveProjectId } from '../shell/ProjectPicker';
import { useVersionRead } from '../shell/recordChanged';
import { useEditorClient } from '../shell/role';
import { whose } from '../shell/space';
import { fieldKey, forgetFields, insteadOf } from '../shell/unsaved';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { CollectionExportSheet } from './CollectionExportSheet';
import { hiddenCollectionCount, managerDefaultShowAllCollections, visibleCollections } from './collectionRules';

/** A row's caption, as `CollectionRow` gives it: Smart collection or its documents, then its day. */
export function collectionCaption(collection: CollectionListItem): string {
  const holds = collection.isSmart ? copy.collections.smartLabel : collection.countLine;
  const day = shortDate(collection.lastModified);
  return day ? `${holds} · ${day}` : holds;
}

export function CollectionsScreen() {
  const client = useQueryClient();
  const editor = useEditorClient();
  const navigate = useNavigate();
  const notePage = useNotePage();
  const collections = useQuery(collectionsQuery);
  const projects = useQuery(projectsQuery);
  const active = useActiveProjectId(projects.data) ?? null;
  useDocumentTitle(copy.collections.title);
  useHeadingReady(!collections.isPending);
  const [showAll, setShowAll] = useState(managerDefaultShowAllCollections);
  const [creating, setCreating] = useState(false);
  const [renaming, setRenaming] = useState<CollectionListItem | null>(null);
  const [deleting, setDeleting] = useState<{ collection: CollectionListItem; index: number } | null>(null);
  // The collection whose export sheet is open from its row (L35), by its id, once the collection has been read for it.
  const [exporting, setExporting] = useState<string | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  // 'import' while a file is imported, or the id of the smart collection being snapshotted.
  const [busy, setBusy] = useState<string | null>(null);
  const heading = useRef<HTMLHeadingElement>(null);
  const newButton = useRef<HTMLButtonElement>(null);
  const fileInput = useRef<HTMLInputElement>(null);
  const list = useRef<HTMLUListElement>(null);
  const all = collections.data?.items;
  const shown = all ? visibleCollections(all, active, showAll) : undefined;
  const project = projects.data?.items.find((item) => item.id === active);
  const projectName = project && project.name !== '' ? project.name : copy.collections.untitledProject;
  // The banner's line for Show All and for the way back, which the button under it keeps the focus through where there is one.
  const hidden = all ? hiddenCollectionCount(all, active) : 0;
  const scopeLine = insideQuotes(
    showAll
      ? copy.collections.showingAll(projectName)
      : hidden > 0
        ? copy.collections.filteredWithHidden(projectName, hidden)
        : copy.collections.filteredNoHidden(projectName),
  );
  useAnswerSaid(String(showAll), all && scopeLine);

  /** Scopes the list to the project. With no collection outside it, there is no Show All to have the focus, and the heading has it. */
  function scopeToProject() {
    setShowAll(false);
    if (hidden === 0) handBack(() => heading.current);
  }

  /**
   * Export… from a row (`CollectionListExportSheet`, L35): the collection read for the sheet, as the app's reads its
   * entries and notes for itself, then the editor's export sheet over it.
   */
  async function exportFrom(collection: CollectionListItem) {
    setFailure(null);
    try {
      await client.fetchQuery(collectionQuery(collection.id));
      setExporting(collection.id);
    } catch (error) {
      setFailure(errorMessage(error));
      // Deleted in another window: its row goes once the list is read again.
      if (collectionGone(error)) void client.invalidateQueries({ queryKey: ['collections'] });
    }
  }

  async function duplicate(editor: EditorClient, collection: CollectionListItem) {
    setFailure(null);
    try {
      const made = await duplicateCollection(editor, collection.id);
      announce(copy.said.duplicated(made.name || copy.collectionEditor.untitled));
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  /** `importCollection(from:)`: the file chosen made a collection, whose editor then opens, if the reader is still here. */
  async function importFile(editor: EditorClient, file: File) {
    if (busy) return;
    setBusy('import');
    setFailure(null);
    const onPage = notePage();
    try {
      const made = await importCollectionFile(editor, file);
      if (onPage()) void navigate({ to: '/collections/$collectionId', params: { collectionId: made.id } });
    } catch (error) {
      setFailure(`${copy.collections.importFailedTitle}: ${errorMessage(error)}`);
    } finally {
      setBusy(null);
    }
  }

  /** `snapshotSmartCollection(_:)`: the smart collection's results made a collection, whose editor opens in the same way. */
  async function snapshot(editor: EditorClient, collection: CollectionListItem) {
    if (busy) return;
    setBusy(collection.id);
    setFailure(null);
    const onPage = notePage();
    try {
      const made = await snapshotCollection(editor, collection.id);
      if (onPage()) void navigate({ to: '/collections/$collectionId', params: { collectionId: made.id } });
    } catch (error) {
      setFailure(`${copy.collections.snapshotFailedTitle}: ${errorMessage(error)}`);
    } finally {
      setBusy(null);
    }
  }

  return (
    <section className="screen collections">
      <div className="screen-header">
        <h1 ref={heading} tabIndex={-1}>
          {copy.collections.title}
        </h1>
        {editor && (
          <>
            <button ref={newButton} type="button" onClick={() => setCreating(true)}>
              {copy.collections.new}
            </button>
            {/* aria-disabled, not disabled, so the button keeps its focus while the file is read. */}
            <button type="button" aria-disabled={busy !== null} onClick={() => busy === null && fileInput.current?.click()}>
              {copy.collections.importCollection}
            </button>
            <input
              ref={fileInput}
              type="file"
              className="visually-hidden"
              tabIndex={-1}
              aria-hidden="true"
              accept=".fruscollection,application/json"
              onChange={(event) => {
                const file = event.currentTarget.files?.[0];
                event.currentTarget.value = '';
                if (file) void importFile(editor, file);
              }}
            />
          </>
        )}
      </div>
      <p className="visually-hidden" role="status">
        {busy === 'import' ? copy.collections.importing : busy ? copy.collections.snapshotting : ''}
      </p>
      {active && all && (
        <div className="scope-banner">
          {showAll ? (
            <>
              <p>{scopeLine}</p>
              <button type="button" onClick={scopeToProject}>
                {copy.collections.scopeToProject(projectName)}
              </button>
            </>
          ) : (
            <>
              <p>{scopeLine}</p>
              {hidden > 0 && (
                <button type="button" onClick={() => setShowAll(true)}>
                  {copy.collections.showAll}
                </button>
              )}
            </>
          )}
        </div>
      )}
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {collections.isError ? (
        <p className="error" role="alert">
          {errorMessage(collections.error)}
        </p>
      ) : !shown ? (
        <p role="status">{copy.collections.loading}</p>
      ) : shown.length === 0 ? (
        <div className="empty">
          <h2>{copy.collections.emptyTitle}</h2>
          <p>{editor ? copy.collections.emptyDetail : copy.spaces.viewer.noCollections}</p>
          {editor && (
            <button type="button" onClick={() => setCreating(true)}>
              {copy.collections.emptyAction}
            </button>
          )}
        </div>
      ) : (
        <ul ref={list} className="collection-list" aria-label={copy.collections.title}>
          {shown.map((collection, index) => (
            <li key={collection.id} className="collection-row">
              <Link to="/collections/$collectionId" params={{ collectionId: collection.id }}>
                {collection.listName}
              </Link>
              <p className="meta">{collectionCaption(collection)}</p>
              <div className="row-actions">
                <button
                  type="button"
                  data-export={collection.id}
                  aria-label={`${copy.collections.export} ${collection.listName}`}
                  onClick={() => void exportFrom(collection)}
                >
                  {copy.collections.export}
                </button>
                <CopyMenu of={{ kind: 'collection', id: collection.id, name: collection.listName, smart: collection.isSmart }} />
                {editor && (
                  <>
                    <button
                      type="button"
                      data-rename={collection.id}
                      aria-label={`${copy.collections.rename} ${collection.listName}`}
                      onClick={() => setRenaming(collection)}
                    >
                      {copy.collections.rename}
                    </button>
                    <button
                      type="button"
                      aria-label={`${copy.collections.duplicate} ${collection.listName}`}
                      onClick={() => void duplicate(editor, collection)}
                    >
                      {copy.collections.duplicate}
                    </button>
                    {collection.isSmart && (
                      <button
                        type="button"
                        aria-label={`${copy.collections.snapshot}: ${collection.listName}`}
                        aria-disabled={busy !== null}
                        onClick={() => void snapshot(editor, collection)}
                      >
                        {copy.collections.snapshot}
                      </button>
                    )}
                    <button
                      type="button"
                      className="destructive"
                      data-id={collection.id}
                      aria-label={`${copy.collections.delete} ${collection.listName}`}
                      onClick={() => setDeleting({ collection, index })}
                    >
                      {copy.collections.delete}
                    </button>
                  </>
                )}
              </div>
            </li>
          ))}
        </ul>
      )}
      {creating && editor && (
        <NewCollection
          onClose={(made) => {
            setCreating(false);
            if (made) void navigate({ to: '/collections/$collectionId', params: { collectionId: made } });
            else handBack(() => newButton.current);
          }}
          onCreate={async (name) => (await createCollection(editor, name)).id}
        />
      )}
      {exporting && (
        <ListExport
          collectionId={exporting}
          onClose={() => {
            const id = exporting;
            setExporting(null);
            // Back to the row's Export…, wherever the row now sits, else to New Collection, or for a viewer the heading.
            handBack(() => {
              const buttons = [...(list.current?.querySelectorAll<HTMLButtonElement>('button[data-export]') ?? [])];
              return buttons.find((button) => button.dataset.export === id) ?? newButton.current ?? heading.current;
            });
          }}
        />
      )}
      {renaming && editor && (
        <RenameCollection
          collection={renaming}
          onClose={() => {
            const { id } = renaming;
            setRenaming(null);
            // Back to the row's Rename, wherever the row now sits, else to New Collection.
            handBack(() => {
              const buttons = [...(list.current?.querySelectorAll<HTMLButtonElement>('button[data-rename]') ?? [])];
              return buttons.find((button) => button.dataset.rename === id) ?? newButton.current;
            });
          }}
          onRename={async (name, version) => {
            const itsName = name.trim() === '' ? null : fieldKey('collection', renaming.id, 'name');
            await insteadOf(itsName, () => renameCollection(editor, renaming.id, name, version));
          }}
        />
      )}
      {deleting && editor && (
        <DeleteCollection
          collection={deleting.collection}
          onClose={(deleted) => {
            const { collection: gone, index } = deleting;
            setDeleting(null);
            handBack(() => {
              const buttons = [...(list.current?.querySelectorAll<HTMLButtonElement>('button.destructive') ?? [])];
              if (!deleted) return buttons.find((button) => button.dataset.id === gone.id);
              // To the next row's Delete…, else the one before, else New Collection; never the removed row's own,
              // which stays until the list is read again.
              const rest = buttons.filter((button) => button.dataset.id !== gone.id);
              return rest[index] ?? rest[index - 1] ?? newButton.current;
            });
            if (!deleted) return;
            forgetFields(fieldKey('collection', gone.id));
            announce(copy.said.deleted(gone.name || copy.collectionEditor.untitled));
          }}
          onDelete={(version) => deleteCollection(editor, deleting.collection.id, version)}
        />
      )}
    </section>
  );
}

/**
 * A row's export sheet (`CollectionListExportSheet`, L35, FRUS-Explorer#2049): the editor's, over the collection as the
 * server holds it, read again while the sheet is open as the editor's is. A collection deleted meanwhile closes it.
 */
function ListExport({ collectionId, onClose }: { collectionId: string; onClose: () => void }) {
  const detail = useQuery(collectionQuery(collectionId));
  const gone = collectionGone(detail.error);
  const close = useEffectEvent(onClose);
  useEffect(() => {
    if (!gone) return;
    // In a task of its own: the close hands the focus back, which commits at once, as an effect may not.
    const closing = setTimeout(() => close());
    return () => clearTimeout(closing);
  }, [gone]);
  return detail.data && !gone ? <CollectionExportSheet detail={detail.data} onClose={onClose} /> : null;
}

/** The Mac's New Collection sheet: a name, Cancel, and Create once the name has text. */
export function NewCollection({
  onClose,
  onCreate,
}: {
  /** With the new collection's id, or none for Cancel. */
  onClose: (made?: string) => void;
  onCreate: (name: string) => Promise<string>;
}) {
  const headingId = useId();
  const fieldId = useId();
  const field = useRef<HTMLInputElement>(null);
  const stillOpen = useStillOpen();
  const [name, setName] = useState('');
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const empty = name.trim() === '';

  async function create() {
    if (empty || busy) return;
    setBusy(true);
    setFailure(null);
    try {
      const made = await onCreate(name);
      if (stillOpen.current) closeAtOnce(() => onClose(made));
    } catch (error) {
      if (!stillOpen.current) return;
      setFailure(errorMessage(error));
      setBusy(false);
    }
  }

  return (
    <Modal className="new-collection" labelledBy={headingId} initial={field} onCancel={() => onClose()} onClose={() => {}}>
      <h2 id={headingId} tabIndex={-1}>
        {copy.collections.newTitle}
      </h2>
      <form
        onSubmit={(event) => {
          event.preventDefault();
          void create();
        }}
      >
        <label htmlFor={fieldId}>{copy.collections.newName}</label>
        <input
          ref={field}
          id={fieldId}
          type="text"
          autoComplete="off"
          value={name}
          placeholder={copy.collections.newNamePlaceholder}
          onChange={(event) => setName(event.target.value)}
        />
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="dialog-actions">
          <button type="button" onClick={() => onClose()}>
            {copy.collections.newCancel}
          </button>
          {/* aria-disabled, not disabled, so Create pressed by keyboard keeps its focus while it is made. */}
          <button type="submit" className="primary" aria-disabled={empty || busy}>
            {copy.collections.newCreate}
          </button>
        </div>
      </form>
    </Modal>
  );
}

/**
 * Whether a dialog is still drawn: an answer that comes after its Cancel or Escape leaves the screen as
 * the reader left it, rather than closing a dialog opened since, moving focus, or opening what it made.
 */
export function useStillOpen() {
  const open = useRef(false);
  useEffect(() => {
    open.current = true;
    return () => {
      open.current = false;
    };
  }, []);
  return open;
}

/**
 * The app's Rename Collection alert (`collectionRenameAlert`): the collection's name in a field, Cancel,
 * and Save, which commits it as the alert's does, a name left empty keeping the old one (the server's
 * `CollectionEditorCommit.rename`).
 */
function RenameCollection({
  collection,
  onClose,
  onRename,
}: {
  collection: CollectionListItem;
  onClose: () => void;
  /** Renames it, from `version`, the collection's version the list read (S38d). */
  onRename: (name: string, version: number | undefined) => Promise<unknown>;
}) {
  const headingId = useId();
  const field = useRef<HTMLInputElement>(null);
  const stillOpen = useStillOpen();
  const [version, refused] = useVersionRead(collection.version?.number);
  // The name as saved, as the app seeds its field, so an unnamed collection's is empty.
  const [name, setName] = useState(collection.name);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);

  async function save() {
    if (busy) return;
    // The field as it opened writes nothing, as the alert's does: sent, a name the list showed before a
    // rename elsewhere would undo it.
    if (name === collection.name) {
      onClose();
      return;
    }
    setBusy(true);
    setFailure(null);
    try {
      await onRename(name, version);
      if (stillOpen.current) closeAtOnce(onClose);
    } catch (error) {
      if (!stillOpen.current) return;
      refused(error);
      setFailure(errorMessage(error));
      setBusy(false);
    }
  }

  return (
    <Modal className="rename-collection" labelledBy={headingId} initial={field} onCancel={onClose} onClose={() => {}}>
      <h2 id={headingId} tabIndex={-1}>
        {copy.collections.renameTitle}
      </h2>
      <form
        onSubmit={(event) => {
          event.preventDefault();
          void save();
        }}
      >
        <input
          ref={field}
          type="text"
          value={name}
          aria-label={copy.collections.renamePlaceholder}
          placeholder={copy.collections.renamePlaceholder}
          onChange={(event) => setName(event.target.value)}
        />
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="dialog-actions">
          <button type="button" onClick={onClose}>
            {copy.collections.renameCancel}
          </button>
          {/* aria-disabled, not disabled, so Save pressed by keyboard keeps its focus while the name is saved. */}
          <button type="submit" className="primary" aria-disabled={busy}>
            {copy.collections.renameSave}
          </button>
        </div>
      </form>
    </Modal>
  );
}

/** Delete…'s question, the app's (`CollectionDeletion`), for the one collection a row deletes. */
function DeleteCollection({
  collection,
  onClose,
  onDelete,
}: {
  collection: CollectionListItem;
  onClose: (deleted: boolean) => void;
  /** Deletes it, from `version`, the collection's version the list read (S38d). */
  onDelete: (version: number | undefined) => Promise<void>;
}) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  const stillOpen = useStillOpen();
  const [version, refused] = useVersionRead(collection.version?.number);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);

  async function confirm() {
    if (busy) return;
    setBusy(true);
    setFailure(null);
    try {
      await onDelete(version);
      if (stillOpen.current) closeAtOnce(() => onClose(true));
    } catch (error) {
      if (!stillOpen.current) return;
      refused(error);
      setFailure(errorMessage(error));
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
      onCancel={() => onClose(false)}
      onClose={() => {}}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.collections.deleteTitle(collection.listName)}
      </h2>
      <p id={messageId}>{whose(copy.collections.deleteMessage, copy.spaces.teams.collectionDelete)}</p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="dialog-actions">
        <button ref={cancel} type="button" onClick={() => onClose(false)}>
          {copy.collections.deleteCancel}
        </button>
        <button type="button" className="destructive" aria-disabled={busy} onClick={() => void confirm()}>
          {copy.collections.deleteConfirm}
        </button>
      </div>
    </Modal>
  );
}
