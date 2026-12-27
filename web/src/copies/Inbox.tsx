// The reader's inbox (PLAN's S39b), in the header of every page, whichever space it stands in: how many copies wait in it, and
// the dialog that lists them, each with who sent it, what it is and what comes with it, to be kept, as a record of the reader's
// own in their own space, or dismissed, which is asked first. A kept one says what became of all that it holds, as a copy made
// does, with the way to it. Someone in no team has no inbox, unless a copy that somebody sent from a space of their own
// still waits for them. What waits is copies so far, and each says by itself what it is, so that something else may wait beside them.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useRouter } from '@tanstack/react-router';
import { type MouseEvent, useId, useRef, useState } from 'react';
import { flushSync } from 'react-dom';
import { pageSpace } from '../api/base';
import { ApiError, errorMessage } from '../api/client';
import { type CopyOutcome, dismissFromInbox, inboxQuery, type InboxItem, keepCopy } from '../api/copies';
import { spacesQuery } from '../api/spaces';
import { copy } from '../copy';
import { announce, useChangeSaid } from '../shell/announce';
import { restoreFocus, useKeptFocus } from '../shell/focus';
import { requestHeadingFocus } from '../shell/headingFocus';
import { HeldButton } from '../shell/HeldButton';
import { Modal } from '../shell/Modal';
import { addressIn } from '../shell/space';
import { useAskedAgainFor } from '../shell/standing';
import { heldLine, keptAs, outcomeLines, pageOf, senderOf, sentLine } from './copyRules';

const words = copy.copies;

export function Inbox({ inTeams }: { /** Whether the reader is in a team, so that something may come. */ inTeams: boolean }) {
  // With the list of their teams, as the shell last read it (standing.ts), and never asked for here.
  const { data: waiting } = useQuery({ ...spacesQuery, select: ({ inbox }) => inbox, enabled: false });
  const router = useRouter();
  const [open, setOpen] = useState(false);
  useChangeSaid(waiting, (now, before) => (now > before ? words.arrived(now - before) : undefined));
  const some = waiting !== undefined && waiting > 0;
  if (!inTeams && !some && !open) return null;

  /** The dialog has closed, for the reader to go to `page` of their own space, where they are, or to stay. */
  function closed(page: string | null) {
    setOpen(false);
    if (page === null) {
      // The button has the focus again, unless it goes with the last of what waited.
      restoreFocus(() => document.querySelector<HTMLElement>('main h1'), { preventScroll: true });
      return;
    }
    // A new screen takes the focus at its heading only from the page itself; and where this one shows the copy no new one comes.
    if (document.activeElement instanceof HTMLElement) document.activeElement.blur();
    const here = router.state.location.pathname === `/${page.split('?')[0]}`;
    void router.navigate({ href: addressIn(null, page) });
    if (here) requestHeadingFocus();
  }

  return (
    <div className="inbox-way">
      <button type="button" onClick={() => setOpen(true)}>
        {words.inbox}
        {some && (
          <>
            {' '}
            <span className="count" aria-hidden="true">
              {waiting.toLocaleString('en-US')}
            </span>
            <span className="visually-hidden">{words.waiting(waiting)}</span>
          </>
        )}
      </button>
      {open && <InboxDialog onClose={closed} />}
    </div>
  );
}

/** Where in the list a control is, for once its row has gone: the row's place. */
const placeOf = (element: HTMLElement) => {
  const row = element.closest('li');
  return row?.parentElement ? [...row.parentElement.children].indexOf(row) : 0;
};

function InboxDialog({ onClose }: { /** Told, as the dialog closes, which page of the reader's own space they go to, where they stand in it. */ onClose: (page: string | null) => void }) {
  const client = useQueryClient();
  const id = useId();
  const heading = useRef<HTMLHeadingElement>(null);
  const keptHeading = useRef<HTMLHeadingElement>(null);
  const list = useRef<HTMLDivElement>(null);
  /** The page they go to once it has closed. */
  const next = useRef<string | null>(null);
  const inbox = useQuery(inboxQuery);
  useAskedAgainFor(inboxQuery.queryKey);
  const items = inbox.data?.items;
  const [keeping, setKeeping] = useState(false);
  /** The last one kept, and what became of it. */
  const [kept, setKept] = useState<CopyOutcome | null>(null);
  /** The one whose Dismiss asks. */
  const [asking, setAsking] = useState<InboxItem | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  // An item that goes, dismissed here or answered in another window, gives the focus to the one that takes its place.
  useKeptFocus(list, placeOf, (place) => {
    const rows = [...(list.current?.querySelectorAll('li') ?? [])];
    return (rows[place] ?? rows.at(-1))?.querySelector<HTMLElement>('button') ?? heading.current;
  });

  function close() {
    if (!keeping) heading.current?.closest('dialog')?.close();
  }

  function refused(error: unknown) {
    setFailure(error instanceof ApiError && error.code === 'INBOX_ITEM_NOT_FOUND' ? words.gone : errorMessage(error));
  }

  async function keep(item: InboxItem) {
    if (keeping) return;
    setKeeping(true);
    setFailure(null);
    setKept(null);
    try {
      const outcome = await keepCopy(client, item.id);
      flushSync(() => {
        setKeeping(false);
        setKept(outcome);
      });
      keptHeading.current?.focus();
    } catch (error) {
      setKeeping(false);
      refused(error);
    }
  }

  /** Dismisses it, and says whether that was done. */
  async function dismiss(item: InboxItem): Promise<boolean> {
    setFailure(null);
    setKept(null);
    try {
      await dismissFromInbox(client, item.id);
      return true;
    } catch (error) {
      refused(error);
      return false;
    }
  }

  /**
   * A press on the way to what was kept. On a team's page it is the browser's own, which loads the reader's own space; in that
   * space the dialog closes and the router goes there, unless the reader asks for another tab.
   */
  function show(event: MouseEvent, outcome: CopyOutcome) {
    if (pageSpace !== null || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    next.current = pageOf(outcome);
    close();
  }

  const unread = inbox.error ? errorMessage(inbox.error) : null;

  return (
    <Modal className="inbox" labelledBy={`${id}-title`} busy={keeping} onCancel={close} onClose={() => onClose(next.current)}>
      <h2 id={`${id}-title`} ref={heading} tabIndex={-1}>
        {words.inbox}
      </h2>
      {kept && (
        <section className="kept-copy" aria-labelledby={`${id}-kept`}>
          <h3 id={`${id}-kept`} ref={keptHeading} tabIndex={-1}>
            {words.kept(keptAs(kept))}
          </h3>
          {outcomeLines(kept, words.own).map((line) => (
            <p key={line}>{line}</p>
          ))}
          <p>
            <a href={addressIn(null, pageOf(kept))} onClick={(event) => show(event, kept)}>
              {words.showKept}
            </a>
          </p>
        </section>
      )}
      {(failure ?? unread) && (
        <p className="error" role="alert">
          {failure ?? unread}
        </p>
      )}
      {/* In the page from the first, so that what it comes to say is heard. */}
      <p role="status">{keeping ? words.keeping : inbox.isPending ? words.loading : items?.length === 0 ? words.empty : ''}</p>
      <div ref={list}>
        {items && items.length > 0 && (
          <>
            <p>{words.lead}</p>
            <ul className="inbox-items">
              {items.map((item) => (
                <Waiting key={item.id} item={item} held={keeping} onKeep={() => void keep(item)} onDismiss={() => setAsking(item)} />
              ))}
            </ul>
          </>
        )}
      </div>
      <div className="actions">
        <HeldButton type="button" off={keeping} onClick={close}>
          {words.done}
        </HeldButton>
      </div>
      {asking && <DismissDialog item={asking} onDismiss={() => dismiss(asking)} onClose={() => setAsking(null)} />}
    </Modal>
  );
}

/** One of what waits. */
function Waiting({ item, held, onKeep, onDismiss }: { item: InboxItem; held: boolean; onKeep: () => void; onDismiss: () => void }) {
  const id = useId();
  const { copy: sent, volumeTitle, team, sentAt } = item;
  const lines = [
    volumeTitle,
    sent && heldLine(sent),
    sent && sent.tags.length > 0 && words.tags(sent.tags.join(', ')),
    [team && words.fromTeam(team), sentAt && copy.admin.time(sentAt)].filter(Boolean).join(' · '),
  ].flatMap((line) => (line ? [line] : []));
  return (
    <li>
      <h3 id={id}>{sentLine(item)}</h3>
      {sent?.opening && <p className="opening">{sent.opening}</p>}
      {lines.map((line) => (
        <p key={line} className="meta">
          {line}
        </p>
      ))}
      <div className="row-actions">
        {sent && (
          <HeldButton type="button" aria-describedby={id} off={held} onClick={onKeep}>
            {words.keep}
          </HeldButton>
        )}
        <HeldButton type="button" aria-describedby={id} off={held} onClick={onDismiss}>
          {words.dismiss}
        </HeldButton>
      </div>
    </li>
  );
}

/** The question before one is dismissed, since nothing keeps it. */
function DismissDialog({ item, onDismiss, onClose }: { item: InboxItem; /** Gives whether it was dismissed. */ onDismiss: () => Promise<boolean>; onClose: () => void }) {
  const id = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  const [busy, setBusy] = useState(false);
  /** Closed so, it gives the focus back to the item's button, from which it goes on once the item has gone. */
  const close = () => cancel.current?.closest('dialog')?.close();

  async function confirm() {
    if (busy) return;
    setBusy(true);
    const dismissed = await onDismiss();
    close();
    // By the inbox, now that this one, whose words went with it, is closed.
    if (dismissed) announce(words.dismissed);
  }

  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={`${id}-title`}
      describedBy={`${id}-message`}
      initial={cancel}
      busy={busy}
      onCancel={() => !busy && close()}
      onClose={onClose}
    >
      <h2 id={`${id}-title`} tabIndex={-1}>
        {words.dismissTitle}
      </h2>
      <p id={`${id}-message`}>{item.from ? words.dismissMessage(senderOf(item)) : words.dismissForGood}</p>
      <div className="actions">
        <button ref={cancel} type="button" aria-disabled={busy || undefined} onClick={() => !busy && close()}>
          {words.cancel}
        </button>
        <HeldButton type="button" className="destructive" off={busy} onClick={() => void confirm()}>
          {busy ? words.dismissing : words.dismissConfirm}
        </HeldButton>
      </div>
    </Modal>
  );
}
