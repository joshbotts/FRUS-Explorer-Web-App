// S34f's done-when (docs/PLAN.md): Playwright draws each names lens for a scope on Chromium, by pointer and keyboard, with
// no axe violations. With FRUS_E2E_NAMES, on the smoke test's Standalone server, whose index holds the three fixture
// volumes' text: a volume's cloud under People, Places and Organizations, each chosen from the lens bar by keyboard, and a
// subseries' under the three, each chosen by pointer, its count a job the page follows; each list the server's count of
// the names the server's tagger finds, word for word, under the lens's chip, the cloud drawn beside it, axe at each state.
// The main suite's word-cloud.spec.ts walks the lens bar over the synthetic export. Each test sets back the reader's word
// cloud settings.
import type { Locator, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, test } from './fixtures';
import { tabTo } from './keyboard';
import { send } from './notes';

const standalone = !!process.env.FRUS_E2E_NAMES;

/** Sets back the word cloud's criteria a reader who has set nothing has, and every word the reader's lists hide. */
async function reset(page: Page): Promise<void> {
  const held = (await page.evaluate(async () => {
    const response = await fetch(new URL('api/v1/me/preferences', document.baseURI), { headers: { Accept: 'application/json' } });
    return response.ok ? ((await response.json()) as { wordCloud: { globalStopwords: string[]; lensStopwords: Record<string, string[]> } }).wordCloud : undefined;
  })) ?? { globalStopwords: [], lensStopwords: {} };
  const words: { word: string; lens?: string }[] = [
    ...held.globalStopwords.map((word) => ({ word })),
    ...Object.entries(held.lensStopwords).flatMap(([lens, list]) => list.map((word) => ({ word, lens }))),
  ];
  for (const each of words) {
    const query = new URLSearchParams(each.lens ? { word: each.word, lens: each.lens } : { word: each.word });
    await send(page, 'DELETE', `api/v1/me/preferences/hidden-words?${query.toString()}`);
  }
  await send(page, 'PATCH', 'api/v1/me/preferences', {
    wordCloud: { minLength: 3, minCount: 1, foldPlurals: true, filterMarkings: true, excludeBoilerplate: true },
  });
  await page.evaluate(() => localStorage.removeItem('frus.wordcloud.measure'));
}

interface Cloud {
  state: string;
  lens: { id: string; available: boolean };
  terms: { term: string; count: number }[];
}

/** What the server answers at `path`, as the page asks it. */
async function asked<T>(page: Page, path: string): Promise<T> {
  return page.evaluate(async (path) => {
    const response = await fetch(new URL(path, document.baseURI), { headers: { Accept: 'application/json' } });
    if (!response.ok && response.status !== 202) throw new Error(`${path}: ${response.status} ${await response.text()}`);
    return (await response.json()) as T;
  }, path);
}

/** The server's cloud of `scope` under `lens`, once any job counting it has ended. */
async function counted(page: Page, scope: string, lens: string): Promise<Cloud> {
  const path = `api/v1/cloud?scope=${encodeURIComponent(scope)}&lens=${lens}`;
  await expect.poll(async () => (await asked<Cloud>(page, path)).state, { timeout: 60_000 }).not.toBe('counting');
  return asked<Cloud>(page, path);
}

/** The lens bar's radio of a lens, by its label. */
function lens(page: Page, label: string): Locator {
  return page.getByRole('group', { name: 'Show' }).getByRole('radio', { name: label, exact: true });
}

/** Presses an arrow key on the focused radio of a group and waits for `next` to be the one chosen. */
async function arrowTo(page: Page, key: 'ArrowRight' | 'ArrowLeft', next: Locator): Promise<void> {
  await page.keyboard.press(key);
  await expect(next).toBeChecked();
  await expect(next).toBeFocused();
}

/** The list's words, rank by rank. */
async function terms(page: Page): Promise<string[]> {
  const table = page.getByRole('table', { name: 'Terms by count' });
  await expect(table.locator('tbody tr').first()).toBeVisible();
  return table.locator('tbody tr td:nth-child(2)').allTextContents();
}

/** The page shows the server's count of `scope` under `id`: its names, word for word, its chip and its cloud. */
async function showsTheNames(page: Page, scope: string, id: string, chip: string): Promise<string[]> {
  await expect(page).toHaveURL(new RegExp(`lens=${id}`));
  const cloud = await counted(page, scope, id);
  expect(cloud.lens.available).toBe(true);
  expect(cloud.state, `${scope} under ${id}`).toBe('terms');
  const names = cloud.terms.map((each) => each.term);
  await expect.poll(() => terms(page), { timeout: 60_000 }).toEqual(names);
  await expect(page.locator('.cloud-chip')).toHaveText(chip);
  await expect(page.getByRole('img', { name: /^Word cloud of [\d,]+ of [\d,]+ terms/ }).locator('text').first()).toBeVisible();
  await expect(page.getByRole('heading', { level: 2, name: 'Lens Unavailable on This Server' })).toHaveCount(0);
  await axeCheck(page);
  return names;
}

test('draws a fixture volume’s People, Places and Organizations by keyboard', async ({ page }) => {
  test.skip(!standalone, 'runs on the smoke test’s Standalone server, with FRUS_E2E_NAMES');
  test.setTimeout(150_000);
  await page.goto('search');
  await reset(page);
  try {
    const scope = 'vol:frus1961-63v06';
    await page.goto(`cloud?scope=${encodeURIComponent(scope)}`);
    await expect(page.getByRole('heading', { level: 2, name: /Volume VI, Kennedy-Khrushchev Exchanges/ })).toBeVisible();
    await tabTo(page, lens(page, 'All terms'), 60);
    await arrowTo(page, 'ArrowRight', lens(page, 'People'));
    const people = await showsTheNames(page, scope, 'people', 'People');
    // The exchanges' two correspondents, each a name the server's tagger finds, counted as the kit counts a name.
    expect(people).toEqual(expect.arrayContaining(['Khrushchev', 'Kennedy']));
    await arrowTo(page, 'ArrowRight', lens(page, 'Places'));
    await showsTheNames(page, scope, 'places', 'Places');
    await arrowTo(page, 'ArrowRight', lens(page, 'Organizations'));
    await showsTheNames(page, scope, 'organizations', 'Organizations');
  } finally {
    await reset(page);
  }
});

test('draws a subseries’ People, Places and Organizations by pointer, each count a job the page follows', async ({ page }) => {
  test.skip(!standalone, 'runs on the smoke test’s Standalone server, with FRUS_E2E_NAMES');
  test.setTimeout(150_000);
  await page.goto('search');
  await reset(page);
  try {
    const scope = 'sub:1969-76';
    await page.goto(`cloud?scope=${encodeURIComponent(scope)}`);
    await expect(page.getByRole('table', { name: 'Terms by count' })).toBeVisible();
    const bar = page.getByRole('group', { name: 'Show' });
    for (const [id, label] of [['people', 'People'], ['places', 'Places'], ['organizations', 'Organizations']]) {
      await bar.getByText(label, { exact: true }).click();
      await expect(lens(page, label)).toBeChecked();
      await showsTheNames(page, scope, id, label);
    }
  } finally {
    await reset(page);
  }
});
