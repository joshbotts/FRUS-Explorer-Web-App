// About the Series' page (PLAN's S38a): the lines under a chart; a scope whose volumes print no source notes, which keeps its
// menu and its years; a page whose data the server couldn't read, which is its words alone; a term with no volume to list,
// with the switch to turn on in bold; and what Reset says it brings back.
import { cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { AdministrationsAnswer, GeographyAnswer, SeriesChart, SeriesContext, SeriesFrame, SourcingAnswer } from '../api/aboutSeries';
import { said } from '../test/access';
import { me } from '../test/notes';
import { ready, renderAt, stubServer } from '../test/renderRoute';
import { pickScope } from '../test/scope';

// A chart's place alone: what Vega draws is archivalRules.test.ts's.
vi.mock('./VegaChart', () => ({ VegaChart: ({ label }: { label: string }) => <div role="img" aria-label={label} /> }));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const context: SeriesContext = {
  pages: [
    { id: 'series-geography', title: 'Geographic Emphasis', subtitle: 'Which regions the series covers most', defaultEnd: 1993 },
    { id: 'series-sourcing', title: 'Archival Sourcing', subtitle: 'Where the series drew its documents from', defaultEnd: 1993 },
    { id: 'series-administrations', title: 'Administration Profiles', subtitle: 'How coverage is distributed', defaultEnd: 2026 },
  ],
  decades: [{ label: '1860s', subseries: ['1861'] }, { label: '1960s', subseries: ['1961-63'] }],
  topics: [],
  seriesVolumeIds: ['frus1861', 'frus1961-63v06'],
  floorYear: 1861,
  earliestYear: 1776,
};

function frame(name = 'Whole series', fields: Partial<SeriesFrame> = {}): SeriesFrame {
  return { scopeLabel: `Scope: ${name}`, scopeName: name, isNarrowed: name !== 'Whole series', start: 1861, end: 1993, defaultEnd: 1993, isCustomRange: false, ...fields };
}

function chart(id: string, title: string, notes: string[]): SeriesChart {
  return { id, title, caption: `${title}, in words.`, notes, xLabel: 'Decade', yLabel: 'Share', marks: [], series: [], table: { title, columns: ['Decade'], rows: [['1990']] } };
}

const wholeDecades = 'By decade, this chart counts whole decades, so it includes years outside 1933–1993.';
const lastDecade = 'The 1990s have one volume so far.';

const geography: GeographyAnswer = {
  frame: frame('Whole series', { start: 1933, isCustomRange: true }),
  intro: 'Where in the world does the series look?',
  charts: [chart('trend', 'Regional emphasis over time', [wholeDecades, lastDecade]), chart('totals', 'Overall regional emphasis', [])],
  caveats: { title: 'About these figures', lines: ['Place tags are editorial tags on the volume.'] },
};

const sourcing: SourcingAnswer = {
  frame: frame(),
  supportsScope: true,
  intro: 'Where did the editors find the documents?',
  filter: {
    label: 'Categories: all', accessibilityLabel: 'Provenance categories shown', accessibilityValue: 'All shown',
    categories: [
      { value: 'lotFile', name: 'Lot Files', shown: true, enabled: true },
      { value: 'unrecognized', name: 'Other Sources', shown: true, enabled: true },
    ],
  },
  charts: [chart('mix', 'Archival provenance over time', [lastDecade])],
  topCollections: { title: 'The Collections These Volumes Draw On Most', caption: 'Ranked.', rows: [], legend: [], footnotes: ['The list shows 12 of the 753 collections.'] },
  archivalLink: 'Open Archival Analytics',
  archivalLinkDetail: 'Names the collections.',
  caveats: { title: 'About these figures', lines: ['These figures come from source notes.'] },
};

const scopeEmpty = {
  title: 'No Source Notes in This Scope',
  lines: ['No volume in this scope prints source notes. The volumes for 1906 and earlier have none. Choose another scope above.'],
};

function administrations(volumesEmpty?: string): AdministrationsAnswer {
  return {
    frame: frame('1952-54', { end: 2026, defaultEnd: 2026 }),
    intro: 'Whose foreign policy does the series document?',
    toggle: { title: 'Include documents dated to a span', subtitle: 'Some documents are dated to a span of days.', isOn: volumesEmpty === undefined },
    charts: [chart('perYear', 'Volumes per Year in Office', [])],
    detail: {
      title: 'Administration detail', pickerLabel: 'Administration', choices: [{ id: 'kennedy', label: 'John F. Kennedy' }], focus: 'kennedy',
      president: 'John F. Kennedy', party: 'Democratic', partyName: 'Democratic', stats: [{ label: 'Term', value: '1961–1963' }],
      volumesHeader: 'Volumes covering this administration (0)', volumesCaption: 'Each volume’s share.', volumesEmpty,
      volumes: volumesEmpty === undefined ? [{ id: 'frus1952-54Guat', title: 'Guatemala', documents: '1 document', proportion: '1%' }] : [],
    },
    caveats: { title: 'About these figures', lines: ['A document counts toward an administration.'] },
  };
}

/** The page at `address`, each dashboard answered with what `answers` gives it. */
function open(address: string, answers: Record<string, unknown>) {
  stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/me/volume-scopes': { total: 0, items: [] },
    '/api/v1/about/context': context,
    ...Object.fromEntries(Object.entries(answers).map(([page, answer]) => [`/api/v1/about/${page}`, answer])),
  });
  return renderAt(address);
}

describe('About the Series', () => {
  it('sets a chart’s lines under it, in their order, and none under a chart that has none', async () => {
    open('/about?page=geography&from=1933', { geography });
    const trend = await screen.findByRole('region', { name: 'Regional emphasis over time' });
    const lines = [within(trend).getByText(wholeDecades), within(trend).getByText(lastDecade)];
    const drawn = await within(trend).findByRole('img');
    expect(drawn.compareDocumentPosition(lines[0]!) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(lines[0]!.compareDocumentPosition(lines[1]!) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    // The table is part of the chart, above them.
    expect(within(trend).getByRole('table').compareDocumentPosition(lines[0]!) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    const totals = screen.getByRole('region', { name: 'Overall regional emphasis' });
    expect([...totals.querySelectorAll('p')].map((each) => each.textContent)).toEqual(['Overall regional emphasis, in words.']);
  });

  it('says that a scope has no source notes under its menu and its years, which bring the charts back', async () => {
    const { router } = open('/about?page=sourcing', {
      sourcing: (url: URL) => (url.searchParams.get('subseries') === '1861' ? { ...sourcing, frame: frame('1861'), charts: [], scopeEmpty } : sourcing),
    });
    await screen.findByRole('region', { name: 'Archival provenance over time' });
    expect(screen.getByText('Categories: all')).toBeTruthy();
    pickScope('Scope: Whole series', 'subseries:1861');
    expect(await screen.findByRole('heading', { level: 3, name: 'No Source Notes in This Scope' })).toBeTruthy();
    expect(screen.getByText(scopeEmpty.lines[0]!)).toBeTruthy();
    // It is said, since the charts went.
    await waitFor(() => expect(said()).toBe('No Source Notes in This Scope'));
    // Neither the charts, the categories, the collections nor the foot's lines, which have nothing to be about.
    for (const gone of ['Categories: all', 'Open Archival Analytics', 'About these figures', 'The Collections These Volumes Draw On Most']) {
      expect(screen.queryByText(gone), gone).toBeNull();
    }
    expect(screen.queryByRole('region', { name: 'Archival provenance over time' })).toBeNull();
    // The years are there, and the way back to the whole series.
    expect(screen.getByRole('spinbutton', { name: 'Start year' })).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: 'Reset scope to the whole series' }));
    await screen.findByRole('region', { name: 'Archival provenance over time' });
    expect(router.state.location.search).not.toHaveProperty('subseries');
    await waitFor(() => expect(said()).toBe('The charts are updated.'));
  });

  it('gives a page whose data the server couldn’t read its words alone, with no scope or years to choose', async () => {
    const empty = { title: 'No Data on Source Notes', lines: ['This server couldn’t read its data on source notes. Ask the person who runs it to restart or update it.'] };
    open('/about?page=sourcing', { sourcing: { ...sourcing, charts: [], empty } });
    expect(await screen.findByRole('heading', { level: 3, name: 'No Data on Source Notes' })).toBeTruthy();
    expect(screen.getByText(empty.lines[0]!)).toBeTruthy();
    expect(screen.queryByRole('spinbutton', { name: 'Start year' })).toBeNull();
    expect(screen.queryByRole('button', { name: /^Scope: / })).toBeNull();
    expect(screen.queryByText(sourcing.intro)).toBeNull();
  });

  it('says why a term has no volume to list, with the switch’s name in bold, and lists its volumes once it is on', async () => {
    const line = 'In this scope, this administration’s documents are all dated to a span of days. To list their volumes, turn on **Include documents dated to a span**.';
    open('/about?page=administrations&subseries=1952-54&administration=kennedy', {
      administrations: (url: URL) => administrations(url.searchParams.get('editorialNotes') === 'true' ? undefined : line),
    });
    const detail = await screen.findByRole('region', { name: 'Administration detail' });
    const named = within(detail).getByText('Include documents dated to a span');
    expect(named.tagName).toBe('STRONG');
    expect(named.parentElement?.textContent).toBe(line.replaceAll('**', ''));
    fireEvent.click(screen.getByRole('checkbox', { name: 'Include documents dated to a span' }));
    expect(await screen.findByRole('link', { name: 'Guatemala' })).toBeTruthy();
    expect(screen.queryByText(/are all dated to a span of days/)).toBeNull();
  });

  it('has Reset say that it brings back every volume too, but on Archival Sourcing, whose Reset leaves the scope', async () => {
    const custom = { frame: frame('Whole series', { start: 1933, isCustomRange: true }) };
    open('/about?page=geography&from=1933', { geography, sourcing: { ...sourcing, ...custom } });
    await screen.findByRole('region', { name: 'Regional emphasis over time' });
    expect(screen.getByTitle('Show every year and every volume again.').textContent).toBe('Reset');
    cleanup();
    open('/about?page=sourcing&from=1933', { geography, sourcing: { ...sourcing, ...custom } });
    await screen.findByRole('region', { name: 'Archival provenance over time' });
    expect(screen.getByTitle('Show every year again.').textContent).toBe('Reset');
    expect(screen.queryByTitle('Show every year and every volume again.')).toBeNull();
  });
});
