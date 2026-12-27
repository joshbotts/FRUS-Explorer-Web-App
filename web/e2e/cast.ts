// The cast (PLAN's S38c), whose names are no one's, as check 14's tests have it, for the specs scripts/compose-smoke --e2e
// runs on its server with accounts: maren manages Cuba Desk, where eli edits and vida views; otis manages Berlin Desk; and
// erin and nell, admins, are in no team. The smoke test makes them, and gives their password in FRUS_E2E_PASSWORD.
import type { APIResponse, Browser, BrowserContext, Page } from '@playwright/test';
import { expect, textIn } from './fixtures';

export const password = process.env.FRUS_E2E_PASSWORD ?? '';
const origin = new URL(process.env.FRUS_E2E_BASE_URL ?? 'http://localhost:8080/').origin;

export interface Space {
  id: string;
  name: string;
  kind: string;
  role: string;
}

/** Signs in as `name` at the sign-in page the page at `path` asks for first. */
export async function signIn(page: Page, name: string, path = 'research/notes') {
  await page.goto(path);
  await expect(page.getByRole('heading', { level: 1, name: 'Sign In' })).toBeVisible();
  await page.getByLabel('Name').fill(name);
  await page.getByLabel('Password').fill(password);
  await page.getByLabel('Password').press('Enter');
  await expect(textIn(page.getByRole('banner'), `Signed in as ${name}`)).toBeVisible();
}

export async function signOut(page: Page) {
  await page.getByRole('button', { name: 'Sign Out' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Sign In' })).toBeVisible();
}

/** The teams the person signed in at `page` is in, with their role in each. */
export async function spaces(page: Page): Promise<Space[]> {
  const response = await page.request.get('api/v1/me/spaces');
  expect(response.status()).toBe(200);
  return ((await response.json()) as { spaces: Space[] }).spaces;
}

/** A change from the page: its origin, JSON, and the token api/v1/me gives the person signed in. */
export async function change(page: Page, method: 'POST' | 'PUT' | 'PATCH' | 'DELETE', path: string, data?: unknown): Promise<APIResponse> {
  const me = (await (await page.request.get('api/v1/me')).json()) as { csrfToken: string };
  return page.request.fetch(path, { method, data, headers: { Origin: origin, 'X-CSRF-Token': me.csrfToken } });
}

/** One of the cast in a browser of their own. */
export interface Visitor {
  context: BrowserContext;
  page: Page;
  /** Its console's errors and its page's, but those `allowed`, which a test asks to be none. */
  problems: string[];
}

/** `name`, signed in, in a browser of their own as the suite's is. */
export async function visitor(browser: Browser, baseURL: string | undefined, name: string, allowed?: RegExp): Promise<Visitor> {
  const context = await browser.newContext({ baseURL, locale: 'en-US', timezoneId: 'UTC', colorScheme: 'light', viewport: { width: 1280, height: 900 } });
  const page = await context.newPage();
  const problems: string[] = [];
  page.on('pageerror', (error) => problems.push(`page error: ${error.message}`));
  page.on('console', (message) => {
    if (message.type() === 'error' && !allowed?.test(message.text())) problems.push(`console: ${message.text()}`);
  });
  await signIn(page, name);
  return { context, page, problems };
}

/** Does `what` as `name`, in a browser of their own, which closes after. */
export async function as<T>(browser: Browser, baseURL: string | undefined, name: string, what: (page: Page) => Promise<T>): Promise<T> {
  const { context, page } = await visitor(browser, baseURL, name);
  try {
    return await what(page);
  } finally {
    await context.close();
  }
}

/** A team of a spec's own, made by Erin, which Maren manages, with `members` by their roles; answers its id. */
export async function makeTeam(browser: Browser, baseURL: string | undefined, name: string, members: Record<string, 'viewer' | 'editor'>): Promise<string> {
  const id = await as(browser, baseURL, 'erin', async (page) => {
    const made = await change(page, 'POST', 'api/v1/admin/teams', { name, manager: 'maren' });
    expect(made.status(), await made.text()).toBe(201);
    return ((await made.json()) as { id: string }).id;
  });
  await as(browser, baseURL, 'maren', async (page) => {
    for (const [member, role] of Object.entries(members)) {
      const added = await change(page, 'POST', `api/v1/spaces/${id}/members`, { member, role });
      expect(added.status(), await added.text()).toBe(200);
    }
  });
  return id;
}

/** Another person of a spec's own, who has an account like the cast's, made by Erin where the server has none of the name. */
export async function makePerson(browser: Browser, baseURL: string | undefined, name: string): Promise<void> {
  await as(browser, baseURL, 'erin', async (page) => {
    const { users } = (await (await page.request.get('api/v1/admin/users')).json()) as { users: { id: string }[] };
    if (users.some(({ id }) => id === name)) return;
    const made = await change(page, 'POST', 'api/v1/admin/users', { name, role: 'reader', password });
    expect(made.status(), await made.text()).toBe(201);
  });
}

/** Gives `member` the role in the team `id`, or takes them out of it with none, as Maren, who manages it. */
export async function setRole(browser: Browser, baseURL: string | undefined, id: string, member: string, role: 'viewer' | 'editor' | 'manager' | null): Promise<void> {
  await as(browser, baseURL, 'maren', async (page) => {
    const members = `api/v1/spaces/${id}/members`;
    const answer = role === null ? await change(page, 'DELETE', `${members}/${member}`) : await change(page, 'POST', members, { member, role });
    expect(answer.ok(), await answer.text()).toBe(true);
  });
}

/** Deletes the team `id` with all it holds, as Erin, an admin, may. */
export async function deleteTeam(browser: Browser, baseURL: string | undefined, id: string): Promise<void> {
  await as(browser, baseURL, 'erin', async (page) => {
    const held = (await (await page.request.get(`api/v1/admin/teams/${id}/research`)).json()) as { holdings: { table: string; count: number }[] };
    const expected = Object.fromEntries(held.holdings.map(({ table, count }) => [table, count]));
    const deleted = await change(page, 'DELETE', `api/v1/admin/teams/${id}`, { expected });
    expect(deleted.ok(), await deleted.text()).toBe(true);
  });
}
