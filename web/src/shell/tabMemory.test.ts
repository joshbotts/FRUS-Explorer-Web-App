// What a page keeps for the session in its own memory alone, over the reader's way to another space and back (PLAN's S39a):
// Search's checklist and the lists Search Within holds are as they left them, each space's its own, and a reload ends them as
// it always has. Each page here is the modules loaded anew, as a page's are, at the address of its space.
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

const cuba = '/teams/team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061/search';

/** A page at `address`, its modules its own. */
async function load(address = '/search') {
  window.history.replaceState(null, '', address);
  vi.resetModules();
  const { checklistStore } = await import('../search/checklist');
  const held = await import('../search/heldLists');
  const memory = await import('./tabMemory');
  return { checklist: checklistStore, ...held, ...memory };
}

beforeEach(() => window.sessionStorage.clear());
afterEach(() => {
  window.sessionStorage.clear();
  window.history.replaceState(null, '', '/');
  vi.resetModules();
});

const treaties = { keywords: 'treaties', phrase: 'secret annex' };

describe('what a page keeps for the session alone', () => {
  it('is as the reader left it as they come back from another space, whose page has its own', async () => {
    const page = await load();
    page.checklist.setOn(true, treaties);
    page.checklist.mark('v/a');
    page.checklist.markPage(['v/b', 'v/c']);
    page.checklist.opened('v/d');
    const within = page.holdList(treaties, ['v/a'], { id: 'H1', recordedAt: '2026-12-26T00:00:00Z' } as never);
    page.keepMembers(within, 'digest');
    page.keepMemories();

    const team = await load(cuba);
    expect(team.checklist.get().on).toBe(false);
    expect(team.heldList(within).reviewed).toEqual([]);
    team.checklist.setOn(true, { keywords: 'canal' });
    team.keepMemories();

    const back = await load();
    expect(back.checklist.get()).toEqual(page.checklist.get());
    expect(back.checklist.get().marks.keys.size).toBe(3);
    expect(back.heldList(within)).toEqual(page.heldList(within));
    expect(back.heldList(within)).toMatchObject({ reviewed: ['v/a'], anchor: { id: 'H1' }, members: 'digest' });
    expect((await load(cuba)).checklist.get().anchor?.query).toBe('canal');

    // Taken up once, so that a reload has none of it.
    const reloaded = await load();
    expect(reloaded.checklist.get().on).toBe(false);
    expect(reloaded.heldList(within).reviewed).toEqual([]);
    expect(window.sessionStorage).toHaveLength(0);
  });

  it('is kept nowhere where there is none, or once the page has come back with it itself', async () => {
    const page = await load();
    page.keepMemories();
    expect(window.sessionStorage).toHaveLength(0);
    page.checklist.setOn(true, treaties);
    page.keepMemories();
    expect(window.sessionStorage).toHaveLength(1);
    page.dropMemories();
    expect(window.sessionStorage).toHaveLength(0);
  });

  it('goes with the page, as at a reload, where the browser keeps nothing for the tab', async () => {
    const refuse = () => {
      throw new DOMException('Denied.', 'SecurityError');
    };
    const storage = vi.spyOn(window, 'sessionStorage', 'get').mockImplementation(refuse);
    try {
      const page = await load();
      page.checklist.setOn(true, treaties);
      page.keepMemories();
      page.dropMemories();
      expect(page.checklist.get().on).toBe(true);
      expect((await load()).checklist.get().on).toBe(false);
    } finally {
      storage.mockRestore();
    }
  });
});
