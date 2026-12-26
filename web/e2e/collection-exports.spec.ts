// S18e's done-when (docs/PLAN.md), S11c's: Playwright uses a collection's live preview and its exports
// on Chromium with no axe violations. By pointer: the preview beside Contents, the HTML export's page in
// its frame, the first 20 documents until Render All, a change shown a second later, and a volume the
// server's folder lacks as its citation card. By keyboard: Export…, the sheet's quotation check, which
// warns without blocking, Word chosen by the arrow keys and saved; then HTML, BibTeX and RIS by pointer,
// each the file its exporter names; and each export in History's Collections Exported. Narrow, the
// iPhone's Outline | Preview. S25a's done-when: while the server's PDF service answers, the sheet opens on
// PDF, the app's choice, and exports it by keyboard, named as the app names it, with no axe violations;
// the sheet's specs hold without it too, HTML first. S33a's done-when: Chicago, chosen as the collection's
// citation style in its settings sheet, with no axe violations there, is the style its PDF's notes print in.
// S33e's: A4, chosen on the sheet under the PDF's card, or Word's while the server offers no PDF, with no axe
// violations, lays the file out on A4, and is kept after a reload. S38a's: the sheet says what each format would
// print, counted from the collection's documents (FRUS-Explorer#2273), and the preview's sections with no name are
// dark enough to read (#2274). Each test deletes the collections and the notes it made and the exports it recorded.
import { spawnSync } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, test, textIn } from './fixtures';
import { tabTo } from './keyboard';
import { getJSON, notes, send } from './notes';
import { firstFormat, offersPdf } from './pdf';

interface Detail {
  id: string;
  name: string;
}

interface HistoryPage {
  exports: { id: string; title: string; format: string; formatName: string; documentCount: number }[];
}

const volume = 'frus1961-63v06';
const listed = async (page: Page) => (await getJSON<{ items: { id: string }[] }>(page, 'api/v1/me/collections')).items;
const recorded = async (page: Page) => (await getJSON<HistoryPage>(page, 'api/v1/me/history')).exports;

// The collections, the exports and the notes there before each test, which it leaves.
let collectionsBefore = new Set<string>();
let exportsBefore = new Set<string>();
let notesBefore = new Set<string>();
test.beforeEach(async ({ page }) => {
  await page.goto('collections');
  collectionsBefore = new Set((await listed(page)).map((item) => item.id));
  exportsBefore = new Set((await recorded(page)).map((row) => row.id));
  notesBefore = new Set((await notes(page)).map((note) => note.id));
});
test.afterEach(async ({ page }) => {
  // From the Collections list, not an editor: an editor's preview, built again a second after a change,
  // would ask for a collection deleted under it, and the fixture counts the server's 404 as an error.
  await page.goto('collections');
  for (const item of await listed(page)) if (!collectionsBefore.has(item.id)) await send(page, 'DELETE', `api/v1/me/collections/${item.id}`);
  for (const row of await recorded(page)) if (!exportsBefore.has(row.id)) await send(page, 'DELETE', `api/v1/me/history/exports/${row.id}`);
  for (const note of await notes(page)) if (!notesBefore.has(note.id)) await send(page, 'DELETE', `api/v1/me/notes/${note.id}`);
});

/** A collection made through the API, holding `documents`, from a page of the app. */
async function made(page: Page, name: string, documents: { volumeId: string; documentId: string }[]): Promise<string> {
  const detail = (await send(page, 'POST', 'api/v1/me/collections', { name })) as Detail;
  await send(page, 'POST', `api/v1/me/collections/${detail.id}/documents`, { documents });
  return detail.id;
}

const letters = (count: number) => Array.from({ length: count }, (_, at) => ({ volumeId: volume, documentId: `d${at + 1}` }));

/** Whether the PDF at `file` holds `text`, white space aside, as `scripts/pdf-text` reads it. */
function holds(file: string, text: string): boolean {
  const reader = fileURLToPath(new URL('../../scripts/pdf-text', import.meta.url));
  const read = spawnSync('python3', [reader, file, '--contains', text], { encoding: 'utf8' });
  if (read.status !== 0 && read.status !== 1) throw new Error(`scripts/pdf-text failed: ${read.stderr}`);
  return read.status === 0;
}

/** The PDF at `file` as `scripts/pdf-text --summary` reads it: here, each page's size in points. */
function pageSizes(file: string): { width: number; height: number }[] {
  const reader = fileURLToPath(new URL('../../scripts/pdf-text', import.meta.url));
  const read = spawnSync('python3', [reader, file, '--summary'], { encoding: 'utf8' });
  if (read.status !== 0) throw new Error(`scripts/pdf-text failed: ${read.stderr}`);
  return (JSON.parse(read.stdout) as { pages: { width: number; height: number }[] }).pages;
}

/** The collection's PDF, exported from the editor's sheet, PDF chosen as it opens. */
async function exportedPDF(page: Page): Promise<string> {
  const open = page.getByRole('button', { name: 'Export…' });
  await open.click();
  const sheet = page.getByRole('dialog', { name: 'Export collection' });
  await expect(sheet.getByRole('radio', { name: 'PDF, Formatted reader' })).toBeChecked();
  const saving = page.waitForEvent('download');
  await sheet.getByRole('button', { name: 'Export PDF' }).click();
  const file = await (await saving).path();
  await page.keyboard.press('Escape');
  await expect(sheet).toBeHidden();
  return file;
}

test('previews a collection beside its contents, the first 20 documents until Render All', async ({ page }) => {
  const id = await made(page, 'Twenty-two letters', letters(22));
  await page.goto('collections');
  await page.getByRole('link', { name: 'Twenty-two letters' }).click();
  await expect(page).toHaveURL(new RegExp(`/collections/${id}$`, 'i'));
  const frame = page.frameLocator('iframe.preview-frame');
  await expect(frame.locator('header h1')).toHaveText('Twenty-two letters');
  await expect(frame.locator('section[id^="doc-"]')).toHaveCount(20);
  await expect(frame.locator('#doc-frus1961-63v06-d1')).toContainText('Allow me to congratulate you');
  await expect(textIn(page, 'Showing the first 20 of 22 documents')).toBeVisible();
  await expect(textIn(page, 'Preview of the HTML export — PDF and Word pagination will differ')).toBeVisible();
  await axeCheck(page);

  await page.getByRole('button', { name: 'Render All' }).click();
  await expect(frame.locator('section[id^="doc-"]')).toHaveCount(22);
  await expect(textIn(page, 'Showing the first 20 of 22 documents')).toBeHidden();
  // Its bar gone, focus is on the preview, which says what it shows.
  await expect(page.getByRole('region', { name: 'Preview' })).toBeFocused();
  await expect(textIn(page, 'Showing all 22 documents')).toBeAttached();

  // A change shows in the page once it settles: a new name.
  await page.getByRole('button', { name: 'Collection settings' }).click();
  const settings = page.getByRole('dialog', { name: 'Collection settings' });
  await settings.getByRole('textbox', { name: 'Collection name' }).fill('Twenty-two letters, renamed');
  await settings.getByRole('button', { name: 'Done' }).click();
  await expect(frame.locator('header h1')).toHaveText('Twenty-two letters, renamed');
  await expect(frame.locator('section[id^="doc-"]')).toHaveCount(22, { timeout: 1_000 });
  // Each page took the frame's own place in the history: Back leaves the editor.
  await page.goBack();
  await expect(page).toHaveURL(/\/collections$/);

  // A volume the server's folder lacks: its document as the citation card, and the bar names it.
  const away = await made(page, 'A volume away', [{ volumeId: 'frus1961-63v05', documentId: 'd1' }]);
  await page.goto(`collections/${away}`);
  await expect(textIn(page, '1 volume not on this server')).toBeVisible();
  await expect(page.frameLocator('iframe.preview-frame').locator('.citation-card-note')).toHaveText('Volume not on this server — citation only');
  await axeCheck(page);
});

test('previews a section with no name, at the first level and at the third, in words dark enough to read', async ({ page }) => {
  // Two sections with no name, one named between them, and a letter in the last: an export leaves the two out, and the
  // preview shows each as Untitled section, in its row in the contents and as its heading.
  const { id } = (await send(page, 'POST', 'api/v1/me/collections', { name: 'Sections to name' })) as Detail;
  const path = `api/v1/me/collections/${id}`;
  for (const [indents, text] of ['', 'Berlin', ''].entries()) {
    const { entryIds } = (await send(page, 'POST', `${path}/blocks`, { kind: 'heading' })) as { entryIds: string[] };
    if (text !== '') await send(page, 'PATCH', `${path}/entries/${entryIds[0]}`, { text });
    for (let step = 0; step < indents; step += 1) await send(page, 'POST', `${path}/entries/${entryIds[0]}/indent`);
  }
  await send(page, 'POST', `${path}/documents`, { documents: letters(1) });
  await page.goto(`collections/${id}`);
  const frame = page.frameLocator('iframe.preview-frame');
  await expect(frame.locator('h2.section-heading')).toHaveText('Untitled section');
  await expect(frame.locator('h3.section-heading')).toHaveText('Berlin');
  await expect(frame.locator('h4.section-heading')).toHaveText('Untitled section');
  await expect(frame.locator('nav .toc-section')).toHaveText(['Untitled section', 'Berlin', 'Untitled section']);
  // axe reads the frame too: at the third level and in the contents the words are small enough to need 4.5:1, which they
  // had not until FRUS-Explorer#2274.
  await axeCheck(page);
});

test('exports each format by keyboard and pointer, after the quotation check, and keeps each in the history', async ({ page }) => {
  const pdf = await offersPdf(page);
  const id = await made(page, 'Café letters', letters(2));
  // A note on d1, which every format but the collection's own file says it would print.
  await send(page, 'POST', `api/v1/me/volumes/${volume}/documents/d1/notes`, {
    bodyText: 'Read beside the second letter.',
    runs: null,
    userTagIds: [],
    projectIds: [],
    selectedSummaryIds: [],
  });
  // An excerpt frozen from d1's page, whose text the synthetic index stores in other words: not found.
  const page1 = await page.request.get(`api/v1/volumes/${volume}/documents/d1/html`);
  const version = page1.headers()['x-frus-rendering-version'];
  await send(page, 'POST', `api/v1/me/collections/${id}/excerpts`, {
    volumeId: volume,
    documentId: 'd1',
    startOffset: 0,
    endOffset: 60,
    renderingVersion: version,
  });
  await page.goto(`collections/${id}`);
  const open = page.getByRole('button', { name: 'Export…' });
  await tabTo(page, open);
  await page.keyboard.press('Enter');
  const sheet = page.getByRole('dialog', { name: 'Export collection' });
  // What the format chosen prints, counted from the collection's documents (FRUS-Explorer#2273): here PDF, or HTML.
  const prints = sheet.locator('.export-sentence');
  await expect(prints).toHaveText('The full text of 2 documents, with your notes.');
  await expect(textIn(sheet, 'One quotation was not found in the document it cites.')).toBeVisible();
  await expect(sheet.getByRole('radio', { name: firstFormat(pdf) })).toBeChecked();
  await axeCheck(page);

  // Word is the card after HTML, which follows PDF.
  await tabTo(page, sheet.getByRole('radio', { name: firstFormat(pdf) }));
  for (let step = 0; step < (pdf ? 2 : 1); step += 1) await page.keyboard.press('ArrowRight');
  await expect(sheet.getByRole('radio', { name: 'Word, Editable .docx' })).toBeChecked();
  await expect(prints).toHaveText('The full text of 2 documents, with your notes.');
  await tabTo(page, sheet.getByRole('button', { name: 'Export Word' }));
  const word = page.waitForEvent('download');
  await page.keyboard.press('Enter');
  const docx = await word;
  expect(docx.suggestedFilename()).toBe('Café letters.docx');
  expect([...(await readFile(await docx.path())).subarray(0, 4)]).toEqual([0x50, 0x4b, 0x03, 0x04]);
  await expect(textIn(sheet, 'Export Complete: Café letters.docx')).toBeVisible();
  await expect(sheet.getByRole('button', { name: 'Export Word' })).toBeFocused();

  for (const [radio, button, name, holds, says] of [
    ['HTML, Web page', 'Export HTML', 'Café letters.html', '<title>Café letters</title>', 'The full text of 2 documents, with your notes.'],
    ['BibTeX, Reference manager', 'Export BibTeX', 'Café letters.bib', '@incollection{frus1961-63v06_d1,', 'A citation for each of 2 documents, with your notes.'],
    ['RIS, Zotero / EndNote', 'Export RIS', 'Café letters-zotero.ris', 'TY  - CHAP', 'A citation for each of 2 documents, with your notes.'],
  ] as const) {
    await textIn(sheet, radio.split(',')[0]!, { exact: true }).click();
    await expect(sheet.getByRole('radio', { name: radio })).toBeChecked();
    await expect(prints).toHaveText(says);
    const saving = page.waitForEvent('download');
    await sheet.getByRole('button', { name: button }).click();
    const file = await saving;
    expect(file.suggestedFilename()).toBe(name);
    expect(await readFile(await file.path(), 'utf8')).toContain(holds);
  }
  // The collection's own file is a copy of the collection, whatever its documents print.
  await textIn(sheet, '.fruscollection', { exact: true }).click();
  await expect(sheet.getByRole('radio', { name: '.fruscollection, Editable copy for a colleague' })).toBeChecked();
  await expect(prints).toHaveText('An editable copy of this collection and its 2 documents.');
  await page.keyboard.press('Escape');
  await expect(sheet).toBeHidden();
  await expect(open).toBeFocused();

  await page.goto('research/history');
  const exported = page.getByRole('region', { name: 'Collections Exported' });
  for (const format of ['Zotero RIS (desktop)', 'BibTeX', 'HTML', 'DOCX']) {
    await expect(textIn(exported, `${format} · 2 documents`, { exact: false }).first()).toBeVisible();
  }
  expect((await recorded(page)).filter((row) => !exportsBefore.has(row.id)).map((row) => row.format)).toEqual([
    'zoteroJSON',
    'bibtex',
    'html',
    'docx',
  ]);
});

test('exports a PDF by keyboard through the server’s PDF service, named as the app names it, and keeps it in the history', async ({ page }) => {
  test.skip(!(await offersPdf(page)), 'the server under test offers no PDF: its PDF service is not running');
  const id = await made(page, 'Café letters', letters(2));
  await page.goto(`collections/${id}`);
  const open = page.getByRole('button', { name: 'Export…' });
  await tabTo(page, open);
  await page.keyboard.press('Enter');
  const sheet = page.getByRole('dialog', { name: 'Export collection' });
  // The app's grid, PDF first, and the app's choice as the sheet opens.
  await expect(sheet.getByRole('radio')).toHaveCount(6);
  await expect(sheet.getByRole('radio', { name: 'PDF, Formatted reader' })).toBeChecked();
  await axeCheck(page);

  await tabTo(page, sheet.getByRole('button', { name: 'Export PDF' }));
  const saving = page.waitForEvent('download');
  await page.keyboard.press('Enter');
  const file = await saving;
  expect(file.suggestedFilename()).toBe('Café letters.pdf');
  expect((await readFile(await file.path())).subarray(0, 5).toString('latin1')).toBe('%PDF-');
  await expect(textIn(sheet, 'Export Complete: Café letters.pdf')).toBeVisible();
  await expect(sheet.getByRole('button', { name: 'Export PDF' })).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(sheet).toBeHidden();
  await expect(open).toBeFocused();

  await page.goto('research/history');
  const exported = page.getByRole('region', { name: 'Collections Exported' });
  await expect(textIn(exported, 'PDF · 2 documents', { exact: false }).first()).toBeVisible();
  expect((await recorded(page)).filter((row) => !exportsBefore.has(row.id)).map((row) => [row.format, row.formatName])).toEqual([['pdf', 'PDF']]);
});

test('lays the PDF or the Word file out on A4, chosen under its card and kept in this browser after a reload', async ({ page }) => {
  const pdf = await offersPdf(page);
  const id = await made(page, 'Paper letters', letters(2));
  await page.goto(`collections/${id}`);
  const open = page.getByRole('button', { name: 'Export…' });
  await open.click();
  let sheet = page.getByRole('dialog', { name: 'Export collection' });
  // PDF, as the sheet opens on it while the server offers it; Word otherwise, the other format laid out on paper.
  const [label, radio, button, suffix] = pdf
    ? (['PDF', 'PDF, Formatted reader', 'Export PDF', '.pdf'] as const)
    : (['Word', 'Word, Editable .docx', 'Export Word', '.docx'] as const);
  const choose = async () => {
    await textIn(sheet, label, { exact: true }).click();
    await expect(sheet.getByRole('radio', { name: radio })).toBeChecked();
  };
  await choose();
  let paper = sheet.getByRole('combobox', { name: 'Paper size' });
  await expect(paper).toHaveValue('');
  await expect(paper).toHaveAccessibleDescription(
    pdf
      ? 'Until you choose, the PDF prints on Letter. Your choice is kept in this browser, for every collection.'
      : 'Until you choose, the Word file names no paper size, so Word or Pages uses its own. Your choice is kept in this browser, for every collection.',
  );
  await paper.selectOption({ label: 'A4, 210 × 297 mm' });
  await expect(paper).toHaveAccessibleDescription('Kept in this browser, for every collection’s PDF and Word file.');
  await axeCheck(page);
  const saving = page.waitForEvent('download');
  await sheet.getByRole('button', { name: button }).click();
  const file = await saving;
  expect(file.suggestedFilename()).toBe(`Paper letters${suffix}`);
  if (pdf) {
    // Chromium's A4, within a point of the kit's 595.28 by 841.89 points.
    for (const size of pageSizes(await file.path())) {
      expect(Math.abs(size.width - 595.28)).toBeLessThanOrEqual(1);
      expect(Math.abs(size.height - 841.89)).toBeLessThanOrEqual(1);
    }
  } else {
    // The kit stores each part of a Word file whole, so its page's size is there as Word writes A4's.
    expect((await readFile(await file.path())).toString('utf8')).toContain('<w:pgSz w:w="11906" w:h="16838"/>');
  }
  await expect(textIn(sheet, `Export Complete: Paper letters${suffix}`)).toBeVisible();
  // The web page prints on the paper the browser's print dialog chooses: no paper under its card.
  await textIn(sheet, 'HTML', { exact: true }).click();
  await expect(sheet.getByRole('combobox', { name: 'Paper size' })).toHaveCount(0);
  await page.keyboard.press('Escape');
  await expect(sheet).toBeHidden();

  // Kept in this browser: after a reload, the sheet shows A4 again.
  await page.reload();
  await page.getByRole('button', { name: 'Export…' }).click();
  sheet = page.getByRole('dialog', { name: 'Export collection' });
  await choose();
  paper = sheet.getByRole('combobox', { name: 'Paper size' });
  await expect(paper).toHaveValue('a4');
  await axeCheck(page);
  // Not chosen forgets it.
  await paper.selectOption({ label: 'Not chosen' });
  expect(await page.evaluate(() => window.localStorage.getItem('frus.collections.paperSize'))).toBeNull();
});

test('prints the PDF’s notes in the citation style chosen in the settings sheet, Chicago’s', async ({ page }) => {
  test.skip(!(await offersPdf(page)), 'the server under test offers no PDF: its PDF service is not running');
  // A reader who has chosen no style in Settings, whatever Cite chose in an earlier spec: Cite's choice is the style
  // chosen in Settings, which a new collection takes (decision 160). The style found is put back.
  const found = (await getJSON<{ citationStyle: string }>(page, 'api/v1/me/preferences')).citationStyle;
  await send(page, 'PATCH', 'api/v1/me/preferences', { citationStyle: '' });
  try {
    const id = await made(page, 'Chicago letters', letters(1));
    // d1 as the server cites it: History at State's form, and Chicago's note, led by the document's heading.
    const cited = async (style: string) =>
      (await getJSON<{ plainText: string }>(page, `api/v1/volumes/${volume}/documents/d1/citation?style=${style}`)).plainText;
    const historyAtState = await cited('historyAtState');
    const chicago = await cited('chicago');
    expect(chicago.startsWith('Telegram From the Embassy in the Soviet Union, in ')).toBe(true);
    await page.goto(`collections/${id}`);

    // A new collection's notes are in the style chosen in Settings, History at State for a reader who has chosen none, as
    // the app's New Collection makes one (decision 160).
    let pdf = await exportedPDF(page);
    expect([holds(pdf, historyAtState), holds(pdf, chicago)]).toEqual([true, false]);

    await page.getByRole('button', { name: 'Collection settings', exact: true }).click();
    const settings = page.getByRole('dialog', { name: 'Collection settings' });
    const style = settings.getByRole('region', { name: 'Citations & wording' }).getByRole('combobox', { name: 'Citation style' });
    await expect(style).toHaveValue('historyAtState');
    await expect(style.getByRole('option')).toHaveText(['History at State (Recommended)', 'Chicago', 'Turabian']);
    await axeCheck(page);
    await style.selectOption('chicago');
    await expect.poll(async () => (await getJSON<{ citationStyle: string }>(page, `api/v1/me/collections/${id}`)).citationStyle).toBe('chicago');
    await expect(style).toHaveValue('chicago');
    await axeCheck(page);
    await settings.getByRole('button', { name: 'Done' }).click();
    await expect(settings).toHaveCount(0);

    pdf = await exportedPDF(page);
    expect([holds(pdf, chicago), holds(pdf, historyAtState)]).toEqual([true, false]);
  } finally {
    await send(page, 'PATCH', 'api/v1/me/preferences', { citationStyle: found });
  }
});

test('shows Outline or Preview, one at a time, in a narrow window', async ({ page }) => {
  const id = await made(page, 'Narrow letters', letters(2));
  await page.setViewportSize({ width: 600, height: 900 });
  await page.goto(`collections/${id}`);
  const view = page.getByRole('group', { name: 'View' });
  await expect(view.getByRole('radio', { name: 'Outline' })).toBeChecked();
  await expect(page.getByRole('heading', { name: 'Contents' })).toBeVisible();
  await expect(page.locator('iframe.preview-frame')).toHaveCount(0);
  // The radio lies over its whole label, as Citation Lookup's, so a pointer presses it.
  await view.getByRole('radio', { name: 'Preview' }).click();
  await expect(page.frameLocator('iframe.preview-frame').locator('header h1')).toHaveText('Narrow letters');
  await expect(page.getByRole('heading', { name: 'Contents' })).toHaveCount(0);
  await axeCheck(page);
  await view.getByRole('radio', { name: 'Outline' }).click();
  await expect(page.getByRole('heading', { name: 'Contents' })).toBeVisible();
});
