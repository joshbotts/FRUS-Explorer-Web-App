// Administration ▸ Teams (PLAN's S38b): the teams with their members, a team made with its first manager and a refusal
// said, a team renamed, another manager named (S39c), a team deleted after a question that names what it holds, counted again when it changed, and a
// server with no sign-in, which has none.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { AdminTeam, ResearchHoldings } from '../api/admin';
import type { Me } from '../api/types';
import { hearing } from '../test/access';
import { framesPass, gate } from '../test/held';
import { me } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const alice: Me = { ...me, userId: 'alice', displayName: 'Alice', auth: 'header' };
const cuba = 'team-0c9b2a51-6f0e-4c8b-9d7a-3e2f1a0b9c8d';
const berlin = 'team-1d8c3b62-7a1f-4d9c-8e6b-4f3a2b1c0d9e';

const team = (id: string, name: string, members: AdminTeam['members']): AdminTeam => ({ id, name, createdAt: '2026-12-19T12:00:00.000Z', members });

const sent = (fetch: ReturnType<typeof stubServer>, method: string, path: string) =>
  fetch.mock.calls.filter(([url, init]) => init?.method === method && String(url).endsWith(path));

describe('Administration ▸ Teams', () => {
  it('lists each team with its members, and makes one with its first manager, saying a name that is taken', async () => {
    let teams: AdminTeam[] = [
      team(cuba, 'Cuba Desk', [
        { id: 'alice', displayName: 'Alice', role: 'manager' },
        { id: 'frank', displayName: 'frank', role: 'viewer' },
      ]),
    ];
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': alice,
      '/api/v1/admin/teams': () => ({ auth: 'header', teams }),
      'POST /api/v1/admin/teams': (_url: URL, init?: RequestInit) => {
        const body = JSON.parse(String(init?.body)) as { name: string; manager: string };
        if (body.name === 'Cuba Desk') return new ProblemAnswer(409, 'TEAM_EXISTS', 'There is already a team named Cuba Desk.');
        const made = team(berlin, body.name, [{ id: body.manager, displayName: body.manager, role: 'manager' }]);
        teams = [made, ...teams];
        return made;
      },
    });
    renderAt('/admin/teams');
    const table = await screen.findByRole('table', { name: 'The teams on this server, by name' });
    expect(within(table).getAllByRole('rowheader').map((cell) => cell.textContent)).toEqual(['Cuba Desk']);
    expect(within(table).getAllByRole('listitem').map((item) => item.textContent)).toEqual(['Alice (alice), Manager', 'frank, Viewer']);
    expect(screen.getByText(/If the server doesn’t hold that person yet, it makes their user/)).toBeTruthy();

    const make = screen.getByRole('region', { name: 'Make a Team' });
    const name = within(make).getByLabelText('Name');
    await userEvent.type(name, 'Cuba Desk');
    await userEvent.type(within(make).getByLabelText('First manager'), 'grace@example.org');
    expect(within(make).getByLabelText('First manager').getAttribute('aria-describedby')).toBeTruthy();
    await userEvent.click(within(make).getByRole('button', { name: 'Make Team' }));
    expect(await within(make).findByText('There is already a team named Cuba Desk.')).toBeTruthy();
    expect(document.activeElement).toBe(name);

    await userEvent.clear(name);
    await userEvent.type(name, 'Berlin Desk');
    await userEvent.click(within(make).getByRole('button', { name: 'Make Team' }));
    expect(await screen.findByText('Made the team Berlin Desk.')).toBeTruthy();
    expect(JSON.parse(String(sent(fetch, 'POST', '/api/v1/admin/teams').at(-1)?.[1]?.body))).toEqual({ name: 'Berlin Desk', manager: 'grace@example.org' });
    await waitFor(() => expect(within(table).getAllByRole('rowheader').map((cell) => cell.textContent)).toEqual(['Berlin Desk', 'Cuba Desk']));
    expect((name as HTMLInputElement).value).toBe('');
    expect(document.activeElement).toBe(name);
  });

  it('gives an admin the switcher with a team they make their own, by its new name once it has one, and takes it with the team (S39a)', async () => {
    const members: AdminTeam['members'] = [{ id: 'alice', displayName: 'Alice', role: 'manager' }];
    let teams: AdminTeam[] = [];
    const held: ResearchHoldings = { userId: cuba, holdings: [], total: 0 };
    stubServer({
      '/readyz': ready,
      '/api/v1/me': alice,
      '/api/v1/me/spaces': () => ({ spaces: teams.map(({ id, name }) => ({ id, name, kind: 'team', role: 'manager' })) }),
      '/api/v1/admin/teams': () => ({ auth: 'header', teams }),
      'POST /api/v1/admin/teams': () => (teams = [team(cuba, 'Cuba Desk', members)])[0],
      [`PATCH /api/v1/admin/teams/${cuba}`]: () => (teams = [team(cuba, 'Havana Desk', members)])[0],
      [`/api/v1/admin/teams/${cuba}/research`]: held,
      [`DELETE /api/v1/admin/teams/${cuba}`]: () => {
        teams = [];
        return held;
      },
    });
    renderAt('/admin/teams');
    const make = within(await screen.findByRole('region', { name: 'Make a Team' }));
    const banner = within(screen.getByRole('banner'));
    const offered = async () => {
      await userEvent.click(banner.getByRole('button', { name: 'Your Own Space' }));
      const items = screen.getAllByRole('menuitemradio').map((item) => item.textContent);
      await userEvent.keyboard('{Escape}');
      return items;
    };
    expect(banner.queryByRole('button', { name: 'Your Own Space' })).toBeNull();
    await userEvent.type(make.getByLabelText('Name'), 'Cuba Desk');
    await userEvent.type(make.getByLabelText('First manager'), 'alice');
    await userEvent.click(make.getByRole('button', { name: 'Make Team' }));
    await banner.findByRole('button', { name: 'Your Own Space' });
    expect(await offered()).toEqual(['Your Own Space', 'Cuba DeskManager']);

    await userEvent.click(await screen.findByRole('button', { name: 'Rename Cuba Desk' }));
    await userEvent.type(within(await screen.findByRole('dialog', { name: 'Rename Cuba Desk' })).getByLabelText('New name'), ' 2{Enter}');
    await screen.findByText('Renamed Cuba Desk to Havana Desk.');
    expect(await offered()).toEqual(['Your Own Space', 'Havana DeskManager']);

    await userEvent.click(await screen.findByRole('button', { name: 'Delete Havana Desk' }));
    await userEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: /^Delete/ }));
    await waitFor(() => expect(banner.queryByRole('button', { name: 'Your Own Space' })).toBeNull());
  });

  it('renames a team, the focus back on its Rename button', async () => {
    let teams = [team(cuba, 'Cuba Desk', [{ id: 'alice', displayName: 'Alice', role: 'manager' }])];
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': alice,
      '/api/v1/admin/teams': () => ({ auth: 'local', teams }),
      [`PATCH /api/v1/admin/teams/${cuba}`]: (_url: URL, init?: RequestInit) => {
        const body = JSON.parse(String(init?.body)) as { name: string };
        teams = [{ ...teams[0]!, name: body.name }];
        return teams[0];
      },
    });
    renderAt('/admin/teams');
    expect(await screen.findByText(/who needs an account on this server/)).toBeTruthy();
    await userEvent.click(await screen.findByRole('button', { name: 'Rename Cuba Desk' }));
    const dialog = await screen.findByRole('dialog', { name: 'Rename Cuba Desk' });
    const field = within(dialog).getByLabelText('New name');
    expect(document.activeElement).toBe(field);
    expect(within(dialog).getByRole('button', { name: 'Rename' }).getAttribute('aria-disabled')).toBe('true');
    await userEvent.clear(field);
    await userEvent.type(field, 'Havana Desk');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Rename' }));
    expect(await screen.findByText('Renamed Cuba Desk to Havana Desk.')).toBeTruthy();
    expect(JSON.parse(String(sent(fetch, 'PATCH', `/api/v1/admin/teams/${cuba}`)[0]?.[1]?.body))).toEqual({ name: 'Havana Desk' });
    await waitFor(() => expect(screen.getByRole('button', { name: 'Rename Havana Desk' })).toBe(document.activeElement));
  });

  it('gives the field the focus back on a refused name only where the admin left it, never from Cancel they went on to (S36c)', async () => {
    const answer = gate();
    stubServer({
      '/readyz': ready,
      '/api/v1/me': alice,
      '/api/v1/admin/teams': { auth: 'local', teams: [team(cuba, 'Cuba Desk', [{ id: 'alice', displayName: 'Alice', role: 'manager' }])] },
      [`PATCH /api/v1/admin/teams/${cuba}`]: async () => {
        await answer.opened;
        return new ProblemAnswer(409, 'TEAM_EXISTS', 'There is already a team named Berlin Desk.');
      },
    });
    renderAt('/admin/teams');
    await userEvent.click(await screen.findByRole('button', { name: 'Rename Cuba Desk' }));
    const dialog = within(await screen.findByRole('dialog', { name: 'Rename Cuba Desk' }));
    const field = dialog.getByLabelText('New name');
    await userEvent.clear(field);
    await userEvent.type(field, 'Berlin Desk');
    const rename = dialog.getByRole('button', { name: 'Rename' });
    await userEvent.click(rename);
    await userEvent.tab({ shift: true });
    const cancel = dialog.getByRole('button', { name: 'Cancel' });
    expect(document.activeElement).toBe(cancel);
    answer.open();
    expect(await dialog.findByText('There is already a team named Berlin Desk.')).toBeTruthy();
    await framesPass();
    expect(document.activeElement).toBe(cancel);
    // Left on Rename, the focus goes back to the name to change.
    await userEvent.click(rename);
    await waitFor(() => expect(document.activeElement).toBe(field));
  });

  it('names another manager of a team, who may be in it already, and says who can’t be, and who is one (S39c)', async () => {
    let teams = [
      team(cuba, 'Cuba Desk', [
        { id: 'alice', displayName: 'Alice', role: 'manager' },
        { id: 'frank', displayName: 'Frank Hill', role: 'viewer' },
      ]),
    ];
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': alice,
      '/api/v1/admin/teams': () => ({ auth: 'local', teams }),
      [`POST /api/v1/admin/teams/${cuba}/managers`]: (_url: URL, init?: RequestInit) => {
        const { manager } = JSON.parse(String(init?.body)) as { manager: string };
        if (manager !== 'frank') return new ProblemAnswer(400, 'INVALID_FIELD', `manager: There is no account named ${manager}: make it in Administration ▸ Users first.`);
        teams = [{ ...teams[0]!, members: [teams[0]!.members[0]!, { ...teams[0]!.members[1]!, role: 'manager' }] }];
        return teams[0];
      },
    });
    renderAt('/admin/teams');
    const open = await screen.findByRole('button', { name: 'Add a Manager to Cuba Desk' });
    await userEvent.click(open);
    const dialog = within(await screen.findByRole('dialog', { name: 'Add a manager to Cuba Desk' }));
    const field = dialog.getByLabelText('Manager’s name');
    expect(document.activeElement).toBe(field);
    expect(document.getElementById(field.getAttribute('aria-describedby')!)!.textContent).toBe('The name of their account on this server.');
    const add = dialog.getByRole('button', { name: 'Add Manager' });
    expect(add.getAttribute('aria-disabled')).toBe('true');
    await userEvent.type(field, 'alice{Enter}');
    expect(dialog.getByRole('alert').textContent).toBe('Alice (alice) is already a manager of Cuba Desk.');
    expect(sent(fetch, 'POST', '/managers')).toHaveLength(0);
    await userEvent.clear(field);
    await userEvent.type(field, 'grace{Enter}');
    expect(await dialog.findByText('manager: There is no account named grace: make it in Administration ▸ Users first.')).toBeTruthy();
    await waitFor(() => expect(document.activeElement).toBe(field));
    await userEvent.clear(field);
    await userEvent.type(field, ' frank ');
    await userEvent.click(add);
    expect(await screen.findByText('Frank Hill (frank) is now a manager of Cuba Desk.')).toBeTruthy();
    expect(sent(fetch, 'POST', '/managers').map(([, init]) => JSON.parse(String(init?.body)) as unknown)).toEqual([{ manager: 'grace' }, { manager: 'frank' }]);
    expect(document.activeElement).toBe(open);
    await waitFor(() => expect(screen.getAllByRole('listitem').map((item) => item.textContent)).toEqual(expect.arrayContaining(['Frank Hill (frank), Manager'])));
  });

  it('marks a member whose account is disabled, and says where none of a team’s managers can sign in (S39c)', async () => {
    const bob = { id: 'bob', displayName: 'Bob', role: 'manager', disabled: true } as const;
    const teams = [
      team(berlin, 'Berlin Desk', [bob, { id: 'grace', displayName: 'Grace', role: 'manager' }]),
      team(cuba, 'Cuba Desk', [{ id: 'alice', displayName: 'Alice', role: 'editor' }, bob]),
    ];
    stubServer({ '/readyz': ready, '/api/v1/me': alice, '/api/v1/admin/teams': { auth: 'local', teams } });
    renderAt('/admin/teams');
    const of = async (name: string) => {
      const row = within((await screen.findByRole('rowheader', { name })).closest('tr')!);
      return [row.getAllByRole('listitem').map((item) => item.textContent), row.queryByText(/can sign in/)?.textContent];
    };
    expect(await of('Berlin Desk')).toEqual([['Bob (bob), Manager, account disabled', 'Grace (grace), Manager'], undefined]);
    expect(await of('Cuba Desk')).toEqual([
      ['Alice (alice), Editor', 'Bob (bob), Manager, account disabled'],
      'None of this team’s managers can sign in, so no one can run it. Add another manager.',
    ]);
  });

  it('deletes a team after a question that names what it holds, counting again when it changed, the focus then on the list', async () => {
    const counted = (notes: number): ResearchHoldings => ({
      userId: cuba,
      holdings: [
        { type: 'ResearchNote', table: 'notes', count: notes },
        { type: 'TeamSearchRun', table: 'member_search_runs', count: 2 },
      ],
      total: notes + 2,
    });
    let notes = 3;
    let tries = 0;
    let teams = [team(cuba, 'Cuba Desk', [{ id: 'alice', displayName: 'Alice', role: 'manager' }])];
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': alice,
      '/api/v1/admin/teams': () => ({ auth: 'header', teams }),
      [`/api/v1/admin/teams/${cuba}/research`]: () => counted(notes),
      [`DELETE /api/v1/admin/teams/${cuba}`]: () => {
        tries += 1;
        if (tries < 2) {
          notes += 1;
          return new ProblemAnswer(409, 'RESEARCH_CHANGED', 'changed');
        }
        teams = [];
        return counted(notes);
      },
    });
    renderAt('/admin/teams');
    await userEvent.click(await screen.findByRole('button', { name: 'Delete Cuba Desk' }));
    const dialog = await screen.findByRole('alertdialog', { name: 'Delete the team Cuba Desk?' });
    const heard = hearing();
    expect(await within(dialog).findByText('3 Research Notes')).toBeTruthy();
    expect(within(dialog).getByText('2 Team Search Runs')).toBeTruthy();
    expect(document.activeElement).toBe(within(dialog).getByRole('button', { name: 'Cancel' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Delete Team' }));
    expect(await within(dialog).findByText('What the team holds changed since it was counted, so nothing was deleted. Here is what it holds now.')).toBeTruthy();
    expect(await within(dialog).findByText('4 Research Notes')).toBeTruthy();
    expect(document.activeElement).toBe(within(dialog).getByRole('button', { name: 'Delete Team' }));
    await waitFor(() => expect(heard.filter((each) => each.includes('4 Research Notes'))).toHaveLength(1), { timeout: 2_000 });
    await userEvent.click(within(dialog).getByRole('button', { name: 'Delete Team' }));
    expect(await screen.findByText('Deleted the team Cuba Desk, with 6 records of its research.')).toBeTruthy();
    const bodies = sent(fetch, 'DELETE', `/api/v1/admin/teams/${cuba}`).map(([, init]) => JSON.parse(String(init?.body)) as unknown);
    expect(bodies).toEqual([3, 4].map((notes) => ({ expected: { notes, member_search_runs: 2 } })));
    expect(await screen.findByText('There are no teams on this server yet.')).toBeTruthy();
    expect(document.activeElement).toBe(screen.getByRole('region', { name: 'The teams on this server, by name' }));
  });

  it('says that a server with no sign-in has no teams, and offers none', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/admin/teams': { auth: 'none', teams: [] } });
    renderAt('/admin/teams');
    expect(await screen.findByText(/This server has no sign-in, so it has no teams/)).toBeTruthy();
    expect(screen.queryByRole('region', { name: 'Make a Team' })).toBeNull();
    expect(screen.queryByRole('table')).toBeNull();
  });
});
