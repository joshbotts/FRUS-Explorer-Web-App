// A page kept to its reader, where people sign in (S39a's follow-up; SPEC, Local accounts). What the tab kept for it, as Citation
// Lookup's form, is drawn for whoever's it is alone, once the server has said who is reading, and for anyone else the page is
// loaded anew. Once someone else has signed in, in another tab, the screen stays as it was, with what was written on it, under a
// line that says so and the way to load it anew: whoever is there may be its reader, come back, or the one who has signed in. No
// other page is drawn on it, since each would show what this one holds of its reader's: a link opens a page the browser loads. And
// a page the server couldn't say the reader of is no one's once it has been left.
import { useQueryClient, type UseQueryResult } from '@tanstack/react-query';
import { useRouter } from '@tanstack/react-router';
import { useEffect, useLayoutEffect, useReducer, useRef, useState, useSyncExternalStore } from 'react';
import { chosenBy } from '../api/addresses';
import { isAnothersPage, isSignedOut, noteSignedOut } from '../api/auth';
import { sayNeverSentWith } from '../api/changes';
import { errorMessage, sayReaderChangedWith } from '../api/client';
import { hasAccounts, keptForSomeone, leftUnnamed, mayBeReadBy, noOneReads, noteLeft, onSomeoneElse, someoneElseReads, tabIsOf } from '../api/reader';
import type { AuthSession, Me } from '../api/types';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { announce } from './announce';
import { restoreFocus } from './focus';
import { HeldButton } from './HeldButton';
import { dialogOpen, loadAnew, unfinishedHere, watchTheReader, watchTheWindow } from './leaving';
import { useDocumentTitle } from './useDocumentTitle';

const words = copy.whosePage;

sayReaderChangedWith(words.refused);
sayNeverSentWith(words.neverSent);

/** Whether someone other than the page's reader is signed in now, as far as the server has said. */
export function useSomeoneElse(): boolean {
  return useSyncExternalStore(onSomeoneElse, someoneElseReads);
}

/**
 * Whose the page is to see, by what the server says of whoever is there, `session` and `me`: `theirs`; someone `else's`, by whom it
 * was read or whose things the tab `kept` for it; or not known, while it is `waiting` to be told, or where that is `unread`.
 */
function whosePage(kept: boolean, session: UseQueryResult<AuthSession>, me: UseQueryResult<Me, unknown>): 'theirs' | 'else’s' | 'waiting' | 'unread' {
  if (session.data?.auth === 'none' || me.data?.auth === 'none') return 'theirs';
  if (me.data !== undefined) return mayBeReadBy(me.data.userId) ? 'theirs' : 'else’s';
  if (!kept) return 'theirs';
  // No one is signed in, behind a proxy that lets the corpus be read by anyone. With accounts, the sign-in page follows.
  if (isSignedOut(me.error) && session.data?.auth !== 'local') return mayBeReadBy(null) ? 'theirs' : 'else’s';
  // It isn't known whether people sign in to the server at all, and nothing the tab kept says that they do.
  if (session.isError && mayBeReadBy(null)) return 'theirs';
  return me.isFetched && !session.isFetching ? 'unread' : 'waiting';
}

/**
 * Whether the page is held back from whoever is there: 'no', as wherever no one signs in and wherever the tab kept nothing for it;
 * 'waiting' until they are known, or while it is loaded anew for them; or 'unread' where that can't be read.
 */
export function useHeldBack(session: UseQueryResult<AuthSession>, me: UseQueryResult<Me, unknown>): 'no' | 'waiting' | 'unread' {
  const [kept] = useState(keptForSomeone);
  const whose = whosePage(kept, session, me);
  // Its own reader's too, where it had been left before they were named: what the tab kept for them is theirs still.
  const keeping = me.data !== undefined && tabIsOf(me.data.userId);
  useEffect(() => {
    if (whose === 'else’s') loadAnew({ keeping });
  }, [whose, keeping]);
  return whose === 'theirs' ? 'no' : whose === 'else’s' ? 'waiting' : whose;
}

/**
 * Has a page with no one known to be reading it, `unnamed`, be no one's once it has been left, since whoever comes back to it may not
 * be who left it: the server has yet to say, or couldn't, or no one is signed in, behind a proxy that lets the corpus be read by
 * anyone. It asks again as it is come back to, going by nothing that was asked before, since what it reads from then on is for whoever
 * is there now; and it is loaded anew for whoever is named.
 */
export function useNoOnesOnceLeft(unnamed: boolean): void {
  const client = useQueryClient();
  useEffect(() => {
    if (!unnamed) return;
    return watchTheWindow(noteLeft, () => {
      // Whatever waits for the answer has the next one's in its place.
      if (leftUnnamed()) void client.cancelQueries({ queryKey: meQuery.queryKey }, { silent: true });
      void client.refetchQueries({ queryKey: meQuery.queryKey });
    });
  }, [unnamed, client]);
}

/** Has the page kept to its reader for as long as it is open. */
export function useKeptToItsReader(): void {
  const client = useQueryClient();
  const router = useRouter();
  useEffect(() => watchTheReader(client), [client]);
  // What the screen had read stays on it, where a list read again in the background would give way to the refusal, and the words
  // in a field with it; and so it does once its reader has signed out, while there is something on it that they haven't finished.
  // What follows a job gives way: its screen says the job can be followed no more.
  useEffect(
    () =>
      client.getQueryCache().subscribe((event) => {
        if (event.type !== 'updated' || event.action.type !== 'error') return;
        if (!isAnothersPage(event.action.error) && !(isSignedOut(event.action.error) && unfinishedHere())) return;
        if (event.query.state.data !== undefined && !event.query.meta?.followsJob) event.query.setState({ status: 'success', error: null });
      }),
    [client],
  );
  // Another address is another page's, the same screen's under other words too, since it would show what this one holds of its
  // reader's. The same screen's written anew in its place leaves the screen as it was, with what is written on it; and a way back that
  // the page holds, as a half-written note does, is told of too, though the page is where it was. So it is once no one is signed in, but
  // for the same screen while there is something on it that its reader hasn't finished: with accounts, the sign-in page takes its place,
  // and behind a proxy, which may have one of its own, it is loaded anew, with what the tab keeps for whom it says.
  const [, drawAgain] = useReducer((times: number) => times + 1, 0);
  useEffect(() => {
    let at = router.history.location;
    return router.history.subscribe(({ location, action }) => {
      const before = at;
      at = location;
      const chosen = chosenBy(action, before.pathname, location);
      const stays = location.state.__TSR_key === before.state.__TSR_key || (action.type === 'REPLACE' && !chosen);
      const another = someoneElseReads();
      if (stays || !(another || (noOneReads() && (location.pathname !== before.pathname || !unfinishedHere())))) return;
      if (!another && hasAccounts()) {
        noteSignedOut(client);
        // Before the screen gone to is drawn: the queries tell of what they hold in a task of its own.
        drawAgain();
        return;
      }
      // The router writes the address it goes to a moment after it has said so.
      router.history.flush();
      loadAnew(another ? { chosen: chosen ? location.state.__TSR_key : undefined } : { keeping: true });
    });
  }, [router, client]);
}

/**
 * Has no field on the page take what is typed in it, from when this is called until what it gives is: the one there now would be
 * writing in its reader's place. What is written there can still be read, and copied.
 */
function heldFields(): () => void {
  const held = new Set<HTMLInputElement | HTMLTextAreaElement>();
  const hold = (field: EventTarget | null) => {
    if (!(field instanceof HTMLInputElement || field instanceof HTMLTextAreaElement) || field.readOnly) return;
    field.readOnly = true;
    held.add(field);
  };
  const comes = ({ target }: FocusEvent) => hold(target);
  hold(document.activeElement);
  document.addEventListener('focusin', comes);
  return () => {
    document.removeEventListener('focusin', comes);
    for (const field of held) field.readOnly = false;
  };
}

/** Over the screen of a page that `name` opened, once someone else has signed in. */
export function SomeoneElse({ name }: { name: string }) {
  // The page, and the line on it, are not read while a dialog is open; nor is it heard as the line comes while the window is
  // another's, so it is said as the page is come back to.
  useEffect(() => {
    const say = () => announce(`${words.changed(name)} ${words.changedBody}`);
    if (dialogOpen()) say();
    if (document.hasFocus()) return;
    const unwatch = watchTheWindow(
      () => {},
      () => {
        unwatch();
        say();
      },
    );
    return unwatch;
  }, [name]);
  useEffect(heldFields, []);
  // It goes by itself once the page's reader is the one signed in again, and a keyboard that was on its button goes on from the
  // screen's heading (PLAN's S36c).
  const button = useRef<HTMLButtonElement>(null);
  useLayoutEffect(() => {
    const own = button.current;
    return () => {
      if (document.activeElement === own) setTimeout(() => restoreFocus(() => document.querySelector<HTMLElement>('main h1'), { preventScroll: true }));
    };
  }, []);
  return (
    <div className="reader-changed" role="alert">
      <p>
        <strong>{words.changed(name)}</strong> {words.changedBody}
      </p>
      <p>
        <button type="button" ref={button} onClick={() => loadAnew()}>
          {words.reload}
        </button>
      </p>
    </div>
  );
}

/**
 * In the place of any page held back, where who is reading, `me`, could not be read. It stays while that is asked again, which says
 * so when it can't be read then either; and the page can be opened without what the tab kept, whoever's it is.
 */
export function ReaderUnread({ me }: { me: UseQueryResult<Me, unknown> }) {
  useDocumentTitle(words.unreadTitle);
  // Null where the page comes as they are being asked for again, until that fails too.
  const [failure, setFailure] = useState(me.error);
  if (me.error !== null && me.error !== failure) setFailure(me.error);
  // The first is read out as its line comes, and each after it, whose line may say the same, by the announcer.
  const failures = me.errorUpdateCount;
  const said = useRef<number | null>(null);
  useEffect(() => {
    if (failure === null) return;
    if (said.current !== null && failures !== said.current) announce(errorMessage(failure));
    said.current = failures;
  }, [failures, failure]);
  return (
    <section className="screen">
      <h1 tabIndex={-1}>{words.unreadTitle}</h1>
      {failure !== null && (
        <p className="error" role="alert">
          {errorMessage(failure)}
        </p>
      )}
      <p>{words.unreadBody}</p>
      <p>
        <HeldButton type="button" off={me.isFetching} onClick={() => void me.refetch()}>
          {copy.spaces.tryAgain}
        </HeldButton>{' '}
        <button type="button" onClick={() => loadAnew()}>
          {words.openWithout}
        </button>
      </p>
    </section>
  );
}
