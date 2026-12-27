// A collection's settings as a viewer of a team reads them (PLAN's S39c), where an editor opens Collection settings: what its two
// steps come to, in the sentences their rows say, and the saved search a smart collection follows, or what has become of it. The
// title page, the introduction and the note are in the preview, and a document's own settings in its row.
import { useId } from 'react';
import type { CollectionDetail } from '../api/collections';
import { copy } from '../copy';

const words = copy.collectionSettings;

export function SettingsReading({ detail }: { detail: CollectionDetail }) {
  const headingId = useId();
  const lost = detail.savedSearchName === undefined ? copy.spaces.viewer.smartMissing : detail.savedSearchTagDeleted ? copy.spaces.viewer.smartDeletedTag : null;
  return (
    <section className="settings-reading" aria-labelledby={headingId}>
      <h2 id={headingId}>{words.title}</h2>
      <dl>
        <dt>{words.documents}</dt>
        <dd>{detail.documentsSummary}</dd>
        <dt>{words.apparatus}</dt>
        <dd>{detail.apparatusSummary}</dd>
        {detail.savedSearchId && (
          <>
            <dt>{words.smartHeader}</dt>
            <dd>
              {detail.savedSearchName ?? words.smartMissing}
              {lost && <p className="note">{lost}</p>}
            </dd>
          </>
        )}
      </dl>
    </section>
  );
}
