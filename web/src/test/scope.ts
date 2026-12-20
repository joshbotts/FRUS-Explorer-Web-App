// What a test asks of a scope menu (PLAN's S38f; shell/ScopePicker.tsx): its button, the scope it shows, its lists with
// every folded one opened, and a choice made as a reader makes one, by opening the folded lists it is in, by typing, or
// by the keyboard alone.
import { fireEvent, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';

/** The picker's button, named by its label, which `label` begins, and the scope it shows. */
export function scopePicker(label: string): HTMLElement {
  return screen.getByRole('button', { name: new RegExp(`^${label.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')} `) });
}

/** The value of the scope the picker shows. */
export function scopeShown(label: string): string | null {
  return scopePicker(label).getAttribute('data-value');
}

/** The words of a heading or a choice, without the marks drawn beside them. */
function words(element: Element | null | undefined): string {
  return element?.textContent?.replace(/[▸▾✓]/g, '').trim() ?? '';
}

/**
 * Opens the picker, unless it is, and every folded list in it, and gives its panel. Never inside `waitFor`, nor what calls
 * it: what it opens is a change to the page, which `waitFor` answers by calling it again, at once and for ever.
 */
export function openScopes(label: string): HTMLElement {
  const button = scopePicker(label);
  if (button.getAttribute('aria-expanded') !== 'true') fireEvent.click(button);
  const panel = document.getElementById(button.getAttribute('aria-controls') ?? '');
  if (!panel) throw new Error(`The scope menu ${label} did not open`);
  // A folded list's own lists are folded in it: a pass for each depth, of which there are two.
  for (let pass = 0; pass < 4; pass += 1) {
    const folded = [...panel.querySelectorAll('button[aria-expanded="false"]')];
    if (folded.length === 0) return panel;
    for (const each of folded) fireEvent.click(each);
  }
  throw new Error(`The scope menu ${label} kept a folded list closed`);
}

/**
 * The picker's lists, every folded one opened: each by its heading, a folded list's own under the fold's, as
 * "By Volume ▸ 1894", or '' for one with none, with its choices' words. The panel is closed again after.
 */
export function scopeLists(label: string): [string, string[]][] {
  const panel = openScopes(label);
  const lists = [...panel.querySelectorAll('ul.scope-picker-choices')].map((list): [string, string[]] => {
    const fold = list.closest('.scope-picker-fold');
    const own = list.closest('.scope-picker-list');
    const names = [
      ...(fold ? [words(fold.querySelector('.scope-picker-heading'))] : []),
      ...(own ? [words(own.querySelector('.scope-picker-heading, .scope-picker-subheading'))].filter(Boolean) : []),
    ];
    return [names.join(' ▸ '), [...list.querySelectorAll('button')].map(words)];
  });
  fireEvent.keyDown(panel, { key: 'Escape' });
  return lists;
}

/** The choice whose value is `value`, in the open panel, opening the folded lists it is in; none where no list holds it. */
export function scopeChoice(label: string, value: string): HTMLElement | undefined {
  const panel = openScopes(label);
  return [...panel.querySelectorAll<HTMLElement>('button[data-value]')].find((each) => each.getAttribute('data-value') === value);
}

/** Chooses the scope whose value is `value`, opening the folded lists it is in, as a reader's presses do. */
export function pickScope(label: string, value: string): void {
  const choice = scopeChoice(label, value);
  if (!choice) throw new Error(`The scope menu ${label} has no choice ${value}`);
  fireEvent.click(choice);
}

/** Chooses the scope named `name` among what `typed` finds in the picker's search field, opening the picker unless it is. */
export async function typeScope(label: string, typed: string, name: string): Promise<void> {
  const user = userEvent.setup();
  if (scopePicker(label).getAttribute('aria-expanded') !== 'true') await user.click(scopePicker(label));
  const panel = document.getElementById(scopePicker(label).getAttribute('aria-controls') ?? '');
  if (!panel) throw new Error(`The scope menu ${label} did not open`);
  const field = within(panel).getByRole('searchbox');
  await user.clear(field);
  await user.type(field, typed);
  await user.click(within(panel).getByRole('button', { name }));
}

/** Chooses the scope named `name` by the keyboard alone: Down to open the picker, `typed`, Down to the choice, and Enter. */
export async function keyScope(label: string, typed: string, name: string): Promise<void> {
  const user = userEvent.setup();
  scopePicker(label).focus();
  await user.keyboard('{ArrowDown}');
  await user.keyboard(typed);
  for (let left = 50; left > 0 && words(document.activeElement) !== name; left -= 1) await user.keyboard('{ArrowDown}');
  if (words(document.activeElement) !== name) throw new Error(`The keyboard did not reach ${name} in the scope menu ${label}`);
  await user.keyboard('{Enter}');
}
