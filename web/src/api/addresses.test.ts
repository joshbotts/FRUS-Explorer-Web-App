// Which addresses in the tab's history its present reader chose (S39a's follow-up): every one of them in a tab that has had one
// reader; and once it has passed to another, those they have gone to since, through a reload too, and none of the last one's.
import { QueryClient } from '@tanstack/react-query';
import { createBrowserHistory, type RouterHistory } from '@tanstack/react-router';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { gate } from '../test/held';
import { me } from '../test/notes';

const { sessionStorage: tab } = window;
const [cuba, berlin] = ['/search?keywords=cuba', '/search?keywords=berlin'];
const [first, second] = ['/doc/frus1961-63v06/d1', '/doc/frus1961-63v06/d2'];
const settle = () => new Promise((done) => setTimeout(done, 20));

/** The history of the page that is open, which hears of what the next one does with the tab's until it goes. */
let open: RouterHistory | null = null;
const goes = () => {
  open?.destroy();
  open = null;
};

/** The page the tab loads next, once the last has gone, at the address it is at, in the history that outlives it. */
async function load() {
  goes();
  vi.resetModules();
  const [addresses, reader] = [await import('./addresses'), await import('./reader')];
  const history = createBrowserHistory();
  open = history;
  addresses.followAddresses(history);
  const here = () => addresses.chose(addresses.addressNow());
  /** Goes to an address, or puts it in the place of the one the page is at, which the history writes a moment after it says so. */
  const moves = (how: 'push' | 'replace', to: string) => {
    history[how](to);
    history.flush();
  };
  const back = async () => {
    history.back();
    await settle();
  };
  return { ...addresses, ...reader, history, here, back, to: (to: string) => moves('push', to), inPlace: (to: string) => moves('replace', to) };
}

type Page = Awaited<ReturnType<typeof load>>;

/** Eli's page, which has been to `addresses`, and the tab once he has signed out on it. */
async function elisTab(...addresses: string[]) {
  const eli = await load();
  eli.noteReader('eli');
  for (const each of addresses) eli.to(each);
  tab.clear();
  eli.passOn();
}
/** The page Vida opens next, or once more. */
async function vidas() {
  const vida = await load();
  vida.noteReader('vida');
  return vida;
}

beforeEach(() => {
  tab.clear();
  window.history.replaceState(null, '', '/');
});
afterEach(() => {
  goes();
  tab.clear();
  window.history.replaceState(null, '', '/');
  vi.unstubAllGlobals();
  vi.resetModules();
});

describe('an address of the tab’s', () => {
  it('is its one reader’s, whichever it is, and nothing is kept of it', async () => {
    const page = await load();
    page.noteReader('eli');
    page.to('/search');
    expect(page.here()).toBe(true);
    await page.back();
    expect(page.here()).toBe(true);
    expect(tab.getItem('frus.chosen')).toBeNull();
  });

  it('is the last reader’s once the tab has passed to another, and theirs who go on from it, after a reload too', async () => {
    await elisTab(cuba);
    const vida = await vidas();
    expect(vida.here()).toBe(false);
    vida.to(berlin);
    expect(vida.here()).toBe(true);
    // As the same screen's address is written anew in its place.
    vida.inPlace(`${berlin}&panel=facets`);
    expect(vida.here()).toBe(true);
    await vida.back();
    expect(vida.here()).toBe(false);
    vida.inPlace(`${cuba}&panel=facets`);
    expect(vida.here()).toBe(false);

    const again = await vidas();
    expect(again.here()).toBe(false);
    again.history.forward();
    await settle();
    expect(again.here()).toBe(true);
  });

  it('is theirs still on the tab’s next page, each they have gone to since, written anew there or not, and none before them', async () => {
    await elisTab();
    const vida = await vidas();
    vida.to(berlin);
    vida.to(second);
    const again = await vidas();
    again.inPlace(`${second}?rail=cite`);
    expect(again.here()).toBe(true);
    await again.back();
    expect(again.here()).toBe(true);
    await again.back();
    expect(again.here()).toBe(false);
  });

  it('is the last reader’s where they go back to it from another of theirs, and open or close its panel', async () => {
    await elisTab(first, cuba);
    const vida = await vidas();
    await vida.back();
    vida.inPlace(`${first}?rail=cite`);
    expect(vida.here()).toBe(false);
  });

  it('is theirs too where they put it in the place of the last reader’s, as the next document takes the place of the one before', async () => {
    await elisTab(first);
    const vida = await vidas();
    expect(vida.here()).toBe(false);
    vida.inPlace(second);
    expect(vida.here()).toBe(true);
    expect((await vidas()).here()).toBe(true);
  });

  it('is theirs who open the page at it, as by a link, though the app writes it anew before they are known', async () => {
    await elisTab(cuba);
    await vidas();
    goes();
    window.history.replaceState(null, '', second);
    const opened = await load();
    opened.inPlace(`${second}?rail=research`);
    opened.noteReader('vida');
    expect(opened.here()).toBe(true);
  });

  it('is theirs who first come to a tab that another left nothing in but its address, where they chose it on the page', async () => {
    const eli = await load();
    eli.noteReader('eli');
    const vida = await load();
    const found = vida.addressNow();
    // Before the server has said who she is.
    vida.to(second);
    vida.inPlace(`${second}?rail=cite`);
    vida.noteReader('vida');
    expect([vida.chose(found), vida.here()]).toEqual([false, true]);
    expect((await vidas()).here()).toBe(true);
  });

  it('is the last reader’s though the tab has been loaded again since with no one named, and keeps nothing of them once someone is', async () => {
    const eli = await load();
    eli.noteReader('eli');
    eli.to(cuba);
    // The server couldn't say who was there.
    await load();
    const vida = await load();
    expect(tab.getItem('frus.lastReader')).toBe('eli');
    vida.noteReader('vida');
    expect(vida.here()).toBe(false);
    expect(tab.getItem('frus.lastReader')).toBeNull();
  });

  it('has nothing the page did there by itself noted for whoever is there, asked for before they are named', async () => {
    const eli = await load();
    eli.noteReader('eli');
    const vida = await load();
    const { noteForReader } = await import('./userData');
    const asked = gate();
    const sent: string[] = [];
    vi.stubGlobal('fetch', async (path: string) => {
      if (path !== '/api/v1/me') sent.push(path);
      else await asked.opened;
      return new Response(JSON.stringify(path === '/api/v1/me' ? { ...me, userId: 'vida', auth: 'local' } : {}), { headers: { 'content-type': 'application/json' } });
    });
    const note = (address: string) => noteForReader(new QueryClient(), '/api/v1/me/history/documents', { volumeId: 'frus1961-63v06', documentId: 'd1' }, address);
    const noted = note(vida.addressNow());
    asked.open();
    expect([await noted, sent]).toEqual([null, []]);
    // What she goes on to is.
    vida.to(second);
    await note(vida.addressNow());
    expect(sent).toEqual(['/api/v1/me/history/documents']);
  });
});

describe('an address gone to on a page left before anyone was named on it', () => {
  /** The next page of a tab that Eli has read in, gone on from, or opened at an address by itself, and left. */
  async function left(how: 'gone on from' | 'gone on from once left' | 'opened by itself', whose = 'eli') {
    (await load()).noteReader(whose);
    if (how === 'opened by itself') {
      goes();
      window.history.replaceState(null, '', cuba);
    }
    const page = await load();
    if (how === 'gone on from') page.to(cuba);
    page.noteLeft();
    if (how === 'gone on from once left') page.to(cuba);
    return page;
  }

  it.each(['gone on from', 'gone on from once left', 'opened by itself'] as const)('isn’t the tab’s last reader’s, who may not have been there, however they come to it next: %s', async (how) => {
    await left(how);
    const next = await load();
    next.noteReader('eli');
    expect(next.here()).toBe(false);
    next.to(berlin);
    expect(next.here()).toBe(true);
  });

  it('is its last reader’s still where the tab had been at it before, the page having been loaded again there', async () => {
    const before = await load();
    before.noteReader('eli');
    before.to(cuba);
    (await load()).noteLeft();
    const next = await load();
    next.noteReader('eli');
    expect(next.here()).toBe(true);
  });

  it.each(['gone on from', 'opened by itself'] as const)('is theirs, whom the server was asked after before it was left, and names only then: %s', async (how) => {
    const page = await left(how);
    page.noteReader('eli', false);
    expect(page.here()).toBe(true);
    // So is that of someone else, who came to the tab.
    if (how === 'opened by itself') return;
    const other = await left(how, 'vida');
    other.noteReader('eli', false);
    expect(other.here()).toBe(true);
  });

  it('is nothing the tab keeps where no one has read in it, as where no one signs in', async () => {
    const page = await load();
    page.to(cuba);
    page.noteLeft();
    page.to(berlin);
    expect(tab).toHaveLength(0);
  });
});

describe('an address gone to on Eli’s page, which someone else may have been at', () => {
  it.each<[string, (page: Page) => void]>([
    ['he was named only then', (page) => {
      page.to(cuba);
      page.noteReader('eli');
      page.noteOthersMayHaveBeen();
    }],
    ['he was known to be there since', (page) => {
      page.noteReader('eli');
      page.to(cuba);
      page.noteWhoIsThere('eli');
      page.noteOthersMayHaveBeen();
    }],
    ['it is in his history already', (page) => {
      page.noteReader('eli');
      page.to(cuba);
      page.noteTaken(page.addressNow());
      page.noteOthersMayHaveBeen();
    }],
    ['it is in his history already, its panel opened since', (page) => {
      page.noteReader('eli');
      page.to(cuba);
      page.noteTaken(page.addressNow());
      page.inPlace(`${cuba}&panel=facets`);
      page.noteOthersMayHaveBeen();
    }],
    ['he has asked for what is there since', (page) => {
      page.noteReader('eli');
      page.to(cuba);
      page.noteOthersMayHaveBeen();
      page.chooseThisOne();
    }],
  ])('is his where %s', async (_when, does) => {
    const page = await load();
    does(page);
    expect(page.here()).toBe(true);
  });

  it('is his where the page was opened at it, though no one was signed in then', async () => {
    const page = await load();
    page.noteNoOne();
    page.noteReader('eli');
    expect(page.here()).toBe(true);
  });

  it.each<[string, (page: Page) => void]>([
    ['they may have been there since', (page) => {
      page.to(cuba);
      page.noteOthersMayHaveBeen();
    }],
    ['they may have been there since, its panel opened before', (page) => {
      page.to(cuba);
      page.inPlace(`${cuba}&panel=facets`);
      page.noteOthersMayHaveBeen();
    }],
    ['they may have been there since, its panel opened after', (page) => {
      page.to(cuba);
      page.noteOthersMayHaveBeen();
      page.inPlace(`${cuba}&panel=facets`);
    }],
    ['they were there', (page) => {
      page.noteWhoIsThere('vida');
      page.to(cuba);
      page.noteWhoIsThere('eli');
    }],
    ['no one was signed in', (page) => {
      page.noteNoOne();
      page.to(cuba);
      page.noteWhoIsThere('eli');
    }],
  ])('isn’t his where %s', async (_when, does) => {
    const page = await load();
    page.noteReader('eli');
    does(page);
    expect(page.here()).toBe(false);
    // Nor is it once the tab is loaded again.
    const again = await load();
    again.noteReader('eli');
    expect(again.here()).toBe(false);
  });

  it('isn’t his after another that isn’t either, and nor is that', async () => {
    const page = await load();
    page.noteReader('eli');
    for (const each of [cuba, berlin]) {
      page.to(each);
      page.noteOthersMayHaveBeen();
    }
    expect(page.here()).toBe(false);
    await page.back();
    expect(page.here()).toBe(false);
    await page.back();
    expect(page.here()).toBe(true);
  });

  it('isn’t theirs whose tab it has been since another’s, no more than in a tab that was always theirs', async () => {
    await elisTab(cuba);
    const vida = await vidas();
    vida.to(berlin);
    vida.noteOthersMayHaveBeen();
    expect(vida.here()).toBe(false);
    vida.to(second);
    expect(vida.here()).toBe(true);
  });

  it('isn’t theirs who are named on the page after it was gone to with no one signed in, whether that was said before or since', async () => {
    for (const before of [true, false]) {
      await elisTab(cuba);
      const page = await load();
      if (before) page.noteNoOne();
      page.to(berlin);
      if (!before) page.noteNoOne();
      page.noteReader('vida');
      expect(page.here()).toBe(false);
    }
  });

  // Behind a proxy, which answers in the server's place once no one is signed in.
  it.each<[string, boolean, (page: Page, unanswered: () => void) => void]>([
    ['is Eli’s still while he stays, whatever answers what he asked there', true, (_, unanswered) => unanswered()],
    ['isn’t his once the page is left and something else answers what was asked there', false, (page, unanswered) => {
      page.noteStayOver();
      unanswered();
    }],
    ['isn’t his though he is back and named by the time that it does', false, (page, unanswered) => {
      page.noteStayOver();
      page.noteStay();
      page.noteWhoIsThere('eli');
      unanswered();
    }],
    ['is his though something else answers, where the server has taken it for his history meanwhile', true, (page, unanswered) => {
      page.noteTaken(page.addressNow());
      page.noteStayOver();
      unanswered();
    }],
    ['is his once the page is left, where everything asked there was answered', true, (page) => {
      page.noteStayOver();
      page.noteStay();
      page.noteWhoIsThere('eli');
    }],
    ['isn’t his where the server says that no one is signed in, once the page is left', false, (page) => {
      page.noteStayOver();
      page.noteNoOne();
      page.noteWhoIsThere('eli');
    }],
  ])('%s', async (_what, his, does) => {
    const page = await load();
    page.noteAuth('header');
    page.noteReader('eli');
    page.to(cuba);
    does(page, page.noteAsked('/api/v1/search'));
    expect(page.here()).toBe(his);
  });

  it('isn’t theirs, with accounts, if anyone has signed in or out at the browser by the time that the page is left, though they are asked after no more on it', async () => {
    const { countSigning } = await import('./otherTabs');
    for (const counted of [false, true]) {
      const page = await load();
      page.noteAuth('local');
      page.noteReader('eli');
      page.to(cuba);
      if (counted) countSigning();
      page.noteStayOver();
      // As the tab says it to its next page.
      expect(page.here()).toBe(!counted);
      expect((await load()).here()).toBe(!counted);
      window.localStorage.clear();
    }
  });

  it('has nothing kept of it where there is none', async () => {
    const page = await load();
    page.noteReader('eli');
    page.noteOthersMayHaveBeen();
    page.noteWhoIsThere('vida');
    page.noteWhoIsThere('eli');
    expect(tab.getItem('frus.chosen')).toBeNull();
  });
});
