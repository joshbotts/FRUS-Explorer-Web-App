// A person's role, chosen from a menu and set by the button beside it: an account's on the server (Administration ▸ Users), and a
// member's in a team (Settings ▸ Members). The choice alone changes nothing, since a menu's value changes at each arrow key.
import { useRef, useState } from 'react';
import { copy } from '../copy';
import { focusAfterRequest } from './focus';
import { HeldButton } from './HeldButton';
import { closeAtOnce } from './Modal';

const words = copy.admin.users;

export function RoleChoice<Role extends string>({
  roles,
  names,
  role,
  person,
  onSet,
}: {
  roles: readonly Role[];
  names: Record<Role, string>;
  /** The role they have, as the list gives it. */
  role: Role;
  /** Whose it is, for the names of the menu and the button. */
  person: string;
  /** Sends the role chosen, and says what came of it, a refusal too; the list holds the role they then have once this is done. */
  onSet: (role: Role) => Promise<void>;
}) {
  const [chosen, setChosen] = useState<Role | null>(null);
  const [busy, setBusy] = useState(false);
  // Someone else has given them another role: what was chosen was chosen over the one the menu showed then.
  const [shown, setShown] = useState(role);
  if (shown !== role) {
    setShown(role);
    setChosen(null);
  }
  const area = useRef<HTMLSpanElement>(null);
  const button = useRef<HTMLButtonElement>(null);

  async function apply() {
    if (busy || chosen === null || chosen === role) return;
    setBusy(true);
    await onSet(chosen);
    closeAtOnce(() => {
      setChosen(null);
      setBusy(false);
    });
    focusAfterRequest(area.current, button.current);
  }

  return (
    <span ref={area} className="role-choice">
      <select aria-label={words.roleA11y(person)} value={chosen ?? role} onChange={(event) => setChosen(event.target.value as Role)}>
        {roles.map((each) => (
          <option key={each} value={each}>
            {names[each]}
          </option>
        ))}
      </select>{' '}
      <HeldButton ref={button} type="button" aria-label={words.setRoleA11y(person)} off={busy || chosen === null || chosen === role} onClick={() => void apply()}>
        {words.setRole}
      </HeldButton>
    </span>
  );
}
