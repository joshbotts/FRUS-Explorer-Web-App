// Check 11 (docs/SPEC.md, Parity and acceptance checks), PLAN's S36c: one reader's work from Search to a saved file by
// keyboard alone, on Chromium, at the root and under the path as the suite runs, with no axe violation at any stop. From
// the app's first page to Search, a word searched, a result opened; three words selected in its text with caret browsing
// and highlighted from the selection bar; a note written for that highlight; the document put in a collection made on the
// way; and the collection exported to a file, which holds the document, the highlight's note and its name. Nothing in it
// presses a pointer, and a pointer press fails it. Each control it uses is reached by Tab, drawn with the keyboard's focus
// and not covered as it takes it. It leaves the store as it found it.
import { readFile } from 'node:fs/promises';
import type { Locator, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { d1Text, treatiesResults } from './expected';
import { expect, test, textIn } from './fixtures';
import { documentPath, drawn, listed as highlights, removeAll } from './highlights';
import { backTabTo, caretBrowsing, focusProblems, inFirefox, tabTo } from './keyboard';
import { getJSON, notes, removeNotesAndSummaries, send, settle } from './notes';
import { firstFormat, offersPdf } from './pdf';

// Caret browsing, in a worker of its own.
test.use({ launchOptions: caretBrowsing });

const collectionName = 'Letters of the first winter';
const noteText = 'The first letter after the election.';

const collections = async (page: Page) => (await getJSON<{ items: { id: string }[] }>(page, 'api/v1/me/collections')).items.map((item) => item.id);
const exported = async (page: Page) => (await getJSON<{ exports: { id: string }[] }>(page, 'api/v1/me/history')).exports.map((row) => row.id);

let before: { collections: string[]; exports: string[] } | null = null;
test.afterEach(async ({ page }) => {
  if (!before) return;
  const { collections: kept, exports } = before;
  before = null;
  // From the Collections list, not the editor, whose preview would ask for the collection deleted under it.
  await page.goto('collections');
  for (const id of await collections(page)) if (!kept.includes(id)) await send(page, 'DELETE', `api/v1/me/collections/${id}`);
  for (const id of await exported(page)) if (!exports.includes(id)) await send(page, 'DELETE', `api/v1/me/history/exports/${id}`);
  await removeNotesAndSummaries(page);
  await removeAll(page);
});

test('searches, opens a result, highlights, writes a note, puts the document in a collection and exports it, by keyboard alone', async ({ page }) => {
  test.setTimeout(120_000);
  // A pointer press anywhere, the reader's frame included, is an error, which fails the test. In Firefox the walk itself
  // makes one, to come round from a page's last control (`comeRound`).
  if (!inFirefox) await page.addInitScript(() => addEventListener('pointerdown', () => console.error('a pointer was pressed'), true));

  /** Presses `key` on `control`, which Tab, or Shift+Tab with `back`, reaches, unless the keyboard is on it: drawn with its focus, and not covered. */
  async function press(control: Locator, { key = 'Enter', back = false, limit = 60 } = {}) {
    const on = await control.evaluate((element) => element === element.ownerDocument.activeElement && element.ownerDocument.hasFocus());
    if (!on) await (back ? backTabTo : tabTo)(page, control, limit);
    expect(await focusProblems(page), `the focus on ${control.toString()}`).toEqual([]);
    await page.keyboard.press(key);
  }

  // ─── Search ───────────────────────────────────────────────────────────────────────────────────
  await page.goto('./');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  before = { collections: await collections(page), exports: await exported(page) };
  await press(page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Search', exact: true }));
  await expect(page.getByRole('heading', { level: 1, name: 'Search' })).toBeVisible();
  await axeCheck(page);
  const box = page.getByRole('searchbox', { name: 'Search the documents' });
  await tabTo(page, box);
  await page.keyboard.type('treaties');
  await page.keyboard.press('Enter');
  const results = page.getByRole('list', { name: 'Results' });
  await expect(results.getByRole('listitem')).toHaveCount(2);
  await expect(page.getByRole('status').filter({ hasText: 'documents match' })).toContainText('2 documents match');
  await axeCheck(page);

  // ─── Open ─────────────────────────────────────────────────────────────────────────────────────
  await press(results.getByRole('link', { name: treatiesResults[0] }));
  await expect(page).toHaveURL(new RegExp(`/${documentPath}$`));
  await expect(page.getByRole('heading', { level: 1, name: treatiesResults[0] })).toBeFocused();
  const frame = page.frameLocator('iframe.reader-frame');
  await expect(frame.getByText(d1Text)).toBeVisible();
  await axeCheck(page);

  // ─── Highlight ────────────────────────────────────────────────────────────────────────────────
  const selection = () => frame.locator('body').evaluate(() => getSelection()?.toString() ?? '');
  await tabTo(page, frame.locator('p.body').getByRole('link', { name: 'Kennedy' }));
  expect(await focusProblems(page), 'the focus on a link in the text').toEqual([]);
  await page.keyboard.press('ArrowRight');
  for (let word = 0; word < 3; word++) await page.keyboard.press('Control+Shift+ArrowRight');
  await expect.poll(selection).not.toBe('');
  const selected = await selection();
  await page.keyboard.press('Alt+F10');
  const yellow = page.getByRole('toolbar', { name: 'Selection' }).getByRole('button', { name: 'Highlight Yellow' });
  await expect(yellow).toBeFocused();
  await axeCheck(page);
  await press(yellow);
  await expect.poll(() => drawn(page)).toEqual({ 'frus-yellow': 1 });
  const [highlight] = await highlights(page);
  expect(highlight.selectedText).toBe(selected);

  // ─── Note ─────────────────────────────────────────────────────────────────────────────────────
  await press(page.getByRole('button', { name: 'Research', exact: true }), { back: true });
  const rail = page.getByRole('complementary', { name: 'Research' });
  await expect(rail.getByRole('heading', { name: 'Research' })).toBeFocused();
  await axeCheck(page);
  await press(rail.getByRole('button', { name: 'Add Note to Highlight' }));
  const editor = page.getByRole('dialog', { name: 'New Research Note' });
  await expect(editor.getByRole('textbox', { name: 'Research note body' })).toBeFocused();
  await settle(page);
  await page.keyboard.type(noteText);
  await axeCheck(page);
  await press(editor.getByRole('button', { name: 'Save' }));
  await expect(editor).toHaveCount(0);
  await expect(rail.getByRole('button', { name: 'Add Note', exact: true })).toBeFocused();
  await expect(rail.locator('#research-notes').getByRole('button', { name: new RegExp(`^${noteText}`) })).toBeVisible();
  const [note] = await notes(page);
  expect(note.bodyText).toBe(noteText);
  expect(note.linkedHighlightIds).toEqual([highlight.id]);

  // ─── Collect ──────────────────────────────────────────────────────────────────────────────────
  const section = rail.getByRole('button', { name: /^Collections/ });
  await press(section);
  await expect(section).toHaveAttribute('aria-expanded', 'true');
  const add = rail.getByRole('button', { name: 'Add to Collection', exact: true });
  await press(add);
  const picker = page.getByRole('dialog', { name: 'Add to Collection' });
  await expect(picker.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await axeCheck(page);
  await press(picker.getByRole('button', { name: 'New Collection' }));
  const naming = page.getByRole('dialog', { name: 'New Collection' });
  await expect(naming.getByRole('textbox')).toBeFocused();
  await page.keyboard.type(collectionName);
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(naming).toHaveCount(0);
  await expect(picker.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await press(picker.getByRole('list', { name: 'Collections' }).getByRole('button', { name: new RegExp(`^${collectionName}`) }));
  await expect(picker).toHaveCount(0);
  await expect(add).toBeFocused();
  await press(rail.locator('#research-collections').getByRole('link', { name: collectionName }), { back: true });
  await expect(page.getByRole('heading', { level: 1, name: collectionName })).toBeFocused();
  await expect(page.frameLocator('iframe.preview-frame').locator('header h1')).toHaveText(collectionName);
  await axeCheck(page);

  // ─── Export ───────────────────────────────────────────────────────────────────────────────────
  const open = page.getByRole('button', { name: 'Export…', exact: true });
  await press(open);
  const sheet = page.getByRole('dialog', { name: 'Export collection' });
  const pdf = await offersPdf(page);
  await expect(sheet.getByRole('radio', { name: firstFormat(pdf) })).toBeChecked();
  await axeCheck(page);
  await tabTo(page, sheet.getByRole('radio', { name: firstFormat(pdf) }));
  expect(await focusProblems(page), 'the focus on a format').toEqual([]);
  // HTML is the card after PDF, or the first.
  if (pdf) await page.keyboard.press('ArrowRight');
  await expect(sheet.getByRole('radio', { name: 'HTML, Web page' })).toBeChecked();
  const saving = page.waitForEvent('download');
  await press(sheet.getByRole('button', { name: 'Export HTML' }));
  const file = await saving;
  expect(file.suggestedFilename()).toBe(`${collectionName}.html`);
  await expect(textIn(sheet, `Export Complete: ${collectionName}.html`)).toBeVisible();
  await axeCheck(page);
  const text = await readFile(await file.path(), 'utf8');
  expect(text).toContain(`<title>${collectionName}</title>`);
  expect(text).toContain(d1Text);
  expect(text).toContain(noteText);
  await page.keyboard.press('Escape');
  await expect(sheet).toHaveCount(0);
  await expect(open).toBeFocused();
});
