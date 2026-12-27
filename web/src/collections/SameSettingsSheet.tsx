// Same Settings for Others (PLAN's S33f), the app's `CollectionSameSettingsSheet` (L47, FRUS-Explorer#2092): one
// document's settings given to other documents of its collection, opened from the document's row. It says what is
// given, each of the eight with the document's choice in the words its settings show, the server's from the kit's
// rules, and what never is; lists the collection's other documents, the kit's `CollectionSameSettings.targets`, each
// chosen with a press, with Choose All; and gives the chosen ones the settings, saying how many changed, the kit's line,
// with Undo while the sheet is open. The direction is the source's: the sheet opens from the document whose settings are
// given. It reads the document again whenever the collection changes, as the app's reads its live entries, and says
// so where the document has left the collection.
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { useId, useRef, useState } from 'react';
import { ApiError, errorMessage } from '../api/client';
import { type CollectionDetail, giveSameSettings, sameSettingsQuery, type SameSettingsUndo, undoSameSettings } from '../api/collections';
import type { EditorClient } from '../api/roles';
import { copy } from '../copy';
import { noteFocus } from '../shell/focus';
import { Modal } from '../shell/Modal';

const words = copy.collectionSameSettings;

/** Each collection the sheet has been shown, numbered as it came: a changed collection is a new object, read again. */
const versions = new WeakMap<CollectionDetail, number>();
let lastVersion = 0;

function version(detail: CollectionDetail): number {
  let number = versions.get(detail);
  if (number === undefined) {
    lastVersion += 1;
    number = lastVersion;
    versions.set(detail, number);
  }
  return number;
}

export function SameSettingsSheet({
  editor: client,
  detail,
  entryId,
  onClose,
}: {
  editor: EditorClient;
  detail: CollectionDetail;
  entryId: string;
  onClose: () => void;
}) {
  const id = useId();
  const done = useRef<HTMLButtonElement>(null);
  const give = useRef<HTMLButtonElement>(null);
  const sheet = useQuery({ ...sameSettingsQuery(detail.id, entryId, version(detail)), placeholderData: keepPreviousData });
  // The documents chosen to take the settings, by their entries' ids.
  const [chosen, setChosen] = useState<ReadonlySet<string>>(new Set());
  // The last copy made while the sheet is open, the kit's line and what its Undo writes back.
  const [lastCopy, setLastCopy] = useState<{ sentence: string; undo: SameSettingsUndo } | null>(null);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  // The source deleted while the sheet was open, in another tab or by another of the user's sessions.
  const gone =
    !detail.entries.some((entry) => entry.id === entryId && entry.kind === 'document') ||
    (sheet.error instanceof ApiError && sheet.error.code === 'ENTRY_NOT_FOUND');
  const data = gone ? undefined : sheet.data;
  const targets = data?.targets ?? [];
  const chosenTargets = targets.filter((target) => chosen.has(target.entryId));
  const everyOne = targets.length > 0 && chosenTargets.length === targets.length;

  async function run(work: () => Promise<void>) {
    if (busy) return;
    setBusy(true);
    setFailure(null);
    try {
      await work();
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setBusy(false);
    }
  }

  /** `give(from:to:)`: the chosen documents take the source's eight, said with the kit's line and Undo. */
  async function giveSettings() {
    if (chosenTargets.length === 0) return;
    await run(async () => {
      const answer = await giveSameSettings(
        client,
        detail.id,
        entryId,
        chosenTargets.map((target) => target.entryId),
      );
      setLastCopy({ sentence: answer.sentence, undo: answer.undo });
    });
  }

  async function undo() {
    if (!lastCopy) return;
    const held = lastCopy;
    const unmoved = noteFocus();
    await run(async () => {
      await undoSameSettings(client, detail.id, held.undo);
      setLastCopy(null);
      // The line and its Undo go, so the keyboard goes back to the button that gave the settings, unless the reader has gone on.
      if (unmoved()) give.current?.focus();
    });
  }

  return (
    <Modal className="same-settings-sheet" labelledBy={`${id}-title`} initial={done} onCancel={onClose} onClose={() => {}}>
      <div className="dialog-header">
        <h2 id={`${id}-title`} tabIndex={-1}>
          {words.title}
        </h2>
        <button ref={done} type="button" className="primary" onClick={onClose}>
          {words.done}
        </button>
      </div>
      {gone ? (
        <p className="note">{words.gone}</p>
      ) : sheet.isError ? (
        <p className="error" role="alert">
          {errorMessage(sheet.error)}
        </p>
      ) : !data ? (
        <p role="status">{words.loading}</p>
      ) : (
        <>
          <section aria-labelledby={`${id}-source`}>
            <h3 id={`${id}-source`}>{words.sourceHeader(data.sourceName)}</h3>
            <dl className="same-settings-values">
              {data.settings.map((row) => (
                <div key={row.setting}>
                  <dt>{row.label}</dt>
                  <dd>{row.value}</dd>
                </div>
              ))}
            </dl>
            <p className="note">{words.sourceFooter}</p>
          </section>
          <section aria-labelledby={`${id}-targets`} className="own-list">
            <h3 id={`${id}-targets`}>{words.targetsHeader}</h3>
            {targets.length === 0 ? (
              <p className="note">{words.none}</p>
            ) : (
              <ul aria-labelledby={`${id}-targets`}>
                {targets.map((target) => (
                  <li key={target.entryId}>
                    <button
                      type="button"
                      aria-pressed={chosen.has(target.entryId)}
                      onClick={() =>
                        setChosen((held) => {
                          const next = new Set(held);
                          if (next.has(target.entryId)) next.delete(target.entryId);
                          else next.add(target.entryId);
                          return next;
                        })
                      }
                    >
                      <span className="own-text">
                        <span className="own-name">{target.name}</span>{' '}
                        <span className="own-value">{`${target.volumeId} · ${target.documentId}`}</span>
                      </span>
                    </button>
                  </li>
                ))}
              </ul>
            )}
            {targets.length > 1 && (
              <div className="own-actions">
                <button type="button" onClick={() => setChosen(everyOne ? new Set() : new Set(targets.map((target) => target.entryId)))}>
                  {everyOne ? words.chooseNone : words.chooseAll}
                </button>
              </div>
            )}
          </section>
          <div className="same-settings-give">
            {failure && (
              <p className="error" role="alert">
                {failure}
              </p>
            )}
            {/* aria-disabled, not disabled, so Give pressed by keyboard keeps its focus while the settings are written. */}
            <button
              ref={give}
              type="button"
              aria-disabled={chosenTargets.length === 0 || busy}
              onClick={() => void giveSettings()}
            >
              {chosenTargets.length === 0 ? words.giveNone : words.give(chosenTargets.length)}
            </button>
            {/* `CollectionChangeLine`: a status region there before its words, so that the line is said as it appears. */}
            <div role="status" className="change-line">
              {lastCopy && <p>{lastCopy.sentence}</p>}
            </div>
            {lastCopy && (
              <button type="button" className="change-undo" onClick={() => void undo()}>
                {words.undo}
              </button>
            )}
          </div>
        </>
      )}
    </Modal>
  );
}
