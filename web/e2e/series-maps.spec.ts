// S34d's done-when (docs/PLAN.md): Playwright reads Series Maps' Timeline and its table on Chromium, by pointer and
// keyboard, with no axe violations, against the image, which carries the bundled series maps. Show, by keyboard, turns
// the page from Meaning to the Timeline, under its header and the kit's line saying what it is drawn from: a strip a
// decade, fourteen from the 1860s, each a button named by its decade, its documents and its labels, drawn once its
// counts have come, with the decade's line under it, beside the table that holds what they draw. Enter on the 1960s'
// strip opens its busiest day's card, the Right arrow moves to the next day with documents, and Escape closes the card,
// the focus back on the strip; a click on a strip opens the card of the nearest day with documents, with Open in
// Chronology around it, and a step to a decade out of view scrolls its row into view. Kennedy's term as the scope holds
// the documents dated in it, 10,376 in 31 volumes, and the Timeline is drawn again under it.
//
// S34e's done-when: Playwright reads the Cross-References, their most cited and a document's card on Chromium, by pointer
// and by keyboard, with no axe violations, and a frame keeps S28b's budget, measured as S28b measured the map's. Show, by
// keyboard, turns to the Cross-References under their header: the graph drawn whole, its links and points under the
// kit's labels, none of them on the key; the ten most cited in the list box, as the app names them to VoiceOver, and in
// the table; + zooms by the Mac's step and the labels are laid out again for the view; Enter opens a most-cited
// document's card, a row of its lists opens its own, and Escape closes it; a click on a document opens its card, and one
// on the frame's empty corner clears it. What a frame costs here is printed. Kennedy's term ghosts the rest of the series and names
// its own most cited; and in a narrow window the header sits under Show with no band between, the labels no wider than
// two fifths of the frame but for a count's line, which is never cut, and the card under the graph, over none of it.
import type { Locator, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, test, textIn } from './fixtures';
import { tabTo } from './keyboard';
import { typeScope } from './scope';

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
  await expect(textIn(page, 'Each document is on the day the editors dated it, if that’s a single day from 1860 on.')).toBeVisible();
  await expect(page.getByRole('heading', { level: 2, name: 'A model’s reading of the series' })).toHaveCount(0);

  // A strip a decade, each named for a screen reader, and the caption the kit writes under them.
  await drawn(page);
  const rows = page.getByRole('list', { name: 'Timeline' });
  await expect(rows).toHaveAccessibleDescription(/With a decade focused, Enter shows its busiest day/);
  await expect(rows.getByRole('button')).toHaveCount(14);
  await expect(rows.getByRole('button').first()).toHaveAccessibleName(/^1860s: [\d,]+ documents\. Densest month: /);
  const sixties = rows.getByRole('button', { name: /^1960s: [\d,]+ documents\. Densest month: [A-Z][a-z]+ 196\d, [\d,]+ documents\. Busiest days?: / });
  await expect(sixties).toHaveCount(1);
  // The series' figures: series-maps-index.json's 303,476 dated to a day, less 420 before 1860, and its 11,140 to a span.
  await expect(page.locator('.series-timeline-caption')).toHaveText(
    'The timeline draws 303,056 documents, each on the day it is dated. It leaves out 420 dated before 1860 and 11,140 dated to a span of days, months, or years.',
  );
  // Each decade's line under its own strip, and nearer it than the next.
  const lines = await rows.getByRole('listitem').evaluateAll((items) =>
    items.map((item) => {
      const strip = item.querySelector('.series-timeline-strip')?.getBoundingClientRect();
      const line = item.querySelector('.series-timeline-labels')?.getBoundingClientRect();
      return { stripTop: strip?.top ?? NaN, stripBottom: strip?.bottom ?? NaN, lineTop: line?.top ?? NaN, lineBottom: line?.bottom ?? NaN };
    }),
  );
  expect(lines).toHaveLength(14);
  lines.forEach((row, index) => {
    const under = row.lineTop - row.stripBottom;
    expect(under, `row ${index}’s line is under its strip`).toBeGreaterThanOrEqual(0);
    const next = lines[index + 1];
    if (next) expect(next.stripTop - row.lineBottom, `row ${index}’s line is nearer its strip than the next`).toBeGreaterThan(under);
  });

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
  await expect(textIn(card, /^[\d,]+ documents dated to this day$/)).toBeVisible();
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
  await expect(textIn(card, / dated to this day$/)).toBeVisible();
  await expect(card.getByRole('link', { name: 'Open in Chronology' })).toBeVisible();
  const clicked = (await name.textContent()) ?? '';
  await card.getByRole('button', { name: 'Next day with documents' }).click();
  await expect(name).not.toHaveText(clicked);
  await card.getByRole('button', { name: 'Previous day with documents' }).click();
  await expect(name).toHaveText(clicked);
  await card.getByRole('button', { name: 'Dismiss' }).click();
  await expect(card).toHaveCount(0);

  // A step out of the decades in view: from the 1980s' last day with documents, its row the last the frame shows, to the
  // 1990s' first, whose row comes into view whole.
  const eighties = rows.getByRole('listitem').filter({ has: page.getByRole('button', { name: /^1980s: / }) });
  const nineties = rows.getByRole('listitem').filter({ has: page.getByRole('button', { name: /^1990s: / }) });
  /** How far the 1990s' row ends below the frame's foot, in pixels. */
  const below = () =>
    nineties.evaluate((row) => row.getBoundingClientRect().bottom - (row.closest('.series-timeline-frame')?.getBoundingClientRect().bottom ?? NaN));
  await eighties.evaluate((row) => {
    const frame = row.closest('.series-timeline-frame');
    if (frame) frame.scrollTop += row.getBoundingClientRect().bottom - frame.getBoundingClientRect().bottom;
  });
  // The strip's last pixel, which is about a week of a decade: two of them would reach back past December 20 to the 18th.
  const strip = eighties.getByRole('button');
  await strip.click({ position: { x: ((await strip.boundingBox())?.width ?? 0) - 1, y: 24 } });
  await expect(name).toHaveText('December 20, 1989');
  expect(await below(), 'the 1990s are out of view before the step').toBeGreaterThan(1);
  await card.getByRole('button', { name: 'Next day with documents' }).click();
  await expect(name).toHaveText('January 4, 1990');
  await expect.poll(below, { message: 'the 1990s’ row in view, whole, after the step' }).toBeLessThanOrEqual(0.5);
  await card.getByRole('button', { name: 'Dismiss' }).click();
  await expect(card).toHaveCount(0);

  // Kennedy's term: the documents dated in it, whatever their volume, and the strips drawn again under it, the series'
  // columns grey beneath the term's.
  await typeScope(page, 'Analysis scope', 'kennedy', 'John F. Kennedy');
  await expect(page).toHaveURL(/[?&]administration=kennedy(&|$)/);
  await expect(page.locator('.semantic-scope-summary')).toHaveText(
    /^In scope: the 10,376 documents on the map dated in the term, January 20, 1961, to November 22, 1963, in 31 volumes\./,
  );
  await drawn(page, before);
  await expect(page.locator('.series-timeline-caption')).toHaveText(/^In scope: the timeline draws [\d,]+ documents, each on the day it is dated\./);
  await expect(rows.getByRole('button', { name: /^1960s: / })).toHaveAccessibleName(/^1960s: [\d,]+ documents\. Densest month: [A-Z][a-z]+ 196[1-3], /);
  await expect(rows.getByRole('button', { name: /^1950s: / })).toHaveAccessibleName('1950s: 0 documents. No document in scope placed in this decade');
  await axeCheck(page);
});

/** The Cross-References' frame, once it has drawn the whole graph with the labels laid out for it. */
async function graphDrawn(page: Page): Promise<Locator> {
  const frame = page.locator('.series-graph-frame');
  await expect(frame).toHaveAttribute('data-view', '1.000 0 0', { timeout: 60_000 });
  await expect(frame).toHaveAttribute('data-names', 'laid-out', { timeout: 30_000 });
  return frame;
}

/** Each of `keys` dispatched on the graph, and the time from the key to the frame it brings being done on the GPU, which a
 *  pixel read back waits for: S28b's measure of the map's frame (`semantic-map.spec.ts`), on the graph's. */
async function graphFrameTimes(page: Page, keys: string[]): Promise<number[]> {
  return page.evaluate(async (pressed) => {
    const frame = document.querySelector<HTMLElement>('.series-graph-frame');
    const keys = frame?.querySelector<HTMLElement>('.semantic-map-keys');
    const gl = frame?.querySelector('canvas')?.getContext('webgl2');
    if (!frame || !keys || !gl) return [];
    const pixel = new Uint8Array(4);
    const times: number[] = [];
    for (const key of pressed) {
      const before = frame.dataset.view;
      const start = performance.now();
      keys.dispatchEvent(new KeyboardEvent('keydown', { key, shiftKey: key.startsWith('Arrow'), bubbles: true, cancelable: true }));
      for (let waited = 0; frame.dataset.view === before && waited < 300; waited++) {
        await new Promise((resolve) => requestAnimationFrame(resolve));
      }
      gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
      times.push(performance.now() - start);
    }
    return times;
  }, keys);
}

function median(values: number[]): number {
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.floor(sorted.length / 2)] ?? NaN;
}

/** The labels' boxes and the key's, in the frame's own pixels, as the page lays them out. */
async function labelBoxes(frame: Locator) {
  return frame.evaluate((element) => {
    const origin = element.getBoundingClientRect();
    const box = (node: Element) => {
      const rect = node.getBoundingClientRect();
      return { x: rect.left - origin.left, y: rect.top - origin.top, width: rect.width, height: rect.height };
    };
    const key = element.querySelector('.series-graph-key');
    return {
      frame: { width: origin.width, height: origin.height },
      key: key ? box(key) : undefined,
      labels: [...element.querySelectorAll('.series-graph-label')].map((label) => ({
        ...box(label),
        // Each count line's own text, which a label is never narrower than (the span itself is as wide as its label).
        details: [...label.querySelectorAll('.series-graph-detail')].map((detail) => {
          const text = document.createRange();
          text.selectNodeContents(detail);
          return text.getBoundingClientRect().width;
        }),
      })),
    };
  });
}

/** Whether two boxes share any area. */
function overlap(a: { x: number; y: number; width: number; height: number }, b: { x: number; y: number; width: number; height: number }) {
  return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height;
}

test('shows the Cross-References by keyboard, the kit’s labels clear of the key, a card by Enter and by click, at the map’s budget', async ({ page }) => {
  test.setTimeout(180_000);
  await page.goto('analytics/semantic');
  const show = page.getByRole('group', { name: 'Show' });
  await tabTo(page, show.getByRole('radio', { name: 'Meaning' }));
  await page.keyboard.press('ArrowRight');
  await page.keyboard.press('ArrowRight');
  await expect(show.getByRole('radio', { name: 'Cross-References' })).toBeChecked();
  await expect(page).toHaveURL(/[?&]show=crossReferences(&|$)/);
  await expect(page.getByRole('heading', { level: 2, name: 'The entire series’ cross-references' })).toBeVisible();

  // The graph drawn whole: its links, a line under it, its key, and the kit's labels, none on the key.
  const frame = await graphDrawn(page);
  // Every link of the series' file (series-maps-index.json's 146,699: 139,285 in a footnote, 7,414 in other text).
  await expect(frame).toHaveAttribute('data-links', '146699');
  await expect(frame).toHaveAttribute('data-ghost', 'whole');
  await expect(page.locator('.series-graph-caption')).toHaveText(/\d/);
  await expect(frame.locator('.series-graph-key')).toHaveText('In a footnoteIn an editorial note or other text');
  await expect(frame).toHaveAttribute('data-ranks', /^1( \d+)*$/);
  const placed = await labelBoxes(frame);
  expect(placed.labels.length, 'the labels drawn').toBeGreaterThan(0);
  for (const label of placed.labels) {
    expect(placed.key && overlap(label, placed.key), `a label at ${label.x}, ${label.y} lies on the key`).toBe(false);
    expect(label.x >= -0.5 && label.y >= -0.5 && label.x + label.width <= placed.frame.width + 0.5 && label.y + label.height <= placed.frame.height + 0.5).toBe(true);
  }
  // The ten most cited, in the list box as the app names them to VoiceOver, and in the table.
  const keys = page.getByRole('listbox', { name: 'Cross-reference graph' });
  await expect(keys.getByRole('option')).toHaveCount(10);
  await expect(keys.getByRole('option').first()).toHaveText(/\. Cited by [\d,]+ documents$/);
  await expect(keys).toHaveAccessibleDescription(/Shift with an arrow key moves across the graph, \+ and − zoom in and out, and 0 fits the whole graph/);
  await expect(page.locator('.series-graph-layout .semantic-regions table tbody tr')).toHaveCount(10);
  await axeCheck(page);

  // By keyboard: + zooms by the Mac's step and the labels are laid out again for the view; 0 fits the whole graph.
  await tabTo(page, keys);
  await expect(page.locator('.series-graph-entry.is-active, .series-graph-frame .semantic-map-ring')).toHaveCount(1);
  await page.keyboard.press('+');
  await expect(frame).toHaveAttribute('data-view', '1.400 0 0');
  await expect(frame).toHaveAttribute('data-names', 'laid-out');
  await page.keyboard.press('0');
  await expect(frame).toHaveAttribute('data-view', '1.000 0 0');
  await expect(frame).toHaveAttribute('data-names', 'laid-out');

  // Down and Enter: the second most cited's card, with the documents it cites and those that cite it.
  await page.keyboard.press('ArrowDown');
  await page.keyboard.press('Enter');
  const card = page.locator('.series-graph-card');
  await expect(card.getByRole('heading', { level: 2 })).toBeVisible();
  await expect(card.getByRole('heading', { level: 3 })).toHaveText([/^Cites [\d,]+ documents?$/, /^Cited by [\d,]+ documents?$/]);
  await expect(card.getByRole('link', { name: 'Cross-Reference Graph' })).toHaveAttribute('href', /\/graph\/[^/]+\/d\d+$/);
  await expect(frame).toHaveAttribute('data-selected', /^\d+$/);
  await axeCheck(page);
  // A row of its lists, by keyboard: that document's card, its heading taking the focus.
  const first = (await card.getByRole('heading', { level: 2 }).textContent()) ?? '';
  const neighbour = card.locator('.series-graph-neighbour').first();
  await expect(neighbour).toHaveAccessibleName(/, In (a footnote|an editorial note or other text)$/);
  await tabTo(page, neighbour, 80);
  await page.keyboard.press('Enter');
  await expect(card.getByRole('heading', { level: 2 })).not.toHaveText(first);
  await expect(card.getByRole('heading', { level: 2 })).toBeFocused();
  // Escape on the graph closes it.
  await keys.focus();
  await page.keyboard.press('Escape');
  await expect(card).toHaveCount(0);

  // By pointer: a click on the most cited's ring opens a card; one on the frame's empty corner clears it.
  const ring = await frame.locator('.series-graph-leaders circle').first().evaluate((circle) => ({
    x: Number(circle.getAttribute('cx')),
    y: Number(circle.getAttribute('cy')),
  }));
  await frame.click({ position: ring });
  await expect(card.getByRole('heading', { level: 2 })).toBeVisible();
  await expect(frame).toHaveAttribute('data-selected', /^\d+$/);
  await frame.click({ position: { x: placed.frame.width - 6, y: placed.frame.height - 6 } });
  await expect(card).toHaveCount(0);
  await expect(frame).not.toHaveAttribute('data-selected', /./);

  // What a frame costs here: from a key to its frame done, for ten moves of the view.
  const times = await graphFrameTimes(page, ['+', 'ArrowRight', 'ArrowDown', 'ArrowLeft', 'ArrowUp', '+', 'ArrowRight', '-', '-', '0']);
  expect(times).toHaveLength(10);
  // The map's budget under a software renderer is a frame in 100 ms (docs/DEVLOG.md, Session 28b); the suite fails only at
  // ten times it, as the map's does.
  expect(median(times), 'the median frame after a key, done, in ms').toBeLessThan(1_000);
  const renderer = await page.evaluate(() => {
    const gl = document.querySelector<HTMLCanvasElement>('.series-graph-frame canvas')?.getContext('webgl2');
    const info = gl?.getExtension('WEBGL_debug_renderer_info');
    return gl && info ? String(gl.getParameter(info.UNMASKED_RENDERER_WEBGL)) : 'unknown';
  });
  console.log(
    `cross-references: 146,699 links; a key's frame, done: median ${median(times).toFixed(1)} ms, slowest ${Math.max(...times).toFixed(1)} ms; ` +
      `renderer ${renderer}`,
  );
});

test('ghosts the series outside a president’s term, and in a narrow window draws the header under Show and the card under the graph', async ({ page }) => {
  test.setTimeout(150_000);
  await page.goto('analytics/semantic?show=crossReferences&administration=kennedy');
  const frame = await graphDrawn(page);
  await expect(frame).toHaveAttribute('data-ghost', 'scoped');
  await expect(frame).toHaveAttribute('data-scope', 'administration:kennedy');
  await expect(page.getByRole('listbox', { name: 'Cross-reference graph' }).getByRole('option')).toHaveCount(10);
  await axeCheck(page);

  // A narrow window: no band between Show and the header, the labels no wider than two fifths of the frame but for a
  // count's line, and a document's card under the graph.
  await page.setViewportSize({ width: 375, height: 812 });
  // The header's top against the bottom of Show's margin: nothing between them, as the app's #2170 has it.
  const band = await page.evaluate(() => {
    const show = document.querySelector('.series-maps-show');
    const header = document.querySelector('.series-maps-header');
    if (!show || !header) return NaN;
    const margin = parseFloat(getComputedStyle(show).marginBottom);
    return header.getBoundingClientRect().top - (show.getBoundingClientRect().bottom + margin);
  });
  expect(Math.abs(band), 'the band between Show and the header, in pixels').toBeLessThanOrEqual(1);
  // The size the graph lays its labels out for narrows first (`data-size`), then the labels for it come.
  await expect
    .poll(async () => Number((await frame.getAttribute('data-size'))?.split(' ')[0] ?? NaN), { message: 'the graph narrows with the window' })
    .toBeLessThan(375);
  await expect(frame).toHaveAttribute('data-names', 'laid-out');
  const narrow = await labelBoxes(frame);
  const widest = Math.floor(narrow.frame.width * 0.4);
  for (const label of narrow.labels) {
    const counts = Math.max(0, ...label.details) + 8;
    expect(label.width, 'a label’s width in a narrow frame').toBeLessThanOrEqual(Math.max(widest, Math.ceil(counts)) + 1);
    expect(narrow.key && overlap(label, narrow.key), 'a label lies on the key').toBe(false);
  }
  const keys = page.getByRole('listbox', { name: 'Cross-reference graph' });
  await keys.focus();
  await page.keyboard.press('Enter');
  const card = page.locator('.series-graph-card');
  await expect(card.getByRole('heading', { level: 2 })).toBeVisible();
  const cardBox = await card.boundingBox();
  const frameBox = await frame.boundingBox();
  expect((cardBox?.y ?? 0) >= (frameBox?.y ?? 0) + (frameBox?.height ?? 0), 'the card is under the graph').toBe(true);
  await axeCheck(page);
});
