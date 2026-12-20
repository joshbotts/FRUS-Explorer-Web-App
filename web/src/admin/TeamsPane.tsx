// Administration ▸ Teams (PLAN's S38b): the teams the server holds, each with its members and their roles. An admin
// makes a team with its first manager, renames one, and deletes one after a question that names what the team holds, in
// the export sheet's words, as Users' Erase Research… does: the server deletes it only while that is still what it holds,
// and the question counts again when it changed. An admin sees a team's name and members, and reads its records only as
// a member, so the pane shows nothing else of it. With no sign-in there are no teams, and the pane says so. What each
// change did is said in a status line, and a refusal in an alert, both always on the page; focus goes back after a
// request only while the admin has left it in the place the request came from, or nowhere, and after a deletion, whose
// row goes, to the list (S36c).
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { type FormEvent, useId, useRef, useState } from 'react';
import { type AdminTeam, deleteTeam, makeTeam, renameTeam, teamHoldings, teamsQuery } from '../api/admin';
import { ApiError, errorMessage } from '../api/client';
import { copy } from '../copy';
import { useAnswerSaid } from '../shell/announce';
import { noteFocus, restoreFocus } from '../shell/focus';
import { HeldButton } from '../shell/HeldButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { AdminFrame, useAdmin } from './AdminPanes';
import { focusAfterRequest, holdingLines } from './UsersPane';

const words = copy.admin.teams;

type Feedback = { kind: 'done' | 'failed'; message: string } | null;

export function TeamsScreen() {
  const { allowed } = useAdmin();
  const teams = useQuery({ ...teamsQuery, enabled: allowed });
  const [feedback, setFeedback] = useState<Feedback>(null);
  let body;
  if (teams.isError && !teams.data) {
    body = (
      <p className="error" role="alert">
        {errorMessage(teams.error)}
      </p>
    );
  } else if (!teams.data) {
    body = <p role="status">{copy.admin.loading}</p>;
  } else if (teams.data.auth === 'none') {
    body = <p className="note">{words.leads.none}</p>;
  } else {
    const auth = teams.data.auth;
    body = (
      <>
        <p className="note">{words.leads[auth] ?? words.leads.local}</p>
        <p className="note">{words.reads}</p>
        {teams.isError && (
          <p className="error" role="alert">
            {errorMessage(teams.error)}
          </p>
        )}
        {/* Always on the page, so that each new line is announced as it comes. */}
        <div className="admin-feedback">
          <p role="status">{feedback?.kind === 'done' ? feedback.message : ''}</p>
          <p className="error" role="alert">
            {feedback?.kind === 'failed' ? feedback.message : ''}
          </p>
        </div>
        <TeamTable teams={teams.data.teams} onFeedback={setFeedback} />
        <MakeTeam auth={auth} onFeedback={setFeedback} />
      </>
    );
  }
  return <AdminFrame title={words.title}>{body}</AdminFrame>;
}

type Dialog = { kind: 'rename' | 'delete'; team: AdminTeam } | null;

function TeamTable({ teams, onFeedback }: { teams: AdminTeam[]; onFeedback: (feedback: Feedback) => void }) {
  const [dialog, setDialog] = useState<Dialog>(null);
  const area = useRef<HTMLDivElement>(null);

  /**
   * Closes the dialog, and sends focus back to the button `kind` names on the team's row; or, once the team is `gone`,
   * whose row goes with it, to the list.
   */
  function close(kind: string, team: AdminTeam, gone = false) {
    closeAtOnce(() => setDialog(null));
    const opener = gone ? null : area.current?.querySelector<HTMLButtonElement>(`button[data-action="${kind}"][data-team="${CSS.escape(team.id)}"]`);
    (opener ?? area.current)?.focus();
  }

  return (
    // A region a keyboard can scroll, where the table is wider than the pane, which keeps the focus when a row goes.
    <div ref={area} className="admin-table" role="region" aria-label={words.caption} tabIndex={0}>
      {teams.length === 0 ? (
        <p>{words.empty}</p>
      ) : (
        <table>
          <caption>{words.caption}</caption>
          <thead>
            <tr>
              <th scope="col">{words.name}</th>
              <th scope="col">{words.members}</th>
              <th scope="col">{words.actions}</th>
            </tr>
          </thead>
          <tbody>
            {teams.map((team) => (
              <tr key={team.id} data-team={team.id}>
                <th scope="row">{team.name}</th>
                <td>
                  <ul className="team-members">
                    {team.members.map((member) => (
                      <li key={member.id}>{words.member(words.named(member.displayName, member.id), words.roles[member.role])}</li>
                    ))}
                  </ul>
                </td>
                <td>
                  <div className="actions">
                    <button
                      type="button"
                      data-action="rename"
                      data-team={team.id}
                      aria-label={words.renameA11y(team.name)}
                      onClick={() => setDialog({ kind: 'rename', team })}
                    >
                      {words.rename}
                    </button>
                    <button
                      type="button"
                      className="destructive"
                      data-action="delete"
                      data-team={team.id}
                      aria-label={words.deleteA11y(team.name)}
                      onClick={() => setDialog({ kind: 'delete', team })}
                    >
                      {words.delete}
                    </button>
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
      {dialog?.kind === 'rename' && (
        <RenameDialog
          key={`rename:${dialog.team.id}`}
          team={dialog.team}
          onDone={(message) => {
            onFeedback({ kind: 'done', message });
            close('rename', dialog.team);
          }}
          onCancel={() => close('rename', dialog.team)}
        />
      )}
      {dialog?.kind === 'delete' && (
        <DeleteDialog
          key={`delete:${dialog.team.id}`}
          team={dialog.team}
          onDone={(message) => {
            onFeedback({ kind: 'done', message });
            close('delete', dialog.team, true);
          }}
          onCancel={() => close('delete', dialog.team)}
        />
      )}
    </div>
  );
}

/** A team's new name, sent with Rename, which waits for the change sent; a name another team has is refused, and said. */
function RenameDialog({ team, onDone, onCancel }: { team: AdminTeam; onDone: (message: string) => void; onCancel: () => void }) {
  const client = useQueryClient();
  const [name, setName] = useState(team.name);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const field = useRef<HTMLInputElement>(null);
  const headingId = useId();
  const fieldId = useId();
  const unchanged = name.trim() === '' || name.trim() === team.name;

  async function save(event: FormEvent) {
    event.preventDefault();
    if (busy || unchanged) return;
    setBusy(true);
    setFailure(null);
    // The field has the focus back on a refusal only where the admin left it, or where it went with nothing.
    const unmoved = noteFocus();
    try {
      const renamed = await renameTeam(client, team.id, name.trim());
      onDone(words.renamed(team.name, renamed?.name ?? name.trim()));
    } catch (error) {
      setFailure(errorMessage(error));
      setBusy(false);
      if (unmoved()) field.current?.focus();
    }
  }

  return (
    <Modal className="confirm admin-dialog" labelledBy={headingId} initial={field} busy={busy} onCancel={() => !busy && onCancel()} onClose={onCancel}>
      <form onSubmit={(event) => void save(event)}>
        <h2 id={headingId} tabIndex={-1}>
          {words.renameTitle(team.name)}
        </h2>
        <div className="admin-fields">
          <label htmlFor={fieldId}>{words.renameField}</label>
          <input
            id={fieldId}
            ref={field}
            value={name}
            required
            autoComplete="off"
            onChange={(event) => {
              setName(event.target.value);
              setFailure(null);
            }}
          />
        </div>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" aria-disabled={busy} onClick={() => !busy && onCancel()}>
            {copy.admin.cancel}
          </button>
          <HeldButton type="submit" off={busy || unchanged}>
            {words.renameSave}
          </HeldButton>
        </div>
      </form>
    </Modal>
  );
}

/**
 * "Delete the team Cuba Desk?": what it holds, counted as the dialog opens, then Delete Team and Cancel, which wait for the
 * deletion sent; when what it holds changed meanwhile, the server deletes nothing, and the dialog counts again, says so,
 * and asks once more, the focus where it was.
 */
function DeleteDialog({ team, onDone, onCancel }: { team: AdminTeam; onDone: (message: string) => void; onCancel: () => void }) {
  const client = useQueryClient();
  const counted = useQuery({
    queryKey: ['admin', 'teamHoldings', team.id],
    queryFn: ({ signal }) => teamHoldings(team.id, signal),
    staleTime: 0,
    gcTime: 0,
    retry: false,
    refetchOnWindowFocus: false,
  });
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [changed, setChanged] = useState(false);
  /** How often it has been counted again, for what it then holds to be said each time. */
  const [recounts, setRecounts] = useState(0);
  const cancel = useRef<HTMLButtonElement>(null);
  const deleter = useRef<HTMLButtonElement>(null);
  const headingId = useId();
  const messageId = useId();

  async function remove() {
    if (busy || !counted.data || counted.isFetching) return;
    setBusy(true);
    setFailure(null);
    setChanged(false);
    try {
      const deleted = await deleteTeam(client, counted.data);
      onDone(words.deleted(team.name, deleted?.total ?? counted.data.total));
    } catch (error) {
      if (error instanceof ApiError && error.code === 'RESEARCH_CHANGED') {
        await counted.refetch();
        closeAtOnce(() => {
          setChanged(true);
          setRecounts((times) => times + 1);
          setBusy(false);
        });
        // A reader who has gone on to Cancel meanwhile stays there.
        restoreFocus(() => deleter.current ?? cancel.current);
      } else {
        setFailure(errorMessage(error));
        setBusy(false);
      }
    }
  }

  const holds = counted.data;
  // The question, which the dialog opens without: the count comes after it, and Delete Team with it.
  useAnswerSaid(
    String(recounts),
    !holds || counted.isFetching
      ? undefined
      : holds.total === 0
        ? `${words.deleteNothing(team.name)} ${words.deleteMessage}`
        : `${words.deleteHolds(team.name)} ${holdingLines(holds).join(', ')}. ${words.deleteMessage}`,
    { fromTheFirst: true },
  );
  return (
    <Modal className="confirm admin-dialog" role="alertdialog" labelledBy={headingId} describedBy={messageId} initial={cancel} busy={busy} onCancel={() => !busy && onCancel()} onClose={onCancel}>
      <h2 id={headingId} tabIndex={-1}>
        {words.deleteTitle(team.name)}
      </h2>
      <div id={messageId}>
        {counted.isError ? (
          <p className="error" role="alert">
            {errorMessage(counted.error)}
          </p>
        ) : !holds ? (
          <p role="status">{words.deleteLoading}</p>
        ) : (
          <>
            <p className="error" role="alert">
              {changed ? words.deleteChanged : ''}
            </p>
            {holds.total === 0 ? (
              <p>{words.deleteNothing(team.name)}</p>
            ) : (
              <>
                <p>{words.deleteHolds(team.name)}</p>
                <ul className="erase-holdings">
                  {holdingLines(holds).map((line) => (
                    <li key={line}>{line}</li>
                  ))}
                </ul>
              </>
            )}
            <p>{words.deleteMessage}</p>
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
        {holds && (
          <button ref={deleter} type="button" className="destructive" aria-disabled={busy || counted.isFetching} onClick={() => void remove()}>
            {words.deleteConfirm}
          </button>
        )}
      </div>
    </Modal>
  );
}

/** Make a Team: its name, and its first manager, whom the server makes a user behind a proxy if it holds none of the name. */
function MakeTeam({ auth, onFeedback }: { auth: string; onFeedback: (feedback: Feedback) => void }) {
  const client = useQueryClient();
  const [name, setName] = useState('');
  const [manager, setManager] = useState('');
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const area = useRef<HTMLElement>(null);
  const nameField = useRef<HTMLInputElement>(null);
  const headingId = useId();
  const fieldsId = useId();

  async function make(event: FormEvent) {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setFailure(null);
    onFeedback(null);
    try {
      const made = await makeTeam(client, { name: name.trim(), manager: manager.trim() });
      setName('');
      setManager('');
      onFeedback({ kind: 'done', message: words.made(made?.name ?? name.trim()) });
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setBusy(false);
      focusAfterRequest(area.current, nameField.current);
    }
  }

  return (
    <section ref={area} className="admin-add" aria-labelledby={headingId}>
      <h2 id={headingId}>{words.make}</h2>
      <form onSubmit={(event) => void make(event)}>
        <div className="admin-fields">
          <label htmlFor={`${fieldsId}-name`}>{words.makeName}</label>
          <input id={`${fieldsId}-name`} ref={nameField} value={name} required autoComplete="off" onChange={(event) => setName(event.target.value)} />
          <label htmlFor={`${fieldsId}-manager`}>{words.makeManager}</label>
          <input
            id={`${fieldsId}-manager`}
            value={manager}
            required
            autoComplete="off"
            autoCapitalize="off"
            spellCheck={false}
            aria-describedby={`${fieldsId}-manager-note`}
            onChange={(event) => setManager(event.target.value)}
          />
          <p id={`${fieldsId}-manager-note`} className="note">
            {auth === 'header' ? words.managerHeader : words.managerLocal}
          </p>
        </div>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="submit" aria-disabled={busy}>
            {words.makeAction}
          </button>
        </div>
      </form>
    </section>
  );
}
