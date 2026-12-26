// Source Explorer's pages (PLAN's S22d) over a stubbed server answering with the server's own answers for
// fixture documents (sourcesFixtures.ts): a document's sections in the app's order and words, each panel kind
// the fixtures reach, the chips and what a screen reader hears of them, the neighbours' picker and states, and
// a collection's record. From PLAN's S22e, the NARA Catalog section's search through the server's proxy: the
// app's prompt without a key, and with one its records, the evidence's caveat and chip, its error and its line
// for none, each with the manual search where the app offers it.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { ArchivalNeighbours, SourceExplorer } from '../api/sources';
import type { NARASearch, NARAStatus } from '../api/nara';
import { hearing, said } from '../test/access';
import { me } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { collection, neighbours, sources } from './sourcesFixtures';
import { confirmedDay, curatedSubtitle, publishedLinkStale, statusValue } from './sourcesRules';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

function document(volumeId: string, documentId: string, displayTitle: string) {
  return {
    document: { volumeId, documentId, displayTitle, inIndex: true },
    canonicalURL: `https://history.state.gov/historicaldocuments/${volumeId}/${documentId}`,
    teiAvailable: true,
  };
}

/**
 * Opens a fixture document's Source Explorer, the server answering with `answer`, and for the NARA proxy (PLAN's
 * S22e) with `nara`, no key unless it gives one.
 */
async function open(answer: SourceExplorer, nara: Record<string, unknown> = {}) {
  const { volumeId, documentId } = answer;
  stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/nara': { offline: false } satisfies NARAStatus,
    [`/api/v1/volumes/${volumeId}/documents/${documentId}`]: document(volumeId, documentId, answer.documentTitle),
    [`/api/v1/volumes/${volumeId}/documents/${documentId}/sources`]: answer,
    ...nara,
  });
  const rendered = renderAt(`/sources/${volumeId}/${documentId}`);
  await screen.findByRole('heading', { level: 1, name: 'Source Explorer' });
  await screen.findByRole('heading', { level: 2, name: 'Archival Neighbors' });
  return rendered;
}

/** A section by its heading's name. */
function section(name: string): HTMLElement {
  return screen.getByRole('region', { name });
}

/** The value of a section's row, by its label. */
function row(within: HTMLElement, label: string): string | undefined {
  const term = Array.from(within.querySelectorAll('dt')).find((dt) => dt.textContent === label);
  return term?.nextElementSibling?.textContent ?? undefined;
}

describe('Source Explorer', () => {
  it('shows a lot file’s sections in the app’s order: the note, Provenance, the bundled series, NARA Catalog, the neighbours and the collection', async () => {
    await open(sources.lot!);
    const headings = screen.getAllByRole('heading', { level: 2 }).map((heading) => heading.textContent);
    expect(headings).toEqual(['Source Note', 'Provenance', 'NARA Catalog Record', 'NARA Catalog', 'Archival Neighbors', 'Archival Collection']);
    expect(screen.getByRole('link', { name: /^Back to / })).toBeTruthy();
    const provenance = section('Provenance');
    expect(row(provenance, 'Type')).toBe('State Dept. Lot File');
    expect(row(provenance, 'Lot Number')).toBe(sources.lot!.provenance[0]!.lotNumber);
    // The record group's provenance chip, the parser's when nothing curated answers: FRUS's own words.
    expect(within(provenance).getByRole('img', { name: 'Source: the FRUS volumes only.' })).toBeTruthy();
    const bundled = section('NARA Catalog Record');
    expect(within(bundled).getByRole('link', { name: 'Open Series in NARA Catalog' }).getAttribute('target')).toBe('_blank');
    expect(within(bundled).getByText(/^The app found this series by its lot number\./)).toBeTruthy();
    // The entry number is asked for with the lot, where the series has one.
    expect(within(bundled).getByText(/^When you ask NARA for the original records, give the HMS\/MLR entry number with the lot number\./)).toBeTruthy();
    // With no key, the user's or the instance's, the app's prompt, naming the web's place for keys, and no search.
    const catalog = section('NARA Catalog');
    expect(await within(catalog).findByText('NARA Catalog API Key Required')).toBeTruthy();
    expect(within(catalog).getByText('A free API key is required to search the NARA Catalog. Add your key in Settings ▸ Keys.')).toBeTruthy();
    expect(within(catalog).queryByRole('link', { name: 'Search NARA Catalog Manually' })).toBeNull();
    // The neighbours: the kit's line, the rows, the count, how many the rows leave out, the match and the way to their
    // three scopes.
    const neighbours = section('Archival Neighbors');
    expect(within(neighbours).getByText(sources.lot!.neighbours.basis!)).toBeTruthy();
    expect(within(neighbours).getByText(String(sources.lot!.neighbours.totalCount))).toBeTruthy();
    expect(within(neighbours).getByText('Not shown: 55 more documents that share this source.')).toBeTruthy();
    expect(within(neighbours).getByText(`Matching archival source: ${sources.lot!.neighbours.matchKey}`)).toBeTruthy();
    const first = sources.lot!.neighbours.documents[0]!;
    expect(within(neighbours).getByRole('link', { name: new RegExp(first.title.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')) }).getAttribute('href')).toBe(
      `/doc/${first.volumeId}/${first.documentId}`,
    );
    const all = within(neighbours).getByRole('link', { name: 'Archival Neighbors…' });
    expect(all.getAttribute('href')).toContain('/archival-neighbors?');
    expect(all.getAttribute('href')).toContain('documentId=d3');
    const collection = section('Archival Collection');
    expect(within(collection).getByRole('link', { name: sources.lot!.collection!.name }).getAttribute('href')).toContain('/archival-collection?id=');
    expect(within(collection).getByText(`Cited in ${sources.lot!.collection!.volumeCount} volumes across the series`)).toBeTruthy();
    expect(within(collection).getByText('The app matched this source note to its own list of the collections FRUS cites.')).toBeTruthy();
  });

  it('gives the classification chip its words for a screen reader', async () => {
    await open(sources.lot!);
    const marking = sources.lot!.classificationMarking!;
    expect(within(section('Source Note')).getByRole('img', { name: `Classification markings: ${marking}` }).textContent).toBe(marking);
  });

  it('shows a Subject-Numeric citation its own panel, the era’s page and its one handbook', async () => {
    await open(sources.subjectNumeric!);
    const provenance = section('Provenance');
    expect(row(provenance, 'Type')).toBe('State Dept. Subject-Numeric File (February 1963–1973)');
    expect(row(provenance, 'File Designation')).toBe('POL Libya-U.S');
    expect(row(provenance, 'File Years')).toBe('1970–73');
    // What to give NARA for the record, in the kit's words.
    expect(within(provenance).getByText(/^To request the original record from NARA, you will need the file designation above/)).toBeTruthy();
    const period = section('NARA Finding Aids by Period');
    expect(row(period, 'Filing Period')).toBe('February 1963–1973 (Subject-Numeric File)');
    expect(within(period).getByRole('link', { name: 'Open NARA Finding Aids for This Period' })).toBeTruthy();
    expect(within(period).getByRole('link', { name: 'Filing Manual for This Period (PDF)' })).toBeTruthy();
  });

  it('shows a central-files citation what to give NARA, its filing period, its finding aids and its manual', async () => {
    await open(sources.centralFiles!);
    const provenance = section('Provenance');
    expect(row(provenance, 'Type')).toBe('State Dept. Central Files (RG 59)');
    expect(within(provenance).getByText(/^To request the original record from NARA, give them the file number above\./)).toBeTruthy();
    const period = section('NARA Finding Aids by Period');
    expect(row(period, 'Filing Period')).toBe('1960–January 1963');
    expect(within(period).getByRole('link', { name: 'Filing Manual for This Period (PDF)' })).toBeTruthy();
    expect(within(period).getByText(/^The filing manual for this period is available on the linked NARA page/)).toBeTruthy();
  });

  it('writes a collection’s one citing volume in the form for one', async () => {
    const { collection: record, ...rest } = sources.lot!;
    await open({ ...rest, collection: { ...record!, volumeCount: 1 } });
    expect(within(section('Archival Collection')).getByText('Cited in 1 volume across the series')).toBeTruthy();
  });

  it('shows a pre-1906 document the series it was likely filed in, with its confidence and its rolls', async () => {
    await open(sources.pre1906!);
    expect(screen.queryByRole('region', { name: 'Source Note' })).toBeNull();
    const series = section('Digitized Department of State Records (to August 1906)');
    expect(within(series).getByText(/^This document is older than the Department’s Numerical File, which began in August 1906\./)).toBeTruthy();
    expect(within(series).getByRole('img', { name: 'Confidence: Likely' })).toBeTruthy();
    expect(within(series).getByRole('img', { name: 'Source: FRUS joined to the National Archives catalog.' })).toBeTruthy();
    const roll = sources.pre1906!.countrySeries!.homes[0]!.rolls[0]!;
    expect(within(series).getByRole('link', { name: roll.title }).getAttribute('href')).toBe(roll.catalogURL);
    // A dateline printed right raises no line about the date its rolls were matched to.
    expect(within(series).queryByText(/^This document’s dateline/)).toBeNull();
  });

  it('says under the section’s opening line, in the kit’s words, that the document’s own rolls cover the editors’ date', async () => {
    // FRUS-Explorer#2071's line, as the server sends it for frus1864p3's d186, whose dateline prints 1846.
    const rollsNote =
      'This document’s dateline misprints its date, so its rolls below are those that cover the date the Office of the Historian’s editors gave it.';
    const pre1906 = sources.pre1906!;
    await open({ ...pre1906, countrySeries: { ...pre1906.countrySeries!, rollsNote } });
    const series = section('Digitized Department of State Records (to August 1906)');
    const captions = Array.from(series.querySelectorAll('.se-caption')).map((caption) => caption.textContent);
    expect(captions[0]).toMatch(/^This document is older than the Department’s Numerical File/);
    expect(captions[1]).toBe(rollsNote);
  });

  it('searches the NARA Catalog through the server once there is a key, as the app’s section does (PLAN’s S22e)', async () => {
    const search: NARASearch = { route: 'lotVariants', lot: '66 D 204', recordGroup: '59' };
    const lot = sources.lot!;
    // The query and evidence the server gives the section now: an unverified one, to see the caveat and chip.
    const withQuery = (evidence: { sectionTitle: string; caveat?: string; isVerified: boolean }): SourceExplorer => ({
      ...lot,
      provenance: lot.provenance.map((panel) =>
        panel.kind === 'naraCatalog' ? { ...panel, catalogQuery: { ...panel.catalogQuery, search, evidence } } : panel,
      ),
    });
    const record = { naId: '4567', title: 'Records Relating to Lot 66D204', catalogURL: 'https://catalog.archives.gov/id/4567', dateRange: '1961–1963' };
    const asked: unknown[] = [];
    await open(withQuery({ sectionTitle: 'Candidate NARA Records', caveat: 'Matched by keyword within record group 59.', isVerified: false }), {
      '/api/v1/nara': { key: 'instance', quota: { used: 0, limit: 100 }, offline: false } satisfies NARAStatus,
      'POST /api/v1/nara/search': (_: URL, init?: RequestInit) => {
        asked.push(JSON.parse(String(init?.body)));
        return { results: Array.from({ length: 7 }, (_, index) => ({ ...record, naId: `${4567 + index}` })), cached: false };
      },
    });
    const catalog = await screen.findByRole('region', { name: 'Candidate NARA Records' });
    await within(catalog).findAllByText('Records Relating to Lot 66D204');
    expect(asked).toEqual([search]);
    // The caveat first, then the first five, each a candidate's chip and the app's link.
    expect(within(catalog).getByText('Matched by keyword within record group 59.')).toBeTruthy();
    expect(within(catalog).getAllByText('Records Relating to Lot 66D204')).toHaveLength(5);
    const views = within(catalog).getAllByRole('link', { name: 'View in NARA Catalog' });
    expect(views).toHaveLength(5);
    // Five links of one name, each told apart by the record it opens (S36c).
    for (const view of views) {
      const about = window.document.getElementById(view.getAttribute('aria-describedby') ?? '');
      expect(about?.textContent).toContain('Records Relating to Lot 66D204');
      expect(about?.closest('.se-record')).toBe(view.closest('.se-record'));
    }
    expect(within(catalog).getAllByText('1961–1963')).toHaveLength(5);
    expect(within(catalog).getAllByText('Possible').length).toBeGreaterThan(0);
    // What a screen reader hears when the search has answered, in the region that was there while it searched.
    expect(within(catalog).getByRole('status').textContent).toBe('5 records found in the NARA Catalog.');
    cleanup();

    // A refusal says the server's words, with the manual search; none says the app's line, with it too.
    await open(withQuery({ sectionTitle: 'NARA Catalog', isVerified: true }), {
      '/api/v1/nara': { key: 'user', offline: false } satisfies NARAStatus,
      'POST /api/v1/nara/search': new ProblemAnswer(502, 'NARA_UNREACHABLE', 'This server couldn’t reach the NARA Catalog. Try again later.'),
    });
    const failed = section('NARA Catalog');
    expect((await within(failed).findByRole('alert')).textContent).toBe('This server couldn’t reach the NARA Catalog. Try again later.');
    expect(within(failed).getByRole('link', { name: 'Search NARA Catalog Manually' })).toBeTruthy();
    cleanup();
    await open(withQuery({ sectionTitle: 'NARA Catalog', isVerified: true }), {
      '/api/v1/nara': { key: 'user', offline: false } satisfies NARAStatus,
      'POST /api/v1/nara/search': { results: [], cached: true },
    });
    const none = section('NARA Catalog');
    expect(await within(none).findByText('No matching record found in the NARA Catalog.', { selector: 'p.se-text' })).toBeTruthy();
    expect(within(none).getByRole('status').textContent).toBe('No matching record found in the NARA Catalog.');
    expect(within(none).getByRole('link', { name: 'Search NARA Catalog Manually' })).toBeTruthy();
    cleanup();

    // With a key and no query to run, the app's section falls through to its line for none, with the manual search,
    // and asks nothing (S22e's follow-up, finding 4).
    const unasked: unknown[] = [];
    await open(
      { ...lot, provenance: lot.provenance.map((panel) => (panel.kind === 'naraCatalog' ? { ...panel, catalogQuery: { ...panel.catalogQuery, search: undefined } } : panel)) },
      {
        '/api/v1/nara': { key: 'user', offline: false } satisfies NARAStatus,
        'POST /api/v1/nara/search': (_: URL, init?: RequestInit) => {
          unasked.push(init?.body);
          return { results: [], cached: false };
        },
      },
    );
    const noQuery = section('NARA Catalog');
    expect(await within(noQuery).findByText('No matching record found in the NARA Catalog.', { selector: 'p.se-text' })).toBeTruthy();
    expect(within(noQuery).getByRole('status').textContent).toBe('No matching record found in the NARA Catalog.');
    expect(within(noQuery).getByRole('link', { name: 'Search NARA Catalog Manually' })).toBeTruthy();
    expect(within(noQuery).queryByText('Searching NARA Catalog…')).toBeNull();
    expect(unasked).toEqual([]);
    cleanup();

    // An offline server asks nothing and says so, where the key prompt would mislead.
    await open(withQuery({ sectionTitle: 'NARA Catalog', isVerified: true }), {
      '/api/v1/nara': { key: 'instance', offline: true } satisfies NARAStatus,
    });
    const offline = section('NARA Catalog');
    expect(await within(offline).findByText('This server is offline, so it asks the NARA Catalog nothing.')).toBeTruthy();
    expect(within(offline).queryByText('NARA Catalog API Key Required')).toBeNull();
  });

  it('says why no roll was found for a document with no note, where the era’s records are, and that it has no neighbours', async () => {
    await open(sources.noNote!);
    const source = section('Archival Source');
    expect(within(source).getByText(/couldn’t be predicted from its dateline and FRUS chapter\.$/)).toBeTruthy();
    // The kit's sentence for the document's year, as the server sends it.
    expect(within(source).getByText(sources.noNote!.noSourceNote!.likelyFiling!)).toBeTruthy();
    const neighbours = section('Archival Neighbors');
    expect(within(neighbours).getByText('This document has no source note, so the app can’t match it to other documents.')).toBeTruthy();
    expect(within(neighbours).queryByRole('link', { name: 'Archival Neighbors…' })).toBeNull();
  });

  it('says why a note has no neighbours, in the kit’s words, and a search that did not answer in the web’s own (S38a)', async () => {
    await open(sources.cfpf!);
    expect(
      within(section('Archival Neighbors')).getByText(
        'The app can’t match this source note to other documents. It matches a lot number, a central-files number, a film number, a CIA job number, a series in a record group, or a library’s collection.',
      ),
    ).toBeTruthy();
    cleanup();
    vi.unstubAllGlobals();
    // The server sends no sentence for a search that failed: the app's says to close Source Explorer and open it again.
    await open({ ...sources.lot!, neighbours: { documents: [], totalCount: 0, emptyState: 'failed', matchKey: 'Lot 66 D 204' } });
    const failed = section('Archival Neighbors');
    expect(
      within(failed).getByText(
        'The app couldn’t look for archival neighbors, because the search index didn’t answer. Reload this page to try again.',
      ),
    ).toBeTruthy();
    expect(within(failed).queryByText(/^No other document/)).toBeNull();
  });

  it('says of a repository outside NARA’s custody that the catalogue has no record, and where the papers are', async () => {
    await open(sources.outside!);
    const finding = section('Finding Aid');
    expect(within(finding).getByRole('link', { name: 'Henry A. Kissinger Papers, Part I' })).toBeTruthy();
    // What the finding aid covers, in its note for a reader.
    expect(within(finding).getByText(/^Part I of Henry Kissinger’s papers covers his years as National Security Adviser, 1969–1975/)).toBeTruthy();
    // A library that is no presidential one is a repository.
    expect(row(section('Provenance'), 'Type')).toBe('Library or Archive');
    expect(row(section('Provenance'), 'Repository')).toBe('Library of Congress');
    const catalog = section('NARA Catalog');
    expect(within(catalog).getByText(/^Library of Congress is not a National Archives repository/)).toBeTruthy();
    expect(within(catalog).getByRole('link', { name: 'Open Library of Congress, Manuscript Division' })).toBeTruthy();
  });

  it('shows the bundled library catalogue’s answer, and each unprinted pointer as the volume prints it and as it is said', async () => {
    await open(sources.library!);
    expect(row(section('Provenance'), 'Type')).toBe('Presidential Library');
    expect(row(section('Provenance'), 'Library')).toBe('Kennedy Library');
    const offline = sources.library!.provenance.find((panel) => panel.kind === 'offlineLibrary')!.libraryOutcome!;
    expect(screen.getByText(offline.caveat!)).toBeTruthy();
    const unprinted = section('Unprinted Material');
    const rows = within(unprinted).getAllByRole('listitem');
    expect(rows).toHaveLength(sources.library!.unprinted!.rows.length);
    expect(within(rows[0]!).getByText('Footnote 3, 711.11-KE')).toBeTruthy();
    expect(within(rows[1]!).getByText('Carried from the previous note')).toBeTruthy();
    expect(within(unprinted).getAllByRole('img', { name: "Source: FRUS joined to the State Department's decimal classification schedule." })).toHaveLength(2);
    expect(within(unprinted).getByText(sources.library!.unprinted!.footer)).toBeTruthy();
  });

  it('shows a CFPF citation its research resources, a CIA citation CREST, and a named series its explainer', async () => {
    await open(sources.cfpf!);
    expect(row(section('Provenance'), 'Type')).toBe('State Dept. Central Foreign Policy File (1973–1979)');
    expect(within(section('Provenance')).getByText(/^The app found no film number in this source note\./)).toBeTruthy();
    const resources = section('Research Resources');
    expect(within(resources).getByRole('link', { name: 'CFPF Frequently Asked Questions (PDF)' })).toBeTruthy();
    expect(within(resources).getByRole('link', { name: 'Search AAD Electronic Telegrams Database' })).toBeTruthy();
    expect(within(resources).getByText(sources.cfpf!.provenance[0]!.explainer!)).toBeTruthy();
    cleanup();
    vi.unstubAllGlobals();
    // A document the National Archives' telegram database cannot hold is not sent there: the server gives one link.
    const [panel, ...others] = sources.cfpf!.provenance;
    await open({ ...sources.cfpf!, provenance: [{ ...panel!, links: panel!.links!.slice(0, 1) }, ...others] });
    expect(within(section('Research Resources')).getAllByRole('link')).toHaveLength(1);
    expect(within(section('Research Resources')).queryByRole('link', { name: /AAD/ })).toBeNull();
    cleanup();
    vi.unstubAllGlobals();
    await open(sources.cia!);
    expect(row(section('Provenance'), 'Repository')).toBe('Central Intelligence Agency');
    expect(within(section('CIA Research')).getByRole('link', { name: /CREST/ })).toBeTruthy();
    cleanup();
    vi.unstubAllGlobals();
    await open(sources.named!);
    const named = sources.named!.provenance[0]!;
    expect(row(section('Provenance'), 'File Series')).toBe(named.seriesName);
    if (named.explainer) expect(screen.getByText(named.explainer)).toBeTruthy();
  });

  it('says the index is starting, that none is coming, or the server’s refusal', async () => {
    const answered = (sources: ProblemAnswer) => {
      stubServer({
        '/readyz': ready,
        '/api/v1/volumes/frus1961-63v06/documents/d3': document('frus1961-63v06', 'd3', 'Memorandum'),
        '/api/v1/volumes/frus1961-63v06/documents/d3/sources': sources,
      });
      renderAt('/sources/frus1961-63v06/d3');
    };
    answered(new ProblemAnswer(503, 'INDEX_NOT_READY', 'The index is starting.', { preparing: true }));
    expect(await screen.findByText('Preparing your index…')).toBeTruthy();
    expect(screen.queryByRole('alert')).toBeNull();
    cleanup();
    vi.unstubAllGlobals();
    // A server that waits for an export prepares none, and says so itself (S38a).
    answered(new ProblemAnswer(503, 'INDEX_NOT_READY', 'Waiting for an export.', { preparing: false }));
    expect((await screen.findByRole('alert')).textContent).toBe('Waiting for an export.');
    expect(screen.queryByText('Preparing your index…')).toBeNull();
    cleanup();
    vi.unstubAllGlobals();
    stubServer({
      '/readyz': ready,
      '/api/v1/volumes/frus1961-63v06/documents/front': document('frus1961-63v06', 'front', 'Preface'),
      '/api/v1/volumes/frus1961-63v06/documents/front/sources': new ProblemAnswer(404, 'DOCUMENT_NOT_FOUND', 'The index holds no document front in frus1961-63v06.'),
    });
    renderAt('/sources/frus1961-63v06/front');
    expect((await screen.findByRole('alert')).textContent).toContain('The index holds no document front');
  });
});

describe('Archival Neighbors', () => {
  const path = '/api/v1/archival-neighbors';

  it('lists a document’s neighbours under the kit’s line, with the picker on All volumes', async () => {
    stubServer({ '/readyz': ready, [path]: neighbours });
    renderAt('/archival-neighbors?volumeId=frus1961-63v06&documentId=d3');
    expect(await screen.findByRole('heading', { level: 1, name: 'Archival Neighbors' })).toBeTruthy();
    expect(await screen.findByText(neighbours.basis!)).toBeTruthy();
    expect((screen.getByRole('radio', { name: 'All volumes' }) as HTMLInputElement).checked).toBe(true);
    expect(screen.getByRole('radio', { name: 'This volume' })).toBeTruthy();
    expect(screen.getByRole('radio', { name: 'This subseries' })).toBeTruthy();
    expect(screen.getByRole('link', { name: 'Back to Source Explorer' }).getAttribute('href')).toBe('/sources/frus1961-63v06/d3');
    expect(screen.getByText('Not shown: 55 more documents that share this source.')).toBeTruthy();
  });

  it('lists the scope chosen, and says why a scope has none in the server’s words', async () => {
    const why = 'No other document in this scope matches this source note.';
    const fetch = stubServer({
      '/readyz': ready,
      [path]: (url: URL) => {
        const scope = (url.searchParams.get('scope') ?? 'all') as ArchivalNeighbours['scope'];
        return scope === 'volume'
          ? { ...neighbours, scope, documents: [], totalCount: 0, notShown: undefined, whyEmpty: 'document', emptyMessage: why }
          : { ...neighbours, scope };
      },
    });
    const user = userEvent.setup();
    const { router } = renderAt('/archival-neighbors?volumeId=frus1961-63v06&documentId=d3');
    await screen.findByText(neighbours.basis!);
    await user.click(screen.getByRole('radio', { name: 'This volume' }));
    await waitFor(() => expect(router.state.location.search).toMatchObject({ scope: 'volume' }));
    await waitFor(() => expect(fetch.mock.calls.some(([url]) => String(url).includes('scope=volume'))).toBe(true));
    expect(await screen.findByRole('heading', { level: 2, name: 'No Archival Neighbors' })).toBeTruthy();
    expect(screen.getByText(why)).toBeTruthy();
    await waitFor(() => expect(said()).toBe('No Archival Neighbors'), { timeout: 2_000 });
  });

  it('says that a search did not answer, on the page and to a screen reader, and not that there are none (S38a)', async () => {
    const failed = 'The app couldn’t look for archival neighbors, because the search index didn’t answer. Reload this page to try again.';
    stubServer({
      '/readyz': ready,
      [path]: (url: URL) => {
        const scope = (url.searchParams.get('scope') ?? 'all') as ArchivalNeighbours['scope'];
        // A failed search has no sentence of the server's.
        return scope === 'subseries'
          ? { ...neighbours, scope, documents: [], totalCount: 0, notShown: undefined, whyEmpty: 'failed' }
          : { ...neighbours, scope };
      },
    });
    const user = userEvent.setup();
    renderAt('/archival-neighbors?volumeId=frus1961-63v06&documentId=d3');
    await screen.findByText(neighbours.basis!);
    await user.click(screen.getByRole('radio', { name: 'This subseries' }));
    expect(await screen.findByText(failed, { selector: '.neighbours-empty p' })).toBeTruthy();
    await waitFor(() => expect(said()).toBe(failed), { timeout: 2_000 });
  });

  it('counts the documents its add to an Archives Visit takes, in the form for one', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': me, [path]: { ...neighbours, documents: neighbours.documents.slice(0, 1) } });
    renderAt('/archival-neighbors?volumeId=frus1961-63v06&documentId=d3');
    expect(await screen.findByRole('button', { name: 'Add the 1 document shown to an Archives Visit…' })).toBeTruthy();
  });

  it('says that the list is another once the reader chooses a scope, and not for the one it opens on, which is the server’s (S36c)', async () => {
    stubServer({
      '/readyz': ready,
      // A Sources row asks for no scope, and the server answers with its own: this volume's.
      [path]: (url: URL) => ({ ...neighbours, scope: (url.searchParams.get('scope') ?? 'volume') as ArchivalNeighbours['scope'] }),
    });
    const user = userEvent.setup();
    const heard = hearing();
    renderAt('/archival-neighbors?volumeId=frus1961-63v06&lotFile=66D204');
    await waitFor(() => expect((screen.getByRole('radio', { name: 'This volume' }) as HTMLInputElement).checked).toBe(true));
    await new Promise((resolve) => setTimeout(resolve, 900));
    expect(heard).toEqual([]);
    await user.click(screen.getByRole('radio', { name: 'All volumes' }));
    await waitFor(() => expect(heard).toEqual(['The list is updated.']), { timeout: 2_000 });
  });

  it('opens the default scope for a scope these neighbours are not offered, so the picker comes back', async () => {
    stubServer({
      '/readyz': ready,
      [path]: (url: URL) =>
        url.searchParams.get('scope') === 'subseries'
          ? new ProblemAnswer(400, 'SCOPE_NOT_OFFERED', 'These neighbours have no subseries scope.')
          : { ...neighbours, scopes: ['volume', 'all'] },
    });
    const { router } = renderAt('/archival-neighbors?volumeId=frus1961-63v06&documentId=d3&scope=subseries');
    await waitFor(() => expect(router.state.location.search).not.toHaveProperty('scope'));
    expect(((await screen.findByRole('radio', { name: 'All volumes' })) as HTMLInputElement).checked).toBe(true);
  });

  it('shows no picker for a collection’s neighbours, which are all volumes’', async () => {
    stubServer({ '/readyz': ready, [path]: { ...neighbours, scopes: [], scope: 'all', anchorVolumeId: undefined } });
    renderAt('/archival-neighbors?collection=lot%3A66D204');
    await screen.findByText(neighbours.basis!);
    expect(screen.queryByRole('radio')).toBeNull();
    expect(screen.getByRole('link', { name: 'Back to the collection' }).getAttribute('href')).toContain('/archival-collection?id=');
  });

  it('leads a collection’s neighbours at an address an update changed to the collection as it is now listed (S38a)', async () => {
    const missing = 'No collection has this id.';
    stubServer({
      '/readyz': ready,
      [path]: (url: URL) => {
        const id = url.searchParams.get('collection');
        if (id === collection.id) return { ...neighbours, scopes: [], scope: 'all', anchorVolumeId: undefined };
        const successor = { id: collection.id, name: collection.name };
        return new ProblemAnswer(404, 'COLLECTION_NOT_FOUND', missing, id === 'lot:NONE' ? {} : { successor });
      },
    });
    const { router } = renderAt('/archival-neighbors?collection=lot%3ALOT66D204');
    expect(await screen.findByText('An update changed this collection’s address. The app now lists it as:')).toBeTruthy();
    expect(screen.queryByRole('alert')).toBeNull();
    await userEvent.click(screen.getByRole('link', { name: collection.name }));
    expect(router.state.location.search).toEqual({ collection: collection.id });
    expect(await screen.findByText(neighbours.basis!)).toBeTruthy();
    // The link went with the refusal, and the page's heading has the focus it had.
    await waitFor(() => expect(window.document.activeElement).toBe(screen.getByRole('heading', { level: 1, name: 'Archival Neighbors' })));
    cleanup();
    // One that no record is known to be is refused as before.
    renderAt('/archival-neighbors?collection=lot%3ANONE');
    expect((await screen.findByRole('alert')).textContent).toBe(missing);
  });
});

describe('An archival collection’s record', () => {
  const path = '/api/v1/archival-collection';

  it('shows the record’s names, its local counts and neighbours, five citing volumes and then all of them', async () => {
    stubServer({ '/readyz': ready, [path]: collection });
    const user = userEvent.setup();
    renderAt('/archival-collection?id=lot%3A66D204');
    expect(await screen.findByRole('heading', { level: 1, name: 'Collection' })).toBeTruthy();
    const overview = await screen.findByRole('region', { name: 'Archival Collection' });
    expect(within(overview).getByText(collection.name)).toBeTruthy();
    expect(row(overview, 'Lot File')).toBe('66 D 204');
    // Six aliases, then how many more.
    expect(within(overview).getAllByRole('listitem')).toHaveLength(6);
    expect(within(overview).getByText(`${collection.aliases.length - 6} more spellings`)).toBeTruthy();
    const local = section('In Your Library');
    expect(
      within(local).getByText(`In the volumes this server has indexed, ${collection.documentCount} documents in 1 volume cite this collection.`),
    ).toBeTruthy();
    expect(within(local).getByRole('link', { name: 'Show Archival Neighbors' }).getAttribute('href')).toContain('collection=lot%3A66D204');
    const cited = screen.getByRole('region', { name: /^Cited Across the Series/ });
    expect(within(cited).getAllByRole('link')).toHaveLength(5);
    await user.click(within(cited).getByRole('button', { name: `Show all ${collection.volumes.length} volumes` }));
    expect(within(cited).getAllByRole('link')).toHaveLength(collection.volumes.length);
    expect(within(cited).getByRole('button', { name: 'Show fewer' })).toBeTruthy();
  });

  it('says a record is unavailable for an address that names none, asking the server nothing, and that the index is starting', async () => {
    const fetch = stubServer({ '/readyz': ready, [path]: collection });
    renderAt('/archival-collection');
    expect(await screen.findByRole('heading', { level: 1, name: 'Collection Unavailable' })).toBeTruthy();
    expect(fetch.mock.calls.some(([url]) => String(url).includes(path))).toBe(false);
    cleanup();
    vi.unstubAllGlobals();
    stubServer({ '/readyz': ready, [path]: new ProblemAnswer(503, 'INDEX_NOT_READY', 'The index is starting.', { preparing: true }) });
    renderAt('/archival-collection?id=lot%3A66D204');
    expect(await screen.findByText('Preparing your index…')).toBeTruthy();
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('says in the server’s words that no index is coming, for a record and for its neighbours (S38a)', async () => {
    const waiting = new ProblemAnswer(503, 'INDEX_NOT_READY', 'Waiting for an export.', { preparing: false });
    stubServer({ '/readyz': ready, [path]: waiting, '/api/v1/archival-neighbors': waiting });
    for (const address of ['/archival-collection?id=lot%3A66D204', '/archival-neighbors?collection=lot%3A66D204']) {
      renderAt(address);
      expect((await screen.findByRole('alert')).textContent).toBe('Waiting for an export.');
      expect(screen.queryByText('Preparing your index…')).toBeNull();
      cleanup();
    }
  });

  it('says a record the authority does not hold is unavailable', async () => {
    stubServer({ '/readyz': ready, [path]: new ProblemAnswer(404, 'COLLECTION_NOT_FOUND', 'The collection authority has no record x.') });
    renderAt('/archival-collection?id=x');
    expect(await screen.findByRole('heading', { level: 1, name: 'Collection Unavailable' })).toBeTruthy();
    expect(screen.getByText(/^The app can’t find this collection\. Its name may have changed in an update/)).toBeTruthy();
  });
});

describe('Source Explorer’s rules', () => {
  it('writes an access row, a candidate’s subtitle, and the guidance link’s freshness as the app does', () => {
    expect(statusValue('Restricted - Partly', ['FOIA (b)(1)', 'Donor restrictions'])).toBe('Restricted - Partly — FOIA (b)(1), Donor restrictions');
    expect(statusValue('Unrestricted', [])).toBe('Unrestricted');
    expect(curatedSubtitle({ entryNumber: 'A1 1590', dateRange: '1953–1961' })).toBe('A1 1590 · 1953–1961');
    expect(curatedSubtitle({})).toBeUndefined();
    expect(confirmedDay()).toBe('Nov 20, 2026');
    // Fresh for 180 days from 20 November 2026, to 19 May 2027.
    expect(publishedLinkStale(Date.UTC(2027, 4, 19))).toBe(false);
    expect(publishedLinkStale(Date.UTC(2027, 4, 20))).toBe(true);
  });
});
