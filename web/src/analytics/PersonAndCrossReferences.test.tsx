// What Person and Cross-Reference Analytics say beside their charts (PLAN's S24g): under each chart how its counts were
// made, each document by its volume and its number, and what a page says while the server has no index to read. The charts
// themselves are `personReferenceRules.test.ts`'s, so jsdom, which draws none, has nothing in their place.
import { cleanup, screen, within } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { AnalyticsContext } from '../api/analytics';
import type { CrossReferenceAnswer, ReferencedDocument } from '../api/crossReferenceAnalytics';
import type { PersonAnswer } from '../api/personAnalytics';
import { me } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

vi.mock('./VegaChart', () => ({ VegaChart: () => null }));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const context: AnalyticsContext = {
  floorYear: 1861, corpusMaxYear: 1990, earliestYear: 1861, chronologyFrom: '1960-01-01', chronologyTo: '1960-12-31',
  presets: [], colorCounts: [5], defaultColors: 5, indexedVolumeCount: 1, subseries: [], topics: [],
};
const table = (title: string, columns: string[] = [], rows: string[][] = []) => ({ title, columns, rows });

/** The lines under the chart of the section named `heading`, in order. */
function under(heading: string): (string | null)[] {
  const section = screen.getByRole('heading', { name: heading }).closest('section, .person-relationship')!;
  return [...section.querySelectorAll(':scope > .analytics-pane .analytics-figure > p')].map((line) => line.textContent);
}

describe('Person Analytics', () => {
  const sparse = 'The editors tagged people in few volumes for the years before 1952.';
  const whole = 'By decade, this chart counts whole decades.';
  const people = [{ rollupId: 1, name: 'Khrushchev' }, { rollupId: 2, name: 'Kennedy' }];
  const answer: PersonAnswer = {
    years: { start: 1948, end: 1963, isCustom: true },
    chartYears: { start: 1935, end: 1965 },
    scope: { label: 'All indexed volumes' },
    ranking: {
      heading: 'Most-Mentioned People', subtitle: 'The people tagged in the most dated documents.',
      rows: [{ rollupId: 1, name: 'Khrushchev', axisLabel: 'Khrushchev', documents: 2, documentsLabel: '2 documents' }],
      notes: [sparse], table: table('Most-Mentioned People', ['Rank', 'Person'], [['1', 'Khrushchev']]),
    },
    comparison: {
      heading: 'Mention Trajectories', people, missing: [], atCap: false, capNote: '', prompt: '', isNormalized: false, byDecade: true, periodLabel: 'Decade',
      xAxisLabel: 'Decade', valueAxisLabel: 'Documents', points: [{ rollupId: 1, name: 'Khrushchev', period: 1960, value: 2 }], lines: [],
      caption: 'Counts the dated documents in which each person is tagged.', notes: [whole, sparse], table: table('Mention Trajectories'),
    },
    relationship: {
      heading: 'Relationship Dynamics', subtitle: 'Khrushchev and Kennedy', xAxisLabel: 'Decade', valueAxisLabel: 'Shared documents',
      points: [{ period: 1960, coMentions: 1 }], caption: 'Counts the documents that name both.', notes: [whole], table: table('Relationship Dynamics'),
    },
  };

  it('says under each chart how its counts were made, after the chart’s own caption', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': context, '/api/v1/analytics/people': answer });
    renderAt('/analytics/people?people=1&people=2&decade=on&from=1948&to=1963');
    await screen.findByRole('table', { name: 'Mention Trajectories' });
    expect(under('Most-Mentioned People')).toEqual([sparse]);
    expect(under('Mention Trajectories')).toEqual(['Counts the dated documents in which each person is tagged.', whole, sparse]);
    expect(under('Relationship Dynamics')).toEqual(['Counts the documents that name both.', whole]);
  });
});

describe('Cross-Reference Analytics', () => {
  const cited: ReferencedDocument = { volumeId: 'frus1943v01', documentId: 'd684', label: 'The Tehran Declaration', place: 'FRUS, 1943, vol. I · Document 684', isIndexed: true };
  const answer: CrossReferenceAnswer = {
    years: { start: 1861, end: 1990, isCustom: false },
    scope: { label: 'All indexed volumes' },
    resolvedCaption: 'The charts count references from one document to another. They leave out 2 references that point to a page.',
    unmatchedCount: 2, excludedBrokenCount: 0, emptyTitle: 'No Data',
    ranking: {
      heading: 'Most-Referenced Documents', subtitle: '', rows: [{ document: cited, axisLabel: cited.label, inDegree: 3, valueLabel: '3 references' }],
      table: table('Most-Referenced Documents', ['Rank', 'Document', 'Volume id'], [['1', cited.label, cited.volumeId]]),
    },
    distribution: {
      heading: 'References per Document', subtitle: '', inDegree: [{ degree: 3, label: '3', documentCount: 1 }], outDegree: [], showsOutDegree: false,
      table: table('References per Document'),
    },
    matrix: { heading: 'Volume Citation Heat Matrix', subtitle: '', volumes: [], rows: [], maxCount: 0, empty: 'None', legend: { low: '', high: '' }, table: table('Matrix') },
    landmarks: {
      heading: 'Landmark Documents (Influence)', subtitle: '', rows: [{ document: cited, score: 0.0042, scoreLabel: 'influence score 0.0042', fraction: 1 }],
      table: table('Landmark Documents (Influence)'),
    },
  };

  it('names a document by its volume and its number under its title, in the ranking and the landmarks', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': context, '/api/v1/analytics/cross-references': answer });
    renderAt('/analytics/cross-references');
    const ranking = await screen.findByRole('table', { name: 'Most-Referenced Documents' });
    expect(within(ranking).getByRole('link', { name: cited.label }).closest('td')!.textContent).toBe(`${cited.label}${cited.place}`);
    const landmark = document.querySelector('.cross-reference-landmarks li')!;
    expect(landmark.textContent).toContain(`${cited.label}${cited.place}`);
    expect(landmark.textContent).not.toContain('d684');
    expect(within(landmark as HTMLElement).getByRole('meter', { name: 'influence score 0.0042' })).toBeTruthy();
    expect(screen.getByText(answer.resolvedCaption)).toBeTruthy();
    expect(screen.getByRole('checkbox', { name: 'References made' })).toBeTruthy();
  });
});

describe('a page of the two with no index to read', () => {
  it.each(['/analytics/people', '/analytics/cross-references'])('says that the index is being prepared, and why, at %s', async (address) => {
    const why = 'A new index is being installed; ask again in a moment.';
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': new ProblemAnswer(503, 'INDEX_NOT_READY', why) });
    renderAt(address);
    const alert = (await screen.findByRole('heading', { name: 'Preparing your index…' })).parentElement!;
    expect(alert.textContent).toBe(`Preparing your index…${why}`);
    expect(alert.getAttribute('role')).toBe('alert');
  });
});
