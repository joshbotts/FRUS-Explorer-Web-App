// The team a page stands in, as its members see it (PLAN's S39c; SPEC, Teams): who is in it and in what role, which each of
// them reads; what its managers alone do, who add someone, give a member another role and take one out, and erase all that the
// team keeps; and leaving it, which is each member's own. Nothing here is asked from one's own space, which has no members.
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { type AdminTeamMember, type ResearchHoldings, teamsChanged, userSegment } from './admin';
import { pageSpace } from './base';
import { getJSON } from './client';
import { retryServerFaults } from './endpoints';
import type { ManagerClient } from './roles';
import { type SpaceRole, spacesQuery } from './spaces';
import { change, runTeam } from './userData';

/** A member of the team: their name on the server, the name they show, and their role. */
export type TeamMember = AdminTeamMember;

/** `GET /api/v1/spaces/{spaceId}`: the team, with the reader's own role in it, and its members, by name. */
export interface Team {
  id: string;
  name: string;
  kind: string;
  role: SpaceRole;
  members: TeamMember[];
}

export const teamQuery = queryOptions({
  queryKey: ['team'],
  queryFn: ({ signal }) => getJSON<Team>(`/api/v1/spaces/${pageSpace}`, undefined, signal),
  staleTime: 0,
  retry: retryServerFaults,
});

/** Gives `member` the role in the team, someone new to it or in it already; the answer is the team with them in it. */
export async function setMember(client: ManagerClient, member: string, role: SpaceRole): Promise<Team | null> {
  const team = await runTeam<Team>(client, 'POST', '/api/v1/me/members', { member, role });
  if (team) {
    client.setQueryData(teamQuery.queryKey, team);
    // The reader's own role, which the whole page goes by, at once.
    client.setQueryData(spacesQuery.queryKey, (teams) => teams?.map((each) => (each.id === team.id && each.role !== team.role ? { ...each, role: team.role } : each)));
  }
  teamsChanged(client);
  return team;
}

/** Takes `member` out of the team; what they added to it stays. */
export async function removeMember(client: ManagerClient, member: string): Promise<void> {
  await runTeam(client, 'DELETE', `/api/v1/me/members/${userSegment(member)}`);
  client.setQueryData(teamQuery.queryKey, (team) => team && { ...team, members: team.members.filter(({ id }) => id !== member) });
  teamsChanged(client);
}

let left = false;

/** Whether the reader has left the team on this page, and wasn't taken out of it. */
export const hasLeft = () => left;

/** Leaves the team, whose page then shows nothing more of it (`shell/TeamPages.tsx`), from the server's answer on. */
export async function leaveTeam(client: QueryClient): Promise<void> {
  await change(client, 'POST', '/api/v1/me/leave');
  left = true;
  client.setQueryData(spacesQuery.queryKey, (teams) => teams?.filter(({ id }) => id !== pageSpace));
  teamsChanged(client);
}

/** What the team holds, read when its erasure is asked for, never kept. */
export function heldByTeam(signal?: AbortSignal): Promise<ResearchHoldings> {
  return getJSON<ResearchHoldings>('/api/v1/me/holdings', undefined, signal);
}

/** Erases all that the team keeps, if it still holds what `counted` says; the answer is what was erased. */
export async function eraseTeam(client: ManagerClient, counted: ResearchHoldings): Promise<ResearchHoldings | null> {
  const expected = Object.fromEntries(counted.holdings.map((holding) => [holding.table, holding.count]));
  const erased = await runTeam<ResearchHoldings>(client, 'POST', '/api/v1/me/holdings/erase', { expected });
  // Any screen may have shown some of it.
  void client.invalidateQueries();
  return erased;
}
