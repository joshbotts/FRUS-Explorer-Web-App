// Which labels of a network are drawn, and where (PLAN's S42d): the kit's `GraphNodeLabels.place(_:avoiding:settling:within:)`,
// mirrored here because only the browser knows how wide its own font sets a label, and held to the kit's source by
// `VolumeConnectionParityTests`. The first label, the centre's, is always drawn, under its disc. Every later one, in the order
// given, goes under its disc, or else over it, moved sideways as far as keeps it on the canvas, and is drawn only where it is
// clear of every label already placed and of every other disc.
import type { NetworkPoint } from '../analytics/personReferenceRules';

export interface LabelRequest<Id> {
  id: Id;
  center: NetworkPoint;
  /** Its disc's. */
  radius: number;
  size: { width: number; height: number };
}

export interface LabelRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

/** The gap between a disc and its label, and the least a label keeps from every other label and disc. */
export const spacing = 3;
export const clearance = 3;

const labelRect = <Id>({ center, radius, size }: LabelRequest<Id>): LabelRect => ({
  x: center.x - size.width / 2,
  y: center.y + radius + spacing,
  ...size,
});

const labelRectAbove = <Id>({ center, radius, size }: LabelRequest<Id>): LabelRect => ({
  x: center.x - size.width / 2,
  y: center.y - radius - spacing - size.height,
  ...size,
});

/** Moved sideways as little as keeps it on the canvas, its left edge first where it is wider than that. */
const moved = (rect: LabelRect, canvasWidth: number): LabelRect => ({
  ...rect,
  x: Math.max(0, Math.min(rect.x, canvasWidth - rect.width)),
});

/** Whether two labels come within `clearance` of each other. */
const crowds = (a: LabelRect, b: LabelRect): boolean =>
  a.x < b.x + b.width + clearance &&
  b.x < a.x + a.width + clearance &&
  a.y < b.y + b.height + clearance &&
  b.y < a.y + a.height + clearance;

/** Whether a label comes within `clearance` of a disc. */
function covers<Id>(rect: LabelRect, node: LabelRequest<Id>): boolean {
  const dx = Math.max(rect.x - node.center.x, 0, node.center.x - (rect.x + rect.width));
  const dy = Math.max(rect.y - node.center.y, 0, node.center.y - (rect.y + rect.height));
  return Math.hypot(dx, dy) < node.radius + clearance;
}

/** Each label placed, by its node's id. */
export function placeLabels<Id>(requests: readonly LabelRequest<Id>[], canvasWidth: number): Map<Id, LabelRect> {
  const placed = new Map<Id, LabelRect>();
  const kept: LabelRect[] = [];
  requests.forEach((request, index) => {
    const places = [labelRect(request), labelRectAbove(request)].map((rect) => moved(rect, canvasWidth));
    const rect =
      index === 0
        ? places[0]
        : places.find(
            (place) =>
              !kept.some((other) => crowds(place, other)) && !requests.some((other, at) => at !== index && covers(place, other)),
          );
    if (!rect) return;
    kept.push(rect);
    placed.set(request.id, rect);
  });
  return placed;
}
