// What each page of the analytics says where the server does not answer it (PLAN's S36c): why, in an alert, since it comes
// once the page has opened and its heading has been read.
import { cleanup, screen } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { me } from '../test/notes';
import { ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('a page of the analytics that cannot be read', () => {
  it.each([
    '/analytics/corpus?term=treaties',
    '/analytics/people',
    '/analytics/cross-references',
    '/analytics/archives',
    '/analytics/semantic',
    '/analytics/semantic?show=chronology',
    '/analytics/semantic?show=crossReferences',
    '/chronology?from=1960-11-01&to=1960-11-30',
    '/about',
    '/cloud',
  ])('says why, at %s', async (address) => {
    stubServer({ '/readyz': ready, '/api/v1/me': me });
    renderAt(address);
    const [alert] = await screen.findAllByRole('alert');
    expect(alert!.textContent).toContain('No answer for GET /api/v1/');
  });
});
