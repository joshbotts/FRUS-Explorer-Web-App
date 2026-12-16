// The axe check (SPEC, check 11): WCAG 2.2 AA and axe's best practices, over the app and the
// reader's frame together, since some rules weigh the frame against the page around it.
import AxeBuilder from '@axe-core/playwright';
import type { Page } from '@playwright/test';
import { auditStop } from './audit';
import { expect } from './fixtures';

const tags = ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa', 'best-practice'];

/**
 * Scans the page as it is: neither the app's own markup nor the kit's page in the reader's frame
 * may violate a rule. The kit's known failures were allowed in the frame until
 * joshbotts/FRUS-Explorer#1578, and so, from S21b's follow-ups to S24e's pin move, was target-size on
 * an index's and a table of contents' links in entries that hold links alone, under 24 pixels, which
 * joshbotts/FRUS-Explorer#1898 boxes.
 */
export async function axeCheck(page: Page): Promise<void> {
  try {
    await scan(page);
  } finally {
    // With FRUS_E2E_AUDIT, the accessibility audit's own checks at this stop, read into its file (PLAN's S36c).
    await auditStop(page, tags);
  }
}

/** The scan alone, for the sweep's look at the dark appearance, which the audit's own checks make for themselves. */
export async function scan(page: Page): Promise<void> {
  let results = await new AxeBuilder({ page }).withTags(tags).analyze();
  // A collection's live preview builds its page again a second after a change (S18e), and a scan that
  // meets its frame between two pages cannot reach it: the scan is made again once the frame holds its
  // next page (S18f). A frame that stays out of reach still fails below.
  if (results.incomplete.some((result) => result.id === 'frame-tested') && (await page.locator('iframe.preview-frame').count()) > 0) {
    await settledPreview(page);
    results = await new AxeBuilder({ page }).withTags(tags).analyze();
  }
  // A node in the frame has a target path through it: the iframe's selector, then its own.
  const lines = (inFrame: boolean) =>
    results.violations.flatMap((violation) =>
      violation.nodes
        .filter((node) => node.target.length > 1 === inFrame)
        .map((node) => `${violation.id} (${violation.impact}): ${node.target.join(' >>> ')}`),
    );
  expect(lines(false), 'violations in the app’s own markup').toEqual([]);
  expect(lines(true), 'violations in the reader’s frame').toEqual([]);
  // A frame axe could not reach is reported as incomplete, not as a violation; none may be.
  expect(results.incomplete.filter((result) => result.id === 'frame-tested')).toEqual([]);
}

/**
 * Once the preview has built what the last change asks: no page on its way, then the second the preview
 * waits for edits to settle and a little more, then none on its way again.
 */
async function settledPreview(page: Page): Promise<void> {
  const idle = () => page.waitForFunction(() => !document.querySelector('.preview-surface[aria-busy="true"]'));
  await idle();
  await page.waitForTimeout(1_500);
  await idle();
}
