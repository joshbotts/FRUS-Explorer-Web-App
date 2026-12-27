// The cross-reference graph's page (PLAN's S23e) over a stubbed server, its canvas stubbed too, since
// jsdom draws no canvas: the banner, the toolbar and its note, the keyboard's walk through the nodes and
// what Enter does, the details, the reference list, and the degree in the address.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { DocumentGraph, GraphNode, GraphTimeline } from '../api/graph';
import { hearing, said } from '../test/access';
import { framesPass, gate } from '../test/held';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

vi.mock('./GraphCanvas', () => ({
  GraphCanvas: (props: { nodes: { id: string }[]; activeNode?: string; selectedNode?: string; onNode: (id: string) => void }) => (
    <div
      data-testid="canvas"
      data-nodes={props.nodes.map((node) => node.id).join(' ')}
      data-active={props.activeNode}
      data-selected={props.selectedNode}
    >
      {props.nodes.map((node) => (
        <i key={node.id} data-testid={`canvas ${node.id}`} onClick={() => props.onNode(node.id)} />
      ))}
    </div>
  ),
}));

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const path = '/api/v1/volumes/frus1961-63v06/documents/d1/graph';
const anchor = '/api/v1/volumes/frus1961-63v06/documents/d1';
const document = {
  document: { volumeId: 'frus1961-63v06', documentId: 'd1', displayTitle: 'Telegram to Moscow', inIndex: true },
  canonicalURL: 'https://history.state.gov/historicaldocuments/frus1961-63v06/d1',
  teiAvailable: true,
};

function answer(fields: Partial<DocumentGraph> = {}): DocumentGraph {
  const central = 'frus1961-63v06/d1';
  return {
    volumeId: 'frus1961-63v06',
    documentId: 'd1',
    centralKey: central,
    subtitle: '1961-63 v6 · Doc 1',
    degree: 2,
    widened: true,
    layout: 'network',
    timelineEligible: false,
    hasUndownloadedSources: true,
    undownloadedCitingVolumeIds: ['frus1952-54v02p1', 'frus1955-57v24'],
    undownloadedCitingCount: 3,
    expandedClusters: [],
    nodes: [
      {
        id: central,
        kind: 'central',
        degree: 0,
        isDownloaded: true,
        label: 'Telegram to Moscow',
        rowTitle: 'Telegram to Moscow',
        isPageNode: false,
        opens: true,
        header: 'Telegram to Moscow',
        volumeId: 'frus1961-63v06',
        volumeName: 'FRUS, 1961–1963, vol. VI',
        documentId: 'd1',
      },
      {
        id: 'frus1961-63v06/d2',
        kind: 'inbound',
        degree: 1,
        isDownloaded: true,
        label: 'Inbound: Memorandum of Conversation',
        title: 'Doc. 2',
        rowTitle: 'Memorandum of Conversation',
        rowNumber: '2',
        dateLabel: 'Jan 3, 1961',
        isPageNode: false,
        opens: true,
        header: '2. Memorandum of Conversation',
        dateline: 'Washington, January 3, 1961',
        volumeId: 'frus1961-63v06',
        volumeName: 'FRUS, 1961–1963, vol. VI',
        documentId: 'd2',
        documentNumber: '2',
        connectionCount: 4,
      },
      {
        id: 'cluster/inbound/frus1952-54v02p1',
        kind: 'clusterInbound',
        degree: 1,
        isDownloaded: false,
        label: '31 inbound documents from FRUS, 1952–1954, vol. II, pt. 1',
        title: '31 docs',
        rowTitle: 'cluster/inbound/frus1952-54v02p1',
        isPageNode: false,
        opens: false,
        volumeId: 'frus1952-54v02p1',
        volumeName: 'FRUS, 1952–1954, vol. II, pt. 1',
        count: 31,
      },
      {
        id: 'frus1955-57v24/pg_12',
        kind: 'extended',
        degree: 2,
        isDownloaded: false,
        label: '2 hops: 1955–57, vol. XXIV, p. 12',
        title: 'p. 12',
        rowTitle: '1955–57, vol. XXIV, p. 12',
        isPageNode: true,
        opens: false,
        header: '1955–57, vol. XXIV, p. 12',
        volumeId: 'frus1955-57v24',
        volumeName: 'FRUS, 1955–1957, vol. XXIV',
        documentId: 'pg_12',
        citedPage: 12,
      },
      {
        id: 'unit/frus1961-63v06/d2/c9',
        kind: 'unit',
        degree: 1,
        isDownloaded: true,
        label: 'Unprinted archival material: Lot 59 D 95. Opens the collection record.',
        rowTitle: 'unit/frus1961-63v06/d2/c9',
        isPageNode: false,
        opens: false,
        collectionId: 'c9',
        name: 'Lot 59 D 95',
      },
    ],
    edges: [
      {
        id: `frus1961-63v06/d2->${central}`,
        source: 'frus1961-63v06/d2',
        target: central,
        referenceType: 'footnote',
        contexts: ['See Document 1.'],
        referenceCount: 2,
        degree: 1,
      },
      {
        id: `cluster/inbound/frus1952-54v02p1->${central}`,
        source: 'cluster/inbound/frus1952-54v02p1',
        target: central,
        referenceType: 'footnote',
        contexts: [],
        referenceCount: 31,
        degree: 1,
      },
      {
        id: 'frus1961-63v06/d2->frus1955-57v24/pg_12',
        source: 'frus1961-63v06/d2',
        target: 'frus1955-57v24/pg_12',
        referenceType: 'footnote',
        contexts: [],
        referenceCount: 1,
        degree: 2,
      },
      {
        id: 'frus1961-63v06/d2->unit/frus1961-63v06/d2/c9',
        source: 'frus1961-63v06/d2',
        target: 'unit/frus1961-63v06/d2/c9',
        referenceType: 'footnote',
        contexts: [],
        referenceCount: 1,
        degree: 1,
      },
    ],
    referenceList: { inbound: ['frus1961-63v06/d2', 'cluster/inbound/frus1952-54v02p1'], outbound: [], extended: ['frus1955-57v24/pg_12'] },
    ...fields,
  };
}

describe('the cross-reference graph', () => {
  it('shows the banner, the toolbar with its note, the legend and the reference list', async () => {
    stubServer({ '/readyz': ready, [anchor]: document, [path]: answer() });
    renderAt('/graph/frus1961-63v06/d1');
    // The document's number beside the title, and in the tab, where every graph's was the same until S42d.
    expect(await screen.findByRole('heading', { level: 1, name: 'Cross-References (1961-63 v6 · Doc 1)' })).toBeTruthy();
    expect(window.document.title).toBe('Cross-References (1961-63 v6 · Doc 1) – FRUS Explorer for Teams');
    expect(await screen.findByRole('link', { name: 'Back to Telegram to Moscow' })).toBeTruthy();
    expect(
      await screen.findByText('3 documents in 2 volumes this server does not hold also cite this one. They are shown without titles.'),
    ).toBeTruthy();
    // The picker shows the degree the reader chose, one, and the note says the graph was widened.
    expect((screen.getByRole('radio', { name: '1 hop' }) as HTMLInputElement).checked).toBe(true);
    expect(screen.getByText('Few direct references, so this shows 2 hops')).toBeTruthy();
    // Too few dates for a timeline: the layout picker is set aside.
    expect(screen.getByRole('radio', { name: 'Timeline' }).matches(':disabled')).toBe(true);
    const legend = screen.getByRole('list', { name: 'Graph legend' });
    expect(within(legend).getByText('Not printed')).toBeTruthy();
    // The reference list's sections, each row its number and title, its date, volume and count.
    expect(screen.getByRole('heading', { level: 2, name: 'Cites This Document' })).toBeTruthy();
    expect(screen.getByRole('heading', { level: 2, name: 'Further Hops' })).toBeTruthy();
    expect(screen.queryByRole('heading', { level: 2, name: 'Cited By This Document' })).toBeNull();
    const row = screen.getByRole('button', { name: 'Inbound: Memorandum of Conversation' });
    expect(row.textContent).toContain('2.Memorandum of Conversation');
    expect(row.textContent).toContain('Jan 3, 1961');
    expect(row.textContent).toContain('×2');
    expect(row.textContent).toContain('See Document 1.');
    expect(within(row.closest('li')!).getByRole('link', { name: 'Open document: 2. Memorandum of Conversation' }).getAttribute('href')).toBe('/doc/frus1961-63v06/d2');
    // A page, which opens nothing, has its Open set aside.
    const page = screen.getByRole('button', { name: '2 hops: 1955–57, vol. XXIV, p. 12' });
    expect((within(page.closest('li')!).getByRole('button', { name: 'Open document: 1955–57, vol. XXIV, p. 12' }) as HTMLButtonElement).disabled).toBe(true);
    expect(screen.getByText('Select a document in the graph or the list below to see its details.')).toBeTruthy();
  });

  it('walks every node by keyboard, in the order of the reference list, and Enter shows a document’s details', async () => {
    stubServer({ '/readyz': ready, [anchor]: document, [path]: answer() });
    const user = userEvent.setup();
    renderAt('/graph/frus1961-63v06/d1');
    const nodes = await screen.findByRole('listbox', { name: 'Cross-reference graph' });
    const spoken = () => {
      const id = nodes.getAttribute('aria-activedescendant');
      return id ? window.document.getElementById(id)?.textContent : undefined;
    };
    nodes.focus();
    expect(spoken()).toBe('Telegram to Moscow');
    const heard: (string | null | undefined)[] = [spoken()];
    for (let step = 0; step < 5; step++) {
      await user.keyboard('{ArrowDown}');
      heard.push(spoken());
    }
    // The central document, the two that cite it, the page further out, then the archival unit; the walk
    // stops at the end.
    expect(heard).toEqual([
      'Telegram to Moscow',
      'Inbound: Memorandum of Conversation',
      '31 inbound documents from FRUS, 1952–1954, vol. II, pt. 1',
      '2 hops: 1955–57, vol. XXIV, p. 12',
      'Unprinted archival material: Lot 59 D 95. Opens the collection record.',
      'Unprinted archival material: Lot 59 D 95. Opens the collection record.',
    ]);
    expect(within(nodes).getByRole('group', { name: 'Inbound References' })).toBeTruthy();
    expect(within(nodes).getByRole('group', { name: 'Archival material' })).toBeTruthy();
    await user.keyboard('{Home}{ArrowDown}');
    expect(screen.getByTestId('canvas').getAttribute('data-active')).toBe('frus1961-63v06/d2');
    await user.keyboard('{Enter}');
    const details = await screen.findByRole('region', { name: '2. Memorandum of Conversation' });
    expect(within(details).getByText('Washington, January 3, 1961')).toBeTruthy();
    expect(within(details).getByText('Referenced in')).toBeTruthy();
    expect(within(details).getByText('See Document 1.')).toBeTruthy();
    expect(within(details).getByRole('link', { name: 'View Document' }).getAttribute('href')).toBe('/doc/frus1961-63v06/d2');
    expect(within(details).getByRole('link', { name: 'Recenter' }).getAttribute('href')).toBe('/graph/frus1961-63v06/d2');
    expect(nodes.querySelector('[aria-selected="true"]')?.textContent).toBe('Inbound: Memorandum of Conversation');
    expect(window.document.activeElement).toBe(nodes);
    // Escape closes the details.
    await user.keyboard('{Escape}');
    expect(screen.queryByRole('region', { name: '2. Memorandum of Conversation' })).toBeNull();
    // The archival unit's details open its collection's record (PLAN's S22d).
    await user.keyboard('{End}{Enter}');
    const unit = await screen.findByRole('region', { name: /Lot 59 D 95/ });
    expect(within(unit).getByRole('link', { name: 'View Collection' }).getAttribute('href')).toBe('/archival-collection?id=c9');
  });

  it('names each document’s volume as a reader does, once, and never by its file (S42d)', async () => {
    // A document of a volume this server doesn't hold, which has no head here: the kit's words say which it is.
    const unheaded: GraphNode = {
      id: 'frus1961-63v05/d134',
      kind: 'inbound',
      degree: 1,
      isDownloaded: false,
      label: 'Inbound: FRUS, 1961–1963, vol. V, Doc. 134',
      rowTitle: 'FRUS, 1961–1963, vol. V, Doc. 134',
      isPageNode: false,
      opens: false,
      volumeId: 'frus1961-63v05',
      volumeName: 'FRUS, 1961–1963, vol. V',
      documentId: 'd134',
    };
    const graph = answer();
    stubServer({
      '/readyz': ready,
      [anchor]: document,
      [path]: answer({ nodes: [...graph.nodes, unheaded], referenceList: { ...graph.referenceList, inbound: [...graph.referenceList.inbound, unheaded.id] } }),
    });
    const user = userEvent.setup();
    renderAt('/graph/frus1961-63v06/d1');
    const volumeOf = (row: HTMLElement) => row.textContent?.match(/FRUS, 19[^×]*?vol\. [IVX]+/g);
    expect(volumeOf(await screen.findByRole('button', { name: 'Inbound: Memorandum of Conversation' }))).toEqual(['FRUS, 1961–1963, vol. VI']);
    // Its own title says it of one with no head, and of a page.
    expect(volumeOf(screen.getByRole('button', { name: unheaded.label }))).toEqual(['FRUS, 1961–1963, vol. V']);
    expect(volumeOf(screen.getByRole('button', { name: '2 hops: 1955–57, vol. XXIV, p. 12' }))).toBeNull();
    await user.click(screen.getByRole('button', { name: 'Inbound: Memorandum of Conversation' }));
    expect(within(await screen.findByRole('region', { name: '2. Memorandum of Conversation' })).getByText('FRUS, 1961–1963, vol. VI')).toBeTruthy();
    await user.click(screen.getByRole('button', { name: unheaded.label }));
    const details = await screen.findByRole('region', { name: unheaded.rowTitle });
    expect(details.textContent?.match(/vol\. V/g)).toHaveLength(1);
    expect(screen.getByRole('main').textContent).not.toMatch(/frus19/);
  });

  it('lists the other lines at a document, whose notes only a press on the canvas showed, and opens one by keyboard', async () => {
    const graph = answer();
    const edges = graph.edges.map((edge) =>
      edge.target === 'unit/frus1961-63v06/d2/c9' ? { ...edge, contexts: ['In Department of State, Lot 59 D 95.'] } : edge,
    );
    stubServer({ '/readyz': ready, [anchor]: document, [path]: answer({ edges }) });
    const user = userEvent.setup();
    renderAt('/graph/frus1961-63v06/d1');
    const nodes = await screen.findByRole('listbox', { name: 'Cross-reference graph' });
    nodes.focus();
    await user.keyboard('{ArrowDown}{Enter}');
    const details = await screen.findByRole('region', { name: '2. Memorandum of Conversation' });
    // The line to the central document is the one its details show; its source note's is listed.
    const lines = within(within(details).getByRole('list', { name: 'Other lines with notes' })).getAllByRole('button');
    expect(lines.map((line) => line.textContent)).toEqual(['2. Memorandum of Conversation → to Lot 59 D 95']);
    lines[0]!.focus();
    await user.keyboard('{Enter}');
    const line = await screen.findByRole('region', { name: '2. Memorandum of Conversation to Lot 59 D 95' });
    expect(within(line).getByText('In Department of State, Lot 59 D 95.')).toBeTruthy();
    expect(window.document.activeElement).toBe(within(line).getByRole('heading', { level: 2 }));
    // Closed, the keyboard is back among the graph's documents.
    await user.click(within(line).getByRole('button', { name: 'Close details' }));
    expect(window.document.activeElement).toBe(nodes);
  });

  it('names a group at a line’s end as the canvas reads it, not by its id (S36c)', async () => {
    const group = 'cluster/inbound/frus1952-54v02p1';
    const graph = answer();
    const edges = [
      ...graph.edges,
      { id: `frus1961-63v06/d2->${group}`, source: 'frus1961-63v06/d2', target: group, referenceType: 'footnote' as const, contexts: ['See the volume on national security affairs.'], referenceCount: 1, degree: 1 },
    ];
    stubServer({ '/readyz': ready, [anchor]: document, [path]: answer({ edges }) });
    const user = userEvent.setup();
    renderAt('/graph/frus1961-63v06/d1');
    const nodes = await screen.findByRole('listbox', { name: 'Cross-reference graph' });
    nodes.focus();
    await user.keyboard('{ArrowDown}{Enter}');
    const details = await screen.findByRole('region', { name: '2. Memorandum of Conversation' });
    const lines = within(within(details).getByRole('list', { name: 'Other lines with notes' })).getAllByRole('button');
    expect(lines.map((line) => line.textContent)).toEqual(['2. Memorandum of Conversation → to 31 inbound documents from FRUS, 1952–1954, vol. II, pt. 1']);
  });

  it('expands a cluster on Enter, with the cluster in the address', async () => {
    const fetch = stubServer({ '/readyz': ready, [anchor]: document, [path]: answer() });
    const user = userEvent.setup();
    const { router } = renderAt('/graph/frus1961-63v06/d1');
    const nodes = await screen.findByRole('listbox', { name: 'Cross-reference graph' });
    nodes.focus();
    await user.keyboard('{ArrowDown}{ArrowDown}{Enter}');
    await waitFor(() => expect(router.state.location.search).toEqual({ expand: 'cluster/inbound/frus1952-54v02p1' }));
    await waitFor(() =>
      expect(fetch.mock.calls.some(([url]) => String(url).includes('expand=cluster%2Finbound%2Ffrus1952-54v02p1'))).toBe(true),
    );
  });

  const cluster = 'cluster/inbound/frus1952-54v02p1';
  const airgram = { ...answer().nodes[1]!, id: 'frus1952-54v02p1/d3', label: 'Inbound: Airgram', rowTitle: 'Airgram', volumeId: 'frus1952-54v02p1', documentId: 'd3' };
  /** The graph once its cluster is expanded, to one document. */
  const expanded = answer({
    nodes: answer().nodes.map((node) => (node.id === cluster ? airgram : node)),
    edges: answer().edges.map((edge) => (edge.source === cluster ? { ...edge, source: airgram.id } : edge)),
    referenceList: { inbound: ['frus1961-63v06/d2', airgram.id], outbound: [], extended: ['frus1955-57v24/pg_12'] },
  });
  const clusterName = '31 inbound documents from FRUS, 1952–1954, vol. II, pt. 1';
  /** The node the list box is at, as a screen reader hears it. */
  const at = () => {
    const nodes = screen.getByRole('listbox', { name: 'Cross-reference graph' });
    return window.document.getElementById(nodes.getAttribute('aria-activedescendant') ?? '')?.textContent;
  };
  /** A timeline that draws `visible`, with the date clusters that hold the rest. */
  const timeline = (visible: string[], dateClusters: GraphNode[] = []): Partial<DocumentGraph> => ({
    layout: 'timeline',
    timelineEligible: true,
    timeline: {
      width: 960,
      height: 560,
      visible: [...visible, ...dateClusters.map(({ id }) => id)],
      dateClusters,
      edges: [],
      positions: Object.fromEntries([...visible, ...dateClusters.map(({ id }) => id)].map((id, place) => [id, { x: 40 * place, y: 100 }])),
      ticks: [],
      axisY: 500,
      axisEndX: 900,
      hasParkedNodes: false,
      expandedDateClusters: [],
    } satisfies GraphTimeline,
  });
  const dates = (id: string, label: string, members: string[]): GraphNode => ({
    id,
    kind: 'dateCluster',
    degree: 1,
    isDownloaded: true,
    label,
    rowTitle: id,
    isPageNode: false,
    opens: false,
    count: members.length,
    members,
  });

  it('moves the list box to the first document a cluster expands to, unless the reader has moved it before the graph comes (S36c)', async () => {
    // Or has moved it and come back to the cluster, which the graph then draws no more.
    for (const [keys, lands] of [
      ['', 'Inbound: Airgram'],
      ['{ArrowDown}', '2 hops: 1955–57, vol. XXIV, p. 12'],
      ['{ArrowDown}{ArrowUp}', 'Inbound: Airgram'],
    ] as const) {
      const coming = gate();
      stubServer({
        '/readyz': ready,
        [anchor]: document,
        [path]: (url: URL) => (url.searchParams.has('expand') ? coming.opened.then(() => expanded) : answer()),
      });
      renderAt('/graph/frus1961-63v06/d1');
      const nodes = await screen.findByRole('listbox', { name: 'Cross-reference graph' });
      nodes.focus();
      await userEvent.keyboard('{ArrowDown}{ArrowDown}');
      expect(at()).toBe(clusterName);
      await userEvent.keyboard('{Enter}');
      if (keys) await userEvent.keyboard(keys);
      coming.open();
      expect(await screen.findByRole('button', { name: 'Inbound: Airgram' })).toBeTruthy();
      await framesPass();
      expect(at(), keys).toBe(lands);
      expect(window.document.activeElement).toBe(nodes);
      cleanup();
    }
  });

  it('leaves the list box at a document chosen on the canvas, or by its row, before an expansion’s graph comes (S36c)', async () => {
    // A timeline whose date cluster holds the document chosen by its row, which that row expands.
    const held = { ...answer().nodes[1]!, id: 'frus1961-63v06/d4', label: 'Inbound: Letter', rowTitle: 'Letter', documentId: 'd4' };
    const group = dates('dates/1961-01', '4 documents, January 1961', [held.id]);
    const base = answer({
      nodes: [...answer().nodes, held],
      referenceList: { inbound: ['frus1961-63v06/d2', held.id, cluster], outbound: [], extended: [] },
      ...timeline(['frus1961-63v06/d1', 'frus1961-63v06/d2', cluster], [group]),
    });
    const after = {
      ...base,
      nodes: [...expanded.nodes, held],
      referenceList: { inbound: ['frus1961-63v06/d2', held.id, airgram.id], outbound: [], extended: [] },
      ...timeline(['frus1961-63v06/d1', 'frus1961-63v06/d2', held.id, airgram.id]),
    };
    for (const byRow of [false, true]) {
      const coming = gate();
      stubServer({
        '/readyz': ready,
        [anchor]: document,
        [path]: (url: URL) => (url.searchParams.has('expand') ? coming.opened.then(() => after) : base),
      });
      renderAt('/graph/frus1961-63v06/d1');
      const nodes = await screen.findByRole('listbox', { name: 'Cross-reference graph' });
      nodes.focus();
      await userEvent.keyboard('{ArrowDown}{ArrowDown}');
      expect(at()).toBe(clusterName);
      await userEvent.keyboard('{Enter}');
      if (byRow) await userEvent.click(screen.getByRole('button', { name: 'Inbound: Letter' }));
      else fireEvent.click(await screen.findByTestId('canvas frus1961-63v06/d2'));
      coming.open();
      expect(await screen.findByRole('button', { name: 'Inbound: Airgram' })).toBeTruthy();
      await framesPass();
      expect(at()).toBe(byRow ? 'Inbound: Letter' : 'Inbound: Memorandum of Conversation');
      cleanup();
    }
  });

  it('goes on from a volume’s cluster whose documents the timeline puts in date clusters, as the list shows them (S36c)', async () => {
    const group = dates('dates/1953-02', '4 documents, February 1953', [airgram.id]);
    for (const byRow of [false, true]) {
      stubServer({
        '/readyz': ready,
        [anchor]: document,
        [path]: (url: URL) =>
          url.searchParams.has('expand')
            ? { ...expanded, ...timeline(['frus1961-63v06/d1', 'frus1961-63v06/d2'], [group]) }
            : answer(timeline(['frus1961-63v06/d1', 'frus1961-63v06/d2', cluster])),
      });
      renderAt('/graph/frus1961-63v06/d1');
      const nodes = await screen.findByRole('listbox', { name: 'Cross-reference graph' });
      if (byRow) await userEvent.click(screen.getByRole('button', { name: clusterName }));
      else {
        nodes.focus();
        await userEvent.keyboard('{ArrowDown}{ArrowDown}{Enter}');
      }
      const row = await screen.findByRole('button', { name: 'Inbound: Airgram' });
      await framesPass();
      expect(window.document.activeElement).toBe(byRow ? row : nodes);
      expect(at()).toBe('4 documents, February 1953');
      cleanup();
    }
  });

  it('gives the focus to the first row a cluster’s row expands to, unless the reader has gone on before the graph comes (S36c)', async () => {
    for (const goOn of [false, true]) {
      const coming = gate();
      stubServer({
        '/readyz': ready,
        [anchor]: document,
        [path]: (url: URL) => (url.searchParams.has('expand') ? coming.opened.then(() => expanded) : answer()),
      });
      renderAt('/graph/frus1961-63v06/d1');
      const nodes = await screen.findByRole('listbox', { name: 'Cross-reference graph' });
      await userEvent.click(screen.getByRole('button', { name: '31 inbound documents from FRUS, 1952–1954, vol. II, pt. 1' }));
      if (goOn) nodes.focus();
      coming.open();
      const row = await screen.findByRole('button', { name: 'Inbound: Airgram' });
      await framesPass();
      expect(window.document.activeElement).toBe(goOn ? nodes : row);
      if (goOn) await waitFor(() => expect(said()).toBe('The graph is updated.'));
      else expect(said()).toBe('');
      cleanup();
    }
  });

  it('says once that the graph is updated, to a reader gone on from a cluster’s row to another layout or another document’s graph (S36c)', async () => {
    const next = { ...answer().nodes[1]!, kind: 'central' as const, degree: 0, label: 'Memorandum of Conversation' };
    // The next document's graph, which draws a document of the cluster's volume too.
    const other = answer({ documentId: 'd2', centralKey: next.id, nodes: [next, airgram], edges: [], referenceList: { inbound: [airgram.id], outbound: [], extended: [] } });
    for (const recentered of [false, true]) {
      const coming = gate();
      stubServer({
        '/readyz': ready,
        [anchor]: document,
        [path]: (url: URL) =>
          url.searchParams.has('expand') ? coming.opened.then(() => ({ ...expanded, timelineEligible: true })) : answer({ timelineEligible: true }),
        [anchor.replace('d1', 'd2')]: { ...document, document: { ...document.document, documentId: 'd2' } },
        [path.replace('d1', 'd2')]: () => coming.opened.then(() => other),
      });
      const { router } = renderAt('/graph/frus1961-63v06/d1');
      const row = await screen.findByRole('button', { name: clusterName });
      const heard = hearing();
      await userEvent.click(row);
      if (recentered) await act(() => router.navigate({ to: '/graph/$volumeId/$documentId', params: { volumeId: 'frus1961-63v06', documentId: 'd2' } }));
      else await userEvent.click(screen.getByRole('radio', { name: 'Timeline' }));
      coming.open();
      expect(await screen.findByRole('button', { name: 'Inbound: Airgram' })).toBeTruthy();
      if (recentered) expect(at()).toBe('Memorandum of Conversation');
      // Longer than a screen's account stands before it is said.
      await act(() => new Promise((done) => setTimeout(done, 800)));
      expect(heard).toEqual(['The graph is updated.']);
      cleanup();
    }
  });

  it('loads the degree chosen, kept in the address, and shows a refusal as the app’s error', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      [anchor]: document,
      // Widened to two hops until the reader chooses how many.
      [path]: (url: URL) => answer({ chosenDegree: Number(url.searchParams.get('degree') ?? 0) || undefined, widened: !url.searchParams.has('degree') }),
    });
    const user = userEvent.setup();
    const { router } = renderAt('/graph/frus1961-63v06/d1');
    await screen.findByRole('listbox', { name: 'Cross-reference graph' });
    expect(screen.getByText('Few direct references, so this shows 2 hops')).toBeTruthy();
    await user.click(screen.getByRole('radio', { name: '3 hops' }));
    await waitFor(() => expect(router.state.location.search).toEqual({ degree: '3' }));
    await waitFor(() => expect(fetch.mock.calls.some(([url]) => String(url).includes('degree=3'))).toBe(true));
    await waitFor(() => expect(screen.queryByText('Few direct references, so this shows 2 hops')).toBeNull());
    await waitFor(() => expect(said()).toBe('The graph is updated.'), { timeout: 2_000 });
    cleanup();
    stubServer({ '/readyz': ready, [anchor]: document, [path]: new ProblemAnswer(503, 'INDEX_NOT_READY', 'No index is served yet.') });
    renderAt('/graph/frus1961-63v06/d1');
    const alert = await screen.findByRole('alert');
    expect(within(alert).getByRole('heading', { name: 'The Graph Didn’t Load' })).toBeTruthy();
    expect(alert.textContent).toContain('No index is served yet.');
  });

  it('selects a document from its row, as the app’s list pins it', async () => {
    stubServer({ '/readyz': ready, [anchor]: document, [path]: answer() });
    renderAt('/graph/frus1961-63v06/d1');
    const row = await screen.findByRole('button', { name: 'Inbound: Memorandum of Conversation' });
    // Its way to the document says which, out of its row too, by its number, since many documents share a title (S36c).
    expect(screen.getByRole('link', { name: 'Open document: 2. Memorandum of Conversation' }).getAttribute('href')).toBe('/doc/frus1961-63v06/d2');
    fireEvent.click(row);
    expect(row.getAttribute('aria-pressed')).toBe('true');
    expect(screen.getByTestId('canvas').getAttribute('data-selected')).toBe('frus1961-63v06/d2');
    const close = screen.getByRole('button', { name: 'Close details' });
    fireEvent.click(close);
    expect(row.getAttribute('aria-pressed')).toBe('false');
  });
});
