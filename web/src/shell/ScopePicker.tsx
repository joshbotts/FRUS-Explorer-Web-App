// The scope picker (PLAN's S38f; docs/prep/scope-search.md), the web's own control for the scope menus of seven screens:
// Corpus, Person, Cross-Reference and Archival Analytics, Series Maps, the Word Cloud and About the Series. A browser's
// <select> has one level of headings and no search field, and over the whole series it laid out some 900 lines. In its
// place a button names the scope chosen and opens a panel: a search field, and the lists under it. With nothing typed, the
// lists that stand open, the reader's own and the presidencies, show every choice; the long ones, By Subseries, By Subject
// and By Volume, are folded, and each opens in place, its own lists folded in it as the app's submenus are, so that a
// folded list draws no rows. With something typed, each list shows only what matches, open, and a list with no match goes:
// every word typed is found in a choice's words, whatever its case or accents, or in what else it is found by, as a
// volume's id.
//
// The parts are plain, which every browser and screen reader reads alike: a button that opens the panel, a search field,
// headings whose buttons fold their lists, and a button for each choice, the one chosen marked current, one that is off
// aria-disabled, read with the words that say why. Opening gives the field the focus; choosing, Escape or the button
// gives it back to the button; Tab out of the panel, or a press elsewhere, closes it; the arrow keys go from control to
// control in it. How many choices a search finds is said. The lists are the screen's, as data (S39a hands it a space's):
// a list the screen adds while the panel is open, as the reader's own come in a request of their own, leaves what is typed
// and the focus where they are. The panel is moved in from the window's edge as a menu is (MenuButton.tsx), so that a window
// 320 pixels wide, or text at 200%, never scrolls sideways.
import { type KeyboardEvent, type Ref, useEffect, useEffectEvent, useId, useImperativeHandle, useLayoutEffect, useRef, useState } from 'react';
import { copy } from '../copy';
import { useMatchesSaid } from './announce';

const words = copy.scopePicker;

/** One choice of a scope menu: the value the screen reads, the words shown, and whether it is off, its words saying why. */
export interface ScopeChoice {
  value: string;
  label: string;
  disabled?: boolean;
  /** What else a search finds the choice by, as a volume's id. */
  also?: string;
}

/**
 * One list of a scope menu, under its heading, or none where its label is empty. A list with a `fold` is part of the folded
 * list of that name, By Subseries, By Subject or By Volume, which stands folded until it is opened or searched; in it, a
 * list whose label is not the fold's own is a list of its own, folded too, under its label. `foldNote` is a line under the
 * folded list's heading, as the app's menu has "Subjects — experimental" over its subjects.
 */
export interface ScopeList {
  label: string;
  options: ScopeChoice[];
  fold?: string;
  foldNote?: string;
}

/** The letters whose marks are not accents Unicode takes apart, as a reader who types without them would write them. */
const plainLetters: Record<string, string> = { đ: 'd', ð: 'd', ø: 'o', ł: 'l', ı: 'i', ß: 'ss', æ: 'ae', œ: 'oe' };

/** A text as a search compares it: without its case, its accents, or what tells one dash or quotation mark from another. */
export function folded(text: string): string {
  return text
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLocaleLowerCase('en-US')
    .replace(/[đðøłıßæœ]/g, (letter) => plainLetters[letter] ?? letter)
    .replace(/[\u2010-\u2015\u2212]/g, '-')
    .replace(/[\u2018\u2019\u201b\u02bc]/g, "'")
    .replace(/[\u201c\u201d\u201f]/g, '"');
}

/** The words a search is made of, each folded. */
export function searchWords(text: string): string[] {
  return folded(text).split(/\s+/).filter(Boolean);
}

/** Whether a search's `words` find a choice: each of them somewhere in the choice's words or in what else it is found by. */
export function choiceMatches(choice: ScopeChoice, words: string[]): boolean {
  const found = folded(choice.also ? `${choice.label} ${choice.also}` : choice.label);
  return words.every((word) => found.includes(word));
}

/** A part of the panel: a list that stands open, or a folded list with the lists in it. */
export type ScopeSection =
  | { kind: 'list'; key: string; list: ScopeList }
  | { kind: 'fold'; key: string; label: string; note?: string; lists: ScopeList[] };

/** The menu's lists as the panel lays them out: a list's run of neighbours in one fold, one folded list. */
export function sectionsOf(lists: readonly ScopeList[]): ScopeSection[] {
  const sections: ScopeSection[] = [];
  for (const list of lists) {
    const last = sections.at(-1);
    if (list.fold !== undefined && last?.kind === 'fold' && last.label === list.fold) last.lists.push(list);
    else if (list.fold !== undefined) sections.push({ kind: 'fold', key: `fold\u001f${list.fold}`, label: list.fold, note: list.foldNote, lists: [list] });
    // A list keeps its key as the reader's own come in before it: by its heading, or by its first choice where it has none.
    else sections.push({ kind: 'list', key: `list\u001f${list.label || list.options[0]?.value || ''}`, list });
  }
  return sections;
}

/** Whether a list in a fold has a heading of its own: one the fold's own name, or none, gives its choices to the fold. */
function headed(list: ScopeList): boolean {
  return list.label !== '' && list.label !== list.fold;
}

/** The box around `element` that scrolls by itself, within its dialog if it is in one; nothing where the page does. */
function scrollingBox(element: Element): Element | undefined {
  for (let around = element.parentElement; around && around !== document.body && around.tagName !== 'DIALOG'; around = around.parentElement) {
    if (/auto|scroll/.test(getComputedStyle(around).overflowY)) return around;
  }
  return undefined;
}

export function ScopePicker({
  label,
  lists,
  value,
  unlisted = '',
  hint,
  level = 2,
  className,
  ref,
  onChoose,
}: {
  /** The words beside the button, which name it with the scope it shows. */
  label: string;
  lists: readonly ScopeList[];
  /** The value of the scope chosen. */
  value: string;
  /** What the button names a scope by that no list holds: a set whose record has gone, a document's cloud, volumes an address names. */
  unlisted?: string;
  /** The button's help, as the menu's tooltip. */
  hint?: string;
  /** The level of the panel's headings, one under the heading the picker stands under. */
  level?: 2 | 3 | 4;
  className?: string;
  /** The button, which a screen may give the keyboard to. */
  ref?: Ref<HTMLButtonElement>;
  /** Called with a choice's value, once the panel has closed: never for the scope chosen already, or for one that is off. */
  onChoose: (value: string) => void;
}) {
  const [open, setOpen] = useState(false);
  const [text, setText] = useState('');
  /** The folded lists opened, by key: a fold's, and a list's in it. */
  const [opened, setOpened] = useState<ReadonlySet<string>>(() => new Set());
  const wrapper = useRef<HTMLDivElement>(null);
  const caption = useRef<HTMLSpanElement>(null);
  const button = useRef<HTMLButtonElement>(null);
  const panel = useRef<HTMLDivElement>(null);
  const field = useRef<HTMLInputElement>(null);
  const base = useId();
  const labelId = `${base}-label`;
  const buttonId = `${base}-button`;
  const panelId = `${base}-panel`;

  const chosen = lists.flatMap((list) => list.options).find((option) => option.value === value);
  const shown = chosen?.label ?? unlisted;
  const sections = sectionsOf(lists);
  const typed = searchWords(text);
  const searching = typed.length > 0;
  const found = searching
    ? sections.flatMap((section) => (section.kind === 'list' ? [section.list] : section.lists)).reduce(
        (count, list) => count + list.options.filter((option) => choiceMatches(option, typed)).length,
        0,
      )
    : 0;
  useMatchesSaid(text, found);

  // Past the window's edge, or that of the scrolling box or dialog it is in, the panel would be cut off, or the page scroll
  // sideways to it (WCAG 1.4.10): it is kept within it, moved in from the button's edge, as the window or the text grows or
  // shrinks while it is open. And the whole of it is brought into view, where the window has the room, as it opens and
  // again as it is placed anew: a window narrowed or zoomed while it is open moves what is above it down, and would move the
  // lists out of sight.
  useLayoutEffect(() => {
    const drawn = panel.current;
    if (!open || !drawn) return;
    const room = 8;
    const place = () => {
      drawn.style.translate = '';
      const scrolls = scrollingBox(drawn)?.getBoundingClientRect();
      const within = scrolls ?? drawn.closest('dialog')?.getBoundingClientRect() ?? { left: 0, right: document.documentElement.clientWidth };
      drawn.style.maxWidth = `${Math.max(0, within.right - within.left - 2 * room)}px`;
      const box = drawn.getBoundingClientRect();
      const past = Math.max(0, box.right - (within.right - room));
      const before = Math.max(0, within.left + room - (box.left - past));
      if (past > 0 || before > 0) drawn.style.translate = `${before - past}px 0`;
      drawn.scrollIntoView?.({ block: 'nearest' });
    };
    place();
    // Placed again a frame after a change of size: placed at once, a resize would set off another in the same frame.
    let frame = 0;
    const again = () => {
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(place);
    };
    window.addEventListener('resize', again);
    const resized = typeof ResizeObserver === 'undefined' ? undefined : new ResizeObserver(again);
    resized?.observe(drawn);
    return () => {
      cancelAnimationFrame(frame);
      window.removeEventListener('resize', again);
      resized?.disconnect();
    };
  }, [open]);

  // Opening gives the field the focus; the keys and the pointer move it after.
  useEffect(() => {
    if (open) field.current?.focus();
  }, [open]);

  // A press elsewhere closes the panel, the focus going where the press puts it: anywhere but the label, the button and the
  // panel, a press beside them in the picker's own box too, which gives the focus to nothing.
  const pressedAway = useEffectEvent(() => shut(false));
  useEffect(() => {
    if (!open) return;
    function away(event: PointerEvent) {
      const target = event.target as Node;
      if (![caption, button, panel].some((part) => part.current?.contains(target))) pressedAway();
    }
    document.addEventListener('pointerdown', away, true);
    return () => document.removeEventListener('pointerdown', away, true);
  }, [open]);

  // The button, for a screen that gives the keyboard to it, as About the Series' reset does.
  useImperativeHandle(ref, () => button.current as HTMLButtonElement, []);

  /** Closes the panel, which opens again with nothing typed and every list folded, the keyboard back on the button if asked. */
  function shut(giveBack: boolean) {
    setOpen(false);
    setText('');
    setOpened(new Set());
    if (giveBack) button.current?.focus();
  }

  function choose(choice: ScopeChoice) {
    if (choice.disabled) return;
    shut(true);
    if (choice.value !== value) onChoose(choice.value);
  }

  function toggle(key: string) {
    setOpened((was) => {
      const now = new Set(was);
      if (now.has(key)) now.delete(key);
      else now.add(key);
      return now;
    });
  }

  /** The panel's controls in order, the field first, which the arrow keys go through. */
  function controls(): HTMLElement[] {
    const drawn = panel.current;
    return drawn ? [...drawn.querySelectorAll<HTMLElement>('input, button')] : [];
  }

  function keys(event: KeyboardEvent) {
    if (event.key === 'Escape') {
      event.preventDefault();
      event.stopPropagation();
      shut(true);
      return;
    }
    const all = controls();
    const at = all.indexOf(document.activeElement as HTMLElement);
    // From the button, or the panel itself, which Safari gives a press on what takes no focus, Down goes to the field.
    if (at < 0) {
      if (event.key === 'ArrowDown' && (document.activeElement === button.current || document.activeElement === panel.current)) {
        event.preventDefault();
        field.current?.focus();
      }
      return;
    }
    const inField = all[at] === field.current;
    let next: number | undefined;
    if (event.key === 'ArrowDown') next = Math.min(at + 1, all.length - 1);
    else if (event.key === 'ArrowUp') next = Math.max(at - 1, 0);
    else if (event.key === 'Home' && !inField) next = 1;
    else if (event.key === 'End' && !inField) next = all.length - 1;
    if (next === undefined) return;
    event.preventDefault();
    all[next]?.focus();
  }

  const Heading = `h${level}` as const;
  const Subheading = `h${level + 1}` as 'h3' | 'h4' | 'h5';

  function choices(options: ScopeChoice[], labelledBy?: string) {
    // Two of the reader's scopes may hold the same volumes, and so have one value: each has a row, keyed apart, and only the
    // first is the scope chosen, which the button names.
    const times = new Map<string, number>();
    return (
      <ul role="list" className="scope-picker-choices" aria-labelledby={labelledBy}>
        {options.map((option) => {
          const current = option === chosen;
          const before = times.get(option.value) ?? 0;
          times.set(option.value, before + 1);
          return (
            <li key={before === 0 ? option.value : `${option.value}\u001f${before}`}>
              <button
                type="button"
                className="scope-picker-choice"
                data-value={option.value}
                aria-current={current || undefined}
                aria-disabled={option.disabled || undefined}
                onClick={() => choose(option)}
              >
                <span className="scope-picker-check" aria-hidden="true">
                  {current ? '✓' : ''}
                </span>
                <span>{option.label}</span>
              </button>
            </li>
          );
        })}
      </ul>
    );
  }

  /** A heading whose button folds what follows it, `id`, drawn only while it is open; the button is `id`-button. */
  function foldHeading(Tag: 'h2' | 'h3' | 'h4' | 'h5', className: string, key: string, id: string, name: string) {
    const isOpen = opened.has(key);
    return (
      <Tag className={className}>
        <button
          id={`${id}-button`}
          type="button"
          className="disclosure"
          aria-expanded={isOpen}
          aria-controls={isOpen ? id : undefined}
          onClick={() => toggle(key)}
        >
          <span className="disclosure-mark" aria-hidden="true">
            {isOpen ? '▾' : '▸'}
          </span>
          {name}
        </button>
      </Tag>
    );
  }

  function drawn() {
    if (searching && found === 0) return <p className="scope-picker-none">{words.noMatches(text.trim())}</p>;
    return sections.map((section, at) => {
      const id = `${base}-${at}`;
      if (section.kind === 'list') {
        const options = searching ? section.list.options.filter((option) => choiceMatches(option, typed)) : section.list.options;
        if (options.length === 0) return null;
        return (
          <div key={section.key} className="scope-picker-list">
            {section.list.label !== '' && (
              <Heading id={id} className="scope-picker-heading">
                {section.list.label}
              </Heading>
            )}
            {choices(options, section.list.label !== '' ? id : undefined)}
          </div>
        );
      }
      // A folded list: each of its lists' matches, open, while a search is typed; else its heading, and what it holds once opened.
      const inner = section.lists
        .map((list, n) => ({ list, n, options: searching ? list.options.filter((option) => choiceMatches(option, typed)) : list.options }))
        .filter(({ options }) => options.length > 0);
      if (inner.length === 0) return null;
      const isOpen = searching || opened.has(section.key);
      return (
        <div key={section.key} className="scope-picker-fold">
          {searching ? (
            <Heading id={id} className="scope-picker-heading">
              {section.label}
            </Heading>
          ) : (
            foldHeading(Heading, 'scope-picker-heading', section.key, `${id}-in`, section.label)
          )}
          {isOpen && (
            <div id={`${id}-in`} className="scope-picker-folded">
              {section.note && <p className="scope-picker-note">{section.note}</p>}
              {inner.map(({ list, n, options }) => {
                if (!headed(list)) return <div key={`${list.label}\u001f${n}`}>{choices(options, searching ? id : `${id}-in-button`)}</div>;
                const key = `${section.key}\u001f${list.label}`;
                const listId = `${id}-${n}`;
                return (
                  <div key={key} className="scope-picker-list">
                    {searching ? (
                      <Subheading id={listId} className="scope-picker-subheading">
                        {list.label}
                      </Subheading>
                    ) : (
                      foldHeading(Subheading, 'scope-picker-subheading', key, `${listId}-in`, list.label)
                    )}
                    {(searching || opened.has(key)) && <div id={`${listId}-in`}>{choices(options, searching ? listId : `${listId}-in-button`)}</div>}
                  </div>
                );
              })}
            </div>
          )}
        </div>
      );
    });
  }

  return (
    <div
      ref={wrapper}
      className={`analytics-field scope-picker${className ? ` ${className}` : ''}`}
      onKeyDown={(event) => {
        if (open) keys(event);
      }}
      onBlur={(event) => {
        // Tab, or Shift+Tab, out of the button and the panel closes it, the focus going on where the key took it. A focus
        // that goes nowhere, as a press in the panel on what takes none, leaves it open.
        const next = event.relatedTarget;
        if (open && next instanceof Node && !wrapper.current?.contains(next)) shut(false);
      }}
    >
      {/* The button's label, and part of its name. A press on it gives the button the keyboard, as a select's label did,
          closing the panel if it is open. (A <label> for the button would name it by these words alone.) */}
      <span ref={caption} id={labelId} className="scope-picker-label" onClick={() => (open ? shut(true) : button.current?.focus())}>
        {label}
      </span>
      <button
        ref={button}
        id={buttonId}
        type="button"
        className="scope-picker-button"
        data-value={value}
        aria-labelledby={`${labelId} ${buttonId}`}
        aria-expanded={open}
        aria-controls={open ? panelId : undefined}
        title={hint}
        onClick={() => (open ? shut(true) : setOpen(true))}
        onKeyDown={(event) => {
          if (!open && (event.key === 'ArrowDown' || event.key === 'ArrowUp')) {
            event.preventDefault();
            setOpen(true);
          }
        }}
      >
        <span className="scope-picker-chosen">{shown}</span>
        <span className="scope-picker-mark" aria-hidden="true">
          ▾
        </span>
      </button>
      {open && (
        // The panel takes the focus of a press on what in it takes none, which Safari gives to the nearest thing round it
        // that can, so that such a press never reads as the focus going out of it.
        <div ref={panel} id={panelId} role="group" aria-labelledby={labelId} className="scope-picker-panel" tabIndex={-1}>
          <label htmlFor={`${base}-search`} className="visually-hidden">
            {words.search}
          </label>
          <input
            ref={field}
            id={`${base}-search`}
            type="search"
            value={text}
            placeholder={words.search}
            autoComplete="off"
            spellCheck={false}
            onChange={(event) => setText(event.target.value)}
          />
          <div className="scope-picker-lists">{drawn()}</div>
        </div>
      )}
    </div>
  );
}
