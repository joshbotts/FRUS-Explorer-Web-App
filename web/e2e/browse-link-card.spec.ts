// S9b's done-when (docs/PLAN.md): Playwright browses to a volume, opens a document, follows a link
// inside it and opens a person card, by keyboard alone, with no axe violations. Against the image,
// with the synthetic export imported and fixtures/tei mounted.
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { d1Text, d2Header, d2Text, khrushchev, v06Compilation, v06Title } from './expected';
import { expect, test, textIn } from './fixtures';
import { tabTo } from './keyboard';

test('browses to a volume, opens a document, follows a link in it and opens a person card, by keyboard alone', async ({ page }) => {
  await page.goto('./');
  await expect(page).toHaveURL(/\/browse$/);
  const heading = page.getByRole('heading', { level: 1 });

  // The skip link comes first, and leads past the header.
  await page.keyboard.press('Tab');
  const skip = page.getByRole('link', { name: 'Skip to content' });
  await expect(skip).toBeFocused();
  await expect(skip).toBeInViewport();
  await page.keyboard.press('Enter');
  await expect(page.getByRole('main')).toBeFocused();

  // The catalogue: narrow it to the volume, then open it.
  await tabTo(page, page.getByRole('searchbox', { name: 'Title or volume number' }));
  await page.keyboard.type('Kennedy-Khrushchev');
  const volumes = page.getByRole('list', { name: 'All Volumes' });
  await expect(volumes.getByRole('listitem')).toHaveCount(1);
  await expect(page.getByRole('status').filter({ hasText: 'Showing' })).toHaveText('Showing 1 of 553 volumes');
  await axeCheck(page);
  await tabTo(page, volumes.getByRole('link', { name: v06Title }));
  await page.keyboard.press('Enter');

  // The volume: its sections, from its TEI, counted against the index.
  await expect(page).toHaveURL(/\/browse\/frus1961-63v06$/);
  await expect(heading).toHaveText(v06Title);
  await expect(heading).toBeFocused();
  await expect(textIn(page, '2 of 120 documents indexed on this server').first()).toBeVisible();
  await axeCheck(page);
  await tabTo(page, page.getByRole('link', { name: v06Compilation }));
  await page.keyboard.press('Enter');

  // The section: its documents in order, the index's two named by it.
  await expect(page).toHaveURL(/\/browse\/frus1961-63v06\/comp1$/);
  await expect(heading).toHaveText(v06Compilation);
  await expect(heading).toBeFocused();
  await expect(page.getByRole('heading', { name: 'Documents (120)' })).toBeVisible();
  await axeCheck(page);
  await tabTo(page, page.getByRole('link', { name: d2Header }));
  await page.keyboard.press('Enter');

  // The reader: d2, whose footnote names Document 1.
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d2$/);
  await expect(heading).toHaveText(d2Header);
  await expect(heading).toBeFocused();
  const frame = page.frameLocator('iframe.reader-frame');
  await expect(frame.getByText(d2Text)).toBeVisible();
  await axeCheck(page);

  // Follow the link: Enter on it in the frame, and the reader goes forward to d1.
  await tabTo(page, frame.getByRole('link', { name: 'Document 1' }));
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d1$/);
  await expect(heading).toHaveText('1. Telegram From the Embassy in the Soviet Union');
  await expect(heading).toBeFocused();
  await expect(frame.getByText(d1Text)).toBeVisible();

  // Open the person card from d1's heading.
  const link = frame.locator('a[href="frusexplorer://person/p_KNS2"]');
  await tabTo(page, link);
  await page.keyboard.press('Enter');
  const card = page.getByRole('dialog', { name: khrushchev.name });
  await expect(card).toBeVisible();
  await expect(card).toContainText(khrushchev.description);
  // The synthetic export's rollup counts Khrushchev's two documents.
  await expect(card.getByRole('heading', { name: 'In Indexed Documents' })).toBeVisible();
  await expect(card).toContainText('Mentioned in 2 indexed documents');
  await expect(card.getByRole('heading', { name: khrushchev.name })).toBeFocused();
  await axeCheck(page);

  // Escape closes it, and focus is back on the link it came from.
  await page.keyboard.press('Escape');
  await expect(card).toHaveCount(0);
  await expect(link).toBeFocused();

  // Back returns to d2, the document the link was in, with its own text; the next Back leaves the
  // reader, since following a link added one entry to the history and the frame none.
  await page.goBack();
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d2$/);
  await expect(heading).toHaveText(d2Header);
  await expect(frame.getByText(d2Text)).toBeVisible();
  await page.goBack();
  await expect(page).toHaveURL(/\/browse\/frus1961-63v06\/comp1$/);
});

test('a page link goes forward to the document on its page, and one nothing opens to the volume’s page, which says why', async ({ page }) => {
  // No fixture document links a page of its own volume, so the frame posts the link the kit writes
  // for one, as its host script posts a link: page 2 of frus1961-63v06, which d2 begins.
  await page.goto('doc/frus1961-63v06/d1');
  await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();
  const post = async (documentId: string, href: string) => {
    const reader = page.frames().find((frame) => frame.url().includes(`/documents/${documentId}/html`));
    await reader!.evaluate((link) => window.parent.postMessage({ source: 'frus-reader', kind: 'link', detail: { href: link } }, '*'), href);
  };
  await post('d1', 'frusexplorer://doc/%23pg_2');
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d2$/);
  await expect(page.frameLocator('iframe.reader-frame').getByText(d2Text)).toBeVisible();

  // Page 313, on which neither the synthetic export's index nor the bundled page map names a document or a
  // division, so the kit's PageLink sends the link to the volume's page in Browse (FRUS-Explorer#2075), which
  // says so above the volume's details, in the app's words, and offers the page on history.state.gov, which the
  // server's copy of the volume prints (#2107).
  await post('d2', 'frusexplorer://doc/%23pg_313');
  await expect(page).toHaveURL(/\/browse\/frus1961-63v06$/);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText(v06Title);
  await expect(
    textIn(
      page,
      'You followed a link to page 313 of this volume. No document or section that the app can open is printed on that page, so the volume’s contents are shown instead.',
    ),
  ).toBeVisible();
  await expect(page.getByRole('link', { name: 'Open Page 313 on history.state.gov' })).toHaveAttribute(
    'href',
    'https://history.state.gov/historicaldocuments/frus1961-63v06/pg_313',
  );
  await axeCheck(page);
  // Back returns to the document the link was in.
  await page.goBack();
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d2$/);
});

/** The id of the note's entry the app's footnote landing last brought the reader to, in the frame showing `documentId`. */
async function revealedFootnote(page: Page, documentId: string): Promise<string | null | undefined> {
  const reader = page.frames().find((frame) => frame.url().includes(`/documents/${documentId}/html`));
  return reader?.evaluate(() => (window as { FRUSRevealedFootnote?: string | null }).FRUSRevealedFootnote);
}

test('a note in another document lands in its list of footnotes, and a volume not on the server says so', async ({ page }) => {
  await page.goto('doc/frus1961-63v06/d21');
  const frame = page.frameLocator('iframe.reader-frame');
  await frame.getByRole('link', { name: /footnote 2, Document/ }).click();
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d16\?note=fnote-x-d16fn2$/);
  await expect(page.locator('iframe.reader-frame')).toHaveAttribute('src', /#fnote-x-d16fn2$/);
  // The app's own landing script brings the reader to the note's entry and washes it for 2.4 seconds.
  const note = frame.locator('#fnote-x-d16fn2');
  await expect(note).toHaveClass(/\bfn-arrived\b/);
  await expect.poll(() => revealedFootnote(page, 'd16')).toBe('fnote-x-d16fn2');
  // The note is in view and has focus, so the next Tab continues from it.
  await expect(note).toBeInViewport();
  await expect(note).toBeFocused();
  await axeCheck(page);
  await expect(note).not.toHaveClass(/\bfn-arrived\b/);

  await page.goto('doc/frus1961-63v06/d7');
  await page.frameLocator('iframe.reader-frame').getByRole('link', { name: 'Document 28' }).click();
  const notice = page.getByRole('status').filter({ hasText: 'isn’t on this server' });
  await expect(notice).toContainText('Volume V');
  await expect(notice.getByRole('link', { name: 'Open on history.state.gov' })).toHaveAttribute(
    'href',
    'https://history.state.gov/historicaldocuments/frus1961-63v05/d28',
  );
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d7$/);
});

test('a note in the same document is landed on in place, by the app’s own script', async ({ page }) => {
  // No fixture document links a note of its own, so the frame posts the link the kit writes for one,
  // as its host script posts a link: d2's first numbered note.
  await page.goto('doc/frus1961-63v06/d2');
  const frame = page.frameLocator('iframe.reader-frame');
  await expect(frame.getByText(d2Text)).toBeVisible();
  const reader = page.frames().find((candidate) => candidate.url().includes('/documents/d2/html'));
  const entries = await page.evaluate(() => window.history.length);
  await reader!.evaluate(() =>
    window.parent.postMessage({ source: 'frus-reader', kind: 'link', detail: { href: 'frusexplorer://doc/%23d2fn1' } }, '*'),
  );
  const note = frame.locator('#fnote-x-d2fn1');
  await expect(note).toHaveClass(/\bfn-arrived\b/);
  await expect.poll(() => revealedFootnote(page, 'd2')).toBe('fnote-x-d2fn1');
  await expect(note).toBeInViewport();
  await expect(note).toBeFocused();
  // Shown in place, as the app shows it: the reader stays where it was, with no entry in the history.
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d2$/);
  expect(await page.evaluate(() => window.history.length)).toBe(entries);
});

test('a page opened at a note leaves focus on the control that changes its text size, reading width or appearance, and lands again on Back and Forward', async ({ page }) => {
  await page.goto('doc/frus1961-63v06/d21');
  const frame = page.frameLocator('iframe.reader-frame');
  await frame.getByRole('link', { name: /footnote 2, Document/ }).click();
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d16\?note=fnote-x-d16fn2$/);
  const note = frame.locator('#fnote-x-d16fn2');
  await expect(note).toBeFocused();
  // Each new page loads in a new frame. Counted at the document, its load event is seen before the
  // frame's own handler runs in the same dispatch, so once the count moves the handler has run.
  await page.evaluate(() => {
    const counted = window as { readerFrameLoads?: number };
    counted.readerFrameLoads = 0;
    document.addEventListener(
      'load',
      (event) => {
        if (event.target instanceof HTMLIFrameElement) counted.readerFrameLoads = (counted.readerFrameLoads ?? 0) + 1;
      },
      true,
    );
  });
  const loads = () => page.evaluate(() => (window as { readerFrameLoads?: number }).readerFrameLoads);

  // Another text size loads the page again: focus stays on the control, as WCAG 3.2.2 asks, and the
  // frame's URL fragment keeps the note in view.
  const size = page.getByRole('combobox', { name: 'Text Size' });
  await size.focus();
  await page.keyboard.press('ArrowDown');
  await expect(size).toHaveValue('large');
  await expect(page.locator('iframe.reader-frame')).toHaveAttribute('src', /textSize=large&readingWidth=standard#fnote-x-d16fn2$/);
  await expect.poll(loads).toBe(1);
  await expect(size).toBeFocused();
  await expect(note).toBeInViewport();
  // The app's landing did not run again in the new page.
  expect(await revealedFootnote(page, 'd16')).toBeUndefined();

  // So does another Reading Width, beside it.
  const width = page.getByRole('combobox', { name: 'Reading Width' });
  await width.focus();
  await page.keyboard.press('ArrowDown');
  await expect(width).toHaveValue('wide');
  await expect(page.locator('iframe.reader-frame')).toHaveAttribute('src', /readingWidth=wide#fnote-x-d16fn2$/);
  await expect.poll(loads).toBe(2);
  await expect(width).toBeFocused();
  await expect(note).toBeInViewport();
  expect(await revealedFootnote(page, 'd16')).toBeUndefined();

  // So does another appearance, chosen in the header: Light first, which loads nothing new, then Dark.
  const appearance = page.getByRole('combobox', { name: 'Appearance' });
  await appearance.focus();
  await page.keyboard.press('ArrowDown');
  await page.keyboard.press('ArrowDown');
  await expect(appearance).toHaveValue('dark');
  await expect(page.locator('iframe.reader-frame')).toHaveAttribute('src', /colorScheme=dark/);
  await expect.poll(loads).toBe(3);
  await expect(appearance).toBeFocused();

  // Back and Forward arrive at the note again, so it is landed on, and takes focus, as a link lands on it.
  await page.goBack();
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d21$/);
  await page.goForward();
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/d16\?note=fnote-x-d16fn2$/);
  await expect(note).toBeFocused();
  await expect.poll(() => revealedFootnote(page, 'd16')).toBe('fnote-x-d16fn2');
});

test('a reference to a whole volume opens the volume in Browse, and one outside the catalogue says so', async ({ page }) => {
  // "volume V" in d7 names Volume V as a whole: the catalogue holds it, though this server has neither its TEI nor its index.
  await page.goto('doc/frus1961-63v06/d7');
  await page.frameLocator('iframe.reader-frame').getByRole('link', { name: 'volume V', exact: true }).first().click();
  await expect(page).toHaveURL(/\/browse\/frus1961-63v05$/);
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Volume V, Soviet Union');

  // The preface names the microfiche supplement to volumes XIII–XV, which the catalogue does not hold.
  await page.goto('doc/frus1961-63v06/preface');
  await page.frameLocator('iframe.reader-frame').getByRole('link', { name: /microfiche supplement/ }).click();
  const notice = page.getByRole('status').filter({ hasText: 'isn’t part of this collection' });
  await expect(notice).toBeVisible();
  // The app opens the volume's page on history.state.gov, so the notice offers it.
  await expect(notice.getByRole('link', { name: 'Open on history.state.gov' })).toHaveAttribute(
    'href',
    'https://history.state.gov/historicaldocuments/frus1961-63v13-15mSupp',
  );
  await expect(page).toHaveURL(/\/doc\/frus1961-63v06\/preface$/);
  await axeCheck(page);
});

test('nothing on the page fails axe, the reader’s frame included: Search, the reader, Cite, its narrow sheet and a card, and Browse and the reader in dark', async ({ page }) => {
  await page.goto('search?keywords=treaties');
  await expect(page.getByRole('list', { name: 'Results' }).getByRole('listitem')).toHaveCount(2);
  await axeCheck(page);

  await page.goto('doc/frus1961-63v06/d1?rail=cite');
  await expect(page.getByRole('complementary', { name: 'Cite' }).locator('.citation')).toBeVisible();
  await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();
  await axeCheck(page);

  // Below 900 px the rail is a sheet over the toolbar and the text, which are set aside while it is open.
  await page.setViewportSize({ width: 800, height: 900 });
  await expect(page.locator('.reader-body')).toHaveAttribute('inert', '');
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(page.getByRole('complementary', { name: 'Cite' })).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'Cite' })).toBeFocused();
  await expect(page.locator('.reader-body')).not.toHaveAttribute('inert', '');

  await page.setViewportSize({ width: 1280, height: 900 });
  await page.emulateMedia({ colorScheme: 'dark' });
  await page.goto('doc/frus1961-63v06/d1');
  await expect(page.locator('iframe.reader-frame')).toHaveAttribute('src', /colorScheme=dark/);
  await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();
  await axeCheck(page);
  const card = page.getByRole('dialog', { name: khrushchev.name });
  await page.frameLocator('iframe.reader-frame').locator('a[href="frusexplorer://person/p_KNS2"]').click();
  await expect(card).toBeVisible();
  await axeCheck(page);
  await card.getByRole('button', { name: 'Done' }).click();
  for (const screen of ['browse', 'browse/frus1961-63v06', 'browse/frus1961-63v06/comp1']) {
    await page.goto(screen);
    await expect(page.getByRole('heading', { level: 1 })).not.toHaveAttribute('data-loading', 'true');
    await expect(page.getByRole('status').or(page.getByRole('heading', { level: 2 })).first()).toBeVisible();
    await axeCheck(page);
  }
});
