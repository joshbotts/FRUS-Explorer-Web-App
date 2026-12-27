import { afterEach, describe, expect, it, vi } from 'vitest';
import { basePath, basePathOf, pageSpace, personal, request, servedPath, spaceAt, spaceHeaders, spaceKey, spacePath } from './base';

const cuba = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';

/** A page with a `<base>` at `href`, or none. A page made here has no address, so `href` is absolute. */
function page(href?: string): Document {
  const made = document.implementation.createHTMLDocument('FRUS Explorer for Teams');
  if (href !== undefined) {
    const base = made.createElement('base');
    base.setAttribute('href', href);
    made.head.append(base);
  }
  return made;
}

describe('the base path', () => {
  it('is the path of the <base> the server writes, and the root without one', () => {
    expect(basePathOf(page())).toBe('/');
    expect(basePathOf(page('http://localhost:8080/'))).toBe('/');
    expect(basePathOf(page('https://example.org/frus-explorer/'))).toBe('/frus-explorer/');
    expect(basePathOf(page('https://example.org/a/b/'))).toBe('/a/b/');
    // The unit tests' own page has none.
    expect(basePath).toBe('/');
  });

  it('puts a path at the server’s root under it', () => {
    expect(servedPath('/api/v1/volumes')).toBe('/api/v1/volumes');
    expect(servedPath('/readyz', '/')).toBe('/readyz');
    expect(servedPath('/api/v1/volumes/frus1961-63v06/documents/d1/html', '/frus-explorer/')).toBe(
      '/frus-explorer/api/v1/volumes/frus1961-63v06/documents/d1/html',
    );
    expect(servedPath('/readyz', '/frus-explorer/')).toBe('/frus-explorer/readyz');
  });
});

describe('the space a page stands in (S39a)', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('is the team its address names, under the base path, and one’s own at every other', () => {
    expect(spaceAt(`/teams/${cuba}/browse`, '/')).toBe(cuba);
    expect(spaceAt(`/teams/${cuba}`, '/')).toBe(cuba);
    expect(spaceAt(`/frus-explorer/teams/${cuba}/doc/frus1961-63v06/d1`, '/frus-explorer/')).toBe(cuba);
    for (const [path, base] of [
      ['/browse', '/'],
      ['/', '/'],
      // A team's address at the root is none of an app served under a path, and the other way about.
      [`/teams/${cuba}/browse`, '/frus-explorer/'],
      [`/frus-explorer/teams/${cuba}/browse`, '/'],
      // No team has any of these for its id, so each is one's own space, where the router finds no such page.
      ['/teams/', '/'],
      ['/teams/cuba-desk/browse', '/'],
      [`/teams/${cuba}x/browse`, '/'],
      ['/teams/team-/browse', '/'],
      [`/teams/${encodeURIComponent('team-../../admin')}/browse`, '/'],
      [`/browse/teams/${cuba}/`, '/'],
    ] as const) {
      expect(spaceAt(path, base), `${path} under ${base}`).toBeNull();
    }
    // The unit tests' own page is in one's own.
    expect(pageSpace).toBeNull();
  });

  it('has its pages at the team’s path, and one’s own where they have always been', () => {
    expect(spacePath(null, '/')).toBe('/');
    expect(spacePath(null, '/frus-explorer/')).toBe('/frus-explorer/');
    expect(spacePath(cuba, '/')).toBe(`/teams/${cuba}/`);
    expect(spacePath(cuba, '/frus-explorer/')).toBe(`/frus-explorer/teams/${cuba}/`);
    for (const base of ['/', '/frus-explorer/']) expect(spaceAt(`${spacePath(cuba, base)}search`, base)).toBe(cuba);
  });

  it('asks the team for what is the space’s, and /me for what is the person’s own, wherever they stand', () => {
    const own = (path: string) => servedPath(path, '/', null);
    const team = (path: string) => servedPath(path, '/', cuba);
    for (const path of [
      '/api/v1/me/tags',
      '/api/v1/me/volumes/frus1961-63v06/documents/d1/notes?limit=20',
      '/api/v1/me/collections/me/entries',
      '/api/v1/me/history/documents',
      '/api/v1/me/export',
      '/api/v1/me/active-project',
    ]) {
      expect(own(path)).toBe(path);
      expect(team(path)).toBe(path.replace('/api/v1/me/', `/api/v1/spaces/${cuba}/`));
      expect(servedPath(path, '/frus-explorer/', cuba)).toBe(`/frus-explorer${team(path)}`);
    }
    // Each path the census says is the person's, with an id in the place of its name.
    expect(personal.length).toBeGreaterThan(15);
    for (const path of personal) {
      const filled = `/api/v1/me${path.replace(/\{[^}]+\}/g, 'B4E8E0E2-2B0E-4F61-8B0A-0C1B6D3F9A11')}`;
      for (const asked of [filled, `${filled}?limit=2`]) expect(team(asked), asked).toBe(asked);
    }
    // And whatever no space has: the series, the server's own, and an address that only begins as the person's does.
    for (const path of ['/readyz', '/api/v1/volumes', '/api/v1/search?keywords=me', '/api/v1/spaces', '/api/v1/admin/teams', '/api/v1/mean']) {
      expect(team(path)).toBe(path);
    }
  });

  it('is named to a public route in a team’s, and never in one’s own, nor to a route with a check of its own', () => {
    for (const path of ['/api/v1/search?keywords=cuba', '/api/v1/volumes', '/api/v1/semantic/map/scope', '/api/v1/mean']) {
      expect(spaceHeaders(path, cuba)).toEqual({ 'X-FRUS-Space': cuba });
      expect(spaceHeaders(path, null)).toEqual({});
    }
    for (const path of ['/readyz', '/api/v1/me', '/api/v1/me/tags', '/api/v1/spaces', '/api/v1/admin/status', '/api/v1/auth/session', '/api/v1/nara?x=1']) {
      expect(spaceHeaders(path, cuba), path).toEqual({});
    }
  });

  it('keeps what the browser keeps for each space under a key of its own', () => {
    expect(spaceKey('frus.lookup', null)).toBe('frus.lookup');
    expect(spaceKey('frus.lookup', cuba)).toBe(`frus.lookup.${cuba}`);
  });

  it('sends a request from one’s own space as it was always sent', async () => {
    const fetch = vi.fn(async () => new Response('{}'));
    vi.stubGlobal('fetch', fetch);
    const init = { headers: { Accept: 'application/json' } };
    await request('/api/v1/me/tags', init);
    await request('/api/v1/search?keywords=cuba', init);
    expect(fetch.mock.calls).toEqual([
      ['/api/v1/me/tags', init],
      ['/api/v1/search?keywords=cuba', init],
    ]);
  });
});
