// PLAN's S34a in the browser: a working corpus made from others, as the app's list and a corpus's screen make one —
// Select and its bar, the list's Combine…, Documents in Common… and Subtract… with Subtract Which?, a corpus's documents
// chosen and saved or the rest of them, the save's question with the kit's name in its field, and the kit's refusal or
// what the save did said in the screen's line.
import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { WorkingCorpus, WorkingCorpusDetail } from '../api/searchSets';
import { sent } from '../test/notes';
import { coverage, ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 't' };
const berlinId = '5E17C000-0000-4000-8000-000000000001';
const cubaId = '5E17C000-0000-4000-8000-000000000002';
const laosId = '5E17C000-0000-4000-8000-000000000003';

function corpus(fields: Partial<WorkingCorpus> & Pick<WorkingCorpus, 'id' | 'name'>): WorkingCorpus {
  return { documentCount: 2, isMeaningCapture: false, truncationWarns: false, ...fields };
}

// Newest captured first, as the list orders them.
const corpora = [
  corpus({ id: berlinId, name: 'Berlin', capturedAt: '2026-11-29T10:00:00Z' }),
  corpus({ id: cubaId, name: 'Cuba', capturedAt: '2026-11-28T10:00:00Z' }),
  corpus({ id: laosId, name: '', capturedAt: '2026-11-27T10:00:00Z' }),
];

const made = {
  name: 'Combined corpora – Nov 29, 2026 at 10:15 AM',
  documentCount: 3,
  sourceDescription: 'Combined from “Berlin” and “Cuba”',
  statement: ['Combined from “Berlin” and “Cuba”.', '3 of 3 documents indexed on this server.'],
};

function server(answers: Record<string, unknown> = {}) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/me': me,
    '/api/v1/me/working-corpora': { total: corpora.length, items: corpora },
    '/api/v1/me/volume-scopes': { total: 0, items: [] },
    'POST /api/v1/me/working-corpora/derivation': made,
    'POST /api/v1/me/working-corpora/derived': (_url: URL, init?: RequestInit) =>
      corpus({ id: 'NEW', name: sent(init).body.name || made.name, documentCount: 3, sourceDescription: made.sourceDescription }),
    ...answers,
  });
}

/** The bodies sent to `path`, in order. */
function bodies(fetch: ReturnType<typeof server>, path: string) {
  return fetch.mock.calls
    .filter(([url, init]) => init?.method === 'POST' && new URL(url, 'http://localhost').pathname === path)
    .map(([, init]) => sent(init).body);
}

/** What the screen's line says, the live region an action's outcome is said in. */
function outcome(): string | null {
  return screen.getAllByRole('status').find((line) => line.classList.contains('derivation-outcome'))?.textContent ?? null;
}

/** Opens the bar's Actions menu and chooses `item`. */
async function act(user: ReturnType<typeof userEvent.setup>, item: string) {
  await user.click(screen.getByRole('button', { name: 'Actions' }));
  await user.click(within(screen.getByRole('menu', { name: 'Actions' })).getByRole('menuitem', { name: item }));
}

describe('a working corpus made from others, in Browse’s list (S34a)', () => {
  it('chooses corpora under Select, offers each action as the app counts what it needs, and saves a combination under the name typed', async () => {
    const fetch = server();
    const user = userEvent.setup();
    renderAt('/browse/corpora');
    await user.click(await screen.findByRole('button', { name: 'Select' }));
    const bar = screen.getByRole('group', { name: '0 selected' });
    expect(document.activeElement).toBe(within(bar).getByRole('button', { name: 'Done' }));
    // Each row is chosen by its box, named as the row's link is, and opens nothing.
    expect(screen.queryByRole('link', { name: 'Berlin, 2 documents' })).toBeNull();
    await user.click(screen.getByRole('checkbox', { name: 'Berlin, 2 documents' }));
    await user.click(screen.getByText('Untitled Corpus'));
    expect(screen.getByRole('group', { name: '2 selected' })).toBe(bar);

    await user.click(screen.getByRole('button', { name: 'Actions' }));
    const menu = screen.getByRole('menu', { name: 'Actions' });
    expect(within(menu).getAllByRole('menuitem').map((item) => [item.textContent, item.getAttribute('aria-disabled'), item.title])).toEqual([
      ['Combine…', null, 'A new corpus of every document the chosen corpora hold, each once'],
      ['Documents in Common…', null, 'A new corpus of the documents every chosen corpus holds'],
      ['Subtract…', null, 'Choose two: a new corpus of one’s documents that the other does not hold.'],
    ]);
    await user.keyboard('{Escape}');
    await user.click(screen.getByRole('checkbox', { name: 'Cuba, 2 documents' }));
    await user.click(screen.getByRole('button', { name: 'Actions' }));
    expect(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Subtract…' }).getAttribute('aria-disabled')).toBe('true');
    await user.keyboard('{Escape}');
    await user.click(screen.getByRole('checkbox', { name: 'Untitled Corpus, 2 documents' }));

    await act(user, 'Combine…');
    // Choosing ends as the action is asked for, and the question opens with the kit's name in its field.
    const dialog = await screen.findByRole('dialog', { name: 'Save as Working Corpus?' });
    expect(screen.queryByRole('group', { name: /selected/ })).toBeNull();
    expect(bodies(fetch, '/api/v1/me/working-corpora/derivation')).toEqual([
      { action: 'combine', corpora: [berlinId, cubaId], timeZone: expect.any(String) },
    ]);
    const name = within(dialog).getByRole('textbox', { name: 'Name' }) as HTMLInputElement;
    expect(document.activeElement).toBe(name);
    expect(name.value).toBe('Combined corpora – Nov 29, 2026 at 10:15 AM');
    expect(Array.from(dialog.querySelectorAll('.statement p')).map((line) => line.textContent)).toEqual(made.statement);
    await user.clear(name);
    await user.type(name, 'Berlin and Cuba{Enter}');
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(bodies(fetch, '/api/v1/me/working-corpora/derived')).toEqual([
      { action: 'combine', corpora: [berlinId, cubaId], name: 'Berlin and Cuba', timeZone: expect.any(String) },
    ]);
    expect(outcome()).toBe('Saved as the working corpus “Berlin and Cuba”');
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Select' }));
  });

  it('saves the name the question showed when its field is left empty, as the app saves its capture’s own', async () => {
    const fetch = server();
    const user = userEvent.setup();
    renderAt('/browse/corpora');
    await user.click(await screen.findByRole('button', { name: 'Select' }));
    await user.click(screen.getByRole('checkbox', { name: 'Berlin, 2 documents' }));
    await user.click(screen.getByRole('checkbox', { name: 'Cuba, 2 documents' }));
    await act(user, 'Combine…');
    const dialog = await screen.findByRole('dialog', { name: 'Save as Working Corpus?' });
    const name = within(dialog).getByRole('textbox', { name: 'Name' });
    await user.clear(name);
    await user.type(name, '  {Enter}');
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(bodies(fetch, '/api/v1/me/working-corpora/derived')).toEqual([
      { action: 'combine', corpora: [berlinId, cubaId], name: made.name, timeZone: expect.any(String) },
    ]);
    expect(outcome()).toBe(`Saved as the working corpus “${made.name}”`);
  });

  it('says the kit’s refusal in the screen’s line, and saves nothing', async () => {
    const refusal = '“Berlin” and “Cuba” have no document in common. Nothing was saved.';
    const fetch = server({ 'POST /api/v1/me/working-corpora/derivation': { refusal } });
    const user = userEvent.setup();
    renderAt('/browse/corpora');
    await user.click(await screen.findByRole('button', { name: 'Select' }));
    await user.click(screen.getByRole('checkbox', { name: 'Berlin, 2 documents' }));
    await user.click(screen.getByRole('checkbox', { name: 'Cuba, 2 documents' }));
    await act(user, 'Documents in Common…');
    await waitFor(() => expect(outcome()).toBe(refusal));
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(bodies(fetch, '/api/v1/me/working-corpora/derivation')).toEqual([{ action: 'inCommon', corpora: [berlinId, cubaId], timeZone: expect.any(String) }]);
    expect(bodies(fetch, '/api/v1/me/working-corpora/derived')).toEqual([]);
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Select' }));
  });

  it('asks which corpus a subtraction keeps, in the list’s order, and Cancel leaves the choice as it was', async () => {
    const fetch = server();
    const user = userEvent.setup();
    renderAt('/browse/corpora');
    await user.click(await screen.findByRole('button', { name: 'Select' }));
    await user.click(screen.getByRole('checkbox', { name: 'Untitled Corpus, 2 documents' }));
    await user.click(screen.getByRole('checkbox', { name: 'Berlin, 2 documents' }));
    await act(user, 'Subtract…');
    let question = await screen.findByRole('alertdialog', { name: 'Subtract Which?' });
    expect(within(question).getAllByRole('button').map((button) => button.textContent)).toEqual([
      '“Berlin” without “Untitled Corpus”',
      '“Untitled Corpus” without “Berlin”',
      'Cancel',
    ]);
    expect(document.activeElement).toBe(within(question).getByRole('button', { name: '“Berlin” without “Untitled Corpus”' }));
    await user.click(within(question).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(screen.getByRole('group', { name: '2 selected' })).toBeTruthy();
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Actions' }));

    await act(user, 'Subtract…');
    question = await screen.findByRole('alertdialog', { name: 'Subtract Which?' });
    await user.click(within(question).getByRole('button', { name: '“Untitled Corpus” without “Berlin”' }));
    await screen.findByRole('dialog', { name: 'Save as Working Corpus?' });
    expect(bodies(fetch, '/api/v1/me/working-corpora/derivation')).toEqual([{ action: 'subtract', corpora: [laosId, berlinId], timeZone: expect.any(String) }]);
  });

  it('keeps the question open with the kit’s words when what it was made from has changed, and the app’s when the save fails', async () => {
    const refusal = 'Every document of “Cuba” is in “Berlin”, so nothing would be left. Nothing was saved.';
    let failure: unknown = new ProblemAnswer(400, 'DERIVATION_REFUSED', refusal);
    server({ 'POST /api/v1/me/working-corpora/derived': () => failure });
    const user = userEvent.setup();
    renderAt('/browse/corpora');
    await user.click(await screen.findByRole('button', { name: 'Select' }));
    await user.click(screen.getByRole('checkbox', { name: 'Berlin, 2 documents' }));
    await user.click(screen.getByRole('checkbox', { name: 'Cuba, 2 documents' }));
    await act(user, 'Combine…');
    const dialog = await screen.findByRole('dialog', { name: 'Save as Working Corpus?' });
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    expect((await within(dialog).findByRole('alert')).textContent).toBe(refusal);
    failure = new ProblemAnswer(500, 'INTERNAL', 'The server answered 500.');
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(within(dialog).getByRole('alert').textContent).toBe('The working corpus could not be saved.'));
    // But a refusal for what the reader is, which trying again won't change, says so (S39c).
    failure = new ProblemAnswer(403, 'ROLE_REQUIRED', 'This needs an editor.');
    await user.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(within(dialog).getByRole('alert').textContent).toBe('This needs an editor.'));
    await user.click(within(dialog).getByRole('button', { name: 'Cancel' }));
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(outcome()).toBe('');
  });
});

describe('a part of a working corpus saved as a corpus, on its screen (S34a)', () => {
  const detail: WorkingCorpusDetail = {
    corpus: corpus({ id: berlinId, name: 'Berlin', documentCount: 3, coverage: { indexedCount: 2, totalCount: 3, missingVolumeIds: ['frus1969-76v01'], isComplete: false } }),
    sections: [
      {
        volumeId: 'frus1961-63v06',
        title: 'Kennedy-Khrushchev Exchanges',
        indexed: true,
        documents: [
          { volumeId: 'frus1961-63v06', documentId: 'd1', displayTitle: '1. Telegram', dateISO: '1960-11-09' },
          { volumeId: 'frus1961-63v06', documentId: 'd2', displayTitle: '2. Memorandum' },
        ],
      },
      { volumeId: 'frus1969-76v01', indexed: false, documents: [{ volumeId: 'frus1969-76v01', documentId: 'd5' }] },
    ],
    coverage,
  };

  it('chooses a volume’s documents at once or one by one, offers the rest only while some are left, and asks the kit for the part', async () => {
    const fetch = server({ [`/api/v1/me/working-corpora/${berlinId}`]: detail });
    const user = userEvent.setup();
    renderAt(`/browse/corpora/${berlinId}`);
    // The corpus's word cloud, as the app's toolbar opens it, since some of it is indexed.
    const cloud = await screen.findByRole('link', { name: 'Word Cloud' });
    expect(cloud.getAttribute('href')).toBe(`/cloud?scope=workingcorpus%3A${berlinId}`);
    expect(cloud.title).toBe('Open a word cloud of this corpus’s documents indexed on this server');

    await user.click(screen.getByRole('button', { name: 'Select' }));
    const sections = screen.getAllByRole('region');
    // While choosing, a row is its title and date where its volume is indexed and its ids where not, and opens nothing.
    expect(within(sections[0]!).queryByRole('link')).toBeNull();
    expect(within(sections[0]!).getAllByRole('checkbox').map((box) => box.closest('label')?.textContent)).toEqual(['1. Telegram 1960-11-09', '2. Memorandum']);
    expect(within(sections[1]!).getByRole('checkbox').closest('label')?.textContent).toBe('frus1969-76v01 · d5');

    const whole = within(sections[0]!).getByRole('button', { name: 'Choose All' });
    expect(whole.getAttribute('aria-describedby')).toBe(sections[0]!.querySelector('h2')?.id);
    await user.click(whole);
    expect(screen.getByRole('group', { name: '2 selected' })).toBeTruthy();
    expect(within(sections[0]!).getAllByRole('checkbox').every((box) => (box as HTMLInputElement).checked)).toBe(true);
    await user.click(within(sections[0]!).getByRole('button', { name: 'Choose None' }));
    expect(screen.getByRole('group', { name: '0 selected' })).toBeTruthy();
    await user.click(screen.getByRole('button', { name: 'Actions' }));
    expect(within(screen.getByRole('menu')).getAllByRole('menuitem').map((item) => [item.textContent, item.getAttribute('aria-disabled')])).toEqual([
      ['Save the Chosen as a Corpus…', 'true'],
      ['Save the Rest as a Corpus…', 'true'],
    ]);
    await user.keyboard('{Escape}');

    // Every document chosen leaves no rest.
    await user.click(within(sections[0]!).getByRole('button', { name: 'Choose All' }));
    await user.click(within(sections[1]!).getByRole('button', { name: 'Choose All' }));
    await user.click(screen.getByRole('button', { name: 'Actions' }));
    expect(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Save the Rest as a Corpus…' }).getAttribute('aria-disabled')).toBe('true');
    await user.keyboard('{Escape}');
    await user.click(within(sections[0]!).getByRole('checkbox', { name: '1. Telegram 1960-11-09' }));
    await act(user, 'Save the Rest as a Corpus…');
    await screen.findByRole('dialog', { name: 'Save as Working Corpus?' });
    expect(bodies(fetch, '/api/v1/me/working-corpora/derivation')).toEqual([
      { action: 'part', corpora: [berlinId], chosen: ['frus1961-63v06/d2', 'frus1969-76v01/d5'], kept: 'rest', timeZone: expect.any(String) },
    ]);
  });

  it('offers the rest while the record names a document the list passes over, as the app tests the record’s keys', async () => {
    server({ [`/api/v1/me/working-corpora/${berlinId}`]: { ...detail, corpus: { ...detail.corpus, documentCount: 4 } } });
    const user = userEvent.setup();
    renderAt(`/browse/corpora/${berlinId}`);
    await user.click(await screen.findByRole('button', { name: 'Select' }));
    const sections = screen.getAllByRole('region');
    await user.click(within(sections[0]!).getByRole('button', { name: 'Choose All' }));
    await user.click(within(sections[1]!).getByRole('button', { name: 'Choose All' }));
    expect(screen.getByRole('group', { name: '3 selected' })).toBeTruthy();
    await user.click(screen.getByRole('button', { name: 'Actions' }));
    expect(within(screen.getByRole('menu')).getByRole('menuitem', { name: 'Save the Rest as a Corpus…' }).getAttribute('aria-disabled')).toBeNull();
  });

  it('offers no word cloud of a corpus none of whose documents is indexed', async () => {
    server({
      [`/api/v1/me/working-corpora/${berlinId}`]: {
        ...detail,
        corpus: { ...detail.corpus, coverage: { indexedCount: 0, totalCount: 3, missingVolumeIds: ['frus1961-63v06', 'frus1969-76v01'], isComplete: false } },
      },
    });
    renderAt(`/browse/corpora/${berlinId}`);
    const cloud = await screen.findByRole('link', { name: 'Word Cloud' });
    expect(cloud.getAttribute('aria-disabled')).toBe('true');
    expect(cloud.hasAttribute('href')).toBe(false);
  });
});
