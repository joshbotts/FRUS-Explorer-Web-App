// The reader's Meanwhile (PLAN's S42b): Chronology on the week around the document, from the days the server gives with it;
// for one with none, a tile that keeps its place, dimmed, and says why; and pressed before the answer has come, one that
// waits for it.
import { act, cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { DocumentDetail, DocumentWeek, Me } from '../api/types';
import { resetPreferences } from '../settings/preferences';
import { framesPass, gate } from '../test/held';
import { coverage, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

const volume = 'frus1961-63v06';
const me: Me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader'], userData: true, csrfToken: 'token-1' };
const undated = 'This document has no date, so there’s no week to show';
const unindexed = 'This server hasn’t indexed this volume, so there’s no week to show';
const unread = 'This server can’t read its index right now, so there’s no week to show';

function document1(week: DocumentWeek, number = '1'): DocumentDetail {
  const header = `${number}. Telegram`;
  return {
    document: {
      documentId: `d${number}`, volumeId: volume, documentNumber: number, header, displayTitle: header, isEditorialNote: false, inIndex: true,
    },
    teiAvailable: true,
    week,
  };
}

/** The reader on d1, whose own answer is `detail`, with d2 a day later. */
function reading(detail: unknown) {
  stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
    [`/api/v1/volumes/${volume}/documents/d1`]: detail,
    [`/api/v1/volumes/${volume}/documents/d1/html`]: {},
    [`/api/v1/volumes/${volume}/documents/d2`]: document1({ from: '1960-11-03', to: '1960-11-17' }, '2'),
    [`/api/v1/volumes/${volume}/documents/d2/html`]: {},
  });
  return renderAt(`/doc/${volume}/d1`);
}

const tile = () => within(screen.getByRole('group', { name: 'Document' })).getByRole('link', { name: 'Meanwhile' });
const notice = () => document.querySelector('.reader-body > .notice')!.textContent;
const address = (router: ReturnType<typeof renderAt>['router']) => router.state.location.href;

beforeEach(resetPreferences);
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('the reader’s Meanwhile', () => {
  it('opens Chronology on the week around the document, by keyboard, from its place after On the Map', async () => {
    const { router } = reading(document1({ from: '1960-11-02', to: '1960-11-16' }));
    await waitFor(() => expect(tile().getAttribute('href')).toBe('/chronology?from=1960-11-02&to=1960-11-16'));
    expect(tile().title).toBe('Show the documents dated within a week of this one, in Chronology');
    expect(tile().hasAttribute('aria-disabled')).toBe(false);
    await screen.findByRole('button', { name: 'Research' });
    const names = [...screen.getByRole('group', { name: 'Document' }).children].map((each) => each.textContent);
    expect(names.slice(-3)).toEqual(['On the Map', 'Meanwhile', 'Research']);

    tile().focus();
    await userEvent.keyboard('{Enter}');
    await waitFor(() => expect(address(router)).toBe('/chronology?from=1960-11-02&to=1960-11-16'));
    expect(await screen.findByRole('heading', { level: 1, name: 'Chronology' })).toBeTruthy();
  });

  it.each([
    ['undated', undated],
    ['unindexed', unindexed],
  ] as const)('keeps its place for one with no week (%s), dimmed, and says why, by pointer and by keyboard', async (missing, reason) => {
    const { router } = reading(document1({ missing }));
    await waitFor(() => expect(tile().title).toBe(reason));
    expect(tile().getAttribute('aria-disabled')).toBe('true');
    expect(tile().hasAttribute('href')).toBe(false);
    expect(tile().hasAttribute('data-loading')).toBe(false);
    expect(notice()).toBe('');

    // A stop for the keyboard, as the links beside it are.
    screen.getByRole('link', { name: 'Related' }).focus();
    await userEvent.tab();
    expect(document.activeElement?.textContent).toBe('On the Map');
    await userEvent.tab();
    expect(document.activeElement).toBe(tile());
    await userEvent.keyboard('{Enter}');
    expect(notice()).toBe(`${reason}.`);
    expect(document.activeElement).toBe(tile());
    expect(address(router)).toBe(`/doc/${volume}/d1`);
    cleanup();

    reading(document1({ missing }));
    await waitFor(() => expect(tile().title).toBe(reason));
    await userEvent.click(tile());
    expect(notice()).toBe(`${reason}.`);
  });

  it('pressed before the document’s answer has come, waits for it, then opens the week or says why there is none', async () => {
    for (const [week, after] of [
      [{ from: '1960-11-02', to: '1960-11-16' }, '/chronology?from=1960-11-02&to=1960-11-16'],
      [{ missing: 'undated' }, `/doc/${volume}/d1`],
    ] as const) {
      const answer = gate();
      const { router } = reading(async () => {
        await answer.opened;
        return document1(week);
      });
      await screen.findByRole('group', { name: 'Document' });
      // Bright, as the app's tile is while its index answers, and the keyboard's already.
      const before = tile();
      expect(before.getAttribute('data-loading')).toBe('true');
      expect(before.title).toBe('Show the documents dated within a week of this one, in Chronology');
      before.focus();
      await userEvent.keyboard('{Enter}');
      expect(address(router)).toBe(`/doc/${volume}/d1`);
      expect(notice()).toBe('');
      await act(async () => answer.open());
      await waitFor(() => expect(address(router)).toBe(after));
      if ('missing' in week) {
        await waitFor(() => expect(notice()).toBe(`${undated}.`));
        expect(document.activeElement).toBe(before);
        expect(before.isConnected).toBe(true);
      }
      cleanup();
    }
  });

  it('pressed before the answer has come, takes no one from where they have gone meanwhile, and says nothing there', async () => {
    const answer = gate();
    const { router } = reading(async () => {
      await answer.opened;
      return document1({ missing: 'undated' });
    });
    await screen.findByRole('group', { name: 'Document' });
    await userEvent.click(tile());
    // To the next document, which the same screen shows.
    await act(() => router.navigate({ to: '/doc/$volumeId/$documentId', params: { volumeId: volume, documentId: 'd2' } }));
    await waitFor(() => expect(tile().getAttribute('href')).toBe('/chronology?from=1960-11-03&to=1960-11-17'));
    answer.open();
    await framesPass();
    expect(notice()).toBe('');
    expect(address(router)).toBe(`/doc/${volume}/d2`);
    cleanup();

    const later = gate();
    const left = reading(async () => {
      await later.opened;
      return document1({ from: '1960-11-02', to: '1960-11-16' });
    }).router;
    await screen.findByRole('group', { name: 'Document' });
    await userEvent.click(tile());
    await userEvent.click(screen.getByRole('link', { name: 'Sources' }));
    await waitFor(() => expect(address(left)).toBe(`/sources/${volume}/d1`));
    later.open();
    await framesPass();
    expect(address(left)).toBe(`/sources/${volume}/d1`);
  });

  it('asks again when pressed where the index couldn’t be read, and says so until it can be', async () => {
    let asked = 0;
    const { router } = reading(() => {
      asked += 1;
      return document1(asked < 3 ? { missing: 'unread' } : { from: '1960-11-02', to: '1960-11-16' });
    });
    await waitFor(() => expect(tile().title).toBe(unread));
    expect(tile().getAttribute('aria-disabled')).toBe('true');
    await userEvent.click(tile());
    await waitFor(() => expect(notice()).toBe(`${unread}.`));
    expect(asked).toBe(2);
    await userEvent.click(tile());
    await waitFor(() => expect(address(router)).toBe('/chronology?from=1960-11-02&to=1960-11-16'));
    expect(asked).toBe(3);
  });

  it('says what the server says where the document’s own answer can’t be read, and asks again when pressed', async () => {
    let asked = 0;
    const { router } = reading(() => {
      asked += 1;
      return asked < 3 ? new ProblemAnswer(503, 'INDEX_NOT_READY', 'The server is importing its index.') : document1({ from: '1960-11-02', to: '1960-11-16' });
    });
    await waitFor(() => expect(tile().title).toBe('The server is importing its index.'));
    expect(tile().getAttribute('aria-disabled')).toBe('true');
    expect(notice()).toBe('');
    await userEvent.click(tile());
    await waitFor(() => expect(notice()).toBe('The server is importing its index.'));
    expect(asked).toBe(2);
    await userEvent.click(tile());
    await waitFor(() => expect(address(router)).toBe('/chronology?from=1960-11-02&to=1960-11-16'));
    expect(asked).toBe(3);
  });
});
