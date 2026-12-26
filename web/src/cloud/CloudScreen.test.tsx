import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { CloudAnswer, CloudContext } from '../api/cloud';
import type { Preferences } from '../api/research';
import type { Me } from '../api/types';
import { hearing, said } from '../test/access';
import { me } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { preferences } from '../test/research';
import { keyScope, openScopes, pickScope, scopeLists, scopePicker, scopeShown, typeScope } from '../test/scope';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
  window.localStorage.clear();
});

const lenses = [
  { id: 'allTerms', label: 'All terms', shortLabel: 'All terms', colorsBySentiment: false, available: true },
  { id: 'people', label: 'People', shortLabel: 'People', colorsBySentiment: false, available: false },
  { id: 'places', label: 'Places', shortLabel: 'Places', colorsBySentiment: false, available: false },
  { id: 'organizations', label: 'Organizations', shortLabel: 'Organizations', colorsBySentiment: false, available: false },
  { id: 'topics', label: 'Topics (nouns)', shortLabel: 'Topics', colorsBySentiment: false, available: true },
  { id: 'actions', label: 'Actions (verbs)', shortLabel: 'Actions', colorsBySentiment: false, available: true },
  { id: 'descriptors', label: 'Descriptors (adjectives)', shortLabel: 'Descriptors', colorsBySentiment: false, available: true },
  { id: 'concepts', label: 'Concepts', shortLabel: 'Concepts', colorsBySentiment: false, available: true },
  { id: 'sentiment', label: 'Sentiment', shortLabel: 'Sentiment', colorsBySentiment: true, available: true },
];

const context: CloudContext = {
  lenses,
  measures: [
    { id: 'frequency', label: 'Frequency' },
    { id: 'keyness', label: 'Distinctive' },
  ],
  corpus: 'All Indexed Volumes',
  subseries: [
    { id: '1961-63', volumes: [{ id: 'frus1961-63v06', title: 'Foreign Relations, 1961–1963,\n      Volume VI' }] },
    { id: '1969-76', volumes: [{ id: 'frus1969-76ve09p1', title: 'Documents on North Africa' }] },
  ],
  subjects: [{ label: 'Economics', subcategories: ['Trade', 'Aid'] }],
  dateRange: { from: '1975-12-31', to: '1976-12-31' },
  made: {
    generated: '2026-11-24',
    volumeCount: 553,
    documentCount: 314616,
    topTermsPerList: 50,
    family: 'FRUSLanguage 1+fa42bd87.56708897',
    line: 'These clouds were counted by this server’s own tagger.',
  },
};

/** A cloud of the scope and lens the request names, its words those of the lens. */
function cloud(url: URL): CloudAnswer {
  const scope = url.searchParams.get('scope') ?? 'corpus';
  const lens = lenses.find((each) => each.id === url.searchParams.get('lens')) ?? lenses[0]!;
  const terms = ['government', 'meeting', 'question', 'policy', 'agreement'].map((term, index) => ({
    term: `${term}-${lens.id}`,
    count: 900 - index * 100,
    polarity: lens.colorsBySentiment ? (index % 2 === 0 ? 1 : -1) : undefined,
  }));
  return {
    scope: {
      signature: scope,
      title: scope === 'corpus' ? 'All Indexed Volumes' : scope === 'vol:frus1961-63v06' || scope.startsWith('doc:') ? 'Foreign Relations, 1961–1963, Volume VI' : scope.slice(4),
    },
    lens,
    chip: lens.shortLabel,
    source: 'family',
    state: 'terms',
    countLine: '5 terms',
    terms,
    listed: 50,
    removed: 45,
    analyzeWithin: scope.startsWith('vol:') ? { label: 'Analyze within this volume', volumeIds: [scope.slice(4)], scopeLabel: 'Volume VI' } : undefined,
    // Under Distinctive (S29f), the server's ranking of the words, less those the request hides.
    distinctive: url.searchParams.get('measure') === 'keyness' ? ranking(lens.id, url.searchParams.getAll('hidden')) : undefined,
  };
}

/** A ranking as the server gives it: three words of the lens, less `hidden`, the last unpriced, from 393 documents of the series. */
function ranking(lens: string, hidden: string[] = []): NonNullable<CloudAnswer['distinctive']> {
  const scores = [
    { term: `khrushchev-${lens}`, scopeCount: 412, referenceCount: 9_310, logLikelihood: 3806.44, logRatio: 8.32, fold: 319.5, unpriced: false },
    { term: `berlin-${lens}`, scopeCount: 1787, referenceCount: 61_002, logLikelihood: 3244.07, logRatio: 2.58, fold: 5.98, unpriced: false },
    { term: `zorin-${lens}`, scopeCount: 9, referenceCount: 0, logLikelihood: 51.2, logRatio: 10.1, fold: 1097.6, unpriced: true },
  ].filter((score) => !hidden.includes(score.term.toLowerCase()));
  return {
    state: 'ranked',
    scores,
    layout: scores.map((score) => ({ term: score.term, count: Math.round(score.logLikelihood * 100) })),
    countLine: `${scores.length} terms from 393 documents`,
    documentCount: 393,
    caveat:
      'Ranked over every word occurring at least 3 times here. Unpriced: a word used fewer than 114 times in the whole series has no series-wide count, so it scores as if the series never used it.',
    candidateCount: 900,
    rankedAmongTopFrequent: false,
    minimumScopeCount: 3,
    referenceCutoffCount: 114,
    wordForm: 'dictionary',
  };
}

const recordId = '5E17F000-0000-4000-8000-0000000000A1';
const elsewhereId = '5E17F000-0000-4000-8000-0000000000A2';

/** A working corpus as the list gives it, with what the served index holds of it. */
function workingCorpus(id: string, name: string, indexedCount: number, totalCount: number) {
  return {
    id,
    name,
    documentCount: totalCount,
    isMeaningCapture: false,
    truncationWarns: false,
    coverage: { indexedCount, totalCount, missingVolumeIds: indexedCount < totalCount ? ['frus1969-76v01'] : [], isComplete: indexedCount === totalCount },
  };
}

function server(answers: Record<string, unknown> = {}, user: Me = me, held: Preferences = preferences) {
  return stubServer({
    '/readyz': ready,
    '/api/v1/me': user,
    '/api/v1/me/preferences': held,
    '/api/v1/cloud/context': context,
    '/api/v1/cloud': cloud,
    '/api/v1/me/collections': { total: 1, items: [{ id: recordId, name: 'Talks', listName: 'Talks', documentCount: 2 }] },
    '/api/v1/me/tags': { total: 1, items: [{ id: recordId, name: 'Canal' }] },
    '/api/v1/me/saved-searches': { total: 1, items: [{ id: recordId, name: 'Treaties', queryText: 'treaty', search: {} }] },
    '/api/v1/me/volume-scopes': { total: 1, items: [{ id: recordId, name: '', volumeIds: ['frus1961-63v06'] }] },
    // Newest captured first, as the list gives them; the scope menu lists them by name.
    '/api/v1/me/working-corpora': { total: 2, items: [workingCorpus(elsewhereId, 'Elsewhere', 0, 1), workingCorpus(recordId, 'Berlin', 2, 3)] },
    ...answers,
  });
}

describe('the Word Cloud', () => {
  it('opens on the corpus under the lens bar’s first lens, with the cloud drawn and its list, the chip and what the settings took out', async () => {
    server();
    renderAt('/cloud');
    expect(await screen.findByRole('heading', { level: 1, name: 'Word Cloud' })).toBeTruthy();
    const lensBar = await screen.findByRole('group', { name: 'Show' });
    expect(within(lensBar).getAllByRole('radio').map((radio) => (radio as HTMLInputElement).labels?.[0]?.textContent)).toEqual(lenses.map((each) => each.label));
    expect((within(lensBar).getByRole('radio', { name: 'All terms' }) as HTMLInputElement).checked).toBe(true);
    expect(await screen.findByRole('heading', { level: 2, name: 'All Indexed Volumes' })).toBeTruthy();
    expect(screen.getByText('5 terms')).toBeTruthy();
    expect(screen.getByText('All terms', { selector: '.cloud-chip' })).toBeTruthy();
    expect(screen.getByText('Your settings took 45 words out of this list of 50.')).toBeTruthy();
    const table = screen.getByRole('table', { name: 'Terms by count' });
    expect(within(table).getAllByRole('row').slice(1).map((row) => within(row).getAllByRole('cell').map((cell) => cell.textContent))).toEqual([
      ['1', 'government-allTerms', '900', 'More'],
      ['2', 'meeting-allTerms', '800', 'More'],
      ['3', 'question-allTerms', '700', 'More'],
      ['4', 'policy-allTerms', '600', 'More'],
      ['5', 'agreement-allTerms', '500', 'More'],
    ]);
    expect(screen.getByText('These clouds were counted by this server’s own tagger.')).toBeTruthy();
    expect(scopeShown('Scope')).toBe('corpus');
    // Open before the reader's own lists come, which come into it as it stands open (S38f).
    fireEvent.click(scopePicker('Scope'));
    for (const name of ['Collection', 'Tag', 'Saved Search', 'Working Corpus', 'My Volume Scopes']) await screen.findByRole('heading', { name });
    // The reader's own lists first, open, and the long ones folded after Date Range, the volumes last (S37b, S38f).
    expect(scopeLists('Scope').map(([heading]) => heading)).toEqual([
      '', 'Collection', 'Tag', 'Saved Search', 'Working Corpus', 'My Volume Scopes', '', 'Subseries', 'By Subject ▸ Economics', 'Volume ▸ 1961-63', 'Volume ▸ 1969-76',
    ]);
    const choices = [...openScopes('Scope').querySelectorAll('button[data-value]')];
    const id = '5E17F000-0000-4000-8000-0000000000A1';
    expect(choices.map((choice) => choice.getAttribute('data-value'))).toEqual(expect.arrayContaining([
      `col:${id}`, `tag:${id}`, `search:${id}`, `workingcorpus:${id}`, `scope:${id}`, 'subject:Economics\u001fTrade', 'subject:Economics\u001fAid', 'daterange',
    ]));
    expect(choices.find((choice) => choice.getAttribute('data-value') === `scope:${id}`)?.textContent).toBe('Untitled');
    expect(choices.map((choice) => choice.textContent)).toContain('Foreign Relations, 1961–1963, Volume VI');
    // By Subject's subjects under its section's title, as the app's menu has them.
    expect(document.querySelector('.scope-picker-note')?.textContent).toBe('Subjects — experimental');
  });

  it('offers the reader’s working corpora by name with how much of each is indexed, and says a corpus’s coverage under its count (S34a)', async () => {
    server({
      '/api/v1/cloud': (url: URL) => {
        const answer = cloud(url);
        return url.searchParams.get('scope') === `workingcorpus:${recordId}`
          ? {
              ...answer,
              scope: { signature: `workingcorpus:${recordId}`, title: 'Berlin' },
              source: 'live',
              coverage: { indexedCount: 2, totalCount: 3, missingVolumeIds: ['frus1969-76v01'], isComplete: false },
            }
          : answer;
      },
    });
    const user = userEvent.setup();
    const { router } = renderAt('/cloud');
    await user.click(await screen.findByRole('button', { name: /^Scope / }));
    const list = await screen.findByRole('list', { name: 'Working Corpus' });
    expect(within(list).getAllByRole('button').map((choice) => [choice.getAttribute('data-value'), choice.textContent, choice.getAttribute('aria-disabled') === 'true'])).toEqual([
      [`workingcorpus:${recordId}`, 'Berlin (2 of 3 indexed)', false],
      [`workingcorpus:${elsewhereId}`, 'Elsewhere — none indexed yet', true],
    ]);
    expect(screen.queryByText(/documents indexed on this server/)).toBeNull();
    // Chosen by typing (S38f).
    await typeScope('Scope', 'berlin', 'Berlin (2 of 3 indexed)');
    await waitFor(() => expect(router.state.location.search).toMatchObject({ scope: `workingcorpus:${recordId}` }));
    expect(await screen.findByRole('heading', { level: 2, name: 'Berlin' })).toBeTruthy();
    expect(screen.getByText('2 of 3 documents indexed on this server').className).toBe('analytics-caption cloud-coverage warning');
    expect(scopeShown('Scope')).toBe(`workingcorpus:${recordId}`);
  });

  it('asks again for the lens and the scope chosen, each in the address', async () => {
    const fetch = server();
    const user = userEvent.setup();
    const { router } = renderAt('/cloud');
    const lensBar = await screen.findByRole('group', { name: 'Show' });
    await user.click(within(lensBar).getByRole('radio', { name: 'Sentiment' }));
    expect(router.state.location.search).toMatchObject({ lens: 'sentiment' });
    expect(await screen.findByRole('button', { name: 'government-sentiment' })).toBeTruthy();
    expect(screen.getByRole('columnheader', { name: 'Polarity' })).toBeTruthy();
    expect(screen.getByText('Positive', { selector: '.cloud-legend span' })).toBeTruthy();
    // A volume chosen from its folded list, Volume ▸ 1961-63 (S38f).
    pickScope('Scope', 'vol:frus1961-63v06');
    await waitFor(() => expect(router.state.location.search).toMatchObject({ scope: 'vol:frus1961-63v06', lens: 'sentiment' }));
    expect(await screen.findByRole('heading', { level: 2, name: 'Foreign Relations, 1961–1963, Volume VI' })).toBeTruthy();
    const asked = fetch.mock.calls.map(([url]) => new URL(url, 'http://localhost')).filter((url) => url.pathname === '/api/v1/cloud');
    expect(asked.map((url) => url.search)).toEqual(['?scope=corpus&lens=allTerms', '?scope=corpus&lens=sentiment', '?scope=vol%3Afrus1961-63v06&lens=sentiment']);
    // The cloud chosen is told without the focus moving from the menu it was chosen in (S36c).
    await waitFor(() => expect(said()).toBe('5 terms'));
  });

  it('sizes the cloud by Distinctive, the server’s ranking with its caveat and each word’s score, and keeps the measure in this browser', async () => {
    const fetch = server();
    const user = userEvent.setup();
    renderAt('/cloud');
    const measure = await screen.findByRole('group', { name: 'Size words by' });
    await screen.findByRole('table', { name: 'Terms by count' });
    await user.click(within(measure).getByRole('radio', { name: 'Distinctive' }));
    const table = await screen.findByRole('table', { name: 'Terms by distinctiveness' });
    expect(within(table).getAllByRole('columnheader').map((header) => header.textContent)).toEqual(['Rank', 'Term', 'Score', 'Actions']);
    const cells = (row: HTMLElement, selector: string) => row.querySelector(selector)?.textContent;
    expect(
      within(table)
        .getAllByRole('row')
        .slice(1)
        .map((row) => [cells(row, '.cloud-rank'), cells(row, '.link-button'), cells(row, '.cloud-keyness-caption'), cells(row, '.cloud-count')]),
    ).toEqual([
      ['1', 'khrushchev-allTerms', '320× more often here · 412 here · 9,310 series-wide', '3,806.4'],
      ['2', 'berlin-allTerms', '6.0× more often here · 1,787 here · 61,002 series-wide', '3,244.1'],
      ['3', 'zorin-allTerms', '1,098× more often here · 9 here · fewer than 114 series-wide (unpriced)', '51.2'],
    ]);
    // A word is read with the app's reading of its row.
    const word = within(table).getByRole('button', { name: 'khrushchev-allTerms' });
    expect(document.getElementById(word.getAttribute('aria-describedby')!)?.textContent).toBe(
      'score 3,806.4; 320× more often here; 412 here · 9,310 series-wide',
    );
    // The header counts the words ranked, and the caveat sits under the measure.
    expect(screen.getByText('3 terms from 393 documents')).toBeTruthy();
    expect(screen.getByText(/^Ranked over every word occurring at least 3 times here\./)).toBeTruthy();
    const asked = fetch.mock.calls.map(([url]) => new URL(url, 'http://localhost')).filter((url) => url.pathname === '/api/v1/cloud');
    expect(asked.at(-1)?.search).toBe('?scope=corpus&lens=allTerms&measure=keyness');
    expect(window.localStorage.getItem('frus.wordcloud.measure')).toBe('keyness');

    await user.click(within(measure).getByRole('radio', { name: 'Frequency' }));
    expect(await screen.findByRole('table', { name: 'Terms by count' })).toBeTruthy();
    expect(screen.queryByText(/^Ranked over every word/)).toBeNull();
  });

  it('asks Distinctive again without a word hidden from this cloud alone, as the app ranks the words it shows', async () => {
    window.localStorage.setItem('frus.wordcloud.measure', 'keyness');
    const fetch = server();
    const user = userEvent.setup();
    renderAt('/cloud');
    const table = await screen.findByRole('table', { name: 'Terms by distinctiveness' });
    await user.click(within(table).getByRole('button', { name: 'More for berlin-allTerms' }));
    await user.click(await screen.findByRole('menuitem', { name: 'Hide in this word cloud' }));
    await waitFor(() => expect(within(table).queryByRole('button', { name: 'berlin-allTerms' })).toBeNull());
    await waitFor(() => {
      const asked = fetch.mock.calls.map(([url]) => new URL(url, 'http://localhost')).filter((url) => url.pathname === '/api/v1/cloud');
      expect(asked.at(-1)?.searchParams.getAll('hidden')).toEqual(['berlin-allterms']);
    });
    expect(await screen.findByText('2 terms from 393 documents')).toBeTruthy();
  });

  it('counts the documents ranked, those of the series, where the cloud’s own count has its front matter too (S38a)', async () => {
    window.localStorage.setItem('frus.wordcloud.measure', 'keyness');
    let asked = 0;
    server({
      '/api/v1/cloud': (url: URL) => {
        const answer = { ...cloud(url), source: 'live', countLine: '5 terms from 400 documents', documentCount: 400 };
        // The ranking without the word hidden never comes, so the page counts what it still shows.
        return ++asked === 1 ? answer : new Promise(() => {});
      },
    });
    const user = userEvent.setup();
    renderAt('/cloud');
    const table = await screen.findByRole('table', { name: 'Terms by distinctiveness' });
    expect(screen.getByText('3 terms from 393 documents')).toBeTruthy();
    await user.click(within(table).getByRole('button', { name: 'More for berlin-allTerms' }));
    await user.click(await screen.findByRole('menuitem', { name: 'Hide in this word cloud' }));
    expect(await screen.findByText('2 terms from 393 documents')).toBeTruthy();
    expect(screen.queryByText(/from 400 documents/)).toBeNull();
    await user.click(within(screen.getByRole('group', { name: 'Size words by' })).getByRole('radio', { name: 'Frequency' }));
    expect(screen.queryByText(/from 393 documents/)).toBeNull();
  });

  it('says why a scope has no ranking, in the server’s words', async () => {
    window.localStorage.setItem('frus.wordcloud.measure', 'keyness');
    server({
      '/api/v1/cloud': (url: URL) => ({
        ...cloud(url),
        distinctive: {
          state: 'unavailable',
          reason: 'wholeSeries',
          message: { title: 'No Distinctive Ranking', detail: 'Distinctive compares a scope with the whole series. This scope holds every document in the series, so there’s nothing to compare it with.' },
          scores: [],
          layout: [],
        },
      }),
    });
    renderAt('/cloud');
    expect(await screen.findByRole('heading', { name: 'No Distinctive Ranking' })).toBeTruthy();
    expect(screen.getByText(/This scope holds every document in the series, so there’s nothing to compare it with\./)).toBeTruthy();
    expect(screen.queryByRole('table')).toBeNull();
    // The header keeps the cloud's own count over the reason, as the app's does.
    expect(screen.getByText('5 terms', { selector: '.cloud-header p' })).toBeTruthy();
  });

  it('says under a saved search’s count how many of its results the cloud counts, where that isn’t all of them (S38a)', async () => {
    const sentence = 'Counts the first 1,000 of this search’s 2,431 results.';
    server({
      '/api/v1/cloud': (url: URL) => ({ ...cloud(url), source: 'live', countLine: '5 terms from 1,000 documents', documentCount: 1000,
        ...(url.searchParams.get('scope') === `search:${recordId}` ? { searchCut: sentence } : {}) }),
    });
    renderAt('/cloud');
    expect(await screen.findByText('5 terms from 1,000 documents')).toBeTruthy();
    expect(screen.queryByText(sentence)).toBeNull();
    pickScope('Scope', `search:${recordId}`);
    const cut = await screen.findByText(sentence);
    expect(cut.previousElementSibling?.textContent).toBe('5 terms from 1,000 documents');
  });

  it('shows a document’s own cloud from the rail, counted live, with the way back (S29e)', async () => {
    const fetch = server({
      '/api/v1/cloud': (url: URL) => ({ ...cloud(url), source: 'live', countLine: '5 terms from 1 document', documentCount: 1,
        account: 'This cloud was counted from its scope’s 1 document by this server’s own tagger.' }),
    });
    renderAt('/cloud?scope=doc%3Afrus1961-63v06%2Fd5');
    expect((await screen.findByRole('link', { name: 'Back to the document' })).getAttribute('href')).toBe('/doc/frus1961-63v06/d5');
    expect(await screen.findByRole('heading', { level: 2, name: 'Foreign Relations, 1961–1963, Volume VI' })).toBeTruthy();
    expect(screen.getByText('5 terms from 1 document')).toBeTruthy();
    expect(screen.getByText('This cloud was counted from its scope’s 1 document by this server’s own tagger.')).toBeTruthy();
    expect(screen.queryByText('These clouds were counted by this server’s own tagger.')).toBeNull();
    expect(scopeShown('Scope')).toBe('doc:frus1961-63v06/d5');
    expect(screen.getByRole('button', { name: 'Scope Document d5' })).toBe(scopePicker('Scope'));
    const asked = fetch.mock.calls.map(([url]) => new URL(url, 'http://localhost')).find((url) => url.pathname === '/api/v1/cloud');
    expect(asked?.searchParams.get('scope')).toBe('doc:frus1961-63v06/d5');
  });

  it('follows a count’s job until it ends, its bar and line saying how far it has come, then draws the cloud kept', async () => {
    let finished = false;
    let polls = 0;
    const fetch = server({
      '/api/v1/cloud': (url: URL) =>
        finished
          ? { ...cloud(url), source: 'live', countLine: '5 terms from 400 documents', documentCount: 400, account: 'Counted from 400 documents.' }
          : { ...cloud(url), source: 'live', state: 'counting', terms: [], countLine: undefined,
              message: { title: 'Building word cloud…', detail: 'This server is counting every indexed document as a job.' },
              job: { id: 'J1', state: 'queued' } },
      '/api/v1/cloud/jobs/J1': () => {
        polls += 1;
        if (polls === 1) return { id: 'J1', state: 'running', fraction: 0.5, progress: 'Counted the words of 200 of 400 documents' };
        finished = true;
        return { id: 'J1', state: 'succeeded', fraction: 1, progress: 'Counted 5 terms from 400 documents' };
      },
    });
    renderAt('/cloud');
    expect(await screen.findByRole('heading', { level: 2, name: 'Building word cloud…' })).toBeTruthy();
    expect(screen.getByText('This server is counting every indexed document as a job.')).toBeTruthy();
    expect(await screen.findByText('Counted the words of 200 of 400 documents (50% counted)')).toBeTruthy();
    expect((screen.getByRole('progressbar', { name: 'Counting this scope’s words' }) as HTMLProgressElement).value).toBe(0.5);
    expect(await screen.findByRole('button', { name: 'government-allTerms' }, { timeout: 4000 })).toBeTruthy();
    expect(screen.getByText('5 terms from 400 documents', { selector: '.analytics-caption' })).toBeTruthy();
    await waitFor(() => expect(said(), 'the count, once it is done').toBe('5 terms from 400 documents'));
    expect(screen.getByText('Counted from 400 documents.')).toBeTruthy();
    expect(fetch.mock.calls.filter(([url]) => new URL(url, 'http://localhost').pathname === '/api/v1/cloud')).toHaveLength(2);
  });

  it('says why a job ended without its cloud, and counts again after a stop', async () => {
    let asked = 0;
    server({
      '/api/v1/cloud': (url: URL) => {
        asked += 1;
        return { ...cloud(url), source: 'live', state: 'counting', terms: [], message: { title: 'Building word cloud…', detail: 'Counting.' },
          job: { id: `J${asked}`, state: 'queued' } };
      },
      '/api/v1/cloud/jobs/J1': { id: 'J1', state: 'cancelled', progress: 'Counted the words of 200 of 400 documents' },
      '/api/v1/cloud/jobs/J2': { id: 'J2', state: 'failed', error: 'It stopped at an error, which the server’s log gives.' },
    });
    const user = userEvent.setup();
    renderAt('/cloud');
    expect(await screen.findByText('The count was stopped before it finished.')).toBeTruthy();
    await user.click(screen.getByRole('button', { name: 'Count Again' }));
    expect(await screen.findByText('It stopped at an error, which the server’s log gives.')).toBeTruthy();
    expect(screen.getByRole('heading', { level: 2, name: 'Couldn’t Build Word Cloud' })).toBeTruthy();
    // A failed job is asked again too, the keyboard going to the page's heading as the button goes.
    await user.click(screen.getByRole('button', { name: 'Count Again' }));
    expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1, name: 'Word Cloud' }));
    await waitFor(() => expect(asked).toBe(3));
  });

  it('says why the server’s tagger draws no entity lens, and draws a range’s days with its way to Chronology', async () => {
    server({
      '/api/v1/cloud': (url: URL) =>
        url.searchParams.get('lens') === 'people'
          ? { ...cloud(url), source: 'live', state: 'lensUnavailable', terms: [], countLine: undefined,
              message: { title: 'Lens Unavailable on This Server', detail: 'This server’s tagger doesn’t recognize names.' } }
          : cloud(url),
    });
    const user = userEvent.setup();
    const { router } = renderAt('/cloud?scope=daterange%3A1962-10-01..1962-10-31&lens=people');
    expect(await screen.findByRole('heading', { level: 3, name: 'Lens Unavailable on This Server' })).toBeTruthy();
    expect(screen.getByText('This server’s tagger doesn’t recognize names.')).toBeTruthy();
    expect(scopeShown('Scope')).toBe('daterange');
    expect((screen.getByLabelText('Range start') as HTMLInputElement).value).toBe('1962-10-01');
    expect((screen.getByLabelText('Range end') as HTMLInputElement).value).toBe('1962-10-31');
    expect(screen.getByRole('link', { name: 'View in Chronology' }).getAttribute('href')).toBe('/chronology?from=1962-10-01&to=1962-10-31');
    // A day typed is applied by Show, not as it is typed.
    const start = screen.getByLabelText('Range start') as HTMLInputElement;
    await user.clear(start);
    await user.type(start, '1962-10-15');
    expect(router.state.location.search).toMatchObject({ scope: 'daterange:1962-10-01..1962-10-31' });
    await user.click(screen.getByRole('button', { name: 'Show' }));
    expect(router.state.location.search).toMatchObject({ scope: 'daterange:1962-10-15..1962-10-31' });
    // Chosen by the keyboard alone (S38f).
    await keyScope('Scope', 'all indexed', 'All Indexed Volumes');
    await waitFor(() => expect(router.state.location.search).toMatchObject({ scope: 'corpus' }));
    pickScope('Scope', 'daterange');
    await waitFor(() => expect(router.state.location.search).toMatchObject({ scope: 'daterange:1975-12-31..1976-12-31' }));
  });

  it('hides a word from this cloud alone, gives the keyboard to the next word, and brings it back on asking', async () => {
    const fetch = server();
    const user = userEvent.setup();
    renderAt('/cloud');
    await user.click(await screen.findByRole('button', { name: 'More for meeting-allTerms' }));
    await user.click(screen.getByRole('menuitem', { name: 'Hide in this word cloud' }));
    expect(screen.queryByRole('button', { name: 'meeting-allTerms' })).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'question-allTerms' }));
    expect(screen.getByText('meeting-allTerms hidden from this word cloud')).toBeTruthy();
    expect(screen.getByText('4 terms')).toBeTruthy();
    await user.click(screen.getByRole('button', { name: 'Show 1 hidden word' }));
    expect(screen.getByRole('button', { name: 'meeting-allTerms' })).toBeTruthy();
    expect(document.activeElement).toBe(screen.getByRole('heading', { level: 3, name: 'Terms by count' }));
    expect(fetch.mock.calls.some(([, init]) => init?.method === 'POST')).toBe(false);
  });

  it('hides a word in this lens through the reader’s settings, which the cloud is then asked under', async () => {
    let held: Preferences = preferences;
    const fetch = server({
      '/api/v1/me/preferences': () => held,
      'POST /api/v1/me/preferences/hidden-words': (_url: URL, init?: RequestInit) => {
        const body = JSON.parse(String(init?.body)) as { word: string; lens?: string };
        held = { ...held, wordCloud: { ...held.wordCloud, lensStopwords: { [body.lens!]: [body.word] } } };
        return held;
      },
    });
    const user = userEvent.setup();
    renderAt('/cloud');
    await user.click(await screen.findByRole('button', { name: 'More for government-allTerms' }));
    await user.click(screen.getByRole('menuitem', { name: 'Hide this word in this lens' }));
    const posted = fetch.mock.calls.find(([, init]) => init?.method === 'POST');
    expect(JSON.parse(String(posted?.[1]?.body))).toEqual({ word: 'government-allTerms', lens: 'allTerms' });
    expect(screen.queryByRole('button', { name: 'government-allTerms' })).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'meeting-allTerms' }));
    await waitFor(() =>
      expect(fetch.mock.calls.filter(([url]) => new URL(url, 'http://localhost').pathname === '/api/v1/cloud').length).toBe(2),
    );
  });

  describe('a word hidden from a large cloud, which is counted again as a job (S36c)', () => {
    /** Such a cloud's server: each word hidden starts a count, which goes on until `count` says it is done, or fails to start. */
    function countingServer() {
      let held: Preferences = preferences;
      const count: { stage: 'kept' | 'counting' | 'counted' | 'refused' } = { stage: 'kept' };
      server({
        '/api/v1/me/preferences': () => held,
        'POST /api/v1/me/preferences/hidden-words': (_url: URL, init?: RequestInit) => {
          const { word } = JSON.parse(String(init?.body)) as { word: string };
          const before = held.wordCloud.lensStopwords['allTerms'] ?? [];
          held = { ...held, wordCloud: { ...held.wordCloud, lensStopwords: { allTerms: [...before, word] } } };
          if (count.stage !== 'refused') count.stage = 'counting';
          return held;
        },
        '/api/v1/cloud': (url: URL) => {
          const whole = cloud(url);
          const hidden = held.wordCloud.lensStopwords['allTerms'] ?? [];
          if (count.stage === 'refused' && hidden.length > 0) return new ProblemAnswer(503, 'UNAVAILABLE', 'This server is busy.');
          return count.stage === 'counting'
            ? { ...whole, source: 'live', state: 'counting', terms: [], countLine: undefined,
                message: { title: 'Building word cloud…', detail: 'Counting.' }, job: { id: 'J1', state: 'running' } }
            : { ...whole, terms: whole.terms.filter((term) => !hidden.includes(term.term)) };
        },
        '/api/v1/cloud/jobs/J1': () => ({ id: 'J1', state: count.stage === 'counted' ? 'succeeded' : 'running' }),
      });
      return count;
    }

    async function hide(user: ReturnType<typeof userEvent.setup>, word: string) {
      await user.click(await screen.findByRole('button', { name: `More for ${word}` }));
      await user.click(screen.getByRole('menuitem', { name: 'Hide this word in this lens' }));
    }

    const scopeHeading = () => screen.getByRole('heading', { level: 2, name: 'All Indexed Volumes' });
    const word = (name: string) => screen.findByRole('button', { name }, { timeout: 4000 });

    it('gives the scope’s heading the keyboard while its list is away, then the word in that place', async () => {
      const count = countingServer();
      const user = userEvent.setup();
      renderAt('/cloud');
      await hide(user, 'meeting-allTerms');
      expect(await screen.findByRole('heading', { level: 2, name: 'Building word cloud…' })).toBeTruthy();
      expect(screen.queryByRole('table')).toBeNull();
      expect(document.activeElement).toBe(scopeHeading());
      count.stage = 'counted';
      const next = await word('question-allTerms');
      expect(document.activeElement).toBe(next);
    });

    it.each([
      ['brings a reader at the keyboard to that word', true],
      ['leaves the page where it stands for one at a pointer, who may have scrolled on', false],
    ])('%s', async (_, keyboard) => {
      const count = countingServer();
      const user = userEvent.setup();
      renderAt('/cloud');
      await hide(user, 'meeting-allTerms');
      expect(await screen.findByRole('heading', { level: 2, name: 'Building word cloud…' })).toBeTruthy();
      // jsdom takes every focus for the keyboard's, where a browser knows the press that gave it.
      const heading = scopeHeading();
      const matches = heading.matches.bind(heading);
      vi.spyOn(heading, 'matches').mockImplementation((selector) => (selector === ':focus-visible' ? keyboard : matches(selector)));
      const focus = vi.spyOn(HTMLElement.prototype, 'focus');
      count.stage = 'counted';
      const next = await word('question-allTerms');
      expect(document.activeElement).toBe(next);
      expect(focus.mock.calls).toEqual([[{ preventScroll: !keyboard }]]);
      focus.mockRestore();
    });

    it('leaves a reader who has gone on meanwhile where they went', async () => {
      const count = countingServer();
      const user = userEvent.setup();
      renderAt('/cloud');
      await hide(user, 'meeting-allTerms');
      expect(await screen.findByRole('heading', { level: 2, name: 'Building word cloud…' })).toBeTruthy();
      const scope = scopePicker('Scope');
      scope.focus();
      count.stage = 'counted';
      expect(await word('question-allTerms')).toBeTruthy();
      expect(document.activeElement).toBe(scope);
    });

    it('leaves the keyboard at the heading after a long count, which a reader may be reading on through', async () => {
      const count = countingServer();
      const user = userEvent.setup();
      renderAt('/cloud');
      await hide(user, 'meeting-allTerms');
      expect(await screen.findByRole('heading', { level: 2, name: 'Building word cloud…' })).toBeTruthy();
      const now = performance.now.bind(performance);
      const clock = vi.spyOn(performance, 'now').mockImplementation(() => now() + 10_000);
      count.stage = 'counted';
      expect(await word('question-allTerms')).toBeTruthy();
      expect(document.activeElement).toBe(scopeHeading());
      clock.mockRestore();
    });

    it('gives the page’s heading the keyboard when the count can’t be asked for', async () => {
      const count = countingServer();
      const user = userEvent.setup();
      renderAt('/cloud');
      count.stage = 'refused';
      await hide(user, 'meeting-allTerms');
      expect(await screen.findByText('This server is busy.')).toBeTruthy();
      expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1, name: 'Word Cloud' }));
    });
  });

  it('asks the cloud again under a criterion only once the server has kept it, the box showing it at once', async () => {
    let held: Preferences = preferences;
    const answers: (() => void)[] = [];
    const fetch = server({
      '/api/v1/me/preferences': () => held,
      'PATCH /api/v1/me/preferences': (_url: URL, init?: RequestInit) => {
        const body = JSON.parse(String(init?.body)) as { wordCloud: Partial<Preferences['wordCloud']> };
        held = { ...held, wordCloud: { ...held.wordCloud, ...body.wordCloud } };
        const kept = held;
        return new Promise<Preferences>((resolve) => answers.push(() => resolve(kept)));
      },
    });
    const clouds = () => fetch.mock.calls.filter(([url]) => new URL(url, 'http://localhost').pathname === '/api/v1/cloud').length;
    const user = userEvent.setup();
    renderAt('/cloud');
    expect(await screen.findByRole('button', { name: 'More for government-allTerms' })).toBeTruthy();
    const box = screen.getByRole('checkbox', { name: 'Hide common diplomatic words' }) as HTMLInputElement;
    expect(box.checked).toBe(true);
    expect(clouds()).toBe(1);
    await user.click(box);
    expect(box.checked).toBe(false);
    await waitFor(() => expect(answers).toHaveLength(1));
    expect(clouds()).toBe(1);
    await act(async () => answers[0]!());
    await waitFor(() => expect(clouds()).toBe(2));
    expect(box.checked).toBe(false);
  });

  it('says what the cloud came to once the diplomatic words are shown, and nothing as a lens’s address opens (S36c)', async () => {
    let held: Preferences = preferences;
    server({
      '/api/v1/me/preferences': () => held,
      'PATCH /api/v1/me/preferences': (_url: URL, init?: RequestInit) => {
        const body = JSON.parse(String(init?.body)) as { wordCloud: Partial<Preferences['wordCloud']> };
        held = { ...held, wordCloud: { ...held.wordCloud, ...body.wordCloud } };
        return held;
      },
      '/api/v1/cloud': (url: URL) => ({ ...cloud(url), countLine: held.wordCloud.excludeBoilerplate ? '5 terms' : '9 terms' }),
    });
    const heard = hearing();
    renderAt('/cloud?lens=topics');
    expect(await screen.findByRole('button', { name: 'More for government-topics' })).toBeTruthy();
    await new Promise((resolve) => setTimeout(resolve, 700));
    expect(heard).toEqual([]);
    await userEvent.click(screen.getByRole('checkbox', { name: 'Hide common diplomatic words' }));
    await waitFor(() => expect(heard).toEqual(['9 terms']), { timeout: 2_000 });
  });

  it('draws the state a lens gives before asking whether it can be ranked by distinctiveness', async () => {
    server({
      '/api/v1/cloud': (url: URL) => ({ ...cloud(url), state: 'insufficientSignal', terms: [], message: { title: 'Not Enough Words', detail: 'Too few concepts.' } }),
    });
    window.localStorage.setItem('frus.wordcloud.measure', 'keyness');
    renderAt('/cloud');
    expect(await screen.findByRole('heading', { name: 'Not Enough Words' })).toBeTruthy();
    expect(screen.queryByRole('heading', { name: 'No Distinctive Ranking' })).toBeNull();
  });

  it('offers no list of the reader’s on a server that keeps none, and draws the states the server gives', async () => {
    server({
      '/api/v1/cloud': (url: URL) => ({ ...cloud(url), state: 'noTerms', terms: [], message: { title: 'Nothing Found for This Lens', detail: 'None of their nouns passed.' } }),
    }, { ...me, userData: false });
    renderAt('/cloud');
    expect(await screen.findByRole('heading', { name: 'Nothing Found for This Lens' })).toBeTruthy();
    expect(screen.getByText('None of their nouns passed.')).toBeTruthy();
    expect(screen.queryByRole('checkbox', { name: 'Hide common diplomatic words' })).toBeNull();
    expect(screen.queryByRole('link', { name: 'Word Cloud Settings' })).toBeNull();
  });
});
