// Settings ▸ Members and the erasure in Settings ▸ Data (PLAN's S39c), in a team's space: the members with their roles, for each
// of them; a manager's adding, setting a role and taking one out, each refusal said; the only manager, who has neither another
// role nor a way out, and is told why; leaving, which takes all of the team's off the page; and what the team holds erased, after
// a question. This file's page is in the team's space from the first, as a page is for as long as it lives.
import { act, cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { ResearchHoldings } from '../api/admin';
import { forgetTheReader } from '../api/reader';
import { type SpaceRole, spacesQuery } from '../api/spaces';
import { type Team, type TeamMember, teamQuery } from '../api/team';
import type { Me } from '../api/types';
import { copy } from '../copy';
import { heldOff } from '../test/access';
import { framesPass, gate } from '../test/held';
import { exportContents, me } from '../test/notes';
import { preferences } from '../test/research';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { saving } from '../test/saving';

const cuba = vi.hoisted(() => {
  const id = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
  window.history.replaceState(null, '', `/teams/${id}/settings/members`);
  return id;
});
const space = `/api/v1/spaces/${cuba}`;
const words = copy.members;

const [maren, eli, vida]: TeamMember[] = [
  { id: 'maren', displayName: 'Maren Voss', role: 'manager' },
  { id: 'eli', displayName: 'eli', role: 'editor' },
  { id: 'vida', displayName: 'Vida Ray', role: 'viewer' },
] as const;

/** A server that keeps the team, with `members`, as `reader` reads it; `answers` stands before what it would answer. */
function serving(reader: TeamMember, members: TeamMember[], answers: Record<string, unknown> = {}, auth: Me['auth'] = 'local') {
  const kept = { members };
  const role = () => kept.members.find(({ id }) => id === reader.id)?.role;
  const gone = new ProblemAnswer(404, 'SPACE_NOT_FOUND', `You are a member of no space with the id ${cuba}.`);
  const team = (): Team | ProblemAnswer => (role() ? { id: cuba, name: 'Cuba Desk', kind: 'team', role: role()!, members: kept.members } : gone);
  const fetch = stubServer({
    '/readyz': ready,
    '/api/v1/auth/session': { auth, signedIn: true },
    '/api/v1/me': { ...me, userId: reader.id, displayName: reader.displayName, auth, roles: ['reader'] },
    '/api/v1/me/spaces': () => ({ spaces: role() ? [{ id: cuba, name: 'Cuba Desk', kind: 'team', role: role() }] : [] }),
    '/api/v1/me/preferences': preferences,
    [space]: team,
    [`POST ${space}/members`]: (_url: URL, init?: RequestInit) => {
      const sent = JSON.parse(String(init?.body)) as { member: string; role: SpaceRole };
      const held = kept.members.find(({ id }) => id === sent.member);
      const member = { id: sent.member, displayName: held?.displayName ?? sent.member, role: sent.role };
      kept.members = [...kept.members.filter(({ id }) => id !== sent.member), member].sort((a, b) => a.id.localeCompare(b.id));
      return team();
    },
    ...Object.fromEntries(
      ['maren', 'eli', 'vida'].map((id) => [
        `DELETE ${space}/members/${id}`,
        () => {
          kept.members = kept.members.filter((member) => member.id !== id);
          return new Response(null, { status: 204 });
        },
      ]),
    ),
    [`POST ${space}/leave`]: () => {
      kept.members = kept.members.filter(({ id }) => id !== reader.id);
      return new Response(null, { status: 204 });
    },
    ...answers,
  });
  return { fetch, kept };
}

const sent = (fetch: ReturnType<typeof stubServer>) =>
  fetch.mock.calls
    .filter(([, init]) => (init?.method ?? 'GET') !== 'GET')
    .map(([url, init]) => [init!.method, new URL(url, 'http://localhost').pathname.replace(space, ''), init!.body === undefined ? undefined : JSON.parse(String(init!.body))]);

const list = () => screen.findByRole('table', { name: 'The members of Cuba Desk, by name' });
/** The members as the list has them, each cell's words, a menu's by the role it shows. */
const rows = (table: HTMLElement) =>
  within(table)
    .getAllByRole('row')
    .slice(1)
    .map((row) => [...row.children].map((cell) => (cell.querySelector('select') ? `[${cell.querySelector('select')!.selectedOptions[0]!.text}]` : cell.textContent)));

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  window.localStorage.clear();
  window.sessionStorage.clear();
  vi.unstubAllGlobals();
});

describe('Settings ▸ Members', () => {
  it.each([
    [eli!, 'eli, you', 'Editor'],
    [vida!, 'Vida Ray (vida), you', 'Viewer'],
  ])('shows every member who is in the team, and in what role, and how to leave it, and offers %o nothing else', async (reader, name, role) => {
    serving(reader, [eli!, maren!, vida!]);
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    expect(rows(table).filter(([each]) => each === name)).toEqual([[name, role]]);
    expect(rows(table).map(([each]) => each!.replace(', you', ''))).toEqual(['eli', 'Maren Voss (maren)', 'Vida Ray (vida)']);
    expect(document.title).toBe('Members – Cuba Desk – FRUS Explorer for Teams');
    const pane = within(screen.getByRole('main'));
    expect(pane.getAllByRole('button').map((button) => button.getAttribute('aria-label') ?? button.textContent)).toEqual(['Leave Cuba Desk']);
    expect(pane.queryByRole('combobox')).toBeNull();
    expect(pane.queryByRole('textbox')).toBeNull();
    // Every role is said, for each to know who may do what.
    expect(pane.getByText(words.roles)).toBeTruthy();
    // First of the team's panes.
    const teams = within(pane.getByRole('list', { name: 'Cuba Desk' }));
    expect(teams.getAllByRole('link')[0]!.textContent).toBe('Members');
    expect(teams.getAllByRole('link')[0]!.getAttribute('aria-current')).toBe('page');
  });

  it('lets a manager add someone, in the role they choose, the list and the field ready for the next', async () => {
    const { fetch } = serving(maren!, [maren!, vida!]);
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    const add = within(screen.getByRole('region', { name: 'Add a Member' }));
    const field = add.getByLabelText('Name');
    expect(document.getElementById(field.getAttribute('aria-describedby')!)!.textContent).toBe(words.addLocal);
    await userEvent.type(field, ' eli ');
    await userEvent.selectOptions(add.getByLabelText('Role'), 'Editor');
    await userEvent.click(add.getByRole('button', { name: 'Add Member' }));
    expect(await screen.findByText('Added eli as an editor.')).toBeTruthy();
    // Someone the page doesn't show in the team, which the server holds the change to.
    expect(sent(fetch)).toEqual([['POST', '/members', { member: 'eli', role: 'editor', held: 'none' }]]);
    await waitFor(() => expect(rows(table).map(([name]) => name)).toEqual(['eli', 'Maren Voss (maren), you', 'Vida Ray (vida)']));
    expect((field as HTMLInputElement).value).toBe('');
    expect((add.getByLabelText('Role') as HTMLSelectElement).value).toBe('viewer');
    expect(document.activeElement).toBe(field);
  });

  it('keeps a name begun while the one before it is on its way', async () => {
    const answer = gate();
    const { kept } = serving(maren!, [maren!], {
      [`POST ${space}/members`]: async () => {
        await answer.opened;
        kept.members = [eli!, maren!];
        return { id: cuba, name: 'Cuba Desk', kind: 'team', role: 'manager', members: kept.members };
      },
    });
    renderAt('/settings/members', { askSession: true });
    await list();
    const add = within(screen.getByRole('region', { name: 'Add a Member' }));
    const field = add.getByLabelText<HTMLInputElement>('Name');
    await userEvent.selectOptions(add.getByLabelText('Role'), 'Editor');
    await userEvent.type(field, 'eli{Enter}');
    await userEvent.clear(field);
    await userEvent.type(field, 'otis');
    answer.open();
    expect(await screen.findByText('Added eli as an editor.')).toBeTruthy();
    expect([field.value, add.getByLabelText<HTMLSelectElement>('Role').value]).toEqual(['otis', 'editor']);
  });

  it('says why someone can’t be added, whom the server doesn’t hold or who is in the team, and changes nothing', async () => {
    const detail = 'member: There is no account named otis.';
    const { fetch } = serving(maren!, [maren!, vida!], { [`POST ${space}/members`]: new ProblemAnswer(400, 'INVALID_FIELD', detail) });
    renderAt('/settings/members', { askSession: true });
    await list();
    const add = within(screen.getByRole('region', { name: 'Add a Member' }));
    const field = add.getByLabelText('Name');
    await userEvent.type(field, 'vida{Enter}');
    // The server would make Vida, a viewer, whatever the form says.
    expect(add.getByRole('alert').textContent).toBe('Vida Ray (vida) is already in the team. Set their role in the list.');
    expect(sent(fetch)).toEqual([]);
    expect(document.activeElement).toBe(field);
    await userEvent.clear(field);
    expect(add.queryByRole('alert')).toBeNull();
    await userEvent.type(field, 'otis{Enter}');
    expect(await add.findByText(detail)).toBeTruthy();
    expect((field as HTMLInputElement).value).toBe('otis');
    expect(document.activeElement).toBe(field);
  });

  it('says, behind a proxy, that someone can be added before they first sign in', async () => {
    serving(maren!, [maren!], {}, 'header');
    renderAt('/settings/members', { askSession: true });
    await list();
    const field = within(screen.getByRole('region', { name: 'Add a Member' })).getByLabelText('Name');
    expect(document.getElementById(field.getAttribute('aria-describedby')!)!.textContent).toBe(words.addHeader);
  });

  it('lets a manager set a member’s role, once it is another, and says a refusal, the role then as it was', async () => {
    const answer = gate();
    let refuse = false;
    const { fetch, kept } = serving(maren!, [eli!, maren!], {
      [`POST ${space}/members`]: async (_url: URL, init?: RequestInit) => {
        await answer.opened;
        if (refuse) return new ProblemAnswer(503, 'USER_STORE_BUSY', 'The server is busy.');
        kept.members = [{ ...eli!, role: (JSON.parse(String(init!.body)) as { role: SpaceRole }).role }, maren!];
        return { id: cuba, name: 'Cuba Desk', kind: 'team', role: 'manager', members: kept.members };
      },
    });
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    const [menu, button] = [() => within(table).getByRole('combobox', { name: 'Role of eli' }) as HTMLSelectElement, () => within(table).getByRole('button', { name: 'Set Role of eli' })];
    expect(heldOff(button())).toBe(true);
    await userEvent.selectOptions(menu(), 'Viewer');
    expect(sent(fetch)).toEqual([]);
    await userEvent.click(button());
    // One request, however often it is pressed.
    expect(heldOff(button())).toBe(true);
    await userEvent.click(button());
    answer.open();
    expect(await screen.findByText('eli is now a viewer.')).toBeTruthy();
    expect(sent(fetch)).toEqual([['POST', '/members', { member: 'eli', role: 'viewer', held: 'editor' }]]);
    expect(menu().value).toBe('viewer');
    expect(document.activeElement).toBe(button());

    refuse = true;
    await userEvent.selectOptions(menu(), 'Manager');
    await userEvent.click(button());
    expect(await screen.findByText('The server is busy.')).toBeTruthy();
    expect(screen.queryByText('eli is now a viewer.')).toBeNull();
    await waitFor(() => expect(menu().value).toBe('viewer'));
  });

  it('follows a manager who gives themself another role, and says so over the page', async () => {
    const { fetch } = serving(maren!, [{ ...eli!, role: 'manager' }, maren!]);
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    await userEvent.selectOptions(within(table).getByRole('combobox', { name: 'Role of Maren Voss (maren)' }), 'Editor');
    await userEvent.click(within(table).getByRole('button', { name: 'Set Role of Maren Voss (maren)' }));
    expect(await screen.findByText(copy.spaces.roleNow.editor('Cuba Desk'))).toBeTruthy();
    expect(rows(table)).toEqual([['eli', 'Manager'], ['Maren Voss (maren), you', 'Editor']]);
    expect(screen.queryByRole('region', { name: 'Add a Member' })).toBeNull();
    // Said once: the pane has nothing of its own to add.
    expect(screen.queryByText('Maren Voss (maren) is now an editor.')).toBeNull();
    expect(sent(fetch)).toEqual([['POST', '/members', { member: 'maren', role: 'editor', held: 'manager' }]]);
    // The button that did it has gone.
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('region', { name: 'The members of Cuba Desk, by name' })));
  });

  it('reads the members again once a change is refused because another manager made one first, and drops what was chosen over it', async () => {
    const detail = 'eli is a viewer of this team now, so nothing was changed.';
    const { fetch, kept } = serving(maren!, [eli!, maren!], {
      [`POST ${space}/members`]: () => {
        kept.members = [{ ...eli!, role: 'viewer' }, maren!];
        return new ProblemAnswer(409, 'MEMBER_CHANGED', detail);
      },
    });
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    await userEvent.selectOptions(within(table).getByRole('combobox', { name: 'Role of eli' }), 'Manager');
    await userEvent.click(within(table).getByRole('button', { name: 'Set Role of eli' }));
    expect(await screen.findByText(detail)).toBeTruthy();
    expect(sent(fetch)).toEqual([['POST', '/members', { member: 'eli', role: 'manager', held: 'editor' }]]);
    // As they stand now, with nothing chosen of them.
    await waitFor(() => expect(rows(table)[0]).toEqual(['eli', '[Viewer]', 'Remove…']));
    expect(heldOff(within(table).getByRole('button', { name: 'Set Role of eli' }))).toBe(true);
  });

  it('drops what was chosen for a member, and not yet set, once another manager has given them another role', async () => {
    const { fetch, kept } = serving(maren!, [eli!, maren!]);
    const { client } = renderAt('/settings/members', { askSession: true });
    const table = await list();
    const menu = () => within(table).getByRole<HTMLSelectElement>('combobox', { name: 'Role of eli' });
    await userEvent.selectOptions(menu(), 'Manager');
    expect(heldOff(within(table).getByRole('button', { name: 'Set Role of eli' }))).toBe(false);
    kept.members = [{ ...eli!, role: 'viewer' }, maren!];
    await act(() => client.invalidateQueries({ queryKey: teamQuery.queryKey }));
    await waitFor(() => expect(menu().value).toBe('viewer'));
    expect(heldOff(within(table).getByRole('button', { name: 'Set Role of eli' }))).toBe(true);
    expect(sent(fetch)).toEqual([]);
  });

  it('reads the members again once the reader’s own role is found to have changed', async () => {
    const { kept } = serving(maren!, [{ ...eli!, role: 'manager' }, maren!]);
    const { client } = renderAt('/settings/members', { askSession: true });
    const table = await list();
    kept.members = [{ ...eli!, role: 'manager' }, { ...maren!, role: 'viewer' }];
    // By the list of teams alone, which every screen's requests have read again.
    await act(() => client.invalidateQueries({ queryKey: spacesQuery.queryKey }));
    await waitFor(() => expect(rows(table)).toEqual([['eli', 'Manager'], ['Maren Voss (maren), you', 'Viewer']]));
  });

  it('shows a removal, a role of the reader’s own and their leaving from the server’s answer on, whatever the lists read after it take', async () => {
    const answer = gate();
    let slow = false;
    const later = async <Answer,>(give: () => Answer) => {
      if (slow) await answer.opened;
      return give();
    };
    const two: TeamMember[] = [{ ...eli!, role: 'manager' }, maren!, vida!];
    const { kept } = serving(maren!, two, {
      [space]: () => later(() => ({ id: cuba, name: 'Cuba Desk', kind: 'team', role: kept.members.find(({ id }) => id === 'maren')!.role, members: kept.members })),
      '/api/v1/me/spaces': () => later(() => ({ spaces: [{ id: cuba, name: 'Cuba Desk', kind: 'team', role: kept.members.find(({ id }) => id === 'maren')?.role ?? 'viewer' }] })),
    });
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    slow = true;
    await userEvent.click(within(table).getByRole('button', { name: 'Remove Vida Ray (vida)' }));
    await userEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: 'Remove' }));
    await waitFor(() => expect(rows(table).map(([name]) => name)).toEqual(['eli', 'Maren Voss (maren), you']));

    await userEvent.selectOptions(within(table).getByRole('combobox', { name: 'Role of Maren Voss (maren)' }), 'Viewer');
    await userEvent.click(within(table).getByRole('button', { name: 'Set Role of Maren Voss (maren)' }));
    expect(await screen.findByText(copy.spaces.roleNow.viewer('Cuba Desk'))).toBeTruthy();

    await userEvent.click(screen.getByRole('button', { name: 'Leave Cuba Desk' }));
    await userEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: 'Leave' }));
    expect(await screen.findByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') })).toBeTruthy();
    answer.open();
  });

  it('counts no manager who can’t sign in, whom it marks, as another who runs the team, and says so', async () => {
    serving(maren!, [{ ...eli!, role: 'manager', cannotSignIn: true }, maren!, { ...vida!, cannotSignIn: true }]);
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    expect(rows(table)).toEqual([
      ['eli, can’t sign in', '[Manager]', 'Remove…'],
      ['Maren Voss (maren), you', 'Manager', ''],
      ['Vida Ray (vida), can’t sign in', '[Viewer]', 'Remove…'],
    ]);
    expect(screen.queryByRole('button', { name: 'Leave Cuba Desk' })).toBeNull();
    expect(screen.getByText(words.onlyManager(true)).textContent).toMatch(/^You’re the team’s only manager who can sign in, and a team always has one\. /);
  });

  it('takes a member out after a question, the focus then on the list, and back on the button where the manager thinks again', async () => {
    const { fetch } = serving(maren!, [eli!, maren!, vida!]);
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    await userEvent.click(within(table).getByRole('button', { name: 'Remove Vida Ray (vida)' }));
    const dialog = await screen.findByRole('alertdialog', { name: 'Remove Vida Ray (vida) from Cuba Desk?' });
    expect(document.getElementById(dialog.getAttribute('aria-describedby')!)!.textContent).toBe(words.removeMessage);
    expect(document.activeElement).toBe(within(dialog).getByRole('button', { name: 'Cancel' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Cancel' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(document.activeElement).toBe(within(table).getByRole('button', { name: 'Remove Vida Ray (vida)' }));
    expect(sent(fetch)).toEqual([]);

    await userEvent.keyboard('{Enter}');
    await userEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: 'Remove' }));
    expect(await screen.findByText('Removed Vida Ray (vida) from Cuba Desk.')).toBeTruthy();
    expect(sent(fetch)).toEqual([['DELETE', '/members/vida', undefined]]);
    expect(rows(table).map(([name]) => name)).toEqual(['eli', 'Maren Voss (maren), you']);
    expect(document.activeElement).toBe(screen.getByRole('region', { name: 'The members of Cuba Desk, by name' }));
  });

  it('keeps the question, and says why, where the member can’t be taken out', async () => {
    const detail = 'eli is not a member of this team.';
    const { kept } = serving(maren!, [eli!, maren!], {
      // Another manager has, since the page read who is in the team.
      [`DELETE ${space}/members/eli`]: () => {
        kept.members = [maren!];
        return new ProblemAnswer(404, 'MEMBER_NOT_FOUND', detail);
      },
    });
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    await userEvent.click(within(table).getByRole('button', { name: 'Remove eli' }));
    const dialog = within(await screen.findByRole('alertdialog'));
    await userEvent.click(dialog.getByRole('button', { name: 'Remove' }));
    expect(await dialog.findByText(detail)).toBeTruthy();
    await waitFor(() => expect(rows(table)).toEqual([['Maren Voss (maren), you', 'Manager', '']]));
    await userEvent.click(dialog.getByRole('button', { name: 'Cancel' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    // Whose button has gone with the row.
    expect(document.activeElement).toBe(screen.getByRole('region', { name: 'The members of Cuba Desk, by name' }));
  });

  it('takes no one out whom another manager has given a role the page doesn’t show, until it shows it', async () => {
    const asked: (string | null)[] = [];
    const { kept } = serving(maren!, [maren!, vida!], {
      [`DELETE ${space}/members/vida`]: (url: URL) => {
        const [held, member] = [url.searchParams.get('held'), kept.members.find(({ id }) => id === 'vida')!];
        asked.push(held);
        if (member.role !== held) return new ProblemAnswer(409, 'MEMBER_CHANGED', 'Vida Ray is a manager of this team now, so nothing was changed.');
        kept.members = [maren!];
        return new Response(null, { status: 204 });
      },
    });
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    await userEvent.click(within(table).getByRole('button', { name: 'Remove Vida Ray (vida)' }));
    kept.members = [maren!, { ...vida!, role: 'manager' }];
    const dialog = within(await screen.findByRole('alertdialog'));
    await userEvent.click(dialog.getByRole('button', { name: 'Remove' }));
    expect(await dialog.findByText(/^Vida Ray is a manager of this team now/)).toBeTruthy();
    await waitFor(() => expect(rows(table)[1]).toEqual(['Vida Ray (vida)', '[Manager]', 'Remove…']));
    await userEvent.click(dialog.getByRole('button', { name: 'Remove' }));
    expect(await screen.findByText('Removed Vida Ray (vida) from Cuba Desk.')).toBeTruthy();
    expect(asked).toEqual(['viewer', 'manager']);
  });

  it('offers no one to take themself out in the list, and the only manager neither another role nor a way out, and says why', async () => {
    const { kept } = serving(maren!, [eli!, maren!]);
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    expect(rows(table)).toEqual([['eli', '[Editor]', 'Remove…'], ['Maren Voss (maren), you', 'Manager', '']]);
    expect(screen.queryByRole('button', { name: 'Leave Cuba Desk' })).toBeNull();
    expect(screen.getByText(words.onlyManager(false)).textContent).toMatch(/^You’re the team’s only manager, /);
    expect(kept.members).toHaveLength(2);

    await userEvent.selectOptions(within(table).getByRole('combobox', { name: 'Role of eli' }), 'Manager');
    await userEvent.click(within(table).getByRole('button', { name: 'Set Role of eli' }));
    expect(await screen.findByRole('button', { name: 'Leave Cuba Desk' })).toBeTruthy();
    expect(screen.queryByText(words.onlyManager(false))).toBeNull();
    expect(rows(table)).toEqual([['eli', '[Manager]', 'Remove…'], ['Maren Voss (maren), you', '[Manager]', '']]);
  });

  it('is left by a member after a question, and then holds nothing more of the team’s, and asks for nothing', async () => {
    const { fetch } = serving(vida!, [maren!, vida!]);
    renderAt('/settings/members', { askSession: true });
    await list();
    await userEvent.click(screen.getByRole('button', { name: 'Leave Cuba Desk' }));
    const dialog = await screen.findByRole('alertdialog', { name: 'Leave Cuba Desk?' });
    expect(document.getElementById(dialog.getAttribute('aria-describedby')!)!.textContent).toBe(words.leaveMessage);
    await userEvent.click(within(dialog).getByRole('button', { name: 'Cancel' }));
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Leave Cuba Desk' }));
    await userEvent.keyboard('{Enter}');
    await userEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: 'Leave' }));
    const heading = await screen.findByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') });
    await waitFor(() => expect(document.activeElement).toBe(heading));
    expect(screen.getByRole('main').textContent).toContain(copy.spaces.leftBody);
    expect(screen.getByRole('main').textContent).not.toContain(copy.spaces.goneBody);
    expect(screen.queryByText(/Maren/)).toBeNull();
    expect(screen.queryByRole('alertdialog')).toBeNull();
    await framesPass();
    expect(sent(fetch)).toEqual([['POST', '/leave', undefined]]);
    // The team isn't asked again once it is left: a browser's console would say it was refused.
    const left = fetch.mock.calls.findIndex(([url]) => String(url).endsWith('/leave'));
    expect(fetch.mock.calls.slice(left + 1).map(([url]) => String(url)).filter((url) => url.includes(space))).toEqual([]);
    cleanup();

    // Whoever is taken out of it on that page later, having been added again, is told so.
    const { kept } = serving(vida!, [maren!, vida!]);
    const { client } = renderAt('/settings/members', { askSession: true });
    await list();
    kept.members = [maren!];
    await act(() => client.invalidateQueries({ queryKey: spacesQuery.queryKey }));
    await screen.findByRole('heading', { level: 1, name: copy.spaces.goneTitle('Cuba Desk') });
    expect(screen.getByRole('main').textContent).toContain(copy.spaces.goneBody);
    expect(screen.getByRole('main').textContent).not.toContain(copy.spaces.leftBody);
  });

  it('says why a manager can’t leave whose last fellow manager went first, and has the page say so from then on', async () => {
    const detail = 'You are the team’s last manager, and a team always has one: make someone else a manager first.';
    const { kept } = serving(maren!, [{ ...eli!, role: 'manager' }, maren!], {
      [`POST ${space}/leave`]: () => {
        kept.members = [eli!, maren!];
        return new ProblemAnswer(409, 'LAST_MANAGER', detail);
      },
    });
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    await userEvent.click(screen.getByRole('button', { name: 'Leave Cuba Desk' }));
    const dialog = within(await screen.findByRole('alertdialog'));
    await userEvent.click(dialog.getByRole('button', { name: 'Leave' }));
    expect(await dialog.findByText(detail)).toBeTruthy();
    await waitFor(() => expect(rows(table)[0]).toEqual(['eli', '[Editor]', 'Remove…']));
    expect(screen.getByText(words.onlyManager(false))).toBeTruthy();
    await userEvent.click(dialog.getByRole('button', { name: 'Cancel' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('heading', { name: words.leave }));
  });

  it('leaves the focus to the list when a row goes that another manager took out', async () => {
    const { kept } = serving(maren!, [eli!, maren!, vida!]);
    renderAt('/settings/members', { askSession: true });
    const table = await list();
    within(table).getByRole('button', { name: 'Remove eli' }).focus();
    kept.members = [maren!, vida!];
    const later = Date.now() + 61_000;
    vi.spyOn(Date, 'now').mockImplementation(() => later);
    document.dispatchEvent(new Event('visibilitychange', { bubbles: true }));
    await waitFor(() => expect(rows(table)).toHaveLength(2));
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('region', { name: 'The members of Cuba Desk, by name' })));
  });
});

describe('Settings ▸ Data in a team’s space', () => {
  const holding = (notes: number): ResearchHoldings => ({
    userId: cuba,
    holdings: [
      { type: 'ResearchNote', table: 'notes', count: notes },
      { type: 'TeamSearchRun', table: 'member_search_runs', count: 2 },
      { type: 'RecordVersion', table: 'record_versions', count: 9 },
    ],
    // The versions kept of its records are counted with them, and are none of their own.
    total: notes + 2,
  });
  const data = { [`${space}/export/contents`]: exportContents({ ResearchNote: 3 }), [`${space}/notes`]: { total: 3, limit: 1, offset: 0, items: [] } };

  it('has the export, the import and the erasure for a manager, and tells the others whose they are', async () => {
    serving(maren!, [maren!], data);
    renderAt('/settings/data', { askSession: true });
    expect(await screen.findByRole('button', { name: 'Export as JSON' })).toBeTruthy();
    expect(screen.getByRole('button', { name: 'Import' })).toBeTruthy();
    expect(screen.getByRole('button', { name: 'Erase Research…' })).toBeTruthy();
    for (const reader of [eli!, vida!]) {
      // Another's page.
      cleanup();
      forgetTheReader();
      serving(reader, [maren!, reader], data);
      renderAt('/settings/data', { askSession: true });
      expect(await screen.findByText(copy.spaces.managersData)).toBeTruthy();
      expect(within(screen.getByRole('main')).queryAllByRole('button')).toEqual([]);
    }
  });

  it('erases what the team holds after a question that names it, counted again when it changed, and reads everything again', async () => {
    let notes = 3;
    let tries = 0;
    const { fetch } = serving(maren!, [maren!], {
      ...data,
      [`${space}/notes`]: () => ({ total: notes, limit: 1, offset: 0, items: [] }),
      [`${space}/holdings`]: () => holding(notes),
      [`POST ${space}/holdings/erase`]: () => {
        tries += 1;
        if (tries === 1) {
          notes = 4;
          return new ProblemAnswer(409, 'RESEARCH_CHANGED', 'changed');
        }
        const erased = holding(notes);
        notes = 0;
        return erased;
      },
    });
    renderAt('/settings/data', { askSession: true });
    const button = await screen.findByRole('button', { name: 'Erase Research…' });
    // What was typed in one of the team's collections, and wasn't saved, is told of over the page until there is no such collection.
    act(() => void saving('Note', 'The Berlin crisis', { why: 'Eli changed this collection.' }));
    const line = () => screen.queryByRole('region', { name: copy.wordsLeft.region });
    await userEvent.click(button);
    const dialog = await screen.findByRole('alertdialog', { name: 'Erase the research of Cuba Desk?' });
    expect(await within(dialog).findByText('3 Research Notes')).toBeTruthy();
    expect(within(dialog).getAllByRole('listitem').map((item) => item.textContent)).toEqual(['3 Research Notes', '2 Team Search Runs']);
    expect(within(dialog).getByText(copy.spaces.eraseMessage)).toBeTruthy();
    expect(document.activeElement).toBe(within(dialog).getByRole('button', { name: 'Cancel' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Erase' }));
    expect(await within(dialog).findByText(copy.spaces.eraseChanged)).toBeTruthy();
    expect(await within(dialog).findByText('4 Research Notes')).toBeTruthy();
    expect(line()?.textContent).toContain('Eli changed this collection.');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Erase' }));
    expect(await screen.findByText('Erased 6 records of Cuba Desk’s research.')).toBeTruthy();
    expect(line()).toBeNull();
    expect(document.activeElement).toBe(button);
    expect(sent(fetch)).toEqual([3, 4].map((count) => ['POST', '/holdings/erase', { expected: { notes: count, member_search_runs: 2, record_versions: 9 } }]));
    // The page's own count is read again.
    expect(await screen.findByText(copy.dataSettings.empty)).toBeTruthy();
  });

  it('erases nothing where the team holds nothing, and says so', async () => {
    serving(maren!, [maren!], { ...data, [`${space}/holdings`]: { userId: cuba, holdings: [], total: 0 } });
    renderAt('/settings/data', { askSession: true });
    await userEvent.click(await screen.findByRole('button', { name: 'Erase Research…' }));
    const dialog = within(await screen.findByRole('alertdialog'));
    expect(await dialog.findByText('Cuba Desk holds no research on this server.')).toBeTruthy();
    expect(dialog.getAllByRole('button').map((each) => each.textContent)).toEqual(['Cancel']);
  });
});
