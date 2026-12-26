// The Cross-References' figure (PLAN's S34e), as the app's `exportGraphFigure` makes it: the graph drawn again by the
// map's renderer into a plate of the app's 1,144 points by 900 at its twice-size raster, through the camera on screen,
// the points and a small scope's markers each the share of the plate they are of the screen, and the links at their
// weights for the raster's density, as the app's offscreen pass weighs them (`pixelsPerUnit(plate:)` of the raster: the
// app draws at twice the raster and doubles the weights it halves, `linkScale`, where the web draws at the raster);
// over it, as the app's `SeriesGraphFigureContent` lays them, the labels the kit placed for the plate on the server,
// clear of the markers at the size drawn here, their lines and rings, and the key in the top leading corner; and the
// kit's caption band around it, its statement naming the ranks the labels name and how much of the graph it shows.
import type { SeriesGraphFigure, SeriesGraphLabel, SeriesGraphNamed } from '../api/seriesMaps';
import { copy } from '../copy';
import { type ChartSpec, figureSpec } from './analyticsRules';
import { figureScale, plateMarkerSize, plateSize } from './semanticMapFigure';
import { SemanticMapRenderer } from './semanticMapRenderer';
import type { MapCamera, Rgba } from './semanticMapRules';
import {
  cssColour,
  entrySpacing,
  footnoteColour,
  type GraphScope,
  keyInset,
  keyLineSpacing,
  keyMargin,
  labelAlignment,
  linkVertices,
  ringDiameter,
  swatchSpacing,
  swatchWidth,
  textColour,
} from './seriesGraphRules';

const words = copy.seriesMaps.graph;

/** A label's line's height, in points, as the screen sets it (`.series-graph-name`). */
const lineHeight = 13;
/** The labels' and the key's type, in points, as the screen sets it. */
const fontSize = 11;

/** What the plate is drawn from: the graph on screen, its lens, its scope's ghost and markers, and the screen's heights. */
export interface GraphPlateDrawing {
  points: ArrayBuffer;
  links: ArrayBuffer;
  footnoteCount: number;
  slots: Uint8Array;
  palette: readonly Rgba[];
  ghost?: GraphScope;
  markers?: readonly number[];
  camera: MapCamera;
  /** The screen's drawing buffer's height, in its pixels, and the view's, in CSS pixels. */
  screenPixelHeight: number;
  screenCssHeight: number;
}

/** The graph drawn into a canvas of the plate's raster, or a throw where the browser cannot draw it. */
export function drawGraphPlate(draw: GraphPlateDrawing, figure: { width: number; height: number }): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = figure.width * figureScale;
  canvas.height = figure.height * figureScale;
  const renderer = new SemanticMapRenderer(canvas, draw.palette);
  try {
    renderer.setPoints(draw.points);
    renderer.setLens(draw.slots, draw.palette);
    renderer.setLinks(linkVertices(draw.points, draw.links), draw.footnoteCount);
    renderer.setScope(draw.ghost?.flags);
    renderer.setLinkStates(draw.ghost?.states);
    renderer.setMarkers(draw.markers);
    renderer.draw(
      draw.camera,
      plateSize(canvas.height, draw.screenPixelHeight),
      plateMarkerSize(canvas.height, draw.screenPixelHeight, draw.screenCssHeight),
    );
    // Copied in the task that drew it, before the browser may clear a buffer it does not keep.
    const plate = document.createElement('canvas');
    plate.width = canvas.width;
    plate.height = canvas.height;
    const context = plate.getContext('2d');
    if (!context) throw new Error('The figure’s canvas could not be made.');
    context.drawImage(canvas, 0, 0);
    return plate;
  } finally {
    renderer.dispose();
    renderer.release();
  }
}

/** The type of a label's line, as the page sets it, at `weight`. */
function font(family: string, weight: number): string {
  return `${weight} ${fontSize}px ${family}`;
}

/** `text` cut at its end, with an ellipsis, to fit `width` as `context` measures it; whole where it fits. */
export function cutToFit(context: Pick<CanvasRenderingContext2D, 'measureText'>, text: string, width: number): string {
  if (context.measureText(text).width <= width) return text;
  let low = 0;
  let high = text.length;
  while (low < high) {
    const middle = Math.ceil((low + high) / 2);
    if (context.measureText(text.slice(0, middle).trimEnd() + '…').width <= width) low = middle;
    else high = middle - 1;
  }
  return low === 0 ? '' : text.slice(0, low).trimEnd() + '…';
}

/** Draws `text` at `x`, its line's top at `y`, in white over the app's two shadows. */
function shadowed(context: CanvasRenderingContext2D, text: string, x: number, y: number) {
  context.fillStyle = '#ffffff';
  for (const [blur, colour] of [
    [5, 'rgba(0, 0, 0, 0.6)'],
    [2, 'rgba(0, 0, 0, 0.9)'],
  ] as const) {
    context.shadowBlur = blur * figureScale;
    context.shadowColor = colour;
    context.fillText(text, x, y + lineHeight / 2);
  }
  context.shadowBlur = 0;
  context.shadowColor = 'transparent';
}

/**
 * The labels over the plate, as `SeriesGraphLabelLayer` draws them: the lines from each named document to its label, a
 * ring on each, and each document's name, its topic cut and its tag whole, over its id and how many cite it, against the
 * side its lines meet; then the key, its box and its two lines, in the top leading corner.
 */
export function drawLabelsAndKey(context: CanvasRenderingContext2D, labels: SeriesGraphLabel[], named: readonly SeriesGraphNamed[], family: string) {
  const byRow = new Map(named.map((each) => [each.row, each]));
  context.save();
  context.scale(figureScale, figureScale);
  context.textBaseline = 'middle';
  // The lines, white at 0.8 over a shadow, then the rings.
  context.lineWidth = 1;
  context.strokeStyle = 'rgba(255, 255, 255, 0.8)';
  context.shadowColor = 'rgba(0, 0, 0, 0.9)';
  context.shadowBlur = 1.5 * figureScale;
  for (const label of labels) {
    const end = label.leaderEnd;
    if (!end) continue;
    for (const anchor of label.anchors) {
      context.beginPath();
      context.moveTo(anchor[0], anchor[1]);
      context.lineTo(end[0], end[1]);
      context.stroke();
    }
  }
  context.lineWidth = 1.2;
  context.strokeStyle = 'rgba(255, 255, 255, 0.9)';
  context.shadowColor = 'rgba(0, 0, 0, 0.8)';
  for (const label of labels) {
    for (const anchor of label.anchors) {
      context.beginPath();
      context.arc(anchor[0], anchor[1], ringDiameter / 2 - 0.6, 0, 2 * Math.PI);
      context.stroke();
    }
  }
  context.shadowBlur = 0;
  context.shadowColor = 'transparent';
  for (const label of labels) {
    const alignment = labelAlignment(label);
    const { x, width } = label.frame;
    let y = label.frame.y;
    const place = (lineWidth: number) => (alignment === 'leading' ? x : alignment === 'trailing' ? x + width - lineWidth : x + (width - lineWidth) / 2);
    for (const row of label.rows) {
      const document = byRow.get(row);
      if (!document) continue;
      context.font = font(family, 500);
      const tail = document.topic === '' ? document.tag : ' · ' + document.tag;
      const tailWidth = context.measureText(tail).width;
      const topic = document.topic === '' ? '' : cutToFit(context, document.topic, Math.max(0, width - tailWidth));
      const name = topic + tail;
      const nameWidth = context.measureText(name).width;
      context.textAlign = 'left';
      shadowed(context, name, place(nameWidth), y);
      y += lineHeight;
      context.font = font(family, 400);
      const detailWidth = context.measureText(document.detail).width;
      shadowed(context, document.detail, place(detailWidth), y);
      y += lineHeight + entrySpacing;
    }
  }
  // The key (`SeriesGraphKey`): its two lines with their swatches, on black at 0.45, in a box rounded at 8.
  context.font = font(family, 400);
  const lines: [readonly [number, number, number], string][] = [
    [footnoteColour, words.key.footnote],
    [textColour, words.key.text],
  ];
  const textWidth = Math.max(...lines.map(([, text]) => context.measureText(text).width));
  const boxWidth = keyInset + swatchWidth + swatchSpacing + textWidth + keyInset;
  const boxHeight = keyInset + 2 * lineHeight + keyLineSpacing + keyInset;
  context.fillStyle = 'rgba(0, 0, 0, 0.45)';
  context.beginPath();
  context.roundRect(keyMargin, keyMargin, boxWidth, boxHeight, 8);
  context.fill();
  lines.forEach(([colour, text], index) => {
    const top = keyMargin + keyInset + index * (lineHeight + keyLineSpacing);
    context.fillStyle = cssColour(colour);
    context.fillRect(keyMargin + keyInset, top + lineHeight / 2 - 1, swatchWidth, 2);
    context.fillStyle = 'rgb(217, 217, 217)';
    context.textAlign = 'left';
    context.fillText(text, keyMargin + keyInset + swatchWidth + swatchSpacing, top + lineHeight / 2);
  });
  context.restore();
}

/** The type the page sets the graph's labels in, which the figure's are drawn in. */
function labelFamily(): string {
  const drawn = document.querySelector('.series-graph-key') ?? document.body;
  return getComputedStyle(drawn).fontFamily || 'sans-serif';
}

/** The whole figure as a PNG: the plate, its labels and key, and the kit's caption band. */
export async function renderGraphFigure(
  draw: GraphPlateDrawing & { figure: SeriesGraphFigure; named: readonly SeriesGraphNamed[] },
): Promise<Blob> {
  const plate = drawGraphPlate(draw, draw.figure);
  const context = plate.getContext('2d');
  if (!context) throw new Error('The figure’s canvas could not be made.');
  drawLabelsAndKey(context, draw.figure.labels, draw.named, labelFamily());
  const image = plate.toDataURL('image/png');
  const { renderFigure } = await import('./VegaChart');
  const chart: ChartSpec = {
    width: draw.figure.width,
    height: draw.figure.height,
    layer: [
      {
        data: { values: [{}] },
        mark: { type: 'image', width: draw.figure.width, height: draw.figure.height, align: 'left', baseline: 'top' },
        encoding: { x: { value: 0 }, y: { value: 0 }, url: { value: image } },
      },
    ],
  };
  return renderFigure(figureSpec(chart, draw.figure.plate, []), 'png', draw.figure.plate);
}
