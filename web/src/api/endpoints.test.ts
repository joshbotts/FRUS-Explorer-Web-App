import { waitFor } from '@testing-library/react';
import { QueryClient, QueryObserver } from '@tanstack/react-query';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { ProblemAnswer, stubServer } from '../test/renderRoute';
import { volumesQuery } from './endpoints';

afterEach(() => {
  vi.unstubAllGlobals();
});

describe('the list of volumes', () => {
  it('is asked for once where the server refuses it, so that Browse says so at once (S36c)', async () => {
    const fetch = stubServer({ '/api/v1/volumes': new ProblemAnswer(403, 'FORBIDDEN', 'Not for you.') });
    // The app's own client, which asks again three times where a question has no rule of its own.
    const observer = new QueryObserver(new QueryClient(), volumesQuery);
    const stop = observer.subscribe(() => {});
    await waitFor(() => expect(observer.getCurrentResult().isError).toBe(true));
    expect(observer.getCurrentResult().error).toMatchObject({ status: 403, message: 'Not for you.' });
    expect(fetch).toHaveBeenCalledTimes(1);
    stop();
  });
});
