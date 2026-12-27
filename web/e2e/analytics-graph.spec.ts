// S24g's done-when (docs/PLAN.md): Playwright changes a control by keyboard and reads the table, on Chromium, with no axe
// violations. Against the image with the synthetic export imported, whose one person of the rollup, Khrushchev, is
// mentioned in frus1961-63v06's d1 and d2 of November 1960: Person Analytics opens from the header's Analytics menu, he
// is added to the comparison from his row of the ranking, and Values and By decade are changed, by keyboard, each read
// back from the table beside the chart, with what the page says of the years few volumes tag and of a decade the years cut;
// the ranking's CSV carries the kit's method block; and Cross-Reference Analytics, which the export's three documents give
// no reference to chart, says so. Since S42a an address names whom it compares, or whom its network is around, by name as well
// as number, and finds them by name where the number has gone to someone else, or says it leaves them out. With
// FRUS_E2E_GRAPH, on the smoke test's Standalone server, whose index holds the three
// fixture volumes, References made is turned on by keyboard and read from References per Document's table, and the
// co-mention network is walked by keyboard: a partner shown in the dock, closed, explored, and Back. The file's name ends as
// the graph spec's does, so the smoke test's graph step, which runs that spec on that server, runs this one's second test
// beside it.
import { readFile } from 'node:fs/promises';
import type { Locator, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, test, textIn } from './fixtures';
import { backTabTo, said, tabTo } from './keyboard';

const standalone = !!process.env.FRUS_E2E_GRAPH;

/** Leaves Values as this browser kept them. */
async function forget(page: Page): Promise<void> {
  await page.evaluate(() => localStorage.removeItem('frus.personAnalytics.normalizationMode'));
}

/** A table's header and rows, as text. */
async function rows(table: Locator): Promise<string[][]> {
  await expect(table.locator('tr').first()).toBeVisible();
  return table
    .locator('tr')
    .evaluateAll((elements) => elements.map((row) => [...row.querySelectorAll('th, td')].map((cell) => (cell.textContent ?? '').trim())));
}

async function openFromMenu(page: Page, item: string, steps: number): Promise<void> {
  const menu = page.getByRole('navigation', { name: 'Main' }).getByRole('button', { name: 'Analytics' });
  await tabTo(page, menu);
  await page.keyboard.press('Enter');
  for (let step = 0; step < steps; step += 1) await page.keyboard.press('ArrowDown');
  await expect(page.getByRole('menuitem', { name: item })).toBeFocused();
  await page.keyboard.press('Enter');
}

test('compares a person by keyboard, changes the values and the decades, and reads the tables', async ({ page }) => {
  test.skip(standalone, 'runs on the synthetic export');
  test.setTimeout(90_000);
  await page.goto('search');
  await forget(page);
  try {
    await openFromMenu(page, 'Person Analytics', 1);
    await expect(page).toHaveURL(/analytics\/people$/);
    await expect(page.getByRole('heading', { level: 1, name: 'Person Analytics' })).toBeFocused();
    await expect(page.getByRole('heading', { level: 2, name: 'Most-Mentioned People' })).toBeVisible();
    const ranking = page.getByRole('table', { name: 'Most-Mentioned People' });
    expect(await rows(ranking)).toEqual([
      ['Rank', 'Person', 'Chart label', 'Person id', 'Dated documents that name the person'],
      ['1', 'Khrushchev, Nikita Sergeyevich', 'Khrushchev, Nikita Sergeyevich', '1', '2'],
    ]);
    await expect(textIn(page, 'Add up to 5 people — from the ranking above or the search field — to compare how often each is tagged over time.')).toBeVisible();
    await expect(page.getByRole('img', { name: 'Most-Mentioned People. The table beside the chart lists its numbers.' }).locator('svg')).toBeVisible();
    // The years start before 1952, and each chart of people on show says what its counts leave out.
    const sparse = textIn(page, 'The editors tagged people in few volumes for the years before 1952, so people from those years are missing or undercounted.');
    await expect(sparse).toHaveCount(1);
    await axeCheck(page);

    // He joins the comparison from his row, by keyboard.
    const compare = ranking.getByRole('button', { name: 'Khrushchev, Nikita Sergeyevich', exact: true });
    await tabTo(page, compare);
    await page.keyboard.press('Enter');
    await expect(page).toHaveURL(/people=1\+Khrushchev%2C\+Nikita\+Sergeyevich(&|$)/);
    await expect(compare).toHaveAttribute('aria-pressed', 'true');
    const trajectories = page.getByRole('table', { name: 'Mention Trajectories' });
    await expect.poll(async () => (await rows(trajectories)).length).toBe(2);
    expect(await rows(trajectories)).toEqual([
      ['Person', 'Person id', 'Year', 'Dated documents that name the person', 'Dated documents in period', 'Plotted value'],
      ['Khrushchev, Nikita Sergeyevich', '1', '1960', '2', '2', '2'],
    ]);
    await expect(sparse).toHaveCount(2);
    await expect(page.getByRole('button', { name: 'Remove Khrushchev, Nikita Sergeyevich from comparison' })).toBeVisible();
    await axeCheck(page);

    // Values, by keyboard: the arrow keys move from Raw count to % of documents, a share of 1960's two dated documents.
    const raw = page.getByRole('radio', { name: 'Raw count', exact: true });
    await tabTo(page, raw);
    await expect(raw).toBeChecked();
    await page.keyboard.press('ArrowRight');
    await expect(page.getByRole('radio', { name: '% of documents', exact: true })).toBeChecked();
    await expect(page).toHaveURL(/values=percentOfDocuments/);
    await expect.poll(async () => (await rows(trajectories))[1]?.[5]).toBe('100');

    // By decade, by keyboard: the period is the decade's.
    const decade = page.getByRole('checkbox', { name: 'By decade' });
    await tabTo(page, decade);
    await page.keyboard.press('Space');
    await expect(page).toHaveURL(/decade=on/);
    await expect.poll(async () => (await rows(trajectories))[0]?.[2]).toBe('Decade');
    expect((await rows(trajectories))[1]).toEqual(['Khrushchev, Nikita Sergeyevich', '1', '1960', '2', '2', '100']);
    // The reader has chosen no years for a decade to be cut by.
    const whole = textIn(page, /^By decade, this chart counts whole decades, so it includes years outside 1950–\d{4}\.$/);
    await expect(whole).toHaveCount(0);
    await axeCheck(page);

    // The years, by keyboard: the charts are read again for them, and said to be, since the focus stays in the field (S36c).
    const start = page.getByRole('spinbutton', { name: 'Start year' });
    await backTabTo(page, start, 60);
    await page.keyboard.press('ControlOrMeta+a');
    await page.keyboard.type('1950');
    await page.keyboard.press('Enter');
    await expect(page).toHaveURL(/from=1950/);
    await expect(said(page)).toHaveText('The charts are updated.');
    await expect(start).toBeFocused();
    // They end partway through a decade, which the chart counts whole, and says so.
    await expect(whole).toBeVisible();

    // The ranking's CSV, its method block the kit's.
    const exportMenu = page.getByRole('button', { name: 'Export' }).first();
    await tabTo(page, exportMenu);
    await page.keyboard.press('Enter');
    await expect(page.getByRole('menuitem', { name: 'Chart data (CSV)…' })).toBeFocused();
    const saving = page.waitForEvent('download');
    await page.keyboard.press('Enter');
    const csv = await saving;
    expect(csv.suggestedFilename()).toMatch(/^FRUS-Analytics-Most-Mentioned-People-\d{4}-\d{2}-\d{2}\.csv$/);
    const text = await readFile(await csv.path(), 'utf8');
    // Each line of the method is one cell, beside its mark.
    expect(text).toContain('\n#,"Figure: Most-Mentioned People"\n');
    expect(text).toContain('Population: each count is of the dated documents that name the person.');
    expect(text).toContain('\nRank,Person,Chart label,Person id,Dated documents that name the person\n1,"Khrushchev, Nikita Sergeyevich","Khrushchev, Nikita Sergeyevich",1,2\n');
    await expect(page.getByRole('alert')).toHaveCount(0);

    // Cross-Reference Analytics: the export's documents cite nothing, and each section says so.
    await openFromMenu(page, 'Cross-Reference Analytics', 2);
    await expect(page).toHaveURL(/analytics\/cross-references$/);
    await expect(page.getByRole('heading', { level: 1, name: 'Cross-Reference Analytics' })).toBeFocused();
    await expect(textIn(page, /^Most-Referenced Documents, References per Document, and Landmark Documents count references from one document to another/)).toBeVisible();
    await expect(page.getByRole('heading', { level: 3, name: 'No Data' })).toHaveCount(4);
    await axeCheck(page);
  } finally {
    await forget(page);
  }
});

test('compares whom a kept address names, whatever number the index gives them now (S42a)', async ({ page }) => {
  test.skip(standalone, 'runs on the synthetic export');
  // Kept from an index that gave him another number: he is compared, under the number he has now, and nothing is left out.
  await page.goto('analytics/people?people=7+Khrushchev%2C+Nikita+Sergeyevich');
  const trajectories = page.getByRole('table', { name: 'Mention Trajectories' });
  await expect.poll(async () => (await rows(trajectories)).map((row) => row.slice(0, 3))).toEqual([
    ['Person', 'Person id', 'Year'],
    ['Khrushchev, Nikita Sergeyevich', '1', '1960'],
  ]);
  const remove = page.getByRole('button', { name: 'Remove Khrushchev, Nikita Sergeyevich from comparison' });
  await expect(remove).toBeVisible();
  await expect(textIn(page, /^The comparison leaves out/)).toHaveCount(0);
  // Taken off, he comes back with the browser's Back, at the address as it was kept, and goes with its Forward.
  await remove.click();
  await expect(trajectories).toHaveCount(0);
  await expect(page).not.toHaveURL(/[?&]people=/);
  await page.goBack();
  await expect(page).toHaveURL(/[?&]people=7\+Khrushchev%2C\+Nikita\+Sergeyevich(&|$)/);
  await expect(remove).toBeVisible();
  await expect(trajectories).toHaveCount(1);
  await page.goForward();
  await expect(trajectories).toHaveCount(0);
  await expect(remove).toHaveCount(0);
  await page.goto('analytics/people?mode=network&focus=7+Khrushchev%2C+Nikita+Sergeyevich');
  await expect(page.getByRole('heading', { level: 2, name: 'Focus: Khrushchev, Nikita Sergeyevich' })).toBeVisible();

  // Kept from an index where his number was another's, whom this one doesn't list: he isn't compared in their place.
  await page.goto('analytics/people?people=1+Baker%2C+Lewis');
  await expect(textIn(page, 'The comparison leaves out “Baker, Lewis,” because this server’s volumes list no one by that name.')).toBeVisible();
  await expect(page.getByRole('table', { name: 'Most-Mentioned People' })).toBeVisible();
  await expect(trajectories).toHaveCount(0);
  await expect(page.getByRole('button', { name: /from comparison$/ })).toHaveCount(0);
  await axeCheck(page);
});

test('shows the references documents make and walks the co-mention network by keyboard, over the fixture index', async ({ page }) => {
  test.skip(!standalone, 'runs on the smoke test’s Standalone server, with FRUS_E2E_GRAPH');
  test.setTimeout(120_000);
  await page.goto('analytics/cross-references');
  await expect(page.getByRole('heading', { level: 1, name: 'Cross-Reference Analytics' })).toBeVisible();
  const ranked = page.getByRole('table', { name: 'Most-Referenced Documents' });
  await expect.poll(async () => (await rows(ranked)).length).toBeGreaterThan(2);
  // Each document's volume and number under its title.
  await expect(ranked.locator('tbody tr').first().locator('.ids')).toHaveText(/^FRUS, .+ · Document \S+$/);
  await expect(page.getByRole('table', { name: 'Landmark Documents (Influence)' })).toBeVisible();
  const distribution = page.getByRole('table', { name: 'References per Document' });
  expect((await rows(distribution))[0]).toEqual(['References received', 'Documents that receive this many']);
  await axeCheck(page);

  // References made, by keyboard: the table gains their column.
  const outDegree = page.getByRole('checkbox', { name: 'References made' });
  await tabTo(page, outDegree);
  await page.keyboard.press('Space');
  await expect(page).toHaveURL(/outDegree=on/);
  await expect.poll(async () => (await rows(distribution))[0]).toEqual(['References received', 'Documents that receive this many', 'Documents that make this many']);
  await expect(outDegree).toBeFocused();
  await expect(said(page)).toHaveText('The charts are updated.');
  await axeCheck(page);

  // The co-mention network around the ranking's first person, its partners walked by keyboard.
  await page.goto('analytics/people?mode=network');
  await expect(page.getByRole('heading', { level: 1, name: 'Person Analytics' })).toBeVisible();
  const network = page.getByRole('listbox', { name: /^Co-mention network of / });
  await expect(network).toBeAttached();
  await tabTo(page, network);
  const first = network.getByRole('option').first();
  await expect(network).toHaveAttribute('aria-activedescendant', (await first.getAttribute('id')) ?? '');
  await page.keyboard.press('ArrowDown');
  const second = network.getByRole('option').nth(1);
  await expect(network).toHaveAttribute('aria-activedescendant', (await second.getAttribute('id')) ?? '');
  await page.keyboard.press('Enter');
  await expect(second).toHaveAttribute('aria-selected', 'true');
  await expect(textIn(page.locator('.person-dock'), /^[\d,]+ shared documents? with /)).toBeVisible();
  await expect(page.getByRole('table', { name: 'Co-mentioned people' })).toBeVisible();
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(textIn(page, 'Select a person to see their shared documents and connections.')).toBeVisible();

  // Explore connections re-centres the network on the partner shown, its list box taking the focus, and Back returns.
  await page.keyboard.press('Enter');
  await tabTo(page, page.getByRole('button', { name: 'Explore connections' }));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/focus=\d+.*trail=\d+/);
  await expect(page.getByRole('listbox', { name: /^Co-mention network of / })).toBeFocused();
  const back = page.getByRole('button', { name: 'Back', exact: true });
  await expect(back).toBeVisible();
  await axeCheck(page);
  await backTabTo(page, back);
  await page.keyboard.press('Enter');
  await expect(page).not.toHaveURL(/trail=/);
  await expect(page.getByRole('listbox', { name: /^Co-mention network of / })).toBeFocused();
  await expect(back).toHaveCount(0);
});
