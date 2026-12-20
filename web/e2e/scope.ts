// The scope picker (PLAN's S38f; src/shell/ScopePicker.tsx) as the specs work it, on the seven screens that have one in
// place of a select: its button, named by its label and then the scope it shows, with the scope's value, as the screen's
// choices and its address name it; the panel the button opens, a group named by the label, its search field over the
// lists; and a scope chosen three ways: by typing, from a folded list opened in place, and by the keyboard alone. Each
// way ends as the picker ends it: the panel gone, and the keyboard on the button.
import type { Locator, Page } from '@playwright/test';
import { expect } from './fixtures';
import { backTabTo, tabTo } from './keyboard';

/** A picker's label, or the start of it: About the Series' names the scope too, as "Scope: Whole series". */
export type ScopeLabel = string | RegExp;

const named = (label: ScopeLabel) => (typeof label === 'string' ? new RegExp(`^${label.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')} `) : label);

/** The picker's button: its name is its label, then the scope it shows. */
export function scopeButton(page: Page, label: ScopeLabel): Locator {
  return page.getByRole('button', { name: named(label) });
}

/** The panel the button opens, drawn only while it is open. */
export function scopePanel(page: Page, label: ScopeLabel): Locator {
  return page.locator('.scope-picker', { has: scopeButton(page, label) }).getByRole('group');
}

/** That the button shows the scope whose value is `value`. */
export async function expectScope(page: Page, label: ScopeLabel, value: string): Promise<void> {
  await expect(scopeButton(page, label)).toHaveAttribute('data-value', value);
}

/** Opens the panel by pointer where it is closed, the search field taking the keyboard, and gives it. */
export async function openScopes(page: Page, label: ScopeLabel): Promise<Locator> {
  const button = scopeButton(page, label);
  if ((await button.getAttribute('aria-expanded')) !== 'true') await button.click();
  const panel = scopePanel(page, label);
  await expect(panel.getByRole('searchbox')).toBeFocused();
  return panel;
}

/** The button of the folded list, or of a list folded in it, whose heading is `heading`. */
export function foldButton(panel: Locator, heading: string): Locator {
  return panel.getByRole('heading', { name: heading, exact: true }).getByRole('button');
}

/** A choice in the panel, by its words, never a list's heading of the same words. */
export function scopeChoice(panel: Locator, name: string | RegExp): Locator {
  return panel.getByRole('button', { name, exact: typeof name === 'string' }).and(panel.locator('.scope-picker-choice'));
}

/** That a choice has closed the panel and given the keyboard back to the button. */
async function closed(page: Page, label: ScopeLabel): Promise<void> {
  await expect(scopePanel(page, label)).toHaveCount(0);
  await expect(scopeButton(page, label)).toBeFocused();
}

/** Chooses by typing: `typed` in the search field, then, by pointer, the choice `name` among those it finds. */
export async function typeScope(page: Page, label: ScopeLabel, typed: string, name: string | RegExp): Promise<void> {
  const panel = await openScopes(page, label);
  await panel.getByRole('searchbox').fill(typed);
  await scopeChoice(panel, name).click();
  await closed(page, label);
}

/** Chooses by pointer from folded lists: each of `folds` opened in place by its heading's button, then the choice `name`. */
export async function foldedScope(page: Page, label: ScopeLabel, folds: string[], name: string | RegExp): Promise<void> {
  const panel = await openScopes(page, label);
  for (const fold of folds) {
    const opener = foldButton(panel, fold);
    await expect(opener).toHaveAttribute('aria-expanded', 'false');
    await opener.click();
    await expect(opener).toHaveAttribute('aria-expanded', 'true');
  }
  await scopeChoice(panel, name).click();
  await closed(page, label);
}

/**
 * Chooses by the keyboard alone: Tab, or Shift+Tab with `back`, to the button, where it has not the keyboard already; Enter,
 * which opens the panel on its search field; `typed`; Down through what it finds to the choice `name`; and Enter.
 */
export async function keyScope(page: Page, label: ScopeLabel, typed: string, name: string | RegExp, { back = false } = {}): Promise<void> {
  const button = scopeButton(page, label);
  if (!(await button.evaluate((element) => element === element.ownerDocument.activeElement))) {
    await (back ? backTabTo(page, button, 60) : tabTo(page, button, 60));
  }
  await page.keyboard.press('Enter');
  const panel = scopePanel(page, label);
  await expect(panel.getByRole('searchbox')).toBeFocused();
  await page.keyboard.type(typed);
  const target = scopeChoice(panel, name);
  await expect(target).toBeVisible();
  for (let presses = 0; !(await target.evaluate((element) => element === document.activeElement)); presses++) {
    if (presses === 40) throw new Error(`Down never reached ${String(name)}`);
    await page.keyboard.press('ArrowDown');
  }
  await page.keyboard.press('Enter');
  await closed(page, label);
}
