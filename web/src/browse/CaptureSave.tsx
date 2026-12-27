// A screen's capture saved as a working corpus (PLAN's S34c), as the app's `View.workingCorpusSave(_:outcome:)` asks and
// saves one for Chronology's range and the cross-reference graph (FRUS-Explorer#2051 and #2037): the one question, Save
// as Working Corpus?, whose message the server writes (what the save holds, how much of it the server has indexed and
// what the screen adds about what it leaves out), with Cancel and Save, and no name to give, since a screen's capture is
// saved under its name by rule; and the line after it, what the save did, or the screen's sentence said in the question's
// place where the save holds nothing, as the app's toast says it.
import { useEffect, useId, useRef, useState } from 'react';
import { failureMessage } from '../api/client';
import type { CorpusDerivation, WorkingCorpus } from '../api/searchSets';
import { copy } from '../copy';
import { closeAtOnce, Modal } from '../shell/Modal';

const words = copy.corpora;

/** A screen's save: its question, asked as the save is chosen, and the save it asks before. */
export interface CaptureSaveRequest {
  question: () => Promise<CorpusDerivation>;
  save: () => Promise<WorkingCorpus>;
}

/**
 * The save's question and its line, for a screen that saves what it shows (`View.workingCorpusSave(_:outcome:)`): `ask`
 * reads the question, then asks it, or says the screen's sentence in its place; `say` puts a line of the screen's own in
 * the same place, such as what an Archives Visit's add did; `view` is the line, a live region from the first, and the
 * question while it is asked. `back` is where the keyboard goes as the question closes: the control that opened it.
 *
 * `shown` names what the screen shows, a graph's document or a loaded range: the question and the line are of it, as the
 * app's are of the screen they sit on. Another starts with neither, and an answer that comes back about the last, a
 * question read or a save or an add finished after the reader moved on, is dropped.
 */
export function useCaptureSave(back: () => void, shown: string) {
  const [asking, setAsking] = useState<{ question: CorpusDerivation; save: () => Promise<WorkingCorpus> } | null>(null);
  const [outcome, setOutcome] = useState('');
  const [busy, setBusy] = useState(false);
  const [shownNow, setShownNow] = useState(shown);
  if (shownNow !== shown) {
    setShownNow(shown);
    setAsking(null);
    setOutcome('');
    setBusy(false);
  }
  // What the screen shows as an answer comes back, which the functions of each render compare with their own.
  const showing = useRef(shown);
  useEffect(() => {
    showing.current = shown;
  }, [shown]);

  async function ask(request: CaptureSaveRequest) {
    if (busy) return;
    const asked = shown;
    setBusy(true);
    // Emptied first, so that a second save's line, the same words, is said again.
    setOutcome('');
    try {
      const question = await request.question();
      if (showing.current !== asked) return;
      if (question.refusal !== undefined) setOutcome(question.refusal);
      else setAsking({ question, save: request.save });
    } catch (error) {
      // The app's words where the screen cannot read what it would save (`WorkingCorpusCapture.outcome(savedName: nil)`).
      if (showing.current === asked) setOutcome(failureMessage(error, words.saveFailed, 'CAPTURE_REFUSED'));
    } finally {
      if (showing.current === asked) setBusy(false);
    }
  }

  /** Whether the screen still shows what this render showed, which an answer read for it can be dropped by. */
  function stillShows() {
    return showing.current === shown;
  }

  /** Says `line` in the screen's line, unless the screen has moved on from what this render showed. */
  function say(line: string) {
    if (stillShows()) setOutcome(line);
  }

  const view = (
    <>
      <p className="note capture-outcome" role="status">
        {outcome}
      </p>
      {asking && (
        <CaptureQuestion
          question={asking.question}
          save={asking.save}
          onSaved={say}
          onClose={() => {
            setAsking(null);
            back();
          }}
        />
      )}
    </>
  );
  return {
    ask,
    say,
    stillShows,
    /** Whether the question is being read, during which the save is not offered again. */
    busy,
    view,
  };
}

/**
 * The save's question (`WorkingCorpusSaveModifier`, which asks no name of a screen's capture): Save as Working Corpus?,
 * the server's message a sentence a line, Cancel and Save. Save writes the corpus and says so in the screen's line; a
 * save the screen's rule refuses by then, since an index changed after the question, says the screen's sentence here.
 */
function CaptureQuestion({
  question,
  save,
  onSaved,
  onClose,
}: {
  question: CorpusDerivation;
  save: () => Promise<WorkingCorpus>;
  onSaved: (line: string) => void;
  onClose: () => void;
}) {
  const headingId = useId();
  const messageId = useId();
  const saveButton = useRef<HTMLButtonElement>(null);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);

  function close() {
    saveButton.current?.closest('dialog')?.close();
  }

  async function confirm() {
    if (busy) return;
    setBusy(true);
    setFailure(null);
    try {
      const corpus = await save();
      onSaved(words.saved(corpus.name));
      closeAtOnce(close);
    } catch (error) {
      setBusy(false);
      setFailure(failureMessage(error, words.saveFailed, 'CAPTURE_REFUSED'));
    }
  }

  return (
    <Modal
      className="confirm capture-save"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={saveButton}
      onCancel={close}
      onClose={onClose}
    >
      <h2 id={headingId} tabIndex={-1}>
        {words.deriveTitle}
      </h2>
      <div id={messageId} className="statement">
        {(question.statement ?? []).map((line, index) => (
          <p key={index}>{line}</p>
        ))}
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button type="button" onClick={close}>
          {words.cancel}
        </button>
        <button ref={saveButton} type="button" aria-disabled={busy ? 'true' : undefined} onClick={() => void confirm()}>
          {words.saveButton}
        </button>
      </div>
    </Modal>
  );
}
