// Archival Neighbors (PLAN's S22d), at /archival-neighbors: the app's `ArchivalNeighborsSheet`, the documents
// drawn from the same archival source as a document, a volume's Sources row, a collection or a central-file
// class. The title over the kit's line naming the source; the picker, This volume, This subseries where the
// volume's subseries has another volume, and All volumes, offered where the list is anchored on a volume, and
// set to All volumes for a document and to This volume for a Sources row; then the list, at most thirty rows,
// each the document's head or id, its volume and dateline, and the line for more than it shows; or, for an empty one,
// why it is empty. The query, the order, the cut and the lines are the kit's, on the server. The web's own: the scope is
// in the address, the way back, and the line for a search that did not answer. From PLAN's S30d, under the list, the app's
// one honest option over the documents shown: Add the N documents shown to an Archives Visit…, which opens the plan picker
// over them with the source alone, a neighbor being a document that shares an archival source, on a server that keeps user
// data.
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { getRouteApi, Link, useCanGoBack, useRouter } from '@tanstack/react-router';
import { useEffect, useId, useRef, useState } from 'react';
import { ApiError, errorMessage } from '../api/client';
import { archivalNeighboursQuery, type NeighbourScope, type NeighboursRequest } from '../api/sources';
import { meQuery } from '../api/userData';
import { counted } from '../browse/annotationRules';
import { copy } from '../copy';
import { isPreparingIndex } from '../noIndex';
import { PlanPicker, type PlanPickerRequest } from '../visits/PlanPicker';
import { useAnswerSaid } from '../shell/announce';
import { handBack } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { useEditorClient } from '../shell/role';
import { plainTitle, useDocumentTitle } from '../shell/useDocumentTitle';

const route = getRouteApi('/archival-neighbors');
const words = copy.archivalNeighbors;

export type NeighboursSearch = NeighboursRequest;

export function NeighboursScreen() {
  const request = route.useSearch();
  const navigate = route.useNavigate();
  const router = useRouter();
  const canGoBack = useCanGoBack();
  const scopeName = useId();
  // The list on show stays while another scope's is asked for, so the picker keeps its place and its focus.
  const neighbours = useQuery({ ...archivalNeighboursQuery(request), placeholderData: keepPreviousData });
  useDocumentTitle(words.title);
  useHeadingReady(!neighbours.isPending);
  const code = neighbours.error instanceof ApiError ? neighbours.error.code : undefined;
  const preparing = isPreparingIndex(neighbours.error);
  // An address an update to the authority left behind, as a collection's own page leads on from one (S38a).
  const successor = neighbours.error instanceof ApiError ? neighbours.error.problem?.successor : undefined;
  // A scope these neighbours are not offered, such as an address kept from another time, goes to their default, so
  // the picker comes back rather than leaving the page with no way to choose.
  useEffect(() => {
    if (code === 'SCOPE_NOT_OFFERED') {
      void navigate({ search: (previous: NeighboursSearch) => ({ ...previous, scope: undefined }), replace: true });
    }
  }, [code, navigate]);
  const data = neighbours.data;
  const scope: NeighbourScope = request.scope ?? data?.scope ?? 'all';
  // Why the list is empty: the server's sentence, but for a search that did not answer, which is this page's to say.
  const whyEmpty = data?.emptyMessage ?? words.failed;
  // The scope asked for: the server's own, where none is, comes with its answer. A search that did not answer found
  // nothing out, so it is said in place of the list's heading.
  useAnswerSaid(
    request.scope ?? '',
    !data || neighbours.isPlaceholderData
      ? undefined
      : data.documents.length > 0
        ? copy.said.listUpdated
        : data.whyEmpty === 'failed'
          ? whyEmpty
          : words.empty,
  );
  const me = useQuery(meQuery);
  const permitted = useEditorClient();
  const editor = me.data?.userData === true ? permitted : null;
  const [planning, setPlanning] = useState<PlanPickerRequest | null>(null);
  const addButton = useRef<HTMLButtonElement>(null);

  return (
    <div className="neighbours">
      <p className="back">
        {request.volumeId && request.documentId ? (
          <Link to="/sources/$volumeId/$documentId" params={{ volumeId: request.volumeId, documentId: request.documentId }}>
            <span aria-hidden="true">← </span>
            {words.backToSources}
          </Link>
        ) : request.collection ? (
          <Link to="/archival-collection" search={{ id: request.collection }}>
            <span aria-hidden="true">← </span>
            {words.backToCollection}
          </Link>
        ) : canGoBack ? (
          <button type="button" className="link-button" onClick={() => router.history.back()}>
            <span aria-hidden="true">← </span>
            {words.back}
          </button>
        ) : null}
      </p>
      <h1 tabIndex={-1} data-loading={neighbours.isPending ? 'true' : undefined}>
        {words.title}
      </h1>
      {data?.basis && <p className="neighbours-basis">{data.basis}</p>}
      {data && data.scopes.length > 1 && (
        <fieldset className="pane-picker">
          <legend className="visually-hidden">{words.scope}</legend>
          {data.scopes.map((each) => (
            <label key={each}>
              <input
                type="radio"
                name={scopeName}
                checked={scope === each}
                onChange={() => void navigate({ search: (previous: NeighboursSearch) => ({ ...previous, scope: each }), replace: true })}
              />
              <span>{words.scopes[each]}</span>
            </label>
          ))}
        </fieldset>
      )}
      <p className="note" role="status">
        {preparing ? words.preparing : neighbours.isFetching ? words.loading : ''}
      </p>
      {successor && request.collection && (
        <>
          <p>{copy.archivalCollection.moved}</p>
          <p>
            {/* The page's path stays and this link goes, so the focus is asked for at the heading. */}
            <Link to="/archival-neighbors" search={{ ...request, collection: successor.id }} state={{ opensAnew: true }}>
              {successor.name}
            </Link>
          </p>
        </>
      )}
      {neighbours.isError && !preparing && !(successor && request.collection) && (
        <p className="error" role="alert">
          {errorMessage(neighbours.error)}
        </p>
      )}
      {data && (
        <div aria-busy={neighbours.isPlaceholderData}>
          {data.documents.length === 0 ? (
            <div className="neighbours-empty">
              <h2>{words.empty}</h2>
              <p>{whyEmpty}</p>
            </div>
          ) : (
            <>
              <ol className="neighbours-list">
                {data.documents.map((document) => (
                  <li key={`${document.volumeId}/${document.documentId}`}>
                    <Link to="/doc/$volumeId/$documentId" params={{ volumeId: document.volumeId, documentId: document.documentId }}>
                      {plainTitle(document.title)}
                    </Link>
                    <p className="se-dates">
                      {document.volumeId}
                      {document.dateline && (
                        <>
                          <span aria-hidden="true"> · </span>
                          {document.dateline}
                        </>
                      )}
                    </p>
                  </li>
                ))}
              </ol>
              {data.notShown && <p className="note">{data.notShown}</p>}
              {editor && (
                <button
                  ref={addButton}
                  type="button"
                  className="link-button neighbours-add-visit"
                  onClick={() =>
                    setPlanning({
                      documents: data.documents.map((document) => ({ volumeId: document.volumeId, documentId: document.documentId })),
                      includeSource: true,
                      includeExternalRefs: false,
                      basis: copy.visits.basisNeighbors(data.documents.length),
                    })
                  }
                >
                  {counted(data.documents.length, words.addToVisitOne, words.addToVisitMany)}
                </button>
              )}
            </>
          )}
        </div>
      )}
      {planning && editor && (
        <PlanPicker
          editor={editor}
          request={planning}
          onClose={() => {
            setPlanning(null);
            handBack(() => addButton.current);
          }}
        />
      )}
    </div>
  );
}
