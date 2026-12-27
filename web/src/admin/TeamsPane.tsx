// Administration ▸ Teams (PLAN's S38b): the teams the server holds, each with its members and their roles. An admin
// makes a team with its first manager, renames one, names another manager beside those it has (S39c), and deletes one after a
// question that names what the team holds, in the export sheet's words, as Users' Erase Research… does: the server deletes it
// only while that is still what it holds, and the question counts again when it changed. An admin sees a team's name and members, and reads its records only as
// a member, so the pane shows nothing else of it. With no sign-in there are no teams, and the pane says so. What each
// change did is said in a status line, and a refusal in an alert, both always on the page; focus goes back after a
// request only while the admin has left it in the place the request came from, or nowhere, and after a deletion, whose
// row goes, to the list (S36c).
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { type FormEvent, useId, useRef, useState } from 'react';
import { type AdminTeam, type AdminTeamMember, deleteTeam, makeTeam, nameManager, renameTeam, teamHoldings, teamsQuery } from '../api/admin';
import { errorMessage } from '../api/client';
import { copy } from '../copy';
import { ClearingDialog } from '../shell/ClearingDialog';
import { focusAfterRequest, noteFocus } from '../shell/focus';
import { HeldButton } from '../shell/HeldButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { AdminFrame, useAdmin } from './AdminPanes';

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
        <TeamTable teams={teams.data.teams} auth={auth} onFeedback={setFeedback} />
        <MakeTeam auth={auth} onFeedback={setFeedback} />
      </>
    );
  }
  return <AdminFrame title={words.title}>{body}</AdminFrame>;
}

type Dialog = { kind: 'rename' | 'manage' | 'delete'; team: AdminTeam } | null;

/** A member as the list has them: their name, their role, and that they can't sign in, if they can't. */
function listed(member: AdminTeamMember): string {
  const line = words.member(words.named(member.displayName, member.id), words.roles[member.role]);
  return member.cannotSignIn ? copy.members.cannotSignIn(line) : line;
}

function TeamTable({ teams, auth, onFeedback }: { teams: AdminTeam[]; auth: string; onFeedback: (feedback: Feedback) => void }) {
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
                      <li key={member.id}>{listed(member)}</li>
                    ))}
                  </ul>
                  {!team.members.some(({ role, cannotSignIn }) => role === 'manager' && !cannotSignIn) && <p className="note">{words.noManager}</p>}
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
                      data-action="manage"
                      data-team={team.id}
                      aria-label={words.manageA11y(team.name)}
                      onClick={() => setDialog({ kind: 'manage', team })}
                    >
                      {words.manage}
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
      {dialog?.kind === 'manage' && (
        <ManagerDialog
          key={`manage:${dialog.team.id}`}
          team={dialog.team}
          auth={auth}
          onDone={(message) => {
            onFeedback({ kind: 'done', message });
            close('manage', dialog.team);
          }}
          onCancel={() => close('manage', dialog.team)}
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

/** A team's new name, sent with Rename; a name another team has is refused, and said. */
function RenameDialog({ team, onDone, onCancel }: { team: AdminTeam; onDone: (message: string) => void; onCancel: () => void }) {
  const client = useQueryClient();
  return (
    <NameDialog
      title={words.renameTitle(team.name)}
      label={words.renameField}
      start={team.name}
      action={words.renameSave}
      send={async (name) => {
        const renamed = await renameTeam(client, team.id, name);
        onDone(words.renamed(team.name, renamed?.name ?? name));
      }}
      onCancel={onCancel}
    />
  );
}

/**
 * Another manager of a team's, by their name, sent with Add Manager: a member has the role from then on, and someone new joins
 * with it, whom the server makes a user behind a proxy if it holds none of the name.
 */
function ManagerDialog({ team, auth, onDone, onCancel }: { team: AdminTeam; auth: string; onDone: (message: string) => void; onCancel: () => void }) {
  const client = useQueryClient();
  const called = (name: string, members: AdminTeam['members']) => {
    const member = members.find(({ id }) => id === name);
    return member ? words.named(member.displayName, member.id) : name;
  };
  return (
    <NameDialog
      title={words.manageTitle(team.name)}
      message={words.manageMessage}
      label={words.manageField}
      note={auth === 'header' ? copy.members.addHeader : copy.members.addLocal}
      action={words.manageSave}
      refuse={(name) => (team.members.some(({ id, role }) => id === name && role === 'manager') ? words.managesAlready(called(name, team.members), team.name) : null)}
      send={async (name) => {
        const managed = await nameManager(client, team.id, name);
        onDone(words.managed(called(name, managed?.members ?? []), team.name));
      }}
      onCancel={onCancel}
    />
  );
}

/** A name asked for in a dialog and sent with `action`, which waits for the answer; what the server refuses is said, and the name can be changed. */
function NameDialog({
  title,
  message,
  label,
  note,
  start = '',
  action,
  refuse,
  send,
  onCancel,
}: {
  title: string;
  message?: string;
  label: string;
  note?: string;
  /** The name the field holds at first, which is no name to send. */
  start?: string;
  action: string;
  /** Why a name isn't to be sent, where the page knows. */
  refuse?: (name: string) => string | null;
  /** Sends the name, and closes the dialog once it is taken. */
  send: (name: string) => Promise<void>;
  onCancel: () => void;
}) {
  const [name, setName] = useState(start);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const field = useRef<HTMLInputElement>(null);
  const headingId = useId();
  const messageId = useId();
  const fieldId = useId();
  const typed = name.trim();
  const unchanged = typed === '' || typed === start;

  async function save(event: FormEvent) {
    event.preventDefault();
    if (busy || unchanged) return;
    const refused = refuse?.(typed) ?? null;
    if (refused !== null) {
      setFailure(refused);
      field.current?.focus();
      return;
    }
    setBusy(true);
    setFailure(null);
    // The field has the focus back on a refusal only where the admin left it, or where it went with nothing.
    const unmoved = noteFocus();
    try {
      await send(typed);
    } catch (error) {
      setFailure(errorMessage(error));
      setBusy(false);
      if (unmoved()) field.current?.focus();
    }
  }

  return (
    <Modal
      className="confirm admin-dialog"
      labelledBy={headingId}
      describedBy={message === undefined ? undefined : messageId}
      initial={field}
      busy={busy}
      onCancel={() => !busy && onCancel()}
      onClose={onCancel}
    >
      <form onSubmit={(event) => void save(event)}>
        <h2 id={headingId} tabIndex={-1}>
          {title}
        </h2>
        {message !== undefined && <p id={messageId}>{message}</p>}
        <div className="admin-fields">
          <label htmlFor={fieldId}>{label}</label>
          <input
            id={fieldId}
            ref={field}
            value={name}
            required
            autoComplete="off"
            autoCapitalize={note === undefined ? undefined : 'off'}
            spellCheck={note === undefined ? undefined : false}
            aria-describedby={note === undefined ? undefined : `${fieldId}-note`}
            onChange={(event) => {
              setName(event.target.value);
              setFailure(null);
            }}
          />
          {note !== undefined && (
            <p id={`${fieldId}-note`} className="note">
              {note}
            </p>
          )}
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
            {action}
          </HeldButton>
        </div>
      </form>
    </Modal>
  );
}

/** "Delete the team Cuba Desk?", with what it holds, which goes with it. */
function DeleteDialog({ team, onDone, onCancel }: { team: AdminTeam; onDone: (message: string) => void; onCancel: () => void }) {
  const client = useQueryClient();
  return (
    <ClearingDialog
      counting={['admin', 'teamHoldings', team.id]}
      read={(signal) => teamHoldings(team.id, signal)}
      clear={(counted) => deleteTeam(client, counted)}
      emptyToo
      words={{
        title: words.deleteTitle(team.name),
        loading: words.deleteLoading,
        holds: words.deleteHolds(team.name),
        nothing: words.deleteNothing(team.name),
        message: words.deleteMessage,
        changed: words.deleteChanged,
        confirm: words.deleteConfirm,
      }}
      onDone={(records) => onDone(words.deleted(team.name, records))}
      onCancel={onCancel}
    />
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
