// Every route of the app, each as a reader finds it, with research of the test's own where a route shows research: for the
// accessibility sweep (PLAN's S36c), and for the walks of a team's space, where each is the team's, by an editor (S39a) and by a
// viewer (S39c). A new route has a line here.
import type { Page } from '@playwright/test';
import { expect } from './fixtures';
import { lists } from './leftovers';
import { send } from './notes';

/** The research the pages show, by id, which the spec that has it made deletes. */
export interface Made {
  tag: string;
  note: string;
  project: string;
  collection: string;
  corpus: string;
  scope: string;
  visit: string;
  search: string;
}

/**
 * Makes that research from a page of the app, in the space `root` is the API's path of: one's own, or a team's
 * (`api/v1/spaces/{id}`), whose routes are the same.
 */
export async function makeResearch(page: Page, root = 'api/v1/me'): Promise<Made> {
  const inSpace = (path: string) => path.replace('api/v1/me', root);
  const post = async (path: string, body: unknown) => (await send(page, 'POST', inSpace(path), body)) as { id: string };
  const document = 'api/v1/me/volumes/frus1961-63v06/documents/d1';
  const tag = await post(lists.tags, { name: 'Sweep: letters' });
  await send(page, 'PUT', inSpace(`${document}/tags`), { tagIds: [tag.id] });
  const project = await post(lists.projects, { name: 'Sweep: the first winter', researchQuestion: 'Who wrote first, and why?' });
  const note = await post(`${document}/notes`, {
    bodyText: 'The first letter after the election, whose tone the second keeps.',
    runs: null,
    userTagIds: [tag.id],
    projectIds: [project.id],
    selectedSummaryIds: [],
  });
  const collection = await post(lists.collections, { name: 'Sweep: letters on Berlin' });
  // A section with a title: the preview draws the contents row of one without at 55%, the kit's to change (docs/DEVLOG.md,
  // Session 36c).
  const { entryIds } = (await send(page, 'POST', inSpace(`${lists.collections}/${collection.id}/blocks`), { kind: 'heading' })) as { entryIds: string[] };
  await send(page, 'PATCH', inSpace(`${lists.collections}/${collection.id}/entries/${entryIds[0]}`), { text: 'The first letters' });
  await send(page, 'POST', inSpace(`${lists.collections}/${collection.id}/documents`), {
    documents: [
      { volumeId: 'frus1961-63v06', documentId: 'd1' },
      { volumeId: 'frus1961-63v06', documentId: 'd2' },
    ],
  });
  await send(page, 'POST', inSpace(`${lists.collections}/${collection.id}/blocks`), { kind: 'prose' });
  const corpus = await post(lists['working-corpora'], { name: 'Sweep: treaties', search: 'keywords=treaties', reviewed: [] });
  const scope = await post(lists['volume-scopes'], { name: 'Sweep: Vienna', volumeIds: ['frus1961-63v06'] });
  const visit = await post(lists.visits, { name: 'Sweep: College Park' });
  const search = await post(lists['saved-searches'], { name: 'Sweep: treaties', search: 'keywords=treaties' });
  return { tag: tag.id, note: note.id, project: project.id, collection: collection.id, corpus: corpus.id, scope: scope.id, visit: visit.id, search: search.id };
}

/** Once the screen has its heading and nothing more is on its way. */
export async function settled(page: Page) {
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await expect(page.locator('main h1[data-loading="true"]')).toHaveCount(0);
  await page.waitForLoadState('networkidle');
}

/** The volume whose documents the pages show. */
export const volume = 'frus1961-63v06';

/** Every route, by its name and what it shows, with its address. */
export const routes: [string, (made: Made) => string][] = [
  // ─── Browse ─────────────────────────────────────────────────────────────────
  ['/browse', () => 'browse'],
  ['/browse/$volumeId', () => `browse/${volume}`],
  ['/browse/$volumeId, a volume the index does not hold', () => 'browse/frus1961-63v05'],
  ['/browse/$volumeId/$sectionId', () => `browse/${volume}/comp1`],
  ['/browse/corpora', () => 'browse/corpora'],
  ['/browse/corpora/$corpusId', (made) => `browse/corpora/${made.corpus}`],
  ['/browse/scopes', () => 'browse/scopes'],
  ['/browse/scopes/$scopeId', (made) => `browse/scopes/${made.scope}`],
  ['/browse/scopes/$scopeId/edit', (made) => `browse/scopes/${made.scope}/edit`],
  ['/browse/clusters', () => 'browse/clusters'],
  ['/browse/clusters/$clusterId', () => 'browse/clusters/115'],
  ['/browse/annotations', () => 'browse/annotations'],
  ['/browse/annotations/$layer', () => `browse/annotations/people?from=${volume}`],
  ['/browse/annotations/$layer/$drill', () => `browse/annotations/people/with?from=${volume}`],
  ['/browse/annotations/$layer/era/$era', () => 'browse/annotations/people/era/1955-1968'],
  ['/people', () => 'people'],
  // ─── Search ─────────────────────────────────────────────────────────────────
  ['/search', () => 'search'],
  ['/search, results', () => 'search?keywords=treaties'],
  ['/search, nothing found', () => 'search?keywords=zanzibar'],
  ['/search, by meaning', () => 'search?keywords=the%20Soviet%20note%20on%20Berlin&by=meaning'],
  ['/lookup', () => 'lookup'],
  // ─── A document ─────────────────────────────────────────────────────────────
  ['/doc/$volumeId/$documentId', () => `doc/${volume}/d1`],
  ['/doc/$volumeId/$documentId, Cite', () => `doc/${volume}/d1?rail=cite`],
  ['/doc/$volumeId/$documentId, Research', () => `doc/${volume}/d1?rail=research`],
  ['/sources/$volumeId/$documentId', () => `sources/${volume}/d1`],
  ['/archival-neighbors', () => `archival-neighbors?volumeId=${volume}&documentId=d1`],
  ['/archival-collection', () => 'archival-collection?id=lot%3A66D204'],
  ['/graph', () => 'graph'],
  ['/graph/$volumeId', () => `graph/${volume}`],
  ['/graph/$volumeId, its documents', () => `graph/${volume}?show=documents`],
  ['/graph/$volumeId/$documentId', () => `graph/${volume}/d2`],
  ['/related/$volumeId/$documentId', () => `related/${volume}/d1`],
  // ─── Research ───────────────────────────────────────────────────────────────
  ['/research', () => 'research'],
  ['/research/notes', () => 'research/notes'],
  ['/research/history', () => 'research/history'],
  ['/projects/$projectId', (made) => `projects/${made.project}`],
  ['/visits', () => 'visits'],
  ['/visits/$planId', (made) => `visits/${made.visit}`],
  ['/collections', () => 'collections'],
  ['/collections/$collectionId', (made) => `collections/${made.collection}`],
  // ─── Tools ──────────────────────────────────────────────────────────────────
  ['/cloud', () => 'cloud'],
  ['/cloud, Sentiment', () => 'cloud?lens=sentiment'],
  ['/cloud, a document', () => `cloud?scope=${encodeURIComponent(`doc:${volume}/d1`)}`],
  ['/analytics/corpus', () => 'analytics/corpus'],
  ['/analytics/corpus, a term', () => 'analytics/corpus?term=treaties'],
  ['/analytics/people', () => 'analytics/people'],
  ['/analytics/people, the network', () => 'analytics/people?mode=network'],
  ['/analytics/cross-references', () => 'analytics/cross-references'],
  ['/analytics/archives', () => 'analytics/archives'],
  ['/analytics/semantic', () => 'analytics/semantic'],
  ['/analytics/semantic, the Timeline', () => 'analytics/semantic?show=chronology'],
  ['/analytics/semantic, the Cross-References', () => 'analytics/semantic?show=crossReferences'],
  ['/chronology', () => 'chronology'],
  ['/chronology, a range', () => 'chronology?from=1960-11-01&to=1960-11-30'],
  ['/about', () => 'about'],
  ['/about, the Geography', () => 'about?page=geography'],
  ['/about, the Sourcing', () => 'about?page=sourcing'],
  ['/about, the Administrations', () => 'about?page=administrations'],
  // ─── Settings ───────────────────────────────────────────────────────────────
  ['/settings/tags', () => 'settings/tags'],
  ['/settings/account', () => 'settings/account'],
  ['/settings/data', () => 'settings/data'],
  ['/settings/keys', () => 'settings/keys'],
  ['/settings/projects', () => 'settings/projects'],
  ['/settings/sessions', () => 'settings/sessions'],
  ['/settings/sessions/log', () => 'settings/sessions/log'],
  ['/settings/reading', () => 'settings/reading'],
  ['/settings/word-cloud', () => 'settings/word-cloud'],
  // ─── Administration ─────────────────────────────────────────────────────────
  ['/admin/status', () => 'admin/status'],
  ['/admin/jobs', () => 'admin/jobs'],
  ['/admin/library', () => 'admin/library'],
  ['/admin/corrections', () => 'admin/corrections'],
  ['/admin/semantic', () => 'admin/semantic'],
  ['/admin/users', () => 'admin/users'],
  ['/admin/teams', () => 'admin/teams'],
  ['/admin/backups', () => 'admin/backups'],
  ['/admin/keys', () => 'admin/keys'],
];

/** And those a team's space has, its own among them (S39c), which leads elsewhere from one's own. */
export const teamRoutes: typeof routes = [...routes, ['/settings/members', () => 'settings/members']];
