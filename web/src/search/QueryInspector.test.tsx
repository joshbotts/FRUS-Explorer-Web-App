import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { InspectedTerm, QueryInspection, SearchInspection, SearchItem, SearchOperand, SearchResultList } from '../api/types';
import { said } from '../test/access';
import { coverage, ProblemAnswer, ready, renderAt, sortChoices, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

/** The kit's sentences, as the server sends them. */
const notApplied = 'not searched: this part of the query only excludes, and a search needs something to find, so it was left out';
const excluded = 'excluded: documents containing this are removed wherever the expression above applies it';
const zeroDenominator = 'No results here means none in what this server has indexed: the 2 volumes.';

function operand(text: string, fields: Partial<SearchOperand> = {}): SearchOperand {
  return { text, rendered: `"${text}"`, kind: 'word', isNegated: false, isExact: false, isExactApplied: false, source: 'typed', ...fields };
}

function term(text: string, fields: Partial<InspectedTerm> = {}, marks: Partial<SearchOperand> = {}): InspectedTerm {
  return { operand: operand(text, marks), isStemBroadening: false, showsStructuredTag: false, countLine: '', ...fields };
}

function inspection(fields: Partial<QueryInspection>): QueryInspection {
  return {
    operands: [],
    notApplied: [],
    indexedVolumeCount: 2,
    isFilterOnly: false,
    isApproximate: false,
    isRefused: false,
    showsStrip: true,
    showsApproximateCaption: false,
    showsTermRows: true,
    hasOperands: true,
    hasUncountedOperands: false,
    words: { notAppliedDetail: notApplied, denominator: 'Counts are over the 2 volumes indexed on this server, not the whole published series.' },
    ...fields,
  };
}

/** A search that found nothing for one of its terms, as the server says it. */
const formosa: SearchInspection = {
  inspection: inspection({}),
  emptyConjuncts: [operand('formosa')],
  zeroResult: {
    explanation: '“formosa” matches no document in your current scope. Each of the other terms you searched for matches documents on its own.',
    denominator: zeroDenominator,
  },
};

const negotiating = term('negotiating', {
  stem: 'negoti',
  isStemBroadening: true,
  corpusDocumentFrequency: 2,
  corpusOccurrences: 2,
  corpusOccurrencesPerDocument: 1,
  countLine: '2 across everything this server has indexed',
  stemWarning: '“negotiating” is searched as “negoti”, so other words with that root match too',
});
const canal = term(
  'canal',
  { stem: 'canal', corpusDocumentFrequency: 1, corpusOccurrences: 1, corpusOccurrencesPerDocument: 1, countLine: excluded },
  { isNegated: true },
);

/** The inspector's account of `negotiating -canal`, before and after its scoped counts. */
const cheap: SearchInspection = {
  inspection: inspection({ expression: { corpus: '"negotiating" NOT "canal"', displayed: '"negotiating" NOT "canal"', expressionsDiffer: false }, operands: [negotiating, canal], hasUncountedOperands: true }),
};
const counted: SearchInspection = {
  inspection: inspection({
    ...cheap.inspection,
    operands: [{ ...negotiating, scopedCount: 2, countLine: '2 in your current scope · 2 across everything this server has indexed' }, canal],
    hasUncountedOperands: false,
  }),
};

function results(total: number, items: SearchItem[] = []): SearchResultList {
  return { total, countBasis: 'exact', limit: 20, offset: 0, retainedLimit: 7500, sort: 'relevance', sortChoices, coverage, items };
}

const telegram: SearchItem = {
  volumeId: 'frus1961-63v06',
  documentId: 'd1',
  header: 'Telegram',
  displayTitle: 'Telegram',
  documentLabel: 'Doc 1',
  headerRepeatsNumber: false,
  snippet: 'the <b>negotiating</b>',
  bm25Score: -1,
  isEditorialNote: false,
  isFrontMatter: false,
  subjectTagIds: [],
  userTagIds: [],
};

/** A promise of an answer, and the function that settles it, for an answer a test holds back. */
function heldBack<T>(): { promise: Promise<T>; settle: (value: T) => void } {
  let settle: (value: T) => void = () => undefined;
  const promise = new Promise<T>((resolve) => {
    settle = resolve;
  });
  return { promise, settle };
}

function server(inspect: (url: URL) => unknown) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
    '/api/v1/search': results(0),
    '/api/v1/search/inspect': inspect,
  });
}

const inspectRequests = (fetch: ReturnType<typeof server>) =>
  fetch.mock.calls.map(([url]) => new URL(String(url), 'http://localhost')).filter((url) => url.pathname === '/api/v1/search/inspect');

const blameRequests = (fetch: ReturnType<typeof server>) =>
  inspectRequests(fetch).filter((url) => url.searchParams.get('emptyConjuncts') === 'true');

describe('the Query Inspector', () => {
  it('follows the text as it is typed, and gives its terms’ detail, then their counts in scope, on request', async () => {
    const fetch = server((url) => (url.searchParams.get('scopedCounts') === 'true' ? counted : cheap));
    renderAt('/search');
    const box = await screen.findByRole('searchbox', { name: 'Search the documents' });
    expect(screen.queryByRole('region', { name: 'Query Inspector' })).toBeNull();
    await userEvent.type(box, '  negotiating -canal ');
    const strip = await screen.findByRole('region', { name: 'Query Inspector' });
    expect(strip.textContent).toContain('MATCH "negotiating" NOT "canal"');
    // Asked once typing settled, for the text trimmed, as the Mac reads its field; no page, no search made.
    const asked = inspectRequests(fetch);
    expect(asked).toHaveLength(1);
    expect(asked[0]?.searchParams.get('keywords')).toBe('negotiating -canal');
    expect(['limit', 'offset', 'sort', 'scopedCounts'].some((name) => asked[0]?.searchParams.has(name))).toBe(false);
    expect(fetch.mock.calls.some(([url]) => String(url).startsWith('/api/v1/search?'))).toBe(false);

    // The term detail is closed until asked for.
    expect(within(strip).queryByRole('list')).toBeNull();
    const toggle = within(strip).getByRole('button', { name: 'Show term detail' });
    expect(toggle.getAttribute('aria-expanded')).toBe('false');
    await userEvent.click(toggle);
    expect(within(strip).getByRole('button', { name: 'Hide term detail' }).getAttribute('aria-expanded')).toBe('true');
    const [first, second] = within(strip).getAllByRole('listitem');
    // Each line is the server's, which words the kit's sentences (Copy-6m); the stem's warning only where it is sent.
    expect(first?.textContent).toBe(
      'negotiating 2 across everything this server has indexed ⚠ “negotiating” is searched as “negoti”, so other words with that root match too',
    );
    expect(second?.textContent).toBe(`canal EXCLUDED ${excluded}`);
    expect(strip.textContent).toContain('Counts are over the 2 volumes indexed on this server, not the whole published series.');

    // Each term counted within the filters: the offer goes, and focus stays in the strip.
    await userEvent.click(within(strip).getByRole('button', { name: 'Count each term in scope…' }));
    await waitFor(() => expect(first?.textContent).toContain('2 in your current scope · 2 across everything this server has indexed'));
    expect(within(strip).queryByRole('button', { name: 'Count each term in scope…' })).toBeNull();
    expect(document.activeElement).toBe(within(strip).getByRole('button', { name: 'Hide term detail' }));
    expect(inspectRequests(fetch).filter((url) => url.searchParams.get('scopedCounts') === 'true')).toHaveLength(1);
    await waitFor(() => expect(said()).toBe('The counts are in the term detail.'), { timeout: 2_000 });
  });

  it('says what it means that its counts are refused for a tag deleted since the search ran, with no id (S42b)', async () => {
    const gone = 'C0000000-0000-4000-8000-000000000001';
    server((url) => (url.searchParams.get('scopedCounts') === 'true' ? new ProblemAnswer(404, 'TAG_NOT_FOUND', `You have no tag with the id ${gone}.`) : cheap));
    renderAt(`/search?keywords=negotiating+-canal&userTagIds=${gone}`);
    const strip = await screen.findByRole('region', { name: 'Query Inspector' });
    await userEvent.click(within(strip).getByRole('button', { name: 'Show term detail' }));
    await userEvent.click(within(strip).getByRole('button', { name: 'Count each term in scope…' }));
    expect((await within(strip).findByRole('alert')).textContent).toBe(
      'This search filters by a tag that has been deleted or belongs to someone else, so it finds nothing. Clear the Tags filter to search without it.',
    );
  });

  it('drops the counts when the text changes, and offers them again for the same text', async () => {
    const canalx: SearchInspection = {
      inspection: inspection({ ...cheap.inspection, expression: { corpus: '"negotiating" NOT "canalx"', displayed: '"negotiating" NOT "canalx"', expressionsDiffer: false } }),
    };
    const fetch = server((url) =>
      url.searchParams.get('scopedCounts') === 'true' ? counted : url.searchParams.get('keywords') === 'negotiating -canalx' ? canalx : cheap,
    );
    renderAt('/search');
    const box = await screen.findByRole('searchbox', { name: 'Search the documents' });
    await userEvent.type(box, 'negotiating -canal');
    const strip = await screen.findByRole('region', { name: 'Query Inspector' });
    await userEvent.click(within(strip).getByRole('button', { name: 'Show term detail' }));
    await userEvent.click(within(strip).getByRole('button', { name: 'Count each term in scope…' }));
    await waitFor(() => expect(strip.textContent).toContain('2 in your current scope'));
    await userEvent.type(box, 'x');
    await waitFor(() => expect(strip.textContent).toContain('NOT "canalx"'));
    expect(strip.textContent).not.toContain('in your current scope');
    // Back to the text counted, whose account is kept: its counts were dropped with the change.
    await userEvent.type(box, '{Backspace}');
    await waitFor(() => expect(strip.textContent).toContain('NOT "canal"'));
    expect(strip.textContent).not.toContain('in your current scope');
    expect(within(strip).getByRole('button', { name: 'Count each term in scope…' })).toBeTruthy();
    // Counted once, when asked, and not again on the way back.
    expect(inspectRequests(fetch).filter((url) => url.searchParams.get('scopedCounts') === 'true')).toHaveLength(1);
  });

  it('shows nothing from before the box was emptied while the next query’s account is asked for', async () => {
    const war = heldBack<SearchInspection>();
    const expression = (text: string): SearchInspection => ({
      inspection: inspection({ expression: { corpus: `"${text}"`, displayed: `"${text}"`, expressionsDiffer: false }, operands: [term(text)] }),
    });
    const fetch = server((url) => (url.searchParams.get('keywords') === 'war' ? war.promise : expression('cold')));
    renderAt('/search');
    const box = await screen.findByRole('searchbox', { name: 'Search the documents' });
    await userEvent.type(box, 'cold');
    expect((await screen.findByRole('region', { name: 'Query Inspector' })).textContent).toContain('MATCH "cold"');
    await userEvent.clear(box);
    await waitFor(() => expect(screen.queryByRole('region', { name: 'Query Inspector' })).toBeNull());
    await userEvent.type(box, 'war');
    await waitFor(() => expect(inspectRequests(fetch).some((url) => url.searchParams.get('keywords') === 'war')).toBe(true));
    expect(screen.queryByRole('region', { name: 'Query Inspector' })).toBeNull();
    war.settle(expression('war'));
    expect((await screen.findByRole('region', { name: 'Query Inspector' })).textContent).toContain('MATCH "war"');
  });

  it('says in one line why a query has no expression, and lists what the search leaves out', async () => {
    const refused =
      'No expression. This query can’t run: nothing is left to search for once its exclusions apply, or its parentheses nest more than 32 deep.';
    const refusedNear =
      'No expression. NEAR(cold OR war) holds something a NEAR can’t: AND, OR, NOT, a minus sign, parentheses, or a distance that isn’t a whole number. The server refused the query rather than run it as something else.';
    const filterOnly = 'No text search: this query is filters only, so there’s no expression to show.';
    const approximate =
      'Narrower than typed: part of this query only excludes terms, and a search needs something to find, so that part was left out.';
    const differ =
      'Documents and your own summaries and notes are searched with different expressions, because only some of them are in scope.';
    const words = (fields: Partial<QueryInspection['words']>): QueryInspection['words'] => ({ ...inspection({}).words, ...fields });
    const answers: Record<string, SearchInspection> = {
      '-korea': { inspection: inspection({ isRefused: true, hasOperands: false, showsTermRows: false, words: words({ noExpression: refused }) }) },
      'NEAR(cold OR war)': {
        inspection: inspection({ isRefused: true, malformedProximity: 'NEAR(cold OR war)', showsTermRows: false, words: words({ noExpression: refusedNear }) }),
      },
      '': { inspection: inspection({ isFilterOnly: true, hasOperands: false, showsTermRows: false, words: words({ noExpression: filterOnly }) }) },
      'cold OR -korea': {
        inspection: inspection({
          expression: { corpus: '"cold"', displayed: '"cold"', expressionsDiffer: false },
          operands: [
            term('cold', {
              corpusDocumentFrequency: 9,
              corpusOccurrences: 30,
              corpusOccurrencesPerDocument: 30 / 9,
              countLine: '9 across everything this server has indexed · 30 occurrences, 3.3 per document',
            }),
          ],
          notApplied: [operand('korea', { isNegated: true })],
          isApproximate: true,
          showsApproximateCaption: true,
          words: words({ approximateCaption: approximate }),
        }),
      },
      'cold war': {
        inspection: inspection({
          expression: { corpus: '"cold" "war"', userContent: '{summary_text} : ("cold" "war")', displayed: '"cold" "war"', expressionsDiffer: true },
          words: words({ expressionsDiffer: differ }),
        }),
      },
      'lone': { inspection: inspection({ showsStrip: false }) },
    };
    const fetch = server((url) => answers[url.searchParams.get('keywords') ?? ''] ?? new ProblemAnswer(400, 'INVALID_PARAMETER', 'unexpected'));
    const lines: Record<string, string> = {
      '/search?keywords=-korea': refused,
      '/search?keywords=NEAR(cold+OR+war)': refusedNear,
      '/search?keywords=&personRollupId=1&personLabel=Khrushchev': filterOnly,
    };
    for (const [href, line] of Object.entries(lines)) {
      renderAt(href);
      const strip = await screen.findByRole('region', { name: 'Query Inspector' });
      expect(strip.textContent).toContain(line);
      expect(strip.textContent).not.toContain('MATCH');
      cleanup();
    }

    renderAt('/search?keywords=cold+OR+-korea');
    const strip = await screen.findByRole('region', { name: 'Query Inspector' });
    expect(strip.textContent).toContain(approximate);
    await userEvent.click(within(strip).getByRole('button', { name: 'Show term detail' }));
    expect(within(strip).getAllByRole('listitem').map((item) => item.textContent)).toEqual([
      'cold 9 across everything this server has indexed · 30 occurrences, 3.3 per document',
      `korea NOT APPLIED ${notApplied}`,
    ]);
    cleanup();

    // With some of the reader's own writing out of scope (Search in's chips), what the server says under the expression.
    renderAt('/search?keywords=cold+war&includeNotes=false');
    const differs = await screen.findByRole('region', { name: 'Query Inspector' });
    expect(differs.textContent).toContain('MATCH');
    expect(differs.textContent).toContain(differ);
    cleanup();

    // Nothing to say, nothing shown.
    renderAt('/search?keywords=lone');
    await waitFor(() => expect(inspectRequests(fetch).some((url) => url.searchParams.get('keywords') === 'lone')).toBe(true));
    expect(screen.queryByRole('region', { name: 'Query Inspector' })).toBeNull();
  });
});

describe('a search that found nothing', () => {
  it('says what the server says of why a search found nothing, and that its terms could not be counted where they could not', async () => {
    const said = (explanation: string | undefined, empty: SearchOperand[]): SearchInspection => ({
      inspection: inspection({}),
      emptyConjuncts: empty,
      zeroResult: { ...(explanation === undefined ? {} : { explanation }), denominator: zeroDenominator },
    });
    const messages: Record<string, string | undefined> = {
      'negotiating+formosa':
        '“formosa” matches no document in your current scope. Each of the other terms you searched for matches documents on its own.',
      'formosa+zanzibar': '“formosa” and “zanzibar” match no document in your current scope.',
      'negotiating+canal': 'Each term you searched for matches documents on its own, but no document matches your whole query.',
      '%22': 'No document passes all of your filters. Try changing or removing one.',
      'unknown': undefined,
    };
    const blame: Record<string, SearchInspection> = {
      'negotiating formosa': said(messages['negotiating+formosa'], [operand('formosa')]),
      'formosa zanzibar': said(messages['formosa+zanzibar'], [operand('formosa'), operand('zanzibar')]),
      'negotiating canal': said(messages['negotiating+canal'], []),
      '"': said(messages['%22'], []),
    };
    const fetch = server((url) =>
      url.searchParams.get('emptyConjuncts') === 'true'
        ? (blame[url.searchParams.get('keywords') ?? ''] ?? new ProblemAnswer(400, 'INVALID_PARAMETER', 'unexpected'))
        : { inspection: inspection({ showsStrip: false }) },
    );
    for (const [keywords, message] of Object.entries(messages)) {
      renderAt(`/search?keywords=${keywords}&volumeIds=frus1961-63v06`);
      const heading = await screen.findByRole('heading', { name: 'No Results' });
      const view = heading.parentElement as HTMLElement;
      if (message === undefined) {
        // A failure to ask has no answer, so no sentence of the kit's: the heading, and the web's line for the failure.
        await waitFor(() => expect(view.getAttribute('aria-busy')).toBe('false'));
        const failed = 'The terms of this search could not be counted one at a time.';
        expect(within(view).getByRole('alert').textContent).toBe(failed);
        expect(view.textContent).toBe(`No Results${failed}`);
      } else {
        await waitFor(() => expect(view.textContent).toContain(message));
        expect(view.textContent).toContain(zeroDenominator);
      }
      cleanup();
    }
    // Each asked for the search that ran, with its filters.
    const asked = inspectRequests(fetch).filter((url) => url.searchParams.get('emptyConjuncts') === 'true');
    expect(asked.map((url) => url.searchParams.get('keywords'))).toEqual(['negotiating formosa', 'formosa zanzibar', 'negotiating canal', '"', 'unknown']);
    expect(asked.every((url) => url.searchParams.get('volumeIds') === 'frus1961-63v06')).toBe(true);
  });

  it('leaves out the line on what was searched where the server gives none, as the app does for filters alone', async () => {
    const explanation = 'No document passes all of your filters. Try changing or removing one.';
    server((url) =>
      url.searchParams.get('emptyConjuncts') === 'true'
        ? { inspection: inspection({}), emptyConjuncts: [], zeroResult: { explanation } }
        : { inspection: inspection({ showsStrip: false }) },
    );
    renderAt('/search?keywords=%22&volumeIds=frus1961-63v06');
    const view = (await screen.findByRole('heading', { name: 'No Results' })).parentElement as HTMLElement;
    await waitFor(() => expect(view.textContent).toBe(`No Results${explanation}`));
    expect(view.querySelector('.caption')).toBeNull();
  });

  it('waits for the search shown to be the one made before it says why that one found nothing', async () => {
    const next = heldBack<SearchResultList>();
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search': (url: URL) => (url.searchParams.get('keywords') === 'negotiating' ? next.promise : results(0)),
      '/api/v1/search/inspect': (url: URL) =>
        url.searchParams.get('emptyConjuncts') === 'true'
          ? formosa
          : { inspection: inspection({ showsStrip: false }) },
    });
    renderAt('/search?keywords=negotiating+formosa');
    expect(await screen.findByText(/^“formosa” matches no document/)).toBeTruthy();
    const box = screen.getByRole('searchbox', { name: 'Search the documents' });
    await userEvent.clear(box);
    await userEvent.type(box, 'negotiating{Enter}');
    await waitFor(() => expect(fetch.mock.calls.some(([url]) => String(url).startsWith('/api/v1/search?keywords=negotiating&'))).toBe(true));
    // While the last search's page stands in for this one's, nothing is said of either.
    expect(screen.queryByRole('heading', { name: 'No Results' })).toBeNull();
    expect(blameRequests(fetch).map((url) => url.searchParams.get('keywords'))).toEqual(['negotiating formosa']);
    next.settle(results(1, [telegram]));
    expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
    expect(blameRequests(fetch)).toHaveLength(1);
  });

  it('asks again why a search found nothing when the same search is made again', async () => {
    const fetch = server((url) => (url.searchParams.get('emptyConjuncts') === 'true' ? formosa : { inspection: inspection({ showsStrip: false }) }));
    renderAt('/search?keywords=negotiating+formosa');
    await screen.findByText(/^“formosa” matches no document/);
    await userEvent.type(screen.getByRole('searchbox', { name: 'Search the documents' }), '{Enter}');
    await waitFor(() => expect(blameRequests(fetch)).toHaveLength(2));
  });

  it('says only that nothing matched when the search had no text', async () => {
    server(() => ({ inspection: inspection({ showsStrip: false }) }));
    renderAt('/search?keywords=&volumeIds=frus1961-63v06');
    expect(await screen.findByText('No documents match.')).toBeTruthy();
    expect(screen.queryByRole('heading', { name: 'No Results' })).toBeNull();
  });
});
