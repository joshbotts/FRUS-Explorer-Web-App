import { describe, expect, it } from 'vitest';
import {
  applySearchChange,
  clampOffset,
  filterFields,
  isPaged,
  isPartialEvidence,
  pageCount,
  readings,
  recalledSearch,
  retainedLimit,
  scopeChange,
  searches,
  searchesAnywhere,
  searchFields,
  validateSearch,
} from './searchState';

describe('validateSearch', () => {
  it('keeps what fits and drops the rest', () => {
    expect(
      validateSearch({
        keywords: 'treaty',
        documentType: 'editorialNotesOnly',
        dateRangeEarliest: '1962-10-01',
        dateRangeLatest: '1962',
        includeFrontMatter: 'false',
        volumeIds: ['frus1961-63v06', ''],
        limit: '50',
        offset: '120',
        unknown: 'x',
      }),
    ).toEqual({
      keywords: 'treaty',
      documentType: 'editorialNotesOnly',
      dateRangeEarliest: '1962-10-01',
      includeFrontMatter: false,
      volumeIds: ['frus1961-63v06'],
      limit: 50,
      offset: 100,
    });
  });

  it('leaves out the defaults and keeps an empty search box', () => {
    expect(validateSearch({ keywords: '', documentType: 'all', limit: '20', offset: '0', includeFrontMatter: 'true' })).toEqual({
      keywords: '',
    });
    expect(validateSearch({ volumeIds: 'frus1894Nicaragua', limit: '7' })).toEqual({ volumeIds: ['frus1894Nicaragua'] });
  });
});

describe('Search in and the tags', () => {
  it('keeps a scope turned off and the tags, once each, and leaves out what is the default', () => {
    expect(
      validateSearch({
        keywords: 'zanzibar',
        includeDocumentText: 'false',
        includeNotes: 'true',
        includeSummaries: 'no',
        userTagIds: ['5E17D000-0000-4000-8000-000000000001', '', '5E17D000-0000-4000-8000-000000000001', 'cuba'],
      }),
    ).toEqual({
      keywords: 'zanzibar',
      includeDocumentText: false,
      userTagIds: ['5E17D000-0000-4000-8000-000000000001', 'cuba'],
    });
    expect(validateSearch({ userTagIds: '' }).userTagIds).toBeUndefined();
  });

  it('says which places a search reads, as the Mac’s chips do, and whether it reads any', () => {
    const state = validateSearch({ keywords: 'x', includeNotes: 'false' });
    expect([searches(state, 'documents'), searches(state, 'notes'), searches(state, 'summaries')]).toEqual([true, false, true]);
    expect(scopeChange('notes', true)).toEqual({ includeNotes: undefined });
    expect(scopeChange('summaries', false)).toEqual({ includeSummaries: false });
    expect(searchesAnywhere(state)).toBe(true);
    expect(searchesAnywhere({ ...state, includeDocumentText: false, includeSummaries: false })).toBe(false);
  });

  it('sends a scope turned off and the tags, and keeps both through a facet’s change', () => {
    const state = { keywords: 'x', includeSummaries: false as const, userTagIds: ['A', 'B'] };
    expect(filterFields(state)).toMatchObject({ includeSummaries: false, userTagIds: ['A', 'B'] });
    expect(filterFields({ keywords: 'x', userTagIds: [] }).userTagIds).toBeUndefined();
    expect(applySearchChange(state, { yearKeys: ['1962'] })).toMatchObject({ includeSummaries: false, userTagIds: ['A', 'B'], yearKeys: ['1962'] });
  });
});

describe('paging', () => {
  it('keeps offsets on a page boundary within the 7,500 results a search keeps', () => {
    expect(clampOffset(45, 20)).toBe(40);
    expect(clampOffset(-5, 20)).toBe(0);
    expect(clampOffset(Number.NaN, 20)).toBe(0);
    expect(clampOffset(10_000, 100)).toBe(retainedLimit - 100);
  });

  it('counts pages within the retained results', () => {
    expect(pageCount(0, 20)).toBe(1);
    expect(pageCount(41, 20)).toBe(3);
    expect(pageCount(100_000, 100)).toBe(75);
  });
});

describe('searchFields', () => {
  it('gives the API every field, with the page and without an empty volume list', () => {
    expect(searchFields({ keywords: 'x', volumeIds: [] })).toEqual({
      keywords: 'x',
      documentType: undefined,
      dateRangeEarliest: undefined,
      dateRangeLatest: undefined,
      includeFrontMatter: undefined,
      volumeIds: undefined,
      limit: 20,
      offset: 0,
    });
  });
});

describe('the facets’ fields', () => {
  it('keeps an empty year list, which matches nothing, apart from none, and drops what is no year', () => {
    expect(validateSearch({ yearKeys: '' }).yearKeys).toEqual([]);
    expect(validateSearch({ yearKeys: [''] }).yearKeys).toEqual([]);
    expect(validateSearch({ yearKeys: ['1960', '1894'] }).yearKeys).toEqual(['1960', '1894']);
    expect(validateSearch({ yearKeys: ['1960', 'x'] }).yearKeys).toEqual(['1960']);
    expect(validateSearch({ yearKeys: 'x' }).yearKeys).toBeUndefined();
    expect(validateSearch({}).yearKeys).toBeUndefined();
    expect(filterFields({ keywords: 'x', yearKeys: [] }).yearKeys).toEqual([]);
  });

  it('keeps a person’s rollup and name, and a subject’s name only beside its subject', () => {
    expect(validateSearch({ personRollupId: '12', personLabel: 'Khrushchev' })).toMatchObject({ personRollupId: '12', personLabel: 'Khrushchev' });
    expect(validateSearch({ personRollupId: 'x', personLabel: 'Khrushchev' })).toMatchObject({ personRollupId: undefined, personLabel: undefined });
    expect(validateSearch({ subjectBucketKey: 'Germany/Berlin', subjectLabel: 'Berlin' }).subjectLabel).toBe('Berlin');
    expect(validateSearch({ subjectLabel: 'Berlin' }).subjectLabel).toBeUndefined();
    expect(validateSearch({ panel: 'facets' }).panel).toBe('facets');
    expect(validateSearch({ panel: 'other' }).panel).toBeUndefined();
    // The app's own two fields never reach the API.
    const fields = searchFields({ keywords: 'x', subjectBucket: '40', subjectLabel: 'Berlin', panel: 'facets' });
    expect(fields.subjectBucket).toBe('40');
    expect('subjectLabel' in fields || 'panel' in fields).toBe(false);
  });

  it('makes a change from the server to the search: each field set, or left out for null, from the first page', () => {
    const state = { keywords: 'treaty', volumeIds: ['frus1961-63v06'], limit: 50, offset: 100, panel: 'facets' as const };
    expect(applySearchChange(state, { volumeIds: null, personRollupId: ['1'], personLabel: ['Khrushchev'] })).toEqual({
      keywords: 'treaty',
      personRollupId: '1',
      personLabel: 'Khrushchev',
      limit: 50,
      panel: 'facets',
    });
    expect(applySearchChange(state, { yearKeys: [''] }).yearKeys).toEqual([]);
    expect(applySearchChange({ keywords: 'x', includeFrontMatter: false }, { documentType: ['editorialNotesOnly'] })).toMatchObject({
      includeFrontMatter: false,
      documentType: 'editorialNotesOnly',
    });
    // A subject's name goes with its subject.
    const subject = { keywords: 'x', subjectBucket: '40', subjectBucketKey: 'Germany/Berlin', subjectLabel: 'Berlin' };
    expect(applySearchChange(subject, { personRollupId: ['1'] }).subjectLabel).toBe('Berlin');
    expect(applySearchChange(subject, { subjectBucket: null, subjectBucketKey: null }).subjectLabel).toBeUndefined();
  });
});

describe('the order', () => {
  it('keeps an order of the date, leaves relevance out as the default, and sends the order with the page', () => {
    expect(validateSearch({ sort: 'dateAscending' }).sort).toBe('dateAscending');
    expect(validateSearch({ sort: 'dateDescending' }).sort).toBe('dateDescending');
    expect(validateSearch({ sort: 'relevance' }).sort).toBeUndefined();
    expect(validateSearch({ sort: 'date' }).sort).toBeUndefined();
    expect(searchFields({ keywords: 'x', sort: 'dateDescending', offset: 40 })).toMatchObject({ sort: 'dateDescending', offset: 40 });
    // What a search matches does not depend on its order, so the facets' fields leave it out.
    expect('sort' in filterFields({ keywords: 'x', sort: 'dateDescending' })).toBe(false);
    // A narrowing keeps the order, as the Mac's window keeps it from search to search.
    expect(applySearchChange({ keywords: 'x', sort: 'dateAscending', offset: 40 }, { personRollupId: ['1'] })).toMatchObject({
      sort: 'dateAscending',
      offset: undefined,
    });
  });

  it('takes what is kept of a match to be part of it only where the match holds more, as the app does', () => {
    expect(isPartialEvidence(7_499)).toBe(false);
    // A match of exactly what is kept is kept whole.
    expect(isPartialEvidence(7_500)).toBe(false);
    expect(isPartialEvidence(7_501)).toBe(true);
    expect(isPartialEvidence(195_519)).toBe(true);
  });
});

describe('the reading', () => {
  it('keeps the timeline, the concordance or Collocates, leaves the list out as the default, and never sends it', () => {
    expect(validateSearch({ reading: 'timeline' }).reading).toBe('timeline');
    expect(validateSearch({ reading: 'concordance' }).reading).toBe('concordance');
    expect(validateSearch({ reading: 'list' }).reading).toBeUndefined();
    // From S29f, the Mac's fourth, which pages nothing: it reads every result the search keeps.
    expect(validateSearch({ reading: 'collocates' }).reading).toBe('collocates');
    expect(isPaged('collocates')).toBe(false);
    expect(validateSearch({ reading: 'cloud' }).reading).toBeUndefined();
    expect('reading' in searchFields({ keywords: 'x', reading: 'concordance' })).toBe(false);
    // A narrowing keeps the reading as it is shown, as the Mac's window keeps it from search to search.
    expect(applySearchChange({ keywords: 'x', reading: 'timeline', timelineMode: 'list' }, { personRollupId: ['1'] })).toMatchObject({
      reading: 'timeline',
      timelineMode: 'list',
    });
    expect(applySearchChange({ keywords: 'x', reading: 'concordance', align: 'date' }, { personRollupId: ['1'] }).align).toBe('date');
  });

  it('keeps the timeline’s list and the concordance’s other orders, and leaves their defaults out', () => {
    expect(validateSearch({ timelineMode: 'list' }).timelineMode).toBe('list');
    expect(validateSearch({ timelineMode: 'chart' }).timelineMode).toBeUndefined();
    expect(validateSearch({ align: 'rightContext' }).align).toBe('rightContext');
    expect(validateSearch({ align: 'volume' }).align).toBe('volume');
    expect(validateSearch({ align: 'leftContext' }).align).toBeUndefined();
    expect(validateSearch({ align: 'document' }).align).toBeUndefined();
    const fields = searchFields({ keywords: 'x', reading: 'timeline', timelineMode: 'list', align: 'date' });
    expect(['reading', 'timelineMode', 'align'].filter((name) => name in fields)).toEqual([]);
  });

  it('pages the list and the concordance, which show one page, and not the timeline, which shows all the search keeps', () => {
    expect(readings.filter(isPaged)).toEqual(['list', 'concordance']);
  });
});

describe('a working corpus and a recalled saved search (S17e)', () => {
  const corpus = '0C6B1D0E-5E2B-4E40-9A43-8E1A5D1E2F01';

  it('keeps a working corpus by its id, in upper case, and drops what is no id', () => {
    expect(validateSearch({ keywords: 'x', workingCorpusId: corpus.toLowerCase() })).toEqual({ keywords: 'x', workingCorpusId: corpus });
    expect(validateSearch({ keywords: 'x', workingCorpusId: 'talks' })).toEqual({ keywords: 'x' });
    expect(filterFields({ keywords: 'x', workingCorpusId: corpus })).toMatchObject({ workingCorpusId: corpus });
  });

  it('keeps a phrase, a prefix and excluded terms, and sends them', () => {
    const state = validateSearch({ keywords: 'x', phrase: 'iron curtain', prefixWildcard: 'negoti', excludedTerms: ['canal', ''] });
    expect(state).toEqual({ keywords: 'x', phrase: 'iron curtain', prefixWildcard: 'negoti', excludedTerms: ['canal'] });
    expect(filterFields(state)).toMatchObject({ phrase: 'iron curtain', prefixWildcard: 'negoti', excludedTerms: ['canal'] });
  });

  it('recalls a saved search’s fields inside the corpus applied now, from the first page, keeping the reading and the order', () => {
    const recalled = recalledSearch(
      { keywords: ['treaties'], volumeIds: ['frus1961-63v06'], includeNotes: ['false'] },
      { keywords: 'canal', workingCorpusId: corpus, reading: 'timeline', sort: 'dateAscending', limit: 50, offset: 100, panel: 'facets', yearKeys: ['1960'] },
    );
    expect(recalled).toEqual({
      keywords: 'treaties',
      volumeIds: ['frus1961-63v06'],
      includeNotes: false,
      workingCorpusId: corpus,
      reading: 'timeline',
      sort: 'dateAscending',
      limit: 50,
    });
  });
});
