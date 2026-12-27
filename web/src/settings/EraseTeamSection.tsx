// Settings ▸ Data's erasure of all that a team keeps (PLAN's S39c), which its managers alone may do, after the export and the
// import, which are theirs too: Erase Research… asks first, naming what the team holds as Administration ▸ Users does of a
// user's, and the server erases it only while that is still what it holds. The team, its members and their roles stay, and so do
// each member's own history and settings, which are not the team's.
import { useRef, useState } from 'react';
import type { ManagerClient } from '../api/roles';
import type { TeamSpace } from '../api/spaces';
import { eraseTeam, heldByTeam } from '../api/team';
import { copy } from '../copy';
import { ClearingDialog } from '../shell/ClearingDialog';
import { closeAtOnce } from '../shell/Modal';
import { forgetWords } from '../shell/unsaved';

const words = copy.spaces;

export function EraseTeamSection({ manager, team }: { manager: ManagerClient; team: TeamSpace }) {
  const [asking, setAsking] = useState(false);
  const [done, setDone] = useState('');
  const button = useRef<HTMLButtonElement>(null);

  function close() {
    closeAtOnce(() => setAsking(false));
    button.current?.focus();
  }

  return (
    <section aria-labelledby="erase-team">
      <h2 id="erase-team">{words.erase}</h2>
      <p>{words.eraseLead}</p>
      <button
        ref={button}
        type="button"
        className="destructive"
        onClick={() => {
          setDone('');
          setAsking(true);
        }}
      >
        {words.eraseAction}
      </button>
      {/* Always on the page, so that what it comes to say is announced. */}
      <p role="status">{done}</p>
      {asking && (
        <ClearingDialog
          counting={['teamHoldings']}
          read={heldByTeam}
          clear={(counted) => eraseTeam(manager, counted)}
          words={{
            title: words.eraseTitle(team.name),
            loading: copy.admin.teams.deleteLoading,
            holds: copy.admin.teams.deleteHolds(team.name),
            nothing: copy.admin.teams.deleteNothing(team.name),
            message: words.eraseMessage,
            changed: words.eraseChanged,
            confirm: copy.admin.users.eraseConfirm,
          }}
          onDone={(records) => {
            // What was typed in any of it, and wasn't saved, goes with it.
            forgetWords();
            setDone(words.erased(team.name, records));
            close();
          }}
          onCancel={close}
        />
      )}
    </section>
  );
}
