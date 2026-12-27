// Search in a team's space (PLAN's S42a): the question before one of the team's saved searches is deleted says that it goes for
// everyone in the team, and names the smart collection of the team's that it supplies. A viewer runs the team's saved searches,
// with nothing to rename or delete one by (S39c). This file's page is in the team's space from the first, as
// shell/TeamSpace.test.tsx's is.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, expect, it, vi } from 'vitest';
import type { CollectionListItem } from '../api/collections';
import type { SavedSearch } from '../api/searchSets';
import type { Me } from '../api/types';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { coverage, ready, renderAt, sortChoices, stubServer } from '../test/renderRoute';

const cuba = vi.hoisted(() => {
  const id = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
  window.history.replaceState(null, '', `/teams/${id}/search`);
  return id;
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  window.localStorage.clear();
  window.sessionStorage.clear();
});

const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
const space = `/api/v1/spaces/${cuba}`;
const blockade: SavedSearch = { id: 'S1', name: 'Blockade', queryText: 'blockade', search: { keywords: ['blockade'] }, notRecalled: [] };

/** What the server answers someone who has `role` in the team. */
const answersTo = (role: 'viewer' | 'editor') => ({
  '/readyz': ready,
  '/api/v1/auth/session': { auth: 'local', signedIn: true },
  '/api/v1/me': eli,
  '/api/v1/me/spaces': { spaces: [{ id: cuba, name: 'Cuba Desk', kind: 'team', role }] },
  '/api/v1/me/preferences': preferences,
  '/api/v1/search': { total: 0, countBasis: 'exact', limit: 20, offset: 0, retainedLimit: 7500, sort: 'relevance', sortChoices, coverage, items: [] },
  [`${space}/tags`]: { total: 0, items: [] },
});

it('asks before a team’s saved search is deleted for everyone in the team, naming the team’s smart collection it supplies', async () => {
  let items = [blockade];
  const linked: CollectionListItem = { id: 'C1', name: 'Quarantine', listName: 'Quarantine', documentCount: 0, countLine: '', isSmart: true, savedSearchId: 'S1', projectIds: [] };
  const fetch = stubServer({
    ...answersTo('editor'),
    [`${space}/saved-searches`]: () => ({ total: items.length, items }),
    [`${space}/collections`]: { total: 1, items: [linked] },
    [`DELETE ${space}/saved-searches/S1`]: () => {
      items = [];
      return null;
    },
  });
  renderAt('/search?keywords=blockade', { askSession: true });
  await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
  const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
  await userEvent.click(await sheet.findByRole('button', { name: 'Delete Blockade' }));
  const question = await screen.findByRole('alertdialog', { name: 'Delete “Blockade”?' });
  await waitFor(() =>
    expect(document.getElementById(question.getAttribute('aria-describedby')!)?.textContent).toBe(
      'The saved search is deleted for everyone in the team. The documents it finds are not. ' +
        'This search supplies the documents for the smart collection “Quarantine,” which will have none without it.',
    ),
  );
  await userEvent.click(within(question).getByRole('button', { name: 'Delete' }));
  expect(await sheet.findByRole('heading', { name: 'No Saved Searches' })).toBeTruthy();
  expect(fetch.mock.calls.filter(([, init]) => init?.method === 'DELETE').map(([url]) => new URL(url, 'http://localhost').pathname)).toEqual([
    `${space}/saved-searches/S1`,
  ]);
});

it('lists a team’s saved searches to a viewer, who can run or copy one and has nothing to rename or delete it by (S39c)', async () => {
  const fetch = stubServer({ ...answersTo('viewer'), [`${space}/saved-searches`]: { total: 1, items: [blockade] } });
  renderAt('/search', { askSession: true });
  await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
  const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
  const row = await sheet.findByRole('button', { name: /^Blockade/ });
  expect(sheet.getAllByRole('button')).toEqual([row, sheet.getByRole('button', { name: 'Copy Blockade' }), sheet.getByRole('button', { name: 'Done' })]);
  // The team's collections are read for the question before a deletion, which a viewer is never asked.
  expect(fetch.mock.calls.map(([url]) => new URL(url, 'http://localhost').pathname)).not.toContain(`${space}/collections`);
});

it('says what appears among a team’s saved searches, not how to save one, to a viewer of a team that has none (S39c)', async () => {
  stubServer({ ...answersTo('viewer'), [`${space}/saved-searches`]: { total: 0, items: [] } });
  renderAt('/search', { askSession: true });
  await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
  const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
  const heading = await sheet.findByRole('heading', { name: 'No Saved Searches' });
  expect(heading.parentElement?.querySelector('p')?.textContent).toBe('Searches the team saves appear here.');
});
