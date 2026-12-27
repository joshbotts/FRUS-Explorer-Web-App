// S42a's done-when (docs/PLAN.md): Playwright finds a person by name in Search's filters, the name's words in any order, by
// keyboard, on Chromium with no axe violations, and a search saved with them is for them when it is recalled; and a saved
// search whose tag was deleted runs without the tag, and stays as it was saved. Against the image, with the synthetic export
// imported, whose one person of the rollup, Khrushchev, is named in frus1961-63v06's d1 and d2, and the single user's store.
// Each test removes what it made, since the suite runs twice on one store. A name found by another spelling a volume prints is
// people.spec.ts's, over the smoke test's index of the fixture volumes, since the export has no lists of persons.
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { treatiesResults } from './expected';
import { expect, test, textIn } from './fixtures';
import { said, tabTo } from './keyboard';
import { getJSON, send } from './notes';

const searches = 'api/v1/me/saved-searches';
const khrushchev = 'Khrushchev, Nikita Sergeyevich';

/** The saved search named `name`, as the list gives it. */
async function savedAs(page: Page, name: string) {
  const { items } = await getJSON<{ items: { id: string; name: string; search: Record<string, string[]> }[] }>(page, searches);
  return items.find((item) => item.name === name);
}

/** Opens Saved searches and runs the one named `name`, by keyboard. */
async function recall(page: Page, name: string): Promise<void> {
  await tabTo(page, page.getByRole('button', { name: 'Saved searches' }));
  await page.keyboard.press('Enter');
  const sheet = page.getByRole('dialog', { name: 'Saved Searches' });
  await tabTo(page, sheet.getByRole('button', { name: new RegExp(`^${name}`) }));
  await page.keyboard.press('Enter');
  await expect(sheet).toHaveCount(0);
}

test('finds a person by name in the filters, and recalls a search saved with them, by keyboard alone', async ({ page }) => {
  await page.goto('search?keywords=treaties+OR+canal');
  const titles = page.getByRole('list', { name: 'Results' }).getByRole('heading');
  await expect(titles).toHaveCount(3);
  try {
    const field = page.getByRole('searchbox', { name: 'Person', exact: true });
    await tabTo(page, field, 60);
    // No one has every word of this one, which is said, as the matches are, since the focus stays in the field.
    await page.keyboard.type('nikita kennedy');
    const none = 'No name in the lists of persons in this server’s volumes matches “nikita kennedy.”';
    await expect(textIn(page, none)).toBeVisible();
    await expect(said(page)).toHaveText(none);
    await axeCheck(page);
    await page.keyboard.press('ControlOrMeta+a');
    await page.keyboard.type('nikita khrushchev');
    const found = page.getByRole('list', { name: 'Matching people' }).getByRole('button');
    await expect(found).toHaveCount(1);
    await expect(found).toHaveAccessibleName(new RegExp(`^${khrushchev}, .*2 documents$`));
    await expect(said(page)).toHaveText('1 match found.');
    await axeCheck(page);

    // Chosen, they are the filter's, as one chosen in the facets is, and the field is ready for another name.
    await page.keyboard.press('Tab');
    await expect(found).toBeFocused();
    await page.keyboard.press('Enter');
    await expect(titles).toHaveText(treatiesResults);
    await expect(page).toHaveURL(/[?&]personRollupId=1(&|$)/);
    await expect(page).toHaveURL(/[?&]personLabel=Khrushchev%2C\+Nikita\+Sergeyevich(&|$)/);
    await expect(field).toBeFocused();
    await expect(field).toHaveValue('');
    const token = page.getByRole('button', { name: `Person ${khrushchev}, clear this filter` });
    await expect(token).toBeVisible();
    await axeCheck(page);

    // Saved, and recalled from a page that filters by no one.
    await tabTo(page, page.getByRole('button', { name: 'Save this search' }), 80);
    await page.keyboard.press('Enter');
    await expect(page.getByRole('dialog', { name: 'Save Search' }).getByRole('textbox', { name: 'Name' })).toBeFocused();
    await page.keyboard.press('ControlOrMeta+a');
    await page.keyboard.type('Khrushchev’s treaties');
    await page.keyboard.press('Enter');
    await expect(page.getByRole('dialog', { name: 'Save Search' })).toHaveCount(0);
    await page.goto('search');
    await expect(token).toHaveCount(0);
    await recall(page, 'Khrushchev’s treaties');
    await expect(token).toBeVisible();
    await expect(titles).toHaveText(treatiesResults);
  } finally {
    const saved = await savedAs(page, 'Khrushchev’s treaties');
    if (saved) await send(page, 'DELETE', `${searches}/${saved.id}`);
  }
});

test('runs a saved search whose tag was deleted without the tag, and leaves it as it was saved, by keyboard alone', async ({ page, problems }) => {
  await page.goto('search');
  const tag = (await send(page, 'POST', 'api/v1/me/tags', { name: 'Blockade' })) as { id: string };
  const search = `keywords=treaties&userTagIds=${tag.id}`;
  const { id } = (await send(page, 'POST', searches, { name: 'Blockade treaties', search })) as { id: string };
  try {
    await send(page, 'DELETE', `api/v1/me/tags/${tag.id}`);
    await page.goto('search');
    await recall(page, 'Blockade treaties');
    await expect(page.getByRole('heading', { name: 'No Results' })).toBeVisible();
    await expect(page.getByRole('alert')).toHaveText('This search filters by a tag that has been deleted or belongs to someone else, so it finds nothing.');
    const token = page.getByRole('button', { name: 'Tags Unknown tag, clear this filter' });
    await expect(token).toBeVisible();
    await axeCheck(page);

    // The button goes with the refusal, and the search box takes the focus.
    await tabTo(page, page.getByRole('button', { name: 'Search Without It' }), 80);
    await page.keyboard.press('Enter');
    await expect(page.getByRole('list', { name: 'Results' }).getByRole('heading')).toHaveText(treatiesResults);
    await expect(page.getByRole('searchbox', { name: 'Search the documents' })).toBeFocused();
    await expect(token).toHaveCount(0);
    await expect(page).toHaveURL(/[?&]keywords=treaties(&|$)/);
    await expect(page).not.toHaveURL(/userTagIds/);
    await axeCheck(page);
    expect((await savedAs(page, 'Blockade treaties'))?.search.userTagIds).toEqual([tag.id]);
    // The browser's own line for the refusal.
    expect(problems.filter((problem) => !/status of 404/.test(problem))).toEqual([]);
    problems.splice(0);
  } finally {
    await send(page, 'DELETE', `${searches}/${id}`);
  }
});
