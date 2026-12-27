// Browse's catalogue (SPEC, Browse): every volume of the published catalogue, in its order, narrowed
// by title or volume number, by subseries, and to what this server indexes. The app's arrangements
// (Title, Published, Era, Length) are its own code, and wait for an upstream move into the kit.
import { useQuery } from '@tanstack/react-query';
import { getRouteApi, Link } from '@tanstack/react-router';
import { useId, useRef } from 'react';
import { ApiError } from '../api/client';
import { volumesQuery } from '../api/endpoints';
import type { Volume } from '../api/types';
import { copy } from '../copy';
import { Badge } from '../shell/Badge';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { BrowseAxes } from './BrowseAxes';
import { useFilterText } from './filterText';

const route = getRouteApi('/browse');

export interface CatalogueSearch {
  /** The filter's text, as typed. */
  q?: string;
  subseries?: string;
  /** Only the volumes the index holds. */
  indexed?: true;
}

/** A field's text, the first where it is given twice. */
export function single(value: unknown): string | undefined {
  if (typeof value === 'string') return value;
  if (Array.isArray(value) && typeof value[0] === 'string') return value[0];
  return undefined;
}

/** Every field is returned, undefined when dropped, so the router's raw value cannot stand in for it. */
export function validateCatalogueSearch(raw: Record<string, unknown>): CatalogueSearch {
  const q = single(raw.q);
  const subseries = single(raw.subseries);
  return {
    q: q ? q : undefined,
    subseries: subseries ? subseries : undefined,
    indexed: single(raw.indexed) === 'true' || raw.indexed === true ? true : undefined,
  };
}

/**
 * Whether a volume's title or id holds the filter's text, ignoring case, as the app's filter matches: the
 * title it shows, or the manifest's where that differs (`titleMatchText`, L119).
 */
export function matchesFilter(volume: Pick<Volume, 'titleMatchText' | 'volumeId'>, text: string): boolean {
  const needle = text.trim().toLocaleLowerCase('en-US');
  if (!needle) return true;
  return volume.titleMatchText.toLocaleLowerCase('en-US').includes(needle) || volume.volumeId.toLocaleLowerCase('en-US').includes(needle);
}

/**
 * What the list says when it is empty, by what emptied it, as the app's Browse does (`EmptySubseriesReason`): the
 * checkbox, where the text and the subseries let volumes through and it hides them all; both of those, where a
 * subseries is chosen; and otherwise the text.
 */
export function emptyListDetail(matching: number, subseries: string | undefined): string {
  if (matching > 0) return copy.browse.noneIndexed;
  return subseries === undefined ? copy.browse.noMatchesDetail : copy.browse.noMatchesFilters;
}

export function CatalogueScreen() {
  const search = route.useSearch();
  const navigate = route.useNavigate();
  const volumes = useQuery(volumesQuery);
  useDocumentTitle(copy.browse.title);
  const filterId = useId();
  const indexedOnly = useRef<HTMLInputElement>(null);

  function update(changes: Partial<CatalogueSearch>) {
    void navigate({ search: (previous: CatalogueSearch) => ({ ...previous, ...changes }), replace: true });
  }
  const [text, setText] = useFilterText(search.q, (q) => update({ q }));

  const items = volumes.data?.items ?? [];
  const subseries = [...new Set(items.map((volume) => volume.subseries))];
  const matching = items.filter(
    (volume) => matchesFilter(volume, text) && (search.subseries === undefined || volume.subseries === search.subseries),
  );
  const shown = search.indexed ? matching.filter((volume) => volume.indexed) : matching;

  return (
    <section className="screen browse">
      <h1 tabIndex={-1}>{copy.browse.title}</h1>
      <BrowseAxes current="volumes" />
      <div className="catalogue-filters" role="search">
        <label htmlFor={filterId}>{copy.browse.filter}</label>
        <input
          id={filterId}
          type="search"
          value={text}
          onChange={(event) => setText(event.target.value)}
          spellCheck={false}
          autoCapitalize="off"
          autoComplete="off"
        />
        <label>
          {copy.browse.subseries}{' '}
          <select
            value={search.subseries ?? ''}
            onChange={(event) => update({ subseries: event.target.value || undefined })}
          >
            <option value="">{copy.browse.allSubseries}</option>
            {subseries.map((name) => (
              <option key={name} value={name}>
                {name}
              </option>
            ))}
          </select>
        </label>
        <label>
          <input
            ref={indexedOnly}
            type="checkbox"
            checked={search.indexed === true}
            onChange={(event) => update({ indexed: event.target.checked ? true : undefined })}
          />{' '}
          {copy.browse.indexedOnly}
        </label>
      </div>
      {volumes.isError ? (
        <p className="error" role="alert">
          {volumes.error instanceof ApiError ? volumes.error.message : String(volumes.error)}
        </p>
      ) : (
        <>
          <p className="count" role="status">
            {volumes.data ? copy.browse.showing(shown.length, volumes.data.total) : copy.browse.loading}
          </p>
          {volumes.data && (
            <p className="note">
              {copy.browse.coverage(volumes.data.coverage.indexedVolumes, items.filter((volume) => volume.teiAvailable).length)}
            </p>
          )}
          {volumes.data && shown.length === 0 ? (
            <div className="empty">
              <h2>{copy.browse.noMatches}</h2>
              <p>{emptyListDetail(matching.length, search.subseries)}</p>
              {/* Only where the checkbox alone hides them, as the app offers it. The checkbox takes the focus, since the button goes. */}
              {matching.length > 0 && (
                <button
                  type="button"
                  onClick={() => {
                    indexedOnly.current?.focus();
                    update({ indexed: undefined });
                  }}
                >
                  {copy.browse.showAll}
                </button>
              )}
            </div>
          ) : (
            <ul className="volume-list" aria-label={copy.browse.title}>
              {shown.map((volume) => (
                <li key={volume.volumeId} className="volume-row">
                  <Link to="/browse/$volumeId" params={{ volumeId: volume.volumeId }}>
                    {volume.displayTitle}
                  </Link>
                  <p className="meta">
                    {volume.volumeId}
                    {volume.publicationDate && <> · {volume.publicationDate}</>}
                    {volume.status === 'partiallyPublished' && <Badge>{copy.browse.partial}</Badge>}
                    {volume.status === 'planned' && <Badge>{copy.browse.planned}</Badge>}
                    {volume.indexed && <Badge>{copy.browse.indexed}</Badge>}
                    {volume.teiAvailable && <Badge>{copy.browse.teiHere}</Badge>}
                  </p>
                </li>
              ))}
            </ul>
          )}
        </>
      )}
    </section>
  );
}
