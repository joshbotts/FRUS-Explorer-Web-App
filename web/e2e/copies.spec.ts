// S39b's done-when (docs/PLAN.md) as a reader meets it, with two people of this spec's own, Juno and Odile, and two teams of its
// own, which are deleted after: Saigon Desk, which has a record of every kind and which both only view, and Lima Desk, where Juno
// edits. Juno copies each kind to their own space from the page that shows it, which says what became of all that the original
// holds or names, and leads to the copy; the team's records are as they were, and none of the copies has an id of theirs. Then
// they copy a saved template from a collection's settings, and send Odile two copies by keyboard. Odile, at work in the team's
// space, is told that they have come; keeps one, by keyboard, which the page leads to in their own space, and dismisses the other,
// which is asked first. A copy taken from a team goes from the inbox of someone taken out of it. With axe at each dialog, and
// each of them in a window of 320 pixels.
// scripts/compose-smoke --e2e runs it with FRUS_E2E_TEAMS, on its server with accounts, under a path and at the root.
import { readFileSync } from 'node:fs';
import type { Browser, Locator, Page } from '@playwright/test';
import { reflow } from './audit';
import { axeCheck } from './axe';
import { as, change, deleteTeam, makePerson, makeTeam, password, setRole, signIn, visitor } from './cast';
import { expect, test, textIn } from './fixtures';
import { said, tabTo } from './keyboard';
import { lists } from './leftovers';
import { getJSON, send } from './notes';
import { settled, volume } from './routes';

test.skip(!password, 'needs FRUS_E2E_PASSWORD, as scripts/compose-smoke gives it');

/** For what several people do in turn, each in a browser of their own, and for axe's readings of a whole page. */
const unhurried = 180_000;
const own = 'Your Own Space';

let [saigon, lima] = ['', ''];
/** A record of the file the team is given, by the end of its id. */
const brought = (last: string) => `5E16C000-0000-4000-8000-0000000000${last}`;

/** Leaves each of `names`, who are this spec's alone, with nothing of their own, as Erin, an admin, may: it runs twice on one server. */
async function emptied(browser: Browser, baseURL: string | undefined, names: readonly string[]) {
  await as(browser, baseURL, 'erin', async (page) => {
    for (const name of names) {
      const held = await getJSON<{ holdings: { table: string; count: number }[] }>(page, `api/v1/admin/users/${name}/research`);
      const expected = Object.fromEntries(held.holdings.map(({ table, count }) => [table, count]));
      const erased = await change(page, 'POST', `api/v1/admin/users/${name}/research/erase`, { expected });
      expect(erased.ok(), await erased.text()).toBe(true);
    }
  });
}

test.beforeAll(async ({ browser, baseURL }) => {
  test.setTimeout(unhurried);
  for (const name of ['juno', 'odile']) await makePerson(browser, baseURL, name);
  await emptied(browser, baseURL, ['juno', 'odile']);
  saigon = await makeTeam(browser, baseURL, 'Saigon Desk', { juno: 'viewer', odile: 'viewer' });
  lima = await makeTeam(browser, baseURL, 'Lima Desk', { juno: 'editor' });
  await as(browser, baseURL, 'maren', async (page) => {
    const file: unknown = JSON.parse(readFileSync(new URL('../../fixtures/import/research-export.json', import.meta.url), 'utf8'));
    const begun = (await send(page, 'POST', `api/v1/spaces/${saigon}/import`, file)) as { id: string };
    await expect.poll(async () => (await getJSON<{ state: string }>(page, `api/v1/spaces/${saigon}/import/${begun.id}`)).state, { timeout: 30_000 }).toBe('succeeded');
  });
});
test.afterAll(async ({ browser, baseURL }) => {
  test.setTimeout(unhurried);
  for (const team of [saigon, lima]) if (team) await deleteTeam(browser, baseURL, team);
});

const switcher = (page: Page, name: string) => page.getByRole('banner').getByRole('button', { name });
const inbox = (page: Page) => page.getByRole('banner').getByRole('button', { name: /^Inbox/ });
const rail = (page: Page) => page.getByRole('complementary', { name: 'Research' });
/** The dialog that copies or sends, wherever it was opened from. */
/** The rail's highlights, in a section that begins folded. */
const highlights = async (page: Page) => {
  const section = rail(page).getByRole('button', { name: 'Highlights' });
  if ((await section.getAttribute('aria-expanded')) !== 'true') await section.click();
  return rail(page).locator('li.highlight-row');
};
const copying = (page: Page) => page.locator('dialog.copy-dialog');
const command = async (page: Page, menu: Locator, name: 'Copy to…' | 'Send a Copy to…') => {
  await menu.click();
  await page.getByRole('menuitem', { name, exact: true }).click();
  await expect(copying(page).getByRole('heading', { level: 2 })).toBeFocused();
};
/** What the dialog says became of the copy, a line for each. */
const outcome = (page: Page) => copying(page).locator('p:not([role="status"]):not(:has(a))');

/** Every record of the space whose routes are at `root`, by its list, as the server lists it. */
async function records(page: Page, root: string): Promise<Record<string, { id: string }[]>> {
  const held: Record<string, { id: string }[]> = {};
  for (const [name, path] of Object.entries(lists)) held[name] = (await getJSON<{ items: { id: string }[] }>(page, path.replace('api/v1/me', root))).items;
  return held;
}
const idsIn = (held: Record<string, { id: string }[]>) => Object.values(held).flatMap((items) => items.map(({ id }) => id.toUpperCase()));

interface Kind {
  what: string;
  /** Its page in the team's space, and there its menu, once what holds that is open. */
  at: string;
  menu: (page: Page) => Promise<Locator>;
  /** Whether its dialog asks about notes, and what to answer. */
  notes?: boolean;
  /** What became of what it holds and names, a line for each. */
  says: string[];
  /** The page the copy is on, in the reader's own space, and what shows it there. */
  then: RegExp;
  shows: (page: Page) => Promise<void>;
}
const button = (name: string | RegExp) => (page: Page) => Promise.resolve(page.getByRole('main').getByRole('button', { name, exact: true }));
const headed = (name: string) => (page: Page) => expect(page.getByRole('heading', { level: 1, name })).toBeVisible();
const onD3 = /\/doc\/frus1961-63v06\/d3\?/;

/** In an order in which each finds what the ones before it brought. */
const kinds: Kind[] = [
  {
    what: 'a tag',
    at: 'settings/tags',
    menu: button('Copy Cuba'),
    says: ['The tag is on the same document.'],
    then: /\/settings\/tags$/,
    shows: (page) => expect(page.getByRole('button', { name: 'Copy Cuba' })).toBeVisible(),
  },
  {
    what: 'a project',
    at: 'settings/projects',
    menu: button('Copy Bay of Pigs review'),
    says: ['The tag “Cuba” was already in your own space.'],
    then: /\/projects\/[^/]+$/,
    shows: headed('Bay of Pigs review'),
  },
  { what: 'a working corpus', at: `browse/corpora/${brought('78')}`, menu: button('Copy The planning papers'), says: [], then: /\/browse\/corpora\/[^/]+$/, shows: headed('The planning papers') },
  { what: 'a volume scope', at: `browse/scopes/${brought('8C')}`, menu: button("Copy Kennedy's volumes"), says: [], then: /\/browse\/scopes\/[^/]+$/, shows: headed("Kennedy's volumes") },
  {
    what: 'a saved search',
    at: 'search',
    menu: async (page) => {
      await page.getByRole('main').getByRole('button', { name: 'Saved searches' }).click();
      return page.getByRole('dialog', { name: 'Saved Searches' }).getByRole('button', { name: 'Copy Never run again' });
    },
    says: ['The search is in Search, under Saved searches.'],
    then: /\/search$/,
    shows: async (page) => {
      await page.getByRole('main').getByRole('button', { name: 'Saved searches' }).click();
      await expect(page.getByRole('dialog', { name: 'Saved Searches' }).getByRole('button', { name: 'Copy Never run again' })).toBeVisible();
    },
  },
  {
    what: 'an Archives Visit',
    at: 'visits',
    menu: button('Actions for College Park'),
    says: [],
    then: /\/visits\/[^/]+$/,
    shows: (page) => expect(page.getByLabel('Archives Visit name', { exact: true })).toHaveValue('College Park'),
  },
  {
    what: 'a highlight',
    at: `doc/${volume}/d3?rail=research`,
    menu: async (page) => (await highlights(page)).getByRole('button', { name: 'Copy' }),
    says: ['The note linked to the highlight isn’t in the copy. A copy of the note takes both.'],
    then: onD3,
    shows: async (page) => expect(await highlights(page)).toContainText('3. Message From'),
  },
  {
    what: 'a summary',
    at: `doc/${volume}/d3?rail=research`,
    menu: (page) => Promise.resolve(rail(page).locator('.summary-actions').getByRole('button', { name: 'Copy' })),
    says: ['The copy took 1 prompt with it.'],
    then: onD3,
    shows: (page) => expect(rail(page).locator('.summary-text')).toHaveText('The planners expected an uprising.'),
  },
  {
    // With a highlight of its own, since the one that is there already is changed by nothing, a link to a note among them.
    what: 'a note',
    at: 'research/notes',
    menu: async (page) => {
      await page.getByRole('button', { name: /^Planners on Zapata\./ }).click();
      return page.getByRole('dialog').getByRole('button', { name: 'Copy' });
    },
    says: [
      'The copy took 1 highlight with it.',
      'The copy uses 1 summary that your own space already had.',
      'The tag “Cuba” was already in your own space.',
    ],
    then: onD3,
    shows: async (page) => {
      await expect(rail(page).locator('button.note-row[aria-current="true"]')).toHaveText(/^Planners on Zapata\./);
      await expect(await highlights(page)).toHaveCount(2);
    },
  },
  {
    what: 'a collection, with its notes',
    at: 'collections',
    menu: button('Copy Briefing book'),
    notes: true,
    says: [
      'The copy took 1 summary with it.',
      'The copy uses 1 research note, 1 highlight, 1 summary, and 1 prompt that your own space already had.',
    ],
    then: /\/collections\/[^/]+$/,
    shows: headed('Briefing book'),
  },
  {
    what: 'a smart collection, from its own page',
    at: `collections/${brought('38')}`,
    menu: button('Copy Every covert action'),
    says: ['The copy took 1 saved search with it.', 'The tag “Cuba” was already in your own space.'],
    then: /\/collections\/[^/]+$/,
    shows: headed('Every covert action'),
  },
];

test('a team’s viewer copies each kind of its records to their own space, which shows it, and the team’s are as they were', async ({ page }) => {
  test.setTimeout(unhurried);
  await signIn(page, 'juno', `teams/${saigon}/settings/tags`);
  const before = await records(page, `api/v1/spaces/${saigon}`);
  expect(idsIn(await records(page, 'api/v1/me'))).toEqual([]);
  for (const { what, at, menu, notes, says, then, shows } of kinds) {
    await test.step(what, async () => {
      await page.goto(`teams/${saigon}/${at}`);
      await settled(page);
      await command(page, await menu(page), 'Copy to…');
      const dialog = copying(page);
      const place = dialog.getByLabel('Copy to', { exact: true });
      await expect(place.locator('option')).toHaveText(['Choose a space', own, 'Lima Desk']);
      await place.selectOption(own);
      await expect(dialog.getByRole('switch')).toHaveCount(notes === undefined ? 0 : 1);
      if (notes) await dialog.getByRole('switch', { name: 'Include the team’s research notes' }).check();
      await dialog.getByRole('button', { name: 'Copy', exact: true }).click();
      await expect(dialog.getByRole('heading', { level: 2, name: `Copied to ${own}` })).toBeFocused();
      await expect(outcome(page)).toHaveText(says);
      await dialog.getByRole('link', { name: `Show in ${own}` }).click();
      await expect(switcher(page, own)).toBeVisible();
      await expect(page).toHaveURL(then);
      expect(new URL(page.url()).pathname).not.toContain('/teams/');
      await shows(page);
    });
  }
  // Nothing of the team's has changed, and no copy is known by an id of its original's.
  expect(await records(page, `api/v1/spaces/${saigon}`)).toEqual(before);
  const theirs = new Set(idsIn(before));
  const mine = await records(page, 'api/v1/me');
  expect(idsIn(mine).filter((id) => theirs.has(id))).toEqual([]);
  // One of each that was copied, and no more: what a later copy found there it used.
  expect(Object.fromEntries(Object.entries(mine).map(([name, items]) => [name, items.length]))).toEqual({
    tags: 1,
    notes: 1,
    projects: 1,
    collections: 2,
    'working-corpora': 1,
    'volume-scopes': 1,
    visits: 1,
    'saved-searches': 2,
    highlights: 2,
  });
});

test('the dialog says what a copy takes, refuses nothing it offers, and stays within a narrow window; and a template is copied from a collection’s settings', async ({ page }) => {
  test.setTimeout(unhurried);
  await signIn(page, 'juno', `teams/${lima}/collections`);
  const made = (await send(page, 'POST', `api/v1/spaces/${lima}/collections`, { name: 'Lima: a briefing' })) as { id: string };
  await send(page, 'POST', `api/v1/spaces/${lima}/collection-templates`, { name: 'Lima: the desk’s page', collection: made.id });
  await page.goto(`teams/${lima}/collections`);
  const menu = page.getByRole('main').getByRole('button', { name: 'Copy Lima: a briefing' });
  await menu.click();
  await expect(page.getByRole('menuitem')).toHaveText(['Copy to…', 'Send a Copy to…']);
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(menu).toBeFocused();
  // In a narrow window the menu is moved in as it opens, so that the page doesn't scroll sideways to it.
  const wide = page.viewportSize()!;
  await page.setViewportSize({ width: 320, height: 640 });
  await menu.click();
  await expect(page.getByRole('menuitem')).toHaveCount(2);
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBe(320);
  await page.keyboard.press('Escape');
  await page.setViewportSize(wide);
  await command(page, menu, 'Copy to…');
  // Only a viewer in Saigon Desk, so their own space is the one place there is, and it is chosen.
  const dialog = copying(page);
  await expect(dialog.getByLabel('Copy to', { exact: true })).toHaveValue('own');
  await expect(textIn(dialog, /^The copy takes the collection’s documents/)).toBeVisible();
  await axeCheck(page);
  expect(await reflow(page)).toEqual([]);
  await page.keyboard.press('Escape');
  await expect(dialog).toHaveCount(0);
  await expect(menu).toBeFocused();

  await page.goto(`teams/${lima}/collections/${made.id}`);
  await settled(page);
  await page.getByRole('button', { name: 'Collection settings', exact: true }).click();
  const settings = page.getByRole('dialog', { name: 'Collection settings' });
  await settings.getByRole('button', { name: 'Step 1, Documents' }).click();
  await command(page, settings.getByRole('button', { name: 'Actions: Lima: the desk’s page' }), 'Copy to…');
  await copying(page).getByRole('button', { name: 'Copy', exact: true }).click();
  await expect(outcome(page)).toHaveText(['The template is in the settings of every collection there.']);
  await axeCheck(page);
  await copying(page).getByRole('button', { name: 'Done' }).click();
  // The settings are open still, and the keyboard where it was.
  await expect(settings.getByRole('button', { name: 'Actions: Lima: the desk’s page' })).toBeFocused();
  const templates = await getJSON<{ items: { name: string }[] }>(page, 'api/v1/me/collection-templates');
  expect(templates.items.map(({ name }) => name)).toEqual(['Lima: the desk’s page']);
});

test('sends a teammate copies by keyboard, who is told, keeps one and dismisses the other', async ({ page, browser, baseURL }) => {
  test.setTimeout(unhurried);
  const odile = await visitor(browser, baseURL, 'odile');
  const theirs = odile.page;
  try {
    await theirs.clock.install();
    await theirs.goto(`teams/${saigon}/research/notes`);
    await settled(theirs);
    await expect(inbox(theirs)).toHaveText('Inbox');

    await signIn(page, 'juno', `teams/${saigon}/collections`);
    for (const [at, name] of [
      ['collections', 'Copy Briefing book'],
      [`browse/scopes/${brought('8C')}`, "Copy Kennedy's volumes"],
    ] as const) {
      await page.goto(`teams/${saigon}/${at}`);
      await settled(page);
      const menu = page.getByRole('main').getByRole('button', { name });
      await page.getByRole('heading', { level: 1 }).focus();
      await tabTo(page, menu);
      await page.keyboard.press('ArrowUp');
      await expect(page.getByRole('menuitem', { name: 'Send a Copy to…' })).toBeFocused();
      await page.keyboard.press('Enter');
      const dialog = copying(page);
      const person = dialog.getByLabel('Send to', { exact: true });
      await expect(person).toContainText('odile');
      await axeCheck(page);
      await tabTo(page, person);
      await page.keyboard.type('odile');
      await expect(person.locator('option:checked')).toHaveText('odile');
      await tabTo(page, dialog.getByRole('button', { name: 'Send', exact: true }));
      await page.keyboard.press('Enter');
      await expect(dialog.getByRole('heading', { level: 2, name: 'Sent to odile' })).toBeFocused();
      await tabTo(page, dialog.getByRole('button', { name: 'Done' }));
      await page.keyboard.press('Enter');
      await expect(menu).toBeFocused();
    }

    // In view, the page reads the list of its reader's teams again each minute, and what waits for them with it.
    await theirs.clock.runFor(60_000);
    await expect(inbox(theirs)).toHaveAccessibleName('Inbox 2 waiting');
    await expect(said(theirs)).toHaveText('Your inbox has 2 new copies.');
    await inbox(theirs).focus();
    await theirs.keyboard.press('Enter');
    const dialog = theirs.getByRole('dialog', { name: 'Inbox' });
    const waiting = dialog.getByRole('listitem');
    await expect(waiting.getByRole('heading')).toHaveText(["juno sent you a volume scope, “Kennedy's volumes.”", 'juno sent you a collection, “Briefing book.”']);
    await expect(textIn(waiting.first(), /^From Saigon Desk · /)).toBeVisible();
    await axeCheck(theirs);
    expect(await reflow(theirs)).toEqual([]);

    await tabTo(theirs, waiting.first().getByRole('button', { name: 'Keep' }));
    await theirs.keyboard.press('Enter');
    await expect(dialog.getByRole('heading', { name: "“Kennedy's volumes” is now in your own space" })).toBeFocused();
    await expect(waiting).toHaveCount(1);
    await axeCheck(theirs);

    await tabTo(theirs, waiting.getByRole('button', { name: 'Dismiss…' }));
    await theirs.keyboard.press('Enter');
    const question = theirs.getByRole('alertdialog', { name: 'Dismiss this copy?' });
    await expect(question.getByRole('button', { name: 'Cancel' })).toBeFocused();
    await axeCheck(theirs);
    await tabTo(theirs, question.getByRole('button', { name: 'Dismiss', exact: true }));
    await theirs.keyboard.press('Enter');
    await expect(textIn(dialog, /^Nothing is waiting for you\./)).toBeVisible();
    await expect(dialog.getByRole('heading', { name: 'Inbox' })).toBeFocused();
    await expect(inbox(theirs)).toHaveText('Inbox');
    await axeCheck(theirs);
    await theirs.keyboard.press('Escape');
    await expect(inbox(theirs)).toBeFocused();

    // Their own now, by an id of its own, and the other is nowhere.
    const kept = await records(theirs, 'api/v1/me');
    expect(kept['volume-scopes']!.map(({ id }) => id)).toHaveLength(1);
    expect(kept['volume-scopes']![0]!.id.toUpperCase()).not.toBe(brought('8C').toUpperCase());
    expect(kept.collections).toEqual([]);
    expect(odile.problems).toEqual([]);
  } finally {
    await odile.context.close();
  }
});

test('a kept copy is opened where the reader stands in their own space; and what came from a team goes as they are taken out of it', async ({ page, browser, baseURL }) => {
  test.setTimeout(unhurried);
  await as(browser, baseURL, 'juno', async (sender) => {
    await send(sender, 'POST', `api/v1/spaces/${saigon}/sent-copies`, { kind: 'workingCorpus', id: brought('78'), person: 'odile' });
    await send(sender, 'POST', `api/v1/spaces/${saigon}/sent-copies`, { kind: 'tag', id: brought('15'), person: 'odile' });
  });
  await signIn(page, 'odile', 'settings/tags');
  await inbox(page).click();
  const dialog = page.getByRole('dialog', { name: 'Inbox' });
  await dialog.getByRole('listitem').filter({ hasText: 'The planning papers' }).getByRole('button', { name: 'Keep' }).click();
  await dialog.getByRole('link', { name: 'Show It' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'The planning papers' })).toBeFocused();
  await expect(dialog).toHaveCount(0);
  await expect(inbox(page)).toHaveAccessibleName('Inbox 1 waiting');

  await setRole(browser, baseURL, saigon, 'odile', null);
  try {
    // In no team now, and with nothing waiting, they have no inbox and no menu.
    await page.reload();
    await expect(page.getByRole('heading', { level: 1, name: 'The planning papers' })).toBeVisible();
    await settled(page);
    await expect(page.locator('.space-switcher')).toHaveCount(0);
    await expect(inbox(page)).toHaveCount(0);
    await expect(page.getByRole('button', { name: /^Copy The planning papers/ })).toHaveCount(0);
  } finally {
    await setRole(browser, baseURL, saigon, 'odile', 'viewer');
  }
});
