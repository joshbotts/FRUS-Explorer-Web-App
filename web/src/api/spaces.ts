// The spaces a person works in (PLAN's S39a; SPEC, Teams): their own, at the app's own addresses, and the teams they are in,
// each at an address of its own (api/base.ts), which GET /api/v1/me/spaces lists with the person's role there. Someone in no
// team has an empty list, and sees nothing of any of this.
import { queryOptions } from '@tanstack/react-query';
import { pageSpace } from './base';
import { ApiError, getJSON } from './client';
import { retryServerFaults } from './endpoints';
import { rememberTeam } from '../shell/space';

/** What a member may do in a team: a viewer reads, an editor also adds, changes and deletes, and a manager also runs it. */
export type SpaceRole = 'viewer' | 'editor' | 'manager';

/** A team the person is in, by name. */
export interface TeamSpace {
  id: string;
  name: string;
  kind: string;
  role: SpaceRole;
}

/** Where the server lists them, and its answer. */
export const spacesPath = '/api/v1/me/spaces';
export interface SpacesAnswer {
  spaces: TeamSpace[];
}

/** The teams in the server's answer, with the page's own, if the person is in it, remembered by its name. */
export function teamsIn({ spaces }: SpacesAnswer): TeamSpace[] {
  const teams = spaces.filter((space) => space.kind === 'team');
  const here = teams.find((team) => team.id === pageSpace);
  if (here) rememberTeam(here.name);
  return teams;
}

/** The teams the person is in, by name; asked again when the window is come back to a minute later, as one may be joined or left. */
export const spacesQuery = queryOptions({
  queryKey: ['spaces'],
  queryFn: async ({ signal }) => teamsIn(await getJSON<SpacesAnswer>(spacesPath, undefined, signal)),
  staleTime: 60_000,
  retry: retryServerFaults,
});

/** Whether the server refused a request into a team because the person is in it no longer, or it was deleted. */
export function isTeamGone(error: unknown): boolean {
  return pageSpace !== null && error instanceof ApiError && error.code === 'SPACE_NOT_FOUND';
}
