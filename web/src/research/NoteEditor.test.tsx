import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import {
  createBrowserHistory,
  createMemoryHistory,
  createRootRoute,
  createRoute,
  createRouter,
  Outlet,
  type RouterHistory,
  RouterProvider,
} from '@tanstack/react-router';
import { act, cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import type { ReactNode } from 'react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { NoteRun, ProjectList, UserTag } from '../api/types';
import { noteQuery } from '../api/userData';
import { resetPreferences } from '../settings/preferences';
import { said } from '../test/access';
import { asEditor, berlin, documentPaths, me, note, renderWithClient, revisit, sent, summary } from '../test/notes';
import { ProblemAnswer, stubServer } from '../test/renderRoute';
import { NoteEditor as Editor } from './NoteEditor';

/** As the screen that opens it, an editor's, hands it its client. */
const NoteEditor = asEditor(Editor);

// The formatting editor stands in here: its own tests drive Tiptap. This one shows the text it was
// given, reports a formatted edit, and adds a summary as the real one's handle does; while `loading`
// is unsettled, it is still being loaded.
const fake = vi.hoisted(() => ({ fail: false, unreadable: false, loading: null as Promise<void> | null }));
vi.mock('../editor/RichTextEditor', async () => {
  const React = await import('react');
  type Props = {
    runs: NoteRun[] | null;
    text: string;
    label: string;
    onChange: (runs: NoteRun[]) => void;
    onDiscard: () => void;
    onUnreadable: () => void;
    ref?: React.Ref<{ insertSummary: (text: string) => void; focus: () => void }>;
  };
  const plain = { bold: false, italic: false, underline: false };
  function FakeEditor(props: Props) {
    if (fake.fail) throw new Error('The chunk could not be loaded.');
    if (fake.loading) React.use(fake.loading);
    const [runs, setRuns] = React.useState<NoteRun[]>(props.runs ?? (props.text ? [{ text: props.text, ...plain }] : []));
    const { onUnreadable } = props;
    React.useEffect(() => {
      if (fake.unreadable) onUnreadable();
    }, [onUnreadable]);
    const change = (next: NoteRun[]) => {
      setRuns(next);
      props.onChange(next);
    };
    React.useImperativeHandle(props.ref, () => ({
      insertSummary: (text: string) => change([...runs, { text: runs.length > 0 ? `\n\n${text}` : text, ...plain }]),
      focus: () => {},
    }));
    return React.createElement(
      'div',
      { 'data-testid': 'formatted' },
      React.createElement('p', { 'aria-label': props.label }, runs.map((run) => run.text).join('')),
      React.createElement('button', { type: 'button', onClick: () => change([{ text: 'Bold', ...plain, bold: true }, { text: ' words', ...plain }]) }, 'Format'),
      React.createElement('button', { type: 'button', onClick: () => props.onDiscard() }, 'Escape in the text'),
    );
  }
  return { default: FakeEditor };
});

const noteId = 'N0000000-0000-4000-8000-000000000000';
const notePath = `/api/v1/me/notes/${noteId}`;

beforeEach(() => {
  resetPreferences();
  window.localStorage.clear();
  fake.fail = false;
  fake.unreadable = false;
  fake.loading = null;
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

/** The server's answers for the editor, with the user's tags as the test changes them. */
function server(answers: Record<string, unknown> = {}, tags: UserTag[] = [berlin, revisit]) {
  return stubServer({
    '/api/v1/me': me,
    '/api/v1/me/tags': () => ({ total: tags.length, items: tags }),
    '/api/v1/me/projects': { total: 0, items: [] },
    [documentPaths.summaries]: { volumeId: 'frus1961-63v06', documentId: 'd1', items: [] },
    [documentPaths.notes]: { volumeId: 'frus1961-63v06', documentId: 'd1', items: [] },
    '/api/v1/me/notes': { total: 0, items: [] },
    ...answers,
  });
}

const changes = (fetch: ReturnType<typeof stubServer>, method: string) =>
  fetch.mock.calls.filter(([, init]) => init?.method === method).map(([url, init]) => [String(url), sent(init).body]);

function editNote(onClose = vi.fn()) {
  renderWithClient(<NoteEditor volumeId="frus1961-63v06" documentId="d1" note={{ id: noteId, volumeId: 'frus1961-63v06', documentId: 'd1' }} onClose={onClose} />);
  return onClose;
}

function newNote(onClose = vi.fn(), linkedHighlightId?: string) {
  renderWithClient(<NoteEditor volumeId="frus1961-63v06" documentId="d1" linkedHighlightId={linkedHighlightId} onClose={onClose} />);
  return onClose;
}

const plainMode = () => window.localStorage.setItem('frus.notes.editor.richText', 'false');

describe('the note editor', () => {
  it('is the app’s sheet: New Research Note, the Note section and its Formatting switch, Tags, Projects, Discard and Save', async () => {
    server();
    newNote();
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    expect(within(dialog).getByRole('heading', { level: 3, name: 'Note' })).toBeTruthy();
    const formatting = within(dialog).getByRole('switch', { name: 'Formatting' });
    expect(formatting).toHaveProperty('checked', true);
    expect(within(dialog).getByRole('group', { name: 'Tags' })).toBeTruthy();
    expect(await within(dialog).findByRole('checkbox', { name: 'Berlin' })).toBeTruthy();
    expect(within(dialog).getByRole('group', { name: 'Projects' })).toBeTruthy();
    expect(await within(dialog).findByText('No projects yet.')).toBeTruthy();
    // No summaries, no section; a new note has no Delete.
    expect(within(dialog).queryByRole('heading', { name: 'Generated Summaries' })).toBeNull();
    expect(within(dialog).queryByRole('button', { name: 'Delete' })).toBeNull();
    expect(within(dialog).getAllByRole('button').slice(-2).map((button) => button.textContent)).toEqual(['Discard', 'Save']);
    expect(await within(dialog).findByTestId('formatted')).toBeTruthy();
  });

  it('saves a new note typed with formatting off as plain text, on no project, with the tags ticked', async () => {
    plainMode();
    const fetch = server({ [`POST ${documentPaths.notes}`]: note({ id: noteId }) });
    const onClose = newNote();
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    const body = within(dialog).getByRole('textbox', { name: 'Research note body' });
    expect(document.activeElement).toBe(body);
    await userEvent.type(body, 'First line{Enter}Second');
    await userEvent.click(await within(dialog).findByRole('checkbox', { name: 'Revisit' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(changes(fetch, 'POST')).toEqual([
      [documentPaths.notes, { bodyText: 'First line\nSecond', runs: null, userTagIds: [revisit.id], projectIds: [], selectedSummaryIds: [] }],
    ]);
  });

  it('saves a new note written with formatting as runs, and one never written as empty plain text', async () => {
    let fetch = server({ [`POST ${documentPaths.notes}`]: note({ id: noteId }) });
    let onClose = newNote(vi.fn(), 'H0000000-0000-4000-8000-000000000000');
    let dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Format' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(changes(fetch, 'POST')[0]?.[1]).toEqual({
      bodyText: 'Bold words',
      runs: [
        { text: 'Bold', bold: true, italic: false, underline: false },
        { text: ' words', bold: false, italic: false, underline: false },
      ],
      userTagIds: [],
      projectIds: [],
      selectedSummaryIds: [],
      linkedHighlightId: 'H0000000-0000-4000-8000-000000000000',
    });
    cleanup();
    fetch = server({ [`POST ${documentPaths.notes}`]: note({ id: noteId }) });
    onClose = newNote();
    dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    await within(dialog).findByTestId('formatted');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(changes(fetch, 'POST')[0]?.[1]).toMatchObject({ bodyText: '', runs: null });
  });

  it('saves an edit to the tags alone without the text, so the store keeps the text and its formatting byte for byte', async () => {
    const runs: NoteRun[] = [{ text: 'Formatted', bold: true, italic: false, underline: false }];
    const fetch = server({
      [notePath]: note({ id: noteId, bodyText: 'Formatted', runs, userTagIds: [berlin.id] }),
      [`PUT ${notePath}`]: note({ id: noteId }),
    });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(document.activeElement).toBe(within(dialog).getByRole('heading', { level: 2, name: 'Edit Note' }));
    expect((await within(dialog).findByLabelText('Research note body')).textContent).toBe('Formatted');
    // The Formatting switch changes nothing by itself.
    await userEvent.click(within(dialog).getByRole('switch', { name: 'Formatting' }));
    expect(window.localStorage.getItem('frus.notes.editor.richText')).toBe('false');
    expect((within(dialog).getByRole('textbox', { name: 'Research note body' }) as HTMLTextAreaElement).value).toBe('Formatted');
    await userEvent.click(await within(dialog).findByRole('checkbox', { name: 'Revisit' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(changes(fetch, 'PUT')).toEqual([[notePath, { userTagIds: [berlin.id, revisit.id], projectIds: [], selectedSummaryIds: [] }]]);
  });

  it('sends the text as plain, its runs null, once it is typed with formatting off, as the app’s setPlainBody drops the formatting', async () => {
    plainMode();
    const fetch = server({
      [notePath]: note({ id: noteId, bodyText: 'Formatted', runs: [{ text: 'Formatted', bold: true, italic: false, underline: false }] }),
      [`PUT ${notePath}`]: note({ id: noteId }),
    });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.type(await within(dialog).findByRole('textbox', { name: 'Research note body' }), ' again');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(changes(fetch, 'PUT')[0]?.[1]).toEqual({ bodyText: 'Formatted again', runs: null, userTagIds: [], projectIds: [], selectedSummaryIds: [] });
  });

  it('sends the runs of an edit made with formatting on', async () => {
    const fetch = server({ [notePath]: note({ id: noteId, bodyText: 'Plain' }), [`PUT ${notePath}`]: note({ id: noteId }) });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Format' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(changes(fetch, 'PUT')[0]?.[1]).toMatchObject({ bodyText: 'Bold words', runs: [{ text: 'Bold', bold: true }, { text: ' words', bold: false }] });
  });

  it('keeps ids its lists do not show, a tag gone or a project only the Mac’s data names, as the note has them', async () => {
    const fetch = server({
      [notePath]: note({ id: noteId, userTagIds: ['GONE0000-0000-4000-8000-000000000000', berlin.id], projectIds: ['P0000000-0000-4000-8000-000000000000'] }),
      [`PUT ${notePath}`]: note({ id: noteId }),
    });
    editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.click(await within(dialog).findByRole('checkbox', { name: 'Berlin' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(changes(fetch, 'PUT')).toHaveLength(1));
    expect(changes(fetch, 'PUT')[0]?.[1]).toMatchObject({
      userTagIds: ['GONE0000-0000-4000-8000-000000000000'],
      projectIds: ['P0000000-0000-4000-8000-000000000000'],
    });
  });

  it('makes a tag at once from its field, ticked, which Discard keeps, as the app’s does', async () => {
    plainMode();
    const made: UserTag = { id: 'M0000000-0000-4000-8000-000000000000', name: 'Primary source' };
    const tags = [berlin];
    const fetch = server(
      {
        'POST /api/v1/me/tags': () => {
          tags.push(made);
          return made;
        },
      },
      tags,
    );
    const onClose = newNote();
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    const field = within(dialog).getByRole('textbox', { name: 'New tag name' });
    const add = within(dialog).getByRole('button', { name: 'Add' });
    expect(add.getAttribute('aria-disabled')).toBe('true');
    // Empty, Add makes nothing.
    await userEvent.click(add);
    await userEvent.type(field, '  Primary source {Enter}');
    expect(await within(dialog).findByRole('checkbox', { name: 'Primary source' })).toHaveProperty('checked', true);
    expect(within(dialog).getByText('Tag Primary source created and selected')).toBeTruthy();
    expect(changes(fetch, 'POST')).toEqual([['/api/v1/me/tags', { name: 'Primary source' }]]);
    // The tag ticked is a change, which Discard asks about; Discard Changes leaves the tag made.
    await userEvent.click(within(dialog).getByRole('button', { name: 'Discard' }));
    const question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    expect(onClose).not.toHaveBeenCalled();
    await userEvent.click(within(question).getByRole('button', { name: 'Discard Changes' }));
    expect(onClose).toHaveBeenCalledWith('discarded');
    expect(fetch.mock.calls.some(([, init]) => init?.method === 'DELETE')).toBe(false);
  });

  it('keeps focus on Add, pressed by keyboard, while the tag is made and after', async () => {
    plainMode();
    const made: UserTag = { id: 'M0000000-0000-4000-8000-000000000000', name: 'Primary source' };
    let answer: (tag: UserTag) => void = () => {};
    server({ 'POST /api/v1/me/tags': () => new Promise<UserTag>((resolve) => (answer = resolve)) }, [berlin]);
    newNote();
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    await userEvent.type(within(dialog).getByRole('textbox', { name: 'New tag name' }), 'Primary source');
    const add = within(dialog).getByRole('button', { name: 'Add' });
    add.focus();
    await userEvent.keyboard('{Enter}');
    await waitFor(() => expect(add.getAttribute('aria-disabled')).toBe('true'));
    // Not disabled outright, which would send its focus to the page's body.
    expect(add).toHaveProperty('disabled', false);
    expect(document.activeElement).toBe(add);
    answer(made);
    expect(await within(dialog).findByRole('checkbox', { name: 'Primary source' })).toHaveProperty('checked', true);
    expect(document.activeElement).toBe(add);
  });

  it('says an empty tag list in the app’s words', async () => {
    server({}, []);
    newNote();
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    expect(await within(dialog).findByText('No tags yet — add one below.')).toBeTruthy();
  });

  it('inserts a summary’s text after a blank line, as the app’s Insert into note, and Remove from note only unticks it', async () => {
    plainMode();
    const first = summary({ id: 'S1000000-0000-4000-8000-000000000000', responseText: 'First summary.' });
    const second = summary({ id: 'S2000000-0000-4000-8000-000000000000', responseText: 'Second summary.', authorship: 'aiGenerated', editable: false });
    const fetch = server({
      [notePath]: note({ id: noteId, bodyText: 'My note' }),
      [documentPaths.summaries]: { volumeId: 'frus1961-63v06', documentId: 'd1', items: [first, second] },
      [`PUT ${notePath}`]: note({ id: noteId }),
    });
    editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const section = await within(dialog).findByRole('region', { name: 'Generated Summaries' });
    const rows = within(section).getAllByRole('listitem');
    expect(rows.map((row) => row.querySelector('p')?.textContent)).toEqual(['First summary.', 'Second summary.']);
    await userEvent.click(within(rows[1]!).getByRole('button', { name: 'Insert into note' }));
    expect((within(dialog).getByRole('textbox', { name: 'Research note body' }) as HTMLTextAreaElement).value).toBe('My note\n\nSecond summary.');
    // Where it went, which the button pressed doesn't say.
    await waitFor(() => expect(said()).toBe('The summary is at the end of the note.'));
    await userEvent.click(within(rows[0]!).getByRole('button', { name: 'Insert into note' }));
    await userEvent.click(within(rows[1]!).getByRole('button', { name: 'Remove from note' }));
    expect(within(rows[1]!).getByRole('button', { name: 'Insert into note' })).toBeTruthy();
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(changes(fetch, 'PUT')).toHaveLength(1));
    expect(changes(fetch, 'PUT')[0]?.[1]).toEqual({
      bodyText: 'My note\n\nSecond summary.\n\nFirst summary.',
      runs: null,
      userTagIds: [],
      projectIds: [],
      selectedSummaryIds: [first.id],
    });
  });

  it('shows a structured summary as its fields, and inserts them as Label: text paragraphs, as the app has since #1824', async () => {
    plainMode();
    const structured = summary({
      id: 'S3000000-0000-4000-8000-000000000000',
      responseText: '{"Summary": "A meeting.", "KeyParticipants": "Rusk"}',
      responseFormat: 'structured',
      authorship: 'aiGenerated',
      editable: false,
      reading: {
        fields: [
          { label: 'Key Participants', text: 'Rusk' },
          { label: 'Summary', text: 'A meeting.' },
        ],
        text: 'Key Participants: Rusk\n\nSummary: A meeting.',
        line: 'Key Participants: Rusk Summary: A meeting.',
      },
    });
    server({
      [notePath]: note({ id: noteId, bodyText: '' }),
      [documentPaths.summaries]: { volumeId: 'frus1961-63v06', documentId: 'd1', items: [structured] },
    });
    editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const section = await within(dialog).findByRole('region', { name: 'Generated Summaries' });
    const row = within(section).getByRole('listitem');
    expect([...row.querySelectorAll('strong')].map((label) => label.textContent)).toEqual(['Key Participants:', 'Summary:']);
    await userEvent.click(within(row).getByRole('button', { name: 'Insert into note' }));
    expect((within(dialog).getByRole('textbox', { name: 'Research note body' }) as HTMLTextAreaElement).value).toBe(
      'Key Participants: Rusk\n\nSummary: A meeting.',
    );
  });

  it('inserts a summary into the formatted text, keeping its formatting, the web’s own', async () => {
    const only = summary({ id: 'S1000000-0000-4000-8000-000000000000', responseText: 'A summary.' });
    const fetch = server({
      [notePath]: note({ id: noteId, bodyText: 'Bold', runs: [{ text: 'Bold', bold: true, italic: false, underline: false }] }),
      [documentPaths.summaries]: { volumeId: 'frus1961-63v06', documentId: 'd1', items: [only] },
      [`PUT ${notePath}`]: note({ id: noteId }),
    });
    editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await within(dialog).findByTestId('formatted');
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Insert into note' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(changes(fetch, 'PUT')).toHaveLength(1));
    expect(changes(fetch, 'PUT')[0]?.[1]).toMatchObject({
      bodyText: 'Bold\n\nA summary.',
      runs: [{ text: 'Bold', bold: true }, { text: '\n\nA summary.', bold: false }],
      selectedSummaryIds: [only.id],
    });
  });

  it('inserts a summary into a formatted note while the formatting editor is still loading, keeping its formatting', async () => {
    let loaded: () => void = () => {};
    fake.loading = new Promise<void>((resolve) => (loaded = resolve));
    const only = summary({ id: 'S1000000-0000-4000-8000-000000000000', responseText: 'A summary.' });
    const fetch = server({
      [notePath]: note({ id: noteId, bodyText: 'Bold', runs: [{ text: 'Bold', bold: true, italic: false, underline: false }] }),
      [documentPaths.summaries]: { volumeId: 'frus1961-63v06', documentId: 'd1', items: [only] },
      [`PUT ${notePath}`]: note({ id: noteId }),
    });
    editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(await within(dialog).findByText('Loading the editor…')).toBeTruthy();
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Insert into note' }));
    // Once it has loaded, the editor opens on the note with the summary, formatted as it was.
    await act(async () => loaded());
    expect((await within(dialog).findByLabelText('Research note body')).textContent).toBe('Bold\n\nA summary.');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(changes(fetch, 'PUT')).toHaveLength(1));
    expect(changes(fetch, 'PUT')[0]?.[1]).toEqual({
      bodyText: 'Bold\n\nA summary.',
      runs: [
        { text: 'Bold\n\n', bold: true, italic: false, underline: false },
        { text: 'A summary.', bold: false, italic: false, underline: false },
      ],
      userTagIds: [],
      projectIds: [],
      selectedSummaryIds: [only.id],
    });
  });

  it('starts from the note as the server has it now, not from a copy an earlier opening left', async () => {
    const fetch = server({ [notePath]: note({ id: noteId, bodyText: 'Changed elsewhere' }), [`PUT ${notePath}`]: note({ id: noteId }) });
    const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
    client.setQueryData(noteQuery(noteId).queryKey, note({ id: noteId, bodyText: 'As it was', userTagIds: [revisit.id] }));
    render(
      <QueryClientProvider client={client}>
        <NoteEditor volumeId="frus1961-63v06" documentId="d1" note={{ id: noteId, volumeId: 'frus1961-63v06', documentId: 'd1' }} onClose={vi.fn()} />
      </QueryClientProvider>,
    );
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect((await within(dialog).findByLabelText('Research note body')).textContent).toBe('Changed elsewhere');
    expect(await within(dialog).findByRole('checkbox', { name: 'Revisit' })).toHaveProperty('checked', false);
    await userEvent.click(within(dialog).getByRole('checkbox', { name: 'Berlin' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(changes(fetch, 'PUT')).toHaveLength(1));
    expect(changes(fetch, 'PUT')[0]?.[1]).toEqual({ userTagIds: [berlin.id], projectIds: [], selectedSummaryIds: [] });
  });

  it('says a note deleted elsewhere is gone though an earlier opening left a copy, and lets the copy go when a save is refused', async () => {
    const refusal = () => new ProblemAnswer(404, 'NOTE_NOT_FOUND', 'You have no note with the id N0000000.');
    server({ [notePath]: refusal() });
    const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
    client.setQueryData(noteQuery(noteId).queryKey, note({ id: noteId, bodyText: 'As it was' }));
    render(
      <QueryClientProvider client={client}>
        <NoteEditor volumeId="frus1961-63v06" documentId="d1" note={{ id: noteId, volumeId: 'frus1961-63v06', documentId: 'd1' }} onClose={vi.fn()} />
      </QueryClientProvider>,
    );
    let dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect((await within(dialog).findByRole('alert')).textContent).toBe('You have no note with the id N0000000.');
    expect(within(dialog).queryByRole('button', { name: 'Save' })).toBeNull();
    cleanup();

    // Deleted after the editor read it: the save is refused, and the note's copy goes with it.
    let gone = false;
    server({
      [notePath]: () => (gone ? refusal() : note({ id: noteId, bodyText: 'Text' })),
      [`PUT ${notePath}`]: () => {
        gone = true;
        return refusal();
      },
    });
    const { client: other } = renderWithClient(
      <NoteEditor volumeId="frus1961-63v06" documentId="d1" note={{ id: noteId, volumeId: 'frus1961-63v06', documentId: 'd1' }} onClose={vi.fn()} />,
    );
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await within(dialog).findByLabelText('Research note body');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    expect((await within(dialog).findByRole('alert')).textContent).toBe('You have no note with the id N0000000.');
    await waitFor(() => expect(other.getQueryData(noteQuery(noteId).queryKey)).toBeUndefined());
  });

  it('deletes a note it edits from Delete once All Notes’ question is answered, Cancel first, as the app’s editor asks since #1941', async () => {
    const fetch = server({ [notePath]: note({ id: noteId }), [`DELETE ${notePath}`]: null });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const remove = await within(dialog).findByRole('button', { name: 'Delete' });
    await userEvent.click(remove);
    let question = await screen.findByRole('alertdialog', { name: 'Delete Note?' });
    expect(question.textContent).toContain('This note will be permanently deleted.');
    expect(within(question).getAllByRole('button').map((button) => button.textContent)).toEqual(['Cancel', 'Delete']);
    expect(document.activeElement).toBe(within(question).getByRole('button', { name: 'Cancel' }));
    // Cancel: nothing is deleted, the editor stays, and focus goes back to its Delete.
    await userEvent.click(within(question).getByRole('button', { name: 'Cancel' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(remove));
    expect(onClose).not.toHaveBeenCalled();
    expect(changes(fetch, 'DELETE')).toEqual([]);
    // Escape is Cancel too.
    await userEvent.click(remove);
    question = await screen.findByRole('alertdialog', { name: 'Delete Note?' });
    fireEvent(question, new Event('cancel', { cancelable: true }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(changes(fetch, 'DELETE')).toEqual([]);
    // Delete deletes it, and the editor goes.
    await userEvent.click(remove);
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Delete Note?' })).getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('deleted'));
    expect(changes(fetch, 'DELETE')).toEqual([[notePath, undefined]]);
  });

  it('discards on Escape, from the dialog and from the formatted text, and sends nothing', async () => {
    const fetch = server({ [notePath]: note({ id: noteId }) });
    let onClose = editNote();
    let dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await within(dialog).findByTestId('formatted');
    fireEvent(dialog, new Event('cancel', { cancelable: true }));
    expect(onClose).toHaveBeenCalledWith('discarded');
    cleanup();
    onClose = editNote();
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Escape in the text' }));
    expect(onClose).toHaveBeenCalledWith('discarded');
    expect(fetch.mock.calls.some(([, init]) => init?.method && init.method !== 'GET')).toBe(false);
  });

  it('asks Discard Changes? before Discard or Escape lets an edit go: Keep Editing keeps it, and Discard Changes leaves the note as it was', async () => {
    plainMode();
    const fetch = server({ [notePath]: note({ id: noteId, bodyText: 'Kennedy writes warmly.' }) });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const body = await within(dialog).findByRole<HTMLTextAreaElement>('textbox', { name: 'Research note body' });
    await userEvent.type(body, ' More.');
    // Discard asks, in the app's words for an edit, Keep Editing first and focused.
    const discardButton = within(dialog).getByRole('button', { name: 'Discard' });
    await userEvent.click(discardButton);
    let question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    expect(question.textContent).toContain('Your changes to this note have not been saved.');
    expect(within(question).getAllByRole('button').map((button) => button.textContent)).toEqual(['Keep Editing', 'Discard Changes']);
    expect(document.activeElement).toBe(within(question).getByRole('button', { name: 'Keep Editing' }));
    await userEvent.click(within(question).getByRole('button', { name: 'Keep Editing' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(body.value).toBe('Kennedy writes warmly. More.');
    await waitFor(() => expect(document.activeElement).toBe(discardButton));
    // Escape in the text asks too, taken at the key, so the browser closes nothing; the question's own Escape keeps
    // the edit, and focus goes back to the text.
    body.focus();
    expect(fireEvent.keyDown(body, { key: 'Escape' })).toBe(false);
    question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    fireEvent(question, new Event('cancel', { cancelable: true }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(body));
    expect(onClose).not.toHaveBeenCalled();
    // The question takes its Escape at the key too, so no close of the browser's comes of it.
    expect(fireEvent.keyDown(body, { key: 'Escape' })).toBe(false);
    question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    expect(fireEvent.keyDown(within(question).getByRole('button', { name: 'Keep Editing' }), { key: 'Escape' })).toBe(false);
    expect(screen.queryByRole('alertdialog')).toBeNull();
    await waitFor(() => expect(document.activeElement).toBe(body));
    expect(onClose).not.toHaveBeenCalled();
    // Discard Changes leaves the note as it was.
    await userEvent.click(discardButton);
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Discard Changes?' })).getByRole('button', { name: 'Discard Changes' }));
    expect(onClose).toHaveBeenCalledWith('discarded');
    expect(fetch.mock.calls.some(([, init]) => init?.method && init.method !== 'GET')).toBe(false);
  });

  it('asks of a new note’s text in the app’s words for a note never saved, and lets it go at once once the text is taken back', async () => {
    plainMode();
    server();
    const onClose = newNote();
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    const body = within(dialog).getByRole<HTMLTextAreaElement>('textbox', { name: 'Research note body' });
    await userEvent.type(body, 'A');
    const discardButton = within(dialog).getByRole('button', { name: 'Discard' });
    await userEvent.click(discardButton);
    const question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    expect(question.textContent).toContain('This note has not been saved.');
    await userEvent.click(within(question).getByRole('button', { name: 'Keep Editing' }));
    // Focus back on Discard, a frame after the question has gone, before the text is typed in again.
    await waitFor(() => expect(document.activeElement).toBe(discardButton));
    await userEvent.type(body, '{Backspace}');
    expect(body.value).toBe('');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Discard' }));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(onClose).toHaveBeenCalledWith('discarded');
  });

  it('asks nothing where nothing would be lost: a tag ticked and unticked, the text typed and taken back, Save, and a note not yet read', async () => {
    plainMode();
    const fetch = server({ [notePath]: note({ id: noteId, bodyText: 'Kennedy writes warmly.' }), [`PUT ${notePath}`]: note({ id: noteId }) });
    let onClose = editNote();
    let dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const body = await within(dialog).findByRole('textbox', { name: 'Research note body' });
    const tag = within(dialog).getByRole('checkbox', { name: 'Berlin' });
    await userEvent.click(tag);
    await userEvent.click(tag);
    await userEvent.type(body, 'x{Backspace}');
    expect(fireEvent.keyDown(body, { key: 'Escape' })).toBe(false);
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(onClose).toHaveBeenCalledWith('discarded');
    // Save asks nothing.
    cleanup();
    onClose = editNote();
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.type(await within(dialog).findByRole('textbox', { name: 'Research note body' }), ' More.');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(changes(fetch, 'PUT')).toHaveLength(1);
    // A note whose read has not come holds nothing to lose.
    cleanup();
    server({ [notePath]: () => new Promise(() => {}) });
    onClose = editNote();
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.click(within(dialog).getByRole('button', { name: 'Discard' }));
    expect(onClose).toHaveBeenCalledWith('discarded');
  });

  it('asks before a change of formatting alone goes, the formatted text’s own Escape among the ways out', async () => {
    server({ [notePath]: note({ id: noteId, bodyText: 'Bold words' }) });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Format' }));
    await userEvent.click(within(dialog).getByRole('button', { name: 'Escape in the text' }));
    expect(await screen.findByRole('alertdialog', { name: 'Discard Changes?' })).toBeTruthy();
    expect(onClose).not.toHaveBeenCalled();
  });

  it('keeps Delete Note? up while its delete is on its way, Escape at the key changing nothing', async () => {
    server({ [notePath]: note({ id: noteId }), [`DELETE ${notePath}`]: () => new Promise(() => {}) });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Delete' }));
    const question = await screen.findByRole('alertdialog', { name: 'Delete Note?' });
    await userEvent.click(within(question).getByRole('button', { name: 'Delete' }));
    expect(fireEvent.keyDown(within(question).getByRole('button', { name: 'Cancel' }), { key: 'Escape' })).toBe(false);
    expect(screen.getByRole('alertdialog', { name: 'Delete Note?' })).toBe(question);
    expect(onClose).not.toHaveBeenCalled();
  });

  it('waits for a save on its way when the browser closes the editor, asking nothing, and leaves once', async () => {
    plainMode();
    const saving: { answer?: (value: unknown) => void } = {};
    server({
      [notePath]: note({ id: noteId, bodyText: 'Kennedy writes warmly.' }),
      [`PUT ${notePath}`]: () => new Promise((resolve) => (saving.answer = resolve)),
    });
    const onClose = editNote();
    const dialog = await screen.findByRole<HTMLDialogElement>('dialog', { name: 'Edit Note' });
    await userEvent.type(await within(dialog).findByRole('textbox', { name: 'Research note body' }), ' More.');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await act(async () => dialog.close());
    expect(dialog.open).toBe(true);
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(onClose).not.toHaveBeenCalled();
    await act(async () => saving.answer?.(note({ id: noteId, bodyText: 'Kennedy writes warmly. More.' })));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('opens again and asks when the browser closes it holding changes, and lets it go holding none', async () => {
    plainMode();
    server({ [notePath]: note({ id: noteId, bodyText: 'Kennedy writes warmly.' }) });
    let onClose = editNote();
    let dialog = await screen.findByRole<HTMLDialogElement>('dialog', { name: 'Edit Note' });
    await userEvent.type(await within(dialog).findByRole('textbox', { name: 'Research note body' }), ' More.');
    // As Chrome closes a dialog on a second close request between two of the reader's other inputs.
    await act(async () => dialog.close());
    expect(dialog.open).toBe(true);
    expect(await screen.findByRole('alertdialog', { name: 'Discard Changes?' })).toBeTruthy();
    expect(onClose).not.toHaveBeenCalled();
    cleanup();
    onClose = editNote();
    dialog = await screen.findByRole<HTMLDialogElement>('dialog', { name: 'Edit Note' });
    await within(dialog).findByRole('textbox', { name: 'Research note body' });
    await act(async () => dialog.close());
    expect(onClose).toHaveBeenCalledWith('discarded');
  });

  it('says why a save was refused, and reads the tags and the note again when a tag has gone', async () => {
    plainMode();
    const fetch = server({
      [notePath]: note({ id: noteId }),
      [`PUT ${notePath}`]: new ProblemAnswer(404, 'TAG_NOT_FOUND', 'You have no tag with the id B0000000-0000-4000-8000-000000000000.'),
    });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.click(await within(dialog).findByRole('checkbox', { name: 'Berlin' }));
    const reads = () => fetch.mock.calls.filter(([url, init]) => !init?.method && (String(url) === '/api/v1/me/tags' || String(url) === notePath)).length;
    const before = reads();
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    expect((await within(dialog).findByRole('alert')).textContent).toBe('You have no tag with the id B0000000-0000-4000-8000-000000000000.');
    await waitFor(() => expect(reads()).toBeGreaterThanOrEqual(before + 2));
    expect(onClose).not.toHaveBeenCalled();
  });

  it('keeps what was written when the note changed after it opened, shows the note as it is now, and saves it at the next Save (S38d)', async () => {
    plainMode();
    const frank = { id: 'frank', name: 'Frank' };
    const opened = { number: 1, madeBy: { id: 'owner', name: 'Owner' }, madeAt: '2026-12-19T09:00:00.000Z', changedBy: null, changedAt: null };
    const theirs = { ...opened, number: 2, changedBy: frank, changedAt: '2026-12-20T15:04:00.000Z' };
    let changedElsewhere = false;
    let puts = 0;
    const fetch = server({
      [notePath]: () => note({ id: noteId, bodyText: changedElsewhere ? 'Frank’s text.' : 'The first draft.', version: changedElsewhere ? theirs : opened }),
      [`PUT ${notePath}`]: (_url: URL, init?: RequestInit) => {
        puts += 1;
        if (puts === 1) {
          changedElsewhere = true;
          return new ProblemAnswer(409, 'RECORD_CHANGED', 'Frank changed this note on December 20, 2026, at 15:04 UTC.', {
            record: { kind: 'note', id: noteId, version: theirs },
          });
        }
        return note({ id: noteId, bodyText: sent(init).body.bodyText, version: { ...theirs, number: 3, changedBy: { id: 'owner', name: 'Owner' } } });
      },
    });
    const onClose = editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const body = await within(dialog).findByRole('textbox', { name: 'Research note body' });
    await userEvent.type(body, ' Mine.');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    const time = new Intl.DateTimeFormat('en-US', { hour: 'numeric', minute: '2-digit' }).format(new Date(theirs.changedAt));
    const day = new Intl.DateTimeFormat('en-US', { month: 'short', day: 'numeric', year: 'numeric' }).format(new Date(theirs.changedAt));
    expect((await within(dialog).findByRole('alert')).textContent).toBe(
      `Frank changed this note at ${time} on ${day}, after this page read it, so your change wasn’t saved. ` +
        'What you wrote is kept here. Save again to put it in place of what is there now.',
    );
    expect((body as HTMLTextAreaElement).value).toBe('The first draft. Mine.');
    const now = await within(dialog).findByRole('region', { name: 'What the note says now' });
    await waitFor(() => expect(now.textContent).toContain('Frank’s text.'));
    expect(onClose).not.toHaveBeenCalled();

    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    const versions = fetch.mock.calls.filter(([, init]) => init?.method === 'PUT').map(([, init]) => [sent(init).version, sent(init).body.bodyText]);
    expect(versions).toEqual([
      ['1', 'The first draft. Mine.'],
      ['2', 'The first draft. Mine.'],
    ]);
  });

  it('says a note deleted elsewhere is gone', async () => {
    server({ [notePath]: new ProblemAnswer(404, 'NOTE_NOT_FOUND', 'You have no note with the id N0000000.') });
    editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect((await within(dialog).findByRole('alert')).textContent).toBe('You have no note with the id N0000000.');
    expect(within(dialog).queryByRole('button', { name: 'Save' })).toBeNull();
  });

  it('opens a note plain, with a sentence, when its formatting cannot be shown or the editor cannot be loaded', async () => {
    fake.unreadable = true;
    server({ [notePath]: note({ id: noteId, bodyText: 'Text', runs: [{ text: 'Text', bold: true, italic: false, underline: false }] }) });
    editNote();
    let dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(
      await within(dialog).findByText(
        'This note could not be shown with its formatting, so it is open as plain text. Its formatting is kept until its text is changed here.',
      ),
    ).toBeTruthy();
    expect((within(dialog).getByRole('textbox', { name: 'Research note body' }) as HTMLTextAreaElement).value).toBe('Text');
    const formatting = within(dialog).getByRole('switch', { name: 'Formatting' });
    expect(formatting.getAttribute('aria-disabled')).toBe('true');
    await userEvent.click(formatting);
    expect(formatting).toHaveProperty('checked', false);
    // The preference stays as it was.
    expect(window.localStorage.getItem('frus.notes.editor.richText')).toBeNull();
    cleanup();

    // A plain note has no formatting to keep: what cannot be shown is its line breaks, a CR among them.
    server({ [notePath]: note({ id: noteId, bodyText: 'One\r\nTwo' }) });
    editNote();
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(await within(dialog).findByText('This note’s line breaks cannot be shown in the formatting editor, so it is open as plain text.')).toBeTruthy();
    expect(within(dialog).queryByText(/formatting is kept/)).toBeNull();
    cleanup();
    fake.unreadable = false;
    fake.fail = true;
    vi.spyOn(console, 'error').mockImplementation(() => {});
    editNote();
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(await within(dialog).findByText('The formatting editor could not be loaded, so this note is open as plain text.')).toBeTruthy();
    expect(within(dialog).getByRole('textbox', { name: 'Research note body' })).toBeTruthy();
  });

  it('keeps the focus on the Formatting switch when the press that turned it on finds that the editor cannot be loaded (S36c)', async () => {
    plainMode();
    fake.fail = true;
    vi.spyOn(console, 'error').mockImplementation(() => {});
    server({ [notePath]: note({ id: noteId, bodyText: 'Text' }) });
    editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const formatting = await within(dialog).findByRole('switch', { name: 'Formatting' });
    formatting.focus();
    await userEvent.keyboard(' ');
    expect(await within(dialog).findByText('The formatting editor could not be loaded, so this note is open as plain text.')).toBeTruthy();
    expect(formatting.getAttribute('aria-disabled')).toBe('true');
    expect(formatting).toHaveProperty('checked', false);
    expect(document.activeElement).toBe(formatting);
  });

  it('says a note’s formatting is kept until its text is changed when the editor cannot be loaded for a note that has some', async () => {
    const failedFormatted =
      'The formatting editor could not be loaded, so this note is open as plain text. Its formatting is kept until its text is changed here.';
    fake.fail = true;
    vi.spyOn(console, 'error').mockImplementation(() => {});
    server({ [notePath]: note({ id: noteId, bodyText: 'Text', runs: [{ text: 'Text', bold: true, italic: false, underline: false }] }) });
    editNote();
    let dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(await within(dialog).findByText(failedFormatted)).toBeTruthy();
    cleanup();

    // Formatting the server keeps but cannot give is formatting all the same.
    server({ [notePath]: note({ id: noteId, bodyText: 'Mac text', formattingKept: true }) });
    editNote();
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(await within(dialog).findByText(failedFormatted)).toBeTruthy();
    cleanup();

    // Runs that carry none have none to lose.
    server({ [notePath]: note({ id: noteId, bodyText: 'Plain', runs: [{ text: 'Plain', bold: false, italic: false, underline: false }] }) });
    editNote();
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(await within(dialog).findByText('The formatting editor could not be loaded, so this note is open as plain text.')).toBeTruthy();
    cleanup();

    // An editor that fails after formatting was made in it: the formatting made here is kept too.
    fake.fail = false;
    server();
    newNote();
    dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    await userEvent.click(await within(dialog).findByRole('button', { name: 'Format' }));
    fake.fail = true;
    await userEvent.click(within(dialog).getByRole('button', { name: 'Format' }));
    expect(await within(dialog).findByText(failedFormatted)).toBeTruthy();
    expect((within(dialog).getByRole('textbox', { name: 'Research note body' }) as HTMLTextAreaElement).value).toBe('Bold words');
  });

  it('says a note’s formatting is kept when the server cannot give it, until its text is changed', async () => {
    server({ [notePath]: note({ id: noteId, bodyText: 'Mac text', formattingKept: true }) });
    editNote();
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    expect(await within(dialog).findByText('This note’s formatting cannot be shown here. It is kept until the note’s text is changed here.')).toBeTruthy();
    await userEvent.click(within(dialog).getByRole('button', { name: 'Format' }));
    expect(within(dialog).queryByText(/It is kept until/)).toBeNull();
  });
});

/**
 * The editor as a page shows it, at /doc, in a router whose other page is /elsewhere, over a memory history unless the
 * test gives the browser's.
 */
function onAPage(editor: ReactNode, history: RouterHistory = createMemoryHistory({ initialEntries: ['/doc'] })) {
  const root = createRootRoute({ component: Outlet });
  const routeTree = root.addChildren([
    createRoute({
      getParentRoute: () => root,
      path: '/doc',
      validateSearch: (search: Record<string, unknown>): { rail?: string } => (typeof search.rail === 'string' ? { rail: search.rail } : {}),
      component: () => editor,
    }),
    createRoute({ getParentRoute: () => root, path: '/elsewhere', component: () => <p>Elsewhere</p> }),
  ]);
  const router = createRouter({ routeTree, history });
  // A move resets the page's scroll, which jsdom does not do.
  vi.spyOn(window, 'scrollTo').mockImplementation(() => {});
  renderWithClient(<RouterProvider router={router} />);
  return router;
}

const editing = { id: noteId, volumeId: 'frus1961-63v06', documentId: 'd1' };

describe('the browser’s ways out of the note editor (S36d)', () => {
  it('asks Discard Changes? before the router leaves a note holding changes: Keep Editing stays, and Discard Changes goes on, the page taking the editor', async () => {
    plainMode();
    server({ [notePath]: note({ id: noteId, bodyText: 'Kennedy writes warmly.' }) });
    const onClose = vi.fn();
    const router = onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" note={editing} onClose={onClose} />);
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.type(await within(dialog).findByRole('textbox', { name: 'Research note body' }), ' More.');
    // Back, Forward or a link of the app's, which the router moves for: held on the question, in the app's words.
    void router.navigate({ href: '/elsewhere' });
    let question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    expect(question.textContent).toContain('Your changes to this note have not been saved.');
    expect(document.activeElement).toBe(within(question).getByRole('button', { name: 'Keep Editing' }));
    await userEvent.click(within(question).getByRole('button', { name: 'Keep Editing' }));
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(router.state.location.pathname).toBe('/doc');
    const body = within(dialog).getByRole('textbox', { name: 'Research note body' });
    expect((body as HTMLTextAreaElement).value).toBe('Kennedy writes warmly. More.');
    expect(onClose).not.toHaveBeenCalled();
    // Focus back in the text, where the move was asked from, before the next.
    await waitFor(() => expect(document.activeElement).toBe(body));
    // Escape is Keep Editing there too.
    void router.navigate({ href: '/elsewhere' });
    await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    await userEvent.keyboard('{Escape}');
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(router.state.location.pathname).toBe('/doc');
    // Discard Changes lets the move go on, and the page takes the editor with it, calling nothing, so that the caller's
    // focus does not take the page it goes to from its heading.
    const moved = router.navigate({ href: '/elsewhere' });
    question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    await userEvent.click(within(question).getByRole('button', { name: 'Discard Changes' }));
    await act(() => moved);
    expect(screen.getByText('Elsewhere')).toBeTruthy();
    expect(router.state.location.pathname).toBe('/elsewhere');
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(onClose).not.toHaveBeenCalled();
  });

  it('asks of a new note’s text in its own words, and holds one move at a time', async () => {
    plainMode();
    server();
    const onClose = vi.fn();
    const router = onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" onClose={onClose} />);
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    await userEvent.type(within(dialog).getByRole('textbox', { name: 'Research note body' }), 'Unsaved');
    void router.navigate({ href: '/elsewhere' });
    const question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    expect(question.textContent).toContain('This note has not been saved.');
    // Another move while the question is up stays where it is, asking nothing more.
    void router.navigate({ href: '/elsewhere' });
    await act(async () => {});
    expect(screen.getAllByRole('alertdialog')).toEqual([question]);
    expect(router.state.location.pathname).toBe('/doc');
    await userEvent.click(within(question).getByRole('button', { name: 'Keep Editing' }));
    await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
    expect(router.state.location.pathname).toBe('/doc');
    expect(onClose).not.toHaveBeenCalled();
  });

  it('lets the router leave at once a note with nothing to lose, the page taking the editor', async () => {
    plainMode();
    server({ [notePath]: note({ id: noteId, bodyText: 'Kennedy writes warmly.' }) });
    const onClose = vi.fn();
    const router = onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" note={editing} onClose={onClose} />);
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const body = await within(dialog).findByRole('textbox', { name: 'Research note body' });
    // Typed and taken back, as Discard counts it, is nothing to lose.
    await userEvent.type(body, '!');
    await userEvent.type(body, '{Backspace}');
    await act(() => router.navigate({ href: '/elsewhere' }));
    expect(screen.getByText('Elsewhere')).toBeTruthy();
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(onClose).not.toHaveBeenCalled();
  });

  it('asks nothing of a move that only replaces the address’s search in place, as the reader’s rail makes', async () => {
    plainMode();
    server();
    const onClose = vi.fn();
    const router = onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" onClose={onClose} />);
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    await userEvent.type(within(dialog).getByRole('textbox', { name: 'Research note body' }), 'Unsaved');
    await act(() => router.navigate({ href: '/doc?rail=research', replace: true }));
    expect(router.state.location.search).toEqual({ rail: 'research' });
    expect(screen.queryByRole('alertdialog')).toBeNull();
    expect(screen.getByRole('dialog', { name: 'New Research Note' })).toBe(dialog);
    expect(onClose).not.toHaveBeenCalled();
    // The same page pushed again is a move all the same; Discard Changes lets it go on, and the editor, which the page
    // keeps, leaves on its own.
    const moved = router.navigate({ href: '/doc' });
    const question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
    await userEvent.click(within(question).getByRole('button', { name: 'Discard Changes' }));
    await act(() => moved);
    expect(onClose).toHaveBeenCalledWith('discarded');
    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('lets a move that stays on the page go at once from a note with nothing to lose, the editor leaving on its own', async () => {
    plainMode();
    server();
    const onClose = vi.fn();
    const router = onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" onClose={onClose} />);
    await screen.findByRole('dialog', { name: 'New Research Note' });
    await act(() => router.navigate({ href: '/doc?rail=cite' }));
    expect(router.state.location.search).toEqual({ rail: 'cite' });
    expect(screen.queryByRole('alertdialog')).toBeNull();
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('discarded'));
    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('keeps the page while Delete Note? is up, which a move does not replace', async () => {
    plainMode();
    server({ [notePath]: note({ id: noteId, bodyText: 'Kennedy writes warmly.' }) });
    const onClose = vi.fn();
    const router = onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" note={editing} onClose={onClose} />);
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.type(await within(dialog).findByRole('textbox', { name: 'Research note body' }), ' More.');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Delete' }));
    const question = await screen.findByRole('alertdialog', { name: 'Delete Note?' });
    void router.navigate({ href: '/elsewhere' });
    await act(async () => {});
    expect(router.state.location.pathname).toBe('/doc');
    expect(screen.getAllByRole('alertdialog')).toEqual([question]);
    expect(onClose).not.toHaveBeenCalled();
  });

  it('keeps the page while a save is on its way, as Discard does', async () => {
    plainMode();
    const saving: { answer?: (value: unknown) => void } = {};
    server({
      [notePath]: note({ id: noteId, bodyText: 'Kennedy writes warmly.' }),
      [`PUT ${notePath}`]: () => new Promise((resolve) => (saving.answer = resolve)),
    });
    const onClose = vi.fn();
    const router = onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" note={editing} onClose={onClose} />);
    const dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    await userEvent.type(await within(dialog).findByRole('textbox', { name: 'Research note body' }), ' More.');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    void router.navigate({ href: '/elsewhere' });
    await act(async () => {});
    expect(router.state.location.pathname).toBe('/doc');
    expect(screen.queryByRole('alertdialog')).toBeNull();
    await act(async () => saving.answer?.(note({ id: noteId, bodyText: 'Kennedy writes warmly. More.' })));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('has the browser ask its own question before a reload or a close while the note holds changes, and nothing otherwise', async () => {
    plainMode();
    server();
    window.history.replaceState(null, '', '/doc');
    const history = createBrowserHistory();
    /** A reload's or a close's `beforeunload`, which the browser asks of when the page refuses it. */
    const asked = () => {
      const event = new Event('beforeunload', { cancelable: true });
      window.dispatchEvent(event);
      return event.defaultPrevented;
    };
    try {
      onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" onClose={vi.fn()} />, history);
      const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
      const body = within(dialog).getByRole('textbox', { name: 'Research note body' });
      expect(asked()).toBe(false);
      await userEvent.type(body, 'Unsaved');
      expect(asked()).toBe(true);
      // Nor on a page the browser kept that shows nothing, and is loaded anew for someone else.
      document.documentElement.classList.add('undrawn');
      expect(asked()).toBe(false);
      document.documentElement.classList.remove('undrawn');
      expect(asked()).toBe(true);
      await userEvent.clear(body);
      expect(asked()).toBe(false);
      await userEvent.type(body, 'Unsaved');
      // Discarded, it has nothing left to lose.
      await userEvent.click(within(dialog).getByRole('button', { name: 'Discard' }));
      await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Discard Changes?' })).getByRole('button', { name: 'Discard Changes' }));
      expect(asked()).toBe(false);
    } finally {
      cleanup();
      history.destroy();
      window.history.replaceState(null, '', '/');
    }
  });

  it('steps a Back back at once while it asks, so that another then stays where it is, and takes it again on Discard Changes', async () => {
    plainMode();
    server();
    window.history.replaceState(null, '', '/elsewhere');
    const history = createBrowserHistory();
    /** Once the browser has moved `count` times: a Back and the editor's step back are two. */
    const moves = (count: number) =>
      new Promise<void>((done) => {
        let left = count;
        const moved = () => {
          if (--left > 0) return;
          window.removeEventListener('popstate', moved);
          done();
        };
        window.addEventListener('popstate', moved);
      });
    const onClose = vi.fn();
    try {
      const router = onAPage(<NoteEditor volumeId="frus1961-63v06" documentId="d1" onClose={onClose} />, history);
      await screen.findByText('Elsewhere');
      await act(() => router.navigate({ href: '/doc' }));
      const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
      const body = within(dialog).getByRole('textbox', { name: 'Research note body' });
      await userEvent.type(body, 'Unsaved');
      // Back, which the browser has made before the editor hears of it: stepped back while it asks.
      let moved = moves(2);
      window.history.back();
      await act(() => moved);
      const question = await screen.findByRole('alertdialog', { name: 'Discard Changes?' });
      expect(window.location.pathname).toBe('/doc');
      // Another while the question is up is stepped back too, asking nothing more and reloading nothing.
      moved = moves(2);
      window.history.back();
      await act(() => moved);
      expect(window.location.pathname).toBe('/doc');
      expect(router.state.location.pathname).toBe('/doc');
      expect(screen.getAllByRole('alertdialog')).toEqual([question]);
      await userEvent.click(within(question).getByRole('button', { name: 'Keep Editing' }));
      await waitFor(() => expect(screen.queryByRole('alertdialog')).toBeNull());
      expect((body as HTMLTextAreaElement).value).toBe('Unsaved');
      // Back again asks again; Discard Changes takes it again, and the page takes the editor.
      moved = moves(2);
      window.history.back();
      await act(() => moved);
      await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Discard Changes?' })).getByRole('button', { name: 'Discard Changes' }));
      expect(await screen.findByText('Elsewhere')).toBeTruthy();
      expect(window.location.pathname).toBe('/elsewhere');
      expect(screen.queryByRole('dialog')).toBeNull();
      expect(onClose).not.toHaveBeenCalled();
    } finally {
      cleanup();
      history.destroy();
      window.history.replaceState(null, '', '/');
    }
  });
});

describe('a new note’s project (S36d)', () => {
  const grain = { id: 'P0000000-0000-4000-8000-000000000000', name: 'Grain diplomacy' };
  const workingInGrain: ProjectList = { total: 1, items: [grain], activeProjectId: grain.id };

  it('starts filed under the project the reader works in, as the app’s, which leaving does not count as a change, and is saved there', async () => {
    plainMode();
    const fetch = server({ '/api/v1/me/projects': workingInGrain, [`POST ${documentPaths.notes}`]: note({ id: noteId }) });
    let onClose = newNote();
    let dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    expect(await within(dialog).findByRole('checkbox', { name: 'Grain diplomacy' })).toHaveProperty('checked', true);
    // As it opened: Discard asks nothing.
    await userEvent.click(within(dialog).getByRole('button', { name: 'Discard' }));
    expect(onClose).toHaveBeenCalledWith('discarded');
    expect(screen.queryByRole('alertdialog')).toBeNull();
    cleanup();

    // Taken off the project, it holds a change; written and saved on it, it is filed there.
    onClose = newNote();
    dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    const grainBox = await within(dialog).findByRole('checkbox', { name: 'Grain diplomacy' });
    await userEvent.click(grainBox);
    await userEvent.click(within(dialog).getByRole('button', { name: 'Discard' }));
    await userEvent.click(within(await screen.findByRole('alertdialog', { name: 'Discard Changes?' })).getByRole('button', { name: 'Keep Editing' }));
    await userEvent.click(grainBox);
    await userEvent.type(within(dialog).getByRole('textbox', { name: 'Research note body' }), 'Grain sales.');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => expect(onClose).toHaveBeenCalledWith('saved'));
    expect(changes(fetch, 'POST')).toEqual([
      [documentPaths.notes, { bodyText: 'Grain sales.', runs: null, userTagIds: [], projectIds: [grain.id], selectedSummaryIds: [] }],
    ]);
  });

  it('is filed there once the projects come, however late, open to write in at once', async () => {
    plainMode();
    const projects: { answer?: (value: unknown) => void } = {};
    server({ '/api/v1/me/projects': () => new Promise((resolve) => (projects.answer = resolve)) });
    const onClose = newNote();
    const dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    const body = within(dialog).getByRole('textbox', { name: 'Research note body' });
    expect(document.activeElement).toBe(body);
    await userEvent.type(body, 'Early');
    await waitFor(() => expect(projects.answer).toBeDefined());
    await act(async () => projects.answer?.(workingInGrain));
    expect(await within(dialog).findByRole('checkbox', { name: 'Grain diplomacy' })).toHaveProperty('checked', true);
    expect((body as HTMLTextAreaElement).value).toBe('Early');
    // The text typed is the change, not the project it started on.
    await userEvent.clear(body);
    await userEvent.click(within(dialog).getByRole('button', { name: 'Discard' }));
    expect(onClose).toHaveBeenCalledWith('discarded');
  });

  it('starts on none in Global Context, and an edit keeps the note’s own projects', async () => {
    plainMode();
    server({ '/api/v1/me/projects': { total: 1, items: [grain] }, [notePath]: note({ id: noteId, projectIds: [] }) });
    newNote();
    let dialog = await screen.findByRole('dialog', { name: 'New Research Note' });
    expect(await within(dialog).findByRole('checkbox', { name: 'Grain diplomacy' })).toHaveProperty('checked', false);
    cleanup();
    // An edit read before the projects come, which a new note's filing would act on, keeps the note's own.
    const projects: { answer?: (value: unknown) => void } = {};
    server({
      '/api/v1/me/projects': () => new Promise((resolve) => (projects.answer = resolve)),
      [notePath]: note({ id: noteId, bodyText: 'Kept as it was.', projectIds: [] }),
    });
    const onClose = editNote();
    dialog = await screen.findByRole('dialog', { name: 'Edit Note' });
    const body = await within(dialog).findByRole('textbox', { name: 'Research note body' });
    await waitFor(() => expect((body as HTMLTextAreaElement).value).toBe('Kept as it was.'));
    await waitFor(() => expect(projects.answer).toBeDefined());
    await act(async () => projects.answer?.(workingInGrain));
    expect(await within(dialog).findByRole('checkbox', { name: 'Grain diplomacy' })).toHaveProperty('checked', false);
    await userEvent.click(within(dialog).getByRole('button', { name: 'Discard' }));
    expect(onClose).toHaveBeenCalledWith('discarded');
    expect(screen.queryByRole('alertdialog')).toBeNull();
  });
});
