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

/** The ids of every record the reader has, by its list. */
export async function kept(page: Page): Promise<Kept> {
  const ids: Kept = {};
  for (const [name, path] of Object.entries(lists)) ids[name] = await idsOf(page, path);
  return ids;
}

/** Deletes every record that was not there `before`, and the history, from a page of the app that shows none of them. */
export async function removeNew(page: Page, before: Kept): Promise<void> {
  await send(page, 'PUT', 'api/v1/me/active-project', { projectId: null });
  for (const [name, path] of Object.entries(lists)) {
    for (const id of await idsOf(page, path)) if (!before[name]!.includes(id)) await send(page, 'DELETE', `${path}/${id}`);
  }
  await send(page, 'DELETE', 'api/v1/me/history');
}
