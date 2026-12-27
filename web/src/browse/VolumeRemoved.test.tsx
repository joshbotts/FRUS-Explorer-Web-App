// A page open on a volume that an admin added from a file, once the volume has been removed (PLAN's S42b): the volume's own,
// one of its sections' and its graph's, each told as the server's index changes.
import { act, cleanup, screen, waitFor } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { corpusQueryKeys } from '../api/endpoints';
import type { Section, Volume, VolumeSectionPage } from '../api/types';
import type { VolumeConnections } from '../api/volumeConnections';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

vi.mock('../graph/VolumeCanvas', () => ({ VolumeCanvas: () => null }));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const title = 'Foreign Relations of the United States, 1999, Volume XCIX, A Volume of Our Own';
const section: Section = {
  sectionId: 'comp1', divType: 'compilation', title: 'Letters', documentIds: ['d1'], subsections: [], documentCount: 1, indexedDocumentCount: 1,
  isFrontMatter: false, canReadDirectly: false, readable: false, hasOwnText: false,
};
const volume: Volume = {
  volumeId: 'frus1999v99', filename: 'frus1999v99.xml', subseries: '1999', title, displayTitle: title, titleMatchText: title, dateRange: {}, status: 'published',
  editors: [], sizeBytes: 1, tags: [], indexed: true, indexedDocuments: 1, teiAvailable: true, structure: [section], documentCount: 1, indexedDocumentCount: 1,
};
const page: VolumeSectionPage = {
  volumeId: 'frus1999v99', volumeTitle: title, section, path: [], structureSource: 'index',
  documents: [{ documentId: 'd1', header: 'Letter 1', displayTitle: 'Letter 1', documentNumber: '1', isEditorialNote: false, inIndex: true, readable: true }],
};
const named = (volumeId: string, name: string) => ({ volumeId, name, labelLines: [name], title: name, indexed: true });
const graph: VolumeConnections = {
  volume: named('frus1999v99', 'A Volume of Our Own'), partners: [{ volume: named('frus1961-63v06', 'Kennedy-Khrushchev Exchanges'), referencesTo: 1, referencesFrom: 0 }],
};

const gone = new ProblemAnswer(404, 'VOLUME_NOT_FOUND', 'The published catalogue has no volume frus1999v99.');
const words = 'An admin added this volume to this server from a file, and has since removed it. To read it again, ask the person who runs this server to add that file.';

describe.each([
  { of: 'the volume’s page', address: '/browse/frus1999v99', path: '/api/v1/volumes/frus1999v99', answer: volume, heading: title, link: 'Letters' },
  { of: 'a section’s page', address: '/browse/frus1999v99/comp1', path: '/api/v1/volumes/frus1999v99/sections/comp1', answer: page, heading: 'Letters', link: 'Letter 1' },
  {
    of: 'its graph', address: '/graph/frus1999v99', path: '/api/v1/volumes/frus1999v99/connections', answer: graph, heading: 'Volume Connections (A Volume of Our Own)',
    link: 'Browse Documents',
  },
])('$of, once the volume has been removed', ({ address, path, answer, heading, link }) => {
  it('says so in place of what it showed, under its name, and gives the heading the focus that went with that', async () => {
    let now: unknown = answer;
    stubServer({ '/readyz': ready, [path]: () => now });
    const { client } = renderAt(address);
    const inside = await screen.findByRole('link', { name: link });
    inside.focus();
    now = gone;
    await act(async () => {
      for (const key of corpusQueryKeys) await client.invalidateQueries({ queryKey: [key] });
    });
    const told = await screen.findByRole('alert');
    expect([...told.children].map((part) => [part.tagName, part.textContent])).toEqual([
      ['H2', 'Volume Removed'],
      ['P', words],
    ]);
    const h1 = screen.getByRole('heading', { level: 1 });
    expect(h1.textContent).toBe(heading);
    expect(screen.queryByRole('link', { name: link })).toBeNull();
    expect(document.body.textContent).not.toContain('has no volume');
    expect(document.activeElement).toBe(h1);

    // Added again.
    now = answer;
    await act(async () => {
      for (const key of corpusQueryKeys) await client.invalidateQueries({ queryKey: [key] });
    });
    expect(await screen.findByRole('link', { name: link })).toBeTruthy();
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('says only that there is none where it opens after that, and nothing of the kind of another failure', async () => {
    let now: unknown = gone;
    stubServer({ '/readyz': ready, [path]: () => now });
    renderAt(address);
    await waitFor(() => expect(document.body.textContent).toContain('The published catalogue has no volume frus1999v99.'));
    expect(screen.queryByRole('heading', { name: 'Volume Removed' })).toBeNull();
    cleanup();

    now = answer;
    const { client } = renderAt(address);
    await screen.findByRole('link', { name: link });
    now = new ProblemAnswer(503, 'INDEX_NOT_READY', 'This server is indexing its volumes.');
    await act(async () => {
      for (const key of corpusQueryKeys) await client.invalidateQueries({ queryKey: [key] });
    });
    expect(screen.getByRole('link', { name: link })).toBeTruthy();
    expect(screen.queryByRole('heading', { name: 'Volume Removed' })).toBeNull();
  });
});
