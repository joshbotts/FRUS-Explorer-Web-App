// Where the page stands (PLAN's S39a): in the person's own space, or in a team's, which its address names and only the list of
// the person's teams makes theirs, so nothing of a team's is asked for or drawn before the list is read. A team that leaves
// the list while its page is open, the person removed from it or the team deleted, takes everything of its own off the page
// (S39c), which says so and keeps what they were writing, at whatever address of the team's, for as long as it is open.
import { focusManager, type QueryClient, type QueryKey, useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect, useEffectEvent, useState } from 'react';
import { pageSpace } from '../api/base';
import { onRoleNeeded, onTeamGone } from '../api/client';
import { hasAccounts, someoneElseReads } from '../api/reader';
import { isTeamGone, spacesQuery, type TeamSpace } from '../api/spaces';
import { meQuery } from '../api/userData';
import { stillTheReader } from './leaving';
import { forgetWords } from './unsaved';

export type Standing =
  /** In one's own space. */
  | { kind: 'own' }
  /** At a team's address, while who is reading, and the teams they are in, are not yet known. */
  | { kind: 'waiting' }
  | { kind: 'team'; team: TeamSpace }
  /** On a page of a team that was theirs as it was opened, and is no longer. */
  | { kind: 'gone'; team: TeamSpace }
  /** At the address of a team that isn't theirs, or that doesn't exist. */
  | { kind: 'absent' }
  /** At a team's address, when what says whose it is could not be read. */
  | { kind: 'unread'; error: unknown };

/** How often a page in view that shows what a team has asks whether its reader is still in the team, and in what role, in milliseconds. */
const askingAgain = 60_000;

/**
 * Has what the page reads of its reader's own, as the list of their teams and their inbox (S39b), read again; but not once someone
 * else is at the browser, which behind a proxy is asked first: one that passes on nothing of whose page asks would have theirs
 * given, and the page would let go of its reader's teams, and show another's inbox (S39a's follow-up).
 */
export async function askAgainFor(client: QueryClient, ...own: QueryKey[]): Promise<void> {
  if (someoneElseReads() || !(hasAccounts() || (await stillTheReader()))) return;
  await Promise.all(own.map((queryKey) => client.invalidateQueries({ queryKey })));
}

const askAgainForTeams = (client: QueryClient) => askAgainFor(client, spacesQuery.queryKey);

/** Has it so again and again, while the page is in view, for as long as it is `followed`. */
export function useAskedAgainFor(own: QueryKey, followed = true): void {
  const client = useQueryClient();
  useEffect(() => {
    if (!followed) return;
    const timer = setInterval(() => {
      if (focusManager.isFocused()) void askAgainFor(client, own);
    }, askingAgain);
    return () => clearInterval(timer);
  }, [client, own, followed]);
}

/** The list of the teams the person is in, asked for once it is known that the server can have any; `followed`, again and again. */
function useTeamList(entered: boolean, followed = false) {
  const me = useQuery({ ...meQuery, enabled: entered });
  // A server with no sign-in has one user, and one that keeps no user data has no one's records: neither has teams.
  const hasTeams = me.data?.userData === true && me.data.auth !== 'none';
  const list = useQuery({ ...spacesQuery, enabled: entered && hasTeams });
  useAskedAgainFor(spacesQuery.queryKey, entered && hasTeams && followed);
  return { me, hasTeams, list };
}

/**
 * Has a page of the reader's own space ask, as a team's page does, whether they are still in their teams, where it `hasShown`
 * anything of one that they are in (S39c), which is to go from it once they aren't: again and again in view, and at once on a
 * page whose list of their teams is a minute old. The list goes out of date here as it does elsewhere: a query has the options it
 * was last given by any that reads it, and a page the browser kept whole reads again whatever goes out of date (leaving.ts).
 */
export function useTeamsAskedAgain(hasShown: boolean): void {
  useQuery({ ...spacesQuery, enabled: hasShown });
  useAskedAgainFor(spacesQuery.queryKey, hasShown);
}

/** Whether the person works in more spaces than their own, as far as this page knows: at a team's address they do. */
export function useInTeams(): boolean {
  const { list } = useTeamList(true);
  return pageSpace !== null || (list.data ?? []).length > 0;
}

/** Where the page stands, and the teams the person is in, once `entered`, with no sign-in to wait for. */
export function useStanding(entered: boolean): { standing: Standing; teams: TeamSpace[] } {
  const client = useQueryClient();
  // The team as the list last gave it, and whether it has been found gone from the list.
  const [known, setKnown] = useState<{ team: TeamSpace; gone: boolean } | null>(null);
  const { me, hasTeams, list } = useTeamList(entered, known?.gone === false);
  const teams = entered && hasTeams ? list.data : undefined;
  const listed = pageSpace === null ? undefined : teams?.find((team) => team.id === pageSpace);
  if (!entered) {
    // Signed out: whoever signs in next is not known to be in it.
    if (known) setKnown(null);
  } else if (known?.gone) {
    // Added to it again, they have it in a page opened anew, which the switcher leads to: this one holds what they were writing.
  } else if (listed) {
    if (known?.team !== listed) setKnown({ team: listed, gone: false });
  } else if (teams && known) {
    setKnown({ team: known.team, gone: true });
  }

  let standing: Standing;
  if (pageSpace === null) standing = { kind: 'own' };
  else if (!entered) standing = { kind: 'waiting' };
  else if (known?.gone) standing = { kind: 'gone', team: known.team };
  else if (listed) standing = { kind: 'team', team: listed };
  else if (known && !teams) standing = { kind: 'team', team: known.team };
  else if (teams || (me.data && !hasTeams)) standing = { kind: 'absent' };
  else if (me.isError || list.isError) standing = { kind: 'unread', error: me.error ?? list.error };
  else standing = { kind: 'waiting' };

  // What was typed here and is still to be saved is its writer's alone to be shown.
  useEffect(() => {
    if (!entered) forgetWords();
  }, [entered]);

  // Any request the server refuses because the team is gone, or because the person's role there has changed, a read or a change,
  // has the list read again, which says so.
  const askAgain = useEffectEvent(() => {
    if (standing.kind === 'team') void askAgainForTeams(client);
  });
  useEffect(() => onTeamGone(() => askAgain()), []);
  useEffect(() => onRoleNeeded(() => askAgain()), []);

  // Until the list has said that the team is gone, what the screen had read of it stays, where a list asked again in the
  // background would give way to the refusal, and with it the words in a field, which the page is to keep. What follows a job
  // gives way: its screen says the job can be followed no more.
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
