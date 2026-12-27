// What Person and Cross-Reference Analytics say beside their charts (PLAN's S24g): under each chart how its counts were
// made, each document by its volume and its number, and what a page says while the server has no index to read. The charts
// themselves are `personReferenceRules.test.ts`'s, so jsdom, which draws none, has nothing in their place.
import { act, cleanup, screen, waitFor, within } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { AnalyticsContext } from '../api/analytics';
import type { CrossReferenceAnswer, ReferencedDocument } from '../api/crossReferenceAnalytics';
import type { PersonAnswer } from '../api/personAnalytics';
import { heldOff, said } from '../test/access';
import { framesPass, gate } from '../test/held';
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
      gathering: false, notes: [sparse], table: table('Most-Mentioned People', ['Rank', 'Person'], [['1', 'Khrushchev']]),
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

  it('says that people are still being gathered while the server indexes and lists no one, and asks again until it does (S38a)', async () => {
    const waiting: PersonAnswer = {
      ...answer,
      ranking: {
        ...answer.ranking,
        rows: [],
        gathering: true,
        empty: { title: 'No People Found', detail: 'No one is tagged in the documents of these years. Try other years or another scope.' },
        table: table('Most-Mentioned People'),
      },
      comparison: { ...answer.comparison, people: [], prompt: 'Pick people to compare.', points: [], notes: [], table: table('Mention Trajectories') },
      relationship: undefined,
    };
    let now = waiting;
    const fetch = stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': context, '/api/v1/analytics/people': () => now });
    const asked = () => fetch.mock.calls.filter(([url]) => new URL(String(url), 'http://localhost').pathname === '/api/v1/analytics/people').length;
    vi.useFakeTimers({ toFake: ['setInterval', 'clearInterval'] });
    try {
      renderAt('/analytics/people');
      expect(await screen.findByRole('heading', { name: 'Still Gathering People' })).toBeTruthy();
      expect(screen.getByText('This server is indexing its volumes. When it has finished, it lists the people in them here.')).toBeTruthy();
      expect(screen.queryByText('No People Found')).toBeNull();
      expect(asked()).toBe(1);
      now = answer;
      await act(() => vi.advanceTimersByTimeAsync(15_000));
      expect(await screen.findByRole('table', { name: 'Most-Mentioned People' })).toBeTruthy();
      expect(screen.queryByText('Still Gathering People')).toBeNull();
      expect(asked()).toBe(2);
      // With people to rank it asks no more.
      await act(() => vi.advanceTimersByTimeAsync(60_000));
      expect(asked()).toBe(2);
    } finally {
      vi.useRealTimers();
    }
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
      heading: 'Most-Referenced Documents', subtitle: '', rows: [{ document: cited, axisLabel: cited.label, inDegree: 3, valueLabel: '3 references' }], failed: false,
      table: table('Most-Referenced Documents', ['Rank', 'Document', 'Volume id'], [['1', cited.label, cited.volumeId]]),
    },
    distribution: {
      heading: 'References per Document', subtitle: '', inDegree: [{ degree: 3, label: '3', documentCount: 1 }], outDegree: [], showsOutDegree: false, failed: false,
      table: table('References per Document'),
    },
    matrix: { heading: 'Volume Citation Heat Matrix', subtitle: '', volumes: [], rows: [], maxCount: 0, empty: 'None', failed: false, legend: { low: '', high: '' }, table: table('Matrix') },
    landmarks: {
      heading: 'Landmark Documents (Influence)', subtitle: '', rows: [{ document: cited, score: 0.0042, scoreLabel: 'influence score 0.0042', fraction: 1 }], failed: false,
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

  describe('a chart whose read of the index failed (S42b)', () => {
    const words = 'The app couldn’t count these references, because the search index didn’t answer.';
    const unread: CrossReferenceAnswer = {
      ...answer,
      ranking: { ...answer.ranking, rows: [], empty: words, failed: true, table: table('Most-Referenced Documents') },
    };
    /** The page over what `now` answers, once its charts are there. */
    async function open(now: () => unknown) {
      stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': context, '/api/v1/analytics/cross-references': now });
      renderAt('/analytics/cross-references');
      await screen.findByRole('table', { name: 'Landmark Documents (Influence)' });
    }
    const section = (heading: string) => screen.getByRole('heading', { name: heading }).closest('section')!;

    it('says so in its own place, and leaves the others as they are', async () => {
      await open(() => unread);
      const alert = within(section('Most-Referenced Documents')).getByRole('alert');
      expect(within(alert).getByRole('heading', { level: 3, name: 'This Chart Didn’t Load' })).toBeTruthy();
      expect(alert.textContent).toBe(`This Chart Didn’t Load${words}Try Again`);
      expect(screen.getAllByRole('alert')).toHaveLength(1);
      expect(within(section('References per Document')).getByRole('table')).toBeTruthy();
      // A chart with nothing to draw is no failure, and asking again would find the same.
      const matrix = section('Volume Citation Heat Matrix');
      expect(within(matrix).getByRole('heading', { level: 3, name: 'No Data' })).toBeTruthy();
      expect(within(matrix).queryByRole('button', { name: 'Try Again' })).toBeNull();
    });

    it('asks again by its button, which keeps the focus, says a second failure, and gives the focus to the chart’s heading once it comes', async () => {
      let now: unknown = unread;
      let held = Promise.resolve();
      await open(() => held.then(() => now));
      const again = screen.getByRole('button', { name: 'Try Again' });
      again.focus();
      act(() => again.click());
      await waitFor(() => expect(said()).toBe(words));
      expect(heldOff(again)).toBe(false);
      expect(document.activeElement).toBe(again);

      const answers = gate();
      held = answers.opened;
      now = answer;
      act(() => again.click());
      // The words stay while it is asked for, and the focus on the button.
      expect(heldOff(again)).toBe(true);
      await framesPass();
      expect(document.activeElement).toBe(again);
      expect(within(section('Most-Referenced Documents')).getByRole('alert')).toBeTruthy();
      act(() => answers.open());
      expect(await screen.findByRole('table', { name: 'Most-Referenced Documents' })).toBeTruthy();
      expect(screen.queryByRole('alert')).toBeNull();
      await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('heading', { name: 'Most-Referenced Documents' })));
    });

    it('says a failure of all four in their place, with a Try Again that brings them', async () => {
      let now: unknown = new ProblemAnswer(500, 'INTERNAL_ERROR', 'Something went wrong on this server.');
      stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': context, '/api/v1/analytics/cross-references': () => now });
      renderAt('/analytics/cross-references');
      const alert = await screen.findByRole('alert');
      expect(alert.textContent).toBe('This Chart Didn’t LoadSomething went wrong on this server.Try Again');
      now = answer;
      const again = within(alert).getByRole('button', { name: 'Try Again' });
      again.focus();
      act(() => again.click());
      expect(await screen.findByRole('table', { name: 'Most-Referenced Documents' })).toBeTruthy();
      await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1 })));
    });

    it('offers none for a refusal, which would be the same again', async () => {
      const refusal = 'from must be a year.';
      stubServer({
        '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': context,
        '/api/v1/analytics/cross-references': new ProblemAnswer(400, 'INVALID_PARAMETER', refusal),
      });
      renderAt('/analytics/cross-references');
      expect((await screen.findByRole('alert')).textContent).toBe(`This Chart Didn’t Load${refusal}`);
    });
  });
});

describe('a page of the two with no index to read', () => {
  it.each([
    ['/analytics/people', true, 'Preparing your index…', 'A new index is being installed; ask again in a moment.'],
    ['/analytics/cross-references', true, 'Preparing your index…', 'A new index is being installed; ask again in a moment.'],
    // A server that waits for an export prepares nothing.
    ['/analytics/people', false, 'The search index isn’t ready', 'This server is waiting for an export.'],
    ['/analytics/cross-references', false, 'The search index isn’t ready', 'This server is waiting for an export.'],
  ])('says at %s whether an index is on its way (%s), and why', async (address, preparing, title, why) => {
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/analytics/context': new ProblemAnswer(503, 'INDEX_NOT_READY', why, { preparing }) });
    renderAt(address);
    const alert = (await screen.findByRole('heading', { name: title })).parentElement!;
    expect(alert.textContent).toBe(`${title}${why}`);
    expect(alert.getAttribute('role')).toBe('alert');
  });
});
