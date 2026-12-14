// S34d's done-when (docs/PLAN.md): Playwright reads Series Maps' Timeline and its table on Chromium, by pointer and
// keyboard, with no axe violations, against the image, which carries the bundled series maps. Show, by keyboard, turns
// the page from Meaning to the Timeline, under its header and the kit's line saying what it is drawn from: a strip a
// decade, fourteen from the 1860s, each a button named by its decade, its documents and its labels, drawn once its
// counts have come, beside the table that holds what they draw. Enter on the 1960s' strip opens its busiest day's card,
// the Right arrow moves to the next day with documents, and Escape closes the card, the focus back on the strip; a click
// on a strip opens the card of the nearest day with documents, with Open in Chronology around it. Kennedy's term as the
// scope holds the documents dated in it, 10,374 in 31 volumes, and the Timeline is drawn again under it.
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, test } from './fixtures';
import { tabTo } from './keyboard';

/** The Timeline's frame, once it has drawn the counts its answer names, other than `before`'s. */
async function drawn(page: Page, before?: string) {
  const frame = page.locator('.series-timeline-frame');
  await expect(frame).toHaveAttribute('data-drawn', before ? new RegExp(`^(?!${before.replace(/[^\w]/g, '.')}$).+`) : /./, {
    timeout: 60_000,
  });
  await expect(frame.locator('canvas[data-drawn="true"]')).toHaveCount(14);
  return (await frame.getAttribute('data-drawn')) ?? '';
}

/** A strip's busiest day, as its name for a screen reader gives it. */
async function busiestDay(strip: ReturnType<Page['locator']>) {
  const label = (await strip.getAttribute('aria-label')) ?? '';
  const day = /Busiest days?: ([A-Z][a-z]+ \d{1,2}, \d{4})/.exec(label)?.[1];
  expect(day, `the busiest day in "${label}"`).toBeTruthy();
  return day ?? '';
}

test('shows the Timeline by keyboard, opens a decade’s busiest day and steps from it', async ({ page }) => {
  test.setTimeout(120_000);
  await page.goto('analytics/semantic');
  await expect(page.getByRole('heading', { level: 1, name: 'Series Maps' })).toBeVisible();
  await expect(page.getByRole('heading', { level: 2, name: 'A model’s reading of the series' })).toBeVisible();

  // Show, a radio group: Meaning, then the Timeline by the arrow key.
  const show = page.getByRole('group', { name: 'Show' });
  const meaning = show.getByRole('radio', { name: 'Meaning' });
  await expect(meaning).toBeChecked();
  await tabTo(page, meaning);
  await page.keyboard.press('ArrowRight');
  await expect(show.getByRole('radio', { name: 'Timeline' })).toBeChecked();
  await expect(page).toHaveURL(/[?&]show=chronology(&|$)/);
  await expect(page.getByRole('heading', { level: 2, name: 'A timeline of the entire series' })).toBeVisible();
  await expect(page.getByText('Every document on the day the editors dated it. 11,166 dated only to a span are counted, not drawn.')).toBeVisible();
  await expect(page.getByRole('heading', { level: 2, name: 'A model’s reading of the series' })).toHaveCount(0);

  // A strip a decade, each named for a screen reader, and the caption the kit writes under them.
  await drawn(page);
  const rows = page.getByRole('list', { name: 'Timeline' });
  await expect(rows).toHaveAccessibleDescription(/With a decade focused, Enter shows its busiest day/);
  await expect(rows.getByRole('button')).toHaveCount(14);
  await expect(rows.getByRole('button').first()).toHaveAccessibleName(/^1860s: [\d,]+ documents\. Densest month: /);
  const sixties = rows.getByRole('button', { name: /^1960s: [\d,]+ documents\. Densest month: [A-Z][a-z]+ 196\d, [\d,]+ documents\. Busiest days?: / });
  await expect(sixties).toHaveCount(1);
  await expect(page.locator('.series-timeline-caption')).toHaveText(/^303,030 documents placed on the day each is dated\. Not drawn: 11,166 dated to a span/);

  // The table that holds what the strips draw, a row a decade.
  const table = page.getByRole('table', { name: 'The series’ chronology, by decade' });
  await expect(table.getByRole('columnheader')).toHaveText(['Decade', 'Documents', 'Densest month', 'Its documents', 'Busiest day', 'Its documents']);
  await expect(table.getByRole('row')).toHaveCount(15);
  await expect(table.getByRole('row').nth(11).getByRole('cell').first()).toHaveText('1960');
  await axeCheck(page);

  // Enter on the 1960s' strip: its busiest day's card.
  const busiest = await busiestDay(sixties);
  await tabTo(page, sixties);
  await page.keyboard.press('Enter');
  const card = page.getByRole('region', { name: busiest });
  await expect(card.getByRole('heading', { level: 2, name: busiest })).toBeVisible();
  await expect(card.getByText(/^[\d,]+ documents dated to this day$/)).toBeVisible();
  await expect(card.getByRole('link', { name: 'Open in Chronology' })).toHaveAttribute('href', /\/chronology\?from=196\d-\d\d-\d\d&to=196\d-\d\d-\d\d$/);
  await expect(page.getByRole('status').filter({ hasText: busiest })).toHaveCount(1);
  await axeCheck(page);

  // The Right arrow, the next day with documents; Escape closes the card, the focus still on the strip.
  await expect(sixties).toBeFocused();
  await page.keyboard.press('ArrowRight');
  const next = page.locator('.series-day-card h2');
  await expect(next).not.toHaveText(busiest);
  await expect(next).toHaveText(/^[A-Z][a-z]+ \d{1,2}, 196\d$/);
  await page.keyboard.press('ArrowLeft');
  await expect(next).toHaveText(busiest);
  await page.keyboard.press('Escape');
  await expect(page.locator('.series-day-card')).toHaveCount(0);
  await expect(sixties).toBeFocused();
});

test('opens the nearest day a click finds, and draws the Timeline under a president’s term', async ({ page }) => {
  test.setTimeout(120_000);
  await page.goto('analytics/semantic?show=chronology');
  const before = await drawn(page);
  const rows = page.getByRole('list', { name: 'Timeline' });

  // A click in the middle of the 1970s: the nearest day with documents, its card, and its steps by pointer.
  const seventies = rows.getByRole('button', { name: /^1970s: / });
  const box = await seventies.boundingBox();
  expect(box).not.toBeNull();
  await seventies.click({ position: { x: (box?.width ?? 0) / 2, y: 24 } });
  const card = page.locator('.series-day-card');
  const name = card.getByRole('heading', { level: 2 });
  await expect(name).toHaveText(/^[A-Z][a-z]+ \d{1,2}, 197\d$/);
  await expect(card.getByText(/ dated to this day$/)).toBeVisible();
  await expect(card.getByRole('link', { name: 'Open in Chronology' })).toBeVisible();
  const clicked = (await name.textContent()) ?? '';
  await card.getByRole('button', { name: 'Next day with documents' }).click();
  await expect(name).not.toHaveText(clicked);
  await card.getByRole('button', { name: 'Previous day with documents' }).click();
  await expect(name).toHaveText(clicked);
  await card.getByRole('button', { name: 'Dismiss' }).click();
  await expect(card).toHaveCount(0);

  // Kennedy's term: the documents dated in it, whatever their volume, and the strips drawn again under it, the series'
  // columns grey beneath the term's.
  await page.getByRole('combobox', { name: 'Analysis scope' }).selectOption('administration:kennedy');
  await expect(page).toHaveURL(/[?&]administration=kennedy(&|$)/);
  await expect(page.locator('.semantic-scope-summary')).toHaveText(
    /^In scope: the 10,374 documents on the map dated in the term, January 20, 1961, to November 21, 1963, in 31 volumes\./,
  );
  await drawn(page, before);
  await expect(page.locator('.series-timeline-caption')).toHaveText(/^In scope: [\d,]+ documents placed on the day each is dated\./);
  await expect(rows.getByRole('button', { name: /^1960s: / })).toHaveAccessibleName(/^1960s: [\d,]+ documents\. Densest month: [A-Z][a-z]+ 196[1-3], /);
  await expect(rows.getByRole('button', { name: /^1950s: / })).toHaveAccessibleName('1950s: 0 documents. No document placed in this decade');
  await axeCheck(page);
});
