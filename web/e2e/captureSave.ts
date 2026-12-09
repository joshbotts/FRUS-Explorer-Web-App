// What the specs of a screen's save (PLAN's S34c) share: the menus chosen from by keyboard, the save's question and the
// screen's line, the corpora and visits the saves make, removed by their names by rule, and a corpus's kept documents.
import type { Locator, Page } from '@playwright/test';
import { expect } from './fixtures';
import { tabTo } from './keyboard';
import { getJSON, send } from './notes';

const corporaPath = 'api/v1/me/working-corpora';
const visitsPath = 'api/v1/me/visits';

/** A saved corpus or visit, as the server answers its save. */
export interface Saved {
  id: string;
  name: string;
  documentCount: number;
}

/** Removes what the saves make, and nothing else: the corpora named by their rule, and the visits named for a graph. */
export async function removeSaved(page: Page): Promise<void> {
  const corpora = await getJSON<{ items: Saved[] }>(page, corporaPath);
  for (const item of corpora.items) {
    if (item.name.startsWith('Chronology, ') || item.name.startsWith('Cross-references of ')) await send(page, 'DELETE', `${corporaPath}/${item.id}`);
  }
  const visits = await getJSON<{ items: Saved[] }>(page, visitsPath);
  for (const item of visits.items) if (item.name.startsWith('Cross-references of ')) await send(page, 'DELETE', `${visitsPath}/${item.id}`);
}

/** The ids of the saved corpora whose names begin with `prefix`. */
export async function savedCorpora(page: Page, prefix: string): Promise<string[]> {
  return (await getJSON<{ items: Saved[] }>(page, corporaPath)).items.filter((item) => item.name.startsWith(prefix)).map((item) => item.id);
}

/** The documents a saved corpus keeps, as its screen lists them, by key, sorted. */
export async function keptKeys(page: Page, id: string): Promise<string[]> {
  const detail = await getJSON<{ sections: { documents: { volumeId: string; documentId: string }[] }[] }>(page, `${corporaPath}/${id}`);
  return detail.sections.flatMap((section) => section.documents.map((document) => `${document.volumeId}/${document.documentId}`)).sort();
}

/** Opens the menu `button` opens, reached by Tab unless the keyboard is on it, and chooses `item`: the last with End, or the first. */
export async function chooseFrom(page: Page, button: Locator, item: string, last: boolean): Promise<void> {
  if (!(await button.evaluate((element) => element === element.ownerDocument.activeElement))) await tabTo(page, button, 80);
  await page.keyboard.press('Enter');
  if (last) await page.keyboard.press('End');
  await expect(page.getByRole('menuitem', { name: item })).toBeFocused();
  await page.keyboard.press('Enter');
}

/** The save's question, once the server has said what it would save. */
export function question(page: Page): Locator {
  return page.getByRole('alertdialog', { name: 'Save as Working Corpus?' });
}

/** The screen's line, which says what a save did. */
export function outcome(page: Page): Locator {
  return page.locator('.capture-outcome');
}

/** The answer to the next POST whose path `path` matches. */
export function posted(page: Page, path: RegExp) {
  return page.waitForResponse((response) => response.request().method() === 'POST' && path.test(new URL(response.url()).pathname));
}

/** A label as a regular expression's text. */
export function literal(text: string): string {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}
