// Where the page stands (PLAN's S39a): in the person's own space, or in a team's, which its address names and only the list of
// the person's teams makes theirs, so nothing of a team's is asked for or drawn before the list is read. A team that leaves
// the list while its page is open, the person removed from it or the team deleted, leaves the screen as it is, with what was
// being written on it, until they go to another page.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useRouterState } from '@tanstack/react-router';
import { useEffect, useEffectEvent, useState } from 'react';
import { pageSpace } from '../api/base';
import { onTeamGone } from '../api/client';
import { isTeamGone, spacesQuery, type TeamSpace } from '../api/spaces';
import { meQuery } from '../api/userData';

export type Standing =
  /** In one's own space. */
  | { kind: 'own' }
  /** At a team's address, while who is reading, and the teams they are in, are not yet known. */
  | { kind: 'waiting' }
  | { kind: 'team'; team: TeamSpace }
  /** Still on the page of a team that is theirs no longer. */
  | { kind: 'gone'; team: TeamSpace }
  /** At the address of a team that isn't theirs, or that doesn't exist. */
  | { kind: 'absent' }
  /** At a team's address, when what says whose it is could not be read. */
  | { kind: 'unread'; error: unknown };

/** The list of the teams the person is in, asked for once it is known that the server can have any. */
function useTeamList(entered: boolean) {
  const me = useQuery({ ...meQuery, enabled: entered });
  // A server with no sign-in has one user, and one that keeps no user data has no one's records: neither has teams.
  const hasTeams = me.data?.userData === true && me.data.auth !== 'none';
  const list = useQuery({ ...spacesQuery, enabled: entered && hasTeams });
  return { me, hasTeams, list };
}

/** Whether the person works in more spaces than their own, as far as this page knows: at a team's address they do. */
export function useInTeams(): boolean {
  const { list } = useTeamList(true);
  return pageSpace !== null || (list.data ?? []).length > 0;
}

/** Where the page stands, and the teams the person is in, once `entered`, with no sign-in to wait for. */
export function useStanding(entered: boolean): { standing: Standing; teams: TeamSpace[] } {
  const client = useQueryClient();
  const { me, hasTeams, list } = useTeamList(entered);
  const teams = entered && hasTeams ? list.data : undefined;
  const pathname = useRouterState({ select: (state) => state.location.pathname });

  // The team as the list last gave it, and the page on which it was found gone from it.
  const listed = pageSpace === null ? undefined : teams?.find((team) => team.id === pageSpace);
  const [known, setKnown] = useState<{ team: TeamSpace; goneAt: string | null } | null>(null);
  if (!entered) {
    // Signed out: whoever signs in next is not known to be in it.
    if (known) setKnown(null);
  } else if (listed) {
    if (known?.team !== listed || known.goneAt !== null) setKnown({ team: listed, goneAt: null });
  } else if (known && known.goneAt !== null) {
    // The page left, and what was written on it with it, no other page is the team's, nor that one gone back to in the app. One
    // the browser kept whole, and brings back, is as it was left, under the line that says the team is theirs no longer.
    if (known.goneAt !== pathname) setKnown(null);
  } else if (teams && known) {
    setKnown({ team: known.team, goneAt: pathname });
  }

  let standing: Standing;
  if (pageSpace === null) standing = { kind: 'own' };
  else if (!entered) standing = { kind: 'waiting' };
  else if (listed) standing = { kind: 'team', team: listed };
  else if (known && !teams) standing = { kind: 'team', team: known.team };
  else if (known && known.goneAt === pathname) standing = { kind: 'gone', team: known.team };
  else if (teams || (me.data && !hasTeams)) standing = { kind: 'absent' };
  else if (me.isError || list.isError) standing = { kind: 'unread', error: me.error ?? list.error };
  else standing = { kind: 'waiting' };

  // Any request the server refuses because the team is gone, a read or a change, has the list read again, which says so.
  const askAgain = useEffectEvent(() => {
    if (standing.kind === 'team') void client.invalidateQueries({ queryKey: spacesQuery.queryKey });
  });
  useEffect(() => onTeamGone(() => askAgain()), []);

  // And what the screen had read of the team stays on it, where a list asked again in the background would give way to the
  // refusal, and the words in a field with it. What follows a job gives way: its screen says the job can be followed no more.
  useEffect(
    () =>
      client.getQueryCache().subscribe((event) => {
        if (event.type !== 'updated' || event.action.type !== 'error' || !isTeamGone(event.action.error)) return;
        if (event.query.state.data !== undefined && !event.query.meta?.followsJob) event.query.setState({ status: 'success', error: null });
      }),
    [client],
  );

  return { standing, teams: teams ?? [] };
}
