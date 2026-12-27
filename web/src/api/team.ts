// The team a page stands in, as its members see it (PLAN's S39c; SPEC, Teams): who is in it and in what role, which each of
// them reads; what its managers alone do, who add someone, give a member another role and take one out, and erase all that the
// team keeps; and leaving it, which is each member's own. Nothing here is asked from one's own space, which has no members.
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { type AdminTeamMember, type ResearchHoldings, teamsChanged, userSegment } from './admin';
import { pageSpace } from './base';
import { getJSON } from './client';
import { retryServerFaults } from './endpoints';
import type { ManagerClient } from './roles';
import { isTeamGone, type SpaceRole, spacesQuery } from './spaces';
import { change, meQuery, runTeam } from './userData';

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
  // Read again while it is in view, as the list of teams is (shell/standing.ts): others change it too.
  refetchInterval: 60_000,
  retry: retryServerFaults,
});

/**
 * What `ask` gives, a change of who is in the team or in what role. One the server refuses has the members read again, since it may
 * be that they are no longer as the page shows them; but not where the team is the reader's no longer, whose page has none.
 */
async function changing<Answer>(client: QueryClient, ask: () => Promise<Answer>): Promise<Answer> {
  try {
    return await ask();
  } catch (error) {
    if (!isTeamGone(error)) teamsChanged(client);
    throw error;
  }
}

/**
 * Gives `member` the role in the team; the answer is the team with them in it. `shown` is what the page shows of them, the role
 * they have, or `none` for someone new to the team, and the server changes nothing where that no longer holds: another manager may
 * have taken them out of the team since, or added them, or given them another role.
 */
export async function setMember(client: ManagerClient, member: string, role: SpaceRole, shown: SpaceRole | 'none'): Promise<Team | null> {
  const team = await changing(client, () => runTeam<Team>(client, 'POST', '/api/v1/me/members', { member, role, held: shown }));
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
  await changing(client, () => runTeam(client, 'DELETE', `/api/v1/me/members/${userSegment(member)}`));
  client.setQueryData(teamQuery.queryKey, (team) => team && { ...team, members: team.members.filter(({ id }) => id !== member) });
  teamsChanged(client);
}

/** Who has left the team on this page, by the name the server has them under. */
let leaver: string | undefined;
const reader = (client: QueryClient) => client.getQueryData(meQuery.queryKey)?.userId;

/** Whether the reader has left the team on this page, and wasn't taken out of it. */
export const hasLeft = (client: QueryClient) => leaver !== undefined && leaver === reader(client);

/** Leaves the team, whose page then shows nothing more of it (`shell/TeamPages.tsx`), from the server's answer on. */
export async function leaveTeam(client: QueryClient): Promise<void> {
  await changing(client, () => change(client, 'POST', '/api/v1/me/leave'));
  leaver = reader(client);
  client.setQueryData(spacesQuery.queryKey, (teams) => teams?.filter(({ id }) => id !== pageSpace));
  // The list of teams alone: the team would refuse to say who is in it.
  void client.invalidateQueries({ queryKey: spacesQuery.queryKey });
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
