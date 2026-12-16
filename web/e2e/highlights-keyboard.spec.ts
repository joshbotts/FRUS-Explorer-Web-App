// S15c's done-when (docs/PLAN.md), by keyboard: Playwright selects text in the reader's frame with
// caret browsing, as Chromium's F7 turns it on, highlights it with Ctrl+Shift+H, the app's ⇧⌘H for
// Highlight Selection ▸ Yellow, highlights more from the selection bar by Alt+F10 and the arrow keys,
// recolours one in the Research rail's Highlights section, reloads, and removes both with Remove…,
// on Chromium with no axe violations. Against the image, whose user store starts with no highlights,
// and which the test leaves with none.
import { axeCheck } from './axe';
import { d1Text } from './expected';
import { expect, test } from './fixtures';
import { documentPath, drawn, flatText, listed, removeAll } from './highlights';
import { backTabTo, caretBrowsing, said, tabTo } from './keyboard';

// Caret browsing, in a worker of its own.
test.use({ launchOptions: caretBrowsing });

test.afterEach(async ({ page }) => {
  await removeAll(page);
});

test('highlights by keyboard alone, recolours, reloads and removes', async ({ page }) => {
  await page.goto(documentPath);
  const frame = page.frameLocator('iframe.reader-frame');
  await expect(frame.getByText(d1Text)).toBeVisible();
  expect(await listed(page)).toEqual([]);
  const selection = () => frame.locator('body').evaluate(() => getSelection()?.toString() ?? '');

  // Into the text by Tab, to Kennedy's name in the first paragraph, then a caret and a selection of
  // three words.
  await tabTo(page, frame.locator('p.body').getByRole('link', { name: 'Kennedy' }));
  await page.keyboard.press('ArrowRight');
  for (let word = 0; word < 3; word++) await page.keyboard.press('Control+Shift+ArrowRight');
  await expect.poll(selection).not.toBe('');
  const first = await selection();
  // The bar takes no focus, so a screen reader is told once how to go to it; and a highlight, drawn in the frame's text,
  // is said as it is made (S36c).
  await expect(said(page)).toHaveText('Press Alt+F10 to go to the bar over the selection.');

  // Ctrl+Shift+H: yellow at once, as the app's ⇧⌘H.
  await page.keyboard.press('Control+Shift+H');
  await expect.poll(() => drawn(page)).toEqual({ 'frus-yellow': 1 });
  await expect(said(page)).toHaveText('Highlighted in yellow.');
  const [yellow] = await listed(page);
  expect(yellow.selectedText).toBe(first);
  expect(await flatText(page, yellow.startOffset, yellow.endOffset)).toBe(first);
  // The selection went with it, and a second press makes nothing.
  await expect.poll(selection).toBe('');
  await page.keyboard.press('Control+Shift+H');
  await page.waitForTimeout(300);
  expect(await listed(page)).toHaveLength(1);

  // More words, then Alt+F10 to the bar, on Yellow; the arrows to Blue, and Return.
  for (let word = 0; word < 2; word++) await page.keyboard.press('Control+Shift+ArrowRight');
  await expect.poll(selection).not.toBe('');
  await page.keyboard.press('Alt+F10');
  const bar = page.getByRole('toolbar', { name: 'Selection' });
  await expect(bar.getByRole('button', { name: 'Highlight Yellow' })).toBeFocused();
  await axeCheck(page);
  await page.keyboard.press('ArrowRight');
  await page.keyboard.press('ArrowRight');
  await expect(bar.getByRole('button', { name: 'Highlight Blue' })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect.poll(() => drawn(page)).toEqual({ 'frus-yellow': 1, 'frus-blue': 1 });
  await expect(said(page)).toHaveText('Highlighted in blue.');
  await expect(bar).toBeHidden();

  // The Research rail's Highlights section, from the toolbar: the blue one recoloured to Pink.
  const toggle = page.getByRole('button', { name: 'Research' });
  await backTabTo(page, toggle);
  await page.keyboard.press('Enter');
  const rail = page.getByRole('complementary', { name: 'Research' });
  await expect(rail.getByRole('heading', { name: 'Research' })).toBeFocused();
  const section = rail.getByRole('button', { name: /^Highlights/ });
  await tabTo(page, section);
  await page.keyboard.press('Enter');
  await expect(section).toHaveAttribute('aria-expanded', 'true');
  // The Highlights section's rows: the Notes section above it has rows of its own.
  const rows = rail.locator('#research-highlights').getByRole('listitem');
  await expect(rows).toHaveCount(2);
  const blue = (await listed(page)).find((highlight) => highlight.colorTag === 'blue')!;
  const blueRow = rows.filter({ hasText: blue.selectedText.trim() });
  await tabTo(page, blueRow.getByRole('button', { name: 'Pink', exact: true }));
  await page.keyboard.press('Enter');
  await expect(blueRow.getByRole('button', { name: 'Pink', exact: true })).toHaveAttribute('aria-pressed', 'true');
  await expect.poll(() => drawn(page)).toEqual({ 'frus-yellow': 1, 'frus-pink': 1 });
  await axeCheck(page);

  // A reload keeps both, and the rail as it was left.
  await page.reload();
  await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();
  await expect.poll(() => drawn(page)).toEqual({ 'frus-yellow': 1, 'frus-pink': 1 });
  await expect(rows).toHaveCount(2);

  // Remove… asks, Cancel first; Remove removes, and focus goes on to the next row's Remove….
  const removes = rail.getByRole('button', { name: 'Remove…' });
  await tabTo(page, removes.first(), 60);
  await page.keyboard.press('Enter');
  const question = page.getByRole('alertdialog', { name: 'Remove Highlight' });
  await expect(question.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await axeCheck(page);
  // Escape is the question's Cancel, and leaves the rail open.
  await page.keyboard.press('Escape');
  await expect(question).toBeHidden();
  await expect(rail).toBeVisible();
  await expect(removes.first()).toBeFocused();
  await page.keyboard.press('Enter');
  await page.keyboard.press('Tab');
  await expect(question.getByRole('button', { name: 'Remove', exact: true })).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(rows).toHaveCount(1);
  await expect(said(page)).toHaveText('The highlight was removed.');
  await expect(removes.first()).toBeFocused();
  await page.keyboard.press('Enter');
  await page.keyboard.press('Tab');
  await page.keyboard.press('Enter');
  await expect(rows).toHaveCount(0);
  await expect(section).toBeFocused();
  await expect.poll(() => drawn(page)).toEqual({});
  expect(await listed(page)).toEqual([]);
});

// S36c: Firefox with caret browsing on puts its caret in the note that takes the focus, and its next Tab started again at the
// document's first link. Chromium, which CI runs, goes on from the focus, and has always.
test('goes on by Tab, and back, from a note a link has landed on', async ({ page }) => {
  const frame = page.frameLocator('iframe.reader-frame');
  const follow = async () => {
    await page.goto('doc/frus1961-63v06/d87');
    const link = frame.getByRole('link', { name: 'footnote 2, Document 56' });
    await expect(link).toBeVisible();
    await link.focus();
    await page.keyboard.press('Enter');
    await expect(frame.locator('#fnote-x-d56fn2')).toBeFocused();
  };
  await follow();
  await page.keyboard.press('Tab');
  await expect(frame.locator('#fnote-x-d56fn3').getByRole('link', { name: 'volume V' })).toBeFocused();
  await follow();
  await page.keyboard.press('Shift+Tab');
  await expect(frame.locator('#fnote-x-d56fn1').getByRole('link').last()).toBeFocused();
});

// S22e's follow-up, finding 5: on a server that keeps no user data the chord highlights nothing, so the frame leaves
// it to the browser, as the page around it does, where it took the key and posted a shortcut the page dropped. The
// page is told that the server keeps none, as such a server's /api/v1/me says, and tells the frame as it loads.
test('leaves the highlight chord to the browser in the frame on a server that keeps no user data', async ({ page }) => {
  await page.route(/\/api\/v1\/me$/, async (route) => {
    const response = await route.fetch();
    // Its headers but its length and encoding, which the changed body, sent plain, no longer has.
    const headers = Object.fromEntries(
      Object.entries(response.headers()).filter(([name]) => !['content-length', 'content-encoding'].includes(name.toLowerCase())),
    );
    await route.fulfill({ status: response.status(), headers, json: { ...(await response.json()), userData: false } });
  });
  await page.goto(documentPath);
  const frame = page.frameLocator('iframe.reader-frame');
  await expect(frame.getByText(d1Text)).toBeVisible();
  const selection = () => frame.locator('body').evaluate(() => getSelection()?.toString() ?? '');
  // Whether the chord had been taken when it reached the frame's window, whose listener hears it after the host script's.
  await frame.locator('body').evaluate(() => {
    const seen = window as unknown as { chordTaken: boolean | null };
    seen.chordTaken = null;
    window.addEventListener('keydown', (event) => {
      if (event.key.toLowerCase() === 'h' && event.shiftKey) seen.chordTaken = event.defaultPrevented;
    });
  });
  const taken = () => frame.locator('body').evaluate(() => (window as unknown as { chordTaken: boolean | null }).chordTaken);
  // The page tells the frame once it has loaded, its images too, which the text's being shown does not wait for.
  await expect.poll(() => frame.locator('body').evaluate(() => document.readyState)).toBe('complete');

  await tabTo(page, frame.locator('p.body').getByRole('link', { name: 'Kennedy' }));
  await page.keyboard.press('ArrowRight');
  for (let word = 0; word < 3; word++) await page.keyboard.press('Control+Shift+ArrowRight');
  await expect.poll(selection).not.toBe('');
  await page.keyboard.press('Control+Shift+H');
  await expect.poll(taken).toBe(false);
  await page.waitForTimeout(300);
  expect(await selection()).not.toBe('');
  expect(await listed(page)).toEqual([]);
  await page.unroute(/\/api\/v1\/me$/);
});
