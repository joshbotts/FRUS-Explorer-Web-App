// S33f's done-when (docs/PLAN.md), S11c's: Playwright saves a template of step 1's seven settings, chooses it in another
// collection, gives a document's settings to other documents with Same Settings for Others…, and exports a collection from
// its row in the Collections list in the format it last exported as, on Chromium with no axe violations (L47, L35). By
// keyboard: Save as Template…, its name field and Save Template, then the refusal under Save as Template…; a saved card's
// menu, Rename… and Delete Template, whose Undo saves it again under its id; and a row's Export…, the sheet opening again
// on the format exported, after a reload too. By pointer: the saved card chosen in another collection, the line it writes
// and its Undo; and a document's Same Settings for Others…, Choose All and Give, the kit's line and its Undo; and, since
// PLAN's S36c, both by keyboard too. Each test
// deletes the collections and templates it made and the exports it recorded; the format this browser remembers is the
// test's own, since each test has a browser context of its own.
import { readFile } from 'node:fs/promises';
import type { Locator, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { d2Header } from './expected';
import { expect, test, textIn } from './fixtures';
import { backTabTo, focusProblems, tabTo } from './keyboard';
import { getJSON, send } from './notes';
import { firstFormat, offersPdf } from './pdf';

const volume = 'frus1961-63v06';
const d1Header = '1. Telegram From the Embassy in the Soviet Union';

interface Entry {
  id: string;
  kind: string;
  documentId: string;
  bodyDepthOverride?: string | null;
  includeFootnotesOverride?: boolean | null;
  includeSourceNoteOverride?: boolean | null;
}

interface Detail {
  id: string;
  entries: Entry[];
  defaultBodyDepth: string;
  savedTemplates: { id: string; name: string; active: boolean }[];
}

interface Template {
  id: string;
  name: string;
  createdAt?: string;
}

const listed = async (page: Page) => (await getJSON<{ items: { id: string }[] }>(page, 'api/v1/me/collections')).items;
const templates = async (page: Page) => (await getJSON<{ items: Template[] }>(page, 'api/v1/me/collection-templates')).items;
const recorded = async (page: Page) => (await getJSON<{ exports: { id: string; format: string }[] }>(page, 'api/v1/me/history')).exports;
const collection = (page: Page, id: string) => getJSON<Detail>(page, `api/v1/me/collections/${id}`);

// The collections, templates and exports there before each test, which it leaves.
let collectionsBefore = new Set<string>();
let templatesBefore = new Set<string>();
let exportsBefore = new Set<string>();
test.beforeEach(async ({ page }) => {
  await page.goto('collections');
  collectionsBefore = new Set((await listed(page)).map((item) => item.id));
  templatesBefore = new Set((await templates(page)).map((item) => item.id));
  exportsBefore = new Set((await recorded(page)).map((row) => row.id));
});
test.afterEach(async ({ page }) => {
  // From the Collections list, not an editor: an editor's preview, built again a second after a change, would ask for a
  // collection deleted under it, and the fixture counts the server's 404 as an error.
  await page.goto('collections');
  for (const item of await listed(page)) if (!collectionsBefore.has(item.id)) await send(page, 'DELETE', `api/v1/me/collections/${item.id}`);
  for (const item of await templates(page)) if (!templatesBefore.has(item.id)) await send(page, 'DELETE', `api/v1/me/collection-templates/${item.id}`);
  for (const row of await recorded(page)) if (!exportsBefore.has(row.id)) await send(page, 'DELETE', `api/v1/me/history/exports/${row.id}`);
});

/** A collection made through the API, holding the volume's first `count` documents, from a page of the app. */
async function made(page: Page, name: string, count = 2): Promise<string> {
  const detail = (await send(page, 'POST', 'api/v1/me/collections', { name })) as Detail;
  const documents = Array.from({ length: count }, (_, at) => ({ volumeId: volume, documentId: `d${at + 1}` }));
  await send(page, 'POST', `api/v1/me/collections/${detail.id}/documents`, { documents });
  return detail.id;
}

/** The collection's settings sheet opened from its editor, and its step 1 opened, with the region of saved templates. */
async function openStep(page: Page, summary: string) {
  await page.getByRole('button', { name: 'Collection settings', exact: true }).click();
  const settings = page.getByRole('dialog', { name: 'Collection settings' });
  await expect(settings.getByRole('button', { name: 'Done' })).toBeFocused();
  const row = settings.getByRole('button', { name: 'Step 1, Documents' });
  await expect(row).toHaveAccessibleDescription(summary);
  await row.click();
  await expect(row).toHaveAttribute('aria-expanded', 'true');
  return { settings, row, saved: settings.getByRole('region', { name: 'Your Templates' }) };
}

test('saves step 1’s seven as a template, renames it, deletes it and saves it again, by keyboard, and chooses it in another collection, by pointer', async ({
  page,
}) => {
  test.setTimeout(90_000);
  // A name no earlier run left, so that the lines below name this one.
  const name = `Berlin outline ${Date.now().toString(36)}`;
  const renamed = `${name}, revised`;
  await page.goto('collections');
  const first = await made(page, 'Berlin briefing');
  const second = await made(page, 'Moscow letters');
  // The other collection on one of the six, whose seven the template's are not.
  await send(page, 'POST', `api/v1/me/collections/${second}/preset`, { preset: 'citationsWithNotes' });

  // A new collection's seven are none of the six's, so Save as Template… is offered, with its hint.
  await page.goto(`collections/${first}`);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Berlin briefing');
  let { settings, row, saved } = await openStep(page, 'Like Full text as printed · 2 differ');
  await expect(saved.getByRole('button', { name: /^Actions: / })).toHaveCount(templatesBefore.size);
  const save = saved.getByRole('button', { name: 'Save as Template…' });
  await expect(save).toHaveAttribute('aria-disabled', 'false');
  await expect(save).toHaveAccessibleDescription('Keeps the seven settings below as a template you name.');
  await axeCheck(page);

  // Its name field takes the keyboard, and Save Template waits for a name.
  await tabTo(page, save);
  await page.keyboard.press('Enter');
  const field = saved.getByRole('textbox', { name: 'Name for the new template' });
  await expect(field).toBeFocused();
  await expect(saved.getByRole('button', { name: 'Save Template' })).toHaveAttribute('aria-disabled', 'true');
  await axeCheck(page);
  await page.keyboard.type(`  ${name} `);
  await expect(saved.getByRole('button', { name: 'Save Template' })).toHaveAttribute('aria-disabled', 'false');
  await page.keyboard.press('Enter');

  // Saved under the name trimmed, said in the kit's words with this server for the user's devices, and in force: its card
  // chosen, step 1's row naming it, and Save as Template… refused with the kit's reason, keeping the keyboard.
  await expect(saved.getByRole('status').filter({ hasText: 'Saved' })).toHaveText(
    `Saved ${name}. It is listed here for every collection on this server.`,
  );
  const card = saved.getByRole('button', { name, exact: true });
  await expect(card).toHaveAttribute('aria-pressed', 'true');
  await expect(card).toHaveAccessibleDescription(/^Active\b/);
  await expect(card).toContainText('Full text · footnotes · notes · the volume’s heading leads');
  await expect(row).toHaveAccessibleDescription(name);
  await expect(save).toBeFocused();
  await expect(save).toHaveAttribute('aria-disabled', 'true');
  await expect(save).toHaveAccessibleDescription(`${name} already has these settings. Change one to save a template of your own.`);
  const [template] = (await templates(page)).filter((item) => !templatesBefore.has(item.id));
  expect(template).toMatchObject({ name });
  await axeCheck(page);

  // The JSON export carries it as the app's file does, its seven the collection's (format 8).
  const file = await getJSON<{ collectionTemplates: Record<string, unknown>[] }>(page, 'api/v1/me/export');
  expect(file.collectionTemplates.find((record) => record.id === template!.id)).toMatchObject({
    name,
    opening: 'volumeHeading',
    bodyDepth: 'full',
    includeFootnotes: true,
    includeSourceNote: false,
    includeNotes: true,
    applyHighlights: false,
    includeHeadnotes: false,
  });

  // Rename… from the card's menu: the field holds the name, and the keyboard goes back to the card's menu.
  const actions = (title: string) => saved.getByRole('button', { name: `Actions: ${title}`, exact: true });
  await backTabTo(page, actions(name));
  await page.keyboard.press('Enter');
  let menu = page.getByRole('menu', { name: `Actions: ${name}`, exact: true });
  await expect(menu.getByRole('menuitem', { name: 'Rename…' })).toBeFocused();
  await page.keyboard.press('Enter');
  const renaming = saved.getByRole('textbox', { name: `New name for ${name}` });
  await expect(renaming).toBeFocused();
  await expect(renaming).toHaveValue(name);
  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.type(renamed);
  await page.keyboard.press('Enter');
  await expect(actions(renamed)).toBeFocused();
  await expect(row).toHaveAccessibleDescription(renamed);

  // Delete Template: said in the kit's words, the card gone and the keyboard on the line's Undo, which saves it again
  // under its id and gives the keyboard back to its menu.
  await page.keyboard.press('Enter');
  menu = page.getByRole('menu', { name: `Actions: ${renamed}`, exact: true });
  await expect(menu.getByRole('menuitem', { name: 'Rename…' })).toBeFocused();
  await page.keyboard.press('ArrowDown');
  await expect(menu.getByRole('menuitem', { name: 'Delete Template' })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(saved.getByRole('status').filter({ hasText: 'Deleted' })).toHaveText(
    `Deleted ${renamed}. Every collection keeps the settings it has.`,
  );
  await expect(actions(renamed)).toHaveCount(0);
  const undo = saved.getByRole('button', { name: 'Undo' });
  await expect(undo).toBeFocused();
  await expect(row).toHaveAccessibleDescription('Like Full text as printed · 2 differ');
  await expect(save).toHaveAttribute('aria-disabled', 'false');
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(actions(renamed)).toBeFocused();
  await expect(saved.getByRole('button', { name: renamed, exact: true })).toHaveAttribute('aria-pressed', 'true');
  expect((await templates(page)).find((item) => item.id === template!.id)).toMatchObject({ name: renamed, createdAt: template!.createdAt });
  await settings.getByRole('button', { name: 'Done' }).click();
  await expect(settings).toHaveCount(0);

  // In the other collection, listed under Your Templates and chosen as one of the six is: its seven written, the kit's
  // line of what changed under its row, and Undo, which puts the six's back.
  await page.goto(`collections/${second}`);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Moscow letters');
  ({ settings, row, saved } = await openStep(page, 'Citations with your notes'));
  const chosen = saved.getByRole('button', { name: renamed, exact: true });
  await expect(chosen).toHaveAttribute('aria-pressed', 'false');
  await expect(chosen).toHaveAccessibleDescription(/^Full text · footnotes · notes · the volume’s heading leads\b/);
  await chosen.click();
  await expect(chosen).toHaveAttribute('aria-pressed', 'true');
  await expect(saved.getByRole('status').filter({ hasText: 'Changed' })).toHaveText(
    /^Changed .*Body depth from Index \/ outline to Full document.*Footnotes from Off to On/,
  );
  await expect(row).toHaveAccessibleDescription(renamed);
  await expect(settings.getByRole('combobox', { name: 'Body depth', exact: true })).toHaveValue('full');
  await expect(settings.getByRole('combobox', { name: 'Opening', exact: true })).toHaveValue('volumeHeading');
  await axeCheck(page);
  await saved.getByRole('button', { name: 'Undo' }).click();
  await expect(chosen).toHaveAttribute('aria-pressed', 'false');
  await expect(row).toHaveAccessibleDescription('Citations with your notes');
  await expect(settings.getByRole('combobox', { name: 'Body depth', exact: true })).toHaveValue('index');
  // Chosen again and kept.
  await chosen.click();
  await expect(chosen).toHaveAttribute('aria-pressed', 'true');
  await settings.getByRole('button', { name: 'Done' }).click();
  await expect(settings).toHaveCount(0);
  const kept = await collection(page, second);
  expect(kept.defaultBodyDepth).toBe('full');
  expect(kept.savedTemplates.filter((item) => item.active).map((item) => item.id)).toEqual([template!.id]);
});

test('gives a document’s settings to the others chosen with Same Settings for Others…, in the kit’s words, with Undo, by pointer', async ({
  page,
}) => {
  await page.goto('collections');
  const id = await made(page, 'Kennedy letters', 3);
  const [d1, d2, d3] = (await collection(page, id)).entries;
  await send(page, 'PATCH', `api/v1/me/collections/${id}/entries/${d1!.id}`, { bodyDepthOverride: 'index', includeFootnotesOverride: false });
  await send(page, 'PATCH', `api/v1/me/collections/${id}/entries/${d2!.id}`, { includeSourceNoteOverride: true });

  await page.goto(`collections/${id}`);
  const contents = page.getByRole('list', { name: 'Contents' });
  await expect(contents.getByRole('group', { name: /^Document / })).toHaveCount(3);
  const actions = contents.getByRole('button', { name: `Actions: ${d1Header}`, exact: true });
  await actions.click();
  await page.getByRole('menu', { name: `Actions: ${d1Header}`, exact: true }).getByRole('menuitem', { name: 'Same Settings for Others…' }).click();

  // What it gives, each of the eight as the document's settings say it, its own value or what it follows.
  const sheet = page.getByRole('dialog', { name: 'Same Settings for Others' });
  await expect(sheet.getByRole('button', { name: 'Done' })).toBeFocused();
  await expect(sheet.getByRole('heading', { name: `The settings of ${d1Header}` })).toBeVisible();
  await expect(sheet.locator('dt')).toHaveText([
    'Body depth',
    'Summary prompt',
    'Footnotes',
    'Archival source note',
    'See also',
    'Research notes',
    'Highlights in body',
    'Headnotes',
  ]);
  await expect(sheet.locator('dd')).toHaveText([
    'Index / outline',
    'Follow the collection: None',
    'Off',
    'Follow the collection: Off',
    'Follow the collection: Off',
    'Follow the collection: On',
    'Follow the collection: Off',
    'Follow the collection: Off',
  ]);
  await expect(textIn(sheet, 'Titles, date lines, selected notes and highlights, and headnote text are never changed.', { exact: false })).toBeVisible();

  // Whom to: the collection's other documents, each chosen with a press, and Give, offered once one is. Each is named
  // as its row in a setting's list is: d3, which the synthetic export's index holds no heading of, by its volume and number.
  const targets = sheet.getByRole('list', { name: 'Give them to' }).getByRole('button');
  await expect(targets).toHaveText([`${d2Header} ${volume} · d2`, / frus1961-63v06 · d3$/]);
  const give = sheet.getByRole('button', { name: /^Give / });
  await expect(give).toHaveText('Give These Settings');
  await expect(give).toHaveAttribute('aria-disabled', 'true');
  await axeCheck(page);
  await targets.first().click();
  await expect(targets.first()).toHaveAttribute('aria-pressed', 'true');
  await expect(give).toHaveText('Give 1 Document These Settings');
  await sheet.getByRole('button', { name: 'Choose All' }).click();
  await expect(targets.last()).toHaveAttribute('aria-pressed', 'true');
  await expect(give).toHaveText('Give 2 Documents These Settings');
  await expect(sheet.getByRole('button', { name: 'Choose None' })).toBeVisible();

  // Given: the kit's line and Undo, and the two documents' eight the first's, and nothing else.
  await give.click();
  await expect(sheet.getByRole('status')).toHaveText(`2 documents now have the same settings as ${d1Header}.`);
  await expect(give).toBeFocused();
  const own = (entry: Entry) => [entry.bodyDepthOverride ?? null, entry.includeFootnotesOverride ?? null, entry.includeSourceNoteOverride ?? null];
  expect((await collection(page, id)).entries.slice(1).map(own)).toEqual([
    ['index', false, null],
    ['index', false, null],
  ]);
  await axeCheck(page);
  // Undo writes back what each had, and the keyboard goes back to Give.
  await sheet.getByRole('button', { name: 'Undo' }).click();
  await expect(sheet.getByRole('button', { name: 'Undo' })).toHaveCount(0);
  await expect(give).toBeFocused();
  const undone = (await collection(page, id)).entries;
  expect(undone.find((entry) => entry.id === d2!.id)).toMatchObject({ includeSourceNoteOverride: true });
  expect(undone.find((entry) => entry.id === d3!.id)?.bodyDepthOverride ?? null).toBeNull();
  expect(undone.find((entry) => entry.id === d2!.id)?.bodyDepthOverride ?? null).toBeNull();
  // Done closes it, and gives the keyboard back to the row's menu.
  await sheet.getByRole('button', { name: 'Done' }).click();
  await expect(sheet).toHaveCount(0);
  await expect(actions).toBeFocused();
});

// What the two tests above leave to the pointer (S36c).
test('chooses a saved template and undoes it, and gives a document’s settings to the others, by keyboard alone', async ({ page }) => {
  test.setTimeout(60_000);
  const name = `Vienna outline ${Date.now().toString(36)}`;
  await page.goto('collections');
  const first = await made(page, 'Berlin briefing');
  const second = await made(page, 'Vienna letters', 3);
  await send(page, 'POST', 'api/v1/me/collection-templates', { name, collection: first });
  await send(page, 'POST', `api/v1/me/collections/${second}/preset`, { preset: 'citationsWithNotes' });
  const [d1] = (await collection(page, second)).entries;
  await send(page, 'PATCH', `api/v1/me/collections/${second}/entries/${d1!.id}`, { bodyDepthOverride: 'full' });

  /** Tab to `control`, which is drawn with the focus and not covered, and its key. */
  const press = async (control: Locator, key = 'Enter') => {
    await tabTo(page, control, 80);
    expect(await focusProblems(page), `the focus on ${control.toString()}`).toEqual([]);
    await page.keyboard.press(key);
  };
  await page.goto(`collections/${second}`);
  const open = page.getByRole('button', { name: 'Collection settings', exact: true });
  await press(open);
  const settings = page.getByRole('dialog', { name: 'Collection settings' });
  await expect(settings.getByRole('button', { name: 'Done' })).toBeFocused();
  await press(settings.getByRole('button', { name: 'Step 1, Documents' }));
  const saved = settings.getByRole('region', { name: 'Your Templates' });
  const card = saved.getByRole('button', { name, exact: true });
  await expect(card).toHaveAttribute('aria-pressed', 'false');
  await press(card);
  await expect(card).toHaveAttribute('aria-pressed', 'true');
  await expect(card).toBeFocused();
  await press(saved.getByRole('button', { name: 'Undo' }));
  await expect(card).toHaveAttribute('aria-pressed', 'false');
  await expect(card).toBeFocused();
  await page.keyboard.press('Escape');
  await expect(settings).toHaveCount(0);
  await expect(open).toBeFocused();

  // From the document's menu, by its first letter: the others chosen one at a time or all at once, then Give, and Undo.
  const actions = page.getByRole('list', { name: 'Contents' }).getByRole('button', { name: `Actions: ${d1Header}`, exact: true });
  await press(actions);
  await page.keyboard.press('s');
  await expect(page.getByRole('menuitem', { name: 'Same Settings for Others…' })).toBeFocused();
  await page.keyboard.press('Enter');
  const sheet = page.getByRole('dialog', { name: 'Same Settings for Others' });
  await expect(sheet.getByRole('button', { name: 'Done' })).toBeFocused();
  const targets = sheet.getByRole('list', { name: 'Give them to' }).getByRole('button');
  await press(targets.first(), 'Space');
  await expect(targets.first()).toHaveAttribute('aria-pressed', 'true');
  await press(sheet.getByRole('button', { name: 'Choose All' }));
  await expect(targets.last()).toHaveAttribute('aria-pressed', 'true');
  await expect(sheet.getByRole('button', { name: 'Choose None' })).toBeFocused();
  const give = sheet.getByRole('button', { name: 'Give 2 Documents These Settings' });
  await press(give);
  await expect(sheet.getByRole('status')).toHaveText(`2 documents now have the same settings as ${d1Header}.`);
  await expect(give).toBeFocused();
  await press(sheet.getByRole('button', { name: 'Undo' }));
  await expect(sheet.getByRole('button', { name: 'Undo' })).toHaveCount(0);
  await expect(give).toBeFocused();
  await page.keyboard.press('Escape');
  await expect(sheet).toHaveCount(0);
  await expect(actions).toBeFocused();
});

test('exports a collection from its row in the Collections list, opening again on the format it last exported as in this browser, by keyboard', async ({
  page,
}) => {
  const pdf = await offersPdf(page);
  await page.goto('collections');
  const id = await made(page, 'Café letters');
  await made(page, 'Moscow letters');
  await page.reload();

  // Export… first among the row's actions: the editor's sheet, on the grid's first, since this browser has exported
  // nothing of the collection.
  const open = page.getByRole('button', { name: 'Export… Café letters', exact: true });
  await tabTo(page, open);
  await page.keyboard.press('Enter');
  const sheet = page.getByRole('dialog', { name: 'Export collection' });
  await expect(sheet.getByRole('radio', { name: firstFormat(pdf) })).toBeChecked();
  await axeCheck(page);
  // BibTeX, the card after Word, which follows HTML, saved: the format the sheet opens on next.
  await tabTo(page, sheet.getByRole('radio', { name: firstFormat(pdf) }));
  for (let step = 0; step < (pdf ? 3 : 2); step += 1) await page.keyboard.press('ArrowRight');
  await expect(sheet.getByRole('radio', { name: 'BibTeX, Reference manager' })).toBeChecked();
  await tabTo(page, sheet.getByRole('button', { name: 'Export BibTeX' }));
  const saving = page.waitForEvent('download');
  await page.keyboard.press('Enter');
  const bib = await saving;
  expect(bib.suggestedFilename()).toBe('Café letters.bib');
  expect(await readFile(await bib.path(), 'utf8')).toContain('@incollection{frus1961-63v06_d1,');
  await page.keyboard.press('Escape');
  await expect(sheet).toBeHidden();
  await expect(open).toBeFocused();

  // Opened again, from the row and after a reload, on BibTeX; another collection on the grid's first.
  await page.keyboard.press('Enter');
  await expect(sheet.getByRole('radio', { name: 'BibTeX, Reference manager' })).toBeChecked();
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(open).toBeFocused();
  await page.reload();
  await open.click();
  await expect(sheet.getByRole('radio', { name: 'BibTeX, Reference manager' })).toBeChecked();
  await page.keyboard.press('Escape');
  await page.getByRole('button', { name: 'Export… Moscow letters', exact: true }).click();
  await expect(sheet.getByRole('radio', { name: firstFormat(pdf) })).toBeChecked();
  await page.keyboard.press('Escape');
  // The editor's Export… opens the same sheet on the same format.
  await page.goto(`collections/${id}`);
  await page.getByRole('button', { name: 'Export…', exact: true }).click();
  await expect(sheet.getByRole('radio', { name: 'BibTeX, Reference manager' })).toBeChecked();
  await page.keyboard.press('Escape');
  expect((await recorded(page)).filter((row) => !exportsBefore.has(row.id)).map((row) => row.format)).toEqual(['bibtex']);
});
