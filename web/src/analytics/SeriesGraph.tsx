// Series Maps' Cross-References (PLAN's S34e), the app's `SeriesGraphView` (L76, L79, L80, L81, L93, L100): every link the
// editors printed from one document of the series to another, drawn by the map's WebGL2 renderer under the points of
// the series' layout, a footnote's line blue-grey and the text's amber, screened together so that the footnotes brighten
// where they gather; the points coloured by the map's lens, and under its scope the rest ghosted, the links that leave
// it or enter it dimmed and those outside it grey, by the kit's states, from the server. The scope's ten most cited are
// named by labels the kit places on the server for the view at rest (`SeriesGraph.LabelLayout`), from the lines this
// browser measured, clear of the key in the top leading corner, with lines from their documents where they are set
// beside them and a ring on each, carried with the graph while it moves. A click picks the document nearest it, on the
// server, ringed, and its card lists the documents it cites and that cite it, each a click away from its own card,
// under the graph, never over it. A small scope's documents are ringed, and a set chosen is framed, as on the map.
//
// For the keyboard the canvas is one stop, as the map's is: a list box of the most cited, whose Up and Down ring each
// on the graph and whose Enter opens its card; with it focused, Shift and an arrow move the view, + and − zoom it, 0
// fits it, and Escape closes the card. The canvas, the labels and the rings are hidden from screen readers: the list
// box, named as the app's accessibility list names each document, and the table are their graph.
import { type UseQueryResult, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link } from '@tanstack/react-router';
import {
  type KeyboardEvent,
  type MouseEvent,
  type PointerEvent,
  type ReactNode,
  type RefObject,
  useEffect,
  useEffectEvent,
  useId,
  useMemo,
  useRef,
  useState,
} from 'react';
import { errorMessage } from '../api/client';
import type { SemanticMapScopeAsk } from '../api/semanticMap';
import {
  type SeriesGraphAnswer,
  type SeriesGraphCard,
  type SeriesGraphLabel,
  type SeriesGraphMeasured,
  type SeriesGraphNamed,
  type SeriesGraphNeighbour,
  type SeriesGraphView,
  seriesGraphCardQuery,
  seriesGraphLabelsQuery,
  seriesGraphPick,
  seriesGraphQuery,
  seriesGraphScopeQuery,
  strongTag,
} from '../api/seriesMaps';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { noteFocus } from '../shell/focus';
import { StepButtons } from '../shell/ViewButtons';
import { Empty } from './CorpusAnalyticsScreen';
import { DataTable } from './PersonAnalyticsScreen';
import type { DrawnView, MapFocus } from './SemanticMap';
import { type MapNotice, NotOnMap } from './SemanticMapCards';
import { SemanticMapRenderer } from './semanticMapRenderer';
import {
  clampCamera,
  doubleClickZoom,
  fitCamera,
  gridPoint,
  magnification,
  type MapCamera,
  type MapView,
  markerDiameter,
  panned,
  pickTolerance,
  type Rgba,
  steppedCamera,
  type ViewSize,
  viewPoint,
  wheelZoom,
  zoomed,
  zoomStep,
  zoomWords,
} from './semanticMapRules';
import {
  carriedLabel,
  cssColour,
  footnoteColour,
  type GraphScope,
  graphScope,
  labelAlignment,
  labelTail,
  linkVertices,
  nameLabel,
  nameTail,
  ringDiameter,
  textColour,
} from './seriesGraphRules';

const words = copy.semanticAnalytics;
const series = copy.seriesMaps;

/** How long the zoom's words wait for the view to settle before the status line says them. */
const statusDelay = 300;
/** How long the view must rest before its labels are asked for. */
const labelDelay = 120;
/** How far a press may move, in CSS pixels, and still be a click rather than a drag. */
const clickSlop = 4;
/** A view no label is laid out for, which a disabled query is keyed by. */
const noView: SeriesGraphView = { x: 0, y: 0, halfExtent: 1, width: 1, height: 1 };
const noMeasure: SeriesGraphMeasured = { rows: [], lines: [], key: [] };

/** The view a drawn frame shows, on the graph's frame as `data-view`: the magnification and the centre on the grid. */
function viewKey(camera: MapCamera, gridExtent: number): string {
  return `${magnification(camera, gridExtent).toFixed(3)} ${Math.round(camera.centre[0])} ${Math.round(camera.centre[1])}`;
}

/**
 * The Cross-References under `scope`, once its answer is the one asked for and, under a scope where the graph is drawn,
 * its ghost and its links' states are the answer's by their tag: the last pair that was stays drawn while the next comes,
 * so that one scope's ghost is never drawn under another's names. Two that disagree are asked again, and drawn as they
 * are if the same two come back, as the Timeline's are (a proxy that rewrites tags).
 */
export function useGraph(scope: SemanticMapScopeAsk, enabled: boolean, drawable: boolean) {
  const graph = useQuery({ ...seriesGraphQuery(scope), enabled });
  const bytes = useQuery({ ...seriesGraphScopeQuery(scope), enabled: enabled && drawable && scope !== undefined });
  const answer = graph.data && !graph.isPlaceholderData ? graph.data : undefined;
  const scopeBytes = bytes.data && !bytes.isPlaceholderData ? bytes.data : undefined;
  const needsBytes = drawable && answer?.isScoped === true;
  const fetched = answer && (!needsBytes ? { answer, bytes: undefined } : scopeBytes ? { answer, bytes: scopeBytes } : undefined);
  const agree = fetched !== undefined && (fetched.bytes?.tag === undefined || fetched.bytes.tag === strongTag(fetched.answer.scopeTag));
  const disagreement = fetched && !agree ? `${fetched.answer.scopeTag} ${fetched.bytes?.tag}` : undefined;
  const [askedAgain, setAskedAgain] = useState<string | undefined>(undefined);
  const { refetch: askAnswer } = graph;
  const { refetch: askBytes } = bytes;
  useEffect(() => {
    if (disagreement === undefined) return;
    let live = true;
    void Promise.all([askAnswer(), askBytes()]).then(() => {
      if (live) setAskedAgain(disagreement);
    });
    return () => {
      live = false;
    };
  }, [disagreement, askAnswer, askBytes]);
  const settled = fetched && (agree || askedAgain === disagreement) ? { answer: fetched.answer, bytes: fetched.bytes, scope } : undefined;
  const [kept, setKept] = useState(settled);
  if (settled && (settled.answer !== kept?.answer || settled.bytes !== kept.bytes)) setKept(settled);
  const shownAnswer = settled?.answer ?? kept?.answer;
  const shownBytes = settled ? settled.bytes : kept?.bytes;
  const decoded = useMemo(() => {
    if (!shownAnswer) return undefined;
    if (!shownBytes) return { ghost: undefined };
    const ghost = graphScope(shownBytes.bytes, shownAnswer.rowCount, shownAnswer.linkCount);
    return ghost ? { ghost } : { failure: series.graph.unreadable };
  }, [shownAnswer, shownBytes]);
  return {
    answer: decoded && !decoded.failure ? shownAnswer : undefined,
    ghost: decoded?.ghost,
    /** The scope the answer drawn was asked under, which its labels and picks are asked under too. */
    scope: (settled ?? kept)?.scope,
    // The scope's bytes are asked for beside the answer, not after it: a refusal of them counts only where the answer
    // is drawn under a scope.
    error: graph.error ?? (needsBytes ? bytes.error : null) ?? (decoded?.failure ? new Error(decoded.failure) : undefined),
    settled: settled !== undefined,
  };
}

export type Graph = ReturnType<typeof useGraph>;

/** The lens the graph's points are coloured by: its slots, a byte a row, and its palette. */
export interface GraphLens {
  id: string;
  slots: Uint8Array;
  palette: readonly Rgba[];
}

/** The lines the graph measured for its labels, which the figure's are laid out from too. */
export type MeasuredLines = SeriesGraphMeasured;

/**
 * The Cross-References as the page shows them: the graph, its line and the card of the document picked under it, its
 * lens's key after them, and beside them the table of the scope's most cited; or, in a browser that cannot draw it, the
 * line and the table with a sentence.
 */
export function SeriesCrossReferences({
  graph,
  points,
  links,
  lens,
  drawable,
  webGL2,
  scopeKey,
  card,
  onCard,
  notice,
  onDismissNotice,
  focus,
  onMove,
  onUnavailable,
  viewRef,
  measuredRef,
  children,
}: {
  graph: Graph;
  points: UseQueryResult<ArrayBuffer>;
  links: UseQueryResult<ArrayBuffer>;
  lens?: GraphLens;
  drawable: boolean;
  webGL2: boolean;
  /** The scope drawn's value, on the frame as `data-scope`. */
  scopeKey: string;
  /** The document chosen, by its card: the page's, which keeps it while another map is shown and takes a link's (S42b). */
  card: SeriesGraphCard | undefined;
  onCard: (card: SeriesGraphCard | undefined) => void;
  /** Why a link's page isn't on the graph. */
  notice?: MapNotice;
  onDismissNotice: () => void;
  focus?: MapFocus;
  onMove: () => void;
  onUnavailable: (reason: string) => void;
  viewRef: RefObject<DrawnView | null>;
  measuredRef: RefObject<MeasuredLines | null>;
  children?: ReactNode;
}) {
  const { answer, ghost } = graph;
  const client = useQueryClient();
  const keysRef = useRef<HTMLDivElement>(null);
  const lineRef = useRef<HTMLParagraphElement>(null);
  const cardHeading = useRef<HTMLHeadingElement>(null);
  const [failure, setFailure] = useState<string | undefined>(undefined);
  const wantsCardFocus = useRef<(() => boolean) | null>(null);
  // Only the latest pick or row lands, and only while the map is shown: a late answer is let go.
  const serial = useRef(0);
  useEffect(
    () => () => {
      serial.current += 1;
    },
    [],
  );

  // A card opened from a row of the last one's, which goes with it, has the focus; for a reader who has gone on while it
  // was read, it opens out of hearing, and is said.
  useEffect(() => {
    const unmoved = wantsCardFocus.current;
    wantsCardFocus.current = null;
    if (!card || !unmoved) return;
    if (unmoved()) cardHeading.current?.focus();
    else announce(copy.said.cardOpen(card.headline));
  }, [card]);

  /** The document nearest a click, under the scope drawn: its card, or none, which clears the card (`selectGraphDocument`). */
  async function pick(grid: [number, number], tolerance: number) {
    const mine = ++serial.current;
    try {
      const found = await seriesGraphPick(grid[0], grid[1], tolerance, graph.scope);
      if (mine !== serial.current) return;
      setFailure(undefined);
      onCard(found);
    } catch (error) {
      if (mine === serial.current) setFailure(errorMessage(error));
    }
  }

  /** A row's card, in or out of the scope (`selectGraphRow`): from the list box, or a row of a card's lists. */
  async function select(row: number, fromCard: boolean) {
    const mine = ++serial.current;
    const unmoved = noteFocus();
    try {
      const found = await client.fetchQuery(seriesGraphCardQuery(row));
      if (mine !== serial.current) return;
      setFailure(undefined);
      wantsCardFocus.current = fromCard ? unmoved : null;
      onCard(found);
      // From the list box, which keeps the focus, it opens out of hearing too.
      if (!fromCard) announce(copy.said.cardOpen(found.headline));
    } catch (error) {
      if (mine === serial.current) setFailure(errorMessage(error));
    }
  }

  function dismiss() {
    serial.current += 1;
    onCard(undefined);
    focusGraph();
  }

  /** The keyboard's place once a card closes: the graph, or where the browser draws none, the line the card stood under. */
  function focusGraph() {
    (keysRef.current ?? lineRef.current)?.focus();
  }

  function escape(): boolean {
    if (!card) return false;
    serial.current += 1;
    onCard(undefined);
    return true;
  }

  if (graph.error) return <Empty failed title={series.unavailable} detail={errorMessage(graph.error)} />;
  if (!answer) {
    return (
      <p className="analytics-loading" role="status">
        {series.pending}
      </p>
    );
  }
  const whole =
    points.data !== undefined &&
    links.data !== undefined &&
    points.data.byteLength === answer.rowCount * 6 &&
    links.data.byteLength === answer.linkCount * 8;
  return (
    <div className="semantic-layout series-graph-layout">
      <div className="semantic-map-column">
        {!drawable ? (
          <p className="semantic-map-unavailable">{webGL2 ? series.graph.failed : series.graph.noWebGL2}</p>
        ) : points.error || links.error ? (
          <Empty failed title={series.unavailable} detail={errorMessage(points.error ?? links.error)} />
        ) : !points.data || !links.data || !lens ? (
          <p className="analytics-loading" role="status">
            {series.pending}
          </p>
        ) : !whole ? (
          <Empty failed title={series.unavailable} detail={series.graph.unreadable} />
        ) : (
          <SeriesGraph
            points={points.data}
            links={links.data}
            answer={answer}
            ghost={ghost}
            lens={lens}
            scope={graph.scope}
            scopeKey={scopeKey}
            selected={card}
            focus={focus}
            keysRef={keysRef}
            viewRef={viewRef}
            measuredRef={measuredRef}
            onMove={onMove}
            onPick={(grid, tolerance) => void pick(grid, tolerance)}
            onSelect={(row) => void select(row, false)}
            onEscape={escape}
            onUnavailable={onUnavailable}
          />
        )}
        {/* The line under the graph (`SeriesMapsExport.graphSummary`). */}
        <p ref={lineRef} tabIndex={-1} className="semantic-map-caveat series-graph-caption">
          {answer.summary}
        </p>
        {failure && (
          <div className="analytics-alert" role="alert">
            {failure}
          </div>
        )}
        {(card || notice) && (
          <div className="semantic-cards">
            {notice && (
              <NotOnMap
                {...notice}
                onDismiss={() => {
                  onDismissNotice();
                  focusGraph();
                }}
              />
            )}
            {card && <GraphCard card={card} headingRef={cardHeading} onDismiss={dismiss} onSelect={(row) => void select(row, true)} />}
          </div>
        )}
        {children}
      </div>
      <div className="semantic-regions">
        <DataTable table={answer.table} />
      </div>
    </div>
  );
}

/** The graph itself: its canvas, its labels and key, its rings, and the keyboard's list box of the most cited. */
export function SeriesGraph({
  points,
  links,
  answer,
  ghost,
  lens,
  scope,
  scopeKey,
  selected,
  focus,
  keysRef,
  viewRef,
  measuredRef,
  onMove,
  onPick,
  onSelect,
  onEscape,
  onUnavailable,
}: {
  /** The server's answers: six bytes a row, and eight a link, the footnotes' first. */
  points: ArrayBuffer;
  links: ArrayBuffer;
  answer: SeriesGraphAnswer;
  /** The scope's mask and the links' states, or none for the whole series. */
  ghost?: GraphScope;
  lens: GraphLens;
  /** The scope the answer was asked under, which the labels are laid out under. */
  scope: SemanticMapScopeAsk;
  scopeKey: string;
  /** The document whose card the page shows, ringed. */
  selected?: { row: number; x: number; y: number };
  focus?: MapFocus;
  keysRef: RefObject<HTMLDivElement | null>;
  viewRef: RefObject<DrawnView | null>;
  measuredRef: RefObject<MeasuredLines | null>;
  onMove: () => void;
  /** A click: the grid point under it and the kit's tolerance for the view. */
  onPick: (grid: [number, number], tolerance: number) => void;
  /** Enter on the list box's document. */
  onSelect: (row: number) => void;
  /** Escape: closes the card, and says whether there was one. */
  onEscape: () => boolean;
  onUnavailable: (reason: string) => void;
}) {
  const gridExtent = answer.gridExtent;
  const helpId = useId();
  const prefix = useId();
  const frame = useRef<HTMLDivElement>(null);
  const canvas = useRef<HTMLCanvasElement>(null);
  const keyBox = useRef<HTMLDivElement>(null);
  const measure = useRef<HTMLDivElement>(null);
  const renderer = useRef<SemanticMapRenderer | null>(null);
  const size = useRef<ViewSize>({ width: 0, height: 0 });
  const latest = useRef<MapCamera>(fitCamera(gridExtent));
  const scheduled = useRef<number | null>(null);
  const sized = useRef(false);
  const pointers = useRef(new Map<number, { x: number; y: number }>());
  const press = useRef<{ x: number; y: number; moved: boolean } | null>(null);
  const vertices = useMemo(() => linkVertices(points, links), [points, links]);
  const drawn = useRef({ lens, ghost, markers: answer.markers, footnoteCount: answer.footnoteCount });
  const [camera, setCamera] = useState<MapCamera>(() => fitCamera(gridExtent));
  const [viewSize, setViewSize] = useState<ViewSize>({ width: 0, height: 0 });
  const [status, setStatus] = useState(() => zoomWords(fitCamera(gridExtent), gridExtent, words.zoom));
  const [settled, setSettled] = useState<SeriesGraphView | undefined>(undefined);
  const [active, setActive] = useState<number | undefined>(undefined);
  const [keysFocused, setKeysFocused] = useState(false);
  const [measured, setMeasured] = useState<SeriesGraphMeasured | undefined>(undefined);

  const drawNow = useEffectEvent(() => {
    const made = renderer.current;
    const view = frame.current;
    if (!made || !view || !sized.current) return;
    const pixelHeight = canvas.current?.height ?? 0;
    const cssHeight = size.current.height;
    const pixelsPerPoint = cssHeight > 0 ? pixelHeight / cssHeight : 1;
    made.draw(latest.current, undefined, markerDiameter * pixelsPerPoint);
    view.dataset.view = viewKey(latest.current, gridExtent);
    viewRef.current = { camera: latest.current, pixelHeight, cssHeight };
  });
  const requestDraw = useEffectEvent(() => {
    if (scheduled.current !== null) return;
    scheduled.current = requestAnimationFrame(() => {
      scheduled.current = null;
      drawNow();
    });
  });
  const unavailable = useEffectEvent((reason: string) => onUnavailable(reason));

  // The renderer, the points and the links uploaded once, and the drawing buffer kept at the frame's size in the
  // screen's own pixels, as the map's is.
  useEffect(() => {
    const element = canvas.current;
    if (!element) return;
    const start = (): boolean => {
      try {
        const now = drawn.current;
        const made = new SemanticMapRenderer(element, now.lens.palette);
        made.setPoints(points);
        made.setLens(now.lens.slots, now.lens.palette);
        made.setLinks(vertices, now.footnoteCount);
        made.setScope(now.ghost?.flags);
        made.setLinkStates(now.ghost?.states);
        made.setMarkers(now.markers);
        renderer.current = made;
        return true;
      } catch (error) {
        renderer.current = null;
        unavailable(error instanceof Error ? error.message : String(error));
        return false;
      }
    };
    if (!start()) return;
    let pixels = { width: 0, height: 0 };
    const fit = () => {
      const made = renderer.current;
      if (!made || pixels.width < 1 || pixels.height < 1) return;
      const shrink = Math.min(1, made.maximumSide / Math.max(pixels.width, pixels.height));
      element.width = Math.max(1, Math.round(pixels.width * shrink));
      element.height = Math.max(1, Math.round(pixels.height * shrink));
      sized.current = true;
      drawNow();
    };
    const observer = new ResizeObserver(([entry]) => {
      if (!entry) return;
      const { width, height } = entry.contentRect;
      size.current = { width, height };
      setViewSize((previous) => (previous.width === width && previous.height === height ? previous : { width, height }));
      const device = entry.devicePixelContentBoxSize?.[0];
      const ratio = window.devicePixelRatio || 1;
      pixels = device
        ? { width: device.inlineSize, height: device.blockSize }
        : { width: Math.round(width * ratio), height: Math.round(height * ratio) };
      fit();
    });
    try {
      observer.observe(element, { box: 'device-pixel-content-box' });
    } catch {
      observer.observe(element);
    }
    const lost = (event: Event) => {
      event.preventDefault();
      renderer.current = null;
    };
    const restored = () => {
      if (start()) fit();
    };
    element.addEventListener('webglcontextlost', lost);
    element.addEventListener('webglcontextrestored', restored);
    return () => {
      observer.disconnect();
      element.removeEventListener('webglcontextlost', lost);
      element.removeEventListener('webglcontextrestored', restored);
      if (scheduled.current !== null) cancelAnimationFrame(scheduled.current);
      scheduled.current = null;
      sized.current = false;
      renderer.current?.dispose();
      renderer.current = null;
    };
  }, [points, vertices]);

  // A new lens, a new scope's ghost and states, or new markers, drawn again; the places stay as they are.
  useEffect(() => {
    drawn.current = { ...drawn.current, lens };
    renderer.current?.setLens(lens.slots, lens.palette);
    requestDraw();
  }, [lens]);
  useEffect(() => {
    drawn.current = { ...drawn.current, ghost };
    renderer.current?.setScope(ghost?.flags);
    renderer.current?.setLinkStates(ghost?.states);
    requestDraw();
  }, [ghost]);
  const markers = answer.markers;
  useEffect(() => {
    drawn.current = { ...drawn.current, markers };
    renderer.current?.setMarkers(markers);
    requestDraw();
  }, [markers]);

  // Each change of the view is drawn, and said once it settles; its labels are asked for once it rests.
  useEffect(() => {
    latest.current = camera;
    requestDraw();
    const timer = window.setTimeout(() => setStatus(zoomWords(camera, gridExtent, words.zoom)), statusDelay);
    return () => window.clearTimeout(timer);
  }, [camera, gridExtent]);
  useEffect(() => {
    if (viewSize.width <= 0 || viewSize.height <= 0) return;
    const timer = window.setTimeout(
      () => setSettled({ x: camera.centre[0], y: camera.centre[1], halfExtent: camera.halfExtent, width: viewSize.width, height: viewSize.height }),
      labelDelay,
    );
    return () => window.clearTimeout(timer);
  }, [camera, viewSize]);

  // The page's focus, a set's frame, brings the camera to it, once a serial.
  const [focusSeen, setFocusSeen] = useState<number | undefined>(undefined);
  if (focus && focus.serial !== focusSeen) {
    setFocusSeen(focus.serial);
    setCamera(clampCamera(focus.camera, gridExtent));
  }

  // The labels' lines and the key's, measured as drawn, in the labels' own type: again whenever a line's size changes,
  // as when the page's font arrives.
  const named = answer.mostCited;
  const rowsKey = named.map((each) => each.row).join(',');
  useEffect(() => {
    const layer = measure.current;
    const key = keyBox.current;
    if (!layer || !key) return;
    const read = () => {
      const size = (element: Element | null | undefined) => {
        const box = element?.getBoundingClientRect();
        return box ? [box.width, box.height] : [0, 0];
      };
      const entries = [...layer.querySelectorAll<HTMLElement>('[data-row]')];
      const next: SeriesGraphMeasured = {
        rows: entries.map((entry) => Number(entry.dataset.row)),
        lines: entries.flatMap((entry) => [...size(entry.querySelector('[data-line="name"]')), ...size(entry.querySelector('[data-line="detail"]'))]),
        key: [...key.querySelectorAll('[data-line]')].flatMap((line) => size(line)),
      };
      measuredRef.current = next;
      setMeasured((previous) =>
        previous &&
        previous.rows.join(',') === next.rows.join(',') &&
        previous.lines.join(',') === next.lines.join(',') &&
        previous.key.join(',') === next.key.join(',')
          ? previous
          : next,
      );
    };
    const observer = new ResizeObserver(read);
    for (const line of [...layer.querySelectorAll('[data-line]'), ...key.querySelectorAll('[data-line]')]) observer.observe(line);
    return () => observer.disconnect();
  }, [rowsKey, measuredRef]);

  // The labels for the view at rest: the kit's layout, for this camera, size and scope, from the lines measured for the
  // answer's documents; the last view's meanwhile.
  const measuredHere = measured && measured.rows.join(',') === rowsKey && measured.key.length === 4 ? measured : undefined;
  const labels = useQuery({
    ...seriesGraphLabelsQuery(settled ?? noView, scope, measuredHere ?? noMeasure),
    enabled: settled !== undefined && measuredHere !== undefined,
  });
  const shown = labels.data;
  const byRow = useMemo(() => new Map(named.map((each) => [each.row, each])), [named]);
  const laidOutHere =
    shown !== undefined &&
    shown.view.halfExtent === camera.halfExtent &&
    shown.view.x === camera.centre[0] &&
    shown.view.y === camera.centre[1] &&
    shown.view.width === viewSize.width &&
    shown.view.height === viewSize.height;
  const drawnLabels = useMemo(() => {
    if (!shown) return [];
    // A label laid out for another answer's documents, as a scope's change leaves them a moment, is not drawn.
    const current = shown.labels.filter((label) => label.rows.length > 0 && label.rows.every((row, at) => byRow.get(row)?.rank === label.ranks[at]));
    if (laidOutHere) return current;
    const laidOut: MapView = {
      camera: { centre: [shown.view.x, shown.view.y], halfExtent: shown.view.halfExtent },
      size: { width: shown.view.width, height: shown.view.height },
    };
    const now: MapView = { camera, size: viewSize };
    return current.map((label) => carriedLabel(label, laidOut, now));
  }, [shown, byRow, laidOutHere, camera, viewSize]);

  // The keyboard's document, kept while the list holds it.
  const activeIndex = Math.max(
    0,
    named.findIndex((each) => each.row === active),
  );
  const activeNamed = keysFocused ? named[activeIndex] : undefined;
  const activeLabelled = activeNamed !== undefined && drawnLabels.some((label) => label.rows.includes(activeNamed.row));

  // The wheel zooms about the pointer, so the page must not scroll under it: a listener that is not passive.
  const moved = useEffectEvent(() => onMove());
  useEffect(() => {
    const view = frame.current;
    if (!view) return;
    const wheel = (event: WheelEvent) => {
      const factor = wheelZoom(event.deltaY, event.deltaMode);
      if (factor === 1) return;
      event.preventDefault();
      const bounds = view.getBoundingClientRect();
      const at = { x: event.clientX - bounds.left, y: event.clientY - bounds.top };
      const current = size.current;
      setCamera((previous) => zoomed(previous, factor, gridExtent, gridPoint(previous, current, at.x, at.y)));
      moved();
    };
    view.addEventListener('wheel', wheel, { passive: false });
    return () => view.removeEventListener('wheel', wheel);
  }, [gridExtent]);

  function zoomBy(factor: number) {
    setCamera((previous) => zoomed(previous, factor, gridExtent));
    onMove();
  }

  function onKeyDown(event: KeyboardEvent<HTMLDivElement>) {
    if (event.altKey || event.ctrlKey || event.metaKey) return;
    const view = size.current;
    let next: ((previous: MapCamera) => MapCamera) | undefined;
    if (event.shiftKey && event.key.startsWith('Arrow')) {
      const direction = ({ ArrowLeft: 'left', ArrowRight: 'right', ArrowUp: 'up', ArrowDown: 'down' } as const)[event.key as 'ArrowLeft'];
      if (!direction) return;
      next = (previous) => steppedCamera(previous, direction, view, gridExtent);
    } else {
      switch (event.key) {
        case 'ArrowDown':
        case 'ArrowUp':
        case 'Home':
        case 'End': {
          event.preventDefault();
          if (named.length === 0) return;
          const to =
            event.key === 'Home' ? 0
            : event.key === 'End' ? named.length - 1
            : event.key === 'ArrowDown' ? Math.min(activeIndex + 1, named.length - 1)
            : Math.max(activeIndex - 1, 0);
          setActive(named[to]?.row);
          return;
        }
        case 'Enter':
        case ' ': {
          event.preventDefault();
          const document = named[activeIndex];
          if (document) {
            setActive(document.row);
            onSelect(document.row);
          }
          return;
        }
        case 'Escape':
          if (onEscape()) event.preventDefault();
          return;
        case '+':
        case '=':
          next = (previous) => zoomed(previous, zoomStep, gridExtent);
          break;
        case '-':
        case '_':
        case '−':
          next = (previous) => zoomed(previous, 1 / zoomStep, gridExtent);
          break;
        case '0':
          next = () => fitCamera(gridExtent);
          break;
        default:
          return;
      }
    }
    event.preventDefault();
    setCamera(next);
    onMove();
  }

  /** Where the pointer is in the frame, in CSS pixels from its top left. */
  function within(event: { clientX: number; clientY: number; currentTarget: HTMLElement }) {
    const bounds = event.currentTarget.getBoundingClientRect();
    return { x: event.clientX - bounds.left, y: event.clientY - bounds.top };
  }

  function onPointerDown(event: PointerEvent<HTMLDivElement>) {
    if (event.pointerType === 'mouse' && (event.button !== 0 || event.ctrlKey)) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    pointers.current.set(event.pointerId, { x: event.clientX, y: event.clientY });
    press.current = pointers.current.size === 1 ? { x: event.clientX, y: event.clientY, moved: false } : null;
  }

  function onPointerMove(event: PointerEvent<HTMLDivElement>) {
    const held = pointers.current;
    const last = held.get(event.pointerId);
    if (!last) return;
    if (event.pointerType === 'mouse' && event.buttons === 0) {
      held.delete(event.pointerId);
      return;
    }
    const started = press.current;
    if (started && Math.hypot(event.clientX - started.x, event.clientY - started.y) > clickSlop) started.moved = true;
    const view = size.current;
    if (held.size === 1) {
      const dx = event.clientX - last.x;
      const dy = event.clientY - last.y;
      held.set(event.pointerId, { x: event.clientX, y: event.clientY });
      if (dx !== 0 || dy !== 0) {
        setCamera((previous) => panned(previous, dx, dy, view, gridExtent));
        onMove();
      }
      return;
    }
    // Two fingers: the zoom is the change in their distance, about the point between them.
    if (started) started.moved = true;
    const other = [...held.entries()].find(([id]) => id !== event.pointerId)?.[1];
    if (!other) return;
    const before = Math.hypot(last.x - other.x, last.y - other.y);
    const after = Math.hypot(event.clientX - other.x, event.clientY - other.y);
    held.set(event.pointerId, { x: event.clientX, y: event.clientY });
    if (before < 1 || after < 1) return;
    const bounds = event.currentTarget.getBoundingClientRect();
    const middle = { x: (event.clientX + other.x) / 2 - bounds.left, y: (event.clientY + other.y) / 2 - bounds.top };
    setCamera((previous) => zoomed(previous, after / before, gridExtent, gridPoint(previous, view, middle.x, middle.y)));
    onMove();
  }

  function onPointerEnd(event: PointerEvent<HTMLDivElement>) {
    pointers.current.delete(event.pointerId);
  }

  // A press that did not move is a click, which picks the document nearest it, as the app's tap does.
  function onClick(event: MouseEvent<HTMLDivElement>) {
    const started = press.current;
    press.current = null;
    if (!started || started.moved || event.button !== 0) return;
    const at = within(event);
    const view = size.current;
    onPick(gridPoint(latest.current, view, at.x, at.y), pickTolerance(latest.current, view));
  }

  function onDoubleClick(event: MouseEvent<HTMLDivElement>) {
    const at = within(event);
    const view = size.current;
    setCamera((previous) => zoomed(previous, doubleClickZoom, gridExtent, gridPoint(previous, view, at.x, at.y)));
    onMove();
  }

  const at = (x: number, y: number) => (viewSize.width > 0 ? viewPoint(camera, viewSize, [x, y]) : undefined);
  const selectedAt = selected ? at(selected.x, selected.y) : undefined;
  const activeAt = activeNamed && !activeLabelled && activeNamed.x !== undefined && activeNamed.y !== undefined ? at(activeNamed.x, activeNamed.y) : undefined;
  const ranks = drawnLabels.flatMap((label) => label.ranks).sort((a, b) => a - b);

  return (
    <div className="semantic-map series-graph">
      <div className="semantic-map-controls">
        <div className="semantic-map-buttons" role="group" aria-label={words.controls}>
          <button type="button" onClick={() => zoomBy(zoomStep)}>
            {words.zoomIn}
          </button>
          <button type="button" onClick={() => zoomBy(1 / zoomStep)}>
            {words.zoomOut}
          </button>
          <button
            type="button"
            onClick={() => {
              setCamera(fitCamera(gridExtent));
              onMove();
            }}
          >
            {words.zoomFit}
          </button>
          <StepButtons
            onStep={(step) => {
              setCamera((previous) => steppedCamera(previous, step, size.current, gridExtent));
              onMove();
            }}
          />
        </div>
        <p className="semantic-map-status" role="status">
          {status}
        </p>
      </div>
      <div
        ref={frame}
        className="semantic-map-frame series-graph-frame"
        data-scope={scopeKey}
        data-lens={lens.id}
        data-links={vertices.length / 4}
        data-ghost={ghost ? 'scoped' : 'whole'}
        data-labels={drawnLabels.length}
        data-ranks={ranks.join(' ')}
        data-names={shown ? (laidOutHere ? 'laid-out' : 'carried') : undefined}
        data-size={viewSize.width > 0 ? `${Math.round(viewSize.width)} ${Math.round(viewSize.height)}` : undefined}
        data-selected={selected?.row}
        data-markers={markers.length > 0 ? markers.length : undefined}
        onPointerDown={onPointerDown}
        onPointerMove={onPointerMove}
        onPointerUp={onPointerEnd}
        onPointerCancel={onPointerEnd}
        onLostPointerCapture={onPointerEnd}
        onClick={onClick}
        onDoubleClick={onDoubleClick}
      >
        <canvas ref={canvas} className="semantic-map-canvas" aria-hidden="true" />
        <GraphLabels labels={drawnLabels} byRow={byRow} size={viewSize} active={activeLabelled ? activeNamed?.row : undefined} />
        {activeAt && <span className="semantic-map-ring" aria-hidden="true" style={{ left: `${activeAt[0]}px`, top: `${activeAt[1]}px` }} />}
        {selectedAt && <span className="semantic-map-marker" aria-hidden="true" style={{ left: `${selectedAt[0]}px`, top: `${selectedAt[1]}px` }} />}
        {/* The key, over the graph's top leading corner, which the labels keep clear of (`SeriesGraphKey`, L100). */}
        <div ref={keyBox} className="series-graph-key">
          <span className="series-graph-key-entry">
            <span className="series-graph-swatch" aria-hidden="true" style={{ background: cssColour(footnoteColour) }} />
            <span data-line="footnote">{series.graph.key.footnote}</span>
          </span>
          <span className="series-graph-key-entry">
            <span className="series-graph-swatch" aria-hidden="true" style={{ background: cssColour(textColour) }} />
            <span data-line="text">{series.graph.key.text}</span>
          </span>
        </div>
        {/* Each named document's two lines, measured as a label draws them (`SeriesGraphLabels.measure`). */}
        <div ref={measure} className="series-graph-measure" aria-hidden="true">
          {named.map((each) => (
            <div key={each.row} data-row={each.row}>
              <span data-line="name" className="series-graph-name-measure">
                {nameLabel(each.topic, each.tag)}
              </span>
              <span data-line="detail" className="series-graph-detail-measure">
                {each.detail}
              </span>
            </div>
          ))}
        </div>
        <div
          ref={keysRef}
          role="listbox"
          tabIndex={0}
          className="semantic-map-keys"
          aria-label={series.graph.name}
          aria-describedby={helpId}
          aria-activedescendant={named.length > 0 ? `${prefix}-${activeIndex}` : undefined}
          onKeyDown={onKeyDown}
          onFocus={() => {
            setKeysFocused(true);
            if (active === undefined && named[0]) setActive(named[0].row);
          }}
          onBlur={() => setKeysFocused(false)}
        >
          {named.map((each, index) => (
            <div key={each.row} role="option" id={`${prefix}-${index}`} aria-selected={selected?.row === each.row} className="semantic-map-option">
              {each.name}. {each.citedBy}
            </div>
          ))}
        </div>
      </div>
      <p id={helpId} className="semantic-map-help">
        {series.graph.help}
      </p>
    </div>
  );
}

/**
 * The graph's labels as one layer (`SeriesGraphLabelLayer`): the lines from each named document to its label where it
 * is set beside them, a ring on each, and the labels, each document's name, its topic cut at its end where the label is
 * too narrow and its tag never, over its id and how many documents cite it, against the side its lines meet.
 */
function GraphLabels({
  labels,
  byRow,
  size,
  active,
}: {
  labels: SeriesGraphLabel[];
  byRow: ReadonlyMap<number, SeriesGraphNamed>;
  size: ViewSize;
  /** The keyboard's document, where a label names it. */
  active?: number;
}) {
  return (
    <div className="series-graph-labels" aria-hidden="true">
      <svg className="series-graph-leaders" width={size.width} height={size.height}>
        {labels.flatMap((label) =>
          label.leaderEnd
            ? label.anchors.map((anchor, at) => (
                <line key={`${label.rows[0]}-${at}`} x1={anchor[0]} y1={anchor[1]} x2={label.leaderEnd?.[0]} y2={label.leaderEnd?.[1]} />
              ))
            : [],
        )}
        {labels.flatMap((label) =>
          label.anchors.map((anchor, at) => <circle key={`${label.rows[0]}-${at}`} cx={anchor[0]} cy={anchor[1]} r={ringDiameter / 2 - 0.6} />),
        )}
      </svg>
      {labels.map((label) => (
        <div
          key={label.rows[0]}
          className={`series-graph-label is-${labelAlignment(label)}`}
          data-ranks={label.ranks.join(' ')}
          style={{ left: `${label.frame.x}px`, top: `${label.frame.y}px`, width: `${label.frame.width}px`, height: `${label.frame.height}px` }}
        >
          {label.rows.map((row) => {
            const document = byRow.get(row);
            if (!document) return null;
            return (
              <div key={row} className={row === active ? 'series-graph-entry is-active' : 'series-graph-entry'}>
                <span className="series-graph-name">
                  {document.topic !== '' && <span className="series-graph-topic">{document.topic}</span>}
                  <span className="series-graph-tail">{nameTail(document.topic, document.tag)}</span>
                </span>
                <span className="series-graph-detail">{document.detail}</span>
              </div>
            );
          })}
        </div>
      ))}
    </div>
  );
}

/**
 * A document's card on the graph (`SeriesDocumentCard`, L79, L93, L100): its headline with Dismiss, its volume and id,
 * Open Document where the server serves its volume and its own Cross-Reference Graph, the note for a volume the server
 * does not serve, and the documents it cites and that cite it, each marked with its link's colour and a click from its
 * own card.
 */
function GraphCard({
  card,
  headingRef,
  onDismiss,
  onSelect,
}: {
  card: SeriesGraphCard;
  headingRef: RefObject<HTMLHeadingElement | null>;
  onDismiss: () => void;
  onSelect: (row: number) => void;
}) {
  const heading = useId();
  const cardWords = series.graph.card;
  return (
    <section className="semantic-card series-graph-card" aria-labelledby={heading} data-row={card.row}>
      <div className="semantic-card-head">
        <h2 id={heading} ref={headingRef} tabIndex={-1}>
          {card.headline}
        </h2>
        <button type="button" className="semantic-card-dismiss" aria-label={cardWords.dismiss} onClick={onDismiss}>
          ×
        </button>
      </div>
      <p className="semantic-card-ids">
        {card.volumeId} · {card.documentId}
      </p>
      <div className="semantic-card-actions">
        {card.served && (
          <Link to="/doc/$volumeId/$documentId" params={{ volumeId: card.volumeId, documentId: card.documentId }} className="button">
            {cardWords.open}
          </Link>
        )}
        <Link to="/graph/$volumeId/$documentId" params={{ volumeId: card.volumeId, documentId: card.documentId }} className="button">
          {cardWords.graph}
        </Link>
      </div>
      {!card.served && <p className="semantic-card-absent">{cardWords.notServed}</p>}
      <div className="series-graph-hops">
        <Hop title={card.citesLine} neighbours={card.cites} onSelect={onSelect} />
        <Hop title={card.citedByLine} neighbours={card.citedBy} onSelect={onSelect} />
      </div>
    </section>
  );
}

/** One direction of the first hop: its title, and its documents, each a click away from its card. */
function Hop({ title, neighbours, onSelect }: { title: string; neighbours: SeriesGraphNeighbour[]; onSelect: (row: number) => void }) {
  const heading = useId();
  return (
    <>
      <h3 id={heading} className="series-graph-hop">
        {title}
      </h3>
      {neighbours.length > 0 && (
        <ul className="series-graph-neighbours" aria-labelledby={heading}>
          {neighbours.map((neighbour, index) => {
            const tail = labelTail(neighbour.tag, neighbour.documentId);
            const kind = neighbour.kind === 'footnote' ? series.graph.key.footnote : series.graph.key.text;
            return (
              <li key={`${neighbour.row}-${neighbour.kind}-${index}`}>
                <button type="button" className="series-graph-neighbour" aria-label={`${nameLabel(neighbour.topic, tail)}, ${kind}`} onClick={() => onSelect(neighbour.row)}>
                  <span className="series-graph-swatch" aria-hidden="true" style={{ background: cssColour(neighbour.kind === 'footnote' ? footnoteColour : textColour) }} />
                  <span className="series-graph-name">
                    {neighbour.topic !== '' && <span className="series-graph-topic">{neighbour.topic}</span>}
                    <span className="series-graph-tail">{nameTail(neighbour.topic, tail)}</span>
                  </span>
                </button>
              </li>
            );
          })}
        </ul>
      )}
    </>
  );
}

