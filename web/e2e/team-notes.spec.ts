// S40a's done-when (docs/PLAN.md), with the cast (cast.ts), in two teams of this spec's own, Rome Desk and Oslo Desk, which Maren
// manages and which are deleted after. Eli, of both, reads in their own space what each has on a document, after their own
// notes, by keyboard and with axe: each team's under its name, each note with its writer, a long one opened, a section folded
// and left so. A note's link opens it in the team's space, in view and focused, on a phone's width as well, and Back returns
// to where the reader was: on a page the browser kept whole, to the note's link, where it stood; and on one it loads again, to
// the document with its rail open. A team the reader is in no longer, since it was deleted or they were taken out of it, takes
// its notes from their rail: on Back to a page loaded again; on Back to one kept whole, which has them at no frame that is drawn;
// and within a minute from one left in view (S39c). The last two say why, and the focus goes on there. Names of any length,
// written either way, stay within the rail. And Nell, in no team, sees none, and their browser asks for none.
// scripts/compose-smoke --e2e runs it with FRUS_E2E_TEAMS, on its server with accounts, under a path and at the root.
import type { Browser, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { as, deleteTeam, makeTeam, password, setRole, signIn, visitor } from './cast';
import { expect, test, textIn } from './fixtures';
import { tabTo } from './keyboard';
import { getJSON, send } from './notes';
import { settled, volume } from './routes';

test.skip(!password, 'needs FRUS_E2E_PASSWORD, as scripts/compose-smoke gives it');

const document1 = `doc/${volume}/d1`;
const beside = `${document1}?rail=research`;
/** What the server answers the rail's one request with. */
const route = `api/v1/me/volumes/${volume}/documents/d1/team-notes`;

const long = `The desk's reading of the first letter. ${Array.from({ length: 90 }, (_, at) => `Point ${at + 1}.`).join(' ')} And that is all of it.`;

/** The ids of the teams, and of each note, by a word of its own. */
let [rome, oslo] = ['', ''];
const ids: Record<string, string> = {};

/** A note on the volume's first document in the space whose routes are at `root`, from the page of whoever writes it. */
async function write(page: Page, root: string, bodyText: string): Promise<string> {
  const note = await send(page, 'POST', `${root}/volumes/${volume}/documents/d1/notes`, { bodyText, runs: null, userTagIds: [], projectIds: [], selectedSummaryIds: [] });
  return (note as { id: string }).id;
}

/**
 * Does `what` with Bern Desk, a team made for one test, where `member` edits and Maren has written a note on the document, and
 * with what ends that: they are taken out of it, or it is deleted. It is deleted after in any case.
 */
async function withATeamThatGoes(browser: Browser, baseURL: string | undefined, member: string, how: 'taken out' | 'deleted', what: (goes: () => Promise<void>) => Promise<void>) {
  const bern = await makeTeam(browser, baseURL, 'Bern Desk', { [member]: 'editor' });
  let there = true;
  const deleted = async () => {
    await deleteTeam(browser, baseURL, bern);
    there = false;
  };
  try {
    await as(browser, baseURL, 'maren', (page) => write(page, `api/v1/spaces/${bern}`, 'What the desk knew.'));
    await what(how === 'deleted' ? deleted : () => setRole(browser, baseURL, bern, member, null));
  } finally {
    if (there) await deleted();
  }
}
/** What stands where its notes did. */
const whyGone = (page: Page) => textIn(rail(page), 'You’re no longer in Bern Desk, so its notes aren’t shown here.');

const rail = (page: Page) => page.getByRole('complementary', { name: 'Research' });
/** What opens and closes a team's notes in it. */
const section = (page: Page, team: string) => rail(page).getByRole('button', { name: new RegExp(`^Notes in ${team}, `) });
/** A team's note there, by its text. */
const row = (page: Page, text: string) => rail(page).locator('li.team-note').filter({ hasText: text });
/** The note's row in the rail of its team's own space. */
const named = (page: Page) => rail(page).locator('button.note-row[aria-current="true"]');
const inTeam = (team: string, note: string) => `teams/${team}/${document1}?rail=research&researchNote=${note}`;
const switcher = (page: Page, name: string) => page.getByRole('banner').getByRole('button', { name });

/** Holds that the page is one the browser had kept whole, which says so as it comes back; or says why the browser hadn't. */
async function expectKept(page: Page) {
  const why = await page.evaluate(() => JSON.stringify((performance.getEntriesByType('navigation')[0] as { notRestoredReasons?: unknown } | undefined)?.notRestoredReasons));
  await expect(page.locator('html[data-kept]'), `not kept: ${why}`).toHaveCount(1);
}

// For what several of the cast do in turn, each in a browser of their own, and for axe's readings of a whole page.
const unhurried = 90_000;

test.beforeAll(async ({ browser, baseURL }) => {
  test.setTimeout(unhurried);
  rome = await makeTeam(browser, baseURL, 'Rome Desk', { eli: 'editor', vida: 'viewer' });
  oslo = await makeTeam(browser, baseURL, 'Oslo Desk', { eli: 'viewer' });
  await as(browser, baseURL, 'maren', async (page) => {
    ids.reply = await write(page, `api/v1/spaces/${rome}`, 'Who drafted the reply?');
    ids.long = await write(page, `api/v1/spaces/${oslo}`, long);
  });
  await as(browser, baseURL, 'eli', async (page) => {
    ids.answer = await write(page, `api/v1/spaces/${rome}`, 'The embassy did, by the second letter.');
    ids.own = await write(page, 'api/v1/me', 'My own reading of it.');
  });
});
test.afterAll(async ({ browser, baseURL }) => {
  test.setTimeout(unhurried);
  if (ids.own) await as(browser, baseURL, 'eli', (page) => send(page, 'DELETE', `api/v1/me/notes/${ids.own}`));
  for (const team of [rome, oslo]) if (team) await deleteTeam(browser, baseURL, team);
});

test('reads each team’s notes beside their own by keyboard, opens one in the team, and comes back', async ({ page, baseURL }) => {
  test.setTimeout(unhurried);
  const asked: string[] = [];
  page.on('request', (request) => {
    const { pathname } = new URL(request.url());
    if (/team-notes|\/spaces\//.test(pathname)) asked.push(pathname.replace(/^.*(?=api\/v1\/)/, ''));
  });
  await signIn(page, 'eli', beside);
  await expect(section(page, 'Rome Desk')).toBeVisible();
  // Their own first, then each team's by its name, and one request for all of them.
  await expect(rail(page).getByRole('heading', { level: 3 })).toHaveText([/^▾Summary/, /^▾Notes1$/, /^▾Notes in Oslo Desk1$/, /^▾Notes in Rome Desk2$/, /Highlights/, /Tags/, /Collections/, /Classification/]);
  await expect(row(page, 'Who drafted the reply?').locator('.team-note-by')).toHaveText(/^maren · /);
  await expect(row(page, 'The embassy did').locator('.team-note-by')).toHaveText(/^eli · /);
  await settled(page);
  expect(asked).toEqual([route]);
  await axeCheck(page);

  // A section folded stays so, and the other's as it was.
  await rail(page).getByRole('button', { name: 'Notes, 1 note' }).focus();
  await tabTo(page, section(page, 'Oslo Desk'));
  await page.keyboard.press('Enter');
  await expect(section(page, 'Oslo Desk')).toHaveAttribute('aria-expanded', 'false');
  await expect(textIn(rail(page), /The desk's reading of the first letter\./)).toHaveCount(0);
  await page.reload();
  await expect(section(page, 'Rome Desk')).toHaveAttribute('aria-expanded', 'true');
  await expect(section(page, 'Oslo Desk')).toHaveAttribute('aria-expanded', 'false');
  await section(page, 'Oslo Desk').focus();
  await page.keyboard.press('Enter');

  // A long note's opening, and the rest of it.
  const text = row(page, "The desk's reading").locator('.team-note-text');
  await expect(text).toHaveText(/^The desk's reading .*…$/);
  await tabTo(page, rail(page).getByRole('button', { name: 'Show More' }));
  await page.keyboard.press('Enter');
  await expect(text).toHaveText(long);
  await expect(rail(page).getByRole('button', { name: 'Show Less' })).toBeFocused();
  await axeCheck(page);

  // A note of Rome Desk's, in its place there, to change with the version and the role that space holds it by.
  await tabTo(page, row(page, 'Who drafted the reply?').getByRole('link', { name: 'Open in Rome Desk' }));
  await page.keyboard.press('Enter');
  await expect(switcher(page, 'Team: Rome Desk')).toBeVisible();
  expect(page.url()).toBe(new URL(inTeam(rome, ids.reply!), baseURL).href);
  await expect(named(page)).toHaveText(/^Who drafted the reply\?/);
  await expect(named(page)).toBeFocused();
  await expect(named(page)).toBeInViewport({ ratio: 1 });
  await expect(section(page, 'Rome Desk')).toHaveCount(0);
  await settled(page);
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(page.getByRole('dialog', { name: 'Edit Note' }).getByRole('textbox', { name: 'Research note body' })).toHaveText('Who drafted the reply?');
  await page.keyboard.press('Escape');
  await expect(page.getByRole('dialog')).toHaveCount(0);

  await page.goBack();
  await expect(switcher(page, 'Your Own Space')).toBeVisible();
  expect(page.url()).toBe(new URL(beside, baseURL).href);
  await expect(row(page, 'Who drafted the reply?')).toBeVisible();
});

test('opens a team’s note in view and focused where the rail covers the text, as on a phone', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 700 });
  await signIn(page, 'eli', beside);
  await row(page, 'The embassy did').getByRole('link', { name: 'Open in Rome Desk' }).click();
  await expect(switcher(page, 'Team: Rome Desk')).toBeVisible();
  await expect(named(page)).toHaveText(/^The embassy did/);
  await expect(named(page)).toBeFocused();
  await expect(named(page)).toBeInViewport({ ratio: 1 });
  await settled(page);
  await axeCheck(page);
});

test('comes back to the note they opened, on a page the browser kept whole', async ({ playwright, browserName, baseURL }) => {
  test.skip(browserName !== 'chromium', 'starts a Chromium of its own');
  test.setTimeout(unhurried);
  // Playwright's Chromium keeps no page whole, unless it is started so; a reader's does.
  const browser = await playwright.chromium.launch({ channel: 'chromium', ignoreDefaultArgs: ['--disable-back-forward-cache'] });
  try {
    const page = await (await browser.newContext({ baseURL, viewport: { width: 1280, height: 600 } })).newPage();
    // Once it is brought back: what says that a team has gone, its notes' answer and the list of teams, half a second after the
    // rest; and whether the first frame that draws any of the page has a note of that team's.
    await page.addInitScript(() => {
      const { fetch } = window;
      const kept = () => document.documentElement.hasAttribute('data-kept');
      window.fetch = async (...asked) => {
        const answer = await fetch(...asked);
        if (kept() && /\/(?:team-notes|me\/spaces)$/.test(String(asked[0]))) await new Promise((next) => setTimeout(next, 500));
        return answer;
      };
      window.addEventListener('pageshow', (event) => {
        if (!event.persisted) return;
        document.documentElement.setAttribute('data-kept', '');
        const frame = () => {
          if (getComputedStyle(document.documentElement).opacity === '0') requestAnimationFrame(frame);
          else document.documentElement.setAttribute('data-first-drawn', document.body.textContent.includes('What the desk knew') ? 'with the note' : 'without it');
        };
        frame();
      });
    });
    const stands = () => page.evaluate(() => window.scrollY);
    await signIn(page, 'eli', beside);
    const link = row(page, 'Who drafted the reply?').getByRole('link', { name: 'Open in Rome Desk' });
    // A page left with a request on its way isn't kept.
    await expect(link).toBeVisible();
    await settled(page);
    await link.focus();
    const stood = await stands();
    expect(stood).toBeGreaterThan(0);
    await page.keyboard.press('Enter');
    await expect(named(page)).toBeFocused();
    await page.goBack({ waitUntil: 'commit' });
    await expect(switcher(page, 'Your Own Space')).toBeVisible();
    await expectKept(page);
    await settled(page);
    await expect(link).toBeFocused();
    expect(await stands()).toBe(stood);

    // From a note of a team they have been taken out of meanwhile, the page is read again: its notes go, and the focus goes on.
    await withATeamThatGoes(browser, baseURL, 'eli', 'taken out', async (goes) => {
      await page.goto(beside);
      await expect(section(page, 'Bern Desk')).toBeVisible();
      await settled(page);
      await row(page, 'What the desk knew.').getByRole('link', { name: 'Open in Bern Desk' }).press('Enter');
      await expect(named(page)).toBeFocused();
      await goes();
      await page.goBack({ waitUntil: 'commit' });
      await expect(section(page, 'Bern Desk')).toHaveCount(0);
      await expectKept(page);
      await expect(textIn(page.locator('body'), /What the desk knew/)).toHaveCount(0);
      await expect(whyGone(page)).toBeVisible();
      await expect(section(page, 'Oslo Desk')).toBeFocused();
      await expect(row(page, 'Who drafted the reply?')).toBeVisible();
      await expect(page.locator('html')).toHaveAttribute('data-first-drawn', 'without it');
    });
  } finally {
    await browser.close();
  }
});

test('shows none of the notes of a team that has gone, from then on', async ({ browser, baseURL }) => {
  test.setTimeout(unhurried);
  const vida = await visitor(browser, baseURL, 'vida', /status of 404/);
  const { page } = vida;
  const teams = async () => (await getJSON<{ teams: { name: string }[] }>(page, route)).teams.map((team) => team.name);
  try {
    await withATeamThatGoes(browser, baseURL, 'vida', 'deleted', async (goes) => {
      await page.goto(beside);
      await expect(row(page, 'Who drafted the reply?')).toBeVisible();
      expect(await teams()).toEqual(['Bern Desk', 'Rome Desk']);
      await row(page, 'What the desk knew.').getByRole('link', { name: 'Open in Bern Desk' }).click();
      await expect(named(page)).toBeFocused();
      await goes();
      expect(await teams()).toEqual(['Rome Desk']);

      await page.goBack();
      await expect(switcher(page, 'Your Own Space')).toBeVisible();
      await expect(row(page, 'Who drafted the reply?')).toBeVisible();
      await settled(page);
      await expect(textIn(page.locator('body'), /Bern Desk|What the desk knew/)).toHaveCount(0);
      // The note's address, which they still have, is one of a team they are not in.
      await page.goForward();
      await expect(page.getByRole('heading', { level: 1, name: 'You aren’t in this team' })).toBeVisible();
      await expect(textIn(page.locator('body'), /Bern Desk|What the desk knew/)).toHaveCount(0);
      expect(vida.problems).toEqual([]);
    });
  } finally {
    await vida.context.close();
  }
});

test('takes the notes of a team they were taken out of from a page left in view within a minute, and says why', async ({ browser, baseURL }) => {
  test.setTimeout(unhurried);
  const vida = await visitor(browser, baseURL, 'vida');
  const { page } = vida;
  try {
    await page.clock.install();
    await withATeamThatGoes(browser, baseURL, 'vida', 'taken out', async (goes) => {
      await page.goto(beside);
      await row(page, 'What the desk knew.').getByRole('link', { name: 'Open in Bern Desk' }).focus();
      await goes();
      await page.clock.runFor(60_000);
      await expect(whyGone(page)).toBeVisible();
      await expect(textIn(page.locator('body'), /What the desk knew/)).toHaveCount(0);
      await expect(section(page, 'Rome Desk')).toBeFocused();
      await expect(row(page, 'Who drafted the reply?')).toBeVisible();
      await settled(page);
      await axeCheck(page);
      expect(vida.problems).toEqual([]);
    });
  } finally {
    await vida.context.close();
  }
});

test('keeps long names within the rail, and what follows a name after it, whichever way that is written', async ({ page }) => {
  await page.setViewportSize({ width: 320, height: 700 });
  const names = [['W'.repeat(60), 'M'.repeat(60)], ['שולחן ברלין', 'מאיה כהן']] as const;
  const teams = names.map(([name, writer], at) => {
    const version = { number: 1, madeBy: { id: 'writer', name: writer }, madeAt: null, changedBy: null, changedAt: null };
    const note = { id: `${at}0000000-0000-4000-8000-000000000000`, bodyText: 'x'.repeat(200), createdAt: null, lastModified: '2026-01-02T00:00:00.000Z', fromResearchDatabase: false, version };
    return { id: `team-${at}`, name, notes: [note] };
  });
  await page.route(/\/api\/v1\/me\/spaces$/, (route) => route.fulfill({ json: { spaces: teams.map(({ id, name }) => ({ id, name, kind: 'team', role: 'viewer' })) } }));
  await page.route(/\/team-notes$/, (route) => route.fulfill({ json: { volumeId: volume, documentId: 'd1', teams } }));
  await signIn(page, 'eli', beside);
  await expect(section(page, names[1][0])).toBeVisible();
  const past = await rail(page).evaluate((rail) => {
    const { right } = rail.getBoundingClientRect();
    const runsOver = (each: Element) => getComputedStyle(each).display !== 'inline' && each.scrollWidth > each.clientWidth + 1;
    return [...rail.querySelectorAll('[data-team], [data-team] *')].filter((each) => each.getBoundingClientRect().right > right + 1 || runsOver(each)).map((each) => each.outerHTML.slice(0, 90));
  });
  expect(past).toEqual([]);
  // The number of notes, and the time since each changed.
  for (const [line, last] of [[section(page, names[1][0]), '.badge'], [rail(page).locator('.team-note-by').last(), 'time']] as const) {
    const [end, start] = await line.evaluate((element, last) => {
      const follows = element.querySelector(last)!;
      const before = document.createRange();
      before.setStart(element, 0);
      before.setEndBefore(follows);
      return [Math.max(...[...before.getClientRects()].map((box) => box.right)), follows.getBoundingClientRect().left];
    }, last);
    expect(start, last).toBeGreaterThanOrEqual(end! - 1);
  }
});

test('shows someone in no team none, and asks for none', async ({ page }) => {
  const asked: string[] = [];
  page.on('request', (request) => asked.push(new URL(request.url()).pathname));
  await signIn(page, 'nell', beside);
  await expect(rail(page).getByRole('heading', { level: 3 })).toHaveText([/Summary/, /Notes/, /Highlights/, /Tags/, /Collections/, /Classification/]);
  await settled(page);
  expect(asked.filter((path) => path.endsWith('/documents/d1/notes'))).toHaveLength(1);
  expect(asked.filter((path) => path.includes('team-notes'))).toEqual([]);
});
