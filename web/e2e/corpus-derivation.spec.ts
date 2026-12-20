// S34a's done-when (docs/PLAN.md): Playwright combines working corpora, takes them in common, subtracts one from another,
// saves a part of one and draws a corpus's word cloud, by keyboard, on Chromium, with no axe violations. The server's kit
// makes each new corpus (`WorkingCorpusDerivation`), and the save's question and the kit's refusal are said in its words.
// Against the image with the synthetic export imported, from two corpora each test captures through the API as Search's
// Save as Working Corpus captures one: “treaties” (frus1961-63v06's d1 and d2) and “treaties OR canal” (those two and
// frus1894Nicaragua's d1). Every corpus the tests make is named “E2E …”, typed or by rule from the seeds' names, and each
// test removes those, and nothing else, since the suite runs twice on one store.
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { treatiesResults } from './expected';
import { expect, test, textIn } from './fixtures';
import { backTabTo, tabTo } from './keyboard';
import { getJSON, send } from './notes';
import { keyScope, openScopes, scopeButton, scopeChoice } from './scope';

const corporaPath = 'api/v1/me/working-corpora';
const kennedy = 'E2E Kennedy treaties';
const canal = 'E2E Treaties and the canal';
const nicaragua = 'No. 1. Mr. Baker to Mr. Gresham';

/** The two corpora each test starts from, the user's corpora the tests made removed first. */
async function seed(page: Page): Promise<void> {
  await removeMade(page);
  await send(page, 'POST', corporaPath, { name: kennedy, search: 'keywords=treaties', reviewed: [] });
  await send(page, 'POST', corporaPath, { name: canal, search: 'keywords=treaties+OR+canal', reviewed: [] });
}

/** Removes the corpora the tests made: the seeds and those made from them. */
async function removeMade(page: Page): Promise<void> {
  const list = await getJSON<{ items: { id: string; name: string }[] }>(page, corporaPath);
  for (const item of list.items) if (item.name.startsWith('E2E ')) await send(page, 'DELETE', `${corporaPath}/${item.id}`);
}

/** Starts choosing with Select, reached by Tab unless the keyboard is on it, which gives the keyboard to the bar's Done. */
async function startChoosing(page: Page): Promise<void> {
  const select = page.getByRole('button', { name: 'Select', exact: true });
  if (!(await select.evaluate((element) => element === element.ownerDocument.activeElement))) await tabTo(page, select, 60);
  await page.keyboard.press('Enter');
  await expect(page.getByRole('group', { name: /^\d+ selected$/ }).getByRole('button', { name: 'Done' })).toBeFocused();
}

/**
 * Chooses a corpus in the list by its row's checkbox, reached by Tab or Shift+Tab, whichever way it lies from the
 * keyboard: two corpora captured in one moment keep the store's order (`WorkingCorpusRoutes.corpora`), so either seed
 * can be first.
 */
async function choose(page: Page, name: string, count: number): Promise<void> {
  const box = page.getByRole('checkbox', { name: `${name}, ${count} ${count === 1 ? 'document' : 'documents'}`, exact: true });
  const ahead = await box.evaluate((element) => {
    const focused = element.ownerDocument.activeElement;
    return !focused || (focused.compareDocumentPosition(element) & Node.DOCUMENT_POSITION_FOLLOWING) !== 0;
  });
  await (ahead ? tabTo(page, box) : backTabTo(page, box));
  await page.keyboard.press('Space');
  await expect(box).toBeChecked();
}

/** Opens the bar's Actions menu, back from the list, and chooses the item `steps` arrows down from its first. */
async function act(page: Page, item: string, steps = 0): Promise<void> {
  await backTabTo(page, page.getByRole('group', { name: /^\d+ selected$/ }).getByRole('button', { name: 'Actions' }));
  await page.keyboard.press('Enter');
  for (let step = 0; step < steps; step++) await page.keyboard.press('ArrowDown');
  await expect(page.getByRole('menuitem', { name: item })).toBeFocused();
  await page.keyboard.press('Enter');
}

/** The save's question, once the kit has said what it would make. */
function question(page: Page) {
  return page.getByRole('dialog', { name: 'Save as Working Corpus?' });
}

/** Saves the question's corpus under `name`, typed over the name by rule, and reads the line that says so. */
async function saveAs(page: Page, name: string): Promise<void> {
  const field = question(page).getByRole('textbox', { name: 'Name' });
  await expect(field).toBeFocused();
  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.type(name);
  await page.keyboard.press('Enter');
  await expect(question(page)).toHaveCount(0);
  await expect(page.locator('.derivation-outcome')).toHaveText(`Saved as the working corpus “${name}”`);
  await expect(page.getByRole('button', { name: 'Select', exact: true })).toBeFocused();
}

test('combines two corpora, takes them in common and subtracts one from the other, in the kit’s words, by keyboard alone', async ({ page }) => {
  test.setTimeout(90_000);
  await page.goto('browse');
  await seed(page);
  try {
    await page.goto('browse/corpora');
    await expect(page.getByRole('link', { name: `${canal}, 3 documents`, exact: true })).toBeVisible();
    await startChoosing(page);
    await choose(page, kennedy, 2);
    await choose(page, canal, 3);
    await expect(page.getByRole('group', { name: '2 selected' })).toBeVisible();
    await axeCheck(page);

    // Combine…: every document either holds, each once, which are the canal corpus's.
    await act(page, 'Combine…');
    await expect(question(page).getByRole('textbox', { name: 'Name' })).toHaveValue(new RegExp(`^${kennedy} and ${canal}, combined — `));
    await expect(question(page)).toContainText(`Combined from 2 working corpora, each document once: “${kennedy}” (2 documents, captured `);
    await expect(question(page)).toContainText('3 of 3 documents indexed on this server.');
    await expect(question(page)).toContainText(`It holds the same documents as “${canal}”.`);
    await axeCheck(page);
    await saveAs(page, 'E2E combined');
    await expect(page.getByRole('link', { name: 'E2E combined, 3 documents', exact: true })).toBeVisible();

    // Documents in Common…: those both hold, which are the Kennedy corpus's.
    await startChoosing(page);
    await choose(page, kennedy, 2);
    await choose(page, canal, 3);
    await act(page, 'Documents in Common…', 1);
    await expect(question(page).getByRole('textbox', { name: 'Name' })).toHaveValue(new RegExp(`^${kennedy} and ${canal}, in common — `));
    await expect(question(page)).toContainText('2 of 2 documents indexed on this server.');
    await expect(question(page)).toContainText(`It holds the same documents as “${kennedy}”.`);
    await saveAs(page, 'E2E in common');
    await expect(page.getByRole('link', { name: 'E2E in common, 2 documents', exact: true })).toBeVisible();

    // Subtract…, which asks which corpus keeps its documents: the Kennedy corpus without the canal one would hold none,
    // and the kit refuses it in the screen's line, with no question.
    await startChoosing(page);
    await choose(page, kennedy, 2);
    await choose(page, canal, 3);
    await act(page, 'Subtract…', 2);
    const which = page.getByRole('alertdialog', { name: 'Subtract Which?' });
    await expect(which).toContainText('The new corpus holds the documents of the first that the second does not hold. Both seeds stay as they are.');
    await axeCheck(page);
    await tabTo(page, which.getByRole('button', { name: `“${kennedy}” without “${canal}”`, exact: true }));
    await page.keyboard.press('Enter');
    await expect(which).toHaveCount(0);
    await expect(page.locator('.derivation-outcome')).toHaveText(
      `Every document of “${kennedy}” is in “${canal}”, so nothing would be left. Nothing was saved.`,
    );
    await expect(question(page)).toHaveCount(0);
    await expect(page.getByRole('button', { name: 'Select', exact: true })).toBeFocused();

    // The other way round, the canal corpus keeps its one document the Kennedy corpus does not hold.
    await startChoosing(page);
    await choose(page, kennedy, 2);
    await choose(page, canal, 3);
    await act(page, 'Subtract…', 2);
    await tabTo(page, which.getByRole('button', { name: `“${canal}” without “${kennedy}”`, exact: true }));
    await page.keyboard.press('Enter');
    await expect(question(page).getByRole('textbox', { name: 'Name' })).toHaveValue(new RegExp(`^${canal} without ${kennedy} — `));
    await expect(question(page)).toContainText(`Subtracted: the documents of “${canal}” (3 documents, captured `);
    await expect(question(page)).toContainText('1 of 1 document indexed on this server.');
    await axeCheck(page);
    await saveAs(page, 'E2E without Kennedy');
    const subtracted = page.getByRole('link', { name: 'E2E without Kennedy, 1 document', exact: true });
    await tabTo(page, subtracted);
    await page.keyboard.press('Enter');
    await expect(page.getByRole('heading', { level: 1, name: 'E2E without Kennedy' })).toBeVisible();
    await expect(page.getByRole('link', { name: nicaragua })).toBeVisible();
    await expect(page.getByRole('link', { name: treatiesResults[0] })).toHaveCount(0);
    // Its seeds stay as they were.
    const seeds = await getJSON<{ items: { name: string; documentCount: number }[] }>(page, corporaPath);
    expect(seeds.items.filter((each) => [kennedy, canal].includes(each.name)).map((each) => each.documentCount).sort()).toEqual([2, 3]);
  } finally {
    await removeMade(page);
  }
});

test('saves the documents chosen in a corpus, a volume at a time, and then the rest, by keyboard alone', async ({ page }) => {
  test.setTimeout(90_000);
  await page.goto('browse');
  await seed(page);
  try {
    await page.goto('browse/corpora');
    await tabTo(page, page.getByRole('link', { name: `${canal}, 3 documents`, exact: true }));
    await page.keyboard.press('Enter');
    await expect(page.getByRole('heading', { level: 1, name: canal })).toBeVisible();
    await startChoosing(page);
    const bar = page.getByRole('group', { name: /^\d+ selected$/ });

    // A volume's whole run at once, from its header.
    const exchanges = page.getByRole('region', { name: 'Kennedy-Khrushchev Exchanges' });
    await tabTo(page, exchanges.getByRole('button', { name: 'Choose All' }));
    await page.keyboard.press('Enter');
    await expect(bar).toHaveAccessibleName('2 selected');
    await expect(exchanges.getByRole('button', { name: 'Choose None' })).toBeFocused();
    await expect(exchanges.getByRole('checkbox', { checked: true })).toHaveCount(2);
    await expect(page.getByRole('checkbox', { name: nicaragua })).not.toBeChecked();
    await axeCheck(page);

    // Save the Chosen as a Corpus…: the volume chosen whole is named as a reader cites it.
    await act(page, 'Save the Chosen as a Corpus…');
    await expect(question(page).getByRole('textbox', { name: 'Name' })).toHaveValue(new RegExp(`^2 documents of ${canal} — `));
    await expect(question(page)).toContainText(`Chosen by hand from “${canal}” (3 documents, captured `);
    await expect(question(page)).toContainText(': 2 documents (every one it holds in FRUS, 1961–1963, vol. VI).');
    await expect(question(page)).toContainText('2 of 2 documents indexed on this server.');
    await axeCheck(page);
    await saveAs(page, 'E2E chosen');

    // Save the Rest as a Corpus…, with one document chosen by its row.
    await startChoosing(page);
    await tabTo(page, page.getByRole('checkbox', { name: nicaragua }));
    await page.keyboard.press('Space');
    await expect(bar).toHaveAccessibleName('1 selected');
    await act(page, 'Save the Rest as a Corpus…', 1);
    await expect(question(page).getByRole('textbox', { name: 'Name' })).toHaveValue(new RegExp(`^${canal} without its 1 chosen document — `));
    await expect(question(page)).toContainText(': all but 1 document (every one it holds in ');
    await expect(question(page)).toContainText('2 of 2 documents indexed on this server.');
    await saveAs(page, 'E2E rest');

    // Each part holds two documents, and the corpus they were chosen in stays as it was.
    const made = await getJSON<{ items: { name: string; documentCount: number }[] }>(page, corporaPath);
    const counts = Object.fromEntries(made.items.map((each) => [each.name, each.documentCount]));
    expect(counts).toMatchObject({ 'E2E chosen': 2, 'E2E rest': 2, [canal]: 3 });
  } finally {
    await removeMade(page);
  }
});

test('draws a working corpus’s word cloud from its screen, and another corpus’s from the scope menu', async ({ page }) => {
  test.setTimeout(90_000);
  await page.goto('browse');
  await seed(page);
  try {
    await page.goto('browse/corpora');
    await tabTo(page, page.getByRole('link', { name: `${kennedy}, 2 documents`, exact: true }));
    await page.keyboard.press('Enter');
    await expect(page.getByRole('heading', { level: 1, name: kennedy })).toBeVisible();
    const open = page.getByRole('link', { name: 'Word Cloud', exact: true });
    await expect(open).toHaveAttribute('title', 'Open a word cloud of this corpus’s documents indexed on this server');
    await tabTo(page, open);
    await page.keyboard.press('Enter');

    // Counted live from the corpus's documents whose volume is indexed, all of them here, within the request at this size.
    await expect(page).toHaveURL(/cloud\?scope=workingcorpus(%3A|:)[0-9A-Fa-f-]{36}$/);
    await expect(page.getByRole('heading', { level: 2, name: kennedy })).toBeVisible();
    await expect(textIn(page, /^\d+ terms? from 2 documents$/)).toBeVisible({ timeout: 20_000 });
    await expect(textIn(page, '2 of 2 documents indexed on this server', { exact: true })).toBeVisible();
    // The corpus chosen is named on the scope picker's button, and the other is in its Working Corpus list (S38f).
    await expect(scopeButton(page, 'Scope')).toHaveAccessibleName(`Scope ${kennedy} (2 of 2 indexed)`);
    const corpora = (await openScopes(page, 'Scope')).getByRole('list', { name: 'Working Corpus' });
    await expect(scopeChoice(corpora, `${canal} (3 of 3 indexed)`)).toBeVisible();
    await axeCheck(page);
    await page.keyboard.press('Escape');

    // Another corpus, from the scope picker's Working Corpus list, by keyboard.
    await keyScope(page, 'Scope', 'canal', `${canal} (3 of 3 indexed)`);
    await expect(page.getByRole('heading', { level: 2, name: canal })).toBeVisible();
    await expect(textIn(page, /^\d+ terms? from 3 documents$/)).toBeVisible({ timeout: 20_000 });
    await expect(textIn(page, '3 of 3 documents indexed on this server', { exact: true })).toBeVisible();
    await axeCheck(page);
  } finally {
    await removeMade(page);
  }
});
