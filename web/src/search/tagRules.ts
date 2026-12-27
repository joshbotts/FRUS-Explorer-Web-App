// The user's tags in a search, as the Mac's search window names them (S17d): a result row's chips,
// `UserTag.chips(for:among:)`, one for each id the user's tags name, in the row's order, each once,
// of which the row draws three (`SearchResultRow`); the Tags token's value, `tagFilterLabel`; and the
// search's tags that are none of the user's (`DeletedSearchTags`).
// App code, mirrored here and held to the app's source by FRUSParityTests' SearchViewParityTests.
import { ApiError, errorMessage } from '../api/client';
import type { UserTag } from '../api/types';
import { copy } from '../copy';

/** A tag's id with its ASCII letters in upper case: the kit reads a row's ids so, and matches a filter's in any case. */
export function caseFolded(id: string): string {
  return id.replace(/[a-z]/g, (letter) => letter.toUpperCase());
}

/**
 * The chips a row shows for `tagIds`, the ids the kit gives it: one for each id `tags` names, in the
 * row's order, each once. An id no tag names gets no chip, as the Mac's row gives none (#1591).
 */
export function tagChips(tagIds: readonly string[], tags: readonly UserTag[]): UserTag[] {
  const byId = new Map(tags.map((tag) => [caseFolded(tag.id), tag]));
  const seen = new Set<string>();
  const chips: UserTag[] = [];
  for (const id of tagIds) {
    const key = caseFolded(id);
    const tag = byId.get(key);
    if (tag === undefined || seen.has(key)) continue;
    seen.add(key);
    chips.push(tag);
  }
  return chips;
}

/** How many chips a row draws, as the Mac's draws `chips.prefix(3)`. */
export const rowChipLimit = 3;

/**
 * The ids among `tagIds` that `tags`, the user's whole list, does not name: none while the list is
 * not known. Each is of a tag deleted since the search was saved or bookmarked, or, in a link
 * someone else sent, of a tag of theirs: the server refuses both alike.
 */
export function unknownTags(tagIds: readonly string[], tags: readonly UserTag[] | undefined): string[] {
  if (tags === undefined) return [];
  const named = new Set(tags.map((tag) => caseFolded(tag.id)));
  return tagIds.filter((id) => !named.has(caseFolded(id)));
}

/** Whether a search was refused because it filters by a tag that is none of the user's. */
export function refusedForTag(error: unknown): boolean {
  return error instanceof ApiError && error.code === 'TAG_NOT_FOUND';
}

/**
 * Why a search was refused. The server names a tag that is none of the user's by its id, so the reader is told what that
 * means, as the app's empty search says it (`DeletedTagCopy`), and any other refusal in the server's words. Over a search's
 * results, where the app has a button for it, the page has it too (UnknownTags.tsx).
 */
export function searchFailure(error: unknown, tagIds: readonly string[] | undefined, tags: readonly UserTag[] | undefined): string {
  if (!refusedForTag(error)) return errorMessage(error);
  const count = Math.max(1, unknownTags(tagIds ?? [], tags).length);
  return `${copy.search.unknownTags(count)} ${copy.search.clearUnknownTags(count)}`;
}

/**
 * The Tags token's value, as the Mac's `tagFilterLabel` gives it: first, a tag that is none of the
 * user's; one tag by its name, or "1 tag" while the list is not known; and several by how many.
 */
export function tagFilterLabel(tagIds: readonly string[], tags: readonly UserTag[] | undefined): string {
  const unknown = unknownTags(tagIds, tags).length;
  if (unknown > 0) return copy.search.tagsToken.unknown(unknown, tagIds.length);
  const [only] = tagIds;
  if (tagIds.length !== 1 || only === undefined) return copy.search.tagsToken.count(tagIds.length);
  const key = caseFolded(only);
  return tags?.find((tag) => caseFolded(tag.id) === key)?.name ?? copy.search.tagsToken.unresolved;
}
