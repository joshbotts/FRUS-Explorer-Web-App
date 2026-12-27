// The lines that read the user's own summaries, Related Documents' rows (FRUS-Explorer#1907), Chronology's rows (#1927)
// and Project Home's Suggested Next leads (#1902), are read again once a summary is written, and once research is
// imported or erased, so that none shows a summary the reader has changed or removed. And a smart collection is read again
// once a tag is deleted, since its saved search may filter by that tag (S38a). And a change that a team's managers alone may
// make is sent by the function that takes a manager's client (S39c), which the compiler can't hold a path made as it goes to;
// and any change that fails is known by the version it named, by which a field tells whether its page has read the record since.

import { QueryClient } from '@tanstack/react-query';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { me, summary } from '../test/notes';
import { ProblemAnswer, stubServer } from '../test/renderRoute';
import { noteOwnVersion, versionNamed } from './recordVersions';
import type { EditorClient } from './roles';
import { change, createSummary, deleteTag, renameTag, researchImported } from './userData';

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
