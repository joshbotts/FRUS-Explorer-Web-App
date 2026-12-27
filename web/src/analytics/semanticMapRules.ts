// The semantic map's rules (PLAN's S28b, S28c), pure. The ground the points are drawn on and a point's size are the app's
// renderer's (`SemanticMapRenderer`), and so are the camera (`SemanticMapCamera`), the zoom step of the Mac's ⌘+ and ⌘−
// and its fit (`frameAll`), mirrored and held to the app's lines by SemanticMapMirrorParityTests. Since S28c each
// lens's palette and each point's slot in it are the server's, the kit's (`SemanticMapColouring`), and so are the
// names, the picks and the cards; what is mirrored here is what the app's view does with them: a pick's tolerance from
// the view (`SemanticMapPicking.hit(at:)`, whose grid form the server runs), a click on a drawn name
// (`regionLabel(at:size:)`) and a swatch's colour (`swatch(lens:slot:)`). The pan by keyboard, the zoom about the
// pointer, the wheel's rate, the limits, the words for the zoom and the address are the web's own.

export type Rgba = readonly [number, number, number, number];

/** How many palette slots the renderer holds (`SemanticMapColouring.paletteSize`). */
export const paletteSize = 16;

/** The map's ground (`SemanticMapRenderer.backgroundClearColor`), the same in either appearance, as the app's map is. */
export const background: Rgba = [0.06, 0.07, 0.09, 1];

/** A point's size, in the canvas's own pixels (`SemanticMapRenderer.pointSize`). */
export const pointSize = 2;

/** A small scope's marker, in CSS pixels, the app's points (`SemanticMapMarkers.diameter`, L81). */
export const markerDiameter = 12;

/** A colour as CSS gives it, alpha composited over the map's ground. */
export function onGround(colour: Rgba): string {
  const channel = (index: 0 | 1 | 2) => Math.round(255 * (colour[index] * colour[3] + background[index] * (1 - colour[3])));
  return `rgb(${channel(0)}, ${channel(1)}, ${channel(2)})`;
}

/**
 * A key's swatch (`swatch(lens:slot:)`): the slot's colour, opaque, since a swatch is read against the key rather than
 * among overlapping points; and none for a slot the palette has not.
 */
export function swatchColour(palette: readonly Rgba[], slot: number): string | undefined {
  const colour = palette[slot];
  if (!colour) return undefined;
  const channel = (value: number) => Math.round(255 * Math.min(1, Math.max(0, value)));
  return `rgb(${channel(colour[0])}, ${channel(colour[1])}, ${channel(colour[2])})`;
}

// ─── The camera ─────────────────────────────────────────────────────────────

/** Where the map is looked at (`SemanticMapCamera`): the grid point at the view's centre, and half the grid's height shown. */
export interface MapCamera {
  readonly centre: readonly [number, number];
  readonly halfExtent: number;
}

/** A view's size, in CSS pixels. */
export interface ViewSize {
  readonly width: number;
  readonly height: number;
}

/** The whole map in view (`SemanticMapRenderer.frameAll(extent:)`, ⌘0's Fit the Map). */
export function fitCamera(gridExtent: number): MapCamera {
  return { centre: [0, 0], halfExtent: gridExtent };
}

/**
 * Grid units per half view in each axis (`SemanticMapCamera.scale(aspect:)`): the aspect widens the longer axis, so a
 * resize disturbs nothing and a zoom distorts nothing.
 */
export function cameraScale(camera: MapCamera, aspect: number): [number, number] {
  const safeAspect = Number.isFinite(aspect) && aspect > 0 ? aspect : 1;
  return safeAspect >= 1 ? [camera.halfExtent * safeAspect, camera.halfExtent] : [camera.halfExtent, camera.halfExtent / safeAspect];
}

/** The zoom of the Mac's Zoom In and Zoom Out (⌘+, ⌘−). */
export const zoomStep = 1.4;
/** The zoom of a double click (the Mac's map view). */
export const doubleClickZoom = 1.6;
/** How far an arrow key moves the view: an eighth of its width or height. The web's own. */
export const panFraction = 1 / 8;
/** How far in and out the view may go: 512 times in, 4 times out, beyond which the map is a few points or a speck. */
export const zoomLimits = { closest: 512, farthest: 0.25 };

function aspectOf(size: ViewSize): number {
  return size.height > 0 ? size.width / size.height : 1;
}

/** Keeps the camera's zoom within the limits and its centre within reach of the map. */
export function clampCamera(camera: MapCamera, gridExtent: number): MapCamera {
  const halfExtent = Math.min(gridExtent / zoomLimits.farthest, Math.max(gridExtent / zoomLimits.closest, camera.halfExtent));
  const reach = 1.5 * gridExtent;
  const clamp = (value: number) => Math.min(reach, Math.max(-reach, value));
  return { centre: [clamp(camera.centre[0]), clamp(camera.centre[1])], halfExtent };
}

/** The grid point under a point of the view, in CSS pixels from its top left: the shader's projection inverted. */
export function gridPoint(camera: MapCamera, size: ViewSize, x: number, y: number): [number, number] {
  const [scaleX, scaleY] = cameraScale(camera, aspectOf(size));
  const clipX = size.width > 0 ? (2 * x) / size.width - 1 : 0;
  const clipY = size.height > 0 ? 1 - (2 * y) / size.height : 0;
  return [camera.centre[0] + clipX * scaleX, camera.centre[1] + clipY * scaleY];
}

/** Where a grid point falls in the view, in CSS pixels from its top left (`SemanticMapLabelLayout.project`). */
export function viewPoint(camera: MapCamera, size: ViewSize, grid: readonly [number, number]): [number, number] {
  const [scaleX, scaleY] = cameraScale(camera, aspectOf(size));
  const clipX = (grid[0] - camera.centre[0]) / scaleX;
  const clipY = (grid[1] - camera.centre[1]) / scaleY;
  return [((clipX + 1) / 2) * size.width, ((1 - clipY) / 2) * size.height];
}

/** The camera magnified by `factor`, about the view's centre, or about a grid point that stays where it is. */
export function zoomed(camera: MapCamera, factor: number, gridExtent: number, about?: readonly [number, number]): MapCamera {
  if (!Number.isFinite(factor) || factor <= 0) return camera;
  const next = clampCamera({ centre: camera.centre, halfExtent: camera.halfExtent / factor }, gridExtent);
  if (!about) return next;
  const applied = camera.halfExtent / next.halfExtent;
  return clampCamera(
    {
      centre: [about[0] + (camera.centre[0] - about[0]) / applied, about[1] + (camera.centre[1] - about[1]) / applied],
      halfExtent: next.halfExtent,
    },
    gridExtent,
  );
}

/** The camera moved by a drag of `dx`, `dy` CSS pixels (`SemanticMapRenderer.pan(by:)`): the map follows the pointer. */
export function panned(camera: MapCamera, dx: number, dy: number, size: ViewSize, gridExtent: number): MapCamera {
  const [scaleX, scaleY] = cameraScale(camera, aspectOf(size));
  const halfWidth = Math.max(1, size.width / 2);
  const halfHeight = Math.max(1, size.height / 2);
  return clampCamera(
    { centre: [camera.centre[0] - (dx / halfWidth) * scaleX, camera.centre[1] + (dy / halfHeight) * scaleY], halfExtent: camera.halfExtent },
    gridExtent,
  );
}

export type PanDirection = 'left' | 'right' | 'up' | 'down';

/** The camera moved by an arrow key: the view looks an eighth of its width or height further that way. */
export function steppedCamera(camera: MapCamera, direction: PanDirection, size: ViewSize, gridExtent: number): MapCamera {
  const [scaleX, scaleY] = cameraScale(camera, aspectOf(size));
  const x = direction === 'left' ? -1 : direction === 'right' ? 1 : 0;
  const y = direction === 'down' ? -1 : direction === 'up' ? 1 : 0;
  return clampCamera(
    { centre: [camera.centre[0] + x * 2 * panFraction * scaleX, camera.centre[1] + y * 2 * panFraction * scaleY], halfExtent: camera.halfExtent },
    gridExtent,
  );
}

/** How many times the camera magnifies the whole map. */
export function magnification(camera: MapCamera, gridExtent: number): number {
  return gridExtent / camera.halfExtent;
}

/** Whether the camera shows the map as its fit does, a zoom in and out again included. */
export function isFitted(camera: MapCamera, gridExtent: number): boolean {
  const near = (value: number, to: number) => Math.abs(value - to) <= 1e-9 * gridExtent;
  return near(camera.halfExtent, gridExtent) && near(camera.centre[0], 0) && near(camera.centre[1], 0);
}

/** The zoom in words, for the status a screen reader hears after a change: the whole map, or how many times in or out. */
export function zoomWords(
  camera: MapCamera,
  gridExtent: number,
  words: { whole: string; zoomedIn: (times: string) => string; zoomedOut: (times: string) => string; moved: string },
): string {
  if (isFitted(camera, gridExtent)) return words.whole;
  const times = magnification(camera, gridExtent);
  const shown = (value: number) => value.toLocaleString('en-US', { maximumFractionDigits: value < 10 ? 1 : 0 });
  if (times > 1.0001) return words.zoomedIn(shown(times));
  if (times < 0.9999) return words.zoomedOut(shown(1 / times));
  return words.moved;
}

/** The wheel's zoom for a wheel event's vertical delta: a notch of a mouse's wheel about 1.2 times, a trackpad's swipe smoothly. */
export function wheelZoom(deltaY: number, deltaMode: number): number {
  const pixels = deltaMode === 1 ? deltaY * 16 : deltaMode === 2 ? deltaY * 400 : deltaY;
  return Math.exp(-pixels * 0.002);
}

// ─── Picks and names ────────────────────────────────────────────────────────

/** How far a click may miss a point and still pick it, in CSS pixels (`SemanticMapPicking.tapRadius`). */
export const tapRadius = 22;

/** How near a drawn name a click counts as hitting it, in CSS pixels: the picker's own radius (`regionTapRadius`). */
export const regionTapRadius = 22;

/**
 * A pick's tolerance in grid units for a view (`SemanticMapPicking.hit(at:)`): the click's radius through the scale the
 * projection uses, the larger of the two axes' grid units a pixel, so that the reach is never tighter than it looks in
 * the narrower axis.
 */
export function pickTolerance(camera: MapCamera, size: ViewSize, radius = tapRadius): number {
  if (size.width <= 0 || size.height <= 0) return 0;
  const [scaleX, scaleY] = cameraScale(camera, size.width / size.height);
  const gridPerPointX = (scaleX * 2) / size.width;
  const gridPerPointY = (scaleY * 2) / size.height;
  return radius * Math.max(gridPerPointX, gridPerPointY);
}

/** A point of the view: where a name is drawn, in CSS pixels from the view's top left. */
export interface ViewPlace {
  readonly x: number;
  readonly y: number;
}

/**
 * The drawn name a click at `x`, `y` lands on (`regionLabel(at:size:)`): the first, in the layout's order, whose middle
 * is within the click's reach. The reader aims at the word they can see, so it is its laid-out place that is measured,
 * not its region's centre.
 */
export function labelAt<T extends ViewPlace>(labels: readonly T[], x: number, y: number): T | undefined {
  return labels.find((label) => Math.hypot(label.x - x, label.y - y) <= regionTapRadius);
}

/** A view: its camera and its size. */
export interface MapView {
  readonly camera: MapCamera;
  readonly size: ViewSize;
}

/**
 * Where a name laid out for one view is drawn in another: the grid point under it carried through the second view's
 * camera, so that while the names for a moved view are asked for, the last ones move with the map.
 */
export function carried(place: ViewPlace, from: MapView, to: MapView): [number, number] {
  return viewPoint(to.camera, to.size, gridPoint(from.camera, from.size, place.x, place.y));
}

/** A camera from the server's answer, kept within the limits (`SemanticMapReveal`'s landing). */
export function cameraFrom(answer: { x: number; y: number; halfExtent: number }, gridExtent: number): MapCamera {
  return clampCamera({ centre: [answer.x, answer.y], halfExtent: answer.halfExtent }, gridExtent);
}

// ─── The address ────────────────────────────────────────────────────────────

/**
 * Semantic Analytics' address, the kit's `SemanticMapRequest` in an address's terms: the lens; the scope, as Archival
 * Analytics names one (the scope menu's, or a presidency), or since S34b one of the reader's own sets
 * (`scopeRecord`), with the name it was chosen by; and the document a link reveals (`focusDocumentKey`) or the region it
 * focuses (`focusClusterID`), with the layout it was named in (`focusClusterDigest`).
 */
export interface SemanticSearch {
  lens?: string;
  subseries?: string;
  volume?: string;
  topic?: string;
  subtopic?: string;
  volumes?: string[];
  scopeLabel?: string;
  administration?: string;
  document?: string;
  region?: number;
  layout?: string;
  /** Since S28e, a slice's two poles, the volumes it runs from and to (`axisNegativeVolumeID`, `axisPositiveVolumeID`). */
  from?: string;
  to?: string;
  /**
   * Since S34b, one of the reader's own sets as the scope, `<kind>:<id>`, as the request carries its record, never its
   * documents (`scopeRecord`): a tag, a collection, a working corpus or a saved search.
   */
  scopeRecord?: string;
  /**
   * Since S34d, the map Series Maps shows, by the app's raw value (`SeriesViewsModel.Kind`): the Timeline or the
   * Cross-References; Meaning, the semantic map, with none.
   */
  show?: SeriesMapKind;
}

/** The maps Series Maps shows beside Meaning, by the app's raw values. */
export const seriesMapKinds = ['chronology', 'crossReferences'] as const;
export type SeriesMapKind = (typeof seriesMapKinds)[number];

/** The three maps in the app's order (`SeriesViewsModel.Kind`), each as an address names it: Meaning, by none, then the two. */
export const seriesMaps = [undefined, ...seriesMapKinds] as const;

/** A set as an address names it: the kit's kind (`SemanticMapScopeRecord.Kind`) and the record's id. */
const scopeRecordPattern = /^(tag|collection|workingCorpus|savedSearch):[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$/;

function text(value: unknown): string | undefined {
  const single = Array.isArray(value) ? value[0] : value;
  return typeof single === 'string' && single !== '' ? single : typeof single === 'number' ? String(single) : undefined;
}

/** The address's fields, each checked; what does not fit is dropped. */
export function validateSemanticSearch(raw: Record<string, unknown>): SemanticSearch {
  const search: SemanticSearch = {};
  for (const key of ['lens', 'subseries', 'volume', 'topic', 'subtopic', 'scopeLabel', 'administration', 'document', 'layout'] as const) {
    const value = text(raw[key]);
    if (value !== undefined) search[key] = value;
  }
  const volumes = (Array.isArray(raw.volumes) ? raw.volumes : raw.volumes === undefined ? [] : [raw.volumes])
    .filter((value): value is string => typeof value === 'string' && value !== '');
  if (volumes.length > 0) search.volumes = volumes;
  // A region by its id alone, in its canonical spelling: an id is a whole number of the layout it was named in.
  const region = text(raw.region);
  if (region !== undefined && /^(0|[1-9]\d{0,4})$/.test(region)) search.region = Number(region);
  // A slice's poles travel both or neither, as the request's: a lone pole is a gesture in progress, not an analysis.
  const from = text(raw.from);
  const to = text(raw.to);
  if (from !== undefined && to !== undefined) {
    search.from = from;
    search.to = to;
  }
  const show = text(raw.show);
  if (show !== undefined && (seriesMapKinds as readonly string[]).includes(show)) search.show = show as SeriesMapKind;
  // A set is a scope of its own: the scope bar's and a presidency's fields beside it are dropped, its name kept.
  const record = text(raw.scopeRecord);
  if (record !== undefined && scopeRecordPattern.test(record)) {
    search.scopeRecord = record;
    for (const key of ['subseries', 'volume', 'topic', 'subtopic', 'volumes', 'administration'] as const) delete search[key];
  }
  return search;
}

// ─── The map's tools (PLAN's S28e) ──────────────────────────────────────────

/**
 * How far the pointer must move, in CSS pixels on either axis, before a lasso's stroke takes another point
 * (`extendLasso(to:)`): a pointer reports a point a frame, and the containment test walks every edge.
 */
export const lassoStep = 4;

/** The stroke with `point` added, unless it is within the step of the last point on both axes. */
export function extendedLasso(path: readonly (readonly [number, number])[], point: readonly [number, number]): (readonly [number, number])[] {
  const last = path[path.length - 1];
  if (last && Math.abs(last[0] - point[0]) < lassoStep && Math.abs(last[1] - point[1]) < lassoStep) return [...path];
  return [...path, point];
}

/** The most points a lasso's path may hold, the server's bound (`SemanticMapToolsRoutes.polygonLimit`). The web's own. */
export const lassoPointLimit = 2_000;

/** A path of more than `limit` points thinned evenly to `limit`, keeping its first point and its shape; a shorter one whole. */
export function thinnedLasso<T>(path: readonly T[], limit: number): T[] {
  if (path.length <= limit || limit < 3) return [...path];
  return Array.from({ length: limit }, (_, at) => path[Math.floor((at * path.length) / limit)] as T);
}

/**
 * A sentence that ends on a volume's short citation, with one period: a citation that ends in a period of its own takes
 * no second (`SemanticMapCopy.cutShort`), as where a capture says the volume it stops in.
 */
export function onePeriod(sentence: string): string {
  return sentence.replaceAll('.. ', '. ').replaceAll('..', '.');
}

/** A point's place in a points answer, six bytes a point, int16 x and y little-endian: the map's or a slice's. */
export function pointAt(points: ArrayBuffer, row: number): [number, number] | undefined {
  const offset = row * 6;
  if (!Number.isInteger(row) || row < 0 || offset + 4 > points.byteLength) return undefined;
  const view = new DataView(points, offset, 4);
  return [view.getInt16(0, true), view.getInt16(2, true)];
}
