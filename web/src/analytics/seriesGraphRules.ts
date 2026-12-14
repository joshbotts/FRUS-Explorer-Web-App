// Series Maps' Cross-References (PLAN's S34e): the rules the graph is drawn by, each the app's, apart from the component
// and the renderer: the links' colours and weights (`SemanticMapRenderer`'s link layer, L76, L97), the key's measures
// (`SeriesGraphKey`, L100), a label's alignment and its lines (`SeriesGraphLabel`, `SeriesDocumentNameLine`), the rings
// (`SeriesGraphLabelLayer`), the links' ends gathered from the points, and a scope's bytes read.
import type { SeriesGraphBox, SeriesGraphLabel } from '../api/seriesMaps';
import { carried, type MapView } from './semanticMapRules';

/** A footnote's link, blue-grey, and a link in an editorial note or the text, amber (`SeriesGraphKey`). */
export const footnoteColour: readonly [number, number, number] = [0.55, 0.62, 0.78];
export const textColour: readonly [number, number, number] = [1.0, 0.74, 0.3];

/** A colour as CSS gives it. */
export function cssColour(colour: readonly [number, number, number]): string {
  return `rgb(${colour.map((channel) => Math.round(channel * 255)).join(', ')})`;
}

/** What one footnote's line adds where a view holds the graph's whole extent in a thousand pixels or fewer (L97). */
export const footnoteLinkBaseWeight = 0.35;
/** The density at which a footnote's line has its base weight: the graph's whole extent in a thousand pixels. */
export const footnoteLinkReferenceDensity = 1_000 / 60_000;
/** What one line of the text adds, and the most a footnote's may. */
export const textLinkWeight = 0.55;

/** The least normal single-precision number, below which a camera's half-extent is not divided by. */
const leastNormalMagnitude = 1.1754943508222875e-38;

/**
 * What one footnote's line adds at a view's density, in drawing-buffer pixels a grid unit (`footnoteLinkWeight`): its
 * base weight with the whole graph in view, rising with the square root of the magnification as the view closes in, no
 * brighter than a line of the text.
 */
export function footnoteLinkWeight(pixelsPerUnit: number): number {
  if (!Number.isFinite(pixelsPerUnit) || pixelsPerUnit <= 0) return footnoteLinkBaseWeight;
  const magnification = Math.max(1, pixelsPerUnit / footnoteLinkReferenceDensity);
  return Math.min(textLinkWeight, footnoteLinkBaseWeight * Math.sqrt(magnification));
}

/** A drawing buffer's pixels a grid unit under a camera (`pixelsPerUnit(plate:)`): its shorter side over the extent kept across it. */
export function pixelsPerUnit(width: number, height: number, halfExtent: number): number {
  return Math.min(width, height) / (2 * Math.max(halfExtent, leastNormalMagnitude));
}

/** The key's measures (`SeriesGraphKey`): its margin in the frame, its inset, the space between its lines, its swatches. */
export const keyMargin = 12;
export const keyInset = 8;
export const keyLineSpacing = 4;
export const swatchWidth = 18;
export const swatchSpacing = 6;

/** The space between the documents a label names (`SeriesGraph.LabelLayout.entrySpacing`). */
export const entrySpacing = 2;

/** A named document's ring's diameter (`SeriesGraphLabelLayer.ringDiameter`), smaller than the selection's, the map's 18. */
export const ringDiameter = 7;

/** How a label's lines sit in its box (`SeriesGraphLabel.alignment`): against the side its lines meet, or centred above. */
export type LabelAlignment = 'center' | 'leading' | 'trailing';

export function labelAlignment(label: { frame: SeriesGraphBox; leaderEnd?: readonly [number, number] }): LabelAlignment {
  if (!label.leaderEnd) return 'center';
  return label.leaderEnd[0] <= label.frame.x + 0.5 ? 'leading' : 'trailing';
}

/** A document's name's tail (`SeriesDocumentNameLine`): its volume's tag, and on a card its id, never cut, with the separator. */
export function nameTail(topic: string, tail: string): string {
  return topic === '' ? tail : ' · ' + tail;
}

/** A document's name whole, as a screen reader is told it: the topic uncut and the tail. */
export function nameLabel(topic: string, tail: string): string {
  return topic === '' ? tail : topic + ' · ' + tail;
}

/** A card's row's tail (`SeriesCardDocument.labelTail`): its volume's tag and its id. */
export function labelTail(tag: string, documentId: string): string {
  return tag + ' · ' + documentId;
}

/**
 * Each link's two ends, as the app's vertex function pulls each document's place from the point buffer: four int16 a
 * link, x and y of its citing document and of its cited, from the points' six bytes a row and the links' eight bytes a
 * link. A link that names a row past the points draws none of them, as a file the server could not hold to the graph.
 */
export function linkVertices(points: ArrayBuffer, pairs: ArrayBuffer): Int16Array {
  const places = new Int16Array(points, 0, Math.floor(points.byteLength / 2));
  const rows = Math.floor(places.length / 3);
  const ends = new Uint32Array(pairs, 0, Math.floor(pairs.byteLength / 8) * 2);
  const count = ends.length / 2;
  const vertices = new Int16Array(count * 4);
  for (let link = 0; link < count; link += 1) {
    const citing = ends[2 * link] ?? rows;
    const cited = ends[2 * link + 1] ?? rows;
    if (citing >= rows || cited >= rows) return new Int16Array(0);
    vertices[4 * link] = places[3 * citing] ?? 0;
    vertices[4 * link + 1] = places[3 * citing + 1] ?? 0;
    vertices[4 * link + 2] = places[3 * cited] ?? 0;
    vertices[4 * link + 3] = places[3 * cited + 1] ?? 0;
  }
  return vertices;
}

/** A scope as the graph draws it: its flags, a byte a row, 0 in scope, and each link's state twice, once for each end. */
export interface GraphScope {
  flags: Uint8Array;
  states: Uint8Array;
}

/**
 * A scope's bytes as the server sends them, a uint32 of the rows and one of the links, then the flags, then a state a
 * link (`SeriesGraph.LinkState`: 0 in scope, 1 leaving it, 2 entering it, 3 outside it); none where they are not the
 * graph's.
 */
export function graphScope(bytes: Uint8Array, rowCount: number, linkCount: number): GraphScope | undefined {
  if (bytes.byteLength < 8) return undefined;
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const rows = view.getUint32(0, true);
  const links = view.getUint32(4, true);
  if (rows !== rowCount || links !== linkCount || bytes.byteLength !== 8 + rows + links) return undefined;
  const states = new Uint8Array(links * 2);
  for (let link = 0; link < links; link += 1) {
    const state = bytes[8 + rows + link] ?? 0;
    states[2 * link] = state;
    states[2 * link + 1] = state;
  }
  return { flags: bytes.subarray(8, 8 + rows), states };
}

/** A label carried with the graph from the view it was laid out for to the one drawn now, as the map's names are. */
export function carriedLabel(label: SeriesGraphLabel, from: MapView, to: MapView): SeriesGraphLabel {
  const anchors = label.anchors.map((anchor) => carried({ x: anchor[0], y: anchor[1] }, from, to));
  const first = label.anchors[0];
  const moved = anchors[0];
  const [dx, dy] = first && moved ? [moved[0] - first[0], moved[1] - first[1]] : [0, 0];
  return {
    ...label,
    anchors,
    frame: { ...label.frame, x: label.frame.x + dx, y: label.frame.y + dy },
    leaderEnd: label.leaderEnd ? [label.leaderEnd[0] + dx, label.leaderEnd[1] + dy] : undefined,
  };
}
