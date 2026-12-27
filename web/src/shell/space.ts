// The space a screen stands in (PLAN's S39a; SPEC, Teams), for a screen that says whose something is or what may be done
// with it: null in one's own, where everything may be, and in a team's its id, its name and the person's role there, which
// the shell gives (standing.ts). A screen asks for its records as it does in one's own space, since api/base.ts sends each
// request to the space the page stands in.
import { createContext, useContext } from 'react';
import { basePath, pageSpace, spacePath } from '../api/base';
import { sayRolesNeededWith, sayTeamGoneWith } from '../api/client';
import { formDecode } from '../api/form';
import type { TeamSpace } from '../api/spaces';
import { copy } from '../copy';

export const SpaceContext = createContext<TeamSpace | null>(null);

/** The team whose space the screen stands in, with the person's role there; null in their own. */
export const useSpace = () => useContext(SpaceContext);

/** Words that say whose the space's records are: `own` in one's own space, and `team` in a team's, where they are every member's. */
export const whose = (own: string, team: string): string => (pageSpace === null ? own : team);

/** The team this page stands in, by the name it was last read by. */
let teamName: string | undefined;

export function rememberTeam(name: string): void {
  teamName = name;
}

// A request refused because the person is no longer in the team, or because their role there doesn't let them make it, says so
// by the team's name, wherever a page shows its refusals, where the server's own sentences know the team by its id alone.
sayTeamGoneWith(() => copy.spaces.refused(teamName));
sayRolesNeededWith(({ needed }) => (needed === 'manager' ? copy.spaces.managersOnly(teamName) : copy.spaces.viewersOnly(teamName)));

/** An id a space keeps a record by, wherever one is in an address. */
const recordId = /[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}/i;

/**
 * The page of another space that answers to the one at `pathname` with the query `searchStr`, by the router's path, which is
 * under the space's: the same page, for a page of the series, a list or a tool, without what names a record of this space,
 * since a record's id says nothing there, or, where an import kept it, names another record, and the name of a scope's
 * volumes is one the reader or a teammate gave them. A record's own page answers to the list it is in, and a project's,
 * which has none, to Research.
 */
export function samePageElsewhere(pathname: string, searchStr: string): string {
  const parts = pathname.replace(/^\/+/, '').split('/');
  const at = parts.findIndex((part) => recordId.test(part));
  if (at >= 0) return parts[0] === 'projects' ? 'research' : parts.slice(0, at).join('/');
  const kept = new URLSearchParams();
  for (const [name, values] of formDecode(searchStr)) {
    if (name !== 'scopeLabel' && !values.some((value) => recordId.test(value))) for (const value of values) kept.append(name, value);
  }
  const query = kept.toString();
  return parts.join('/') + (query ? `?${query}` : '');
}

/** The address of `page`, a path as `samePageElsewhere` gives it, in `space`, a team's id or null for one's own. */
export function addressIn(space: string | null, page: string, base: string = basePath): string {
  return spacePath(space, base) + page;
}
