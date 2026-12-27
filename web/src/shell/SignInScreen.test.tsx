// The sign-in page of a server with accounts of its own (PLAN's S20b): shown in place of any page until
// someone signs in, asking nothing of a user before; a sign-in opens the page that was asked for, the
// header naming the user with Sign Out; a refusal is said in the server's words, with the password
// cleared; a sign-out saves what is on its way, and has the browser load the page anew, which shows the
// sign-in page again with nothing of the last user's; and a session that ends while a page is open sends the
// browser back to it, where its reader goes on, and anyone else has a page loaded anew (S39a's follow-up).
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { Me } from '../api/types';
import { copy } from '../copy';
import { heldOff } from '../test/access';
import { ownClock, passes, theirClock } from '../test/clock';
import { gate } from '../test/held';
import { preferences } from '../test/research';
import { type Answer, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { countedElsewhere, eli, handedOver, nextPage, pageGone, readerNamed, sharedBrowser, vida } from '../test/sharedBrowser';
import { browser } from './leaving';

beforeEach(() => {
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
});

afterEach(() => {
  pageGone();
  vi.unstubAllGlobals();
});

const alice: Me = { userId: 'alice', displayName: 'Alice Liddell', auth: 'local', roles: ['reader'], userData: true, csrfToken: 'token-a' };
const signedOut = { auth: 'local', signedIn: false };
const signedIn = { auth: 'local', signedIn: true };

/** The URLs asked for, by path. */
const asked = (fetch: ReturnType<typeof stubServer>) => fetch.mock.calls.map(([url]) => new URL(String(url), 'http://localhost').pathname);

/** What a POST sent, as JSON. */
const posted = (fetch: ReturnType<typeof stubServer>, path: string) =>
  fetch.mock.calls.filter(([url, init]) => String(url) === path && init?.method === 'POST').map(([, init]) => JSON.parse(String(init?.body ?? 'null')));

describe('signing in with an account', () => {
  it('shows the sign-in page at any address until someone signs in, asking nothing of a user', async () => {
    const fetch = stubServer({ '/readyz': ready, '/api/v1/auth/session': signedOut });
    renderAt('/research/notes', { askSession: true });
    expect(await screen.findByRole('heading', { level: 1, name: copy.signIn.title })).toBeTruthy();
    expect(document.activeElement).toBe(document.body);
    expect(screen.getByLabelText(copy.signIn.name)).toBeTruthy();
    expect((screen.getByLabelText(copy.signIn.password) as HTMLInputElement).type).toBe('password');
    expect(screen.queryByRole('navigation', { name: copy.app.navigation })).toBeNull();
    expect(within(screen.getByRole('contentinfo')).getByText(copy.app.operatorReads)).toBeTruthy();
    expect(asked(fetch).filter((path) => path.startsWith('/api/v1/me'))).toEqual([]);
    expect(document.title).toBe(copy.app.title(copy.signIn.title));
  });

  it('signs in, opens the page asked for, and names the user with Sign Out', async () => {
    let session = signedOut;
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/auth/session': () => session,
      'POST /api/v1/auth/sign-in': () => {
        session = signedIn;
        return alice;
      },
      '/api/v1/me': alice,
      '/api/v1/me/notes': { items: [], total: 0, projects: [] },
      '/api/v1/me/tags': { items: [], total: 0 },
      '/api/v1/me/projects': { items: [], total: 0 },
    });
    renderAt('/no-such-page', { askSession: true });
    const user = userEvent.setup();
    await user.type(await screen.findByLabelText(copy.signIn.name), 'alice');
    await user.type(screen.getByLabelText(copy.signIn.password), 'correct horse battery staple{Enter}');
    const arrived = await screen.findByRole('heading', { level: 1, name: copy.notFound.title });
    await waitFor(() => expect(document.activeElement).toBe(arrived));
    expect(posted(fetch, '/api/v1/auth/sign-in')).toEqual([{ name: 'alice', password: 'correct horse battery staple' }]);
    const banner = screen.getByRole('banner');
    expect(within(banner).getByText(copy.app.signedInAs('Alice Liddell'))).toBeTruthy();
    expect(within(banner).getByRole('button', { name: copy.app.signOut })).toBeTruthy();
    expect(within(banner).getByRole('navigation', { name: copy.app.navigation })).toBeTruthy();
    expect(within(screen.getByRole('contentinfo')).getByText(copy.app.operatorReads)).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('says a refusal in the server’s words and clears the password', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/auth/session': signedOut,
      'POST /api/v1/auth/sign-in': new ProblemAnswer(403, 'SIGN_IN_FAILED', 'The name or the password is not right.'),
    });
    renderAt('/browse', { askSession: true });
    const user = userEvent.setup();
    await user.type(await screen.findByLabelText(copy.signIn.name), 'alice');
    const password = screen.getByLabelText(copy.signIn.password) as HTMLInputElement;
    await user.type(password, 'a wrong guess{Enter}');
    expect((await screen.findByRole('alert')).textContent).toBe('The name or the password is not right.');
    expect(password.value).toBe('');
    expect(document.activeElement).toBe(password);
    expect(screen.getByRole('heading', { level: 1, name: copy.signIn.title })).toBeTruthy();
    expect(asked(fetch).filter((path) => path.startsWith('/api/v1/me'))).toEqual([]);
  });

  it('keeps the focus on its button while the server answers, held off, and then gives it to the password', async () => {
    let answer: () => void = () => undefined;
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/auth/session': signedOut,
      'POST /api/v1/auth/sign-in': () => new Promise((resolve) => (answer = () => resolve(new ProblemAnswer(403, 'SIGN_IN_FAILED', 'The name or the password is not right.')))),
    });
    renderAt('/browse', { askSession: true });
    const user = userEvent.setup();
    await user.type(await screen.findByLabelText(copy.signIn.name), 'alice');
    await user.type(screen.getByLabelText(copy.signIn.password), 'a wrong guess');
    await user.tab();
    await user.keyboard('{Enter}');
    const button = await screen.findByRole('button', { name: copy.signIn.signingIn });
    expect(heldOff(button)).toBe(true);
    expect(document.activeElement).toBe(button);
    await user.keyboard('{Enter}');
    answer();
    await screen.findByRole('alert');
    expect(document.activeElement).toBe(screen.getByLabelText(copy.signIn.password));
    expect(posted(fetch, '/api/v1/auth/sign-in')).toHaveLength(1);
  });

  it('is signed in on as it was though they have been to another window meanwhile, as for the password, asking nothing of a user', async () => {
    const fetch = stubServer({ '/readyz': ready, '/api/v1/auth/session': signedOut, 'POST /api/v1/auth/sign-in': alice, '/api/v1/me/tags': { total: 0, items: [] } });
    renderAt('/settings/tags', { askSession: true });
    const name = await screen.findByLabelText(copy.signIn.name);
    const before = fetch.mock.calls.length;
    const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
    act(() => void window.dispatchEvent(new Event('blur')));
    await act(() => new Promise<void>((done) => setTimeout(done, 50)));
    focused.mockRestore();
    act(() => void window.dispatchEvent(new Event('focus')));
    await act(() => new Promise<void>((done) => setTimeout(done, 150)));
    expect(asked(fetch).slice(before)).toEqual([]);
    fireEvent.change(name, { target: { value: 'alice' } });
    fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
    fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
    expect(await screen.findByText(copy.app.signedInAs('Alice Liddell'))).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('signs out, back to the sign-in page, which the browser loads anew', async () => {
    let session = signedIn;
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/auth/session': () => session,
      '/api/v1/me': alice,
      'POST /api/v1/auth/sign-out': () => {
        session = signedOut;
        return null;
      },
    });
    const first = await nextPage();
    first.renderAt('/no-such-page', { askSession: true });
    const user = userEvent.setup();
    await user.click(await screen.findByRole('button', { name: copy.app.signOut }));
    await waitFor(() => expect(first.reload).toHaveBeenCalledTimes(1));
    // It shows nothing of the user while the browser loads the next.
    expect(document.documentElement.classList.contains('undrawn')).toBe(true);
    const next = await nextPage();
    // Nor again as the page goes.
    expect(asked(fetch).filter((path) => path === '/api/v1/auth/sign-out')).toHaveLength(1);
    next.renderAt('/no-such-page', { askSession: true });
    const page = await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
    await waitFor(() => expect(document.activeElement).toBe(page));
    expect(screen.queryByText(copy.app.signedInAs('Alice Liddell'))).toBeNull();
    expect(screen.queryByRole('button', { name: copy.app.signOut })).toBeNull();
    expect(Object.entries(window.sessionStorage)).toEqual([['frus.chosen', '[]']]);
  });

  it('stays signed in, and says so, when the server could not be told', async () => {
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/auth/session': signedIn,
      '/api/v1/me': alice,
      'POST /api/v1/auth/sign-out': new ProblemAnswer(502, 'BAD_GATEWAY', 'The proxy could not reach the server.'),
    });
    renderAt('/no-such-page', { askSession: true });
    const user = userEvent.setup();
    await user.click(await screen.findByRole('button', { name: copy.app.signOut }));
    expect((await screen.findByRole('alert')).textContent).toBe(copy.app.signOutFailed);
    expect(screen.getByText(copy.app.signedInAs('Alice Liddell'))).toBeTruthy();
    expect(browser.reload).not.toHaveBeenCalled();
    // Nor is it asked again as the page goes, by someone who has been told that they are still signed in.
    const asked = fetch.mock.calls.length;
    window.dispatchEvent(new Event('pagehide'));
    expect(fetch).toHaveBeenCalledTimes(asked);
  });

  it('returns to the sign-in page when a session ends while a page is open', async () => {
    let sessions = 0;
    stubServer({
      '/readyz': ready,
      // Signed in when the page opened, and no longer once the screen's request is refused.
      '/api/v1/auth/session': () => (sessions++ === 0 ? signedIn : signedOut),
      '/api/v1/me': alice,
      '/api/v1/me/tags': new ProblemAnswer(403, 'NOT_SIGNED_IN', 'This request carries no session that is current: sign in.'),
    });
    renderAt('/settings/tags', { askSession: true });
    expect(await screen.findByRole('heading', { level: 1, name: copy.signIn.title })).toBeTruthy();
    expect(sessions).toBe(2);
  });

  it('is counted in the browser as it is asked for, since the server may have signed someone in before it says so, and once it has', async () => {
    const answers = [gate(), gate()];
    let asked = 0;
    stubServer({
      '/readyz': ready,
      '/api/v1/auth/session': signedOut,
      '/api/v1/me/preferences': preferences,
      'POST /api/v1/auth/sign-in': () => {
        const mine = asked++;
        return answers[mine]!.opened.then(() => (mine === 0 ? new ProblemAnswer(403, 'SIGN_IN_FAILED', 'The user name or the password is wrong.') : alice));
      },
    });
    renderAt('/settings', { askSession: true });
    fireEvent.change(await screen.findByLabelText(copy.signIn.name), { target: { value: 'alice' } });
    const count = () => Number(window.localStorage.getItem('frus.signings'));
    const before = count();
    for (const [attempt, taken] of [false, true].entries()) {
      fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
      fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
      await waitFor(() => expect(asked).toBe(attempt + 1));
      expect(count()).toBe(before + attempt + 1);
      await act(async () => answers[attempt]!.open());
      if (taken) await waitFor(() => expect(count()).toBe(before + 3));
      else expect(await screen.findByText('The user name or the password is wrong.')).toBeTruthy();
    }
  });

  it('is counted there as they sign out too, as it is asked for, since the server may have done so before it says so', async () => {
    const answered = gate();
    const { fetch } = sharedBrowser({ '/api/v1/me/tags': { total: 0, items: [] }, '/api/v1/me/preferences': preferences, 'POST /api/v1/auth/sign-out': () => answered.opened.then(() => null) });
    renderAt('/settings/tags', { askSession: true });
    const button = await screen.findByRole('button', { name: copy.app.signOut });
    const count = () => Number(window.localStorage.getItem('frus.signings'));
    const before = count();
    fireEvent.click(button);
    await waitFor(() => expect(fetch.mock.calls.map(([url]) => String(url))).toContain('/api/v1/auth/sign-out'));
    expect(count()).toBe(before + 1);
    await act(async () => answered.open());
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
  });

  it.each([
    ['on the page', 'Eli'],
    ['in another tab', 'Vida'],
  ])('can be followed by another sign-out, once they have signed in with the last one on its way still, whose answer then changes nothing on the page: %s', async (how, name) => {
    const answered = [gate(), gate()];
    const other = new BroadcastChannel('frus.reader');
    const told: unknown[] = [];
    other.onmessage = ({ data }: MessageEvent) => told.push(data);
    try {
      let asked = 0;
      const server = sharedBrowser({
        '/api/v1/me/tags': { total: 0, items: [] },
        '/api/v1/me/preferences': preferences,
        'POST /api/v1/auth/sign-out': () => {
          server.at.who = null;
          return answered[asked++]!.opened.then(() => null);
        },
      });
      renderAt('/settings/tags', { askSession: true });
      const settle = (time = 150) => act(() => new Promise<void>((done) => setTimeout(done, time)));
      const press = async () => fireEvent.click(await screen.findByRole('button', { name: copy.app.signOut }));
      await press();
      await waitFor(() => expect(asked).toBe(1));
      // The server has done so, which the page finds out as it is come back to.
      if (how === 'on the page') {
        act(() => void window.dispatchEvent(new Event('focus')));
        fireEvent.change(await screen.findByLabelText(copy.signIn.name), { target: { value: 'eli' } });
        fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
        fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
      } else {
        server.at.who = vida;
        countedElsewhere();
        other.postMessage('vida');
      }
      const theirs = how === 'on the page' ? copy.app.signedInAs('Eli') : copy.whosePage.changed('Eli');
      await screen.findByText(theirs);
      await press();
      await waitFor(() => expect(asked).toBe(2));
      told.length = 0;
      await act(async () => answered[0]!.open());
      await settle();
      expect(browser.reload).not.toHaveBeenCalled();
      expect(screen.getByText(theirs)).toBeTruthy();
      expect(told).toEqual([]);
      await act(async () => answered[1]!.open());
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      await waitFor(() => expect(told).toEqual([null]));
      // Each was for the browser's session, whosever.
      expect([server.at.who, name, server.fetch.mock.calls.filter(([url]) => String(url) === '/api/v1/auth/sign-out').map(([, init]) => readerNamed(init))]).toEqual([null, name, [null, null]]);
    } finally {
      other.close();
    }
  });
});

describe('what a page holds of its reader', () => {
  beforeEach(ownClock);
  afterEach(() => {
    pageGone();
    theirClock();
  });
  const projectId = 'D0000000-0000-4000-8000-000000000000';
  const project = { id: projectId, name: 'Quarantine', researchQuestion: 'Who proposed it?', tally: '1 note' };
  const none = { total: 0, items: [] };
  const answers = {
    '/api/v1/me/preferences': preferences,
    '/api/v1/me/tags': none,
    '/api/v1/me/projects': { total: 1, items: [project] },
    [`/api/v1/me/projects/${projectId}/home`]: {
      ...{ project, isActive: false, counts: { collections: 0, notes: 1, documentsVisited: 0, searches: 0 }, coverage: [], hasTags: false },
      ...{ focusTags: [], leads: [], recentVisits: [], recentNotes: [], recentSearches: [], isEmpty: false },
    },
    'POST /api/v1/citation-lookup/fields': { subseries: '', volumeNumber: '', partNumber: '', documentNumber: '', pageNumber: '', canLookUp: false },
  };
  const treaties = { keywords: 'treaties', phrase: 'secret annex' };
  const settle = (time = 50) => passes(time);
  const signOutButton = () => screen.getByRole('button', { name: copy.app.signOut });
  const pasted = () => screen.findByRole<HTMLTextAreaElement>('textbox', { name: copy.lookup.pasteHeader });
  const signIn = async (name: string) => {
    fireEvent.change(await screen.findByLabelText(copy.signIn.name), { target: { value: name } });
    fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
    fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
  };
  /** Eli's page, with something in each of what the app keeps in its memory: a citation, reviewed results, a search and a record. */
  async function elisPage(server: ReturnType<typeof sharedBrowser>) {
    const page = await nextPage();
    page.renderAt('/lookup', { askSession: true });
    fireEvent.change(await pasted(), { target: { value: 'FRUS, 1961–1963, vol. VI, doc. 1' } });
    page.checklist.setOn(true, treaties);
    page.checklist.mark('v/a');
    page.versions.noteOwnVersion('note', 'N1', 3, 4);
    await settle();
    expect(server.fetch).toHaveBeenCalled();
    return page;
  }

  it('goes with it as they sign out, and what the tab kept of theirs, so that whoever signs in there next finds none of it', async () => {
    const server = sharedBrowser(answers);
    const page = await elisPage(server);
    expect(window.sessionStorage.getItem('frus.citationLookup')).toContain('doc. 1');
    fireEvent.click(signOutButton());
    await waitFor(() => expect(page.reload).toHaveBeenCalledTimes(1));
    handedOver();

    const next = await nextPage();
    next.renderAt('/lookup', { askSession: true });
    await screen.findByLabelText(copy.signIn.name);
    const before = server.fetch.mock.calls.length;
    await signIn('vida');
    expect((await pasted()).value).toBe('');
    expect(next.checklist.get().marks.keys.size).toBe(0);
    expect(next.versions.versionToSend('note', 'N1', 3)).toBe(3);
    expect(window.sessionStorage.getItem('frus.reader')).toBe('vida');
    expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
    expect(next.reload).not.toHaveBeenCalled();
    // It is hers from her sign-in, which every request says.
    const asked = server.fetch.mock.calls.slice(before).filter(([url]) => String(url).startsWith('/api/v1/me'));
    expect(asked.length).toBeGreaterThan(0);
    expect(new Set(asked.map(([, init]) => readerNamed(init)))).toEqual(new Set(['vida']));
  });

  it('is theirs still once their session has ended and they sign in on it again, and goes with it where someone else does', async () => {
    for (const name of ['eli', 'vida']) {
      const server = sharedBrowser(answers);
      const page = await elisPage(server);
      // Ended by an admin, or run out.
      server.at.who = null;
      act(() => screen.getByRole<HTMLAnchorElement>('link', { name: copy.app.settings }).click());
      await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
      const before = server.fetch.mock.calls.length;
      await signIn(name);
      if (name === 'eli') {
        await screen.findByText(copy.app.signedInAs('Eli'));
        // What it had read of theirs is read again.
        await waitFor(() => expect(server.fetch.mock.calls.slice(before).map(([url]) => String(url))).toContain('/api/v1/me/projects'));
        act(() => screen.getByRole<HTMLAnchorElement>('link', { name: copy.app.search }).click());
        expect(page.checklist.get().marks.keys.size).toBe(1);
        expect(page.versions.versionToSend('note', 'N1', 3)).toBe(4);
        expect(window.sessionStorage.getItem('frus.citationLookup')).toContain('doc. 1');
        expect(page.reload).not.toHaveBeenCalled();
      } else {
        await waitFor(() => expect(page.reload).toHaveBeenCalledTimes(1));
        await settle();
        // Nothing of hers is asked for by a page that was his, nor is she named on it, nor is anything kept.
        expect(server.fetch.mock.calls.slice(before).map(([url]) => String(url)).filter((url) => url.startsWith('/api/'))).toEqual(['/api/v1/auth/sign-in']);
        expect(screen.queryByText(copy.app.signedInAs('Vida'))).toBeNull();
        expect(document.documentElement.classList.contains('undrawn')).toBe(true);
        handedOver();
      }
      pageGone();
    }
  });

  it('is saved before a sign-out, which says that it waits, once however often it is pressed', async () => {
    const [saving, ending] = [gate(), gate()];
    const { fetch } = sharedBrowser({
      ...answers,
      [`PATCH /api/v1/me/projects/${projectId}`]: () => saving.opened.then(() => project),
      'POST /api/v1/auth/sign-out': () => ending.opened.then(() => null),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
    const button = screen.getByRole('button', { name: copy.app.signOut });
    fireEvent.click(button);
    fireEvent.click(button);
    expect(screen.queryByText(copy.spaces.saving)).toBeNull();
    expect(await screen.findByText(copy.spaces.saving)).toBeTruthy();
    const changes = () => fetch.mock.calls.filter(([, init]) => (init?.method ?? 'GET') !== 'GET').map(([url]) => String(url));
    expect(changes()).toEqual([`/api/v1/me/projects/${projectId}`]);
    saving.open();
    await waitFor(() => expect(changes()).toEqual([`/api/v1/me/projects/${projectId}`, '/api/v1/auth/sign-out']));
    // Nor again while it is on its way, though the browser has counted it.
    fireEvent.click(button);
    await settle(150);
    expect(changes()).toHaveLength(2);
    expect(browser.reload).not.toHaveBeenCalled();
    ending.open();
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
  });

  it('is signed out all the same if the page is closed while the sign-out waits for it, so that whoever is next there isn’t them', async () => {
    const [asked, ended] = [gate(), gate()];
    const { fetch } = sharedBrowser({
      ...answers,
      [`PATCH /api/v1/me/projects/${projectId}`]: () => asked.opened.then(() => null),
      'POST /api/v1/auth/sign-out': () => ended.opened.then(() => null),
    });
    renderAt(`/projects/${projectId}`, { askSession: true });
    fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
    const signOuts = () => fetch.mock.calls.filter(([url]) => String(url) === '/api/v1/auth/sign-out').map(([, init]) => [init?.method, init?.keepalive]);
    fireEvent.click(signOutButton());
    await settle();
    expect(signOuts()).toEqual([]);
    window.dispatchEvent(new Event('pagehide'));
    // Which the browser sees through without the page, with nothing kept in the tab for them.
    expect(signOuts()).toEqual([['POST', true]]);
    expect(Object.entries(window.sessionStorage)).toEqual([['frus.chosen', '[]']]);
    // Brought back, it asks no one to sign out again, who may be someone else by now, and is loaded anew.
    await act(async () => asked.open());
    await settle();
    expect(browser.reload).not.toHaveBeenCalled();
    window.dispatchEvent(Object.assign(new Event('pageshow'), { persisted: true }));
    ended.open();
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
    expect(signOuts()).toHaveLength(1);
  });

  it('has the page the browser brings back before that is answered loaded anew, whatever it is told of who was there until then; or is theirs still, where it fails', async () => {
    for (const fails of [false, true]) {
      const [saved, ended, told] = [gate(), gate(), gate()];
      const { fetch: answered } = sharedBrowser({
        ...answers,
        [`PATCH /api/v1/me/projects/${projectId}`]: () => saved.opened.then(() => null),
        'POST /api/v1/auth/sign-out': () => ended.opened.then(() => (fails ? new ProblemAnswer(503, 'NOT_READY', 'Starting.') : null)),
      });
      renderAt(`/projects/${projectId}`, { askSession: true });
      fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
      fireEvent.click(signOutButton());
      await settle();
      const goes = (what: 'pagehide' | 'pageshow') => act(async () => void window.dispatchEvent(Object.assign(new Event(what), { persisted: true })));
      await goes('pagehide');
      // They are there as it asks, and are said to be only once they aren't.
      const there = await answered('/api/v1/auth/session');
      vi.stubGlobal('fetch', (path: string, init?: RequestInit) => (path === '/api/v1/auth/session' ? told.opened.then(() => there.clone()) : answered(path, init)));
      await goes('pageshow');
      await act(async () => ended.open());
      await settle();
      await act(async () => told.open());
      await settle();
      const seen = [vi.mocked(browser.reload).mock.calls.length, document.documentElement.classList.contains('undrawn'), Object.keys(window.sessionStorage)];
      await act(async () => saved.open());
      await settle();
      // From its top, as any page that Back goes to.
      expect(seen).toEqual(fails ? [0, false, expect.arrayContaining(['frus.reader'])] : [1, true, ['frus.chosen']]);
      pageGone();
      vi.mocked(browser.reload).mockClear();
      vi.unstubAllGlobals();
    }
  });

  it('goes with what the tab kept of theirs where the page goes before they are known to be signed out, but not once they have signed in on it again', async () => {
    for (const again of [false, true]) {
      const asked = gate();
      const server = sharedBrowser({ ...answers, 'POST /api/v1/auth/sign-out': () => asked.opened.then(() => null) });
      await elisPage(server);
      fireEvent.click(signOutButton());
      await settle();
      if (again) {
        server.at.who = null;
        act(() => void window.dispatchEvent(new Event('focus')));
        await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
        await signIn('eli');
        await screen.findByText(copy.app.signedInAs('Eli'));
      }
      window.dispatchEvent(new Event('pagehide'));
      const kept = Object.keys(window.sessionStorage).filter((key) => key !== 'frus.chosen');
      expect(kept).toEqual(again ? expect.arrayContaining(['frus.reader', 'frus.citationLookup']) : []);
      await act(async () => asked.open());
      await settle();
      pageGone();
      vi.unstubAllGlobals();
    }
  });

  describe('and is waited for by a sign-out, as someone else signs in in another tab', () => {
    let other: BroadcastChannel;
    let told: unknown[];
    beforeEach(() => {
      told = [];
      other = new BroadcastChannel('frus.reader');
      other.onmessage = ({ data }: MessageEvent) => told.push(data);
    });
    afterEach(() => other.close());
    const notice = () => screen.queryByText(copy.whosePage.changed('Eli'));
    /** Whose session each sign-out it was sent is to end, by their id: null for the browser's, whosever. */
    const signOuts = (fetch: ReturnType<typeof sharedBrowser>['fetch']) => fetch.mock.calls.filter(([url]) => String(url) === '/api/v1/auth/sign-out').map(([, init]) => readerNamed(init));
    /** `who` signs in in the other tab, or its reader out, which the browser counts, and tells the page of unless it isn't `heard`. */
    const signs = (at: { who: Me | null }, who: Me | null, heard = true) => {
      at.who = who;
      countedElsewhere();
      if (heard) other.postMessage(who?.userId ?? null);
    };
    /** Eli's page, with a question that waits for `answered`, on which whoever is there presses Sign Out, or anyone once `no one` is signed in, a dialog having kept it. */
    async function waits(who: 'Eli' | 'Vida' | 'no one' = 'Eli') {
      const answered = gate();
      const server = sharedBrowser({ ...answers, [`PATCH /api/v1/me/projects/${projectId}`]: () => answered.opened.then(() => project) });
      renderAt(`/projects/${projectId}`, { askSession: true });
      fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
      await screen.findByText(copy.app.signedInAs('Eli'));
      fireEvent.blur(screen.getByRole('textbox', { name: 'Research question' }));
      await settle();
      if (who === 'Vida') {
        signs(server.at, vida);
        await waitFor(() => expect(notice()).not.toBeNull());
      } else if (who === 'no one') {
        document.body.appendChild(document.createElement('dialog')).setAttribute('open', '');
        signs(server.at, null);
        await settle(150);
      }
      fireEvent.click(signOutButton());
      await settle();
      return { ...server, answered };
    }
    /** What the page has said to the rest since they were told whose it is. */
    const toldSince = () => told.filter((each) => each !== 'eli');

    /** Has the server say who is there only `after` so long, in milliseconds. */
    const slowly = (answers: ReturnType<typeof sharedBrowser>['fetch'], after: number) =>
      vi.stubGlobal('fetch', async (path: string, init?: RequestInit) => {
        const answer = await answers(path, init);
        if (/\/api\/v1\/(auth\/session|me)$/.test(path)) await new Promise((next) => setTimeout(next, after));
        return answer;
      });

    it.each([
      ['which the page is told of', true, 0],
      ['which it is told of nowhere but in what the browser counts', false, 0],
      ['which the server is slow to say itself', true, 2_000],
    ])('ends no session of theirs, and the page is loaded anew: %s', async (_how, heard, after) => {
      const { at, fetch, answered } = await waits();
      slowly(fetch, after);
      signs(at, vida, heard);
      await settle();
      await act(async () => answered.open());
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      await settle();
      expect(at.who).toBe(vida);
      // It was for his alone, whom it names, and which hers has ended.
      expect(signOuts(fetch)).toEqual(['eli']);
      expect(screen.queryByText(copy.app.signOutFailed)).toBeNull();
    });

    it('ends theirs who press it, whoever’s the page is, though the server is slow to say who is there', async () => {
      for (const who of ['Eli', 'Vida'] as const) {
        const { at, fetch, answered } = await waits(who);
        slowly(fetch, 2_000);
        act(() => void window.dispatchEvent(new Event('focus')));
        await settle(600);
        await act(async () => answered.open());
        await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
        expect([at.who, signOuts(fetch)]).toEqual([null, [null]]);
        vi.mocked(browser.reload).mockClear();
        pageGone();
      }
    });

    it.each([
      ['which the page is told of', true],
      ['which it is told of nowhere but in what the browser counts', false],
    ])('ends theirs too who press it once they have, in the place of the last one: %s', async (_how, heard) => {
      const { at, fetch, answered } = await waits();
      signs(at, vida, heard);
      await settle(150);
      expect(notice() !== null).toBe(heard);
      fireEvent.click(signOutButton());
      await settle();
      await act(async () => answered.open());
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      await settle();
      expect([at.who, signOuts(fetch)]).toEqual([null, [null]]);
    });

    it('ends theirs where someone has tried to sign in in the other tab, and couldn’t', async () => {
      const { at, fetch, answered } = await waits();
      signs(at, eli, false);
      await act(async () => answered.open());
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      expect([at.who, signOuts(fetch)]).toEqual([null, ['eli']]);
    });

    it('ends none of the page’s reader’s who is back before it is sent, and the page is loaded anew', async () => {
      const { at, fetch, answered } = await waits('Vida');
      signs(at, eli);
      await waitFor(() => expect(notice()).toBeNull());
      await act(async () => answered.open());
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      expect([at.who, signOuts(fetch)]).toEqual([eli, ['vida']]);
    });

    it('ends none where no one was signed in as it was pressed, and someone is by the time it would be sent', async () => {
      const { at, fetch, answered } = await waits('no one');
      signs(at, vida);
      await act(async () => answered.open());
      await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
      expect([at.who, signOuts(fetch)]).toEqual([vida, []]);
      document.querySelector('dialog')!.remove();
    });

    it('ends none where they have signed out in the other tab, whose sign-in page this one shows too', async () => {
      const { at, fetch, answered } = await waits();
      signs(at, null);
      await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
      await act(async () => answered.open());
      await settle(200);
      expect(signOuts(fetch)).toEqual([]);
      expect(browser.reload).not.toHaveBeenCalled();
      expect(screen.getByRole('heading', { level: 1, name: copy.signIn.title })).toBeTruthy();
    });

    it('is said to wait still, once they have pressed it too, as the last one gives up', async () => {
      const { at, answered } = await waits();
      await settle(5_000);
      signs(at, vida);
      await settle();
      fireEvent.click(signOutButton());
      // The first has waited for ten seconds, which is all that it does, and the second for five.
      await settle(5_300);
      expect(screen.getByText(copy.spaces.saving)).toBeTruthy();
      expect(at.who).toBe(vida);
      await settle(5_000);
      expect(at.who).toBeNull();
      await act(async () => answered.open());
    });

    it.each([
      ['its sign-in page has come', null],
      ['its reader has signed in on that again', eli],
    ])('isn’t sent as the page is closed, once %s', async (_what, again) => {
      const { at, fetch, answered } = await waits();
      signs(at, null);
      await screen.findByLabelText(copy.signIn.name);
      if (again) {
        await signIn('eli');
        await screen.findByText(copy.app.signedInAs('Eli'));
      }
      act(() => void window.dispatchEvent(new Event('pagehide')));
      await settle();
      expect([at.who, signOuts(fetch)]).toEqual([again, []]);
      await act(async () => answered.open());
    });

    it.each<[string, { named: boolean; answer: Answer }]>([
      ['answered', { named: false, answer: null }],
      ['answered, being for his session alone', { named: true, answer: null }],
      ['refused', { named: false, answer: new ProblemAnswer(502, 'BAD_GATEWAY', 'The proxy could not reach the server.') }],
    ])('says nothing to its reader, nor to any other tab, who has signed in on the page again by the time that it is %s', async (_how, { named, answer }) => {
      const [answered, ended] = [gate(), gate()];
      const { at, fetch } = sharedBrowser({
        ...answers,
        [`PATCH /api/v1/me/projects/${projectId}`]: () => answered.opened.then(() => project),
        'POST /api/v1/auth/sign-out': () => {
          at.who = null;
          return ended.opened.then(() => answer);
        },
      });
      renderAt(`/projects/${projectId}`, { askSession: true });
      fireEvent.change(await screen.findByRole('textbox', { name: 'Research question' }), { target: { value: 'Who proposed it, and when?' } });
      await screen.findByText(copy.app.signedInAs('Eli'));
      fireEvent.click(signOutButton());
      await settle();
      if (named) signs(at, vida);
      await act(async () => answered.open());
      await settle(150);
      expect(signOuts(fetch)).toEqual([named ? 'eli' : null]);
      // The page finds out that no one is signed in, from another tab or as it is come back to.
      if (named) signs(at, null);
      else act(() => void window.dispatchEvent(new Event('focus')));
      await signIn('eli');
      await screen.findByText(copy.app.signedInAs('Eli'));
      await act(async () => ended.open());
      await settle(150);
      expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
      expect(screen.queryByText(copy.app.signOutFailed)).toBeNull();
      expect(browser.reload).not.toHaveBeenCalled();
      expect(toldSince()).toEqual([]);
      // And a page closed then has no more to ask.
      act(() => void window.dispatchEvent(new Event('pagehide')));
      expect([at.who, signOuts(fetch)]).toEqual([eli, [named ? 'eli' : null]]);
    });

    it.each([
      ['no one', false],
      ['someone else, which the page has been told of', true],
      ['someone else, which it hasn’t', false],
    ])('is sent as the page is closed, and the other tabs told, unless someone else has signed in, whose session it leaves: %s', async (who, heard) => {
      const { at, fetch, answered } = await waits();
      const alone = who === 'no one';
      if (!alone) signs(at, vida, heard);
      await settle();
      act(() => void window.dispatchEvent(new Event('pagehide')));
      await settle();
      expect([at.who, signOuts(fetch)]).toEqual(alone ? [null, [null]] : [vida, ['eli']]);
      expect(toldSince()).toEqual(alone ? [null, null] : []);
      // Nothing is on its way still in the next.
      await act(async () => answered.open());
      await settle();
      expect(signOuts(fetch)).toHaveLength(1);
    });
  });

  /** Project Home with a question in its field that the server answers with `answer`, and Sign Out pressed, `time` after. */
  async function signsOutOver(answer: unknown, time = 10_100) {
    const server = sharedBrowser({ ...answers, [`PATCH /api/v1/me/projects/${projectId}`]: answer });
    renderAt(`/projects/${projectId}`, { askSession: true });
    const field = await screen.findByRole('textbox', { name: 'Research question' });
    fireEvent.change(field, { target: { value: 'Who proposed it, and when?' } });
    fireEvent.click(signOutButton());
    await settle(time);
    expect(server.at.who).toBeNull();
    return server;
  }

  it.each<[string, number, (init: RequestInit) => Promise<Response>]>([
    ['refuses it', 0, () => Promise.resolve(new Response('<h1>Bad gateway</h1>', { status: 502, headers: { 'content-type': 'text/html' } }))],
    ['can’t be reached', 0, () => Promise.reject(new TypeError('Failed to fetch'))],
    ['gives no answer in ten seconds', 9_900, ({ signal }) => new Promise((_, stops) => signal?.addEventListener('abort', () => stops(signal.reason as Error)))],
  ])('stays while they are told that they are signed in still, where the server %s, and goes as they press Sign Out again', async (_how, waits, first) => {
    const { at, fetch: server } = sharedBrowser(answers);
    renderAt('/settings/tags', { askSession: true });
    await screen.findByText(copy.app.signedInAs('Eli'));
    vi.stubGlobal('fetch', (path: string, init?: RequestInit) => (String(path).endsWith('/auth/sign-out') ? first(init!) : server(path, init)));
    fireEvent.click(signOutButton());
    if (waits > 0) await settle(waits);
    expect(screen.queryByText(copy.app.signOutFailed)).toBeNull();
    await settle(200);
    expect(screen.getByText(copy.app.signOutFailed)).toBeTruthy();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect([at.who, vi.mocked(browser.reload).mock.calls.length]).toEqual([eli, 0]);
    vi.stubGlobal('fetch', server);
    fireEvent.click(signOutButton());
    await settle();
    expect([at.who, vi.mocked(browser.reload).mock.calls.length]).toEqual([null, 1]);
  });

  it('is no reason to stay signed in where the server refuses it', async () => {
    await signsOutOver(new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.'), 100);
    expect(browser.reload).toHaveBeenCalledTimes(1);
  });

  it('goes on under the sign-in page where it isn’t answered, as a long import, until someone else signs in there', async () => {
    for (const name of ['eli', 'vida']) {
      const asked = gate();
      const { fetch } = await signsOutOver(() => asked.opened.then(() => null));
      const heading = await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
      await waitFor(() => expect(document.activeElement).toBe(heading));
      expect(browser.reload).not.toHaveBeenCalled();
      expect(screen.queryByRole('textbox', { name: 'Research question' })).toBeNull();
      expect(screen.queryByText(copy.app.signedInAs('Eli'))).toBeNull();
      expect(Object.entries(window.sessionStorage)).toEqual([['frus.chosen', '[]']]);
      const before = fetch.mock.calls.length;
      await signIn(name);
      if (name === 'eli') {
        // What he had typed in it went as he signed out, and it isn't said to be unsaved.
        expect(await screen.findByRole('textbox', { name: 'Research question' })).toMatchObject({ value: 'Who proposed it?', dataset: { unsaved: 'false' } });
        // It is hers again, for the tab's next page too.
        expect(window.sessionStorage.getItem('frus.reader')).toBe('eli');
        expect(browser.reload).not.toHaveBeenCalled();
      } else {
        await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
        expect(fetch.mock.calls.slice(before).map(([url]) => String(url))).toEqual(['/api/v1/auth/sign-in']);
      }
      pageGone();
      // Nothing is on its way still in the next.
      asked.open();
      await settle();
    }
  });

  it('is theirs again, and the tab with it, once they sign in again in another tab', async () => {
    const asked = gate();
    const { at } = await signsOutOver(() => asked.opened.then(() => null));
    await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
    expect(window.sessionStorage.getItem('frus.reader')).toBeNull();
    at.who = eli;
    window.dispatchEvent(new Event('focus'));
    await settle(150);
    expect(screen.getByRole('textbox', { name: 'Research question' })).toBeTruthy();
    expect(window.sessionStorage.getItem('frus.reader')).toBe('eli');
    expect(browser.reload).not.toHaveBeenCalled();
    await act(async () => asked.open());
  });

  it('takes up nothing that someone else has kept in the tab since, once the browser brings it back, though another tab says that they are back', async () => {
    const asked = gate();
    const { at, fetch: server } = await signsOutOver(() => asked.opened.then(() => null));
    await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
    const goes = (what: 'pagehide' | 'pageshow') => act(async () => void window.dispatchEvent(Object.assign(new Event(what), { persisted: true })));
    await goes('pagehide');
    window.sessionStorage.setItem('frus.reader', 'vida');
    window.sessionStorage.setItem('frus.search.trail', 'hers');
    at.who = eli;
    // What it asks as it comes back is answered by nothing, and what it asks as the other tab tells of them is.
    let asks = 0;
    vi.stubGlobal('fetch', (path: string, init?: RequestInit) => ((asks += 1) === 1 ? new Promise(() => {}) : server(path, init)));
    await goes('pageshow');
    const other = new BroadcastChannel('frus.reader');
    other.postMessage('eli');
    await settle(150);
    expect(asks).toBeGreaterThan(2);
    await settle(5_000);
    expect(browser.reload).toHaveBeenCalledTimes(1);
    expect([window.sessionStorage.getItem('frus.reader'), window.sessionStorage.getItem('frus.search.trail')]).toEqual(['vida', 'hers']);
    other.close();
    await act(async () => asked.open());
  });

  it('isn’t cut off by someone else who signs in in another tab, whose page this is once it is answered', async () => {
    const asked = gate();
    const { at } = await signsOutOver(() => asked.opened.then(() => null));
    const heading = await screen.findByRole('heading', { level: 1, name: copy.signIn.title });
    at.who = vida;
    window.dispatchEvent(new Event('focus'));
    await settle(20_000);
    expect(browser.reload).not.toHaveBeenCalled();
    expect(heading.isConnected).toBe(true);
    await act(async () => asked.open());
    // It asks every five seconds.
    await settle(5_100);
    expect(browser.reload).toHaveBeenCalledTimes(1);
  });
});
