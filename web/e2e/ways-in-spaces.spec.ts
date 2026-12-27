// S42b's done-when (docs/PLAN.md) in a team's space, with the cast (cast.ts) in a team of this spec's own, Madrid Desk, which
// Maren manages, Eli edits and Vida views, and which is deleted after. By keyboard and with axe, Vida takes the reader's two ways
// out to the series, reads a slice of its dates, a facet's named volumes, a chart that failed once and Browse's Show All Volumes,
// as in their own space (ways.ts), and each page that follows is the team's. Eli sorts a collection of the team's by date,
// which says how many documents it moved, and undoes it, which leaves the order as it was; an Undo that comes after Maren has
// changed something else is refused, naming Maren, and is offered again over the order the sort left; and one that comes after
// Maren has changed the order is refused for good, that order standing. And Vida, who reads the collection, is offered no sort.
// scripts/compose-smoke --e2e runs it with spaces.spec.ts, on its server with accounts, and once: under a path, where an address
// has both that and the team's before it.
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { as, deleteTeam, makeTeam, password, signIn, visitor } from './cast';
import { expect, test, underPath } from './fixtures';
import { tabTo } from './keyboard';
import { getJSON, send } from './notes';
import { settled, volume } from './routes';
import { meanwhile, namedVolumes, onTheMap, showAllVolumes, sliceOfDates, tryAgain } from './ways';

test.skip(!password, 'needs FRUS_E2E_PASSWORD, as scripts/compose-smoke gives it');
test.skip(!underPath, 'the same pages as under a path');

interface Detail {
  id: string;
  entries: { id: string; kind: string; text?: string; volumeId: string; documentId: string }[];
}

/** Madrid Desk's id, and its collection's. */
let [madrid, letters] = ['', ''];
const inTeam = () => `teams/${madrid}/`;
const collection = () => `api/v1/spaces/${madrid}/collections/${letters}`;

const nicaragua = 'frus1894Nicaragua/d1';
const [first, second] = [`${volume}/d1`, `${volume}/d2`];
/** As the desk has them: the one document before the section and the two in it, out of the order of their dates. */
const arranged = [second, 'Later', first, nicaragua];
const byDate = [nicaragua, 'Later', first, second];
const moved = 'Sorted 3 documents by date. That moved 2 of them to another section.';

/** The collection's order, as the server has it. */
async function order(page: Page): Promise<string[]> {
  const { entries } = await getJSON<Detail>(page, collection());
  return entries.map((entry) => (entry.kind === 'heading' ? (entry.text ?? '') : `${entry.volumeId}/${entry.documentId}`));
}

test.beforeAll(async ({ browser, baseURL }) => {
  test.setTimeout(90_000);
  madrid = await makeTeam(browser, baseURL, 'Madrid Desk', { eli: 'editor', vida: 'viewer' });
  await as(browser, baseURL, 'eli', async (page) => {
    letters = ((await send(page, 'POST', `api/v1/spaces/${madrid}/collections`, { name: 'The desk’s letters' })) as { id: string }).id;
    const add = (...documents: string[]) =>
      send(page, 'POST', `${collection()}/documents`, { documents: documents.map((each) => ({ volumeId: each.split('/')[0], documentId: each.split('/')[1] })) });
    await add(second);
    const { entryIds } = (await send(page, 'POST', `${collection()}/blocks`, { kind: 'heading' })) as { entryIds: string[] };
    await send(page, 'PATCH', `${collection()}/entries/${entryIds[0]}`, { text: 'Later' });
    await add(first, nicaragua);
    expect(await order(page)).toEqual(arranged);
  });
});
test.afterAll(async ({ browser, baseURL }) => {
  if (madrid) await deleteTeam(browser, baseURL, madrid);
});

test('a viewer takes the reader’s ways to the series, each page the team’s', async ({ page }) => {
  test.setTimeout(300_000);
  await signIn(page, 'vida', `${inTeam()}browse`);
  await meanwhile(page, inTeam());
  await onTheMap(page, inTeam());
  await sliceOfDates(page, inTeam());
  await showAllVolumes(page, inTeam());
  await namedVolumes(page, inTeam());
  await tryAgain(page, inTeam());
});

test('an editor undoes a sort by date, which is refused where a teammate has changed the collection since', async ({ browser, baseURL }) => {
  test.setTimeout(120_000);
  const eli = await visitor(browser, baseURL, 'eli', /status of 409/);
  try {
    const { page } = eli;
    await page.goto(`${inTeam()}collections/${letters}`);
    const menu = page.getByRole('button', { name: 'Sort by Date', exact: true });
    const line = page.locator('.sort-line').getByRole('status');
    const undo = page.locator('.sort-line').getByRole('button', { name: 'Undo', exact: true });
    /** The rows, by the names of their menus. */
    const rows = () =>
      page.getByRole('list', { name: 'Contents' }).getByRole('button', { name: /^Actions: / }).evaluateAll((buttons) => buttons.map((button) => button.getAttribute('aria-label') ?? ''));
    await expect.poll(async () => (await rows()).length).toBe(4);
    const own = await rows();
    const [aNicaragua, aLater, aFirst, aSecond] = [own[3]!, own[1]!, own[2]!, own[0]!];
    const sort = async () => {
      if (!(await menu.evaluate((button) => button === document.activeElement))) await tabTo(page, menu);
      await page.keyboard.press('Enter');
      await expect(page.getByRole('menuitem', { name: 'Across the Whole Collection' })).toBeFocused();
      await page.keyboard.press('Enter');
      await expect(line).toHaveText(moved);
      await expect.poll(rows).toEqual([aNicaragua, aLater, aFirst, aSecond]);
      expect(await order(page)).toEqual(byDate);
    };
    const pressUndo = async () => {
      await tabTo(page, undo);
      await page.keyboard.press('Enter');
      await expect(menu).toBeFocused();
    };
    /** What Maren does to it meanwhile, from another browser. */
    const maren = (method: 'PATCH' | 'POST', path: string, body: unknown) => as(browser, baseURL, 'maren', (theirs) => send(theirs, method, `${collection()}${path}`, body));

    await sort();
    await axeCheck(page);
    await pressUndo();
    await expect.poll(() => order(page)).toEqual(arranged);
    await expect.poll(rows).toEqual(own);
    await expect(line).toHaveText('');
    await expect(undo).toHaveCount(0);

    // Of a change to something else: refused, and then made, from the collection as the page has read it since.
    await sort();
    await maren('PATCH', '', { subtitle: 'For the archive' });
    await pressUndo();
    const refusal = page.getByRole('alert');
    await expect(refusal).toHaveText(
      /^maren changed this collection at \d{1,2}:\d{2} [AP]M on [A-Z][a-z]{2} \d{1,2}, \d{4}, after this page read it, so your change wasn’t saved\. This page now shows it as it stands\.$/,
    );
    await expect(line).toHaveText(moved);
    expect(await order(page)).toEqual(byDate);
    await axeCheck(page);
    await pressUndo();
    await expect.poll(() => order(page)).toEqual(arranged);
    await expect(refusal).toHaveCount(0);

    // Of a change to the order: refused, with no more to undo, and the order is Maren's.
    await sort();
    const { entries } = await getJSON<Detail>(page, collection());
    await maren('POST', '/move', { entryId: entries[0]!.id, before: null });
    await pressUndo();
    await expect(refusal).toHaveText(/^maren changed this collection at /);
    await expect.poll(rows).toEqual([aLater, aFirst, aSecond, aNicaragua]);
    await expect(line).toHaveText('');
    await expect(undo).toHaveCount(0);
    expect(await order(page)).toEqual(['Later', first, second, nicaragua]);
    await axeCheck(page);
    expect(eli.problems).toEqual([]);
  } finally {
    await eli.context.close();
  }
});

test('a viewer reads the collection, and is offered no sort of it', async ({ page }) => {
  await signIn(page, 'vida', `${inTeam()}collections/${letters}`);
  await settled(page);
  await expect(page.getByRole('list', { name: 'Contents' }).getByRole('group', { name: /^Document / })).toHaveCount(3);
  await expect(page.getByRole('button', { name: 'Sort by Date' })).toHaveCount(0);
  await expect(page.locator('.sort-line')).toHaveText('');
  await axeCheck(page);
});
