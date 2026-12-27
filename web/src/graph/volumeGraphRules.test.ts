// The rules a volume's graph is drawn by (PLAN's S42d): which way each volume is linked, what is drawn over what, the lines'
// widths, the places, which are the app's wherever no two discs overlap there, and which labels go first.
import { describe, expect, it } from 'vitest';
import { settledLayout } from '../analytics/personReferenceRules';
import type { ConnectedPartner, VolumeConnections } from '../api/volumeConnections';
import { apart, direction, referenceLines, volumeNetwork } from './volumeGraphRules';

const partner = (volumeId: string, referencesTo: number, referencesFrom: number): ConnectedPartner => ({
  volume: { volumeId, name: `FRUS, ${volumeId}`, labelLines: [volumeId], title: volumeId, indexed: true },
  referencesTo,
  referencesFrom,
});

const graph = (...partners: ConnectedPartner[]): VolumeConnections => ({
  volume: { volumeId: 'centre', name: 'FRUS, centre', labelLines: ['centre'], title: 'The centre', indexed: true },
  partners,
});

const measure = (lines: readonly string[]) => ({ width: 40, height: lines.length * 10 });
const size = { width: 636, height: 538 };
const between = (a: { x: number; y: number }, b: { x: number; y: number }) => Math.hypot(a.x - b.x, a.y - b.y);

describe('a volume’s network', () => {
  it('has a disc for each volume, the centre’s on top, and a line for each direction, those citing the centre first', () => {
    const network = volumeNetwork(graph(partner('both', 4, 8), partner('from', 0, 2), partner('to', 1, 0)), measure);
    expect(network.nodes).toEqual([
      { id: 'both', label: 'both', classes: 'partner both' },
      { id: 'from', label: 'from', classes: 'partner outbound' },
      { id: 'to', label: 'to', classes: 'partner inbound' },
      { id: 'centre', label: 'centre', classes: 'focus' },
    ]);
    expect(network.edges.map(({ a, b, classes }) => [a, b, classes])).toEqual([
      ['both', 'centre', 'inbound'],
      ['to', 'centre', 'inbound'],
      ['centre', 'both', 'outbound'],
      ['centre', 'from', 'outbound'],
    ]);
    // Each line by its share of the greatest count either way.
    expect(network.edges.map(({ width }) => width)).toEqual([0.5 + 3.5 / 2, 0.5 + 3.5 / 8, 4, 0.5 + 3.5 / 4]);
    expect(network.edges.map(({ opacity }) => opacity)).toEqual([0.45, 0.2 + 0.5 / 8, 0.7, 0.325]);
    expect(network.radius('centre', 'both')).toBe(28);
    expect([network.radius('both'), network.radius('both', 'both')]).toEqual([18, 22]);
  });

  it('says which way each volume is linked, and what its references are, only those it has', () => {
    expect([partner('a', 1, 0), partner('a', 0, 1), partner('a', 1, 1)].map(direction)).toEqual(['inbound', 'outbound', 'both']);
    expect(referenceLines(partner('a', 1, 1234), 'FRUS, 1943, vol. I')).toEqual(['1 reference to FRUS, 1943, vol. I', '1,234 references from FRUS, 1943, vol. I']);
    expect(referenceLines(partner('a', 2, 0), 'this volume')).toEqual(['2 references to this volume']);
    expect(referenceLines(partner('a', 0, 1), 'this volume')).toEqual(['1 reference from this volume']);
  });

  it('keeps the app’s places where no two discs overlap in them', () => {
    const partners = ['d', 'b', 'a', 'c', 'e', 'f'].map((id, i) => partner(id, i + 1, i % 2));
    const places = volumeNetwork(graph(...partners), measure).places(size, false);
    // The app's: the volumes round the starting circle by their ids, whichever has most references.
    const edges = [...partners.map(({ volume }) => ({ a: volume.volumeId, b: 'centre' })), ...partners.filter((_, i) => i % 2).map(({ volume }) => ({ a: 'centre', b: volume.volumeId }))];
    expect(places).toEqual(settledLayout({ focus: 'centre', partners: ['a', 'b', 'c', 'd', 'e', 'f'], edges }, size, false));
    expect(places.get('centre')).toEqual({ x: 318, y: 269 });
  });

  it('shows every disc of the busiest volume’s graph whole, on a desktop’s canvas', () => {
    const partners = Array.from({ length: 97 }, (_, i) => partner(`v${String(i).padStart(2, '0')}`, 1 + (i % 5), i % 7 === 0 ? 1 : 0));
    const network = volumeNetwork(graph(...partners), measure);
    const places = [...network.places(size, false)];
    expect(places).toHaveLength(98);
    for (const [id, place] of places) {
      if (id === 'centre') expect(place).toEqual({ x: 318, y: 269 });
      expect(place.x >= 48 && place.x <= size.width - 48 && place.y >= 48 && place.y <= size.height - 48, `${id} on the canvas`).toBe(true);
      for (const [other, there] of places) {
        if (other !== id) expect(between(place, there), `${id} and ${other}`).toBeGreaterThanOrEqual(network.radius(id) + network.radius(other));
      }
    }
  });

  it('parts two discs at one place, and moves one off the centre’s without moving the centre', () => {
    const middle = { x: 318, y: 269 };
    const parted = apart(new Map([['centre', middle], ['a', middle], ['b', { x: 100, y: 100 }], ['c', { x: 100, y: 100 }]]), 'centre', size);
    expect(parted.get('centre')).toEqual(middle);
    expect(between(parted.get('a')!, middle)).toBeGreaterThanOrEqual(28 + 18);
    expect(between(parted.get('b')!, parted.get('c')!)).toBeGreaterThanOrEqual(2 * 18);
    // No room for two at all: it gives up rather than going on for ever, inside the canvas.
    const tiny = { width: 100, height: 100 };
    const full = apart(new Map([['centre', { x: 50, y: 50 }], ['a', { x: 50, y: 50 }]]), 'centre', tiny);
    expect(full.get('a')!.x).toBeGreaterThanOrEqual(48);
    expect(full.get('a')!.x).toBeLessThanOrEqual(52);
  });

  it('labels the centre first, then the volume shown, then the keyboard’s, then those with most references', () => {
    const partners = [partner('a', 9, 0), partner('b', 8, 0), partner('c', 7, 0), partner('d', 6, 0)];
    const row = (gap: number) =>
      new Map([['centre', { x: 318, y: 400 }], ...['a', 'b', 'c', 'd'].map((id, i) => [id, { x: 100 + gap * i, y: 100 }] as const)]);
    const network = volumeNetwork(graph(...partners), () => ({ width: 60, height: 10 }));
    // In the order they are placed in.
    const drawn = (shown?: string, active?: string) => [...network.labels!(row(100), size, shown, active).keys()];
    expect(drawn()).toEqual(['centre', 'a', 'b', 'c', 'd']);
    expect(drawn('d')).toEqual(['centre', 'd', 'a', 'b', 'c']);
    expect(drawn('d', 'c')).toEqual(['centre', 'd', 'c', 'a', 'b']);
    expect(drawn(undefined, 'c')).toEqual(['centre', 'c', 'a', 'b', 'd']);
    // Too close for more than two, one under its disc and one over it: the one shown takes a place from one with more references.
    const close = volumeNetwork(graph(...partners), () => ({ width: 200, height: 10 }));
    expect([...close.labels!(row(46), size)]).toEqual([
      ['centre', { above: false, aside: 0 }],
      ['a', { above: false, aside: 0 }],
      ['b', { above: true, aside: 0 }],
    ]);
    expect([...close.labels!(row(46), size, 'd').keys()]).toEqual(['centre', 'd', 'a']);
  });

  it('moves a label at the canvas’s edge aside from its disc', () => {
    const network = volumeNetwork(graph(partner('a', 1, 0)), () => ({ width: 120, height: 10 }));
    const places = new Map([['centre', { x: 318, y: 269 }], ['a', { x: 48, y: 100 }]]);
    expect(network.labels!(places, size).get('a')).toEqual({ above: false, aside: 12 });
  });
});
