// The header's switcher (PLAN's S39a): a menu of the person's own space and their teams', whose button says, on every page,
// which they are in. Someone in no team has none. Each space is another page, so each of its items is a link, which opens in
// a tab of its own as any link does, to the page there that answers to this one (`samePageElsewhere`). Chosen, it opens once
// what was changed here is saved; what isn't keeps the page, and a line says so (useWayOut.ts).
import { useRouterState } from '@tanstack/react-router';
import { pageSpace } from '../api/base';
import type { TeamSpace } from '../api/spaces';
import { copy } from '../copy';
import { MenuButton } from './MenuButton';
import { addressIn, samePageElsewhere } from './space';
import { useWayOut } from './useWayOut';

const words = copy.spaces;

export function SpaceSwitcher({ here, teams }: { /** The team the page stands in, if any. */ here: TeamSpace | null; teams: TeamSpace[] }) {
  const page = useRouterState({ select: ({ location }) => samePageElsewhere(location.pathname, location.searchStr) });
  const { open, saving, kept } = useWayOut(words.kept);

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
      {kept && (
        <span className="error" role="alert">
          {words.kept}
        </span>
      )}
    </div>
  );
}
