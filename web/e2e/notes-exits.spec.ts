// S36d's done-when (docs/PLAN.md), the note editor's two gaps from L19: a note holding what Save would
// write and it did not open with asks before the browser takes it away, Back and Forward and the app's
// own moves to another page with the editor's Discard Changes?, in the app's words, where Keep Editing
// stays, another Back or Forward while it asks stays too, and Discard Changes goes on with the move it
// asked about, and a reload with the browser's own question, which staying answers; a note holding
// nothing new goes at once, by each; the page moved to takes the focus at its heading; and a new note
// starts filed under the project the user works in, as the app's does, which leaving it so does not
// count as a change. On Chromium with no axe violations. Against the image, which each test leaves
// with no notes, none of its projects, and the user in Global Context.
import type { Locator, Page } from '@playwright/test';
import { axeCheck } from './axe';
import { d1Text, d2Header, d2Text } from './expected';
import { expect, test } from './fixtures';
import { documentPath } from './highlights';
import { getJSON, notes, removeNotesAndSummaries, send, settle } from './notes';

const projectName = 'Notes exits test';
const d1 = /\/doc\/frus1961-63v06\/d1(\?|$)/;
const d2 = /\/doc\/frus1961-63v06\/d2(\?|$)/;
const contents = /\/browse\/frus1961-63v06\/comp1$/;

test.afterEach(async ({ page }) => {
  // Away from the document first, whose page would read again what is removed, and a 404 is a console error.
  await page.goto('research');
  await send(page, 'PUT', 'api/v1/me/active-project', { projectId: null });
  await removeNotesAndSummaries(page);
  const list = await getJSON<{ items: { id: string; name: string }[] }>(page, 'api/v1/me/projects');
  for (const project of list.items) if (project.name === projectName) await send(page, 'DELETE', `api/v1/me/projects/${project.id}`);
});

/** The Research rail's Add Note, the rail open: a new note, its text in focus. */
async function addNote(page: Page): Promise<{ editor: Locator; body: Locator }> {
  const rail = page.getByRole('complementary', { name: 'Research' });
  await expect(rail).toBeVisible();
  await rail.getByRole('button', { name: 'Add Note', exact: true }).click();
  const editor = page.getByRole('dialog', { name: 'New Research Note' });
  const body = editor.getByRole('textbox', { name: 'Research note body' });
  await expect(body).toBeFocused();
  return { editor, body };
}

/** The app's Research page, by its link in the header, which the page itself follows: the editor's modal dialog keeps the reader's pointer and keys from the page behind it. */
async function followResearchLink(page: Page) {
  await page.locator('header.app-header nav a[href$="/research"]').evaluate((link) => (link as HTMLAnchorElement).click());
}

test('asks Discard Changes? before Back or Forward takes a note holding changes, and goes at once from one holding none', async ({ page }) => {
  // The volume's contents, d2 by its link, and d1 by d2's own link to it: three entries of the app's history.
  await page.goto('browse/frus1961-63v06/comp1');
  await page.getByRole('link', { name: d2Header }).click();
  await expect(page).toHaveURL(d2);
  const frame = page.frameLocator('iframe.reader-frame');
  await expect(frame.getByText(d2Text)).toBeVisible();
  await frame.getByRole('link', { name: 'Document 1' }).click();
  await expect(page).toHaveURL(d1);
  await expect(frame.getByText(d1Text)).toBeVisible();
  await page.goBack();
  await expect(page).toHaveURL(d2);
  await expect(frame.getByText(d2Text)).toBeVisible();

  // A new note with text: Forward asks, in the app's words, the address stepped back while it asks,
  // and Keep Editing stays, with the text.
  await page.getByRole('button', { name: 'Research' }).click();
  const { editor, body } = await addNote(page);
  await page.keyboard.type('Unsaved thought.');
  await page.goForward();
  const question = page.getByRole('alertdialog', { name: 'Discard Changes?' });
  await expect(question).toContainText('This note has not been saved.');
  await expect(page).toHaveURL(d2);
  await expect(question.getByRole('button', { name: 'Keep Editing' })).toBeFocused();
  await axeCheck(page);
  await question.getByRole('button', { name: 'Keep Editing' }).click();
  await expect(question).toHaveCount(0);
  await expect(page).toHaveURL(d2);
  await expect(body).toHaveText('Unsaved thought.');

  // Back asks again; Forward while it asks stays where it is, the question up; and Discard Changes
  // takes the Back it asked about, with the note and no note made, the contents' heading in focus.
  await page.goBack();
  await expect(question).toBeVisible();
  await expect(page).toHaveURL(d2);
  await page.goForward();
  await expect(page).toHaveURL(d2);
  await expect(question).toBeVisible();
  await expect(body).toHaveText('Unsaved thought.');
  await question.getByRole('button', { name: 'Discard Changes' }).click();
  await expect(page).toHaveURL(contents);
  await expect(page.getByRole('link', { name: d2Header })).toBeVisible();
  await expect(page.locator('main h1')).toBeFocused();
  await expect(editor).toHaveCount(0);
  expect(await notes(page)).toEqual([]);

  // A new note with nothing in it goes with Forward at once, asking nothing, and the history's
  // entries are as they were: Forward again is d2, and d1 after it, its heading in focus.
  await page.goForward();
  await expect(page).toHaveURL(d2);
  await addNote(page);
  await page.goForward();
  await expect(page).toHaveURL(d1);
  await expect(frame.getByText(d1Text)).toBeVisible();
  await expect(page.locator('main h1')).toBeFocused();
  await expect(editor).toHaveCount(0);
  await expect(page.getByRole('alertdialog')).toHaveCount(0);
  expect(await notes(page)).toEqual([]);
});

test('asks the browser’s own question before a reload takes a note holding changes, and reloads at once from one holding none', async ({ page }) => {
  await page.goto(documentPath);
  const frame = page.frameLocator('iframe.reader-frame');
  await expect(frame.getByText(d1Text)).toBeVisible();
  await page.getByRole('button', { name: 'Research' }).click();
  const { editor, body } = await addNote(page);
  await page.keyboard.type('Unsaved thought.');

  // The browser asks, in its own words, which a page cannot set; staying keeps the note and its text.
  const asked = page.waitForEvent('dialog');
  const reloading = page.reload({ timeout: 3_000 }).then(
    () => 'reloaded',
    () => 'stayed',
  );
  const dialog = await asked;
  expect(dialog.type()).toBe('beforeunload');
  await dialog.dismiss();
  expect(await reloading).toBe('stayed');
  await expect(body).toHaveText('Unsaved thought.');

  // Discarded, there is nothing to lose: a new note with nothing in it reloads at once.
  await body.press('Escape');
  await page.getByRole('alertdialog', { name: 'Discard Changes?' }).getByRole('button', { name: 'Discard Changes' }).click();
  await expect(editor).toHaveCount(0);
  await addNote(page);
  const dialogs: string[] = [];
  page.on('dialog', (shown) => {
    dialogs.push(shown.type());
    void shown.accept();
  });
  await page.reload();
  await expect(frame.getByText(d1Text)).toBeVisible();
  await expect(editor).toHaveCount(0);
  expect(dialogs).toEqual([]);
  expect(await notes(page)).toEqual([]);
});

test('asks Discard Changes? before the app moves to another page from a note’s changes, and goes at once from a note as it opened', async ({ page }) => {
  await page.goto('research');
  await send(page, 'POST', 'api/v1/me/volumes/frus1961-63v06/documents/d1/notes', {
    bodyText: 'A saved thought.',
    runs: null,
    userTagIds: [],
    projectIds: [],
    selectedSummaryIds: [],
  });
  await page.goto(documentPath);
  await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();
  await page.getByRole('button', { name: 'Research' }).click();
  const rail = page.getByRole('complementary', { name: 'Research' });
  const row = rail.locator('#research-notes').getByRole('button', { name: /^A saved thought\./ });
  const editor = page.getByRole('dialog', { name: 'Edit Note' });
  const research = page.getByRole('heading', { level: 1, name: 'Research' });

  // Opened and left as it opened, the note goes with the move at once, and the page's heading takes the focus.
  await row.click();
  await expect(editor).toBeVisible();
  await followResearchLink(page);
  await expect(research).toBeVisible();
  await expect(research).toBeFocused();
  await expect(editor).toHaveCount(0);
  await expect(page.getByRole('alertdialog')).toHaveCount(0);

  // Changed, it asks in the app's words for an edit: Keep Editing stays, with the change.
  await page.goBack();
  await expect(page).toHaveURL(d1);
  await row.click();
  const body = editor.getByRole('textbox', { name: 'Research note body' });
  await body.click();
  await settle(page);
  await page.keyboard.press('ControlOrMeta+End');
  await settle(page);
  await page.keyboard.type(' And more.');
  await followResearchLink(page);
  const question = page.getByRole('alertdialog', { name: 'Discard Changes?' });
  await expect(question).toContainText('Your changes to this note have not been saved.');
  await question.getByRole('button', { name: 'Keep Editing' }).click();
  await expect(question).toHaveCount(0);
  await expect(page).toHaveURL(d1);
  await expect(body).toHaveText('A saved thought. And more.');

  // Discard Changes goes on, and the note is as it was saved.
  await followResearchLink(page);
  await question.getByRole('button', { name: 'Discard Changes' }).click();
  await expect(research).toBeVisible();
  await expect(research).toBeFocused();
  await expect(editor).toHaveCount(0);
  expect((await notes(page)).map((note) => note.bodyText)).toEqual(['A saved thought.']);
});

test('files a new note under the project the user works in, which Discard leaves without asking, and saves it there', async ({ page }) => {
  await page.goto('research');
  const project = (await send(page, 'POST', 'api/v1/me/projects', { name: projectName })) as { id: string };
  await page.goto(documentPath);
  await expect(page.frameLocator('iframe.reader-frame').getByText(d1Text)).toBeVisible();
  const picker = page.getByRole('combobox', { name: 'Switch project context' });
  await picker.selectOption({ label: projectName });
  await expect(picker.locator('option:checked')).toHaveText(projectName);

  // Ticked as it opens; left so, Discard asks nothing.
  await page.getByRole('button', { name: 'Research' }).click();
  let { editor } = await addNote(page);
  await expect(editor.getByRole('checkbox', { name: projectName, exact: true })).toBeChecked();
  await axeCheck(page);
  await editor.getByRole('button', { name: 'Discard' }).click();
  await expect(editor).toHaveCount(0);
  await expect(page.getByRole('alertdialog')).toHaveCount(0);

  // Written and saved, it is filed there.
  ({ editor } = await addNote(page));
  await expect(editor.getByRole('checkbox', { name: projectName, exact: true })).toBeChecked();
  await page.keyboard.type('Filed under the project.');
  await editor.getByRole('button', { name: 'Save' }).click();
  await expect(editor).toHaveCount(0);
  const [made] = await notes(page);
  expect(made.bodyText).toBe('Filed under the project.');
  expect(made.projectIds).toEqual([project.id]);
});
