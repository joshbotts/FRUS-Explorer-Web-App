// The Person field of Search's Filters (PLAN's S42a), as the app's Filters have one (`SearchFilterView.personSection`,
// FRUS-Explorer#2210): a name typed lists the people it finds, by any spelling a volume prints, its words in any order
// and with or without its accents, and choosing one narrows the search to the documents that mention them. Each row says
// what tells its person from anyone who shares their name, as the app's does (`PersonMatchRow`): the spelling that was
// found, where their own name lacks the words, their role, and their years and documents. A person chosen is the filter's,
// by number and name, as one chosen in the facets or on People is, and shows as its token; the field empties for the next.
// The web's own: what a name finds is said aloud, since the focus stays in the field, and a server that can't be asked is
// said to be so, where the app lists nothing.
import { useQuery } from '@tanstack/react-query';
import { useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import { peopleOfferedQuery, type PeopleOffered, type PersonOffered } from '../api/people';
import { copy } from '../copy';
import { longestName, useTypedName } from '../people/typedName';
import { insideQuotes } from '../quotes';
import { useAnswerSaid } from '../shell/announce';

const words = copy.search.person;

export function PersonField({ onChoose }: { onChoose: (person: PersonOffered) => void }) {
  const [text, setText] = useState('');
  const name = useTypedName(text);
  const field = useRef<HTMLInputElement>(null);
  const fieldId = useId();
  const helpId = useId();
  return (
    <div className="person-filter">
      <label htmlFor={fieldId}>{copy.search.filterFields.person}</label>{' '}
      <input
        ref={field}
        id={fieldId}
        type="search"
        value={text}
        maxLength={longestName}
        placeholder={words.placeholder}
        aria-describedby={helpId}
        spellCheck={false}
        autoCapitalize="off"
        autoComplete="off"
        onChange={(event) => setText(event.target.value)}
      />
      <p id={helpId} className="note">
        {words.help}
      </p>
      {name !== '' && (
        <PeopleFound
          name={name}
          onChoose={(person) => {
            onChoose(person);
            setText('');
            // The list goes with the choice, so the keyboard goes back to the field.
            field.current?.focus();
          }}
        />
      )}
    </div>
  );
}

/** What the rows leave unsaid, as the app's note does: that there is no one, that there are more, or that it is too soon to say. */
function noteOn(found: PeopleOffered): string | undefined {
  if (found.gathering) return words.gathering;
  if (found.people.length === 0) return insideQuotes(words.none(found.typed));
  return found.total > found.people.length ? words.cut(found.people.length, found.total) : undefined;
}

/** The people `name` finds: the last name's stay while the next is asked for. */
function PeopleFound({ name, onChoose }: { name: string; onChoose: (person: PersonOffered) => void }) {
  const found = useQuery(peopleOfferedQuery(name));
  const note = found.data && noteOn(found.data);
  useAnswerSaid(
    name,
    !found.data || found.isPlaceholderData ? undefined : found.data.people.length > 0 ? copy.said.matches(found.data.total) : note,
    { fromTheFirst: true },
  );
  if (found.isError) {
    return (
      <p className="error" role="alert">
        {errorMessage(found.error)}
      </p>
    );
  }
  if (!found.data) return null;
  return (
    <>
      {found.data.people.length > 0 && (
        <ul className="person-matches" aria-label={words.matches}>
          {found.data.people.map((person) => (
            <PersonRow key={person.rollupId} person={person} onChoose={() => onChoose(person)} />
          ))}
        </ul>
      )}
      {note && <p className="note">{note}</p>}
    </>
  );
}

function PersonRow({ person, onChoose }: { person: PersonOffered; onChoose: () => void }) {
  const spelling = person.printedSpelling && copy.people.alsoPrinted(person.printedSpelling);
  return (
    <li>
      <button
        type="button"
        aria-label={[person.name, spelling, person.role, person.yearsAndDocuments].filter(Boolean).join(', ')}
        onClick={onChoose}
      >
        <span className="person-match">
          <span>{person.name}</span>
          {spelling && <span className="caption">{spelling}</span>}
          {person.role && <span className="caption person-role">{person.role}</span>}
          <span className="caption">{person.yearsAndDocuments}</span>
        </span>
      </button>
    </li>
  );
}
