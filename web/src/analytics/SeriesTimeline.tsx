// Series Maps' Timeline (PLAN's S34d), the app's `SeriesChronologyView`: the whole series a decade a row, each decade's
// name, its strip, a column a day, drawn on a canvas by the app's raster (seriesTimelineRules.ts) from the kit's counts,
// under the map's lens and scope, with the busiest days marked above it, and under the strip its densest month and
// busiest day; the line under the rows, and the table that holds what the strips draw. A click on a strip picks the
// nearest day with documents, in or out of the scope, as the app's tap does, and its card lists the day's documents, the
// scope's first, each opening in the reader where the server serves it, and opens Chronology around the day; the rows
// scroll as little as shows the day's decade whole, as the app's do. By keyboard each decade is a button, as the app's
// row is one element: Enter shows its busiest day, as the app's accessibility action does; the arrow keys step to the day
// before or after with documents, as the card's buttons do, each press a day, the presses made while a step is on its way
// sent together after it; and Escape closes the card. The day is the page's, which keeps it while another map is shown and
// takes a link's document's (S42b), and the rows open on its decade.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Link } from '@tanstack/react-router';
import { type KeyboardEvent, type MouseEvent, useEffect, useEffectEvent, useId, useMemo, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import type { SemanticMapScopeAsk } from '../api/semanticMap';
import {
  type SeriesDayAnswer,
  type SeriesDayAsk,
  type SeriesDayDocument,
  type SeriesTimelineRow,
  seriesDay,
  seriesDayQuery,
  seriesTimelineCountsQuery,
  seriesTimelineQuery,
  strongTag,
} from '../api/seriesMaps';
import { copy } from '../copy';
import { useReducedMotion } from '../shell/useMediaQuery';
import { Empty } from './CorpusAnalyticsScreen';
import { DataTable } from './PersonAnalyticsScreen';
import { type MapNotice, NotOnMap } from './SemanticMapCards';
import {
  clickedColumn,
  dayFraction,
  decodeCounts,
  drawStrip,
  inDecade,
  scrollToShow,
  stripHeight,
  stripWidth,
  type TimelineDay,
} from './seriesTimelineRules';

const words = copy.seriesMaps;

/** A day, from 1970-01-01, as `yyyy-MM-dd`. */
export function isoDay(day: number): string {
  return new Date(day * 86_400_000).toISOString().slice(0, 10);
}

/**
 * The Timeline under `scope` and `lens`, once both its answer and its counts are the ones asked for, and the counts the
 * answer's own by their tag: the last pair that was stays drawn while the next comes, as the map keeps its last slice,
 * so that a strip never draws one scope's counts under another's labels.
 */
export function useTimeline(scope: SemanticMapScopeAsk, lens: string, enabled: boolean) {
  const timeline = useQuery({ ...seriesTimelineQuery(scope, lens), enabled });
  const counts = useQuery({ ...seriesTimelineCountsQuery(scope, lens), enabled });
  const fetched = timeline.data && counts.data && !timeline.isPlaceholderData && !counts.isPlaceholderData
    ? { answer: timeline.data, counts: counts.data }
    : undefined;
  // Two answers that disagree were counted either side of a change, a set's documents or the volumes served: both are
  // asked again, and drawn once they agree. A proxy that drops the tag leaves nothing to compare, and one that rewrites
  // it gives the same two tags again, which are then drawn as they are.
  const agree = fetched !== undefined && (fetched.counts.tag === undefined || fetched.counts.tag === strongTag(fetched.answer.countsTag));
  const disagreement = fetched && !agree ? `${fetched.answer.countsTag} ${fetched.counts.tag}` : undefined;
  const [askedAgain, setAskedAgain] = useState<string | undefined>(undefined);
  const { refetch: askAnswer } = timeline;
  const { refetch: askCounts } = counts;
  useEffect(() => {
    if (disagreement === undefined) return;
    let live = true;
    void Promise.all([askAnswer(), askCounts()]).then(() => {
      if (live) setAskedAgain(disagreement);
    });
    return () => {
      live = false;
    };
  }, [disagreement, askAnswer, askCounts]);
  const settled = fetched && (agree || askedAgain === disagreement) ? { answer: fetched.answer, bytes: fetched.counts.bytes } : undefined;
  const [kept, setKept] = useState(settled);
  if (settled && (settled.answer !== kept?.answer || settled.bytes !== kept.bytes)) setKept(settled);
  const answer = settled?.answer ?? kept?.answer;
  const bytes = settled?.bytes ?? kept?.bytes;
  const decoded = useMemo(() => {
    if (!answer || !bytes) return undefined;
    try {
      return { days: decodeCounts(bytes, answer.rows.length) };
    } catch (error) {
      return { failure: errorMessage(error) };
    }
  }, [answer, bytes]);
  return {
    answer: decoded?.days ? answer : undefined,
    days: decoded?.days,
    error: timeline.error ?? counts.error ?? (decoded?.failure ? new Error(decoded.failure) : undefined),
    settled: settled !== undefined,
  };
}

export type Timeline = ReturnType<typeof useTimeline>;

/**
 * The Timeline, `timeline` as `useTimeline` reads it under `scope`, coloured by `colours`, the lens's opaque colours, with the
 * day `selected`, and why a link's document has none.
 */
export function SeriesTimeline({ scope, timeline, colours, selected, onSelect, notice, onDismissNotice }: {
  scope: SemanticMapScopeAsk;
  timeline: Timeline;
  colours: readonly (readonly [number, number, number])[] | undefined;
  /** The day chosen, as `yyyy-MM-dd`. */
  selected: string | undefined;
  onSelect: (iso: string | undefined) => void;
  notice?: MapNotice;
  onDismissNotice: () => void;
}) {
  const { answer, days, settled } = timeline;
  const client = useQueryClient();
  const helpId = useId();
  const [failure, setFailure] = useState<string | undefined>(undefined);
  const card = useQuery({ ...seriesDayQuery(scope, selected ?? ''), enabled: selected !== undefined });
  const shown = selected !== undefined ? card.data : undefined;
  const selectedDay = shown?.day;
  const reducedMotion = useReducedMotion();
  // Only the latest click or step lands, and only while the Timeline is shown: a late answer is let go.
  const serial = useRef(0);
  useEffect(
    () => () => {
      serial.current += 1;
    },
    [],
  );
  // The presses made while a step is on its way, forward less back, sent together once it comes, as the app's buttons
  // step once a press; and whether a step is on its way.
  const owed = useRef(0);
  const stepping = useRef(false);
  const frameRef = useRef<HTMLDivElement>(null);
  const rowsRef = useRef<HTMLOListElement>(null);

  // A step can leave the decades in view, and the day it finds would be marked where it is not seen: the rows scroll as
  // little as shows its decade whole, and not at all where it is in view, as after a click; and at once as they are first
  // drawn with a day chosen, a link's or one chosen before another map was shown, so that they open on its decade.
  const showDecade = useEffectEvent((day: number, atOnce: boolean) => {
    const at = answer?.rows.findIndex((row) => inDecade(day, row)) ?? -1;
    const frame = frameRef.current;
    const row = rowsRef.current?.children[at];
    if (!frame || !row) return;
    const top = scrollToShow(row.getBoundingClientRect(), frame.getBoundingClientRect());
    if (top !== 0) frame.scrollBy({ top, behavior: atOnce || reducedMotion ? 'instant' : 'smooth' });
  });
  const drawn = answer !== undefined && days !== undefined && colours !== undefined;
  const opened = useRef(false);
  useEffect(() => {
    if (!drawn) return;
    if (selectedDay !== undefined) showDecade(selectedDay, !opened.current);
    opened.current = true;
  }, [drawn, selectedDay]);

  /** Shows the day a click or a step finds, its answer kept as the card's, or clears the card where none is found. */
  async function find(ask: SeriesDayAsk) {
    const mine = ++serial.current;
    try {
      const found = await seriesDay(scope, ask);
      if (mine !== serial.current) return;
      setFailure(undefined);
      if (found.iso !== undefined) client.setQueryData(seriesDayQuery(scope, found.iso).queryKey, found);
      onSelect(found.iso);
    } catch (error) {
      if (mine === serial.current) setFailure(errorMessage(error));
    }
  }

  function select(iso: string) {
    serial.current += 1;
    setFailure(undefined);
    onSelect(iso);
  }

  function step(forward: boolean) {
    if (selected === undefined) return;
    owed.current += forward ? 1 : -1;
    if (!stepping.current) void walk(selected);
  }

  /** Steps from `from` by the presses owed, and again by those made meanwhile, until none are owed or another choice
   *  (a click, a day, Dismiss) comes after them. */
  async function walk(from: string) {
    stepping.current = true;
    let at = from;
    while (owed.current !== 0) {
      const steps = owed.current;
      owed.current = 0;
      const mine = ++serial.current;
      try {
        const found = await seriesDay(scope, { kind: 'day', iso: at, step: steps > 0 ? 'next' : 'previous', steps: Math.abs(steps) });
        if (mine !== serial.current || found.iso === undefined) break;
        setFailure(undefined);
        client.setQueryData(seriesDayQuery(scope, found.iso).queryKey, found);
        onSelect(found.iso);
        at = found.iso;
      } catch (error) {
        if (mine === serial.current) setFailure(errorMessage(error));
        break;
      }
    }
    owed.current = 0;
    stepping.current = false;
  }

  /**
   * Closes the card, the focus back on its decade's strip, or for a link's day from before the first, on the first; before
   * the card has come, the focus stays on the strip it is on.
   */
  function dismiss() {
    const day = shown?.day;
    serial.current += 1;
    onSelect(undefined);
    setFailure(undefined);
    if (day !== undefined) focusStrip(day);
  }

  function focusStrip(day: number | undefined) {
    const at = day === undefined ? -1 : (answer?.rows.findIndex((row) => inDecade(day, row)) ?? -1);
    rowsRef.current?.children[Math.max(0, at)]?.querySelector('button')?.focus();
  }

  function clicked(event: MouseEvent<HTMLButtonElement>, row: SeriesTimelineRow) {
    // A keyboard's Enter or Space: the decade's busiest day, as the app's accessibility action shows it.
    if (event.detail === 0) {
      const day = row.busiestDays[0];
      if (day !== undefined) select(isoDay(day));
      return;
    }
    const box = event.currentTarget.getBoundingClientRect();
    if (box.width <= 0) return;
    const { column, reach } = clickedColumn(event.clientX - box.left, box.width);
    void find({ kind: 'click', decade: row.decade, column, reach });
  }

  function keyed(event: KeyboardEvent<HTMLButtonElement>) {
    if (event.key === 'ArrowRight' || event.key === 'ArrowLeft') {
      if (selected === undefined) return;
      event.preventDefault();
      step(event.key === 'ArrowRight');
    } else if (event.key === 'Escape' && selected !== undefined) {
      event.preventDefault();
      dismiss();
    }
  }

  // Said when a day is shown, in a region of its own that is there before it, and before the strips, as a link's day may be.
  const saying = (
    <p className="visually-hidden" role="status">
      {drawn && shown?.name && shown.count ? `${shown.name}. ${shown.count}` : ''}
    </p>
  );
  if (timeline.error) return <Empty failed title={words.unavailable} detail={errorMessage(timeline.error)} />;
  if (!answer || !days || !colours) {
    return (
      <>
        {saying}
        <p className="analytics-loading" role="status">
          {words.pending}
        </p>
      </>
    );
  }
  const layout = (
    <div className="semantic-layout series-timeline">
      <div className="series-timeline-column">
        <div ref={frameRef} className="series-timeline-frame" data-drawn={settled ? answer.countsTag : undefined} aria-busy={!settled || undefined}>
          <p id={helpId} className="visually-hidden">
            {words.timeline.help}
          </p>
          <ol ref={rowsRef} className="series-timeline-rows" aria-label={words.timeline.name} aria-describedby={helpId}>
            {answer.rows.map((row, index) => (
              <li key={row.decade} className="series-timeline-row">
                <span className="series-timeline-decade" aria-hidden="true">
                  {row.name}
                </span>
                <button type="button" className="series-timeline-strip" data-decade={row.decade} aria-label={row.accessibilityLabel}
                        onClick={(event) => clicked(event, row)} onKeyDown={keyed}>
                  <Strip row={row} days={days[index] ?? []} isScoped={answer.isScoped} colours={colours} />
                  {row.busiestDays.map((day) => (
                    <span key={day} className="series-timeline-busiest" aria-hidden="true" style={{ left: `${dayFraction(day, row) * 100}%` }} />
                  ))}
                  {selectedDay !== undefined && inDecade(selectedDay, row) && (
                    <span className="series-timeline-selected" aria-hidden="true" style={{ left: `${dayFraction(selectedDay, row) * 100}%` }} />
                  )}
                </button>
                {/* Under its own strip, as its caption: over it, the line read as the strip above's. */}
                <p className="series-timeline-labels" aria-hidden="true">
                  {row.labels.join('  ·  ')}
                </p>
              </li>
            ))}
          </ol>
        </div>
        <p className={answer.placed === 0 ? 'series-timeline-caption is-empty' : 'series-timeline-caption'}>{answer.summary}</p>
      </div>
      <div className="series-timeline-side">
        {failure && (
          <div className="analytics-alert" role="alert">
            <strong>{words.day.failed}</strong> {failure}
          </div>
        )}
        {card.error && selected !== undefined && (
          <div className="analytics-alert" role="alert">
            <strong>{words.day.failed}</strong> {errorMessage(card.error)}
          </div>
        )}
        {notice && (
          <NotOnMap
            {...notice}
            onDismiss={() => {
              onDismissNotice();
              focusStrip(undefined);
            }}
          />
        )}
        {shown && shown.day !== undefined && <DayCard day={shown} onStep={step} onDismiss={dismiss} />}
        <DataTable table={answer.table} />
      </div>
    </div>
  );
  return (
    <>
      {saying}
      {layout}
    </>
  );
}

/** A decade's strip, drawn on its canvas a pixel a day, and drawn again when its counts, the scope or the lens change. */
function Strip({ row, days, isScoped, colours }: {
  row: SeriesTimelineRow;
  days: readonly TimelineDay[];
  isScoped: boolean;
  colours: readonly (readonly [number, number, number])[];
}) {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const canvas = canvasRef.current;
    const context = canvas?.getContext('2d');
    if (!canvas || !context) return;
    const image = context.createImageData(stripWidth, stripHeight);
    drawStrip(image.data, row, days, isScoped, colours);
    context.putImageData(image, 0, 0);
    canvas.dataset.drawn = 'true';
  }, [row, days, isScoped, colours]);
  return <canvas ref={canvasRef} width={stripWidth} height={stripHeight} aria-hidden="true" />;
}

/** The day's card (`SeriesDayCard`): its name, its steps, Dismiss, its count, its documents and Open in Chronology. */
function DayCard({ day, onStep, onDismiss }: { day: SeriesDayAnswer; onStep: (forward: boolean) => void; onDismiss: () => void }) {
  const heading = useId();
  return (
    <section className="semantic-card series-day-card" aria-labelledby={heading}>
      <div className="semantic-card-head">
        <h2 id={heading}>{day.name}</h2>
        <div className="series-day-steps">
          <button type="button" className="semantic-card-dismiss" aria-label={words.day.previous} onClick={() => onStep(false)}>
            ‹
          </button>
          <button type="button" className="semantic-card-dismiss" aria-label={words.day.next} onClick={() => onStep(true)}>
            ›
          </button>
          <button type="button" className="semantic-card-dismiss" aria-label={words.day.dismiss} onClick={onDismiss}>
            ×
          </button>
        </div>
      </div>
      <p className="semantic-card-count">{day.count}</p>
      <ul className="series-day-documents">
        {day.inScope.map((document) => (
          <DocumentRow key={`${document.volumeId}/${document.documentId}`} document={document} />
        ))}
      </ul>
      {day.others.length > 0 && (
        <>
          <h3>{words.day.outside}</h3>
          <ul className="series-day-documents">
            {day.others.map((document) => (
              <DocumentRow key={`${document.volumeId}/${document.documentId}`} document={document} />
            ))}
          </ul>
        </>
      )}
      {day.chronologyFrom && day.chronologyTo && (
        <Link to="/chronology" search={{ from: day.chronologyFrom, to: day.chronologyTo }} className="button">
          {words.day.openChronology}
        </Link>
      )}
      <p className="semantic-card-note">{words.day.chronologyNote}</p>
    </section>
  );
}

/** One of the day's documents (`SeriesCardDocumentRow`): its volume's topic and tag with its id, and Open where the
 *  server serves its volume. */
function DocumentRow({ document }: { document: SeriesDayDocument }) {
  const tail = `${document.tag} · ${document.documentId}`;
  const name = document.topic ? `${document.topic} · ${tail}` : tail;
  return (
    <li>
      <span className="series-day-name" title={document.headline}>
        {name}
      </span>
      {document.served ? (
        <Link to="/doc/$volumeId/$documentId" params={{ volumeId: document.volumeId, documentId: document.documentId }}
              aria-label={`${words.day.open}: ${name}`}>
          {words.day.open}
        </Link>
      ) : (
        <span className="semantic-card-absent">{words.day.notServed}</span>
      )}
    </li>
  );
}
