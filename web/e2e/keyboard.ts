// Reaching a control by keyboard alone: Tab, or Shift+Tab, until it has focus, in the app or the
// reader's frame; and, from PLAN's S36c, how the focus is drawn where it stands.
import type { Frame, LaunchOptions, Locator, Page } from '@playwright/test';

/**
 * What starts a browser with caret browsing on, as F7 turns it on in Chrome and Firefox: the arrow keys move through a
 * page's text, and with Shift select it. WebKit has none. Chromium keeps only the last --blink-settings, so the switch
 * repeats the hover and pointer settings Playwright's headless launch passes.
 */
export const caretBrowsing: LaunchOptions =
  process.env.FRUS_E2E_BROWSER === 'firefox'
    ? { firefoxUserPrefs: { 'accessibility.browsewithcaret': true } }
    : process.env.FRUS_E2E_BROWSER === 'webkit'
      ? {}
      : { args: ['--blink-settings=primaryHoverType=2,availableHoverTypes=2,primaryPointerType=4,availablePointerTypes=4,caretBrowsingEnabled=true'] };

export const inFirefox = process.env.FRUS_E2E_BROWSER === 'firefox';

/**
 * Firefox's Tab goes from a page's last control to the window's own, its toolbar and its tabs, and comes round to the page's
 * first from there. Playwright's Firefox has no such controls: the press moves nothing, and its window no longer has the
 * focus, without which a frame's last control hands Tab to nothing. A press of the pointer at the page's top, or on the
 * heading of a dialog over it, gives the focus back, as the window's controls do.
 */
export async function comeRound(page: Page): Promise<void> {
  if (!inFirefox) return;
  const heading = page.locator('dialog:modal').last().locator('h1, h2').first();
  if ((await heading.count()) > 0) {
    await heading.click();
    return;
  }
  await page.evaluate(() => window.scrollTo(0, 0));
  await page.mouse.click(1, 1);
}

/**
 * Whether what has the focus is what had it when this was last asked, a date's field, which is a stop for each of its parts,
 * aside; and whether that is a frame, whose own document says what has it there.
 */
function stayed(): { same: boolean; frame: boolean } {
  const asked = window as unknown as { frusAt?: Element | null };
  const active = document.activeElement;
  const same = asked.frusAt === active && !active?.matches('input[type="date"], input[type="time"], input[type="month"]');
  asked.frusAt = active;
  return { same, frame: active instanceof HTMLIFrameElement };
}

/**
 * Whether the last press of Tab moved nothing, in the app or in the frame that has the keyboard. The frame's own answer
 * counts only where the frame had the keyboard before the press too: a document of one stop gives it again each time Tab
 * comes in.
 */
async function movedNothing(page: Page): Promise<boolean> {
  const here = await page.evaluate(stayed);
  if (!here.frame) return here.same;
  const frame = await focusedFrame(page);
  const inside = (await frame?.evaluate(stayed).catch(() => null)) ?? null;
  return here.same && inside?.same === true;
}

/** Presses Tab until `target` has focus, its document included; fails after `limit` presses. */
export async function tabTo(page: Page, target: Locator, limit = 40, key = 'Tab'): Promise<number> {
  if (inFirefox) await movedNothing(page);
  for (let presses = 1; presses <= limit; presses++) {
    await page.keyboard.press(key);
    const focused = await target
      .evaluate((element) => element === element.ownerDocument.activeElement && element.ownerDocument.hasFocus(), undefined, {
        timeout: 1_000,
      })
      .catch(() => false);
    if (focused) return presses;
    if (inFirefox && key === 'Tab' && (await movedNothing(page))) await comeRound(page);
  }
  throw new Error(`${key} never reached ${target.toString()} in ${limit} presses`);
}

/** Presses Shift+Tab until `target` has focus, as `tabTo` presses Tab. */
export function backTabTo(page: Page, target: Locator, limit = 40): Promise<number> {
  return tabTo(page, target, limit, 'Shift+Tab');
}

/** What was last said to a screen reader without the focus moving (shell/announce.ts): by the shell, which no dialog covers. */
export function said(page: Page): Locator {
  return page.locator('.announcer:not(dialog *)');
}

/** The same while a dialog is open, which says it itself, the page around it being unread. */
export function saidInDialog(page: Page): Locator {
  return page.locator('dialog[open] .announcer').last();
}

/** One stop of the keyboard's: what has the focus, and what is wrong with how it is drawn. */
export interface FocusStop {
  /** Whether it is in a frame: the reader's page or a collection's preview, whose markup is the kit's. */
  inFrame: boolean;
  /** Its element's name and class, with its accessible name as the markup gives it. */
  what: string;
  /** Where it is drawn, in the window. */
  box: { x: number; y: number; width: number; height: number };
  /** How many stops ago it was met before in this walk, or 0: `walk` (audit.ts) numbers its walks. */
  seen: number;
  /** Not drawn with its focus (WCAG 2.4.7), its ring cut off, covered, or off the screen (2.4.11). */
  problems: string[];
}

/** What the page's own script reads of the element with the focus; `walk` names the walk whose stops it numbers. */
function readFocus(walk: number): (Omit<FocusStop, 'inFrame'> & { frame: false }) | { frame: true; box: FocusStop['box'] } | null {
  const active = document.activeElement;
  if (!active || active === document.body || active === document.documentElement) return null;
  const boxOf = (element: Element) => {
    const { left: x, top: y, width, height } = element.getBoundingClientRect();
    return { x, y, width, height };
  };
  const stops = ((window as unknown as { frusWalk?: { walk: number; stops: Element[] } }).frusWalk ??= { walk, stops: [] });
  if (stops.walk !== walk) Object.assign(stops, { walk, stops: [] });
  if (active instanceof HTMLIFrameElement) {
    if (!stops.stops.includes(active)) stops.stops.push(active);
    const box = boxOf(active);
    return { frame: true, box: { ...box, x: box.x + active.clientLeft, y: box.y + active.clientTop } };
  }
  const at = stops.stops.indexOf(active);
  const seen = at < 0 ? 0 : stops.stops.length - at;
  // A date's field keeps the focus for each of its parts, which is one stop.
  if (active !== stops.stops.at(-1)) stops.stops.push(active);

  const ringed = (element: Element | null | undefined) => {
    if (!element) return false;
    const style = getComputedStyle(element);
    return style.outlineStyle !== 'none' && parseFloat(style.outlineWidth) >= 1 && !/^rgba\(.*, 0\)$|^transparent$/.test(style.outlineColor);
  };
  // The ring is the element's own, or, for a control drawn by another element, as a card's hidden radio, its
  // neighbour's or one around it.
  const drawn = getComputedStyle(active).opacity !== '0';
  const near = [drawn ? active : null, active.nextElementSibling, active.parentElement, active.parentElement?.parentElement];
  const ring = near.find(ringed);
  const problems: string[] = [];
  const shown = ring ?? active;
  const box = boxOf(shown);
  // A heading, a region or a dialog that takes the focus from the app, not from Tab, is read and not drawn.
  const operable = active.matches('a[href], button, input, select, textarea, summary, [tabindex]:not([tabindex="-1"]), [contenteditable="true"], [role="menuitem"], [role="option"]');
  if (operable && !ring) problems.push('not drawn with its focus');
  if (operable && (box.width < 4 || box.height < 4)) problems.push(`drawn ${Math.round(box.width)} by ${Math.round(box.height)}`);
  if (ring) {
    // How many of the ring's four sides a scroller or a box around it cuts off.
    const style = getComputedStyle(ring);
    const reach = parseFloat(style.outlineOffset) + parseFloat(style.outlineWidth) / 2;
    const cut = new Set<string>();
    for (let around = ring.parentElement; around && around !== document.body; around = around.parentElement) {
      const clip = getComputedStyle(around);
      const outer = around.getBoundingClientRect();
      const left = outer.left + around.clientLeft;
      const top = outer.top + around.clientTop;
      if (clip.overflowX !== 'visible') {
        if (box.x - reach < left - 0.5) cut.add('left');
        if (box.x + box.width + reach > left + around.clientWidth + 0.5) cut.add('right');
      }
      if (clip.overflowY !== 'visible') {
        if (box.y - reach < top - 0.5) cut.add('top');
        if (box.y + box.height + reach > top + around.clientHeight + 0.5) cut.add('bottom');
      }
      if (clip.position === 'fixed') break;
    }
    if (cut.size > 1) problems.push(`its ring cut off at the ${[...cut].sort().join(', ')}`);
  }
  // What of it is in the window, less what a box around it scrolls or cuts away: SC 2.4.11 asks that some of it show.
  let [left, top, right, bottom] = [Math.max(0, box.x), Math.max(0, box.y), Math.min(innerWidth, box.x + box.width), Math.min(innerHeight, box.y + box.height)];
  for (let around = shown.parentElement; around && around !== document.body; around = around.parentElement) {
    const clip = getComputedStyle(around);
    const outer = around.getBoundingClientRect();
    if (clip.overflowX !== 'visible') [left, right] = [Math.max(left, outer.left), Math.min(right, outer.right)];
    if (clip.overflowY !== 'visible') [top, bottom] = [Math.max(top, outer.top), Math.min(bottom, outer.bottom)];
    if (clip.position === 'fixed') break;
  }
  if (operable && (right <= left || bottom < top)) problems.push('off the screen');
  else if (operable && getComputedStyle(shown).pointerEvents !== 'none') {
    const label = active.closest('label') ?? (active.id ? document.querySelector(`label[for="${CSS.escape(active.id)}"]`) : null);
    const own = (hit: Element | null) => hit !== null && (shown.contains(hit) || active.contains(hit) || hit.contains(active) || (label?.contains(hit) ?? false));
    const hits = [[0.5, 0.5], [0.05, 0.1], [0.95, 0.1], [0.05, 0.9], [0.95, 0.9]].map(([x, y]) => document.elementFromPoint(left + (right - left) * x!, top + (bottom - top) * y!));
    const covering = hits.filter((hit) => !own(hit));
    if (covering.length === hits.length) problems.push(`covered by ${covering[0] ? `${covering[0].tagName.toLowerCase()}.${covering[0].className}` : 'nothing the page names'}`);
  }

  const labelled = active.getAttribute('aria-labelledby')?.split(/\s+/).map((id) => document.getElementById(id)?.textContent ?? '').join(' ');
  const labels = active instanceof HTMLInputElement || active instanceof HTMLSelectElement || active instanceof HTMLTextAreaElement ? [...(active.labels ?? [])] : [];
  const name = labelled || active.getAttribute('aria-label') || labels.map((label) => label.textContent).join(' ') || active.textContent || active.getAttribute('title') || '';
  const kind = active.getAttribute('role') ?? (active instanceof HTMLInputElement ? `input:${active.type}` : active.tagName.toLowerCase());
  const classes = typeof active.className === 'string' && active.className ? `.${active.className.trim().split(/\s+/).join('.')}` : '';
  return { frame: false, what: `${kind}${classes} “${name.replace(/\s+/g, ' ').trim().slice(0, 80)}”`, box, seen, problems };
}

/** The frame whose element has the focus in `page`, or null. */
async function focusedFrame(page: Page): Promise<Frame | null> {
  const handle = await page.evaluateHandle(() => document.activeElement);
  const element = handle.asElement();
  const frame = element ? await element.contentFrame() : null;
  await handle.dispose();
  return frame;
}

/** The keyboard's stop: the element with the focus, in the app or in a frame of it, or null when the page itself has it. */
export async function focusStop(page: Page, walk = 0): Promise<FocusStop | null> {
  const read = await page.evaluate(readFocus, walk);
  if (!read) return null;
  if (!read.frame) return { inFrame: false, what: read.what, box: read.box, seen: read.seen, problems: read.problems };
  const frame = await focusedFrame(page);
  const inside = frame ? await frame.evaluate(readFocus, walk) : null;
  // The frame's page has the keyboard, with no element of its own focused: the frame is the stop.
  if (!inside || inside.frame) return { inFrame: true, what: 'the frame’s page', box: read.box, seen: 0, problems: [] };
  const box = { ...inside.box, x: read.box.x + inside.box.x, y: read.box.y + inside.box.y };
  const problems = [...inside.problems];
  // On the frame's screen, but not on the window's, or under something the app draws over the frame.
  const covered = await page.evaluate(({ x, y, width, height }) => {
    const places = [[0.5, 0.5], [0.05, 0.1], [0.95, 0.1], [0.05, 0.9], [0.95, 0.9]].map(([left, top]) => [x + width * left!, y + height * top!] as const);
    return places.every(([left, top]) => document.elementFromPoint(left, top)?.tagName !== 'IFRAME');
  }, box);
  if (covered && problems.length === 0) problems.push('covered in the window, or off its screen');
  return { inFrame: true, what: inside.what, box, seen: inside.seen, problems };
}

/** What is wrong with how the focus is drawn now: nothing, when it is drawn, whole enough to see, and not covered. */
export async function focusProblems(page: Page): Promise<string[]> {
  const stop = await focusStop(page);
  return stop ? stop.problems : ['nothing has the focus'];
}
