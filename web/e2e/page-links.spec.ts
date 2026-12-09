// PLAN's S35a's done-when: Playwright goes from a volume's Contents to its Preface and to its Index on Chromium, by
// keyboard alone, with no axe violations, each opened where the kit's PageLink sends a line of the volume's own
// Contents, as the app's readers do. With FRUS_E2E_PAGE_LINKS, on the smoke test's Standalone server, whose index
// holds the three fixture volumes: frus1961-63v06's Contents links its Preface by a page of its front matter,
// `#pg_III`, which the kit's grammar reads as a page in Roman numerals since FRUS-Explorer#2036 (L39), and its Index by
// page 315, on which no document is printed and the Index begins, whose division the line opens (L39, #2074). The
// main suite, over the synthetic export, whose index holds neither page, follows a page nothing opens to the volume's
// page in Browse (browse-link-card.spec.ts).
import { axeCheck } from './axe';
import { expect, test } from './fixtures';
import { tabTo } from './keyboard';

const standalone = !!process.env.FRUS_E2E_PAGE_LINKS;
const volume = 'frus1961-63v06';

/** The Contents lines this spec follows: the link's page, its name, and the section it opens, with its heading. */
const lines = [
  { href: 'frusexplorer://doc/%23pg_III', name: 'Preface', id: 'preface', heading: 'Preface' },
  { href: 'frusexplorer://doc/%23pg_315', name: 'Index', id: 'index', heading: 'Index' },
];

test('goes from a volume’s Contents to its Preface and to its Index by their pages, by keyboard alone', async ({ page }) => {
  test.skip(!standalone, 'runs on the smoke test’s Standalone server, with FRUS_E2E_PAGE_LINKS');
  // Three axe passes, over the Contents and two sections, one of them the Index's 1,200 links.
  test.setTimeout(120_000);
  await page.goto(`doc/${volume}/toc`);
  const heading = page.getByRole('heading', { level: 1 });
  await expect(heading).toHaveText('Contents');
  await axeCheck(page);

  const frame = page.frameLocator('iframe.reader-frame');
  for (const line of lines) {
    // The line, as the kit's serializer writes it: a link to the page, named by the section's title.
    const link = frame.locator(`a[href="${line.href}"]`);
    await expect(link).toHaveAccessibleName(line.name);
    await tabTo(page, link, 80);
    await page.keyboard.press('Enter');
    // It opens the section in the reader, as a cross-reference to it opens, with no notice.
    await expect(page).toHaveURL(new RegExp(`/doc/${volume}/${line.id}$`));
    await expect(heading).toHaveText(line.heading);
    await expect(heading).toBeFocused();
    await expect(page.locator('.reader-main .notice')).toHaveText('');
    await axeCheck(page);
    // Back returns to the Contents.
    await page.goBack();
    await expect(page).toHaveURL(new RegExp(`/doc/${volume}/toc$`));
    await expect(heading).toHaveText('Contents');
  }
});
