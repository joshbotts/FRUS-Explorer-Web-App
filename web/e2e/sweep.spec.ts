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
import { type Kept, kept, removeNew } from './leftovers';
import { type Made, makeResearch, routes, settled, volume } from './routes';

test.skip(underPath, 'the same pages as at the root');

let made: Made;
let before: Kept | null = null;
test.beforeAll(async ({ browser, baseURL }) => {
  const page = await browser.newPage({ baseURL });
  await page.goto('collections');
  before = await kept(page);
  made = await makeResearch(page);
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

const nobody = '00000000-0000-4000-8000-000000000000';

/** Addresses that name nothing the server holds, and what each shows in its place. */
const missing: [string, string][] = [
  ['an address of no route', 'nowhere'],
  ['a volume', 'browse/frus1999v99'],
  ['a section', `browse/${volume}/ch99`],
  ['a document', `doc/${volume}/d9999`],
  ['a document’s sources', `sources/${volume}/d9999`],
  ['a volume’s graph', 'graph/frus1999v99'],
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
