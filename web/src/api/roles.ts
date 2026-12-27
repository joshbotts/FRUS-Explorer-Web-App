// What a member of a team may ask of the team's space, by their role there (PLAN's S39c; SPEC, Teams): a viewer reads, an
// editor also adds, changes and deletes, and a manager also runs the team. The server holds each of its routes to a role
// (`SpaceCensus`), and a screen offers a reader only what theirs lets them do. A function of api/ that changes the space's
// research takes an `EditorClient`, and one that runs the team a `ManagerClient`, which a screen has from `useEditorClient` and
// `useManagerClient` (shell/role.ts) where the reader may, and has not where they may not: so a change sent without asking
// doesn't compile. A control that only opens something would, and has to be drawn by the same answer. What anyone may send,
// whatever their role, is listed by its path, and `change` sends nothing else with a plain client. SpaceCheckTests holds the two
// lists below to the census, both ways, so a new route is in one of them or an editor's.
import type { QueryClient } from '@tanstack/react-query';
import type { personal } from './base';

/** The changes, by the census's method and path under the space, that a viewer may send too: what is their own to keep, a file, and a copy, which goes elsewhere. */
export const viewersChanges = [
  'PUT /active-project',
  'POST /add-documents/citations',
  'POST /collections/{collectionId}/export',
  'POST /collections/{collectionId}/zotero',
  'POST /copies',
  'POST /history/documents',
  'POST /history/searches',
  'POST /leave',
  'POST /saved-searches/{searchId}/freshness',
  'POST /saved-searches/{searchId}/run',
  'POST /sent-copies',
  'POST /volumes/{volumeId}/documents/{documentId}/zotero',
  'POST /working-corpora/derivation',
] as const;

/** What a team's managers alone may ask, a read or a change. */
export const managersRoutes = [
  'GET /export',
  'GET /export/contents',
  'GET /holdings',
  'POST /holdings/erase',
  'POST /import',
  'GET /import/{importId}',
  'POST /members',
  'DELETE /members/{memberId}',
] as const;

/** A path of the census's, each of its parameters any text. */
type Filled<Path extends string> = Path extends `${infer Before}{${string}}${infer After}` ? `${Before}${string}${Filled<After>}` : Path;
/** The path of a line of the lists above, its method aside. */
type PathOf<Line extends string> = Line extends `${string} ${infer Path}` ? Filled<Path> : never;

/**
 * Where a change goes that is the reader's to send whatever their role in the space: what is their own wherever they work
 * (`personal`), what a viewer may send, and what the server holds to its own roles or to none, an admin's, a search's and an
 * outside catalogue's.
 */
export type AnyonesPath =
  | `/api/v1/me${Filled<(typeof personal)[number]>}${'' | `?${string}`}`
  | `/api/v1/me${PathOf<(typeof viewersChanges)[number]>}`
  | `/api/v1/${'admin' | 'nara' | 'search'}/${string}`
  | `/api/v1/volumes/${string}/lookup`;

declare const may: unique symbol;

/** The query client of a reader who may change the space's research: an editor or a manager of a team, or anyone in their own. */
export type EditorClient = QueryClient & { readonly [may]: 'edit' | 'manage' };

/** The query client of a reader who also runs the team, its manager, or of anyone in their own space. */
export type ManagerClient = QueryClient & { readonly [may]: 'manage' };

const managersPaths = managersRoutes.map((line) => {
  const [method, path] = line.split(' ') as [string, string];
  return { method, path: new RegExp(`^/api/v1/(?:me|spaces/[^/]+)${path.replace(/\{\w+\}/g, '[^/]+')}$`) };
});

/** Whether a team's managers alone may send `method` to `path`, a path at the server's root as `change` is given it. */
export function isManagersAlone(method: string, path: string): boolean {
  const asked = path.split('?', 1)[0]!;
  return managersPaths.some((route) => route.method === method && route.path.test(asked));
}
