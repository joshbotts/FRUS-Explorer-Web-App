// The research note an address names (PLAN's S40a), `researchNote` beside `rail=research`, as a link from beside one's own notes
// to a team's has it. Each time the reader arrives at such an address, by the link or by Back and Forward, the rail's Notes open
// and the reader is taken to the note once, its row in view and focused, as at a footnote that a link names; the editor stays
// for them to open. One whose focus has gone on to something else meanwhile keeps their place. A note that isn't there, deleted
// since or another space's, has a line in its place, and the reader is taken to that; one that goes once it has been found, as
// when the reader deletes it, has none.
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
  notes: Pick<UseQueryResult<DocumentNotes>, 'data' | 'isFetching' | 'isFetchedAfterMount'>;
  /** Whether what stands above the notes in the rail is drawn, which would move them from under the reader. */
  above: boolean;
  /** The rail's heading, which has the focus where the rail opened as a sheet over the text. */
  heading: RefObject<HTMLElement | null>;
  /** Whether the Notes section is open, and what opens it. */
  open: boolean;
  onOpen: () => void;
}): { /** Whether the notes are read, and the one the address names was not among them. */ missing: boolean } {
  const held = notes.data?.items.some((note) => note.id === id) === true;
  /** The note, once it is in a list read since the reader arrived: a list kept from before may have one deleted since. */
  const [found, setFound] = useState<string | undefined>();
  const seen = id === undefined || (held && notes.isFetchedAfterMount) ? id : found;
  if (seen !== found) setFound(seen);
  // Nor is a list kept from before asked what it lacks until it is read again.
  const missing = id !== undefined && !held && found !== id && notes.data !== undefined && (notes.isFetchedAfterMount || !notes.isFetching);
  const openSection = useEffectEvent(onOpen);
  useEffect(() => {
    if (id !== undefined) openSection();
  }, [id]);

  /** Where the reader has been taken at this arrival: to the note, or to the line that stands for it. */
  const landed = useRef<string | null>(null);
  const place = id === undefined || !open || !above || !(held || missing) ? null : `${held ? 'note' : 'line'} ${id}`;
  useEffect(() => {
    if (id === undefined) landed.current = null;
    if (place === null || landed.current === place) return;
    landed.current = place;
    const element = document.querySelector<HTMLElement>('#research-notes [aria-current="true"], #research-notes .note-not-here');
    if (!element || !focusIsAt(heading.current, document.querySelector('main h1'))) return;
    element.focus({ preventScroll: true });
    element.scrollIntoView?.({ block: 'center' });
  }, [id, place, heading]);
  return { missing };
}
