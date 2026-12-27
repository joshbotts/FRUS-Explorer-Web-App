// S39c's done-when (docs/PLAN.md), with the cast (cast.ts) in teams of this spec's own, each deleted after. A viewer presses
// everything there is to press on every page of a team's space (pressing.ts), and the server refuses none of it; the same walk
// of a page that takes them for a manager meets its refusals, so it presses what would be refused. A manager adds someone at the
// team's page, sets a role, takes one out and erases what the team keeps, and any member leaves; its only manager can't, until
// there is another, whom an admin can name too. Someone taken out while a page is open, or while the browser keeps one whole, is
// told so, and sees nothing more of the team's, but keeps the words they were writing, to copy. And someone whose role changes
// then keeps what they are doing until it is done, and is told what they may do from then on.
// scripts/compose-smoke --e2e runs it with spaces.spec.ts, on its server with accounts, under a path and at the root.
import { readFileSync } from 'node:fs';
import type { BrowserContext, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { as, change, deleteTeam, makePerson, makeTeam, password, setRole, signIn, visitor } from './cast';
import { d1Text } from './expected';
import { expect, test, textIn, underPath } from './fixtures';
import { dragOver } from './highlights';
import { getJSON, send, settle } from './notes';
import { type Done, pressEverything, type Refusal } from './pressing';
import { type Made, makeResearch, settled, teamRoutes, volume } from './routes';

test.skip(!password, 'needs FRUS_E2E_PASSWORD, as scripts/compose-smoke gives it');

type Cookies = Awaited<ReturnType<BrowserContext['cookies']>>;

/** How long a walk may take, in milliseconds: the longest, five pages' in one test, takes two minutes on a Mac, and CI's runner up to three times as long. */
const aWalk = 600_000;

const roleLine = (page: Page) => page.locator('main .role-changed');
const members = (page: Page, team: string) => page.getByRole('table', { name: `The members of ${team}, by name` });
const list = (page: Page, team: string) => members(page, team).getByRole('row').filter({ has: page.getByRole('rowheader') });

/** Has the page read again who is in the team, as it does by itself each minute that it is in view. */
async function aMinutePasses(page: Page) {
  await page.clock.runFor(60_000);
}

/** A note of the team's on the volume's first document. */
const makeNote = (page: Page, id: string, bodyText: string) =>
  send(page, 'POST', `api/v1/spaces/${id}/volumes/${volume}/documents/d1/notes`, { bodyText, runs: null, userTagIds: [], projectIds: [], selectedSummaryIds: [] });

/** The note `text` of the team's opened at All Notes, with `more` written after it. */
async function writeOn(page: Page, id: string, text: string, more: string) {
  await page.goto(`teams/${id}/research/notes`);
  await page.getByRole('button', { name: new RegExp(`^${text}`) }).click();
  const editor = page.getByRole('dialog', { name: 'Edit Note' });
  const body = editor.getByRole('textbox', { name: 'Research note body' });
  await expect(body).toHaveText(text);
  await body.click();
  await settle(page);
  await page.keyboard.press('ControlOrMeta+End');
  await settle(page);
  await page.keyboard.type(more);
  await expect(body).toHaveText(text + more);
  return { editor, body };
}

// ─── What a viewer may press ────────────────────────────────────────────────

test.describe('a viewer of a team', () => {
  // At one address alone: a path before the addresses changes nothing of what a page offers.
  test.skip(underPath, 'the same pages as at the root');

  let lisbon = '';
  let made: Made;
  let session: Cookies = [];
  const done: Done = new Set();
  // A file with a record of every kind, which the team is given too, and the pages of what it brings that the spec's own
  // research has nothing like. The lead it holds is to a document that this server has, and no one has put it aside.
  const file = JSON.parse(readFileSync(new URL('../../fixtures/import/research-export.json', import.meta.url), 'utf8')) as { projectLeads: object[] };
  file.projectLeads = file.projectLeads.map((lead) => ({ ...lead, documentId: 'd2', documentNumber: '2', dismissed: false }));
  const brought = (last: string) => `5E16C000-0000-4000-8000-0000000000${last}`;
  const everyPage: typeof teamRoutes = [
    ...teamRoutes,
    ['an Archives Visit with its documents and targets', () => `visits/${brought('82')}`],
    ['a collection with an entry of each kind', () => `collections/${brought('32')}`],
    ['a smart collection', () => `collections/${brought('38')}`],
    ['a project with all that is filed under it', () => `projects/${brought('28')}`],
    ['a document with a note, a highlight and summaries', () => `doc/${volume}/d3?rail=research`],
  ];

  test.beforeAll(async ({ browser, baseURL }) => {
    test.setTimeout(120_000);
    // Someone who presses everything changes what is their own, so it is no one the other specs sign in as.
    await makePerson(browser, baseURL, 'wren');
    lisbon = await makeTeam(browser, baseURL, 'Lisbon Desk', { eli: 'editor', wren: 'viewer' });
    await as(browser, baseURL, 'eli', async (page) => {
      await page.goto(`teams/${lisbon}/collections`);
      made = await makeResearch(page, `api/v1/spaces/${lisbon}`);
      const document = `api/v1/spaces/${lisbon}/volumes/${volume}/documents/d1`;
      await send(page, 'POST', `${document}/summaries`, { responseText: 'The letter thanks Kennedy, and hopes for better.' });
      await send(page, 'POST', `api/v1/spaces/${lisbon}/collection-templates`, { name: 'Desk copy', collection: made.collection });
      await page.goto(`teams/${lisbon}/doc/${volume}/d1`);
      await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();
      await dragOver(page, 'no insurmountable obstacles');
      await page.getByRole('toolbar', { name: 'Selection' }).getByRole('button', { name: 'Highlight Yellow' }).click();
      await expect.poll(async () => (await getJSON<{ items: unknown[] }>(page, `${document}/highlights`)).items.length).toBe(1);
    });
    await as(browser, baseURL, 'maren', async (page) => {
      const begun = (await send(page, 'POST', `api/v1/spaces/${lisbon}/import`, file)) as { id: string };
      const state = async () => (await getJSON<{ state: string }>(page, `api/v1/spaces/${lisbon}/import/${begun.id}`)).state;
      await expect.poll(state, { timeout: 30_000 }).toBe('succeeded');
    });
    await as(browser, baseURL, 'wren', async (page) => {
      session = await page.context().cookies();
    });
  });
  test.afterAll(async ({ browser, baseURL }) => {
    test.setTimeout(120_000);
    // The walk gives Wren another name to show, and a sign-in is known by the first.
    if (session.length > 0) {
      const context = await browser.newContext({ baseURL, storageState: { cookies: session, origins: [] } });
      expect((await change(await context.newPage(), 'PATCH', 'api/v1/me', { displayName: 'wren' })).ok()).toBe(true);
      await context.close();
    }
    if (lisbon) await deleteTeam(browser, baseURL, lisbon);
  });

  test.beforeEach(async ({ context, page }) => {
    await context.addCookies(session);
    // What a page opens beside itself, prints, or asks of the reader's own system is no request of the server's.
    await page.addInitScript(() => {
      window.print = () => {};
      window.open = () => null;
    });
    // Nor does the walk ask anything of a catalogue outside the server.
    await page.route(/\/api\/v1\/(?:nara\/search|volumes\/[^/]+\/documents\/[^/]+\/lookup)$/, (route) =>
      route.fulfill({ status: 200, json: { results: [], total: 0 } }),
    );
  });

  /**
   * What the server refuses anyone, whatever their role, as the page then says: a search for nothing; the sentences for an export
   * of the smart collection whose saved search is gone; and a file of the one whose search finds nothing in the tests' volumes.
   */
  const noOnes = ({ request, code }: Refusal) =>
    code === 'EMPTY_QUERY' ||
    (code === 'SAVED_SEARCH_MISSING' && request.endsWith(`/collections/${brought('39')}/export-sentences`)) ||
    (code === 'NOTHING_TO_EXPORT' && request.endsWith(`/collections/${brought('38')}/export`));

  /**
   * What is held off for want of something to do, whoever the reader is. What their role would hold off is absent instead, so
   * anything else held off is to be looked at.
   */
  const nothingToDo = [
    // The other pages of a list that has one; a form with nothing typed in it; a checklist not begun; a visit with nothing in it.
    /\|nav\.pager\|[^|]*\|(?:Previous|Next)$/,
    /\|button\.\|submit\|/,
    /\|div\.checklist-strip\|/,
    /\|div\.visit-toolbar\|[^|]*\|Export packet$/,
    // And what the tests' volumes have too little for: a chart, a timeline, an administration, a person to compare, since an index
    // made again after a correction to one has none of the synthetic export's, a document they name and don't hold.
    /^\/analytics\/.*\|(?:Figure|Chart data) \(\w+\)…$/,
    /^\/analytics\/.*\|(?:References made|Administration)$/,
    /^\/analytics\/people\|.*\|fieldset\.segmented\|(?:Raw count|% of documents)$/,
    /\|fieldset\.pane-picker\|/,
    /\|button\.scope-picker-choice\|.*(?:\(no volumes yet\)|— none(?: indexed(?: yet)?)?)$/,
    /\|button\.graph-open\|/,
    /\|div\.graph-actions\|[^|]*\|View Document$/,
  ];

  for (const [name, address] of everyPage) {
    test(`meets nothing the server refuses at ${name}`, async ({ page, problems }) => {
      test.setTimeout(aWalk);
      const { refusals, missed, held, alike } = await pressEverything(page, `teams/${lisbon}/${address(made)}`, done);
      expect(refusals.filter((refusal) => !noOnes(refusal))).toEqual([]);
      expect(missed).toEqual([]);
      expect(held.filter((kind) => !nothingToDo.some((reason) => reason.test(kind)))).toEqual([]);
      // The browser reports each that was let off.
      expect(problems.splice(0).filter((problem) => !refusals.some(({ status }) => problem.includes(`status of ${status}`)))).toEqual([]);
      for (const description of held) test.info().annotations.push({ type: 'held off, and so not pressed', description });
      for (const description of alike) test.info().annotations.push({ type: 'one of many alike, and so not pressed', description });
    });
  }

  test('is refused what the same walk presses on pages that take them for a manager', async ({ page, problems }) => {
    test.setTimeout(aWalk);
    await page.route('**/api/v1/me/spaces', async (route) => {
      const answer = await route.fetch();
      const { spaces } = (await answer.json()) as { spaces: object[] };
      await route.fulfill({ response: answer, json: { spaces: spaces.map((space) => ({ ...space, role: 'manager' })) } });
    });
    const refused = new Set<string>();
    // The header's, which every page has, once.
    const pressed: Done = new Set();
    for (const address of ['settings/tags', 'settings/members', 'settings/data', `doc/${volume}/d1?rail=research`, `collections/${made.collection}`]) {
      const { refusals } = await pressEverything(page, `teams/${lisbon}/${address}`, pressed);
      for (const { request, code } of refusals) if (code === 'ROLE_REQUIRED') refused.add(request.replace(/^(\w+) .*\/spaces\/[^/]+/, '$1 '));
    }
    expect([...refused].length, [...refused].join('\n')).toBeGreaterThan(20);
    // Each of which the browser reports.
    expect(problems.splice(0).filter((problem) => !/status of 403/.test(problem))).toEqual([]);
  });

  test('and an editor meets nothing that needs a manager, in the team’s settings', async ({ browser, baseURL }) => {
    test.setTimeout(aWalk);
    await as(browser, baseURL, 'eli', async (page) => {
      // But for the header's, which are everyone's, and Eli's own choices among them.
      const headers = [...done].filter((kind) => kind.startsWith('the header|'));
      for (const address of ['settings/members', 'settings/data']) {
        const { refusals, pressed } = await pressEverything(page, `teams/${lisbon}/${address}`, new Set(headers));
        expect(refusals).toEqual([]);
        expect(pressed.length).toBeGreaterThan(0);
      }
    });
  });

  test('is offered Look Up alone for the words they select, and nothing for a highlight they press', async ({ page }) => {
    await page.goto(`teams/${lisbon}/doc/${volume}/d1`);
    await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();
    await dragOver(page, 'no insurmountable obstacles');
    const bar = page.getByRole('toolbar', { name: 'Selection' });
    await expect(bar.getByRole('button')).toHaveText(['Look Up in NARA']);
    await page.keyboard.press('Escape');
    await expect(bar).toBeHidden();
    // Their team's highlight is drawn, and is no one's to remove here.
    await page.frameLocator('iframe.reader-frame').getByText('no insurmountable obstacles').click();
    await settle(page);
    await expect(page.getByRole('alertdialog')).toHaveCount(0);
  });
});

// ─── The team's page ────────────────────────────────────────────────────────

test('a manager runs the team at its page: adds someone, sets a role, takes one out, and erases what it keeps', async ({ browser, baseURL }) => {
  const geneva = await makeTeam(browser, baseURL, 'Geneva Desk', { eli: 'editor' });
  const maren = await visitor(browser, baseURL, 'maren', /status of 400/);
  const { page } = maren;
  try {
    await page.goto(`teams/${geneva}/settings/tags`);
    // First of the team's own panes.
    await page.getByRole('list', { name: 'Geneva Desk' }).getByRole('link').first().click();
    await expect(page.getByRole('heading', { level: 1, name: 'Members' })).toBeFocused();
    await expect(list(page, 'Geneva Desk')).toHaveText([/^eli/, /^maren, you\s*Manager\s*$/]);
    await expect(textIn(page.getByRole('main'), /^You’re the team’s only manager/)).toBeVisible();
    await expect(page.getByRole('button', { name: 'Leave Geneva Desk' })).toHaveCount(0);
    await axeCheck(page);

    // Someone with no account can't be added, and someone in the team is changed in the list.
    const add = page.getByRole('region', { name: 'Add a Member' });
    const name = add.getByLabel('Name');
    await name.fill('nobody at all');
    await name.press('Enter');
    await expect(add.getByRole('alert')).toContainText('There is no account named nobody at all');
    await expect(name).toBeFocused();
    await name.fill('eli');
    await name.press('Enter');
    await expect(add.getByRole('alert')).toHaveText('eli is already in the team. Set their role in the list.');
    await name.fill('vida');
    await add.getByRole('button', { name: 'Add Member' }).click();
    await expect(textIn(page.getByRole('main'), 'Added vida as a viewer.')).toBeVisible();
    await expect(list(page, 'Geneva Desk')).toHaveText([/^eli/, /^maren, you/, /^vida/]);

    await members(page, 'Geneva Desk').getByRole('combobox', { name: 'Role of vida' }).selectOption('Editor');
    await members(page, 'Geneva Desk').getByRole('button', { name: 'Set Role of vida' }).click();
    await expect(textIn(page.getByRole('main'), 'vida is now an editor.')).toBeVisible();
    await axeCheck(page);

    await members(page, 'Geneva Desk').getByRole('button', { name: 'Remove eli' }).click();
    const question = page.getByRole('alertdialog', { name: 'Remove eli from Geneva Desk?' });
    await expect(question.getByRole('button', { name: 'Cancel' })).toBeFocused();
    await axeCheck(page);
    await question.getByRole('button', { name: 'Remove', exact: true }).click();
    await expect(textIn(page.getByRole('main'), 'Removed eli from Geneva Desk.')).toBeVisible();
    await expect(list(page, 'Geneva Desk')).toHaveText([/^maren, you/, /^vida/]);
    await expect(page.getByRole('region', { name: 'The members of Geneva Desk, by name' })).toBeFocused();
    expect((await getJSON<{ members: { id: string; role: string }[] }>(page, `api/v1/spaces/${geneva}`)).members.map(({ id, role }) => `${id} ${role}`)).toEqual(['maren manager', 'vida editor']);

    // With the export and the import, the erasure, after what would go is named.
    await makeNote(page, geneva, 'What the desk knew.');
    await page.getByRole('main').getByRole('link', { name: 'Settings ▸ Data' }).click();
    await expect(page.getByRole('button', { name: 'Export as JSON' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Export Notes as Markdown (1)' }).or(page.getByRole('link', { name: 'Export Notes as Markdown (1)' }))).toBeVisible();
    await page.getByRole('button', { name: 'Erase Research…' }).click();
    const erase = page.getByRole('alertdialog', { name: 'Erase the research of Geneva Desk?' });
    await expect(erase.getByRole('listitem')).toHaveText(['1 Research Notes']);
    await axeCheck(page);
    await erase.getByRole('button', { name: 'Erase', exact: true }).click();
    await expect(textIn(page.getByRole('main'), /^Erased \d+ records? of Geneva Desk’s research\.$/)).toBeVisible();
    await expect(textIn(page.getByRole('main'), 'No research notes to export.')).toBeVisible();
    await axeCheck(page);
    expect(maren.problems).toEqual([]);
  } finally {
    await maren.context.close();
    await deleteTeam(browser, baseURL, geneva);
  }
});

test('a team always has a manager: an admin names another, and then the first can leave', async ({ page, browser, baseURL }) => {
  const oslo = await makeTeam(browser, baseURL, 'Oslo Desk', { eli: 'editor', vida: 'viewer' });
  const maren = await visitor(browser, baseURL, 'maren');
  try {
    // As the only manager, whom the page offers no way out, and the server refuses one.
    await maren.page.goto(`teams/${oslo}/settings/members`);
    await expect(textIn(maren.page.getByRole('main'), /^You’re the team’s only manager/)).toBeVisible();
    const left = await change(maren.page, 'POST', `api/v1/spaces/${oslo}/leave`);
    expect([left.status(), ((await left.json()) as { code: string }).code]).toEqual([409, 'LAST_MANAGER']);

    await signIn(page, 'erin', 'admin/teams');
    await page.getByRole('button', { name: 'Add a Manager to Oslo Desk' }).click();
    const dialog = page.getByRole('dialog', { name: 'Add a manager to Oslo Desk' });
    await dialog.getByLabel('Manager’s name').fill('eli');
    await axeCheck(page);
    await dialog.getByRole('button', { name: 'Add Manager' }).click();
    await expect(textIn(page.getByRole('main'), 'eli is now a manager of Oslo Desk.')).toBeVisible();
    await expect(page.getByRole('button', { name: 'Add a Manager to Oslo Desk' })).toBeFocused();
    await expect(page.getByRole('row').filter({ hasText: 'Oslo Desk' }).getByRole('listitem')).toHaveText(['eli, Manager', 'maren, Manager', 'vida, Viewer']);

    await maren.page.reload();
    await maren.page.getByRole('button', { name: 'Leave Oslo Desk' }).click();
    const question = maren.page.getByRole('alertdialog', { name: 'Leave Oslo Desk?' });
    await axeCheck(maren.page);
    await question.getByRole('button', { name: 'Leave', exact: true }).click();
    await expect(maren.page.getByRole('heading', { level: 1, name: 'You’re no longer in Oslo Desk' })).toBeFocused();
    await expect(textIn(maren.page.getByRole('main'), /^You left the team\./)).toBeVisible();
    await expect(textIn(maren.page.locator('body'), 'vida')).toHaveCount(0);
    await axeCheck(maren.page);
    await maren.page.getByRole('link', { name: 'Go to Your Own Space' }).click();
    // One's own space has no members: it opens at Settings' first pane.
    await expect(maren.page.getByRole('heading', { level: 1, name: 'Tags' })).toBeVisible();
    expect(maren.problems).toEqual([]);

    await as(browser, baseURL, 'eli', async (theirs) => {
      await theirs.goto(`teams/${oslo}/settings/members`);
      await expect(list(theirs, 'Oslo Desk')).toHaveText([/^eli, you\s*Manager\s*$/, /^vida/]);
      await expect(textIn(theirs.getByRole('main'), /^You’re the team’s only manager/)).toBeVisible();
    });
    // A member who runs nothing sees who does, and can leave.
    await as(browser, baseURL, 'vida', async (hers) => {
      await hers.goto(`teams/${oslo}/settings/members`);
      await expect(list(hers, 'Oslo Desk')).toHaveText([/^eli\s*Manager$/, /^vida, you\s*Viewer$/]);
      await expect(hers.getByRole('main').getByRole('button')).toHaveText(['Leave…']);
      await axeCheck(hers);
    });
  } finally {
    await maren.context.close();
    await deleteTeam(browser, baseURL, oslo);
  }
});

// ─── A team lost, and a role changed, while a page is open ──────────────────

test('someone taken out of a team while they write is told so, and sees nothing more of it but their own words, to copy', async ({ browser, baseURL }) => {
  const geneva = await makeTeam(browser, baseURL, 'Geneva Desk', { eli: 'editor' });
  const eli = await visitor(browser, baseURL, 'eli', /status of 404/);
  const { page } = eli;
  try {
    await makeNote(page, geneva, 'What the desk knew.');
    const { editor } = await writeOn(page, geneva, 'What the desk knew.', ' And when.');
    await setRole(browser, baseURL, geneva, 'eli', null);
    await editor.getByRole('button', { name: 'Save' }).click();

    await expect(page.getByRole('heading', { level: 1, name: 'You’re no longer in Geneva Desk' })).toBeFocused();
    await expect(page.getByRole('dialog')).toHaveCount(0);
    const words = page.getByRole('main').getByRole('textbox', { name: 'Your text' });
    await expect(words).toHaveValue('What the desk knew. And when.');
    // Nothing else on the page is of the team, nor is its header's: no list, no link of its own, and no name but where it is said.
    await expect(page.getByRole('navigation')).toHaveCount(0);
    expect((await page.locator('body').innerText()).match(/desk/gi)).toEqual(['Desk']);
    await axeCheck(page);

    // The browser asks before it goes with words not yet copied; and no more once they are.
    const asked: string[] = [];
    page.on('dialog', (dialog) => {
      asked.push(dialog.type());
      void dialog.dismiss();
    });
    await page.getByRole('link', { name: 'Go to Your Own Space' }).click();
    await expect.poll(() => asked).toEqual(['beforeunload']);
    await expect(words).toBeVisible();
    await page.getByRole('button', { name: 'Copy: Your text' }).click();
    await expect(textIn(page.getByRole('main'), 'Copied')).toBeVisible();
    expect(await page.evaluate(() => navigator.clipboard.readText())).toBe('What the desk knew. And when.');
    await page.getByRole('link', { name: 'Go to Your Own Space' }).click();
    await expect(page).toHaveURL(new URL('research/notes', baseURL).href);
    await expect(page.getByRole('heading', { level: 1, name: 'All Notes' })).toBeVisible();
    expect(asked).toEqual(['beforeunload']);

    // Back is to an address of a team they aren't in, as for anyone else, and shows none of it.
    await page.goBack();
    await expect(page.getByRole('heading', { level: 1, name: 'You aren’t in this team' })).toBeVisible();
    await expect(textIn(page.locator('body'), /What the desk knew|Geneva/)).toHaveCount(0);
    expect(eli.problems).toEqual([]);
  } finally {
    await eli.context.close();
    await deleteTeam(browser, baseURL, geneva);
  }
});

test('a page of a team left open finds by itself that its reader has been taken out', async ({ browser, baseURL }) => {
  const geneva = await makeTeam(browser, baseURL, 'Geneva Desk', { vida: 'viewer' });
  const vida = await visitor(browser, baseURL, 'vida', /status of 404/);
  const { page } = vida;
  try {
    await as(browser, baseURL, 'maren', (hers) => makeNote(hers, geneva, 'What the desk knew.'));
    await page.clock.install();
    await page.goto(`teams/${geneva}/research/notes`);
    await expect(textIn(page.getByRole('main'), /What the desk knew\./)).toBeVisible();
    await setRole(browser, baseURL, geneva, 'vida', null);
    await aMinutePasses(page);
    await expect(page.getByRole('heading', { level: 1, name: 'You’re no longer in Geneva Desk' })).toBeVisible();
    await expect(textIn(page.locator('body'), /What the desk knew/)).toHaveCount(0);
    // There was nothing they were writing.
    await expect(page.getByRole('main').getByRole('textbox')).toHaveCount(0);
    expect(vida.problems).toEqual([]);
  } finally {
    await vida.context.close();
    await deleteTeam(browser, baseURL, geneva);
  }
});

test('a page the browser kept whole shows nothing of a team its reader has been taken out of meanwhile', async ({ playwright, browser, browserName, baseURL }) => {
  test.skip(browserName !== 'chromium', 'starts a Chromium of its own');
  const geneva = await makeTeam(browser, baseURL, 'Geneva Desk', { eli: 'editor' });
  // Playwright's Chromium keeps no page whole, unless it is started so; a reader's does.
  const keeping = await playwright.chromium.launch({ channel: 'chromium', ignoreDefaultArgs: ['--disable-back-forward-cache'] });
  try {
    await as(browser, baseURL, 'maren', (hers) => makeNote(hers, geneva, 'What the desk knew.'));
    const page = await (await keeping.newContext({ baseURL })).newPage();
    // What is drawn of a page brought back, at each of its frames: whether it was, and whether it showed the team's note.
    await page.addInitScript(() => {
      window.addEventListener('pageshow', (event) => {
        if (!event.persisted) return;
        const seen = new Set<string>();
        const frame = () => {
          const clear = getComputedStyle(document.documentElement).opacity === '0';
          seen.add(clear ? 'nothing' : document.body.innerText.includes('What the desk knew') ? 'the note' : 'the page without it');
          (window as unknown as { frusSeen: string[] }).frusSeen = [...seen];
          requestAnimationFrame(frame);
        };
        frame();
      });
    });
    await signIn(page, 'eli', `teams/${geneva}/research/notes`);
    await expect(textIn(page.getByRole('main'), /What the desk knew\./)).toBeVisible();
    await page.goto('settings/account');
    await settled(page);
    await setRole(browser, baseURL, geneva, 'eli', null);
    await page.goBack({ waitUntil: 'commit' });
    await expect(page.getByRole('heading', { level: 1, name: 'You’re no longer in Geneva Desk' })).toBeVisible();
    const seen = await page.evaluate(() => (window as unknown as { frusSeen?: string[] }).frusSeen);
    expect(seen, 'it was kept, and brought back').toContain('nothing');
    expect(seen).not.toContain('the note');
  } finally {
    await keeping.close();
    await deleteTeam(browser, baseURL, geneva);
  }
});

test('someone made a viewer while they write keeps what they wrote, is told why it can’t be saved, and then what they may do', async ({ browser, baseURL }) => {
  const geneva = await makeTeam(browser, baseURL, 'Geneva Desk', { eli: 'editor' });
  const eli = await visitor(browser, baseURL, 'eli', /status of 403/);
  const { page } = eli;
  try {
    await makeNote(page, geneva, 'What the desk knew.');
    await page.clock.install();
    const { editor, body } = await writeOn(page, geneva, 'What the desk knew.', ' And when.');
    await setRole(browser, baseURL, geneva, 'eli', 'viewer');
    await editor.getByRole('button', { name: 'Save' }).click();
    await expect(editor.getByRole('alert')).toHaveText(
      'You can read the research in Geneva Desk, but you can’t change it. Ask one of the team’s managers to make you an editor.',
    );
    await aMinutePasses(page);
    // The header says it at once, and the editor stays, with their words, until they are done with it.
    await expect(textIn(page.getByRole('banner'), 'View only')).toBeVisible();
    await expect(body).toHaveText('What the desk knew. And when.');
    await expect(roleLine(page)).toHaveCount(0);
    await axeCheck(page);
    await editor.getByRole('button', { name: 'Discard' }).click();
    await page.getByRole('alertdialog').getByRole('button', { name: 'Discard Changes' }).click();
    await page.clock.runFor(1_000);
    await expect(roleLine(page)).toHaveText('You’re now a viewer in Geneva Desk. You can read its research, but you can’t change it.');
    // The note opens to be read.
    await page.getByRole('button', { name: /^What the desk knew\./ }).click();
    await expect(page.getByRole('dialog').getByRole('button', { name: 'Save' })).toHaveCount(0);
    await axeCheck(page);
    await page.keyboard.press('Escape');

    await setRole(browser, baseURL, geneva, 'eli', 'manager');
    await aMinutePasses(page);
    await page.clock.runFor(1_000);
    await expect(roleLine(page)).toHaveText('You’re now a manager of Geneva Desk. You can also run the team, in Settings ▸ Members.');
    await expect(textIn(page.getByRole('banner'), 'View only')).toHaveCount(0);
    // It has been read once they go on.
    await page.getByRole('link', { name: 'Settings' }).click();
    await expect(page.getByRole('heading', { level: 1, name: 'Tags' })).toBeVisible();
    await expect(roleLine(page)).toHaveCount(0);
    await expect(page.getByRole('button', { name: 'New Tag…' })).toBeVisible();
    expect(eli.problems).toEqual([]);
  } finally {
    await eli.context.close();
    await deleteTeam(browser, baseURL, geneva);
  }
});
