// Search in a team's space (PLAN's S42a): the question before one of the team's saved searches is deleted says that it goes for
// everyone in the team, and names the smart collection of the team's that it supplies. This file's page is in the team's space
// from the first, as shell/TeamSpace.test.tsx's is.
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

it('asks before a team’s saved search is deleted for everyone in the team, naming the team’s smart collection it supplies', async () => {
  let items: SavedSearch[] = [{ id: 'S1', name: 'Blockade', queryText: 'blockade', search: { keywords: ['blockade'] }, notRecalled: [] }];
  const linked: CollectionListItem = { id: 'C1', name: 'Quarantine', listName: 'Quarantine', documentCount: 0, countLine: '', isSmart: true, savedSearchId: 'S1', projectIds: [] };
  const fetch = stubServer({
    '/readyz': ready,
    '/api/v1/auth/session': { auth: 'local', signedIn: true },
    '/api/v1/me': eli,
    '/api/v1/me/spaces': { spaces: [{ id: cuba, name: 'Cuba Desk', kind: 'team', role: 'editor' }] },
    '/api/v1/me/preferences': preferences,
    '/api/v1/search': { total: 0, countBasis: 'exact', limit: 20, offset: 0, retainedLimit: 7500, sort: 'relevance', sortChoices, coverage, items: [] },
    [`${space}/tags`]: { total: 0, items: [] },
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
