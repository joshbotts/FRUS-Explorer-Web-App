// A browser that two people use in turn (S39a's follow-up), which sends one session from each of its tabs, for the specs of a
// server with accounts (spaces.spec.ts) and of one behind a proxy that signs people in (sign-in.spec.ts). One of them has left a
// page open in a tab, and the other signs in in the next: the first page saves nothing as theirs and shows none of their
// records, keeps what was written on it, and says so; and the browser loads it anew for them, with nothing of the last reader's,
// whose last search and document are no search or visit of theirs.
import type { Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, textIn } from './fixtures';
import { saidInDialog } from './keyboard';
import { getJSON, notes, send, settle } from './notes';

/**
 * What each of them is called, and how the browser comes to be signed in as them, in any of its tabs: once whoever was there has
 * signed out, or `over` them, who hasn't, as through a proxy or on a sign-in page left open in the tab.
 */
export interface Person {
  name: string;
  signIn: (tab: Page) => Promise<void>;
  signInOver: (tab: Page) => Promise<void>;
}

const refused = 'Someone else has signed in at this browser since this page was opened.';
const citation = 'FRUS, 1961–1963, vol. VI, doc. 1';

/** Has every list on `page` be out of date, by its own clock, so that it is read again as its reader comes back. */
const laterOn = (page: Page) =>
  page.evaluate(() => {
    const now = Date.now.bind(Date);
    Date.now = () => now() + 600_000;
  });

/** Someone comes back to `page`'s window from another, or to its tab: Playwright's are always in front. */
export const comeBack = (page: Page) =>
  page.evaluate(() => {
    window.dispatchEvent(new Event('focus'));
    document.dispatchEvent(new Event('visibilitychange', { bubbles: true }));
  });

/** `page` is `first`'s, who is signed in, and stays open as `second` signs in at the same browser. */
export async function keepsAPageToItsReader(page: Page, first: Person, second: Person): Promise<void> {
  const signedInAs = (name: string) => textIn(page.getByRole('banner'), `Signed in as ${name}`);
  const notice = (name: string) => page.getByRole('alert').filter({ hasText: `Someone else has signed in at this browser since ${name} opened this page.` });
  const said = async (tab: Page) => (await notes(tab)).map((note) => note.bodyText).sort();
  // A tag of each one's own, which the other is never to see.
  const run = crypto.randomUUID().slice(0, 8);
  const tag = (name: string) => `Kept by ${name}, ${run}`;
  const makeTag = async (tab: Page, name: string) => ((await send(tab, 'POST', 'api/v1/me/tags', { name: tag(name) })) as { id: string }).id;
  /**
   * `person` signs in in the other tab over whoever is there. As one session has ended and the next is yet to reach the browser no
   * one is signed in, and a page that asks just then is told so and loads itself anew for them: this one asks once they are there.
   */
  const signsInOver = async (person: Person) => {
    let there = () => {};
    const isThere = new Promise<void>((done) => (there = done));
    await page.route(/\/api\/v1\/(?:auth\/session|me)$/, async (route) => {
      await isThere;
      await route.continue();
    });
    await person.signInOver(other);
    there();
    await page.unrouteAll({ behavior: 'wait' });
  };
  const shows = (name: string) => expect(textIn(page.locator('main'), tag(name))).toBeVisible();
  const showsNothingOf = (name: string) => expect(textIn(page.locator('body'), tag(name))).toHaveCount(0);

  const other = await page.context().newPage();
  const firsts = await makeTag(page, first.name);
  const note = (await send(page, 'POST', 'api/v1/me/volumes/frus1961-63v06/documents/d1/notes', {
    ...{ bodyText: `Kept by ${first.name} before.`, runs: null, userTagIds: [], projectIds: [], selectedSummaryIds: [] },
  })) as { id: string };
  try {
    // A file of the reader's own, which the browser asks for by itself.
    await page.goto('settings/data');
    const file = page.getByRole('link', { name: /^Export Notes as Markdown/ });
    const [saving] = await Promise.all([page.waitForEvent('download'), file.click()]);
    expect(saving.suggestedFilename()).toBe('FRUSResearchNotes.zip');
    const downloads: string[] = [];
    page.on('download', (download) => downloads.push(download.suggestedFilename()));

    // A note half written, as the second person signs in in the other tab.
    await page.goto('doc/frus1961-63v06/d1?rail=research');
    await page.getByRole('button', { name: 'Add Note', exact: true }).click();
    const editor = page.getByRole('dialog');
    const body = editor.getByRole('textbox', { name: 'Research note body' });
    await body.click();
    await settle(page);
    await page.keyboard.type(`What ${first.name} wrote since.`);
    const before = await said(page);
    await second.signIn(other);
    const seconds = await makeTag(other, second.name);
    const theirs = await said(other);
    await editor.getByRole('button', { name: 'Save' }).click();
    await expect(textIn(editor, refused)).toBeVisible();
    await expect(saidInDialog(page)).toContainText(`since ${first.name} opened this page`);
    await expect(body).toHaveText(`What ${first.name} wrote since.`);
    expect(await said(other)).toEqual(theirs);

    // The page under the editor says it, and names no one as signed in; and a link opens a page the browser loads.
    await editor.getByRole('button', { name: 'Discard' }).click();
    await page.getByRole('alertdialog').getByRole('button', { name: 'Discard Changes' }).click();
    await expect(notice(first.name)).toBeVisible();
    await expect(textIn(page.getByRole('banner'), /^Signed in as/)).toHaveCount(0);
    await axeCheck(page);
    await page.evaluate(() => Object.assign(window, { stillThere: true }));
    await page.getByRole('banner').getByRole('link', { name: 'Settings' }).click();
    await expect(signedInAs(second.name)).toBeVisible();
    expect(await page.evaluate(() => 'stillThere' in window)).toBe(false);
    await shows(second.name);
    await showsNothingOf(first.name);
    await expect(page.getByRole('heading', { level: 1, name: 'Tags' })).toBeFocused();

    // It is the second person's page now, and the first signs in again in the other tab. Whoever comes back to it is told, their
    // list as it was read; and it goes on once the second is the one signed in.
    await signsInOver(first);
    expect(await said(other)).toEqual(before);
    await laterOn(page);
    await comeBack(page);
    await expect(notice(second.name)).toBeVisible();
    await shows(second.name);
    await showsNothingOf(first.name);
    await signsInOver(second);
    await comeBack(page);
    await expect(notice(second.name)).toHaveCount(0);
    await expect(signedInAs(second.name)).toBeVisible();
    await send(other, 'DELETE', `api/v1/me/tags/${seconds}`);

    // At a press it is the first's again; whose file it saves no one else.
    await signsInOver(first);
    await comeBack(page);
    await notice(second.name).getByRole('button', { name: 'Reload Page' }).click();
    await expect(signedInAs(first.name)).toBeVisible();
    await shows(first.name);
    await expect(page.getByRole('heading', { level: 1, name: 'Tags' })).toBeFocused();
    await page.goto('settings/data');
    await expect(file).toBeVisible();
    await signsInOver(second);
    await file.click();
    await expect(textIn(page.locator('main'), refused)).toBeVisible();
    expect(downloads).toEqual([]);
  } finally {
    await first.signIn(other);
    await send(other, 'DELETE', `api/v1/me/tags/${firsts}`);
    await send(other, 'DELETE', `api/v1/me/notes/${note.id}`);
    await other.close();
  }
}

/**
 * `tab` is `first`'s, who is signed in, and `second` signs in on it: nothing that `first` typed in it is there, nor does a page
 * the browser loads show it for a moment; and the search or the document it was left at, which its address opens again, isn't in
 * their history.
 */
export async function keepsNothingInTheTab(tab: Page, first: Person, second: Person): Promise<void> {
  const form = tab.getByRole('textbox', { name: 'Citation Text' });
  await tab.goto('lookup');
  await form.fill(citation);
  // Theirs still, at a reload.
  await tab.reload();
  await expect(textIn(tab.getByRole('banner'), `Signed in as ${first.name}`)).toBeVisible();
  await expect(form).toHaveValue(citation);
  // Told as it is seen, and not kept in the tab, which the app clears.
  const seen: string[] = [];
  await tab.exposeFunction('sawTheirs', (address: string) => void seen.push(address));
  await tab.addInitScript((words) => {
    const look = () => {
      const fields = [...document.querySelectorAll<HTMLInputElement | HTMLTextAreaElement>('input, textarea')];
      if (fields.some((field) => field.value.includes(words))) (window as unknown as { sawTheirs: (address: string) => void }).sawTheirs(location.href);
    };
    new MutationObserver(look).observe(document, { childList: true, subtree: true, attributes: true });
  }, citation);
  await second.signIn(tab);
  await expect(form).toHaveValue('');
  await tab.reload();
  await expect(form).toHaveValue('');
  expect(seen).toEqual([]);
  expect((await getJSON<{ userId: string }>(tab, 'api/v1/me')).userId).toBe(second.name);

  // Words of each one's own, which find nothing, and are kept in the history of whoever searches for them.
  const run = crypto.randomUUID().slice(0, 8);
  const word = (name: string) => `${name}s${run}`;
  const searched = async () =>
    (await getJSON<{ searches: { queryText: string }[] }>(tab, 'api/v1/me/history')).searches.map((search) => search.queryText).filter((query) => query.includes(run));
  await first.signIn(tab);
  await tab.goto(`search?keywords=${word(first.name)}`);
  await expect.poll(searched).toEqual([word(first.name)]);
  await second.signIn(tab);
  const box = tab.getByRole('searchbox', { name: 'Search the documents' });
  await expect(box).toHaveValue(word(first.name));
  await expect(tab.getByRole('heading', { name: 'No Results' })).toBeVisible();
  await box.fill(word(second.name));
  await box.press('Enter');
  // One is recorded after another.
  await expect.poll(searched).toEqual([word(second.name)]);

  // What each of them opens from here on.
  const visits = async () => (await getJSON<{ documents: { id: string; documentId: string }[] }>(tab, 'api/v1/me/history')).documents;
  const opened = async (before: { id: string }[]) => (await visits()).filter((visit) => !before.some(({ id }) => id === visit.id)).map((visit) => visit.documentId);
  const seconds = await visits();
  await first.signIn(tab);
  const firsts = await visits();
  await tab.goto('doc/frus1961-63v06/d1');
  await expect.poll(() => opened(firsts)).toEqual(['d1']);
  await second.signIn(tab);
  // With the Research rail or without it, as each last had it.
  await expect(tab).toHaveURL(/\/doc\/frus1961-63v06\/d1(\?|$)/);
  const next = tab.getByRole('link', { name: 'Next', exact: true });
  await expect(next).toBeVisible();
  await next.click();
  await expect(tab).toHaveURL(/\/doc\/frus1961-63v06\/d2(\?|$)/);
  await expect.poll(() => opened(seconds)).toEqual(['d2']);
}
