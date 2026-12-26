// A menu button, the web's way to the app's menus: the collection editor's Add, Sort by Date and a row's
// context menu. The WAI-ARIA menu button: the button opens the menu, its first item focused (the
// last for ArrowUp); the arrow keys, Home and End move between the items, a letter to the next that
// starts with it; Return or Space chooses one; Escape closes it, focus back on the button; and Tab, or
// a press elsewhere, closes it. An item the app disables is aria-disabled, so it is read and passed
// over, and a group is named, as the app's submenu is. A menu the app disables as a whole, as Chronology's This Range
// while a range loads (PLAN's S34c), is aria-disabled too, keeps its place for the keyboard, and opens nothing; one
// disabled while it is open closes, the keyboard back on its button. A menu opens from its button's edge, and is moved in
// where the window, its dialog or the scrolling box around it has no room for it there, as on a narrow screen or at large
// text (S36c). An item may have a second line under its label, as the app's two-line items have, which describes the item
// and is no part of its name (PLAN's S38a). One that opens another page, which the browser loads, is a link, so that it opens
// in a tab of its own too; and where the items are a choice of one, each says whether it is the one chosen (S39a).
import { type MouseEvent, type ReactNode, useEffect, useEffectEvent, useId, useLayoutEffect, useRef, useState } from 'react';

type Item = {
  label: string;
  detail?: string;
  onSelect: () => void;
  disabled?: boolean;
  hint?: string;
  destructive?: boolean;
  /** The address the item opens, which `onSelect` opens on a plain press. */
  href?: string;
  /** For a choice of one among the menu's items, whether this is the one chosen. */
  chosen?: boolean;
};

export type MenuEntry =
  | ({ kind: 'item' } & Item)
  | { kind: 'separator' }
  | { kind: 'group'; label: string; items: { label: string; onSelect: () => void; disabled?: boolean; hint?: string }[] };

/** The box around `element` that scrolls by itself, within its dialog if it is in one; nothing where the page does. */
function scrollingBox(element: Element): Element | undefined {
  for (let around = element.parentElement; around && around !== document.body && around.tagName !== 'DIALOG'; around = around.parentElement) {
    if (/auto|scroll/.test(getComputedStyle(around).overflowY)) return around;
  }
  return undefined;
}

export function MenuButton({
  label,
  accessibleLabel,
  describedBy,
  entries,
  className,
  disabled = false,
  hint,
  children,
}: {
  /** The button's text. */
  label: string;
  /** Its name for assistive technology, when the text is not enough. */
  accessibleLabel?: string;
  /** The id of what describes the button, as a choice it shows beside it. */
  describedBy?: string;
  entries: MenuEntry[];
  className?: string;
  /** Whether the menu is offered: one that is not is aria-disabled, read as unavailable, and opens nothing. */
  disabled?: boolean;
  /** The button's help, as the app's menu's tooltip. */
  hint?: string;
  /** What the button shows, its text by default. */
  children?: ReactNode;
}) {
  const [open, setOpen] = useState<null | 'first' | 'last'>(null);
  const button = useRef<HTMLButtonElement>(null);
  const menu = useRef<HTMLDivElement>(null);
  const items = useRef<(HTMLElement | null)[]>([]);
  const menuId = useId();
  const flat: Item[] = entries.flatMap((entry) =>
    entry.kind === 'item' ? [entry] : entry.kind === 'group' ? entry.items : [],
  );

  // Past the window's edge, or that of the scrolling box or the dialog it is in, a menu would be cut off, or the page scroll
  // sideways to it (WCAG 1.4.10). Past the foot of a scrolling box, as a table's last row in a narrow window, it opens
  // upward where the box has the room.
  useLayoutEffect(() => {
    const drawn = menu.current;
    if (!open || !drawn || !button.current) return;
    const box = drawn.getBoundingClientRect();
    const scrolls = scrollingBox(drawn)?.getBoundingClientRect();
    const within = scrolls ?? drawn.closest('dialog')?.getBoundingClientRect() ?? { left: 0, right: document.documentElement.clientWidth };
    const room = 8;
    const past = Math.max(0, box.right - (within.right - room));
    const before = Math.max(0, within.left + room - (box.left - past));
    if (past > 0 || before > 0) drawn.style.translate = `${before - past}px 0`;
    if (scrolls && box.bottom > scrolls.bottom && button.current.getBoundingClientRect().top - box.height >= scrolls.top + room) {
      drawn.style.top = 'auto';
      drawn.style.bottom = 'calc(100% + 4px)';
    }
  }, [open]);

  // Only the opening places focus; the keys move it after.
  const place = useEffectEvent((where: 'first' | 'last') => items.current[where === 'first' ? 0 : flat.length - 1]?.focus());
  useEffect(() => {
    if (open) place(open);
  }, [open]);

  // A menu disabled while it is open closes, so that it never comes back open with nothing focused when it is offered
  // again, and the keyboard, which the closing took from its items, goes back to the button.
  const [wasDisabled, setWasDisabled] = useState(disabled);
  const [closedByDisabling, setClosedByDisabling] = useState(0);
  if (wasDisabled !== disabled) {
    setWasDisabled(disabled);
    if (disabled && open !== null) {
      setOpen(null);
      setClosedByDisabling((count) => count + 1);
    }
  }
  useEffect(() => {
    if (closedByDisabling > 0 && (document.activeElement === null || document.activeElement === document.body)) button.current?.focus();
  }, [closedByDisabling]);

  useEffect(() => {
    if (!open) return;
    function away(event: PointerEvent) {
      const target = event.target as Node;
      if (!menu.current?.contains(target) && !button.current?.contains(target)) setOpen(null);
    }
    document.addEventListener('pointerdown', away, true);
    return () => document.removeEventListener('pointerdown', away, true);
  }, [open]);

  function focusItem(index: number) {
    const count = flat.length;
    items.current[((index % count) + count) % count]?.focus();
  }

  function current(): number {
    return items.current.findIndex((item) => item === document.activeElement);
  }

  function close(returnFocus: boolean) {
    setOpen(null);
    if (returnFocus) button.current?.focus();
  }

  function choose(item: Item) {
    if (item.disabled) return;
    close(true);
    item.onSelect();
  }

  // Each item's place among them all, which the keys move through.
  const places = new Map<Item, number>(flat.map((item, at) => [item, at]));
  function itemButton(item: Item, key: string) {
    const at = places.get(item) ?? 0;
    const lineId = `${menuId}-${at}`;
    const shared = {
      ref: (element: HTMLElement | null) => {
        items.current[at] = element;
      },
      role: item.chosen === undefined ? 'menuitem' : 'menuitemradio',
      'aria-checked': item.chosen,
      tabIndex: -1,
      className: item.destructive ? 'destructive' : undefined,
      'aria-disabled': item.disabled || undefined,
      'aria-labelledby': item.detail ? `${lineId}-label` : undefined,
      'aria-describedby': item.detail ? `${lineId}-detail` : undefined,
      title: item.hint,
    };
    const content = item.detail ? (
      <>
        <span id={`${lineId}-label`}>{item.label}</span>
        <span id={`${lineId}-detail`} className="menu-detail">
          {item.detail}
        </span>
      </>
    ) : (
      item.label
    );
    return item.href === undefined ? (
      <button key={key} {...shared} type="button" onClick={() => choose(item)}>
        {content}
      </button>
    ) : (
      <a key={key} {...shared} href={item.href} onClick={(event) => follow(event, item)}>
        {content}
      </a>
    );
  }

  /** A link's press: the browser's own where the reader asks for another tab or window, or to save the link; else the menu's. */
  function follow(event: MouseEvent, item: Item) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) {
      close(true);
      return;
    }
    event.preventDefault();
    choose(item);
  }

  return (
    <div className={`menu-button ${className ?? ''}`}>
      <button
        ref={button}
        type="button"
        aria-haspopup="menu"
        aria-expanded={open !== null}
        aria-controls={open ? menuId : undefined}
        aria-label={accessibleLabel}
        aria-describedby={describedBy}
        aria-disabled={disabled || undefined}
        title={hint}
        onClick={() => {
          if (!disabled) setOpen(open ? null : 'first');
        }}
        onKeyDown={(event) => {
          if (disabled) return;
          if (event.key === 'ArrowDown') {
            event.preventDefault();
            setOpen('first');
          } else if (event.key === 'ArrowUp') {
            event.preventDefault();
            setOpen('last');
          }
        }}
      >
        {children ?? label}
      </button>
      {open && !disabled && (
        <div
          ref={menu}
          id={menuId}
          role="menu"
          aria-label={accessibleLabel ?? label}
          className="menu"
          onKeyDown={(event) => {
            const at = current();
            if (event.key === 'ArrowDown') {
              event.preventDefault();
              focusItem(at + 1);
            } else if (event.key === 'ArrowUp') {
              event.preventDefault();
              focusItem(at - 1);
            } else if (event.key === 'Home') {
              event.preventDefault();
              focusItem(0);
            } else if (event.key === 'End') {
              event.preventDefault();
              focusItem(flat.length - 1);
            } else if (event.key === 'Escape') {
              event.preventDefault();
              event.stopPropagation();
              close(true);
            } else if (event.key === 'Tab') {
              close(false);
            } else if (event.key === ' ' && event.target instanceof HTMLAnchorElement) {
              // As a button's, which the browser presses for Space.
              event.preventDefault();
              event.target.click();
            } else if (event.key.length === 1 && /\S/.test(event.key)) {
              const letter = event.key.toLocaleLowerCase('en-US');
              for (let step = 1; step <= flat.length; step += 1) {
                const next = (at + step) % flat.length;
                if (flat[next]!.label.toLocaleLowerCase('en-US').startsWith(letter)) {
                  focusItem(next);
                  break;
                }
              }
            }
          }}
        >
          {entries.map((entry, n) =>
            entry.kind === 'item' ? (
              itemButton(entry, `item-${n}`)
            ) : entry.kind === 'separator' ? (
              <div key={`separator-${n}`} role="separator" className="menu-separator" />
            ) : (
              <div key={`group-${n}`} role="group" aria-label={entry.label} className="menu-group">
                <p className="menu-group-label" aria-hidden="true">
                  {entry.label}
                </p>
                {entry.items.map((item, m) => itemButton(item, `group-${n}-${m}`))}
              </div>
            ),
          )}
        </div>
      )}
    </div>
  );
}
