// A page left open that no one has come back to (S39a's follow-up), as someone signs in or out in another of the browser's tabs,
// which tells the rest, and as its network comes back: it asks who is there before it shows or reads anything more. So a person's
// other pages give way to the sign-in page as soon as they have signed out in one, and say so as soon as anyone else is named in
// another; and what is out of date is read again only for its own reader.
import { act, fireEvent, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { copy } from '../copy';
import { ownClock, passes, theirClock } from '../test/clock';
import { type Answer, ready, renderAt, signedInWithoutAccounts, stubServer } from '../test/renderRoute';
import { eli, pageGone, sharedBrowser, vida } from '../test/sharedBrowser';
import { preferences } from '../test/research';
import { browser } from './leaving';

const ways = [
  ['with an account', { auth: 'local' }],
  ['through a proxy', { auth: 'header' }],
  ['through a proxy that passes on nothing of whose page it is', { auth: 'header', unheard: true }],
] as const;
const tags = (...names: string[]) => ({ total: names.length, items: names.map((name) => ({ id: name.toUpperCase(), name })) });
const settle = (time = 80) => passes(time);
const notice = () => screen.queryByText(copy.whosePage.changed('Eli'));
const signInPage = () => screen.queryByRole('heading', { level: 1, name: copy.signIn.title });
const list = () => screen.queryByRole('button', { name: /^Missiles/ });

let other: BroadcastChannel;
let told: unknown[];
beforeEach(() => {
  window.sessionStorage.clear();
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
  told = [];
  ownClock();
  other = new BroadcastChannel('frus.reader');
  other.onmessage = ({ data }: MessageEvent) => told.push(data);
});
afterEach(() => {
  other.close();
  pageGone();
  theirClock();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

/** Eli's list of tags, in a tab behind another, or in view in a window `beside` another, and what has been asked for since. */
async function behindAnother(how: { auth: 'local' | 'header'; unheard?: boolean }, beside = false) {
  const { at, fetch } = sharedBrowser({ '/api/v1/me/preferences': preferences, '/api/v1/me/tags': () => (at.who === vida ? tags('Vida’s own') : tags('Missiles')) }, how);
  const { client } = renderAt('/settings/tags', { askSession: true });
  await screen.findByRole('button', { name: /^Missiles/ });
  await settle();
  const seen = vi.spyOn(document, 'visibilityState', 'get').mockReturnValue(beside ? 'visible' : 'hidden');
  const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
  const tells = (left: boolean) =>
    act(() => void (beside ? window.dispatchEvent(new Event(left ? 'blur' : 'focus')) : document.dispatchEvent(new Event('visibilitychange', { bubbles: true }))));
  tells(true);
  await settle();
  const before = fetch.mock.calls.length;
  const comesTo = async () => {
    seen.mockRestore();
    focused.mockRestore();
    tells(false);
    await settle(150);
  };
  return { at, client, comesTo, asked: () => fetch.mock.calls.slice(before).map(([url]) => String(url)) };
}

describe.each(ways)('a page behind another tab, where people sign in %s', (_way, how) => {
  it.each([false, true])('says that someone else has signed in as soon as they are named in another, and nothing once its reader is, reading no more until they come to it, beside it in a window or not: %s', async (beside) => {
    const { at, asked, comesTo } = await behindAnother(how, beside);
    at.who = vida;
    other.postMessage('vida');
    await waitFor(() => expect(notice()).not.toBeNull());
    await settle();
    expect(list()).not.toBeNull();
    at.who = eli;
    other.postMessage('eli');
    await waitFor(() => expect(notice()).toBeNull());
    await settle();
    expect(asked()).toEqual(['/api/v1/auth/session', '/api/v1/me', '/api/v1/auth/session', '/api/v1/me']);
    await comesTo();
    expect(asked().slice(4, 6)).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    expect(asked().slice(6)).toContain('/api/v1/me/tags');
  });

  it.each([false, true])('reads nothing as the network comes back, since whoever is there may be someone else the next moment, until its reader comes to it, beside it in a window or not: %s', async (beside) => {
    const { client, asked, comesTo } = await behindAnother(how, beside);
    await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
    act(() => void window.dispatchEvent(new Event('offline')));
    act(() => void window.dispatchEvent(new Event('online')));
    await settle(200);
    expect(asked()).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    await comesTo();
    expect(asked().slice(2, 4)).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    expect(asked().slice(4)).toContain('/api/v1/me/tags');
  });

  it('reads nothing though it was opened there, and no one has come to it yet: as the network comes back, and as its reader does', async () => {
    const seen = vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('hidden');
    const { at, fetch } = sharedBrowser({ '/api/v1/me/preferences': preferences, '/api/v1/me/tags': tags('Missiles') }, how);
    const { client } = renderAt('/settings/tags', { askSession: true });
    await screen.findByRole('button', { name: /^Missiles/ });
    await settle();
    await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
    const before = fetch.mock.calls.length;
    const asked = () => fetch.mock.calls.slice(before).map(([url]) => String(url));
    act(() => void window.dispatchEvent(new Event('offline')));
    act(() => void window.dispatchEvent(new Event('online')));
    await settle(200);
    expect(asked()).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    for (const who of [vida, eli]) {
      at.who = who;
      other.postMessage(who.userId);
      await waitFor(() => expect(notice() !== null).toBe(who === vida));
    }
    await settle(200);
    expect(asked()).not.toContain('/api/v1/me/tags');
    seen.mockRestore();
    act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
    await settle(200);
    expect(asked()).toContain('/api/v1/me/tags');
  });

  it('asks nothing as its own reader is named in another', async () => {
    const { asked } = await behindAnother(how);
    other.postMessage('eli');
    await settle(150);
    expect(asked()).toEqual([]);
  });

  it('tells the rest whose it is, once', async () => {
    const { comesTo } = await behindAnother(how);
    await comesTo();
    expect(told).toEqual(['eli']);
  });

  it('reads what is out of date again as the network comes back, for its own reader alone', async () => {
    const { at, client, asked, comesTo } = await behindAnother(how);
    await comesTo();
    await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
    const comesOnline = async () => {
      const before = asked().length;
      act(() => void window.dispatchEvent(new Event('offline')));
      act(() => void window.dispatchEvent(new Event('online')));
      await settle(200);
      return asked().slice(before);
    };
    at.who = vida;
    expect(await comesOnline()).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    expect(notice()).not.toBeNull();
    expect(list()).not.toBeNull();
    at.who = eli;
    const again = await comesOnline();
    expect(again.slice(0, 2)).toEqual(['/api/v1/auth/session', '/api/v1/me']);
    expect(again.slice(2)).toContain('/api/v1/me/tags');
    expect(notice()).toBeNull();
  });
});

describe('a page behind another tab, once its reader has signed out in that one', () => {
  it('gives way to the sign-in page at once, before anyone comes to it, and is loaded anew for whoever else signs in', async () => {
    const { at, comesTo } = await behindAnother({ auth: 'local' });
    at.who = null;
    other.postMessage(null);
    await waitFor(() => expect(signInPage()).not.toBeNull());
    expect(list()).toBeNull();
    expect(screen.queryByText(copy.app.signedInAs('Eli'))).toBeNull();
    expect(browser.reload).not.toHaveBeenCalled();
    at.who = vida;
    other.postMessage('vida');
    await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
    await comesTo();
    expect(document.body.textContent).not.toMatch(/Missiles|Eli|Vida/);
  });

  it('is its reader’s again as soon as they have signed in in another, where they left it', async () => {
    const { at } = await behindAnother({ auth: 'local' });
    at.who = null;
    other.postMessage(null);
    await waitFor(() => expect(signInPage()).not.toBeNull());
    at.who = eli;
    other.postMessage('eli');
    await waitFor(() => expect(list()).not.toBeNull());
    expect(browser.reload).not.toHaveBeenCalled();
  });

  it('tells the rest as its reader signs in on it again, that they may be at theirs too', async () => {
    const { at, comesTo } = await behindAnother({ auth: 'local' });
    at.who = null;
    other.postMessage(null);
    await waitFor(() => expect(signInPage()).not.toBeNull());
    await comesTo();
    expect(told).toEqual(['eli']);
    fireEvent.change(screen.getByLabelText(copy.signIn.name), { target: { value: 'eli' } });
    fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
    fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
    await waitFor(() => expect(list()).not.toBeNull());
    await waitFor(() => expect(told).toEqual(['eli', 'eli']));
  });

  it('stays for what they were in the middle of, in a dialog, though the network comes back with what is on the page out of date', async () => {
    const { at, client, comesTo } = await behindAnother({ auth: 'local' });
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    try {
      at.who = null;
      other.postMessage(null);
      await settle(150);
      expect(signInPage()).toBeNull();
      await comesTo();
      await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
      act(() => void window.dispatchEvent(new Event('offline')));
      act(() => void window.dispatchEvent(new Event('online')));
      await settle(200);
      expect(signInPage()).toBeNull();
      expect(list()).not.toBeNull();
    } finally {
      dialog.remove();
    }
  });
});

it('tells the rest that its reader has signed out, and who signs in on it next', async () => {
  sharedBrowser({ '/api/v1/me/preferences': preferences, '/api/v1/me/tags': tags('Missiles') });
  renderAt('/settings/tags', { askSession: true });
  await screen.findByRole('button', { name: /^Missiles/ });
  fireEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
  await waitFor(() => expect(browser.reload).toHaveBeenCalledTimes(1));
  await settle();
  expect(told).toEqual(['eli', null]);
});

it('reads what is out of date again as the network comes back on a server with no sign-in, asking nothing first and telling no one anything', async () => {
  const answers: Record<string, Answer> = { '/readyz': ready, '/api/v1/auth/session': signedInWithoutAccounts, '/api/v1/me': { ...eli, auth: 'none' }, '/api/v1/me/preferences': preferences, '/api/v1/me/tags': tags('Missiles') };
  const fetch = stubServer(answers);
  const { client } = renderAt('/settings/tags', { askSession: true });
  await screen.findByRole('button', { name: /^Missiles/ });
  await settle();
  await act(() => client.invalidateQueries({ queryKey: ['tags'], refetchType: 'none' }));
  const before = fetch.mock.calls.length;
  act(() => void window.dispatchEvent(new Event('offline')));
  act(() => void window.dispatchEvent(new Event('online')));
  other.postMessage('vida');
  await settle(200);
  const asked = fetch.mock.calls.slice(before).map(([url]) => String(url));
  expect(asked).toContain('/api/v1/me/tags');
  expect(asked.filter((url) => ['/api/v1/auth/session', '/api/v1/me'].includes(url))).toEqual([]);
  expect(told).toEqual([]);
});
