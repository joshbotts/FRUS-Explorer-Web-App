// What is run or opened at an address in the tab's history that its last reader chose (S39a's follow-up; api/addresses.ts): no
// search or visit of whoever is next in the tab, however they come to it, as the page they sign in on, by Back or Forward, loaded
// again, or from a page that was the last reader's; while what they go on to is. And one reader's tab is as it was. Each page here is
// at the window's own address, in the tab's own history, as the browser loads them one after another.
import { createMemoryHistory } from '@tanstack/react-router';
import { act, cleanup, fireEvent, renderHook, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { addressNow, followAddresses } from '../api/addresses';
import { copy } from '../copy';
import { ownClock, passes, theirClock } from '../test/clock';
import { gate } from '../test/held';
import { preferences } from '../test/research';
import { type Answer, coverage, ProblemAnswer, sortChoices } from '../test/renderRoute';
import { countedElsewhere, eli, failures, handedOver, nextPage, pageGone, sharedBrowser, vida } from '../test/sharedBrowser';
import { useAddressOf } from './useAddressOf';

const volume = 'frus1961-63v06';
/** What is put in a history, the address it is put there from and what as, and another of each. */
const kinds: [string, string, string, string, string][] = [
  ['search', '/search?keywords=cuba', 'keywords=cuba', '/search?keywords=berlin', 'keywords=berlin'],
  ['visit', `/doc/${volume}/d1`, 'd1', `/doc/${volume}/d2`, 'd2'],
];
const ways: [string, { auth: 'local' | 'header' }][] = [
  ['with an account', { auth: 'local' }],
  ['through a proxy', { auth: 'header' }],
];
const results = { total: 30, countBasis: 'exact', limit: 20, offset: 0, retainedLimit: 7500, sort: 'relevance', sortChoices, coverage, items: [] };
const detail = (documentId: string) => ({
  document: { documentId, volumeId: volume, documentNumber: documentId.slice(1), header: `Document ${documentId}`, displayTitle: `Document ${documentId}`, isEditorialNote: false, inIndex: true },
  ...(documentId === 'd1' ? { next: { documentId: 'd2', readable: true } } : { previous: { documentId: 'd1', readable: true } }),
  canonicalURL: `https://history.state.gov/historicaldocuments/${volume}/${documentId}`,
  teiAvailable: true,
});
const settle = (time = 150) => passes(time);

/** A server that has a search and two documents, and what was put in anyone's history of them, by whose it is. */
function corpus(how: { auth?: 'local' | 'header' | 'none' } = {}, more: Record<string, Answer> = {}) {
  const trail: string[] = [];
  const noted = (what: 'search' | 'documentId') => (_: URL, init?: RequestInit) => {
    trail.push(`${server.at.who!.userId}: ${(JSON.parse(String(init!.body)) as Record<string, string>)[what]}`);
    return { outcome: 'inserted', anchor: { entryId: 'R1', queryText: 'q' } };
  };
  const server = sharedBrowser(
    {
      '/api/v1/me/tags': { total: 0, items: [] },
      '/api/v1/me/preferences': preferences,
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
      '/api/v1/search': results,
      ...Object.fromEntries(['d1', 'd2'].flatMap((each) => [[`/api/v1/volumes/${volume}/documents/${each}`, detail(each)], [`/api/v1/volumes/${volume}/documents/${each}/html`, {}]])),
      'POST /api/v1/me/history/searches': noted('search'),
      'POST /api/v1/me/history/documents': noted('documentId'),
      ...more,
    },
    how,
  );
  return { ...server, trail };
}

/** The page the browser loads in the tab next: at `address`, as one a link opens a tab at, or wherever the tab is. */
async function loads(address?: string) {
  if (address !== undefined) window.history.replaceState(null, '', address);
  const page = await nextPage();
  const { history } = page.renderAt(null, { askSession: true }).router;
  const there = async (to: string) => {
    await waitFor(() => expect(window.location.pathname + window.location.search).toBe(to));
    await settle();
  };
  const comesTo = async (move: () => void, to: string) => {
    act(move);
    await there(to);
  };
  await settle();
  return {
    ...page,
    history,
    goes: (to: string) => comesTo(() => history.push(to), to),
    back: (to: string) => comesTo(() => history.back(), to),
    forward: (to: string) => comesTo(() => history.forward(), to),
  };
}
const signIn = async (name: 'Eli' | 'Vida') => {
  fireEvent.change(await screen.findByLabelText(copy.signIn.name), { target: { value: name.toLowerCase() } });
  fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
  fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
  await screen.findByText(copy.app.signedInAs(name));
  await settle();
};
const signOut = async (page: Awaited<ReturnType<typeof loads>>) => {
  fireEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
  await waitFor(() => expect(page.reload).toHaveBeenCalledTimes(1));
};
const comesBack = async () => {
  act(() => void window.dispatchEvent(new Event('focus')));
  await settle();
};
const goesAway = async () => {
  const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
  act(() => void window.dispatchEvent(new Event('blur')));
  await settle();
  focused.mockRestore();
};
const notice = () => screen.queryByText(copy.whosePage.changed('Eli'));

beforeEach(() => {
  window.sessionStorage.clear();
  ownClock();
});
afterEach(() => {
  pageGone();
  theirClock();
  window.history.replaceState(null, '', '/');
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

describe('what is at an address the tab’s last reader chose', () => {
  it.each(kinds)('is no %s of whoever signs in there, nor once they go back to it, while what they go on to is', async (_what, theirs, first, next, second) => {
    const { trail } = corpus();
    const his = await loads(theirs);
    expect(trail).toEqual([`eli: ${first}`]);
    await signOut(his);
    const hers = await loads();
    await signIn('Vida');
    expect(trail).toHaveLength(1);
    await hers.goes(next);
    expect(trail.slice(1)).toEqual([`vida: ${second}`]);
    await hers.back(theirs);
    expect(trail).toHaveLength(2);
  });

  it.each(kinds)('is no %s of whoever goes forward to it, or loads it again there', async (_what, theirs, first) => {
    const { trail } = corpus();
    const his = await loads('/settings/tags');
    await his.goes(theirs);
    await his.back('/settings/tags');
    await signOut(his);
    const hers = await loads();
    await signIn('Vida');
    await hers.forward(theirs);
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
    expect(trail).toEqual([`eli: ${first}`]);
  });

  it.each(ways.flatMap(([way, how]) => kinds.map(([what, ...rest]) => ({ what, way, how, rest }))))(
    'is no $what of whoever goes back to it from another’s page, and one they go on to from there is, where people sign in $way',
    async ({ how, rest: [theirs, first, next, second] }) => {
      const { at, trail } = corpus(how);
      const his = await loads(theirs);
      await his.goes('/settings/tags');
      at.who = vida;
      await comesBack();
      act(() => his.history.back());
      await waitFor(() => expect(his.reload).toHaveBeenCalledTimes(1));
      handedOver();
      const hers = await loads();
      expect(window.location.pathname + window.location.search).toBe(theirs);
      expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
      expect(trail).toEqual([`eli: ${first}`]);

      // And his again, on hers.
      at.who = eli;
      await comesBack();
      act(() => hers.history.push(next));
      await waitFor(() => expect(hers.reload).toHaveBeenCalledTimes(1));
      handedOver(hers.history.location.state.__TSR_key);
      await loads();
      expect(trail.slice(1)).toEqual([`eli: ${second}`]);
    },
  );

  it.each(ways)('is no visit of whoever is there once the tab, with nothing kept but whose it was, is loaded again, where people sign in %s', async (_way, how) => {
    const { at, trail } = corpus(how);
    await loads(`/doc/${volume}/d1`);
    expect(trail).toEqual(['eli: d1']);
    // Eli has signed out in another tab, or the proxy has signed Vida in on its own page and sent her back to this one.
    at.who = how.auth === 'local' ? null : vida;
    await loads();
    if (how.auth === 'local') await signIn('Vida');
    expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
    expect(trail).toHaveLength(1);
  });

  it('is no visit of whoever signs in once the page that was signed out on, with something still under way, is loaded again', async () => {
    const { trail } = corpus();
    await loads(`/doc/${volume}/d1`);
    void (await import('../api/changes')).counted(() => new Promise(() => {}));
    fireEvent.click(screen.getByRole('button', { name: copy.app.signOut }));
    await settle(10_100);
    await screen.findByLabelText(copy.signIn.name);
    await loads();
    await signIn('Vida');
    expect(trail).toEqual(['eli: d1']);
  });

  it.each<[string, Record<string, string> | null]>([
    ['who was the last to read in the tab', null],
    ['who had signed out in it', { 'frus.chosen': '[]' }],
    ['of whom an older version of the app had kept something in it, and not whose that was', { 'frus.citationLookup': '{}' }],
  ])('is no visit of theirs who go back to it from one they typed in the tab, whose page was loaded anew for them, whoever’s it was: %s', async (_whose, kept) => {
    let who: () => Answer = () => ({ ...at.who, auth: 'header' });
    const { at, trail } = corpus({ auth: 'header' }, { '/api/v1/me': () => who() });
    await loads(`/doc/${volume}/d1`);
    window.dispatchEvent(new Event('pagehide'));
    if (kept) {
      window.sessionStorage.clear();
      for (const [name, value] of Object.entries(kept)) window.sessionStorage.setItem(name, value);
    }
    window.history.pushState(null, '', `/doc/${volume}/d2`);
    at.who = vida;
    // The server can't say who is there until the page has been left.
    who = () => new Promise<Answer>(() => {});
    const typed = await loads();
    await goesAway();
    who = () => ({ ...vida, auth: 'header' });
    await comesBack();
    await waitFor(() => expect(typed.reload).toHaveBeenCalledTimes(1));
    const hers = await loads();
    expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
    await hers.back(`/doc/${volume}/d1`);
    expect(trail).toEqual(['eli: d1']);
  });

  it('is no visit of whoever goes on from it before the server has said who they are, while what they go on to is', async () => {
    const asked = gate();
    let who: () => Answer = () => ({ ...at.who, auth: 'header' });
    const { at, trail } = corpus({ auth: 'header' }, { '/api/v1/me': () => who() });
    await loads(`/doc/${volume}/d1`);
    expect(trail).toEqual(['eli: d1']);
    at.who = vida;
    who = () => asked.opened.then(() => ({ ...vida, auth: 'header' }));
    const hers = await loads();
    await hers.goes(`/doc/${volume}/d2`);
    await act(async () => asked.open());
    await waitFor(() => expect(trail.slice(1)).toEqual(['vida: d2']));
    await settle();
    expect(trail).toHaveLength(2);
  });
});

describe.each(ways)('what someone else goes to on another’s page before it has been told of them, where people sign in %s', (_way, how) => {
  it.each(kinds)('is no %s of its reader’s once they are back, nor as the page is loaded again', async (_what, theirs, first, next) => {
    const { at, trail } = corpus(how);
    const page = await loads(theirs);
    expect(trail).toEqual([`eli: ${first}`]);
    at.who = vida;
    await page.goes(next);
    expect(notice()).not.toBeNull();
    at.who = eli;
    await comesBack();
    expect(notice()).toBeNull();
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    // What is his own is his still, though it is run or opened again.
    expect(new Set(trail)).toEqual(new Set([`eli: ${first}`]));
  });

  it('is no search of its reader’s who is named in another tab, and never comes to this one', async () => {
    const { at, trail } = corpus(how);
    const other = new BroadcastChannel('frus.reader');
    const seen = vi.spyOn(document, 'visibilityState', 'get');
    try {
      const page = await loads('/search?keywords=cuba');
      at.who = vida;
      await page.goes('/search?keywords=berlin');
      seen.mockReturnValue('hidden');
      vi.spyOn(document, 'hasFocus').mockReturnValue(false);
      act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
      await settle();
      if (how.auth === 'local') {
        at.who = null;
        other.postMessage(null);
        await screen.findByLabelText(copy.signIn.name);
      }
      at.who = eli;
      other.postMessage('eli');
      await settle(300);
      expect(notice()).toBeNull();
      expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
      expect(trail).toEqual(['eli: keywords=cuba']);
    } finally {
      other.close();
    }
  });

  it('is no search of its reader’s where the server was out of reach for as long as the other was there, so that it never said so', async () => {
    for (const told of how.auth === 'local' ? [true] : [true, false]) {
      const { at, trail, fetch } = corpus(how);
      const other = new BroadcastChannel('frus.reader');
      const page = await loads('/search?keywords=cuba');
      await goesAway();
      at.who = vida;
      if (told) other.postMessage('vida');
      vi.stubGlobal('fetch', () => Promise.reject(new TypeError('Failed to fetch')));
      await comesBack();
      await page.goes('/search?keywords=berlin');
      await goesAway();
      at.who = eli;
      if (told) other.postMessage('eli');
      vi.stubGlobal('fetch', fetch);
      await comesBack();
      expect(notice()).toBeNull();
      await loads();
      await settle();
      expect(window.location.search).toBe('?keywords=berlin');
      expect(trail).toEqual(['eli: keywords=cuba']);
      other.close();
      pageGone();
      vi.unstubAllGlobals();
    }
  });

  describe.each([0, 40, 900])('is no visit of its reader’s, whose session had ended without a word while the page was open, where %i ms after it is asked for', (after) => {
    it.each(failures)('%s, the window being left at once', async (_what, answers) => {
      const { at, trail, fetch } = corpus(how);
      const page = await loads(`/doc/${volume}/d1`);
      at.who = null;
      vi.stubGlobal('fetch', async () => {
        if (after > 0) await new Promise((next) => setTimeout(next, after));
        return answers();
      });
      act(() => page.history.push(`/doc/${volume}/d2`));
      await goesAway();
      await settle(after);
      at.who = eli;
      if (how.auth === 'local') countedElsewhere();
      vi.stubGlobal('fetch', fetch);
      await comesBack();
      await loads();
      expect(window.location.pathname).toBe(`/doc/${volume}/d2`);
      expect(trail).toEqual(['eli: d1']);
    });
  });

  it.each(kinds)('is no %s of its reader’s, though the server names them while the other is there, asked before they had left the window', async (_what, theirs, first, next) => {
    const { at, trail, fetch: answers } = corpus(how);
    const other = new BroadcastChannel('frus.reader');
    const signsIn = (who: typeof eli) => {
      at.who = who;
      if (how.auth !== 'local') return;
      countedElsewhere();
      other.postMessage(who.userId);
    };
    const focuses = () => act(() => void window.dispatchEvent(new Event('focus')));
    const page = await loads(theirs);
    // It is slow to say who is there, and to run a search or give a document.
    let slow = true;
    vi.stubGlobal('fetch', async (path: string, init?: RequestInit) => {
      const answer = await answers(path, init);
      const takes = !slow ? 0 : String(path).endsWith('/api/v1/me') ? 9_000 : /search|documents/.test(String(path)) ? 2_500 : 0;
      if (takes > 0) await new Promise((done) => setTimeout(done, takes));
      return answer;
    });
    focuses();
    await settle();
    await goesAway();
    await settle(6_000);
    signsIn(vida);
    await settle(1_500);
    focuses();
    await settle(100);
    act(() => page.history.push(next));
    // His name comes, and then what she went to.
    await settle(3_000);
    await goesAway();
    await settle(12_000);
    slow = false;
    signsIn(eli);
    await comesBack();
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(new Set(trail)).toEqual(new Set([`eli: ${first}`]));
    other.close();
  });

  it.runIf(how.auth === 'local').each(kinds)('is no %s of its reader’s, whose session had ended, once they have signed in again in a tab that says nothing of it, before what is asked for there is answered', async (_what, theirs, first, next) => {
    const asked = gate();
    const { at, trail, fetch: answers } = corpus(how);
    const page = await loads(theirs);
    at.who = null;
    vi.stubGlobal('fetch', (path: string, init?: RequestInit) => asked.opened.then(() => answers(path, init)));
    await page.goes(next);
    at.who = eli;
    countedElsewhere();
    await act(async () => asked.open());
    await settle();
    expect(trail).toEqual([`eli: ${first}`]);
  });

  it.each(failures)('is no visit of its reader’s, whose session had ended, where %s and the page is loaded again at it, its window never left', async (_what, answers) => {
    const { at, trail, fetch } = corpus(how);
    const page = await loads(`/doc/${volume}/d1`);
    at.who = null;
    vi.stubGlobal('fetch', async () => answers());
    await page.goes(`/doc/${volume}/d2`);
    at.who = eli;
    // With accounts he has signed in in another tab, which the browser has a count of.
    if (how.auth === 'local') countedElsewhere();
    window.dispatchEvent(new Event('pagehide'));
    // It does nothing any more, and is told of nothing.
    cleanup();
    vi.clearAllTimers();
    vi.stubGlobal('fetch', fetch);
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(trail).toEqual(['eli: d1']);
  });

  it('is their own as they press for it once they are back, the words being there still, and once', async () => {
    const { at, trail } = corpus(how);
    const page = await loads('/search?keywords=cuba');
    at.who = vida;
    await page.goes('/search?keywords=berlin');
    at.who = eli;
    await comesBack();
    expect(trail).toEqual(['eli: keywords=cuba']);
    const search = () => fireEvent.submit(screen.getByRole<HTMLInputElement>('searchbox', { name: copy.search.label }).form!);
    search();
    await waitFor(() => expect(trail).toEqual(['eli: keywords=cuba', 'eli: keywords=berlin']));
    search();
    await settle();
    await loads();
    expect(trail).toHaveLength(2);
  });
});

describe.each(ways)('what is gone to on a page that the server can’t say the reader of, in a tab that someone has read in, where people sign in %s', (_way, how) => {
  it.each(
    kinds.flatMap(([what, ...rest]) =>
      ([['refuses to say', () => new ProblemAnswer(503, 'USER_DATA_UNAVAILABLE', 'The disk is full.')], ['doesn’t answer', () => new Promise<Answer>(() => {})]] as const).map(([server, answer]) => ({ what, server, answer, rest })),
    ),
  )('is no $what of theirs, whom it names once the page has been left, where it $server', async ({ answer, rest: [theirs, first, next] }) => {
    let who: () => Answer = () => ({ ...at.who, auth: how.auth });
    const { at, trail } = corpus(how, { '/api/v1/me': () => who() });
    await loads(theirs);
    // Vida has signed in in another tab, and loads this one again.
    at.who = vida;
    who = answer;
    const noOnes = await loads();
    await noOnes.goes(next);
    await goesAway();
    at.who = eli;
    who = () => ({ ...eli, auth: how.auth });
    await comesBack();
    await waitFor(() => expect(noOnes.reload).toHaveBeenCalledTimes(1));
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(new Set(trail)).toEqual(new Set([`eli: ${first}`]));
  });
});

describe('what is gone to on a page while no one is signed in', () => {
  const goesAway = async () => {
    const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
    act(() => void window.dispatchEvent(new Event('blur')));
    await settle(50);
    focused.mockRestore();
  };

  describe.each([
    ['as it is come back to', true],
    ['as what is asked for there is refused', false],
  ])('behind a proxy, which the page is told of %s', (_when, comes) => {
    it.each(kinds)('is no %s of its reader’s once they are back, nor as the page is loaded again', async (_what, theirs, first, next) => {
      for (const left of [false, true]) {
        const { at, trail } = corpus({ auth: 'header' });
        const page = await loads(theirs);
        at.who = null;
        if (comes) await comesBack();
        await page.goes(next);
        if (left) await goesAway();
        at.who = eli;
        await comesBack();
        await loads();
        expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
        expect(new Set(trail)).toEqual(new Set([`eli: ${first}`]));
        pageGone();
        vi.unstubAllGlobals();
      }
    });
  });

  it.each([
    ['who sign in at it', false],
    ['who sign in once anyone has read there, whom the proxy lets', true],
  ])('is no visit of theirs %s, behind a proxy, where it was gone to on the last reader’s page, which is loaded anew at it', async (_who, read) => {
    const { at, trail } = corpus({ auth: 'header' });
    const his = await loads(`/doc/${volume}/d1`);
    at.who = null;
    await comesBack();
    await his.goes(`/doc/${volume}/d2`);
    expect(his.reload).toHaveBeenCalledTimes(1);
    if (read) {
      const noOnes = await loads();
      expect(window.location.pathname).toBe(`/doc/${volume}/d2`);
      await goesAway();
      at.who = vida;
      await comesBack();
      await waitFor(() => expect(noOnes.reload).toHaveBeenCalledTimes(1));
    }
    at.who = vida;
    const hers = await loads();
    expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
    expect(trail).toEqual(['eli: d1']);
    await hers.goes('/settings/tags');
    await hers.goes(`/doc/${volume}/d2`);
    expect(trail).toEqual(['eli: d1', 'vida: d2']);
  });

  it('is no visit of the last reader’s, behind a proxy that lets anyone read, where the page was loaded again meanwhile', async () => {
    const { at, trail } = corpus({ auth: 'header' });
    const his = await loads(`/doc/${volume}/d1`);
    at.who = null;
    await comesBack();
    await his.goes('/settings/tags');
    const noOnes = await loads();
    await noOnes.goes(`/doc/${volume}/d2`);
    await goesAway();
    at.who = eli;
    await comesBack();
    await waitFor(() => expect(noOnes.reload).toHaveBeenCalledTimes(1));
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(trail).toEqual(['eli: d1']);
  });

  it('is no visit of the last reader’s, behind a proxy, where the page was loaded again before the server had said that no one is', async () => {
    const { at, trail, fetch: answers } = corpus({ auth: 'header' });
    const his = await loads(`/doc/${volume}/d1`);
    await his.goes('/settings/tags');
    await goesAway();
    at.who = null;
    vi.stubGlobal('fetch', (path: string, init?: RequestInit) => (String(path).endsWith('/auth/session') ? new Promise(() => {}) : answers(path, init)));
    await comesBack();
    await his.goes(`/doc/${volume}/d2`);
    vi.stubGlobal('fetch', answers);
    window.dispatchEvent(new Event('pagehide'));
    at.who = eli;
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(trail).toEqual(['eli: d1']);
  });

  it.each(['another tab says so', 'the window is come back to'])('is no visit of its reader’s, with an account, who signs in again in another tab, where a dialog had kept the page as it was, once %s', async (told) => {
    const { at, trail } = corpus();
    const other = new BroadcastChannel('frus.reader');
    const says = (who: string | null) => (told === 'another tab says so' ? act(() => other.postMessage(who)) : comesBack());
    const page = await loads(`/doc/${volume}/d1`);
    const dialog = document.body.appendChild(document.createElement('dialog'));
    dialog.setAttribute('open', '');
    at.who = null;
    await says(null);
    await settle();
    expect(screen.queryByLabelText(copy.signIn.name)).toBeNull();
    dialog.remove();
    await page.goes(`/doc/${volume}/d2`);
    at.who = eli;
    await says('eli');
    await settle();
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Eli'))).toBeTruthy();
    expect(trail).toEqual(['eli: d1']);
    other.close();
  });

  it('is no visit of theirs who sign in at it on the page itself, since anyone may have opened it, though all that they had till then is theirs still, and what they go on to', async () => {
    const { at, trail } = corpus();
    const page = await loads(`/doc/${volume}/d1`);
    await page.goes('/settings/tags');
    at.who = null;
    await page.goes(`/doc/${volume}/d2`);
    await comesBack();
    await signIn('Eli');
    await settle();
    expect(screen.getByRole('heading', { level: 1, name: /Document d2/ })).toBeTruthy();
    expect(trail).toEqual(['eli: d1']);
    await page.back('/settings/tags');
    await page.back(`/doc/${volume}/d1`);
    expect(trail).toEqual(['eli: d1', 'eli: d1']);
    await page.goes(`/doc/${volume}/d2`);
    expect(trail).toEqual(['eli: d1', 'eli: d1', 'eli: d2']);
  });

  it('takes nothing from what its reader had opened before, behind a proxy', async () => {
    const { at, trail } = corpus({ auth: 'header' });
    const page = await loads('/settings/tags');
    await page.goes(`/doc/${volume}/d1`);
    at.who = null;
    await page.goes('/settings/tags');
    await comesBack();
    at.who = eli;
    await comesBack();
    await page.back(`/doc/${volume}/d1`);
    expect(trail).toEqual(['eli: d1', 'eli: d1']);
  });
});

describe('what the tab’s present reader chooses', () => {
  it('is a search they press for on the words that the last reader left there, as they do by any other', async () => {
    const { trail } = corpus();
    await signOut(await loads('/search?keywords=cuba'));
    await loads();
    await signIn('Vida');
    expect(trail).toEqual(['eli: keywords=cuba']);
    fireEvent.submit(screen.getByRole<HTMLInputElement>('searchbox', { name: copy.search.label }).form!);
    await waitFor(() => expect(trail.slice(1)).toEqual(['vida: keywords=cuba']));
    // And at that address from then on.
    await loads();
    expect(trail).toHaveLength(2);
    expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
  });

  it.each(['a tab opened behind another', 'a window left for a moment'])('is what they opened the page at, though the server says who they are only after they have come to it: %s', async (what) => {
    for (const [to, first] of [[`/doc/${volume}/d1`, 'd1'], ['/search?keywords=cuba', 'keywords=cuba']] as const) {
      const asked = gate();
      let who: () => Answer = () => asked.opened.then(() => eli);
      const { trail } = corpus({}, { '/api/v1/me': () => who() });
      const behind = what === 'a tab opened behind another';
      const seen = vi.spyOn(document, 'visibilityState', 'get').mockReturnValue(behind ? 'hidden' : 'visible');
      const page = await loads(to);
      if (!behind) {
        const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
        act(() => void window.dispatchEvent(new Event('blur')));
        await settle(50);
        focused.mockRestore();
      }
      seen.mockRestore();
      who = () => eli;
      act(() => void (behind ? document.dispatchEvent(new Event('visibilitychange', { bubbles: true })) : window.dispatchEvent(new Event('focus'))));
      await act(async () => asked.open());
      await waitFor(() => expect(page.reload).toHaveBeenCalledTimes(1));
      expect(trail).toEqual([]);
      await loads();
      await waitFor(() => expect(trail).toEqual([`eli: ${first}`]));
      pageGone();
      vi.unstubAllGlobals();
    }
  });

  it.each(['the page loaded again at it', 'someone having gone on to it from there'])('isn’t what it was at, with no one named, as it was left, by someone who may have been anyone, %s', async (how) => {
    let who: () => Answer = () => new Promise<Answer>(() => {});
    const { at, trail } = corpus({ auth: 'header' }, { '/api/v1/me': () => who() });
    let page = await loads(`/doc/${volume}/d1`);
    if (how === 'the page loaded again at it') page = await loads();
    else await page.goes(`/doc/${volume}/d2`);
    await goesAway();
    at.who = vida;
    who = () => ({ ...vida, auth: 'header' });
    await comesBack();
    await waitFor(() => expect(page.reload).toHaveBeenCalledTimes(1));
    await loads();
    expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
    expect(trail).toEqual([]);
  });

  it.each(ways)('is what they go to and leave the window before it is answered, where people sign in %s', async (_way, how) => {
    for (const [, theirs, first, next, second] of kinds) {
      const asked = gate();
      const { trail, fetch: answers } = corpus(how);
      const page = await loads(theirs);
      vi.stubGlobal('fetch', (path: string, init?: RequestInit) => asked.opened.then(() => answers(path, init)));
      await page.goes(next);
      await goesAway();
      await act(async () => asked.open());
      await settle();
      expect(trail).toEqual([`eli: ${first}`, `eli: ${second}`]);
      pageGone();
      vi.unstubAllGlobals();
    }
  });

  it('is what they go on to before the server has said who they are, though another tab of theirs says so meanwhile', async () => {
    const asked = gate();
    const { trail } = corpus({}, { '/api/v1/me': () => asked.opened.then(() => eli) });
    const other = new BroadcastChannel('frus.reader');
    const page = await loads('/settings/tags');
    await page.goes(`/doc/${volume}/d1`);
    other.postMessage('eli');
    await settle();
    await act(async () => asked.open());
    await waitFor(() => expect(trail).toEqual(['eli: d1']));
    other.close();
  });

  it.each(ways)('is what they go on to and leave the window at, though the server says who they are only then, where people sign in %s', async (_way, how) => {
    const asked = gate();
    const { trail } = corpus(how, { '/api/v1/me': () => asked.opened.then(() => ({ ...eli, ...how })) });
    const page = await loads('/settings/tags');
    await page.goes(`/doc/${volume}/d1`);
    await goesAway();
    await act(async () => asked.open());
    await waitFor(() => expect(trail).toEqual(['eli: d1']));
  });

  it('isn’t what the last one left in the address, though a page of no one’s has come between them, whom the proxy lets read', async () => {
    const { at, trail } = corpus({ auth: 'header' });
    await loads('/search?keywords=cuba');
    expect(trail).toEqual(['eli: keywords=cuba']);
    at.who = null;
    await loads();
    await loads();
    // Vida signs in on the proxy's own page, which sends her back to the address, as another entry of the tab's history.
    at.who = vida;
    window.history.pushState(null, '', '/sign-in-of-the-proxy');
    const hers = await loads('/search?keywords=cuba');
    if (vi.mocked(hers.reload).mock.calls.length > 0) await loads();
    expect(screen.getByText(copy.app.signedInAs('Vida'))).toBeTruthy();
    expect(trail).toEqual(['eli: keywords=cuba']);
    const again = await loads();
    await again.goes('/search?keywords=berlin');
    expect(trail.slice(1)).toEqual(['vida: keywords=berlin']);
  });

  it('is their first search too, from the empty box one step back from the last reader’s', async () => {
    const { trail } = corpus();
    const his = await loads('/search');
    await his.goes('/search?keywords=cuba');
    await signOut(his);
    const hers = await loads();
    await signIn('Vida');
    await hers.back('/search');
    await hers.goes('/search?keywords=berlin');
    expect(trail).toEqual(['eli: keywords=cuba', 'vida: keywords=berlin']);
  });

  it('is a search of theirs though it has the words of the last reader’s, which they found there', async () => {
    const { trail } = corpus();
    const his = await loads('/search?keywords=cuba');
    await signOut(his);
    const hers = await loads();
    await signIn('Vida');
    await hers.goes('/browse');
    expect(trail).toHaveLength(1);
    await hers.goes('/search?keywords=cuba');
    expect(trail).toEqual(['eli: keywords=cuba', 'vida: keywords=cuba']);
  });

  it('is the next document, and the one before it, which the reader’s own links put in the place of the last', async () => {
    const { trail } = corpus();
    await signOut(await loads(`/doc/${volume}/d1`));
    const hers = await loads();
    await signIn('Vida');
    for (const [link, to] of [[copy.reader.next, 'd2'], [copy.reader.previous, 'd1'], [copy.reader.next, 'd2']] as const) {
      const entries = window.history.length;
      fireEvent.click(await screen.findByRole('link', { name: link }));
      await waitFor(() => expect(window.location.pathname).toBe(`/doc/${volume}/${to}`));
      await settle();
      expect(window.history.length).toBe(entries);
    }
    expect(trail).toEqual(['eli: d1', 'vida: d2', 'vida: d1', 'vida: d2']);
    // But not the one she found there, under another of its rails.
    act(() => hers.history.push('/settings/tags'));
    await settle();
    expect(trail).toHaveLength(4);
  });

  it('isn’t the document they found there, whose rail they open or close', async () => {
    const { trail } = corpus();
    await signOut(await loads(`/doc/${volume}/d1`));
    await loads();
    await signIn('Vida');
    fireEvent.click(await screen.findByRole('button', { name: copy.reader.cite }));
    await waitFor(() => expect(window.location.search).toBe('?rail=cite'));
    await settle();
    await loads();
    expect(trail).toEqual(['eli: d1']);
  });

  it('is an address they open the page at, as by a link, in a tab that was another’s', async () => {
    const { trail } = corpus();
    await signOut(await loads(`/doc/${volume}/d1`));
    await loads();
    await signIn('Vida');
    await loads(`/doc/${volume}/d2`);
    expect(trail).toEqual(['eli: d1', 'vida: d2']);
  });

  it('is every address in a tab that has had no other, as before: each visit to a document, and a search but once', async () => {
    const { trail } = corpus();
    const first = await loads(`/doc/${volume}/d1`);
    await first.goes(`/doc/${volume}/d2`);
    await first.back(`/doc/${volume}/d1`);
    await loads();
    expect(trail).toEqual(['eli: d1', 'eli: d2', 'eli: d1', 'eli: d1']);
    trail.length = 0;
    await loads('/search?keywords=cuba');
    await loads();
    expect(trail).toEqual(['eli: keywords=cuba']);
    expect(window.sessionStorage.getItem('frus.chosen')).toBeNull();
  });

  it('is every address with no sign-in, of which the tab keeps nothing, however often the window is left', async () => {
    const { trail } = corpus({ auth: 'none' });
    const page = await loads(`/doc/${volume}/d1`);
    for (const next of ['/settings/tags', `/doc/${volume}/d2`]) {
      await goesAway();
      await comesBack();
      // One has nothing to put in a history, and one has.
      await page.goes(next);
    }
    await goesAway();
    expect(Object.keys(window.sessionStorage).filter((key) => key.startsWith('frus.'))).toEqual([]);
    await loads();
    expect(trail).toEqual(['d1', 'd2', 'd2'].map((each) => `eli: ${each}`));
  });
});

describe('the address of what a screen shows', () => {
  it('is the one it came to show it at, though its reader has gone on by the time that it is answered', () => {
    const history = createMemoryHistory({ initialEntries: [`/doc/${volume}/d1`] });
    followAddresses(history);
    const { result, rerender } = renderHook(({ shown }) => useAddressOf(shown), { initialProps: { shown: 'd1' } });
    const first = addressNow();
    history.push(`/doc/${volume}/d2`);
    // Its answer comes before the next document takes its place.
    rerender({ shown: 'd1' });
    expect(addressNow()).not.toBe(first);
    expect(result.current.current).toBe(first);
    rerender({ shown: 'd2' });
    expect(result.current.current).toBe(addressNow());
  });
});
