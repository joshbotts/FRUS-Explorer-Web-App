// S39a's done-when (docs/PLAN.md), with the cast (cast.ts), in a team of this spec's own, Vienna Desk, which Maren manages,
// Erin and Eli edit and Vida views, and which is deleted after. An editor walks every route in the team's space, each page
// working as it does in one's own, with axe, and each of its requests to the space the page stands in. A record whose id is
// in two spaces, as an import leaves it, shows each space its own words, however the reader goes from one to the other, with
// the browser's own cache on, which a test that intercepts a request would turn off; and whoever signs in next at the same
// browser is shown none of them, by Back to a page read again or to one the browser kept whole, or on the page that was left
// open in another tab, whether or not its reader has signed out since, or in the tab they signed out in. Two members change one note
// at once, and neither loses a word. The header's switcher opens the same page of another space, by keyboard; what was typed
// just before is saved, by the switcher and by the browser's own Back; and a checklist, which a reload ends, is as its reader
// left it as they come back from another space. A link a teammate sends opens its page once its reader has signed in. Someone
// whose team goes while they write keeps what they wrote, and is led to their own space; a viewer's note is refused in the
// server's words, and kept. And someone in no team sees no switcher, and asks for nothing of any.
// scripts/compose-smoke --e2e runs it with FRUS_E2E_TEAMS, on its server with accounts, under a path and at the root.
import type { BrowserContext, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { as, deleteTeam, makeTeam, password, signIn, signOut, visitor } from './cast';
import { expect, test, textIn } from './fixtures';
import { backTabTo, tabTo } from './keyboard';
import { type Kept, kept, lists, removeNew } from './leftovers';
import { getJSON, send, settle } from './notes';
import { type Made, makeResearch, routes, settled, volume } from './routes';
import { comeBack, keepsAPageToItsReader, keepsNothingInTheTab, type Person } from './sharedBrowser';

test.skip(!password, 'needs FRUS_E2E_PASSWORD, as scripts/compose-smoke gives it');

type Cookies = Awaited<ReturnType<BrowserContext['cookies']>>;

const basePath = new URL(process.env.FRUS_E2E_BASE_URL ?? 'http://localhost:8080/').pathname.replace(/\/?$/, '/');

/** Vienna Desk's id. */
let vienna = '';
/** The path of the API's routes for it. */
const team = () => `api/v1/spaces/${vienna}`;
/** The address of `page` in it. */
const inTeam = (page: string) => `teams/${vienna}/${page}`;
const switcher = (page: Page, name: string) => page.getByRole('banner').getByRole('button', { name });

test.beforeAll(async ({ browser, baseURL }) => {
  vienna = await makeTeam(browser, baseURL, 'Vienna Desk', { erin: 'editor', eli: 'editor', vida: 'viewer' });
});
test.afterAll(async ({ browser, baseURL }) => {
  if (vienna) await deleteTeam(browser, baseURL, vienna);
});

// ─── Every route ────────────────────────────────────────────────────────────

/** The paths under api/v1/me that are the person's own in every space: all else there is a space's. */
const personal =
  /^api\/v1\/me(?:$|\/(?:history(?:$|\/(?:appendix|sessions|(?:documents|exports|searches)\/[^/]+)$)|people\/|preferences(?:\/|$)|secrets(?:\/|$)|semantic-feedback(?:\/|$)|spaces$|volumes\/[^/]+\/documents\/[^/]+\/classification$))/;
/** The routes that take no space from the header. */
const headerless = /^api\/v1\/(?:me|spaces|admin|auth|nara)(?:\/|$)/;
/** The reader's page, which is the same for everyone: the app asks for it as its frame does. */
const readersPage = /^api\/v1\/volumes\/[^/]+\/(?:documents|sections)\/[^/]+\/html$/;

/** The requests `page` makes of a wrong space, or that name none, in Vienna Desk's, from now on. */
function wronglyAsked(page: Page): string[] {
  const wrong: string[] = [];
  page.on('request', (request) => {
    // A frame's page asks for its own scripts and pictures, with no session.
    if (request.frame() !== page.mainFrame()) return;
    const path = new URL(request.url()).pathname.slice(basePath.length);
    if (!path.startsWith('api/v1/')) return;
    const named = request.headers()['x-frus-space'] ?? null;
    const right = headerless.test(path)
      ? named === null && (!path.startsWith('api/v1/me') || personal.test(path)) && (!path.startsWith('api/v1/spaces/') || path.startsWith(`${team()}/`))
      : named === vienna || (named === null && readersPage.test(path));
    if (!right) wrong.push(`${request.method()} ${path}, in ${named ?? 'no space'}`);
  });
  return wrong;
}

test.describe('every route, as an editor of a team', () => {
  // Erin is an admin too, so that Administration, which is the same in every space, is walked with the rest.
  let session: Cookies = [];
  let made: Made;

  test.beforeAll(({ browser, baseURL }) =>
    as(browser, baseURL, 'erin', async (page) => {
      await page.goto(inTeam('collections'));
      made = await makeResearch(page, team());
      session = await page.context().cookies();
    }),
  );
  // What the walk opened is in Erin's own history. Its research goes too, since the next tests look for the same words.
  test.afterAll(({ browser, baseURL }) =>
    as(browser, baseURL, 'erin', async (page) => {
      for (const path of Object.values(lists).map((path) => path.replace('api/v1/me', team()))) {
        const { items } = await getJSON<{ items: { id: string }[] }>(page, path);
        for (const { id } of items) await send(page, 'DELETE', `${path}/${id}`);
      }
      await send(page, 'DELETE', 'api/v1/me/history');
    }),
  );

  test.beforeEach(({ context }) => context.addCookies(session));

  for (const [name, address] of routes) {
    test(name, async ({ page }) => {
      const wrong = wronglyAsked(page);
      await page.goto(inTeam(address(made)));
      await settled(page);
      await expect(switcher(page, 'Team: Vienna Desk')).toBeVisible();
      expect(await page.title()).toContain(' – Vienna Desk – ');
      expect(new URL(page.url()).pathname.startsWith(`${basePath}${inTeam('')}`), page.url()).toBe(true);
      // Its links to the app's pages stay in the team, but for one that says it leads to the reader's own space.
      const links = await page.locator('a[href]').evaluateAll((all) => all.map((link) => ({ to: (link as HTMLAnchorElement).href, says: link.textContent })));
      const pages = links.filter(({ to }) => to.startsWith(new URL(basePath, page.url()).href) && !to.includes('#') && !to.includes('/api/v1/'));
      expect(pages.length).toBeGreaterThan(0);
      expect(pages.filter(({ to, says }) => !new URL(to).pathname.startsWith(`${basePath}${inTeam('')}`) && !says.includes('Your Own Space'))).toEqual([]);
      expect(wrong).toEqual([]);
      await axeCheck(page);
    });
  }
});

// ─── One id in two spaces ───────────────────────────────────────────────────

test.describe('records of one id in a person’s own space and in a team’s, with words of their own in each', () => {
  let session: Cookies = [];
  let made: Made;
  let before: Kept | null = null;

  test.beforeAll(async ({ browser, baseURL }) => {
    // Eli's research, by their own export, which Maren imports into the team with other words: an import keeps the ids.
    const file = await as(browser, baseURL, 'eli', async (page) => {
      before = await kept(page);
      made = await makeResearch(page);
      session = await page.context().cookies();
      return (await page.request.get('api/v1/me/export')).text();
    });
    const words = file
      .replaceAll('Sweep: ', 'Desk: ')
      .replaceAll('whose tone the second keeps', 'whose tone the desk hears otherwise')
      .replaceAll('Who wrote first, and why?', 'Who answered first, and why?')
      .replaceAll('The first letters', 'The desk’s letters');
    await as(browser, baseURL, 'maren', async (page) => {
      const begun = (await send(page, 'POST', `${team()}/import`, JSON.parse(words))) as { id: string };
      await expect
        .poll(async () => (await getJSON<{ state: string }>(page, `${team()}/import/${begun.id}`)).state, { timeout: 30_000 })
        .toBe('succeeded');
    });
  });
  test.afterAll(({ browser, baseURL }) => as(browser, baseURL, 'eli', async (page) => before && removeNew(page, before)));

  test.beforeEach(async ({ context, page }) => {
    await context.addCookies(session);
    // Each page's load event waits for `loaded`. Until that event, a browser gone back to a page answers what the page asks
    // for from what it kept of it, however old; after it, the server answers. An app's first requests are made on either
    // side of it, as it happens, and here all of them before.
    await page.addInitScript(() => {
      if (window !== window.top) return;
      document.addEventListener('DOMContentLoaded', () => {
        const frame = document.createElement('iframe');
        frame.id = 'held';
        frame.hidden = true;
        document.body.append(frame);
        frame.contentDocument!.open();
      });
    });
  });
  const unloaded = { waitUntil: 'commit' } as const;
  const loaded = (page: Page) => page.evaluate(() => (document.getElementById('held') as HTMLIFrameElement).contentDocument!.close());

  /** Each page that shows them, with words it shows of one's own space's, and the same of the team's. */
  const pages: [string, (made: Made) => string, string, string][] = [
    ['Tags', () => 'settings/tags', 'Sweep: letters', 'Desk: letters'],
    ['Projects', () => 'settings/projects', 'Sweep: the first winter', 'Desk: the first winter'],
    ['All Notes', () => 'research/notes', 'whose tone the second keeps', 'whose tone the desk hears otherwise'],
    ['a project', (made) => `projects/${made.project}`, 'Sweep: the first winter', 'Desk: the first winter'],
    ['Collections', () => 'collections', 'Sweep: letters on Berlin', 'Desk: letters on Berlin'],
    ['a collection', (made) => `collections/${made.collection}`, 'The first letters', 'The desk’s letters'],
    ['a corpus', (made) => `browse/corpora/${made.corpus}`, 'Sweep: treaties', 'Desk: treaties'],
    ['a scope', (made) => `browse/scopes/${made.scope}`, 'Sweep: Vienna', 'Desk: Vienna'],
    ['an Archives Visit', (made) => `visits/${made.visit}`, 'Sweep: College Park', 'Desk: College Park'],
    ['a document’s notes and tags', () => `doc/${volume}/d1?rail=research`, 'whose tone the second keeps', 'whose tone the desk hears otherwise'],
    ['a search by a tag', (made) => `search?keywords=letter&userTagIds=${made.tag}`, 'Sweep: letters', 'Desk: letters'],
    // Each of these is asked for at one address in both spaces, which the header alone tells apart.
    ['a search for a word of the team’s note', () => 'search?keywords=otherwise', 'No Results', '1 document matches'],
    ['Series Maps, by a tag', (made) => `analytics/semantic?scopeRecord=tag:${made.tag}`, 'Sweep: letters', 'Desk: letters'],
  ];

  for (const [name, address, own, theirs] of pages) {
    test(name, async ({ page }) => {
      test.setTimeout(60_000);
      // Whether the page has ever held a word of the other space's, for a moment or for good.
      await page.addInitScript((prefix) => {
        const other = location.pathname.startsWith(prefix) ? /Sweep: |the second keeps|Who wrote first|The first letters/ : /Desk: |the desk hears|Who answered first|The desk’s letters/;
        const seen = ((window as unknown as { frusSeen: string[] }).frusSeen = [] as string[]);
        const look = () => {
          const fields = [...document.querySelectorAll('input, textarea')].map((field) => (field as HTMLInputElement).value);
          const found = other.exec([document.title, document.body?.textContent ?? '', ...fields].join('\n'));
          if (found && !seen.includes(found[0])) seen.push(found[0]);
        };
        new MutationObserver(look).observe(document, { childList: true, subtree: true, characterData: true, attributes: true });
      }, `${basePath}${inTeam('')}`);
      const shows = async (words: string, at: string) => {
        await settled(page);
        const text = () =>
          page.evaluate(() => [document.body.innerText, ...[...document.querySelectorAll('input, textarea')].map((field) => (field as HTMLInputElement).value)].join('\n'));
        await expect.poll(text, { message: at }).toContain(words);
        expect(await page.evaluate(() => (window as unknown as { frusSeen: string[] }).frusSeen), at).toEqual([]);
        await loaded(page);
      };
      const path = address(made);
      await page.goto(path, unloaded);
      await shows(own, 'one’s own');
      await page.goto(inTeam(path), unloaded);
      await shows(theirs, 'the team’s');
      await page.goBack(unloaded);
      await shows(own, 'Back, to one’s own');
      await page.goForward(unloaded);
      await shows(theirs, 'Forward, to the team’s');
      await page.reload(unloaded);
      await shows(theirs, 'the team’s, read again');
    });
  }

  test('to someone else who signs in at the same browser, none of the last reader’s', async ({ page }) => {
    await page.goto('settings/tags', unloaded);
    await expect(textIn(page.locator('main'), 'Sweep: letters')).toBeVisible();
    await loaded(page);
    await page.goto(inTeam('settings/tags'), unloaded);
    await expect(textIn(page.locator('main'), 'Desk: letters')).toBeVisible();
    await loaded(page);
    await signOut(page);
    // Otis is in no team of Eli's.
    await page.getByLabel('Name').fill('otis');
    await page.getByLabel('Password').fill(password);
    await page.getByLabel('Password').press('Enter');
    await expect(page.getByRole('heading', { level: 1, name: 'You aren’t in this team' })).toBeVisible();
    await page.goBack(unloaded);
    await settled(page);
    await expect(textIn(page.getByRole('banner'), 'Signed in as otis')).toBeVisible();
    await expect(page.getByRole('heading', { level: 1, name: 'Tags' })).toBeVisible();
    await expect(textIn(page.locator('body'), /Sweep: |Desk: /)).toHaveCount(0);
    await loaded(page);
    await signOut(page);
  });

  test('from a page the browser kept whole, as it was for the same person, and nothing of it for someone else', async ({ playwright, browserName, baseURL }) => {
    test.skip(browserName !== 'chromium', 'starts a Chromium of its own');
    // Playwright's Chromium keeps no page whole, unless it is started so; a reader's does.
    const browser = await playwright.chromium.launch({ channel: 'chromium', ignoreDefaultArgs: ['--disable-back-forward-cache'] });
    try {
      const page = await (await browser.newContext({ baseURL })).newPage();
      // What is drawn of a page brought back, at each of its frames until it goes, and of a dialog, which is drawn over it.
      await page.addInitScript(() => {
        window.addEventListener('pageshow', (event) => {
          if (!event.persisted) return;
          const frames: string[] = [];
          const clear = (element: Element, part?: string) => getComputedStyle(element, part).opacity === '0';
          const frame = () => {
            const dialogs = [...document.querySelectorAll('dialog[open]')];
            const nothing = clear(document.documentElement) && dialogs.every((dialog) => clear(dialog) && clear(dialog, '::backdrop'));
            frames.push((nothing ? 'nothing' : (document.querySelector('.signed-in')?.textContent ?? '')) + (dialogs.length > 0 ? ', a dialog open' : ''));
            localStorage.setItem('frames', JSON.stringify(frames));
            requestAnimationFrame(frame);
          };
          frame();
        });
      });
      const frames = () => page.evaluate(() => JSON.parse(localStorage.getItem('frames') ?? '[]') as string[]);
      const back = () => page.goBack({ waitUntil: 'commit' });

      await signIn(page, 'eli', inTeam(`projects/${made.project}`));
      const question = page.getByRole('textbox', { name: 'Research question' });
      await question.fill('Who answered first, and how?');
      await page.goto('settings/account');
      await settled(page);
      await back();
      await expect(question).toHaveValue('Who answered first, and how?');
      await expect(question).toBeFocused();
      await expect.poll(async () => (await frames()).at(-1)).toContain('Signed in as eli');

      await page.goto(inTeam('settings/tags'));
      await expect(textIn(page.locator('main'), 'Desk: letters')).toBeVisible();
      await page.getByRole('button', { name: 'New Tag…' }).click();
      await page.getByRole('dialog').getByRole('textbox').first().fill('Desk: what Eli was writing');
      await page.goto('settings/account');
      await signOut(page);
      await page.getByLabel('Name', { exact: true }).fill('otis');
      await page.getByLabel('Password').fill(password);
      await page.getByLabel('Password').press('Enter');
      await expect(textIn(page.getByRole('banner'), 'Signed in as otis')).toBeVisible();
      await page.evaluate(() => localStorage.removeItem('frames'));
      await back();
      await expect(page.getByRole('heading', { level: 1, name: 'You aren’t in this team' })).toBeVisible();
      // It was kept, and brought back, and drawn at none of its frames.
      expect(new Set(await frames())).toEqual(new Set(['nothing, a dialog open']));
      await signOut(page);
    } finally {
      await browser.close();
    }
  });
});

// ─── Two people, one browser ────────────────────────────────────────────────

/** One of the cast, who signs in on whatever page `tab` is at once whoever is signed in there has signed out. */
const person = (name: string): Person => ({
  name,
  signIn: async (tab) => {
    if (tab.url() === 'about:blank') await tab.goto('settings/account');
    const signIn = tab.getByRole('heading', { level: 1, name: 'Sign In' });
    const button = tab.getByRole('button', { name: 'Sign Out' });
    await expect(signIn.or(button)).toBeVisible();
    if (await button.isVisible()) {
      await button.click();
      // The page the browser loads for it says where it is to a screen reader.
      await expect(signIn).toBeFocused();
    }
    await tab.getByLabel('Name', { exact: true }).fill(name);
    await tab.getByLabel('Password').fill(password);
    await tab.getByLabel('Password').press('Enter');
    await expect(textIn(tab.getByRole('banner'), `Signed in as ${name}`)).toBeVisible();
  },
  signInOver: async (tab) => {
    const answer = await tab.request.post('api/v1/auth/sign-in', { data: { name, password }, headers: { Origin: new URL(tab.url()).origin } });
    expect(answer.status()).toBe(200);
    await tab.reload();
    await expect(textIn(tab.getByRole('banner'), `Signed in as ${name}`)).toBeVisible();
  },
});

test('a page left open is its reader’s alone, whoever signs in in another tab', async ({ browser, baseURL }) => {
  test.setTimeout(90_000);
  const eli = await visitor(browser, baseURL, 'eli', /status of 403/);
  try {
    await keepsAPageToItsReader(eli.page, person('eli'), person('otis'));
    expect(eli.problems).toEqual([]);
  } finally {
    await eli.context.close();
  }
});

test('a page left open asks for a sign-in once its reader has signed out in another tab, but for a note half written on it', async ({ browser, baseURL }) => {
  const eli = await visitor(browser, baseURL, 'eli', /status of 403/);
  const { page } = eli;
  const other = await eli.context.newPage();
  const name = `Kept by eli, ${crypto.randomUUID().slice(0, 8)}`;
  const tag = (await send(page, 'POST', 'api/v1/me/tags', { name })) as { id: string };
  const signInPage = page.getByRole('heading', { level: 1, name: 'Sign In' });
  const signsOutElsewhere = async () => {
    await other.goto('settings/account');
    await signOut(other);
  };
  let written: { id: string } | undefined;
  try {
    // What he was writing stays, and is saved once he has signed in again.
    await page.goto('doc/frus1961-63v06/d1?rail=research');
    await page.getByRole('button', { name: 'Add Note', exact: true }).click();
    const editor = page.getByRole('dialog');
    const body = editor.getByRole('textbox', { name: 'Research note body' });
    await body.click();
    await settle(page);
    await page.keyboard.type(`Written by eli, ${name}`);
    await signsOutElsewhere();
    await comeBack(page);
    await editor.getByRole('button', { name: 'Save' }).click();
    await expect(editor.getByRole('alert')).toBeVisible();
    await expect(signInPage).toHaveCount(0);
    await expect(body).toHaveText(`Written by eli, ${name}`);
    await signIn(other, 'eli');
    await editor.getByRole('button', { name: 'Save' }).click();
    await expect(editor).toHaveCount(0);
    written = (await getJSON<{ items: { id: string; bodyText: string }[] }>(page, 'api/v1/me/notes')).items.find((note) => note.bodyText.includes(name));
    expect(written).toBeDefined();

    // The rest of what the page shows gives way to the sign-in page before anyone comes back to it, the other tab having told it,
    // and is his again as he signs in on it.
    await page.goto('settings/tags');
    await expect(textIn(page.locator('main'), name)).toBeVisible();
    await page.evaluate(() => Object.assign(window, { stillThere: true }));
    await signsOutElsewhere();
    await expect(signInPage).toBeFocused();
    await expect(textIn(page.locator('body'), name)).toHaveCount(0);
    await person('eli').signIn(page);
    await expect(textIn(page.locator('main'), name)).toBeVisible();
    expect(await page.evaluate(() => 'stillThere' in window)).toBe(true);

    // For anyone else it is another page, whichever tab they sign in on.
    const loadedAnew = async () => {
      await expect(page.getByRole('heading', { level: 1, name: 'Tags' })).toBeFocused();
      expect(await page.evaluate(() => 'stillThere' in window)).toBe(false);
      await page.evaluate(() => Object.assign(window, { stillThere: true }));
    };
    await signsOutElsewhere();
    await expect(signInPage).toBeFocused();
    await person('otis').signIn(page);
    await loadedAnew();
    await expect(textIn(page.locator('body'), name)).toHaveCount(0);
    await signsOutElsewhere();
    await expect(signInPage).toBeFocused();
    await person('eli').signIn(other);
    await expect(textIn(page.getByRole('banner'), 'Signed in as eli')).toBeVisible();
    await loadedAnew();
    await expect(textIn(page.locator('main'), name)).toBeVisible();
    expect(eli.problems).toEqual([]);
  } finally {
    await person('eli').signIn(other);
    await send(other, 'DELETE', `api/v1/me/tags/${tag.id}`);
    if (written) await send(other, 'DELETE', `api/v1/me/notes/${written.id}`);
    await eli.context.close();
  }
});

test('whoever signs in next in the same tab finds nothing of what the last reader’s page held', async ({ page }) => {
  await signIn(page, 'eli');
  await keepsNothingInTheTab(page, person('eli'), person('otis'));
  await signOut(page);
});

// ─── Two members, one note ──────────────────────────────────────────────────

/** A note of a team's, Vienna Desk's unless `id` is another's, on the volume's first document. */
const makeNote = async (page: Page, bodyText: string, id = vienna) =>
  (await send(page, 'POST', `api/v1/spaces/${id}/volumes/${volume}/documents/d1/notes`, {
    bodyText,
    runs: null,
    userTagIds: [],
    projectIds: [],
    selectedSummaryIds: [],
  })) as { id: string };

/** The team's note `text` opened for editing at All Notes. */
async function openNote(page: Page, text: string, id = vienna) {
  await page.goto(`teams/${id}/research/notes`);
  await page.getByRole('button', { name: new RegExp(`^${text}`) }).click();
  const editor = page.getByRole('dialog', { name: 'Edit Note' });
  const body = editor.getByRole('textbox', { name: 'Research note body' });
  await expect(body).toHaveText(text);
  return { editor, body };
}

/** Puts `text` in place of what the note's body holds. */
async function write(page: Page, body: ReturnType<Page['getByRole']>, text: string) {
  await body.click();
  await settle(page);
  await page.keyboard.press('ControlOrMeta+A');
  await settle(page);
  await page.keyboard.type(text);
}

test('two members change one note at once, and neither loses a word', async ({ browser, baseURL }) => {
  const maren = await visitor(browser, baseURL, 'maren');
  const eli = await visitor(browser, baseURL, 'eli', /status of 409/);
  await maren.page.goto(inTeam('research/notes'));
  const note = await makeNote(maren.page, 'The first draft.');
  const stored = () => getJSON<{ bodyText: string; version: { number: number } }>(maren.page, `${team()}/notes/${note.id}`);
  try {
    const hers = await openNote(maren.page, 'The first draft.');
    const theirs = await openNote(eli.page, 'The first draft.');
    await write(maren.page, hers.body, 'What Maren found.');
    await hers.editor.getByRole('button', { name: 'Save' }).click();
    await expect(hers.editor).toHaveCount(0);

    // Eli's, written from before it, is not put over it: it stays in the editor, beside what Maren wrote.
    await write(eli.page, theirs.body, 'What Eli found.');
    await theirs.editor.getByRole('button', { name: 'Save' }).click();
    await expect(theirs.editor.getByRole('alert')).toContainText(/^maren changed this note at .*, after this page read it, so your change wasn’t saved\./);
    await expect(theirs.body).toHaveText('What Eli found.');
    await expect(textIn(theirs.editor.getByRole('region', { name: 'What the note says now' }), 'What Maren found.')).toBeVisible();
    expect((await stored()).bodyText).toBe('What Maren found.');
    await axeCheck(eli.page);

    // So Eli puts both in it.
    await write(eli.page, theirs.body, 'What Maren found. What Eli found.');
    await theirs.editor.getByRole('button', { name: 'Save' }).click();
    await expect(theirs.editor).toHaveCount(0);
    expect(await stored()).toMatchObject({ bodyText: 'What Maren found. What Eli found.', version: { number: 3 } });
    expect([...maren.problems, ...eli.problems]).toEqual([]);
  } finally {
    await send(maren.page, 'DELETE', `${team()}/notes/${note.id}`);
    await maren.context.close();
    await eli.context.close();
  }
});

// ─── From one space to another ──────────────────────────────────────────────

test('goes from one space to another by keyboard, to the same page, and says where it is', async ({ page, baseURL }) => {
  await signIn(page, 'eli', 'search?keywords=treaties');
  await settled(page);
  // From the heading, which has the focus once the reader is in, back up to the header.
  await backTabTo(page, switcher(page, 'Your Own Space'));
  await page.keyboard.press('Enter');
  const items = page.getByRole('menu', { name: 'Your Own Space' }).getByRole('menuitemradio');
  await expect(items).toHaveText([/^Your Own Space$/, /^Cuba Desk\s*Editor$/, /^Vienna Desk\s*Editor$/]);
  await expect(page.getByRole('menuitemradio', { checked: true })).toHaveText('Your Own Space');
  await axeCheck(page);
  await page.keyboard.press('End');
  await page.keyboard.press('Enter');
  await expect(switcher(page, 'Team: Vienna Desk')).toBeVisible();
  await settled(page);
  expect(page.url()).toBe(new URL(inTeam('search?keywords=treaties'), baseURL).href);
  await expect(page).toHaveTitle(/ – Vienna Desk – FRUS Explorer for Teams$/);
  await expect(page.getByRole('searchbox', { name: 'Search the documents' })).toHaveValue('treaties');
  await tabTo(page, switcher(page, 'Team: Vienna Desk'));
  await page.keyboard.press('Enter');
  await expect(page.getByRole('menuitemradio', { checked: true })).toHaveText(/^Vienna Desk/);
  await axeCheck(page);
  await page.keyboard.press('Home');
  await page.keyboard.press('Enter');
  await expect(switcher(page, 'Your Own Space')).toBeVisible();
  expect(page.url()).toBe(new URL('search?keywords=treaties', baseURL).href);
});

test('saves what was typed just before the reader goes to another space, by the switcher and by Back', async ({ page, baseURL }) => {
  await signIn(page, 'eli');
  const project = (await send(page, 'POST', `${team()}/projects`, { name: 'The quarantine' })) as { id: string };
  const question = async () => (await getJSON<{ researchQuestion?: string }>(page, `${team()}/projects/${project.id}`)).researchQuestion;
  try {
    await page.goto('research');
    await page.goto(inTeam(`projects/${project.id}`));
    const field = page.getByRole('textbox', { name: 'Research question' });
    await field.fill('Who turned the ships back?');
    await switcher(page, 'Team: Vienna Desk').click();
    await page.getByRole('menuitemradio', { name: 'Your Own Space' }).click();
    await expect(page).toHaveURL(new URL('research', baseURL).href);
    await expect(switcher(page, 'Your Own Space')).toBeVisible();
    expect(await question()).toBe('Who turned the ships back?');

    await page.goto(inTeam(`projects/${project.id}`));
    await expect(field).toHaveValue('Who turned the ships back?');
    await field.fill('Who gave the order?');
    await page.goBack();
    await expect(switcher(page, 'Your Own Space')).toBeVisible();
    await expect.poll(question).toBe('Who gave the order?');
  } finally {
    await send(page, 'DELETE', `${team()}/projects/${project.id}`);
  }
});

test('keeps a checklist while its reader is in another space, which has none, and until a reload', async ({ page }) => {
  await signIn(page, 'eli', 'search?keywords=treaties');
  const toggle = page.getByRole('button', { name: 'Checklist Mode' });
  const strip = page.getByRole('group', { name: 'Checklist Mode' });
  const go = async (from: string, to: string, arrived: string) => {
    await switcher(page, from).click();
    await page.getByRole('menuitemradio', { name: to }).click();
    await expect(switcher(page, arrived)).toBeVisible();
  };
  await toggle.click();
  await page.getByRole('button', { name: /^Mark Reviewed: / }).first().click();
  await expect(strip).toContainText('1 reviewed hidden');
  await go('Your Own Space', 'Vienna Desk', 'Team: Vienna Desk');
  await expect(toggle).toHaveAttribute('aria-pressed', 'false');
  await expect(strip).toHaveCount(0);
  await go('Team: Vienna Desk', 'Your Own Space', 'Your Own Space');
  await expect(strip).toContainText('1 reviewed hidden');
  await page.reload();
  await expect(toggle).toHaveAttribute('aria-pressed', 'false');
});

test('opens a link a teammate sends at its page in the team, once its reader has signed in', async ({ page }) => {
  await signIn(page, 'vida', inTeam('search?keywords=treaties'));
  await settled(page);
  expect(page.url()).toContain(inTeam('search?keywords=treaties'));
  await expect(switcher(page, 'Team: Vienna Desk')).toBeVisible();
  await expect(page.getByRole('searchbox', { name: 'Search the documents' })).toHaveValue('treaties');
});

// ─── Who may not, and who isn't there ───────────────────────────────────────

test('keeps what someone was writing as their team goes, says why, and leads to their own space', async ({ browser, baseURL }) => {
  // Deleted; a team a manager takes someone out of answers them as one that is gone (S39c).
  const geneva = await makeTeam(browser, baseURL, 'Geneva Desk', { eli: 'editor' });
  let there = true;
  const eli = await visitor(browser, baseURL, 'eli', /status of 404/);
  const { page } = eli;
  try {
    await page.goto(`teams/${geneva}/research/notes`);
    await makeNote(page, 'What the desk knew.', geneva);
    const { editor, body } = await openNote(page, 'What the desk knew.', geneva);
    await write(page, body, 'What the desk knew, and when.');
    await deleteTeam(browser, baseURL, geneva);
    there = false;
    await editor.getByRole('button', { name: 'Save' }).click();
    await expect(textIn(editor.getByRole('alert'), 'You are no longer in Geneva Desk, so this can’t be read or saved there.')).toBeVisible();
    await expect(body).toHaveText('What the desk knew, and when.');
    await axeCheck(page);

    // Once the editor is closed, the page under it says it too, with the way out.
    await editor.getByRole('button', { name: 'Discard' }).click();
    await page.getByRole('alertdialog').getByRole('button', { name: 'Discard Changes' }).click();
    const gone = page.getByRole('alert').filter({ hasText: 'You are no longer in Geneva Desk.' });
    await expect(gone).toBeVisible();
    await axeCheck(page);
    await gone.getByRole('link', { name: 'Go to Your Own Space' }).click();
    await expect(page).toHaveURL(new URL('research/notes', baseURL).href);
    await expect(page.getByRole('heading', { level: 1, name: 'All Notes' })).toBeVisible();
    await switcher(page, 'Your Own Space').click();
    await expect(page.getByRole('menuitemradio', { name: 'Vienna Desk' })).toBeVisible();
    await expect(page.getByRole('menuitemradio', { name: 'Geneva Desk' })).toHaveCount(0);
    expect(eli.problems).toEqual([]);
  } finally {
    await eli.context.close();
    if (there) await deleteTeam(browser, baseURL, geneva);
  }
});

test('says what the server says of a viewer’s note, and keeps it', async ({ browser, baseURL }) => {
  const vida = await visitor(browser, baseURL, 'vida', /status of 403/);
  try {
    await vida.page.goto(inTeam(`doc/${volume}/d1?rail=research`));
    await vida.page.getByRole('button', { name: 'Add Note', exact: true }).click();
    const editor = vida.page.getByRole('dialog');
    const body = editor.getByRole('textbox', { name: 'Research note body' });
    await write(vida.page, body, 'What Vida saw.');
    await editor.getByRole('button', { name: 'Save' }).click();
    await expect(editor.getByRole('alert')).toContainText('This needs a team\'s editor role, which vida does not hold');
    await expect(body).toHaveText('What Vida saw.');
    expect(vida.problems).toEqual([]);
  } finally {
    await vida.context.close();
  }
});

test('shows someone in no team no switcher, and asks for nothing of any team, at a team’s address too', async ({ page }) => {
  const ofTeams: string[] = [];
  page.on('request', (request) => {
    const path = new URL(request.url()).pathname.slice(basePath.length);
    const named = request.headers()['x-frus-space'];
    if (path.startsWith('api/v1/spaces') || named) ofTeams.push(`${request.method()} ${path}${named ? ` in ${named}` : ''}`);
  });
  await signIn(page, 'nell');
  for (const address of ['settings/tags', 'research', 'search?keywords=treaties', `doc/${volume}/d1`, 'browse']) {
    await page.goto(address);
    await settled(page);
    await expect(page.locator('.space-switcher')).toHaveCount(0);
    await expect(page).toHaveTitle(/^[^–]+(?: – [^–]*)? – FRUS Explorer for Teams$/);
  }
  await page.goto(inTeam('settings/tags'));
  await expect(page.getByRole('heading', { level: 1, name: 'You aren’t in this team' })).toBeVisible();
  await settled(page);
  await axeCheck(page);
  expect(ofTeams).toEqual([]);
  await page.getByRole('link', { name: 'Go to Your Own Space' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Tags' })).toBeVisible();
  expect(new URL(page.url()).pathname).toBe(`${basePath}settings/tags`);
});
