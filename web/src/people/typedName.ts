// The name typed in a field that finds people (PLAN's S42a): Search's Person, People's Search people, and Person
// Analytics' add field and its focus search. The server finds them, with the kit's own rule, by any spelling a volume
// prints; the field waits a moment after each letter before it asks, as the app's Person filter does
// (`SearchFilterView.findPeople`), so that a name typed quickly is asked for once.
import { useEffect, useState } from 'react';

/** How long a field waits after a letter before it looks the name up, as the app's does. */
export const nameDelay = 150;

/** The most characters a field takes, as many as the server does of a name: the longest the volumes print has 80. */
export const longestName = 200;

/**
 * The name in the field, less the spaces around it, once it has stood for a moment; and '' as soon as the field is empty,
 * when there is no one to find and what the last name found is put away.
 */
export function useTypedName(text: string): string {
  const typed = text.trim();
  const [name, setName] = useState('');
  if (typed === '' && name !== '') setName('');
  useEffect(() => {
    if (typed === '' || typed === name) return;
    const timer = setTimeout(() => setName(typed), nameDelay);
    return () => clearTimeout(timer);
  }, [typed, name]);
  return typed === '' ? '' : name;
}
