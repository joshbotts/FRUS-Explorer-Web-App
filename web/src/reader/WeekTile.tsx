// The reader's Meanwhile (PLAN's S42b), the app's Research rail's tile of the name (FRUS-Explorer#2276): Chronology, open on
// a week either side of the document's own days, which the server gives with the document. One with no date keeps the tile,
// dimmed, as the app's does, and says why there is no week to show: as its help and, for a reader with no pointer to rest on
// it, in the reader's notice where it is pressed. Pressed before the document's answer has come, it waits for it, and where
// the index couldn't be read for that answer it asks again.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useNavigate } from '@tanstack/react-router';
import { errorMessage } from '../api/client';
import { documentQuery } from '../api/endpoints';
import type { DocumentWeek } from '../api/types';
import { copy } from '../copy';
import { useNotePage } from '../shell/notePage';

const words = copy.chronology.tile;

/** The week as Chronology's address names it, or none. */
function range(week: DocumentWeek | undefined): { from: string; to: string } | undefined {
  return week?.from !== undefined && week.to !== undefined ? { from: week.from, to: week.to } : undefined;
}

export function WeekTile({ volumeId, documentId, say }: { volumeId: string; documentId: string; /** Shows a line under the toolbar. */ say: (line: string) => void }) {
  const client = useQueryClient();
  const navigate = useNavigate();
  const notePage = useNotePage();
  const detail = useQuery(documentQuery(volumeId, documentId));
  const week = range(detail.data?.week);
  const missing = detail.data?.week?.missing;
  const reason = missing ? words[missing] : detail.error ? errorMessage(detail.error) : undefined;

  /** A press where there is nothing to follow: says why, or waits for an answer that could name the week, and then opens it. */
  async function press() {
    if (missing && missing !== 'unread') {
      say(`${words[missing]}.`);
      return;
    }
    const onPage = notePage();
    const query = documentQuery(volumeId, documentId);
    const answer = await client.fetchQuery(missing ? { ...query, staleTime: 0 } : query).catch((error: unknown) => errorMessage(error));
    // One who has gone on, to the next document or anywhere else, is left there, and told nothing of this one.
    if (!onPage()) return;
    if (typeof answer === 'string') {
      say(answer);
      return;
    }
    const found = range(answer.week);
    if (found) void navigate({ to: '/chronology', search: found });
    else if (answer.week?.missing) say(`${words[answer.week.missing]}.`);
  }

  // One link whether or not it leads anywhere, so that the keyboard keeps its place on it as the answer comes. With no
  // address it is no stop of the browser's own, and Enter doesn't press it.
  return (
    <Link
      to="/chronology"
      search={week ?? {}}
      disabled={!week}
      tabIndex={week ? undefined : 0}
      data-loading={week || reason ? undefined : 'true'}
      title={reason ?? words.help}
      onClick={() => {
        if (!week) void press();
      }}
      onKeyDown={(event) => {
        if (!week && event.key === 'Enter') void press();
      }}
    >
      {words.label}
    </Link>
  );
}
