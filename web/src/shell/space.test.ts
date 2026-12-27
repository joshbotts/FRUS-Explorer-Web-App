// Where a page of one space is found in another (PLAN's S39a): the same page of the series, a list or a tool, a record's own
// page giving way to its list, since an id says nothing there or names another record.
import { describe, expect, it } from 'vitest';
import { addressIn, samePageElsewhere } from './space';

const cuba = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
const id = '4D2B9A6E-5C1F-4E0B-9A64-7F0C8E1B2D35';

describe('the page of another space that answers to this one', () => {
  it('is the same page, where the page is of the series, a list or a tool', () => {
    for (const [path, query, page] of [
      ['/browse', '', 'browse'],
      ['/doc/frus1961-63v06/d1', '?rail=notes', 'doc/frus1961-63v06/d1?rail=notes'],
      ['/search', '?keywords=%22missiles%20in%20Cuba%22&volume=frus1961-63v06&volume=frus1961-63v10', 'search?keywords=%22missiles+in+Cuba%22&volume=frus1961-63v06&volume=frus1961-63v10'],
      ['/settings/tags', '', 'settings/tags'],
      ['/', '', ''],
    ] as const) {
      expect(samePageElsewhere(path, query)).toBe(page);
    }
  });

  it('is the list a record is in, for the record’s own page, and Research for a project’s, which has no list', () => {
    expect(samePageElsewhere(`/collections/${id}`, '')).toBe('collections');
    expect(samePageElsewhere(`/collections/${id.toLowerCase()}/preview`, '?depth=full')).toBe('collections');
    expect(samePageElsewhere(`/projects/${id}`, '')).toBe('research');
  });

  it('leaves out what an address says of a record, all of its values, and keeps the rest', () => {
    expect(samePageElsewhere('/search', `?keywords=cuba&tag=${id}&corpus=${id}&sort=dateAscending`)).toBe('search?keywords=cuba&sort=dateAscending');
    expect(samePageElsewhere('/doc/frus1961-63v06/d1', `?rail=research&researchNote=${id}`)).toBe('doc/frus1961-63v06/d1?rail=research');
    // A set by its record and its name, and a scope of the reader's by its volumes, which are the series', and its name.
    expect(samePageElsewhere('/analytics/semantic', `?lens=era&scopeRecord=tag:${id}&scopeLabel=Missiles`)).toBe('analytics/semantic?lens=era');
    expect(samePageElsewhere('/analytics/corpus', '?term=cuba&volumes=frus1961-63v06&volumes=frus1961-63v10&scopeLabel=My+Cuba')).toBe(
      'analytics/corpus?term=cuba&volumes=frus1961-63v06&volumes=frus1961-63v10',
    );
  });

  it('keeps the people an address names, who are the index’s in every space (S42a)', () => {
    const person = 'personRollupId=25&personLabel=Kissinger%2C+Henry+A.';
    expect(samePageElsewhere('/search', `?keywords=berlin&${person}&userTagIds=${id}`)).toBe(`search?keywords=berlin&${person}`);
    const compared = 'people=25+Kissinger%2C+Henry+A.&people=29&focus=25+Kissinger%2C+Henry+A.&trail=29';
    expect(samePageElsewhere('/analytics/people', `?${compared}`)).toBe(`analytics/people?${compared}`);
  });
});

describe('an address in a space', () => {
  it('is under the space’s own path, and the base path', () => {
    expect(addressIn(null, 'browse', '/')).toBe('/browse');
    expect(addressIn(null, 'browse', '/frus-explorer/')).toBe('/frus-explorer/browse');
    expect(addressIn(cuba, 'search?keywords=cuba', '/')).toBe(`/teams/${cuba}/search?keywords=cuba`);
    expect(addressIn(cuba, '', '/frus-explorer/')).toBe(`/frus-explorer/teams/${cuba}/`);
  });
});
