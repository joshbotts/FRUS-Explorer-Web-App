// The semantic map's cards (PLAN's S28c), the app's (`SemanticMapSpikeView`'s `regionCard` and `selectionCard`) in the
// web's page: a region's card, its name, the kit's headline and era rows, what a region is and the era's caveat, to
// which the web adds the region's documents in the scope, the set the app's card saves, each of which shows its point
// on the map; and a point's card, its headline, its ids, its heading where the server serves it, its region or Between
// regions, and Open Document, or that its volume is not on this server. And the notice for a page a link names that has no
// point on the map, which says what the map has a point for as of the day it was made. Every count, name and row is the
// server's, the kit's.
//
// Since S28e (the map's tools): a region's card saves its region as a working corpus, as the app's does, the keyboard's
// path to a corpus; a point's card offers the axis's two poles, "Axis: from here" and "…to here", with what a slice adds,
// and lists its ten nearest in meaning, each showing its point; the axis's card says what the slice runs between, or the
// pole set so far, each volume by its short citation, with the app's refusals, and goes back to the map; and the lasso's
// card says what a lasso caught, as the app's: its count, its regions, that its membership is the model's, where a corpus
// of it would stop, what the server holds of it, and Save as Working Corpus.
//
// Since S34b a point's card opens its region in Browse, Show Cluster in Browse, as the app's does (L79): the region the
// point's row is placed in, on Browse's Semantic Clusters axis, under the layout its id was minted in; none between
// regions.
import { useInfiniteQuery, useQuery } from '@tanstack/react-query';
import { Link } from '@tanstack/react-router';
import { type Ref, useEffect, useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import type { EditorClient } from '../api/roles';
import {
  type SemanticMapLassoCapture,
  type SemanticMapPoint,
  type SemanticMapScopeAsk,
  type SemanticMapSlice,
  type SemanticMapStrip,
  saveRegionCorpus,
  semanticMapNearestQuery,
  semanticMapRegionPages,
} from '../api/semanticMap';
import type { WorkingCorpus } from '../api/searchSets';
import { copy } from '../copy';
import { insideQuotes } from '../quotes';
import { ProvenanceChip } from '../sources/Chips';
import { announce, useAnswerSaid } from '../shell/announce';
import { focusIsLost, noteFocus } from '../shell/focus';
import { HeldButton } from '../shell/HeldButton';
import { onePeriod } from './semanticMapRules';

const words = copy.semanticAnalytics;

/** A region's card, with its documents in the scope, a page at a time. */
export function RegionCard({
  region,
  opened,
  layout,
  scope,
  scoped,
  editor = null,
  onDismiss,
  onShow,
}: {
  region: number;
  /** Which of the reader's openings it is, each said once; none for a card made again for another scope, or that stays. */
  opened?: number;
  layout: string;
  scope: SemanticMapScopeAsk;
  scoped: boolean;
  /** Who saves the region as a working corpus; null where the server keeps no user data, and for a viewer of a team. */
  editor?: EditorClient | null;
  onDismiss: () => void;
  /** Shows one of its documents' points on the map. */
  onShow: (key: string) => void;
}) {
  const heading = useId();
  const listHeading = useId();
  const list = useRef<HTMLUListElement>(null);
  const card = useInfiniteQuery(semanticMapRegionPages(region, layout, scope));
  // The app's `savedRegionCorpusName` and `regionCaptureTruncation`, each of this region in this scope alone: the card is
  // made again for another.
  const [saved, setSaved] = useState<WorkingCorpus | undefined>(undefined);
  const [saving, setSaving] = useState(false);
  const [saveFailure, setSaveFailure] = useState<string | undefined>(undefined);
  const savedLine = useRef<HTMLParagraphElement>(null);
  async function save(editor: EditorClient) {
    if (saving) return;
    setSaving(true);
    setSaveFailure(undefined);
    try {
      setSaved(await saveRegionCorpus(editor, region, layout, scope));
    } catch (error) {
      setSaveFailure(errorMessage(error));
    } finally {
      setSaving(false);
    }
  }
  // The button gives way to the line that says where the corpus is, which takes the keyboard from it, or is said to a reader
  // who has gone on while it was saved.
  useEffect(() => {
    if (!saved) return;
    if (focusIsLost()) savedLine.current?.focus();
    else announce(insideQuotes(words.regionSave.saved(saved.name)));
  }, [saved]);
  const pages = card.data?.pages ?? [];
  const answer = pages[0]?.id === region ? pages[0] : undefined;
  const documents = pages.flatMap((each) => each.documents);
  useAnswerSaid(String(opened), answer && opened !== undefined ? copy.said.cardOpen(answer.name) : undefined, { fromTheFirst: true });

  // Show More keeps its place while the page comes, and then the keyboard goes on to the first document it added, unless the
  // reader has gone on meanwhile.
  const focusFrom = useRef<{ index: number; unmoved: () => boolean } | undefined>(undefined);
  function more() {
    if (card.isFetchingNextPage) return;
    focusFrom.current = { index: documents.length, unmoved: noteFocus() };
    void card.fetchNextPage();
  }
  useEffect(() => {
    const from = focusFrom.current;
    if (from === undefined || documents.length <= from.index) return;
    focusFrom.current = undefined;
    if (from.unmoved()) list.current?.querySelectorAll<HTMLButtonElement>('button[data-key]')[from.index]?.focus();
  }, [documents.length]);
  return (
    <section className="semantic-card" aria-labelledby={heading}>
      <div className="semantic-card-head">
        <h2 id={heading}>{words.region.title}</h2>
        <button type="button" className="semantic-card-dismiss" aria-label={words.region.dismiss} title={words.region.dismissHelp}
                onClick={onDismiss}>
          ×
        </button>
      </div>
      {card.error && !answer ? (
        <p className="analytics-alert" role="alert">{errorMessage(card.error)}</p>
      ) : !answer ? (
        <p className="analytics-loading" role="status">{words.loading}</p>
      ) : (
        <>
          <p className="semantic-card-name">{answer.name}</p>
          <p className="semantic-card-count">{answer.countSummary}</p>
          <p className="semantic-card-note">{words.region.whatItIs}</p>
          <dl className="semantic-card-eras">
            {answer.eraRows.map((row) => (
              <div key={row.label}>
                <dt>{row.label}</dt>
                <dd>{row.count}</dd>
              </div>
            ))}
          </dl>
          <p className="semantic-card-note">{words.region.eraCaveat}</p>
          {editor && answer.total > 0 && (
            <div className="semantic-card-save">
              {saved ? (
                <p ref={savedLine} tabIndex={-1} className="semantic-card-note">
                  {insideQuotes(words.regionSave.saved(saved.name))}
                </p>
              ) : (
                <button type="button" aria-disabled={saving ? 'true' : undefined} onClick={() => void save(editor)}>
                  {words.regionSave.save}
                </button>
              )}
              {saved?.wasTruncatedAtCapture && saved.totalMatchCountAtCapture !== undefined && answer.stopsIn !== undefined && (
                <p className="semantic-card-absent">
                  {onePeriod(words.regionSave.truncated(saved.documentCount, saved.totalMatchCountAtCapture, answer.stopsIn))}
                </p>
              )}
              {saveFailure && (
                <p className="analytics-alert" role="alert">
                  {saveFailure}
                </p>
              )}
            </div>
          )}
          <h3 id={listHeading}>{scoped ? words.region.documentsInScope : words.region.documents}</h3>
          {answer.total === 0 ? (
            <p className="semantic-card-note">{words.region.none}</p>
          ) : (
            <>
              <p className="semantic-card-note">
                {words.region.shown(documents.length, answer.total)}
                {!card.hasNextPage && answer.kept < answer.total ? ` ${words.region.capped(answer.kept, answer.total)}` : ''}
              </p>
              <ul ref={list} className="semantic-card-documents" aria-labelledby={listHeading}>
                {documents.map((document) => {
                  const key = `${document.volumeId}/${document.documentId}`;
                  return (
                    <li key={key}>
                      <button type="button" className="link-button" data-key={key} onClick={() => onShow(key)}
                              aria-label={words.region.show(document.title ?? document.headline)}>
                        {document.title ?? document.headline}
                      </button>
                      {document.title && <span className="semantic-card-ids">{document.headline}</span>}
                    </li>
                  );
                })}
              </ul>
              {card.error && pages.length > 0 && <p className="analytics-alert" role="alert">{errorMessage(card.error)}</p>}
              {card.hasNextPage && (
                <button type="button" aria-disabled={card.isFetchingNextPage} onClick={more}>
                  {words.region.more}
                </button>
              )}
            </>
          )}
        </>
      )}
    </section>
  );
}

/** The axis's two poles, as a point's card offers them: its volume as either end, the high end once the low end is set. */
export interface PoleControls {
  /** Whether a slice is drawn, which the card's sentence of what a slice adds gives way to. */
  sliced: boolean;
  /** Whether the low end is set, which "…to here" waits for. */
  canSetTo: boolean;
  onFrom: () => void;
  onTo: () => void;
}

/** A point's card: what the reader picked or a link revealed, and what they can do about it. */
export function PointCard({
  point,
  layout,
  headingRef,
  onDismiss,
  poles,
  onShow,
  lens,
}: {
  point: SemanticMapPoint;
  /** The map's layout identity, which a region's id means something in: Browse's address carries it. */
  layout?: string;
  headingRef?: Ref<HTMLHeadingElement>;
  onDismiss: () => void;
  /** The axis's poles, from S28e. */
  poles?: PoleControls;
  /** Shows a neighbour's point on the map; with it, the card lists the point's nearest in meaning. */
  onShow?: (key: string) => void;
  /** What the point's colour says under the lens, for one who cannot tell it by the colour (S36c). */
  lens?: string;
}) {
  const heading = useId();
  return (
    <section className="semantic-card" aria-labelledby={heading}>
      <div className="semantic-card-head">
        <h2 id={heading} ref={headingRef} tabIndex={-1}>{point.headline}</h2>
        <button type="button" className="semantic-card-dismiss" aria-label={words.point.dismiss} onClick={onDismiss}>
          ×
        </button>
      </div>
      <p className="semantic-card-ids">{point.ids}</p>
      {point.title && <p className="semantic-card-title">{point.title}</p>}
      <p className="semantic-card-region">{point.regionName ?? words.point.betweenRegions}</p>
      {lens && <p className="semantic-card-region">{lens}</p>}
      {/* L79: the region is a cluster on Browse's Semantic Clusters axis, which lists its documents. */}
      {point.regionName !== undefined && point.regionId !== undefined && (
        <Link
          to="/browse/clusters/$clusterId"
          params={{ clusterId: String(point.regionId) }}
          search={layout ? { layout } : {}}
          className="button semantic-card-browse"
        >
          {words.point.showInBrowse}
        </Link>
      )}
      {poles && (
        <>
          {!poles.sliced && <p className="semantic-card-note">{words.axis.whatItAdds}</p>}
          <div className="semantic-card-actions">
            <button type="button" onClick={poles.onFrom}>
              {words.axis.from}
            </button>
            <HeldButton type="button" off={!poles.canSetTo} onClick={poles.onTo}>
              {words.axis.to}
            </HeldButton>
          </div>
        </>
      )}
      {onShow && <Nearest key={`${point.volumeId}/${point.documentId}`} point={point} onShow={onShow} />}
      {point.served ? (
        <Link to="/doc/$volumeId/$documentId" params={{ volumeId: point.volumeId, documentId: point.documentId }} className="button">
          {words.point.open}
        </Link>
      ) : (
        <p className="semantic-card-absent">{words.point.notServed}</p>
      )}
    </section>
  );
}

/** Why a page a link names isn't on the map it opens: that it has no point, and what has one, or no day on the Timeline (S42b). */
export interface MapNotice {
  title: string;
  detail: string;
}

/** The notice, until the reader picks a point, a day or a document, or dismisses it. */
export function NotOnMap({ title = words.notOnMap.title, detail, onDismiss }: Partial<MapNotice> & { detail: string; onDismiss: () => void }) {
  const heading = useId();
  return (
    <section className="semantic-card semantic-card-notice" aria-labelledby={heading}>
      <div className="semantic-card-head">
        <h2 id={heading}>{title}</h2>
        <button type="button" className="semantic-card-dismiss" aria-label={words.notOnMap.dismiss} onClick={onDismiss}>
          ×
        </button>
      </div>
      <p className="semantic-card-note">{detail}</p>
    </section>
  );
}

/**
 * A point's ten nearest in meaning (`nearestSection`): the semantic source's, each its heading and the score the app's
 * row prints, a button that shows its point; with the sentence that they come from the volumes this server has indexed;
 * and, for none, why, under the same heading: no volume indexed, or a match file not here. Where neither is so, nothing.
 */
function Nearest({ point, onShow }: { point: SemanticMapPoint; onShow: (key: string) => void }) {
  const heading = useId();
  const nearest = useQuery(semanticMapNearestQuery(`${point.volumeId}/${point.documentId}`));
  const answer = nearest.data;
  if (answer && answer.neighbours.length === 0 && answer.empty === undefined) return null;
  return (
    <div className="semantic-card-nearest">
      {nearest.isPending ? (
        <p className="semantic-card-note" role="status">
          {words.nearest.loading}
        </p>
      ) : nearest.error ? (
        <p className="semantic-card-note" role="alert">
          {words.nearest.failed}
        </p>
      ) : answer && answer.neighbours.length > 0 ? (
        <>
          <h3 id={heading}>{words.nearest.header}</h3>
          <ul className="semantic-card-documents" aria-labelledby={heading}>
            {answer.neighbours.map((neighbour) => {
              const key = `${neighbour.volumeId}/${neighbour.documentId}`;
              return (
                <li key={key}>
                  <button type="button" className="link-button" data-key={key} onClick={() => onShow(key)}>
                    {neighbour.title}
                  </button>
                  <span className="semantic-card-score">{words.nearest.score(neighbour.percent)}</span>
                </li>
              );
            })}
          </ul>
          <p className="semantic-card-note">{words.nearest.fence}</p>
        </>
      ) : (
        // The sentence says "this list", so it stands under the list's name.
        <>
          <h3 id={heading}>{words.nearest.header}</h3>
          <p className="semantic-card-note">{answer?.empty === 'noIndex' ? words.nearest.noIndex : words.nearest.noShard}</p>
        </>
      )}
    </div>
  );
}

/** A slice's years, and its documents with none, as the server gives them. */
type SliceYears = NonNullable<SemanticMapSlice['scale']>;

/** A slice's scale in words: its years, then what its strip holds in the kit's sentence, or its undated volumes' documents. */
function scaleSaid(scale: SliceYears, strip: SemanticMapStrip | undefined): string {
  if (!strip) return scale.hasDatedYears ? words.axis.scale(scale.minYear, scale.maxYear, scale.undatedCount) : words.axis.undatedScale(scale.undatedCount);
  return scale.hasDatedYears ? `${words.axis.scale(scale.minYear, scale.maxYear, 0)} ${strip.sentence}` : strip.sentence;
}

/**
 * The axis's card (`sliceCard`): the two volumes the slice runs between, by their short citations, with the way back to
 * the map; or the one pole set so far, with what the second costs; and a refusal's notice, said when it comes. The
 * slice's scale, drawn over its points, is said here too, for a screen reader, which the canvas and its overlay are
 * hidden from: its years, and what the strip under them holds.
 */
export function AxisCard({
  slice,
  scale,
  strip,
  pole,
  notice,
  laying,
  onClear,
}: {
  /** The slice's two volumes, each by its short citation. */
  slice?: { from: string; to: string };
  /** The slice's years and its undated documents. */
  scale?: SliceYears;
  /** What the strip holds, on a slice of the documents' own dates. */
  strip?: SemanticMapStrip;
  /** The one volume set so far, by its short citation. */
  pole?: string;
  notice?: string;
  /** Whether the slice is being laid out. */
  laying: boolean;
  onClear: () => void;
}) {
  const heading = useId();
  return (
    <section className="semantic-card" aria-labelledby={heading}>
      <div className="semantic-card-head">
        <h2 id={heading}>{words.axis.title}</h2>
        <button type="button" className="semantic-card-dismiss" aria-label={words.axis.clear} onClick={onClear}>
          ×
        </button>
      </div>
      {slice ? (
        <>
          <p className="semantic-card-ids">{words.axis.poles(slice.from, slice.to)}</p>
          {scale && <p className="visually-hidden">{scaleSaid(scale, strip)}</p>}
          <button type="button" onClick={onClear}>
            {words.axis.back}
          </button>
        </>
      ) : (
        pole && (
          <>
            <p className="semantic-card-ids">{pole}</p>
            <p className="semantic-card-note">{words.axis.needsSecondPole}</p>
          </>
        )
      )}
      {/* There before its words, so that a refusal, or the slice's coming, is said when it comes. */}
      <p className={notice ? 'semantic-card-absent' : 'semantic-card-note'} role="status">
        {notice ?? (laying ? words.axis.laying : slice ? onePeriod(words.axis.laid(slice.from, slice.to)) : '')}
      </p>
    </section>
  );
}

/**
 * The lasso's card (`lassoCard`): what it caught, its count or that nothing in the scope is there, the regions it caught
 * most of, that the set is the model's reading (the chip), where a corpus would stop short of it, said before the corpus
 * is made, what the server holds of it, and Save as Working Corpus, where the server keeps user data and the reader may add
 * to the space's.
 */
export function LassoCard({
  capture,
  onSave,
  onDismiss,
}: {
  capture: SemanticMapLassoCapture;
  /** Saves the capture, answering the corpus made; none where the reader saves none. */
  onSave?: () => Promise<WorkingCorpus>;
  onDismiss: () => void;
}) {
  const heading = useId();
  const [saved, setSaved] = useState<WorkingCorpus | undefined>(undefined);
  const [saving, setSaving] = useState(false);
  const [failure, setFailure] = useState<string | undefined>(undefined);
  const savedLine = useRef<HTMLParagraphElement>(null);
  async function save(onSave: () => Promise<WorkingCorpus>) {
    if (saving) return;
    setSaving(true);
    setFailure(undefined);
    try {
      setSaved(await onSave());
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setSaving(false);
    }
  }
  // As a region's card does: the line takes the keyboard from the button, or is said to a reader who has gone on.
  useEffect(() => {
    if (!saved) return;
    if (focusIsLost()) savedLine.current?.focus();
    else announce(words.lasso.saved(saved.name));
  }, [saved]);
  const empty = capture.total === 0;
  return (
    <section className="semantic-card" aria-label={words.lasso.title}>
      <div className="semantic-card-head">
        <h2 id={heading}>{empty ? words.lasso.emptyInScope : words.lasso.documents(capture.total)}</h2>
        <button type="button" className="semantic-card-dismiss" aria-label={words.lasso.dismiss} onClick={onDismiss}>
          ×
        </button>
      </div>
      {capture.regionNames.length > 0 && <p className="semantic-card-region">{capture.regionNames.join(' · ')}</p>}
      {!empty && <ProvenanceChip source="appModel" />}
      {/* What a save would hold, for a reader who may save it. */}
      {onSave && capture.stopsIn !== undefined && (
        <p className="semantic-card-absent">{onePeriod(words.lasso.truncated(capture.kept, capture.total, capture.stopsIn))}</p>
      )}
      {empty ? (
        <p className="semantic-card-note">{words.lasso.emptyInScopeDetail}</p>
      ) : (
        capture.coverage && (
          <p className={capture.coverage.isComplete ? 'semantic-card-note' : 'semantic-card-absent'}>
            {copy.corpora.coverage(capture.coverage.indexedCount, capture.coverage.totalCount)}
          </p>
        )
      )}
      {!empty && onSave && (
        saved ? (
          <p ref={savedLine} tabIndex={-1} className="semantic-card-saved">
            <span aria-hidden="true">✓ </span>
            {words.lasso.saved(saved.name)}
          </p>
        ) : (
          <button type="button" aria-disabled={saving ? 'true' : undefined} onClick={() => void save(onSave)}>
            {words.lasso.save}
          </button>
        )
      )}
      {failure && (
        <p className="analytics-alert" role="alert">
          {failure}
        </p>
      )}
    </section>
  );
}
