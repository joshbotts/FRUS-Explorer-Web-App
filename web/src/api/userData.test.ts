// The lines that read the user's own summaries, Related Documents' rows (FRUS-Explorer#1907), Chronology's rows (#1927)
// and Project Home's Suggested Next leads (#1902), are read again once a summary is written, and once research is
// imported or erased, so that none shows a summary the reader has changed or removed. And a smart collection is read again
// once a tag is deleted, since its saved search may filter by that tag (S38a). And a change that a team's managers alone may
// make is sent by the function that takes a manager's client (S39c), which the compiler can't hold a path made as it goes to;
// and any change that fails is known by the version it named, by which a field tells whether its page has read the record since.
// And what is refused for its token is sent again for its reader alone, never for whoever has signed in at the browser since
// (S39a's follow-up).

import { QueryClient } from '@tanstack/react-query';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { me, summary } from '../test/notes';
import { type Answer, ProblemAnswer, stubServer } from '../test/renderRoute';
import { gate } from '../test/held';
import { eli, readerNamed, sharedBrowser, vida } from '../test/sharedBrowser';
import { NeverSent } from './changes';
import { exportCollection, importCollectionFile } from './collections';
import { noteAuth, noteLeft, noteOthersMayHaveBeen, someoneElseReads } from './reader';
import { noteOwnVersion, versionNamed } from './recordVersions';
import type { EditorClient, ManagerClient } from './roles';
import { change, createSummary, createTag, deleteTag, meQuery, renameTag, researchImported, startImport } from './userData';

/** One answer of each, as the browser keeps them. */
const lines = [
  ['related', 'frus1961-63v06', 'd2', 'all', ''],
  ['chronology', 'from=1960-11-01&to=1960-11-30'],
  ['projectHome', '5C25C000-0000-4000-8000-000000000001'],
];

function holding() {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } }) as EditorClient;
  for (const key of lines) client.setQueryData(key, {});
  return client;
}

afterEach(() => {
  vi.unstubAllGlobals();
  window.sessionStorage.clear();
});

describe('the lines that read the user’s summaries', () => {
  it('are read again once a summary is written', async () => {
    stubServer({ '/api/v1/me': me, 'POST /api/v1/me/volumes/frus1961-63v06/documents/d1/summaries': summary({ id: 'S1' }) });
    const client = holding();
    await createSummary(client, 'frus1961-63v06', 'd1', 'A summary.');
    for (const key of lines) expect(client.getQueryState(key)?.isInvalidated, key[0]).toBe(true);
  });

  it('are read again once research is imported or erased', () => {
    const client = holding();
    researchImported(client);
    for (const key of lines) expect(client.getQueryState(key)?.isInvalidated, key[0]).toBe(true);
  });
});

it('has whatever page a copy is kept over read again what it draws of the reader’s research', () => {
  const drawn = [
    ['researchPage'],
    ['researchDocuments', 'allAnnotated'],
    ['collectionResults', 'C1'],
    ['collectionPassages', 'C1'],
    ['documentChange', 'frus1961-63v06', 'd1'],
    ['semanticMap', 'sets'],
  ];
  const client = holding();
  for (const key of drawn) client.setQueryData(key, {});
  researchImported(client);
  for (const key of drawn) expect(client.getQueryState(key)?.isInvalidated, key.join(' ')).toBe(true);
});

describe('a change that is a team’s managers’ alone', () => {
  it.each([
    ['POST', '/api/v1/me/import'],
    ['POST', '/api/v1/spaces/team-1/members'],
    ['DELETE', '/api/v1/me/members/eli'],
    ['POST', '/api/v1/me/holdings/erase?again=1'],
  ] as const)('is not sent as an editor’s: %s %s', async (method, path) => {
    const fetch = stubServer({ '/api/v1/me': me });
    await expect(change(holding(), method, path)).rejects.toThrow('send it with runTeam');
    expect(fetch).not.toHaveBeenCalled();
  });

  it('is one of those by its method and its whole path', async () => {
    const fetch = stubServer({ '/api/v1/me': me, 'POST /api/v1/me/leave': null, 'POST /api/v1/me/tags/import': null });
    await change(holding(), 'POST', '/api/v1/me/leave');
    await change(holding(), 'POST', '/api/v1/me/tags/import');
    expect(fetch.mock.calls.filter(([, init]) => init?.method === 'POST')).toHaveLength(2);
  });
});

describe('a change that fails', () => {
  it.each([
    ['refused', () => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.')],
    [
      'unanswered',
      () => {
        throw new TypeError('Failed to fetch');
      },
    ],
  ])('is known by the version it named, past the page’s own changes: one %s', async (how, answer) => {
    stubServer({ '/api/v1/me': me, [`PATCH /api/v1/me/tags/${how}`]: answer });
    noteOwnVersion('tag', how, 4, 5);
    const failure = await renameTag(holding(), how, 'Berlin', 4).catch((error: unknown) => error);
    expect(failure).toBeInstanceOf(Error);
    expect(versionNamed(failure)).toBe(5);
  });
});

describe('a smart collection whose saved search filters by a tag', () => {
  it('is read again, with what its search finds, once the tag is deleted', async () => {
    const tag = 'A6000000-0000-4000-8000-00000000000A';
    const collection = 'C0110000-0000-4000-8000-00000000000B';
    const read = [
      ['collection', collection],
      ['collectionResults', collection],
    ];
    stubServer({ '/api/v1/me': me, [`DELETE /api/v1/me/tags/${tag}`]: null });
    const client = new QueryClient({ defaultOptions: { queries: { retry: false } } }) as EditorClient;
    for (const key of read) client.setQueryData(key, {});
    await deleteTag(client, tag, 1);
    for (const key of read) expect(client.getQueryState(key)?.isInvalidated, key[0]).toBe(true);
  });
});

describe('what is refused for its token', () => {
  const collection = 'C0110000-0000-4000-8000-000000000001';
  const client = () => new QueryClient({ defaultOptions: { queries: { retry: false } } }) as ManagerClient;
  const sends: [string, string, (client: ManagerClient) => Promise<unknown>][] = [
    ['a change', '/api/v1/me/tags', (client) => createTag(client, 'Berlin')],
    ['an import', '/api/v1/me/import', (client) => startImport(client, new File(['{}'], 'research.json'))],
    ['a collection’s import', '/api/v1/me/collections/import', (client) => importCollectionFile(client, new File(['{}'], 'Berlin.fruscollection'))],
    ['a collection’s export', `/api/v1/me/collections/${collection}/export`, (client) => exportCollection(client, collection, 'html')],
  ];
  const posts = (fetch: ReturnType<typeof stubServer>) => fetch.mock.calls.filter(([, init]) => init?.method === 'POST').map(([url]) => String(url));

  describe.each([
    ['with an account', 'local', false],
    ['through a proxy', 'header', false],
    ['through a proxy that passes on nothing of whose page it is', 'header', true],
  ] as const)('where people sign in %s', (_how, auth, unheard) => {
    it.each(sends)('%s is not sent as someone who has signed in since', async (_what, path, send) => {
      const taken = vi.fn(() => ({ id: 'T1', state: 'queued', entries: [] }));
      const { at, fetch } = sharedBrowser({ [`POST ${path}`]: taken }, { auth, unheard });
      const page = client();
      await page.fetchQuery(meQuery);
      at.who = vida;
      await expect(send(page)).rejects.toMatchObject({ code: 'READER_CHANGED', status: 403 });
      expect(posts(fetch)).toEqual([path]);
      expect(taken).not.toHaveBeenCalled();
      expect(someoneElseReads()).toBe(true);
      expect(page.getQueryData(meQuery.queryKey)?.userId).toBe('eli');
      // Nor once they press again.
      await expect(send(page)).rejects.toMatchObject({ code: 'READER_CHANGED' });
      expect(taken).not.toHaveBeenCalled();
      // Every request but the first, which found out who was reading, says whose page it is from.
      expect(fetch.mock.calls.map(([, init]) => readerNamed(init)).slice(0, 2)).toEqual([null, 'eli']);
      expect(new Set(fetch.mock.calls.slice(1).map(([, init]) => readerNamed(init)))).toEqual(new Set(['eli']));
    });

    it.each(sends)('%s is sent for no one from a page that was left before anyone was known to be reading it', async (_what, path, send) => {
      const { at, fetch } = sharedBrowser({ [`POST ${path}`]: { id: 'T1', state: 'queued', entries: [] } }, { auth, unheard });
      noteLeft();
      at.who = vida;
      await expect(send(client())).rejects.toMatchObject({ code: 'READER_CHANGED' });
      expect(posts(fetch)).toEqual([]);
    });

    it('is sent again for the same person, whose token is another since the server started again', async () => {
      const tokens: (string | null)[] = [];
      const { at } = sharedBrowser(
        {
          'POST /api/v1/me/tags': (_: URL, init?: RequestInit): Answer => {
            tokens.push(new Headers(init?.headers).get('X-CSRF-Token'));
            return { id: 'T1', name: 'Berlin' };
          },
        },
        { auth, unheard },
      );
      const page = client();
      await page.fetchQuery(meQuery);
      at.who = { ...eli, csrfToken: 'token-of-now' };
      expect(await createTag(page, 'Berlin')).toEqual({ id: 'T1', name: 'Berlin' });
      expect(tokens).toEqual(['token-of-now']);
      expect(page.getQueryData(meQuery.queryKey)?.csrfToken).toBe('token-of-now');
      expect(someoneElseReads()).toBe(false);
    });
  });

  it.each(sends)('%s is not sent again once its reader is back, since whoever else was there may have made it', async (_what, path, send) => {
    const taken = vi.fn(() => ({ id: 'T1', state: 'queued', entries: [] }));
    const { at, fetch } = sharedBrowser({ [`POST ${path}`]: taken }, { auth: 'header', unheard: true });
    const page = client();
    await page.fetchQuery(meQuery);
    // Vida's, refused to her, and answered once she has gone and Eli has come back, whom the server names from then on.
    const { opened, open } = gate();
    const answers = fetch;
    vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => {
      const answer = await answers(input, init);
      if (init?.method === 'POST') await opened;
      return answer;
    });
    at.who = vida;
    const sent = send(page);
    await vi.waitFor(() => expect(posts(fetch)).toEqual([path]));
    noteOthersMayHaveBeen();
    at.who = eli;
    open();
    await expect(sent).rejects.toBeInstanceOf(NeverSent);
    expect(posts(fetch)).toEqual([path]);
    expect(taken).not.toHaveBeenCalled();
    // His own is sent, with the token that the server knows.
    await send(page);
    expect(taken).toHaveBeenCalledTimes(1);
  });

  it('is answered as soon as the server says that it can’t tell who makes it, sending nothing', async () => {
    const fetch = stubServer({ '/api/v1/me': new ProblemAnswer(500, 'INTERNAL', 'No.') });
    // As where people sign in, whose page asks again by itself.
    noteAuth('local');
    await expect(createTag(client(), 'Berlin')).rejects.toMatchObject({ status: 500 });
    expect(fetch.mock.calls.map(([url]) => String(url))).toEqual(['/api/v1/me']);
  });

  it('is sent once the page is told who makes it, where it is asking again by itself already', async () => {
    let failures = 1;
    const fetch = stubServer({
      '/api/v1/me': () => ((failures -= 1) >= 0 ? new ProblemAnswer(500, 'INTERNAL', 'No.') : { ...me, auth: 'local', userId: 'eli' }),
      'POST /api/v1/me/tags': { id: 'T1', name: 'Berlin' },
    });
    noteAuth('local');
    const page = client();
    void page.prefetchQuery(meQuery);
    await vi.waitFor(() => expect(page.getQueryState(meQuery.queryKey)).toMatchObject({ status: 'pending', fetchFailureCount: 1 }));
    await expect(createTag(page, 'Berlin')).resolves.toMatchObject({ id: 'T1' });
    expect(fetch.mock.calls.map(([url, init]) => [String(url), readerNamed(init)])).toEqual([
      ['/api/v1/me', null],
      ['/api/v1/me', null],
      ['/api/v1/me/tags', 'eli'],
    ]);
  });

  it.each(sends)('%s is sent again as it was where no one signs in, naming no one, though the page was left before that was known', async (_what, path, send) => {
    noteLeft();
    const tokens = ['token-1', 'token-2'];
    const fetch = stubServer({
      '/api/v1/me': () => ({ ...me, csrfToken: tokens.shift() }),
      [`POST ${path}`]: (_: URL, init?: RequestInit) =>
        new Headers(init?.headers).get('X-CSRF-Token') === 'token-2' ? { id: 'T1', state: 'queued', entries: [] } : new ProblemAnswer(403, 'CSRF_TOKEN_INVALID', 'No longer current.'),
    });
    await send(client());
    expect(fetch.mock.calls.map(([url]) => String(url))).toEqual(['/api/v1/me', path, '/api/v1/me', path]);
    expect(fetch.mock.calls.map(([, init]) => readerNamed(init))).toEqual([null, null, null, null]);
    expect(window.sessionStorage).toHaveLength(0);
  });
});
