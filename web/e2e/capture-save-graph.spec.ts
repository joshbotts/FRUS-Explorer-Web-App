// S34c on the smoke test's Standalone server, with FRUS_E2E_GRAPH (the graph step of scripts/compose-smoke --e2e): the
// graph of frus1961-63v06's d79 at three hops, over the index of the three fixture volumes, saved from Save As by keyboard
// as a working corpus, on Chromium with no axe violations. Its question says where the graph draws pages that they are
// left out, the save keeps every document the graph draws and none of its pages, and its Archives Visit… says how many
// targets a visit of those documents lists before any add, which Escape leaves unmade. The main suite's saves, over the
// synthetic export, are `capture-save.spec.ts`'s.
import { axeCheck } from './axe';
import { chooseFrom, keptKeys, literal, outcome, posted, question, removeSaved, type Saved } from './captureSave';
import { expect, test, textIn } from './fixtures';
import { getJSON } from './notes';

const standalone = !!process.env.FRUS_E2E_GRAPH;

interface Node {
  id: string;
  kind: string;
  isPageNode: boolean;
  documentNumber?: string;
}

test('saves a graph at three hops, its pages left out, and says what a visit of its documents lists first', async ({ page }) => {
  test.skip(!standalone, 'runs on the smoke test’s Standalone server, with FRUS_E2E_GRAPH');
  test.setTimeout(120_000);
  const answered = page.waitForResponse((response) => /\/documents\/d79\/graph$/.test(new URL(response.url()).pathname));
  await page.goto('graph/frus1961-63v06/d79?degree=3');
  const graph = (await (await answered).json()) as { nodes: Node[] };
  await removeSaved(page);
  try {
    await expect(page.getByRole('heading', { level: 1, name: 'Cross-References' })).toBeVisible();
    await expect(textIn(page, 'Drawing the graph…')).toHaveCount(0);
    const number = graph.nodes.find((node) => node.kind === 'central')?.documentNumber;
    const label = `FRUS, 1961–1963, vol. VI, ${number ? `Doc. ${number}` : 'd79'}`;
    // The documents the graph draws, and its pages, which no document stands for.
    const drawn = graph.nodes.filter((node) => ['central', 'inbound', 'outbound', 'extended'].includes(node.kind) && !node.isPageNode);
    const pages = graph.nodes.filter((node) => node.isPageNode);
    expect(drawn.length).toBeGreaterThan(10);

    const toolbar = page.locator('.graph-save').getByRole('button', { name: 'Save As' });
    await chooseFrom(page, toolbar, 'Working Corpus…', false);
    const lines = question(page).locator('.statement p');
    await expect(lines.first()).toHaveText(new RegExp(`^Cross-reference graph of ${literal(label)}, at three hops\\.$`));
    await expect(lines.nth(1)).toHaveText(/^[\d,]+ of [\d,]+ documents indexed on this server\.$/);
    if (pages.length > 0) {
      await expect(lines).toHaveCount(3);
      await expect(lines.nth(2)).toHaveText(
        new RegExp(`^The graph’s ${pages.length.toLocaleString('en-US')} cited pages? could not be resolved to (a document|documents) and (is|are) left out\\.$`),
      );
    } else {
      await expect(lines).toHaveCount(2);
    }
    await axeCheck(page);
    const saved = posted(page, /\/graph\/working-corpus$/);
    await page.keyboard.press('Enter');
    const corpus = (await (await saved).json()) as Saved;
    await expect(outcome(page)).toHaveText(`Saved as the working corpus “${corpus.name}”`);
    await expect(toolbar).toBeFocused();
    // Every document drawn, those a volume's cluster stands for among the rest, and no page.
    const kept = await keptKeys(page, corpus.id);
    expect(kept).toHaveLength(corpus.documentCount);
    for (const node of drawn) expect(kept).toContain(node.id);
    for (const node of pages) expect(kept).not.toContain(node.id);

    // Archives Visit…: the picker says first how many targets a visit of those documents lists, and Escape adds nothing.
    await chooseFrom(page, toolbar, 'Archives Visit…', true);
    const picker = page.getByRole('dialog', { name: 'Add to Archives Visit' });
    await expect(picker.locator('.plan-picker-banner')).toHaveText(
      new RegExp(
        `^Adding ${corpus.documentCount.toLocaleString('en-US')} documents: their archival sources and unprinted references, ` +
          `from the cross-reference graph of ${literal(label)}, at three hops\\. On this server a visit of these documents lists ` +
          '[\\d,]+ targets?(, from the [\\d,]+ documents? indexed here)?\\.( [^.]+\\.)?$',
      ),
    );
    await axeCheck(page);
    await page.keyboard.press('Escape');
    await expect(picker).toHaveCount(0);
    await expect(toolbar).toBeFocused();
    const visits = await getJSON<{ items: Saved[] }>(page, 'api/v1/me/visits');
    expect(visits.items.filter((item) => item.name.startsWith('Cross-references of '))).toEqual([]);
  } finally {
    await removeSaved(page);
  }
});
