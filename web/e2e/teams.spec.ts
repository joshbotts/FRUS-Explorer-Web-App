// The cast (PLAN's S38c), whose names are no one's, as check 14's tests have it. scripts/compose-smoke --e2e runs this
// spec alone, with FRUS_E2E_TEAMS set, against its server with FRUS_AUTH=local under a path, once it has made maren,
// eli, vida, otis and nell with frus-teams user add, whose password it gives in FRUS_E2E_PASSWORD, and erin has made
// Cuba Desk, which maren manages, and Berlin Desk, which otis manages; nell, an admin, is in no team. Maren gives eli an
// editor's role in Cuba Desk and vida a viewer's, which the smoke test gave them already. Each signs in at the sign-in
// page and asks from it, as the browser app will (S39a), with the session's cookie, the page's origin and the token
// api/v1/me gives: the teams they are in; a team's records under api/v1/spaces/{id}, each by their role, and someone
// outside it answered as for a team that doesn't exist; and a search by the team's tag, which names the team in
// X-FRUS-Space, and finds no such tag without it. The console stays clean.
import type { APIResponse, Page } from '@playwright/test';
import { expect, test, textIn } from './fixtures';

const password = process.env.FRUS_E2E_PASSWORD ?? '';
const origin = new URL(process.env.FRUS_E2E_BASE_URL ?? 'http://localhost:8080/').origin;
const unused = 'team-0c9b2a51-6f0e-4c8b-9d7a-3e2f1a0b9c8d';

test.skip(!password, 'needs FRUS_E2E_PASSWORD, as scripts/compose-smoke gives it');

interface Space {
  id: string;
  name: string;
  kind: string;
  role: string;
}

/** Signs in as `name` at the sign-in page a page asks for first. */
async function signIn(page: Page, name: string) {
  await page.goto('research/notes');
  await expect(page.getByRole('heading', { level: 1, name: 'Sign In' })).toBeVisible();
  await page.getByLabel('Name').fill(name);
  await page.getByLabel('Password').fill(password);
  await page.getByLabel('Password').press('Enter');
  await expect(textIn(page.getByRole('banner'), `Signed in as ${name}`)).toBeVisible();
}

async function signOut(page: Page) {
  await page.getByRole('button', { name: 'Sign Out' }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Sign In' })).toBeVisible();
}

/** The teams the person signed in at `page` is in, with their role in each. */
async function spaces(page: Page): Promise<Space[]> {
  const response = await page.request.get('api/v1/me/spaces');
  expect(response.status()).toBe(200);
  return ((await response.json()) as { spaces: Space[] }).spaces;
}

/** A change from the page: its origin, JSON, and the token api/v1/me gives the person signed in. */
async function change(page: Page, method: 'POST' | 'PUT' | 'PATCH' | 'DELETE', path: string, data: unknown): Promise<APIResponse> {
  const me = (await (await page.request.get('api/v1/me')).json()) as { csrfToken: string };
  return page.request.fetch(path, { method, data, headers: { Origin: origin, 'X-CSRF-Token': me.csrfToken } });
}

async function problem(response: APIResponse): Promise<{ status: number; code: string; body: string }> {
  const body = await response.text();
  return { status: response.status(), code: (JSON.parse(body) as { code: string }).code, body };
}

test('each of the cast reads and writes a team by their role, and someone outside it is answered as for no team', async ({ page }) => {
  await signIn(page, 'maren');
  const [cuba] = await spaces(page);
  expect(cuba).toMatchObject({ name: 'Cuba Desk', kind: 'team', role: 'manager' });
  const team = `api/v1/spaces/${cuba.id}`;
  for (const [member, role] of [
    ['eli', 'editor'],
    ['vida', 'viewer'],
  ]) {
    const added = await change(page, 'POST', `${team}/members`, { member, role });
    expect(added.status()).toBe(200);
  }
  const detail = (await (await page.request.get(team)).json()) as { members: { id: string; role: string }[] };
  expect(detail.members.map(({ id, role }) => `${id} ${role}`)).toEqual(['eli editor', 'maren manager', 'vida viewer']);
  await signOut(page);

  // Eli, an editor, makes a tag of the team's, addressed in its space; the smoke test made another before.
  await signIn(page, 'eli');
  expect((await spaces(page)).map(({ id, role }) => `${id} ${role}`)).toEqual([`${cuba.id} editor`]);
  const made = await change(page, 'POST', `${team}/tags`, { name: 'Blockade' });
  expect(made.status()).toBe(201);
  expect(made.headers()['location']).toMatch(new RegExp(`/api/v1/spaces/${cuba.id}/tags/[0-9A-Fa-f-]{36}$`));
  // A search by the team's tag names the team; without the header it is Eli's own, which has no such tag.
  const blockade = ((await made.json()) as { id: string }).id;
  const byTag = `api/v1/search?keywords=treaties&userTagIds=${blockade}`;
  const searched = await page.request.get(byTag, { headers: { 'X-FRUS-Space': cuba.id } });
  expect(searched.status()).toBe(200);
  expect(await problem(await page.request.get(byTag))).toMatchObject({ status: 404, code: 'TAG_NOT_FOUND' });
  const own = (await (await page.request.get('api/v1/me/tags')).json()) as { total: number };
  expect(own.total).toBe(0);
  await signOut(page);

  // Vida, a viewer, reads it and changes nothing.
  await signIn(page, 'vida');
  const tags = (await (await page.request.get(`${team}/tags`)).json()) as { items: { name: string }[] };
  expect(tags.items.map(({ name }) => name)).toContain('Blockade');
  expect(await problem(await change(page, 'POST', `${team}/tags`, { name: 'Hers' }))).toMatchObject({
    status: 403,
    code: 'ROLE_REQUIRED',
  });
  await signOut(page);

  // Otis, of another team, and Nell, an admin in none, are answered as for a team that doesn't exist, in its words.
  for (const [outsider, theirs] of [
    ['otis', ['Berlin Desk manager']],
    ['nell', []],
  ] as const) {
    await signIn(page, outsider);
    expect((await spaces(page)).map(({ name, role }) => `${name} ${role}`)).toEqual(theirs);
    const absent = await problem(await page.request.get(`api/v1/spaces/${unused}/tags`));
    expect(absent).toMatchObject({ status: 404, code: 'SPACE_NOT_FOUND' });
    const answer = await problem(await page.request.get(`${team}/tags`));
    expect(answer.body).toBe(absent.body.replaceAll(unused, cuba.id));
    const searching = await problem(await page.request.get(byTag, { headers: { 'X-FRUS-Space': cuba.id } }));
    expect(searching).toMatchObject({ status: 404, code: 'SPACE_NOT_FOUND' });
    await signOut(page);
  }
});
