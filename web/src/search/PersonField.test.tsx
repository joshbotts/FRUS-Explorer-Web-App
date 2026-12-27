import { cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { PersonOffered } from '../api/people';
import { hearing, said } from '../test/access';
import { coverage, ProblemAnswer, ready, renderAt, sortChoices, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const zhou: PersonOffered = {
  rollupId: 31,
  name: 'Zhou Enlai',
  printedSpelling: 'Chou En-lai',
  role: 'Premier of the People’s Republic of China',
  yearsAndDocuments: '1969–1972 · 245 documents',
};
const khrushchev: PersonOffered = { rollupId: 7, name: 'Khrushchev, Nikita Sergeyevich', yearsAndDocuments: '2 documents' };

const found = (people: PersonOffered[], total = people.length) => ({ people, total, gathering: false });

function server(matches: unknown) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/volumes': { total: 0, limit: 1000, offset: 0, items: [], coverage },
    '/api/v1/search': { total: 0, countBasis: 'exact', limit: 20, offset: 0, retainedLimit: 7500, sort: 'relevance', sortChoices, coverage, items: [] },
    '/api/v1/people/matches': matches,
  });
}

/** The names the server was asked for, in order. */
const asked = (fetch: ReturnType<typeof server>) =>
  fetch.mock.calls
    .map(([url]) => new URL(url, 'http://localhost'))
    .filter((url) => url.pathname === '/api/v1/people/matches')
    .map((url) => url.searchParams.get('q'));

const field = () => screen.findByRole('searchbox', { name: 'Person' });
const people = () => screen.queryByRole('list', { name: 'Matching people' });

describe('the Person field', () => {
  it('lists the people a name finds, with the spelling that was found, and narrows the search to the one chosen', async () => {
    const fetch = server(found([zhou, khrushchev]));
    const { router } = renderAt('/search?keywords=treaties&offset=20');
    const person = await field();
    expect(person.getAttribute('placeholder')).toBe('Search by person name…');
    expect(document.getElementById(person.getAttribute('aria-describedby') ?? '')?.textContent).toBe(
      'Type a person’s name to filter results to documents that mention them.',
    );
    await userEvent.type(person, '  Chou En-lai ');
    const rows = within(await screen.findByRole('list', { name: 'Matching people' })).getAllByRole('button');
    expect(rows.map((row) => row.getAttribute('aria-label'))).toEqual([
      'Zhou Enlai, Also printed as “Chou En-lai”, Premier of the People’s Republic of China, 1969–1972 · 245 documents',
      'Khrushchev, Nikita Sergeyevich, 2 documents',
    ]);
    expect([...rows[0]!.querySelectorAll('.person-match > span')].map((line) => line.textContent)).toEqual([
      'Zhou Enlai', 'Also printed as “Chou En-lai”', 'Premier of the People’s Republic of China', '1969–1972 · 245 documents',
    ]);
    await waitFor(() => expect(said()).toBe('2 matches found.'));
    // A name typed without a pause is asked for once, without the spaces around it.
    expect(asked(fetch)).toEqual(['Chou En-lai']);

    await userEvent.click(rows[0]!);
    await waitFor(() =>
      expect(router.state.matches.at(-1)?.search).toMatchObject({ keywords: 'treaties', personRollupId: '31', personLabel: 'Zhou Enlai', offset: undefined }),
    );
    // The field empties for the next name and has the keyboard, and the filter shows as a facet's does.
    expect(people()).toBeNull();
    expect((person as HTMLInputElement).value).toBe('');
    expect(document.activeElement).toBe(person);
    const token = await screen.findByRole('button', { name: 'Person Zhou Enlai, clear this filter' });
    // The search asked for is theirs, by number and name, by which the server finds them again.
    await waitFor(() => {
      const last = fetch.mock.calls.map(([url]) => new URL(url, 'http://localhost')).filter((url) => url.pathname === '/api/v1/search').at(-1);
      expect(last?.searchParams.get('personRollupId')).toBe('31');
      expect(last?.searchParams.get('personLabel')).toBe('Zhou Enlai');
    });
    await userEvent.click(token);
    await waitFor(() => expect(router.state.matches.at(-1)?.search).toMatchObject({ personRollupId: undefined, personLabel: undefined }));
  });

  it('says that no name matches, that there are more than it lists, and that a server still indexing has gathered no one', async () => {
    server((url: URL) => {
      const name = url.searchParams.get('q');
      if (name === 'smith') return found([zhou, khrushchev], 1204);
      return name === 'who' ? { people: [], total: 0, gathering: true } : found([]);
    });
    renderAt('/search');
    const person = await field();
    await userEvent.type(person, 'Baker, L.');
    expect(await screen.findByText('No name in the lists of persons in this server’s volumes matches “Baker, L.”')).toBeTruthy();
    expect(people()).toBeNull();
    await waitFor(() => expect(said()).toBe('No name in the lists of persons in this server’s volumes matches “Baker, L.”'));

    await userEvent.clear(person);
    await userEvent.type(person, 'smith');
    expect(await screen.findByText('These are 2 of the 1,204 people whose names match. Type more of the name to see the others.')).toBeTruthy();
    await waitFor(() => expect(said()).toBe('1,204 matches found.'));

    await userEvent.clear(person);
    await userEvent.type(person, 'who');
    expect(await screen.findByText('People appear here once this server finishes indexing its volumes.')).toBeTruthy();
    await waitFor(() => expect(said()).toBe('People appear here once this server finishes indexing its volumes.'));
  });

  it('keeps the last name’s people while the next is read, under the name that found them, and none once the field is empty', async () => {
    const waiting: ((answer: unknown) => void)[] = [];
    const fetch = server((url: URL) =>
      url.searchParams.get('q') === 'zz' ? found([]) : new Promise((resolve) => waiting.push(resolve)),
    );
    renderAt('/search');
    const person = await field();
    fireEvent.change(person, { target: { value: 'zz' } });
    const none = 'No name in the lists of persons in this server’s volumes matches “zz.”';
    expect(await screen.findByText(none)).toBeTruthy();
    fireEvent.change(person, { target: { value: 'zho' } });
    await waitFor(() => expect(asked(fetch)).toEqual(['zz', 'zho']));
    expect(screen.getByText(none)).toBeTruthy();
    waiting.shift()?.(found([zhou]));
    expect(await screen.findByRole('list', { name: 'Matching people' })).toBeTruthy();
    expect(screen.queryByText(none)).toBeNull();

    // Emptied, it lists no one at once, and the next name starts from none.
    fireEvent.change(person, { target: { value: '   ' } });
    expect(people()).toBeNull();
    fireEvent.change(person, { target: { value: 'khr' } });
    await waitFor(() => expect(asked(fetch)).toEqual(['zz', 'zho', 'khr']));
    expect(people()).toBeNull();
    waiting.shift()?.(found([khrushchev]));
    expect(within(await screen.findByRole('list', { name: 'Matching people' })).getAllByRole('button')).toHaveLength(1);
  });

  it('says why when the server can’t be asked, and nothing more', async () => {
    server(new ProblemAnswer(503, 'INDEX_NOT_READY', 'No index is being served yet.'));
    renderAt('/search');
    const heard = hearing();
    await userEvent.type(await field(), 'zhou');
    expect((await screen.findByRole('alert')).textContent).toBe('No index is being served yet.');
    expect(people()).toBeNull();
    expect(heard).toEqual([]);
  });

  it('is offered in a search by meaning too, which it narrows, and asks the server for nothing but what it reads', async () => {
    const fetch = server(found([khrushchev]));
    renderAt('/search?keywords=peace&by=meaning');
    await userEvent.type(await field(), 'khru');
    await screen.findByRole('list', { name: 'Matching people' });
    // It saves nothing, so a viewer of a team's space has it as an editor does.
    expect(fetch.mock.calls.filter(([, init]) => (init?.method ?? 'GET') !== 'GET')).toEqual([]);
  });
});
