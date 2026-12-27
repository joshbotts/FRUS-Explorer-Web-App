// The tag editor behind a row of Settings ▸ Tags, as the app's `TagEditorView` lays it out: the name,
// then Manage, with Merge into Another Tag… and Delete Tag and the sentence that says what each does;
// Delete Tag asks first, as the app's confirmation does. And Merge Tag (`MergeTagSheet`), which the
// editor hands to its host, as the app's does. Each is a modal dialog: Escape is Cancel.
import { useQuery } from '@tanstack/react-query';
import { useEffect, useEffectEvent, useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import type { EditorClient } from '../api/roles';
import { savedSearchesQuery } from '../api/searchSets';
import type { UserTag } from '../api/types';
import { deleteTag, mergeTag, renameTag } from '../api/userData';
import { copy } from '../copy';
import { insideQuotes } from '../quotes';
import { caseFolded } from '../search/tagRules';
import { HeldButton } from '../shell/HeldButton';
import { Modal } from '../shell/Modal';
import { useVersionRead } from '../shell/recordChanged';

/** What becomes of the saved searches that filter by `tag` once it is gone, as `DeleteQuestion.tag` says it; none where none does. */
function useSearchesLine(tag: UserTag): string | undefined {
  const searches = useQuery(savedSearchesQuery);
  const id = caseFolded(tag.id);
  const named = (searches.data?.items ?? []).filter((saved) => saved.search.userTagIds?.some((each) => caseFolded(each) === id));
  const [only] = named;
  if (only === undefined) return undefined;
  return named.length === 1 ? insideQuotes(copy.tagEditor.deleteSearch(only.name)) : copy.tagEditor.deleteSearches(named.length);
}

export function TagEditor({
  editor: client,
  tag,
  peerTagCount,
  isNew,
  onMerge,
  onClose,
}: {
  editor: EditorClient;
  tag: UserTag;
  /** How many tags there are, so Merge can say there is nothing to merge into. */
  peerTagCount: number;
  /** A tag just made, opened to be named: Merge and Delete are hidden, as the app hides them. */
  isNew: boolean;
  onMerge: () => void;
  /** Called once the editor has closed, with whether the tag is gone. */
  onClose: (gone: boolean) => void;
}) {
  const headingId = useId();
  const field = useRef<HTMLInputElement>(null);
  const [name, setName] = useState(tag.name);
  const [confirming, setConfirming] = useState(false);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [version, refused] = useVersionRead(tag.version?.number);
  // Asked for as the editor opens, so that Delete Tag's question has it at once.
  const searchesLine = useSearchesLine(tag);
  const deleteButton = useRef<HTMLButtonElement>(null);
  const outcome = useRef<{ gone: boolean; merge: boolean }>({ gone: false, merge: false });
  const dialog = useRef<HTMLDivElement>(null);
  /** What follows the confirmation once it has gone: focus back on Delete Tag, or the editor closed. */
  const afterConfirmation = useRef<'return' | 'close' | null>(null);

  function close(result: { gone: boolean; merge: boolean } = { gone: false, merge: false }) {
    outcome.current = result;
    dialog.current?.closest('dialog')?.close();
  }

  // Only once the confirmation has left the page: until then the editor beneath it is inert, and
  // takes no focus.
  const confirmationGone = useEffectEvent(() => {
    const next = afterConfirmation.current;
    afterConfirmation.current = null;
    if (next === 'return') deleteButton.current?.focus();
    else if (next === 'close') close({ gone: true, merge: false });
  });
  useEffect(() => {
    if (!confirming) confirmationGone();
  }, [confirming]);

  async function save() {
    const trimmed = name.trim();
    if (!trimmed || busy) return;
    if (trimmed === tag.name) return close();
    setBusy(true);
    setFailure(null);
    try {
      await renameTag(client, tag.id, trimmed, version);
      close();
    } catch (error) {
      setBusy(false);
      refused(error);
      setFailure(errorMessage(error));
    }
  }

  async function remove() {
    if (busy) return;
    setBusy(true);
    setFailure(null);
    try {
      await deleteTag(client, tag.id, version);
      afterConfirmation.current = 'close';
    } catch (error) {
      setBusy(false);
      refused(error);
      setFailure(errorMessage(error));
      afterConfirmation.current = 'return';
    }
    setConfirming(false);
  }

  return (
    <>
      <Modal
        className="tag-editor"
        labelledBy={headingId}
        initial={field}
        onCancel={() => close()}
        onClose={() => (outcome.current.merge ? onMerge() : onClose(outcome.current.gone))}
      >
        <div ref={dialog}>
          <h2 id={headingId} tabIndex={-1}>
            {copy.tagEditor.title}
          </h2>
          <form
            onSubmit={(event) => {
              event.preventDefault();
              void save();
            }}
          >
            <h3>{copy.tagEditor.nameHeader}</h3>
            <input
              ref={field}
              type="text"
              value={name}
              placeholder={copy.tagEditor.namePlaceholder}
              aria-label={copy.tagEditor.nameField}
              onChange={(event) => setName(event.target.value)}
            />
          </form>
          {!isNew && (
            <>
              <h3>{copy.tagEditor.manage}</h3>
              <div className="manage">
                <HeldButton type="button" off={peerTagCount < 2 || busy} onClick={() => close({ gone: false, merge: true })}>
                  {copy.tagEditor.merge}
                </HeldButton>
                <HeldButton ref={deleteButton} type="button" className="destructive" off={busy} onClick={() => setConfirming(true)}>
                  {copy.tagEditor.delete}
                </HeldButton>
              </div>
              <p className="note">{peerTagCount < 2 ? copy.tagEditor.manageFooterOnly : copy.tagEditor.manageFooter}</p>
            </>
          )}
          {failure && (
            <p className="error" role="alert">
              {failure}
            </p>
          )}
          <div className="actions">
            <button type="button" onClick={() => close()}>
              {copy.tagEditor.cancel}
            </button>
            <HeldButton type="button" off={name.trim() === '' || busy} onClick={() => void save()}>
              {copy.tagEditor.save}
            </HeldButton>
          </div>
        </div>
      </Modal>
      {/* Beside the editor, not in it, so its Escape and its closing are its own. */}
      {confirming && (
        <DeleteConfirmation
          name={tag.name}
          searchesLine={searchesLine}
          busy={busy}
          onDelete={() => void remove()}
          onCancel={() => {
            afterConfirmation.current = 'return';
            setConfirming(false);
          }}
        />
      )}
    </>
  );
}

/** "Delete “Berlin”?", as the app's confirmation asks it, with the saved searches that filter by the tag, Delete and Cancel. */
function DeleteConfirmation({
  name,
  searchesLine,
  busy,
  onDelete,
  onCancel,
}: {
  name: string;
  searchesLine?: string;
  busy: boolean;
  onDelete: () => void;
  onCancel: () => void;
}) {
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
      onCancel={onCancel}
      onClose={() => {}}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.tagEditor.deleteTitle(name)}
      </h2>
      <p id={messageId}>{[copy.tagEditor.deleteMessage, searchesLine].filter(Boolean).join(' ')}</p>
      <div className="actions">
        <button ref={cancel} type="button" onClick={onCancel}>
          {copy.tagEditor.deleteCancel}
        </button>
        <HeldButton type="button" className="destructive" off={busy} onClick={onDelete}>
          {copy.tagEditor.deleteConfirm}
        </HeldButton>
      </div>
    </Modal>
  );
}

/** Merge Tag: the tag chosen takes this one's notes, projects and documents, and this one goes. */
export function MergeTagDialog({
  editor: client,
  source,
  others,
  onClose,
}: {
  editor: EditorClient;
  source: UserTag;
  /** The tags it can be merged into, in the list's order. */
  others: UserTag[];
  /** Called once it has closed, with the tag this one was merged into, if it was, and so is gone. */
  onClose: (into?: UserTag) => void;
}) {
  const headingId = useId();
  const [target, setTarget] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [version, refused] = useVersionRead(source.version?.number);
  const searchesLine = useSearchesLine(source);
  const into = useRef<UserTag | undefined>(undefined);
  const body = useRef<HTMLDivElement>(null);

  function close() {
    body.current?.closest('dialog')?.close();
  }

  async function merge() {
    if (!target || busy) return;
    setBusy(true);
    setFailure(null);
    try {
      await mergeTag(client, source.id, target, version);
      into.current = others.find((tag) => tag.id === target);
      close();
    } catch (error) {
      setBusy(false);
      refused(error);
      setFailure(errorMessage(error));
    }
  }

  return (
    <Modal className="merge-tag" labelledBy={headingId} onCancel={close} onClose={() => onClose(into.current)}>
      <div ref={body}>
        <h2 id={headingId} tabIndex={-1}>
          {copy.mergeTag.title}
        </h2>
        <fieldset>
          <legend>{copy.mergeTag.into(source.name)}</legend>
          {others.map((tag) => (
            <label key={tag.id}>
              <input type="radio" name="merge-into" value={tag.id} checked={target === tag.id} onChange={() => setTarget(tag.id)} />{' '}
              {tag.name}
            </label>
          ))}
        </fieldset>
        <p className="note">{[insideQuotes(copy.mergeTag.explanation(source.name)), searchesLine].filter(Boolean).join(' ')}</p>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {copy.mergeTag.cancel}
          </button>
          <HeldButton type="button" off={!target || busy} onClick={() => void merge()}>
            {copy.mergeTag.confirm}
          </HeldButton>
        </div>
      </div>
    </Modal>
  );
}
