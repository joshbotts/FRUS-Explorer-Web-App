// S34c's done-when (docs/PLAN.md): Playwright saves a range of Chronology and the cross-reference graph, by keyboard, on
// Chromium with no axe violations. Against the image with the synthetic export imported: November 1960's two documents
// of frus1961-63v06 saved from Chronology's This Range as a working corpus, the question the server writes said before the
// save and the line after it, and the question over a range of both volumes saying, while the legend's filter is on, that
// the filter does not narrow the save; and the graph of frus1961-63v06's d2, which a document of a volume the server
// lacks cites, saved from Save As as a working corpus and as the seeds of a new Archives Visit, the picker's line saying
// what a visit of them lists before the add and the screen's line what the add did. Each save is named by rule,
// “Chronology, …” or “Cross-references of …”, and each test removes those, and nothing else, since the suite runs twice
// on one store. The graph at three hops over the fixture index is `capture-save-graph.spec.ts`'s.
import { axeCheck } from './axe';
import { chooseFrom, keptKeys, literal, outcome, posted, question, removeSaved, type Saved, savedCorpora } from './captureSave';
import { expect, test, textIn } from './fixtures';
import { backTabTo, tabTo } from './keyboard';

test('saves a Chronology range as a working corpus from This Range, by keyboard', async ({ page }) => {
  test.setTimeout(60_000);
  await page.goto('chronology?from=1960-11-01&to=1960-11-30');
  await removeSaved(page);
  try {
    await expect(page.getByRole('heading', { level: 2, name: /^November 9, 1960/ })).toBeVisible();
    const menu = page.getByRole('button', { name: 'This Range' });
    await expect(menu).toHaveAttribute('title', 'Search in the displayed date range, build a word cloud from it, or save it as a working corpus');
    await tabTo(page, menu, 60);
    await page.keyboard.press('Enter');
    // The app's three items, the two hand-offs first.
    await expect(page.getByRole('menu', { name: 'This Range' }).getByRole('menuitem')).toHaveText([
      'Search in this range',
      'Word Cloud for this range',
      'Save as Working Corpus…',
    ]);
    await axeCheck(page);
    await page.keyboard.press('Escape');
    await expect(menu).toBeFocused();
    await chooseFrom(page, menu, 'Save as Working Corpus…', true);
    await expect(question(page).locator('.statement p')).toHaveText([
      /^Chronology, Nov 1\s–\s30, 1960: every document whose dates overlap the range\.$/,
      '2 of 2 documents indexed on this server.',
      '2 are dated inside the range.',
    ]);
    // No name is asked: a range's corpus is named by rule, and Save has the keyboard.
    await expect(question(page).getByRole('textbox')).toHaveCount(0);
    await expect(question(page).getByRole('button', { name: 'Save' })).toBeFocused();
    await axeCheck(page);
    const saved = posted(page, /working-corpora\/chronology$/);
    await page.keyboard.press('Enter');
    const corpus = (await (await saved).json()) as Saved;
    // Named for the range, with the moment of the save, which the route tests hold to the kit's stamp.
    expect(corpus.name).toMatch(/^Chronology, Nov 1\s–\s30, 1960 — \S/);
    expect(corpus.documentCount).toBe(2);
    await expect(question(page)).toHaveCount(0);
    await expect(outcome(page)).toHaveText(`Saved as the working corpus “${corpus.name}”`);
    await expect(menu).toBeFocused();
    expect(await keptKeys(page, corpus.id)).toEqual(['frus1961-63v06/d1', 'frus1961-63v06/d2']);
    await axeCheck(page);

    // Over both volumes with the legend's filter on, the question says the filter does not narrow the save, and Escape
    // saves nothing.
    await page.goto('chronology?from=1890-01-01&to=1965-12-31&series=frus1961-63v06');
    await expect(textIn(page, /^Showing .* only$/)).toBeVisible();
    await chooseFrom(page, page.getByRole('button', { name: 'This Range' }), 'Save as Working Corpus…', true);
    await expect(question(page).locator('.statement p')).toHaveText([
      /^Chronology, Jan 1, 1890\s–\sDec 31, 1965: every document whose dates overlap the range\.$/,
      '3 of 3 documents indexed on this server.',
      '3 are dated inside the range.',
      'This saves every volume’s documents in the range, not just the ones you’re showing.',
    ]);
    await axeCheck(page);
    await page.keyboard.press('Escape');
    await expect(question(page)).toHaveCount(0);
    await expect(page.getByRole('button', { name: 'This Range' })).toBeFocused();
    expect(await savedCorpora(page, 'Chronology, ')).toEqual([corpus.id]);
  } finally {
    await removeSaved(page);
  }
});

test('saves a graph’s documents as a working corpus and as a new Archives Visit’s seeds, by keyboard', async ({ page }) => {
  test.setTimeout(60_000);
  const answered = page.waitForResponse((response) => /\/documents\/d2\/graph$/.test(new URL(response.url()).pathname));
  await page.goto('graph/frus1961-63v06/d2');
  const graph = (await (await answered).json()) as { nodes: { kind: string; documentNumber?: string }[] };
  await removeSaved(page);
  try {
    await expect(page.getByRole('heading', { level: 1, name: 'Cross-References' })).toBeVisible();
    await expect(textIn(page, 'Drawing the graph…')).toHaveCount(0);
    // The central document as both saves name it, by its volume and its printed number where it has one.
    const number = graph.nodes.find((node) => node.kind === 'central')?.documentNumber;
    const label = `FRUS, 1961–1963, vol. VI, ${number ? `Doc. ${number}` : 'd2'}`;
    const subject = `Cross-references of ${label}`;
    const toolbar = page.locator('.graph-save').getByRole('button', { name: 'Save As' });
    await expect(toolbar).toHaveAttribute('title', 'Save the graph’s documents as a working corpus, or add them to an Archives Visit');
    await chooseFrom(page, toolbar, 'Working Corpus…', false);
    await expect(question(page).locator('.statement p')).toHaveText([
      new RegExp(`^Cross-reference graph of ${literal(label)}, at one hop\\.$`),
      // The citer is of a volume the server lacks, and is kept all the same.
      '1 of 2 documents indexed on this server.',
    ]);
    await axeCheck(page);
    const saved = posted(page, /\/graph\/working-corpus$/);
    await page.keyboard.press('Enter');
    const corpus = (await (await saved).json()) as Saved;
    expect(corpus.name.startsWith(`${subject} — `)).toBe(true);
    await expect(outcome(page)).toHaveText(`Saved as the working corpus “${corpus.name}”`);
    await expect(toolbar).toBeFocused();
    expect(await keptKeys(page, corpus.id)).toEqual(['frus1961-63v05/d134', 'frus1961-63v06/d2']);

    // Archives Visit…, from under the reference list: the picker says what a visit of the two lists before the add.
    const list = page.locator('.graph-list-save').getByRole('button', { name: 'Save As' });
    await chooseFrom(page, list, 'Archives Visit…', true);
    const picker = page.getByRole('dialog', { name: 'Add to Archives Visit' });
    await expect(picker.locator('.plan-picker-banner')).toHaveText(
      new RegExp(
        `^Adding 2 documents: their archival sources and unprinted references, from the cross-reference graph of ${literal(label)}, at one hop\\. ` +
          'On this server a visit of these documents lists [\\d,]+ targets?, from the 1 document indexed here\\.$',
      ),
    );
    await axeCheck(page);
    const newVisit = picker.getByRole('button', { name: 'New Archives Visit' });
    await backTabTo(page, newVisit);
    const made = posted(page, /\/me\/visits$/);
    await page.keyboard.press('Enter');
    const plan = (await (await made).json()) as Saved;
    expect(plan.name).toBe(subject);
    expect(plan.documentCount).toBe(2);
    await expect(outcome(page)).toHaveText(`Added 2 documents to “${subject}”`);
    await expect(picker).toHaveCount(0);
    await expect(list).toBeFocused();
    await axeCheck(page);
  } finally {
    await removeSaved(page);
  }
});
