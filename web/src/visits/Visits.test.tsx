import { cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, onTestFinished, vi } from 'vitest';
import type { VisitPlan, VisitPlanItem, VisitTarget } from '../api/visits';
import { copy } from '../copy';
import { hearing, said } from '../test/access';
import { ownClock, passes, theirClock } from '../test/clock';
import { framesPass, gate } from '../test/held';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { sent } from '../test/notes';
import { typedIn } from '../test/saving';
import { fieldKey } from '../shell/unsaved';
import { visitRowLine } from './VisitsScreen';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
const planId = '5E30C000-0000-4000-8000-000000000001';

function item(fields: Partial<VisitPlanItem> & Pick<VisitPlanItem, 'id' | 'displayName'>): VisitPlanItem {
  return { name: fields.displayName, documentCount: 0, indexedDocumentCount: 0, ...fields };
}

function target(fields: Partial<VisitTarget> & Pick<VisitTarget, 'key' | 'label'>): VisitTarget {
  return {
    form: 'lotFile',
    drawnFrom: [
      {
        volumeId: 'frus1961-63v06',
        documentId: 'd10',
        citation: '_Foreign Relations of the United States_, 1961–1963, Volume VI, Document 10.',
        sourceNote: 'Source: Department of State, Presidential Correspondence: Lot 66 D 204.',
        digitized: false,
      },
    ],
    drawnFromCount: 1,
    pointedAt: [],
    pointedAtCount: 0,
    footnoteCount: 0,
    substitute: false,
    accessLines: [],
    lots: [],
    excluded: false,
    ...fields,
  };
}

function plan(fields: Partial<VisitPlan> = {}): VisitPlan {
  return {
    id: planId,
    name: 'Berlin',
    displayName: 'Berlin',
    inquiryText: 'What did Khrushchev want?',
    projectIds: ['P1'],
    project: { id: 'P1', name: 'Berlin crisis' },
    deliverables: { includeLinks: true, includeTargets: true, includeInquiry: true, includeCitationCrib: false },
    tiers: [{ id: 'T1', label: null, displayName: 'Priority 1', order: 0, members: 0 }],
    documentCount: 2,
    indexedDocumentCount: 2,
    served: true,
    summary: '2 targets across 1 repository.',
    sections: [
      {
        heading: 'National Archives at College Park',
        unplaced: false,
        links: [{ label: 'Visit planning', url: 'https://www.archives.gov/college-park' }],
        targets: [target({ key: 'lot|66D204', label: 'Presidential Correspondence, Lot 66 D 204, RG 59, Department of State', recordsLine: 'RG 59 · Lot files · NAID 1' })],
      },
      {
        heading: 'Confirm before you travel',
        unplaced: true,
        links: [],
        targets: [target({ key: 'r|Source: Current Documents', label: 'Source: Current Documents', form: 'raw' })],
      },
    ],
    storedTargets: [
      { key: 'decimal|737.00/1-161', label: '737.00/1-161', kind: 'orphan', note: 'An orphan', excludedWhenOwn: false },
    ],
    documents: [
      {
        key: 'frus1961-63v06/d1',
        volumeId: 'frus1961-63v06',
        documentId: 'd1',
        header: '1. Telegram From the Embassy in the Soviet Union',
        label: 'Document 1',
        volumeTitle: 'Kennedy-Khrushchev Exchanges',
        indexed: true,
        hasSourceNote: true,
        referenceCount: 0,
        includeSource: true,
        includeExternalRefs: true,
      },
      {
        key: 'frus1961-63v06/d10',
        volumeId: 'frus1961-63v06',
        documentId: 'd10',
        label: 'Document 10',
        indexed: true,
        includeSource: false,
        includeExternalRefs: false,
        hasSourceNote: false,
        referenceCount: 2,
      },
    ],
    sparsity: { withReferences: 12, indexed: 393 },
    ...fields,
  };
}

const server = (answers: Record<string, unknown> = {}) =>
  stubServer({ '/readyz': ready, '/api/v1/me': me, '/api/v1/me/visits': { total: 0, items: [] }, ...answers });

describe('the Archives Visits list', () => {
  it('lists each plan with the kit’s count or its documents’, the day it changed, and its amber coverage', async () => {
    const items = [
      item({ id: planId, displayName: 'Berlin', documentCount: 3, indexedDocumentCount: 2, summary: '2 targets · 1 repository', lastModified: '2026-11-25T12:00:00Z' }),
      item({ id: 'X', displayName: 'Untitled Archives Visit', name: '' }),
    ];
    expect(visitRowLine(items[0]!)).toBe('2 targets · 1 repository · Modified Nov 25, 2026');
    expect(visitRowLine(items[1]!)).toBe('0 documents');
    server({ '/api/v1/me/visits': { total: 2, items } });
    renderAt('/visits');
    const list = await screen.findByRole('list', { name: 'Archives Visits' });
    expect(within(list).getAllByRole('link').map((link) => link.textContent)).toEqual(['Berlin', 'Untitled Archives Visit']);
    expect(screen.getByText('2 of 3 documents indexed on this server').classList.contains('warning')).toBe(true);
    expect(screen.getByRole('navigation', { name: 'Research' }).textContent).toContain('Archives Visits');
  });

  it('makes a plan with New Archives Visit and opens its editor', async () => {
    const stub = server({ 'POST /api/v1/me/visits': plan({ name: '', displayName: 'Untitled Archives Visit', sections: [], documents: [] }), [`/api/v1/me/visits/${planId}`]: plan() });
    renderAt('/visits');
    await userEvent.click(await screen.findByRole('button', { name: 'New Archives Visit' }));
    await screen.findByRole('textbox', { name: 'Archives Visit name' });
    const posted = stub.mock.calls.find(([url, init]) => String(url).endsWith('/api/v1/me/visits') && init?.method === 'POST');
    expect(sent(posted?.[1]).token).toBe('t');
  });
});

describe('an Archives Visit deleted from the list', () => {
  it('is said, the focus on the menu of the row that took its place (S36c)', async () => {
    let items = [item({ id: planId, displayName: 'Berlin' }), item({ id: 'X', displayName: 'Cuba' })];
    server({
      '/api/v1/me/visits': () => ({ total: items.length, items }),
      [`DELETE /api/v1/me/visits/${planId}`]: () => {
        items = items.slice(1);
        return null;
      },
    });
    const unsaved = typedIn(fieldKey('visitPlan', planId, 'name'), fieldKey('visitPlan', planId, 'inquiryText'), fieldKey('visitPlan', 'X', 'name'));
    renderAt('/visits');
    await userEvent.click(await screen.findByRole('button', { name: 'Actions for Berlin' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Delete' }));
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete this Archives Visit?' })).getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(screen.queryByRole('link', { name: 'Berlin' })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Actions for Cuba' })));
    await waitFor(() => expect(said()).toBe('Deleted Berlin.'));
    // What was typed in it, and wasn't saved, goes with it.
    expect(unsaved()).toEqual([fieldKey('visitPlan', 'X', 'name')]);
  });
});

describe('an Archives Visit renamed from the list', () => {
  it('sets aside a name typed in its editor before that wasn’t saved, and then lets go of it, and of nothing else; and so does no name left empty', async () => {
    let name = 'Berlin';
    const setAside: string[][] = [];
    server({
      '/api/v1/me/visits': () => ({ total: 1, items: [item({ id: planId, name, displayName: name })] }),
      [`PATCH /api/v1/me/visits/${planId}`]: (_: URL, init?: RequestInit) => {
        setAside.push(unsaved.setAside());
        name = (sent(init).body as { name: string }).name.trim() || name;
        return plan({ name, displayName: name });
      },
    });
    const [typedAsName, typedAsTopic] = [fieldKey('visitPlan', planId, 'name'), fieldKey('visitPlan', planId, 'inquiryText')];
    const unsaved = typedIn(typedAsName, typedAsTopic);
    renderAt('/visits');
    const renames = async (to: string) => {
      await userEvent.click(await screen.findByRole('button', { name: `Actions for ${name}` }));
      await userEvent.click(screen.getByRole('menuitem', { name: 'Rename' }));
      const dialog = within(await screen.findByRole('dialog', { name: 'Rename Archives Visit' }));
      await userEvent.clear(dialog.getByRole('textbox', { name: 'Name' }));
      if (to) await userEvent.type(dialog.getByRole('textbox', { name: 'Name' }), to);
      await userEvent.click(dialog.getByRole('button', { name: 'Save' }));
      await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    };
    await renames('');
    expect(unsaved()).toEqual([typedAsName, typedAsTopic]);
    await renames('Vienna');
    expect(await screen.findByRole('link', { name: 'Vienna' })).toBeTruthy();
    expect([unsaved(), setAside]).toEqual([[typedAsTopic], [[], [typedAsName]]]);
  });
});

describe('an Archives Visit’s editor', () => {
  it('draws the sections in the server’s order with their links, each target’s lines, and the stored targets', async () => {
    server({ [`/api/v1/me/visits/${planId}`]: plan() });
    renderAt(`/visits/${planId}`);
    expect(await screen.findByRole('heading', { level: 2, name: 'National Archives at College Park' })).toBeTruthy();
    expect(screen.getAllByRole('heading', { level: 2 }).map((heading) => heading.textContent)).toEqual([
      'National Archives at College Park',
      'Confirm before you travel',
      'Stored targets',
    ]);
    expect(screen.getByRole('link', { name: 'Visit planning' }).getAttribute('href')).toBe('https://www.archives.gov/college-park');
    expect(screen.getByText('2 targets across 1 repository.')).toBeTruthy();
    expect(screen.getAllByText('1 document published from this file')).toHaveLength(2);
    expect(screen.getByText('An orphan')).toBeTruthy();
    expect(screen.getByText(/^None of this plan’s documents leads to this target on this server\./)).toBeTruthy();
    // The way back is to another page than this one, and isn't given as the current page (S36c).
    const back = within(screen.getByRole('navigation', { name: 'Archives Visits' })).getByRole('link', { name: 'Archives Visits' });
    expect(back.getAttribute('href')).toBe('/visits');
    expect(back.getAttribute('aria-current')).toBeNull();
    // A target's seedings open under its label, the citation's series title in italics.
    const label = screen.getByRole('button', { name: 'Presidential Correspondence, Lot 66 D 204, RG 59, Department of State' });
    expect(label.getAttribute('aria-expanded')).toBe('false');
    await userEvent.click(label);
    expect(label.getAttribute('aria-expanded')).toBe('true');
    expect(screen.getByRole('heading', { level: 3, name: 'Published from this file: 1 document' })).toBeTruthy();
    expect(screen.queryByRole('button', { name: /^Show all/ })).toBeNull();
    expect(screen.getAllByText('Foreign Relations of the United States')[0]?.tagName).toBe('EM');
  });

  /** A lot with `count` documents and ten citations, in nine footnotes, of which the plan’s answer carries the first eight each. */
  const seedings = (count: number) => {
    const drawnFrom = Array.from({ length: count }, (_, place) => ({
      volumeId: 'frus1961-63v06',
      documentId: `d${place + 1}`,
      citation: `Document ${place + 1}.`,
      sourceNote: 'Source: Lot 66 D 204.',
      digitized: false,
    }));
    const pointedAt = Array.from({ length: 10 }, (_, place) => ({
      volumeId: 'frus1961-63v06',
      documentId: 'd20',
      line: `Document 20, footnote ${place + 1}`,
      rawText: 'Lot 66 D 204.',
      inherited: false,
    }));
    return { key: 'lot|66D204', drawnFrom, pointedAt };
  };
  const withSeedings = (count: number, fields: Partial<VisitPlan> = {}) => {
    const { drawnFrom, pointedAt } = seedings(count);
    const held = plan(fields);
    held.sections[0]!.targets[0] = {
      ...held.sections[0]!.targets[0]!,
      drawnFrom: drawnFrom.slice(0, 8),
      drawnFromCount: count,
      pointedAt: pointedAt.slice(0, 8),
      pointedAtCount: 10,
      footnoteCount: 9,
    };
    return held;
  };
  const lot = 'Presidential Correspondence, Lot 66 D 204, RG 59, Department of State';

  it('lists every document behind a target once asked, the focus going on from the eighth, and keeps the list whole (S38a)', async () => {
    const asked: string[] = [];
    server({
      [`/api/v1/me/visits/${planId}`]: withSeedings(12),
      [`/api/v1/me/visits/${planId}/targets`]: (url: URL) => {
        asked.push(url.search);
        return seedings(12);
      },
    });
    renderAt(`/visits/${planId}`);
    expect(await screen.findByText('12 documents published from this file · cited in 9 footnotes')).toBeTruthy();
    await userEvent.click(screen.getByRole('button', { name: lot }));
    const list = (heading: string) => within(screen.getByRole('heading', { level: 3, name: heading }).nextElementSibling as HTMLElement);
    const documents = () => list('Published from this file: 12 documents').getAllByRole('link').map((link) => link.textContent);
    const citations = () => list('Cited in 9 footnotes, not printed').getAllByRole('link').map((link) => link.textContent);
    expect(documents()).toEqual(['1', '2', '3', '4', '5', '6', '7', '8'].map((place) => `Document ${place}.`));
    expect(citations()).toHaveLength(8);
    await userEvent.click(screen.getByRole('button', { name: 'Show all 12 documents' }));
    await waitFor(() => expect(documents()).toHaveLength(12));
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('link', { name: 'Document 9.' })));
    expect(screen.queryByRole('button', { name: 'Show all 12 documents' })).toBeNull();
    // The other list, which came with it, waits for its own button; and neither is asked for twice.
    expect(citations()).toHaveLength(8);
    await userEvent.click(screen.getByRole('button', { name: 'Show all 10 citations' }));
    await waitFor(() => expect(citations()).toHaveLength(10));
    await userEvent.click(screen.getByRole('button', { name: lot }));
    await userEvent.click(screen.getByRole('button', { name: lot }));
    expect(documents()).toHaveLength(12);
    expect(citations()).toHaveLength(10);
    expect(asked).toEqual(['?key=lot%7C66D204']);
  });

  it('reads a list opened whole again once the plan’s documents change, and not for a tier (S38a)', async () => {
    const answers = [seedings(12), seedings(11)];
    let asked = 0;
    const off = withSeedings(11);
    off.documents[0] = { ...off.documents[0]!, includeSource: false };
    const tiered = withSeedings(12);
    tiered.sections[0]!.targets[0]!.tierId = 'T1';
    server({
      [`/api/v1/me/visits/${planId}`]: withSeedings(12),
      [`/api/v1/me/visits/${planId}/targets`]: () => answers[asked++],
      [`PATCH /api/v1/me/visits/${planId}/targets`]: tiered,
      [`PATCH /api/v1/me/visits/${planId}/documents`]: off,
    });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: lot }));
    await userEvent.click(screen.getByRole('button', { name: 'Show all 12 documents' }));
    await screen.findByRole('link', { name: 'Document 12.' });
    await userEvent.click(screen.getByRole('button', { name: `Tier of ${lot}: Set tier` }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Priority 1' }));
    await screen.findByRole('button', { name: `Tier of ${lot}: Priority 1` });
    expect(asked).toBe(1);
    await userEvent.click(screen.getByRole('radio', { name: 'Documents' }));
    await userEvent.click(screen.getByRole('checkbox', { name: 'Archival source' }));
    await waitFor(() => expect((screen.getByRole('checkbox', { name: 'Archival source' }) as HTMLInputElement).checked).toBe(false));
    await userEvent.click(screen.getByRole('radio', { name: 'Targets' }));
    await userEvent.click(screen.getByRole('button', { name: lot }));
    await waitFor(() => expect(screen.queryByRole('link', { name: 'Document 12.' })).toBeNull());
    expect(screen.getByRole('link', { name: 'Document 11.' })).toBeTruthy();
    expect(asked).toBe(2);
  });

  it('says why a list could not be read whole, and offers it again (S38a)', async () => {
    const answers: unknown[] = [new ProblemAnswer(503, 'INDEX_NOT_READY', 'This server is still opening its index.'), seedings(12)];
    server({ [`/api/v1/me/visits/${planId}`]: withSeedings(12), [`/api/v1/me/visits/${planId}/targets`]: () => answers.shift() });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: lot }));
    const button = screen.getByRole('button', { name: 'Show all 12 documents' });
    await userEvent.click(button);
    expect((await screen.findByRole('alert')).textContent).toBe('This server is still opening its index.');
    expect(document.activeElement).toBe(button);
    await userEvent.click(button);
    await screen.findByRole('link', { name: 'Document 12.' });
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('says how to ask for the records still at the Department of State once, and which file has a copy, the mark for the eye alone (S38a)', async () => {
    const held = plan();
    const first = held.sections[0]!.targets[0]!;
    held.sections[0] = {
      heading: 'Still at the Department of State',
      unplaced: false,
      note: 'The Department has not sent these records to the National Archives.',
      links: [],
      targets: [
        { ...first, substitute: true, drawnFrom: [{ ...first.drawnFrom[0]!, digitized: true }, { ...first.drawnFrom[0]!, documentId: 'd11' }], drawnFromCount: 2 },
      ],
    };
    server({ [`/api/v1/me/visits/${planId}`]: held });
    renderAt(`/visits/${planId}`);
    const heading = await screen.findByRole('heading', { level: 2, name: 'Still at the Department of State' });
    expect(heading.nextElementSibling?.textContent).toBe('The Department has not sent these records to the National Archives.');
    const line = screen.getByText(/^Some of these records are digitized or on microfilm\./);
    expect(line.textContent).toMatch(/^⇄ Some of these records/);
    expect(line.querySelector('[aria-hidden="true"]')?.textContent).toBe('⇄ ');
    await userEvent.click(screen.getByRole('button', { name: lot }));
    // Of the two documents, the one whose file has a copy says so.
    const marked = screen.getAllByText('Digitized or on microfilm');
    expect(marked).toHaveLength(1);
    expect(marked[0]!.closest('li')?.querySelector('a')?.getAttribute('href')).toBe('/doc/frus1961-63v06/d10');
    expect(marked[0]!.querySelector('[aria-hidden="true"]')?.textContent).toBe('⇄ ');
  });

  it('names the target a stored one is part of, its comma inside the marks, and asks before each kind goes in its own words (S38a)', async () => {
    const stored = [
      { key: 'class|740.0011', label: 'Central Decimal File 740.0011', kind: 'orphan' as const, excludedWhenOwn: false },
      { key: 'class|800.51W', label: 'Central Decimal File 800.51W', kind: 'superseded' as const, partOf: 'Central Decimal File 800.51W89', excludedWhenOwn: true },
    ];
    server({ [`/api/v1/me/visits/${planId}`]: plan({ storedTargets: stored }) });
    renderAt(`/visits/${planId}`);
    expect(await screen.findByText(/^This target is now part of “Central Decimal File 800\.51W89,” which shows its own tier, note, or exclusion\./)).toBeTruthy();
    expect(screen.getByText('You excluded it from the packet when it was a target of its own.')).toBeTruthy();
    for (const [label, message] of [
      ['Central Decimal File 740.0011', 'This deletes its tier, note, or exclusion.'],
      ['Central Decimal File 800.51W', 'This deletes its tier, note, or exclusion. “Central Decimal File 800.51W89” keeps its own.'],
    ]) {
      await userEvent.click(screen.getByRole('button', { name: `Actions for ${label}` }));
      await userEvent.click(screen.getByRole('menuitem', { name: 'Remove Stored Target' }));
      const question = await screen.findByRole('alertdialog', { name: 'Remove this stored target?' });
      expect(within(question).getByText(message!)).toBeTruthy();
      await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));
      await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    }
  });

  it('writes a target’s tier, its note and its exclusion, each the server’s answer shown', async () => {
    const tiered = plan();
    tiered.sections[0]!.targets[0] = { ...tiered.sections[0]!.targets[0]!, tierId: 'T1', note: 'Box 4', excluded: true };
    const stub = server({ [`/api/v1/me/visits/${planId}`]: plan(), [`PATCH /api/v1/me/visits/${planId}/targets`]: tiered });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Tier of Presidential Correspondence, Lot 66 D 204, RG 59, Department of State: Set tier' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Priority 1' }));
    await screen.findByRole('button', { name: 'Tier of Presidential Correspondence, Lot 66 D 204, RG 59, Department of State: Priority 1' });
    const writes = () => stub.mock.calls.filter(([url, init]) => String(url).endsWith('/targets') && init?.method === 'PATCH').map(([, init]) => sent(init).body);
    expect(writes()).toEqual([{ key: 'lot|66D204', tierId: 'T1' }]);
    expect(screen.getByText('Excluded from the exported packet')).toBeTruthy();

    await userEvent.click(screen.getByRole('button', { name: 'Actions for Presidential Correspondence, Lot 66 D 204, RG 59, Department of State' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Edit Note…' }));
    const dialog = await screen.findByRole('dialog', { name: 'Target Note' });
    const field = within(dialog).getByRole('textbox', { name: 'Note' });
    expect((field as HTMLInputElement).value).toBe('Box 4');
    await userEvent.clear(field);
    await userEvent.type(field, 'Box 5{Enter}');
    await waitFor(() => expect(writes()).toContainEqual({ key: 'lot|66D204', note: 'Box 5' }));

    await userEvent.click(screen.getByRole('button', { name: 'Actions for Presidential Correspondence, Lot 66 D 204, RG 59, Department of State' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Include in Packet' }));
    await waitFor(() => expect(writes()).toContainEqual({ key: 'lot|66D204', included: true }));
  });

  it('reads the plan again where a change of it was answered without its targets, as the server put another index in place', async () => {
    const without = { served: false, indexedDocumentCount: 0, summary: null, sections: [], sparsity: null };
    let made = false;
    const stub = server({
      [`/api/v1/me/visits/${planId}`]: () => plan(made ? { name: 'Berlin, 1961' } : {}),
      [`PATCH /api/v1/me/visits/${planId}`]: () => {
        made = true;
        return plan({ name: 'Berlin, 1961', ...without });
      },
    });
    renderAt(`/visits/${planId}`);
    const name = await screen.findByRole<HTMLInputElement>('textbox', { name: 'Archives Visit name' });
    await userEvent.type(name, ', 1961{Enter}');
    await waitFor(() => expect(name.dataset['unsaved']).toBe('false'));
    expect(await screen.findByRole('heading', { name: 'National Archives at College Park' })).toBeTruthy();
    expect(screen.queryByText(copy.visits.noIndex)).toBeNull();
    const reads = () => stub.mock.calls.filter(([url, init]) => String(url).endsWith(`/visits/${planId}`) && (init?.method ?? 'GET') === 'GET').length;
    expect([name.value, reads()]).toEqual(['Berlin, 1961', 2]);
  });

  it.each([1, 2])('reads it until that has an index too, where the server is putting it in place still, after %i changes', async (changes) => {
    ownClock();
    onTestFinished(theirClock);
    let [asked, swaps] = [0, false];
    server({
      [`/api/v1/me/visits/${planId}`]: () => {
        asked += 1;
        return swaps ? new ProblemAnswer(503, 'NOT_READY', 'No index is being served.') : plan();
      },
      [`PATCH /api/v1/me/visits/${planId}`]: plan({ served: false, indexedDocumentCount: 0, sections: [], sparsity: null }),
    });
    renderAt(`/visits/${planId}`);
    const name = await screen.findByRole<HTMLInputElement>('textbox', { name: 'Archives Visit name' });
    swaps = true;
    for (let change = 1; change <= changes; change += 1) {
      fireEvent.change(name, { target: { value: `Berlin, 196${change}` } });
      fireEvent.blur(name);
      await passes(1_000);
    }
    expect([asked, screen.queryByText(copy.visits.noIndex) !== null]).toEqual([1 + changes, true]);
    await passes(3_000);
    swaps = false;
    await passes(6_000);
    expect(screen.getByRole('heading', { name: 'National Archives at College Park' })).toBeTruthy();
    expect(screen.queryByText(copy.visits.noIndex)).toBeNull();
    await passes(60_000);
    expect(asked).toBe(3 + changes);
  });

  it('narrows the list by its filters, and says so with a way to clear them', async () => {
    server({ [`/api/v1/me/visits/${planId}`]: plan() });
    renderAt(`/visits/${planId}`);
    await userEvent.selectOptions(await screen.findByRole('combobox', { name: 'Named In' }), 'Footnotes');
    expect(screen.getByText('No targets match the current filters.')).toBeTruthy();
    // Both buttons that clear them go with the filters, the bar's and the empty list's, so the first filter takes the focus (S36c).
    const repository = screen.getByRole('combobox', { name: 'Repository' });
    await userEvent.click(screen.getAllByRole('button', { name: 'Clear Filters' })[0]!);
    expect(screen.getByRole('heading', { level: 2, name: 'Confirm before you travel' })).toBeTruthy();
    expect(document.activeElement).toBe(repository);
    await userEvent.selectOptions(screen.getByRole('combobox', { name: 'Named In' }), 'Footnotes');
    await userEvent.click(screen.getAllByRole('button', { name: 'Clear Filters' })[1]!);
    expect(document.activeElement).toBe(repository);
    await userEvent.selectOptions(screen.getByRole('combobox', { name: 'Repository' }), 'Confirm before you travel');
    expect(screen.queryByRole('heading', { level: 2, name: 'National Archives at College Park' })).toBeNull();
  });

  it('says how many targets its filters leave, and nothing once they are cleared (S36c)', async () => {
    server({ [`/api/v1/me/visits/${planId}`]: plan() });
    const heard = hearing();
    renderAt(`/visits/${planId}`);
    const claim = async () => userEvent.selectOptions(await screen.findByRole('combobox', { name: 'Named In' }), 'Footnotes');
    await claim();
    await waitFor(() => expect(heard).toEqual(['No matches found.']), { timeout: 2_000 });
    await userEvent.click(screen.getAllByRole('button', { name: 'Clear Filters' })[0]!);
    await new Promise((resolve) => setTimeout(resolve, 900));
    expect(heard).toEqual(['No matches found.']);
    await claim();
    await waitFor(() => expect(heard).toEqual(['No matches found.', 'No matches found.']), { timeout: 2_000 });
  });

  it('asks before Re-seed from Project replaces a topic, and writes the question on its yes', async () => {
    const stub = server({
      [`/api/v1/me/visits/${planId}`]: plan(),
      [`POST /api/v1/me/visits/${planId}/reseed`]: { topic: 'needsConfirmation', question: 'Why Vienna?', current: 'What did Khrushchev want?', added: 1, plan: plan() },
      [`PATCH /api/v1/me/visits/${planId}`]: () => {
        expect(unsaved.setAside()).toEqual([topic]);
        return plan({ inquiryText: 'Why Vienna?' });
      },
    });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'More' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Re-seed from Project' }));
    const dialog = await screen.findByRole('alertdialog', { name: 'Replace the inquiry topic?' });
    expect(within(dialog).getByText('“Why Vienna?”')).toBeTruthy();
    expect(document.activeElement).toBe(within(dialog).getByRole('button', { name: 'Keep Current Topic' }));
    // Another topic typed in the packet's sheet before, and not saved, gives way to it.
    const topic = fieldKey('visitPlan', planId, 'inquiryText');
    const unsaved = typedIn(topic);
    expect(unsaved()).toEqual([topic]);
    await userEvent.click(within(dialog).getByRole('button', { name: 'Replace Topic' }));
    await waitFor(() =>
      expect(stub.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body)).toEqual([{ inquiryText: 'Why Vienna?' }]),
    );
    await waitFor(() => expect(unsaved()).toEqual([]));
  });

  it('keeps a topic typed in the packet’s sheet that isn’t saved where Re-seed from Project fills in one that was empty', async () => {
    server({
      [`/api/v1/me/visits/${planId}`]: plan({ inquiryText: '' }),
      [`POST /api/v1/me/visits/${planId}/reseed`]: { topic: 'filled', added: 1, plan: plan({ inquiryText: 'Why Vienna?' }) },
    });
    renderAt(`/visits/${planId}`);
    const topic = fieldKey('visitPlan', planId, 'inquiryText');
    const unsaved = typedIn(topic);
    await userEvent.click(await screen.findByRole('button', { name: 'More' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Re-seed from Project' }));
    expect(await screen.findByText(copy.visits.topicFilled)).toBeTruthy();
    expect(unsaved()).toEqual([topic]);
  });

  it('says a plan is seeded again where its topic stands, which no line of the page says (S36c)', async () => {
    server({ [`/api/v1/me/visits/${planId}`]: plan(), [`POST /api/v1/me/visits/${planId}/reseed`]: { topic: 'unchanged', added: 1, plan: plan() } });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'More' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Re-seed from Project' }));
    await waitFor(() => expect(said()).toBe('The plan is seeded from the project again.'));
  });

  it('offers no Re-seed from Project once the plan’s project is gone', async () => {
    server({ [`/api/v1/me/visits/${planId}`]: plan({ project: null }) });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'More' }));
    expect(screen.getAllByRole('menuitem').map((entry) => entry.textContent)).toEqual(['Priority Tiers…', 'Duplicate', 'Delete']);
  });

  it('lists the seeds with their two switches, or the caption where a half is absent', async () => {
    const stub = server({ [`/api/v1/me/visits/${planId}`]: plan(), [`PATCH /api/v1/me/visits/${planId}/documents`]: plan() });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('radio', { name: 'Documents' }));
    const list = screen.getByRole('list', { name: 'Documents' });
    expect(within(list).getByText('1. Telegram From the Embassy in the Soviet Union')).toBeTruthy();
    expect(within(list).getByText('This document’s footnotes cite no unprinted records that the app can list as targets')).toBeTruthy();
    expect(within(list).getByText('This document carries no source note')).toBeTruthy();
    expect(within(list).getByText('Contributes nothing to this plan')).toBeTruthy();
    await userEvent.click(within(list).getByRole('checkbox', { name: 'Unprinted references · 2' }));
    await waitFor(() =>
      expect(stub.mock.calls.filter(([, init]) => init?.method === 'PATCH').map(([, init]) => sent(init).body)).toEqual([
        { key: 'frus1961-63v06/d10', includeExternalRefs: true },
      ]),
    );
    expect(screen.getByText('On this server: 12 of 393 indexed documents carry such references.')).toBeTruthy();
  });

  it('offers both halves of a document this server hasn’t indexed, uncounted, and says its notes can’t be read (S38a)', async () => {
    const seed = plan().documents[1]!;
    server({
      [`/api/v1/me/visits/${planId}`]: plan({
        indexedDocumentCount: 0,
        documentCount: 2,
        documents: [
          { ...seed, indexed: false, referenceCount: 0, volumeTitle: 'Kennedy-Khrushchev Exchanges' },
          // While no index is served, nothing is known of it but its id.
          { key: 'frus1949v05/d2', volumeId: 'frus1949v05', documentId: 'd2', label: 'Document 2', includeSource: true, includeExternalRefs: true },
        ],
      }),
    });
    renderAt(`/visits/${planId}`);
    expect(
      (await screen.findByText('None of the 2 documents this plan is built from are indexed on this server, so their targets may be missing.')).classList.contains('warning'),
    ).toBe(true);
    await userEvent.click(screen.getByRole('radio', { name: 'Documents' }));
    const [unread, unknown] = within(screen.getByRole('list', { name: 'Documents' })).getAllByRole('listitem').map((row) => within(row));
    expect(unread!.getByText('Document 10')).toBeTruthy();
    expect(unread!.getByText('Kennedy-Khrushchev Exchanges')).toBeTruthy();
    expect(unread!.getByText('This volume isn’t indexed on this server, so the app can’t read this document’s notes')).toBeTruthy();
    expect(unread!.getAllByRole('checkbox').map((box) => box.parentElement?.textContent?.trim())).toEqual(['Archival source', 'Unprinted references']);
    // Its volume by its short form, since "Document 2" alone names no document.
    expect(unknown!.getByText('frus1949v05')).toBeTruthy();
    expect(unknown!.queryByText(/isn’t indexed on this server/)).toBeNull();
    expect(unknown!.getAllByRole('checkbox')).toHaveLength(2);
  });

  it('keeps the keyboard’s place as documents go, and says each that went (S36c)', async () => {
    const left = [plan({ documents: plan().documents.slice(1) }), plan({ documents: [] })];
    server({ [`/api/v1/me/visits/${planId}`]: plan(), [`DELETE /api/v1/me/visits/${planId}/documents`]: () => left.shift() });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('radio', { name: 'Documents' }));
    // Each named with its volume, since a heading or a number alone can be another volume's too (S38a).
    await userEvent.click(screen.getByRole('button', { name: 'Remove 1. Telegram From the Embassy in the Soviet Union, Kennedy-Khrushchev Exchanges' }));
    const next = screen.getByRole('button', { name: 'Remove Document 10, frus1961-63v06' });
    await waitFor(() => expect(document.activeElement).toBe(next));
    await waitFor(() => expect(said()).toBe('Removed 1. Telegram From the Embassy in the Soviet Union.'));
    // The last one leaves no list, so its tab takes the focus.
    await userEvent.click(next);
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('radio', { name: 'Documents' })));
  });

  it('gives the focus to the stored target that took the place of one removed, not to the first (S36c)', async () => {
    const stored = ['A', 'B', 'C'].map((label) => ({ key: `decimal|${label}`, label, kind: 'orphan' as const, note: `Of ${label}`, excludedWhenOwn: false }));
    server({
      [`/api/v1/me/visits/${planId}`]: plan({ storedTargets: stored }),
      [`DELETE /api/v1/me/visits/${planId}/targets`]: plan({ storedTargets: [stored[0]!, stored[2]!] }),
    });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Actions for B' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Remove Stored Target' }));
    await userEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: 'Remove Stored Target' }));
    await waitFor(() => expect(screen.queryByText('Of B')).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Actions for C' })));
  });

  it('gives the focus to the filters once the last stored target is removed, and says it went (S36c)', async () => {
    server({ [`/api/v1/me/visits/${planId}`]: plan(), [`DELETE /api/v1/me/visits/${planId}/targets`]: plan({ storedTargets: [] }) });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Actions for 737.00/1-161' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Remove Stored Target' }));
    await userEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: 'Remove Stored Target' }));
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(screen.queryByText('An orphan')).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('combobox', { name: 'Repository' }));
    await waitFor(() => expect(said()).toBe('Removed 737.00/1-161.'));
  });

  it('adds a tier in the tiers’ sheet and moves one by a step', async () => {
    const two = plan({
      tiers: [
        { id: 'T1', label: null, displayName: 'Priority 1', order: 0, members: 0 },
        { id: 'T2', label: null, displayName: 'Priority 2', order: 1, members: 0 },
      ],
    });
    const stub = server({
      [`/api/v1/me/visits/${planId}`]: plan(),
      [`POST /api/v1/me/visits/${planId}/tiers`]: two,
      [`POST /api/v1/me/visits/${planId}/tiers/T2/move`]: plan({ tiers: [{ ...two.tiers[1]!, order: 0 }, { ...two.tiers[0]!, order: 1 }] }),
    });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'More' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Priority Tiers…' }));
    const sheet = await screen.findByRole('dialog', { name: 'Priority Tiers' });
    await userEvent.click(within(sheet).getByRole('button', { name: 'Add a priority tier' }));
    await within(sheet).findByText('Priority 2');
    await userEvent.click(within(sheet).getByRole('button', { name: 'Actions for Priority 2' }));
    expect(within(sheet).getByRole('menuitem', { name: 'Move Down' }).getAttribute('aria-disabled')).toBe('true');
    await userEvent.click(within(sheet).getByRole('menuitem', { name: 'Move Up' }));
    await waitFor(() =>
      expect(stub.mock.calls.filter(([url]) => String(url).endsWith('/move')).map(([, init]) => sent(init).body)).toEqual([{ by: -1 }]),
    );
    // Said by the sheet, where the focus stays on the tier's menu.
    await waitFor(() => expect(said()).toBe('Moved to 1 of 2.'));
    expect(document.activeElement).toBe(within(sheet).getByRole('button', { name: 'Actions for Priority 2' }));
  });

  it('counts each tier’s targets, and says what goes with one, a tier with none in words of its own (S38a)', async () => {
    const tiers = [0, 1, 1_200].map((members, order) => ({ id: `T${order}`, label: null, displayName: `Priority ${order + 1}`, order, members }));
    server({ [`/api/v1/me/visits/${planId}`]: plan({ tiers }) });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'More' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Priority Tiers…' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Priority Tiers' }));
    expect(sheet.getByText('Targets without a tier stay in Unprioritized, always listed last. An unlabeled tier reads “Priority 1.”')).toBeTruthy();
    for (const [name, members, message] of [
      ['Priority 1', '0 targets', 'It has no targets. Nothing is removed from the plan.'],
      ['Priority 2', '1 target', 'Its 1 target moves to Unprioritized. Nothing is removed from the plan.'],
      ['Priority 3', '1,200 targets', 'Its 1,200 targets move to Unprioritized. Nothing is removed from the plan.'],
    ]) {
      expect(sheet.getByText(members!)).toBeTruthy();
      await userEvent.click(sheet.getByRole('button', { name: `Actions for ${name}` }));
      await userEvent.click(sheet.getByRole('menuitem', { name: 'Delete' }));
      const question = await screen.findByRole('alertdialog', { name: `Delete “${name}”?` });
      expect(within(question).getByText(message!)).toBeTruthy();
      await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));
      await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    }
  });

  it('keeps the focus on the menu of a tier moved down, whose row goes with it, and leaves a reader who has gone on (S36c)', async () => {
    const tiers = [
      { id: 'T1', label: null, displayName: 'Priority 1', order: 0, members: 0 },
      { id: 'T2', label: null, displayName: 'Priority 2', order: 1, members: 0 },
    ];
    const turned = [{ ...tiers[1]!, order: 0 }, { ...tiers[0]!, order: 1 }];
    const second = gate();
    server({
      [`/api/v1/me/visits/${planId}`]: plan({ tiers }),
      [`POST /api/v1/me/visits/${planId}/tiers/T1/move`]: plan({ tiers: turned }),
      [`POST /api/v1/me/visits/${planId}/tiers/T2/move`]: () => second.opened.then(() => plan({ tiers })),
    });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'More' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Priority Tiers…' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Priority Tiers' }));
    await userEvent.click(sheet.getByRole('button', { name: 'Actions for Priority 1' }));
    await userEvent.click(sheet.getByRole('menuitem', { name: 'Move Down' }));
    await waitFor(() => expect(said()).toBe('Moved to 2 of 2.'));
    await waitFor(() => expect(document.activeElement).toBe(sheet.getByRole('button', { name: 'Actions for Priority 1' })));
    await userEvent.click(sheet.getByRole('button', { name: 'Actions for Priority 2' }));
    await userEvent.click(sheet.getByRole('menuitem', { name: 'Move Down' }));
    const done = sheet.getByRole('button', { name: 'Done' });
    done.focus();
    second.open();
    await waitFor(() => expect(sheet.getAllByRole('listitem').map((row) => row.dataset.tier)).toEqual(['T1', 'T2']));
    await framesPass();
    expect(document.activeElement).toBe(done);
  });

  it('gives the focus to the tier after one deleted, or to the one before where it was the last (S36c’s follow-up)', async () => {
    const tiers = [1, 2, 3].map((place) => ({ id: `T${place}`, label: null, displayName: `Priority ${place}`, order: place - 1, members: 0 }));
    server({
      [`/api/v1/me/visits/${planId}`]: plan({ tiers }),
      [`DELETE /api/v1/me/visits/${planId}/tiers/T2`]: plan({ tiers: [tiers[0]!, tiers[2]!] }),
      [`DELETE /api/v1/me/visits/${planId}/tiers/T3`]: plan({ tiers: [tiers[0]!] }),
    });
    renderAt(`/visits/${planId}`);
    await userEvent.click(await screen.findByRole('button', { name: 'More' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Priority Tiers…' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Priority Tiers' }));
    for (const [gone, next] of [
      ['Priority 2', 'Priority 3'],
      ['Priority 3', 'Priority 1'],
    ]) {
      await userEvent.click(sheet.getByRole('button', { name: `Actions for ${gone}` }));
      await userEvent.click(sheet.getByRole('menuitem', { name: 'Delete' }));
      const question = within(await screen.findByRole('alertdialog', { name: `Delete “${gone}”?` }));
      await userEvent.click(question.getByRole('button', { name: 'Delete Tier' }));
      await waitFor(() => expect(sheet.queryByText(gone!)).toBeNull());
      await waitFor(() => expect(document.activeElement).toBe(sheet.getByRole('button', { name: `Actions for ${next}` })));
    }
  });
});
