// What a search shows in place of its results when it filters by a tag this space doesn't have, one deleted since the search
// was saved, or another person's, in a link of theirs: the app's empty search for a deleted tag (`DeletedTagZeroResultView`,
// L174), by either engine, with its button, Search Without It, which leaves the tag out of this run alone. The app's index
// finds nothing for such a tag, and this server refuses the search (`TAG_NOT_FOUND`), so that one space's search can never
// name another's tag.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect, useState } from 'react';
import type { UserTag } from '../api/types';
import { meQuery, tagsQuery } from '../api/userData';
import { copy } from '../copy';
import { unknownTags } from './tagRules';

export function UnknownTagsRefusal({
  tagIds,
  tags,
  onSearchWithout,
}: {
  /** The tags the search refused filters by. */
  tagIds: readonly string[];
  /** The space's tags, while they are known. */
  tags: readonly UserTag[] | undefined;
  /** Runs the search without the tags given, which are among `tagIds`. */
  onSearchWithout: (gone: readonly string[]) => void;
}) {
  const client = useQueryClient();
  // The only tag is the one that is gone, whatever the list says. Of several, it is those the list doesn't name.
  const unnamed = unknownTags(tagIds, tags);
  const gone = tagIds.length === 1 ? tagIds : unnamed;
  const count = gone.length;
  // A list that still names every one of them was read before one was deleted, by a teammate or in another window: it is
  // read once more.
  const outdated = tags !== undefined && unnamed.length === 0;
  const [reread, setReread] = useState(false);
  useEffect(() => {
    if (outdated) void client.invalidateQueries({ queryKey: tagsQuery.queryKey }).then(() => setReread(true));
  }, [outdated, client]);
  const me = useQuery(meQuery);
  const read = useQuery({ ...tagsQuery, enabled: me.data?.userData === true });
  // Which of several are gone isn't known until the list is read, nor ever where it can't be, or on a server that keeps none:
  // the button then leaves out every one. Once there it stays, though the list is read again as the reader comes back.
  const unread = me.isPending || read.isFetching || (outdated && !reread);
  const [settled, setSettled] = useState(!unread);
  if (!settled && !unread) setSettled(true);
  return (
    <div className="zero-result">
      <h3>{copy.zeroResult.title}</h3>
      <p role="alert">{copy.search.unknownTags(Math.max(1, count))}</p>
      {count > 0 ? (
        <button type="button" onClick={() => onSearchWithout(gone)}>
          {copy.search.searchWithout(count)}
        </button>
      ) : (
        settled && (
          <button type="button" onClick={() => onSearchWithout(tagIds)}>
            {copy.search.searchWithoutTags}
          </button>
        )
      )}
    </div>
  );
}
