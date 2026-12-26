// Administration ▸ Library's Keeping Current and After an Update (PLAN's S21f): Check for Corrections lists the
// volumes that differ from their published copies, a side-loaded copy said, and Update downloads one, or all; After an
// Update gives the kit's tallies, each count agreeing with its words, and an Import server's comparison with its TEI
// folder.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { AdminLibrary } from '../api/library';
import type { AdminUpdates, Corrections } from '../api/reviews';
import { copy } from '../copy';
import { me } from '../test/notes';
import { ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const library = (fields: Partial<AdminLibrary> = {}): AdminLibrary => ({
  mode: 'standalone',
  offline: false,
  downloads: true,
  source: 'github',
  counts: { indexed: 2 },
  indexing: { active: false },
  removing: [],
  volumes: [
    { volumeId: 'frus1894Nicaragua', title: 'Nicaragua', titleMatchText: 'Nicaragua', subseries: '1894', catalogueBytes: 1, status: 'indexed', downloaded: true, indexed: true, sideloaded: false, catalogued: true },
    { volumeId: 'frus1961-63v06', title: 'Kennedy-Khrushchev', titleMatchText: 'Kennedy-Khrushchev', subseries: '1961-63', catalogueBytes: 1, status: 'indexed', downloaded: true, indexed: true, sideloaded: true, catalogued: true },
  ],
  ...fields,
});

const corrections: Corrections = {
  checkedAt: '2026-11-13T12:00:00.000Z',
  volumes: [
    { volumeId: 'frus1894Nicaragua', title: 'Nicaragua', sideloaded: false, indexed: true },
    { volumeId: 'frus1961-63v06', title: 'Kennedy-Khrushchev', sideloaded: true, indexed: true },
  ],
};

const updates: AdminUpdates = {
  mode: 'standalone',
  totals: { changedDocuments: 3, volumes: 1, annotatedDocuments: 1 },
  volumes: [{ volumeId: 'frus1894Nicaragua', title: 'Nicaragua', changedDocuments: 3, annotatedDocuments: 1, body: 1, apparatus: 0, vanished: 0 }],
};

const sent = (fetch: ReturnType<typeof stubServer>, method: string, path: string) =>
  fetch.mock.calls.filter(([url, init]) => init?.method === method && String(url).endsWith(path)).map(([, init]) => init?.body);

describe('Administration ▸ Library’s corrections', () => {
  it('checks for corrections and updates one volume, then the other with Update All', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/admin/library': library(),
      '/api/v1/admin/library/updates': updates,
      'POST /api/v1/admin/library/corrections': corrections,
      'POST /api/v1/admin/library/downloads': { id: 'J1', kind: 'libraryDownload', subject: 'frus1894Nicaragua', state: 'queued', queuedAt: '2026-11-13T12:00:00.000Z', cancellable: true },
    });
    renderAt('/admin/library');
    const section = await screen.findByRole('region', { name: 'Keeping Current' });
    await userEvent.click(within(section).getByRole('button', { name: 'Check for Corrections' }));
    expect(await within(section).findByText('2 downloaded volumes differ from their published copies.')).toBeTruthy();
    expect(within(section).getByText(/An admin added this copy from a file\. Update replaces it with the published volume\./)).toBeTruthy();
    await userEvent.click(within(section).getByRole('button', { name: 'Update frus1894Nicaragua' }));
    await waitFor(() => expect(sent(fetch, 'POST', '/api/v1/admin/library/downloads')).toEqual(['{"volumeIds":["frus1894Nicaragua"]}']));
    expect(await within(section).findByText('The update of frus1894Nicaragua is queued as a job, which Jobs follows: its indexing follows it.')).toBeTruthy();
    expect(within(section).queryByRole('button', { name: 'Update frus1894Nicaragua' })).toBeNull();
    // After an Update: the kit's tallies, of everyone's research.
    const after = screen.getByRole('region', { name: 'After an Update' });
    expect(await within(after).findByText('3 documents changed in 1 updated volume. 1 of them carries research on this server.')).toBeTruthy();
    expect(within(after).getByText('1 of 3 changed documents carries research · 1 with changed text')).toBeTruthy();
  });

  it('says that every downloaded volume matches its published copy, and that no change waits', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/admin/library': library(),
      '/api/v1/admin/library/updates': { mode: 'standalone', totals: { changedDocuments: 0, volumes: 0, annotatedDocuments: 0 }, volumes: [] },
      'POST /api/v1/admin/library/corrections': { ...corrections, volumes: [] },
    });
    renderAt('/admin/library');
    const section = await screen.findByRole('region', { name: 'Keeping Current' });
    const check = within(section).getByRole('button', { name: 'Check for Corrections' });
    expect(document.getElementById(check.getAttribute('aria-describedby')!)?.textContent).toBe(
      'Compares this server’s volumes with the published copies, and lists any that differ',
    );
    await userEvent.click(check);
    expect(await within(section).findByText('All downloaded volumes are up to date')).toBeTruthy();
    expect(within(section).getByText('This server’s volumes in its catalog match their published copies.')).toBeTruthy();
    const after = screen.getByRole('region', { name: 'After an Update' });
    expect(await within(after).findByText('There are no changes from volume updates to review.')).toBeTruthy();
  });

  it.each([
    [1, 0, 1, '1 document changed in 1 updated volume. It doesn’t carry research on this server.', '1 changed document, with no research on it'],
    [1, 1, 1, '1 document changed in 1 updated volume. It carries research on this server.', '1 of 1 changed document carries research'],
    [1_200, 0, 2, '1,200 documents changed in 2 updated volumes. None of them carry research on this server.', '1,200 changed documents, with no research on them'],
    [1_200, 1_100, 2, '1,200 documents changed in 2 updated volumes. 1,100 of them carry research on this server.', '1,100 of 1,200 changed documents carry research'],
  ])('counts %i changed documents, %i of them with research, in words that agree', async (changed, annotated, volumes, totals, row) => {
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/admin/library': library(),
      '/api/v1/admin/library/updates': {
        mode: 'standalone',
        totals: { changedDocuments: changed, volumes, annotatedDocuments: annotated },
        volumes: [{ volumeId: 'frus1894Nicaragua', title: 'Nicaragua', changedDocuments: changed, annotatedDocuments: annotated, body: 0, apparatus: 0, vanished: 0 }],
      },
    });
    renderAt('/admin/library');
    const after = await screen.findByRole('region', { name: 'After an Update' });
    expect(await within(after).findByText(totals)).toBeTruthy();
    expect(within(after).getByText(row)).toBeTruthy();
  });

  it('gives an Import server’s comparison with its TEI folder', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/admin/library': library({ mode: 'import', downloads: false, unavailable: 'An Import server reads the TEI folder.' }),
      '/api/v1/admin/library/updates': {
        ...updates,
        mode: 'import',
        teiCheck: {
          running: false,
          waiting: false,
          recheck: false,
          done: 3,
          total: 3,
          checked: 3,
          changed: ['frus1894Nicaragua'],
          unchecked: [{ volumeId: 'frus1964-68v01', reason: 'Its file is not in the TEI folder.' }],
        },
      },
    });
    renderAt('/admin/library');
    const after = await screen.findByRole('region', { name: 'After an Update' });
    expect(await within(after).findByText('1 of the 3 volumes compared have a document whose TEI changed after the export was indexed.')).toBeTruthy();
    expect(within(after).getByText('frus1964-68v01: Its file is not in the TEI folder.')).toBeTruthy();
    // An Import server downloads nothing, so it offers no check.
    expect(screen.queryByRole('region', { name: 'Keeping Current' })).toBeNull();
  });

  it('says how far an Import server’s comparison has come, while it waits for the jobs it gave way to, and of a re-check', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/admin/library': library({ mode: 'import', downloads: false, unavailable: 'An Import server reads the TEI folder.' }),
      '/api/v1/admin/library/updates': {
        ...updates,
        mode: 'import',
        teiCheck: { running: true, waiting: true, recheck: false, done: 12, total: 553 },
      },
    });
    renderAt('/admin/library');
    const after = await screen.findByRole('region', { name: 'After an Update' });
    expect(
      await within(after).findByText('Comparing the index with the TEI folder: 12 of 553 volumes, going on once the jobs waiting have run.'),
    ).toBeTruthy();
    expect(
      copy.admin.library.teiCheckRunning(0, 1, 'frus1894Nicaragua', false, true),
    ).toBe('Comparing the volumes whose TEI file changed since the last comparison: 0 of 1 volumes, now frus1894Nicaragua.');
  });
});
