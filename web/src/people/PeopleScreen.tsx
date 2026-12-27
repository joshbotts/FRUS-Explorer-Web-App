// The People screen (PLAN's S21g), `/people`, the app's People browser (`PersonIndexView`): the served index's person
// rollup, by letter, filtered as the reader types to the people a name finds by any spelling a volume prints, that
// spelling under their own name where it is what was found (S42a, ahead of the app), each row its name, the app's `role · era · N volumes` line, its
// mention count and the mark of a "possibly the same person" suggestion; the editors' annotations' caption of how
// many volumes tag their people; of a list with no one in it while the server indexes volumes, the app's "Still
// Gathering People", asked again until they come; a row opens the person's sheet (PersonSheet.tsx); and for a curator, Corrections,
// the app's sheet of the merges and separations made, each with Undo. A reader reads the people and corrects none.
// The web's own: the list is one of Browse's axes; a curator on an Import server is told that a correction waits for
// the next export; and what a correction did is said in the screen's status line, as the app's VoiceOver says it.
import { useQuery } from '@tanstack/react-query';
import { Link } from '@tanstack/react-router';
import { memo, useCallback, useDeferredValue, useId, useMemo, useRef, useState } from 'react';
import { annotationLayerQuery } from '../api/annotations';
import { errorMessage } from '../api/client';
import { type PeopleFound, type PeopleList, peopleQuery, personCorrectionsQuery, type PersonRow } from '../api/people';
import { meQuery } from '../api/userData';
import { BrowseAxes } from '../browse/BrowseAxes';
import { volumesLine } from '../browse/annotationRules';
import { copy } from '../copy';
import { noIndexTitle } from '../noIndex';
import { useAnswerSaid } from '../shell/announce';
import { handBack } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { CorrectionsSheet } from './CorrectionsSheet';
import { usePeopleFound } from './peopleFound';
import { displaySections, rowLabel } from './peopleRules';
import { PersonSheet } from './PersonSheet';
import { longestName, useTypedName } from './typedName';

/**
 * The people shown, by letter. They are drawn again only once they change: a full corpus lists 18,000, and a letter typed, or an
 * answer that is on its way, draws none of them.
 */
const PeopleRows = memo(function PeopleRows({
  sections,
  spellings,
  onOpen,
}: {
  sections: PeopleList['sections'];
  /** The spelling a volume prints that the name typed found a person by, by their number. */
  spellings: PeopleFound['printedSpellings'] | undefined;
  onOpen: (row: PersonRow, button: HTMLButtonElement) => void;
}) {
  return sections.map((section) => (
    <section key={section.letter} className="people-section" aria-labelledby={`people-${section.letter}`}>
      <h2 id={`people-${section.letter}`}>{section.letter}</h2>
      <ul className="people-list">
        {section.people.map((row) => {
          const spelling = spellings?.[row.rollupId];
          return (
            <li key={row.rollupId}>
              <button
                type="button"
                className="person-row"
                aria-label={rowLabel(row, spelling)}
                title={row.possibleDuplicate ? copy.people.candidateHelp : undefined}
                onClick={(event) => onOpen(row, event.currentTarget)}
              >
                <span className="person-name">{row.name}</span>
                {spelling && <span className="meta">{copy.people.alsoPrinted(spelling)}</span>}
                {row.subtitle && <span className="meta">{row.subtitle}</span>}
                <span className="person-marks" aria-hidden="true">
                  {row.possibleDuplicate && <span className="person-candidate">?</span>}
                  {row.mentionCount > 0 && <span className="badge">{row.mentionCount.toLocaleString('en-US')}</span>}
                </span>
              </button>
            </li>
          );
        })}
      </ul>
    </section>
  ));
});

export function PeopleScreen() {
  const people = useQuery(peopleQuery);
  const me = useQuery(meQuery);
  const tagging = useQuery(annotationLayerQuery('people'));
  const curator = me.data?.userData === true && me.data.roles.includes('curator');
  const corrections = useQuery({ ...personCorrectionsQuery, enabled: curator });
  useDocumentTitle(copy.people.title);
  useHeadingReady(!people.isPending);
  const [query, setQuery] = useState('');
  // The sheet open, with the version of the list its row was drawn from; and the row's button, which focus goes back to,
  // unless a correction rebuilt the list.
  const [open, setOpen] = useState<{ row: PersonRow; version: string | undefined } | null>(null);
  const [showCorrections, setShowCorrections] = useState(false);
  const [status, setStatus] = useState('');
  const heading = useRef<HTMLHeadingElement>(null);
  const correctionsButton = useRef<HTMLButtonElement>(null);
  const opener = useRef<HTMLButtonElement | null>(null);
  const searchId = useId();
  const list = people.data;
  const noIndex = noIndexTitle(people.error, copy.people.preparing);
  const name = useTypedName(query);
  const { found, answered, failure } = usePeopleFound(list, name);
  // The list is drawn a moment after its people are found, and only then, so that typing stays quick over a full corpus's people.
  const shown = useDeferredValue(found);
  const sections = useMemo(() => (list ? displaySections(list, shown) : []), [list, shown]);
  const version = list?.version;
  const openPerson = useCallback(
    (row: PersonRow, button: HTMLButtonElement) => {
      opener.current = button;
      setOpen({ row, version });
    },
    [version],
  );
  useAnswerSaid(
    name,
    name === '' ? '' : !answered || !found ? undefined : found.gathering ? copy.people.gatheringTitle : copy.said.matches(found.rollupIds.length),
  );

  const reach = tagging.data?.reach;
  const caption = reach && reach.total > 0 && (
    <p className="note people-caption">
      {copy.people.taggingCaption(volumesLine(reach.carrying, reach.total))}{' '}
      <Link to="/browse/annotations/$layer" params={{ layer: 'people' }}>
        {copy.people.taggingLink}
      </Link>
    </p>
  );

  return (
    <section className="screen browse people">
      <h1 ref={heading} tabIndex={-1}>
        {copy.people.title}
      </h1>
      <BrowseAxes current="people" />
      {curator && (
        <div className="people-tools">
          <button ref={correctionsButton} type="button" title={copy.people.correctionsHelp} onClick={() => setShowCorrections(true)}>
            {copy.people.corrections}
          </button>
          {corrections.data?.mode === 'import' && <p className="note">{copy.people.importNote}</p>}
        </div>
      )}
      <p className="visually-hidden" role="status">
        {status}
      </p>
      {noIndex ? (
        <div className="empty" role="alert">
          <h2>{noIndex}</h2>
          <p>{errorMessage(people.error)}</p>
        </div>
      ) : people.isError ? (
        <p className="error" role="alert">
          {errorMessage(people.error)}
        </p>
      ) : !list ? (
        <p role="status">{copy.people.loading}</p>
      ) : list.count === 0 && list.gathering ? (
        <div className="empty">
          <h2>{copy.people.gatheringTitle}</h2>
          <p>{copy.people.gatheringDetail}</p>
        </div>
      ) : list.count === 0 ? (
        <div className="empty">
          <h2>{copy.people.emptyTitle}</h2>
          <p>{copy.people.emptyDetail}</p>
          {caption}
        </div>
      ) : (
        <>
          <div className="people-search">
            <label htmlFor={searchId} className="visually-hidden">
              {copy.people.searchPrompt}
            </label>
            <input
              id={searchId}
              type="search"
              placeholder={copy.people.searchPrompt}
              value={query}
              maxLength={longestName}
              autoComplete="off"
              onChange={(event) => setQuery(event.target.value)}
            />
          </div>
          {caption}
          {failure !== undefined ? (
            <p className="error" role="alert">
              {errorMessage(failure)}
            </p>
          ) : shown?.gathering ? (
            <div className="empty">
              <h2>{copy.people.gatheringTitle}</h2>
              <p>{copy.people.gatheringDetail}</p>
            </div>
          ) : sections.length === 0 ? (
            <div className="empty">
              <h2>{copy.people.noResults(shown?.typed ?? name)}</h2>
              <p>{copy.people.noResultsDetail}</p>
            </div>
          ) : (
            // The spellings go by the numbers of the list they were found in, and of no other.
            <PeopleRows sections={sections} spellings={shown?.version === version ? shown?.printedSpellings : undefined} onOpen={openPerson} />
          )}
        </>
      )}
      {open && list && (
        <PersonSheet
          key={open.row.rollupId}
          row={open.row}
          opened={open.version}
          list={list}
          curator={curator}
          onSaid={setStatus}
          onClose={(said) => {
            setOpen(null);
            if (said) {
              // A correction rebuilt the list, and the row may be gone: the heading has the focus, the line says what happened.
              setStatus(said);
              handBack(() => heading.current);
            } else {
              const back = opener.current;
              handBack(() => (back?.isConnected ? back : heading.current));
            }
          }}
        />
      )}
      {showCorrections && (
        <CorrectionsSheet
          onSaid={setStatus}
          onClose={(said) => {
            setShowCorrections(false);
            if (said) setStatus(said);
            handBack(() => correctionsButton.current);
          }}
        />
      )}
    </section>
  );
}
