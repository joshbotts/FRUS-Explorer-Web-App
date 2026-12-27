import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { VolumeScope, WorkingCorpus, WorkingCorpusDetail } from '../api/searchSets';
import type { Volume } from '../api/types';
import { coverage, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { sent } from '../test/notes';
import { typedIn } from '../test/saving';
import { fieldKey } from '../shell/unsaved';
import { corpusCaption } from './CorporaScreen';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
const talksId = '0C6B1D0E-5E2B-4E40-9A43-8E1A5D1E2F01';
const scopeId = '7F1C2A3B-4D5E-4F60-8A71-9B2C3D4E5F02';

function volume(volumeId: string, title: string): Volume {
  return { volumeId, title, displayTitle: title, titleMatchText: title, subseries: '1961–1963', status: 'published', editors: [], indexed: true, teiAvailable: true } as unknown as Volume;
}

const volumes = [volume('frus1961-63v06', 'Kennedy-Khrushchev Exchanges'), volume('frus1961-63v10', 'Cuba, 1961–1962'), volume('frus1894Nicaragua', 'Nicaragua')];

function corpus(fields: Partial<WorkingCorpus> & Pick<WorkingCorpus, 'id' | 'name'>): WorkingCorpus {
  return { documentCount: 2, isMeaningCapture: false, truncationWarns: false, ...fields };
}

function scope(fields: Partial<VolumeScope> & Pick<VolumeScope, 'id' | 'name'>): VolumeScope {
  return { volumeIds: [], cataloguedCount: 0, ...fields };
}

const server = (answers: Record<string, unknown> = {}) =>
  stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/volumes': { total: volumes.length, limit: 1000, offset: 0, items: volumes, coverage },
    '/api/v1/me/working-corpora': { total: 0, items: [] },
    '/api/v1/me/volume-scopes': { total: 0, items: [] },
    ...answers,
  });

/** The method of each request for `path`, in the order they were made. */
const askedFor = (fetch: ReturnType<typeof stubServer>, path: string) =>
  fetch.mock.calls.filter(([url]) => new URL(url, 'http://localhost').pathname === path).map(([, init]) => init?.method ?? 'GET');

describe('Browse’s axes', () => {
  it('names All Volumes, Clusters, Editors’ Annotations, People, Working Corpora and My Scopes on a server that keeps user data, and the first four elsewhere', async () => {
    server();
    renderAt('/browse');
    const axes = await screen.findByRole('navigation', { name: 'Browse by' });
    await waitFor(() => expect(within(axes).getAllByRole('link')).toHaveLength(6));
    expect(within(axes).getAllByRole('link').map((link) => [link.textContent, link.getAttribute('aria-current')])).toEqual([
      ['All Volumes', 'page'],
      ['Clusters', null],
      ['Editors’ Annotations', null],
      ['People', null],
      ['Working Corpora', null],
      ['My Scopes', null],
    ]);
    cleanup();
    server({ '/api/v1/me': { ...me, userData: false } });
    renderAt('/browse');
    await screen.findByRole('link', { name: 'Nicaragua' });
    const shared = screen.getByRole('navigation', { name: 'Browse by' });
    expect(within(shared).getAllByRole('link').map((link) => link.textContent)).toEqual(['All Volumes', 'Clusters', 'Editors’ Annotations', 'People']);
  });
});

describe('Browse’s Working Corpora', () => {
  it('lists the corpora with the Mac’s caption and the kit’s line for a capture cut short, or says there are none', async () => {
    server({
      '/api/v1/me/working-corpora': {
        total: 2,
        items: [
          corpus({ id: talksId, name: 'Talks', sourceDescription: 'Search results (years 1960)', capturedAt: '2026-10-24T12:00:00Z' }),
          corpus({
            id: 'X',
            name: '',
            documentCount: 7500,
            sourceQuery: '"long telegram"',
            quotableSourceQuery: 'long telegram',
            truncationLine: 'Saved 7,500 of 9,000 matches',
            truncationWarns: true,
          }),
        ],
      },
    });
    renderAt('/browse/corpora');
    const rows = within(await screen.findByRole('list', { name: 'Working Corpora' })).getAllByRole('listitem');
    expect(within(rows[0]!).getByRole('link', { name: 'Talks, 2 documents' }).title).toBe('Browse this corpus’s documents, grouped by volume');
    expect(rows[0]!.querySelector('.meta')?.textContent).toBe('2 documents · Search results (years 1960) · Oct 24, 2026');
    expect(within(rows[1]!).getByRole('link').textContent).toBe('Untitled Corpus');
    expect(rows[1]!.querySelectorAll('.meta')[0]?.textContent).toBe('7,500 documents · captured from “long telegram”');
    expect(rows[1]!.querySelector('.meta.warning')?.textContent).toBe('Saved 7,500 of 9,000 matches');
    cleanup();
    server();
    renderAt('/browse/corpora');
    expect(await screen.findByText('No Working Corpora')).toBeTruthy();
  });

  it('names where a corpus came from by its provenance, or else by its words as the kit quotes them', () => {
    expect(corpusCaption(corpus({ id: 'A', name: 'A', documentCount: 1, sourceQuery: 'x', quotableSourceQuery: 'x' }))).toBe('1 document · captured from “x”');
    expect(corpusCaption(corpus({ id: 'A', name: 'A', sourceQuery: 'x', sourceDescription: 'Search results' }))).toBe('2 documents · Search results');
  });

  it('opens a corpus by volume, with its coverage once at the top, the documents of a volume the server lacks named, and deletes it', async () => {
    const detail: WorkingCorpusDetail = {
      corpus: corpus({ id: talksId, name: 'Talks', documentCount: 3, coverage: { indexedCount: 2, totalCount: 3, missingVolumeIds: ['frus1969-76v01'], isComplete: false } }),
      sections: [
        {
          volumeId: 'frus1961-63v06',
          title: 'Kennedy-Khrushchev Exchanges',
          indexed: true,
          documents: [
            { volumeId: 'frus1961-63v06', documentId: 'd1', displayTitle: '1. Telegram', dateISO: '1960-11-09' },
            { volumeId: 'frus1961-63v06', documentId: 'd2', displayTitle: '2. Memorandum' },
          ],
        },
        { volumeId: 'frus1969-76v01', indexed: false, documents: [{ volumeId: 'frus1969-76v01', documentId: 'd5' }] },
      ],
      coverage,
    };
    let deleted = false;
    const fetch = server({
      [`/api/v1/me/working-corpora/${talksId}`]: () => (deleted ? new ProblemAnswer(404, 'CORPUS_NOT_FOUND', 'gone') : detail),
      [`DELETE /api/v1/me/working-corpora/${talksId}`]: () => {
        deleted = true;
        return null;
      },
    });
    const { router } = renderAt(`/browse/corpora/${talksId}`);
    expect(await screen.findByRole('heading', { level: 1, name: 'Talks' })).toBeTruthy();
    expect(screen.getByText('2 of 3 documents indexed on this server').className).toBe('count warning');
    const sections = screen.getAllByRole('region');
    expect(sections.map((section) => section.querySelector('h2')?.textContent)).toEqual(['Kennedy-Khrushchev Exchanges', 'frus1969-76v01']);
    expect(within(sections[0]!).getByRole('link', { name: '1. Telegram' }).getAttribute('href')).toBe('/doc/frus1961-63v06/d1');
    expect(within(sections[1]!).queryByRole('link')).toBeNull();
    expect(sections[1]!.textContent).toContain('frus1969-76v01 · d5Not indexed on this server');

    await userEvent.click(screen.getByRole('button', { name: 'Delete Corpus' }));
    const confirm = await screen.findByRole('alertdialog', { name: 'Delete “Talks”?' });
    expect(
      within(confirm).getByText(
        'The corpus is deleted. Its documents, and searches saved inside it, are not. Any corpora you made from it stay as they are.',
      ),
    ).toBeTruthy();
    expect(document.activeElement).toBe(within(confirm).getByRole('button', { name: 'Cancel' }));
    await userEvent.click(within(confirm).getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(router.state.location.pathname).toBe('/browse/corpora'));
    expect(await screen.findByRole('heading', { level: 1, name: 'Working Corpora' })).toBeTruthy();
    // Its screen asks for it no more on its way out, and a reader who goes back to it is told it is gone (S36c).
    expect(askedFor(fetch, `/api/v1/me/working-corpora/${talksId}`)).toEqual(['GET', 'DELETE']);
    router.history.back();
    expect(await screen.findByRole('heading', { level: 1, name: 'Corpus Unavailable' })).toBeTruthy();
    expect(askedFor(fetch, `/api/v1/me/working-corpora/${talksId}`)).toEqual(['GET', 'DELETE', 'GET']);
  });

  it('renames and deletes a corpus opened by its id in lower case, whose last reading goes with it (S36c)', async () => {
    const address = talksId.toLowerCase();
    let name: string | undefined = 'Talks';
    const fetch = server({
      [`/api/v1/me/working-corpora/${address}`]: () =>
        name === undefined ? new ProblemAnswer(404, 'CORPUS_NOT_FOUND', 'gone') : { corpus: corpus({ id: talksId, name }), sections: [], coverage },
      [`PATCH /api/v1/me/working-corpora/${talksId}`]: (_url: URL, init?: RequestInit) => {
        name = (sent(init).body as { name: string }).name;
        return corpus({ id: talksId, name });
      },
      [`DELETE /api/v1/me/working-corpora/${talksId}`]: () => {
        name = undefined;
        return null;
      },
    });
    const { router } = renderAt(`/browse/corpora/${address}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Rename Corpus' }));
    const field = within(await screen.findByRole('dialog', { name: 'Rename Working Corpus' })).getByRole('textbox');
    await userEvent.clear(field);
    await userEvent.type(field, 'Berlin talks{Enter}');
    expect(await screen.findByRole('heading', { level: 1, name: 'Berlin talks' })).toBeTruthy();
    await userEvent.click(screen.getByRole('button', { name: 'Delete Corpus' }));
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete “Berlin talks”?' })).getByRole('button', { name: 'Delete' }));
    expect(await screen.findByRole('heading', { level: 1, name: 'Working Corpora' })).toBeTruthy();
    expect(askedFor(fetch, `/api/v1/me/working-corpora/${address}`)).toEqual(['GET', 'GET']);
    router.history.back();
    expect(await screen.findByRole('heading', { level: 1, name: 'Corpus Unavailable' })).toBeTruthy();
  });

  it('says a corpus is unavailable once it is gone', async () => {
    server({ [`/api/v1/me/working-corpora/${talksId}`]: new ProblemAnswer(404, 'CORPUS_NOT_FOUND', 'gone') });
    renderAt(`/browse/corpora/${talksId}`);
    expect(await screen.findByRole('heading', { level: 1, name: 'Corpus Unavailable' })).toBeTruthy();
    expect(screen.getByText('This corpus no longer exists — it may have been deleted.')).toBeTruthy();
  });
});

describe('Browse’s My Scopes', () => {
  it('lists the scopes, most recently edited first, and New Scope makes an empty one and opens its editor', async () => {
    const fetch = server({
      '/api/v1/me/volume-scopes': {
        total: 2,
        items: [
          scope({ id: scopeId, name: 'Cuba', volumeIds: ['frus1961-63v10', 'frus-gone'], lastModified: '2026-10-24T12:00:00Z', cataloguedCount: 1 }),
          scope({ id: 'B', name: '' }),
        ],
      },
      'POST /api/v1/me/volume-scopes': scope({ id: 'NEW', name: '' }),
      // Never answered: the editor opens on the scope the POST gave, not on a list that lacks it.
      '/api/v1/me/volume-scopes/NEW': () => new Promise(() => {}),
    });
    const { router } = renderAt('/browse/scopes');
    const rows = within(await screen.findByRole('list', { name: 'My Scopes' })).getAllByRole('listitem');
    expect(within(rows[0]!).getByRole('link', { name: 'Cuba, 2 volumes' })).toBeTruthy();
    expect(within(rows[0]!).getByRole('link', { name: 'Edit Cuba' }).title).toBe('Rename this scope or change its volumes');
    expect(rows[0]!.querySelector('.meta')?.textContent).toBe('2 volumes · edited Oct 24, 2026');
    expect(rows[1]!.querySelector('.meta')?.textContent).toBe('No volumes yet');
    expect(within(rows[1]!).getAllByRole('link')[0]?.textContent).toBe('Untitled Scope');
    await userEvent.click(screen.getByRole('button', { name: 'New Scope' }));
    await waitFor(() => expect(router.state.location.pathname).toBe('/browse/scopes/NEW/edit'));
    expect(sent(fetch.mock.calls.find(([, init]) => init?.method === 'POST')![1]).body).toEqual({});
    expect(await screen.findByRole('heading', { level: 1, name: 'Edit Scope' })).toBeTruthy();
    expect(screen.getByRole('heading', { name: 'Volumes (0)' })).toBeTruthy();
    expect(screen.queryByText('Scope Unavailable')).toBeNull();
  });

  it('opens a scope’s volumes the catalogue lists, and counts those it does not', async () => {
    server({
      [`/api/v1/me/volume-scopes/${scopeId}`]: scope({ id: scopeId, name: 'Cuba', volumeIds: ['frus-gone', 'frus1961-63v10'], cataloguedCount: 1 }),
    });
    renderAt(`/browse/scopes/${scopeId}`);
    expect(await screen.findByText(/1 volume in this scope, by volume number\./)).toBeTruthy();
    expect(screen.getByText(/Entries referencing volumes outside this server’s catalog: 1\./)).toBeTruthy();
    expect(within(screen.getByRole('list', { name: 'Cuba' })).getAllByRole('link').map((link) => link.textContent)).toEqual(['Cuba, 1961–1962']);
  });

  it('edits a scope’s name as typed, removes a volume, adds volumes from the catalogue as one sorted set, and deletes it', async () => {
    let current = scope({ id: scopeId, name: 'Cuba', volumeIds: ['frus-gone', 'frus1961-63v10'] });
    let deleted = false;
    const edits: unknown[] = [];
    const fetch = server({
      '/api/v1/me/volume-scopes': () => ({ total: deleted ? 0 : 1, items: deleted ? [] : [current] }),
      [`/api/v1/me/volume-scopes/${scopeId}`]: () => (deleted ? new ProblemAnswer(404, 'SCOPE_NOT_FOUND', 'gone') : current),
      [`PATCH /api/v1/me/volume-scopes/${scopeId}`]: (_url: URL, init?: RequestInit) => {
        const body = sent(init).body;
        edits.push(body);
        current = { ...current, ...body };
        return current;
      },
      [`DELETE /api/v1/me/volume-scopes/${scopeId}`]: () => {
        deleted = true;
        return null;
      },
    });
    const { router } = renderAt(`/browse/scopes/${scopeId}/edit`);
    const name = await screen.findByRole('textbox', { name: 'Name' });
    expect((name as HTMLInputElement).value).toBe('Cuba');
    await userEvent.type(name, ' crisis{Enter}');
    await waitFor(() => expect(edits).toContainEqual({ name: 'Cuba crisis' }));
    expect(screen.getByText('Not in this server’s catalog')).toBeTruthy();
    expect(screen.getByRole('heading', { name: 'Volumes (2)' })).toBeTruthy();
    await userEvent.click(screen.getByRole('button', { name: 'Remove frus-gone from this scope' }));
    await waitFor(() => expect(edits).toContainEqual({ volumeIds: ['frus1961-63v10'] }));

    const add = await screen.findByRole('button', { name: 'Add Volumes…' });
    await userEvent.click(add);
    const picker = await screen.findByRole('dialog', { name: 'Add Volumes' });
    expect((within(picker).getByRole('checkbox', { name: /Cuba, 1961–1962/ }) as HTMLInputElement).checked).toBe(true);
    await userEvent.type(within(picker).getByRole('searchbox'), 'v06');
    expect(within(picker).getAllByRole('checkbox')).toHaveLength(1);
    await userEvent.click(within(picker).getByRole('checkbox', { name: /Kennedy-Khrushchev/ }));
    await userEvent.click(within(picker).getByRole('button', { name: 'Done' }));
    await waitFor(() => expect(edits).toContainEqual({ volumeIds: ['frus1961-63v06', 'frus1961-63v10'] }));
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Add Volumes…' })));

    // As from another place in the page's history: what was typed in it, and wasn't saved, goes with it, and with no other.
    const unsaved = typedIn(fieldKey('volumeScope', scopeId, 'name'), fieldKey('volumeScope', 'another', 'name'));
    await userEvent.click(screen.getByRole('button', { name: 'Delete Scope' }));
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete Scope?' })).getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(router.state.location.pathname).toBe('/browse/scopes'));
    expect(unsaved()).toEqual([fieldKey('volumeScope', 'another', 'name')]);
    expect(await screen.findByRole('heading', { level: 1, name: 'My Scopes' })).toBeTruthy();
    // Asked for once, as the editor opened, and not again as it went; and a reader who goes back is told it is gone (S36c).
    const reads = () => askedFor(fetch, `/api/v1/me/volume-scopes/${scopeId}`).filter((method) => method === 'GET');
    expect(reads()).toEqual(['GET']);
    router.history.back();
    expect(await screen.findByRole('heading', { level: 1, name: 'Scope Unavailable' })).toBeTruthy();
    expect(reads()).toEqual(['GET', 'GET']);
  });
});

describe('the scope editor’s edits', () => {
  it('removes two volumes in quick succession without putting the first back, sending each change after the last is answered', async () => {
    let current = scope({ id: scopeId, name: 'Three', volumeIds: ['frus1894Nicaragua', 'frus1961-63v06', 'frus1961-63v10'] });
    const edits: unknown[] = [];
    let release: (() => void) | undefined;
    server({
      [`/api/v1/me/volume-scopes/${scopeId}`]: () => current,
      [`PATCH /api/v1/me/volume-scopes/${scopeId}`]: async (_url: URL, init?: RequestInit) => {
        const body = sent(init).body;
        edits.push(body);
        // The first change is answered only once the second has been asked for.
        if (edits.length === 1) await new Promise<void>((resolve) => (release = resolve));
        current = { ...current, ...body };
        return current;
      },
    });
    renderAt(`/browse/scopes/${scopeId}/edit`);
    await userEvent.click(await screen.findByRole('button', { name: 'Remove frus1894Nicaragua from this scope' }));
    expect(screen.getByRole('heading', { name: 'Volumes (2)' })).toBeTruthy();
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Remove frus1961-63v06 from this scope' })));
    await userEvent.click(screen.getByRole('button', { name: 'Remove frus1961-63v06 from this scope' }));
    expect(screen.getByRole('heading', { name: 'Volumes (1)' })).toBeTruthy();
    await waitFor(() => expect(edits).toHaveLength(1));
    release?.();
    await waitFor(() => expect(edits).toEqual([{ volumeIds: ['frus1961-63v06', 'frus1961-63v10'] }, { volumeIds: ['frus1961-63v10'] }]));
    await waitFor(() => expect(current.volumeIds).toEqual(['frus1961-63v10']));
  });
});
