// Each screen names the browser's tab after itself (WCAG 2.4.2), and the shell's name follows; in a team's space the team's
// comes between them (S39a), so that a page of one's own and the same page of a team's are told apart.
import { useEffect } from 'react';
import { copy } from '../copy';
import { useSpace } from './space';

/** A title from the TEI may hold line breaks and runs of spaces; a tab or a heading shows one space. */
export function plainTitle(title: string): string {
  return title.replace(/\s+/g, ' ').trim();
}

export function useDocumentTitle(screen: string): void {
  const team = useSpace()?.name;
  useEffect(() => {
    document.title = copy.app.title(plainTitle(screen), team);
  }, [screen, team]);
}
