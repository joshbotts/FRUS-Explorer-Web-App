// Whom the name typed on the People screen finds (PLAN's S42a). The screen holds the whole list, and the server says which
// of its people the name finds, with the kit's rule: by any spelling a volume prints, the words in any order, with or
// without their accents. So the letters, the rows and the count stay the list's own, and no rule for a name is the browser's.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect, useState } from 'react';
import { peopleFoundQuery, peopleQuery, type PeopleFound, type PeopleList } from '../api/people';

/**
 * The people of `list` that `name` finds, null for everyone: while no name is typed, and until the first is looked up. The
 * last name's stay while the next is, and `answered` says whether they are this one's.
 *
 * An answer counts the people as the server has them now, and one over another list than the one held, as once a volume was
 * added, numbers them otherwise: it is put aside, and the list read again.
 */
export function usePeopleFound(list: PeopleList | undefined, name: string): { found: PeopleFound | null; answered: boolean; failure: unknown } {
  const client = useQueryClient();
  const asked = useQuery({ ...peopleFoundQuery(name, list?.version ?? ''), enabled: name !== '' && list !== undefined && list.count > 0 });
  const answer = asked.data?.version === list?.version ? asked.data : undefined;
  const [last, setLast] = useState<PeopleFound | null>(null);
  const found = name === '' ? null : (answer ?? (last?.version === list?.version ? last : null));
  if (found !== last) setLast(found);

  const another = answer === undefined ? asked.data?.version : undefined;
  useEffect(() => {
    if (another !== undefined) void client.invalidateQueries({ queryKey: peopleQuery.queryKey, exact: true });
  }, [client, another]);
  return { found, answered: name !== '' && answer !== undefined, failure: asked.isError ? asked.error : undefined };
}
