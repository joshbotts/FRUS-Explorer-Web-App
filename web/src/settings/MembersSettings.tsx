// Settings ▸ Members (PLAN's S39c), the web's own pane, in a team's space alone: who is in the team and in what role, which every
// member sees. Its managers add someone there, set a member's role and take one out, after a question; and any member can leave,
// after one. A team always has a manager, so its only one has neither another role to choose nor a way out, and is told why. What
// each change did is said in a status line, and a refusal in an alert, both always on the page; a change of the reader's own role
// is said over every screen, which it changes (TeamPages.tsx), and their leaving in place of them. The list is read again after a
// refusal, for another manager may have changed it, and every minute. What else a manager does for the team, the export and the
// import of its research and its erasure, is in Settings ▸ Data, to which a line leads.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Link } from '@tanstack/react-router';
import { type FormEvent, useEffect, useEffectEvent, useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import type { ManagerClient } from '../api/roles';
import type { SpaceRole } from '../api/spaces';
import { leaveTeam, removeMember, setMember, type Team, type TeamMember, teamQuery } from '../api/team';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { focusAfterRequest, useKeptFocus } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { HeldButton } from '../shell/HeldButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useManagerClient, useRole } from '../shell/role';
import { RoleChoice } from '../shell/RoleChoice';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { SettingsPanes } from './SettingsPanes';

const words = copy.members;
const roles: SpaceRole[] = ['viewer', 'editor', 'manager'];

type Feedback = { kind: 'done' | 'failed'; message: string } | null;

/** A member as the lists name them. */
const named = (member: TeamMember) => copy.admin.teams.named(member.displayName, member.id);
/** Whether they are a manager who can sign in, as the server counts the managers a team always has one of. */
const runsIt = ({ role, cannotSignIn }: TeamMember) => role === 'manager' && !cannotSignIn;

export function MembersSettingsScreen() {
  const me = useQuery(meQuery);
  const team = useQuery(teamQuery);
  const manager = useManagerClient();
  const role = useRole();
  const [feedback, setFeedback] = useState<Feedback>(null);
  useDocumentTitle(words.title);
  useHeadingReady(!team.isPending);
  // The reader's own role, once it has changed, is in the list too.
  const follow = useEffectEvent(() => {
    if (team.data && team.data.role !== role) void team.refetch();
  });
  useEffect(() => follow(), [role]);

  let body;
  if (!team.data || !me.data) {
    const error = team.error ?? me.error;
    body = error ? (
      <p className="error" role="alert">
        {errorMessage(error)}
      </p>
    ) : (
      <p role="status">{words.loading}</p>
    );
  } else {
    const { members } = team.data;
    const reader = me.data.userId;
    const others = members.filter(({ id }) => id !== reader);
    const isOnly = members.length > others.length && !others.some(runsIt) && members.some((member) => member.id === reader && runsIt(member));
    body = (
      <>
        <p className="note">{words.roles}</p>
        {team.isError && (
          <p className="error" role="alert">
            {errorMessage(team.error)}
          </p>
        )}
        {/* Always on the page, so that each new line is announced as it comes. */}
        <div className="admin-feedback">
          <p role="status">{feedback?.kind === 'done' ? feedback.message : ''}</p>
          <p className="error" role="alert">
            {feedback?.kind === 'failed' ? feedback.message : ''}
          </p>
        </div>
        <MemberTable team={team.data} reader={reader} isOnly={isOnly} manager={manager} onFeedback={setFeedback} />
        {manager && <AddMember members={members} auth={me.data.auth} manager={manager} onFeedback={setFeedback} />}
        {manager && (
          <p>
            {words.data} <Link to="/settings/data">{words.toData}</Link>.
          </p>
        )}
        <LeaveTeam name={team.data.name} isOnly={isOnly} others={others.some((member) => member.role === 'manager')} />
      </>
    );
  }

  return (
    <div className="settings">
      <SettingsPanes />
      <section className="settings-pane">
        <h1 tabIndex={-1} data-loading={team.isPending ? 'true' : undefined}>
          {words.title}
        </h1>
        {body}
      </section>
    </div>
  );
}

/** The members, each with their role, which a manager sets there, and with Remove…; but not the reader themself, who leaves. */
function MemberTable({
  team,
  reader,
  isOnly,
  manager,
  onFeedback,
}: {
  team: Team;
  /** The reader, by the name the server has them under, and whether they are the team's only manager. */
  reader: string;
  isOnly: boolean;
  manager: ManagerClient | null;
  onFeedback: (feedback: Feedback) => void;
}) {
  const [removing, setRemoving] = useState<TeamMember | null>(null);
  const area = useRef<HTMLDivElement>(null);
  // A row that goes by itself, another manager having taken the member out, leaves the focus to the list.
  useKeptFocus(
    area,
    () => null,
    () => area.current,
  );

  async function set(client: ManagerClient, member: TeamMember, role: SpaceRole) {
    onFeedback(null);
    try {
      await setMember(client, member.id, role, member.role);
      // Of the reader's own, the page itself says so.
      if (member.id !== reader) onFeedback({ kind: 'done', message: words.roleSet(named(member), words.asRole[role]) });
    } catch (error) {
      onFeedback({ kind: 'failed', message: errorMessage(error) });
    }
  }

  /** Closes the question, and sends focus back to the button that asked it; or, once its row has gone, to the list. */
  function close(member: TeamMember, gone = false) {
    closeAtOnce(() => setRemoving(null));
    const opener = gone ? null : area.current?.querySelector<HTMLButtonElement>(`button[data-member="${CSS.escape(member.id)}"]`);
    (opener ?? area.current)?.focus();
  }

  return (
    // A region a keyboard can scroll, where the table is wider than the pane, which keeps the focus when a row goes.
    <div ref={area} className="admin-table" role="region" aria-label={words.caption(team.name)} tabIndex={0}>
      <table>
        <caption>{words.caption(team.name)}</caption>
        <thead>
          <tr>
            <th scope="col">{words.name}</th>
            <th scope="col">{words.role}</th>
            {manager && <th scope="col">{words.actions}</th>}
          </tr>
        </thead>
        <tbody>
          {team.members.map((member) => (
            <tr key={member.id}>
              <th scope="row">{member.id === reader ? words.you(named(member)) : member.cannotSignIn ? words.cannotSignIn(named(member)) : named(member)}</th>
              <td>
                {manager && !(isOnly && member.id === reader) ? (
                  <RoleChoice
                    roles={roles}
                    names={copy.spaces.roles}
                    role={member.role}
                    person={named(member)}
                    onSet={(role) => set(manager, member, role)}
                  />
                ) : (
                  copy.spaces.roles[member.role]
                )}
              </td>
              {manager && (
                <td>
                  {member.id !== reader && (
                    <button
                      type="button"
                      className="destructive"
                      data-member={member.id}
                      aria-label={words.removeA11y(named(member))}
                      onClick={() => setRemoving(member)}
                    >
                      {words.remove}
                    </button>
                  )}
                </td>
              )}
            </tr>
          ))}
        </tbody>
      </table>
      {removing && manager && (
        <Question
          title={words.removeTitle(named(removing), team.name)}
          message={words.removeMessage}
          action={words.removeConfirm}
          act={async () => {
            // Refused for a role another manager has given them, it says so, and the list has it by the next press.
            await removeMember(manager, removing.id, (team.members.find(({ id }) => id === removing.id) ?? removing).role);
            onFeedback({ kind: 'done', message: words.removed(named(removing), team.name) });
            close(removing, true);
          }}
          onCancel={() => close(removing)}
        />
      )}
    </div>
  );
}

/** Add a Member: someone's name and their role, sent with Add Member; the server makes them a user behind a proxy if it holds none of the name. */
function AddMember({
  members,
  auth,
  manager,
  onFeedback,
}: {
  members: TeamMember[];
  auth: string;
  manager: ManagerClient;
  onFeedback: (feedback: Feedback) => void;
}) {
  const [name, setName] = useState('');
  const [role, setRole] = useState<SpaceRole>('viewer');
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const area = useRef<HTMLElement>(null);
  const field = useRef<HTMLInputElement>(null);
  const headingId = useId();
  const fieldsId = useId();

  async function add(event: FormEvent) {
    event.preventDefault();
    const typed = name.trim();
    if (busy || typed === '') return;
    onFeedback(null);
    // The list is where their role is set. The server refuses one whom another manager has added since it was read.
    const already = members.find(({ id }) => id === typed);
    if (already) {
      setFailure(words.already(named(already)));
      field.current?.focus();
      return;
    }
    setBusy(true);
    setFailure(null);
    try {
      const team = await setMember(manager, typed, role, 'none');
      const added = team?.members.find(({ id }) => id === typed);
      // Ready for the next, unless it was begun meanwhile.
      if (field.current?.value.trim() === typed) {
        setName('');
        setRole('viewer');
      }
      onFeedback({ kind: 'done', message: words.added(added ? named(added) : typed, words.asRole[role]) });
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setBusy(false);
      focusAfterRequest(area.current, field.current);
    }
  }

  return (
    <section ref={area} className="admin-add" aria-labelledby={headingId}>
      <h2 id={headingId}>{words.add}</h2>
      <form onSubmit={(event) => void add(event)}>
        <div className="admin-fields">
          <label htmlFor={`${fieldsId}-name`}>{words.name}</label>
          <input
            id={`${fieldsId}-name`}
            ref={field}
            value={name}
            required
            autoComplete="off"
            autoCapitalize="off"
            spellCheck={false}
            aria-describedby={`${fieldsId}-note`}
            data-unsaved={name.trim() !== ''}
            onChange={(event) => {
              setName(event.target.value);
              setFailure(null);
            }}
          />
          <p id={`${fieldsId}-note`} className="note">
            {auth === 'header' ? words.addHeader : words.addLocal}
          </p>
          <label htmlFor={`${fieldsId}-role`}>{words.role}</label>
          <select id={`${fieldsId}-role`} value={role} onChange={(event) => setRole(event.target.value as SpaceRole)}>
            {roles.map((each) => (
              <option key={each} value={each}>
                {copy.spaces.roles[each]}
              </option>
            ))}
          </select>
        </div>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <HeldButton type="submit" off={busy}>
            {words.addAction}
          </HeldButton>
        </div>
      </form>
    </section>
  );
}

/** Leave the Team, after a question; or, for its only manager, or the only one of several (`others`) who can sign in, why there is no leaving. */
function LeaveTeam({ name, isOnly, others }: { name: string; isOnly: boolean; others: boolean }) {
  const client = useQueryClient();
  const [asking, setAsking] = useState(false);
  const button = useRef<HTMLButtonElement>(null);
  const heading = useRef<HTMLHeadingElement>(null);
  const headingId = useId();
  return (
    <section className="admin-add" aria-labelledby={headingId}>
      <h2 ref={heading} id={headingId} tabIndex={-1}>
        {words.leave}
      </h2>
      {isOnly ? (
        <p>{words.onlyManager(others)}</p>
      ) : (
        <>
          <p>{words.leaveLead}</p>
          <button ref={button} type="button" aria-label={words.leaveA11y(name)} onClick={() => setAsking(true)}>
            {words.leaveAction}
          </button>
        </>
      )}
      {asking && (
        <Question
          title={words.leaveTitle(name)}
          message={words.leaveMessage}
          action={words.leaveConfirm}
          // The page has nothing more of the team's from then on, this question with it.
          act={() => leaveTeam(client)}
          onCancel={() => {
            closeAtOnce(() => setAsking(false));
            // The button has gone where a refusal had the members read again, and the reader is their only manager.
            (button.current ?? heading.current)?.focus();
          }}
        />
      )}
    </section>
  );
}

/** A question before a member goes, with its button and Cancel, which wait for the answer; a refusal is said in it. */
function Question({ title, message, action, act, onCancel }: { title: string; message: string; action: string; act: () => Promise<void>; onCancel: () => void }) {
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const cancel = useRef<HTMLButtonElement>(null);
  const headingId = useId();
  const messageId = useId();

  async function goOn() {
    if (busy) return;
    setBusy(true);
    setFailure(null);
    try {
      await act();
    } catch (error) {
      setFailure(errorMessage(error));
      setBusy(false);
    }
  }

  return (
    <Modal className="confirm" role="alertdialog" labelledBy={headingId} describedBy={messageId} initial={cancel} busy={busy} onCancel={() => !busy && onCancel()} onClose={onCancel}>
      <h2 id={headingId} tabIndex={-1}>
        {title}
      </h2>
      <p id={messageId}>{message}</p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={cancel} type="button" aria-disabled={busy} onClick={() => !busy && onCancel()}>
          {copy.admin.cancel}
        </button>
        <button type="button" className="destructive" aria-disabled={busy} onClick={() => void goOn()}>
          {action}
        </button>
      </div>
    </Modal>
  );
}
