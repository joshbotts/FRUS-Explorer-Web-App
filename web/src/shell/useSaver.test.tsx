// A field of plain text that saves itself (useSaver.ts, PLAN's S39c): what it shows as its record changes, when it says that
// its words are still to be saved, and what it sends once it is left; each in the order that a field of its own once got wrong.
// Every other order is in useSaver.model.test.tsx, and what the pause, a refusal and a version are is in recordChanged.test.tsx.
import { act, cleanup, renderHook, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ApiError } from '../api/client';
import { noteOthersMayHaveBeen, noteReader, noteWhoIsThere } from '../api/reader';
import { noteNamed } from '../api/recordVersions';
import { copy } from '../copy';
import { gate } from '../test/held';
import { unfinishedHere } from './leaving';
import { fieldsGone, forgetFields, forgetWords, insteadOf, wordsLeft, wordsToTell } from './unsaved';
import { readingTime, sameTrimmed, useSavedText } from './useSaver';

// The time stands still but for a moment before and after each reading of the record, which a save is so before or after.
beforeEach(() => void vi.useFakeTimers({ toFake: ['Date'] }));
afterEach(() => {
  cleanup();
  forgetWords();
  vi.useRealTimers();
});
const later = () => {
  vi.setSystemTime(Date.now() + 1);
  return Date.now();
};
/** The reader has the time to read what is in view, and types nothing meanwhile. */
const reads = (time = readingTime) => void vi.setSystemTime(Date.now() + time);

const at = (number: number) => ({ number, madeBy: null, madeAt: null, changedBy: { id: 'frank', name: 'Frank' }, changedAt: '2026-12-20T15:04:00.000Z' });
const changed = (number: number) => new ApiError(409, { code: 'RECORD_CHANGED', detail: 'Changed.', record: { kind: 'visitPlan', id: 'P1', version: at(number) } } as never);
const tooLong = () => new ApiError(400, { code: 'NAME_TOO_LONG', detail: 'Too long.' } as never);
const noAnswer = () => new TypeError('No answer.');
const blank = (name: string) => name.trim() === '';

let names = 0;
/**
 * A name of a record that reads `held` at version 1, or at none it tells, saved once it is left, and what the server is sent. It may
 * go from the page, and come back to it with the record as it is by then.
 */
function name(held: string, pause: number | null = null, { version }: { version: number | undefined } = { version: 1 }) {
  const save = vi.fn<(value: string, version: number | undefined) => Promise<unknown>>().mockResolvedValue({});
  const called = { key: `visitPlan/P${(names += 1)}/name`, label: 'Archives Visit name', of: 'College Park' };
  let props: { held: string; version: number | undefined; readAt: number; focused?: boolean } = { held, version, readAt: later() };
  let by: typeof save = save;
  const drawn = () => renderHook((now) => useSavedText({ ...now, called, save: by, same: sameTrimmed, needless: blank, pause }), { initialProps: props });
  let hook = drawn();
  const now = () => hook.result.current;
  return {
    save,
    sent: () => save.mock.calls,
    shows: () => [now().text, now().unsaved],
    failure: () => now().failure,
    nowReads: () => now().nowReads,
    type: (text: string) => act(() => now().type(text)),
    leave: () => act(async () => now().leave()),
    enter: () => act(async () => now().submit()),
    saved: (anyway?: boolean) => act(() => now().saved(anyway)),
    recordReads: (text: string, version: number | undefined) => {
      hook.rerender((props = { ...props, held: text, version, readAt: later() }));
      later();
    },
    isDrawnWith: (text: string, version: number | undefined, readAt: number) => hook.rerender((props = { ...props, held: text, version, readAt })),
    focus: (focused: boolean) => hook.rerender((props = { ...props, focused })),
    goes: () => act(async () => hook.unmount()),
    comesBack: (text = props.held, version = props.version) => {
      props = { ...props, held: text, version, readAt: later() };
      hook = drawn();
      later();
    },
    /** What the page says of it once it has gone, as `WordsLeft` does. */
    told: () => wordsToTell().filter((each) => each.called.key === called.key).map((each) => each.why),
    deleted: () => act(() => forgetFields(called.key)),
    /** Another form says what it is to hold, and is on its way until what this gives is called, with whether it is taken. */
    isSaidElsewhere: async () => {
      const answer = gate();
      let taken = true;
      const said = insteadOf(called.key, () => answer.opened.then(() => (taken ? null : Promise.reject(noAnswer())))).catch(() => {});
      return (is: boolean) =>
        act(async () => {
          taken = is;
          answer.open();
          await said;
        });
    },
    /** Has the screen it is next drawn on save it in a way of its own. */
    savedBy: (other: typeof save) => void (by = other),
    /** The field as it is on the page now, to take away once it is there in another place too, drawn with the same record. */
    current: () => {
      const here = hook;
      return { isDrawnToo: () => here.rerender(props), goes: () => act(async () => here.unmount()) };
    },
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
    // What it reads now is said once the page has read it.
    expect([field.shows(), field.nowReads(), wordsLeft()]).toEqual([['B', true], null, ['B']]);
    expect(field.failure()).toMatch(/^Frank changed this Archives Visit at /);
    field.recordReads('B', 2);
    expect([field.shows(), field.failure(), field.nowReads(), wordsLeft()]).toEqual([['B', false], null, null, []]);
    // And follows it as any other does.
    field.recordReads('C', 3);
    expect(field.shows()).toEqual(['C', false]);
  });

  it('follows no change of its record while the reader is at it, and the last once they have left', () => {
    const field = name('A');
    field.focus(true);
    field.recordReads('X', 2);
    expect(field.shows()).toEqual(['A', false]);
    field.focus(false);
    expect(field.shows()).toEqual(['X', false]);
  });

  it('shows its record’s own words once its reader has left it, without the spaces typed at their ends', async () => {
    const field = name('A');
    field.focus(true);
    field.type(' B ');
    await field.saved();
    field.recordReads('B', 2);
    expect(field.shows()).toEqual([' B ', false]);
    field.focus(false);
    expect([field.shows(), field.sent()]).toEqual([['B', false], [[' B ', 1]]]);
  });

  it('is told of a change by its refusal, and until the page has read it neither takes old words for the record’s nor says what it reads', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(changed(2));
    field.type('B');
    await field.leave();
    expect([field.failure(), field.nowReads()]).toEqual([expect.stringMatching(/^Frank changed/), null]);
    field.type('A');
    expect(field.shows()).toEqual(['A', true]);
    field.recordReads('X', 2);
    expect([field.shows(), field.nowReads()]).toEqual([['A', true], 'X']);
    await field.leave();
    expect(field.sent()).toEqual([['B', 1]]);
    reads();
    field.type('A, 1961');
    await field.leave();
    expect(field.sent()).toEqual([['B', 1], ['A, 1961', 2]]);
  });

  it('keeps what was put back while the save so refused was on its way, and says why', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw changed(2);
    });
    field.type('B');
    await field.leave();
    field.type('A');
    await act(async () => answer.open());
    expect([field.shows(), field.failure()]).toEqual([['A', true], expect.stringMatching(/^Frank changed/)]);
    field.recordReads('X', 2);
    expect([field.shows(), field.nowReads()]).toEqual([['A', true], 'X']);
  });

  it('is refused once for one change, though what was refused is what the page read before it', async () => {
    const field = name('A');
    // Taken, though no answer came: the record is at version 2, by the reader's own hand.
    field.save.mockRejectedValueOnce(noAnswer()).mockRejectedValueOnce(changed(2));
    field.type('B');
    await field.leave();
    field.type('A');
    await field.leave();
    field.recordReads('B', 2);
    expect([field.shows(), field.nowReads()]).toEqual([['A', true], 'B']);
    field.type('A, 1961');
    await field.leave();
    expect(field.sent()).toEqual([['B', 1], ['A', 1], ['A, 1961', 2]]);
  });

  it('takes nothing that its last save left there for the record’s, once a refusal has told of a change since', async () => {
    const field = name('A');
    field.type('B');
    await field.leave();
    // The page is yet to be drawn with that save's as the next is refused.
    field.save.mockRejectedValueOnce(changed(3));
    field.type('C');
    await field.leave();
    field.type('B');
    expect([field.shows(), field.failure()]).toEqual([['B', true], expect.stringMatching(/^Frank changed/)]);
  });

  it('follows its record once the page has read the change it was told of, though the record’s versions begin again', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(changed(5));
    field.type('B');
    await field.leave();
    field.recordReads('X', 5);
    field.type('X');
    expect(field.shows()).toEqual(['X', false]);
    // The space erased, what was exported from it brought back, and changed since.
    field.recordReads('Y', 1);
    field.recordReads('Z', 2);
    expect(field.shows()).toEqual(['Z', false]);
  });

  it('doesn’t take a late reading, from before a change it was told of, for what is there now', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(changed(3));
    field.type('B');
    await field.leave();
    field.recordReads('X', 2);
    reads();
    field.type('C');
    await field.leave();
    expect([field.shows(), field.nowReads(), field.sent()]).toEqual([['C', true], null, [['B', 1]]]);
    field.recordReads('Y', 3);
    expect(field.nowReads()).toBe('Y');
    reads();
    field.type('D');
    await field.leave();
    expect([field.shows(), field.sent()]).toEqual([['D', false], [['B', 1], ['D', 3]]]);
  });

  it('holds what was put back after a refusal to the record as it now reads, not as it did when the typing began', async () => {
    const field = name('O', 20);
    field.save.mockRejectedValueOnce(changed(2));
    field.type('OD');
    await waitFor(() => expect(field.sent()).toEqual([['OD', 1]]));
    field.recordReads('X', 2);
    expect(field.nowReads()).toBe('X');
    reads();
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

  it.each([
    ['refused', tooLong],
    ['not taken up at all', () => new ApiError(503, { code: 'STORE_BUSY', detail: 'Busy.' } as never)],
  ])('sends nothing more where that save was %s, since the record reads so still', async (_what, failure) => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw failure();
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
    ['that the server failed at', () => new ApiError(500, { code: 'INTERNAL_ERROR', detail: 'It failed.' } as never)],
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

  it('sends what is on its way once, though it is typed again and left meanwhile, and refused', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw tooLong();
    });
    field.type('B');
    await field.leave();
    field.type('B1');
    field.type('B');
    await field.leave();
    await act(async () => answer.open());
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['B', true], 'Too long.', [['B', 1]]]);
    // Nor as the field goes: it is what the server refused.
    await field.goes();
    expect(field.sent()).toEqual([['B', 1]]);
  });

  it('waits for no pause to send again what was typed again as it was on its way', async () => {
    const field = name('A', 20);
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw tooLong();
    });
    field.type('B');
    await waitFor(() => expect(field.sent()).toHaveLength(1));
    field.type('B1');
    field.type('B');
    await act(async () => answer.open());
    await act(() => new Promise<void>((done) => setTimeout(done, 60)));
    expect([field.failure(), field.sent()]).toEqual(['Too long.', [['B', 1]]]);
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

  it('sends, as it goes, what was typed since a refusal, and not what was refused', async () => {
    const told = name('A');
    told.save.mockRejectedValueOnce(changed(2));
    told.type('B');
    await told.leave();
    told.recordReads('X', 2);
    reads();
    told.type('C');
    await told.goes();
    expect(told.sent()).toEqual([['B', 1], ['C', 2]]);

    const left = name('A');
    left.save.mockRejectedValueOnce(tooLong());
    left.type('B');
    await left.leave();
    await left.goes();
    expect(left.sent()).toEqual([['B', 1]]);
  });

  it('sends once more, as it goes, a name whose save got no answer, since nothing refused it', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(noAnswer());
    field.type('B');
    await field.leave();
    await field.goes();
    expect(field.sent()).toEqual([['B', 1], ['B', 1]]);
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
    await field.goes();
    expect(field.sent()).toHaveLength(1);
  });

  it('stays as it was left, empty, while it can’t be told what the record’s name is, and says why', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(noAnswer());
    field.type('B');
    await field.leave();
    field.type('');
    await field.leave();
    // The record may have taken the name whose save got no answer.
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['', true], 'No answer.', [['B', 1]]]);
    // It holds no words to stay on the page for.
    expect(unfinishedHere()).toBe(false);
    field.recordReads('B', 2);
    expect([field.shows(), field.failure()]).toEqual([['B', false], null]);
  });

  it('shows the record’s name where it was left empty once the page has read that since the save that got no answer, though it is as it was', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(noAnswer());
    field.type('B');
    await field.leave();
    field.type('');
    await field.leave();
    field.recordReads('A', 1);
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['A', false], null, [['B', 1]]]);
  });

  it('stays empty over a reading that came before the save that got no answer, though the page is drawn with it only after', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw noAnswer();
    });
    field.type('B');
    await field.leave();
    const readBefore = later();
    later();
    await act(async () => answer.open());
    field.type('');
    await field.leave();
    field.isDrawnWith('A', 1, readBefore);
    expect([field.shows(), field.failure()]).toEqual([['', true], 'No answer.']);
    field.recordReads('A', 1);
    expect(field.shows()).toEqual(['A', false]);
  });

  it('shows the record’s name once it is left empty, though the last save got no answer, where that was to give it the name it has', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(noAnswer()).mockRejectedValueOnce(noAnswer());
    field.type('B');
    await field.leave();
    // Read since, so that save wasn't taken; and what is put back is sent, since the page can't be sure of it.
    field.recordReads('A', 1);
    field.type('A');
    await field.leave();
    expect([field.shows(), field.sent()]).toEqual([['A', true], [['B', 1], ['A', 1]]]);
    field.type('');
    await field.leave();
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['A', false], null, [['B', 1], ['A', 1]]]);
  });

  it('shows the record’s name once it is left empty, though the save before was refused because that had changed', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw changed(2);
    });
    field.type('B');
    await field.leave();
    field.type('');
    await field.leave();
    await act(async () => answer.open());
    expect(field.shows()).toEqual(['', true]);
    field.recordReads('X', 2);
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['X', false], null, [['B', 1]]]);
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
    // Asked for in the moment that it is refused, it isn't put over what they have yet to read.
    expect(await field.saved(true)).toBe(refusal);
    expect(field.sent()).toEqual([['B', 1]]);
    field.recordReads('X', 2);
    reads();
    expect(await field.saved(true)).toBeNull();
    expect(field.sent()).toEqual([['B', 1], ['B', 2]]);
  });
});

const pauses = () => act(() => new Promise<void>((done) => setTimeout(done, 60)));
/** A field with a pause of 20 ms, whose words were refused since its record had changed, and is at version `told` now. */
async function refused(words: string, told = 2) {
  const field = name('A', 20);
  field.save.mockRejectedValueOnce(changed(told));
  field.type(words);
  await waitFor(() => expect(field.failure()).not.toBeNull());
  return field;
}

describe('a field whose record someone else has changed', () => {
  it('puts nothing over their words that was typed before there was time to read them, and says so', async () => {
    const field = await refused('B');
    field.recordReads('X', 2);
    // The rest of a sentence, a letter at a time, and each a moment too soon after the last.
    for (const words of ['B, a', 'B, an', 'B, and']) {
      reads(readingTime - 10);
      field.type(words);
      await pauses();
      expect([field.shows(), field.failure(), field.nowReads()]).toEqual([[words, true], expect.stringMatching(/^Frank changed/), 'X']);
    }
    await field.leave();
    expect(field.sent()).toEqual([['B', 1]]);
    reads();
    field.type('B, and X');
    await waitFor(() => expect(field.sent()).toEqual([['B', 1], ['B, and X', 2]]));
    await waitFor(() => expect([field.shows(), field.failure()]).toEqual([['B, and X', false], null]));
  });

  it.each<[string, (field: Awaited<ReturnType<typeof refused>>) => Promise<void> | void]>([
    ['once the page has read them, however long after it was refused', () => reads()],
    [
      'once the page has read them, though more was typed as it waited',
      async (field) => {
        reads();
        field.type('B, and more');
        await pauses();
      },
    ],
    [
      'once it says what they are, though the page had read them before the last change of the record',
      (field) => {
        field.recordReads('X', 2);
        reads();
      },
    ],
    [
      'as it comes back to the page',
      async (field) => {
        field.recordReads('X', 3);
        await field.goes();
        reads();
        field.comesBack();
      },
    ],
    [
      'as the window is back in view, which was left as it was sent',
      (field) => {
        field.recordReads('X', 3);
        reads();
        act(() => void document.dispatchEvent(new Event('visibilitychange', { bubbles: true })));
      },
    ],
    [
      'once others take their place',
      (field) => {
        field.recordReads('Y', 3);
        reads();
      },
    ],
  ])('counts that time from when they come into view: %s', async (_when, before) => {
    const field = await refused('B', 3);
    await before(field);
    field.recordReads('X', 4);
    field.type('C');
    await pauses();
    expect([field.sent(), field.nowReads()]).toEqual([[['B', 1]], 'X']);
    reads();
    field.type('D');
    // From the version that those words are of, though the refusal named an earlier one.
    await waitFor(() => expect(field.sent()).toEqual([['B', 1], ['D', 4]]));
  });

  it('doesn’t have that time begin again for a button that asks too soon', async () => {
    const field = await refused('B');
    field.recordReads('X', 2);
    for (const time of [900, 900]) {
      reads(time);
      expect(await field.saved(true)).not.toBeNull();
    }
    expect(field.sent()).toEqual([['B', 1]]);
    reads(200);
    expect(await field.saved(true)).toBeNull();
    expect(field.sent()).toEqual([['B', 1], ['B', 2]]);
  });

  it('is saved at the next keystroke where they changed something else', async () => {
    const field = await refused('B');
    field.recordReads('A', 2);
    await field.leave();
    expect(field.sent()).toEqual([['B', 1]]);
    field.type('C');
    await waitFor(() => expect(field.sent()).toEqual([['B', 1], ['C', 2]]));
  });

  it('doesn’t wait again over words that its reader has answered, once the record has changed again in something else', async () => {
    const field = await refused('B');
    field.recordReads('X', 2);
    reads();
    field.save.mockRejectedValueOnce(changed(3));
    field.type('C');
    await waitFor(() => expect(field.sent()).toEqual([['B', 1], ['C', 2]]));
    await waitFor(() => expect(field.failure()).toMatch(/^Frank changed/));
    field.recordReads('X', 3);
    field.type('D');
    await waitFor(() => expect(field.sent().slice(2)).toEqual([['D', 3]]));

    // Others in their place are to be read again.
    const other = await refused('B');
    other.recordReads('X', 2);
    reads();
    other.save.mockRejectedValueOnce(changed(3));
    other.type('C');
    await waitFor(() => expect(other.failure()).toMatch(/^Frank changed/));
    other.recordReads('Y', 3);
    other.type('D');
    await pauses();
    expect(other.sent().slice(2)).toEqual([]);
  });

  it('is saved once the page has read that they did, with what was typed meanwhile', async () => {
    const field = await refused('B');
    field.type('C');
    await pauses();
    expect(field.sent()).toEqual([['B', 1]]);
    field.recordReads('A', 2);
    await waitFor(() => expect([field.sent(), field.shows()]).toEqual([[['B', 1], ['C', 2]], ['C', false]]));

    // And a name that was left meanwhile.
    const left = name('A');
    left.save.mockRejectedValueOnce(changed(2));
    left.type('B');
    await left.leave();
    left.type('C');
    await left.leave();
    expect(left.sent()).toEqual([['B', 1]]);
    left.recordReads('A', 2);
    await waitFor(() => expect(left.sent()).toEqual([['B', 1], ['C', 2]]));
  });

  it('takes what its last save left there for typed over, though the page still shows what was there before, and that was typed again', async () => {
    const field = name('A');
    field.type('B');
    await field.leave();
    field.type('A');
    field.save.mockRejectedValueOnce(changed(3));
    field.type('C');
    await field.leave();
    // Someone wrote A over the B it was typed in place of, which is there to be read before anything goes over it.
    field.recordReads('A', 3);
    field.type('D');
    await field.leave();
    expect([field.shows(), field.sent().map(([words]) => words)]).toEqual([['D', true], ['B', 'C']]);
    reads();
    field.type('E');
    await field.leave();
    expect([field.shows(), field.sent().at(-1)]).toEqual([['E', false], ['E', 3]]);
  });

  it('takes words that come to be those of a copy known to be out of date for typed over what was there before that', async () => {
    const field = name('A');
    const first = gate();
    field.save.mockReturnValueOnce(first.opened.then(() => Promise.reject(changed(3))));
    field.type('C');
    await field.leave();
    // Someone writes B, which the page reads meanwhile, and then A again, which it is yet to read.
    field.recordReads('B', 2);
    await act(async () => first.open());
    field.type('B');
    await field.leave();
    expect([field.shows(), field.sent()]).toEqual([['B', true], [['C', 1]]]);
    // It is A once more, so nothing of anyone's is replaced.
    await act(async () => field.recordReads('A', 3));
    expect([field.shows(), field.sent().at(-1)]).toEqual([['B', false], ['B', 3]]);
  });

  it('takes what its own saves left there for no one else’s, though one of them got no answer', async () => {
    const field = name('A', 20);
    field.type('B');
    await waitFor(() => expect(field.sent()).toEqual([['B', 1]]));
    field.save.mockRejectedValueOnce(changed(3));
    field.type('C');
    await waitFor(() => expect(field.failure()).not.toBeNull());
    field.recordReads('B', 3);
    field.type('D');
    await waitFor(() => expect(field.sent().slice(2)).toEqual([['D', 3]]));

    const lost = name('A', 20);
    lost.save.mockRejectedValueOnce(noAnswer()).mockRejectedValueOnce(changed(2));
    lost.type('B');
    await waitFor(() => expect(lost.failure()).toBe('No answer.'));
    lost.type('C');
    await waitFor(() => expect(lost.failure()).toMatch(/^Frank changed/));
    lost.recordReads('B', 2);
    lost.type('D');
    await waitFor(() => expect(lost.sent().slice(2)).toEqual([['D', 2]]));
  });
});

describe('a field that goes from the page and comes back', () => {

  it('shows what was typed in it and refused, why, and what its record reads now, and sends it at the next keystroke alone', async () => {
    const field = await refused('B');
    await field.goes();
    expect([field.told(), wordsLeft()]).toEqual([[expect.stringMatching(new RegExp(`^Frank changed this Archives Visit at .+ ${copy.wordsLeft.changed}$`))], ['B']]);
    field.comesBack('X', 2);
    expect([field.shows(), field.failure(), field.nowReads()]).toEqual([['B', true], expect.stringMatching(/^Frank changed/), 'X']);
    // It says so itself.
    expect(field.told()).toEqual([]);
    await field.leave();
    await pauses();
    expect(field.sent()).toEqual([['B', 1]]);
    reads();
    field.type('B, 1961');
    await waitFor(() => expect(field.sent()).toEqual([['B', 1], ['B, 1961', 2]]));
    await waitFor(() => expect([field.shows(), field.failure(), wordsLeft()]).toEqual([['B, 1961', false], null, []]));
  });

  it('is told of where the refusal comes once it has gone, and not while its save is on its way', async () => {
    const field = name('A', 20);
    const answer = gate();
    field.save.mockImplementationOnce(async () => {
      await answer.opened;
      throw changed(2);
    });
    field.type('B');
    await field.goes();
    expect([field.sent(), field.told()]).toEqual([[['B', 1]], []]);
    await act(async () => answer.open());
    expect(field.told()).toEqual([expect.stringMatching(/^Frank changed/)]);
    field.comesBack('X', 2);
    expect([field.shows(), field.nowReads()]).toEqual([['B', true], 'X']);
  });

  it('ends with the newest words, though its first save is answered after they were typed', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockReturnValueOnce(answer.opened);
    field.type('First.');
    await field.leave();
    field.type('First. Second.');
    await field.goes();
    field.comesBack();
    expect(field.shows()).toEqual(['First. Second.', true]);
    field.type('First. Second. Third.');
    await field.leave();
    expect(field.sent()).toEqual([['First.', 1]]);
    await act(async () => answer.open());
    expect([field.sent(), field.shows()]).toEqual([[['First.', 1], ['First. Second. Third.', 1]], ['First. Second. Third.', false]]);
  });

  it('sends what was typed since a save that is on its way as it goes once that is answered, and then shows its record’s', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockReturnValueOnce(answer.opened);
    field.type('B');
    await field.leave();
    field.type('B, 1961');
    await field.goes();
    await act(async () => answer.open());
    expect([field.sent(), field.told(), fieldsGone()]).toEqual([[['B', 1], ['B, 1961', 1]], [], []]);
    field.comesBack('C', 4);
    expect(field.shows()).toEqual(['C', false]);
  });

  it.each([
    ['its record holds what was typed in it', 'B', (field: ReturnType<typeof name>) => expect(field.shows()).toEqual(['B', false])],
    ['what was there before is put back in it', 'X', (field: ReturnType<typeof name>) => field.type('X')],
  ])('is refused no more once %s', async (_what, reads, then) => {
    const field = await refused('B');
    await field.goes();
    field.comesBack(reads, 2);
    then(field);
    expect([field.shows(), field.failure(), field.nowReads(), wordsLeft()]).toEqual([[reads, false], null, null, []]);
    await field.goes();
    field.comesBack('C', 3);
    expect([field.shows(), field.sent()]).toEqual([['C', false], [['B', 1]]]);
  });

  it('keeps nothing of a name left empty, though the save before it was refused', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(changed(2));
    field.type('B');
    await field.leave();
    field.type('');
    await field.goes();
    expect([field.told(), fieldsGone()]).toEqual([[], []]);
    field.comesBack('X', 2);
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['X', false], null, [['B', 1]]]);
  });

  it('is told of, a name that the server refused, and isn’t sent again as it goes, but once it is left', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(tooLong());
    field.type('B');
    await field.leave();
    await field.goes();
    expect([field.sent(), field.told()]).toEqual([[['B', 1]], [`Too long. ${copy.wordsLeft.other}`]]);
    field.comesBack();
    expect([field.shows(), field.failure(), field.sent()]).toEqual([['B', true], 'Too long.', [['B', 1]]]);
    await field.leave();
    expect([field.shows(), field.sent()]).toEqual([['B', false], [['B', 1], ['B', 1]]]);
  });

  it.each([
    ['that got no answer', noAnswer, `${copy.wordsLeft.noAnswer} ${copy.wordsLeft.other}`],
    ['of a record that was deleted', () => new ApiError(404, { code: 'NOT_FOUND', detail: 'You have no visit with the id P1.' } as never), copy.wordsLeft.deleted],
    ['that the server failed at', () => new ApiError(500, { code: 'INTERNAL_ERROR', detail: 'It failed.' } as never), `It failed. ${copy.wordsLeft.other}`],
  ])('is told of by what its reader can do of a save %s', async (_what, failure, line) => {
    const field = name('A', 20);
    field.save.mockRejectedValue(failure());
    field.type('B');
    await field.goes();
    await waitFor(() => expect(field.told()).toEqual([line]));
  });

  it('is told of no more, and shows its record’s, once its reader has deleted what it was of', async () => {
    const field = await refused('B');
    await field.goes();
    await field.deleted();
    expect([field.told(), wordsLeft()]).toEqual([[], []]);
    field.comesBack('X', 2);
    expect([field.shows(), field.failure()]).toEqual([['X', false], null]);
  });

  it('waits for a save of words its reader let go of while it was on its way, so that what is typed once it is back is the last', async () => {
    const field = name('A', 20);
    const answer = gate();
    field.save.mockRejectedValueOnce(new ApiError(503, { code: 'USER_STORE_BUSY', detail: 'The server is busy.' } as never)).mockReturnValueOnce(answer.opened);
    field.type('First.');
    await field.goes();
    expect(field.told()).toEqual([`The server is busy. ${copy.wordsLeft.other}`]);
    // Tried again, as the window is left.
    act(() => fieldsGone().forEach((each) => each.send()));
    field.deleted();
    expect(field.told()).toEqual([]);
    field.comesBack();
    expect(field.shows()).toEqual(['A', false]);
    field.type('Second.');
    await field.leave();
    expect(field.sent().map(([words]) => words)).toEqual(['First.', 'First.']);
    await act(async () => answer.open());
    expect([field.sent().map(([words]) => words), field.shows()]).toEqual([['First.', 'First.', 'Second.'], ['Second.', false]]);
  });

  it('puts nothing over a change that the page has yet to read, though what tells of it is the refusal of words its reader let go of', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockImplementationOnce(() => answer.opened.then(() => Promise.reject(changed(3))));
    field.type('B');
    await field.goes();
    // Said in another form to be C, which someone else then changes before the page has read it again.
    field.deleted();
    field.comesBack('C', 2);
    await act(async () => answer.open());
    expect([field.shows(), field.failure()]).toEqual([['C', false], null]);
    field.save.mockRejectedValueOnce(changed(3));
    field.type('D');
    await field.leave();
    // From the version that the page shows, so that it is refused, and says so.
    expect(field.sent()).toEqual([['B', 1], ['D', 2]]);
    field.recordReads('X', 3);
    expect([field.shows(), field.failure(), field.nowReads()]).toEqual([['D', true], expect.stringMatching(/^Frank changed/), 'X']);
  });

  const leavesTheWindow = () => act(async () => fieldsGone().forEach((each) => each.send()));
  /** A name that was refused as B, for no answer, and has gone from the page. */
  async function goneUnsaved() {
    const field = name('A');
    field.save.mockRejectedValue(noAnswer());
    field.type('B');
    await field.leave();
    await field.goes();
    const tries = field.sent().length;
    field.save.mockResolvedValue({});
    return { ...field, sentSince: () => field.sent().slice(tries).map(([words]) => words) };
  }

  it('sends nothing typed before another form said what it is to hold, though the window is left while that is on its way, and lets go of it once that is taken', async () => {
    const field = await goneUnsaved();
    const answered = await field.isSaidElsewhere();
    await leavesTheWindow();
    expect([field.sentSince(), field.told()]).toEqual([[], [`${copy.wordsLeft.noAnswer} ${copy.wordsLeft.other}`]]);
    await answered(true);
    expect([field.sentSince(), field.told(), wordsLeft()]).toEqual([[], [], []]);
    field.comesBack('C', 2);
    expect(field.shows()).toEqual(['C', false]);
  });

  it('has it as it was where that isn’t taken, and then sends what it was asked to meanwhile', async () => {
    const field = await goneUnsaved();
    await (await field.isSaidElsewhere())(false);
    expect([field.sentSince(), field.told(), wordsLeft()]).toEqual([[], [`${copy.wordsLeft.noAnswer} ${copy.wordsLeft.other}`], ['B']]);
    const answered = await field.isSaidElsewhere();
    await leavesTheWindow();
    await answered(false);
    expect([field.sentSince(), field.told(), wordsLeft()]).toEqual([['B'], [], []]);
  });

  it('gives it up once any of two such forms is taken, whichever is answered first, and sends none of it until both are', async () => {
    const field = await goneUnsaved();
    const [first, second] = [await field.isSaidElsewhere(), await field.isSaidElsewhere()];
    await first(false);
    await leavesTheWindow();
    expect([field.sentSince(), wordsLeft()]).toEqual([[], ['B']]);
    await second(true);
    expect([field.sentSince(), wordsLeft()]).toEqual([[], []]);
  });

  it('keeps what is typed in it since, which is saved over what that said', async () => {
    const field = await goneUnsaved();
    const answered = await field.isSaidElsewhere();
    field.comesBack();
    // Left as it is, it is still what was typed before.
    await field.leave();
    expect([field.shows(), field.sentSince()]).toEqual([['B', true], []]);
    field.type('D');
    await answered(true);
    field.recordReads('C', 2);
    expect(field.shows()).toEqual(['D', true]);
    await field.leave();
    expect([field.shows(), field.sentSince()]).toEqual([['D', false], ['D']]);
  });

  it('keeps what was typed before too, once it is asked for since, which goes in its turn, after that', async () => {
    const field = await goneUnsaved();
    const answered = await field.isSaidElsewhere();
    field.comesBack();
    const turn = gate();
    field.save.mockReturnValueOnce(turn.opened);
    await field.enter();
    await answered(true);
    field.recordReads('C', 2);
    expect([field.shows(), field.sentSince()]).toEqual([['B', true], ['B']]);
    await act(async () => turn.open());
    expect([field.shows(), wordsLeft()]).toEqual([['B', false], []]);
  });

  it('has that stand where what is typed since is what the record holds already, which asks for nothing', async () => {
    const field = name('A');
    field.save.mockRejectedValueOnce(tooLong());
    field.type('B');
    await field.leave();
    await field.goes();
    const answered = await field.isSaidElsewhere();
    field.comesBack();
    field.type('A');
    await field.leave();
    expect([field.shows(), field.sent()]).toEqual([['A', false], [['B', 1]]]);
    await answered(true);
    field.recordReads('C', 2);
    expect(field.shows()).toEqual(['C', false]);
  });

  it('sends none of what was typed as an earlier save was on its way either, which goes once that is answered', async () => {
    const field = name('A');
    const answer = gate();
    field.save.mockReturnValueOnce(answer.opened);
    field.type('B');
    await field.leave();
    field.type('B, 1961');
    await field.goes();
    const answered = await field.isSaidElsewhere();
    await act(async () => answer.open());
    expect([field.sent(), field.told(), wordsLeft()]).toEqual([[['B', 1]], [], ['B, 1961']]);
    await answered(false);
    expect([field.sent().map(([words]) => words), wordsLeft()]).toEqual([['B', 'B, 1961'], []]);
  });

  it('is said to have words that may be someone else’s, who may have been at the page since, and offers them to no one', async () => {
    noteReader('eli');
    const field = name('A', 20);
    field.type('B');
    noteOthersMayHaveBeen();
    await field.goes();
    expect([field.told(), wordsLeft(), wordsToTell().map(({ words }) => words), field.sent()]).toEqual([[copy.whosePage.goneTyped], [], [null], []]);
    field.comesBack();
    expect(field.shows()).toEqual(['B', true]);
    // He types in it, so they are his.
    field.type('B, 1961');
    await waitFor(() => expect(field.sent()).toEqual([['B, 1961', 1]]));
  });

  it.each([
    ['someone else has signed in', () => noteWhoIsThere('frank')],
    ['someone else may have been at the page', () => noteOthersMayHaveBeen()],
  ])('shows what was typed in it to no one from the moment %s', async (_what, comes) => {
    noteReader('eli');
    const field = await refused('B');
    await field.goes();
    expect([field.told(), wordsToTell().map(({ words }) => words)]).toEqual([[expect.stringMatching(/^Frank changed/)], ['B']]);
    await act(async () => comes());
    expect([field.told(), wordsToTell().map(({ words }) => words)]).toEqual([[copy.whosePage.goneTyped], [null]]);
  });

  it.each([
    ['their role', 403, 'ROLE_REQUIRED'],
    ['the team', 404, 'SPACE_NOT_FOUND'],
  ])('isn’t told of where %s is why, which the page says by itself, and keeps the words for it to offer', async (_what, status, code) => {
    const field = name('A', 20);
    field.save.mockRejectedValue(new ApiError(status, { code, detail: 'No longer.' } as never));
    field.type('B');
    await field.goes();
    expect([field.sent().length, field.told(), wordsLeft()]).toEqual([1, [], ['B']]);
  });

  it('is saved as the screen that it comes back on saves it', async () => {
    const field = await refused('B');
    await field.goes();
    const anew = vi.fn<typeof field.save>().mockResolvedValue({});
    field.savedBy(anew);
    field.comesBack('X', 2);
    reads();
    field.type('C');
    await waitFor(() => expect(anew.mock.calls).toEqual([['C', 2]]));
    expect(field.sent()).toEqual([['B', 1]]);
  });

  it('is one field, though it is on the page in another place before it has gone from the first', async () => {
    const field = await refused('B');
    const first = field.current();
    // As a row that is drawn anew in another part of the page.
    field.comesBack('X', 2);
    first.isDrawnToo();
    expect(field.shows()).toEqual(['B', true]);
    await first.goes();
    expect(field.told()).toEqual([]);
    reads();
    field.type('C');
    await waitFor(() => expect(field.sent()).toEqual([['B', 1], ['C', 2]]));
    await field.goes();
    expect(fieldsGone()).toEqual([]);
  });

  it('has nothing of a field of another record, or of another in its own', async () => {
    const field = await refused('B');
    await field.goes();
    expect(name('A').shows()).toEqual(['A', false]);
    expect(field.told()).toHaveLength(1);
  });
});
