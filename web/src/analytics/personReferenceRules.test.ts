import { parse, View } from 'vega';
import { compile, type TopLevelSpec } from 'vega-lite';
import { describe, expect, it } from 'vitest';
import type { CrossReferenceAnswer } from '../api/crossReferenceAnalytics';
import type { NetworkAnswer, PersonAnswer } from '../api/personAnalytics';
import { cutOff, drawnAxes, drawnKey, drawnNumbers, overlap } from '../test/figure';
import { type ChartSpec, chartPalette, inColumn } from './analyticsRules';
import {
  comparedPeople,
  edgeStyle,
  heatOpacity,
  keptPerson,
  matrixSpec,
  networkLayout,
  nodeRadius,
  personColor,
  personKept,
  personRankingSpec,
  personShapes,
  referenceRankingSpec,
  relationshipSpec,
  runPhysics,
  samePerson,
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
      .toEqual(expect.objectContaining({ people: ['3', '9', '4', '5', '6'], mode: 'network', decade: 'on', values: 'percentOfDocuments', focus: '12', from: 1960 }));
    expect(validatePeopleSearch({ people: 'abc', mode: 'grid', values: 'raw', from: '60' })).toEqual(
      expect.objectContaining({ people: undefined, mode: undefined, values: undefined, from: undefined }),
    );
    expect(validateCrossReferenceSearch({ outDegree: 'on', volumes: ['frus1961-63v06', ''], to: '1963' })).toEqual(
      expect.objectContaining({ outDegree: 'on', volumes: ['frus1961-63v06'], to: 1963 }),
    );
  });
});

describe('a person an address keeps', () => {
  const kissinger = { rollupId: 25, name: 'Kissinger, Henry A.' };

  it('has their number and their name, and in an address made before S42a the number alone', () => {
    expect(keptPerson(kissinger)).toBe('25 Kissinger, Henry A.');
    expect(personKept('25 Kissinger, Henry A.')).toEqual(kissinger);
    expect(personKept(keptPerson({ rollupId: 25 }))).toEqual({ rollupId: 25 });
    expect(
      validatePeopleSearch({
        people: [' 025  Kissinger, Henry A. ', '25 Kissinger, Henry A.', '25', 'Kissinger, Henry A.', '25Kissinger', `7 ${'a'.repeat(201)}`],
        focus: ['43 Rusk, David Dean', '9'],
        trail: ['7', '25 Kissinger, Henry A.', 'x'],
      }),
    ).toEqual(expect.objectContaining({ people: ['25 Kissinger, Henry A.', '25'], focus: '43 Rusk, David Dean', trail: ['7', '25 Kissinger, Henry A.'] }));
    expect(validatePeopleSearch({ trail: Array.from({ length: 60 }, (_, index) => String(index)) }).trail).toEqual(
      Array.from({ length: 50 }, (_, index) => String(index + 10)),
    );
  });

  it('is someone by their number and their name, and whoever has the number where it has no name', () => {
    expect(samePerson(kissinger, { ...kissinger })).toBe(true);
    // The number is someone else's in an index with another volume, and the name can be two people's in one.
    expect(samePerson(kissinger, { rollupId: 25, name: 'King, Martin Luther, Jr.' })).toBe(false);
    expect(samePerson(kissinger, { rollupId: 26, name: 'Kissinger, Henry A.' })).toBe(false);
    expect(samePerson(kissinger, { rollupId: 25 })).toBe(true);
  });

  it('is compared as the index has them now, once the answer is for those the address keeps', () => {
    const now = { rollupId: 26, name: 'Kissinger, Henry A.' };
    const answer = { asked: ['25 Kissinger, Henry A.', '9 Baker, Lewis'], comparison: { people: [now] } };
    expect(comparedPeople(['25 Kissinger, Henry A.', '9 Baker, Lewis'], answer)).toEqual([now]);
    // The last answer still, while someone added is computed.
    expect(comparedPeople(['26 Kissinger, Henry A.', '43'], answer)).toEqual([now, { rollupId: 43 }]);
    expect(comparedPeople([], answer)).toEqual([]);
  });

  it('keeps its bar at full strength in the ranking, and whoever has their number now does not', () => {
    const answer = {
      ranking: { rows: [{ ...kissinger, axisLabel: 'Kissinger', documents: 3 }, { rollupId: 26, name: 'Klein, Julius', axisLabel: 'Klein', documents: 2 }] },
    } as unknown as PersonAnswer;
    const dimmed = (compared: { rollupId: number; name?: string }[]) =>
      (personRankingSpec(answer, { person: '', documents: '', description: '' }, false, compared) as { data: { values: { dimmed?: boolean }[] } }).data.values.map((row) => row.dimmed);
    expect(dimmed([])).toEqual([false, false]);
    expect(dimmed([kissinger])).toEqual([false, true]);
    expect(dimmed([{ rollupId: 26, name: 'Kissinger, Henry A.' }])).toEqual([true, true]);
    expect(dimmed([{ rollupId: 26 }])).toEqual([true, false]);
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
  it('keeps its key under the plot, which keeps most of the column, and counts in whole documents', async () => {
    const people = ['Khrushchev, Nikita Sergeyevich', 'Kennedy, John F.', 'Thompson, Llewellyn E., Jr.'].map((name, index) => ({ rollupId: index + 1, name }));
    const points = people.flatMap(({ rollupId, name }) => [1961, 1962].map((period) => ({ rollupId, name, period, value: rollupId })));
    const answer = {
      chartYears: { start: 1961, end: 1963 },
      comparison: {
        people, points, lines: points.map((point) => ({ ...point, stretch: `${point.rollupId}/0` })), isNormalized: false, byDecade: false,
        xAxisLabel: 'Year', valueAxisLabel: 'Documents',
      },
    } as unknown as PersonAnswer;
    const spec = trajectorySpec(answer, { person: 'Person', description: '' }, false);
    const { plot } = await drawnNumbers(spec, 288);
    expect(plot).toBeGreaterThan(288 * 0.6);
    const axes = await drawnAxes(spec, 288);
    const years = axes.find((axis) => axis.title?.text === 'Year')!;
    const key = await drawnKey(spec, 288);
    // One key, whose colours and shapes are each person's.
    expect(key.map((name) => name.text)).toEqual(people.map((person) => person.name));
    for (const name of key) expect(name.top, name.text).toBeGreaterThan(years.title!.bottom);
    const documents = axes.find((axis) => axis.title?.text === 'Documents')!;
    expect(documents.names.map((name) => name.text)).toEqual(['0', '1', '2', '3']);
  });
});

/** What `spec` draws 600 wide, as SVG, and the numbers its scales give each place of the plot. */
async function drawn(spec: ChartSpec) {
  const view = new View(parse(compile(inColumn({ ...spec, width: 600 }, 600) as unknown as TopLevelSpec).spec), { renderer: 'none' });
  await view.runAsync();
  const svg = new DOMParser().parseFromString(await view.toSVG(), 'image/svg+xml').documentElement;
  const at = (axis: 'x' | 'y', place: number) => Math.round((view.scale(axis) as unknown as { invert(place: number): number }).invert(place) * 100) / 100;
  /** Each line's corners, in the chart's own numbers. */
  const lines = [...svg.querySelectorAll('.mark-line.role-mark path')].map((path) =>
    [...(path.getAttribute('d') ?? '').matchAll(/[ML](-?[\d.e-]+),(-?[\d.e-]+)/g)].map(([, x, y]) => [at('x', Number(x)), at('y', Number(y))]),
  );
  const marks = [...svg.querySelectorAll('.mark-symbol.role-mark path')];
  return { lines, marks: marks.map((mark) => mark.getAttribute('aria-label') ?? ''), shapes: new Set(marks.map((mark) => mark.getAttribute('d'))).size };
}

describe('the charts of people over time', () => {
  const people = [{ rollupId: 9, name: 'Khrushchev' }, { rollupId: 4, name: 'Kennedy' }];
  const answer = (fields: Partial<PersonAnswer['comparison']>, chartYears = { start: 1950, end: 1956 }) =>
    ({ chartYears, comparison: { people, points: [], lines: [], isNormalized: false, byDecade: false, xAxisLabel: 'Year', valueAxisLabel: 'Documents', ...fields } }) as unknown as PersonAnswer;

  it('draw a line at zero where a document could have named the person, and break it where the editors tagged no one', async () => {
    const at = (rollupId: number, name: string) => (period: number, value: number, run: number) => ({ rollupId, name, period, value, stretch: `${rollupId}/${run}` });
    const khrushchev = at(9, 'Khrushchev');
    const kennedy = at(4, 'Kennedy');
    const { lines, marks } = await drawn(
      trajectorySpec(
        answer({
          points: [khrushchev(1950, 4, 0), khrushchev(1952, 2, 0), khrushchev(1955, 3, 1), kennedy(1955, 1, 0)],
          lines: [khrushchev(1950, 4, 0), khrushchev(1951, 0, 0), khrushchev(1952, 2, 0), khrushchev(1955, 3, 1), khrushchev(1956, 0, 1), kennedy(1955, 1, 0), kennedy(1956, 0, 0)],
        }),
        { person: 'Person', description: '' },
        false,
      ),
    );
    expect(lines).toHaveLength(3);
    expect(lines).toContainEqual([[1950, 4], [1951, 0], [1952, 2]]);
    expect(lines).toContainEqual([[1955, 3], [1956, 0]]);
    expect(lines).toContainEqual([[1955, 1], [1956, 0]]);
    // A mark for each year that names a person, and none for a zero.
    expect(marks).toHaveLength(4);
  });

  it('mark each of the five people the comparison holds with a shape of their own', async () => {
    const five = ['One', 'Two', 'Three', 'Four', 'Five'].map((name, index) => ({ rollupId: index + 1, name }));
    const points = five.map(({ rollupId, name }) => ({ rollupId, name, period: 1950 + rollupId, value: 2 }));
    const { marks, shapes } = await drawn(trajectorySpec(answer({ people: five, points }), { person: 'Person', description: '' }, false));
    expect(marks).toHaveLength(5);
    expect(shapes).toBe(5);
    expect(personShapes).toHaveLength(5);
  });

  it('write a share under one percent in full', async () => {
    const points = [{ rollupId: 9, name: 'Khrushchev', period: 1950, value: 0.0004 }];
    const spec = trajectorySpec(answer({ points, isNormalized: true, valueAxisLabel: '% of documents' }), { person: 'Person', description: '' }, false);
    const shares = (await drawnAxes(spec, 600)).find((axis) => axis.title?.text === '% of documents')!.names.map((name) => name.text);
    expect(shares[0]).toBe('0%');
    expect(new Set(shares).size).toBe(shares.length);
    for (const share of shares.slice(1)) expect(Number(share.replace('%', '')), share).toBeGreaterThan(0);
  });

  it('set a decade’s bar about its first year, on an axis that names decades alone', async () => {
    const byDecade = {
      ...answer({ byDecade: true, periodLabel: 'Decade' }, { start: 1945, end: 1965 }),
      relationship: { points: [{ period: 1950, coMentions: 3 }, { period: 1960, coMentions: 1 }], xAxisLabel: 'Decade', valueAxisLabel: 'Shared documents' },
    } as unknown as PersonAnswer;
    const spec = relationshipSpec(byDecade, '', false);
    expect((spec.data as { values: unknown[] }).values).toEqual([
      { period: 1950, coMentions: 3, from: 1946, to: 1954 },
      { period: 1960, coMentions: 1, from: 1956, to: 1964 },
    ]);
    for (const each of [spec, trajectorySpec(answer({ byDecade: true, xAxisLabel: 'Decade' }, { start: 1945, end: 1965 }), { person: 'Person', description: '' }, false)]) {
      const decades = (await drawnAxes(each, 600)).find((axis) => axis.title?.text === 'Decade')!;
      expect(decades.names.map((name) => name.text)).toEqual(['1950', '1960']);
    }
    // A year's bar runs to the next year, the last's past the years asked.
    const byYear = { ...byDecade, chartYears: { start: 1950, end: 1960 }, comparison: { ...byDecade.comparison, byDecade: false } } as PersonAnswer;
    expect((relationshipSpec(byYear, '', false).data as { values: unknown[] }).values).toEqual([
      { period: 1950, coMentions: 3, from: 1950, to: 1951 },
      { period: 1960, coMentions: 1, from: 1960, to: 1961 },
    ]);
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
