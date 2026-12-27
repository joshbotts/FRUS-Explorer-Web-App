// A field of plain text that saves itself (useSaver.ts, PLAN's S39c): what it shows as its record changes, when it says that
// its words are still to be saved, and what it sends once it is left; each in the order that a field of its own once got wrong.
// Every other order is in useSaver.model.test.tsx, and what the pause, a refusal and a version are is in recordChanged.test.tsx.
import { act, cleanup, renderHook, waitFor } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { ApiError } from '../api/client';
import { noteNamed } from '../api/recordVersions';
import { hearing } from '../test/access';
import { framesPass, gate } from '../test/held';
import { unfinishedHere } from './leaving';
import { forgetWords, wordsLeft } from './unsaved';
import { useSavedText } from './useSaver';

afterEach(() => {
  cleanup();
  forgetWords();
});

const at = (number: number) => ({ number, madeBy: null, madeAt: null, changedBy: { id: 'frank', name: 'Frank' }, changedAt: '2026-12-20T15:04:00.000Z' });
const changed = (number: number) => new ApiError(409, { code: 'RECORD_CHANGED', detail: 'Changed.', record: { kind: 'visitPlan', id: 'P1', version: at(number) } } as never);
const tooLong = () => new ApiError(400, { code: 'NAME_TOO_LONG', detail: 'Too long.' } as never);
const noAnswer = () => new TypeError('No answer.');
const trimmed = (one: string, other: string) => one.trim() === other.trim();
const blank = (name: string) => name.trim() === '';

/** A name of a record that reads `held` at version 1, or at none it tells, saved once it is left, and what the server is sent. */
function name(held: string, pause: number | null = null, { version }: { version: number | undefined } = { version: 1 }) {
  const save = vi.fn<(value: string, version: number | undefined) => Promise<unknown>>().mockResolvedValue({});
  const hook = renderHook(({ held, version }) => useSavedText({ held, version, save, same: trimmed, needless: blank, pause }), {
    initialProps: { held, version },
  });
  const now = () => hook.result.current;
  return {
    save,
    sent: () => save.mock.calls,
    shows: () => [now().text, now().unsaved],
    failure: () => now().failure,
    nowReads: () => now().nowReads,
    type: (text: string) => act(() => now().type(text)),
    leave: () => act(async () => now().leave()),
    saved: (anyway?: boolean) => act(() => now().saved(anyway)),
    recordReads: (text: string, version: number | undefined) => hook.rerender({ held: text, version }),
    unmount: () => hook.unmount(),
  };
}

describe('a field of plain text that saves itself', () => {
  it('shows its record’s words, as they change, and none of them is unsaved', () => {
    const field = name('Berlin');
    expect(field.shows()).toEqual(['Berlin', false]);
    field.recordReads('Vienna', 2);
    expect(field.shows()).toEqual(['Vienna', false]);
  });

  it('keeps those typed over a change of the record’s, unsaved until they are taken, and follows the record from then on', async () => {
    const field = name('Berlin');
    field.type('Berlin, 1961');
    field.recordReads('Vienna', 2);
    expect([field.shows(), field.sent()]).toEqual([['Berlin, 1961', true], []]);
    await field.leave();
    expect([field.shows(), field.sent()]).toEqual([['Berlin, 1961', false], [['Berlin, 1961', 1]]]);
    field.recordReads('Berlin, 1961', 3);
    field.recordReads('Laos', 4);
    expect(field.shows()).toEqual(['Laos', false]);
  });

  it('sends nothing for a space at a name’s end, and keeps it, since the reader may be about to type after it', async () => {
    const field = name('Vienna');
    field.type('Vienna ');
    expect(field.shows()).toEqual(['Vienna ', false]);
    await field.leave();
    expect(field.sent()).toEqual([]);
    field.recordReads('Laos', 2);
    expect(field.shows()).toEqual(['Laos', false]);
  });

  it('is saved, and refused no more, once its record comes to hold what was refused, whoever made it so', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(changed(2));
    field.type('B');
    await field.leave();
    expect([field.shows(), field.nowReads(), wordsLeft()]).toEqual([['B', true], 'A', ['B']]);
    expect(field.failure()).toMatch(/^Frank changed this Archives Visit at /);
    field.recordReads('B', 2);
    expect([field.shows(), field.failure(), field.nowReads(), wordsLeft()]).toEqual([['B', false], null, null, []]);
    // And follows it as any other does.
    field.recordReads('C', 3);
    expect(field.shows()).toEqual(['C', false]);
  });

  it('holds what was put back after a refusal to the record as it now reads, not as it did when the typing began', async () => {
    const field = name('O', 20);
    field.save.mockRejectedValueOnce(changed(2));
    field.type('OD');
    await waitFor(() => expect(field.sent()).toEqual([['OD', 1]]));
    field.recordReads('X', 2);
    expect(field.nowReads()).toBe('X');
    field.type('O');
    expect(field.shows()).toEqual(['O', true]);
    await waitFor(() => expect(field.sent()).toEqual([['OD', 1], ['O', 2]]));
    await waitFor(() => expect([field.shows(), field.failure()]).toEqual([['O', false], null]));
  });

  it('sends a name put back while its save was on its way, once it is left, after that save', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockReturnValueOnce(answer.opened);
    field.type('B');
    await field.leave();
    field.type('A');
    await field.leave();
    expect([field.shows(), field.sent()]).toEqual([['A', true], [['B', 1]]]);
    await act(async () => answer.open());
    expect([field.shows(), field.sent()]).toEqual([['A', false], [['B', 1], ['A', 1]]]);
  });

  it('sends nothing more where that save was refused, since the record reads so still', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw tooLong();
    });
    field.type('B');
    await field.leave();
    field.type('A');
    await field.leave();
    await act(async () => answer.open());
    expect([field.shows(), field.failure(), field.sent(), wordsLeft()]).toEqual([['A', false], null, [['B', 1]], []]);
  });

  it.each([
    ['that got no answer', noAnswer],
    ['that the server failed at', () => new ApiError(503, { code: 'STORE_BUSY', detail: 'Busy.' } as never)],
    ['that something before the server answered', () => new ApiError(502, null)],
  ])('sends what is put back after a save %s, since the record may have taken it, and it is unsaved until then', async (_what, failure) => {
    const field = name('A');
    field.save.mockRejectedValueOnce(failure());
    field.type('B');
    await field.leave();
    field.type('A');
    expect(field.shows()).toEqual(['A', true]);
    await field.leave();
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['A', false], null, [['B', 1], ['A', 1]]]);
    // That one taken, what is put back once more is what the record holds.
    field.type('A1');
    field.type('A');
    expect(field.shows()).toEqual(['A', false]);
  });

  it('takes the record at its word again once the page has read it past a save that got no answer', async () => {
    const field = name('A');
    const lost = noAnswer();
    // It was sent naming the version the page's own changes had moved the record to since.
    noteNamed(lost, 2);
    field.save.mockRejectedValueOnce(lost);
    field.type('B');
    await field.leave();
    field.recordReads('X', 2);
    field.type('X');
    expect(field.shows(), 'read before that save, for all the page can tell').toEqual(['X', true]);
    field.recordReads('X', 3);
    expect([field.shows(), field.failure(), field.sent(), wordsLeft()]).toEqual([['X', false], null, [['B', 1]], []]);
  });

  it('takes a record that tells no version at its word too, once it reads what a save that got no answer was to give it', async () => {
    const field = name('A', null, { version: undefined });
    field.save.mockRejectedValueOnce(noAnswer());
    field.type('B');
    await field.leave();
    expect([field.shows(), field.failure()]).toEqual([['B', true], 'No answer.']);
    field.recordReads('B', undefined);
    expect([field.shows(), field.failure(), field.sent(), wordsLeft()]).toEqual([['B', false], null, [['B', undefined]], []]);
  });

  it('sends what is on its way once, though the field is left again, and once more only as it is left after a refusal', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw new Error('Busy.');
    });
    field.type('B');
    await field.leave();
    await field.leave();
    await act(async () => answer.open());
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['B', true], 'Busy.', [['B', 1]]]);
    await field.leave();
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['B', false], null, [['B', 1], ['B', 1]]]);
  });

  it('sends what was typed and left meanwhile once that save is answered, though it was refused', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw new Error('Busy.');
    });
    field.type('B');
    await field.leave();
    field.type('C');
    await field.leave();
    await act(async () => answer.open());
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['C', false], null, [['B', 1], ['C', 1]]]);
  });

  it('says what its record reads now only where that is why it was refused', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(new Error('Busy.')).mockRejectedValueOnce(changed(2));
    field.type('B');
    await field.leave();
    field.recordReads('X', 2);
    expect([field.failure(), field.nowReads()]).toEqual(['Busy.', null]);
    await field.leave();
    expect(field.nowReads()).toBe('X');
  });

  it('keeps the page unfinished for words typed since the save on its way, which nothing has refused', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockReturnValueOnce(answer.opened);
    expect(unfinishedHere()).toBe(false);
    field.type('B');
    expect(unfinishedHere()).toBe(true);
    await field.leave();
    expect(unfinishedHere()).toBe(false);
    field.type('B1');
    expect([unfinishedHere(), field.failure()]).toEqual([true, null]);
    await act(async () => answer.open());
    await field.leave();
    expect(unfinishedHere()).toBe(false);
  });

  it('is refused aloud by the page only once it has gone, and not in the words it said itself', async () => {
    const region = document.body.appendChild(document.createElement('p'));
    region.className = 'announcer';
    const heard = hearing();
    const refusals = async () => {
      await framesPass();
      return heard.splice(0);
    };
    const told = name('A', 20);
    told.save.mockRejectedValue(new Error('Busy.'));
    told.type('B');
    await waitFor(() => expect(told.failure()).toBe('Busy.'));
    expect(await refusals()).toEqual([]);
    // It tries once more as it goes, and the reader has read why it wasn't saved.
    told.unmount();
    await waitFor(() => expect(told.sent()).toHaveLength(2));
    expect(await refusals()).toEqual([]);

    const untold = name('A', 20);
    untold.save.mockRejectedValue(new Error('Busy.'));
    untold.type('B');
    untold.unmount();
    await waitFor(() => expect(untold.sent()).toHaveLength(1));
    expect(await refusals()).toEqual(['Busy.']);
    region.remove();
  });

  it('is refused aloud for other words, though in the same sentence, as it has gone before it could say so', async () => {
    const region = document.body.appendChild(document.createElement('p'));
    region.className = 'announcer';
    const heard = hearing();
    const field = name('A', 20);
    field.save.mockRejectedValue(new Error('Busy.'));
    field.type('B');
    await waitFor(() => expect(field.failure()).toBe('Busy.'));
    field.type('C');
    field.unmount();
    await waitFor(() => expect(field.sent().map(([value]) => value)).toEqual(['B', 'C']));
    await framesPass();
    expect([...heard]).toEqual(['Busy.']);
    region.remove();
  });

  it('sends, as it goes, what was typed since a refusal, and not what was refused', async () => {
    const told = name('A');
    told.save.mockRejectedValueOnce(changed(2));
    told.type('B');
    await told.leave();
    told.type('C');
    told.unmount();
    expect(told.sent()).toEqual([['B', 1], ['C', 2]]);

    const left = name('A');
    left.save.mockRejectedValueOnce(tooLong());
    left.type('B');
    await left.leave();
    left.unmount();
    expect(left.sent()).toEqual([['B', 1]]);
  });

  it('leaves what is typed after a save alone until the field is left again', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockReturnValueOnce(answer.opened);
    field.type('B');
    await field.leave();
    field.type('B1');
    await act(async () => answer.open());
    expect([field.shows(), field.sent()]).toEqual([['B1', true], [['B', 1]]]);
    await field.leave();
    expect(field.sent()).toEqual([['B', 1], ['B1', 1]]);
  });

  it('shows the name again once it is left empty, the one a save on its way gives it where one is, and sends nothing for it', async () => {
    const field = name('Berlin');
    field.type(' ');
    expect(field.shows()).toEqual([' ', true]);
    await field.leave();
    expect(field.shows()).toEqual(['Berlin', false]);

    const answer = gate();
    field.save.mockReturnValueOnce(answer.opened);
    field.type('Vienna');
    await field.leave();
    field.type('');
    await field.leave();
    await act(async () => answer.open());
    field.recordReads('Vienna', 2);
    expect([field.shows(), field.sent()]).toEqual([['Vienna', false], [['Vienna', 1]]]);
    // A page left with the field empty sends nothing either.
    field.type('');
    field.unmount();
    expect(field.sent()).toHaveLength(1);
  });

  it('follows its record to words it held before the last save, though the page was never drawn with that save’s', async () => {
    const field = name('A');
    field.type('B');
    await field.leave();
    expect(field.shows()).toEqual(['B', false]);
    field.recordReads('A', 3);
    expect(field.shows()).toEqual(['A', false]);
  });

  it('gives why it isn’t saved to whoever waits for it, and is sent though it was held back, once they ask again', async () => {
    const field = name('A');
    expect(await field.saved()).toBeNull();
    const refusal = changed(2);
    field.save.mockRejectedValueOnce(refusal);
    field.type('B');
    expect(await field.saved()).toBe(refusal);
    expect(await field.saved()).toBe(refusal);
    expect(field.sent()).toEqual([['B', 1]]);
    expect(await field.saved(true)).toBeNull();
    expect(field.sent()).toEqual([['B', 1], ['B', 2]]);
  });
});
