// Settings ▸ Account (PLAN's S38b): the name a person shows, set and said, and shown at the top of each page; a server
// with no sign-in, which lists no such pane, and one that keeps no user data.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { Me } from '../api/types';
import { me } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const erin: Me = { ...me, userId: 'erin@example.org', displayName: 'erin@example.org', auth: 'header', roles: ['reader'] };

describe('Settings ▸ Account', () => {
  it('sets the name a person shows behind a proxy, and says it, the header naming them so', async () => {
    let shown = erin.displayName;
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': () => ({ ...erin, displayName: shown }),
      'PATCH /api/v1/me': (_url: URL, init?: RequestInit) => {
        const body = JSON.parse(String(init?.body)) as { displayName: string };
        if (body.displayName.length > 20) return new ProblemAnswer(400, 'INVALID_FIELD', 'displayName: A name is at most 20 characters.');
        shown = body.displayName;
        return { ...erin, displayName: shown };
      },
    });
    renderAt('/settings/account');
    expect(await screen.findByRole('heading', { level: 1, name: 'Account' })).toBeTruthy();
    const panes = screen.getByRole('navigation', { name: 'Settings' });
    expect((await within(panes).findByRole('link', { name: 'Account' })).getAttribute('aria-current')).toBe('page');
    expect(screen.getByText(/You sign in as erin@example.org\./)).toBeTruthy();
    const field = screen.getByLabelText('Name to show') as HTMLInputElement;
    expect(field.value).toBe('erin@example.org');
    const save = screen.getByRole('button', { name: 'Save Name' });
    expect(save.getAttribute('aria-disabled')).toBe('true');

    await userEvent.clear(field);
    await userEvent.type(field, 'Erin Ames of the Cuba Desk');
    await userEvent.click(save);
    expect(await screen.findByText('displayName: A name is at most 20 characters.')).toBeTruthy();
    await userEvent.clear(field);
    await userEvent.type(field, 'Erin Ames');
    await userEvent.click(save);
    expect(await screen.findByText('Others now see you as Erin Ames.')).toBeTruthy();
    expect(screen.queryByText('displayName: A name is at most 20 characters.')).toBeNull();
    await waitFor(() => expect(screen.getByText('Signed in as Erin Ames')).toBeTruthy());
    expect(field.value).toBe('Erin Ames');
    expect(save.getAttribute('aria-disabled')).toBe('true');
    expect(document.activeElement).toBe(save);
    const patches = fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => JSON.parse(String(init?.body)) as unknown);
    expect(patches).toEqual([{ displayName: 'Erin Ames of the Cuba Desk' }, { displayName: 'Erin Ames' }]);
  });

  it('is no pane of a server with no sign-in, and keeps no name where the server keeps no user data', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': me });
    renderAt('/settings/account');
    expect(await screen.findByText('This server has no sign-in: you’re its one user, and no one else sees your name.')).toBeTruthy();
    expect(within(screen.getByRole('navigation', { name: 'Settings' })).queryByRole('link', { name: 'Account' })).toBeNull();
    cleanup();
    stubServer({ '/readyz': ready, '/api/v1/me': { ...erin, userData: false } });
    renderAt('/settings/account');
    expect(await screen.findByText('This server keeps no user data, so it keeps no name of yours to show.')).toBeTruthy();
    expect(screen.queryByLabelText('Name to show')).toBeNull();
  });
});
