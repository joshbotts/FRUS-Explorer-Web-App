// The suite's test: any console error or policy violation in the app or the reader's frame, or an
// uncaught error, fails it.
import { test as base, expect } from '@playwright/test';
import { auditWatch } from './audit';

// Playwright's own picture of a page adds a style to it, which the page's policy refuses in WebKit, saying so. A style of the
// app's own refused so would be let off there too, and is caught in Chromium, which CI runs.
const ownPicture = process.env.FRUS_E2E_BROWSER === 'webkit' ? /^Refused to apply a stylesheet because its hash/ : null;

export const test = base.extend<{ problems: string[] }>({
  problems: [
    async ({ page }, use) => {
      const problems: string[] = [];
      page.on('pageerror', (error) => problems.push(`page error: ${error.message}`));
      page.on('console', (message) => {
        if (message.type() === 'error' && !ownPicture?.test(message.text())) problems.push(`console: ${message.text()}`);
      });
      const audited = await auditWatch(page);
      await use(problems);
      audited();
      expect(problems).toEqual([]);
    },
    { auto: true },
  ],
});

/**
 * Whether the suite runs at a path before the addresses, as the smoke test's second run does. A spec for the root alone
 * skips by it, `test.skip(underPath, …)`: a skip that asks for `baseURL` runs after the hooks have begun, and a hook that
 * cleans up what another never made fails the test it skips.
 */
export const underPath = new URL(process.env.FRUS_E2E_BASE_URL ?? 'http://localhost:8080/').pathname !== '/';

export { expect };
