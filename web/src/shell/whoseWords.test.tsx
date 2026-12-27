// The words in a field that saves by itself, which may be someone else's by the time they would be saved (S39a's follow-up;
// shell/whoseWords.ts): typed on another's page before it was told of them, while the server was out of reach, or with no one signed
// in. Once its reader is back, nothing sends them but whoever is there, by a key in the field, by Enter or by a button, and the page
// says that they aren't saved. Each field that saves by itself is here.
import type { Editor } from '@tiptap/core';
import { act, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { useState } from 'react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { getFile } from '../api/client';
import { noteOthersMayHaveBeen, noteReader } from '../api/reader';
import type { ProjectHome } from '../api/research';
import { copy } from '../copy';
import { said } from '../test/access';
import { ownClock, passes, theirClock } from '../test/clock';
import { gate } from '../test/held';
import { preferences } from '../test/research';
import { type Answer, renderAt } from '../test/renderRoute';
import { countedElsewhere, eli, failures, pageGone, sharedBrowser, vida } from '../test/sharedBrowser';
import { browser } from './leaving';
import { wordsLeft } from './unsaved';
import { useSavedText } from './useSaver';
import { doneWith } from './whoseWords';

const id = 'D0000000-0000-4000-8000-000000000000';
const project = { id, name: 'Quarantine', researchQuestion: 'Who proposed it?', tally: '1 note' };
const home: ProjectHome = {
  project,
  isActive: false,
  counts: { collections: 0, notes: 1, documentsVisited: 0, searches: 0 },
  coverage: [],
  hasTags: false,
  focusTags: [],
  leads: [],
  recentVisits: [],
  recentNotes: [],
  recentSearches: [],
  isEmpty: false,
};
const visit = {
  id,
  name: 'Berlin',
  displayName: 'Berlin',
  inquiryText: 'What did Khrushchev want?',
  projectIds: [],
  deliverables: { includeLinks: true, includeTargets: true, includeInquiry: true, includeCitationCrib: false },
  tiers: [],
  documentCount: 1,
  indexedDocumentCount: 1,
  served: true,
  summary: '1 target across 1 repository.',
  sections: [],
  storedTargets: [],
  documents: [{ key: 'frus1961-63v06/d10', volumeId: 'frus1961-63v06', documentId: 'd10', label: 'Document 10', includeSource: true, includeExternalRefs: false }],
  sparsity: null,
};
const packet = {
  text: '# Archives Visit packet: Berlin',
  day: '2026-11-25',
  repository: null,
  repositories: ['National Archives at College Park'],
  drafts: [],
  topic: visit.inquiryText,
  topicPlaceholder: '[Describe your research topic in one or two sentences.]',
  deliverables: visit.deliverables,
  title: 'Berlin',
  fileName: 'Berlin.pdf',
  textFileName: 'Berlin.txt',
};
const scope = { id, name: 'Berlin', volumeIds: [], cataloguedCount: 0 };
const collection = {
  ...{ id, name: 'Berlin', listName: 'Berlin', note: 'As it was saved.', introductionFormattingKept: false, includeColophon: false },
  ...{ includeProjectProvenance: false, includeMethodAppendix: false, projectIds: [], takesHandAddedEntries: true, defaultBodyDepth: 'full' },
  ...{ includeFootnotes: true, includeSourceNote: false, tocStyle: 'citation', applyHighlights: false, includeNotes: true, includeWordCloud: false },
  ...{ defaultIncludeHeadnote: false, summariesAvailable: false, bodyDepths: ['full', 'index'], bodyDepthsWithoutText: ['summaryOnly', 'index'] },
  ...{ savedTemplates: [], documentsSummary: 'Like Full text as printed', opening: 'citation', defaultIncludeRelatedDocuments: false },
  ...{ citationStyle: 'historyAtState', pageNumbersInWord: false, apparatusSummary: 'Contents by citation', apparatusBlocks: [], blockCoverage: [] },
  ...{ wantsNoteOnTheText: false, apparatusSuggestions: [], wording: [], presets: [{ id: 'fullTextAsPrinted', active: true }], prompts: [] },
  ...{ ownSettings: [], documentCount: 0, volumesNotHeld: [], entries: [] },
};

interface Field {
  address: string;
  /** The dialog it is in, by its name and the button's that opens it. */
  sheet?: [button: string, name: string];
  label: string;
  path: string;
  record: object;
  /** The member of the record its words are saved in. */
  as: string;
  /** Whether it saves a moment after the typing stops, or only as it is left. */
  pauses: boolean;
}
const fields: [string, Field][] = [
  ['a visit’s name', { address: `/visits/${id}`, label: copy.visits.nameA11y, path: `/api/v1/me/visits/${id}`, record: visit, as: 'name', pauses: false }],
  ['a scope’s name', { address: `/browse/scopes/${id}/edit`, label: copy.scopes.nameHeader, path: `/api/v1/me/volume-scopes/${id}`, record: scope, as: 'name', pauses: false }],
  ['a project’s question', { address: `/projects/${id}`, label: copy.projects.questionField, path: `/api/v1/me/projects/${id}`, record: project, as: 'researchQuestion', pauses: true }],
  [
    'a collection’s note',
    { address: `/collections/${id}`, sheet: ['Collection settings', 'Collection settings'], label: copy.collectionSettings.noteLabel, path: `/api/v1/me/collections/${id}`, record: collection, as: 'note', pauses: true },
  ],
  [
    'a packet’s topic',
    { address: `/visits/${id}`, sheet: ['Export packet', 'Archives Visit'], label: 'Inquiry topic sentence', path: `/api/v1/me/visits/${id}`, record: visit, as: 'inquiryText', pauses: true },
  ],
];
const byName = new Map(fields);
/** Those that stand on the page itself. */
const onThePage = fields.filter(([, { sheet }]) => !sheet);
const ways = [
  ['with an account', { auth: 'local' }],
  ['through a proxy', { auth: 'header' }],
] as const;

const settle = (time = 80) => passes(time);
/** Longer than any field waits after the typing stops, in milliseconds. */
const pause = 700;
const comesBack = async () => {
  act(() => void window.dispatchEvent(new Event('focus')));
  await settle(200);
};
const goesAway = async () => {
  const focused = vi.spyOn(document, 'hasFocus').mockReturnValue(false);
  act(() => void window.dispatchEvent(new Event('blur')));
  await settle();
  focused.mockRestore();
};
const notice = () => screen.queryByText(copy.whosePage.changed('Eli'));
const signInPage = () => screen.queryByRole('heading', { level: 1, name: copy.signIn.title });
/** That the field says the words in it aren't saved, by themselves or after a refusal's. */
const fieldSays = () => screen.queryAllByRole('alert').some((alert) => alert.textContent?.endsWith(copy.whosePage.keptTyped));
/** And that the page hasn't said it of a field that has gone. */
const saysKept = () => !said().includes(copy.whosePage.goneTyped) && fieldSays();

/** Eli's page with the field on it, and what the server took of its words, by whose it was. */
async function opened({ address, sheet, label, path, record, as, pauses }: Field, how: { auth: 'local' | 'header' }) {
  const taken: string[] = [];
  const answers: Record<string, Answer> = {
    '/api/v1/me/preferences': preferences,
    '/api/v1/me/tags': { total: 0, items: [] },
    '/api/v1/me/projects': { total: 1, items: [project] },
    [`/api/v1/me/projects/${id}/home`]: home,
    '/api/v1/me/visits': { total: 1, items: [visit] },
    '/api/v1/pdf': { available: false },
    '/api/v1/me/volume-scopes': { total: 1, items: [scope] },
    '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage: { indexed: 0, total: 0 } },
    [path]: record,
    [`/api/v1/me/visits/${id}/packet`]: packet,
    [`PATCH ${path}`]: (_: URL, init?: RequestInit) => {
      const body = JSON.parse(String(init!.body)) as Record<string, string>;
      taken.push(`${server.at.who!.userId}: ${body[as]}`);
      return { ...record, ...body };
    },
  };
  const server = sharedBrowser(answers, how);
  const { router } = renderAt(address, { askSession: true });
  await screen.findByText(copy.app.signedInAs('Eli'));
  if (sheet) fireEvent.click(await screen.findByRole('button', { name: sheet[0] }));
  const dialog = sheet ? await screen.findByRole('dialog', { name: sheet[1] }) : null;
  const field = await within(dialog ?? document.body).findByRole<HTMLInputElement | HTMLTextAreaElement>('textbox', { name: label });
  await settle();
  const types = (words: string) => {
    act(() => field.focus());
    fireEvent.change(field, { target: { value: words } });
  };
  /** Types `words`, and stops for as long as the field waits, or leaves it if it waits for that. */
  const typed = async (words: string) => {
    types(words);
    await settle(pause);
    if (!pauses) leaves();
  };
  const leaves = () => {
    act(() => field.focus());
    fireEvent.blur(field);
  };
  /** The changes the page has sent, taken or not, and how many. */
  const changes = () => server.fetch.mock.calls.map(([, init]) => init ?? {}).filter(({ method }) => method === 'PATCH');
  const sent = () => changes().length;
  return { ...server, router, field, dialog, types, typed, leaves, taken, changes, sent };
}

let other: BroadcastChannel;
beforeEach(() => {
  window.sessionStorage.clear();
  vi.spyOn(browser, 'reload').mockImplementation(() => {});
  ownClock();
  other = new BroadcastChannel('frus.reader');
});
afterEach(() => {
  other.close();
  pageGone();
  theirClock();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

/** Whether `dialog` stands open. */
const sheetOpen = (dialog: HTMLElement) => dialog.isConnected && dialog.hasAttribute('open');
const escape = (dialog: HTMLElement) => act(() => void fireEvent(dialog, new Event('cancel', { cancelable: true })));

describe.each(ways)('words that someone else has typed on Eli’s page, where people sign in %s', (_how, how) => {
  it.each(fields)('are not saved as his in %s, refused before the page was told of her, though he leaves the field once he is back, until he types there', async (_what, each) => {
    const { at, typed, leaves, taken, sent } = await opened(each, how);
    at.who = vida;
    await typed('Vida’s words');
    await waitFor(() => expect(notice()).not.toBeNull());
    expect([taken, sent()]).toEqual([[], 1]);
    at.who = eli;
    await comesBack();
    expect(notice()).toBeNull();
    leaves();
    await settle();
    expect([taken, sent()]).toEqual([[], 1]);
    expect(saysKept()).toBe(true);
    await typed('Eli’s own');
    await waitFor(() => expect(taken).toEqual(['eli: Eli’s own']));
  });

  it.each(onThePage)('are not saved as his in %s, typed while the server was out of reach for as long as they were there, so that it never said so', async (_what, each) => {
    // Named in another tab each, or, at a proxy, for something else, so that no tab says so.
    for (const told of how.auth === 'local' ? [true] : [true, false]) {
      const { at, fetch, typed, leaves, taken } = await opened(each, how);
      await goesAway();
      at.who = vida;
      if (told) other.postMessage('vida');
      vi.stubGlobal('fetch', () => Promise.reject(new TypeError('Failed to fetch')));
      await comesBack();
      await typed('Vida’s words');
      await settle();
      await goesAway();
      expect(notice()).toBeNull();
      at.who = eli;
      if (told) other.postMessage('eli');
      vi.stubGlobal('fetch', fetch);
      await comesBack();
      leaves();
      await settle();
      expect(taken).toEqual([]);
      expect(saysKept()).toBe(true);
      await typed('Eli’s own');
      await waitFor(() => expect(taken).toEqual(['eli: Eli’s own']));
      pageGone();
    }
  });
});

describe.each(ways)('words that someone else has typed on Eli’s page, whose session had ended without a word while it was open, where people sign in %s', (_how, how) => {
  // A collection's note goes with its sheet, as the collection can't be read again.
  const stay = fields.filter(([what]) => what !== 'a collection’s note');
  it.each(stay.flatMap(([what, each]) => failures.map(([fails, answers]) => ({ what, each, fails, answers }))))('are not saved as his in $what, until he types there, where $fails', async ({ each, answers }) => {
    const { at, typed, leaves, field, dialog, taken, fetch } = await opened(each, how);
    at.who = null;
    vi.stubGlobal('fetch', async () => answers());
    await typed('Hers.');
    await settle();
    // They aren't saved, which the page says as the server does, or what answers in its place.
    expect(screen.queryAllByRole('alert')).not.toHaveLength(0);
    await goesAway();
    at.who = eli;
    if (how.auth === 'local') countedElsewhere();
    vi.stubGlobal('fetch', fetch);
    await comesBack();
    // Which sends whatever waits, as leaving the field does, and Escape in a sheet, which closes one that says already that they aren't saved.
    await goesAway();
    await comesBack();
    leaves();
    if (dialog && !saysKept()) await escape(dialog);
    await settle();
    expect(field.value).toBe('Hers.');
    expect(taken).toEqual([]);
    expect(saysKept()).toBe(true);
    await typed('His.');
    await waitFor(() => expect(taken).toEqual(['eli: His.']));
  });

  it.each(stay.flatMap(([what, each]) => [5, 900].map((after) => ({ what, each, after }))))('are not saved as his in $what, sent only as they go to another window, and answered by something else $after ms later', async ({ each, after }) => {
    const { at, types, leaves, field, dialog, taken, fetch } = await opened(each, how);
    // The server fails, or the proxy has them sign in on a page of its own.
    const [, answers] = failures[how.auth === 'local' ? 0 : 3]!;
    at.who = null;
    vi.stubGlobal('fetch', async () => {
      await new Promise((next) => setTimeout(next, after));
      return answers();
    });
    types('Hers.');
    await goesAway();
    await settle(after);
    at.who = eli;
    if (how.auth === 'local') countedElsewhere();
    vi.stubGlobal('fetch', fetch);
    await comesBack();
    leaves();
    if (dialog) await escape(dialog);
    await goesAway();
    expect([field.value, taken]).toEqual(['Hers.', []]);
    expect(saysKept()).toBe(true);
  });
});

describe('words that someone else has typed on Eli’s page with no one signed in', () => {
  it.each(onThePage)('are not saved as his in %s, who has signed in again in another tab and leaves the field before the page has asked who is there', async (_what, each) => {
    const { at, typed, leaves, field, taken, fetch } = await opened(each, { auth: 'local' });
    at.who = null;
    vi.stubGlobal('fetch', () => Promise.reject(new TypeError('Failed to fetch')));
    await typed('Hers.');
    await settle();
    at.who = eli;
    countedElsewhere();
    vi.stubGlobal('fetch', fetch);
    leaves();
    await settle();
    expect([field.value, taken]).toEqual(['Hers.', []]);
    expect(saysKept()).toBe(true);
  });
});

describe.each([
  ['', null],
  [', the tab having been theirs in between', 'vida'],
])('words that someone else had typed on Eli’s page as they went from it, whose session had ended without a word%s', (_how, tabOf) => {
  it.each(onThePage)('are not saved as his in %s once he has signed in again and the browser brings it back', async (_what, each) => {
    const { at, types, leaves, field, taken, fetch: answers } = await opened(each, { auth: 'header' });
    const lost = gate();
    const goes = (what: 'pagehide' | 'pageshow') => act(async () => void window.dispatchEvent(Object.assign(new Event(what), { persisted: true })));
    at.who = null;
    // What the page sends as it goes is never answered on it.
    vi.stubGlobal('fetch', (input: string, init?: RequestInit) =>
      init?.method === 'PATCH'
        ? lost.opened.then(() => {
            throw new TypeError('Failed to fetch');
          })
        : answers(input, init),
    );
    types('Hers.');
    await goes('pagehide');
    at.who = eli;
    if (tabOf !== null) window.sessionStorage.setItem('frus.reader', tabOf);
    await goes('pageshow');
    await act(async () => lost.open());
    await settle(200);
    vi.stubGlobal('fetch', answers);
    expect(browser.reload).not.toHaveBeenCalled();
    leaves();
    await goesAway();
    expect(field.value).toBe('Hers.');
    expect(taken).toEqual([]);
    expect(saysKept()).toBe(true);
  });
});

describe('words that someone else has typed on Eli’s page', () => {
  it.each(fields)('are not saved as his in %s, typed while the server was out of reach', async (_what, each) => {
    const { at, fetch, typed, leaves, taken } = await opened(each, { auth: 'local' });
    at.who = vida;
    vi.stubGlobal('fetch', () => Promise.reject(new TypeError('Failed to fetch')));
    await typed('Vida’s words');
    await settle();
    vi.stubGlobal('fetch', fetch);
    // The page is told of her, and says so, and then he is back.
    await comesBack();
    expect(notice()).not.toBeNull();
    at.who = eli;
    await comesBack();
    expect(notice()).toBeNull();
    leaves();
    await settle();
    expect(taken).toEqual([]);
    // A sheet's says why its save failed, or is gone with the collection, which couldn't be read again either.
    if (!each.sheet) expect(saysKept()).toBe(true);
  });

  it.each(fields)('are not saved as his in %s, still waiting as he is named in another tab, whether he stays, goes to another window or closes the page', async (_what, each) => {
    for (const way of ['stays', 'another window', 'closes']) {
      const { at, types, leaves, taken, sent } = await opened(each, { auth: 'local' });
      at.who = vida;
      types('Vida’s words');
      other.postMessage('vida');
      await settle();
      expect(notice()).not.toBeNull();
      at.who = eli;
      other.postMessage('eli');
      await settle();
      expect(notice()).toBeNull();
      if (way === 'another window') await goesAway();
      else if (way === 'closes') act(() => void window.dispatchEvent(new Event('pagehide')));
      else if (!each.pauses) leaves();
      await settle(pause);
      expect([taken, sent()]).toEqual([[], 0]);
      // A field that waits for the typing to stop has nothing more to do then, once the window is left.
      if (way === 'stays') expect(saysKept()).toBe(true);
      pageGone();
    }
  });

  it.each(fields)('are not saved as his in %s, waiting for the save before them, which is answered once he is back', async (_what, each) => {
    const { at, fetch: answers, typed, taken, sent } = await opened(each, { auth: 'local' });
    // His own, taken, and its answer on the way for as long as she is there.
    const { opened: answered, open } = gate();
    vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => {
      const answer = await answers(input, init);
      if (init?.method === 'PATCH' && sent() === 1) await answered;
      return answer;
    });
    await typed('Eli’s first');
    await waitFor(() => expect(taken).toEqual(['eli: Eli’s first']));
    at.who = vida;
    await typed('Vida’s words');
    other.postMessage('vida');
    await settle();
    at.who = eli;
    other.postMessage('eli');
    await settle();
    expect(notice()).toBeNull();
    open();
    await settle();
    expect([taken, sent()]).toEqual([['eli: Eli’s first'], 1]);
    expect(saysKept()).toBe(true);
    await typed('Eli’s own');
    await waitFor(() => expect(taken).toEqual(['eli: Eli’s first', 'eli: Eli’s own']));
  });

  it.each(fields)('go nowhere with the page as it is left, from %s', async (_what, each) => {
    const { at, router, typed, taken, sent } = await opened(each, { auth: 'local' });
    at.who = vida;
    await typed('Vida’s words');
    await waitFor(() => expect(notice()).not.toBeNull());
    at.who = eli;
    await comesBack();
    act(() => router.history.push('/settings/tags'));
    await settle();
    act(() => void window.dispatchEvent(new Event('pagehide')));
    expect([taken, sent()]).toEqual([[], 1]);
  });
});

describe('words typed on in a dialog that its reader left open as they signed out in another tab', () => {
  it.each(fields.filter(([, { sheet }]) => sheet))('stay there, and say that they aren’t saved, and are not saved as his once he is back until he types there: %s', async (_what, each) => {
    const { at, field, dialog, typed, leaves, taken } = await opened(each, { auth: 'local' });
    at.who = null;
    other.postMessage(null);
    await settle(250);
    expect(signInPage()).toBeNull();
    // Whoever is there now types in it, and it is refused.
    await typed('Someone else’s words');
    // The refusal has what is behind the dialog read again, which is refused too.
    await settle(200);
    expect(signInPage()).toBeNull();
    expect(dialog!.isConnected && field.isConnected && field.value).toBe('Someone else’s words');
    expect(saysKept()).toBe(true);
    // Eli signs in again in the other tab, and comes back to this one.
    at.who = eli;
    other.postMessage('eli');
    await comesBack();
    leaves();
    if (each.as === 'inquiryText') fireEvent(dialog!, new Event('cancel', { cancelable: true }));
    await settle();
    expect(taken).toEqual([]);
    await typed('Eli’s own');
    await waitFor(() => expect(taken).toEqual(['eli: Eli’s own']));
  });
});

describe('words that one reader’s session ended before they were saved', () => {
  it.each(onThePage)('are in %s still once they have signed in again on the page, which says so meanwhile, and are saved at the next letter', async (_what, each) => {
    const { at, router, typed, taken } = await opened(each, { auth: 'local' });
    const line = () => screen.queryByRole('region', { name: copy.wordsLeft.region });
    // By an admin, or since it had run out.
    at.who = null;
    await typed('Eli’s words');
    act(() => router.history.push('/settings/tags'));
    await screen.findByLabelText(copy.signIn.name);
    // No one is told of them there, who may be anyone.
    await settle(200);
    expect(line()).toBeNull();
    fireEvent.change(screen.getByLabelText(copy.signIn.name), { target: { value: 'eli' } });
    fireEvent.change(screen.getByLabelText(copy.signIn.password), { target: { value: 'a made-up password' } });
    fireEvent.click(screen.getByRole('button', { name: copy.signIn.submit }));
    await screen.findByRole('heading', { level: 1, name: copy.settings.tags });
    await waitFor(() => expect(line()?.textContent).toContain(copy.whosePage.goneTyped));
    expect(line()!.textContent).not.toContain('Eli’s words');
    act(() => router.history.back());
    const again = await screen.findByRole<HTMLInputElement>('textbox', { name: each.label });
    expect([again.value, again.dataset['unsaved'], line()]).toEqual(['Eli’s words', 'true', null]);
    expect(fieldSays()).toBe(true);
    await settle(pause);
    expect(taken).toEqual([]);
    act(() => again.focus());
    fireEvent.change(again, { target: { value: 'Eli’s words, and more' } });
    fireEvent.blur(again);
    await waitFor(() => expect(taken).toEqual(['eli: Eli’s words, and more']));
  });
});

it('one reader’s words are saved as they leave the field, typed while the server was out of reach, whatever tab of theirs says that they are there', async () => {
  const { fetch, typed, leaves, taken } = await opened(byName.get('a project’s question')!, { auth: 'local' });
  vi.stubGlobal('fetch', () => Promise.reject(new TypeError('Failed to fetch')));
  await typed('Who proposed it, and when?');
  other.postMessage('eli');
  await goesAway();
  vi.stubGlobal('fetch', fetch);
  await comesBack();
  expect(taken).toEqual([]);
  leaves();
  await waitFor(() => expect(taken).toEqual(['eli: Who proposed it, and when?']));
});

/** Has the page go as a browser does, in which what one listener began has gone on, as far as it can at once, before the next is told. */
const goesByItself = async (listeners: ((event: Event) => void)[]) => {
  for (const listener of listeners) {
    listener(new Event('pagehide'));
    for (let turn = 0; turn < 20; turn += 1) await Promise.resolve();
  }
};

describe.each(ways)('one reader’s words, where people sign in %s', (_how, how) => {
  it.each(onThePage)('are saved as they leave %s, which the server had refused before, though they have been to another window since', async (_what, each) => {
    const { typed, leaves, taken, fetch: server } = await opened(each, how);
    const refuses = () => new Response(JSON.stringify({ type: 'about:blank', title: 'Problem', status: 422, detail: 'Not that.', instance: '/', code: 'INVALID' }), { status: 422, headers: { 'content-type': 'application/problem+json' } });
    vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => (init?.method === 'PATCH' ? refuses() : server(input, init)));
    await typed('Eli’s own words');
    expect(await screen.findByText('Not that.')).toBeTruthy();
    vi.stubGlobal('fetch', server);
    await goesAway();
    await comesBack();
    // It is sent again as the window is left, or as the field is.
    leaves();
    await waitFor(() => expect(taken[0]).toBe('eli: Eli’s own words'));
    expect(saysKept()).toBe(false);
  });

  it.each(fields)('are saved in %s as they go to another window, or close the page, though the server hasn’t said yet that they are there', async (_what, each) => {
    for (const way of ['another window', 'closed']) {
      const listens = vi.spyOn(window, 'addEventListener');
      const { fetch: answers, types, leaves, taken, changes } = await opened(each, how);
      const listeners = listens.mock.calls.filter(([type]) => type === 'pagehide').map(([, listener]) => listener as (event: Event) => void);
      listens.mockRestore();
      await goesAway();
      vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => {
        const answer = await answers(input, init);
        await new Promise((next) => setTimeout(next, 400));
        return answer;
      });
      act(() => void window.dispatchEvent(new Event('focus')));
      await settle(60);
      types('Eli’s own words');
      // A field the keyboard is in is left first, and one that waits for the typing to stop has nothing more to do then.
      if (each.as !== 'inquiryText') leaves();
      if (way === 'closed') await act(() => goesByItself(listeners));
      else await goesAway();
      await settle(1_000);
      expect(taken).toEqual(['eli: Eli’s own words']);
      expect(saysKept()).toBe(false);
      // Sent as the page goes, it is seen through without the page.
      if (each.as === 'inquiryText') expect(changes().map((init) => init.keepalive)).toEqual([way === 'closed' ? true : undefined]);
      act(() => void window.dispatchEvent(new Event('pageshow')));
      pageGone();
    }
  });
});

it('one reader’s words are saved behind a proxy, typed as they come back to the page, though a file they had asked for on it comes only then', async () => {
  const { fetch: answers, typed, taken } = await opened(byName.get('a project’s question')!, { auth: 'header' });
  const file = gate();
  const csv = () => new Response('a,b', { headers: { 'content-type': 'text/csv; charset=utf-8', 'content-disposition': 'attachment; filename="FRUS-Analytics.csv"' } });
  vi.stubGlobal('fetch', (path: string, init?: RequestInit) => (path.startsWith('/api/v1/about/export') ? file.opened.then(csv) : answers(path, init)));
  const saved = getFile('/api/v1/about/export', 'FRUS-Analytics.csv');
  await goesAway();
  await comesBack();
  const typing = typed('Eli’s own words');
  await act(async () => file.open());
  await typing;
  expect((await saved).name).toBe('FRUS-Analytics.csv');
  expect([taken, saysKept()]).toEqual([['eli: Eli’s own words'], false]);
});

it('nothing is said of a field that no one has typed in, as it is left, though a visit’s name is stored with a space that it would leave out', async () => {
  const each = byName.get('a visit’s name')!;
  const { field, leaves, router } = await opened({ ...each, record: { ...visit, name: 'Berlin ', displayName: 'Berlin ' } }, { auth: 'local' });
  expect(field.value).toBe('Berlin ');
  leaves();
  await settle();
  expect([saysKept(), said()]).toEqual([false, '']);
  act(() => router.history.push('/settings/tags'));
  await settle(200);
  expect([saysKept(), said()]).toEqual([false, '']);
});

describe('one reader’s words, refused as their session ended while they were writing', () => {
  it.each(fields.filter(([, { sheet }]) => sheet))('are saved by Done, once they have signed in again in another tab: %s', async (_what, each) => {
    const { at, dialog, typed, taken } = await opened(each, { auth: 'local' });
    at.who = null;
    await typed('A paragraph that Eli wrote');
    await settle(300);
    expect(saysKept()).toBe(true);
    at.who = eli;
    other.postMessage('eli');
    await comesBack();
    fireEvent.click(within(dialog!).getByRole('button', { name: 'Done' }));
    await waitFor(() => expect(taken).toEqual(['eli: A paragraph that Eli wrote']));
    await waitFor(() => expect(sheetOpen(dialog!)).toBe(false));
    expect(said()).not.toContain(copy.whosePage.goneTyped);
  });
});

describe('words that may be someone else’s, in a field its reader has come back to', () => {
  /** With words in the field that were refused while Vida was there, and Eli back at it. */
  async function held(what: string) {
    const page = await opened(byName.get(what)!, { auth: 'local' });
    page.at.who = vida;
    await page.typed('The words there');
    await waitFor(() => expect(notice()).not.toBeNull());
    page.at.who = eli;
    await comesBack();
    page.leaves();
    await settle();
    expect(page.taken).toEqual([]);
    return page;
  }

  it('are his to save by Enter, a visit’s name', async () => {
    const { field, taken } = await held('a visit’s name');
    fireEvent.submit(field.form!);
    await waitFor(() => expect(taken).toEqual(['eli: The words there']));
  });

  it('are his to save by Enter, or to clear, a scope’s name', async () => {
    const { field, taken } = await held('a scope’s name');
    fireEvent.keyDown(field, { key: 'a' });
    await settle();
    expect(taken).toEqual([]);
    fireEvent.keyDown(field, { key: 'Enter' });
    await waitFor(() => expect(taken).toEqual(['eli: The words there']));
    fireEvent.click(screen.getByRole('button', { name: copy.scopes.clearName }));
    await waitFor(() => expect(taken).toEqual(['eli: The words there', 'eli: ']));
  });

  it('are his to clear at once, a scope’s name, which the page then says nothing more of as he leaves the field', async () => {
    const { leaves, taken, fetch: answers } = await held('a scope’s name');
    expect(saysKept()).toBe(true);
    const answered = gate();
    vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => {
      if (init?.method === 'PATCH') await answered.opened;
      return answers(input, init);
    });
    fireEvent.click(screen.getByRole('button', { name: copy.scopes.clearName }));
    await settle();
    // Left before the server has answered.
    leaves();
    await settle();
    expect(saysKept()).toBe(false);
    await act(async () => answered.open());
    await settle();
    expect(taken).toEqual(['eli: ']);
    expect(saysKept()).toBe(false);
  });

  it('are said not to be saved as Done is refused, a packet’s topic, which someone else presses on his page', async () => {
    const { at, types, dialog, taken } = await opened(byName.get('a packet’s topic')!, { auth: 'local' });
    at.who = vida;
    types('Vida’s words');
    fireEvent.click(within(dialog!).getByRole('button', { name: copy.visits.done }));
    await settle();
    expect([taken, sheetOpen(dialog!), saysKept()]).toEqual([[], true, true]);
  });

  it('are his to save by Done, a packet’s topic, and Escape says that they aren’t saved, and pressed again closes the sheet without', async () => {
    for (const way of ['Done', 'Escape']) {
      const { dialog, taken } = await held('a packet’s topic');
      if (way === 'Done') {
        fireEvent.click(within(dialog!).getByRole('button', { name: copy.visits.done }));
        await waitFor(() => expect(taken).toEqual(['eli: The words there']));
        await waitFor(() => expect(sheetOpen(dialog!)).toBe(false));
      } else {
        escape(dialog!);
        await settle();
        expect(sheetOpen(dialog!)).toBe(true);
        expect(saysKept()).toBe(true);
        escape(dialog!);
        await waitFor(() => expect(sheetOpen(dialog!)).toBe(false));
        await settle();
        expect(taken).toEqual([]);
      }
      pageGone();
    }
  });

  it('go as Escape closes the sheet, a packet’s topic that wasn’t saved since the plan had changed, which the sheet says already', async () => {
    const { fetch: answers, dialog, typed, sent } = await opened(byName.get('a packet’s topic')!, { auth: 'local' });
    const version = { number: 2, changedBy: { id: 'cleo', name: 'Cleo' }, changedAt: '2026-12-27T10:00:00Z', madeBy: null, madeAt: null };
    const changed = JSON.stringify({ status: 409, code: 'RECORD_CHANGED', detail: 'Changed since.', record: { kind: 'visitPlan', id, version } });
    const refusal = () => new Response(changed, { status: 409, headers: { 'content-type': 'application/problem+json' } });
    vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => (init?.method === 'PATCH' ? answers(input, init).then(refusal) : answers(input, init)));
    await typed('The words there');
    const says = () => screen.queryAllByRole('alert').some((alert) => alert.textContent?.includes('Cleo') && alert.textContent.endsWith(copy.recordChanged.keptTyped));
    expect([says(), sent()]).toEqual([true, 1]);
    // Someone has signed in and out again in another tab, or he has.
    await goesAway();
    countedElsewhere();
    await comesBack();
    expect([says(), sheetOpen(dialog!)]).toEqual([true, true]);
    escape(dialog!);
    await waitFor(() => expect(sheetOpen(dialog!)).toBe(false));
    await settle();
    expect(sent()).toBe(1);
  });

  it('are his to save by Done, a collection’s note, while Escape closes the sheet without saving them, which is said', async () => {
    for (const way of ['Done', 'Escape']) {
      const { dialog, taken, sent } = await held('a collection’s note');
      const before = sent();
      if (way === 'Done') fireEvent.click(within(dialog!).getByRole('button', { name: copy.collectionSettings.done }));
      else escape(dialog!);
      await waitFor(() => expect(sheetOpen(dialog!)).toBe(false));
      await settle(200);
      expect(taken).toEqual(way === 'Done' ? ['eli: The words there'] : []);
      expect(sent() - before).toBe(way === 'Done' ? 1 : 0);
      expect(said()).toBe(way === 'Done' ? '' : `Collection note in “Berlin”: ${copy.whosePage.goneTyped}`);
      pageGone();
    }
  });

  it.each(onThePage)('stay in %s as its page is left by a link, which is said, though they had yet to be sent, and are offered to no one', async (_what, each) => {
    const { at, router, types, taken, sent } = await opened(each, { auth: 'local' });
    at.who = vida;
    types('Vida’s words');
    other.postMessage('vida');
    await waitFor(() => expect(notice()).not.toBeNull());
    at.who = eli;
    other.postMessage('eli');
    await waitFor(() => expect(notice()).toBeNull());
    act(() => router.history.push('/settings/tags'));
    await screen.findByRole('heading', { level: 1, name: copy.settings.tags });
    await settle(150);
    expect([taken, sent()]).toEqual([[], 0]);
    expect(said()).toMatch(new RegExp(`^.+ in “.+”: ${copy.whosePage.goneTyped}$`));
    const line = screen.getByRole('region', { name: copy.wordsLeft.region });
    expect(line.textContent).toContain(copy.whosePage.goneTyped);
    expect([wordsLeft(), within(line).queryByText(copy.wordsLeft.typed)]).toEqual([[], null]);
    // They are in the field as he comes back to it, which says so, and his to save.
    act(() => router.history.back());
    const field = await screen.findByRole<HTMLInputElement>('textbox', { name: each.label });
    await settle();
    expect([field.value, fieldSays(), taken]).toEqual(['Vida’s words', true, []]);
    expect(screen.queryByRole('region', { name: copy.wordsLeft.region })).toBeNull();
    fireEvent.change(field, { target: { value: 'Eli’s own' } });
    fireEvent.blur(field);
    await settle(pause);
    expect(taken).toEqual(['eli: Eli’s own']);
  });

  it.each(onThePage)('keep the page as it is once he has signed out in another tab, and it gives way to the sign-in page as soon as they are gone: %s', async (_what, each) => {
    const { at, router } = await opened(each, { auth: 'local' });
    // Another screen of his, which the page has read.
    act(() => router.history.push('/settings/tags'));
    await settle(150);
    act(() => router.history.back());
    const field = await screen.findByRole('textbox', { name: each.label });
    await settle();
    at.who = vida;
    act(() => field.focus());
    fireEvent.change(field, { target: { value: 'Vida’s words' } });
    other.postMessage('vida');
    await waitFor(() => expect(notice()).not.toBeNull());
    at.who = eli;
    other.postMessage('eli');
    await waitFor(() => expect(notice()).toBeNull());
    fireEvent.blur(field);
    await settle();
    expect(saysKept()).toBe(true);
    at.who = null;
    other.postMessage(null);
    await settle(400);
    expect(signInPage()).toBeNull();
    act(() => router.history.push('/settings/tags'));
    await waitFor(() => expect(signInPage()).not.toBeNull());
  });
});

describe('words that may be someone else’s, in a collection’s own places', () => {
  const entry = (fields: object) => ({
    ...{ sortOrder: 0, level: 1, depth: 0, documentId: '', volumeId: '', formattingKept: false, selectedNoteIds: [], selectedHighlightIds: [] },
    ...{ canIndent: false, canOutdent: false, leftOut: false, isDuplicate: false },
    ...fields,
  });
  const entries = [entry({ id: 'E1', kind: 'prose', text: 'As the block was saved.' })];
  const held = { ...collection, entries };
  const document = entry({ id: 'E2', kind: 'document', volumeId: 'frus1961-63v06', documentId: 'd1', header: '1. Telegram', titleOverride: 'As the title was saved' });
  const inspector = {
    ...{ entryId: 'E2', kind: 'document', documentId: 'd1', volumeId: 'frus1961-63v06', header: '1. Telegram', volumeTitle: 'Exchanges', derivedTitle: 'Document 1' },
    ...{ notes: [], highlights: [], tags: [], follows: {}, followsHeadnote: false, excerpts: [] },
  };

  it('are his to save by Done in a document’s settings, while Escape closes those without saving them, which is said', async () => {
    for (const way of ['Done', 'Escape']) {
      const taken: string[] = [];
      const server = sharedBrowser({
        '/api/v1/me/preferences': preferences,
        '/api/v1/me/tags': { total: 0, items: [] },
        '/api/v1/pdf': { available: false },
        '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage: { indexed: 0, total: 0 } },
        [`/api/v1/me/collections/${id}`]: { ...collection, entries: [document] },
        [`/api/v1/me/collections/${id}/entries/E2/inspector`]: inspector,
        [`PATCH /api/v1/me/collections/${id}/entries/E2`]: (_: URL, init?: RequestInit) => {
          const { titleOverride } = JSON.parse(String(init!.body)) as { titleOverride: string };
          taken.push(`${server.at.who!.userId}: ${titleOverride}`);
          return { ...collection, entries: [{ ...document, titleOverride }] };
        },
      });
      renderAt(`/collections/${id}`, { askSession: true });
      fireEvent.click(await screen.findByRole('button', { name: /^Configure: / }));
      const field = await screen.findByRole<HTMLInputElement>('textbox', { name: 'Title override' });
      const sheet = field.closest('dialog')!;
      await settle();
      server.at.who = vida;
      fireEvent.change(field, { target: { value: 'The title there' } });
      await settle(pause);
      await waitFor(() => expect(notice()).not.toBeNull());
      server.at.who = eli;
      await comesBack();
      if (way === 'Done') fireEvent.click(within(sheet).getByRole('button', { name: 'Done' }));
      else await escape(sheet);
      await waitFor(() => expect(sheetOpen(sheet)).toBe(false));
      await settle(200);
      expect(taken).toEqual(way === 'Done' ? ['eli: The title there'] : []);
      expect(said()).toBe(way === 'Done' ? '' : `Title override for d1 in “Berlin”: ${copy.whosePage.goneTyped}`);
      pageGone();
    }
  });

  it('stay in a text block’s editor as Escape is pressed, and are his to save by Done', async () => {
    const taken: string[] = [];
    const server = sharedBrowser({
      '/api/v1/me/preferences': preferences,
      '/api/v1/me/tags': { total: 0, items: [] },
      '/api/v1/pdf': { available: false },
      '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage: { indexed: 0, total: 0 } },
      [`/api/v1/me/collections/${id}`]: held,
      [`PATCH /api/v1/me/collections/${id}/entries/E1`]: (_: URL, init?: RequestInit) => {
        const { text } = JSON.parse(String(init!.body)) as { text: string };
        taken.push(`${server.at.who!.userId}: ${text}`);
        return { ...held, entries: [{ ...entries[0], text }] };
      },
    });
    renderAt(`/collections/${id}`, { askSession: true });
    fireEvent.click(await screen.findByRole('button', { name: `${copy.collectionEditor.proseEdit}: ${copy.collectionEditor.proseLabel}` }));
    const body = await screen.findByRole('textbox', { name: copy.collectionEditor.proseLabel });
    await settle();
    server.at.who = vida;
    act(() => void (body as HTMLElement & { editor: Editor }).editor.commands.setContent('<p>The words there</p>', { emitUpdate: true }));
    await settle(pause);
    await waitFor(() => expect(notice()).not.toBeNull());
    server.at.who = eli;
    await comesBack();
    fireEvent.keyDown(body, { key: 'Escape' });
    await settle(200);
    expect(body.isConnected && body.textContent).toBe('The words there');
    expect(saysKept()).toBe(true);
    expect(taken).toEqual([]);
    fireEvent.click(screen.getByRole('button', { name: copy.collectionEditor.proseDone }));
    await waitFor(() => expect(taken).toEqual(['eli: The words there']));
    expect(body.isConnected).toBe(false);
    await waitFor(() => expect(screen.queryByText('The words there')).not.toBeNull());
    // And his own, as Escape is pressed.
    fireEvent.click(await screen.findByRole('button', { name: `${copy.collectionEditor.proseEdit}: ${copy.collectionEditor.proseLabel}` }));
    const again = await screen.findByRole('textbox', { name: copy.collectionEditor.proseLabel });
    act(() => void (again as HTMLElement & { editor: Editor }).editor.commands.setContent('<p>Eli’s own</p>', { emitUpdate: true }));
    fireEvent.keyDown(again, { key: 'Escape' });
    await waitFor(() => expect(again.isConnected).toBe(false));
    await waitFor(() => expect(taken.slice(1)).toEqual(['eli: Eli’s own']));
    // And with nothing in it unsaved, though someone else has been at the page since it was.
    fireEvent.click(await screen.findByRole('button', { name: `${copy.collectionEditor.proseEdit}: ${copy.collectionEditor.proseLabel}` }));
    const last = await screen.findByRole('textbox', { name: copy.collectionEditor.proseLabel });
    for (const who of [vida, eli]) {
      server.at.who = who;
      other.postMessage(who.userId);
      await settle();
    }
    expect(notice()).toBeNull();
    fireEvent.keyDown(last, { key: 'Escape' });
    await waitFor(() => expect(last.isConnected).toBe(false));
  });
});

describe.each([
  ['a moment after the typing', 500],
  ['once it is left', null],
])('words that may be someone else’s, in a sheet’s field that saves %s', (_when, pause) => {
  it.each([
    ['', false],
    [', though the save before them has yet to be answered', true],
  ])('are saved by the sheet’s Done, and by nothing else that closes it, which is said%s', async (_how, unanswered) => {
    for (const button of ['Done', 'Close']) {
      const taken: string[] = [];
      const answer = gate();
      const save = async (words: string) => {
        taken.push(words);
        await answer.opened;
      };
      function Field() {
        const field = useSavedText({ called: null, held: 'As it was', save, pause });
        return <input aria-label="Words" value={field.text} onChange={(event) => field.type(event.target.value)} onBlur={field.leave} />;
      }
      function Sheet() {
        const [open, setOpen] = useState(true);
        if (!open) return null;
        return (
          <>
            <Field />
            <button onClick={() => doneWith(() => setOpen(false))}>Done</button>
            <button onClick={() => setOpen(false)}>Close</button>
            <p className="announcer" />
          </>
        );
      }
      noteReader('eli');
      const { unmount } = render(<Sheet />);
      const field = screen.getByRole('textbox');
      const before = unanswered ? ['Eli’s first'] : [];
      if (unanswered) {
        fireEvent.change(field, { target: { value: 'Eli’s first' } });
        fireEvent.blur(field);
      }
      fireEvent.change(field, { target: { value: 'The words there' } });
      noteOthersMayHaveBeen();
      fireEvent.blur(field);
      await settle(600);
      expect(taken).toEqual(before);
      fireEvent.click(screen.getByRole('button', { name: button }));
      expect(screen.queryByRole('textbox')).toBeNull();
      await act(async () => answer.open());
      await settle();
      expect(taken).toEqual(button === 'Done' ? [...before, 'The words there'] : before);
      unmount();
      pageGone();
    }
  });
});
