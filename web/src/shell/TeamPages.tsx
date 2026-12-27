// The screen, where the page stands (PLAN's S39a): the router's, in the space's name, and what its reader may do there (S39c);
// and what the page says in its place, at the address of a team that isn't the reader's, that is theirs no longer, or that may
// be theirs, the list of their teams not read, each with the way to the reader's own space. That is a plain link, since the
// browser loads another space's page, and none of these has anything to wait for.
import { type QueryClient, useQueryClient } from '@tanstack/react-query';
import { Outlet, useRouterState } from '@tanstack/react-router';
import { useEffect, useId, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { sessionQuery } from '../api/auth';
import { errorMessage } from '../api/client';
import { inboxQuery } from '../api/copies';
import { readinessQuery } from '../api/endpoints';
import { type SpaceRole, spacesQuery, type TeamSpace } from '../api/spaces';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { sayNoMore } from './announce';
import { askBeforeLeaving, closeSpace, hasLeft } from './closed';
import { requestHeadingFocus } from './headingFocus';
import { undrawn } from './leaving';
import { Modal } from './Modal';
import { useSettledRole } from './role';
import { addressIn, samePageElsewhere, SpaceContext } from './space';
import type { Standing } from './standing';
import { forgetMemories } from './tabMemory';
import { letGoWords, unsavedWords, wordsLeft } from './unsaved';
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
 * Whether the role in the team has changed while the page is open, and where that was said, with the words it kept from being saved;
 * and those that were said on a page the reader has gone on from.
 */
interface Told {
  role: SpaceRole;
  at: { page: string; place: number } | null;
  texts: string[];
  passed: string[];
}

/**
 * The screen in a team's space, by its reader's role there, and, once that has changed while the page is open, a line over it
 * that says so, for controls have come or gone, with what they typed in a field that has gone and that wasn't saved for it. It
 * stays until they go to another page; not where a page only an editor has gives way to the one a viewer reads, which takes its
 * place in the browser's history.
 */
function InTeam({ team }: { team: TeamSpace }) {
  const role = useSettledRole(team.role);
  const space = useMemo(() => ({ ...team, role }), [team, role]);
  const page = useRouterState({ select: ({ location }) => location.pathname });
  const place = useRouterState({ select: ({ location }) => location.state.__TSR_index });
  const [told, setTold] = useState<Told>({ role, at: null, texts: [], passed: [] });
  if (told.role !== role) setTold({ role, at: { page, place }, texts: wordsLeft(), passed: [] });
  else if (told.at && (told.at.page !== page || told.at.place !== place)) {
    const here = told.at.page === page || told.at.place === place;
    setTold(here ? { ...told, at: { page, place } } : { role, at: null, texts: [], passed: told.texts });
  }
  // Until then the words are still to be saved, for the line about another role, or the page of a team that is theirs no longer,
  // to offer again.
  useEffect(() => told.passed.forEach(letGoWords), [told.passed]);
  return (
    <SpaceContext.Provider value={space}>
      {/* In the page from the first, so that what it comes to say is heard. */}
      <div role="status">
        {told.at !== null && <p className="role-changed">{words.roleNow[role](team.name)}</p>}
        {told.texts.length > 0 && <p className="role-changed">{words.roleWords}</p>}
      </div>
      {told.texts.length > 0 && <KeptTexts key={told.role} texts={told.texts} />}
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

/** What the page has read that isn't the team's: who is signed in, the teams they are in, their inbox, and whether the server has an index. */
const notTheTeams = new Set<unknown>([sessionQuery, meQuery, spacesQuery, inboxQuery, readinessQuery].map(({ queryKey }) => queryKey[0]));

/** Has the page hold nothing it read of the team, kept of it or said of it. */
function forgetTheTeam(client: QueryClient): void {
  client.removeQueries({ predicate: ({ queryKey }) => !notTheTeams.has(queryKey[0]) });
  // An open inbox is read again, since the copies taken from the team went from it with their reader (S39b).
  void client.invalidateQueries({ queryKey: inboxQuery.queryKey });
  forgetMemories();
  sayNoMore();
}

/**
 * In the place of any page of a team that is the reader's no longer, which showed the team's until now: that it is, and what
 * they were writing on it, to be copied, for it is saved nowhere.
 */
function TeamGone({ team }: { team: TeamSpace }) {
  const client = useQueryClient();
  // Read as this is first drawn, when the screen whose place it takes is still on the page.
  const [texts] = useState(unsavedWords);
  const [left] = useState(hasLeft);
  useDocumentTitle(words.goneTitle(team.name));
  // Before what the screen does as it goes, which is to send what its fields still held.
  useLayoutEffect(closeSpace, []);
  useEffect(() => {
    forgetTheTeam(client);
    requestHeadingFocus();
  }, [client]);
  return (
    <section className="screen team-gone">
      <h1 tabIndex={-1}>{words.goneTitle(team.name)}</h1>
      <p>{left ? words.leftBody : words.goneBody}</p>
      {texts.length > 0 && (
        <>
          <h2>{words.goneWords}</h2>
          <p>{words.goneWordsBody}</p>
          <KeptTexts texts={texts} />
        </>
      )}
      <p>
        <ToOwnSpace />
      </p>
    </section>
  );
}

/**
 * What the reader typed and nothing keeps, each text to be copied; while any isn't, the browser asks before it takes the page away,
 * and the page before they sign out.
 */
function KeptTexts({ texts }: { texts: string[] }) {
  const [copied, setCopied] = useState<ReadonlySet<number>>(new Set());
  const [asked, setAsked] = useState<{ answer: (leave: boolean) => void } | null>(null);
  const keeps = copied.size < texts.length;
  useEffect(() => {
    if (!keeps) return;
    const ask = (event: BeforeUnloadEvent) => {
      if (undrawn()) return;
      event.preventDefault();
      event.returnValue = '';
    };
    window.addEventListener('beforeunload', ask);
    const release = askBeforeLeaving(() => new Promise((answer) => setAsked({ answer })));
    return () => {
      window.removeEventListener('beforeunload', ask);
      release();
    };
  }, [keeps]);
  return (
    <>
      {texts.map((text, index) => (
        <KeptText
          key={index}
          name={words.goneText(index + 1, texts.length)}
          text={text}
          onCopied={() => {
            letGoWords(text);
            setCopied((held) => new Set(held).add(index));
          }}
        />
      ))}
      {asked && (
        <LeaveThem
          onAnswer={(leave) => {
            setAsked(null);
            asked.answer(leave);
          }}
        />
      )}
    </>
  );
}

/** The question before a sign-out that would take the words with it. */
function LeaveThem({ onAnswer }: { onAnswer: (leave: boolean) => void }) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      onCancel={() => onAnswer(false)}
      onClose={() => onAnswer(false)}
    >
      <h2 id={headingId} tabIndex={-1}>
        {words.leaveWordsTitle}
      </h2>
      <p id={messageId}>{words.leaveWordsBody}</p>
      <div className="actions">
        <button ref={cancel} type="button" onClick={() => onAnswer(false)}>
          {copy.admin.cancel}
        </button>
        <button type="button" className="destructive" onClick={() => onAnswer(true)}>
          {copy.app.signOut}
        </button>
      </div>
    </Modal>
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
      <textarea
        ref={field}
        id={id}
        readOnly
        value={text}
        rows={Math.min(12, text.split('\n').length + 2)}
        // By hand, once the whole of it is what was selected.
        onCopy={({ currentTarget: { selectionStart, selectionEnd, value } }) => {
          if (selectionStart === 0 && selectionEnd === value.length) onCopied();
        }}
      />
      <div className="actions">
        <button type="button" aria-label={words.goneCopy(name)} onClick={() => void copyIt()}>
          {words.copy}
        </button>
        {/* In the page from the first, so that what it comes to say is heard. */}
        <span role="status">{outcome}</span>
      </div>
    </div>
  );
}
