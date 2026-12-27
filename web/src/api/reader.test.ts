// Whose page it is (S39a's follow-up): the first who is known to be reading it, whom every request then names but those to sign
// in or out; and what the tab kept for it is theirs alone whose it was. Each page here is the modules loaded anew, as a page's
// are.
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { countSigning } from './otherTabs';

const lookup = 'frus.citationLookup';
const { sessionStorage: tab } = window;

/** The page the tab loads next. */
async function load() {
  vi.resetModules();
  const [reader, base, { noteWhoReads }] = await Promise.all([import('./reader'), import('./base'), import('./userData')]);
  return { ...reader, ...base, noteWhoReads };
}
const person = (userId: string, auth: 'local' | 'header' | 'none' = 'local') => ({ userId, auth, displayName: userId, roles: [], userData: true, csrfToken: '' });

beforeEach(() => tab.clear());
afterEach(() => {
  tab.clear();
  vi.unstubAllGlobals();
  vi.resetModules();
});

describe('a page’s reader', () => {
  it('is the first who is known to be reading it, for as long as it lives', async () => {
    const page = await load();
    expect(page.pageReader()).toBeNull();
    expect(page.mayBeReadBy('eli') && page.mayBeReadBy('vida')).toBe(true);
    page.noteWhoReads(person('eli'));
    page.noteWhoReads(person('vida'));
    expect(page.pageReader()).toBe('eli');
    expect([page.mayBeReadBy('eli'), page.mayBeReadBy('vida')]).toEqual([true, false]);
  });

  it('is who was there when the server was asked, and no one once the page was left with no one known to be reading it', async () => {
    const answers = [person('eli'), person('vida')];
    vi.stubGlobal('fetch', vi.fn(() => Promise.resolve(Response.json(answers.shift()))));
    const page = await load();
    const { meQuery } = await import('./userData');
    const ask = (query = meQuery, { signal } = new AbortController()) => (query.queryFn as (context: object) => Promise<unknown>)({ signal });
    // Asked before it was left, whenever it is answered.
    const asked = ask();
    page.noteLeft();
    await asked;
    expect(page.pageReader()).toBe('eli');

    const other = await load();
    other.noteLeft();
    await ask((await import('./userData')).meQuery);
    expect([other.pageReader(), other.mayBeReadBy('vida'), other.mayBeReadBy(null)]).toEqual([null, false, true]);
    // One that is someone's is theirs, however often they leave it.
    page.noteLeft();
    expect([page.leftUnnamed(), page.mayBeReadBy('eli')]).toEqual([false, true]);

    // Nor is it whoever is named by an answer that is waited for no more, as once the page has asked again.
    answers.push(person('eli'));
    const third = await load();
    const [{ meQuery: query }, stop] = [await import('./userData'), new AbortController()];
    const old = ask(query, stop);
    stop.abort();
    await expect(old).rejects.toThrow();
    expect(third.pageReader()).toBeNull();
  });

  it('is named by every request but those to sign in or out, and those that ask who is reading', async () => {
    const fetch = vi.fn(() => Promise.resolve(new Response()));
    vi.stubGlobal('fetch', fetch);
    const page = await load();
    const sent = (path: string, request = page.request, init?: { method?: string; headers?: Record<string, string> }) => {
      void request(path, init);
      const [, { headers } = {}] = fetch.mock.lastCall as unknown as [string, RequestInit?];
      return new Headers(headers).get('X-FRUS-Reader');
    };
    expect(sent('/api/v1/me')).toBeNull();
    page.noteWhoReads(person('José, 100%'));
    for (const path of ['/api/v1/me', '/api/v1/me/notes?limit=5', '/api/v1/spaces/T1/tags', '/api/v1/search?keywords=cuba', '/api/v1/admin/users']) {
      expect(sent(path), path).toBe('Jos%C3%A9%2C%20100%25');
    }
    expect(sent('/api/v1/me/tags', page.request, { method: 'POST', headers: { 'X-CSRF-Token': 'T' } })).toBe('Jos%C3%A9%2C%20100%25');
    expect(new Headers((fetch.mock.lastCall as unknown as [string, RequestInit])[1].headers).get('X-CSRF-Token')).toBe('T');
    for (const path of ['/api/v1/auth/session', '/api/v1/auth/sign-in', '/api/v1/auth/sign-out', '/readyz', '/version']) expect(sent(path), path).toBeNull();
    expect(sent('/api/v1/me', page.requestAsWhoever)).toBeNull();
  });

  it('is no one, and named by nothing, where no one signs in', async () => {
    const fetch = vi.fn(() => Promise.resolve(new Response()));
    vi.stubGlobal('fetch', fetch);
    const page = await load();
    page.noteWhoReads(person('owner', 'none'));
    expect(page.pageReader()).toBeNull();
    expect(tab).toHaveLength(0);
    // As it was before there was anyone to name.
    const init = { method: 'POST' };
    void page.request('/api/v1/me/tags', init);
    void page.request('/api/v1/me');
    expect(fetch.mock.calls).toEqual([['/api/v1/me/tags', init], ['/api/v1/me', {}]]);
    expect((fetch.mock.calls as unknown as [string, RequestInit][])[0]![1]).toBe(init);
  });
});

describe('who the server last said is there', () => {
  /** Eli's page, which has asked for something by `init`, and what it was `given`. */
  async function asked(given: () => Response, init?: RequestInit & { headers?: Record<string, string> }, path = '/api/v1/search') {
    const page = await load();
    page.noteWhoReads(person('eli'));
    vi.stubGlobal('fetch', async () => given());
    await page.request(path, init).catch(() => {});
    return page;
  }
  const json = { headers: { Accept: 'application/json' } };
  const type = (contentType: string, status = 200, body = '{}') => () => new Response(body, { status, headers: { 'content-type': contentType } });
  const refuses = (code: string) => type('application/problem+json', 403, JSON.stringify({ code }));

  it.each<[string, () => Response, object?]>([
    ['answers', type('application/json'), json],
    ['answers with nothing', () => new Response(null, { status: 204 }), json],
    ['gives a file', type('text/csv')],
    ['gives a file that is named, asked to say why where there is none', () => new Response('a,b', { headers: { 'content-type': 'text/csv', 'content-disposition': 'attachment; filename="FRUS-Analytics.csv"' } }), json],
    ['refuses it', type('application/problem+json', 422), json],
    ['refuses it for what they are in the team, which it looks at once it knows who asks', refuses('ROLE_REQUIRED'), json],
    ['is asked no more', () => {
      throw new DOMException('Asked no more.', 'AbortError');
    }, json],
  ])('is there still as long as the server %s', async (_what, given, init) => {
    expect((await asked(given, init)).isSureWhoIsThere()).toBe(true);
  });

  it.each<[string, () => Response, object?]>([
    ['nothing answers', () => {
      throw new TypeError('Failed to fetch');
    }, json],
    ['the server fails', type('application/problem+json', 503), json],
    ['something else answers in its place', type('text/html'), json],
    ['something else says that there is no such page', type('text/plain', 404)],
    ['it is sent on elsewhere', () => Object.defineProperty(type('application/json')(), 'redirected', { value: true }), json],
    ['the server refuses it to whoever is there', refuses('CSRF_TOKEN_INVALID'), json],
    ['a refusal comes that can’t be read', type('application/problem+json', 403, '<'), json],
    ['something else refuses it', type('application/json', 403, '{"code":"ROLE_REQUIRED"}'), json],
  ])('may be so no more once %s, until it says so again', async (_what, given, init) => {
    const page = await asked(given, init);
    expect(page.isSureWhoIsThere()).toBe(false);
    page.noteWhoIsThere('eli');
    expect(page.isSureWhoIsThere()).toBe(true);
  });

  it('is there still while the server isn’t ready, which says nothing of anyone', async () => {
    expect((await asked(type('application/json', 503), json, '/readyz')).isSureWhoIsThere()).toBe(true);
  });

  it('may be so no more once the page is come back to, whoever it was, and isn’t known before it has said', async () => {
    const page = await load();
    expect(page.isSureWhoIsThere()).toBe(false);
    page.noteWhoReads(person('eli'));
    for (const says of [() => {}, () => page.noteWhoIsThere('eli'), () => page.noteNoOne(), () => page.noteWhoIsThere('vida'), () => page.noteSomeoneElse()]) {
      says();
      expect(page.isSureWhoIsThere()).toBe(true);
      page.noteStay();
      expect(page.isSureWhoIsThere()).toBe(false);
    }
  });

  it.each<[string, number, (page: Awaited<ReturnType<typeof load>>) => void]>([
    ['not while whoever asked it stays at the page', 0, (page) => page.noteAsked('/api/v1/search')()],
    ['once they have left it', 1, (page) => {
      const unanswered = page.noteAsked('/api/v1/search');
      page.noteStayOver();
      unanswered();
    }],
    ['once it has been left and come back to', 1, (page) => {
      const unanswered = page.noteAsked('/api/v1/search');
      page.noteStayOver();
      page.noteStay();
      unanswered();
    }],
    ['where it was asked with the page left, as what waited to be sent', 1, (page) => {
      page.noteStayOver();
      const unanswered = page.noteAsked('/api/v1/search');
      page.noteStay();
      unanswered();
    }],
    ['not for all that the page is told of twice that it is come back to', 0, (page) => {
      page.noteStay();
      const unanswered = page.noteAsked('/api/v1/search');
      page.noteStay();
      unanswered();
    }],
  ])('may not have been, behind a proxy, where anything but the server answers: %s', async (_when, turns, does) => {
    for (const auth of ['header', 'local'] as const) {
      const page = await load();
      page.noteWhoReads(person('eli', auth));
      does(page);
      // With accounts the browser's count says so.
      expect([page.readersTurns(), page.isSureWhoIsThere()]).toEqual([auth === 'header' ? turns : 0, false]);
    }
  });

  it('is whoever it last named, though a refusal since names no one, and no one signed in since then is no news', async () => {
    const page = await load();
    page.noteWhoReads(person('eli'));
    page.noteSomeoneElse();
    expect(page.lastSaidToBeThere()).toBeUndefined();
    page.noteWhoIsThere('vida');
    page.noteSomeoneElse();
    page.noteNoOne();
    expect(page.lastSaidToBeThere()).toBe('vida');
  });

  it('may not have been, since the browser’s count went up, but not since before the page was anyone’s', async () => {
    const page = await load();
    countSigning();
    page.noteWhoReads(person('eli'));
    expect(page.readersTurns()).toBe(0);
    countSigning();
    expect([page.readersTurns(), page.readersTurns()]).toEqual([1, 1]);
  });
});

describe('what the tab kept for a page', () => {
  it('is its reader’s whose it was, and no one else’s', async () => {
    const first = await load();
    first.noteWhoReads(person('eli'));
    tab.setItem(lookup, '{}');
    const next = await load();
    expect(next.keptForSomeone()).toBe(true);
    expect([next.mayBeReadBy('eli'), next.mayBeReadBy('vida')]).toEqual([true, false]);
    // Whoever it isn't for doesn't come to be the page's reader, and the tab's things stay as they are said to be.
    next.noteWhoReads(person('vida'));
    expect(next.pageReader()).toBeNull();
    expect((await load()).mayBeReadBy('eli')).toBe(true);
    next.noteWhoReads(person('eli'));
    expect(next.keptForSomeone()).toBe(false);
  });

  it('is no one’s where that isn’t said, as before pages had readers, in a team’s space too', async () => {
    tab.setItem(`${lookup}.team-1`, '{}');
    const page = await load();
    expect(page.keptForSomeone()).toBe(true);
    expect(page.mayBeReadBy('eli')).toBe(false);
  });

  it('is nothing where it is another’s on the server’s address, or only whose it would be, which goes with it', async () => {
    const first = await load();
    first.noteWhoReads(person('eli'));
    // As the router keeps the scroll.
    tab.setItem('tsr-scroll-restoration-v1_3', '{}');
    const next = await load();
    expect(next.keptForSomeone()).toBe(false);
    expect(next.mayBeReadBy('vida')).toBe(true);
    // Kept before anyone is known to be reading, it is not taken for the last reader's.
    tab.setItem(lookup, '{}');
    const last = await load();
    expect([last.mayBeReadBy('eli'), last.tabIsOf('eli')]).toEqual([false, false]);
  });

  it('is kept by a page while the tab is whose it is, and not once it has been another’s, or they have signed out there, until it is theirs again', async () => {
    const page = await load();
    const keeps = (value: number) => {
      page.keepInTheTab(lookup, value);
      return tab.getItem(lookup);
    };
    expect(keeps(1)).toBe('1');
    tab.removeItem(lookup);
    // The tab's next, which nothing was kept for, keeps what it likes before its reader is known; and then that isn't his, whose the
    // tab last was, nor does his page, brought back, add to it until the tab is his again.
    page.noteWhoReads(person('eli'));
    const next = await load();
    expect(next.lastInTheTab()).toBe('eli');
    next.keepInTheTab(lookup, 1);
    next.keepInTheTab(lookup, 2);
    expect([tab.getItem(lookup), next.lastInTheTab()]).toEqual(['2', null]);
    expect(keeps(3)).toBe('2');
    page.noteReader('eli');
    expect(keeps(3)).toBe('3');
    // Nor does that next one, brought back in its turn.
    next.keepInTheTab(lookup, 2);
    expect(tab.getItem(lookup)).toBe('3');
    tab.setItem('frus.reader', 'vida');
    expect(keeps(4)).toBe('3');
    tab.clear();
    expect(keeps(5)).toBeNull();
    page.noteReader('eli');
    expect(keeps(6)).toBe('6');
  });

  it('is theirs who read there last, once the server has named them, and not whose the tab was before', async () => {
    (await load()).noteWhoReads(person('vida'));
    const page = await load();
    expect([page.tabIsOf('vida'), page.tabIsOf('eli')]).toEqual([true, false]);
    page.noteWhoReads(person('eli'));
    expect([page.tabIsOf('vida'), page.tabIsOf('eli')]).toEqual([false, true]);
  });

  it('says that someone has read in the tab, though not who, or where they have signed out there, and nothing of a new one', async () => {
    expect((await load()).tabHasHadAReader()).toBe(false);
    tab.setItem(lookup, '{}');
    expect((await load()).tabHasHadAReader()).toBe(true);
    tab.clear();
    (await load()).noteWhoReads(person('eli'));
    expect((await load()).tabHasHadAReader()).toBe(true);
    tab.clear();
    await load();
    (await import('./addresses')).passOn();
    expect((await load()).tabHasHadAReader()).toBe(true);
  });

  it('says that the page was loaded anew, to the one that takes its place and no other', async () => {
    expect((await load()).openedAnew).toBe(false);
    (await load()).noteLoadedAnew();
    expect([(await load()).openedAnew, (await load()).openedAnew]).toEqual([true, false]);
    expect(tab).toHaveLength(0);
  });

  it('is nothing in a browser that keeps nothing', async () => {
    const storage = vi.spyOn(window, 'sessionStorage', 'get').mockImplementation(() => {
      throw new DOMException('Denied.', 'SecurityError');
    });
    try {
      const page = await load();
      page.noteLoadedAnew();
      page.noteWhoReads(person('eli'));
      expect([page.openedAnew, page.keptForSomeone(), page.pageReader()]).toEqual([false, false, 'eli']);
    } finally {
      storage.mockRestore();
    }
  });
});
