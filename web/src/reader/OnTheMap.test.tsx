// The reader's On the Map (PLAN's S42b): a menu of the series' three maps, each a link to it on this document, chosen by
// keyboard.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { Me } from '../api/types';
import { resetPreferences } from '../settings/preferences';
import { coverage, ready, renderAt, stubServer } from '../test/renderRoute';

const volume = 'frus1961-63v06';
const me: Me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader'], userData: true, csrfToken: 'token-1' };

beforeEach(resetPreferences);
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('the reader’s On the Map', () => {
  it('opens each of the series’ three maps on the document, by keyboard', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      [`/api/v1/volumes/${volume}/documents/d1`]: {
        document: { documentId: 'd1', volumeId: volume, documentNumber: '1', header: '1. Telegram', displayTitle: '1. Telegram', isEditorialNote: false, inIndex: true },
        teiAvailable: true,
      },
      [`/api/v1/volumes/${volume}/documents/d1/html`]: {},
    });
    const { router } = renderAt(`/doc/${volume}/d1`);
    const tile = await screen.findByRole('button', { name: 'On the Map' });
    expect(tile.title).toBe('Show this document on one of the series maps: Meaning, Timeline, or Cross-References');
    tile.focus();
    await userEvent.keyboard('{Enter}');
    const maps = within(screen.getByRole('menu', { name: 'On the Map' })).getAllByRole('menuitem');
    const address = `/analytics/semantic?document=${volume}%2Fd1`;
    expect(maps.map((map) => [map.textContent, map.getAttribute('href')])).toEqual([
      ['Meaning', address],
      ['Timeline', `${address}&show=chronology`],
      ['Cross-References', `${address}&show=crossReferences`],
    ]);
    await userEvent.keyboard('{ArrowDown}{Enter}');
    await waitFor(() => expect(router.state.location.href).toBe(`${address}&show=chronology`));
  });
});
