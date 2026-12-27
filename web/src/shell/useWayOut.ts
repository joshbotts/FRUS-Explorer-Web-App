// The way from this page to one in another space (PLAN's S39a and S40a), by the header's switcher or by a link to a team's
// record: the browser opens it once what was changed here is saved (leaving.ts). What isn't keeps the page, and a line says so
// for as long as there is any, or until the reader goes to another page of this space. Each way out draws the two lines itself,
// where the reader pressed.
import { useRouter, useRouterState } from '@tanstack/react-router';
import { type MouseEvent, useEffect, useState } from 'react';
import { announce } from './announce';
import { dialogOpen, leaveFor, whenFinished } from './leaving';

/** How long a way out waits for what is under way before it says that it does, in milliseconds. */
const slow = 500;

/**
 * `keptLine` is what is said when the page stays, and names what to choose again to go all the same. `saving` is whether the page
 * has been waiting long enough to say so, and `kept` whether it stayed.
 */
export function useWayOut(keptLine: string) {
  const router = useRouter();
  const pathname = useRouterState({ select: ({ location }) => location.pathname });
  const [saving, setSaving] = useState(false);
  /** The page that stayed, while a line says so. */
  const [keptAt, setKeptAt] = useState<string | null>(null);
  if (keptAt !== null && keptAt !== pathname) setKeptAt(null);
  useEffect(() => (keptAt === null ? undefined : whenFinished(() => setKeptAt(null))), [keptAt]);

  async function open(address: string) {
    setKeptAt(null);
    const saying = setTimeout(() => setSaving(true), slow);
    // Chosen while the line says what isn't saved, it goes without that.
    const left = await leaveFor(address, keptAt !== null);
    clearTimeout(saying);
    setSaving(false);
    if (left) return;
    setKeptAt(router.state.location.pathname);
    // The line, and all else around a dialog, is not read while one is open.
    if (dialogOpen()) announce(keptLine);
  }

  /**
   * A link's press, and whether it is this way out: it is the browser's own where the reader asks for another tab or window, or
   * to save the link.
   */
  function follow(event: MouseEvent, address: string): boolean {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return false;
    event.preventDefault();
    void open(address);
    return true;
  }

  return { open, follow, saving, kept: keptAt !== null };
}
