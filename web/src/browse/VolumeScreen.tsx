// A volume (SPEC, Browse): its title, publication and editors, how many of its documents this
// server indexes, and its sections; or, when neither the index nor the TEI gives its sections, the
// index's reading order. A page link that opened it says why first, with the printed page it was to.
// Once the volume has been removed, as an admin can one they added, it says that alone (S42b).
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { getRouteApi, Link, useLocation } from '@tanstack/react-router';
import type { ReactNode } from 'react';
import { ApiError } from '../api/client';
import { readingOrderQuery, volumeQuery, volumesQuery } from '../api/endpoints';
import type { FollowedPage } from '../api/types';
import { copy } from '../copy';
import { useHeadingReady } from '../shell/headingFocus';
import { plainTitle, useDocumentTitle } from '../shell/useDocumentTitle';
import { Breadcrumb } from './Breadcrumb';
import { SectionTree } from './SectionTree';
import { VolumeAnnotations } from './VolumeAnnotations';
import { VolumeRemoved, volumeRemoved } from './VolumeRemoved';

const route = getRouteApi('/browse/$volumeId');

export function VolumeScreen() {
  const { volumeId } = route.useParams();
  const volume = useQuery(volumeQuery(volumeId));
  const queryClient = useQueryClient();
  const removed = volumeRemoved(volume);
  const data = volume.data;
  // The catalogue, when it has been read, already names the volume.
  const listed = queryClient.getQueryData(volumesQuery.queryKey)?.items.find((item) => item.volumeId === volumeId);
  const title = data?.displayTitle ?? listed?.displayTitle ?? volumeId;
  useDocumentTitle(title);
  useHeadingReady(!volume.isPending || listed !== undefined);
  // Why a page link opened this page, and the page it was to: nothing in the volume, which the index
  // holds, opens the page (the kit's PageLink.unopenedPage), or no document on it can be named
  // without the volume (PageLink.volume). The visit that link made says so, as the app's volume page
  // shows FollowedPageLink, and a later visit, by any other route, does not.
  const followed = useLocation({ select: (location) => location.state.followedPage });

  return (
    <section className="screen browse-volume">
      <Breadcrumb crumbs={[{ label: copy.browse.title }]} current={title} />
      <h1 tabIndex={-1} data-loading={volume.isPending && !listed ? 'true' : undefined}>
        {plainTitle(title)}
      </h1>
      {removed && <VolumeRemoved />}
      {volume.isError && !removed && (
        <p className="error" role="alert">
          {volume.error instanceof ApiError ? volume.error.message : String(volume.error)}
        </p>
      )}
      {data && !removed && (
        <>
          {/* First, as the app puts each first: above the volume's details and contents for a page nothing in it
              opens, and, until the server indexes the volume, for a page it can name no document on. */}
          {followed?.reason === 'unopened' && (
            <FollowedPageNotice followed={followed}>{copy.browse.followedPageUnopened(followed.page)}</FollowedPageNotice>
          )}
          {followed?.reason === 'notIndexed' && followed.page !== undefined && !data.indexed && (
            <FollowedPageNotice followed={followed}>{copy.browse.followedPage(followed.page, data.teiAvailable)}</FollowedPageNotice>
          )}
          <div className="volume-meta">
            {data.publicationDate && <p>{copy.browse.published(data.publicationDate)}</p>}
            {data.editors.length > 0 && <p>{data.editors.join(', ')}</p>}
            {data.generalEditor && <p>{copy.browse.generalEditor(data.generalEditor)}</p>}
            {data.status === 'partiallyPublished' && <p>{copy.browse.partiallyPublished}</p>}
            {data.status === 'planned' && <p>{copy.browse.planned}</p>}
          </div>
          {data.documentCount !== undefined && (
            <p className="count">{copy.browse.documentCoverage(data.indexedDocumentCount ?? 0, data.documentCount)}</p>
          )}
          {!data.teiAvailable && <p className="note">{copy.browse.noTEI}</p>}
          {/* As the app's volume page offers its graph, of a volume the index holds (PLAN's S42d). */}
          {data.indexed && (
            <p>
              <Link to="/graph/$volumeId" params={{ volumeId }}>
                {copy.volumeGraph.connections}
              </Link>
            </p>
          )}
          {/* After the metadata, as the app's volume page puts Editors’ Annotations, before its contents. */}
          <VolumeAnnotations volumeId={volumeId} />
          {data.structure ? (
            <>
              <h2>{copy.browse.sections}</h2>
              <SectionTree volumeId={volumeId} sections={data.structure} />
            </>
          ) : data.indexed ? (
            <ReadingOrder volumeId={volumeId} />
          ) : (
            <p>{copy.browse.noContents}</p>
          )}
        </>
      )}
      {volume.isPending && <p role="status">{copy.browse.loading}</p>}
    </section>
  );
}

/**
 * The line a page link brought, and under it the page on history.state.gov where the server offers it, as the app's
 * FollowedPrintedPageButton does: a page the link names, of a volume the catalogue holds, which this server's copy of
 * the volume prints where the index holds the volume.
 */
function FollowedPageNotice({ followed, children }: { followed: FollowedPage; children: ReactNode }) {
  return (
    <div>
      <p>{children}</p>
      {followed.printedPage && followed.page !== undefined && (
        <p>
          <a href={followed.printedPage} target="_blank" rel="noopener noreferrer">
            {copy.browse.followedPagePrinted(followed.page)}
          </a>
        </p>
      )}
    </div>
  );
}

/** The index's reading order, for a volume whose sections neither the index nor the TEI gives. */
function ReadingOrder({ volumeId }: { volumeId: string }) {
  const order = useQuery(readingOrderQuery(volumeId));
  if (order.isError) {
    return (
      <p className="error" role="alert">
        {order.error instanceof ApiError ? order.error.message : String(order.error)}
      </p>
    );
  }
  if (!order.data) return <p role="status">{copy.browse.loading}</p>;
  return (
    <>
      <h2>{copy.browse.documents(order.data.total)}</h2>
      <ol className="document-list">
        {order.data.items.map((item) => (
          <li key={item.documentId}>
            <Link to="/doc/$volumeId/$documentId" params={{ volumeId, documentId: item.documentId }}>
              {item.displayTitle}
            </Link>
            {item.dateline && <p className="meta">{item.dateline}</p>}
          </li>
        ))}
      </ol>
    </>
  );
}
