// The research note an address names (PLAN's S40a), `researchNote` beside `rail=research`, as a link from beside one's own notes
// to a team's has it. Each time the reader arrives at such an address, by the link or by Back and Forward, the rail's Notes open
// and the reader is taken to the note once, its row in view and focused, as at a footnote that a link names; the editor stays
// for them to open. One who has gone on to something else meanwhile keeps their place. A note that isn't there, deleted since
// or another space's, has a line in its place, and the reader is taken to that.
import type { UseQueryResult } from '@tanstack/react-query';
import { type RefObject, useEffect, useEffectEvent, useRef } from 'react';
import type { DocumentNotes } from '../api/types';
import { focusIsAt } from '../shell/focus';

export function useNamedNote({
  id,
  documentKey,
  notes,
  above,
  heading,
  open,
  onOpen,
}: {
  /** The note's id, or undefined at an address that names none. */
  id: string | undefined;
  documentKey: string;
  notes: Pick<UseQueryResult<DocumentNotes>, 'data' | 'isFetching' | 'isFetchedAfterMount'>;
  /** Whether what stands above the notes in the rail is drawn, which would move them from under the reader. */
  above: boolean;
  /** The rail's heading, which has the focus where the rail opened as a sheet over the text. */
  heading: RefObject<HTMLElement | null>;
  /** Whether the Notes section is open, and what opens it. */
  open: boolean;
  onOpen: () => void;
}): { /** Whether the notes are read, and the one the address names is not among them. */ missing: boolean } {
  const arrival = id === undefined ? null : `${documentKey}#${id}`;
  const held = notes.data?.items.some((note) => note.id === id) === true;
  // A list kept from before is not asked what it lacks until it is read again.
  const missing = id !== undefined && !held && notes.data !== undefined && (notes.isFetchedAfterMount || !notes.isFetching);
  const openSection = useEffectEvent(onOpen);
  useEffect(() => {
    if (arrival !== null) openSection();
  }, [arrival]);

  const landed = useRef<string | null>(null);
  const drawn = open && above && (held || missing);
  useEffect(() => {
    if (arrival === null) landed.current = null;
    if (arrival === null || landed.current === arrival || !drawn) return;
    landed.current = arrival;
    const place = document.querySelector<HTMLElement>('#research-notes [aria-current="true"], #research-notes .note-not-here');
    if (!place || !focusIsAt(heading.current, document.querySelector('main h1'))) return;
    place.focus({ preventScroll: true });
    place.scrollIntoView?.({ block: 'center' });
  }, [arrival, drawn, heading]);
  return { missing };
}
