import { describe, expect, it } from 'vitest';
import type { VisitPlan, VisitSeed, VisitTarget } from '../api/visits';
import {
  citationRuns,
  citationText,
  claimCountsLine,
  freshFilters,
  hasActiveFilters,
  noFilters,
  noTargetsExplanation,
  passes,
  planCoverage,
  seedHalves,
  shownSeedings,
  tierName,
  visibleSections,
} from './visitRules';

function target(fields: Partial<VisitTarget> & Pick<VisitTarget, 'key' | 'label'>): VisitTarget {
  return {
    form: 'lotFile',
    drawnFrom: [],
    drawnFromCount: 1,
    pointedAt: [],
    pointedAtCount: 0,
    footnoteCount: 0,
    substitute: false,
    accessLines: [],
    lots: [],
    excluded: false,
    ...fields,
  };
}

const first = { id: 'T1', label: 'First morning', displayName: 'First morning', order: 0, members: 1 };
const lot = target({ key: 'lot|66D204', label: 'Presidential Correspondence, Lot 66 D 204', tierId: 'T1' });
const pointed = target({ key: 'lot|77D163', label: 'Presidential Correspondence, Lot 77 D 163', drawnFromCount: 0, pointedAtCount: 3, footnoteCount: 2, excluded: true });
const raw = target({ key: 'r|Source: Current Documents', label: 'Source: Current Documents', form: 'raw' });

const plan: VisitPlan = {
  id: 'P',
  name: 'Berlin',
  displayName: 'Berlin',
  projectIds: [],
  deliverables: { includeLinks: true, includeTargets: true, includeInquiry: true, includeCitationCrib: false },
  tiers: [first],
  documentCount: 3,
  indexedDocumentCount: 3,
  served: true,
  sections: [
    { heading: 'National Archives at College Park', unplaced: false, links: [], targets: [lot, pointed] },
    { heading: 'Confirm before you travel', unplaced: true, links: [], targets: [raw] },
  ],
  storedTargets: [],
  documents: [
    { key: 'frus1961-63v06/d1', label: 'Document 1', includeSource: true, includeExternalRefs: false },
    { key: 'frus1961-63v06/d10', label: 'Document 10', includeSource: false, includeExternalRefs: true },
  ],
};

describe('the Targets list’s filters', () => {
  it('narrow by repository, tier, claim and inclusion, as the app’s visibleTargets does', () => {
    expect(passes(lot, 'National Archives at College Park', noFilters)).toBe(true);
    expect(passes(lot, 'National Archives at College Park', { ...noFilters, repository: 'Confirm before you travel' })).toBe(false);
    expect(passes(lot, 'x', { ...noFilters, tier: { kind: 'unprioritized' } })).toBe(false);
    expect(passes(raw, 'x', { ...noFilters, tier: { kind: 'unprioritized' } })).toBe(true);
    expect(passes(lot, 'x', { ...noFilters, tier: { kind: 'tier', id: 'T1' } })).toBe(true);
    expect(passes(raw, 'x', { ...noFilters, tier: { kind: 'tier', id: 'T1' } })).toBe(false);
    expect(passes(pointed, 'x', { ...noFilters, claim: 'drawnFrom' })).toBe(false);
    expect(passes(pointed, 'x', { ...noFilters, claim: 'pointedAt' })).toBe(true);
    expect(passes(lot, 'x', { ...noFilters, claim: 'pointedAt' })).toBe(false);
    expect(passes(pointed, 'x', { ...noFilters, includedOnly: true })).toBe(false);
  });

  it('draw only the sections with a target left, in their order', () => {
    expect(visibleSections(plan, noFilters).map((section) => section.targets.map((each) => each.key))).toEqual([
      ['lot|66D204', 'lot|77D163'],
      ['r|Source: Current Documents'],
    ]);
    expect(visibleSections(plan, { ...noFilters, claim: 'pointedAt' }).map((section) => section.heading)).toEqual([
      'National Archives at College Park',
    ]);
    expect(visibleSections(plan, { ...noFilters, claim: 'pointedAt', includedOnly: true })).toEqual([]);
  });

  it('say whether any narrows, and reset a tier or a repository the plan no longer has', () => {
    expect(hasActiveFilters(noFilters)).toBe(false);
    expect(hasActiveFilters({ ...noFilters, includedOnly: true })).toBe(true);
    const stale = { ...noFilters, tier: { kind: 'tier' as const, id: 'GONE' }, repository: 'A library' };
    expect(freshFilters(stale, plan)).toEqual(noFilters);
    const kept = { ...noFilters, tier: { kind: 'tier' as const, id: 'T1' }, repository: 'Confirm before you travel' };
    expect(freshFilters(kept, plan)).toBe(kept);
  });
});

describe('a target’s words', () => {
  it('say each claim apart, never summed, the second a count of footnotes, the app’s singular at one', () => {
    expect(claimCountsLine(lot)).toBe('1 document published from this file');
    // Three citations in two footnotes, the line opening with a capital where only footnotes name the target.
    expect(claimCountsLine(pointed)).toBe('Cited in 2 footnotes');
    expect(claimCountsLine(target({ key: 'k', label: 'l', drawnFromCount: 1200, pointedAtCount: 4, footnoteCount: 1 }))).toBe(
      '1,200 documents published from this file · cited in 1 footnote',
    );
  });

  it('list eight documents or citations until every one is asked for and given', () => {
    const first = [1, 2, 3, 4, 5, 6, 7, 8];
    expect(shownSeedings(first, 8, undefined)).toEqual({ entries: first, hasMore: false });
    expect(shownSeedings(first, 9, undefined)).toEqual({ entries: first, hasMore: true });
    expect(shownSeedings(first, 9, [...first, 9])).toEqual({ entries: [...first, 9], hasMore: false });
  });

  it('say how much of a plan this server has indexed, in the app’s four sentences, and nothing of a whole one', () => {
    expect(planCoverage(3, 3)).toBeNull();
    expect(planCoverage(0, 0)).toBeNull();
    expect(planCoverage(0, 1)).toBe('The one document this plan is built from isn’t indexed on this server, so its targets may be missing.');
    expect(planCoverage(0, 1_200)).toBe(
      'None of the 1,200 documents this plan is built from are indexed on this server, so their targets may be missing.',
    );
    expect(planCoverage(1, 2)).toBe(
      'Of the 2 documents this plan is built from, 1 is indexed on this server. Targets from the other document may be missing.',
    );
    expect(planCoverage(1_100, 2_400)).toBe(
      'Of the 2,400 documents this plan is built from, 1,100 are indexed on this server. Targets from the other 1,300 may be missing.',
    );
  });

  it('offer a document’s two halves by what was read of it, and both where its volume isn’t indexed', () => {
    const seed: VisitSeed = { key: 'k/d1', label: 'Document 1', indexed: true, hasSourceNote: true, referenceCount: 1_200, includeSource: true, includeExternalRefs: true };
    expect(seedHalves(seed)).toEqual({ source: { offered: 'Archival source' }, references: { offered: 'Unprinted references · 1,200' } });
    expect(seedHalves({ ...seed, hasSourceNote: false, referenceCount: 0 })).toEqual({
      source: { nothing: 'This document carries no source note' },
      references: { nothing: 'This document’s footnotes cite no unprinted records that the app can list as targets' },
    });
    const offered = { source: { offered: 'Archival source' }, references: { offered: 'Unprinted references' } };
    expect(seedHalves({ ...seed, indexed: false, hasSourceNote: false, referenceCount: 0 })).toEqual(offered);
    expect(seedHalves({ key: 'k/d1', label: 'Document 1', includeSource: true, includeExternalRefs: true })).toEqual(offered);
  });

  it('name the tier of a target, and none for Unprioritized or a tier gone', () => {
    expect(tierName(plan, 'T1')).toBe('First morning');
    expect(tierName(plan, null)).toBeUndefined();
    expect(tierName(plan, 'GONE')).toBeUndefined();
  });

  it('say which half is missing where no target derives', () => {
    expect(noTargetsExplanation(plan)).toMatch(/^The app finds no targets for these documents\. Their volumes may not be indexed on this server,/);
    const off = { ...plan, documents: plan.documents.map((seed) => ({ ...seed, includeSource: false, includeExternalRefs: false })) };
    expect(noTargetsExplanation(off)).toMatch(/^Every document’s contributions are switched off/);
  });

  it('read the formatter’s series title in italics', () => {
    const citation = '_Foreign Relations of the United States_, 1961–1963, Volume VI, Document 10.';
    expect(citationRuns(citation)).toEqual([
      { text: 'Foreign Relations of the United States', emphasis: true },
      { text: ', 1961–1963, Volume VI, Document 10.' },
    ]);
    expect(citationText(citation)).toBe('Foreign Relations of the United States, 1961–1963, Volume VI, Document 10.');
    expect(citationRuns('No marks.')).toEqual([{ text: 'No marks.' }]);
  });
});
