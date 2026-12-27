import { cleanup, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { Volume } from '../api/types';
import { coverage, ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

function volume(volumeId: string, title: string, subseries: string, indexed: boolean): Volume {
  return {
    volumeId, title, displayTitle: title, titleMatchText: title, subseries, indexed, status: 'published', editors: [], teiAvailable: indexed,
  } as unknown as Volume;
}

const volumes = [
  volume('frus1894Nicaragua', 'Nicaragua', '1861–1899', true),
  volume('frus1961-63v06', 'Kennedy-Khrushchev Exchanges', '1961–1963', true),
  volume('frus1961-63v10', 'Cuba, 1961–1962', '1961–1963', false),
  volume('frus1977-80v01', 'Foundations of Foreign Policy', '1977–1980', false),
];

function browse(address: string) {
  stubServer({ '/readyz': ready, '/api/v1/volumes': { total: volumes.length, limit: 1000, offset: 0, items: volumes, coverage } });
  return renderAt(address);
}

/** The volumes the list shows, by title, or the sentence under No Matching Volumes. */
async function shown(): Promise<(string | null)[] | string | null | undefined> {
  await screen.findByText(/^Showing \d+ of 4 volumes$/);
  const none = screen.queryByRole('heading', { name: 'No Matching Volumes' });
  return none ? none.nextElementSibling?.textContent : within(screen.getByRole('list', { name: 'All Volumes' })).getAllByRole('link').map((link) => link.textContent);
}

describe('Browse’s empty list', () => {
  it('says that no title or number matches where the text alone emptied it', async () => {
    browse('/browse?q=Suez');
    expect(await shown()).toBe('No volume title or number matches this search.');
  });

  it('says that no volume matches the filters where a subseries is chosen too', async () => {
    browse('/browse?q=Nicaragua&subseries=1961–1963');
    expect(await shown()).toBe('No volumes match the current filters.');
  });

  it('says that none of them is indexed where only the checkbox hides them, and lists them without it', async () => {
    browse('/browse?q=Cuba&indexed=true');
    const none = 'This list shows indexed volumes only, and none of these is indexed on this server.';
    expect(await shown()).toBe(none);
    await userEvent.setup().click(screen.getByRole('checkbox', { name: 'Indexed on this server' }));
    await screen.findByRole('link', { name: 'Cuba, 1961–1962' });
    expect(await shown()).toEqual(['Cuba, 1961–1962']);
    cleanup();
    browse('/browse?subseries=1977–1980&indexed=true');
    expect(await shown(), 'a subseries of which this server indexes nothing').toBe(none);
  });

  it('offers every one of them there by its button, which turns the checkbox off and leaves the rest of the filter (S42b)', async () => {
    const { router } = browse('/browse?subseries=1961–1963&q=Cuba&indexed=true');
    await shown();
    const button = screen.getByRole('button', { name: 'Show All Volumes' });
    button.focus();
    await userEvent.setup().keyboard('{Enter}');
    expect(await screen.findByRole('link', { name: 'Cuba, 1961–1962' })).toBeTruthy();
    expect(await shown()).toEqual(['Cuba, 1961–1962']);
    expect(router.state.location.search).toEqual({ q: 'Cuba', subseries: '1961–1963' });
    const checkbox = screen.getByRole<HTMLInputElement>('checkbox', { name: 'Indexed on this server' });
    expect([checkbox.checked, document.activeElement === checkbox]).toEqual([false, true]);
    expect(screen.queryByRole('button', { name: 'Show All Volumes' })).toBeNull();
  });

  it('does not blame the checkbox where the text matches no volume at all, nor offer them all', async () => {
    browse('/browse?q=Suez&indexed=true');
    expect(await shown()).toBe('No volume title or number matches this search.');
    expect(screen.queryByRole('button', { name: 'Show All Volumes' })).toBeNull();
  });
});
