// What opens what the server has just made, or narrows the search, leaves a reader who has gone to another page where they
// are (PLAN's S36c): the answer comes late, and would take them from what they are reading. What was made is in its list.
import { cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { heldOff } from '../test/access';
import { framesPass, gate } from '../test/held';
import { ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
const made = 'A0000000-0000-4000-8000-000000000001';
const there = 'A0000000-0000-4000-8000-000000000002';
const project = 'A0000000-0000-4000-8000-000000000003';

const collections = {
  total: 1,
  items: [{ id: there, name: 'Wall', listName: 'Wall', documentCount: 1, countLine: '1 document', isSmart: true, projectIds: [] }],
};
const visits = { total: 1, items: [{ id: there, name: 'Berlin', displayName: 'Berlin', documentCount: 0, indexedDocumentCount: 0 }] };
const home = {
  project: { id: project, name: 'Berlin crisis' },
  isActive: true,
  counts: { collections: 0, notes: 2, documentsVisited: 0, searches: 0 },
  coverage: [],
  hasTags: false,
  focusTags: [],
  leads: [],
  recentVisits: [],
  recentNotes: [],
  recentSearches: [],
  isEmpty: false,
};

const press = async (name: string) => {
  const button = await screen.findByRole('button', { name });
  await waitFor(() => expect(heldOff(button)).toBe(false));
  await userEvent.click(button);
};

/** Each press: the page it is made on, what the page reads, the request and its answer. */
const presses = [
  {
    name: 'New Archives Visit',
    at: '/visits',
    reads: { '/api/v1/me/visits': visits },
    request: 'POST /api/v1/me/visits',
    answer: { id: made },
    make: () => press('New Archives Visit'),
  },
  {
    name: 'an Archives Visit’s Duplicate',
    at: '/visits',
    reads: { '/api/v1/me/visits': visits },
    request: `POST /api/v1/me/visits/${there}/duplicate`,
    answer: { id: made },
    make: async () => {
      await press('Actions for Berlin');
      await userEvent.click(screen.getByRole('menuitem', { name: 'Duplicate' }));
    },
  },
  {
    name: 'Project Home’s Plan a Visit',
    at: `/projects/${project}`,
    reads: {
      '/api/v1/me/projects': { total: 1, items: [{ id: project, name: 'Berlin crisis', tally: '2 notes' }], activeProjectId: project },
      [`/api/v1/me/projects/${project}/home`]: home,
      [`/api/v1/me/projects/${project}/visit`]: { planId: null, engagedDocuments: 2 },
    },
    request: `POST /api/v1/me/projects/${project}/visit`,
    answer: { created: true, plan: { id: made } },
    make: () => press('Plan a Visit'),
  },
  {
    name: 'Import Collection…',
    at: '/collections',
    reads: { '/api/v1/me/collections': collections },
    request: 'POST /api/v1/me/collections/import',
    answer: { id: made },
    make: async () => {
      await screen.findByRole('button', { name: 'Import Collection…' });
      const file = new File(['{}'], 'Shared.fruscollection', { type: '' });
      fireEvent.change(document.querySelector('input[type="file"]')!, { target: { files: [file] } });
    },
  },
  {
    name: 'Create Static Snapshot',
    at: '/collections',
    reads: { '/api/v1/me/collections': collections },
    request: `POST /api/v1/me/collections/${there}/snapshot`,
    answer: { id: made },
    make: () => press('Create Static Snapshot: Wall'),
  },
  {
    name: 'New Scope',
    at: '/browse/scopes',
    reads: { '/api/v1/me/volume-scopes': { total: 0, items: [] } },
    request: 'POST /api/v1/me/volume-scopes',
    answer: { id: made, name: '', volumeIds: [], cataloguedCount: 0 },
    make: () => press('New Scope'),
  },
];

describe('an answer that opens what it made', () => {
  it.each(presses)('leaves a reader who has gone to another page there: $name', async ({ at, reads, request, answer, make }) => {
    const asked = gate();
    const coming = gate();
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/projects': { total: 0, items: [] },
      '/api/v1/me/preferences': {},
      ...reads,
      [request]: () => {
        asked.open();
        return coming.opened.then(() => answer);
      },
    });
    const { router } = renderAt(at);
    await make();
    await asked.opened;
    await userEvent.click(within(screen.getByRole('navigation', { name: 'Main' })).getByRole('link', { name: 'Search' }));
    await waitFor(() => expect(router.state.location.pathname).toBe('/search'));
    coming.open();
    await framesPass();
    expect(router.state.location.pathname).toBe('/search');
  });
});
