// What a page open on a volume says once the volume has been removed (PLAN's S42b): one an admin had added from a file, since
// those of the published catalogue are always listed. It is the app's `VolumeRemovedCopy`, on the volume's page and its
// sections' as there, and on the web's page for its graph. The server keeps no record of such a volume, so a page that opens
// after it has gone says only that there is none.
import { useEffect } from 'react';
import { ApiError } from '../api/client';
import { copy } from '../copy';
import { focusIsLost } from '../shell/focus';

/** Whether the page has shown its volume and is told now that the server has none. */
export function volumeRemoved(query: { data: unknown; error: unknown }): boolean {
  return query.data !== undefined && query.error instanceof ApiError && query.error.code === 'VOLUME_NOT_FOUND';
}

/** In place of what the page showed of the volume, under its name. */
export function VolumeRemoved() {
  // What it takes the place of can have had the keyboard's focus.
  useEffect(() => {
    if (focusIsLost()) document.querySelector<HTMLElement>('main h1')?.focus({ preventScroll: true });
  }, []);
  return (
    <div className="empty" role="alert">
      <h2>{copy.browse.removed}</h2>
      <p>{copy.browse.removedDetail}</p>
    </div>
  );
}
