// S28d's done-when (docs/PLAN.md): Playwright browses to a region, opens a document and the map, by keyboard on Chromium
// with no axe violations. Against the image with the synthetic export imported, which serves frus1961-63v06's d1 and d2,
// both in the region the bundled map names "edc nato nuclear" (id 115, 10,914 documents), whose members come in volume
// order, so that the volume's 79 come from the 7,931st on: Browse ▸ Clusters lists the regions largest first under the
// kit's caption; the region opens with its facts and its first 500 documents; fifteen presses of Show more list the first
// 8,000, frus1961-63v06's among them, each of a volume this server holds opening in the reader; d1 opens, and back in the
// list See on the semantic map opens the map on the region's card. Save as Working Corpus keeps the first 15,000 of the
// largest region's 37,899, all that a corpus holds, named by the map's rule, and says the volume it stops in; Working
// Corpora lists it. A link from another layout, which the server answers 409, is the unit suite's and the route tests': the
// browser logs any answer of an error status as a console error, which fails a test here.
import { axeCheck } from './axe';
import { expect, test, textIn } from './fixtures';
import { backTabTo, tabTo } from './keyboard';
import { getJSON, send } from './notes';

const telegram = '1. Telegram From the Embassy in the Soviet Union';

test('browses to a region by keyboard, opens one of its documents, and opens the map on it', async ({ page }) => {
  test.setTimeout(300_000);
  await page.goto('browse');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await tabTo(page, page.getByRole('navigation', { name: 'Browse by' }).getByRole('link', { name: 'Clusters', exact: true }));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/browse\/clusters$/);
  await expect(page.getByRole('heading', { level: 1, name: 'Clusters' })).toBeFocused();
  await expect(
    textIn(
      page,
      'An AI model and a clustering algorithm grouped the series’ documents into 140 clusters by meaning. Each cluster’s name is the most distinctive words in a sample of its documents, not a subject heading. The semantic map draws each cluster as a colored region. The bars count a cluster’s documents by the era each one’s volume covers, not by its own date. Another 88,059 documents (28.0%) belong to no cluster, so they aren’t in this list.',
    ),
  ).toBeVisible();
  const list = page.getByRole('list', { name: 'Clusters' });
  await expect(list.getByRole('listitem')).toHaveCount(140);
  await expect(list.getByRole('link').first()).toHaveAccessibleName('nanking · shanghai · chinese · tientsin, 37,899 documents');
  await axeCheck(page);

  // The region, fourth largest, by keyboard.
  const region = list.getByRole('link', { name: 'edc · nato · nuclear · soviet, 10,914 documents' });
  await tabTo(page, region);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/browse\/clusters\/115\?layout=/);
  const title = page.getByRole('heading', { level: 1, name: 'edc · nato · nuclear · soviet' });
  await expect(title).toBeFocused();
  await expect(textIn(page, 'Documents in the series')).toBeVisible();
  await expect(textIn(page, '10,897', { exact: true })).toBeVisible();
  // By volume, as the kit's resolver counts: frus1961-63v06's 79 members, and those of any other volume the export serves.
  await expect(textIn(page, /^\d+ of 10,914 documents indexed on this server$/)).toHaveClass('count warning');
  await expect(textIn(page, /^A cluster is a grouping detected by an AI model/)).toBeVisible();
  await expect(textIn(page, 'Showing the first 500 of 10,914 documents, in volume order.')).toBeVisible();
  await expect(page.getByRole('link', { name: telegram })).toHaveCount(0);
  await axeCheck(page);

  // Show more, by keyboard, the button keeping the keyboard, till the first 8,000 hold frus1961-63v06's documents.
  const more = page.getByRole('button', { name: 'Show more' });
  await tabTo(page, more);
  for (let shown = 1_000; shown <= 8_000; shown += 500) {
    await page.keyboard.press('Enter');
    await expect(textIn(page, `Showing the first ${shown.toLocaleString('en-US')} of 10,914 documents, in volume order.`)).toBeVisible();
    await expect(more).toBeFocused();
  }
  const opened = page.getByRole('link', { name: telegram });
  await expect(opened).toHaveAttribute('href', /\/doc\/frus1961-63v06\/d1$/);
  await backTabTo(page, opened, 100);
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/doc\/frus1961-63v06\/d1(\?|$)/);
  await expect(page.getByRole('heading', { level: 1, name: /1\. Telegram From the Embassy in the Soviet Union/ })).toBeVisible();

  // Back in the list as it was; See on the semantic map opens the map on the region's card, in its layout.
  await page.goBack();
  await expect(title).toBeFocused();
  await expect(textIn(page, 'Showing the first 8,000 of 10,914 documents, in volume order.')).toBeVisible();
  const map = page.getByRole('link', { name: 'See on the semantic map' });
  await tabTo(page, map);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/analytics\/semantic\?region=115&layout=/);
  const frame = page.locator('.semantic-map-frame');
  await expect(frame).toHaveAttribute('data-view', /^8\.333 /, { timeout: 60_000 });
  await expect(frame).toHaveAttribute('data-names', 'laid-out');
  await expect(textIn(page.getByRole('region', { name: 'Region', exact: true }), 'edc nato nuclear', { exact: true })).toBeVisible();
  await expect(page.getByRole('listbox', { name: 'Semantic map' }).getByRole('option', { selected: true })).toHaveText(/^edc nato nuclear, region/);
  await axeCheck(page);
});

test('saves a region as a working corpus, the first 15,000 of its documents, by keyboard', async ({ page }) => {
  await page.goto('browse/clusters/3');
  await expect(page.getByRole('heading', { level: 1, name: 'nanking · shanghai · chinese · tientsin' })).toBeVisible();
  const save = page.getByRole('button', { name: 'Save as Working Corpus' });
  await tabTo(page, save);
  await page.keyboard.press('Enter');
  const saved = textIn(
    page,
    /^Saved “nanking shanghai chinese — .+\.” It has the first 15,000 of the cluster’s 37,899 documents, in order by volume, so it stops in FRUS, 1933, vol\. III\. A working corpus can hold no more\.$/,
  );
  await expect(saved).toBeVisible();
  await expect(saved).toHaveAttribute('role', 'status');
  await expect(save).toBeFocused();
  await axeCheck(page);
  const name = /^Saved “(.+)\.” It has/.exec((await saved.textContent()) ?? '')?.[1] ?? '';
  try {
    // Working Corpora lists it: its name, its count, the browse it came from, and the kit's line for a capture cut short.
    await page.goto('browse/corpora');
    const row = page.getByRole('listitem').filter({ has: page.getByRole('link', { name: `${name}, 15,000 documents` }) });
    await expect(row.locator('.meta').first()).toHaveText(/^15,000 documents · Semantic cluster, browsed · /);
    await expect(row.locator('.meta.warning')).toBeVisible();
    await axeCheck(page);
  } finally {
    // Removed, since the suite runs twice on one store, from a page that lists no corpus, so that none re-reads it.
    await page.goto('browse');
    const corpora = await getJSON<{ items: { id: string; name: string }[] }>(page, 'api/v1/me/working-corpora');
    for (const corpus of corpora.items) if (corpus.name === name) await send(page, 'DELETE', `api/v1/me/working-corpora/${corpus.id}`);
  }
});
