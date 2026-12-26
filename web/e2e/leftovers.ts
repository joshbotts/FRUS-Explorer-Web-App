// A store left as it was found: what the accessibility audit's specs (PLAN's S36c) make of the reader's research, told by
// the ids there before them, and deleted after.
import type { Page } from '@playwright/test';
import { getJSON, send } from './notes';

/** Where each kind of the reader's records is listed, made and deleted by its id. */
export const lists = {
  tags: 'api/v1/me/tags',
  notes: 'api/v1/me/notes',
  projects: 'api/v1/me/projects',
  collections: 'api/v1/me/collections',
  'working-corpora': 'api/v1/me/working-corpora',
  'volume-scopes': 'api/v1/me/volume-scopes',
  visits: 'api/v1/me/visits',
  'saved-searches': 'api/v1/me/saved-searches',
  highlights: 'api/v1/me/highlights',
} as const;

export type Kept = Record<string, string[]>;

const idsOf = async (page: Page, path: string) => (await getJSON<{ items: { id: string }[] }>(page, path)).items.map((item) => item.id);

/** The ids of every record the reader has, by its list; or that a team has, whose API's path is `root` (S39a). */
export async function kept(page: Page, root = 'api/v1/me'): Promise<Kept> {
  const ids: Kept = {};
  for (const [name, path] of Object.entries(lists)) ids[name] = await idsOf(page, path.replace('api/v1/me', root));
  return ids;
}

/** Deletes every record that was not there `before`, and the reader's history, from a page of the app that shows none of them. */
export async function removeNew(page: Page, before: Kept, root = 'api/v1/me'): Promise<void> {
  await send(page, 'PUT', `${root}/active-project`, { projectId: null });
  for (const [name, own] of Object.entries(lists)) {
    const path = own.replace('api/v1/me', root);
    for (const id of await idsOf(page, path)) if (!before[name]!.includes(id)) await send(page, 'DELETE', `${path}/${id}`);
  }
  await send(page, 'DELETE', 'api/v1/me/history');
}
