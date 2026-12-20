import { waitFor } from '@testing-library/react';
import { QueryClient, QueryObserver } from '@tanstack/react-query';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { ProblemAnswer, stubServer } from '../test/renderRoute';
import { cloudJobQuery } from './cloud';

afterEach(() => {
  vi.unstubAllGlobals();
});

describe('a count’s job', () => {
  it('is asked for no more once the server follows it for no one, as after a restart (S38h)', async () => {
    let polls = 0;
    const fetch = stubServer({
      '/api/v1/cloud/jobs/J1': () => {
        polls += 1;
        return polls === 1
          ? { id: 'J1', state: 'running', fraction: 0.5, progress: 'Counted the words of 200 of 400 documents' }
          : new ProblemAnswer(404, 'JOB_NOT_FOUND', 'No word cloud is being counted by a job with the id J1.');
      },
    });
    // The job's own rule asks a refused poll again twice before the page says so, at once here.
    const observer = new QueryObserver(new QueryClient({ defaultOptions: { queries: { retryDelay: 0 } } }), cloudJobQuery('J1'));
    const stop = observer.subscribe(() => {});
    await waitFor(() => expect(observer.getCurrentResult().isError).toBe(true), { timeout: 3000 });
    expect(observer.getCurrentResult().error).toMatchObject({ status: 404, message: 'No word cloud is being counted by a job with the id J1.' });
    expect(polls).toBe(4);
    // A second and a half on, past the second its polls are a second apart, nothing more has been asked.
    await new Promise((resolve) => setTimeout(resolve, 1500));
    expect(fetch).toHaveBeenCalledTimes(4);
    stop();
  });
});
