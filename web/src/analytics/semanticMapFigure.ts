// The semantic map's figure (PLAN's S28e), as the app's `exportMapFigure` makes it and the analytics' figures are drawn
// here (`figureSpec`, `renderFigure`): the points drawn again, by the map's own renderer, into a plate of the app's
// rectangle at its twice-size raster (`AnalyticsFigureExporter.scale`), through the camera on screen, with the lens's
// colours and the scope's ghost, each point the share of the plate's height it is of the screen's, as the app's
// offscreen pass sizes it (`renderOffscreen`); the regions' names over it, laid out by the kit for the plate on the
// server, none on a slice; a small scope's markers over the points, each the share of the plate it is of the screen, as
// the app's export scales them (L81); and the kit's caption band around it, its title and facts above and its caveats,
// the sentence that the markers are drawn larger among them, the attribution and the pointer to the CSV below. The plate is the app's dark map inset in the light figure, as the app's
// is. The app draws its plate at twice the raster and halves it, for its edges; the web draws it at the raster.
import type { SemanticMapFigure } from '../api/semanticMap';
import { type ChartSpec, figureSpec } from './analyticsRules';
import { SemanticMapRenderer } from './semanticMapRenderer';
import { type MapCamera, markerDiameter, pointSize, type Rgba } from './semanticMapRules';

/** The figure's raster scale: a plate of 1,144 points is drawn 2,288 pixels wide (`AnalyticsFigureExporter.scale`). */
export const figureScale = 2;

/** The plate as a chart of the figure: the drawn points as one image, and the names over them in the app's white. */
export function mapFigureChart(image: string, figure: SemanticMapFigure): ChartSpec {
  const place = {
    x: { field: 'x', type: 'quantitative', scale: null, axis: null },
    y: { field: 'y', type: 'quantitative', scale: null, axis: null },
    text: { field: 'text', type: 'nominal' },
  };
  const layers: ChartSpec[] = [
    {
      data: { values: [{}] },
      mark: { type: 'image', width: figure.width, height: figure.height, align: 'left', baseline: 'top' },
      encoding: { x: { value: 0 }, y: { value: 0 }, url: { value: image } },
    },
  ];
  if (figure.labels.length > 0) {
    // The app's two shadows, as a dark halo under the white names.
    layers.push(
      {
        data: { values: figure.labels },
        mark: { type: 'text', fontSize: 11, fontWeight: 500, color: '#000000', stroke: '#000000', strokeWidth: 3, opacity: 0.7 },
        encoding: place,
      },
      {
        data: { values: figure.labels },
        mark: { type: 'text', fontSize: 11, fontWeight: 500, color: '#ffffff' },
        encoding: place,
      },
    );
  }
  return { width: figure.width, height: figure.height, layer: layers };
}

/** What the plate is drawn from: the view on screen, its lens, its scope's mask and markers, and the screen's heights. */
export interface PlateDrawing {
  points: ArrayBuffer;
  slots: Uint8Array;
  palette: readonly Rgba[];
  flags?: Uint8Array;
  /** A small scope's marked rows, as the scope's answer names them. */
  markers?: readonly number[];
  camera: MapCamera;
  /** The screen's drawing buffer's height, in its pixels, and the view's, in CSS pixels. */
  screenPixelHeight: number;
  screenCssHeight: number;
}

/** The points drawn into the plate's raster, as a PNG's address, or a throw where the browser cannot draw them. */
export function drawPlate(draw: PlateDrawing, figure: SemanticMapFigure): string {
  const canvas = document.createElement('canvas');
  canvas.width = figure.width * figureScale;
  canvas.height = figure.height * figureScale;
  const renderer = new SemanticMapRenderer(canvas, draw.palette);
  try {
    renderer.setPoints(draw.points);
    renderer.setLens(draw.slots, draw.palette);
    renderer.setScope(draw.flags);
    renderer.setMarkers(draw.markers);
    // Each point the share of the plate's height that it is of the screen's (`renderOffscreen`'s Trap 1), and each
    // marker too.
    renderer.draw(draw.camera, plateSize(canvas.height, draw.screenPixelHeight),
                  plateMarkerSize(canvas.height, draw.screenPixelHeight, draw.screenCssHeight));
    // Read in the task that drew it, before the browser may clear a buffer it does not keep.
    return canvas.toDataURL('image/png');
  } finally {
    renderer.dispose();
    renderer.release();
  }
}

/** A point's size in a plate `height` pixels high, from the screen's drawing buffer `screenHeight` pixels high. */
export function plateSize(height: number, screenHeight: number): number {
  return (pointSize * height) / Math.max(1, screenHeight);
}

/**
 * A marker's size in a plate `height` pixels high: the app's twelve points in the screen's pixels, the drawing buffer
 * `screenHeight` pixels over a view `screenCssHeight` CSS pixels high, scaled as a point is.
 */
export function plateMarkerSize(height: number, screenHeight: number, screenCssHeight: number): number {
  const pixelsPerPoint = screenCssHeight > 0 ? screenHeight / screenCssHeight : 1;
  return (markerDiameter * pixelsPerPoint * height) / Math.max(1, screenHeight);
}

/** The whole figure as a PNG: the plate, its names and the kit's caption band. */
export async function renderMapFigure(draw: PlateDrawing & { figure: SemanticMapFigure }): Promise<Blob> {
  const image = drawPlate(draw, draw.figure);
  const { renderFigure } = await import('./VegaChart');
  return renderFigure(figureSpec(mapFigureChart(image, draw.figure), draw.figure.plate, []), 'png', draw.figure.plate);
}
