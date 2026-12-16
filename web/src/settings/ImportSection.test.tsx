import { cleanup, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { ImportStatus, ImportTypeCount, ResearchImportReport, ResearchType } from '../api/types';
import { heldOff } from '../test/access';
import { exportContents, me } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';
import { reportOrder } from './ImportSection';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

/** The types a version-6 file cannot carry: the eight version 7 added, and version 8's templates. */
const later: ResearchType[] = [
  'ProjectLeadEntry',
  'SavedSearch',
  'WorkingCorpus',
  'CustomVolumeScope',
  'AnnotationReview',
  'SyncedPreferences',
  'PersonClusterOverride',
  'DocumentClassificationOverride',
  'CollectionTemplate',
];

/** A version-6 report: its types counted, the nine of 7 and 8 not carried. */
function report(changes: Partial<Record<ResearchType, Partial<ImportTypeCount>>> = {}, fields: Partial<ResearchImportReport> = {}): ResearchImportReport {
  const types = reportOrder.map((type) => ({
    type,
    carried: !later.includes(type),
    inFile: 0,
    added: 0,
    replaced: 0,
    kept: 0,
    setAside: 0,
    repeated: 0,
    ...changes[type],
  }));
  return {
    formatVersion: 6,
    exportedAt: '2026-10-25T02:38:23.000Z',
    types,
    formattedNotes: 0,
    formattingKept: 0,
    notesMadePlain: 0,
    summariesMadeAIGenerated: 0,
    headnoteDrafts: 0,
    summariesWithoutAuthorship: 0,
    inertEntries: 0,
    unlinkedCollections: [],
    searchableDocuments: 0,
    ...fields,
  };
}

const importId = 'A1B2C3D4-0000-4000-8000-000000000003';

function status(state: ImportStatus['state'], extra: Partial<ImportStatus> = {}): ImportStatus {
  return { id: importId, state, formatVersion: 6, report: null, problem: null, ...extra };
}

const file = () => new File(['{"formatVersion": 6}'], 'frus-research-export.json', { type: 'application/json' });

describe('Settings ▸ Data’s import', () => {
  it('sends the chosen export as it is, follows its job, and shows what came in, was replaced or was kept, in the export sheet’s order and words', async () => {
    const done = report(
      {
        ResearchNote: { inFile: 27, added: 21, repeated: 6 },
        UserTag: { inFile: 18, added: 17, kept: 1 },
        DocumentHighlight: { inFile: 9, added: 8, replaced: 1 },
        GeneratedSummary: { inFile: 5280, added: 5280 },
      },
      { headnoteDrafts: 3, inertEntries: 35, unlinkedCollections: [{ id: 'C1', name: 'Every covert action' }, { id: 'C2', name: ' ' }] },
    );
    const statuses = [status('queued'), status('running'), status('succeeded', { report: done })];
    let contentsRead = 0;
    const fetch = stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/export/contents': () => exportContents({ ResearchNote: contentsRead++ }),
      '/api/v1/me/notes': { total: 0, items: [] },
      'POST /api/v1/me/import': status('queued'),
      [`/api/v1/me/import/${importId}`]: () => statuses.shift() ?? status('succeeded', { report: done }),
    });
    const user = userEvent.setup();
    renderAt('/settings/data');
    const section = await screen.findByRole('region', { name: 'Import a JSON Export' });
    const button = within(section).getByRole('button', { name: 'Import' });
    expect(heldOff(button)).toBe(true);
    const chosen = file();
    await user.upload(within(section).getByLabelText('Export file'), chosen);
    await user.click(button);

    const post = fetch.mock.calls.find(([, init]) => init?.method === 'POST');
    expect(post?.[0]).toBe('/api/v1/me/import');
    expect(post?.[1]?.body).toBe(chosen);
    expect(post?.[1]?.headers).toEqual({ Accept: 'application/json', 'X-CSRF-Token': 'token-1', 'Content-Type': 'application/json' });
    await within(section).findByText('frus-research-export.json waits for the server’s other work…');
    expect(within(section).getByRole('status').textContent).toBe('frus-research-export.json waits for the server’s other work…');
    expect(within(section).getByLabelText('Export file').hasAttribute('disabled')).toBe(true);
    await within(section).findByText('Importing frus-research-export.json…', undefined, { timeout: 3_000 });
    await within(section).findByText('Imported frus-research-export.json', undefined, { timeout: 3_000 });

    expect(within(section).getByText('A version-6 export, written on October 25, 2026.')).toBeTruthy();
    // Five columns are wider than a narrow window: the region scrolls, by its own arrow keys too, and the page does not (S36c).
    const region = within(section).getByRole('region', { name: 'What the export held, and what became of it' });
    expect(region.tabIndex).toBe(0);
    const table = within(region).getByRole('table', { name: 'What the export held, and what became of it' });
    const rows = within(table)
      .getAllByRole('row')
      .map((row) => [...row.querySelectorAll('th, td')].map((cell) => cell.textContent));
    expect(rows[0]).toEqual(['Records', 'In the file', 'Came in', 'Replaced', 'Kept']);
    expect(rows.slice(1).map((row) => row[0])).toEqual([
      'Research Notes',
      'Tags',
      'Tag Assignments',
      'Highlights',
      'Collections',
      'Collection Entries',
      'Custom Prompts',
      'Projects',
      'Archives Visits',
      'Archives Visit Documents',
      'Archives Visit Targets',
      'Documents Visited',
      'Searches Executed',
      'Collections Exported',
      'Generated Summaries',
    ]);
    expect(rows[1]).toEqual(['Research Notes', '27', '21', '0', '0']);
    expect(rows[4]).toEqual(['Highlights', '9', '8', '1', '0']);
    expect(rows[15]).toEqual(['Generated Summaries', '5,280', '5,280', '0', '0']);
    expect(
      within(section)
        .getAllByRole('listitem')
        .map((item) => item.textContent),
    ).toEqual([
      'Replaced: you had an older copy here. Kept: you had a copy as new or newer.',
      'A version-6 export carries no Saved Searches, Working Corpora, Volume Scopes, Classification Corrections, Person Corrections, Reviewed Changes, Suggested Next Leads, Synced Settings, and Collection Templates.',
      '6 of the research notes came twice in the file: each is kept once, the newer copy.',
      '3 summaries are collections’ headnote drafts, which no list of a document’s summaries shows.',
      '35 collection entries have no document. A version-6 export does not say what they were, section headings, note blocks or apparatus blocks, so they are kept as entries this server does not show.',
      'These smart collections keep their link to a saved search this export does not carry:Every covert action: The linked saved search could not be found. It may have been deleted.Untitled Collection: The linked saved search could not be found. It may have been deleted.',
      'Every covert action: The linked saved search could not be found. It may have been deleted.',
      'Untitled Collection: The linked saved search could not be found. It may have been deleted.',
    ]);
    // What it brought is read again: what an export carries, the count of notes among it.
    await waitFor(() => expect(contentsRead).toBeGreaterThan(1));
    expect(heldOff(button)).toBe(false);
  });

  it('says which notes an older export left plain, and which summaries it left as AI summaries, beside the formatting kept', async () => {
    const done = report(
      { ResearchNote: { inFile: 4, replaced: 3, kept: 1 }, GeneratedSummary: { inFile: 3, replaced: 2, kept: 1 } },
      { formatVersion: 4, formattedNotes: 1, formattingKept: 1, notesMadePlain: 2, summariesMadeAIGenerated: 1, summariesWithoutAuthorship: 3 },
    );
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/export/contents': exportContents(),
      '/api/v1/me/notes': { total: 0, items: [] },
      'POST /api/v1/me/import': status('running'),
      [`/api/v1/me/import/${importId}`]: status('succeeded', { formatVersion: 4, report: done }),
    });
    const user = userEvent.setup();
    renderAt('/settings/data');
    const section = await screen.findByRole('region', { name: 'Import a JSON Export' });
    await user.upload(within(section).getByLabelText('Export file'), file());
    await user.click(within(section).getByRole('button', { name: 'Import' }));
    await within(section).findByText('Imported frus-research-export.json', undefined, { timeout: 3_000 });
    const items = within(section)
      .getAllByRole('listitem')
      .map((item) => item.textContent);
    expect(items).toContain('One note keeps formatting this server cannot show: it opens as plain text until you edit it here.');
    expect(items).toContain(
      '2 notes are now plain text: an export before version 7 cannot carry a note’s formatting, and this one replaced their text.',
    );
    expect(items).toContain(
      'One summary is now shown as an AI summary: an export before version 5 cannot say who wrote a summary, and this one replaced the summary’s text.',
    );
    expect(items).toContain('3 summaries say nothing of who wrote them, as exports before version 5 do, and are shown as AI summaries.');
  });

  it('says why a file was refused, keeps nothing of it, and lets another be chosen', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/export/contents': exportContents(),
      '/api/v1/me/notes': { total: 0, items: [] },
      'POST /api/v1/me/import': new ProblemAnswer(400, 'UNSUPPORTED_FORMAT_VERSION', 'This export is format version 9, and this server reads versions 1 to 8. Update the server, then import it again.'),
    });
    const user = userEvent.setup();
    renderAt('/settings/data');
    const section = await screen.findByRole('region', { name: 'Import a JSON Export' });
    await user.upload(within(section).getByLabelText('Export file'), file());
    await user.click(within(section).getByRole('button', { name: 'Import' }));
    expect((await within(section).findByRole('alert')).textContent).toBe(
      'frus-research-export.json could not be imported. Nothing of it was kept. This export is format version 9, and this server reads versions 1 to 8. Update the server, then import it again.',
    );
    expect(heldOff(within(section).getByRole('button', { name: 'Import' }))).toBe(false);
    expect(within(section).queryByRole('table')).toBeNull();
  });

  it('says why a job failed', async () => {
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/export/contents': exportContents(),
      '/api/v1/me/notes': { total: 0, items: [] },
      'POST /api/v1/me/import': status('running'),
      [`/api/v1/me/import/${importId}`]: status('failed', { problem: { code: 'INVALID_EXPORT', detail: 'This export could not be read: notes is missing.' } }),
    });
    const user = userEvent.setup();
    renderAt('/settings/data');
    const section = await screen.findByRole('region', { name: 'Import a JSON Export' });
    await user.upload(within(section).getByLabelText('Export file'), file());
    await user.click(within(section).getByRole('button', { name: 'Import' }));
    expect((await within(section).findByRole('alert', undefined, { timeout: 3_000 })).textContent).toBe(
      'frus-research-export.json could not be imported. Nothing of it was kept. This export could not be read: notes is missing.',
    );
  });

  it('says when the import can no longer be followed, as after the server restarts, stops asking, and lets another start', async () => {
    let asked = 0;
    stubServer({
      '/readyz': ready,
      '/api/v1/me': me,
      '/api/v1/me/export/contents': exportContents(),
      '/api/v1/me/notes': { total: 0, items: [] },
      'POST /api/v1/me/import': status('running'),
      [`/api/v1/me/import/${importId}`]: () => {
        asked += 1;
        return new ProblemAnswer(404, 'IMPORT_NOT_FOUND', `You have no import with the id ${importId}.`);
      },
    });
    const user = userEvent.setup();
    renderAt('/settings/data');
    const section = await screen.findByRole('region', { name: 'Import a JSON Export' });
    await user.upload(within(section).getByLabelText('Export file'), file());
    await user.click(within(section).getByRole('button', { name: 'Import' }));
    expect((await within(section).findByRole('alert')).textContent).toBe(
      `The import of frus-research-export.json can no longer be followed, as after the server restarts, so whether it finished is not known here. Importing the file again changes nothing it brought. You have no import with the id ${importId}.`,
    );
    expect(within(section).getByRole('status').textContent).toBe('');
    expect(heldOff(within(section).getByRole('button', { name: 'Import' }))).toBe(false);
    const after = asked;
    await new Promise((done) => setTimeout(done, 1_200));
    expect(asked).toBe(after);
  });

  it('is not offered by a server that keeps no user data', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': { ...me, userData: false } });
    renderAt('/settings/data');
    await screen.findByText('This server keeps no tags or other research data of yours: it is read-only.');
    expect(screen.queryByRole('region', { name: 'Import a JSON Export' })).toBeNull();
  });
});
