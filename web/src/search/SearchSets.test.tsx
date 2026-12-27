import { onlineManager } from '@tanstack/react-query';
import { act, cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { CollectionListItem } from '../api/collections';
import type { SavedSearch, VolumeScope, WorkingCorpus } from '../api/searchSets';
import type { SearchItem, SearchResultList } from '../api/types';
import { hearing, heldOff, said } from '../test/access';
import { framesPass, gate } from '../test/held';
import { coverage, ProblemAnswer, ready, renderAt, sortChoices, stubServer } from '../test/renderRoute';
import { sent } from '../test/notes';
import { checklistStore } from './checklist';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  checklistStore.reset();
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
const talksId = '0C6B1D0E-5E2B-4E40-9A43-8E1A5D1E2F01';
const elsewhereId = '0C6B1D0E-5E2B-4E40-9A43-8E1A5D1E2F02';

function item(documentId: string, displayTitle: string): SearchItem {
  return {
    volumeId: 'frus1961-63v06',
    documentId,
    header: displayTitle,
    displayTitle,
    documentLabel: documentId,
    headerRepeatsNumber: false,
    snippet: 'the <b>treaties</b>',
    bm25Score: -1,
    isEditorialNote: false,
    isFrontMatter: false,
    subjectTagIds: [],
    userTagIds: [],
  };
}

function list(items: SearchItem[], fields: Partial<SearchResultList> = {}): SearchResultList {
  return { total: items.length, countBasis: 'exact', limit: 20, offset: 0, retainedLimit: 7500, sort: 'relevance', sortChoices, coverage, items, ...fields };
}

function saved(fields: Partial<SavedSearch> & Pick<SavedSearch, 'id' | 'name'>): SavedSearch {
  return { queryText: '', search: {}, notRecalled: [], ...fields };
}

function corpus(fields: Partial<WorkingCorpus> & Pick<WorkingCorpus, 'id' | 'name'>): WorkingCorpus {
  return {
    documentCount: 2,
    isMeaningCapture: false,
    truncationWarns: false,
    coverage: { indexedCount: 2, totalCount: 2, missingVolumeIds: [], isComplete: true },
    ...fields,
  };
}

function scope(fields: Partial<VolumeScope> & Pick<VolumeScope, 'id' | 'name'>): VolumeScope {
  return { volumeIds: [], cataloguedCount: 0, ...fields };
}

const server = (answers: Record<string, unknown> = {}) =>
  stubServer({
    '/readyz': ready,
    '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
    '/api/v1/search/inspect': { inspection: undefined },
    '/api/v1/me': me,
    '/api/v1/me/tags': { total: 0, items: [] },
    '/api/v1/me/saved-searches': { total: 0, items: [] },
    '/api/v1/me/working-corpora': { total: 0, items: [] },
    '/api/v1/me/volume-scopes': { total: 0, items: [] },
    '/api/v1/me/collections': { total: 0, items: [] },
    '/api/v1/search': list([item('d1', 'Telegram'), item('d2', 'Memorandum')]),
    ...answers,
  });

const calls = (fetch: ReturnType<typeof stubServer>, method: string, path: string) =>
  fetch.mock.calls.filter(([url, init]) => (init?.method ?? 'GET') === method && String(url).split('?')[0] === path);

describe('saved searches in Search', () => {
  it('saves the search under the name the sheet offers, its words, trimmed, and keeps Save off while the name is empty', async () => {
    const fetch = server({ 'POST /api/v1/me/saved-searches': saved({ id: 'S1', name: 'treaties' }) });
    renderAt('/search?keywords=%20treaties%20&volumeIds=frus1961-63v06');
    const save = await screen.findByRole('button', { name: 'Save this search' });
    expect(save.title).toBe('Save this search so you can quickly run it again');
    await userEvent.click(save);
    const dialog = await screen.findByRole('dialog', { name: 'Save Search' });
    const name = within(dialog).getByRole('textbox', { name: 'Name' });
    expect((name as HTMLInputElement).value).toBe('treaties');
    expect(within(dialog).getByText('Query').closest('p')?.textContent).toBe('Query  treaties ');
    await userEvent.clear(name);
    await userEvent.type(name, '   ');
    expect(heldOff(within(dialog).getByRole('button', { name: 'Save' }))).toBe(true);
    await userEvent.type(name, 'Treaty talks ');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    const [, init] = calls(fetch, 'POST', '/api/v1/me/saved-searches')[0]!;
    expect(sent(init).body).toEqual({ name: 'Treaty talks', search: 'keywords=+treaties+&volumeIds=frus1961-63v06' });
    expect(document.activeElement).toBe(save);
    await waitFor(() => expect(said()).toBe('Saved Treaty talks.'));
  });

  it('says what it means that a search it would save filters by a tag the user does not have, with no id (S38a)', async () => {
    const gone = 'C0000000-0000-4000-8000-000000000001';
    const refusal = new ProblemAnswer(404, 'TAG_NOT_FOUND', `You have no tag with the id ${gone}.`);
    server({ '/api/v1/search': refusal, 'POST /api/v1/me/saved-searches': refusal });
    renderAt(`/search?keywords=treaties&userTagIds=${gone}`);
    await userEvent.click(await screen.findByRole('button', { name: 'Save this search' }));
    const dialog = await screen.findByRole('dialog', { name: 'Save Search' });
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    expect((await within(dialog).findByRole('alert')).textContent).toBe(
      'This search filters by a tag that has been deleted or belongs to someone else, so it finds nothing. Clear the Tags filter to search without it.',
    );
  });

  it('turns Save this search off for a search with no words, as the Mac’s button is', async () => {
    server();
    renderAt('/search?keywords=%20');
    expect(heldOff((await screen.findByRole('button', { name: 'Save this search' })))).toBe(true);
  });

  it('lists the saved searches, says what each run has gained, and recalls one inside the corpus applied, stamping its run', async () => {
    const fetch = server({
      '/api/v1/me/saved-searches': {
        total: 3,
        items: [
          saved({ id: 'S1', name: 'Treaties', queryText: 'treaties', search: { keywords: ['treaties'], includeNotes: ['false'] }, lastRunAt: '2026-10-24T00:00:00Z' }),
          saved({ id: 'S2', name: 'Canal', queryText: 'canal', lastRunAt: '2026-10-24T00:00:00Z', notRecalled: ['booleanMode', 'subjectRef'] }),
          saved({ id: 'S3', name: 'Never run' }),
        ],
      },
      'POST /api/v1/me/saved-searches/S1/freshness': { newResults: 1234, savedSearch: saved({ id: 'S1', name: 'Treaties' }) },
      'POST /api/v1/me/saved-searches/S2/freshness': { savedSearch: saved({ id: 'S2', name: 'Canal' }) },
      'POST /api/v1/me/saved-searches/S1/run': saved({ id: 'S1', name: 'Treaties' }),
    });
    const { router } = renderAt(`/search?keywords=canal&workingCorpusId=${talksId}&sort=dateAscending&offset=20`);
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const dialog = await screen.findByRole('dialog', { name: 'Saved Searches' });
    const rows = within(within(dialog).getByRole('list', { name: 'Saved Searches' })).getAllByRole('listitem');
    await waitFor(() => expect(within(rows[0]!).getByText('+1,234 since last run')).toBeTruthy());
    expect(within(rows[0]!).getByText('NEW')).toBeTruthy();
    expect(within(rows[1]!).queryByText('NEW')).toBeNull();
    expect(within(rows[1]!).getByText('Runs here without what only the Mac’s search sets: any of the words, a topic.')).toBeTruthy();
    // A search never run is counted by nothing.
    expect(calls(fetch, 'POST', '/api/v1/me/saved-searches/S3/freshness')).toHaveLength(0);

    await userEvent.click(within(rows[0]!).getByRole('button', { name: /^Treaties/ }));
    await waitFor(() =>
      expect(router.state.matches.at(-1)?.search).toMatchObject({
        keywords: 'treaties',
        includeNotes: false,
        workingCorpusId: talksId,
        sort: 'dateAscending',
        offset: undefined,
      }),
    );
    await waitFor(() => expect(calls(fetch, 'POST', '/api/v1/me/saved-searches/S1/run')).toHaveLength(1));
    expect(screen.queryByRole('dialog')).toBeNull();
  });

  it('renames a saved search as given, and deletes one, from its row', async () => {
    let items = [saved({ id: 'S1', name: 'Treaties', queryText: 'treaties' })];
    const fetch = server({
      '/api/v1/me/saved-searches': () => ({ total: items.length, items }),
      'PATCH /api/v1/me/saved-searches/S1': (_url: URL, init?: RequestInit) => {
        items = [{ ...items[0]!, name: sent(init).body.name }];
        return items[0];
      },
      'DELETE /api/v1/me/saved-searches/S1': () => {
        items = [];
        return null;
      },
    });
    renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const dialog = await screen.findByRole('dialog', { name: 'Saved Searches' });
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Rename Treaties' }));
    const field = within(dialog).getByRole('textbox', { name: 'Rename' });
    expect(document.activeElement).toBe(field);
    await userEvent.clear(field);
    await userEvent.type(field, ' Talks {Enter}');
    // The name as given, which an accessible name reads without the spaces around it.
    await waitFor(() => expect(within(dialog).getByRole('button', { name: /^Talks/ })).toBeTruthy());
    expect(sent(calls(fetch, 'PATCH', '/api/v1/me/saved-searches/S1')[0]![1]).body).toEqual({ name: ' Talks ' });
    expect(document.activeElement).toBe(within(dialog).getByRole('button', { name: 'Rename Talks' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Delete Talks' }));
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete “Talks”?' })).getByRole('button', { name: 'Delete' }));
    expect(await within(dialog).findByText('No Saved Searches')).toBeTruthy();
    await waitFor(() => expect(said()).toBe('Deleted  Talks .'));
    expect(within(dialog).getByText('Use Save this search in Search to save a search for quick access later.')).toBeTruthy();
    expect(document.activeElement).toBe(within(dialog).getByRole('heading', { name: 'Saved Searches' }));
  });

  it('leaves the focus where the reader is, gone on before a rename is answered (S36c)', async () => {
    let items = [saved({ id: 'S1', name: 'Treaties', queryText: 'treaties' })];
    const renamed = gate();
    server({
      '/api/v1/me/saved-searches': () => ({ total: items.length, items }),
      'PATCH /api/v1/me/saved-searches/S1': async () => {
        await renamed.opened;
        items = [{ ...items[0]!, name: 'Talks' }];
        return items[0];
      },
    });
    renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const dialog = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    const done = dialog.getByRole('button', { name: 'Done' });
    await userEvent.click(await dialog.findByRole('button', { name: 'Rename Treaties' }));
    await userEvent.type(dialog.getByRole('textbox', { name: 'Rename' }), '{Enter}');
    done.focus();
    renamed.open();
    expect(await dialog.findByRole('button', { name: 'Rename Talks' })).toBeTruthy();
    await framesPass();
    expect(document.activeElement).toBe(done);
  });

  it('leaves another search’s form, opened since, and the name being typed in it, as a rename is answered (S36c)', async () => {
    let items = [saved({ id: 'S1', name: 'Treaties', queryText: 'treaties' }), saved({ id: 'S2', name: 'Suez', queryText: 'suez' })];
    const renamed = gate();
    server({
      '/api/v1/me/saved-searches': () => ({ total: items.length, items }),
      'PATCH /api/v1/me/saved-searches/S1': async () => {
        await renamed.opened;
        items = [{ ...items[0]!, name: 'Talks' }, items[1]!];
        return items[0];
      },
    });
    renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const dialog = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    await userEvent.click(await dialog.findByRole('button', { name: 'Rename Treaties' }));
    await userEvent.type(dialog.getByRole('textbox', { name: 'Rename' }), '{Enter}');
    await userEvent.click(dialog.getByRole('button', { name: 'Rename Suez' }));
    const field = dialog.getByRole('textbox', { name: 'Rename' }) as HTMLInputElement;
    await userEvent.type(field, ' Canal');
    renamed.open();
    expect(await dialog.findByText('Talks')).toBeTruthy();
    await framesPass();
    expect(field.isConnected).toBe(true);
    expect(field.value).toBe('Suez Canal');
    expect(document.activeElement).toBe(field);
  });

  it('asks before it deletes a saved search, as the app does, naming the smart collections it supplies, and Cancel and Escape leave it (S42a)', async () => {
    const collection = (id: string, listName: string, savedSearchId?: string): CollectionListItem => ({
      id, name: listName, listName, documentCount: 0, countLine: '0 documents', isSmart: savedSearchId !== undefined, savedSearchId, projectIds: [],
    });
    const items = [saved({ id: 'S1', name: ' Who? ' }), saved({ id: 'S2', name: 'Suez' }), saved({ id: 'S3', name: '' })];
    const collections = [collection('C1', 'Berlin', 'S1'), collection('C2', 'Wall', 'S2'), collection('C3', 'Canal', 'S2'), collection('C4', 'Grain')];
    const fetch = server({
      '/api/v1/me/saved-searches': { total: items.length, items },
      '/api/v1/me/collections': { total: collections.length, items: collections },
    });
    renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    await sheet.findByRole('button', { name: 'Delete Suez' });
    await waitFor(() => expect(calls(fetch, 'GET', '/api/v1/me/collections')).toHaveLength(1));
    await framesPass();
    const stays = 'The saved search is deleted. The documents it finds are not.';
    for (const [row, title, message] of [
      ['Delete Who?', 'Delete “Who?”?', `${stays} This search supplies the documents for the smart collection “Berlin,” which will have none without it.`],
      ['Delete Suez', 'Delete “Suez”?', `${stays} This search supplies the documents for 2 smart collections, which will have none without it.`],
      ['Delete', 'Delete Saved Search?', stays],
    ] as const) {
      const remove = sheet.getByRole('button', { name: row });
      for (const leave of ['Cancel', 'Escape']) {
        await userEvent.click(remove);
        const question = await screen.findByRole('alertdialog', { name: title });
        expect(document.getElementById(question.getAttribute('aria-describedby')!)?.textContent).toBe(message);
        const buttons = within(question).getAllByRole('button');
        expect(buttons.map((button) => button.textContent)).toEqual(['Cancel', 'Delete']);
        expect(document.activeElement).toBe(buttons[0]);
        if (leave === 'Cancel') await userEvent.click(buttons[0]!);
        else await userEvent.keyboard('{Escape}');
        expect(screen.queryByRole('alertdialog')).toBeNull();
        expect(document.activeElement).toBe(remove);
      }
    }
    expect(screen.getByRole('dialog', { name: 'Saved Searches' })).toBeTruthy();
    expect(fetch.mock.calls.filter(([, init]) => init?.method === 'DELETE')).toEqual([]);
  });

  it('deletes nothing before the question can say what the search supplies, or that it can’t be read (S42a)', async () => {
    const reading = gate();
    let items = [saved({ id: 'S1', name: 'Treaties' }), saved({ id: 'S2', name: 'Suez' })];
    let failed = false;
    const fetch = server({
      '/api/v1/me/saved-searches': () => ({ total: items.length, items }),
      '/api/v1/me/collections': async () => {
        if (failed) return new ProblemAnswer(500, 'INTERNAL', 'The store could not be read.');
        await reading.opened;
        return { total: 1, items: [{ id: 'C1', name: 'Berlin', listName: 'Berlin', documentCount: 0, countLine: '', isSmart: true, savedSearchId: 'S1', projectIds: [] }] };
      },
      'DELETE /api/v1/me/saved-searches/S1': () => {
        items = [items[1]!];
        return null;
      },
    });
    const { client } = renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    const heard = hearing();
    await userEvent.click(await sheet.findByRole('button', { name: 'Delete Treaties' }));
    let question = await screen.findByRole('alertdialog', { name: 'Delete “Treaties”?' });
    const stays = 'The saved search is deleted. The documents it finds are not.';
    const message = () => document.getElementById(question.getAttribute('aria-describedby')!)?.textContent;
    const remove = () => within(question).getByRole('button', { name: 'Delete' });
    expect(message()).toBe(`${stays} Checking which smart collections this search supplies…`);
    expect(heldOff(remove())).toBe(true);
    await userEvent.click(remove());
    expect(calls(fetch, 'DELETE', '/api/v1/me/saved-searches/S1')).toEqual([]);

    // Read out as the question opened without them, they are said once they are known.
    reading.open();
    const berlin = 'This search supplies the documents for the smart collection “Berlin,” which will have none without it.';
    await waitFor(() => expect(message()).toBe(`${stays} ${berlin}`));
    await waitFor(() => expect(heard).toEqual([berlin]));
    await userEvent.click(remove());
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(calls(fetch, 'DELETE', '/api/v1/me/saved-searches/S1')).toHaveLength(1);
    await waitFor(() => expect(heard).toEqual([berlin, 'Deleted Treaties.']));

    // Where they can't be read the question says so, and the reader decides.
    await userEvent.click(sheet.getByRole('button', { name: 'Done' }));
    failed = true;
    client.removeQueries({ queryKey: ['collections'] });
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    await userEvent.click(await within(await screen.findByRole('dialog', { name: 'Saved Searches' })).findByRole('button', { name: 'Delete Suez' }));
    question = await screen.findByRole('alertdialog', { name: 'Delete “Suez”?' });
    const unread = 'The app couldn’t check which smart collections this search supplies. Any it supplies will have no documents without it.';
    await waitFor(() => expect(message()).toBe(`${stays} ${unread}`));
    expect(heldOff(remove())).toBe(false);
    // Each once, and nothing else.
    await waitFor(() => expect(heard).toEqual([berlin, 'Deleted Treaties.', unread]));
  });

  it('reads the collections again as the question opens, and says when the search supplies none (S42a)', async () => {
    const linked = (savedSearchId: string) => ({
      total: 1,
      items: [{ id: 'C1', name: 'Berlin', listName: 'Berlin', documentCount: 0, countLine: '', isSmart: true, savedSearchId, projectIds: [] }],
    });
    let reading = gate();
    let answer = linked('S1');
    server({
      '/api/v1/me/saved-searches': { total: 2, items: [saved({ id: 'S1', name: 'Treaties' }), saved({ id: 'S2', name: 'Suez' })] },
      '/api/v1/me/collections': async () => {
        await reading.opened;
        return answer;
      },
    });
    const { client } = renderAt('/search?keywords=x');
    // Read a minute ago, when nothing was linked to either.
    client.setQueryData(['collections'], { total: 0, items: [] }, { updatedAt: Date.now() - 60_000 });
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    const heard = hearing();
    await userEvent.click(await sheet.findByRole('button', { name: 'Delete Treaties' }));
    const question = await screen.findByRole('alertdialog', { name: 'Delete “Treaties”?' });
    const stays = 'The saved search is deleted. The documents it finds are not.';
    const message = () => document.getElementById(screen.getByRole('alertdialog').getAttribute('aria-describedby')!)?.textContent;
    const remove = () => screen.getByRole('button', { name: 'Delete' });
    expect(message()).toBe(`${stays} Checking which smart collections this search supplies…`);
    expect(heldOff(remove())).toBe(true);
    reading.open();
    const berlin = `${stays} This search supplies the documents for the smart collection “Berlin,” which will have none without it.`;
    await waitFor(() => expect(message()).toBe(berlin));
    // Read again behind the question, as when the reader comes back to the window, they leave what it says as it is.
    answer = linked('S2');
    await act(() => client.invalidateQueries({ queryKey: ['collections'] }));
    expect(client.getQueryData(['collections'])).toEqual(answer);
    await framesPass();
    expect(message()).toBe(berlin);
    expect(heldOff(remove())).toBe(false);
    await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));

    // Out of date again, and the one linked to this search let go of since: the question ends with nothing to add, and says so.
    reading = gate();
    void client.invalidateQueries({ queryKey: ['collections'] });
    answer = linked('S1');
    await userEvent.click(sheet.getByRole('button', { name: 'Delete Suez' }));
    await screen.findByRole('alertdialog', { name: 'Delete “Suez”?' });
    expect(message()).toBe(`${stays} Checking which smart collections this search supplies…`);
    reading.open();
    await waitFor(() => expect(message()).toBe(stays));
    expect(heldOff(remove())).toBe(false);
    await waitFor(() => expect(heard.at(-1)).toBe('This search supplies no smart collections.'));
  });

  it('doesn’t go by the collections from before where they can’t be asked for, as with no network (S42a)', async () => {
    const none = { total: 0, items: [] };
    server({ '/api/v1/me/saved-searches': { total: 1, items: [saved({ id: 'S1', name: 'Treaties' })] }, '/api/v1/me/collections': none });
    const { client } = renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    const remove = await sheet.findByRole('button', { name: 'Delete Treaties' });
    await waitFor(() => expect(client.getQueryData(['collections'])).toEqual(none));
    try {
      act(() => {
        onlineManager.setOnline(false);
        client.setQueryData(['collections'], none, { updatedAt: Date.now() - 60_000 });
      });
      await userEvent.click(remove);
      const question = await screen.findByRole('alertdialog', { name: 'Delete “Treaties”?' });
      expect(document.getElementById(question.getAttribute('aria-describedby')!)?.textContent).toBe(
        'The saved search is deleted. The documents it finds are not. The app couldn’t check which smart collections this search supplies. ' +
          'Any it supplies will have no documents without it.',
      );
      expect(heldOff(within(question).getByRole('button', { name: 'Delete' }))).toBe(false);
    } finally {
      act(() => onlineManager.setOnline(true));
    }
  });

  it('takes a saved search that is already gone, deleted by a teammate or in another window, as deleted (S42a)', async () => {
    let items = [saved({ id: 'S1', name: 'Treaties' }), saved({ id: 'S2', name: 'Suez' })];
    server({
      '/api/v1/me/saved-searches': () => ({ total: items.length, items }),
      'DELETE /api/v1/me/saved-searches/S1': new ProblemAnswer(404, 'SAVED_SEARCH_NOT_FOUND', 'You have no saved search with the id S1.'),
    });
    renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    const remove = await sheet.findByRole('button', { name: 'Delete Treaties' });
    items = [items[1]!];
    await userEvent.click(remove);
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete “Treaties”?' })).getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(sheet.getAllByRole('listitem')).toHaveLength(1));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(sheet.queryByRole('alert')).toBeNull();
    await waitFor(() => expect(said()).toBe('Deleted Treaties.'));
  });

  it('keeps a search someone has changed since, saying who in the question, and deletes it once asked again (S42a)', async () => {
    const at = (number: number) => ({ number, madeBy: { id: 'owner', name: 'Owner' }, madeAt: '2026-12-20T09:00:00Z', changedBy: { id: 'frank', name: 'Frank' }, changedAt: '2026-12-20T15:04:00Z' });
    let items = [saved({ id: 'S1', name: 'Treaties', version: at(1) }), saved({ id: 'S2', name: 'Suez', version: at(1) })];
    const [first, second] = [gate(), gate()];
    const fetch = server({
      '/api/v1/me/saved-searches': () => ({ total: items.length, items }),
      'DELETE /api/v1/me/saved-searches/S1': async (_url: URL, init?: RequestInit) => {
        if (sent(init).version === '1') {
          await first.opened;
          items = [{ ...items[0]!, name: 'Talks', version: at(2) }, items[1]!];
          return new ProblemAnswer(409, 'RECORD_CHANGED', 'Frank changed this saved search.', { record: { kind: 'savedSearch', id: 'S1', version: at(2) } });
        }
        await second.opened;
        items = [items[1]!];
        return null;
      },
    });
    renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    await userEvent.click(await sheet.findByRole('button', { name: 'Delete Treaties' }));
    const question = await screen.findByRole('alertdialog', { name: 'Delete “Treaties”?' });
    const [cancel, remove] = within(question).getAllByRole('button') as [HTMLElement, HTMLElement];
    /** Neither Cancel, Escape nor a second press does anything while the deletion is sent. */
    const waits = async () => {
      expect(heldOff(cancel) && heldOff(remove)).toBe(true);
      await userEvent.click(cancel);
      await userEvent.keyboard('{Escape}');
      await userEvent.click(remove);
      expect(question.isConnected).toBe(true);
    };
    await userEvent.click(remove);
    await waits();
    first.open();
    expect((await within(question).findByRole('alert')).textContent).toMatch(/^Frank changed this saved search/);
    // The sheet has read it again behind the question, which still asks of the search it was opened on.
    expect(await sheet.findByText('Talks')).toBeTruthy();
    expect(document.activeElement).toBe(remove);
    expect(calls(fetch, 'DELETE', '/api/v1/me/saved-searches/S1')).toHaveLength(1);

    await userEvent.click(remove);
    await waits();
    const heading = sheet.getByRole('heading', { name: 'Saved Searches' });
    second.open();
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    // The heading has the focus at once, and not the row, which goes once the list is read again.
    expect(document.activeElement).toBe(heading);
    expect(calls(fetch, 'DELETE', '/api/v1/me/saved-searches/S1').map(([, init]) => sent(init).version)).toEqual(['1', '2']);
    await waitFor(() => expect(sheet.getAllByRole('listitem')).toHaveLength(1));
    await framesPass();
    expect(document.activeElement).toBe(heading);
    await waitFor(() => expect(said()).toBe('Deleted Treaties.'));
  });

  it('keeps the focus in the question while another search’s rename is answered behind it (S36c)', async () => {
    let items = [saved({ id: 'S1', name: 'Treaties' }), saved({ id: 'S2', name: 'Suez' })];
    const renamed = gate();
    server({
      '/api/v1/me/saved-searches': () => ({ total: items.length, items }),
      'PATCH /api/v1/me/saved-searches/S1': async () => {
        await renamed.opened;
        items = [{ ...items[0]!, name: 'Talks' }, items[1]!];
        return items[0];
      },
      'DELETE /api/v1/me/saved-searches/S2': () => {
        items = [items[0]!];
        return null;
      },
    });
    renderAt('/search?keywords=x');
    await userEvent.click(await screen.findByRole('button', { name: 'Saved searches' }));
    const sheet = within(await screen.findByRole('dialog', { name: 'Saved Searches' }));
    await userEvent.click(await sheet.findByRole('button', { name: 'Rename Treaties' }));
    await userEvent.type(sheet.getByRole('textbox', { name: 'Rename' }), '{Enter}');
    await userEvent.click(sheet.getByRole('button', { name: 'Delete Suez' }));
    const question = await screen.findByRole('alertdialog', { name: 'Delete “Suez”?' });
    renamed.open();
    expect(await sheet.findByText('Talks')).toBeTruthy();
    await framesPass();
    expect(document.activeElement).toBe(within(question).getByRole('button', { name: 'Cancel' }));
    await userEvent.click(within(question).getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(sheet.getAllByRole('listitem')).toHaveLength(1));
    await framesPass();
    expect(document.activeElement).toBe(sheet.getByRole('heading', { name: 'Saved Searches' }));
  });
});

describe('working corpora and volume scopes in Search', () => {
  it('captures the rows the search shows in the Save Working Corpus sheet, saying what they are, as the server counts them', async () => {
    const fetch = server({
      '/api/v1/me/working-corpora': { total: 1, items: [corpus({ id: talksId, name: 'Talks' })] },
      'POST /api/v1/me/working-corpora/capture': {
        documentCount: 7500,
        sourceQuery: 'treaties',
        narrowing: ['years 1960'],
        indexedVolumeCount: 3,
        truncationWarning: 'These 7,500 documents are the highest-scoring of 9,000 matching documents. Counts you take inside this corpus cover only these documents.',
        sourceDescription: 'Search results (years 1960) — the highest-scoring 7,500 of 9,000 matches',
        wasTruncated: true,
        totalMatchCount: 9000,
      },
      'POST /api/v1/me/working-corpora': corpus({ id: elsewhereId, name: 'Treaties' }),
    });
    renderAt('/search?keywords=treaties&yearKeys=1960');
    const open = await screen.findByRole('button', { name: 'Save as Working Corpus…' });
    await waitFor(() => expect(heldOff(open)).toBe(false));
    await userEvent.click(open);
    const dialog = await screen.findByRole('dialog', { name: 'Save Working Corpus' });
    await within(dialog).findByText('7,500');
    expect([...dialog.querySelectorAll('dt')].map((term) => [term.textContent, term.nextElementSibling?.textContent])).toEqual([
      ['Documents', '7,500'],
      ['From', 'treaties'],
      ['Narrowed by', 'years 1960'],
      ['Volumes indexed now', '3'],
    ]);
    expect(within(dialog).getByText(/highest-scoring of 9,000 matching documents/)).toBeTruthy();
    const save = within(dialog).getByRole('button', { name: 'Save' }) as HTMLButtonElement;
    expect(heldOff(save)).toBe(true);
    await userEvent.type(within(dialog).getByRole('textbox', { name: 'Name' }), 'Talks');
    expect(within(dialog).getByText('You already have a corpus with this name. Both will be kept.')).toBeTruthy();
    await userEvent.type(within(dialog).getByRole('textbox', { name: 'Name' }), ' 1960 ');
    await userEvent.click(save);
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(sent(calls(fetch, 'POST', '/api/v1/me/working-corpora')[0]![1]).body).toEqual({
      name: 'Talks 1960',
      search: 'keywords=treaties&yearKeys=1960',
      reviewed: [],
    });
    expect(document.activeElement).toBe(open);
    await waitFor(() => expect(said()).toBe('Saved Talks 1960.'));
  });

  it('says what it means that a search it would capture filters by a tag deleted since it ran, with no id (S42b)', async () => {
    const gone = 'C0000000-0000-4000-8000-000000000001';
    const words = 'This search filters by a tag that has been deleted or belongs to someone else, so it finds nothing. Clear the Tags filter to search without it.';
    const refusal = new ProblemAnswer(404, 'TAG_NOT_FOUND', `You have no tag with the id ${gone}.`);
    let counted: unknown = refusal;
    server({ 'POST /api/v1/me/working-corpora/capture': () => counted, 'POST /api/v1/me/working-corpora': refusal });
    renderAt(`/search?keywords=treaties&userTagIds=${gone}`);
    const open = await screen.findByRole('button', { name: 'Save as Working Corpus…' });
    await waitFor(() => expect(heldOff(open)).toBe(false));
    await userEvent.click(open);
    let dialog = await screen.findByRole('dialog', { name: 'Save Working Corpus' });
    expect((await within(dialog).findByRole('alert')).textContent).toBe(words);

    // The tag gone only as it is saved.
    await userEvent.click(within(dialog).getByRole('button', { name: 'Cancel' }));
    counted = { documentCount: 2, indexedVolumeCount: 3, narrowing: [] };
    await userEvent.click(open);
    dialog = await screen.findByRole('dialog', { name: 'Save Working Corpus' });
    await userEvent.type(within(dialog).getByRole('textbox', { name: 'Name' }), 'Talks');
    await waitFor(() => expect(heldOff(within(dialog).getByRole('button', { name: 'Save' }))).toBe(false));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    expect((await within(dialog).findByRole('alert')).textContent).toBe(words);
  });

  it('applies a corpus as the search’s gate, names it over the results, leaves it, and refuses one this server holds none of', async () => {
    const fetch = server({
      '/api/v1/me/working-corpora': {
        total: 2,
        items: [
          corpus({ id: talksId, name: 'Talks', sourceDescription: 'Search results', coverage: { indexedCount: 1, totalCount: 2, missingVolumeIds: ['x'], isComplete: false } }),
          corpus({ id: elsewhereId, name: 'Elsewhere', coverage: { indexedCount: 0, totalCount: 3, missingVolumeIds: ['x'], isComplete: false } }),
        ],
      },
    });
    const { router } = renderAt('/search?keywords=treaties');
    const summary = await screen.findByText('My Working Corpora');
    expect(summary.closest('summary')?.textContent).toBe('My Working Corpora Any');
    await userEvent.click(summary);
    const elsewhere = screen.getByRole('button', { name: /^Elsewhere/ });
    await userEvent.click(elsewhere);
    expect(screen.getByRole('alert').textContent).toBe('⚠ None of “Elsewhere” is indexed on this server.');
    expect(router.state.matches.at(-1)?.search).not.toHaveProperty('workingCorpusId', elsewhereId);
    const talks = screen.getByRole('button', { name: /^Talks/ });
    expect(talks.textContent).toContain('1 of 2 documents indexed on this server');
    await userEvent.click(talks);
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ workingCorpusId: talksId }));
    await waitFor(() => expect(fetch.mock.calls.map(([url]) => String(url))).toContain(`/api/v1/search?keywords=treaties&workingCorpusId=${talksId}&limit=20&offset=0`));
    const banner = screen.getByRole('group', { name: 'My Working Corpora' });
    expect(banner.textContent).toContain('Inside “Talks”');
    expect(summary.closest('summary')?.textContent).toBe('My Working Corpora Inside “Talks” · Search results');
    // The button goes with the banner, and the filter's own with the corpus: the box takes the focus from each (S36c).
    const box = screen.getByRole('searchbox', { name: 'Search the documents' });
    await userEvent.click(within(banner).getByRole('button', { name: 'Leave this working corpus' }));
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ workingCorpusId: undefined }));
    expect(banner.isConnected).toBe(false);
    expect(document.activeElement).toBe(box);
    await userEvent.click(talks);
    const clear = await screen.findByRole('button', { name: 'Clear working corpus' });
    await userEvent.click(clear);
    await waitFor(() => expect(clear.isConnected).toBe(false));
    expect(document.activeElement).toBe(box);
  });

  it('fills the volume filter with a scope’s indexed members, and refuses one this server indexes none of', async () => {
    server({
      '/api/v1/me/volume-scopes': {
        total: 2,
        items: [
          scope({ id: 'A', name: 'Cuba', volumeIds: ['frus1961-63v10', 'frus1961-63v11', 'frus1964-68v32'], indexedVolumeIds: ['frus1961-63v10', 'frus1961-63v11'], indexedResolution: 'resolved', cataloguedCount: 3 }),
          scope({ id: 'B', name: '', volumeIds: ['frus1964-68v32'], indexedResolution: 'noIndexedMembers', cataloguedCount: 1 }),
        ],
      },
    });
    const { router } = renderAt('/search?keywords=treaties');
    const summary = await screen.findByText('My Volume Scopes');
    expect(summary.closest('summary')?.textContent).toBe('My Volume Scopes 2 selected');
    await userEvent.click(summary);
    const untitled = screen.getByRole('button', { name: /^Untitled Scope/ });
    expect(untitled.textContent).toContain('No indexed volumes');
    await userEvent.click(untitled);
    expect(screen.getByRole('alert').textContent).toBe('⚠ No volumes of “Untitled Scope” are indexed on this server.');
    const cuba = screen.getByRole('button', { name: /^Cuba/ });
    expect(cuba.textContent).toContain('2 of 3 volumes indexed');
    expect(cuba.title).toBe('Fills the volume picker with this scope’s indexed volumes');
    await userEvent.click(cuba);
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ volumeIds: ['frus1961-63v10', 'frus1961-63v11'] }));
  });

  it('refuses a search inside a corpus the user no longer has, in the results’ place, and its banner leaves it', async () => {
    server({ '/api/v1/search': new ProblemAnswer(404, 'CORPUS_NOT_FOUND', 'You have no working corpus with the id X.') });
    const { router } = renderAt(`/search?keywords=treaties&workingCorpusId=${talksId}`);
    expect((await screen.findByRole('alert')).textContent).toBe('You have no working corpus with the id X.');
    const banner = screen.getByRole('group', { name: 'My Working Corpora' });
    expect(banner.textContent).toContain('Inside a working corpus');
    await userEvent.click(within(banner).getByRole('button', { name: 'Leave this working corpus' }));
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ workingCorpusId: undefined }));
  });
});

describe('Checklist Mode', () => {
  it('hides a result marked reviewed, a page at a stroke, and brings the page back with Undo, as the server pages what it leaves', async () => {
    const fetch = server({
      'POST /api/v1/search': (_url: URL, init?: RequestInit) => {
        const reviewed = new URLSearchParams(String(init?.body)).getAll('reviewed');
        const all = [item('d1', 'Telegram'), item('d2', 'Memorandum'), item('d3', 'Letter')];
        const shown = all.filter((row) => !reviewed.includes(`${row.volumeId}/${row.documentId}`));
        return list(shown, { total: 3, hidden: all.length - shown.length });
      },
      '/api/v1/search': list([item('d1', 'Telegram'), item('d2', 'Memorandum'), item('d3', 'Letter')]),
    });
    renderAt('/search?keywords=treaties');
    const toggle = await screen.findByRole('button', { name: 'Checklist Mode' });
    expect(toggle.getAttribute('aria-pressed')).toBe('false');
    expect(toggle.title).toBe('Checklist review mode — hide results as you review them');
    expect(screen.queryByRole('button', { name: /^Mark Reviewed/ })).toBeNull();
    await userEvent.click(toggle);
    const strip = screen.getByRole('group', { name: 'Checklist Mode' });
    expect(strip.textContent).toContain('Nothing hidden');
    expect(heldOff(within(strip).getByRole('button', { name: 'Undo' }))).toBe(true);

    await userEvent.click(screen.getByRole('button', { name: 'Mark Reviewed: Telegram' }));
    await waitFor(() => expect(strip.textContent).toContain('1 reviewed hidden'));
    const [, posted] = calls(fetch, 'POST', '/api/v1/search').at(-1)!;
    expect(String(posted?.body)).toBe('keywords=treaties&limit=20&offset=0&reviewed=frus1961-63v06%2Fd1');
    expect(screen.queryByRole('link', { name: 'Telegram' })).toBeNull();

    await userEvent.click(within(strip).getByRole('button', { name: 'Mark Page Reviewed' }));
    await waitFor(() => expect(strip.textContent).toContain('3 reviewed hidden'));
    await waitFor(() => expect(said()).toBe('2 results marked reviewed'));
    expect(await screen.findByText('All Results Reviewed')).toBeTruthy();
    expect(screen.getByText('You’ve reviewed every result. Turn off Checklist Mode to see them again.')).toBeTruthy();
    await userEvent.click(within(strip).getByRole('button', { name: 'Undo' }));
    await waitFor(() => expect(said()).toBe('2 results are back in the list'));
    expect(strip.textContent).toContain('1 reviewed hidden');
    expect(await screen.findByRole('link', { name: 'Memorandum' })).toBeTruthy();

    // Off forgets every mark, and the search is read as before.
    await userEvent.click(toggle);
    expect(screen.queryByRole('group', { name: 'Checklist Mode' })).toBeNull();
    expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
  });

  it('gives the focus to the row that takes a marked one’s place, unless the reader has gone on before the page comes (S36c)', async () => {
    const all = [item('d1', 'Telegram'), item('d2', 'Memorandum'), item('d3', 'Letter')];
    const second = gate();
    server({
      'POST /api/v1/search': async (_url: URL, init?: RequestInit) => {
        const reviewed = new URLSearchParams(String(init?.body)).getAll('reviewed');
        if (reviewed.length > 1) await second.opened;
        const shown = all.filter((row) => !reviewed.includes(`${row.volumeId}/${row.documentId}`));
        return list(shown, { total: 3, hidden: all.length - shown.length });
      },
      '/api/v1/search': list(all),
    });
    renderAt('/search?keywords=treaties');
    await userEvent.click(await screen.findByRole('button', { name: 'Checklist Mode' }));
    await userEvent.click(screen.getByRole('button', { name: 'Mark Reviewed: Telegram' }));
    await waitFor(() => expect(screen.queryByRole('link', { name: 'Telegram' })).toBeNull());
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Mark Reviewed: Memorandum' })));

    await userEvent.click(screen.getByRole('button', { name: 'Mark Reviewed: Memorandum' }));
    const words = screen.getByRole('searchbox', { name: 'Search the documents' });
    words.focus();
    second.open();
    await waitFor(() => expect(screen.queryByRole('link', { name: 'Memorandum' })).toBeNull());
    await framesPass();
    expect(document.activeElement).toBe(words);
  });

  it('makes no mark of the last search’s rows while the next search’s are coming, as the Mac waits for them', async () => {
    server({
      '/api/v1/search': (url: URL) =>
        url.searchParams.get('keywords') === 'canal' ? new Promise(() => {}) : list([item('d1', 'Telegram'), item('d2', 'Memorandum')]),
    });
    const { router } = renderAt('/search?keywords=treaties');
    await userEvent.click(await screen.findByRole('button', { name: 'Checklist Mode' }));
    const mark = await screen.findByRole('button', { name: 'Mark Reviewed: Telegram' });
    expect(heldOff(mark)).toBe(false);
    await router.navigate({ to: '/search', search: { keywords: 'canal' } });
    // The last search's rows stay on screen, and nothing can be marked of them.
    await waitFor(() => expect(heldOff(screen.getByRole('button', { name: 'Mark Reviewed: Telegram' }))).toBe(true));
    const strip = screen.getByRole('group', { name: 'Checklist Mode' });
    expect(heldOff(within(strip).getByRole('button', { name: 'Mark Page Reviewed' }))).toBe(true);
    await userEvent.click(screen.getByRole('button', { name: 'Mark Reviewed: Telegram' }));
    expect(checklistStore.get().marks.keys.size).toBe(0);
  });

  it('says what Undo brought back by its mark when the list the mark changed had not yet loaded', async () => {
    server({
      // The page after Mark Page Reviewed never comes.
      'POST /api/v1/search': () => new Promise(() => {}),
      '/api/v1/search': list([item('d1', 'Telegram'), item('d2', 'Memorandum')]),
    });
    renderAt('/search?keywords=treaties');
    await userEvent.click(await screen.findByRole('button', { name: 'Checklist Mode' }));
    const strip = screen.getByRole('group', { name: 'Checklist Mode' });
    await userEvent.click(within(strip).getByRole('button', { name: 'Mark Page Reviewed' }));
    await waitFor(() => expect(said()).toBe('2 results marked reviewed'));
    await userEvent.click(within(strip).getByRole('button', { name: 'Undo' }));
    await waitFor(() => expect(said()).toBe('2 results are back in the list'));
    expect(await screen.findByRole('link', { name: 'Telegram' })).toBeTruthy();
  });

  it('goes back to the first page when its marks leave the page past the last, as the Mac’s checklist resets its page', async () => {
    const rows = Array.from({ length: 12 }, (_, index) => item(`d${index + 1}`, `Document ${index + 1}`));
    server({
      'POST /api/v1/search': (_url: URL, init?: RequestInit) => {
        const fields = new URLSearchParams(String(init?.body));
        const reviewed = fields.getAll('reviewed');
        const offset = Number(fields.get('offset'));
        const left = rows.filter((row) => !reviewed.includes(`${row.volumeId}/${row.documentId}`));
        return list(left.slice(offset, offset + 10), { total: 12, hidden: rows.length - left.length, limit: 10, offset });
      },
      '/api/v1/search': list(rows.slice(10), { total: 12, limit: 10, offset: 10 }),
    });
    const { router } = renderAt('/search?keywords=treaties&limit=10&offset=10');
    await userEvent.click(await screen.findByRole('button', { name: 'Checklist Mode' }));
    await screen.findByRole('link', { name: 'Document 11' });
    const strip = screen.getByRole('group', { name: 'Checklist Mode' });
    await userEvent.click(within(strip).getByRole('button', { name: 'Mark Page Reviewed' }));
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ keywords: 'treaties', limit: 10, offset: undefined }));
    expect(await screen.findByRole('link', { name: 'Document 1' })).toBeTruthy();
  });

  it('starts again for another search, and keeps its marks through a narrowing of the same one', async () => {
    server({
      'POST /api/v1/search': (_url: URL, init?: RequestInit) =>
        list([item('d2', 'Memorandum')], { total: 2, hidden: new URLSearchParams(String(init?.body)).getAll('reviewed').length }),
    });
    const { router } = renderAt('/search?keywords=treaties');
    await userEvent.click(await screen.findByRole('button', { name: 'Checklist Mode' }));
    await userEvent.click(await screen.findByRole('button', { name: 'Mark Reviewed: Telegram' }));
    const strip = screen.getByRole('group', { name: 'Checklist Mode' });
    await waitFor(() => expect(strip.textContent).toContain('1 reviewed hidden'));
    await router.navigate({ to: '/search', search: { keywords: 'treaties', yearKeys: ['1960'] } });
    await waitFor(() => expect(strip.textContent).toContain('1 reviewed hidden'));
    await router.navigate({ to: '/search', search: { keywords: 'canal' } });
    await waitFor(() => expect(screen.getByRole('group', { name: 'Checklist Mode' }).textContent).toContain('Nothing hidden'));
  });
});
