// The screen, where the page stands (PLAN's S39a): the router's, in the space's name, and what its reader may do there (S39c);
// and what the page says in its place, at the address of a team that isn't the reader's, that is theirs no longer, or that may
// be theirs, the list of their teams not read, each with the way to the reader's own space. That is a plain link, since the
// browser loads another space's page, and none of these has anything to wait for.
import { type QueryClient, useQueryClient } from '@tanstack/react-query';
import { Outlet, useRouterState } from '@tanstack/react-router';
import { useEffect, useId, useMemo, useRef, useState } from 'react';
import { sessionQuery } from '../api/auth';
import { errorMessage } from '../api/client';
import { readinessQuery } from '../api/endpoints';
import { type SpaceRole, spacesQuery, type TeamSpace } from '../api/spaces';
import { hasLeft } from '../api/team';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { announce, sayNoMore } from './announce';
import { requestHeadingFocus } from './headingFocus';
import { undrawn } from './leaving';
import { useSettledRole } from './role';
import { addressIn, samePageElsewhere, SpaceContext } from './space';
import type { Standing } from './standing';
import { unsavedWords } from './unsaved';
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
  if (standing.kind === 'gone') return <TeamGone team={standing.team} />;
  return standing.kind === 'team' ? <InTeam team={standing.team} /> : <Outlet />;
}

/**
 * The screen in a team's space, by its reader's role there, and, once that has changed while the page is open, a line over it
 * that says so, for controls have come or gone. It stays until they go to another page.
 */
function InTeam({ team }: { team: TeamSpace }) {
  const role = useSettledRole(team.role);
  const space = useMemo(() => ({ ...team, role }), [team, role]);
  const pathname = useRouterState({ select: ({ location }) => location.pathname });
  const [told, setTold] = useState<{ role: SpaceRole; at: string | null }>({ role, at: null });
  if (told.role !== role) setTold({ role, at: pathname });
  else if (told.at !== null && told.at !== pathname) setTold({ role, at: null });
  return (
    <SpaceContext.Provider value={space}>
      {/* In the page from the first, so that what it comes to say is heard. */}
      <div role="status">{told.at !== null && <p className="role-changed">{words.roleNow[role](team.name)}</p>}</div>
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

/** What the page has read that isn't the team's: who is signed in, the teams they are in, and whether the server has an index. */
const notTheTeams = new Set<unknown>([sessionQuery, meQuery, spacesQuery, readinessQuery].map(({ queryKey }) => queryKey[0]));

/** Has the page hold nothing it read of the team, or said of it. */
function forgetTheTeam(client: QueryClient): void {
  client.removeQueries({ predicate: ({ queryKey }) => !notTheTeams.has(queryKey[0]) });
  client.getMutationCache().clear();
  sayNoMore();
}

/**
 * In the place of any page of a team that is the reader's no longer, which showed the team's until now: that it is, and what
 * they were writing on it, to be copied, for it is saved nowhere, and the browser asks before the page goes with any of it.
 */
function TeamGone({ team }: { team: TeamSpace }) {
  const client = useQueryClient();
  // Read as this is first drawn, when the screen whose place it takes is still on the page.
  const [texts] = useState(unsavedWords);
  const [copied, setCopied] = useState<ReadonlySet<number>>(new Set());
  useDocumentTitle(words.goneTitle(team.name));
  useEffect(() => {
    forgetTheTeam(client);
    requestHeadingFocus();
  }, [client]);
  const keeps = copied.size < texts.length;
  useEffect(() => {
    if (!keeps) return;
    const ask = (event: BeforeUnloadEvent) => {
      if (undrawn()) return;
      event.preventDefault();
      event.returnValue = '';
    };
    window.addEventListener('beforeunload', ask);
    return () => window.removeEventListener('beforeunload', ask);
  }, [keeps]);
  return (
    <section className="screen team-gone">
      <h1 tabIndex={-1}>{words.goneTitle(team.name)}</h1>
      <p>{hasLeft() ? words.leftBody : words.goneBody}</p>
      {texts.length > 0 && (
        <>
          <h2>{words.goneWords}</h2>
          <p>{words.goneWordsBody}</p>
          {texts.map((text, index) => (
            <KeptText
              key={index}
              name={words.goneText(index + 1, texts.length)}
              text={text}
              onCopied={() => setCopied((held) => new Set(held).add(index))}
            />
          ))}
        </>
      )}
      <p>
        <ToOwnSpace />
      </p>
    </section>
  );
}

/** One of the texts, as it was typed, with the button that copies it. */
function KeptText({ name, text, onCopied }: { name: string; text: string; onCopied: () => void }) {
  const id = useId();
  const field = useRef<HTMLTextAreaElement>(null);
  const [outcome, setOutcome] = useState<string | null>(null);

  async function copyIt() {
    setOutcome(null);
    try {
      await navigator.clipboard.writeText(text);
      setOutcome(copy.cite.copied);
      announce(words.goneCopied(name));
      onCopied();
    } catch {
      // An insecure origin, or a browser that refuses: selected, to copy by hand.
      setOutcome(words.goneCopyFailed);
      field.current?.focus();
      field.current?.select();
    }
  }

  return (
    <div className="kept-text">
      <label htmlFor={id}>{name}</label>
      <textarea ref={field} id={id} readOnly value={text} rows={Math.min(12, text.split('\n').length + 2)} onCopy={onCopied} />
      <div className="actions">
        <button type="button" aria-label={words.goneCopy(name)} onClick={() => void copyIt()}>
          {words.copy}
        </button>
        <span>{outcome}</span>
      </div>
    </div>
  );
}
