// A page of a browser that two people share (S39a's follow-up), against a model of it. Whose words the page shows, and as whom it
// sends what is made on it, turns on the order in which they sign in and out in another tab, which may tell this one, leave this one
// and come back to it, go from one of its addresses to another, or from it to another page and Back, and in which the network comes back
// and the server answers, late, out of turn or not at all. So this takes these in random orders, the same for a seed each time. Whatever
// the order, the page shows its reader no one else's words, nothing made on it, typed in a field that saves by itself, searched for or
// opened is taken as anyone else's, then or once the page is loaded again, though either may be at it while no one is signed in; it is loaded anew for no one but another, or for one who goes on from it, behind
// a proxy, once no one is; it goes to no other address under the line that says someone else is there; and Sign Out ends the session of
// whoever pressed it, or of whom the page beside it names, and no other. And once the server answers and the page is come back to, it says who is there as it is: its
// reader's list read again for its reader, the line for the other, and the sign-in page for no one. A seed that fails says what was
// done, to be made a test of its own in ReaderChanged.test.tsx. Where a proxy passes on nothing of whose page asks, what a page first
// reads at another address may be another's (INSTALL.md), so there no one goes to one.
import { act, cleanup, fireEvent, screen } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { chose } from '../api/addresses';
import { forgetTheReader, lastInTheTab, noOneReads, pageReader } from '../api/reader';
import { createTag } from '../api/userData';
import { copy } from '../copy';
import { resetSearchHistory } from '../search/searchHistory';
import { Channel, passes } from '../test/clock';
import { me } from '../test/notes';
import { preferences } from '../test/research';
import { coverage, ready, renderAt, sortChoices } from '../test/renderRoute';
import { countedElsewhere, pageGone, readerNamed } from '../test/sharedBrowser';
import { browser, unfinishedHere } from './leaving';

const sequences = 150;
const steps = 30;

type Person = 'Eli' | 'Vida';

/** Each has a project of the same id, so that a page at its address shows whichever it is asked for. */
const projectId = 'D0000000-0000-4000-8000-000000000000';
const projectAt = `/projects/${projectId}`;
const volumeAt = '/api/v1/volumes/frus1961-63v06/documents/';
const document_ = (documentId: string) => ({
  document: { documentId, volumeId: 'frus1961-63v06', documentNumber: documentId.slice(1), header: documentId, displayTitle: documentId, isEditorialNote: false, inIndex: true },
  canonicalURL: `https://history.state.gov/historicaldocuments/frus1961-63v06/${documentId}`,
  teiAvailable: true,
});
const results = { total: 30, countBasis: 'exact', limit: 20, offset: 0, retainedLimit: 7500, sort: 'relevance', sortChoices, coverage, items: [] };

beforeEach(() => {
  vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'Date'] });
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
  vi.spyOn(window, 'scrollTo').mockImplementation(() => {});
  vi.stubGlobal('BroadcastChannel', Channel);
});
afterEach(() => {
  vi.useRealTimers();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

/** Numbers from 0 to 1 in the same order each time for one seed (mulberry32). */
function numbers(seed: number): () => number {
  let state = seed;
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let mixed = Math.imul(state ^ (state >>> 15), state | 1);
    mixed ^= mixed + Math.imul(mixed ^ (mixed >>> 7), mixed | 61);
    return ((mixed ^ (mixed >>> 14)) >>> 0) / 2 ** 32;
  };
}

/** A server that both have an account on, or that a proxy signs them in to, which passes on nothing of whose page asks if `unheard`. */
interface How {
  auth: 'local' | 'header';
  unheard?: boolean;
}

/** What came of the sequences, so that a test knows that they came to something. */
const none = { notice: 0, signIn: 0, loadedAnew: 0, own: 0, refused: 0, taken: 0, unnamed: 0, told: 0, moved: 0, movedUnderIt: 0, movedFromNoOnes: 0, typed: 0, saved: 0, held: 0, searched: 0, opened: 0, notTheirs: 0, signedOut: 0, tookTheirPlace: 0, broughtBack: 0 };

/** One sequence, and what the page did in it that the model doesn't allow, if anything. */
async function play(seed: number, { auth, unheard = false }: How, came: typeof none): Promise<string | null> {
  const random = numbers(seed);
  const below = (count: number) => Math.floor(random() * count);
  const done: string[] = [];
  let wrong: string | null = null;
  const fault = (what: string) => void (wrong ??= `seed ${seed}: ${what}, after: ${done.join(', ')}`);
  // Half are at a browser whose sessions often end without a word, and whose server is slow and fails, while whoever is there writes.
  const uneasy = random() < 0.5;

  // The server, and whoever is signed in at the browser.
  let who: Person | null = 'Eli';
  /** Everyone who has been since the page was loaded, and whether no one has. */
  const been = new Set<Person>(['Eli']);
  let noOne = false;
  /** Who last pressed Sign Out on the page, and whether no one has signed in since. */
  let out: { by: Person; since: boolean } | null = null;
  /** Someone signs in, or whoever is signed in is no longer. */
  const signs = (person: Person | null) => {
    who = person;
    if (person === null) noOne = true;
    else {
      been.add(person);
      if (out) out.since = true;
    }
  };
  // Once no one is signed in the documents are anyone's to search, with accounts and behind some proxies, while others answer in the
  // server's place, with a page to sign in on.
  const answersItself = auth === 'header' && random() < 0.4;
  const open = !answersItself && (auth === 'local' || random() < 0.5);
  let works = true;
  /**
   * Whether the browser has brought the page back, which asks who is there until it is told, though it may be drawn meanwhile: whether
   * it `asks` still, what of that isn't answered, whether any was answered by nothing or a failure, and whether `noOne` was signed in.
   */
  let back = { asks: false, unanswered: 0, untold: false, noOne: false };
  const lists: Record<Person, string[]> = { Eli: ['Eli’s first'], Vida: ['Vida’s first'] };
  const questions: Record<Person, string> = { Eli: 'Eli’s question', Vida: 'Vida’s question' };
  const problem = (status: number, code: string) => new Response(JSON.stringify({ type: 'about:blank', title: 'Problem', status, detail: `${code}.`, instance: '/', code }), { status, headers: { 'content-type': 'application/problem+json' } });
  const json = (value: unknown) => new Response(JSON.stringify(value), { headers: { 'content-type': 'application/json' } });
  const user = (person: Person) => ({ ...me, userId: person.toLowerCase(), displayName: person, auth, roles: ['reader'], csrfToken: `token of ${person}` });
  /** Whoever made a tag, typed words or chose a search or a document, by its name. */
  const made: { by: Person | null; name: string }[] = [];
  /**
   * Each search and document that was gone to, with what names its address in the tab, and how many times the page had been left by then;
   * and whether nothing says that it wasn't its reader who went to it, where a proxy lets anyone read: the server gave it, as to anyone,
   * only once the page had been left, or it was asked for no more. Which is left so (SPEC).
   */
  const gone: { by: Person; name: string; key: string | undefined; stay: number; unsaid: boolean }[] = [];
  let leavings = 0;
  /** Notes that the server took `name` as whoever's is signed in, who must have made it. */
  const takes = (name: string, person: Person) => {
    const { by } = made.find((each) => each.name === name)!;
    if (by !== person && gone.some((each) => each.name === name && each.unsaid)) return;
    if (by !== person || pageReader() !== person.toLowerCase()) fault(`${name}, made by ${by} on ${pageReader()}’s page, was taken as ${person}’s`);
  };
  function serve(path: string, init?: RequestInit): Response {
    const method = init?.method ?? 'GET';
    if (path === '/readyz') return json(ready);
    if (who === null && back.asks) back.noOne = true;
    if (who === null && answersItself) return new Response('<h1>Sign in</h1>', { status: [200, 401, 403][below(3)]!, headers: { 'content-type': 'text/html' } });
    const named = readerNamed(init);
    if (method === 'POST' && path === '/api/v1/auth/sign-out') {
      if (who !== null && named !== null && named !== who.toLowerCase()) return problem(403, 'READER_CHANGED');
      if (who !== null && who !== out!.by && who.toLowerCase() !== pageReader()) fault(`${out!.by} pressed Sign Out, and ${who} is signed out`);
      signs(null);
      came.signedOut += 1;
      return new Response(null, { status: 204 });
    }
    if (method === 'POST' && path === '/api/v1/auth/sign-in') {
      const { name } = JSON.parse(String(init!.body)) as { name: Person };
      signs(name);
      return json(user(name));
    }
    if (!works) return problem(random() < 0.5 ? 503 : 500, 'USER_DATA_UNAVAILABLE');
    if (path === '/api/v1/auth/session') return json({ auth, signedIn: auth === 'header' || who !== null });
    const documentId = path.startsWith(volumeAt) ? path.slice(volumeAt.length) : null;
    if (documentId !== null && (who !== null || open)) return /^d\d+$/.test(documentId) ? json(document_(documentId)) : problem(404, 'NOT_FOUND');
    if (who === null) return open && path === '/api/v1/search' ? json(results) : problem(403, 'NOT_SIGNED_IN');
    if (!unheard && named !== null && named !== who.toLowerCase()) return problem(403, 'READER_CHANGED');
    if (method !== 'GET' && new Headers(init?.headers).get('X-CSRF-Token') !== `token of ${who}`) return problem(403, 'CSRF_TOKEN_INVALID');
    if (path === '/api/v1/me') return json(user(who));
    if (path === '/api/v1/me/spaces') return json({ spaces: [] });
    const project = { id: projectId, name: `${who}’s project`, researchQuestion: questions[who], tally: '1 note' };
    if (path === '/api/v1/me/projects') return json({ total: 1, items: [project] });
    if (path === `/api/v1/me/projects/${projectId}/home`) {
      const counts = { collections: 0, notes: 1, documentsVisited: 0, searches: 0 };
      return json({ project, isActive: false, counts, coverage: [], hasTags: false, focusTags: [], leads: [], recentVisits: [], recentNotes: [], recentSearches: [], isEmpty: false });
    }
    if (path === `/api/v1/me/projects/${projectId}` && method === 'PATCH') {
      const { researchQuestion } = JSON.parse(String(init!.body)) as { researchQuestion: string };
      takes(researchQuestion, who);
      questions[who] = researchQuestion;
      came.saved += 1;
      return json({ ...project, researchQuestion });
    }
    if (path === '/api/v1/search') return json(results);
    if (path === '/api/v1/me/history/searches' && method === 'POST') {
      const { search } = JSON.parse(String(init!.body)) as { search: string };
      takes(new URLSearchParams(search).get('keywords')!, who);
      came.searched += 1;
      return json({ outcome: 'inserted', anchor: { entryId: search, queryText: search } });
    }
    if (path === '/api/v1/me/history/documents' && method === 'POST') {
      const { documentId } = JSON.parse(String(init!.body)) as { documentId: string };
      takes(documentId, who);
      came.opened += 1;
      return json({ outcome: 'inserted', anchor: { entryId: documentId } });
    }
    if (path === '/api/v1/me/preferences') return json(preferences);
    if (path === '/api/v1/me/tags' && method === 'POST') {
      const { name } = JSON.parse(String(init!.body)) as { name: string };
      takes(name, who);
      lists[who].push(`${who}’s ${name}`);
      came.taken += 1;
      return json({ id: `${who}-${name}`, name: `${who}’s ${name}` });
    }
    if (path === '/api/v1/me/tags') return json({ total: lists[who].length, items: lists[who].map((name) => ({ id: name, name })) });
    return problem(404, 'NOT_FOUND');
  }

  /** The answers on their way: each is what the server had to say as it was asked, whenever it comes. */
  const coming: { what: string; comes: (lost: boolean) => void }[] = [];
  vi.stubGlobal('fetch', (input: string, init?: RequestInit) => {
    const { pathname: path, searchParams } = new URL(input, 'http://localhost');
    const answer = serve(path, init);
    const asksWho = back.asks && ['/api/v1/auth/session', '/api/v1/me'].includes(path) ? back : null;
    if (asksWho) asksWho.unanswered += 1;
    const at = gone.find(({ name }) => (path === '/api/v1/search' ? searchParams.get('keywords') === name : path === `${volumeAt}${name}`));
    let over = false;
    return new Promise<Response>((give, refuse) => {
      const comes = (lost: boolean) => {
        if (over) return;
        over = true;
        if (at && auth === 'header' && !lost && answer.ok && answer.headers.get('content-type') === 'application/json') at.unsaid ||= leavings > at.stay;
        if (asksWho) Object.assign(asksWho, { unanswered: asksWho.unanswered - 1, untold: asksWho.untold || lost || answer.status >= 500 });
        if (lost) refuse(new TypeError('Failed to fetch'));
        else give(answer);
      };
      init?.signal?.addEventListener('abort', () => {
        if (over) return;
        over = true;
        if (at && auth === 'header') at.unsaid = true;
        if (asksWho) asksWho.unanswered -= 1;
        refuse(new DOMException('Aborted.', 'AbortError'));
      });
      // What was made is read again as it is taken, and where a proxy says nothing of whose page asks, by whoever is there by then.
      if (random() < (uneasy ? 0.35 : 0.6) || (unheard && (init?.method ?? 'GET') !== 'GET')) comes(false);
      else coming.push({ what: `${init?.method ?? 'GET'} ${path}`, comes });
    });
  });

  // The tab, and whoever is at its keyboard, who can leave it: whoever is signed in, or either of them while no one is.
  let at: Person = 'Eli';
  const either = (): Person => (random() < 0.5 ? 'Eli' : 'Vida');
  let away: 'no' | 'window' | 'tab' = 'no';
  const hidden = vi.spyOn(document, 'visibilityState', 'get').mockImplementation(() => (away === 'tab' ? 'hidden' : 'visible'));
  const focused = vi.spyOn(document, 'hasFocus').mockImplementation(() => away === 'no');
  const tell = (what: EventTarget, type: string) => act(() => void what.dispatchEvent(new Event(type, { bubbles: true })));
  const field = () => screen.queryByRole<HTMLTextAreaElement>('textbox', { name: copy.projects.questionField });
  function leave(how: 'window' | 'tab') {
    done.push(`leaves the ${how}`);
    leavings += 1;
    away = how;
    if (field() && document.activeElement === field()) fireEvent.blur(field()!);
    if (how === 'tab') tell(document, 'visibilitychange');
    // A tab left from a frame of its own tells of nothing else.
    if (how === 'window' || random() < 0.7) tell(window, 'blur');
  }
  function comeBack() {
    const from = away;
    at = who ?? either();
    done.push(`${at} comes back to the ${from}`);
    away = 'no';
    if (from === 'tab') tell(document, 'visibilitychange');
    if (from === 'window' || random() < 0.7) tell(window, 'focus');
  }

  const { client, router } = renderAt(random() < (uneasy ? 0.95 : 0.6) ? projectAt : '/settings/tags', { askSession: true });
  const elsewhere = new Channel('frus.reader');
  const atTheList = () => router.history.location.pathname === '/settings/tags';
  const goTo = (address: string) => act(() => router.history.push(address));
  const drawn = () => !document.documentElement.classList.contains('undrawn');
  const words = () => [document.body.textContent, ...[...document.querySelectorAll('textarea')].map((each) => each.value)].join(' ');
  const notice = () => screen.queryByText(copy.whosePage.changed('Eli')) !== null || screen.queryByText(copy.whosePage.changed('Vida')) !== null;
  const signInPage = () => screen.queryByRole('heading', { level: 1, name: copy.signIn.title }) !== null;
  const loadedAnew = () => vi.mocked(browser.reload).mock.calls.length > 0;
  const signedOut = { here: false };
  let dialog: HTMLElement | null = null;
  const close = () => {
    dialog?.remove();
    dialog = null;
  };
  /** Whether the page was left with no one known to be reading it: then it is no one's, whoever is named. */
  let leftUnnamed = false;
  /** Whose the tab is, by their id, once a later page in it has been another's, and whether anyone signed in or out while that was in it: until this one is shown again. */
  let tabOf: string | null = null;
  let signedWhileGone = false;

  function look() {
    if (loadedAnew()) {
      if (drawn()) fault('it is loaded anew, and drawn still');
      const reader = pageReader();
      const alone = [...been].every((each) => each.toLowerCase() === reader) && !(auth === 'header' && noOne) && !signedWhileGone && !back.noOne;
      if (!signedOut.here && !leftUnnamed && reader !== null && alone) fault('it is loaded anew, with no one there but its reader');
      return;
    }
    if (drawn()) {
      [tabOf, signedWhileGone] = [null, false];
      if (back.unanswered === 0 && !back.untold) back.asks = back.noOne = false;
    }
    const reader = pageReader();
    if (reader === null) return;
    if (drawn() && !signInPage() && lastInTheTab() !== reader) fault(`it is ${reader}’s page, in a tab that is ${lastInTheTab()}’s`);
    const someone: Person = reader === 'eli' ? 'Vida' : 'Eli';
    if (words().includes(`${someone}’s `) || words().includes(copy.app.signedInAs(someone))) fault(`${reader}’s page has ${someone}’s words`);
  }

  let changes = 0;
  const acts: [weight: number, act: () => void | Promise<void>][] = [
    // Elsewhere in the browser.
    [14, () => {
      if (away === 'no') return leave(random() < 0.5 ? 'window' : 'tab');
      const person = random() < 0.35 ? null : either();
      signs(person);
      // Whoever signs in with an account does so on one of the app's own pages, which says so; a session may end without a word.
      const tells = random() < 0.5 || (auth === 'local' && person !== null);
      done.push(`${person ? `${person} signs in elsewhere` : 'they sign out elsewhere'}${tells ? ', which tells the page' : ''}`);
      if (!tells) return;
      if (auth === 'local') countedElsewhere();
      elsewhere.postMessage(person?.toLowerCase() ?? null);
      came.told += 1;
    }],
    // At the page, once a session has ended there, which nothing may have said, someone takes another's place; but not before the
    // server has first said whose it is, which was asked for whoever opened it.
    [uneasy ? 14 : 3, () => {
      if (away !== 'no' || pageReader() === null) return;
      if (who !== null) {
        if (random() < (uneasy ? 0.3 : 0.5)) return;
        done.push(`${who}’s session ends`);
        signs(null);
      }
      at = at === 'Eli' ? 'Vida' : 'Eli';
      done.push(`${at} takes their place`);
      came.tookTheirPlace += 1;
    }],
    [14, () => (away === 'no' ? leave(random() < 0.5 ? 'window' : 'tab') : comeBack())],
    // To another page in the tab, for as long as which the browser keeps this one whole, and Back. No time passes on it meanwhile.
    [3, async () => {
      if (away !== 'no' || pageReader() === null || signInPage()) return;
      const turns = (type: 'pagehide' | 'pageshow') => act(async () => void window.dispatchEvent(Object.assign(new Event(type), { persisted: true })));
      done.push(`${at} goes to another page`);
      leavings += 1;
      await turns('pagehide');
      signedWhileGone = false;
      for (let times = below(3); times > 0; times -= 1) {
        const person = random() < 0.35 ? null : either();
        signs(person);
        done.push(person ? `${person} signs in` : 'they sign out');
        if (auth === 'header' || (person === null && random() < 0.5)) continue;
        countedElsewhere();
        signedWhileGone = true;
      }
      // Which is theirs who are signed in as it opens, with the tab, if it is told in time.
      if (who !== null && random() < 0.5 && who.toLowerCase() !== pageReader()) {
        tabOf = who.toLowerCase();
        window.sessionStorage.clear();
        window.sessionStorage.setItem('frus.reader', tabOf);
        window.sessionStorage.setItem('frus.chosen', '[]');
        done.push(`the tab is ${who}’s`);
      }
      at = who ?? either();
      done.push(`${at} goes back to it`);
      back = { asks: true, unanswered: 0, untold: false, noOne: false };
      await turns('pageshow');
      came.broughtBack += 1;
    }],
    // On the page.
    [12, () => {
      if (away !== 'no' || signInPage() || !drawn()) return;
      const name = `tag ${(changes += 1)}`;
      done.push(`${at} makes ${name}`);
      made.push({ by: at, name });
      void createTag(client, name).then(() => {}, () => void (came.refused += 1));
    }],
    [uneasy ? 30 : 18, () => {
      if (away !== 'no' || signInPage() || !drawn() || !field()) return;
      act(() => field()!.focus());
      if (field()!.readOnly) return void (came.held += 1);
      const name = `words ${(changes += 1)}`;
      done.push(`${at} types ${name}`);
      made.push({ by: at, name });
      fireEvent.change(field()!, { target: { value: name } });
      came.typed += 1;
    }],
    [uneasy ? 16 : 6, () => {
      if (away !== 'no' || !field() || !drawn()) return;
      done.push(`${at} leaves the field`);
      act(() => field()!.focus());
      fireEvent.blur(field()!);
    }],
    [12, () => {
      if (away !== 'no' || signInPage() || !drawn() || dialog || unheard) return;
      const [under, noOnes] = [notice(), pageReader() !== null && noOneReads()];
      const [from, way] = [router.history.location, below(6)];
      const name = way === 5 ? `d${(changes += 1)}` : `words ${(changes += 1)}`;
      const to = way === 0 ? 'back' : way === 1 ? `/search?keywords=${name.replace(' ', '+')}` : way === 5 ? `/doc/frus1961-63v06/${name}` : way === 2 ? projectAt : atTheList() ? '/lookup' : '/settings/tags';
      done.push(`${at} goes ${to === 'back' ? to : `to ${to}`}`);
      const went = { by: at, name, key: undefined as string | undefined, stay: leavings, unsaid: false };
      if (way === 1 || way === 5) {
        made.push({ by: at, name });
        gone.push(went);
      }
      if (to === 'back') act(() => router.history.back());
      else goTo(to);
      if (router.history.location.state.__TSR_key === from.state.__TSR_key) return;
      went.key = router.history.location.state.__TSR_key;
      came[under ? 'movedUnderIt' : noOnes ? 'movedFromNoOnes' : 'moved'] += 1;
      if (under && !loadedAnew()) fault('it goes to another address with someone else there');
    }],
    [5, () => {
      if (away !== 'no') return;
      done.push(dialog ? 'closes a dialog' : 'opens a dialog');
      if (dialog) return close();
      dialog = document.body.appendChild(document.createElement('dialog'));
      dialog.setAttribute('open', '');
    }],
    [9, () => {
      const button = screen.queryByRole('button', { name: copy.signIn.submit });
      if (away !== 'no' || !button || !drawn()) return;
      const person: Person = random() < 0.6 ? 'Eli' : 'Vida';
      done.push(`${person} signs in on the page`);
      at = person;
      fireEvent.change(screen.getByLabelText(copy.signIn.name), { target: { value: person } });
      fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
      fireEvent.click(button);
    }],
    [2, () => {
      const button = screen.queryByRole('button', { name: copy.app.signOut });
      if (away !== 'no' || !button || !drawn() || dialog) return;
      done.push(`${at} signs out on the page`);
      signedOut.here = true;
      out = { by: at, since: false };
      fireEvent.click(button);
    }],
    // The server and the network.
    [uneasy ? 10 : 5, () => {
      works = !works;
      done.push(works ? 'the server answers' : 'the server fails');
    }],
    [4, () => {
      done.push('the network comes back');
      tell(window, 'offline');
      tell(window, 'online');
    }],
    [22, () => {
      if (coming.length === 0) return;
      const [one] = coming.splice(below(coming.length), 1);
      const lost = random() < 0.12;
      done.push(`${one!.what} ${lost ? 'is lost' : 'comes'}`);
      one!.comes(lost);
    }],
    [7, async () => {
      done.push('ten minutes');
      await passes(600_000);
    }],
  ];

  // It is drawn before anyone leaves it. Now and then they go before it has all it asks for first, which only the server can refuse
  // for whoever is there by then.
  await passes(50);
  if (unheard || random() < 0.7) {
    for (let round = 0; round < 5; round += 1) {
      for (const { comes } of coming.splice(0)) comes(false);
      await passes(100);
    }
  }
  for (let step = 0; step < steps && !loadedAnew() && wrong === null; step += 1) {
    if (pageReader() === null && away !== 'no') leftUnnamed = true;
    let turn = below(acts.reduce((sum, [weight]) => sum + weight, 0));
    await acts.find(([weight]) => (turn -= weight) < 0)![1]();
    await passes([0, 20, 120, 1500][below(4)]!);
    look();
  }
  if (leftUnnamed) came.unnamed += 1;

  // The server answers everything, and the page is come back to once what it had read is out of date.
  const settle = async () => {
    for (let round = 0; round < 8; round += 1) {
      for (const { comes } of coming.splice(0)) comes(false);
      await passes(400);
      look();
    }
  };
  works = true;
  close();
  if (!loadedAnew() && wrong === null) {
    if (away !== 'no') comeBack();
    await settle();
    await passes(600_000);
    if (!loadedAnew()) {
      leave('tab');
      if (pageReader() === null) leftUnnamed = true;
      await passes(100);
      comeBack();
      await settle();
      if (!loadedAnew() && !atTheList() && !notice() && !signInPage()) {
        goTo('/settings/tags');
        await settle();
      }
    }
  }
  // It goes, as one that is loaded anew does, with what it says as it does, as that they have signed out.
  if (loadedAnew()) window.dispatchEvent(new Event('pagehide'));
  const now = who as Person | null;
  const pressed = out as { by: Person; since: boolean } | null;
  if (pressed && !pressed.since && now !== null) fault(`${pressed.by} pressed Sign Out, and ${now} is signed in`);
  // Nor is what someone else went to there the tab's reader's, were the page to be loaded again at it, or gone back to.
  const tabs = lastInTheTab();
  for (const { by, name, key, unsaid } of gone) {
    if (tabs === null || key === undefined || by.toLowerCase() === tabs) continue;
    if (!chose(key)) came.notTheirs += 1;
    else if (!unsaid) fault(`${name}, which ${by} went to on ${pageReader()}’s page, is ${tabs}’s in the tab`);
  }
  if (loadedAnew()) came.loadedAnew += 1;
  else if (wrong === null) {
    const reader = pageReader();
    if (now === null) {
      // What its reader was in the middle of stays for them, as words that couldn't be saved.
      if (auth === 'local' && !signInPage() && !unfinishedHere()) fault('no one is signed in, and it has no sign-in page');
      if (signInPage()) came.signIn += 1;
    } else if (reader === now.toLowerCase()) {
      if (notice() || signInPage()) fault(`${now} is back, and it says otherwise`);
      const missing = lists[now].filter((name) => !words().includes(name));
      if (missing.length > 0) fault(`${now} is back, and it lacks ${missing.join()}`);
      came.own += 1;
    } else if (reader === null && signInPage()) {
      // One that was no one's asks nothing of its own accord: whoever is there signs in on it, or loads it.
      came.signIn += 1;
    } else {
      if (!notice()) fault(`${now} is there, on ${reader ?? 'no one'}’s page, which doesn’t say so`);
      came.notice += 1;
    }
  }

  if (loadedAnew()) {
    // But for the router's own list of how far each address was scrolled, which is of no one.
    const kept = Object.keys(window.sessionStorage).filter((key) => key.startsWith('frus.') && !['frus.loadedAnew', 'frus.chosen'].includes(key));
    // What it keeps for the page's own reader, or for whoever has had the tab since, says that it is theirs.
    const mark = window.sessionStorage.getItem('frus.reader');
    const theirs = tabOf === null ? mark === pageReader() && (signedWhileGone || (auth === 'header' && noOne)) : mark === tabOf;
    if (kept.length > 0 && !theirs) fault(`the tab keeps ${kept.join()} for the next page`);
  }
  hidden.mockRestore();
  focused.mockRestore();
  elsewhere.close();
  close();
  cleanup();
  pageGone();
  vi.mocked(browser.reload).mockClear();
  // What is still asked after is answered, and nothing of this page goes on into the next.
  for (let round = 0; round < 5; round += 1) {
    for (const { comes } of coming.splice(0)) comes(false);
    await vi.advanceTimersByTimeAsync(3_000);
  }
  forgetTheReader();
  resetSearchHistory();
  window.sessionStorage.clear();
  return wrong;
}

describe.each<[string, How]>([
  ['with accounts', { auth: 'local' }],
  ['through a proxy', { auth: 'header' }],
  ['through a proxy that passes on nothing of whose page asks', { auth: 'header', unheard: true }],
])('two people at one browser, who sign in %s', (_how, how) => {
  it('each see their own alone on the page, whatever comes when', { timeout: 120_000 }, async () => {
    const came = { ...none };
    for (let seed = 1; seed <= sequences; seed += 1) expect(await play(seed, how, came)).toBeNull();
    // Each thing that can come of it did.
    for (const [what, times] of Object.entries(came)) {
      if (['signIn', 'signedOut'].includes(what) && how.auth === 'header') continue;
      if (['loadedAnew', 'unnamed', 'moved', 'movedUnderIt', 'movedFromNoOnes', 'searched', 'opened', 'notTheirs'].includes(what) && how.unheard) continue;
      expect(times, what).toBeGreaterThan(0);
    }
  });
});
