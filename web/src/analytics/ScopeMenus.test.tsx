// The scope menus of Person Analytics, whose lists Corpus and Cross-Reference Analytics share, Archival Analytics and About
// the Series (PLAN's S37b, S38f): the reader's own scopes first, standing open, and the long lists folded after them, as the
// app's submenus are; and a scope chosen from each by typing, by opening a folded list, and by the keyboard alone. Series
// Maps' and the Word Cloud's are with their screens.
import { cleanup, fireEvent, screen, waitFor } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { ProductionAnswer, SeriesContext } from '../api/aboutSeries';
import type { AnalyticsContext } from '../api/analytics';
import type { ArchivalContext } from '../api/archivalAnalytics';
import type { PersonAnswer } from '../api/personAnalytics';
import { me } from '../test/notes';
import { ready, renderAt, stubServer } from '../test/renderRoute';
import { keyScope, openScopes, pickScope, scopeChoice, scopeLists, scopePicker, typeScope } from '../test/scope';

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

/** The scope menu's lists, each with its choices, every folded one opened, once the reader's own are in. */
async function lists(label: string): Promise<[string, string[]][]> {
  // Opened first: the reader's own come in while it is open.
  fireEvent.click(await screen.findByRole('button', { name: new RegExp(`^${label} `) }));
  await screen.findByRole('heading', { name: 'My Volume Scopes' });
  return scopeLists(label);
}

/** The address's fields once it has changed to hold `fields`. */
async function asked(router: ReturnType<typeof renderAt>['router'], fields: Record<string, unknown>) {
  await waitFor(() => expect(router.state.location.search).toMatchObject(fields));
}

describe('the scope menus', () => {
  const people = () => {
    const context: AnalyticsContext = {
      floorYear: 1861, corpusMaxYear: 1990, earliestYear: 1776, chronologyFrom: '1960-01-01', chronologyTo: '1960-12-31',
      presets: [], colorCounts: [8], defaultColors: 8, indexedVolumeCount: 2,
      subseries: [
        { name: '1894', volumes: [{ id: 'frus1894Nicaragua', title: 'Affairs in Nicaragua' }] },
        { name: '1961-63', volumes: [{ id: 'frus1961-63v06', title: 'Kennedy-Khrushchev Exchanges' }] },
      ],
      topics: [{ label: 'Arms Control', items: [{ subcategory: 'Nuclear Testing', label: 'Nuclear Testing (1 of 2 indexed)', indexed: 1, total: 2 }] }],
    };
    // Berlin's volume is indexed and Asia's is not.
    const indexed = { ...scopes, items: [{ ...scopes.items[0]!, indexedVolumeIds: ['frus1961-63v06'] }, scopes.items[1]!] };
    const table = { title: 'People', columns: [], rows: [] };
    const answer: PersonAnswer = {
      years: { start: 1861, end: 1990, isCustom: false },
      chartYears: { start: 1861, end: 1990 },
      scope: { label: 'All indexed volumes' },
      ranking: { heading: '', subtitle: '', rows: [], gathering: false, notes: [], table },
      comparison: {
        heading: '', people: [], missing: [], atCap: false, capNote: '', prompt: '', isNormalized: false, byDecade: false, periodLabel: '',
        xAxisLabel: '', valueAxisLabel: '', points: [], lines: [], caption: '', notes: [], table,
      },
    };
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/volume-scopes': indexed,
      '/api/v1/analytics/context': context,
      '/api/v1/analytics/people': answer,
    });
    return renderAt('/analytics/people');
  };

  it('lists Person Analytics’ with the reader’s scopes open, one that is off saying why, and the subseries, subjects and volumes folded', async () => {
    const { router } = people();
    expect(await lists('Analysis scope')).toEqual([
      ['', ['All indexed volumes']],
      ['My Volume Scopes', ['Asia — none indexed yet', 'Berlin (1 of 1 indexed)']],
      ['By Subseries', ['1894', '1961-63']],
      ['By Subject ▸ Arms Control', ['Nuclear Testing (1 of 2 indexed)']],
      ['By Volume ▸ 1894', ['Affairs in Nicaragua']],
      ['By Volume ▸ 1961-63', ['Kennedy-Khrushchev Exchanges']],
    ]);
    // Off, it is read, and pressed it chooses nothing and leaves the panel open.
    const off = scopeChoice('Analysis scope', 'none:5E17F000-0000-4000-8000-0000000000B2')!;
    expect(off.getAttribute('aria-disabled')).toBe('true');
    fireEvent.click(off);
    expect(screen.getByRole('searchbox', { name: 'Search scopes…' })).toBeTruthy();
    expect(router.state.location.search).not.toHaveProperty('volumes');
  });

  it('chooses Person Analytics’ scope by typing, by opening a folded list, and by the keyboard alone (S38f)', async () => {
    const { router } = people();
    await lists('Analysis scope');
    await typeScope('Analysis scope', 'frus1961-63v06', 'Kennedy-Khrushchev Exchanges');
    await asked(router, { volume: 'frus1961-63v06' });
    pickScope('Analysis scope', 'subseries:1894');
    await asked(router, { subseries: '1894' });
    expect(router.state.location.search).not.toHaveProperty('volume');
    await keyScope('Analysis scope', 'berlin', 'Berlin (1 of 1 indexed)');
    await asked(router, { volumes: 'frus1961-63v06', scopeLabel: 'Berlin' });
    expect(router.state.location.search).not.toHaveProperty('subseries');
    expect(document.activeElement).toBe(scopePicker('Analysis scope'));
  });

  const archival = () => {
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
    return renderAt('/analytics/archives');
  };

  it('lists Archival Analytics’ with the reader’s scopes and the presidencies open, and the subseries, subjects and volumes folded', async () => {
    archival();
    expect(await lists('Analysis scope')).toEqual([
      ['', ['Whole corpus']],
      ['My Volume Scopes', ['Asia (1 of 1 indexed)', 'Berlin (1 of 1 indexed)']],
      ['Administration', ['John F. Kennedy']],
      ['By Subseries', ['1894', '1961-63']],
      ['By Subject ▸ Arms Control', ['Nuclear Testing (1 of 2 indexed)']],
      ['By Volume ▸ 1894', ['Affairs in Nicaragua']],
      ['By Volume ▸ 1961-63', ['Kennedy-Khrushchev Exchanges']],
    ]);
  });

  it('chooses Archival Analytics’ scope by typing, by opening a folded list, and by the keyboard alone (S38f)', async () => {
    const { router } = archival();
    await lists('Analysis scope');
    await typeScope('Analysis scope', 'khrushchev', 'Kennedy-Khrushchev Exchanges');
    await asked(router, { volume: 'frus1961-63v06' });
    pickScope('Analysis scope', 'subseries:1894');
    await asked(router, { subseries: '1894' });
    await keyScope('Analysis scope', 'kennedy', 'John F. Kennedy');
    await asked(router, { administration: 'kennedy' });
    expect(router.state.location.search).not.toHaveProperty('subseries');
    expect(document.activeElement).toBe(scopePicker('Analysis scope'));
  });

  const about = () => {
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
    return renderAt('/about');
  };

  it('lists About the Series’ with the reader’s scopes open before the subseries and subjects, folded', async () => {
    about();
    expect(await lists('Scope: Whole series')).toEqual([
      ['', ['Whole series']],
      ['My Volume Scopes', ['Asia (1 volume)', 'Berlin (1 volume)']],
      ['By Subseries ▸ 1890s', ['1894']],
      ['By Subseries ▸ 1960s', ['1961-63']],
      ['By Subject ▸ Arms Control', ['Nuclear Testing']],
    ]);
    // The subjects under their section's title, as the app's menu has them.
    const panel = openScopes('Scope: Whole series');
    expect(panel.querySelector('.scope-picker-note')?.textContent).toBe('Subjects — experimental');
    fireEvent.keyDown(panel, { key: 'Escape' });
    expect(screen.queryByRole('searchbox')).toBeNull();
  });

  it('chooses About the Series’ scope by typing, by opening a folded list, and by the keyboard alone (S38f)', async () => {
    const { router } = about();
    await lists('Scope: Whole series');
    await typeScope('Scope: Whole series', 'nuclear', 'Nuclear Testing');
    await asked(router, { topic: 'Arms Control', subtopic: 'Nuclear Testing' });
    pickScope('Scope: Whole series', 'subseries:1894');
    await asked(router, { subseries: '1894' });
    await keyScope('Scope: Whole series', 'berlin', 'Berlin (1 volume)');
    await asked(router, { volumes: 'frus1961-63v06', scopeLabel: 'Berlin' });
    expect(document.activeElement).toBe(scopePicker('Scope: Whole series'));
  });
});
