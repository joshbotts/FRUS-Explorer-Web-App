// Send to Zotero Library (PLAN's S22e) over a stubbed server: Cite offers it while the user has a Zotero key, as
// the app's menu does while an account is connected, sends the document through the server and says what was
// added in the app's words, with View in Zotero, or why it was not, in the server's. From S35b a send is a job
// the row follows, saying each line the send says; one that stops part-way makes the row Finish Sending, with
// the Mac popover's line of what stopped, and a send found waiting or running when the row opens is followed.
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { act, cleanup, render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { SecretList } from '../api/secrets';
import { meQuery } from '../api/userData';
import { me } from '../test/notes';
import { ProblemAnswer, stubServer } from '../test/renderRoute';
import { CiteZoteroSend } from './ZoteroSend';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

const sendPath = '/api/v1/me/volumes/frus1961-63v06/documents/d3/zotero';

const keys = (zotero: boolean): SecretList => ({
  secrets: [
    { name: 'nara', set: false },
    { name: 'zotero', set: zotero, ...(zotero && { updatedAt: '2026-11-14T00:00:00.000Z' }) },
  ],
  instance: [],
});

function open(answers: Record<string, unknown>) {
  const fetch = stubServer({ '/api/v1/me': me, ...answers });
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  const rendered = render(
    <QueryClientProvider client={client}>
      <CiteZoteroSend volumeId="frus1961-63v06" documentId="d3" />
    </QueryClientProvider>,
  );
  return { fetch, client, ...rendered };
}

describe('Cite’s Send to Zotero Library', () => {
  it('is offered only while the user has a Zotero key, and on a server that keeps user data', async () => {
    const { fetch, container } = open({ '/api/v1/me/secrets': keys(false) });
    await waitFor(() => expect(fetch.mock.calls.some(([url]) => String(url).endsWith('/api/v1/me/secrets'))).toBe(true));
    expect(container.textContent).toBe('');
    cleanup();
    const readOnly = open({ '/api/v1/me': { ...me, userData: false } });
    // Once the server has said it keeps no user data, and the row has drawn again with that answer.
    await waitFor(() => expect(readOnly.client.getQueryData(meQuery.queryKey)).toBeDefined());
    await act(async () => {});
    expect(readOnly.fetch.mock.calls.some(([url]) => String(url).endsWith('/secrets'))).toBe(false);
    expect(readOnly.container.textContent).toBe('');
  });

  it('sends the document and says what was added, with View in Zotero, or why it was not', async () => {
    let refuse = false;
    const { fetch } = open({
      '/api/v1/me/secrets': keys(true),
      [sendPath]: {},
      [`POST ${sendPath}`]: () =>
        refuse
          ? new ProblemAnswer(409, 'ZOTERO_KEY_REJECTED', 'That Zotero API key was rejected. Check it and try again.')
          : { job: { id: 'send-1', state: 'running', progress: 'Checking your Zotero key…' } },
      '/api/v1/me/zotero/sends/send-1': {
        job: { id: 'send-1', state: 'succeeded', progress: 'Added 1 document and 2 notes to Zotero.' },
        sent: { addedItems: 1, failedItems: 0, addedNotes: 2, itemsLeftInLibrary: 0, webURL: 'https://www.zotero.org/frus-stub/library' },
      },
    });
    const send = await screen.findByRole('button', { name: 'Send to Zotero Library' });
    // Its caption is its description, the Mac popover's.
    expect(send.getAttribute('aria-describedby')).toBeTruthy();
    expect(screen.getByText('Adds this document — with your tags and research notes — straight to your Zotero library.')).toBeTruthy();
    await userEvent.click(send);
    const status = screen.getAllByRole('status').find((each) => each.className === 'zotero-result')!;
    await waitFor(() => expect(status.textContent).toBe('Sent to Zotero. Added 1 document and 2 notes to Zotero. View in Zotero'));
    expect(within(status).getByRole('link', { name: 'View in Zotero' }).getAttribute('href')).toBe('https://www.zotero.org/frus-stub/library');
    expect(fetch.mock.calls.filter(([url, init]) => String(url).endsWith(sendPath) && init?.method === 'POST')).toHaveLength(1);
    expect(document.activeElement).toBe(send);

    refuse = true;
    await userEvent.click(send);
    expect((await screen.findByRole('alert')).textContent).toBe('Couldn’t Send to Zotero. That Zotero API key was rejected. Check it and try again.');
    expect(status.textContent).toBe('');
  });

  it('says each line of the send’s job, and finishes a send that stopped at its notes with them alone (PLAN’s S35b)', async () => {
    const atNotes = {
      writtenItemCount: 1,
      writtenNoteCount: 0,
      writeInFlight: 'notes',
      updatedAt: '2026-12-09T15:04:00.000Z',
      expiresAt: '2026-12-10T03:04:00.000Z',
      reason: 'Zotero returned an unexpected error (HTTP 503).',
    };
    let polls = 0;
    let finishPolls = 0;
    let posts = 0;
    const { client } = open({
      '/api/v1/me/secrets': keys(true),
      // The document's send as it stands: while the finish runs, its job, and no stopped send, as the server answers.
      [sendPath]: () =>
        finishPolls > 0 && finishPolls <= 2 ? { job: { id: 'send-2', state: 'running', progress: 'Uploading notes…' } } : {},
      [`POST ${sendPath}`]: () => ({ job: { id: `send-${++posts}`, state: 'queued' } }),
      // The first send waits on Zotero's word, then stops at the document's notes; the finish adds them.
      '/api/v1/me/zotero/sends/send-1': () =>
        ++polls === 1
          ? { job: { id: 'send-1', state: 'running', progress: 'Zotero is busy: trying again in 30 seconds…' } }
          : {
              job: { id: 'send-1', state: 'failed', error: 'Zotero returned an unexpected error (HTTP 503).' },
              failure: { code: 'ZOTERO_UNEXPECTED_ANSWER', detail: 'Zotero returned an unexpected error (HTTP 503).' },
              stopped: atNotes,
            },
      // The finish uploads the notes, then ends.
      '/api/v1/me/zotero/sends/send-2': () =>
        ++finishPolls <= 2
          ? { job: { id: 'send-2', state: 'running', progress: 'Uploading notes…' } }
          : {
              job: { id: 'send-2', state: 'succeeded', progress: 'Added 2 notes to Zotero.' },
              sent: { addedItems: 0, failedItems: 0, addedNotes: 2, itemsLeftInLibrary: 0, webURL: 'https://www.zotero.org/frus-stub/library' },
            },
    });
    const send = await screen.findByRole('button', { name: 'Send to Zotero Library' });
    await userEvent.click(send);
    const status = screen.getAllByRole('status').find((each) => each.className === 'zotero-result')!;
    await waitFor(() => expect(status.textContent).toBe('Zotero is busy: trying again in 30 seconds…'));
    expect(send.getAttribute('aria-disabled')).toBe('true');
    // The stop: the server's sentence, then the Mac popover's line of what stopped, which the row's caption says too.
    expect((await screen.findByRole('alert', {}, { timeout: 3_000 })).textContent).toBe(
      'Couldn’t Send to Zotero. Zotero returned an unexpected error (HTTP 503). The document is in your Zotero library, but not all of its notes are. Finish Sending adds the rest, and nothing twice.',
    );
    expect(send.textContent).toBe('Finish Sending to Zotero Library');
    expect(document.getElementById(send.getAttribute('aria-describedby')!)!.textContent).toBe(
      'The document is in your Zotero library, but not all of its notes are. Finish Sending adds the rest, and nothing twice.',
    );
    expect(send.getAttribute('aria-disabled')).toBe('false');
    await userEvent.click(send);
    // While the finish runs, the row keeps the name and caption it had when it was pressed, as the app's sheet does,
    // though the document's answer, asked again meanwhile, gives no stopped send while a send of it runs.
    await waitFor(() => expect(status.textContent).toBe('Uploading notes…'));
    await act(() => client.invalidateQueries({ queryKey: ['zoteroSend', sendPath] }));
    expect(send.textContent).toBe('Finish Sending to Zotero Library');
    expect(document.getElementById(send.getAttribute('aria-describedby')!)!.textContent).toBe(
      'The document is in your Zotero library, but not all of its notes are. Finish Sending adds the rest, and nothing twice.',
    );
    await waitFor(() => expect(status.textContent).toBe('Sent to Zotero. Added 2 notes to Zotero. View in Zotero'), { timeout: 4_000 });
    expect(send.textContent).toBe('Send to Zotero Library');
    expect(screen.queryByRole('alert')).toBeNull();
    expect(screen.getByText('Adds this document — with your tags and research notes — straight to your Zotero library.')).toBeTruthy();
  });

  it('follows a send of the document that waits when the row opens, from before or another tab', async () => {
    let ended = false;
    open({
      '/api/v1/me/secrets': keys(true),
      [sendPath]: { job: { id: 'send-9', state: 'queued' } },
      '/api/v1/me/zotero/sends/send-9': () =>
        ended
          ? { job: { id: 'send-9', state: 'succeeded' }, sent: { addedItems: 1, failedItems: 0, addedNotes: 0, itemsLeftInLibrary: 0 } }
          : { job: { id: 'send-9', state: 'queued' } },
    });
    const send = await screen.findByRole('button', { name: 'Send to Zotero Library' });
    const status = screen.getAllByRole('status').find((each) => each.className === 'zotero-result')!;
    await waitFor(() => expect(status.textContent).toBe('Waiting for the server’s other jobs to finish.'));
    expect(send.getAttribute('aria-disabled')).toBe('true');
    ended = true;
    await waitFor(() => expect(status.textContent?.trim()).toBe('Sent to Zotero. Added 1 document and 0 notes to Zotero.'), { timeout: 3_000 });
    expect(send.getAttribute('aria-disabled')).toBe('false');
  });
});
