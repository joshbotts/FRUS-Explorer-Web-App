// The Timeline's figure (PLAN's S34d), as the app's `exportChronologyFigure` makes it: the decades' rows drawn again at
// the figure's width, 1,144 points less nothing, inset twelve points on the dark ground, each with its decade's name, its
// strip under its busiest days' marks, and its labels under the strip, and the kit's caption band around them, its title
// and facts above and its caveats, the attribution and the pointer to the CSV below. Drawn here at the app's twice-size
// raster (`AnalyticsFigureExporter.scale`), each strip's day columns squeezed to the strip's width as the app's image is.
import type { SeriesTimelineAnswer, SeriesTimelineFigure } from '../api/seriesMaps';
import { type ChartSpec, figureSpec } from './analyticsRules';
import { figureScale } from './semanticMapFigure';
import {
  dayFraction,
  drawStrip,
  ground,
  labelColumn,
  lineGap,
  markerLane,
  markerLift,
  markerSize,
  rowSpacing,
  rowStripHeight,
  spacing,
  stripHeight,
  stripWidth,
  stripWidthForRows,
  type TimelineDay,
} from './seriesTimelineRules';

/** The figure's inset, and the line of a decade's labels, in points. */
const inset = 12;
const labelLine = 13;

/** Where a decade's strip stands and its line's baseline under it, in points from the figure's top, for its place among
 *  the rows (`SeriesChronologyRows`): the mark's lane, the strip, the space under it and the line. */
export function rowPlace(index: number): { stripTop: number; baseline: number } {
  const top = inset + index * (markerLane + rowStripHeight + lineGap + labelLine + rowSpacing);
  const stripTop = top + markerLane;
  return { stripTop, baseline: stripTop + rowStripHeight + lineGap + 10 };
}

/** The rows' text: the app's white and its dimmer white. */
const text = 'rgb(235, 235, 235)';
const dimText = 'rgb(168, 168, 168)';

/** The rows drawn as one image, a PNG's address. */
export function drawTimelinePlate(answer: SeriesTimelineAnswer, days: readonly (readonly TimelineDay[])[],
                                  colours: readonly (readonly [number, number, number])[], figure: SeriesTimelineFigure): string {
  const canvas = document.createElement('canvas');
  canvas.width = figure.width * figureScale;
  canvas.height = figure.height * figureScale;
  const context = canvas.getContext('2d');
  if (!context) throw new Error('No 2D context.');
  context.scale(figureScale, figureScale);
  const [r, g, b] = ground.map((value) => Math.round(value * 255));
  context.fillStyle = `rgb(${r}, ${g}, ${b})`;
  context.fillRect(0, 0, figure.width, figure.height);
  const width = stripWidthForRows(figure.width - 2 * inset);
  const left = inset + labelColumn + spacing;
  const strip = document.createElement('canvas');
  strip.width = stripWidth;
  strip.height = stripHeight;
  const stripContext = strip.getContext('2d');
  if (!stripContext) throw new Error('No 2D context.');
  const image = stripContext.createImageData(stripWidth, stripHeight);
  context.imageSmoothingEnabled = true;
  context.imageSmoothingQuality = 'medium';
  answer.rows.forEach((row, index) => {
    const { stripTop, baseline } = rowPlace(index);
    context.textBaseline = 'alphabetic';
    context.fillStyle = dimText;
    context.font = '10px system-ui, -apple-system, sans-serif';
    context.textAlign = 'left';
    context.fillText(row.labels.join('  ·  '), left, baseline, width);
    context.fillStyle = text;
    context.font = '500 11px system-ui, -apple-system, sans-serif';
    context.textAlign = 'right';
    context.fillText(row.name, inset + labelColumn, stripTop + rowStripHeight - 4);
    drawStrip(image.data, row, days[index] ?? [], answer.isScoped, colours);
    stripContext.putImageData(image, 0, 0);
    context.drawImage(strip, left, stripTop, width, rowStripHeight);
    context.fillStyle = text;
    for (const day of row.busiestDays) {
      const x = left + dayFraction(day, row) * width;
      const y = stripTop - markerLift;
      context.beginPath();
      context.moveTo(x - markerSize / 2, y - markerSize / 2);
      context.lineTo(x + markerSize / 2, y - markerSize / 2);
      context.lineTo(x, y + markerSize / 2);
      context.closePath();
      context.fill();
    }
  });
  return canvas.toDataURL('image/png');
}

/** The rows as a chart of the figure: one image of the plate's size. */
export function timelineFigureChart(image: string, figure: SeriesTimelineFigure): ChartSpec {
  return {
    width: figure.width,
    height: figure.height,
    layer: [
      {
        data: { values: [{}] },
        mark: { type: 'image', width: figure.width, height: figure.height, align: 'left', baseline: 'top' },
        encoding: { x: { value: 0 }, y: { value: 0 }, url: { value: image } },
      },
    ],
  };
}

/** The whole figure as a PNG: the rows and the kit's caption band. */
export async function renderTimelineFigure(answer: SeriesTimelineAnswer, days: readonly (readonly TimelineDay[])[],
                                           colours: readonly (readonly [number, number, number])[],
                                           figure: SeriesTimelineFigure): Promise<Blob> {
  const image = drawTimelinePlate(answer, days, colours, figure);
  const { renderFigure } = await import('./VegaChart');
  return renderFigure(figureSpec(timelineFigureChart(image, figure), figure.plate, []), 'png', figure.plate);
}
