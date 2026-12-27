// Saved searches (S17e) in Search, as the Mac's window offers them: Save this search, which names the
// search in the Save Search sheet, offering its words (`SaveSearchSheet`), and Saved searches, the sheet
// that lists them newest first (`SavedSearchesView`): a row recalls its search, whose run the server
// stamps from the saved search's own count; each row's watermark is evaluated in turn once the sheet
// opens, so a search that matches more than at its last run carries the NEW capsule and "+N since last
// run"; and a row is renamed, or deleted once the app's question is answered (S42a). Each sheet is a modal dialog: Escape is
// Cancel or Done. A viewer of a team (S39c) runs its searches, and saves, renames and deletes none; but anyone in a team may copy
// one to another space, or send a teammate a copy (S39b).
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect, useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import { collectionsQuery } from '../api/collections';
import type { EditorClient } from '../api/roles';
import {
  deleteSavedSearch,
  evaluateFreshness,
  renameSavedSearch,
  saveSearch,
  savedSearchesQuery,
  type SavedSearch,
} from '../api/searchSets';
import type { UserTag } from '../api/types';
import { CopyMenu } from '../copies/CopyMenu';
import { copy } from '../copy';
import { insideQuotes } from '../quotes';
import { announce, useAnswerSaid } from '../shell/announce';
import { focusIsLost, handBack } from '../shell/focus';
import { HeldButton } from '../shell/HeldButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { changedRecordOf, useVersionRead } from '../shell/recordChanged';
import { useEditorClient } from '../shell/role';
import { whose } from '../shell/space';
import type { SearchState } from './searchState';
import { searchFailure } from './tagRules';

/** The name a search is saved under: the text without the spaces around it, or none, when Save is off. */
export function savedName(text: string): string | undefined {
  const trimmed = text.replace(/^[ \t]+|[ \t]+$/g, '');
  return trimmed === '' ? undefined : trimmed;
}

/** The Save Search sheet: a name for the search, offered as its words, and Save, off while the name is empty. */
export function SaveSearchDialog({
  editor,
  state,
  userTags,
  onClose,
}: {
  editor: EditorClient;
  state: SearchState;
  /** The reader's tags, so that a search by a tag that is none of theirs says what that means. */
  userTags: UserTag[] | undefined;
  onClose: () => void;
}) {
  const headingId = useId();
  const field = useRef<HTMLInputElement>(null);
  const body = useRef<HTMLDivElement>(null);
  const words = state.keywords ?? '';
  const [name, setName] = useState(words.trim());
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);

  function close() {
    body.current?.closest('dialog')?.close();
  }

  async function save() {
    const saved = savedName(name);
    if (!saved || busy) return;
    setBusy(true);
    setFailure(null);
    try {
      await saveSearch(editor, saved, state);
      closeAtOnce(close);
      announce(copy.said.saved(saved));
    } catch (error) {
      setBusy(false);
      setFailure(searchFailure(error, state.userTagIds, userTags));
    }
  }

  return (
    <Modal className="save-search" labelledBy={headingId} initial={field} onCancel={close} onClose={onClose}>
      <div ref={body}>
        <h2 id={headingId} tabIndex={-1}>
          {copy.savedSearches.saveTitle}
        </h2>
        <form
          onSubmit={(event) => {
            event.preventDefault();
            void save();
          }}
        >
          <label>
            {copy.savedSearches.nameLabel}{' '}
            <input
              ref={field}
              type="text"
              value={name}
              placeholder={copy.savedSearches.namePlaceholder}
              onChange={(event) => setName(event.target.value)}
            />
          </label>
          {words.trim() !== '' && (
            <p className="query">
              <span className="label">{copy.savedSearches.queryLabel}</span> {words}
            </p>
          )}
        </form>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {copy.savedSearches.cancel}
          </button>
          <HeldButton type="button" off={savedName(name) === undefined || busy} onClick={() => void save()}>
            {copy.savedSearches.saveButton}
          </HeldButton>
        </div>
      </div>
    </Modal>
  );
}

/**
 * The Saved Searches sheet. A row's click hands its saved search to `onRecall`, which runs it and
 * stamps the run, and the sheet closes.
 */
export function SavedSearchesDialog({ onRecall, onClose }: { onRecall: (search: SavedSearch) => void; onClose: () => void }) {
  const client = useQueryClient();
  const editor = useEditorClient();
  const headingId = useId();
  const body = useRef<HTMLDivElement>(null);
  const searches = useQuery(savedSearchesQuery);
  const items = searches.data?.items;
  // A missing key is no badge: never run, nothing new, or not yet evaluated.
  const [fresh, setFresh] = useState<Record<string, number>>({});
  // The version of the search the rename was opened on, which its Save names (S38d).
  const [renaming, setRenaming] = useState<{ id: string; text: string; version?: number } | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  // The search whose Delete asks, as it was when it was pressed; and the collections, asked for as the sheet opens, so that
  // the question has at once those the search supplies.
  const [deleting, setDeleting] = useState<SavedSearch | null>(null);
  useQuery({ ...collectionsQuery, enabled: editor !== null });

  // Each row's watermark, one after another, as the Mac evaluates them: a cold count can take a while,
  // and one request per row at once would contend the index. Stopped when the list changes or the sheet
  // closes. Rows never run are counted by nothing.
  const identity = (items ?? []).map((item) => `${item.id}|${item.lastRunAt ?? ''}|${item.matchCountAtLastRun ?? ''}`).join(',');
  useEffect(() => {
    let stopped = false;
    void (async () => {
      for (const item of items ?? []) {
        if (stopped) return;
        if (item.lastRunAt === undefined) continue;
        try {
          const result = await evaluateFreshness(client, item.id);
          if (stopped) return;
          setFresh((counts) => {
            const next = { ...counts };
            if (result.newResults !== undefined) next[item.id] = result.newResults;
            else delete next[item.id];
            return next;
          });
        } catch {
          // A count that fails shows no badge, as the Mac's does.
        }
      }
    })();
    return () => {
      stopped = true;
    };
    // The identity says when the rows or their watermarks change.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [identity]);

  function close() {
    body.current?.closest('dialog')?.close();
  }

  const heading = () => body.current?.querySelector<HTMLElement>('h2');

  /**
   * Where the focus goes once a row's form has gone, and only once: back on its Rename, or on the heading where the row has
   * gone with it. A reader who has gone on meanwhile keeps their place.
   */
  const renamed = useRef<string | null>(null);
  useEffect(() => {
    if (renamed.current === null) return;
    const row = body.current?.querySelector<HTMLElement>(`[data-rename="${CSS.escape(renamed.current)}"]`);
    renamed.current = null;
    if (focusIsLost()) (row ?? heading())?.focus();
  }, [renaming, items]);

  /** A row's form goes, unless another row's has been opened since: an answer closes the one it was asked from. */
  function stopRenaming(id: string) {
    renamed.current = id;
    setRenaming((open) => (open?.id === id ? null : open));
  }

  async function rename(editor: EditorClient, id: string, name: string, version?: number) {
    setFailure(null);
    try {
      await renameSavedSearch(editor, id, name, version);
      stopRenaming(id);
    } catch (error) {
      // Refused because the search changed since the rename opened (S38d): what was typed stays, and Save again is made
      // from the search as the refusal found it.
      const changed = changedRecordOf(error);
      if (changed) setRenaming((open) => (open?.id === id ? { ...open, version: changed.version.number } : open));
      setFailure(errorMessage(error));
    }
  }

  /** The question answered. A deleted search's row stays until the list is read again, so the heading has the focus, not the row. */
  function answered({ id, name }: SavedSearch, deleted: boolean) {
    setDeleting(null);
    handBack(() => (deleted ? undefined : body.current?.querySelector<HTMLElement>(`[data-delete="${CSS.escape(id)}"]`)) ?? heading());
    if (deleted) announce(copy.said.deleted(name));
  }

  return (
    <Modal className="saved-searches" labelledBy={headingId} onCancel={close} onClose={onClose}>
      <div ref={body}>
        <h2 id={headingId} tabIndex={-1}>
          {copy.savedSearches.title}
        </h2>
        {searches.isError ? (
          <p className="error" role="alert">
            {errorMessage(searches.error)}
          </p>
        ) : items && items.length === 0 ? (
          <div className="empty">
            <h3>{copy.savedSearches.emptyTitle}</h3>
            <p>{editor ? copy.savedSearches.emptyDetail : copy.spaces.viewer.noSavedSearches}</p>
          </div>
        ) : (
          <ul className="saved-search-list" aria-label={copy.savedSearches.title}>
            {(items ?? []).map((item) =>
              editor && renaming?.id === item.id ? (
                <li key={item.id}>
                  <form
                    className="rename"
                    onSubmit={(event) => {
                      event.preventDefault();
                      void rename(editor, item.id, renaming.text, renaming.version);
                    }}
                  >
                    <label>
                      {copy.savedSearches.renameTitle}{' '}
                      <input
                        type="text"
                        // A rename is a choice the reader just made: the field takes the focus.
                        autoFocus
                        value={renaming.text}
                        placeholder={copy.savedSearches.renamePlaceholder}
                        onChange={(event) => setRenaming({ ...renaming, text: event.target.value })}
                      />
                    </label>
                    <button type="submit">{copy.savedSearches.renameSave}</button>
                    <button type="button" onClick={() => stopRenaming(item.id)}>
                      {copy.savedSearches.renameCancel}
                    </button>
                  </form>
                </li>
              ) : (
                <li key={item.id}>
                  <button
                    type="button"
                    className="recall"
                    onClick={() => {
                      onRecall(item);
                      close();
                    }}
                  >
                    <span className="name">
                      {item.name}
                      {item.id in fresh && <span className="new-badge">{copy.savedSearches.newBadge}</span>}
                    </span>
                    {item.queryText !== '' && <span className="caption">{item.queryText}</span>}
                    {/* The count is exact, which is what licenses printing a number rather than a vague "new results". */}
                    {item.id in fresh && <span className="fresh">{copy.savedSearches.fresh(fresh[item.id] ?? 0)}</span>}
                    {item.notRecalled.length > 0 && (
                      <span className="caption">
                        {copy.savedSearches.notRecalled(item.notRecalled.map((name) => copy.savedSearches.notRecalledNames[name] ?? name))}
                      </span>
                    )}
                  </button>
                  <div className="row-actions">
                    <CopyMenu of={{ kind: 'savedSearch', id: item.id, name: item.name }} />
                    {editor && (
                      <>
                        <button
                          type="button"
                          data-rename={item.id}
                          aria-label={`${copy.savedSearches.rename} ${item.name}`}
                          onClick={() => setRenaming({ id: item.id, text: item.name, version: item.version?.number })}
                        >
                          {copy.savedSearches.rename}
                        </button>
                        <button
                          type="button"
                          className="destructive"
                          data-delete={item.id}
                          aria-label={`${copy.savedSearches.delete} ${item.name}`}
                          onClick={() => {
                            setFailure(null);
                            setDeleting(item);
                          }}
                        >
                          {copy.savedSearches.delete}
                        </button>
                      </>
                    )}
                  </div>
                </li>
              ),
            )}
          </ul>
        )}
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {copy.savedSearches.done}
          </button>
        </div>
      </div>
      {editor && deleting && (
        <DeleteSavedSearch editor={editor} search={deleting} onClose={(deleted) => answered(deleting, deleted)} />
      )}
    </Modal>
  );
}

/** What the question says of the smart collections a search supplies, one by its name and several by how many. */
function suppliedLine(supplies: string[]): string {
  const [only] = supplies;
  if (only === undefined) return '';
  return supplies.length === 1 ? insideQuotes(copy.savedSearches.deleteCollection(only)) : copy.savedSearches.deleteCollections(supplies.length);
}

/**
 * The question before a saved search is deleted, the app's (`DeleteQuestion.savedSearch(named:smartCollections:)`, L174): its
 * name, what goes and what stays, and the smart collections it supplies, which have no documents without it. Nothing is deleted
 * before the question can say which those are, or that they can't be read. One changed since the list was read is not deleted, and
 * the question says who changed it and when.
 */
function DeleteSavedSearch({ editor: client, search, onClose }: { editor: EditorClient; search: SavedSearch; onClose: (deleted: boolean) => void }) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [version, refused] = useVersionRead(search.version?.number);
  const words = copy.savedSearches;
  // The smart collections linked to it, by the names their rows print. The question reads them again unless they were just
  // read, since one can have been linked meanwhile: undefined until then.
  const collections = useQuery(collectionsQuery);
  // Refused, or not asked for since the browser is offline: a list from before isn't gone by.
  const unread = collections.isPaused || (collections.isError && !collections.isFetching);
  const supplies =
    unread || collections.isFetching
      ? undefined
      : collections.data?.items.filter((collection) => collection.savedSearchId === search.id).map((collection) => collection.listName);
  const read = supplies ? suppliedLine(supplies) : unread ? words.deleteUnread : undefined;
  // What it has said of them stands, though they are read again behind it.
  const [supplied, setSupplied] = useState(read);
  if (supplied === undefined && read !== undefined) setSupplied(read);
  // A question that opens before they are read is read out without them, so they are said as they come, and that there are none.
  const [early] = useState(read === undefined);
  useAnswerSaid('', supplied === '' ? words.deleteSuppliesNone : supplied, { fromTheFirst: early });

  async function remove() {
    if (busy || supplied === undefined) return;
    setBusy(true);
    setFailure(null);
    try {
      await deleteSavedSearch(client, search.id, version);
      closeAtOnce(() => onClose(true));
    } catch (problem) {
      refused(problem);
      setFailure(errorMessage(problem));
      setBusy(false);
    }
  }

  // While the deletion is sent, Cancel and Escape wait for it: it cannot be called back.
  const leave = () => {
    if (!busy) onClose(false);
  };
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      onCancel={leave}
      onEscape={leave}
      onClose={() => {}}
    >
      <h2 id={headingId} tabIndex={-1}>
        {words.deleteTitle(search.name)}
      </h2>
      <p id={messageId}>
        {[whose(words.deleteMessage, copy.spaces.teams.savedSearchDeleteMessage), supplied ?? words.deleteReading].filter(Boolean).join(' ')}
      </p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={cancel} type="button" aria-disabled={busy} onClick={leave}>
          {words.deleteCancel}
        </button>
        <button type="button" className="destructive" aria-disabled={busy || supplied === undefined} onClick={() => void remove()}>
          {words.deleteConfirm}
        </button>
      </div>
    </Modal>
  );
}
