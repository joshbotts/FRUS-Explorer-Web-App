import { focusManager, onlineManager } from '@tanstack/react-query';
import { act, cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { SearchItem, SearchResultList } from '../api/types';
import { heldOff } from '../test/access';
import { framesPass, gate } from '../test/held';
import { coverage, ProblemAnswer, ready, renderAt, sortChoices, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

function item(fields: Partial<SearchItem>): SearchItem {
  return {
    volumeId: 'frus1961-63v06',
    documentId: 'd1',
    header: '',
    displayTitle: '',
    documentLabel: 'Doc 1',
    headerRepeatsNumber: false,
    snippet: 'the <b>treaties</b>',
    bm25Score: -1,
    isEditorialNote: false,
    isFrontMatter: false,
    subjectTagIds: [],
    userTagIds: [],
    ...fields,
  };
}

describe('SearchScreen', () => {
  it('names each result as the server says the Mac’s search window names it, and withholds a label its title repeats', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search': {
        total: 2,
        countBasis: 'exact',
        limit: 20,
        offset: 0,
        retainedLimit: 7500,
        sort: 'relevance',
        sortChoices,
        coverage,
        items: [
          item({
            documentNumber: '1',
            header: '1. Telegram From the Embassy Source: Department of State, Central Files',
            displayTitle: '1. Telegram From the Embassy',
            headerRepeatsNumber: true,
          }),
          item({ documentId: 'd2', header: 'Memorandum of Conversation', displayTitle: 'Memorandum of Conversation', documentLabel: 'Doc 2' }),
        ],
      },
    });
    renderAt('/search?keywords=treaties');
    const rows = within(await screen.findByRole('list', { name: 'Results' })).getAllByRole('listitem');
    expect(rows.map((row) => within(row).getByRole('link').textContent)).toEqual(['1. Telegram From the Embassy', 'Memorandum of Conversation']);
    expect(rows[0]?.querySelector('.meta')?.textContent).toBe('frus1961-63v06');
    expect(rows[1]?.querySelector('.meta')?.textContent).toBe('frus1961-63v06 · Doc 2');
  });

  it('draws a row’s dateline, or for a row that prints none the day or span the index dates it by, as the Mac’s window does', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search': {
        total: 3,
        countBasis: 'exact',
        limit: 20,
        offset: 0,
        retainedLimit: 7500,
        sort: 'relevance',
        sortChoices,
        coverage,
        items: [
          item({ displayTitle: 'Telegram', dateline: 'Moscow, November 9, 1960.', dateISO: '1960-11-09', dateISOMax: '1960-11-09', datePrecision: 'day', drawnDate: 'November 9, 1960' }),
          // A section's row, dated by the documents it holds.
          item({
            documentId: 'ch2',
            displayTitle: 'Founding conference',
            documentLabel: 'Unnumbered (ch2)',
            dateISO: '1945-08-21',
            dateISOMax: '1946-01-22',
            datePrecision: 'day',
            drawnDate: 'August 21, 1945 – January 22, 1946',
          }),
          item({ documentId: 'd3', displayTitle: 'Undated', documentLabel: 'Doc 3' }),
        ],
      },
    });
    renderAt('/search?keywords=treaties');
    const rows = within(await screen.findByRole('list', { name: 'Results' })).getAllByRole('listitem');
    expect(rows.map((row) => row.querySelector('.meta')?.textContent)).toEqual([
      'frus1961-63v06 · Doc 1 · Moscow, November 9, 1960.',
      'frus1961-63v06 · Unnumbered (ch2) · August 21, 1945 – January 22, 1946',
      'frus1961-63v06 · Doc 3',
    ]);
  });

  it('abandons a search it replaces, so the server stops that search', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search/inspect': { inspection: undefined },
      // The first search is still under way when the second replaces it.
      '/api/v1/search': (url: URL) =>
        url.searchParams.get('keywords') === 'government'
          ? new Promise(() => {})
          : { total: 0, countBasis: 'exact', limit: 20, offset: 0, retainedLimit: 7500, sort: 'relevance', sortChoices, coverage, items: [] },
    });
    const { router } = renderAt('/search?keywords=government');
    const first = () => fetch.mock.calls.find(([url]) => String(url).startsWith('/api/v1/search?keywords=government'));
    await waitFor(() => expect(first()).toBeDefined());
    const signal = (first() as unknown as [string, RequestInit | undefined] | undefined)?.[1]?.signal;
    expect(signal?.aborted).toBe(false);
    await router.navigate({ to: '/search', search: { keywords: 'treaty' } });
    await waitFor(() => expect(signal?.aborted).toBe(true));
  });

  it('turns to the last page with Next, held off there with the focus still on it, and back with Previous the same (S36c)', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search/inspect': { inspection: undefined },
      '/api/v1/search': (url: URL): SearchResultList => ({
        total: 25,
        countBasis: 'exact',
        limit: 20,
        offset: Number(url.searchParams.get('offset')),
        retainedLimit: 7500,
        sort: 'relevance',
        sortChoices,
        coverage,
        items: [item({ documentId: 'd1', displayTitle: 'Telegram' })],
      }),
    });
    const user = userEvent.setup();
    renderAt('/search?keywords=treaty');
    const pages = within(await screen.findByRole('navigation', { name: 'Pages' }));
    for (const [name, page] of [['Next', 'Page 2 of 2'], ['Previous', 'Page 1 of 2']] as const) {
      const turn = pages.getByRole('button', { name });
      expect(heldOff(turn)).toBe(false);
      turn.focus();
      await user.keyboard('{Enter}');
      await waitFor(() => expect(pages.getByText(page)).toBeTruthy());
      await waitFor(() => expect(heldOff(turn)).toBe(true));
      expect(document.activeElement).toBe(turn);
      // Pressed again, it does nothing.
      await user.keyboard('{Enter}');
      expect(pages.getByText(page)).toBeTruthy();
    }
  });

  it('offers the three orders by the kit’s labels, and reads the results from the first page in the order pressed', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search/inspect': { inspection: undefined },
      '/api/v1/search': (url: URL): SearchResultList => ({
        total: 45,
        countBasis: 'exact',
        limit: 20,
        offset: Number(url.searchParams.get('offset')),
        retainedLimit: 7500,
        sort: (url.searchParams.get('sort') ?? 'relevance') as SearchResultList['sort'],
        sortChoices,
        coverage,
        items: [item({ documentId: 'd1', displayTitle: 'Telegram' })],
      }),
    });
    const { router } = renderAt('/search?keywords=treaty&offset=20');
    const orders = await screen.findByRole('group', { name: 'Sort' });
    const buttons = within(orders).getAllByRole('button');
    expect(buttons.map((button) => [button.textContent, button.getAttribute('aria-pressed'), button.title])).toEqual([
      ['Relevance', 'true', 'Sort results by BM25 relevance — best matches first'],
      ['Date ↑', 'false', 'Sort by document date, oldest first. Undated documents go to the end.'],
      ['Date ↓', 'false', 'Sort by document date, most recent first. Undated documents go to the end.'],
    ]);
    await userEvent.click(within(orders).getByRole('button', { name: 'Date ↑' }));
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ keywords: 'treaty', sort: 'dateAscending', offset: undefined }));
    expect(within(orders).getByRole('button', { name: 'Date ↑' }).getAttribute('aria-pressed')).toBe('true');
    await waitFor(() =>
      expect(fetch.mock.calls.map(([url]) => String(url))).toContain('/api/v1/search?keywords=treaty&sort=dateAscending&limit=20&offset=0'),
    );
    // Relevance is the default, which the address leaves out.
    await userEvent.click(within(orders).getByRole('button', { name: 'Relevance' }));
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ sort: undefined }));
  });

  it('says above the results, as the Mac’s window does, when the search keeps only part of its match', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search/inspect': { inspection: undefined },
      '/api/v1/search': (url: URL): SearchResultList => ({
        // A match the search keeps the whole of is not cut short, though it is as long as the most a search keeps.
        total: url.searchParams.get('keywords') === 'government' ? 20_000 : 7_500,
        countBasis: 'exact',
        limit: 20,
        offset: 0,
        retainedLimit: 7500,
        sort: 'relevance',
        sortChoices,
        coverage,
        items: [item({ documentId: 'd1', displayTitle: 'Telegram' })],
      }),
    });
    renderAt('/search?keywords=government&sort=dateAscending');
    expect(await screen.findByText('Showing 7,500 of 20,000 matches')).toBeTruthy();
    expect(screen.getByText('Narrow your search with a date range, volume filter, or more specific terms to load every match.')).toBeTruthy();
    cleanup();
    renderAt('/search?keywords=treaty');
    await screen.findByRole('link', { name: 'Telegram' });
    expect(screen.queryByText(/^Showing /)).toBeNull();
  });
});

describe('the researcher’s own writing in a search', () => {
  const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
  const berlin = { id: '5E17D000-0000-4000-8000-00000000000A', name: 'Berlin' };
  const cuba = { id: '5E17D000-0000-4000-8000-00000000000B', name: 'Cuba' };
  const laos = { id: '5E17D000-0000-4000-8000-00000000000C', name: 'Laos' };
  const wall = { id: '5E17D000-0000-4000-8000-00000000000D', name: 'Wall' };
  const list = (items: SearchItem[]): SearchResultList => ({
    total: items.length,
    countBasis: 'exact',
    limit: 20,
    offset: 0,
    retainedLimit: 7500,
    sort: 'relevance',
    sortChoices,
    coverage,
    items,
  });
  const server = (answers: Record<string, unknown> = {}) =>
    stubServer({
      '/readyz': ready,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search/inspect': { inspection: undefined },
      '/api/v1/me': me,
      '/api/v1/me/tags': { total: 0, items: [] },
      '/api/v1/search': list([item({ displayTitle: 'Telegram' })]),
      ...answers,
    });
  const urls = (fetch: ReturnType<typeof stubServer>) => fetch.mock.calls.map(([url]) => String(url));

  it('offers Search in as the Mac’s chips, each turning its place off and on again', async () => {
    const fetch = server();
    const { router } = renderAt('/search?keywords=treaties');
    const group = await screen.findByRole('group', { name: 'Search in' });
    expect(within(group).getAllByRole('button').map((chip) => [chip.textContent, chip.getAttribute('aria-pressed'), chip.title])).toEqual([
      ['✓Documents', 'true', 'Search the full text of FRUS documents (header, dateline, source note, body)'],
      ['✓Notes', 'true', 'Search the body text of your research notes'],
      ['✓Summaries', 'true', 'Search the text of generated AI summaries and your own'],
    ]);
    await userEvent.click(within(group).getByRole('button', { name: 'Notes' }));
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ keywords: 'treaties', includeNotes: false }));
    expect(within(group).getByRole('button', { name: 'Notes' }).textContent).toBe('○Notes');
    await waitFor(() => expect(urls(fetch)).toContain('/api/v1/search?keywords=treaties&includeNotes=false&limit=20&offset=0'));
    await userEvent.click(within(group).getByRole('button', { name: 'Notes' }));
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ includeNotes: undefined }));
  });

  it('says, as the Mac’s window does, that a search with all of Search in off has nowhere to search, and asks for none', async () => {
    const fetch = server();
    renderAt('/search?keywords=treaties&includeDocumentText=false&includeNotes=false&includeSummaries=false');
    expect((await screen.findByRole('alert')).textContent).toBe('Enable at least one of Documents, Notes, or Summaries to search.');
    expect(urls(fetch).some((url) => url.startsWith('/api/v1/search?'))).toBe(false);
  });

  it('leaves Search in out where the server keeps no user data, unless a link turned a place off', async () => {
    server({ '/api/v1/me': { ...me, userData: false } });
    renderAt('/search?keywords=treaties');
    await screen.findByRole('link', { name: 'Telegram' });
    expect(screen.queryByRole('group', { name: 'Search in' })).toBeNull();
    cleanup();
    renderAt('/search?keywords=treaties&includeNotes=false');
    expect(await screen.findByRole('group', { name: 'Search in' })).toBeTruthy();
  });

  it('lists My Tags, counts them once opened, filters by those switched on, and shows the filter as a token that clears it', async () => {
    const fetch = server({
      '/api/v1/me/tags': { total: 2, items: [berlin, cuba] },
      '/api/v1/me/search/tags': { items: [{ ...berlin, count: 1 }, { ...cuba, count: 0 }], coverage },
    });
    const { router } = renderAt('/search?keywords=treaties');
    const summary = await screen.findByText('My Tags');
    expect(summary.closest('summary')?.textContent).toBe('My Tags Any');
    expect(urls(fetch).some((url) => url.startsWith('/api/v1/me/search/tags'))).toBe(false);
    await userEvent.click(summary);
    const berlinSwitch = await screen.findByRole('checkbox', { name: 'Berlin: 1 document in your current results' });
    expect(screen.getByRole('checkbox', { name: 'Cuba: 0 documents in your current results' })).toBeTruthy();
    expect(screen.getByText('Counts are documents in your current results carrying that tag.')).toBeTruthy();
    expect(urls(fetch)).toContain('/api/v1/me/search/tags?keywords=treaties');
    await userEvent.click(berlinSwitch);
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ userTagIds: [berlin.id], offset: undefined }));
    await waitFor(() => expect(urls(fetch)).toContain(`/api/v1/search?keywords=treaties&userTagIds=${berlin.id}&limit=20&offset=0`));
    expect(summary.closest('summary')?.textContent).toBe('My Tags 1 selected');
    const token = screen.getByRole('button', { name: 'Tags Berlin, clear this filter' });
    await userEvent.click(token);
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ userTagIds: undefined }));
    expect(document.activeElement).toBe(screen.getByRole('searchbox', { name: 'Search the documents' }));
  });

  it('names a filter of several tags by how many, as the Mac’s token does', async () => {
    server({ '/api/v1/me/tags': { total: 2, items: [berlin, cuba] } });
    renderAt(`/search?keywords=treaties&userTagIds=${berlin.id}&userTagIds=${cuba.id}`);
    expect(await screen.findByRole('button', { name: 'Tags 2 tags, clear this filter' })).toBeTruthy();
  });

  /** The reader goes to another window, or off the network, and comes back, and what the page asks for again is answered. */
  async function comingBack(place: 'window' | 'network') {
    try {
      act(() => {
        for (const here of [false, true]) {
          if (place === 'window') focusManager.setFocused(here);
          else onlineManager.setOnline(here);
        }
      });
      await framesPass();
    } finally {
      focusManager.setFocused(undefined);
    }
  }

  /** A search refused for a tag that is none of the user's, by either engine, as the server refuses it; `theirs` are. */
  const refusing = (path: string, theirs: { id: string }[], found: SearchResultList) => ({
    [path]: (url: URL) => {
      const gone = url.searchParams.getAll('userTagIds').find((id) => !theirs.some((tag) => tag.id === id));
      return gone ? new ProblemAnswer(404, 'TAG_NOT_FOUND', `You have no tag with the id ${gone}.`) : found;
    },
  });

  it('says that a search filters by a tag the user does not have, with no id, and clears it from its token', async () => {
    server({ '/api/v1/me/tags': { total: 1, items: [berlin] }, ...refusing('/api/v1/search', [berlin], list([item({ displayTitle: 'Telegram' })])) });
    renderAt(`/search?keywords=treaties&userTagIds=${cuba.id}`);
    const token = await screen.findByRole('button', { name: 'Tags Unknown tag, clear this filter' });
    expect((await screen.findByRole('alert')).textContent).toBe(
      'This search filters by a tag that has been deleted or belongs to someone else, so it finds nothing.',
    );
    expect(document.body.textContent).not.toContain(cuba.id);
    await userEvent.click(token);
    expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('offers Search Without It for a tag that is gone, which runs the search without it and changes nothing that is saved (S42a)', async () => {
    const fetch = server({ '/api/v1/me/tags': { total: 1, items: [berlin] }, ...refusing('/api/v1/search', [berlin], list([item({ displayTitle: 'Telegram' })])) });
    const { router } = renderAt(`/search?keywords=treaties&userTagIds=${cuba.id}&yearKeys=1961&offset=20`);
    const without = await screen.findByRole('button', { name: 'Search Without It' });
    expect(screen.getByRole('heading', { name: 'No Results' }).parentElement?.textContent).toBe(
      'No ResultsThis search filters by a tag that has been deleted or belongs to someone else, so it finds nothing.Search Without It',
    );
    await userEvent.click(without);
    expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
    expect(router.state.matches.at(-1)?.search).toMatchObject({ keywords: 'treaties', yearKeys: ['1961'], userTagIds: undefined, offset: undefined });
    expect(screen.queryByRole('alert')).toBeNull();
    // The button went with the refusal.
    expect(document.activeElement).toBe(screen.getByRole('searchbox', { name: 'Search the documents' }));
    expect(fetch.mock.calls.filter(([url, init]) => (init?.method ?? 'GET') !== 'GET' && !url.startsWith('/api/v1/me/history'))).toEqual([]);
    cleanup();

    const { router: several } = renderAt(`/search?keywords=treaties&userTagIds=${cuba.id}&userTagIds=${laos.id}&userTagIds=${berlin.id}`);
    expect(await screen.findByRole('button', { name: 'Tags 3 tags, 2 unknown, clear this filter' })).toBeTruthy();
    await userEvent.click(await screen.findByRole('button', { name: 'Search Without Them' }));
    expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
    expect(several.state.matches.at(-1)?.search).toMatchObject({ userTagIds: [berlin.id] });
    expect(screen.getByRole('button', { name: 'Tags Berlin, clear this filter' })).toBeTruthy();
  });

  it('counts the tags that are gone as the search says it', async () => {
    server({ '/api/v1/me/tags': { total: 1, items: [berlin] }, ...refusing('/api/v1/search', [berlin], list([])) });
    renderAt(`/search?keywords=treaties&userTagIds=${cuba.id}&userTagIds=${laos.id}&userTagIds=${berlin.id}`);
    await screen.findByRole('button', { name: 'Search Without Them' });
    expect(screen.getByRole('alert').textContent).toBe(
      'This search filters by 2 tags that have been deleted or belong to someone else, so it finds nothing.',
    );
  });

  it('offers it at once for the only tag a search filters by, whatever the list of tags says of it (S42a)', async () => {
    const found = refusing('/api/v1/search', [], list([item({ displayTitle: 'Telegram' })]));
    const unread = gate();
    // A list that still names it, one that hasn't come, one that can't be read, and a server that keeps none.
    for (const tags of [
      { '/api/v1/me/tags': { total: 1, items: [cuba] } },
      { '/api/v1/me/tags': () => unread.opened },
      { '/api/v1/me/tags': new ProblemAnswer(503, 'NOT_READY', 'Try again.') },
      { '/api/v1/me': { ...me, userData: false } },
    ]) {
      server({ ...found, ...tags });
      renderAt(`/search?keywords=treaties&userTagIds=${cuba.id}`);
      await userEvent.click(await screen.findByRole('button', { name: 'Search Without It' }));
      expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
      cleanup();
    }
  });

  it('reads the tags again where the list still names one a teammate has deleted, and then says which of several is gone (S42a)', async () => {
    let tags = [berlin, cuba];
    const reread = gate();
    const fetch = server({
      '/api/v1/me/tags': async () => {
        if (tags.length === 1) await reread.opened;
        return { total: tags.length, items: tags };
      },
      ...refusing('/api/v1/search', [berlin], list([item({ displayTitle: 'Telegram' })])),
    });
    const { router } = renderAt('/search?keywords=treaties');
    await screen.findByRole('link', { name: 'Telegram' });
    await screen.findByText('My Tags');
    tags = [berlin];
    await act(() => router.navigate({ to: '/search', search: { keywords: 'treaties', userTagIds: [berlin.id, cuba.id] } }));
    expect((await screen.findByRole('alert')).textContent).toBe(
      'This search filters by a tag that has been deleted or belongs to someone else, so it finds nothing.',
    );
    // Which of the two it is isn't known until the list is read, so no button is there that could leave out the other.
    expect(screen.queryByRole('button', { name: /^Search Without/ })).toBeNull();
    reread.open();
    await userEvent.click(await screen.findByRole('button', { name: 'Search Without It' }));
    expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
    expect(router.state.matches.at(-1)?.search).toMatchObject({ userTagIds: [berlin.id] });
    expect(urls(fetch).filter((url) => url === '/api/v1/me/tags')).toHaveLength(2);
  });

  it('keeps the refusal and its button as they were when the reader comes back to the window or a network, and asks again as Search is pressed (S42a)', async () => {
    const theirs = [berlin];
    const fetch = server({
      '/api/v1/me/tags': () => ({ total: theirs.length, items: [...theirs] }),
      ...refusing('/api/v1/search', theirs, list([item({ displayTitle: 'Telegram' })])),
    });
    renderAt(`/search?keywords=treaties&userTagIds=${cuba.id}`);
    const without = await screen.findByRole('button', { name: 'Search Without It' });
    without.focus();
    const asked = () => urls(fetch).filter((url) => url.startsWith('/api/v1/search?')).length;
    const before = asked();
    for (const place of ['window', 'network'] as const) {
      await comingBack(place);
      expect(asked(), place).toBe(before);
      expect(document.activeElement, place).toBe(without);
    }
    // The tag is theirs again, as an import from another window can bring it back.
    theirs.push(cuba);
    await userEvent.type(screen.getByRole('searchbox', { name: 'Search the documents' }), '{Enter}');
    expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('leaves out every tag where which of several is gone can’t be known, by a button that stays as the tags are read again (S42a)', async () => {
    const answers = refusing('/api/v1/search', [berlin], list([item({ displayTitle: 'Telegram' })]));
    const again = gate();
    let reads = 0;
    const unreadable = async () => {
      reads += 1;
      if (reads > 1) await again.opened;
      return new ProblemAnswer(503, 'NOT_READY', 'Try again.');
    };
    for (const unknowable of [{ '/api/v1/me/tags': unreadable }, { '/api/v1/me': { ...me, userData: false } }]) {
      server({ ...answers, ...unknowable });
      const { router } = renderAt(`/search?keywords=treaties&userTagIds=${cuba.id}&userTagIds=${berlin.id}`);
      const without = await screen.findByRole('button', { name: 'Search Without Tags' });
      without.focus();
      await comingBack('window');
      expect(document.activeElement).toBe(without);
      expect(reads).toBe(2);
      await userEvent.click(without);
      expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
      expect(router.state.matches.at(-1)?.search).toMatchObject({ keywords: 'treaties', userTagIds: undefined });
      cleanup();
    }
  });

  it('draws a row’s tags, the first three the user’s tags name, as the Mac’s ◆ chips', async () => {
    server({
      '/api/v1/me/tags': { total: 4, items: [berlin, cuba, laos, wall] },
      '/api/v1/search': list([
        item({ displayTitle: 'Telegram', userTagIds: [cuba.id, '5E17D000-0000-4000-8000-0000000000FF', berlin.id, wall.id, laos.id] }),
        item({ documentId: 'd2', displayTitle: 'Memorandum', userTagIds: [] }),
      ]),
    });
    renderAt('/search?keywords=treaties');
    const chips = within(await screen.findByRole('list', { name: 'Your tags' })).getAllByRole('listitem');
    expect(chips.map((chip) => chip.textContent)).toEqual(['◆ Cuba', '◆ Berlin', '◆ Wall']);
    expect(screen.getAllByRole('list', { name: 'Your tags' })).toHaveLength(1);
  });
});
