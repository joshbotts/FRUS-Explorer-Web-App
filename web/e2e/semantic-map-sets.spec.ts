// S34b's done-when (docs/PLAN.md): Playwright scopes the map to each kind of the reader's own sets on Chromium with no
// axe violations. Against the image with the synthetic export imported, which serves frus1961-63v06's d1 and d2 and
// frus1894Nicaragua's d1: a tag on d1, a collection of d1 and d2, a working corpus saved from a search for "treaties OR
// canal", which finds all three, and a search for "treaties", which finds d1 and d2, saved, each chosen from the scope
// menu's Your Research groups. Each scopes the map with the kit's line under the controls, rings its documents and frames
// them with the kit's camera, which the server answers and a tag of one document gives as a reveal does; each set's
// documents differ from the last one's, so each frame moves the camera. Each is chosen by typing its name in the scope
// picker's search field (S38f), and the whole series by the keyboard alone. A tag deleted reads as gone under the name its
// address carries, its frame answered with none; and a point's card opens its region in Browse, under the map's layout.
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, test, textIn } from './fixtures';
import { getJSON, send } from './notes';
import { expectScope, keyScope, openScopes, typeScope } from './scope';

const names = { tag: 'Kennedy’s first telegram', collection: 'Kennedy’s telegrams', corpus: 'Treaty reading', search: 'Treaty search' };

/** Removes the sets this spec makes, from a page that lists none, since the suite runs twice on one store. */
async function forget(page: Page) {
  await page.goto('browse');
  for (const [path, name] of [
    ['api/v1/me/tags', names.tag],
    ['api/v1/me/collections', names.collection],
    ['api/v1/me/working-corpora', names.corpus],
    ['api/v1/me/saved-searches', names.search],
  ] as const) {
    const list = await getJSON<{ items: { id: string; name: string }[] }>(page, path);
    for (const item of list.items) if (item.name === name) await send(page, 'DELETE', `${path}/${item.id}`);
  }
}

/** One set of each kind, made through the API; each one's record as an address names it. */
async function make(page: Page) {
  const tag = (await send(page, 'POST', 'api/v1/me/tags', { name: names.tag })) as { id: string };
  // A document's tags are put whole: d1 keeps any it has, for the specs after this one.
  const d1 = 'api/v1/me/volumes/frus1961-63v06/documents/d1/tags';
  const kept = (await getJSON<{ items: { id: string }[] }>(page, d1)).items.map((each) => each.id);
  await send(page, 'PUT', d1, { tagIds: [...kept, tag.id] });
  const collection = (await send(page, 'POST', 'api/v1/me/collections', { name: names.collection })) as { id: string };
  await send(page, 'POST', `api/v1/me/collections/${collection.id}/documents`, {
    documents: [
      { volumeId: 'frus1961-63v06', documentId: 'd1' },
      { volumeId: 'frus1961-63v06', documentId: 'd2' },
    ],
  });
  const corpus = (await send(page, 'POST', 'api/v1/me/working-corpora', { name: names.corpus, search: 'keywords=treaties+OR+canal', reviewed: [] })) as {
    id: string;
  };
  const search = (await send(page, 'POST', 'api/v1/me/saved-searches', { name: names.search, search: 'keywords=treaties' })) as { id: string };
  return { tag: `tag:${tag.id}`, collection: `collection:${collection.id}`, corpus: `workingCorpus:${corpus.id}`, search: `savedSearch:${search.id}` };
}

/** The view the map's frame shows once the kit's frame for `record` is paid, from the server's camera. */
async function framedView(page: Page, record: string): Promise<string> {
  const { gridExtent } = await getJSON<{ gridExtent: number }>(page, 'api/v1/semantic/map/regions');
  const { camera } = await getJSON<{ camera?: { x: number; y: number; halfExtent: number } }>(
    page,
    `api/v1/semantic/map/frame?scopeRecord=${encodeURIComponent(record)}`,
  );
  if (!camera) throw new Error(`${record} has no frame`);
  return `${(gridExtent / camera.halfExtent).toFixed(3)} ${Math.round(camera.x)} ${Math.round(camera.y)}`;
}

test('scopes the map to each kind of the reader’s own sets, framed and ringed, with the kit’s line', async ({ page }) => {
  test.setTimeout(180_000);
  await forget(page);
  const made = await make(page);
  try {
    await page.goto('analytics/semantic');
    const map = page.locator('.semantic-map-frame');
    await expect(map).toHaveAttribute('data-view', '1.000 0 0', { timeout: 60_000 });
    // Your Research's lists, each under a heading of its kind, before every other list, and open (S37b, S38f).
    const panel = await openScopes(page, 'Analysis scope');
    await expect(panel.locator('.scope-picker-heading').first()).toHaveText('Your Research: Tag');
    for (const kind of ['Tag', 'Collection', 'Working Corpus', 'Saved Search']) {
      await expect(panel.getByRole('heading', { name: `Your Research: ${kind}`, exact: true })).toHaveCount(1);
    }
    await page.keyboard.press('Escape');
    const line = page.locator('.semantic-scope-summary');
    let previous = '1.000 0 0';
    for (const each of [
      { record: made.tag, label: names.tag, line: 'In scope: the tag’s 1 document on the map, in 1 volume.', markers: '1' },
      { record: made.collection, label: names.collection, line: 'In scope: the collection’s 2 documents on the map, in 1 volume.', markers: '2' },
      { record: made.corpus, label: names.corpus, line: 'In scope: the working corpus’s 3 documents on the map, in 2 volumes.', markers: '3' },
      {
        record: made.search,
        label: names.search,
        line: /^In scope: the saved search’s 2 documents on the map, in 1 volume\. The search ran over the \d+ volumes indexed on this server\.$/,
        markers: '2',
      },
    ]) {
      await typeScope(page, 'Analysis scope', each.label, each.label);
      await expect(line).toHaveText(each.line);
      // The address carries the record, its id as the menu lists it.
      expect(new URL(page.url()).searchParams.get('scopeRecord')?.toLowerCase()).toBe(each.record.toLowerCase());
      await expect(map).toHaveAttribute('data-markers', each.markers);
      // The kit's frame, which moves the camera from the last set's.
      const view = await framedView(page, each.record);
      expect(view).not.toBe(previous);
      await expect(map).toHaveAttribute('data-view', view);
      previous = view;
      await axeCheck(page);
    }
    // A tag of one document is framed as a reveal frames it.
    expect(await framedView(page, made.tag)).toBe('33.333 -19710 -219');
    // The whole series leaves the set, and rings nothing; the camera stays where the set's frame left it.
    const framed = (await map.getAttribute('data-view')) ?? '';
    await keyScope(page, 'Analysis scope', 'whole', 'Whole corpus', { back: true });
    await expect(page).not.toHaveURL(/scopeRecord=/);
    await expect(map).not.toHaveAttribute('data-markers', /./);
    await expect(map).toHaveAttribute('data-view', framed);
    expect(framed).not.toBe('1.000 0 0');
  } finally {
    await forget(page);
  }
});

test('reads a tag that has gone as gone, under the name its address carries', async ({ page }) => {
  test.setTimeout(120_000);
  await forget(page);
  const made = await make(page);
  const id = made.tag.slice('tag:'.length);
  await send(page, 'DELETE', `api/v1/me/tags/${id}`);
  try {
    // The frame a set the address names is owed, asked for once the map is drawn: none for a set with nothing in scope.
    const framed = page.waitForResponse((response) => new URL(response.url()).pathname.endsWith('/api/v1/semantic/map/frame'));
    await page.goto(`analytics/semantic?scopeRecord=${encodeURIComponent(made.tag)}&scopeLabel=${encodeURIComponent(names.tag)}`);
    const line = page.locator('.semantic-scope-summary');
    await expect(line).toHaveText('This tag has been deleted, here or on another device, so nothing is in scope.', { timeout: 60_000 });
    await expect(line).toHaveClass(/is-empty/);
    // Named on the picker's button, though no list holds it.
    await expect(page.getByRole('button', { name: `Analysis scope ${names.tag}`, exact: true })).toBeVisible();
    await expectScope(page, 'Analysis scope', `set:${made.tag}`);
    // Nothing in scope rings nothing, and the camera stays on the whole map, never framed on nothing.
    expect(((await (await framed).json()) as { camera?: unknown }).camera).toBeUndefined();
    const map = page.locator('.semantic-map-frame');
    await expect(map).toHaveAttribute('data-view', '1.000 0 0', { timeout: 60_000 });
    await expect(map).not.toHaveAttribute('data-markers', /./);
    await axeCheck(page);
  } finally {
    await forget(page);
  }
});

test('opens a point’s region in Browse from its card, under the map’s layout', async ({ page }) => {
  test.setTimeout(120_000);
  await page.goto('analytics/semantic?document=frus1961-63v06%2Fd1');
  const card = page.getByRole('region', { name: /· d1$/ });
  await expect(textIn(card, 'edc nato nuclear', { exact: true })).toBeVisible({ timeout: 60_000 });
  const browse = card.getByRole('link', { name: 'Show Cluster in Browse' });
  await axeCheck(page);
  await browse.focus();
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/browse\/clusters\/115\?layout=/);
  await expect(page.getByRole('heading', { level: 1, name: 'edc · nato · nuclear · soviet' })).toBeVisible();
  await axeCheck(page);
});
