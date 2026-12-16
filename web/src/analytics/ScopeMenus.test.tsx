// The order of the scope menus of Archival Analytics and About the Series (PLAN's S37b): the reader's own scopes first and
// the long lists last, since a browser's menu lays every list out, some 900 lines over the whole series. Series Maps' and
// the Word Cloud's are with their screens, and Corpus Analytics' with the rules.
import { cleanup, screen, waitFor } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { ProductionAnswer, SeriesContext } from '../api/aboutSeries';
import type { ArchivalContext } from '../api/archivalAnalytics';
import { me } from '../test/notes';
import { ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const scopes = {
  total: 2,
  items: [
    { id: '5E17F000-0000-4000-8000-0000000000B1', name: 'Berlin', volumeIds: ['frus1961-63v06'] },
    { id: '5E17F000-0000-4000-8000-0000000000B2', name: 'Asia', volumeIds: ['frus1894Nicaragua'] },
  ],
};

/** The scope menu's lists, each with its choices, once the reader's own are in. */
async function lists(name: string): Promise<[string, string[]][]> {
  const menu = (await screen.findByRole('combobox', { name })) as HTMLSelectElement;
  await waitFor(() => expect(menu.querySelector('optgroup[label="My Volume Scopes"]')).toBeTruthy());
  expect(menu.options[0]?.value).toBe('whole');
  return [...menu.querySelectorAll('optgroup')].map((group) => [group.label, [...group.querySelectorAll('option')].map((option) => option.textContent ?? '')]);
}

describe('the scope menus', () => {
  it('lists Archival Analytics’ with the reader’s scopes, the presidencies, the subseries and subjects, and last the volumes', async () => {
    const context: Partial<ArchivalContext> = {
      modes: [{ value: 'collections', title: 'Collections' }],
      bands: [], lenses: [], weights: [],
      defaultBand: 'all',
      subseries: [
        { name: '1894', volumes: [{ id: 'frus1894Nicaragua', title: 'Affairs in Nicaragua' }] },
        { name: '1961-63', volumes: [{ id: 'frus1961-63v06', title: 'Kennedy-Khrushchev Exchanges' }] },
      ],
      topics: [{ label: 'Arms Control', items: [{ subcategory: 'Nuclear Testing', label: 'Nuclear Testing (1 of 2 indexed)', indexed: 1, total: 2 }] }],
      administrations: [{ id: 'kennedy', president: 'John F. Kennedy' }],
      seriesVolumeIds: ['frus1894Nicaragua', 'frus1961-63v06'],
    };
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/me/volume-scopes': scopes, '/api/v1/analytics/archives/context': context });
    renderAt('/analytics/archives');
    expect(await lists('Analysis scope')).toEqual([
      ['My Volume Scopes', ['Asia (1 of 1 indexed)', 'Berlin (1 of 1 indexed)']],
      ['Administration', ['John F. Kennedy']],
      ['By Subseries', ['1894', '1961-63']],
      ['By Subject — Arms Control', ['Nuclear Testing (1 of 2 indexed)']],
      ['By Volume — 1894', ['Affairs in Nicaragua']],
      ['By Volume — 1961-63', ['Kennedy-Khrushchev Exchanges']],
    ]);
  });

  it('lists About the Series’ with the reader’s scopes before the subseries and subjects', async () => {
    const context: SeriesContext = {
      pages: [{ id: 'series-production', title: 'Production', subtitle: 'When each volume was printed.', defaultEnd: 2026 }],
      decades: [{ label: '1890s', subseries: ['1894'] }, { label: '1960s', subseries: ['1961-63'] }],
      topics: [{ label: 'Arms Control', items: ['Nuclear Testing'] }],
      seriesVolumeIds: ['frus1894Nicaragua', 'frus1961-63v06'],
      floorYear: 1861,
      earliestYear: 1776,
    };
    const answer: ProductionAnswer = {
      intro: 'When each volume was printed.',
      frame: { scopeLabel: 'Scope: Whole series', scopeName: 'Whole series', isNarrowed: false, start: 1861, end: 2026, defaultEnd: 2026, isCustomRange: false },
      charts: [],
      caveats: { title: 'About these charts', lines: [] },
    };
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/me/volume-scopes': scopes, '/api/v1/about/context': context, '/api/v1/about/production': answer });
    renderAt('/about');
    expect(await lists('Scope: Whole series')).toEqual([
      ['My Volume Scopes', ['Asia (1 volumes)', 'Berlin (1 volumes)']],
      ['By Subseries: 1890s', ['1894']],
      ['By Subseries: 1960s', ['1961-63']],
      ['Subjects — experimental: Arms Control', ['Nuclear Testing']],
    ]);
  });
});
