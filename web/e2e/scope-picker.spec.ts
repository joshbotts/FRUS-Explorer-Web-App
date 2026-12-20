// S38f's done-when (docs/PLAN.md): on each of the seven screens with a scope menu, the scope picker that took the place of
// its select (src/shell/ScopePicker.tsx) is held to axe with its panel closed, open and filtered, and, open, to what the
// sweep holds every page to at 320 CSS pixels and with its text at 200%, in the dark, and to what forced colours take
// away; with nothing typed its long lists stand folded, drawing no rows; with something typed, the folds' headings are
// plain and how many choices were found is said; and a scope is chosen three ways, each into the address: by typing in its
// search field, from a folded list opened in place, and by the keyboard alone. A volume scope of the test's own, of a volume
// the index does not hold, stays readable among the choices and says why it is off; and a scope no list holds, a
// document's cloud, is named on the button. Against the image with the synthetic export imported, whose index holds
// frus1894Nicaragua, frus1961-63v06 and frus1969-76v01. At the root alone: a path before the addresses changes nothing the
// picker shows.
import type { Page } from '@playwright/test';
import { type Finding, forcedColours, inTheDark, labelInName, reflow, twiceTheSize } from './audit';
import { axeCheck, scan } from './axe';
import { expect, test, underPath } from './fixtures';
import { inFirefox, said } from './keyboard';
import { lists } from './leftovers';
import { send } from './notes';
import { expectScope, foldButton, foldedScope, keyScope, openScopes, type ScopeLabel, scopeButton, scopeChoice, scopePanel, typeScope } from './scope';

test.skip(underPath, 'the same pickers as at the root');

/** The volume scope the test makes, of a volume the fixtures' index does not hold. */
const unindexed = 'E2E scope picker: Vienna before';

/** A scope chosen: the words typed or the folded lists opened, the choice, and the address that follows. */
interface Choice {
  way: string | string[];
  name: string | RegExp;
  value: string;
  address: RegExp;
  /** What the address no longer holds, for a choice of the whole. */
  not?: RegExp;
}

interface Screen {
  name: string;
  address: string;
  label: ScopeLabel;
  /** The folded lists, folded while nothing is typed. */
  folds: string[];
  typed: Choice;
  folded: Choice;
  keyed: Choice;
}

const volumeOf = (id: string) => new RegExp(`[?&]volume=${id}(&|$)`);
const subseriesOf = (name: string) => new RegExp(`[?&]subseries=${name}(&|$)`);
const administrationOf = (id: string) => new RegExp(`[?&]administration=${id}(&|$)`);
const kennedyKhrushchev = /Kennedy-Khrushchev Exchanges/;
const narrowed = /[?&](volume|subseries|administration|topic)=/;

const screens: Screen[] = [
  {
    name: 'Corpus Analytics',
    address: 'analytics/corpus?term=treaties',
    label: 'Analysis scope',
    folds: ['By Subseries', 'By Subject', 'By Volume'],
    typed: { way: 'khrushchev', name: kennedyKhrushchev, value: 'volume:frus1961-63v06', address: volumeOf('frus1961-63v06') },
    folded: { way: ['By Volume', '1894'], name: /Nicaragua \(Mosquito Territory\)/, value: 'volume:frus1894Nicaragua', address: volumeOf('frus1894Nicaragua') },
    keyed: { way: 'all indexed', name: 'All indexed volumes', value: 'whole', address: /analytics\/corpus/, not: narrowed },
  },
  {
    name: 'Person Analytics',
    address: 'analytics/people',
    label: 'Analysis scope',
    folds: ['By Subseries', 'By Subject', 'By Volume'],
    typed: { way: 'mosquito', name: /Nicaragua \(Mosquito Territory\)/, value: 'volume:frus1894Nicaragua', address: volumeOf('frus1894Nicaragua') },
    folded: { way: ['By Subseries'], name: '1961-63', value: 'subseries:1961-63', address: subseriesOf('1961-63') },
    keyed: { way: 'foundations', name: /Foundations of Foreign Policy/, value: 'volume:frus1969-76v01', address: volumeOf('frus1969-76v01') },
  },
  {
    name: 'Cross-Reference Analytics',
    address: 'analytics/cross-references',
    label: 'Analysis scope',
    folds: ['By Subseries', 'By Subject', 'By Volume'],
    // A volume is found by its id too.
    typed: { way: 'frus1969-76v01', name: /Foundations of Foreign Policy/, value: 'volume:frus1969-76v01', address: volumeOf('frus1969-76v01') },
    folded: { way: ['By Subseries'], name: '1894', value: 'subseries:1894', address: subseriesOf('1894') },
    keyed: { way: 'all indexed', name: 'All indexed volumes', value: 'whole', address: /analytics\/cross-references/, not: narrowed },
  },
  {
    name: 'Archival Analytics',
    address: 'analytics/archives',
    label: 'Analysis scope',
    folds: ['By Subseries', 'By Subject', 'By Volume'],
    typed: { way: 'kennedy', name: 'John F. Kennedy', value: 'administration:kennedy', address: administrationOf('kennedy') },
    folded: { way: ['By Volume', '1961-63'], name: kennedyKhrushchev, value: 'volume:frus1961-63v06', address: volumeOf('frus1961-63v06') },
    keyed: { way: 'whole', name: 'Whole corpus', value: 'whole', address: /analytics\/archives/, not: narrowed },
  },
  {
    name: 'Series Maps',
    // Playwright's Firefox has no WebGL (playwright.config.ts): there the Timeline, whose bar is the map's.
    address: inFirefox ? 'analytics/semantic?show=chronology' : 'analytics/semantic',
    label: 'Analysis scope',
    folds: ['By Subseries', 'By Subject', 'By Volume'],
    typed: { way: 'nixon', name: 'Richard M. Nixon', value: 'administration:nixon', address: administrationOf('nixon') },
    folded: { way: ['By Subseries'], name: '1961-63', value: 'subseries:1961-63', address: subseriesOf('1961-63') },
    keyed: { way: 'khrushchev', name: kennedyKhrushchev, value: 'volume:frus1961-63v06', address: volumeOf('frus1961-63v06') },
  },
  {
    name: 'the Word Cloud',
    address: 'cloud',
    label: 'Scope',
    folds: ['Subseries', 'By Subject', 'Volume'],
    typed: { way: 'khrushchev', name: kennedyKhrushchev, value: 'vol:frus1961-63v06', address: /[?&]scope=vol(%3A|:)frus1961-63v06(&|$)/ },
    folded: { way: ['Volume', '1894'], name: /Nicaragua \(Mosquito Territory\)/, value: 'vol:frus1894Nicaragua', address: /[?&]scope=vol(%3A|:)frus1894Nicaragua(&|$)/ },
    keyed: { way: 'all indexed', name: 'All Indexed Volumes', value: 'corpus', address: /[?&]scope=corpus(&|$)/ },
  },
  {
    name: 'About the Series',
    address: 'about',
    // Its label names the scope shown: "Scope: Whole series".
    label: /^Scope: /,
    folds: ['By Subseries', 'By Subject'],
    typed: { way: '1961', name: '1961-63', value: 'subseries:1961-63', address: subseriesOf('1961-63') },
    folded: { way: ['By Subseries', '1890s'], name: '1894', value: 'subseries:1894', address: subseriesOf('1894') },
    keyed: { way: 'whole', name: 'Whole series', value: 'whole', address: /\/about/, not: narrowed },
  },
];

let made: string | undefined;
test.beforeAll(async ({ browser, baseURL }) => {
  const page = await browser.newPage({ baseURL });
  await page.goto('browse');
  made = ((await send(page, 'POST', lists['volume-scopes'], { name: unindexed, volumeIds: ['frus1961-63v05'] })) as { id: string }).id;
  await page.close();
});
test.afterAll(async ({ browser, baseURL }) => {
  if (!made) return;
  const page = await browser.newPage({ baseURL });
  await page.goto('browse');
  await send(page, 'DELETE', `${lists['volume-scopes']}/${made}`);
  await page.close();
});

/** Once the screen has its heading and its picker, and nothing more is on its way. */
async function settled(page: Page, label: ScopeLabel) {
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await expect(page.locator('main h1[data-loading="true"]')).toHaveCount(0);
  await expect(scopeButton(page, label)).toBeVisible({ timeout: 30_000 });
  await page.waitForLoadState('networkidle');
}

/** The names drawn on a map, which may touch as they move, each whole in the list beside it (sweep.spec.ts). */
const ofMapNames = ({ what }: Finding) => what.split('” and ').every((each) => /semantic-map-name|series-graph|archival-network/.test(each));

/** What the sweep holds every page to at 320 pixels, with its text at 200% and in the dark, with the panel open; and forced colours. */
async function heldOpen(page: Page, label: ScopeLabel) {
  const own = (findings: Finding[]) => findings.filter(({ inFrame }) => !inFrame).map(({ check, what }) => `${check}: ${what}`);
  expect(own((await reflow(page)).filter((found) => found.check.includes('sideways') || (!/^(ellipsis|lines)/.test(found.what) && !ofMapNames(found))))).toEqual([]);
  expect(own((await twiceTheSize(page)).filter((found) => !found.check.includes('sideways') && !ofMapNames(found)))).toEqual([]);
  expect(await inTheDark(page, () => scan(page)), 'the page follows the system into the dark').toBe(true);
  expect(own(await labelInName(page))).toEqual([]);
  // Only the panel's own: what else a screen draws by its colour alone is the audit's (audit.ts).
  expect(own(await forcedColours(page)).filter((what) => what.includes('scope-picker'))).toEqual([]);
  await expect(scopePanel(page, label)).toBeVisible();
}

for (const screen of screens) {
  test(`the scope picker on ${screen.name}: held open and filtered, and a scope chosen by typing, from a folded list and by keyboard`, async ({ page }) => {
    test.setTimeout(180_000);
    const { label } = screen;
    await page.goto(screen.address);
    await settled(page, label);
    await axeCheck(page);

    // Open, nothing typed: the long lists folded, drawing no rows.
    const panel = await openScopes(page, label);
    for (const fold of screen.folds) await expect(foldButton(panel, fold)).toHaveAttribute('aria-expanded', 'false');
    await expect(panel.locator('.scope-picker-folded')).toHaveCount(0);
    if (screen.name === 'Corpus Analytics') {
      // A scope of the reader's with nothing indexed is read, and says why it cannot be chosen.
      const off = scopeChoice(panel, `${unindexed} — none indexed yet`);
      await expect(off).toHaveAttribute('aria-disabled', 'true');
      await off.focus();
      await page.keyboard.press('Enter');
      await expect(off).toBeFocused();
      await expect(page).not.toHaveURL(/[?&]volumes=/);
    }
    await axeCheck(page);
    await heldOpen(page, label);

    // Filtered: each list's matches alone, the folds' headings plain, and how many were found said.
    await panel.getByRole('searchbox').fill('1961');
    await expect(said(page)).toHaveText(/^[\d,]+ match(es)? found\.$/);
    for (const fold of screen.folds) await expect(foldButton(panel, fold)).toHaveCount(0);
    await axeCheck(page);
    await page.keyboard.press('Escape');
    await expect(scopePanel(page, label)).toHaveCount(0);
    await expect(scopeButton(page, label)).toBeFocused();

    // By typing, from a folded list opened in place, and by keyboard alone.
    for (const [choice, choose] of [
      [screen.typed, () => typeScope(page, label, screen.typed.way as string, screen.typed.name)],
      [screen.folded, () => foldedScope(page, label, screen.folded.way as string[], screen.folded.name)],
      [screen.keyed, () => keyScope(page, label, screen.keyed.way as string, screen.keyed.name)],
    ] as const) {
      await choose();
      await expect(page).toHaveURL(choice.address);
      if (choice.not) await expect(page).not.toHaveURL(choice.not);
      await expectScope(page, label, choice.value);
    }
    await settled(page, label);
    await axeCheck(page);
  });
}

test('names a document’s cloud on the Word Cloud’s picker, though no list holds it', async ({ page }) => {
  await page.goto(`cloud?scope=${encodeURIComponent('doc:frus1961-63v06/d1')}`);
  await settled(page, 'Scope');
  await expect(scopeButton(page, 'Scope')).toHaveAccessibleName('Scope Document d1');
  await expectScope(page, 'Scope', 'doc:frus1961-63v06/d1');
});
