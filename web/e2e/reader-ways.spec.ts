// S42b's done-when (docs/PLAN.md) in one's own space, by keyboard, on Chromium with no axe violations; a team's is
// ways-in-spaces.spec.ts's, which takes the same steps (ways.ts). Against the image, with the synthetic export imported, which
// dates frus1961-63v06's d1 and d2, and with fixtures/tei mounted. Meanwhile opens Chronology on the week either side of d1's
// day, where both of them are; on a page with no date, and on one of a volume the server hasn't indexed, the tile stands
// dimmed, is the keyboard's to reach, and says why it opens nothing. On the Map is a menu of the series' three maps, each a
// link: the Timeline opens on d1's day, its decade in view; Show then gives the Cross-References on d1's card, and Meaning on
// its point. What the reader closes on one map stays closed, and Back leads to the document. For a document dated to a span
// of days the Timeline says why it has no day for it, and the Cross-References show it all the same. Browse's list, emptied by
// its checkbox alone, offers Show All Volumes; a facet's volumes are named; and a chart whose read of the index failed says so
// in its own place and is asked for again. A slice's dates are in semantic-map-tools.spec.ts, and Sort by Date's line and Undo
// in collections.spec.ts.
import { axeCheck } from './axe';
import { expect, test, textIn, underPath } from './fixtures';
import { tabTo } from './keyboard';
import { d1, meanwhile, namedVolumes, onTheMap, showAllVolumes, tiles, tryAgain } from './ways';

test('opens Chronology on the week around a document, and says why a page with no date has none', async ({ page }) => {
  test.setTimeout(90_000);
  await meanwhile(page);
});

test('opens a document on each of the series’ maps, which keep it as the reader goes from one to the next', async ({ page }) => {
  test.setTimeout(240_000);
  await onTheMap(page);

  // What the reader closes on one stays closed, and what they leave on another stays: the day goes, and the graph's card doesn't.
  const show = page.getByRole('group', { name: 'Show' });
  const day = page.getByRole('region', { name: 'November 9, 1960', exact: true });
  await show.getByRole('radio', { name: 'Timeline' }).check();
  await day.getByRole('button', { name: 'Dismiss' }).click();
  await expect(day).toHaveCount(0);
  await show.getByRole('radio', { name: 'Cross-References' }).check();
  await expect(page.locator('.series-graph-card').getByRole('heading', { level: 2 })).toHaveText(d1);
  await show.getByRole('radio', { name: 'Timeline' }).check();
  await expect(page.getByRole('list', { name: 'Timeline' })).toBeVisible();
  await expect(day).toHaveCount(0);
});

test('comes Back from a map to the document it was opened from', async ({ page }) => {
  test.skip(underPath, 'the same pages as at the root');
  test.setTimeout(90_000);
  await page.goto('doc/frus1961-63v06/d1');
  await tiles(page).getByRole('button', { name: 'On the Map', exact: true }).click();
  await page.getByRole('menuitem', { name: 'Cross-References', exact: true }).click();
  await expect(page).toHaveURL(/\?document=frus1961-63v06%2Fd1&show=crossReferences$/);
  await expect(page.locator('.series-graph-card').getByRole('heading', { level: 2 })).toHaveText(d1, { timeout: 60_000 });
  await page.goBack();
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d1$/);
  await expect(page.getByRole('heading', { level: 1, name: d1 })).toBeVisible();
});

test('says why the Timeline has no day for a document dated to a span, which the Cross-References show', async ({ page }) => {
  test.skip(underPath, 'the same pages as at the root');
  test.setTimeout(120_000);
  // Dated from November 9, 1960, to December 1, 1963.
  await page.goto('doc/frus1961-63v06/d20');
  await tabTo(page, tiles(page).getByRole('button', { name: 'On the Map', exact: true }));
  await page.keyboard.press('Enter');
  await page.keyboard.press('t');
  await expect(page.getByRole('menuitem', { name: 'Timeline', exact: true })).toBeFocused();
  await page.keyboard.press('Enter');
  const notice = page.getByRole('region', { name: 'This document has no day on the Timeline' });
  await expect(notice).toBeVisible({ timeout: 60_000 });
  await expect(
    textIn(notice, 'The Timeline draws only documents dated to a single day. It leaves out those dated to a span of days, months, or years, and those with no date.'),
  ).toBeVisible();
  await expect(page.getByRole('status').filter({ hasText: /^This document has no day on the Timeline$/ })).toHaveCount(1);
  await expect(page.locator('.series-day-card')).toHaveCount(0);
  await axeCheck(page);

  await tabTo(page, page.getByRole('group', { name: 'Show' }).getByRole('radio', { name: 'Timeline' }));
  await page.keyboard.press('ArrowRight');
  const card = page.locator('.series-graph-card');
  await expect(textIn(card, 'frus1961-63v06 · d20', { exact: true })).toBeVisible({ timeout: 60_000 });
  await expect(notice).toHaveCount(0);

  // Back on the Timeline it is said again, until it is dismissed, which leaves the keyboard on the first decade.
  await page.keyboard.press('ArrowLeft');
  await expect(notice).toBeVisible();
  await tabTo(page, notice.getByRole('button', { name: 'Dismiss' }));
  await page.keyboard.press('Enter');
  await expect(notice).toHaveCount(0);
  await expect(page.getByRole('list', { name: 'Timeline' }).getByRole('button').first()).toBeFocused();
});

test('shows all volumes where the checkbox alone hides them, names a facet’s volumes, and asks for a failed chart again', async ({ page }) => {
  test.skip(underPath, 'the same pages as at the root');
  test.setTimeout(90_000);
  await showAllVolumes(page);
  await namedVolumes(page);
  await tryAgain(page);
});
