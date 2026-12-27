// What a page says when a change was refused because its record changed after the page read it (S38d): who changed
// it, the reader in another window or another member by name, and when, in the reader's own time; the message every
// refusal carries; a dialog's next send made from the version the refusal named; and a field that saves as it is
// typed holding what was typed back until the reader types again.
import { act, cleanup, renderHook, waitFor } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { ApiError, errorMessage } from '../api/client';
import { forgetTheReader, noteReader, noteSomeoneElse, noteWhoIsThere } from '../api/reader';
import type { ChangedRecord, RecordStamp } from '../api/types';
import { copy } from '../copy';
import { gate } from '../test/held';
import { saveDelay, useSaver } from './useSaver';
import { changedLine, changedRecordOf, rememberSignedIn, useVersionRead } from './recordChanged';
import { forgetWords, wordsLeft } from './unsaved';

afterEach(() => {
  cleanup();
  forgetWords();
});

const erin = { id: 'erin', name: 'Erin' };
const frank = { id: 'frank', name: 'Frank' };

function stamp(fields: Partial<RecordStamp> = {}): RecordStamp {
  return { number: 3, madeBy: erin, madeAt: '2026-12-19T09:00:00.000Z', changedBy: frank, changedAt: '2026-12-20T15:04:00.000Z', ...fields };
}

function record(kind: string, version: RecordStamp = stamp()): ChangedRecord {
  return { kind, id: 'R1', version };
}

/** A 409 as the server answers a stale change. */
function refusal(changed: ChangedRecord = record('note')): ApiError {
  return new ApiError(409, {
    type: 'about:blank',
    title: 'Conflict',
    status: 409,
    detail: 'Frank changed this note on December 20, 2026, at 15:04 UTC, after the version your change was made from, so it wasn’t made.',
    instance: '/api/v1/me/notes/R1',
    code: 'RECORD_CHANGED',
    record: changed,
  });
}

describe('the line for a refused stale change', () => {
  it('names another member who changed the record, and when, in the reader’s time', () => {
    expect(changedLine(record('note'), 'erin', 'UTC')).toBe(
      'Frank changed this note at 3:04 PM on Dec 20, 2026, after this page read it, so your change wasn’t saved.',
    );
    expect(changedLine(record('collection'), 'erin', 'America/New_York')).toBe(
      'Frank changed this collection at 10:04 AM on Dec 20, 2026, after this page read it, so your change wasn’t saved.',
    );
  });

  it('says the reader changed it in another window, where they did', () => {
    expect(changedLine(record('visitPlan'), 'frank', 'UTC')).toBe(
      'You changed this Archives Visit in another window at 3:04 PM on Dec 20, 2026, after this page read it, so this change wasn’t saved.',
    );
  });

  it('names who made a record not changed since, and someone where no one is known', () => {
    const made = stamp({ changedBy: null, changedAt: null });
    expect(changedLine(record('documentTags', made), 'frank', 'UTC')).toBe(
      'Erin changed this document’s tags at 9:00 AM on Dec 19, 2026, after this page read it, so your change wasn’t saved.',
    );
    const unknown = stamp({ madeBy: null, madeAt: null, changedBy: null, changedAt: '2026-12-20T15:04:00.000Z' });
    expect(changedLine(record('somethingNew', unknown), 'frank', 'UTC')).toBe(
      'This record was changed at 3:04 PM on Dec 20, 2026, after this page read it, so your change wasn’t saved.',
    );
  });

  it('is what the refusal says wherever it is shown, and the server’s own sentence for any other problem', () => {
    rememberSignedIn('erin');
    const error = refusal();
    expect(errorMessage(error)).toMatch(/^Frank changed this note at .+, after this page read it, so your change wasn’t saved\.$/);
    expect(changedRecordOf(error)).toEqual(record('note'));
    const other = new ApiError(409, { type: 'about:blank', title: 'Conflict', status: 409, detail: 'Busy.', instance: '/', code: 'STORE_BUSY' });
    expect(errorMessage(other)).toBe('Busy.');
    expect(changedRecordOf(other)).toBeNull();
    expect(changedRecordOf(new Error('Offline.'))).toBeNull();
  });
});

describe('a dialog’s change, refused because the record changed', () => {
  it('is sent again from the version the refusal named, and from the one it opened with after any other refusal', () => {
    const { result } = renderHook(() => useVersionRead(1));
    expect(result.current[0]).toBe(1);
    act(() => result.current[1](new Error('Offline.')));
    expect(result.current[0]).toBe(1);
    act(() => result.current[1](refusal(record('tag', stamp({ number: 7 })))));
    expect(result.current[0]).toBe(7);
  });
});

describe('a field that saves as it is typed', () => {
  it('keeps what was typed when the record changed, sends nothing when left, and sends it again at the next keystroke', async () => {
    const save = vi.fn<(value: string) => Promise<unknown>>().mockRejectedValueOnce(refusal(record('collection'))).mockResolvedValue({});
    const { result } = renderHook(() => useSaver(save));
    act(() => result.current.change('Erin’s subtitle'));
    await waitFor(() => expect(result.current.stale).toBe(true), { timeout: saveDelay * 4 });
    expect(save.mock.calls).toEqual([['Erin’s subtitle', undefined]]);
    expect(result.current.failure).toMatch(
      /^Frank changed this collection at .+, so your change wasn’t saved\. What you typed is kept here\. Type in the field again to save it in place of what is there now\.$/,
    );
    // Held: the field keeps what was typed, and a leave sends nothing.
    expect(result.current.pending).toBe(true);
    act(() => result.current.flush());
    await new Promise((resolve) => setTimeout(resolve, saveDelay * 2));
    expect(save).toHaveBeenCalledTimes(1);

    act(() => result.current.change('Erin’s subtitle, again'));
    await waitFor(() => expect(result.current.pending).toBe(false), { timeout: saveDelay * 4 });
    expect(save.mock.calls).toEqual([
      ['Erin’s subtitle', undefined],
      ['Erin’s subtitle, again', undefined],
    ]);
    expect(result.current.stale).toBe(false);
    expect(result.current.failure).toBeNull();
  });

  it('sends what was typed again when left after any other refusal', async () => {
    const busy = new ApiError(503, { type: 'about:blank', title: 'Busy', status: 503, detail: 'The store is busy.', instance: '/', code: 'STORE_BUSY' });
    const save = vi.fn<(value: string) => Promise<unknown>>().mockRejectedValueOnce(busy).mockResolvedValue({});
    const { result } = renderHook(() => useSaver(save));
    act(() => result.current.change('A title'));
    await waitFor(() => expect(result.current.failure).toBe('The store is busy.'), { timeout: saveDelay * 4 });
    expect(result.current.stale).toBe(false);
    act(() => result.current.flush());
    await waitFor(() => expect(save).toHaveBeenCalledTimes(2));
    expect(save.mock.calls[1]).toEqual(['A title', undefined]);
  });

  it('keeps what was refused because someone else had signed in at the browser, whose it may be, until the next keystroke (S39a’s follow-up)', async () => {
    const another = new ApiError(403, { type: 'about:blank', title: 'Forbidden', status: 403, detail: 'The server’s own words.', instance: '/', code: 'READER_CHANGED' });
    /** Refused, which every request that is notes, as it comes to the page (`ApiError.from`). */
    const refused = () => {
      noteSomeoneElse();
      return Promise.reject(another);
    };
    noteReader('eli');
    const save = vi.fn<(value: string) => Promise<unknown>>().mockImplementationOnce(refused).mockResolvedValue({});
    const { result, unmount } = renderHook(() => useSaver(save));
    act(() => result.current.change('Vida’s title'));
    await waitFor(() => expect(result.current.failure).toBe(`${errorMessage(another)} ${copy.whosePage.keptTyped}`), { timeout: saveDelay * 4 });
    // Nothing else is there now, to be shown beside it.
    expect([result.current.stale, result.current.pending]).toEqual([false, true]);
    noteWhoIsThere('eli');
    act(() => result.current.flush());
    await new Promise((resolve) => setTimeout(resolve, saveDelay * 2));
    expect(save).toHaveBeenCalledTimes(1);
    act(() => result.current.change('Eli’s title'));
    await waitFor(() => expect(result.current.pending).toBe(false), { timeout: saveDelay * 4 });
    expect(save.mock.calls.slice(1)).toEqual([['Eli’s title', undefined]]);
    expect(result.current.failure).toBeNull();

    save.mockImplementationOnce(refused);
    act(() => result.current.change('Vida’s second'));
    await waitFor(() => expect(result.current.failure).not.toBeNull(), { timeout: saveDelay * 4 });
    noteWhoIsThere('eli');
    unmount();
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(save).toHaveBeenCalledTimes(3);
    forgetTheReader();
  });

  it('needs no save for a text put back to what the record holds, and lets go of what the record refused (S39c)', async () => {
    const refusal = new ApiError(403, { code: 'ROLE_REQUIRED', detail: 'Only an editor can.' } as never);
    const save = vi.fn<(value: string) => Promise<unknown>>().mockRejectedValue(refusal);
    const { result } = renderHook(() => useSaver(save, { version: 1, shown: false, holds: (typed) => typed === 'Berlin' }));
    act(() => result.current.change('Berlin 1961'));
    expect(wordsLeft()).toEqual(['Berlin 1961']);
    act(() => result.current.change('Berlin'));
    act(() => result.current.flush());
    expect([result.current.pending, save.mock.calls.length, wordsLeft()]).toEqual([false, 0, []]);

    act(() => result.current.change('Berlin 1961'));
    await waitFor(() => expect(result.current.failure).toBe('Only an editor can.'), { timeout: saveDelay * 4 });
    expect([result.current.pending, wordsLeft()]).toEqual([true, ['Berlin 1961']]);
    act(() => result.current.change('Berlin'));
    await waitFor(() => expect(result.current.pending).toBe(false), { timeout: saveDelay * 4 });
    expect([result.current.failure, save.mock.calls.length, wordsLeft()]).toEqual([null, 1, []]);
  });

  it('sends a text put back while another is on its way, which the record then holds, once its own pause is over', async () => {
    const [first, second] = [gate(), gate()];
    const save = vi.fn<(value: string) => Promise<unknown>>().mockReturnValueOnce(first.opened).mockReturnValueOnce(second.opened);
    // The page has yet to be drawn with the first save's answer as the second is sent.
    const { result } = renderHook(() => useSaver(save, { version: 1, shown: false, holds: (typed) => typed === 'Berlin' }));
    act(() => result.current.change('Berlin 1961'));
    act(() => result.current.flush());
    act(() => result.current.change('Berlin'));
    await act(async () => first.open());
    expect([save.mock.calls.length, wordsLeft()]).toEqual([1, ['Berlin']]);
    await waitFor(() => expect(save.mock.calls.map(([value]) => value)).toEqual(['Berlin 1961', 'Berlin']), { timeout: saveDelay * 4 });
    expect(wordsLeft()).toEqual(['Berlin']);
    await act(async () => second.open());
    expect([result.current.pending, wordsLeft()]).toEqual([false, []]);
  });

  it('names the version its text was read from, past another window’s change, then the refusal’s (S38d)', async () => {
    const save = vi
      .fn<(value: string, version: number | undefined) => Promise<unknown>>()
      .mockRejectedValueOnce(refusal(record('collection', stamp({ number: 5 }))))
      .mockResolvedValue({});
    // The field shows the record at 4; the reader types; another window's change, read again under the field, is at 5.
    const { result, rerender } = renderHook(({ version, shown }) => useSaver(save, { version, shown }), {
      initialProps: { version: 4 as number | undefined, shown: true },
    });
    rerender({ version: 4, shown: false });
    act(() => result.current.change('Erin’s subtitle'));
    rerender({ version: 5, shown: false });
    await waitFor(() => expect(result.current.stale).toBe(true), { timeout: saveDelay * 4 });
    expect(save.mock.calls).toEqual([['Erin’s subtitle', 4]]);
    // Typed again, having been shown what is there now: from the version the refusal named.
    act(() => result.current.change('Erin’s subtitle, again'));
    await waitFor(() => expect(result.current.pending).toBe(false), { timeout: saveDelay * 4 });
    expect(save.mock.calls[1]).toEqual(['Erin’s subtitle, again', 5]);
    // Showing the record again, it follows it.
    rerender({ version: 6, shown: true });
    act(() => result.current.change('Erin’s subtitle, thrice'));
    await waitFor(() => expect(save).toHaveBeenCalledTimes(3), { timeout: saveDelay * 4 });
    expect(save.mock.calls[2]).toEqual(['Erin’s subtitle, thrice', 6]);
  });

  it('says the refusal of a field gone before its save was answered through the page’s announcer', async () => {
    const save = vi.fn<(value: string) => Promise<unknown>>().mockRejectedValue(refusal(record('collection')));
    const region = document.createElement('p');
    region.className = 'announcer';
    document.body.append(region);
    const { result, unmount } = renderHook(() => useSaver(save));
    act(() => result.current.change('A title'));
    unmount();
    await waitFor(() => expect(region.textContent).toMatch(/^Frank changed this collection at .+, so your change wasn’t saved\.$/));
    region.remove();
  });
});
