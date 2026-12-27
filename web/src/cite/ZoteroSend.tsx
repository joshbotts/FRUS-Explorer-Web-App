// Send to Zotero Library (PLAN's S22e, S35b): the row the Mac's Share popover and the app's export sheet give it,
// its button and caption, which sends through the server with the user's own Zotero key, and what came of
// it, said under the row where the app shows its alerts: Sent to Zotero, the app's sentence of what was
// added and View in Zotero, or Couldn't Send to Zotero and why, in the server's words, which are the app's.
// Cite offers it while the user has a Zotero key stored, as the app's menu does while an account is
// connected; the export sheet always, saving the RIS file without one, as the app's sheet does.
//
// A send runs as a job on the server's queue (S35b), which the row follows: while it waits behind another
// job, and while it runs, the line under the row is what the send last said, each step and each wait on
// Zotero in the kit's words. A send that stops part-way is kept on the server, and while it is, the row is
// Finish Sending to Zotero Library, with the app's caption of what stopped, and a press finishes it, sending
// only the rest (FRUS-Explorer#2056). As the app's sheet, no RIS file is offered after a stop: importing it
// would put the documents already sent in Zotero twice.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useId, useState } from 'react';
import { errorMessage } from '../api/client';
import {
  startZoteroSend,
  unfinished,
  zoteroDocumentPath,
  zoteroJobQuery,
  zoteroSendQuery,
  type ZoteroJob,
  type ZoteroSendState,
  type ZoteroSent,
  type ZoteroStopped,
} from '../api/nara';
import type { AnyonesPath } from '../api/roles';
import { secretsQuery, type SecretList } from '../api/secrets';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { whose } from '../shell/space';
import { documentResult, documentStopSentence } from './zoteroRules';

const words = copy.zotero;

/** Whether the user's keys, as the server lists them, hold a Zotero key: Cite's question, and the export sheet's. */
export function holdsZoteroKey(keys: SecretList): boolean {
  return keys.secrets.some((secret) => secret.name === 'zotero' && secret.set);
}

/** Whether the user has a Zotero key stored, on a server that keeps user data; undefined until it is known. */
export function useZoteroKey(): boolean | undefined {
  const me = useQuery(meQuery);
  const keeps = me.data?.userData === true;
  const secrets = useQuery({ ...secretsQuery, enabled: keeps });
  if (me.data && !keeps) return false;
  if (!secrets.data) return secrets.isError ? false : undefined;
  return holdsZoteroKey(secrets.data);
}

/** A subject's send, as `useZoteroSend` follows it. */
export interface ZoteroSendFollowed {
  /** The send that stopped part-way, which a press finishes, while the user has a Zotero key. */
  stopped: ZoteroStopped | undefined;
  /** The job the send waits or runs as, while it does. */
  job: ZoteroJob | undefined;
  /** The ended send's answer: what it added, or why not. */
  ended: ZoteroSendState | undefined;
  /** Why the job could not be followed: the server did not answer its route. */
  lost: unknown;
  /** Follows the job a send's answer names. */
  follow: (answer: ZoteroSendState) => void;
}

/**
 * The send of the subject at `path`, followed: the one this page starts, or one that waits or runs from before
 * the page opened, until it ends; and the stopped send the user's key has, read while they have one. `records`
 * for a collection's, whose end writes its history rows.
 */
export function useZoteroSend(path: string, keyed: boolean, records = false): ZoteroSendFollowed {
  const client = useQueryClient();
  const standing = useQuery({ ...zoteroSendQuery(path), enabled: keyed });
  const [followed, setFollowed] = useState<string | null>(null);
  // The stopped send the followed job set out to finish, as the row said it when the send was asked for: the server
  // gives none while a send of the subject waits or runs, and the row keeps its name and caption until the job ends, as
  // the app's sheet keeps the stopped send it finishes. None for a send the row found under way.
  const [finishing, setFinishing] = useState<ZoteroStopped | undefined>(undefined);
  const job = useQuery({ ...zoteroJobQuery(client, path, followed ?? '', records), enabled: followed !== null });
  const answer = followed !== null && job.data?.job?.id === followed ? job.data : undefined;
  const ended = answer?.job && !unfinished(answer.job.state) ? answer : undefined;
  const lost = followed !== null && !ended && job.isError ? job.error : null;
  // A send of the subject that waits or runs when the row opens, from before or from another tab, is followed as one
  // the row started.
  const running = standing.data?.job;
  if (running && running.id !== followed && (followed === null || ended || lost)) {
    setFollowed(running.id);
    setFinishing(undefined);
  }
  const underWay = followed !== null && !ended && !lost;
  const stopped = keyed ? (ended ? ended.stopped : underWay ? finishing : standing.data?.stopped) : undefined;
  return {
    stopped,
    job: ended || lost ? undefined : answer?.job,
    ended,
    lost,
    follow(started: ZoteroSendState) {
      if (!started.job) return;
      client.setQueryData(zoteroJobQuery(client, path, started.job.id, records).queryKey, started);
      setFinishing(stopped);
      setFollowed(started.job.id);
    },
  };
}

/**
 * The row: Send to Zotero Library, or Finish Sending to Zotero Library while `send` has a stopped send, and its
 * caption, then the send's line while it waits or runs, and its result or error. `start` sends, giving the job's
 * answer, or does what the row does without a key and gives null; `message` says what a send added, and
 * `stopSentence`, a document's, what stopped, after a stop's error. `disabled` holds it, as the app's sheet holds it
 * while it exports and for a collection with nothing to send; `working` is the line while it starts, the sheet's own
 * when it saves a file; `recovery`, offered once after a send that failed before Zotero took any of it, is the app's
 * way on (#358), which saves the file instead.
 */
export function ZoteroSendRow({
  send,
  caption,
  start,
  message,
  stopSentence,
  disabled = false,
  working = words.sending,
  recovery,
}: {
  send: ZoteroSendFollowed;
  caption: string;
  start: () => Promise<ZoteroSendState | null>;
  message: (sent: ZoteroSent) => string;
  stopSentence?: (stopped: ZoteroStopped) => string;
  disabled?: boolean;
  working?: string;
  recovery?: () => Promise<void>;
}) {
  const id = useId();
  // The request that starts a send, or saves the file instead, or the recovery's, while it is out.
  const [starting, setStarting] = useState(false);
  // The row's own error, a send refused before it ran or a recovery that failed, and whether the file is offered.
  const [failure, setFailure] = useState<{ message: string; recoverable: boolean } | null>(null);
  // The ended send a press since has replaced, whose result and error the row no longer says; and one whose error alone
  // it no longer says, since Export cleared it.
  const [replaced, setReplaced] = useState<ZoteroSendState | null>(null);
  const [dismissed, setDismissed] = useState<ZoteroSendState | null>(null);
  const settled = send.ended && send.ended !== replaced ? send.ended : undefined;
  const failed = settled && settled !== dismissed && settled.job?.state !== 'succeeded' ? settled : undefined;
  // Held, as the export sheet holds it while Export runs: a failed send's error and its way on go, as the app's Export
  // clears them as it starts (`runExport()`), so that the file is never saved beside Export's (S22e's follow-up).
  const [held, setHeld] = useState(disabled);
  if (held !== disabled) {
    setHeld(disabled);
    if (disabled) {
      setFailure(null);
      setDismissed(send.ended ?? null);
    }
  }
  const busy = starting || send.job !== undefined;
  const sentLine = settled?.sent ? message(settled.sent) : settled?.job?.state === 'succeeded' ? settled.job.progress : undefined;
  const alert =
    failure?.message ??
    (failed
      ? [failed.failure?.detail ?? failed.job?.error, failed.stopped && stopSentence ? stopSentence(failed.stopped) : null]
          .filter(Boolean)
          .join(' ')
      : send.lost && !starting
        ? errorMessage(send.lost)
        : null);
  // The file after a send that failed before Zotero took any of it, as the app's sheet offers it; never after a stop.
  const recoverable = !!recovery && (failure ? failure.recoverable : failed?.job?.state === 'failed' && !failed.stopped);

  async function run() {
    if (busy || disabled) return;
    setStarting(true);
    setFailure(null);
    setReplaced(send.ended ?? null);
    try {
      const answer = await start();
      if (answer) send.follow(answer);
    } catch (error) {
      // The file after a send refused before it began, as after one that failed before Zotero took any of it; never
      // beside a stopped send, whose documents already in Zotero the file would put there twice.
      setFailure({ message: errorMessage(error), recoverable: !send.stopped });
    } finally {
      setStarting(false);
    }
  }

  async function recover() {
    if (!recovery || busy || disabled) return;
    setFailure(null);
    setReplaced(send.ended ?? null);
    setStarting(true);
    try {
      await recovery();
    } catch (error) {
      setFailure({ message: errorMessage(error), recoverable: false });
    } finally {
      setStarting(false);
    }
  }

  return (
    <div className="zotero-send">
      {/* aria-disabled, not disabled, so a press by keyboard keeps its focus while the send is out. */}
      <button type="button" aria-describedby={`${id}-caption`} aria-disabled={busy || disabled} onClick={() => void run()}>
        {send.stopped ? words.finish : words.send}
      </button>
      <p id={`${id}-caption`} className="note">
        {caption}
      </p>
      <div role="status" className="zotero-result">
        {starting ? (
          <p>{working}</p>
        ) : send.job ? (
          <p>{send.job.state === 'queued' ? words.waiting : (send.job.progress ?? working)}</p>
        ) : sentLine !== undefined && settled ? (
          <p>
            <strong>{words.sentTitle}.</strong> {sentLine}{' '}
            {settled.sent?.webURL && (
              <a href={settled.sent.webURL} target="_blank" rel="noopener noreferrer">
                {words.viewInZotero}
              </a>
            )}
          </p>
        ) : null}
      </div>
      {alert && (
        <p className="error" role="alert">
          <strong>{words.errorTitle}.</strong> {alert}
        </p>
      )}
      {recoverable && (
        <button type="button" onClick={() => void recover()}>
          {words.recover}
        </button>
      )}
    </div>
  );
}

/** Cite's row, the Mac popover's: shown while the user has a Zotero key stored; the document alone. */
export function CiteZoteroSend({ volumeId, documentId }: { volumeId: string; documentId: string }) {
  const hasKey = useZoteroKey();
  if (!hasKey) return null;
  return <CiteZoteroRow key={`${volumeId}/${documentId}`} path={zoteroDocumentPath(volumeId, documentId)} />;
}

/** The document's row once the user has a key: its send followed, its line while a stopped send waits to finish. */
function CiteZoteroRow({ path }: { path: AnyonesPath }) {
  const client = useQueryClient();
  const send = useZoteroSend(path, true);
  return (
    <ZoteroSendRow
      send={send}
      caption={send.stopped ? documentStopSentence(send.stopped) : whose(words.documentCaption, copy.spaces.teams.zoteroDocument)}
      start={() => startZoteroSend(client, path)}
      message={documentResult}
      stopSentence={documentStopSentence}
    />
  );
}
