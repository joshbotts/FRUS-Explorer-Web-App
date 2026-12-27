// Everything on a page that can be pressed, pressed (PLAN's S39c), as a reader might who tries each thing they are offered: its
// fields, buttons and menus, what each opens, with all that holds, and the links that show the page itself another way. What the
// server refuses of it is told, with what was pressed last; and so is what was seen and never pressed, and what was only ever
// shown held off, as a button is until there is something for it to do. A press that leads to another page ends there, for each
// has a walk of its own, and this one is opened again for the rest. Of what is alike, as a list's rows and a menu's choices are,
// the first few are pressed, and the rest told. Left alone are the links to other pages, but for a file's, which is asked for; the
// frames of a document's text and of a collection's preview; the ways out of the walk, Sign Out, the space switcher and leaving the
// team; and what asks for a file from the reader's disk, or for a password.
import type { Page, Request, Response } from '@playwright/test';
import { expect } from './fixtures';
import { settled } from './routes';

/** The kinds of control pressed so far, which a walk of many pages keeps from one to the next, so that the header's are pressed once. */
export type Done = Set<string>;

/** What the server refused, for whatever reason, and what was pressed before it. */
export interface Refusal {
  request: string;
  status: number;
  code: string;
  after: string;
}

/** What came of pressing everything on a page. */
export interface Walked {
  refusals: Refusal[];
  /** What was pressed, in order. */
  pressed: string[];
  /** What was seen and never pressed, since it went before its turn and didn't come back or no press of it did anything, each with what was pressed before it was seen. */
  missed: string[];
  /** What was held off whenever it was seen. */
  held: string[];
  /** What was passed over, since enough like it were pressed. */
  alike: string[];
}

interface Control {
  /** What it is, where it stands and what it says, as far as those tell it from its like. */
  kind: string;
  /** The same but for what it says, and how many like it are pressed at most. */
  alike: string;
  most: number;
  says: string;
  /** It shows something else in place of what is there, as one way to read a list does another's. */
  alternates: boolean;
  does: 'write' | 'press' | 'press twice' | 'choose' | 'slide' | 'keys' | 'fetch';
  /** A file's address. */
  href: string;
}

interface Found {
  /** The page is another: what was pressed last led there. */
  elsewhere: boolean;
  /** It says that something on it is still being read or counted. */
  busy: boolean;
  /** The next to press; none where each kind has been. */
  next?: Control;
  /** Each not pressed yet, that one among them, where it stands: in the menu or the dialog open last, or on the page. */
  left: Control[];
  within?: string;
  /** The dialogs and the menus open, the last of each over the others. */
  over: string[];
  /** The kinds held off, and those that enough alike have been pressed of. */
  held: string[];
  enough: string[];
}

/**
 * In the page at `path`, called `name`, once it has drawn what it has: what there is to press, but for the kinds `done`, the
 * next of it marked. `shownAt` has the turn each kind was first seen at.
 */
async function find({ name, path, done, shownAt }: { name: string; path: string; done: string[]; shownAt: Record<string, number> }): Promise<Found> {
  for (let frames = 0; frames < 2; frames++) await new Promise(requestAnimationFrame);
  for (const marked of document.querySelectorAll('[data-next]')) marked.removeAttribute('data-next');
  if (location.pathname !== path) return { elsewhere: true, busy: false, left: [], over: [], held: [], enough: [] };
  const pressed = new Set(done);
  const shown = (element: Element) =>
    element.checkVisibility({ visibilityProperty: true }) && element.getClientRects().length > 0 && element.closest('[inert]') === null;
  const plain = (text: string | null | undefined) => (text ?? '').replace(/\s+/g, ' ').trim();
  const shape = (element: Element | null | undefined) => (element ? `${element.tagName.toLowerCase()}.${[...element.classList].join('.')}` : '');
  const busy = [...document.querySelectorAll('[aria-busy="true"], progress, h1[data-loading="true"]')].some(shown);
  const dialogs = [...document.querySelectorAll('dialog[open]')];
  const dialog = dialogs.at(-1);
  // A scope's picker is a menu of its own kind.
  const picker = '.scope-picker-panel';
  const menu = `[role="menu"], [role="listbox"], ${picker}`;
  const menus = [...(dialog ?? document).querySelectorAll(menu)].filter(shown);
  const nameOf = (over: Element) => {
    if (over.tagName === 'DIALOG') return `the dialog ${plain(over.querySelector('h1, h2')?.textContent) || shape(over)}`;
    // A row's menu goes without the row it is of, since the others' are like it, and so does a figure's list without what it is of.
    if (over.closest('main li, main tr, dialog li, dialog tr')) return 'the menu of a row';
    return `the menu ${(over.matches('[role="menu"]') && plain(over.getAttribute('aria-label'))) || shape(over)}`;
  };
  const over = [...dialogs, ...menus].map(nameOf);

  const pressable = 'button, summary, a[href], [role="button"], [role="switch"], [role="tab"], [role^="menuitem"], [role="option"], input:is([type="checkbox"], [type="radio"], [type="button"], [type="submit"])';
  const written = 'textarea, [contenteditable="true"], input:not([type="range"])';
  const controls = `${pressable}, ${written}, select, input[type="range"], [role="slider"], [tabindex="0"]:not([role="region"])`;
  const never = '.sign-out, .space-switcher *, [readonly], input:is([type="file"], [type="password"], [type="hidden"])';

  const [held, enough]: string[][] = [[], []];
  for (const within of [menus.at(-1), dialog ?? document.body]) {
    if (!within) continue;
    const found: { element: HTMLElement; control: Control; rank: number }[] = [];
    for (const element of within.querySelectorAll<HTMLElement>(controls)) {
      if (element.matches(never) || !shown(element)) continue;
      const inHeader = element.closest('header.app-header') !== null;
      const href = element.getAttribute('href');
      const to = href === null ? null : new URL(href, document.baseURI);
      const isFile = to !== null && (element.hasAttribute('download') || to.pathname.includes('/api/v1/'));
      // The page itself, as another query has it.
      const isView = to !== null && !isFile && !inHeader && to.origin === location.origin && to.pathname === path && to.search !== location.search;
      if (to !== null && !isFile && !isView) continue;
      const labels = (element as HTMLInputElement).labels;
      // A menu's label holds its choices too, where it stands around the menu.
      const label = labels?.length ? labels[0]!.textContent.replace(element.matches('select') ? element.textContent : '', '') : element.textContent;
      const says = plain(element.getAttribute('aria-label') ?? label) || element.title || element.id;
      // Which the server lets every member do, and which would end the walk.
      if (says === 'Leave' && dialog) continue;
      // One that is on is pressed twice, so that what it shows is there for what comes after it.
      const on = element.matches('[aria-expanded="true"]:not([aria-haspopup]), [aria-pressed="true"], [role="switch"][aria-checked="true"], [type="checkbox"]:checked, details[open] > summary');
      const does = isFile
        ? 'fetch'
        : element.matches('select')
          ? 'choose'
          : element.matches('input[type="range"], [role="slider"]')
            ? 'slide'
            : element.matches(pressable)
              ? on
                ? 'press twice'
                : 'press'
              : element.matches(written)
                ? 'write'
                : 'keys';
      const inMenu = element.closest(menu);
      // A menu of more than twenty is a choice of one of them, as of an administration, and no list of things to do.
      const isChoice = element.matches('[role="option"], .scope-picker-choice') || (inMenu?.querySelectorAll('[role^="menuitem"]').length ?? 0) > 20;
      // The header and what a scope's picker folds are the same on every page.
      const where = [inHeader ? 'the header' : inMenu?.matches(picker) && !isChoice ? 'any page' : dialog ? `${name}, ${nameOf(dialog)}` : name, ...(inMenu ? [nameOf(inMenu)] : [])].join(', ');
      const alike = [where, shape(element), element.getAttribute('type') ?? element.getAttribute('role') ?? '', shape(element.parentElement), shape(element.parentElement?.parentElement)].join('|');
      // A map or a graph goes without what it is of.
      const words = does === 'keys' ? '' : says.replace(/[\d“”"✓▸▾]+/g, '').split(' ').slice(0, 8).join(' ').slice(0, 80);
      const kind = `${alike}|${words}${on ? '|on' : ''}`;
      if (element.matches(':disabled, [aria-disabled="true"]')) {
        held.push(kind);
        continue;
      }
      if (pressed.has(kind)) continue;
      const most = isChoice ? 4 : element.closest('li, tr') && !inMenu ? 12 : 20;
      if (done.filter((each) => each.startsWith(`${alike}|`)).length >= most) {
        enough.push(kind);
        continue;
      }
      const alternates = isChoice || element.matches('select, [role="tab"], [type="radio"], [type="checkbox"], [aria-pressed], [aria-expanded]:not([aria-haspopup]), summary');
      const control: Control = { kind, alike, most, says, alternates, does, href: to?.href ?? '' };
      // The fields first, for what sends them; then what shows something else in place of what is there, or beside it; then what
      // closes, as a dialog's Done, or that of a list whose rows are being chosen; and last what shows the whole page another way.
      // But a question's Cancel goes before its answer, which may leave nothing to ask about again.
      const closes = /^(Cancel|Close|Done|Discard|Keep|Not Now)\b/.test(says);
      const rank = does === 'write' ? 0 : isView ? 5 : closes ? (dialog?.matches('.confirm') ? 1 : 4) : alternates ? 3 : 2;
      found.push({ element, control, rank });
    }
    // What was shown last goes first, for what is pressed after may take it away again, as one way to read a list does another's.
    const at = ({ control }: (typeof found)[number]) => shownAt[control.kind] ?? Number.MAX_SAFE_INTEGER;
    const first = found.sort((one, other) => at(other) - at(one) || one.rank - other.rank)[0];
    if (!first) continue;
    first.element.setAttribute('data-next', '');
    return { elsewhere: false, busy, next: first.control, left: found.map(({ control }) => control), within: within === document.body ? undefined : nameOf(within), over, held, enough };
  }
  return { elsewhere: false, busy, left: [], over, held, enough };
}

/** Presses `control`, writes in it, or asks for its file; it fails where none of that could be done. */
async function press(page: Page, control: Control): Promise<void> {
  const it = page.locator('[data-next]').first();
  const soon = { timeout: 1_000 };
  // The first of several is what counts: the control may go with it, as a field does that it sends.
  const ifThere = (more: Promise<unknown>) => more.catch(() => {});
  switch (control.does) {
    case 'fetch':
      // As the browser does for the link, but for its keeping the file.
      await page.evaluate((href) => fetch(href).then((answer) => answer.arrayBuffer()).then(() => undefined), control.href);
      return;
    case 'write': {
      const type = await it.getAttribute('type', soon);
      // Words that find something in the volume the tests read, and a day of its.
      await it.fill(type === 'date' ? '1960-11-08' : type === 'number' ? '3' : type === 'color' ? '#336699' : 'treaties', soon);
      if (await it.evaluate((field) => field.tagName === 'INPUT', undefined, soon).catch(() => false)) await ifThere(it.press('Enter', soon));
      return;
    }
    case 'choose': {
      const values = await it.evaluate((select: HTMLSelectElement) => [...select.options].filter((option) => !option.disabled).map((option) => option.value), undefined, soon);
      const [first, ...others] = values.length > 4 ? [...values.slice(0, 3), values.at(-1)!] : values;
      if (first === undefined) return;
      await it.selectOption(first, soon);
      for (const value of others) await ifThere(it.selectOption(value, soon));
      return;
    }
    case 'slide':
      await it.press('ArrowRight', soon);
      return;
    case 'keys':
      // A map's or a graph's: the next thing it shows, chosen.
      await it.press('ArrowRight', soon);
      await ifThere(it.press('Enter', soon));
      return;
    default: {
      // By the page's own click where something is over it, as a line that comes up is for a while.
      const click = () => it.click(soon).catch(() => it.evaluate((element: HTMLElement) => element.click(), undefined, soon));
      await click();
      if (control.does === 'press twice') await ifThere(click());
    }
  }
}

/** How long a request is waited for, in milliseconds: the end of one isn't always told, as where another page takes its own's place. */
const patience = 3_000;

/** Follows what `page` asks of the server: whether anything is on its way, and what was refused. */
function follow(page: Page) {
  const underWay = new Map<Request, number>();
  const refusals: Refusal[] = [];
  let last = 'the page as it opens';
  const begun = (request: Request) => void (request.isNavigationRequest() || underWay.set(request, Date.now()));
  const ended = (request: Request) => void underWay.delete(request);
  const answered = (response: Response) => {
    if (response.status() < 400) return;
    const refusal = { request: `${response.request().method()} ${new URL(response.url()).pathname}`, status: response.status(), code: '', after: last };
    refusals.push(refusal);
    void response.json().then(
      (problem: { code?: string }) => (refusal.code = problem.code ?? ''),
      () => {},
    );
  };
  page.on('request', begun);
  page.on('requestfinished', ended);
  page.on('requestfailed', ended);
  page.on('response', answered);
  const busy = () => [...underWay.values()].some((begun) => Date.now() - begun < patience);
  return {
    refusals,
    pressing: (what: string) => (last = what),
    busy,
    /** Once nothing has been on its way for `moment`, or a job is followed for longer than a walk waits. */
    async quiet(moment: number) {
      const until = Date.now() + patience;
      for (let since = Date.now(); Date.now() - since < moment && Date.now() < until; ) {
        // By this process's own clock: a trace keeps the page as it stands at each step it takes of Playwright.
        await new Promise((done) => setTimeout(done, 10));
        if (busy()) since = Date.now();
      }
    },
    stop() {
      page.off('request', begun);
      page.off('requestfinished', ended);
      page.off('requestfailed', ended);
      page.off('response', answered);
    },
  };
}

/** Presses everything at `address`, a page of a team's, but for the kinds `done` holds, which it adds to, and gives what came of it. */
export async function pressEverything(page: Page, address: string, done: Done): Promise<Walked> {
  const following = follow(page);
  const pressed: string[] = [];
  /** Every kind pressed yet; `done` has those to pass over now, some of which are pressed again for what they show. */
  const ever = new Set(done);
  /** What opened each dialog and menu, and which it stood in. */
  const openers = new Map<string, { kind: string; within?: string }>();
  /** Every control seen, by its kind, with the kind whose press showed it, or nothing for one there as the page opens, and the turn it was seen at. */
  const seen = new Map<string, Control & { by?: string; at: number }>();
  const held = new Set<string>();
  const alike = new Set<string>();
  const failures = new Map<string, string[]>();
  const gaveUp = (kind: string) => (failures.get(kind)?.length ?? 0) >= 3;
  let last: Found | undefined;
  /** What was pressed last, and how many have been, since the page was opened. */
  let pressedLast: string | undefined;
  let since = 0;
  let missedBefore = Infinity;
  let widened = false;
  let patient = true;
  let [path, name] = ['', ''];
  /** What the browser kept as the page first opened, such as how its reader likes a figure drawn. */
  let kept: Record<string, string>[] | undefined;
  /** Opens the page, `asFirst` as it was then, but for what the server keeps of the reader's choices. */
  const open = async (asFirst = false) => {
    if (asFirst && kept) {
      await page.evaluate((stores) => {
        for (const [index, storage] of [localStorage, sessionStorage].entries()) {
          storage.clear();
          for (const [key, value] of Object.entries(stores[index]!)) storage.setItem(key, value);
        }
      }, kept);
    }
    await page.goto(address);
    await settled(page);
    kept ??= await page.evaluate(() => [{ ...localStorage }, { ...sessionStorage }]);
    // The page itself, and not the one that says the reader is in no such team.
    await expect(page.locator('header.app-header.in-team')).toBeVisible();
    path = new URL(page.url()).pathname;
    name = path.replace(/^.*\/teams\/[^/]+/, '');
    last = pressedLast = undefined;
    since = 0;
    patient = true;
  };
  /** What the page shows once nothing is on its way, and it says it is busy with nothing; or as it is in five seconds, and from then on, if it is busy that long. */
  const look = async () => {
    for (const until = Date.now() + 5_000; ; ) {
      await following.quiet(40);
      const found = await page.evaluate(find, { name, path, done: [...done], shownAt: Object.fromEntries([...seen].map(([kind, { at }]) => [kind, at])) });
      if (!patient || !(found.busy || following.busy())) return found;
      patient = Date.now() < until;
    }
  };
  /** `kind`, and what was pressed to show it, back to something there as the page opens. */
  const way = (kind: string): string[] => {
    const by = seen.get(kind)?.by;
    return by === undefined ? [kind] : [kind, ...way(by)];
  };
  /** What was seen and not pressed, but for what enough alike have been. */
  const unpressed = () => {
    const enough = ({ alike, most }: Control) => [...ever].filter((each) => each.startsWith(`${alike}|`)).length >= most;
    return [...seen.values()].filter((control) => !ever.has(control.kind) && !enough(control));
  };
  try {
    await open();
    // Many more than any page has, so that one that makes controls without end fails its test, and says so.
    for (let turns = 0; turns < 1_500; turns++) {
      const found = await look();
      for (const kind of found.held) held.add(kind);
      for (const kind of found.enough) alike.add(kind);
      for (const control of found.left) if (!seen.has(control.kind)) seen.set(control.kind, { ...control, at: turns, by: pressedLast });
      const by = last;
      if (by?.next) {
        for (const opened of found.over) if (!by.over.includes(opened)) openers.set(opened, { kind: by.next.kind, within: by.within });
        // A press that closes what it is in, before all there was pressed, has what opened that pressed again, for the rest.
        if (by.left.length > 1 && by.within !== undefined && !found.over.includes(by.within)) {
          for (let within: string | undefined = by.within; within !== undefined && !found.over.includes(within); within = openers.get(within)?.within) done.delete(openers.get(within)?.kind ?? '');
          last = undefined;
          if (!found.elsewhere) continue;
        }
      }
      if (found.elsewhere) {
        await open();
        continue;
      }
      last = found;
      if (found.next) {
        const { kind, says } = found.next;
        done.add(kind);
        pressedLast = kind;
        following.pressing(`${says}, at ${name}`);
        try {
          await press(page, found.next);
          pressed.push(says);
          ever.add(kind);
        } catch (error) {
          // It went as it was pressed, or the page was read again: it is tried twice more, and told as missed after that.
          failures.set(kind, [...(failures.get(kind) ?? []), String(error).split('\n', 1)[0]!]);
          if (!gaveUp(kind)) done.delete(kind);
        }
        since++;
        continue;
      }
      last = undefined;
      if (found.over.length > 0) {
        await page.keyboard.press('Escape');
        if ((await look()).over.length < found.over.length) continue;
      }
      // What was typed is sent once its writer pauses, and what is asked for late may show more to press.
      await following.quiet(since > 0 ? 900 : 100);
      if ((await look()).next) continue;
      // As it opens, for what a press took away before it was pressed, which goes first now, and before all else what showed it; or,
      // once that finds no more, with each of the page's alternatives pressed again, one of which the reader's own choice may have been.
      const missed = unpressed();
      const helped = missed.length < missedBefore;
      if (missed.length === 0 || (!helped && widened)) {
        const told = ({ kind, by }: { kind: string; by?: string }) =>
          [kind, `after ${by === undefined ? 'the page opened' : (seen.get(by)?.says ?? by)}`, ...(failures.get(kind) ?? [])].join('; ');
        return {
          refusals: following.refusals,
          pressed,
          missed: missed.map(told),
          held: [...held].filter((kind) => !seen.has(kind) && !ever.has(kind)),
          alike: [...alike].filter((kind) => !ever.has(kind)),
        };
      }
      missedBefore = missed.length;
      widened = !helped;
      failures.clear();
      for (const { kind } of missed) {
        for (const [steps, each] of way(kind).entries()) {
          done.delete(each);
          const control = seen.get(each);
          if (control) control.at = Math.max(control.at, turns - (steps === 0 ? 0 : 0.5));
        }
      }
      if (widened) for (const { kind, alternates } of seen.values()) if (alternates && !kind.startsWith('the header')) for (const each of way(kind)) done.delete(each);
      await open(true);
    }
    throw new Error(`${address} never ran out of what can be pressed: ${pressed.slice(-20).join(', ')}`);
  } finally {
    following.stop();
  }
}
