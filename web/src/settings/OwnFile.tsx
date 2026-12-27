// The link to a file of the reader's own, which the server writes and the browser saves: their notes, their query log, their
// feedback. The browser asks for it, and can't say whose page it is on, as the app's own requests do (S39a's follow-up); so where
// people sign in, the page first asks whether its reader is still the one signed in, and where someone else is, whose file it
// would be, it says so and saves nothing.
import { type MouseEvent, type ReactNode, useState } from 'react';
import { servedPath } from '../api/base';
import { pageReader } from '../api/reader';
import { copy } from '../copy';
import { stillTheReader } from '../shell/leaving';
import { saveFrom } from '../shell/saveFile';

/** Saves what `path` answers as `name`, or as the server names it. */
export function OwnFile({ path, name, children }: { path: string; name?: string | undefined; children: ReactNode }) {
  const [refused, setRefused] = useState(false);
  const address = servedPath(path);

  async function save(event: MouseEvent) {
    // A right click opens the browser's own menu; the middle button follows the link, as a click does.
    if (event.button > 1 || pageReader() === null) return;
    event.preventDefault();
    setRefused(false);
    if (await stillTheReader()) saveFrom(address, name ?? '');
    else setRefused(true);
  }

  return (
    <>
      <a className="button" href={address} download={name ?? true} onClick={(event) => void save(event)} onAuxClick={(event) => void save(event)}>
        {children}
      </a>
      {refused && (
        <span className="error" role="alert">
          {copy.whosePage.refused}
        </span>
      )}
    </>
  );
}
