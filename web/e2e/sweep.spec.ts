// The accessibility sweep (PLAN's S36c; SPEC, Accessibility and language): every route of the app, each as a reader
// finds it, with research of the test's own where a route shows research, and what each says of an address it cannot
// show. Each is held to axe, in light and in dark, and to what axe has no rule for: at 320 CSS pixels, a window of 1280 at
// 400%, only a map, a table or a figure scrolls sideways, and no words are cut off at an edge or drawn over others (WCAG
// 1.4.10); a walk by Tab from the top comes round, having met every control, its focus drawn each time and not covered
// (2.1.1, 2.1.2, 2.4.7, 2.4.11); the same of words with the window or the text at 200% (1.4.4); each control's name has the
// words it shows (2.5.3); and no link but the page's own is given as the current page (4.1.2). The names on a map, which
// touch as they move, are let off, each in the list beside it.
// With FRUS_E2E_AUDIT it makes the audit's every check there (audit.ts). At the root alone: a path before the addresses
// changes nothing a page shows.
import type { Page } from '@playwright/test';
import { currentElsewhere, type Finding, inTheDark, labelInName, reflow, twiceTheSize, walk } from './audit';
import { axeCheck, scan } from './axe';
import { expect, test, underPath } from './fixtures';
import { type Kept, kept, lists, removeNew } from './leftovers';
import { send } from './notes';

/** The research the sweep makes, by id, and deletes. */
interface Made {
  tag: string;
  note: string;
  project: string;
  collection: string;
  corpus: string;
  scope: string;
  visit: string;
  search: string;
}

test.skip(underPath, 'the same pages as at the root');

let made: Made;
let before: Kept | null = null;
test.beforeAll(async ({ browser, baseURL }) => {
  const page = await browser.newPage({ baseURL });
  await page.goto('collections');
  before = await kept(page);
  const post = async (path: string, body: unknown) => (await send(page, 'POST', path, body)) as { id: string };
  const document = 'api/v1/me/volumes/frus1961-63v06/documents/d1';
  const tag = await post(lists.tags, { name: 'Sweep: letters' });
  await send(page, 'PUT', `${document}/tags`, { tagIds: [tag.id] });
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
  const { entryIds } = (await send(page, 'POST', `${lists.collections}/${collection.id}/blocks`, { kind: 'heading' })) as { entryIds: string[] };
  await send(page, 'PATCH', `${lists.collections}/${collection.id}/entries/${entryIds[0]}`, { text: 'The first letters' });
  await send(page, 'POST', `${lists.collections}/${collection.id}/documents`, {
    documents: [
      { volumeId: 'frus1961-63v06', documentId: 'd1' },
      { volumeId: 'frus1961-63v06', documentId: 'd2' },
    ],
  });
  await send(page, 'POST', `${lists.collections}/${collection.id}/blocks`, { kind: 'prose' });
  const corpus = await post(lists['working-corpora'], { name: 'Sweep: treaties', search: 'keywords=treaties', reviewed: [] });
  const scope = await post(lists['volume-scopes'], { name: 'Sweep: Vienna', volumeIds: ['frus1961-63v06'] });
  const visit = await post(lists.visits, { name: 'Sweep: College Park' });
  const search = await post(lists['saved-searches'], { name: 'Sweep: treaties', search: 'keywords=treaties' });
  made = { tag: tag.id, note: note.id, project: project.id, collection: collection.id, corpus: corpus.id, scope: scope.id, visit: visit.id, search: search.id };
  await page.close();
});
test.afterAll(async ({ browser, baseURL }) => {
  // Of all it made, though making it stopped half way.
  if (!before) return;
  const page = await browser.newPage({ baseURL });
  await page.goto('collections');
  await removeNew(page, before);
  await page.close();
});

/** Once the screen has its heading and nothing more is on its way. */
async function settled(page: Page) {
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await expect(page.locator('main h1[data-loading="true"]')).toHaveCount(0);
  await page.waitForLoadState('networkidle');
}

/**
 * Whether what was found is of the names drawn on a map alone, each of which its list gives whole: two of them may touch, and
 * one may be cut short. A name of a map over anything else is found.
 */
const ofMapNames = ({ what }: Finding) => what.split('” and ').every((each) => /semantic-map-name|series-graph|archival-network/.test(each));

/** What every page is held to. */
async function held(page: Page) {
  const own = (findings: Finding[]) => findings.filter(({ inFrame }) => !inFrame).map(({ check, what }) => `${check}: ${what}`);
  await axeCheck(page);
  expect(await inTheDark(page, () => scan(page)), 'the page follows the system into the dark').toBe(true);
  // A line the app itself cuts short, with an ellipsis, is whole where it leads, or once it is opened.
  expect(own((await reflow(page)).filter((found) => found.check.includes('sideways') || (!/^(ellipsis|lines)/.test(found.what) && !ofMapNames(found))))).toEqual([]);
  expect(own((await walk(page)).findings)).toEqual([]);
  expect(own((await twiceTheSize(page)).filter((found) => !found.check.includes('sideways') && !ofMapNames(found)))).toEqual([]);
  expect(own(await labelInName(page))).toEqual([]);
  expect(await currentElsewhere(page)).toEqual([]);
}

const volume = 'frus1961-63v06';
const nobody = '00000000-0000-4000-8000-000000000000';

const routes: [string, (made: Made) => string][] = [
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

/** Addresses that name nothing the server holds, and what each shows in its place. */
const missing: [string, string][] = [
  ['an address of no route', 'nowhere'],
  ['a volume', 'browse/frus1999v99'],
  ['a section', `browse/${volume}/ch99`],
  ['a document', `doc/${volume}/d9999`],
  ['a document’s sources', `sources/${volume}/d9999`],
  ['a document’s graph', `graph/${volume}/d9999`],
  ['a document’s related documents', `related/${volume}/d9999`],
  ['an archival collection', 'archival-collection?id=nowhere'],
  ['a region', 'browse/clusters/9999'],
  ['an editors’ layer', 'browse/annotations/nowhere'],
  ['a corpus', `browse/corpora/${nobody}`],
  ['a scope', `browse/scopes/${nobody}`],
  ['a project', `projects/${nobody}`],
  ['an Archives Visit', `visits/${nobody}`],
  ['a collection', `collections/${nobody}`],
];

for (const [name, address] of routes) {
  test(`the sweep: ${name}`, async ({ page }) => {
    test.setTimeout(120_000);
    await page.goto(address(made));
    await settled(page);
    await held(page);
  });
}

for (const [name, address] of missing) {
  test(`the sweep: ${name} that is not here`, async ({ page, problems }) => {
    test.setTimeout(120_000);
    await page.goto(address);
    await settled(page);
    await held(page);
    // The server's 404s are what the page answers.
    expect(problems.filter((problem) => !/status of 404/.test(problem))).toEqual([]);
    problems.splice(0);
  });
}
