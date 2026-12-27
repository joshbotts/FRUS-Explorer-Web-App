// Settings ▸ Projects, Research Sessions with its Session Log, Reading, and Data's method appendix
// (PLAN's S17f), each in the app's words, over a stubbed server.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { SessionLog } from '../api/research';
import type { ProjectList } from '../api/types';
import { said } from '../test/access';
import { preferences } from '../test/research';
import { exportContents, me, sent } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { typedIn } from '../test/saving';
import { fieldKey } from '../shell/unsaved';
import { activityText, sessionLength, summaryText } from './SessionsSettings';
import { resetPreferences } from './preferences';
import { resetStyleOffer } from './syncedPreferences';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const grain = 'A0000000-0000-4000-8000-000000000001';
const berlin = 'A0000000-0000-4000-8000-000000000002';
const projects: ProjectList = {
  total: 2,
  items: [
    { id: berlin, name: 'Berlin', researchQuestion: 'How did the wall go up?', tally: 'No notes or collections yet' },
    { id: grain, name: 'Grain', tally: '1 note' },
  ],
  activeProjectId: grain,
};

const log: SessionLog = {
  sessions: [
    {
      id: 'S1',
      startedAt: '2026-10-23T23:40:00.000Z',
      endedAt: '2026-10-23T23:50:00.000Z',
      duration: 600,
      activityCount: 2,
      isOngoing: true,
      activities: [
        { id: 'A1', kind: 'documentOpen', timestamp: '2026-10-23T23:40:00.000Z', volumeId: 'frus1961-63v06', documentId: 'd1' },
        { id: 'A2', kind: 'search', timestamp: '2026-10-23T23:50:00.000Z', query: 'wheat', resultCount: 1 },
      ],
    },
  ],
  loadedActivities: 2,
  totalActivities: 2,
  pageLimit: 1000,
  hasMore: false,
  summary: { sessionCount: 1, isSessionCountExact: true, eventCount: 3, lastSessionStart: '2026-10-23T23:40:00.000Z' },
};

describe('Settings ▸ Projects', () => {
  it('lists the projects in the reader’s own order with their tallies, chooses the active one, and moves one', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/projects': projects,
      '/api/v1/me/preferences': preferences,
      '/api/v1/me/tags': { total: 1, items: [{ id: 'T1', name: 'Wheat' }] },
      '/api/v1/me/volume-scopes': { total: 0, items: [] },
      'PUT /api/v1/me/active-project': (_: URL, init?: RequestInit) => ({ projectId: sent(init).body.projectId ?? undefined }),
      'PATCH /api/v1/me/preferences': (_: URL, init?: RequestInit) => ({ ...preferences, ...sent(init).body }),
    });
    const user = userEvent.setup();
    renderAt('/settings/projects');
    expect(await screen.findByRole('heading', { level: 1, name: 'Projects' })).toBeTruthy();
    const list = within(await screen.findByRole('region', { name: 'All Projects' }));
    const rows = list.getAllByRole('button').filter((button) => button.classList.contains('settings-row'));
    expect(rows.map((row) => row.textContent)).toEqual(['BerlinNo notes or collections yetHow did the wall go up?›', 'Grain1 note · active›']);
    expect(
      screen.getByText(
        'The app files your new notes, collections, Archives Visits, summaries, and history under the active project. Your lists still show everything, whichever project is active. In Global Context, new work belongs to no project.',
      ),
    ).toBeTruthy();
    expect(within(screen.getByRole('region', { name: 'Related' })).getByText('1 tag')).toBeTruthy();

    await user.selectOptions(screen.getByRole('combobox', { name: 'Active Project' }), berlin);
    await waitFor(() => expect(fetch.mock.calls.some(([url, init]) => String(url).endsWith('/active-project') && sent(init).body.projectId === berlin)).toBe(true));
    await user.click(list.getByRole('button', { name: 'Move to Top: Grain' }));
    await waitFor(() =>
      expect(fetch.mock.calls.some(([url, init]) => String(url).endsWith('/preferences') && JSON.stringify(sent(init).body) === JSON.stringify({ projectOrder: [grain, berlin] }))).toBe(true),
    );
    await waitFor(() => expect(said()).toBe('Moved to 1 of 2.'));
  });

  it('leaves a reader who has gone on from a project where they are when its move is answered (S36c)', async () => {
    const waiting: (() => void)[] = [];
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/projects': projects,
      '/api/v1/me/preferences': preferences,
      'PATCH /api/v1/me/preferences': (_: URL, init?: RequestInit) =>
        new Promise((resolve) => waiting.push(() => resolve({ ...preferences, ...sent(init).body }))),
    });
    const user = userEvent.setup();
    renderAt('/settings/projects');
    await user.click(await screen.findByRole('button', { name: 'Move to Top: Grain' }));
    await waitFor(() => expect(waiting).toHaveLength(1));
    const add = screen.getByRole('button', { name: 'New Project…' });
    add.focus();
    waiting[0]!();
    await waitFor(() => expect(said()).toBe('Moved to 1 of 2.'));
    await new Promise((resolve) => setTimeout(resolve, 100));
    expect(document.activeElement).toBe(add);
  });

  it('makes a project with New Project…, and deletes one after asking, as the app’s editor does', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/projects': projects,
      '/api/v1/me/preferences': preferences,
      'POST /api/v1/me/projects': (_: URL, init?: RequestInit) => ({ id: 'A0000000-0000-4000-8000-000000000003', name: sent(init).body.name }),
      [`DELETE /api/v1/me/projects/${berlin}`]: null,
    });
    const user = userEvent.setup();
    renderAt('/settings/projects');
    await user.click(await screen.findByRole('button', { name: 'New Project…' }));
    const editor = within(await screen.findByRole('dialog', { name: 'New Project' }));
    expect(editor.queryByRole('button', { name: 'Delete Project' })).toBeNull();
    await user.type(editor.getByRole('textbox', { name: 'Project name' }), 'Suez');
    await user.click(editor.getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(fetch.mock.calls.some(([url, init]) => String(url).endsWith('/me/projects') && init?.method === 'POST' && sent(init).body.name === 'Suez')).toBe(true));
    await waitFor(() => expect(said()).toBe('Added Suez.'));

    await user.click(await screen.findByRole('button', { name: /^Berlin/ }));
    const edit = within(await screen.findByRole('dialog', { name: 'Edit Project' }));
    expect(edit.getByText(/Merging moves everything filed here into the project you choose/)).toBeTruthy();
    await user.click(edit.getByRole('button', { name: 'Delete Project' }));
    // The question names the project, and says what goes with it and what stays.
    const ask = within(await screen.findByRole('alertdialog', { name: 'Delete “Berlin”?' }));
    expect(
      ask.getByText(
        'Its research question and focus settings go with it. Your notes, collections, Archives Visits, summaries, and history stay, but they no longer belong to this project.',
      ),
    ).toBeTruthy();
    // What was typed as its question, and wasn't saved, goes with it, and no other's does.
    const unsaved = typedIn(fieldKey('project', berlin, 'researchQuestion'), fieldKey('project', 'another', 'researchQuestion'));
    await user.click(ask.getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(fetch.mock.calls.some(([url, init]) => String(url).endsWith(`/projects/${berlin}`) && init?.method === 'DELETE')).toBe(true));
    await waitFor(() => expect(said()).toBe('Deleted Berlin.'));
    expect(unsaved()).toEqual([fieldKey('project', 'another', 'researchQuestion')]);
  });

  it('sets aside a question typed on Project Home that wasn’t saved as it is written here, and then lets go of it, and not as the name is', async () => {
    const setAside: string[][] = [];
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/projects': projects,
      '/api/v1/me/preferences': preferences,
      [`PATCH /api/v1/me/projects/${berlin}`]: (_: URL, init?: RequestInit) => {
        setAside.push(unsaved.setAside());
        return { ...projects.items[0], ...sent(init).body };
      },
    });
    const user = userEvent.setup();
    const question = fieldKey('project', berlin, 'researchQuestion');
    const unsaved = typedIn(question);
    renderAt('/settings/projects');
    const saves = async (label: string, words: string) => {
      await user.click(await screen.findByRole('button', { name: /^Berlin/ }));
      const editor = within(await screen.findByRole('dialog', { name: 'Edit Project' }));
      await user.type(editor.getByRole('textbox', { name: label }), words);
      await user.click(editor.getByRole('button', { name: 'Save' }));
      await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    };
    await saves('Project name', ', 1961');
    expect(unsaved()).toEqual([question]);
    await saves('Research question', ' Why then?');
    expect([unsaved(), setAside]).toEqual([[], [[], [question]]]);
    expect(fetch.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => Object.keys(sent(init).body as object))).toEqual([['name'], ['researchQuestion']]);
  });

  it('merges a project into the one chosen, and says so (S36c)', async () => {
    let merged = false;
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/projects': () => (merged ? { ...projects, total: 1, items: projects.items.slice(1) } : projects),
      '/api/v1/me/preferences': preferences,
      [`POST /api/v1/me/projects/${berlin}/merge`]: () => {
        merged = true;
        return projects.items[1];
      },
    });
    const user = userEvent.setup();
    renderAt('/settings/projects');
    await user.click(await screen.findByRole('button', { name: /^Berlin/ }));
    await user.click(within(await screen.findByRole('dialog', { name: 'Edit Project' })).getByRole('button', { name: 'Merge into Another Project…' }));
    const merge = within(await screen.findByRole('dialog', { name: 'Merge Project' }));
    expect(
      merge.getByText(
        'The app moves every note, collection, Archives Visit, summary, and history entry in “Berlin” to the project you choose. Then it deletes “Berlin,” with its research question and focus settings.',
      ),
    ).toBeTruthy();
    const unsaved = typedIn(fieldKey('project', berlin, 'researchQuestion'), fieldKey('project', projects.items[1]!.id, 'researchQuestion'));
    await user.click(merge.getByRole('radio', { name: 'Grain' }));
    await user.click(merge.getByRole('button', { name: 'Merge' }));
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(unsaved()).toEqual([fieldKey('project', projects.items[1]!.id, 'researchQuestion')]);
    expect(fetch.mock.calls.some(([url]) => String(url).endsWith(`/projects/${berlin}/merge`))).toBe(true);
    await waitFor(() => expect(said()).toBe('Merged Berlin into Grain.'));
  });
});

describe('Settings ▸ Research Sessions', () => {
  it('turns logging off, summarizes the trail, and deletes it after asking, naming every event', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/preferences': preferences,
      '/api/v1/me/history/sessions': log,
      'PATCH /api/v1/me/preferences': (_: URL, init?: RequestInit) => ({ ...preferences, ...sent(init).body }),
      'DELETE /api/v1/me/history': { visits: 1, searches: 2, exports: 0 },
    });
    const user = userEvent.setup();
    renderAt('/settings/sessions');
    const logging = await screen.findByRole('switch', { name: 'Log Research Sessions' });
    expect((logging as HTMLInputElement).checked).toBe(true);
    expect(screen.getByRole('link', { name: /^Session Log/ }).textContent).toContain('1 session · 3 events · last Oct 23, 2026');
    await user.click(logging);
    await waitFor(() => expect(fetch.mock.calls.some(([url, init]) => String(url).endsWith('/preferences') && sent(init).body?.researchLoggingEnabled === false)).toBe(true));
    await user.click(screen.getByRole('button', { name: 'Delete Recorded Sessions…' }));
    const ask = within(await screen.findByRole('alertdialog', { name: 'Delete Recorded Sessions?' }));
    expect(
      ask.getByText(
        'The app permanently deletes 3 events: every document you opened, every search you ran, and every collection you exported. Your notes, highlights, tags, and collections are kept.',
      ),
    ).toBeTruthy();
    // The records are on this server, which keeps nothing on a device or in iCloud.
    expect(document.body.textContent).not.toMatch(/this device|iCloud/);
    await user.click(ask.getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(fetch.mock.calls.some(([url, init]) => String(url).endsWith('/me/history') && init?.method === 'DELETE')).toBe(true));
  });

  it('draws the Session Log’s sessions and rows as the app’s', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/me/preferences': preferences, '/api/v1/me/history/sessions': log });
    renderAt('/settings/sessions/log');
    expect(await screen.findByRole('heading', { level: 1, name: 'Session Log' })).toBeTruthy();
    // The way back is to another page than this one, and isn't given as the current page (S36c).
    const back = screen.getAllByRole('link', { name: 'Research Sessions' }).find((link) => link.closest('.back'))!;
    expect(back.getAttribute('href')).toBe('/settings/sessions');
    expect(back.getAttribute('aria-current')).toBeNull();
    expect(await screen.findByText('October 23, 2026')).toBeTruthy();
    expect(screen.getByText(/Ongoing · 2 events/)).toBeTruthy();
    expect(activityText(log.sessions[0]!.activities[1]!)).toBe('“wheat” — 1 result');
    expect(activityText({ id: 'E', kind: 'export', timestamp: '', format: 'zotero-api', documentCount: 3 })).toBe('Exported zotero-api — 3 documents');
    expect(sessionLength({ ...log.sessions[0]!, isOngoing: false, duration: 3_725 })).toBe('1h 2m');
    expect(sessionLength({ ...log.sessions[0]!, isOngoing: false, duration: 1 })).toBe('1s');
    expect(sessionLength({ ...log.sessions[0]!, isOngoing: false, duration: 0.9 })).toBeUndefined();
    expect(activityText({ id: 'E', kind: 'export', timestamp: '', collectionName: 'Berlin', documentCount: 1_200 })).toBe('Exported Berlin — 1,200 documents');
    expect(summaryText({ sessionCount: 0, isSessionCountExact: true, eventCount: 0 })).toBe('Nothing recorded yet');
    expect(summaryText({ sessionCount: 1000, isSessionCountExact: false, eventCount: 1, lastSessionStart: '2026-10-23T10:00:00.000Z' }, new Date('2026-10-23T12:00:00.000Z')))
      .toMatch(/^at least 1,000 sessions · 1 event · last today /);
  });
});

describe('a session of a single activity', () => {
  it('says no length, where it lasted no second, as the app’s row leaves it out', async () => {
    const alone = { ...log.sessions[0]!, isOngoing: false, duration: 0, activityCount: 1, activities: [] };
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/me/preferences': preferences, '/api/v1/me/history/sessions': { ...log, sessions: [alone] } });
    renderAt('/settings/sessions/log');
    const caption = (await screen.findByText('October 23, 2026')).parentElement?.querySelector('.caption');
    expect(caption?.textContent).toMatch(/^\d{1,2}:\d{2}\s[AP]M · 1 event$/);
  });
});

describe('the Session Log’s Show More (S36c)', () => {
  it('says how much more it shows, and gives the focus to the first session the last of it brings', async () => {
    const session = (n: number) => ({ ...log.sessions[0]!, id: `S${n}`, startedAt: `2026-10-2${n}T12:00:00.000Z`, isOngoing: false, activities: [] });
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/preferences': preferences,
      '/api/v1/me/history/sessions': (url: URL) => {
        const pages = Number(url.searchParams.get('limit')) / 1000;
        return { ...log, sessions: [4, 3, 2].slice(0, pages).map(session), loadedActivities: pages * 1000, totalActivities: 3000, hasMore: pages < 3 };
      },
    });
    const user = userEvent.setup();
    renderAt('/settings/sessions/log');
    (await screen.findByRole('button', { name: 'Show More' })).focus();
    await user.keyboard('{Enter}');
    await waitFor(() => expect(said()).toBe('Showing the most recent 2,000 of 3,000 events.'), { timeout: 2_000 });
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Show More' }));
    await user.keyboard('{Enter}');
    await waitFor(() => expect(screen.queryByRole('button', { name: 'Show More' })).toBeNull());
    await waitFor(() => expect(document.activeElement?.textContent).toContain('October 22, 2026'));
  });
});

describe('Settings ▸ Reading', () => {
  it('sets the mode documents open in and the citation style, the user’s own', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/preferences': preferences,
      'PATCH /api/v1/me/preferences': (_: URL, init?: RequestInit) => ({ ...preferences, ...sent(init).body }),
    });
    const user = userEvent.setup();
    renderAt('/settings/reading');
    const mode = (await screen.findByRole('combobox', { name: 'Open Documents In' })) as HTMLSelectElement;
    expect(mode.value).toBe('rememberLast');
    await user.selectOptions(mode, 'research');
    await user.selectOptions(screen.getByRole('combobox', { name: 'Citation Style' }), 'chicago');
    await waitFor(() => {
      const bodies = fetch.mock.calls.filter(([url, init]) => String(url).endsWith('/preferences') && init?.method === 'PATCH').map(([, init]) => sent(init).body);
      expect(bodies).toEqual([{ defaultDocumentMode: 'research' }, { citationStyle: 'chicago' }]);
    });
  });

  it('gives the server the style this browser kept before S17f once for the browser, not again to another user', async () => {
    resetPreferences();
    window.localStorage.removeItem('frus.citationStyle.offered');
    window.localStorage.setItem('frus.citationStyle', 'turabian');
    resetStyleOffer();
    const answers = {
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/preferences': preferences,
      'PATCH /api/v1/me/preferences': (_: URL, init?: RequestInit) => ({ ...preferences, ...sent(init).body }),
    };
    const patches = (fetch: ReturnType<typeof stubServer>) =>
      fetch.mock.calls.filter(([url, init]) => String(url).endsWith('/preferences') && init?.method === 'PATCH').map(([, init]) => sent(init).body);
    const first = stubServer(answers);
    renderAt('/settings/reading');
    await waitFor(() => expect(patches(first)).toEqual([{ citationStyle: 'turabian' }]));
    cleanup();
    // Another page, for a user whose server holds no style either: the browser's has had its chance.
    resetStyleOffer();
    const second = stubServer(answers);
    renderAt('/settings/reading');
    // The browser's last style until the user's is read, then theirs, none chosen.
    const style = (await screen.findByRole('combobox', { name: 'Citation Style' })) as HTMLSelectElement;
    await waitFor(() => expect(style.value).toBe('historyAtState'));
    await new Promise((resolve) => setTimeout(resolve, 50));
    expect(patches(second)).toEqual([]);
    window.localStorage.removeItem('frus.citationStyle');
  });

  it('shows a choice before the server answers it, and the server’s copy again when it refuses one', async () => {
    let answer: (given: unknown) => void = () => {};
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/preferences': preferences,
      'PATCH /api/v1/me/preferences': () => new Promise((resolve) => (answer = resolve)),
    });
    const user = userEvent.setup();
    renderAt('/settings/reading');
    const style = (await screen.findByRole('combobox', { name: 'Citation Style' })) as HTMLSelectElement;
    await user.selectOptions(style, 'chicago');
    expect(style.value).toBe('chicago');
    answer(new ProblemAnswer(400, 'INVALID_PREFERENCE', 'No such style.'));
    await waitFor(() => expect(style.value).toBe('historyAtState'));
  });
});

describe('Settings ▸ Data’s method appendix', () => {
  it('offers the kit’s Markdown and CSV once a search is recorded, and the app’s line before', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/me/export/contents': exportContents({ SearchHistoryEntry: 4 }), '/api/v1/me/notes': { total: 0, items: [] } });
    renderAt('/settings/data');
    const markdown = await screen.findByRole('link', { name: 'Markdown table (frus-query-log.md)' });
    expect(markdown.getAttribute('href')).toMatch(/^\/api\/v1\/me\/history\/appendix\?format=markdown&timeZone=/);
    expect(screen.getByRole('link', { name: 'CSV (frus-query-log.csv)' }).getAttribute('download')).toBe('frus-query-log.csv');
    expect(screen.getByText(/^Every search the app recorded, in a Markdown table and a CSV\./)).toBeTruthy();
    cleanup();
    stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/me/export/contents': exportContents(), '/api/v1/me/notes': { total: 0, items: [] } });
    renderAt('/settings/data');
    expect(await screen.findByText('No searches recorded yet.')).toBeTruthy();
  });
});
