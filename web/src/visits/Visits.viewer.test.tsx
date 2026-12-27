// An Archives Visit as a viewer of a team reads it (PLAN's S39c): each target with its tier, its note and what leads to it,
// what each document gives the plan, and the packet to save, and nothing that would change any of it. The walk that presses
// every page as a viewer (web/e2e/roles-in-spaces.spec.ts) runs over an index whose documents lead to no target, so this
// holds what it can't reach. This file's page is in the team's space from the first.
import { act, cleanup, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { VisitPacket, VisitPlan, VisitTarget } from '../api/visits';
import { copy } from '../copy';
import { me } from '../test/notes';
import { ready, renderAt, stubServer } from '../test/renderRoute';

const desk = vi.hoisted(() => {
  const id = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
  window.history.replaceState(null, '', `/teams/${id}/visits`);
  return { id, name: 'Cuba Desk', kind: 'team' };
});
const planId = '5E30C000-0000-4000-8000-000000000001';
const visits = `/api/v1/spaces/${desk.id}/visits`;
const words = copy.visits;
const [lot, raw, stored] = ['Presidential Correspondence, Lot 66 D 204', 'Source: Current Documents', '737.00/1-161'] as const;
const college = 'National Archives at College Park';

const target = (fields: Partial<VisitTarget> & Pick<VisitTarget, 'key' | 'label'>): VisitTarget => ({
  form: 'lotFile',
  drawnFrom: [{ volumeId: 'frus1961-63v06', documentId: 'd10', citation: 'Document 10.', sourceNote: 'Source: Lot 66 D 204.', digitized: false }],
  drawnFromCount: 1,
  pointedAt: [],
  pointedAtCount: 0,
  footnoteCount: 0,
  substitute: false,
  accessLines: [],
  lots: [],
  excluded: false,
  ...fields,
});

const plan: VisitPlan = {
  id: planId,
  name: 'Berlin',
  displayName: 'Berlin',
  inquiryText: 'What did Khrushchev want?',
  projectIds: ['P1'],
  project: { id: 'P1', name: 'Berlin crisis' },
  deliverables: { includeLinks: true, includeTargets: true, includeInquiry: true, includeCitationCrib: false },
  tiers: [{ id: 'T1', label: null, displayName: 'Priority 1', order: 0, members: 1 }],
  documentCount: 2,
  indexedDocumentCount: 2,
  served: true,
  summary: '2 targets across 1 repository.',
  sections: [
    {
      heading: college,
      unplaced: false,
      links: [],
      targets: [target({ key: 'lot|66D204', label: lot, tierId: 'T1', note: 'Box 4' }), target({ key: 'r|1', label: raw, form: 'raw', excluded: true })],
    },
  ],
  storedTargets: [{ key: 'decimal|737.00/1-161', label: stored, kind: 'orphan', note: 'An orphan', excludedWhenOwn: false }],
  documents: [
    {
      key: 'frus1961-63v06/d1',
      volumeId: 'frus1961-63v06',
      documentId: 'd1',
      header: '1. Telegram',
      label: 'Document 1',
      indexed: true,
      hasSourceNote: true,
      referenceCount: 2,
      includeSource: true,
      includeExternalRefs: false,
    },
  ],
  sparsity: null,
};

const packet: VisitPacket = {
  text: '# Archives Visit packet: Berlin',
  day: '2026-11-25',
  repository: null,
  repositories: [college],
  drafts: [{ repository: college, text: '## Advance inquiry' }],
  topic: plan.inquiryText,
  topicPlaceholder: '[Describe your research topic in one or two sentences.]',
  researchQuestion: plan.inquiryText,
  deliverables: plan.deliverables,
  title: 'Berlin',
  fileName: 'Archives Visit — Berlin.pdf',
  textFileName: 'Archives Visit — Berlin.txt',
};

const server = (role: string) =>
  stubServer({
    '/readyz': ready,
    '/api/v1/auth/session': { auth: 'local', signedIn: true },
    '/api/v1/me': { ...me, userId: 'wren', displayName: 'Wren', auth: 'local', roles: ['reader'] },
    '/api/v1/me/spaces': { spaces: [{ ...desk, role }] },
    '/api/v1/pdf': { available: false },
    [visits]: { total: 1, items: [{ id: planId, name: 'Berlin', displayName: 'Berlin', documentCount: 2, indexedDocumentCount: 2 }] },
    [`${visits}/${planId}`]: plan,
    [`${visits}/${planId}/packet`]: packet,
  });

/** What can be pressed or written in within `region`, by name, in order: its links and controls. */
const offered = (region: HTMLElement) =>
  [...region.querySelectorAll<HTMLElement>('button, a[href], input, select, textarea, [contenteditable]')].map((each) => {
    const label = (each as HTMLInputElement).labels?.[0];
    // A menu's label holds the menu's choices too.
    return each.getAttribute('aria-label') ?? (each.matches('select') ? label?.firstChild : (label ?? each))?.textContent?.trim();
  });

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('an Archives Visit, for a viewer of a team', () => {
  it('has its targets, each with its tier and its note, and its documents, to be read', async () => {
    const fetch = server('viewer');
    renderAt(`/visits/${planId}`, { askSession: true });
    const user = userEvent.setup();
    await screen.findByRole('heading', { level: 2, name: college });
    const screenful = document.querySelector<HTMLElement>('.visit-editor')!;
    expect(offered(screenful)).toEqual([
      words.title,
      words.exportPacket,
      words.about,
      words.more,
      words.tabTargets,
      words.tabDocuments,
      words.repository,
      words.tier,
      words.claim,
      words.includedOnly,
      lot,
      raw,
    ]);
    expect(screen.getByText('Berlin')).toBeTruthy();
    const tiers = [...screenful.querySelectorAll('.visit-tier-text')].map((tier) => tier.textContent);
    expect(tiers).toEqual([`${words.tierOf(lot)}: Priority 1`, `${words.tierOf(raw)}: ${words.unprioritized}`, `${words.tierOf(stored)}: ${words.unprioritized}`]);
    for (const line of ['Box 4', words.excluded, 'An orphan']) expect(screen.getByText(line)).toBeTruthy();

    await user.click(screen.getByRole('radio', { name: words.tabDocuments }));
    const documents = screen.getByRole('list', { name: words.tabDocuments });
    expect(offered(documents)).toEqual([words.open]);
    const halves = [...documents.querySelectorAll('.meta')].map((line) => line.textContent);
    expect(halves).toContain('Archival source');
    expect(halves.filter((half) => half?.endsWith('(switched off)'))).toHaveLength(1);
    expect(fetch.mock.calls.filter(([, init]) => init?.method && init.method !== 'GET')).toEqual([]);
  });

  it('has its packet to save, its topic read and none of what it includes to choose', async () => {
    server('viewer');
    renderAt(`/visits/${planId}`, { askSession: true });
    await userEvent.click(await screen.findByRole('button', { name: words.exportPacket }));
    const sheet = await screen.findByRole('dialog', { name: words.packetTitle });
    await within(sheet).findByText(packet.text!);
    expect(offered(sheet)).toEqual([words.packetScope, college, words.packetSaveText, words.done]);
    expect(within(sheet).getByText('What did Khrushchev want?')).toBeTruthy();
  });

  it('has nothing in its menus but its copies, which change nothing here (S39b)', async () => {
    server('viewer');
    const { router } = renderAt('/visits', { askSession: true });
    const copies = [copy.copies.copyTo, copy.copies.sendTo];
    await userEvent.click(await screen.findByRole('button', { name: words.rowMenu('Berlin') }));
    expect(screen.getAllByRole('menuitem').map((item) => item.textContent)).toEqual(copies);
    await userEvent.keyboard('{Escape}');
    await act(() => router.navigate({ to: '/visits/$planId', params: { planId } }));
    await userEvent.click(await screen.findByRole('button', { name: words.more }));
    expect(screen.getAllByRole('menuitem').map((item) => item.textContent)).toEqual(copies);
  });

  it('is an editor’s to change', async () => {
    server('editor');
    renderAt(`/visits/${planId}`, { askSession: true });
    await screen.findByRole('heading', { level: 2, name: college });
    const names = offered(document.querySelector<HTMLElement>('.visit-editor')!);
    for (const name of [words.nameA11y, words.more, `${words.tierOf(lot)}: Priority 1`, words.targetMenu(lot), words.targetMenu(stored)]) expect(names).toContain(name);
  });
});
