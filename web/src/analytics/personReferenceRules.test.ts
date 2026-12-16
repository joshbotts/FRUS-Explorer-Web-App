import { describe, expect, it } from 'vitest';
import type { CrossReferenceAnswer } from '../api/crossReferenceAnalytics';
import type { NetworkAnswer, PersonAnswer } from '../api/personAnalytics';
import { cutOff, drawnAxes, drawnKey, drawnNumbers, overlap } from '../test/figure';
import { chartPalette } from './analyticsRules';
import {
  edgeStyle,
  heatOpacity,
  matrixSpec,
  networkLayout,
  nodeRadius,
  personColor,
  referenceRankingSpec,
  runPhysics,
  trajectorySpec,
  validateCrossReferenceSearch,
  validatePeopleSearch,
} from './personReferenceRules';

function network(partners: { id: number; shared: number }[], edges: [number, number, number][] = []): NetworkAnswer {
  const focus = { rollupId: 1, name: 'Kennedy, John F.', label: 'Kennedy, John F.', sharedWithFocus: 0, isFocus: true };
  return {
    focus,
    state: partners.length > 0 ? 'graph' : 'empty',
    nodes: [focus, ...partners.map((p) => ({ rollupId: p.id, name: `P${p.id}`, label: `P${p.id}`, sharedWithFocus: p.shared, isFocus: false }))],
    edges: edges.map(([a, b, shared]) => ({ a, b, sharedDocuments: shared, isSpoke: a === 1 || b === 1 })),
    totalPartnerCount: partners.length,
    capApplied: false,
    footer: '',
  };
}

describe('the addresses', () => {
  it('keeps the first five people compared, once each, and drops what does not fit', () => {
    expect(validatePeopleSearch({ people: ['3', '3', 'x', '9', '4', '5', '6', '7', '8'], mode: 'network', decade: 'on', values: 'percentOfDocuments', focus: '12', from: '1960' }))
      .toEqual(expect.objectContaining({ people: [3, 9, 4, 5, 6], mode: 'network', decade: 'on', values: 'percentOfDocuments', focus: 12, from: 1960 }));
    expect(validatePeopleSearch({ people: 'abc', mode: 'grid', values: 'raw', from: '60' })).toEqual(
      expect.objectContaining({ people: undefined, mode: undefined, values: undefined, from: undefined }),
    );
    expect(validateCrossReferenceSearch({ outDegree: 'on', volumes: ['frus1961-63v06', ''], to: '1963' })).toEqual(
      expect.objectContaining({ outDegree: 'on', volumes: ['frus1961-63v06'], to: 1963 }),
    );
  });
});

describe('the figures’ axes', () => {
  it('write each title clear of the names beside it, however long they are', async () => {
    const long = 'Memorandum From the President’s Special Assistant for National Security Affairs to President Kennedy';
    const answer = {
      ranking: { rows: [{ document: { volumeId: 'v', documentId: 'd1' }, axisLabel: long, inDegree: 3 }] },
      matrix: { volumes: [{ id: 'v', tag: '1961–63 v6', topic: long, code: 'v6' }], rows: [[{ count: 1 }]], maxCount: 1 },
    } as unknown as CrossReferenceAnswer;
    const specs = [
      referenceRankingSpec(answer, { document: 'Named', inDegree: 'Citations', description: '' }, false),
      matrixSpec(answer, { citing: 'Named', cited: 'Cited', references: 'References', description: '' }, false),
    ];
    for (const spec of specs) {
      const axis = (await drawnAxes(spec, 900)).find((each) => each.title?.text === 'Named')!;
      expect(axis.names[0]!.right - axis.names[0]!.left).toBeGreaterThan(200);
      expect(overlap(axis.title!, axis.names[0]!)).toBe(false);
    }
  });
});

describe('a ranking’s numbers', () => {
  it('are written whole, its counts and its axis’s own, however wide the column is', async () => {
    const rows = [1_640, 598, 1].map((inDegree, index) => ({
      document: { volumeId: 'v', documentId: `d${index}` },
      axisLabel: `${index}. Memorandum From the President’s Special Assistant to President Kennedy`,
      inDegree,
    }));
    const spec = referenceRankingSpec({ ranking: { rows } } as unknown as CrossReferenceAnswer, { document: 'Document', inDegree: 'Citations', description: '' }, false);
    for (let width = 160; width <= 900; width += 20) expect(await cutOff(spec, width), `${width} wide`).toEqual([]);
  });
});

describe('the comparison on a narrow screen', () => {
  it('keeps its key under the plot, which keeps most of the column, and counts in whole mentions', async () => {
    const people = ['Khrushchev, Nikita Sergeyevich', 'Kennedy, John F.', 'Thompson, Llewellyn E., Jr.'].map((name, index) => ({ rollupId: index + 1, name }));
    const points = people.flatMap(({ rollupId, name }) => [1961, 1962].map((period) => ({ rollupId, name, period, value: rollupId })));
    const answer = {
      years: { start: 1961, end: 1963 },
      comparison: { people, points, isNormalized: false, xAxisLabel: 'Year', valueAxisLabel: 'Mentions' },
    } as unknown as PersonAnswer;
    const spec = trajectorySpec(answer, { person: 'Person', description: '' }, false);
    const { plot } = await drawnNumbers(spec, 288);
    expect(plot).toBeGreaterThan(288 * 0.6);
    const axes = await drawnAxes(spec, 288);
    const years = axes.find((axis) => axis.title?.text === 'Year')!;
    const key = await drawnKey(spec, 288);
    expect(key.map((name) => name.text)).toEqual(people.map((person) => person.name));
    for (const name of key) expect(name.top, name.text).toBeGreaterThan(years.title!.bottom);
    const mentions = axes.find((axis) => axis.title?.text === 'Mentions')!;
    expect(mentions.names.map((name) => name.text)).toEqual(['0', '1', '2', '3']);
  });
});

describe('the comparison and the heat matrix', () => {
  it('colours each person by their place in the comparison, as the chips do', () => {
    const people = [{ rollupId: 9 }, { rollupId: 4 }];
    expect(personColor(people, 9)).toBe(chartPalette[0]);
    expect(personColor(people, 4)).toBe(chartPalette[1]);
  });

  it('shades a cell from 15% to 95% of the accent by its share of the largest count, and none for no references', () => {
    expect(heatOpacity(0, 10)).toBe(0);
    expect(heatOpacity(10, 10)).toBeCloseTo(0.95);
    expect(heatOpacity(5, 10)).toBeCloseTo(0.55);
    expect(heatOpacity(3, 0)).toBe(0);
  });
});

describe('the co-mention network', () => {
  it('pins the focus at the centre and keeps the partners 48 points inside the canvas', () => {
    const answer = network(
      [{ id: 2, shared: 9 }, { id: 3, shared: 4 }, { id: 4, shared: 1 }, { id: 5, shared: 6 }],
      [[1, 2, 9], [1, 3, 4], [1, 4, 1], [1, 5, 6], [2, 3, 2]],
    );
    const size = { width: 700, height: 520 };
    const places = networkLayout(answer, size, false);
    expect(places.get(1)).toEqual({ x: 350, y: 260 });
    for (const id of [2, 3, 4, 5]) {
      const place = places.get(id);
      expect(place && place.x >= 48 && place.x <= 652 && place.y >= 48 && place.y <= 472).toBe(true);
    }
    // The same layout each time, as the app's physics is deterministic.
    expect(networkLayout(answer, size, false)).toEqual(places);
    // Reduce Motion settles at once, in one run of three hundred iterations.
    expect(networkLayout(answer, size, true)).toEqual(
      runPhysics([1, 2, 3, 4, 5], 1, answer.edges, new Map([
        [1, { x: 350, y: 260 }],
        ...[2, 3, 4, 5].map((id, i) => [id, { x: 350 + 182 * Math.cos((2 * Math.PI * i) / 4), y: 260 + 182 * Math.sin((2 * Math.PI * i) / 4) }] as const),
      ]), size, 300),
    );
  });

  it('sizes the discs and the edges as the app draws them', () => {
    const answer = network([{ id: 2, shared: 10 }, { id: 3, shared: 5 }], [[1, 2, 10], [2, 3, 5]]);
    expect(nodeRadius(answer, 1)).toBe(26);
    expect(nodeRadius(answer, 2)).toBe(22);
    expect(nodeRadius(answer, 3)).toBe(17);
    expect(nodeRadius(answer, 3, 3)).toBe(20);
    expect(edgeStyle(answer, 10)).toEqual({ width: 4, opacity: 0.7 });
    expect(edgeStyle(answer, 5)).toEqual({ width: 2.25, opacity: 0.45 });
  });
});
