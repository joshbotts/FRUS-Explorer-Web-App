// The screen, where the page stands (PLAN's S39a): the router's, in the space's name; and what the page says in its place, or
// over it, at the address of a team that isn't the reader's, that is theirs no longer, or that may be theirs, the list of
// their teams not read, each with the way to the reader's own space. That is a plain link, since the browser loads another
// space's page: what the team no longer saves would keep the switcher's.
import { useQueryClient } from '@tanstack/react-query';
import { Outlet, useRouterState } from '@tanstack/react-router';
import { errorMessage } from '../api/client';
import { spacesQuery, type TeamSpace } from '../api/spaces';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { addressIn, samePageElsewhere, type ScreenSpace, SpaceContext } from './space';
import type { Standing } from './standing';
import { useDocumentTitle } from './useDocumentTitle';

const words = copy.spaces;

/** The way to one's own space, to the page there that answers to this one. */
function ToOwnSpace() {
  const page = useRouterState({ select: ({ location }) => samePageElsewhere(location.pathname, location.searchStr) });
  return <a href={addressIn(null, page)}>{words.toOwn}</a>;
}

/** The screen at the address, for the reader where they stand, once that is known. */
export function StandingScreen({ standing }: { standing: Standing }) {
  if (standing.kind === 'waiting') return null;
  if (standing.kind === 'absent') return <NotInTeam />;
  if (standing.kind === 'unread') return <TeamsUnread error={standing.error} />;
  const space: ScreenSpace | null = standing.kind === 'own' ? null : standing.kind === 'gone' ? { ...standing.team, gone: true } : standing.team;
  return (
    <SpaceContext.Provider value={space}>
      {/* The screen keeps its place as the team goes, and what is written on it. */}
      {standing.kind === 'gone' && <TeamGone team={standing.team} />}
      <Outlet />
    </SpaceContext.Provider>
  );
}

/** In the place of any page of a team the reader isn't in: it may never have been, as the server's answer has it. */
function NotInTeam() {
  useDocumentTitle(words.absentTitle);
  return (
    <section className="screen">
      <h1 tabIndex={-1}>{words.absentTitle}</h1>
      <p>{words.absentBody}</p>
      <p>
        <ToOwnSpace />
      </p>
    </section>
  );
}

/** In its place where the teams the reader is in could not be read, and so whether this is one of them. */
function TeamsUnread({ error }: { error: unknown }) {
  const client = useQueryClient();
  useDocumentTitle(words.unreadTitle);
  return (
    <section className="screen">
      <h1 tabIndex={-1}>{words.unreadTitle}</h1>
      <p className="error" role="alert">
        {errorMessage(error)}
      </p>
      <p>
        <button
          type="button"
          onClick={() => {
            for (const { queryKey } of [meQuery, spacesQuery]) void client.invalidateQueries({ queryKey });
          }}
        >
          {words.tryAgain}
        </button>
      </p>
      <p>
        <ToOwnSpace />
      </p>
    </section>
  );
}

/** Over the screen of a team that is the reader's no longer, which stays as it was, with what they were writing. */
function TeamGone({ team }: { team: TeamSpace }) {
  return (
    <div className="team-gone" role="alert">
      <p>
        <strong>{words.gone(team.name)}</strong> {words.goneBody}
      </p>
      <p>
        <ToOwnSpace />
      </p>
    </div>
  );
}
