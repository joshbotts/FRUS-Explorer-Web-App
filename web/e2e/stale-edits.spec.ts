// S38d's done-when (docs/PLAN.md): one person in two browsers changes one note, one collection's settings and one
// collection's order, and loses nothing. The first browser's change is made; the second's, from the version its page read
// before the first, is refused, the page saying the reader changed it in another window and when, keeping what was
// written, and showing what is there now; and its next save, made from what it has now been shown, is made. On Chromium
// with no axe violations, and with no console error in either browser but the refusals' own. Against the image, which
// each test leaves with no notes and none of its collections.
import type { Browser, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { expect, test, textIn } from './fixtures';
import { getJSON, removeNotesAndSummaries, send, settle } from './notes';

const d1Header = '1. Telegram From the Embassy in the Soviet Union';
const d2Header = '2. Memorandum of Conversation';

interface Stamp {
  number: number;
  changedAt: string | null;
}

interface Detail {
  id: string;
  subtitle?: string;
  note?: string;
  entries: { id: string; documentId: string }[];
  version: Stamp;
}

/** "at 3:04 PM on Dec 20, 2026", as the page writes a time in the suite's time zone. */
function when(iso: string): string {
  const date = new Date(iso);
  const time = new Intl.DateTimeFormat('en-US', { hour: 'numeric', minute: '2-digit', timeZone: 'UTC' }).format(date);
  const day = new Intl.DateTimeFormat('en-US', { month: 'short', day: 'numeric', year: 'numeric', timeZone: 'UTC' }).format(date);
  return `at ${time} on ${day}`;
}

/** The line a refused change shows, the reader's own in another window. */
const changedInAnotherWindow = (noun: string, at: string) =>
  `You changed this ${noun} in another window ${when(at)}, after this page read it, so this change wasn’t saved.`;

/**
 * The second browser: the same person, in a browser of their own, whose refused changes the console logs as errors of the
 * browser's own; any other console error or page error fails the test.
 */
async function secondBrowser(browser: Browser, baseURL: string | undefined) {
  const context = await browser.newContext({ baseURL, locale: 'en-US', timezoneId: 'UTC', colorScheme: 'light', viewport: { width: 1280, height: 900 } });
  const page = await context.newPage();
  const problems: string[] = [];
  page.on('pageerror', (error) => problems.push(`page error: ${error.message}`));
  page.on('console', (message) => {
    if (message.type() === 'error' && !/status of 409/.test(message.text())) problems.push(`console: ${message.text()}`);
  });
  return { context, page, problems };
}

let collectionsBefore = new Set<string>();
const listed = async (page: Page) => (await getJSON<{ items: { id: string }[] }>(page, 'api/v1/me/collections')).items;
test.beforeEach(async ({ page }) => {
  await page.goto('research/notes');
  collectionsBefore = new Set((await listed(page)).map((item) => item.id));
});
test.afterEach(async ({ page }) => {
  await page.goto('research/notes');
  for (const item of await listed(page)) if (!collectionsBefore.has(item.id)) await send(page, 'DELETE', `api/v1/me/collections/${item.id}`);
  await removeNotesAndSummaries(page);
});

test('keeps a note’s text written from before another window’s save, shows the note as it is now, and saves it at the next Save', async ({
  page,
  browser,
  baseURL,
}) => {
  const made = (await send(page, 'POST', 'api/v1/me/volumes/frus1961-63v06/documents/d1/notes', {
    bodyText: 'The first draft.',
    runs: null,
    userTagIds: [],
    projectIds: [],
    selectedSummaryIds: [],
  })) as { id: string };
  const second = await secondBrowser(browser, baseURL);
  try {
    // Both browsers open the note at All Notes.
    const editors = [];
    for (const tab of [page, second.page]) {
      await tab.goto('research/notes');
      await tab.getByRole('button', { name: /^The first draft\./ }).click();
      const editor = tab.getByRole('dialog', { name: 'Edit Note' });
      const body = editor.getByRole('textbox', { name: 'Research note body' });
      await expect(body).toHaveText('The first draft.');
      editors.push({ tab, editor, body });
    }
    const [first, other] = editors;

    // The first browser saves.
    await first!.body.click();
    await settle(first!.tab);
    await first!.tab.keyboard.press('ControlOrMeta+A');
    await settle(first!.tab);
    await first!.tab.keyboard.type('Written in the first window.');
    await first!.editor.getByRole('button', { name: 'Save' }).click();
    await expect(first!.editor).toHaveCount(0);
    const saved = await getJSON<{ bodyText: string; version: Stamp }>(page, `api/v1/me/notes/${made.id}`);
    expect(saved.bodyText).toBe('Written in the first window.');
    expect(saved.version.number).toBe(2);

    // The second, from the note as it opened, is refused, and keeps what it wrote beside what the note says now.
    await other!.body.click();
    await settle(other!.tab);
    await other!.tab.keyboard.press('ControlOrMeta+A');
    await settle(other!.tab);
    await other!.tab.keyboard.type('Written in the second window.');
    await other!.editor.getByRole('button', { name: 'Save' }).click();
    await expect(other!.editor.getByRole('alert')).toHaveText(
      `${changedInAnotherWindow('note', saved.version.changedAt!)} What you wrote is kept here. Save again to put it in place of what is there now.`,
    );
    await expect(other!.body).toHaveText('Written in the second window.');
    const now = other!.editor.getByRole('region', { name: 'What the note says now' });
    await expect(textIn(now, 'Written in the first window.')).toBeVisible();
    expect((await getJSON<{ bodyText: string }>(page, `api/v1/me/notes/${made.id}`)).bodyText).toBe('Written in the first window.');
    await axeCheck(second.page);

    // Save again: made from the note it has now been shown.
    await other!.editor.getByRole('button', { name: 'Save' }).click();
    await expect(other!.editor).toHaveCount(0);
    const last = await getJSON<{ bodyText: string; version: Stamp }>(page, `api/v1/me/notes/${made.id}`);
    expect(last.bodyText).toBe('Written in the second window.');
    expect(last.version.number).toBe(3);
    expect(second.problems).toEqual([]);
  } finally {
    await second.context.close();
  }
});

test('keeps a collection setting typed from before another window’s, says what it now reads, and saves it at the next keystroke', async ({
  page,
  browser,
  baseURL,
}) => {
  const made = (await send(page, 'POST', 'api/v1/me/collections', { name: 'Two windows' })) as Detail;
  const second = await secondBrowser(browser, baseURL);
  try {
    const dialogs = [];
    for (const tab of [page, second.page]) {
      await tab.goto(`collections/${made.id}`);
      await tab.getByRole('button', { name: 'Collection settings', exact: true }).click();
      const settings = tab.getByRole('dialog', { name: 'Collection settings' });
      const subtitle = settings.getByRole('textbox', { name: 'Collection subtitle' });
      await expect(subtitle).toHaveValue('');
      dialogs.push({ tab, settings, subtitle });
    }
    const [first, other] = dialogs;

    // The first browser's subtitle is saved as it is typed.
    await first!.subtitle.fill('From the first window');
    await expect.poll(async () => (await getJSON<Detail>(page, `api/v1/me/collections/${made.id}`)).subtitle).toBe('From the first window');
    const saved = await getJSON<Detail>(page, `api/v1/me/collections/${made.id}`);

    // The second's, typed into the collection as its page read it, is refused, and kept, with what the field now reads.
    await other!.subtitle.fill('From the second window');
    await expect(other!.settings.getByRole('alert')).toHaveText(
      `${changedInAnotherWindow('collection', saved.version.changedAt!)} What you typed is kept here. Type in the field again to save it in place of what is there now.`,
    );
    await expect(textIn(other!.settings, 'It now reads: From the first window')).toBeVisible();
    await expect(other!.subtitle).toHaveValue('From the second window');
    // Left, it sends nothing.
    await other!.tab.keyboard.press('Tab');
    await other!.tab.waitForTimeout(1_000);
    expect((await getJSON<Detail>(page, `api/v1/me/collections/${made.id}`)).subtitle).toBe('From the first window');
    await axeCheck(second.page);

    // A keystroke more saves it, from the collection it has now been shown.
    await other!.subtitle.press('End');
    await other!.subtitle.pressSequentially('.');
    await expect.poll(async () => (await getJSON<Detail>(page, `api/v1/me/collections/${made.id}`)).subtitle).toBe('From the second window.');
    await expect(other!.settings.getByRole('alert')).toHaveCount(0);
    await expect(textIn(other!.settings, /^It now reads/)).toHaveCount(0);
    expect(second.problems).toEqual([]);
  } finally {
    await second.context.close();
  }
});

test('refuses a move made from a collection’s order before another window’s move, shows the order as it is now, and makes the next', async ({
  page,
  browser,
  baseURL,
}) => {
  const made = (await send(page, 'POST', 'api/v1/me/collections', { name: 'Two windows, in order' })) as Detail;
  await send(page, 'POST', `api/v1/me/collections/${made.id}/documents`, {
    documents: [
      { volumeId: 'frus1961-63v06', documentId: 'd1' },
      { volumeId: 'frus1961-63v06', documentId: 'd2' },
    ],
  });
  // And a note block after them, which the second window moves.
  await send(page, 'POST', `api/v1/me/collections/${made.id}/blocks`, { kind: 'prose' });
  const order = async () => (await getJSON<Detail>(page, `api/v1/me/collections/${made.id}`)).entries.map((entry) => entry.documentId || 'note');
  expect(await order()).toEqual(['d1', 'd2', 'note']);
  const second = await secondBrowser(browser, baseURL);
  try {
    const outlines = [];
    for (const tab of [page, second.page]) {
      await tab.goto(`collections/${made.id}`);
      const contents = tab.getByRole('list', { name: 'Contents' });
      await expect(contents.getByRole('group', { name: /^Document / })).toHaveCount(2);
      outlines.push({ tab, contents });
    }
    const [first, other] = outlines;

    // The first browser moves d2 up.
    await first!.contents.getByRole('button', { name: `Actions: ${d2Header}` }).click();
    await first!.tab.getByRole('menu', { name: `Actions: ${d2Header}` }).getByRole('menuitem', { name: 'Move Up' }).click();
    await expect.poll(order).toEqual(['d2', 'd1', 'note']);
    const moved = await getJSON<Detail>(page, `api/v1/me/collections/${made.id}`);

    // The second, still showing d1 first, moves d1 down: refused, and the page shows the order the first made.
    await other!.contents.getByRole('button', { name: `Actions: ${d1Header}` }).click();
    await other!.tab.getByRole('menu', { name: `Actions: ${d1Header}` }).getByRole('menuitem', { name: 'Move Down' }).click();
    await expect(other!.tab.getByRole('alert')).toHaveText(
      `${changedInAnotherWindow('collection', moved.version.changedAt!)} This page now shows it as it stands.`,
    );
    const documents = other!.contents.getByRole('group', { name: /^Document / });
    await expect
      .poll(() => documents.evaluateAll((rows) => rows.map((row) => row.getAttribute('aria-label'))))
      .toEqual([`Document ${d2Header}`, `Document ${d1Header}`]);
    expect(await order()).toEqual(['d2', 'd1', 'note']);
    await axeCheck(second.page);

    // Moved again, from the order it now shows: made, and the first's move stands.
    await other!.contents.getByRole('button', { name: `Actions: ${d1Header}` }).click();
    await other!.tab.getByRole('menu', { name: `Actions: ${d1Header}` }).getByRole('menuitem', { name: 'Move Down' }).click();
    await expect.poll(order).toEqual(['d2', 'note', 'd1']);
    expect(second.problems).toEqual([]);
  } finally {
    await second.context.close();
  }
});
