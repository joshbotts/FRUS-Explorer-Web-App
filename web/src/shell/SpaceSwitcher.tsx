// The header's switcher (PLAN's S39a): a menu of the person's own space and their teams', whose button says, on every page,
// which they are in. Someone in no team has none. Each space is another page, so each of its items is a link, which opens in
// a tab of its own as any link does, to the page there that answers to this one (`samePageElsewhere`). Chosen, it opens once
// what was changed here is saved (leaving.ts); what isn't keeps the page, and a line says so for as long as there is any, or
// until the reader goes to another page.
import { useRouter, useRouterState } from '@tanstack/react-router';
import { useEffect, useState } from 'react';
import { pageSpace } from '../api/base';
import { nothingUnderWay, onTaken, refusals } from '../api/changes';
import type { TeamSpace } from '../api/spaces';
import { copy } from '../copy';
import { announce } from './announce';
import { dialogOpen, leaveFor, unfinishedHere } from './leaving';
import { MenuButton } from './MenuButton';
import { addressIn, samePageElsewhere } from './space';

const words = copy.spaces;

/** How long a switch waits for what is under way before it says that it does, in milliseconds. */
const slow = 500;
/** How often the line that says something isn't finished looks whether that is so still, in milliseconds. */
const looking = 250;

export function SpaceSwitcher({ here, teams }: { /** The team the page stands in, if any. */ here: TeamSpace | null; teams: TeamSpace[] }) {
  const router = useRouter();
  const page = useRouterState({ select: ({ location }) => samePageElsewhere(location.pathname, location.searchStr) });
  const pathname = useRouterState({ select: ({ location }) => location.pathname });
  const [saving, setSaving] = useState(false);
  /** The page that stayed, while a line says so, and whether it was for a refusal that nothing on it holds, as a field would. */
  const [kept, setKept] = useState<{ page: string; refused: boolean } | null>(null);
  if (kept !== null && kept.page !== pathname) setKept(null);
  // The line goes once nothing is on its way or unfinished on the page, and once something is taken since such a refusal.
  useEffect(() => {
    if (kept === null) return;
    let { refused } = kept;
    const untold = onTaken(() => {
      refused = false;
    });
    const timer = setInterval(() => {
      if (!refused && nothingUnderWay() && !unfinishedHere()) setKept(null);
    }, looking);
    return () => {
      untold();
      clearInterval(timer);
    };
  }, [kept]);

  async function open(address: string) {
    const before = refusals();
    setKept(null);
    const saying = setTimeout(() => setSaving(true), slow);
    // Chosen while the line says what isn't saved, it goes without that.
    const left = await leaveFor(address, kept !== null);
    clearTimeout(saying);
    setSaving(false);
    if (left) return;
    setKept({ page: router.state.location.pathname, refused: refusals() !== before && !unfinishedHere() });
    // The header, and the line in it, are not read while a dialog is open.
    if (dialogOpen()) announce(words.kept);
  }

  const name = pageSpace === null ? words.own : here ? words.team(here.name) : words.choose;
  const spaces = [{ id: null, name: words.own, role: undefined }, ...teams.map((team) => ({ ...team, role: words.roles[team.role] }))];
  return (
    <div className="space-switcher">
      <MenuButton
        label={name}
        entries={spaces.map((space) => {
          const href = addressIn(space.id, page);
          const chosen = space.id === pageSpace;
          return {
            kind: 'item',
            label: space.name,
            detail: space.role,
            href,
            chosen,
            // The space the page stands in is here already.
            onSelect: () => void (chosen || open(href)),
          };
        })}
      >
        <span className="space-name">{name}</span> <span aria-hidden="true">▾</span>
      </MenuButton>
      {/* In the page from the first, so that what it comes to say is heard. */}
      <span role="status">{saving && words.saving}</span>
      {kept !== null && (
        <span className="error" role="alert">
          {words.kept}
        </span>
      )}
    </div>
  );
}
