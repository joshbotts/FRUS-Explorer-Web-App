// The question before all that someone holds goes: a user's research (PLAN's S20d), a team and what it holds (S38b), or what a
// team holds alone (S39c). It names what would go, in the export sheet's words, counted as the dialog opens; then its button and
// Cancel, which wait for the request sent. Only what it named is taken: when that changed meanwhile the server takes nothing,
// and the dialog counts again, says so, and asks once more, the focus where it was.
import { useQuery } from '@tanstack/react-query';
import { useId, useRef, useState } from 'react';
import type { ResearchHoldings } from '../api/admin';
import { ApiError, errorMessage } from '../api/client';
import { copy } from '../copy';
import { useAnswerSaid } from './announce';
import { restoreFocus } from './focus';
import { closeAtOnce, Modal } from './Modal';

/** The non-empty holdings, in the export sheet's words. The records' versions (S38d) go with them unnamed, each a record's and not one of its own. */
function holdingLines(holdings: ResearchHoldings): string[] {
  const words = copy.admin.users;
  const names: Record<string, string> = {
    ...copy.dataSettings.types,
    StoredKey: words.storedKeys,
    SemanticFeedbackEntry: words.semanticFeedback,
    StoppedZoteroSend: words.stoppedZoteroSends,
    TeamSearchRun: words.teamSearchRuns,
    InboxItem: words.inboxItems,
  };
  return holdings.holdings.filter((holding) => holding.count > 0 && holding.type !== 'RecordVersion').map((holding) => words.holding(holding.count, names[holding.type] ?? holding.type));
}

/** What the dialog says: of whom, each by its own words. */
export interface ClearingWords {
  title: string;
  loading: string;
  /** Before the lines of what they hold. */
  holds: string;
  /** In their place where they hold nothing. */
  nothing: string;
  /** What goes and what stays. */
  message: string;
  /** Over what they hold now, when it had changed. */
  changed: string;
  confirm: string;
}

export function ClearingDialog({
  counting,
  read,
  clear,
  emptyToo = false,
  words,
  onDone,
  onCancel,
}: {
  /** The key the counts are read under, and how they are read. */
  counting: readonly unknown[];
  read: (signal: AbortSignal) => Promise<ResearchHoldings>;
  /** Takes what was counted, and gives what went. */
  clear: (counted: ResearchHoldings) => Promise<ResearchHoldings | null>;
  /** Whether something goes where nothing is held, as a team does. */
  emptyToo?: boolean;
  words: ClearingWords;
  /** It is gone, with how many records. */
  onDone: (records: number) => void;
  onCancel: () => void;
}) {
  const counted = useQuery({
    queryKey: counting,
    queryFn: ({ signal }) => read(signal),
    staleTime: 0,
    gcTime: 0,
    retry: false,
    refetchOnWindowFocus: false,
  });
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [changed, setChanged] = useState(false);
  /** How often it has been counted again, for what they then hold to be said each time. */
  const [recounts, setRecounts] = useState(0);
  const cancel = useRef<HTMLButtonElement>(null);
  const confirm = useRef<HTMLButtonElement>(null);
  const headingId = useId();
  const messageId = useId();

  async function clearIt() {
    if (busy || !counted.data || counted.isFetching) return;
    setBusy(true);
    setFailure(null);
    setChanged(false);
    try {
      const gone = await clear(counted.data);
      onDone(gone?.total ?? counted.data.total);
    } catch (error) {
      if (error instanceof ApiError && error.code === 'RESEARCH_CHANGED') {
        await counted.refetch();
        closeAtOnce(() => {
          setChanged(true);
          setRecounts((times) => times + 1);
          setBusy(false);
        });
        // With nothing left to take, its button may be gone. A reader who has gone on to Cancel meanwhile stays there.
        restoreFocus(() => confirm.current ?? cancel.current);
      } else {
        setFailure(errorMessage(error));
        setBusy(false);
      }
    }
  }

  const holds = counted.data;
  const some = holds !== undefined && holds.total > 0;
  // The question, which the dialog opens without: the count comes after it, and its button with it.
  const asks = holds && [some ? `${words.holds} ${holdingLines(holds).join(', ')}.` : words.nothing, ...(some || emptyToo ? [words.message] : [])].join(' ');
  useAnswerSaid(String(recounts), counted.isFetching ? undefined : asks, { fromTheFirst: true });
  return (
    <Modal className="confirm admin-dialog" role="alertdialog" labelledBy={headingId} describedBy={messageId} initial={cancel} busy={busy} onCancel={() => !busy && onCancel()} onClose={onCancel}>
      <h2 id={headingId} tabIndex={-1}>
        {words.title}
      </h2>
      <div id={messageId}>
        {counted.isError ? (
          <p className="error" role="alert">
            {errorMessage(counted.error)}
          </p>
        ) : !holds ? (
          <p role="status">{words.loading}</p>
        ) : (
          <>
            <p className="error" role="alert">
              {changed ? words.changed : ''}
            </p>
            {some ? (
              <>
                <p>{words.holds}</p>
                <ul className="erase-holdings">
                  {holdingLines(holds).map((line) => (
                    <li key={line}>{line}</li>
                  ))}
                </ul>
              </>
            ) : (
              <p>{words.nothing}</p>
            )}
            {(some || emptyToo) && <p>{words.message}</p>}
          </>
        )}
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={cancel} type="button" aria-disabled={busy} onClick={() => !busy && onCancel()}>
          {copy.admin.cancel}
        </button>
        {(some || (emptyToo && holds)) && (
          <button ref={confirm} type="button" className="destructive" aria-disabled={busy || counted.isFetching} onClick={() => void clearIt()}>
            {words.confirm}
          </button>
        )}
      </div>
    </Modal>
  );
}
