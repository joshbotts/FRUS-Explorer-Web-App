// The way to a copy of a record, wherever one is drawn (PLAN's S39b): a menu of *Copy to…*, which puts one in another of the
// reader's spaces, and *Send a Copy to…*, which puts one in a teammate's inbox. A team's viewer has it too, since a copy takes
// only what they read and changes nothing where it's taken from. Someone in no team has nowhere to copy to and no one to send to,
// and sees none of it.
import { useQuery } from '@tanstack/react-query';
import { type ReactNode, useId, useState } from 'react';
import { spacesQuery } from '../api/spaces';
import { copy } from '../copy';
import { restoreFocus } from '../shell/focus';
import { MenuButton, type MenuEntry } from '../shell/MenuButton';
import { CopyDialog, type Way } from './CopyDialog';
import { type Copyable, placesFor } from './copyRules';

const words = copy.copies;

/** The two commands for the record `of`, for a menu, none for someone in no team; and the dialog of the one chosen, to be drawn beside it. */
export function useCopying(of: Copyable): { entries: Extract<MenuEntry, { kind: 'item' }>[]; dialog: ReactNode } {
  // The teams as the shell last read them (standing.ts), and never asked for here.
  const { data: teams = [] } = useQuery({ ...spacesQuery, enabled: false });
  const [way, setWay] = useState<Way | null>(null);
  const item = (label: string, chosen: Way) => ({ kind: 'item' as const, label, onSelect: () => setWay(chosen) });
  /** The browser has given the focus back to the menu's button by now, unless that went while the dialog was open. */
  function closed() {
    setWay(null);
    restoreFocus(() => document.querySelector<HTMLElement>('main h1'), { preventScroll: true });
  }
  return {
    entries: teams.length === 0 ? [] : [...(placesFor(teams).length > 0 ? [item(words.copyTo, 'copy')] : []), item(words.sendTo, 'send')],
    dialog: way && <CopyDialog of={of} way={way} teams={teams} onClose={closed} />,
  };
}

/** The menu's own button, for a screen that has no other menu for the record. */
export function CopyMenu({
  of,
  describedBy,
  unsaved = false,
}: {
  of: Copyable;
  /** The id of the record's words, for one with no name to tell its button from the next. */
  describedBy?: string;
  /** Whether something written in the record is still to be saved, which a copy would be without. */
  unsaved?: boolean;
}) {
  const { entries, dialog } = useCopying(of);
  const whyId = useId();
  // Once their last team has gone, what the dialog says of a copy made stays until it's read.
  if (entries.length === 0 && !dialog) return null;
  return (
    <>
      <MenuButton
        className="copy-menu"
        label={words.menu}
        accessibleLabel={of.name === undefined ? undefined : words.menuOf(of.name)}
        describedBy={unsaved ? whyId : describedBy}
        entries={entries}
        disabled={unsaved}
        hint={unsaved ? words.unsaved : undefined}
      >
        {words.menu} <span aria-hidden="true">▾</span>
      </MenuButton>
      {unsaved && (
        <span id={whyId} className="visually-hidden">
          {words.unsaved}
        </span>
      )}
      {dialog}
    </>
  );
}
