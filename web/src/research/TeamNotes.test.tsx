// What the reader's teams have on the document, beside their own notes in the Research rail (PLAN's S40a), in one's own space:
// each team's notes with who wrote each, asked for once for all of them, to read there and to open in the team's space. What the
// rail shows is what the reader may read now: nothing of a team they are known to have left, nothing read before a reading that
// failed, and nothing kept from the last time, nor on a page the browser kept whole. Someone in no team has none of it, and asks
// for exactly what they did before.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { signedIn, signIn } from '../api/auth';
import { counted } from '../api/changes';
import type { DocumentTeamNotes, NotesOfTeam, TeamNote } from '../api/teamNotes';
import type { Me } from '../api/types';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { resetPreferences } from '../settings/preferences';
import { browser } from '../shell/leaving';
import { hearing, said } from '../test/access';
import { gate } from '../test/held';
import { me, noteSummary } from '../test/notes';
import { preferences } from '../test/research';
import { coverage, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { countedElsewhere, eli as eliHere, sharedBrowser, vida as vidaHere } from '../test/sharedBrowser';

const volume = 'frus1961-63v06';
const cuba = { id: 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061', name: 'Cuba Desk', kind: 'team', role: 'editor' };
const berlin = { id: 'team-0a1b2c3d-4e5f-4061-8273-94a5b6c7d8e9', name: 'Berlin Desk', kind: 'team', role: 'viewer' };
const aden = { id: 'team-9f8e7d6c-5b4a-4938-8271-605f4e3d2c1b', name: 'Aden Desk', kind: 'team', role: 'viewer' };
const eli: Me = { ...me, userId: 'eli', displayName: 'Eli', auth: 'local', roles: ['reader'] };
const maren = { id: 'maren', name: 'Maren' };
const vida = { id: 'vida', name: 'Vida' };
/** The day each of these notes changed last, and the time the tests read them at. */
const [changed, now] = ['2026-12-20T15:04:00.000Z', new Date('2026-12-22T17:04:00.000Z')];

const id = (letter: string) => `${letter}0000000-0000-4000-8000-000000000000`;

function teamNote(letter: string, bodyText: string, fields: Partial<TeamNote> = {}): TeamNote {
  const version = { number: 1, madeBy: maren, madeAt: changed, changedBy: maren, changedAt: changed };
  return { id: id(letter), bodyText, createdAt: changed, lastModified: changed, fromResearchDatabase: false, version, ...fields };
}

const of = (team: typeof cuba, ...notes: TeamNote[]): NotesOfTeam => ({ id: team.id, name: team.name, notes });
const answer = (...teams: NotesOfTeam[]): DocumentTeamNotes => ({ volumeId: volume, documentId: 'd1', teams });

const own = (documentId: string, part: string) => `/api/v1/me/volumes/${volume}/documents/${documentId}/${part}`;
const teamNotes = own('d1', 'team-notes');

/** What a server with accounts answers the reader of two documents, Eli, who is in both teams; the notes are given by a test. */
const answers = {
  '/readyz': ready,
  '/api/v1/auth/session': { auth: 'local', signedIn: true },
  'POST /api/v1/auth/sign-in': eli,
  '/api/v1/me': eli,
  '/api/v1/me/spaces': { spaces: [berlin, cuba] },
  '/api/v1/me/projects': { total: 0, items: [] },
  '/api/v1/me/preferences': preferences,
  '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
  ...Object.fromEntries(
    ['d1', 'd2'].flatMap((documentId) => {
      const document = { documentId, volumeId: volume, header: documentId, displayTitle: `The document ${documentId}`, isEditorialNote: false, inIndex: true };
      const list = { volumeId: volume, documentId, items: [] };
      return [
        [`/api/v1/volumes/${volume}/documents/${documentId}`, { document, canonicalURL: '', teiAvailable: true, ...(documentId === 'd1' ? { next: { documentId: 'd2', readable: true } } : {}) }],
        [`/api/v1/volumes/${volume}/documents/${documentId}/html`, {}],
        ...['summaries', 'notes', 'tags', 'highlights', 'collections'].map((part) => [own(documentId, part), list]),
      ];
    }),
  ),
};

const rail = () => screen.findByRole('complementary', { name: 'Research' });
const section = (team: string) => screen.findByRole('button', { name: new RegExp(`^Notes in ${team}, `) });
/** The rail's sections, by the names of what opens and closes each. */
const sections = async () =>
  within(await rail())
    .getAllByRole('heading', { level: 3 })
    .map((heading) => within(heading).getByRole('button').getAttribute('aria-label') ?? within(heading).getByRole('button').textContent!.replace(/^[▾▸]/, ''));
/** Each row of a team's, by what it reads. */
const rows = (toggle: HTMLElement) => within(toggle.closest('section')!).queryAllByRole('listitem');
const settle = (time = 50) => act(() => new Promise<void>((done) => setTimeout(done, time)));
/** The window come back to, when what is out of date is read again. */
const comeBack = () => act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
/** And a minute later, when the list of the reader's teams is out of date too. */
const comeBackLater = () => {
  const later = Date.now() + 61_000;
  vi.spyOn(Date, 'now').mockImplementation(() => later);
  comeBack();
};
/** The browser takes the page away and keeps it whole, or brings it back. */
const page = (type: 'pagehide' | 'pageshow') => act(async () => void window.dispatchEvent(Object.assign(new Event(type), { persisted: true })));
/** Whether anything of the page is drawn (leaving.ts). */
const drawn = () => !document.documentElement.classList.contains('undrawn');
/** Watches the page from now on, for whether `text` was drawn at any time until what this gives is called, if only for a frame. */
function watchFor(text: string): () => boolean {
  let was = false;
  const look = () => void (was ||= drawn() && document.body.textContent.includes(text));
  const watch = new MutationObserver(look);
  watch.observe(document, { attributes: true, childList: true, characterData: true, subtree: true });
  return () => {
    look();
    watch.disconnect();
    return was;
  };
}

/** Every request made, by its method and its address, with the space its header names if it names one. */
const asked = (fetch: ReturnType<typeof stubServer>) =>
  fetch.mock.calls.map(([url, init]) => {
    const space = new Headers(init?.headers).get('X-FRUS-Space');
    return `${init?.method ?? 'GET'} ${url}${space === null ? '' : ` in ${space}`}`;
  });

beforeEach(() => {
  resetPreferences();
  window.localStorage.clear();
  vi.spyOn(browser, 'open').mockImplementation(() => {});
});
afterEach(() => {
  vi.useRealTimers();
  cleanup();
  vi.unstubAllGlobals();
  document.documentElement.classList.remove('undrawn');
  Reflect.deleteProperty(Element.prototype, 'scrollIntoView');
});

describe('someone in no team', () => {
  const none = { ...answers, '/api/v1/me/spaces': { spaces: [] } };
  /**
   * What the reader and its rail asked for before there was any of this, as the code of S39a's merge (`dac9f428`) answered this
   * same test; the page itself aside, whose address says how it is drawn.
   */
  const before = [
    'GET /api/v1/auth/session',
    'GET /api/v1/me',
    'GET /api/v1/me/preferences',
    'GET /api/v1/me/projects',
    'GET /api/v1/me/spaces',
    `GET ${own('d1', 'change')}`,
    `GET ${own('d1', 'collections')}`,
    `GET ${own('d1', 'highlights')}`,
    `GET ${own('d1', 'notes')}`,
    `GET ${own('d1', 'summaries')}`,
    `GET ${own('d1', 'tags')}`,
    `GET /api/v1/volumes/${volume}/documents/d1`,
    'GET /api/v1/volumes?limit=1000',
    'GET /readyz',
    'POST /api/v1/me/history/documents',
  ];
  const everything = (fetch: ReturnType<typeof stubServer>) => asked(fetch).filter((line) => !line.includes('/html')).sort();

  it('asks for what they did, each once, with the rail open from the first and opened by its button', async () => {
    let fetch = stubServer(none);
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await rail();
    await settle();
    expect(everything(fetch)).toEqual(before);
    expect(await sections()).toEqual(['Summary', 'Notes', 'Highlights', 'Tags', 'Collections', 'Classification']);
    cleanup();

    fetch = stubServer(none);
    renderAt(`/doc/${volume}/d1`, { askSession: true });
    fireEvent.click(await screen.findByRole('button', { name: 'Research' }));
    await rail();
    await settle();
    expect(everything(fetch)).toEqual(before);
  });

  it('asks again whether they are in a team no sooner than they did, however late the rail is opened', async () => {
    const fetch = stubServer(none);
    renderAt(`/doc/${volume}/d1`, { askSession: true });
    const toggle = await screen.findByRole('button', { name: 'Research' });
    await settle();
    // The list of the teams is out of date after a minute, and is asked for again only as the window is come back to.
    const later = Date.now() + 61_000;
    vi.spyOn(Date, 'now').mockImplementation(() => later);
    fireEvent.click(toggle);
    await rail();
    await settle();
    // The highlights, which the page read as it opened, the rail reads again, as it did.
    expect(everything(fetch)).toEqual([...before, `GET ${own('d1', 'highlights')}`].sort());
  });

  it('nor is it asked again as the rail is opened when it could not be read', async () => {
    const fetch = stubServer({ ...none, '/api/v1/me/spaces': new ProblemAnswer(403, 'NOT_NOW', 'The user store is closed.') });
    renderAt(`/doc/${volume}/d1`, { askSession: true });
    const toggle = await screen.findByRole('button', { name: 'Research' });
    await settle();
    fireEvent.click(toggle);
    await rail();
    await settle();
    expect(everything(fetch)).toEqual(before);
  });

  it('nor on a page the browser kept whole and brings back, which is drawn as soon as it is known to be theirs', async () => {
    const fetch = stubServer(none);
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await rail();
    await settle();
    await page('pagehide');
    const notes = gate();
    // All that the page reads again but who is reading is still to come.
    fetch.mockImplementation(((real) => (url: string, init?: RequestInit) => (/session$|\/me$/.test(url) ? real(url, init) : notes.opened.then(() => real(url, init))))(fetch.getMockImplementation()!));
    await page('pageshow');
    await settle();
    expect(drawn()).toBe(true);
    await act(async () => notes.open());
    await settle();
    expect(asked(fetch).filter((line) => line.includes('team-notes'))).toEqual([]);
  });

  it('nor on a server with no sign-in, which has no teams to ask of', async () => {
    const fetch = stubServer({ ...none, '/api/v1/auth/session': { auth: 'none', signedIn: true }, '/api/v1/me': me });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await rail();
    await settle();
    expect(everything(fetch)).toEqual(before.filter((line) => !line.includes('/me/spaces')));
  });
});

describe('what the reader’s teams have on the document', () => {
  const [first, second, third] = [
    teamNote('A', 'The blockade, in the embassy’s words.\nAsk who drafted it.'),
    teamNote('B', '', { version: { number: 3, madeBy: maren, madeAt: changed, changedBy: vida, changedAt: changed } }),
    teamNote('C', 'Lines from the archive.', { fromResearchDatabase: true, lastModified: null, version: { number: 0, madeBy: null, madeAt: null, changedBy: null, changedAt: null } }),
  ] as [TeamNote, TeamNote, TeamNote];

  it('comes after the reader’s own, under each team’s name, asked for once for all their teams', async () => {
    vi.useFakeTimers({ now, toFake: ['Date'] });
    const mine = noteSummary({ id: id('F'), bodyText: 'My own.' });
    const fetch = stubServer({
      ...answers,
      [own('d1', 'notes')]: { volumeId: volume, documentId: 'd1', items: [mine] },
      [teamNotes]: answer(of(berlin, first), of(cuba, second, third)),
    });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    const cubas = await section('Cuba Desk');
    expect(await sections()).toEqual([
      'Summary',
      'Notes, 1 note',
      'Notes in Berlin Desk, 1 note',
      'Notes in Cuba Desk, 2 notes',
      'Highlights',
      'Tags',
      'Collections',
      'Classification',
    ]);
    // Who wrote each, and changed it last where that was someone else; how long since; and what it says, as it was written.
    const lines = (row: HTMLElement) => [...row.querySelectorAll('p, a')].map((line) => line.textContent);
    expect(rows(await section('Berlin Desk')).map(lines)).toEqual([['Maren · 2 days, 2 hours', first.bodyText, 'Open in Berlin Desk']]);
    expect(rows(cubas).map(lines)).toEqual([
      ['Maren, changed by Vida · 2 days, 2 hours', 'Empty note', 'Open in Cuba Desk'],
      ['Writer not known', 'Lines from the archive.', 'From a research database', 'Open in Cuba Desk'],
    ]);
    // Read here and changed there: a row has the way to its note and nothing else to press, which its words describe.
    expect(within(await rail()).queryByRole('button', { name: /blockade/ })).toBeNull();
    const links = [...rows(await section('Berlin Desk')), ...rows(cubas)].map((row) => within(row).getByRole('link'));
    expect(links.map((link) => link.getAttribute('href'))).toEqual([
      `/teams/${berlin.id}/doc/${volume}/d1?rail=research&researchNote=${first.id}`,
      `/teams/${cuba.id}/doc/${volume}/d1?rail=research&researchNote=${second.id}`,
      `/teams/${cuba.id}/doc/${volume}/d1?rail=research&researchNote=${third.id}`,
    ]);
    expect(document.getElementById(links[0]!.getAttribute('aria-describedby')!)!.textContent).toBe(first.bodyText);
    await settle();
    expect(asked(fetch).filter((line) => line.includes('team-notes') || line.includes('/spaces/') || line.includes(' in '))).toEqual([`GET ${teamNotes}`]);
  });

  it('is nothing at all where none has a note, and names only a team that has', async () => {
    let given = answer();
    stubServer({ ...answers, [teamNotes]: () => given });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await rail();
    await settle();
    expect(await sections()).toEqual(['Summary', 'Notes', 'Highlights', 'Tags', 'Collections', 'Classification']);
    expect((await rail()).textContent).not.toMatch(/Desk|team/i);
    given = answer(of(cuba, first));
    comeBack();
    await section('Cuba Desk');
    expect((await rail()).textContent).not.toContain('Berlin Desk');
  });

  it('is open until the reader folds it, each team’s by itself, and then as they left it, on another document and another day', async () => {
    stubServer({
      ...answers,
      [teamNotes]: answer(of(berlin, first), of(cuba, second)),
      [own('d2', 'team-notes')]: { ...answer(of(berlin, second), of(cuba, first)), documentId: 'd2' },
    });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    const [berlins, cubas] = [await section('Berlin Desk'), await section('Cuba Desk')];
    expect([berlins, cubas].map((toggle) => toggle.getAttribute('aria-expanded'))).toEqual(['true', 'true']);
    fireEvent.click(cubas);
    expect(cubas.getAttribute('aria-expanded')).toBe('false');
    expect([rows(berlins).length, rows(cubas).length]).toEqual([1, 0]);
    fireEvent.click(screen.getByRole('link', { name: /Next/ }));
    await waitFor(async () => expect(rows(await section('Berlin Desk'))[0]?.textContent).toContain('Empty note'));
    expect(rows(await section('Cuba Desk'))).toHaveLength(0);
    cleanup();
    // Another page, as after a day: what the browser keeps.
    resetPreferences();
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    expect((await section('Cuba Desk')).getAttribute('aria-expanded')).toBe('false');
    fireEvent.click(await section('Cuba Desk'));
    expect(rows(await section('Cuba Desk'))).toHaveLength(1);
    expect((await section('Berlin Desk')).getAttribute('aria-expanded')).toBe('true');
  });

  it('shows a long note’s opening, and the rest of it when it is asked for', async () => {
    const long = Array.from({ length: 200 }, (_, at) => `word${at}`).join(' ');
    stubServer({ ...answers, [teamNotes]: answer(of(cuba, teamNote('D', long), first)) });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    const [row, short] = rows(await section('Cuba Desk'));
    const text = () => row!.querySelector('.team-note-text')!.textContent!;
    expect(text().length).toBeLessThan(400);
    expect(text()).toMatch(/^word0 word1 .* word\d+…$/);
    const more = within(row!).getByRole('button', { name: 'Show More' });
    expect(more.getAttribute('aria-expanded')).toBe('false');
    expect(document.getElementById(more.getAttribute('aria-controls')!)!.textContent).toBe(text());
    more.focus();
    fireEvent.click(more);
    expect(text()).toBe(long);
    expect(document.activeElement).toBe(within(row!).getByRole('button', { name: 'Show Less', expanded: true }));
    // The rest gone, the note is brought into view, which what follows it would have moved up past.
    const [brought, opening]: [string[], RegExp] = [[], /^word0 word1 .* word\d+…$/];
    Element.prototype.scrollIntoView = function () {
      brought.push(this === row ? text() : 'something else');
    };
    fireEvent.click(within(row!).getByRole('button', { name: 'Show Less' }));
    expect(text()).toMatch(opening);
    expect(brought).toEqual([text()]);
    expect(within(short!).queryByRole('button')).toBeNull();
  });

  it('shows a note from its first line with something on it, and one with nothing on any as empty', async () => {
    stubServer({ ...answers, [teamNotes]: answer(of(cuba, teamNote('D', `${'\n'.repeat(12)}  Asked at the embassy.\n\nTwice.\n`), teamNote('E', ' \n\n'))) });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    const texts = rows(await section('Cuba Desk')).map((row) => row.querySelector('.team-note-text')!);
    expect(texts.map((text) => text.textContent)).toEqual(['  Asked at the embassy.\n\nTwice.', copy.notes.emptyNote]);
    expect(texts.map((text) => text.classList.contains('empty'))).toEqual([false, true]);
  });
});

describe('what the rail shows of a team', () => {
  const [cubas, berlins] = [of(cuba, teamNote('A', 'The blockade.')), of(berlin, teamNote('B', 'The wall.'))];

  it('goes as soon as the page knows the reader to be in it no longer, before its notes are read again', async () => {
    let spaces = [berlin, cuba];
    const again = gate();
    let reads = 0;
    stubServer({
      ...answers,
      '/api/v1/me/spaces': () => ({ spaces }),
      [teamNotes]: () => (++reads === 1 ? answer(berlins, cubas) : again.opened.then(() => answer(berlins))),
    });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await section('Cuba Desk');
    spaces = [berlin];
    comeBackLater();
    await waitFor(() => expect(screen.queryByText('The blockade.')).toBeNull());
    expect(screen.queryByRole('button', { name: /^Notes in Cuba Desk/ })).toBeNull();
    expect(reads).toBe(2);
    expect(screen.getByText('The wall.')).toBeTruthy();
    // And with the last of their teams, all of it.
    spaces = [];
    comeBackLater();
    await waitFor(() => expect(screen.queryByText('The wall.')).toBeNull());
    await act(async () => again.open());
    await settle();
    expect(await sections()).toEqual(['Summary', 'Notes', 'Highlights', 'Tags', 'Collections', 'Classification']);
    // From then on they are someone in no team, and nothing is asked for.
    const asked = reads;
    comeBack();
    await settle();
    expect(reads).toBe(asked);
  });

  it('goes from a page left in view within a minute of the reader’s being taken out, and a line says why (S39c)', async () => {
    let spaces: unknown = { spaces: [berlin, cuba] };
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': () => spaces, [teamNotes]: () => answer(berlins, cubas) });
    vi.useFakeTimers({ shouldAdvanceTime: true });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    const toggle = await section('Cuba Desk');
    const count = (path: string) => asked(fetch).filter((line) => line.endsWith(path)).length;
    const minute = () => act(() => vi.advanceTimersByTimeAsync(60_000));
    const lines = () => screen.queryAllByText(/^You’re no longer in/).map((line) => line.textContent);
    // Its notes aren't asked for again, only whether they may still be here, by which nothing the reader has open moves.
    await minute();
    expect([count('/me/spaces'), count('/team-notes'), lines()]).toEqual([2, 1, []]);
    expect(await section('Cuba Desk')).toBe(toggle);
    // Nor that while the page is out of view.
    const inView = vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('hidden');
    await minute();
    expect(count('/me/spaces')).toBe(2);
    inView.mockRestore();
    // A list that can't be read takes nothing away.
    spaces = new ProblemAnswer(500, 'INTERNAL', 'Fault.');
    await minute();
    expect(screen.getByText('The blockade.')).toBeTruthy();
    within(rows(toggle)[0]!).getByRole('link').focus();
    spaces = { spaces: [berlin] };
    await minute();
    expect(screen.queryByText('The blockade.')).toBeNull();
    expect(lines()).toEqual(['You’re no longer in Cuba Desk, so its notes aren’t shown here.']);
    expect(document.activeElement).toBe(await section('Berlin Desk'));
    // Put back in it, they have them again, and no line.
    spaces = { spaces: [berlin, cuba] };
    await minute();
    expect([screen.queryByText('The blockade.') !== null, lines()]).toEqual([true, []]);
    // Out of both, they are someone in no team, who asks for nothing more.
    spaces = { spaces: [] };
    await minute();
    expect([screen.queryByText('The wall.'), lines().length]).toEqual([null, 2]);
    const before = [count('/me/spaces'), count('/team-notes')];
    await minute();
    expect([count('/me/spaces'), count('/team-notes')]).toEqual(before);
  });

  it('is said once to have gone, by a dialog open over the rail if there is one (S39c)', async () => {
    let spaces = [berlin, cuba];
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces }), '/api/v1/me/tags': { total: 0, items: [] }, [teamNotes]: answer(berlins, cubas) });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await section('Cuba Desk');
    const heard = hearing();
    spaces = [berlin];
    comeBackLater();
    await waitFor(() => expect(said()).toBe(copy.teamNotes.gone('Cuba Desk')));
    fireEvent.click(within(await rail()).getByRole('button', { name: 'Tags' }));
    fireEvent.click(await within(await rail()).findByRole('button', { name: copy.research.addTag }));
    expect((await screen.findByRole('dialog')).contains(screen.getByText(copy.teamNotes.gone('Cuba Desk')))).toBe(false);
    spaces = [];
    comeBackLater();
    await waitFor(() => expect(said()).toBe(copy.teamNotes.gone('Berlin Desk')));
    expect(heard).toEqual([copy.teamNotes.gone('Cuba Desk'), copy.teamNotes.gone('Berlin Desk')]);
  });

  it('is named there as the page had it last', async () => {
    let spaces = [cuba];
    let given = answer(cubas);
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces }), [teamNotes]: () => given });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await section('Cuba Desk');
    given = answer({ ...cubas, name: 'Havana Desk' });
    comeBack();
    await section('Havana Desk');
    spaces = [];
    comeBackLater();
    expect(await screen.findByText(copy.teamNotes.gone('Havana Desk'))).toBeTruthy();
  });

  it.each([
    ['none of the reader’s teams has a note', [berlin, cuba], 1],
    ['the reader is in no team', [], 0],
  ])('has nothing asked for on a clock where %s', async (_where, spaces, reads) => {
    const fetch = stubServer({ ...answers, '/api/v1/me/spaces': { spaces }, [teamNotes]: answer() });
    vi.useFakeTimers({ shouldAdvanceTime: true });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await rail();
    await act(() => vi.advanceTimersByTimeAsync(1_000));
    // Every page asks whether the server is ready.
    const ofTeams = () => asked(fetch).filter((line) => !line.endsWith('/readyz'));
    const before = ofTeams();
    expect(before.filter((line) => line.endsWith('/team-notes'))).toHaveLength(reads);
    await act(() => vi.advanceTimersByTimeAsync(180_000));
    expect(ofTeams()).toEqual(before);
  });

  it('is what the last answer has of the teams the reader is in, and no other’s', async () => {
    let given = answer(berlins, cubas);
    // A team the list doesn't have, one just joined, waits for the list, which the header's switcher has it from.
    stubServer({ ...answers, '/api/v1/me/spaces': { spaces: [cuba] }, [teamNotes]: () => given });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await section('Cuba Desk');
    expect(screen.queryByText('The wall.')).toBeNull();
    given = answer(berlins);
    comeBack();
    await waitFor(() => expect(screen.queryByText('The blockade.')).toBeNull());
  });

  it('is not kept: on the way back to a document it is read again, with nothing of it drawn until it is', async () => {
    const again = gate();
    let reads = 0;
    stubServer({ ...answers, [teamNotes]: () => (++reads === 1 ? answer(cubas) : again.opened.then(() => answer())), [own('d2', 'team-notes')]: answer() });
    const { router } = renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await section('Cuba Desk');
    fireEvent.click(await screen.findByRole('link', { name: /Next/ }));
    await screen.findByRole('heading', { level: 1, name: 'The document d2' });
    expect(screen.queryByText('The blockade.')).toBeNull();
    await settle();
    await act(() => router.navigate({ to: '/doc/$volumeId/$documentId', params: { volumeId: volume, documentId: 'd1' }, search: { rail: 'research' } }));
    await screen.findByRole('heading', { level: 1, name: 'The document d1' });
    await waitFor(() => expect(reads).toBe(2));
    await settle();
    expect(screen.queryByText('The blockade.')).toBeNull();
    await act(async () => again.open());
    await settle();
    expect(screen.queryByText('The blockade.')).toBeNull();
    // Nor as the rail is closed and opened.
    fireEvent.click(within(await rail()).getByRole('button', { name: 'Close' }));
    await waitFor(() => expect(screen.queryByRole('complementary', { name: 'Research' })).toBeNull());
    fireEvent.click(screen.getByRole('button', { name: 'Research' }));
    await rail();
    await waitFor(() => expect(reads).toBe(3));
  });

  it('is read again with the rest of the page once its reader is the one signed in again, where someone else had been', async () => {
    let given = answer(berlins, cubas);
    const { at, fetch } = sharedBrowser({ ...answers, '/api/v1/me': () => at.who, [teamNotes]: () => given });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await section('Cuba Desk');
    const reads = () => asked(fetch).filter((line) => line.endsWith('/team-notes')).length;
    const isBack = () => act(() => void window.dispatchEvent(new Event('focus')));
    at.who = vidaHere;
    isBack();
    await screen.findByText(copy.whosePage.changed('Eli'));
    // He is taken out of Cuba Desk meanwhile.
    given = answer(berlins);
    expect([screen.queryByText('The blockade.') !== null, reads()]).toEqual([true, 1]);
    at.who = eliHere;
    isBack();
    await waitFor(() => expect(screen.queryByText('The blockade.')).toBeNull());
    expect(screen.getByText('The wall.')).toBeTruthy();
    expect(reads()).toBe(2);
  });

  it('gives way to why at the first reading that fails, and comes back with one that doesn’t', async () => {
    let given: unknown = answer(cubas);
    let spaces = [berlin, cuba];
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces }), [teamNotes]: () => given });
    const { client } = renderAt(`/doc/${volume}/d1`, { askSession: true });
    // As the app's own client is, by which a query asks again three times, and waits longer each time, before it says so.
    client.setDefaultOptions({});
    fireEvent.click(await screen.findByRole('button', { name: 'Research' }));
    await section('Cuba Desk');
    given = new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The user store is busy.');
    comeBack();
    const line = await screen.findByText(copy.teamNotes.unread('The user store is busy.'));
    expect(line.getAttribute('role')).toBe('alert');
    expect(screen.queryByText('The blockade.')).toBeNull();
    expect(screen.queryByRole('button', { name: /^Notes in/ })).toBeNull();
    given = answer(cubas);
    comeBack();
    await section('Cuba Desk');
    expect(screen.queryByRole('alert')).toBeNull();
    // Nor is anything said of it to someone who is in no team by then.
    given = new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The user store is busy.');
    comeBack();
    await screen.findByRole('alert');
    spaces = [];
    comeBackLater();
    await waitFor(() => expect(screen.queryByRole('alert')).toBeNull());
  });

  it('gives the focus on when what had it goes: to the note in its place, the next team, or the reader’s own notes', async () => {
    const [one, two, three] = [teamNote('A', 'One.'), teamNote('B', 'Two.'), teamNote('C', 'Three.')];
    const [adens, cubas] = [of(aden, teamNote('D', 'The port.')), of(cuba, teamNote('E', 'The blockade.'))];
    let spaces = [aden, berlin, cuba];
    let given = answer(adens, of(berlin, one, two, three), cubas);
    stubServer({ ...answers, '/api/v1/me/spaces': () => ({ spaces }), [teamNotes]: () => given });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    const link = async (team: string, at: number) => within(rows(await section(team))[at]!).getByRole('link');
    const goes = async (next: DocumentTeamNotes, text: string) => {
      given = next;
      comeBack();
      await waitFor(() => expect(screen.queryByText(text)).toBeNull());
    };
    (await link('Berlin Desk', 0)).focus();
    await goes(answer(adens, of(berlin, two, three), cubas), 'One.');
    expect(document.activeElement).toBe(await link('Berlin Desk', 0));
    (await link('Berlin Desk', 1)).focus();
    await goes(answer(adens, of(berlin, two), cubas), 'Three.');
    expect(document.activeElement).toBe(await link('Berlin Desk', 0));
    (await link('Aden Desk', 0)).focus();
    await goes(answer(of(berlin, two), cubas), 'The port.');
    expect(document.activeElement).toBe(await section('Berlin Desk'));
    (await link('Cuba Desk', 0)).focus();
    await goes(answer(of(berlin, two)), 'The blockade.');
    expect(document.activeElement).toBe(await section('Berlin Desk'));
    // The last of them gone with the reader's last team.
    (await link('Berlin Desk', 0)).focus();
    spaces = [];
    comeBackLater();
    await waitFor(() => expect(screen.queryByText('Two.')).toBeNull());
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Notes' }));
  });
});

describe('on a page the browser kept whole and brings back, what the reader’s teams have', () => {
  const [berlins, cubas] = [of(berlin, teamNote('B', 'The wall.')), of(cuba, teamNote('A', 'The blockade.'))];
  /** What the server answers of who is reading, of the teams they are in, and of the notes. */
  let [who, spaces, given]: (() => unknown)[] = [];
  let fetch: ReturnType<typeof stubServer>;
  const reads = () => asked(fetch).filter((line) => line.endsWith('/team-notes')).length;
  async function open() {
    fetch = stubServer({ ...answers, '/api/v1/me': () => who!(), '/api/v1/me/spaces': () => spaces!(), [teamNotes]: () => given!() });
    const { client } = renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    await rail();
    await settle();
    return client;
  }
  beforeEach(() => {
    [who, spaces, given] = [() => eli, () => ({ spaces: [berlin, cuba] }), () => answer(berlins, cubas)];
  });
  afterEach(() => act(() => void window.dispatchEvent(new Event('online'))));

  it.each([
    ['', true],
    [', though the browser says there is no network, as there needn’t be to a server on the reader’s own machine', false],
  ])('is read again, once, before any of it is drawn%s', async (_where, online) => {
    await open();
    await section('Cuba Desk');
    if (!online) act(() => void window.dispatchEvent(new Event('offline')));
    // Taken out of Cuba Desk, on its own page, and back.
    const again = gate();
    given = () => again.opened.then(() => answer(berlins));
    await page('pagehide');
    const gone = watchFor('The blockade.');
    await page('pageshow');
    await settle();
    expect([drawn(), reads()]).toEqual([false, 2]);
    again.open();
    await waitFor(() => expect(drawn()).toBe(true));
    expect(await section('Berlin Desk')).toBeTruthy();
    expect(gone()).toBe(false);
    await settle();
    expect(reads()).toBe(2);
  });

  it('has a line in its place where they were taken out of a team meanwhile, the list of their teams being read again too (S39c)', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    await open();
    await section('Cuba Desk');
    // In view for a while, by which the rail, which says how long ago each note was changed, is what was drawn last.
    await act(() => vi.advanceTimersByTimeAsync(130_000));
    await page('pagehide');
    [spaces, given] = [() => ({ spaces: [berlin] }), () => answer(berlins)];
    const gone = watchFor('The blockade.');
    await page('pageshow');
    await waitFor(() => expect(drawn()).toBe(true));
    expect(await screen.findByText(copy.teamNotes.gone('Cuba Desk'))).toBeTruthy();
    expect(gone()).toBe(false);
  });

  it('has the focus go on from a note of a team they were taken out of meanwhile, which the page had it on', async () => {
    await open();
    within(rows(await section('Cuba Desk'))[0]!).getByRole('link').focus();
    await page('pagehide');
    [spaces, given] = [() => ({ spaces: [berlin] }), () => answer(berlins)];
    await page('pageshow');
    await waitFor(() => expect(drawn()).toBe(true));
    expect(document.activeElement).toBe(await section('Berlin Desk'));
  });

  it.each([
    ['', true],
    [', though the browser says there is no network, which the list of their teams waits for', false],
  ])('has gone from it where it is slow to come and the page is drawn without, after five seconds, and comes back once it is there%s', async (_where, online) => {
    await open();
    within(rows(await section('Cuba Desk'))[0]!).getByRole('link').focus();
    if (!online) act(() => void window.dispatchEvent(new Event('offline')));
    const before = asked(fetch).length;
    await page('pagehide');
    spaces = () => ({ spaces: [berlin] });
    const again = gate();
    given = () => again.opened.then(() => answer(berlins));
    const gone = watchFor('The blockade.');
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    await page('pageshow');
    await act(() => vi.advanceTimersByTimeAsync(4_900));
    expect(drawn()).toBe(false);
    // It is asked for first of all but who is reading, and all else beside it.
    const since = asked(fetch).slice(before);
    expect(since.slice(0, 3)).toEqual(['GET /api/v1/auth/session', 'GET /api/v1/me', `GET ${teamNotes}`]);
    if (online) expect(since).toEqual(expect.arrayContaining(['GET /api/v1/me/spaces', `GET ${own('d1', 'notes')}`]));
    await act(() => vi.advanceTimersByTimeAsync(200));
    expect(drawn()).toBe(true);
    expect(screen.queryByText('The wall.')).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Notes' }));
    vi.useRealTimers();
    await act(async () => again.open());
    expect(await section('Berlin Desk')).toBeTruthy();
    expect(gone()).toBe(false);
  });

  it.each([
    ['is slow to say', () => new Promise(() => {}), 5_000],
    ['can’t say yet', () => new ProblemAnswer(503, 'NOT_READY', 'Starting.'), 0],
    ['won’t say', () => new ProblemAnswer(403, 'HOST_NOT_ALLOWED', 'This server is at http://localhost:8080.'), 0],
  ])('has gone from a page drawn because the server %s who is reading, until it is read again', async (_how, unsaid, after) => {
    await open();
    within(rows(await section('Cuba Desk'))[0]!).getByRole('link').focus();
    await page('pagehide');
    who = unsaid;
    given = () => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'Busy.');
    const gone = watchFor('The blockade.');
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    const wait = (time: number) => act(() => vi.advanceTimersByTimeAsync(time));
    await page('pageshow');
    if (after > 0) await wait(after - 100);
    expect(drawn()).toBe(false);
    await wait(200);
    expect(drawn()).toBe(true);
    expect(screen.queryByText('The wall.')).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Notes' }));
    // Nor is it asked for whoever is there, before the server has said that it is its reader.
    expect(reads()).toBe(1);
    given = () => answer(berlins);
    who = () => eli;
    comeBack();
    await wait(100);
    expect(screen.queryByText('The wall.')).toBeTruthy();
    // And stays, each time that the server is asked again who is reading.
    const read = reads();
    await wait(10_000);
    expect(screen.queryByText('The wall.')).toBeTruthy();
    expect(reads()).toBe(read);
    expect(gone()).toBe(false);
  });

  it('is waited for though the page has been told who is reading meanwhile, by what it asks as its window is come back to', async () => {
    await open();
    await section('Cuba Desk');
    await page('pagehide');
    const [told, again] = [gate(), gate()];
    who = () => told.opened.then(() => eli);
    given = () => again.opened.then(() => answer(berlins));
    const gone = watchFor('The blockade.');
    await page('pageshow');
    who = () => eli;
    comeBack();
    await settle(150);
    expect([drawn(), reads()]).toEqual([false, 1]);
    await act(async () => told.open());
    await settle();
    expect([drawn(), reads()]).toEqual([false, 2]);
    await act(async () => again.open());
    await waitFor(() => expect(drawn()).toBe(true));
    expect(await section('Berlin Desk')).toBeTruthy();
    expect(gone()).toBe(false);
    await settle(150);
    expect(reads()).toBe(2);
  });

  it('has gone from it where its window was left before it was known who is reading, until its reader is back, and nothing is asked for before that', async () => {
    await open();
    await section('Cuba Desk');
    await page('pagehide');
    const told = gate();
    who = () => told.opened.then(() => eli);
    given = () => answer(berlins);
    const gone = watchFor('The blockade.');
    await page('pageshow');
    const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
    act(() => void window.dispatchEvent(new Event('blur')));
    await settle();
    focused.mockRestore();
    const before = asked(fetch).length;
    await act(async () => told.open());
    await waitFor(() => expect(drawn()).toBe(true));
    await settle();
    expect([screen.queryByText('The wall.'), asked(fetch).slice(before)]).toEqual([null, []]);
    act(() => void window.dispatchEvent(new Event('focus')));
    expect(await section('Berlin Desk')).toBeTruthy();
    expect([gone(), reads()]).toEqual([false, 2]);
  });

  it('has gone from it, and no more than that, where it is slow to come once its reader is known to be there, someone having signed in or out at the browser since', async () => {
    const reload = vi.spyOn(browser, 'reload').mockImplementation(() => {});
    await open();
    await section('Cuba Desk');
    await page('pagehide');
    countedElsewhere();
    const again = gate();
    given = () => again.opened.then(() => answer(berlins));
    const gone = watchFor('The blockade.');
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    await page('pageshow');
    await act(() => vi.advanceTimersByTimeAsync(4_900));
    expect(drawn()).toBe(false);
    await act(() => vi.advanceTimersByTimeAsync(200));
    expect(drawn()).toBe(true);
    vi.useRealTimers();
    await act(async () => again.open());
    expect(await section('Berlin Desk')).toBeTruthy();
    expect(gone()).toBe(false);
    expect(reload).not.toHaveBeenCalled();
  });

  it('is not what a question from before the page was left is answered with', async () => {
    const [first, second] = [gate(), gate()];
    given = () => first.opened.then(() => answer(berlins, cubas));
    await open();
    expect(reads()).toBe(1);
    await page('pagehide');
    given = () => second.opened.then(() => answer(berlins));
    const gone = watchFor('The blockade.');
    await page('pageshow');
    await settle();
    await act(async () => first.open());
    await settle();
    expect([drawn(), reads()]).toEqual([false, 2]);
    await act(async () => second.open());
    expect(await section('Berlin Desk')).toBeTruthy();
    expect([drawn(), gone()]).toEqual([true, false]);
  });

  it('waits for no less where the page was left again before it was known who is reading, which is told of each time at last', async () => {
    await open();
    await page('pagehide');
    const again = gate();
    given = () => again.opened.then(() => answer(berlins));
    const gone = watchFor('The blockade.');
    const late = [gate(), gate()];
    for (const { opened } of late) {
      who = () => opened.then(() => eli);
      await page('pageshow');
      await settle();
      await page('pagehide');
    }
    who = () => eli;
    await page('pageshow');
    await settle();
    for (const told of late) {
      await act(async () => told.open());
      await settle();
    }
    expect([drawn(), reads()]).toEqual([false, 2]);
    await act(async () => again.open());
    await waitFor(() => expect(drawn()).toBe(true));
    expect(gone()).toBe(false);
  });

  it('holds the page back for five seconds from when it last came back, where nothing is answered, with the reader where they were in it until then', async () => {
    await open();
    const link = within(rows(await section('Cuba Desk'))[0]!).getByRole('link');
    link.focus();
    [who, given] = [() => new Promise(() => {}), () => new Promise(() => {})];
    await page('pagehide');
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    await page('pageshow');
    await act(() => vi.advanceTimersByTimeAsync(3_000));
    await page('pagehide');
    await page('pageshow');
    await act(() => vi.advanceTimersByTimeAsync(4_900));
    expect(drawn()).toBe(false);
    expect(document.activeElement).toBe(link);
    await act(() => vi.advanceTimersByTimeAsync(200));
    expect(drawn()).toBe(true);
  });

  it('is read again as whoever is reading is by then, by a page that no word from before someone signed in on it loads anew', async () => {
    const reload = vi.spyOn(browser, 'reload').mockImplementation(() => {});
    const client = await open();
    await page('pagehide');
    who = () => ({ ...eli, displayName: 'Eli Marsh' });
    await page('pageshow');
    await waitFor(() => expect(client.getQueryData(meQuery.queryKey)?.displayName).toBe('Eli Marsh'));
    await waitFor(() => expect([drawn(), reads()]).toEqual([true, 2]));
    // Signed out on another page, which the server says late, after he has signed in again on this one.
    await page('pagehide');
    const late = gate();
    who = () => late.opened.then(() => new ProblemAnswer(403, 'NOT_SIGNED_IN', 'Sign in first.'));
    await page('pageshow');
    await settle();
    await act(async () => signedIn(client, await signIn('eli', 'a made-up password')));
    await act(async () => late.open());
    await waitFor(() => expect(drawn()).toBe(true));
    await settle();
    expect(reload).not.toHaveBeenCalled();
    expect(client.getQueryData(meQuery.queryKey)?.displayName).toBe('Eli');
  });

  it('doesn’t have the page drawn by the five seconds in which someone else is known to be reading, for whom it is loaded anew', async () => {
    const reload = vi.spyOn(browser, 'reload').mockImplementation(() => {});
    await open();
    await section('Cuba Desk');
    await page('pagehide');
    const slow = gate();
    who = () => slow.opened.then(() => ({ ...eli, userId: vida.id, displayName: vida.name }));
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    await page('pageshow');
    await act(() => vi.advanceTimersByTimeAsync(4_999));
    // The five seconds are gone, and the answer is there before the page is told of what has gone from it.
    act(() => void vi.advanceTimersToNextTimer());
    await act(async () => slow.open());
    expect(reload).toHaveBeenCalledOnce();
    await act(() => vi.advanceTimersByTimeAsync(100));
    expect(drawn()).toBe(false);
  });

  it('is not asked for once someone else is reading, for whom the page is loaded anew at once', async () => {
    const reload = vi.spyOn(browser, 'reload').mockImplementation(() => {});
    await open();
    const before = asked(fetch).length;
    await page('pagehide');
    who = () => ({ ...eli, userId: vida.id, displayName: vida.name });
    await page('pageshow');
    await waitFor(() => expect(reload).toHaveBeenCalledOnce());
    expect(drawn()).toBe(false);
    expect(asked(fetch).slice(before).sort()).toEqual(['GET /api/v1/auth/session', 'GET /api/v1/me']);
  });
});

describe('the way to a team’s note', () => {
  // The other team has a note under the first one's id, as an import into both leaves it.
  const [one, two, same] = [teamNote('A', 'The blockade.'), teamNote('B', 'The wall.'), teamNote('A', 'The blockade, as Berlin has it.')];
  const address = (note: TeamNote) => `/teams/${cuba.id}/doc/${volume}/d1?rail=research&researchNote=${note.id}`;
  async function links() {
    stubServer({ ...answers, [teamNotes]: answer(of(berlin, same), of(cuba, one, two)) });
    renderAt(`/doc/${volume}/d1?rail=research`, { askSession: true });
    const [first, second] = rows(await section('Cuba Desk'));
    return [within(first!).getByRole('link'), within(second!).getByRole('link')] as const;
  }

  it('is a page for the browser to load, once what was changed here is saved, which is said if it is slow', async () => {
    const [link] = await links();
    const saved = gate();
    const saving = counted(() => saved.opened);
    fireEvent.click(link);
    const row = link.closest('li')!;
    expect(await within(row).findByText(copy.spaces.saving, {}, { timeout: 2000 })).toBe(within(row).getByRole('status'));
    expect(screen.getAllByText(copy.spaces.saving)).toHaveLength(1);
    expect(browser.open).not.toHaveBeenCalled();
    await act(async () => {
      saved.open();
      await saving;
    });
    await waitFor(() => expect(browser.open).toHaveBeenCalledExactlyOnceWith(address(one)));
    expect(screen.queryByText(copy.spaces.saving)).toBeNull();
  });

  it('stays for what isn’t saved, and says so under the note, whose link goes all the same when it is pressed again', async () => {
    const [link, other] = await links();
    const refused = gate();
    const refusing = counted(() => refused.opened.then(() => Promise.reject(new Error('No.')))).catch(() => {});
    fireEvent.click(link);
    await act(async () => {
      refused.open();
      await refusing;
    });
    const line = await within(link.closest('li')!).findByText(copy.teamNotes.kept);
    expect(line.getAttribute('role')).toBe('alert');
    expect(screen.getAllByText(copy.teamNotes.kept)).toHaveLength(1);
    expect(browser.open).not.toHaveBeenCalled();
    // In another tab it is the browser's, and says nothing of this one.
    expect(fireEvent.click(other, { metaKey: true })).toBe(true);
    expect(within(link.closest('li')!).getByText(copy.teamNotes.kept)).toBe(line);
    fireEvent.click(link);
    await waitFor(() => expect(browser.open).toHaveBeenCalledExactlyOnceWith(address(one)));
    expect(screen.queryByText(copy.teamNotes.kept)).toBeNull();
    expect(said()).toBe('');
  });

  it('is the browser’s own when the reader asks for another tab, or window, or to save it', async () => {
    const [link] = await links();
    for (const key of ['metaKey', 'ctrlKey', 'shiftKey', 'altKey']) expect(fireEvent.click(link, { [key]: true }), key).toBe(true);
    await settle();
    expect(browser.open).not.toHaveBeenCalled();
    expect(fireEvent.click(link)).toBe(false);
    await waitFor(() => expect(browser.open).toHaveBeenCalledTimes(1));
  });
});
