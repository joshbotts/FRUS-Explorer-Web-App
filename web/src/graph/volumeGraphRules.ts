// How the app's `VolumeConnectionGraphView` draws a volume's connections (PLAN's S42d), mirrored for the browser's canvas and
// held to its source by `VolumeConnectionParityTests`: which way each volume is linked, its disc and its lines, the places
// its layout settles them in, and which labels are drawn. The names, the labels' lines and the order are the server's.
import { type NetworkPoint, settledLayout } from '../analytics/personReferenceRules';
import type { CanvasSize, DrawnNetwork } from '../analytics/SettledNetwork';
import type { ConnectedPartner, VolumeConnections } from '../api/volumeConnections';
import { copy } from '../copy';
import { placeLabels } from './labelPlacement';

const words = copy.volumeGraph;

/** The central volume's radius, a partner's, and the shown partner's (`nodeRadius(for:)`). */
export const centralRadius = 28;
const partnerRadius = 18;
const shownRadius = 22;

/** Which way a volume is linked to the one at the centre: it cites it, is cited by it, or both. */
export type Direction = 'inbound' | 'outbound' | 'both';

export function direction(partner: ConnectedPartner): Direction {
  if (partner.referencesTo > 0 && partner.referencesFrom > 0) return 'both';
  return partner.referencesTo > 0 ? 'inbound' : 'outbound';
}

/** The least gap between two discs, how far each keeps from the canvas's edges, as the layout does, and the most passes made. */
const discGap = 2;
const edgePad = 48;
const mostPasses = 200;

/**
 * The places with every disc clear of the others, the web's own (S42d). The app's layout pushes a network of more than about
 * forty into its canvas's corners, and two discs at one place no longer push each other away: of the 97 volumes 1907, pt. 2 is
 * linked to, 79 lay under another. Each two closer than the gap are moved apart, until none are or the canvas has no room for
 * it, as a phone's may not, a little aside of the line between them, so that a row along an edge gives way inward. A network
 * whose discs all keep the gap keeps the app's places.
 */
export function apart(places: ReadonlyMap<string, NetworkPoint>, centre: string, size: CanvasSize): Map<string, NetworkPoint> {
  const discs = [...places].map(([id, { x, y }]) => ({ x, y, id, pinned: id === centre, radius: id === centre ? centralRadius : partnerRadius }));
  const within = (value: number, length: number) => Math.max(edgePad, Math.min(length - edgePad, value));
  for (let pass = 0, moved = true; moved && pass < mostPasses; pass += 1) {
    moved = false;
    for (let i = 0; i < discs.length; i += 1) {
      for (let j = i + 1; j < discs.length; j += 1) {
        const a = discs[i]!;
        const b = discs[j]!;
        const distance = Math.hypot(a.x - b.x, a.y - b.y);
        const overlap = a.radius + b.radius + discGap - distance;
        if (overlap < 0.1) continue;
        moved = true;
        // A direction of the pair's own, alone for two at one place, and beside the line between two that aren't.
        const own = (i * discs.length + j) * 2.4;
        const angle = distance < 0.01 ? own : Math.atan2(a.y - b.y, a.x - b.x) + Math.sin(own) / 2;
        const push = a.pinned || b.pinned ? overlap : overlap / 2;
        for (const [disc, way] of [[a, push], [b, -push]] as const) {
          if (disc.pinned) continue;
          disc.x = within(disc.x + way * Math.cos(angle), size.width);
          disc.y = within(disc.y + way * Math.sin(angle), size.height);
        }
      }
    }
  }
  return new Map(discs.map(({ id, x, y }) => [id, { x, y }]));
}

/** The labels' sizes on the canvas, which only the browser that draws them can measure. */
export type MeasureLabel = (lines: readonly string[], central: boolean) => { width: number; height: number };

/** The network the canvas draws of a volume's connections. */
export function volumeNetwork({ volume, partners }: VolumeConnections, measure: MeasureLabel): DrawnNetwork<string> {
  const centre = volume.volumeId;
  // The references that cite the centre are drawn first, and those it makes over them.
  const inbound = partners.filter((partner) => partner.referencesTo > 0).map(({ volume, referencesTo }) => ({ a: volume.volumeId, b: centre, count: referencesTo, classes: 'inbound' }));
  const outbound = partners.filter((partner) => partner.referencesFrom > 0).map(({ volume, referencesFrom }) => ({ a: centre, b: volume.volumeId, count: referencesFrom, classes: 'outbound' }));
  const edges = [...inbound, ...outbound];
  const maxCount = Math.max(1, ...edges.map((edge) => edge.count));
  const volumes = new Map([volume, ...partners.map((partner) => partner.volume)].map((each) => [each.volumeId, each]));
  const radius = (id: string, shown?: string) => (id === centre ? centralRadius : id === shown ? shownRadius : partnerRadius);
  return {
    nodes: [
      ...partners.map((partner) => ({ id: partner.volume.volumeId, label: partner.volume.labelLines.join('\n'), classes: `partner ${direction(partner)}` })),
      { id: centre, label: volume.labelLines.join('\n'), classes: 'focus' },
    ],
    edges: edges.map(({ a, b, count, classes }) => {
      const weight = count / maxCount;
      return { a, b, width: 0.5 + weight * 3.5, opacity: 0.2 + weight * 0.5, classes };
    }),
    // The starting circle takes the volumes by their ids, as the app's does.
    places: (size, reducedMotion) =>
      apart(settledLayout({ focus: centre, partners: partners.map((partner) => partner.volume.volumeId).sort(), edges }, size, reducedMotion), centre, size),
    radius,
    // The order they are placed in (`labelPriority`): the centre, the one shown, then the keyboard's, the web's own, then most references first.
    labels: (places, size, shown, active) => {
      const requests = [...new Set([centre, shown, active, ...partners.map((partner) => partner.volume.volumeId)])].flatMap((id) => {
        const center = id === undefined ? undefined : places.get(id);
        const labelled = id === undefined ? undefined : volumes.get(id);
        if (!center || !labelled) return [];
        return [{ id: labelled.volumeId, center, radius: radius(labelled.volumeId, shown), size: measure(labelled.labelLines, labelled === volume) }];
      });
      return new Map(
        [...placeLabels(requests, size.width)].map(([id, rect]) => {
          const center = places.get(id) ?? { x: 0, y: 0 };
          return [id, { above: rect.y < center.y, aside: rect.x + rect.width / 2 - center.x }];
        }),
      );
    },
  };
}

/** What a partner's references to the volume at the centre and from it are, as its panel gives them, only those it has. */
export function referenceLines(partner: ConnectedPartner, centre: string): string[] {
  return [
    ...(partner.referencesTo > 0 ? [words.referencesTo(partner.referencesTo, centre)] : []),
    ...(partner.referencesFrom > 0 ? [words.referencesFrom(partner.referencesFrom, centre)] : []),
  ];
}
