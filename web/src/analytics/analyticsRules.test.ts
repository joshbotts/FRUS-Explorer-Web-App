// Corpus Analytics' and Chronology's rules in the browser (PLAN's S24f): the palette, the year fields' bounds, the
// axis menu's sections, the scope menu's choices, the addresses, and the charts drawn from the server's series.
import { describe, expect, it } from 'vitest';
import type { AnalyticsContext, AnalyticsPlate, ChronologyAnswer, CorpusAnswer } from '../api/analytics';
import { corpusParams } from '../api/analytics';
import type { VolumeScope } from '../api/searchSets';
import { cutOff, drawnAxes, drawnNumbers, drawnShapes, overlap } from '../test/figure';
import {
  addressScope,
  axisSections,
  breakdownSpec,
  chartPalette,
  chronologySpec,
  clampEnd,
  clampStart,
  corpusSpec,
  figureSpec,
  otherGray,
  scopeFields,
  scopeGroups,
  scopeValue,
  seriesColor,
  shareText,
  shortListPlace,
  stackedPeriodSpec,
  validateChronologySearch,
  validateCorpusSearch,
  wrapped,
} from './analyticsRules';

function answer(fields: Partial<CorpusAnswer> = {}): CorpusAnswer {
  return {
    term: 'cold',
    axis: 'byYear',
    axisLabel: 'By Year',
    state: 'chart',
    figureTitle: '“cold” — by Year',
    valueAxisLabel: 'Documents',
    periodLabel: 'Year',
    measure: { chosen: 'documents', effective: 'documents', applies: true, available: true },
    values: { chosen: 'raw', applies: true, enabled: true, isNormalized: false },
    years: { start: 1960, end: 1965, isCustom: true, applies: true },
    scope: { label: 'Whole corpus' },
    colors: 8,
    segments: [
      { period: 1962, seriesKey: 'frus1961-63v06', count: 3, plotted: 3 },
      { period: 1961, seriesKey: 'frus1961-63v06', count: 2, plotted: 2 },
      { period: 1962, seriesKey: '__other__', count: 1, plotted: 1 },
      { period: 1963, seriesKey: 'frus1961-63v06', count: 4 },
    ],
    series: [
      { key: 'frus1961-63v06', title: 'Kennedy-Khrushchev · 1961-63 v06', total: 5, totalLabel: '5 docs', isOther: false },
      { key: '__other__', title: 'Other volumes', total: 1, totalLabel: '1 docs', isOther: true },
    ],
    curve: [
      { period: 1961, value: 2, run: 0 },
      { period: 1962, value: 4, run: 0 },
    ],
    points: [],
    bars: [],
    matchedDocumentCount: 6,
    table: { title: '“cold” — by Year', columns: ['Term', 'Year', 'Matching documents'], rows: [['cold', '1961', '2']] },
    ...fields,
  };
}

const context: AnalyticsContext = {
  floorYear: 1861,
  corpusMaxYear: 1992,
  earliestYear: 1776,
  chronologyFrom: '1991-12-31',
  chronologyTo: '1992-12-31',
  presets: [{ label: 'Abraham Lincoln (1861–1865)', start: 1861, end: 1865 }],
  colorCounts: [6, 7, 8, 9, 10, 11, 12],
  defaultColors: 8,
  indexedVolumeCount: 3,
  subseries: [
    { name: '1894', volumes: [{ id: 'frus1894Nicaragua', title: 'Affairs in Nicaragua' }] },
    { name: '1961-63', volumes: [{ id: 'frus1961-63v06', title: 'Kennedy-Khrushchev Exchanges' }] },
  ],
  topics: [
    {
      label: 'Arms Control',
      items: [
        { subcategory: 'Nuclear Testing', label: 'Nuclear Testing (1 of 2 indexed)', indexed: 1, total: 2 },
        { subcategory: 'Chemical', label: 'Chemical — none indexed yet', indexed: 0, total: 4 },
      ],
    },
  ],
};

describe('the palette', () => {
  it('is the app’s twelve system colours, the folded Other grey', () => {
    expect(chartPalette).toHaveLength(12);
    expect(seriesColor('frus1961-63v06', 0)).toBe('#007AFF');
    expect(seriesColor('x', 13)).toBe(chartPalette[1]);
    expect(seriesColor('__other__', 0)).toBe(otherGray);
  });
});

describe('the year fields', () => {
  it('clamp a start into 1776 to the end, an end into the start to the corpus’s last year', () => {
    expect(clampStart(1700, 1950, 1776)).toBe(1776);
    expect(clampStart(1960, 1950, 1776)).toBe(1950);
    expect(clampEnd(1940, 1950, 1992)).toBe(1950);
    expect(clampEnd(2020, 1950, 1992)).toBe(1992);
  });
});

describe('the axis menu', () => {
  it('has the app’s two sections, the date-based axes over time', () => {
    const sections = axisSections();
    expect(sections.map((section) => section.label)).toEqual(['Over time', 'Broken down by']);
    expect(sections[0]?.axes).toEqual(['byDecade', 'byYear', 'byMonth', 'byDay']);
    expect(sections[1]?.axes).toEqual(['bySubseries', 'byVolume']);
  });
});

describe('the scope menu', () => {
  const scopes: VolumeScope[] = [
    { id: 'B', name: 'Berlin', volumeIds: ['frus1961-63v06', 'frus1958-60v08'], indexedVolumeIds: ['frus1961-63v06'], cataloguedCount: 2 } as VolumeScope,
    { id: 'A', name: 'Asia', volumeIds: ['frus1964-68v01'], cataloguedCount: 1 } as VolumeScope,
  ];

  it('offers the whole corpus, the user’s scopes, the subseries, the topics and, last, each subseries’s volumes (S37b)', () => {
    const groups = scopeGroups(context, scopes);
    expect(groups.map((group) => group.label)).toEqual(['', 'My Volume Scopes', 'By Subseries', 'Arms Control', '1894', '1961-63']);
    // The long lists folded, as the app's submenus are (S38f): By Subseries one list, By Subject a list a category, under
    // its section's title, and By Volume a list a subseries, its volumes found by their ids too.
    expect(groups.map((group) => group.fold)).toEqual([undefined, undefined, 'By Subseries', 'By Subject', 'By Volume', 'By Volume']);
    expect(groups[3]?.foldNote).toBe('Subjects — experimental');
    expect(groups[4]?.options.map((option) => option.also)).toEqual(['frus1894Nicaragua']);
    // The user's scopes by name, one with indexed members chosen by them, one with none disabled.
    const custom = groups[1]?.options ?? [];
    expect(custom.map((option) => option.label)).toEqual(['Asia — none indexed yet', 'Berlin (1 of 2 indexed)']);
    expect(custom[0]?.disabled).toBe(true);
    expect(custom[1]?.scope).toEqual({ kind: 'volumes', volumeIds: ['frus1961-63v06'], label: 'Berlin' });
    // A topic none of whose volumes is indexed is disabled, as the app's menu disables it.
    expect(groups[3]?.options.map((option) => option.disabled ?? false)).toEqual([false, true]);
  });

  it('has a place for a host’s short list after the user’s scopes and before the long lists (S37b)', () => {
    for (const [each, first] of [[scopes, ['', 'My Volume Scopes', 'Administration', 'By Subseries']], [undefined, ['', 'Administration', 'By Subseries']]] as const) {
      const groups = scopeGroups(context, each ? [...each] : undefined, 'series');
      groups.splice(shortListPlace(groups), 0, { label: 'Administration', options: [] });
      expect(groups.map((group) => group.label).slice(0, first.length)).toEqual(first);
    }
  });

  it('leaves out My Volume Scopes without scopes, and finds a scope again by its value', () => {
    expect(scopeGroups(context, undefined).some((group) => group.label === 'My Volume Scopes')).toBe(false);
    const scope = { kind: 'topic' as const, category: 'Arms Control', subcategory: 'Nuclear Testing' };
    expect(scopeGroups(context, undefined).flatMap((group) => group.options).find((option) => option.value === scopeValue(scope))?.scope).toEqual(scope);
    expect(scopeValue(undefined)).toBe('whole');
  });

  it('names the scope with nothing narrowed as the app’s bar does where it is drawn (FRUS-Explorer#2187)', () => {
    // The volumes indexed, unless the page's population is the series, as Archival Analytics' and the map's are.
    expect(scopeGroups(context, undefined)[0]?.options[0]?.label).toBe('All indexed volumes');
    expect(scopeGroups(context, undefined, 'series')[0]?.options[0]?.label).toBe('Whole corpus');
  });
});

describe('the addresses', () => {
  it('keep what fits and drop the rest', () => {
    expect(validateCorpusSearch({ term: 'cold', axis: 'byWeek', measure: 'occurrences', values: 'percent', from: '1950', to: 'x', colors: '13' }))
      .toMatchObject({ term: 'cold', axis: undefined, measure: 'occurrences', values: undefined, from: 1950, to: undefined, colors: undefined });
    expect(validateChronologySearch({ from: '1969-01-01', to: '1969-12-31', order: 'newest', chart: 'hidden', colors: '6' }))
      .toEqual({ from: '1969-01-01', to: '1969-12-31', order: 'newest', colors: 6, series: undefined, chart: 'hidden' });
    expect(validateChronologySearch({ from: '1969-01-01' })).toMatchObject({ from: undefined, to: undefined });
    // The term as the server takes it, its spaces trimmed, and none for spaces alone.
    expect(validateCorpusSearch({ term: ' cold war ' }).term).toBe('cold war');
    expect(validateCorpusSearch({ term: '   ' }).term).toBeUndefined();
  });

  it('carry a scope both ways, and as the routes read it', () => {
    const scope = { kind: 'volumes' as const, volumeIds: ['a', 'b'], label: 'Mine' };
    expect(addressScope({ ...scopeFields(scope) })).toEqual(scope);
    expect(scopeFields(undefined)).toEqual({ subseries: undefined, volume: undefined, topic: undefined, subtopic: undefined, volumes: undefined, scopeLabel: undefined });
    const params = corpusParams({ term: 'cold war', axis: 'byYear', measure: 'documents', values: 'raw', from: 1950, scope });
    expect(params.toString()).toBe('term=cold+war&axis=byYear&measure=documents&values=raw&from=1950&volumes=a&volumes=b&scopeLabel=Mine');
  });
});

describe('the charts', () => {
  it('stack By Year’s segments in the legend’s order, leave out a period with no share, and draw the curve over their middles', () => {
    const spec = stackedPeriodSpec(answer(), { fitLine: true, dark: false }) as { layer: { data: { values: Record<string, unknown>[] } }[] };
    const bars = spec.layer[0]?.data.values ?? [];
    expect(bars).toEqual([
      expect.objectContaining({ start: 1961, end: 1962, y0: 0, y1: 2, series: 'frus1961-63v06' }),
      expect.objectContaining({ start: 1962, end: 1963, y0: 0, y1: 3, series: 'frus1961-63v06' }),
      expect.objectContaining({ start: 1962, end: 1963, y0: 3, y1: 4, series: '__other__', volume: 'Other volumes' }),
    ]);
    expect(spec.layer[1]?.data.values).toEqual([
      { x: 1961.5, y: 2, run: 0 },
      { x: 1962.5, y: 4, run: 0 },
    ]);
    const uncurved = stackedPeriodSpec(answer(), { fitLine: false, dark: false }) as { layer: unknown[] };
    expect(uncurved.layer).toHaveLength(1);
  });

  it('take the curve to zero in a year that held documents of which none matched, and break it where a year held none', async () => {
    const chart = answer({
      years: { start: 1950, end: 1959, isCustom: true, applies: true },
      segments: [1950, 1953, 1957].map((period) => ({ period, seriesKey: 'frus1961-63v06', count: 2, plotted: 2 })),
      curve: [
        { period: 1950, value: 2, run: 0 },
        { period: 1951, value: 0, run: 0 },
        { period: 1952, value: 0, run: 0 },
        { period: 1953, value: 2, run: 0 },
        { period: 1956, value: 0, run: 1 },
        { period: 1957, value: 2, run: 1 },
      ],
    });
    const { lines, marks } = await drawnShapes(stackedPeriodSpec(chart, { fitLine: true, dark: false }), 640);
    expect(marks).toHaveLength(3);
    const floor = Math.max(...lines.flat().map((point) => point.y));
    // Down to the axis at once and along it, not across it from one match to the next.
    expect(lines.map((line) => line.map((point) => (point.y === floor ? 'zero' : 'matched')))).toEqual([['matched', 'zero', 'zero', 'matched'], ['zero', 'matched']]);
    // Each match's point is over the middle of its bar.
    const matched = lines.flat().filter((point) => point.y !== floor);
    marks.forEach((bar, index) => expect(Math.abs((bar.left + bar.right) / 2 - matched[index]!.x)).toBeLessThanOrEqual(1));
  });

  it('draw a decade’s bar about its first year, under its label, over an axis of whole decades', async () => {
    // The years chosen start and end partway through a decade, and By Decade counts each whole one.
    const chart = answer({
      axis: 'byDecade',
      periodLabel: 'Decade',
      years: { start: 1953, end: 1961, isCustom: true, applies: true },
      decadeAxis: { start: 1945, end: 1965, decades: [1950, 1960] },
      segments: [
        { period: 1950, seriesKey: 'frus1961-63v06', count: 1, plotted: 1 },
        { period: 1960, seriesKey: 'frus1961-63v06', count: 3, plotted: 3 },
      ],
      curve: [
        { period: 1950, value: 1, run: 0 },
        { period: 1960, value: 3, run: 0 },
      ],
    });
    const spec = corpusSpec(chart, { fitLine: true, dark: false }) as { layer: { data: { values: Record<string, unknown>[] } }[] };
    expect(spec.layer[0]?.data.values).toEqual([
      expect.objectContaining({ period: 1950, start: 1946, end: 1954 }),
      expect.objectContaining({ period: 1960, start: 1956, end: 1964 }),
    ]);
    const { lines, marks } = await drawnShapes(spec, 640);
    const decades = (await drawnAxes(spec, 640)).find((axis) => axis.title?.text === 'Decade')!;
    expect(decades.names.map((name) => name.text)).toEqual(['1950', '1960']);
    decades.names.forEach((name, index) => {
      const middle = (marks[index]!.left + marks[index]!.right) / 2;
      expect(Math.abs((name.left + name.right) / 2 - middle), `${name.text}’s label under its bar`).toBeLessThanOrEqual(2);
      expect(Math.abs(lines[0]![index]!.x - middle), `the curve over ${name.text}’s bar`).toBeLessThanOrEqual(1);
    });
  });

  it('leave out a decade’s label that has no room, and never cut one short', async () => {
    const decades = Array.from({ length: 22 }, (_, index) => 1770 + index * 10);
    const chart = answer({ axis: 'byDecade', periodLabel: 'Decade', decadeAxis: { start: 1765, end: 1985, decades }, curve: [], segments: [{ period: 1960, seriesKey: 'frus1961-63v06', count: 3, plotted: 3 }] });
    const shown = async (width: number) => (await drawnAxes(corpusSpec(chart, { fitLine: false, dark: false }), width)).find((axis) => axis.title?.text === 'Decade')!.names;
    expect(await shown(1_200)).toHaveLength(22);
    const few = await shown(300);
    expect(few.length).toBeLessThan(22);
    for (const name of few) expect(name.text).toMatch(/^1[789]\d0$/);
    few.slice(1).forEach((name, index) => expect(overlap(few[index]!, name)).toBe(false));
  });

  it('write a share in full on the axis, and beside a bar as the table does', async () => {
    const shares = (plotted: number) =>
      corpusSpec(
        answer({
          values: { chosen: 'percentOfDocuments', applies: true, enabled: true, isNormalized: true },
          valueAxisLabel: '% of documents',
          segments: [{ period: 1962, seriesKey: 'frus1961-63v06', count: 3, plotted }],
          curve: [],
        }),
        { fitLine: false, dark: false },
      );
    const labels = async (plotted: number) => (await drawnAxes(shares(plotted), 640)).find((axis) => axis.title?.text === '% of documents')!.names.map((name) => name.text);
    // A term in few of a year's documents has an axis of small shares, each of which one decimal would write as 0.
    const small = await labels(0.012);
    expect(small).toContain('0%');
    expect(small).toContain('0.01%');
    expect(new Set(small).size).toBe(small.length);
    expect(await labels(100)).toContain('100%');
    const value = (plotted: number) => (shares(plotted) as { layer: { data: { values: Record<string, unknown>[] } }[] }).layer[0]?.data.values[0]?.value;
    expect([12.5, 12.25, 100, 2, 0.1449, 0.00713].map(value)).toEqual(['12.5', '12.2', '100', '2', '0.14', '0.0071']);
    expect(shareText(0)).toBe('0');
  });

  it('mark By Month’s and By Day’s matches alone, and take their curve to zero between them', async () => {
    const chart = (axis: 'byMonth' | 'byDay') =>
      answer({
        axis,
        periodLabel: axis === 'byMonth' ? 'Month' : 'Date',
        years: { start: 1961, end: 1961, isCustom: true, applies: true },
        segments: [],
        series: [],
        curve: [],
        points: (axis === 'byMonth' ? ['1961-01', '1961-02', '1961-05', '1961-09'] : ['1961-01-03', '1961-01-04', '1961-01-05', '1961-09-01']).map((label, index) => ({
          label,
          count: [4, 0, 2, 1][index]!,
          run: [0, 0, 0, 1][index]!,
        })),
      });
    for (const axis of ['byMonth', 'byDay'] as const) {
      const { lines, marks } = await drawnShapes(corpusSpec(chart(axis), { fitLine: true, dark: false }), 640);
      expect(marks, axis).toHaveLength(3);
      expect(lines.map((line) => line.length), axis).toEqual([3, 1]);
      const heights = lines[0]!.map((point) => point.y);
      expect(heights[1], axis).toBe(Math.max(...lines.flat().map((point) => point.y)));
      expect(heights[1], axis).toBeGreaterThan(heights[2]!);
      expect((await drawnShapes(corpusSpec(chart(axis), { fitLine: false, dark: false }), 640)).lines, axis).toEqual([]);
    }
  });

  it('draw a curve with no rise over a bar and no dip below zero', () => {
    // `monotone`, which stays between the points it joins: `catmull-rom` rises past them.
    const curve = (spec: unknown) => (spec as { layer: { mark: { type: string; interpolate?: string } }[] }).layer.filter((layer) => layer.mark.type === 'line').map((layer) => layer.mark.interpolate);
    const points = [
      { label: '1961-01', count: 4, run: 0 },
      { label: '1961-02', count: 0, run: 0 },
    ];
    expect(curve(corpusSpec(answer(), { fitLine: true, dark: false }))).toEqual(['monotone']);
    expect(curve(corpusSpec(answer({ axis: 'byMonth', points }), { fitLine: true, dark: false }))).toEqual(['monotone']);
  });

  it('draw a breakdown’s bars in the server’s order, each with its index for its drill', () => {
    const spec = breakdownSpec(answer({ axis: 'bySubseries', bars: [{ label: '1961-63', count: 4, volumeIds: ['frus1961-63v06'] }, { label: '1894', count: 1, volumeIds: [] }] }), { dark: false }) as {
      data: { values: unknown[] }; height: number;
    };
    expect(spec.data.values).toEqual([{ label: '1961-63', count: 4, index: 0 }, { label: '1894', count: 1, index: 1 }]);
    expect(spec.height).toBe(240);
  });

  it('write a breakdown’s axis title clear of its names, however long they are', async () => {
    const label = 'Foreign Relations of the United States, 1961–1963, Volume VI, Kennedy-Khrushchev Exchanges';
    const spec = breakdownSpec(answer({ axis: 'byVolume', periodLabel: 'Volume', bars: [{ label, count: 2, volumeIds: ['frus1961-63v06'] }] }), { dark: false });
    const volumes = (await drawnAxes(spec, 900)).find((axis) => axis.title?.text === 'Volume')!;
    expect(volumes.names.map((name) => name.text)).toEqual([label]);
    // The name is as long as the axis lets one be, past the 200 pixels at which Vega would put the title.
    expect(volumes.names[0]!.right - volumes.names[0]!.left).toBeGreaterThan(200);
    expect(overlap(volumes.title!, volumes.names[0]!)).toBe(false);
  });

  it('write a breakdown’s counts and its axis’s numbers whole, however wide the column is', async () => {
    const bars = [1_640, 598, 1].map((count, index) => ({ label: `Foreign Relations of the United States, 1961–1963, Volume ${index + 1}`, count, volumeIds: [] }));
    const spec = breakdownSpec(answer({ axis: 'byVolume', periodLabel: 'Volume', bars }), { dark: false });
    for (let width = 160; width <= 900; width += 20) expect(await cutOff(spec, width), `${width} wide`).toEqual([]);
    expect((await drawnNumbers(spec, 900)).numbers.map((number) => number.text)).toEqual(['1,640', '598', '1']);
  });

  it('say each bar’s and each dot’s count with its thousands set apart, as the app writes them', async () => {
    const says = async (spec: ReturnType<typeof corpusSpec>) => (await drawnShapes(spec, 640)).marks[0]?.says;
    const years = { start: 1961, end: 1961, isCustom: true, applies: true };
    const segments = [{ period: 1961, seriesKey: 'frus1961-63v06', count: 1_640, plotted: 1_640 }];
    const volume = 'Kennedy-Khrushchev · 1961-63 v06';
    expect(await says(corpusSpec(answer({ years, segments }), { fitLine: false, dark: false }))).toEqual({ Year: '1961', Volume: volume, Documents: '1,640' });
    const points = [{ label: '1961-02', count: 1_640, run: 0 }];
    expect(await says(corpusSpec(answer({ axis: 'byMonth', periodLabel: 'Month', years, points }), { fitLine: false, dark: false }))).toEqual({ Month: '1961-02', Documents: '1,640' });
    const bars = [{ label: '1961-63', count: 1_640, volumeIds: [] }];
    expect(await says(corpusSpec(answer({ axis: 'bySubseries', periodLabel: 'Subseries', bars }), { fitLine: false, dark: false }))).toEqual({ Subseries: '1961-63', Documents: '1,640' });
    const chronology = {
      granularity: 'year',
      domainFrom: '1961-01-01',
      domainTo: '1961-12-31',
      buckets: [{ key: '1961', label: '1961', date: '1961-01-01', segments: [{ seriesKey: 'v', count: 1_640 }], total: 1_640 }],
      series: [{ key: 'v', title: 'V', total: 1_640, totalPhrase: '1,640 documents', isOther: false }],
    } as ChronologyAnswer;
    expect(await says(chronologySpec(chronology, { dark: false }))).toEqual({ Date: '1961', Volume: 'V', Documents: '1,640' });
  });

  it('draw Chronology’s buckets stacked by volume over the range rounded out', () => {
    const chronology = {
      granularity: 'month',
      domainFrom: '1962-01-01',
      domainTo: '1962-03-31',
      buckets: [{ key: '1962-02', label: 'February 1962', date: '1962-02-01', segments: [{ seriesKey: 'v', count: 2 }], total: 2 }],
      series: [{ key: 'v', title: 'V', total: 2, totalPhrase: '2 documents', isOther: false }],
    } as ChronologyAnswer;
    const spec = chronologySpec(chronology, { dark: false }) as { data: { values: Record<string, unknown>[] }; encoding: { x: { timeUnit: string; scale: { domain: unknown[] } } } };
    expect(spec.data.values).toEqual([{ date: '1962-02-01', bucket: '1962-02', label: 'February 1962', series: 'v', volume: 'V', count: 2, order: 0 }]);
    expect(spec.encoding.x.timeUnit).toBe('utcyearmonth');
    expect(spec.encoding.x.scale.domain).toEqual([
      { year: 1962, month: 1, date: 1, utc: true },
      { year: 1962, month: 3, date: 31, hours: 23, minutes: 59, seconds: 59, utc: true },
    ]);
  });
});

describe('the exported figure', () => {
  it('wraps a caption line at spaces', () => {
    expect(wrapped('one two three four', 9)).toEqual(['one two', 'three', 'four']);
    expect(wrapped('', 9)).toEqual(['']);
  });

  it('carries the plate’s title and facts above the chart and its other lines below', () => {
    const plate: AnalyticsPlate = {
      fileName: 'FRUS-Analytics-cold-by-Year-2026-11-14',
      lines: [
        { role: 'title', text: '“cold” — by Year' },
        { role: 'facts', text: 'Whole corpus · 1861–1992 · Raw count · FRUS Explorer for Teams 0.1 · Nov 14, 2026' },
        { role: 'caveat', text: 'Corpus: counts cover only the 3 volumes indexed on this server.' },
        { role: 'attribution', text: 'Public domain.' },
        { role: 'dataPointer', text: 'The underlying numbers are available as a CSV export.' },
      ],
      method: 'FRUS Explorer — analytics export',
      software: 'FRUS Explorer for Teams 0.1',
    };
    const spec = figureSpec(corpusSpec(answer(), { fitLine: true, dark: false }), plate, [{ title: 'V', label: 'V  5 docs', color: '#007AFF' }]) as {
      title: { text: string; subtitle: string[] };
      vconcat: { data?: { values: { text?: string }[] } }[];
    };
    expect(spec.title).toMatchObject({ text: '“cold” — by Year', subtitle: [plate.lines[1]?.text] });
    expect(spec.vconcat).toHaveLength(3);
    expect(spec.vconcat[2]?.data?.values.map((row) => row.text)).toEqual([plate.lines[2]?.text, plate.lines[3]?.text, plate.lines[4]?.text]);
  });
});
