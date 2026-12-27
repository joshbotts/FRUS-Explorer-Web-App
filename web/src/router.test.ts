import { createMemoryHistory, createRouter } from '@tanstack/react-router';
import { describe, expect, it } from 'vitest';
import { spacePath } from './api/base';
import { parseSearch, routeTree, stringifySearch } from './router';

async function routerAt(href: string, basepath = '/') {
  const router = createRouter({ routeTree, basepath, parseSearch, stringifySearch, history: createMemoryHistory({ initialEntries: [href] }) });
  await router.load();
  return router;
}

function searchOf(router: Awaited<ReturnType<typeof routerAt>>): Record<string, unknown> {
  return router.state.matches.at(-1)?.search as Record<string, unknown>;
}

describe('the router of a team’s space (S39a)', () => {
  const cuba = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';

  it('has every page under the team’s path, at the root and under a base path, and its links stay there', async () => {
    for (const base of ['/', '/frus-explorer/']) {
      const team = spacePath(cuba, base);
      const router = await routerAt(`${team}doc/frus1961-63v06/d1?rail=notes`, team);
      expect(router.state.matches.at(-1)?.routeId).toBe('/doc/$volumeId/$documentId');
      expect(router.buildLocation({ to: '/search', search: { keywords: 'cuba' } }).href).toBe(`${team}search?keywords=cuba`);
      await router.navigate({ to: '/settings' });
      expect(router.history.location.href).toBe(`${team}settings/tags`);
      // The team's address alone opens the app's first page, as the root does, with its last slash or without.
      for (const address of [team, team.slice(0, -1)]) {
        expect((await routerAt(address, team)).history.location.href, address).toBe(`${team}browse`);
      }
    }
  });
});

describe('the router', () => {
  it('replaces every raw search field with its checked value', async () => {
    const router = await routerAt('/search?keywords=treaty&limit=20&offset=-5&dateRangeEarliest=&documentType=all');
    const search = searchOf(router);
    expect(search.keywords).toBe('treaty');
    for (const field of ['limit', 'offset', 'dateRangeEarliest', 'documentType']) expect(search[field], field).toBeUndefined();
  });

  it('pages from a URL written with the default page size', async () => {
    const router = await routerAt('/search?keywords=treaty&limit=20');
    await router.navigate({ to: '/search', search: (previous) => ({ ...previous, offset: 20 }) });
    expect(router.state.location.searchStr).toBe('?keywords=treaty&offset=20');
  });

  it('opens the rail only for a known value, and lands only on a note’s id', async () => {
    const router = await routerAt('/doc/frus1961-63v06/d1?rail=other&note=javascript:alert(1)');
    expect(searchOf(router).rail).toBeUndefined();
    expect(searchOf(router).note).toBeUndefined();
    const landing = await routerAt('/doc/frus1961-63v06/d16?note=fnote-x-d16fn2');
    expect(searchOf(landing).note).toBe('fnote-x-d16fn2');
  });

  it('opens the Research page with a category it names, All Notes with checked filters, and Settings at its first pane', async () => {
    const research = await routerAt('/research');
    expect(research.state.matches.at(-1)?.routeId).toBe('/research');
    expect(searchOf(research).group).toBeUndefined();
    const tag = '5E17F000-0000-4000-8000-0000000000A1';
    expect(searchOf(await routerAt(`/research?group=tag.${tag}`)).group).toBe(`tag.${tag}`);
    expect(searchOf(await routerAt('/research?group=highlightColor.pink')).group).toBe('highlightColor.pink');
    for (const unknown of ['tag.Berlin', 'highlightColor.red', 'notes', 'history', 'collection.']) {
      expect(searchOf(await routerAt(`/research?group=${unknown}`)).group, unknown).toBeUndefined();
    }
    const notes = await routerAt('/research/notes?project=unfiled&tag=&q=Berlin');
    expect(searchOf(notes)).toMatchObject({ project: 'unfiled', tag: undefined, q: 'Berlin' });
    expect((await routerAt('/settings')).state.location.pathname).toBe('/settings/tags');
    expect((await routerAt('/settings/data')).state.matches.at(-1)?.routeId).toBe('/settings/data');
  });

  it('starts at Browse, whose catalogue keeps its checked fields', async () => {
    const start = await routerAt('/');
    expect(start.state.location.pathname).toBe('/browse');
    const browse = await routerAt('/browse?q=Kennedy&indexed=maybe');
    expect(searchOf(browse)).toMatchObject({ q: 'Kennedy', indexed: undefined, subseries: undefined });
  });

  it('reads and writes its routes under the base path', async () => {
    const start = await routerAt('/frus-explorer/', '/frus-explorer/');
    expect(start.state.location.pathname).toBe('/browse');
    expect(start.history.location.pathname).toBe('/frus-explorer/browse');
    const reader = await routerAt('/frus-explorer/doc/frus1961-63v06/d16?note=fnote-x-d16fn2', '/frus-explorer/');
    expect(reader.state.matches.at(-1)?.params).toEqual({ volumeId: 'frus1961-63v06', documentId: 'd16' });
    expect(searchOf(reader).note).toBe('fnote-x-d16fn2');
    await reader.navigate({ to: '/search', search: { keywords: 'treaty' } });
    expect(reader.history.location.pathname + reader.history.location.search).toBe('/frus-explorer/search?keywords=treaty');
  });
});
