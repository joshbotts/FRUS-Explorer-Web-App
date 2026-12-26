// S24h's done-when (docs/PLAN.md): Playwright changes a control by keyboard and reads the table, on Chromium, with no axe
// violations. Against the image with the synthetic export imported; every surface here but Your Library reads the bundled
// data, which needs nothing indexed. Archival Analytics opens from the header's Analytics menu: the Collections ranking's
// era and unit are changed by keyboard, each read back from the table beside the chart, its CSV carries the kit's method
// block, and the full list opens under the name of what it lists; the Network's list box is walked by keyboard, a partner
// shown in the dock and closed, and its focus picker says where its list stops; the Flows and Your Library modes are
// opened by keyboard. About the Series opens from the same menu: its pages are reached by keyboard,
// Geographic Emphasis's table read, and Administration Profiles' documents dated to a span turned on by keyboard and read
// back; and one decade alone is drawn, and a scope whose volumes print no source notes says so and is left (S38a).
import { readFile } from 'node:fs/promises';
import type { Locator, Page } from '@playwright/test';
import { figureContrast, inTheDark } from './audit';
import { axeCheck } from './axe';
import { expect, test, textIn } from './fixtures';
import { backTabTo, said, tabTo } from './keyboard';

/** Leaves the unit, the weight and the link strength as this browser kept them. */
async function forget(page: Page): Promise<void> {
  await page.evaluate(() => {
    for (const key of ['frus.archivalAnalytics.unitLens', 'frus.archivalAnalytics.weight', 'frus.archivalAnalytics.edgeMeasure']) localStorage.removeItem(key);
  });
}

/** A table's header and rows, as text. */
async function rows(table: Locator): Promise<string[][]> {
  await expect(table.locator('tr').first()).toBeVisible();
  return table
    .locator('tr')
    .evaluateAll((elements) => elements.map((row) => [...row.querySelectorAll('th, td')].map((cell) => (cell.textContent ?? '').trim())));
}

/** Opens an item of the header's Analytics menu by keyboard: `steps` presses of ArrowDown, or End for the last. */
async function openFromMenu(page: Page, item: string, steps: number | 'end'): Promise<void> {
  const menu = page.getByRole('navigation', { name: 'Main' }).getByRole('button', { name: 'Analytics' });
  await tabTo(page, menu);
  await page.keyboard.press('Enter');
  if (steps === 'end') await page.keyboard.press('End');
  else for (let step = 0; step < steps; step += 1) await page.keyboard.press('ArrowDown');
  await expect(page.getByRole('menuitem', { name: item })).toBeFocused();
  await page.keyboard.press('Enter');
}

test('changes the era and the unit by keyboard and reads the ranking, then walks the network and opens the other modes', async ({ page }) => {
  test.setTimeout(120_000);
  await page.goto('search');
  await forget(page);
  try {
    await openFromMenu(page, 'Archival Analytics', 3);
    await expect(page).toHaveURL(/analytics\/archives$/);
    await expect(page.getByRole('heading', { level: 1, name: 'Archival Analytics' })).toBeFocused();
    await expect(page.getByRole('heading', { level: 2, name: 'Top collections by era' })).toBeVisible();
    const ranking = page.getByRole('table', { name: 'Top collections by era' });
    const before = await rows(ranking);
    expect(before[0]).toEqual(['Archival unit', 'Custodian', 'Documents']);
    expect(before).toHaveLength(13);
    await expect(textIn(page, /^The volumes for 1948–1960 have [\d,]+ source notes\. The 12 bars below account for /)).toBeVisible();
    await expect(page.getByRole('img', { name: 'Top collections by era. The table beside the chart lists its numbers.' }).locator('svg')).toBeVisible();
    await axeCheck(page);

    // The era, by keyboard: ArrowDown moves from 1948–1960 to 1961–1968, and the ranking is the new era's.
    const era = page.getByLabel('Era', { exact: true });
    await tabTo(page, era);
    await page.keyboard.press('ArrowDown');
    await expect(page).toHaveURL(/band=2/);
    await expect(textIn(page, /^The volumes for 1961–1968 have [\d,]+ source notes\. The 12 bars below account for /)).toBeVisible();
    await expect.poll(async () => (await rows(ranking))[1]).not.toEqual(before[1]);
    await expect(era).toBeFocused();
    // The focus stays on the era, so that the chart and the table changed is said (S36c).
    await expect(said(page)).toHaveText('The charts are updated.');

    // The unit, by keyboard: the central-file classes, ranked under their own title.
    const unit = page.getByLabel('Show', { exact: true });
    await tabTo(page, unit);
    await page.keyboard.press('ArrowDown');
    await expect(page).toHaveURL(/lens=centralFileClasses/);
    const classes = page.getByRole('table', { name: 'Top central-file classes by era' });
    await expect.poll(async () => (await rows(classes)).length).toBeGreaterThan(1);
    expect((await rows(classes))[0]).toEqual(['Archival unit', 'Custodian', 'Documents']);
    await axeCheck(page);

    // The ranking's CSV, its method block the kit's.
    const exportMenu = page.getByRole('button', { name: 'Export' }).first();
    await tabTo(page, exportMenu);
    await page.keyboard.press('Enter');
    await expect(page.getByRole('menuitem', { name: 'Chart data (CSV)…' })).toBeFocused();
    const saving = page.waitForEvent('download');
    await page.keyboard.press('Enter');
    const csv = await saving;
    // Named by the kit's title for the export, the lens and the era.
    expect(csv.suggestedFilename()).toMatch(/^FRUS-Analytics-Central-file-classes-by-era-1961-1968-\d{4}-\d{2}-\d{2}\.csv$/);
    const text = await readFile(await csv.path(), 'utf8');
    // Each line of the method is one cell, beside its mark.
    expect(text).toContain('\n#,"Figure: Central-file classes by era — 1961–1968"\n');
    expect(text).toContain('\nArchival unit,Custodian,Documents\n');
    await expect(page.getByRole('alert')).toHaveCount(0);

    // The full list, by keyboard: named for the classes it lists, with the keyboard on its heading, and closed again.
    const showAll = page.getByRole('button', { name: /^Show all [\d,]+ classes in this era$/ });
    await tabTo(page, showAll);
    await page.keyboard.press('Enter');
    await expect(page.getByRole('heading', { level: 3, name: 'All Classes' })).toBeFocused();
    await expect(textIn(page, /^[\d,]+ classes · 1961–1968$/)).toBeVisible();
    await expect(textIn(page, 'Ranked by documents, as in the chart.')).toBeVisible();
    await axeCheck(page);
    await tabTo(page, page.getByRole('button', { name: 'Done', exact: true }));
    await page.keyboard.press('Enter');
    await expect(showAll).toBeFocused();
    await expect(page.getByRole('heading', { level: 3, name: 'All Classes' })).toHaveCount(0);

    // The Network, by keyboard: back from the full list's button to the mode's radio, then the canvas's list box, a
    // partner shown in the dock and closed.
    const collections = page.getByRole('radio', { name: 'Collections', exact: true });
    await backTabTo(page, collections);
    await page.keyboard.press('ArrowRight');
    await expect(page.getByRole('radio', { name: 'Network', exact: true })).toBeChecked();
    await expect(page).toHaveURL(/mode=network/);
    const network = page.getByRole('listbox', { name: /^Collections cited in the same volumes as / });
    await expect(network).toBeAttached();
    await expect(textIn(page, 'Select a circle or a square to see its link')).toBeVisible();
    await tabTo(page, network);
    const first = network.getByRole('option').first();
    await expect(network).toHaveAttribute('aria-activedescendant', (await first.getAttribute('id')) ?? '');
    await page.keyboard.press('ArrowDown');
    const second = network.getByRole('option').nth(1);
    await expect(network).toHaveAttribute('aria-activedescendant', (await second.getAttribute('id')) ?? '');
    await page.keyboard.press('Enter');
    await expect(second).toHaveAttribute('aria-selected', 'true');
    await expect(textIn(page.locator('.archival-dock'), /^Both this (collection|class) and .+ are cited in \d+ volumes\. /)).toBeVisible();
    const neighbourhood = page.getByRole('table', { name: /^Collections cited in the same volumes as / });
    expect((await rows(neighbourhood))[0]).toEqual(['Archival unit', 'Kind', 'Custodian', 'Shared volumes', 'Shared documents', 'Share of strongest link']);
    await axeCheck(page);
    // The network's words, which axe doesn't read in a drawing: 4.5 to 1 in light and in dark (WCAG 1.4.3; PLAN's S36c).
    expect(await figureContrast(page)).toEqual([]);
    await inTheDark(page, async () => expect(await figureContrast(page)).toEqual([]));
    await page.keyboard.press('Escape');
    await expect(textIn(page, 'Select a circle or a square to see its link')).toBeVisible();

    // The focus picker, by keyboard: its list stops, and says so, and a search it holds whole says how many it found.
    const focus = page.getByRole('button', { name: /^Focus: / });
    await backTabTo(page, focus);
    await page.keyboard.press('Enter');
    const picker = page.getByRole('dialog', { name: 'Focus Collection' });
    await expect(picker.getByRole('searchbox')).toBeFocused();
    await expect(picker.getByRole('status')).toHaveText(
      'The list stops at 200 collections, the ones that the most volumes cite. To find another, search for its name.',
    );
    await expect(picker.getByRole('listitem')).toHaveCount(200);
    await axeCheck(page);
    await page.keyboard.type('whitman');
    await expect(picker.getByRole('status')).toHaveText('5 collections');
    await expect(picker.getByRole('listitem')).toHaveCount(5);
    await page.keyboard.press('Escape');
    await expect(focus).toBeFocused();

    // The Flows: the pairs of collections with the most references, and their table.
    await backTabTo(page, page.getByRole('radio', { name: 'Network', exact: true }));
    await page.keyboard.press('ArrowRight');
    await expect(page).toHaveURL(/mode=flows/);
    await expect(page.getByRole('heading', { level: 2, name: 'The pairs with the most references' })).toBeVisible();
    const pairs = page.getByRole('table', { name: 'The pairs with the most references' });
    expect((await rows(pairs))[0]).toEqual(['From', 'To', 'References']);
    await axeCheck(page);

    // Your Library, over the served index: its cards, or its empty state.
    await tabTo(page, page.getByRole('radio', { name: 'Flows', exact: true }));
    await page.keyboard.press('ArrowRight');
    await expect(page).toHaveURL(/mode=yourLibrary/);
    await expect(
      page.getByRole('heading', { level: 2, name: 'Where your documents come from' }).or(page.getByRole('heading', { level: 2, name: 'No Source Notes Yet' })),
    ).toBeVisible();
    await axeCheck(page);
  } finally {
    await forget(page);
  }
});

test('reaches About the Series by keyboard, reads its tables, and turns on the documents dated to a span', async ({ page }) => {
  test.setTimeout(120_000);
  await page.goto('search');
  await openFromMenu(page, 'About the Series', 'end');
  await expect(page).toHaveURL(/\/about$/);
  await expect(page.getByRole('heading', { level: 1, name: 'About the Series' })).toBeFocused();
  await expect(page.getByRole('heading', { level: 2, name: 'Production & Timeliness' })).toBeVisible();
  const lag = page.getByRole('table', { name: 'Publication lag over time' });
  await expect.poll(async () => (await rows(lag)).length).toBeGreaterThan(100);
  await expect(page.getByRole('img', { name: 'Publication lag over time. The table beside the chart lists its numbers.' }).locator('svg')).toBeVisible();
  await axeCheck(page);

  // Geographic Emphasis, by keyboard: its overall regional table.
  const pages = page.getByRole('navigation', { name: 'About the Series pages' });
  await tabTo(page, pages.getByRole('link', { name: 'Geographic Emphasis' }));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/page=geography/);
  const totals = page.getByRole('table', { name: 'Overall regional emphasis' });
  await expect.poll(async () => (await rows(totals)).length).toBeGreaterThan(5);
  expect((await rows(totals))[0]).toEqual(['Region', 'Volumes']);
  expect((await rows(totals))[1]?.[0]).toBe('Europe');
  await expect(textIn(page.getByRole('region', { name: 'Regional emphasis over time' }), 'The 1990s have one volume so far.')).toBeVisible();
  await axeCheck(page);

  // Administration Profiles, by keyboard: the documents dated to a span counted, and the documents' table counting them.
  await tabTo(page, pages.getByRole('link', { name: 'Administration Profiles' }));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/page=administrations/);
  const documents = page.getByRole('table', { name: 'Documents per administration' });
  await expect.poll(async () => (await rows(documents)).length).toBeGreaterThan(20);
  const counted = await rows(documents);
  const notes = page.getByRole('checkbox', { name: 'Include documents dated to a span' });
  await tabTo(page, notes);
  await page.keyboard.press('Space');
  await expect(page).toHaveURL(/notes=on/);
  await expect.poll(async () => (await rows(documents)).slice(1)).not.toEqual(counted.slice(1));
  await expect(notes).toBeChecked();
  await expect(said(page)).toHaveText('The charts are updated.');
  await expect(page.getByRole('heading', { level: 3, name: 'Administration detail' })).toBeVisible();
  await axeCheck(page);
});

test('draws one decade of About the Series as a bar, and says that a scope has no source notes under the menu that leaves it', async ({ page }) => {
  test.setTimeout(120_000);
  // An area of one decade has no width, so the chart draws a bar, eight of the axis's ten years wide, with its year under it.
  await page.goto('about?page=geography&from=1950&to=1959');
  const trend = page.getByRole('region', { name: 'Regional emphasis over time' });
  const bar = trend.locator('svg .mark-rect.role-mark path').first();
  await expect(bar).toBeVisible();
  const [wide, plot] = [(await bar.boundingBox())!.width, (await trend.locator('svg').boundingBox())!.width];
  expect(wide).toBeGreaterThan(plot / 2);
  expect((await trend.locator('svg .role-axis-label text').allTextContents()).filter((label) => /^\d{4}$/.test(label))).toEqual(['1950']);
  // Years that cut the decade: the line under the chart says that it is counted whole.
  await page.goto('about?page=geography&from=1953&to=1958');
  await expect(textIn(trend, 'By decade, this chart counts whole decades, so it includes years outside 1953–1958.')).toBeVisible();

  // The volumes for 1861 print no source notes: the page says so and keeps the menu and the years, and the button beside
  // the menu brings the charts back.
  await page.goto('about?page=sourcing&subseries=1861');
  await expect(page.getByRole('heading', { level: 3, name: 'No Source Notes in This Scope' })).toBeVisible();
  await expect(page.getByRole('spinbutton', { name: 'Start year' })).toBeVisible();
  await expect(textIn(page, 'Categories: all')).toHaveCount(0);
  await axeCheck(page);
  await tabTo(page, page.getByRole('button', { name: 'Reset scope to the whole series' }));
  await page.keyboard.press('Enter');
  await expect(page).not.toHaveURL(/subseries=/);
  await expect(page.getByRole('table', { name: 'Archival provenance over time' })).toBeVisible();
  await expect(said(page)).toHaveText('The charts are updated.');
});
