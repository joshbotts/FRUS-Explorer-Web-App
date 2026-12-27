// The notes the reader's teams have on the document, after their own in the Research rail (PLAN's S40a; SPEC, Teams): a section
// for each team that has one, named for the team, open until the reader folds it and then as they left it, each team's by itself.
// Each note says who wrote it and when, then what it says, a long one its opening until Show More, and has the way to it in the
// team's space, where it is changed. Here it is only read, and in the reader's own space alone, since a team's rail is the
// team's. Once they are in a team no longer, its notes go, within a minute where the page is left in view, and a line says why
// (S39c). A document none of their teams has a note on says nothing of them; and for someone in no team there is no section, and
// nothing is asked for.
import { useQuery } from '@tanstack/react-query';
import { type MouseEvent, type ReactNode, useId, useRef, useState } from 'react';
import { flushSync } from 'react-dom';
import { pageSpace } from '../api/base';
import { errorMessage } from '../api/client';
import { spacesQuery, type TeamSpace } from '../api/spaces';
import { documentTeamNotesQuery, type NotesOfTeam, type TeamNote } from '../api/teamNotes';
import { copy } from '../copy';
import { useTeamNotesSectionOpen } from '../settings/preferences';
import { useChangeSaid } from '../shell/announce';
import { useKeptFocus } from '../shell/focus';
import { useTeamsAskedAgain } from '../shell/standing';
import { useNow } from '../shell/useNow';
import { useWayOut } from '../shell/useWayOut';
import { noteCount, railText, timeSince } from './notesRules';
import { openingOf, saidIn, teamNoteAddress, writtenBy } from './teamNoteRules';

const words = copy.teamNotes;

interface Place {
  volumeId: string;
  documentId: string;
  /** The disclosure of the reader's own notes, which takes the focus when what had it here has gone with its team. */
  toggle: { current: HTMLButtonElement | null };
}

export function TeamNotes(place: Place) {
  // The teams as the shell last read them (standing.ts), and never asked for here: an observer that may ask does so again on a
  // page a minute old, for someone in no team as for anyone.
  const { data: teams = [] } = useQuery({ ...spacesQuery, enabled: false });
  // Kept once there was a team, so that the focus has somewhere to go when the last one goes.
  const [beside, setBeside] = useState(false);
  if (!beside && pageSpace === null && teams.length > 0) setBeside(true);
  return beside ? <NotesOfTeams {...place} teams={teams} /> : null;
}

/** Where a control among the teams' notes is: its team and its note, and the place of each in its list, for once it has gone. */
function placeOf(element: HTMLElement) {
  const section = element.closest<HTMLElement>('[data-team]');
  const row = element.closest('li');
  const at = (each: Element | null) => (each?.parentElement ? [...each.parentElement.children].indexOf(each) : -1);
  return { team: section?.dataset.team, section: at(section), row: at(row) };
}

/** What is there now in place of a control that has gone: the note that took its note's place, or its section, or the next. */
function besidePlace(area: HTMLElement, { team, section, row }: ReturnType<typeof placeOf>): HTMLElement | null | undefined {
  const sections = [...area.querySelectorAll<HTMLElement>('[data-team]')];
  const same = sections.find((each) => each.dataset.team === team);
  const rows = same && row >= 0 ? [...same.querySelectorAll('li')] : [];
  return (
    (rows[row] ?? rows.at(-1))?.querySelector('a') ??
    (same ?? sections[section] ?? sections.at(-1))?.querySelector<HTMLElement>('button.disclosure')
  );
}

function NotesOfTeams({ volumeId, documentId, toggle, teams }: Place & { teams: TeamSpace[] }) {
  const now = useNow();
  const area = useRef<HTMLDivElement>(null);
  const inTeams = teams.length > 0;
  const notes = useQuery({ ...documentTeamNotesQuery(volumeId, documentId), enabled: inTeams });
  const { follow, saving, kept } = useWayOut(words.kept);
  /** The note whose link was pressed last, by its team and its id, which an import gives in more than one. */
  const [pressed, setPressed] = useState<string | null>(null);
  const isTheirs = (id: string) => teams.some((team) => team.id === id);
  // Only a team that both the last list of the reader's teams and the notes' own answer have: one the page knows them to have left
  // goes at once, before its notes are read again; and what was read before a reading failed is not known to be theirs still.
  const shown = notes.isError ? [] : (notes.data?.teams ?? []).filter(({ id }) => isTheirs(id));
  // The teams whose notes have been here, by which one that the reader is in no longer is known, each by the name it had here last.
  const [had, setHad] = useState<ReadonlyMap<string, string>>(new Map());
  const news = shown.filter(({ id, name }) => had.get(id) !== name);
  if (news.length > 0) setHad(new Map([...had, ...news.map(({ id, name }) => [id, name] as const)]));
  useTeamsAskedAgain([...had.keys()].some(isTheirs));
  const gone = [...had].filter(([id]) => !isTheirs(id)).map(([id, name]) => ({ id, line: words.gone(name) }));
  // Said once each has gone, over the page or a dialog open on it, which leaves the line itself unread.
  useChangeSaid(gone, (now, before) =>
    now
      .filter(({ id }) => !before.some((earlier) => earlier.id === id))
      .map(({ line }) => line)
      .join(' '),
  );
  useKeptFocus(area, placeOf, (place) => (area.current && besidePlace(area.current, place)) ?? toggle.current);
  return (
    <>
      {gone.map(({ id, line }) => (
        <p key={id} className="team-notes-gone">
          {line}
        </p>
      ))}
      <div ref={area}>
        {inTeams && notes.isError && (
          <section className="rail-section">
            <p className="error" role="alert">
              {words.unread(errorMessage(notes.error))}
            </p>
          </section>
        )}
        {shown.map((team) => (
          <TeamSection
            key={team.id}
            team={team}
            row={(note) => {
              const key = `${team.id}/${note.id}`;
              const href = teamNoteAddress(team.id, volumeId, documentId, note.id);
              return (
                <NoteRow
                  key={note.id}
                  note={note}
                  team={team.name}
                  now={now}
                  href={href}
                  saving={pressed === key && saving}
                  kept={pressed === key && kept}
                  onOpen={(event) => {
                    if (follow(event, href)) setPressed(key);
                  }}
                />
              );
            }}
          />
        ))}
      </div>
    </>
  );
}

function TeamSection({ team, row }: { team: NotesOfTeam; row: (note: TeamNote) => ReactNode }) {
  const listId = useId();
  const [open, setOpen] = useTeamNotesSectionOpen(team.id);
  const title = words.title(team.name);
  return (
    <section className="rail-section" data-team={team.id}>
      <h3>
        <button
          type="button"
          className="disclosure"
          aria-expanded={open === 'open'}
          aria-controls={listId}
          aria-label={`${title}, ${noteCount(team.notes.length)}`}
          onClick={() => setOpen(open === 'open' ? 'closed' : 'open')}
        >
          <span className="disclosure-mark" aria-hidden="true">
            {open === 'open' ? '▾' : '▸'}
          </span>
          {title}
          <span className="badge" aria-hidden="true">
            {team.notes.length.toLocaleString('en-US')}
          </span>
        </button>
      </h3>
      {open === 'open' && (
        <ul id={listId} className="team-note-list">
          {team.notes.map(row)}
        </ul>
      )}
    </section>
  );
}

function NoteRow({
  note,
  team,
  now,
  href,
  saving,
  kept,
  onOpen,
}: {
  note: TeamNote;
  /** The team's name. */
  team: string;
  now: number;
  href: string;
  /** Whether the page waits to open the note until what was changed on it is saved. */
  saving: boolean;
  /** Whether it stayed, for what isn't. */
  kept: boolean;
  onOpen: (event: MouseEvent) => void;
}) {
  const textId = useId();
  const row = useRef<HTMLLIElement>(null);
  const [whole, setWhole] = useState(false);
  const [text, opening] = [saidIn(note.bodyText), openingOf(note.bodyText)];
  return (
    <li ref={row} className="team-note">
      <p className="team-note-by">
        <strong>{writtenBy(note.version)}</strong>
        {/* One an import brought with no date is not said to have changed just now. */}
        {note.lastModified && (
          <>
            {' '}
            <span aria-hidden="true">·</span> <time dateTime={note.lastModified}>{timeSince(note.lastModified, now)}</time>
          </>
        )}
      </p>
      <p id={textId} className={text === '' ? 'team-note-text empty' : 'team-note-text'}>
        {opening !== null && !whole ? opening : railText(text)}
      </p>
      {opening !== null && (
        <button
          type="button"
          className="link-button"
          aria-expanded={whole}
          aria-controls={textId}
          aria-describedby={textId}
          onClick={() => {
            flushSync(() => setWhole(!whole));
            // The rest of a long note gone, what comes after it would have moved up past the note.
            if (whole) row.current?.scrollIntoView?.({ block: 'nearest' });
          }}
        >
          {whole ? words.showLess : words.showMore}
        </button>
      )}
      {note.fromResearchDatabase && <p className="note-row-origin">{copy.notes.fromResearchDatabase}</p>}
      <a href={href} aria-describedby={textId} onClick={onOpen}>
        {words.open(team)}
      </a>
      {/* In the page from the first, so that what it comes to say is heard. */}
      <span role="status">{saving && copy.spaces.saving}</span>
      {kept && (
        <p className="error" role="alert">
          {words.kept}
        </p>
      )}
    </li>
  );
}
