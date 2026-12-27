// The dialogs and the states no other spec of the suite opens (PLAN's S36c; SPEC, Accessibility and language), so that
// every one of the app's is held to axe and walked by keyboard: the questions before a section, a corpus, a scope, a
// stored target, a job or the recorded feedback goes; the lists that end in Show More; what a press that is refused
// says; and each page where the server refuses what it asks, keeps no research, or takes the reader for one who is not an
// admin. Each dialog is opened with the keyboard, left with Escape, the focus back on what opened it, and opened again to
// be answered, the focus going where the work goes on and the outcome said. Research is the test's own, made through the
// API and deleted after. Where the suite's server cannot be brought to a state, as a job that fails or an account of a
// server with sign-in, its answer to the page is changed on its way, and a write that goes with it is answered here. At the
// root alone: a path before the addresses changes nothing here.
import type { Locator, Page, Route } from '@playwright/test';
import { chosen, figureContrast, type Finding, reflow, walk } from './audit';
import { axeCheck } from './axe';
import { expect, test, textIn, underPath } from './fixtures';
import { focusProblems, said, tabTo } from './keyboard';
import { type Kept, kept, lists, removeNew } from './leftovers';
import { send } from './notes';

const volume = 'frus1961-63v06';
const document = (id: string) => `api/v1/me/volumes/${volume}/documents/${id}`;

test.skip(underPath, 'the same pages as at the root');

let before: Kept | null = null;
test.beforeEach(async ({ page }) => {
  await page.goto('collections');
  before = await kept(page);
});
test.afterEach(async ({ page }) => {
  if (!before) return;
  const held = before;
  before = null;
  await page.unrouteAll({ behavior: 'ignoreErrors' });
  await page.goto('collections');
  await removeNew(page, held);
});

const made = async (page: Page, path: string, body: unknown) => (await send(page, 'POST', path, body)) as { id: string };

/** The server's answer to each reading at `path`, changed on its way to the page; a write goes on to the server. */
async function changed<T>(page: Page, path: RegExp, change: (answer: T, url: URL) => unknown): Promise<void> {
  await page.route(path, async (route) => {
    if (route.request().method() !== 'GET') return route.fallback();
    const response = await route.fetch();
    const answer = change((await response.json()) as T, new URL(route.request().url()));
    await route.fulfill({ status: 200, headers: { 'content-type': 'application/json' }, body: JSON.stringify(answer) });
  });
}

/** Answers each write at `path` here, with what `answer` gives for it. */
async function answered(page: Page, path: RegExp, method: string, answer: (route: Route) => unknown): Promise<void> {
  await page.route(path, async (route) => {
    if (route.request().method() !== method) return route.fallback();
    const body = answer(route);
    await route.fulfill(body === null ? { status: 204 } : { status: 200, headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) });
  });
}

/** A refusal as the server writes one. */
const refusal = (detail: string) => ({
  status: 400,
  headers: { 'content-type': 'application/problem+json' },
  body: JSON.stringify({ type: 'about:blank', title: 'Bad Request', status: 400, code: 'REFUSED_BY_THE_TEST', detail }),
});

/** The refusals a test asked for, which the browser counts as errors of its own, taken out of what the fixture fails on. */
function expectedRefusals(problems: string[]) {
  expect(problems.filter((problem) => !/status of 400/.test(problem))).toEqual([]);
  problems.splice(0);
}

/** Chooses `item` from the menu `button` opens, by keyboard, from wherever the focus is above it. */
async function choose(page: Page, button: Locator, item: string) {
  if (!(await button.evaluate((element) => element === element.ownerDocument.activeElement))) await tabTo(page, button, 120);
  await page.keyboard.press('Enter');
  const menu = page.getByRole('menu');
  await expect(menu).toBeVisible();
  const items = await menu.getByRole('menuitem').allTextContents();
  for (let step = 0; step < items.indexOf(item); step += 1) await page.keyboard.press('ArrowDown');
  await expect(menu.getByRole('menuitem', { name: item, exact: true })).toBeFocused();
  await page.keyboard.press('Enter');
}

/**
 * A dialog opened by keyboard, with axe and the focus drawn in it, left with Escape, the focus back on `opener`, and opened
 * again to be answered.
 */
async function opened(page: Page, dialog: Locator, opener: Locator, open: () => Promise<void>) {
  await open();
  await expect(dialog).toBeVisible();
  await expect.poll(() => dialog.evaluate((element) => element.contains(element.ownerDocument.activeElement))).toBe(true);
  expect(await focusProblems(page)).toEqual([]);
  await axeCheck(page);
  await page.keyboard.press('Escape');
  await expect(dialog).toHaveCount(0);
  await expect(opener).toBeFocused();
  await open();
  await expect(dialog).toBeVisible();
}

/** Presses `key` on `control`, once Tab has come to it. */
async function press(page: Page, control: Locator, key = 'Enter') {
  if (!(await control.evaluate((element) => element === element.ownerDocument.activeElement))) await tabTo(page, control, 120);
  await page.keyboard.press(key);
}

// ─── Collections ──────────────────────────────────────────────────────────────

test('states: a collection’s highlighted passages added, a section deleted, and a visit it cannot seed', async ({ page, problems }) => {
  const html = await page.request.get(`api/v1/volumes/${volume}/documents/d1/html`);
  await made(page, `${document('d1')}/highlights`, {
    startOffset: 0,
    endOffset: 40,
    colorTag: 'green',
    renderingVersion: html.headers()['x-frus-rendering-version'],
  });
  const collection = await made(page, lists.collections, { name: 'States: letters' });
  const at = `${lists.collections}/${collection.id}`;
  await send(page, 'POST', `${at}/documents`, { documents: [{ volumeId: volume, documentId: 'd1' }] });
  const { entryIds } = (await send(page, 'POST', `${at}/blocks`, { kind: 'heading' })) as { entryIds: string[] };
  await send(page, 'PATCH', `${at}/entries/${entryIds[0]}`, { text: 'The replies' });
  await send(page, 'POST', `${at}/documents`, { documents: [{ volumeId: volume, documentId: 'd2' }] });

  await page.goto(`collections/${collection.id}`);
  const add = page.getByRole('button', { name: /^Add documents, a section heading/ });
  await expect(add).toBeVisible();
  const adding = page.getByRole('dialog', { name: 'Add Highlighted Passages' });
  await opened(page, adding, add, () => choose(page, add, 'Add Highlighted Passages…'));
  await expect(adding.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await press(page, adding.getByRole('checkbox'), 'Space');
  await press(page, adding.getByRole('button', { name: 'Insert 1 Excerpt' }));
  await expect(adding).toHaveCount(0);
  await expect(page.getByRole('status').filter({ hasText: 'Added 1 passage.' })).toHaveCount(1);
  await expect(add).toBeFocused();

  const section = page.getByRole('button', { name: 'Actions: The replies' });
  const deleting = page.getByRole('alertdialog', { name: 'Delete Section?' });
  await opened(page, deleting, section, () => choose(page, section, 'Delete Section'));
  await press(page, deleting.getByRole('button', { name: 'Delete Section' }));
  await expect(deleting).toHaveCount(0);
  await expect(page.getByRole('status').filter({ hasText: /^Removed \d entries\.$/ })).toHaveCount(1);
  expect(await focusProblems(page)).toEqual([]);

  await page.route(/\/visit-documents$/, (route) => route.fulfill(refusal('The search behind this collection could not be run.')));
  const failed = page.getByRole('alertdialog', { name: 'Couldn’t Add to Archives Visit' });
  await opened(page, failed, add, () => choose(page, add, 'Add to Archives Visit…'));
  await press(page, failed.getByRole('button', { name: 'OK' }));
  await expect(add).toBeFocused();
  expectedRefusals(problems);
});

test('states: the collections of a project, and those outside it', async ({ page }) => {
  await made(page, lists.collections, { name: 'States: outside' });
  const project = await made(page, lists.projects, { name: 'States: the first winter' });
  await send(page, 'PUT', 'api/v1/me/active-project', { projectId: project.id });
  await page.goto('collections');
  const outside = page.getByRole('link', { name: 'States: outside' });
  const scope = page.getByRole('button', { name: 'Scope to “States: the first winter”' });
  await expect(outside).toBeVisible();
  await axeCheck(page);
  await press(page, scope);
  await expect(outside).toHaveCount(0);
  const all = page.getByRole('button', { name: 'Show All' });
  await expect(all).toBeFocused();
  await expect(said(page)).toHaveText(/^Showing collections for “States: the first winter\.”/);
  await axeCheck(page);
  await page.keyboard.press('Enter');
  await expect(outside).toBeVisible();
  await expect(scope).toBeFocused();
});

// ─── Corpora and scopes ───────────────────────────────────────────────────────

test('states: a corpus renamed and deleted', async ({ page }) => {
  const corpus = await made(page, lists['working-corpora'], { name: 'States: treaties', search: 'keywords=treaties', reviewed: [] });
  await page.goto(`browse/corpora/${corpus.id}`);
  const rename = page.getByRole('button', { name: 'Rename Corpus' });
  const naming = page.getByRole('dialog', { name: 'Rename Working Corpus' });
  await opened(page, naming, rename, () => press(page, rename));
  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.type('States: pacts');
  await page.keyboard.press('Enter');
  await expect(naming).toHaveCount(0);
  await expect(rename).toBeFocused();
  await expect(said(page)).toHaveText('Renamed to States: pacts.');

  const remove = page.getByRole('button', { name: 'Delete Corpus' });
  const deleting = page.getByRole('alertdialog', { name: 'Delete “States: pacts”?' });
  await opened(page, deleting, remove, () => press(page, remove));
  await press(page, deleting.getByRole('button', { name: 'Delete' }));
  await expect(page).toHaveURL(/browse\/corpora$/);
  await expect(page.getByRole('heading', { level: 1 })).toBeFocused();
  await expect(said(page)).toHaveText('Deleted States: pacts.');
});

// Chromium says that a dialog has closed only at its next frame, after it has given the focus back, and a press in between was lost
// (S36c's follow-up). `opened` presses that soon only on a busy machine. Here the press comes before the frame every time.
test('states: a corpus’s question asked for again before the browser has said that it closed', async ({ page }) => {
  const corpus = await made(page, lists['working-corpora'], { name: 'States: notes', search: 'keywords=treaties', reviewed: [] });
  await page.goto(`browse/corpora/${corpus.id}`);
  const deleting = page.getByRole('alertdialog', { name: 'Delete “States: notes”?' });
  await press(page, page.getByRole('button', { name: 'Delete Corpus' }));
  await expect(deleting).toBeVisible();
  const cancel = deleting.getByRole('button', { name: 'Cancel' });
  await cancel.evaluate(async (button: HTMLElement) => {
    const opener = [...button.ownerDocument.querySelectorAll('button')].find((each) => each.textContent === 'Delete Corpus')!;
    button.click();
    await Promise.resolve();
    opener.click();
    // By when the browser has said so.
    await new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn)));
  });
  await expect(deleting).toBeVisible();
  await expect(cancel).toBeFocused();
});

test('states: a scope’s volumes chosen, and the scope deleted', async ({ page }) => {
  const scope = await made(page, lists['volume-scopes'], { name: 'States: Vienna', volumeIds: [volume] });
  await page.goto(`browse/scopes/${scope.id}/edit`);
  const add = page.getByRole('button', { name: 'Add Volumes…' });
  const choosing = page.getByRole('dialog', { name: 'Add Volumes' });
  await opened(page, choosing, add, () => press(page, add));
  await page.keyboard.type('frus1961-63v05');
  await expect(choosing.getByRole('checkbox')).toHaveCount(1);
  await expect(choosing.locator('.announcer')).toHaveText('1 match found.');
  await press(page, choosing.getByRole('checkbox'), 'Space');
  await press(page, choosing.getByRole('button', { name: 'Done' }));
  await expect(choosing).toHaveCount(0);
  await expect(add).toBeFocused();
  await expect(page.getByRole('heading', { level: 2, name: 'Volumes (2)' })).toBeVisible();

  const remove = page.getByRole('button', { name: 'Delete Scope' });
  const deleting = page.getByRole('alertdialog', { name: 'Delete Scope?' });
  await opened(page, deleting, remove, () => press(page, remove));
  await press(page, deleting.getByRole('button', { name: 'Delete' }));
  await expect(page).toHaveURL(/browse\/scopes$/);
  await expect(page.getByRole('heading', { level: 1 })).toBeFocused();
  await expect(said(page)).toHaveText('Deleted States: Vienna.');
});

// ─── An Archives Visit ────────────────────────────────────────────────────────

interface Plan {
  id: string;
  sections: unknown[];
  storedTargets: { key: string }[];
  documents: unknown[];
}

test('states: an Archives Visit’s stored target removed, and its topic replaced', async ({ page }) => {
  const project = await made(page, lists.projects, { name: 'States: letters', researchQuestion: 'Who wrote first?' });
  const visit = await made(page, lists.visits, { name: 'States: College Park' });
  const target = {
    key: 'lot:66D204',
    label: 'Lot File 66 D 204',
    form: 'lot',
    drawnFrom: [],
    drawnFromCount: 0,
    pointedAt: [],
    pointedAtCount: 0,
    footnoteCount: 0,
    substitute: false,
    accessLines: [],
    lots: [],
    excluded: false,
  };
  let stored = [
    { key: 'lot:70D199', label: 'Lot File 70 D 199', kind: 'orphan', note: 'Ask about the boxes.', excludedWhenOwn: false },
    { key: 'lot:77D163', label: 'Lot File 77 D 163', kind: 'superseded', partOf: 'Lot File 66 D 204', excludedWhenOwn: true },
  ];
  let plan: Plan;
  const full = (answer: Plan): Plan =>
    (plan = {
      ...answer,
      project: { id: project.id, name: 'States: letters' },
      served: true,
      documentCount: 1,
      indexedDocumentCount: 1,
      summary: '1 target · 1 repository',
      sections: [{ heading: 'National Archives, College Park', unplaced: false, links: [], targets: [target] }],
      storedTargets: stored,
      documents: [{ key: `${volume}/d1`, volumeId: volume, documentId: 'd1', header: '1. Telegram', label: 'Document 1', volumeTitle: 'Volume VI', indexed: true, hasSourceNote: true, referenceCount: 1, includeSource: true, includeExternalRefs: true }],
    } as Plan);
  const at = new RegExp(`/api/v1/me/visits/${visit.id}$`, 'i');
  await changed<Plan>(page, at, full);
  await answered(page, new RegExp(`/api/v1/me/visits/${visit.id}/targets`, 'i'), 'DELETE', (route) => {
    const key = new URL(route.request().url()).searchParams.get('key');
    stored = stored.filter((each) => each.key !== key);
    return full(plan);
  });
  await answered(page, new RegExp(`/api/v1/me/visits/${visit.id}/reseed$`, 'i'), 'POST', () => ({
    topic: 'needsConfirmation',
    question: 'Who wrote first?',
    current: 'Letters between the two leaders',
    added: 0,
    plan,
  }));
  await page.goto(`visits/${visit.id}`);
  await expect(page.getByRole('heading', { level: 2, name: 'Stored targets' })).toBeVisible();
  await axeCheck(page);

  const first = page.getByRole('button', { name: 'Actions for Lot File 70 D 199' });
  const removing = page.getByRole('alertdialog', { name: 'Remove this stored target?' });
  await opened(page, removing, first, () => choose(page, first, 'Remove Stored Target'));
  await press(page, removing.getByRole('button', { name: 'Remove Stored Target' }));
  await expect(removing).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'Actions for Lot File 77 D 163' })).toBeFocused();
  await expect(said(page)).toHaveText('Removed Lot File 70 D 199.');

  await page.reload();
  const more = page.getByRole('button', { name: 'More', exact: true });
  const asking = page.getByRole('alertdialog', { name: 'Replace the inquiry topic?' });
  await opened(page, asking, more, () => choose(page, more, 'Re-seed from Project'));
  await expect(asking.getByRole('button', { name: 'Keep Current Topic' })).toBeFocused();
  await press(page, asking.getByRole('button', { name: 'Replace Topic' }));
  await expect(asking).toHaveCount(0);
  await expect(more).toBeFocused();
});

// ─── A document ───────────────────────────────────────────────────────────────

test('states: the question before a document is reclassified', async ({ page }) => {
  await page.goto(`doc/${volume}/d1?rail=research`);
  await press(page, page.getByRole('button', { name: 'Classification' }));
  const button = page.getByRole('button', { name: 'Reclassify as Editorial Note…' });
  await expect(button).toBeVisible();
  const asking = page.getByRole('alertdialog', { name: 'Reclassify as Editorial Note…' });
  await opened(page, asking, button, () => press(page, button));
  await press(page, asking.getByRole('button', { name: 'Cancel' }));
  await expect(asking).toHaveCount(0);
  await expect(button).toBeFocused();
});

test('states: Escape pressed again while a document’s tags are on their way, which keeps their sheet until they are answered', async ({ page }) => {
  await made(page, lists.tags, { name: 'States: treaties' });
  let answer: () => void = () => undefined;
  const answering = new Promise<void>((resolve) => (answer = resolve));
  await page.route(/\/documents\/d1\/tags$/, async (route) => {
    if (route.request().method() === 'PUT') await answering;
    await route.fallback();
  });
  await page.goto(`doc/${volume}/d1?rail=research`);
  const rail = page.getByRole('complementary', { name: 'Research' });
  await press(page, rail.getByRole('button', { name: /^Tags/ }));
  const add = rail.getByRole('button', { name: 'Add Tag' });
  await press(page, add);
  const sheet = page.getByRole('dialog', { name: 'Tags — d1' });
  await press(page, sheet.getByRole('checkbox', { name: 'States: treaties' }), 'Space');
  await press(page, sheet.getByRole('button', { name: 'Done' }));
  await expect(sheet).toHaveAttribute('aria-busy', 'true');
  // Chrome lets a page keep a dialog open at one Escape, and would close it at the next.
  for (let times = 0; times < 3; times += 1) {
    await page.keyboard.press('Escape');
    await page.evaluate(() => new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn))));
    await expect(sheet).toBeVisible();
  }
  answer();
  await expect(sheet).toHaveCount(0);
  await expect(add).toBeFocused();
  await expect(rail.getByRole('button', { name: 'Remove States: treaties' })).toBeVisible();
});

test('states: a citation the browser does not let the page copy', async ({ page }) => {
  await page.addInitScript(() => {
    Object.defineProperty(navigator, 'clipboard', { value: { writeText: () => Promise.reject(new Error('Refused by the test.')) } });
  });
  await page.goto(`doc/${volume}/d1?rail=cite`);
  await press(page, page.getByRole('button', { name: 'Copy Citation' }));
  await expect(page.getByRole('status').filter({ hasText: 'The browser did not allow copying.' })).toHaveCount(1);
  const text = page.getByRole('textbox', { name: 'Text to copy' });
  await expect(text).toBeFocused();
  expect(await focusProblems(page)).toEqual([]);
  expect(await text.evaluate((field: HTMLTextAreaElement) => field.value.slice(field.selectionStart, field.selectionEnd) === field.value)).toBe(true);
  await axeCheck(page);
});

// ─── Research ─────────────────────────────────────────────────────────────────

test('states: a history longer than its page', async ({ page }) => {
  const visit = (number: number) => ({ id: `visit-${number}`, volumeId: volume, documentId: `d${number}`, title: `Letter ${number}`, caption: `${volume} · d${number}` });
  await changed<object>(page, /\/api\/v1\/me\/history\?/, (answer, url) => ({
    ...answer,
    documents: [1, 2, 3].slice(0, Number(url.searchParams.get('limit')) > 500 ? 3 : 2).map(visit),
    totalDocuments: 3,
  }));
  await page.goto('research/history');
  await expect(textIn(page, 'Showing 2 of 3')).toBeVisible();
  await axeCheck(page);
  await press(page, page.getByRole('button', { name: 'Show More' }));
  await expect(page.getByRole('link', { name: 'Letter 3' })).toBeFocused();
  await expect(page.getByRole('button', { name: 'Show More' })).toHaveCount(0);
});

test('states: a project’s focus tags chosen, and a visit planned from it', async ({ page }) => {
  const tag = await made(page, lists.tags, { name: 'States: letters' });
  const project = await made(page, lists.projects, { name: 'States: the second winter' });
  await made(page, `${document('d1')}/notes`, { bodyText: 'The first letter.', runs: null, userTagIds: [tag.id], projectIds: [project.id], selectedSummaryIds: [] });
  await page.goto(`projects/${project.id}`);
  const tags = page.getByRole('region', { name: 'Focus tags' });
  const opener = tags.getByRole('button');
  const choosing = page.getByRole('dialog', { name: 'Focus Tags' });
  await opened(page, choosing, opener, () => press(page, opener));
  await press(page, choosing.getByRole('checkbox', { name: 'States: letters' }), 'Space');
  await press(page, choosing.getByRole('button', { name: 'Done' }));
  await expect(choosing).toHaveCount(0);
  await expect(opener).toBeFocused();
  await expect(tags.getByRole('listitem')).toHaveText(['States: letters']);

  // Plan a Visit stands above the focus tags.
  await page.reload();
  const plan = page.getByRole('button', { name: 'Plan a Visit' });
  await expect(plan).not.toHaveAttribute('aria-disabled', 'true');
  await press(page, plan);
  await expect(page).toHaveURL(/visits\/[0-9A-F-]{36}$/i);
  await expect(page.getByRole('heading', { level: 1 })).toBeFocused();
});

// ─── Tools ────────────────────────────────────────────────────────────────────

test('states: the documents Chronology sets apart', async ({ page }) => {
  interface Part {
    groups: { rows: object[] }[];
  }
  await changed<Part>(page, /\/api\/v1\/chronology\?/, (answer) => {
    const part = (kind: string, title: string) => ({
      chipTitle: title,
      chipAccessibilityLabel: `${title}, listed under the days`,
      header: kind,
      footer: 'They are not counted in the chart.',
      rows: answer.groups.flatMap((group) => group.rows).slice(0, 2),
    });
    return { ...answer, spanning: part('Spanning more than a year', '2 spanning more than a year'), overflow: part('Reaching past the range', '2 reaching past the range') };
  });
  await page.goto('chronology?from=1960-11-01&to=1960-11-30');
  for (const [chip, heading] of [
    [/^2 spanning more than a year/, 'Spanning more than a year'],
    [/^2 reaching past the range/, 'Reaching past the range'],
  ] as const) {
    const button = page.getByRole('button', { name: chip });
    await expect(button).toHaveAttribute('aria-expanded', 'false');
    await page.evaluate(() => (window as unknown as { scrollTo(x: number, y: number): void }).scrollTo(0, 0));
    await button.focus();
    await page.keyboard.press('Enter');
    await expect(button).toHaveAttribute('aria-expanded', 'true');
    await expect(page.getByRole('heading', { level: 2, name: heading })).toBeFocused();
  }
  await axeCheck(page);
});

test('states: a word cloud’s count under way, failed and stopped', async ({ page }) => {
  let job: object = { id: 'count', state: 'running', progress: 'Counting 400 of 1,000 documents', fraction: 0.4 };
  await changed<object>(page, /\/api\/v1\/cloud\?/, (answer) => ({
    ...answer,
    state: 'counting',
    terms: [],
    message: { title: 'Counting this scope', detail: 'The words of its documents are being counted.' },
    job,
  }));
  await page.route(/\/api\/v1\/cloud\/jobs\//, (route) => route.fulfill({ status: 200, headers: { 'content-type': 'application/json' }, body: JSON.stringify(job) }));
  await page.goto('cloud?scope=daterange%3A1960-11-01..1960-11-30');
  await expect(page.getByRole('progressbar')).toBeVisible();
  await axeCheck(page);
  job = { id: 'count', state: 'failed', error: 'The count ran out of room.' };
  const alert = page.getByRole('main').getByRole('alert');
  await expect(alert).toContainText('The count ran out of room.');
  await axeCheck(page);
  job = { id: 'again', state: 'cancelled' };
  await press(page, page.getByRole('button', { name: 'Count Again' }));
  await expect(alert).toContainText('The count was stopped before it finished.');
  await expect(page.getByRole('heading', { level: 1 })).toBeFocused();
  await axeCheck(page);
});

// ─── Settings and Administration ──────────────────────────────────────────────

test('states: the feedback on semantic matches deleted', async ({ page }) => {
  let total = 3;
  await changed<object>(page, /\/api\/v1\/me\/semantic-feedback$/, (answer) => ({
    ...answer,
    total,
    helpful: total - 1 < 0 ? 0 : total - 1,
    byEra: total ? [{ era: 'kennedy', label: 'Kennedy', count: total }] : [],
  }));
  await answered(page, /\/api\/v1\/me\/semantic-feedback$/, 'DELETE', () => {
    const removed = total;
    total = 0;
    return { removed };
  });
  await page.goto('settings/data');
  const section = page.getByRole('region', { name: 'Semantic Match Feedback' });
  const clear = section.getByRole('button', { name: 'Clear Recorded Feedback' });
  await expect(clear).toBeEnabled();
  const asking = page.getByRole('alertdialog', { name: 'Delete every recorded verdict on this server?' });
  await opened(page, asking, clear, () => press(page, clear));
  await press(page, asking.getByRole('button', { name: 'Delete Feedback' }));
  await expect(asking).toHaveCount(0);
  await expect(section.getByRole('heading', { level: 2 })).toBeFocused();
  await expect(section.locator('[aria-live="polite"]')).toHaveText('Every recorded verdict was deleted.');
  await axeCheck(page);
});

test('states: the server’s jobs, one stopped', async ({ page }) => {
  const queuedAt = '2026-12-15T15:00:00Z';
  let second = { id: 'second', kind: 'libraryIndex', subject: volume, state: 'queued', queuedAt, cancellable: true };
  const jobs = () => [
    { id: 'first', kind: 'libraryDownload', subject: '2 volumes', state: 'running', progress: '1 of 2 volumes', fraction: 0.5, requestedBy: 'owner', queuedAt, startedAt: queuedAt, cancellable: true },
    second,
    { id: 'third', kind: 'indexCheck', state: 'failed', error: 'The index could not be opened.', queuedAt, startedAt: queuedAt, finishedAt: queuedAt, cancellable: false },
  ];
  await changed<object>(page, /\/api\/v1\/admin\/jobs$/, () => ({ jobs: jobs() }));
  await answered(page, /\/api\/v1\/admin\/jobs\/second\/cancel$/, 'POST', () => (second = { ...second, state: 'cancelled', cancellable: false }));
  await page.goto('admin/jobs');
  const cancel = page.getByRole('button', { name: `Cancel Library indexing: ${volume}` });
  const asking = page.getByRole('alertdialog', { name: 'Cancel this job?' });
  await opened(page, asking, cancel, () => press(page, cancel));
  await expect(asking.getByRole('button', { name: 'Keep It' })).toBeFocused();
  await press(page, asking.getByRole('button', { name: 'Cancel Job' }));
  await expect(asking).toHaveCount(0);
  await expect(page.getByRole('rowheader', { name: `Library indexing: ${volume}` })).toBeFocused();
  await expect(page.getByRole('status').filter({ hasText: `Cancelled Library indexing: ${volume}.` })).toHaveCount(1);
  await axeCheck(page);
});

test('states: the accounts of a server with sign-in', async ({ page }) => {
  const account = (id: string, role: string, more: object = {}) => ({ id, displayName: id, role, hasPassword: true, createdAt: '2026-12-01T12:00:00Z', ...more });
  let users = [account('erin', 'admin'), account('frank', 'reader', { disabledAt: '2026-12-02T12:00:00Z' }), account('grace', 'curator', { hasPassword: false })];
  await changed<object>(page, /\/api\/v1\/admin\/users$/, () => ({ auth: 'local', users }));
  await answered(page, /\/api\/v1\/admin\/users\/\w+$/, 'PATCH', (route) => {
    const id = route.request().url().split('/').pop()!;
    const fields = route.request().postDataJSON() as { role?: string; disabled?: boolean };
    users = users.map((user) =>
      user.id !== id ? user : { ...user, ...(fields.role ? { role: fields.role } : {}), ...(fields.disabled === undefined ? {} : { disabledAt: fields.disabled ? '2026-12-15T12:00:00Z' : undefined }) },
    );
    return users.find((user) => user.id === id);
  });
  await answered(page, /\/api\/v1\/admin\/users\/\w+\/password$/, 'PUT', () => null);
  await answered(page, /\/api\/v1\/admin\/users$/, 'POST', (route) => {
    const made = account((route.request().postDataJSON() as { name: string }).name, 'reader');
    users = [...users, made];
    return made;
  });
  await page.goto('admin/users');
  const outcome = page.locator('.admin-feedback [role="status"]');
  await expect(page.getByRole('rowheader', { name: 'grace' })).toBeVisible();
  await axeCheck(page);
  // In a narrow window the table scrolls in a box of its own, and a role's menu keeps the width of its words.
  await page.setViewportSize({ width: 320, height: 640 });
  const cutShort = await page.getByRole('combobox', { name: /^Role of / }).evaluateAll((menus) =>
    (menus as HTMLSelectElement[]).map((menu) => {
      const drawn = menu.getBoundingClientRect().width;
      menu.style.maxWidth = 'none';
      const whole = menu.getBoundingClientRect().width;
      menu.style.maxWidth = '';
      return Math.round(whole - drawn);
    }),
  );
  expect(cutShort).toEqual([0, 0, 0]);
  await page.setViewportSize({ width: 1280, height: 900 });

  // A role, set by its own button, so that no step through the list sends a change.
  await tabTo(page, page.getByRole('combobox', { name: 'Role of erin' }), 120);
  await page.keyboard.press('ArrowUp');
  await press(page, page.getByRole('button', { name: 'Set Role of erin' }));
  await expect(outcome).toHaveText('Changed erin’s account.');
  await expect(page.getByRole('button', { name: 'Set Role of erin' })).toBeFocused();

  const disable = page.getByRole('button', { name: 'Disable erin' });
  const disabling = page.getByRole('alertdialog', { name: 'Disable erin?' });
  await opened(page, disabling, disable, () => press(page, disable));
  await press(page, disabling.getByRole('button', { name: 'Disable' }));
  await expect(disabling).toHaveCount(0);
  const enable = page.getByRole('button', { name: 'Enable erin' });
  await expect(enable).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(disable).toBeFocused();

  // A password typed twice: the second asked for again where the two differ. Both are pasted as a manager pastes one.
  const password = page.getByRole('button', { name: 'Set Password for erin' });
  const setting = page.getByRole('dialog', { name: 'Set a password for erin' });
  await opened(page, setting, password, () => press(page, password));
  const words = 'a long test phrase';
  const pasted = async (text: string) => {
    await page.evaluate((value) => navigator.clipboard.writeText(value), text);
    await page.keyboard.press('ControlOrMeta+v');
  };
  await expect(setting.getByLabel('Password', { exact: true })).toBeFocused();
  await pasted(words);
  await page.keyboard.press('Tab');
  await page.keyboard.type('another phrase');
  await page.keyboard.press('Enter');
  await expect(setting.getByRole('alert')).toHaveText('The two passwords differ.');
  await expect(setting.getByLabel('Password again')).toBeFocused();
  await axeCheck(page);
  await pasted(words);
  await page.keyboard.press('Enter');
  await expect(setting).toHaveCount(0);
  await expect(password).toBeFocused();
  await expect(outcome).toHaveText('Set erin’s password.');

  // Add an Account, by its labels.
  const form = page.getByRole('region', { name: 'Add an Account' });
  await tabTo(page, form.getByLabel('Name', { exact: true }), 120);
  await page.keyboard.type('heidi');
  await tabTo(page, form.getByLabel('Password', { exact: true }));
  await pasted(words);
  await page.keyboard.press('Tab');
  await pasted(words);
  await page.keyboard.press('Enter');
  await expect(outcome).toHaveText('Made heidi’s account.');
  await expect(form.getByLabel('Name', { exact: true })).toBeFocused();
  await axeCheck(page);
});

test('states: the teams of a server with sign-in (S38b)', async ({ page }) => {
  const cuba = 'team-0c9b2a51-6f0e-4c8b-9d7a-3e2f1a0b9c8d';
  const member = (id: string, role: string, displayName = id) => ({ id, displayName, role });
  let teams = [{ id: cuba, name: 'Cuba Desk', createdAt: '2026-12-01T12:00:00Z', members: [member('erin', 'manager', 'Erin Ames'), member('frank', 'viewer')] }];
  await changed<object>(page, /\/api\/v1\/admin\/teams$/, () => ({ auth: 'header', teams }));
  await answered(page, /\/api\/v1\/admin\/teams$/, 'POST', (route) => {
    const { name, manager } = route.request().postDataJSON() as { name: string; manager: string };
    const made = { id: 'team-1d8c3b62-7a1f-4d9c-8e6b-4f3a2b1c0d9e', name, createdAt: '2026-12-15T12:00:00Z', members: [member(manager, 'manager')] };
    teams = [made, ...teams];
    return made;
  });
  await answered(page, /\/api\/v1\/admin\/teams\/team-[0-9a-f-]+$/, 'PATCH', (route) => {
    const id = route.request().url().split('/').pop()!;
    const { name } = route.request().postDataJSON() as { name: string };
    teams = teams.map((team) => (team.id === id ? { ...team, name } : team));
    return teams.find((team) => team.id === id);
  });
  const holdings = { userId: cuba, holdings: [{ type: 'ResearchNote', table: 'notes', count: 2 }], total: 2 };
  await page.route(/\/api\/v1\/admin\/teams\/team-[0-9a-f-]+\/research$/, (route) =>
    route.fulfill({ status: 200, headers: { 'content-type': 'application/json' }, body: JSON.stringify(holdings) }),
  );
  await answered(page, /\/api\/v1\/admin\/teams\/team-[0-9a-f-]+$/, 'DELETE', (route) => {
    const id = route.request().url().split('/').pop()!;
    teams = teams.filter((team) => team.id !== id);
    return { ...holdings, userId: id };
  });
  await page.goto('admin/teams');
  const outcome = page.locator('.admin-feedback [role="status"]');
  await expect(page.getByRole('rowheader', { name: 'Cuba Desk' })).toBeVisible();
  await expect(textIn(page, 'Erin Ames (erin), Manager')).toBeVisible();
  await axeCheck(page);

  // Make a Team, by its labels.
  const form = page.getByRole('region', { name: 'Make a Team' });
  await tabTo(page, form.getByLabel('Name', { exact: true }), 120);
  await page.keyboard.type('Berlin Desk');
  await page.keyboard.press('Tab');
  await page.keyboard.type('grace');
  await page.keyboard.press('Enter');
  await expect(outcome).toHaveText('Made the team Berlin Desk.');
  await expect(form.getByLabel('Name', { exact: true })).toBeFocused();
  await expect(page.getByRole('rowheader', { name: 'Berlin Desk' })).toBeVisible();

  // Rename…, the focus back on its button.
  const rename = page.getByRole('button', { name: 'Rename Cuba Desk' });
  const renaming = page.getByRole('dialog', { name: 'Rename Cuba Desk' });
  await opened(page, renaming, rename, () => press(page, rename));
  await expect(renaming.getByLabel('New name')).toBeFocused();
  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.type('Havana Desk');
  await page.keyboard.press('Enter');
  await expect(renaming).toHaveCount(0);
  await expect(outcome).toHaveText('Renamed Cuba Desk to Havana Desk.');
  await expect(page.getByRole('button', { name: 'Rename Havana Desk' })).toBeFocused();

  // Delete…, what the team holds named first, and the focus on the list once its row has gone.
  const remove = page.getByRole('button', { name: 'Delete Havana Desk' });
  const deleting = page.getByRole('alertdialog', { name: 'Delete the team Havana Desk?' });
  await opened(page, deleting, remove, () => press(page, remove));
  await expect(textIn(deleting, '2 Research Notes')).toBeVisible();
  await expect(deleting.getByRole('button', { name: 'Cancel' })).toBeFocused();
  await press(page, deleting.getByRole('button', { name: 'Delete Team' }));
  await expect(deleting).toHaveCount(0);
  await expect(outcome).toHaveText('Deleted the team Havana Desk, with 2 records of its research.');
  await expect(page.getByRole('rowheader', { name: 'Havana Desk' })).toHaveCount(0);
  await expect(page.getByRole('region', { name: 'The teams on this server, by name' })).toBeFocused();
  await axeCheck(page);
});

// ─── What a page says when it has nothing to show ─────────────────────────────

/** Once nothing more is on its way. */
async function settled(page: Page) {
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await page.waitForLoadState('networkidle');
}

/** Nothing of the app's own scrolls sideways at 320 pixels, and axe finds nothing. */
async function held(page: Page, where: string) {
  await axeCheck(page);
  expect.soft((await reflow(page)).filter((finding: Finding) => !finding.inFrame && finding.check.includes('sideways')), where).toEqual([]);
}

/** One page of each kind that asks the server for what it shows. */
const asking = [
  'browse',
  `browse/${volume}`,
  `browse/${volume}/comp1`,
  'browse/clusters',
  'browse/annotations',
  'browse/annotations/people',
  'browse/corpora',
  'browse/scopes',
  'people',
  'search?keywords=treaties',
  'search?keywords=treaties&by=meaning',
  'lookup',
  `doc/${volume}/d1`,
  `doc/${volume}/d1?rail=cite`,
  `doc/${volume}/d1?rail=research`,
  `sources/${volume}/d1`,
  `archival-neighbors?volumeId=${volume}&documentId=d1`,
  'archival-collection?id=lot%3A66D204',
  `graph/${volume}/d2`,
  `related/${volume}/d1`,
  'research',
  'research/notes',
  'research/history',
  'visits',
  'collections',
  'cloud',
  'analytics/corpus?term=treaties',
  'analytics/people',
  'analytics/cross-references',
  'analytics/archives',
  'analytics/semantic',
  'analytics/semantic?show=chronology',
  'analytics/semantic?show=crossReferences',
  'chronology?from=1960-11-01&to=1960-11-30',
  'about',
  'settings/tags',
  'settings/projects',
  'settings/sessions',
  'settings/sessions/log',
  'settings/word-cloud',
  'settings/data',
  'settings/keys',
  'admin/status',
  'admin/jobs',
  'admin/library',
  'admin/corrections',
  'admin/semantic',
  'admin/users',
  'admin/teams',
  'admin/backups',
  'admin/keys',
];

const kinds = { 'the series': (address: string) => !/^(research|visits|collections|settings|admin)/.test(address), 'the reader’s own': (address: string) => /^(research|visits|collections|settings|admin)/.test(address) };
for (const [kind, of] of Object.entries(kinds)) {
  test(`states: each page of ${kind} where the server refuses what it asks`, async ({ page, problems }) => {
    test.setTimeout(240_000);
    const why = 'The server could not read this.';
    // Who the reader is, their settings and their projects are the shell's, which stands whatever a page is refused.
    await page.route(/\/api\/v1\/(?!auth|status|me$|me\/preferences$|me\/projects$)/, (route) => (route.request().method() === 'GET' ? route.fulfill(refusal(why)) : route.fallback()));
    const silent: string[] = [];
    for (const address of asking.filter(of)) {
      await page.goto(address);
      await settled(page);
      // Why, in words on the page, where a screen reader is told of them as they come. Find by Citation asks for nothing
      // until it is given a citation, and these two panes for what the shell has.
      if (!/^(lookup|settings\/(projects|word-cloud))$/.test(address)) {
        const words = textIn(page.getByRole('main'), why).first();
        // Browse asks for its volumes again before it gives up.
        const shown = await words.waitFor({ timeout: 15_000 }).then(() => true, () => false);
        // Said where it stands, or by the announcer, half a second after the page shows it.
        const read = () => words.evaluate((element) => element.closest('[role="alert"], [role="status"], [aria-live]') !== null);
        const announced = () => said(page).filter({ hasText: why }).waitFor({ state: 'attached', timeout: 5_000 }).then(() => true, () => false);
        if (!shown) silent.push(`${address}: nothing on the page`);
        else if (!(await read()) && !(await announced())) silent.push(`${address}: not said`);
      }
      await held(page, address);
    }
    expect(silent).toEqual([]);
    expectedRefusals(problems);
  });
}

test('states: each page on a server that keeps no research', async ({ page, problems }) => {
  test.setTimeout(240_000);
  await changed<object>(page, /\/api\/v1\/me$/, (answer) => ({ ...answer, userData: false }));
  for (const address of ['search?keywords=treaties', `doc/${volume}/d1`, 'browse/corpora', 'browse/scopes', 'research', 'research/notes', 'research/history', 'visits', 'collections', 'cloud', 'settings/tags', 'settings/projects', 'settings/sessions', 'settings/sessions/log', 'settings/word-cloud', 'settings/data', 'settings/keys', 'admin/status']) {
    await page.goto(address);
    await settled(page);
    await held(page, address);
  }
  expectedRefusals(problems);
});

test('states: Administration, for a reader who is not an admin', async ({ page }) => {
  await changed<object>(page, /\/api\/v1\/me$/, (answer) => ({ ...answer, roles: ['reader'] }));
  await page.goto('admin/library');
  await expect(textIn(page, 'Administration is for admins, and your account does not hold the role.')).toBeVisible();
  await held(page, 'admin/library');
});

// ─── A narrow screen ──────────────────────────────────────────────────────────

test('states: at 320 pixels, what the keyboard reaches behind the rail, and the menus and the sheet at the window’s edge', async ({ page }) => {
  test.setTimeout(120_000);
  const collection = await made(page, lists.collections, { name: 'States: a narrow screen' });
  await page.setViewportSize({ width: 320, height: 640 });

  // The bar over a selection wraps, its last button in the window as its first. Before the rails: one that was open comes back
  // with the next document, and here a rail is a sheet, with the text set aside behind it.
  await page.goto(`doc/${volume}/d1`);
  await settled(page);
  await page.locator('iframe.reader-frame').scrollIntoViewIfNeeded();
  await page.frameLocator('iframe.reader-frame').locator('.frus-document p.body').first().evaluate((paragraph) => {
    // From one place in the text to another, not from the paragraph's own ends, which have no offset for a colour to keep.
    const own = paragraph.ownerDocument;
    const walker = own.createTreeWalker(paragraph, NodeFilter.SHOW_TEXT);
    let words = walker.nextNode();
    while (words && words.nodeValue!.trim().length < 20) words = walker.nextNode();
    own.defaultView!.focus();
    own.getSelection()!.setBaseAndExtent(words!, 0, words!, 20);
  });
  const bar = page.getByRole('toolbar', { name: 'Selection' });
  await expect(bar).toBeVisible();
  await page.locator('iframe.reader-frame').focus();
  await page.keyboard.press('Alt+F10');
  await expect(bar.getByRole('button', { name: 'Highlight Yellow' })).toBeFocused();
  const verbs = await bar.getByRole('button').all();
  expect(verbs.length).toBeGreaterThan(4);
  for (const button of verbs) {
    const box = (await button.boundingBox())!;
    expect(box.x, await button.innerText()).toBeGreaterThanOrEqual(0);
    expect(box.x + box.width, await button.innerText()).toBeLessThanOrEqual(320);
  }
  // The text scrolled from under it, it goes, and the keyboard is back in the text.
  await page.evaluate(() => {
    const at = scrollY;
    scrollBy(0, 40);
    if (scrollY === at) scrollBy(0, -40);
  });
  await expect(bar).toHaveCount(0);
  await expect(page.locator('iframe.reader-frame')).toBeFocused();

  // The rail is a sheet over the page's foot, and what the focus reaches in the page comes up clear of it (WCAG 2.4.11).
  for (const rail of ['cite', 'research']) {
    await page.goto(`doc/${volume}/d1?rail=${rail}`);
    await settled(page);
    await expect(page.locator('.rail')).toBeVisible();
    for (const back of [false, true]) {
      const { findings } = await walk(page, { back });
      expect(findings.filter(({ inFrame }) => !inFrame).map(({ check, what }) => `${check}: ${what}`), `${rail}${back ? ', going back' : ''}`).toEqual([]);
    }
  }

  // A menu is drawn whole in the window, so the page doesn't scroll sideways to it (1.4.10).
  const past = () => page.locator('html').evaluate((root) => root.scrollWidth - root.clientWidth);
  for (const [address, name] of [
    ['browse', 'Analytics'],
    ['chronology?from=1960-11-01&to=1960-11-30', 'This Range'],
    [`collections/${collection.id}`, 'Sort by Date'],
  ] as const) {
    await page.goto(address);
    await settled(page);
    await press(page, page.getByRole('button', { name, exact: true }));
    const box = (await page.getByRole('menu', { name }).boundingBox())!;
    expect(box.x, name).toBeGreaterThanOrEqual(0);
    expect(box.x + box.width, name).toBeLessThanOrEqual(320);
    expect(await past(), name).toBeLessThanOrEqual(0);
    await page.keyboard.press('Escape');
  }

  // Add Documents: its four tabs in the sheet, and the search's field and its button one under the other.
  await choose(page, page.getByRole('button', { name: /^Add documents, a section heading/ }), 'Add Documents…');
  const sheet = page.getByRole('dialog', { name: 'Add Documents' });
  await expect(sheet).toBeVisible();
  for (const box of [sheet, sheet.locator('.tab-panel')]) {
    expect(await box.evaluate((element) => element.scrollWidth - element.clientWidth)).toBeLessThanOrEqual(0);
  }
  await page.keyboard.press('Escape');
  await expect(sheet).toHaveCount(0);

  // A table scrolls in its own box, which would cut off the menu of its last row: that one opens upward, whole in the box.
  // Under the settings of a reader who has set none: those the export's spec brings leave the fixtures' cloud three words,
  // too few for a menu to open upward over.
  await send(page, 'PATCH', 'api/v1/me/preferences', {
    wordCloud: { minLength: 3, minCount: 1, foldPlurals: true, filterMarkings: true, excludeBoilerplate: true },
  });
  await page.goto('cloud');
  await settled(page);
  const table = page.locator('.cloud-list');
  const last = table.locator('.cloud-word-menu').last();
  await last.getByRole('button').focus();
  await page.keyboard.press('Enter');
  const menu = (await last.getByRole('menu').boundingBox())!;
  const around = (await table.boundingBox())!;
  expect(menu.y).toBeGreaterThanOrEqual(around.y);
  expect(menu.y + menu.height).toBeLessThanOrEqual(around.y + around.height);
  expect(menu.x).toBeGreaterThanOrEqual(around.x);
  expect(menu.x + menu.width).toBeLessThanOrEqual(around.x + around.width);
});

test('states: at 320 pixels, a long classification wraps in its document’s note, after the words that say what it is', async ({ page }) => {
  // On one line it is wider than the screen, and made the text scroll sideways until FRUS-Explorer#2275.
  const marking = 'Secret; Verbatim Text; Operational Immediate; Eyes Only';
  await page.setViewportSize({ width: 320, height: 640 });
  await page.goto(`doc/${volume}/d96`);
  await settled(page);
  const frame = page.frameLocator('iframe.reader-frame');
  await expect(frame.locator('.fn-list .classification-chip')).toHaveText(marking);
  // The words before it are the note's own text, in the list and in the note over its mark, for a screen reader: a name on the
  // chip itself, which has no role, may be passed over.
  for (const note of [frame.locator('.fn-list li', { hasText: marking }), frame.locator('aside.fn-source')]) {
    await expect(note).toContainText(`Classification markings: ${marking}`);
  }
  await expect(frame.locator('.classification-chip[aria-label]')).toHaveCount(0);
  // Neither the text nor the page around it scrolls sideways (WCAG 1.4.10).
  for (const root of [frame.locator('html'), page.locator('html')]) {
    expect(await root.evaluate((element) => element.scrollWidth - element.clientWidth)).toBeLessThanOrEqual(0);
  }
  await axeCheck(page);
});

test('states: a chart drawn again in its column as a larger text narrows it', async ({ page }) => {
  await page.goto('analytics/archives?band=2&lens=centralFileClasses');
  await settled(page);
  const column = page.locator('.analytics-canvas').first();
  await expect(column.locator('svg')).toBeVisible();
  const past = () => column.evaluate((box) => Math.round(box.querySelector('svg')!.getBoundingClientRect().right - box.getBoundingClientRect().right));
  await expect.poll(past).toBeLessThanOrEqual(1);
  const before = await column.evaluate((box) => box.clientWidth);
  // The text alone, as a browser's own setting enlarges it under a page that is drawn already (WCAG 1.4.4).
  await page.locator('html').evaluate((root) => root.style.setProperty('font-size', '200%'));
  await expect.poll(() => column.evaluate((box) => box.clientWidth)).toBeLessThan(before);
  await expect.poll(past).toBeLessThanOrEqual(1);
});

// ─── Colours the system forces ────────────────────────────────────────────────

test('states: what is chosen, and the words of a figure, in the colours a contrast theme forces', async ({ page }) => {
  test.setTimeout(120_000);
  // The app's own appearance, chosen before the theme was: its figures follow the theme's ground all the same.
  await page.addInitScript(() => localStorage.setItem('frus.appearance', 'light'));
  for (const address of ['analytics/corpus?term=treaties', 'analytics/archives', 'analytics/people']) {
    await page.goto(address);
    await expect(page.locator('.analytics-chart svg').first()).toBeVisible();
    await page.emulateMedia({ forcedColors: 'active', colorScheme: 'dark' });
    await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
    await expect.poll(() => figureContrast(page), address).toEqual([]);
    await page.emulateMedia({ forcedColors: null, colorScheme: null });
    await expect(page.locator('html')).toHaveAttribute('data-theme', 'light');
  }
  for (const address of ['search?keywords=treaties', `graph/${volume}/d2`, `related/${volume}/d1`, 'analytics/semantic', 'browse', 'settings/tags', 'research']) {
    await page.goto(address);
    await settled(page);
    // The name at the top is a link to Search, and the link beside it shows where the page is; and a scope's check and the
    // bar beside a row of the graph are drawn with the state, not by it.
    const others = (await chosen(page)).filter(({ what }) => !/(a\.brand|button\.graph-row).*: looks the same$|button\.scope-chip.*, by colour alone$/.test(what));
    expect.soft(others, address).toEqual([]);
  }
});
