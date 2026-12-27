// What the reader may do in the space the page stands in (PLAN's S39c; SPEC, Teams), asked in one way by every screen: in
// one's own space everything, and in a team's what one's role there lets one. Each hook gives the client that the functions
// of api/ take for what an editor or a manager may do (api/roles.ts), or null for a reader who may not, for whom the screen
// draws no control that would ask it: a viewer meets none that the server would refuse. A dialog that changes something is
// handed the client by the screen that opens it. The header says that a viewer views only, and a list that is empty, or a
// line that says how to add to one, is worded for them.
//
// A role changes while a page is open, and the screens follow it (`useSettledRole`), but never under what the reader is
// doing: while a dialog is open, or a field holds words not yet saved, they keep the role it was begun in. The server refuses
// what is then sent, and the page says so there, and the words stay to be copied.
import { useQueryClient } from '@tanstack/react-query';
import { useEffect, useState } from 'react';
import { flushSync } from 'react-dom';
import { pageSpace } from '../api/base';
import { nothingUnderWay } from '../api/changes';
import type { EditorClient, ManagerClient } from '../api/roles';
import type { SpaceRole } from '../api/spaces';
import { focusIsLost, restoreFocus } from './focus';
import { unfinishedHere } from './leaving';
import { useSpace } from './space';
import { writingHere } from './unsaved';

/** The reader's role where the page stands, a manager's in their own space; before a team's is known, the least there is. */
export function useRole(): SpaceRole {
  const team = useSpace();
  return team?.role ?? (pageSpace === null ? 'manager' : 'viewer');
}

/** The client for changing the space's research, or null for a viewer of it. */
export function useEditorClient(): EditorClient | null {
  const client = useQueryClient();
  return useRole() === 'viewer' ? null : (client as EditorClient);
}

/** The client for running the team, its members and its data, or null for one who doesn't manage it. */
export function useManagerClient(): ManagerClient | null {
  const client = useQueryClient();
  return useRole() === 'manager' ? (client as ManagerClient) : null;
}

/** How often a page whose reader's role has changed looks whether it may follow, in milliseconds. */
const looking = 250;

/**
 * The role the screens go by: `role`, once nothing the reader is doing would be taken from under them. What had the focus may
 * go as it changes, a control the reader may use no more, and the page's heading has it then.
 */
export function useSettledRole(role: SpaceRole): SpaceRole {
  const [settled, setSettled] = useState(role);
  useEffect(() => {
    if (settled === role) return;
    const timer = setInterval(() => {
      if (!nothingUnderWay() || unfinishedHere() || writingHere()) return;
      clearInterval(timer);
      const focused = !focusIsLost();
      flushSync(() => setSettled(role));
      if (focused) restoreFocus(() => document.querySelector<HTMLElement>('main h1'), { preventScroll: true });
    }, looking);
    return () => clearInterval(timer);
  }, [role, settled]);
  return settled;
}
