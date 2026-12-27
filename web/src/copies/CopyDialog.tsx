// The dialog of *Copy to…* and of *Send a Copy to…* (PLAN's S39b): where the copy goes, or to whom, what goes with it, and for a
// collection whether its notes do; and then, in the same dialog, where it went and what became of all that the original holds or
// names, with the way to it. A copy can't be taken back once it's sent, so nobody is chosen for the reader unless there was only
// one from the first, nor in the place of one who has gone since. What the server refuses is said there, and the dialog stays.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useId, useRef, useState } from 'react';
import { flushSync } from 'react-dom';
import { ApiError, errorMessage } from '../api/client';
import { copyRecord, sendCopy, teammatesQuery } from '../api/copies';
import { spacesQuery, type TeamSpace } from '../api/spaces';
import { copy } from '../copy';
import { insideQuotes } from '../quotes';
import { HeldButton } from '../shell/HeldButton';
import { Modal } from '../shell/Modal';
import { addressIn, whose } from '../shell/space';
import { askAgainFor } from '../shell/standing';
import { carriesNames, type Copyable, namesOf, outcomeLines, pageOf, placesFor, sentLines, takes, titled } from './copyRules';

const words = copy.copies;

/** Where a record is copied, or whom it's sent to, as the menu's two commands have it. */
export type Way = 'copy' | 'send';

/** What the dialog says once the copy is made. */
interface Made {
  title: string;
  lines: string[];
  /** The way to it, for one the reader may open. */
  way?: { label: string; href: string };
}

export function CopyDialog({ of, way, teams, onClose }: { of: Copyable; way: Way; /** The reader's teams. */ teams: readonly TeamSpace[]; onClose: () => void }) {
  const client = useQueryClient();
  const id = useId();
  const heading = useRef<HTMLHeadingElement>(null);
  const people = useQuery({ ...teammatesQuery, enabled: way === 'send' });
  const places = placesFor(teams);
  const choices = way === 'copy' ? places.map((place) => ({ id: place.id ?? 'own', name: place.name })) : namesOf(people.data?.people ?? []);
  // Null until there is anyone to choose: then the only one, or no one.
  const [chosen, setChosen] = useState<string | null>(null);
  if (chosen === null && choices.length > 0) setChosen(choices.length === 1 ? choices[0]!.id : '');
  // While they are still among them: one who has gone leaves nothing chosen, so that no press goes to another.
  const to = choices.find((choice) => choice.id === chosen);
  // A smart collection's notes are those of the space it is in.
  const hasNotes = of.kind === 'collection' && !of.smart;
  const [withNotes, setWithNotes] = useState(false);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [made, setMade] = useState<Made | null>(null);

  function close() {
    if (!busy) heading.current?.closest('dialog')?.close();
  }

  /** The copy made, or sent, and what the dialog then says. */
  async function make({ id, name }: { id: string; name: string }): Promise<Made> {
    const notes = hasNotes ? withNotes : undefined;
    if (way === 'send') {
      const sent = await sendCopy(client, of.kind, of.id, id, notes);
      return { title: words.sent(name), lines: sentLines(sent) };
    }
    const place = places.find((each) => (each.id ?? 'own') === id)!;
    const outcome = await copyRecord(client, of.kind, of.id, place.id, notes);
    return {
      title: words.copied(place.name),
      lines: outcomeLines(outcome, place.said),
      way: { label: words.show(place.name), href: addressIn(place.id, pageOf(outcome)) },
    };
  }

  /** What a refusal says, by the names the dialog has; whoever or whatever is gone goes from what it offers. */
  function refused(error: unknown, name: string): string {
    const code = error instanceof ApiError ? error.code : undefined;
    if (code === 'NOT_A_TEAMMATE') {
      void client.invalidateQueries({ queryKey: teammatesQuery.queryKey });
      return words.noTeammate(name);
    }
    if (code === 'INBOX_FULL') return words.theirInboxFull(name);
    if (code === 'OTHER_SPACE_NOT_FOUND' || code === 'OTHER_ROLE_REQUIRED') void askAgainFor(client, spacesQuery.queryKey);
    return code === 'OTHER_SPACE_NOT_FOUND' ? words.notInSpace(name) : errorMessage(error);
  }

  async function start() {
    if (busy || !to) return;
    setBusy(true);
    setFailure(null);
    try {
      const now = await make(to);
      // The button pressed goes with the question, so the focus goes on to what the dialog now says.
      flushSync(() => {
        setBusy(false);
        setMade(now);
      });
      heading.current?.focus();
    } catch (error) {
      setBusy(false);
      setFailure(refused(error, to.name));
    }
  }

  const title = way === 'copy' ? words.copyTitle(titled(of)) : words.sendTitle(titled(of));
  const alone = way === 'send' && people.data?.people.length === 0;
  return (
    <Modal className="copy-dialog" labelledBy={`${id}-title`} describedBy={made ? undefined : `${id}-takes`} busy={busy} onCancel={close} onClose={onClose}>
      <h2 id={`${id}-title`} ref={heading} tabIndex={-1}>
        {made?.title ?? insideQuotes(title)}
      </h2>
      {made ? (
        <>
          {made.lines.map((line) => (
            <p key={line}>{line}</p>
          ))}
          {/* Another space's page is another page, which the browser loads. */}
          {made.way && (
            <p>
              <a href={made.way.href}>{made.way.label}</a>
            </p>
          )}
        </>
      ) : (
        <>
          <div id={`${id}-takes`}>
            <p>{takes(of)}</p>
            <p>{way === 'copy' ? words.apart : words.waits}</p>
            {way === 'send' && carriesNames(of) && <p>{words.names}</p>}
          </div>
          {way === 'send' && people.isPending && <p role="status">{words.loadingPeople}</p>}
          {way === 'send' && people.isError && (
            <p className="error" role="alert">
              {errorMessage(people.error)}
            </p>
          )}
          {alone && <p role="status">{words.noPeople}</p>}
          {choices.length > 0 && (
            <p className="field">
              <label htmlFor={`${id}-to`}>{way === 'copy' ? words.space : words.person}</label>
              <select id={`${id}-to`} value={to?.id ?? ''} disabled={busy} onChange={(event) => setChosen(event.target.value)}>
                {(choices.length > 1 || !to) && <option value="">{way === 'copy' ? words.chooseSpace : words.choosePerson}</option>}
                {choices.map((choice) => (
                  <option key={choice.id} value={choice.id}>
                    {choice.name}
                  </option>
                ))}
              </select>
            </p>
          )}
          {hasNotes && !alone && (
            <div className="switch-row">
              <label className="switch">
                <input
                  type="checkbox"
                  role="switch"
                  checked={withNotes}
                  disabled={busy}
                  aria-describedby={`${id}-notes`}
                  onChange={(event) => setWithNotes(event.target.checked)}
                />{' '}
                {whose(copy.collectionExport.includeNotes, copy.spaces.teams.includeNotes)}
              </label>
              <p id={`${id}-notes`} className="note">
                {words.includeNotesDetail}
              </p>
            </div>
          )}
        </>
      )}
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {/* In the page from the first, so that what it comes to say is heard. */}
      <p role="status">{busy && (way === 'copy' ? words.copying : words.sending)}</p>
      <div className="actions">
        {made ? (
          <button type="button" onClick={close}>
            {words.done}
          </button>
        ) : (
          <>
            <HeldButton type="button" off={busy} onClick={close}>
              {words.cancel}
            </HeldButton>
            {!alone && (
              <HeldButton type="button" off={busy || !to} onClick={() => void start()}>
                {way === 'copy' ? words.copy : words.send}
              </HeldButton>
            )}
          </>
        )}
      </div>
    </Modal>
  );
}
