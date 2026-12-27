// The review sheet for a viewer of a team (PLAN's S39c), whose document an update changed: all it says of the change and of
// what the team made of the document, and none of what an editor does about it. The walk that presses every page as a viewer
// (web/e2e/roles-in-spaces.spec.ts) has no document that an update changed, so this holds what it can't reach. This file's
// page is in the team's space from the first.
import { cleanup, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { DocumentReview } from '../api/reviews';
import type { Me } from '../api/types';
import { copy } from '../copy';
import { resetPreferences } from '../settings/preferences';
import { me, note } from '../test/notes';
import { ready, renderAt, stubServer } from '../test/renderRoute';

const desk = vi.hoisted(() => {
  const id = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
  window.history.replaceState(null, '', `/teams/${id}/research`);
  return { id, name: 'Cuba Desk', kind: 'team' };
});
const space = `/api/v1/spaces/${desk.id}`;
const documentPath = `${space}/volumes/frus1894Nicaragua/documents/d2`;
const words = copy.review;

const row = {
  volumeId: 'frus1894Nicaragua',
  documentId: 'd2',
  title: 'No. 2. Mr. Gresham to Mr. Baker',
  numberLabel: 'Document 2',
  rowTitle: 'No. 2. Mr. Gresham to Mr. Baker',
  volumeTitle: 'Nicaragua',
  noteCount: 1,
  summaryCount: 0,
  isInVisitPlan: false,
  highlights: [],
  highlightCount: 1,
  tags: [],
  collections: [],
  change: { kind: 'body', line: 'Text changed in an update — highlight positions may have moved' },
  reviewable: true,
};

const review: DocumentReview = {
  change: {
    volumeId: 'frus1894Nicaragua',
    documentId: 'd2',
    line: 'The text of this document changed in a volume update.',
    changeKind: 'body',
    changedAt: '2026-11-13T12:00:00Z',
    contentHash: 'c1',
    highlightsStale: true,
    vanished: false,
    canMarkReviewed: true,
    foundInTEI: false,
  },
  currentVersion: '00000000000000b2',
  changeLine: 'The text of this document changed in a volume update.',
  highlights: [
    {
      id: 'H1',
      colorTag: 'yellow',
      selectedText: 'the troops of Honduras',
      startOffset: 300,
      endOffset: 322,
      status: 'stale',
      statusLine: 'Made against an earlier version of the text — its position may have moved.',
      search: 'moved',
      searchLine: 'Found once, at a new position in the corrected text.',
      canMove: true,
      canConfirm: true,
    },
  ],
  excerpts: [
    { id: 'E1', collectionId: 'C1', collectionName: 'Briefing book', text: 'at Cape Gracias', finding: 'These words are still in the document.', warning: false },
  ],
  others: { notes: [{ id: 'N1', title: 'Gresham’s telegram' }], tagCount: 1, collectionCount: 0, summaryCount: 0, inVisitPlan: true, plans: [{ id: 'P2', name: 'Berlin' }] },
};

function server(role: string, read: DocumentReview) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/auth/session': { auth: 'local', signedIn: true },
    '/api/v1/me': { ...me, userId: 'wren', displayName: 'Wren', auth: 'local', roles: ['reader'] } satisfies Me,
    '/api/v1/me/spaces': { spaces: [{ ...desk, role }] },
    [`${space}/research`]: { allAnnotated: 1, hasNotes: 1, notes: 1, collections: [], tags: [], highlightColors: [], updated: 1 },
    [`${space}/research/documents`]: { group: 'updated', total: 1, items: [row] },
    [`${documentPath}/review`]: read,
    [`${documentPath}/change`]: read.change,
    [`${space}/notes/N1`]: note({ id: 'N1', bodyText: 'Received on the 4th.' }),
  });
}

/** The sheet, opened from Research's Changed by an update, with the names of all that can be pressed in it. */
async function open(role: 'viewer' | 'editor', read = review) {
  const fetch = server(role, read);
  renderAt('/research?group=updated', { askSession: true });
  const user = userEvent.setup();
  await user.click(await screen.findByRole('button', { name: copy.researchPage.reviewChangesA11y(row.title) }));
  const sheet = await screen.findByRole('dialog', { name: row.title });
  await within(sheet).findByRole('heading', { level: 3, name: words.changeHeader });
  const pressed = [...sheet.querySelectorAll<HTMLElement>('button, a[href], input, select, textarea')].map((each) => each.getAttribute('aria-label') ?? each.textContent);
  return { fetch, user, sheet, pressed };
}

beforeEach(() => resetPreferences());
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

describe('a document an update changed, in a team’s space', () => {
  it('has its review read by a viewer, with nothing to do about it', async () => {
    const { fetch, user, sheet, pressed } = await open('viewer');
    expect(pressed).toEqual([words.done, 'Gresham’s telegram', words.openPlan('Berlin')]);
    for (const line of [review.changeLine, review.highlights[0]!.statusLine, review.highlights[0]!.searchLine!, review.excerpts[0]!.finding]) {
      expect(within(sheet).getByText(line)).toBeTruthy();
    }
    // Nor the lines that say what those controls do.
    expect(within(sheet).queryByText(copy.spaces.teams.reviewFooter)).toBeNull();
    expect(within(sheet).queryByText(copy.spaces.teams.reviewHighlightsFooter)).toBeNull();
    expect(within(sheet).getByText(copy.spaces.viewer.reviewExcerptsFooter)).toBeTruthy();
    // Its note opens to be read, and copied, which changes nothing here (S39b).
    await user.click(within(sheet).getByRole('button', { name: 'Gresham’s telegram' }));
    const reading = await screen.findByRole('dialog', { name: copy.notes.note });
    expect(await within(reading).findByText('Received on the 4th.')).toBeTruthy();
    expect(within(reading).queryByRole('textbox')).toBeNull();
    expect(within(reading).getAllByRole('button').map((button) => button.textContent)).toEqual([`${copy.copies.menu} ▾`, copy.spaces.viewer.done]);
    expect(fetch.mock.calls.filter(([, init]) => init?.method && init.method !== 'GET')).toEqual([]);
  });

  it('says that nothing else is kept on it, with no list of nothing to a viewer, and says of a lost document that it was the team’s', async () => {
    const change = { ...review.change, changeKind: undefined, highlightsStale: false, vanished: true, canMarkReviewed: false };
    const none = { notes: [], tagCount: 0, collectionCount: 0, summaryCount: 0, inVisitPlan: false, plans: [] };
    const { sheet, pressed } = await open('viewer', { ...review, change, highlights: [], excerpts: [], others: none });
    expect(pressed).toEqual([words.done]);
    expect(within(sheet).getByText(words.othersNone)).toBeTruthy();
    expect(sheet.querySelector('ul')).toBeNull();
    expect(within(sheet).getByText(copy.spaces.teams.reviewVanished)).toBeTruthy();
    expect(within(sheet).queryByText(review.changeLine)).toBeNull();
  });

  it('is an editor’s to put right', async () => {
    const { sheet, pressed } = await open('editor');
    expect(pressed).toEqual([
      words.done,
      words.markReviewed,
      words.moveA11y('the troops of Honduras'),
      words.confirmA11y('the troops of Honduras'),
      words.removeA11y('the troops of Honduras'),
      'Gresham’s telegram',
      words.editTags,
      words.openPlan('Berlin'),
    ]);
    expect(within(sheet).getByText(copy.spaces.teams.reviewFooter)).toBeTruthy();
  });
});
