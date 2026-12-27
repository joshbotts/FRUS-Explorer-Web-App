// The people Person Analytics' addresses keep, and those its two fields find (PLAN's S42a). A server that has numbered
// everyone again since an address was made answers as `/api/v1/analytics/people` does: with each person by the number and
// the name it has for them now, and with whom its volumes don't list. jsdom draws no chart, so each one's data stands in.
import { cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { AnalyticsContext } from '../api/analytics';
import type { NetworkAnswer, NetworkNode, PersonAnswer, PersonMatch } from '../api/personAnalytics';
import { hearing, said } from '../test/access';
import { me } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

vi.mock('./VegaChart', () => ({
  VegaChart: ({ label, spec }: { label: string; spec: { data?: { values?: { label: string; dimmed?: boolean }[] } } }) => (
    <div role="img" aria-label={label} data-dimmed={(spec.data?.values ?? []).filter((row) => row.dimmed).map((row) => row.label).join('; ')} />
  ),
}));
vi.mock('./NetworkCanvas', () => ({ NetworkCanvas: ({ shown }: { shown?: number }) => <div data-testid="canvas" data-shown={shown} /> }));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const context: AnalyticsContext = {
  floorYear: 1861, corpusMaxYear: 1990, earliestYear: 1861, chronologyFrom: '1960-01-01', chronologyTo: '1960-12-31',
  presets: [], colorCounts: [5], defaultColors: 5, indexedVolumeCount: 1, subseries: [], topics: [],
};
const table = (title: string, columns: string[] = [], rows: string[][] = []) => ({ title, columns, rows });

/** The index as it is now: everyone past Baker has moved one on since the addresses below were made. */
const now = ['Baker, James A.', 'Kennedy, John F.', 'Kissinger, Henry A.', 'Rusk, David Dean', 'Zhou Enlai', 'Zorin, Valerian A.'];
const number = (name: string) => now.indexOf(name) + 1;

/** Whom the server finds for an address's `value`: by the name, and by the number where there is none. */
function found(value: string): { rollupId: number; name: string } | undefined {
  const [, digits = '', name] = /^(\d+)(?: (.*))?$/.exec(value) ?? [];
  const current = name ?? now[Number(digits) - 1];
  return current !== undefined && now.includes(current) ? { rollupId: number(current), name: current } : undefined;
}

function charts(url: URL): PersonAnswer {
  const asked = url.searchParams.getAll('people');
  const people = asked.map(found).filter((person) => person !== undefined);
  const missing = asked.filter((each) => !found(each));
  const names = missing.map((each) => each.replace(/^\d+ ?/, '')).filter(Boolean);
  return {
    years: { start: 1861, end: 1990, isCustom: false },
    chartYears: { start: 1861, end: 1990 },
    scope: { label: 'All indexed volumes' },
    ranking: {
      heading: 'Most-Mentioned People', subtitle: '',
      rows: now.map((name) => ({ rollupId: number(name), name, axisLabel: name, documents: 2, documentsLabel: '2 documents' })),
      gathering: false, notes: [],
      table: table('Most-Mentioned People', ['Rank', 'Person'], now.map((name, index) => [String(index + 1), name])),
    },
    comparison: {
      heading: 'Mention Trajectories', people, missing: missing.map((each) => parseInt(each, 10)),
      ...(names.length > 0 ? { missingNote: `The comparison leaves out “${names.join('” and “')}.”` } : {}),
      atCap: people.length >= 5, capNote: 'Comparison is limited to 5 people.', prompt: 'Add up to 5 people.', isNormalized: false, byDecade: false,
      periodLabel: 'Year', xAxisLabel: 'Year', valueAxisLabel: 'Documents', points: [], lines: [], caption: '', notes: [], table: table('Mention Trajectories'),
    },
  };
}

function around(url: URL): NetworkAnswer | ProblemAnswer {
  const focus = found(url.searchParams.get('focus') ?? '');
  if (!focus) return new ProblemAnswer(404, 'PERSON_NOT_FOUND', 'This server’s volumes list no one by the name “Baker, Lewis.”');
  const node = (name: string): NetworkNode => ({
    rollupId: number(name), name, label: name, isFocus: name === focus.name, sharedWithFocus: 3,
    accessibilityValue: '3 shared documents', sharedLine: `3 shared documents with ${focus.name}`,
  });
  const nodes = [node(focus.name), ...now.filter((name) => name !== focus.name).map(node)];
  return { focus: nodes[0]!, state: 'graph', nodes, edges: [], totalPartnerCount: nodes.length - 1, capApplied: false, footer: '' };
}

const zhou: PersonMatch = { rollupId: number('Zhou Enlai'), name: 'Zhou Enlai', printedSpelling: 'Chou En-lai', mentions: 1_245 };

function server(answers: Record<string, unknown> = {}) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/analytics/context': context,
    '/api/v1/analytics/people': charts,
    '/api/v1/analytics/people/network': around,
    '/api/v1/analytics/people/search': { people: [zhou], gathering: false },
    ...answers,
  });
}

/** What the page last asked the server for at `path`, by its field `name`. */
function lastAsked(fetch: ReturnType<typeof server>, path: string, name: string): string[] {
  const asked = fetch.mock.calls.map(([url]) => new URL(String(url), 'http://localhost')).filter((url) => url.pathname === path);
  return asked.at(-1)?.searchParams.getAll(name) ?? [];
}

const searchOf = (router: ReturnType<typeof renderAt>['router']) => (router.state.matches.at(-1)?.search ?? {}) as Record<string, unknown>;
const chips = () => [...document.querySelectorAll('.person-chips a')].map((link) => link.textContent);
const row = (name: string) => within(screen.getByRole('table', { name: 'Most-Mentioned People' })).getByRole('button', { name });
const pressed = () =>
  within(screen.getByRole('table', { name: 'Most-Mentioned People' })).getAllByRole('button', { pressed: true }).map((button) => button.textContent);

describe('a kept comparison', () => {
  it('is of the same people once the index has numbered everyone again, in the chips, the ranking and the address’s next entry', async () => {
    const fetch = server();
    // Kissinger was the second of the people when this address was made, and Kennedy is now.
    const { router } = renderAt('/analytics/people?people=2+Kissinger%2C+Henry+A.&people=3+Rusk%2C+David+Dean');
    await waitFor(() => expect(chips()).toEqual(['Kissinger, Henry A.', 'Rusk, David Dean']));
    expect(lastAsked(fetch, '/api/v1/analytics/people', 'people')).toEqual(['2 Kissinger, Henry A.', '3 Rusk, David Dean']);
    expect(pressed()).toEqual(['Kissinger, Henry A.', 'Rusk, David Dean']);
    expect((await screen.findByRole('img', { name: /^Most-Mentioned People/ })).dataset.dimmed).toBe('Baker, James A.; Kennedy, John F.; Zhou Enlai; Zorin, Valerian A.');
    // Search is opened for them by the number they have now, and by their name.
    const link = new URL((screen.getByRole('link', { name: 'Kissinger, Henry A.' }) as HTMLAnchorElement).href);
    expect([link.searchParams.get('personRollupId'), link.searchParams.get('personLabel')]).toEqual(['3', 'Kissinger, Henry A.']);
    // Another change of the page leaves the address's people as they are.
    await userEvent.click(screen.getByRole('checkbox', { name: 'By decade' }));
    await waitFor(() => expect(searchOf(router)).toMatchObject({ decade: 'on', people: ['2 Kissinger, Henry A.', '3 Rusk, David Dean'] }));

    await userEvent.click(row('Kennedy, John F.'));
    await waitFor(() => expect(chips()).toEqual(['Kissinger, Henry A.', 'Rusk, David Dean', 'Kennedy, John F.']));
    expect(searchOf(router)).toMatchObject({ people: ['3 Kissinger, Henry A.', '4 Rusk, David Dean', '2 Kennedy, John F.'] });
    expect(router.state.location.href).toContain('people=3+Kissinger%2C+Henry+A.&people=4+Rusk%2C+David+Dean&people=2+Kennedy%2C+John+F.');
    await userEvent.click(row('Rusk, David Dean'));
    await waitFor(() => expect(chips()).toEqual(['Kissinger, Henry A.', 'Kennedy, John F.']));
    await userEvent.click(screen.getByRole('button', { name: 'Remove Kissinger, Henry A. from comparison' }));
    await waitFor(() => expect(chips()).toEqual(['Kennedy, John F.']));
    await userEvent.click(screen.getByRole('button', { name: 'Remove Kennedy, John F. from comparison' }));
    await waitFor(() => expect(searchOf(router)).toMatchObject({ people: undefined }));
  });

  it('says whom it leaves out, and keeps them in the address until the comparison changes', async () => {
    server();
    const { router } = renderAt('/analytics/people?people=1+Baker%2C+Lewis&people=2+Kissinger%2C+Henry+A.');
    expect(await screen.findByText('The comparison leaves out “Baker, Lewis.”')).toBeTruthy();
    expect(chips()).toEqual(['Kissinger, Henry A.']);
    // Whoever has his number now is not him.
    expect(pressed()).toEqual(['Kissinger, Henry A.']);
    expect(searchOf(router)).toMatchObject({ people: ['1 Baker, Lewis', '2 Kissinger, Henry A.'] });
    await userEvent.click(row('Zhou Enlai'));
    await waitFor(() => expect(searchOf(router)).toMatchObject({ people: ['3 Kissinger, Henry A.', '5 Zhou Enlai'] }));
    await waitFor(() => expect(screen.queryByText('The comparison leaves out “Baker, Lewis.”')).toBeNull());
  });

  it('of numbers alone, as an address had before, is of whoever has them now', async () => {
    server();
    const { router } = renderAt('/analytics/people?people=2&people=99&people=3');
    await waitFor(() => expect(chips()).toEqual(['Kennedy, John F.', 'Kissinger, Henry A.']));
    expect(pressed()).toEqual(['Kennedy, John F.', 'Kissinger, Henry A.']);
    expect(screen.queryByText(/leaves out/)).toBeNull();
    await userEvent.click(row('Kennedy, John F.'));
    await waitFor(() => expect(searchOf(router)).toMatchObject({ people: ['3 Kissinger, Henry A.'] }));
  });

  it('holds five, whom it finds, and leaves room for as many as it leaves out', async () => {
    server();
    const { router } = renderAt(
      `/analytics/people?${new URLSearchParams(['9 Baker, Lewis', '1 Kennedy, John F.', '2 Kissinger, Henry A.', '3 Rusk, David Dean', '4 Zhou Enlai'].map((person) => ['people', person])).toString()}`,
    );
    await waitFor(() => expect(chips()).toHaveLength(4));
    const field = screen.getByRole('searchbox', { name: 'Add a person to compare…' }) as HTMLInputElement;
    expect(field.readOnly).toBe(false);
    await userEvent.click(row('Zorin, Valerian A.'));
    await waitFor(() => expect(chips()).toHaveLength(5));
    expect(searchOf(router).people).toEqual(['2 Kennedy, John F.', '3 Kissinger, Henry A.', '4 Rusk, David Dean', '5 Zhou Enlai', '6 Zorin, Valerian A.']);
    expect(field.readOnly).toBe(true);
    expect((row('Baker, James A.') as HTMLButtonElement).disabled).toBe(true);
  });

  it('answers a second press before the first is computed', async () => {
    let held: Promise<unknown> = Promise.resolve();
    server({ '/api/v1/analytics/people': (url: URL) => held.then(() => charts(url)) });
    const { router } = renderAt('/analytics/people?people=2+Kissinger%2C+Henry+A.');
    await waitFor(() => expect(pressed()).toEqual(['Kissinger, Henry A.']));
    let open = () => {};
    held = new Promise<void>((resolve) => (open = resolve));
    fireEvent.click(row('Kennedy, John F.'));
    await waitFor(() => expect(pressed()).toEqual(['Kennedy, John F.', 'Kissinger, Henry A.']));
    fireEvent.click(row('Kissinger, Henry A.'));
    await waitFor(() => expect(searchOf(router)).toMatchObject({ people: ['2 Kennedy, John F.'] }));
    expect(pressed()).toEqual(['Kennedy, John F.']);
    open();
    await waitFor(() => expect(chips()).toEqual(['Kennedy, John F.']));
  });
});

describe('the add field and the focus search', () => {
  it('find a person by a spelling a volume prints, show it, and keep whom they add by number and name', async () => {
    const fetch = server();
    const { router } = renderAt('/analytics/people');
    const field = await screen.findByRole('searchbox', { name: 'Add a person to compare…' });
    await userEvent.type(field, ' Chou En-lai');
    const match = within(await screen.findByRole('list', { name: 'Matching people' })).getByRole('button');
    expect(match.getAttribute('aria-label')).toBe('Zhou Enlai, Also printed as “Chou En-lai”, 1,245 documents');
    expect([...match.querySelectorAll('.person-match > span, .count')].map((part) => part.textContent)).toEqual(['Zhou Enlai', 'Also printed as “Chou En-lai”', '1,245']);
    expect(lastAsked(fetch, '/api/v1/analytics/people/search', 'q')).toEqual(['Chou En-lai']);
    expect(fetch.mock.calls.filter(([url]) => String(url).includes('/people/search'))).toHaveLength(1);
    await waitFor(() => expect(said()).toBe('1 matching person'));
    await userEvent.click(match);
    await waitFor(() => expect(searchOf(router)).toMatchObject({ people: ['5 Zhou Enlai'] }));
    expect(screen.queryByRole('list', { name: 'Matching people' })).toBeNull();
    expect(document.activeElement).toBe(field);
    // Someone compared already is offered as taken.
    await waitFor(() => expect(chips()).toEqual(['Zhou Enlai']));
    await userEvent.type(field, 'zhou');
    expect((within(await screen.findByRole('list', { name: 'Matching people' })).getByRole('button') as HTMLButtonElement).disabled).toBe(true);
  });

  it('list the first six, as they say, and say that no one has the name, that no one is gathered yet, or why it can’t be looked up', async () => {
    const many = now.map((name) => ({ rollupId: number(name), name, mentions: 2 }));
    server({
      '/api/v1/analytics/people/search': (url: URL) => {
        const name = url.searchParams.get('q');
        if (name === 'a') return { people: [...many, zhou], gathering: false };
        if (name === 'who') return { people: [], gathering: true };
        return name === 'zz' ? { people: [], gathering: false } : new ProblemAnswer(503, 'INDEX_NOT_READY', 'No index is being served yet.');
      },
    });
    renderAt('/analytics/people');
    const field = await screen.findByRole('searchbox', { name: 'Add a person to compare…' });
    const type = (name: string) => fireEvent.change(field, { target: { value: name } });
    type('a');
    expect(within(await screen.findByRole('list', { name: 'Matching people' })).getAllByRole('button')).toHaveLength(6);
    await waitFor(() => expect(said()).toBe('The first 6 matching people'));
    type('zz');
    expect(await screen.findByText('No name in the lists of persons in this server’s volumes matches “zz.”')).toBeTruthy();
    await waitFor(() => expect(said()).toBe('No name in the lists of persons in this server’s volumes matches “zz.”'));
    type('who');
    expect(await screen.findByText('People appear here once this server finishes indexing its volumes.')).toBeTruthy();
    await waitFor(() => expect(said()).toBe('People appear here once this server finishes indexing its volumes.'));
    const heard = hearing();
    type('x');
    expect((await screen.findByRole('alert')).textContent).toBe('No index is being served yet.');
    expect(heard).toEqual([]);
  });
});

describe('a kept network', () => {
  it('is around the same person once the index has numbered everyone again, and Explore and Back keep each by number and name', async () => {
    const fetch = server();
    const { router } = renderAt('/analytics/people?mode=network&focus=2+Kissinger%2C+Henry+A.');
    const list = await screen.findByRole('listbox', { name: 'Co-mention network of Kissinger, Henry A.' });
    expect(screen.getByRole('heading', { level: 2, name: 'Focus: Kissinger, Henry A.' })).toBeTruthy();
    expect(lastAsked(fetch, '/api/v1/analytics/people/network', 'focus')).toEqual(['2 Kissinger, Henry A.']);
    list.focus();
    fireEvent.keyDown(list, { key: 'End' });
    fireEvent.keyDown(list, { key: 'Enter' });
    expect((await screen.findByRole('heading', { level: 3 })).textContent).toBe('Zorin, Valerian A.');
    expect(screen.getByTestId('canvas').dataset.shown).toBe('6');
    await userEvent.click(screen.getByRole('button', { name: 'Explore connections' }));
    await screen.findByRole('listbox', { name: 'Co-mention network of Zorin, Valerian A.' });
    expect(searchOf(router)).toMatchObject({ focus: '6 Zorin, Valerian A.', trail: ['3 Kissinger, Henry A.'] });
    // A new graph shows no one until they are chosen.
    expect(screen.getByText('Select a person to see their shared documents and connections.')).toBeTruthy();
    await userEvent.click(screen.getByRole('button', { name: 'Back' }));
    await screen.findByRole('listbox', { name: 'Co-mention network of Kissinger, Henry A.' });
    expect(searchOf(router)).toMatchObject({ focus: '3 Kissinger, Henry A.', trail: undefined });
  });

  it('is around the ranking’s first person where the address keeps no one, and around someone the focus search finds', async () => {
    const fetch = server();
    const { router } = renderAt('/analytics/people?mode=network');
    await screen.findByRole('listbox', { name: 'Co-mention network of Baker, James A.' });
    expect(lastAsked(fetch, '/api/v1/analytics/people/network', 'focus')).toEqual(['1 Baker, James A.']);
    await userEvent.type(screen.getByRole('searchbox', { name: 'Set focus person…' }), 'Chou En-lai');
    await userEvent.click(await screen.findByRole('button', { name: 'Zhou Enlai, Also printed as “Chou En-lai”, 1,245 documents' }));
    await screen.findByRole('listbox', { name: 'Co-mention network of Zhou Enlai' });
    expect(searchOf(router)).toMatchObject({ focus: '5 Zhou Enlai' });
  });

  it('says that this server’s volumes don’t list the person, and shows no one else’s', async () => {
    server();
    renderAt('/analytics/people?mode=network&focus=1+Baker%2C+Lewis');
    expect(await screen.findByText('This server’s volumes list no one by the name “Baker, Lewis.”')).toBeTruthy();
    expect(screen.queryByRole('listbox')).toBeNull();
  });

  it('closes the partner shown where the number is someone else’s once the graph is read again', async () => {
    let answer: (url: URL) => NetworkAnswer | ProblemAnswer = around;
    server({ '/api/v1/analytics/people/network': (url: URL) => answer(url) });
    const { client } = renderAt('/analytics/people?mode=network&focus=1+Baker%2C+James+A.');
    const list = await screen.findByRole('listbox', { name: 'Co-mention network of Baker, James A.' });
    list.focus();
    fireEvent.keyDown(list, { key: 'Enter' });
    expect((await screen.findByRole('heading', { level: 3 })).textContent).toBe('Kennedy, John F.');
    // Someone listed before Kennedy now: his number is theirs, and the focus's is what it was.
    answer = (url) => {
      const read = around(url) as NetworkAnswer;
      const [focus, ...partners] = read.nodes;
      const added = { ...partners[0]!, rollupId: 2, name: 'Ball, George W.', label: 'Ball, George W.' };
      return { ...read, nodes: [focus!, added, ...partners.map((node) => ({ ...node, rollupId: node.rollupId + 1 }))] };
    };
    await client.invalidateQueries({ queryKey: ['people', 'network'] });
    expect(await screen.findByRole('option', { name: /^Ball, George W\./ })).toBeTruthy();
    expect(screen.queryByRole('heading', { level: 3 })).toBeNull();
    expect(screen.getByTestId('canvas').dataset.shown).toBeUndefined();
  });

  it('waits for the people a server is still gathering', async () => {
    const waiting = (url: URL): PersonAnswer => {
      const answer = charts(url);
      return { ...answer, ranking: { ...answer.ranking, rows: [], gathering: true, empty: { title: 'No People Found', detail: '' } } };
    };
    const fetch = server({ '/api/v1/analytics/people': waiting });
    renderAt('/analytics/people?mode=network&focus=2+Kissinger%2C+Henry+A.');
    expect(await screen.findByRole('heading', { name: 'Still Gathering People' })).toBeTruthy();
    expect(fetch.mock.calls.filter(([url]) => String(url).includes('/people/network'))).toEqual([]);
  });
});
