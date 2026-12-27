// The cross-reference graph with no document yet (PLAN's S42d), at /graph, which the header's Analytics menu opens: the first
// step of the app's Cross-Reference Graph window (`CrossReferenceGraphWindowView`), a volume picked from those the index
// holds, the newest subseries first. The volume's own page (VolumeGraphScreen.tsx) has the next, its connections or one of
// its documents. The web's own: the list is narrowed by title or volume number, as Browse's is.
import { useQuery } from '@tanstack/react-query';
import { getRouteApi, Link } from '@tanstack/react-router';
import { useId } from 'react';
import { Empty } from '../analytics/CorpusAnalyticsScreen';
import { errorMessage } from '../api/client';
import { readinessQuery, volumesQuery } from '../api/endpoints';
import type { Volume } from '../api/types';
import { matchesFilter } from '../browse/CatalogueScreen';
import { useFilterText } from '../browse/filterText';
import { copy } from '../copy';
import { useDocumentTitle } from '../shell/useDocumentTitle';

const route = getRouteApi('/graph');
const words = copy.volumeGraph;

export interface GraphPickerSearch {
  /** The filter's text, as typed. */
  q?: string;
}

/** The volumes the index holds, the newest subseries first, each subseries in the catalogue's order (`indexedEntries`). */
export function pickedFrom(volumes: readonly Volume[]): Volume[] {
  const year = (volume: Volume) => Number(volume.subseries.slice(0, 4)) || 0;
  return volumes.filter((volume) => volume.indexed).sort((a, b) => year(b) - year(a));
}

export function GraphPicker() {
  const search = route.useSearch();
  const navigate = route.useNavigate();
  const volumes = useQuery(volumesQuery);
  const readiness = useQuery(readinessQuery).data;
  useDocumentTitle(words.title);
  const heading = useId();
  const filter = useId();
  const [text, setText] = useFilterText(search.q, (q) => void navigate({ search: { q }, replace: true }));
  const indexed = pickedFrom(volumes.data?.items ?? []);
  const shown = indexed.filter((volume) => matchesFilter(volume, text));
  return (
    <section className="screen">
      <h1 tabIndex={-1}>{words.title}</h1>
      {volumes.error && indexed.length === 0 ? (
        <Empty failed title={words.volumesError} detail={errorMessage(volumes.error)} />
      ) : !volumes.data || (indexed.length === 0 && volumes.isFetching && readiness?.ready !== false) ? (
        // A list from before the index came has none indexed, and is no answer while it is read again.
        <p role="status">{copy.browse.loading}</p>
      ) : indexed.length === 0 && readiness?.ready === false ? (
        // With no index served yet, the catalogue marks none of its volumes as indexed.
        <Empty title={copy.app.indexNotReady} detail={readiness.detail} />
      ) : indexed.length === 0 ? (
        <Empty title={words.noVolumes} detail={words.noVolumesDetail} />
      ) : (
        <>
          <h2 id={heading}>{words.selectVolume}</h2>
          <div className="catalogue-filters" role="search">
            <label htmlFor={filter}>{copy.browse.filter}</label>
            <input id={filter} type="search" value={text} onChange={(event) => setText(event.target.value)} spellCheck={false} autoCapitalize="off" autoComplete="off" />
          </div>
          <p className="count" role="status">
            {copy.browse.showing(shown.length, indexed.length)}
          </p>
          {shown.length === 0 ? (
            <Empty level={3} title={copy.browse.noMatches} detail={words.noMatches} />
          ) : (
            <ul className="volume-list" aria-labelledby={heading}>
              {shown.map((volume) => (
                <li key={volume.volumeId} className="volume-row">
                  <Link to="/graph/$volumeId" params={{ volumeId: volume.volumeId }}>
                    {volume.displayTitle}
                  </Link>
                  <p className="meta">{volume.volumeId}</p>
                </li>
              ))}
            </ul>
          )}
        </>
      )}
    </section>
  );
}
