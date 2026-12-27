// A volume's graph and the page it is picked from (PLAN's S42d) over a stubbed server, the canvas stubbed too, since jsdom
// draws none: what a reader is told of each volume, by the pointer, the keyboard and the table; the way from one volume's
// graph to another's and back; what is said of a volume this server hasn't indexed, or whose catalogue doesn't list it; the
// documents that have graphs of their own; and the ways in, from the header's Analytics menu and a volume's page.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { DocumentEntry, Readiness, Volume } from '../api/types';
import type { ConnectedPartner, ConnectedVolume, VolumeConnections } from '../api/volumeConnections';
import { coverage, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

vi.mock('./VolumeCanvas', () => ({
  VolumeCanvas: (props: { answer: VolumeConnections; shown?: string; active?: string; onPartner: (id: string) => void; onHover?: (id?: string) => void; onEmpty?: () => void }) => (
    <div data-testid="canvas" data-shown={props.shown} data-active={props.active} data-hovers={props.onHover !== undefined} onClick={(event) => event.target === event.currentTarget && props.onEmpty?.()}>
      {props.answer.partners.map(({ volume: { volumeId } }) => (
        <i key={volumeId} data-testid={`disc ${volumeId}`} onClick={() => props.onPartner(volumeId)} onMouseOver={() => props.onHover?.(volumeId)} onMouseOut={() => props.onHover?.(undefined)} />
      ))}
    </div>
  ),
}));

/** A browser whose pointer can hover, or can't, as on a phone. */
function pointer(hovers: boolean) {
  vi.stubGlobal('matchMedia', (media: string) => ({ matches: hovers && media === '(hover: hover)', media, addEventListener() {}, removeEventListener() {} }));
}

beforeEach(() => pointer(true));
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const named = (volumeId: string, name: string, title: string | undefined, indexed = true): ConnectedVolume => ({ volumeId, name, labelLines: [name.replace('FRUS, ', '')], title, indexed });
const six = named('frus1961-63v06', 'FRUS, 1961–1963, vol. VI', 'Kennedy-Khrushchev Exchanges');
const five = named('frus1961-63v05', 'FRUS, 1961–1963, vol. V', 'Soviet Union');
const seven = named('frus1961-63v07', 'FRUS, 1961–1963, vol. VII', 'Arms Control and Disarmament', false);
const supplement = named('frus1961-63v13-15mSupp', '1961-63 v13-15mSupp', undefined, false);
const partner = (volume: ConnectedVolume, referencesTo: number, referencesFrom: number): ConnectedPartner => ({ volume, referencesTo, referencesFrom });

const ofSix: VolumeConnections = { volume: six, partners: [partner(five, 1070, 13), partner(seven, 0, 17), partner(supplement, 0, 1)] };
const ofFive: VolumeConnections = { volume: five, partners: [partner(six, 13, 1070)] };
const path = (volumeId: string) => `/api/v1/volumes/${volumeId}/connections`;
const answers = { '/readyz': ready, [path('frus1961-63v06')]: ofSix, [path('frus1961-63v05')]: ofFive };

const rows = (table: HTMLElement) => within(table).getAllByRole('row').map((row) => [...row.children].map((cell) => cell.textContent));
const dock = () => window.document.querySelector<HTMLElement>('.person-dock')!;
const heading = () => screen.getByRole('heading', { level: 1 });
const legend = () => within(screen.getByRole('list', { name: 'Graph legend' })).getAllByRole('listitem').map((item) => item.textContent?.trim());
const unselected = 'Select a volume to see how often it and this one cite each other.';
const disc = (volumeId: string) => screen.getByTestId(`disc ${volumeId}`);
const shown = () => screen.getByTestId('canvas').getAttribute('data-shown');
/** What a screen reader was last told without the focus moving. */
const told = () => window.document.querySelector('.announcer')?.textContent;

describe('a volume’s graph', () => {
  it('names the volume in its heading and its tab, and gives each connected volume with both counts in its table', async () => {
    stubServer(answers);
    renderAt('/graph/frus1961-63v06');
    const table = await screen.findByRole('table', { name: 'Connected volumes (3)' });
    expect(heading().textContent).toBe('Volume Connections (FRUS, 1961–1963, vol. VI)');
    expect(window.document.title).toBe('Volume Connections (FRUS, 1961–1963, vol. VI) – FRUS Explorer for Teams');
    expect(screen.getByRole('link', { name: 'Kennedy-Khrushchev Exchanges' }).getAttribute('href')).toBe('/browse/frus1961-63v06');
    expect(screen.getByText('The volumes this one cites, and the volumes this server has indexed that cite it.')).toBeTruthy();
    // A volume that isn't indexed has references this server can't count, which its row says in place of none.
    expect(rows(table)).toEqual([
      ['Volume', 'References to this volume', 'References from this volume'],
      ['FRUS, 1961–1963, vol. VSoviet Union', '1,070', '13'],
      ['FRUS, 1961–1963, vol. VIIArms Control and Disarmament', 'Not indexed', '17'],
      ['1961-63 v13-15mSuppNot in this server’s catalog', 'Not indexed', '1'],
    ]);
    // The legend is of the colours drawn: no volume here cites this one alone.
    expect(legend()).toEqual(['Cited by this volume', 'Cites and is cited by this volume', 'Thicker line = more references']);
    expect(dock().textContent).toBe(unselected);
    expect(screen.queryByRole('link', { name: 'Back' })).toBeNull();
  });

  it('shows the volume the pointer is on, and then the one chosen again, or that one still where none is chosen', async () => {
    stubServer(answers);
    renderAt('/graph/frus1961-63v06');
    // None is chosen: it can be followed to the panel, to what the panel offers, until the pointer leaves both.
    fireEvent.mouseOver(await screen.findByTestId('disc frus1961-63v07'));
    fireEvent.mouseOut(disc('frus1961-63v07'));
    expect(shown()).toBe('frus1961-63v07');
    fireEvent.pointerLeave(dock().closest('.analytics-pane')!);
    expect(shown()).toBeNull();
    fireEvent.click(disc('frus1961-63v05'));
    expect(within(dock()).getByRole('heading', { level: 2, name: 'FRUS, 1961–1963, vol. V' })).toBeTruthy();
    expect(within(dock()).getByText('Soviet Union')).toBeTruthy();
    expect(within(dock()).getByText('1,070 references to FRUS, 1961–1963, vol. VI')).toBeTruthy();
    expect(within(dock()).getByText('13 references from FRUS, 1961–1963, vol. VI')).toBeTruthy();
    // Another on the way to the panel is shown only while the pointer crosses it.
    fireEvent.mouseOver(disc('frus1961-63v07'));
    expect(shown()).toBe('frus1961-63v07');
    expect(within(dock()).getByRole('heading', { level: 2, name: 'FRUS, 1961–1963, vol. VII' })).toBeTruthy();
    fireEvent.mouseOut(disc('frus1961-63v07'));
    expect(shown()).toBe('frus1961-63v05');
    expect(within(dock()).getByRole('link', { name: 'Explore connections' }).getAttribute('href')).toBe('/graph/frus1961-63v05?trail=frus1961-63v06');
    // A second click on the one chosen puts it away at once, though the pointer is still on it.
    fireEvent.mouseOver(disc('frus1961-63v05'));
    fireEvent.click(disc('frus1961-63v05'));
    expect(shown()).toBeNull();
    expect(dock().textContent).toBe(unselected);
  });

  it('closes its panel at a click where no volume is, whether the volume was chosen or pointed at', async () => {
    stubServer(answers);
    renderAt('/graph/frus1961-63v06');
    fireEvent.click(await screen.findByTestId('disc frus1961-63v05'));
    fireEvent.click(screen.getByTestId('canvas'));
    expect(dock().textContent).toBe(unselected);
    fireEvent.mouseOver(disc('frus1961-63v07'));
    fireEvent.mouseOut(disc('frus1961-63v07'));
    fireEvent.click(screen.getByTestId('canvas'));
    expect(dock().textContent).toBe(unselected);
  });

  it('tells a screen reader of the volume chosen and of its going, and not of each the pointer crosses', async () => {
    stubServer(answers);
    renderAt('/graph/frus1961-63v06');
    fireEvent.mouseOver(await screen.findByTestId('disc frus1961-63v05'));
    fireEvent.click(disc('frus1961-63v07'));
    const seventh = 'FRUS, 1961–1963, vol. VII. Arms Control and Disarmament. 17 references from FRUS, 1961–1963, vol. VI. This server hasn’t indexed this volume, so any references it makes aren’t counted here.';
    await waitFor(() => expect(told()).toBe(seventh));
    fireEvent.mouseOut(disc('frus1961-63v07'));
    fireEvent.mouseOver(disc('frus1961-63v05'));
    expect(within(dock()).getByText('Soviet Union')).toBeTruthy();
    // The panel, which changes with the pointer, is no live region.
    expect([dock().closest('[aria-live]'), told()]).toEqual([null, seventh]);
    fireEvent.click(screen.getByTestId('canvas'));
    await waitFor(() => expect(told()).toBe(unselected));
    // A click there with none chosen closes nothing, so nothing is said.
    window.document.querySelector('.announcer')!.textContent = '';
    fireEvent.click(screen.getByTestId('canvas'));
    await act(() => new Promise((passed) => setTimeout(passed, 50)));
    expect(told()).toBe('');
  });

  it('leaves the panel be while the keyboard is in it, wherever the pointer rests or goes', async () => {
    stubServer(answers);
    renderAt('/graph/frus1961-63v06');
    const explore = () => within(dock()).getByRole('link', { name: 'Explore connections' });
    // The volume pointed at is chosen as the focus comes to its links, and stays as the pointer goes.
    fireEvent.mouseOver(await screen.findByTestId('disc frus1961-63v05'));
    act(() => explore().focus());
    await waitFor(() => expect(told()).toMatch(/^FRUS, 1961–1963, vol\. V\. /));
    fireEvent.pointerLeave(dock().closest('.analytics-pane')!);
    expect([shown(), window.document.activeElement]).toEqual(['frus1961-63v05', explore()]);
    // One the catalog doesn't list has no links, so its panel would drop the focus to the page.
    fireEvent.mouseOver(disc('frus1961-63v13-15mSupp'));
    expect([shown(), window.document.activeElement]).toEqual(['frus1961-63v05', explore()]);
    fireEvent.mouseOut(disc('frus1961-63v13-15mSupp'));
    // Once the keyboard has left it, the pointer is followed again.
    act(() => explore().blur());
    fireEvent.mouseOver(disc('frus1961-63v07'));
    expect(shown()).toBe('frus1961-63v07');
  });

  it('has nothing to hover where the pointer can’t, as on a phone, where a tap beside the volumes does nothing', async () => {
    pointer(false);
    stubServer(answers);
    renderAt('/graph/frus1961-63v06');
    expect((await screen.findByTestId('canvas')).getAttribute('data-hovers')).toBe('false');
    fireEvent.click(disc('frus1961-63v05'));
    fireEvent.click(screen.getByTestId('canvas'));
    expect(shown()).toBe('frus1961-63v05');
  });

  it('is walked by the keyboard in the table’s order, Enter showing the volume reached and Escape putting it away', async () => {
    stubServer(answers);
    const user = userEvent.setup();
    renderAt('/graph/frus1961-63v06');
    const list = await screen.findByRole('listbox', { name: 'Volumes connected to FRUS, 1961–1963, vol. VI' });
    expect(within(list).getAllByRole('option').map((option) => option.textContent)).toEqual([
      'FRUS, 1961–1963, vol. V, 1,070 references to this volume, 13 references from this volume',
      'FRUS, 1961–1963, vol. VII, 17 references from this volume',
      '1961-63 v13-15mSupp, 1 reference from this volume',
    ]);
    const spoken = () => window.document.getElementById(list.getAttribute('aria-activedescendant') ?? '')?.textContent;
    act(() => list.focus());
    await user.keyboard('{ArrowDown}');
    expect(spoken()).toBe('FRUS, 1961–1963, vol. VII, 17 references from this volume');
    expect(screen.getByTestId('canvas').getAttribute('data-active')).toBe('frus1961-63v07');
    await user.keyboard('{Enter}');
    expect(within(dock()).getByText('17 references from FRUS, 1961–1963, vol. VI')).toBeTruthy();
    expect(window.document.activeElement).toBe(list);
    await user.keyboard('{Escape}');
    expect(dock().textContent).toBe(unselected);
    // Enter twice shows it and puts it away, as two clicks do.
    await user.keyboard('{Enter}{Enter}');
    expect(dock().textContent).toBe(unselected);
  });

  it('explores a connected volume’s graph, the heading taking the focus, and Back returns by the way it came', async () => {
    stubServer(answers);
    const user = userEvent.setup();
    const { router } = renderAt('/graph/frus1961-63v06');
    fireEvent.click(await screen.findByTestId('disc frus1961-63v05'));
    await user.click(within(dock()).getByRole('link', { name: 'Explore connections' }));
    await screen.findByRole('heading', { level: 1, name: 'Volume Connections (FRUS, 1961–1963, vol. V)' });
    await waitFor(() => expect(window.document.activeElement).toBe(heading()));
    expect(router.state.location.href).toBe('/graph/frus1961-63v05?trail=frus1961-63v06');
    // A new graph opens with nothing shown of the last one.
    expect(dock().textContent).toBe(unselected);
    expect(legend()).toEqual(['Cites and is cited by this volume', 'Thicker line = more references']);
    await user.click(screen.getByRole('link', { name: 'Back' }));
    await screen.findByRole('heading', { level: 1, name: 'Volume Connections (FRUS, 1961–1963, vol. VI)' });
    await waitFor(() => expect(window.document.activeElement).toBe(heading()));
    expect(router.state.location.href).toBe('/graph/frus1961-63v06');
    expect(screen.queryByRole('link', { name: 'Back' })).toBeNull();
  });

  it('opens a graph with nothing shown, though the volume shown in the one before is in it too', async () => {
    stubServer({ ...answers, [path('frus1961-63v05')]: { volume: five, partners: [partner(six, 13, 1070), partner(seven, 0, 2)] } });
    const user = userEvent.setup();
    renderAt('/graph/frus1961-63v06');
    fireEvent.click(await screen.findByTestId('disc frus1961-63v05'));
    await user.click(within(dock()).getByRole('link', { name: 'Explore connections' }));
    await screen.findByRole('heading', { level: 1, name: 'Volume Connections (FRUS, 1961–1963, vol. V)' });
    fireEvent.click(screen.getByTestId('disc frus1961-63v07'));
    expect(within(dock()).getByText('2 references from FRUS, 1961–1963, vol. V')).toBeTruthy();
    // Back is to a graph already read, which is drawn at once in place of this one.
    await user.click(screen.getByRole('link', { name: 'Back' }));
    await screen.findByRole('heading', { level: 1, name: 'Volume Connections (FRUS, 1961–1963, vol. VI)' });
    expect(screen.getByTestId('disc frus1961-63v07')).toBeTruthy();
    expect(dock().textContent).toBe(unselected);
  });

  it('keeps the way it came in the address, but not what isn’t a volume’s id, and no more than fifty of them', async () => {
    stubServer(answers);
    const { router } = renderAt('/graph/frus1961-63v06?trail=frus1961-63v05&trail=..%2Fsettings');
    expect((await screen.findByRole('link', { name: 'Back' })).getAttribute('href')).toBe('/graph/frus1961-63v05');
    // One side-loaded under a name of its own is a volume too.
    await act(() => router.navigate({ to: '/graph/$volumeId', params: { volumeId: 'frus1961-63v06' }, search: { trail: ['frus1961-63v05', 'My.volume_2'] } }));
    await waitFor(() => expect(screen.getByRole('link', { name: 'Back' }).getAttribute('href')).toBe('/graph/My.volume_2?trail=frus1961-63v05'));
    const long = Array.from({ length: 50 }, (_, i) => `frus19${String(i).padStart(2, '0')}`);
    await act(() => router.navigate({ to: '/graph/$volumeId', params: { volumeId: 'frus1961-63v06' }, search: { trail: long } }));
    fireEvent.click(await screen.findByTestId('disc frus1961-63v05'));
    const next = new URL(within(dock()).getByRole('link', { name: 'Explore connections' }).getAttribute('href')!, 'http://localhost').searchParams.getAll('trail');
    expect(next).toHaveLength(50);
    expect([next[0], next.at(-1)]).toEqual(['frus1901', 'frus1961-63v06']);
  });

  it('says what it can’t say of a volume that isn’t indexed, and offers nothing of one the catalog doesn’t list', async () => {
    stubServer(answers);
    renderAt('/graph/frus1961-63v06');
    fireEvent.click(await screen.findByTestId('disc frus1961-63v07'));
    const panel = within(dock());
    expect(panel.getByText('This server hasn’t indexed this volume, so any references it makes aren’t counted here.')).toBeTruthy();
    expect(panel.getByRole('link', { name: 'Explore connections' }).getAttribute('href')).toBe('/graph/frus1961-63v07?trail=frus1961-63v06');
    expect(panel.getByRole('link', { name: 'View Volume' }).getAttribute('href')).toBe('/browse/frus1961-63v07');
    fireEvent.click(screen.getByTestId('disc frus1961-63v13-15mSupp'));
    expect(within(dock()).getByRole('heading', { level: 2, name: '1961-63 v13-15mSupp' })).toBeTruthy();
    expect(within(dock()).getByText('This server’s catalog doesn’t list this volume, so you can’t open it here.')).toBeTruthy();
    expect(within(dock()).queryAllByRole('link')).toEqual([]);
  });

  it('gives a volume that isn’t indexed the volumes that cite it, and says that the graph is only those', async () => {
    const fetch = stubServer({ ...answers, [path('frus1961-63v07')]: { volume: seven, partners: [partner(six, 17, 0)] } });
    // Its documents are asked for by address alone: nothing on the page offers them.
    renderAt('/graph/frus1961-63v07?show=documents');
    const table = await screen.findByRole('table', { name: 'Connected volumes (1)' });
    expect(heading().textContent).toBe('Volume Connections (FRUS, 1961–1963, vol. VII)');
    expect(screen.getByText('This server hasn’t indexed this volume, so its graph shows only the volumes that cite it.')).toBeTruthy();
    expect(rows(table)).toEqual([
      ['Volume', 'References to this volume'],
      ['FRUS, 1961–1963, vol. VIKennedy-Khrushchev Exchanges', '17'],
    ]);
    expect(legend()).toEqual(['Cites this volume', 'Thicker line = more references']);
    expect(screen.queryByRole('navigation', { name: 'Graphs of this volume' })).toBeNull();
    expect(fetch.mock.calls.some(([url]) => String(url).includes('/documents'))).toBe(false);
  });

  it('says so of a volume with no reference to another, whether or not it is indexed, and keeps the way back', async () => {
    stubServer({ ...answers, [path('frus1961-63v05')]: { volume: five, partners: [] }, [path('frus1961-63v07')]: { volume: seven, partners: [] } });
    renderAt('/graph/frus1961-63v05?trail=frus1961-63v06');
    expect((await screen.findByRole('heading', { level: 2, name: 'No Cross-Volume References' })).nextElementSibling?.textContent).toBe(
      'This volume cites no other volume, and no volume this server has indexed cites it.',
    );
    expect(screen.getByRole('link', { name: 'Back' }).getAttribute('href')).toBe('/graph/frus1961-63v06');
    // Its documents may have graphs all the same, of what they cite in it.
    expect(within(screen.getByRole('navigation', { name: 'Graphs of this volume' })).getByRole('link', { name: 'Browse Documents' })).toBeTruthy();
    for (const absent of ['listbox', 'table'] as const) expect(screen.queryByRole(absent)).toBeNull();
    cleanup();
    renderAt('/graph/frus1961-63v07');
    expect((await screen.findByRole('heading', { level: 2, name: 'No Cross-Volume References' })).nextElementSibling?.textContent).toBe(
      'This server hasn’t indexed this volume, and no volume it has indexed cites it.',
    );
  });

  it('says why there is no graph: no such volume, or an index that isn’t ready', async () => {
    const preparing = new ProblemAnswer(503, 'INDEX_NOT_READY', 'This server is indexing its volumes.', { preparing: true });
    stubServer({ '/readyz': ready, [path('frus1999v99')]: new ProblemAnswer(404, 'VOLUME_NOT_FOUND', 'No such volume.'), [path('frus1961-63v06')]: preparing });
    renderAt('/graph/frus1999v99?trail=frus1961-63v06');
    expect((await screen.findByRole('heading', { level: 2, name: 'The Graph Didn’t Load' })).nextElementSibling?.textContent).toBe('No such volume.');
    expect(heading().textContent).toBe('Volume Connections');
    expect(screen.getByRole('link', { name: 'Back' }).getAttribute('href')).toBe('/graph/frus1961-63v06');
    const another = screen.getByRole('link', { name: /Choose another volume$/ });
    expect([another.getAttribute('href'), another.getAttribute('aria-current')]).toEqual(['/graph', null]);
    cleanup();
    renderAt('/graph/frus1961-63v06');
    expect((await screen.findByRole('heading', { level: 2, name: 'Preparing your index…' })).nextElementSibling?.textContent).toBe('This server is indexing its volumes.');
  });
});

describe('the documents of a volume that have a graph', () => {
  const entry = (n: number, fields: Partial<DocumentEntry> = {}): DocumentEntry => ({
    documentId: `d${n}`,
    volumeId: 'frus1961-63v06',
    documentNumber: `${n}`,
    header: `${n}. Letter ${n}`,
    displayTitle: `${n}. Letter ${n}`,
    isEditorialNote: false,
    inIndex: true,
    ...fields,
  });
  const documents = '/api/v1/volumes/frus1961-63v06/documents';

  it('are listed in reading order, those the index holds, and each opens its own', async () => {
    const all = [entry(1, { dateline: 'Moscow, March 3, 1961' }), entry(2, { inIndex: false }), ...Array.from({ length: 1202 }, (_, i) => entry(i + 3))];
    const fetch = stubServer({
      ...answers,
      [documents]: (url: URL) => {
        const [limit, offset] = ['limit', 'offset'].map((name) => Number(url.searchParams.get(name))) as [number, number];
        return { total: all.length, limit, offset, items: all.slice(offset, offset + limit), coverage };
      },
    });
    const user = userEvent.setup();
    const { router } = renderAt('/graph/frus1961-63v06?trail=frus1961-63v05');
    const pages = await screen.findByRole('navigation', { name: 'Graphs of this volume' });
    expect(within(pages).getByRole('link', { name: 'Volume Connections' }).getAttribute('aria-current')).toBe('page');
    await user.click(within(pages).getByRole('link', { name: 'Browse Documents' }));
    // The heading and the tab say which of the two is shown, and of which volume.
    await screen.findByRole('heading', { level: 1, name: 'Browse Documents (FRUS, 1961–1963, vol. VI)' });
    expect(window.document.title).toBe('Browse Documents (FRUS, 1961–1963, vol. VI) – FRUS Explorer for Teams');
    const list = (await screen.findByText('Choose a document to see what it cites and what cites it.')).nextElementSibling as HTMLElement;
    const links = [...list.querySelectorAll('a')];
    expect(links).toHaveLength(1203);
    expect(links.slice(0, 2).map((link) => [link.textContent, link.getAttribute('href')])).toEqual([
      ['1. Letter 1', '/graph/frus1961-63v06/d1'],
      ['3. Letter 3', '/graph/frus1961-63v06/d3'],
    ]);
    expect(list.querySelector('li')!.textContent).toBe('1. Letter 1Moscow, March 3, 1961');
    expect(fetch.mock.calls.map(([url]) => new URL(String(url), 'http://localhost')).filter((url) => url.pathname === documents).map((url) => url.searchParams.get('offset'))).toEqual(['0', '1000']);
    // The way back stays, to be walked from the volume's connections again.
    expect(router.state.location.href).toBe('/graph/frus1961-63v06?show=documents&trail=frus1961-63v05');
    await waitFor(() => expect(within(screen.getByRole('navigation', { name: 'Graphs of this volume' })).getByRole('link', { name: 'Browse Documents' }).getAttribute('aria-current')).toBe('page'));
    expect(within(screen.getByRole('navigation', { name: 'Graphs of this volume' })).getByRole('link', { name: 'Volume Connections' }).getAttribute('aria-current')).toBeNull();
  });

  it('are said to be none, or not to have loaded', async () => {
    stubServer({ ...answers, [documents]: { total: 1, limit: 1000, offset: 0, items: [entry(1, { inIndex: false })], coverage } });
    renderAt('/graph/frus1961-63v06?show=documents');
    expect((await screen.findByRole('heading', { level: 2, name: 'No Documents' })).nextElementSibling?.textContent).toBe('No documents were found for this volume in the index.');
    cleanup();
    stubServer({ ...answers, [documents]: new ProblemAnswer(400, 'BAD', 'The list can’t be read.') });
    renderAt('/graph/frus1961-63v06?show=documents');
    expect((await screen.findByRole('heading', { level: 2, name: 'The Documents Didn’t Load' })).nextElementSibling?.textContent).toBe('The list can’t be read.');
  });
});

describe('the page a graph is picked from', () => {
  const listed = (volumeId: string, displayTitle: string, subseries: string, indexed = true) => ({ volumeId, displayTitle, titleMatchText: displayTitle, subseries, indexed }) as unknown as Volume;
  const catalogue = (items: Volume[]) => ({ ...answers, '/api/v1/volumes': { total: items.length, limit: 1000, offset: 0, items, coverage } });
  const volumes = [
    listed('frus1894Nicaragua', 'Nicaragua', '1894'),
    listed('frus1961-63v06', 'Kennedy-Khrushchev Exchanges', '1961-63'),
    listed('frus1961-63v07', 'Arms Control and Disarmament', '1961-63', false),
    listed('frus1969-76ve09p1', 'Documents on North Africa, 1973–1976', '1969-76'),
    listed('frus1961-63v10', 'Cuba, 1961–1962', '1961-63'),
  ];
  const offered = () => within(screen.getByRole('list', { name: 'Select a Volume' })).getAllByRole('link').map((link) => link.textContent);

  it('opens from the header’s Analytics menu, and lists the volumes indexed, the newest first', async () => {
    stubServer(catalogue(volumes));
    const user = userEvent.setup();
    const { router } = renderAt('/no-such-page');
    await user.click(within(await screen.findByRole('navigation', { name: 'Main' })).getByRole('button', { name: 'Analytics' }));
    const menu = screen.getAllByRole('menuitem').map((item) => item.textContent);
    expect(menu.indexOf('Cross-Reference Graph')).toBe(menu.indexOf('Cross-Reference Analytics') + 1);
    await user.click(screen.getByRole('menuitem', { name: 'Cross-Reference Graph' }));
    await screen.findByRole('list', { name: 'Select a Volume' });
    expect(router.state.location.pathname).toBe('/graph');
    expect(heading().textContent).toBe('Cross-Reference Graph');
    expect(window.document.title).toBe('Cross-Reference Graph – FRUS Explorer for Teams');
    await waitFor(() => expect(window.document.activeElement).toBe(heading()));
    expect(offered()).toEqual(['Documents on North Africa, 1973–1976', 'Kennedy-Khrushchev Exchanges', 'Cuba, 1961–1962', 'Nicaragua']);
    // Each with its id, as in the app and in Browse: 1877's volume and its appendix have one title.
    expect(screen.getByRole('link', { name: 'Nicaragua' }).closest('li')?.textContent).toBe('Nicaraguafrus1894Nicaragua');
    await user.click(screen.getByRole('link', { name: 'Kennedy-Khrushchev Exchanges' }));
    await screen.findByRole('heading', { level: 1, name: 'Volume Connections (FRUS, 1961–1963, vol. VI)' });
  });

  it('narrows its list by a title or a number, which the address keeps, and says when none matches', async () => {
    stubServer(catalogue(volumes));
    const user = userEvent.setup();
    const { router } = renderAt('/graph?q=Cuba');
    expect(await screen.findByText('Showing 1 of 4 volumes')).toBeTruthy();
    expect(offered()).toEqual(['Cuba, 1961–1962']);
    const box = screen.getByRole('searchbox');
    await user.clear(box);
    await user.type(box, 'arms');
    expect(await screen.findByText('Showing 0 of 4 volumes')).toBeTruthy();
    // One that isn't indexed has no graph of its own to open here.
    expect(screen.getByRole('heading', { level: 3, name: 'No Matching Volumes' }).nextElementSibling?.textContent).toBe('No indexed volume’s title or number matches this search.');
    await waitFor(() => expect(router.state.location.search).toEqual({ q: 'arms' }));
  });

  it('says so where the server has indexed none, and where the catalog won’t load', async () => {
    stubServer(catalogue([listed('frus1961-63v07', 'Arms Control and Disarmament', '1961-63', false)]));
    renderAt('/graph');
    expect((await screen.findByRole('heading', { level: 2, name: 'No Indexed Volumes' })).nextElementSibling?.textContent).toBe(
      'A graph is drawn from the volumes this server has indexed, and it hasn’t indexed any yet.',
    );
    expect(screen.queryByRole('searchbox')).toBeNull();
    cleanup();
    stubServer({ ...answers, '/api/v1/volumes': new ProblemAnswer(400, 'BAD', 'The catalog can’t be read.') });
    renderAt('/graph');
    expect((await screen.findByRole('heading', { level: 2, name: 'The Volumes Didn’t Load' })).nextElementSibling?.textContent).toBe('The catalog can’t be read.');
  });

  it('says that the index isn’t ready while the server opens it, when the catalog marks no volume as indexed', async () => {
    const opening = { ready: false, step: 'opening_index', detail: 'The server is opening its index.' };
    stubServer({ ...catalogue(volumes.map((volume) => ({ ...volume, indexed: false }))), '/readyz': opening });
    renderAt('/graph');
    expect((await screen.findByRole('heading', { level: 2, name: 'The search index isn’t ready' })).nextElementSibling?.textContent).toBe('The server is opening its index.');
    expect(screen.queryByText('No Indexed Volumes')).toBeNull();
  });

  it('is loading while its list is read again as the index comes, and says so where that fails', async () => {
    const opening: Readiness = { ready: false, step: 'opening_index', detail: 'The server is opening its index.' };
    const none = catalogue(volumes.map((volume) => ({ ...volume, indexed: false })))['/api/v1/volumes'];
    const problem = new ProblemAnswer(400, 'BAD', 'The catalog can’t be read.');
    for (const answer of [catalogue(volumes)['/api/v1/volumes'], problem]) {
      let index: Readiness = opening;
      let give: (answer: unknown) => void = () => {};
      stubServer({ ...answers, '/readyz': () => index, '/api/v1/volumes': () => (index.ready ? new Promise((given) => { give = given; }) : none) });
      const { client } = renderAt('/graph');
      await screen.findByRole('heading', { level: 2, name: 'The search index isn’t ready' });
      index = ready;
      void client.invalidateQueries({ queryKey: ['readyz'] });
      expect(await screen.findByText('Loading…')).toBeTruthy();
      expect(screen.queryByText('No Indexed Volumes')).toBeNull();
      await act(async () => give(answer));
      if (answer === problem) expect((await screen.findByRole('heading', { level: 2, name: 'The Volumes Didn’t Load' })).nextElementSibling?.textContent).toBe('The catalog can’t be read.');
      else expect((await screen.findByRole('list', { name: 'Select a Volume' })).children).toHaveLength(4);
      cleanup();
    }
  });

  it('keeps its list, and what is typed over it, when the volumes can’t be read again', async () => {
    let reads = 0;
    const given = catalogue(volumes)['/api/v1/volumes'];
    stubServer({ ...answers, '/api/v1/volumes': () => ((reads += 1) === 1 ? given : new ProblemAnswer(400, 'BAD', 'The catalog can’t be read.')) });
    const user = userEvent.setup();
    const { client } = renderAt('/graph');
    const box = await screen.findByRole('searchbox');
    await user.type(box, 'Cuba');
    await act(() => client.invalidateQueries({ queryKey: ['volumes'] }));
    expect([reads, client.getQueryState(['volumes'])?.status]).toEqual([2, 'error']);
    // The page is given time to draw the failure, were it to.
    await act(() => new Promise((passed) => setTimeout(passed, 50)));
    expect([offered(), window.document.activeElement]).toEqual([['Cuba, 1961–1962'], box]);
  });
});

describe('a volume’s page in Browse', () => {
  it('opens the volume’s graph, where the server has indexed it', async () => {
    const page = (volumeId: string, displayTitle: string, indexed: boolean) => ({ volumeId, displayTitle, title: displayTitle, titleMatchText: displayTitle, subseries: '1961-63', status: 'published', editors: [], tags: [], dateRange: {}, indexed, teiAvailable: true, structure: [] });
    stubServer({ ...answers, '/api/v1/volumes/frus1961-63v06': page('frus1961-63v06', 'Kennedy-Khrushchev Exchanges', true), '/api/v1/volumes/frus1961-63v07': page('frus1961-63v07', 'Arms Control and Disarmament', false) });
    renderAt('/browse/frus1961-63v06');
    expect((await screen.findByRole('link', { name: 'Volume Connections' })).getAttribute('href')).toBe('/graph/frus1961-63v06');
    cleanup();
    renderAt('/browse/frus1961-63v07');
    await screen.findByRole('heading', { level: 2, name: 'Sections' });
    expect(screen.queryByRole('link', { name: 'Volume Connections' })).toBeNull();
  });
});
