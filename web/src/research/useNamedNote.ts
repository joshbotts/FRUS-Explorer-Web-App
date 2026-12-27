// The research note an address names (PLAN's S40a), `researchNote` beside `rail=research`, as a link from beside one's own notes
// to a team's has it. Each time the reader arrives at such an address, by the link or by Back and Forward, the rail's Notes open
// and the reader is taken to the note once, its row in view and focused, as at a footnote that a link names; the editor stays
// for them to open. One whose focus has gone on to something else meanwhile keeps their place. A note that isn't there, deleted
// since or another space's, has a line in its place, and the reader is taken to that, if need be from the note itself, where it was
// in a list kept from before. One that goes once they have arrived, as when a teammate deletes it, has the line too, which takes
// the focus while the page stays where it stands; and one that they delete in the rail has none.
import type { UseQueryResult } from '@tanstack/react-query';
import { type RefObject, useEffect, useEffectEvent, useRef, useState } from 'react';
import type { DocumentNotes } from '../api/types';
import { focusIsAt } from '../shell/focus';

export function useNamedNote({
  id,
  notes,
  above,
  heading,
  open,
  onOpen,
}: {
  /** The note's id, or undefined at an address that names none. */
  id: string | undefined;
  notes: Pick<UseQueryResult<DocumentNotes>, 'data' | 'error' | 'isFetching' | 'isFetchedAfterMount'>;
  /** Whether what stands above the notes in the rail is drawn, which would move them from under the reader. */
  above: boolean;
  /** The rail's heading, which has the focus where the rail opened as a sheet over the text. */
  heading: RefObject<HTMLElement | null>;
  /** Whether the Notes section is open, and what opens it. */
  open: boolean;
  onOpen: () => void;
}): {
  /** Whether the notes are read and the one the address names is not among them, unless its reader has deleted it in the rail. */
  missing: boolean;
  /** To be told, by its id, of a note that the reader deletes in the rail, as it is deleted. */
  onDeleted: (id: string) => void;
} {
  /** The notes as the section lists them, which has the error in their place where they couldn't be read. */
  const listed = notes.error ? undefined : notes.data?.items;
  const held = listed?.some((note) => note.id === id) === true;
  /** Whether the list is what the space has now: one kept from before may lack a note made since, until it is read again. */
  const current = listed !== undefined && (notes.isFetchedAfterMount || !notes.isFetching);
  const [deleted, setDeleted] = useState<string | undefined>();
  if (id === undefined && deleted !== undefined) setDeleted(undefined);
  const missing = id !== undefined && current && !held && deleted !== id;
  const openSection = useEffectEvent(onOpen);
  useEffect(() => {
    if (id !== undefined) openSection();
  }, [id]);

  /** Where the reader has been taken: to which note's row, or to the line that stands for it; and whether by what the space has. */
  const landed = useRef<{ id: string; at: 'note' | 'line'; arrived: boolean } | null>(null);
  const at = !open || !above ? null : held ? 'note' : missing ? 'line' : null;
  useEffect(() => {
    if (id === undefined) landed.current = null;
    if (id === undefined || at === null) return;
    const before = landed.current?.id === id ? landed.current : null;
    landed.current = { id, at, arrived: current || before?.arrived === true };
    if (before?.at === at) return;
    const element = document.querySelector<HTMLElement>('#research-notes [aria-current="true"], #research-notes .note-not-here');
    if (!element || !focusIsAt(heading.current, document.querySelector('main h1'))) return;
    element.focus({ preventScroll: true });
    if (!before?.arrived) element.scrollIntoView?.({ block: 'center' });
  }, [id, at, current, heading]);
  return {
    missing,
    onDeleted: (note) => {
      if (note === id) setDeleted(note);
    },
  };
}
