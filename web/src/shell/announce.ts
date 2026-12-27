// What a screen reader is told without the focus moving (PLAN's S36c; SPEC, Accessibility and language), as the app's
// `AccessibilityNotification.Announcement` tells VoiceOver: what came, what went, where a row now stands. One live region
// in the shell says it, in the page before its words are, as a reader needs it to be; and while a modal dialog is open,
// which leaves the page around it inert and unread, the dialog's own says it (AppShell.tsx, Modal.tsx). The words no
// other place shows are `copy.said`'s.
import { useEffect, useEffectEvent, useRef } from 'react';
import { copy } from '../copy';
import { spaceIsClosed } from './closed';

/** How long the words stay in the page, where a reader going through it line by line comes to them too. */
const staying = 10_000;
/** How long a screen's account must stand before it is said. */
const settling = 500;
/** What is to empty each region: the shell's words go in their time, whatever a dialog has said since. */
const clearing = new WeakMap<HTMLElement, ReturnType<typeof setTimeout>>();

/**
 * The region read now: the open dialog's, else the shell's. A dialog that has just closed stands in the page until its
 * screen is drawn again, and what is said in it goes with it, so one that was drawn within another isn't taken for that one's.
 */
function speaking(): HTMLElement | undefined {
  const dialog = [...document.querySelectorAll('dialog[open]')].at(-1) ?? null;
  return [...document.querySelectorAll<HTMLElement>('.announcer')].find((region) => region.closest('dialog') === dialog);
}

/**
 * Says `text`, again when it is what was said last: the region empties first, since one whose words do not change is not read.
 * Once the page has said that the team is its reader's no longer (S39c), only what is `ofThePage` now is said, its heading, and
 * nothing that was asked or begun while it was the team's.
 */
export function announce(text: string, { ofThePage = false } = {}): void {
  const region = speaking();
  if (!region) return;
  region.textContent = '';
  requestAnimationFrame(() => {
    if (spaceIsClosed() && !ofThePage) return;
    region.textContent = text;
    clearTimeout(clearing.get(region));
    clearing.set(
      region,
      setTimeout(() => {
        region.textContent = '';
      }, staying),
    );
  });
}

/** Takes what was said last from the page, where it would stay a while: it was of a team that is its reader's no longer (S39c). */
export function sayNoMore(): void {
  for (const region of document.querySelectorAll('.announcer')) region.textContent = '';
}

/**
 * Says `answer`, a screen's account of what it shows, once it has stood a moment after what was `asked` changed, a filter or
 * a page: a word typed is answered once. A list read again by itself says nothing, and nor does a screen as it opens, whose
 * heading is read; `fromTheFirst` is for what the reader asked for by opening it, as a reading of the results is, whose first
 * answer is said too. Undefined is no answer yet, as while it is read or while the last one stands in for it; '' is an answer
 * with nothing to say of it. `asked` is what the reader chose, and not a default that comes with the answer or a setting read
 * after it, whose change by itself would be said as theirs. `of` is what a screen that goes on from one thing to another
 * shows, as a document: another opens it again.
 */
export function useAnswerSaid(asked: string, answer: string | undefined, { fromTheFirst = false, of = '' } = {}): void {
  const said = useRef<string | null>(fromTheFirst ? null : asked);
  const opened = useRef(of);
  useEffect(() => {
    if (opened.current !== of) {
      opened.current = of;
      said.current = fromTheFirst ? null : asked;
    }
    if (answer === undefined || asked === said.current) return;
    const timer = setTimeout(() => {
      said.current = asked;
      if (answer !== '') announce(answer);
    }, settling);
    return () => clearTimeout(timer);
  }, [asked, answer, fromTheFirst, of]);
}

/** Says how many a search finds, undefined while they are read; emptied, it finds nothing, and shows its whole list again. */
export function useMatchesSaid(search: string, count: number | undefined): void {
  useAnswerSaid(search, search.trim() === '' ? '' : count === undefined ? undefined : copy.said.matches(count));
}

/**
 * Says what has changed by itself since the last reading of something a page goes on reading, a job that ended or a volume
 * that failed: `line` words the change, or gives nothing where there is none to say. The first reading says nothing.
 */
export function useChangeSaid<Reading>(reading: Reading | undefined, line: (now: Reading, before: Reading) => string | undefined): void {
  const last = useRef<Reading | undefined>(undefined);
  const change = useEffectEvent(line);
  useEffect(() => {
    if (reading === undefined) return;
    const before = last.current;
    last.current = reading;
    if (before === undefined || before === reading) return;
    const words = change(reading, before);
    if (words) announce(words);
  }, [reading]);
}
