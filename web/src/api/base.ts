// The path the server serves the app under (SPEC, FRUS_PUBLIC_URL): `/`, or one such as
// `/frus-explorer/`. The build names its files by relative paths, and the server writes the path
// into the page's <base>, so one build serves at the root or under a path; the router, the API's
// requests and the reader's frame take it from there.
//
// And the space a page stands in (PLAN's S39a; SPEC, Teams): one's own, at the addresses the app has always had, or
// a team's, under /teams/<id>/. Each request takes its space from here, and from nowhere else: the screens and the
// calls under api/ name /api/v1/me for the space's records, as they did before there were teams, and `servedPath` sends
// each to the team's routes from a team's page; and a public route is told the team by a header (`spaceHeaders`). Once the page
// has said that the team is its reader's no longer, nothing more is asked of it (`shell/closed.ts`). And each request says whose
// page it comes from, where people sign in (`readerHeaders`).
import { spaceIsClosed } from '../shell/closed';
import { noteAsked, readerHeaders } from './reader';

/** The path of the page's `<base href>`, ending in a slash, or `/` when the page has none, as in unit tests. */
export function basePathOf(page: Document): string {
  if (!page.querySelector('base[href]')) return '/';
  return new URL('./', page.baseURI).pathname;
}

export const basePath = typeof document === 'undefined' ? '/' : basePathOf(document);

// ─── The space a page stands in ─────────────────────────────────────────────

/** A team's id, as the server makes one (`SpaceIDs`): `team-` and a UUID in lower case. */
const teamId = /^team-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

/** The team whose pages are at `pathname`, or null for any other address, which is one's own space's. */
export function spaceAt(pathname: string, base: string = basePath): string | null {
  const teams = `${base}teams/`;
  if (!pathname.startsWith(teams)) return null;
  const id = pathname.slice(teams.length).split('/', 1)[0]!;
  return teamId.test(id) ? id : null;
}

/**
 * The team this page stands in, or null for one's own space, read once, from the address it was loaded at. A page stands
 * in one space for as long as it lives, and another space is another page, which the browser loads (`shell/leaving.ts`):
 * so nothing a page holds, an answer, a change waiting its turn or words not yet saved, is ever another space's.
 */
export const pageSpace: string | null = typeof window === 'undefined' ? null : spaceAt(window.location.pathname);

/** The path a space's pages are under, ending in a slash: `space`'s, a team's, or for null one's own. */
export function spacePath(space: string | null, base: string = basePath): string {
  return space === null ? base : `${base}teams/${space}/`;
}

/**
 * The name `key` is kept under in the browser's storage, for what is one space's: as it always was in one's own, and a
 * team's own name in a team's, since every space's pages share the storage.
 */
export function spaceKey(key: string, space: string | null = pageSpace): string {
  return space === null ? key : `${key}.${space}`;
}

// ─── The space of a request ─────────────────────────────────────────────────

const ownRoot = '/api/v1/me';

/**
 * What is a person's own wherever they work, by its path under /api/v1/me, which a team's page asks for there too. Every
 * other path is the space's, so that one missing here is asked of the team, which refuses it, and never quietly read from
 * one's own. The server's census has the same list (`SpaceCensus.person`), and SpaceCheckTests holds the two together.
 */
export const personal = [
  '',
  '/history',
  '/history/appendix',
  '/history/documents/{entryId}',
  '/history/exports/{entryId}',
  '/history/searches/{entryId}',
  '/history/sessions',
  '/inbox',
  '/inbox/{itemId}',
  '/inbox/{itemId}/keep',
  '/people/corrections',
  '/people/corrections/{correctionId}',
  '/people/merges',
  '/people/separations',
  '/preferences',
  '/preferences/hidden-words',
  '/preferences/word-cloud-sample',
  '/secrets',
  '/secrets/{name}',
  '/semantic-feedback',
  '/semantic-feedback/file',
  '/spaces',
  '/teammates',
  '/volumes/{volumeId}/documents/{documentId}/classification',
  '/volumes/{volumeId}/documents/{documentId}/team-notes',
] as const;
const personalPath = new RegExp(`^(?:${personal.map((path) => path.replace(/\{\w+\}/g, '[^/]+')).join('|')})$`);

/** `path`, a path at the server's root, as a page in `space` asks for it: a record of the space's, from the space's routes. */
function pathIn(space: string | null, path: string): string {
  if (space === null || !path.startsWith(ownRoot)) return path;
  const under = path.slice(ownRoot.length);
  if (!/^[/?]/.test(under) || personalPath.test(under.split('?', 1)[0]!)) return path;
  return `/api/v1/spaces/${space}${under}`;
}

/** `path`, a path at the server's root such as `/api/v1/volumes`, under the base path and in the page's space. */
export function servedPath(path: string, base: string = basePath, space: string | null = pageSpace): string {
  return base + pathIn(space, path).replace(/^\/+/, '');
}

/** The header a public route that reads its reader's own words takes the team from (`SpaceGuard.header`). */
export const spaceHeader = 'X-FRUS-Space';

/** The routes that take no space from the header: a space's, whose path names it, and those that read no space's records. */
const headerless = /^\/api\/v1\/(?:me|spaces|admin|auth|nara)(?:[/?]|$)/;

/**
 * What a request to `path` says of the space it is made in: from a team's page, the team, to every public route of the
 * API, those that read only the corpus among them, which pass it over, so that a route that comes to read its reader's
 * words is never asked for one's own there. In one's own space, nothing.
 */
export function spaceHeaders(path: string, space: string | null = pageSpace): Record<string, string> {
  return space !== null && path.startsWith('/api/v1/') && !headerless.test(path) ? { [spaceHeader]: space } : {};
}

/** What the server would answer of a team that isn't its reader's, for a page that knows it (`SpaceGuard.notFound`). */
function noSuchSpace(path: string): Response {
  const problem = { type: 'about:blank', title: 'Not Found', status: 404, detail: 'You are in this team no longer.', instance: path, code: 'SPACE_NOT_FOUND' };
  return new Response(JSON.stringify(problem), { status: 404, headers: { 'Content-Type': 'application/problem+json' } });
}

type Init = RequestInit & { headers?: Record<string, string> };

/**
 * A request to `path`, a path at the server's root with its query, in the page's space and from its reader's page: every request
 * the app makes goes through here (eslint.config.js holds it), so that none forgets the space, asks a team that has gone, or acts
 * for whoever has signed in since. In one's own space, with no sign-in, it is `fetch` as it was.
 */
export function request(path: string, init: Init = {}): Promise<Response> {
  return sent(path, init, { ...spaceHeaders(path), ...readerHeaders(path) });
}

/** The same, naming no reader, for what is asked of whoever is signed in now, which is who they are. */
export function requestAsWhoever(path: string, init: Init = {}): Promise<Response> {
  return sent(path, init, spaceHeaders(path));
}

function sent(path: string, init: Init, headers: Record<string, string>): Promise<Response> {
  const url = servedPath(path);
  if (spaceIsClosed() && (spaceHeader in headers || url.includes(`/spaces/${pageSpace}`))) return Promise.resolve(noSuchSpace(path));
  const doubts = noteAsked(path);
  const answer = Object.keys(headers).length === 0 ? fetch(url, init) : fetch(url, { ...init, headers: { ...init.headers, ...headers } });
  // Before whoever asked is told of it.
  return answer.then(
    async (given) => {
      if (!(await isTheirs(given, init.headers?.Accept === 'application/json'))) doubts();
      return given;
    },
    (error: unknown) => {
      if (!(error instanceof DOMException && error.name === 'AbortError')) doubts();
      throw error;
    },
  );
}

/**
 * Whether `answer` is what the server gives the page's reader, or anyone, as it does what is in the volumes: and not a refusal to whoever
 * is there, who may be someone else or no one (`ApiError.from`), but for one because of their role in the team, which it looks at once it
 * knows that they are the reader; nor that it can't answer, nor what a proxy answers in its place, as a page to sign in on, or the way to
 * one, where `json` was asked for, or a file, which says that it is one.
 */
async function isTheirs(answer: Response, json: boolean): Promise<boolean> {
  if (answer.redirected || answer.status >= 500) return false;
  const type = answer.headers.get('Content-Type') ?? '';
  const refuses = type.startsWith('application/problem+json');
  if (answer.status === 403) {
    const problem = refuses ? ((await answer.clone().json().catch(() => null)) as { code?: string } | null) : null;
    return problem?.code === 'ROLE_REQUIRED';
  }
  if (!answer.ok) return refuses;
  return !json || answer.status === 204 || type.includes('json') || answer.headers.has('Content-Disposition');
}
