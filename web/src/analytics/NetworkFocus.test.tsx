// Where the keyboard goes as a network of the analytics is explored (PLAN's S36c): to the list box of the graph that
// comes, since Explore and Back go with the graph they were pressed on, unless the reader has gone on before it comes.
// jsdom draws no canvas, so each network's stands in.
import { cleanup, fireEvent, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { AnalyticsContext } from '../api/analytics';
import type { ArchivalContext, NetworkAnswer as ArchivalNetwork, NetworkNode as ArchivalNode } from '../api/archivalAnalytics';
import type { NetworkAnswer, NetworkNode, PersonAnswer } from '../api/personAnalytics';
import { framesPass, gate } from '../test/held';
import { me } from '../test/notes';
import { ready, renderAt, stubServer } from '../test/renderRoute';

vi.mock('./NetworkCanvas', () => ({ NetworkCanvas: () => null }));
vi.mock('./ArchivalNetworkCanvas', () => ({ ArchivalNetworkCanvas: () => null }));

beforeEach(() => {
  // Each observed frame is reported once, as it is observed.
  vi.stubGlobal(
    'ResizeObserver',
    class {
      readonly callback: ResizeObserverCallback;
      constructor(callback: ResizeObserverCallback) {
        this.callback = callback;
      }
      observe() {
        const entry = { contentRect: { width: 720, height: 420 } };
        queueMicrotask(() => this.callback([entry as unknown as ResizeObserverEntry], this as unknown as ResizeObserver));
      }
      unobserve() {}
      disconnect() {}
    },
  );
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const press = (name: string) => {
  const button = screen.getByRole('button', { name });
  button.focus();
  fireEvent.click(button);
};

/** Shows the partner the keyboard is on, from the list box of the graph around `name`. */
const showPartner = async (name: string) => {
  const list = await screen.findByRole('listbox', { name });
  list.focus();
  fireEvent.keyDown(list, { key: 'Enter' });
};

/**
 * Presses Explore and then Back, in a graph around each of two, each answered once the reader has gone on to `place`, or
 * has waited for it where there is none: the list box of the graph that comes has the keyboard then, and else the reader's
 * place keeps it.
 */
async function explores({ first, second, explore, place }: { first: string; second: string; explore: string; place?: () => HTMLElement }, shut: () => () => void) {
  await showPartner(first);
  await screen.findByRole('button', { name: explore });
  for (const { button, comes } of [{ button: explore, comes: second }, { button: 'Back', comes: first }]) {
    const open = shut();
    press(button);
    const gone = place?.();
    gone?.focus();
    open();
    const list = await screen.findByRole('listbox', { name: comes });
    await framesPass();
    await waitFor(() => expect(document.activeElement).toBe(gone ?? list));
  }
}

describe('the keyboard, as the people’s network is explored', () => {
  const context: AnalyticsContext = {
    floorYear: 1861, corpusMaxYear: 1990, earliestYear: 1861, chronologyFrom: '1960-01-01', chronologyTo: '1960-12-31',
    presets: [], colorCounts: [5], defaultColors: 5, indexedVolumeCount: 1, subseries: [], topics: [],
  };
  const table = { title: 'People', columns: [], rows: [] };
  const people: PersonAnswer = {
    years: { start: 1861, end: 1990, isCustom: false },
    chartYears: { start: 1861, end: 1990 },
    scope: { label: 'All indexed volumes' },
    ranking: { heading: '', subtitle: '', rows: [], gathering: false, notes: [], table },
    comparison: {
      heading: '', people: [], missing: [], atCap: false, capNote: '', prompt: '', isNormalized: false, byDecade: false, periodLabel: '', xAxisLabel: '',
      valueAxisLabel: '', points: [], lines: [], caption: '', notes: [], table,
    },
  };
  const person = (rollupId: number, name: string, isFocus: boolean): NetworkNode => ({
    rollupId, name, label: name, isFocus, sharedWithFocus: isFocus ? 0 : 3, accessibilityValue: '3 shared documents', sharedLine: '3 shared documents',
  });
  const around = (focus: number): NetworkAnswer => {
    const nodes = [person(1, 'Kennedy', focus === 1), person(2, 'Khrushchev', focus === 2)];
    return { focus: nodes[focus - 1]!, state: 'graph', nodes, edges: [], totalPartnerCount: 1, capApplied: false, footer: '' };
  };

  it.each([
    ['goes to the list box of the graph that comes', undefined],
    ['stays where the reader has gone on before it comes', () => screen.getByRole('radio', { name: 'Network' })],
  ])('%s', async (_, place) => {
    let held = Promise.resolve();
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/analytics/context': context,
      '/api/v1/analytics/people': people,
      '/api/v1/analytics/people/network': (url: URL) => held.then(() => around(parseInt(url.searchParams.get('focus') ?? '', 10))),
    });
    renderAt('/analytics/people?mode=network&focus=1');
    await explores({ first: 'Co-mention network of Kennedy', second: 'Co-mention network of Khrushchev', explore: 'Explore connections', place }, () => {
      const shut = gate();
      held = shut.opened;
      return shut.open;
    });
  });
});

describe('the keyboard, as the archives’ network is explored', () => {
  const option = (value: string) => ({ value, title: value });
  const context: ArchivalContext = {
    modes: [option('collections'), option('network')], bands: [option('all')], defaultBand: 'all', lenses: [option('any')], weights: [option('volumes')],
    measures: [option('sharedVolumes')], expansions: [option('collapsed')], layers: [], directions: [], thresholds: [0.1, 0.9], defaultThreshold: 0.3,
    subseries: [], topics: [], administrations: [], seriesVolumeIds: [], indexedVolumeCount: 1, researchGuide: 'Guide', methodPointer: 'Method',
  };
  const names: Record<string, string> = { c1: 'Lot 66 D 204', c2: 'Lot 59 D 95' };
  const node = (id: string): ArchivalNode => ({
    id, label: names[id]!, name: names[id]!, kind: 'collection', category: 'lot', categoryName: 'Lot files', sharedVolumes: 2, relativeStrength: 0.5,
    radius: 8, selectedRadius: 10, accessibilityValue: '2 shared volumes', isCollection: true,
  });
  const around = (focus: string, selected?: string): ArchivalNetwork => ({
    focus: { id: focus, name: names[focus]!, label: names[focus]!, drawnLabel: names[focus]! },
    measure: 'sharedVolumes', usageAvailable: true, expansion: 'collapsed', threshold: 0.3, thresholdText: '30%',
    nodes: [node(focus === 'c1' ? 'c2' : 'c1')], labels: [], sectors: [],
    dock: {
      title: 'Network', summary: '', legend: ['Collections', 'Classes'],
      ...(selected ? { node: { id: selected, name: names[selected]!, caption: '', detail: '', isCollection: true } } : {}),
    },
  });

  it.each([
    ['goes to the list box of the graph that comes', undefined],
    ['stays where the reader has gone on before it comes', () => screen.getByRole('slider', { name: 'Show links above' })],
  ])('%s', async (_, place) => {
    let held = Promise.resolve();
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/analytics/archives/context': context,
      '/api/v1/analytics/archives/network': (url: URL) =>
        held.then(() => around(url.searchParams.get('focus') ?? 'c1', url.searchParams.get('selected') ?? undefined)),
    });
    renderAt('/analytics/archives?mode=network');
    await explores({ first: 'Collections cited in the same volumes as Lot 66 D 204', second: 'Collections cited in the same volumes as Lot 59 D 95', explore: 'Explore This Collection', place }, () => {
      const shut = gate();
      held = shut.opened;
      return shut.open;
    });
  });
});
