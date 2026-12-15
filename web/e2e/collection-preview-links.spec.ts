// S33g's done-when (docs/PLAN.md): Playwright follows both kinds of link in a collection's live preview, on
// Chromium with no axe violations, at the root and under the path as the suite runs. A contents row and a
// cross-reference into the collection each scroll the frame to its place by pointer, and a contents row by
// keyboard, the editor staying where it is and the history as it was; a cross-reference outside it, a page on
// history.state.gov, opens a new tab at its address, the frame staying on its page; a note block's mailto
// address goes to a new tab too, as the app's preview opens it outside; a link of any other kind, as a note
// imported from the Mac may hold, is never followed; and after a change the frame holds the page built again,
// and Back still leaves the editor. The site is routed to a stand-in, so the test reaches no network, and
// Chromium opens no tab for a mailto address, so the frame's `window.open` is read for it. The test deletes the
// collection it made.
import type { Frame, Locator, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, test } from './fixtures';
import { getJSON, run, send } from './notes';

interface Edit {
  collection: { id: string };
  entryIds: string[];
}

const volume = 'frus1961-63v06';
const name = 'Letters on Berlin';
// d24's first note cites d23, in the collection, and its second d22, which is not.
const inside = '#doc-frus1961-63v06-d23';
const outside = 'https://history.state.gov/historicaldocuments/frus1961-63v06/d22';
const mail = 'mailto:researcher@example.com';
const listed = async (page: Page) => (await getJSON<{ items: { id: string }[] }>(page, 'api/v1/me/collections')).items;

// The collections there before each test, which it leaves.
let collectionsBefore = new Set<string>();
test.beforeEach(async ({ page }) => {
  await page.goto('collections');
  collectionsBefore = new Set((await listed(page)).map((item) => item.id));
});
test.afterEach(async ({ page }) => {
  // From the Collections list, not the editor, whose preview would ask for the collection deleted under it.
  await page.goto('collections');
  for (const item of await listed(page)) if (!collectionsBefore.has(item.id)) await send(page, 'DELETE', `api/v1/me/collections/${item.id}`);
});

/** Where the editor stands and how long its history is, which a link followed in the preview leaves as they were. */
const editorPlace = (page: Page) => page.evaluate(() => ({ address: location.href, scrolled: window.scrollY, entries: history.length }));

/** How far the element `id` is from the top of the frame's view, in whole pixels (0, never -0, for a fraction either side). */
const fromTop = (frame: Frame, id: string) => frame.evaluate((id) => Math.round(document.getElementById(id)?.getBoundingClientRect().top ?? NaN) + 0, id);

/**
 * Follows `link` in the preview by pointer, once it is in view, waits until it has `arrived`, and holds the editor
 * and its history to where they were.
 */
async function follow(page: Page, link: Locator, arrived: () => Promise<unknown>): Promise<void> {
  await link.scrollIntoViewIfNeeded();
  const before = await editorPlace(page);
  await link.click();
  await arrived();
  expect(await editorPlace(page)).toEqual(before);
}

test('follows a link into the collection in place and one outside it in a new tab, by pointer and by keyboard', async ({ page }) => {
  const made = (await send(page, 'POST', 'api/v1/me/collections', { name })) as { id: string };
  const id = made.id;
  await send(page, 'POST', `api/v1/me/collections/${id}/documents`, {
    documents: ['d23', 'd24', 'd25'].map((documentId) => ({ volumeId: volume, documentId })),
  });
  // A note block after the documents, whose words lead to an address to write to.
  const block = (await send(page, 'POST', `api/v1/me/collections/${id}/blocks`, { kind: 'prose' })) as Edit;
  await send(page, 'PATCH', `api/v1/me/collections/${id}/entries/${block.entryIds[0]}`, {
    text: 'Write to the researcher.',
    runs: [run('Write to '), run('the researcher', { linkURL: mail }), run('.')],
  });
  // history.state.gov's stand-in, for the tab a link outside the collection opens.
  await page.context().route('https://history.state.gov/**', (route) =>
    route.fulfill({ contentType: 'text/html', body: '<!doctype html><html lang="en"><title>Stand-in</title><p>history.state.gov</p></html>' }),
  );

  await page.goto('collections');
  await page.getByRole('link', { name }).click();
  await expect(page).toHaveURL(new RegExp(`/collections/${id}$`, 'i'));
  const view = page.frameLocator('iframe.preview-frame');
  await expect(view.locator('header h1')).toHaveText(name);
  const frame = await (await page.locator('iframe.preview-frame').elementHandle())?.contentFrame();
  if (!frame) throw new Error('the preview has no frame');
  // The editor's page scrolls, so a link that moved it would show.
  expect(await page.evaluate(() => document.documentElement.scrollHeight > innerHeight)).toBe(true);
  await axeCheck(page);

  // A contents row: the frame at its document, in the frame's own entry in the history.
  await follow(page, view.locator('li.toc-document a[href="#doc-frus1961-63v06-d24"]'), () =>
    expect.poll(() => fromTop(frame, 'doc-frus1961-63v06-d24')).toBe(0),
  );
  expect(new URL(frame.url()).hash).toBe('#doc-frus1961-63v06-d24');

  // A cross-reference into the collection, from d24's notes: the frame at d23.
  await follow(page, view.locator(`#doc-frus1961-63v06-d24 .fn-list a.cross-ref[href="${inside}"]`), () =>
    expect.poll(() => fromTop(frame, 'doc-frus1961-63v06-d23')).toBe(0),
  );
  expect(new URL(frame.url()).hash).toBe(inside);

  // By keyboard: Enter on a contents row, and Tab goes on from its document, not from the contents.
  const row = view.locator('li.toc-document a[href="#doc-frus1961-63v06-d25"]');
  await row.focus();
  const before = await editorPlace(page);
  await page.keyboard.press('Enter');
  await expect.poll(() => fromTop(frame, 'doc-frus1961-63v06-d25')).toBe(0);
  expect(await editorPlace(page)).toEqual(before);
  await page.keyboard.press('Tab');
  await expect.poll(() => frame.evaluate(() => document.activeElement?.closest('section[id^="doc-"]')?.id)).toBe('doc-frus1961-63v06-d25');

  // A cross-reference outside the collection: a new tab at its address, the frame where it was.
  const opening = page.context().waitForEvent('page');
  await follow(page, view.locator(`#doc-frus1961-63v06-d24 .fn-list a.cross-ref[href="${outside}"]`), () => opening);
  const tab = await opening;
  await expect(tab).toHaveURL(outside);
  await tab.close();
  await expect(view.locator('header h1')).toHaveText(name);
  expect(new URL(frame.url()).pathname).toMatch(new RegExp(`/api/v1/me/collections/${id}/preview$`, 'i'));

  // A note's mailto address: handed to a new tab, as the app's preview hands it to the system. Chromium opens
  // no tab for one, so the frame's window.open says where it was sent.
  await frame.evaluate(() => {
    const opened: unknown[][] = [];
    Object.assign(window, { opened });
    window.open = (...given: unknown[]) => {
      opened.push(given);
      return null;
    };
  });
  await follow(page, view.locator(`.prose-block a[href="${mail}"]`), () =>
    expect.poll(() => frame.evaluate(() => (window as unknown as { opened: unknown[][] }).opened)).toEqual([[mail, '_blank', 'noopener,noreferrer']]),
  );
  await axeCheck(page);

  // Links of other kinds, put in the page as a note block imported from the Mac may hold them: an address with no
  // scheme, which would resolve against the server's, and one with another scheme. Neither is followed, by the first
  // button or the middle one: no tab, the frame where it was, and the editor and its history as they were.
  await frame.evaluate(() => {
    for (const [href, text] of [['www.state.gov', 'An address with no scheme'], ['frusexplorer://document/frus1961-63v06/d22', 'Another scheme']]) {
      const link = document.createElement('a');
      link.setAttribute('href', href);
      link.textContent = text;
      document.body.append(' ', link);
    }
  });
  const tabs: string[] = [];
  page.context().on('page', (opened) => tabs.push(opened.url()));
  await view.getByRole('link', { name: 'Another scheme', exact: true }).scrollIntoViewIfNeeded();
  const where = frame.url();
  const still = await editorPlace(page);
  for (const text of ['An address with no scheme', 'Another scheme']) {
    const link = view.getByRole('link', { name: text, exact: true });
    await link.click();
    await link.click({ button: 'middle' });
  }
  await frame.evaluate(() => new Promise((done) => setTimeout(done, 500)));
  expect(tabs).toEqual([]);
  expect(frame.url()).toBe(where);
  expect(await editorPlace(page)).toEqual(still);
  expect(await frame.evaluate(() => (window as unknown as { opened: unknown[][] }).opened)).toHaveLength(1);

  // A change after links were followed: the frame holds the page built again, in the frame's own place in the
  // history, so Back leaves the editor.
  await page.getByRole('button', { name: 'Collection settings' }).click();
  const settings = page.getByRole('dialog', { name: 'Collection settings' });
  await settings.getByRole('textbox', { name: 'Collection name' }).fill(`${name}, renamed`);
  await settings.getByRole('button', { name: 'Done' }).click();
  await expect(view.locator('header h1')).toHaveText(`${name}, renamed`);
  expect(new URL(frame.url()).hash).toBe('');
  await page.goBack();
  await expect(page).toHaveURL(/\/collections$/);
});
