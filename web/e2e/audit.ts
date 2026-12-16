// The accessibility audit's checks that axe has no rule for (PLAN's S36c; SPEC, Accessibility and language), on the page
// as it stands: axe in the dark appearance too, and its rules that are off by default; the page at 320 CSS pixels (WCAG
// 1.4.10), with its text at twice the size (1.4.4) and with the spacing a reader may set (1.4.12), where nothing may be
// cut off, drawn over other text or lost past the window's edge, and only maps, tables and figures may scroll both ways;
// nothing moving for a reader who asks for less motion; what forced colours take from what is drawn; and the keyboard's
// walk: every control reached, its focus drawn and not covered, with no trap. Each reading says whether it is of the app's
// own markup or of the kit's page in a frame. The sweep (sweep.spec.ts) runs them over every route. With FRUS_E2E_AUDIT
// naming a file, axeCheck runs them at every stop of the whole suite, so over every sheet, menu and state its specs reach,
// and adds each reading to the file, a line of JSON. Nothing fails for what they find, and the page is put back nearly as it
// was: a test that goes on from a place in its text, or that times what it does, may still fail for having been read, so a
// pass in this mode is not what the suite is held to.
import { appendFileSync, existsSync, mkdirSync, readFileSync } from 'node:fs';
import { dirname } from 'node:path';
import AxeBuilder from '@axe-core/playwright';
import { type Frame, type Page, test } from '@playwright/test';
import { comeRound, type FocusStop, focusStop, inFirefox } from './keyboard';

/** One thing found: the check that found it, and in whose markup. */
export interface Finding {
  check: string;
  inFrame: boolean;
  what: string;
}

/** The text-spacing a reader may set (WCAG 1.4.12), as a style sheet of the page's own: its policy refuses a style element. */
const spacing = `* { line-height: 1.5 !important; letter-spacing: 0.12em !important; word-spacing: 0.16em !important; }
p { margin-bottom: 2em !important; }`;

/** What `readLayout` finds in one document: sets of short descriptions, so that two readings can be compared. */
interface Layout {
  /** How far the page runs past the window's side, in pixels, and the outermost elements that do. */
  past: number;
  spilling: string[];
  /** Boxes that scroll sideways with no table, figure, map or code in them. */
  sideways: string[];
  /** Text cut off by a box around it, or by its own box's ellipsis. */
  cut: string[];
  /** Two texts drawn over each other. */
  over: string[];
  /** Text smaller than 10 pixels. */
  small: string[];
}

function readLayout(): Layout {
  /** An element's name, class and text, with the nearest named thing around it. */
  const named = (element: Element | null, text?: string) => {
    if (!element) return '';
    const one = (of: Element) => {
      const classes = (of.getAttribute('class') ?? '').trim().split(/\s+/).filter(Boolean).slice(0, 2).map((name) => `.${name}`).join('');
      return `${of.tagName.toLowerCase()}${of.id && !/[:«»]/.test(of.id) ? `#${of.id}` : ''}${classes}`;
    };
    let around = element.parentElement;
    while (around && !around.id && !around.getAttribute('class')) around = around.parentElement;
    const said = (text ?? element.textContent ?? '').replace(/\s+/g, ' ').trim().slice(0, 60);
    return `${around && around !== document.body ? `${one(around)} ` : ''}${one(element)}${said ? ` “${said}”` : ''}`;
  };
  const modals = [...document.querySelectorAll('dialog:modal')];
  const root: Element = modals[modals.length - 1] ?? document.body;
  const styles = new Map<Element, CSSStyleDeclaration>();
  const styleOf = (element: Element) => {
    let style = styles.get(element);
    if (!style) styles.set(element, (style = getComputedStyle(element)));
    return style;
  };

  /** Whether nothing is cut off at an element's edge: a run of text, or no box at all. A drawing in a line of text cuts. */
  const boxless = (element: Element) => (styleOf(element).display === 'inline' && !(element instanceof SVGSVGElement)) || styleOf(element).display === 'contents';

  const past = document.documentElement.scrollWidth - document.documentElement.clientWidth;
  const spilling: string[] = [];
  if (past > 1) {
    const outside = [...document.body.querySelectorAll('*')].filter((element) => {
      if (!element.checkVisibility() || element.getBoundingClientRect().right <= document.documentElement.clientWidth + 1) return false;
      for (let around = element.parentElement; around && around !== document.body; around = around.parentElement) {
        if (styleOf(around).overflowX !== 'visible' && around.getBoundingClientRect().right <= document.documentElement.clientWidth + 1) return false;
      }
      return true;
    });
    for (const element of outside) if (!outside.includes(element.parentElement!)) spilling.push(named(element));
  }

  const sideways: string[] = [];
  for (const element of [root, ...root.querySelectorAll('*')]) {
    const style = styleOf(element);
    if (style.overflowX !== 'auto' && style.overflowX !== 'scroll') continue;
    if (element.scrollWidth <= element.clientWidth + 1 || !element.checkVisibility()) continue;
    // A dialog fits whatever it holds: a table in one scrolls in a box of its own.
    if (element !== root && (element.matches('textarea, pre, input') || element.querySelector('table, figure, canvas, svg:not(.symbol), pre, [role="grid"], [role="table"]'))) continue;
    sideways.push(`${named(element)}: ${element.scrollWidth} in ${element.clientWidth}`);
  }

  const cut: string[] = [];
  const small: string[] = [];
  const texts: { element: Element; rect: DOMRect; text: string }[] = [];
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  const range = document.createRange();
  for (let node = walker.nextNode(); node; node = walker.nextNode()) {
    const text = node.nodeValue!.trim();
    const element = node.parentElement;
    if (!text || !element || element.closest('script, style, noscript, option, title, desc, textarea')) continue;
    if (!element.checkVisibility({ checkOpacity: true, checkVisibilityCSS: true })) continue;
    range.selectNodeContents(node);
    const rects = [...range.getClientRects()].filter((rect) => rect.width > 0.5 && rect.height > 0.5);
    if (rects.length === 0) continue;
    const size = parseFloat(styleOf(element).fontSize);
    let hidden = false;
    const cuts = new Set<string>();
    for (let around: Element | null = element, freeX = false, freeY = false; around && around !== document.body; around = around.parentElement) {
      const style = styleOf(around);
      if (boxless(around)) continue;
      const clipsX = style.overflowX === 'hidden' || style.overflowX === 'clip';
      const clipsY = style.overflowY === 'hidden' || style.overflowY === 'clip';
      if (clipsX || clipsY) {
        const outer = around.getBoundingClientRect();
        const svg = around instanceof SVGElement;
        const left = outer.left + around.clientLeft;
        const top = outer.top + around.clientTop;
        const right = svg ? outer.right : left + around.clientWidth;
        const bottom = svg ? outer.bottom : top + around.clientHeight;
        // Text for a screen reader alone, in a box of a pixel.
        if (right - left <= 2 || bottom - top <= 2) {
          hidden = true;
          break;
        }
        for (const rect of rects) {
          if (clipsX && !freeX && (rect.right > right + 1.5 || rect.left < left - 1.5)) cuts.add(style.textOverflow === 'ellipsis' ? 'ellipsis' : 'side');
          // A line's box is a little taller than its letters: cut when a fifth of it is out.
          if (clipsY && !freeY && (rect.bottom > bottom + rect.height / 5 || rect.top < top - rect.height / 5)) {
            cuts.add(style.webkitLineClamp && style.webkitLineClamp !== 'none' ? 'lines' : 'foot');
          }
        }
      }
      if (style.overflowX === 'auto' || style.overflowX === 'scroll') freeX = true;
      if (style.overflowY === 'auto' || style.overflowY === 'scroll') freeY = true;
      if (style.position === 'fixed') break;
    }
    if (hidden) continue;
    const titled = element.closest('[title]')?.getAttribute('title')?.includes(text) ? ', whole in its tooltip' : '';
    for (const how of cuts) cut.push(`${how}${titled}: ${named(element, text)}`);
    if (size < 10) small.push(`${size}px: ${named(element, text)}`);
    // Only what the boxes around it let show can be drawn over.
    for (const rect of rects) {
      let [left, top, right, bottom] = [rect.left, rect.top, rect.right, rect.bottom];
      for (let around: Element | null = element; around && around !== document.body; around = around.parentElement) {
        const style = styleOf(around);
        if (boxless(around)) continue;
        const outer = around.getBoundingClientRect();
        if (style.overflowX !== 'visible') [left, right] = [Math.max(left, outer.left), Math.min(right, outer.right)];
        if (style.overflowY !== 'visible') [top, bottom] = [Math.max(top, outer.top), Math.min(bottom, outer.bottom)];
        if (style.position === 'fixed') break;
      }
      if (right - left > 1 && bottom - top > 1) texts.push({ element, rect: new DOMRect(left, top, right - left, bottom - top), text });
    }
  }

  // Texts over each other: both drawn where they cross, so neither is under a menu or a pinned bar.
  const over: string[] = [];
  texts.sort((a, b) => a.rect.top - b.rect.top);
  const drawn = ({ element }: { element: Element }, x: number, y: number) => {
    if (x < 0 || y < 0 || x >= innerWidth || y >= innerHeight) return true;
    const hit = document.elementFromPoint(x, y);
    return hit !== null && (element.contains(hit) || hit.contains(element));
  };
  for (let first = 0; first < texts.length && over.length < 40; first += 1) {
    const a = texts[first]!;
    for (let second = first + 1; second < texts.length; second += 1) {
      const b = texts[second]!;
      if (b.rect.top > a.rect.bottom) break;
      if (a.element === b.element || a.element.contains(b.element) || b.element.contains(a.element)) continue;
      const width = Math.min(a.rect.right, b.rect.right) - Math.max(a.rect.left, b.rect.left);
      const height = Math.min(a.rect.bottom, b.rect.bottom) - Math.max(a.rect.top, b.rect.top);
      if (width < 2 || height < Math.min(a.rect.height, b.rect.height) * 0.4) continue;
      const x = Math.max(a.rect.left, b.rect.left) + width / 2;
      const y = Math.max(a.rect.top, b.rect.top) + height / 2;
      if (drawn(a, x, y) && drawn(b, x, y)) over.push(`${named(a.element, a.text)} and ${named(b.element, b.text)}`);
    }
  }
  const once = (list: string[]) => [...new Set(list)];
  return { past: past > 1 ? past : 0, spilling: once(spilling), sideways: once(sideways), cut: once(cut), over: once(over), small: once(small) };
}

/** The page and the frames in it, each with whether its markup is the kit's. */
function documentsOf(page: Page): { frame: Frame; inFrame: boolean }[] {
  return page
    .frames()
    .filter((frame) => !frame.isDetached())
    .map((frame) => ({ frame, inFrame: frame !== page.mainFrame() }));
}

/** Two frames drawn and a moment after, so that what a change of size sets off has been drawn. */
async function drawnAgain(page: Page, milliseconds = 120): Promise<void> {
  await page.evaluate((wait) => new Promise<void>((done) => setTimeout(() => requestAnimationFrame(() => requestAnimationFrame(() => done())), wait)), milliseconds);
}

/** Every document's layout, a frame that goes while it is read passed over. */
async function layouts(page: Page): Promise<{ inFrame: boolean; layout: Layout }[]> {
  const read: { inFrame: boolean; layout: Layout }[] = [];
  for (const { frame, inFrame } of documentsOf(page)) {
    const layout = await frame.evaluate(readLayout).catch(() => null);
    if (layout) read.push({ inFrame, layout });
  }
  return read;
}

/** What `now` holds that `before` did not, as findings of `check`. */
function changed(check: string, before: { inFrame: boolean; layout: Layout }[], now: { inFrame: boolean; layout: Layout }[]): Finding[] {
  const found: Finding[] = [];
  now.forEach(({ inFrame, layout }, index) => {
    const was = before[index]?.layout;
    const add = (kind: string, list: string[]) => list.forEach((what) => found.push({ check: `${check}: ${kind}`, inFrame, what }));
    const fresh = (list: string[], old: string[] | undefined) => list.filter((what) => !old?.includes(what));
    if (layout.past) add('the page scrolls sideways', [`${layout.past} pixels: ${layout.spilling.slice(0, 5).join(' | ')}`]);
    add('a box scrolls sideways', layout.sideways);
    add('text cut off', fresh(layout.cut, was?.cut));
    add('text over text', fresh(layout.over, was?.over));
  });
  return found;
}

/** The page as it stands: text cut off or drawn over other text before anything is changed, and text too small to read. */
export async function asItStands(page: Page): Promise<Finding[]> {
  const found: Finding[] = [];
  for (const { inFrame, layout } of await layouts(page)) {
    const add = (check: string, list: string[]) => list.forEach((what) => found.push({ check, inFrame, what }));
    if (layout.past) add('as it stands: the page scrolls sideways', [`${layout.past} pixels: ${layout.spilling.slice(0, 5).join(' | ')}`]);
    add('as it stands: text cut off', layout.cut);
    add('as it stands: text over text', layout.over);
    add('as it stands: small text', layout.small);
  }
  return found;
}

/** The page at 320 CSS pixels (WCAG 1.4.10), as a window of 1280 is at 400%. */
export async function reflow(page: Page): Promise<Finding[]> {
  const before = await layouts(page);
  return atSize(page, { width: 320, height: 640 }, async () => changed('320 pixels', before, await layouts(page)));
}

/** The page's text at twice the size (WCAG 1.4.4): the window at 200%, and then the text alone, as a browser's own setting makes it. */
export async function twiceTheSize(page: Page): Promise<Finding[]> {
  const before = await layouts(page);
  const window = page.viewportSize()!;
  // Never under 320 pixels, at which the page is read of itself: a spec may have narrowed the window already.
  const zoomed = await atSize(page, { width: Math.max(320, Math.round(window.width / 2)), height: Math.round(window.height / 2) }, async () =>
    changed('zoomed to 200%', before, await layouts(page)),
  );
  await page.evaluate(() => void (document.documentElement.style.fontSize = '200%'));
  await drawnAgain(page);
  const large = changed('text at 200%', before, await layouts(page)).filter((finding) => !finding.inFrame);
  await page.evaluate(() => void (document.documentElement.style.fontSize = ''));
  await drawnAgain(page);
  return [...zoomed, ...large];
}

/** The page with the text spacing a reader may set (WCAG 1.4.12). */
export async function spaced(page: Page): Promise<Finding[]> {
  const before = await layouts(page);
  const set = (frame: Frame, on: boolean) =>
    frame
      .evaluate(
        ([rules, on]) => {
          const held = window as unknown as { frusSpacing?: CSSStyleSheet };
          if (on) {
            held.frusSpacing = new CSSStyleSheet();
            held.frusSpacing.replaceSync(rules as string);
            document.adoptedStyleSheets = [...document.adoptedStyleSheets, held.frusSpacing];
          } else document.adoptedStyleSheets = document.adoptedStyleSheets.filter((sheet) => sheet !== held.frusSpacing);
        },
        [spacing, on] as const,
      )
      .catch(() => {});
  for (const { frame } of documentsOf(page)) await set(frame, true);
  await drawnAgain(page);
  const found = changed('text spacing', before, await layouts(page));
  for (const { frame } of documentsOf(page)) await set(frame, false);
  await drawnAgain(page);
  return found;
}

/** Does `work` with the window at `size`, then puts the window back as it was. */
async function atSize<T>(page: Page, size: { width: number; height: number }, work: () => Promise<T>): Promise<T> {
  const was = page.viewportSize()!;
  await page.setViewportSize(size);
  await drawnAgain(page, 250);
  try {
    return await work();
  } finally {
    await page.setViewportSize(was);
    await drawnAgain(page, 250);
  }
}

/** What still moves for a reader who asks for less motion (the page asks the system, WCAG 2.3.3 and SPEC). */
export async function stillMoving(page: Page): Promise<Finding[]> {
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await drawnAgain(page);
  const found: Finding[] = [];
  for (const { frame, inFrame } of documentsOf(page)) {
    const moving = await frame
      .evaluate(() => [
        ...document
          .getAnimations()
          .filter((animation) => animation.playState === 'running' && Number(animation.effect?.getComputedTiming().duration ?? 0) > 1)
          .map((animation) => {
            const target = (animation.effect as KeyframeEffect | null)?.target;
            return `${target?.tagName.toLowerCase()}.${target?.className}`;
          }),
        ...(getComputedStyle(document.documentElement).scrollBehavior === 'smooth' ? ['the page scrolls smoothly'] : []),
      ])
      .catch(() => []);
    moving.forEach((what) => found.push({ check: 'less motion: still moving', inFrame, what }));
  }
  await page.emulateMedia({ reducedMotion: null });
  return found;
}

/**
 * The buttons and links that say they are chosen, pressed or the current page, and do not look it (WCAG 1.4.1, 1.4.11):
 * each is read with its state and, for a moment, with the other, and is named where the two look the same, or differ by
 * colours alone and by less than 3 to 1; or where its ground is a selection's in forced colours and its words are forced
 * too, which the browser writes on the page's ground over it. A check the app draws as the state changes, and what is
 * drawn of the row around a button, are not seen this way, and are for a person to look for.
 */
function readChosen(): string[] {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 1;
  const ink = canvas.getContext('2d', { willReadFrequently: true })!;
  const light = (colour: string, ground: string) => {
    for (const each of [ground, colour]) {
      ink.fillStyle = each;
      ink.fillRect(0, 0, 1, 1);
    }
    const [r, g, b] = [...ink.getImageData(0, 0, 1, 1).data].slice(0, 3).map((part) => (part / 255 <= 0.04045 ? part / 255 / 12.92 : ((part / 255 + 0.055) / 1.055) ** 2.4));
    return 0.2126 * r! + 0.7152 * g! + 0.0722 * b!;
  };
  const page = getComputedStyle(document.body).backgroundColor;
  /** What is drawn of an element, its parts and the marks its style adds: its colours, and all that is not a colour. */
  const look = (element: Element) => {
    const colours: string[] = [];
    const rest: string[] = [];
    for (const each of [element, ...element.querySelectorAll('*')]) {
      for (const mark of [null, '::before', '::after']) {
        const style = getComputedStyle(each, mark);
        if (mark && style.content === 'none') continue;
        const edge = parseFloat(style.borderTopWidth) > 0 && style.borderTopStyle !== 'none';
        const start = parseFloat(style.borderLeftWidth) > 0 && style.borderLeftStyle !== 'none';
        const ring = style.outlineStyle !== 'none';
        colours.push(style.color, style.backgroundColor, edge ? style.borderTopColor : page, start ? style.borderLeftColor : page, ring ? style.outlineColor : page);
        rest.push(style.fontWeight, style.fontStyle, style.textDecorationLine, style.borderTopWidth, style.borderLeftWidth, style.borderTopStyle, style.outlineStyle, style.backgroundImage, style.boxShadow, style.opacity, style.content);
      }
    }
    return { colours, rest: rest.join('|') };
  };
  const still = new CSSStyleSheet();
  still.replaceSync('* { transition: none !important; }');
  document.adoptedStyleSheets = [...document.adoptedStyleSheets, still];
  const found = new Set<string>();
  for (const element of document.querySelectorAll(':is(a, button):is([aria-pressed], [aria-current]:not([aria-current="false"]))')) {
    if (!element.checkVisibility()) continue;
    const state = element.hasAttribute('aria-pressed') ? 'aria-pressed' : 'aria-current';
    const value = element.getAttribute(state)!;
    const as = look(element);
    if (state === 'aria-current') element.removeAttribute(state);
    else element.setAttribute(state, value === 'true' ? 'false' : 'true');
    const other = look(element);
    element.setAttribute(state, value);
    const around = element.parentElement?.closest('[class]');
    const name = `${around ? `.${around.getAttribute('class')!.trim().split(/\s+/)[0]} ` : ''}${element.tagName.toLowerCase()}${element.getAttribute('class') ? `.${element.getAttribute('class')!.trim().split(/\s+/).join('.')}` : ''}[${state}]`;
    if (value === 'true' && matchMedia('(forced-colors: active)').matches && as.colours[1] !== other.colours[1] && getComputedStyle(element).getPropertyValue('forced-color-adjust') !== 'none') {
      found.add(`${name}: its words are written over the page’s ground`);
    }
    if (as.rest !== other.rest) continue;
    const ratios = as.colours.map((colour, index) => {
      const [one, two] = [light(colour, page), light(other.colours[index]!, page)];
      return (Math.max(one, two) + 0.05) / (Math.min(one, two) + 0.05);
    });
    const most = Math.max(1, ...ratios);
    if (most >= 3) continue;
    found.add(`${name}: ${most === 1 ? 'looks the same' : `${most.toFixed(2)} to 1, by colour alone`}`);
  }
  document.adoptedStyleSheets = document.adoptedStyleSheets.filter((sheet) => sheet !== still);
  return [...found];
}

/** What is chosen and does not look it, in the page's own colours and in forced ones. */
export async function chosen(page: Page): Promise<Finding[]> {
  const found = (await page.evaluate(readChosen)).map((what) => ({ check: 'chosen, and does not look it', inFrame: false, what }));
  await page.emulateMedia({ forcedColors: 'active' });
  found.push(...(await page.evaluate(readChosen)).map((what) => ({ check: 'forced colours: chosen, and does not look it', inFrame: false, what })));
  await page.emulateMedia({ forcedColors: null });
  return found;
}

/**
 * What forced colours take away: a thing drawn by its background alone, with no text, edge or mark of its own, which the
 * system's palette paints as the page. Whether each says something nothing else does is for a person to judge.
 */
export async function forcedColours(page: Page): Promise<Finding[]> {
  const read = () =>
    Array.from(document.querySelectorAll('body *'), (element) => {
      if (element instanceof SVGElement || element.childElementCount > 0 || (element.textContent ?? '').trim() || !element.checkVisibility()) return null;
      if (element.matches('input, select, textarea, canvas, img, iframe, progress, meter, option, br')) return null;
      const box = element.getBoundingClientRect();
      if (box.width < 3 || box.height < 3) return null;
      const style = getComputedStyle(element);
      const drawn = /^rgba\(.*, 0\)$|^transparent$/.test(style.backgroundColor) && style.backgroundImage === 'none' ? '' : style.backgroundColor;
      const edged = ['Top', 'Right', 'Bottom', 'Left'].some((side) => {
        const of = style as unknown as Record<string, string>;
        return of[`border${side}Style`] !== 'none' && parseFloat(of[`border${side}Width`]!) > 0;
      });
      return { what: `${element.parentElement?.getAttribute('class') ?? ''} > ${element.tagName.toLowerCase()}.${element.getAttribute('class') ?? ''}`, drawn, edged };
    });
  const found: Finding[] = [];
  for (const { frame, inFrame } of documentsOf(page)) {
    const before = await frame.evaluate(read).catch(() => []);
    await page.emulateMedia({ forcedColors: 'active' });
    const after = await frame.evaluate(read).catch(() => []);
    const canvas = await frame.evaluate(() => getComputedStyle(document.body).backgroundColor).catch(() => '');
    await page.emulateMedia({ forcedColors: null });
    const lost = new Map<string, number>();
    before.forEach((was, index) => {
      const now = after[index];
      if (was?.drawn && now && !now.edged && (now.drawn === '' || now.drawn === canvas)) lost.set(was.what, (lost.get(was.what) ?? 0) + 1);
    });
    for (const [what, count] of lost) found.push({ check: 'forced colours: drawn by its colour alone', inFrame, what: `${what} × ${count}` });
  }
  return found;
}

/**
 * Once the frames hold their pages: an appearance or a size the app follows gives the reader's frame another, which comes
 * when the server has answered for it. With `reader`, the appearance its page is to have, that page is waited for, or the
 * wait fails: without it nothing would say that it was never read.
 */
async function framesLoaded(page: Page, reader?: 'light' | 'dark'): Promise<void> {
  await drawnAgain(page, 200);
  if (reader) {
    const address = new RegExp(`[?&]colorScheme=${reader}\\b`);
    const frame = page.locator('iframe.reader-frame');
    await frame.and(page.locator(`[src*="colorScheme=${reader}"]`)).waitFor({ timeout: 10_000 });
    await (await (await frame.elementHandle())?.contentFrame())?.waitForURL(address, { timeout: 10_000 });
  }
  for (const { frame, inFrame } of documentsOf(page)) if (inFrame) await frame.waitForLoadState('load', { timeout: 5_000 }).catch(() => {});
  await page
    .waitForFunction(() => !document.querySelector('.preview-surface[aria-busy="true"]'), undefined, { timeout: 5_000 })
    .catch(() => {});
}

/**
 * Does `work` in the dark appearance, which the app takes from the system while the reader has chosen none, and puts the
 * light one back. Nothing is done where the page stays light, which is what is answered.
 */
export async function inTheDark(page: Page, work: () => Promise<void>): Promise<boolean> {
  const reading = (await page.locator('iframe.reader-frame').count()) > 0;
  await page.emulateMedia({ colorScheme: 'dark' });
  try {
    const dark = await page.waitForFunction(() => document.documentElement.dataset.theme === 'dark', undefined, { timeout: 2_000 }).then(() => true, () => false);
    await framesLoaded(page, reading && dark ? 'dark' : undefined);
    if (dark) await work();
    return dark;
  } finally {
    await page.emulateMedia({ colorScheme: null });
    await framesLoaded(page, reading ? 'light' : undefined);
  }
}

/**
 * The contrast of a figure's text (WCAG 1.4.3), which axe leaves undecided where an SVG draws it: its colour against what
 * is painted under its middle, the figure's own marks and then the page's ground, at 4.5 to 1, or 3 to 1 where it is large.
 */
function readFigureContrast(): string[] {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 1;
  const ink = canvas.getContext('2d', { willReadFrequently: true })!;
  const parsed = new Map<string, [number, number, number, number]>();
  const colourOf = (value: string) => {
    let known = parsed.get(value);
    if (!known) {
      ink.clearRect(0, 0, 1, 1);
      ink.fillStyle = value;
      ink.fillRect(0, 0, 1, 1);
      const [r, g, b, a] = ink.getImageData(0, 0, 1, 1).data;
      parsed.set(value, (known = [r!, g!, b!, a! / 255]));
    }
    return known;
  };
  const over = ([r, g, b, a]: readonly number[], [x, y, z]: readonly number[]) => [r! * a! + x! * (1 - a!), g! * a! + y! * (1 - a!), b! * a! + z! * (1 - a!)];
  const light = (rgb: readonly number[]) => {
    const [r, g, b] = rgb.map((part) => (part / 255 <= 0.04045 ? part / 255 / 12.92 : ((part / 255 + 0.055) / 1.055) ** 2.4));
    return 0.2126 * r! + 0.7152 * g! + 0.0722 * b!;
  };
  /** An element's paint with how see-through it and everything around it is. */
  const paint = (element: Element) => {
    const style = getComputedStyle(element);
    const svg = element instanceof SVGElement && !(element instanceof SVGSVGElement);
    const value = svg ? style.fill : style.backgroundColor;
    if (value === 'none' || value.startsWith('url(')) return null;
    let clear = svg ? parseFloat(style.fillOpacity) : 1;
    for (let around: Element | null = element; around; around = around.parentElement) clear *= parseFloat(getComputedStyle(around).opacity);
    const [r, g, b, a] = colourOf(value);
    return [r, g, b, a * clear] as const;
  };
  // Every mark found by its place, whether or not the figure lets the pointer find it.
  const found = new CSSStyleSheet();
  found.replaceSync('svg, svg * { pointer-events: visiblePainted !important; }');
  document.adoptedStyleSheets = [...document.adoptedStyleSheets, found];
  const at = { x: scrollX, y: scrollY };
  const low = new Set<string>();
  const modals = [...document.querySelectorAll('dialog:modal')];
  const root: Element = modals[modals.length - 1] ?? document.body;
  for (const text of root.querySelectorAll('svg text, svg tspan')) {
    if (![...text.childNodes].some((node) => node.nodeType === Node.TEXT_NODE && node.nodeValue!.trim()) || !text.checkVisibility({ checkOpacity: true })) continue;
    let box = text.getBoundingClientRect();
    if (box.width < 1) continue;
    if (box.top < 0 || box.bottom > innerHeight || box.left < 0 || box.right > innerWidth) {
      text.scrollIntoView({ block: 'center', inline: 'center', behavior: 'instant' });
      box = text.getBoundingClientRect();
    }
    const own = paint(text);
    if (!own) continue;
    const under = document.elementsFromPoint(box.left + box.width / 2, box.top + box.height / 2).filter((element) => !element.matches('text, tspan'));
    let ground: readonly number[] = getComputedStyle(document.documentElement).colorScheme === 'dark' ? [0, 0, 0] : [255, 255, 255];
    for (const element of under.reverse()) {
      const its = paint(element);
      if (its) ground = over(its, ground);
    }
    const [one, other] = [light(over(own, ground)), light(ground)];
    const ratio = (Math.max(one, other) + 0.05) / (Math.min(one, other) + 0.05);
    const style = getComputedStyle(text);
    const size = parseFloat(style.fontSize) * Math.abs((text as SVGGraphicsElement).getScreenCTM()?.a || 1);
    const asked = size >= 24 || (size >= 18.66 && Number(style.fontWeight) >= 700) ? 3 : 4.5;
    if (ratio < asked - 0.05) low.add(`${ratio.toFixed(2)} of ${asked}: ${style.fill} over ${ground.map(Math.round).join(' ')}, ${size.toFixed(1)}px “${text.textContent!.trim().slice(0, 40)}”`);
  }
  document.adoptedStyleSheets = document.adoptedStyleSheets.filter((sheet) => sheet !== found);
  scrollTo(at.x, at.y);
  return [...low];
}

/** The contrast of the text in the page's figures, as it stands. */
export const figureContrast = (page: Page): Promise<string[]> => page.evaluate(readFigureContrast);

/** axe's rules the suite's own scan leaves out: those off by default, of which some are for a person to judge. */
const extraRules = ['label-content-name-mismatch', 'p-as-heading', 'table-fake-caption', 'td-has-header', 'focus-order-semantics', 'css-orientation-lock', 'hidden-content', 'identical-links-same-purpose'];

/** axe with the dark appearance, and the rules off by default and what it could not decide, in the appearance as it stands. */
export async function axeMore(page: Page, tags: string[]): Promise<Finding[]> {
  const found: Finding[] = [];
  const add = (check: string, results: { id: string; impact?: string | null; nodes: { target: unknown[]; failureSummary?: string; any: { message: string }[] }[] }[]) => {
    for (const result of results) {
      for (const node of result.nodes) {
        const why = (node.any[0]?.message ?? node.failureSummary ?? '').replace(/\s+/g, ' ').slice(0, 160);
        found.push({ check: `${check}: ${result.id}${result.impact ? ` (${result.impact})` : ''}`, inFrame: node.target.length > 1, what: `${node.target.join(' >>> ')} ${why}` });
      }
    }
  };
  const light = await new AxeBuilder({ page }).withTags(tags).analyze();
  add('axe, undecided', light.incomplete);
  add('axe, a rule off by default', (await new AxeBuilder({ page }).withRules(extraRules).analyze()).violations);
  const figures = async (check: string) => (await figureContrast(page)).forEach((what) => found.push({ check, inFrame: false, what }));
  await figures('a figure’s text: low contrast');
  const dark = await inTheDark(page, async () => {
    const results = await new AxeBuilder({ page }).withTags(tags).analyze();
    add('axe, dark', results.violations);
    add('axe, dark, undecided', results.incomplete);
    await figures('a figure’s text: low contrast, dark');
  });
  if (!dark) found.push({ check: 'axe, dark: the page stays light', inFrame: false, what: '' });
  return found;
}

/** The controls of the page, or of the dialog over it, that Tab should reach: those drawn and offered, a radio group once. */
function tabbable(): { count: number; unreached: string[] } {
  const modals = [...document.querySelectorAll('dialog:modal')];
  const root: Element | Document = modals[modals.length - 1] ?? document;
  const stops = new Set((window as unknown as { frusWalk?: { stops: Element[] } }).frusWalk?.stops ?? []);
  const groups = new Map<string, HTMLInputElement[]>();
  const all = [...root.querySelectorAll<HTMLElement>('a[href], button, input, select, textarea, summary, iframe, [tabindex], [contenteditable="true"]')].filter((element) => {
    if (element.tabIndex < 0 || element.matches(':disabled') || element.closest('[inert]')) return false;
    if (!element.checkVisibility({ checkVisibilityCSS: true })) return false;
    if (element instanceof HTMLInputElement && element.type === 'radio') {
      groups.set(element.name, [...(groups.get(element.name) ?? []), element]);
      return false;
    }
    return !(element instanceof HTMLInputElement && element.type === 'hidden');
  });
  const unreached: HTMLElement[] = all.filter((element) => !stops.has(element));
  for (const radios of groups.values()) if (!radios.some((radio) => stops.has(radio))) unreached.push(radios[0]!);
  return {
    count: all.length + groups.size,
    unreached: unreached.map((element) => `${element.tagName.toLowerCase()}.${element.className} “${(element.getAttribute('aria-label') ?? element.textContent ?? '').replace(/\s+/g, ' ').trim().slice(0, 60)}”`),
  };
}

let walks = 0;
/** The pages and dialogs met before, which are not walked at 320 pixels again, nor read again as a screen reader is given them. */
const met = new Set<string>();

/**
 * The keyboard's walk by Tab, or `back` by Shift+Tab, from where it stands, or from the page's first stop, until it comes
 * round to a stop it has met, or `limit` presses, which is a finding of its own: each stop, and what Tab should have reached
 * and did not. A frame's own stops count to `inside` of them, after which the walk leaves the frame by script, since a long
 * document holds hundreds of links.
 */
export async function walk(page: Page, { fromTop = true, back = false, limit = 900, inside = 25 } = {}): Promise<{ stops: FocusStop[]; findings: Finding[] }> {
  walks += 1;
  const stops: FocusStop[] = [];
  const findings: Finding[] = [];
  if (fromTop) {
    await comeRound(page);
    await page.evaluate(() => {
      const first = document.querySelector<HTMLElement>('.skip-link') ?? document.querySelector<HTMLElement>('a[href], button');
      window.scrollTo(0, 0);
      first?.focus();
    });
    // Back from the first is the window's own in Firefox, so the walk begins at the last.
    if (inFirefox && back) {
      await page.evaluate(() => {
        const all = [...document.querySelectorAll<HTMLElement>('a[href], button, input, select, textarea, summary, iframe, [tabindex="0"]')];
        all.findLast((element) => element.tabIndex >= 0 && !element.matches(':disabled') && !element.closest('[inert]') && element.checkVisibility())?.focus();
      });
    }
  }
  const note = (stop: FocusStop) => {
    stops.push(stop);
    for (const problem of stop.problems) findings.push({ check: `keyboard: ${problem.replace(/covered by .*/, 'covered')}`, inFrame: stop.inFrame, what: `${stop.what} ${problem}` });
  };
  let inFrames = 0;
  let nowhere = 0;
  let round = false;
  for (let press = 0; press <= limit; press += 1) {
    if (press > 0 || !fromTop) await page.keyboard.press(back ? 'Shift+Tab' : 'Tab');
    const stop = await focusStop(page, walks);
    if (!stop) {
      // Past the last stop the browser's own controls would have the focus; three presses in a row are nowhere at all.
      nowhere += 1;
      round = nowhere > 2;
      if (round) break;
      continue;
    }
    nowhere = 0;
    // A date's field is a stop for each of its parts, the browser's own.
    if (stop.seen === 1 && /^input:(date|time|month)/.test(stop.what)) continue;
    round = stop.seen > 0;
    if (round) break;
    note(stop);
    inFrames = stop.inFrame ? inFrames + 1 : 0;
    if (inFrames >= inside) {
      inFrames = 0;
      // On to what follows the frame in the app, or stands before it.
      await page.evaluate((step) => {
        const frame = document.activeElement;
        const all = [...document.querySelectorAll<HTMLElement>('a[href], button, input, select, textarea, summary, iframe, [tabindex="0"]')].filter(
          (element) => element.tabIndex >= 0 && !element.matches(':disabled') && !element.closest('[inert]') && element.checkVisibility(),
        );
        const next = all[all.findIndex((element) => element === frame) + step] ?? all.at(step > 0 ? 0 : -1);
        next?.focus();
      }, back ? -1 : 1);
      const next = await focusStop(page, walks);
      round = !next || next.seen > 0;
      if (!next || round) break;
      note(next);
    }
  }
  // A walk that ended at its limit has not been round, so what it did not meet may come later.
  if (!round) findings.push({ check: `keyboard: not round in ${limit} presses`, inFrame: false, what: `the last at ${stops.at(-1)?.what ?? 'nothing'}` });
  const { unreached } = round ? await page.evaluate(tabbable) : { unreached: [] };
  for (const what of unreached) findings.push({ check: 'keyboard: never reached by Tab', inFrame: false, what });
  return { stops, findings };
}

/** The names that two controls of the page share, each with what tells them apart: an address, a description, a row. */
export async function sharedNames(page: Page): Promise<Finding[]> {
  const shared = await page.evaluate(() => {
    const modals = [...document.querySelectorAll('dialog:modal')];
    const root: Element | Document = modals[modals.length - 1] ?? document;
    const said = (element: Element) => {
      const ids = element.getAttribute('aria-labelledby');
      if (ids) return ids.split(/\s+/).map((id) => document.getElementById(id)?.textContent ?? '').join(' ');
      const label = element.getAttribute('aria-label');
      if (label) return label;
      const copy = element.cloneNode(true) as Element;
      for (const hidden of copy.querySelectorAll('[aria-hidden="true"]')) hidden.remove();
      return copy.textContent ?? '';
    };
    const byName = new Map<string, Element[]>();
    for (const element of root.querySelectorAll('button, a[href], [role="button"]')) {
      if (!element.checkVisibility() || element.closest('[inert]')) continue;
      const name = `${element.matches('a') ? 'link' : 'button'} “${said(element).replace(/\s+/g, ' ').trim()}”`;
      byName.set(name, [...(byName.get(name) ?? []), element]);
    }
    const out: string[] = [];
    for (const [name, elements] of byName) {
      if (elements.length < 2) continue;
      if (elements.every((element) => element.matches('a') && element.getAttribute('href') === elements[0]!.getAttribute('href'))) continue;
      const apart = elements.map((element) => {
        const described = (element.getAttribute('aria-describedby') ?? '').split(/\s+/).map((id) => document.getElementById(id)?.textContent ?? '').join(' ').trim();
        const row = element.closest('li, tr, [role="listitem"], [role="group"][aria-label], section[aria-labelledby], section[aria-label]');
        return described ? `described “${described.slice(0, 40)}”` : row ? `in ${row.tagName.toLowerCase()} “${(row.getAttribute('aria-label') ?? row.textContent ?? '').replace(/\s+/g, ' ').trim().slice(0, 40)}”` : 'nothing';
      });
      out.push(`${name} × ${elements.length}: ${[...new Set(apart)].slice(0, 4).join(' | ')}`);
    }
    return out;
  });
  return shared.map((what) => ({ check: 'names: shared', inFrame: false, what }));
}

/** Where the page stands: its address, its title and heading, and the dialog or the menu open over it. */
export async function standing(page: Page): Promise<{ address: string; title: string; heading: string; over: string }> {
  const at = await page.evaluate(() => {
    const name = (element: Element | null | undefined) => {
      const ids = element?.getAttribute('aria-labelledby');
      return (ids ? ids.split(/\s+/).map((id) => document.getElementById(id)?.textContent ?? '').join(' ') : (element?.getAttribute('aria-label') ?? '')).replace(/\s+/g, ' ').trim();
    };
    const modals = [...document.querySelectorAll('dialog[open]')];
    const menu = document.querySelector('[role="menu"]');
    const rail = document.querySelector('aside.rail');
    const over = [
      ...(rail ? [`rail ${name(rail)}`] : []),
      ...modals.map((modal) => `${modal.getAttribute('role') ?? 'dialog'} ${name(modal)}`),
      ...(menu ? [`menu ${name(menu)}`] : []),
    ];
    return { title: document.title, heading: document.querySelector('main h1')?.textContent ?? '', over: over.join(', ') };
  });
  const url = new URL(page.url());
  return { address: `${url.pathname}${url.search}`, ...at };
}

/**
 * The tests whose readings the file held, whole, when this worker first asked: an earlier run's, such as the suite's at the
 * root. One that failed stopped before its later stops, so it is read again.
 */
let readBefore: Set<string> | undefined;
const nameOf = (spec: string, title: string) => `${spec} › ${title}`;
function read(file: string, spec: string, title: string): boolean {
  readBefore ??= new Set(
    (existsSync(file) ? readFileSync(file, 'utf8').split('\n') : [])
      .filter((line) => line.startsWith('{'))
      .map((line) => JSON.parse(line) as { spec: string; test: string; status?: string })
      .filter((line) => line.status === 'passed' || line.status === 'skipped')
      .map((line) => nameOf(line.spec, line.test)),
  );
  return readBefore.has(nameOf(spec, title));
}

/**
 * The controls whose given name leaves out the words they show first, by which a reader who speaks to the page would name
 * them (WCAG 2.5.3): a button's or a link's own, and a field's label. A mark alone, as an arrow, is no word.
 */
export async function labelInName(page: Page): Promise<Finding[]> {
  const left = await page.evaluate(() => {
    const words = (text: string) => ` ${text.normalize('NFKC').toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim()} `;
    const texts = (element: Element): string[] => {
      const found: string[] = [];
      const walker = document.createTreeWalker(element, NodeFilter.SHOW_TEXT);
      while (walker.nextNode()) {
        const around = walker.currentNode.parentElement!;
        if (around.closest('[aria-hidden="true"], .visually-hidden') || !around.checkVisibility()) continue;
        if (words(walker.currentNode.textContent ?? '').trim()) found.push(walker.currentNode.textContent!.replace(/\s+/g, ' ').trim());
      }
      return found;
    };
    const given = (element: Element) =>
      element.getAttribute('aria-labelledby')?.split(/\s+/).map((id) => document.getElementById(id)?.textContent ?? '').join(' ') ?? element.getAttribute('aria-label');
    const out: string[] = [];
    for (const element of document.querySelectorAll('a[href], button, summary, input, select, textarea, [role="button"], [role="link"], [role="menuitem"], [role="tab"]')) {
      if (!element.checkVisibility()) continue;
      const name = given(element);
      if (name === null) continue;
      const shown = element.matches('input, select, textarea')
        ? [...((element as HTMLInputElement).labels ?? [])].flatMap((label) => (label.contains(element) && element.matches('select') ? texts(label).filter((text) => ![...element.querySelectorAll('option')].some((option) => option.text.trim() === text)) : texts(label)))
        : texts(element);
      const first = shown[0];
      if (first !== undefined && !words(name).includes(words(first))) out.push(`${element.tagName.toLowerCase()} shows “${first.slice(0, 60)}” and is named “${name.replace(/\s+/g, ' ').trim().slice(0, 80)}”`);
    }
    return [...new Set(out)];
  });
  return left.map((what) => ({ check: 'names: not the words shown', inFrame: false, what }));
}

/**
 * The links given as the current page that lead to another one, as the router gives every link to a path above the page's
 * own. A list of the app's or a screen's sections marks the section the page is in, and is left to; a way back is not.
 */
export async function currentElsewhere(page: Page): Promise<Finding[]> {
  const given = await page.evaluate(() =>
    [...document.querySelectorAll<HTMLAnchorElement>('a[aria-current="page"]')]
      .filter((link) => link.checkVisibility() && !link.closest('nav:not(.breadcrumb)') && link.pathname !== location.pathname)
      .map((link) => `“${(link.textContent ?? '').replace(/\s+/g, ' ').trim().slice(0, 60)}” leads to ${link.pathname}`),
  );
  return given.map((what) => ({ check: 'names: the current page, and another', inFrame: false, what }));
}

/**
 * Every check at the page as it stands, with its readings added to the file FRUS_E2E_AUDIT names, and the page put back:
 * its size, its appearance and the keyboard's place. The walk is left out while a menu is open, which Tab closes. A test
 * the file holds already, from the suite's run at the root, is not read again.
 */
export async function auditStop(page: Page, tags: string[]): Promise<void> {
  const file = process.env.FRUS_E2E_AUDIT;
  if (!file) return;
  const info = test.info();
  if (read(file, info.file.split('/').pop()!, info.title)) return;
  info.setTimeout(info.timeout + 45_000);
  const at = await standing(page);
  const started = Date.now();
  const problems: string[] = [];
  const findings: Finding[] = [];
  const attempt = async (what: string, work: () => Promise<Finding[]>) => {
    try {
      findings.push(...(await work()));
    } catch (error) {
      problems.push(`${what}: ${error instanceof Error ? error.message.split('\n')[0] : String(error)}`);
    }
  };
  const focused = await page.evaluateHandle(() => document.activeElement);
  const state = `${new URL(page.url()).pathname.replace(/[0-9a-f-]{36}/gi, '…')} ${at.over}`;
  const fresh = !met.has(state);
  met.add(state);
  // What a screen reader is given: every name, role and state, of the dialog where one is open.
  const open = page.locator('dialog[open]').last();
  const given = fresh ? await ((await open.count()) > 0 ? open : page.locator('body')).ariaSnapshot().catch(() => undefined) : undefined;
  const selecting = (await page.locator('.selection-bar').count()) > 0;
  let stops: string[] = [];
  await attempt('as it stands', () => asItStands(page));
  await attempt('names', async () => [...(await sharedNames(page)), ...(await labelInName(page)), ...(await currentElsewhere(page))]);
  await attempt('reflow', () => reflow(page));
  await attempt('twice the size', () => twiceTheSize(page));
  await attempt('spacing', () => spaced(page));
  await attempt('motion', () => stillMoving(page));
  await attempt('chosen', () => chosen(page));
  await attempt('forced colours', () => forcedColours(page));
  // Another appearance gives the reader's frame another page, which would take a selection with it.
  if (!selecting) await attempt('axe', () => axeMore(page, tags));
  if (!at.over.includes('menu ') && !selecting) {
    await attempt('walk', async () => {
      const walked = await walk(page, { fromTop: !/dialog/.test(at.over) });
      stops = walked.stops.map((stop) => `${stop.inFrame ? 'frame: ' : ''}${stop.what}`);
      return walked.findings;
    });
    // At 320 pixels a bar that stays in place may wrap and cover what it did not, and more so on the way back up, where a
    // page scrolls no further than brings its next control under the bar (WCAG 2.4.11): once for each page and dialog.
    if (fresh) {
      await attempt('walk at 320 pixels', () =>
        atSize(page, { width: 320, height: 640 }, async () => {
          const found: Finding[] = [];
          for (const back of [false, true]) {
            const walked = await walk(page, { fromTop: !/dialog/.test(at.over), back, limit: 250 });
            for (const { check, inFrame, what } of walked.findings) found.push({ check: `320 pixels${back ? ', going back' : ''}: ${check}`, inFrame, what });
          }
          return found;
        }),
      );
    }
  }
  // The keyboard back where the test left it, unless what had it has gone.
  await page.evaluate((element) => element instanceof HTMLElement && element.isConnected && element !== document.body && element.focus({ preventScroll: true }), focused).catch(() => {});
  await focused.dispose();
  mkdirSync(dirname(file), { recursive: true });
  appendFileSync(
    file,
    `${JSON.stringify({ spec: info.file.split('/').pop(), test: info.title, ...at, milliseconds: Date.now() - started, findings, stops, problems, given })}\n`,
  );
}

/**
 * What the page's own script notes for the audit, as messages of the console's that begin `frus-audit`: each time the
 * keyboard's focus falls to the page as what had it goes away, removed, hidden, disabled or made inert, and nothing takes
 * it within an eighth of a second; and what each live region says, and whether it came into the page with its words, which
 * a screen reader may not read.
 */
function noteFocusAndSaid(): void {
  if (window.top !== window) return;
  const say = (kind: string, what: object) => console.debug('frus-audit', kind, JSON.stringify(what));
  const named = (element: Element) => {
    const classes = typeof element.className === 'string' && element.className ? `.${element.className.trim().split(/\s+/).join('.')}` : '';
    const label = element.getAttribute('aria-label') ?? (element.textContent ?? '').replace(/\s+/g, ' ').trim().slice(0, 60);
    return `${element.tagName.toLowerCase()}${classes} “${label}”`;
  };
  // ─── Focus that falls to the page ───────────────────────────────────────────
  let held: { element: Element; what: string; path: string } | null = null;
  let lostAt = 0;
  let told = false;
  const look = () => {
    const active = document.activeElement;
    if (active && active !== document.body) {
      held = { element: active, what: named(active), path: location.pathname };
      lostAt = 0;
      told = false;
      return;
    }
    if (!held || told) return;
    const { element } = held;
    const why = !element.isConnected ? 'removed' : element.matches(':disabled') ? 'disabled' : element.closest('[inert]') ? 'inert' : !element.checkVisibility() ? 'hidden' : '';
    if (!why) {
      // A press on the page itself, or a script's blur.
      held = null;
      return;
    }
    lostAt ||= performance.now();
    if (performance.now() - lostAt < 125) return;
    told = true;
    say('lost', { from: held.what, why, path: held.path, now: location.pathname, heading: document.querySelector('main h1')?.textContent ?? '' });
  };
  setInterval(look, 25);
  // ─── What is said ───────────────────────────────────────────────────────────
  const live = '[role="status"], [role="alert"], [role="log"], [aria-live="polite"], [aria-live="assertive"], output';
  const words = new WeakMap<Element, string>();
  const read = (region: Element, came: boolean) => {
    const text = (region.textContent ?? '').replace(/\s+/g, ' ').trim();
    if (words.get(region) === text) return;
    const first = !words.has(region);
    words.set(region, text);
    if (text) say('said', { text: text.slice(0, 200), role: region.getAttribute('role') ?? region.getAttribute('aria-live'), came: came && first });
  };
  const start = () => {
    for (const region of document.querySelectorAll(live)) read(region, false);
    new MutationObserver((changes) => {
      const regions = new Map<Element, boolean>();
      for (const change of changes) {
        const around = (change.target instanceof Element ? change.target : change.target.parentElement)?.closest(live);
        if (around) regions.set(around, regions.get(around) ?? false);
        for (const node of change.addedNodes) {
          if (!(node instanceof Element)) continue;
          if (node.matches(live)) regions.set(node, true);
          for (const inner of node.querySelectorAll(live)) regions.set(inner, true);
        }
      }
      for (const [region, came] of regions) if (region.isConnected) read(region, came);
    }).observe(document.documentElement, { subtree: true, childList: true, characterData: true });
  };
  if (document.documentElement) start();
  else addEventListener('DOMContentLoaded', start);
}

/** For the suite's fixture: the notes of a test's page, added to the audit's file as the test ends; nothing without FRUS_E2E_AUDIT. */
export async function auditWatch(page: Page): Promise<() => void> {
  const file = process.env.FRUS_E2E_AUDIT;
  if (!file || read(file, test.info().file.split('/').pop()!, test.info().title)) return () => {};
  const lost: unknown[] = [];
  const said: unknown[] = [];
  page.on('console', (message) => {
    const [, kind, what] = /^frus-audit (\w+) (.*)$/s.exec(message.text()) ?? [];
    if (kind) (kind === 'lost' ? lost : said).push(JSON.parse(what!));
  });
  await page.addInitScript(noteFocusAndSaid);
  return () => {
    const info = test.info();
    mkdirSync(dirname(file), { recursive: true });
    appendFileSync(file, `${JSON.stringify({ spec: info.file.split('/').pop(), test: info.title, status: info.status, lost, said })}\n`);
  };
}
