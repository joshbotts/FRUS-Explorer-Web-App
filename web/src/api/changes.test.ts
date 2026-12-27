// What waits on the page before it is sent (S39a's follow-up): a change in its turn behind another of the same record's, and what is
// made of a collection once its changes are answered. Someone else may have been at the page by then, and have made it, though its
// reader is back: so it is sent only if no one may have been.
import { QueryClient } from '@tanstack/react-query';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { gate } from '../test/held';
import { eli, sharedBrowser, vida } from '../test/sharedBrowser';
import { everythingAnswered, ifStillTheirs, NeverSent, refusals } from './changes';
import { collectionQuery, exportCollection, renameCollection, snapshotCollection, updateCollection } from './collections';
import { sendCollectionToZotero } from './nara';
import { noteOthersMayHaveBeen, noteWhoIsThere } from './reader';
import { updateProject } from './research';
import type { ManagerClient } from './roles';
import { meQuery } from './userData';
import { editVisit } from './visits';

const id = 'C0110000-0000-4000-8000-000000000001';
const [collection, project, visit] = [`/api/v1/me/collections/${id}`, `/api/v1/me/projects/${id}`, `/api/v1/me/visits/${id}`];
const held = { id, name: 'Berlin', includeFootnotes: true, projectIds: [], entries: [], documents: [], deliverables: {}, version: { number: 1 } };

afterEach(() => {
  vi.unstubAllGlobals();
  window.sessionStorage.clear();
});

type Sends = (client: ManagerClient) => Promise<unknown>;
const waits: [what: string, first: Sends, then: Sends, path: string][] = [
  ['a project’s change', (client) => updateProject(client, id, { name: 'First' }), (client) => updateProject(client, id, { name: 'Then' }), `PATCH ${project}`],
  ['an Archives Visit’s change', (client) => editVisit(client, id, { name: 'First' }), (client) => editVisit(client, id, { name: 'Then' }), `PATCH ${visit}`],
  ['a collection’s change', (client) => updateCollection(client, id, { name: 'First' }), (client) => updateCollection(client, id, { includeFootnotes: false }), `PATCH ${collection}`],
  ['a collection’s new name', (client) => updateCollection(client, id, { name: 'First' }), (client) => renameCollection(client, id, 'Then'), `POST ${collection}/rename`],
  ['a collection’s snapshot', (client) => updateCollection(client, id, { name: 'First' }), (client) => snapshotCollection(client, id), `POST ${collection}/snapshot`],
  ['a collection’s export', (client) => updateCollection(client, id, { name: 'First' }), (client) => exportCollection(client, id, 'html'), `POST ${collection}/export`],
  ['a collection’s way to Zotero', (client) => updateCollection(client, id, { name: 'First' }), (client) => sendCollectionToZotero(client, id), `POST ${collection}/zotero`],
];

/** Eli's page, with `first` on its way for as long as the gate is shut, and what the server takes, by whose it is. */
async function opened(first: Sends) {
  const { opened, open } = gate();
  const taken: string[] = [];
  const takes = async (url: URL, init?: RequestInit) => {
    taken.push(`${server.at.who!.userId}: ${init!.method} ${url.pathname}`);
    if (taken.length === 1) await opened;
    return held;
  };
  const server = sharedBrowser({
    ...Object.fromEntries([...waits.map(([, , , path]) => path), `PATCH ${collection}`].map((path) => [path, takes])),
    [collection]: held,
  });
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } }) as ManagerClient;
  await client.fetchQuery(meQuery);
  await client.fetchQuery(collectionQuery(id));
  const answered = first(client);
  await vi.waitFor(() => expect(taken).toHaveLength(1));
  return { ...server, client, taken, open, answered };
}

describe.each(waits)('%s, waiting for the change before it', (_what, first, then, path) => {
  it('is sent once that is answered', async () => {
    const { client, taken, open, answered } = await opened(first);
    const made = then(client);
    open();
    await Promise.all([answered, made]);
    expect(taken.slice(1)).toEqual([`eli: ${path}`]);
  });

  it('is never sent if someone else has been at the page meanwhile, though its reader is back', async () => {
    const { at, client, taken, open, answered } = await opened(first);
    at.who = vida;
    noteWhoIsThere('vida');
    const made = then(client);
    at.who = eli;
    noteWhoIsThere('eli');
    const refused = refusals();
    open();
    await answered;
    await expect(made).rejects.toBeInstanceOf(NeverSent);
    expect(taken).toHaveLength(1);
    // The way to another space, and out, waits for it as for any change, and is told that it was refused.
    expect(await everythingAnswered(1_000)).toBe(true);
    expect(refusals()).toBe(refused + 1);
    // What was shown of it at once is shown no more.
    expect((await client.fetchQuery({ ...collectionQuery(id), staleTime: 0 })).includeFootnotes).toBe(true);
  });
});

it('is shown no more on a collection, once it was never sent, over what its later changes are answered with', async () => {
  const { client, open, answered } = await opened((client) => updateCollection(client, id, { name: 'First' }));
  const made = updateCollection(client, id, { includeFootnotes: false });
  const shows = () => client.getQueryData(collectionQuery(id).queryKey)?.includeFootnotes;
  expect(shows()).toBe(false);
  noteOthersMayHaveBeen();
  open();
  await answered;
  await expect(made).rejects.toBeInstanceOf(NeverSent);
  await updateCollection(client, id, { name: 'Then' });
  expect(shows()).toBe(true);
});

it('is sent as long as no one may have come between, whatever is asked in the meantime', async () => {
  const send = vi.fn((name: string) => Promise.resolve(name));
  sharedBrowser({});
  const client = new QueryClient();
  // Made before anyone is known to be reading, as on a page just opened, whose reader made it.
  const sends = ifStillTheirs(send);
  await client.fetchQuery(meQuery);
  noteWhoIsThere('eli');
  expect(await sends('Berlin')).toBe('Berlin');
  noteOthersMayHaveBeen();
  await expect(sends('Potsdam')).rejects.toBeInstanceOf(NeverSent);
  expect(send).toHaveBeenCalledTimes(1);
});
