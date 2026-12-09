import { describe, expect, it } from 'vitest';
import { matchesFilter, validateCatalogueSearch } from './CatalogueScreen';

const v06 = { volumeId: 'frus1961-63v06', titleMatchText: 'Foreign Relations of the United States, 1961–1963, Volume VI, Kennedy-Khrushchev Exchanges' };
// L119: a shortened form of the one volume whose shown title does not contain its manifest's, which the
// filter's second line holds.
const supplement = {
  volumeId: 'frus1961-63v07-09mSupp',
  titleMatchText: 'Volumes VII, VIII, IX, Microfiche Supplement, Arms Control; Foreign Economic Policy\nVolumes VII, VIII, IX, Arms Control; Foreign Economic Policy',
};

describe('the catalogue', () => {
  it('matches a title or a volume id, ignoring case and the ends of the text', () => {
    expect(matchesFilter(v06, 'kennedy-khrushchev')).toBe(true);
    expect(matchesFilter(v06, ' FRUS1961-63V06 ')).toBe(true);
    expect(matchesFilter(v06, '')).toBe(true);
    expect(matchesFilter(v06, 'Nicaragua')).toBe(false);
  });

  it('matches the words the shown title adds, and the manifest’s title on its own line (L119)', () => {
    expect(matchesFilter(supplement, 'Microfiche Supplement, Arms Control')).toBe(true);
    expect(matchesFilter(supplement, 'IX, Arms Control')).toBe(true);
    expect(matchesFilter(supplement, 'Policy Foreign Relations')).toBe(false);
  });

  it('returns every field of its search, dropping what does not fit', () => {
    expect(validateCatalogueSearch({ q: 'Kennedy', subseries: '1961-63', indexed: 'true', other: 'x' })).toEqual({
      q: 'Kennedy',
      subseries: '1961-63',
      indexed: true,
    });
    const empty = validateCatalogueSearch({ q: '', subseries: '', indexed: 'yes' });
    expect(Object.keys(empty).sort()).toEqual(['indexed', 'q', 'subseries']);
    expect(Object.values(empty)).toEqual([undefined, undefined, undefined]);
  });
});
