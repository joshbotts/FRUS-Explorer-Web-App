// Everything on a page that can be pressed, pressed (PLAN's S39c), as a reader might who tries each thing they are offered: its
// fields, buttons and menus, what each opens, with all that holds, and the links that show the page itself another way. What the
// server refuses of it for the reader's role is told, with what was pressed last; and so is what was seen and never pressed, and
// what was only ever shown held off, as a button is until there is something for it to do. A press that leads to another page ends
// there, for each has a walk of its own, and this one is opened again for the rest. Of a list's rows, which are alike, the first
// few are pressed. Left alone are the links to other pages, but for a file's, which is asked for; the frames of a document's text
// and of a collection's preview; the ways out of the walk, Sign Out, the space switcher and leaving the team; and what asks for a
// file from the reader's disk, or for a password.
import type { Page, Request, Response } from '@playwright/test';
import { expect } from './fixtures';
import { settled } from './routes';

/** The kinds of control pressed so far, which a walk of many pages keeps from one to the next, so that the header's are pressed once. */
export type Done = Set<string>;

/** What the server refused, and what was pressed before it. */
export interface Refusal {
  request: string;
  code: string;
  after: string;
}

/** What came of pressing everything on a page. */
export interface Walked {
  refusals: Refusal[];
  /** What was pressed, in order. */
  pressed: string[];
  /** What was seen and never pressed: it went before its turn and didn't come back, or three presses of it failed. */
  missed: string[];
  /** What was held off whenever it was seen. */
  held: string[];
}

interface Control {
  /** What it is, where it stands and what it says, as far as those tell it from its like. */
  kind: string;
  says: string;
  does: 'write' | 'press' | 'press twice' | 'choose' | 'slide' | 'keys' | 'fetch';
  /** A file's address. */
  href: string;
}

interface Found {
  /** The page is another: what was pressed last led there. */
  elsewhere: boolean;
  /** The next to press; none where each kind has been. */
  next?: Control;
  /** Every kind not pressed yet, that one's among them, where it stands: in the menu or the dialog open last, or on the page. */
  left: string[];
  within?: string;
  /** The dialogs and the menus open, the last of each over the others. */
  over: string[];
  /** The kinds held off. */
  held: string[];
}

/** In the page at `path`, whose kinds are told from another's by `name`: what there is to press, the next of it marked. */
function find({ name, path, done }: { name: string; path: string; done: string[] }): Found {
  for (const marked of document.querySelectorAll('[data-next]')) marked.removeAttribute('data-next');
  if (location.pathname !== path) return { elsewhere: true, left: [], over: [], held: [] };
  const pressed = new Set(done);
  const shown = (element: Element) =>
    element.checkVisibility({ visibilityProperty: true }) && element.getClientRects().length > 0 && element.closest('[inert]') === null;
  const plain = (text: string | null | undefined) => (text ?? '').replace(/\s+/g, ' ').trim();
  const shape = (element: Element | null | undefined) => (element ? `${element.tagName.toLowerCase()}.${[...element.classList].join('.')}` : '');
  const dialogs = [...document.querySelectorAll('dialog[open]')];
  const dialog = dialogs.at(-1);
  const menus = [...(dialog ?? document).querySelectorAll('[role="menu"], [role="listbox"]')].filter(shown);
  const nameOf = (over: Element) => {
    if (over.tagName === 'DIALOG') return `the dialog ${plain(over.querySelector('h1, h2')?.textContent) || shape(over)}`;
    const label = plain(over.getAttribute('aria-label')) || shape(over);
    // A row's menu goes without the row it is of, since the others' are like it.
    return `the menu ${over.closest('li, tr') ? label.split(':')[0]! : label}`;
  };
  const over = [...dialogs, ...menus].map(nameOf);

  const pressable = 'button, summary, a[href], [role="button"], [role="switch"], [role="tab"], [role^="menuitem"], [role="option"], input:is([type="checkbox"], [type="radio"], [type="button"], [type="submit"])';
  const written = 'textarea, [contenteditable="true"], input:not([type="range"])';
  const controls = `${pressable}, ${written}, select, input[type="range"], [role="slider"], [tabindex="0"]`;
  const never = '.sign-out, .space-switcher *, [readonly], input:is([type="file"], [type="password"], [type="hidden"])';

  const held: string[] = [];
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
      const says = plain(element.getAttribute('aria-label') ?? (labels?.length ? labels[0]!.textContent : element.textContent)) || element.title || element.id;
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
      const menu = element.closest('[role="menu"], [role="listbox"]');
      const where = [inHeader ? 'the header' : dialog ? nameOf(dialog) : name, ...(menu ? [nameOf(menu)] : [])].join(', ');
      const alike = [where, shape(element), element.getAttribute('type') ?? element.getAttribute('role') ?? '', shape(element.parentElement), shape(element.parentElement?.parentElement)].join('|');
      const kind = `${alike}|${says.replace(/[\d“”"]+/g, '').split(' ').slice(0, 8).join(' ').slice(0, 80)}${on ? '|on' : ''}`;
      if (element.matches(':disabled, [aria-disabled="true"]')) {
        held.push(kind);
        continue;
      }
      if (pressed.has(kind)) continue;
      // A menu of more than twenty is a choice of one of them, as of an administration, and no list of things to do.
      const isChoice = element.matches('[role="option"]') || (menu?.querySelectorAll('[role^="menuitem"]').length ?? 0) > 20;
      const most = isChoice ? 4 : element.closest('li, tr') && !menu ? 12 : 40;
      if (done.filter((each) => each.startsWith(`${alike}|`)).length >= most) continue;
      // The fields first, for what sends them; then what shows something else in place of what is there; then what closes, as a
      // dialog's Done, or that of a list whose rows are being chosen; and last what shows the whole page another way.
      const rank =
        does === 'write'
          ? 0
          : isView
            ? 4
            : /^(Cancel|Close|Done|Discard|Keep|Not Now)\b/.test(says)
              ? 3
              : element.matches('select, [role="tab"], [type="radio"], [type="checkbox"], [aria-pressed]') || on
                ? 2
                : 1;
      found.push({ element, control: { kind, says, does, href: to?.href ?? '' }, rank });
    }
    const first = found.sort((one, other) => one.rank - other.rank)[0];
    if (!first) continue;
    first.element.setAttribute('data-next', '');
    return { elsewhere: false, next: first.control, left: found.map(({ control }) => control.kind), within: within === document.body ? undefined : nameOf(within), over, held };
  }
  return { elsewhere: false, left: [], over, held };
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

/** Follows what `page` asks of the server: whether anything is on its way, and what was refused. */
function follow(page: Page) {
  const underWay = new Set<Request>();
  const refusals: Refusal[] = [];
  let last = 'the page as it opens';
  const begun = (request: Request) => void underWay.add(request);
  const ended = (request: Request) => void underWay.delete(request);
  const answered = (response: Response) => {
    if (response.status() !== 403) return;
    const refusal = { request: `${response.request().method()} ${new URL(response.url()).pathname}`, code: '', after: last };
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
  return {
    refusals,
    pressing: (what: string) => (last = what),
    /** Once nothing has been on its way for `moment`, or a job is followed for longer than a walk waits. */
    async quiet(moment: number) {
      const until = Date.now() + 3_000;
      for (let since = Date.now(); Date.now() - since < moment && Date.now() < until; ) {
        // By this process's own clock: a trace keeps the page as it stands at each step it takes of Playwright.
        await new Promise((done) => setTimeout(done, 10));
        if (underWay.size > 0) since = Date.now();
      }
      if (underWay.size > 0 && Date.now() >= until) console.log(`UNDERWAY ${[...underWay].map((each) => `${each.method()} ${each.url()} ${each.resourceType()}`).join(' ; ')} | ${last}`);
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
  /** What opened each dialog and menu, and which it stood in. */
  const openers = new Map<string, { kind: string; within?: string }>();
  /** Every kind seen, with the one whose press showed it, or nothing for one there as the page opens. */
  const seen = new Map<string, string | undefined>();
  const held = new Set<string>();
  const failures = new Map<string, number>();
  const gaveUp = (kind: string) => (failures.get(kind) ?? 0) >= 3;
  let last: Found | undefined;
  let since = 0;
  let missedBefore = Infinity;
  let [path, name] = ['', ''];
  const open = async () => {
    await page.goto(address);
    await settled(page);
    // The page itself, and not the one that says the reader is in no such team.
    await expect(page.locator('header.app-header.in-team')).toBeVisible();
    const at = new URL(page.url());
    path = at.pathname;
    name = [path.replace(/^.*\/teams\/[^/]+/, ''), ...new Set([...at.searchParams.keys()].sort())].join(' ');
    last = undefined;
    since = 0;
  };
  const look = () => page.evaluate(find, { name, path, done: [...done] });
  try {
    await open();
    // Many more than any page has, so that one that makes controls without end fails its test, and says so.
    for (let turns = 0; turns < 1_500; turns++) {
      const found = await look();
      for (const kind of found.held) held.add(kind);
      for (const kind of found.left) if (!seen.has(kind)) seen.set(kind, last?.next?.kind);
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
        following.pressing(`${says}, at ${name}`);
        try {
          await press(page, found.next);
          pressed.push(says);
        } catch {
          // It went as it was pressed, or the page was read again: it is tried twice more, and told as missed after that.
          failures.set(kind, (failures.get(kind) ?? 0) + 1);
          if (!gaveUp(kind)) done.delete(kind);
        }
        await following.quiet(40);
        since++;
        continue;
      }
      last = undefined;
      if (found.over.length > 0) {
        await page.keyboard.press('Escape');
        await following.quiet(40);
        if ((await look()).over.length < found.over.length) continue;
      }
      // What was typed is sent once its writer pauses.
      await following.quiet(since > 0 ? 900 : 100);
      // As it opens, for what a press took away before it was pressed, with what showed it pressed again; until that finds no more.
      const missed = [...seen.keys()].filter((kind) => !done.has(kind));
      if (missed.length === 0 || missed.length >= missedBefore) {
        return { refusals: following.refusals, pressed, missed: [...missed, ...[...failures.keys()].filter(gaveUp)], held: [...held].filter((kind) => !seen.has(kind) && !done.has(kind)) };
      }
      missedBefore = missed.length;
      for (const kind of missed) for (let from = seen.get(kind); from !== undefined && done.delete(from); ) from = seen.get(from);
      await open();
    }
    throw new Error(`${address} never ran out of what can be pressed: ${pressed.slice(-20).join(', ')}`);
  } finally {
    following.stop();
  }
}
