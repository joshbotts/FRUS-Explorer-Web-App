// The steps of S42b's done-when (docs/PLAN.md) that are the same in one's own space and in a team's, by keyboard and with axe,
// for reader-ways.spec.ts and ways-in-spaces.spec.ts. `at` is what stands before each address: nothing in one's own space, and
// the team's path in a team's, where every page that follows stays in it. The server has the synthetic export's index, which
// dates frus1961-63v06's d1 and d2, and fixtures/tei.
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, textIn } from './fixtures';
import { said, tabTo } from './keyboard';

export const d1 = '1. Telegram From the Embassy in the Soviet Union';

/** The tiles over the reader's page. */
export const tiles = (page: Page) => page.getByRole('group', { name: 'Document' });

/** `address`, at the end of an address in the space. */
const ending = (at: string, address: string) => new RegExp(`/${at}${address.replace(/[.?+]/g, '\\$&')}$`);

/** Meanwhile, on a document with a day, and on two pages with none. */
export async function meanwhile(page: Page, at = '') {
  await page.goto(`${at}doc/frus1961-63v06/d1`);
  const tile = tiles(page).getByRole('link', { name: 'Meanwhile', exact: true });
  const week = ending(at, 'chronology?from=1960-11-02&to=1960-11-16');
  await expect(tile).toHaveAttribute('href', week);
  await expect(tile).toHaveAttribute('title', 'Show the documents dated within a week of this one, in Chronology');
  await tabTo(page, tile);
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(week);
  await expect(page.getByRole('heading', { level: 1, name: 'Chronology' })).toBeFocused();
  await expect(page.getByLabel('From', { exact: true })).toHaveValue('1960-11-02');
  await expect(page.getByLabel('To', { exact: true })).toHaveValue('1960-11-16');
  await expect(textIn(page, '2 documents', { exact: true })).toBeVisible();
  await expect(page.getByRole('link', { name: d1 })).toBeVisible();
  await expect(page.getByRole('link', { name: '2. Memorandum of Conversation' })).toBeVisible();
  await axeCheck(page);

  // The volume's index has no date; and this server holds the third volume's TEI without having indexed it.
  for (const [address, why] of [
    ['doc/frus1961-63v06/index', 'This document has no date, so there’s no week to show'],
    ['doc/frus1969-76ve09p1/d12', 'This server hasn’t indexed this volume, so there’s no week to show'],
  ] as const) {
    await page.goto(at + address);
    await expect(tile).toHaveAttribute('title', why);
    await expect(tile).toHaveAttribute('aria-disabled', 'true');
    await expect(tile).not.toHaveAttribute('href', /./);
    await tabTo(page, tile);
    await axeCheck(page);
    await page.keyboard.press('Enter');
    await expect(page.locator('.reader-main .notice')).toHaveText(`${why}.`);
    await expect(tile).toBeFocused();
    await expect(page).toHaveURL(ending(at, address));
    await axeCheck(page);
  }
}

/** On the Map: its menu, the Timeline on the document's day, the Cross-References on its card and Meaning on its point. */
export async function onTheMap(page: Page, at = '') {
  await page.goto(`${at}doc/frus1961-63v06/d1`);
  await tabTo(page, tiles(page).getByRole('button', { name: 'On the Map', exact: true }));
  await page.keyboard.press('Enter');
  const menu = page.getByRole('menu', { name: 'On the Map' });
  await expect(menu.getByRole('menuitem')).toHaveText(['Meaning', 'Timeline', 'Cross-References']);
  await expect(menu.getByRole('menuitem', { name: 'Meaning', exact: true })).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('ArrowDown');
  const item = menu.getByRole('menuitem', { name: 'Timeline', exact: true });
  const timeline = ending(at, 'analytics/semantic?document=frus1961-63v06%2Fd1&show=chronology');
  await expect(item).toBeFocused();
  await expect(item).toHaveAttribute('href', timeline);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(timeline);

  // The document's day: its card, said, and its decade among those the frame shows.
  const day = page.getByRole('region', { name: 'November 9, 1960', exact: true });
  await expect(day.getByRole('heading', { level: 2 })).toBeVisible({ timeout: 60_000 });
  await expect(textIn(day, /^[\d,]+ documents? dated to this day$/)).toBeVisible();
  await expect(page.getByRole('status').filter({ hasText: /^November 9, 1960\. / })).toHaveCount(1);
  const sixties = page.getByRole('list', { name: 'Timeline' }).getByRole('listitem').filter({ has: page.getByRole('button', { name: /^1960s: / }) });
  /** How far the 1960s' row stands past the top or the foot of the frame that scrolls it, in pixels. */
  const past = () =>
    sixties.evaluate((row) => {
      const [own, frame] = [row.getBoundingClientRect(), row.closest('.series-timeline-frame')!.getBoundingClientRect()];
      return Math.max(frame.top - own.top, own.bottom - frame.bottom);
    });
  await expect.poll(past, { message: 'the 1960s’ row in view, whole' }).toBeLessThanOrEqual(0.5);
  await axeCheck(page);

  // Show, by its arrow keys: the Cross-References, on the document's own card, the camera brought to it.
  const show = page.getByRole('group', { name: 'Show' });
  await tabTo(page, show.getByRole('radio', { name: 'Timeline' }));
  await page.keyboard.press('ArrowRight');
  await expect(show.getByRole('radio', { name: 'Cross-References' })).toBeFocused();
  const graph = page.locator('.series-graph-frame');
  await expect(graph).toHaveAttribute('data-view', /^33\.333 /, { timeout: 60_000 });
  const card = page.locator('.series-graph-card');
  await expect(card.getByRole('heading', { level: 2 })).toHaveText(d1);
  await expect(textIn(card, 'frus1961-63v06 · d1', { exact: true })).toBeVisible();
  await expect(said(page)).toContainText(d1);
  await expect(graph).toHaveAttribute('data-names', 'laid-out', { timeout: 30_000 });
  await axeCheck(page);

  // Meaning, two back, past the Timeline, which still has the day: the document's point, marked, and its card.
  await page.keyboard.press('ArrowLeft');
  await expect(day).toBeVisible();
  await page.keyboard.press('ArrowLeft');
  const map = page.locator('.semantic-map-frame');
  await expect(map).toHaveAttribute('data-view', '33.333 -19710 -219', { timeout: 60_000 });
  await expect(map).toHaveAttribute('data-marker', '-19710 -219');
  await expect(page.getByRole('region', { name: /· d1$/ })).toBeVisible();
  await expect(map).toHaveAttribute('data-names', 'laid-out');
  await axeCheck(page);
  await expect(page).toHaveURL(ending(at, 'analytics/semantic?document=frus1961-63v06%2Fd1'));
}

/** Browse's list that the checkbox alone empties, and its Show All Volumes. */
export async function showAllVolumes(page: Page, at = '') {
  await page.goto(`${at}browse?subseries=1969-76&indexed=true`);
  const showAll = page.getByRole('button', { name: 'Show All Volumes', exact: true });
  await expect(textIn(page, 'This list shows indexed volumes only, and none of these is indexed on this server.')).toBeVisible();
  await tabTo(page, showAll);
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(showAll).toHaveCount(0);
  const only = page.getByRole('checkbox', { name: 'Indexed on this server' });
  await expect(only).toBeFocused();
  await expect(only).not.toBeChecked();
  await expect(page).toHaveURL(ending(at, 'browse?subseries=1969-76'));
  await expect(page.getByRole('list', { name: 'All Volumes' }).getByRole('listitem').first()).toBeVisible();
  await expect(page.getByRole('combobox', { name: 'Subseries' })).toHaveValue('1969-76');
}

/** A chart of Cross-Reference Analytics whose read of the index failed, with the others beside it, and its Try Again. */
export async function tryAgain(page: Page, at = '') {
  const why = 'This server couldn’t count these references, because the search index didn’t answer. Try again in a moment.';
  const references = /\/api\/v1\/analytics\/cross-references(\?|$)/;
  let failing = true;
  await page.route(references, async (route) => {
    const response = await route.fetch();
    const answer = (await response.json()) as { ranking: object };
    if (failing) answer.ranking = { ...answer.ranking, empty: why, failed: true };
    await route.fulfill({ status: 200, headers: { 'content-type': 'application/json' }, body: JSON.stringify(answer) });
  });
  await page.goto(`${at}analytics/cross-references`);
  const failure = page.getByRole('alert').filter({ hasText: 'This Chart Didn’t Load' });
  await expect(failure).toHaveCount(1);
  await expect(textIn(failure, why, { exact: true })).toBeVisible();
  // The rest of the page is there, each part saying its own.
  for (const name of ['Most-Referenced Documents', 'References per Document', 'Volume Citation Heat Matrix', 'Landmark Documents (Influence)']) {
    await expect(page.getByRole('heading', { level: 2, name })).toBeVisible();
  }
  const again = failure.getByRole('button', { name: 'Try Again' });
  await tabTo(page, again);
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(said(page)).toHaveText(why);
  await expect(again).toBeFocused();
  failing = false;
  await page.keyboard.press('Enter');
  await expect(failure).toHaveCount(0);
  await expect(page.getByRole('heading', { level: 2, name: 'Most-Referenced Documents' })).toBeFocused();
  await axeCheck(page);
  await page.unroute(references);
}

/** A facet's volumes, named, one of them staged. */
export async function namedVolumes(page: Page, at = '') {
  await page.goto(`${at}search?keywords=negotiating+OR+canal&panel=facets`);
  const panel = page.getByRole('complementary', { name: 'Result-set facets' });
  await tabTo(page, panel.getByRole('button', { name: 'Volumes' }), 80);
  await page.keyboard.press('Enter');
  const volume = panel.getByRole('button', { name: /^Kennedy-Khrushchev Exchanges · 1961-63 v6 2, / });
  await expect(volume).toHaveAccessibleName('Kennedy-Khrushchev Exchanges · 1961-63 v6 2, Not selected');
  await tabTo(page, volume);
  await page.keyboard.press('Enter');
  await expect(volume).toHaveAccessibleName('Kennedy-Khrushchev Exchanges · 1961-63 v6 2, Included');
  await axeCheck(page);
  await tabTo(page, panel.getByRole('button', { name: 'Apply' }));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(new RegExp(`/${at}search\\?(?:[^#]*&)?volumeIds=frus1961-63v06(&|$)`));
  await expect(page.getByRole('list', { name: 'Results' }).getByRole('listitem')).toHaveCount(2);
}

/** A slice of the semantic map, by its address: each document at its own date, and those from before 1860 in the strip. */
export async function sliceOfDates(page: Page, at = '') {
  await page.goto(`${at}analytics/semantic?from=frus1961-63v06&to=frus1969-76v12`);
  const map = page.locator('.semantic-map-frame');
  await expect(map).toHaveAttribute('data-layout', 'slice:frus1961-63v06|frus1969-76v12', { timeout: 60_000 });
  await expect(page.locator('.semantic-slice-tick')).toHaveText(['1875', '1900', '1925', '1950', '1975']);
  await expect(page.locator('.semantic-slice-strip')).toHaveText(/^\d{3} dated before 1860$/);
  await expect(page.locator('.semantic-map-caveat')).toContainText('Up and down is each document’s date, with later dates higher.');
  await axeCheck(page);
}
