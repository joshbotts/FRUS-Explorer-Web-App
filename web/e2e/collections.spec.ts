// S18d's done-when (docs/PLAN.md), S11c's: Playwright uses collections and their editor on Chromium
// with no axe violations. By keyboard: the Collections tab and New Collection; three section headings,
// three deep by Indent, the third offering no more; Add Documents' search, its documents in the order
// chosen; Sort by Date within each section, its line and its Undo (S42b); a note block with bold; an apparatus block, which goes
// where the kit puts it; and from the list Rename, the app's alert, where a name left empty keeps the
// old one, and Delete…, which asks the app's question (FRUS-Explorer#1831). Step 1's templates, each writing its
// seven settings and no block, the line a choice writes and its Undo, and Summaries offered once a document of the
// collection has a summary (PLAN's S33a). Step 2's ticks, each block's row at its usual place, with the lines under them,
// what the collection's volumes give a block and what its Note on the Text would say; its shortcuts, each line with its
// Undo; and the one tap a template in force offers (PLAN's S33b). By pointer: Excerpt from the selection bar
// into a collection the picker makes; the Research rail's Collections section and its Add to
// Collection; Add Documents' Browse; Move Up; Sort by Date across the whole collection; the document
// inspector's overrides, each choice's first item what it follows, and a section's defaults, which its
// documents follow; and Duplicate, then Rename. A document's and a section's settings (PLAN's S33c), by pointer,
// over a colleague's `.fruscollection` file: the section's defaults and its headnote default, which its documents
// then follow; step 1's list of the rows that set their own, and its Clear; a document's title and the date line
// under it, which the preview prints; and Write Your Own over Apple Intelligence's headnote, which saves the
// reader's own, its chip read as the line the export prints, naming them by the collection's author line. Selected
// passages (PLAN's S33d), by pointer, over two highlights made where d1's page reads them: the depth chosen in the
// document's settings, a passage unselected there, the row's chip of what the document prints, read aloud as its
// sentence, and the preview and the HTML export, which print the passage chosen with the sign where the rest of the
// text is left out, and its file, which carries the passage as its text. Against the image, whose user store holds
// none of these collections, and which each test leaves as it found it, keeping the collections an import brought
// in the run before.
import { readFile } from 'node:fs/promises';
import type { Locator, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { d1Text, d2Header, v06Title } from './expected';
import { expect, test, textIn } from './fixtures';
import { documentPath, dragOver } from './highlights';
import { backTabTo, tabTo } from './keyboard';
import { getJSON, removeNotesAndSummaries, type Run, run, send, settle, summariesPath } from './notes';

const d1Header = '1. Telegram From the Embassy in the Soviet Union';
const phrase = 'no insurmountable obstacles';
const addLabel = 'Add documents, a section heading, a note block, highlighted passages, or an apparatus block';

interface Entry {
  id: string;
  kind: string;
  depth: number;
  documentId: string;
  text?: string;
  runs?: Run[] | null;
  generatedBlockType?: string;
  includeFootnotesOverride?: boolean;
  headnoteDefault?: boolean;
  titleOverride?: string;
  dateLine?: string;
  selectedHighlightIds?: string[];
}

interface Detail {
  id: string;
  name: string;
  entries: Entry[];
  presets: { id: string; active: boolean }[];
  defaultBodyDepth: string;
  defaultIncludeHeadnote: boolean;
  includeWordCloud: boolean;
}

const collection = (page: Page, id: string) => getJSON<Detail>(page, `api/v1/me/collections/${id}`);
const listed = async (page: Page) => (await getJSON<{ items: { id: string; name: string }[] }>(page, 'api/v1/me/collections')).items;

/** The collection's outline: each entry's kind, its document, text or block, and its depth. */
async function outline(page: Page, id: string) {
  return (await collection(page, id)).entries.map((entry) => [
    entry.kind,
    entry.kind === 'document' ? entry.documentId : entry.kind === 'generated' ? entry.generatedBlockType : entry.text,
    entry.depth,
  ]);
}

/** The names of the rows `rows` finds, in order. */
const names = (rows: Locator) => rows.evaluateAll((elements) => elements.map((element) => element.getAttribute('aria-label')));

const exportsRecorded = async (page: Page) => (await getJSON<{ exports: { id: string }[] }>(page, 'api/v1/me/history')).exports;

// The collections and the exports there before each test, which it leaves; it deletes any it made, and the
// highlights it made.
let before = new Set<string>();
let exportsBefore = new Set<string>();
let highlightsMade: string[] = [];
test.beforeEach(async ({ page }) => {
  before = new Set((await listed(page)).map((item) => item.id));
  exportsBefore = new Set((await exportsRecorded(page)).map((row) => row.id));
  highlightsMade = [];
});
test.afterEach(async ({ page }) => {
  // From the Collections list, not an editor: an editor's preview, built again a second after a change,
  // would ask for a collection deleted under it, and the fixture counts the server's 404 as an error.
  await page.goto('collections');
  for (const item of await listed(page)) if (!before.has(item.id)) await send(page, 'DELETE', `api/v1/me/collections/${item.id}`);
  for (const row of await exportsRecorded(page)) if (!exportsBefore.has(row.id)) await send(page, 'DELETE', `api/v1/me/history/exports/${row.id}`);
  for (const id of highlightsMade) await send(page, 'DELETE', `api/v1/me/highlights/${id}`);
  await removeNotesAndSummaries(page);
});

/** A collection made through the API, holding d1 and d2, from a page of the app. */
async function made(page: Page, name: string): Promise<string> {
  const detail = (await send(page, 'POST', 'api/v1/me/collections', { name })) as Detail;
  await send(page, 'POST', `api/v1/me/collections/${detail.id}/documents`, {
    documents: [
      { volumeId: 'frus1961-63v06', documentId: 'd1' },
      { volumeId: 'frus1961-63v06', documentId: 'd2' },
    ],
  });
  return detail.id;
}

test('makes a collection three sections deep, with documents, a note block and an apparatus block, orders it and deletes it, by keyboard alone', async ({ page }) => {
  test.setTimeout(90_000);
  await page.goto('');
  const heading = page.getByRole('heading', { level: 1 });
  const tab = page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Collections', exact: true });
  await tabTo(page, tab);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/collections$/);
  await expect(heading).toHaveText('Collections');
  await axeCheck(page);

  // New Collection, the Mac's sheet: Create waits for a name, then opens the editor.
  await tabTo(page, page.getByRole('button', { name: 'New Collection', exact: true }).first());
  await page.keyboard.press('Enter');
  const sheet = page.getByRole('dialog', { name: 'New Collection' });
  await expect(sheet.getByRole('textbox', { name: 'Name' })).toBeFocused();
  const create = sheet.getByRole('button', { name: 'Create' });
  await expect(create).toHaveAttribute('aria-disabled', 'true');
  await axeCheck(page);
  await page.keyboard.type('Kennedy–Khrushchev letters');
  await expect(create).toHaveAttribute('aria-disabled', 'false');
  await page.keyboard.press('Enter');
  await expect(sheet).toHaveCount(0);
  await expect(page).toHaveURL(/\/collections\/[0-9A-F-]{36}$/i);
  await expect(heading).toHaveText('Kennedy–Khrushchev letters');
  await expect(heading).toBeFocused();
  await expect(textIn(page, 'No content yet. Add documents, headings, notes, and apparatus from the toolbar above.')).toBeVisible();
  const id = new URL(page.url()).pathname.split('/').pop()!;
  await axeCheck(page);

  const add = page.getByRole('button', { name: addLabel });
  const menu = page.getByRole('menu', { name: addLabel });
  const contents = page.getByRole('list', { name: 'Contents' });
  const rows = contents.locator('xpath=./li');
  const titles = contents.getByRole('textbox', { name: 'Section heading' });

  /** Opens Add, above focus or, with `below`, after it, and chooses the item `steps` down from the first. */
  async function addItem(steps: number, name: string, { below = false } = {}) {
    await (below ? tabTo(page, add) : backTabTo(page, add));
    await page.keyboard.press('Enter');
    await expect(menu.getByRole('menuitem', { name: 'Add Documents…' })).toBeFocused();
    for (let step = 0; step < steps; step++) await page.keyboard.press('ArrowDown');
    await expect(menu.getByRole('menuitem', { name, exact: true })).toBeFocused();
    await page.keyboard.press('Enter');
    await expect(menu).toHaveCount(0);
  }

  /** Indents the heading titled `title` from its row's menu, the web's way to the app's context menu. */
  async function indent(title: string) {
    const actions = contents.getByRole('button', { name: `Actions: ${title}` });
    // Its menu pressed again where it has focus, as after its last Indent: a Tab would go round the
    // whole page, the preview's frame beside Contents included (S18e).
    if (!(await actions.evaluate((element) => element === element.ownerDocument.activeElement))) await tabTo(page, actions);
    await page.keyboard.press('Enter');
    const rowMenu = page.getByRole('menu', { name: `Actions: ${title}` });
    await expect(rowMenu.getByRole('menuitem', { name: 'Rename' })).toBeFocused();
    // A letter goes to the next item it starts.
    await page.keyboard.press('i');
    await expect(rowMenu.getByRole('menuitem', { name: 'Indent' })).toBeFocused();
    await page.keyboard.press('Enter');
    await expect(rowMenu).toHaveCount(0);
    await expect(actions).toBeFocused();
  }

  // Three sections, each heading added at the end with its title focused, the second indented under
  // the first and the third under the second.
  await addItem(1, 'Add Section Heading', { below: true });
  await expect(titles.nth(0)).toBeFocused();
  await page.keyboard.type('Europe');
  await addItem(1, 'Add Section Heading');
  await expect(titles.nth(1)).toBeFocused();
  await page.keyboard.type('Soviet Union');
  await indent('Soviet Union');
  await addItem(1, 'Add Section Heading');
  await expect(titles.nth(2)).toBeFocused();
  await page.keyboard.type('Moscow embassy');
  await indent('Moscow embassy');
  await expect.poll(() => outline(page, id)).toEqual([
    ['heading', 'Europe', 1],
    ['heading', 'Soviet Union', 2],
    ['heading', 'Moscow embassy', 2],
  ]);
  await indent('Moscow embassy');
  await expect.poll(() => outline(page, id)).toEqual([
    ['heading', 'Europe', 1],
    ['heading', 'Soviet Union', 2],
    ['heading', 'Moscow embassy', 3],
  ]);
  // Three deep is the most: the third offers no Indent, only Outdent.
  await page.keyboard.press('Enter');
  const third = page.getByRole('menu', { name: 'Actions: Moscow embassy' });
  await expect(third.getByRole('menuitem', { name: 'Indent' })).toHaveAttribute('aria-disabled', 'true');
  await expect(third.getByRole('menuitem', { name: 'Outdent' })).not.toHaveAttribute('aria-disabled');
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(third).toHaveCount(0);
  await expect(contents.getByRole('button', { name: 'Actions: Moscow embassy' })).toBeFocused();
  await expect(rows).toHaveClass([/indent-0/, /indent-1/, /indent-2/]);

  // Add Documents: a search, and two of its results, the second first, which Add puts at the end in
  // the order chosen, inside the last section.
  await addItem(0, 'Add Documents…');
  const picker = page.getByRole('dialog', { name: 'Add Documents' });
  await expect(picker.getByRole('button', { name: 'Search', exact: true, pressed: true })).toBeFocused();
  const search = picker.getByRole('searchbox', { name: 'Search indexed documents' });
  await tabTo(page, search);
  await page.keyboard.type('treaties');
  await page.keyboard.press('Enter');
  const d1Box = picker.getByRole('checkbox', { name: d1Header });
  const d2Box = picker.getByRole('checkbox', { name: d2Header });
  await expect(d2Box).toBeVisible();
  await axeCheck(page);
  await tabTo(page, d2Box);
  await page.keyboard.press('Space');
  await backTabTo(page, d1Box);
  await page.keyboard.press('Space');
  await expect(d1Box).toBeChecked();
  await expect(d2Box).toBeChecked();
  await tabTo(page, picker.getByRole('button', { name: 'Add 2 Documents' }));
  await page.keyboard.press('Enter');
  await expect(picker).toHaveCount(0);
  await expect(page.getByRole('status').filter({ hasText: 'Added 2 documents' })).toBeAttached();
  const documents = contents.getByRole('group', { name: /^Document / });
  await expect.poll(() => names(documents)).toEqual([`Document ${d2Header}`, `Document ${d1Header}`]);
  await axeCheck(page);

  // Sort by Date, within each section: the documents in the order of their dates, under their heading.
  const sort = page.getByRole('button', { name: 'Sort by Date', exact: true });
  await tabTo(page, sort);
  await page.keyboard.press('Enter');
  const sortMenu = page.getByRole('menu', { name: 'Sort by Date' });
  await expect(sortMenu.getByRole('menuitem', { name: 'Across the Whole Collection' })).toBeFocused();
  await page.keyboard.press('ArrowDown');
  await expect(sortMenu.getByRole('menuitem', { name: 'Within Each Section' })).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(sort).toBeFocused();
  await expect.poll(() => names(documents)).toEqual([`Document ${d1Header}`, `Document ${d2Header}`]);
  // What it did is said under the toolbar, with Undo, which puts the order back and leaves the keyboard on the menu (S42b).
  const sorted = page.locator('.sort-line');
  await expect(sorted.getByRole('status')).toHaveText('Sorted 2 documents by date.');
  const undo = sorted.getByRole('button', { name: 'Undo', exact: true });
  await expect(undo).toHaveAccessibleDescription('Sorted 2 documents by date.');
  await tabTo(page, undo);
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(sort).toBeFocused();
  await expect(undo).toHaveCount(0);
  await expect(sorted.getByRole('status')).toHaveText('');
  await expect.poll(() => names(documents)).toEqual([`Document ${d2Header}`, `Document ${d1Header}`]);
  await expect(page.getByRole('status').filter({ hasText: 'The documents are in the order they had before the sort.' })).toBeAttached();
  await axeCheck(page);
  // Sorted again, and once more over documents in date order, which the line of the first still stands for.
  for (const item of ['Within Each Section', 'Across the Whole Collection']) {
    await page.keyboard.press('Enter');
    if (item === 'Within Each Section') await page.keyboard.press('ArrowDown');
    await expect(sortMenu.getByRole('menuitem', { name: item })).toBeFocused();
    await page.keyboard.press('Enter');
    await expect(sorted.getByRole('status')).toHaveText('Sorted 2 documents by date.');
    await expect.poll(() => names(documents)).toEqual([`Document ${d1Header}`, `Document ${d2Header}`]);
  }

  // A note block, its editor open in place, with a word made bold by the app's ⌘B.
  await addItem(2, 'Add Note Block');
  const body = contents.getByRole('textbox', { name: 'Note block' });
  await expect(body).toBeFocused();
  await settle(page);
  await page.keyboard.type('Read these two together');
  await page.keyboard.press('Control+Shift+ArrowLeft');
  await settle(page);
  await page.keyboard.press('ControlOrMeta+b');
  await expect(contents.getByRole('toolbar', { name: 'Text formatting' }).getByRole('button', { name: 'Bold' })).toHaveAttribute('aria-pressed', 'true');
  await axeCheck(page);
  await tabTo(page, contents.getByRole('button', { name: 'Done', exact: true }));
  await page.keyboard.press('Enter');
  await expect(body).toHaveCount(0);
  await expect(contents.getByRole('button', { name: 'Edit: Note block' })).toBeFocused();
  await expect
    .poll(async () => (await collection(page, id)).entries.find((entry) => entry.kind === 'prose')?.runs)
    .toEqual([run('Read these two '), run('together', { bold: true })]);

  // An apparatus block: the chronology, which the kit puts at the front, past Add to Archives Visit…, which the iPad's Add
  // menu holds before its Apparatus (S30d).
  await addItem(6, 'Chronology');
  await expect(contents.getByRole('button', { name: 'Actions: Chronology' })).toBeFocused();
  await expect(contents.getByRole('group', { name: 'Generated block: Chronology' })).toContainText(
    'Lists 2 documents. Generated from this collection’s documents at export and in the preview.',
  );
  await expect.poll(() => outline(page, id)).toEqual([
    ['generated', 'chronology', 0],
    ['heading', 'Europe', 1],
    ['heading', 'Soviet Union', 2],
    ['heading', 'Moscow embassy', 3],
    ['document', 'd1', 3],
    ['document', 'd2', 3],
    ['prose', 'Read these two together', 3],
  ]);
  await expect(rows).toHaveClass([/indent-0/, /indent-0/, /indent-1/, /indent-2/, /indent-3/, /indent-3/, /indent-3/]);
  await axeCheck(page);

  // Rename, from the list, is the app's Rename Collection alert: its field holds the name, Escape is its
  // Cancel, a name left empty keeps the old one, and focus comes back to the row's Rename each time.
  await backTabTo(page, tab, 80);
  await page.keyboard.press('Enter');
  await expect(heading).toHaveText('Collections');
  const rename = page.getByRole('button', { name: 'Rename Kennedy–Khrushchev letters', exact: true });
  await tabTo(page, rename);
  await page.keyboard.press('Enter');
  const alert = page.getByRole('dialog', { name: 'Rename Collection' });
  const field = alert.getByRole('textbox', { name: 'Collection Name' });
  await expect(field).toBeFocused();
  await expect(field).toHaveValue('Kennedy–Khrushchev letters');
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(alert).toHaveCount(0);
  await expect(rename).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(field).toBeFocused();
  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.press('Backspace');
  await expect(field).toHaveValue('');
  await page.keyboard.press('Enter');
  await expect(alert).toHaveCount(0);
  await expect(rename).toBeFocused();
  expect((await collection(page, id)).name).toBe('Kennedy–Khrushchev letters');
  // A new name: the row, the most recently changed, comes first under it, its Rename still focused.
  await page.keyboard.press('Enter');
  await expect(field).toHaveValue('Kennedy–Khrushchev letters');
  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.type('Kennedy–Khrushchev letters, 1961');
  await page.keyboard.press('Enter');
  await expect(alert).toHaveCount(0);
  const collections = page.getByRole('list', { name: 'Collections', exact: true });
  await expect(collections.getByRole('link').first()).toHaveText('Kennedy–Khrushchev letters, 1961');
  await expect(page.getByRole('button', { name: 'Rename Kennedy–Khrushchev letters, 1961', exact: true })).toBeFocused();
  expect((await collection(page, id)).name).toBe('Kennedy–Khrushchev letters, 1961');

  // Delete…, from the list, asks the app's question first.
  const remove = page.getByRole('button', { name: 'Delete… Kennedy–Khrushchev letters, 1961', exact: true });
  await tabTo(page, remove);
  await page.keyboard.press('Enter');
  const confirm = page.getByRole('alertdialog', { name: 'Delete “Kennedy–Khrushchev letters, 1961”?' });
  await expect(confirm).toContainText(
    'Its section headings, note blocks and headnotes go with it. The documents in it, and your notes and highlights on them, stay.',
  );
  await expect(confirm.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('Tab');
  await expect(confirm.getByRole('button', { name: 'Delete', exact: true })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(confirm).toHaveCount(0);
  await expect(remove).toHaveCount(0);
  // Focus goes to the next row's Delete…, else New Collection, never to the page's body.
  await expect.poll(() => page.evaluate(() => document.activeElement?.textContent)).toMatch(/^(Delete…|New Collection)$/);
  expect((await listed(page)).some((item) => item.id === id)).toBe(false);
});

test('asks before a row’s delete takes the reader’s work, in the app’s words for what it holds, and deletes a row holding none at once, by keyboard alone', async ({ page }) => {
  test.setTimeout(90_000);
  await page.goto('collections');
  // d1 with a title of the reader's, d2 at its defaults, a note block with text, a bibliography and a heading with a section default.
  const id = await made(page, 'Held rows');
  const path = `api/v1/me/collections/${id}`;
  const block = (await send(page, 'POST', `${path}/blocks`, { kind: 'prose' })) as { entryIds: string[] };
  await send(page, 'PATCH', `${path}/entries/${block.entryIds[0]}`, { text: 'Read these two together', runs: null });
  const bibliography = (await send(page, 'POST', `${path}/blocks`, { generatedBlockType: 'bibliography' })) as { entryIds: string[] };
  const heading = (await send(page, 'POST', `${path}/blocks`, { kind: 'heading' })) as { entryIds: string[] };
  await send(page, 'PATCH', `${path}/entries/${heading.entryIds[0]}`, { text: 'Europe', bodyDepthOverride: 'index' });
  // A heading added lands before the back matter, here the bibliography (FRUS-Explorer#2029). With the bibliography
  // moved before it, the rows are in the order the deletes below walk.
  await send(page, 'POST', `${path}/move`, { entryId: bibliography.entryIds[0], before: heading.entryIds[0] });
  const d1 = (await collection(page, id)).entries.find((entry) => entry.documentId === 'd1')!;
  await send(page, 'PATCH', `${path}/entries/${d1.id}`, { titleOverride: 'The first telegram' });
  await page.goto(`collections/${id}`);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Held rows');
  const contents = page.getByRole('list', { name: 'Contents' });
  await expect.poll(() => outline(page, id)).toEqual([
    ['document', 'd1', 0],
    ['document', 'd2', 0],
    ['prose', 'Read these two together', 0],
    ['generated', 'bibliography', 0],
    ['heading', 'Europe', 1],
  ]);

  /** Chooses a row's delete from its menu, by keyboard: the menu's last item, or `up` above it. */
  async function chooseDelete(name: string, up = 0) {
    const actions = contents.getByRole('button', { name: `Actions: ${name}` });
    if (!(await actions.evaluate((element) => element === element.ownerDocument.activeElement))) await tabTo(page, actions, 80);
    await page.keyboard.press('Enter');
    const menu = page.getByRole('menu', { name: `Actions: ${name}` });
    await page.keyboard.press('End');
    for (let step = 0; step < up; step++) await page.keyboard.press('ArrowUp');
    await page.keyboard.press('Enter');
    await expect(menu).toHaveCount(0);
    return actions;
  }

  // The note block: Delete Note Block?, Cancel focused; Escape is its Cancel, focus back on the row's menu.
  const blockMenu = await chooseDelete('Note block');
  const noteBlock = page.getByRole('alertdialog', { name: 'Delete Note Block?' });
  await expect(noteBlock).toContainText('Its text goes with it.');
  await expect(noteBlock.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(noteBlock).toHaveCount(0);
  await expect(blockMenu).toBeFocused();
  // Asked again, Delete Note Block deletes it, and focus goes on to the next row's menu, the bibliography's.
  await chooseDelete('Note block');
  await page.keyboard.press('Tab');
  await expect(noteBlock.getByRole('button', { name: 'Delete Note Block' })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(noteBlock).toHaveCount(0);
  await expect(contents.getByRole('button', { name: 'Actions: Bibliography' })).toBeFocused();

  // An apparatus block holds nothing of the reader's, and goes at once.
  await chooseDelete('Bibliography');
  await expect(contents.getByRole('button', { name: 'Actions: Europe' })).toBeFocused();
  await expect(page.getByRole('alertdialog')).toHaveCount(0);

  // The heading's Delete Heading Only: Delete Heading?, its section defaults going with it.
  await chooseDelete('Europe', 1);
  const headingQuestion = page.getByRole('alertdialog', { name: 'Delete Heading?' });
  await expect(headingQuestion).toContainText(
    'Its section defaults go with it. The entries under it stay.',
  );
  await expect(headingQuestion.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('Tab');
  await expect(headingQuestion.getByRole('button', { name: 'Delete Heading' })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(headingQuestion).toHaveCount(0);
  await expect(contents.getByRole('button', { name: `Actions: ${d2Header}` })).toBeFocused();

  // A document at its defaults goes at once; one with a title of the reader's, which its row leads with, asks Remove
  // Document?.
  await chooseDelete(d2Header);
  await expect(page.getByRole('alertdialog')).toHaveCount(0);
  await expect(contents.getByRole('button', { name: 'Actions: The first telegram' })).toBeFocused();
  await expect(contents.getByRole('group', { name: 'Document The first telegram' })).toContainText(d1Header);
  await chooseDelete('The first telegram');
  const documentQuestion = page.getByRole('alertdialog', { name: 'Remove Document?' });
  await expect(documentQuestion).toContainText(
    'Its settings in this collection go with it. The document, and your notes and highlights on it, stay.',
  );
  await expect(documentQuestion.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('Tab');
  await expect(documentQuestion.getByRole('button', { name: 'Remove Document' })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(documentQuestion).toHaveCount(0);
  await expect.poll(() => outline(page, id)).toEqual([]);
  await expect(page.getByRole('button', { name: addLabel })).toBeFocused();
});

test('offers the app’s templates in step 1, says what a choice changed and undoes it, Summaries once a document has a summary, by pointer', async ({
  page,
}) => {
  await page.goto('collections');
  const id = await made(page, 'Berlin briefing');
  await page.goto(`collections/${id}`);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Berlin briefing');
  const contents = page.getByRole('list', { name: 'Contents' });
  await expect(contents.getByRole('group', { name: /^Document / })).toHaveCount(2);

  // Step 1's row, closed as the sheet opens, names the template in force or the nearest; opened, its templates.
  async function openStep(summary: string) {
    await page.getByRole('button', { name: 'Collection settings', exact: true }).click();
    const settings = page.getByRole('dialog', { name: 'Collection settings' });
    await expect(settings.getByRole('button', { name: 'Done' })).toBeFocused();
    const row = settings.getByRole('button', { name: 'Step 1, Documents' });
    await expect(row).toHaveAttribute('aria-expanded', 'false');
    await expect(row).toHaveAccessibleDescription(summary);
    await row.click();
    await expect(row).toHaveAttribute('aria-expanded', 'true');
    const templates = settings.getByRole('region', { name: 'Templates' });
    return { settings, row, templates, presets: templates.locator('button[aria-pressed]') };
  }

  // No document has a summary: no Summaries. A new collection, the volume's heading leading as the app's New Collection
  // makes one (decision 159), is no template's, and the line says how.
  const first = await openStep('Like Full text as printed · 2 differ');
  const { row, templates } = first;
  let { settings, presets } = first;
  await expect(presets).toHaveText([
    /^Full text as printed/,
    /^Full text with your annotations/,
    /^Citations with your notes/,
    /^Citations with source notes/,
    /^Full text with everything/,
  ]);
  await expect(textIn(templates, 'Like Full text as printed, except Archival source note, Off; and Research notes, On.')).toBeVisible();
  await expect(settings.getByRole('combobox', { name: 'Opening' })).toHaveValue('volumeHeading');
  await axeCheck(page);
  // Full text with your annotations, the second of its row: its seven, what changed said under the row, and Undo the
  // next stop.
  const annotated = presets.filter({ hasText: 'Full text with your annotations' });
  await annotated.click();
  await expect(annotated).toHaveAttribute('aria-pressed', 'true');
  await expect(annotated).toHaveAccessibleDescription(/^Active\b/);
  await expect(templates.getByRole('status').filter({ hasText: 'Changed' })).toHaveText(
    'Changed Footnotes from On to Off, Archival source note from Off to On, Highlights in body from Off to On and Headnotes from Off to On.',
  );
  await expect(annotated).toBeFocused();
  await page.keyboard.press('Tab');
  await expect(templates.getByRole('button', { name: 'Undo' })).toBeFocused();
  await expect(row).toHaveAccessibleDescription('Full text with your annotations');
  await expect(settings.getByRole('combobox', { name: 'Opening' })).toHaveValue('volumeHeading');
  await expect(settings.getByRole('combobox', { name: 'Body depth' })).toHaveValue('full');
  await expect(settings.getByRole('switch', { name: 'Headnotes' })).toBeChecked();
  await axeCheck(page);
  // Undo puts back what was there, and the keyboard goes back to the card.
  await templates.getByRole('button', { name: 'Undo' }).click();
  await expect(annotated).toBeFocused();
  await expect(annotated).toHaveAttribute('aria-pressed', 'false');
  await expect(templates.getByRole('button', { name: 'Undo' })).toHaveCount(0);
  await expect(settings.getByRole('switch', { name: 'Headnotes' })).not.toBeChecked();
  await expect(row).toHaveAccessibleDescription('Like Full text as printed · 2 differ');
  // Chosen again and kept: its headnotes on each document, and no block brought with it.
  await annotated.click();
  await expect(annotated).toHaveAttribute('aria-pressed', 'true');
  await settings.getByRole('button', { name: 'Done' }).click();
  await expect(settings).toHaveCount(0);
  await expect(contents.getByRole('group', { name: `Document ${d1Header}` }).getByRole('listitem')).toHaveText(['Headnote']);
  await expect(contents.getByRole('group', { name: /^Generated block/ })).toHaveCount(0);
  expect((await collection(page, id)).presets.filter((preset) => preset.active).map((preset) => preset.id)).toEqual([
    'fullTextWithAnnotations',
  ]);

  // A summary of d1's, and the editor read again: Summaries is offered, and makes the documents summaries, the
  // headnotes off and Highlights in body without text to draw in, the word cloud as it was.
  await send(page, 'POST', summariesPath, { responseText: 'A cordial opening, and an offer of talks.' });
  await page.reload();
  await expect(contents.getByRole('group', { name: /^Document / })).toHaveCount(2);
  ({ settings, presets } = await openStep('Full text with your annotations'));
  await expect(presets).toHaveText([
    /^Full text as printed/,
    /^Full text with your annotations/,
    /^Summaries/,
    /^Citations with your notes/,
    /^Citations with source notes/,
    /^Full text with everything/,
  ]);
  await presets.filter({ hasText: /^Summaries/ }).click();
  await expect(presets.filter({ hasText: /^Summaries/ })).toHaveAttribute('aria-pressed', 'true');
  await expect(presets.filter({ hasText: 'Full text with your annotations' })).toHaveAttribute('aria-pressed', 'false');
  await expect(settings.getByRole('combobox', { name: 'Body depth' })).toHaveValue('summaryOnly');
  await expect(settings.getByRole('switch', { name: 'Headnotes' })).not.toBeChecked();
  await expect(settings.getByRole('switch', { name: 'Highlights in body' })).toBeDisabled();
  await expect(settings.getByRole('button', { name: 'Step 2, Apparatus' })).toHaveAccessibleDescription('Contents by citation');
  await axeCheck(page);
  await settings.getByRole('button', { name: 'Done' }).click();
  await expect(contents.getByRole('group', { name: `Document ${d1Header}` }).getByRole('listitem')).toHaveCount(0);
  const overview = await collection(page, id);
  expect([overview.defaultBodyDepth, overview.defaultIncludeHeadnote, overview.includeWordCloud]).toEqual(['summaryOnly', false, false]);
  expect(overview.presets.filter((preset) => preset.active).map((preset) => preset.id)).toEqual(['summaries']);
});

test('ticks step 2’s blocks with their lines, applies its shortcuts and undoes them, and adds a template’s suggested blocks in one tap, by pointer', async ({
  page,
}) => {
  test.setTimeout(90_000);
  await page.goto('collections');
  const id = await made(page, 'Apparatus briefing');
  const path = `api/v1/me/collections/${id}`;
  // A document of 1894, whose volume the editors tagged no person or abbreviation in and wrote no source note in; and the
  // footnotes left out, which a Note on the Text would say. Its number is neither of the other two's: a new collection
  // opens on the volume's heading, under which the kit names each document's region by its number alone (J16), so two
  // documents of one number in two volumes give two regions of one name, which axe reports.
  await send(page, 'POST', `${path}/documents`, { documents: [{ volumeId: 'frus1894Nicaragua', documentId: 'd3' }] });
  await send(page, 'PATCH', path, { includeFootnotes: false });
  await page.goto(`collections/${id}`);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Apparatus briefing');
  const contents = page.getByRole('list', { name: 'Contents' });
  await expect(contents.getByRole('group', { name: /^Document / })).toHaveCount(3);

  // Step 2's row, closed as the sheet opens, says what the collection has; opened, its ticks in step 2's order.
  await page.getByRole('button', { name: 'Collection settings', exact: true }).click();
  const settings = page.getByRole('dialog', { name: 'Collection settings' });
  const row = settings.getByRole('button', { name: 'Step 2, Apparatus' });
  await expect(row).toHaveAttribute('aria-expanded', 'false');
  await expect(row).toHaveAccessibleDescription('Contents by citation');
  await row.click();
  await expect(row).toHaveAttribute('aria-expanded', 'true');
  await expect(settings.getByRole('button', { name: 'Step 1, Documents' })).toHaveAttribute('aria-expanded', 'false');
  const shortcuts = settings.getByRole('region', { name: 'Shortcuts' });
  const blocks = settings.getByRole('region', { name: 'Blocks' });
  const tick = (name: string) => blocks.getByRole('switch', { name, exact: true });
  const blockNames = [
    'Bibliography',
    'Chronology',
    'Sources & Archives',
    'Persons Index',
    'Thematic Index',
    'Documents Cited, Not Included',
    'Abbreviations & Terms',
    'Archival Files Cited',
    'Note on the Text',
  ];
  await expect(blocks.locator('label.switch')).toHaveText(blockNames);
  for (const name of blockNames) await expect(tick(name)).not.toBeChecked();
  // Under a tick, what the collection's two volumes give its block, and what the Note would say.
  const noteLine =
    'This collection’s export adds your own changes to what FRUS volumes printed: it adds your titles or headnotes, or leaves something out. A Note on the Text would say so.';
  const peopleLine = 'The editors tagged people in 1 of this collection’s 2 volumes, and only that volume’s people are listed.';
  await expect(tick('Persons Index')).toHaveAccessibleDescription(peopleLine);
  await expect(tick('Sources & Archives')).toHaveAccessibleDescription(
    'The editors wrote source notes in 1 of this collection’s 2 volumes, and only that volume’s sources are listed.',
  );
  await expect(tick('Abbreviations & Terms')).toHaveAccessibleDescription(
    'The editors linked abbreviations in 1 of this collection’s 2 volumes, and only that volume’s terms are listed.',
  );
  await expect(tick('Documents Cited, Not Included')).toHaveAccessibleDescription('');
  await expect(tick('Note on the Text')).toHaveAccessibleDescription(noteLine);
  await axeCheck(page);

  // A tick puts its block's row at its usual place: the Note last, another block at the end ahead of it, a Chronology
  // first. The Note's line goes once the collection has one.
  await tick('Note on the Text').click();
  await expect(tick('Note on the Text')).toBeChecked();
  await expect(tick('Note on the Text')).toHaveAccessibleDescription('');
  await tick('Persons Index').click();
  await expect(tick('Persons Index')).toBeChecked();
  await tick('Chronology').click();
  await expect(tick('Chronology')).toBeChecked();
  await expect(row).toHaveAccessibleDescription('Contents by citation · Chronology · Persons Index · Note on the Text');
  await expect
    .poll(() => outline(page, id))
    .toEqual([
      ['generated', 'chronology', 0],
      ['document', 'd1', 0],
      ['document', 'd2', 0],
      ['document', 'd3', 0],
      ['generated', 'personsIndex', 0],
      ['generated', 'noteOnTheText', 0],
    ]);
  await axeCheck(page);

  // All: every block and the word cloud, said under the shortcuts, with Undo the stop after them; Undo puts back what was.
  const all = shortcuts.getByRole('button', { name: 'All', exact: true });
  const none = shortcuts.getByRole('button', { name: 'None', exact: true });
  await all.click();
  const line = shortcuts.getByRole('status');
  await expect(line).toHaveText(
    'Added Bibliography; Sources & Archives; Thematic Index; Documents Cited, Not Included; Abbreviations & Terms; and Archival Files Cited. Word-cloud overview on.',
  );
  for (const name of blockNames) await expect(tick(name)).toBeChecked();
  await expect(settings.getByRole('switch', { name: 'Word-cloud overview' })).toBeChecked();
  await page.keyboard.press('Tab');
  await expect(none).toBeFocused();
  await page.keyboard.press('Tab');
  await expect(shortcuts.getByRole('button', { name: 'Undo' })).toBeFocused();
  await axeCheck(page);
  await shortcuts.getByRole('button', { name: 'Undo' }).click();
  await expect(all).toBeFocused();
  await expect(line).toHaveText('');
  await expect(row).toHaveAccessibleDescription('Contents by citation · Chronology · Persons Index · Note on the Text');
  await expect(settings.getByRole('switch', { name: 'Word-cloud overview' })).not.toBeChecked();
  // Suggested for… a template, the nearest first, Summaries for these documents, which differ from its in their depth
  // alone: Full text as printed's blocks, and none other.
  await shortcuts.getByRole('button', { name: 'Suggested for…' }).click();
  const suggestions = page.getByRole('menu', { name: 'Suggested for…' });
  await expect(suggestions.getByRole('menuitem').first()).toHaveText('Suggested for Summaries');
  await suggestions.getByRole('menuitem', { name: 'Suggested for Full text as printed' }).click();
  await expect(line).toHaveText('Added Bibliography and Sources & Archives. Removed Chronology and Persons Index.');
  await expect(row).toHaveAccessibleDescription('Contents by citation · Bibliography · Sources & Archives · Note on the Text');
  // None: no block.
  await none.click();
  await expect(line).toHaveText('Removed Bibliography, Sources & Archives and Note on the Text.');
  for (const name of blockNames) await expect(tick(name)).not.toBeChecked();
  await expect.poll(async () => (await outline(page, id)).filter(([kind]) => kind === 'generated')).toEqual([]);

  // Full text as printed in step 1, which closes step 2, and Next: Apparatus, which opens it again; then the one tap
  // under the rows, which adds the template's suggested blocks and no other, with its line and Undo.
  await settings.getByRole('button', { name: 'Step 1, Documents' }).click();
  await expect(row).toHaveAttribute('aria-expanded', 'false');
  const printed = settings.getByRole('region', { name: 'Templates' }).locator('button[aria-pressed]').filter({ hasText: 'Full text as printed' });
  await printed.click();
  await expect(printed).toHaveAttribute('aria-pressed', 'true');
  await settings.getByRole('button', { name: 'Next: Apparatus' }).click();
  await expect(row).toHaveAttribute('aria-expanded', 'true');
  await expect(row).toBeFocused();
  const offer = settings.getByRole('button', { name: 'Add Bibliography, Sources & Archives and Note on the Text' });
  await expect(offer).toHaveAccessibleDescription('Suggested for Full text as printed. Adds and removes nothing else.');
  await tick('Persons Index').click();
  await expect(tick('Persons Index')).toBeChecked();
  await axeCheck(page);
  await offer.click();
  const undo = settings.getByRole('button', { name: 'Undo' }).first();
  await expect(undo).toBeFocused();
  await expect(settings.getByRole('status').first()).toHaveText('Added Bibliography, Sources & Archives and Note on the Text.');
  await expect(row).toHaveAccessibleDescription('Contents by citation · Bibliography · Sources & Archives · Persons Index · Note on the Text');
  await expect(offer).toHaveCount(0);
  await undo.click();
  await expect(offer).toBeFocused();
  await expect(row).toHaveAccessibleDescription('Contents by citation · Persons Index');

  // Done: the outline's row of the block says what the collection's volumes give it, as its tick does.
  await settings.getByRole('button', { name: 'Done' }).click();
  await expect(settings).toHaveCount(0);
  await expect(contents.getByRole('group', { name: 'Generated block: Persons Index' })).toContainText(peopleLine);
  expect(await outline(page, id)).toEqual([
    ['document', 'd1', 0],
    ['document', 'd2', 0],
    ['document', 'd3', 0],
    ['generated', 'personsIndex', 0],
  ]);
  await axeCheck(page);
});

test('freezes an excerpt from the selection bar, adds the document from the rail, and configures it and its section, by pointer', async ({ page }) => {
  test.setTimeout(90_000);
  await page.goto(documentPath);
  await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();

  // Excerpt, after the colours, opens the picker for an excerpt.
  await dragOver(page, phrase);
  const bar = page.getByRole('toolbar', { name: 'Selection' });
  await bar.getByRole('button', { name: 'Excerpt', exact: true }).click();
  const picker = page.getByRole('dialog', { name: 'Add Excerpt to Collection' });
  await expect(picker.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await expect(bar).toBeHidden();
  await axeCheck(page);

  // New Collection, from the picker, which lists it first, then takes the excerpt into it.
  await picker.getByRole('button', { name: 'New Collection', exact: true }).click();
  const sheet = page.getByRole('dialog', { name: 'New Collection' });
  await sheet.getByRole('textbox', { name: 'Name' }).fill('Excerpts for teaching');
  await sheet.getByRole('button', { name: 'Create' }).click();
  await expect(sheet).toHaveCount(0);
  const choices = picker.getByRole('list', { name: 'Collections' }).getByRole('button');
  await expect(choices.first()).toContainText('Excerpts for teaching0 documents');
  await axeCheck(page);
  // Added shows for 0.6 s, which a slow answer can leave between two of Playwright's checks; the
  // picker's close a moment after it, and the server's copy, are what the spec waits for.
  await choices.first().click();
  await expect(picker).toHaveCount(0);
  const [mine] = (await listed(page)).filter((item) => !before.has(item.id));
  expect((await collection(page, mine.id)).entries.map((entry) => [entry.kind, entry.documentId, entry.text])).toEqual([['excerpt', 'd1', phrase]]);

  // The rail's Collections: an excerpt makes the document no member; Add to Collection does.
  await page.getByRole('button', { name: 'Research', exact: true }).click();
  const rail = page.getByRole('complementary', { name: 'Research' });
  const section = rail.getByRole('button', { name: 'Collections', exact: true });
  await section.click();
  await expect(section).toHaveAttribute('aria-expanded', 'true');
  await expect(textIn(rail, 'Not in any collection yet.')).toBeVisible();
  await rail.getByRole('button', { name: 'Add to Collection' }).click();
  const adding = page.getByRole('dialog', { name: 'Add to Collection', exact: true });
  await adding.getByRole('list', { name: 'Collections' }).getByRole('button', { name: /^Excerpts for teaching/ }).click();
  await expect(adding).toHaveCount(0);
  const link = rail.getByRole('link', { name: 'Excerpts for teaching', exact: true });
  await expect(link).toBeVisible();
  await expect(rail.getByRole('button', { name: 'Collections, 1 collection' })).toHaveAttribute('aria-expanded', 'true');
  await axeCheck(page);

  // Its name opens the editor: the excerpt, then the document.
  await link.click();
  await expect(page).toHaveURL(new RegExp(`/collections/${mine.id}$`));
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Excerpts for teaching');
  const contents = page.getByRole('list', { name: 'Contents' });
  await expect(contents.getByRole('group', { name: `Excerpt from d1: ${phrase}` })).toBeVisible();
  const documents = contents.getByRole('group', { name: /^Document / });
  await expect.poll(() => names(documents)).toEqual([`Document ${d1Header}`]);
  await axeCheck(page);

  // Add Documents' Browse: the volume's documents, the one held saying so.
  await page.getByRole('button', { name: 'Add Documents…', exact: true }).click();
  const browse = page.getByRole('dialog', { name: 'Add Documents' });
  await browse.getByRole('button', { name: 'Browse', exact: true }).click();
  await browse.getByRole('searchbox', { name: 'Filter volumes by title or ID' }).fill('frus1961-63v06');
  await browse.getByRole('button', { name: v06Title }).click();
  await expect(browse.getByRole('heading', { name: v06Title })).toBeVisible();
  await expect(browse.getByRole('listitem').filter({ hasText: d1Header })).toContainText('In collection');
  await browse.getByRole('checkbox', { name: d2Header }).check();
  await axeCheck(page);
  await browse.getByRole('button', { name: 'Add 1 Document' }).click();
  await expect(browse).toHaveCount(0);
  await expect.poll(() => names(documents)).toEqual([`Document ${d1Header}`, `Document ${d2Header}`]);

  // Move Up, from d2's menu, then Sort by Date across the whole collection, which puts it back.
  await contents.getByRole('button', { name: `Actions: ${d2Header}` }).click();
  await page.getByRole('menu', { name: `Actions: ${d2Header}` }).getByRole('menuitem', { name: 'Move Up' }).click();
  await expect.poll(() => names(documents)).toEqual([`Document ${d2Header}`, `Document ${d1Header}`]);
  await page.getByRole('button', { name: 'Sort by Date', exact: true }).click();
  await page.getByRole('menu', { name: 'Sort by Date' }).getByRole('menuitem', { name: 'Across the Whole Collection' }).click();
  await expect.poll(() => names(documents)).toEqual([`Document ${d1Header}`, `Document ${d2Header}`]);
  await expect(contents.getByRole('group').first()).toHaveAccessibleName(`Excerpt from d1: ${phrase}`);

  // d1's inspector: each choice's first item says what it follows (L44), an override shows on the row, and the
  // excerpt the collection holds from it is listed.
  const configure = contents.getByRole('button', { name: `Configure: ${d1Header}` });
  await configure.click();
  let inspector = page.getByRole('dialog', { name: 'Excerpts for teaching' });
  await expect(inspector.getByRole('button', { name: 'Done' })).toBeFocused();
  await expect(textIn(inspector, 'No research notes')).toBeVisible();
  const depth = inspector.getByRole('combobox', { name: 'Body depth' });
  await expect(depth).toHaveValue('');
  // What it follows, the collection's depth, and, as no summary of the document is stored, why Summary only is not
  // offered (S18f).
  await expect(depth.getByRole('option').first()).toHaveText('Follow the collection: Full document');
  await expect(depth).toHaveAccessibleDescription(
    'Summary only is not offered: this document has no summary stored. Summaries are generated on demand for documents that don’t already have one for this prompt. Requires Apple Intelligence.',
  );
  await expect(inspector.getByRole('region', { name: 'Excerpts in This Collection' })).toContainText(phrase);
  await axeCheck(page);
  await depth.selectOption({ label: 'Index / outline' });
  await expect(depth).toHaveAccessibleDescription(
    'Summary only is not offered: this document has no summary stored. Summaries are generated on demand for documents that don’t already have one for this prompt. Requires Apple Intelligence.',
  );
  await inspector.getByRole('button', { name: 'Done' }).click();
  await expect(inspector).toHaveCount(0);
  await expect(configure).toBeFocused();
  await expect(contents.getByRole('group', { name: `Document ${d1Header}` }).getByRole('listitem')).toHaveText(['Index']);

  // A section heading, moved up over d2, which it then holds; d2 follows its defaults.
  await page.getByRole('button', { name: addLabel }).click();
  await page.getByRole('menu', { name: addLabel }).getByRole('menuitem', { name: 'Add Section Heading' }).click();
  await expect(contents.getByRole('textbox', { name: 'Section heading' })).toBeFocused();
  await page.keyboard.type('Memoranda');
  await contents.getByRole('button', { name: 'Actions: Memoranda' }).click();
  await page.getByRole('menu', { name: 'Actions: Memoranda' }).getByRole('menuitem', { name: 'Move Up' }).click();
  await expect.poll(() => outline(page, mine.id)).toEqual([
    ['excerpt', phrase, 0],
    ['document', 'd1', 0],
    ['heading', 'Memoranda', 1],
    ['document', 'd2', 1],
  ]);
  await contents.getByRole('button', { name: 'Section defaults', exact: true }).click();
  inspector = page.getByRole('dialog', { name: 'Excerpts for teaching' });
  await expect(inspector.getByRole('region', { name: 'Section', exact: true })).toContainText('Memoranda');
  const defaults = inspector.getByRole('region', { name: 'Section Defaults' });
  await defaults.getByRole('combobox', { name: 'Footnotes' }).selectOption({ label: 'Off' });
  await axeCheck(page);
  await expect
    .poll(async () => (await collection(page, mine.id)).entries.find((entry) => entry.kind === 'heading')?.includeFootnotesOverride)
    .toBe(false);
  await inspector.getByRole('button', { name: 'Done' }).click();
  await expect(inspector).toHaveCount(0);
  await contents.getByRole('button', { name: `Configure: ${d2Header}` }).click();
  inspector = page.getByRole('dialog', { name: 'Excerpts for teaching' });
  const footnotes = inspector.getByRole('region', { name: 'Export Overrides' }).getByRole('combobox', { name: 'Footnotes' });
  await expect(footnotes).toHaveValue('');
  await expect(footnotes.getByRole('option').first()).toHaveText('Follow the section: Off');
  await axeCheck(page);
  await inspector.getByRole('button', { name: 'Done' }).click();
});

/**
 * A colleague's `.fruscollection` file, as the app writes one (L58): a section of two documents, d1 with Apple
 * Intelligence's headnote, in a collection whose author line names its compiler.
 */
const colleaguesFile = {
  format: 'fruscollection',
  formatVersion: 2,
  minimumReaderVersion: 1,
  name: 'A colleague’s telegrams',
  authorLine: 'Ana Ruiz',
  composition: { defaultBodyDepth: 'full', footnoteStyle: 'all', tocStyle: 'citation', applyHighlights: false, includeNotes: true, includeWordCloud: false },
  entries: [
    { kind: 'heading', text: 'Telegrams', level: 1 },
    {
      kind: 'document',
      volumeId: 'frus1961-63v06',
      documentId: 'd1',
      headnote: { text: 'Khrushchev answers the President-elect at once.', authorship: 'aiGenerated' },
    },
    { kind: 'document', volumeId: 'frus1961-63v06', documentId: 'd2' },
  ],
};

test('sets a section’s defaults and its headnote default, clears the rows that set their own, gives a document a date line and writes a headnote of the reader’s own, by pointer', async ({
  page,
}) => {
  test.setTimeout(90_000);
  await page.goto('collections');
  const imported = (await send(page, 'POST', 'api/v1/me/collections/import', colleaguesFile)) as Detail;
  const [, d1, d2] = imported.entries;
  await page.goto(`collections/${imported.id}`);
  const contents = page.getByRole('list', { name: 'Contents' });
  await expect(contents.getByRole('group', { name: `Document ${d1Header}` })).toBeVisible();

  // The section's sheet (L44): each choice named by the kit's setting, its first item what the section follows, the
  // collection's, and its headnote default (L43), which its documents then follow.
  await contents.getByRole('button', { name: 'Section defaults', exact: true }).click();
  let inspector = page.getByRole('dialog', { name: imported.name });
  const defaults = inspector.getByRole('region', { name: 'Section Defaults' });
  await expect(defaults.getByRole('combobox')).toHaveCount(7);
  const sectionHeadnotes = defaults.getByRole('combobox', { name: 'Headnotes' });
  await expect(sectionHeadnotes.getByRole('option').first()).toHaveText('Follow the collection: Off');
  await sectionHeadnotes.selectOption({ label: 'On' });
  await defaults.getByRole('combobox', { name: 'Footnotes' }).selectOption({ label: 'Off' });
  await expect
    .poll(async () => (await collection(page, imported.id)).entries.find((entry) => entry.kind === 'heading'))
    .toMatchObject({ headnoteDefault: true, includeFootnotesOverride: false });
  await axeCheck(page);
  await inspector.getByRole('button', { name: 'Done' }).click();
  await expect(inspector).toHaveCount(0);
  for (const header of [d1Header, d2Header]) {
    await expect(contents.getByRole('group', { name: `Document ${header}` }).getByRole('listitem')).toHaveText(['Headnote']);
  }

  // d2 sets its own footnotes, over what it follows, the section's.
  await contents.getByRole('button', { name: `Configure: ${d2Header}` }).click();
  inspector = page.getByRole('dialog', { name: imported.name });
  const footnotes = inspector.getByRole('region', { name: 'Export Overrides' }).getByRole('combobox', { name: 'Footnotes' });
  await expect(footnotes.getByRole('option').first()).toHaveText('Follow the section: Off');
  await footnotes.selectOption({ label: 'On' });
  await expect.poll(async () => (await collection(page, imported.id)).entries.find((entry) => entry.id === d2.id)?.includeFootnotesOverride).toBe(true);
  await inspector.getByRole('button', { name: 'Done' }).click();
  await expect(inspector).toHaveCount(0);

  // Step 1 counts the two rows that set their own footnotes and lists them; Clear returns the one chosen to following.
  await page.getByRole('button', { name: 'Collection settings' }).click();
  const settings = page.getByRole('dialog', { name: 'Collection settings' });
  await settings.getByRole('button', { name: 'Step 1, Documents' }).click();
  const count = settings.getByRole('button', { name: '2 set their own' });
  await expect(count).toHaveAccessibleDescription('Lists the sections and documents that set Footnotes for themselves.');
  await count.click();
  await expect(count).toHaveAttribute('aria-expanded', 'true');
  // The list in place under the count, the Mac's popover's.
  const ownList = settings.locator('.own-list');
  const own = ownList.getByRole('list', { name: 'Footnotes' });
  await expect(own.getByRole('button')).toHaveText(['Telegrams Off', `${d2Header} On`]);
  const clear = ownList.getByRole('button', { name: 'Clear', exact: true });
  await expect(clear).toHaveAttribute('aria-disabled', 'true');
  await own.getByRole('button', { name: 'Telegrams Off' }).click();
  await expect(own.getByRole('button', { name: 'Telegrams Off' })).toHaveAttribute('aria-pressed', 'true');
  await axeCheck(page);
  await clear.click();
  await expect(own.getByRole('button')).toHaveText([`${d2Header} On`]);
  const after = await collection(page, imported.id);
  expect(after.entries.map((entry) => entry.includeFootnotesOverride ?? null)).toEqual([null, null, true]);
  await settings.getByRole('button', { name: 'Done' }).click();
  await expect(settings).toHaveCount(0);

  // d1: a title in place of the plain citation, and the date line it then offers, which prints under it (L43).
  await contents.getByRole('button', { name: `Configure: ${d1Header}` }).click();
  inspector = page.getByRole('dialog', { name: imported.name });
  const title = inspector.getByRole('textbox', { name: 'Title override' });
  await expect(title).toHaveAttribute('placeholder', /^Foreign Relations of the United States, 1961–1963, Volume VI, Kennedy-Khrushchev Exchanges/);
  expect(await title.getAttribute('placeholder')).not.toContain('_');
  await expect(inspector.getByRole('textbox', { name: 'Date line' })).toHaveCount(0);
  await title.fill('Khrushchev’s congratulations');
  await title.blur();
  const dateLine = inspector.getByRole('textbox', { name: 'Date line' });
  await expect(dateLine).toHaveAttribute('placeholder', 'Date line, such as Moscow, 22 February 1946');
  await expect(textIn(inspector, 'Prints under your title, above the words As published: and the volume’s own heading and dateline.')).toBeVisible();
  await dateLine.fill('Moscow, 9 November 1960');
  await dateLine.blur();
  await expect
    .poll(async () => (await collection(page, imported.id)).entries.find((entry) => entry.id === d1.id))
    .toMatchObject({ titleOverride: 'Khrushchev’s congratulations', dateLine: 'Moscow, 9 November 1960' });

  // Its headnote, Apple Intelligence's from the file, shown as the section's default asks, its chip read as the line
  // the export prints (L69); Write Your Own, offered over it, opens blank, and saves the reader's own, named by the
  // collection's author line, after which only Edit is offered (L83).
  const headnote = inspector.getByRole('region', { name: 'Headnote', exact: true });
  await expect(headnote.getByRole('combobox', { name: 'Headnotes' }).getByRole('option').first()).toHaveText('Follow the section: On');
  await expect(textIn(headnote, 'Khrushchev answers the President-elect at once.')).toBeVisible();
  await expect(textIn(headnote, 'AI draft', { exact: true })).toHaveAttribute('aria-hidden', 'true');
  await expect(textIn(headnote, 'Headnote by Apple Intelligence (on-device)', { exact: true })).toHaveClass('visually-hidden');
  await axeCheck(page);
  await headnote.getByRole('button', { name: 'Write Your Own' }).click();
  const text = headnote.getByRole('textbox', { name: 'Headnote text' });
  await expect(text).toBeFocused();
  await expect(text).toHaveValue('');
  await expect(textIn(headnote, /^Saved as an edit of Apple Intelligence’s draft/)).toHaveCount(0);
  await text.fill('Khrushchev’s answer, in his own words, before any reply.');
  await axeCheck(page);
  await headnote.getByRole('button', { name: 'Save', exact: true }).click();
  await expect(textIn(headnote, 'Khrushchev’s answer, in his own words, before any reply.')).toBeVisible();
  await expect(textIn(headnote, 'Ana Ruiz', { exact: true })).toHaveAttribute('aria-hidden', 'true');
  await expect(textIn(headnote, 'Headnote by Ana Ruiz', { exact: true })).toHaveClass('visually-hidden');
  await expect(headnote.getByRole('button', { name: 'Write Your Own' })).toHaveCount(0);
  await expect(headnote.getByRole('button', { name: 'Edit', exact: true })).toBeFocused();
  await axeCheck(page);
  await inspector.getByRole('button', { name: 'Done' }).click();
  await expect(inspector).toHaveCount(0);
  // The row is named by its title now, and the keyboard is back on its Configure.
  await expect(contents.getByRole('button', { name: 'Configure: Khrushchev’s congratulations' })).toBeFocused();

  // The preview prints the date line on a line of its own under the title, and after the title on its contents line
  // (L43), and the reader's headnote.
  const preview = page.frameLocator('iframe.preview-frame');
  await expect(preview.getByText('Moscow, 9 November 1960', { exact: true })).toBeVisible();
  await expect(preview.getByRole('link', { name: /Khrushchev’s congratulations — Moscow, 9 November 1960/ })).toBeVisible();
  await expect(preview.getByText('Khrushchev’s answer, in his own words, before any reply.', { exact: true })).toBeVisible();
});

test('chooses a document’s passages at Selected passages, which its row, the preview, the HTML export and its file give as the app does, by pointer', async ({
  page,
}) => {
  test.setTimeout(90_000);
  // Two highlights of d1's, made through the API at the offsets the page's own engine gives, as a selection's are.
  const eyes = 'the eyes of many people are fixed on the United States and the Soviet Union';
  const d1Highlights = 'api/v1/me/volumes/frus1961-63v06/documents/d1/highlights';
  await page.goto(documentPath);
  const reader = page.frameLocator('iframe.reader-frame');
  await expect(reader.getByText(/Allow me to congratulate you/)).toBeVisible();
  const { renderingVersion } = await getJSON<{ renderingVersion: string }>(page, d1Highlights);
  const highlight = async (passage: string, colorTag: string) => {
    const start = await reader
      .locator('.frus-document')
      .evaluate((_, wanted) => (window as unknown as { FRUSOffsets: { flatText: string } }).FRUSOffsets.flatText.indexOf(wanted), passage);
    expect(start, passage).toBeGreaterThan(0);
    const made = (await send(page, 'POST', d1Highlights, { startOffset: start, endOffset: start + passage.length, colorTag, renderingVersion })) as {
      id: string;
      selectedText: string;
    };
    highlightsMade.push(made.id);
    expect(made.selectedText).toBe(passage);
    return made.id;
  };
  const chosen = await highlight(d1Text, 'green');
  await highlight(eyes, 'blue');
  const id = await made(page, 'Moscow, in passages');
  await page.goto(`collections/${id}`);
  const contents = page.getByRole('list', { name: 'Contents' });
  const row = contents.getByRole('group', { name: `Document ${d1Header}` });
  await expect(row).toBeVisible();

  // d1 at Selected passages, its own (L46): the depth's caption, both highlights chosen while none is, and what it prints.
  await contents.getByRole('button', { name: `Configure: ${d1Header}` }).click();
  const inspector = page.getByRole('dialog', { name: 'Moscow, in passages' });
  await inspector.getByRole('combobox', { name: 'Body depth' }).selectOption({ label: 'Selected passages' });
  await expect(textIn(inspector, /^At Selected passages, the selected passages are this document’s text/)).toBeVisible();
  await expect(textIn(inspector, '2 passages print, under the document’s heading and dateline.', { exact: true })).toBeVisible();
  const other = inspector.getByRole('checkbox', { name: /^Include the passage “the eyes of many people/ });
  await expect(other).toBeChecked();
  // Unselected, the second is left out with the rest of the text, and the first prints alone.
  await other.click();
  await expect(other).not.toBeChecked();
  await expect(textIn(inspector, '1 passage prints, under the document’s heading and dateline.', { exact: true })).toBeVisible();
  await expect.poll(async () => (await collection(page, id)).entries.find((entry) => entry.documentId === 'd1')?.selectedHighlightIds).toEqual([chosen]);
  await axeCheck(page);
  await inspector.getByRole('button', { name: 'Done' }).click();
  await expect(inspector).toHaveCount(0);

  // Its row's chips: the depth it sets, and what it prints, read aloud as the sentence.
  await expect(textIn(row, 'Passages', { exact: true })).toBeVisible();
  await expect(textIn(row, '1 passage', { exact: true })).toHaveAttribute('aria-hidden', 'true');
  await expect(textIn(row, '1 passage prints, under the document’s heading and dateline.', { exact: true })).toHaveClass('visually-hidden');

  // The preview prints the passage chosen, with the sign where the rest of the document's text is left out, and not the other.
  const preview = page.frameLocator('iframe.preview-frame');
  await expect(preview.getByText(d1Text)).toBeVisible();
  await expect(preview.getByText('Left out of this collection.').first()).toBeVisible();
  await expect(preview.getByText(eyes)).toHaveCount(0);
  await axeCheck(page);

  // The HTML export prints them so, and the collection's file carries the passage chosen as its text, with its colour.
  await page.getByRole('button', { name: 'Export…' }).click();
  const sheet = page.getByRole('dialog', { name: 'Export collection' });
  await textIn(sheet, 'HTML', { exact: true }).click();
  await expect(sheet.getByRole('radio', { name: 'HTML, Web page' })).toBeChecked();
  await axeCheck(page);
  let saving = page.waitForEvent('download');
  await sheet.getByRole('button', { name: 'Export HTML' }).click();
  const html = await readFile(await (await saving).path(), 'utf8');
  expect(html).toContain(d1Text);
  expect(html).toContain('Left out of this collection.');
  expect(html).not.toContain(eyes);
  await textIn(sheet, '.fruscollection', { exact: true }).click();
  await expect(sheet.getByRole('radio', { name: '.fruscollection, Editable copy for a colleague' })).toBeChecked();
  saving = page.waitForEvent('download');
  await sheet.getByRole('button', { name: 'Export .fruscollection' }).click();
  const file = JSON.parse(await readFile(await (await saving).path(), 'utf8')) as { entries: { passages?: { text: string; colorTag?: string }[] }[] };
  expect(file.entries.map((entry) => entry.passages?.map((passage) => [passage.text, passage.colorTag]))).toEqual([[[d1Text, 'green']], undefined]);
});

test('duplicates a collection, renames the copy and deletes it from the list, by pointer', async ({ page }) => {
  await page.goto('collections');
  const id = await made(page, 'Moscow telegrams');
  await page.reload();
  const list = page.getByRole('list', { name: 'Collections', exact: true });
  const row = (name: string) => list.getByRole('listitem').filter({ has: page.getByRole('link', { name, exact: true }) });
  await expect(row('Moscow telegrams')).toContainText('2 documents');
  await axeCheck(page);

  // Duplicate: a copy, the most recently changed, so first, with the same entries under new ids.
  await list.getByRole('button', { name: 'Duplicate Moscow telegrams', exact: true }).click();
  await expect(list.getByRole('link').first()).toHaveText('Moscow telegrams copy');
  await expect(row('Moscow telegrams copy')).toContainText('2 documents');
  const copyId = (await listed(page)).find((item) => item.name === 'Moscow telegrams copy')!.id;
  const [original, copied] = [await collection(page, id), await collection(page, copyId)];
  expect(copied.entries.map((entry) => [entry.kind, entry.documentId])).toEqual(original.entries.map((entry) => [entry.kind, entry.documentId]));
  expect(copied.entries.filter((entry) => original.entries.some((held) => held.id === entry.id))).toEqual([]);

  // Rename: the app's alert, its Save writing the name the row then prints.
  await list.getByRole('button', { name: 'Rename Moscow telegrams copy', exact: true }).click();
  const alert = page.getByRole('dialog', { name: 'Rename Collection' });
  await alert.getByRole('textbox', { name: 'Collection Name' }).fill('Moscow telegrams, second reading');
  await alert.getByRole('button', { name: 'Save', exact: true }).click();
  await expect(alert).toHaveCount(0);
  await expect(list.getByRole('link').first()).toHaveText('Moscow telegrams, second reading');
  expect((await collection(page, copyId)).name).toBe('Moscow telegrams, second reading');

  // Delete…: the app's question names the collection, and focus goes on to the next row's Delete….
  await list.getByRole('button', { name: 'Delete… Moscow telegrams, second reading', exact: true }).click();
  const confirm = page.getByRole('alertdialog', { name: 'Delete “Moscow telegrams, second reading”?' });
  await expect(confirm.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await expect(confirm).toContainText('Its section headings, note blocks and headnotes go with it.');
  await axeCheck(page);
  await confirm.getByRole('button', { name: 'Delete', exact: true }).click();
  await expect(confirm).toHaveCount(0);
  await expect(row('Moscow telegrams, second reading')).toHaveCount(0);
  await expect(list.getByRole('button', { name: 'Delete… Moscow telegrams', exact: true })).toBeFocused();
  expect((await listed(page)).map((item) => item.id)).not.toContain(copyId);
});
