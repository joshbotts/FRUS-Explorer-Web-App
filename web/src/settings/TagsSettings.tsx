// Settings ▸ Tags (SPEC, Settings and administration), as the app's Tags pane lays it out
// (`SettingsTagsPane`): a row for each tag, which opens the tag's editor, and New Tag… at the end of
// the list, which makes a tag named New Tag and opens it in the editor to be named. The editor
// renames, merges and deletes, each by the server's rules, which are the app's. From S17f the rows are
// in the reader's own order over the alphabetical one, which each row's Move to Top, Move Up and Move
// Down set, as the app's rows' commands do. A viewer of a team (S39c), whose order is their own, reads the names and edits none.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { type MouseEvent, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import type { UserTag } from '../api/types';
import { updatePreferences } from '../api/research';
import type { EditorClient } from '../api/roles';
import { createTag, meQuery, tagsQuery } from '../api/userData';
import { CopyMenu } from '../copies/CopyMenu';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { restoreFocus } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { HeldButton } from '../shell/HeldButton';
import { useEditorClient } from '../shell/role';
import { whose } from '../shell/space';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { applyOrder, type MoveStep, moving } from '../research/listOrder';
import { SettingsPanes } from './SettingsPanes';
import { useListOrder, useOrderToSave } from './syncedPreferences';
import { MergeTagDialog, TagEditor } from './TagEditor';

export function TagsSettingsScreen() {
  const client = useQueryClient();
  const editor = useEditorClient();
  const me = useQuery(meQuery);
  const keepsUserData = me.data?.userData === true;
  const tags = useQuery({ ...tagsQuery, enabled: keepsUserData });
  const heading = useRef<HTMLHeadingElement>(null);
  /** The tag open in the editor, and whether it was just made, which hides Merge and Delete. */
  const [editing, setEditing] = useState<{ tag: UserTag; isNew: boolean } | null>(null);
  const [merging, setMerging] = useState<UserTag | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  // New Tag… makes one tag a press, however often it is pressed while the first is made.
  const [creating, setCreating] = useState(false);
  const opener = useRef<HTMLElement | null>(null);
  useDocumentTitle(copy.settings.tags);
  useHeadingReady(!me.isPending);

  const { tagOrder } = useListOrder();
  const orderToSave = useOrderToSave();
  const items = applyOrder(tags.data?.items ?? [], tagOrder, (tag) => tag.id);

  function move(tag: UserTag, step: MoveStep, button: HTMLButtonElement) {
    const next = moving(tag.id, step, items.map((item) => item.id));
    if (!next) return;
    const list = button.closest('ul');
    setFailure(null);
    void updatePreferences(client, { tagOrder: orderToSave(next, tagOrder) })
      .then(() => {
        // The focus stays with the tag's row, on the command it can still take.
        restoreFocus(() => {
          const row = list?.querySelector<HTMLElement>(`li[data-id="${tag.id}"]`);
          return row?.querySelector<HTMLElement>(`button[data-step="${step}"]`) ?? row?.querySelector<HTMLElement>('button');
        });
        announce(copy.said.movedTo(next.indexOf(tag.id) + 1, next.length));
      })
      .catch((error: unknown) => setFailure(errorMessage(error)));
  }

  async function newTag(editor: EditorClient, event: MouseEvent<HTMLButtonElement>) {
    if (creating) return;
    setCreating(true);
    setFailure(null);
    opener.current = event.currentTarget;
    try {
      const tag = await createTag(editor, copy.settings.newTagDefault);
      setEditing({ tag, isNew: true });
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setCreating(false);
    }
  }

  /** A dialog closed: focus goes back to what opened it, or to the heading when that is gone. */
  function returnFocus(gone: boolean) {
    const target = opener.current;
    if (!gone && target?.isConnected) target.focus();
    else heading.current?.focus();
  }

  let body;
  if (me.isError) {
    body = (
      <p className="error" role="alert">
        {errorMessage(me.error)}
      </p>
    );
  } else if (me.data && !keepsUserData) {
    body = <p>{copy.settings.userDataOff}</p>;
  } else if (tags.isError) {
    body = (
      <p className="error" role="alert">
        {errorMessage(tags.error)}
      </p>
    );
  } else if (!tags.data) {
    body = <p role="status">{copy.settings.loading}</p>;
  } else {
    body = (
      <>
        {items.length === 0 ? (
          <p>{editor ? copy.settings.tagsEmpty : copy.spaces.viewer.noTagsYet}</p>
        ) : (
          <ul className="settings-list" aria-label={copy.settings.tags}>
            {items.map((tag) => (
              <li key={tag.id} data-id={tag.id}>
                {editor ? (
                  <button
                    type="button"
                    className="settings-row"
                    aria-haspopup="dialog"
                    onClick={(event) => {
                      opener.current = event.currentTarget;
                      setEditing({ tag, isNew: false });
                    }}
                  >
                    {tag.name}
                    <span aria-hidden="true">›</span>
                  </button>
                ) : (
                  <span className="settings-row">{tag.name}</span>
                )}
                <div className="move-commands">
                  {items.length > 1 &&
                    (['toTop', 'up', 'down'] as const)
                      .filter((step) => moving(tag.id, step, items.map((item) => item.id)) !== undefined)
                      .map((step) => {
                        const command = step === 'toTop' ? copy.listOrder.moveToTop : step === 'up' ? copy.listOrder.moveUp : copy.listOrder.moveDown;
                        return (
                          <button
                            key={step}
                            type="button"
                            data-step={step}
                            aria-label={copy.listOrder.moveLabel(command, tag.name)}
                            onClick={(event) => move(tag, step, event.currentTarget)}
                          >
                            {command}
                          </button>
                        );
                      })}
                  <CopyMenu of={{ kind: 'tag', id: tag.id, name: tag.name }} />
                </div>
              </li>
            ))}
          </ul>
        )}
        {editor && (
          <HeldButton type="button" className="settings-new" aria-haspopup="dialog" off={creating} onClick={(event) => void newTag(editor, event)}>
            {copy.settings.newTag}
          </HeldButton>
        )}
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        {editor && <p className="note">{copy.settings.tagsFooter}</p>}
        {items.length > 1 && (
          <p className="note">
            {editor ? whose(copy.settings.tagsOrderFooter, copy.spaces.teams.tagsOrderFooter) : copy.spaces.viewer.tagsOrderFooter}
          </p>
        )}
      </>
    );
  }

  return (
    <div className="settings">
      <SettingsPanes />
      <section className="settings-pane">
        <h1 ref={heading} tabIndex={-1} data-loading={me.isPending ? 'true' : undefined}>
          {copy.settings.tags}
        </h1>
        {body}
      </section>
      {editing && editor && (
        <TagEditor
          key={editing.tag.id}
          editor={editor}
          tag={editing.tag}
          peerTagCount={items.length}
          isNew={editing.isNew}
          onMerge={() => {
            setMerging(editing.tag);
            setEditing(null);
          }}
          onClose={(gone) => {
            setEditing(null);
            returnFocus(gone);
            if (gone) announce(copy.said.deleted(editing.tag.name));
          }}
        />
      )}
      {merging && editor && (
        <MergeTagDialog
          editor={editor}
          source={merging}
          others={items.filter((tag) => tag.id !== merging.id)}
          onClose={(into) => {
            setMerging(null);
            returnFocus(into !== undefined);
            if (into) announce(copy.said.merged(merging.name, into.name));
          }}
        />
      )}
    </div>
  );
}
