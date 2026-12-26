import { compile, type TopLevelSpec } from 'vega-lite';
import { describe, expect, it } from 'vitest';
import type { AnalyticsPlate } from '../api/analytics';
import type { CollectionsAnswer, FlowEndpoint, LibraryAnswer } from '../api/archivalAnalytics';
import type { SeriesChart, SeriesDashboard } from '../api/aboutSeries';
import { figureSpec } from './analyticsRules';
import {
  bandsSpec,
  blockFrames,
  compositionSpec,
  custodianColors,
  defaultCycle,
  destinationWidth,
  diagramHeight,
  focusFrame,
  markdownRuns,
  markdownText,
  nodeOpacity,
  partyColors,
  provenanceColors,
  provenanceOrder,
  rankingSpec,
  ribbonOpacity,
  ribbonPath,
  sectorOpacity,
  sectorPath,
  seriesColors,
  seriesLegend,
  seriesSpec,
  spokeStyle,
  validateArchivalSearch,
  validateSeriesSearch,
} from './archivalRules';
import { cutOff, drawnAxes, drawnKey, drawnNumbers, overlap } from '../test/figure';

function endpoint(id: string, count: number, isRemainder = false): FlowEndpoint {
  return { id, label: id, category: 'lotFile', categoryName: 'State lot files', count, isRemainder, accessibilityValue: `${count} references`, hint: '' };
}

function chart(id: string, marks: SeriesChart['marks'], series: string[] = []): SeriesChart {
  return { id, title: id, caption: '', notes: [], xLabel: 'x', yLabel: 'y', legendTitle: series.length > 0 ? 'Legend' : undefined, marks, series, domain: [1861, 2026] };
}

describe('the flows diagram', () => {
  it('lays the destinations down the right-hand column, 44 points a row, as the app does', () => {
    expect(destinationWidth(1000)).toBe(340);
    expect(destinationWidth(500)).toBe(210);
    expect(destinationWidth(400)).toBeCloseTo(168);
    const frames = blockFrames([endpoint('a', 10), endpoint('b', 5)], 1000);
    expect(frames.get('a')).toEqual({ x: 660, y: 12, width: 340, height: 36 });
    expect(frames.get('b')).toEqual({ x: 660, y: 56, width: 340, height: 36 });
    expect(diagramHeight(2)).toBe(112);
    expect(diagramHeight(0)).toBe(68);
  });

  it('draws the focus block beside them, and each ribbon as thick as its share of the largest', () => {
    expect(focusFrame(2, 1000, 112)).toEqual({ x: 0, y: 12, width: 612, height: 80 });
    // Never shorter than 44 points, never narrower than 60.
    expect(focusFrame(0, 100, 68)).toEqual({ x: 0, y: 12, width: 60, height: 44 });
    const origin = { x: 0, y: 12, width: 100, height: 80 };
    const block = { x: 300, y: 12, width: 100, height: 36 };
    expect(ribbonPath(origin, block, 10, 10)).toBe('M 100 41 C 160 41 240 19 300 19 L 300 41 C 240 41 160 63 100 63 Z');
    // At least two points thick, however small its share.
    expect(ribbonPath(origin, block, 1, 1000)).toContain('M 100 51');
    expect([ribbonOpacity(true), ribbonOpacity(false)]).toEqual([0.55, 0.28]);
  });
});

describe('the network canvas', () => {
  it('draws each wedge a quarter turn from its start, deeper for the group selected', () => {
    expect(sectorPath({ x: 100, y: 100 }, 50, 0)).toBe('M 100 100 L 150 100 A 50 50 0 0 1 100 150 Z');
    expect(sectorOpacity(undefined, 'lotFile')).toBe(0.07);
    expect(sectorOpacity('lotFile', 'lotFile')).toBe(0.17);
    expect(sectorOpacity('lotFile', 'stateDepartment')).toBe(0.04);
  });

  it('draws stronger links darker and thicker, and a shown partner full', () => {
    expect(spokeStyle(1)).toEqual({ opacity: 0.65, width: 3.5 });
    expect(spokeStyle(0)).toEqual({ opacity: 0.2, width: 0.5 });
    expect([nodeOpacity(true), nodeOpacity(false)]).toEqual([1, 0.62]);
  });
});

describe('the colours', () => {
  it('are the app’s: the custodians’ tints, the provenance categories’, the parties’ and Swift Charts’ cycle', () => {
    expect(custodianColors).toEqual({ stateDepartment: '#007AFF', lotFile: '#30B0C7', presidentialLibrary: '#AF52DE', otherInstitution: '#FF9500' });
    expect(provenanceOrder).toHaveLength(11);
    expect(provenanceColors.foreignArchive).toBe(provenanceColors.centralDecimalFile);
    expect(partyColors).toEqual(['#FF3B30', '#007AFF', '#FF9500', '#8E8E93']);
    const regions = chart('trend', [], ['Europe', 'Near East', 'South & Central Asia', 'East Asia & Pacific', 'Sub-Saharan Africa', 'Western Hemisphere', 'Other / Dependencies']);
    expect(seriesColors('geography', regions)).toEqual(defaultCycle);
    expect(seriesColors('administrations', regions)).toBe(partyColors);
  });

  it('keys a figure by the series it draws alone', () => {
    const eras = chart('perYear', [{ x: '1990', y: 2, series: '1945–1990' }], ['Before 1900', '1900–1944', '1945–1990', '1991–present']);
    expect(seriesLegend('production', eras)).toEqual([{ title: 'Legend', label: '1945–1990', color: defaultCycle[2] }]);
    expect(seriesLegend('production', chart('cumulative', [{ x: '1990', y: 2 }]))).toEqual([]);
  });
});

describe('the dashboards’ charts', () => {
  it('draw a bar a year wide, a decade’s notes eight years wide about its first, and the step line after each change', () => {
    const perYear = seriesSpec('production', chart('perYear', [{ x: '1990', y: 2, series: '1945–1990' }], ['1945–1990']), false) as {
      data: { values: { year: number; end: number }[] };
    };
    expect(perYear.data.values[0]).toMatchObject({ year: 1990, end: 1991 });
    const density = seriesSpec('sourcing', chart('density', [{ x: '1940', y: 9 }]), false) as { data: { values: { start: number; end: number }[] } };
    expect(density.data.values[0]).toMatchObject({ start: 1936, end: 1944 });
    const lag = seriesSpec('production', { ...chart('lag', [], ['Before 1900']), steps: [{ x: '1961', y: 15 }] }, false) as {
      layer: { mark: { interpolate?: string } }[];
    };
    expect(lag.layer[1]?.mark.interpolate).toBe('step-after');
  });

  it('draw one decade alone as a bar with one label under it, since an area of one has no width, and several as an area', async () => {
    const regions = ['Europe', 'Near East'];
    const shares = (decades: string[]) => decades.flatMap((x) => regions.map((series, index) => ({ x, y: index === 0 ? 0.75 : 0.25, series })));
    type Shares = { mark: { type: string }; data: { values: { start: number; end: number }[] }; encoding: { x: { field: string }; x2?: { field: string } } };
    const years = async (spec: ReturnType<typeof seriesSpec>) => (await drawnAxes(spec, 700)).flatMap((axis) => axis.names.map((name) => name.text)).filter((text) => /^\d{4}$/.test(text));
    for (const [dashboard, id] of [['geography', 'trend'], ['sourcing', 'mix']] as const) {
      const one = seriesSpec(dashboard, { ...chart(id, shares(['1950']), regions), domain: [1945, 1955], onlyDecade: 1950 }, false);
      expect(one as unknown as Shares).toMatchObject({ mark: { type: 'bar' }, encoding: { x: { field: 'start' }, x2: { field: 'end' } } });
      expect((one as unknown as Shares).data.values[0]).toMatchObject({ start: 1946, end: 1954 });
      expect(await years(one), id).toEqual(['1950']);
      const several = seriesSpec(dashboard, { ...chart(id, shares(['1930', '1940']), regions), domain: [1930, 1945] }, false);
      expect(several as unknown as Shares).toMatchObject({ mark: { type: 'area' }, encoding: { x: { field: 'year' } } });
      expect((several as unknown as Shares).encoding.x2).toBeUndefined();
      expect((await years(several)).length, id).toBeGreaterThan(1);
    }
    const density = seriesSpec('sourcing', { ...chart('density', [{ x: '1950', y: 9 }]), domain: [1945, 1955], onlyDecade: 1950 }, false);
    expect(await years(density)).toEqual(['1950']);
  });
});

/** Compiles a spec as vega-embed does, and gives back what Vega-Lite said of it: a spec it cannot read draws nothing. */
function compiled(spec: unknown) {
  const said: string[] = [];
  const logger = {
    level: () => logger,
    error: (...args: unknown[]) => (said.push(args.join(' ')), logger),
    warn: (...args: unknown[]) => (said.push(args.join(' ')), logger),
    info: () => logger,
    debug: () => logger,
  };
  return { vega: compile(spec as TopLevelSpec, { logger: logger as never }).spec, said };
}

describe('every chart’s spec', () => {
  it('draws every administration’s name where there is room, and no name over another on a narrow screen', async () => {
    const names = Array.from({ length: 26 }, (_, index) => `President ${index + 1}`);
    const documents = { ...chart('documents', names.map((name) => ({ x: name, y: 9, series: 'Democratic' })), ['Democratic']), domain: undefined };
    const spec = seriesSpec('administrations', documents, false);
    const drawn = async (width: number) =>
      (await drawnAxes(spec, width)).map((axis) => axis.names.filter((name) => name.text.startsWith('President'))).find((each) => each.length > 0)!;
    expect((await drawn(900)).map((name) => name.text)).toEqual(names);
    const narrow = await drawn(260);
    expect(narrow.length).toBeGreaterThan(6);
    expect(narrow.length).toBeLessThan(26);
    for (const [index, name] of narrow.slice(1).entries()) expect(overlap(narrow[index]!, name), name.text).toBe(false);
  });

  it('sets a key in fewer columns where the chart’s own is too narrow for its names, and leaves the bars half of it', async () => {
    const parties = ['Republican', 'Democratic', 'National Union', 'Other'];
    const documents = { ...chart('documents', parties.map((name) => ({ x: name, y: 9, series: name })), parties), domain: undefined };
    const spec = seriesSpec('administrations', documents, false);
    const columns = async (width: number) => new Set((await drawnKey(spec, width)).map((name) => name.left)).size;
    expect((await drawnKey(spec, 700)).map((name) => name.text)).toEqual(parties);
    expect([await columns(700), await columns(288), await columns(160)]).toEqual([3, 2, 1]);
    // An exported figure is as wide as the page gives it, so its key is set as in a wide column.
    const plate = { fileName: 'figure', lines: [{ role: 'title', text: 'Documents' }], method: '', software: '' } as AnalyticsPlate;
    expect(new Set((await drawnKey(figureSpec(spec, plate, []), 900)).map((name) => name.left)).size).toBe(3);
    const long = 'Records of the Policy Planning Staff, 1947 to 1953, and its files by subject';
    const ranking = {
      ranking: { axisLabel: 'Documents', rows: [{ id: 'a', label: long, value: 9, category: 'lotFile', categoryName: 'State lot files' }] },
    } as unknown as CollectionsAnswer;
    const name = async (width: number) => (await drawnAxes(rankingSpec(ranking, false, {}), width)).flatMap((axis) => axis.names).find((each) => each.text.startsWith('Records'))!;
    expect((await name(700)).right - (await name(700)).left).toBeLessThanOrEqual(300);
    expect((await name(288)).right - (await name(288)).left).toBeLessThanOrEqual(130);
  });

  it('ends the longest bar where its number has the room to be drawn whole, in a narrow column and in an exported figure', async () => {
    const rows = [1640, 598, 1].map((value, index) => ({ id: String(index), label: `Records of the Policy Planning Staff, ${index}`, value, category: 'lotFile', categoryName: 'State lot files' }));
    const spec = rankingSpec({ ranking: { axisLabel: 'Documents', rows } } as unknown as CollectionsAnswer, false, {});
    const plate = { fileName: 'figure', lines: [{ role: 'title', text: 'Documents' }], method: '', software: '' } as AnalyticsPlate;
    for (const [each, width] of [[spec, 700], [spec, 288], [spec, 160], [figureSpec(spec, plate, []), 900]] as const) {
      const { numbers, wide } = await drawnNumbers(each, width);
      // Its thousands with their comma, as the app's chart writes them (`Text(row.value, format: .number)`).
      expect(numbers.map((number) => number.text)).toEqual(['1,640', '598', '1']);
      // A digit of 11 pixels' text is between six and seven wide.
      for (const { text, left } of numbers) expect(left + text.length * 7, `${text} at ${width}`).toBeLessThanOrEqual(wide);
      // Each still starts where its bar ends, the longest bar's furthest along.
      expect(numbers[0]!.left).toBeGreaterThan(numbers[1]!.left);
      expect(numbers[1]!.left).toBeGreaterThan(numbers[2]!.left);
    }
    // However wide the column is, and so wherever the axis's own last number falls near the end.
    for (let width = 160; width <= 900; width += 20) expect(await cutOff(spec, width), `${width} wide`).toEqual([]);
  });

  it('compiles without a warning, the ranking’s, Your Library’s and each dashboard’s', () => {
    const ranking = {
      lens: 'namedCollections',
      ranking: {
        axisLabel: 'Documents',
        rows: [
          { id: 'a', label: 'Whitman File', value: 1640, category: 'presidentialLibrary', categoryName: 'Presidential libraries' },
          { id: 'b', label: 'S/S – NSC Files: Lot 63 D 351', value: 598, category: 'lotFile', categoryName: 'State lot files' },
        ],
      },
    } as unknown as CollectionsAnswer;
    const names = { stateDepartment: 'Department of State', lotFile: 'State lot files', presidentialLibrary: 'Presidential libraries', otherInstitution: 'Other institutions' };
    const composition = {
      axisLabel: 'Source notes',
      legendTitle: 'Kind of collection',
      items: [{ category: 'lotFile', categoryName: 'State lot files', documents: 12, share: '60%', accessibilityValue: '' }],
    } as LibraryAnswer['composition'];
    const bands = {
      xLabel: 'Era',
      yLabel: 'Source notes',
      legendTitle: 'Kind of collection',
      items: [{ band: '1948–1960', category: 'lotFile', categoryName: 'State lot files', documents: 12 }],
    } as LibraryAnswer['bands'];
    const charts: [SeriesDashboard, SeriesChart][] = [
      ['production', { ...chart('lag', [{ x: '1990', y: 30, series: '1945–1990' }], ['1945–1990']), steps: [{ x: '1961', y: 15 }, { x: '2026', y: 30 }] }],
      ['production', chart('perYear', [{ x: '1990', y: 2, series: '1945–1990' }], ['1945–1990'])],
      ['production', chart('cumulative', [{ x: '1990', y: 2 }])],
      ['geography', chart('trend', [{ x: '1950', y: 0.5, series: 'Europe' }], ['Europe'])],
      ['geography', { ...chart('totals', [{ x: 'Europe', y: 40, series: 'Europe' }], ['Europe']), domain: undefined }],
      ['geography', { ...chart('countries', [{ x: 'France', y: 12 }]), domain: undefined }],
      ['sourcing', chart('mix', [{ x: '1950', y: 0.5, series: 'State lot files' }], ['State lot files'])],
      ['sourcing', chart('density', [{ x: '1950', y: 9 }])],
      ['geography', { ...chart('trend', [{ x: '1950', y: 1, series: 'Europe' }], ['Europe']), domain: [1945, 1955], onlyDecade: 1950 }],
      ['sourcing', { ...chart('mix', [{ x: '1950', y: 1, series: 'State lot files' }], ['State lot files']), domain: [1945, 1955], onlyDecade: 1950 }],
      ['sourcing', { ...chart('density', [{ x: '1950', y: 9 }]), domain: [1945, 1955], onlyDecade: 1950 }],
      ['sourcing', { ...chart('composition', [{ x: 'State lot files', y: 9, series: 'State lot files' }], ['State lot files']), domain: undefined }],
      ['administrations', { ...chart('documents', [{ x: 'Truman', y: 9, series: 'Democratic' }], ['Democratic']), domain: undefined }],
      ['administrations', { ...chart('perYear', [{ x: 'Truman', y: 9, series: 'Democratic' }], ['Democratic']), domain: undefined }],
    ];
    const specs = [
      rankingSpec(ranking, false, names),
      compositionSpec(composition, true),
      bandsSpec(bands, false),
      ...charts.map(([dashboard, each]) => seriesSpec(dashboard, each, false)),
    ];
    for (const spec of specs) expect(compiled(spec).said).toEqual([]);
  });

  it('keeps a dashboard’s years as they are, its step line on the same scale, and the custodians’ key in two columns', async () => {
    const lag = { ...chart('lag', [{ x: '1990', y: 30, series: '1945–1990' }], ['1945–1990']), steps: [{ x: '1961', y: 15 }, { x: '2026', y: 30 }] };
    const scales = compiled(seriesSpec('production', lag, false)).vega.scales ?? [];
    expect(scales.find((scale) => scale.name === 'x')).toMatchObject({ domain: [1861, 2026], nice: false, zero: false });
    const ranking = {
      ranking: { axisLabel: 'Documents', rows: [{ id: 'a', label: 'A', value: 1, category: 'lotFile', categoryName: 'State lot files' }] },
    } as unknown as CollectionsAnswer;
    const custodians = { stateDepartment: 'Department of State', lotFile: 'State lot files', presidentialLibrary: 'Presidential libraries', otherInstitution: 'Other institutions' };
    const legends = compiled(rankingSpec(ranking, false, custodians)).vega.legends ?? [];
    expect(legends[0]).toMatchObject({ orient: 'bottom', direction: 'horizontal' });
    const key = await drawnKey(rankingSpec(ranking, false, custodians), 700);
    expect(key.map((name) => name.text)).toEqual(Object.values(custodians));
    expect(new Set(key.map((name) => name.left)).size).toBe(2);
  });
});

describe('the addresses', () => {
  it('keep what fits and drop what does not', () => {
    expect(validateArchivalSearch({ mode: 'network', umbrella: 'shown', only: 'yes', volumes: ['a', '', 'b'], focus: '', threshold: '0.30' })).toEqual({
      mode: 'network',
      umbrella: 'shown',
      volumes: ['a', 'b'],
      threshold: '0.30',
    });
    expect(validateSeriesSearch({ page: 'sourcing', from: '1945', to: 'later', notes: 'on', hidden: 'lotFile,unrecognized' })).toEqual({
      page: 'sourcing',
      from: 1945,
      notes: 'on',
      hidden: 'lotFile,unrecognized',
    });
  });
});

describe('a Markdown body', () => {
  it('sets strong and emphasis as the app’s does', () => {
    expect(markdownRuns('The profile of **your** library')).toEqual([{ text: 'The profile of ' }, { text: 'your', strong: true }, { text: ' library' }]);
    expect(markdownRuns('sent you *away* to.')).toEqual([{ text: 'sent you ' }, { text: 'away', emphasis: true }, { text: ' to.' }]);
    expect(markdownRuns('plain')).toEqual([{ text: 'plain' }]);
  });

  it('is said without its marks', () => {
    expect(markdownText('Try another era, or change **Show** or **Count by**.')).toBe('Try another era, or change Show or Count by.');
    expect(markdownText('sent you *away* to.')).toBe('sent you away to.');
    expect(markdownText('plain')).toBe('plain');
  });
});
