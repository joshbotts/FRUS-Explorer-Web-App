// A working corpus made from others (PLAN's S34a), as the app's list of corpora and a corpus's own screen make one
// (`WorkingCorpusActions`, L66, with L94's narrower rules): Select, and the bar over the list while things are chosen in
// it (`WorkingCorpusSelectionBar`), with Done, how many are chosen and the Actions menu; which corpus a subtraction keeps
// (Subtract Which?); and the one question before the save (`View.workingCorpusSave(_:outcome:)`), its name by rule
// filled in and its message the server's, or the kit's refusal said in its place, and after it what the save did. The
// server's kit makes the corpus (`WorkingCorpusDerivation`): this asks it what it would make, and to save it, and the
// corpora it was made from stay as they were.
import { useId, useLayoutEffect, useRef, useState } from 'react';
import { ApiError, errorMessage } from '../api/client';
import type { EditorClient } from '../api/roles';
import { type CorpusDerivation, type CorpusDerivationRequest, previewDerivation, saveDerivedCorpus, type WorkingCorpus } from '../api/searchSets';
import { copy } from '../copy';
import { corpusName } from '../search/WorkingCorpora';
import { MenuButton, type MenuEntry } from '../shell/MenuButton';
import { closeAtOnce, Modal } from '../shell/Modal';

const words = copy.corpora;

/**
 * Choosing on a screen of corpora or of a corpus's documents (`WorkingCorpusSelectButton`, `endSelecting`): whether
 * things are being chosen and which, by key, with the keyboard taken to the bar's Done as choosing starts, since Select
 * goes, and back to Select as it ends, since the bar goes. The two buttons are found by their ids, so that what a screen
 * passes on holds no ref.
 */
export function useChoosing() {
  const [selecting, setSelecting] = useState(false);
  const [chosen, setChosen] = useState<ReadonlySet<string>>(() => new Set());
  const selectId = useId();
  const doneId = useId();
  const focusNext = useRef<string | null>(null);
  // After the render that drew the button the keyboard goes to, before the browser paints.
  useLayoutEffect(() => {
    const target = focusNext.current === null ? null : document.getElementById(focusNext.current);
    if (!target) return;
    focusNext.current = null;
    target.focus();
  });
  return {
    selecting,
    chosen,
    selectId,
    doneId,
    start() {
      focusNext.current = doneId;
      setSelecting(true);
    },
    /** Ends choosing and forgets what was chosen. */
    end() {
      focusNext.current = selectId;
      setSelecting(false);
      setChosen(new Set());
    },
    /** The keyboard back to Select, as a question opened from the screen closes. */
    focusSelect() {
      document.getElementById(selectId)?.focus();
    },
    toggle(key: string) {
      setChosen((current) => {
        const next = new Set(current);
        if (next.has(key)) next.delete(key);
        else next.add(key);
        return next;
      });
    },
    /** A volume's whole run chosen at once, or let go once all of it is (`volumeChoiceButton`). */
    chooseAll(keys: readonly string[], all: boolean) {
      setChosen((current) => {
        const next = new Set(current);
        for (const key of keys) {
          if (all) next.add(key);
          else next.delete(key);
        }
        return next;
      });
    },
  };
}

/** Select, which starts choosing (`WorkingCorpusSelectButton`); the bar's Done ends it. */
export function SelectButton({ choosing }: { choosing: ReturnType<typeof useChoosing> }) {
  return (
    <button id={choosing.selectId} type="button" onClick={choosing.start}>
      {words.select}
    </button>
  );
}

/**
 * The bar over a list while things are chosen in it (`WorkingCorpusSelectionBar`): Done, how many are chosen, and the
 * Actions menu, one row pinned above the list, so the actions stay in reach however far it is scrolled. Its count is
 * the screen's, as the app's bar is given its count: the list's counts the corpora it still shows.
 */
export function SelectionBar({
  choosing,
  count,
  entries,
}: {
  choosing: ReturnType<typeof useChoosing>;
  count: number;
  entries: MenuEntry[];
}) {
  const countId = useId();
  return (
    <div className="corpus-selection" role="group" aria-labelledby={countId}>
      <button id={choosing.doneId} type="button" className="selection-done" onClick={choosing.end}>
        {words.selectionDone}
      </button>
      <span id={countId} className="selected-count">
        {words.selected(count)}
      </span>
      <MenuButton label={words.actions} entries={entries} />
    </div>
  );
}

/** A derivation's question, once the kit has said what it would make. */
interface Asking {
  request: CorpusDerivationRequest;
  derivation: CorpusDerivation;
}

/**
 * Asks the server's kit what a derivation would make and, for a corpus, the save's one question; says the kit's refusal,
 * or what the save did, in the screen's line (`WorkingCorpusActionsModifier.derive`, the app's toast). Choosing ends as
 * the action is asked for, as the app's ends it before its question, and the keyboard goes back to Select as the
 * question closes. A viewer of a team, who saves none, asks for none.
 */
export function useDerivation(editor: EditorClient | null, choosing: ReturnType<typeof useChoosing>) {
  const [asking, setAsking] = useState<Asking | null>(null);
  const [outcome, setOutcome] = useState('');
  const [failure, setFailure] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function derive(request: CorpusDerivationRequest) {
    if (busy || !editor) return;
    setBusy(true);
    // Emptied first, so that a second action's line, the same words, is said again.
    setOutcome('');
    setFailure(null);
    choosing.end();
    try {
      const derivation = await previewDerivation(editor, request);
      if (derivation.refusal !== undefined) setOutcome(derivation.refusal);
      else setAsking({ request, derivation });
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setBusy(false);
    }
  }

  const view = (
    <>
      {/* A live region from the first, so that what an action did is said when it comes. */}
      <p className="note derivation-outcome" role="status">
        {outcome}
      </p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {asking && editor && (
        <SaveDerivedDialog
          editor={editor}
          asking={asking}
          onSaved={(line) => setOutcome(line)}
          onClose={() => {
            setAsking(null);
            choosing.focusSelect();
          }}
        />
      )}
    </>
  );
  return { derive, busy, view };
}

/**
 * The save's question (`WorkingCorpusSaveModifier`): Save as Working Corpus?, with what the new corpus holds and how much
 * of it the server has indexed, its name by rule in the field, Cancel and Save. A name left empty is the name by rule,
 * as the app's save takes it.
 */
function SaveDerivedDialog({
  editor,
  asking,
  onSaved,
  onClose,
}: {
  editor: EditorClient;
  asking: Asking;
  onSaved: (line: string) => void;
  onClose: () => void;
}) {
  const headingId = useId();
  const messageId = useId();
  const fieldId = useId();
  const field = useRef<HTMLInputElement>(null);
  const body = useRef<HTMLDivElement>(null);
  const [name, setName] = useState(asking.derivation.name ?? '');
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);

  function close() {
    body.current?.closest('dialog')?.close();
  }

  async function save() {
    if (busy) return;
    setBusy(true);
    setFailure(null);
    try {
      // A field left empty takes the name the question showed, as the app's sheet saves its capture's own.
      const corpus = await saveDerivedCorpus(editor, asking.request, name.trim() === '' ? (asking.derivation.name ?? '') : name);
      onSaved(words.saved(corpus.name));
      closeAtOnce(close);
    } catch (error) {
      setBusy(false);
      // The kit's refusal where what it was made from has changed since the question, and otherwise the app's words.
      setFailure(error instanceof ApiError && error.code === 'DERIVATION_REFUSED' ? error.message : words.saveFailed);
    }
  }

  return (
    <Modal className="save-derived" labelledBy={headingId} describedBy={messageId} initial={field} onCancel={close} onClose={onClose}>
      <div ref={body}>
        <h2 id={headingId} tabIndex={-1}>
          {words.deriveTitle}
        </h2>
        <div id={messageId} className="statement">
          {(asking.derivation.statement ?? []).map((line, index) => (
            <p key={index}>{line}</p>
          ))}
        </div>
        <form
          onSubmit={(event) => {
            event.preventDefault();
            void save();
          }}
        >
          <label htmlFor={fieldId}>{words.deriveName}</label>
          <input ref={field} id={fieldId} type="text" value={name} onChange={(event) => setName(event.target.value)} />
        </form>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {words.cancel}
          </button>
          <button type="button" aria-disabled={busy ? 'true' : undefined} onClick={() => void save()}>
            {words.saveButton}
          </button>
        </div>
      </div>
    </Modal>
  );
}

/**
 * Subtract Which? (`WorkingCorpusActionsModifier`'s question for *Subtract…*): the two corpora chosen, in the list's
 * order, each as the one that keeps its documents, and Cancel, which leaves choosing as it was.
 */
export function SubtractDialog({
  first,
  second,
  onClose,
}: {
  first: WorkingCorpus;
  second: WorkingCorpus;
  /** The derivation chosen, kept corpus first, or none for Cancel. */
  onClose: (request: CorpusDerivationRequest | null) => void;
}) {
  const headingId = useId();
  const messageId = useId();
  const keepFirst = useRef<HTMLButtonElement>(null);
  const chosen = useRef<CorpusDerivationRequest | null>(null);

  function close() {
    keepFirst.current?.closest('dialog')?.close();
  }

  function keep(kept: WorkingCorpus, removed: WorkingCorpus) {
    chosen.current = { action: 'subtract', corpora: [kept.id, removed.id] };
    close();
  }

  return (
    <Modal
      className="confirm subtract-which"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={keepFirst}
      onCancel={close}
      onClose={() => onClose(chosen.current)}
    >
      <h2 id={headingId} tabIndex={-1}>
        {words.subtractTitle}
      </h2>
      <p id={messageId}>{words.subtractMessage}</p>
      <div className="actions">
        <button ref={keepFirst} type="button" onClick={() => keep(first, second)}>
          {words.subtractChoice(corpusName(first), corpusName(second))}
        </button>
        <button type="button" onClick={() => keep(second, first)}>
          {words.subtractChoice(corpusName(second), corpusName(first))}
        </button>
        <button type="button" onClick={close}>
          {words.cancel}
        </button>
      </div>
    </Modal>
  );
}
