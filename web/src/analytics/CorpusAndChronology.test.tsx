// What Corpus Analytics and Chronology say beside their charts (PLAN's S24f, S38a): under a chart what it counted, what its
// curve is, each count with its thousands set apart, and what a page says while the server has no index to read or doesn't
// answer. The charts themselves are `analyticsRules.test.ts`'s, so jsdom, which draws none, has nothing in their place.
import { cleanup, screen, within } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { AnalyticsContext, ChronologyAnswer, CorpusAnswer } from '../api/analytics';
import { me } from '../test/notes';
import { type Answer, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

vi.mock('./VegaChart', () => ({ VegaChart: () => null }));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const context: AnalyticsContext = {
  floorYear: 1861, corpusMaxYear: 1992, earliestYear: 1776, chronologyFrom: '1991-12-31', chronologyTo: '1992-12-31',
  presets: [], colorCounts: [8], defaultColors: 8, indexedVolumeCount: 3, subseries: [], topics: [],
};
const problem = new ProblemAnswer(503, 'INDEX_NOT_READY', 'A new index is being installed; ask again in a moment.', { preparing: true });
/** A server that waits for an export prepares nothing. */
const waitingForAnExport = new ProblemAnswer(503, 'INDEX_NOT_READY', 'This server is waiting for an export.', { preparing: false });

/** What the page at `address` says with no index to read: its heading, and the server's own sentence. */
async function withNoIndex(address: string): Promise<[string | null, string | null]> {
  serve({ '/api/v1/analytics/context': waitingForAnExport });
  renderAt(address);
  const said = await screen.findByRole('alert');
  return [within(said).getByRole('heading').textContent, said.textContent];
}

function serve(answers: Record<string, Answer>) {
  stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': context, ...answers });
}

const chart: CorpusAnswer = {
  term: 'cold',
  axis: 'byDecade',
  axisLabel: 'By Decade',
  state: 'chart',
  figureTitle: '“cold” — by Decade',
  valueAxisLabel: '% of documents',
  periodLabel: 'Decade',
  measure: { chosen: 'documents', effective: 'documents', applies: true, available: true },
  values: { chosen: 'percentOfDocuments', applies: true, enabled: true, isNormalized: true },
  years: { start: 1953, end: 1961, isCustom: true, applies: true },
  scope: { label: 'All indexed volumes' },
  colors: 8,
  segments: [{ period: 1950, seriesKey: 'frus1961-63v06', count: 3, plotted: 12.5 }],
  series: [{ key: 'frus1961-63v06', title: 'Kennedy-Khrushchev · 1961-63 v06', total: 3, totalLabel: '3 documents', isOther: false }],
  curve: [{ period: 1950, value: 12.5, run: 0 }],
  decadeAxis: { start: 1945, end: 1965, decades: [1950, 1960] },
  points: [],
  bars: [],
  normalizationCaption: 'Shares of the documents of each decade.',
  footnote: '3 documents matched',
  allYearsTotal: '7 in all years',
  wholeDecades: 'By Decade counts whole decades.',
  matchedDocumentCount: 3,
  table: { title: '“cold” — by Decade', columns: ['Term', 'Decade'], rows: [['cold', '1950s']] },
};

describe('Corpus Analytics', () => {
  it('says under its chart what the shares are of, how many documents it counted, and that it counts whole decades', async () => {
    serve({ '/api/v1/analytics/corpus': chart });
    renderAt('/analytics/corpus?term=cold&axis=byDecade&values=percentOfDocuments&from=1953&to=1961');
    const section = (await screen.findByRole('heading', { level: 2, name: '“cold” — by Decade' })).closest('section')!;
    expect([...section.querySelectorAll('.analytics-figure > p')].map((line) => line.textContent)).toEqual([
      'Shares of the documents of each decade.',
      '3 documents matched · 7 in all years',
      'By Decade counts whole decades.',
    ]);
  });

  it.each([
    ['byYear', 'Draw a curve that joins the bars’ tops. It isn’t a trend line.'],
    ['byDay', 'Draw a curve that joins the points. It isn’t a trend line.'],
  ] as const)('says what its curve joins, %s', async (axis, help) => {
    serve({ '/api/v1/analytics/corpus': { ...chart, axis, wholeDecades: undefined, decadeAxis: undefined } });
    renderAt(`/analytics/corpus?term=cold&axis=${axis}`);
    expect((await screen.findByRole('checkbox', { name: 'Curve' })).closest('label')!.title).toBe(help);
  });

  it('says that the index isn’t ready over the server’s own reason, and that a chart didn’t load', async () => {
    serve({ '/api/v1/analytics/context': problem });
    renderAt('/analytics/corpus?term=cold');
    const waiting = await screen.findByRole('alert');
    expect(within(waiting).getByRole('heading', { name: 'Preparing your index…' })).toBeTruthy();
    expect(waiting.textContent).toContain('A new index is being installed; ask again in a moment.');
    cleanup();
    serve({ '/api/v1/analytics/corpus': new ProblemAnswer(500, 'INTERNAL', 'The server failed.') });
    renderAt('/analytics/corpus?term=cold');
    expect(within(await screen.findByRole('alert')).getByRole('heading', { name: 'This Chart Didn’t Load' })).toBeTruthy();
    cleanup();
    expect(await withNoIndex('/analytics/corpus?term=cold')).toEqual([
      'The search index isn’t ready',
      'The search index isn’t readyThis server is waiting for an export.',
    ]);
  });
});

const range: ChronologyAnswer = {
  from: '1961-01-01',
  to: '1961-12-31',
  ascending: true,
  granularity: 'year',
  domainFrom: '1961-01-01',
  domainTo: '1961-12-31',
  state: 'loaded',
  totalShown: 1_640,
  isCapped: false,
  chartShowsFullDistribution: false,
  summary: '1,640 documents',
  buckets: [{ key: '1961', label: '1961', date: '1961-01-01', segments: [{ seriesKey: 'frus1961-63v06', count: 1_640 }], total: 1_640 }],
  series: [{ key: 'frus1961-63v06', title: 'Kennedy-Khrushchev', total: 1_640, totalPhrase: '1,640 documents', isOther: false }],
  colors: 8,
  groups: [{ key: '1961', label: '1961', count: 1_640, aggregate: '1,640 documents · 1 volume', rows: [] }],
  table: { title: 'Documents', columns: ['Date', 'Volume', 'Documents'], rows: [['1961', 'Kennedy-Khrushchev', '1640']] },
};

describe('Chronology', () => {
  it('sets the thousands apart in the legend’s counts and the sections’, and says which documents it leaves out', async () => {
    serve({ '/api/v1/chronology': range });
    renderAt('/chronology?from=1961-01-01&to=1961-12-31');
    const legend = await screen.findByRole('list', { name: 'Volumes' });
    expect(legend.querySelector('.total')!.textContent).toBe('1,640');
    expect(screen.getByRole('heading', { level: 2, name: '1961 1,640' })).toBeTruthy();
    expect(screen.getByText('Documents with no date aren’t shown.')).toBeTruthy();
  });

  it('says that the index isn’t ready over the server’s own reason, and that a range didn’t load', async () => {
    serve({ '/api/v1/analytics/context': problem });
    renderAt('/chronology');
    const waiting = await screen.findByRole('alert');
    expect(within(waiting).getByRole('heading', { name: 'Preparing your index…' })).toBeTruthy();
    expect(waiting.textContent).toContain('A new index is being installed; ask again in a moment.');
    cleanup();
    serve({ '/api/v1/chronology': new ProblemAnswer(500, 'INTERNAL', 'The server failed.') });
    renderAt('/chronology?from=1961-01-01&to=1961-12-31');
    expect(within(await screen.findByRole('alert')).getByRole('heading', { name: 'These Dates Didn’t Load' })).toBeTruthy();
    cleanup();
    expect(await withNoIndex('/chronology')).toEqual([
      'The search index isn’t ready',
      'The search index isn’t readyThis server is waiting for an export.',
    ]);
  });
});
