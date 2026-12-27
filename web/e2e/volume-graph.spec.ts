// S42d's gate (docs/PLAN.md): the graph of a volume with those it cites and those that cite it, read as a table and by
// keyboard, with no axe violations, on Chromium. In the main suite, at the root and under a path: over the synthetic export,
// the Analytics menu opens the graph that belongs to no document, a volume is picked, and one of its documents, whose own
// graph names it in the heading and in the tab; and a volume's page in Browse opens its graph. The export's volumes cite no
// other, so the graph walked there is drawn from an answer of the test's own, with a volume linked each way and one the
// catalogue doesn't list. With FRUS_E2E_GRAPH, on the smoke test's Standalone server, whose index holds the three fixture
// volumes, each one's graph has the volumes and the counts the kit gives (VolumeConnectionParityTests). The file's name ends
// as the graph spec's does, so that the smoke test's graph step runs that test beside it.
import type { Locator, Page } from '@playwright/test';
import type { ConnectedPartner, ConnectedVolume, VolumeConnections } from '../src/api/volumeConnections';
import { axeCheck } from './axe';
import { expect, test, textIn } from './fixtures';
import { backTabTo, said, tabTo } from './keyboard';

const standalone = !!process.env.FRUS_E2E_GRAPH;
const exchanges = 'Volume Connections (FRUS, 1961–1963, vol. VI)';

const heading = (page: Page, name: string) => page.getByRole('heading', { level: 1, name, exact: true });
const dock = (page: Page) => page.locator('.person-dock');

/** A table's header and rows, each volume by its name alone. */
function rows(page: Page): Promise<string[][]> {
  return page
    .locator('.volume-graph-table tr')
    .evaluateAll((all) => all.map((row) => [...row.querySelectorAll('th, td')].map((cell) => (cell.firstChild?.textContent ?? '').trim())));
}

/** The volume the keyboard is on, as the list box says it. */
async function spoken(list: Locator): Promise<string | null> {
  const id = await list.getAttribute('aria-activedescendant');
  return id ? list.page().locator(`[id="${id}"]`).textContent() : null;
}

/** Walks the canvas's volumes by the arrow keys, from the first to the last, and gives what each said. */
async function walk(page: Page, list: Locator): Promise<(string | null)[]> {
  await tabTo(page, list, 60);
  const heard: (string | null)[] = [];
  for (let left = await list.getByRole('option').count(); left > 0; left -= 1) {
    await page.keyboard.press(heard.length === 0 ? 'Home' : 'ArrowDown');
    heard.push(await spoken(list));
  }
  return heard;
}

test('picks a volume from the Analytics menu by keyboard, and one of its documents, whose graph names it', async ({ page }) => {
  test.skip(standalone, 'the Standalone server’s graphs are the test below');
  test.setTimeout(90_000);
  await page.goto('search');
  await tabTo(page, page.getByRole('navigation', { name: 'Main' }).getByRole('button', { name: 'Analytics' }));
  await page.keyboard.press('Enter');
  // After Cross-Reference Analytics, the third.
  for (let step = 0; step < 3; step += 1) await page.keyboard.press('ArrowDown');
  await expect(page.getByRole('menuitem', { name: 'Cross-Reference Graph', exact: true })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/graph$/);
  await expect(heading(page, 'Cross-Reference Graph')).toBeFocused();
  const volumes = page.getByRole('list', { name: 'Select a Volume' });
  await expect(volumes.getByRole('link').first()).toBeVisible();
  const all = await volumes.getByRole('link').count();
  await axeCheck(page);
  await tabTo(page, page.getByRole('searchbox', { name: 'Title or volume number' }));
  await page.keyboard.type('exchanges');
  await expect(volumes.getByRole('link')).toHaveCount(1);
  await expect(textIn(page, `Showing 1 of ${all} volumes`)).toBeVisible();
  await tabTo(page, volumes.getByRole('link', { name: /Kennedy-Khrushchev Exchanges/ }));
  await page.keyboard.press('Enter');

  // It is linked to no other volume, and the page says so.
  await expect(page).toHaveURL(/\/graph\/frus1961-63v06$/);
  await expect(heading(page, exchanges)).toBeFocused();
  await expect(textIn(page, 'This volume cites no other volume, and no volume this server has indexed cites it.')).toBeVisible();
  await axeCheck(page);

  // Its documents, whose link is on the page still and keeps the focus, the new heading being said; and a document's graph.
  const toDocuments = page.getByRole('navigation', { name: 'Graphs of this volume' }).getByRole('link', { name: 'Browse Documents' });
  await tabTo(page, toDocuments);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/graph\/frus1961-63v06\?show=documents$/);
  await expect(heading(page, 'Browse Documents (FRUS, 1961–1963, vol. VI)')).toBeVisible();
  await expect(said(page)).toHaveText('Browse Documents (FRUS, 1961–1963, vol. VI)');
  await expect(toDocuments).toBeFocused();
  const documents = page.locator('.document-list').getByRole('link');
  await expect(documents).toHaveCount(2);
  await axeCheck(page);
  await tabTo(page, documents.nth(1));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/graph\/frus1961-63v06\/d2$/);
  await expect(heading(page, 'Cross-References (1961-63 v6 · Doc 2)')).toBeFocused();
  await expect(page).toHaveTitle(/^Cross-References \(1961-63 v6 · Doc 2\) – FRUS Explorer for Teams$/);
});

test('opens a volume’s graph from its page in Browse, walks it by keyboard and goes on to another’s and back', async ({ page }) => {
  test.skip(standalone, 'the Standalone server’s graphs are the test below');
  test.setTimeout(120_000);
  const volume = (volumeId: string, name: string, indexed = false, title: string | undefined = `The title of ${name}`): ConnectedVolume => ({
    volumeId,
    name,
    labelLines: [name.replace('FRUS, ', '')],
    title,
    indexed,
  });
  const linked = (to: number, from: number, each: ConnectedVolume): ConnectedPartner => ({ volume: each, referencesTo: to, referencesFrom: from });
  const sixth = volume('frus1961-63v06', 'FRUS, 1961–1963, vol. VI', true, 'Kennedy-Khrushchev Exchanges');
  const seventh = volume('frus1961-63v07', 'FRUS, 1961–1963, vol. VII');
  const fifth = volume('frus1961-63v05', 'FRUS, 1961–1963, vol. V', true);
  const answers: VolumeConnections[] = [
    {
      volume: sixth,
      partners: [
        linked(1_200, 0, volume('frus1969-76v01', 'FRUS, 1969–1976, vol. I', true)),
        linked(4, 13, fifth),
        linked(0, 7, seventh),
        linked(0, 1, { ...volume('frus1961-63v13-15mSupp', '1961-63 v13–15 fiche'), title: undefined }),
      ],
    },
    { volume: seventh, partners: [linked(7, 0, sixth), linked(2, 0, fifth)] },
  ];
  await page.route('**/api/v1/volumes/*/connections', (route) => {
    const asked = new URL(route.request().url()).pathname.split('/').at(-2);
    return route.fulfill({ json: answers.find((answer) => answer.volume.volumeId === asked) });
  });

  await page.goto('browse/frus1961-63v06');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await tabTo(page, page.getByRole('link', { name: 'Volume Connections' }), 60);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/graph\/frus1961-63v06$/);
  await expect(heading(page, exchanges)).toBeFocused();
  await expect(page).toHaveTitle(/^Volume Connections \(FRUS, 1961–1963, vol\. VI\) – FRUS Explorer for Teams$/);
  await expect(page.locator('.network-cy canvas').first()).toBeAttached();
  await axeCheck(page);

  // The table: each volume with its references both ways, and which of those can't be known.
  expect(await rows(page)).toEqual([
    ['Volume', 'References to this volume', 'References from this volume'],
    ['FRUS, 1969–1976, vol. I', '1,200', '0'],
    ['FRUS, 1961–1963, vol. V', '4', '13'],
    ['FRUS, 1961–1963, vol. VII', 'Not indexed', '7'],
    ['1961-63 v13–15 fiche', 'Not indexed', '1'],
  ]);

  // The keyboard reaches each volume, which says as much.
  const list = page.getByRole('listbox', { name: 'Volumes connected to FRUS, 1961–1963, vol. VI' });
  expect(await walk(page, list)).toEqual([
    'FRUS, 1969–1976, vol. I, 1,200 references to this volume',
    'FRUS, 1961–1963, vol. V, 4 references to this volume, 13 references from this volume',
    'FRUS, 1961–1963, vol. VII, 7 references from this volume',
    '1961-63 v13–15 fiche, 1 reference from this volume',
  ]);
  // The last is one the catalogue doesn't list: the panel says so, and offers nothing to open.
  await page.keyboard.press('Enter');
  await expect(dock(page).getByRole('heading', { level: 2, name: '1961-63 v13–15 fiche' })).toBeVisible();
  await expect(textIn(dock(page), '1 reference from FRUS, 1961–1963, vol. VI')).toBeVisible();
  await expect(textIn(dock(page), 'This server’s catalog doesn’t list this volume, so you can’t open it here.')).toBeVisible();
  await expect(dock(page).getByRole('link')).toHaveCount(0);
  await expect(list).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(textIn(dock(page), 'Select a volume to see how often it and this one cite each other.')).toBeVisible();

  // One this server hasn't indexed: its own graph has what cites it alone, says so, and lists no documents.
  await page.keyboard.press('Home');
  for (let step = 0; step < 2; step += 1) await page.keyboard.press('ArrowDown');
  await page.keyboard.press('Enter');
  await expect(textIn(dock(page), 'This server hasn’t indexed this volume, so any references it makes aren’t counted here.')).toBeVisible();
  await tabTo(page, dock(page).getByRole('link', { name: 'Explore connections' }));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/graph\/frus1961-63v07\?trail=/);
  await expect(heading(page, 'Volume Connections (FRUS, 1961–1963, vol. VII)')).toBeFocused();
  await expect(textIn(page, 'This server hasn’t indexed this volume, so its graph shows only the volumes that cite it.')).toBeVisible();
  await expect(page.getByRole('navigation', { name: 'Graphs of this volume' })).toHaveCount(0);
  expect(await rows(page)).toEqual([
    ['Volume', 'References to this volume'],
    ['FRUS, 1961–1963, vol. VI', '7'],
    ['FRUS, 1961–1963, vol. V', '2'],
  ]);
  await axeCheck(page);

  // With the pointer: the two volumes are on a line through the centre, where the layout starts two, vol. VI's disc to the
  // left and vol. V's between it and the panel. Going along the line, a disc shows its volume as the pointer comes on it.
  const canvas = page.locator('.network-cy');
  await canvas.scrollIntoViewIfNeeded();
  const { x, y, width, height } = (await canvas.boundingBox())!;
  const shown = dock(page).getByRole('heading', { level: 2 });
  const explore = dock(page).getByRole('link', { name: 'Explore connections' });
  const alongTo = async (name: string, from = 0): Promise<number> => {
    for (let at = from; at < width; at += 12) {
      await page.mouse.move(x + at, y + height / 2);
      if ((await shown.allTextContents())[0] === name) return at;
    }
    throw new Error(`No disc of ${name} on the line`);
  };
  // The volume clicked stays the panel's, the other being shown only as it is crossed, and is the one that opens from there.
  const disc = await alongTo('FRUS, 1961–1963, vol. VI');
  await page.mouse.click(x + disc, y + height / 2);
  await expect(said(page)).toHaveText('FRUS, 1961–1963, vol. VI. Kennedy-Khrushchev Exchanges. 7 references to FRUS, 1961–1963, vol. VII');
  const crossed = await alongTo('FRUS, 1961–1963, vol. V', disc);
  await explore.hover();
  await expect(shown).toHaveText('FRUS, 1961–1963, vol. VI');
  await expect(explore).toHaveAttribute('href', /\/graph\/frus1961-63v06\?/);
  // While the keyboard is there, the other changes nothing as the pointer comes on it. A click on it chooses it still, and
  // the panel follows the pointer again.
  await explore.focus();
  await page.mouse.move(x + 8, y + 8);
  await page.mouse.move(x + crossed, y + height / 2);
  await page.evaluate(() => new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn))));
  await expect(shown).toHaveText('FRUS, 1961–1963, vol. VI');
  await expect(explore).toBeFocused();
  await page.mouse.click(x + crossed, y + height / 2);
  await expect(shown).toHaveText('FRUS, 1961–1963, vol. V');
  await alongTo('FRUS, 1961–1963, vol. VI');
  // A click beside the discs closes the panel. With none clicked, the last one pointed at can be followed to the panel, and
  // is gone when the pointer is off both.
  await page.mouse.click(x + 8, y + 8);
  await expect(shown).toHaveCount(0);
  await page.mouse.move(x + crossed, y + height / 2);
  await expect(shown).toHaveText('FRUS, 1961–1963, vol. V');
  await explore.hover();
  await expect(shown).toHaveText('FRUS, 1961–1963, vol. V');
  await page.getByRole('heading', { level: 1 }).hover();
  await expect(shown).toHaveCount(0);

  // Back, by keyboard.
  await backTabTo(page, page.getByRole('link', { name: 'Back', exact: true }));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/graph\/frus1961-63v06$/);
  await expect(heading(page, exchanges)).toBeFocused();
  await expect(page.getByRole('link', { name: 'Back', exact: true })).toHaveCount(0);
});

/** The volumes each fixture volume cites, with its references to each. None cites another, and no other volume is indexed. */
const cited: Record<string, Record<string, number>> = {
  frus1894Nicaragua: { frus1888p1: 1, frus1889: 1 },
  'frus1961-63v06': {
    'frus1961-63v07': 17,
    'frus1961-63v05': 13,
    'frus1961-63v15': 9,
    'frus1961-63v14': 8,
    'frus1961-63v11': 7,
    'frus1961-63v24': 3,
    'frus1961-63v13': 2,
    'frus1961-63v16': 2,
    'frus1961-63v04': 1,
    'frus1961-63v08': 1,
    'frus1961-63v13-15mSupp': 1,
  },
  'frus1969-76ve09p1': {
    'frus1950-55Intel': 4,
    'frus1945-50Intel': 3,
    'frus1961-63v10': 2,
    'frus1964-68v33': 2,
    'frus1969-76ve05p2': 2,
    'frus1961-63v08': 1,
    'frus1969-76v02': 1,
    'frus1969-76v28': 1,
    'frus1969-76ve06': 1,
  },
};

test('gives each fixture volume’s graph the kit’s volumes and counts, in the table and by keyboard', async ({ page }) => {
  test.skip(!standalone, 'runs on the smoke test’s Standalone server, with FRUS_E2E_GRAPH');
  test.setTimeout(120_000);
  for (const [volumeId, counts] of Object.entries(cited)) {
    const answered = page.waitForResponse((response) => response.url().endsWith(`/volumes/${volumeId}/connections`));
    await page.goto(`graph/${volumeId}`);
    const { volume, partners } = (await (await answered).json()) as VolumeConnections;
    await expect(heading(page, `Volume Connections (${volume.name})`)).toBeVisible();
    expect(partners.map((partner) => [partner.volume.volumeId, partner.referencesTo, partner.referencesFrom])).toEqual(
      Object.entries(counts).map(([id, count]) => [id, 0, count]),
    );
    expect(await rows(page)).toEqual([
      ['Volume', 'References to this volume', 'References from this volume'],
      ...partners.map((partner) => [partner.volume.name, 'Not indexed', String(partner.referencesFrom)]),
    ]);
    const list = page.getByRole('listbox', { name: `Volumes connected to ${volume.name}` });
    expect(await walk(page, list)).toEqual(
      partners.map(({ volume: { name }, referencesFrom }) => `${name}, ${referencesFrom} ${referencesFrom === 1 ? 'reference' : 'references'} from this volume`),
    );
    await axeCheck(page);
  }

  // From the last, a volume two of the three cite, which this server hasn't indexed: the graph has both.
  await page.keyboard.press('Home');
  const list = page.getByRole('listbox');
  while (!(await spoken(list))?.startsWith('FRUS, 1961–1963, vol. VIII,')) await page.keyboard.press('ArrowDown');
  await page.keyboard.press('Enter');
  await tabTo(page, dock(page).getByRole('link', { name: 'Explore connections' }));
  await page.keyboard.press('Enter');
  await expect(heading(page, 'Volume Connections (FRUS, 1961–1963, vol. VIII)')).toBeFocused();
  expect((await rows(page)).slice(1).map((row) => row[1])).toEqual(['1', '1']);
  await expect(textIn(page, 'This server hasn’t indexed this volume, so its graph shows only the volumes that cite it.')).toBeVisible();
  await axeCheck(page);
});
