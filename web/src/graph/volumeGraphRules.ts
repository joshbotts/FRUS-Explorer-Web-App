// How the app's `VolumeConnectionGraphView` draws a volume's connections (PLAN's S42d), mirrored for the browser's canvas and
// held to its source by `VolumeConnectionParityTests`: which way each volume is linked, its disc and its lines, the places
// its layout settles them in, and which labels are drawn. The names, the labels' lines and the order are the server's.
import { settledLayout } from '../analytics/personReferenceRules';
import type { DrawnNetwork } from '../analytics/SettledNetwork';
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
      settledLayout({ focus: centre, partners: partners.map((partner) => partner.volume.volumeId).sort(), edges }, size, reducedMotion),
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
